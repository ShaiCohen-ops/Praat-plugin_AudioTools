"""
relational_gesture_diffusion.py - Relational Gesture Diffusion  v1.0.0

Part of Praat AudioTools plugin
Author: Shai Cohen, Department of Music, Bar-Ilan University
Email: shai.cohen@biu.ac.il
License: MIT

Called by Relational_Gesture_Diffusion.praat (can also be run directly).

Concept:
    Independent electroacoustic gestures emerge from the relations between
    three recordings of a sound corpus. Every gesture is diffused jointly over
    its whole duration from Gaussian latent noise; the cohesion between
    neighbouring moments follows a prescribed coupling profile.

    The method is approximate, coupled, EMPIRICAL mixture diffusion. It is not
    a trained neural diffusion model.

Core (taken unchanged from the Variable Coupling Gestures POC):
    log-magnitude patches (13 frames, hop 4) -> 14 descriptors, normalised per
    source -> whitened 64-component PCA -> cyclic Q/K/V attention priors
    (ABC, BCA, CAB) with Key->Value linked by normalised time -> 36 reverse
    steps of an empirical Gaussian mixture (sigma 0.32), whose posterior is
    estimated by forward-backward over 16 candidates per source with an
    overlap cost scaled by the coupling profile -> overlap-add, Griffin-Lim
    (48 iterations) -> frequency-dependent stereo from the posterior.

Extension around the core:
    corpus scan and cache, triplet selection, gesture durations, breath,
    one common gain, traces.

Usage:
    python relational_gesture_diffusion.py --args-file args.txt
    python relational_gesture_diffusion.py --corpus DIR --out_dir DIR [--key value ...]
    python relational_gesture_diffusion.py --regression VOICE CELLO ACCORDION OUT [REFERENCE_DIR]
    python relational_gesture_diffusion.py --check MARKER_FILE
    python relational_gesture_diffusion.py --cleanup RUN_DIR

Dependencies: numpy scipy scikit-learn soundfile threadpoolctl
"""

import argparse
import hashlib
import importlib.util
import itertools
import json
import math
import os
import shutil
import sys
import time
import unicodedata
from collections import OrderedDict
from math import gcd

for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(errors="replace", line_buffering=True)
    except Exception:
        pass

REQUIRED = (("numpy", "numpy"), ("scipy", "scipy"), ("sklearn", "scikit-learn"),
            ("soundfile", "soundfile"), ("threadpoolctl", "threadpoolctl"))


def fail(msg, code=2):
    print("ERROR: " + msg)
    sys.exit(code)


def check_dependencies():
    missing = [pip for mod, pip in REQUIRED if importlib.util.find_spec(mod) is None]
    if missing:
        fail("Missing Python packages: %s\nInstall with:\n  \"%s\" -m pip install %s"
             % (", ".join(missing), sys.executable, " ".join(missing)), 3)


def cleanup_run_dir(path):
    """Delete one working folder made by the Praat script, and nothing else."""
    p = os.path.abspath(path)
    if not os.path.basename(p).startswith("rgd_run_") or not os.path.isdir(p):
        print("cleanup refused: %s" % p)
        return 1
    shutil.rmtree(p, ignore_errors=True)
    return 0


if len(sys.argv) >= 3 and sys.argv[1] == "--cleanup":
    sys.exit(cleanup_run_dir(sys.argv[2]))
check_dependencies()
if len(sys.argv) >= 3 and sys.argv[1] == "--check":
    with open(sys.argv[2], "w") as _f:
        _f.write("ok")
    sys.exit(0)

import numpy as np
import scipy
import scipy.ndimage as ndi
import scipy.signal as sig
import sklearn
import soundfile as sf
from numpy.lib.stride_tricks import sliding_window_view
from scipy.special import logsumexp, softmax
from sklearn.decomposition import PCA
from threadpoolctl import threadpool_limits

ENGINE_VERSION = "1.0.0"
CACHE_SCHEMA = 1

# ---- Constants of the Variable Coupling Gestures POC. Do not tune casually. ----
SR = 24000
N, H, L, STR = 1024, 240, 13, 4
F = N // 2 + 1
N_PCA = 64
TEMPERATURE = 0.14
SIGMA = 0.32
STEPS = 36
CANDIDATES = 16
GL_ITER = 48
SOURCE_RMS = 0.075
FADE_S = 0.012
POC_WIDTH = 0.83
ROTATION_S = 18.0
THREADS = 2
ORDERS = (2, 0, 1)                       # Value source of the pathways ABC, BCA, CAB
PATHS = ((0, 1, 2), (1, 2, 0), (2, 0, 1))
DESC_BANDS = [(1, 5), (5, 12), (12, 24), (24, 48), (48, 96), (96, 192), (192, 384), (384, 513)]
PAN_EDGES = np.array([0, 5, 12, 24, 48, 96, 192, 384, 513])
WINDOW = sig.windows.hann(N, sym=False).astype(np.float32)

EXTS = {".wav", ".aif", ".aiff", ".aifc", ".flac", ".mp3"}
PROFILES = ("constant", "arch", "inverse")
PROFILE_NAMES = {"constant": "Constant", "arch": "Formation and Dissolution",
                 "inverse": "Internal Rupture"}
MIN_SOURCE_S = 0.25
MAX_SEGMENTS = 24
PEAK_CEILING = 10 ** (-1 / 20)

DEFAULTS = {
    "corpus": "", "out_dir": "", "export_dir": "", "cache_dir": "",
    "selection": "balanced", "n_gestures": 6, "min_dur": 5.0, "max_dur": 8.0,
    "profile": "mixed", "strength": 1.0, "min_silence": 0.75, "max_silence": 2.0,
    "width": 1.0, "gain_db": 0.0, "seed": 1,
    "export_gestures": 1, "sequence": 1,
    "representation": "triplet", "max_source_s": 40.0, "pca_pool": 4000,
    "expansion": 0.0, "cache_mode": "persistent",
}
CHOICES = {"selection": ("random", "similar", "contrast", "balanced"),
           "profile": PROFILES + ("mixed",),
           "representation": ("triplet", "shared"),
           "cache_mode": ("persistent", "temporary", "rebuild")}
BOUNDS = {"n_gestures": (1, 200), "min_dur": (0.2, 60.0), "max_dur": (0.2, 60.0),
          "strength": (0.0, 4.0), "min_silence": (0.0, 60.0), "max_silence": (0.0, 60.0),
          "width": (0.0, 1.4), "gain_db": (-60.0, 40.0), "seed": (0, 2 ** 31 - 1),
          "max_source_s": (5.0, 60.0), "pca_pool": (300, 12000), "expansion": (0.0, 1.0)}

WARNINGS = []


def warn(msg):
    WARNINGS.append(msg)
    print("  WARNING: " + msg)


def db(x):
    return float(20 * np.log10(max(float(x), 1e-12)))


def rms(x):
    return np.sqrt(np.mean(x * x))


# ============================================================
# CORE - same operations, order and precision as the POC
# ============================================================

