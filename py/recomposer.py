"""
recomposer.py — CNN-based event recomposition engine
Part of Praat AudioTools plugin
Version: 1.3.1 (2026)

v1.3.1 changes:
  - Syntax descriptors are significance-aware. v1.3.0 mapped levels and slopes
    through an empirical CDF, which turned regression residuals (~1e-13) and
    negligible differences into full 0..1 spreads: nine constant events of
    different durations gave costs up to 0.34 and asymmetry 0.45. Now:
      * least-squares slopes with explicit centring (no polyfit);
      * slope dead zone: |slope| x window duration below the channel's
        resolution floor -> 0;
      * channels constant within their resolution floor are excluded;
      * bounded continuous robust scaling, (1 + tanh((x - median) /
        max(robust scale, floor))) / 2, instead of the CDF. No hard clip.
    Costs are in [0, 1] by construction (fixed axis in the Praat figure).
  - An empty HNR series now receives the corpus parking value.
  - Obsolete choose_kmeans() removed; docstrings updated.

v1.3.0 changes:
  - --engine acoustic | untrained | trained: three representation engines for
    clustering and walk (the untrained CNN is an experimental control).
  - Cluster families must beat an engine-specific noise floor: the 95th
    percentile of the distance between two HELD-OUT augmentations of the same
    event (seed not used in training). If the silhouette-best k fails, smaller
    k are tried before falling back to k=1.
  - New form "syntax": directional exit->entry transition cost from
    descriptors (level + slope over physical time, validity-aware for pitch
    and HNR, levels and slopes normalised separately). Independent of the
    engine. --continuity 0..100 sets, at every step, a target quantile of the
    costs to the events still available; the first event is the
    chronologically first one.
  - Plan CSV gains transition_cost (all forms) and transition_target (syntax).
  - _interp_nan: an empty series now gets the corpus fallback, not zeros.

v1.2.4 changes (bug-fix release, no change to the compositional design):
  - Missing values arrive from Praat as "NA" and are filled per feature:
      pitch     -> semitones re 55 Hz, interpolated across unvoiced gaps inside
                   an event (the voicing channel carries the voiced/unvoiced state)
      HNR       -> unmeasurable frames (Praat's -200 dB) parked just below the
                   lowest genuine reading in the corpus
      others    -> linear interpolation inside the event, corpus median if empty
  - Robust normalisation: degenerate IQR -> 1.349*std -> 1 fallback (no clip)
  - walk is no longer silently replaced when it equals sorted; identical forms
    are reported instead
  - ENGINE=... line in the log so Praat can show which embedding was used


Usage:
    python recomposer.py input_events.csv output_plan.csv --form syntax \
        --engine trained --continuity 75 --frame-step 0.01

Pipeline:
    1. Parse per-event trajectory sequences from CSV; fill missing values
       (pitch in semitones, HNR parking, interpolation)
    2. Resample each event to T=128 frames, build [N, T, F=8] feature tensor
    3. Robust normalisation across all events (including event duration)
    4. Representation engine (--engine):
         acoustic  : per-feature mean/std/motion summary (no CNN)
         untrained : NumPy CNN with random weights (control)
         trained   : NumPy CNN, self-supervised contrastive training
       -> embeddings [N, D=32] on the unit sphere
    5. Clusters: K-means k=2..4 by silhouette, accepted only above the
       engine's held-out augmentation noise floor; else smaller k, else k=1
    6. Event morphology score: six motion/entropy proxies + 10% duration.
       The activation-entropy proxy comes from the CNN of the engine (none
       for "acoustic"), so the engine also shapes sorted / braid / phase.
    7. Syntax layer (descriptors only, NO CNN, independent of --engine):
       entry/exit level + slope per channel -> directional cost C[a,b] in [0,1]
    8. Build one of five forms (sorted / braid / phase / walk / syntax);
       transition costs are reported for every form -> output_plan.csv

Constraints: numpy + scikit-learn only (no torch/tensorflow, no model saving)
"""

import csv
import sys
import math
import numpy as np
from sklearn.cluster import KMeans

# ─────────────────────────────────────────────────────────────────────────────
# Global constants
# ─────────────────────────────────────────────────────────────────────────────

SEED        = 42
T_FIXED     = 128          # resample every event to this many frames
F_DIM       = 8            # + duration_s as an invariant event-scale feature
D_EMB       = 32           # embedding dimension
N_CLUSTERS  = 4            # maximum k; k is selected from 2..4 when possible
EPOCHS      = 120          # contrastive training epochs
LR          = 3e-4         # Adam learning rate
TEMPERATURE = 0.5          # NT-Xent temperature
BATCH_SIZE  = 32           # contrastive batch (pairs)
POOL_SIZE   = 4            # temporal max-pool stride
DURATION_IDX = 7           # invariant feature; excluded from temporal augmentation noise/dropout
PITCH_REF_HZ = 55.0        # semitone reference for the pitch channel
HNR_VALID_MIN_DB = -60.0   # Praat Harmonicity returns -200 dB for unvoiced/silent frames
IQR_DEGENERATE_FRAC = 0.1  # IQR below this fraction of 1.349*std -> use 1.349*std
NA_TOKENS = {"na", "nan", "--undefined--", "undefined"}
AUG_EVAL_SEED = SEED + 1000  # held-out augmentations for the separation floor
AUG_EVAL_PAIRS = 8           # augmentation pairs per event
SEP_PERCENTILE = 95.0        # noise-floor percentile of within-event distance
EDGE_FRAC = 0.20             # entry/exit window = first/last 20% of frames
W_LEVEL, W_SLOPE = 0.5, 0.5  # transition cost weights

np.random.seed(SEED)

# ─────────────────────────────────────────────────────────────────────────────
# 1. CSV parsing
# ─────────────────────────────────────────────────────────────────────────────

def parse_seq(s):
    """
    Parse 'v1;v2;v3;...' into a float array. Blank -> empty.
    Missing-value tokens ("NA", "--undefined--", non-finite) become NaN and are
    filled later by fill_missing(); they are never silently turned into 0.
    """
    s = s.strip().strip('"')
    if not s:
        return np.array([], dtype=np.float32)
    vals = []
    for token in s.split(";"):
        token = token.strip()
        if not token:
            vals.append(np.nan)
            continue
        if token.lower() in NA_TOKENS:
            vals.append(np.nan)
            continue
        try:
            v = float(token)
        except ValueError:
            v = np.nan
        vals.append(v if math.isfinite(v) else np.nan)
    return np.asarray(vals, dtype=np.float32)


def _interp_nan(arr, fallback):
    """Linear interpolation across NaN gaps, edge-hold at the ends."""
    arr = np.asarray(arr, dtype=np.float64)
    if arr.size == 0:
        # v1.3: an empty series is a fully missing one -> corpus fallback.
        return np.array([fallback], dtype=np.float64)
    ok = np.isfinite(arr)
    if not ok.any():
        return np.full(arr.shape, fallback, dtype=np.float64)
    if ok.all():
        return arr
    idx = np.arange(arr.size)
    return np.interp(idx, idx[ok], arr[ok])


