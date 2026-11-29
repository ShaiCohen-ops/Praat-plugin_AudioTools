"""
latent_relocation.py — Online Latent-Event Relocation v1.7
(Deep Thermodynamic Recomposition)

Part of Praat AudioTools plugin
Author: Shai Cohen, Department of Music, Bar-Ilan University

Usage (called by Praat, not directly):
    python latent_relocation.py input.wav events.csv output.wav
        stats.txt learning_steps latent_size relocation_intensity
        stability_bias novelty_bias preserve_duration seed
        [reconstruction_mode onset_sensitivity protect_release]

Architecture:
    Stage 1 — Load audio + event table from Praat
    Stage 2 — Extract fixed-size log-mel patches per event
    Stage 3 — Train lightweight autoencoder on-the-fly (numpy only)
    Stage 4 — Encode events → latent vectors → thermodynamic fields
    Stage 5 — Regime assignment + event relocation
    Stage 6 — Latent-guided spectral-event layers / musical overlap-add
    Stage 7 — Output + report

No external model downloads. No internet. No PyTorch/TensorFlow.
Autoencoder is pure numpy with manual backprop + Adam optimizer.
"""

import sys
import os
import math

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------
REGIME_CRYSTAL = 0
REGIME_FLUID = 1
REGIME_GAS = 2
REGIME_PLASMA = 3
REGIME_NAMES = ["Crystal", "Fluid", "Gas", "Plasma"]

N_MELS = 40
MEL_FRAMES = 32        # fixed temporal frames per event patch
XFADE_SEC = 0.008


def check_dependencies():
    """Verify required packages are installed."""
    missing = []
    for pkg in ["numpy", "soundfile", "scipy"]:
        try:
            __import__(pkg)
        except ImportError:
            missing.append(pkg)
    if missing:
        print("ERROR: Missing packages: " + ", ".join(missing),
              file=sys.stderr)
        print("Install with:  pip install " + " ".join(missing),
              file=sys.stderr)
        sys.exit(1)


# ═══════════════════════════════════════════════════════════════════════════
# Stage 1 — Load Event Table
# ═══════════════════════════════════════════════════════════════════════════

def load_event_table(csv_path):
    """
    Load Praat-exported event table. Expected columns:
    start_time, end_time, pitch_median, pitch_stability,
    intensity_mean, attack_slope, hnr_mean
    """
    import numpy as np

    events = []
    with open(csv_path, "r") as f:
        header = f.readline().strip().split(",")
        header = [h.strip() for h in header]
        for line in f:
            vals = line.strip().split(",")
            if len(vals) != len(header):
                continue
            row = {}
            for h, v in zip(header, vals):
                try:
                    row[h] = float(v)
                except ValueError:
                    row[h] = 0.0
            events.append(row)
    return events


# ═══════════════════════════════════════════════════════════════════════════
# Stage 2 — Log-Mel Patch Extraction
# ═══════════════════════════════════════════════════════════════════════════

def build_mel_filterbank(sr, n_fft, n_mels):
    """Build a mel-scale filterbank matrix (n_mels × n_fft//2+1)."""
    import numpy as np

    def hz_to_mel(hz):
        return 2595.0 * np.log10(1.0 + hz / 700.0)

    def mel_to_hz(mel):
        return 700.0 * (10.0 ** (mel / 2595.0) - 1.0)

    n_bins = n_fft // 2 + 1
    low_mel = hz_to_mel(20)
    high_mel = hz_to_mel(sr / 2)
    mel_points = np.linspace(low_mel, high_mel, n_mels + 2)
    hz_points = mel_to_hz(mel_points)
    bin_points = np.floor((n_fft + 1) * hz_points / sr).astype(int)
    bin_points = np.clip(bin_points, 0, n_bins - 1)

    filterbank = np.zeros((n_mels, n_bins))
    for m in range(1, n_mels + 1):
        f_left = bin_points[m - 1]
        f_center = bin_points[m]
        f_right = bin_points[m + 1]

        for k in range(f_left, f_center):
            if f_center > f_left:
                filterbank[m - 1, k] = (k - f_left) / (f_center - f_left)
        for k in range(f_center, f_right):
            if f_right > f_center:
                filterbank[m - 1, k] = (f_right - k) / (f_right - f_center)

    return filterbank


