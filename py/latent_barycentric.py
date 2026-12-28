"""
latent_barycentric.py - Latent Barycentric Mutation Engine  v2.1

Part of the Praat AudioTools plugin
Author: Shai Cohen, Department of Music, Bar-Ilan University, Israel
License: MIT

Called by LatentBarycentric.praat:
    python latent_barycentric.py --args-file settings.txt
settings.txt holds one key=value pair per line (see DEFAULTS below).

The recording is cut into events. A small VAE, trained from scratch in every
run on these events only, learns how they relate to each other. A path through
that latent space chooses neighbouring events, weights them, and combines the
ORIGINAL event waveforms. The VAE decoder never makes sound.

Changelog v2.1:
  - Temporal interleaving: an event that is shorter than its step is repeated
    with a crossfade; the restart could click.
  - Return: the avoidance of heard events fades until the anchor is reached,
    so a return brings back the identity and not only the place.
  - Wide gaps between tight families are crossed in a few steps; exploration
    and repulsion could stay in one family. Material without such gaps is
    navigated as before.
  - Selected events and heard events are counted separately, and the share of
    the energy is reported next to the latent weight.
  - A step size of 0 stops mutation; a wander of 0 removes all chance from
    the journey.
  - relative_time must start at 0 and rise in every row.
  - Reports where event lengths were changed. No unused intensity track.

Changelog v2.0 (v1.5 is not reproduced by any setting):
  - Events start at onsets (spectral flux + energy, moved back to the start of
    the rise) instead of at intensity peaks. Silent events are left out.
  - Five latent spaces: spectral, morphological, gestural, harmonic, hybrid.
    The whole event is represented, not only its central 32 frames, and the
    pitch and harmonicity measured by Praat are now used.
  - Distances are expressed in local units: 1 = the typical distance between
    neighbouring events. Every step heads for material, so the path no longer
    leaves the events behind and repeats one group.
  - Navigation: local drift, exploration, mutation, attraction, repulsion,
    return, orbit, settle, morphological journey, cycle, external CSV plan.
  - Memory of the events already heard (avoid them, ignore, or go back).
  - Weights: distance weights with a sharpness control that may change over
    the piece, or a convex least-squares interpolation of the path position.
  - Duration: fixed, emergent, or time-scaled. No hidden global stretch.
  - Seven rendering strategies.
  - Settings, temporary files and error reports go through files with names
    that are unique to the run.
No downloads, no pretrained model. Needs numpy, scipy, soundfile.
"""

import csv
import math
import os
import sys
import traceback

N_MELS = 40
PATCH_FRAMES = 32
FADE_IN_SEC = 0.004
FADE_OUT_SEC = 0.015
MAX_STEPS = 1000
MAX_SECONDS = 1800.0

DEFAULTS = dict(
    input_wav="", frames_csv="", output_wav="", stats_txt="", status_txt="",
    events_out="", steps_out="", weights_out="", plan_csv="",
    input_gain=1.0, seed=42,
    segmentation="onsets", min_event=0.2, max_event=3.0,
    latent_space="morphological", hybrid_weights="1 1 1 1", latent_size=8,
    navigation="cycle", steps=0, step_size=1.0, wander=0.3, reach=1.0,
    memory=0.5, memory_span=12.0, strength=0.65,
    anchor="opening", anchor_event=1, anchor_period=15,
    k=4, neighbours="nearest", weight_method="distance", sharpness="2 2 2",
    duration_mode="fixed", duration=0.0,
    dur_scale=1.0, dur_jitter=0.0, eng_scale=1.0, eng_jitter=0.0,
    rendering="fusion", event_fit="cut", stereo_spread=0.8,
    normalize="rms",
)
CHOICES = dict(
    segmentation=("onsets", "regions", "grid"),
    latent_space=("spectral", "morphological", "gestural", "harmonic", "hybrid"),
    navigation=("cycle", "drift", "explore", "mutate", "attract", "repel",
                "return", "orbit", "settle", "journey", "external"),
    anchor=("opening", "centre", "event", "families", "periodic"),
    neighbours=("nearest", "families"),
    weight_method=("distance", "convex"),
    duration_mode=("fixed", "emergent", "scaled"),
    rendering=("fusion", "dominant", "interleave", "crossfade", "stagger",
               "spatial", "spectral"),
    event_fit=("cut", "stretch", "resample"),
    normalize=("none", "peak", "rms"),
)
MODES = ("drift", "explore", "mutate", "attract", "repel", "return",
         "orbit", "settle", "journey")


class UserError(Exception):
    """A problem to report to the user in one sentence, without a traceback."""


# ===========================================================================
# Settings
# ===========================================================================