def fill_missing(events, log=True):
    """
    Replace NaNs in every trajectory with musically defensible values.

    Pitch: Hz -> semitones re PITCH_REF_HZ (so an octave weighs the same in every
    register); unvoiced frames are bridged by interpolation inside the event, so
    a voiced->noise transition is NOT read as a glide to 0 Hz. Events with no
    voiced frame at all get the corpus median, i.e. "no pitch motion".

    HNR: frames below HNR_VALID_MIN_DB (Praat's -200 dB) or undefined are parked
    1 dB below the lowest genuine reading in the corpus: still "the noisiest
    thing here", but on the same scale as the rest.
    """
    stats = {"pitch_unvoiced": 0, "pitch_total": 0, "hnr_parked": 0,
             "hnr_total": 0, "other_na": 0}

    # pitch -> semitones (non-positive Hz = unvoiced)
    for ev in events:
        hz = ev["pitch_hz"].astype(np.float64)
        st = np.full(hz.shape, np.nan)
        good = np.isfinite(hz) & (hz > 0)
        st[good] = 12.0 * np.log2(hz[good] / PITCH_REF_HZ)
        stats["pitch_total"] += hz.size
        stats["pitch_unvoiced"] += int((~good).sum())
        ev["pitch_st"] = st
        ev["pitch_valid"] = good
    all_st = np.concatenate([e["pitch_st"] for e in events]) if events else np.array([])
    all_st = all_st[np.isfinite(all_st)]
    st_fallback = float(np.median(all_st)) if all_st.size else 0.0
    for ev in events:
        ev["pitch_st"] = _interp_nan(ev["pitch_st"], st_fallback).astype(np.float32)

    # HNR parking
    all_h = np.concatenate([e["hnr_db"] for e in events]) if events else np.array([])
    genuine = all_h[np.isfinite(all_h) & (all_h >= HNR_VALID_MIN_DB)]
    park = float(genuine.min()) - 1.0 if genuine.size else 0.0
    for ev in events:
        h = ev["hnr_db"].astype(np.float64)
        if h.size == 0:
            # v1.3.1: a fully missing HNR series gets the parking value too,
            # instead of being resampled to 0 dB later.
            h = np.array([np.nan])
        bad = ~(np.isfinite(h) & (h >= HNR_VALID_MIN_DB))
        stats["hnr_total"] += h.size
        stats["hnr_parked"] += int(bad.sum())
        ev["hnr_valid"] = ~bad
        h[bad] = park
        ev["hnr_db"] = h.astype(np.float32)

    # remaining channels: interpolate inside the event, corpus median if empty
    for key in ("intensity_db", "spectral_centroid", "spectral_spread", "zcr", "voiced"):
        pool = np.concatenate([e[key] for e in events]) if events else np.array([])
        pool = pool[np.isfinite(pool)]
        med = float(np.median(pool)) if pool.size else 0.0
        for ev in events:
            a = ev[key]
            stats["other_na"] += int((~np.isfinite(a)).sum())
            ev[key] = _interp_nan(a, med).astype(np.float32)

    if log:
        pt, ht = max(stats["pitch_total"], 1), max(stats["hnr_total"], 1)
        print(f"[recomposer] missing values: pitch unvoiced {stats['pitch_unvoiced']}/{pt} "
              f"frames ({100.0*stats['pitch_unvoiced']/pt:.1f}%) bridged in semitones; "
              f"HNR unmeasurable {stats['hnr_parked']}/{ht} "
              f"({100.0*stats['hnr_parked']/ht:.1f}%) parked at {park:.1f} dB; "
              f"other NA frames {stats['other_na']}", file=sys.stderr)
    return stats


def load_events(path):
    """
    Read input_events.csv.
    Returns list of dicts with keys:
        event_id, start_time_s, end_time_s, duration_s,
        pitch_hz, intensity_db, hnr_db, voiced,
        spectral_centroid_hz, spectral_spread_hz, zcr
    Each trajectory key holds a 1-D float32 array.
    """
    events = []
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            ev = {
                "event_id":    int(row["event_id"]),
                "start_time_s": float(row["start_time_s"]),
                "end_time_s":   float(row["end_time_s"]),
                "duration_s":   float(row["duration_s"]),
                "pitch_hz":     parse_seq(row["pitch_seq_hz"]),
                "intensity_db": parse_seq(row["intensity_seq_db"]),
                "hnr_db":       parse_seq(row["hnr_seq_db"]),
                "voiced":       parse_seq(row["voiced_seq"]),
                "spectral_centroid": parse_seq(row.get("spectral_centroid_seq_hz", "")),
                "spectral_spread":   parse_seq(row.get("spectral_spread_seq_hz", "")),
                "zcr":               parse_seq(row.get("zcr_seq", "")),
            }
            events.append(ev)
    return events


# ─────────────────────────────────────────────────────────────────────────────
# 2. Feature tensor construction
# ─────────────────────────────────────────────────────────────────────────────

def resample_1d(arr, target):
    """Linear resample 1-D array to exactly `target` points."""
    n = len(arr)
    if n == 0:
        return np.zeros(target, dtype=np.float32)
    if n == 1:
        return np.full(target, arr[0], dtype=np.float32)
    x_old = np.linspace(0.0, 1.0, n)
    x_new = np.linspace(0.0, 1.0, target)
    return np.interp(x_new, x_old, arr).astype(np.float32)


def build_feature_tensor(events):
    """
    Returns X of shape [N, T_FIXED, F_DIM].

    Dynamic feature order:
      pitch_semitones (re 55 Hz, unvoiced gaps bridged), intensity_db, hnr_db, voiced_flag,
      spectral_centroid_hz, spectral_spread_hz, zcr

    The final channel is event duration in seconds, repeated across time so the
    CNN does not confuse identical normalised shapes at radically different
    absolute durations. It is treated as invariant by augment().
    """
    N = len(events)
    X = np.zeros((N, T_FIXED, F_DIM), dtype=np.float32)
    for i, ev in enumerate(events):
        X[i, :, 0] = resample_1d(ev["pitch_st"],          T_FIXED)
        X[i, :, 1] = resample_1d(ev["intensity_db"],      T_FIXED)
        X[i, :, 2] = resample_1d(ev["hnr_db"],            T_FIXED)
        X[i, :, 3] = resample_1d(ev["voiced"],            T_FIXED)
        X[i, :, 4] = resample_1d(ev["spectral_centroid"], T_FIXED)
        X[i, :, 5] = resample_1d(ev["spectral_spread"],   T_FIXED)
        X[i, :, 6] = resample_1d(ev["zcr"],               T_FIXED)
        dur = float(ev.get("duration_s", 0.0))
        X[i, :, DURATION_IDX] = max(0.0, dur) if math.isfinite(dur) else 0.0

    # Last-resort safety: malformed numerical input should not poison training.
    return np.nan_to_num(X, nan=0.0, posinf=0.0, neginf=0.0)


def robust_normalize(X, log=True):
    """
    Per-feature robust normalisation using median and IQR across all events.

    v1.2.4: a degenerate IQR no longer falls back to scale 1 in raw units, which
    produced z-values of several hundred (e.g. pitch that is 0 in most frames).
    If the IQR is smaller than 10% of the std-equivalent IQR (1.349*std) -- a
    channel concentrated on one value with a heavy tail -- the std-equivalent is
    used instead; a truly constant channel gets scale 1. There is NO hard clip:
    large |z| inside an event (an onset, a crescendo from near-silence) is
    morphology, and clipping it was measured to merge families.
    Returns normalised X_norm and (median, scale) for each feature.
    """
    N, T, F = X.shape
    Xf = X.reshape(-1, F).astype(np.float64)   # [N*T, F]
    medians = np.median(Xf, axis=0)
    q75 = np.percentile(Xf, 75, axis=0)
    q25 = np.percentile(Xf, 25, axis=0)
    scales = q75 - q25
    std_eq = 1.349 * Xf.std(axis=0)
    fallback = []
    for j in range(F):
        if std_eq[j] < 1e-9:
            scales[j] = 1.0
            fallback.append(f"{j}:const")
        elif scales[j] < IQR_DEGENERATE_FRAC * std_eq[j]:
            scales[j] = std_eq[j]
            fallback.append(f"{j}:std")
    X_norm = (X - medians) / scales
    if log:
        print(f"[recomposer] normalisation: degenerate-IQR fallbacks "
              f"[{', '.join(fallback) or 'none'}]; max |z| per channel "
              f"{np.round(np.abs(X_norm).reshape(-1, F).max(axis=0), 1).tolist()}",
              file=sys.stderr)
    return X_norm.astype(np.float32), medians, scales


# ─────────────────────────────────────────────────────────────────────────────
# 3. NumPy CNN — forward pass utilities
# ─────────────────────────────────────────────────────────────────────────────

def im2col_1d(x, k, pad):
    """
    x: [T, C]  →  col: [T_padded - k + 1, k*C]   (valid conv after padding)
    """
    if pad > 0:
        x = np.pad(x, ((pad, pad), (0, 0)), mode="edge")
    T_p, C = x.shape
    T_out = T_p - k + 1
    return np.lib.stride_tricks.sliding_window_view(
        x, (k, C)).reshape(T_out, k * C)


def conv1d_same_forward(x, W, b):
    """
    Same-padded 1-D convolution.
    x: [T, C_in]
    W: [k, C_in, C_out]
    b: [C_out]
    returns out: [T, C_out], cache
    """
    k, C_in, C_out = W.shape
    pad = k // 2
    col = im2col_1d(x, k, pad)              # [T, k*C_in]
    W_flat = W.reshape(-1, C_out)           # [k*C_in, C_out]
    out = col @ W_flat + b                  # [T, C_out]
    return out, (x, col, W_flat, k, pad)