def extract_mel_patches(audio_mono, sr, events, max_patch_seconds=None):
    """
    For each event, compute a log-mel spectrogram and resize to
    (N_MELS × MEL_FRAMES) via padding or truncation.
    Returns array of shape (n_events, N_MELS * MEL_FRAMES).
    """
    import numpy as np

    n_fft = 1024
    hop = 256
    window = np.hanning(n_fft)
    mel_fb = build_mel_filterbank(sr, n_fft, N_MELS)

    patches = []
    n_samples = len(audio_mono)

    for ev in events:
        s = int(ev["start_time"] * sr)
        e = int(ev["end_time"] * sr)
        if max_patch_seconds is not None:
            e = min(e, s + int(max_patch_seconds * sr))
        s = max(0, min(s, n_samples))
        e = max(s + 1, min(e, n_samples))

        segment = audio_mono[s:e]

        # STFT
        n_frames = max(1, (len(segment) - n_fft) // hop + 1)
        mel_spec = np.zeros((N_MELS, n_frames))

        for fi in range(n_frames):
            start = fi * hop
            end = start + n_fft
            if end > len(segment):
                frame = np.zeros(n_fft)
                frame[:len(segment) - start] = segment[start:]
            else:
                frame = segment[start:end]
            frame = frame * window[:len(frame)] if len(frame) == n_fft else np.zeros(n_fft)
            spec = np.abs(np.fft.rfft(frame)) ** 2
            mel_energy = mel_fb.dot(spec)
            mel_spec[:, fi] = np.log(mel_energy + 1e-10)

        # Resize to fixed MEL_FRAMES
        if n_frames >= MEL_FRAMES:
            # Truncate (take center)
            offset = (n_frames - MEL_FRAMES) // 2
            patch = mel_spec[:, offset:offset + MEL_FRAMES]
        else:
            # Pad with edge values
            patch = np.zeros((N_MELS, MEL_FRAMES))
            offset = (MEL_FRAMES - n_frames) // 2
            patch[:, offset:offset + n_frames] = mel_spec
            # Mirror-pad edges
            for pi in range(offset):
                patch[:, pi] = mel_spec[:, 0]
            for pi in range(offset + n_frames, MEL_FRAMES):
                patch[:, pi] = mel_spec[:, -1]

        patches.append(patch.flatten())

    return np.array(patches, dtype=np.float64)


# ═══════════════════════════════════════════════════════════════════════════
# Stage 3 — Numpy Autoencoder (no PyTorch/TF)
# ═══════════════════════════════════════════════════════════════════════════

class NumpyAutoencoder(object):
    """
    Simple MLP autoencoder with:
    - Encoder: input → hidden → latent
    - Decoder: latent → hidden → output
    - Leaky-ReLU hidden activations; linear decoder output (for MSE)
    - Denoising: corrupt input with Gaussian noise
    - L2 regularization
    - Adam optimizer

    All pure numpy — no external ML framework needed.
    """

    def __init__(self, input_dim, hidden_dim, latent_dim, seed=42):
        import numpy as np

        self.rng = np.random.RandomState(seed)
        self.input_dim = input_dim
        self.hidden_dim = hidden_dim
        self.latent_dim = latent_dim

        # Xavier initialization
        scale_eh = np.sqrt(2.0 / (input_dim + hidden_dim))
        scale_hl = np.sqrt(2.0 / (hidden_dim + latent_dim))
        scale_lh = np.sqrt(2.0 / (latent_dim + hidden_dim))
        scale_ho = np.sqrt(2.0 / (hidden_dim + input_dim))

        # Encoder weights
        self.W1 = self.rng.randn(input_dim, hidden_dim) * scale_eh
        self.b1 = np.zeros(hidden_dim)
        self.W2 = self.rng.randn(hidden_dim, latent_dim) * scale_hl
        self.b2 = np.zeros(latent_dim)

        # Decoder weights
        self.W3 = self.rng.randn(latent_dim, hidden_dim) * scale_lh
        self.b3 = np.zeros(hidden_dim)
        self.W4 = self.rng.randn(hidden_dim, input_dim) * scale_ho
        self.b4 = np.zeros(input_dim)

        # Adam state
        self._init_adam()

    def _init_adam(self):
        """Initialize Adam optimizer moment estimates."""
        import numpy as np
        self.t = 0
        self.params = [self.W1, self.b1, self.W2, self.b2,
                       self.W3, self.b3, self.W4, self.b4]
        self.m = [np.zeros_like(p) for p in self.params]
        self.v = [np.zeros_like(p) for p in self.params]

    def _leaky_relu(self, x, alpha=0.01):
        import numpy as np
        return np.where(x > 0, x, alpha * x)

    def _leaky_relu_grad(self, x, alpha=0.01):
        import numpy as np
        return np.where(x > 0, 1.0, alpha)

    def encode(self, X):
        """Encode X → latent Z. X shape: (batch, input_dim)."""
        import numpy as np
        self._h1_pre = X.dot(self.W1) + self.b1
        self._h1 = self._leaky_relu(self._h1_pre)
        Z = self._h1.dot(self.W2) + self.b2
        return Z

    def decode(self, Z):
        """Decode Z → reconstruction. Z shape: (batch, latent_dim)."""
        import numpy as np
        self._h2_pre = Z.dot(self.W3) + self.b3
        self._h2 = self._leaky_relu(self._h2_pre)
        out = self._h2.dot(self.W4) + self.b4
        return out

    def forward(self, X):
        """Full forward pass: X → Z → reconstruction."""
        Z = self.encode(X)
        self._Z = Z
        recon = self.decode(Z)
        return recon

    def train_step(self, X, lr=0.001, noise_std=0.1, l2_reg=1e-4):
        """
        One training step with denoising + L2 regularization.
        Returns MSE loss.
        """
        import numpy as np

        batch = X.shape[0]

        # Denoising: add noise to input
        X_noisy = X + noise_std * self.rng.randn(*X.shape)

        # Forward
        recon = self.forward(X_noisy)

        # MSE loss against clean target
        diff = recon - X
        loss = np.mean(diff ** 2)

        # Backward: dL/d(recon) = 2 * diff / N
        d_out = 2.0 * diff / (batch * self.input_dim)

        # Decoder backward
        dW4 = self._h2.T.dot(d_out)
        db4 = np.sum(d_out, axis=0)

        d_h2 = d_out.dot(self.W4.T)
        d_h2 *= self._leaky_relu_grad(self._h2_pre)

        dW3 = self._Z.T.dot(d_h2)
        db3 = np.sum(d_h2, axis=0)

        d_Z = d_h2.dot(self.W3.T)

        # Encoder backward
        dW2 = self._h1.T.dot(d_Z)
        db2 = np.sum(d_Z, axis=0)

        d_h1 = d_Z.dot(self.W2.T)
        d_h1 *= self._leaky_relu_grad(self._h1_pre)

        dW1 = X_noisy.T.dot(d_h1)
        db1 = np.sum(d_h1, axis=0)

        # L2 regularization gradients
        grads = [dW1 + l2_reg * self.W1, db1,
                 dW2 + l2_reg * self.W2, db2,
                 dW3 + l2_reg * self.W3, db3,
                 dW4 + l2_reg * self.W4, db4]

        # Adam update
        self.t += 1
        beta1, beta2, eps = 0.9, 0.999, 1e-8
        new_params = []

        for i, (param, grad) in enumerate(zip(self.params, grads)):
            self.m[i] = beta1 * self.m[i] + (1 - beta1) * grad
            self.v[i] = beta2 * self.v[i] + (1 - beta2) * (grad ** 2)
            m_hat = self.m[i] / (1 - beta1 ** self.t)
            v_hat = self.v[i] / (1 - beta2 ** self.t)
            param -= lr * m_hat / (np.sqrt(v_hat) + eps)
            new_params.append(param)

        (self.W1, self.b1, self.W2, self.b2,
         self.W3, self.b3, self.W4, self.b4) = new_params
        self.params = new_params

        return loss

    def reconstruction_errors(self, X):
        """Per-sample MSE reconstruction error."""
        import numpy as np
        recon = self.forward(X)
        return np.mean((recon - X) ** 2, axis=1)


def train_autoencoder(patches, latent_size, n_steps, seed):
    """
    Train autoencoder on event patches.

    Args:
        patches: (n_events, feature_dim) normalized mel patches
        latent_size: bottleneck dimension
        n_steps: training iterations
        seed: for reproducibility

    Returns:
        model: trained NumpyAutoencoder
        losses: list of training losses
    """
    import numpy as np

    n_events, input_dim = patches.shape

    # Hidden dim: geometric mean between input and latent
    hidden_dim = max(latent_size * 2,
                     min(256, int(np.sqrt(input_dim * latent_size))))

    model = NumpyAutoencoder(input_dim, hidden_dim, latent_size, seed)

    # Normalize patches
    mu = np.mean(patches, axis=0)
    sigma = np.std(patches, axis=0) + 1e-8
    X = (patches - mu) / sigma

    # Training
    losses = []
    lr = 0.003
    noise_std = 0.3  # strong denoising to prevent identity copying

    for step in range(n_steps):
        # Decay noise and LR
        current_noise = noise_std * (1.0 - 0.5 * step / n_steps)
        current_lr = lr * (1.0 - 0.3 * step / n_steps)

        loss = model.train_step(X, lr=current_lr,
                                noise_std=current_noise, l2_reg=1e-4)
        losses.append(loss)

    # Store normalization for encoding
    model._norm_mu = mu
    model._norm_sigma = sigma

    return model, losses


# ═══════════════════════════════════════════════════════════════════════════
# Stage 4 — Latent Space → Thermodynamic Fields
# ═══════════════════════════════════════════════════════════════════════════

def compute_latent_fields(model, patches, events, stability_bias,
                          novelty_bias):
    """
    Encode events → latent vectors, then derive thermodynamic fields:

    - latent_temperature: local instability / novelty
      (reconstruction error + distance to neighbors in latent space)
    - latent_affinity: pairwise similarity matrix
    - regimes: Crystal / Fluid / Gas / Plasma from temp + stability

    Returns:
        Z_latent: (n, latent_dim) latent vectors
        temperature: (n,) per-event temperature
        affinity: (n, n) similarity matrix
        regimes: (n,) regime labels
        recon_error: (n,) per-event reconstruction error
    """
    import numpy as np

    # Normalize and encode
    X = (patches - model._norm_mu) / model._norm_sigma
    Z_latent = model.encode(X)
    recon_error = model.reconstruction_errors(X)

    n = len(events)

    # --- Latent temperature ---
    # Component 1: reconstruction error (novelty = hard to reconstruct)
    err_norm = _safe_normalize(recon_error)

    # Component 2: distance to k nearest neighbors in latent space
    from scipy.spatial.distance import cdist
    dists = cdist(Z_latent, Z_latent, metric="euclidean")
    np.fill_diagonal(dists, np.inf)
    k = min(3, n - 1)
    knn_dists = np.zeros(n)
    if k >= 1:
        for i in range(n):
            sorted_d = np.sort(dists[i])
            knn_dists[i] = np.mean(sorted_d[:k])
    # n <= 1: no neighbors exist, so knn_dists stays zeros. (Without this
    # guard, sorted_d[:0] is empty and np.mean([]) is NaN, which would
    # poison temperature and the mean_temperature stat.)
    knn_norm = _safe_normalize(knn_dists)

    # Component 3: Praat stability metrics (inverted = instability)
    pitch_stab = np.array([ev.get("pitch_stability", 0.5) for ev in events])
    instability = 1.0 - np.clip(pitch_stab, 0, 1)

    # Weighted temperature
    # Temperature = latent novelty/isolation + a fixed pitch-instability
    # contribution. Decoupled from stability_bias (v1.4): previously
    # stability_bias re-weighted this blend, which made "more stable"
    # paradoxically route unstable events into the high-displacement
    # regimes. stability_bias now acts ONLY as an anchor in relocate_events,
    # so its relationship to the result is monotonic.
    temperature = 0.4 * err_norm + 0.4 * knn_norm + 0.2 * instability
    temperature = np.clip(temperature, 0, 1)

    # --- Affinity matrix ---
    # Gaussian kernel on latent distances
    finite_d = dists[dists < np.inf]
    sigma = (np.median(finite_d) if finite_d.size > 0 else 1.0) + 1e-6
    affinity = np.exp(-dists ** 2 / (2 * sigma ** 2))
    np.fill_diagonal(affinity, 1.0)

    # --- Regime assignment ---
    regimes = _assign_regimes(temperature, pitch_stab)

    return Z_latent, temperature, affinity, regimes, recon_error


def _safe_normalize(x):
    """Normalize to [0, 1]."""
    import numpy as np
    mn, mx = np.min(x), np.max(x)
    if mx - mn < 1e-12:
        return np.zeros_like(x)
    return (x - mn) / (mx - mn)


def _assign_regimes(temperature, pitch_stability):
    """
    Assign thermodynamic regimes from temperature + stability.
    Crystal: low temp, high stability
    Fluid: moderate temp
    Gas: high temp, some stability
    Plasma: very high temp, low stability
    """
    import numpy as np

    n = len(temperature)
    regimes = np.zeros(n, dtype=int)

    for i in range(n):
        t = temperature[i]
        s = pitch_stability[i] if i < len(pitch_stability) else 0.5

        # Combined score
        score = t * 0.7 + (1.0 - s) * 0.3

        if score < 0.25:
            regimes[i] = REGIME_CRYSTAL
        elif score < 0.50:
            regimes[i] = REGIME_FLUID
        elif score < 0.75:
            regimes[i] = REGIME_GAS
        else:
            regimes[i] = REGIME_PLASMA

    return regimes


# ═══════════════════════════════════════════════════════════════════════════
# Stage 5 — Event Relocation
# ═══════════════════════════════════════════════════════════════════════════

def relocate_events(events, Z_latent, temperature, affinity, regimes,
                    recon_error, relocation_intensity, stability_bias,
                    novelty_bias):
    """
    Latent Thermodynamic Relocation:

    For each event, compute a displacement score based on:
    - Regime-specific rules
    - Latent affinity (similar events attract)
    - Temperature (hot events scatter, cold events anchor)
    - Reconstruction error (true novelty for pivot decisions)

    Parameter semantics (v1.4 - made intuitive and monotonic):
    - relocation_intensity: smooth morph from the original order (0) to the
      fully-relocated order (1). No cliff: each event's sort position is
      interpolated between its original rank and its relocated rank.
    - stability_bias: pure anchoring. Higher -> less movement (events are
      pulled back toward their original rank). Monotonic.
    - novelty_bias: pushes the most novel events to evenly-spaced structural
      positions, with a blend that reaches full strength at 1.0.

    Returns: new ordering as list of event indices.
    """
    import numpy as np

    n = len(events)
    if n <= 1:
        return list(range(n))

    intensity = relocation_intensity
    mean_temp = float(np.mean(temperature))
    novelty = _safe_normalize(recon_error)

    # --- Step 1: full-strength relocated TARGET per event (regime character) ---
    # These are not scaled by intensity; they define WHERE each event wants to
    # go at maximum relocation. Magnitudes differ by regime so that Crystal
    # barely moves while Gas/Plasma can travel across the whole timeline.
    full = np.zeros(n)
    for i in range(n):
        regime = regimes[i]
        temp = temperature[i]
        pos = float(i)

        if regime == REGIME_CRYSTAL:
            most_similar = int(np.argmax(affinity[i]))
            full[i] = pos + (0.15 * (most_similar - i) if most_similar != i else 0.0)

        elif regime == REGIME_FLUID:
            direction = -1.0 if temp > mean_temp else 1.0
            full[i] = pos + temp * direction * (n * 0.25)

        elif regime == REGIME_GAS:
            sim_weights = affinity[i].copy()
            sim_weights[i] = 0
            if np.sum(sim_weights) > 0:
                center = np.average(np.arange(n), weights=sim_weights)
                direction = np.sign(pos - center)
                if direction == 0:
                    direction = 1.0
            else:
                direction = 1.0
            full[i] = pos + temp * direction * (n * 0.5)

        else:  # REGIME_PLASMA
            if novelty[i] > 0.7:
                # Very novel -> driven to a far structural extreme
                full[i] = (n - 1) if i < n // 2 else 0.0
            else:
                full[i] = pos + temp * (n * 0.5) * np.sin(i * 2.3 + temp * 5.7)

    # Convert full-strength targets into a relocated RANK (a permutation):
    # reloc_rank[i] = the position event i would occupy at full relocation.
    reloc_rank = np.empty(n, dtype=float)
    reloc_rank[np.argsort(full, kind="stable")] = np.arange(n)

    orig_rank = np.arange(n, dtype=float)

    # --- Step 2: smooth intensity morph (rank space, no cliff) ---
    # At intensity 0 the key is the original rank (identity order); at 1 it is
    # the relocated rank. Interpolating ranks makes crossings accumulate
    # gradually as intensity rises, instead of all at once past a threshold.
    key = (1.0 - intensity) * orig_rank + intensity * reloc_rank

    # --- Step 3: stability anchoring (monotonic: higher bias = less movement) ---
    # Pull each key back toward its original rank. Every event is anchored at
    # least a little; stable (high pitch_stability) events resist more.
    for i in range(n):
        ps = float(events[i].get("pitch_stability", 0.5))
        ps = min(1.0, max(0.0, ps))
        anchor = stability_bias * (0.4 + 0.6 * ps)
        key[i] = (1.0 - anchor) * key[i] + anchor * orig_rank[i]

    # --- Step 4: novelty pivoting (now has teeth) ---
    # Force the most novel events toward evenly-spaced structural slots. Gated
    # by intensity so that intensity = 0 always yields the original order; at
    # full intensity the strength reaches novelty_bias.
    nov_strength = novelty_bias * intensity
    if nov_strength > 0.02:
        top_k = max(1, int(round(n * 0.25)))
        top_indices = np.argsort(novelty)[-top_k:]
        structural = np.linspace(0, n - 1, top_k)
        for pi, idx in enumerate(sorted(top_indices)):
            key[idx] = (1.0 - nov_strength) * key[idx] + nov_strength * structural[pi]

    # --- Final order: sort events by their morphed key (always a permutation) ---
    order = list(np.argsort(key, kind="stable"))

    return order


# ---------------------------------------------------------------------------
# v1.6: attack-aware segmentation and overlap-add at pre-attack boundaries.
# An acoustic recording is not a collection of isolated stems. This mode
# reduces audible slicing; it does NOT perform source separation.
# ---------------------------------------------------------------------------

def detect_musical_events(audio, sr, sensitivity=0.5):
    """Detect musically significant attacks, not peaks in note sustain.

    Use positive log-spectral flux and positive RMS growth. A prominence
    threshold suppresses tiny beating peaks during the reverberant tail.
    Events are onset-to-onset, with the final release kept as one event.
    """
    import numpy as np
    from scipy.signal import stft, find_peaks
    from scipy.ndimage import gaussian_filter1d

    if audio.ndim > 1:
        # Preserve onsets in anti-phase / wide stereo signals.
        ch_energy = np.mean(audio.astype(np.float64) ** 2, axis=0)
        mono = audio[:, int(np.argmax(ch_energy))]
    else:
        mono = audio
    mono = mono.astype(np.float32, copy=False)
    n_samples = len(mono)
    duration = n_samples / sr
    if duration <= 0.06:
        return [{"start_time": 0.0, "end_time": duration,
                 "pitch_stability": 0.5}], [0.0]

    n_fft = 2048
    hop = 512 if sr >= 22050 else 256
    freqs, times, spec = stft(mono, fs=sr, nperseg=n_fft,
                              noverlap=n_fft-hop, boundary="zeros")
    magnitude = np.abs(spec)
    band = (freqs > 100) & (freqs < min(6000, sr * 0.47))
    if not np.any(band):
        band = freqs > 20
    logmag = np.log1p(magnitude[band] * 150.0)
    positive = np.maximum(np.diff(logmag, axis=1, prepend=logmag[:, :1]), 0)
    flux = gaussian_filter1d(positive.mean(axis=0), 1.3)
    rms = gaussian_filter1d(np.sqrt(np.mean(magnitude ** 2, axis=0)), 1.3)
    log_rms = np.log(rms + 1e-6)
    rise = gaussian_filter1d(np.maximum(np.diff(log_rms, prepend=log_rms[:1]), 0), 1.3)
    # This weighted detector is intentionally independent of the autoencoder.
    flux_max = max(float(np.max(flux)), 1e-10)
    rise_max = max(float(np.max(rise)), 1e-10)
    score = .72 * flux / flux_max + .28 * rise / rise_max
    max_score = max(float(np.max(score)), 1e-10)

    sensitivity = float(np.clip(sensitivity, 0.0, 1.0))
    prominence = (.34 - .26 * sensitivity) * max_score
    min_gap = 0.22
    peaks, props = find_peaks(score,
                              distance=max(1, int(min_gap * sr / hop)),
                              prominence=prominence)
    rms_gate = max(float(np.max(rms)) * (.12 - .07 * sensitivity), 1e-8)
    onset_times = [0.0]
    for idx in peaks:
        candidate = float(times[idx])
        if candidate < .22 or candidate > duration - .12:
            continue
        if rms[idx] < rms_gate:
            continue
        # Shift from maximum spectral rise to the leading edge of attack.
        candidate = max(.0, candidate - .015)
        if candidate - onset_times[-1] >= min_gap:
            onset_times.append(candidate)

    events = []
    for i, start in enumerate(onset_times):
        end = onset_times[i+1] if i+1 < len(onset_times) else duration
        analysis_end = min(end, start + .65)
        # Stability here is a *spectral* surrogate for the old pitch-stability
        # field (which was measured across arbitrary intensity-peak slices).
        frame_idx = np.where((times > start + .05) & (times < analysis_end))[0]
        if len(frame_idx) >= 3:
            v = logmag[:, frame_idx].astype(np.float64)
            v /= np.maximum(np.linalg.norm(v, axis=0, keepdims=True), 1e-9)
            consistency = np.sum(v[:, 1:] * v[:, :-1], axis=0)
            stability = float(np.clip(np.median(consistency), 0, 1))
        else:
            stability = 0.5
        events.append({"start_time": start, "end_time": end,
                       "pitch_stability": stability,
                       "pitch_median": 0.0,
                       "intensity_mean": 0.0,
                       "attack_slope": 0.0, "hnr_mean": 0.0})
    return events, onset_times


def musical_core_boundaries(events, sr, original_length, preroll=.09):
    """Put each splice in the release *before* the next detected attack."""
    import numpy as np
    pre = int(round(preroll * sr))
    boundaries = [0]
    for ev in events[1:]:
        b = int(round(ev["start_time"] * sr)) - pre
        boundaries.append(int(np.clip(b, boundaries[-1]+1, original_length-1)))
    boundaries.append(original_length)
    return boundaries


def reconstruct_musical(audio, order, sr, core_bounds, preserve_duration=True):
    """Overlap-add reordered event cores with complementary raised-cosine fades.

    Each event includes context from BOTH sides of its core. Fades straddle
    a point 90 ms BEFORE the attack, so the new attack itself is not faded.
    Overlaps do not consume timeline duration: total samples are conserved.
    When the permutation is identity, return a bit-exact copy of the input.
    """
    import numpy as np
    n = len(order)
    if n <= 1 or all(i == item for i, item in enumerate(order)):
        return audio.copy()
    original_length = len(audio)
    widths = np.diff(np.asarray(core_bounds, dtype=int))
    if np.min(widths) < 12:
        return audio.copy()
    fade = min(max(8, int(.065 * sr)), int(np.min(widths) // 3))
    output = np.zeros_like(audio, dtype=np.float32)
    cursor = 0
    for position, event_idx in enumerate(order):
        a = int(core_bounds[event_idx])
        b = int(core_bounds[event_idx + 1])
        length = b - a
        src_begin = max(0, a - fade)
        src_end = min(original_length, b + fade)
        src_idx = np.arange(src_begin, src_end)
        target_idx = cursor + (src_idx - a)
        valid = (target_idx >= 0) & (target_idx < original_length)
        src_idx = src_idx[valid]
        target_idx = target_idx[valid]
        if len(src_idx) == 0:
            cursor += length
            continue
        gain = np.ones(len(src_idx), dtype=np.float32)
        if position > 0:
            left = src_idx < a + fade
            phase = np.clip((src_idx[left] - (a-fade)) / (2.0*fade), 0, 1)
            gain[left] *= (.5 - .5*np.cos(np.pi*phase)).astype(np.float32)
        if position < n - 1:
            right = src_idx >= b - fade
            phase = np.clip((src_idx[right] - (b-fade)) / (2.0*fade), 0, 1)
            gain[right] *= (.5 + .5*np.cos(np.pi*phase)).astype(np.float32)
        if audio.ndim == 1:
            output[target_idx] += audio[src_idx] * gain
        else:
            output[target_idx, :] += audio[src_idx, :] * gain[:, None]
        cursor += length
    # A newly relocated first event may begin inside another event's release.
    # A very short fade-in protects against an abrupt t=0 jump (far before
    # the attack at ~90 ms). The long final release is never truncated.
    if order[0] != 0:
        start_fade = min(int(.012*sr), len(output)//2)
        if start_fade > 0:
            w = np.linspace(0, 1, start_fade, dtype=np.float32)
            if audio.ndim == 1:
                output[:start_fade] *= w
            else:
                output[:start_fade, :] *= w[:, None]
    peak = float(np.max(np.abs(output)))
    if peak > .99:
        output *= .99 / peak
    return output


# ---------------------------------------------------------------------------
# v1.7: polyphonic spectral layers and latent-guided temporal composition.
# The previous v1.6 musical mode classified five of six piano attacks as
# Crystal and locked an 8.15-second release at the end. That can sound nearly
# identical to the original despite high relocation intensity.
# Here each attack is assigned a frequency-selective contribution to the whole
# recording. Spectral masks partition the complex STFT rather than cutting the
# audio into disjoint clips, allowing a moved note to ring over later attacks.
# This is soft spectrotemporal unmixing, NOT blind source separation: overlapping
# notes with shared partials can bleed into each other.
# ---------------------------------------------------------------------------

def latent_composition_times(events, Z_latent, recon_error, temperature,
                             intensity, stability_bias, novelty_bias,
                             spread, duration, seed):
    """Non-local latent ordering with a controllable widening of onset times.

    The four thermodynamic labels remain analysis metadata; they do NOT freeze
    83% of events as Crystal. Zero intensity is sample-exact input identity.
    """
    import numpy as np
    from scipy.spatial.distance import cdist
    n = len(events)
    src = np.array([ev['start_time'] for ev in events], dtype=float)
    if n < 2 or intensity <= 1e-10:
        return list(range(n)), src.copy(), list(range(n))

    # Similarity-derived path: choose an unusual pivot and favor contrast
    # between consecutive events rather than relying on Crystal immobility.
    d = cdist(Z_latent, Z_latent)
    scale = max(float(np.median(d)), 1e-9)
    d = d / scale
    error = _safe_normalize(recon_error)
    hot = _safe_normalize(temperature)
    balance = np.clip(novelty_bias, 0, 1)
    starter = int(np.argmax((0.35 + .65*balance)*error +
                            (0.65-.25*balance)*hot))
    path = [starter]
    unused = set(range(n)) - {starter}
    while unused:
        last = path[-1]
        def score(i):
            novelty = (.65*error[i] + .35*hot[i])
            time_change = abs(i - last) / max(1, n-1)
            return (0.7*d[last, i] + .35*balance*novelty +
                    .25*time_change)
        chosen = max(sorted(unused), key=score)
        path.append(chosen)
        unused.remove(chosen)
    if path == list(range(n)):
        path = path[1:] + path[:1]

    original_span = max(src[-1] - src[0], .05)
    # Make the instrument's active portion occupy more of the total duration.
    # Reserve enough room for a final release when duration preservation is on.
    target_span = original_span + max(0, min(duration*.78, duration-1.25) -
                                      original_span) * np.clip(spread, 0, 1)
    gaps = np.maximum(np.diff(src), .12)
    # Original inter-onset intervals are recomposed as well as the note order.
    remixed = np.array([gaps[(path[j]+j) % len(gaps)] for j in range(n-1)])
    contrast = np.array([min(2.0,d[path[j],path[j+1]])
                         for j in range(n-1)])
    weights = remixed * (0.75 + .45*contrast + .25*balance)
    weights = np.maximum(weights, .05)
    slots = np.concatenate([[0.0], np.cumsum(weights)])
    slots *= target_span / max(slots[-1], 1e-8)
    target = np.zeros(n)
    for slot, idx in enumerate(path):
        target[idx] = float(slots[slot])

    # At intensity=0, each onset stays precisely where it was. At 1, each
    # onset reaches its new assigned slot. Anchoring continuously reduces
    # both the permutation and the temporal displacement.
    strength = np.clip(intensity, 0, 1) * (1 - .82*np.clip(stability_bias, 0, 1))
    new_time = src + strength*(target-src)
    # Anchor the first actual attack to t=0, avoiding a gratuitous silent lead-in.
    new_time -= max(0., float(np.min(new_time)))
    order = list(np.argsort(new_time, kind='stable'))
    return order, new_time, path


def separate_spectral_event_layers(audio, sr, events):
    """Partition the input complex STFT into overlapping event-owned layers.

    Uses onset spectral contrast and exponentially decaying temporal priors.
    A common mask for all input channels preserves stereo phase relationships.
    The masks add to one at each time/frequency bin. No event has a hard end.
    """
    import numpy as np
    from scipy.signal import stft, istft
    from scipy.ndimage import gaussian_filter1d

    data = audio[:, None] if audio.ndim == 1 else audio
    n_samples, n_ch = data.shape
    fft = 2048 if sr >= 16000 else 1024
    hop = fft // 4
    freqs, times, spectrum = stft(data.T, fs=sr, window='hann',
                                  nperseg=fft, noverlap=fft-hop,
                                  boundary='zeros', padded=True, axis=-1)
    mag = np.sqrt(np.mean(np.abs(spectrum)**2, axis=0)).astype(np.float32)
    n_events = len(events)
    n_bins, n_frames = mag.shape
    onsets = np.array([ev['start_time'] for ev in events])
    priors = np.zeros((n_events, n_frames), dtype=np.float32)
    templates = np.zeros((n_events, n_bins), dtype=np.float32)
    for i, t0 in enumerate(onsets):
        post = np.where((times>=t0+.022)&(times<=t0+.18))[0]
        if len(post)<2:
            post = np.where((times>=t0)&(times<=t0+.22))[0]
        if len(post)==0:
            post=np.array([np.argmin(np.abs(times-t0))])
        pre=np.where((times>=max(0,t0-.16))&(times<t0-.025))[0]
        before=(np.mean(mag[:,pre],axis=1) if len(pre)>=2
                else np.zeros(n_bins,dtype=np.float32))
        after=np.mean(mag[:,post],axis=1)
        novelty=np.maximum(after - .68*before, 0)
        if np.max(novelty)<=1e-9:
            novelty=after
        novelty=gaussian_filter1d(novelty,sigma=.95)
        novelty /= max(float(np.max(novelty)),1e-10)
        templates[i] = np.maximum(novelty, .0001)**1.55

        # Permit long ringing across attacks. The template, not a hard gate,
        # differentiates simultaneous partials. A 20 ms preroll saves attacks.
        age=times-t0
        next_gap = (onsets[i+1]-t0) if i+1<n_events else 1.8
        tau = max(1.1,min(5.5, 1.2+1.5*next_gap))
        active=age>=-.024
        age_pos=np.maximum(age,0)
        prior=np.exp(-age_pos/tau).astype(np.float32)
        prior *= np.clip((age+.024)/.045,0,1).astype(np.float32)
        prior[~active]=0
        prior *= (1 + .7*np.exp(-age_pos/.17)).astype(np.float32)
        priors[i]=prior

    # Re-normalize with positive support. The first event owns any very early
    # bins, so even pre-attack room tone is not silently discarded.
    masks=np.zeros((n_events,n_bins,n_frames),dtype=np.float32)
    for i in range(n_events):
        masks[i]=templates[i,:,None]*priors[i,None,:]
    denom=np.sum(masks,axis=0)
    small=denom < 1e-12
    denom=np.maximum(denom, 1e-12)
    masks /= denom[None,:,:]
    if np.any(small):
        masks[:,small]=0
        masks[0,small]=1

    layers=[]
    for i in range(n_events):
        _, layer = istft(spectrum*masks[i][None,:,:], fs=sr,
                         window='hann', nperseg=fft, noverlap=fft-hop,
                         input_onesided=True, boundary=True)
        layer=np.asarray(layer.T[:n_samples,:],dtype=np.float32)
        if len(layer)<n_samples:
            layer=np.pad(layer,((0,n_samples-len(layer)),(0,0)))
        layers.append(layer)
    return layers


def reconstruct_layered(audio, sr, events, new_onsets, tail_overlap=.85,
                        preserve_duration=True, protect_release=True):
    """Relocate independent spectral layers, retaining polyphonic resonance."""
    import numpy as np
    if len(events)<2 or np.max(np.abs(new_onsets-
           np.array([e['start_time'] for e in events])))<1e-7:
        return audio.copy()
    layers=separate_spectral_event_layers(audio,sr,events)
    n_src=len(audio)
    overlap=float(np.clip(tail_overlap,0,1))
    tail_max=.7 + 8.8*overlap
    n_ch=1 if audio.ndim==1 else audio.shape[1]
    if preserve_duration:
        output_length=n_src
    else:
        output_length=n_src
        for i,(ev,t_new) in enumerate(zip(events,new_onsets)):
            tail = max(tail_max,n_src/sr-ev['start_time']) if (protect_release and i==len(events)-1) else tail_max
            remaining=min(tail,n_src/sr-ev['start_time'])
            output_length=max(output_length,int(np.ceil((t_new+remaining)*sr)))
    output=np.zeros((output_length,n_ch),dtype=np.float32)
    for i,(ev,layer,t_new) in enumerate(zip(events,layers,new_onsets)):
        t_old=float(ev['start_time'])
        src_start=max(0,int(round((t_old-.025)*sr)))
        tail = max(tail_max,n_src/sr-t_old) if (protect_release and i==len(events)-1) else tail_max
        src_stop=min(n_src,int(round((t_old+tail)*sr)))
        if src_stop<=src_start: continue
        target_start=int(round(t_new*sr)) - int(round(t_old*sr)) + src_start
        signal=layer[src_start:src_stop,:].copy()
        n=len(signal)
        # Preserve attack leading edge. Never fade at subsequent attacks;
        # tails cross other events and fade only at their own natural end.
        leading=min(n//3,int(.014*sr))
        if leading>1:
            signal[:leading,:]*=np.linspace(0,1,leading,dtype=np.float32)[:,None]
        trailing=min(n//2,int((.16+.30*overlap)*sr))
        if trailing>1:
            signal[-trailing:,:]*=np.linspace(1,0,trailing,dtype=np.float32)[:,None]
        dest_a=max(0,target_start)
        dest_b=min(output_length,target_start+n)
        if dest_b>dest_a:
            output[dest_a:dest_b,:]+=signal[dest_a-target_start:dest_b-target_start,:]
    if preserve_duration:
        # In the fixed-length case the last note can still be sounding at
        # the horizon. Apply a gentle global release instead of a hard cut.
        fade=min(output_length//3,int(.43*sr))
        if fade>1:
            output[-fade:,:]*=np.linspace(1,0,fade,dtype=np.float32)[:,None]
    # Match broad integrated loudness so that the new composition does not
    # sound weaker merely because its attacks are more widely spaced.
    ref_rms=float(np.sqrt(np.mean(audio.astype(np.float64)**2)))
    out_rms=float(np.sqrt(np.mean(output.astype(np.float64)**2)))
    if out_rms>1e-9:
        output *= min(1.6, ref_rms/out_rms)
    peak=float(np.max(np.abs(output))) if output.size else 0
    if peak>.98: output*=.98/peak
    return output[:,0] if audio.ndim==1 else output



# ---------------------------------------------------------------------------
# v1.8: CLEAN FULL-BAND EVENT RELOCATION (NO SPECTRAL MASKS)
# ---------------------------------------------------------------------------
# The v1.7 spectral partition introduces phasey / watery sidebands because
# overlapping piano harmonics cannot be uniquely assigned with time-varying
# STFT masks. Instead move *unaltered original waveform* between attacks.
# Short events can continue with correlation-matched, time-domain, crossfaded
# decay loops; no resampling, masking, FFT resynthesis or phase vocoder.
# This is not source separation: earlier notes sounding under later attacks
# remain part of the later event. Correlation-matched decay loops can sound
# repetitive on very long tails; users should compare both renderers.

def _estimate_loop_period(core, sr):
    """Find ~60-180 ms lag with similar 25 ms stereo waveform before splice.

    Repeated segment starts Q samples *before* selected lag, permitting a
    phase-consistent Q-sample complementary overlap at every cycle.
    """
    import numpy as np
    from scipy.signal import correlate
    length = len(core)
    q = max(24, int(.018*sr))
    pmin = max(q*2, int(.065*sr))
    pmax = min(int(.17*sr), length - q - 16)
    if pmax < pmin:
        return None, q
    # Evaluate mono composite: strongest channel if very asymmetric.
    power = np.mean(core.astype(np.float64)**2,axis=0)
    mono = core[:,int(np.argmax(power))].astype(np.float64)
    target = mono[-q:]
    past = mono[max(0,length-pmax-q):length-pmin]
    # Correlation of target with all candidate windows in past.
    if len(past)<q: return None, q
    dot = correlate(past, target,mode='valid',method='fft')
    cumulative = np.concatenate(([0.],np.cumsum(past**2)))
    energy = cumulative[q:]-cumulative[:-q]
    ref_energy = np.sum(target*target)
    corr=dot/np.maximum(np.sqrt(energy*ref_energy),1e-15)
    # Candidate starts correspond to length - period - q.
    offset = max(0,length-pmax-q)
    idx = np.arange(len(dot))
    period = length-q-(offset+idx)
    acceptable=(period>=pmin)&(period<=pmax)
    # Favor long loops very slightly to avoid flutter.
    scores = corr + .015*period/max(pmax,1)
    scores[~acceptable]=-np.inf
    best=int(np.argmax(scores))
    # Poorly correlated signals (noise/complex transients) should not loop.
    if not np.isfinite(scores[best]) or corr[best] < .55:
        return None, q
    return int(period[best]),q


def _time_domain_sustain(core, sr, extension_sec, release_strength):
    """Continue event sustain by sample-coherent looping and damp it.

    The first `len(core)` samples stay original (except the end-Q overlap).
    Repetitions use stereo-identical edit points and complementary crossfades.
    """
    import numpy as np
    if extension_sec <= 0.01 or len(core)<int(.14*sr):
        return core
    p,q = _estimate_loop_period(core,sr)
    if p is None:
        # No believable periodic continuation -> a clean time-domain release.
        fade=min(len(core)//3,int((.07+.13*release_strength)*sr))
        out=core.copy()
        if fade>1:
            out[-fade:]*=(.5+.5*np.cos(np.linspace(0,np.pi,fade)))[:,None]
        return out
    extra=int(round(extension_sec*sr))
    segment=core[-p-q:].copy()
    # Fill from a single periodic, phase-matched source without transposing.
    result=np.zeros((len(core)+extra+q,core.shape[1]),dtype=np.float32)
    result[:len(core)] = core
    old_end=len(core)
    fade=(.5-.5*np.cos(np.linspace(0,np.pi,q,dtype=np.float32)))[:,None]
    while old_end < len(core)+extra:
        start=old_end-q
        used=min(len(segment),len(result)-start)
        if used<=q: break
        result[start:start+q] = (1-fade)*result[start:start+q] + fade*segment[:q]
        result[old_end:start+used] = segment[q:used]
        old_end = start+used
    result=result[:min(len(result),old_end)]
    # Exponential piano-like release with a gentle floorless terminal taper.
    # At t=0 continuation equals the source, decaying progressively thereafter.
    n=len(result)-len(core)
    if n>0:
        t=np.arange(n,dtype=np.float32)/sr
        tau=.45 + 1.35*release_strength
        envelope=np.exp(-t/tau)
        end_fade=min(n,int(.11*sr))
        if end_fade>1:
            envelope[-end_fade:]*=(.5+.5*np.cos(np.linspace(0,np.pi,end_fade)))
        result[len(core):]*=envelope[:,None]
    return result


def reconstruct_clean(audio, sr, events, new_onsets, tail_overlap=.85,
                      preserve_duration=True, protect_release=True):
    """Clean relocation of exact attack waveforms + sample-domain ringing.

    No STFT filtering. When tail_overlap=0, all audio comes from untouched
    source slices; only short fade envelopes, layering and global gain change.
    When tail_overlap>0, sample-domain loops are an explicitly optional effect.
    """
    import numpy as np
    src_onsets = np.array([e['start_time'] for e in events])
    if len(events)<2 or np.max(abs(new_onsets-src_onsets))<1e-7:
        return audio.copy()
    data = audio[:,None] if audio.ndim==1 else audio
    n_src,n_ch=data.shape
    duration=n_src/sr
    overlap=float(np.clip(tail_overlap,0,1))
    # CRITICAL: 0 means strictly original samples (plus edge fades), with
    # *no* FFT, no resampling, no looped material. This is the clean baseline.
    # Higher settings OPTIONAL: add phase-matched periodic audio repeats to
    # lengthen short releases, at some risk of audible periodicity.
    sustain_time=(.12 + 1.10*overlap**1.4) if overlap>0.02 else 0.0
    dest_end=n_src
    if not preserve_duration:
        for i,e in enumerate(events):
            t0=float(e['start_time']); t1=float(e['end_time'])
            extra=0 if i==len(events)-1 else sustain_time
            dest_end=max(dest_end,int(np.ceil((new_onsets[i]+(t1-t0)+extra)*sr)))
    output=np.zeros((dest_end,n_ch),dtype=np.float32)
    for i,(ev,t_new) in enumerate(zip(events,new_onsets)):
        a=max(0,min(n_src,int(round(ev['start_time']*sr))))
        b=max(a,min(n_src,int(round(ev['end_time']*sr))))
        if b-a<=4: continue
        core=np.array(data[a:b],dtype=np.float32,copy=True)
        # Non-final clips are exact source waveform slices in strict mode;
        # fade their final ~60 ms gently to eliminate abrupt boundaries.
        # Resonant mode can additionally extend each clip with OPTIONAL
        # correlation-matched full-band waveform looping.
        if i<len(events)-1:
            if sustain_time>0:
                core=_time_domain_sustain(core,sr,sustain_time,overlap)
            else:
                release=min(len(core)//4,int(.06*sr))
                if release>1:
                    core[-release:]*=(.5+.5*np.cos(np.linspace(
                        0,np.pi,release,dtype=np.float32)))[:,None]
        elif not protect_release:
            # Opting out of protection permits a shorter last release,
            # without *ever* synthesizing or spectrally altering its sound.
            cutoff=min(len(core),int(max(2.,sustain_time*2.5)*sr))
            if cutoff<len(core):
                core=core[:cutoff].copy()
                release=min(len(core)//4,int(.22*sr))
                core[-release:]*=(.5+.5*np.cos(np.linspace(
                    0,np.pi,release,dtype=np.float32)))[:,None]
        # Pre-onset silence in the source detector usually hides this ramp.
        lead=min(len(core)//4,int(.003*sr))
        if lead>1 and i>0:
            core[:lead]*=np.linspace(0,1,lead,dtype=np.float32)[:,None]
        start=int(round(t_new*sr))
        src_offset=max(0,-start)
        end=min(dest_end,start+len(core))
        if end>max(0,start):
            output[max(0,start):end]+=core[src_offset:src_offset+end-max(0,start)]
    if preserve_duration:
        # Click-free file ending if a relocated long tail reaches the boundary.
        release=min(int(.10*sr),len(output)//4)
        if release>1:
            output[-release:]*=(.5+.5*np.cos(np.linspace(0,np.pi,release,dtype=np.float32)))[:,None]
    ref_rms=float(np.sqrt(np.mean(data.astype(np.float64)**2)))
    out_rms=float(np.sqrt(np.mean(output.astype(np.float64)**2)))
    if out_rms>1e-9:
        output*=min(1.22,ref_rms/out_rms)
    peak=float(np.max(np.abs(output))) if output.size else 0
    if peak>.98:output*=.98/peak
    return output[:,0] if audio.ndim==1 else output



# ---------------------------------------------------------------------------
# v1.9: ORGANIC MODAL RELEASE (CLEAN WAVEFORM + CONTINUOUS RING-DOWN)
# ---------------------------------------------------------------------------
# Preserve original full-band attacks, but give each truncated event its own
# estimated, freely-decaying harmonic tail. The tail is fit from the final
# stationary 160 ms of the event using inharmonic sinusoidal modes. The dry
# recording is preserved through most of the event; a short seamless time-
# domain crossfade takes over with the predicted oscillations BEFORE the cut.
# No repeating audio grains, time stretching, pitch shifts or STFT masks.
# This is NOT a true separation of co-occurring notes; the model extrapolates
# all tonal components audible at an event boundary (including older notes).

def _organic_modal_release(core, sr, release_seconds):
    """Return original event with a harmonic ring-down after its source cut.

    Fit the last ~160 ms of original waveform to a sparse set of stationary
    inharmonic sinusoids, then predict future samples with frequency-dependent
    exponential damping. A cosine blend *before* the original cut avoids
    silence or a hard phase reset at the event boundary.
    """
    import numpy as np
    from scipy.signal import find_peaks
    from scipy.linalg import lstsq

    if len(core) < int(.17*sr) or release_seconds<=.0:
        return core
    n, nc = core.shape
    analysis_n = min(n, int(.25*sr))
    fit_n = min(n, int(.16*sr))
    x = core.astype(np.float64)
    mono = np.mean(x[-analysis_n:], axis=1)
    window = np.hanning(analysis_n)
    nfft = 1 << int(np.ceil(np.log2(analysis_n*6)))
    spectrum = np.fft.rfft(mono*window, n=nfft)
    amps = np.abs(spectrum)
    freqs = np.fft.rfftfreq(nfft, 1.0/sr)
    min_distance = max(2, int(nfft*9.0/sr))
    peaks, _ = find_peaks(amps, distance=min_distance,
                          prominence=amps.max()*.004)
    peaks = peaks[(freqs[peaks]>=35) & (freqs[peaks]<=min(7100,sr*.46))]
    if len(peaks)==0:
        return _organic_fallback_release(core,sr,release_seconds)
    max_modes=90
    peaks=peaks[np.argsort(amps[peaks])[-max_modes:]]
    # Log-parabolic refinement to avoid a 1-bin pitch drift in long tails.
    ll=np.log(np.maximum(amps[peaks-1],1e-16))
    mm=np.log(np.maximum(amps[peaks],1e-16))
    rr=np.log(np.maximum(amps[peaks+1],1e-16))
    offset=np.clip(.5*(ll-rr)/(ll-2*mm+rr+1e-12),-.5,.5)
    f=(peaks+offset)*sr/nfft

    t_fit=(np.arange(fit_n,dtype=np.float64)-fit_n)/sr
    phase=2*np.pi*t_fit[:,None]*f[None,:]
    basis=np.concatenate([np.cos(phase),np.sin(phase)],axis=1)
    # Prefer the samples closest to the splice, for better amplitude/phase
    # continuity. Robust least squares resolves overlapping inharmonic modes.
    weights=np.linspace(.60,1.0,fit_n)[:,None]
    try:
        coef, _, _, _=lstsq(basis*weights, x[-fit_n:]*weights,
                           lapack_driver='gelsy',check_finite=False)
    except Exception:
        return _organic_fallback_release(core,sr,release_seconds)
    m=len(f)
    cosine=coef[:m,:]
    sine=coef[m:,:]

    # Ensure that a full release becomes inaudible before the final fade.
    release_seconds=float(np.clip(release_seconds,.35,14))
    tail_n=int(round(release_seconds*sr))
    cross_n=min(int(.12*sr),fit_n//2,n//4)
    # Calculate continuation in moderate-sized blocks so a long tail doesn't
    # allocate (duration x number_of_modes) temporary arrays.
    synth=np.empty((tail_n+cross_n,nc),dtype=np.float32)
    chunk=8192
    for left in range(0,len(synth),chunk):
        right=min(left+chunk,len(synth))
        t=(np.arange(left,right,dtype=np.float64)-cross_n)/sr
        theta=2*np.pi*t[:,None]*f[None,:]
        # High piano harmonics damp somewhat faster than fundamentals.
        tau=release_seconds/4.8 / (1.0 + .60*(f/4000.0)**1.15)
        decay=np.exp(-np.maximum(t,0)[:,None]/tau[None,:])
        values=(np.cos(theta)*decay)@cosine+(np.sin(theta)*decay)@sine
        synth[left:right,:]=values.astype(np.float32)
    # Damped modes are below -40 dB at the end. Short final taper to -infinity.
    taper=min(tail_n//4,int(.38*sr))
    if taper>1:
        env=.5+.5*np.cos(np.linspace(0,np.pi,taper,dtype=np.float32))
        synth[-taper:]*=env[:,None]
    output=np.empty((n+tail_n,nc),dtype=np.float32)
    output[:n]=core
    angle=np.linspace(0,np.pi/2,cross_n,dtype=np.float32)
    fade=(np.sin(angle)**2)[:,None]
    output[n-cross_n:n]=core[-cross_n:]*(1-fade)+synth[:cross_n]*fade
    output[n:]=synth[cross_n:]
    return output


def _organic_fallback_release(core, sr, seconds):
    """For noise/ill-conditioned events, avoid unstable prediction or loops.

    Keep the source with a short gentle taper, which is more honest than
    synthesizing indefinite spurious resonances without reliable modes.
    """
    import numpy as np
    out=core.copy()
    n=min(len(out)//3,int(.22*sr))
    if n>1:
        out[-n:]*=(.5+.5*np.cos(np.linspace(0,np.pi,n,dtype=np.float32)))[:,None]
    return out


def reconstruct_organic(audio, sr, events, new_onsets, release_seconds=4.0,
                        preserve_duration=False, protect_release=True):
    """Move full-band waveform events with modal tails continuing in overlap.

    Not a source separator. Original long final recorded release is retained
    unaltered. Preserve_duration=True keeps the requested file duration, using
    a gentle final taper only if the last sustained note reaches its edge.
    """
    import numpy as np
    data = audio[:,None] if audio.ndim==1 else audio
    if len(events)<2 or np.max(np.abs(np.asarray(new_onsets)-
          np.array([ev['start_time'] for ev in events])))<1e-7:
        return audio.copy()
    nsrc,nc=data.shape
    releases=[]
    # With preservation OFF, the file ends at the last completed acoustic
    # release, rather than padding up to the old input duration with silence.
    last=0
    for i,(ev,tnew) in enumerate(zip(events,new_onsets)):
        a=max(0,min(nsrc,int(round(ev['start_time']*sr))))
        b=max(a,min(nsrc,int(round(ev['end_time']*sr))))
        core=np.array(data[a:b],dtype=np.float32,copy=True)
        if not len(core):continue
        if i<len(events)-1:
            wave=_organic_modal_release(core,sr,release_seconds)
        elif protect_release:
            wave=core
        else:
            # Protect original audible material even if the optional special
            # release flag is off; no artificial hard cutoff of the last note.
            wave=core
        start=max(0,int(round(float(tnew)*sr)))
        last=max(last,start+len(wave))
        releases.append((start,wave))
    nout=nsrc if preserve_duration else last
    output=np.zeros((nout,nc),dtype=np.float32)
    for start,wave in releases:
        end=min(nout,start+len(wave))
        if end>start:
            output[start:end]+=wave[:end-start]
    # If users force exact duration and a tail meets the file edge, apply a
    # long fade to avoid a discontinuity. Recommend duration OFF for organics.
    if preserve_duration:
        fade=min(int(.45*sr),nout//5)
        if fade>1:
            output[-fade:]*=(.5+.5*np.cos(np.linspace(0,np.pi,fade,dtype=np.float32)))[:,None]
    peak=float(np.max(np.abs(output))) if output.size else 0.0
    if peak>.985:
        output*=.985/peak
    return output[:,0] if audio.ndim==1 else output

# ═══════════════════════════════════════════════════════════════════════════
# Stage 6 — Reconstruction
# ═══════════════════════════════════════════════════════════════════════════

def extract_event_audio(audio, events, sr):
    """Extract audio clips for each event."""
    clips = []
    n_samples = len(audio) if audio.ndim == 1 else audio.shape[0]
    for ev in events:
        s = max(0, int(ev["start_time"] * sr))
        e = min(n_samples, int(ev["end_time"] * sr))
        if audio.ndim == 1:
            clips.append(audio[s:e].copy())
        else:
            clips.append(audio[s:e, :].copy())
    return clips


def reconstruct(clips, order, sr, original_length, preserve_duration):
    """
    Concatenate relocated events with equal-power crossfade.
    Post-splice click detection + smoothing.
    """
    import numpy as np

    xfade = max(4, int(XFADE_SEC * sr))
    multichannel = clips[0].ndim > 1
    n_ch = clips[0].shape[1] if multichannel else 1

    relocated = [clips[idx].copy().astype(np.float32) for idx in order]

    # Equal-power crossfade
    angle = np.linspace(0, np.pi / 2, xfade, dtype=np.float32)
    fade_in = np.sin(angle)
    fade_out = np.cos(angle)

    total = sum(len(c) for c in relocated) - max(0, len(relocated) - 1) * xfade
    if multichannel:
        output = np.zeros((total + xfade * 2, n_ch), dtype=np.float32)
    else:
        output = np.zeros(total + xfade * 2, dtype=np.float32)

    wp = 0
    splice_positions = []

    for ci, clip in enumerate(relocated):
        cl = len(clip)
        if cl < xfade * 3:
            end = wp + cl
            if end > len(output):
                pad = end - len(output)
                if multichannel:
                    output = np.pad(output, ((0, pad), (0, 0)))
                else:
                    output = np.pad(output, (0, pad))
            output[wp:end] += clip
            splice_positions.append(wp)
            wp = end
            continue

        if ci > 0:
            if multichannel:
                for ch in range(n_ch):
                    clip[:xfade, ch] *= fade_in
            else:
                clip[:xfade] *= fade_in
        if ci < len(relocated) - 1:
            if multichannel:
                for ch in range(n_ch):
                    clip[-xfade:, ch] *= fade_out
            else:
                clip[-xfade:] *= fade_out

        end = wp + cl
        if end > len(output):
            pad = end - len(output)
            if multichannel:
                output = np.pad(output, ((0, pad), (0, 0)))
            else:
                output = np.pad(output, (0, pad))
        output[wp:end] += clip
        if ci > 0:
            splice_positions.append(wp)
        wp = end - xfade if ci < len(relocated) - 1 else end

    output = output[:wp]

    # Post-splice click smoothing
    smooth_r = max(4, xfade // 4)
    for sp in splice_positions:
        rs = max(0, sp - smooth_r)
        re = min(len(output), sp + xfade + smooth_r)
        if re - rs < 4:
            continue
        if multichannel:
            for ch in range(n_ch):
                _smooth_clicks(output[rs:re, ch], smooth_r)
        else:
            _smooth_clicks(output[rs:re], smooth_r)

    # Duration preservation
    if preserve_duration:
        if len(output) > original_length:
            output = output[:original_length]
        elif len(output) < original_length:
            pad = original_length - len(output)
            if multichannel:
                output = np.pad(output, ((0, pad), (0, 0)))
            else:
                output = np.pad(output, (0, pad))

    peak = np.max(np.abs(output))
    if peak > 0.95:
        output *= (0.95 / peak)

    return output


def _smooth_clicks(seg, radius):
    """Detect and smooth sample-level clicks via median filter (vectorized)."""
    import numpy as np
    if len(seg) < 3:
        return
    local_rms = max(0.001, np.sqrt(np.mean(seg ** 2)))
    threshold = local_rms * 4.0
    diffs = np.abs(np.diff(seg))
    click_idx = np.where(diffs > threshold)[0]
    for i in click_idx:
        if 0 < i < len(seg) - 1:
            lo = max(0, i - 2)
            hi = min(len(seg), i + 3)
            seg[i] = np.median(seg[lo:hi])


# ═══════════════════════════════════════════════════════════════════════════
# Stage 7 — Output
# ═══════════════════════════════════════════════════════════════════════════

def compute_displacement_stats(events, order, sr, core_bounds=None):
    """Compute event-centre displacement using the actual splice geometry."""
    import numpy as np

    n = len(events)
    if n == 0:
        return []

    if core_bounds is not None:
        source_centers = [(core_bounds[i] + core_bounds[i+1])/(2.0*sr)
                          for i in range(n)]
        cursor = 0
        output_centers = np.zeros(n, dtype=float)
        for idx in order:
            length = core_bounds[idx+1] - core_bounds[idx]
            output_centers[idx] = (cursor + .5*length)/sr
            cursor += length
        return [abs(output_centers[i]-source_centers[i])*1000.0
                for i in range(n)]

    xfade = max(4, int(XFADE_SEC * sr))
    lengths = []
    source_centers = []
    for ev in events:
        s = max(0, int(float(ev["start_time"]) * sr))
        e = max(s, int(float(ev["end_time"]) * sr))
        lengths.append(e - s)
        source_centers.append((s + e) / (2.0 * sr))

    # Mirror reconstruct(): order[new_position] = original event index.
    output_centers = np.zeros(n, dtype=float)
    wp = 0
    for new_pos, orig_idx in enumerate(order):
        if orig_idx < 0 or orig_idx >= n:
            continue
        cl = lengths[orig_idx]
        output_centers[orig_idx] = (wp + 0.5 * cl) / sr
        end = wp + cl
        if cl < xfade * 3:
            wp = end
        else:
            wp = end - xfade if new_pos < len(order) - 1 else end

    return [abs(output_centers[i] - source_centers[i]) * 1000.0
            for i in range(n)]


def write_stats_file(path, events, order, regimes, temperature,
                     losses, sr, warnings, Z_latent=None,
                     core_bounds=None, render_mode="legacy", new_onsets=None):
    """Write text report for Praat."""
    import numpy as np

    n = len(events)
    n_moved = sum(1 for i, o in enumerate(order[:n]) if o != i)
    if new_onsets is not None:
        displacements = [abs(new_onsets[i] - events[i]['start_time'])*1000
                         for i in range(len(events))]
    else:
        displacements = compute_displacement_stats(events, order, sr, core_bounds)

    regime_counts = [int(np.sum(regimes == r)) for r in range(4)]
    regime_pcts = [100.0 * c / max(1, n) for c in regime_counts]

    # ── PCA projection + true timeline relocation for visualization ───
    ev_x = []
    ev_y = []
    ev_regime = []
    ev_temperature = []
    destination_rank = []

    if Z_latent is not None and len(Z_latent) > 0:
        mean_pt = np.mean(Z_latent, axis=0)
        centered = Z_latent - mean_pt
        if centered.shape[0] >= 2 and centered.shape[1] >= 2:
            U, S, Vt = np.linalg.svd(centered, full_matrices=False)
            proj = centered.dot(Vt[:2].T)
        else:
            # One event (or one latent dimension) has no 2-D PCA plane.
            # Keep a truthful degenerate projection instead of indexing a
            # non-existent second singular vector.
            proj = np.column_stack(
                [centered[:, 0], np.zeros(len(centered))])

        ev_x = proj[:, 0].tolist()
        ev_y = proj[:, 1].tolist()
        ev_regime = regimes.tolist()
        ev_temperature = temperature.tolist()

        # order[new_position] = original event index. Invert it so each
        # original event is paired with its REAL destination rank. The
        # latent vector itself never moves; only the event's timeline rank does.
        dest = np.arange(n, dtype=int)
        for new_pos, orig_idx in enumerate(order[:n]):
            if 0 <= orig_idx < n:
                dest[orig_idx] = new_pos
        destination_rank = dest.tolist()

    with open(path, "w") as f:
        f.write("n_events=%d\n" % n)
        f.write("render_mode=%s\n" % render_mode)
        if core_bounds is not None or new_onsets is not None:
            for i, ev in enumerate(events):
                f.write("onset_%d=%.6f\n" % (i, ev["start_time"]))
        if new_onsets is not None:
            for i, t_new in enumerate(new_onsets):
                f.write('destination_onset_%d=%.6f\n' % (i,t_new))
        f.write("n_moved=%d\n" % n_moved)
        f.write("avg_displacement_ms=%.1f\n" %
                (np.mean(displacements) if displacements else 0))
        f.write("max_displacement_ms=%.1f\n" %
                (np.max(displacements) if displacements else 0))
        f.write("crystal_pct=%.1f\n" % regime_pcts[0])
        f.write("fluid_pct=%.1f\n" % regime_pcts[1])
        f.write("gas_pct=%.1f\n" % regime_pcts[2])
        f.write("plasma_pct=%.1f\n" % regime_pcts[3])
        f.write("final_loss=%.6f\n" % (losses[-1] if losses else 0))
        f.write("initial_loss=%.6f\n" % (losses[0] if losses else 0))
        f.write("mean_temperature=%.4f\n" % float(np.mean(temperature)))

        durations = [(e["end_time"] - e["start_time"]) for e in events]
        f.write("mean_event_dur=%.3f\n" % np.mean(durations))
        f.write("min_event_dur=%.3f\n" % np.min(durations))
        f.write("max_event_dur=%.3f\n" % np.max(durations))

        # ── Latent field + timeline relocation data ───────────────────
        n_pts = min(len(ev_x), 100)
        f.write("n_disp_pts=%d\n" % n_pts)
        for i in range(n_pts):
            dest = destination_rank[i] if i < len(destination_rank) else i
            temp = ev_temperature[i] if i < len(ev_temperature) else 0.0
            reg = int(ev_regime[i]) if i < len(ev_regime) else 0
            # Format: latent_x,latent_y,destination_rank,temperature,regime.
            # Z is not relocated; destination_rank is the actual timeline move.
            f.write("dp_%d=%.4f,%.4f,%d,%.4f,%d\n" % (
                i, ev_x[i], ev_y[i], dest, temp, reg))

        if warnings:
            f.write("warning=%s\n" % "; ".join(warnings))


# ═══════════════════════════════════════════════════════════════════════════
# Main
# ═══════════════════════════════════════════════════════════════════════════

def main():
    if len(sys.argv) not in (12, 15, 17, 18):
        print("Usage: python latent_relocation.py "
              "input.wav events.csv output.wav stats.txt "
              "learning_steps latent_size relocation_intensity "
              "stability_bias novelty_bias preserve_duration seed",
              file=sys.stderr)
        sys.exit(1)

    check_dependencies()

    import numpy as np
    import soundfile as sf

    in_wav       = sys.argv[1]
    events_csv   = sys.argv[2]
    out_wav      = sys.argv[3]
    stats_file   = sys.argv[4]
    n_steps      = int(sys.argv[5])
    latent_size  = int(sys.argv[6])
    reloc_int    = float(sys.argv[7])
    stab_bias    = float(sys.argv[8])
    nov_bias     = float(sys.argv[9])
    preserve_dur = int(float(sys.argv[10]))
    seed         = int(sys.argv[11])
    if len(sys.argv)==12:
        render_mode='legacy'
    elif len(sys.argv)==15:
        # Backward compatibility with the v1.6 Praat UI.
        render_mode='musical' if int(sys.argv[12])==1 else 'legacy'
    elif len(sys.argv)==17:
        # The v1.8 Praat menu used 1=clean,2=layered,3=musical,4=legacy.
        render_mode={1:'clean', 2:'layered', 3:'musical', 4:'legacy'}.get(int(sys.argv[12]), 'clean')
    else:
        render_mode={1:'organic', 2:'clean', 3:'layered', 4:'musical', 5:'legacy'}.get(int(sys.argv[12]), 'organic')
    onset_sensitivity = float(sys.argv[13]) if len(sys.argv)>=15 else 0.5
    protect_release = bool(int(float(sys.argv[14]))) if len(sys.argv)>=15 else True
    event_spread = float(sys.argv[15]) if len(sys.argv)>=17 else 0.8
    tail_overlap = float(sys.argv[16]) if len(sys.argv)>=17 else .85
    organic_release = float(sys.argv[17]) if len(sys.argv)==18 else 4.0
    organic_release = max(.35,min(14.0,organic_release))

    n_steps     = max(10, min(500, n_steps))
    latent_size = max(2, min(32, latent_size))
    reloc_int   = max(0, min(1, reloc_int))
    stab_bias   = max(0, min(1, stab_bias))
    nov_bias    = max(0, min(1, nov_bias))

    np.random.seed(seed)
    warnings = []

    if not os.path.isfile(in_wav):
        print("ERROR: input not found: %s" % in_wav, file=sys.stderr)
        sys.exit(1)
    if not os.path.isfile(events_csv):
        print("ERROR: events CSV not found: %s" % events_csv,
              file=sys.stderr)
        sys.exit(1)

    # ---- Load ----
    print("  [Py 1/6] Loading audio + event table...")
    audio, sr = sf.read(in_wav, always_2d=False)
    audio = np.asarray(audio, dtype=np.float32)
    events = load_event_table(events_csv)
    if render_mode in ("musical", "layered", "clean", "organic"):
        events, onsets = detect_musical_events(audio, sr, onset_sensitivity)
    else:
        onsets = []
    n_samples = len(audio) if audio.ndim == 1 else audio.shape[0]

    print("    Audio: %.2fs  SR=%d  Shape=%s" % (
        n_samples / sr, sr, audio.shape))
    print("    Events: %d | Reconstruction: %s" % (len(events), render_mode))
    if render_mode in ("musical", "layered", "clean", "organic"):
        print("    Attack positions (s): %s" %
              ", ".join("%.3f" % t for t in onsets))

    if len(events) == 0:
        print("ERROR: event table is empty", file=sys.stderr)
        sys.exit(1)

    if len(events) < 3:
        warnings.append("Too few events (%d) for meaningful learning" %
                         len(events))
        print("    WARNING: " + warnings[-1])

    # ---- Extract mel patches ----
    print("  [Py 2/6] Extracting log-mel patches...")
    audio_mono = audio if audio.ndim == 1 else audio[:, 0]
    patches = extract_mel_patches(audio_mono.astype(np.float64),
                                  sr, events)
    print("    Patch shape: %s (events x features)" % str(patches.shape))

    # ---- Train autoencoder ----
    print("  [Py 3/6] Training autoencoder (%d steps, latent=%d)..." %
          (n_steps, latent_size))
    model, losses = train_autoencoder(patches, latent_size, n_steps, seed)

    loss_ratio = losses[-1] / (losses[0] + 1e-12) if losses else 1.0
    print("    Loss: %.6f → %.6f (%.1f%% reduction)" % (
        losses[0] if losses else 0,
        losses[-1] if losses else 0,
        (1 - loss_ratio) * 100))

    if loss_ratio > 0.95:
        warnings.append("Autoencoder did not converge well (try more steps)")
        print("    WARNING: " + warnings[-1])

    # ---- Latent fields ----
    print("  [Py 4/6] Computing latent thermodynamic fields...")
    Z_latent, temperature, affinity, regimes, recon_err = \
        compute_latent_fields(model, patches, events, stab_bias, nov_bias)

    regime_counts = [int(np.sum(regimes == r)) for r in range(4)]
    print("    Regimes: Crystal=%d  Fluid=%d  Gas=%d  Plasma=%d" %
          tuple(regime_counts))
    print("    Mean temperature: %.3f" % np.mean(temperature))

    # ---- Relocation ----
    print("  [Py 5/6] Relocating events...")
    new_onsets = None
    if render_mode in ('layered', 'clean', 'organic'):
        order, new_onsets, target_path = latent_composition_times(
            events, Z_latent, recon_err, temperature, reloc_int,
            stab_bias, nov_bias, event_spread, n_samples/sr, seed)
        print('    Target latent path: %s' % target_path)
        print('    New attack times by original event: %s' %
              ', '.join('%.2f' % t for t in new_onsets))
    else:
        order = relocate_events(events, Z_latent, temperature, affinity,
                                regimes, recon_err, reloc_int, stab_bias,
                                nov_bias)

    core_bounds = None
    if render_mode == "musical":
        core_bounds = musical_core_boundaries(events, sr, n_samples)
        if protect_release and len(events) > 1:
            # Preserve the final natural long resonance and cadence.
            release_idx = len(events)-1
            order = [idx for idx in order if idx != release_idx] + [release_idx]

    n_moved = sum(1 for i, o in enumerate(order[:len(events)]) if o != i)
    print("    Moved: %d/%d events | order=%s" %
          (n_moved, len(events), str([int(k) for k in order])))
    if n_moved == 0 and (new_onsets is None or np.max(np.abs(new_onsets -
            np.array([e['start_time'] for e in events])))<.025):
        warnings.append("No audible reordering with these parameters; increase relocation intensity or reduce stability bias")

    # ---- Reconstruct ----
    print("  [Py 6/6] Reconstructing...")
    if render_mode == 'organic':
        print('    Organic modal release: %.2f s per event' % organic_release)
        output = reconstruct_organic(audio, sr, events, new_onsets,
                                     organic_release, bool(preserve_dur),
                                     protect_release)
    elif render_mode == 'clean':
        print("    Clean waveform: %s" % (
            "strict/no loops" if tail_overlap<=0.02 else "optional time-domain sustain"))
        output = reconstruct_clean(audio, sr, events, new_onsets,
                                   tail_overlap, bool(preserve_dur),
                                   protect_release)
    elif render_mode == 'layered':
        output = reconstruct_layered(audio, sr, events, new_onsets,
                                     tail_overlap, bool(preserve_dur),
                                     protect_release)
    elif render_mode == "musical":
        output = reconstruct_musical(audio, order, sr, core_bounds,
                                     bool(preserve_dur))
    else:
        clips = extract_event_audio(audio, events, sr)
        output = reconstruct(clips, order, sr, n_samples, bool(preserve_dur))

    # Keep the incoming WAV sample encoding instead of silently reducing
    # float/24-bit material to the soundfile default PCM_16.
    input_subtype = sf.info(in_wav).subtype
    sf.write(out_wav, output, sr, subtype=input_subtype)
    write_stats_file(stats_file, events, order, regimes, temperature,
                     losses, sr, warnings, Z_latent=Z_latent,
                     core_bounds=core_bounds, render_mode=render_mode,
                     new_onsets=new_onsets)

    # Summary
    out_dur = len(output) / sr if output.ndim == 1 else output.shape[0] / sr
    disps = ([abs(new_onsets[i]-events[i]['start_time'])*1000 for i in range(len(events))]
             if new_onsets is not None else compute_displacement_stats(events, order, sr, core_bounds))
    avg_disp = np.mean(disps) if disps else 0
    print("    Output: %.2fs  |  Avg displacement: %.0f ms" %
          (out_dur, avg_disp))
    print("OK: wrote %s" % out_wav)


if __name__ == "__main__":
    main()