def stft(y):
    yp = np.pad(y, (N // 2, N // 2))
    fr = sliding_window_view(yp, N)[::H]
    return np.fft.rfft(fr * WINDOW, axis=1).astype(np.complex64)


def istft(Z):
    fr = np.fft.irfft(Z, n=N, axis=1).astype(np.float32) * WINDOW
    out = np.zeros((len(fr) - 1) * H + N, np.float32)
    norm = np.zeros_like(out)
    for i, f in enumerate(fr):
        out[i * H:i * H + N] += f
        norm[i * H:i * H + N] += WINDOW ** 2
    return (out / np.maximum(norm, 1e-7))[N // 2:-N // 2]


def log_spectrogram(y):
    """One gain per source (RMS 0.075), then log-compressed magnitudes."""
    y = y * (SOURCE_RMS / (np.sqrt(np.mean(y * y)) + 1e-9))
    return np.log1p(np.abs(stft(y)) * 5).astype(np.float32)


def cut_patches(D):
    ix = np.arange(0, len(D) - L + 1, STR)
    return np.stack([D[i:i + L] for i in ix]), (ix + (L - 1) / 2) / (len(D) - 1)


def raw_descriptors(P):
    """Band shape, energy, attack/decay slope, fluctuation, brightness, flatness, flux."""
    p = np.expm1(P) / 5
    bands = np.array([np.mean(p[:, :, a:b] ** 2, axis=(1, 2)) for a, b in DESC_BANDS]).T
    e = np.sqrt(np.mean(p * p, axis=2))
    f = np.arange(F) * SR / N
    centroid = (p * f).sum(axis=2) / (p.sum(axis=2) + 1e-7)
    flat = np.exp(np.mean(np.log(p + 1e-4), axis=2)) / (p.mean(axis=2) + 1e-7)
    return np.column_stack([
        np.log(bands + 1e-6), np.log(e.mean(axis=1) + 1e-5),
        np.log(e[:, :4].mean(axis=1) + 1e-5) - np.log(e[:, -4:].mean(axis=1) + 1e-5),
        np.log(e.std(axis=1) + 1e-5), np.log(centroid.mean(axis=1) + 1),
        flat.mean(axis=1), np.mean(np.abs(np.diff(P, axis=1)), axis=(1, 2))])


def normalise_descriptors(desc):
    """Per source: median 0, standard deviation 1, clipped to +-3."""
    desc = (desc - np.median(desc, axis=0)) / (np.std(desc, axis=0) + 1e-6)
    return np.clip(desc, -3, 3).astype(np.float32)


def band_profiles(P):
    p = np.expm1(P) / 5
    return np.stack([(p[:, :, a:b] ** 2).mean(axis=(1, 2))
                     for a, b in zip(PAN_EDGES[:-1], PAN_EDGES[1:])], axis=1)


def unit(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-7)


def near(g, t):
    return np.searchsorted(g, t).clip(0, len(g) - 1)


class Source:
    """One recording (or one excerpt of a long recording) as the core sees it."""

    def __init__(self, y, name="", raw=None):
        self.name, self.n = name, len(y)
        self.duration = len(y) / SR
        P, self.centers = cut_patches(log_spectrogram(y))
        self.flat = P.reshape(len(P), -1)
        self.feat = normalise_descriptors(raw_descriptors(P) if raw is None else raw)
        self.profiles = band_profiles(P)


class LinearBasis:
    """A stored whitened PCA with the two calls the core needs."""

    def __init__(self, mean, components, variance, explained):
        self.mean, self.components = mean, components
        self.scale = np.sqrt(np.maximum(variance, 1e-12)).astype(np.float32)
        self.explained = float(explained)

    def transform(self, X):
        return ((X - self.mean) @ self.components.T / self.scale).astype(np.float32)

    def inverse_transform(self, z):
        return (z * self.scale) @ self.components + self.mean


def fit_pca(X):
    k = min(N_PCA, len(X) - 1, X.shape[1])
    with threadpool_limits(limits=THREADS):
        pca = PCA(n_components=k, whiten=True, svd_solver="randomized", random_state=42)
        return pca, pca.fit_transform(X)


class Triplet:
    """Mixture components and overlap costs of three sources A, B, C."""

    def __init__(self, sources, basis=None):
        self.src = sources
        X = np.concatenate([s.flat for s in sources], axis=0)
        if basis is None:
            self.pca, latent = fit_pca(X)
            self.explained = float(self.pca.explained_variance_ratio_.sum())
        else:
            self.pca, latent = basis, basis.transform(X)
            self.explained = float(1 - np.mean((basis.inverse_transform(latent) - X) ** 2)
                                   / max(np.mean((X - X.mean(0)) ** 2), 1e-12))
        del X
        latent = latent.astype(np.float32)
        zs = np.split(latent, np.cumsum([len(s.flat) for s in sources])[:-1])
        self.cent = np.concatenate([zs[i] for i in ORDERS])
        sizes = [len(zs[i]) for i in ORDERS]
        self.idx = np.cumsum([0] + sizes)
        self.norm = (self.cent ** 2).sum(1)
        self.bid = np.repeat(np.arange(3), sizes)
        D = self.pca.inverse_transform(self.cent).reshape(-1, L, F).astype(np.float32)
        edges = np.r_[0, np.unique(np.rint(np.geomspace(1, F, 42)).astype(int))]
        B = np.stack([D[:, :, a:b].mean(2) for a, b in zip(edges[:-1], edges[1:])], axis=2)
        del D
        A = B[:, STR:].reshape(len(self.cent), -1)
        C = B[:, :L - STR].reshape(len(self.cent), -1)
        # Thread limits are placed exactly where the POC has them: the number of BLAS
        # threads changes the last bits of a matrix product.
        with threadpool_limits(limits=THREADS):
            cost = np.maximum((A * A).sum(1)[:, None] + (C * C).sum(1)[None, :] - 2 * A @ C.T, 0) / A.shape[1]
        cost /= max(np.median(cost), 1e-9)
        self.cost = cost
        pr = np.concatenate([sources[i].profiles for i in ORDERS])
        self.profiles = pr / np.maximum(pr.sum(1, keepdims=True), 1e-12)

    def priors(self, ts, duration, anchor):
        ws = []
        for q, k, v in PATHS:
            dur = self.src[q].duration
            if dur >= duration:
                pos = (anchor * (dur - duration) + ts) / dur
            else:
                # Source shorter than the gesture (cannot occur in the POC): the
                # Query crosses the whole source once instead of freezing at its end.
                pos = ts / duration
            qf = unit(self.src[q].feat[near(self.src[q].centers, pos)])
            w = softmax(qf @ unit(self.src[k].feat).T / TEMPERATURE, axis=1)
            # Key->Value: same NORMALISED time in another recording (triadic displacement)
            mapping = near(self.src[v].centers, self.src[k].centers)
            dest = np.zeros((len(ts), len(self.src[v].flat)), np.float32)
            for j, m in enumerate(mapping):
                dest[:, m] += w[:, j]
            ws.append(dest / 3)
        return np.concatenate(ws, axis=1)

    def joint_posterior(self, logits, strength, k=CANDIDATES):
        """Approximate chain posterior on truncated candidates; no source quota."""
        idx = self.idx
        cand = np.concatenate([np.argpartition(logits[:, a:b], -min(k, b - a), axis=1)[:, -min(k, b - a):] + a
                               for a, b in zip(idx[:-1], idx[1:])], axis=1)
        em = np.take_along_axis(logits, cand, axis=1)
        em -= em.max(1, keepdims=True)
        strength = np.broadcast_to(np.asarray(strength), (len(em) - 1,))
        pair = -strength[:, None, None] * self.cost[cand[:-1, :, None], cand[1:, None, :]]
        f = np.empty_like(em)
        f[0] = em[0]
        for i in range(1, len(em)):
            f[i] = em[i] + logsumexp(f[i - 1, :, None] + pair[i - 1], axis=0)
            f[i] -= f[i].max()
        b = np.zeros_like(em)
        for i in range(len(em) - 2, -1, -1):
            b[i] = logsumexp(pair[i] + em[i + 1, None, :] + b[i + 1, None, :], axis=1)
            b[i] -= b[i].max()
        p = softmax(f + b, axis=1)
        prob = np.zeros_like(logits)
        np.put_along_axis(prob, cand, p, axis=1)
        return prob

    def diffuse(self, base, seed, strength):
        cent, idx = self.cent, self.idx
        x = np.random.default_rng(seed).standard_normal((len(base), cent.shape[1])).astype(np.float32)
        logw = np.log(base + 1e-12)
        aa = np.cos(np.linspace(np.pi / 2 - .0001, 0, STEPS + 1)) ** 2
        trace = []
        sig2 = SIGMA ** 2
        for a, an in zip(aa[:-1], aa[1:]):
            var = 1 - a + a * sig2
            logits = logw + (np.sqrt(a) * (x @ cent.T) - .5 * a * self.norm[None, :]) / var
            prob = self.joint_posterior(logits, strength)
            mu = prob @ cent
            x0 = ((1 - a) * mu + np.sqrt(a) * sig2 * x) / var
            eps = (x - np.sqrt(a) * x0) / np.sqrt(1 - a)
            x = (np.sqrt(an) * x0 + np.sqrt(1 - an) * eps).astype(np.float32)
            trace.append(np.stack([prob[:, u:v].sum(1) for u, v in zip(idx[:-1], idx[1:])], axis=1))
        bands = np.stack([prob[:, u:v] @ self.profiles[u:v] for u, v in zip(idx[:-1], idx[1:])], axis=1)
        return x, bands, np.array(trace), prob

    def render(self, z, slots, T, seed):
        P = self.pca.inverse_transform(z).reshape(len(z), L, F)
        out = np.zeros((T, F), np.float32)
        wt = np.zeros(T, np.float32)
        w = np.hanning(L + 2)[1:-1].astype(np.float32)
        for i, p in zip(slots, P):
            out[i:i + L] += p * w[:, None]
            wt[i:i + L] += w
        M = np.expm1(np.clip(out / np.maximum(wt[:, None], 1e-9), 0, 10)) / 5
        rng = np.random.default_rng(seed)
        Z = M * np.exp(2j * np.pi * rng.random(M.shape)).astype(np.complex64)
        prev = None
        for _ in range(GL_ITER):
            Y = stft(istft(Z))[:len(M)]
            Y2 = Y if prev is None else Y - .7 * prev
            Z = M * Y2 / np.maximum(abs(Y2), 1e-9)
            prev = Y
        return istft(Z), P


def spatial_motion(ts, anchor):
    """FIXED component: three positions rotating once per 18 s (prescribed, not attention)."""
    return .83 * np.sin(2 * np.pi * ((ts[:, None] + anchor * ROTATION_S) / ROTATION_S
                                     + np.arange(3)[None, :] / 3))


def spatialize(y, bands, ts, anchor, width=1.0):
    """Band weights come from the posterior; positions from spatial_motion().
    Left/right = mid +- side, so the mono sum is exactly the mid signal."""
    Z = stft(y)
    t = np.arange(len(Z)) * H / SR
    pos = spatial_motion(ts, anchor)
    weights = bands / np.maximum(bands.sum(axis=1, keepdims=True), 1e-10)
    pb = ndi.gaussian_filter1d((weights * pos[:, :, None]).sum(axis=1), 2, axis=0)
    pb = np.stack([np.interp(t, ts, pb[:, j]) for j in range(pb.shape[1])], axis=1)
    mids = (PAN_EDGES[:-1] + PAN_EDGES[1:] - 1) / 2
    pan = np.stack([np.interp(np.arange(F), mids, row) for row in pb]).astype(np.float32)
    side = istft(Z * pan * POC_WIDTH)[:len(y)]
    if width != 1.0:
        side = side * np.float32(width)
    return np.column_stack([y + side, y - side])


def coupling_profile(mode, n):
    u = (np.arange(n) + 0.5) / n
    if mode == "constant":
        return np.ones(n)
    if mode == "arch":
        w = np.sin(np.pi * u) ** 4
    elif mode == "inverse":
        w = np.cos(np.pi * u) ** 4
    else:
        raise ValueError(mode)
    return .15 + .85 * w / w.mean()


def slot_grid(dur):
    slots = np.arange(0, max(1, int(np.ceil((dur * SR / H + 1 - L) / STR))) + 1) * STR
    return slots, slots[-1] + L, (slots + (L - 1) / 2) * H / SR


def make_gesture(tri, dur, anchor, mode, strength, seed_noise, seed_phase, width=1.0):
    """One gesture, diffused jointly over its whole duration. Returns (stereo, trace)."""
    slots, T, ts = slot_grid(dur)
    base = tri.priors(ts, dur, anchor)
    curve = coupling_profile(mode, len(ts) - 1)
    if strength != 1.0:
        curve = curve * strength
    z, bands, trace, prob = tri.diffuse(base, seed_noise, curve)
    y, P = tri.render(z, slots, T, seed_phase)
    stereo = spatialize(y, bands, ts, anchor, width)[:round(dur * SR)]
    n = min(int(FADE_S * SR), len(stereo) // 4)
    f = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    stereo[:n] *= f[:, None]
    stereo[-n:] *= f[::-1, None]
    overlap = np.array([np.mean((P[i, STR:] - P[i + 1, :L - STR]) ** 2) for i in range(len(P) - 1)])
    return stereo, dict(ts=ts, coupling=curve, branch_trace=trace, prob=prob, latent=z,
                        overlap=overlap, base=base, bands=bands)


def window_levels(stereo):
    win = int(.06 * SR)
    lev = [db(rms(stereo[i:i + win])) for i in range(0, len(stereo) - win + 1, win)]
    return lev if lev else [db(rms(stereo))]


# ============================================================
# REGRESSION - the POC run, through the functions above
# ============================================================

def read_mono_poc(path):
    y, s = sf.read(path, dtype="float32", always_2d=True)
    g = gcd(s, SR)
    return sig.resample_poly(y.mean(axis=1), SR // g, s // g).astype(np.float32)


def regression(voice, cello, accordion, outdir, reference=None):
    os.makedirs(outdir, exist_ok=True)
    print("Regression: original analysis, seeds, gain and rendering of the POC")
    raw, stats = OrderedDict(), OrderedDict()
    tri = Triplet([Source(read_mono_poc(p), os.path.basename(p)) for p in (voice, cello, accordion)])
    with threadpool_limits(limits=THREADS):
        for j, dur, anchor in [(2, 5., .59), (3, 8., .16)]:
            for mode in PROFILES:
                name = "%02ds_%s" % (int(dur), mode)
                stereo, t = make_gesture(tri, dur, anchor, mode, 1.0, 923 + j, 190 + j)
                raw[name] = stereo
                a = t["prob"].argmax(1)
                mass, ov, env = t["branch_trace"][-1], t["overlap"], window_levels(stereo)
                third = np.array_split(np.arange(len(ov)), 3)
                stats[name] = dict(
                    duration=dur, coupling_min=float(t["coupling"].min()), coupling_max=float(t["coupling"].max()),
                    coupling_mean=float(t["coupling"].mean()), overlap_logspec_mse=float(ov.mean()),
                    overlap_mse_thirds=[float(ov[ix].mean()) for ix in third],
                    dominant_branch_switch_rate=float(np.mean(tri.bid[a][1:] != tri.bid[a][:-1])),
                    branch_mass_accordion_voice_cello=mass.mean(0).tolist(),
                    window_rms_p90_p10_db=float(np.percentile(env, 90) - np.percentile(env, 10)),
                    raw_rms=float(rms(stereo)))
                ts = t["ts"]
                np.savez_compressed(
                    os.path.join(outdir, name + "_trace.npz"), slot_time=ts, edge_time=(ts[:-1] + ts[1:]) / 2,
                    coupling=t["coupling"], branch_trace=t["branch_trace"], dominant_component=a, latent=t["latent"],
                    overlap_mse=ov, attention_prior=t["base"],
                    posterior_effective_components=1 / np.maximum(np.sum(t["prob"] ** 2, axis=1), 1e-12))
                print("  %s  overlap MSE %.4f" % (name, ov.mean()))
    target = min(10 ** (-30 / 20), min(.85 * rms(y) / np.max(np.abs(y)) for y in raw.values()))
    rendered = {}
    for name, y in raw.items():
        gain = target / max(rms(y), 1e-12)
        out = y * gain
        rendered[name] = out
        sf.write(os.path.join(outdir, name + ".wav"), out, SR, subtype="PCM_24")
        stats[name].update(output_rms_dbfs=db(rms(out)), peak_dbfs=db(np.max(abs(out))), gain_db=db(gain))
    sil = np.zeros((int(SR * 1.25), 2), np.float32)
    for d in (5, 8):
        reel = np.concatenate([x for m in PROFILES for x in (sil, rendered["%02ds_%s" % (d, m)])] + [sil])
        sf.write(os.path.join(outdir, "%02ds_comparison.wav" % d), reel, SR, subtype="PCM_24")
    with open(os.path.join(outdir, "summary.json"), "w", encoding="utf-8") as f:
        json.dump(stats, f, indent=2)
    if reference:
        print("Comparison with %s" % reference)
        for name in raw:
            a, _ = sf.read(os.path.join(reference, name + ".wav"))
            b, _ = sf.read(os.path.join(outdir, name + ".wav"))
            u = np.load(os.path.join(reference, name + "_trace.npz"))
            v = np.load(os.path.join(outdir, name + "_trace.npz"))
            if a.shape != b.shape:
                print("  %s  LENGTH DIFFERS" % name)
                continue
            e = np.max(np.abs(a - b))
            snr = "identical" if e == 0 else "%.1f dB" % (10 * np.log10(np.sum(a * a) / np.sum((a - b) ** 2)))
            print("  %s  audio SNR %s | dominant components differing %d of %d | latent max diff %.2g"
                  % (name, snr, int(np.sum(u["dominant_component"] != v["dominant_component"])),
                     len(u["dominant_component"]), np.max(np.abs(u["latent"] - v["latent"]))))
    print("DONE")


# ============================================================
# CORPUS
# ============================================================

def scan_folder(folder):
    root = os.path.abspath(folder)
    out = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if not d.startswith(".") and d != "__MACOSX"]
        for fn in filenames:
            if not fn.startswith(".") and os.path.splitext(fn)[1].lower() in EXTS:
                p = os.path.join(dirpath, fn)
                out.append((unicodedata.normalize("NFC", os.path.relpath(p, root).replace(os.sep, "/")), p))
    # sorted by normalised relative name: independent of the file system's own order
    return sorted(out)


def segment_bounds(frames, rate, max_s):
    """Whole recording if it fits, otherwise equal contiguous excerpts (at most 24)."""
    if frames <= max_s * rate:
        return [(0, frames)]
    n = int(math.ceil(frames / (max_s * rate)))
    cuts = [int(round(frames * i / n)) for i in range(n + 1)]
    segs = list(zip(cuts[:-1], cuts[1:]))
    if n > MAX_SEGMENTS:
        segs = [segs[int(i)] for i in np.linspace(0, n - 1, MAX_SEGMENTS)]
    return segs


def read_segment(path, start, stop):
    """Mono 24 kHz signal of one excerpt, as in the POC (mean of the channels).
    If the channels cancel each other, the loudest channel is used instead."""
    with sf.SoundFile(path) as h:
        rate = h.samplerate
        if start:
            h.seek(start)
        a = h.read(stop - start, dtype="float32", always_2d=True)
    note = ""
    if not np.all(np.isfinite(a)):
        a = np.nan_to_num(a, nan=0.0, posinf=0.0, neginf=0.0)
        note = "invalid sample values replaced by zero"
    y = a.mean(axis=1)
    if a.shape[1] > 1:
        ch = np.sqrt(np.mean(a * a, axis=0))
        if ch.max() > 0 and rms(y) < 0.1 * ch.max():
            y = a[:, int(np.argmax(ch))]
            note = "channels cancel in mono; the loudest channel is used"
    g = gcd(rate, SR)
    return sig.resample_poly(y, SR // g, rate // g).astype(np.float32), note


def analyse_file(path, P):
    """Compact analysis of one recording: descriptors per excerpt, no patches."""
    try:
        if os.path.getsize(path) == 0:
            return dict(error="empty file")
        with sf.SoundFile(path) as h:
            frames, rate, channels = h.frames, h.samplerate, h.channels
    except Exception as e:
        return dict(error="cannot be decoded (%s)" % str(e).split("\n")[0].split(": ")[-1])
    if frames < MIN_SOURCE_S * rate:
        return dict(error="shorter than %.2f s" % MIN_SOURCE_S)
    segs, raws, notes = [], [], []
    digest = hashlib.sha256()
    for a, b in segment_bounds(frames, rate, P["max_source_s"]):
        try:
            y, note = read_segment(path, a, b)
        except Exception as e:
            return dict(error="reading failed (%s)" % str(e).split("\n")[0])
        if len(y) < MIN_SOURCE_S * SR or np.max(np.abs(y)) < 1e-4:
            continue
        digest.update(np.round(y * 8192).astype(np.int16).tobytes())
        raws.append(raw_descriptors(cut_patches(log_spectrogram(y))[0]).astype(np.float64))
        segs.append((a, b))
        if note and note not in notes:
            notes.append(note)
    if not segs:
        return dict(error="silent")
    return dict(error="", duration=frames / rate, rate=rate, channels=channels, segs=segs, raws=raws,
                notes=notes, digest=digest.hexdigest())


def stable_hash(obj):
    return hashlib.sha256(json.dumps(obj, sort_keys=True).encode("utf-8")).hexdigest()


def analysis_settings(P):
    return dict(schema=CACHE_SCHEMA, sr=SR, n=N, h=H, l=L, str=STR, rms=SOURCE_RMS,
                max_source=round(P["max_source_s"], 4), segs=MAX_SEGMENTS, min=MIN_SOURCE_S,
                numpy=np.__version__, scipy=scipy.__version__, sndfile=sf.__libsndfile_version__)


class Cache:
    """One folder per corpus: index.json, one npz per recording, stored shared bases.
    Entries are used only if file size, modification time and all settings match."""

    def __init__(self, corpus, P):
        self.dir, self.index, self.new = "", {}, {}
        self.reused = self.analysed = self.removed = 0
        self.settings = analysis_settings(P)
        if P["cache_mode"] == "temporary":
            return
        root = P["cache_dir"] or os.path.join(os.path.expanduser("~"), ".praat_audiotools",
                                              "relational_gesture_cache")
        d = os.path.join(os.path.abspath(root),
                         stable_hash(os.path.normcase(os.path.abspath(corpus)))[:16])
        try:
            if P["cache_mode"] == "rebuild" and os.path.isfile(os.path.join(d, "index.json")):
                shutil.rmtree(d, ignore_errors=True)
            os.makedirs(d, exist_ok=True)
        except OSError as e:
            warn("cache not available (%s)" % e)
            return
        self.dir = d
        try:
            with open(os.path.join(d, "index.json"), encoding="utf-8") as f:
                blob = json.load(f)
            if blob["settings"] == self.settings:
                self.index = blob["files"]
            else:
                print("  Cache made with other settings: recordings are analysed again")
        except FileNotFoundError:
            pass
        except Exception:
            warn("unreadable cache index ignored; recordings are analysed again")

    def get(self, rel, path, P):
        st = os.stat(path)
        stamp = [int(st.st_size), int(st.st_mtime_ns)]
        ent = self.index.get(rel)
        if ent and ent["stamp"] == stamp:
            try:
                a = dict(ent["meta"])
                if not a["error"]:
                    with np.load(os.path.join(self.dir, ent["file"])) as z:
                        a["raws"] = [z["r%d" % i] for i in range(len(a["segs"]))]
                    a["segs"] = [tuple(s) for s in a["segs"]]
                self.new[rel] = ent
                self.reused += 1
                return a, stamp
            except Exception:
                pass        # damaged entry: analyse again
        a = analyse_file(path, P)
        self.analysed += 1
        if self.dir:
            fn = stable_hash([rel, stamp])[:24] + ".npz"
            meta = {k: v for k, v in a.items() if k != "raws"}
            try:
                if not a["error"]:
                    self._save(fn, {"r%d" % i: r for i, r in enumerate(a["raws"])})
                self.new[rel] = dict(stamp=stamp, file=fn, meta=meta)
            except OSError as e:
                warn("cache entry not written (%s)" % e)
        return a, stamp

    def _save(self, fn, arrays):
        tmp = os.path.join(self.dir, "tmp-%d.npz" % os.getpid())
        np.savez(tmp, **arrays)
        os.replace(tmp, os.path.join(self.dir, fn))

    def close(self):
        if not self.dir:
            return
        self.removed = len(set(self.index) - set(self.new))
        try:
            tmp = os.path.join(self.dir, "index.tmp-%d" % os.getpid())
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(dict(settings=self.settings, files=self.new), f)
            os.replace(tmp, os.path.join(self.dir, "index.json"))
            keep = {e["file"] for e in self.new.values()}
            for fn in os.listdir(self.dir):
                if fn.endswith(".npz") and not fn.startswith("basis_") and fn not in keep:
                    os.remove(os.path.join(self.dir, fn))
        except OSError as e:
            warn("cache index not written (%s)" % e)


class Corpus:
    def __init__(self, folder, P):
        if not os.path.isdir(folder):
            fail("Corpus folder not found: %s" % folder)
        files = scan_folder(folder)
        if not files:
            fail("No WAV, AIFF, FLAC or MP3 files in the corpus folder: %s" % folder)
        print("[1/3] Corpus: %d audio file(s)" % len(files))
        self.P, self.items, self.skipped = P, [], []
        self.cache = Cache(folder, P)
        seen = {}
        for i, (rel, path) in enumerate(files, 1):
            a, stamp = self.cache.get(rel, path, P)
            if not a["error"] and a["digest"] in seen:
                a = dict(error="same audio as %s" % seen[a["digest"]])
            if a["error"]:
                self.skipped.append((rel, a["error"]))
                warn("skipped %s: %s" % (rel, a["error"]))
                continue
            seen[a["digest"]] = rel
            for note in a["notes"]:
                warn("%s: %s" % (rel, note))
            a.update(rel=rel, path=path, stamp=stamp)
            self.items.append(a)
            if i % 20 == 0:
                print("  %d / %d" % (i, len(files)))
        self.cache.close()
        c = self.cache
        print("  usable %d, skipped %d | cache %s: %d reused, %d analysed, %d obsolete removed"
              % (len(self.items), len(self.skipped), P["cache_mode"], c.reused, c.analysed, c.removed))
        if len(self.items) < 3:
            fail("At least three different usable recordings are needed; found %d.%s"
                 % (len(self.items), "".join("\n  skipped %s: %s" % s for s in self.skipped[:10])))
        self._distances()
        self._sources = OrderedDict()
        self._triplets = OrderedDict()
        self.basis = self._shared_basis() if P["representation"] == "shared" else None

    # ---- acoustic distance between recordings (used for selection only) ----
    def _distances(self):
        """Median and spread of the 14 descriptors of each recording, scaled across the
        corpus; spectrum, dynamics, brightness and flux count equally."""
        X = []
        for it in self.items:
            r = np.concatenate(it["raws"])
            lo, mid, hi = np.percentile(r, [10, 50, 90], axis=0)
            X.append(np.r_[mid, hi - lo])
        X = np.array(X)
        scale = np.maximum(X.std(0), 1e-6)
        X = np.clip((X - np.median(X, axis=0)) / scale, -4, 4)
        w = np.r_[np.full(8, 1 / 8), np.full(3, 1 / 3), np.full(2, 1 / 2), 1.0]
        X = X * np.sqrt(np.r_[w, w] / 8)
        self.dist = np.sqrt(((X[:, None] - X[None]) ** 2).sum(2))
        n = len(X)
        iu = np.triu_indices(n, 1)
        order = np.argsort(np.argsort(self.dist[iu], kind="stable"), kind="stable")
        self.rank = np.zeros((n, n))
        self.rank[iu] = order / max(len(order) - 1, 1)
        self.rank += self.rank.T

    # ---- sources and triplets (small LRU stores keep memory bounded) ----
    def source(self, i, s):
        key = (i, s)
        if key not in self._sources:
            it = self.items[i]
            y, _ = read_segment(it["path"], *it["segs"][s])
            self._sources[key] = Source(y, it["rel"], it["raws"][s])
            while len(self._sources) > 6:
                self._sources.popitem(last=False)
        self._sources.move_to_end(key)
        return self._sources[key]

    def triplet(self, trio):
        if trio not in self._triplets:
            while len(self._triplets) >= 2:
                self._triplets.popitem(last=False)
            self._triplets[trio] = Triplet([self.source(i, s) for i, s in trio], self.basis)
        self._triplets.move_to_end(trio)
        return self._triplets[trio]

    # ---- optional: one PCA for the whole corpus ----
    def _shared_basis(self):
        """Bounded pool of evenly spaced patches. No recording supplies more than the
        median recording does, so long files cannot dominate the basis."""
        counts = np.array([sum(len(r) for r in it["raws"]) for it in self.items])
        q = int(np.median(counts))
        while np.minimum(counts, q).sum() > self.P["pca_pool"] and q > 4:
            q = int(q * 0.95)
        path = ""
        if self.cache.dir:
            key = stable_hash([self.cache.settings, sklearn.__version__, q,
                               [[it["rel"], it["stamp"]] for it in self.items]])[:24]
            path = os.path.join(self.cache.dir, "basis_%s.npz" % key)
            if os.path.isfile(path):
                try:
                    with np.load(path) as z:
                        print("  Shared basis: from cache")
                        return LinearBasis(z["mean"], z["components"], z["variance"], z["explained"])
                except Exception:
                    pass
        pool = []
        for i, it in enumerate(self.items):
            pick = np.unique(np.linspace(0, counts[i] - 1, min(q, counts[i])).astype(int))
            base = 0
            for s, r in enumerate(it["raws"]):
                here = pick[(pick >= base) & (pick < base + len(r))] - base
                base += len(r)
                if len(here):
                    y, _ = read_segment(it["path"], *it["segs"][s])
                    D = log_spectrogram(y)
                    pool.append(np.stack([D[k * STR:k * STR + L] for k in here]).reshape(len(here), -1))
        X = np.concatenate(pool)
        del pool
        pca, _ = fit_pca(X)
        ex = float(pca.explained_variance_ratio_.sum())
        print("  Shared basis: %d patches from %d recordings (at most %d each), %.1f%% of variance"
              % (len(X), len(self.items), q, 100 * ex))
        b = LinearBasis(pca.mean_.astype(np.float32), pca.components_.astype(np.float32),
                        pca.explained_variance_, ex)
        if path:
            for fn in os.listdir(self.cache.dir):
                if fn.startswith("basis_"):
                    os.remove(os.path.join(self.cache.dir, fn))
            self.cache._save(os.path.basename(path), dict(mean=b.mean, components=b.components,
                                                         variance=pca.explained_variance_, explained=ex))
        return b


# ============================================================
# PLAN - triplets, durations, profiles, breath
# ============================================================

def stream(seed, *tags):
    """Independent random stream; gesture i does not depend on how many follow it."""
    return np.random.default_rng([int(seed)] + [int(t) for t in tags])


class Selector:
    """Chooses three different recordings per gesture.
    random    every triplet equally likely
    similar   three recordings close to each other
    contrast  three recordings far from each other
    balanced  two close recordings and a third far from both
    The three distances are corpus ranks (0 closest pair ... 1 farthest pair). One
    triplet is drawn from the best tenth (at least 8), least used recordings first."""

    def __init__(self, corpus, mode, seed):
        n = len(corpus.items)
        self.rng = stream(seed, 1)
        if n <= 40:
            tri = np.array(list(itertools.combinations(range(n), 3)))
        else:
            r = stream(seed, 2)
            tri = np.unique(np.sort(np.array([r.choice(n, 3, replace=False) for _ in range(12000)]), axis=1), axis=0)
        R = corpus.rank
        d = np.sort(np.stack([R[tri[:, 0], tri[:, 1]], R[tri[:, 0], tri[:, 2]], R[tri[:, 1], tri[:, 2]]], 1), axis=1)
        if mode == "random":
            pool = np.arange(len(tri))
        else:
            score = {"similar": -d[:, 2] - .5 * d.mean(1), "contrast": d[:, 0] + .5 * d.mean(1),
                     "balanced": d[:, 1] - d[:, 0]}[mode]
            pool = np.argsort(-score, kind="stable")[:max(8, len(tri) // 10)]
        self.tri, self.pool, self.mode = tri, pool, mode
        self.uses = np.zeros(n)
        self.count = np.zeros(len(tri))

    def next(self):
        c = self.count[self.pool]
        cand = self.pool[c == c.min()]
        if self.mode != "random":
            u = self.uses[self.tri[cand]].sum(1)
            cand = cand[u == u.min()]
        t = cand[int(self.rng.integers(len(cand)))]
        self.count[t] += 1
        self.uses[self.tri[t]] += 1
        # The order decides the direction of the cycle and the spatial phases
        return [int(v) for v in self.rng.permutation(self.tri[t])]


def make_plan(corpus, P):
    sel = Selector(corpus, P["selection"], P["seed"])
    prng = stream(P["seed"], 3)
    block, plan = [], []
    for g in range(P["n_gestures"]):
        r = stream(P["seed"], 10, g)
        trio = []
        for i in sel.next():
            trio.append((i, int(r.integers(len(corpus.items[i]["segs"])))))
        dur = math.exp(r.uniform(math.log(P["min_dur"]), math.log(P["max_dur"])))
        dur = min(max(round(dur * SR) / SR, P["min_dur"]), P["max_dur"])
        if P["profile"] == "mixed":
            if not block:
                block = [PROFILES[int(k)] for k in prng.permutation(3)]
            mode = block.pop(0)
        else:
            mode = P["profile"]
        plan.append(dict(trio=tuple(trio), duration=dur, anchor=float(r.uniform()), profile=mode,
                         seed_noise=int(r.integers(2 ** 31)), seed_phase=int(r.integers(2 ** 31)),
                         silence=round(float(r.uniform(P["min_silence"], P["max_silence"])) * SR)))
    return plan


def expand(stereo, amount):
    """Optional downward expansion, stereo-linked: levels below the gesture's own 80th
    percentile are lowered by at most 12 dB. Never raises the level."""
    env = np.sqrt(np.maximum(ndi.uniform_filter1d(np.mean(stereo ** 2, axis=1), int(.06 * SR), mode="nearest"), 1e-24))
    e = 20 * np.log10(np.maximum(env, 1e-12))
    g = np.clip(amount * (e - np.percentile(e, 80)), -12, 0)
    g = ndi.gaussian_filter1d(g, .015 * SR, mode="nearest")
    return (stereo * 10 ** (g[:, None] / 20)).astype(np.float32)


# ============================================================
# OUTPUT
# ============================================================

def rounded(x, n=5):
    return [float("%.*g" % (n, v)) for v in np.asarray(x, dtype=float).ravel()]


def measure(stereo, t, tri):
    mid, side = stereo.mean(axis=1), (stereo[:, 0] - stereo[:, 1]) / 2
    env = window_levels(stereo)
    ov = t["overlap"]
    third = [ov[ix] for ix in np.array_split(np.arange(len(ov)), 3) if len(ix)]
    cost = tri.cost
    a = t["prob"].argmax(1)
    c = np.corrcoef(stereo.T)[0, 1] if stereo.std() > 0 else 1.0
    return dict(
        rms_dbfs=db(rms(stereo)), peak_dbfs=db(np.max(np.abs(stereo))),
        internal_dynamic_range_db=float(np.percentile(env, 90) - np.percentile(env, 10)),
        overlap_mse=float(ov.mean()), overlap_mse_thirds=[float(x.mean()) for x in third],
        overlap_cost=float(np.mean(cost[a[:-1], a[1:]])),
        source_switch_rate=float(np.mean(tri.bid[a][1:] != tri.bid[a][:-1])),
        effective_components=float(np.median(1 / np.maximum(np.sum(t["prob"] ** 2, axis=1), 1e-12))),
        side_to_mid_db=db(rms(side) / max(rms(mid), 1e-12)), left_right_correlation=float(c),
        mono_level_change_db=db(rms(mid) / max(rms(stereo), 1e-12)))


def textgrid(total, parts):
    """parts: list of (t0, t1, [gesture, triplet, profile]) covering 0..total."""
    q = lambda s: '"' + str(s).replace('"', '""') + '"'
    out = ['File type = "ooTextFile"', 'Object class = "TextGrid"', "", "xmin = 0", "xmax = %.12g" % total,
           "tiers? <exists>", "size = 3", "item []:"]
    for k, name in enumerate(("gestures", "triplets", "coupling")):
        out += ["    item [%d]:" % (k + 1), '        class = "IntervalTier"', "        name = " + q(name),
                "        xmin = 0", "        xmax = %.12g" % total, "        intervals: size = %d" % len(parts)]
        for j, (a, b, lab) in enumerate(parts, 1):
            out += ["        intervals [%d]:" % j, "            xmin = %.12g" % a, "            xmax = %.12g" % b,
                    "            text = " + q(lab[k])]
    return "\n".join(out) + "\n"


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def write_tsv(path, header, rows):
    clean = lambda v: ("%.6g" % v) if isinstance(v, float) else str(v).replace("\t", " ").replace('"', " ") or "-"
    write_text(path, "\n".join(["\t".join(header)] + ["\t".join(clean(v) for v in r) for r in rows]) + "\n")


def short(rel):
    return os.path.splitext(rel.rsplit("/", 1)[-1])[0]


def run(P):
    t_start = time.time()
    out = os.path.abspath(P["out_dir"])
    os.makedirs(out, exist_ok=True)
    corpus = Corpus(P["corpus"], P)
    if P["strength"] > 2:
        warn("coupling strength above 2 can let one source take over the gesture")
    if P["selection"] != "random" and len(corpus.items) == 3:
        warn("the corpus holds exactly three recordings: every selection mode gives the same triplet")
    plan = make_plan(corpus, P)
    print("[2/3] %d gesture(s), %s selection, %s representation" % (len(plan), P["selection"], P["representation"]))
    audio, gestures = [], []
    for g, pl in enumerate(plan, 1):
        t0 = time.time()
        tri = corpus.triplet(pl["trio"])
        with threadpool_limits(limits=THREADS):
            stereo, t = make_gesture(tri, pl["duration"], pl["anchor"], pl["profile"], P["strength"],
                                     pl["seed_noise"], pl["seed_phase"], P["width"])
        if P["expansion"] > 0:
            stereo = expand(stereo, P["expansion"])
        m = measure(stereo, t, tri)
        final = t["branch_trace"][-1]                      # slots x (C, A, B)
        mass = final[:, [1, 2, 0]]                         # -> A, B, C
        names = [corpus.items[i]["rel"] for i, _ in pl["trio"]]
        share = mass.mean(0)
        if share.max() > 0.9:
            warn("gesture %d: %s holds %.0f%% of the computed responsibility" % (g, names[int(share.argmax())], 100 * share.max()))
        if min(s.duration for s in tri.src) < pl["duration"]:
            m["query_stretched"] = [n for n, s in zip(names, tri.src) if s.duration < pl["duration"]]
        srcs = []
        for letter, (i, s), src in zip("ABC", pl["trio"], tri.src):
            it = corpus.items[i]
            a0, a1 = it["segs"][s]
            srcs.append(dict(role=letter, file=it["rel"], excerpt_start_s=round(a0 / it["rate"], 4),
                             excerpt_end_s=round(a1 / it["rate"], 4), patches=len(src.flat)))
        tag = lambda p: dict(zip(("query", "key", "value"), ("ABC"[j] for j in p)))
        gestures.append(dict(
            index=g, duration_s=len(stereo) / SR, samples=len(stereo), sources=srcs,
            pathways=[tag(p) for p in PATHS], coupling_profile=PROFILE_NAMES[pl["profile"]],
            coupling_strength=P["strength"], query_anchor=pl["anchor"],
            seeds=dict(noise=pl["seed_noise"], phase=pl["seed_phase"]),
            pca_components=int(tri.cent.shape[1]), pca_variance=round(tri.explained, 5),
            source_responsibility=dict(zip("ABC", rounded(share, 4))), measures=m,
            trajectories=dict(
                slot_time_s=rounded(t["ts"], 6), coupling_at_edges=rounded(t["coupling"]),
                overlap_mse_at_edges=rounded(t["overlap"]),
                responsibility_A=rounded(mass[:, 0], 4), responsibility_B=rounded(mass[:, 1], 4),
                responsibility_C=rounded(mass[:, 2], 4),
                level_db_60ms=[round(v, 2) for v in window_levels(stereo)],
                fixed_motion_A=rounded(spatial_motion(t["ts"], pl["anchor"])[:, 1], 4),
                fixed_motion_B=rounded(spatial_motion(t["ts"], pl["anchor"])[:, 2], 4),
                fixed_motion_C=rounded(spatial_motion(t["ts"], pl["anchor"])[:, 0], 4))))
        audio.append(stereo.astype(np.float32))
        print("  gesture %d/%d  %.2f s  %-25s %s  (%.1f s)" % (
            g, len(plan), pl["duration"], PROFILE_NAMES[pl["profile"]], " | ".join(short(n) for n in names), time.time() - t0))

    # ---- one gain for everything: relations between gestures are untouched ----
    print("[3/3] Writing")
    peak = max(float(np.max(np.abs(a))) for a in audio)
    asked = 10 ** (P["gain_db"] / 20)
    gain = min(asked, PEAK_CEILING / max(peak, 1e-9))
    if gain < asked:
        warn("output gain reduced from %.2f to %.2f dB so that the loudest gesture peaks at -1 dBFS" % (P["gain_db"], db(gain)))
    files, parts, chunks, pos = [], [], [], 0
    for g, (a, info, pl) in enumerate(zip(audio, gestures, plan)):
        a *= np.float32(gain)
        info["measures"]["rms_dbfs"] += db(gain)
        info["measures"]["peak_dbfs"] += db(gain)
        info["trajectories"]["level_db_60ms"] = [round(v + db(gain), 2) for v in info["trajectories"]["level_db_60ms"]]
        fn = "gesture_%02d_%s_%.2fs.wav" % (g + 1, PROFILE_NAMES[pl["profile"]].replace(" ", "_"), pl["duration"])
        files.append(fn)
        info["file"] = fn
        info["sequence_start_s"] = pos / SR
        lab = " | ".join("%s=%s" % (s["role"], short(s["file"])) for s in info["sources"])
        parts.append((pos / SR, (pos + len(a)) / SR,
                      ["G%d" % (g + 1), lab, "%s x%.2f" % (info["coupling_profile"], P["strength"])]))
        chunks.append(a)
        pos += len(a)
        info["silence_after_s"] = 0.0
        if g < len(audio) - 1 and pl["silence"] > 0:
            chunks.append(np.zeros((pl["silence"], 2), np.float32))
            parts.append((pos / SR, (pos + pl["silence"]) / SR, ["silence", "", ""]))
            pos += pl["silence"]
            info["silence_after_s"] = pl["silence"] / SR
    total = pos / SR

    # Every export gets a folder of its own, so no run overwrites another.
    export = ""
    if P["export_dir"]:
        name = "Relational_Gestures_seed%d_%s" % (P["seed"], time.strftime("%Y%m%d_%H%M%S"))
        export, k = os.path.join(os.path.abspath(P["export_dir"]), name), 2
        while os.path.exists(export):
            export, k = os.path.join(os.path.abspath(P["export_dir"]), "%s_%d" % (name, k)), k + 1
    targets = [out] + ([export] if export else [])
    for d in targets:
        os.makedirs(d, exist_ok=True)
        if (P["export_gestures"] and (d == export or not export)) or (d == out and not P["sequence"]):
            for fn, a in zip(files, audio):
                sf.write(os.path.join(d, fn), a, SR, subtype="PCM_24")
        if P["sequence"]:
            sf.write(os.path.join(d, "listening_sequence.wav"), np.concatenate(chunks), SR, subtype="PCM_24")
            write_text(os.path.join(d, "listening_sequence.TextGrid"), textgrid(total, parts))

    elapsed = time.time() - t_start
    settings = {k: P[k] for k in DEFAULTS if k not in ("out_dir", "export_dir", "cache_dir")}
    trace = dict(
        tool="Relational Gesture Diffusion", engine=ENGINE_VERSION,
        method="approximate coupled empirical mixture diffusion; not a trained neural model",
        settings=settings, core=dict(sample_rate=SR, fft=N, hop=H, patch_frames=L, patch_hop=STR, pca=N_PCA,
                                     attention_temperature=TEMPERATURE, sigma=SIGMA, steps=STEPS,
                                     candidates_per_source=CANDIDATES, griffin_lim=GL_ITER, rotation_s=ROTATION_S),
        versions=dict(python=sys.version.split()[0], numpy=np.__version__, scipy=scipy.__version__,
                      sklearn=sklearn.__version__),
        notes=["source_responsibility is a computed posterior share, not perceptual recognition of a source",
               "fixed_motion_* is the prescribed 18 s rotation; the posterior supplies only its weights per band"],
        corpus=dict(folder=os.path.abspath(P["corpus"]), usable=len(corpus.items),
                    skipped=[dict(file=a, reason=b) for a, b in corpus.skipped]),
        common_gain_db=db(gain), sequence_duration_s=total if P["sequence"] else None,
        warnings=WARNINGS, gestures=gestures)
    lines = ["RELATIONAL GESTURE DIFFUSION  %s" % ENGINE_VERSION, "",
             "Corpus       %s" % os.path.abspath(P["corpus"]),
             "             %d usable recordings, %d skipped" % (len(corpus.items), len(corpus.skipped)),
             "Selection    %s | representation %s" % (P["selection"], P["representation"]),
             "Coupling     %s, strength %.2f" % (P["profile"], P["strength"]),
             "Seed         %d | stereo width %.2f | common gain %.2f dB" % (P["seed"], P["width"], db(gain)), ""]
    for i in gestures:
        m, r = i["measures"], i["source_responsibility"]
        lines += ["Gesture %d   %.3f s   starts at %.3f s   %s" % (i["index"], i["duration_s"], i["sequence_start_s"], i["coupling_profile"])]
        for s in i["sources"]:
            ex = "" if s["excerpt_start_s"] == 0 else "  (excerpt %.1f-%.1f s)" % (s["excerpt_start_s"], s["excerpt_end_s"])
            lines += ["    %s  %3.0f%%  %s%s" % (s["role"], 100 * r[s["role"]], s["file"], ex)]
        lines += ["    level %.1f dBFS, peak %.1f, internal range %.1f dB" % (m["rms_dbfs"], m["peak_dbfs"], m["internal_dynamic_range_db"]),
                  "    overlap MSE by thirds: %s   side/mid %.1f dB, L/R correlation %.2f" % (
                      "  ".join("%.3f" % v for v in m["overlap_mse_thirds"]), m["side_to_mid_db"], m["left_right_correlation"]),
                  "    followed by %.3f s of silence" % i["silence_after_s"], ""]
    lines += ["Percentages are computed posterior shares, not a statement about what is recognised by ear."]
    if WARNINGS:
        lines += ["", "Notes:"] + ["  - " + w for w in WARNINGS]
    for d in targets:
        write_text(os.path.join(d, "trace.json"), json.dumps(trace, indent=1, ensure_ascii=False))
        write_text(os.path.join(d, "summary.txt"), "\n".join(lines) + "\n")

    # ---- tables for the Praat drawing ----
    write_tsv(os.path.join(out, "viz_gestures.tsv"),
              ["t0", "t1", "profile", "A", "B", "C", "sA", "sB", "sC", "file"],
              [[i["sequence_start_s"], i["sequence_start_s"] + i["duration_s"], i["coupling_profile"]]
               + [short(s["file"]) for s in i["sources"]] + [i["source_responsibility"][c] for c in "ABC"] + [i["file"]]
               for i in gestures])
    n_slots = sum(len(i["trajectories"]["slot_time_s"]) for i in gestures)
    step = max(1, int(math.ceil(n_slots / 1500)))
    rows = []
    for i in gestures:
        tr, n = i["trajectories"], len(i["trajectories"]["slot_time_s"])
        e_c, e_o = np.array(tr["coupling_at_edges"]), np.array(tr["overlap_mse_at_edges"])
        R = np.array([tr["responsibility_" + c] for c in "ABC"])
        for k in range(0, n, step):
            j = min(n, k + step)
            u, v = k / n * i["duration_s"], j / n * i["duration_s"]
            ee = slice(min(k, n - 2), max(min(j, n - 1), min(k, n - 2) + 1))
            rows.append([i["index"], i["sequence_start_s"] + u, i["sequence_start_s"] + v]
                        + [float(x) for x in R[:, k:j].mean(1)] + [float(e_c[ee].mean()), float(e_o[ee].mean())])
    write_tsv(os.path.join(out, "viz_slots.tsv"), ["g", "t0", "t1", "mA", "mB", "mC", "coupling", "overlap"], rows)
    rows = []
    col = total / 1400
    for i, a in zip(gestures, audio):
        n = max(1, int(round(i["duration_s"] / col)))
        for x, c in zip(np.array_split(np.arange(len(a)), n), np.array_split(a.mean(axis=1), n)):
            rows.append([i["sequence_start_s"] + x[0] / SR, i["sequence_start_s"] + (x[-1] + 1) / SR, float(c.min()), float(c.max())])
    write_tsv(os.path.join(out, "viz_env.tsv"), ["t0", "t1", "lo", "hi"], rows)
    st = dict(n_files=len(corpus.items), n_skipped=len(corpus.skipped), cache_reused=corpus.cache.reused,
              cache_analysed=corpus.cache.analysed, cache_dir=corpus.cache.dir or "-", n_gestures=len(gestures),
              total_s="%.4f" % total, gain_db="%.2f" % db(gain), seconds="%.1f" % elapsed, n_warnings=len(WARNINGS),
              silence_s="%.3f" % sum(i["silence_after_s"] for i in gestures), export_path=export.replace(os.sep, "/") or "-")
    for k, w in enumerate(WARNINGS[:20], 1):
        st["warning_%d" % k] = w.replace("\n", " ")
    write_text(os.path.join(out, "stats.txt"), "".join("%s=%s\n" % kv for kv in st.items()))
    # written last: its presence tells Praat that the run is complete
    write_text(os.path.join(out, "done.txt"), "ok\n")
    print("DONE in %.1f s" % elapsed)


# ============================================================
# ARGUMENTS
# ============================================================

def read_args_text(path):
    """Praat writes ASCII, UTF-8 or UTF-16 depending on content and preferences."""
    with open(path, "rb") as f:
        b = f.read()
    if b[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return b.decode("utf-16")
    try:
        return b.decode("utf-8-sig")
    except UnicodeDecodeError:
        return b.decode("latin-1")


def coerce(key, raw):
    d, raw = DEFAULTS[key], str(raw).strip()
    if isinstance(d, str):
        return raw
    try:
        v = float(raw)
        if not math.isfinite(v):
            raise ValueError
    except ValueError:
        fail("%s must be a number, not '%s'" % (key, raw))
    return int(round(v)) if isinstance(d, int) else v


def parse_args():
    ap = argparse.ArgumentParser(description="Relational Gesture Diffusion")
    ap.add_argument("--args-file", default="")
    for k in DEFAULTS:
        ap.add_argument("--" + k, default=None)
    a = ap.parse_args()
    P = dict(DEFAULTS)
    if a.args_file:
        for line in read_args_text(a.args_file).splitlines():
            if "=" in line:
                k, v = line.split("=", 1)
                k = k.strip()
                if k in DEFAULTS:
                    P[k] = coerce(k, v)
                else:
                    warn("unknown parameter ignored: %s" % k)
    for k in DEFAULTS:
        if getattr(a, k) is not None:
            P[k] = coerce(k, getattr(a, k))
    for k, ok in CHOICES.items():
        P[k] = P[k].lower()
        if P[k] not in ok:
            fail("%s must be one of: %s" % (k, ", ".join(ok)))
    for k, (lo, hi) in BOUNDS.items():
        if not lo <= P[k] <= hi:
            fail("%s = %s is outside %s to %s" % (k, P[k], lo, hi))
    if P["min_dur"] > P["max_dur"]:
        fail("the minimum gesture duration is longer than the maximum")
    if P["min_silence"] > P["max_silence"]:
        fail("the minimum silence is longer than the maximum")
    if not P["corpus"] or not P["out_dir"]:
        fail("corpus and out_dir are required")
    return P


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--regression":
        if len(sys.argv) not in (6, 7):
            fail("usage: --regression VOICE CELLO ACCORDION OUT [REFERENCE_DIR]")
        regression(*sys.argv[2:])
        return
    P = parse_args()
    try:
        run(P)
    except MemoryError:
        fail("not enough memory. Lower 'Longest source excerpt' or the gesture duration.", 4)


if __name__ == "__main__":
    main()