def conv1d_same_backward(dout, cache, need_dx=True):
    """Returns dx, dW, db. Skip input-gradient work when need_dx=False."""
    x, col, W_flat, k, pad = cache
    T, C_in = x.shape

    db = dout.sum(axis=0)
    dW_flat = col.T @ dout
    k_val = W_flat.shape[0] // C_in
    dW = dW_flat.reshape(k_val, C_in, dout.shape[1])
    if not need_dx:
        return None, dW, db

    dcol = dout @ W_flat.T
    dx_padded = np.zeros((T + 2 * pad, C_in), dtype=x.dtype)
    for t in range(T):
        dx_padded[t:t + k_val] += dcol[t].reshape(k_val, C_in)

    if pad > 0:
        # Forward used mode="edge": padded samples are copies of x[0]/x[-1].
        # Their gradients therefore belong to those edge samples too.
        dx = dx_padded[pad:pad + T].copy()
        dx[0]  += dx_padded[:pad].sum(axis=0)
        dx[-1] += dx_padded[pad + T:].sum(axis=0)
    else:
        dx = dx_padded

    dW = dW_flat.reshape(k_val, C_in, dout.shape[1])
    return dx, dW, db


def relu(x):
    return np.maximum(0.0, x)


def relu_backward(dout, x):
    return dout * (x > 0)


def maxpool1d_forward(x, size):
    """x: [T, C] → [T//size, C], with mask for backward."""
    T, C = x.shape
    T_out = T // size
    x_crop = x[:T_out * size].reshape(T_out, size, C)
    out = x_crop.max(axis=1)
    mask = (x_crop == out[:, None, :])          # [T_out, size, C]
    return out, (mask, size, T)


def maxpool1d_backward(dout, cache):
    mask, size, T = cache
    T_out, C = dout.shape
    d = dout[:, None, :] * mask                 # [T_out, size, C]
    # average when multiple maxima
    counts = mask.sum(axis=1, keepdims=True)
    counts = np.maximum(counts, 1)
    d = d / counts
    dx = d.reshape(T_out * size, C)
    if dx.shape[0] < T:
        dx = np.pad(dx, ((0, T - dx.shape[0]), (0, 0)))
    return dx


def global_pool_forward(x):
    """x: [T, C] → mean [C] + max [C] → concat [2C]"""
    mean_out = x.mean(axis=0)
    max_out  = x.max(axis=0)
    return np.concatenate([mean_out, max_out]), (x,)


def global_pool_backward(dout, cache):
    (x,) = cache
    T, C = x.shape
    d_mean = dout[:C]
    d_max  = dout[C:]
    dx_mean = np.broadcast_to(d_mean / T, (T, C)).copy()
    dx_max  = d_max * (x == x.max(axis=0, keepdims=True))
    counts  = (x == x.max(axis=0, keepdims=True)).sum(axis=0, keepdims=True)
    dx_max  = dx_max / np.maximum(counts, 1)
    return dx_mean + dx_max


def dense_forward(x, W, b):
    """x: [in] → out: [out]"""
    out = x @ W + b
    return out, (x, W)


def dense_backward(dout, cache):
    x, W = cache
    dW = np.outer(x, dout)
    db = dout
    dx = W @ dout
    return dx, dW, db


# ─────────────────────────────────────────────────────────────────────────────
# 4. CNN class
# ─────────────────────────────────────────────────────────────────────────────

class NumpyCNN:
    """
    Architecture (per event, input [T=128, F=8]):

      Branch A: Conv1D(k=9,  C_in=8, C_out=8, same) → ReLU
      Branch B: Conv1D(k=21, C_in=8, C_out=8, same) → ReLU
      Concat along channels → [T, 16]
      MaxPool1D(size=4)     → [32, 16]
      Conv1D(k=9, C_in=16, C_out=16, same) → ReLU  → [32, 16]
      GlobalMeanPool + GlobalMaxPool → [32]
      Dense(32 → 32)

    Embedding: [32]
    """

    def __init__(self):
        rng = np.random.RandomState(SEED)

        def he(shape):
            fan_in = shape[0] * shape[1] if len(shape) == 3 else shape[0]
            return rng.randn(*shape).astype(np.float32) * math.sqrt(2.0 / fan_in)

        # Branch A: k=9
        self.WA = he((9,  F_DIM, 8));  self.bA = np.zeros(8,  np.float32)
        # Branch B: k=21
        self.WB = he((21, F_DIM, 8));  self.bB = np.zeros(8,  np.float32)
        # Conv2
        self.W2 = he((9,  16,   16));  self.b2 = np.zeros(16, np.float32)
        # Dense
        self.Wd = he((32,       32));  self.bd = np.zeros(32, np.float32)

        # Adam state
        self._params = ["WA","bA","WB","bB","W2","b2","Wd","bd"]
        self._m = {p: np.zeros_like(getattr(self, p)) for p in self._params}
        self._v = {p: np.zeros_like(getattr(self, p)) for p in self._params}
        self._t = 0

    # ── forward (single event x: [T, F]) ────────────────────────────────────
    def forward(self, x, store=True):
        cA_pre, cA_c = conv1d_same_forward(x,  self.WA, self.bA)
        cA = relu(cA_pre)
        cB_pre, cB_c = conv1d_same_forward(x,  self.WB, self.bB)
        cB = relu(cB_pre)

        cat = np.concatenate([cA, cB], axis=1)       # [T, 16]
        pool, pool_c = maxpool1d_forward(cat, POOL_SIZE)   # [T//4, 16]

        c2_pre, c2_c = conv1d_same_forward(pool, self.W2, self.b2)
        c2 = relu(c2_pre)

        gp, gp_c = global_pool_forward(c2)           # [32]
        emb, d_c = dense_forward(gp, self.Wd, self.bd)  # [32]

        if store:
            self._cache = dict(
                x=x, cA_pre=cA_pre, cA_c=cA_c, cA=cA,
                cB_pre=cB_pre, cB_c=cB_c, cB=cB,
                cat=cat, pool=pool, pool_c=pool_c,
                c2_pre=c2_pre, c2_c=c2_c, c2=c2,
                gp=gp, gp_c=gp_c, emb=emb, d_c=d_c
            )
        return emb

    # ── backward (single event, grad w.r.t. output emb) ─────────────────────
    def backward(self, d_emb):
        c = self._cache
        grads = {}

        d_gp, grads["Wd"], grads["bd"] = dense_backward(d_emb, c["d_c"])
        d_c2 = global_pool_backward(d_gp, c["gp_c"])
        d_c2_pre = relu_backward(d_c2, c["c2_pre"])
        d_pool, grads["W2"], grads["b2"] = conv1d_same_backward(d_c2_pre, c["c2_c"])

        d_cat = maxpool1d_backward(d_pool, c["pool_c"])
        d_cA = d_cat[:, :8]
        d_cB = d_cat[:, 8:]

        d_cA_pre = relu_backward(d_cA, c["cA_pre"])
        _, grads["WA"], grads["bA"] = conv1d_same_backward(d_cA_pre, c["cA_c"], need_dx=False)

        d_cB_pre = relu_backward(d_cB, c["cB_pre"])
        _, grads["WB"], grads["bB"] = conv1d_same_backward(d_cB_pre, c["cB_c"], need_dx=False)

        return grads

    # ── Adam step ────────────────────────────────────────────────────────────
    def adam_step(self, grads, lr=LR, b1=0.9, b2=0.999, eps=1e-8):
        self._t += 1
        t = self._t
        for p in self._params:
            g = grads[p]
            self._m[p] = b1 * self._m[p] + (1 - b1) * g
            self._v[p] = b2 * self._v[p] + (1 - b2) * g * g
            m_hat = self._m[p] / (1 - b1 ** t)
            v_hat = self._v[p] / (1 - b2 ** t)
            setattr(self, p, getattr(self, p) - lr * m_hat / (np.sqrt(v_hat) + eps))

    # ── accumulate grads over a batch ────────────────────────────────────────
    def zero_grads(self):
        self._accum = {p: np.zeros_like(getattr(self, p)) for p in self._params}

    def accumulate(self, grads):
        for p in self._params:
            self._accum[p] += grads[p]

    def step(self, batch_size, lr=LR):
        g = {p: self._accum[p] / max(batch_size, 1) for p in self._params}
        self.adam_step(g, lr=lr)

    # ── embed all events (no grad) ───────────────────────────────────────────
    def embed_all(self, X):
        N = X.shape[0]
        E = np.zeros((N, D_EMB), np.float32)
        for i in range(N):
            E[i] = self.forward(X[i], store=False)
        return E

    # ── internal activations for morphology scoring ──────────────────────────
    def get_activations(self, X):
        """
        Returns pool-level activations [N, T//4, 16] used for morphology scoring.
        """
        N = X.shape[0]
        T_pool = T_FIXED // POOL_SIZE
        acts = np.zeros((N, T_pool, 16), np.float32)
        for i in range(N):
            x = X[i]
            cA_pre, _ = conv1d_same_forward(x, self.WA, self.bA)
            cA = relu(cA_pre)
            cB_pre, _ = conv1d_same_forward(x, self.WB, self.bB)
            cB = relu(cB_pre)
            cat = np.concatenate([cA, cB], axis=1)
            pool, _ = maxpool1d_forward(cat, POOL_SIZE)
            acts[i] = pool
        return acts


