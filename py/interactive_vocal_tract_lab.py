#!/usr/bin/env python3
"""Interactive Vocal Tract Lab 2.0
From an Acoustic Laboratory to a Real-Time Articulatory Instrument

    Geometry generates acoustics.  Acoustics generates timbre.
    Gesture transforms geometry.

Praat AudioTools - Hybrid Systems
Author:      Shai Cohen
Affiliation: Department of Music, Bar-Ilan University, Israel
Email:       shai.cohen@biu.ac.il
License:     MIT License
Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools

A continuously playable articulatory instrument.  A tube of 40 connected
cross-sections (glottis -> lips) is the only acoustic input: Praat's lossy
VocalTract model turns it into a transfer function that filters any
excitation - internal sources or any Sound - while you move the tongue, jaw,
lips, pharynx and larynx, draw the area function, or play back a recorded
articulatory gesture.  The native-Praat v1.0 (Interactive_Vocal_Tract_Lab
v1.0) is the numerical reference: the Full Quality engine here reproduces it
to better than -280 dB.

FILES - the whole tool is two files, side by side in plugin_AudioTools/py/:
    Interactive_Vocal_Tract_Lab.praat   Praat launcher (select a Sound or none, run it)
    interactive_vocal_tract_lab.py      this file: acoustic core, live engine, GUI,
                                        manual and self-test

REQUIREMENTS - Python 3.9+:
    python -m pip install PySide6 numpy scipy soundfile pyqtgraph sounddevice praat-parselmouth
    (praat-parselmouth: measured formants F1-F5 and standalone use; sounddevice: live audio)

COMMAND LINE
    python interactive_vocal_tract_lab.py                      standalone window
    python interactive_vocal_tract_lab.py --selftest [--praat PRAAT_EXE ...]
    python interactive_vocal_tract_lab.py --bench              real-time costs on this machine
    python interactive_vocal_tract_lab.py --manual             print the manual
    (the Praat launcher calls it with a session manifest)

The full manual - modes, gestures, transformations, analysis, presets,
experiments, Live Preview vs Full Quality, Praat session and the acoustic
model with its measured accuracy - is MANUAL near the end of this file; in the
window it is under Help.

LAYOUT OF THIS FILE
    acoustic model - geometry - Full Quality engine - excitation sources -
    live engine - instrument state - gestures - workers - render, experiments,
    presets, files - GUI - session protocol and main window - self-test -
    manual - command line

PHASE CONVENTION (v1.0 finding, kept): Praat's VocalTract: To Spectrum returns
0.02*conj(H).  This file computes H = 1/D directly (standard e^{-jwt}
convention, causal); the factor and the conjugation are NOT applied twice.

ATTRIBUTION
    Conceptual inspiration: Pink Trombone by Neil Thapen (dood.al/pinktrombone,
    MIT License); no Pink Trombone code is reused.  Acoustic reference: Praat's
    VocalTract, VocalTract: To Spectrum, VocalTractTier and the phone area
    functions of Praat's articulatory synthesis framework (Paul Boersma &
    David Weenink, praat.org); the tube model is written from the physical
    equations, the phone area data come from Praat at run time.

Changelog v2.0 (2026):
  - Hybrid system: Praat launcher + this file (was native Praat v1.0, kept as
    the numerical reference).
  - Acoustic core ported and verified: tube model = Praat ~1e-14 (complex);
    v1.0 static / dynamic outputs, articulation, resonances, bandwidths and
    Burg formants reproduced (outputs better than -280 dB).
  - Continuous audio: phase-continuous band-limited sources, real-time form of
    the v1.0 frame model (Hann overlap-add, one response per block, filter
    state never reset), latest-wins geometry mailbox, playback protection.
  - Three working modes on one shared state (Instrument, Geometry Lab,
    Gesture Studio), Classroom and Performance modes, full screen.
  - Articulatory gestures on the audio clock (200 Hz), overdub, scrub, trim,
    JSON files, transformations on geometry, Full Quality gesture render.
  - Praat session in the AMC convention (manifest, float WAV, done.tsv last,
    error.txt, alive.txt, zero residue).
"""
from __future__ import annotations

import json
import math
import os
import sys
import threading
import time
import traceback

import numpy as np

APP_NAME = "Interactive Vocal Tract Lab"
APP_VERSION = "2.0"
N_SEC = 40

# ---------------------------------------------------------------------------
# 1. ACOUSTIC MODEL
# ---------------------------------------------------------------------------
C_SOUND = 353.0          # m/s     constants of Praat's VocalTract model
RHO = 1.14               # kg/m3
MU = 1.86e-5             # viscosity
LAMBDA_ = 0.0055         # heat conduction coefficient
CP = 240.0               # specific heat
ETA = 1.4                # adiabatic constant
SHAPE = 2.0              # perimeter shape factor
GLOTTAL_DAMPING = 0.1


def tube_D(area_cm2, length_cm, freqs, glottal_damping=GLOTTAL_DAMPING,
           radiation=True, losses=True):
    """Chain-matrix product of a lossy transmission-line tube.

    Section k is a uniform line with series impedance per unit length
        Z = P/A^2 * R0 (1 + j) + j w rho / A     (boundary layer + inertance)
    and shunt admittance
        Y = P * G0 + j w A / (rho c^2)           (heat conduction + compliance)
    with perimeter P = shape * 2 sqrt(pi A), R0 ~ sqrt(w), G0 ~ sqrt(w).
    Glottis: admittance g*A1/(rho c). Lips: piston radiation impedance
    rho c / A_N (ka^2/2 + j 8 ka / (3 pi)).
    Returns D(f); the volume-velocity transfer function is H = 1/D.
    """
    a = np.asarray(area_cm2, float) * 1e-4
    dx = length_cm / 100.0 / len(a)
    w = 2 * np.pi * np.asarray(freqs, float)
    if losses:
        r0 = math.sqrt(MU * RHO / 2) * np.sqrt(w)
        g0 = (ETA - 1) / (RHO * C_SOUND ** 2) * math.sqrt(LAMBDA_ / (2 * CP * RHO)) * np.sqrt(w)
    else:
        r0 = g0 = np.zeros_like(w)
    c = np.full(w.shape, glottal_damping * a[0] / (RHO * C_SOUND), complex)
    d = np.ones(w.shape, complex)
    for ak in a:
        per = SHAPE * 2 * math.sqrt(math.pi * ak)
        zs = per / ak ** 2 * r0 * (1 + 1j) + 1j * w * RHO / ak
        ys = per * g0 + 1j * w * ak / (RHO * C_SOUND ** 2)
        gam = np.sqrt(zs * ys)
        zc = gam / ys
        e = 0.5 * np.exp(gam * dx)
        ei = 0.25 / e
        sh, ch = e - ei, e + ei
        c, d = c * ch + d * sh / zc, d * ch + zc * c * sh
    if radiation:
        ka = w * math.sqrt(a[-1] / math.pi) / C_SOUND
        z = RHO * C_SOUND / a[-1]
        d = d + c * (z * ka * ka / 2 + 1j * z * 8 * ka / 3 / math.pi)
    return d


def praat_grid(n, fmax):
    """Grid of VocalTract: To Spectrum: f_i = (i - 0.9999) fmax/(n-1)."""
    return (np.arange(1, n + 1) - 0.9999) * fmax / (n - 1)


def transfer(area_cm2, length_cm, n, fmax, **kw):
    """Complex H(f) = 1/D on Praat's grid (physical volume-velocity ratio)."""
    return 1.0 / tube_D(area_cm2, length_cm, praat_grid(n, fmax), **kw)


def praat_vt_spectrum(area_cm2, length_cm, n, fmax, **kw):
    """Exactly what Praat's VocalTract: To Spectrum returns: 0.02*conj(H)."""
    return 0.02 * np.conj(transfer(area_cm2, length_cm, n, fmax, **kw))


def tf_db(H):
    return 10 * np.log10(np.abs(H) ** 2 + 1e-30)


def peaks_from_db(db, df, nmax=5, prom=0.3):
    """v1.0 peaksFromSpectrum: local maxima with >= 0.3 dB prominence,
    parabolic refinement, -3 dB bandwidth only inside the peak's own valleys
    (NaN when not measurable - never invented)."""
    db = np.asarray(db)
    nn = len(db)
    d1 = db[1:-1]
    cand = (np.nonzero((d1 > db[:-2]) & (d1 >= db[2:]))[0] + 1)[:400]
    f, b = [], []
    for ci, i in enumerate(cand):
        if len(f) >= nmax:
            break
        lo = 0 if ci == 0 else cand[ci - 1]
        hi = nn - 1 if ci == len(cand) - 1 else cand[ci + 1]
        lv = db[lo:i + 1].min()
        rv = db[i:hi + 1].min()
        if db[i] - max(lv, rv) < prom:
            continue
        y0, y1, y2 = db[i - 1], db[i], db[i + 1]
        den = y0 - 2 * y1 + y2
        dd = 0.5 * (y0 - y2) / den if den < 0 else 0.0
        f.append((i + 1 - 0.9999 + dd) * df)
        lev = y1 - 3
        fl = fr = None
        j = i - 1
        while j >= max(lo, 0):
            if db[j] <= lev:
                fl = (j + 1 - 0.9999 + (lev - db[j]) / (db[j + 1] - db[j])) * df
                break
            j -= 1
        j = i + 1
        while j <= min(hi, nn - 1):
            if db[j] <= lev:
                fr = (j - 0.9999 + (db[j - 1] - lev) / (db[j - 1] - db[j])) * df
                break
            j += 1
        b.append(fr - fl if (fl is not None and fr is not None) else float("nan"))
    return np.array(f), np.array(b)


def analyse_tf(area, L, fmax=8000.0, n=6401):
    """Display transfer function + resonances (v1.0 computeTF)."""
    H = transfer(area, L, n, fmax)
    db = tf_db(H)
    f, b = peaks_from_db(db, fmax / (n - 1))
    return H, db, f, b


# ---------------------------------------------------------------------------
# 2. GEOMETRY
# ---------------------------------------------------------------------------
class Limits:
    def __init__(self, creative=False):
        self.creative = bool(creative)
        if creative:
            self.a_min, self.a_max, self.l_min, self.l_max = 0.01, 80.0, 4.0, 60.0
        else:
            self.a_min, self.a_max, self.l_min, self.l_max = 0.05, 30.0, 8.0, 30.0


GEO_NAMES = ["A /a/", "E /e/", "I /i/", "O /o/", "U /u/", "Neutral tract", "Uniform tube",
             "Double Constriction", "Narrow Pharynx", "Wide Pharynx", "Extreme Lip Constriction",
             "Long Tract", "Short Tract", "Multiple Cavities", "Alternating Narrow/Wide"]
PARAM_NAMES = ["Tongue back/front", "Tongue height", "Tongue constriction", "Jaw opening",
               "Lip opening", "Lip protrusion", "Pharynx constriction"]
PARAM_RANGE = [(-1, 1), (-1, 1), (0, 1), (-1, 1), (-1, 1), (0, 1), (-1, 1)]
PHONES_NEEDED = ["a", "e", "i", "o", "u", "ka"]


def load_phones(session_phones=None):
    """Native Praat phone area functions (cm2). Taken from the Praat session
    manifest when launched from Praat, otherwise from Parselmouth."""
    if session_phones:
        return {k: np.asarray(v, float) for k, v in session_phones.items()}
    try:
        from parselmouth.praat import call
    except ImportError as exc:
        raise RuntimeError("Praat's phone area functions are needed: start the lab from Praat "
                           "or install praat-parselmouth") from exc
    out = {}
    for ph in PHONES_NEEDED:
        vt = call("Create Vocal Tract from phone", ph)
        out[ph] = call(vt, "To Matrix").values[0] * 1e4
    return out


def resample_area_preserving(native_cm2, n_out=N_SEC):
    """v1.0 phoneGeometry: mean of the native piecewise-constant tube over
    each new section (exact interval integration)."""
    nat = np.asarray(native_cm2, float)
    n = len(nat)
    edges = np.arange(n + 1)
    out = np.empty(n_out)
    for i in range(n_out):
        lo, hi = i * n / n_out, (i + 1) * n / n_out
        ov = np.clip(np.minimum(hi, edges[1:]) - np.maximum(lo, edges[:-1]), 0, None)
        out[i] = np.sum(ov * nat) / (hi - lo)
    return out


def neutral_base():
    u = (np.arange(N_SEC) + 0.5) / N_SEC
    return 3.4 - 1.8 * np.exp(-0.5 * (u / 0.045) ** 2), 17.5


def preset_geometry(k, lim, phones):
    """v1.0 setPreset (k = 1..15) -> (base area cm2, base length cm)."""
    if k <= 5:
        nat = np.asarray(phones["aeiou"[k - 1]])
        base = np.clip(resample_area_preserving(nat), lim.a_min, lim.a_max)
        L0 = len(nat) * 0.5
    elif k in (6, 12, 13):
        base, L0 = neutral_base()
        L0 = {6: L0, 12: 26.0, 13: 11.0}[k]
    elif k == 7:
        base, L0 = np.full(N_SEC, 3.0), 17.5
    else:
        L0 = 17.5
        u = (np.arange(N_SEC) + 0.5) / N_SEC
        g = lambda m, s: np.exp(-0.5 * ((u - m) / s) ** 2)
        la = np.full(N_SEC, math.log(4.0))
        if k == 8:
            la = la - 2.6 * g(0.32, 0.05) - 2.6 * g(0.76, 0.05)
        elif k == 9:
            la = la - 1.9 * g(0.25, 0.10) + 0.45 * g(0.72, 0.14)
        elif k == 10:
            la = la + 0.95 * g(0.25, 0.11) - 1.1 * g(0.78, 0.09)
        elif k == 11:
            la = la - 4.0 * g(0.99, 0.035)
        elif k == 14:
            la = math.log(2.2) + 1.25 * np.cos(2 * np.pi * 4 * u)
        elif k == 15:
            blk = np.arange(N_SEC) // 2
            la = np.where(blk % 2 == 0, math.log(0.8), math.log(8.0))
        base = np.clip(np.exp(la), lim.a_min, lim.a_max)
    return base, float(np.clip(L0, lim.l_min, lim.l_max))


def phone_base(ph, lim, phones):
    nat = np.asarray(phones[ph])
    return np.clip(resample_area_preserving(nat), lim.a_min, lim.a_max), \
        float(np.clip(len(nat) * 0.5, lim.l_min, lim.l_max))


def articulate(base, L0, par, lim):
    """v1.0 articulate. par = [tongue pos, tongue height, tongue constriction,
    jaw, lip opening, lip protrusion, pharynx constriction]."""
    p, h, c, jaw, lip, pro, ph = [float(v) for v in par]
    L = float(np.clip(L0 + 1.5 * pro, lim.l_min, lim.l_max + 1.5))
    xcm = (np.arange(N_SEC) + 0.5) * L / N_SEC
    j = np.minimum(N_SEC, np.floor(xcm / L0 * N_SEC).astype(int) + 1)
    a = np.where(xcm <= L0, base[np.clip(j - 1, 0, N_SEC - 1)], base[-1])
    u = xcm / L
    xc = 0.53 + 0.25 * p
    g = lambda m, s: np.exp(-0.5 * ((u - m) / s) ** 2)
    la = np.log(a) - 1.4 * h * g(xc, 0.13) - 2.0 * c * g(xc, 0.04)
    if p > 0 and h > 0:
        la = la + 0.7 * h * p * g(0.22, 0.10)
    elif p < 0 and h > 0:
        la = la + 0.7 * h * (-p) * g(0.86, 0.07)
    ramp = np.clip((u - 0.55) / 0.30, 0, 1)
    ramp = ramp * ramp * (3 - 2 * ramp)
    la = (la + 0.6 * jaw * ramp + 1.4 * lip * g(1.0, 0.045) - 1.6 * pro * g(1.0, 0.06)
          - 1.3 * ph * g(0.22, 0.08))
    return np.clip(np.exp(la), lim.a_min, lim.a_max), L


def find_constriction(area):
    """v1.0 findConstriction: narrowest section (glottal one excluded),
    'active' only if < 0.5 x median area."""
    i = 1 + int(np.argmin(area[1:]))
    med = np.sort(area)[int(round(N_SEC / 2)) - 1]
    return i, bool(area[i] < 0.5 * med)


def geometry_at(t, keys, keyL, transition, cyclic, smooth, lim):
    """v1.0 geometryAt: linear or Catmull-Rom interpolation of AREA FUNCTIONS
    (and lengths) between keyframes."""
    nk = len(keys)
    if nk == 1:
        return np.array(keys[0], float), float(keyL[0])
    u = t / transition
    if cyclic:
        u = u - math.floor(u)
        nseg = nk
    else:
        u = min(max(u, 0.0), 1.0)
        nseg = nk - 1
    pp = u * nseg
    jj = min(nseg - 1, int(math.floor(pp)))
    f = pp - jj
    i1, i2, i0, i3 = jj + 1, jj + 2, jj, jj + 3
    if cyclic:
        i1, i2 = (i1 - 1) % nk + 1, (i2 - 1) % nk + 1
        i0, i3 = (i0 - 1 + nk) % nk + 1, (i3 - 1) % nk + 1
    else:
        i0, i3, i2 = max(1, i0), min(nk, i3), min(nk, i2)
    P1, P2 = np.asarray(keys[i1 - 1]), np.asarray(keys[i2 - 1])
    if smooth:
        P0, P3 = np.asarray(keys[i0 - 1]), np.asarray(keys[i3 - 1])
        t1, t2 = f, f * f
        t3 = t2 * f
        A = 0.5 * (2 * P1 + (P2 - P0) * t1 + (2 * P0 - 5 * P1 + 4 * P2 - P3) * t2
                   + (3 * P1 - P0 - 3 * P2 + P3) * t3)
        l0, l1, l2, l3 = keyL[i0 - 1], keyL[i1 - 1], keyL[i2 - 1], keyL[i3 - 1]
        L = 0.5 * (2 * l1 + (l2 - l0) * t1 + (2 * l0 - 5 * l1 + 4 * l2 - l3) * t2
                   + (3 * l1 - l0 - 3 * l2 + l3) * t3)
    else:
        A = (1 - f) * P1 + f * P2
        L = (1 - f) * keyL[i1 - 1] + f * keyL[i2 - 1]
    return np.clip(A, lim.a_min, lim.a_max), float(np.clip(L, lim.l_min, lim.l_max + 1.5))