def read_text(path):
    """Praat writes ASCII, UTF-8 or UTF-16 depending on the characters."""
    raw = open(path, "rb").read()
    if raw[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return raw.decode("utf-16")
    return raw.decode("utf-8-sig")


def read_settings(path):
    s = dict(DEFAULTS)
    for line in read_text(path).splitlines():
        key, eq, val = line.partition("=")
        key = key.strip()
        if not eq or key not in s:
            continue
        val = val.strip()
        kind = type(DEFAULTS[key])
        try:
            s[key] = val if kind is str else kind(float(val))
        except ValueError:
            raise UserError("Setting %s is not a number: %s" % (key, val))
    for key, allowed in CHOICES.items():
        if s[key] not in allowed:
            raise UserError("Unknown value for %s: %s" % (key, s[key]))

    def clip(key, lo, hi):
        s[key] = max(lo, min(hi, s[key]))
    clip("latent_size", 2, 32); clip("steps", 0, MAX_STEPS)
    clip("step_size", 0.0, 10.0); clip("wander", 0.0, 3.0)
    clip("reach", 0.0, 5.0); clip("memory", -1.0, 1.0)
    clip("memory_span", 1.0, 1000.0); clip("strength", 0.0, 1.0)
    clip("anchor_period", 2, MAX_STEPS); clip("k", 1, 8)
    clip("min_event", 0.05, 5.0); clip("max_event", 0.1, 30.0)
    s["max_event"] = max(s["max_event"], 2 * s["min_event"])
    clip("dur_scale", 0.25, 4.0); clip("dur_jitter", 0.0, 0.9)
    clip("eng_scale", 0.1, 3.0); clip("eng_jitter", 0.0, 0.9)
    clip("stereo_spread", 0.0, 1.0)
    return s


def numbers(text, n, name):
    try:
        v = [float(t) for t in text.replace(",", " ").split()]
    except ValueError:
        raise UserError("%s must contain numbers only: %s" % (name, text))
    if not v:
        raise UserError("%s is empty." % name)
    while len(v) < n:
        v.append(v[-1])
    return v[:n]


# ===========================================================================
# Events
# ===========================================================================

def build_mel_filterbank(sr, n_fft, n_mels):
    import numpy as np

    def hz_to_mel(hz):
        return 2595.0 * np.log10(1.0 + hz / 700.0)

    def mel_to_hz(mel):
        return 700.0 * (10.0 ** (mel / 2595.0) - 1.0)

    n_bins    = n_fft // 2 + 1
    low_mel   = hz_to_mel(20)
    high_mel  = hz_to_mel(sr / 2)
    mel_points = np.linspace(low_mel, high_mel, n_mels + 2)
    hz_points  = mel_to_hz(mel_points)
    bin_points = np.floor((n_fft + 1) * hz_points / sr).astype(int)
    bin_points = np.clip(bin_points, 0, n_bins - 1)

    filterbank = np.zeros((n_mels, n_bins))
    for m in range(1, n_mels + 1):
        f_left   = bin_points[m - 1]
        f_center = bin_points[m]
        f_right  = bin_points[m + 1]
        for k in range(f_left, f_center):
            if f_center > f_left:
                filterbank[m - 1, k] = (k - f_left) / (f_center - f_left)
        for k in range(f_center, f_right):
            if f_right > f_center:
                filterbank[m - 1, k] = (f_right - k) / (f_right - f_center)
    return filterbank


def mel_frames(x, sr, hop):
    """Mel power, one column per hop, centred frames of about 23 ms."""
    import numpy as np
    n_fft = 2 ** int(round(math.log2(0.0232 * sr)))
    fb = build_mel_filterbank(sr, n_fft, N_MELS)
    win = np.hanning(n_fft)
    pad = np.concatenate([np.zeros(n_fft // 2), x, np.zeros(n_fft)])
    n = max(1, len(x) // hop + 1)
    out = np.zeros((N_MELS, n))
    for a in range(0, n, 2000):
        ix = np.arange(a, min(n, a + 2000))
        fr = pad[ix[:, None] * hop + np.arange(n_fft)[None, :]] * win
        out[:, ix] = fb.dot((np.abs(np.fft.rfft(fr, axis=1)) ** 2).T)
    return out


def find_events(x, sr, s, notes):
    """Return a list of (first sample, last sample) and what was done."""
    import numpy as np
    from scipy.ndimage import median_filter, uniform_filter1d
    hop = max(1, int(round(0.005 * sr)))
    n = len(x)
    M = mel_frames(x, sr, hop)
    top = M.max()
    if top <= 0:
        raise UserError("The selected Sound is silent.")
    X = 10 * np.log10(M + top * 1e-7)
    cs = np.concatenate([[0.0], np.cumsum(x.astype(np.float64) ** 2)])
    w = int(0.005 * sr)
    c = np.arange(X.shape[1]) * hop
    lo, hi = np.clip(c - w, 0, n), np.clip(c + w, 0, n)
    e = (cs[hi] - cs[lo]) / np.maximum(1, hi - lo)
    edb = 10 * np.log10(np.maximum(e, 0) / max(e.max(), 1e-30) + 1e-10)
    sounding = uniform_filter1d((edb > -60).astype(float), 11) > 0.09

    nmin = int(s["min_event"] * sr)
    nmax = int(s["max_event"] * sr)
    regions = []
    d = np.diff(np.concatenate([[0], sounding.astype(int), [0]]))
    for a, b in zip(np.where(d == 1)[0], np.where(d == -1)[0]):
        regions.append((max(0, int(c[a])), min(n, int(b * hop))))

    method = s["segmentation"]
    cuts = []
    if method == "onsets":
        lag = 3
        flux = np.zeros(X.shape[1])
        flux[lag:] = np.maximum(0, X[:, lag:] - X[:, :-lag]).mean(0)
        flux = uniform_filter1d(flux, 3)
        thr = median_filter(flux, 101) + 1.5
        cand = []
        for t in range(1, len(flux) - 1):
            a, b = max(0, t - 6), t + 7
            if flux[t] > thr[t] and flux[t] == flux[a:b].max() and edb[t:t + 8].max() > -60:
                q = t
                a = max(0, t - 12)
                q = a + int(np.argmin(edb[a:t + 1][::-1]))
                q = t - (q - a)          # latest minimum before the rise
                cand.append((flux[t], int(c[q])))
        for _, p in sorted(cand, reverse=True):
            if all(abs(p - q) >= nmin for q in cuts):
                cuts.append(p)
    bounds = []
    if method == "grid":
        bounds = [(a, min(n, a + nmin)) for a in range(0, n, nmin)]
        bounds = [b for b in bounds if b[1] - b[0] > nmin // 2]
    else:
        # close gaps shorter than 80 ms, then divide every region at the onsets
        merged = []
        for a, b in regions:
            if merged and a - merged[-1][1] < 0.08 * sr:
                merged[-1] = (merged[-1][0], b)
            else:
                merged.append((a, b))
        for a, b in merged:
            inner = sorted(q for q in cuts if a + nmin // 2 < q < b - nmin // 2)
            pts = [a] + inner + [b]
            bounds += list(zip(pts[:-1], pts[1:]))
    out = []
    for a, b in bounds:
        parts = max(1, int(math.ceil((b - a) / nmax)))
        for i in range(parts):
            out.append((a + (b - a) * i // parts, a + (b - a) * (i + 1) // parts))
    short = [q for q in out if q[1] - q[0] < 0.03 * sr]
    out = [q for q in out if q[1] - q[0] >= 0.03 * sr]
    loud = lambda q: edb[q[0] // hop:max(q[0] // hop + 1, q[1] // hop)].max() > -60
    kept = [q for q in out if loud(q)]
    dropped = len(out) - len(kept) + len(short)
    if len(kept) < 4 and method != "grid" and n >= 4 * nmin:
        notes.append("only %d events found, so equal parts were used" % len(kept))
        t = dict(s); t["segmentation"] = "grid"
        t["min_event"] = max(s["min_event"], min(0.5, n / sr / 8))
        return find_events(x, sr, t, notes)
    if not kept:
        kept = [(0, n)]
    return kept, dropped


# ===========================================================================
# What "similar" means: one matrix per latent space
# ===========================================================================

def load_frames(path):
    """time, f0 (0 = unvoiced) and harmonicity in dB from Praat."""
    import numpy as np
    rows = []
    if path and os.path.exists(path):
        for r in csv.DictReader(read_text(path).splitlines()):
            v = []
            for key in ("time", "f0", "hnr"):
                try:
                    v.append(float(r[key]))
                except (ValueError, TypeError, KeyError):
                    v.append(float("nan"))
            rows.append(v)
    return np.array(rows) if rows else np.zeros((0, 3))


def resample_cols(A, m):
    """Average (or interpolate) the columns of A to m columns."""
    import numpy as np
    n = A.shape[1]
    edges = np.linspace(0, n, m + 1)
    cs = np.concatenate([np.zeros((A.shape[0], 1)), np.cumsum(A, axis=1)], axis=1)
    at = np.stack([np.interp(edges, np.arange(n + 1), r) for r in cs])
    return np.diff(at, axis=1) / (n / m)


def describe_events(x, sr, events, frames):
    """Four blocks of raw descriptors: spectral, morphological, gestural, harmonic."""
    import numpy as np
    spec, morph, gest, harm = [], [], [], []
    hop = max(1, int(round(0.004 * sr)))
    for a, b in events:
        y = x[a:b].astype(np.float64)
        M = mel_frames(y, sr, hop)
        L = 10 * np.log10(M + max(M.max(), 1e-20) * 1e-6)
        L = L - 10 * np.log10(max(M.mean(), 1e-20))       # level independent
        p = M.sum(0) + 1e-20
        spec.append(10 * np.log10(M.mean(1) / max(M.mean(), 1e-20) + 1e-6))
        dur = math.log2((b - a) / sr)
        morph.append(resample_cols(L, PATCH_FRAMES).flatten())
        # energy gesture
        env = np.sqrt(resample_cols((y ** 2)[None, :], PATCH_FRAMES)[0] + 1e-20)
        edb = np.maximum(20 * np.log10(env / env.max()), -40)
        fine = np.sqrt(np.convolve(y ** 2, np.ones(max(1, hop)) / max(1, hop), "same") + 1e-20)
        pk = int(np.argmax(fine))
        first = int(np.argmax(fine > 0.1 * fine[pk]))
        attack = max(0.002, (pk - first) / sr)
        half = len(fine) - pk
        rel = fine[pk:] < 0.5 * fine[pk]
        decay = (int(np.argmax(rel)) if rel.any() else half) / sr
        tc = float((p * np.arange(len(p))).sum() / p.sum() / max(1, len(p)))
        level = 10 * np.log10(np.mean(y ** 2) + 1e-12)
        gest.append(list(edb / 40 * 1.0) + [math.log2(attack), math.log2(max(0.002, decay)),
                    tc, dur, 20 * np.log10(np.abs(y).max() / (y.std() + 1e-12) + 1e-9), level])
        # pitch, harmonicity, noise
        fr = frames[(frames[:, 0] >= a / sr) & (frames[:, 0] < b / sr)] if len(frames) else frames
        f0 = fr[:, 1][np.isfinite(fr[:, 1]) & (fr[:, 1] > 0)] if len(fr) else np.zeros(0)
        voiced = len(f0) / max(1, len(fr))
        st = 12 * np.log2(f0 / 100.0) if len(f0) else np.zeros(0)
        # -200 dB is how Praat marks frames without any periodicity
        h = fr[:, 2][np.isfinite(fr[:, 2])] if len(fr) else np.zeros(0)
        h = np.maximum(h, -10.0)
        S = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2 + 1e-20
        band = S[max(1, int(50 * len(y) / sr)):max(3, int(min(8000, sr / 2) * len(y) / sr))]
        m = len(band) // 200 + 1
        band = band[:len(band) // m * m].reshape(-1, m).mean(1)
        flat = 10 * np.log10(np.exp(np.log(band).mean()) / band.mean())
        harm.append([np.median(st) if len(st) else np.nan,
                     voiced,
                     min(6.0, st.std()) if len(st) > 1 else np.nan,
                     h.mean() if len(h) else np.nan,
                     flat])
    H = np.array(harm)
    for j in range(H.shape[1]):              # not measurable -> middle value
        bad = ~np.isfinite(H[:, j])
        H[bad, j] = np.median(H[~bad, j]) if (~bad).any() else 0.0
    return dict(spectral=np.array(spec), morphological=np.array(morph),
                gestural=np.array(gest), harmonic=H), harm


def scaled_block(name, A):
    """Centre and scale a block so that its typical variance is 1 per column."""
    import numpy as np
    A = A - A.mean(0)
    sd = A.std(0)
    if name == "gestural":                   # envelope as one group + scalars
        env = A[:, :PATCH_FRAMES] / max(sd[:PATCH_FRAMES].mean(), 0.02)
        env = env * math.sqrt(4.0 / PATCH_FRAMES)
        floor = np.array([0.5, 0.5, 0.05, 0.3, 1.5, 3.0])
        sca = A[:, PATCH_FRAMES:] / np.maximum(sd[PATCH_FRAMES:], floor)
        return np.hstack([env, sca * np.array([1, 1, 1, 0.7, 0.5, 0.5])])
    if name == "harmonic":
        floor = np.array([1.0, 0.1, 0.5, 2.0, 2.0])
        return A / np.maximum(sd, floor)
    return A / max(math.sqrt((sd ** 2).mean()), 1.0)   # dB: one scale for all bands


def similarity_input(blocks, space, hybrid):
    """The matrix that the VAE learns from."""
    import numpy as np
    if space != "hybrid":
        return scaled_block(space, blocks[space])
    parts = []
    for name, w in zip(("spectral", "morphological", "gestural", "harmonic"), hybrid):
        if w <= 0:
            continue
        A = scaled_block(name, blocks[name])
        if A.shape[1] > 16:                  # rotate to few columns, keep distances
            U, S, _ = np.linalg.svd(A, full_matrices=False)
            r = min(16, len(S))
            A = U[:, :r] * S[:r]
        rms = math.sqrt(max((A ** 2).sum(1).mean(), 1e-12))
        parts.append(A / rms * w)            # every block: same total spread x weight
    if not parts:
        raise UserError("At least one hybrid weight must be above 0.")
    X = np.hstack(parts)
    return X / max(math.sqrt((X ** 2).mean()), 1e-9)


# ===========================================================================
# Numpy VAE (unchanged from v1.5)
# ===========================================================================

class NumpyVAE:
    """
    Simple VAE: input → encoder → (μ, log σ²) → reparameterize → decoder → output.
    We use only μ for latent navigation (no sampling at inference).
    """

    def __init__(self, input_dim, hidden_dim, latent_dim, seed=42):
        import numpy as np
        self.rng        = np.random.RandomState(seed)
        self.input_dim  = input_dim
        self.hidden_dim = hidden_dim
        self.latent_dim = latent_dim

        def he(a, b):
            return self.rng.randn(a, b) * np.sqrt(2.0 / (a + b))

        # Encoder
        self.We1 = he(input_dim,  hidden_dim)
        self.be1 = np.zeros(hidden_dim)
        self.Wmu = he(hidden_dim, latent_dim)
        self.bmu = np.zeros(latent_dim)
        self.Wlv = he(hidden_dim, latent_dim)
        self.blv = np.zeros(latent_dim)

        # Decoder
        self.Wd1 = he(latent_dim, hidden_dim)
        self.bd1 = np.zeros(hidden_dim)
        self.Wd2 = he(hidden_dim, input_dim)
        self.bd2 = np.zeros(input_dim)

        self.params = [self.We1, self.be1, self.Wmu, self.bmu,
                       self.Wlv, self.blv, self.Wd1, self.bd1,
                       self.Wd2, self.bd2]
        self.t = 0
        self.m = [np.zeros_like(p) for p in self.params]
        self.v = [np.zeros_like(p) for p in self.params]

    def _relu(self, x):
        import numpy as np
        return np.maximum(0, x)

    def _relu_g(self, x):
        import numpy as np
        return (x > 0).astype(np.float64)

    def encode(self, X):
        self._h1_pre = X.dot(self.We1) + self.be1
        self._h1     = self._relu(self._h1_pre)
        mu = self._h1.dot(self.Wmu) + self.bmu
        lv = self._h1.dot(self.Wlv) + self.blv
        return mu, lv

    def decode(self, Z):
        self._hd_pre = Z.dot(self.Wd1) + self.bd1
        self._hd     = self._relu(self._hd_pre)
        return self._hd.dot(self.Wd2) + self.bd2

    def forward(self, X):
        import numpy as np
        mu, lv = self.encode(X)
        lv_safe = np.clip(lv, -4.0, 4.0)
        std     = np.exp(0.5 * lv_safe)
        eps     = self.rng.randn(*std.shape)
        # Keep the sampled epsilon for the exact reparameterization gradient.
        # Also remember where clipping is active: outside [-4,4], d clip/d lv=0.
        self._eps = eps
        self._lv_clip_mask = ((lv >= -4.0) & (lv <= 4.0)).astype(np.float64)
        Z       = mu + std * eps
        recon   = self.decode(Z)
        return recon, mu, lv, Z

    def train_step(self, X, lr=0.001, beta_kl=0.05, noise_std=0.15, l2=1e-4):
        import numpy as np
        batch   = X.shape[0]
        X_noisy = X + noise_std * self.rng.randn(*X.shape)
        recon, mu, lv, Z = self.forward(X_noisy)

        # Reconstruction loss
        diff       = recon - X
        recon_loss = np.mean(diff ** 2)

        # KL divergence: 0.5 * mean(mu^2 + sigma^2 - log sigma^2 - 1).
        # Use the same clipped log-variance as the reparameterized forward path
        # so the loss and its gradient remain numerically consistent.
        lv_safe = np.clip(lv, -4.0, 4.0)
        exp_lv  = np.exp(lv_safe)
        kl_loss = 0.5 * np.mean(mu ** 2 + exp_lv - lv_safe - 1.0)

        loss = recon_loss + beta_kl * kl_loss

        # ---- Backward ----
        d_out = 2.0 * diff / (batch * self.input_dim)
        dWd2  = self._hd.T.dot(d_out)
        dbd2  = np.sum(d_out, axis=0)
        d_hd  = d_out.dot(self.Wd2.T) * self._relu_g(self._hd_pre)
        dWd1  = Z.T.dot(d_hd)
        dbd1  = np.sum(d_hd, axis=0)
        d_Z   = d_hd.dot(self.Wd1.T)

        # Reparameterization gradients. For Z = mu + exp(0.5*lv) * eps,
        # dZ/dlv = 0.5 * std * eps (the old code omitted eps).  kl_loss is a
        # mean over BOTH batch and latent dimensions, so its gradient carries
        # the same /latent_dim factor.
        std        = np.exp(0.5 * lv_safe)
        clip_mask  = self._lv_clip_mask
        dmu_recon  = d_Z.copy()
        dlv_recon  = d_Z * std * 0.5 * self._eps * clip_mask
        dmu_kl     = beta_kl * mu / (batch * self.latent_dim)
        dlv_kl     = (beta_kl * 0.5 * (exp_lv - 1.0)
                      / (batch * self.latent_dim)) * clip_mask
        dmu = dmu_recon + dmu_kl
        dlv = dlv_recon + dlv_kl

        dWmu = self._h1.T.dot(dmu)
        dbmu = np.sum(dmu, axis=0)
        dWlv = self._h1.T.dot(dlv)
        dblv = np.sum(dlv, axis=0)
        d_h1 = (dmu.dot(self.Wmu.T) + dlv.dot(self.Wlv.T)) * self._relu_g(self._h1_pre)
        dWe1 = X_noisy.T.dot(d_h1)
        dbe1 = np.sum(d_h1, axis=0)

        grads = [dWe1 + l2 * self.We1, dbe1,
                 dWmu + l2 * self.Wmu,  dbmu,
                 dWlv + l2 * self.Wlv,  dblv,
                 dWd1 + l2 * self.Wd1,  dbd1,
                 dWd2 + l2 * self.Wd2,  dbd2]

        self.t += 1
        b1, b2, eps_adam = 0.9, 0.999, 1e-8
        for i, (p, g) in enumerate(zip(self.params, grads)):
            self.m[i] = b1 * self.m[i] + (1 - b1) * g
            self.v[i] = b2 * self.v[i] + (1 - b2) * (g ** 2)
            mh = self.m[i] / (1 - b1 ** self.t)
            vh = self.v[i] / (1 - b2 ** self.t)
            p -= lr * mh / (np.sqrt(vh) + eps_adam)

        return loss


def learn_space(X, latent, seed):
    """Train the VAE on this recording's events and return their latent means."""
    import numpy as np
    n, dim = X.shape
    hidden = max(32, latent * 2, min(256, int(math.sqrt(dim * latent))))
    model = NumpyVAE(dim, hidden, latent, seed)
    steps = max(200, min(400, 80 + 3 * n))
    losses = []
    for i in range(steps):
        losses.append(float(model.train_step(X, lr=0.003 * (1 - 0.4 * i / steps),
                                             beta_kl=0.05, noise_std=0.3, l2=1e-4)))
    mu, _ = model.encode(X)
    return mu, losses


def pair_dist(A, B):
    import numpy as np
    d = (A ** 2).sum(1)[:, None] + (B ** 2).sum(1)[None, :] - 2 * A.dot(B.T)
    return np.sqrt(np.maximum(d, 0))


def local_units(Z):
    """Centre Z and express distances in units of the typical neighbour distance."""
    import numpy as np
    Z = Z - Z.mean(0)
    n = len(Z)
    if n < 2:
        return Z, 1.0
    D = pair_dist(Z, Z)
    np.fill_diagonal(D, np.inf)
    D = np.sort(D, axis=1)[:, :min(3, n - 1)]
    good = D[D > 1e-6 * max(1.0, np.abs(Z).max())]
    unit = float(np.median(good)) if len(good) else 1.0
    return Z / unit, unit


def widest_gap(Z):
    """Longest link in the shortest network that connects all events: how far
    apart the most separate groups are, in local units."""
    from scipy.sparse.csgraph import minimum_spanning_tree
    if len(Z) < 2:
        return 0.0
    return float(minimum_spanning_tree(pair_dist(Z, Z)).toarray().max())


def find_families(Z, seed):
    """k-means with the number of families (2-6) chosen by the silhouette."""
    import numpy as np
    n = len(Z)
    if n < 4 or np.allclose(Z, Z[0]):
        return np.zeros(n, int), np.array([0])
    rng = np.random.RandomState(seed)
    D = pair_dist(Z, Z)
    best = None
    for k in range(2, min(6, n // 2) + 1):
        for _ in range(6):
            C = [Z[rng.randint(n)]]
            for _ in range(k - 1):
                d2 = np.min(pair_dist(Z, np.array(C)) ** 2, axis=1)
                C.append(Z[rng.choice(n, p=d2 / d2.sum())] if d2.sum() > 0 else Z[rng.randint(n)])
            C = np.array(C)
            for _ in range(40):
                lab = np.argmin(pair_dist(Z, C), axis=1)
                new = np.array([Z[lab == j].mean(0) if (lab == j).any() else C[j] for j in range(k)])
                if np.allclose(new, C):
                    break
                C = new
            if len(set(lab)) < k:
                continue
            means = np.array([D[:, lab == j].sum(1) for j in range(k)]).T
            cnt = np.bincount(lab, minlength=k)
            own = means[np.arange(n), lab] / np.maximum(1, cnt[lab] - 1)
            oth = means / cnt
            oth[np.arange(n), lab] = np.inf
            b = oth.min(1)
            sil = np.where(cnt[lab] > 1, (b - own) / np.maximum(np.maximum(b, own), 1e-12), 0).mean()
            if best is None or sil > best[0] + 1e-9:
                best = (sil, lab)
    if best is None:
        return np.zeros(n, int), np.array([0])
    # number the families by their first appearance in the recording
    order, lab = {}, best[1]
    for q in lab:
        order.setdefault(q, len(order))
    lab = np.array([order[q] for q in lab])
    med = []
    for j in range(lab.max() + 1):
        ix = np.where(lab == j)[0]
        med.append(ix[np.argmin(D[np.ix_(ix, ix)].sum(1))])
    return lab, np.array(med)


# ===========================================================================
# Plan: one row per step
# ===========================================================================

def build_plan(s, n_steps):
    """Which mode governs each step, with the length of its phase."""
    import random
    rng = random.Random(s["seed"])
    sh = numbers(s["sharpness"], 3, "Sharpness")
    nav, n, per = s["navigation"], n_steps, s["anchor_period"]
    if nav == "cycle":
        cut = [round(n * f) for f in (1 / 3, 2 / 3, 11 / 12)]
        modes = ["drift" if i < cut[0] else "mutate" if i < cut[1] else
                 "return" if i < cut[2] else "settle" for i in range(n)]
    elif nav == "return":                    # departures and returns
        away = max(1, int(round(per * 0.6)))
        modes = ["drift" if i % per < away else "return" for i in range(n)]
        for i in range(max(0, n - max(1, per - away)), n):
            modes[i] = "return"              # always finish at home
    else:
        modes = [nav] * n
    plan = []
    for i, m in enumerate(modes):
        u = i / max(1, n - 1)
        sharp = sh[0] + (sh[1] - sh[0]) * 2 * u if u < 0.5 else sh[1] + (sh[2] - sh[1]) * (2 * u - 1)
        plan.append(dict(
            mode=m, relative_time=None, step_size=s["step_size"], wander=s["wander"],
            k=s["k"], strength=s["strength"], anchor_step=None,
            # departures look for new material even if the returns look for the old
            memory=abs(s["memory"]) if nav == "return" and m == "drift" else s["memory"],
            target_event=None, sharpness=max(0.0, sharp),
            dur_scale=max(0.1, s["dur_scale"] * (1 + rng.uniform(-1, 1) * s["dur_jitter"])),
            eng_scale=max(0.02, s["eng_scale"] * (1 + rng.uniform(-1, 1) * s["eng_jitter"]))))
    return mark_phases(plan, s)


def mark_phases(plan, s):
    """Add the position inside the phase; attraction changes goal every period."""
    i, per = 0, s["anchor_period"]
    while i < len(plan):
        j = i
        while (j < len(plan) and plan[j]["mode"] == plan[i]["mode"]
               and not (plan[i]["mode"] == "attract" and s["anchor"] == "families" and j - i >= per)):
            j += 1
        for q in range(i, j):
            plan[q]["at"], plan[q]["of"] = q - i, j - i
        i = j
    return plan


def load_plan(path, s):
    """External CSV. Columns of v1.5 plus optional weight_sharpness, memory,
    target_event. Only 'mode' is required; empty cells take the form's value."""
    if not path or not os.path.exists(path):
        raise UserError("Navigation plan not found: %s" % path)
    sh = numbers(s["sharpness"], 3, "Sharpness")
    plan = []
    rows = list(csv.DictReader(read_text(path).splitlines()))
    if not rows or "mode" not in rows[0]:
        raise UserError("The navigation plan needs a header line with a 'mode' column.")
    if len(rows) > MAX_STEPS:
        raise UserError("The navigation plan has more than %d steps." % MAX_STEPS)
    names = {"exploration": "explore", "mutation": "mutate", "attraction": "attract",
             "repulsion": "repel"}
    for i, r in enumerate(rows):
        def get(key, default):
            v = (r.get(key) or "").strip()
            if v == "":
                return default
            try:
                f = float(v)
            except ValueError:
                f = float("nan")
            if not math.isfinite(f):
                raise UserError("Plan row %d: %s is not a number (%s)." % (i + 1, key, v))
            return f
        mode = (r["mode"] or "").strip().lower()
        mode = names.get(mode, mode)
        if mode not in MODES:
            raise UserError("Plan row %d: unknown mode '%s'." % (i + 1, mode))
        u = i / max(1, len(rows) - 1)
        base = sh[0] + (sh[1] - sh[0]) * 2 * u if u < 0.5 else sh[1] + (sh[2] - sh[1]) * (2 * u - 1)
        anc = get("return_anchor", None)
        tgt = get("target_event", None)
        plan.append(dict(
            mode=mode, relative_time=get("relative_time", None),
            step_size=max(0.0, get("step_size", s["step_size"])),
            wander=max(0.0, get("temperature", s["wander"])),
            k=int(max(1, min(8, get("k_neighbors", s["k"])))),
            strength=max(0.0, min(1.0, get("return_strength", s["strength"]))),
            memory=max(-1.0, min(1.0, get("memory", s["memory"]))),
            anchor_step=None if anc is None else int(anc),
            target_event=None if tgt is None or tgt < 1 else int(tgt) - 1,
            sharpness=max(0.0, get("weight_sharpness", base)),
            dur_scale=max(0.1, min(10.0, get("segment_duration_scale", s["dur_scale"]))),
            eng_scale=max(0.0, min(10.0, get("segment_energy_scale", s["eng_scale"])))))
    return mark_phases(plan, s)


# ===========================================================================
# Weights
# ===========================================================================

def distance_weights(d, sharpness):
    """w_i ~ exp(-sharpness * (d_i - d_min) / mean extra distance).
    0 = equal parts; about 2 = one leading event with audible companions;
    6 or more = practically one event. Independent of the size of the space."""
    import numpy as np
    d = np.asarray(d, float)
    if len(d) == 1:
        return np.ones(1)
    g = d - d.min()
    w = np.exp(-sharpness * g / max(g.sum() / (len(d) - 1), 0.02))
    return w / w.sum()


def convex_weights(q, P):
    """Weights >= 0 with sum 1 that bring sum(w P) as near to q as possible."""
    import numpy as np
    k = len(P)
    if k == 1:
        return np.ones(1), float(np.linalg.norm(P[0] - q))
    G = P.dot(P.T)
    lam = 1e-6 * max(np.trace(G) / k, 1e-9)
    G = G + lam * np.eye(k)
    b = P.dot(q)
    best = None                              # exact: test every face (k <= 8)
    for mask in range(1, 2 ** k):
        ix = [i for i in range(k) if mask >> i & 1]
        m = len(ix)
        A = np.ones((m + 1, m + 1)); A[m, m] = 0
        A[:m, :m] = G[np.ix_(ix, ix)]
        try:
            sol = np.linalg.solve(A, np.append(b[ix], 1.0))[:m]
        except np.linalg.LinAlgError:
            continue
        if sol.min() < -1e-12:
            continue
        f = 0.5 * sol.dot(G[np.ix_(ix, ix)]).dot(sol) - b[ix].dot(sol)
        if best is None or f < best[0]:
            best = (f, ix, sol)
    w = np.zeros(k)
    w[best[1]] = np.maximum(best[2], 0)
    w /= w.sum()
    return w, float(np.linalg.norm(w.dot(P) - q))


# ===========================================================================
# Navigation
# ===========================================================================

def navigate(plan, Z, fam, med, s, seed):
    """Walk through the plan. Positions are in local units, origin = centre."""
    import numpy as np
    rng = np.random.RandomState(seed)
    n, L = Z.shape
    D = pair_dist(Z, Z)
    nf = len(med)
    recent = np.zeros(n)                     # 1 = just heard, fades with memory_span
    count = np.zeros(n)
    tired = np.zeros(n)                      # grows while one event keeps leading
    fade = math.exp(-1.0 / s["memory_span"])
    radius = float(np.percentile(np.linalg.norm(Z, axis=1), 95)) if n > 1 else 1.0
    # Up to GAP units count as ordinary distance. Wider gaps are crossed in about
    # GAP / step size steps, however far apart the families are.
    GAP = 6.0
    scale = max(1.0, widest_gap(Z) / GAP)
    centre = np.zeros(L)
    pos, head = Z[0].copy(), np.zeros(L)
    target, held = None, 0
    trail, out = [], []
    turn = 0
    way = 0.0                                # distance to the target when it was chosen
    tracked = None

    def noise(size):
        v = rng.randn(L)
        return v / math.sqrt(L) * size

    def anchor_point(row, i):
        if row["target_event"] is not None:
            return Z[min(n - 1, row["target_event"])]
        if row["anchor_step"] is not None:
            a = row["anchor_step"]
            return trail[a] if 0 <= a < len(trail) else centre
        a = s["anchor"]
        if a == "centre":
            return centre
        if a == "event":
            return Z[max(0, min(n - 1, s["anchor_event"] - 1))]
        if a == "families":
            return Z[med[turn % nf]]
        if a == "periodic" and trail:
            last = (i - 1) // s["anchor_period"] * s["anchor_period"]
            if row["mode"] == "return":      # the point that opened the previous period
                last = max(0, (i - row["at"] - 1) // s["anchor_period"] * s["anchor_period"])
            return trail[last]
        return Z[0]

    def toward(goal, size):
        size = size * max(1.0, way / GAP)
        v = goal - pos
        r = np.linalg.norm(v)
        return v if r <= size else v / r * size

    def patience(limit, size):
        """Steps before a new target is chosen; longer for a wide crossing."""
        return limit if way <= GAP or size <= 0 else max(limit, int(math.ceil(GAP / size)) + 1)

    def pick(score):
        return int(np.argmin(score + 1e-6 * rng.rand(n)))

    for i, row in enumerate(plan):
        mode, step, wander = row["mode"], row["step_size"], row["wander"]
        mem, at, of = row["memory"], row["at"], row["of"]
        u = at / max(1, of - 1)
        avoid = 2.0 * mem * recent
        if at == 0:
            target = tracked = None
            if mode == "attract":
                here = np.linalg.norm(Z[med] - pos, axis=1)
                if s["anchor"] == "families" and i > 0 or here[turn % nf] < 1:
                    turn += 1
        if i == 0 and mode in ("drift", "explore", "repel", "return") and row["target_event"] is None:
            pass                             # begin exactly at the opening event
        elif row["target_event"] is not None and mode not in ("attract", "return", "orbit", "settle"):
            tgt = min(n - 1, row["target_event"])
            if tracked != tgt:
                tracked, way = tgt, float(np.linalg.norm(Z[tgt] - pos))
            pos = pos + toward(Z[tgt], step) + noise(wander * step * 0.5)
        elif mode == "drift":
            d = np.linalg.norm(Z - pos, axis=1)
            if target is None or d[target] < 0.35 or held >= patience(6, step):
                near = np.argsort(d)[:max(6, row["k"] + 2)]
                sc = np.full(n, np.inf)
                v = Z[near] - pos
                cos = v.dot(head) / (np.linalg.norm(v, axis=1) + 1e-9)
                sc[near] = d[near] + avoid[near] - 0.5 * cos + 3.0 * (d[near] < 0.35) \
                    + 0.5 * wander * rng.rand(len(near))
                target, held = int(np.argmin(sc)), 0
                way = float(d[target])
            held += 1
            pos = pos + toward(Z[target] * s["reach"], step) + noise(wander * step * 0.5)
        elif mode in ("explore", "repel"):
            d = np.linalg.norm(Z - pos, axis=1)
            if target is None or d[target] < 0.5 or held >= patience(8, 2 * step):
                if mode == "explore":        # least visited family, least heard event
                    heard = np.array([count[fam == j].mean() for j in range(nf)])
                    heard[fam[int(np.argmin(d))]] += 1e-3
                    j = int(np.argmin(heard + 1e-4 * rng.rand(nf)))
                    target = pick(np.where(fam == j, count * 5 + 0.2 * d + rng.rand(n), 1e9))
                else:                        # farthest from what is still remembered
                    far = D.dot(recent) / max(recent.sum(), 1e-9)
                    target = pick(-far + (3 * recent + count * 0.5) * scale)
                held = 0
                way = float(d[target])
            held += 1
            pos = pos + toward(Z[target] * s["reach"], 2 * step) + noise(wander * step * 0.5)
        elif mode == "mutate":
            d = np.linalg.norm(Z - pos, axis=1)
            if step > 0:                     # size of the leap; 0 = no leap
                want = np.quantile(d, min(1.0, 0.6 * step if step < 1 else 0.3 + 0.3 * step))
                tgt = pick(np.abs(d - want) + 2 * avoid + 3.0 * (d < 0.35) + wander * rng.rand(n))
                pos = Z[tgt] * s["reach"] + noise(wander * 0.5)
        elif mode == "attract":
            goal = anchor_point(row, i)
            if i == 0 and n > 1:             # begin far away, so there is a way to go
                pos = Z[int(np.argmax(np.linalg.norm(Z - goal, axis=1)))].copy()
            else:
                left = of - at
                frac = 1.0 / (1.0 + (left - 1) * (1 - 0.8 * row["strength"]))
                pos = pos + (goal - pos) * frac + noise(wander * step * 0.5 * (1 - u))
            mem = mem * (1 - u ** 12) if mem > 0 else mem   # arrive at one identity
        elif mode == "return":
            goal = anchor_point(row, i)
            left = of - at                   # arrive with the end of the phase
            frac = 1.0 / (1.0 + (left - 1) * (1 - 0.8 * row["strength"]))
            pos = pos + (goal - pos) * frac + noise(wander * step * 0.5)
            # Arriving means hearing the anchor again: avoidance fades on the way.
            mem = mem * (1 - ((at + 1) / of) ** 4) if mem > 0 else mem
        elif mode == "orbit":
            if at == 0:
                hub = anchor_point(row, i).copy()
                dh = np.linalg.norm(Z - hub, axis=1)
                near = np.argsort(dh)[:max(3, min(n, 9))]
                U = np.linalg.svd(Z[near] - Z[near].mean(0) + 1e-9 * rng.randn(len(near), L),
                                  full_matrices=False)[2]
                ax1 = U[0]
                ax2 = U[1] if len(U) > 1 else np.zeros(L)
                size = max(0.5, float(np.mean(np.sort(dh)[1:6]))) if n > 1 else 1.0
                ang = 0.0
            else:
                ang += 0.6 * step
            pos = hub + s["reach"] * size * (math.cos(ang) * ax1 + math.sin(ang) * ax2) \
                + noise(wander * 0.3)
        elif mode == "settle":
            if at == 0:
                if of == len(plan):          # a whole piece of settling: start afar
                    goal = anchor_point(row, i).copy()
                    pos = Z[int(np.argmax(np.linalg.norm(Z - goal, axis=1)))].copy()
                elif row["target_event"] is not None or row["anchor_step"] not in (None, -1):
                    goal = anchor_point(row, i).copy()
                else:
                    goal = Z[int(np.argmin(np.linalg.norm(Z - pos, axis=1)))].copy()
            else:
                pos = pos + (goal - pos) / (of - at) * (1 + row["strength"]) / 1.0 \
                    if of - at > 1 else goal.copy()
                pos = pos + noise(wander * step * 0.5 * (1 - u) ** 2)
            mem = mem * (1 - u)
        elif mode == "journey":
            if at == 0:                      # nearest-first tour of the families
                j = int(fam[0]) if i == 0 else int(fam[int(np.argmin(np.linalg.norm(Z - pos, axis=1)))])
                tour, rest = [j], set(range(nf)) - {j}
                while rest:
                    j = min(rest, key=lambda q: D[med[tour[-1]], med[q]])
                    tour.append(j); rest.discard(j)
            a = u * len(tour) * 0.999999     # half of each share stays, half travels
            j = int(a); f = a - j
            here = Z[med[tour[j]]]
            goal = here
            if f > 0.6 and j + 1 < len(tour):
                goal = here + (Z[med[tour[j + 1]]] - here) * (f - 0.6) / 0.4
            pos = goal * s["reach"] + noise(2 * wander * step * 0.8)

        # deliberate excursions only: never farther than the reach allows
        r = np.linalg.norm(pos)
        lim = max(1.0, s["reach"]) * radius * 1.25
        if r > lim > 0:
            pos = pos * lim / r
            target = None
        prev = trail[-1] if trail else pos
        mv = pos - prev
        if np.linalg.norm(mv) > 1e-9:
            head = 0.6 * head + 0.4 * mv / np.linalg.norm(mv)
        trail.append(pos.copy())

        # neighbours: remembered events count as farther (memory > 0) or nearer (< 0)
        d = np.linalg.norm(Z - pos, axis=1)
        if mem >= 0:
            de = d + mem * (2.0 * recent + tired) * (1.0 + 0.5 * d)
        else:
            de = d * (1 + 0.7 * mem * np.minimum(1, np.maximum(recent, 0.5 * (count > 0))))
        k = min(row["k"], n)
        if s["neighbours"] == "families" and nf > 1:
            best = [int(np.where(fam == j)[0][np.argmin(de[fam == j])]) for j in range(nf)]
            nn = np.array(sorted(best, key=lambda q: de[q])[:k])
        else:
            nn = np.argsort(de, kind="stable")[:k]
        miss = float("nan")
        if s["weight_method"] == "convex":
            w, miss = convex_weights(pos, Z[nn])
            o = np.argsort(-w, kind="stable")
            nn, w = nn[o], w[o]
        else:
            w = distance_weights(de[nn], row["sharpness"])
        recent *= fade
        recent[nn] = np.maximum(recent[nn], w / w.max())
        count[nn] += w
        tired *= 0.5
        tired[nn[0]] = 2 * tired[nn[0]] + 1
        out.append(dict(pos=pos.copy(), nn=nn, w=w, near=float(d.min()), miss=miss, mode=mode))
    return out


# ===========================================================================
# Rendering
# ===========================================================================

def _pad_or_trim(clip, target_len):
    """
    Bring a 1-D float32 clip to exactly target_len samples by
    zero-padding at the tail or hard-trimming — no resampling, no
    pitch shift.  A short raised-cosine fade-out is applied before
    the trim/pad point to avoid clicks.
    """
    import numpy as np
    clip = np.asarray(clip, dtype=np.float32)
    n = len(clip)
    if n == target_len:
        return clip.copy()

    fade_len = min(64, n // 4, target_len // 4)

    if n > target_len:
        # Fade out near the trim point
        out = clip[:target_len].copy()
        if fade_len > 0:
            fade = 0.5 * (1.0 + np.cos(np.linspace(0, np.pi, fade_len)))
            out[target_len - fade_len:target_len] *= fade.astype(np.float32)
        return out
    else:
        # Fade out near the end of the clip, then zero-pad
        out = np.zeros(target_len, dtype=np.float32)
        if fade_len > 0:
            fade = 0.5 * (1.0 + np.cos(np.linspace(0, np.pi, fade_len)))
            clip = clip.copy()
            clip[n - fade_len:n] *= fade.astype(np.float32)
        out[:n] = clip
        return out


def _phase_vocoder_stretch(clip, target_len, n_fft=2048):
    """
    Time-stretch `clip` to `target_len` samples using a phase vocoder.
    Preserves spectral envelope (formants) and pitch.

    Design choices that prevent clicks:
    - hop = n_fft//4  →  75% overlap.
      A Hann window OLA-summed at 75% overlap produces a flat envelope
      (sum ≈ n_fft/2 per sample), so the OLA normalisation never goes
      near zero except at the very edges of the buffer.
    - n_frames_out is computed to fully cover target_len, not just reach
      (target_len - n_fft) // hop_out.
    - OLA normalisation floor = max(win_sq) * 0.1, not 1e-8, so edge
      artefacts from undersampled boundary frames are suppressed without
      numerical spikes.
    - No final fade-in/fade-out: fades were masking the real click sources
      (bad floor, undercounting frames) rather than fixing them.

    Falls back to _pad_or_trim if clip is shorter than n_fft.

    Returns float32 array of length target_len.
    """
    import numpy as np

    hop_out = n_fft // 4          # 75% overlap for the Hann window

    clip = np.asarray(clip, dtype=np.float32)
    n    = len(clip)

    if n < n_fft or target_len < 4:
        return _pad_or_trim(clip, target_len)
    if n == target_len:
        return clip.copy()

    ratio   = target_len / n       # >1 = slower / stretched, <1 = faster
    hop_in  = hop_out / ratio      # fractional analysis hop

    # ── Hann window and its squared sum (used for OLA normalisation) ───────
    win     = np.hanning(n_fft).astype(np.float64)
    win_sq  = win ** 2
    # At 75% overlap the Hann OLA sum is constant ≈ sum(win_sq)/hop_out
    # per sample.  Use that value as the normalisation floor.
    ola_floor = float(np.sum(win_sq) / hop_out) * 0.1

    # ── Forward STFT of the input ──────────────────────────────────────────
    hop_an       = hop_out                        # analysis hop (integer)
    n_frames_in  = max(2, (n - n_fft) // hop_an + 2)   # +2 for tail padding

    n_bins = n_fft // 2 + 1
    stft   = np.zeros((n_bins, n_frames_in), dtype=np.complex128)
    for fi in range(n_frames_in):
        start = fi * hop_an
        end   = start + n_fft
        if end <= n:
            frame = clip[start:end].astype(np.float64)
        else:
            frame = np.zeros(n_fft, dtype=np.float64)
            avail = max(0, n - start)
            if avail > 0:
                frame[:avail] = clip[start:start + avail]
        stft[:, fi] = np.fft.rfft(frame * win)

    mag_in   = np.abs(stft)
    phase_in = np.angle(stft)

    # Expected phase advance per analysis hop (bin-centre frequencies)
    omega = 2.0 * np.pi * np.arange(n_bins) / n_fft  # radians/sample

    # Precompute instantaneous frequency for each analysis frame transition
    # inst_freq[:, fi] = frequency to use when going from frame fi to fi+1
    inst_freq = np.zeros((n_bins, n_frames_in), dtype=np.float64)
    for fi in range(n_frames_in - 1):
        dp = phase_in[:, fi + 1] - phase_in[:, fi] - omega * hop_an
        dp = dp - 2.0 * np.pi * np.round(dp / (2.0 * np.pi))   # wrap to [-π,π]
        inst_freq[:, fi] = omega + dp / hop_an
    inst_freq[:, -1] = omega   # last frame: no successor, use bin frequency

    # ── How many output frames do we need to cover target_len? ────────────
    # Last frame starts at fo*hop_out and spans n_fft samples, so we need
    # fo*hop_out + n_fft >= target_len  →  fo >= (target_len - n_fft) / hop_out
    n_frames_out = max(1, int(np.ceil((target_len - n_fft) / hop_out)) + 2)

    # ── Phase-vocoder synthesis ────────────────────────────────────────────
    buf_len  = n_frames_out * hop_out + n_fft
    out_buf  = np.zeros(buf_len, dtype=np.float64)
    norm_buf = np.zeros(buf_len, dtype=np.float64)

    phase_acc = phase_in[:, 0].copy()   # seed from first input frame

    for fo in range(n_frames_out):
        # Which analysis frame does this synthesis frame correspond to?
        fi_exact = fo * hop_in / hop_an   # = fo / ratio
        fi_lo    = min(int(fi_exact), n_frames_in - 1)
        fi_hi    = min(fi_lo + 1,     n_frames_in - 1)
        alpha    = max(0.0, min(1.0, fi_exact - fi_lo))

        # Interpolate magnitude
        mag = (1.0 - alpha) * mag_in[:, fi_lo] + alpha * mag_in[:, fi_hi]

        # Synthesise frame from accumulated phase
        frame_spec = mag * np.exp(1j * phase_acc)
        frame_out  = np.fft.irfft(frame_spec).real[:n_fft] * win

        start = fo * hop_out
        out_buf[start:start + n_fft]  += frame_out
        norm_buf[start:start + n_fft] += win_sq

        # Advance phase for next synthesis frame using the instantaneous
        # frequency at the current (fractional) analysis position
        ifreq = (1.0 - alpha) * inst_freq[:, fi_lo] + alpha * inst_freq[:, fi_hi]
        phase_acc = phase_acc + ifreq * hop_out

    # ── OLA normalisation and trim ─────────────────────────────────────────
    norm_buf = np.maximum(norm_buf, ola_floor)
    result   = (out_buf / norm_buf)[:target_len].astype(np.float32)

    return result


CHANGED = []                                 # length factors, for the report


def change_length(c, m, how):
    """Bring a clip to m samples. 'resample' moves the pitch, 'stretch' does not."""
    import numpy as np
    n = len(c)
    m = max(8, int(m))
    if n == m:
        return c.copy()
    CHANGED.append(m / n)
    if how == "resample":
        return np.interp(np.linspace(0, n - 1, m), np.arange(n), c)
    size = 2048 if n >= 8192 else 1024 if n >= 3072 else 512
    if n < size:
        return _pad_or_trim(c, m).astype(np.float64)
    return _phase_vocoder_stretch(c, m, size).astype(np.float64)


def edges(c, fi, fo):
    """Short raised-cosine edges, so that no cut can click."""
    import numpy as np
    c = c.copy()
    a, b = min(fi, len(c) // 4), min(fo, len(c) // 2)
    if a > 0:
        c[:a] *= 0.5 - 0.5 * np.cos(np.pi * (np.arange(a) + 0.5) / a)
    if b > 0:
        c[-b:] *= 0.5 + 0.5 * np.cos(np.pi * (np.arange(b) + 0.5) / b)
    return c


def looped(c, m, x):
    """At least m samples of c. A repeat fades in over the last x samples of
    the previous pass (equal gain), so the seam has no jump."""
    import numpy as np
    n = len(c)
    if n >= m:
        return c
    x = min(x, n // 4)
    hop = n - x
    out = np.zeros(hop * int(math.ceil((m - x) / hop)) + x + n)
    up = 0.5 - 0.5 * np.cos(np.pi * (np.arange(x) + 0.5) / max(1, x))
    a = 0
    while a < m:
        q = c.copy()
        if a > 0:
            q[:x] *= up
        if a + hop < m:
            q[n - x:] *= up[::-1]
        out[a:a + n] += q
        a += hop
    return out[:m]


def add(buf, c, at):
    m = min(len(c), len(buf) - at)
    if m > 0:
        buf[at:at + m] += c[:m]


def spectral_mix(cs, w, sr):
    """Weighted mean of the magnitudes (square-root law), phase of the leader."""
    import numpy as np
    n = len(cs[0])
    size = min(2 ** int(round(math.log2(0.0232 * sr))), 2 ** int(math.log2(max(16, n))))
    hop = size // 4
    win = np.hanning(size + 1)[:-1]
    num = (n + 2 * size) // hop + 1
    ix = np.arange(num)[:, None] * hop + np.arange(size)[None, :]
    F = [np.fft.rfft(np.concatenate([np.zeros(size), c, np.zeros(3 * size)])[ix] * win, axis=1) for c in cs]
    mag = sum(a * np.sqrt(np.abs(f)) for a, f in zip(w, F)) ** 2
    lead = F[int(np.argmax(w))]
    G = mag * np.exp(1j * np.angle(lead))
    fr = np.fft.irfft(G, size, axis=1) * win
    out = np.zeros(num * hop + size)
    nor = np.zeros_like(out)
    for q in range(num):
        out[q * hop:q * hop + size] += fr[q]
        nor[q * hop:q * hop + size] += win ** 2
    y = (out / np.maximum(nor, 0.1 * nor.max()))[size:size + n]
    want = math.sqrt(sum(a * np.mean(c ** 2) for a, c in zip(w, cs)))
    have = math.sqrt(np.mean(y ** 2)) if len(y) else 0
    return y * (want / have if have > 1e-12 else 0.0)


def render_step(cs, w, n, nxt, idx, pan, s, sr):
    """One step: K clips and their weights -> two channels, first sample at 0.
    n = distance to the next step. Results may ring a little beyond n.
    Also returns the energy that every event brings into the step."""
    import numpy as np
    fi, fo = int(FADE_IN_SEC * sr), int(FADE_OUT_SEC * sr)
    kind = s["rendering"]
    k = len(cs)
    whole = kind in ("crossfade", "spectral")
    if s["event_fit"] != "cut" or whole:
        how = "resample" if s["event_fit"] == "resample" else "stretch"
        cs = [change_length(c, n + fo, how) for c in cs]
    room = n + fo
    if kind == "stagger":
        parts = [int(0.8 * n * j / k) for j in range(k)]
        room = 2 * n + fo
    else:
        parts = [0] * k
    out = np.zeros((2, room))
    w = np.asarray(w, float)
    power = np.zeros(k)

    def even(g):                             # keep the level independent of K and weights
        g = np.asarray(g, float)
        return g / math.sqrt((g ** 2).sum())

    if kind == "spectral":
        y = edges(spectral_mix(cs, w, sr), fi, fo)
        out[:, :len(y)] += y[:room]
        # every magnitude is a weighted sum of square roots of magnitudes
        power[:] = [(a ** 4) * np.sum(c ** 2) for a, c in zip(w, cs)]
        return out, power
    if kind == "interleave":
        size = int(min(0.12 * sr, max(0.04 * sr, n / 8)))
        num = max(1, int(round(n / size)))
        cut = [n * q // num for q in range(num + 1)]
        x = int(0.005 * sr)
        credit = w.copy()
        cs = [looped(c, n + fo, int(0.010 * sr)) for c in cs]
        for q in range(num):
            j = int(np.argmax(credit)); credit[j] -= 1; credit += w
            a, b = cut[q], cut[q + 1] + (fo if q == num - 1 else x)
            seg = edges(cs[j][a:b], fi if q == 0 else x, fo if q == num - 1 else x)
            out[:, a:b] += seg
            power[j] += np.sum(seg ** 2)
        return out, power
    if kind == "crossfade":
        order = list(range(k))
        if nxt in idx:                       # end on the event that leads the next step
            order.remove(idx.index(nxt)); order.append(idx.index(nxt))
        b = np.concatenate([[0], np.cumsum(w[order])]) * n
        t = np.arange(room)
        x = max(1.0, 0.5 * n / k)
        up = [np.ones(room)] + [0.5 - 0.5 * np.cos(np.pi * np.clip((t - b[q]) / x + 0.5, 0, 1))
                                for q in range(1, k)] + [np.zeros(room)]
        for q, j in enumerate(order):
            g = np.sqrt(np.clip(up[q] - up[q + 1], 0, 1)) if q + 1 < k else np.sqrt(up[q])
            y = edges(cs[j][:room], fi, fo)
            out[:, :len(y)] += y * g[:len(y)]
            power[j] += np.sum((y * g[:len(y)]) ** 2)
        return out, power
    if kind == "dominant":
        g = even(np.where(np.arange(k) == int(np.argmax(w)), 1.0, 0.35 * w / w.max()))
    elif kind == "stagger":
        g = even(np.sqrt(w)) * math.sqrt(min(k, 2))
    else:
        g = even(w)
    for j in range(k):
        y = edges(cs[j][:room - parts[j]], fi, fo)
        if kind == "spatial":
            a = (1 + pan[j] * s["stereo_spread"]) * math.pi / 4
            gl, gr = math.cos(a) * math.sqrt(2), math.sin(a) * math.sqrt(2)
        else:
            gl = gr = 1.0
        out[0, parts[j]:parts[j] + len(y)] += g[j] * gl * y
        out[1, parts[j]:parts[j] + len(y)] += g[j] * gr * y
        power[j] = np.sum((g[j] * y) ** 2)
    return out, power


# ===========================================================================
# Main
# ===========================================================================

def run(s):
    import numpy as np
    import soundfile as sf
    notes = []
    audio, sr = sf.read(s["input_wav"], always_2d=True)
    x = audio[:, 0] * s["input_gain"]
    if not np.isfinite(x).all():
        raise UserError("The Sound contains undefined samples.")
    events, dropped = find_events(x, sr, s, notes)
    blocks, _ = describe_events(x, sr, events, load_frames(s["frames_csv"]))
    X = similarity_input(blocks, s["latent_space"],
                         numbers(s["hybrid_weights"], 4, "Hybrid weights"))
    ne = len(events)
    if ne > 1:
        mu, losses = learn_space(X, s["latent_size"], s["seed"])
        # how many of the 4 nearest events agree before and after learning
        q = min(4, ne - 1)
        near = lambda A: np.argsort(pair_dist(A, A) + 1e9 * np.eye(ne), axis=1)[:, :q]
        kept = float(np.mean([len(set(a) & set(b)) / q for a, b in zip(near(X), near(mu))]))
        chance = q / (ne - 1)
    else:
        mu, losses, kept, chance = np.zeros((1, s["latent_size"])), [0.0, 0.0], 1.0, 1.0
        notes.append("one event only: every step repeats it")
    Z, unit = local_units(mu)
    fam, med = find_families(Z, s["seed"])
    clips = [x[a:b] for a, b in events]
    lens = np.array([len(c) for c in clips], float)

    mode = s["duration_mode"]
    T = s["duration"] if s["duration"] > 0 else len(x) / sr
    if T > MAX_SECONDS:
        raise UserError("The longest possible result is %d seconds." % MAX_SECONDS)
    N = max(1, int(round(T * sr)))
    external = s["navigation"] == "external"
    auto = s["steps"] <= 0 and not external
    if external:
        plan = load_plan(s["plan_csv"], s)
    else:
        steps = s["steps"]
        if auto and mode == "fixed":         # as many events as fit at their own length
            steps = int(round(N / (lens.mean() * s["dur_scale"])))
        elif auto:
            steps = max(24, min(120, ne))
        plan = build_plan(s, max(1, min(MAX_STEPS, steps)))
    natural = lambda path: np.array([float((p["w"] * lens[p["nn"]]).sum()) * r["dur_scale"]
                                     for p, r in zip(path, plan)])
    path = navigate(plan, Z, fam, med, s, s["seed"])
    if auto and mode == "fixed":
        for _ in range(4):
            r = N / natural(path).sum()
            want = max(1, min(MAX_STEPS, int(round(len(plan) * r))))
            if want == len(plan):
                break
            plan = build_plan(s, want)
            path = navigate(plan, Z, fam, med, s, s["seed"])
    own = natural(path)
    np_ = len(plan)
    raw = own.sum()

    # ---- when does every step begin? ----
    fit = np.array([r["dur_scale"] for r in plan])   # length change of the events
    timing = "natural lengths"
    if mode == "fixed":
        rel = [r["relative_time"] for r in plan]
        if external and any(v is not None for v in rel):
            if any(v is None for v in rel) or min(rel) < 0 or max(rel) > 1 or \
                    rel[0] != 0 or any(b <= a for a, b in zip(rel[:-1], rel[1:])):
                raise UserError("relative_time must be given in every row, start at 0, rise in "
                                "every row and not exceed 1.")
            on = np.round(np.array(rel) * (N - N / np_)).astype(int)
            timing = "relative_time of the plan"
        else:
            on = np.round(np.concatenate([[0], np.cumsum(own)[:-1]]) / raw * N).astype(int)
            timing = "shares of the fixed duration"
    else:
        if mode == "scaled":
            fit = fit * N / raw
            timing = "natural lengths x %.3f" % (N / raw)
        else:
            N = max(1, int(round(raw)))
            if N / sr > MAX_SECONDS:
                raise UserError("The plan would last %.0f s (limit %d s). Use fewer steps."
                                % (N / sr, MAX_SECONDS))
        on = np.round(np.concatenate([[0], np.cumsum(own)[:-1]]) / raw * N).astype(int)
    slot = np.maximum(int(0.02 * sr), np.diff(np.append(on, N)))

    # ---- picture plane: the two main directions of the EVENTS ----
    if ne > 1:
        V = np.linalg.svd(Z, full_matrices=False)[2]
        V = np.vstack([V, np.zeros((2, Z.shape[1]))])[:2]
    else:
        V = np.zeros((2, Z.shape[1]))
    E2 = Z.dot(V.T)
    rank = np.argsort(np.argsort(E2[:, 0], kind="stable"))
    pans = 2 * rank / max(1, ne - 1) - 1 if ne > 1 else np.zeros(1)

    buf = np.zeros((2, N))
    cache = {}
    CHANGED.clear()
    shares = []
    for i, (r, p) in enumerate(zip(plan, path)):
        use = [j for j in range(len(p["nn"])) if p["w"][j] > 1e-4]
        idx = [int(p["nn"][j]) for j in use]
        w = p["w"][use] / p["w"][use].sum()
        cs = []
        for e in idx:
            c = clips[e]
            whole = s["rendering"] in ("crossfade", "spectral") or s["event_fit"] != "cut"
            if not whole and abs(fit[i] - 1) > 0.005:
                key = (e, round(float(fit[i]), 4))
                if key not in cache:
                    if len(cache) > 400:
                        cache.clear()
                    cache[key] = change_length(c, len(c) * fit[i], "stretch")
                c = cache[key]
            cs.append(c)
        nxt = int(path[i + 1]["nn"][0]) if i + 1 < np_ else -1
        y, power = render_step(cs, w, int(slot[i]), nxt, idx, pans[idx], s, sr)
        y = y * r["eng_scale"]
        shares.append(dict(zip(idx, power / power.sum() if power.sum() > 0 else power)))
        for ch in (0, 1):
            add(buf[ch], y[ch], int(on[i]))
    fo = min(N // 2, int(FADE_OUT_SEC * sr))
    if fo:
        buf[:, -fo:] *= 0.5 + 0.5 * np.cos(np.pi * (np.arange(fo) + 0.5) / fo)

    # ---- level ----
    in_rms = float(np.sqrt(np.mean(x ** 2)))
    energy = float(np.mean([r["eng_scale"] for r in plan]))
    out_rms = float(np.sqrt(np.mean(buf ** 2)))
    peak = float(np.abs(buf).max())
    if peak < 1e-12:
        raise UserError("The result is silent. Check the energy scale of the plan.")
    target, gain, limited = in_rms * energy, 1.0, 0
    if s["normalize"] == "rms":
        gain = target / out_rms
        if peak * gain > 0.891:
            gain, limited = 0.891 / peak, 1
    elif s["normalize"] == "peak":
        gain = 0.891 / peak
    elif peak > 0.99:
        gain, limited = 0.99 / peak, 1
    buf *= gain
    if limited:
        notes.append("level lowered to stay below full scale")
    sf.write(s["output_wav"], buf.T.astype(np.float32), sr, subtype="FLOAT")

    # ---- report ----
    sets = [frozenset(int(q) for q in p["nn"]) for p in path]
    lead = [int(p["nn"][0]) for p in path]
    longest = cur = 1
    for a, b in zip(lead[:-1], lead[1:]):
        cur = cur + 1 if a == b else 1
        longest = max(longest, cur)
    ratio = float(np.mean(slot / np.maximum(1, own)))
    if ne < 4:
        notes.append("few events, so repetition cannot be avoided")
    if mode != "emergent" and (s["dur_scale"] != 1.0) and not auto:
        notes.append("a uniform duration scale cannot change a result of given length")
    if mode == "fixed" and s["event_fit"] == "cut" and s["rendering"] not in ("crossfade", "spectral"):
        if ratio > 1.3:
            notes.append("steps are %.1f x longer than the events: gaps remain" % ratio)
        elif ratio < 0.7:
            notes.append("steps are shorter than the events: about %d%% of each event is heard" % round(100 * ratio))
    if ne > 8 and kept < 2 * chance and kept < 0.5:
        notes.append("the learned space follows the similarities only weakly")
    heard = {e for q in shares for e, v in q.items() if v >= 0.01}
    how = {"cut": "cut to the step", "stretch": "stretched to the step, pitch kept",
           "resample": "resampled to the step, pitch moves"}[s["event_fit"]]
    if s["event_fit"] == "cut" and s["rendering"] in ("crossfade", "spectral"):
        how = "stretched to the step, pitch kept (this rendering needs equal lengths)"
    elif s["event_fit"] == "cut" and s["rendering"] == "interleave" and mode != "scaled":
        how = "cut to the step; shorter events repeat with a crossfade"
    elif s["event_fit"] == "cut" and mode == "scaled":
        how = "every event stretched with the form, pitch kept"
    if CHANGED:
        how += "; length factors %.2f to %.2f" % (min(CHANGED), max(CHANGED))
    st = dict(
        n_events=ne, dropped=dropped, n_families=len(med), n_steps=np_,
        output_duration="%.3f" % (N / sr), natural_duration="%.3f" % (raw / sr),
        slot_ratio="%.3f" % ratio, timing=timing,
        mean_event_dur="%.3f" % (lens.mean() / sr),
        initial_loss="%.4f" % losses[0], final_loss="%.4f" % np.mean(losses[-10:]),
        neighbours_kept="%d" % round(100 * kept), neighbours_chance="%d" % round(100 * chance),
        events_selected=len({e for q in sets for e in q}), events_used=len(heard),
        event_fit=how, widest_gap="%.1f" % widest_gap(Z),
        mean_lead_share="%.3f" % np.mean([q.get(e, 0.0) for q, e in zip(shares, lead)]), leaders=len(set(lead)),
        longest_repeat=longest,
        mean_lead_weight="%.3f" % np.mean([p["w"].max() for p in path]),
        first_lead_weight="%.3f" % path[0]["w"].max(), last_lead_weight="%.3f" % path[-1]["w"].max(),
        mean_near="%.3f" % np.mean([p["near"] for p in path]),
        convex_miss="%.3f" % (np.mean([p["miss"] for p in path]) if s["weight_method"] == "convex" else 0),
        rms_input="%.6f" % in_rms, rms_target="%.6f" % target,
        rms_output="%.6f" % float(np.sqrt(np.mean(buf ** 2))),
        note="; ".join(dict.fromkeys(notes)))
    for m in MODES:
        st["mode_" + m] = sum(r["mode"] == m for r in plan)
    with open(s["stats_txt"], "w", encoding="ascii", errors="replace") as f:
        for key, v in st.items():
            f.write("%s=%s\n" % (key, v))
    used = np.zeros(ne)
    for p in path:
        used[p["nn"]] += p["w"]
    with open(s["events_out"], "w", newline="") as f:
        c = csv.writer(f); c.writerow("event start end family x y used".split())
        for i, (a, b) in enumerate(events):
            c.writerow([i + 1, "%.6f" % (a / sr), "%.6f" % (b / sr), fam[i] + 1,
                        "%.5f" % E2[i, 0], "%.5f" % E2[i, 1], "%.4f" % used[i]])
    with open(s["steps_out"], "w", newline="") as f:
        c = csv.writer(f); c.writerow("step start slot mode x y lead weight share sharpness".split())
        for i, (r, p) in enumerate(zip(plan, path)):
            xy = p["pos"].dot(V.T)
            c.writerow([i + 1, "%.6f" % (on[i] / sr), "%.6f" % (slot[i] / sr), r["mode"],
                        "%.5f" % xy[0], "%.5f" % xy[1], lead[i] + 1, "%.4f" % p["w"].max(),
                        "%.4f" % shares[i].get(lead[i], 0.0),
                        "%.3f" % r["sharpness"]])
    with open(s["weights_out"], "w", newline="") as f:
        c = csv.writer(f); c.writerow("step event weight share".split())
        for i, p in enumerate(path):
            for e, w in zip(p["nn"], p["w"]):
                if w > 1e-4:
                    c.writerow([i + 1, int(e) + 1, "%.4f" % w, "%.4f" % shares[i].get(int(e), 0.0)])


def main():
    if len(sys.argv) != 3 or sys.argv[1] != "--args-file":
        print(__doc__)
        print("Usage: python latent_barycentric.py --args-file settings.txt")
        return 2
    s = {}
    status = "ERROR: unknown failure"
    code = 1
    try:
        # the status path is needed even if another setting is wrong
        for line in read_text(sys.argv[2]).splitlines():
            if line.startswith("status_txt="):
                s["status_txt"] = line.partition("=")[2].strip()
        missing = []
        for pkg in ("numpy", "scipy", "soundfile"):
            try:
                __import__(pkg)
            except Exception:
                missing.append(pkg)
        if missing:
            raise UserError("Python packages are missing. Please run: pip install " + " ".join(missing))
        s = read_settings(sys.argv[2])
        run(s)
        status, code = "OK", 0
    except UserError as err:
        status = "ERROR: %s" % err
    except Exception:
        status = "ERROR: internal problem\n" + traceback.format_exc()
    if s.get("status_txt"):
        with open(s["status_txt"], "w", encoding="utf-8") as f:
            f.write(status + "\n")
    print(status)
    return code


if __name__ == "__main__":
    sys.exit(main())