# ─────────────────────────────────────────────────────────────────────────────
# 5. Augmentation
# ─────────────────────────────────────────────────────────────────────────────

def augment(x, rng):
    """
    Produce a morphology-preserving augmented view of one event.

    Only dynamic channels are perturbed. The duration channel is an invariant
    event-scale descriptor and is restored unchanged after augmentation.
    Time jitter uses edge fill rather than circular wrap, so the tail of an
    event can never reappear artificially at its beginning.
    """
    T, F = x.shape
    x0 = x.copy()
    x = x.copy()
    dyn_F = min(DURATION_IDX, F)

    # Small noise on dynamic acoustic trajectories only.
    x[:, :dyn_F] += rng.randn(T, dyn_F).astype(np.float32) * 0.05

    # Frame dropout: zero in normalised space means "median", not hard silence.
    n_drop = max(1, int(T * 0.10))
    drop_idx = rng.choice(T, n_drop, replace=False)
    x[drop_idx, :dyn_F] = 0.0

    # Non-circular time jitter with edge replication.
    shift = int(rng.randint(-3, 4))
    if shift > 0:
        x[shift:, :dyn_F] = x[:-shift, :dyn_F]
        x[:shift, :dyn_F] = x[shift, :dyn_F]
    elif shift < 0:
        s = -shift
        x[:-s, :dyn_F] = x[s:, :dyn_F]
        x[-s:, :dyn_F] = x[-s-1, :dyn_F]

    # Slight time warp of dynamic channels only.
    if rng.rand() < 0.5:
        warp_amp = 0.07
        t_orig = np.linspace(0, 1, T)
        t_warp = t_orig + warp_amp * np.sin(np.pi * t_orig * rng.uniform(1, 3))
        t_warp = np.clip(t_warp, 0, 1)
        x_warp = x.copy()
        for f in range(dyn_F):
            x_warp[:, f] = np.interp(t_warp, t_orig, x[:, f])
        x = x_warp

    if F > DURATION_IDX:
        x[:, DURATION_IDX] = x0[:, DURATION_IDX]
    return x


def l2_normalize(E):
    norms = np.linalg.norm(E, axis=1, keepdims=True)
    norms = np.maximum(norms, 1e-8)
    return E / norms


def nt_xent_loss_and_grad(E_a, E_p, tau=TEMPERATURE):
    """
    Symmetric NT-Xent / InfoNCE over two augmented views.

    Both directions (A->P and P->A) are included. Embeddings are L2-normalised
    inside the loss, so every downstream geometric operation must use the same
    unit-sphere representation.
    """
    B, _ = E_a.shape
    Ea = l2_normalize(E_a)
    Ep = l2_normalize(E_p)

    def one_direction(Q, K):
        S = Q @ K.T / tau
        S_max = S.max(axis=1, keepdims=True)
        exp_S = np.exp(S - S_max)
        denom = np.maximum(exp_S.sum(axis=1, keepdims=True), 1e-10)
        log_softmax = S - S_max - np.log(denom)
        loss = -log_softmax[np.arange(B), np.arange(B)].mean()
        dS = exp_S / denom
        dS[np.arange(B), np.arange(B)] -= 1.0
        dS /= (B * tau)
        return loss, dS @ K, dS.T @ Q

    loss_ap, dEa_ap, dEp_ap = one_direction(Ea, Ep)
    loss_pa, dEp_pa, dEa_pa = one_direction(Ep, Ea)
    loss = 0.5 * (loss_ap + loss_pa)
    dEa_norm = 0.5 * (dEa_ap + dEa_pa)
    dEp_norm = 0.5 * (dEp_ap + dEp_pa)

    def l2_norm_backward(dout, E_unnorm):
        norms = np.maximum(np.linalg.norm(E_unnorm, axis=1, keepdims=True), 1e-8)
        E_n = E_unnorm / norms
        return (dout - (dout * E_n).sum(axis=1, keepdims=True) * E_n) / norms

    return loss, l2_norm_backward(dEa_norm, E_a), l2_norm_backward(dEp_norm, E_p)


def train_contrastive(cnn, X, epochs=EPOCHS, lr=LR, verbose=True):
    N = X.shape[0]
    rng = np.random.RandomState(SEED + 1)
    best_loss = float("inf")
    best_params = {p: getattr(cnn, p).copy() for p in cnn._params}
    initial_params = {p: getattr(cnn, p).copy() for p in cnn._params}
    diverged = False

    for epoch in range(epochs):
        idx = rng.permutation(N)
        epoch_loss = 0.0
        n_batches = 0

        for start in range(0, N, BATCH_SIZE):
            batch_idx = idx[start:start + BATCH_SIZE]
            B = len(batch_idx)
            if B < 2:
                continue

            E_a = np.zeros((B, D_EMB), np.float32)
            E_p = np.zeros((B, D_EMB), np.float32)
            caches_a, caches_p = [], []

            for j, i in enumerate(batch_idx):
                xa = augment(X[i], rng)
                xp = augment(X[i], rng)
                E_a[j] = cnn.forward(xa, store=True)
                caches_a.append(dict(cnn._cache))
                E_p[j] = cnn.forward(xp, store=True)
                caches_p.append(dict(cnn._cache))

            loss, dEa, dEp = nt_xent_loss_and_grad(E_a, E_p)
            if not np.isfinite(loss) or loss > 1e4:
                diverged = True
                break

            epoch_loss += float(loss)
            n_batches += 1

            cnn.zero_grads()
            for j in range(B):
                cnn._cache = caches_a[j]
                cnn.accumulate(cnn.backward(dEa[j]))
                cnn._cache = caches_p[j]
                cnn.accumulate(cnn.backward(dEp[j]))
            cnn.step(B * 2, lr=lr)

        if diverged:
            break

        avg = epoch_loss / max(n_batches, 1)
        if avg < best_loss:
            best_loss = avg
            best_params = {p: getattr(cnn, p).copy() for p in cnn._params}
        if verbose and (epoch % 20 == 0 or epoch == epochs - 1):
            print(f"[CNN] epoch {epoch+1:3d}/{epochs}  loss={avg:.4f}",
                  file=sys.stderr)

    if diverged:
        print("  [CNN] WARNING: training diverged — restoring initial weights.",
              file=sys.stderr)
        for p, v in initial_params.items():
            setattr(cnn, p, v)
        cnn.training_valid = False
    else:
        # Use the best observed epoch, not merely the final one.
        for p, v in best_params.items():
            setattr(cnn, p, v)
        cnn.training_valid = True
        if verbose:
            print(f"  [CNN] best loss={best_loss:.4f}; best checkpoint restored",
                  file=sys.stderr)

    return cnn



def acoustic_summary_embeddings(X):
    """
    Deterministic fallback embedding for very small corpora or failed training.

    Uses per-feature mean, standard deviation, and temporal motion from the
    already robust-normalised trajectories, plus the invariant duration channel.
    The vector is padded/truncated to D_EMB and then L2-normalised downstream.
    """
    X = np.asarray(X, dtype=np.float32)
    dyn = X[:, :, :DURATION_IDX]
    means = dyn.mean(axis=1)
    stds = dyn.std(axis=1)
    if dyn.shape[1] > 1:
        motion = np.abs(np.diff(dyn, axis=1)).mean(axis=1)
    else:
        motion = np.zeros_like(means)
    dur = X[:, :, DURATION_IDX].mean(axis=1, keepdims=True)
    feat = np.concatenate([means, stds, motion, dur], axis=1).astype(np.float32)
    out = np.zeros((len(X), D_EMB), dtype=np.float32)
    n = min(D_EMB, feat.shape[1])
    out[:, :n] = feat[:, :n]
    return out


def _scale_proxy_matrix(proxies, min_relative_span=0.02):
    """
    Column-wise min-max scaling to [0,1] without magnifying numerical trivia.

    A proxy whose corpus span is less than 2% of its characteristic magnitude
    is treated as effectively constant. This prevents tiny interpolation/CNN
    differences from being stretched into a false 0..1 contrast.
    """
    proxies = np.asarray(proxies, dtype=np.float64)
    scaled = np.zeros_like(proxies)
    if proxies.size == 0:
        return scaled
    for j in range(proxies.shape[1]):
        col = proxies[:, j]
        lo, hi = float(np.min(col)), float(np.max(col))
        span = hi - lo
        characteristic = max(abs(float(np.median(col))), abs(lo), abs(hi), 1e-8)
        if span > max(1e-10, min_relative_span * characteristic):
            scaled[:, j] = (col - lo) / span
    return scaled


