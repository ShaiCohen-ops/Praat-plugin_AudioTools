"""
concertato.py — Concertato: Corpus-Based Generative Orchestration  v1.1.0

Part of Praat AudioTools plugin
Author: Shai Cohen, Department of Music, Bar-Ilan University
Email: shai.cohen@biu.ac.il

Called by Concertato.praat — not run directly.

Concept:
    After Luciano Berio's Tempi Concertati (1959): the changing relationship
    between an individual soloist and a collective body. The solo line provides
    the musical material; a user-selected corpus provides the acoustic identity
    of the orchestra. Each solo phrase becomes a vertical orchestral object
    whose pitch content is derived from the phrase, realized exclusively with
    corpus samples, and placed against the solo according to an evolving
    concertante relationship (response, interruption, anticipation,
    interference, fusion, resonance, autonomous counterpoint).

Changelog v1.1.0:
    - Sound engine preserved: presets, strategies, harmonic modes, realization
      methods, morphologies, envelopes, resonators, spatialization and
      dynamics are unchanged. Audio changes only through the corrections
      below (reported in the release notes).
    - Pitch evidence: a YIN estimate becomes harmonic material only with
      spectral support (harmonic energy share), local energy (not in a
      release / low-energy edge), temporal continuity (>= 40 ms runs with
      sub-semitone frame steps; vibrato and glissandi pass) and trimmed run
      edges. The gate respects the recording's own noise floor, so hum and
      room tone can no longer become notes or chord components.
    - Silent phrases produce no pitch (v1.0 borrowed a global centroid);
      silence is filled only in Harmonic memory or Anticipation mode.
      Sounding but unpitched phrases still use their own measured spectrum.
    - TextGrid intervals are used exactly as phrases (v1.0 merged gaps).
    - Microtonal operation keeps cents in the harmonic memory.
    - Chord voices carry their origin: melody (measured notes), spectrum
      (measured peaks of an unpitched phrase), generated (harmonic series /
      interval projection), memory, anticipation.
    - Masking model: the predicted spectral envelope of a transposed sample
      moved the wrong way; corrected to e(g - shift) after numerical check
      against rendered transpositions.
    - Timbre comparison is register-invariant (brightness and spread relative
      to the sound's own fundamental / low edge; spectral shape on an octave
      grid around the centroid; no absolute MFCC).
    - Gain staging is computed on mix AND both stems: no stem can clip, the
      stems still sum to the mix.
    - Timelines: strict and resonant alternation, scheduled from each event's
      rendered envelope (audible end / end of body); events are rendered
      before they are placed.
    - Corpus: nested folders; cache modes temporary (default: nothing written
      outside the run folder), persistent (per-sample index: new/modified
      samples re-analysed, deleted ones dropped), rebuild. --cleanup removes
      a finished concertato_run_* folder.
    - Tables separate planned, rendered and measured data (measured layer
      pitch with method and prominence, measured envelopes, audible duration,
      unpitched share, event body/audible ends, measured overlap and timbral
      distance, energy curves, event spectrum).

Changelog v1.0.0:
    - First release.

Usage (from Praat; an args file avoids the ~1 kB Windows command-line cap):
    python concertato.py --args-file /tmp/concertato_args.txt

    The args file holds one key=value per line. Required keys:
        solo, corpus, out_dir
    All other keys are optional (see DEFAULTS below).

Architecture:
    A — Corpus scan (wav / aif / aiff / flac), optional segmentation of long
        recordings into acoustically meaningful units.
    B — Corpus descriptors: YIN f0 + confidence, harmonic partials, spectral
        peaks, 24-band mel envelope, 13 MFCC, centroid/spread/flatness/
        rolloff, flux, harmonicity/inharmonicity, attack, decay, envelope,
        modulation, transient strength, spectral evolution, polyphony.
        Confidence-weighted classes: pitched / inharmonic / noise /
        percussive / polyphonic / evolving. Persistent cache.
    C — Solo analysis: frame pitch + confidence, energy, flux, notes
        (vibrato- and glissando-tolerant), articulation, phrases (adaptive,
        silence, fixed, event-count or TextGrid).
    D — Harmonic construction (literal, octave, weighted, spectral,
        interval, memory, anticipation, microtonal, hybrid), independent of
        realization. Harmonic memory pool.
    E — Concertante plan: relation per phrase, insertion/overlap timeline,
        evolving compositional dimensions, event dynamics.
    F — Orchestration: role slots (attack, body, sustain, texture, decay),
        per-slot realization costs (transposition, resonance alignment,
        resonator excitation), greedy joint selection + local-search swaps
        against a collective objective (coverage, register, masking,
        diversity, memory, transformation cost).
    G — Rendering: varispeed transposition, peak alignment, resonator banks,
        grain sustain, morphology envelopes, blooming filters,
        disintegration gates, moving equal-power panning.
    H — Mix: solo preserved, shared gain staging, look-ahead peak limiter,
        optional stems. Visualization tables for the Praat graphical score.

Dependencies: numpy, scipy, soundfile.
No Praat objects are created here.
"""

import argparse
import hashlib
import importlib.util
import json
import math
import os
import sys
import time
from fractions import Fraction


for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(errors="replace")
    except Exception:
        pass


def check_dependencies():
    missing = [p for p in ("numpy", "scipy", "soundfile")
               if importlib.util.find_spec(p) is None]
    if missing:
        print("ERROR: Missing required Python packages: " + ", ".join(missing),
              file=sys.stderr)
        print("Install with:  pip install " + " ".join(missing), file=sys.stderr)
        sys.exit(1)


def cleanup_run_dir(path):
    """Delete one per-run working directory created by Concertato.praat.
    Refuses anything that is not a 'concertato_run_*' directory, so it can
    never touch corpus files or caches of other AudioTools scripts."""
    import shutil
    p = os.path.abspath(path)
    if not os.path.basename(p).startswith("concertato_run_") or not os.path.isdir(p):
        print("cleanup refused: %s" % p)
        return 1
    shutil.rmtree(p, ignore_errors=True)
    print("removed: %s" % p if not os.path.exists(p) else "could not remove: %s" % p)
    return 0


if len(sys.argv) >= 3 and sys.argv[1] == "--cleanup":
    sys.exit(cleanup_run_dir(sys.argv[2]))

check_dependencies()

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.fft import dct
from scipy.ndimage import median_filter, minimum_filter1d, maximum_filter1d, uniform_filter1d

ENGINE_VERSION = "1.1.0"
CACHE_SCHEMA = "concertato_samples_v2"
EXTS = {".wav", ".aif", ".aiff", ".flac"}
EPS = 1e-12

CLASSES = ["pitched", "inharmonic", "noise", "percussive", "polyphonic", "evolving"]
ROLES = ["attack", "body", "sustain", "texture", "decay"]
METHODS = ["shift", "align", "resonate"]
RELATIONS = ["response", "interruption", "anticipation", "interference",
             "fusion", "resonance", "counterpoint"]
MORPHS = ["explosive", "block", "emergence", "blooming", "fragmented",
          "acceleration", "disintegration", "decay"]
HARMONY_MODES = ["literal", "octave", "weighted", "spectral", "interval",
                 "memory", "anticipation", "microtonal", "hybrid"]
STRATEGIES = ["similarity", "opposition", "diversity", "fusion",
              "complementarity", "random", "evolution", "hybrid"]

DEFAULTS = {
    # I/O
    "solo": "", "corpus": "", "out_dir": "", "textgrid_tsv": "",
    "cache_dir": "", "cache_mode": "temporary", "stems": 0, "tag": "concertato",
    "viz_event": 1,
    # phrase analysis
    "seg_mode": "adaptive", "phrase_s": 6.0, "events_per_phrase": 8,
    "silence_db": 35.0, "segment_corpus": 1, "max_unit_s": 6.0,
    # harmony
    "harmony": "hybrid", "fidelity": 0.7, "voices": 7, "register_spread": 3.0,
    "harmonic_memory": 0.35, "partial_stretch": 0.0,
    # orchestration
    "strategy": "hybrid", "timbral_relation": 0.0, "identity": 0.6,
    "orch_memory": 0.6, "density": 0.6, "randomness": 0.15,
    "realization_bias": 0.0,
    # interaction
    "relation": "evolving", "timeline": "overlap", "independence": 0.45,
    # morphology
    "morphology": "hybrid", "activity": 0.5, "event_scale": 1.0,
    # resonance
    "res_bandwidth": 25.0, "res_strength": 0.7, "noise_keep": 0.3,
    # dynamics and space
    "solo_db": 0.0, "orch_db": 6.0, "contrast_db": 14.0, "dyn_center_db": 0.0,
    "width": 0.9, "separation": 0.5, "motion": 0.35, "register_pan": 0.6,
    # evolution
    "evolution": 0.6, "drift": "berio",
    "seed": 1,
}

DRIFTS = {
    # dimension -> (shape, signed amount); shapes in drift_value()
    "berio": {"fidelity": ("fall", 0.30), "timbral": ("wave", 0.50),
              "density": ("arc", 0.35), "independence": ("arc", 0.40),
              "motion": ("rise", 0.30), "contrast": ("arc", 0.25)},
    "violent": {"density": ("wave", 0.30), "contrast": ("rise", 0.30),
                "independence": ("fall", 0.20)},
    "imaginary": {"density": ("arc", 0.30), "timbral": ("arc", 0.30)},
    "noise": {"fidelity": ("rise", 0.20), "density": ("arc", 0.40)},
    "opposition": {"timbral": ("fall", 0.30), "motion": ("rise", 0.40)},
    "metallic": {"density": ("arc", 0.30), "fidelity": ("fall", 0.20)},
    "spectral": {"fidelity": ("fall", 0.40), "density": ("rise", 0.30)},
    "ghost": {"density": ("arc", 0.25), "contrast": ("fall", 0.20)},
    "competing": {"independence": ("rise", 0.40), "motion": ("wave", 0.40)},
    "alienation": {"fidelity": ("fall", 0.80), "timbral": ("fall", 1.40),
                   "identity": ("rise", 0.50), "independence": ("rise", 0.60),
                   "motion": ("rise", 0.50), "density": ("rise", 0.30)},
    "cumulative": {"density": ("rise", 0.55), "contrast": ("rise", 0.30)},
    "chaotic": {"timbral": ("wave", 0.90), "density": ("wave", 0.60),
                "independence": ("wave", 0.50), "fidelity": ("wave", 0.40)},
    "none": {},
}

WARNINGS = []


def warn(msg):
    WARNINGS.append(msg)
    print("    WARNING: " + msg)


def clip(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def hz_to_midi(f):
    return 69.0 + 12.0 * np.log2(np.maximum(f, EPS) / 440.0)


def midi_to_hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=np.float64) - 69.0) / 12.0)


# ─────────────────────────────────────────────────────────────────────────────
# Arguments
# ─────────────────────────────────────────────────────────────────────────────

def _coerce(key, raw):
    d = DEFAULTS.get(key)
    raw = raw.strip()
    if isinstance(d, int) and not isinstance(d, bool):
        try:
            return int(round(float(raw)))
        except ValueError:
            return d
    if isinstance(d, float):
        try:
            v = float(raw)
            return v if math.isfinite(v) else d
        except ValueError:
            return d
    return raw


def parse_args():
    ap = argparse.ArgumentParser(description="Concertato engine")
    ap.add_argument("--args-file", default="")
    for k in DEFAULTS:
        ap.add_argument("--" + k, default=None)
    a = ap.parse_args()
    P = dict(DEFAULTS)
    if a.args_file:
        with open(a.args_file, "r", encoding="utf-8-sig") as f:
            for line in f:
                line = line.rstrip("\r\n")
                if not line.strip() or line.lstrip().startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                k = k.strip()
                if k in DEFAULTS:
                    P[k] = _coerce(k, v)
                else:
                    warn("unknown parameter ignored: %s" % k)
    for k in DEFAULTS:
        v = getattr(a, k)
        if v is not None:
            P[k] = _coerce(k, v)
    # normalise menu strings
    for k in ("seg_mode", "harmony", "strategy", "relation", "timeline",
              "morphology", "drift", "cache_mode"):
        P[k] = str(P[k]).strip().lower().replace(" ", "_").replace("-", "_")
    alias = {"fixed_duration": "fixed", "event_count": "events",
             "autonomous_counterpoint": "counterpoint",
             "evolving_concertato": "evolving",
             "literal_pitch_collection": "literal", "octave_redistribution": "octave",
             "weighted_pitch_accumulation": "weighted",
             "spectral_expansion": "spectral", "interval_projection": "interval",
             "harmonic_memory": "memory", "microtonal_preservation": "microtonal",
             "hybrid_construction": "hybrid", "spectral_complementarity":
             "complementarity", "controlled_randomness": "random",
             "progressive_evolution": "evolution", "hybrid_orchestration": "hybrid",
             "explosive_attack": "explosive", "massive_sustained_block": "block",
             "slow_emergence": "emergence", "spectral_blooming": "blooming",
             "fragmented_attack": "fragmented",
             "internal_acceleration": "acceleration",
             "progressive_disintegration": "disintegration",
             "long_resonant_decay": "decay", "hybrid_morphology": "hybrid",
             "automatic_adaptive": "adaptive", "silence_based": "silence",
             "textgrid_based": "textgrid", "strict_alternation": "strict",
             "resonant_alternation": "resonant", "free_interaction": "overlap",
             "temporary_analysis": "temporary", "persistent_cache": "persistent",
             "rebuild_persistent_cache": "rebuild"}
    for k in ("seg_mode", "harmony", "strategy", "relation", "morphology",
              "timeline", "cache_mode"):
        P[k] = alias.get(P[k], P[k])
    checks = [("seg_mode", ["adaptive", "silence", "fixed", "events", "textgrid"]),
              ("harmony", HARMONY_MODES), ("strategy", STRATEGIES),
              ("relation", RELATIONS + ["evolving"]),
              ("timeline", ["overlap", "insertion", "strict", "resonant"]),
              ("cache_mode", ["temporary", "persistent", "rebuild"]),
              ("morphology", MORPHS + ["hybrid"])]
    for k, allowed in checks:
        if P[k] not in allowed:
            warn("%s=%s not recognised; using %s" % (k, P[k], DEFAULTS[k]))
            P[k] = DEFAULTS[k]
    if P["drift"] not in DRIFTS:
        P["drift"] = "berio"
    # bounds
    bounds = {"phrase_s": (1.0, 60.0), "events_per_phrase": (2, 64),
              "silence_db": (10.0, 70.0), "max_unit_s": (1.0, 30.0),
              "fidelity": (0.0, 1.0), "voices": (2, 16), "register_spread": (0.5, 6.0),
              "harmonic_memory": (0.0, 1.0), "partial_stretch": (0.0, 0.25),
              "timbral_relation": (-1.0, 1.0), "identity": (0.0, 1.0),
              "orch_memory": (0.0, 1.0), "density": (0.0, 1.0),
              "randomness": (0.0, 1.0), "realization_bias": (-1.0, 1.0),
              "independence": (0.0, 1.0), "activity": (0.0, 1.0),
              "event_scale": (0.25, 4.0), "res_bandwidth": (1.0, 400.0),
              "res_strength": (0.0, 1.0), "noise_keep": (0.0, 1.0),
              "solo_db": (-60.0, 24.0), "orch_db": (-60.0, 36.0),
              "contrast_db": (0.0, 48.0), "dyn_center_db": (-36.0, 24.0),
              "width": (0.0, 1.0), "separation": (0.0, 1.0), "motion": (0.0, 1.0),
              "register_pan": (0.0, 1.0), "evolution": (0.0, 1.0)}
    for k, (lo, hi) in bounds.items():
        v = P[k]
        nv = type(v)(clip(v, lo, hi))
        if nv != v:
            warn("%s=%s outside %s..%s; clamped to %s" % (k, v, lo, hi, nv))
        P[k] = nv
    return P


# ─────────────────────────────────────────────────────────────────────────────
# Audio helpers
# ─────────────────────────────────────────────────────────────────────────────

def to_mono(a2d):
    """Channel mean, with the phase-safe fallback used across AudioTools:
    if the mean collapses below 10 % of the strongest channel RMS, use that
    channel instead. Returns (mono, note)."""
    if a2d.ndim == 1:
        return a2d.astype(np.float32), ""
    if a2d.shape[1] == 1:
        return a2d[:, 0].astype(np.float32), ""
    mean = a2d.mean(axis=1)
    mr = float(np.sqrt(np.mean(mean.astype(np.float64) ** 2)))
    cr = np.sqrt(np.mean(a2d.astype(np.float64) ** 2, axis=0))
    k = int(np.argmax(cr))
    if cr[k] > 1e-9 and mr < 0.10 * cr[k]:
        return a2d[:, k].astype(np.float32), "phase-safe channel %d" % (k + 1)
    return mean.astype(np.float32), ""


def resample(x, sr_in, sr_out):
    if int(sr_in) == int(sr_out) or len(x) == 0:
        return np.asarray(x, dtype=np.float32)
    fr = Fraction(int(sr_out), int(sr_in)).limit_denominator(1000)
    return signal.resample_poly(x, fr.numerator, fr.denominator).astype(np.float32)


def varispeed(x, ratio):
    """Play faster by `ratio` (>1 raises pitch and shortens), sampler-style.
    Transient shape is preserved in proportion, which keeps articulation."""
    if len(x) == 0 or abs(ratio - 1.0) < 1e-4:
        return np.asarray(x, dtype=np.float32)
    fr = Fraction(1.0 / ratio).limit_denominator(400)
    up, down = max(1, fr.numerator), max(1, fr.denominator)
    return signal.resample_poly(x, up, down, window=("kaiser", 8.0)).astype(np.float32)


def next_pow2(n):
    return 1 << int(math.ceil(math.log2(max(2, n))))