# ---------------------------------------------------------------------------
# 3. OFFLINE ("FULL QUALITY") ENGINE - exact ports of v1.0
# ---------------------------------------------------------------------------
def filter_static(x, fs, area, L, tail_s=0.0):
    """v1.0 filterStatic: one zero-padded FFT (linear convolution). With
    tail_s > 0 the acoustic decay continues beyond the end of the source."""
    n = len(x)
    n_out = n + int(round(tail_s * fs))
    pad = int(round(0.35 * fs))
    nfft = int(2 ** math.ceil(math.log2(max(n_out, n + pad))))
    X = np.fft.rfft(x, nfft)
    Y = X * transfer(area, L, nfft // 2 + 1, fs / 2)
    Y[0] = Y[0].real
    Y[-1] = Y[-1].real
    return np.fft.irfft(Y, nfft)[:n_out]


def filter_dynamic(x, fs, geom_fn, hop_s=0.010, tail_s=0.0, progress=None, cancel=None):
    """v1.0 filterDynamic: 50 %-overlap periodic Hann frames; each windowed
    frame is convolved (zero-padded => linear) with H of the geometry at the
    frame centre and overlap-added. Periodic Hann at 50 % sums to one, so a
    constant geometry reproduces filter_static."""
    n = len(x)
    n_out = n + int(round(tail_s * fs))
    hop = int(round(hop_s * fs))
    w = 2 * hop
    nf = int(2 ** math.ceil(math.log2(w + round(0.16 * fs))))
    y = np.zeros(n_out)
    win = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(w) / w)
    n_frames = int(math.ceil(n / hop)) + 1
    last_key = None
    H = None
    for k in range(1, n_frames + 1):
        s0 = (k - 2) * hop
        A, L = geom_fn((s0 + hop) / fs)
        key = (A.tobytes(), L)
        if key != last_key:
            H = transfer(A, L, nf // 2 + 1, fs / 2)
            last_key = key
        seg = np.zeros(nf)
        i0, i1 = max(0, s0), min(n, s0 + w)
        if i1 > i0:
            seg[i0 - s0:i1 - s0] = x[i0:i1] * win[i0 - s0:i1 - s0]
        Y = np.fft.rfft(seg) * H
        Y[0] = Y[0].real
        Y[-1] = Y[-1].real
        yf = np.fft.irfft(Y, nf)
        a0, a1 = max(0, s0), min(n_out, s0 + nf)
        if a1 > a0:
            y[a0:a1] += yf[a0 - s0:a1 - s0]
        if progress and k % 50 == 0:
            progress(k / n_frames)
        if cancel is not None and cancel.is_set():
            return None
    return y


# ---------------------------------------------------------------------------
# 4. EXCITATION SOURCES (shared by Live Preview and Full Quality render)
# ---------------------------------------------------------------------------
SOURCE_NAMES = ["Glottal-like pulse", "Sawtooth", "Pulse train", "White noise", "Pink noise",
                "Breath-like noise", "Mixed pulse + noise", "Impulse", "External Sound"]


def glottal_cycle(n=16384, open_phase=0.7, collision_phase=0.03, p1=3.0, p2=4.0):
    """One period of Praat's PointProcess: To Sound (phonation) waveform
    (flow derivative, same parameters as v1.0), sampled on n points with the
    excitation instant at phase 0. Its shape scales with the period."""
    xmax_flow = (p1 / p2) ** (1.0 / (p2 - p1))
    xl, xr = xmax_flow, 1.0
    re = open_phase
    if collision_phase > 0:
        for _ in range(50):
            xm = 0.5 * (xl + xr)
            gm = xm ** p1 - xm ** p2
            gd = p1 * xm ** (p1 - 1) - p2 * xm ** (p2 - 1)
            if -gm / gd > collision_phase / open_phase:
                xl = xm
            else:
                xr = xm
            re = xm * open_phase
    te = re                      # in periods
    tau = np.arange(n) / n       # time after the excitation instant, periods
    y = np.zeros(n)
    xe = te / open_phase
    flow = open_phase * (xe ** p1 - xe ** p2)
    fd = p1 * xe ** (p1 - 1) - p2 * xe ** (p2 - 1)
    if flow > 0:
        ta = -flow / fd
        m = tau <= 20 * ta
        y[m] += fd * np.exp(-tau[m] / ta)
    ph = (tau - (1 - te)) / open_phase       # open phase of the NEXT cycle
    m = ph > 0
    y[m] += p1 * ph[m] ** (p1 - 1) - p2 * ph[m] ** (p2 - 1)
    return y


class WavetableBank:
    """Band-limited single-cycle tables (one per harmonic limit) for the
    periodic sources; spectral tilt is applied per harmonic, every table is
    normalised to RMS 1 so the source level does not depend on F0."""
    LEVELS = [1024, 724, 512, 362, 256, 181, 128, 90, 64, 45, 32, 22, 16, 11, 8, 5, 3, 2, 1]

    def __init__(self, kind, tilt_db_oct=0.0, size=8192):
        self.kind, self.tilt, self.size = kind, tilt_db_oct, size
        kmax = self.LEVELS[0]
        k = np.arange(1, kmax + 1)
        if kind == 0:          # glottal
            C = np.fft.rfft(glottal_cycle())[1:kmax + 1]
        elif kind == 1:        # sawtooth: sum sin(k x)/k
            C = -1j / k
        else:                  # band-limited pulse train: sum cos(k x)
            C = np.ones(kmax, complex)
        self.C = C
        self.tables = []
        for K in self.LEVELS:
            spec = np.zeros(size // 2 + 1, complex)
            kk = k[:K]
            g = np.ones(K)
            if tilt_db_oct != 0:
                g = (kk / 1.0) ** (tilt_db_oct / 6.0206)       # relative to F0
            spec[1:K + 1] = C[:K] * g
            tab = np.fft.irfft(spec, size)
            tab /= np.sqrt(np.mean(tab ** 2)) + 1e-30
            self.tables.append(np.concatenate([tab, tab[:3]]))   # wrap for cubic

    def level_for(self, f0, fs):
        kmax = int(0.45 * fs / max(f0, 1.0))
        for i, K in enumerate(self.LEVELS):
            if K <= kmax:
                return i
        return len(self.LEVELS) - 1

    def read(self, level, phase):
        """Cubic (Catmull-Rom) read at phase in cycles (array)."""
        tab = self.tables[level]
        pos = (phase - np.floor(phase)) * self.size
        i = pos.astype(np.int64)
        fr = pos - i
        y0 = tab[(i - 1) % self.size]
        y1 = tab[i]
        y2 = tab[i + 1]
        y3 = tab[i + 2]
        return y1 + 0.5 * fr * (y2 - y0 + fr * (2 * y0 - 5 * y1 + 4 * y2 - y3 + fr * (3 * (y1 - y2) + y3 - y0)))


class Source:
    """Stateful excitation generator. render(n) returns n samples with
    continuous oscillator phase, continuous noise (no repeated buffers) and
    smoothed parameter changes. Thread-safe parameter setters."""

    PINK_B = np.array([0.049922035, -0.095993537, 0.050612699, -0.004408786])
    PINK_A = np.array([1.0, -2.494956002, 2.017265875, -0.522189400])

    def __init__(self, fs, seed=None):
        from scipy.signal import lfilter, lfilter_zi
        self._lfilter = lfilter
        self.fs = fs
        self.kind = 0
        self.f0 = 120.0
        self.level_db = -26.0
        self.tilt = 0.0
        self.pnr = 20.0
        self.rng = np.random.default_rng(seed)
        self.phase = 0.0
        self.cur_f0 = 120.0
        self.cur_gain = 10 ** (-26 / 20)
        self.banks = {}
        self._bank_key = None
        self._level = None
        self.zi_pink = lfilter_zi(self.PINK_B, self.PINK_A) * 0
        self._hp_zi = np.zeros(1)
        self.pink_rms = 1.0
        self.breath_rms = 1.0
        self._calibrate_pink()
        self.ext = None            # external buffer (float64 mono)
        self.ext_pos = 0
        self.ext_playing = True
        self.loop_on = False
        self.loop_a = 0
        self.loop_b = 0
        self.loop_xfade = int(0.010 * fs)
        self.impulse_pending = False
        self.impulse_every = 0.0
        self._imp_count = 0
        self.lock = threading.Lock()

    def _calibrate_pink(self):
        rng = np.random.default_rng(1)
        y = self._lfilter(self.PINK_B, self.PINK_A, rng.standard_normal(int(self.fs * 4)))
        self.pink_rms = float(np.sqrt(np.mean(y[int(self.fs):] ** 2)))
        saved = (self.rng, self.zi_pink.copy(), self.phase)
        self.rng = np.random.default_rng(2)
        self.breath_rms = 1.0
        b = self._breath(int(self.fs * 4))
        self.breath_rms = float(np.sqrt(np.mean(b[int(self.fs):] ** 2)))
        self.rng, self.zi_pink, self.phase = saved
        self._hp_zi = np.zeros(1)

    def set_params(self, **kw):
        with self.lock:
            for k, v in kw.items():
                setattr(self, k, v)

    def set_external(self, buf):
        with self.lock:
            self.ext = None if buf is None else np.asarray(buf, float)
            self.ext_pos = 0
            self.loop_a, self.loop_b = 0, 0 if buf is None else len(buf)

    def _bank(self, kind):
        key = (kind, round(self.tilt, 3))
        if key not in self.banks:
            if len(self.banks) > 12:
                self.banks.clear()
            self.banks[key] = WavetableBank(kind, self.tilt)
        return self.banks[key]

    def _periodic(self, n, kind):
        f0_target = float(np.clip(self.f0, 20.0, 0.45 * self.fs))
        f0 = np.linspace(self.cur_f0, f0_target, n + 1)[1:]   # glide within the block
        self.cur_f0 = f0_target
        inc = f0 / self.fs
        ph = self.phase + np.cumsum(inc)
        self.phase = float(ph[-1] - math.floor(ph[-1]))
        bank = self._bank(kind)
        lev = bank.level_for(max(f0[0], f0[-1]), self.fs)
        y = bank.read(lev, ph)
        key = (kind, round(self.tilt, 3))
        if self._level is not None and (self._level != lev or self._bank_key != key):
            old_bank = self.banks.get(self._bank_key, bank)
            old_lev = min(self._level, len(old_bank.tables) - 1)
            yo = old_bank.read(old_lev, ph)
            r = 0.5 - 0.5 * np.cos(np.pi * (np.arange(n) + 1) / n)
            y = yo * (1 - r) + y * r
        self._level, self._bank_key = lev, key
        return y, ph

    def _noise(self, n, pink=False):
        w = self.rng.standard_normal(n)
        if not pink:
            return w
        y, self.zi_pink = self._lfilter(self.PINK_B, self.PINK_A, w, zi=self.zi_pink)
        return y / self.pink_rms

    def _external(self, n):
        out = np.zeros(n)
        if self.ext is None or not self.ext_playing or len(self.ext) == 0:
            return out
        buf = self.ext
        filled = 0
        while filled < n:
            end = self.loop_b if self.loop_on else len(buf)
            if self.ext_pos >= end:
                if self.loop_on and self.loop_b - self.loop_a > 2 * self.loop_xfade:
                    self.ext_pos = self.loop_a + self.loop_xfade
                else:
                    self.ext_playing = False
                    break
            take = min(n - filled, end - self.ext_pos)
            seg = buf[self.ext_pos:self.ext_pos + take].copy()
            if self.loop_on and self.loop_b - self.loop_a > 2 * self.loop_xfade:
                # seamless loop: the last loop_xfade samples cross-fade into
                # the loop start (equal-gain, both sides are the same source)
                x0 = end - self.loop_xfade
                idx = np.arange(self.ext_pos, self.ext_pos + take)
                m = idx >= x0
                if m.any():
                    r = (idx[m] - x0 + 1) / (self.loop_xfade + 1)
                    seg[m] = seg[m] * (1 - r) + buf[self.loop_a + (idx[m] - x0)] * r
            out[filled:filled + take] = seg
            filled += take
            self.ext_pos += take
        return out

    def render(self, n):
        with self.lock:
            kind = self.kind
            g_target = 10 ** (self.level_db / 20)
            gain = np.linspace(self.cur_gain, g_target, n + 1)[1:]
            self.cur_gain = g_target
            if kind in (0, 1, 2):
                y, _ = self._periodic(n, kind)
                return y * gain
            if kind == 3:
                return self._noise(n) * gain
            if kind == 4:
                return self._noise(n, pink=True) * gain
            if kind == 5:
                return self._breath(n) * gain
            if kind == 6:
                p, _ = self._periodic(n, 0)
                nz = self._noise(n) * 10 ** (-self.pnr / 20)
                return (p + nz) / math.sqrt(1 + 10 ** (-self.pnr / 10)) * gain
            if kind == 7:
                y = np.zeros(n)
                if self.impulse_every > 0:
                    per = int(self.impulse_every * self.fs)
                    for i in range(n):
                        if self._imp_count % per == 0:
                            y[i] = 1.0
                        self._imp_count += 1
                if self.impulse_pending:
                    y[0] = 1.0
                    self.impulse_pending = False
                return y
            return self._external(n)

    def _breath(self, n):
        """Breath-like noise: pink noise, one-pole high-pass (~400 Hz) and
        pitch-synchronous gating 0.55 + 0.45 cos(2 pi phase) at F0 (as in
        v1.0), normalised to RMS 1 by a measured calibration."""
        y = self._noise(n, pink=True)
        a = math.exp(-2 * math.pi * 400 / self.fs)
        hp, self._hp_zi = self._lfilter([a, -a], [1, -a], y, zi=self._hp_zi)
        f0 = float(np.clip(self.f0, 20, 0.45 * self.fs))
        ph = self.phase + np.cumsum(np.full(n, f0 / self.fs))
        self.phase = float(ph[-1] - math.floor(ph[-1]))
        self.cur_f0 = f0
        return hp * (0.55 + 0.45 * np.cos(2 * np.pi * ph)) / self.breath_rms


def render_source_offline(fs, n, params, ext=None, seed=31415):
    """Full-length excitation with the live generator (block-wise, so the
    signal is bit-identical to what a live session with the same parameter
    history produces). params: dict for Source.set_params."""
    s = Source(fs, seed=seed)
    s.set_params(**params)
    s.cur_f0 = s.f0
    s.cur_gain = 10 ** (s.level_db / 20)
    if ext is not None:
        s.set_external(ext)
    out = np.empty(n)
    B = 1024
    for i in range(0, n, B):
        out[i:i + B] = s.render(min(B, n - i))
    if params.get("kind", 0) == 7 and n > 0 and not params.get("impulse_every"):
        out[:] = 0
        out[int(round(0.005 * fs))] = 1.0
    return out



# ---------------------------------------------------------------------------
# 5. LIVE ENGINE
# ---------------------------------------------------------------------------
class LiveResponse:
    """Geometry -> frequency response for the live frame filter.

    D(f) of the tube is smooth (H = 1/D carries the peaks), so for speed it is
    evaluated on a grid `decim` times coarser, its propagation-delay phase
    exp(-j w L/c) is removed, it is cubic-interpolated to the frame grid and
    the delay is restored (measured error at decim 8: <= 0.003 dB, complex
    -95 dB or better). The impulse response is then shifted by `pre` samples
    so the small band-limiting precursor that the sampled lossy tube response
    has before t = 0 (v1.0 keeps it) is kept as well; it is truncated to
    ir_len + pre samples with a 5 % raised-cosine end."""

    def __init__(self, fs, nf, ir_len, pre=64, decim=8):
        from scipy.interpolate import CubicSpline
        self._cs = CubicSpline
        self.fs, self.nf, self.ir_len, self.pre, self.decim = fs, nf, ir_len, pre, decim
        self.fine = praat_grid(nf // 2 + 1, fs / 2)
        self.coarse = praat_grid(nf // (2 * decim) + 1, fs / 2) if decim > 1 else self.fine
        nfade = max(1, int(0.05 * ir_len))
        self.fade = 0.5 + 0.5 * np.cos(np.pi * np.arange(1, nfade + 1) / nfade)

    def H(self, area, L):
        if self.decim > 1:
            Dc = tube_D(area, L, self.coarse)
            tau = (L / 100) / C_SOUND
            cs = self._cs(self.coarse, Dc * np.exp(-2j * np.pi * self.coarse * tau))
            D = cs(self.fine) * np.exp(2j * np.pi * self.fine * tau)
        else:
            D = tube_D(area, L, self.fine)
        H = 1.0 / D
        H[0] = H[0].real
        H[-1] = H[-1].real
        h = np.roll(np.fft.irfft(H, self.nf), self.pre)
        m = self.ir_len + self.pre
        h[m:] = 0
        h[m - len(self.fade):m] *= self.fade
        return np.fft.rfft(h)


class FrameFilter:
    """Real-time form of v1.0 filterDynamic: every block, the last 2*B input
    samples are windowed with a periodic Hann (50 % overlap sums to one),
    convolved (zero-padded => linear) with the response of the CURRENT
    geometry, and overlap-added. Each slice of input therefore rings out with
    the tract it entered, exactly as in v1.0; the filter state is the
    overlap-add accumulator, which is never reset - a geometry change only
    affects frames from then on. Algorithmic latency: B + pre samples."""

    def __init__(self, block, ir_len, pre=64):
        self.B = block
        self.W = 2 * block
        self.win = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(self.W) / self.W)
        self.nf = int(2 ** math.ceil(math.log2(self.W + ir_len + pre)))
        self.hist = np.zeros(self.W)
        self.acc = np.zeros(self.nf + block)
        self.H = None

    def process(self, x, H_new=None):
        if H_new is not None:
            self.H = H_new
        B = self.B
        self.hist[:B] = self.hist[B:]
        self.hist[B:] = x
        if self.H is not None:
            yf = np.fft.irfft(np.fft.rfft(self.hist * self.win, self.nf) * self.H, self.nf)
            self.acc[:self.nf] += yf
        out = self.acc[:B].copy()
        self.acc[:-B] = self.acc[B:]
        self.acc[-B:] = 0
        return out


class LatestSlot:
    """Single-slot mailbox: a writer replaces, a reader takes the newest.
    Rapid gestures can never build a backlog of outdated states."""

    def __init__(self):
        self._v = None
        self._lock = threading.Lock()
        self.dropped = 0

    def put(self, v):
        with self._lock:
            if self._v is not None:
                self.dropped += 1
            self._v = v

    def take(self):
        with self._lock:
            v, self._v = self._v, None
            return v


class Ring:
    """Lock-protected circular buffer for analysis / recording taps."""

    def __init__(self, n):
        self.buf = np.zeros(n)
        self.n = n
        self.w = 0
        self.total = 0
        self.lock = threading.Lock()

    def write(self, x):
        with self.lock:
            m = len(x)
            if m >= self.n:
                self.buf[:] = x[-self.n:]
                self.w = 0
            else:
                e = self.w + m
                if e <= self.n:
                    self.buf[self.w:e] = x
                else:
                    k = self.n - self.w
                    self.buf[self.w:] = x[:k]
                    self.buf[:m - k] = x[k:]
                self.w = e % self.n
            self.total += m

    def last(self, m):
        with self.lock:
            m = min(m, self.n)
            i = (self.w - m) % self.n
            if i + m <= self.n:
                return self.buf[i:i + m].copy(), self.total
            return np.concatenate([self.buf[i:], self.buf[:(i + m) % self.n]]), self.total


class SimulatedStream(threading.Thread):
    """TEST ONLY (IVTL_SIM_AUDIO=1): calls the real callback at real-time pace
    without an audio device. A block that finishes after its deadline is
    counted as a simulated underrun - this measures Python/GIL contention
    with the GUI, NOT a real device's behaviour."""

    def __init__(self, eng):
        super().__init__(daemon=True)
        self.eng = eng
        self.stop_flag = False
        self.latency = 0.0

    def run(self):
        e = self.eng
        T = e.block / e.fs
        nxt = time.perf_counter() + T
        while not self.stop_flag:
            e.process_block(e.block)
            now = time.perf_counter()
            if now > nxt + T:
                e.underruns += 1
                nxt = now
            nxt += T
            d = nxt - time.perf_counter()
            if d > 0:
                time.sleep(d)

    def stop(self):
        self.stop_flag = True


class AudioEngine:
    """Continuous engine: source -> partitioned convolution -> monitor.
    The callback only does: source block, at most one IR swap (cross-fade),
    convolution, level protection of the PLAYBACK copy, ring-buffer taps.
    No transfer functions, no Burg analysis, no GUI calls."""

    def __init__(self, fs=48000, block=256, ir_len=8192, pre=128):
        self.fs = fs
        self.block = block
        self.ir_len = ir_len
        self.pre = pre
        self.source = Source(fs)
        self.conv = FrameFilter(block, ir_len, pre)
        self.response = LiveResponse(fs, self.conv.nf, ir_len, pre)
        self.ir_slot = LatestSlot()
        self.out_ring = Ring(int(fs * 8))
        self.src_ring = Ring(int(fs * 8))
        self.clock = 0                 # samples rendered since start
        self.monitor_filtered = True
        self.level_match = False
        self.master_db = 0.0
        self.mute = False
        self.prot_gain = 1.0           # playback protection (copy only)
        self.prot_events = 0
        self.underruns = 0
        self.cb_times = []
        self.ir_swaps = 0
        self.last_swap_clock = 0
        self.pending_mark = None       # (t_request_monotonic, label) for latency
        self.latency_log = []
        self.recording = None          # list of raw output blocks when recording audio
        self.stream = None
        self.device_latency = None
        self.block_time = time.perf_counter()
        self.playback = None           # (buffer, pos) one-shot playback of renders
        self.playback_raw = None
        self.lock = threading.Lock()

    def play_buffer(self, y, x=None):
        """One-shot playback of a rendered buffer (experiments, Full Quality
        renders) through the same monitor / protection path."""
        self.playback = [np.asarray(y, float), 0, None if x is None else np.asarray(x, float)]

    def stop_buffer(self):
        self.playback = None

    # -- processing (also used by the offline simulator and the benchmark) --
    def process_block(self, n):
        t0 = time.perf_counter()
        pb = self.playback
        if pb is not None:
            buf, pos, xb = pb
            y = np.zeros(n)
            m = max(0, min(n, len(buf) - pos))
            y[:m] = buf[pos:pos + m]
            x = np.zeros(n)
            if xb is not None:
                mx = max(0, min(n, len(xb) - pos))
                x[:mx] = xb[pos:pos + mx]
            pb[1] = pos + n
            if pb[1] >= len(buf):
                self.playback = None
            self.src_ring.write(x)
            self.out_ring.write(y)
            return self._monitor(y, x, n, t0, None)
        x = self.source.render(n)
        newH = self.ir_slot.take()
        mark = None
        if newH is not None:
            H, mark = newH
            y = self.conv.process(x, H)
            self.ir_swaps += 1
            self.last_swap_clock = self.clock
        else:
            y = self.conv.process(x)
        self.src_ring.write(x)
        self.out_ring.write(y)
        if self.recording is not None:
            self.recording.append((x.copy(), y.copy()))
        return self._monitor(y, x, n, t0, mark)

    def _monitor(self, y, x, n, t0, mark):
        mon = y if self.monitor_filtered else x
        g = 10 ** (self.master_db / 20)
        if self.level_match:
            r = math.sqrt(float(np.mean(mon * mon)) + 1e-12)
            g *= min(30.0, 0.1 / r) if r > 1e-6 else 1.0
        out = mon * g
        pk = float(np.max(np.abs(out))) if n else 0.0
        target = 1.0 if pk * self.prot_gain <= 0.98 else 0.98 / max(pk, 1e-9)
        if target < self.prot_gain:
            gains = np.linspace(self.prot_gain, target, n)
            self.prot_gain = target
            self.prot_events += 1
        else:
            nxt = min(1.0, self.prot_gain * (1 + 2.0 * n / self.fs))   # ~6 dB/s release
            gains = np.linspace(self.prot_gain, nxt, n)
            self.prot_gain = nxt
        out = np.clip(out * gains, -1.0, 1.0)
        if self.mute:
            out[:] = 0
        if mark is not None:
            self.latency_log.append((mark, time.monotonic(), self.clock))
            if len(self.latency_log) > 2000:
                self.latency_log = self.latency_log[-1000:]
        self.clock += n
        self.block_time = t0
        dt = time.perf_counter() - t0
        self.cb_times.append(dt)
        if len(self.cb_times) > 4000:
            self.cb_times = self.cb_times[-2000:]
        return out

    def _callback(self, outdata, frames, time_info, status):
        if status.output_underflow:
            self.underruns += 1
        try:
            outdata[:, 0] = self.process_block(frames)
            if outdata.shape[1] > 1:
                outdata[:, 1:] = outdata[:, :1]
        except Exception:
            outdata[:] = 0
            traceback.print_exc()

    def start(self, device=None, latency="low"):
        if self.stream is not None:
            return
        if os.environ.get("IVTL_SIM_AUDIO"):
            self.stream = SimulatedStream(self)
            self.stream.start()
            return
        import sounddevice as sd
        self.stream = sd.OutputStream(samplerate=self.fs, blocksize=self.block, channels=2,
                                      dtype="float32", callback=self._callback,
                                      device=device, latency=latency)
        self.stream.start()
        try:
            self.device_latency = float(self.stream.latency)
        except Exception:
            self.device_latency = None

    def stop(self):
        if isinstance(self.stream, SimulatedStream):
            self.stream.stop()
            self.stream = None
            return
        if self.stream is not None:
            try:
                self.stream.stop()
                self.stream.close()
            finally:
                self.stream = None

    @property
    def running(self):
        return self.stream is not None

    def stats(self):
        t = np.array(self.cb_times[-1000:]) if self.cb_times else np.zeros(1)
        budget = self.block / self.fs
        return dict(mean_ms=1000 * t.mean(), max_ms=1000 * t.max(), p99_ms=1000 * np.percentile(t, 99),
                    load=t.mean() / budget, underruns=self.underruns, swaps=self.ir_swaps,
                    prot=self.prot_gain < 0.999, prot_events=self.prot_events,
                    device_latency=self.device_latency, block_ms=1000 * budget)


# ---------------------------------------------------------------------------
# 6. SHARED INSTRUMENT STATE (one acoustic state for all working modes)
# ---------------------------------------------------------------------------
class InstrumentState:
    """Authoritative geometry: base area function, articulatory parameters,
    base length, locked sections; undo/redo of geometry edits."""

    def __init__(self, phones, creative=False):
        self.lim = Limits(creative)
        self.phones = phones
        self.base, self.L0 = preset_geometry(1, self.lim, phones)
        self.par = np.zeros(7)
        self.locked = np.zeros(N_SEC, bool)
        self.preset_name = GEO_NAMES[0]
        self.undo_stack, self.redo_stack = [], []
        self.frozen = False
        self.version = 0
        self.lock = threading.RLock()
        self.override = None     # (area, L) while a gesture is playing / scrubbing

    def snapshot(self):
        with self.lock:
            return self.base.copy(), self.L0, self.par.copy()

    def push_undo(self):
        with self.lock:
            self.undo_stack.append(self.snapshot() + (self.preset_name,))
            self.undo_stack = self.undo_stack[-200:]
            self.redo_stack.clear()

    def undo(self):
        with self.lock:
            if not self.undo_stack:
                return False
            self.redo_stack.append(self.snapshot() + (self.preset_name,))
            self.base, self.L0, self.par, self.preset_name = self.undo_stack.pop()
            self.version += 1
            return True

    def redo(self):
        with self.lock:
            if not self.redo_stack:
                return False
            self.undo_stack.append(self.snapshot() + (self.preset_name,))
            self.base, self.L0, self.par, self.preset_name = self.redo_stack.pop()
            self.version += 1
            return True

    def geometry(self):
        """Current (area, length) actually used by the acoustics."""
        with self.lock:
            if self.override is not None:
                return self.override
            return articulate(self.base, self.L0, self.par, self.lim)

    def set_preset(self, k):
        with self.lock:
            self.base, self.L0 = preset_geometry(k, self.lim, self.phones)
            self.par[:] = 0
            self.preset_name = GEO_NAMES[k - 1]
            self.version += 1

    def set_geometry(self, area, L, name):
        with self.lock:
            self.base = np.clip(np.asarray(area, float), self.lim.a_min, self.lim.a_max)
            self.L0 = float(np.clip(L, self.lim.l_min, self.lim.l_max))
            self.par[:] = 0
            self.preset_name = name
            self.version += 1

    def set_param(self, i, v):
        with self.lock:
            lo, hi = PARAM_RANGE[i]
            self.par[i] = float(np.clip(v, lo, hi))
            self.version += 1

    def set_length(self, L):
        with self.lock:
            self.L0 = float(np.clip(L, self.lim.l_min, self.lim.l_max))
            self.version += 1

    def bake(self):
        """Fold the articulation into the base (v1.0 direct-edit behaviour)."""
        with self.lock:
            A, L = articulate(self.base, self.L0, self.par, self.lim)
            self.base, self.L0 = A.copy(), float(np.clip(L, self.lim.l_min, self.lim.l_max))
            self.par[:] = 0

    def edit_area(self, x_cm, a_cm2, width_cm, smooth, mode="set"):
        """v1.0 clickArea brush: raised-cosine edged window around x; locked
        sections are untouched. mode: set | expand | constrict."""
        with self.lock:
            hw = width_cm / 2
            taper = max(1e-4, smooth * hw)
            flat = hw - taper
            xc = (np.arange(N_SEC) + 0.5) * self.L0 / N_SEC
            d = np.abs(xc - x_cm)
            w = np.where(d <= flat, 1.0, np.where(d <= hw, 0.5 + 0.5 * np.cos(np.pi * (d - flat) / taper), 0.0))
            w[self.locked] = 0
            if mode == "set":
                tgt = np.clip(a_cm2, self.lim.a_min, self.lim.a_max)
                self.base = self.base + w * (tgt - self.base)
            elif mode == "expand":
                self.base = self.base * np.exp(0.25 * w)
            else:
                self.base = self.base * np.exp(-0.25 * w)
            self.base = np.clip(self.base, self.lim.a_min, self.lim.a_max)
            self.preset_name = "Edited geometry"
            self.version += 1

    def smooth_base(self, amount=0.5):
        with self.lock:
            la = np.log(self.base)
            sm = la.copy()
            sm[1:-1] = 0.25 * la[:-2] + 0.5 * la[1:-1] + 0.25 * la[2:]
            new = (1 - amount) * la + amount * sm
            new[self.locked] = la[self.locked]
            self.base = np.clip(np.exp(new), self.lim.a_min, self.lim.a_max)
            self.version += 1

    def scale_base(self, factor):
        with self.lock:
            new = self.base * factor
            new[self.locked] = self.base[self.locked]
            self.base = np.clip(new, self.lim.a_min, self.lim.a_max)
            self.version += 1


# ---------------------------------------------------------------------------
# 7. GESTURES (geometry trajectories on the audio clock)
# ---------------------------------------------------------------------------
GESTURE_RATE = 200.0      # control samples per second (5 ms), independent of GUI


class Gesture:
    """A recorded articulatory performance: per control sample the complete
    area function (cm2), tract length (cm), articulatory parameters and
    excitation parameters, timestamps from the audio sample clock."""

    def __init__(self):
        self.t = np.zeros(0)
        self.area = np.zeros((0, N_SEC))
        self.L = np.zeros(0)
        self.par = np.zeros((0, 7))
        self.src = np.zeros((0, 4))       # F0, level dB, tilt, PNR
        self.name = "gesture"

    def __len__(self):
        return len(self.t)

    @property
    def duration(self):
        return float(self.t[-1] - self.t[0]) if len(self.t) > 1 else 0.0

    def copy(self):
        g = Gesture()
        g.t, g.area, g.L, g.par, g.src = self.t.copy(), self.area.copy(), self.L.copy(), self.par.copy(), self.src.copy()
        g.name = self.name
        return g

    @staticmethod
    def from_lists(t, area, L, par, src):
        g = Gesture()
        g.t = np.asarray(t, float)
        g.t = g.t - g.t[0] if len(g.t) else g.t
        g.area, g.L = np.asarray(area, float).reshape(-1, N_SEC), np.asarray(L, float)
        g.par, g.src = np.asarray(par, float).reshape(-1, 7), np.asarray(src, float).reshape(-1, 4)
        return g

    def sample(self, t):
        """Geometry at gesture time t: linear interpolation of AREA FUNCTIONS
        (in area, as v1.0 linear mode) and of length."""
        if len(self.t) == 0:
            return None
        if t <= self.t[0]:
            return self.area[0].copy(), float(self.L[0])
        if t >= self.t[-1]:
            return self.area[-1].copy(), float(self.L[-1])
        i = int(np.searchsorted(self.t, t)) - 1
        f = (t - self.t[i]) / (self.t[i + 1] - self.t[i])
        return (1 - f) * self.area[i] + f * self.area[i + 1], float((1 - f) * self.L[i] + f * self.L[i + 1])

    def sample_src(self, t):
        if len(self.t) == 0:
            return None
        i = int(np.clip(np.searchsorted(self.t, t), 0, len(self.t) - 1))
        return self.src[i]

    def trim(self, t1, t2):
        m = (self.t >= t1) & (self.t <= t2)
        g = self.copy()
        g.t, g.area, g.L, g.par, g.src = self.t[m] - self.t[m][0], self.area[m], self.L[m], self.par[m], self.src[m]
        return g

    def replace_segment(self, other, t1, xfade=0.02):
        """Overdub: `other` replaces this gesture from t1 for its duration.
        Result on a uniform control grid; inside the replaced span the new
        geometry is used, and over xfade seconds on both seams the two are
        blended in log-area (no geometric jump)."""
        if len(other) == 0:
            return self.copy()
        if len(self) == 0:
            g = other.copy()
            g.t = g.t + t1
            return g
        t2 = t1 + other.duration
        end = max(self.t[-1], t2)
        t = np.arange(0.0, end + 1e-9, 1.0 / GESTURE_RATE)
        area, L, par, src = [], [], [], []
        for ti in t:
            o = self.sample(ti)
            if t1 - xfade < ti < t2 + xfade:
                n_ = other.sample(min(max(ti - t1, 0.0), other.duration))
                if ti < t1:
                    w = 0.5 - 0.5 * math.cos(math.pi * (ti - (t1 - xfade)) / xfade)
                elif ti > t2:
                    w = 0.5 + 0.5 * math.cos(math.pi * (ti - t2) / xfade)
                else:
                    w = 1.0
                if ti > self.t[-1]:
                    w = 1.0
                area.append(np.exp(w * np.log(n_[0]) + (1 - w) * np.log(o[0])))
                L.append(w * n_[1] + (1 - w) * o[1])
                j = int(np.clip(np.searchsorted(other.t, ti - t1), 0, len(other) - 1))
                par.append(other.par[j] if w >= 0.5 else self.par[min(len(self) - 1, int(np.searchsorted(self.t, ti)))])
                src.append(other.src[j] if w >= 0.5 else self.sample_src(ti))
            else:
                area.append(o[0])
                L.append(o[1])
                j = min(len(self) - 1, int(np.searchsorted(self.t, ti)))
                par.append(self.par[j])
                src.append(self.src[j])
        g = Gesture.from_lists(t, area, L, par, src)
        g.name = self.name
        return g

    def to_json(self):
        return {"format": "IVTL-gesture", "version": 1, "units": {"time": "s", "area": "cm2", "length": "cm"},
                "control_rate_hz": GESTURE_RATE, "sections": N_SEC, "name": self.name,
                "param_names": PARAM_NAMES, "source_names": ["f0_hz", "level_db", "tilt_db_oct", "pnr_db"],
                "t": self.t.tolist(), "length_cm": self.L.tolist(),
                "area_cm2": np.round(self.area, 6).tolist(), "params": np.round(self.par, 6).tolist(),
                "source": np.round(self.src, 6).tolist()}

    @staticmethod
    def from_json(d):
        if d.get("format") != "IVTL-gesture":
            raise ValueError("not an IVTL gesture file")
        if int(d.get("sections", N_SEC)) != N_SEC:
            raise ValueError("gesture has %s sections, this lab uses %d" % (d.get("sections"), N_SEC))
        g = Gesture.from_lists(d["t"], d["area_cm2"], d["length_cm"], d["params"], d["source"])
        g.name = d.get("name", "gesture")
        return g


class GestureTransform:
    """Non-destructive transformations evaluated at read time, so Live
    playback and the Full Quality render use exactly the same geometry."""

    def __init__(self):
        self.speed = 1.0           # gesture time per second of transport time
        self.reverse = False
        self.mode = "once"         # once | loop | pingpong
        self.warp = 1.0            # u -> u^warp inside each pass
        self.repeat = 1            # passes per gesture duration
        self.depth = 1.0           # movement depth around the gesture's mean log-area
        self.strength = 0.0        # deepen (+) / relax (-) constrictions
        self.expand = 0.0          # global log-area offset
        self.shift = 0.0           # spatial displacement (fraction of the tract)
        self.length_scale = 1.0
        self.region = (0.0, 1.0)   # regional emphasis window
        self.region_gain = 1.0
        self.morph = 0.0           # 0 = this gesture, 1 = morph target
        self.morph_target = None

    def is_identity(self):
        return (self.speed == 1 and not self.reverse and self.warp == 1 and self.repeat == 1 and
                self.depth == 1 and self.strength == 0 and self.expand == 0 and self.shift == 0 and
                self.length_scale == 1 and self.region_gain == 1 and self.morph == 0)

    def gesture_time(self, tt, dur):
        """Transport time -> gesture time (independent of the source clock)."""
        if dur <= 0:
            return 0.0
        g = tt * self.speed
        if self.mode == "loop":
            u = (g / dur) % 1.0
        elif self.mode == "pingpong":
            v = (g / dur) % 2.0
            u = v if v <= 1 else 2 - v
        else:
            u = min(max(g / dur, 0.0), 1.0)
        if self.repeat > 1:
            u = (u * self.repeat) % 1.0 if u < 1 else 1.0
        if self.warp != 1:
            u = u ** self.warp
        if self.reverse:
            u = 1 - u
        return u * dur

    def apply(self, gest, tt, lim, mean_la=None):
        dur = gest.duration
        tg = self.gesture_time(tt, dur)
        A, L = gest.sample(gest.t[0] + tg)
        if self.morph > 0 and self.morph_target is not None and len(self.morph_target):
            mt = self.morph_target
            B, LB = mt.sample(mt.t[0] + (tg / dur if dur > 0 else 0) * mt.duration)
            A = np.exp((1 - self.morph) * np.log(A) + self.morph * np.log(B))
            L = (1 - self.morph) * L + self.morph * LB
        la = np.log(A)
        if self.depth != 1 or self.region_gain != 1:
            ref = mean_la if mean_la is not None else np.log(gest.area).mean(axis=0)
            u = (np.arange(N_SEC) + 0.5) / N_SEC
            inreg = (u >= self.region[0]) & (u <= self.region[1])
            d = np.where(inreg, self.depth * self.region_gain, self.depth)
            la = ref + d * (la - ref)
        if self.strength != 0:
            med = np.median(la)
            la = la - self.strength * np.maximum(0, med - la)
        if self.expand != 0:
            la = la + self.expand
        if self.shift != 0:
            u = (np.arange(N_SEC) + 0.5) / N_SEC
            la = np.interp(np.clip(u - self.shift, u[0], u[-1]), u, la)
        A = np.clip(np.exp(la), lim.a_min, lim.a_max)
        L = float(np.clip(L * self.length_scale, lim.l_min, lim.l_max + 1.5))
        return A, L, tg


def gesture_from_keyframes(keys, keyL, transition, cyclic, smooth, lim, duration=None, rate=GESTURE_RATE):
    """Sample a v1.0 keyframe trajectory into a Gesture (control rate)."""
    dur = duration if duration is not None else transition
    t = np.arange(0, dur + 1e-9, 1.0 / rate)
    area, L = [], []
    for ti in t:
        A, l = geometry_at(ti, keys, keyL, transition, cyclic, smooth, lim)
        area.append(A)
        L.append(l)
    n = len(t)
    return Gesture.from_lists(t, area, L, np.zeros((n, 7)), np.zeros((n, 4)))


TRAJ_NAMES = ["A > E > I", "A > O > U", "I > U", "Vowel Cycle", "Moving Constriction",
              "Breathing Cavity", "Tract Expansion/Contraction", "Complex Articulatory Gesture"]


def trajectory_preset(t, lim, phones):
    """v1.0 loadTrajectoryPreset -> (keys, keyL, cyclic, smooth)."""
    z = np.zeros(7)

    def key(k):
        b, L0 = preset_geometry(k, lim, phones)
        return articulate(b, L0, z, lim)
    keys, keyL = [], []

    def add(AL):
        keys.append(AL[0])
        keyL.append(AL[1])
    cyc = False
    if t == 1:
        for k in (1, 2, 3):
            add(key(k))
    elif t == 2:
        for k in (1, 4, 5):
            add(key(k))
    elif t == 3:
        for k in (3, 5):
            add(key(k))
    elif t == 4:
        for k in range(1, 6):
            add(key(k))
        cyc = True
    elif t == 5:
        u = (np.arange(N_SEC) + 0.5) / N_SEC
        for k in range(1, 9):
            uc = 0.12 + (k - 1) * 0.83 / 7
            base = np.maximum(lim.a_min, 3.5 * np.exp(-2.3 * np.exp(-0.5 * ((u - uc) / 0.045) ** 2)))
            add(articulate(base, 17.5, z, lim))
    elif t == 6:
        u = (np.arange(N_SEC) + 0.5) / N_SEC
        for k in range(1, 5):
            base, _ = neutral_base()
            g = {2: 1.1, 4: -0.9}.get(k, 0.0)
            base = np.clip(base * np.exp(g * np.exp(-0.5 * ((u - 0.55) / 0.16) ** 2)), lim.a_min, lim.a_max)
            add(articulate(base, 17.5, z, lim))
        cyc = True
    elif t == 7:
        base, _ = neutral_base()
        add(articulate(base, max(lim.l_min, 13.0), z, lim))
        add(articulate(base, min(lim.l_max, 22.0), z, lim))
        cyc = True
    elif t == 8:
        add(key(1))
        b, L0 = phone_base("ka", lim, phones)
        add(articulate(b, L0, z, lim))
        add(key(3))
        b, L0 = preset_geometry(5, lim, phones)
        pz = z.copy()
        pz[5] = 1
        add(articulate(b, L0, pz, lim))
        add(key(1))
    return keys, keyL, cyc, True


# ---------------------------------------------------------------------------
# 8. WORKERS
# ---------------------------------------------------------------------------
class DisplayWorker(threading.Thread):
    """GUI-process helper: computes the display transfer function and
    resonances of the newest geometry (latest wins, at most ~33 per second).
    The audio process computes its own responses."""

    def __init__(self, state):
        super().__init__(daemon=True)
        self.state = state
        self.wake = threading.Event()
        self.stop_flag = False
        self.display = LatestSlot()
        self.display_every = 0.03
        self.last_key = None

    def poke(self, mark=None):
        self.wake.set()

    def run(self):
        while not self.stop_flag:
            self.wake.wait(0.05)
            self.wake.clear()
            try:
                A, L = self.state.geometry()
                key = (A.tobytes(), round(L, 9))
                if key != self.last_key:
                    self.last_key = key
                    H, db, f, b = analyse_tf(A, L)
                    self.display.put((A, L, H, db, f, b))
                    time.sleep(self.display_every)
            except Exception:
                traceback.print_exc()


class AnalysisWorker(threading.Thread):
    """Background analysis at a fixed modest rate: spectra of the excitation
    and output taps, scrolling-spectrogram columns, Burg formants (via
    Parselmouth, i.e. Praat's own algorithm) a few times per second."""

    def __init__(self, engine, on_spectra=None, on_columns=None, on_formants=None):
        super().__init__(daemon=True)
        self.eng = engine
        self.on_spectra, self.on_columns, self.on_formants = on_spectra, on_columns, on_formants
        self.stop_flag = False
        self.nfft = 4096
        self.col_hop = int(engine.fs * 0.010)
        self.last_col_total = 0
        self.fmt_every = 0.33
        self.spec_every = 0.1
        self._last_fmt = 0
        self.formant_ceiling = 5500.0
        self.enabled = True
        self.latest_spectra = LatestSlot()
        self.latest_formants = LatestSlot()
        self.col_buf = []
        self.col_lock = threading.Lock()
        try:
            import parselmouth
            self.have_pm = parselmouth is not None
        except ImportError:
            self.have_pm = False

    def take_columns(self):
        with self.col_lock:
            c, self.col_buf = self.col_buf, []
        return np.array(c) if c else None

    def run(self):
        win = np.hanning(self.nfft)
        w2 = np.hanning(1024)
        wsum = np.sum(win) ** 2 / 4
        last_spec = 0.0
        while not self.stop_flag:
            time.sleep(0.08)
            if not self.enabled or (not self.eng.running and self.eng.playback is None):
                continue
            try:
                now = time.perf_counter()
                if now - last_spec >= self.spec_every:
                    last_spec = now
                    y, _ = self.eng.out_ring.last(self.nfft * 2)
                    x, _ = self.eng.src_ring.last(self.nfft * 2)
                    if len(x) < self.nfft * 2 or len(y) < self.nfft * 2:
                        continue
                    idx = np.arange(0, self.nfft, self.nfft // 2)[:, None] + np.arange(self.nfft)[None, :]
                    sx = 10 * np.log10(np.mean(np.abs(np.fft.rfft(x[idx] * win, axis=1)) ** 2, axis=0) / wsum + 1e-20)
                    sy = 10 * np.log10(np.mean(np.abs(np.fft.rfft(y[idx] * win, axis=1)) ** 2, axis=0) / wsum + 1e-20)
                    self.latest_spectra.put((sx, sy))
                total = self.eng.out_ring.total
                new = total - self.last_col_total
                ncol = min(80, new // self.col_hop)
                if ncol > 0:
                    seg, total2 = self.eng.out_ring.last(ncol * self.col_hop + 1024)
                    if len(seg) >= ncol * self.col_hop + 1024:
                        idx = np.arange(ncol)[:, None] * self.col_hop + np.arange(1024)[None, :]
                        cols = 20 * np.log10(np.abs(np.fft.rfft(seg[idx] * w2, axis=1)) + 1e-9)
                        with self.col_lock:
                            self.col_buf.extend(list(cols))
                            del self.col_buf[:-400]
                    self.last_col_total += ncol * self.col_hop
                if self.have_pm and now - self._last_fmt > self.fmt_every:
                    self._last_fmt = now
                    seg, _ = self.eng.out_ring.last(int(0.3 * self.eng.fs))
                    if np.max(np.abs(seg)) > 1e-6:
                        from parselmouth.praat import call
                        import parselmouth
                        snd = parselmouth.Sound(seg, self.eng.fs)
                        fm = call(snd, "To Formant (burg)", 0.005, 5, self.formant_ceiling, 0.025, 50)
                        d = snd.duration
                        v = [call(fm, "Get quantile", k, 0.2 * d, 0.8 * d, "hertz", 0.5) for k in range(1, 6)]
                        self.latest_formants.put([float("nan") if (vv is None or (isinstance(vv, float) and math.isnan(vv)))
                                                  else vv for vv in v])
                    else:
                        self.latest_formants.put([float("nan")] * 5)
            except Exception:
                traceback.print_exc()



# ---------------------------------------------------------------------------
# 8b. AUDIO PROCESS  (the live engine runs in its own process)
# ---------------------------------------------------------------------------
# The audio callback must never wait for the GUI. In one Python process the
# callback, the GUI painting and the response computation share one
# interpreter lock (measured: 27-40 late blocks/s at block 256 while dragging).
# The engine therefore runs in a child process with its own interpreter:
#   GUI -> audio : newest geometry in shared memory (seqlock, latest wins),
#                  commands over a pipe (source, external buffer, gestures...)
#   audio -> GUI : output / excitation rings, applied geometry, statistics in
#                  shared memory; recorded gestures over the pipe.
GEO_LEN = 2 + N_SEC + 7          # seq, L, area, params
APPLIED_LEN = 2 + N_SEC + 2      # seq, L, area, gesture position, playing
STAT_FIELDS = ["clock", "underruns", "swaps", "p99_ms", "mean_ms", "prot_gain", "prot_events", "device_latency",
               "running", "ext_pos", "ext_playing", "resp_ms", "ring_total", "playback", "block", "load", "rec_on",
               "rec_t", "error"]
RING_SECONDS = 6


def _seq_write(arr, values):
    arr[0] += 1                       # odd: writing
    arr[1:1 + len(values)] = values
    arr[0] += 1                       # even: consistent


def _seq_read(arr, n):
    for _ in range(50):
        s0 = arr[0]
        if int(s0) % 2:
            time.sleep(0.0002)
            continue
        v = np.frombuffer(arr, dtype=np.float64)[1:1 + n].copy()
        if arr[0] == s0:
            return s0, v
    return None, None


def audio_process_main(conn, geo, applied, stats, ring_out, ring_src, fs, block, ir_len, pre, creative, device):
    """Entry point of the audio process."""
    try:
        sys.setswitchinterval(0.001)
        eng = AudioEngine(fs, block, ir_len, pre)
        lim = Limits(creative)
        st = {k: i for i, k in enumerate(STAT_FIELDS)}
        rout = np.frombuffer(ring_out, dtype=np.float64)
        rsrc = np.frombuffer(ring_src, dtype=np.float64)
        nring = len(rout)
        state = dict(play=None, rec=None, rec_audio=None, last_seq=-1, last_key=None, stop=False,
                     resp_ms=[], wake=threading.Event())

        class SharedRing:
            def __init__(self, buf):
                self.buf = buf
                self.total = 0

            def write(self, x):
                m = len(x)
                i = self.total % nring
                e = i + m
                if e <= nring:
                    self.buf[i:e] = x
                else:
                    k = nring - i
                    self.buf[i:] = x[:k]
                    self.buf[:m - k] = x[k:]
                self.total += m
                stats[st["ring_total"]] = self.total

            def last(self, m):
                return None, self.total
        eng.out_ring = SharedRing(rout)
        eng.src_ring = SharedRing(rsrc)

        def publish():
            s = eng.stats()
            stats[st["clock"]] = eng.clock
            stats[st["underruns"]] = eng.underruns
            stats[st["swaps"]] = eng.ir_swaps
            stats[st["p99_ms"]] = s["p99_ms"]
            stats[st["mean_ms"]] = s["mean_ms"]
            stats[st["load"]] = s["load"]
            stats[st["prot_gain"]] = eng.prot_gain
            stats[st["prot_events"]] = eng.prot_events
            stats[st["device_latency"]] = eng.device_latency if eng.device_latency else -1
            stats[st["running"]] = 1 if eng.running else 0
            stats[st["ext_pos"]] = eng.source.ext_pos
            stats[st["ext_playing"]] = 1 if eng.source.ext_playing else 0
            stats[st["resp_ms"]] = float(np.median(state["resp_ms"])) if state["resp_ms"] else -1
            stats[st["playback"]] = 1 if eng.playback is not None else 0
            stats[st["block"]] = eng.block
            stats[st["rec_on"]] = 1 if state["rec"] is not None else 0

        def control():
            """200 Hz control clock on the audio clock: gesture playback,
            gesture recording, geometry -> response."""
            while not state["stop"]:
                state["wake"].wait(1.0 / GESTURE_RATE)
                state["wake"].clear()
                try:
                    A = L = None
                    pg_ = state["play"]
                    if pg_ is not None:
                        gest, tr, c0, mean_la, srcev = pg_
                        tt = (eng.clock - c0) / eng.fs
                        if tr.mode == "once" and tt * tr.speed > gest.duration + 0.05:
                            state["play"] = None
                            _seq_write(applied, [0.0] * (APPLIED_LEN - 1))
                        else:
                            A, L, tg = tr.apply(gest, tt, lim, mean_la)
                            _seq_write(applied, np.concatenate([[L], A, [tg, 1.0]]))
                            if srcev:
                                s = gest.sample_src(gest.t[0] + tg)
                                if s is not None and s[0] > 0:
                                    eng.source.set_params(f0=float(s[0]), level_db=float(s[1]),
                                                          tilt=float(s[2]), pnr=float(s[3]))
                    seq, v = _seq_read(geo, GEO_LEN - 1)
                    if A is None and v is not None:
                        L, A = float(v[0]), np.clip(v[1:1 + N_SEC], lim.a_min, lim.a_max)
                    if A is not None:
                        key = (A.tobytes(), round(L, 9))
                        if key != state["last_key"]:
                            t0 = time.perf_counter()
                            H = eng.response.H(A, L)
                            state["resp_ms"].append(1000 * (time.perf_counter() - t0))
                            state["resp_ms"] = state["resp_ms"][-200:]
                            eng.ir_slot.put((H, None))
                            state["last_key"] = key
                    if state["rec"] is not None and v is not None:
                        Ar = A if pg_ is not None else np.clip(v[1:1 + N_SEC], lim.a_min, lim.a_max)
                        Lr = L if pg_ is not None else float(v[0])
                        src = eng.source
                        # audio clock interpolated inside the current block: the
                        # control rate does not depend on the block size
                        frac = min(eng.block, (time.perf_counter() - eng.block_time) * eng.fs)
                        state["rec"].append(((eng.clock - eng.block + frac - state["rec_t0"]) / eng.fs, Ar.copy(), Lr,
                                             v[1 + N_SEC:1 + N_SEC + 7].copy(),
                                             [src.f0, src.level_db, src.tilt, src.pnr]))
                    publish()
                except Exception:
                    traceback.print_exc()
        threading.Thread(target=control, daemon=True).start()

        def gesture_from_dict(d):
            return Gesture.from_lists(d["t"], d["area"], d["L"], d["par"], d["src"])

        if device != "none":
            try:
                eng.start(device=None if device in (None, "default") else device)
                conn.send(("audio_ok", eng.device_latency))
            except Exception as e:
                conn.send(("audio_error", str(e).split("\n")[0]))
        publish()
        while True:
            if not conn.poll(0.05):
                continue
            msg = conn.recv()
            cmd = msg[0]
            if cmd == "quit":
                break
            elif cmd == "src":
                eng.source.set_params(**msg[1])
            elif cmd == "ext":
                eng.source.set_external(msg[1])
            elif cmd == "play_buffer":
                eng.play_buffer(msg[1], msg[2])
            elif cmd == "stop_buffer":
                eng.stop_buffer()
            elif cmd == "monitor":
                eng.monitor_filtered = bool(msg[1])
            elif cmd == "match":
                eng.level_match = bool(msg[1])
            elif cmd == "audio":
                if msg[1]:
                    try:
                        eng.start(device=msg[2])
                        conn.send(("audio_ok", eng.device_latency))
                    except Exception as e:
                        conn.send(("audio_error", str(e).split("\n")[0]))
                else:
                    eng.stop()
            elif cmd == "gesture_play":
                g = gesture_from_dict(msg[1])
                tr = GestureTransform()
                tr.__dict__.update(msg[2])
                tr.morph_target = gesture_from_dict(msg[3]) if msg[3] else None
                mean_la = np.log(g.area).mean(axis=0)
                state["play"] = (g, tr, eng.clock, mean_la, bool(msg[4]))
                state["wake"].set()
            elif cmd == "gesture_scrub":
                state["play"] = None
                A, L = np.asarray(msg[1]), float(msg[2])
                _seq_write(applied, np.concatenate([[L], A, [msg[3], 2.0]]))
                H = eng.response.H(np.clip(A, lim.a_min, lim.a_max), L)
                eng.ir_slot.put((H, None))
                state["last_key"] = None
            elif cmd == "gesture_stop":
                state["play"] = None
                _seq_write(applied, [0.0] * (APPLIED_LEN - 1))
                state["last_key"] = None
                state["wake"].set()
            elif cmd == "rec_start":
                state["rec_t0"] = eng.clock
                state["rec"] = []
                eng.recording = []
            elif cmd == "rec_stop":
                r, state["rec"] = state["rec"], None
                aud, eng.recording = eng.recording, None
                perf = np.concatenate([b[1] for b in aud]) if aud else None
                if r and len(r) > 1:
                    t = np.maximum.accumulate(np.array([x[0] for x in r]))
                    keep = np.concatenate([[True], np.diff(t) > 1e-6])
                    t = t[keep]
                    grid = np.arange(t[0], t[-1] + 1e-9, 1.0 / GESTURE_RATE)

                    def rs(col):
                        a = np.array([x[col] for x in r], float)[keep]
                        a = a.reshape(len(a), -1)
                        return np.stack([np.interp(grid, t, a[:, j]) for j in range(a.shape[1])], axis=1)
                    d = dict(t=grid - grid[0], area=rs(1), L=rs(2)[:, 0], par=rs(3), src=rs(4))
                else:
                    d = None
                conn.send(("rec", d, perf))
            elif cmd == "impulse":
                eng.source.set_params(impulse_pending=True)
        state["stop"] = True
        eng.stop()
    except Exception:
        try:
            conn.send(("fatal", traceback.format_exc()))
        except Exception:
            pass


class EngineProxy:
    """GUI-side handle of the audio process, with the parts of the
    AudioEngine interface the window uses."""

    class SourceMirror:
        def __init__(self, proxy):
            object.__setattr__(self, "_p", proxy)
            object.__setattr__(self, "_v", dict(kind=0, f0=120.0, level_db=-26.0, tilt=0.0, pnr=20.0,
                                               loop_on=False, loop_a=0, loop_b=0, ext=None))

        def set_params(self, **kw):
            self._v.update({k: v for k, v in kw.items() if k in self._v})
            self._p.send(("src", kw))

        def set_external(self, buf):
            self._v["ext"] = buf
            self._v["loop_a"], self._v["loop_b"] = 0, 0 if buf is None else len(buf)
            self._p.send(("ext", buf))

        def __getattr__(self, k):
            if k == "ext_pos":
                return int(self._p.stat("ext_pos"))
            if k == "ext_playing":
                return bool(self._p.stat("ext_playing"))
            v = object.__getattribute__(self, "_v")
            if k in v:
                return v[k]
            raise AttributeError(k)

    def __init__(self, fs, block=256, ir_len=8192, pre=128, creative=False, device="default"):
        import multiprocessing as mp
        ctx = mp.get_context("spawn")
        self.fs, self.block, self.ir_len, self.pre = fs, block, ir_len, pre
        self.geo = ctx.RawArray("d", GEO_LEN)
        self.applied = ctx.RawArray("d", APPLIED_LEN)
        self.stats_arr = ctx.RawArray("d", len(STAT_FIELDS))
        n = int(fs * RING_SECONDS)
        self.ring_out = ctx.RawArray("d", n)
        self.ring_src = ctx.RawArray("d", n)
        self.nring = n
        self._idx = {k: i for i, k in enumerate(STAT_FIELDS)}
        self.conn, child = ctx.Pipe()
        self.proc = ctx.Process(target=audio_process_main,
                                args=(child, self.geo, self.applied, self.stats_arr, self.ring_out, self.ring_src,
                                      fs, block, ir_len, pre, creative, device), daemon=True)
        self.proc.start()
        self.source = EngineProxy.SourceMirror(self)
        self._monitor = True
        self._match = False
        self.inbox = []
        self.audio_error = ""
        self.out_ring = _ProxyRing(self, self.ring_out)
        self.src_ring = _ProxyRing(self, self.ring_src)

    def send(self, msg):
        try:
            self.conn.send(msg)
        except Exception:
            pass

    def poll_messages(self):
        out = []
        try:
            while self.conn.poll():
                out.append(self.conn.recv())
        except Exception:
            pass
        return out

    def stat(self, k):
        return self.stats_arr[self._idx[k]]

    def set_geometry(self, A, L, par):
        _seq_write(self.geo, np.concatenate([[L], A, par]))

    def applied_geometry(self):
        s, v = _seq_read(self.applied, APPLIED_LEN - 1)
        if v is None or v[-1] == 0:
            return None
        return v[1:1 + N_SEC], float(v[0]), float(v[1 + N_SEC]), int(v[-1])

    @property
    def running(self):
        return bool(self.stat("running"))

    @property
    def clock(self):
        return int(self.stat("clock"))

    @property
    def underruns(self):
        return int(self.stat("underruns"))

    @property
    def ir_swaps(self):
        return int(self.stat("swaps"))

    @property
    def prot_gain(self):
        g = self.stat("prot_gain")
        return g if g > 0 else 1.0

    @property
    def playback(self):
        return True if self.stat("playback") else None

    @property
    def monitor_filtered(self):
        return self._monitor

    @monitor_filtered.setter
    def monitor_filtered(self, v):
        self._monitor = bool(v)
        self.send(("monitor", self._monitor))

    @property
    def level_match(self):
        return self._match

    @level_match.setter
    def level_match(self, v):
        self._match = bool(v)
        self.send(("match", self._match))

    def start(self, device=None):
        self.send(("audio", True, device))

    def stop(self):
        self.send(("audio", False))

    def play_buffer(self, y, x=None):
        self.send(("play_buffer", np.asarray(y, float), None if x is None else np.asarray(x, float)))

    def stats(self):
        dl = self.stat("device_latency")
        return dict(mean_ms=self.stat("mean_ms"), p99_ms=self.stat("p99_ms"), load=self.stat("load"),
                    underruns=self.underruns, swaps=self.ir_swaps, prot=self.prot_gain < 0.999,
                    prot_events=int(self.stat("prot_events")), device_latency=dl if dl >= 0 else None,
                    block_ms=1000 * self.block / self.fs, resp_ms=self.stat("resp_ms"))

    @staticmethod
    def _gdict(g):
        return None if g is None else dict(t=g.t, area=g.area, L=g.L, par=g.par, src=g.src)

    def gesture_play(self, g, tr, morph, srcev):
        d = {k: v for k, v in tr.__dict__.items() if k != "morph_target"}
        self.send(("gesture_play", self._gdict(g), d, self._gdict(morph), srcev))

    def gesture_stop(self):
        self.send(("gesture_stop",))

    def gesture_scrub(self, A, L, t):
        self.send(("gesture_scrub", np.asarray(A), float(L), float(t)))

    def rec_start(self):
        self.send(("rec_start",))

    def rec_stop(self, timeout=3.0):
        self.send(("rec_stop",))
        t_end = time.perf_counter() + timeout
        while time.perf_counter() < t_end:
            for m in self.poll_messages():
                if m[0] == "rec":
                    return m[1], m[2]
                self.inbox.append(m)
            time.sleep(0.005)
        return None, None

    def close(self):
        self.send(("quit",))
        self.proc.join(2.0)
        if self.proc.is_alive():
            self.proc.terminate()


class _ProxyRing:
    """GUI-side reader of a shared ring."""

    def __init__(self, proxy, buf):
        self.p = proxy
        self.buf = np.frombuffer(buf, dtype=np.float64)
        self.n = len(self.buf)

    @property
    def total(self):
        return int(self.p.stat("ring_total"))

    def last(self, m):
        tot = self.total
        m = min(m, self.n, tot) if tot > 0 else 0
        if m <= 0:
            return np.zeros(0), tot
        i = (tot - m) % self.n
        if i + m <= self.n:
            return self.buf[i:i + m].copy(), tot
        return np.concatenate([self.buf[i:], self.buf[:(i + m) % self.n]]), tot

# ---------------------------------------------------------------------------
# 9. FULL QUALITY RENDER, EXPERIMENTS, PRESETS, FILES
# ---------------------------------------------------------------------------
def render_gesture_full(x, fs, gesture, transform, lim, hop_s=0.010, tail_s=0.0,
                        progress=None, cancel=None):
    """Full Quality: v1.0 filterDynamic driven by the (transformed) gesture.
    The source x plays from its own start; gesture timing comes only from the
    transform (independent of the source's speed and pitch)."""
    mean_la = np.log(gesture.area).mean(axis=0) if len(gesture) else None

    def geom(t):
        A, L, _ = transform.apply(gesture, t, lim, mean_la)
        return A, L
    return filter_dynamic(x, fs, geom, hop_s=hop_s, tail_s=tail_s, progress=progress, cancel=cancel)


def measure_formants(y, fs, ceiling, t1=0.2, t2=0.8):
    """Burg F1-F3 medians (Praat's algorithm via Parselmouth); NaN = not
    measurable, never invented."""
    try:
        import parselmouth
        from parselmouth.praat import call
    except ImportError:
        return [float("nan")] * 3
    s = parselmouth.Sound(np.asarray(y, float), fs)
    fm = call(s, "To Formant (burg)", 0.005, 5, ceiling, 0.025, 50)
    d = s.duration
    out = []
    for k in (1, 2, 3):
        v = call(fm, "Get quantile", k, t1 * d, t2 * d, "hertz", 0.5)
        out.append(float("nan") if v is None or (isinstance(v, float) and math.isnan(v)) else float(v))
    return out


def ceiling_for(L):
    return 88250.0 / L


def run_experiment(e, state, fs, f0=120.0, level=-26.0, ext=None):
    """The seven v1.0 experiments (Full Quality engine). Returns
    (title, lines, excitation, output)."""
    lim, phones = state.lim, state.phones
    lines, xs, ys = [], [], []
    fmt = lambda v: "--" if (v is None or math.isnan(v)) else "%.0f" % v

    def geo(k):
        return articulate(*preset_geometry(k, lim, phones), np.zeros(7), lim)

    def seg(A, L, kind, f0_, dur=0.7, x=None):
        if x is None:
            x = render_source_offline(fs, int(dur * fs), dict(kind=kind, f0=f0_, level_db=level))
            fd = int(0.01 * fs)
            r = 0.5 - 0.5 * np.cos(np.pi * np.arange(fd) / fd)
            if kind != 7:
                x[:fd] *= r
                x[-fd:] *= r[::-1]
        y = filter_static(x, fs, A, L)
        xs.append(x)
        ys.append(y)
        return y

    def res(A, L):
        _, _, f, b = analyse_tf(A, L)
        return list(f) + [float("nan")] * (5 - len(f))
    cur_A, cur_L = state.geometry()
    if e == "A":
        title = "A  Same pitch (F0 %.0f Hz), different vowels" % f0
        lines.append("vowel   R1     R2     R3    harmonic spacing")
        for k in range(1, 6):
            A, L = geo(k)
            r = res(A, L)
            seg(A, L, 0, f0)
            lines.append("%s      %s   %s   %s   %.0f Hz" % ("aeiou"[k - 1], fmt(r[0]), fmt(r[1]), fmt(r[2]), f0))
        lines.append("Resonances move with the tube; the harmonic spacing does not.")
    elif e == "B":
        title = "B  Same geometry, different pitches"
        r = res(cur_A, cur_L)
        lines.append("model R1 %s  R2 %s (fixed)" % (fmt(r[0]), fmt(r[1])))
        lines.append("F0     meas F1  meas F2")
        for ff in (100, 200, 400, 800):
            y = seg(cur_A, cur_L, 0, ff)
            m = measure_formants(y, fs, ceiling_for(cur_L))
            lines.append("%-5d  %s    %s" % (ff, fmt(m[0]), fmt(m[1])))
        lines.append("H(f) is unchanged; sparse harmonics bias LPC estimates at high F0.")
    elif e == "C":
        title = "C  Voiced vs unvoiced excitation, same tube"
        r = res(cur_A, cur_L)
        lines.append("model R1/R2/R3 %s/%s/%s" % (fmt(r[0]), fmt(r[1]), fmt(r[2])))
        for kind, nm in ((0, "Glottal pulse"), (3, "White noise"), (4, "Pink noise")):
            y = seg(cur_A, cur_L, kind, f0)
            m = measure_formants(y, fs, ceiling_for(cur_L))
            lines.append("%-14s %s/%s/%s" % (nm, fmt(m[0]), fmt(m[1]), fmt(m[2])))
        lines.append("Resonances need no periodicity: noise reveals the same tube.")
    elif e == "D":
        title = "D  Tract length, same relative area profile"
        lines.append("L (cm)   R1     R2     R3     R1 x L (Hz m)")
        for k in range(5):
            Lk = float(np.clip(13 + 2 * k, lim.l_min, lim.l_max))
            r = res(cur_A, Lk)
            seg(cur_A, Lk, 0, f0)
            lines.append("%.1f    %s   %s   %s   %.1f" % (Lk, fmt(r[0]), fmt(r[1]), fmt(r[2]), r[0] * Lk / 100))
        lines.append("All resonances scale as 1/L.")
    elif e == "E":
        title = "E  Quarter-wave resonator (uniform 17.5 cm, 3 cm2)"
        A, L = geo(7)
        r = res(A, L)
        D0 = 1 / tube_D(A, L, praat_grid(6401, 8000), glottal_damping=0, radiation=False, losses=False)
        f0l, _ = peaks_from_db(tf_db(D0), 8000 / 6400)
        lines.append("n   (2n-1)c/4L   lossless   lossy   deviation")
        for n in range(1, 6):
            ideal = (2 * n - 1) * C_SOUND / (4 * L / 100)
            lines.append("%d     %.0f       %.0f      %.0f   %.1f %%" % (n, ideal, f0l[n - 1], r[n - 1], 100 * (r[n - 1] - ideal) / ideal))
        lines.append("c = 353 m/s. Losses + radiation mass lower and damp the peaks.")
        seg(A, L, 0, f0, 1.2)
    elif e == "F":
        title = "F  Instrumental vowels: same tubes, non-vocal sources"
        srcs = [("external Sound", None, ext)] if ext is not None else [("White noise", 3, None), ("Pink noise", 4, None)]
        if ext is None:
            lines.append("No external Sound: white and pink noise as non-vocal sources.")
        for nm, kind, buf in srcs:
            for k in (1, 3, 5):
                A, L = geo(k)
                r = res(A, L)
                x = None
                if buf is not None:
                    x = buf[:int(min(len(buf), 1.5 * fs))].copy()
                    fd = int(0.01 * fs)
                    rr = 0.5 - 0.5 * np.cos(np.pi * np.arange(fd) / fd)
                    x[:fd] *= rr
                    x[-fd:] *= rr[::-1]
                y = seg(A, L, kind if kind is not None else 0, f0, 1.0, x)
                m = measure_formants(y, fs, ceiling_for(L))
                lines.append("%s through %s: R1/R2 %s/%s  meas %s/%s" % (nm, GEO_NAMES[k - 1], fmt(r[0]), fmt(r[1]), fmt(m[0]), fmt(m[1])))
    else:
        title = "G  Moving a constriction from pharynx to lips"
        lines.append("pos (cm)   R1     R2     R3")
        u = (np.arange(N_SEC) + 0.5) / N_SEC
        for k in range(7):
            uc = 0.12 + k * 0.83 / 6
            base = np.maximum(lim.a_min, 3.5 * np.exp(-2.3 * np.exp(-0.5 * ((u - uc) / 0.045) ** 2)))
            A, L = articulate(base, 17.5, np.zeros(7), lim)
            r = res(A, L)
            lines.append("%.1f       %s   %s   %s" % (uc * L, fmt(r[0]), fmt(r[1]), fmt(r[2])))
        keys, keyL, cyc, sm = trajectory_preset(5, lim, phones)
        g = gesture_from_keyframes(keys, keyL, 3.0, False, True, lim, duration=3.0)
        x = ext[:int(min(len(ext), 3 * fs))] if ext is not None else \
            render_source_offline(fs, 3 * fs, dict(kind=0, f0=f0, level_db=level))
        y = render_gesture_full(x, fs, g, GestureTransform(), lim)
        xs.append(x)
        ys.append(y)
        lines.append("Audio: the constriction swept continuously (Full Quality).")
    gap = np.zeros(int(0.05 * fs))
    X = np.concatenate([np.concatenate([a, gap]) for a in xs]) if xs else np.zeros(1)
    Y = np.concatenate([np.concatenate([a, gap]) for a in ys]) if ys else np.zeros(1)
    return title, lines, X, Y


PRESET_TREE = [
    ("Human Vowels", [("A /a/", ("geo", 1)), ("E /e/", ("geo", 2)), ("I /i/", ("geo", 3)),
                      ("O /o/", ("geo", 4)), ("U /u/", ("geo", 5))]),
    ("Physical Acoustics", [("Neutral tract", ("geo", 6)), ("Uniform tube (quarter-wave)", ("geo", 7)),
                            ("Long Tract", ("geo", 12)), ("Short Tract", ("geo", 13))]),
    ("Experimental Cavities", [(GEO_NAMES[k - 1], ("geo", k)) for k in (8, 9, 10, 11, 14, 15)]),
    ("Articulatory Gestures", [(TRAJ_NAMES[k - 1], ("traj", k)) for k in (1, 2, 3, 8)]),
    ("Dynamic Resonators", [(TRAJ_NAMES[k - 1], ("traj", k)) for k in (4, 5, 6, 7)]),
    ("Compositional Processes", [("Breathing cavity, slow (6 s cycle)", ("proc", "breath_slow")),
                                 ("Constriction sweep, ping-pong", ("proc", "sweep_pp")),
                                 ("Vowel cycle at half depth", ("proc", "cycle_shallow")),
                                 ("Expanding resonator (length x1.6)", ("proc", "expand_len"))]),
]


def geometry_to_json(area, L, name, lim, par=None):
    return {"format": "IVTL-geometry", "version": 2, "units": {"area": "cm2", "length": "cm"},
            "sections": N_SEC, "name": name, "length_cm": float(L),
            "area_cm2": [float(a) for a in area],
            "model": {"glottal_damping": GLOTTAL_DAMPING, "radiation": True, "losses": True,
                      "creative_limits": lim.creative},
            "articulation": None if par is None else [float(p) for p in par]}


def load_geometry_file(path):
    """IVTL JSON (v2) or the v1.0 text format (length_cm + 40 area_cm2 lines).
    Values are returned unchanged; the caller reports any limit clamping."""
    txt = open(path, encoding="utf-8", errors="replace").read()
    if txt.lstrip().startswith("{"):
        d = json.loads(txt)
        if d.get("format") != "IVTL-geometry":
            raise ValueError("not an IVTL geometry file")
        area, L = np.asarray(d["area_cm2"], float), float(d["length_cm"])
        name = d.get("name", os.path.basename(path))
    else:
        L, area = None, []
        for ln in txt.splitlines():
            ln = ln.strip()
            if ln.startswith("length_cm"):
                L = float(ln.split()[1])
            elif ln.startswith("area_cm2"):
                area.append(float(ln.split()[1]))
        if L is None or len(area) != N_SEC:
            raise ValueError("needs length_cm and %d area_cm2 lines (v1.0 format)" % N_SEC)
        area, name = np.asarray(area), os.path.basename(path)
    if len(area) != N_SEC or not np.all(np.isfinite(area)) or np.any(area <= 0) or not (L > 0):
        raise ValueError("geometry must have %d positive areas and a positive length" % N_SEC)
    return area, L, name



# ---------------------------------------------------------------------------
# 10. GRAPHICAL INTERFACE
# ---------------------------------------------------------------------------
def build_gui_classes():
    """Import Qt lazily so the acoustic core, self-test and benchmark run
    without a display."""
    from PySide6 import QtCore, QtGui, QtWidgets
    import pyqtgraph as pg
    Signal = QtCore.Signal

    BG = "#101216"
    PANEL = "#171a20"
    FRAME = "#2c313a"
    TEXT = "#e6e8ec"
    DIM = "#9aa0aa"
    CYAN = "#3fc8f0"
    ORANGE = "#f59e33"
    RED = "#f2534e"
    GREEN = "#6bdc75"
    YELLOW = "#f4d84f"
    GREY = "#8c8f99"
    TUBE = "#c8666e"
    TONGUE = "#f28a80"
    AIR = "#262b36"
    pg.setConfigOptions(antialias=True, background=PANEL, foreground=DIM)

    QSS = """
    QWidget { background: %(bg)s; color: %(t)s; font-size: 10.5pt; }
    QGroupBox { border: 1px solid %(f)s; border-radius: 6px; margin-top: 14px; padding: 6px; }
    QGroupBox::title { subcontrol-origin: margin; left: 8px; color: %(d)s; }
    QPushButton, QToolButton { background: #222730; border: 1px solid %(f)s; border-radius: 5px;
        padding: 5px 10px; }
    QPushButton:hover, QToolButton:hover { border-color: %(c)s; }
    QPushButton:checked, QToolButton:checked { background: #154b63; border-color: %(c)s; }
    QPushButton#hot { background: #6a3a17; border-color: %(o)s; }
    QPushButton#big { font-size: 18pt; padding: 10px 18px; }
    QSlider::groove:horizontal { height: 6px; background: #2a2f39; border-radius: 3px; }
    QSlider::sub-page:horizontal { background: %(c)s; border-radius: 3px; }
    QSlider::handle:horizontal { background: %(t)s; width: 14px; margin: -6px 0; border-radius: 7px; }
    QComboBox, QDoubleSpinBox, QSpinBox { background: #222730; border: 1px solid %(f)s; border-radius: 4px;
        padding: 3px 6px; }
    QTabBar::tab { background: #1c2027; padding: 8px 18px; border: 1px solid %(f)s; }
    QTabBar::tab:selected { background: #154b63; }
    QDockWidget::title { background: #1c2027; padding: 4px; }
    QTableWidget { gridline-color: %(f)s; }
    QHeaderView::section { background: #1c2027; color: %(d)s; border: 0; padding: 3px; }
    QStatusBar QLabel { color: %(d)s; padding: 0 8px; }
    """ % dict(bg=BG, t=TEXT, f=FRAME, d=DIM, c=CYAN, o=ORANGE)

    class Bus(QtCore.QObject):
        tf_ready = Signal(object, object)
        spectra = Signal(object, object)
        columns = Signal(object)
        formants = Signal(object)
        render_progress = Signal(float)
        render_done = Signal(object)
        tracks_done = Signal(object)
        message = Signal(str)

    # ------------------------------------------------------------------ helpers
    def labeled_slider(text, lo, hi, val, fmt="%.2f", scale=100, log=False, big=False):
        w = QtWidgets.QWidget()
        lay = QtWidgets.QHBoxLayout(w)
        lay.setContentsMargins(0, 0, 0, 0)
        lab = QtWidgets.QLabel(text)
        lab.setMinimumWidth(118 if not big else 90)
        s = QtWidgets.QSlider(QtCore.Qt.Horizontal)
        s.setRange(0, 1000)
        v = QtWidgets.QLabel()
        v.setMinimumWidth(50)
        v.setAlignment(QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter)
        if big:
            f = lab.font()
            f.setPointSize(16)
            lab.setFont(f)
            v.setFont(f)
            s.setMinimumHeight(36)
        lay.addWidget(lab)
        lay.addWidget(s, 1)
        lay.addWidget(v)

        def to_val(i):
            u = i / 1000
            return lo * (hi / lo) ** u if log else lo + u * (hi - lo)

        def to_pos(x):
            x = min(max(x, lo), hi)
            return int(round(1000 * (math.log(x / lo) / math.log(hi / lo) if log else (x - lo) / (hi - lo))))
        w.slider, w.value_label, w.to_val, w.to_pos, w.fmt = s, v, to_val, to_pos, fmt

        def setv(x, emit=False):
            s.blockSignals(not emit)
            s.setValue(to_pos(x))
            s.blockSignals(False)
            v.setText(fmt % x)
        w.set_value = setv
        w.value = lambda: to_val(s.value())
        s.valueChanged.connect(lambda i: v.setText(fmt % to_val(i)))
        setv(val)
        return w

    def centreline(s, L):
        lp, rr = 0.42 * L, 0.12 * L
        arc = math.pi * rr / 2
        if s <= lp:
            return 0.0, s, 0.0, 1.0
        if s <= lp + arc:
            th = math.pi - (s - lp) / rr
            return rr + rr * math.cos(th), lp + rr * math.sin(th), math.sin(th), -math.cos(th)
        return rr + (s - lp - arc), lp + rr, 1.0, 0.0

    # ------------------------------------------------------------- tract view
    class TractView(QtWidgets.QWidget):
        """Mode A: the articulatory instrument. Widths are area-true
        (d = 2 sqrt(A/pi)); dragging the anatomy moves the model parameters
        continuously."""
        changed = Signal()
        drag_started = Signal()

        def __init__(self, state):
            super().__init__()
            self.state = state
            self.setMouseTracking(True)
            self.setMinimumSize(420, 360)
            self.show_handles = True
            self.drag = None
            self.hover = None
            self.res = None
            self.badge = ""

        def _box(self, L):
            Lv = max(L, 18.0)
            dmax = 2 * math.sqrt(30 / math.pi)
            bx1, bx2 = -0.55 * dmax - 2.0, 0.58 * Lv + 0.5 * dmax + 3.5
            by1, by2 = -3.5, 0.54 * Lv + 0.5 * dmax + 1.0
            W, H = self.width(), self.height() - 40
            sc = min(W / (bx2 - bx1), H / (by2 - by1))
            ox = (W - sc * (bx2 - bx1)) / 2 - sc * bx1
            oy = 30 + (H - sc * (by2 - by1)) / 2 + sc * by2
            return sc, ox, oy

        def w2s(self, x, y, box):
            sc, ox, oy = box
            return QtCore.QPointF(ox + sc * x, oy - sc * y)

        def s2w(self, px, py, box):
            sc, ox, oy = box
            return (px - ox) / sc, (oy - py) / sc

        def handles(self, A, L):
            st = self.state
            p = st.par
            xc = 0.53 + 0.25 * p[0]
            out = {}

            def wall(u, side, gap):
                i = min(N_SEC - 1, int(u * N_SEC))
                d = 2 * math.sqrt(A[i] / math.pi)
                x, y, dx, dy = centreline(u * L, L)
                return x + side * (-dy) * (d / 2 + gap), y + side * dx * (d / 2 + gap)
            out["tongue"] = wall(min(0.85, max(0.3, xc)), -1, 0.0)
            out["jaw"] = wall(0.93, -1, 1.8)
            x, y, _, _ = centreline(L, L)
            out["lips"] = (x + 0.4, y)
            out["pharynx"] = wall(0.22, +1, 0.0)
            out["larynx"] = (0.0, -1.2)
            return out

        def paintEvent(self, ev):
            st = self.state
            A, L = st.geometry()
            box = self._box(L)
            qp = QtGui.QPainter(self)
            qp.setRenderHint(QtGui.QPainter.Antialiasing)
            qp.fillRect(self.rect(), QtGui.QColor(PANEL))
            n = 240
            up, lo = [], []
            tongue_pts, tip_pts = [], []
            for j in range(n + 1):
                s = j / n * L
                i = min(N_SEC - 1, int(s / L * N_SEC))
                d = 2 * math.sqrt(A[i] / math.pi)
                x, y, dx, dy = centreline(s, L)
                nx, ny = -dy, dx
                up.append(self.w2s(x + nx * d / 2, y + ny * d / 2, box))
                lw = self.w2s(x - nx * d / 2, y - ny * d / 2, box)
                lo.append(lw)
                u = s / L
                if 0.35 <= u <= 0.80:
                    tongue_pts.append(lw)
                elif 0.80 < u <= 0.90:
                    tip_pts.append(lw)
            poly = QtGui.QPolygonF(up + lo[::-1])
            qp.setPen(QtCore.Qt.NoPen)
            qp.setBrush(QtGui.QColor(AIR))
            qp.drawPolygon(poly)
            # tissue outlines
            pen = QtGui.QPen(QtGui.QColor(TUBE), 3)
            qp.setPen(pen)
            qp.drawPolyline(QtGui.QPolygonF(up))
            qp.drawPolyline(QtGui.QPolygonF(lo))
            qp.setPen(QtGui.QPen(QtGui.QColor(TONGUE), 6, QtCore.Qt.SolidLine, QtCore.Qt.RoundCap))
            if len(tongue_pts) > 1:
                qp.drawPolyline(QtGui.QPolygonF(tongue_pts))
            qp.setPen(QtGui.QPen(QtGui.QColor(ORANGE), 6, QtCore.Qt.SolidLine, QtCore.Qt.RoundCap))
            if len(tip_pts) > 1:
                qp.drawPolyline(QtGui.QPolygonF(tip_pts))
            # constriction marker
            ic, active = find_constriction(A)
            if active:
                x, y, _, _ = centreline((ic + 0.5) * L / N_SEC, L)
                pt = self.w2s(x, y, box)
                qp.setPen(QtCore.Qt.NoPen)
                qp.setBrush(QtGui.QColor(RED))
                qp.drawEllipse(pt, 6, 6)
            # labels
            f = qp.font()
            f.setPointSizeF(10)
            qp.setFont(f)

            def lab(wx, wy, text, col=DIM, align=QtCore.Qt.AlignCenter):
                pt = self.w2s(wx, wy, box)
                r = QtCore.QRectF(pt.x() - 90, pt.y() - 10, 180, 20)
                qp.setPen(QtGui.QColor(col))
                qp.drawText(r, align, text)
            x, y, _, _ = centreline(0, L)
            lab(x, y - 2.2, "glottis / larynx")
            x, y, _, _ = centreline(0.2 * L, L)
            lab(x - 4.3, y, "pharynx")
            x, y, _, _ = centreline(0.62 * L, L)
            lab(x + 3.0, y - 2.4, "tongue body", TONGUE)
            x, y, _, _ = centreline(0.86 * L, L)
            lab(x, y - 4.6, "tongue tip", ORANGE)
            x, y, _, _ = centreline(0.75 * L, L)
            i = int(0.75 * N_SEC)
            lab(x, y + math.sqrt(A[i] / math.pi) + 1.0, "oral cavity")
            x, y, _, _ = centreline(L, L)
            lab(x + 3.2, y + 1.6, "lips %.2f cm²" % A[-1], TEXT)
            # handles
            if self.show_handles:
                for k, (hx, hy) in self.handles(A, L).items():
                    pt = self.w2s(hx, hy, box)
                    on = self.hover == k or (self.drag and self.drag["kind"] == k)
                    qp.setPen(QtGui.QPen(QtGui.QColor(CYAN if on else TEXT), 2))
                    qp.setBrush(QtGui.QColor(21, 75, 99, 180) if on else QtGui.QColor(40, 44, 52, 160))
                    qp.drawEllipse(pt, 9 if on else 7, 9 if on else 7)
            # header text
            f.setPointSizeF(11)
            qp.setFont(f)
            qp.setPen(QtGui.QColor(TEXT))
            qp.drawText(QtCore.QRectF(12, 6, self.width() - 24, 22), QtCore.Qt.AlignLeft,
                        "Articulatory instrument  ·  %s  ·  L = %.1f cm" % (st.preset_name, L))
            qp.setPen(QtGui.QColor(DIM))
            f.setPointSizeF(9)
            qp.setFont(f)
            qp.drawText(QtCore.QRectF(12, self.height() - 22, self.width() - 24, 18), QtCore.Qt.AlignLeft,
                        "Simplified articulatory model — tube widths are the actual area function (d = 2√(A/π)). "
                        "Drag tongue, jaw, lips, pharynx, larynx; wheel on tongue = constriction.")
            if self.res is not None and len(self.res):
                qp.setPen(QtGui.QColor(RED))
                qp.drawText(QtCore.QRectF(12, 26, self.width() - 24, 18), QtCore.Qt.AlignLeft,
                            "R  " + "  ".join("%.0f" % r for r in self.res[:5]) + " Hz")
            if self.badge:
                qp.setPen(QtGui.QColor(YELLOW))
                f.setPointSizeF(11)
                f.setBold(True)
                qp.setFont(f)
                qp.drawText(QtCore.QRectF(12, 6, self.width() - 24, 22), QtCore.Qt.AlignRight, self.badge)
            qp.end()

        def _nearest_u(self, wx, wy, L):
            best, bu = 1e18, 0.5
            for j in range(161):
                u = j / 160
                x, y, _, _ = centreline(u * L, L)
                d = (x - wx) ** 2 + (y - wy) ** 2
                if d < best:
                    best, bu = d, u
            return bu

        def _pick(self, pos):
            A, L = self.state.geometry()
            box = self._box(L)
            best, bk = 26 ** 2, None
            for k, (hx, hy) in self.handles(A, L).items():
                pt = self.w2s(hx, hy, box)
                d = (pt.x() - pos.x()) ** 2 + (pt.y() - pos.y()) ** 2
                if d < best:
                    best, bk = d, k
            if bk is None:
                wx, wy = self.s2w(pos.x(), pos.y(), box)
                u = self._nearest_u(wx, wy, L)
                x, y, dx, dy = centreline(u * L, L)
                side = (wx - x) * (-dy) + (wy - y) * dx
                if 0.3 <= u <= 0.88 and side < 0:
                    bk = "tongue"
                elif u < 0.4 and side > 0:
                    bk = "pharynx"
                elif u > 0.9:
                    bk = "lips"
            return bk

        def mousePressEvent(self, ev):
            if self.state.frozen:
                return
            k = self._pick(ev.position())
            if k is None:
                return
            A, L = self.state.geometry()
            box = self._box(L)
            wx, wy = self.s2w(ev.position().x(), ev.position().y(), box)
            self.state.push_undo()
            self.drag = dict(kind=k, w0=(wx, wy), par0=self.state.par.copy(), L00=self.state.L0, box=box, L=L)
            if k == "tongue":
                u = self._nearest_u(wx, wy, L)
                x, y, dx, dy = centreline(u * L, L)
                self.drag["off0"] = (wx - x) * (-dy) + (wy - y) * dx
            self.drag_started.emit()
            self.update()

        def mouseMoveEvent(self, ev):
            if self.drag is None:
                k = self._pick(ev.position()) if not self.state.frozen else None
                if k != self.hover:
                    self.hover = k
                    self.setCursor(QtCore.Qt.OpenHandCursor if k else QtCore.Qt.ArrowCursor)
                    self.update()
                return
            d = self.drag
            wx, wy = self.s2w(ev.position().x(), ev.position().y(), d["box"])
            dx_, dy_ = wx - d["w0"][0], wy - d["w0"][1]
            st, p0, L = self.state, d["par0"], d["L"]
            k = d["kind"]
            if k == "tongue":
                u = self._nearest_u(wx, wy, L)
                x, y, tx, ty = centreline(u * L, L)
                off = (wx - x) * (-ty) + (wy - y) * tx
                st.set_param(0, (u - 0.53) / 0.25)
                st.set_param(1, p0[1] + (off - d["off0"]) / 2.0)
            elif k == "jaw":
                st.set_param(3, p0[3] - dy_ / 2.5)
            elif k == "lips":
                st.set_param(4, p0[4] + dy_ / 1.5)        # vertical: lip opening
                st.set_param(5, p0[5] + dx_ / 1.5)        # horizontal: protrusion
            elif k == "pharynx":
                st.set_param(6, p0[6] + dx_ / 1.5)
            elif k == "larynx":
                st.set_length(d["L00"] - dy_)
            self.changed.emit()
            self.update()

        def mouseReleaseEvent(self, ev):
            self.drag = None
            self.update()

        def wheelEvent(self, ev):
            if self.state.frozen:
                return
            k = self._pick(ev.position())
            if k == "tongue":
                self.state.set_param(2, self.state.par[2] + ev.angleDelta().y() / 1200)
                self.changed.emit()
                self.update()

    # ------------------------------------------------------------ area editor
    class AreaEditor(QtWidgets.QWidget):
        """Mode B: the actual 40-section area function, drawn directly."""
        changed = Signal()
        drag_started = Signal()

        def __init__(self, state):
            super().__init__()
            self.state = state
            self.setMouseTracking(True)
            self.setMinimumSize(420, 300)
            self.brush_mode = "set"
            self.width_cm = 2.0
            self.smooth = 0.6
            self.log_scale = False
            self.amax = 12.0
            self.mouse = None
            self.painting = False
            self.locking = None
            self.last_x = None

        def _rect(self):
            return QtCore.QRectF(58, 36, self.width() - 76, self.height() - 80)

        def _xmax(self):
            return max(20.0, math.ceil(self.state.L0 + 1))

        def _ymap(self, a):
            r = self._rect()
            if self.log_scale:
                lo, hi = math.log(0.01), math.log(self.amax)
                v = (math.log(max(a, 0.01)) - lo) / (hi - lo)
            else:
                v = a / self.amax
            return r.bottom() - v * r.height()

        def _yinv(self, py):
            r = self._rect()
            v = (r.bottom() - py) / r.height()
            if self.log_scale:
                lo, hi = math.log(0.01), math.log(self.amax)
                return math.exp(lo + v * (hi - lo))
            return v * self.amax

        def _xmap(self, x):
            r = self._rect()
            return r.left() + x / self._xmax() * r.width()

        def _xinv(self, px):
            r = self._rect()
            return (px - r.left()) / r.width() * self._xmax()

        def paintEvent(self, ev):
            st = self.state
            qp = QtGui.QPainter(self)
            qp.setRenderHint(QtGui.QPainter.Antialiasing)
            qp.fillRect(self.rect(), QtGui.QColor(PANEL))
            r = self._rect()
            base = st.base
            L0 = st.L0
            A, L = st.geometry()
            if not self.painting:
                self.amax = max(12.0, 1.15 * max(float(np.max(A)), float(np.max(base))))
            qp.setPen(QtGui.QColor("#232832"))
            f = qp.font()
            f.setPointSizeF(9)
            qp.setFont(f)
            step = 2 if self.amax <= 20 else 5
            if self.log_scale:
                ticks = [0.01, 0.1, 1, 10, 50]
            else:
                ticks = list(np.arange(0, self.amax + 1e-9, step))
            for t in ticks:
                if t > self.amax:
                    continue
                y = self._ymap(t)
                qp.setPen(QtGui.QColor("#232832"))
                qp.drawLine(QtCore.QPointF(r.left(), y), QtCore.QPointF(r.right(), y))
                qp.setPen(QtGui.QColor(DIM))
                qp.drawText(QtCore.QRectF(0, y - 8, r.left() - 6, 16), QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter, "%g" % t)
            for xt in range(0, int(self._xmax()) + 1, 2):
                x = self._xmap(xt)
                qp.drawText(QtCore.QRectF(x - 15, r.bottom() + 4, 30, 16), QtCore.Qt.AlignCenter, str(xt))
            # locked regions
            dx0 = L0 / N_SEC
            for i in np.nonzero(st.locked)[0]:
                qp.fillRect(QtCore.QRectF(self._xmap(i * dx0), r.top(), self._xmap((i + 1) * dx0) - self._xmap(i * dx0), r.height()),
                            QtGui.QColor(90, 80, 30, 80))
            # bars = the acoustically active area function
            ic, active = find_constriction(A)
            dx = L / N_SEC
            for i in range(N_SEC):
                x0, x1 = self._xmap(i * dx), self._xmap((i + 1) * dx)
                col = QtGui.QColor("#9e3836") if (active and A[i] <= 1.6 * A[ic] and abs(i - ic) <= 4) else QtGui.QColor("#2f7891")
                qp.fillRect(QtCore.QRectF(x0 + 0.5, self._ymap(A[i]), x1 - x0 - 1, r.bottom() - self._ymap(A[i])), col)
            qp.setPen(QtGui.QPen(QtGui.QColor(CYAN), 2))
            pts = []
            for i in range(N_SEC):
                pts += [QtCore.QPointF(self._xmap(i * dx), self._ymap(A[i])), QtCore.QPointF(self._xmap((i + 1) * dx), self._ymap(A[i]))]
            qp.drawPolyline(QtGui.QPolygonF(pts))
            qp.setPen(QtGui.QPen(QtGui.QColor(YELLOW), 1, QtCore.Qt.DotLine))
            pts = []
            for i in range(N_SEC):
                pts += [QtCore.QPointF(self._xmap(i * dx0), self._ymap(base[i])), QtCore.QPointF(self._xmap((i + 1) * dx0), self._ymap(base[i]))]
            qp.drawPolyline(QtGui.QPolygonF(pts))
            if self.mouse is not None and r.contains(self.mouse):
                hw = self.width_cm / 2 / self._xmax() * r.width()
                qp.setPen(QtGui.QPen(QtGui.QColor(TEXT), 1, QtCore.Qt.DashLine))
                qp.setBrush(QtCore.Qt.NoBrush)
                qp.drawRect(QtCore.QRectF(self.mouse.x() - hw, r.top(), 2 * hw, r.height()))
            qp.setPen(QtGui.QColor(TEXT))
            f.setPointSizeF(11)
            qp.setFont(f)
            qp.drawText(QtCore.QRectF(12, 6, self.width() - 24, 22), QtCore.Qt.AlignLeft,
                        "Acoustic geometry laboratory  ·  A(x) in cm² vs cm from the glottis  ·  L = %.2f cm" % L)
            f.setPointSizeF(9)
            qp.setFont(f)
            qp.setPen(QtGui.QColor(DIM))
            qp.drawText(QtCore.QRectF(12, self.height() - 22, self.width() - 24, 18), QtCore.Qt.AlignLeft,
                        "Left-drag: draw (%s, width %.1f cm, edge smooth %.2f)   Right-drag: lock/unlock sections   "
                        "dotted = base before articulation   red = active constriction" % (self.brush_mode, self.width_cm, self.smooth))
            qp.end()

        def _apply(self, pos):
            x = self._xinv(pos.x()) * self.state.L0 / max(self.state.geometry()[1], 1e-9)
            a = self._yinv(pos.y())
            xs = [x] if self.last_x is None else list(np.linspace(self.last_x, x, max(2, int(abs(x - self.last_x) / 0.2) + 1)))
            for xi in xs:
                self.state.edit_area(xi, a, self.width_cm, self.smooth, self.brush_mode)
            self.last_x = x
            self.changed.emit()

        def mousePressEvent(self, ev):
            if self.state.frozen:
                return
            pos = ev.position()
            if ev.button() == QtCore.Qt.RightButton:
                self.locking = self._xinv(pos.x())
                return
            self.state.push_undo()
            self.state.bake()
            self.painting = True
            self.last_x = None
            self.drag_started.emit()
            self._apply(pos)
            self.update()

        def mouseMoveEvent(self, ev):
            self.mouse = ev.position()
            if self.painting:
                self._apply(ev.position())
            self.update()

        def mouseReleaseEvent(self, ev):
            if self.locking is not None:
                x2 = self._xinv(ev.position().x())
                a, b = sorted([self.locking, x2])
                xc = (np.arange(N_SEC) + 0.5) * self.state.L0 / N_SEC
                m = (xc >= a) & (xc <= b)
                if m.any():
                    self.state.locked[m] = ~self.state.locked[m].all()
                self.locking = None
            self.painting = False
            self.last_x = None
            self.update()

        def leaveEvent(self, ev):
            self.mouse = None
            self.update()

    return dict(QtCore=QtCore, QtGui=QtGui, QtWidgets=QtWidgets, pg=pg, Bus=Bus, TractView=TractView,
                AreaEditor=AreaEditor, labeled_slider=labeled_slider, QSS=QSS,
                colors=dict(BG=BG, PANEL=PANEL, FRAME=FRAME, TEXT=TEXT, DIM=DIM, CYAN=CYAN, ORANGE=ORANGE,
                            RED=RED, GREEN=GREEN, YELLOW=YELLOW, GREY=GREY))



# ============================================================================
# SESSION PROTOCOL, AUTOMATION, MAIN WINDOW
# ============================================================================
# Praat session protocol (see Interactive_Vocal_Tract_Lab.praat)
# ---------------------------------------------------------------
# Praat writes MANIFEST.json (UTF-8 or UTF-16) with input_file ("" when no
# Sound was selected), session_dir, done_file, error_file, source_name, the
# native phone area functions, ... and blocks in runSubprocess until this
# process exits.  On "Return to Praat" this program writes its WAVs and tables
# into session_dir, then done.json (full description) and done.tsv (one line
# per output: kind <TAB> object name <TAB> file name), and exits.  done.tsv is
# written LAST, atomically, so Praat never sees a half-written result.  If the
# user closes without returning, no done file exists and Praat imports
# nothing.  An unexpected exception is written to error_file.

def read_text_any(path):
    """Praat may write UTF-8 or UTF-16 depending on its preferences."""
    with open(path, "rb") as f:
        raw = f.read()
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        return raw.decode("utf-16")
    if raw.startswith(b"\xef\xbb\xbf"):
        return raw[3:].decode("utf-8")
    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError:
        return raw.decode("latin-1")


def load_manifest(path):
    m = json.loads(read_text_any(path))
    if not isinstance(m, dict):
        raise ValueError("manifest is not a JSON object")
    for k in ("session_dir", "done_file", "error_file"):
        if not isinstance(m.get(k), str) or not m[k]:
            raise ValueError("manifest lacks '%s'" % k)
    if not isinstance(m.get("input_file", ""), str):
        raise ValueError("manifest 'input_file' must be a string")
    m["session_dir"] = os.path.normpath(m["session_dir"])
    return m


def praat_name(s):
    """A safe Praat object name (letters, digits, underscore)."""
    import re
    s = re.sub(r"[^A-Za-z0-9_]+", "_", s).strip("_")
    return s[:60] or "x"


def write_error(manifest, text):
    try:
        with open(manifest["error_file"], "w", encoding="utf-8") as f:
            f.write(text)
    except Exception:
        pass


def table_text(columns, rows):
    """Tab-separated table for Praat's Read Table from tab-separated file."""
    out = ["\t".join(columns)]
    for r in rows:
        out.append("\t".join("%.10g" % float(v) for v in r))
    return "\n".join(out) + "\n"


def vocaltract_text(area_cm2, length_cm):
    """Praat's own text format for a VocalTract object (areas in m2)."""
    L = length_cm / 100.0
    dx = L / N_SEC
    head = ['File type = "ooTextFile"', 'Object class = "VocalTract 2"', "",
            "0", "%.17g" % L, str(N_SEC), "%.17g" % dx, "%.17g" % (dx / 2), "1", "1", "1", "1", "1"]
    return "\n".join(head + ["%.17g" % (float(a) * 1e-4) for a in area_cm2]) + "\n"


def write_outputs(manifest, outputs, summary):
    """outputs: [(kind, name, payload, fs_or_None, description)]; payload is a
    numpy array (Sound, written as 32-bit FLOAT WAV) or a str (text file whose
    extension follows the kind). Writes the files, done.json, then done.tsv
    atomically (the commit point)."""
    import soundfile as sf
    sd = manifest["session_dir"]
    os.makedirs(sd, exist_ok=True)
    rows, desc, used = [], [], set()
    ext = {"table": "tsv", "gesture": "tsv", "tierkeys": "tsv", "vocaltract": "VocalTract", "spectrum": "VocalTract"}
    for k, (kind, name, payload, fs, text) in enumerate(outputs):
        nm = base = praat_name(name)
        j = 2
        while nm in used:
            nm = "%s_%d" % (base, j)
            j += 1
        used.add(nm)
        if payload is None:
            # no file: Praat builds this object itself; the file column holds
            # the parameter it needs (formant ceiling in Hz)
            fn = "%.0f" % float(fs)
            desc.append({"kind": kind, "name": nm, "file": None, "parameter": fn, "description": text})
        elif isinstance(payload, str):
            fn = "out_%02d_%s.%s" % (k, kind, ext.get(kind, "txt"))
            with open(os.path.join(sd, fn), "w", encoding="utf-8", newline="\n") as f:
                f.write(payload)
            desc.append({"kind": kind, "name": nm, "file": fn, "description": text})
        else:
            y = np.asarray(payload, float)
            y = y[:, None] if y.ndim == 1 else y
            fn = "out_%02d_%s.wav" % (k, kind)
            sf.write(os.path.join(sd, fn), y.astype("float32"), int(fs), subtype="FLOAT")
            desc.append({"kind": kind, "name": nm, "file": fn, "fs": int(fs), "channels": int(y.shape[1]),
                         "duration": y.shape[0] / fs, "peak": float(np.max(np.abs(y))) if y.size else 0.0,
                         "description": text})
        rows.append("%s\t%s\t%s" % (kind, nm, fn))
    done_json = os.path.join(sd, "done.json")
    with open(done_json + ".tmp", "w", encoding="utf-8") as f:
        json.dump({"status": "ok", "app": APP_NAME, "version": APP_VERSION, "outputs": desc,
                   "summary": summary, "time": time.strftime("%Y-%m-%d %H:%M:%S")}, f, indent=1,
                  ensure_ascii=False)
    os.replace(done_json + ".tmp", done_json)
    tsv = manifest["done_file"]
    with open(tsv + ".tmp", "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(rows) + "\n")
    os.replace(tsv + ".tmp", tsv)


def load_audio(path, scale=1.0):
    """Mono float64 + sample rate. Multichannel input is mixed to mono (the
    v1.0 behaviour, kept for numerical compatibility)."""
    import soundfile as sf
    try:
        x, fs = sf.read(path, always_2d=True, dtype="float64")
    except Exception as e:
        raise ValueError("Cannot read audio file '%s': %s" % (os.path.basename(path), e))
    if x.shape[0] == 0:
        raise ValueError("The audio file is empty.")
    if not np.all(np.isfinite(x)):
        raise ValueError("The audio contains non-finite samples.")
    return x.mean(axis=1) * float(scale), int(fs)


def resample_to(x, fs_in, fs_out):
    if int(fs_in) == int(fs_out):
        return x
    from fractions import Fraction
    from scipy.signal import resample_poly
    fr = Fraction(int(fs_out), int(fs_in)).limit_denominator(10000)
    return resample_poly(x, fr.numerator, fr.denominator)


def build_outputs(sel, ctx):
    """Assemble the outputs the user chose. ctx keys: fs, src_name, state,
    source (excitation for the render), render (static Full Quality output),
    gesture, transform, gesture_render, performance (raw live output)."""
    outs = []
    src = praat_name(ctx.get("src_name") or "vocal_tract")
    st = ctx["state"]
    A, L = st.geometry() if st.override is None else st.override
    fs = ctx["fs"]
    if sel.get("filtered") and ctx.get("render") is not None:
        outs.append(("render", src + "_vocal_tract", ctx["render"], fs,
                     "Full Quality render, geometry '%s', L %.2f cm" % (st.preset_name, L)))
    if sel.get("gesture_render") and ctx.get("gesture_render") is not None:
        outs.append(("render", src + "_gesture", ctx["gesture_render"], fs, "Full Quality render of the gesture"))
    if sel.get("performance") and ctx.get("performance") is not None:
        outs.append(("performance", src + "_performance", ctx["performance"], fs, "recorded live performance (raw)"))
    if sel.get("excitation") and ctx.get("source") is not None:
        outs.append(("excitation", src + "_excitation", ctx["source"], fs, "excitation used for the render"))
    if sel.get("vocaltract"):
        outs.append(("vocaltract", "IVTL_geometry", vocaltract_text(A, L), None, "current geometry"))
    if sel.get("spectrum"):
        outs.append(("spectrum", "IVTL_transfer_function", vocaltract_text(A, L), None,
                     "Praat builds it with VocalTract: To Spectrum (its convention: 0.02 conj(H))"))
    if sel.get("geometry"):
        rows = [(i + 1, (i + 0.5) * L / N_SEC, A[i]) for i in range(N_SEC)]
        outs.append(("table", "IVTL_geometry_table", table_text(["section", "x_cm", "area_cm2"], rows), None,
                     "geometry: %d sections, length %.4f cm" % (N_SEC, L)))
    g = ctx.get("gesture")
    if g is not None and len(g):
        if sel.get("gesture"):
            cols = ["t", "length_cm"] + ["a%d" % (i + 1) for i in range(N_SEC)] + \
                   ["p%d" % (i + 1) for i in range(7)] + ["f0", "level_db", "tilt", "pnr"]
            rows = [np.concatenate([[g.t[i], g.L[i]], g.area[i], g.par[i], g.src[i]]) for i in range(len(g))]
            outs.append(("gesture", "IVTL_gesture", table_text(cols, rows), None,
                         "gesture: %d control samples at %.0f Hz" % (len(g), GESTURE_RATE)))
        if sel.get("tier"):
            step = max(1, int(round(0.05 * GESTURE_RATE)))
            idx = list(range(0, len(g), step))
            if idx[-1] != len(g) - 1:
                idx.append(len(g) - 1)
            cols = ["t", "length_cm"] + ["a%d" % (i + 1) for i in range(N_SEC)]
            rows = [np.concatenate([[g.t[i], g.L[i]], g.area[i]]) for i in idx]
            outs.append(("tierkeys", "IVTL_trajectory", table_text(cols, rows), None,
                         "keyframes every 50 ms for a VocalTractTier"))
    if sel.get("formant") and ctx.get("render") is not None:
        outs.append(("formant", src + "_vocal_tract", None, ceiling_for(L), "Praat: To Formant (burg) of the render"))
    return outs


def automate(manifest, spec):
    """Headless: render as the spec says and write the outputs (round-trip
    test / batch use). actions: render | cancel | fail | abort."""
    action = spec.get("action", "render")
    if action == "cancel":
        return
    if action == "fail":
        raise RuntimeError("deliberate failure requested by the automation spec")
    if action == "abort":
        os.abort()
    phones = load_phones(manifest.get("phones"))
    st = InstrumentState(phones, bool(manifest.get("creative", 0)))
    st.set_preset(int(spec.get("preset", 1)))
    fs = int(manifest.get("lab_sample_rate", 48000))
    if manifest.get("input_file"):
        x, fs_in = load_audio(manifest["input_file"], manifest.get("source_scale", 1.0))
        if spec.get("native_rate", True):
            fs = fs_in
        else:
            x = resample_to(x, fs_in, fs)
    else:
        x = render_source_offline(fs, int(spec.get("duration", 1.0) * fs), dict(kind=0, f0=120.0, level_db=-26.0))
    A, L = st.geometry()
    y = filter_static(x, fs, A, L, tail_s=float(spec.get("tail", 0.0)))
    ctx = dict(fs=fs, src_name=manifest.get("source_name", "Source"), state=st, source=x, render=y)
    g = None
    if spec.get("trajectory"):
        keys, keyL, cyc, sm = trajectory_preset(int(spec["trajectory"]), st.lim, phones)
        g = gesture_from_keyframes(keys, keyL, len(x) / fs, cyc, sm, st.lim, duration=len(x) / fs)
        ctx["gesture"] = g
        ctx["gesture_render"] = render_gesture_full(x, fs, g, GestureTransform(), st.lim)
    sel = spec.get("outputs", {"filtered": True})
    write_outputs(manifest, build_outputs(sel, ctx), {"mode": "automate", "spec": spec})


HELP_TIPS = {
    "inst": "Articulatory Instrument: drag the anatomy",
    "lab": "Acoustic Geometry Laboratory: draw the 40-section area function",
    "studio": "Gesture and Trajectory Studio: record, edit and render geometry over time",
}


def run_gui(manifest, scenario=None):
    G = build_gui_classes()
    QtCore, QtGui, QtWidgets, pg = G["QtCore"], G["QtGui"], G["QtWidgets"], G["pg"]
    C = G["colors"]
    slider = G["labeled_slider"]

    # the audio callback shares the interpreter lock with the GUI: a 1 ms
    # switch interval (default 5 ms, i.e. ~a whole 256-sample block) lets the
    # audio thread in promptly
    sys.setswitchinterval(0.001)
    app = QtWidgets.QApplication.instance() or QtWidgets.QApplication(sys.argv)
    app.setApplicationName(APP_NAME)
    app.setStyleSheet(G["QSS"])

    class MainWindow(QtWidgets.QMainWindow):
        def __init__(self):
            super().__init__()
            self.manifest = manifest
            self.returned = False
            self.setWindowTitle("%s %s" % (APP_NAME, APP_VERSION))
            m = manifest or {}
            self.phones = load_phones(m.get("phones"))
            self.state = InstrumentState(self.phones, bool(m.get("creative", 0)))
            self.state.set_preset(int(m.get("initial_geometry", 1)))
            self.fs = int(m.get("lab_sample_rate", 48000))
            self.bus = G["Bus"]()
            self.engine = EngineProxy(self.fs, int(m.get("block", 512)), 8192, 128, bool(m.get("creative", 0)))
            self.ext = None
            self.ext_name = ""
            if m.get("input_file"):
                x, fs_in = load_audio(m["input_file"], m.get("source_scale", 1.0))
                self.ext_native = (x, fs_in)
                self.ext = resample_to(x, fs_in, self.fs)
                self.ext_name = m.get("source_name", "Source")
                self.engine.source.set_external(self.ext)
            src0 = int(m.get("initial_source", 1)) - 1
            if src0 == 8 and self.ext is None:
                src0 = 0
            self.engine.source.set_params(kind=src0)
            self.res = (np.zeros(0), np.zeros(0))
            self.tf_db = None
            self.meas = [float("nan")] * 5
            self.trail = []
            self.gesture = Gesture()
            self.transform = GestureTransform()
            self.morph_target = None
            self.gesture_undo = []
            self.last_render = None          # (excitation, output, label)
            self.gesture_render = None
            self.performance = None
            self.full_hop = 0.010
            self.render_thread = None
            self.render_cancel = threading.Event()
            self.audio_error = ""
            self.recording = False
            self.rec_clock0 = 0
            self.gesture_pos = None
            self.cb_tail = QtWidgets.QCheckBox()
            self._build()
            self.worker = DisplayWorker(self.state)
            self.analysis = AnalysisWorker(self.engine, on_spectra=True, on_columns=True, on_formants=True)
            self.bus.render_progress.connect(lambda p: self.progress.setValue(int(100 * p)))
            self.bus.render_done.connect(self.on_render_done)
            self.bus.message.connect(lambda s: self.statusBar().showMessage(s, 8000))
            self.worker.start()
            self.analysis.start()
            self.scrubbing = False
            self.timer = QtCore.QTimer(self)
            self.timer.timeout.connect(self.tick)
            self.timer.start(33)
            self.geometry_changed()

        # ---------------------------------------------------------- layout
        def _build(self):
            self.resize(1500, 920)
            tb = QtWidgets.QToolBar("Transport")
            tb.setMovable(False)
            tb.setIconSize(QtCore.QSize(1, 1))
            self.addToolBar(tb)
            self.mode_btns = []
            for i, (k, nm) in enumerate((("inst", "Instrument"), ("lab", "Geometry Lab"), ("studio", "Gesture Studio"))):
                b = QtWidgets.QPushButton(nm)
                b.setCheckable(True)
                b.setToolTip(HELP_TIPS[k])
                b.clicked.connect(lambda _=False, i=i: self.set_mode(i))
                tb.addWidget(b)
                self.mode_btns.append(b)
            tb.addSeparator()
            self.b_audio = self._tbtn(tb, "Audio on", self.toggle_audio, True)
            self.b_mon = self._tbtn(tb, "Hear: Filtered", self.toggle_monitor, True)
            self.b_match = self._tbtn(tb, "Level match", self.toggle_match, True)
            self.b_freeze = self._tbtn(tb, "Freeze", self.toggle_freeze, True)
            self.b_srclock = self._tbtn(tb, "Lock source", self.toggle_srclock, True)
            self._tbtn(tb, "Undo", self.undo)
            self._tbtn(tb, "Redo", self.redo)
            self._tbtn(tb, "Reset", self.reset)
            tb.addSeparator()
            vb = QtWidgets.QToolButton()
            vb.setText("View")
            vb.setPopupMode(QtWidgets.QToolButton.InstantPopup)
            vm = QtWidgets.QMenu(vb)
            self.b_class = vm.addAction("Classroom")
            self.b_class.setCheckable(True)
            self.b_class.triggered.connect(lambda _=False: self.toggle_classroom())
            self.b_perf = vm.addAction("Performance")
            self.b_perf.setCheckable(True)
            self.b_perf.triggered.connect(lambda _=False: self.toggle_performance())
            vm.addSeparator()
            vm.addAction("Full screen", self.toggle_fullscreen)
            vb.setMenu(vm)
            tb.addWidget(vb)
            self._tbtn(tb, "Experiments", self.experiments_menu)
            self._tbtn(tb, "Settings", self.settings_dialog)
            self._tbtn(tb, "Help", self.show_help)
            tb.addSeparator()
            self.b_return = QtWidgets.QPushButton("Return to Praat" if self.manifest else "Export...")
            self.b_return.setObjectName("hot")
            self.b_return.clicked.connect(self.return_to_praat)
            tb.addWidget(self.b_return)

            # classroom bar (hidden unless Classroom)
            self.class_bar = QtWidgets.QWidget()
            cl = QtWidgets.QHBoxLayout(self.class_bar)
            for k, v in enumerate("AEIOU"):
                b = QtWidgets.QPushButton(v)
                b.setObjectName("big")
                b.clicked.connect(lambda _=False, k=k: self.apply_preset(("geo", k + 1)))
                cl.addWidget(b)
            self.class_f0 = slider("F0 (Hz)", 50, 800, 120, "%.0f", log=True, big=True)
            self.class_f0.slider.valueChanged.connect(lambda _: self.set_f0(self.class_f0.value()))
            cl.addWidget(self.class_f0, 3)
            self.b_pn = QtWidgets.QPushButton("Periodic")
            self.b_pn.setObjectName("big")
            self.b_pn.setCheckable(True)
            self.b_pn.clicked.connect(self.toggle_periodic_noise)
            cl.addWidget(self.b_pn)
            self.class_bar.hide()

            # centre: modes | analysis
            self.stack = QtWidgets.QStackedWidget()
            self.tract = G["TractView"](self.state)
            self.tract.changed.connect(self.geometry_changed)
            self.editor = G["AreaEditor"](self.state)
            self.editor.changed.connect(self.geometry_changed)
            self.stack.addWidget(self._wrap_tract())
            self.stack.addWidget(self._wrap_editor())
            self.stack.addWidget(self._build_studio())
            self.analysis_w = self._build_analysis()
            self.split = QtWidgets.QSplitter(QtCore.Qt.Horizontal)
            self.split.addWidget(self.stack)
            self.split.addWidget(self.analysis_w)
            self.split.setStretchFactor(0, 3)
            self.split.setStretchFactor(1, 2)
            self.split.setChildrenCollapsible(False)
            self.analysis_w.setMinimumWidth(420)
            self.split.setSizes([800, 700])
            central = QtWidgets.QWidget()
            v = QtWidgets.QVBoxLayout(central)
            v.setContentsMargins(6, 6, 6, 6)
            v.addWidget(self.class_bar)
            v.addWidget(self.split, 1)
            self.setCentralWidget(central)

            # docks
            self.src_dock = QtWidgets.QDockWidget("Excitation", self)
            sa = QtWidgets.QScrollArea()
            sa.setWidgetResizable(True)
            sa.setFrameShape(QtWidgets.QFrame.NoFrame)
            sa.setWidget(self._build_source())
            sa.setMinimumHeight(90)
            self.src_dock.setWidget(sa)
            self.src_dock.setFeatures(QtWidgets.QDockWidget.DockWidgetMovable | QtWidgets.QDockWidget.DockWidgetFloatable)
            self.addDockWidget(QtCore.Qt.BottomDockWidgetArea, self.src_dock)
            self.preset_dock = QtWidgets.QDockWidget("Presets", self)
            self.preset_dock.setWidget(self._build_presets())
            self.addDockWidget(QtCore.Qt.LeftDockWidgetArea, self.preset_dock)
            self.resizeDocks([self.preset_dock], [230], QtCore.Qt.Horizontal)
            self.resizeDocks([self.src_dock], [190], QtCore.Qt.Vertical)

            sb = self.statusBar()
            self.st_audio = QtWidgets.QLabel()
            self.st_lat = QtWidgets.QLabel()
            self.st_prot = QtWidgets.QLabel()
            for w in (self.st_audio, self.st_lat, self.st_prot):
                sb.addPermanentWidget(w)
            self.progress = QtWidgets.QProgressBar()
            self.progress.setMaximumWidth(160)
            self.progress.hide()
            sb.addPermanentWidget(self.progress)
            self.set_mode(0)

            for seq, fn in (("Space", self.toggle_audio_key), ("Ctrl+Z", self.undo), ("Ctrl+Y", self.redo),
                            ("F11", self.toggle_fullscreen), ("R", self.toggle_record), ("P", self.play_gesture)):
                QtGui.QShortcut(QtGui.QKeySequence(seq), self, activated=fn)
            for k in range(5):
                QtGui.QShortcut(QtGui.QKeySequence(str(k + 1)), self,
                                activated=lambda k=k: self.apply_preset(("geo", k + 1)))

        def _button_grid(self, items, cols):
            g = QtWidgets.QGridLayout()
            g.setHorizontalSpacing(4)
            g.setVerticalSpacing(3)
            for i, it in enumerate(items):
                if isinstance(it, tuple):
                    b = QtWidgets.QPushButton(it[0])
                    b.clicked.connect(it[1])
                    it = b
                g.addWidget(it, i // cols, i % cols)
            return g

        def _tbtn(self, tb, text, fn, checkable=False):
            b = QtWidgets.QPushButton(text)
            b.setCheckable(checkable)
            b.clicked.connect(fn)
            tb.addWidget(b)
            return b

        def _wrap_tract(self):
            w = QtWidgets.QWidget()
            v = QtWidgets.QVBoxLayout(w)
            v.setContentsMargins(0, 0, 0, 0)
            v.addWidget(self.tract, 1)
            box = QtWidgets.QGroupBox("Articulatory parameters")
            box.setCheckable(True)
            box.setChecked(False)
            g = QtWidgets.QGridLayout(box)
            self.par_sliders = []
            for i, nm in enumerate(PARAM_NAMES):
                lo, hi = PARAM_RANGE[i]
                s = slider(nm, lo, hi, 0.0, "%.2f")
                s.slider.valueChanged.connect(lambda _, i=i, s=s: self._par_from_slider(i, s))
                g.addWidget(s, i // 2, i % 2)
                self.par_sliders.append(s)
            self.len_slider = slider("Tract length (cm)", self.state.lim.l_min, self.state.lim.l_max, self.state.L0, "%.1f")
            self.len_slider.slider.valueChanged.connect(lambda _: self._len_from_slider())
            g.addWidget(self.len_slider, 4, 0)
            self.cb_handles = QtWidgets.QCheckBox("Show handles")
            self.cb_handles.setChecked(True)
            self.cb_handles.toggled.connect(lambda on: (setattr(self.tract, "show_handles", on), self.tract.update()))
            g.addWidget(self.cb_handles, 4, 1)
            box.toggled.connect(lambda on: [c.setVisible(on) for c in box.findChildren(QtWidgets.QWidget)])
            for c in box.findChildren(QtWidgets.QWidget):
                c.setVisible(False)
            v.addWidget(box)
            return w

        def _par_from_slider(self, i, s):
            if self.state.frozen:
                return
            self.state.set_param(i, s.value())
            self.geometry_changed(from_slider=True)

        def _len_from_slider(self):
            if self.state.frozen:
                return
            self.state.set_length(self.len_slider.value())
            self.geometry_changed(from_slider=True)

        def _wrap_editor(self):
            w = QtWidgets.QWidget()
            v = QtWidgets.QVBoxLayout(w)
            v.setContentsMargins(0, 0, 0, 0)
            bar = QtWidgets.QHBoxLayout()
            self.brush = QtWidgets.QComboBox()
            self.brush.addItems(["set", "expand", "constrict"])
            self.brush.currentTextChanged.connect(lambda t: setattr(self.editor, "brush_mode", t))
            bar.addWidget(QtWidgets.QLabel("Brush"))
            bar.addWidget(self.brush)
            self.ed_w = slider("Width (cm)", 0.3, 8, 2.0, "%.1f")
            self.ed_w.slider.valueChanged.connect(lambda _: setattr(self.editor, "width_cm", self.ed_w.value()))
            self.ed_s = slider("Edge smooth", 0, 1, 0.6, "%.2f")
            self.ed_s.slider.valueChanged.connect(lambda _: setattr(self.editor, "smooth", self.ed_s.value()))
            bar.addWidget(self.ed_w, 2)
            bar.addWidget(self.ed_s, 2)
            v.addLayout(bar)
            v.addWidget(self.editor, 1)
            bar2 = []
            for text, fn in (("Smooth", lambda: self._geo_op(lambda: self.state.smooth_base(0.6))),
                             ("Expand ×1.25", lambda: self._geo_op(lambda: self.state.scale_base(1.25))),
                             ("Contract ×0.8", lambda: self._geo_op(lambda: self.state.scale_base(0.8))),
                             ("Stretch +1 cm", lambda: self._geo_op(lambda: self.state.set_length(self.state.L0 + 1))),
                             ("Compress −1 cm", lambda: self._geo_op(lambda: self.state.set_length(self.state.L0 - 1))),
                             ("Unlock all", lambda: (self.state.locked.__setitem__(slice(None), False), self.editor.update())),
                             ("Log scale", self._toggle_log),
                             ("Save geometry...", self.save_geometry), ("Load geometry...", self.load_geometry)):
                bar2.append((text, fn))
            v.addLayout(self._button_grid(bar2, 5))
            return w

        def _toggle_log(self):
            self.editor.log_scale = not self.editor.log_scale
            self.editor.update()

        def _geo_op(self, fn):
            if self.state.frozen:
                return
            self.state.push_undo()
            self.state.bake()
            fn()
            self.state.preset_name = "Edited geometry"
            self.geometry_changed()

        # ------------------------------------------------------- analysis
        def _build_analysis(self):
            w = QtWidgets.QSplitter(QtCore.Qt.Vertical)
            self.tf_plot = pg.PlotWidget(title="Transfer function |H(f)|, dB — from the tube geometry")
            self.tf_plot.setLabel("bottom", "Hz")
            self.tf_plot.showGrid(x=True, y=True, alpha=0.15)
            self.tf_curve = self.tf_plot.plot(pen=pg.mkPen(C["ORANGE"], width=2))
            self.ph_curve = self.tf_plot.plot(pen=pg.mkPen(C["GREY"], width=1, style=QtCore.Qt.DotLine))
            self.res_items = []
            self.spec_plot = pg.PlotWidget(title="Spectra (dB): grey excitation · cyan output · orange excitation + H")
            self.spec_plot.showGrid(x=True, y=True, alpha=0.15)
            self.sp_src = self.spec_plot.plot(pen=pg.mkPen(C["GREY"], width=1))
            self.sp_out = self.spec_plot.plot(pen=pg.mkPen(C["CYAN"], width=1.5))
            self.sp_pred = self.spec_plot.plot(pen=pg.mkPen(C["ORANGE"], width=1, style=QtCore.Qt.DashLine))
            row = QtWidgets.QSplitter(QtCore.Qt.Horizontal)
            self.vow = pg.PlotWidget(title="F1/F2 (Hz): dot = model R1/R2, ring = measured F1/F2")
            self.vow.invertX(True)
            self.vow.invertY(True)
            self.vow.setXRange(400, 2800)
            self.vow.setYRange(150, 1100)
            self.vow.setLabel("bottom", "F2")
            self.vow.setLabel("left", "F1")
            for k in range(5):
                A, L = articulate(*preset_geometry(k + 1, self.state.lim, self.phones), np.zeros(7), self.state.lim)
                _, _, f, _ = analyse_tf(A, L)
                if len(f) >= 2:
                    self.vow.plot([f[1]], [f[0]], pen=None, symbol="o", symbolSize=8, symbolBrush="#7f84b3")
                    t = pg.TextItem("aeiou"[k], color="#b3b8e6", anchor=(-0.4, 0.5))
                    t.setPos(f[1], f[0])
                    self.vow.addItem(t)
            self.trail_curve = self.vow.plot(pen=pg.mkPen("#3f7f95", width=1))
            self.cur_pt = self.vow.plot([], [], pen=None, symbol="o", symbolSize=13, symbolBrush=C["CYAN"])
            self.meas_pt = self.vow.plot([], [], pen=None, symbol="o", symbolSize=18, symbolBrush=None,
                                         symbolPen=pg.mkPen(C["YELLOW"], width=2))
            tbl = QtWidgets.QWidget()
            tv = QtWidgets.QVBoxLayout(tbl)
            tv.setContentsMargins(0, 0, 0, 0)
            self.table = QtWidgets.QTableWidget(5, 3)
            self.table.setHorizontalHeaderLabels(["R (Hz)", "BW (Hz)", "F meas. (Hz)"])
            self.table.verticalHeader().setVisible(True)
            self.table.horizontalHeader().setSectionResizeMode(QtWidgets.QHeaderView.Stretch)
            self.table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
            tv.addWidget(self.table)
            self.meas_note = QtWidgets.QLabel()
            self.meas_note.setWordWrap(True)
            self.meas_note.setStyleSheet("color:%s; font-size:9pt" % C["DIM"])
            tv.addWidget(self.meas_note)
            ctl = QtWidgets.QHBoxLayout()
            self.range_cb = QtWidgets.QComboBox()
            self.range_cb.addItems(["0-3000 Hz", "0-5000 Hz", "0-8000 Hz"])
            self.range_cb.setCurrentIndex(1)
            self.range_cb.currentIndexChanged.connect(lambda _: self.redraw_tf())
            self.cb_phase = QtWidgets.QCheckBox("phase")
            self.cb_phase.toggled.connect(lambda _: self.redraw_tf())
            self.cb_trail = QtWidgets.QCheckBox("trail")
            self.cb_trail.setChecked(True)
            ctl.addWidget(self.range_cb)
            ctl.addWidget(self.cb_phase)
            ctl.addWidget(self.cb_trail)
            tv.addLayout(ctl)
            row.addWidget(self.vow)
            row.addWidget(tbl)
            self.sg_plot = pg.PlotWidget(title="Scrolling spectrogram of the output: lines = model R1–R3, dots = measured F1–F3")
            self.sg_img = pg.ImageItem()
            self.sg_plot.addItem(self.sg_img)
            self.sg_cols = 500
            self.sg_bins = 1024 // 2 + 1
            self.sg = np.full((self.sg_cols, self.sg_bins), -120.0)
            self.r_hist = np.full((self.sg_cols, 3), np.nan)
            self.f_hist = np.full((self.sg_cols, 3), np.nan)
            lut = pg.colormap.get("inferno").getLookupTable(0, 1, 256)
            self.sg_img.setLookupTable(lut)
            self.r_curves = [self.sg_plot.plot(pen=pg.mkPen(c, width=2)) for c in (C["RED"], C["GREEN"], C["ORANGE"])]
            self.f_scatter = pg.ScatterPlotItem(size=4, pen=None, brush=pg.mkBrush(C["YELLOW"]))
            self.sg_plot.addItem(self.f_scatter)
            w.addWidget(self.tf_plot)
            w.addWidget(self.spec_plot)
            w.addWidget(row)
            w.addWidget(self.sg_plot)
            w.setSizes([230, 200, 250, 220])
            return w

        # --------------------------------------------------------- source
        def _build_source(self):
            w = QtWidgets.QWidget()
            g = QtWidgets.QGridLayout(w)
            self.src_cb = QtWidgets.QComboBox()
            self.src_cb.addItems(SOURCE_NAMES)
            self.src_cb.setCurrentIndex(self.engine.source.kind)
            self.src_cb.currentIndexChanged.connect(self.set_source_kind)
            g.addWidget(QtWidgets.QLabel("Source"), 0, 0)
            g.addWidget(self.src_cb, 0, 1, 1, 3)
            self.f0_s = slider("F0 (Hz)", 50, 800, 120, "%.0f", log=True)
            self.f0_s.slider.valueChanged.connect(lambda _: self.set_f0(self.f0_s.value()))
            self.lev_s = slider("Level (dB RMS)", -50, -6, -26, "%.0f")
            self.lev_s.slider.valueChanged.connect(lambda _: self._src(level_db=self.lev_s.value()))
            self.tilt_s = slider("Tilt (dB/oct)", -12, 6, 0, "%.1f")
            self.tilt_s.slider.valueChanged.connect(lambda _: self._src(tilt=self.tilt_s.value()))
            self.pnr_s = slider("Periodic/noise (dB)", -20, 40, 20, "%.0f")
            self.pnr_s.slider.valueChanged.connect(lambda _: self._src(pnr=self.pnr_s.value()))
            g.setContentsMargins(6, 4, 6, 4)
            g.setVerticalSpacing(2)
            g.addWidget(self.f0_s, 1, 0, 1, 2)
            g.addWidget(self.lev_s, 1, 2, 1, 2)
            g.addWidget(self.tilt_s, 2, 0, 1, 2)
            g.addWidget(self.pnr_s, 2, 2, 1, 2)
            hb = QtWidgets.QHBoxLayout()
            b = QtWidgets.QPushButton("Fire impulse")
            b.clicked.connect(lambda: self.engine.send(("impulse",)))
            hb.addWidget(b)
            self.imp_rep = QtWidgets.QCheckBox("repeat every 0.5 s")
            self.imp_rep.toggled.connect(lambda on: self.engine.source.set_params(impulse_every=0.5 if on else 0.0))
            hb.addWidget(self.imp_rep)
            g.addLayout(hb, 3, 0, 1, 4)
            ext = QtWidgets.QGroupBox("External Sound")
            ev = QtWidgets.QVBoxLayout(ext)
            self.wave = pg.PlotWidget()
            self.wave.setMaximumHeight(90)
            self.wave.hideAxis("left")
            self.wave_curve = self.wave.plot(pen=pg.mkPen(C["GREY"], width=1))
            self.ext_head = pg.InfiniteLine(0, pen=pg.mkPen(C["CYAN"], width=2), movable=True)
            self.ext_head.sigDragged.connect(self._seek)
            self.wave.addItem(self.ext_head)
            self.loop_reg = pg.LinearRegionItem([0, 1], brush=pg.mkBrush(63, 200, 240, 30))
            self.loop_reg.sigRegionChanged.connect(self._loop_changed)
            self.wave.addItem(self.loop_reg)
            ev.addWidget(self.wave)
            self.b_srcplay = QtWidgets.QPushButton("Pause source")
            self.b_srcplay.clicked.connect(self.toggle_source_play)
            self.cb_loop = QtWidgets.QCheckBox("Loop region")
            self.cb_loop.setToolTip("Seamless loop of the shaded region")
            self.cb_loop.toggled.connect(self._loop_changed)
            ev.addLayout(self._button_grid([self.b_srcplay,
                                            ("Rewind", lambda: self._seek_to(self.engine.source.loop_a / self.fs
                                                                             if self.engine.source.loop_on else 0)),
                                            self.cb_loop, ("Load sound file...", self.load_sound_file)], 4))
            self.ext_label = QtWidgets.QLabel()
            self.ext_label.setWordWrap(True)
            ev.addWidget(self.ext_label)
            g.addWidget(ext, 0, 4, 4, 1)
            g.setColumnStretch(1, 2)
            g.setColumnStretch(3, 2)
            g.setColumnStretch(4, 3)
            self._show_external()
            self.src_widgets = [self.src_cb, self.f0_s, self.lev_s, self.tilt_s, self.pnr_s]
            return w

        def _show_external(self):
            if self.ext is None:
                self.wave_curve.setData([], [])
                self.ext_label.setText("no external Sound (select one in Praat, or Load sound file...)")
                return
            n = len(self.ext)
            step = max(1, n // 4000)
            env = np.abs(self.ext[:n // step * step]).reshape(-1, step).max(axis=1)
            t = np.arange(len(env)) * step / self.fs
            self.wave_curve.setData(np.concatenate([t, t[::-1]]), np.concatenate([env, -env[::-1]]))
            self.loop_reg.setRegion([0, n / self.fs])
            self.ext_label.setText("%s  (%.2f s)" % (self.ext_name, n / self.fs))

        def _seek(self):
            self._seek_to(self.ext_head.value())

        def _seek_to(self, t):
            if self.ext is not None:
                self.engine.source.set_params(ext_pos=int(np.clip(t * self.fs, 0, len(self.ext) - 1)), ext_playing=True)

        def _loop_changed(self, *_):
            if self.ext is None:
                return
            a, b = self.loop_reg.getRegion()
            n = len(self.ext)
            self.engine.source.set_params(loop_on=self.cb_loop.isChecked(),
                                          loop_a=int(np.clip(a * self.fs, 0, n - 1)),
                                          loop_b=int(np.clip(b * self.fs, 1, n)))

        def toggle_source_play(self):
            s = self.engine.source
            if not s.ext_playing and s.ext is not None and s.ext_pos >= (s.loop_b if s.loop_on else len(s.ext)) - 1:
                s.set_params(ext_pos=s.loop_a if s.loop_on else 0)
            s.set_params(ext_playing=not s.ext_playing)

        def _src(self, **kw):
            if self.b_srclock.isChecked():
                return
            self.engine.source.set_params(**kw)

        def set_f0(self, f):
            if self.b_srclock.isChecked():
                return
            self.engine.source.set_params(f0=float(f))
            for s in (self.f0_s, self.class_f0):
                s.set_value(f)

        def set_source_kind(self, k):
            if self.b_srclock.isChecked():
                self.src_cb.blockSignals(True)
                self.src_cb.setCurrentIndex(self.engine.source.kind)
                self.src_cb.blockSignals(False)
                return
            if k == 8 and self.ext is None:
                self.bus.message.emit("No external Sound: select one in Praat before starting, or Load sound file...")
                self.src_cb.setCurrentIndex(self.engine.source.kind)
                return
            self.engine.source.set_params(kind=k)
            if k == 8:
                self.engine.source.set_params(ext_playing=True)

        def toggle_periodic_noise(self):
            k = 3 if self.b_pn.isChecked() else 0
            self.b_pn.setText("Noise" if k == 3 else "Periodic")
            self.src_cb.setCurrentIndex(k)

        def load_sound_file(self):
            p, _ = QtWidgets.QFileDialog.getOpenFileName(self, "Sound file as excitation", "",
                                                         "Audio (*.wav *.aif *.aiff *.flac *.ogg)")
            if not p:
                return
            try:
                x, fs_in = load_audio(p)
            except Exception as e:
                QtWidgets.QMessageBox.warning(self, APP_NAME, str(e))
                return
            self.ext = resample_to(x, fs_in, self.fs)
            self.ext_name = os.path.basename(p)
            self.engine.source.set_external(self.ext)
            self._show_external()
            self.src_cb.setCurrentIndex(8)

        # -------------------------------------------------------- presets
        def _build_presets(self):
            w = QtWidgets.QWidget()
            v = QtWidgets.QVBoxLayout(w)
            self.tree = QtWidgets.QTreeWidget()
            self.tree.setHeaderHidden(True)
            self.tree.setMinimumWidth(150)
            for cat, items in PRESET_TREE:
                it = QtWidgets.QTreeWidgetItem([cat])
                for nm, ref in items:
                    c = QtWidgets.QTreeWidgetItem([nm])
                    c.setData(0, QtCore.Qt.UserRole, ref)
                    it.addChild(c)
                self.tree.addTopLevelItem(it)
                it.setExpanded(cat in ("Human Vowels", "Physical Acoustics", "Experimental Cavities"))
            self.tree.itemActivated.connect(self._preset_activated)
            self.tree.itemClicked.connect(self._preset_activated)
            v.addWidget(self.tree)
            note = QtWidgets.QLabel("Geometries apply at once; gestures load into the Gesture Studio.")
            note.setWordWrap(True)
            v.addWidget(note)
            return w

        def _preset_activated(self, item, *_):
            ref = item.data(0, QtCore.Qt.UserRole)
            if ref:
                self.apply_preset(tuple(ref))

        def apply_preset(self, ref):
            kind, k = ref
            if kind == "geo":
                if self.state.frozen:
                    self.bus.message.emit("Geometry is frozen.")
                    return
                self.state.push_undo()
                self.state.set_preset(k)
                self.geometry_changed()
            else:
                lim = self.state.lim
                tr = GestureTransform()
                if kind == "traj":
                    keys, keyL, cyc, sm = trajectory_preset(k, lim, self.phones)
                    dur = 4.0 if cyc else 2.0
                    g = gesture_from_keyframes(keys, keyL, dur, cyc, sm, lim, duration=dur)
                    g.name = TRAJ_NAMES[k - 1]
                    tr.mode = "loop" if cyc else "once"
                else:
                    if k == "breath_slow":
                        keys, keyL, cyc, sm = trajectory_preset(6, lim, self.phones)
                        g = gesture_from_keyframes(keys, keyL, 6.0, True, True, lim, duration=6.0)
                        tr.mode = "loop"
                    elif k == "sweep_pp":
                        keys, keyL, cyc, sm = trajectory_preset(5, lim, self.phones)
                        g = gesture_from_keyframes(keys, keyL, 3.0, False, True, lim, duration=3.0)
                        tr.mode = "pingpong"
                    elif k == "cycle_shallow":
                        keys, keyL, cyc, sm = trajectory_preset(4, lim, self.phones)
                        g = gesture_from_keyframes(keys, keyL, 5.0, True, True, lim, duration=5.0)
                        tr.mode, tr.depth = "loop", 0.5
                    else:
                        keys, keyL, cyc, sm = trajectory_preset(6, lim, self.phones)
                        g = gesture_from_keyframes(keys, keyL, 4.0, True, True, lim, duration=4.0)
                        tr.mode, tr.length_scale = "loop", 1.6
                    g.name = k
                self.push_gesture_undo()
                self.gesture = g
                self.transform = tr
                self._sync_transform_widgets()
                self.set_mode(2)
                self.refresh_studio()
                self.bus.message.emit("Gesture '%s' loaded (%.1f s). Press Play gesture." % (g.name, g.duration))

        # --------------------------------------------------------- studio
        def _build_studio(self):
            w = QtWidgets.QWidget()
            v = QtWidgets.QVBoxLayout(w)
            v.setContentsMargins(0, 0, 0, 0)
            bar = QtWidgets.QHBoxLayout()
            self.b_rec = QtWidgets.QPushButton("● Record")
            self.b_rec.setCheckable(True)
            self.b_rec.clicked.connect(self.toggle_record)
            self.cb_overdub = QtWidgets.QCheckBox("Overdub selection")
            self.b_gplay = QtWidgets.QPushButton("▶ Play gesture")
            self.b_gplay.clicked.connect(self.play_gesture)
            b_stop = QtWidgets.QPushButton("■ Stop")
            b_stop.clicked.connect(self.stop_gesture)
            self.mode_cb = QtWidgets.QComboBox()
            self.mode_cb.addItems(["once", "loop", "pingpong"])
            self.mode_cb.currentTextChanged.connect(lambda t: setattr(self.transform, "mode", t))
            self.mode_cb.setToolTip("Playback mode")
            for x in (self.b_rec, self.b_gplay, b_stop, self.mode_cb):
                bar.addWidget(x)
            bar.addStretch(1)
            self.b_render = QtWidgets.QPushButton("Render Full Quality")
            self.b_render.setObjectName("hot")
            self.b_render.clicked.connect(self.render_gesture)
            bar.addWidget(self.b_render)
            self.b_play_render = QtWidgets.QPushButton("Play render")
            self.b_play_render.clicked.connect(self.play_render)
            bar.addWidget(self.b_play_render)
            v.addLayout(bar)
            self.cb_srcev = QtWidgets.QCheckBox("Replay excitation changes")
            v.addLayout(self._button_grid([("Trim to selection", self.trim_gesture), ("Undo", self.gesture_undo_fn),
                                           ("Clear", self.clear_gesture), ("Save gesture...", self.save_gesture),
                                           ("Load gesture...", self.load_gesture), ("Morph target...", self.load_morph),
                                           self.cb_overdub, self.cb_srcev], 4))
            self.glw = pg.GraphicsLayoutWidget()
            self.glw.setMinimumHeight(330)
            labels = ["geometry: log area per section", "length (cm) / parameters", "model R1–R3 (Hz)",
                      "spectrogram of the last render", "waveforms: excitation (grey) / output (cyan)"]
            self.gplots = []
            for i, lab in enumerate(labels):
                p = self.glw.addPlot(row=i, col=0, title=lab)
                p.showGrid(x=True, alpha=0.15)
                if i:
                    p.setXLink(self.gplots[0])
                self.gplots.append(p)
            self.g_img = pg.ImageItem()
            self.g_img.setLookupTable(pg.colormap.get("viridis").getLookupTable(0, 1, 256))
            self.gplots[0].addItem(self.g_img)
            self.g_len = self.gplots[1].plot(pen=pg.mkPen(C["CYAN"], width=2))
            self.g_pars = [self.gplots[1].plot(pen=pg.mkPen(pg.intColor(k, 7), width=1)) for k in range(7)]
            self.g_r = [self.gplots[2].plot(pen=pg.mkPen(c, width=2)) for c in (C["RED"], C["GREEN"], C["ORANGE"])]
            self.g_sg = pg.ImageItem()
            self.g_sg.setLookupTable(pg.colormap.get("inferno").getLookupTable(0, 1, 256))
            self.gplots[3].addItem(self.g_sg)
            self.g_wx = self.gplots[4].plot(pen=pg.mkPen(C["GREY"], width=1))
            self.g_wy = self.gplots[4].plot(pen=pg.mkPen(C["CYAN"], width=1))
            self.heads = []
            for p in self.gplots:
                ln = pg.InfiniteLine(0, pen=pg.mkPen(C["YELLOW"], width=1.5), movable=False)
                p.addItem(ln)
                self.heads.append(ln)
            self.sel = pg.LinearRegionItem([0, 0.5], brush=pg.mkBrush(244, 216, 79, 30))
            self.gplots[0].addItem(self.sel)
            self.scrub = pg.InfiniteLine(0, pen=pg.mkPen(C["TEXT"], width=1, style=QtCore.Qt.DashLine), movable=True)
            self.scrub.sigDragged.connect(self._scrub)
            self.scrub.sigPositionChangeFinished.connect(self._scrub_end)
            self.gplots[1].addItem(self.scrub)
            v.addWidget(self.glw, 1)
            v.addWidget(self._build_transform())
            return w

        def _build_transform(self):
            box = QtWidgets.QGroupBox("Trajectory transformations (act on geometry, not on audio)")
            box.setCheckable(True)
            box.setChecked(False)
            g = QtWidgets.QGridLayout(box)
            self.tw = {}
            spec = [("speed", "Gesture speed", 0.1, 8, 1, False), ("warp", "Temporal warp (u^w)", 0.25, 4, 1, False),
                    ("repeat", "Repetitions", 1, 8, 1, False), ("depth", "Gesture depth", 0, 3, 1, False),
                    ("strength", "Constriction strength", -1, 2, 0, False), ("expand", "Expand/contract (log)", -1.5, 1.5, 0, False),
                    ("shift", "Shift constrictions (tract)", -0.4, 0.4, 0, False), ("length_scale", "Length scale", 0.5, 2, 1, False),
                    ("region_gain", "Regional emphasis", 0, 3, 1, False), ("morph", "Morph to target", 0, 1, 0, False)]
            for i, (key, lab, lo, hi, val, _) in enumerate(spec):
                s = slider(lab, lo, hi, val, "%.2f")
                s.slider.valueChanged.connect(lambda _, key=key, s=s: self._set_tr(key, s.value()))
                g.addWidget(s, i // 2, i % 2)
                self.tw[key] = s
            self.cb_rev = QtWidgets.QCheckBox("Reverse")
            self.cb_rev.toggled.connect(lambda on: setattr(self.transform, "reverse", on))
            g.addWidget(self.cb_rev, 5, 0)
            self.reg_s = slider("Region (start of tract)", 0, 1, 0.0, "%.2f")
            self.reg_e = slider("Region (end of tract)", 0, 1, 1.0, "%.2f")
            self.reg_s.slider.valueChanged.connect(lambda _: setattr(self.transform, "region", (self.reg_s.value(), self.reg_e.value())))
            self.reg_e.slider.valueChanged.connect(lambda _: setattr(self.transform, "region", (self.reg_s.value(), self.reg_e.value())))
            g.addWidget(self.reg_s, 6, 0)
            g.addWidget(self.reg_e, 6, 1)
            b = QtWidgets.QPushButton("Reset transformations")
            b.clicked.connect(self._reset_tr)
            g.addWidget(b, 5, 1)
            box.toggled.connect(lambda on: [c.setVisible(on) for c in box.findChildren(QtWidgets.QWidget)])
            for c in box.findChildren(QtWidgets.QWidget):
                c.setVisible(False)
            return box

        def _set_tr(self, key, v):
            if key == "repeat":
                v = int(round(v))
            setattr(self.transform, key, v)
            if key in ("depth", "strength", "expand", "shift", "length_scale", "region_gain", "morph"):
                self.refresh_studio(tracks=True)

        def _reset_tr(self):
            mt = self.transform.morph_target
            self.transform = GestureTransform()
            self.transform.morph_target = mt
            self._sync_transform_widgets()
            self.refresh_studio(tracks=True)

        def _sync_transform_widgets(self):
            for k, s in self.tw.items():
                s.set_value(getattr(self.transform, k))
            self.cb_rev.setChecked(self.transform.reverse)
            self.mode_cb.setCurrentText(self.transform.mode)

        def push_gesture_undo(self):
            self.gesture_undo.append(self.gesture.copy())
            self.gesture_undo = self.gesture_undo[-30:]

        def gesture_undo_fn(self):
            if self.gesture_undo:
                self.gesture = self.gesture_undo.pop()
                self.refresh_studio()

        def toggle_record(self):
            if not self.recording:
                if not self.engine.running:
                    self.bus.message.emit("Recording needs the audio engine (the gesture clock is the audio clock).")
                    self.b_rec.setChecked(False)
                    return
                self.stop_gesture()
                self.push_geometry()
                self.rec_clock0 = self.engine.clock
                self.engine.rec_start()
                self.recording = True
                self.b_rec.setChecked(True)
                self.bus.message.emit("Recording the articulatory gesture... (press Record again to stop)")
                return
            self.recording = False
            self.b_rec.setChecked(False)
            d, perf = self.engine.rec_stop()
            if perf is not None:
                self.performance = perf
            if not d or len(d["t"]) < 2:
                self.bus.message.emit("Nothing recorded.")
                return
            new = Gesture.from_lists(d["t"], d["area"], d["L"], d["par"], d["src"])
            self.push_gesture_undo()
            if self.cb_overdub.isChecked() and len(self.gesture):
                t1 = max(0.0, self.sel.getRegion()[0])
                self.gesture = self.gesture.replace_segment(new, t1)
            else:
                new.name = "recorded gesture"
                self.gesture = new
            self.refresh_studio()
            self.bus.message.emit("Gesture recorded: %.2f s, %d control samples." % (new.duration, len(new)))

        def play_gesture(self):
            if len(self.gesture) < 2:
                self.bus.message.emit("No gesture: record one or choose a gesture preset.")
                return
            self.scrubbing = False
            self.transform.morph_target = self.morph_target
            self.engine.gesture_play(self.gesture, self.transform, self.morph_target, self.cb_srcev.isChecked())

        def stop_gesture(self):
            self.scrubbing = False
            self.engine.gesture_stop()
            self.state.override = None
            self.gesture_pos = None
            self.tract.badge = ""
            self.geometry_changed()

        def _scrub(self):
            if len(self.gesture) < 2:
                return
            t = float(np.clip(self.scrub.value(), 0, self.gesture.duration))
            mean_la = np.log(self.gesture.area).mean(axis=0)
            tr2 = GestureTransform()
            tr2.__dict__.update(self.transform.__dict__)
            tr2.speed, tr2.mode, tr2.reverse, tr2.warp, tr2.repeat = 1.0, "once", False, 1.0, 1
            A, L, _ = tr2.apply(self.gesture, t, self.state.lim, mean_la)
            self.scrubbing = True
            self.state.override = (A, L)
            self.engine.gesture_scrub(A, L, t)
            self.tract.badge = "SCRUB %.2f s" % t
            self.worker.poke()
            self.tract.update()

        def _scrub_end(self):
            self.bus.message.emit("Scrub: the tract holds this gesture position (Play, Stop or Reset to release).")

        def trim_gesture(self):
            if len(self.gesture) < 2:
                return
            a, b = self.sel.getRegion()
            self.push_gesture_undo()
            self.gesture = self.gesture.trim(max(0, a), b)
            self.refresh_studio()

        def clear_gesture(self):
            self.push_gesture_undo()
            self.gesture = Gesture()
            self.stop_gesture()
            self.refresh_studio()

        def save_gesture(self):
            if len(self.gesture) < 2:
                return
            p, _ = QtWidgets.QFileDialog.getSaveFileName(self, "Save gesture", "gesture.ivtlgesture.json", "IVTL gesture (*.json)")
            if p:
                with open(p, "w", encoding="utf-8") as f:
                    json.dump(self.gesture.to_json(), f)

        def _read_gesture(self, title):
            p, _ = QtWidgets.QFileDialog.getOpenFileName(self, title, "", "IVTL gesture (*.json)")
            if not p:
                return None
            try:
                return Gesture.from_json(json.loads(read_text_any(p)))
            except Exception as e:
                QtWidgets.QMessageBox.warning(self, APP_NAME, "Not a valid gesture file:\n%s" % e)
                return None

        def load_gesture(self):
            g = self._read_gesture("Load gesture")
            if g is not None:
                self.push_gesture_undo()
                self.gesture = g
                self.refresh_studio()

        def load_morph(self):
            g = self._read_gesture("Morph target gesture")
            if g is not None:
                self.morph_target = g
                self.transform.morph_target = g
                self.bus.message.emit("Morph target loaded: %s (%.2f s). Use 'Morph to target'." % (g.name, g.duration))

        def refresh_studio(self, tracks=True):
            g = self.gesture
            for c in [self.g_len] + self.g_pars + self.g_r:
                c.setData([], [])
            if len(g) < 2:
                self.g_img.clear()
                return
            la = np.log(g.area)
            self.g_img.setImage(la, levels=(math.log(0.05), math.log(20)))
            self.g_img.setRect(QtCore.QRectF(0, 0, g.duration, N_SEC))
            self.g_len.setData(g.t - g.t[0], g.L)
            for k in range(7):
                self.g_pars[k].setData(g.t - g.t[0], 10 + 3 * g.par[:, k])
            self.gplots[0].setXRange(0, g.duration)
            self.sel.setRegion([0, g.duration])
            if tracks:
                def work(g=g, tr=self.transform, lim=self.state.lim):
                    n = min(240, len(g))
                    ts = np.linspace(0, g.duration, n)
                    mean_la = np.log(g.area).mean(axis=0)
                    R = np.full((n, 3), np.nan)
                    tr2 = GestureTransform()
                    tr2.__dict__.update(tr.__dict__)
                    tr2.speed, tr2.mode, tr2.reverse, tr2.warp, tr2.repeat = 1.0, "once", False, 1.0, 1
                    for i, t in enumerate(ts):
                        A, L, _ = tr2.apply(g, t, lim, mean_la)
                        f, _ = peaks_from_db(tf_db(transfer(A, L, 2049, 5000)), 5000 / 2048)
                        R[i, :min(3, len(f))] = f[:3]
                    self.bus.tracks_done.emit((ts, R))
                if not getattr(self, "_tracks_connected", False):
                    self.bus.tracks_done.connect(self._tracks)
                    self._tracks_connected = True
                threading.Thread(target=work, daemon=True).start()

        def _tracks(self, data):
            ts, R = data
            for k in range(3):
                self.g_r[k].setData(ts, R[:, k], connect="finite")

        def render_gesture(self):
            if self.render_thread is not None and self.render_thread.is_alive():
                self.render_cancel.set()
                return
            g = self.gesture if len(self.gesture) >= 2 else None
            x = self.render_source(g)
            self.render_cancel.clear()
            self.progress.show()
            self.progress.setValue(0)
            self.b_render.setText("Cancel render")
            tr = self.transform
            tr.morph_target = self.morph_target
            lim, fs, hop = self.state.lim, self.fs, self.full_hop
            A0, L0 = self.state.geometry()
            tail = 0.35 if self.cb_tail.isChecked() else 0.0

            def work():
                try:
                    if g is None:
                        y = filter_static(x, fs, A0, L0, tail_s=tail)
                        label = "static"
                    else:
                        y = render_gesture_full(x, fs, g, tr, lim, hop_s=hop, tail_s=tail,
                                                progress=lambda p: self.bus.render_progress.emit(p),
                                                cancel=self.render_cancel)
                        label = "gesture"
                    self.bus.render_done.emit((x, y, label))
                except Exception:
                    self.bus.render_done.emit(("error", traceback.format_exc(), ""))
            self.render_thread = threading.Thread(target=work, daemon=True)
            self.render_thread.start()

        def render_source(self, g):
            """Excitation for a Full Quality render: the whole external Sound
            (its own duration), or the internal source for the gesture's
            transport length (Duration = gesture duration / speed)."""
            s = self.engine.source
            if s.kind == 8 and self.ext is not None:
                return self.ext.copy()
            dur = 3.0
            if g is not None:
                dur = g.duration / max(self.transform.speed, 1e-3)
                if self.transform.mode != "once":
                    dur = max(dur, 6.0)
            return render_source_offline(self.fs, int(dur * self.fs),
                                         dict(kind=s.kind, f0=s.f0, level_db=s.level_db, tilt=s.tilt, pnr=s.pnr))

        def on_render_done(self, res):
            self.progress.hide()
            self.b_render.setText("Render Full Quality")
            x, y, label = res
            if isinstance(x, str):
                QtWidgets.QMessageBox.warning(self, APP_NAME, "Render failed:\n\n%s" % y)
                return
            if y is None:
                self.bus.message.emit("Render cancelled.")
                return
            if label == "gesture":
                self.gesture_render = (x, y)
            self.last_render = (x, y, label)
            self._show_render(x, y)
            pk = float(np.max(np.abs(y))) if len(y) else 0
            self.bus.message.emit("Full Quality render ready: %.2f s, peak %.3f%s (raw level; playback is protected)" %
                                  (len(y) / self.fs, pk, "  ⚠ above full scale" if pk > 1 else ""))

        def _show_render(self, x, y):
            t = np.arange(len(y)) / self.fs
            step = max(1, len(y) // 6000)
            self.g_wx.setData(t[:len(x):step], x[::step][:len(t[:len(x):step])])
            self.g_wy.setData(t[::step], y[::step])
            from scipy.signal import spectrogram
            f, tt, S = spectrogram(y, self.fs, nperseg=1024, noverlap=768)
            m = f <= 5000
            img = 10 * np.log10(S[m].T + 1e-12)
            self.g_sg.setImage(img, levels=(img.max() - 80, img.max()))
            self.g_sg.setRect(QtCore.QRectF(0, 0, len(y) / self.fs, 5000))

        def play_render(self):
            if self.last_render is None:
                self.bus.message.emit("Nothing rendered yet.")
                return
            x, y, _ = self.last_render
            self.engine.play_buffer(y, x)

        # ---------------------------------------------------------- modes
        def set_mode(self, i):
            # only the visible page sets the minimum size (keeps the window laptop-sized)
            for k in range(self.stack.count()):
                pol = QtWidgets.QSizePolicy.Preferred if k == i else QtWidgets.QSizePolicy.Ignored
                self.stack.widget(k).setSizePolicy(pol, pol)
            self.stack.setCurrentIndex(i)
            self.stack.adjustSize()
            for k, b in enumerate(self.mode_btns):
                b.setChecked(k == i)

        def toggle_classroom(self):
            on = self.b_class.isChecked()
            if on and self.b_perf.isChecked():
                self.b_perf.setChecked(False)
                self.toggle_performance()
            self.class_bar.setVisible(on)
            self.preset_dock.setVisible(not on)
            self.mode_btns[2].setVisible(not on)
            self.sg_plot.setVisible(not on)
            if on:
                self.set_mode(0)
                self.split.setSizes([900, 700])

        def toggle_performance(self):
            on = self.b_perf.isChecked()
            if on and self.b_class.isChecked():
                self.b_class.setChecked(False)
                self.toggle_classroom()
            self.preset_dock.setVisible(not on)
            self.src_dock.setVisible(not on)
            for wdg in (self.spec_plot, self.vow.parent(), self.sg_plot):
                wdg.setVisible(not on)
            self.analysis.enabled = not on
            self.worker.display_every = 0.1 if on else 0.03
            if on:
                self.set_mode(0)
                self.split.setSizes([1200, 300])

        def toggle_fullscreen(self):
            self.showNormal() if self.isFullScreen() else self.showFullScreen()

        # ----------------------------------------------------- geometry flow
        def push_geometry(self):
            with self.state.lock:
                A, L = articulate(self.state.base, self.state.L0, self.state.par, self.state.lim)
                par = self.state.par.copy()
            self.engine.set_geometry(A, L, par)

        def geometry_changed(self, from_slider=False):
            self.push_geometry()
            self.worker.poke()
            if not from_slider:
                for i, s in enumerate(self.par_sliders):
                    s.set_value(self.state.par[i])
                self.len_slider.set_value(self.state.L0)
            self.tract.update()
            self.editor.update()

        def on_tf(self, A, L, H, db, f, b):
            self.tf_H, self.tf_db, self.res = H, db, (f, b)
            self.tract.res = f
            self.tract.update()
            self.editor.update()
            self.redraw_tf()
            if len(f) >= 2:
                self.trail.append((f[1], f[0]))
                self.trail = self.trail[-200:]
                tr = np.array(self.trail) if self.cb_trail.isChecked() else np.zeros((0, 2))
                self.trail_curve.setData(tr[:, 0] if len(tr) else [], tr[:, 1] if len(tr) else [])
                self.cur_pt.setData([f[1]], [f[0]])
            for k in range(5):
                rv = "%.0f" % f[k] if k < len(f) else "--"
                bv = "%.0f" % b[k] if k < len(b) and not math.isnan(b[k]) else "--"
                for c, txt in ((0, rv), (1, bv)):
                    it = QtWidgets.QTableWidgetItem(txt)
                    it.setTextAlignment(QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter)
                    self.table.setItem(k, c, it)
            self.analysis.formant_ceiling = max(1500, min(0.45 * self.fs, ceiling_for(L)))

        def redraw_tf(self):
            if self.tf_db is None:
                return
            fmax = [3000, 5000, 8000][self.range_cb.currentIndex()]
            n = len(self.tf_db)
            f = np.arange(n) * 8000 / (n - 1)
            m = f <= fmax
            self.tf_curve.setData(f[m], self.tf_db[m])
            top = float(np.max(self.tf_db[m])) + 6
            self.tf_plot.setXRange(0, fmax, padding=0)
            self.tf_plot.setYRange(top - 60, top, padding=0)
            if self.cb_phase.isChecked():
                ph = np.unwrap(np.angle(self.tf_H[m]))
                ph = (ph - ph.min()) / max(1e-9, np.ptp(ph)) * 50 + top - 58
                self.ph_curve.setData(f[m], ph)
            else:
                self.ph_curve.setData([], [])
            if not self.res_items:
                for k in range(5):
                    ln = pg.InfiniteLine(0, angle=90, pen=pg.mkPen(C["RED"], width=1, style=QtCore.Qt.DotLine))
                    t = pg.TextItem("", color=C["RED"], anchor=(0.5, 1.2))
                    bar = pg.PlotCurveItem([0, 0], [0, 0], pen=pg.mkPen(C["RED"], width=3))
                    for it in (ln, t, bar):
                        self.tf_plot.addItem(it)
                    self.res_items.append((ln, t, bar))
            fr, bw = self.res
            for k, (ln, t, bar) in enumerate(self.res_items):
                vis = bool(k < len(fr) and fr[k] <= fmax)
                for it in (ln, t, bar):
                    it.setVisible(vis)
                if not vis:
                    continue
                i = int(round(fr[k] / (8000 / (n - 1))))
                pk = self.tf_db[min(i, n - 1)]
                ln.setValue(fr[k])
                t.setText("R%d %.0f" % (k + 1, fr[k]))
                t.setPos(fr[k], pk)
                if k < len(bw) and not math.isnan(bw[k]):
                    bar.setData([fr[k] - bw[k] / 2, fr[k] + bw[k] / 2], [pk - 3, pk - 3])
                else:
                    bar.setVisible(False)
            self.spec_plot.setXRange(0, fmax, padding=0)

        def on_spectra(self, sx, sy):
            n = len(sx)
            f = np.arange(n) * self.fs / (2 * (n - 1))
            fmax = [3000, 5000, 8000][self.range_cb.currentIndex()]
            m = f <= fmax
            self.sp_src.setData(f[m], sx[m])
            self.sp_out.setData(f[m], sy[m])
            if self.tf_H is not None and self.engine.playback is None:
                nt = len(self.tf_db)
                ft = np.arange(nt) * 8000 / (nt - 1)
                pred = sx[m] + np.interp(f[m], ft, self.tf_db, right=np.nan)
                self.sp_pred.setData(f[m], pred, connect="finite")
            else:
                self.sp_pred.setData([], [])
            top = max(float(np.max(sx[m])), float(np.max(sy[m]))) + 5
            self.spec_plot.setYRange(top - 80, top, padding=0)

        def on_columns(self, cols):
            k = len(cols)
            fmax = [3000, 5000, 8000][self.range_cb.currentIndex()]
            nb = int(fmax / (self.fs / 1024)) + 1
            self.sg = np.roll(self.sg, -k, axis=0)
            self.sg[-k:] = cols[:, :self.sg_bins]
            self.r_hist = np.roll(self.r_hist, -k, axis=0)
            fr = self.res[0]
            for j in range(3):
                self.r_hist[-k:, j] = fr[j] if j < len(fr) else np.nan
            self.f_hist = np.roll(self.f_hist, -k, axis=0)
            self.f_hist[-k:] = np.nan
            if self._new_meas:
                self.f_hist[-1] = self.meas[:3]
                self._new_meas = False
            img = self.sg[:, :nb]
            top = float(np.max(img))
            self.sg_img.setImage(img, levels=(top - 70, top))
            self.sg_img.setRect(QtCore.QRectF(0, 0, self.sg_cols, fmax))
            x = np.arange(self.sg_cols)
            for j in range(3):
                self.r_curves[j].setData(x, np.where(self.r_hist[:, j] <= fmax, self.r_hist[:, j], np.nan), connect="finite")
            ii, jj = np.nonzero(np.isfinite(self.f_hist) & (self.f_hist <= fmax))
            self.f_scatter.setData(ii.astype(float), self.f_hist[ii, jj])
            self.sg_plot.setXRange(0, self.sg_cols, padding=0)
            self.sg_plot.setYRange(0, fmax, padding=0)

        _new_meas = False
        tf_H = None

        def on_formants(self, f):
            self.meas = list(f)
            self._new_meas = True
            for k in range(5):
                v = f[k] if k < len(f) else float("nan")
                it = QtWidgets.QTableWidgetItem("--" if math.isnan(v) else "%.0f" % v)
                it.setTextAlignment(QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter)
                self.table.setItem(k, 2, it)
            if not math.isnan(f[0]) and not math.isnan(f[1]):
                self.meas_pt.setData([f[1]], [f[0]])
            else:
                self.meas_pt.setData([], [])
            s = self.engine.source
            note = "R: peaks of H(f) from the geometry.  F: Burg LPC of the output (last 0.3 s)."
            if s.kind == 8:
                note += "  External source: F estimates reflect the source's own spectrum as well - not reliable formants."
            elif s.kind in (0, 1, 2, 6) and s.f0 > 350:
                note += "  High F0: harmonics sample H(f) sparsely - F unreliable."
            elif s.kind == 7:
                note += "  Impulse: F only meaningful just after an impulse."
            self.meas_note.setText(note)

        # ----------------------------------------------------- transport
        def start_audio(self):
            self.engine.start()

        def toggle_audio(self):
            if self.engine.running:
                self.engine.stop()
                self.b_audio.setChecked(False)
            else:
                self.start_audio()

        def toggle_audio_key(self):
            self.b_audio.setChecked(not self.b_audio.isChecked())
            self.toggle_audio()

        def toggle_monitor(self):
            self.engine.monitor_filtered = not self.engine.monitor_filtered
            self.b_mon.setText("Hear: Filtered" if self.engine.monitor_filtered else "Hear: Original")
            self.b_mon.setChecked(not self.engine.monitor_filtered)

        def toggle_match(self):
            self.engine.level_match = self.b_match.isChecked()

        def toggle_freeze(self):
            self.state.frozen = self.b_freeze.isChecked()

        def toggle_srclock(self):
            for w in self.src_widgets:
                w.setEnabled(not self.b_srclock.isChecked())

        def undo(self):
            if not self.state.frozen and self.state.undo():
                self.geometry_changed()

        def redo(self):
            if not self.state.frozen and self.state.redo():
                self.geometry_changed()

        def reset(self):
            if self.state.frozen:
                return
            self.state.push_undo()
            name = self.state.preset_name
            k = GEO_NAMES.index(name) + 1 if name in GEO_NAMES else 1
            self.state.set_preset(k)
            self.stop_gesture()
            self.geometry_changed()

        def tick(self):
            for msg in self.engine.poll_messages() + self.engine.inbox:
                if msg[0] == "audio_error":
                    self.audio_error = msg[1]
                    self.b_audio.setChecked(False)
                    self.bus.message.emit("No audio output (%s). Editing, analysis and Full Quality rendering "
                                          "still work." % msg[1])
                elif msg[0] == "audio_ok":
                    self.audio_error = ""
                    self.b_audio.setChecked(True)
                elif msg[0] == "fatal":
                    self.audio_error = "audio process stopped"
                    self.bus.message.emit("The audio process stopped:\n" + msg[1][-300:])
            self.engine.inbox = []
            ap = self.engine.applied_geometry()
            if ap is not None:
                A, L, gpos, kind = ap
                self.state.override = (A, L)
                self.gesture_pos = gpos if kind == 1 else None
                self.worker.poke()
            elif not self.scrubbing and self.state.override is not None:
                self.state.override = None
                self.gesture_pos = None
                self.worker.poke()
            # newest results only - never a queue of outdated states
            r = self.worker.display.take()
            if r is not None:
                self.on_tf(*r)
            if self.analysis_w.isVisible():
                self._frame = getattr(self, "_frame", 0) + 1
                sp = self.analysis.latest_spectra.take()
                if sp is not None and self.spec_plot.isVisible():
                    self.on_spectra(*sp)
                fm = self.analysis.latest_formants.take()
                if fm is not None:
                    self.on_formants(fm)
                if self._frame % 2 == 0:
                    cols = self.analysis.take_columns()
                    if cols is not None and self.sg_plot.isVisible():
                        self.on_columns(cols)
            e = self.engine
            s = e.stats()
            if e.running:
                self.st_audio.setText("Audio: block %d (%.1f ms) · load %.0f %% · underruns %d" %
                                      (e.block, s["block_ms"], 100 * s["load"], s["underruns"]))
            else:
                self.st_audio.setText("Audio: off" + (" (%s)" % self.audio_error if self.audio_error else ""))
            wk = s.get("resp_ms", -1)
            wk = wk if wk and wk > 0 else float("nan")
            dev = s["device_latency"]
            est = wk + 1.5 * s["block_ms"] + 1000 * e.pre / e.fs + (1000 * dev if dev else 0)
            self.st_lat.setText("geometry→audio ≈ %.0f ms (response %.1f ms + block wait/frame %.1f ms + device %s)" %
                                (est, wk, 1.5 * s["block_ms"] + 1000 * e.pre / e.fs,
                                 "%.1f ms" % (1000 * dev) if dev else "n/a"))
            self.st_prot.setText("⚠ playback protection %.1f dB" % (20 * math.log10(max(e.prot_gain, 1e-6)))
                                 if s["prot"] else "")
            self.st_prot.setStyleSheet("color:%s" % C["YELLOW"])
            if self.ext is not None:
                self.ext_head.blockSignals(True)
                self.ext_head.setValue(e.source.ext_pos / self.fs)
                self.ext_head.blockSignals(False)
                self.b_srcplay.setText("Pause source" if e.source.ext_playing else "Play source")
            if self.gesture_pos is not None:
                if self.stack.currentIndex() == 2:
                    for h in self.heads:
                        h.setValue(self.gesture_pos)
                self.tract.badge = "▶ GESTURE %.2f s" % self.gesture_pos
                self.tract.update()
                self.editor.update()
            elif self.tract.badge.startswith("▶"):
                self.tract.badge = ""
                self.tract.update()
            if self.recording:
                self.tract.badge = "● REC %.1f s" % ((e.clock - self.rec_clock0) / e.fs)
                self.tract.update()

        # ---------------------------------------------------- experiments
        def experiments_menu(self):
            m = QtWidgets.QMenu(self)
            names = {"A": "Same pitch, different vowels", "B": "Same vowel, different pitches",
                     "C": "Voiced vs unvoiced excitation", "D": "Vocal tract length",
                     "E": "Quarter-wave resonator", "F": "Instrumental vowels", "G": "Constriction and resonance"}
            for k, nm in names.items():
                m.addAction("%s  %s" % (k, nm), lambda k=k: self.run_experiment(k))
            m.exec(QtGui.QCursor.pos())

        def run_experiment(self, e):
            s = self.engine.source
            self.bus.message.emit("Running experiment %s (Full Quality engine)..." % e)
            QtWidgets.QApplication.processEvents()
            title, lines, X, Y = run_experiment(e, self.state, self.fs, f0=s.f0 if s.kind != 8 else 120.0,
                                                level=s.level_db, ext=self.ext)
            self.last_render = (X, Y, "experiment " + e)
            self._show_render(X, Y)
            self.engine.play_buffer(Y, X)
            d = QtWidgets.QDialog(self)
            d.setWindowTitle("Experiment " + e)
            v = QtWidgets.QVBoxLayout(d)
            t = QtWidgets.QTextBrowser()
            t.setPlainText(title + "\n\n" + "\n".join(lines))
            t.setStyleSheet("font-family: monospace; font-size: 11pt")
            v.addWidget(t)
            b = QtWidgets.QPushButton("Play again")
            b.clicked.connect(lambda: self.engine.play_buffer(Y, X))
            v.addWidget(b)
            d.resize(640, 420)
            d.show()
            self._exp_dialog = d

        # -------------------------------------------------------- settings
        def settings_dialog(self):
            d = QtWidgets.QDialog(self)
            d.setWindowTitle("Settings")
            f = QtWidgets.QFormLayout(d)
            dev = QtWidgets.QComboBox()
            dev.addItem("default output", None)
            try:
                import sounddevice as sd
                for i, dv in enumerate(sd.query_devices()):
                    if dv["max_output_channels"] > 0:
                        dev.addItem("%d: %s" % (i, dv["name"]), i)
            except Exception:
                pass
            blk = QtWidgets.QComboBox()
            blk.addItems(["128", "256", "512", "1024"])
            blk.setCurrentText(str(self.engine.block))
            irl = QtWidgets.QComboBox()
            irl.addItems(["4096", "8192", "16384"])
            irl.setCurrentText(str(self.engine.ir_len))
            pre = QtWidgets.QComboBox()
            pre.addItems(["0", "64", "128", "256"])
            pre.setCurrentText(str(self.engine.pre))
            hop = QtWidgets.QComboBox()
            hop.addItems(["10 ms (v1.0 identical)", "5 ms", "2.5 ms"])
            self.cb_tail_d = QtWidgets.QCheckBox("Let the acoustic decay continue after the source (+0.35 s)")
            self.cb_tail_d.setChecked(self.cb_tail.isChecked())
            f.addRow("Audio device", dev)
            f.addRow("Block size (samples)", blk)
            f.addRow("Live impulse-response length", irl)
            f.addRow("Live precursor (samples)", pre)
            f.addRow("Full Quality hop", hop)
            f.addRow(self.cb_tail_d)
            f.addRow(QtWidgets.QLabel("Changing block, response length or device restarts the audio engine."))
            bb = QtWidgets.QDialogButtonBox(QtWidgets.QDialogButtonBox.Ok | QtWidgets.QDialogButtonBox.Cancel)
            f.addRow(bb)
            bb.accepted.connect(d.accept)
            bb.rejected.connect(d.reject)
            if d.exec() != QtWidgets.QDialog.Accepted:
                return
            self.full_hop = [0.010, 0.005, 0.0025][hop.currentIndex()]
            self.cb_tail.setChecked(self.cb_tail_d.isChecked())
            nb, ni, npre = int(blk.currentText()), int(irl.currentText()), int(pre.currentText())
            if (nb, ni, npre) != (self.engine.block, self.engine.ir_len, self.engine.pre) or dev.currentData() is not None:
                self.restart_engine(nb, ni, npre, dev.currentData())

        def restart_engine(self, block, ir_len, pre, device=None):
            old = self.engine
            src = dict(old.source._v)
            ext = src.pop("ext")
            mon, match = old.monitor_filtered, old.level_match
            old.close()
            self.engine = EngineProxy(self.fs, block, ir_len, pre, self.state.lim.creative,
                                      device="default" if device is None else device)
            self.analysis.eng = self.engine
            if ext is not None:
                self.engine.source.set_external(ext)
            self.engine.source.set_params(**{k: v for k, v in src.items()
                                             if k in ("kind", "f0", "level_db", "tilt", "pnr", "loop_on", "loop_a", "loop_b")})
            self.engine.monitor_filtered, self.engine.level_match = mon, match
            self.push_geometry()

        # ---------------------------------------------------- files / help
        def save_geometry(self):
            p, _ = QtWidgets.QFileDialog.getSaveFileName(self, "Save geometry", "geometry.ivtlgeo.json", "IVTL geometry (*.json)")
            if p:
                A, L = self.state.geometry()
                with open(p, "w", encoding="utf-8") as f:
                    json.dump(geometry_to_json(A, L, self.state.preset_name, self.state.lim, self.state.par), f, indent=1)

        def load_geometry(self):
            p, _ = QtWidgets.QFileDialog.getOpenFileName(self, "Load geometry", "", "Geometry (*.json *.txt)")
            if not p:
                return
            try:
                A, L, name = load_geometry_file(p)
            except Exception as e:
                QtWidgets.QMessageBox.warning(self, APP_NAME, "Not a valid geometry:\n%s" % e)
                return
            lim = self.state.lim
            clamped = np.sum((A < lim.a_min) | (A > lim.a_max)) + int(L < lim.l_min or L > lim.l_max)
            if clamped:
                r = QtWidgets.QMessageBox.question(
                    self, APP_NAME, "%d value(s) of this geometry lie outside the current limits "
                    "(areas %.2f-%.0f cm², length %.0f-%.0f cm).\n\nLoad with those values clamped?"
                    % (clamped, lim.a_min, lim.a_max, lim.l_min, lim.l_max))
                if r != QtWidgets.QMessageBox.Yes:
                    return
            self.state.push_undo()
            self.state.set_geometry(A, L, name)
            self.geometry_changed()

        def show_help(self):
            d = QtWidgets.QDialog(self)
            d.setWindowTitle("%s %s - manual" % (APP_NAME, APP_VERSION))
            v = QtWidgets.QVBoxLayout(d)
            t = QtWidgets.QTextBrowser()
            t.setMarkdown(MANUAL)
            v.addWidget(t)
            d.resize(860, 760)
            d.show()
            self._help = d

        # ------------------------------------------------- return to Praat
        def return_to_praat(self):
            d = QtWidgets.QDialog(self)
            d.setWindowTitle("Return to Praat" if self.manifest else "Export")
            v = QtWidgets.QVBoxLayout(d)
            v.addWidget(QtWidgets.QLabel("Choose what to keep. Nothing is saved permanently unless you choose it."))
            have_g = len(self.gesture) >= 2
            items = [("filtered", "Filtered Sound (Full Quality, current geometry, whole source)", True, True),
                     ("excitation", "Original excitation", False, True),
                     ("performance", "Recorded live performance", False, self.performance is not None),
                     ("gesture_render", "Offline-rendered gesture (Full Quality)", have_g, have_g),
                     ("vocaltract", "VocalTract object (current geometry)", False, True),
                     ("tier", "VocalTractTier (gesture keyframes every 50 ms)", False, have_g),
                     ("spectrum", "Transfer-function Spectrum (built natively in Praat)", False, True),
                     ("formant", "Formant analysis of the filtered Sound", False, True),
                     ("geometry", "Geometry data (Table)", False, True),
                     ("gesture", "Gesture trajectory (Table)", False, have_g)]
            boxes = {}
            for key, text, on, ok in items:
                c = QtWidgets.QCheckBox(text)
                c.setChecked(on and ok)
                c.setEnabled(ok)
                v.addWidget(c)
                boxes[key] = c
            tail = QtWidgets.QCheckBox("Let the acoustic decay continue beyond the end of the source (+0.35 s)")
            tail.setChecked(self.cb_tail.isChecked())
            v.addWidget(tail)
            bb = QtWidgets.QDialogButtonBox(QtWidgets.QDialogButtonBox.Ok | QtWidgets.QDialogButtonBox.Cancel)
            v.addWidget(bb)
            bb.accepted.connect(d.accept)
            bb.rejected.connect(d.reject)
            if d.exec() != QtWidgets.QDialog.Accepted:
                return
            sel = {k: c.isChecked() and c.isEnabled() for k, c in boxes.items()}
            self.deliver(sel, tail.isChecked())

        def deliver(self, sel, tail):
            QtWidgets.QApplication.setOverrideCursor(QtCore.Qt.WaitCursor)
            try:
                fs = self.fs
                x = self.ext if (self.engine.source.kind == 8 and self.ext is not None) else None
                if x is not None and self.manifest and getattr(self, "ext_native", None) is not None:
                    x, fs = self.ext_native         # original sample rate and duration
                if x is None:
                    x = self.render_source(self.gesture if len(self.gesture) >= 2 else None)
                A, L = self.state.geometry()
                ctx = dict(fs=fs, src_name=self.ext_name or SOURCE_NAMES[self.engine.source.kind], state=self.state,
                           source=x, render=None, gesture=self.gesture if len(self.gesture) >= 2 else None,
                           performance=self.performance)
                ts = 0.35 if tail else 0.0
                if sel.get("filtered") or sel.get("formant"):
                    ctx["render"] = filter_static(x, fs, A, L, tail_s=ts)
                if sel.get("gesture_render") and ctx["gesture"] is not None:
                    tr = self.transform
                    tr.morph_target = self.morph_target
                    ctx["gesture_render"] = render_gesture_full(x, fs, ctx["gesture"], tr, self.state.lim,
                                                                hop_s=self.full_hop, tail_s=ts)
                if self.manifest:
                    write_outputs(self.manifest, build_outputs(sel, ctx), {"geometry": self.state.preset_name})
                    self.returned = True
                    self.close()
                else:
                    dd = QtWidgets.QFileDialog.getExistingDirectory(self, "Export to folder")
                    if dd:
                        fake = dict(session_dir=dd, done_file=os.path.join(dd, "ivtl_export.tsv"))
                        write_outputs(fake, build_outputs(sel, ctx), {"geometry": self.state.preset_name})
                        self.bus.message.emit("Exported to %s" % dd)
            except Exception as e:
                QtWidgets.QMessageBox.critical(self, APP_NAME, "Could not write the results:\n%s" % e)
            finally:
                QtWidgets.QApplication.restoreOverrideCursor()

        def closeEvent(self, ev):
            if self.manifest and not self.returned and not getattr(self, "force_close", False):
                r = QtWidgets.QMessageBox.question(
                    self, APP_NAME, "Close without returning a result to Praat?\n\n"
                    "Yes = close, nothing is imported.   No = keep working.",
                    QtWidgets.QMessageBox.Yes | QtWidgets.QMessageBox.No, QtWidgets.QMessageBox.No)
                if r != QtWidgets.QMessageBox.Yes:
                    ev.ignore()
                    return
            self.render_cancel.set()
            self.worker.stop_flag = True
            self.analysis.stop_flag = True
            self.engine.close()
            ev.accept()

    win = MainWindow()
    win.show()
    if scenario:
        QtCore.QTimer.singleShot(300, lambda: scenario(win, app))
    if os.environ.get("IVTL_GUI_SCRIPT"):          # test hook: run a script inside the event loop
        import runpy
        QtCore.QTimer.singleShot(300, lambda: runpy.run_path(os.environ["IVTL_GUI_SCRIPT"],
                                                             init_globals={"win": win, "app": app}))
    return app.exec()


# ======================================================================
# entry point helpers
# ======================================================================

def remove_stale_sessions(manifest):
    """Remove EMPTY IVTL_session_* folders left by earlier runs. Only empty
    folders are touched (os.rmdir), never the current session."""
    if manifest is None:
        return
    own = os.path.normcase(os.path.abspath(manifest["session_dir"]))
    dirs = [os.path.dirname(own)] + [d for d in manifest.get("cleanup_dirs", []) if isinstance(d, str)]
    for d in dict.fromkeys(os.path.normcase(os.path.abspath(x)) for x in dirs):
        try:
            names = os.listdir(d)
        except OSError:
            continue
        for nm in names:
            p = os.path.join(d, nm)
            if (nm.startswith("IVTL_session_") and nm[13:].isdigit()
                    and os.path.normcase(os.path.abspath(p)) != own and os.path.isdir(p)):
                try:
                    os.rmdir(p)
                except OSError:
                    pass


def mark_alive(manifest, state):
    """'running' while the application works, 'closed' after a normal exit;
    'running' after the process ended = crashed without a traceback."""
    if manifest is None:
        return
    try:
        p = os.path.join(manifest["session_dir"], "alive.txt")
        with open(p + ".tmp", "w", encoding="utf-8") as f:
            f.write(state)
        os.replace(p + ".tmp", p)
    except Exception:
        pass


def check_display():
    """Qt aborts the whole process when it cannot open a display; say so
    instead (the message reaches Praat through error.txt)."""
    if sys.platform.startswith("linux") and not os.environ.get("QT_QPA_PLATFORM"):
        if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
            raise RuntimeError("No graphical display is available (DISPLAY / WAYLAND_DISPLAY not set): "
                               "the lab window cannot open.")



# ============================================================================
# SELF-TEST  (python interactive_vocal_tract_lab.py --selftest [--praat EXE])
# ============================================================================
class _T:
    fails = []

    @staticmethod
    def check(name, cond, detail=""):
        print("  %s  %s%s" % ("ok  " if cond else "FAIL", name, ("  (" + detail + ")") if detail else ""), flush=True)
        if not cond:
            _T.fails.append(name)


def _db(a, ref):
    return 20 * math.log10(math.sqrt(np.mean((a - ref) ** 2)) / math.sqrt(np.mean(ref ** 2)) + 1e-300)


def selftest_core():
    print("core", flush=True)
    phones = load_phones()
    lim = Limits(False)
    fs = 48000
    try:
        from parselmouth.praat import call
        worst = 0.0
        for ph in "aeiou":
            vt = call("Create Vocal Tract from phone", ph)
            a = call(vt, "To Matrix").values[0] * 1e4
            L = call(vt, "Get length") * 100
            hp = call(call(vt, "To Spectrum", 4097, 5000, 0.1, "yes", "yes"), "To Matrix").values
            S = hp[0] + 1j * hp[1]
            worst = max(worst, float(np.max(np.abs(praat_vt_spectrum(a, L, 4097, 5000) - S) / np.abs(S))))
        _T.check("1 tube model = Praat VocalTract: To Spectrum (complex)", worst < 1e-10, "max rel %.1e" % worst)
    except ImportError:
        print("  skip 1 (praat-parselmouth not installed)")
    dev = 0.0
    for k, ph in enumerate("aeiou"):
        nat = phones[ph]
        H0 = tf_db(transfer(nat, len(nat) * 0.5, 6401, 8000))
        f0, _ = peaks_from_db(H0, 8000 / 6400)
        A, L = articulate(*preset_geometry(k + 1, lim, phones), np.zeros(7), lim)
        f1, _ = peaks_from_db(tf_db(transfer(A, L, 6401, 8000)), 8000 / 6400)
        dev = max(dev, float(np.max(np.abs(f1[:3] - f0[:3]) / f0[:3])))
    _T.check("2 area-preserving resampling keeps R1-R3 of the native phones", dev < 0.02, "max %.2f %%" % (100 * dev))
    A, L = articulate(*preset_geometry(1, lim, phones), np.zeros(7), lim)
    x = np.zeros(fs)
    x[1000] = 1
    y = filter_static(x, fs, A, L)
    Y = np.fft.rfft(y[1000:1000 + 32768], 65536)
    f = np.arange(len(Y)) * fs / 65536
    m = (f > 50) & (f < 7500)
    err = np.max(np.abs(20 * np.log10(np.abs(Y[m])) - tf_db(1 / tube_D(A, L, f[m]))))
    _T.check("3 impulse response spectrum = |H(f)| (static, Full Quality)", err < 0.2, "max %.3f dB" % err)
    pre = np.sqrt(np.mean(y[:990] ** 2)) / np.sqrt(np.mean(y[1000:2000] ** 2))
    _T.check("4 causal: energy before the impulse (band-limiting precursor only)", pre < 0.01, "%.0f dB" % (20 * math.log10(pre)))
    src = render_source_offline(fs, fs, dict(kind=0, f0=120.0, level_db=-26.0))
    ys = filter_static(src, fs, A, L)
    yd = filter_dynamic(src, fs, lambda t: (A, L))
    _T.check("5 constant dynamic geometry = static", _db(yd, ys) < -100, "%.0f dB" % _db(yd, ys))
    U, LU = articulate(*preset_geometry(7, lim, phones), np.zeros(7), lim)
    f, _ = peaks_from_db(tf_db(1 / tube_D(U, LU, praat_grid(6401, 8000), glottal_damping=0, radiation=False, losses=False)), 8000 / 6400)
    ideal = (2 * np.arange(1, 6) - 1) * C_SOUND / (4 * LU / 100)
    e = float(np.max(np.abs(f[:5] - ideal) / ideal))
    _T.check("6 lossless uniform tube = (2n-1)c/4L", e < 5e-4, "max %.3f %%" % (100 * e))
    r1 = []
    for Lk in (10, 15, 20, 25):
        f, _ = peaks_from_db(tf_db(transfer(neutral_base()[0], Lk, 6401, 8000)), 8000 / 6400)
        r1.append(f[0])
    _T.check("7 longer tract lowers the resonances", all(np.diff(r1) < 0), " > ".join("%.0f" % v for v in r1))
    ok = True
    for k in range(7):
        s = render_source_offline(fs, 2 * fs, dict(kind=k, f0=137.0, level_db=-20.0, pnr=10.0))
        ok &= abs(20 * math.log10(np.sqrt(np.mean(s[fs // 2:] ** 2))) + 20) < 0.2
    _T.check("8 source levels calibrated (7 internal sources, +-0.2 dB)", ok)
    so = Source(fs)
    so.set_params(kind=1, f0=100.0, level_db=-20.0)
    so.cur_f0, so.cur_gain = 100.0, 0.1
    out = []
    for i in range(300):
        so.set_params(f0=100.0 * 2 ** (3 * i / 300))
        out.append(so.render(256))
    out = np.concatenate(out)
    jump = np.max(np.abs(np.diff(out)))
    steady = 0.0
    for fk in 100.0 * 2 ** (3 * np.arange(25) / 24):
        ref = Source(fs)
        ref.set_params(kind=1, f0=float(fk), level_db=-20.0)
        ref.cur_f0, ref.cur_gain = float(fk), 0.1
        steady = max(steady, float(np.max(np.abs(np.diff(ref.render(fs // 4))))))
    _T.check("9 phase-continuous F0 sweep 100-800 Hz (no step larger than any steady saw in that range)",
             jump <= 1.02 * steady, "%.4f vs %.4f" % (jump, steady))
    # live engine == Full Quality
    keys, keyL, cyc, sm = trajectory_preset(1, lim, phones)
    g = gesture_from_keyframes(keys, keyL, 1.0, False, True, lim, duration=1.4)
    x = render_source_offline(fs, int(1.4 * fs), dict(kind=0, f0=120.0, level_db=-26.0))
    B = 480
    ff = FrameFilter(B, 8192, 128)
    lr = LiveResponse(fs, ff.nf, 8192, 128)
    outl, last = [], None
    for i in range(0, len(x) - B + 1, B):
        Ag, Lg = g.sample(i / fs)
        kk = (Ag.tobytes(), Lg)
        outl.append(ff.process(x[i:i + B], lr.H(Ag, Lg) if kk != last else None))
        last = kk
    yl = np.concatenate(outl)[B + 128:]
    yr = filter_dynamic(x, fs, lambda t: g.sample(t), hop_s=B / fs)
    n = len(yl) - fs // 10
    d = _db(yl[:n], yr[:n])
    _T.check("10 Live Preview = Full Quality (moving geometry, same hop)", d < -70, "%.0f dB" % d)
    gj = Gesture.from_json(json.loads(json.dumps(g.to_json())))
    _T.check("11 gesture JSON round trip", np.max(np.abs(gj.area - g.area)) < 1e-5 and len(gj) == len(g))
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        p = os.path.join(td, "v1.txt")
        with open(p, "w") as fh:
            fh.write("Praat AudioTools Vocal Tract Geometry v1\nlength_cm 17.0000\nsections 40\n")
            for a in A:
                fh.write("area_cm2 %.5f\n" % a)
        A2, L2, _ = load_geometry_file(p)
        _T.check("12 v1.0 geometry file loads unchanged", abs(L2 - 17) < 1e-9 and np.max(np.abs(A2 - A)) < 1e-5)
        man = dict(session_dir=td, done_file=os.path.join(td, "done.tsv"), error_file=os.path.join(td, "e.txt"))
        st = InstrumentState(phones)
        write_outputs(man, build_outputs({"filtered": True, "vocaltract": True, "geometry": True},
                                         dict(fs=fs, src_name="t", state=st, source=src, render=ys)), {})
        rows = open(man["done_file"]).read().strip().split("\n")
        _T.check("13 done.tsv lists every output and is written last", len(rows) == 3 and
                 all(os.path.exists(os.path.join(td, r.split("\t")[2])) for r in rows))
    rng = np.random.default_rng(3)
    bad = 0
    for limx in (Limits(False), Limits(True)):
        for _ in range(30):
            base = np.exp(rng.uniform(math.log(limx.a_min), math.log(limx.a_max), N_SEC))
            par = np.array([rng.uniform(lo, hi) for lo, hi in PARAM_RANGE])
            Ax, Lx = articulate(base, rng.uniform(limx.l_min, limx.l_max), par, limx)
            yx = filter_static(src[:fs // 4], fs, Ax, Lx)
            bad += int(not np.all(np.isfinite(yx)))
    _T.check("14 60 random extreme geometries (both limit sets): finite output", bad == 0, "%d bad" % bad)
    eng = AudioEngine(fs, 256, 8192)
    H = eng.response.H(A, L)
    for i in range(300):
        eng.ir_slot.put((H, None))
        eng.process_block(256)
    s = eng.stats()
    _T.check("15 audio callback well inside its budget (block 256, new response every block)",
             s["p99_ms"] < 0.5 * s["block_ms"], "mean %.2f ms, p99 %.2f ms of %.2f ms" % (s["mean_ms"], s["p99_ms"], s["block_ms"]))
    t = []
    for _ in range(20):
        t0 = time.perf_counter()
        eng.response.H(A, L)
        t.append(time.perf_counter() - t0)
    print("       geometry -> live response: median %.1f ms" % (1000 * np.median(t)))
    # 16: the REAL audio device (the GUI tests use a simulated clock)
    try:
        import sounddevice as sd
        has_out = any(d["max_output_channels"] > 0 for d in sd.query_devices())
    except Exception as ex:
        has_out, why = False, str(ex).split("\n")[0]
    else:
        why = "no output device"
    if not has_out:
        print("  skip  16 real audio device opens and plays (%s)" % why)
    else:
        eng = AudioEngine(48000, 512, 8192)
        eng.ir_slot.put((eng.response.H(A, L), None))
        try:
            eng.start()
            time.sleep(0.6)
            ok, det = eng.clock > 0, "%d samples played in 0.6 s" % eng.clock
        except Exception as ex:
            ok, det = False, str(ex).split("\n")[0]
        finally:
            eng.stop()
        _T.check("16 real audio device opens and plays", ok, det)


def selftest_gui():
    """Offscreen GUI scenario with the simulated audio clock."""
    print("gui (offscreen, simulated audio clock)", flush=True)
    import subprocess
    import tempfile
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", IVTL_SIM_AUDIO="1")
    with tempfile.TemporaryDirectory() as td:
        out = os.path.join(td, "gui.json")
        r = subprocess.run([sys.executable, os.path.abspath(__file__), "--gui-scenario", out], env=env,
                           capture_output=True, text=True, timeout=300)
        if not os.path.exists(out):
            _T.check("GUI scenario ran", False, (r.stderr or r.stdout)[-400:])
            return
        res = json.load(open(out))
    for k, (ok, detail) in res.items():
        _T.check(k, ok, detail)


def _gui_scenario(win, app, out):
    from PySide6 import QtCore, QtTest
    res = {}

    def wait(ms):
        t = time.perf_counter() + ms / 1000
        while time.perf_counter() < t:
            app.processEvents()
            time.sleep(0.005)
    try:
        wait(600)
        res["GUI: window and engine up"] = (win.engine.running, "engine running (simulated clock)")
        tv = win.tract
        A0, L0 = win.state.geometry()
        box = tv._box(L0)
        hx, hy = tv.handles(A0, L0)["tongue"]
        p = tv.w2s(hx, hy, box)
        QtTest.QTest.mousePress(tv, QtCore.Qt.LeftButton, QtCore.Qt.NoModifier, p.toPoint())
        swaps0 = win.engine.ir_swaps
        u0 = win.engine.underruns
        for i in range(60):
            QtTest.QTest.mouseMove(tv, QtCore.QPoint(int(p.x() + 3 * i), int(p.y() - 2 * i)))
            wait(16)
        QtTest.QTest.mouseRelease(tv, QtCore.Qt.LeftButton, QtCore.Qt.NoModifier, QtCore.QPoint(int(p.x() + 180), int(p.y() - 120)))
        wait(300)
        A1, _ = win.state.geometry()
        res["GUI: dragging the tongue changes the geometry"] = (float(np.max(np.abs(A1 - A0))) > 0.1,
                                                                 "par %s" % np.round(win.state.par, 2).tolist())
        res["GUI: continuous drag reaches the audio engine"] = (win.engine.ir_swaps - swaps0 > 10,
                                                                "%d response swaps" % (win.engine.ir_swaps - swaps0))
        win.set_mode(1)
        ed = win.editor
        wait(100)
        r = ed._rect()
        QtTest.QTest.mousePress(ed, QtCore.Qt.LeftButton, QtCore.Qt.NoModifier, QtCore.QPoint(int(r.left() + 0.3 * r.width()), int(r.bottom() - 0.6 * r.height())))
        for i in range(20):
            QtTest.QTest.mouseMove(ed, QtCore.QPoint(int(r.left() + (0.3 + 0.01 * i) * r.width()), int(r.bottom() - 0.6 * r.height())))
            wait(10)
        QtTest.QTest.mouseRelease(ed, QtCore.Qt.LeftButton, QtCore.Qt.NoModifier, QtCore.QPoint(int(r.left() + 0.5 * r.width()), int(r.bottom() - 0.6 * r.height())))
        wait(200)
        res["GUI: drawing the area function edits the base"] = (win.state.preset_name == "Edited geometry", win.state.preset_name)
        n_undo = len(win.state.undo_stack)
        win.undo()
        res["GUI: undo"] = (len(win.state.undo_stack) == n_undo - 1, "")
        win.set_mode(2)
        win.apply_preset(("geo", 1))
        win.toggle_record()
        for i in range(40):
            win.state.set_param(1, -1 + i / 20)
            win.geometry_changed(from_slider=True)
            wait(20)
        win.toggle_record()
        g = win.gesture
        res["GUI: gesture recorded on the audio clock"] = (len(g) > 50 and g.duration > 0.6,
                                                         "%d samples, %.2f s" % (len(g), g.duration))
        dt = np.diff(g.t)
        res["GUI: control rate independent of GUI frame rate (~200 Hz)"] = (abs(np.median(dt) - 1 / GESTURE_RATE) < 0.002,
                                                                           "median step %.2f ms" % (1000 * np.median(dt)))
        win.play_gesture()
        wait(400)
        res["GUI: gesture playback drives the tract"] = (win.state.override is not None, "")
        win.stop_gesture()
        win.set_mode(0)
        win.b_class.setChecked(True)
        win.toggle_classroom()
        wait(150)
        res["GUI: classroom mode keeps the audio engine running"] = (win.engine.running, "")
        win.b_class.setChecked(False)
        win.toggle_classroom()
        res["GUI: no simulated underruns during the scenario"] = (win.engine.underruns - u0 == 0,
                                                                 "%d late blocks" % (win.engine.underruns - u0))
        for k in ("inst", "lab", "studio"):
            pass
        os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
        shot = os.environ.get("IVTL_SHOT")
        if shot:
            win.set_mode(int(os.environ.get("IVTL_SHOT_MODE", "0")))
            wait(800)
            win.grab().save(shot)
    except Exception:
        res["GUI scenario exception"] = (False, traceback.format_exc()[-300:])
    res = {k: [bool(v[0]), str(v[1])] for k, v in res.items()}
    try:
        with open(out, "w") as f:
            json.dump(res, f)
    finally:
        win.force_close = True
        win.close()
        app.quit()


def selftest_praat(exes, launcher):
    """Round trip through a real Praat: the launcher writes the manifest and
    the source, this program (automated by IVTL_AUTOMATE) renders and writes
    done.tsv, Praat imports, nothing is left behind."""
    import subprocess
    import tempfile
    for exe in exes:
        print("praat round trip (%s)" % exe, flush=True)
        if not os.path.exists(exe):
            _T.check("praat executable found", False, exe)
            continue
        with tempfile.TemporaryDirectory() as td:
            spec = os.path.join(td, "spec.json")
            with open(spec, "w") as f:
                json.dump({"action": "render", "preset": 3, "trajectory": 1,
                           "outputs": {"filtered": True, "vocaltract": True, "spectrum": True, "formant": True,
                                       "geometry": True, "gesture": True, "tier": True, "gesture_render": True}}, f)
            drv = os.path.join(td, "drive.praat")
            with open(drv, "w") as f:
                f.write('s = Create Sound from formula: "cello_test", 1, 0, 1.2, 44100, '
                        '"0.4*sin(2*pi*131*x) + 0.2*sin(2*pi*262*x) + 0.1*sin(2*pi*393*x)"\n'
                        'selectObject: s\n'
                        'runScript: "%s", "A /a/", "Glottal-like pulse", 0, 0\n'
                        'select all\nn = numberOfSelected ()\n'
                        'for i to n\n  appendInfoLine: "OBJ ", selected$ (i)\nendfor\n' % launcher.replace("\\", "/"))
            env = dict(os.environ, IVTL_AUTOMATE=spec)

            def base_cmd(exe):
                v = subprocess.run([exe, "--version"], capture_output=True).stdout.decode("utf-8", "replace")
                full = any(("Praat %d." % k) in v for k in range(7, 20))
                return [exe, "--no-pref-files"] + (["--FULL-TRUST"] if full else []) + ["--run"]
            r = subprocess.run(base_cmd(exe) + [drv], env=env, capture_output=True, timeout=600)
            txt = r.stdout.decode("utf-8", "replace") + r.stderr.decode("utf-8", "replace")
            objs = [ln[4:] for ln in txt.splitlines() if ln.startswith("OBJ ")]
            kinds = ("Sound cello_test_vocal_tract", "Sound cello_test_gesture", "VocalTract", "Spectrum", "Formant",
                     "Table IVTL_geometry_table", "Table IVTL_gesture", "VocalTractTier")
            for k in kinds:
                _T.check("praat: imported %s" % k, any(o.startswith(k) for o in objs), "" if any(o.startswith(k) for o in objs) else txt[-300:])
            _T.check("praat: original Sound untouched", "Sound cello_test" in objs)
            left = [d for base in (tempfile.gettempdir(), os.path.expanduser("~"))
                    for d in os.listdir(base) if d.startswith("IVTL_")]
            _T.check("praat: no session files left in the temp folder", not left, ", ".join(left[:5]))
            # loud source (peak 1.7): exported scaled by a power of two, restored exactly
            with open(spec, "w") as f:
                json.dump({"action": "render", "preset": 1, "outputs": {"excitation": True}}, f)
            with open(drv, "w") as f:
                f.write('s = Create Sound from formula: "loud", 1, 0, 0.5, 44100, "1.7*sin(2*pi*220*x)"\n'
                        'selectObject: s\nrunScript: "%s", "A /a/", "Selected Sound", 0, 0\n'
                        'ex = selected ()\n'
                        'pk1 = 0\nselectObject: s\npk1 = Get absolute extremum: 0, 0, "none"\n'
                        'selectObject: ex\npk2 = Get absolute extremum: 0, 0, "none"\n'
                        'Formula: "self - object[s, 1, col]"\nd = Get absolute extremum: 0, 0, "none"\n'
                        'appendInfoLine: "LOUD ", pk1, " ", pk2, " ", d\n' % launcher.replace("\\", "/"))
            r = subprocess.run(base_cmd(exe) + [drv], env=env, capture_output=True, timeout=600)
            txt = r.stdout.decode("utf-8", "replace") + r.stderr.decode("utf-8", "replace")
            ln = [x for x in txt.splitlines() if x.startswith("LOUD ")]
            ok = bool(ln) and float(ln[0].split()[3]) < 1e-6 and abs(float(ln[0].split()[2]) - 1.7) < 1e-6
            _T.check("praat: source above full scale returns exactly (no 32-bit WAV clipping)", ok,
                     ln[0] if ln else txt[-300:])
            # cancel and crash: nothing imported, nothing left behind
            for action, expect in (("cancel", "nothing imported"), ("fail", "Python error")):
                with open(spec, "w") as f:
                    json.dump({"action": action}, f)
                with open(drv, "w") as f:
                    f.write('s = Create Sound from formula: "c", 1, 0, 0.2, 44100, "0.1*sin(2*pi*200*x)"\n'
                            'selectObject: s\nnocheck runScript: "%s", "A /a/", "Glottal-like pulse", 0, 0\n'
                            'select all\nappendInfoLine: "COUNT ", numberOfSelected ()\n' % launcher.replace("\\", "/"))
                r = subprocess.run(base_cmd(exe) + [drv], env=env, capture_output=True, timeout=600)
                txt = r.stdout.decode("utf-8", "replace") + r.stderr.decode("utf-8", "replace")
                cnt = [x for x in txt.splitlines() if x.startswith("COUNT ")]
                left = [d for base in (tempfile.gettempdir(), os.path.expanduser("~"))
                    for d in os.listdir(base) if d.startswith("IVTL_")]
                _T.check("praat: %s -> only the original object, no residue" % action,
                         cnt == ["COUNT 1"] and not left and expect in txt, str((cnt, left, txt[-200:])))


def selftest(praats, gui=True):
    print("%s %s - self-test  (Python %s, numpy %s, %s)" % (APP_NAME, APP_VERSION, sys.version.split()[0],
                                                             np.__version__, sys.platform), flush=True)
    t0 = time.perf_counter()
    selftest_core()
    if gui:
        selftest_gui()
    if praats:
        launcher = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Interactive_Vocal_Tract_Lab.praat")
        selftest_praat(praats, launcher)
    else:
        print("praat: skipped (add --praat PATH_TO_PRAAT to run the Praat round trip)")
    f = _T.fails
    print("\nSELF-TEST %s  (%.0f s)" % ("PASSED" if not f else "FAILED: " + ", ".join(f), time.perf_counter() - t0))
    return 0 if not f else 1


def bench():
    """Real-time measurements on THIS machine (no audio device needed)."""
    fs = 48000
    phones = load_phones()
    lim = Limits(False)
    A, L = articulate(*preset_geometry(1, lim, phones), np.zeros(7), lim)
    print("%s %s - benchmark  (%s, Python %s)" % (APP_NAME, APP_VERSION, sys.platform, sys.version.split()[0]))
    for blk in (128, 256, 512, 1024):
        for ir in (4096, 8192, 16384):
            e = AudioEngine(fs, blk, ir)
            H = e.response.H(A, L)
            for i in range(400):
                e.ir_slot.put((H, None))
                e.process_block(blk)
            s = e.stats()
            t = []
            for _ in range(20):
                t0 = time.perf_counter()
                e.response.H(A, L)
                t.append(time.perf_counter() - t0)
            print("block %4d (%5.2f ms)  IR %5d: callback mean %.3f / p99 %.3f / max %.3f ms (load %.1f %%); "
                  "geometry->response %.1f ms" % (blk, s["block_ms"], ir, s["mean_ms"], s["p99_ms"], s["max_ms"],
                                                  100 * s["load"], 1000 * np.median(t)))
    return 0



# ============================================================================
# MANUAL  (Help in the window;  python interactive_vocal_tract_lab.py --manual)
# ============================================================================
MANUAL = r"""# Interactive Vocal Tract Lab 2.0

*Geometry generates acoustics. Acoustics generates timbre. Gesture transforms geometry.*

A continuously playable articulatory instrument: you move the cause of timbre — a tube of 40
connected cross-sections from the glottis to the lips — and hear the acoustic consequence while
you move. Any Sound can be the excitation, so the tract is also a resonator for instruments,
voices and electronic material. Version 2.0 is the hybrid evolution of the native-Praat
**Interactive_Vocal_Tract_Lab v1.0**, whose acoustic core it reproduces numerically.

## 1. Starting

* **From Praat:** select one Sound (or none), run *Interactive_Vocal_Tract_Lab.praat*. Praat waits
  while the lab is open. **Return to Praat** brings the chosen results back as new objects; closing
  without returning imports nothing. The selected Sound is never modified.
* **Standalone:** `python interactive_vocal_tract_lab.py` (needs praat-parselmouth for Praat's
  phone area functions). *Export...* replaces *Return to Praat*.

## 2. The three working modes (one shared acoustic state)

Switching modes never resets the instrument or restarts audio.

**Instrument** — a large sagittal tract whose widths are the actual area function
(d = 2√(A/π)). Drag the anatomy or its handles:

| drag | parameter |
|---|---|
| tongue (along the tract / towards the palate) | tongue back–front / tongue height |
| mouse wheel over the tongue | tongue constriction |
| jaw handle up/down | jaw opening |
| lips: vertical / horizontal | lip opening / lip protrusion (adds a lip tube up to 1.5 cm) |
| pharynx back wall forward/back | pharyngeal constriction |
| larynx handle down/up | tract length |

It is a **simplified articulatory model**: smooth Gaussian modifications of log-area relative to a
base geometry (v1.0 model, unchanged). The *Articulatory parameters* panel shows the same values as
sliders.

**Geometry Lab** — the 40-section area function itself. Left-drag draws across the profile
(brush *set*, *expand* or *constrict*; *Width* and *Edge smooth* shape the brush); right-drag locks
or unlocks sections (locked sections are never edited). *Smooth*, *Expand/Contract*,
*Stretch/Compress*, log scale, *Save/Load geometry* (v2 JSON; v1.0 text files load unchanged). The
first edit folds the current articulation into the base (dotted yellow = base).

**Gesture Studio** — record, edit and render geometry over time (section 4).

**View ▸ Classroom** enlarges the tract and shows A E I O U, a large F0 control and a Periodic/Noise
switch. **Freeze** (geometry lock) demonstrates F0 changes over an unchanged transfer
function; **Lock source** does the inverse. **View ▸ Performance** hides analysis and docks and lowers
the analysis rate for the most stable audio. **View ▸ Full screen**: F11. The window fits a
1366 × 768 screen; the Excitation dock scrolls when space is short.

## 3. Excitation

Glottal-like pulse (Praat's phonation waveform shape, band-limited), Sawtooth and Pulse train
(band-limited), White, Pink and Breath-like noise (pitch-synchronously gated), Mixed pulse + noise
(Periodic/noise in dB), Impulse (*Fire impulse*, optional repeat), and **External Sound**: waveform,
draggable play position, loop region with seamless cross-fade, play/pause independent of the
gesture transport, *Load sound file...*. Periodic sources keep their oscillator phase when F0
changes (F0 glides within one audio block); noise never repeats. Tilt is applied per harmonic
(dB/octave relative to F0). An external Sound keeps its duration and time structure; multichannel
input is mixed to mono (v1.0 behaviour).

## 4. Gestures

A gesture is a recorded articulatory performance: for every control step (200 per second, on the
**audio clock**, independent of the screen) the complete area function, the length, the
articulatory parameters and the excitation parameters.

**Record** (R) while you play; **Overdub selection** replaces the part of the gesture that starts at
the selection with the new take (20 ms log-area cross-fades at both seams). **Play gesture** (P),
**Stop**, mode *once / loop / pingpong*, dashed **scrub** line (the tract follows), **Trim to
selection**, **Undo**, **Clear**, **Save/Load gesture** (JSON, versioned, units stated).
*Replay excitation changes* also replays the recorded F0/level/tilt/PNR.

A gesture is independent of the sound it transforms: record it over a cello, load a piano, play
or render the same gesture over the piano.

**Transformations** act on geometry, never on audio, and are applied identically in Live playback
and in the Full Quality render: gesture speed (does not change the source's speed or pitch),
reverse, loop, ping-pong, temporal warp (u^w), repetitions, gesture depth (movement around the
gesture's mean log-area), constriction strength, expansion/contraction, spatial shift of the
constrictions, length scale, regional emphasis (depth inside a region of the tract), and morphing
towards a second gesture (log-area interpolation on normalised time).

**Render Full Quality** renders the gesture over the current source with the v1.0 engine
(Settings: hop, acoustic decay tail). The result appears as spectrogram and waveforms in the studio;
*Play render* auditions it.

## 5. Analysis

* **Transfer function** |H(f)| computed from the geometry (orange); red: resonances **R1–R5**
  (peaks of H) with −3 dB bandwidth bars; optional phase; range 3/5/8 kHz.
* **Spectra** of the excitation (grey) and the output (cyan); orange dashed = excitation + H(f),
  i.e. what the output should be.
* **Table**: R, BW and **F1–F5 measured** from the output by Burg LPC (Praat's algorithm via
  Parselmouth, 3 times per second on the last 0.3 s). Never invented: "--" when not measurable. For
  external, high-F0 or impulse sources the note under the table states the limitation.
* **F1/F2 space**: reference positions of Praat's native vowels (their model R1/R2), current model
  point (cyan), measured point (yellow ring), trail.
* **Scrolling spectrogram** of the output with model R1–R3 (lines) and measured F1–F3 (dots).

## 6. Presets

Human Vowels (Praat's native area functions), Physical Acoustics (neutral, quarter-wave tube, long,
short), Experimental Cavities (double constriction, narrow/wide pharynx, extreme lip constriction,
multiple cavities, alternating narrow/wide), Articulatory Gestures and Dynamic Resonators (the
eight v1.0 trajectories, now gestures), Compositional Processes (gesture + transformation
combinations). Your own geometries and gestures: *Save* in the Geometry Lab / Gesture Studio.

## 7. Experiments A–G

*Experiments* runs the seven v1.0 classroom experiments with the Full Quality engine, shows the
table and plays the sequence: same pitch/different vowels, same vowel/different pitches,
voiced vs noise, tract length, quarter-wave resonator, instrumental vowels (uses the external
Sound), constriction and resonance.

## 8. Live Preview and Full Quality

Both use the same tube model and the same time-varying filter definition (v1.0): each
Hann-windowed slice of the input rings out with the tract it entered, slices overlap-add.

* **Full Quality** = v1.0 exactly: 10 ms hop, the complete transfer function. Identical to the
  native Praat v1.0 to better than −280 dB.
* **Live Preview** runs the same model with a hop of one audio block, the transfer function
  evaluated on a grid 8× coarser and cubic-interpolated (error ≤ 0.003 dB), and an impulse response
  of 8192 samples plus a 128-sample band-limiting precursor. Measured: −80 dB from Full Quality on
  static tubes; −88 dB from Full Quality at the same hop on moving geometry (self-test 10); about −37 dB from the
  10 ms Full Quality render on a fast A→E→I gesture — which is the difference between v1.0 at hop
  10 ms and v1.0 at hop 2.5 ms (−38 dB), i.e. the time resolution of the frame model, not a
  different sound.
* **Latency** (geometry change → audible): response computation (≈ 4 ms) + up to one block + one
  block (frame) + 2.7 ms precursor + the audio device's own latency. The status bar shows the
  estimate with the device latency reported by the driver.

## 9. Levels

All analysis uses raw levels; no automatic gain. The playback copy only is protected (gain
reduction when it would clip, shown in the status bar). *Level match* sets original and filtered
auditions to the same RMS for listening comparisons. Rendered results return to Praat at their raw
level (32-bit float).

## 10. Return to Praat

You choose: filtered Sound (Full Quality, current geometry, whole source at its own sample rate
and duration — optional decay tail), original excitation, recorded live performance,
Full Quality gesture render, VocalTract, VocalTractTier (keyframes every 50 ms; a VocalTractTier
holds one length, so lengths are in the gesture Table), transfer-function Spectrum (built natively
by Praat's VocalTract: To Spectrum — note its 0.02·conj(H) convention), Formant analysis, geometry
Table, gesture Table.

## 11. Settings

Audio device, block size (128–1024), live impulse-response length (4096–16384), precursor,
Full Quality hop (10 ms = v1.0, 5, 2.5 ms), decay tail. Block / length / device changes restart the
audio engine; mode switches never do.

## 12. Acoustic model

Lossy transmission-line tube (viscous boundary layer and heat conduction on the walls, glottal
termination 0.1·A/ρc, piston radiation impedance at the lips) — the model of Praat's
VocalTract: To Spectrum, written here from the physical equations and verified against Praat to
~1e-14 (complex). H = U_lips/U_glottis = 1/D in the standard (causal) convention; Praat's output
is 0.02·conj(H) — the factor and conjugation are not applied twice. Vowel presets are Praat's own
phone area functions (from Praat at run time), resampled to 40 sections by area-preserving
integration (R1–R3 within 1.4 % of the native tubes).

## 13. Tests

    python interactive_vocal_tract_lab.py --selftest                      core + GUI (offscreen)
    python interactive_vocal_tract_lab.py --selftest --praat "C:/.../Praat.exe"   + Praat round trip
    python interactive_vocal_tract_lab.py --bench                         real-time costs on this machine

Measured during development (Linux, 2 CPU cores, Python 3.13; audio clock SIMULATED at real-time
pace — no sound card; block 512 = 10.7 ms, IR 8192). These are engineering measurements of this
build, not guarantees for your machine:

| scenario | late blocks | callback p99 |
|---|---|---|
| idle | 0 / 8 s | 1.6 ms |
| random parameter every 5 ms | 3 / 10 s | 4.5 ms |
| geometry + F0 every 5 ms + source switching | 1 / 10 s | 4.8 ms |
| continuous F0 glide 60–800 Hz | 0 / 10 s | 2.3 ms |
| 5-minute external Sound + dragging (sent in 0.5 s) | 2 / 10 s | 4.2 ms |
| 50 ms seamless loop + dragging | 0 / 8 s | 4.5 ms |
| random extreme creative geometries every 20 ms | 0 / 8 s (all output finite) | 3.9 ms |
| preset switch every 50 ms | 0 / 8 s | 3.4 ms |
| gesture recording / looped playback | 0 / 6 s · 1 / 8 s | 3.1 · 3.9 ms |
| mode switch every 200 ms + dragging | 0 / 8 s | 3.6 ms |
| 3-minute session, continuous dragging | 8 / 180 s | 3.4 ms |

Memory: GUI process ≈ 250 MB, audio process ≈ 120 MB; a 5-minute external Sound adds ≈ 110 MB
to each (no growth over the 3-minute session). CPU while dragging: GUI ≈ one core (offscreen
software drawing, plus the test driver), audio process ≈ 35–45 %. The rare late blocks occur when
the GUI saturates one of the two cores. Not measured: a real audio device's latency and jitter,
real mouse event rates, macOS and Windows.

## 14. Limitations

Not a time-domain simulation: the tract is a time-varying filter (frame model). No nasal branch,
no turbulence generation, no complete closures (minimum area 0.05 cm², 0.01 in creative mode).
Live latency depends on the audio device; measure it on your system (status bar). The audio engine
runs in its own process (no interpreter lock shared with the GUI), but both compete for CPU cores:
if you hear dropouts, raise the block size or use Performance mode (View menu). Multichannel sources are mixed to mono. Closing the window without
*Return to Praat* imports nothing.

## 15. Attribution

Inspired by *Pink Trombone* by Neil Thapen (MIT License); no Pink Trombone code is used. Acoustic
reference: Praat's VocalTract model and phone area functions (Paul Boersma, David Weenink).
Author: Shai Cohen, Department of Music, Bar-Ilan University. MIT License.
"""


# ============================================================================
# COMMAND LINE
# ============================================================================
USAGE = """\
usage:
  python interactive_vocal_tract_lab.py                      standalone window
  python interactive_vocal_tract_lab.py MANIFEST.json        (used by the Praat launcher)
  python interactive_vocal_tract_lab.py --selftest [--no-gui] [--praat PRAAT_EXE ...]
  python interactive_vocal_tract_lab.py --bench              real-time costs on this machine
  python interactive_vocal_tract_lab.py --manual             print the manual
"""


def _arg(argv, flag, default=None):
    if flag in argv:
        i = argv.index(flag)
        if i + 1 < len(argv):
            return argv[i + 1]
        raise SystemExit("%s needs a value\n\n%s" % (flag, USAGE))
    return default


def main(argv):
    if "--help" in argv or "-h" in argv:
        print(USAGE)
        return 0
    if "--manual" in argv:
        print(MANUAL)
        return 0
    if "--selftest" in argv:
        praats = [argv[i + 1] for i, a in enumerate(argv) if a == "--praat" and i + 1 < len(argv)]
        return selftest(praats, gui="--no-gui" not in argv)
    if "--bench" in argv:
        return bench()
    if "--gui-scenario" in argv:                 # internal: one GUI scenario run (offscreen)
        out = _arg(argv, "--gui-scenario")
        return run_gui(None, scenario=lambda w, a: _gui_scenario(w, a, out))
    manifest = None
    if len(argv) > 1 and not argv[1].startswith("--"):
        try:
            manifest = load_manifest(argv[1])
        except Exception as e:
            print("Cannot read the session manifest: %s" % e, file=sys.stderr)
            return 2
    mark_alive(manifest, "running")
    remove_stale_sessions(manifest)
    try:
        auto_env = os.environ.get("IVTL_AUTOMATE")
        if "--automate" in argv or (auto_env and manifest is not None):
            spec = json.loads(read_text_any(_arg(argv, "--automate") or auto_env))
            if manifest is None:
                raise ValueError("--automate needs a manifest")
            automate(manifest, spec)
            mark_alive(manifest, "closed")
            return 0
        check_display()
        rc = run_gui(manifest)
        mark_alive(manifest, "closed")
        return rc
    except SystemExit:
        mark_alive(manifest, "closed")
        raise
    except BaseException:
        tb = traceback.format_exc()
        if manifest is not None:
            write_error(manifest, tb)
        mark_alive(manifest, "closed")
        print(tb, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