def _event_native_frames(event):
    """Best available native analysis-frame count before T_FIXED resampling."""
    lengths = []
    for key in ("intensity_db", "pitch_hz", "hnr_db", "voiced",
                "spectral_centroid", "spectral_spread", "zcr"):
        arr = event.get(key)
        if arr is not None and len(arr) > 0:
            lengths.append(len(arr))
    return max(lengths) if lengths else 2


def compute_event_morphology_scores(cnn, X, X_raw, events, use_cnn=True):
    """
    Continuous per-event morphology score used by the compositional forms.

    Temporal-motion proxies are measured on the fixed-length resampled tensor,
    then converted to source-time rates using the event's native frame count:

        rate_scale = (T_FIXED - 1) / (n_native - 1)

    This removes the hidden dependence on how strongly an event had to be
    stretched/compressed to reach T_FIXED frames. Event duration is retained as
    an EXPLICIT seventh proxy, with a fixed 10% weight rather than leaking into
    the motion proxies. The six acoustic/CNN proxies share the remaining 90%.

    Engine dependence: proxy 5 is the entropy of the engine's CNN activations
    (trained or untrained weights). With the acoustic engine there is no CNN,
    proxy 5 is constant and drops out of the scaled score. So --engine changes
    sorted / braid / phase through this 15% term, not only walk and clusters.
    """
    N = len(X)
    proxies = np.zeros((N, 7), dtype=np.float64)
    acts = cnn.get_activations(X) if use_cnn and N else None

    for i in range(N):
        xi = X[i]
        n_native = max(2, int(_event_native_frames(events[i])))
        rate_scale = (max(2, xi.shape[0]) - 1) / float(n_native - 1)

        if xi.shape[0] > 1:
            proxies[i, 0] = float(np.mean(np.abs(np.diff(xi[:, 0])))) * rate_scale  # pitch rate
            proxies[i, 1] = float(np.mean(np.abs(np.diff(xi[:, 1])))) * rate_scale  # intensity rate
            proxies[i, 2] = float(np.mean(np.abs(np.diff(xi[:, 2])))) * rate_scale  # HNR rate
            cm = float(np.mean(np.abs(np.diff(xi[:, 4])))) * rate_scale
            sm = float(np.mean(np.abs(np.diff(xi[:, 5])))) * rate_scale
            proxies[i, 3] = 0.5 * (cm + sm)                                       # spectral-motion rate
            # Voicing is a state transition density; apply the same source-rate
            # correction so a fixed number of transitions is not duration-biased.
            proxies[i, 4] = float(np.mean(np.abs(np.diff(X_raw[i, :, 3])))) * rate_scale

        if acts is not None:
            mean_act = acts[i].mean(axis=0)
            p = np.abs(mean_act)
            if p.sum() > 1e-12:
                p /= p.sum()
                proxies[i, 5] = -float(np.sum(p * np.log(p + 1e-10))) / math.log(len(p))

        # Explicit duration proxy. Log compression keeps a single long event from
        # dominating before robust across-event scaling.
        proxies[i, 6] = math.log1p(max(0.0, float(events[i].get("duration_s", 0.0))))

    scaled = _scale_proxy_matrix(proxies)
    if N:
        weights = np.array([0.15, 0.15, 0.15, 0.15, 0.15, 0.15, 0.10],
                           dtype=np.float64)
        scores = scaled @ weights
    else:
        scores = np.zeros(0, dtype=np.float64)

    # The weighted sum is already in [0,1]. Do NOT min-max it again: doing so
    # would erase the explicit proxy weights (e.g. make a 10% duration term span
    # the full 0..1 range when duration is the only varying proxy).
    return scores.astype(np.float64), proxies


def compute_morphology_scores(cnn, X, labels, k, X_raw, events, use_cnn=True):
    """Cluster morphology = mean of the corrected per-event scores."""
    event_scores, event_proxies = compute_event_morphology_scores(
        cnn, X, X_raw, events, use_cnn=use_cnn)
    scores = np.zeros(k, dtype=np.float64)
    proxies = np.zeros((k, event_proxies.shape[1]), dtype=np.float64)
    for cid in range(k):
        idx = np.where(labels == cid)[0]
        if len(idx):
            scores[cid] = float(np.mean(event_scores[idx]))
            proxies[cid] = np.mean(event_proxies[idx], axis=0)

    # Event scores are already calibrated to [0,1]; cluster means therefore are
    # too. Preserve their actual span instead of forcing every corpus to 0..1.
    return scores, proxies


def _cluster_distances(E_unit, labels, k):
    """Euclidean distance to each event's centroid on the unit sphere."""
    centers = np.zeros((k, E_unit.shape[1]), dtype=np.float64)
    for cid in range(k):
        pts = E_unit[labels == cid]
        if len(pts):
            c = pts.mean(axis=0)
            n = np.linalg.norm(c)
            centers[cid] = c / max(n, 1e-12)
    d = np.zeros(len(E_unit), dtype=np.float64)
    for i in range(len(E_unit)):
        d[i] = np.linalg.norm(E_unit[i] - centers[int(labels[i])])
    return d


# ─────────────────────────────────────────────────────────────────────────────
# v1.3 — representation engines and the cluster-separation noise floor
# ─────────────────────────────────────────────────────────────────────────────

def make_embedder(engine_used, cnn):
    """Return f(X) -> embeddings for the engine actually in use."""
    if engine_used in ("cnn", "untrained"):
        return cnn.embed_all
    return acoustic_summary_embeddings


def augmentation_noise_floor(embed, X, n_pairs=AUG_EVAL_PAIRS,
                             seed=AUG_EVAL_SEED, pct=SEP_PERCENTILE):
    """
    Engine-specific scale of "the same event": distance on the unit sphere
    between two held-out augmentations of one event. The seed differs from the
    training RNG (SEED+1), so these views were never seen in training.
    Returns (percentile distance, median distance, all distances).
    """
    rng = np.random.RandomState(seed)
    N = len(X)
    A = np.zeros((N * n_pairs,) + X.shape[1:], np.float32)
    B = np.zeros_like(A)
    r = 0
    for i in range(N):
        for _ in range(n_pairs):
            A[r] = augment(X[i], rng)
            B[r] = augment(X[i], rng)
            r += 1
    Ea = l2_normalize(np.asarray(embed(A), np.float64))
    Eb = l2_normalize(np.asarray(embed(B), np.float64))
    d = np.linalg.norm(Ea - Eb, axis=1)
    return float(np.percentile(d, pct)), float(np.median(d)), d


def _compact_labels(labels):
    lut, out = {}, np.zeros(len(labels), dtype=int)
    for i, lab in enumerate(labels):
        lab = int(lab)
        if lab not in lut:
            lut[lab] = len(lut)
        out[i] = lut[lab]
    return out, len(lut)


def _min_centroid_separation(E, labels):
    """Smallest distance between unit-normalised cluster centroids."""
    cents = []
    for c in np.unique(labels):
        m = E[labels == c].mean(axis=0)
        cents.append(m / max(np.linalg.norm(m), 1e-12))
    cents = np.asarray(cents)
    if len(cents) < 2:
        return 0.0
    D = np.linalg.norm(cents[:, None, :] - cents[None, :, :], axis=2)
    return float(D[np.triu_indices(len(cents), 1)].min())


def choose_clusters(E_unit, noise_floor, max_k=N_CLUSTERS):
    """
    k from 2..max_k by silhouette, accepted only if every pair of cluster
    centroids is farther apart than the engine's augmentation noise floor.
    Order of trial: silhouette-best k, then smaller k (descending), then k=1.
    Silhouette alone is scale-free and will split near-identical points.
    """
    from sklearn.metrics import silhouette_score
    E = np.asarray(E_unit, dtype=np.float64)
    N = len(E)
    if N < 3:
        print("[recomposer] clusters: fewer than 3 events -> k=1", file=sys.stderr)
        return np.zeros(N, dtype=int), 1, []
    k_max = min(max_k, N - 1)
    cand = {}
    for k in range(2, k_max + 1):
        lab = KMeans(n_clusters=k, random_state=SEED, n_init=10).fit_predict(E)
        if len(np.unique(lab)) < 2:
            continue
        try:
            sil = float(silhouette_score(E, lab, metric="euclidean"))
        except Exception:
            sil = -1.0
        cand[k] = (lab, sil)
    report = []
    if cand:
        k_best = max(cand, key=lambda k: (cand[k][1], -k))
        trial = [k_best] + [k for k in range(k_best - 1, 1, -1) if k in cand]
        for k in trial:
            lab, sil = cand[k]
            sep = _min_centroid_separation(E, lab)
            ok = sep > noise_floor
            report.append((k, sil, sep, ok))
            print(f"[recomposer] clusters: k={k} silhouette={sil:.3f} "
                  f"min centroid sep={sep:.4f} vs floor={noise_floor:.4f} -> "
                  f"{'accepted' if ok else 'rejected'}", file=sys.stderr)
            if ok:
                labels, kk = _compact_labels(lab)
                return labels, kk, report
    print("[recomposer] clusters: no partition beats the augmentation floor -> k=1",
          file=sys.stderr)
    return np.zeros(N, dtype=int), 1, report