def stft_power(x, sr, hop_s=0.01, win_s=0.046):
    n_fft = next_pow2(int(win_s * sr))
    hop = max(1, int(round(hop_s * sr)))
    if len(x) < n_fft:
        x = np.pad(x, (0, n_fft - len(x)))
    n_frames = 1 + (len(x) - n_fft) // hop
    idx = np.arange(n_fft)[None, :] + hop * np.arange(n_frames)[:, None]
    win = np.hanning(n_fft).astype(np.float32)
    P = np.empty((n_frames, n_fft // 2 + 1), dtype=np.float32)
    for b in range(0, n_frames, 1024):
        fr = x[idx[b:b + 1024]] * win
        P[b:b + 1024] = np.abs(np.fft.rfft(fr, axis=1)) ** 2
    freqs = np.fft.rfftfreq(n_fft, 1.0 / sr)
    times = (np.arange(n_frames) * hop + n_fft / 2.0) / sr
    return P, freqs, times


def mel_filterbank(sr, n_fft, n_mels=24, fmin=40.0, fmax=None):
    fmax = min(fmax or sr / 2.0, sr / 2.0)
    mel = lambda f: 2595.0 * np.log10(1.0 + f / 700.0)
    imel = lambda m: 700.0 * (10.0 ** (m / 2595.0) - 1.0)
    pts = imel(np.linspace(mel(fmin), mel(fmax), n_mels + 2))
    freqs = np.fft.rfftfreq(n_fft, 1.0 / sr)
    fb = np.zeros((n_mels, len(freqs)), dtype=np.float32)
    for i in range(n_mels):
        lo, c, hi = pts[i], pts[i + 1], pts[i + 2]
        up = (freqs - lo) / max(c - lo, EPS)
        dn = (hi - freqs) / max(hi - c, EPS)
        fb[i] = np.maximum(0.0, np.minimum(up, dn))
        s = fb[i].sum()
        if s > 0:
            fb[i] /= s
    return fb, pts[1:-1]


_FB_CACHE = {}


def mel_bands(P, sr, n_bands=24):
    n_fft = (P.shape[1] - 1) * 2
    key = (int(sr), n_fft, n_bands)
    if key not in _FB_CACHE:
        _FB_CACHE[key] = mel_filterbank(sr, n_fft, n_bands)
    fb, centres = _FB_CACHE[key]
    return P @ fb.T, centres


# ─────────────────────────────────────────────────────────────────────────────
# YIN pitch tracker (vectorised)
# ─────────────────────────────────────────────────────────────────────────────

def yin_track(x, sr, fmin=50.0, fmax=2000.0, hop_s=0.01, thr=0.15):
    """Return times, f0 (Hz, 0 = none), confidence (0..1), rms (linear)."""
    work_sr = sr
    if sr > 24000:
        x = resample(x, sr, 22050)
        work_sr = 22050
    fmax = min(fmax, work_sr / 4.0)
    tau_min = max(2, int(work_sr / fmax))
    tau_max = int(work_sr / fmin) + 1
    W = max(tau_max, int(0.025 * work_sr))
    N = W + tau_max + 1
    hop = max(1, int(round(hop_s * work_sr)))
    n_frames = max(1, 1 + (len(x) - 1) // hop)
    xp = np.pad(x.astype(np.float64), (W // 2, N + W))
    nfft = next_pow2(2 * N)
    taus = np.arange(tau_max + 1)
    f0 = np.zeros(n_frames)
    conf = np.zeros(n_frames)
    rms = np.zeros(n_frames)
    for b in range(0, n_frames, 400):
        st = hop * np.arange(b, min(n_frames, b + 400))
        fr = xp[st[:, None] + np.arange(N)[None, :]]
        F = np.fft.rfft(fr, nfft, axis=1)
        Fw = np.fft.rfft(fr[:, :W], nfft, axis=1)
        corr = np.fft.irfft(np.conj(Fw) * F, nfft, axis=1)[:, :tau_max + 1]
        cs = np.concatenate([np.zeros((len(fr), 1)), np.cumsum(fr ** 2, axis=1)], axis=1)
        e0 = cs[:, W]
        et = cs[:, taus + W] - cs[:, taus]
        d = e0[:, None] + et - 2.0 * corr
        d[:, 0] = 0.0
        d = np.maximum(d, 0.0)
        cum = np.cumsum(d[:, 1:], axis=1)
        cm = np.ones_like(d)
        cm[:, 1:] = d[:, 1:] * taus[1:][None, :] / np.maximum(cum, EPS)
        sub = cm[:, tau_min:tau_max]
        below = sub < thr
        has = below.any(axis=1)
        idx = np.where(has, np.argmax(below, axis=1), np.argmin(sub, axis=1))
        rows = np.arange(len(sub))
        for _ in range(96):  # descend to the local minimum after the dip
            nxt = np.minimum(idx + 1, sub.shape[1] - 1)
            move = has & (sub[rows, nxt] < sub[rows, idx])
            if not move.any():
                break
            idx = np.where(move, nxt, idx)
        i0 = np.clip(idx - 1, 0, sub.shape[1] - 1)
        i2 = np.clip(idx + 1, 0, sub.shape[1] - 1)
        a, bb, c = sub[rows, i0], sub[rows, idx], sub[rows, i2]
        den = a - 2 * bb + c
        with np.errstate(divide="ignore", invalid="ignore"):
            off = np.where(np.abs(den) > EPS, 0.5 * (a - c) / den, 0.0)
        off = np.clip(np.nan_to_num(off), -1, 1)
        tau = tau_min + idx + off
        f0[b:b + len(fr)] = work_sr / np.maximum(tau, 1.0)
        conf[b:b + len(fr)] = np.clip(1.0 - bb, 0.0, 1.0)
        rms[b:b + len(fr)] = np.sqrt(np.maximum(e0, 0.0) / W)
    times = np.arange(n_frames) * hop / float(work_sr)
    return times, f0, conf, rms


# ─────────────────────────────────────────────────────────────────────────────
# Descriptors (shared by corpus units and solo phrases)
# ─────────────────────────────────────────────────────────────────────────────

def spectral_peaks(spec_db, freqs, n_peaks=16, fmin=40.0, rel_db=40.0):
    """Peak picking on a long-term average spectrum (dB). Returns freqs, amps
    (linear, relative to max peak), parabolic-interpolated."""
    s = spec_db
    m = (s[1:-1] > s[:-2]) & (s[1:-1] >= s[2:])
    cand = np.where(m)[0] + 1
    cand = cand[freqs[cand] >= fmin]
    if len(cand) == 0:
        return np.zeros(0), np.zeros(0)
    top = s[cand].max()
    cand = cand[s[cand] > top - rel_db]
    # prominence vs local median, to discard ripple on noise
    k = max(3, int(len(s) / 200))
    loc = median_filter(s, size=2 * k + 1, mode="nearest")
    prom = s[cand] - loc[cand]
    cand = cand[prom > 6.0]
    if len(cand) == 0:
        return np.zeros(0), np.zeros(0)
    order = np.argsort(-s[cand])[:n_peaks]
    cand = cand[order]
    a, b, c = s[cand - 1], s[cand], s[np.minimum(cand + 1, len(s) - 1)]
    den = a - 2 * b + c
    with np.errstate(divide="ignore", invalid="ignore"):
        off = np.where(np.abs(den) > EPS, 0.5 * (a - c) / den, 0.0)
    off = np.nan_to_num(off)
    df = freqs[1] - freqs[0]
    pf = freqs[cand] + np.clip(off, -1, 1) * df
    pa = 10.0 ** ((b - top) / 20.0)
    return pf, pa


def harmonic_fit(pf, pa, f0):
    """Harmonicity of a peak set relative to f0, in [0, 1], and the
    energy-weighted deviation of the peaks from the nearest harmonic (cents).

    Deviation is judged as a fraction of f0 (|f/f0 - h| < 0.06), not in
    cents: with a cents tolerance a low f0 'explains' almost any peak at a
    high harmonic number. The energy fit is multiplied by harmonic coverage
    (matched harmonics / highest matched harmonic), so a bell whose partials
    happen to sit near h = 3 and 5 of a sub-fundamental is not called
    harmonic."""
    if f0 <= 0 or len(pf) == 0:
        return 0.0, 0.0
    r = pf / f0
    h = np.maximum(1.0, np.round(r))
    dev_r = np.abs(r - h)
    dev = 1200.0 * np.abs(np.log2(pf / (h * f0)))
    e = pa ** 2
    near = (dev_r < 0.06) & (h <= 40)
    fit = float(e[near].sum() / max(e.sum(), EPS))
    if near.any():
        hs = np.unique(h[near])
        cover = len(hs) / float(hs.max())
    else:
        cover = 0.0
    return fit * (0.15 + 0.85 * cover ** 0.75), float(np.sum(dev * e) / max(e.sum(), EPS))


def best_f0_from_peaks(pf, pa, fmin=40.0, fmax=2000.0):
    """Harmonic-sieve f0: candidates are peaks and peak/2..peak/4."""
    if len(pf) == 0:
        return 0.0, 0.0
    cands = []
    for f in pf[:6]:
        for k in (1, 2, 3, 4):
            if fmin <= f / k <= fmax:
                cands.append(f / k)
    best, bs = 0.0, 0.0
    for f0 in cands:
        h, _ = harmonic_fit(pf, pa, f0)
        n_used = np.sum(np.abs(1200 * np.log2(pf / (np.maximum(1, np.round(pf / f0)) * f0))) < 35)
        score = h - 0.02 * max(0, np.round(pf.max() / f0) - n_used)
        if score > bs + 1e-6:
            bs, best = score, f0
    return best, bs


def describe(x, sr, fmin=40.0, fmax=2000.0, max_s=6.0):
    """Full descriptor set for one mono excerpt. Returns a dict of plain
    Python values (JSON-safe)."""
    x = np.asarray(x, dtype=np.float32)
    full_dur = len(x) / float(sr)
    if len(x) > int(max_s * sr):
        x = x[:int(max_s * sr)]
    if len(x) < int(0.03 * sr):
        x = np.pad(x, (0, int(0.03 * sr) - len(x)))
    P, freqs, times = stft_power(x, sr, hop_s=0.01, win_s=0.046)
    tot = P.sum(axis=1) + EPS
    frame_rms = np.sqrt(tot / P.shape[1])
    fdb = 20 * np.log10(frame_rms + EPS)
    act = fdb > fdb.max() - 45.0
    if act.sum() < 2:
        act[:] = True
    Pa = P[act]
    ta = tot[act]
    centroid = (Pa @ freqs) / ta
    spread = np.sqrt(np.maximum(((freqs[None, :] - centroid[:, None]) ** 2 * Pa).sum(1) / ta, 0))
    flat = np.exp(np.mean(np.log(Pa + EPS), axis=1)) / (ta / P.shape[1] + EPS)
    cs = np.cumsum(Pa, axis=1)
    roll = freqs[np.argmax(cs >= 0.85 * ta[:, None], axis=1)]
    w = ta / ta.sum()
    mb, centres = mel_bands(P, sr, 24)
    mb_db = 10 * np.log10(mb + EPS)
    env_bands = (mb_db[act] * w[:, None]).sum(0)
    mfcc_frames = dct(np.log(mb + 1e-10), type=2, norm="ortho", axis=1)[:, :13]
    mfcc_mean = (mfcc_frames[act] * w[:, None]).sum(0)
    mfcc_std = np.sqrt(((mfcc_frames[act] - mfcc_mean) ** 2 * w[:, None]).sum(0))
    # flux (positive log-spectral difference), on mel bands
    lm = np.log1p(mb * 1e3)
    flux = np.r_[0.0, np.maximum(0, np.diff(lm, axis=0)).sum(1)]
    flux_mean = float(np.mean(flux[act])) if act.any() else 0.0
    # long-term spectrum and peaks
    lt = (Pa * w[:, None]).sum(0)
    lt_db = 10 * np.log10(lt + EPS)
    pf, pa = spectral_peaks(lt_db, freqs, n_peaks=16, fmin=fmin * 0.9)
    # pitch
    _, f0t, cf, rr = yin_track(x, sr, fmin=fmin, fmax=fmax, hop_s=0.01)
    gate = rr > rr.max() * 0.05 if rr.max() > 0 else np.zeros_like(rr, bool)
    voiced = gate & (cf > 0.75)
    vfrac = float(voiced.sum() / max(1, gate.sum()))
    if voiced.sum() >= 3:
        f0 = float(np.median(f0t[voiced]))
        f0_conf = float(np.mean(cf[voiced])) * min(1.0, vfrac * 1.6)
        mid = hz_to_midi(f0t[voiced])
        pitch_spread = float(np.std(mid))
    else:
        f0, f0_conf, pitch_spread = 0.0, 0.0, 0.0
    if f0 <= 0 and len(pf) >= 2:
        sf0, sscore = best_f0_from_peaks(pf, pa, fmin, fmax)
        if sscore > 0.75:
            f0, f0_conf = sf0, 0.35 * sscore
    harmonicity, inharm_cents = harmonic_fit(pf, pa, f0) if f0 > 0 else (0.0, 0.0)
    if f0 > 0 and len(pf) >= 3:
        # a periodicity that does not organise the spectrum is not a pitch
        f0_conf *= clip(0.25 + harmonicity, 0.0, 1.0)
    # polyphony: peak energy unexplained by the best single series
    poly = 0.0
    if len(pf) >= 4:
        bf, bscore = best_f0_from_peaks(pf, pa, fmin, fmax)
        if bf > 0:
            h_best, _ = harmonic_fit(pf, pa, bf)
            resid = 1.0 - h_best
            mask = np.abs(1200 * np.log2(pf / (np.maximum(1, np.round(pf / bf)) * bf))) >= 35
            if mask.sum() >= 2:
                bf2, _ = best_f0_from_peaks(pf[mask], pa[mask], fmin, fmax)
                h2, _ = harmonic_fit(pf[mask], pa[mask], bf2) if bf2 > 0 else (0.0, 0.0)
                poly = float(resid * h2)
    # envelope, attack, decay
    env = frame_rms
    pk = int(np.argmax(env))
    peak = env[pk] + EPS
    on_idx = np.where(env > 0.1 * peak)[0]
    i10 = int(on_idx[0]) if len(on_idx) else 0
    i90 = int(np.where(env[:pk + 1] >= 0.9 * peak)[0][0]) if pk >= 0 else 0
    attack = max(0.0, (i90 - i10) * 0.01)
    tail = 20 * np.log10(env[pk:] / peak + EPS)
    below = np.where(tail < -20.0)[0]
    decay_t = (below[0] * 0.01) if len(below) else (len(tail) * 0.01)
    if len(tail) > 5:
        tt = np.arange(len(tail)) * 0.01
        ok = tail > -60
        slope = float(np.polyfit(tt[ok], tail[ok], 1)[0]) if ok.sum() > 3 else -60.0
    else:
        slope = -120.0
    if len(x) >= int(max_s * sr) - 1 and len(below) == 0:
        decay_t = max(decay_t, full_dur * 0.5)
    env32 = np.interp(np.linspace(0, len(env) - 1, 32), np.arange(len(env)), env / peak)
    # modulation activity: 2-20 Hz fluctuation of the dB envelope
    edb = fdb[act]
    if len(edb) > 12:
        sm = np.convolve(edb, np.ones(5) / 5, mode="same")
        mod = float(np.std(edb - sm) / 6.0 + np.std(np.diff(sm)) / 3.0)
    else:
        mod = 0.0
    # transient strength
    fz = flux[act] if act.any() else flux
    transient = float(np.max(fz) / (np.mean(fz) + EPS)) if len(fz) else 0.0
    transient = float(clip((transient - 1.5) / 8.0, 0, 1)) * float(clip(1.0 - attack / 0.25, 0, 1))
    # spectral evolution: distance between first and last thirds of the
    # active mel envelope (dB), normalised
    n_act = int(act.sum())
    if n_act >= 9:
        m3 = mb_db[act]
        a3, c3 = m3[:n_act // 3].mean(0), m3[-n_act // 3:].mean(0)
        evo = float(np.sqrt(np.mean((a3 - c3 - np.mean(a3 - c3)) ** 2)) / 10.0)
    else:
        evo = 0.0
    evo = clip(evo + 0.3 * clip(pitch_spread / 6.0, 0, 1), 0, 1.5)
    fl = float(np.mean(flat))
    # v1.1 register-invariant shape descriptors
    clt = np.cumsum(lt)
    f_low = float(freqs[min(len(freqs) - 1, int(np.searchsorted(clt, 0.05 * clt[-1])))])
    bh = np.asarray(centres, dtype=np.float64)
    ok_b = env_bands > env_bands.max() - 40.0
    if ok_b.sum() >= 3:
        tilt = float(np.polyfit(np.log2(bh[ok_b]), env_bands[ok_b], 1)[0])
    else:
        tilt = 0.0
    cen_w = max(float(np.sum(centroid * w)), 30.0)
    rel_oct = np.arange(-2.0, 2.0, 0.5)
    shp = np.interp(np.log2(cen_w * 2.0 ** rel_oct), np.log2(bh), env_bands,
                    left=env_bands.min(), right=env_bands.min())
    shp = np.clip(shp - shp.max(), -60.0, 0.0) / 20.0
    return {
        "f_low": f_low, "tilt": tilt, "shape": [float(v) for v in shp],
        "var": float(np.mean(mfcc_std[1:6])),
        "dur": float(full_dur), "f0": float(f0), "f0_conf": float(clip(f0_conf, 0, 1)),
        "voiced": vfrac, "harmonicity": float(harmonicity),
        "inharm_cents": float(inharm_cents), "poly": float(clip(poly, 0, 1)),
        "centroid": float(np.sum(centroid * w)), "spread": float(np.sum(spread * w)),
        "flatness": float(clip(fl, 0, 1)), "rolloff": float(np.sum(roll * w)),
        "flux": flux_mean, "attack": float(attack), "decay": float(decay_t),
        "decay_slope": float(slope), "mod": float(clip(mod, 0, 2)),
        "transient": float(transient), "evolution": float(evo),
        "peaks_f": [float(v) for v in pf], "peaks_a": [float(v) for v in pa],
        "env_bands": [float(v) for v in env_bands],
        "band_hz": [float(v) for v in centres],
        "mfcc": [float(v) for v in mfcc_mean], "mfcc_std": [float(v) for v in mfcc_std],
        "env32": [float(v) for v in env32],
        "rms_db": float(20 * np.log10(np.sqrt(np.mean(x.astype(np.float64) ** 2)) + EPS)),
    }


def classify(d):
    """Confidence-weighted category memberships (sum 1). Soft scores rather
    than rigid rules: a struck bell is partly percussive, partly inharmonic."""
    pitched = d["f0_conf"] * (0.35 + 0.65 * d["harmonicity"]) * (1 - 0.6 * d["poly"])
    peaky = 1.0 - clip(d["flatness"] * 4.0, 0, 1)
    npk = clip(len(d["peaks_f"]) / 6.0, 0, 1)
    inharm = peaky * npk * (1 - d["harmonicity"]) * (1 - 0.5 * d["poly"]) * \
        (0.6 + 0.4 * clip(d["inharm_cents"] / 30.0, 0, 1)) * clip(d["decay"] / 0.6, 0.35, 1.0)
    noise = clip(d["flatness"] * 3.0, 0, 1) * (1 - d["f0_conf"]) * (1 - 0.5 * npk) + \
        0.15 * (1 - peaky)
    perc = d["transient"] * clip(1.3 - d["decay"] / 1.2, 0, 1.1)
    poly = d["poly"] * peaky
    evol = 0.8 * clip(d["evolution"], 0, 1) * clip(d["dur"] / 2.0, 0, 1) * (0.5 + 0.5 * clip(d["mod"], 0, 1))
    s = np.array([pitched, inharm, noise, perc, poly, evol], dtype=np.float64) + 0.02
    z = np.exp(s * 4.0)
    p = z / z.sum()
    return [float(v) for v in p]


# ─────────────────────────────────────────────────────────────────────────────
# A/B — Corpus scan, segmentation, analysis, cache
# ─────────────────────────────────────────────────────────────────────────────

def scan_folder(folder):
    """All supported audio files under `folder`, including nested folders
    (v1.1). Hidden files/folders and macOS resource forks are skipped.
    Order is the sorted relative path, so results are deterministic."""
    out = []
    root = os.path.abspath(folder)
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames
                             if not d.startswith(".") and d != "__MACOSX")
        for fn in filenames:
            if fn.startswith(".") or os.path.splitext(fn)[1].lower() not in EXTS:
                continue
            out.append(os.path.join(dirpath, fn))
    out.sort(key=lambda p: os.path.relpath(p, root).replace(os.sep, "/"))
    return out


def _rel(path, folder):
    return os.path.relpath(path, os.path.abspath(folder)).replace(os.sep, "/")


def _stamp(p):
    st = os.stat(p)
    return [int(st.st_size), int(getattr(st, "st_mtime_ns", int(st.st_mtime * 1e9)))]


def _hash(obj):
    return hashlib.sha256(json.dumps(obj, sort_keys=True).encode("utf-8")).hexdigest()


def resolve_cache_dir(d):
    if not d:
        d = os.path.join(os.path.expanduser("~"), ".praat_audiotools", "concertato_cache")
    try:
        d = os.path.abspath(d)
        os.makedirs(d, exist_ok=True)
        return d
    except OSError as e:
        warn("cache disabled (cannot create %s: %s)" % (d, e))
        return ""


def segment_long(mono, sr, max_unit):
    """Cut a long recording into acoustically meaningful units at onsets and
    energy minima. Returns list of (start_s, end_s)."""
    x = resample(mono, sr, 22050) if sr > 24000 else mono
    wsr = 22050 if sr > 24000 else sr
    P, freqs, times = stft_power(x, wsr, hop_s=0.01, win_s=0.046)
    mb, _ = mel_bands(P, wsr, 24)
    lm = np.log1p(mb * 1e3)
    nov = np.r_[0.0, np.maximum(0, np.diff(lm, axis=0)).sum(1)]
    nov = nov / (np.percentile(nov, 95) + EPS)
    edb = 10 * np.log10(P.sum(1) + EPS)
    edb_s = np.convolve(edb, np.ones(9) / 9, mode="same")
    dur = len(mono) / float(sr)
    n = len(times)
    hop = 0.01
    cuts = [0.0]
    s = 0
    min_f, max_f = int(0.6 / hop), int(max_unit / hop)
    while s + max_f < n:
        lo, hi = s + min_f, min(n - 1, s + max_f)
        seg_nov = nov[lo:hi]
        seg_e = edb_s[lo:hi]
        if len(seg_nov) == 0:
            break
        e_norm = (seg_e.max() - seg_e) / max(seg_e.max() - seg_e.min(), 1.0)
        score = 0.65 * np.clip(seg_nov, 0, 3) / 3.0 + 0.35 * e_norm
        k = lo + int(np.argmax(score))
        cuts.append(times[k] - 0.02)
        s = k
    cuts.append(dur)
    units = []
    floor = edb.max() - 40.0
    for a, b in zip(cuts[:-1], cuts[1:]):
        if b - a < 0.15:
            continue
        ia, ib = int(a / hop), max(int(a / hop) + 1, int(b / hop))
        if np.max(edb[ia:ib]) < floor:
            continue
        units.append((max(0.0, a), min(dur, b)))
    return units


def analyze_file(path, rel, P):
    """Units + descriptors of ONE corpus file. Returns (units, warning|None).
    This is the unit of the persistent sample-level cache."""
    try:
        a, sr = sf.read(path, always_2d=True, dtype="float32")
    except Exception as e:
        return [], "corpus file skipped, cannot decode %s (%s)" % (rel, e)
    if a.shape[0] < int(0.02 * sr):
        return [], "corpus file skipped, shorter than 20 ms: %s" % rel
    mono, note = to_mono(a)
    if not np.all(np.isfinite(mono)):
        mono = np.nan_to_num(mono)
    if float(np.max(np.abs(mono))) < 1e-5:
        return [], "corpus file skipped, digital silence: %s" % rel
    dur = len(mono) / float(sr)
    if P["segment_corpus"] and dur > 1.25 * P["max_unit_s"]:
        spans = segment_long(mono, sr, P["max_unit_s"])
        if len(spans) > 48:
            spans = [spans[int(i)] for i in np.linspace(0, len(spans) - 1, 48)]
    else:
        spans = [(0.0, dur)]
    out = []
    for (a0, b0) in spans:
        seg = mono[int(a0 * sr):int(b0 * sr)]
        if len(seg) < int(0.02 * sr):
            continue
        try:
            d = describe(seg, sr)
        except Exception as e:
            warn("descriptor failure in %s @%.2fs (%s)" % (rel, a0, e))
            continue
        if d["rms_db"] < -75:
            continue
        d.update({"file": rel, "start": float(a0), "end": float(b0),
                  "sr": int(sr), "channels": int(a.shape[1]), "mono_note": note})
        d["probs"] = classify(d)
        d["cls"] = int(np.argmax(d["probs"]))
        out.append(d)
    tag = (" [%s]" % note) if note else ""
    print("    %s  %.1fs  %d unit(s)%s" % (rel, dur, len(out), tag))
    return out, None


def analyze_corpus(folder, P):
    """Corpus analysis with three cache behaviours (v1.1):
      temporary  - analyse in memory only; nothing is written anywhere and
                   the cache folder is not even created (default);
      persistent - one index per corpus folder under the Concertato cache
                   folder; only new or modified samples are re-analysed,
                   entries for deleted samples are dropped;
      rebuild    - re-analyse everything and rewrite that index (also removes
                   Concertato's own obsolete v1.0 whole-corpus cache files).
    Original corpus files are only ever opened for reading."""
    paths = scan_folder(folder)
    if not paths:
        print("ERROR: No WAV/AIFF/FLAC files found in corpus folder (or its "
              "sub-folders): %s" % folder, file=sys.stderr)
        sys.exit(2)
    print("    Corpus: %d file(s)" % len(paths))
    mode = P["cache_mode"]
    info = {"mode": mode, "reused": 0, "analysed": 0, "removed": 0, "path": ""}
    params = {"schema": CACHE_SCHEMA, "engine_major": ENGINE_VERSION.rsplit(".", 1)[0],
              "segment": int(P["segment_corpus"]), "max_unit": round(P["max_unit_s"], 3),
              "numpy": np.__version__.split(".")[0], "soundfile": sf.__version__}
    index, ipath = {}, ""
    if mode in ("persistent", "rebuild"):
        cdir = resolve_cache_dir(P["cache_dir"])
        if cdir:
            fkey = _hash({"folder": os.path.normcase(os.path.abspath(folder))})[:20]
            ipath = os.path.join(cdir, "corpus_index_%s.json" % fkey)
            info["path"] = ipath
            if mode == "rebuild":
                for fn in os.listdir(cdir):     # Concertato v1.0 whole-corpus files
                    if fn.startswith("corpus_") and len(fn) == len("corpus_") + 64 + 5 \
                            and fn.endswith(".json"):
                        try:
                            os.remove(os.path.join(cdir, fn))
                        except OSError:
                            pass
            elif os.path.isfile(ipath):
                try:
                    with open(ipath, "r", encoding="utf-8") as f:
                        blob = json.load(f)
                    if blob.get("params") == params:
                        index = blob.get("files", {})
                    else:
                        print("    Cache index from another engine/schema: rebuilt")
                except Exception as e:
                    warn("unreadable cache index ignored (%s)" % e)
    units, new_index = [], {}
    for path in paths:
        rel = _rel(path, folder)
        stamp = _stamp(path)
        ent = index.get(rel)
        if ent is not None and ent.get("stamp") == stamp:
            fu = ent.get("units", [])
            info["reused"] += 1
            w = ent.get("warning")
            if w:
                warn(w)
        else:
            fu, w = analyze_file(path, rel, P)
            info["analysed"] += 1
            if w:
                warn(w)
            ent = {"stamp": stamp, "units": fu, "warning": w}
        new_index[rel] = ent
        for u in fu:
            u = dict(u)
            u["path"] = path
            units.append(u)
    info["removed"] = len(set(index) - set(new_index))
    if ipath:
        try:
            tmp = ipath + ".tmp-%d" % os.getpid()
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump({"params": params, "folder": os.path.abspath(folder),
                           "files": new_index}, f)
            os.replace(tmp, ipath)
        except Exception as e:
            warn("could not write corpus cache (%s)" % e)
    if mode != "temporary":
        print("    Cache (%s): %d reused, %d analysed, %d obsolete removed" %
              (mode, info["reused"], info["analysed"], info["removed"]))
    if not units:
        print("ERROR: No usable corpus material (all files silent, unreadable or "
              "shorter than 20 ms).", file=sys.stderr)
        sys.exit(2)
    if len(units) > 1500:
        warn("corpus has %d units; keeping 1500 evenly spread" % len(units))
        units = [units[int(i)] for i in np.linspace(0, len(units) - 1, 1500)]
    for i, u in enumerate(units):
        u["id"] = i
    return units, info


EMB_KEYS = ["lc", "ls", "flatness", "la", "ld", "harmonicity", "transient",
            "mod", "evolution", "poly", "f0_conf"]


def raw_feature_vector(d):
    """v1.1: register-invariant timbre vector. Brightness and spread are
    measured RELATIVE to the sound's own fundamental (or, for unpitched
    sound, its 5 % low-energy edge); spectral shape is sampled on an octave
    grid centred on the sound's centroid. Two recordings of the same
    instrument an octave apart therefore stay close, which the v1.0 MFCC /
    absolute-centroid vector did not guarantee."""
    ref = d["f0"] if (d["f0"] > 0 and d["f0_conf"] > 0.3) else max(d.get("f_low", 100.0), 30.0)
    cen = max(d["centroid"], 20.0)
    v = list(d.get("shape", [0.0] * 8))
    v += [math.log(cen / ref), math.log(max(d["spread"], 20.0) / cen),
          math.log(max(d["rolloff"], 20.0) / cen), d.get("tilt", 0.0) / 6.0,
          d["flatness"], math.log(d["attack"] + 0.005), math.log(d["decay"] + 0.05),
          d["harmonicity"], d["transient"], d["mod"], d["evolution"], d["poly"],
          d["f0_conf"], d.get("var", 0.0)]
    return np.array(v, dtype=np.float64)


class TimbreSpace:
    """Robust-normalised descriptor space with group weights, plus a 2-D PCA
    projection used by the visualization."""

    def __init__(self, units):
        X = np.array([raw_feature_vector(u) for u in units])
        self.med = np.median(X, axis=0)
        iqr = np.percentile(X, 75, axis=0) - np.percentile(X, 25, axis=0)
        sd = X.std(axis=0)
        self.scale = np.where(iqr > 1e-6, iqr / 1.35, np.where(sd > 1e-6, sd, 1.0))
        w = np.ones(X.shape[1])
        w[:8] = math.sqrt(2.0 / 8.0)          # shape group weighs ~2 dims
        self.w = w
        self.E = self.embed(X)
        Xc = self.E - self.E.mean(axis=0)
        self.mu = self.E.mean(axis=0)
        if len(Xc) >= 2:
            _, _, vt = np.linalg.svd(Xc, full_matrices=False)
            self.pc = vt[:2]
            # deterministic sign
            for k in range(self.pc.shape[0]):
                if self.pc[k][np.argmax(np.abs(self.pc[k]))] < 0:
                    self.pc[k] = -self.pc[k]
        else:
            self.pc = np.eye(2, X.shape[1])
        if self.pc.shape[0] < 2:
            self.pc = np.vstack([self.pc, np.zeros(X.shape[1])])
        self.XY = self.project(self.E)
        if len(self.E) > 1:
            sub = self.E[np.linspace(0, len(self.E) - 1, min(len(self.E), 300)).astype(int)]
            dd = np.sqrt(((sub[:, None, :] - sub[None, :, :]) ** 2).sum(-1))
            self.sigma = float(np.median(dd[np.triu_indices(len(sub), 1)])) or 1.0
        else:
            self.sigma = 1.0

    def embed(self, X):
        X = np.atleast_2d(X)
        return np.clip((X - self.med) / self.scale, -6, 6) * self.w

    def project(self, E):
        return (np.atleast_2d(E) - self.mu) @ self.pc.T

    def dist(self, e, E=None):
        E = self.E if E is None else E
        return np.sqrt(((E - e) ** 2).sum(-1)) / self.sigma


# ─────────────────────────────────────────────────────────────────────────────
# C — Solo analysis: frames, notes, phrases
# ─────────────────────────────────────────────────────────────────────────────

def _rolling_nanmean(v, L):
    ok = np.isfinite(v)
    z = np.where(ok, v, 0.0)
    cs = np.r_[0.0, np.cumsum(z)]
    cn = np.r_[0, np.cumsum(ok)]
    n = len(v)
    i = np.arange(n)
    a_lo, a_hi = np.clip(i - L, 0, n), i
    b_lo, b_hi = i, np.clip(i + L, 0, n)
    prev = (cs[a_hi] - cs[a_lo]) / np.maximum(cn[a_hi] - cn[a_lo], 1)
    nxt = (cs[b_hi] - cs[b_lo]) / np.maximum(cn[b_hi] - cn[b_lo], 1)
    pc = (cn[a_hi] - cn[a_lo]) / max(L, 1)
    nc = (cn[b_hi] - cn[b_lo]) / max(L, 1)
    return prev, nxt, pc, nc


def _local_peaks(v, thr, min_sep):
    cand = np.where((v > thr) & (v >= np.r_[v[1:], -np.inf]) & (v > np.r_[-np.inf, v[:-1]]))[0]
    keep = []
    for c in cand[np.argsort(-v[cand])]:
        if all(abs(c - k) >= min_sep for k in keep):
            keep.append(int(c))
    return sorted(keep)


def analyze_solo(path, P):
    a, sr = sf.read(path, always_2d=True, dtype="float32")
    if a.shape[0] < int(0.2 * sr):
        print("ERROR: The selected solo Sound is shorter than 0.2 s.", file=sys.stderr)
        sys.exit(3)
    mono, note = to_mono(a)
    if note:
        print("    Solo: %s" % note)
    if float(np.max(np.abs(mono))) < 1e-5:
        print("ERROR: The selected solo Sound is silent.", file=sys.stderr)
        sys.exit(3)
    times, f0, conf, rms = yin_track(mono, sr, fmin=50.0, fmax=1800.0, hop_s=0.01, thr=0.12)
    n = len(times)
    rms_db = 20 * np.log10(rms + 1e-9)
    top = float(np.percentile(rms_db, 99))
    # v1.1: the gate also respects the recording's own background level. A
    # constant floor (room tone, mains hum, preamp noise) that lies inside the
    # relative window used to pass the gate and be tracked as a "note".
    floor_db = float(np.percentile(rms_db, 5))
    gate_db = max(top - P["silence_db"], -80.0)
    if top - floor_db > 20.0:
        gate_db = max(gate_db, floor_db + 10.0)
    gate = rms_db > gate_db
    # close very short gate holes (< 40 ms) so tremolo is not silence
    gate = maximum_filter1d(minimum_filter1d(gate.astype(np.uint8), 3), 3).astype(bool) | \
        minimum_filter1d(maximum_filter1d(gate.astype(np.uint8), 5), 5).astype(bool)
    thr = 0.72
    if (gate & (conf > thr)).sum() < 0.2 * max(1, gate.sum()):
        thr = 0.55
    voiced = gate & (conf > thr)
    # ── v1.1 pitch evidence ────────────────────────────────────────────
    # A periodicity estimate becomes harmonic material only with spectral
    # and temporal support:
    #  1. harmonic evidence: the frame spectrum must be organised by f0
    #     (energy near the first harmonics / energy in the analysed band);
    #  2. local energy: not in a release or low-energy edge (within 30 dB of
    #     the local maximum over +-150 ms);
    #  3. continuity: runs of >= 4 frames (40 ms) whose frame-to-frame step
    #     is below one semitone (vibrato and glissandi pass, jumps split);
    #  4. run edges (attack / release frames) are trimmed by one frame.
    Ps0, freqs0, ts0 = stft_power(mono, sr, hop_s=0.01, win_s=0.046)
    kf = np.clip(np.searchsorted(ts0, times), 0, len(ts0) - 1)
    df = freqs0[1] - freqs0[0]
    csP = np.concatenate([np.zeros((Ps0.shape[0], 1)), np.cumsum(Ps0, axis=1)], axis=1)
    nb = Ps0.shape[1]
    hr = np.zeros(n)
    vi = np.where(voiced)[0]
    if len(vi):
        frc = csP[kf[vi]]
        ff = f0[vi]
        lo_b = np.clip(np.round(0.75 * ff / df).astype(int), 0, nb - 1)
        hi_b = np.clip(np.round(np.minimum(10.5 * ff, 0.45 * sr) / df).astype(int), 1, nb)
        tot = frc[np.arange(len(vi)), hi_b] - frc[np.arange(len(vi)), lo_b] + EPS
        harm = np.zeros(len(vi))
        for h in range(1, 11):
            fh = h * ff
            ok = fh < 0.45 * sr
            cb = np.round(fh / df).astype(int)
            wb = 1 + np.round(0.02 * fh / df).astype(int)
            lb = np.clip(cb - wb, 0, nb - 1)
            ub = np.clip(cb + wb + 1, 1, nb)
            harm += np.where(ok, frc[np.arange(len(vi)), ub] - frc[np.arange(len(vi)), lb], 0.0)
        hr[vi] = np.clip(harm / tot, 0, 1)
    hr_thr = 0.45
    if len(vi):
        hr_thr = min(0.45, 0.6 * float(np.median(hr[vi])))
    loc_max = maximum_filter1d(rms_db, size=31, mode="nearest")
    cand = voiced & (hr >= hr_thr) & (rms_db >= loc_max - 30.0)
    m_raw = hz_to_midi(np.maximum(f0, 1.0))
    keep = np.zeros(n, dtype=bool)
    i = 0
    while i < n:
        if not cand[i]:
            i += 1
            continue
        j = i + 1
        while j < n and cand[j] and abs(m_raw[j] - m_raw[j - 1]) < 1.0:
            j += 1
        if j - i >= 4:
            a0, b0 = (i + 1, j - 1) if j - i >= 7 else (i, j)
            keep[a0:b0] = True
        i = j
    n_rejected = int(voiced.sum() - keep.sum())
    voiced = keep
    midi = np.where(voiced, hz_to_midi(np.maximum(f0, 1.0)), np.nan)
    # octave-error repair against the local median
    med = median_filter(np.nan_to_num(midi, nan=0.0), size=15, mode="nearest")
    for k in (12.0, -12.0):
        bad = voiced & (np.abs(midi - med - k) < 1.5) & (med > 0)
        midi[bad] -= k
    sm = np.full(n, np.nan)
    vv = np.where(voiced)[0]
    if len(vv):
        tmp = median_filter(np.nan_to_num(midi, nan=0.0), size=5, mode="nearest")
        sm[vv] = tmp[vv]
    # spectral features aligned to pitch frames
    Ps, freqs, ts = stft_power(mono, sr, hop_s=0.01, win_s=0.046)
    mb, _ = mel_bands(Ps, sr, 24)
    lm = np.log1p(mb * 1e3)
    flux = np.r_[0.0, np.maximum(0, np.diff(lm, axis=0)).sum(1)]
    cen = (Ps @ freqs) / (Ps.sum(1) + EPS)
    flux = np.interp(times, ts, flux)
    cen = np.interp(times, ts, cen)
    # ── onsets ──────────────────────────────────────────────────────────
    onsets = set(np.where(gate & ~np.r_[False, gate[:-1]])[0].tolist())
    onsets |= set(np.where(voiced & ~np.r_[False, voiced[:-1]])[0].tolist())
    base = median_filter(flux, size=101, mode="nearest")
    mad = median_filter(np.abs(flux - base), size=101, mode="nearest")
    fpk = _local_peaks(flux, 0.0, 6)
    for i in fpk:
        if flux[i] > base[i] + 4.0 * mad[i] + 1e-3 and gate[i]:
            lo = max(0, i - 10)
            if rms_db[min(n - 1, i + 3)] - rms_db[lo:i + 1].min() > 3.0:
                onsets.add(i)
    prev, nxt, pc, nc = _rolling_nanmean(sm, 8)
    jump = np.abs(nxt - prev)
    jump[(pc < 0.6) | (nc < 0.6)] = 0.0
    # require the new pitch to be stable (rejects glissandi and vibrato)
    ok = np.isfinite(sm)
    z = np.where(ok, sm, 0.0)
    cs, cs2, cn = np.r_[0, np.cumsum(z)], np.r_[0, np.cumsum(z * z)], np.r_[0, np.cumsum(ok)]
    i = np.arange(n)
    hi = np.clip(i + 10, 0, n)
    cnt = np.maximum(cn[hi] - cn[i], 1)
    mu = (cs[hi] - cs[i]) / cnt
    sd = np.sqrt(np.maximum((cs2[hi] - cs2[i]) / cnt - mu * mu, 0))
    jump[sd > 0.55] = 0.0
    for k in _local_peaks(jump, 0.8, 8):
        onsets.add(int(k))
    ons = sorted(onsets)
    merged = []
    for o in ons:
        if not merged or o - merged[-1] >= 5:
            merged.append(o)
    # ── notes ───────────────────────────────────────────────────────────
    notes = []
    for j, o in enumerate(merged):
        nxt_o = merged[j + 1] if j + 1 < len(merged) else n
        off = o + 1
        silent = 0
        while off < nxt_o:
            silent = silent + 1 if not gate[off] else 0
            if silent >= 5:
                off -= 4
                break
            off += 1
        if off - o < 3:
            continue
        seg = sm[o:off]
        good = np.isfinite(seg)
        if good.sum() >= 3 and good.sum() >= 0.3 * max(1, gate[o:off].sum()):
            core = seg[good]
            c0, c1 = int(len(core) * 0.2), max(int(len(core) * 0.8), int(len(core) * 0.2) + 1)
            m = float(np.median(core[c0:c1]))
            pconf = float(np.mean(conf[o:off][good]))
        else:
            m, pconf = float("nan"), 0.0
        en = float(np.mean(10 ** (rms_db[o:off] / 20)))
        notes.append({"on": float(times[o]), "off": float(times[min(off, n - 1)]),
                      "i_on": int(o), "i_off": int(off), "midi": m, "pconf": pconf,
                      "energy": en, "peak_db": float(rms_db[o:off].max()),
                      "flux": float(flux[o:min(o + 4, n)].max())})
    # merge onset fragments: a short note that runs straight into the next one
    # without re-articulation (no energy dip) and either shares its pitch or
    # is the start of a glide is one note, not two
    merged_notes = []
    for nt in notes:
        if merged_notes:
            pv = merged_notes[-1]
            contiguous = nt["i_on"] - pv["i_off"] <= 2
            lo_db = rms_db[max(0, pv["i_off"] - 3):nt["i_on"] + 3].min()
            no_dip = min(pv["peak_db"], nt["peak_db"]) - lo_db < 2.5
            same = (np.isfinite(pv["midi"]) and np.isfinite(nt["midi"]) and
                    abs(pv["midi"] - nt["midi"]) < 0.6)
            short = (pv["off"] - pv["on"]) < 0.13
            if contiguous and no_dip and (same or short):
                seg = sm[pv["i_on"]:nt["i_off"]]
                good = np.isfinite(seg)
                pv["midi"] = float(np.median(seg[good][int(good.sum() * 0.2):])) if good.sum() >= 3 else pv["midi"]
                pv["off"], pv["i_off"] = nt["off"], nt["i_off"]
                pv["peak_db"] = max(pv["peak_db"], nt["peak_db"])
                pv["energy"] = 0.5 * (pv["energy"] + nt["energy"])
                continue
        merged_notes.append(nt)
    notes = merged_notes
    for j, nt in enumerate(notes):
        ioi = (notes[j + 1]["on"] - nt["on"]) if j + 1 < len(notes) else (nt["off"] - nt["on"])
        nt["ioi"] = max(ioi, 0.02)
        nt["dur"] = max(nt["off"] - nt["on"], 0.01)
        nt["artic"] = clip(nt["dur"] / nt["ioi"], 0, 1)
    solo = {"sr": int(sr), "x": mono, "x2d": a, "dur": len(mono) / float(sr),
            "times": times, "midi": sm, "conf": conf, "rms_db": rms_db, "gate": gate,
            "voiced": voiced, "flux": flux, "centroid": cen, "notes": notes,
            "gate_db": float(gate_db), "floor_db": floor_db, "pitch_rejected": n_rejected}
    fidx = np.clip((np.arange(len(mono)) / float(sr) / 0.01).astype(int), 0, n - 1)
    smask = gate[fidx]
    sel = mono[smask] if smask.sum() > int(0.05 * sr) else mono
    solo["active_rms"] = float(np.sqrt(np.mean(sel.astype(np.float64) ** 2)))
    if solo["active_rms"] < 1e-6:
        solo["active_rms"] = float(np.sqrt(np.mean(mono.astype(np.float64) ** 2))) + 1e-6
    n_pitched = sum(1 for t in notes if np.isfinite(t["midi"]))
    print("    Solo: %.2fs, %d notes (%d pitched), voiced %.0f%%, %d pitch frames rejected by evidence" %
          (solo["dur"], len(notes), n_pitched, 100.0 * voiced.sum() / max(1, n), n_rejected))
    if n_pitched == 0:
        warn("no confident pitch found in the solo; harmonic material will be "
             "derived from spectral peaks of each phrase")
    return solo


def _boundary_between(solo, a, b):
    """Cut point in the gap between note a (end) and note b (start)."""
    na, nb = solo["notes"][a], solo["notes"][b]
    gap0, gap1 = na["off"], nb["on"]
    if gap1 - gap0 > 0.06:
        return gap0 + 0.5 * (gap1 - gap0)
    return max(gap0, gap1 - 0.02)


def segment_phrases(solo, P, tg_spans=None):
    notes = solo["notes"]
    dur = solo["dur"]
    mode = P["seg_mode"]
    T = P["phrase_s"]
    cuts = None
    if mode == "textgrid":
        spans = []
        for a, b in sorted(tg_spans or []):
            a, b = max(0.0, a), min(dur, b)
            if spans and a < spans[-1][1]:
                a = spans[-1][1]
            if b - a > 0.05:
                spans.append((a, b))
        if spans:
            # v1.1: the TextGrid intervals ARE the phrases, boundaries kept
            # exactly; time outside them belongs to no phrase (the solo still
            # sounds there, but it generates no orchestral event)
            phrases = []
            for a, b in spans:
                idx = [j for j, nt in enumerate(notes) if a - 1e-6 <= nt["on"] < b]
                ph = {"i": len(phrases), "start": a, "end": b, "notes": idx}
                if idx:
                    ph["s_on"] = max(a, notes[idx[0]]["on"])
                    ph["s_off"] = min(b, max(notes[j]["off"] for j in idx))
                else:
                    ph["s_on"], ph["s_off"] = a, b
                phrases.append(ph)
            print("    Phrases (textgrid): %d (explicit boundaries)" % len(phrases))
            return phrases
        warn("TextGrid segmentation requested but no usable intervals; using adaptive")
        mode = "adaptive"
    if cuts is None and len(notes) < 2:
        n_ph = max(1, int(round(dur / T)))
        cuts = list(np.linspace(0, dur, n_ph + 1))
    if cuts is None and mode == "fixed":
        cuts = [0.0]
        t = T
        onsets = np.array([nt["on"] for nt in notes])
        while t < dur - 0.5 * T:
            near = onsets[np.abs(onsets - t) < 0.3 * T]
            cuts.append(float(near[np.argmin(np.abs(near - t))] - 0.02) if len(near) else t)
            t = cuts[-1] + T
        cuts.append(dur)
    if cuts is None and mode == "events":
        k = P["events_per_phrase"]
        cuts = [0.0] + [_boundary_between(solo, i - 1, i) for i in range(k, len(notes), k)] + [dur]
        if len(cuts) > 2 and len(notes) % k and len(notes) % k < k / 3:
            cuts.pop(-2)
    if cuts is None and mode == "silence":
        cuts = [0.0]
        for i in range(1, len(notes)):
            gap = notes[i]["on"] - notes[i - 1]["off"]
            if gap >= 0.25:
                cuts.append(_boundary_between(solo, i - 1, i))
        cuts.append(dur)
        # merge phrases shorter than 1 s into the neighbour
        changed = True
        while changed and len(cuts) > 2:
            changed = False
            lens = np.diff(cuts)
            k = int(np.argmin(lens))
            if lens[k] < 1.0:
                del cuts[k if k > 0 else 1]
                changed = True
    if cuts is None:  # adaptive
        nn = len(notes)
        iois = np.array([nt["ioi"] for nt in notes])
        med_ioi = float(np.median(iois)) if nn else 0.3
        s = np.zeros(nn + 1)
        times, rms_db = solo["times"], solo["rms_db"]
        dips = np.zeros(nn + 1)
        for i in range(1, nn):
            a, b = notes[i - 1], notes[i]
            ia, ib = a["i_off"], max(a["i_off"] + 1, b["i_on"] + 1)
            dips[i] = max(0.0, 0.5 * (a["peak_db"] + b["peak_db"]) - rms_db[max(0, ia - 2):ib + 2].min())
        med_dip = float(np.median(dips[1:nn])) if nn > 2 else 0.0
        for i in range(1, nn):
            a, b = notes[i - 1], notes[i]
            gap = max(0.0, b["on"] - a["off"])
            dip = max(0.0, dips[i] - med_dip)   # relative to this player's articulation
            leap = abs(b["midi"] - a["midi"]) if np.isfinite(a["midi"]) and np.isfinite(b["midi"]) else 0.0
            length = math.log2(max(a["ioi"], 1e-3) / max(med_ioi, 1e-3))
            art = abs(a["artic"] - b["artic"])
            lo, hi = max(0, i - 4), min(nn, i + 4)
            dens_l = (i - lo) / max(notes[i - 1]["off"] - notes[lo]["on"], 0.1)
            dens_r = (hi - i) / max(notes[hi - 1]["off"] - notes[i]["on"], 0.1)
            dchg = abs(math.log2(max(dens_l, 0.1) / max(dens_r, 0.1)))
            s[i] = (1.6 * clip(gap / 0.35, 0, 2) + 0.8 * clip(dip / 12.0, 0, 1.5) +
                    0.5 * clip(leap / 7.0, 0, 1.5) + 0.6 * clip(length, 0, 2) +
                    0.3 * art + 0.3 * clip(dchg, 0, 1.5))
        on = np.array([nt["on"] for nt in notes] + [notes[-1]["off"]])
        Tmin, Tmax = max(1.0, 0.35 * T), 2.5 * T
        best = np.full(nn + 1, -np.inf)
        prv = np.full(nn + 1, -1, dtype=int)
        best[0] = 0.0
        for i in range(1, nn + 1):
            for j in range(i - 1, -1, -1):
                L = on[i] - on[j] if i < nn else notes[-1]["off"] - on[j]
                if L > Tmax and i - j > 1:
                    break
                if L < Tmin and i < nn:
                    continue
                if not np.isfinite(best[j]):
                    continue
                val = best[j] + (s[i] if i < nn else 0.0) - 2.0 * ((L - T) / T) ** 2
                if val > best[i]:
                    best[i], prv[i] = val, j
        idx = []
        k = nn
        while k > 0 and prv[k] >= 0:
            idx.append(k)
            k = prv[k]
        idx = sorted(i for i in idx if 0 < i < nn)
        cuts = [0.0] + [_boundary_between(solo, i - 1, i) for i in idx] + [dur]
    cuts = sorted(set(float(clip(c, 0, dur)) for c in cuts))
    if cuts[0] > 0:
        cuts = [0.0] + cuts
    if cuts[-1] < dur:
        cuts.append(dur)
    phrases = []
    for k in range(len(cuts) - 1):
        a, b = cuts[k], cuts[k + 1]
        if b - a < 0.05:
            continue
        idx = [j for j, nt in enumerate(notes) if a - 1e-6 <= nt["on"] < b]
        ph = {"i": len(phrases), "start": a, "end": b, "notes": idx}
        if idx:
            ph["s_on"] = notes[idx[0]]["on"]
            ph["s_off"] = min(b, max(notes[j]["off"] for j in idx))
        else:
            ph["s_on"], ph["s_off"] = a, b
        phrases.append(ph)
    print("    Phrases (%s): %d" % (mode, len(phrases)))
    return phrases


def phrase_features(solo, ph, space, P):
    notes = [solo["notes"][j] for j in ph["notes"]]
    sr = solo["sr"]
    a, b = ph["start"], ph["end"]
    seg = solo["x"][int(a * sr):int(b * sr)]
    pitched = [nt for nt in notes if np.isfinite(nt["midi"])]
    pts = []
    if pitched:
        en = np.array([nt["energy"] for nt in pitched])
        en = en / (en.max() + EPS)
        mids = np.array([nt["midi"] for nt in pitched])
        durs = np.array([nt["dur"] for nt in pitched])
        for j, nt in enumerate(pitched):
            w = durs[j] ** 0.7 * (0.4 + 0.6 * en[j] ** 0.5)
            if j == 0:
                w *= 1.2
            if j == len(pitched) - 1:
                w *= 1.5
            if mids[j] == mids.max():
                w *= 1.2
            if mids[j] == mids.min():
                w *= 1.3
            if durs[j] == durs.max():
                w *= 1.3
            pts.append({"midi": float(nt["midi"]), "w": float(w), "on": nt["on"],
                        "dur": nt["dur"], "derived": 0})
    else:
        # unpitched but SOUNDING phrase: measured spectral peaks of its own
        # sounding frames (flagged derived). v1.1: a silent phrase yields no
        # pitch at all - the v1.0 fallback to the global spectral centroid
        # invented material from statistics of other phrases.
        tt = solo["times"]
        sound = solo["gate"] & (tt >= a) & (tt < b)
        if sound.sum() >= 5:
            fidx = np.where(sound)[0]
            chunks = [solo["x"][int(tt[k] * sr):int(tt[k] * sr) + int(0.01 * sr)] for k in fidx]
            snd = np.concatenate(chunks) if chunks else np.zeros(0, np.float32)
            if len(snd) > int(0.05 * sr):
                Ps, freqs, _ = stft_power(snd, sr)
                lt = 10 * np.log10(Ps.mean(0) + EPS)
                pf, pa = spectral_peaks(lt, freqs, n_peaks=5, fmin=60.0)
                for f, amp in zip(pf, pa):
                    if f < 5000:
                        pts.append({"midi": float(hz_to_midi(f)), "w": float(amp), "on": a,
                                    "dur": b - a, "derived": 1})
                if not pts:
                    # sounding but peakless (broadband noise): the phrase's OWN
                    # spectral centroid, measured on its sounding frames
                    pm = Ps.mean(0)
                    cen = float(np.sum(freqs * pm) / (np.sum(pm) + EPS))
                    pts.append({"midi": float(hz_to_midi(clip(cen, 60.0, 4000.0))), "w": 1.0,
                                "on": a, "dur": b - a, "derived": 1})
    ints = []
    for j in range(1, len(pitched)):
        ints.append((pitched[j]["midi"] - pitched[j - 1]["midi"],
                     pitched[j]["dur"] + pitched[j - 1]["dur"]))
    tt = solo["times"]
    sounding = bool((solo["gate"] & (tt >= a) & (tt < b)).sum() >= 5)
    if pts:
        W = np.array([p["w"] for p in pts])
        M = np.array([p["midi"] for p in pts])
        reg = float(np.sum(W * M) / np.sum(W))
        rng_m = float(M.max() - M.min())
    else:
        M = np.zeros(0)
        reg, rng_m = None, 0.0
    contour = float(np.sign(M[-1] - M[0])) if len(M) > 1 else 0.0
    d = describe(seg, sr, max_s=8.0) if (sounding and len(seg) > int(0.05 * sr)) else None
    e = space.embed(raw_feature_vector(d))[0] if d else space.mu.copy()
    seg_rms = float(np.sqrt(np.mean(seg.astype(np.float64) ** 2))) if len(seg) else 0.0
    ph.update({"pitches": pts, "intervals": ints, "register": reg,
               "range": rng_m, "contour": contour, "silent": not sounding,
               "density": len(notes) / max(ph["s_off"] - ph["s_on"], 0.25),
               "dur": b - a, "sound_dur": ph["s_off"] - ph["s_on"],
               "energy_db": max(20 * math.log10(seg_rms + 1e-9), solo.get("gate_db", -80.0)),
               "emb": e, "env_bands": np.array(d["env_bands"]) if d else np.zeros(24),
               "band_hz": np.array(d["band_hz"]) if d else np.geomspace(60, 12000, 24),
               "xy": space.project(e)[0].tolist(), "n_pitched": len(pitched)})
    return ph


# ─────────────────────────────────────────────────────────────────────────────
# Evolution of compositional dimensions
# ─────────────────────────────────────────────────────────────────────────────

def drift_value(shape, p):
    if shape == "rise":
        return p - 0.5
    if shape == "fall":
        return 0.5 - p
    if shape == "arc":
        return math.sin(math.pi * p) - 0.5
    if shape == "wave":
        return 0.5 * math.sin(2 * math.pi * p)
    return 0.0


def dims_at(P, p):
    """Effective values of the independent dimensions at form position p."""
    base = {"fidelity": P["fidelity"], "timbral": P["timbral_relation"],
            "density": P["density"], "independence": P["independence"],
            "motion": P["motion"], "identity": P["identity"], "contrast": 1.0}
    lim = {"fidelity": (0, 1), "timbral": (-1, 1), "density": (0, 1),
           "independence": (0, 1), "motion": (0, 1), "identity": (0, 1),
           "contrast": (0.3, 1.7)}
    out = dict(base)
    for k, (shape, amt) in DRIFTS[P["drift"]].items():
        if k in out:
            out[k] = clip(out[k] + P["evolution"] * amt * drift_value(shape, p) * 2.0, *lim[k])
    return out


# ─────────────────────────────────────────────────────────────────────────────
# D — Harmonic construction (separate from realization)
# ─────────────────────────────────────────────────────────────────────────────

def _quant(m, micro):
    return float(m) if micro else float(round(m))


def _salient(pts, micro):
    """Accumulate weights per pitch (semitone, or 25-cent bins if micro)."""
    acc = {}
    for p in pts:
        key = round(p["midi"] * 4) / 4.0 if micro else float(round(p["midi"]))
        e = acc.setdefault(key, {"midi": 0.0, "w": 0.0, "n": 0, "derived": 0})
        e["midi"] += p["midi"] * p["w"]
        e["w"] += p["w"]
        e["n"] += 1
        e["derived"] = max(e["derived"], int(p.get("derived", 0)))
    out = []
    for k, e in acc.items():
        m = e["midi"] / max(e["w"], EPS)
        out.append({"midi": _quant(m, micro), "w": e["w"] * (1.0 + 0.25 * (e["n"] - 1)),
                    "src": float(m), "derived": e["derived"]})
    out.sort(key=lambda r: -r["w"])
    tot = sum(r["w"] for r in out) or 1.0
    for r in out:
        r["w"] /= tot
    return out


def _into_range(m, lo, hi):
    while m < lo:
        m += 12.0
    while m > hi:
        m -= 12.0
    return m


def choose_hybrid_mode(ph, rng):
    ints = [abs(round(i)) % 12 for i, _ in ph["intervals"] if abs(i) > 0.4]
    rep = 0.0
    if len(ints) >= 3:
        vals, cnts = np.unique(ints, return_counts=True)
        rep = cnts.max() / len(ints)
    n = ph["n_pitched"]
    long_notes = n and ph["sound_dur"] / max(n, 1) > 0.6
    if n <= 3:
        cands = {"octave": 1.0, "spectral": 0.8, "literal": 0.3}
    elif ph["density"] > 4.0:
        cands = {"weighted": 1.0, "interval": 0.6, "octave": 0.4}
    elif rep > 0.45:
        cands = {"interval": 1.2, "octave": 0.4, "weighted": 0.3}
    elif long_notes and ph["contour"] > 0:
        cands = {"spectral": 1.0, "octave": 0.5, "literal": 0.3}
    else:
        cands = {"literal": 0.6, "octave": 0.8, "weighted": 0.5, "spectral": 0.4}
    k = list(cands)
    w = np.array([cands[x] for x in k])
    return k[int(rng.choice(len(k), p=w / w.sum()))]


def build_chord(ph, nxt, memory_pool, P, dims, rng, mode, anticipate=False):
    micro = mode == "microtonal"
    sal = _salient(ph["pitches"], micro)
    n_v = int(clip(round(P["voices"] * (0.55 + 0.9 * dims["density"])), 2, 16))
    spread = P["register_spread"]
    reg = ph["register"]
    if reg is None:      # silent phrase: register of whatever material exists
        if nxt is not None and nxt.get("register") is not None:
            reg = nxt["register"]
        elif memory_pool:
            reg = float(np.mean(list(memory_pool.keys())))
        else:
            reg = 60.0
    centre = reg - 5.0
    lo = clip(centre - spread * 12 * 0.6, 26.0, 84.0)
    hi = clip(centre + spread * 12 * 0.4, lo + 7.0, 103.0)
    if not sal:
        # v1.1: silence stays silence unless memory or anticipation supplies
        # material explicitly
        mats = []
        if nxt is not None and (mode == "anticipation" or anticipate) and nxt["pitches"]:
            mats += [(r, "anticipation") for r in _salient(nxt["pitches"], micro)]
        if memory_pool and mode == "memory" and P["harmonic_memory"] > 0.02:
            mats += [({"midi": m, "w": w, "src": m, "derived": 0}, "memory")
                     for m, w in sorted(memory_pool.items(), key=lambda kv: -kv[1])]
        lo = clip(centre - spread * 12 * 0.6, 26.0, 84.0)
        hi = clip(centre + spread * 12 * 0.4, lo + 7.0, 103.0)
        voices = []
        for r, kind in mats[:max(2, int(round(n_v * 0.6)))]:
            m = float(clip(_into_range(r["midi"], lo, hi), 24.0, 108.0))
            if not micro:
                m = float(round(m))
            if all(abs(m - v["midi"]) > 0.3 for v in voices):
                voices.append({"midi": m, "w": float(r["w"]), "kind": kind,
                               "src": float(r["src"]), "origin": kind})
        voices.sort(key=lambda v: v["midi"])
        for j, v in enumerate(voices):
            v["j"] = j
        return {"voices": voices, "mode": "silent", "salient": [], "lo": lo, "hi": hi}
    used_mode = choose_hybrid_mode(ph, rng) if mode == "hybrid" else mode
    voices = []

    def add(m, w, kind, src=None, origin=None):
        if origin is None:
            origin = {"spectral": "generated", "interval": "generated",
                      "memory": "memory", "anticipation": "anticipation"}.get(kind, "melody")
        voices.append({"midi": float(m), "w": float(w), "kind": kind,
                       "src": float(src if src is not None else m), "origin": origin})

    def literal(k):
        for r in sal[:k]:
            add(_into_range(r["midi"], lo - 6, hi + 6), r["w"], "literal", r["src"],
                "spectrum" if r.get("derived") else None)

    def partials(f_m, k, kinds="spectral", wscale=1.0):
        f0 = midi_to_hz(f_m)
        st = P["partial_stretch"]
        pcs = [r["midi"] % 12 for r in sal]
        cands = []
        for h in range(1, 33):
            f = f0 * h ** (1.0 + st)
            m = float(hz_to_midi(f))
            if m > hi + 4:
                break
            match = 0.0
            for pc in pcs:
                dpc = abs(((m - pc + 6) % 12) - 6)
                if dpc < 0.4:
                    match = max(match, 1.0 - dpc / 0.4)
            cands.append((1.0 / h ** 0.6 + 1.2 * match, m, h))
        cands.sort(key=lambda c: -c[0])
        for sc, m, h in cands[:k]:
            add(m, wscale * sc / 3.0, kinds, f_m)

    if used_mode in ("literal", "microtonal"):
        literal(n_v)
        if micro:
            for v in voices:
                v["kind"] = "microtonal"
    elif used_mode == "weighted":
        alloc = np.array([r["w"] for r in sal[:n_v]])
        cnt = np.maximum(1, np.floor(alloc / alloc.sum() * n_v)).astype(int)
        for r, c in zip(sal[:n_v], cnt):
            base = _into_range(r["midi"], lo, hi)
            add(base, r["w"], "literal", r["src"])
            for j in range(1, c):
                m2 = base + 12 * ((j + 1) // 2) * (1 if j % 2 else -1)
                if lo - 3 <= m2 <= hi + 3:
                    add(m2, r["w"] * 0.6, "doubling", r["src"])
    elif used_mode == "octave":
        pcs = sal[:n_v]
        bass = min(pcs[:max(1, min(3, len(pcs)))], key=lambda r: r["src"])
        bm = _into_range(bass["midi"], lo, lo + 12)
        add(bm, bass["w"], "octave", bass["src"])
        cur = bm
        rest = [r for r in pcs if r is not bass]
        for r in rest:
            m = cur + 3.0 + (r["midi"] - cur - 3.0) % 12.0
            if m > hi:
                m = _into_range(m, lo + 7, hi)
            add(m, r["w"], "octave", r["src"])
            cur = max(cur, m) if m > cur else cur
        k = 0
        while len(voices) < n_v and sal:
            r = sal[k % min(len(sal), 3)]
            gaps = sorted(v["midi"] for v in voices)
            span = np.r_[lo, gaps, hi]
            g = int(np.argmax(np.diff(span)))
            target = 0.5 * (span[g] + span[g + 1])
            m = target + ((r["midi"] - target + 6) % 12) - 6
            add(m, r["w"] * 0.5, "doubling", r["src"])
            k += 1
            if k > 24:
                break
    elif used_mode == "spectral":
        root = min(sal[:max(1, min(3, len(sal)))], key=lambda r: r["src"])
        fm = _into_range(root["midi"], lo - 12, lo + 2)
        add(_into_range(sal[0]["midi"], lo, hi), sal[0]["w"], "literal", sal[0]["src"])
        partials(fm, n_v - 1)
    elif used_mode == "interval":
        ints = [(abs(i), w) for i, w in ph["intervals"] if abs(i) > 0.4]
        acc = {}
        for i, w in ints:
            k = float(round(i)) if not micro else round(i * 4) / 4.0
            k = k if k <= 12 else k % 12 or 12.0
            acc[k] = acc.get(k, 0.0) + w
        top = [k for k, _ in sorted(acc.items(), key=lambda kv: -kv[1])[:3]] or [7.0, 4.0]
        m = _into_range(sal[0]["midi"], lo, lo + 12)
        add(m, sal[0]["w"], "literal", sal[0]["src"])
        j = 0
        while len(voices) < n_v:
            m += top[j % len(top)]
            if m > hi + 2:
                break
            add(m, 0.6 / (1 + j * 0.3), "interval", voices[-1]["midi"])
            j += 1
    elif used_mode == "memory":
        k = max(1, int(round(n_v * (1.0 - 0.6 * P["harmonic_memory"]))))
        literal(k)
    elif used_mode == "anticipation":
        literal(max(1, n_v // 2))
        if nxt is not None:
            for r in _salient(nxt["pitches"], micro)[:n_v - len(voices)]:
                add(_into_range(r["midi"], lo, hi), r["w"] * 0.9, "anticipation", r["src"])
    # harmonic memory (independent dimension)
    hm = P["harmonic_memory"] * (1.6 if used_mode == "memory" else 1.0)
    if memory_pool and hm > 0.02:
        k_mem = int(round(min(n_v, len(memory_pool)) * clip(hm, 0, 1) * 0.6))
        present = [v["midi"] % 12 for v in voices]
        cands = sorted(memory_pool.items(), key=lambda kv: -kv[1])
        for m, w in cands:
            if k_mem <= 0:
                break
            if not any(abs(((m - pc + 6) % 12) - 6) < 0.3 for pc in present):
                add(_into_range(m, lo, hi), w * hm, "memory", m)
                present.append(m % 12)
                k_mem -= 1
    # fidelity: below 1 some literal voices give way to derived partials
    f = dims["fidelity"]
    n_der = int(round((1.0 - f) * n_v * 0.6))
    if n_der > 0 and used_mode not in ("spectral",):
        lits = [v for v in voices if v["kind"] in ("literal", "doubling", "octave", "microtonal")]
        lits.sort(key=lambda v: v["w"])
        for v in lits[:max(0, len(lits) - 2)][:n_der]:
            voices.remove(v)
        bass = min((v["midi"] for v in voices), default=lo)
        partials(_into_range(bass, lo - 12, lo + 2), n_der, "spectral", 0.8)
    # quantise to ET unless microtonal preservation or spectral partials
    for v in voices:
        if not micro and v["kind"] not in ("spectral",):
            v["midi"] = float(round(v["midi"]))
        v["midi"] = float(clip(_into_range(v["midi"], lo - 6, hi + 6), 24.0, 108.0))
    voices.sort(key=lambda v: (-v["w"]))
    kept = []
    for v in voices:
        if all(abs(v["midi"] - k["midi"]) > 0.3 for k in kept):
            kept.append(v)
    kept = kept[:n_v]
    kept.sort(key=lambda v: v["midi"])
    for j, v in enumerate(kept):
        v["j"] = j
        if ph.get("n_pitched", 1) == 0 and v["origin"] == "melody":
            v["origin"] = "spectrum"      # measured spectral peaks, not notes
    return {"voices": kept, "mode": used_mode, "salient": sal, "lo": lo, "hi": hi}


def update_memory(pool, chord, ph, P, micro=False):
    hm = P["harmonic_memory"]
    for k in list(pool):
        pool[k] *= (0.45 + 0.5 * hm)
        if pool[k] < 0.03:
            del pool[k]
    for r in chord["salient"][:4]:
        # v1.1: microtonal operation keeps the exact pitch class (cents)
        key = (round((r["midi"] % 12.0) * 100.0) / 100.0 if micro
               else float(round(r["midi"])) % 12) + 60.0
        pool[key] = pool.get(key, 0.0) + r["w"] * (0.5 + hm)


# ─────────────────────────────────────────────────────────────────────────────
# E — Concertante plan: relations, timeline, dynamics
# ─────────────────────────────────────────────────────────────────────────────

ARC = {  # relation weights at the opening, middle, close of the form
    "response": (0.35, 0.10, 0.10), "interruption": (0.10, 0.20, 0.05),
    "anticipation": (0.10, 0.15, 0.05), "interference": (0.10, 0.25, 0.15),
    "fusion": (0.05, 0.05, 0.30), "resonance": (0.20, 0.05, 0.25),
    "counterpoint": (0.10, 0.20, 0.10)}


def plan_relations(phrases, P, rng):
    n = len(phrases)
    out = []
    for i, ph in enumerate(phrases):
        p = i / max(1, n - 1)
        if P["relation"] != "evolving":
            r = P["relation"]
            if r == "anticipation" and i == n - 1:
                r = "resonance"
            out.append(r)
            continue
        w = {}
        for r, (a, m, c) in ARC.items():
            w[r] = a + (m - a) * clip(p * 2, 0, 1) if p < 0.5 else m + (c - m) * clip(p * 2 - 1, 0, 1)
        gap_after = (phrases[i + 1]["s_on"] - ph["s_off"]) if i + 1 < n else 2.0
        if gap_after > 0.4:
            w["response"] *= 2.0
        if ph["density"] > 3.0:
            w["interruption"] *= 1.5
            w["interference"] *= 1.3
        if ph["sound_dur"] > 1.5 * P["phrase_s"]:
            w["counterpoint"] *= 1.5
        if i == n - 1:
            w["anticipation"] = 0.0
            w["resonance"] *= 2.0
            w["fusion"] *= 2.0
        if out:
            w[out[-1]] *= 0.3
        if len(out) >= 2 and out[-1] == out[-2]:
            w[out[-1]] *= 0.1
        k = list(w)
        pr = np.array([w[x] for x in k]) + 1e-6
        temp = 0.35 + 1.2 * P["randomness"]
        pr = pr ** (1.0 / temp)
        out.append(k[int(rng.choice(len(k), p=pr / pr.sum()))])
    return out


HYBRID_MORPH = {"interruption": ["explosive", "fragmented"],
                "response": ["decay", "blooming", "block"],
                "anticipation": ["emergence", "blooming"],
                "interference": ["fragmented", "acceleration", "block"],
                "fusion": ["emergence", "blooming"],
                "resonance": ["decay", "blooming"],
                "counterpoint": ["acceleration", "fragmented", "disintegration"]}


def pick_morph(rel, prev, P, rng):
    if P["morphology"] != "hybrid":
        return P["morphology"]
    c = [m for m in HYBRID_MORPH[rel] if m != prev] or HYBRID_MORPH[rel]
    return c[int(rng.integers(len(c)))]


def plan_events(solo, phrases, relations, P, rng):
    """Event descriptors in SOURCE time plus timeline insertions."""
    events, inserts = [], []
    n = len(phrases)
    prev_morph = None
    n_ins0 = 0
    for i, ph in enumerate(phrases):
        rel = relations[i]
        p = i / max(1, n - 1)
        dims = dims_at(P, p)
        ind = dims["independence"]
        base_L = P["event_scale"] * clip(ph["sound_dur"] * 0.8, 1.5, 8.0)
        nxt = phrases[i + 1] if i + 1 < n else None
        ns = nxt["s_on"] if nxt else solo["dur"]
        if ph["sound_dur"] < 0.8 and rel not in ("resonance", "interference") \
                and rng.random() < 0.3 + 0.3 * (1 - ind):
            # tacet: very short phrases sometimes pass without an event
            events.append({"phrase": i, "rel": "tacet", "t0": None})
            continue
        morph = pick_morph(rel, prev_morph, P, rng)
        prev_morph = morph
        L = base_L * {"decay": 1.6, "explosive": 1.1, "emergence": 1.3, "blooming": 1.3,
                      "disintegration": 1.3}.get(morph, 1.0)
        jit = ind * 0.25 * L * (rng.random() - 0.5)
        sub = [0.0]
        harm_src = i
        ins_t = None
        if rel == "response":
            t0 = ph["s_off"] + 0.05 + 0.2 * rng.random() + max(0.0, jit)
            if P["timeline"] == "insertion":
                ins_t = ph["s_off"] + 0.01
                inserts.append((ins_t, 0.6 * L))
        elif rel == "interruption":
            cand = [solo["notes"][j] for j in ph["notes"]
                    if ph["s_on"] + 0.4 * ph["sound_dur"] <= solo["notes"][j]["on"]
                    <= ph["s_on"] + 0.85 * ph["sound_dur"]]
            if cand:
                nt = max(cand, key=lambda q: q["flux"] * (1 + rng.random() * ind))
                t0 = nt["on"]
            else:
                t0 = ph["s_on"] + 0.6 * ph["sound_dur"]
            L *= 0.55
            if P["timeline"] == "insertion":
                inserts.append((t0, 0.55 * L))
        elif rel == "anticipation":
            if nxt is not None:
                harm_src = i + 1
                lead = clip(0.6 * L, 0.6, 4.0)
                t0 = max(ph["s_on"] + 0.5 * ph["sound_dur"], ns - lead) + jit * 0.5
                if P["timeline"] == "insertion":
                    inserts.append((ns - 0.01, lead * 0.6))
            else:
                rel = "resonance"
                t0 = ph["s_on"]
        elif rel == "interference":
            t0 = ph["s_on"] + 0.15 * ph["sound_dur"] + jit
            L = max(L, 0.9 * ph["sound_dur"])
        elif rel == "fusion":
            t0 = ph["s_on"] + 0.3 * ph["sound_dur"]
            L = max(L, (ph["sound_dur"] * 0.7 + 1.5) * min(1.0, P["event_scale"]))
        if rel == "resonance":
            t0 = ph["s_on"]
            L = max(L, (ph["sound_dur"] + 1.5) * min(1.0, P["event_scale"]))
        if rel == "counterpoint":
            t0 = ph["s_on"] + 0.1 * ph["sound_dur"]
            span = max(ns - t0, ph["sound_dur"]) * (0.8 + 0.4 * ind)
            k = int(clip(2 + round(ind * 2 + rng.random() * 1.5), 2, 4))
            iois = rng.gamma(2.0 + 4.0 * (1 - ind), 1.0, size=k)
            sub = list(np.cumsum(np.r_[0.0, iois[:-1]]) / iois.sum() * span * 0.75)
            L = max(1.2, span / k * 1.4)
        t0 = max(0.0, t0)
        ev = {"phrase": i, "rel": rel, "morph": morph, "t0": float(t0),
              "L": float(L), "sub": [float(s) for s in sub], "harm_src": harm_src,
              "dims": dims, "p": p}
        if ins_t is not None:
            ev["ins"] = float(ins_t)
        ev["ins_list"] = list(inserts[n_ins0:])
        n_ins0 = len(inserts)
        events.append(ev)
    return events, sorted(inserts)


class TimeMap:
    """Source-to-output time with silent insertions in the solo."""

    def __init__(self, inserts):
        self.ins = [(float(t), float(g)) for t, g in inserts if g > 0.02]

    def out(self, t, include_at=False):
        s = 0.0
        for ti, g in self.ins:
            if ti < t or (include_at and ti == t):
                s += g
        return t + s

    def segments(self, dur):
        """Solo pieces (src_a, src_b, out_a)."""
        pts = [0.0] + [t for t, _ in self.ins] + [dur]
        segs = []
        for a, b in zip(pts[:-1], pts[1:]):
            if b > a:
                segs.append((a, b, self.out(a, include_at=True)))
        return segs


def event_dynamics(events, phrases, P):
    c = P["contrast_db"]
    raw = []
    rel_off = {"interruption": 0.5, "response": 0.2, "interference": -0.1,
               "fusion": 0.1, "resonance": -0.2, "anticipation": -0.3,
               "counterpoint": -0.15}
    e_db = np.array([phrases[ev["phrase"]]["energy_db"] for ev in events])
    mu, sd = (e_db.mean(), e_db.std() + 1e-6) if len(e_db) else (0.0, 1.0)
    for k, ev in enumerate(events):
        v = 0.35 * (e_db[k] - mu) / sd + rel_off.get(ev["rel"], 0.0) * 1.5 + \
            0.6 * math.sin(math.pi * ev["p"]) - 0.3
        v *= ev["dims"]["contrast"]
        raw.append(v)
    raw = np.array(raw)
    if len(raw) >= 2 and raw.max() - raw.min() > 1e-6:
        z = (raw - raw.min()) / (raw.max() - raw.min()) - 0.5
    else:
        z = np.zeros(len(raw))
    for k, ev in enumerate(events):
        ev["dyn_db"] = float(P["dyn_center_db"] + c * z[k])


# ─────────────────────────────────────────────────────────────────────────────
# F — Orchestration: role slots, realization costs, joint selection
# ─────────────────────────────────────────────────────────────────────────────

GRID_HZ = np.geomspace(60.0, 12000.0, 24)
GRID_ST = 12.0 * math.log2(12000.0 / 60.0) / 23.0     # semitones per grid step


class CorpusArrays:
    def __init__(self, units, space):
        U = len(units)
        self.U = U
        self.probs = np.array([u["probs"] for u in units])
        f0 = np.array([u["f0"] for u in units])
        fc = np.array([u["f0_conf"] for u in units])
        self.f0m = np.where((f0 > 0) & (fc > 0.2), hz_to_midi(np.maximum(f0, 1)), np.nan)
        self.peak_m = np.full((U, 12), np.nan)
        self.peak_a = np.zeros((U, 12))
        for i, u in enumerate(units):
            pf = np.array(u["peaks_f"][:12])
            if len(pf):
                self.peak_m[i, :len(pf)] = hz_to_midi(pf)
                self.peak_a[i, :len(pf)] = np.array(u["peaks_a"][:12])
        self.eb = np.zeros((U, 24))
        for i, u in enumerate(units):
            bh = np.array(u["band_hz"])
            db = np.array(u["env_bands"])
            v = np.interp(np.log(GRID_HZ), np.log(bh), db, left=db[0] - 20, right=db[-1] - 20)
            lin = 10 ** ((v - v.max()) / 10.0)
            self.eb[i] = lin / lin.sum()
        g = lambda k: np.array([u[k] for u in units], dtype=np.float64)
        self.dur, self.attack, self.decay = g("dur"), g("attack"), g("decay")
        self.transient, self.flat, self.mod = g("transient"), g("flatness"), g("mod")
        self.cen = g("centroid")
        self.rms_db = g("rms_db")
        pp, pi, pn, pc, py, pe = self.probs.T
        low = 1 - np.clip((np.log(np.maximum(self.cen, 50)) - math.log(150)) / math.log(5000 / 150.0), 0, 1)
        high = 1 - low
        sus = np.clip(self.decay / 1.5, 0, 1)
        self.role = np.stack([
            0.5 * self.transient + 0.3 * (1 - np.clip(self.attack / 0.1, 0, 1)) + 0.2 * pc,
            0.5 * low + 0.3 * sus + 0.2 * (1 - self.transient),
            0.35 * np.clip(self.dur / 3.0, 0, 1) + 0.25 * (1 - np.clip(self.mod, 0, 1)) +
            0.2 * np.clip(self.decay / 2.0, 0, 1) + 0.2 * (1 - self.flat),
            0.4 * high + 0.3 * np.clip(self.flat * 3, 0, 1) + 0.3 * np.clip(self.mod, 0, 1),
            0.5 * np.clip(self.decay / 2.5, 0, 1) + 0.25 * pe + 0.25 * (pi + 0.5 * pp)], axis=1)
        self.E = space.E
        self.space = space

    def realization(self, m, P, identity, idx=None):
        """Per-unit cost of realizing target midi m; returns (cost, method,
        shift_semitones, peak_index). Vectorised over units or a subset."""
        sl = slice(None) if idx is None else idx
        pp, pi, pn, pc, py, pe = self.probs[sl].T
        k_id = 0.6 + 1.2 * identity
        max_shift = 7.0 + 17.0 * (1.0 - identity)
        sh = m - self.f0m[sl]
        c_shift = np.where(np.isfinite(sh), np.abs(np.nan_to_num(sh)) / 12.0 * k_id, np.inf)
        c_shift = c_shift + np.where(np.abs(np.nan_to_num(sh, nan=99)) > max_shift, 3.0, 0.0)
        pm = self.peak_m[sl]
        psh = m - pm
        cpk = np.abs(psh) / 12.0 * k_id - 0.25 * self.peak_a[sl]
        cpk = np.where(np.isfinite(cpk), cpk, np.inf)
        cpk = cpk + np.where(np.abs(np.nan_to_num(psh, nan=99)) > max_shift, 3.0, 0.0)
        kpk = np.argmin(cpk, axis=1)
        c_align = cpk[np.arange(len(kpk)), kpk]
        f = float(midi_to_hz(m))
        exc = np.array([np.interp(math.log(f), np.log(GRID_HZ), row) for row in self.eb[sl]])
        exc = exc / (self.eb[sl].max(axis=1) + EPS)
        c_res = 0.3 + 0.6 * (1 - exc) + 0.5 * identity * P["res_strength"] * (1 - P["noise_keep"])
        w_sh = pp + 0.3 * py
        w_al = pi + 0.5 * pc * (1 - self.flat[sl]) + 0.3 * pe
        w_rs = pn + 0.6 * pc * np.clip(self.flat[sl] * 3, 0, 1) + 0.5 * py + 0.4 * pe + 0.15
        b = P["realization_bias"]
        if b > 0:
            w_rs = w_rs + b * (1 - w_rs)
            w_sh, w_al = w_sh * (1 - b), w_al * (1 - b)
        elif b < 0:
            w_rs = w_rs * (1 + b)
        tot = np.stack([c_shift + 1.2 * (1 - np.clip(w_sh * 1.6, 0, 1)),
                        c_align + 1.2 * (1 - np.clip(w_al * 1.6, 0, 1)),
                        c_res + 1.2 * (1 - np.clip(w_rs * 1.6, 0, 1))], axis=1)
        if b >= 0.95:
            tot[:, 0] = tot[:, 1] = np.inf
        meth = np.argmin(tot, axis=1)
        cost = tot[np.arange(len(meth)), meth]
        shift = np.where(meth == 0, np.nan_to_num(sh),
                         np.where(meth == 1, np.nan_to_num(psh[np.arange(len(kpk)), kpk]), 0.0))
        return cost, meth, shift, kpk


ROLE_MIX = {
    "explosive": [0.30, 0.20, 0.20, 0.10, 0.20], "block": [0.15, 0.25, 0.45, 0.10, 0.05],
    "emergence": [0.05, 0.25, 0.35, 0.25, 0.10], "blooming": [0.15, 0.25, 0.20, 0.25, 0.15],
    "fragmented": [0.35, 0.20, 0.15, 0.20, 0.10], "acceleration": [0.30, 0.20, 0.15, 0.20, 0.15],
    "disintegration": [0.10, 0.20, 0.35, 0.10, 0.25], "decay": [0.20, 0.20, 0.15, 0.10, 0.35]}

HYBRID_STRAT = {"interruption": ["opposition", "diversity"],
                "response": ["complementarity", "similarity"],
                "anticipation": ["similarity", "fusion"],
                "interference": ["diversity", "opposition"],
                "fusion": ["fusion"], "resonance": ["similarity", "complementarity"],
                "counterpoint": ["diversity", "complementarity"]}


def plan_slots(chord, morph, n_layers):
    mix = np.array(ROLE_MIX[morph]) * n_layers
    cnt = np.floor(mix).astype(int)
    for k in np.argsort(-(mix - cnt))[:n_layers - cnt.sum()]:
        cnt[k] += 1
    if n_layers >= 3 and cnt[1] == 0:
        cnt[1] = 1
        cnt[int(np.argmax(cnt))] -= 1
    voices = chord["voices"]
    nv = len(voices)
    order = sorted(range(nv), key=lambda j: -voices[j]["w"])
    slots = []
    low_i, high_i, mid_k = 0, nv - 1, 0
    for r, c in enumerate(cnt):
        for _ in range(c):
            if ROLES[r] == "body":
                j = min(low_i, nv - 1)
                low_i += 1
            elif ROLES[r] == "texture":
                j = max(high_i, 0)
                high_i -= 1
            else:
                j = order[mid_k % nv]
                mid_k += 1
            slots.append({"role": r, "voice": j})
    # make sure every voice is offered at least once if layers allow
    covered = {s["voice"] for s in slots}
    missing = [j for j in order if j not in covered]
    dup = [s for s in slots if sum(1 for t in slots if t["voice"] == s["voice"]) > 1
           and ROLES[s["role"]] not in ("body",)]
    for j, s in zip(missing, dup):
        s["voice"] = j
    return slots


def select_layers(ev, chord, ph, CA, P, mem_counts, used_centroid, rng, far_anchor):
    dims = ev["dims"]
    identity = dims["identity"]
    morph = ev["morph"]
    strategy = P["strategy"]
    if strategy == "hybrid":
        c = HYBRID_STRAT[ev["rel"]]
        strategy = c[int(rng.integers(len(c)))]
    ev["strategy"] = strategy
    n_layers = int(clip(round(2 + 12 * dims["density"]), 2, 16))
    if ev["rel"] == "counterpoint":
        n_layers = max(n_layers, 2 * len(ev["sub"]))
    slots = plan_slots(chord, morph, n_layers)
    voices = chord["voices"]
    U = CA.U
    # ── static (per-unit) terms ─────────────────────────────────────────
    d_solo = CA.space.dist(ph["emb"])
    rank = lambda v: (np.argsort(np.argsort(v)) / max(1, len(v) - 1)) if len(v) > 1 else np.zeros(len(v))
    sim_r = rank(-d_solo)
    tr = dims["timbral"] + {"similarity": 0.6, "opposition": -0.6, "fusion": 0.4}.get(strategy, 0.0)
    tr = clip(tr, -1.2, 1.2)
    term_t = tr * (2 * sim_r - 1)
    if strategy == "evolution":
        tgt = (1 - ev["p"]) * ph["emb"] + ev["p"] * far_anchor
        term_t = 0.5 * term_t + 1.2 * (2 * rank(-CA.space.dist(tgt)) - 1)
    if strategy == "complementarity":
        se = 10 ** ((np.interp(np.log(GRID_HZ), np.log(ph["band_hz"]),
                               ph["env_bands"]) - np.max(ph["env_bands"])) / 10.0)
        se = se / (se.max() + EPS)
        comp = CA.eb @ (1 - se)
        term_t = term_t + 0.9 * (2 * rank(comp) - 1)
    om = P["orch_memory"]
    cnt = np.array([mem_counts.get(i, 0.0) for i in range(U)])
    term_m = om * 1.2 * np.log1p(cnt) - (1 - om) * 0.5 * np.minimum(cnt, 2.0)
    if used_centroid is not None:
        term_m += (1 - om) * 0.5 * (2 * rank(CA.space.dist(used_centroid)) - 1)
    rnd = P["randomness"] if strategy != "random" else max(P["randomness"], 0.8)
    static_common = term_t + term_m
    S, R = [], []
    for s in slots:
        m = voices[s["voice"]]["midi"]
        cost, meth, shift, kpk = CA.realization(m, P, identity)
        need = ev["L"]
        dur_fit = np.where((meth != 2) & (CA.dur < 0.4 * need) & (s["role"] in (1, 2, 4)), -0.3, 0.0)
        sc = 1.4 * CA.role[:, s["role"]] - cost + static_common + dur_fit + \
            rng.gumbel(size=U) * (0.1 + 1.0 * rnd)
        S.append(sc)
        R.append((cost, meth, shift, kpk))
    w_div = {"diversity": 1.0, "fusion": -0.8, "similarity": -0.2,
             "opposition": 0.3}.get(strategy, 0.4)
    w_mask = 0.25 if strategy == "fusion" else 0.8
    need_attack = morph in ("explosive", "fragmented", "decay") or ev["rel"] == "interruption"

    env_cache, dist_cache = {}, {}

    def env_of(k, u):
        key = (k, u, slots[k]["voice"])
        if key not in env_cache:
            env_cache[key] = _env_of(k, u)
        return env_cache[key]

    def pdist(a, b):
        key = (a, b) if a < b else (b, a)
        if key not in dist_cache:
            dist_cache[key] = min(2.5, float(np.sqrt(((CA.E[a] - CA.E[b]) ** 2).sum()) / CA.space.sigma))
        return dist_cache[key]

    def _env_of(k, u):
        meth, shift = R[k][1][u], R[k][2][u]
        if meth == 2:
            mm = voices[slots[k]["voice"]]["midi"]
            bump = np.exp(-0.5 * ((12 * np.log2(GRID_HZ / midi_to_hz(mm))) / 9.0) ** 2)
            bump /= bump.sum()
            return P["noise_keep"] * CA.eb[u] + (1 - P["noise_keep"]) * bump
        if abs(shift) < 0.05:
            return CA.eb[u]
        # v1.1: transposing UP by `shift` semitones moves energy to higher
        # grid bands, so the predicted envelope is e(g - shift).  Verified
        # against measured envelopes of rendered transpositions (mean total-
        # variation error 0.32 with this sign, 0.76 with the v1.0 sign).
        g = np.arange(24) - shift / GRID_ST
        e = np.interp(g, np.arange(24), CA.eb[u], left=0, right=0)
        e = np.roll(CA.eb[u], 0) if e.sum() <= 0 else e
        return e / e.sum()

    def total(sel):
        tot = sum(S[k][u] for k, u in sel.items())
        us = list(sel.values())
        ks = list(sel.keys())
        if len(us) >= 2:
            envs = [env_of(k, u) for k, u in sel.items()]
            ov, dv, n_p = 0.0, 0.0, 0
            for a in range(len(us)):
                for b in range(a + 1, len(us)):
                    if us[a] == us[b]:
                        tot -= 1.0 * (1 - 0.5 * om)
                    ov += np.minimum(envs[a], envs[b]).sum()
                    dv += pdist(us[a], us[b])
                    n_p += 1
            tot -= w_mask * ov / n_p * len(us) * 0.5
            tot += w_div * dv / n_p * len(us) * 0.25
            esum = np.sum(envs, axis=0)
            esum = esum / esum.sum()
            ent = -np.sum(esum * np.log(esum + EPS)) / math.log(24)
            tot += 0.4 * ent * len(us) * 0.3
        reals = [voices[slots[k]["voice"]]["midi"] for k in ks]
        tot += 0.6 * len(set(int(r // 12) for r in reals)) / 5.0 * len(us) * 0.3
        tot += 1.0 * len(set(slots[k]["voice"] for k in ks)) / max(1, len(voices)) * len(us) * 0.3
        if need_attack and us:
            if max(CA.transient[u] for u in us) < 0.3:
                tot -= 0.5
        return tot

    order = sorted(range(len(slots)), key=lambda k: [1, 0, 2, 4, 3].index(slots[k]["role"]))
    sel = {}
    K = min(30, U)
    for k in order:
        cand = np.argsort(-S[k])[:K]
        best, bv = None, -np.inf
        for u in cand:
            sel[k] = int(u)
            v = total(sel)
            if v > bv:
                bv, best = v, int(u)
        sel[k] = best
    cur = total(sel)
    for _ in range(2):
        improved = False
        for k in order:
            for u in np.argsort(-S[k])[:min(12, U)]:
                if int(u) == sel[k]:
                    continue
                old = sel[k]
                sel[k] = int(u)
                v = total(sel)
                if v > cur + 1e-9:
                    cur, improved = v, True
                else:
                    sel[k] = old
        if not improved:
            break
    # voice-swap pass: let two slots exchange target pitches when that lowers
    # transformation cost (joint pitch/sample assignment)
    ks = list(sel)
    for a in range(len(ks)):
        for b in range(a + 1, len(ks)):
            ka, kb = ks[a], ks[b]
            va, vb = slots[ka]["voice"], slots[kb]["voice"]
            if va == vb:
                continue
            ua, ub = sel[ka], sel[kb]
            ca = R[ka][0][ua] + R[kb][0][ub]
            xa = CA.realization(voices[vb]["midi"], P, identity, idx=[ua])
            xb = CA.realization(voices[va]["midi"], P, identity, idx=[ub])
            if xa[0][0] + xb[0][0] < ca - 0.15:
                slots[ka]["voice"], slots[kb]["voice"] = vb, va
                env_cache.clear()
                for kk, xx, uu in ((ka, xa, ua), (kb, xb, ub)):
                    for t in range(4):
                        R[kk][t][uu] = xx[t][0]
    layers = []
    for k, u in sel.items():
        cost, meth, shift, kpk = (R[k][0][u], int(R[k][1][u]), float(R[k][2][u]), int(R[k][3][u]))
        layers.append({"slot": k, "unit": int(u), "role": slots[k]["role"],
                       "voice": slots[k]["voice"], "target": voices[slots[k]["voice"]]["midi"],
                       "method": meth, "shift": shift, "peak_k": kpk, "cost": float(cost)})
    ev["objective"] = float(cur)
    return layers


# ─────────────────────────────────────────────────────────────────────────────
# G — Rendering
# ─────────────────────────────────────────────────────────────────────────────

class AudioBank:
    """Decoded corpus files, mono at the output rate, small LRU."""

    def __init__(self, sr, cap=24):
        self.sr, self.cap, self.d, self.order = sr, cap, {}, []

    def get(self, path):
        if path in self.d:
            self.order.remove(path)
            self.order.append(path)
            return self.d[path]
        a, sr = sf.read(path, always_2d=True, dtype="float32")
        mono, _ = to_mono(a)
        mono = resample(np.nan_to_num(mono), sr, self.sr)
        self.d[path] = mono
        self.order.append(path)
        if len(self.order) > self.cap:
            old = self.order.pop(0)
            del self.d[old]
        return mono

    def unit(self, u, max_len_s=None):
        x = self.get(u["path"])
        a = int(u["start"] * self.sr)
        b = int(u["end"] * self.sr)
        if max_len_s is not None:
            b = min(b, a + int(max_len_s * self.sr))
        return x[a:b].astype(np.float32)


def resonator_bank(exc, sr, f0, P, n_part=12, ring_max=6.0, amp_scale=1.0):
    st = P["partial_stretch"]
    fs, amps = [], []
    for h in range(1, n_part + 1):
        f = f0 * h ** (1.0 + st)
        if f > min(0.45 * sr, 12000.0):
            break
        fs.append(f)
        amps.append(1.0 / h ** 0.8)
    if not fs:
        return exc.copy()
    bw0 = max(1.0, f0 * (2 ** (P["res_bandwidth"] / 1200.0) - 1))
    t60 = min(ring_max, 6.91 / (math.pi * bw0))
    x = np.r_[exc, np.zeros(int(t60 * sr), dtype=np.float32)].astype(np.float64)
    y = np.zeros_like(x)
    for f, a in zip(fs, amps):
        bw = max(1.0, f * (2 ** (P["res_bandwidth"] / 1200.0) - 1))
        r = math.exp(-math.pi * bw / sr)
        w = 2 * math.pi * f / sr
        b = np.array([(1 - r * r) / 2.0, 0.0, -(1 - r * r) / 2.0])
        aa = np.array([1.0, -2 * r * math.cos(w), r * r])
        yy = signal.lfilter(b, aa, x)
        y += a * yy / (np.sqrt(np.mean(yy ** 2)) + 1e-12)
    y *= amp_scale
    return y.astype(np.float32)


def grain_extend(x, sr, n_out, rng, grain_s=0.12):
    """Extend a realized sample to n_out samples without loops: keep the
    natural head, then crossfade into a randomly re-read grain cloud drawn
    from the stable body of the sound (Hann, COLA hop)."""
    if len(x) >= n_out or len(x) < 16:
        return x[:n_out] if len(x) >= n_out else np.pad(x, (0, n_out - len(x)))
    g = int(min(grain_s * sr, max(64, len(x) * 0.5)))
    g -= g % 2
    hop = g // 2
    lo, hi = int(0.2 * len(x)), max(int(0.2 * len(x)) + g + 1, int(0.85 * len(x)))
    hi = min(hi, len(x))
    if hi - lo <= g:
        lo, hi = 0, len(x)
    win = np.hanning(g + 1)[:g].astype(np.float32)
    c = max(g, int(0.6 * len(x)))
    c = min(c, len(x))
    y = np.zeros(n_out + g, dtype=np.float32)
    head = x[:c].copy()
    pos = c - g
    while pos < n_out:
        s = int(rng.integers(lo, max(lo + 1, hi - g)))
        gr = x[s:s + g]
        if len(gr) < g:
            gr = np.pad(gr, (0, g - len(gr)))
        y[pos:pos + g] += gr * win * (0.9 + 0.2 * rng.random())
        pos += hop
    # level-match the whole grain cloud to the material it continues BEFORE
    # splicing, so the crossfade is the only transition (no gain step)
    ref = np.sqrt(np.mean(x[max(0, c - g):c] ** 2)) + 1e-9
    cloud = np.sqrt(np.mean(y[c:n_out] ** 2)) + 1e-9 if n_out > c else ref
    y *= ref / cloud
    fade = (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, g))).astype(np.float32)
    y[:c - g] = head[:c - g]
    y[c - g:c] = head[c - g:c] * fade + y[c - g:c] * (1 - fade)
    return y[:n_out]


def smoothstep(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def layer_envelope(n, sr, spec, rng, activity):
    """Amplitude envelope (length n) from a morphology spec."""
    t = np.arange(n) / sr
    D = n / sr
    kind = spec["kind"]
    a = max(spec.get("attack", 0.003), 0.002)
    env = np.ones(n, dtype=np.float64)
    if kind in ("explosive", "decay"):
        drop_t = spec.get("drop_t", 0.25)
        floor = spec.get("floor", 0.45)
        tau = max(0.05, spec.get("tau", D / 3.0))
        env = floor + (1 - floor) * np.exp(-t / drop_t)
        env *= np.exp(-t / tau * spec.get("curve", 1.0))
    elif kind == "block":
        env = 0.9 + 0.1 * np.sin(2 * np.pi * t / max(D, 0.1) * rng.uniform(0.3, 0.9) + rng.uniform(0, 6))
    elif kind == "emergence":
        peak = spec.get("peak", 0.7)
        env = smoothstep(t / max(peak * D, 0.05)) ** 1.5
    elif kind == "blooming":
        env = 0.6 + 0.4 * smoothstep(t / max(0.5 * D, 0.05))
    elif kind in ("fragmented", "acceleration"):
        env = np.zeros(n)
        for (s0, ln, amp) in spec["frags"]:
            i0, i1 = int(s0 * sr), int((s0 + ln) * sr)
            i1 = min(i1, n)
            m = i1 - i0
            if m > 8:
                # re-articulation: 3 ms raised-cosine attack, decaying body,
                # cosine release over the last 40 % (no step at either edge)
                na_ = max(2, min(int(0.003 * sr), m // 4))
                nr_ = max(2, int(0.4 * m))
                w = np.exp(-np.arange(m) / max(1.0, 0.6 * m))
                w[:na_] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, na_))
                w[-nr_:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nr_))
                env[i0:i1] = np.maximum(env[i0:i1], amp * w)
        if spec.get("tail_from") is not None:
            s0 = spec["tail_from"]
            i0 = int(s0 * sr)
            if i0 < n:
                tt = t[i0:] - s0
                tail = spec.get("tail_amp", 0.6) * smoothstep(tt / 0.05) * np.exp(-tt / max(0.1, (D - s0) / 2.5))
                env[i0:] = np.maximum(env[i0:], tail)
    elif kind == "disintegration":
        ctrl_n = max(4, int(D * 40))
        gate = np.ones(ctrl_n)
        for j in range(ctrl_n):
            pr = j / ctrl_n
            if rng.random() < 0.85 * pr ** 1.3:
                gate[j] = rng.uniform(0.0, 0.25)
        gate = np.convolve(gate, np.hanning(5) / np.hanning(5).sum(), mode="same")
        env = np.interp(t, np.linspace(0, D, ctrl_n), gate) * (1 - 0.5 * t / max(D, 1e-3))
    # internal activity: slow amplitude life, never identical between layers
    if activity > 0.01 and kind not in ("fragmented", "acceleration"):
        rate = rng.uniform(0.3, 1.0 + 5.0 * activity)
        lfo = np.sin(2 * np.pi * rate * t + rng.uniform(0, 2 * np.pi))
        walk = np.interp(t, np.linspace(0, D, max(3, int(D * 3))), rng.normal(0, 1, max(3, int(D * 3))))
        env *= 1.0 + 0.22 * activity * lfo + 0.12 * activity * walk
        env = np.maximum(env, 0)
    # onset ramp (anti-click; longer only when the morphology asks for it)
    na = max(2, int(a * sr))
    if na < n:
        env[:na] *= smoothstep(np.linspace(0, 1, na))
    # organic release: never an abrupt end
    rel = spec.get("release", 0.3)
    nr = int(clip(rel * D, 0.08, max(0.08, 0.9 * D)) * sr)
    nr = min(nr, n)
    if nr > 1:
        env[-nr:] *= (np.cos(np.linspace(0, np.pi / 2, nr)) ** spec.get("rel_curve", 2.0))
    return env.astype(np.float32)


ROLE_W = np.array([1.0, 0.9, 0.75, 0.6, 0.7])


def layer_specs(ev, layers, units, CA, voices, ph_notes, rng, P):
    """Onset offset, duration, envelope spec, bloom flag for every layer:
    individual times, envelopes and releases (no identical envelopes)."""
    L = ev["L"]
    morph = ev["morph"]
    act = P["activity"]
    ind = ev["dims"]["independence"]
    order_reg = sorted(range(len(layers)), key=lambda k: layers[k]["target"])
    rank_reg = {k: r / max(1, len(layers) - 1) for r, k in enumerate(order_reg)}
    up = rng.random() < 0.6
    specs = []
    for k, ly in enumerate(layers):
        role = ROLES[ly["role"]]
        rr = rank_reg[k] if up else 1 - rank_reg[k]
        sp = {"kind": morph, "release": rng.uniform(0.25, 0.45), "rel_curve": rng.uniform(1.4, 2.6)}
        on = 0.0
        if morph == "explosive":
            on = rng.uniform(0, 0.012) if role in ("attack", "body") else rng.uniform(0, 0.06 * (1 + act))
            f = {"attack": (0.5, 0.9), "body": (0.9, 1.3), "sustain": (0.8, 1.2),
                 "texture": (0.5, 0.9), "decay": (1.2, 1.8)}[role]
            D = L * rng.uniform(*f)
            sp.update(drop_t=rng.uniform(0.08, 0.35), floor=rng.uniform(0.3, 0.6),
                      tau=D * rng.uniform(0.25, 0.6), curve=1.0)
        elif morph == "decay":
            on = rng.uniform(0, 0.02)
            f = {"attack": (0.4, 0.7), "decay": (2.0, 2.6)}.get(role, (1.0, 1.4))
            D = min(L * rng.uniform(*f), L + rng.uniform(3.0, 6.0))
            sp.update(drop_t=rng.uniform(0.1, 0.4), floor=rng.uniform(0.35, 0.7),
                      tau=D * rng.uniform(0.35, 0.7), release=rng.uniform(0.3, 0.5))
        elif morph == "block":
            on = rng.uniform(0, 0.04)
            D = L * rng.uniform(0.9, 1.25)
            sp["attack"] = 0.003 if role == "attack" else rng.uniform(0.02, 0.08)
        elif morph == "emergence":
            on = rr * 0.5 * L * rng.uniform(0.8, 1.1)
            D = L * rng.uniform(0.9, 1.3) - 0.3 * on
            sp.update(attack=rng.uniform(0.4, 1.5), peak=rng.uniform(0.55, 0.8))
        elif morph == "blooming":
            on = 0.0 if role in ("attack", "body") else rr * 0.45 * L
            D = L * rng.uniform(0.9, 1.3) - 0.5 * on
            sp["attack"] = 0.003 if role == "attack" else rng.uniform(0.05, 0.3)
            sp["bloom"] = role in ("body", "sustain", "texture")
        elif morph == "fragmented":
            on = rng.uniform(0, 0.1)
            D = L * rng.uniform(0.7, 1.2)
            nf = int(2 + round(3 * act + rng.random()))
            fr = []
            for j in range(nf):
                s0 = rng.uniform(0, 0.35 * D)
                fr.append((s0, rng.uniform(0.04, 0.12) * (1 + act), rng.uniform(0.6, 1.0)))
            sp["frags"] = fr
            if role in ("sustain", "decay", "body"):
                sp["tail_from"], sp["tail_amp"] = 0.35 * D, rng.uniform(0.4, 0.7)
        elif morph == "acceleration":
            on = rng.uniform(0, 0.05)
            D = L * rng.uniform(0.9, 1.2)
            ioi = rng.uniform(0.18, 0.3) * D
            s0, fr = 0.0, []
            ratio = rng.uniform(0.62, 0.8)
            while s0 < 0.7 * D and ioi > 0.03:
                fr.append((s0, min(0.15, ioi * 0.7) * (0.8 + 0.4 * act), rng.uniform(0.5, 0.9)))
                s0 += ioi
                ioi *= ratio
            sp["frags"] = fr
            sp["tail_from"], sp["tail_amp"] = s0, 1.0
        elif morph == "disintegration":
            on = rng.uniform(0, 0.03)
            f = {"texture": (0.3, 0.6), "attack": (0.3, 0.5)}.get(role, (0.6, 1.1))
            D = L * rng.uniform(*f)
            sp["attack"] = 0.003 if role == "attack" else rng.uniform(0.01, 0.06)
        else:
            D = L
        # concertante timing overrides
        if ev["rel"] == "resonance" and ph_notes:
            target_pc = ly["target"] % 12
            best = min(ph_notes, key=lambda nt: abs(((nt["midi"] - target_pc + 6) % 12) - 6)
                       if np.isfinite(nt["midi"]) else 99)
            if ev.get("alt"):
                # alternation: the event follows the phrase, so the melody's
                # note rhythm is echoed (compressed) instead of overlapped
                on = 0.6 * max(0.0, best["on"] - ph_notes[0]["on"]) + rng.uniform(0, 0.05)
            else:
                on = max(0.0, best["on"] - ev["t0"]) + rng.uniform(0, 0.05)
            sp["attack"] = max(sp.get("attack", 0.003), rng.uniform(0.15, 0.5))
            D = max(D, L - on + rng.uniform(0.5, 1.5))
        if ev["rel"] == "counterpoint":
            sub = ev["sub"]
            on += sub[k % len(sub)]
            D = D * rng.uniform(0.6, 1.0)
        on += ind * rng.uniform(0, 0.15) * L * (0 if role == "attack" else 1)
        sp["on"], sp["D"] = float(on), float(max(0.15, D))
        sp["bloom"] = bool(sp.get("bloom", False))
        specs.append(sp)
    return specs


def render_layer(ly, sp, u, bank, P, rng, sr):
    D = sp["D"]
    ratio = 2.0 ** (ly["shift"] / 12.0) if ly["method"] in (0, 1) else 1.0
    need_src = D * ratio + 0.5
    src = bank.unit(u, max_len_s=need_src)
    if len(src) < 16:
        return None
    meth = ly["method"]
    if meth in (0, 1):
        y = varispeed(src, ratio)
        if meth == 1 and P["res_strength"] > 0.05:
            ref = np.sqrt(np.mean(y ** 2)) + 1e-9
            r = resonator_bank(y, sr, float(midi_to_hz(ly["target"])), P, n_part=4, ring_max=2.0)
            r = r * ref / (np.sqrt(np.mean(r ** 2)) + 1e-9)
            y = np.r_[y, np.zeros(len(r) - len(y), dtype=np.float32)] + 0.35 * P["res_strength"] * r
    else:
        exc = src
        n_need = int(D * sr)
        if len(exc) < 0.6 * n_need and ROLES[ly["role"]] in ("sustain", "body", "texture"):
            exc = grain_extend(exc, sr, n_need, rng)
        ref = np.sqrt(np.mean(exc ** 2)) + 1e-9
        r = resonator_bank(exc, sr, float(midi_to_hz(ly["target"])), P)
        r = r * ref / (np.sqrt(np.mean(r ** 2)) + 1e-9)
        dry = np.r_[exc, np.zeros(len(r) - len(exc), dtype=np.float32)]
        y = P["res_strength"] * r + P["noise_keep"] * dry
        if P["res_strength"] + P["noise_keep"] < 1e-3:
            y = r
    n = int(D * sr)
    natural_len = len(y)
    if len(y) < n:
        role = ROLES[ly["role"]]
        if role in ("sustain", "body", "texture") and sp["kind"] not in ("fragmented", "acceleration"):
            n = min(n, 3 * len(y))
            y = grain_extend(y, sr, n, rng)
        elif role == "decay" and sp["kind"] not in ("fragmented", "acceleration"):
            # a decay is the sample's own decay: only a modest prolongation
            n = min(n, int(1.6 * len(y)))
            y = grain_extend(y, sr, n, rng)
        else:
            n = len(y)   # let short attacks ring at their natural length
    else:
        y = y[:n]
    if n < 16:
        return None
    # normalise the realized material (not the chord): perceptual reference
    act = np.abs(y) > 0.05 * (np.max(np.abs(y)) + 1e-12)
    rr = np.sqrt(np.mean(y[act] ** 2)) if act.sum() > 16 else np.sqrt(np.mean(y ** 2))
    y = y / (rr + 1e-9)
    if sp["bloom"]:
        sos = signal.butter(2, min(0.45 * sr, rng.uniform(350, 800)), "low", fs=sr, output="sos")
        lp = signal.sosfilt(sos, y).astype(np.float32)
        tb = rng.uniform(0.5, 0.8)
        mix = smoothstep(np.arange(n) / max(1, tb * n)).astype(np.float32)
        y = lp * (1 - mix) + y * mix
    env = layer_envelope(n, sr, sp, rng, P["activity"])
    y = (y * env).astype(np.float32)
    return y, natural_len, env


def pan_stereo(y, p0, p1):
    p = np.linspace(p0, p1, len(y)) if abs(p1 - p0) > 1e-4 else np.full(len(y), p0)
    ang = (np.clip(p, -1, 1) + 1.0) * np.pi / 4.0
    return np.stack([y * np.cos(ang), y * np.sin(ang)], axis=1).astype(np.float32)


def layer_pans(ev, layers, specs, chord, P, solo_pan, rng):
    dims = ev["dims"]
    W = P["width"]
    sep = P["separation"]
    centre_o = 0.5 * sep * W * 0.6 * (-np.sign(solo_pan) if solo_pan else 1.0)
    lo, hi = chord["lo"], chord["hi"]
    out = []
    for ly, sp in zip(layers, specs):
        reg = clip((ly["target"] - lo) / max(hi - lo, 1.0), 0, 1)
        p = centre_o + W * (0.65 * (reg - 0.5) * 2 * P["register_pan"] +
                            0.45 * rng.uniform(-1, 1) * (1 - 0.5 * P["register_pan"]))
        if sep > 0 and abs(p - solo_pan) < 0.6 * sep:
            p = solo_pan + np.sign(p - solo_pan or 1.0) * 0.6 * sep
        p = clip(p, -1, 1)
        mv = dims["motion"] * W * rng.uniform(-0.8, 0.8) * clip(sp["D"] / 4.0, 0.3, 1.2)
        p1 = clip(p + mv, -1, 1)
        if ev["rel"] == "fusion":
            p = p + 0.4 * (solo_pan - p)
            p1 = p1 + 0.75 * (solo_pan - p1)
        out.append((float(p), float(p1)))
    return out


# ─────────────────────────────────────────────────────────────────────────────
# H — Mix, protection, tables
# ─────────────────────────────────────────────────────────────────────────────

def peak_protect(level, sr, ceiling=0.95):
    """Attenuate-only gain staging (v1.1): one global gain plus a look-ahead
    limiter computed on the per-sample MAXIMUM of mix, solo stem and
    orchestra stem, so none of the three can clip and the stems still sum
    to the mix exactly (same gain curve on all three)."""
    a = level
    p_hi = float(np.percentile(a[a > 0], 99.97)) if np.any(a > 0) else 0.0
    peak = float(a.max()) if len(a) else 0.0
    G = min(1.0, ceiling / p_hi) if p_hi > 0 else 1.0
    if peak > 0:
        G = min(G, ceiling * 10 ** (3.0 / 20.0) / peak)   # limiter depth <= 3 dB
    a = a * G
    g = np.minimum(1.0, ceiling / np.maximum(a, 1e-12))
    if g.min() < 1.0:
        la = int(0.005 * sr)
        gm = minimum_filter1d(g, size=2 * la + 1 + int(0.02 * sr), mode="nearest")
        gs = np.minimum(uniform_filter1d(gm, size=la + 1, mode="nearest"), 1.0)
        gs = np.minimum(gs, g + 1e-9)
        return gs, G, float(-20 * np.log10(max(gs.min(), 1e-9))), int(np.sum(gs < 0.999))
    return np.ones(len(level)), G, 0.0, 0


def write_tsv(path, header, rows):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\t".join(header) + "\n")
        for r in rows:
            out = []
            for v in r:
                if isinstance(v, (float, np.floating)):
                    out.append("%.6g" % float(v) if np.isfinite(v) else "0")
                elif isinstance(v, (int, np.integer)):
                    out.append(str(int(v)))
                else:
                    out.append(str(v).replace("\t", " ").replace("\n", " ") or "-")
            f.write("\t".join(out) + "\n")


def measured_midi(y, sr):
    seg = y[:int(min(len(y), 1.2 * sr))]
    if len(seg) < int(0.08 * sr):
        return 0.0
    _, f0, cf, rr = yin_track(seg, sr, fmin=30.0, fmax=3000.0, hop_s=0.01)
    ok = (cf > 0.8) & (rr > rr.max() * 0.1)
    if ok.sum() < 4:
        return 0.0
    return float(np.median(hz_to_midi(f0[ok])))


def measure_peak(y, sr, target):
    """Measured spectral peak within +-1 semitone of a planned target.
    Returns (midi or 0, prominence dB). A target resonance is reported as
    measured only if the rendered audio really has a peak there (>= 10 dB
    above the median level of the surrounding octave)."""
    seg = y[:int(min(len(y), 2.0 * sr))].astype(np.float64)
    if len(seg) < 256:
        return 0.0, 0.0
    n = next_pow2(max(len(seg), 8192))
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n)) ** 2
    db = 10 * np.log10(spec + 1e-20)
    fr = np.fft.rfftfreq(n, 1.0 / sr)
    ft = float(midi_to_hz(target))
    if ft * 2 ** (1 / 12) >= 0.48 * sr or ft < 15:
        return 0.0, 0.0
    band = np.where((fr >= ft * 2 ** (-1 / 12)) & (fr <= ft * 2 ** (1 / 12)))[0]
    ctx = np.where((fr >= ft / 2 ** 0.5) & (fr <= ft * 2 ** 0.5))[0]
    if len(band) < 1 or len(ctx) < 5:
        return 0.0, 0.0
    k = band[int(np.argmax(db[band]))]
    prom = float(db[k] - np.median(db[ctx]))
    if prom < 10.0 or k <= 0 or k >= len(db) - 1:
        return 0.0, prom
    a, b, c = db[k - 1], db[k], db[k + 1]
    den = a - 2 * b + c
    off = 0.5 * (a - c) / den if abs(den) > 1e-12 else 0.0
    return float(hz_to_midi(fr[k] + clip(off, -1, 1) * (fr[1] - fr[0]))), prom


def spectral_flatness(y, sr):
    seg = y[:int(min(len(y), 2.0 * sr))]
    if len(seg) < 1024:
        return 0.0
    Pw, fr, _ = stft_power(seg, sr)
    band = (fr >= 100) & (fr <= min(10000, 0.45 * sr))
    m = Pw[:, band].mean(0) + 1e-20
    return float(np.exp(np.mean(np.log(m))) / np.mean(m))


def energy_profile(buf, sr, hop_s=0.02):
    """Frame RMS (dB) of a mono or stereo buffer."""
    x = buf if buf.ndim == 1 else np.sqrt(0.5 * (buf[:, 0] ** 2 + buf[:, 1] ** 2))
    h = max(1, int(hop_s * sr))
    nfr = max(1, int(math.ceil(len(x) / h)))
    xp = np.pad(x.astype(np.float64), (0, nfr * h - len(x)))
    return 10 * np.log10(np.mean(xp.reshape(nfr, h) ** 2, axis=1) + 1e-20), h / float(sr)


def event_bounds(env_db, hop):
    """Measured landmarks of an orchestral event from its own rendered
    envelope: peak time, end of the principal attack + sustained body (last
    frame within 15 dB of the peak), end of audible decay (last frame within
    50 dB of the peak)."""
    if len(env_db) == 0:
        return 0.0, 0.0, 0.0
    pdb = float(env_db.max())
    pk = int(np.argmax(env_db))
    body = np.where(env_db >= pdb - 15.0)[0]
    aud = np.where(env_db >= pdb - 50.0)[0]
    return pk * hop, (body[-1] + 1) * hop, (aud[-1] + 1) * hop


def cut_point(solo, a, b):
    """Lowest-energy frame between two source times (insertion point)."""
    tt, db = solo["times"], solo["rms_db"]
    if b - a < 0.03:
        return max(0.0, b - 0.01)
    k = np.where((tt >= a) & (tt <= b))[0]
    if len(k) == 0:
        return 0.5 * (a + b)
    return float(tt[k[int(np.argmin(db[k]))]])


class TimeMapFades(TimeMap):
    def __init__(self, inserts, fade=0.006):
        super().__init__(inserts)
        self.fade = fade


def read_tg_spans(path):
    spans = []
    if not path or not os.path.isfile(path):
        return spans
    with open(path, "r", encoding="utf-8-sig") as f:
        for line in f:
            parts = line.rstrip("\r\n").split("\t")
            if len(parts) >= 2:
                try:
                    spans.append((float(parts[0]), float(parts[1])))
                except ValueError:
                    continue
    return spans


def band_spectrum(x, sr, n_bands=150, f_lo=30.0):
    """Long-term power spectrum averaged over log-spaced bands (dB)."""
    f_hi = min(16000.0, 0.45 * sr)
    edges = np.geomspace(f_lo, f_hi, n_bands + 1)
    if len(x) < 1024:
        return np.sqrt(edges[:-1] * edges[1:]), np.full(n_bands, -120.0)
    Pw, fr, _ = stft_power(x[:int(min(len(x), 8 * sr))], sr, hop_s=0.02, win_s=0.093)
    m = Pw.mean(0)
    cs = np.r_[0.0, np.cumsum(m)]
    idx = np.searchsorted(fr, edges)
    out = np.empty(n_bands)
    for k in range(n_bands):
        a, b = idx[k], max(idx[k] + 1, idx[k + 1])
        out[k] = 10 * np.log10((cs[min(b, len(m))] - cs[min(a, len(m) - 1)]) / max(b - a, 1) + 1e-20)
    return np.sqrt(edges[:-1] * edges[1:]), out


def main():
    t_all = time.time()
    print("Python runtime: %s" % sys.version.replace("\n", " "), flush=True)
    print("Engine file: %s  (v%s)" % (os.path.abspath(__file__), ENGINE_VERSION), flush=True)
    P = parse_args()
    for k in ("solo", "corpus", "out_dir"):
        if not P[k]:
            print("ERROR: missing required parameter '%s'" % k, file=sys.stderr)
            sys.exit(1)
    if not os.path.isfile(P["solo"]):
        print("ERROR: solo audio not found: %s" % P["solo"], file=sys.stderr)
        sys.exit(1)
    if not os.path.isdir(P["corpus"]):
        print("ERROR: corpus folder not found: %s" % P["corpus"], file=sys.stderr)
        sys.exit(1)
    os.makedirs(P["out_dir"], exist_ok=True)
    rng = np.random.default_rng(int(P["seed"]) & 0xFFFFFFFF)
    T = {}
    alt = P["timeline"] in ("strict", "resonant")

    print("[Py 1/7] Corpus analysis (cache: %s)..." % P["cache_mode"], flush=True)
    t0 = time.time()
    units, cinfo = analyze_corpus(P["corpus"], P)
    T["corpus_s"] = time.time() - t0
    space = TimbreSpace(units)
    CA = CorpusArrays(units, space)
    cls_count = np.bincount([u["cls"] for u in units], minlength=6)
    print("    Units: %d | %s" % (len(units), "  ".join(
        "%s %d" % (c, n) for c, n in zip(CLASSES, cls_count))))

    print("[Py 2/7] Solo analysis + phrase segmentation...", flush=True)
    t0 = time.time()
    solo = analyze_solo(P["solo"], P)
    phrases = segment_phrases(solo, P, read_tg_spans(P["textgrid_tsv"]))
    for ph in phrases:
        phrase_features(solo, ph, space, P)
    n_silent = sum(1 for ph in phrases if ph["silent"])
    T["solo_s"] = time.time() - t0
    sr = solo["sr"]

    print("[Py 3/7] Concertante plan (timeline: %s)..." % P["timeline"], flush=True)
    relations = plan_relations(phrases, P, rng)
    events, inserts = plan_events(solo, phrases, relations, P, rng)
    if alt:
        # alternation: every event follows its phrase; the gap that lets it
        # sound is computed later from its rendered envelope
        for ev in events:
            if ev["rel"] != "tacet":
                ph = phrases[ev["phrase"]]
                ev["t0"] = ph["s_off"] + 0.12
                ev["alt"] = True
                ev.pop("ins", None)
        inserts = []

    print("[Py 4/7] Harmonic construction...", flush=True)
    pool = {}
    chords = {}
    micro = P["harmony"] == "microtonal"
    n_no_material = 0
    for ev in events:
        ph = phrases[ev["phrase"]]
        if ev["rel"] != "tacet":
            src = phrases[ev["harm_src"]]
            nxt = phrases[ev["harm_src"] + 1] if ev["harm_src"] + 1 < len(phrases) else None
            ch = build_chord(src, nxt, pool, P, ev["dims"], rng, P["harmony"])
            if not ch["voices"]:
                # silence stays silence
                ev["rel"], ev["reason"] = "tacet", "silent phrase, no memory/anticipation"
                n_no_material += 1
                continue
            chords[id(ev)] = ch
            ev["hmode"] = ch["mode"]
            update_memory(pool, ch, src, P, micro)
        elif ph["pitches"]:
            update_memory(pool, {"salient": _salient(ph["pitches"], micro)}, ph, P, micro)
    active = [ev for ev in events if ev["rel"] != "tacet"]
    if not active:
        cand = [ph for ph in phrases if ph["pitches"]]
        if not cand:
            print("ERROR: the solo provides no usable musical material (no pitched or "
                  "spectrally defined sound in any phrase).", file=sys.stderr)
            sys.exit(3)
        warn("every phrase was tacet; forcing a response to the last sounding phrase")
        ph = cand[-1]
        ev = {"phrase": ph["i"], "rel": "response", "morph": "decay", "t0": ph["s_off"] + 0.12,
              "L": 3.0 * P["event_scale"], "sub": [0.0], "harm_src": ph["i"],
              "dims": dims_at(P, 1.0), "p": 1.0, "alt": alt}
        ch = build_chord(ph, None, pool, P, ev["dims"], rng, P["harmony"])
        chords[id(ev)] = ch
        ev["hmode"] = ch["mode"]
        events = [e for e in events if e["phrase"] != ph["i"]] + [ev]
        events.sort(key=lambda e: e["phrase"])
        active = [ev]
    if inserts:
        # free insertion: an event that fell silent gives its time back
        inserts = sorted(i for ev in active for i in ev.get("ins_list", []))
    event_dynamics(active, phrases, P)
    rel_counts = {}
    for ev in events:
        rel_counts[ev["rel"]] = rel_counts.get(ev["rel"], 0) + 1
    print("    Events: %d active | %s" % (len(active), ", ".join(
        "%s %d" % kv for kv in sorted(rel_counts.items()))))

    print("[Py 5/7] Orchestration (joint selection)...", flush=True)
    t0 = time.time()
    mem_counts, used = {}, []
    sounding = [ph for ph in phrases if not ph["silent"]] or phrases
    pm = np.mean([ph["emb"] for ph in sounding], axis=0)
    far_anchor = CA.E[int(np.argmax(space.dist(pm)))]
    for ev in active:
        ph = phrases[ev["phrase"]]
        uc = np.mean(CA.E[used], axis=0) if used else None
        ev["layers"] = select_layers(ev, chords[id(ev)], phrases[ev["harm_src"]] if ev["rel"] == "anticipation" else ph,
                                     CA, P, mem_counts, uc, rng, far_anchor)
        for k in list(mem_counts):
            mem_counts[k] *= 0.85
        for ly in ev["layers"]:
            mem_counts[ly["unit"]] = mem_counts.get(ly["unit"], 0.0) + 1.0
            used.append(ly["unit"])
    T["orchestrate_s"] = time.time() - t0

    print("[Py 6/7] Rendering %d layers..." % sum(len(ev["layers"]) for ev in active), flush=True)
    t0 = time.time()
    bank = AudioBank(sr)
    solo_pan = -0.5 * P["separation"] * P["width"]
    renders = []
    for ev in active:
        ph = phrases[ev["phrase"]]
        chord = chords[id(ev)]
        ph_notes = [solo["notes"][j] for j in ph["notes"]]
        specs = layer_specs(ev, ev["layers"], units, CA, chord["voices"], ph_notes, rng, P)
        pans = layer_pans(ev, ev["layers"], specs, chord, P, solo_pan, rng)
        gw = np.array([ROLE_W[ly["role"]] * rng.uniform(0.8, 1.1) for ly in ev["layers"]])
        gw = gw / np.sqrt(np.sum(gw ** 2))
        amp = solo["active_rms"] * 10 ** ((P["orch_db"] + ev["dyn_db"]) / 20.0)
        placed = []
        for ly, sp, pn, g in zip(ev["layers"], specs, pans, gw):
            u = units[ly["unit"]]
            try:
                res = render_layer(ly, sp, u, bank, P, rng, sr)
            except Exception as e:
                warn("layer skipped (%s, %s): %s" % (u["file"], CLASSES[u["cls"]], e))
                res = None
            if res is None:
                ly["ok"] = 0
                continue
            y, nat, env = res
            yg = (y * (amp * g)).astype(np.float32)
            ly.update({"ok": 1, "rel_on": float(sp["on"]), "dur": len(y) / sr,
                       "gain": float(amp * g), "pan0": pn[0], "pan1": pn[1],
                       "natural": nat / sr})
            # realized (DSP) pitch vs measured (audio) pitch
            if ly["method"] in (0, 1):
                fr = Fraction(1.0 / (2.0 ** (ly["shift"] / 12.0))).limit_denominator(400)
                ly["realized"] = float(ly["target"] - ly["shift"] + 12 * math.log2(fr.denominator / fr.numerator)) \
                    if fr.numerator > 0 else ly["target"]
            else:
                ly["realized"] = ly["target"]
            mm, how, prom = 0.0, "none", 0.0
            if ly["method"] == 0 and CA.probs[ly["unit"], 0] > 0.3:
                mm = measured_midi(y, sr)
                how = "yin" if mm > 0 else "none"
            if mm == 0.0:
                pkm, prom = measure_peak(y, sr, ly["realized"])
                if pkm > 0:
                    mm, how = pkm, "peak"
            ly["measured"], ly["meas_how"], ly["meas_prom"] = mm, how, prom
            ly["flat"] = spectral_flatness(y, sr)
            placed.append((ly, yg))
            renders.append((ly, yg))
        n_buf = max([int(ly["rel_on"] * sr) + len(yg) for ly, yg in placed] + [int(0.1 * sr)])
        buf = np.zeros((n_buf, 2), dtype=np.float32)
        for ly, yg in placed:
            i0 = int(ly["rel_on"] * sr)
            buf[i0:i0 + len(yg)] += pan_stereo(yg, ly["pan0"], ly["pan1"])
        ev["buf"] = buf
        env_db, hop = energy_profile(buf, sr)
        ev["peak_rel"], ev["body_rel"], ev["aud_rel"] = event_bounds(env_db, hop)
    T["render_s"] = time.time() - t0

    # ── scheduling on the output timeline ───────────────────────────────
    if alt:
        strict = P["timeline"] == "strict"
        by_phrase = {ev["phrase"]: ev for ev in active}
        ins, S = [], 0.0
        for k, ph in enumerate(phrases):
            ev = by_phrase.get(k)
            if ev is None:
                continue
            ev["out_t0"] = ev["t0"] + S
            if k + 1 < len(phrases):
                nph = phrases[k + 1]
                lim = ev["aud_rel"] if strict else max(ev["body_rel"], ev["peak_rel"] + 0.05)
                need = ev["out_t0"] + lim + (0.25 if strict else 0.10)
                cur = nph["s_on"] + S
                if need > cur:
                    c = cut_point(solo, ph["s_off"], max(ph["s_off"], nph["s_on"]))
                    c = min(c, ev["t0"])
                    ins.append((c, need - cur))
                    S += need - cur
        tm = TimeMapFades(ins, fade=0.02)
    else:
        tm = TimeMapFades(inserts, fade=0.006)
        for ev in active:
            if "ins" in ev:
                ev["out_t0"] = tm.out(ev["ins"]) + (ev["t0"] - ev["ins"])
            else:
                ev["out_t0"] = tm.out(ev["t0"])
    for ev in active:
        for ly in ev["layers"]:
            if ly.get("ok"):
                ly["on_out"] = ev["out_t0"] + ly["rel_on"]
    if tm.ins:
        print("    Timeline: %d insertion(s), +%.2fs" % (len(tm.ins), sum(g for _, g in tm.ins)))

    print("[Py 7/7] Mixing + tables...", flush=True)
    solo_segs = tm.segments(solo["dur"])
    solo_out_end = solo_segs[-1][2] + (solo_segs[-1][1] - solo_segs[-1][0]) if solo_segs else solo["dur"]
    end = solo_out_end
    for ev in active:
        end = max(end, ev["out_t0"] + len(ev["buf"]) / sr)
    n_out = int((end + 0.6) * sr)
    orch = np.zeros((n_out, 2), dtype=np.float32)
    for ev in active:
        i0 = int(round(ev["out_t0"] * sr))
        i1 = min(n_out, i0 + len(ev["buf"]))
        orch[i0:i1] += ev["buf"][:i1 - i0]
    solo_bus = np.zeros((n_out, 2), dtype=np.float32)
    g_solo = 10 ** (P["solo_db"] / 20.0)
    x2 = solo["x2d"]
    s2 = x2.astype(np.float32) if x2.shape[1] == 2 else pan_stereo(solo["x"], solo_pan, solo_pan)
    for a, b, o in solo_segs:
        ia, ib, io = int(a * sr), int(b * sr), int(o * sr)
        piece = s2[ia:ib]
        m = len(piece)
        if m <= 0:
            continue
        if len(solo_segs) > 1:
            f = min(m // 2, int(tm.fade * sr))
            if f > 1:
                w = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, f))).astype(np.float32)[:, None] \
                    if tm.fade > 0.01 else np.linspace(0, 1, f, dtype=np.float32)[:, None]
                piece = piece.copy()
                if a > 0:
                    piece[:f] *= w
                if b < solo["dur"]:
                    piece[-f:] *= w[::-1]
        solo_bus[io:io + m] += piece[:max(0, min(m, n_out - io))] * g_solo
    mix = orch + solo_bus
    if not np.all(np.isfinite(mix)):
        warn("non-finite samples repaired in the mix")
        mix, orch, solo_bus = np.nan_to_num(mix), np.nan_to_num(orch), np.nan_to_num(solo_bus)
    level = np.maximum(np.max(np.abs(mix), axis=1),
                       np.maximum(np.max(np.abs(solo_bus), axis=1), np.max(np.abs(orch), axis=1)))
    gcurve, G, red_max, n_lim = peak_protect(level, sr)
    gc = (gcurve * G)[:, None].astype(np.float32)
    mix_o, solo_o, orch_o = mix * gc, solo_bus * gc, orch * gc
    out_mix = os.path.join(P["out_dir"], "concertato_mix.wav")
    sf.write(out_mix, mix_o, sr, subtype="PCM_24")
    if P["stems"]:
        sf.write(os.path.join(P["out_dir"], "concertato_solo.wav"), solo_o, sr, subtype="PCM_24")
        sf.write(os.path.join(P["out_dir"], "concertato_orchestra.wav"), orch_o, sr, subtype="PCM_24")

    # ── tables: planned / rendered / measured ────────────────────────────
    D = P["out_dir"]
    rows, prev_o = [], None
    for k in range(0, len(solo["times"]), 2):
        t = float(solo["times"][k])
        o = tm.out(t, include_at=True)
        v = int(np.isfinite(solo["midi"][k]))
        if prev_o is not None and o - prev_o > 0.06:
            v = 0
        prev_o = o
        rows.append([o, float(solo["midi"][k]) if v else 0.0, v, float(solo["rms_db"][k])])
    write_tsv(os.path.join(D, "viz_solo.tsv"), ["t", "midi", "voiced", "rms_db"], rows)

    # measured energy of the rendered solo and orchestra (same window, dBFS)
    e_solo, hop = energy_profile(solo_o, sr, 0.05)
    e_orch, _ = energy_profile(orch_o, sr, 0.05)
    write_tsv(os.path.join(D, "viz_energy.tsv"), ["t", "solo_db", "orch_db"],
              [[(k + 0.5) * hop, max(-90.0, float(e_solo[k])), max(-90.0, float(e_orch[k]))]
               for k in range(len(e_solo))])

    # Praat cannot read a header-only Table: a zero-length row marks "none"
    write_tsv(os.path.join(D, "viz_gaps.tsv"), ["a", "b"],
              [[tm.out(t), tm.out(t) + g] for t, g in tm.ins] or [[0.0, 0.0]])
    rows = []
    for ph in phrases:
        evs = [ev for ev in events if ev["phrase"] == ph["i"]]
        rel = evs[0]["rel"] if evs else "tacet"
        rows.append([ph["i"] + 1, ph["start"], ph["end"], tm.out(ph["s_on"], True),
                     tm.out(ph["s_off"], True), len(ph["notes"]), ph["n_pitched"],
                     ph["register"] if ph["register"] is not None else 0.0, rel,
                     ph["xy"][0], ph["xy"][1], ph["energy_db"], int(ph["silent"]),
                     tm.out(ph["start"], True), tm.out(ph["end"], True)])
    write_tsv(os.path.join(D, "viz_phrases.tsv"),
              ["phrase", "src_start", "src_end", "out_on", "out_off", "n_notes",
               "n_pitched", "register", "rel", "px", "py", "energy_db", "silent",
               "out_start", "out_end"], rows)

    rows_ev, rows_ly, rows_h, rows_act = [], [], [], []
    amp_all = []
    for ly, y in renders:
        segs = np.array_split(y.astype(np.float64), 48)
        ly["env48"] = np.array([np.sqrt(np.mean(s ** 2)) if len(s) else 0.0 for s in segs]) * G
        amp_all.append(ly["env48"].max())
    amp_ref = max(amp_all + [1e-12])
    sol_mask_db = max(float(np.max(e_solo)) - 40.0, -70.0)
    unit_uses = {}
    n_ev = 0
    sel_ev = int(clip(P["viz_event"], 1, max(1, len(active))))
    for ev in active:
        n_ev += 1
        ph = phrases[ev["phrase"]]
        hs = phrases[ev["harm_src"]]
        chord = chords[id(ev)]
        lys = [ly for ly in ev["layers"] if ly.get("ok")]
        t0o = ev["out_t0"]
        aud_end, body_end, peak_t = t0o + ev["aud_rel"], t0o + ev["body_rel"], t0o + ev["peak_rel"]
        i0, i1 = int(t0o * sr), max(int(t0o * sr) + 1, int(aud_end * sr))
        ev_db_peak = 20 * math.log10(float(np.max(np.abs(ev["buf"]))) * G + 1e-12)
        # measured overlap: share of the event's audible frames during which
        # the rendered solo is also audible
        f0i, f1i = int(t0o / hop), max(int(t0o / hop) + 1, int(aud_end / hop))
        f1i = min(f1i, len(e_solo))
        both = np.sum(e_solo[f0i:f1i] > sol_mask_db) if f1i > f0i else 0
        ov_meas = float(both) / max(1, f1i - f0i)
        p_on, p_off = tm.out(ph["s_on"], True), tm.out(ph["s_off"], True)
        j0, j1 = int(p_on * sr), max(int(p_on * sr) + 1, int(p_off * sr))
        o_rms = float(np.sqrt(np.mean(orch_o[i0:i1] ** 2)) + 1e-12)
        s_rms = float(np.sqrt(np.mean(solo_o[j0:j1] ** 2)) + 1e-12)
        gains = np.array([ly["gain"] for ly in lys]) if lys else np.ones(1)
        e_sh = gains ** 2 / np.sum(gains ** 2)
        pc = np.array([0.5 * (ly["pan0"] + ly["pan1"]) for ly in lys]) if lys else np.zeros(1)
        pan_c = float(np.sum(e_sh * pc))
        pan_s = float(np.sqrt(np.sum(e_sh * (pc - pan_c) ** 2)))
        # descriptor distance of the ORIGINAL selected samples (planned) and
        # measured distance of the RENDERED event to the solo phrase
        tdist = float(np.sum(e_sh * space.dist(ph["emb"], CA.E[[ly["unit"] for ly in lys]]))) if lys else 0.0
        ev_mono = ev["buf"].mean(axis=1)[int(ev["peak_rel"] * sr):int(ev["aud_rel"] * sr) + 1]
        tdist_m = 0.0
        if len(ev_mono) > int(0.1 * sr) and not ph["silent"]:
            try:
                de = describe(ev_mono, sr, max_s=6.0)
                tdist_m = float(space.dist(ph["emb"], space.embed(raw_feature_vector(de)))[0])
            except Exception:
                tdist_m = 0.0
        phr_pcs = [p["midi"] % 12 for p in hs["pitches"]]
        hw = [v["w"] for v in chord["voices"]]
        hin = [v["w"] for v in chord["voices"]
               if any(abs(((v["midi"] - q + 6) % 12) - 6) < 0.5 for q in phr_pcs)]
        harm_rel = sum(hin) / max(sum(hw), EPS)
        cxy = space.XY[[ly["unit"] for ly in lys]] if lys else np.zeros((1, 2))
        cx, cy = (np.sum(cxy * e_sh[:, None], axis=0) if lys else (0.0, 0.0))
        realized_v = {ly["voice"] for ly in lys}
        rows_ev.append([n_ev, ev["phrase"] + 1, ev["rel"], ev["morph"], ev["strategy"],
                        ev["hmode"], t0o, t0o + ev["L"], aud_end, ev["dyn_db"],
                        20 * math.log10(o_rms / s_rms), harm_rel, tdist, ov_meas, len(lys),
                        pan_c, pan_s, ev["objective"], len(chord["voices"]), len(realized_v),
                        float(cx), float(cy), p_on, p_off, ev["dims"]["fidelity"],
                        ev["dims"]["timbral"], ev["dims"]["density"], ev["dims"]["independence"],
                        body_end, peak_t, ev_db_peak, tdist_m])
        for v in chord["voices"]:
            rows_h.append([n_ev, ev["phrase"] + 1, "voice", v["midi"], v["w"], v["kind"], v["src"],
                           int(v["j"] in realized_v), v.get("origin", "melody")])
        for p in hs["pitches"]:
            rows_h.append([n_ev, ev["harm_src"] + 1, "phrase", p["midi"], p["w"],
                           "derived" if p["derived"] else "melody", p["midi"], 0,
                           "spectrum" if p["derived"] else "melody"])
        for li, ly in enumerate(lys):
            u = units[ly["unit"]]
            env48 = np.clip(ly["env48"] / amp_ref, 0, 1)
            pk = float(ly["env48"].max())
            aud = np.where(ly["env48"] >= pk * 10 ** (-40 / 20.0))[0]
            aud_dur = (aud[-1] + 1) / 48.0 * ly["dur"] if len(aud) else ly["dur"]
            unp = clip((ly["flat"] - 0.05) / 0.35, 0, 1)
            vo = chord["voices"][ly["voice"]] if ly["voice"] < len(chord["voices"]) else {}
            rows_ly.append([n_ev, li + 1, ly["unit"] + 1, u["file"], CLASSES[u["cls"]], ROLES[ly["role"]],
                            METHODS[ly["method"]], ly["target"], ly["realized"], ly["measured"],
                            ly["on_out"], ly["dur"], 20 * math.log10(ly["gain"] * G / (solo["active_rms"] + 1e-12) + 1e-12),
                            ly["pan0"], ly["pan1"], ly["shift"], ly["cost"], ly["natural"],
                            float(space.XY[ly["unit"], 0]), float(space.XY[ly["unit"], 1]),
                            ly["meas_how"], ly["meas_prom"], aud_dur, unp,
                            20 * math.log10(pk + 1e-12), vo.get("origin", "melody")] + list(env48))
            unit_uses.setdefault(ly["unit"], []).append(n_ev)
            rows_act.append([ly["unit"] + 1, n_ev, float(e_sh[li]), METHODS[ly["method"]], ly["shift"]])
        if n_ev == sel_ev:
            fq, sp_o = band_spectrum(ev["buf"].mean(axis=1), sr)
            seg = solo["x"][int(ph["s_on"] * sr):int(ph["s_off"] * sr)]
            _, sp_s = band_spectrum(seg, sr) if len(seg) > 1024 else (fq, np.full(len(fq), -120.0))
            write_tsv(os.path.join(D, "viz_event_spectrum.tsv"), ["f", "orch_db", "solo_db"],
                      [[float(fq[k]), float(sp_o[k] + 20 * math.log10(G + 1e-12)), float(sp_s[k])]
                       for k in range(len(fq))])
    write_tsv(os.path.join(D, "viz_events.tsv"),
              ["ev", "phrase", "rel", "morph", "strategy", "hmode", "t0", "core_end", "end",
               "dyn_db", "orch_vs_solo_db", "harm_rel", "timbre_dist", "overlap", "n_layers",
               "pan_c", "pan_s", "objective", "n_voices", "n_voices_real", "cx", "cy",
               "ph_on", "ph_off", "fidelity", "timbral", "density", "independence",
               "body_end", "peak_t", "peak_db", "timbre_dist_meas"], rows_ev)
    write_tsv(os.path.join(D, "viz_layers.tsv"),
              ["ev", "layer", "unit", "file", "cls", "role", "method", "target", "realized",
               "measured", "on", "dur", "gain_db", "pan0", "pan1", "shift", "cost", "natural",
               "ux", "uy", "meas_how", "meas_prom", "aud_dur", "unpitched", "peak_db", "origin"] +
              ["e%d" % (k + 1) for k in range(48)], rows_ly)
    write_tsv(os.path.join(D, "viz_harmony.tsv"),
              ["ev", "phrase", "row", "midi", "w", "kind", "src", "realized", "origin"], rows_h)
    write_tsv(os.path.join(D, "viz_activation.tsv"),
              ["unit", "ev", "share", "method", "shift"], rows_act)
    rows = []
    for u in units:
        us = unit_uses.get(u["id"], [])
        rows.append([u["id"] + 1, u["file"], u["start"], CLASSES[u["cls"]], max(u["probs"]),
                     float(space.XY[u["id"], 0]), float(space.XY[u["id"], 1]),
                     float(CA.f0m[u["id"]]) if np.isfinite(CA.f0m[u["id"]]) else 0.0,
                     len(us), us[0] if us else 0, us[-1] if us else 0])
    write_tsv(os.path.join(D, "viz_corpus.tsv"),
              ["unit", "file", "start", "cls", "conf", "x", "y", "f0midi", "uses", "first", "last"], rows)

    T["total_s"] = time.time() - t_all
    n_used = len(unit_uses)
    meth_c = np.bincount([ly["method"] for ly, _ in renders], minlength=3)
    n_meas = sum(1 for ly, _ in renders if ly["measured"] > 0)
    with open(os.path.join(D, "stats.txt"), "w", encoding="utf-8") as f:
        kv = {"engine": ENGINE_VERSION, "sr": sr, "solo_dur": "%.3f" % solo["dur"],
              "out_dur": "%.3f" % (n_out / sr), "n_units": len(units),
              "n_files": len(set(u["file"] for u in units)),
              "cache_mode": cinfo["mode"], "cache_reused": cinfo["reused"],
              "cache_analysed": cinfo["analysed"], "cache_removed": cinfo["removed"],
              "cache_path": cinfo["path"],
              "n_phrases": len(phrases), "n_silent_phrases": n_silent,
              "n_events": len(active),
              "n_tacet": sum(1 for ev in events if ev["rel"] == "tacet"),
              "n_no_material": n_no_material,
              "n_layers": len(renders), "n_units_used": n_used,
              "n_notes": len(solo["notes"]),
              "n_pitched_notes": sum(1 for t in solo["notes"] if np.isfinite(t["midi"])),
              "pitch_rejected": solo["pitch_rejected"],
              "n_measured_pitch": n_meas,
              "inserted_s": "%.3f" % sum(g for _, g in tm.ins), "n_inserts": len(tm.ins),
              "gain_db": "%.2f" % (20 * math.log10(G)), "limiter_max_db": "%.2f" % red_max,
              "limited_ms": "%.1f" % (1000.0 * n_lim / sr),
              "stem_peak_mix": "%.4f" % float(np.max(np.abs(mix_o))),
              "stem_peak_solo": "%.4f" % float(np.max(np.abs(solo_o))),
              "stem_peak_orch": "%.4f" % float(np.max(np.abs(orch_o))),
              "m_shift": int(meth_c[0]), "m_align": int(meth_c[1]), "m_resonate": int(meth_c[2]),
              "seg_mode": P["seg_mode"], "timeline": P["timeline"], "harmony": P["harmony"],
              "strategy": P["strategy"], "relation": P["relation"], "morphology": P["morphology"],
              "viz_event": sel_ev, "seed": P["seed"], "warnings": len(WARNINGS),
              "classes": " ".join("%s:%d" % (c, n) for c, n in zip(CLASSES, cls_count)),
              "relations": " ".join("%s:%d" % kv2 for kv2 in sorted(rel_counts.items()))}
        for k, v in kv.items():
            f.write("%s=%s\n" % (k, v))
        for k, v in T.items():
            f.write("timing_%s=%.3f\n" % (k, v))
        for i, w in enumerate(WARNINGS[:20]):
            f.write("warning_%d=%s\n" % (i + 1, w))
    print("    Output %.2fs | gain %.2f dB | limiter max %.2f dB over %.0f ms" %
          (n_out / sr, 20 * math.log10(G), red_max, 1000.0 * n_lim / sr))
    print("    Timing: corpus %.1fs, solo %.1fs, orchestrate %.1fs, render %.1fs, total %.1fs" %
          (T["corpus_s"], T["solo_s"], T["orchestrate_s"], T["render_s"], T["total_s"]))
    print("OK: %s" % out_mix)


if __name__ == "__main__":
    main()