# ─────────────────────────────────────────────────────────────────────────────
# v1.3 — descriptor entry/exit and directional transition cost (syntax)
# ─────────────────────────────────────────────────────────────────────────────

def _log_st(arr):
    """Hz -> semitones re PITCH_REF_HZ for spectral descriptors (floor 1 Hz)."""
    return 12.0 * np.log2(np.maximum(np.asarray(arr, np.float64), 1.0) / PITCH_REF_HZ)


# (name, value getter, validity getter or None, has_slope)
DESC_CHANNELS = [
    ("pitch",     lambda e: np.asarray(e["pitch_st"], np.float64),   "pitch_valid", True),
    ("intensity", lambda e: np.asarray(e["intensity_db"], np.float64), None,        True),
    ("hnr",       lambda e: np.asarray(e["hnr_db"], np.float64),      "hnr_valid",  True),
    ("centroid",  lambda e: _log_st(e["spectral_centroid"]),          None,         True),
    ("spread",    lambda e: _log_st(e["spectral_spread"]),            None,         True),
    ("zcr",       lambda e: np.asarray(e["zcr"], np.float64),         None,         True),
    ("voicing",   lambda e: np.asarray(e["voiced"], np.float64),      None,         False),
]


# Resolution floors per channel (physical units). A difference smaller than
# this is treated as acoustically insignificant: it is the scale below which
# the descriptor cannot be trusted (analysis resolution), NOT a clip.
#   pitch, centroid, spread in semitones; intensity, HNR in dB; ZCR in
#   crossings per sample; voicing as a fraction of frames.
DESC_FLOOR = {"pitch": 0.10, "intensity": 0.5, "hnr": 0.5, "centroid": 0.25,
              "spread": 0.25, "zcr": 0.002, "voicing": 0.05}
EDGE_KAPPA = 1.0          # tanh softness, in units of the (floored) robust scale
EDGE_NORM = "tanh"        # "tanh" (v1.3.1 default) or "cdf" (v1.3.0, kept for comparison)


def _robust_scale_1d(v):
    v = v[np.isfinite(v)]
    if v.size < 2:
        return 0.0
    iqr = float(np.percentile(v, 75) - np.percentile(v, 25))
    sd = 1.349 * float(v.std())
    return sd if iqr < IQR_DEGENERATE_FRAC * sd else iqr


def _ls_slope(ts, ys):
    """Least-squares slope with explicit centring (no polyfit conditioning noise)."""
    tc = ts - ts.mean()
    den = float((tc * tc).sum())
    if den <= 0:
        return np.nan
    return float((tc * (ys - ys.mean())).sum() / den)


def _cdf_pair(A, B, c):
    """v1.3.0 normalisation, kept for comparison only: pooled empirical CDF."""
    pool = np.concatenate([A[:, c], B[:, c]])
    ok = np.isfinite(pool)
    if ok.sum() < 2:
        return
    v = pool[ok]
    ranks = np.empty(v.size)
    ranks[np.argsort(v, kind="mergesort")] = np.arange(1, v.size + 1)
    _, inv, cnt = np.unique(v, return_inverse=True, return_counts=True)
    ranks = (np.bincount(inv, weights=ranks) / cnt)[inv]
    r = np.full(pool.shape, np.nan)
    r[ok] = (ranks - 0.5) / v.size
    n = len(A)
    A[:, c] = r[:n]
    B[:, c] = r[n:]


def _bounded_pair(A, B, c, floor):
    """
    Significance-aware, bounded, continuous normalisation (v1.3.1):
        u = (1 + tanh((x - median) / (KAPPA * max(robust scale, floor)))) / 2
    - a channel whose pooled range is within its resolution floor is
      CONSTANT: it is removed (NaN) so it neither adds cost nor dilutes others;
    - differences below the floor stay below ~1/(2*KAPPA) of a floor-unit, so
      numerical and negligible perturbations give ~0 cost;
    - extremes keep their order and approach 0/1 smoothly (no hard clip).
    Returns True if the channel was kept.
    """
    pool = np.concatenate([A[:, c], B[:, c]])
    ok = np.isfinite(pool)
    if ok.sum() < 2 or float(np.ptp(pool[ok])) <= floor:
        A[:, c] = np.nan
        B[:, c] = np.nan
        return False
    med = float(np.median(pool[ok]))
    s = max(_robust_scale_1d(pool), floor)
    A[:, c] = 0.5 * (1.0 + np.tanh((A[:, c] - med) / (EDGE_KAPPA * s)))
    B[:, c] = 0.5 * (1.0 + np.tanh((B[:, c] - med) / (EDGE_KAPPA * s)))
    return True


def edge_descriptors(events, frame_step, method=None, log=False):
    """
    Entry (first EDGE_FRAC of frames) and exit (last EDGE_FRAC) of each event:
      level = mean value; slope = least-squares slope against PHYSICAL time
      (frame centres (i+0.5)*frame_step, clamped to the event duration), in
      units per second. Only frames valid for that channel are used (pitch:
      originally voiced; HNR: measurable). A level needs >=1 valid frame, a
      slope >=2 frames at distinct times; otherwise NaN and the channel drops
      out of that comparison.

    Significance (v1.3.1):
      - slope dead zone: if |slope| * window duration (the total change across
        the edge window) is below the channel's resolution floor, slope = 0.
        This removes regression residuals (~1e-13) and negligible drifts.
      - levels and slopes are normalised SEPARATELY per channel; the slope
        floor is the level floor divided by the median window duration.
      - default normalisation is bounded robust tanh (see _bounded_pair).
        The v1.3.0 empirical CDF is kept as method="cdf" for comparison: it
        turns ANY ordering, however tiny, into a full 0..1 spread.
    Returns dict with Lin, Lout, Sin, Sout [N, C] in [0,1] (NaN = not used).
    """
    method = method or EDGE_NORM
    N, C = len(events), len(DESC_CHANNELS)
    Lin = np.full((N, C), np.nan); Lout = np.full((N, C), np.nan)
    Sin = np.full((N, C), np.nan); Sout = np.full((N, C), np.nan)
    win_durs = []
    for i, ev in enumerate(events):
        dur = max(float(ev.get("duration_s", 0.0)), frame_step)
        for c, (name, getv, vkey, has_slope) in enumerate(DESC_CHANNELS):
            y = getv(ev)
            n = y.size
            if n == 0:
                continue
            valid = np.isfinite(y)
            if vkey is not None:
                m = np.asarray(ev.get(vkey, np.zeros(0, bool)), bool)
                valid &= m if m.size == n else np.zeros(n, bool)
            t = np.minimum((np.arange(n) + 0.5) * frame_step, dur)
            w = min(n, max(2, int(round(EDGE_FRAC * n))))
            for sl, L, S in ((slice(0, w), Lin, Sin), (slice(n - w, n), Lout, Sout)):
                ys, ts = y[sl][valid[sl]], t[sl][valid[sl]]
                if ys.size >= 1:
                    L[i, c] = float(ys.mean())
                if has_slope and ys.size >= 2 and float(np.ptp(ts)) > 0:
                    span = float(np.ptp(ts))
                    win_durs.append(span)
                    slope = _ls_slope(ts, ys)
                    if np.isfinite(slope) and abs(slope) * span < DESC_FLOOR[name]:
                        slope = 0.0
                    S[i, c] = slope
    med_win = float(np.median(win_durs)) if win_durs else 0.1
    kept_L, kept_S = [], []
    for c, (name, _g, _v, _s) in enumerate(DESC_CHANNELS):
        fl = DESC_FLOOR[name]
        if method == "cdf":
            _cdf_pair(Lin, Lout, c); _cdf_pair(Sin, Sout, c)
            kept_L.append(name); kept_S.append(name)
        else:
            if _bounded_pair(Lin, Lout, c, fl):
                kept_L.append(name)
            if _bounded_pair(Sin, Sout, c, fl / max(med_win, frame_step)):
                kept_S.append(name)
    if log:
        print(f"[recomposer] syntax descriptors ({method}): levels used "
              f"[{', '.join(kept_L) or 'none'}]; slopes used "
              f"[{', '.join(kept_S) or 'none'}] (others constant within "
              f"resolution)", file=sys.stderr)
    return {"Lin": Lin, "Lout": Lout, "Sin": Sin, "Sout": Sout,
            "names": [d[0] for d in DESC_CHANNELS], "kept_levels": kept_L,
            "kept_slopes": kept_S}


def transition_cost_matrix(D, w_level=W_LEVEL, w_slope=W_SLOPE):
    """
    C[a, b] = cost of going from the EXIT of a to the ENTRY of b:
        weighted mean, over channels used on both sides, of
        w_level*|Lout_a - Lin_b| + w_slope*|Sout_a - Sin_b|
    Every term is in [0,1], so C is in [0,1] (fixed scale across corpora and
    Continuity settings). Not symmetric. Diagonal = NaN. If no channel varies
    (all constant within resolution) every cost is 0: no evidence of change.
    """
    dL = np.abs(D["Lout"][:, None, :] - D["Lin"][None, :, :])
    dS = np.abs(D["Sout"][:, None, :] - D["Sin"][None, :, :])
    num = w_level * np.nansum(dL, axis=2) + w_slope * np.nansum(dS, axis=2)
    den = w_level * np.isfinite(dL).sum(axis=2) + w_slope * np.isfinite(dS).sum(axis=2)
    Cm = np.where(den > 0, num / np.maximum(den, 1e-12), 0.0)
    np.fill_diagonal(Cm, np.nan)
    return Cm


def asymmetry_index(Cm):
    """||C - C^T|| / ||C|| over off-diagonal entries (0 = symmetric)."""
    M = np.nan_to_num(Cm)
    den = np.linalg.norm(M)
    return float(np.linalg.norm(M - M.T) / den) if den > 0 else 0.0


def syntax_order(Cm, events, continuity):
    """
    Deterministic directional traversal.
    Start: the chronologically first event (lowest event_id).
    Each step: among the events still available, the target is the
    q-quantile of the costs from the current event to them,
    q = 1 - continuity/100 (100 -> lowest cost, 0 -> highest). The event whose
    cost is closest to that target is chosen; ties -> lowest event_id.
    The achieved behaviour is reported, not adjusted.
    """
    N = len(events)
    q = min(1.0, max(0.0, 1.0 - float(continuity) / 100.0))
    ids = [events[i]["event_id"] for i in range(N)]
    cur = int(np.argmin(ids))
    order, remaining, steps = [cur], set(range(N)) - {cur}, []
    while remaining:
        cand = sorted(remaining, key=lambda j: ids[j])
        c = np.array([Cm[cur, j] for j in cand], dtype=np.float64)
        c = np.where(np.isfinite(c), c, np.nanmax(c) if np.isfinite(c).any() else 0.0)
        target = float(np.quantile(c, q))
        k = int(np.argmin(np.abs(c - target)))
        rank = float((c < c[k]).sum()) / max(len(c) - 1, 1)
        steps.append({"cost": float(c[k]), "target": target, "rank": rank,
                      "n_avail": len(c)})
        cur = cand[k]
        order.append(cur)
        remaining.remove(cur)
    return order, steps


def costs_along(order, Cm):
    """Transition cost into each position (NaN for the first)."""
    out = [np.nan]
    for a, b in zip(order[:-1], order[1:]):
        out.append(float(Cm[a, b]))
    return out


def _make_row(new_index, i, events, labels, morphology_scores, cluster_dist):
    ev = events[i]
    cid = int(labels[i])
    return {
        "new_index":                new_index,
        "orig_event_id":            ev["event_id"],
        "orig_start_time_s":        ev["start_time_s"],
        "orig_end_time_s":          ev["end_time_s"],
        "cluster_id":               cid,
        "cluster_morphology_score": float(morphology_scores[cid]),
        "cluster_distance":         float(cluster_dist[i]),
        "transition_cost":          np.nan,
        "transition_target":        np.nan,
    }


def _cluster_buckets(N, labels, events, k):
    """Returns dict cid → [event indices] sorted chronologically."""
    buckets = {cid: [] for cid in range(k)}
    for i in range(N):
        buckets[int(labels[i])].append(i)
    for cid in buckets:
        buckets[cid].sort(key=lambda i: events[i]["event_id"])
    return buckets


def _temporal_braid_order(N):
    """0, N-1, 1, N-2, ...; deterministic fallback for degenerate spaces."""
    out = []
    lo, hi = 0, N - 1
    while lo <= hi:
        out.append(lo)
        if hi != lo:
            out.append(hi)
        lo += 1
        hi -= 1
    return out


def _temporal_phase_order(N):
    """Two explicit temporal phases: even-indexed events, then odd-indexed."""
    return list(range(0, N, 2)) + list(range(1, N, 2))


def _center_out_order(N):
    """Chronological center, then alternately spread left/right."""
    if N <= 0:
        return []
    c = (N - 1) // 2
    out = [c]
    step = 1
    while len(out) < N:
        r = c + step
        l = c - step
        if r < N:
            out.append(r)
        if l >= 0 and len(out) < N:
            out.append(l)
        step += 1
    return out


def build_plan(events, labels, morphology_scores, embeddings, form="sorted",
               event_morphology=None, Cm=None, continuity=75.0):
    """
    Build one of five compositional traversals.

    Forms 1-3 use the continuous per-event morphology score (which includes the
    engine's activation-entropy proxy); walk uses the engine's embeddings;
    syntax uses only the descriptor transition matrix Cm. Clusters are
    descriptive annotations in every form.

    sorted — continuous morphology low -> high.
    braid  — braid low/high morphology extremes.
    phase  — stable half first in time, richer half second in reverse time.
    walk   — nearest-neighbour walk on unit embeddings; if embedding geometry is
             degenerate, an explicit center-out temporal fallback is used.
             (v1.2.4: walk is no longer replaced when it equals sorted.)
    syntax — directional exit->entry descriptor cost; at each step the target
             is the (1 - continuity/100) quantile of the costs to the events
             still available; starts from the chronologically first event.
    """
    N = len(events)
    k = len(morphology_scores)
    E = l2_normalize(np.asarray(embeddings, dtype=np.float64))
    cluster_dist = _cluster_distances(E, labels, k)

    if event_morphology is None or len(event_morphology) != N:
        event_morphology = np.zeros(N, dtype=np.float64)
    M = np.asarray(event_morphology, dtype=np.float64)
    morph_span = float(np.ptp(M)) if N else 0.0
    morph_degenerate = morph_span < 1e-10

    # Rank by event morphology, not only cluster identity.
    ranked = sorted(range(N), key=lambda i: (float(M[i]), events[i]["event_id"]))

    sorted_order = ranked if not morph_degenerate else list(range(N))

    if not morph_degenerate:
        # Weave the two acoustic extremes toward the middle.
        braid_order = []
        lo, hi = 0, N - 1
        while lo <= hi:
            braid_order.append(ranked[lo])
            if hi != lo:
                braid_order.append(ranked[hi])
            lo += 1
            hi -= 1

        half = max(1, N // 2)
        stable = set(ranked[:half])
        rich = set(ranked[half:])
        # Preserve source-time continuity inside the stable phase, then make the
        # richer phase move backward through source time for a clearly different
        # dramaturgical gesture.
        phase_order = sorted(stable, key=lambda i: events[i]["event_id"])
        phase_order += sorted(rich, key=lambda i: events[i]["event_id"], reverse=True)
    else:
        braid_order = _temporal_braid_order(N)
        phase_order = _temporal_phase_order(N)
        print("  [form] WARNING: event morphology is degenerate; "
              "braid/phase use explicit temporal fallbacks.", file=sys.stderr)

    # Learned nearest-neighbour walk. Detect a geometry with no usable pairwise
    # contrast rather than silently returning 1->2->3... for every form.
    if N <= 1:
        walk_order = list(range(N))
        emb_degenerate = True
    else:
        D = np.linalg.norm(E[:, None, :] - E[None, :, :], axis=2)
        emb_span = float(np.max(D))
        emb_degenerate = emb_span < 1e-8
        if not emb_degenerate:
            current = int(np.argmin(D.mean(axis=1)))
            remaining = set(range(N))
            remaining.remove(current)
            walk_order = [current]
            while remaining:
                rem_list = sorted(remaining)
                dists = D[current, rem_list]
                nearest = rem_list[int(np.argmin(dists))]
                remaining.remove(nearest)
                walk_order.append(nearest)
                current = nearest
        else:
            walk_order = _center_out_order(N)
            print("  [form] WARNING: embedding geometry is degenerate; "
                  "walk uses center-out temporal fallback.", file=sys.stderr)

    orders = {
        "sorted": sorted_order,
        "braid": braid_order,
        "phase": phase_order,
        "walk": walk_order,
    }
    steps = None
    if Cm is not None:
        orders["syntax"], steps = syntax_order(Cm, events, continuity)
    if form not in orders:
        raise ValueError(f"Unknown form: {form!r}. Choose: sorted braid phase walk syntax")
    order = orders[form]

    # v1.2.4: if two forms yield the same montage, that is a legitimate result of
    # the analysis. Report it; do not substitute a different traversal.
    names = list(orders)
    same = [f"{a}={b}" for ia, a in enumerate(names) for b in names[ia + 1:]
            if orders[a] == orders[b]]
    if same:
        print(f"  [form] NOTE: identical montage orders for {', '.join(same)} "
              f"(reported, not altered)", file=sys.stderr)

    rows = []
    for i in order:
        rows.append(_make_row(len(rows), i, events, labels,
                              morphology_scores, cluster_dist))
    if Cm is not None:
        tc = costs_along(order, Cm)
        for r, c in zip(rows, tc):
            r["transition_cost"] = c
            r["transition_target"] = np.nan
        if form == "syntax" and steps:
            for r, st in zip(rows[1:], steps):
                r["transition_target"] = st["target"]
            dev = np.array([abs(st["cost"] - st["target"]) for st in steps])
            rk = np.array([st["rank"] for st in steps])
            forced = sum(1 for st in steps if st["n_avail"] == 1)
            print(f"  [syntax] continuity={continuity:g}  target quantile per step="
                  f"{1 - continuity / 100.0:.2f}  mean|cost-target|={dev.mean():.4f}  "
                  f"mean achieved rank={rk.mean():.2f}  forced last steps={forced}",
                  file=sys.stderr)
            print("  [syntax] step costs:   " + " ".join(f"{st['cost']:.2f}" for st in steps),
                  file=sys.stderr)
            print("  [syntax] step targets: " + " ".join(f"{st['target']:.2f}" for st in steps),
                  file=sys.stderr)
        fin = [c for c in tc if np.isfinite(c)]
        if fin:
            print(f"  [{form}] mean transition cost={np.mean(fin):.4f}", file=sys.stderr)

    id_seq = [str(r["orig_event_id"]) for r in rows]
    cid_seq = [f"C{r['cluster_id']}" for r in rows]
    signature = ",".join(id_seq)
    print(f"  [{form}] traversal: {' -> '.join(id_seq)}", file=sys.stderr)
    print(f"  [{form}] clusters:  {' -> '.join(cid_seq)}", file=sys.stderr)
    print(f"  [{form}] order_signature: {signature}", file=sys.stderr)
    print(f"  [{form}] morphology_span={morph_span:.6g}  "
          f"embedding_degenerate={emb_degenerate}", file=sys.stderr)
    return rows

def write_plan(rows, path):
    fields = ["new_index", "orig_event_id", "orig_start_time_s", "orig_end_time_s",
              "cluster_id", "cluster_morphology_score", "cluster_distance",
              "transition_cost", "transition_target"]

    def fmt(v):
        if isinstance(v, float):
            return f"{v:.6f}" if math.isfinite(v) else "NA"
        return v
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        for r in rows:
            w.writerow({k: fmt(r[k]) for k in fields})



def main():
    import argparse
    ap = argparse.ArgumentParser(description="CNN event recomposition engine v1.3.1")
    ap.add_argument("input_csv",  help="input_events.csv from Praat")
    ap.add_argument("output_csv", help="output_plan.csv to write")
    ap.add_argument("--form", default="sorted",
                    choices=["sorted", "braid", "phase", "walk", "syntax"],
                    help=("Compositional form: sorted=event morphology low->high, "
                          "braid=low/high extremes interleaved, phase=stable half "
                          "forward then rich half backward, "
                          "walk=nearest-neighbour unit-embedding traversal, "
                          "syntax=directional exit->entry descriptor cost"))
    ap.add_argument("--engine", default="trained",
                    choices=["acoustic", "untrained", "trained"],
                    help="representation for clustering/walk (syntax does not use it)")
    ap.add_argument("--continuity", type=float, default=75.0,
                    help="syntax: 100 = lowest transition cost, 0 = highest")
    ap.add_argument("--frame-step", type=float, default=0.01,
                    help="analysis frame step in seconds (from Praat)")
    args = ap.parse_args()

    print(f"[recomposer] v1.3.1 | Form: {args.form} | Engine: {args.engine}"
          f" | Continuity: {args.continuity:g}", file=sys.stderr)
    print(f"[recomposer] Loading events from: {args.input_csv}", file=sys.stderr)
    try:
        events = load_events(args.input_csv)
    except Exception as e:
        print(f"[recomposer] ERROR reading events: {e}", file=sys.stderr)
        sys.exit(1)

    N = len(events)
    print(f"[recomposer] {N} events loaded", file=sys.stderr)
    if N == 0:
        print("[recomposer] ERROR: no events in input CSV", file=sys.stderr)
        sys.exit(1)

    fill_missing(events)
    X_raw = build_feature_tensor(events)
    X_norm, _med, _sc = robust_normalize(X_raw)

    # ── representation engine ────────────────────────────────────────────
    cnn = NumpyCNN()
    if args.engine == "trained":
        engine_used = "acoustic"
        if N >= 4:
            print("[recomposer] Training CNN (symmetric contrastive, NumPy)...",
                  file=sys.stderr)
            train_contrastive(cnn, X_norm, epochs=EPOCHS, lr=LR, verbose=True)
            if getattr(cnn, "training_valid", True):
                engine_used = "cnn"
        if engine_used != "cnn":
            print("[recomposer] trained CNN unavailable (fewer than 4 events or "
                  "diverged) -> acoustic engine", file=sys.stderr)
    elif args.engine == "untrained":
        engine_used = "untrained"
    else:
        engine_used = "acoustic"
    print(f"[recomposer] ENGINE={engine_used}", file=sys.stderr)

    embed = make_embedder(engine_used, cnn)
    embeddings = embed(X_norm)
    E_unit = l2_normalize(embeddings)
    floor, med_d, _ = augmentation_noise_floor(embed, X_norm)
    print(f"[recomposer] augmentation floor ({engine_used}, held-out seed): "
          f"p{SEP_PERCENTILE:g}={floor:.4f} median={med_d:.4f}", file=sys.stderr)
    labels, k, _rep = choose_clusters(E_unit, floor)
    print(f"[recomposer] Clusters k={k}", file=sys.stderr)

    use_acts = engine_used in ("cnn", "untrained")
    event_morph_scores, _event_morph_proxies = compute_event_morphology_scores(
        cnn, X_norm, X_raw, events, use_cnn=use_acts)
    morph_scores, morph_proxies = compute_morphology_scores(
        cnn, X_norm, labels, k, X_raw, events, use_cnn=use_acts)
    print(f"[recomposer] Event morphology span: "
          f"{float(np.ptp(event_morph_scores)):.6g}", file=sys.stderr)
    for cid in range(k):
        n_ev = int((labels == cid).sum())
        print(f"  cluster {cid}: {n_ev} events  score={morph_scores[cid]:.4f}",
              file=sys.stderr)

    # ── syntax layer: descriptors only, independent of the engine ─────────
    D = edge_descriptors(events, args.frame_step, log=True)
    Cm = transition_cost_matrix(D)
    asym = asymmetry_index(Cm)
    off = Cm[np.isfinite(Cm)]
    print(f"[recomposer] transition cost (descriptor exit->entry, engine-independent): "
          f"range {off.min():.3f}..{off.max():.3f}  asymmetry={asym:.3f}"
          if off.size else "[recomposer] transition cost: undefined", file=sys.stderr)

    rows = build_plan(events, labels, morph_scores, embeddings, form=args.form,
                      event_morphology=event_morph_scores, Cm=Cm,
                      continuity=args.continuity)
    write_plan(rows, args.output_csv)
    print(f"[recomposer] SUMMARY engine={engine_used} requested={args.engine} "
          f"k={k} floor={floor:.4f} asym={asym:.3f} continuity={args.continuity:g}",
          file=sys.stderr)
    print(f"[recomposer] Written {len(rows)} rows -> {args.output_csv}",
          file=sys.stderr)
    print("[recomposer] Done.", file=sys.stderr)


if __name__ == "__main__":
    main()
