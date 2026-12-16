#!/usr/bin/env python3
# ============================================================
# Praat AudioTools Plugin
# Script:      groove_memory_delay.py
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     0.1.0 (2026)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Groove Memory Delay - engine.  The performer's sound is cut into
#   ACOUSTIC EVENTS (onsets found by spectral flux, boundaries found in the
#   material itself), each event is classified into a spectral family -
#   Low / Mid / High (the Bass / Snare / Hi-hat functions of Percussive
#   Audio Groove Creator, named neutrally) - and stored in a bounded memory.
#   A rhythmic engine, built on the six pattern algorithms of Percussive
#   Audio Groove Creator, plays the remembered events back in time.  The
#   sound of an event is never pitch-shifted, time-stretched or filtered:
#   only clipped to a played length, enveloped (attack / release) and
#   scaled.  Rhythm emerges from acoustic memory.
#
#   One causal engine (GrooveEngine) serves live and offline operation:
#   offline, the source is fed block by block exactly as a microphone
#   would be, events become available only after the samples they need
#   exist, and the memory a rhythmic step sees is the memory as it stood
#   at that step's decision time.  Nothing is analysed in advance.
#
# Commands:
#   probe / devices / check / render / launch / serve / run / cleanup /
#   cleanup-stale / self-test
#   run    = standalone live session in the console (no Praat), Ctrl+C stops
#              python groove_memory_delay.py run --tempo 100 --pattern 2
#   render = offline: WAV in -> stereo WAV + events.tsv + hits.tsv +
#            memory.tsv + occupancy.tsv + summary.txt
#   launch / serve = persistent engine for Groove_Memory_Delay.praat
#            (status.txt read by the Demo window; start / stop / freeze /
#            clear requests as files; praat_alive.txt heartbeat) - the same
#            session protocol as Bolero Delay Machine and Call & Response.
#
# Pipeline (per input block, live and offline alike):
#   microphone -> [TransientGuard, live only] -> OnsetDetector (5 ms hop,
#   band spectral flux, adaptive threshold, minimum inter-onset interval,
#   pre-onset buffer) -> event boundaries from the level envelope (min /
#   max duration, next onset) -> features (band ratios after Groove
#   Creator, spectral centroid, energy) -> Classifier (Fixed | Adaptive) ->
#   pending queue (availability time) -> Memory (per family, bounded;
#   Immediate | Accumulation | Forgetting | Freeze) -> RhythmEngine
#   (Metric | Polymetric | Evolving; the six Groove Creator patterns) ->
#   sample-clock scheduler (swing, humanisation, persistence) -> voices ->
#   look-ahead limiter (0.95) -> output.
#
# Requires: numpy, scipy, soundfile (+ sounddevice for live / run / check)
#   pip install numpy scipy soundfile sounddevice
# ============================================================
import argparse
import collections
import math
import os
import subprocess
import sys
import threading
import time

VERSION = "0.2.0"
SESSION_PREFIX = "AudioTools_GMD_"
HEARTBEAT_TIMEOUT_S = float(os.environ.get("GMD_HEARTBEAT_S", "20"))
LIMIT_CEILING = 0.95
LIVE_IN_BLOCK = 512
LIVE_OUT_BLOCK = 1024

FAMILIES = ("Low", "Mid", "High")
# Groove Creator getHitType result -> family index (1 Bass, 2 HH, 3 Snare)
HIT_TO_FAM = {1: 0, 3: 1, 2: 2}
PATTERN_NAMES = ("Standard 4/4", "Syncopated Funk", "Breakbeat", "Half-time Feel",
                 "Double-time Feel", "Sparse Minimal")
RHYTHM_MODES = ("metric", "polymetric", "evolving")
MEMORY_MODES = ("immediate", "accumulation", "forgetting", "freeze")
CLASS_MODES = ("fixed", "adaptive")
OUT_MODES = ("natural", "match", "fixed")
SAVE_MODES = ("off", "mix", "input", "layers", "all")
# ---- v0.2 temporal scales ----
PRESET_NAMES = ("percussive", "syllabic", "gestural", "phrasal", "hybrid", "custom")
PRESET_TITLES = ("Percussive Groove", "Syllabic Groove", "Gestural Groove", "Phrasal Groove",
                 "Hybrid Groove", "Custom")
SEG_MODES = ("transient", "syllabic", "gesture", "phrase", "hybrid")
PLAY_MODES = ("fixed", "natural", "proportional", "variable")
OVERLAP_MODES = ("free", "limited", "family", "mono")
ROUTING_MODES = ("strict", "balanced")
ROUTE_SHARE = 0.5          # balanced: share of a position lent to a family without positions
SCALE_NAMES = ("micro", "syllabic", "gestural", "phrasal")
SCALE_LIMITS_S = (0.15, 0.5, 1.5)   # captured duration: < 150 ms micro, < 500 syllabic, ...
SYL_DIP_DB = 8.0              # syllabic: a dip this deep since the last onset separates units
SYL_REL_DB = 15.0             # syllabic: a pause = this far below the unit's running level
GEST_REL_DB = 20.0            # gesture / phrase: sustained reduction below the running level
HYB_MICRO_S = (0.03, 0.30)    # hybrid: the micro track (transient segmentation)
HYB_GEST_S = (0.30, 1.50)     # hybrid: the gesture track
HYB_PHRASE_MIN_S = 0.80       # hybrid: the phrase track (gap = 2 x Silence_gap_ms)
HYB_TRACK_CAP = (1.0, 0.5, 0.25)  # hybrid: share of Memory_capacity per track (micro / gesture / phrase)
HYB_TRACK_POLY = (48, 2, 1)   # hybrid: longest sounding at once per track
HYB_P_DOWNBEAT = (0.30, 0.35, 0.35)   # hybrid: track chosen on a bar's first step (micro/gest/phrase)
HYB_P_BEAT = (0.75, 0.25, 0.0)        # ... on a beat
CTX_TAU_S = 2.0               # context: successors within ~2 s of the last played event preferred
MEM_BUDGET_DEFAULT_MB = 128.0
CANDS_MAX = 200000              # logged candidate events (metadata only - no audio)
DUR_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"   # played length in steps (Demo)

# ---- detector ----
DET_HOP_S = 0.005             # onset-function hop (5 ms)
DET_WIN_HOPS = 4              # analysis window = 20 ms, Hann
DET_BANDS = 24                # log bands 40 Hz .. 16 kHz
DET_POST = 2                  # frames after a peak before it is judged (10 ms)
DET_MED_FRAMES = 60           # adaptive threshold: median of the last 300 ms
DET_ODF_MED = 1.5             # threshold = Flux_threshold_dB + 1.5 x median
DET_SNR_DB = 12.0             # an onset must stand this far above the noise floor
DET_PEAK_FALL_DB = 0.01       # session peak level falls 2 dB / s (5 ms frames)
DET_END_DROP_DB = 30.0        # event ends when the level falls this far below its peak
DET_FADE_IN_S = 0.001         # click-free start of the (pre-onset) event
DET_FADE_OUT_S = 0.010        # smooth termination of every extracted event
DET_RING_S = 6.0
DET_INTERNAL_IOI_S = 0.06     # v0.2 syllabic / gesture / phrase: internal onsets counted this close
# ---- classifier (Groove Creator ratios) ----
CLS_LOW_RATIO = 0.55
CLS_HIGH_RATIO = 0.35
CLS_MID_RATIO = 0.40
CLS_TOP_HZ = 18000.0
ADAPT_HIST = 64               # adaptive: centroids remembered
ADAPT_PRIOR = 12              # pseudo-observations at start ...
ADAPT_PRIOR_GONE = 24         # ... fully replaced after this many real events
ADAPT_SMOOTH = 0.3            # boundary follows the new tertile by 30 % per event
ADAPT_MIN_SEP_OCT = 0.5
# ---- memory ----
MEM_FORGET_GONE = 0.02        # forgetting: an event whose weight falls below this leaves
IMMEDIATE_TAU = 1.0           # immediate: selection weight exp(-rank / tau)
# ---- rhythm / scheduler ----
VOICE_MAX = 48
VOICE_STEAL_S = 0.005
LEVEL_TARGET = 0.7            # Groove Creator: each hit scaled to peak 0.7
LEVEL_MAX_BOOST_DB = 24.0
PERSIST_RECOVER_S = 0.0       # performer returns: full level at the next step
END_FADE_S = 0.030            # offline Match / Fixed: sounding hits cut with this release
# ---- leakage guard (live) ----
GUARD_MARGIN_DB = 6.0         # residual = input - margin x predicted leakage (per band)
GUARD_FRAC = 0.6              # performer: >= 60 % of the onset's energy unexplained by leakage
GUARD_FRAMES = 4              # onset frames judged (40 ms of 10 ms frames)
GUARD_HANG_S = 0.25           # model not adapted this long after unexplained energy
GUARD_VOTE_S = 3.0            # delay vote: onset correlation over the last 3 s ...
GUARD_VOTE_EVERY_S = 0.5      # ... every 0.5 s
GUARD_VOTES = 3               # ... 3 successive winners within one frame confirm it
GUARD_VOTE_CORR = 0.4         # ... each with at least this correlation
GUARD_SETTLE_FITS = 3
GUARD_LONG_S = 0.25          # longer events: the whole event is judged, not only its onset
GUARD_CONTAM_MAX = 0.6       # ... rejected when playback explains this share of its energy
GUARD_TRIM_S = 0.15          # ... trailing playback-only stretch longer than this is cut off        # uncalibrated: fits on a confirmed delay before it is trusted

# deterministic random numbers: a pure function of integer keys (splitmix64),
# so a decision never depends on the audio block size or on thread timing
_M64 = (1 << 64) - 1
T_GEN, T_RED, T_MUT, T_VEL, T_HUM, T_SEL, T_TIMB, T_THIN, T_SEED, T_CTX, T_PLAY, T_SCALE, \
    T_ROUTE = range(101, 114)


def _mix64(z):
    z = (z + 0x9E3779B97F4A7C15) & _M64
    z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & _M64
    z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & _M64
    return z ^ (z >> 31)


def urand(*keys):
    """uniform [0, 1) from integer keys"""
    h = 0x51ED2701
    for k in keys:
        h = _mix64(h ^ (int(k) & _M64))
    return (h >> 11) / 9007199254740992.0


class Stream:
    """successive deterministic uniforms for one decision (Groove Creator's
    randomUniform calls, in their original order)"""

    def __init__(self, *keys):
        self.keys, self.i = keys, 0

    def __call__(self):
        self.i += 1
        return urand(*(self.keys + (self.i,)))


# ============================================================
# small helpers (same conventions as bolero_delay.py)
# ============================================================
def clamp(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def fnum(x, nd=3):
    if x is None or (isinstance(x, float) and (math.isnan(x) or math.isinf(x))):
        return "nan"
    return ("%." + str(nd) + "f") % x


def db(v, floor=-120.0):
    return max(floor, 20 * math.log10(max(float(v), 1e-12)))


def clean_value(v):
    return str(v).replace("\r", " ").replace("\n", " ")


def write_kv_atomic(path, pairs):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        for k, v in pairs:
            fh.write("%s=%s\n" % (k, clean_value(v)))
        fh.write("end=1\n")
    os.replace(tmp, path)


def write_kv_retry(path, pairs, tries=50):
    for _ in range(tries):
        try:
            write_kv_atomic(path, pairs)
            return True
        except OSError:
            time.sleep(0.02)
    try:
        os.remove(path + ".tmp")
    except OSError:
        pass
    return False


def write_text_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    os.replace(tmp, path)


def read_kv(path):
    out = {}
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if "=" in line:
                    k, v = line.rstrip("\r\n").split("=", 1)
                    out[k] = v
    except OSError:
        pass
    return out


def read_args_file(path):
    """Arguments written by Praat, one per line, closed by "#end"."""
    with open(path, "rb") as fh:
        raw = fh.read()
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        text = raw.decode("utf-16")
    elif raw.startswith(b"\xef\xbb\xbf"):
        text = raw[3:].decode("utf-8")
    else:
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            text = raw.decode("latin-1")
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    if "#end" not in lines:
        raise ValueError("argument file is incomplete (no #end line): %s" % path)
    lines = lines[:lines.index("#end")]
    return [l for l in lines if not l.startswith("#")]


def import_dsp():
    import numpy as np
    import scipy.signal                     # noqa: F401
    import scipy.ndimage                    # noqa: F401
    return np


def np_copy(x):
    import numpy as np
    return np.array(x, dtype=np.float64)


def raised_cosine(n, rising=True):
    import numpy as np
    if n <= 0:
        return np.zeros(0, np.float32)
    w = 0.5 - 0.5 * np.cos(np.pi * (np.arange(n) + 0.5) / n)
    return (w if rising else w[::-1]).astype(np.float32)


class Ring:
    """Mono float32 history with the wall-clock time of its newest sample
    (copied from bolero_delay.py: the output reference of the guard)."""

    def __init__(self, sr, seconds):
        import numpy as np
        self.np = np
        self.sr = sr
        self.n = int(sr * seconds)
        self.buf = np.zeros(self.n, np.float32)
        self.w = 0
        self.t_last = None
        self.lock = threading.Lock()

    def append(self, mono, t_end):
        m = len(mono)
        with self.lock:
            if m >= self.n:
                mono, m = mono[-self.n:], self.n
            i = self.w % self.n
            k = min(m, self.n - i)
            self.buf[i:i + k] = mono[:k]
            if m > k:
                self.buf[:m - k] = mono[k:]
            self.w += m
            self.t_last = t_end

    def segment(self, t_end, dur):
        np = self.np
        L = int(round(dur * self.sr))
        out = np.zeros(max(L, 0), np.float32)
        with self.lock:
            if self.t_last is None or L <= 0:
                return out
            end = self.w - int(round((self.t_last - t_end) * self.sr))
            start = end - L
            lo, hi = max(start, self.w - self.n, 0), min(end, self.w)
            if hi > lo:
                idx = np.arange(lo, hi) % self.n
                out[lo - start:hi - start] = self.buf[idx]
        return out


# ============================================================
# EchoGate + calibration_burst: copied verbatim from bolero_delay.py v0.10
# (= audiotools_call_response.py v0.4.13).  Groove Memory Delay does NOT use
# Bolero's LeakProtect confirmation (5 strong / 12 weak frames = 50-120 ms of
# residual activity): it would suppress a 20 ms click.  TransientGuard below
# judges each detected ONSET against the gate's per-band leakage prediction.
# ============================================================
# ============================================================
# v0.4.13 ADAPTIVE ENVELOPE GATE  (speaker-aware phrase detection)
#   The microphone hears the performer AND the answers the engine plays.
#   The legacy guard looked for a delayed, scaled COPY of the output in the
#   input waveform; loudspeaker colouration, reverberation and clock drift
#   destroy that correlation.  This gate works on BAND-POWER ENVELOPES:
#     mic[b, t]  ~  gL[b] * L[b, t-d] + gR[b] * R[b, t-d] + gM[b] * Mid[b, t-d]
#                   + r1[b] * decay_40ms(L+R)[b, t-d] + r2[b] * decay_120ms(...)
#   (8 bands, 10 ms frames, 40 ms Hann windows; all coefficients >= 0).
#   - frequency-dependent attenuation: one coefficient set per band
#   - acoustic + device delay d: envelope cross-correlation (0-0.8 s)
#   - reverberant energy: the two decaying terms
#   - timing jitter / moderate drift: the reference is dilated by +-20 ms
#     for the gate, and d is re-estimated; the engine aligns input and
#     output by wall-clock time, so different device clocks cannot drift apart
#   - stereo: L, R and Mid (coherent sum of a panned mono voice)
#   What the detector receives is the level of the RESIDUAL: the input
#   minus GATE_MARGIN_DB x the predicted leakage, per band.  A performer
#   who adds energy that the playback does not explain (in ANY band) opens
#   the gate; playback alone does not.  Without playback the residual IS
#   the input (offset 0 dB): detection is exactly v0.4.12.
#   Adaptation never learns the performer as leakage by construction:
#   leakage is the LOWER envelope of the relation (playing only ADDS
#   energy), fitted by asymmetric least squares (expectile, non-negative),
#   only from frames with playback, rate-limited once the model is mature.
#   This is NOT echo cancellation: the recorded audio is never modified.
# ============================================================
GATE_BANDS_HZ = (60.0, 110.0, 160.0, 220.0, 280.0, 355.0, 450.0, 560.0, 710.0, 900.0, 1120.0,
                 1400.0, 1800.0, 2240.0, 2800.0, 3550.0, 4500.0, 5600.0, 7100.0, 9000.0,
                 11200.0, 16000.0)   # ~1/3 octave above 220 Hz (25 Hz bins below)
GATE_SMOOTH = 3                # frames of input averaged for the residual (30 ms)
GATE_WIN_HOPS = 4              # analysis window = 4 detector frames (40 ms)
GATE_MAX_DELAY_S = 0.8         # speaker -> microphone delay search (device latency included)
GATE_FIT_S = 10.0              # the model is fitted on the last 10 s
GATE_FIT_EVERY_S = 0.5
GATE_MARGIN_DB = 6.0           # residual = input - margin x predicted leakage
GATE_JITTER = 2                # frames (+-20 ms) of timing tolerance
GATE_TAUS_S = (0.04, 0.12)     # energy decay constants of the reverberant terms
GATE_W_POS = 0.15              # weight of frames ABOVE the prediction recorded inside a
                               #   phrase (the performer may be playing: lower envelope)
GATE_YOUNG_FRAMES = 100        # ... until 1 s of playback WITHOUT a phrase was seen; then
                               #   phrase frames are not used for the model at all
GATE_W_POS_IDLE = 0.7          # ... outside a phrase (no residual activity was detected)
GATE_TIE = 0.1                 # prior gL = gR (relative to the data term)
GATE_MID_RIDGE = 0.02          # prior: little coherent (Mid) leakage
GATE_RF0_DB = -6.0             # residual floor before it has been measured: leakage - 6 dB
GATE_RF_PCT = 97.0             # residual floor = this percentile of (residual - leakage)
GATE_HEADROOM_DB = 3.0         # a gesture's residual must stand this far above it
GATE_TRIM_LEAD_S = 0.4         # a phrase over playback: leading / trailing stretches
GATE_TRIM_TAIL_S = 0.6         #   without residual activity longer than this are cut
GATE_MATURE_FITS = 10          # after this many fits the model changes slowly
GATE_RISE_DB = 1.0             # ... at most +1 dB per fit (2 dB / s)
GATE_RELEASE_DB_S = 150.0     # v0.6: predicted leakage falls at most 1.5 dB / 10 ms
GATE_CAL_FLOOR_DB = 6.0      # v0.6: prediction never below calibration - 6 dB
GATE_FALL_DB = 3.0             # ... at most -3 dB per fit
GATE_MIN_FIT_FRAMES = 40
GATE_TAIL_S = 1.0              # playback counts as present this long after it stops
GATE_NOVEL_RUN = 3             # residual frames in a row that count as activity
GATE_NOVEL_MIN_S = 0.12        # a phrase with less residual activity is playback only
GATE_PLAY_SHARE = 0.25         # ... if playback was present in this share of it
GATE_SPARSE = 0.2              # ... or the activity fills less than this of its own span,
GATE_SPARSE_MIN_S = 0.4        #   or lasts less than this in all,
GATE_SPARSE_LEAK = 0.6         #   while this share of that span is predicted leakage
GATE_SPAN_LEAK = 0.85          # ... or this share of the energy around that activity is
                               #   predicted leakage (the gesture > 7.5 dB below the leakage)
GATE_W_POS_LOCAL = 0.3         # the phrase verdict's local model: lower envelope
GATE_LOCAL_MAX = 10.0          # ... no band more than 10 dB above the known strong bands
CONTAM_LIGHT = 0.10            # share of the phrase energy that is predicted leakage
CONTAM_FOLLOW = 0.25           # above: not counted by the live-level follower
CONTAM_HEAVY = 0.50            # above: not stored in Corpus A / influence history


class EchoGate:
    """Multiband envelope predictor of speaker leakage + residual gate.
    Fed once per detector frame with the microphone block and the two
    output-channel blocks of the SAME wall-clock interval.  Owned by the
    detect thread; the status writer reads plain attributes."""

    def __init__(self, sr, hop, max_phrase_s=12.0, margin_db=GATE_MARGIN_DB):
        import numpy as np
        self.np = np
        self.sr, self.hop = int(sr), int(hop)
        self.hop_s = self.hop / float(sr)
        self.N = GATE_WIN_HOPS * self.hop
        self.win = np.hanning(self.N)
        fq = np.fft.rfftfreq(self.N, 1.0 / sr)
        top = min(GATE_BANDS_HZ[-1], 0.5 * sr)
        self.edges = [f for f in GATE_BANDS_HZ[:-1] if f < 0.8 * top] + [top]
        self.idx = np.searchsorted(fq, self.edges[:-1])
        self.hi = int(np.searchsorted(fq, self.edges[-1]))
        self.B = len(self.edges) - 1
        self.norm = 2.0 / (self.N * float(np.sum(self.win ** 2)))
        self.beta = 10 ** (margin_db / 10.0)
        self.J = GATE_JITTER
        self.Dmax = int(round(GATE_MAX_DELAY_S / self.hop_s))
        self.fit_n = int(round(GATE_FIT_S / self.hop_s))
        self.fit_every = max(1, int(round(GATE_FIT_EVERY_S / self.hop_s)))
        self.H = int(round((max(GATE_FIT_S, max_phrase_s) + 10.0) / self.hop_s))
        self.M, self.RL, self.RR, self.RM, self.E1, self.E2 = (
            np.zeros((2 * self.H, self.B)) for _ in range(6))
        self.LV = np.full(2 * self.H, -200.0)
        self.PH = np.zeros(2 * self.H, bool)       # frame recorded inside a phrase
        self.REL = np.full(2 * self.H, np.nan)     # residual - predicted leakage (dB)
        self.rel_hist = collections.deque(maxlen=3000)   # ... of playback-only frames
        self.rf = GATE_RF0_DB                      # residual floor rel. to the leakage
        self.lift = -200.0
        self.p = self.H
        self.frames = 0
        self.wm, self.wl, self.wr = (np.zeros(self.N) for _ in range(3))
        self.ak = [1.0 - math.exp(-self.hop_s / t) for t in GATE_TAUS_S]
        self.e1, self.e2 = np.zeros(self.B), np.zeros(self.B)
        self.ref_idle = 10 ** 9
        self.d, self.d_cand, self.d_corr = None, None, 0.0
        self._corr_at_d = 0.0
        self.g = np.zeros((self.B, 5))
        self.learned = False
        self.calibrated = False
        self.band_seen = np.zeros(self.B, bool)
        self.g_cal = None
        self.cal_floor = 10 ** (-GATE_CAL_FLOOR_DB / 10.0)
        self.ph = None
        self.pred_db = -200.0
        self.rel_k = 10 ** (-GATE_RELEASE_DB_S * self.hop_s / 10.0)
        self.n_idle = 0                # frames of playback seen outside phrases
        self.nb = np.zeros(self.B)
        self.nb_set = False
        self.fits = 0
        self.since_fit = 0
        self.coupling_db = None
        self.playing = False
        self.frozen = False            # the detector is inside a phrase: do not adapt
        self.raw_db, self.leak_db, self.resid_db, self.frac = -200.0, -200.0, -200.0, 1.0

    # ---------------- analysis ----------------
    def _bands(self, x):
        np = self.np
        X = np.fft.rfft(x * self.win)
        return np.add.reduceat((X.real ** 2 + X.imag ** 2)[:self.hi], self.idx) * self.norm, X

    def feed(self, mic, rl, rr, quiet=False, in_phrase=False):
        """One frame.  Returns (offset_db <= 0, playback_present): the
        detector adds the offset to the frame level (= level of the
        residual) and holds its noise floor while playback is present."""
        np = self.np
        h = self.hop
        self.frozen = bool(in_phrase)
        mic = np.asarray(mic, np.float64)
        rl = np.asarray(rl, np.float64)
        rr = np.asarray(rr, np.float64)
        raw = 20 * math.log10(math.sqrt(float(np.mean(mic * mic)) + 1e-20) + 1e-12)
        ref_on = len(rl) == h and len(rr) == h and \
            max(float(np.max(np.abs(rl))), float(np.max(np.abs(rr)))) > 1e-6
        self.ref_idle = 0 if ref_on else self.ref_idle + 1
        for w, x in ((self.wm, mic), (self.wl, rl), (self.wr, rr)):
            w[:-h] = w[h:].copy()
            w[-h:] = x if len(x) == h else 0.0
        M, _ = self._bands(self.wm)
        if self.ref_idle <= GATE_WIN_HOPS:
            RL, XL = self._bands(self.wl)
            RR, XR = self._bands(self.wr)
            Xm = 0.5 * (XL + XR)
            RM = np.add.reduceat((Xm.real ** 2 + Xm.imag ** 2)[:self.hi], self.idx) * self.norm
            s = RL + RR
        else:
            RL = RR = RM = s = np.zeros(self.B)
        self.e1 += self.ak[0] * (s - self.e1)
        self.e2 += self.ak[1] * (s - self.e2)
        if self.ref_idle > 500:
            self.e1[:] = 0.0
            self.e2[:] = 0.0
        p = self.p
        self.M[p], self.RL[p], self.RR[p], self.RM[p] = M, RL, RR, RM
        self.E1[p], self.E2[p], self.LV[p] = self.e1, self.e2, raw
        self.PH[p] = self.frozen
        self.p += 1
        if self.p == 2 * self.H:
            for a in (self.M, self.RL, self.RR, self.RM, self.E1, self.E2, self.LV, self.PH,
                      self.REL):
                a[:self.H] = a[self.H:]
            self.p = self.H
        self.frames += 1
        tail = (self.d if self.d is not None else self.Dmax) + int(GATE_TAIL_S / self.hop_s)
        self.playing = self.ref_idle < tail
        if not self.playing:
            self.ph = None
        if quiet and not self.playing:
            if not self.nb_set:
                self.nb[:] = M
                self.nb_set = True
            else:
                # v0.6: in dB, rising by at most 0.05 dB per frame.  A 10 ms
                # frame can be quiet while the 40 ms band window still holds
                # the end of a word: the linear update let one such frame
                # lift the noise estimate by 30 dB (and the leakage that
                # followed was then taken as "below the noise")
                dd = 10 * np.log10(np.maximum(M, 1e-30) / np.maximum(self.nb, 1e-30))
                step = np.where(dd < 0, 0.2 * dd, np.minimum(0.02 * dd, 0.05))
                self.nb *= 10 ** (step / 10.0)
        frac, leak = 1.0, 0.0
        if self.playing and self.learned:
            pred = self._pred_now()
            # v0.6 release: the room keeps sounding after the loudspeakers
            # stop - the predicted leakage decays no faster than
            # GATE_RELEASE_DB_S (the residual of a note's end is not "new")
            if self.ph is not None:
                pred = np.maximum(pred, self.ph * self.rel_k)
            self.ph = pred
            Ms = self.M[self.p - GATE_SMOOTH:self.p].mean(axis=0)
            # the leakage in a band cannot exceed what the microphone hears there
            leak = float(np.minimum(pred, Ms).sum())
            self.pred_db = 10 * math.log10(float(pred.sum()) + 1e-20)
            tot = float(Ms.sum())
            if tot > 1e-30:
                frac = min(1.0, float(np.maximum(Ms - self.beta * pred, 0.0).sum()) / tot)
        off = 10 * math.log10(max(frac, 1e-20))
        self.raw_db, self.frac = raw, frac
        self.leak_db = 10 * math.log10(leak + 1e-20)
        self.resid_db = max(raw + off, -200.0)
        # RESIDUAL FLOOR: what the model leaves over when only playback
        # sounds (measured outside phrases and on phrases judged playback
        # only).  A gesture must stand above it - the gate is exactly as
        # sensitive as the prediction is good in this room, for this material.
        self.REL[p] = np.nan
        self.lift = -200.0
        if leak > 4.0 * max(float(self.nb.sum()), 1e-12):
            rel = self.resid_db - self.leak_db
            self.REL[p] = rel
            if not self.frozen:
                self.rel_hist.append(rel)
                self.n_idle += 1
            self.lift = self.leak_db + self.rf + GATE_HEADROOM_DB
        if self.playing:
            self.since_fit += 1
            if self.since_fit >= self.fit_every and not (self.frozen and self.learned):
                # the model is not adapted while a phrase is being recorded
                # (the performer is probably playing); it is refitted, with
                # that phrase in view, when the phrase is judged
                self.fit()
        return off, self.playing, self.lift

    def young(self):
        """True until the model has seen 1 s of playback outside any phrase
        (or in a phrase judged playback-only)."""
        return self.n_idle < GATE_YOUNG_FRAMES

    def _update_rf(self):
        if len(self.rel_hist) >= 50:
            self.rf = clamp(float(self.np.percentile(self.rel_hist, GATE_RF_PCT)), -20.0, 0.0)

    def _pred_now(self):
        c = self.p - 1 - self.d
        J = self.J
        RL = self.RL[c - J:c + J + 1].max(axis=0)
        RR = self.RR[c - J:c + J + 1].max(axis=0)
        RM = self.RM[c - J:c + J + 1].max(axis=0)

        def pred(g):
            return (g[:, 0] * RL + g[:, 1] * RR + g[:, 2] * RM +
                    g[:, 3] * self.E1[c] + g[:, 4] * self.E2[c])
        p = pred(self.g)
        if self.g_cal is not None:
            # v0.6: the calibrated room is a floor for the prediction (frame
            # by frame, band by band).  Material that rarely excites a band
            # (a sung line) lets the adaptive fit drop that band's gains -
            # above all its reverberant terms - and the leakage of the
            # next note there would pass as new material.
            p = self.np.maximum(p, self.cal_floor * pred(self.g_cal))
        return p

    def _feat(self, lo, hi, mode):
        """(n, B, 5) features of frames [lo, hi): the delayed reference,
        dilated (mode 'max', the gate) or smoothed (mode 'mean', the fit)
        over +-GATE_JITTER frames, and the two decaying terms."""
        np = self.np
        from scipy.ndimage import maximum_filter1d, uniform_filter1d
        f = maximum_filter1d if mode == "max" else uniform_filter1d
        d, J = self.d, self.J
        out = np.empty((hi - lo, self.B, 5))
        for k, R in enumerate((self.RL, self.RR, self.RM)):
            out[:, :, k] = f(R[lo - d - J:hi - d + J], size=2 * J + 1, axis=0,
                             mode="nearest")[J:-J]
        out[:, :, 3] = self.E1[lo - d:hi - d]
        out[:, :, 4] = self.E2[lo - d:hi - d]
        return out

    # ---------------- adaptation ----------------
    def _delay(self, lo, hi):
        """Speaker -> microphone delay in frames: cross-correlation of the
        ONSET functions (positive changes of the band amplitude envelopes;
        reverberation smears a level, not the moment it rises), weighted by
        the input's band energy.  Returns (lag, correlation at that lag)."""
        np = self.np
        D = self.Dmax
        A = np.sqrt(self.RL[lo - D - 1:hi] + self.RR[lo - D - 1:hi])
        A = np.maximum(np.diff(A, axis=0), 0.0)
        Mx = np.sqrt(np.maximum(self.M[lo - 1:hi] - self.nb, 0.0))
        Mx = np.maximum(np.diff(Mx, axis=0), 0.0)
        n = hi - lo
        Mc = Mx - Mx.mean(axis=0)
        em = (Mc * Mc).sum(axis=0)
        if float(em.sum()) <= 1e-30:
            return None, 0.0
        w = em / em.sum()
        corr = np.zeros(D + 1)
        for lag in range(D + 1):
            S = A[D - lag:D - lag + n]
            Sc = S - S.mean(axis=0)
            den = np.sqrt((Sc * Sc).sum(axis=0) * em) + 1e-30
            corr[lag] = float((w * (Sc * Mc).sum(axis=0) / den).sum())
        b = int(np.argmax(corr))
        self._corr_at_d = float(corr[self.d]) if self.d is not None and self.d <= D else 0.0
        return b, float(corr[b])

    def fit(self, calibration=False, frames=None):
        """Refit the leakage model on the recent frames with playback."""
        np = self.np
        from scipy.optimize import nnls
        from scipy.ndimage import uniform_filter1d
        self.since_fit = 0
        J = self.J
        k = min(self.frames - J, frames or self.fit_n, self.H - self.Dmax - 4 * J - 4)
        lo, hi = self.p - k - J, self.p - J
        if k < GATE_MIN_FIT_FRAMES or float(self.E2[lo - self.Dmax:hi].sum()) <= 0.0:
            return False
        cand, c = self._delay(lo, hi)
        self.d_corr = c
        if cand is not None and (c >= 0.35 or (self.d is None and c >= 0.2)
                                 or (calibration and c >= 0.2)):
            cand = max(J, cand)
            if self.d is None or calibration:
                self.d = cand
            elif abs(cand - self.d) >= 2 and self.d_cand is not None \
                    and abs(cand - self.d_cand) <= 1 and c >= 0.5 \
                    and c - self._corr_at_d >= 0.15:
                # a changed delay: seen twice, clearly, and clearly better
                # than the current one (a held tone has no onsets to go by)
                self.d = cand
            self.d_cand = cand
        if self.d is None:
            return False
        F = self._feat(lo, hi, "mean")
        Y = np.maximum(uniform_filter1d(self.M[lo - J:hi + J], size=2 * J + 1, axis=0,
                                        mode="nearest")[J:-J] - self.nb, 0.0)
        act = F.sum(axis=(1, 2))
        sel = act > max(1e-11, 1e-4 * float(act.max()))
        if int(sel.sum()) < GATE_MIN_FIT_FRAMES:
            return False
        # frames recorded inside a phrase: while the model is young they are
        # fitted as a lower envelope (the first answer IS a phrase); later
        # they are NOT used at all - the performer may be in them, and a
        # lower envelope of fluctuating leakage would drag the model down.
        # The model then learns from playback heard outside phrases and
        # from phrases judged playback-only (which count as idle).
        if not self.young() and not calibration:
            sel &= ~self.PH[lo:hi]
            if int(sel.sum()) < GATE_MIN_FIT_FRAMES:
                return False
        Fs, Ys = F[sel], Y[sel]
        wpos = np.where(self.PH[lo:hi][sel], GATE_W_POS, GATE_W_POS_IDLE)
        if calibration:
            wpos = np.full(len(Fs), GATE_W_POS_IDLE)
        g_new, fitted = self._solve(Fs, Ys, wpos, self.g if self.learned else None, True)
        # bands without playback in this window keep what they had; bands
        # never seen take the median of the known ones (a typical gain), so
        # the first sound with energy there is neither ignored nor inflated
        keep = ~fitted & self.band_seen
        g_new[keep] = self.g[keep]
        self.band_seen |= fitted
        if self.band_seen.any() and not self.band_seen.all():
            g_new[~self.band_seen] = np.median(g_new[self.band_seen], axis=0)
        pn = np.einsum("tbk,bk->b", Fs, g_new) / len(Fs)
        if self.learned and not calibration and self.fits >= GATE_MATURE_FITS:
            # a mature model moves slowly: the room does not change in half a
            # second, a performer playing along with the answer does
            po = np.einsum("tbk,bk->b", Fs, self.g) / len(Fs)
            for b in range(self.B):
                if fitted[b] and po[b] > 1e-30 and pn[b] > 1e-30:
                    r = pn[b] / po[b]
                    lim = clamp(r, 10 ** (-GATE_FALL_DB / 10.0), 10 ** (GATE_RISE_DB / 10.0))
                    g_new[b] *= lim / r
                    pn[b] *= lim / r
        if self.g_cal is not None and not calibration:
            # a calibrated model is trusted: later fits may not predict more
            # than +3 dB above what the calibration sound measured
            pc = np.einsum("tbk,bk->b", Fs, self.g_cal) / len(Fs)
            for b in range(self.B):
                if fitted[b] and pc[b] > 1e-30 and pn[b] > 2.0 * pc[b]:
                    g_new[b] *= 2.0 * pc[b] / pn[b]
        self.g = g_new
        self.learned = True
        self.fits += 1
        self._update_rf()
        # broadband coupling = leakage power / output power for a white,
        # uncorrelated stereo reference (independent of what was played)
        gm = float(np.median((0.5 * (g_new[:, 0] + g_new[:, 1]) + 0.25 * g_new[:, 2] +
                              g_new[:, 3] + g_new[:, 4])[self.band_seen]))
        if gm > 1e-30:
            self.coupling_db = 10 * math.log10(gm)
        return True

    def _solve(self, Fs, Ys, wpos, g0, strict):
        """Per band: non-negative, asymmetric least squares of the input
        band power Ys (n, B) on the reference features Fs (n, B, 5).
        wpos = weight of frames ABOVE the fit (scalar or (n,)); g0 = a model
        to start the weights from.  strict = the rules of the session model:
        a band counts as fitted only where the playback had real energy
        (within 20 dB of its strongest band - the skirts of a tone in the
        neighbouring bands say nothing) and its leakage rose 6 dB above the
        microphone noise (otherwise its gain is UNKNOWN, not zero).
        Returns (g (B, 5), fitted (B,) bool)."""
        np = self.np
        from scipy.optimize import nnls
        g_new = np.zeros((self.B, 5))
        fitted = np.zeros(self.B, bool)
        wpos = np.broadcast_to(np.asarray(wpos, float), (len(Fs),))
        bref = np.sqrt(np.mean(Fs[:, :, 3] ** 2, axis=0))
        bmin = (1e-2 if strict else 1e-3) * float(bref.max())
        for b in range(self.B):
            A, y = Fs[:, b, :], Ys[:, b]
            sc = np.sqrt(np.mean(A * A, axis=0))
            ok = sc > 1e-30
            if bref[b] <= bmin or not ok.any():
                continue
            if strict and float(np.percentile(y, 95)) <= 3.0 * float(self.nb[b]):
                continue
            fitted[b] = True
            if float(y.max()) <= 0.0:
                continue
            An = A[:, ok] / sc[ok]
            w = np.ones(len(y))
            if g0 is not None:
                w = np.where(y - A @ g0[b] > 0, wpos, 1.0)
            # PRIOR for what the data cannot tell: one voice at one pan
            # position makes L, R and Mid proportional - then both speakers
            # are assumed to leak alike (gL = gR) and incoherently (little
            # Mid), so the model also holds for the next voice elsewhere in
            # the stereo image.  Weak: independent L / R material overrides it.
            idx = np.cumsum(ok) - 1
            reg = []
            if ok[0] and ok[1]:
                s0 = 0.5 * (sc[0] + sc[1])
                r = np.zeros(int(ok.sum()))
                r[idx[0]], r[idx[1]] = s0 / sc[0], -s0 / sc[1]
                reg.append(r * math.sqrt(GATE_TIE * len(y)))
            if ok[2]:
                r = np.zeros(int(ok.sum()))
                r[idx[2]] = math.sqrt(GATE_MID_RIDGE * len(y))
                reg.append(r)
            R = np.array(reg) if reg else np.zeros((0, int(ok.sum())))
            x = np.zeros(int(ok.sum()))
            for _ in range(4):
                sw = np.sqrt(w)
                x, _r = nnls(np.vstack([An * sw[:, None], R]),
                             np.concatenate([y * sw, np.zeros(len(R))]))
                w = np.where(y - An @ x > 0, wpos, 1.0)
            g_new[b, ok] = x / sc[ok]
        return g_new, fitted

    def calibrate(self, frames):
        """Fit from the calibration sound (nothing else was playing)."""
        ok = self.fit(calibration=True, frames=frames)
        self.calibrated = bool(ok)
        if ok:
            self.n_idle = max(self.n_idle, GATE_YOUNG_FRAMES)
            self.g_cal = self.g.copy()
            self.fits = max(self.fits, GATE_MATURE_FITS)   # trusted from the start
        return ok

    def state(self, in_phrase=False):
        if not self.playing:
            return "idle (no playback)"
        if not self.learned:
            return "learning"
        if in_phrase or self.frac >= 0.5:
            return "open (residual activity)"
        return "holding (playback explained)"




def calibration_burst(sr, level=0.3, seed=20413):
    """v0.4.13 optional start-up calibration sound, (n, 2) float32, 1.35 s:
    0.6 s of pulsed pink noise from the LEFT channel, 0.15 s pause, 0.6 s
    from the RIGHT.  Irregular pulses give the delay; the two halves give
    each speaker's own path."""
    import numpy as np
    rng = np.random.default_rng(seed)
    part, gap = int(0.6 * sr), int(0.15 * sr)

    def noise(n):
        X = np.fft.rfft(rng.standard_normal(n))
        f = np.fft.rfftfreq(n, 1.0 / sr)
        X[(f < 60) | (f > min(16000.0, 0.45 * sr))] = 0
        X[1:] /= np.sqrt(np.maximum(f[1:], 60.0))
        x = np.fft.irfft(X, n)
        return x / np.max(np.abs(x))

    def pulses(n, pattern):
        env = np.zeros(n)
        pos, k = 0, 0
        e = int(0.004 * sr)
        while pos < n:
            on, off = pattern[k % len(pattern)]
            a, b = pos, min(n, pos + int(on * sr))
            if b - a > 2 * e:
                env[a:b] = 1.0
                env[a:a + e] = raised_cosine(e, True)
                env[b - e:b] = raised_cosine(e, False)
            pos = b + int(off * sr)
            k += 1
        return env
    out = np.zeros((2 * part + gap, 2), np.float32)
    out[:part, 0] = level * noise(part) * pulses(part, [(0.07, 0.03), (0.05, 0.04), (0.09, 0.03),
                                                        (0.06, 0.05), (0.08, 0.04)])
    out[part + gap:, 1] = level * noise(part) * pulses(part, [(0.06, 0.04), (0.09, 0.03),
                                                              (0.05, 0.05), (0.08, 0.03),
                                                              (0.07, 0.04)])
    return out


# ============================================================
# TRANSIENT GUARD (live leakage protection for event detection)
#   The microphone hears the performer AND the groove the engine plays.
#   Bolero records a continuous stream and protects the RECORDING frame by
#   frame, confirming activity over 50-120 ms - a 20 ms click would never
#   be confirmed.  Here memory is made of discrete events, so the decision
#   is taken per ONSET, from the same EchoGate model (multiband envelope
#   prediction of what the loudspeakers explain at the microphone, fitted
#   on the ACTUAL output signal, its delay, colour and reverberant tail):
#     for the onset frames f0 .. f0+3 (40 ms) and every band b:
#       residual_b(f) = max(0, mic_b(f) - margin x predicted_leak_b(f))
#       share = sum_b residual_b / sum_b mic_b   (largest over the frames)
#     performer      no playback heard, or share >= GUARD_FRAC (most of the
#                    onset's energy is NOT explained by the loudspeakers)
#     leakage        playback present and the rise is explained by it
#     learning       playback present but the model is not yet trusted: no
#                    calibration sound and no delay confirmed by repeated
#                    short-window votes (see _delay_vote: a groove is
#                    periodic, so its delay estimate can alias by whole
#                    steps) - rejected, counted, reported
#   A gesture played over the groove adds energy the prediction does not
#   explain, so it is accepted (double-talk).  The event's samples are cut
#   from the RAW input ring - the 40 ms the decision waits never shortens
#   the attack (pre-onset buffer).  Nothing is filtered: this is NOT
#   acoustic echo cancellation; a performer event recorded during playback
#   contains whatever leakage sounded under it.
# ============================================================
class TransientGuard:
    def __init__(self, sr, np):
        self.np, self.sr = np, int(sr)
        self.hop = max(1, int(round(0.01 * sr)))
        self.hop_s = self.hop / float(sr)
        self.gate = EchoGate(sr, self.hop, max_phrase_s=4.0, margin_db=GUARD_MARGIN_DB)
        self.beta = 10 ** (GUARD_MARGIN_DB / 10.0)
        self.ref_l = Ring(sr, 6.0)
        self.ref_r = Ring(sr, 6.0)
        self.pend = np.zeros(0)
        self.frames = 0
        self.hist = collections.deque(maxlen=1200)      # 12 s of frames (v0.2: long events)
        self.hang = 0
        self.base = 0                  # guard sample index of detector sample 0
        self.n_perf = self.n_over = self.n_leak = self.n_learn = 0
        self.floor = None
        self.votes = collections.deque(maxlen=GUARD_VOTES)
        self.delay_ok = False          # a delay confirmed by GUARD_VOTES short-window votes
        self.n_redelay = 0
        self.n_trim = 0

    def consumed(self):
        return self.frames * self.hop + len(self.pend)

    def start_recording(self):
        """detector sample 0 = the next microphone sample"""
        self.base = self.consumed()
        self.n_perf = self.n_over = self.n_leak = self.n_learn = 0

    def push_out(self, y, t_end):
        """what the loudspeakers just played (n, 2), last sample at t_end"""
        self.ref_l.append(self.np.asarray(y[:, 0], self.np.float32), t_end)
        self.ref_r.append(self.np.asarray(y[:, 1], self.np.float32), t_end)

    def trusted(self):
        """calibrated, or a confirmed delay and a model refitted on it for
        GUARD_SETTLE_FITS fits (about 5 s of playback)"""
        g = self.gate
        return g.learned and (g.calibrated or (self.delay_ok and g.fits >= GUARD_SETTLE_FITS))

    def _delay_vote(self):
        """A groove is PERIODIC: the gate's onset cross-correlation over 10 s
        has peaks at the true delay and at the delay + whole steps, and its
        first estimate (taken after ~1 s, often while the performer plays)
        is kept unless a later one is 'clearly better' over the same 10 s.
        Here the correlation is also taken over the last 3 s every 0.5 s;
        GUARD_VOTES successive winners within one frame of each other, each
        with correlation >= GUARD_VOTE_CORR, confirm a delay (and replace
        the gate's when it differs by 2 frames or more - the model is then
        refitted from scratch).  Until a delay is confirmed or calibrated,
        onsets heard during playback are not trusted ('learning')."""
        gt = self.gate
        n = int(round(GUARD_VOTE_S / self.hop_s))
        if gt.frames < n + gt.Dmax + 8 or not gt.playing:
            return
        cand, c = gt._delay(gt.p - n - gt.J, gt.p - gt.J)
        if cand is None or c < GUARD_VOTE_CORR:
            return
        self.votes.append(max(gt.J, cand))
        if len(self.votes) == GUARD_VOTES and max(self.votes) - min(self.votes) <= 1:
            lag = sorted(self.votes)[GUARD_VOTES // 2]
            if gt.d is None or abs(gt.d - lag) >= 2:
                gt.d = lag
                gt.d_cand = lag
                gt.fits = 0                       # re-learn the gains for this delay
                gt.learned = False
                gt.fit()
                self.n_redelay += 1
            self.delay_ok = True

    def process(self, x, t_end):
        np = self.np
        h = self.hop
        buf = np.concatenate([self.pend, np.asarray(x, np.float64)])
        nfr = len(buf) // h
        gt = self.gate
        every = max(1, int(round(GUARD_VOTE_EVERY_S / self.hop_s)))
        for j in range(nfr):
            fr = buf[j * h:(j + 1) * h]
            tf = t_end - (len(buf) - (j + 1) * h) / float(self.sr)
            rl = self.ref_l.segment(tf, self.hop_s)
            rr = self.ref_r.segment(tf, self.hop_s)
            raw = 20 * math.log10(math.sqrt(float(np.mean(fr * fr)) + 1e-20) + 1e-12)
            if self.floor is None or raw < self.floor:
                self.floor = raw
            else:
                self.floor += 0.02
            quiet = raw < self.floor + 6.0
            _off, playing, _lift = gt.feed(fr, rl, rr, quiet=quiet, in_phrase=self.hang > 0)
            pred = gt.ph.copy() if (playing and gt.learned and gt.ph is not None) else None
            M = gt.M[gt.p - 1].copy()
            if pred is not None and gt.frac >= GUARD_FRAC:
                # unexplained energy: do not let the model learn the performer
                self.hang = max(self.hang, int(round(GUARD_HANG_S / self.hop_s)))
            else:
                self.hang = max(0, self.hang - 1)
            self.hist.append((self.frames, M, pred, playing))
            self.frames += 1
            if self.frames % every == 0 and not gt.calibrated:
                self._delay_vote()
        self.pend = buf[nfr * h:]

    def ready(self, onset):
        """True once the frames the verdict needs have been heard"""
        f0 = (self.base + int(onset)) // self.hop
        return self.frames > f0 + GUARD_FRAMES

    def verdict(self, onset):
        """(is_performer, reason, unexplained share) for an onset at
        detector sample `onset`; call only when ready().  The share is the
        part of the microphone's band energy that the predicted leakage
        (x margin) does not explain, at its largest over the frame before
        the onset and the GUARD_FRAMES from it."""
        f0 = (self.base + int(onset)) // self.hop
        first = self.frames - len(self.hist)
        rows = [self.hist[f - first] for f in range(f0 - 1, f0 + GUARD_FRAMES)
                if 0 <= f - first < len(self.hist)]
        if not rows or not any(r[3] for r in rows):
            self.n_perf += 1
            return True, "performer (no playback)", float("nan")
        if not self.trusted() or any(r[2] is None for r in rows if r[3]):
            self.n_learn += 1
            return False, "protection learning", float("nan")
        np = self.np
        share = 0.0
        for (_f, M, pred, playing) in rows:
            p = pred if (playing and pred is not None) else np.zeros_like(M)
            tot = float(M.sum())
            if tot > 0:
                share = max(share, float(np.maximum(M - self.beta * p, 0.0).sum()) / tot)
        if share >= GUARD_FRAC:
            self.n_perf += 1
            self.n_over += 1
            return True, "performer (over playback)", share
        self.n_leak += 1
        return False, "leakage", share

    def ready_event(self, ev):
        f_end = (self.base + int(ev.end)) // self.hop
        return self.ready(ev.onset) and self.frames > f_end + 1

    def verdict_event(self, ev):
        """v0.2: a long event is not accepted on its first onset alone.
        -> (ok, reason, onset share, (contamination, trim_end or None) | None)
        contamination = the share of the event's microphone energy that the
        predicted leakage (x margin) explains, over the whole event; above
        GUARD_CONTAM_MAX the event is rejected.  A trailing stretch longer
        than GUARD_TRIM_S in which only playback is heard is cut off (the
        performer stopped; the loudspeakers went on).  Quiet internal
        passages are NOT removed: a frame without playback, or one the
        playback does not explain, counts as the performer's."""
        ok, why, share = self.verdict(ev.onset)
        if not ok or ev.end - ev.onset < GUARD_LONG_S * self.sr or not self.trusted():
            return ok, why, share, None
        np = self.np
        first = self.frames - len(self.hist)
        f0 = (self.base + int(ev.onset)) // self.hop
        f1 = (self.base + int(ev.end)) // self.hop
        etot = expl = 0.0
        last_perf = f0
        for f in range(f0, f1 + 1):
            if not 0 <= f - first < len(self.hist):
                continue
            _f, M, pred, playing = self.hist[f - first]
            tot = float(M.sum())
            ex = float(np.minimum(M, self.beta * pred).sum()) if (playing and pred is not None) else 0.0
            etot += tot
            expl += ex
            if tot <= 0 or ex < (1.0 - GUARD_FRAC) * tot:
                last_perf = f
        contam = expl / etot if etot > 0 else 0.0
        if contam >= GUARD_CONTAM_MAX:
            self.n_leak += 1
            self.n_perf -= 1
            self.n_over = max(0, self.n_over - 1)
            return False, "long event contaminated by playback", share, (contam, None)
        trim = None
        cut = (last_perf + 1) * self.hop - self.base + int(0.08 * self.sr)
        if cut < ev.end - int(GUARD_TRIM_S * self.sr):
            trim = cut
            self.n_trim += 1
        return True, why + (" (trailing playback cut off)" if trim else ""), share, (contam, trim)

    def status(self):
        gt = self.gate
        st = gt.state(self.hang > 0) if self.trusted() or not gt.playing else "learning"
        return [("gate_mode", "adaptive"), ("gate_state", st),
                ("gate_coupling_db", "" if gt.coupling_db is None else fnum(gt.coupling_db, 1)),
                ("gate_delay_ms", "" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s)),
                ("gate_learned", int(self.trusted())), ("gate_calibrated", int(gt.calibrated)),
                ("gate_performer", self.n_perf), ("gate_over", self.n_over),
                ("gate_leak", self.n_leak), ("gate_learning", self.n_learn)]

    def summary(self):
        gt = self.gate
        return ("gate mode=adaptive trusted=%d calibrated=%d delay_ms=%s delay_reset=%d "
                "coupling_db=%s fits=%d performer=%d over_playback=%d leakage_rejected=%d "
                "learning_rejected=%d" % (
                    int(self.trusted()), int(gt.calibrated),
                    "none" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s), self.n_redelay,
                    "none" if gt.coupling_db is None else "%.1f" % gt.coupling_db, gt.fits,
                    self.n_perf, self.n_over, self.n_leak, self.n_learn))


# ============================================================
# Percussive Audio Groove Creator v0.5.1 - getHitType, ported line by
# line (same branches, thresholds and randomUniform call order).  Result:
# 0 none, 1 Bass (-> Low), 2 Hi-hat (-> High), 3 Snare (-> Mid).
# ============================================================
def get_hit_type(beat, sixteenth, pattern, density, rnd):
    result = 0
    probability = rnd()
    b4 = (beat - 1) % 4
    if pattern == 1:                                   # Standard 4/4
        if b4 == 0 and sixteenth == 1:
            result = 1
        elif b4 == 2 and sixteenth == 1:
            if probability < density:
                result = 1
        elif (b4 == 1 or b4 == 3) and sixteenth == 1:
            if probability < density + 0.2:
                result = 3
        elif sixteenth == 1 or sixteenth == 3:
            if probability < density * 0.8:
                result = 2
        elif probability < density * 0.3:
            result = 2
    elif pattern == 2:                                 # Syncopated Funk
        if b4 == 0 and sixteenth == 1:
            result = 1
        elif b4 == 1 and sixteenth == 4:
            if probability < density:
                result = 1
        elif b4 == 2 and sixteenth == 3:
            if probability < density:
                result = 1
        elif (b4 == 1 or b4 == 3) and sixteenth == 1:
            if probability < density + 0.2:
                result = 3
        elif probability < density * 0.9:
            result = 2
    elif pattern == 3:                                 # Breakbeat
        if b4 == 0 and sixteenth == 1:
            result = 1
        elif b4 == 0 and sixteenth == 3:
            if probability < density * 0.6:
                result = 1
        elif b4 == 2 and (sixteenth == 1 or sixteenth == 4):
            if probability < density:
                result = 1
        elif b4 == 1 and sixteenth == 1:
            result = 3
        elif b4 == 3 and (sixteenth == 1 or sixteenth == 3):
            if probability < density:
                result = 3
        elif probability < density * 0.7:
            result = 2
    elif pattern == 4:                                 # Half-time Feel
        if b4 == 0 and sixteenth == 1:
            result = 1
        elif b4 == 2 and sixteenth == 1:
            if probability < density:
                result = 3
        elif sixteenth == 1 or sixteenth == 3:
            if probability < density * 0.6:
                result = 2
    elif pattern == 5:                                 # Double-time Feel
        if sixteenth == 1 or sixteenth == 3:
            if probability < density:
                result = 1
            elif rnd() < density * 0.8:
                result = 2
        else:
            if probability < density * 0.8:
                result = 3
            elif rnd() < density * 0.8:
                result = 2
    elif pattern == 6:                                 # Sparse Minimal
        if b4 == 0 and sixteenth == 1:
            result = 1
        elif b4 == 2 and sixteenth == 1:
            if probability < 0.3:
                result = 1
        elif b4 == 1 and sixteenth == 1:
            if probability < density * 0.5:
                result = 3
        elif sixteenth == 3:
            if probability < density * 0.4:
                result = 2
    return result


def parse_ints(text, n=None, name="list"):
    vals = [v for v in str(text).replace(";", ",").replace(" ", ",").split(",") if v.strip()]
    try:
        out = [int(round(float(v))) for v in vals]
    except ValueError:
        raise ValueError("%s: '%s' is not a list of numbers" % (name, text))
    if n is not None and len(out) != n:
        raise ValueError("%s: %d value(s) given, %d needed" % (name, len(out), n))
    return out


# ============================================================
# configuration (the same object for render, serve and run)
# ============================================================
class Config:
    def __init__(self, a):
        g = lambda k, d: getattr(a, k, d)                       # noqa: E731
        self.tempo = float(g("tempo", 120.0))
        self.pattern = int(g("pattern", 1))
        self.bars = int(g("bars", 2))
        self.subdiv = int(g("subdiv", 4))
        self.rhythm_mode = g("rhythm_mode", "metric")
        self.poly_text = g("poly_cycles", "16,12,10")
        self.density = float(g("density", 60.0))
        self.swing = float(g("swing", 0.0))
        self.humanize_ms = float(g("humanize_ms", 0.0))
        self.accent = float(g("accent", 40.0))
        self.levelling = float(g("levelling", 80.0))
        self.stereo = int(g("stereo", 1))
        self.spread = float(g("spread", 70.0))
        self.fam_db = [float(g("low_db", 0.0)), float(g("mid_db", 0.0)), float(g("high_db", 0.0))]
        self.timbral = float(g("timbral", 50.0))
        self.rhythmic = float(g("rhythmic", 20.0))
        self.persistence = float(g("persistence", 60.0))
        self.memory_mode = g("memory_mode", "accumulation")
        self.capacity = int(g("capacity", 16))
        self.half_life = float(g("half_life", 20.0))
        self.onset_db = float(g("onset_db", -30.0))
        self.flux_db = float(g("flux_db", 3.0))
        self.min_ioi_ms = float(g("min_ioi_ms", 60.0))
        self.min_event_ms = float(g("min_event_ms", 30.0))
        self.max_event_ms = float(g("max_event_ms", 300.0))
        self.pre_ms = float(g("pre_ms", 10.0))
        self.event_ms = float(g("event_ms", 150.0))
        self.attack_ms = float(g("attack_ms", 2.0))
        self.release_ms = float(g("release_ms", 50.0))
        self.shape = float(g("shape", 1.2))
        self.classify = g("classify", "fixed")
        self.low_mid_hz = float(g("low_mid_hz", 250.0))
        self.mid_high_hz = float(g("mid_high_hz", 4000.0))
        self.wet_db = float(g("wet_db", 0.0))
        self.dry_db = float(g("dry_db", -100.0))
        seed = int(g("seed", 0))
        self.seed_given = seed
        self.seed = seed if seed != 0 else int(time.time() * 1000) % 2147483647 or 1
        self.out_mode = g("out_mode", "natural")
        self.out_s = float(g("out_s", 0.0))
        self.tail_s = float(g("tail_s", 0.0))
        # ---- v0.2 temporal scales (defaults = Percussive Groove = v0.1.0) ----
        self.preset = g("preset", "percussive")
        self.seg = g("seg", "transient")
        self.gap_ms = float(g("gap_ms", 0.0))
        self.play_mode = g("play_mode", "fixed")
        self.play_pct = float(g("play_pct", 100.0))
        self.play_min_ms = float(g("play_min_ms", 100.0))
        self.play_max_ms = float(g("play_max_ms", 600.0))
        self.overlap = g("overlap", "free")
        self.routing = g("routing", "strict")
        self.max_voices = int(g("max_voices", VOICE_MAX))
        self.context = float(g("context", 0.0))
        self.mem_mb = float(g("mem_mb", MEM_BUDGET_DEFAULT_MB))
        self.legacy_capture = int(g("legacy_capture", 1))
        self.save_mode = g("save_mode", "off")
        self.save_dir = g("save_dir", "")
        self.save_log = int(g("save_log", 1))
        self.limiter = int(g("limiter", 1))
        self.spb = self.subdiv
        if self.rhythm_mode == "polymetric":
            try:
                self.cycles = parse_ints(self.poly_text, 3, "Polymetric_cycles")
            except ValueError:
                self.cycles = [16, 12, 10]
        else:
            self.cycles = [self.bars * 4 * self.spb] * 3

    def errors(self):
        e = []
        if not 20.0 <= self.tempo <= 400.0:
            e.append("Tempo_BPM must lie between 20 and 400")
        if self.pattern not in range(1, 7):
            e.append("Beat_pattern must be 1 .. 6")
        if self.bars not in (1, 2, 4):
            e.append("Pattern_length must be 1, 2 or 4 bars")
        if self.subdiv not in (1, 2, 3, 4, 6):
            e.append("Subdivision must be 1, 2, 3, 4 or 6 steps per beat")
        if self.rhythm_mode not in RHYTHM_MODES:
            e.append("unknown rhythmic mode '%s'" % self.rhythm_mode)
        if self.memory_mode not in MEMORY_MODES:
            e.append("unknown memory mode '%s'" % self.memory_mode)
        if self.classify not in CLASS_MODES:
            e.append("unknown classification '%s'" % self.classify)
        if self.rhythm_mode == "polymetric":
            try:
                cyc = parse_ints(self.poly_text, 3, "Polymetric_cycles")
                if min(cyc) < 2 or max(cyc) > 128:
                    e.append("Polymetric_cycles: every cycle must have 2 .. 128 steps")
            except ValueError as ex:
                e.append(str(ex) + " (Low, Mid, High - e.g. 16, 12, 10)")
        for nm, v in (("Density_percent", self.density), ("Swing_percent", self.swing),
                      ("Accent_strength_percent", self.accent),
                      ("Event_levelling_percent", self.levelling),
                      ("Stereo_spread_percent", self.spread),
                      ("Timbral_evolution_percent", self.timbral),
                      ("Rhythmic_evolution_percent", self.rhythmic),
                      ("Persistence_percent", self.persistence)):
            if not 0.0 <= v <= 100.0:
                e.append("%s must lie between 0 and 100" % nm)
        if not 0.0 <= self.humanize_ms <= 30.0:
            e.append("Humanize_ms must lie between 0 and 30")
        if not 1 <= self.capacity <= 128:
            e.append("Memory_capacity must lie between 1 and 128 events per family")
        if self.half_life <= 0:
            e.append("Forgetting_half_life_s must be > 0")
        if self.onset_db > 0:
            e.append("Onset_threshold_dB is a level below the session peak: <= 0")
        if self.flux_db <= 0:
            e.append("Flux_threshold_dB must be > 0")
        if not 20.0 <= self.min_ioi_ms <= 2000.0:
            e.append("Min_inter_onset_ms must lie between 20 and 2000")
        if not 5.0 <= self.min_event_ms <= self.max_event_ms:
            e.append("need 5 <= Min_event_ms <= Max_event_ms")
        if not 0.0 <= self.pre_ms <= 50.0:
            e.append("Pre_onset_ms must lie between 0 and 50")
        if not 10.0 <= self.event_ms <= 8000.0:
            e.append("Played_event_ms must lie between 10 and 8000")
        if self.attack_ms < 0 or self.release_ms < 0 or self.shape <= 0:
            e.append("Attack_ms / Release_ms >= 0, Shape_intensity > 0")
        if not 50.0 <= self.low_mid_hz < self.mid_high_hz <= 16000.0:
            e.append("need 50 <= Low_mid_split_Hz < Mid_high_split_Hz <= 16000")
        if self.out_mode not in OUT_MODES:
            e.append("unknown offline duration '%s'" % self.out_mode)
        if self.seg not in SEG_MODES:
            e.append("unknown segmentation '%s'" % self.seg)
        if self.play_mode not in PLAY_MODES:
            e.append("unknown playback duration mode '%s'" % self.play_mode)
        if self.overlap not in OVERLAP_MODES:
            e.append("unknown overlap mode '%s'" % self.overlap)
        if self.routing not in ROUTING_MODES:
            e.append("unknown family routing '%s'" % self.routing)
        if self.seg in ("gesture", "phrase", "syllabic", "hybrid") and not 10.0 <= self.gap_ms <= 3000.0:
            e.append("Silence_gap_ms must lie between 10 and 3000 for %s segmentation" % self.seg)
        if not 1.0 <= self.play_pct <= 100.0:
            e.append("Played_percent must lie between 1 and 100")
        if not 10.0 <= self.play_min_ms <= self.play_max_ms:
            e.append("need 10 <= Played_min_ms <= Played_max_ms")
        if not 1 <= self.max_voices <= VOICE_MAX:
            e.append("Max_voices must lie between 1 and %d" % VOICE_MAX)
        if not 0.0 <= self.context <= 100.0:
            e.append("Context_preservation_percent must lie between 0 and 100")
        if not 4.0 <= self.mem_mb <= 4096.0:
            e.append("Memory_budget_MB must lie between 4 and 4096")
        if self.max_event_ms > 8000.0:
            e.append("Max_event_ms: at most 8000")
        if self.save_mode not in SAVE_MODES:
            e.append("unknown save mode '%s'" % self.save_mode)
        return e

    def offline_errors(self):
        e = []
        if self.out_mode == "natural" and self.persistence >= 100.0 and self.tail_s <= 0:
            e.append("Natural Completion with Persistence 100 % would never end: set "
                     "Persistence_tail_s > 0 (a finite decay after the source), or choose "
                     "Offline_duration Match Source / Fixed Duration")
        if self.out_mode == "fixed" and self.out_s <= 0:
            e.append("Fixed Duration needs Output_duration_s > 0")
        return e

    def persistence_times(self):
        """(hold_s, decay_s) after the performer's last event, or None (100 %)"""
        p = self.persistence / 100.0
        if p >= 1.0:
            return None
        return 1.0 + 59.0 * p * p, 1.0 + 15.0 * p

    def describe(self):
        return ("%s | %s | %s | %d steps/beat | %.0f BPM | density %.0f%% | memory %s | "
                "timbral %.0f%% rhythmic %.0f%% persistence %.0f%%"
                % (self.preset, PATTERN_NAMES[self.pattern - 1], self.rhythm_mode, self.spb, self.tempo,
                   self.density, self.memory_mode, self.timbral, self.rhythmic,
                   self.persistence))


# ============================================================
# streaming onset detector and event extraction
# ============================================================
class Event:
    __slots__ = ("id", "onset", "start", "end", "avail", "samples", "clip", "lvl", "fam",
                 "rule", "centroid", "ratios", "energy_db", "peak", "verdict", "reason",
                 "uses", "t_in", "last_use", "first_use", "novelty", "z", "removed",
                 "det", "n_on", "track", "contam", "cap_n")

    def __init__(self, **kw):
        for k in self.__slots__:
            setattr(self, k, kw.get(k))
        self.uses = 0
        self.removed = None


def scale_of(dur_s):
    """temporal scale - independent of the spectral family"""
    for k, lim in enumerate(SCALE_LIMITS_S):
        if dur_s < lim:
            return k
    return len(SCALE_LIMITS_S)


class Tracker:
    """One segmentation strategy.  Fed every judged frame (level, noise
    floor) and every onset the detector accepts; decides where its events
    begin and end.  All decisions are causal (frame by frame).
      transient  v0.1: a new onset (past Min_inter_onset) ends the event;
                 the event also ends when the level falls 30 dB below its peak
      syllabic   internal onsets are absorbed unless the level dipped
                 SYL_DIP_DB below the peak since the previous onset (a local
                 energy minimum between syllables): then the event ends AT that
                 minimum and the new one begins; a pause of Silence_gap_ms ends it
      gesture    internal onsets never end the event (several attacks per
                 gesture); it ends after a sustained reduction of activity:
                 Silence_gap_ms below max(noise + 8 dB, running level - 20 dB)
      phrase     as gesture, with the longer phrase gap; Min_event_ms keeps
                 short pauses inside the phrase
    Max_event_ms cuts a too-long unit at its deepest level minimum in the
    last 30 % (never in the middle of a strong passage when avoidable)."""

    def __init__(self, det, kind, min_s, max_s, gap_s, track):
        self.det, self.kind, self.track = det, kind, track
        sr = det.sr
        self.min_ev = int(min_s * sr)
        self.max_ev = int(max_s * sr)
        self.gap = int(gap_s * sr)
        self.act = None
        self.n_dropped = 0
        self.last_start = -10 ** 9

    def frame(self, j, c, lev, nf):
        a = self.act
        if a is None:
            return
        a["peak"] = max(a["peak"], lev)
        if self.kind == "transient":
            end = None
            if c - a["onset"] >= self.min_ev and lev < max(a["peak"] - DET_END_DROP_DB, nf + 6.0):
                end = c
            elif c - a["start"] >= self.max_ev:
                end = a["start"] + self.max_ev
            if end is not None:
                self.finish(end)
            return
        a["levs"].append((c, lev))
        rel = SYL_REL_DB if self.kind == "syllabic" else GEST_REL_DB
        quiet = lev < max(nf + 8.0, a["ema"] - rel)
        if quiet:
            if a["qrun"] == 0:
                a["qc"] = c
            a["qrun"] += 1
        else:
            a["qrun"] = 0
            a["ema"] += 0.05 * (lev - a["ema"])
        if lev < a["dip"]:
            a["dip"], a["dipc"] = lev, c
        a["pk_on"] = max(a["pk_on"], lev)
        hop = self.det.hop
        if a["qrun"] * hop >= self.gap and c - a["start"] >= self.min_ev:
            self.finish(a["qc"] + min(self.gap, int(0.08 * self.det.sr)))
        elif c - a["start"] >= self.max_ev:
            lv = [q for q in a["levs"] if q[0] >= a["start"] + int(0.7 * self.max_ev)]
            cut = min(lv, key=lambda q: q[1])[0] if lv else a["start"] + self.max_ev
            self.finish(max(cut, a["start"] + self.min_ev))

    def onset(self, onset, start, levj, e):
        a = self.act
        if a is not None:
            if self.kind == "transient":
                self.finish(max(a["start"] + self.min_ev, start))
            elif self.kind == "syllabic" and onset - a["start"] >= self.min_ev and \
                    onset - a["onset"] >= self.det.unit_ioi and \
                    a["dip"] <= a["pk_on"] - SYL_DIP_DB and a["dipc"] > a["onset"]:
                self.finish(max(a["dipc"], a["start"] + self.min_ev))
            else:
                a["n_on"] += 1                     # an internal onset: kept inside
                a["pk_on"], a["dip"], a["dipc"] = levj, 1e9, onset
                return
        if self.kind != "transient" and onset - self.last_start < self.det.unit_ioi:
            return                                 # too close to the previous unit's start
        self.last_start = onset
        self.act = dict(onset=onset, start=start, peak=levj, det=e, n_on=1, levs=[], qrun=0,
                        qc=onset, ema=levj, dip=1e9, dipc=onset, pk_on=levj)

    def finish(self, end):
        a = self.act
        self.act = None
        end = int(max(end, a["start"] + self.min_ev))
        end = min(end, a["start"] + self.max_ev)
        # hybrid: a unit that adds nothing to the shorter scale is not kept twice
        if self.track == 1 and a["n_on"] < 2 and end - a["start"] < 2 * self.det.trk[0].max_ev:
            self.n_dropped += 1
            return
        if self.track == 2 and a["n_on"] < 3:
            self.n_dropped += 1
            return
        self.det.waiting.append((a, end, self.track))


class OnsetDetector:
    """Spectral-flux onsets on a 5 ms hop; event boundaries by the chosen
    segmentation (Tracker).  Everything is driven by the sample count,
    never by the size of the blocks it is fed (offline renders are
    block-size independent)."""

    def __init__(self, sr, cfg, np):
        self.np, self.sr, self.cfg = np, int(sr), cfg
        self.hop = max(16, int(round(DET_HOP_S * sr)))
        self.N = DET_WIN_HOPS * self.hop
        self.win = np.hanning(self.N)
        fq = np.fft.rfftfreq(self.N, 1.0 / sr)
        top = min(16000.0, 0.45 * sr)
        edges = np.geomspace(40.0, top, DET_BANDS + 1)
        idx = np.unique(np.searchsorted(fq, edges))
        self.idx = idx[:-1]
        self.hi = int(idx[-1])
        self.cnt = np.diff(np.append(self.idx, self.hi)).astype(float)
        self.wnorm = 1.0 / float(np.sum(self.win ** 2))
        # the ring holds the longest unit + its look-back + margin (v0.2)
        self.rn = int(max(DET_RING_S, cfg.max_event_ms * 1e-3 + 3.0) * sr)
        self.ring = np.zeros(self.rn)
        self.w = 0                                # samples written
        self.k = 0                                # frames computed
        self.fr = collections.deque(maxlen=256)   # (odf, lev, nf, pk, Lm)
        self.nf = None
        self.pk = -120.0
        self.armed = True
        self.last_on = -10 ** 9
        self.waiting = []                         # (act, end, track) whose end is not yet written
        self.out = []                             # finished events (to be taken)
        self.n_ids = 0
        # v0.1 (transient): Min_inter_onset gates every onset.  v0.2 units that
        # hold several attacks: onsets are detected DET_INTERNAL_IOI_S apart (so
        # the internal articulation is seen); Min_inter_onset gates where a NEW
        # unit may begin (the trackers)
        self.unit_ioi = int(cfg.min_ioi_ms * 1e-3 * sr)
        self.min_ioi = self.unit_ioi if cfg.seg == "transient" else \
            min(self.unit_ioi, int(DET_INTERNAL_IOI_S * sr))
        self.pre = int(cfg.pre_ms * 1e-3 * sr)
        mn, mx = cfg.min_event_ms * 1e-3, cfg.max_event_ms * 1e-3
        if cfg.legacy_capture:
            # v0.1.0 exactly: the capture limited to what Played_event_ms plays
            mx = min(cfg.max_event_ms, cfg.event_ms + cfg.pre_ms) * 1e-3
        gap = cfg.gap_ms * 1e-3
        if cfg.seg == "hybrid":
            self.trk = [Tracker(self, "transient", HYB_MICRO_S[0], HYB_MICRO_S[1], 0.0, 0),
                        Tracker(self, "gesture", HYB_GEST_S[0], HYB_GEST_S[1], gap, 1),
                        Tracker(self, "phrase", HYB_PHRASE_MIN_S, max(mx, HYB_PHRASE_MIN_S),
                                2.0 * gap, 2)]
        else:
            self.trk = [Tracker(self, cfg.seg, mn, mx, gap, 0)]
        self.min_ev = self.trk[0].min_ev
        self.max_ev = self.trk[0].max_ev
        self.n_onsets = 0
        self.in_db = -120.0

    @property
    def act(self):
        return self.trk[0].act

    # ---- ring ----
    def _get(self, a, b):
        np = self.np
        out = np.zeros(b - a)
        lo, hi = max(a, self.w - self.rn, 0), min(b, self.w)
        if hi > lo:
            idx = np.arange(lo, hi) % self.rn
            out[lo - a:hi - a] = self.ring[idx]
        return out

    def write(self, x):
        np = self.np
        x = np.asarray(x, np.float64)
        step = self.rn // 4
        if len(x) > step:
            # a block longer than the ring is fed in parts (each part's frames
            # are analysed before the ring moves on)
            for i in range(0, len(x), step):
                self.write(x[i:i + step])
            return
        m = len(x)
        if m == 0:
            return
        if m >= self.rn:
            self.ring[:] = x[-self.rn:]
            self.ring = np.roll(self.ring, (self.w + m) % self.rn)
        else:
            i = self.w % self.rn
            k = min(m, self.rn - i)
            self.ring[i:i + k] = x[:k]
            if m > k:
                self.ring[:m - k] = x[k:]
        self.w += m
        while (self.k + 1) * self.hop <= self.w:
            self._frame()

    # ---- one frame ----
    def _frame(self):
        np = self.np
        e = (self.k + 1) * self.hop
        x = self._get(e - self.N, e)
        X = np.fft.rfft(x * self.win)
        P = np.add.reduceat((X.real ** 2 + X.imag ** 2)[:self.hi], self.idx) / self.cnt
        L = 10 * np.log10(P * self.wnorm + 1e-14)
        L = np.maximum(L, float(L.max()) - 50.0)
        Lm = np.maximum(L, np.maximum(np.concatenate(([L[0]], L[:-1])),
                                      np.concatenate((L[1:], [L[-1]]))))
        if len(self.fr) >= 2:
            ref = self.fr[-2][4]
            odf = float(np.mean(np.maximum(L - ref, 0.0)))
        else:
            odf = 0.0
        lev = 10 * math.log10(float(np.mean(x * x)) + 1e-14)
        self.in_db = lev
        if self.nf is None:
            self.nf = lev
        elif lev < self.nf:
            self.nf = lev
        else:
            self.nf = min(self.nf + 0.01, lev)
        self.nf = max(self.nf, -110.0)
        self.pk = max(lev, self.pk - DET_PEAK_FALL_DB)
        self.fr.append((odf, lev, self.nf, self.pk, Lm))
        self.k += 1
        j = self.k - 1 - DET_POST
        if j >= 2:
            self._judge(j, e)
        self._flush(e)

    def _F(self, j):
        i = j - (self.k - len(self.fr))
        return self.fr[i] if 0 <= i < len(self.fr) else None

    def _judge(self, j, e):
        np = self.np
        cfg = self.cfg
        cur = self._F(j)
        hop = self.hop
        c = (j + 1) * hop - self.N // 2                  # centre of frame j
        for t in self.trk:                               # ends first
            t.frame(j, c, cur[1], cur[2])
        # ---- onset at frame j ----
        o = cur[0]
        nb = [self._F(q)[0] for q in range(j - 2, j + DET_POST + 1) if self._F(q) is not None]
        prev = self._F(j - 1)[0]
        hist = [self.fr[i][0] for i in range(max(0, len(self.fr) - 1 - DET_POST - DET_MED_FRAMES),
                                              len(self.fr) - 1 - DET_POST)]
        med = float(np.median(hist)) if hist else 0.0
        thr = cfg.flux_db + DET_ODF_MED * med
        if not self.armed and o < 0.5 * thr:
            self.armed = True
        if o <= 0 or o < max(nb) or o <= prev or o < thr:
            return
        levj = max(self._F(q)[1] for q in range(j, j + DET_POST + 1))
        newest = self.fr[-1]
        if levj <= cur[2] + DET_SNR_DB or levj <= newest[3] + cfg.onset_db:
            return
        if not self.armed:
            return
        if (j - self.last_on) * hop < self.min_ioi:
            return
        # ---- refine: the first sample where the 1 ms energy rises a quarter
        # of the way from its pre-onset minimum to its maximum
        est = (j + 1) * hop - self.N // 2
        a0 = max(0, est - self.N // 2, self.w - self.rn)
        b0 = min(self.w, est + self.N // 2 + hop)
        seg = self._get(a0, b0)
        m = max(1, int(0.001 * self.sr))
        en = np.convolve(seg * seg, np.ones(m) / m)[:len(seg)]      # causal 1 ms mean
        k0 = max(1, est - a0 + 1)
        base = float(np.min(en[:k0]))
        top = float(np.max(en))
        hit = np.nonzero(en >= base + 0.25 * (top - base))[0]
        onset = a0 + (int(hit[0]) if len(hit) else est - a0)
        start = max(0, onset - self.pre, self.w - self.rn)
        self.armed = False
        self.last_on = j
        self.n_onsets += 1
        for t in self.trk:
            t.onset(onset, start, levj, e)

    def _flush(self, e):
        keep = []
        for a, end, tr in self.waiting:
            if end <= self.w:
                self.out.append(self._extract(a, end, e, tr))
            else:
                keep.append((a, end, tr))
        self.waiting = keep

    def flush_all(self):
        """end of the source / of a live session: the units still followed
        end here (a final partial event is a valid event)"""
        for t in self.trk:
            if t.act is not None:
                t.finish(min(self.w, t.act["start"] + t.max_ev))
        self._flush(self.w)

    def _extract(self, a, end, e, tr=0):
        np = self.np
        x = self._get(a["start"], end)
        n = len(x)
        nin = min(n, max(1, int(DET_FADE_IN_S * self.sr)))
        nout = min(n, max(1, int(min(DET_FADE_OUT_S * self.sr, 0.25 * n))))
        x[:nin] *= raised_cosine(nin, True)
        x[n - nout:] *= raised_cosine(nout, False)
        self.n_ids += 1
        return Event(id=self.n_ids, onset=a["onset"], start=a["start"], end=end, avail=e,
                     samples=x, novelty=float("nan"), det=a["det"], n_on=a["n_on"], track=tr,
                     contam=float("nan"), cap_n=n)

    def take(self):
        out, self.out = self.out, []
        return out


def event_features(ev, sr, cfg, np):
    """Groove Creator band ratios (20-250 / 250-4000 / 4000-18000 Hz, the
    splits configurable, bands above Nyquist skipped), spectral centroid,
    energy and peak - rectangular window, as the original To Spectrum"""
    x = ev.samples
    n2 = 1 << max(6, int(math.ceil(math.log2(max(len(x), 2)))))
    X = np.fft.rfft(x, n2)
    P = X.real ** 2 + X.imag ** 2
    f = np.fft.rfftfreq(n2, 1.0 / sr)
    nyq = 0.5 * sr
    top = min(CLS_TOP_HZ, nyq)
    lo = float(P[(f >= 20.0) & (f < min(cfg.low_mid_hz, nyq))].sum()) if nyq > 20 else 0.0
    mi = float(P[(f >= cfg.low_mid_hz) & (f < min(cfg.mid_high_hz, nyq))].sum()) \
        if nyq > cfg.low_mid_hz else 0.0
    hi = float(P[(f >= cfg.mid_high_hz) & (f < top)].sum()) if nyq > cfg.mid_high_hz else 0.0
    tot = lo + mi + hi
    ev.ratios = (lo / tot, mi / tot, hi / tot) if tot > 0 else (0.0, 0.0, 0.0)
    band = (f >= 20.0) & (f < nyq)
    ps = float(P[band].sum())
    ev.centroid = float((f[band] * P[band]).sum() / ps) if ps > 0 else 0.0
    ev.energy_db = 10 * math.log10(float(np.mean(x * x)) + 1e-20)
    ev.peak = float(np.max(np.abs(x))) if len(x) else 0.0
    ev.z = (math.log2(max(ev.centroid, 20.0)), ev.energy_db / 12.0,
            math.log2(max(len(x) / float(sr), 1e-3)))


def make_clip(ev, sr, cfg, np):
    """The stored, playable form of an event.
    legacy (Percussive, v0.1.0 exactly): at most Played_event_ms with
      Groove Creator's whole envelope - attack (x/a)^(1/shape), release
      ((d-x)/r)^shape, each at most 45 % of the clip - and the levelling gain
      (peak -> 0.7, partially; at most +24 dB).
    v0.2: the WHOLE captured event is kept (capture and playback are
      separate); only the attack shape is applied here (it is the same for
      every playback length); the release is applied at play time, where the
      played length is known.  Levelling is partial and its boost is limited
      to 24 dB x Event_levelling (quiet gestures are not lifted to the level
      of loud ones; 30 % -> at most +7 dB)."""
    if cfg.legacy_capture:
        x = ev.samples[:max(1, int(cfg.event_ms * 1e-3 * sr))].copy()
    else:
        x = ev.samples.copy()
    n = len(x)
    d = n / float(sr)
    att = min(cfg.attack_ms * 1e-3, 0.45 * d)
    rel = min(cfg.release_ms * 1e-3, 0.45 * d) if cfg.legacy_capture else 0.0
    t = (np.arange(n) + 0.5) / float(sr)
    env = np.ones(n)
    if att > 0:
        m = t < att
        env[m] = (t[m] / att) ** (1.0 / cfg.shape)
    if rel > 0:
        m = t > d - rel
        env[m] = np.maximum((d - t[m]) / rel, 0.0) ** cfg.shape
    x *= env
    pk = float(np.max(np.abs(x))) if n else 0.0
    lv = 1.0
    cap = LEVEL_MAX_BOOST_DB if cfg.legacy_capture else LEVEL_MAX_BOOST_DB * cfg.levelling / 100.0
    if pk > 1e-6:
        lv = min((LEVEL_TARGET / pk) ** (cfg.levelling / 100.0), 10 ** (cap / 20.0))
    ev.clip = x
    ev.lvl = lv
    ev.samples = None              # v0.2: only the playable copy stays in memory


class Classifier:
    """Fixed: Groove Creator's rules (low > 0.55 -> Low; high > 0.35 ->
    High; mid > 0.40 -> Mid); an event no rule claims goes to the family
    whose ratio comes closest to its threshold ('nearest', logged).
    Adaptive: tertiles of the log spectral centroid of the material heard
    in this session; 12 pseudo-observations (150 / 1000 / 5000 Hz) keep
    the boundaries sane until 24 real events have been heard, and the
    boundaries move 30 % of the way per event, at least half an octave
    apart."""

    def __init__(self, cfg, np):
        self.cfg, self.np = cfg, np
        self.hist = collections.deque(maxlen=ADAPT_HIST)
        self.n_real = 0
        self.b = [math.log2(400.0), math.log2(2500.0)]
        self.prior = []
        for c in (150.0, 1000.0, 5000.0):
            for d in (-0.45, -0.15, 0.15, 0.45):
                self.prior.append(math.log2(c) + d)

    def classify(self, ev):
        if self.cfg.classify == "adaptive":
            return self._adaptive(ev)
        return self._fixed(ev)

    def _fixed(self, ev):
        lo, mi, hi = ev.ratios
        if lo + mi + hi <= 0:
            return -1, "no energy"
        if lo > CLS_LOW_RATIO:
            return 0, "dominant"
        if hi > CLS_HIGH_RATIO:
            return 2, "dominant"
        if mi > CLS_MID_RATIO:
            return 1, "dominant"
        sc = (lo / CLS_LOW_RATIO, mi / CLS_MID_RATIO, hi / CLS_HIGH_RATIO)
        return int(max(range(3), key=lambda i: sc[i])), "nearest"

    def _adaptive(self, ev):
        np = self.np
        if ev.centroid <= 0:
            return -1, "no energy"
        c = math.log2(max(ev.centroid, 20.0))
        self.hist.append(c)
        self.n_real += 1
        keep = max(0, ADAPT_PRIOR - int(ADAPT_PRIOR * self.n_real / float(ADAPT_PRIOR_GONE)))
        data = list(self.hist)
        # the pseudo-observations are spread over the three families evenly
        if keep:
            data = list(self.hist) + [self.prior[(i * 5) % len(self.prior)] for i in range(keep)]
        q1, q2 = (float(v) for v in np.percentile(data, [100.0 / 3, 200.0 / 3]))
        self.b[0] += ADAPT_SMOOTH * (q1 - self.b[0])
        self.b[1] += ADAPT_SMOOTH * (q2 - self.b[1])
        if self.b[1] - self.b[0] < ADAPT_MIN_SEP_OCT:
            mid = 0.5 * (self.b[0] + self.b[1])
            self.b = [mid - 0.5 * ADAPT_MIN_SEP_OCT, mid + 0.5 * ADAPT_MIN_SEP_OCT]
        fam = 0 if c < self.b[0] else (1 if c < self.b[1] else 2)
        return fam, "adaptive"

    def boundaries_hz(self):
        return (2 ** self.b[0], 2 ** self.b[1])


# ============================================================
# dynamic event memory
# ============================================================
class Memory:
    """One bounded pool per family (and, in Hybrid, per temporal TRACK:
    micro / gesture / phrase - longer units have their own pools, so they are
    never crowded out by the more frequent short ones).  Memory is changed
    only by the render thread, at scheduler decision times (inserts arrive
    through the pending queue in order of availability).
    v0.2: an overall audio budget (Memory_budget_MB) on top of the counts:
    when it is exceeded the oldest events leave, whatever their family.  An
    event that leaves gives up its audio at once (its metadata stays in the
    log; a voice still sounding keeps only its own reference)."""

    def __init__(self, cfg, sr):
        self.cfg, self.sr = cfg, sr
        self.ntr = 3 if cfg.seg == "hybrid" else 1
        self.pools = [[[] for _ in range(self.ntr)] for _ in range(3)]
        self.mode = cfg.memory_mode
        self.frozen = cfg.memory_mode == "freeze"
        self.cap = cfg.capacity
        self.caps = [max(1, int(round(cfg.capacity * HYB_TRACK_CAP[t]))) if self.ntr == 3
                     else cfg.capacity for t in range(self.ntr)]
        self.hl = cfg.half_life * sr
        self.budget = int(cfg.mem_mb * 1e6)
        self.bytes = 0
        self.bytes_max = 0
        self.n_budget = 0
        self.log = []                # (t, action, id, fam, other_id, n0, n1, n2)

    def pool(self, fam, tr=0):
        return self.pools[fam][min(tr, self.ntr - 1)]

    def sizes(self):
        return [sum(len(p) for p in self.pools[f]) for f in range(3)]

    def events(self):
        return [e for f in range(3) for p in self.pools[f] for e in p]

    def get(self, fam, eid):
        for p in self.pools[fam]:
            for e in p:
                if e.id == eid:
                    return e
        return None

    def _log(self, t, action, ev, other=0):
        s = self.sizes()
        if len(self.log) < 400000:
            self.log.append((t, action, ev.id if ev is not None else 0,
                             ev.fam if ev is not None else -1, other, s[0], s[1], s[2]))

    def _drop(self, p, e, t):
        p.remove(e)
        e.removed = t
        if e.clip is not None:
            self.bytes -= e.clip.nbytes
        e.clip = None
        e.samples = None

    def insert(self, ev, t):
        """-> (action, removed_id)"""
        if self.frozen:
            ev.clip = None
            return "frozen", 0
        p = self.pool(ev.fam, ev.track or 0)
        cap = self.caps[min(ev.track or 0, self.ntr - 1)]
        removed = None
        if self.mode == "forgetting":
            for old in [e for e in p if 0.5 ** ((t - e.t_in) / self.hl) < MEM_FORGET_GONE]:
                self._drop(p, old, t)
                self._log(t, "forget", old)
        if len(p) >= cap:
            if self.mode == "accumulation" or (self.mode == "freeze" and not self.frozen):
                removed = self._redundant(p, ev)
            else:
                removed = min(p, key=lambda e: (e.t_in, e.id))
            self._drop(p, removed, t)
        ev.t_in = t
        p.append(ev)
        self.bytes += ev.clip.nbytes if ev.clip is not None else 0
        while self.bytes > self.budget:
            allv = [(e.t_in, e.id, f, q, e) for f in range(3) for q in self.pools[f] for e in q
                    if e is not ev]
            if not allv:
                break
            _t, _i, _f, q, old = min(allv, key=lambda r: (r[0], r[1]))
            self._drop(q, old, t)
            self.n_budget += 1
            self._log(t, "budget", old)
        self.bytes_max = max(self.bytes_max, self.bytes)
        if removed is not None:
            self._log(t, "replace", ev, removed.id)
            return "replace", removed.id
        self._log(t, "insert", ev)
        return "insert", 0

    def _redundant(self, p, ev):
        """accumulation: of the closest pair (pool + the new event, in
        log-centroid / energy / log-duration space) the OLDER member leaves -
        a new event similar to an old one refreshes it, a new kind of event
        displaces the most duplicated old one"""
        allv = p + [ev]
        best, pair = None, None
        for i in range(len(allv)):
            for j in range(i + 1, len(allv)):
                a, b = allv[i].z, allv[j].z
                d = (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2
                if best is None or d < best:
                    best, pair = d, (allv[i], allv[j])
        cand = [e for e in pair if e is not ev]
        return min(cand, key=lambda e: (e.t_in, e.id))

    def clear(self, t):
        for f in range(3):
            for p in self.pools[f]:
                for e in list(p):
                    self._drop(p, e, t)
        self.bytes = 0
        self._log(t, "clear", None)

    def set_frozen(self, flag, t):
        if flag != self.frozen:
            self.frozen = flag
            self._log(t, "freeze" if flag else "unfreeze", None)

    def select(self, fam, u, t, exclude=0, tr=0):
        p = self.pool(fam, tr)
        if not p:
            return None
        if len(p) == 1:
            return p[0]
        if self.mode == "immediate":
            order = sorted(p, key=lambda e: (-e.t_in, -e.id))
            w = [math.exp(-r / IMMEDIATE_TAU) for r in range(len(order))]
        elif self.mode == "forgetting":
            order = list(p)
            w = [0.5 ** ((t - e.t_in) / self.hl) for e in order]
        else:                                    # accumulation / freeze: variety
            order = list(p)
            w = [1.0 / (1.0 + e.uses) for e in order]
        w = [wi * (0.25 if e.id == exclude else 1.0) for wi, e in zip(w, order)]
        tot = sum(w)
        acc = 0.0
        for wi, e in zip(w, order):
            acc += wi
            if u * tot < acc:
                return e
        return order[-1]

    def select_context(self, fam, u, after, strength, tr=0):
        """v0.2 context preservation: the event that FOLLOWS `after` (the
        source onset of the last event played) in the original order - the
        nearest successor most likely, with a time constant that shrinks to
        ~0 at 100 %.  No successor (the end of what is remembered): the
        earliest event of the pool (the reading wraps)."""
        p = self.pool(fam, tr)
        if not p:
            return None
        nxt = sorted((e for e in p if e.onset > after), key=lambda e: e.onset)
        if not nxt:
            return min(p, key=lambda e: e.onset)
        tau = max(1e-3, CTX_TAU_S * (1.0 - strength)) * self.sr
        w = [math.exp(-(e.onset - nxt[0].onset) / tau) for e in nxt]
        tot = sum(w)
        acc = 0.0
        for wi, e in zip(w, nxt):
            acc += wi
            if u * tot < acc:
                return e
        return nxt[-1]


# ============================================================
# rhythmic organisation
# ============================================================
def beat_pos(i, spb):
    """step i of a cycle -> (beat 1.., Groove Creator sixteenth 1..4)"""
    beat = 1 + i // spb
    j = i % spb
    if j == 0:
        return beat, 1
    return beat, min(4, max(2, int(round(4.0 * j / spb)) + 1))


def metric_accent(i, spb):
    if i % (4 * spb) == 0:
        return 1.0
    if i % spb == 0:
        return 0.85
    return 0.7 if beat_pos(i, spb)[1] == 3 else 0.55


class Rhythm:
    """The patterns: hit[f][ch] (bool) and acc[f][ch] (accent weight) per
    step of each family's cycle.  Built by Groove Creator's getHitType;
    changed only at cycle starts, deterministically from the seed.
      metric      one shared cycle (Pattern_length bars); one getHitType
                  call per step and channel (families mutually exclusive,
                  as in the original); Rhythmic evolution = steps redrawn
                  from the same probability field each cycle
      polymetric  one cycle length per family on the common pulse; each
                  family keeps getHitType's results for ITSELF over its
                  own cycle; evolution as in metric, per family
      evolving    starts from the metric pattern; each cycle a few
                  structural mutations (add, remove, displace, rotate,
                  accent, syncopate), the bar's first Low hit anchored,
                  density kept within 0.5 .. 1.6 x, and one step in four
                  cycles drawn back to the original (continuity)."""

    def __init__(self, cfg, np):
        self.cfg, self.np = cfg, np
        self.seed = cfg.seed
        self.spb = cfg.spb
        self.mode = cfg.rhythm_mode
        self.nch = 2 if cfg.stereo else 1
        self.L = list(cfg.cycles)
        self.dens = cfg.density / 100.0
        self.hit = [[np.zeros(self.L[f], bool) for _ in range(self.nch)] for f in range(3)]
        self.acc = [[np.array([metric_accent(i, self.spb) for i in range(self.L[f])])
                     for _ in range(self.nch)] for f in range(3)]
        self.generate()
        self.home_hit = [[h.copy() for h in hf] for hf in self.hit]
        self.home_acc = [[a.copy() for a in af] for af in self.acc]
        self.done = [-1, -1, -1]
        self.n_mut = 0
        self.n_redraw = 0

    def _draw(self, i, keys):
        beat, six = beat_pos(i, self.spb)
        r = get_hit_type(beat, six, self.cfg.pattern, self.dens, Stream(self.seed, *keys))
        return HIT_TO_FAM.get(r, -1)

    def generate(self):
        for ch in range(self.nch):
            if self.mode == "polymetric":
                for f in range(3):
                    for i in range(self.L[f]):
                        self.hit[f][ch][i] = self._draw(i, (T_GEN, ch, f, i)) == f
            else:
                for i in range(self.L[0]):
                    fam = self._draw(i, (T_GEN, ch, 9, i))
                    if fam >= 0:
                        self.hit[fam][ch][i] = True

    def count(self, ch, home=False):
        H = self.home_hit if home else self.hit
        return sum(int(H[f][ch].sum()) for f in range(3))

    def cycle(self, f, c):
        """called at step 0 of cycle c of family f (c >= 1 evolves)"""
        if self.mode != "polymetric" and f != 0:
            return
        if c <= self.done[f]:
            return
        self.done[f] = c
        if self.mode != "polymetric":
            self.done = [c, c, c]
        if c < 1 or self.cfg.rhythmic <= 0:
            return
        re = self.cfg.rhythmic / 100.0
        if self.mode == "evolving":
            for ch in range(self.nch):
                self._mutate(ch, c, re)
            return
        q = re ** 1.5
        for ch in range(self.nch):
            if self.mode == "polymetric":
                for i in range(self.L[f]):
                    if urand(self.seed, T_RED, f, ch, c, i) < q:
                        self.hit[f][ch][i] = self._draw(i, (T_RED, f, ch, c, i, 7)) == f
                        self.n_redraw += 1
            else:
                for i in range(self.L[0]):
                    if urand(self.seed, T_RED, 9, ch, c, i) < q:
                        fam = self._draw(i, (T_RED, 9, ch, c, i, 7))
                        for g in range(3):
                            self.hit[g][ch][i] = (g == fam)
                        self.n_redraw += 1

    # ---- evolving ----
    def _occupied(self, ch, i):
        return any(self.hit[f][ch][i] for f in range(3))

    def _anchor(self, f, ch, i):
        return f == 0 and i % (4 * self.spb) == 0 and bool(self.home_hit[0][ch][i])

    def _mutate(self, ch, c, re):
        L = self.L[0]
        u = lambda *k: urand(self.seed, T_MUT, ch, c, *k)        # noqa: E731
        n_att = sum(1 for a in range(4) if u(a) < 0.6 * re)
        home_n = self.count(ch, True)
        for a in range(n_att):
            r = u(a, 1)
            hits = [(f, i) for f in range(3) for i in range(L) if self.hit[f][ch][i]]
            free = [i for i in range(L) if not self._occupied(ch, i)]
            n = len(hits)
            if r < 0.20:                                         # add a position
                if free and n < 1.6 * home_n + 1:
                    i = free[int(u(a, 2) * len(free))]
                    w = [float(self.home_hit[f][ch].sum()) + 1.0 for f in range(3)]
                    x = u(a, 3) * sum(w)
                    f = 0 if x < w[0] else (1 if x < w[0] + w[1] else 2)
                    self.hit[f][ch][i] = True
                    self.acc[f][ch][i] = metric_accent(i, self.spb)
                    self.n_mut += 1
            elif r < 0.40:                                       # remove a position
                cand = [(f, i) for (f, i) in hits if not self._anchor(f, ch, i)]
                if cand and n > 0.5 * home_n:
                    f, i = cand[int(u(a, 2) * len(cand))]
                    self.hit[f][ch][i] = False
                    self.n_mut += 1
            elif r < 0.60:                                       # displace by one step
                cand = [(f, i) for (f, i) in hits if not self._anchor(f, ch, i)]
                if cand:
                    f, i = cand[int(u(a, 2) * len(cand))]
                    j = (i + (1 if u(a, 3) < 0.5 else -1)) % L
                    if not self._occupied(ch, j):
                        self.hit[f][ch][i], self.hit[f][ch][j] = False, True
                        self.acc[f][ch][j] = self.acc[f][ch][i]
                        self.n_mut += 1
            elif r < 0.68:                                       # rotate Mid or High
                f = 1 if u(a, 2) < 0.5 else 2
                s = 1 if u(a, 3) < 0.5 else -1
                rot = self.np.roll(self.hit[f][ch], s)
                clash = any(rot[i] and (self.hit[0][ch][i] or self.hit[3 - f][ch][i])
                            for i in range(L))
                if not clash and rot.any():
                    self.hit[f][ch] = rot
                    self.acc[f][ch] = self.np.roll(self.acc[f][ch], s)
                    self.n_mut += 1
            elif r < 0.85:                                       # change an accent
                if hits:
                    f, i = hits[int(u(a, 2) * len(hits))]
                    self.acc[f][ch][i] = clamp(self.acc[f][ch][i] + 0.6 * (u(a, 3) - 0.5),
                                               0.3, 1.0)
                    self.n_mut += 1
            else:                                                # syncopate (anticipate)
                cand = [(f, i) for (f, i) in hits if i % self.spb == 0
                        and not self._anchor(f, ch, i) and not self._occupied(ch, (i - 1) % L)]
                if cand:
                    f, i = cand[int(u(a, 2) * len(cand))]
                    j = (i - 1) % L
                    self.hit[f][ch][i], self.hit[f][ch][j] = False, True
                    self.acc[f][ch][j] = min(1.0, self.acc[f][ch][i] + 0.1)
                    self.n_mut += 1
        if u(9) < 0.25:                                          # draw one step back home
            diff = [(f, i) for f in range(3) for i in range(L)
                    if self.hit[f][ch][i] != self.home_hit[f][ch][i]]
            if diff:
                f, i = diff[int(u(10) * len(diff))]
                want = bool(self.home_hit[f][ch][i])
                if not want or not self._occupied(ch, i):
                    self.hit[f][ch][i] = want
                    self.acc[f][ch][i] = self.home_acc[f][ch][i]

    def signature(self):
        return "".join("".join("1" if v else "0" for v in self.hit[f][ch])
                       for f in range(3) for ch in range(self.nch))


# ============================================================
# Limiter: copied verbatim from bolero_delay.py (v0.3 look-ahead limiter)
# ============================================================
class Limiter:
    """v0.3: look-ahead peak limiter - the stacked voices can no longer clip.
    r[n] = min(1, ceiling / peak|x[n]|) over both channels; the gain is a
    moving average (10 ms) of a running minimum (50 ms) of r, applied to the
    signal delayed by 50 ms.  Every sample inside the averaging window has a
    minimum window that contains the peak, so gain <= r at every peak:
    |out| <= ceiling exactly, and the gain moves smoothly (no clipping, no
    gain steps).  Local filters on a kept history: independent of the block
    size.  Latency 50 ms (compensated in offline renders)."""

    def __init__(self, sr, np, ceiling=LIMIT_CEILING, channels=2):
        import scipy.ndimage as nd
        self.np, self.nd, self.ceiling = np, nd, ceiling
        self.A = int(0.010 * sr) | 1
        self.H = int(0.040 * sr)
        self.S = (self.A + self.H) | 1
        self.D = self.A + self.H
        self.K = 2 * self.D + 2
        self.r_hist = np.ones(self.K)
        self.x_hist = np.zeros((self.D, channels))      # v0.8: any channel count (linked)
        self.min_gain = 1.0
        self.g_now = 1.0
        self.n_all = self.n_act = 0

    def process(self, x):
        np, nd = self.np, self.nd
        n = len(x)
        pk = np.max(np.abs(x), axis=1)
        r = np.minimum(1.0, self.ceiling / np.maximum(pk, 1e-12))
        r_all = np.concatenate([self.r_hist, r])
        x_all = np.concatenate([self.x_hist, x])
        m = nd.minimum_filter1d(r_all, size=self.S, mode="nearest")
        g = nd.uniform_filter1d(m, size=self.A, mode="nearest")
        g = g[self.K - self.D:self.K - self.D + n]
        y = x_all[:n] * g[:, None]
        self.r_hist = r_all[-self.K:]
        self.x_hist = x_all[-self.D:]
        if n:
            self.min_gain = min(self.min_gain, float(np.min(g)))
            self.g_now = float(g[-1])
            self.n_all += n
            self.n_act += int(np.sum(g < 0.989))           # reducing by more than 0.1 dB
        return y

    def share(self):
        return self.n_act / float(max(1, self.n_all))


# ============================================================
# the engine (shared by render, serve and run)
# ============================================================
def pan_gains(p):
    """equal-power pan, p = -1 (left) .. +1 (right): L^2 + R^2 = 1"""
    if p == 0:
        return math.sqrt(0.5), math.sqrt(0.5)
    ang = (clamp(p, -1.0, 1.0) + 1.0) * math.pi / 4.0
    return math.cos(ang), math.sin(ang)


class Voice:
    __slots__ = ("start", "clip", "gain", "gl", "gr", "fam", "n", "fade_at", "fade_n",
                 "fade_pow", "tr")

    def __init__(self, start, clip, gain, gl, gr, fam, n=None, release=0, shape=None, tr=0):
        self.start, self.clip, self.gain, self.gl, self.gr, self.fam = start, clip, gain, gl, gr, fam
        self.n = len(clip) if n is None else int(n)
        self.fade_at = None
        self.fade_n = 0
        self.fade_pow = None
        self.tr = tr
        if release > 0 and self.n < len(clip):
            # v0.2: the release of a played portion, Groove Creator's shape
            # ((d - x) / r)^shape; a natural (whole) event keeps its own end
            self.fade_n = min(int(release), self.n)
            self.fade_at = self.n - self.fade_n
            self.fade_pow = shape

    def cut(self, at_abs, fade):
        """end at absolute sample at_abs with a raised-cosine release of
        `fade` samples before it (only the part not yet played changes)"""
        k = max(0, at_abs - self.start)
        if k >= self.n:
            return
        self.n = k
        self.fade_n = min(fade, k)
        self.fade_at = k - self.fade_n
        self.fade_pow = None


class GrooveEngine:
    """Sample-clock groove engine.

    feed(x)   - microphone (or source) samples: onset detection, event
                extraction, features, classification, the guard's verdict;
                an accepted event goes to the PENDING queue with its
                availability time (offline: the sample at which the detector
                had everything it needed; live: the render clock when the
                worker posted it).
    render(n) - the scheduler: for every global step g whose decision time
                d(g) = S(g) - humanize_max falls in this block, the pending
                events with availability <= d(g) enter the memory, then the
                step is decided (pattern, memory, persistence) and its hits
                become voices with sample-exact onsets.  S(g) = round(g x
                step_len): every onset is computed from the step index, never
                accumulated - no drift; swing and humanisation are offsets
                from S(g)."""

    def __init__(self, sr, cfg, np, live=False):
        self.np, self.sr, self.cfg, self.live = np, int(sr), cfg, live
        self.det = OnsetDetector(sr, cfg, np)
        self.cls = Classifier(cfg, np)
        self.mem = Memory(cfg, sr)
        self.rh = Rhythm(cfg, np)
        self.limiter = Limiter(sr, np) if cfg.limiter else None
        self.latency = self.limiter.D if self.limiter is not None else 0
        self.step_len = sr * 60.0 / (cfg.tempo * cfg.spb)
        self.hum = int(round(cfg.humanize_ms * 1e-3 * sr))
        self.sw = int(round(cfg.swing / 100.0 * self.step_len / 3.0))
        self.g = 0
        self.t = 0
        self.pending = collections.deque()
        self.voices = []
        self.slots = {}
        self.last_ev = [0, 0, 0]
        self.last_perf = None
        self.guard = None
        self.waiting = []
        self.cands = []                  # every candidate event (log)
        self.hits = []                   # every programmed hit (log)
        self.recent = collections.deque(maxlen=48)
        self.fam_gain = [10 ** (d / 20.0) for d in cfg.fam_db]
        self.wet = 10 ** (cfg.wet_db / 20.0)
        self.dry = 10 ** (cfg.dry_db / 20.0) if cfg.dry_db > -99.0 else 0.0
        self.dry_q = collections.deque()
        self.dry_pend = np.zeros(0)
        sp = cfg.spread / 100.0
        nch = self.rh.nch
        self.pan = [[(-sp if ch == 0 else sp) if nch == 2 else (0.0, -0.5 * sp, 0.5 * sp)[f]
                     for ch in range(nch)] for f in range(3)]
        self.req_clear = False
        self.req_freeze = None
        self.src_end = None
        self.end_sched = None
        self.tail_start = None
        self.cut_at = None
        self.voice_end = 0
        self.rows = [[['.'] * self.rh.L[f] for _ in range(nch)] for f in range(3)]
        self.pos = [0, 0, 0]
        self.capture_layers = False
        self.last_layers = None
        self.out_db = -120.0
        self.out_pk = 0.0
        self.peak_all = 0.0
        self.clipped = 0
        self.n_det = self.n_acc = 0
        self.n_rej = collections.Counter()
        self.n_sounded = self.n_silent = 0
        self.n_silent_by = collections.Counter()
        self.gp_now = 1.0
        self._mem_action = {}
        self.ctx_after = -1
        self.n_steal = 0
        self.n_routed = 0
        self.voice_samples = 0
        self.drows = [[['.'] * self.rh.L[f] for _ in range(nch)] for f in range(3)]

    # ---------------- input side ----------------
    def feed(self, x):
        self.det.write(x)
        for ev in self.det.take():
            self._candidate(ev)
        self._check_waiting()

    def dry_in(self, x):
        if self.dry > 0:
            self.dry_q.append(np_copy(x))

    def _candidate(self, ev):
        np = self.np
        self.n_det += 1
        event_features(ev, self.sr, self.cfg, np)
        fam, rule = self.cls.classify(ev)
        ev.fam, ev.rule = fam, rule
        if fam < 0:
            return self._reject(ev, "no spectral energy")
        make_clip(ev, self.sr, self.cfg, np)
        if self.guard is not None:
            self.waiting.append(ev)
            return self._check_waiting()
        ev.verdict, ev.reason = 1, "performer"
        self._post(ev)

    def _check_waiting(self):
        """live: the guard judges the onset (and, for a long event, the whole
        event) once the frames it needs have been heard"""
        if not self.waiting:
            return
        keep = []
        for ev in self.waiting:
            if self.guard.ready_event(ev):
                ok, why, nov, extra = self.guard.verdict_event(ev)
                ev.novelty = nov
                if extra is not None:
                    ev.contam = extra[0]
                    if extra[1] is not None and ok:
                        # trailing playback after the performer stopped: cut off
                        k = max(1, extra[1] - ev.start)
                        if k < len(ev.clip):
                            clip = ev.clip[:k].copy()
                            nf = min(k, int(DET_FADE_OUT_S * self.sr))
                            clip[k - nf:] *= raised_cosine(nf, False)
                            ev.clip = clip
                            ev.end = ev.start + k
                if ok:
                    ev.verdict, ev.reason = 1, why
                    self._post(ev)
                else:
                    self._reject(ev, why)
            else:
                keep.append(ev)
        self.waiting = keep

    def _reject(self, ev, why):
        ev.verdict, ev.reason = 0, why
        ev.samples = None
        ev.clip = None
        if ev.avail is None or self.live:
            ev.avail = self.t
        self.n_rej[why] += 1
        if len(self.cands) < CANDS_MAX:
            self.cands.append(ev)
        self.recent.append((self.t if self.live else ev.onset, ev.fam, 0))

    def _post(self, ev):
        if self.live:
            ev.avail = self.t
        t_act = self.t if self.live else ev.onset
        self.n_acc += 1
        if len(self.cands) < CANDS_MAX:
            self.cands.append(ev)
        self.recent.append((t_act, ev.fam, 1))
        self.pending.append((ev.avail, t_act, ev))

    # ---------------- scheduler ----------------
    def S(self, g):
        return int(round(g * self.step_len))

    def dsample(self, g):
        """decision time of step g: early enough for the earliest humanised
        onset AND for the pre-onset part of an event (its ATTACK lands on
        the step, the pre-onset audio just before it)"""
        return max(0, self.S(g) - self.hum - self.det.pre)

    def _apply_pending(self, d):
        while self.pending and self.pending[0][0] <= d:
            avail, t_act, ev = self.pending.popleft()
            if self.last_perf is None or t_act > self.last_perf:
                self.last_perf = t_act
            act, rid = self.mem.insert(ev, avail)
            if act not in ("insert", "replace"):
                ev.reason += " / not stored: " + act
                ev.t_in = None
            self._mem_action[ev.id] = (act, rid)

    def pgain(self, S):
        pt = self.cfg.persistence_times()
        g = 1.0
        if pt is not None and self.last_perf is not None:
            H, D = pt
            idle = (S - self.last_perf) / float(self.sr)
            if idle >= H + D:
                g = 0.0
            elif idle > H:
                g = 0.5 + 0.5 * math.cos(math.pi * (idle - H) / D)
        if self.tail_start is not None and self.cfg.tail_s > 0:
            u = (S - self.tail_start) / (self.cfg.tail_s * self.sr)
            if u >= 1.0:
                g = 0.0
            elif u > 0:
                g *= 0.5 + 0.5 * math.cos(math.pi * u)
        return g

    def decay_end(self):
        """engine sample at which persistence has silenced the groove (None
        = never)"""
        pt = self.cfg.persistence_times()
        if pt is None:
            return None
        if self.last_perf is None:
            return 0
        return self.last_perf + int(round((pt[0] + pt[1]) * self.sr))

    def _decide(self, g):
        cfg = self.cfg
        S = self.S(g)
        gp = self.pgain(S)
        self.gp_now = gp
        for f in range(3):
            L = self.rh.L[f]
            i, c = g % L, g // L
            if i == 0:
                self.rh.cycle(f, c)
                for ch in range(self.rh.nch):
                    self.rows[f][ch] = ['+' if v else '.' for v in self.rh.hit[f][ch]]
                    self.drows[f][ch] = ['.'] * self.rh.L[f]
            self.pos[f] = i
            for ch in range(self.rh.nch):
                if self.rh.hit[f][ch][i]:
                    self._hit(g, S, f, ch, i, c, gp)

    def _track(self, g, f, ch, i, onset, fs=None):
        """Hybrid: which temporal track this position draws from - micro for
        continuity, gestures on some of the family's first hits in a beat,
        gestures / phrases on some of its first hits in a bar; a track that is empty or already at its polyphony falls back
        to the next shorter one.  Other presets: one track."""
        if self.mem.ntr == 1:
            return 0
        # strong positions are the family's OWN first hit in each bar / beat
        # (a pattern whose bar start belongs to another family - Funk's Mid
        # and High - would otherwise never offer gestures or phrases)
        spb = self.cfg.spb
        fs = f if fs is None else fs
        row = self.rh.hit[f][ch]
        bar0 = i - i % (4 * spb)
        beat0 = i - i % spb
        first_bar = not row[bar0:i].any()
        first_beat = not row[beat0:i].any()
        pr = HYB_P_DOWNBEAT if first_bar else HYB_P_BEAT if first_beat else (1, 0, 0)
        u = urand(self.cfg.seed, T_SCALE, g, f, ch)
        tr = 0 if u < pr[0] else (1 if u < pr[0] + pr[1] else 2)
        while tr > 0 and (not self.mem.pool(fs, tr) or
                          sum(1 for v in self.voices if v.tr == tr and
                              v.start <= onset < v.start + v.n) >= HYB_TRACK_POLY[tr]):
            tr -= 1
        return tr

    def play_len(self, ev, g, f, ch):
        """v0.2 Playback_duration_mode -> (samples played, release samples)"""
        cfg = self.cfg
        L = len(ev.clip)
        if cfg.legacy_capture:
            return L, 0
        if cfg.play_mode == "natural":
            n = L
        elif cfg.play_mode == "proportional":
            n = int(round(L * cfg.play_pct / 100.0))
        elif cfg.play_mode == "variable":
            u = urand(cfg.seed, T_PLAY, g, f, ch)
            n = int(round((cfg.play_min_ms + u * (cfg.play_max_ms - cfg.play_min_ms)) * 1e-3 * self.sr))
        else:
            n = int(round(cfg.event_ms * 1e-3 * self.sr))
        n = max(1, min(L, n))
        rel = int(min(cfg.release_ms * 1e-3 * self.sr, 0.45 * n)) if n < L else 0
        return n, rel

    def sounding(self, at, fam=None):
        return sum(1 for v in self.voices if v.start <= at < v.start + v.n and
                   (fam is None or v.fam == fam))

    def _route(self, g, f, ch):
        """v0.2 balanced family routing: the Groove Creator patterns give some
        families no position at all in a cycle (Sparse Minimal at quarter
        notes: Mid and High; Double-time: Mid).  A family whose current
        pattern (this channel) has no position but whose memory holds events
        borrows ROUTE_SHARE of the other families' positions.  The rhythm -
        which positions exist - is unchanged; only the memory a position
        draws from.  strict (Percussive, v0.1): always the position's family."""
        if self.cfg.routing != "balanced":
            return f
        mem = self.mem
        starved = [h for h in range(3) if h != f and
                   not any(r.any() for r in self.rh.hit[h]) and
                   any(mem.pool(h, t) for t in range(mem.ntr))]
        if not starved or urand(self.cfg.seed, T_ROUTE, g, f, ch) >= ROUTE_SHARE:
            return f
        return starved[min(len(starved) - 1,
                           int(urand(self.cfg.seed, T_ROUTE, g, f, ch, 1) * len(starved)))]

    def _hit(self, g, S, f, ch, i, c, gp):
        cfg = self.cfg
        sd = cfg.seed
        onset = S + (self.sw if g % 2 == 1 else 0)
        if self.hum:
            onset += int(round((2.0 * urand(sd, T_HUM, g, f, ch) - 1.0) * self.hum))
        onset = max(onset, self.dsample(g))
        fp = f                                   # the position's family (rhythm, pan, display)
        f = self._route(g, fp, ch)               # the family whose memory sounds here
        tr = self._track(g, fp, ch, i, onset, f)
        reason = ""
        if not self.mem.pool(f, tr):
            reason = "pool empty"
        elif gp <= 0.0:
            reason = "decayed"
        elif gp < 1.0 and urand(sd, T_THIN, g, f, ch) > gp ** 0.5:
            reason = "thinned"
        acc = float(self.rh.acc[fp][ch][i])
        vel = (0.6 + 0.4 * urand(sd, T_VEL, g, f, ch)) * (1.0 - cfg.accent / 100.0 * (1.0 - acc))
        row = dict(g=g, cycle=c, step=i, fam=fp, ch=ch, nominal=S, onset=onset, sounded=0,
                   reason=reason, ev=0, vel=vel, acc=acc, gain_db=-120.0,
                   pan=self.pan[fp][ch], persist=gp, tr=tr, played=0, cap=0, ctx=0, src=f)
        ev = None
        if not reason:
            key = (fp, ch, i, tr) if f == fp else (fp, ch, i, tr, f)
            ctx = cfg.context > 0 and urand(sd, T_CTX, g, f, ch) < cfg.context / 100.0
            if ctx:
                ev = self.mem.select_context(f, urand(sd, T_CTX, g, f, ch, 1), self.ctx_after,
                                             cfg.context / 100.0, tr)
                row["ctx"] = 1
            else:
                ev = self.mem.get(f, self.slots.get(key if (self.mem.ntr > 1 or f != fp) else key[:3], 0))
                if ev is None or urand(sd, T_TIMB, g, f, ch) < cfg.timbral / 100.0:
                    ev = self.mem.select(f, urand(sd, T_SEL, g, f, ch), S, self.last_ev[f], tr)
            n_play, rel = self.play_len(ev, g, f, ch)
            start = max(onset - (ev.onset - ev.start), self.t)
            if cfg.overlap != "free":
                lim = 1 if cfg.overlap == "mono" else cfg.max_voices
                busy = self.sounding(start, f if cfg.overlap == "family" else None)
                if busy >= lim:
                    reason = "polyphony"           # skip the position: nothing is cut
        if reason:
            self.rows[fp][ch][i] = 'o'
            self.n_silent += 1
            self.n_silent_by[reason] += 1
            if len(self.hits) < 600000:
                self.hits.append(row)
            return
        self.slots[key if (self.mem.ntr > 1 or f != fp) else key[:3]] = ev.id
        self.last_ev[f] = ev.id
        self.ctx_after = ev.onset
        gain = ev.lvl * vel * self.fam_gain[f] * self.wet * gp
        p = self.pan[fp][ch]
        gl, gr = pan_gains(p)
        v = Voice(start, ev.clip, gain, gl, gr, f, n=n_play, release=rel, shape=cfg.shape, tr=tr)
        if len(self.voices) >= VOICE_MAX:
            old = min(self.voices, key=lambda q: q.start)
            old.cut(max(start, self.t), int(VOICE_STEAL_S * self.sr))
            self.n_steal += 1
        self.voices.append(v)
        self.voice_end = max(self.voice_end, start + v.n)
        self.voice_samples += v.n
        ev.uses += 1
        if ev.first_use is None:
            ev.first_use = onset
        row.update(sounded=1, ev=ev.id, gain_db=db(gain), played=v.n, cap=len(ev.clip))
        if f != fp:
            self.n_routed += 1
        self.rows[fp][ch][i] = str(int(clamp(round(vel * 9), 1, 9)))
        self.drows[fp][ch][i] = DUR_CHARS[int(clamp(round(v.n / self.step_len), 0,
                                                   len(DUR_CHARS) - 1))]
        self.n_sounded += 1
        if len(self.hits) < 600000:
            self.hits.append(row)

    # ---------------- output side ----------------
    def render(self, n):
        np = self.np
        t0, t1 = self.t, self.t + n
        if self.req_clear:
            self.req_clear = False
            self.mem.clear(t0)
            self.slots.clear()
        if self.req_freeze is not None:
            self.mem.set_frozen(bool(self.req_freeze), t0)
            self.req_freeze = None
        while True:
            d = self.dsample(self.g)
            if d >= t1:
                break
            if self.end_sched is not None and self.S(self.g) >= self.end_sched:
                break
            self._apply_pending(d)
            self._decide(self.g)
            self.g += 1
        out = np.zeros((n, 2))
        lay = np.zeros((n, 6)) if self.capture_layers else None
        keep = []
        for v in self.voices:
            a, b = max(v.start, t0), min(v.start + v.n, t1)
            if b > a:
                seg = v.clip[a - v.start:b - v.start] * v.gain
                if v.fade_at is not None and b - v.start > v.fade_at:
                    k = np.arange(a - v.start, b - v.start)
                    m = k >= v.fade_at
                    u = (k[m] - v.fade_at + 0.5) / max(1, v.fade_n)
                    seg = seg.copy()
                    if v.fade_pow is None:
                        seg[m] *= 0.5 + 0.5 * np.cos(np.pi * np.minimum(u, 1.0))
                    else:
                        seg[m] *= np.maximum(1.0 - u, 0.0) ** v.fade_pow
                out[a - t0:b - t0, 0] += seg * v.gl
                out[a - t0:b - t0, 1] += seg * v.gr
                if lay is not None:
                    lay[a - t0:b - t0, 2 * v.fam] += seg * v.gl
                    lay[a - t0:b - t0, 2 * v.fam + 1] += seg * v.gr
            if v.start + v.n > t1:
                keep.append(v)
        self.voices = keep
        if self.dry > 0:
            if self.live:
                dx = self._take_dry(n)
            else:
                dx = self.det._get(t0, t1) if self.src_end is None else \
                    self.det._get(t0, t1) * (np.arange(t0, t1) < self.src_end)
            out[:, 0] += self.dry * dx
            out[:, 1] += self.dry * dx
        y = self.limiter.process(out) if self.limiter is not None else out
        self.last_layers = lay
        if n:
            pk = float(np.max(np.abs(y)))
            self.out_pk = max(self.out_pk * 0.9, pk)
            self.peak_all = max(self.peak_all, pk)
            self.clipped += int(np.sum(np.abs(y) > 1.0))
            self.out_db = 10 * math.log10(float(np.mean(y * y)) + 1e-14)
        self.t = t1
        return y

    def _take_dry(self, n):
        np = self.np
        buf = self.dry_pend
        while len(buf) < n and self.dry_q:
            buf = np.concatenate([buf, self.dry_q.popleft()])
        if len(buf) > 4 * n + 8192:                     # never let the monitor lag
            buf = buf[-n:]
        out = np.zeros(n)
        m = min(n, len(buf))
        out[:m] = buf[:m]
        self.dry_pend = buf[m:]
        return out

    def cut_all(self, at, fade):
        for v in self.voices:
            v.cut(at, fade)

    def busy(self):
        return any(v.start + v.n > self.t for v in self.voices)

    # ---------------- reporting ----------------
    def status_pairs(self):
        sr = float(self.sr)
        P = [("elapsed", fnum(self.t / sr, 1)), ("step", self.g),
             ("tempo", fnum(self.cfg.tempo, 1)), ("pattern", PATTERN_NAMES[self.cfg.pattern - 1]),
             ("rhythm_mode", self.cfg.rhythm_mode), ("memory_mode", self.mem.mode),
             ("frozen", int(self.mem.frozen)), ("nch", self.rh.nch),
             ("persist", fnum(self.gp_now, 2)),
             ("idle_s", "" if self.last_perf is None else fnum((self.t - self.last_perf) / sr, 1)),
             ("in_db", fnum(self.det.in_db, 1)), ("out_db", fnum(self.out_db, 1)),
             ("out_peak_db", fnum(db(self.out_pk), 1)),
             ("detected", self.n_det), ("accepted", self.n_acc),
             ("rej_leak", self.n_rej["leakage"]), ("rej_learning", self.n_rej["protection learning"]),
             ("rej_other", sum(v for k, v in self.n_rej.items()
                               if k not in ("leakage", "protection learning"))),
             ("sounded", self.n_sounded), ("silent", self.n_silent), ("cap", self.mem.cap),
             ("limiter_db", fnum(db(self.limiter.min_gain), 1) if self.limiter else "0")]
        sz = self.mem.sizes()
        for f in range(3):
            P.append(("cyc%d" % f, self.rh.L[f]))
            P.append(("pos%d" % f, self.pos[f]))
            P.append(("mem%d" % f, sz[f]))
            for ch in range(self.rh.nch):
                P.append(("row%d_%d" % (f, ch), "".join(self.rows[f][ch])))
                P.append(("dur%d_%d" % (f, ch), "".join(self.drows[f][ch])))
        # v0.2 temporal scales
        evs = self.mem.events()
        lens = sorted(len(e.clip) / sr for e in evs if e.clip is not None)
        sc = [0, 0, 0, 0]
        for x in lens:
            sc[scale_of(x)] += 1
        last = [e for e in self.cands[-8:] if e.verdict == 1]
        P += [("preset", self.cfg.preset), ("seg", self.cfg.seg), ("play_mode", self.cfg.play_mode),
              ("overlap", self.cfg.overlap), ("voices_now", self.sounding(self.t)),
              ("cap_last_ms", "%.0f" % ((last[-1].end - last[-1].start) / sr * 1000) if last else ""),
              ("cap_med_ms", "%.0f" % (1000 * lens[len(lens) // 2]) if lens else ""),
              ("scales_mem", "%d,%d,%d,%d" % tuple(sc)), ("step_s", "%.4f" % (self.step_len / sr)),
              ("mem_mb", "%.1f" % (self.mem.bytes / 1e6))]
        rec = []
        for (t, fam, ok) in list(self.recent):
            age = (self.t - t) / sr
            if 0 <= age <= 12.0:
                rec.append("%.2f:%d:%d" % (age, fam, ok))
        P.append(("recent", ";".join(rec)))
        if self.cfg.classify == "adaptive":
            b = self.cls.boundaries_hz()
            P.append(("bounds", "%.0f|%.0f" % b))
        return P

    def summary_lines(self):
        sr = float(self.sr)
        lat = [(e.avail - e.onset) / sr * 1000 for e in self.cands if e.verdict == 1]
        wait = [(e.first_use - e.avail) / sr * 1000 for e in self.cands
                if e.verdict == 1 and e.first_use is not None]
        sz = self.mem.sizes()
        L = ["version=" + VERSION, "seed=%d" % self.cfg.seed, "sr=%d" % self.sr,
             "tempo=%.3f" % self.cfg.tempo, "pattern=%s" % PATTERN_NAMES[self.cfg.pattern - 1],
             "rhythm_mode=" + self.cfg.rhythm_mode, "memory_mode=" + self.cfg.memory_mode,
             "classify=" + self.cfg.classify, "cycles=%d,%d,%d" % tuple(self.rh.L),
             "step_s=%.6f" % (self.step_len / sr), "steps=%d" % self.g,
             "detected=%d" % self.n_det, "accepted=%d" % self.n_acc,
             "rejected=%d" % sum(self.n_rej.values()),
             "rejected_by=" + ", ".join("%s %d" % kv for kv in sorted(self.n_rej.items())),
             "memory_final=%d,%d,%d" % tuple(sz),
             "hits_programmed=%d" % (self.n_sounded + self.n_silent),
             "hits_sounded=%d" % self.n_sounded,
             "hits_silent=%d" % self.n_silent,
             "silent_by=" + ", ".join("%s %d" % kv for kv in sorted(self.n_silent_by.items())),
             "mutations=%d" % self.rh.n_mut, "redraws=%d" % self.rh.n_redraw,
             "latency_ms_mean=%s" % (fnum(sum(lat) / len(lat), 1) if lat else ""),
             "latency_ms_max=%s" % (fnum(max(lat), 1) if lat else ""),
             "wait_ms_mean=%s" % (fnum(sum(wait) / len(wait), 1) if wait else ""),
             "peak=%.4f" % self.peak_all, "clipped=%d" % self.clipped,
             "limiter_min_db=%s" % (fnum(db(self.limiter.min_gain), 2) if self.limiter else "0"),
             "limiter_share_pct=%s" % (fnum(100 * self.limiter.share(), 1) if self.limiter else "0"),
             "limiter_latency_samples=%d" % self.latency]
        if self.cfg.classify == "adaptive":
            L.append("bounds_hz=%.0f,%.0f" % self.cls.boundaries_hz())
        # v0.2 diagnostics (quantities - they support, not replace, listening)
        acc = [e for e in self.cands if e.verdict == 1]
        cap = sorted((e.end - e.start) / sr * 1000 for e in acc)
        ply = sorted(h["played"] / sr * 1000 for h in self.hits if h["sounded"])
        st = lambda v: ("%.0f|%.0f|%.0f|%.0f" % (v[0], v[len(v) // 2], sum(v) / len(v), v[-1])  # noqa: E731
                        if v else "")
        fam = [sum(1 for e in acc if e.fam == f) for f in range(3)]
        scl = [0, 0, 0, 0]
        for x in cap:
            scl[scale_of(x / 1000.0)] += 1
        det = [(e.det - e.onset) / sr * 1000 for e in acc if e.det is not None]
        L += ["preset=" + self.cfg.preset, "seg=" + self.cfg.seg, "play_mode=" + self.cfg.play_mode,
              "overlap=" + self.cfg.overlap, "context=%.0f" % self.cfg.context,
              "captured_ms=" + st(cap), "played_ms=" + st(ply),
              "polyphony_mean=%.2f" % (self.voice_samples / float(max(1, self.t))),
              "family_dist=%d,%d,%d" % tuple(fam), "scale_dist=%d,%d,%d,%d" % tuple(scl),
              "detect_latency_ms_mean=%s" % (fnum(sum(det) / len(det), 1) if det else ""),
              "hybrid_dropped=%d,%d" % (self.det.trk[1].n_dropped if len(self.det.trk) > 1 else 0,
                                        self.det.trk[2].n_dropped if len(self.det.trk) > 2 else 0),
              "voices_stolen=%d" % self.n_steal,
              "routing=%s" % self.cfg.routing, "routed_hits=%d" % self.n_routed,
              "memory_mb_max=%.1f" % (self.mem.bytes_max / 1e6),
              "memory_budget_evictions=%d" % self.mem.n_budget,
              "internal_onsets_mean=%s" % (fnum(sum(e.n_on or 1 for e in acc) / len(acc), 2)
                                           if acc else "")]
        return L


# ============================================================
# logs
# ============================================================
def write_logs(eng, folder, prefix="", lead=0):
    """events / hits / memory / occupancy as tab-separated tables (times
    in seconds on the engine's timeline: offline = the source timeline)"""
    sr = float(eng.sr)
    T = lambda s: "" if s is None else "%.5f" % ((s - lead) / sr)          # noqa: E731
    p = lambda nm: os.path.join(folder, prefix + nm)                         # noqa: E731
    with open(p("events.tsv"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("id\tonset_s\tstart_s\tend_s\tdur_ms\tavail_s\tlatency_ms\tfamily\tfamily_name\t"
                 "rule\tcentroid_hz\tr_low\tr_mid\tr_high\tenergy_db\tpeak_db\taccepted\treason\t"
                 "guard_share\tmemory\treplaced_id\tentered_s\tremoved_s\tuses\tfirst_use_s\t"
                 "wait_ms\tdetect_ms\tinternal_onsets\ttrack\tscale\tcontamination\n")
        for e in sorted(eng.cands, key=lambda q: q.id):
            act, rid = eng._mem_action.get(e.id, ("none", 0))
            fam = e.fam if e.fam is not None else -1
            fu = getattr(e, "first_use", None)
            fh.write("\t".join(str(v) for v in (
                e.id, T(e.onset), T(e.start), T(e.end), "%.1f" % ((e.end - e.start) / sr * 1000),
                T(e.avail), "%.1f" % ((e.avail - e.onset) / sr * 1000), fam,
                FAMILIES[fam] if fam >= 0 else "none", e.rule or "",
                "%.1f" % (e.centroid or 0), "%.4f" % e.ratios[0], "%.4f" % e.ratios[1],
                "%.4f" % e.ratios[2], "%.2f" % (e.energy_db or -120), "%.2f" % db(e.peak or 0),
                int(e.verdict or 0), (e.reason or "").replace("\t", " "),
                "" if e.novelty is None or e.novelty != e.novelty else "%.2f" % e.novelty,
                act, rid, T(e.t_in) if act in ("insert", "replace") else "",
                T(e.removed), e.uses or 0, T(fu),
                "" if fu is None else "%.1f" % ((fu - e.avail) / sr * 1000),
                "" if e.det is None else "%.1f" % ((e.det - e.onset) / sr * 1000), e.n_on or 1,
                e.track or 0, scale_of((e.end - e.start) / sr),
                "" if e.contam is None or e.contam != e.contam else "%.2f" % e.contam)) + "\n")
    with open(p("hits.tsv"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("g\tcycle\tstep\tfamily\tchannel\tnominal_s\tonset_s\toutput_s\tsounded\treason\t"
                 "event_id\tvelocity\taccent\tgain_db\tpan\tpersistence\ttrack\tplayed_ms\t"
                 "captured_ms\tcontext\tsource_family\n")
        for h in eng.hits:
            fh.write("\t".join(str(v) for v in (
                h["g"], h["cycle"], h["step"], h["fam"], h["ch"], T(h["nominal"]), T(h["onset"]),
                T(h["onset"] + (eng.latency if eng.live else 0)), h["sounded"],
                h["reason"] or "-", h["ev"], "%.3f" % h["vel"], "%.2f" % h["acc"],
                "%.2f" % h["gain_db"], "%.2f" % h["pan"], "%.3f" % h["persist"], h["tr"],
                "%.1f" % (h["played"] / sr * 1000), "%.1f" % (h["cap"] / sr * 1000),
                h["ctx"], h.get("src", h["fam"]))) + "\n")
    with open(p("memory.tsv"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("t_s\taction\tid\tfamily\tother_id\tn_low\tn_mid\tn_high\n")
        for r in eng.mem.log:
            fh.write("%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\n" % ((T(r[0]),) + tuple(r[1:])))
    # occupancy on a 0.1 s grid (for the figure)
    end = max(eng.t, 1)
    with open(p("occupancy.tsv"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("t_s\tn_low\tn_mid\tn_high\n")
        log = eng.mem.log
        j, cur = 0, (0, 0, 0)
        step = int(0.1 * sr)
        for s in range(lead, end + step, step):
            while j < len(log) and log[j][0] <= s:
                cur = log[j][5:8]
                j += 1
            fh.write("%s\t%d\t%d\t%d\n" % ((T(s),) + tuple(cur)))


# ============================================================
# offline render (the live engine, fed from a file)
# ============================================================
def offline_render(x, sr, cfg, block=512, layers=False):
    """x: mono float64 source.  Returns (y (n, 2), layers (n, 6) or None,
    engine, info).  The source is fed block by block like a microphone;
    after it ends, silence is fed while the groove completes."""
    np = import_dsp()
    eng = GrooveEngine(sr, cfg, np, live=False)
    eng.capture_layers = layers
    n_in = len(x)
    eng.src_end = n_in
    D = eng.latency
    pt = cfg.persistence_times()
    cap = n_in + int(600 * sr)
    outs, lays = [], []
    pos = 0
    final = None
    end_reason = ""
    while True:
        xin = x[pos:pos + block]
        if len(xin) < block:
            xin = np.concatenate([xin, np.zeros(block - len(xin))])
        eng.feed(xin)
        # the end of the form, decided causally from what has happened
        if pos + block >= n_in and final is None:
            if cfg.out_mode == "natural":
                if pt is None:
                    if eng.tail_start is None:
                        eng.tail_start = n_in
                    eng.end_sched = n_in + int(round(cfg.tail_s * sr))
                    end_reason = "persistence 100 %%: finite tail %.1f s after the source" % cfg.tail_s
                else:
                    de = eng.decay_end()
                    eng.end_sched = max(n_in, de if de is not None else n_in)
                    end_reason = "persistence decay completed" if de and de > n_in else \
                        "source ended (the groove had already decayed)"
            else:
                tgt = n_in if cfg.out_mode == "match" else int(round(cfg.out_s * sr))
                eng.end_sched = tgt
                end_reason = "match source" if cfg.out_mode == "match" else "fixed duration"
        y = eng.render(block)
        outs.append(y)
        if layers:
            lays.append(eng.last_layers)
        pos += block
        if eng.end_sched is not None and final is None and eng.t >= eng.end_sched:
            if cfg.out_mode == "natural":
                capturing = any(t.act is not None for t in eng.det.trk) or eng.det.waiting \
                    or eng.pending
                if (not eng.busy() or eng.voice_end <= eng.t) and not capturing:
                    final = max(eng.end_sched, eng.voice_end)
            else:
                final = eng.end_sched
        if eng.end_sched is not None and cfg.out_mode != "natural" and eng.cut_at is None \
                and eng.t + block >= eng.end_sched:
            eng.cut_at = eng.end_sched
            eng.cut_all(eng.end_sched, int(END_FADE_S * sr))
        if final is not None and pos >= final + D:
            break
        if pos > cap + D:
            final = cap
            end_reason = "safety limit (source + 600 s)"
            break
    if final is None:
        final = pos - D
    yy = np.concatenate(outs)[D:D + final]
    ll = np.concatenate(lays)[:final] if layers else None
    info = dict(source_s=n_in / float(sr), out_s=final / float(sr), end_reason=end_reason,
                decay_end_s=(eng.decay_end() / float(sr)) if eng.decay_end() else 0.0)
    return yy, ll, eng, info


def cmd_render(args):
    try:
        np = import_dsp()
        import soundfile as sf
    except Exception as ex:                                  # noqa: BLE001
        print("Missing Python package: %s" % ex)
        return 1
    cfg = Config(args)
    err = cfg.errors() + cfg.offline_errors()
    if err:
        if args.summary:
            write_text_atomic(args.summary, "error=" + "; ".join(err) + "\nend=1\n")
        print("error: " + "; ".join(err))
        return 2
    x, sr = sf.read(args.input, dtype="float64", always_2d=True)
    x = x.mean(axis=1)
    t0 = time.perf_counter()
    lay = cfg.save_mode in ("layers", "all")
    y, ll, eng, info = offline_render(x, sr, cfg, block=args.block, layers=lay)
    secs = time.perf_counter() - t0
    sf.write(args.output, y.astype(np.float32), sr, subtype="FLOAT")
    folder = os.path.dirname(os.path.abspath(args.output))
    write_logs(eng, folder)
    saved = []
    if cfg.save_mode != "off":
        sd = os.path.abspath(cfg.save_dir or ".")
        os.makedirs(sd, exist_ok=True)
        stamp = time.strftime("%Y%m%d_%H%M%S")
        base = os.path.join(sd, "GrooveMemory_%s" % stamp)
        n = 1
        while os.path.exists(base + "_Mix.wav") or os.path.exists(base + "_Low.wav"):
            n += 1
            base = os.path.join(sd, "GrooveMemory_%s_%d" % (stamp, n))
        if cfg.save_mode in ("mix", "all"):
            sf.write(base + "_Mix.wav", y.astype(np.float32), sr, subtype="FLOAT")
            saved.append(("mix", base + "_Mix.wav", 2, len(y)))
        if cfg.save_mode in ("input", "all"):
            sf.write(base + "_Input.wav", x.astype(np.float32), sr, subtype="FLOAT")
            saved.append(("input", base + "_Input.wav", 1, len(x)))
        if lay:
            for f, nm in enumerate(FAMILIES):
                sf.write(base + "_%s.wav" % nm, ll[:, 2 * f:2 * f + 2].astype(np.float32), sr,
                         subtype="FLOAT")
                saved.append((nm.lower(), base + "_%s.wav" % nm, 2, len(ll)))
    if cfg.save_log:
        sd = os.path.abspath(cfg.save_dir or ".")
        os.makedirs(sd, exist_ok=True)
        if not saved:
            base = os.path.join(sd, "GrooveMemory_%s" % time.strftime("%Y%m%d_%H%M%S"))
            n = 1
            while os.path.exists(base + "_events.tsv"):
                n += 1
                base = os.path.join(sd, "GrooveMemory_%s_%d" % (time.strftime("%Y%m%d_%H%M%S"), n))
        write_logs(eng, sd, os.path.basename(base) + "_")
        saved_log = base
    else:
        saved_log = ""
    if args.summary:
        L = ["mode=offline", "source_s=%.4f" % info["source_s"], "out_s=%.4f" % info["out_s"],
             "end_reason=" + info["end_reason"], "decay_end_s=%.3f" % info["decay_end_s"],
             "seconds=%.2f" % secs, "out_mode=" + cfg.out_mode,
             "persistence=%.1f" % cfg.persistence] + eng.summary_lines()
        for kind, path, ch, n in saved:
            L.append("saved_%s=%s|%d|%d|%.1f|1" % (kind, path, ch, os.path.getsize(path),
                                                   n / float(sr)))
        L.append("saved_log=" + saved_log)
        L.append("end=1")
        write_text_atomic(args.summary, "\n".join(L) + "\n")
    return 0


# ============================================================
# saving a live performance (after bolero_delay.py's Recorder)
#   push() only puts a block into a BOUNDED queue (never the disk, never
#   blocking); one writer thread owns every file.  Kinds: Mix (2 ch, the
#   electronic output), Input (1 ch, the raw microphone, input clock),
#   Low / Mid / High (2 ch each, the layers before the limiter, delayed by
#   its look-ahead so they share the Mix timeline).  A block that does not
#   fit in the queue is counted and later written as silence (the timeline
#   is kept).  Files are *.wav.part until closed cleanly, then *.wav; a
#   failed one becomes *_INCOMPLETE.wav.  Nothing is overwritten.
# ============================================================
class Recorder:
    def __init__(self, sr, kinds, folder, layer_delay=0, meta=None, queue_s=4.0, block=1024):
        import queue
        self.sr = int(sr)
        self.kinds = dict(kinds)                       # kind -> channels
        self.folder = os.path.abspath(folder)
        os.makedirs(self.folder, exist_ok=True)
        self.meta = dict(meta or {})
        self.layer_delay = int(layer_delay)
        self.q = queue.Queue(maxsize=max(16, int(queue_s * self.sr / float(block)) * 3))
        self.dropped = collections.Counter()
        self._gap = collections.Counter()
        self.error = ""
        self.frames = collections.Counter()
        self.closed = False
        self.late = False
        stamp = time.strftime("%Y%m%d_%H%M%S")
        self.base = self._free_base(stamp)
        self.files = []
        self._open = {}
        self._th = threading.Thread(target=self._writer, daemon=True)
        self._th.start()

    def _free_base(self, stamp):
        n = 1
        while True:
            base = "GrooveMemory_%s" % stamp if n == 1 else "GrooveMemory_%s_%d" % (stamp, n)
            if not any(os.path.exists(os.path.join(self.folder, "%s_%s.wav%s" % (base, k, e)))
                       for k in ("Mix", "Input", "Low") for e in ("", ".part")):
                try:
                    fd = os.open(os.path.join(self.folder, base + ".json"),
                                 os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                    os.write(fd, b'{"status": "recording"}\n')
                    os.close(fd)
                    return base
                except FileExistsError:
                    pass
            n += 1

    def push(self, kind, data):
        """non-blocking; data (n, ch)"""
        if self.closed or self.error or kind not in self.kinds:
            return
        n = len(data)
        try:
            self.q.put_nowait((kind, self._gap[kind], data.astype("float32"), n))
            self._gap[kind] = 0
        except Exception:                                    # noqa: BLE001 (queue.Full)
            self.dropped[kind] += n
            self._gap[kind] += n

    def _path(self, kind):
        return os.path.join(self.folder, "%s_%s.wav" % (self.base, kind))

    def _writer(self):
        import queue
        import numpy as np
        import soundfile as sf
        while True:
            try:
                item = self.q.get(timeout=0.2)
            except queue.Empty:
                continue
            if item is None:
                break
            if self.error:
                continue
            kind, gap, data, n = item
            try:
                f = self._open.get(kind)
                if f is None:
                    ch = self.kinds[kind]
                    fh = sf.SoundFile(self._path(kind) + ".part", "w", samplerate=self.sr,
                                      channels=ch, subtype="FLOAT", format="WAV")
                    f = self._open[kind] = dict(fh=fh, ch=ch, frames=0)
                    if kind in FAMILIES and self.layer_delay:
                        fh.write(np.zeros((self.layer_delay, ch), np.float32))
                        f["frames"] += self.layer_delay
                if gap:
                    f["fh"].write(np.zeros((gap, f["ch"]), np.float32))
                    f["frames"] += gap
                if data is not None and n:
                    f["fh"].write(data)
                    f["frames"] += n
                self.frames[kind] = f["frames"]
            except Exception as ex:                          # noqa: BLE001
                self.error = "disk write failed: %s" % ex
        for kind, f in list(self._open.items()):
            ok = not self.error and not self.late
            try:
                f["fh"].close()
            except Exception as ex:                          # noqa: BLE001
                ok = False
                self.error = self.error or "closing %s: %s" % (kind, ex)
            path = self._path(kind)
            final = path if ok else path[:-4] + "_INCOMPLETE.wav"
            try:
                os.replace(path + ".part", final)
            except OSError as ex:
                self.error = self.error or "renaming %s: %s" % (kind, ex)
                final, ok = path + ".part", False
            self.files.append(dict(kind=kind, path=final, ok=ok, channels=f["ch"],
                                   frames=f["frames"],
                                   bytes=os.path.getsize(final) if os.path.exists(final) else 0))
        self._open = {}

    def close(self, timeout=30.0, extra_meta=None):
        if self.closed:
            return self.files
        self.closed = True
        t_end = time.time() + timeout
        try:
            for kind, gap in list(self._gap.items()):
                if gap:
                    self.q.put((kind, gap, None, 0), timeout=max(0.01, t_end - time.time()))
            self.q.put(None, timeout=max(0.01, t_end - time.time()))
        except Exception:                                    # noqa: BLE001
            self.error = self.error or "the disk did not respond: the writer could not be stopped"
        self._th.join(max(0.01, t_end - time.time()))
        if self._th.is_alive():
            self.late = True
            self.error = self.error or ("the disk did not respond within %.0f s: the files stay "
                                        "*.wav.part" % timeout)
        meta = dict(self.meta)
        meta.update(extra_meta or {})
        meta.update(dict(engine="groove_memory_delay.py " + VERSION, sample_rate=self.sr,
                         timeline="Mix and Low/Mid/High: sample 0 = the first output sample "
                                  "after START; Input: the microphone clock from START",
                         layers_note="Low / Mid / High = the families' hits before the master "
                                     "limiter, stereo; the Mix is the authoritative result",
                         dropped_samples=dict(self.dropped), error=self.error,
                         files=[dict(f, path=os.path.basename(f["path"])) for f in self.files]))
        try:
            import json
            write_text_atomic(os.path.join(self.folder, self.base + ".json"),
                              json.dumps(meta, indent=1, default=str) + "\n")
        except Exception as ex:                              # noqa: BLE001
            self.error = self.error or "metadata: %s" % ex
        return self.files

    def summary(self):
        L = ["save_folder=" + self.folder, "save_error=" + (self.error or ""),
             "save_dropped_samples=%d" % sum(self.dropped.values())]
        for f in self.files:
            L.append("saved_%s=%s|%d|%d|%.1f|%d" % (f["kind"].lower(), f["path"], f["channels"],
                                                    f["bytes"], f["frames"] / float(self.sr),
                                                    int(f["ok"])))
        return L


def save_kinds(mode):
    k = {}
    if mode in ("mix", "all"):
        k["Mix"] = 2
    if mode in ("input", "all"):
        k["Input"] = 1
    if mode in ("layers", "all"):
        for nm in FAMILIES:
            k[nm] = 2
    return k


# ============================================================
# live (serve = for Praat, run = standalone in CMD)
# ============================================================
def resolve_device(sd, spec, kind="input"):
    spec = (spec or "").strip()
    if spec == "" or spec.lower() in ("default", "none"):
        return None
    if spec.lstrip("-").isdigit():
        return int(spec)
    key = "max_input_channels" if kind == "input" else "max_output_channels"
    hits = [i for i, d in enumerate(sd.query_devices())
            if d.get(key, 0) > 0 and spec.lower() in d["name"].lower()]
    if not hits:
        raise RuntimeError("no %s device matches '%s'" % (kind, spec))
    return hits[0]


class Live:
    """calibrating (optional) -> armed (READY: nothing enters the memory) ->
    START -> recording.  The input callback only copies; the output callback
    only renders (scheduler + voices + limiter); detection, features, the
    guard and every allocation of event audio run in a worker thread."""

    def __init__(self, a, session=None, console=False):
        self.a, self.session, self.console = a, session, console
        self.np = import_dsp()
        self.cfg = Config(a)
        self.sr = int(a.sr)
        self.cfg_error = "; ".join(self.cfg.errors())
        self.guard = TransientGuard(self.sr, self.np) \
            if getattr(a, "gate_mode", "adaptive") == "adaptive" else None
        self.eng = GrooveEngine(self.sr, self.cfg, self.np, live=True)
        self.state, self.message = "starting", ""
        self.errors = 0
        self.t_start = time.time()
        self.in_q = collections.deque()
        sim = bool(getattr(a, "simulate", ""))
        self.cal = "pending" if (self.guard is not None and getattr(a, "calib_burst", 0)
                                 and not sim) else "off"
        self.burst, self.burst_pos, self.cal_t_end = None, 0, None
        self.wait_start = bool(getattr(a, "wait_start", 1)) and not sim
        self.start_req = False
        self.rec_on = False
        self.t_rec = None
        self.rec = None
        self.rec_error = ""
        self.live_phase = "calibrating" if self.cal == "pending" else \
            ("armed" if self.wait_start else "recording")
        self.in_pk = self.in_pk_max = 0.0
        self.in_clips = self.in_over = self.out_under = self.q_max = 0
        self.in_rms_db = -120.0
        self.sim_out = []
        if not self.cfg_error and self.cfg.save_mode != "off":
            sd_ = os.path.abspath(self.cfg.save_dir or ".")
            if session and (sd_ == os.path.abspath(session) or
                            sd_.startswith(os.path.abspath(session) + os.sep)):
                self.cfg_error = "the save folder must be outside the session folder"
        if self.live_phase == "recording" and not self.cfg_error:
            self._start_recording()

    def _open_recorder(self):
        cfg = self.cfg
        if cfg.save_mode == "off":
            return
        self.eng.capture_layers = cfg.save_mode in ("layers", "all")
        try:
            self.rec = Recorder(self.sr, save_kinds(cfg.save_mode), cfg.save_dir or ".",
                                layer_delay=self.eng.latency,
                                meta=dict(mode="live" + (" (simulated input)"
                                                         if getattr(self.a, "simulate", "") else ""),
                                          settings=cfg.describe(), seed=cfg.seed,
                                          started=time.strftime("%Y-%m-%d %H:%M:%S")))
        except Exception as ex:                              # noqa: BLE001
            self.rec = None
            self.rec_error = str(ex)
            self.message = "SAVE FAILED to start: %s" % ex

    def _start_recording(self):
        """START: an empty memory, the clocks at zero (worker thread)"""
        self.rec_on = False
        eng = GrooveEngine(self.sr, self.cfg, self.np, live=True)
        eng.guard = self.guard
        self.in_q.clear()
        if self.guard is not None:
            self.guard.start_recording()
        self.eng = eng
        self.t_rec = time.time()
        self._open_recorder()
        self.live_phase = "recording"
        self.rec_on = True

    def monitor_pairs(self):
        pk, self.in_pk = self.in_pk, 0.0
        return [("live_phase", self.live_phase), ("in_peak_db", fnum(db(pk), 1)),
                ("in_rms_db", fnum(self.in_rms_db, 1)), ("in_clips", self.in_clips),
                ("in_overflows", self.in_over), ("out_underflows", self.out_under),
                ("backlog", len(self.in_q)), ("backlog_max", self.q_max),
                ("callback_errors", self.errors),
                ("rec_seconds", fnum(time.time() - self.t_rec, 1) if self.t_rec else "0"),
                ("save_mode", self.cfg.save_mode),
                ("save_seconds", fnum(max(self.rec.frames.values() or [0]) / float(self.sr), 1)
                 if self.rec else "0"),
                ("save_error", (self.rec.error if self.rec else self.rec_error).replace("\n", " "))]

    def status(self):
        if not self.session:
            return
        pairs = [("state", self.state), ("message", self.message), ("version", VERSION),
                 ("heartbeat", "%.3f" % time.time())]
        if self.state in ("running", "stopping", "stopped"):
            pairs += self.monitor_pairs()
            pairs += self.eng.status_pairs()
            pairs += self.guard.status() if self.guard is not None else [("gate_mode", "off")]
            pairs.append(("calibration", self.cal))
        write_kv_retry(os.path.join(self.session, "status.txt"), pairs)

    def _in_cb(self, indata, frames, tinfo, st):
        np = self.np
        try:
            if st and getattr(st, "input_overflow", False):
                self.in_over += 1
            pk = float(np.max(np.abs(indata))) if frames else 0.0
            self.in_pk = max(self.in_pk, pk)
            self.in_pk_max = max(self.in_pk_max, pk)
            if pk >= 0.999:
                self.in_clips += int(np.sum(np.abs(indata) >= 0.999))
            x = indata[:, 0] if indata.shape[1] == 1 else indata.mean(axis=1)
            self.in_rms_db = db(float(np.sqrt(np.mean(x * x)))) if frames else -120.0
            self.in_q.append((np_copy(x), time.time()))
            if self.rec_on and self.rec is not None:
                self.rec.push("Input", x[:, None])
        except Exception:                                    # noqa: BLE001
            self.errors += 1

    def _out_cb(self, outdata, frames, tinfo, st):
        np = self.np
        try:
            if st and getattr(st, "output_underflow", False):
                self.out_under += 1
            if self.cal == "playing":
                y = np.zeros((frames, 2))
                part = self.burst[self.burst_pos:self.burst_pos + frames]
                y[:len(part)] = part
                self.burst_pos += frames
                if self.burst_pos >= len(self.burst):
                    self.cal, self.cal_t_end = "tail", time.time()
            elif not self.rec_on:
                y = np.zeros((frames, 2))
            else:
                y = self.eng.render(frames)
                if self.rec is not None:
                    self.rec.push("Mix", y)
                    ll = self.eng.last_layers
                    if ll is not None:
                        for f, nm in enumerate(FAMILIES):
                            self.rec.push(nm, ll[:, 2 * f:2 * f + 2])
            if self.guard is not None:
                self.guard.push_out(y, time.time())
            if outdata.shape[1] == 1:
                outdata[:, 0] = (0.5 * (y[:, 0] + y[:, 1])).astype(np.float32)
            else:
                outdata[:, 0] = y[:, 0]
                outdata[:, 1] = y[:, 1]
                if outdata.shape[1] > 2:
                    outdata[:, 2:] = 0
        except Exception:                                    # noqa: BLE001
            self.errors += 1
            outdata[:] = 0

    def _worker_step(self):
        """microphone blocks: guard, then detector (never in a callback)"""
        if len(self.in_q) > self.q_max:
            self.q_max = len(self.in_q)
        while self.in_q:
            x, t = self.in_q.popleft()
            if self.guard is not None:
                self.guard.process(x, t)
            if self.rec_on:
                self.eng.dry_in(x)
                self.eng.feed(x)
        g = self.guard
        if g is None:
            return
        if self.cal == "pending":
            self.burst = calibration_burst(self.sr)
            self.burst_pos = 0
            self.cal = "playing"
        elif self.cal == "tail" and time.time() - self.cal_t_end > GATE_MAX_DELAY_S + 0.5:
            n = int((len(self.burst) / float(self.sr) + GATE_MAX_DELAY_S + 0.5) / g.hop_s)
            ok = g.gate.calibrate(n)
            self.cal = "done" if ok else "failed"
            if self.wait_start:
                self.live_phase = "armed"
            else:
                self._start_recording()

    def _requests(self):
        """START / FREEZE / CLEAR from the Praat Demo window (files)"""
        s = self.session
        if not s:
            return ""
        p = os.path.join(s, "start.request")
        if self.live_phase == "armed" and os.path.exists(p):
            self.start_req = True
        for nm in ("freeze.request", "clear.request"):
            p = os.path.join(s, nm)
            if os.path.exists(p):
                try:
                    with open(p, encoding="utf-8", errors="replace") as fh:
                        v = fh.read().strip()
                    os.remove(p)
                except OSError:
                    continue
                if self.rec_on:
                    if nm.startswith("freeze"):
                        self.eng.req_freeze = (v != "0") if v in ("0", "1") \
                            else (not self.eng.mem.frozen)
                    else:
                        self.eng.req_clear = True
        if os.path.exists(os.path.join(s, "stop.request")):
            return "stopped by the user"
        return ""

    def _simulate(self, stop_ev):
        """--simulate file.wav: the file plays the microphone (no speakers)"""
        import soundfile as sf
        np = self.np
        x, sr = sf.read(self.a.simulate, dtype="float64", always_2d=True)
        x = x.mean(axis=1)
        blk = LIVE_IN_BLOCK
        i = 0
        t0 = time.time()
        while not stop_ev.is_set():
            seg = x[i:i + blk]
            if len(seg) < blk:
                seg = np.concatenate([seg, np.zeros(blk - len(seg))])
            self.in_q.append((seg, time.time()))
            self._worker_step()
            y = self.eng.render(blk)
            if self.guard is not None:
                self.guard.push_out(y, time.time())
            if self.rec is not None:
                self.rec.push("Mix", y)
                self.rec.push("Input", seg[:, None])
                ll = self.eng.last_layers
                if ll is not None:
                    for f, nm in enumerate(FAMILIES):
                        self.rec.push(nm, ll[:, 2 * f:2 * f + 2])
            if getattr(self.a, "sim_out", ""):
                self.sim_out.append(y)
            i += blk
            wait = t0 + i / float(sr) / max(self.a.sim_speed, 0.1) - time.time()
            if wait > 0:
                time.sleep(wait)

    def console_draw(self):
        e = self.eng
        if self.live_phase != "recording":
            head = ("CALIBRATING - the calibration sound plays; stay quiet"
                    if self.live_phase == "calibrating" else
                    "READY - press Enter to START (the memory is empty)")
            rows = ["Groove Memory Delay %s" % VERSION, head,
                    "input peak %6.1f dBFS" % db(self.in_pk)]
        else:
            sz = e.mem.sizes()
            rows = ["Groove Memory Delay %s   %.1f s   %s   in %5.1f dB  out %5.1f dB   %s"
                    % (VERSION, e.t / float(self.sr), self.cfg.describe(), e.det.in_db, e.out_db,
                       "FROZEN" if e.mem.frozen else ""),
                    "memory Low %d  Mid %d  High %d / %d    detected %d accepted %d   "
                    "persistence %.2f   (Ctrl+C stops)" % (sz[0], sz[1], sz[2], e.mem.cap,
                                                           e.n_det, e.n_acc, e.gp_now), ""]
            for f in range(3):
                for ch in range(e.rh.nch):
                    r = "".join(e.rows[f][ch])
                    p = e.pos[f]
                    rows.append("%-6s %s |%s|" % (FAMILIES[f], "LR"[ch] if e.rh.nch == 2 else " ",
                                                   r[:p] + "^" + r[p + 1:]))
            rows += ["", "digits = sounded (velocity), o = programmed but silent, + = to come"]
        sys.stdout.write("\x1b[H\x1b[J" + "\n".join(rows) + "\n")
        sys.stdout.flush()

    def run(self):
        a = self.a
        stop_ev = threading.Event()
        streams = []
        sim = None
        if self.cfg_error:
            return self.finish("error", self.cfg_error)
        try:
            if getattr(a, "simulate", ""):
                sim = threading.Thread(target=self._simulate, args=(stop_ev,), daemon=True)
            else:
                import sounddevice as sd
                in_dev = resolve_device(sd, a.device, "input")
                out_dev = resolve_device(sd, a.output_device, "output")
                info = (sd.query_devices(out_dev) if out_dev is not None
                        else sd.query_devices(kind="output"))
                och = 2 if int(info.get("max_output_channels", 2)) >= 2 else 1
                streams = [sd.InputStream(samplerate=self.sr, channels=1, dtype="float32",
                                          blocksize=LIVE_IN_BLOCK, device=in_dev,
                                          callback=self._in_cb),
                           sd.OutputStream(samplerate=self.sr, channels=och, dtype="float32",
                                           blocksize=LIVE_OUT_BLOCK, latency="high",
                                           device=out_dev, callback=self._out_cb)]
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot open audio devices: %s" % ex)

        def worker():
            while not stop_ev.is_set():
                try:
                    self._worker_step()
                    if self.start_req and self.live_phase == "armed":
                        self.start_req = False
                        self._start_recording()
                except Exception:                            # noqa: BLE001
                    self.errors += 1
                time.sleep(0.005)
        wk = threading.Thread(target=worker, daemon=True) if sim is None else None
        try:
            for s in streams:
                s.start()
            if wk:
                wk.start()
            if sim:
                sim.start()
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot start audio: %s" % ex)
        self.state = "running"
        if self.console and os.name == "nt":
            os.system("")
        if self.console and self.wait_start:
            def ask():
                try:
                    sys.stdin.readline()
                except Exception:                            # noqa: BLE001
                    pass
                self.start_req = True
            threading.Thread(target=ask, daemon=True).start()
        reason, state = "", "stopped"
        t_status = t_draw = 0.0
        try:
            while True:
                time.sleep(0.05)
                now = time.time()
                reason = self._requests()
                if not reason and self.session and a.heartbeat:
                    try:
                        beat = os.path.getmtime(os.path.join(self.session, "praat_alive.txt"))
                    except OSError:
                        beat = self.t_start
                    if now - beat > HEARTBEAT_TIMEOUT_S:
                        reason = "Praat stopped responding (no heartbeat)"
                if not reason and a.session_minutes > 0 and \
                        now - self.t_start > 60 * a.session_minutes:
                    reason = "session length reached (%g min)" % a.session_minutes
                if not reason and sim is not None and not sim.is_alive():
                    reason, state = "simulation ended", "error"
                if not reason and getattr(a, "sim_seconds", 0) > 0 and \
                        self.eng.t / float(self.sr) >= a.sim_seconds:
                    reason = "simulation length reached"
                if reason:
                    break
                if now - t_status >= 0.1:
                    self.status()
                    t_status = now
                if self.console and now - t_draw >= 0.25:
                    self.console_draw()
                    t_draw = now
        except KeyboardInterrupt:
            reason = "stopped (Ctrl+C)"
        self.state, self.message = "stopping", reason
        self.status()
        stop_ev.set()
        for s in streams:
            try:
                s.stop()
                s.close()
            except Exception:                                # noqa: BLE001
                pass
        if sim is not None:
            sim.join(5)
        if wk is not None:
            wk.join(2)
        return self.finish(state, reason)

    def finish(self, state, reason):
        self.state, self.message = state, reason
        rec_lines = []
        if self.rec is not None:
            self.rec.close(extra_meta=dict(stopped=reason))
            rec_lines = self.rec.summary()
            if self.rec.error:
                self.message = reason = reason + " | SAVE ERROR: " + self.rec.error
        elif self.rec_error:
            rec_lines = ["save_error=" + self.rec_error]
        if self.cfg.save_log and self.t_rec:
            try:
                folder = self.rec.folder if self.rec is not None else \
                    os.path.abspath(self.cfg.save_dir or ".")
                os.makedirs(folder, exist_ok=True)
                base = self.rec.base if self.rec is not None else \
                    "GrooveMemory_%s" % time.strftime("%Y%m%d_%H%M%S")
                write_logs(self.eng, folder, base + "_")
                rec_lines.append("saved_log=" + os.path.join(folder, base))
            except OSError as ex:
                rec_lines.append("save_error=log: %s" % ex)
        if getattr(self.a, "sim_out", "") and self.sim_out:
            import soundfile as sf
            sf.write(self.a.sim_out, self.np.concatenate(self.sim_out).astype(self.np.float32),
                     self.sr, subtype="FLOAT")
        if self.session:
            try:
                write_logs(self.eng, self.session)
            except OSError:
                pass
            L = ["mode=live", "state=" + state, "reason=" + reason,
                 "seconds=%.1f" % (time.time() - self.t_start),
                 "callback_errors=%d" % self.errors,
                 "start=%s" % ("pressed" if self.t_rec else "never"),
                 "recorded_seconds=%.1f" % ((time.time() - self.t_rec) if self.t_rec else 0.0),
                 "input_peak_max_db=%.1f" % db(self.in_pk_max),
                 "input_clipped_samples=%d" % self.in_clips,
                 "input_overflows=%d" % self.in_over, "output_underflows=%d" % self.out_under,
                 "backlog_max_blocks=%d" % self.q_max] + self.eng.summary_lines() + \
                [self.guard.summary() if self.guard is not None else "gate mode=off",
                 "calibration=" + self.cal] + rec_lines + ["end=1"]
            try:
                write_text_atomic(os.path.join(self.session, "summary.txt"), "\n".join(L) + "\n")
            except OSError:
                pass
            self.status()
        if self.console:
            print("\n%s: %s" % (state.upper(), reason))
            for line in self.eng.summary_lines():
                print("  " + line)
        return 0 if state != "error" else 1


# ============================================================
# probe / devices / check / launch / serve / run / cleanup
# (the Call & Response / Bolero session protocol)
# ============================================================
def cmd_serve(args):
    if not os.path.isdir(args.session):
        return 1
    try:
        _boot_status(args.session, "starting", "loading numpy / scipy")
        import_dsp()
        if not args.simulate:
            _boot_status(args.session, "starting", "loading sounddevice")
            import sounddevice                              # noqa: F401
    except Exception as ex:                                 # noqa: BLE001
        _boot_status(args.session, "error", "missing Python package: %s" % ex)
        return 1
    try:
        rc = Live(args, session=args.session).run()
    except Exception as ex:                                 # noqa: BLE001
        import traceback
        _boot_status(args.session, "error", "engine crashed: %s | %s" % (
            ex, traceback.format_exc().replace("\n", " | ")[-500:]))
        rc = 1
    if os.path.exists(os.path.join(args.session, "cleanup.pending")) and \
            safe_session_dir(args.session):
        time.sleep(0.5)
        remove_tree(args.session)
    return rc


def cmd_run(args):
    try:
        import_dsp()
        if not args.simulate:
            import sounddevice                              # noqa: F401
    except Exception as ex:                                 # noqa: BLE001
        print("Missing Python package: %s\npip install numpy scipy soundfile sounddevice" % ex)
        return 1
    args.heartbeat = 0
    return Live(args, session=None, console=True).run()


def cmd_check(args):
    """tone on the output, 3 s input level, playback (same devices / rate)"""
    lines = []
    if args.out:
        def print(*a):                                       # noqa: A001
            lines.append(" ".join(str(x) for x in a))
            write_text_atomic(args.out, "\n".join(lines) + "\n")
    try:
        import numpy as np
        import sounddevice as sd
    except Exception as ex:                                  # noqa: BLE001
        print("Missing Python package: %s" % ex)
        return 1
    try:
        din = resolve_device(sd, args.device, "input")
        dout = resolve_device(sd, args.output_device, "output")
        iin = sd.query_devices(din if din is not None else sd.default.device[0])
        iout = sd.query_devices(dout if dout is not None else sd.default.device[1])
    except Exception as ex:                                  # noqa: BLE001
        print("Device error: %s" % ex)
        return 1
    sr = int(args.sr)
    och = 2 if int(iout["max_output_channels"]) >= 2 else 1
    print("INPUT : %s" % iin["name"])
    print("OUTPUT: %s" % iout["name"])
    print("rate used: %d Hz" % sr)
    rc = 0
    try:
        print("\n1) TONE: 440 Hz, 1 s, -12 dBFS on the output")
        t = np.arange(sr) / float(sr)
        tone = 0.25 * np.sin(2 * np.pi * 440 * t) * np.minimum(1, np.minimum(t, 1 - t) / 0.02)
        sd.play(np.tile(tone[:, None], (1, och)).astype(np.float32), sr, device=dout, blocking=True)
    except Exception as ex:                                  # noqa: BLE001
        print("   OUTPUT FAILED: %s" % ex)
        rc = 1
    try:
        print("\n2) RECORD: play now for 3 s (short articulated gestures) ...")
        x = sd.rec(int(3 * sr), samplerate=sr, channels=1, device=din, dtype="float32",
                   blocking=True)[:, 0].astype(np.float64)
        pk = float(np.max(np.abs(x))) if len(x) else 0.0
        rms = float(np.sqrt(np.mean(x * x))) if len(x) else 0.0
        print("   input peak %.1f dBFS, rms %.1f dBFS" % (db(pk), db(rms)))
        if pk < 1e-4:
            print("   -> NO SIGNAL: wrong input device / channel, or the gain is at zero")
        cfg = Config(argparse.Namespace())
        det = OnsetDetector(sr, cfg, np)
        det.write(x)
        det.flush_all()
        print("   events detected in the 3 s: %d" % len(det.take()))
        print("\n3) PLAYBACK of the recording (raised to -12 dBFS peak) ...")
        y = x * (0.25 / pk) if pk > 1e-4 else x
        sd.play(np.tile(y[:, None], (1, och)).astype(np.float32), sr, device=dout, blocking=True)
    except Exception as ex:                                  # noqa: BLE001
        print("   INPUT FAILED: %s" % ex)
        rc = 1
    return rc


def cmd_probe(args):
    found, missing = [], []
    mods = ["numpy", "scipy", "soundfile"] + (["sounddevice"] if args.live else [])
    for m in mods:
        try:
            __import__(m)
            found.append(m)
        except Exception as ex:                              # noqa: BLE001
            missing.append("%s (%s)" % (m, str(ex).split("\n")[0][:80]))
    write_kv_atomic(args.out, [("status", "ok" if not missing else "missing"),
                               ("python", sys.executable), ("version", sys.version.split()[0]),
                               ("engine_version", VERSION), ("found", " ".join(found)),
                               ("missing", "; ".join(missing))])
    return 0


def cmd_devices(args):
    try:
        import sounddevice as sd
        d0 = sd.default.device if sd.default.device else (None, None)
        li, lo = [], []
        for i, d in enumerate(sd.query_devices()):
            if d["max_input_channels"] > 0:
                li.append("%s%3d  %-40s in:%d" % ("*" if i == d0[0] else " ", i, d["name"][:40],
                                                  d["max_input_channels"]))
            if d.get("max_output_channels", 0) > 0:
                lo.append("%s%3d  %-40s out:%d" % ("*" if i == d0[1] else " ", i, d["name"][:40],
                                                   d["max_output_channels"]))
        text = ("Audio input devices (* = default):\n" + "\n".join(li) +
                "\n\nAudio output devices (* = default):\n" + "\n".join(lo) +
                "\n\nEnter the index or part of the name in Input_device / Output_device.\n")
        rc = 0
    except Exception as ex:                                  # noqa: BLE001
        text, rc = "Could not query audio devices: %s\n" % ex, 1
    if args.out:
        write_text_atomic(args.out, text)
    else:
        print(text)
    return rc


def pid_alive(pid):
    try:
        pid = int(pid)
    except (TypeError, ValueError):
        return False
    if pid <= 0:
        return False
    if sys.platform.startswith("win"):
        import ctypes
        from ctypes import wintypes
        k32 = ctypes.windll.kernel32
        h = k32.OpenProcess(0x1000, False, pid)
        if not h:
            return False
        code = wintypes.DWORD()
        ok = k32.GetExitCodeProcess(h, ctypes.byref(code))
        k32.CloseHandle(h)
        return bool(ok) and code.value == 259
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    except OSError:
        return False
    return True


def proc_start_token(pid):
    try:
        pid = int(pid)
        if sys.platform.startswith("win"):
            import ctypes
            from ctypes import wintypes
            k32 = ctypes.windll.kernel32
            h = k32.OpenProcess(0x1000, False, pid)
            if not h:
                return ""
            try:
                c, e, k, u = (wintypes.FILETIME() for _ in range(4))
                if not k32.GetProcessTimes(h, ctypes.byref(c), ctypes.byref(e),
                                           ctypes.byref(k), ctypes.byref(u)):
                    return ""
                return "w%d" % ((c.dwHighDateTime << 32) | c.dwLowDateTime)
            finally:
                k32.CloseHandle(h)
        if os.path.exists("/proc/%d/stat" % pid):
            with open("/proc/%d/stat" % pid) as fh:
                raw = fh.read()
            return "l" + raw[raw.rindex(")") + 2:].split()[19]
        out = subprocess.run(["ps", "-o", "lstart=", "-p", str(pid)], capture_output=True,
                             text=True, timeout=5).stdout.strip()
        return ("m" + out.replace(" ", "_")) if out else ""
    except Exception:                                        # noqa: BLE001
        return ""


def owner_alive(info):
    pid = info.get("pid")
    if not pid or not pid_alive(pid):
        return False
    tok = info.get("start", "")
    if not tok:
        return True
    now = proc_start_token(pid)
    return (not now) or now == tok


def remove_tree(path, attempts=40, delay=0.25):
    for _ in range(attempts):
        if not os.path.exists(path):
            return []
        for dp, dn, fn in os.walk(path, topdown=False):
            for n in fn:
                try:
                    os.remove(os.path.join(dp, n))
                except OSError:
                    pass
            for d in dn:
                try:
                    os.rmdir(os.path.join(dp, d))
                except OSError:
                    pass
        try:
            os.rmdir(path)
        except OSError:
            pass
        if not os.path.exists(path):
            return []
        time.sleep(delay)
    left = []
    for dp, _, fn in os.walk(path):
        left += [os.path.join(dp, n) for n in fn]
    return left or [path]


def safe_session_dir(path):
    return os.path.basename(os.path.normpath(path)).startswith(SESSION_PREFIX) and \
        os.path.isdir(path)


def cmd_cleanup(args):
    sess = args.session
    say = print if args.report else (lambda *a, **k: None)

    def done(rc, line):
        say(line)
        sys.stdout.flush()
        return 0 if args.report else rc
    if not os.path.exists(sess):
        return done(0, "CLEANUP OK files=0")
    if not safe_session_dir(sess):
        return done(2, "CLEANUP INCOMPLETE: refused (not a session folder): %s" % sess)
    info = read_kv(os.path.join(sess, "launch.txt"))
    t0 = time.time()
    while owner_alive(info) and time.time() - t0 < args.wait:
        time.sleep(0.1)
    if owner_alive(info):
        try:
            write_text_atomic(os.path.join(sess, "cleanup.pending"), "remove on exit\n")
        except OSError:
            pass
        return done(1, "CLEANUP INCOMPLETE: engine still running (pid %s) - it removes %s "
                       "when it exits" % (info.get("pid"), sess))
    n = sum(len(f) for _, _, f in os.walk(sess))
    left = remove_tree(sess)
    if left:
        return done(1, "CLEANUP INCOMPLETE: %s" % "; ".join(left[:8]))
    return done(0, "CLEANUP OK files=%d" % n)


def cmd_cleanup_stale(args):
    now = time.time()
    try:
        names = os.listdir(args.base)
    except OSError:
        names = []
    for name in names:
        p = os.path.join(args.base, name)
        try:
            if name.startswith(SESSION_PREFIX + "probe_") and os.path.isfile(p):
                if now - os.path.getmtime(p) > 120:
                    os.remove(p)
                continue
            if not (name.startswith(SESSION_PREFIX) and os.path.isdir(p)):
                continue
            info = read_kv(os.path.join(p, "launch.txt"))
            if info.get("pid") and owner_alive(info):
                continue
            if now - os.path.getmtime(p) > (600 if info.get("pid") else 12 * 3600):
                remove_tree(p, 8, 0.25)
        except OSError:
            pass
    return 0


def cmd_launch(rest):
    if len(rest) >= 2 and rest[0] == "--args-file":
        try:
            rest = read_args_file(rest[1])
        except (OSError, ValueError) as ex:
            sess = os.path.dirname(os.path.abspath(rest[1]))
            if os.path.isdir(sess):
                _boot_status(sess, "error", "cannot read the engine arguments: %s" % ex)
            return 2
    if "--session" not in rest:
        return 2
    sess = rest[rest.index("--session") + 1]
    argv = [sys.executable, os.path.abspath(__file__), "serve"] + list(rest)
    kw = dict(stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
              stderr=subprocess.DEVNULL, close_fds=True, cwd=sess)
    if sys.platform.startswith("win"):
        kw["creationflags"] = 0x00000008 | 0x00000200 | 0x08000000
    else:
        kw["start_new_session"] = True
    try:
        p = subprocess.Popen(argv, **kw)
    except Exception as ex:                                  # noqa: BLE001
        _boot_status(sess, "error", "cannot start the engine process: %s" % ex)
        return 1
    try:
        write_kv_atomic(os.path.join(sess, "launch.txt"),
                        [("pid", p.pid), ("start", proc_start_token(p.pid)),
                         ("python", sys.executable)])
    except OSError:
        pass
    return 0


def _boot_status(sess, state, message):
    try:
        write_kv_retry(os.path.join(sess, "status.txt"),
                       [("state", state), ("message", message), ("version", VERSION)])
    except Exception:                                        # noqa: BLE001
        pass


def _serve_boot(argv):
    if len(argv) < 2 or argv[1] != "serve" or "--session" not in argv:
        return None
    try:
        sess = argv[argv.index("--session") + 1]
        if not os.path.isdir(sess):
            sys.exit(0)
        sys.stderr = open(os.path.join(sess, "engine_stderr.txt"), "a",
                          encoding="utf-8", buffering=1)
        if sys.stdout is None:
            sys.stdout = sys.stderr
        _boot_status(sess, "starting", "Python %s started" % sys.version.split()[0])
        return sess
    except Exception:                                        # noqa: BLE001
        return None


# ============================================================
# self-test (objective engineering checks only - no listening claims)
# ============================================================
def _resonate(x, sr, f, bw):
    import scipy.signal as ss
    r = math.exp(-math.pi * bw / sr)
    th = 2 * math.pi * f / sr
    return ss.lfilter([1.0 - r], [1.0, -2 * r * math.cos(th), r * r], x)


def _noise_band(sr, dur, lo, hi, rng):
    import numpy as np
    n = max(1, int(dur * sr))
    X = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / sr)
    X[(f < lo) | (f > min(hi, 0.45 * sr))] = 0
    y = np.fft.irfft(X, n)
    return y / (np.max(np.abs(y)) + 1e-12)


def _env(n, sr, a, r):
    import numpy as np
    e = np.ones(n)
    na, nr = min(n, max(1, int(a * sr))), min(n, max(1, int(r * sr)))
    e[:na] = np.linspace(0, 1, na)
    e[n - nr:] *= np.linspace(1, 0, nr)
    return e


def _vowel(sr, dur, f0, formants, rng):
    import numpy as np
    n = int(dur * sr)
    ph = np.cumsum(np.full(n, f0 / sr))
    src = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    src = np.convolve(src, np.exp(-np.arange(int(0.004 * sr)) / (0.001 * sr)), "same")
    src += 0.02 * rng.standard_normal(n)
    y = np.zeros(n)
    for (f, bw, a) in formants:
        y += a * _resonate(src, sr, f, bw)
    return y / (np.max(np.abs(y)) + 1e-12)


def _gesture(kind, sr, rng, level=0.4):
    """short test gestures (synthetic - NOT a substitute for real recordings)"""
    import numpy as np
    if kind == "low":                                   # a low thump
        t = np.arange(int(0.22 * sr)) / float(sr)
        y = np.sin(2 * np.pi * (50 + 70 * np.exp(-t * 30)) * t) * np.exp(-t * 14)
    elif kind == "mid":                                 # a pizzicato-like pluck
        t = np.arange(int(0.35 * sr)) / float(sr)
        f0 = float(rng.choice([392.0, 523.0, 659.0]))
        y = sum((0.6 ** h) * np.sin(2 * np.pi * f0 * (h + 1) * t) * np.exp(-t * (8 + 3 * h))
                for h in range(5))
        y *= np.minimum(1, t / 0.002)
    elif kind == "high":                                # a short noisy hiss / consonant
        y = _noise_band(sr, 0.07, 5000, 15000, rng) * \
            np.exp(-np.arange(int(0.07 * sr)) / (0.015 * sr))
    elif kind == "click":                               # 2 ms broadband click
        y = _noise_band(sr, 0.002, 200, 15000, rng)
    else:                                               # a short vowel with a consonant
        y = np.concatenate([_noise_band(sr, 0.03, 1500, 7000, rng) * 0.4 *
                            np.exp(-np.arange(int(0.03 * sr)) / (0.008 * sr)),
                            _vowel(sr, 0.18, float(rng.uniform(110, 160)),
                                   [(700, 90, 1.0), (1200, 110, 0.6), (2500, 160, 0.25)], rng)])
    y = y / (np.max(np.abs(y)) + 1e-12) * level
    return y * _env(len(y), sr, 0.0005, 0.01)


def _sequence(sr, total, times, kinds, rng, noise=1e-4, level=0.4):
    import numpy as np
    x = noise * rng.standard_normal(int(total * sr))
    for t, k in zip(times, kinds):
        y = _gesture(k, sr, rng, level)
        i = int(t * sr)
        m = min(len(y), len(x) - i)
        x[i:i + m] += y[:m]
    return x


def _speech(sr, rng, phrases=3, level=0.35):
    """synthetic speech-like material (NOT speech): words of 1-3 syllables
    (consonant noise + vowel), syllables joined by short closures (a dip, not
    silence), words separated by 150-300 ms, phrases by ~700 ms"""
    import numpy as np
    vow = [[(700, 90, 1.0), (1200, 110, 0.6), (2500, 160, 0.25)],
           [(300, 60, 1.0), (2250, 120, 0.5), (3000, 180, 0.3)],
           [(500, 80, 1.0), (900, 100, 0.6), (2500, 160, 0.2)]]
    parts, marks = [], []
    t = 0.3
    parts.append(np.zeros(int(t * sr)))
    for _p in range(phrases):
        ph0 = t
        for _w in range(int(rng.integers(3, 6))):
            for s in range(int(rng.integers(1, 4))):
                c = _noise_band(sr, 0.04, 2000, 7000, rng) * 0.3 * \
                    np.exp(-np.arange(int(0.04 * sr)) / (0.012 * sr))
                d = float(rng.uniform(0.12, 0.22))
                v = _vowel(sr, d, float(rng.uniform(110, 170)), vow[int(rng.integers(0, 3))], rng)
                v = v * _env(len(v), sr, 0.015, 0.04)
                syl = np.concatenate([c, v]) * level
                marks.append(("syl", t))
                parts.append(syl)
                t += len(syl) / float(sr)
                gap = np.full(int(0.035 * sr), 0.0)
                parts.append(gap)
                t += len(gap) / float(sr)
            g = float(rng.uniform(0.15, 0.3))
            parts.append(np.zeros(int(g * sr)))
            t += int(g * sr) / float(sr)
        marks.append(("phrase", ph0, t))
        parts.append(np.zeros(int(0.7 * sr)))
        t += int(0.7 * sr) / float(sr)
    x = np.concatenate(parts)
    return x + 1e-4 * rng.standard_normal(len(x)), marks


def _bowed(sr, rng, n=6, level=0.3):
    import numpy as np
    parts = [np.zeros(int(0.2 * sr))]
    for _ in range(n):
        d = float(rng.uniform(1.0, 1.8))
        tt = np.arange(int(d * sr)) / float(sr)
        f0 = float(rng.choice([147.0, 196.0, 220.0, 262.0]))
        y = sum((0.6 ** h) * np.sin(2 * np.pi * f0 * (h + 1) * tt + 0.3 * np.sin(2 * np.pi * 5 * tt))
                for h in range(6))
        parts.append(level * y / np.max(np.abs(y)) * _env(len(tt), sr, 0.08, 0.15))
        parts.append(np.zeros(int(float(rng.uniform(0.1, 0.4)) * sr)))
    x = np.concatenate(parts)
    return x + 1e-4 * rng.standard_normal(len(x))


def _figures(sr, rng, n=6):
    """short articulated instrumental figures: 3-5 plucks 120-180 ms apart"""
    times, kinds = [], []
    t = 0.2
    for _ in range(n):
        for _k in range(int(rng.integers(3, 6))):
            times.append(t)
            kinds.append("mid")
            t += float(rng.uniform(0.12, 0.18))
        t += float(rng.uniform(0.6, 1.0))
    return _sequence(sr, t + 1.0, times, kinds, rng)


def _diag(e, sr):
    """the per-preset quantities of the comparison table"""
    acc = [c for c in e.cands if c.verdict == 1]
    cap = sorted((c.end - c.start) / sr * 1000 for c in acc)
    ply = sorted(h["played"] / sr * 1000 for h in e.hits if h["sounded"])
    q = lambda v: "%4.0f/%4.0f/%4.0f/%4.0f" % (v[0], v[len(v) // 2], sum(v) / len(v), v[-1]) \
        if v else "   -/   -/   -/   -"                                     # noqa: E731
    sc = [0, 0, 0, 0]
    for x in cap:
        sc[scale_of(x / 1000.0)] += 1
    fam = [sum(1 for c in acc if c.fam == f) for f in range(3)]
    rej = sum(e.n_rej.values()) + e.n_silent_by.get("polyphony", 0)
    return ("%3d  %s  %s  %4.2f  %2d/%2d/%2d  %2d/%2d/%2d/%2d  %s" % (
        e.n_det, q(cap), q(ply), e.voice_samples / float(max(1, e.t)), fam[0], fam[1], fam[2],
        sc[0], sc[1], sc[2], sc[3],
        "rejected %d, skipped (polyphony) %d, hybrid duplicates dropped %d" % (
            sum(e.n_rej.values()), e.n_silent_by.get("polyphony", 0),
            sum(t.n_dropped for t in e.det.trk))), rej)


def _A(**kw):
    d = dict(seed=11, persistence=60.0, out_mode="natural")
    d.update(kw)
    return argparse.Namespace(**d)


def _P(preset, **kw):
    """a preset's values (as the CLI / Praat load them) + overrides"""
    d = dict(PRESETS[preset])
    d.update(preset=preset, seed=11, out_mode="natural")
    d.update(kw)
    return argparse.Namespace(**d)


def _leak_scene(sr, perf, cfg, protect=True, coupling_db=-20.0, cal=False, seed=5):
    """the engine in a simulated room (PRELIMINARY - not a real room): the
    loudspeakers leak into the microphone (25 ms, coupling, 250 ms darker
    reverberant tail).  Blocks of 256 samples (< the 25 ms path: causal).
    Returns (engine, guard, leak signal)."""
    import numpy as np
    rng = np.random.default_rng(seed)
    n = len(perf)
    ir = np.zeros(int(0.3 * sr))
    cg = 10 ** (coupling_db / 20.0)
    ir[int(0.025 * sr)] = cg
    k0 = int(0.03 * sr)
    tail = rng.standard_normal(len(ir) - k0) * 0.16 * cg * np.exp(-np.arange(len(ir) - k0) /
                                                                  (0.06 * sr))
    ir[k0:] += np.convolve(tail, np.ones(4) / 4.0, "same")
    eng = GrooveEngine(sr, cfg, np, live=True)
    gd = TransientGuard(sr, np) if protect else None
    blk = 256
    L = len(ir)
    n_cal = 0
    if cal and gd is not None:
        burst = calibration_burst(sr).astype(np.float64)
        n_cal = (len(burst) + int((GATE_MAX_DELAY_S + 0.5) * sr)) // blk * blk + blk
        ob = np.zeros(n_cal + L)
        for i in range(0, n_cal, blk):
            y = np.zeros((blk, 2))
            part = burst[i:i + blk]
            y[:len(part)] = part
            te = (i + blk) / float(sr)
            gd.push_out(y, te)
            ob[i:i + blk] = 0.5 * (y[:, 0] + y[:, 1])
            hist = ob[max(0, i - L + 1):i + blk]
            if len(hist) < L + blk - 1:
                hist = np.concatenate([np.zeros(L + blk - 1 - len(hist)), hist])
            gd.process(np.convolve(hist, ir, "valid")[:blk] + 1e-4 * rng.standard_normal(blk), te)
        gd.gate.calibrate(int((len(burst) / float(sr) + GATE_MAX_DELAY_S + 0.5) / gd.hop_s))
    if gd is not None:
        gd.start_recording()
        eng.guard = gd
    omono = np.zeros(n + L)
    leak = np.zeros(n)
    for i in range(0, n, blk):
        m = min(blk, n - i)
        hist = omono[max(0, i - L + 1):i + m]
        if len(hist) < L + m - 1:
            hist = np.concatenate([np.zeros(L + m - 1 - len(hist)), hist])
        lk = np.convolve(hist, ir, "valid")[:m]
        leak[i:i + m] = lk
        te = (i + m + n_cal) / float(sr)
        y = eng.render(m)                       # exists before the microphone hears it
        omono[i:i + m] = 0.5 * (y[:, 0] + y[:, 1])
        mic = perf[i:i + m] + lk
        if gd is not None:
            gd.push_out(y, te)
            gd.process(mic, te)
        eng.feed(mic)
    return eng, gd, leak


def praat_frontend():
    """Groove_Memory_Delay*.praat next to the engine or in ../Vector Chain
    (GMD_PRAAT=<path> names it); the one with this engine's version first"""
    import re
    import glob
    here = os.path.dirname(os.path.abspath(__file__))
    cands = []
    if os.environ.get("GMD_PRAAT"):
        cands.append(os.environ["GMD_PRAAT"])
    for d in (os.path.join(here, "..", "Vector Chain"), here):
        cands += sorted(glob.glob(os.path.join(d, "Groove_Memory_Delay*.praat")))

    def ver(path):
        try:
            m = re.search(r'version\$ = "([^"]+)"', open(path, encoding="utf-8").read())
            return m.group(1) if m else ""
        except OSError:
            return ""
    cands.sort(key=lambda q: 0 if ver(q) == VERSION else 1)
    for c in cands:
        if os.path.isfile(c):
            return c
    return None


def cmd_self_test(args):
    import tempfile
    np = import_dsp()
    import soundfile as sf
    sr = 22050
    res = []
    T0 = time.time()

    def check(name, ok, info=""):
        res.append((name, bool(ok), info))
        print("%s  %s%s" % ("PASS" if ok else "FAIL", name, ("  [" + info + "]") if info else ""))
        sys.stdout.flush()

    def render(x, block=512, **kw):
        cfg = Config(_A(**kw))
        return offline_render(x, sr, cfg, block=block)

    rng = np.random.default_rng(3)

    # ---------------- 1 silence / empty memory ----------------
    x = 1e-4 * rng.standard_normal(3 * sr)
    y, _, e, info = render(x)
    check("silence: no event, no sound, natural end = the source",
          e.n_det == 0 and float(np.max(np.abs(y))) == 0.0 and abs(info["out_s"] - 3.0) < 1e-9
          and e.n_silent_by["pool empty"] == e.n_silent and e.n_sounded == 0,
          "events %d, output peak %.1e, %.3f s, %d programmed hits silent (pool empty)"
          % (e.n_det, float(np.max(np.abs(y))), info["out_s"], e.n_silent))

    # ---------------- 2 isolated impulses ----------------
    pos = [0.4123, 0.9871, 1.6034, 2.2219, 2.9002]
    x = np.zeros(int(3.5 * sr))
    for p in pos:
        x[int(p * sr)] = 0.8
    cfg = Config(_A())
    det = OnsetDetector(sr, cfg, np)
    det.write(x)
    det.write(np.zeros(sr))
    evs = det.take()
    errs = [(ev.onset - int(p * sr)) / float(sr) * 1000 for ev, p in zip(evs, pos)]
    inside = all(ev.start <= int(p * sr) < ev.end for ev, p in zip(evs, pos))
    peak_ok = all(abs(float(np.max(np.abs(ev.samples))) - 0.8) < 1e-12 for ev in evs)
    check("isolated impulses: each detected once, onset within 1 ms, impulse inside its event "
          "at full value", len(evs) == 5 and max(abs(v) for v in errs) <= 1.0 and inside and peak_ok,
          "%d of 5, onset error %s ms" % (len(evs), ", ".join("%+.2f" % v for v in errs)))

    # ---------------- 3 very short transients ----------------
    pos = [0.3, 0.75, 1.21, 1.68, 2.1, 2.55]
    x = _sequence(sr, 3.0, pos, ["click"] * 6, rng)
    det = OnsetDetector(sr, cfg, np)
    det.write(x)
    det.write(np.zeros(sr // 2))
    evs = det.take()
    found = sum(1 for p in pos if any(abs(ev.onset / float(sr) - p) < 0.003 for ev in evs))
    durs = [ev.end - ev.start for ev in evs]
    check("very short transients (2 ms clicks): detected within 3 ms, kept >= Min_event_ms",
          found == 6 and len(evs) == 6 and min(durs) >= det.min_ev,
          "%d of 6, %d events, shortest %.1f ms" % (found, len(evs), 1000 * min(durs) / sr))

    # ---------------- 4 sustained sounds ----------------
    t = np.arange(4 * sr) / float(sr)
    env = np.minimum(1, t / 0.02) * np.minimum(1, (4 - t) / 0.05)
    tone = 0.3 * np.sin(2 * np.pi * 220 * t + 0.4 * np.sin(2 * np.pi * 5.5 * t)) * env
    tone += 0.1 * np.sin(2 * np.pi * 440 * t + 0.8 * np.sin(2 * np.pi * 5.5 * t)) * env
    noise = 0.2 * _noise_band(sr, 4.0, 300, 6000, rng) * env
    cresc = 0.3 * np.sin(2 * np.pi * 330 * t) * (t / 4.0) ** 2
    cnt = []
    for sig in (tone, noise, cresc):
        d = OnsetDetector(sr, cfg, np)
        d.write(np.concatenate([1e-4 * rng.standard_normal(sr // 2), sig,
                                1e-4 * rng.standard_normal(sr // 2)]))
        d.flush_all()
        cnt.append(len(d.take()))
    check("sustained sounds do not retrigger (vibrato tone / noise band / slow crescendo)",
          cnt[0] <= 2 and cnt[1] <= 2 and cnt[2] <= 2,
          "events: tone %d, noise %d, crescendo %d (the entry itself may count once; the end "
          "of a tone may count once)" % tuple(cnt))

    # ---------------- 5 closely spaced events ----------------
    pairs = [(0.4, 0.44), (1.2, 1.28), (2.0, 2.09)]
    times = [p for pr in pairs for p in pr]
    x = _sequence(sr, 3.0, times, ["click"] * 6, rng)
    d = OnsetDetector(sr, cfg, np)
    d.write(x)
    d.write(np.zeros(sr // 2))
    evs = d.take()
    on = [ev.onset / float(sr) for ev in evs]
    near = lambda v: any(abs(o - v) < 0.004 for o in on)                       # noqa: E731
    ok5 = near(0.4) and not near(0.44) and near(1.2) and near(1.28) and near(2.0) and near(2.09)
    e12 = [ev for ev in evs if abs(ev.onset / float(sr) - 1.2) < 0.004]
    e13 = [ev for ev in evs if abs(ev.onset / float(sr) - 1.28) < 0.004]
    bound = e12 and e13 and e12[0].end <= e13[0].start + 1
    check("closely spaced events: 40 ms apart = one (Min_inter_onset 60 ms), 80 / 90 ms = two; "
          "the first ends where the next begins", ok5 and bound,
          "onsets %s" % ", ".join("%.3f" % o for o in on))

    # ---------------- 6 spectral classification ----------------
    kinds = ["low", "mid", "high"] * 4
    times = [0.3 + 0.45 * i for i in range(len(kinds))]
    x = _sequence(sr, 6.0, times, kinds, rng)
    y, _, e, _i = render(x, classify="fixed")
    fams = {}
    for ev in e.cands:
        k = min(range(len(times)), key=lambda q: abs(times[q] - ev.onset / float(sr)))
        fams.setdefault(kinds[k], []).append(FAMILIES[ev.fam])
    okc = all(set(fams.get(k, [])) == {nm} for k, nm in (("low", "Low"), ("mid", "Mid"),
                                                          ("high", "High")))
    check("fixed classification (Groove Creator ratios): thump -> Low, pluck -> Mid, hiss -> High",
          okc, "; ".join("%s: %s" % (k, "/".join(sorted(set(v)))) for k, v in fams.items()))
    cl = Classifier(Config(_A()), np)
    r_ok = [cl._fixed(type("E", (), {"ratios": r})())[0] for r in
            ((0.6, 0.3, 0.1), (0.3, 0.3, 0.4), (0.3, 0.5, 0.2), (0.45, 0.3, 0.25))]
    check("fixed rules match Groove Creator (low > .55, else high > .35, else mid > .40; the "
          "rest -> nearest)", r_ok[:3] == [0, 2, 1] and r_ok[3] in (0, 1, 2),
          "results %s" % r_ok)
    # adaptive on one instrument: plucks from 98 Hz to 1568 Hz
    cfg_a = Config(_A(classify="adaptive"))
    cla = Classifier(cfg_a, np)
    fams_a, bnds = [], []
    for k in range(30):
        f0 = 98.0 * 2 ** (4.0 * ((k * 7) % 30) / 29.0)
        tt = np.arange(int(0.2 * sr)) / float(sr)
        s = sum((0.5 ** h) * np.sin(2 * np.pi * f0 * (h + 1) * tt) for h in range(4)) * \
            np.exp(-tt * 10)
        ev = Event(samples=s)
        event_features(ev, sr, cfg_a, np)
        fams_a.append(cla.classify(ev)[0])
        bnds.append(cla.boundaries_hz())
    first3 = bnds[2]
    check("adaptive classification: one instrument spread over Low / Mid / High; stable after "
          "3 events; boundaries ordered >= 1/2 octave apart",
          set(fams_a) == {0, 1, 2} and all(b[1] / b[0] >= 2 ** 0.499 for b in bnds)
          and 80 < first3[0] < first3[1] < 8000,
          "families %d/%d/%d, boundaries after 3 events %.0f / %.0f Hz, after 30 %.0f / %.0f Hz"
          % (fams_a.count(0), fams_a.count(1), fams_a.count(2), first3[0], first3[1],
             bnds[-1][0], bnds[-1][1]))

    # ---------------- 7 extraction / attack preservation ----------------
    x = _sequence(sr, 2.0, [0.5, 1.2], ["mid", "low"], rng)
    d = OnsetDetector(sr, cfg, np)
    d.write(x)
    d.write(np.zeros(sr // 2))
    evs = d.take()
    diffs = []
    for ev in evs:
        a = int(DET_FADE_IN_S * sr) + 1
        b = len(ev.samples) - int(min(DET_FADE_OUT_S * sr, 0.25 * len(ev.samples))) - 1
        diffs.append(float(np.max(np.abs(ev.samples[a:b] - x[ev.start + a:ev.start + b]))))
    pre_ok = all(ev.onset - ev.start == d.pre for ev in evs)
    check("event extraction: samples identical to the input between the 1 ms fade-in and the "
          "10 ms fade-out; Pre_onset_ms kept before the onset", len(evs) == 2 and
          max(diffs) == 0.0 and pre_ok,
          "max difference %.1e, pre-onset %.1f ms" % (max(diffs), 1000 * d.pre / sr))

    # ---------------- 8 memory capacity and replacement ----------------
    def mkev(i, cent, edb, fam=0, dur=0.1):
        ev = Event(id=i, samples=np.zeros(10))
        ev.fam, ev.centroid, ev.energy_db = fam, cent, edb
        ev.z = (math.log2(cent), edb / 12.0, math.log2(dur))
        return ev
    ok8 = True
    info8 = []
    for mode in MEMORY_MODES[:3]:
        m = Memory(Config(_A(memory_mode=mode, capacity=8, half_life=1.0)), sr)
        mx = 0
        for i in range(1, 51):
            m.insert(mkev(i, 200 + 10 * i, -20), i * sr // 10)
            mx = max(mx, m.sizes()[0])
        ids = sorted(e.id for e in m.pool(0))
        info8.append("%s max %d kept %s" % (mode, mx, ids))
        ok8 &= mx == 8
        if mode in ("immediate", "forgetting"):
            ok8 &= ids == list(range(43, 51))
    m = Memory(Config(_A(memory_mode="accumulation", capacity=8)), sr)
    for i in range(1, 9):
        m.insert(mkev(i, 1000 + i, -20), i)
    m.insert(mkev(99, 8000, -5), 20)                   # a new kind of event
    m.insert(mkev(100, 1000.5, -20), 30)               # one more of the common kind
    keep = sorted(e.id for e in m.pool(0))
    ok8 &= 99 in keep and 100 in keep and len(keep) == 8
    info8.append("accumulation keeps the distinct event: %s" % keep)
    m = Memory(Config(_A(memory_mode="immediate", capacity=8)), sr)
    for i in range(1, 9):
        m.insert(mkev(i, 300, -20), i)
    newest = sum(1 for k in range(2000) if m.select(0, urand(5, k), 10).id >= 7) / 2000.0
    m = Memory(Config(_A(memory_mode="forgetting", capacity=8, half_life=0.5)), sr)
    for i in range(1, 9):
        m.insert(mkev(i, 300, -20), i * sr // 2)
    fresh = sum(1 for k in range(2000) if m.select(0, urand(6, k), 9 * sr // 2).id >= 7) / 2000.0
    ok8 &= newest > 0.8 and fresh > 0.7
    info8.append("P(one of the 2 newest): immediate %.2f, forgetting %.2f" % (newest, fresh))
    check("memory: bounded in every mode; immediate / forgetting replace the oldest; "
          "accumulation keeps diversity; selection follows the mode", ok8, " | ".join(info8))

    # ---------------- 9 freeze and clear ----------------
    times = [0.2 + 0.3 * i for i in range(20)]
    x = _sequence(sr, 8.0, times, (["low", "mid", "high"] * 7)[:20], rng)
    cfg9 = Config(_A(persistence=100.0, out_mode="fixed", out_s=8.0, density=100.0,
                     event_ms=300.0, max_event_ms=300.0))
    eng = GrooveEngine(sr, cfg9, np)
    eng.src_end = len(x)
    blk = 256
    sizes_at, outs = [], []
    t_clear = int(6.0 * sr)
    live_voices = None
    for i in range(0, len(x), blk):
        if i == int(3.0 * sr) // blk * blk:
            eng.req_freeze = True
            frozen_sizes = None
        eng.feed(x[i:i + blk])
        if i >= t_clear and live_voices is None and \
                any(v.start < i and v.start + v.n > i + blk + int(0.03 * sr) for v in eng.voices):
            eng.req_clear = True
            t_clear = i
            live_voices = sum(1 for v in eng.voices if v.start + v.n > i)
        y = eng.render(blk)
        outs.append(y)
        if eng.mem.frozen and frozen_sizes is None:
            frozen_sizes = list(eng.mem.sizes())
        sizes_at.append(list(eng.mem.sizes()))
    y = np.concatenate(outs)
    i35, i59 = int(3.3 * sr) // blk, int(5.9 * sr) // blk
    still = sizes_at[i59] == sizes_at[i35]
    refused = sum(1 for k, v in eng._mem_action.items() if v[0] == "frozen")
    after = y[t_clear + eng.latency:t_clear + eng.latency + int(0.03 * sr)]
    late = y[t_clear + eng.latency + int(0.8 * sr):]
    check("freeze: no event enters (refused and logged), the groove keeps playing; clear: the "
          "memory empties, sounding events finish, then silence",
          still and refused > 0 and float(np.max(np.abs(y[int(3.5 * sr):int(5.9 * sr)]))) > 0.05
          and sum(sizes_at[-1]) == 0 and live_voices and float(np.max(np.abs(after))) > 0
          and float(np.max(np.abs(late))) == 0.0,
          "memory during freeze %s, %d events refused; %d voices sounding at CLEAR, peak just "
          "after %.3f, from 0.8 s after %.1e" % (sizes_at[i35], refused, live_voices,
                                                 float(np.max(np.abs(after))) if len(after) else 0,
                                                 float(np.max(np.abs(late))) if len(late) else 0))

    # ---------------- 10 rhythmic scheduling accuracy (sample clock) ----------------
    imp = np.zeros(int(1.0 * sr))
    imp[int(0.2 * sr)] = 0.9
    x = np.concatenate([imp, 1e-5 * rng.standard_normal(int(4 * sr))])
    cfg10 = Config(_A(tempo=133.0, persistence=100.0, out_mode="fixed", out_s=5.0,
                      attack_ms=0.0, density=100.0, pattern=5, stereo=0, spread=0.0,
                      levelling=0.0, accent=0.0))
    y, _, e, _i = offline_render(x, sr, cfg10, block=300)
    sounded = [h for h in e.hits if h["sounded"]]
    exact = all(h["onset"] == int(round(h["g"] * e.step_len)) for h in e.hits)
    # where does each played impulse land in the audio?
    mono = y[:, 0] + y[:, 1]
    errs = []
    for h in sounded:
        a = h["onset"]
        if a + 64 < len(mono):
            seg = np.abs(mono[a - 8:a + 64])
            errs.append(int(np.argmax(seg)) - 8)
    far = [abs(int(round(g * e.step_len)) - g * e.step_len) for g in (10 ** 5, 10 ** 6, 10 ** 7)]
    check("scheduling: every onset = round(g x step) samples; the played attacks (impulses, "
          "10 ms pre-onset audio before them) peak exactly there in the audio; no drift after "
          "10^7 steps",
          exact and errs and max(abs(v) for v in errs) == 0 and max(far) <= 0.5,
          "%d hits checked in the audio, offsets %s samples; rounding at 10^7 steps %.2f samples"
          % (len(errs), sorted(set(errs)), max(far)))

    # ---------------- 11 polymetric cycles ----------------
    cfg11 = Config(_A(rhythm_mode="polymetric", poly_cycles="16,12,10", rhythmic=0.0, pattern=1,
                      density=70.0))
    rh = Rhythm(cfg11, np)
    seqs = []
    for f in range(3):
        s = [bool(rh.hit[f][0][g % rh.L[f]]) for g in range(240)]
        seqs.append(s)
    per = []
    for f in range(3):
        L = rh.L[f]
        per.append(all(seqs[f][g] == seqs[f][g + L] for g in range(240 - L)))
    comp = [tuple(seqs[f][g] for f in range(3)) for g in range(240)]
    period = next(p for p in range(1, 241) if all(comp[g] == comp[g % p] for g in range(240)))
    minp = [next(p for p in range(1, rh.L[f] + 1) if rh.L[f] % p == 0 and
                 all(seqs[f][g] == seqs[f][g % p] for g in range(240))) for f in range(3)]
    lcm = minp[0]
    for p_ in minp[1:]:
        lcm = lcm * p_ // math.gcd(lcm, p_)
    check("polymetric: Low / Mid / High repeat on their own cycles (16 / 12 / 10 steps); the "
          "composite repeats only after the LCM of the families' periods", all(per) and
          period == lcm and lcm > max(rh.L) and all(any(s) for s in seqs),
          "family periods %s steps, composite period %d steps, hits per cycle %s" %
          (minp, period, [int(rh.hit[f][0].sum()) for f in range(3)]))

    # ---------------- 12 swing / humanisation without drift ----------------
    cfg12 = Config(_A(swing=60.0, humanize_ms=8.0, tempo=97.0, density=100.0, pattern=5))
    e12 = GrooveEngine(sr, cfg12, np)
    sw = int(round(0.6 * e12.step_len / 3.0))
    offs_ev, offs_od, hum_ok = [], [], True
    for g in (0, 1, 2, 3, 1000, 1001, 50000, 50001, 777777, 777778):
        S = e12.S(g)
        on = S + (sw if g % 2 else 0) + int(round((2 * urand(cfg12.seed, T_HUM, g, 0, 0) - 1)
                                                   * e12.hum))
        (offs_od if g % 2 else offs_ev).append(on - S)
        hum_ok &= S == int(round(g * e12.step_len))
    check("swing + humanisation are offsets from the exact grid: bounded at every step, never "
          "accumulated", hum_ok and all(abs(o) <= e12.hum for o in offs_ev) and
          all(abs(o - sw) <= e12.hum for o in offs_od),
          "swing %d samples; even-step offsets %s; odd-step offsets %s (humanize +-%d)"
          % (sw, offs_ev, offs_od, e12.hum))

    # ---------------- 13 independent timbral / rhythmic evolution ----------------
    def evo(re_, te_, mode="metric"):
        cfg = Config(_A(rhythmic=re_, timbral=te_, rhythm_mode=mode, memory_mode="freeze",
                        persistence=100.0, bars=1, density=60.0, stereo=0))
        eng = GrooveEngine(sr, cfg, np)
        for f in range(3):                                 # a fixed memory: 5 events per family
            for k in range(5):
                ev = Event(id=100 * f + k + 1, samples=np.ones(50) * 0.1, onset=0, start=0)
                ev.fam = f
                ev.z = (10.0 + k, 0.0, 0.0)
                make_clip(ev, sr, cfg, np)
                eng.mem.pools[f][0].append(ev)
                ev.t_in = 0
        sigs, slot_ids = [], []
        L = eng.rh.L[0]
        for c in range(24):
            for _ in range(L):
                eng.render(int(eng.step_len) + 1)
            sigs.append(eng.rh.signature())
        rows = [h for h in eng.hits if h["sounded"]]
        by_cycle = collections.defaultdict(dict)
        for h in rows:
            by_cycle[h["cycle"]][(h["fam"], h["step"])] = h["ev"]
        chg_r = sum(1 for a, b in zip(sigs, sigs[1:]) if a != b) / float(len(sigs) - 1)
        same = tot = 0
        cs = sorted(by_cycle)
        for a, b in zip(cs, cs[1:]):
            for k, v in by_cycle[b].items():
                if k in by_cycle[a]:
                    tot += 1
                    same += by_cycle[a][k] == v
        chg_t = 1.0 - same / float(max(tot, 1))
        return chg_r, chg_t, eng
    r00 = evo(0, 0)
    r0t = evo(0, 100)
    rr0 = evo(100, 0)
    rrt = evo(100, 100)
    check("evolution: rhythm and timbre change independently (stable ostinato / changing timbre "
          "only / changing rhythm only / both)",
          r00[0] == 0 and r00[1] == 0 and r0t[0] == 0 and r0t[1] > 0.5 and rr0[0] > 0.8
          and rr0[1] == 0 and rrt[0] > 0.8 and rrt[1] > 0.5,
          "share of cycles with a new rhythm / of repeated slots with a new event: "
          "0/0 -> %.2f/%.2f, 0/100 -> %.2f/%.2f, 100/0 -> %.2f/%.2f, 100/100 -> %.2f/%.2f"
          % (r00[0], r00[1], r0t[0], r0t[1], rr0[0], rr0[1], rrt[0], rrt[1]))
    ev_lo = evo(30, 0, "evolving")
    rh = ev_lo[2].rh
    home = rh.home_hit
    jac = []
    sig_home = "".join("".join("1" if v else "0" for v in home[f][0]) for f in range(3))
    for sgn in [ev_lo[2].rh.signature()]:
        a = set(i for i, ch in enumerate(sig_home) if ch == "1")
        b = set(i for i, ch in enumerate(sgn) if ch == "1")
        jac.append(len(a & b) / float(max(1, len(a | b))))
    anchor = all(rh.hit[0][0][i] for i in range(0, rh.L[0], 4 * rh.spb) if home[0][0][i])
    check("evolving mode: the pattern mutates gradually (a few changes per cycle, the bar's first "
          "Low hit anchored, still related to the original after 24 cycles)",
          rh.n_mut > 0 and anchor and jac[0] >= 0.3,
          "%d mutations in 24 cycles, overlap with the original pattern %.2f"
          % (rh.n_mut, jac[0]))

    # ---------------- 14 persistence and decay ----------------
    times = [0.2 + 0.25 * i for i in range(12)]
    x = _sequence(sr, 3.2, times, (["low", "mid", "high"] * 4), rng)
    x = np.concatenate([x, 1e-4 * rng.standard_normal(int(40 * sr))])
    last = times[-1]
    out14 = {}
    for p in (0.0, 30.0, 100.0):
        y, _, e, info = render(x, persistence=p, out_mode="fixed", out_s=43.0, density=100.0)
        snd = [h for h in e.hits if h["sounded"]]
        t_last = max(h["onset"] for h in snd) / float(sr) if snd else 0
        g = [h["persist"] for h in e.hits if h["onset"] / float(sr) > last + 0.3]
        mono = all(b <= a + 1e-12 for a, b in zip(g, g[1:]))
        out14[p] = (t_last, mono)
    pt0 = Config(_A(persistence=0.0)).persistence_times()
    pt30 = Config(_A(persistence=30.0)).persistence_times()
    ok14 = out14[0.0][0] < last + 0.2 + pt0[0] + pt0[1] and out14[0.0][1] and \
        last + pt30[0] < out14[30.0][0] < last + 0.2 + sum(pt30) and out14[30.0][1] and \
        out14[100.0][0] > 42.0
    check("persistence: 0 %% fades the groove within ~2 s of the last event, 30 %% holds %.1f s "
          "then decays, 100 %% never decays; the gain never rises while the performer is silent"
          % pt30[0], ok14,
          "last sounding hit after the last event: %.2f s / %.2f s / %.2f s"
          % (out14[0.0][0] - last, out14[30.0][0] - last, out14[100.0][0] - last))
    c = Config(_A(persistence=100.0, out_mode="natural", tail_s=0.0))
    y, _, e, info = render(x[:int(4 * sr)], persistence=100.0, out_mode="natural", tail_s=3.0)
    check("offline Natural Completion: persistence 100 %% without a finite tail is refused; with "
          "Persistence_tail_s it ends after the tail", len(c.offline_errors()) == 1 and
          4.0 + 3.0 - 0.01 <= info["out_s"] <= 4.0 + 3.0 + 0.5,
          "refusal: %s | with a 3 s tail: %.2f s (%s)" % (c.offline_errors()[0][:60],
                                                          info["out_s"], info["end_reason"]))

    # ---------------- 15 overlapping events / 16 stereo + limiting ----------------
    times = [0.1 + 0.07 * i for i in range(40)]
    x = _sequence(sr, 4.0, times, (["low", "mid", "high", "voc"] * 10), rng, level=0.9)
    y, _, e, info = render(x, tempo=240.0, subdiv=6, density=100.0, pattern=5, event_ms=600.0,
                           max_event_ms=600.0, release_ms=100.0, wet_db=12.0, persistence=100.0,
                           out_mode="fixed", out_s=8.0, min_ioi_ms=40.0)
    check("many simultaneous events: voices capped, the sum limited to 0.95, nothing clipped",
          e.peak_all <= LIMIT_CEILING + 1e-9 and e.clipped == 0 and e.n_sounded > 300,
          "%d hits, peak %.4f, limiter %.1f dB, active %.0f %% of the time"
          % (e.n_sounded, e.peak_all, db(e.limiter.min_gain), 100 * e.limiter.share()))
    clip = 0.5 * np.hanning(400)
    perr = []
    for p in (-1.0, -0.7, 0.0, 0.35, 1.0):
        gl, gr = pan_gains(p)
        cfg = Config(_A(limiter=0))
        eng = GrooveEngine(sr, cfg, np)
        eng.voices = [Voice(10, clip, 1.0, gl, gr, 1)]
        yy = eng.render(500)
        perr.append(float(np.max(np.abs(yy[10:410, 0] ** 2 + yy[10:410, 1] ** 2 - clip ** 2))))
    x = _sequence(sr, 3.0, [0.2, 0.5, 0.9], ["low", "mid", "high"], rng)
    y0, _, e0, _i = render(x, stereo=1, spread=0.0)
    check("equal-power stereo: L^2 + R^2 = the event^2 at every pan; spread 0 -> L = R",
          max(perr) < 1e-12 and float(np.max(np.abs(y0[:, 0] - y0[:, 1]))) == 0.0 and
          e0.n_sounded > 0, "max power error %.1e at pans -1 / -0.7 / 0 / 0.35 / 1; spread 0: "
          "%d hits, max |L - R| %.1e" % (max(perr), e0.n_sounded,
                                          float(np.max(np.abs(y0[:, 0] - y0[:, 1])))))

    # ---------------- 17 / 18 simulated loudspeaker leakage ----------------
    sr_l = 16000
    rngl = np.random.default_rng(21)
    # the performer: three phrases of gestures, silent between them (the
    # groove keeps playing what it remembers)
    phr = [(0.3, 3.5), (9.0, 11.5), (17.0, 19.0)]
    gt, gk = [], []
    for a, b in phr:
        t = a
        while t < b:
            gt.append(t)
            gk.append(str(rngl.choice(["low", "mid", "high", "voc", "click"])))
            t += float(rngl.uniform(0.18, 0.45))
    perf = _sequence(sr_l, 24.0, gt, gk, rngl, level=0.35)
    quiet = [(3.5 + 0.6, 9.0), (11.5 + 0.6, 17.0), (19.0 + 0.6, 24.0)]
    leak_res = {}
    for mode, prot, cal in (("off", False, False), ("adaptive", True, False),
                            ("adaptive+cal", True, True)):
        cfgl = Config(_A(persistence=100.0, density=80.0, tempo=110.0, memory_mode="accumulation",
                         capacity=16, seed=4))
        eng, gd, leak = _leak_scene(sr_l, perf, cfgl, protect=prot, cal=cal)
        acc_q = [ev for ev in eng.cands if ev.verdict == 1 and
                 any(a <= ev.onset / float(sr_l) < b for a, b in quiet)]
        det_q = [ev for ev in eng.cands if any(a <= ev.onset / float(sr_l) < b for a, b in quiet)]
        perf_ev = [t for t in gt]
        hit_perf = 0
        late = 0
        for t in perf_ev:
            m = [ev for ev in eng.cands if abs(ev.onset / float(sr_l) - t) < 0.03]
            if any(ev.verdict == 1 for ev in m):
                hit_perf += 1
            if t > 5.0:
                late += 1
        over = [t for t in perf_ev if t > 5.0]
        acc_over = sum(1 for t in over if any(abs(ev.onset / float(sr_l) - t) < 0.03 and
                                              ev.verdict == 1 for ev in eng.cands))
        in_mem = eng.mem.events()
        self_mem = sum(1 for ev in in_mem if any(a <= ev.onset / float(sr_l) < b for a, b in quiet))
        leak_res[mode] = dict(det_q=len(det_q), acc_q=len(acc_q), perf=hit_perf, n=len(perf_ev),
                              over=acc_over, n_over=len(over), mem=len(in_mem), self_mem=self_mem,
                              learn=eng.n_rej["protection learning"], gd=gd)
    r0, r1, r2 = leak_res["off"], leak_res["adaptive"], leak_res["adaptive+cal"]
    check("leakage, protection OFF (reference): the groove's own sound enters the memory while "
          "the performer is silent", r0["acc_q"] > 5,
          "%d events accepted in the performer's silences, memory %d of which %d are the groove's "
          "own output" % (r0["acc_q"], r0["mem"], r0["self_mem"]))
    for nm, r in (("without", r1), ("with", r2)):
        check("leakage, protection ON %s calibration: leakage-only onsets rejected (<= 10 %% of "
              "those heard), the groove's own output <= 10 %% of the memory" % nm,
              r["acc_q"] <= max(1, 0.1 * r["det_q"]) and r["self_mem"] <= 0.1 * max(1, r["mem"]),
              "%d of %d onsets in the performer's silences accepted (off: %d); own output in "
              "memory %d of %d; %s" % (r["acc_q"], r["det_q"], r0["acc_q"], r["self_mem"],
                                       r["mem"], r["gd"].summary()))
        check("performer over playback (double-talk), protection ON %s calibration: gestures "
              "played while the groove sounds are accepted" % nm,
              r["over"] >= 0.8 * r["n_over"],
              "%d of %d gestures after the groove started accepted (all gestures %d of %d; "
              "%d rejected while the model was still learning)"
              % (r["over"], r["n_over"], r["perf"], r["n"], r["learn"]))

    # a long silence after one phrase: does the memory fill with its own output?
    gt2 = [0.3 + 0.3 * i for i in range(10)]
    perf2 = _sequence(sr_l, 75.0, gt2, (["low", "mid", "high", "voc", "click"] * 2), rngl,
                      level=0.35)
    lr = {}
    for prot in (False, True):
        cfgl = Config(_A(persistence=100.0, density=80.0, tempo=110.0, capacity=16, seed=8))
        eng, gd, _lk = _leak_scene(sr_l, perf2, cfgl, protect=prot, cal=False)
        acc = [ev.onset / float(sr_l) for ev in eng.cands if ev.verdict == 1 and
               ev.onset / float(sr_l) > 4.0]
        own = sum(1 for ev in eng.mem.events() if ev.onset / float(sr_l) > 4.0)
        lr[prot] = (sum(1 for t in acc if t < 39.5), sum(1 for t in acc if t >= 39.5), own,
                    sum(eng.mem.sizes()))
    check("70 s of performer silence (no calibration): with protection the groove's own output "
          "does not progressively populate the memory (second half <= 1 event, all <= 1/5 of "
          "protection off)",
          lr[False][2] > 10 and lr[True][1] <= 1 and
          lr[True][0] + lr[True][1] <= 0.2 * (lr[False][0] + lr[False][1]),
          "own events accepted 4-39.5 s / 39.5-75 s, own events in memory at the end: off "
          "%d / %d, %d of %d; on %d / %d, %d of %d" % (lr[False] + lr[True]))

    # ---------------- 19 determinism / 20 block-size independence ----------------
    times = sorted(float(v) for v in rng.uniform(0.1, 7.5, 28))
    x = _sequence(sr, 8.0, times, [str(k) for k in rng.choice(["low", "mid", "high", "voc"], 28)],
                  rng)
    kw = dict(seed=77, rhythm_mode="evolving", rhythmic=60.0, timbral=60.0, swing=30.0,
              humanize_ms=6.0, memory_mode="forgetting", half_life=3.0, persistence=40.0)
    ya, _, ea, ia = render(x, block=512, **kw)
    yb, _, eb, ib = render(x, block=512, **kw)
    yc, _, ec, ic = render(x, block=512, **dict(kw, seed=78))
    check("deterministic offline rendering: the same seed gives the same samples and decisions; "
          "another seed differs",
          ya.shape == yb.shape and float(np.max(np.abs(ya - yb))) == 0.0 and
          [h["ev"] for h in ea.hits] == [h["ev"] for h in eb.hits] and
          (ya.shape != yc.shape or float(np.max(np.abs(ya - yc))) > 0),
          "%.2f s, max difference %.1e (seed 78: %s)" % (ia["out_s"], float(np.max(np.abs(ya - yb))),
                                                         "differs"))
    diffs = []
    same_dec = True
    for blk in (64, 333, 1024, 4096):
        yy, _, ee, ii = render(x, block=blk, **kw)
        diffs.append(float(np.max(np.abs(yy - ya))) if yy.shape == ya.shape else float("inf"))
        same_dec &= [(h["g"], h["fam"], h["ev"], h["onset"]) for h in ee.hits] == \
            [(h["g"], h["fam"], h["ev"], h["onset"]) for h in ea.hits] and \
            [(c.id, c.onset, c.avail, c.fam) for c in ee.cands] == \
            [(c.id, c.onset, c.avail, c.fam) for c in ea.cands]
    check("independence from the block size (64 / 333 / 512 / 1024 / 4096 samples): identical "
          "events, availability times, decisions and samples", same_dec and max(diffs) < 1e-12,
          "max sample difference %s" % ", ".join("%.1e" % v for v in diffs))

    # ---------------- 23 the original groove algorithms ----------------
    def frac(pattern, beat, six, dens, fam_code, n=4000):
        return sum(1 for k in range(n) if get_hit_type(beat, six, pattern, dens,
                                                       Stream(9, pattern, beat, six, k)) == fam_code) \
            / float(n)
    g1 = [frac(1, 1, 1, 0.6, 1), frac(1, 2, 1, 0.6, 3), frac(1, 1, 3, 0.6, 2),
          frac(4, 3, 1, 0.6, 3), frac(5, 1, 1, 0.6, 2), frac(6, 3, 1, 0.6, 1)]
    want = [1.0, 0.8, 0.48, 0.6, 0.4 * 0.48, 0.3]
    check("getHitType port: probabilities equal Groove Creator's branches (kick on 1, snare "
          "density+0.2, hat on 8ths density x 0.8, half-time backbeat on 3, double-time hat "
          "fallback, sparse 0.3)", all(abs(a - b) < 0.03 for a, b in zip(g1, want)),
          "measured %s, expected %s" % ([round(v, 3) for v in g1], want))

    # ---------------- 21 graceful termination / session cleanup ----------------
    with tempfile.TemporaryDirectory() as tmp:
        sess = os.path.join(tmp, SESSION_PREFIX + "selftest")
        os.makedirs(sess)
        wav = os.path.join(tmp, "sim.wav")
        times = [0.2 + 0.3 * i for i in range(20)]
        sf.write(wav, _sequence(sr, 7.0, times, (["low", "mid", "high", "voc"] * 5), rng)
                 .astype(np.float32), sr)
        save = os.path.join(tmp, "saved")
        args_f = os.path.join(sess, "engine_args.txt")
        argl = ["--session", sess, "--simulate", wav, "--sim-speed", "4", "--sr", str(sr),
                "--heartbeat", "0", "--gate-mode", "off", "--save-mode", "all", "--save-dir",
                save, "--seed", "3", "--persistence", "100"]
        write_text_atomic(args_f, "\n".join(argl) + "\n#end\n")
        rc = cmd_launch(["--args-file", args_f])
        t_end = time.time() + 20
        st = {}
        sent = set()
        while time.time() < t_end:
            st = read_kv(os.path.join(sess, "status.txt"))
            el = float(st.get("elapsed", "0") or 0)
            if st.get("state") == "running" and el > 3.0 and "f" not in sent:
                write_text_atomic(os.path.join(sess, "freeze.request"), "1")
                sent.add("f")
            if st.get("state") == "running" and el > 4.0 and "c" not in sent:
                write_text_atomic(os.path.join(sess, "clear.request"), "1")
                sent.add("c")
            if st.get("state") == "running" and el > 5.0 and "s" not in sent:
                write_text_atomic(os.path.join(sess, "stop.request"), "stop")
                sent.add("s")
            if st.get("state") in ("stopped", "error"):
                break
            time.sleep(0.1)
        time.sleep(0.3)
        sm = read_kv(os.path.join(sess, "summary.txt"))
        files = sorted(os.listdir(save)) if os.path.isdir(save) else []
        wavs = [f for f in files if f.endswith(".wav")]
        parts = [f for f in files if f.endswith(".part") or "INCOMPLETE" in f]
        logs_ok = all(os.path.exists(os.path.join(sess, nm)) for nm in
                      ("events.tsv", "hits.tsv", "memory.tsv", "occupancy.tsv"))
        mem_log = open(os.path.join(sess, "memory.tsv")).read() if logs_ok else ""
        check("live session (simulated input, no audio hardware): launch -> running -> FREEZE -> "
              "CLEAR -> STOP -> stopped; logs, summary and saved files complete",
              rc == 0 and st.get("state") == "stopped" and sm.get("end") == "1" and logs_ok
              and "\tfreeze\t" in mem_log and "\tclear\t" in mem_log and len(wavs) == 5
              and not parts,
              "state %s (%s); saved %s" % (st.get("state"), st.get("message", "")[:40],
                                           ", ".join(f.split("_")[-1] for f in wavs)))
        r = subprocess.run([sys.executable, os.path.abspath(__file__), "cleanup", "--session",
                            sess, "--report"], capture_output=True, text=True, timeout=60)
        bad = os.path.join(tmp, "not_a_session")
        os.makedirs(bad)
        r2 = subprocess.run([sys.executable, os.path.abspath(__file__), "cleanup", "--session",
                             bad, "--report"], capture_output=True, text=True, timeout=60)
        check("session cleanup removes the session folder, and refuses any other folder",
              "CLEANUP OK" in r.stdout and not os.path.exists(sess) and os.path.isdir(bad)
              and "refused" in r2.stdout, r.stdout.strip() + " | " + r2.stdout.strip()[:60])
        # heartbeat: the engine stops itself when Praat stops answering
        sess2 = os.path.join(tmp, SESSION_PREFIX + "hb")
        os.makedirs(sess2)
        write_text_atomic(os.path.join(sess2, "praat_alive.txt"), "0")
        argl = ["--session", sess2, "--simulate", wav, "--sim-speed", "1", "--sr", str(sr),
                "--heartbeat", "1", "--gate-mode", "off"]
        env = dict(os.environ, GMD_HEARTBEAT_S="2")
        p = subprocess.Popen([sys.executable, os.path.abspath(__file__), "serve"] + argl, env=env,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            p.wait(30)
        except subprocess.TimeoutExpired:
            p.kill()
        st2 = read_kv(os.path.join(sess2, "status.txt"))
        check("heartbeat: without Praat's heartbeat the engine stops by itself",
              p.returncode == 0 and "heartbeat" in st2.get("message", ""),
              "%s: %s" % (st2.get("state"), st2.get("message")))


    # ================= v0.2: temporal scales =================
    import hashlib
    sr2 = 16000
    # ---- backward compatibility of Percussive Groove ----
    rngc = np.random.default_rng(1234)
    times = sorted(float(v) for v in rngc.uniform(0.1, 7.0, 30))
    kinds = [str(k) for k in rngc.choice(["low", "mid", "high", "voc", "click"], 30)]
    xc = _sequence(22050, 8.0, times, kinds, rngc)
    yc, _, ec, _i = offline_render(xc, 22050, Config(_A(seed=5, rhythm_mode="evolving",
                                                         rhythmic=40.0, swing=20.0,
                                                         humanize_ms=4.0)), block=512)
    fp = hashlib.sha256(yc.astype(np.float32).tobytes()).hexdigest()[:16]
    ap_ = build_parser()
    pr_ = PRESETS["percussive"]
    for _nm, sp in ap_._subparsers._group_actions[0].choices.items():
        sp.set_defaults(**{k: v for k, v in pr_.items() if k in {a.dest for a in sp._actions}})
    plain = vars(build_parser().parse_args(["render", "--input", "a", "--output", "b"]))
    perc = vars(ap_.parse_args(["render", "--input", "a", "--output", "b"]))
    same_def = all(plain[k] == perc[k] for k in pr_ if k in plain)
    check("Percussive Groove = v0.1.0: the same samples as the v0.1.0 engine (fingerprint of a "
          "v0.1.0 render) and the v0.1.0 command-line defaults",
          fp == V010_FINGERPRINT and same_def,
          "fingerprint %s (v0.1.0: %s), %d frames" % (fp, V010_FINGERPRINT, len(yc)))

    # ---- presets: defaults and overrides ----
    a1 = main_args(["render", "--input", "a", "--output", "b", "--preset", "syllabic"])
    a2 = main_args(["render", "--input", "a", "--output", "b", "--preset", "phrasal",
                    "--tempo", "77", "--play-mode", "fixed"])
    ok_p = all(getattr(a1, k) == v for k, v in PRESETS["syllabic"].items()) and \
        a2.tempo == 77.0 and a2.play_mode == "fixed" and a2.seg == "phrase" and \
        a2.max_event_ms == 4000.0 and a2.density == 25.0
    check("presets load their values as defaults; an explicit argument overrides only itself",
          ok_p, "syllabic: %d values; phrasal + --tempo 77 --play-mode fixed -> tempo %.0f, "
          "play %s, seg %s, density %.0f" % (len(PRESETS["syllabic"]), a2.tempo, a2.play_mode,
                                              a2.seg, a2.density))
    errs = [Config(_P(nm)).errors() for nm in PRESET_NAMES]
    check("every preset is valid as it stands", not any(errs), str([e_ for e_ in errs if e_]))

    # ---- speech-like material: capture vs playback ----
    rs = np.random.default_rng(31)
    xs, marks = _speech(sr2, rs, phrases=3)
    n_syl = sum(1 for m_ in marks if m_[0] == "syl")
    n_phr = sum(1 for m_ in marks if m_[0] == "phrase")
    y1, _, e1, _i = offline_render(xs, sr2, Config(_P("syllabic", play_mode="fixed",
                                                      event_ms=100.0)))
    cap1 = [(c.end - c.start) / sr2 for c in e1.cands if c.verdict == 1]
    ply1 = [h["played"] / sr2 for h in e1.hits if h["sounded"]]
    y0, _, e0, _i = offline_render(xs, sr2, Config(_P("percussive")))
    cap0 = [(c.end - c.start) / sr2 for c in e0.cands if c.verdict == 1]
    check("capture and playback are independent: syllabic units are stored whole while 100 ms "
          "of each is played; v0.1.0 coupling only in Percussive (legacy)",
          cap1 and ply1 and np.median(cap1) > 0.25 and max(ply1) <= 0.1 + 1e-9 and
          max(cap0) <= (150 + 10) / 1000.0 + 1e-9,
          "syllabic: captured median %.0f ms, max %.0f ms, played max %.0f ms; percussive: "
          "captured max %.0f ms" % (1000 * np.median(cap1), 1000 * max(cap1), 1000 * max(ply1),
                                    1000 * max(cap0)))

    # ---- syllabic segmentation ----
    y2, _, e2, _i = offline_render(xs, sr2, Config(_P("syllabic")))
    nacc = sum(1 for c in e2.cands if c.verdict == 1)
    nt = len([c for c in e0.cands])
    check("syllabic segmentation: about one unit per syllable (dips and pauses), fewer than the "
          "transient segmentation finds", 0.6 * n_syl <= nacc <= 1.3 * n_syl and nacc <= nt,
          "%d syllables in the material: syllabic %d units, transient %d events"
          % (n_syl, nacc, nt))

    # ---- multiple internal onsets in one gesture ----
    times = [0.3, 0.42, 0.55, 0.66, 2.0, 2.12, 2.25]
    xg = _sequence(sr2, 3.5, times, ["mid"] * 7, rs)
    cfg_g = Config(_P("gestural"))
    dg = OnsetDetector(sr2, cfg_g, np)
    dg.write(xg)
    dg.write(np.zeros(sr2))
    evg = dg.take()
    dt = OnsetDetector(sr2, Config(_P("percussive", min_ioi_ms=60.0)), np)
    dt.write(xg)
    dt.write(np.zeros(sr2))
    evt = dt.take()
    check("gesture segmentation: several attacks stay inside one event (4 + 3 plucks -> 2 "
          "gestures); transient segmentation cuts them apart",
          len(evg) == 2 and [e_.n_on for e_ in evg] == [4, 3] and len(evt) == 7,
          "gesture: %d events, internal onsets %s, durations %s ms; transient: %d events"
          % (len(evg), [e_.n_on for e_ in evg],
             [int(1000 * (e_.end - e_.start) / sr2) for e_ in evg], len(evt)))

    # ---- pause-based phrase segmentation ----
    dp = OnsetDetector(sr2, Config(_P("phrasal")), np)
    dp.write(xs)
    dp.write(np.zeros(2 * sr2))
    evp = dp.take()
    phr = [m_ for m_ in marks if m_[0] == "phrase"]
    hitp = sum(1 for (_l, a, b) in phr if any(abs(e_.onset / sr2 - a) < 0.06 and
                                              e_.end / sr2 >= b - 0.35 for e_ in evp))
    check("phrase segmentation: phrases end at pauses, not at internal onsets (Silence_gap_ms "
          "450 < phrase pause 700 ms; word gaps 150-300 ms stay inside)",
          hitp >= n_phr - 1 and len(evp) <= n_phr + 2 and all(e_.n_on > 3 for e_ in evp[:hitp]),
          "%d phrases in the material, %d events, %d found whole; internal onsets %s; durations %s s"
          % (n_phr, len(evp), hitp, [e_.n_on for e_ in evp],
             [round((e_.end - e_.start) / sr2, 2) for e_ in evp]))

    # ---- final partial events ----
    cut = xs[:int((phr[-1][1] + 1.0) * sr2)]
    yf, _, ef, inf_ = offline_render(cut, sr2, Config(_P("phrasal")))
    lastc = max((c for c in ef.cands), key=lambda c: c.onset, default=None)
    check("a final partial event (the source stops inside a phrase) is captured, stored and "
          "the render waits for it", lastc is not None and lastc.onset / sr2 > phr[-1][1] - 0.1
          and lastc.verdict == 1 and lastc.end >= len(cut) - sr2 * 0.05,
          "last event %.2f-%.2f s, source ends %.2f s, result %.2f s (%s)"
          % (lastc.onset / sr2, lastc.end / sr2, len(cut) / sr2, inf_["out_s"],
             inf_["end_reason"]) if lastc else "none")

    # ---- natural playback, events longer than the subdivision ----
    yb, _, eb, _i = offline_render(_bowed(sr2, rs), sr2, Config(_P("gestural", play_mode="natural",
                                                                   overlap="free", tempo=120.0,
                                                                   subdiv=4, limiter=0)))
    snd = [h for h in eb.hits if h["sounded"]]
    natural = all(h["played"] == h["cap"] for h in snd)
    longer = sum(1 for h in snd if h["played"] > eb.step_len)
    check("Natural playback: every event is played whole (no added limit, no stretch); events "
          "far longer than one 16th step extend over the following steps",
          snd and natural and longer == len(snd),
          "%d hits, all whole: %s, longer than a step (%.0f ms): %d, longest %.0f ms"
          % (len(snd), natural, 1000 * eb.step_len / sr2, longer,
             max(h["played"] for h in snd) / sr2 * 1000))

    # ---- overlap restrictions ----
    def maxpoly(e, fam=None):
        ev_ = sorted([(h["onset"], 1) for h in e.hits if h["sounded"] and (fam is None or
                                                                           h["fam"] == fam)] +
                     [(h["onset"] + h["played"], -1) for h in e.hits if h["sounded"] and
                      (fam is None or h["fam"] == fam)], key=lambda q: (q[0], q[1]))
        cur = mx = 0
        for _t, d_ in ev_:
            cur += d_
            mx = max(mx, cur)
        return mx
    xb = _bowed(sr2, rs, n=5)
    res_o = {}
    for ov, mv in (("free", 48), ("limited", 2), ("family", 1), ("mono", 1)):
        _y, _, eo, _i = offline_render(xb, sr2, Config(_P("gestural", play_mode="natural",
                                                          overlap=ov, max_voices=mv,
                                                          tempo=120.0, subdiv=4, density=100.0,
                                                          pattern=5)))
        res_o[ov] = (maxpoly(eo), max(maxpoly(eo, f) for f in range(3)),
                     eo.n_silent_by.get("polyphony", 0), eo.n_steal, eo.n_sounded)
    check("overlap: Free lets long events pile up; Limited (2) / Per-family (1) / Monophonic "
          "skip positions instead of cutting a sounding event",
          res_o["free"][0] > 2 and res_o["limited"][0] <= 2 and res_o["family"][1] <= 1 and
          res_o["mono"][0] <= 1 and res_o["mono"][2] > 0 and
          all(res_o[k][3] == 0 for k in ("limited", "family", "mono")),
          "most sounding at once / per family / positions skipped / events cut: " +
          "; ".join("%s %d/%d/%d/%d" % (k, v[0], v[1], v[2], v[3]) for k, v in res_o.items()))

    # ---- multiscale memory (hybrid) ----
    xm = np.concatenate([_figures(sr2, rs, 4), xs, _sequence(sr2, 3.0, [0.2 + 0.25 * i for i in
                                                                       range(10)],
                                                             ["low", "high"] * 5, rs)])
    ym, _, em, _i = offline_render(xm, sr2, Config(_P("hybrid", persistence=100.0,
                                                      out_mode="match")))
    tracks = [sum(len(em.mem.pool(f, t)) for f in range(3)) for t in range(3)]
    played_tr = [sum(1 for h in em.hits if h["sounded"] and h["tr"] == t) for t in range(3)]
    caps_ok = all(len(em.mem.pool(f, t)) <= em.mem.caps[t] for f in range(3) for t in range(3))
    check("hybrid: short, gestural and phrasal units in their own bounded pools from the same "
          "input; every scale sounds; one-attack gestures are not stored twice",
          all(tracks) and all(played_tr) and caps_ok and em.det.trk[1].n_dropped > 0,
          "in memory micro/gesture/phrase %s (caps %s), hits %s, duplicates dropped %d/%d"
          % (tracks, em.mem.caps, played_tr, em.det.trk[1].n_dropped, em.det.trk[2].n_dropped))

    # ---- context preservation ----
    def succ(ctx):
        cfg = Config(_P("syllabic", context=ctx, memory_mode="freeze", timbral=100.0,
                        persistence=100.0, overlap="free", stereo=0))
        eng = GrooveEngine(sr2, cfg, np)
        for k in range(24):                    # 24 events in source order, all families
            ev = Event(id=k + 1, samples=0.1 * np.ones(400), onset=k * sr2 // 2,
                       start=k * sr2 // 2, end=k * sr2 // 2 + 400)
            ev.fam = k % 3
            ev.z = (10.0 + k, 0.0, 0.0)
            make_clip(ev, sr2, cfg, np)
            ev.t_in = 0
            eng.mem.pools[ev.fam][0].append(ev)
        for _ in range(64 * 8):
            eng.render(int(eng.step_len) + 1)
        seq = [h["ev"] for h in eng.hits if h["sounded"]]
        on = {k + 1: k for k in range(24)}
        fw = sum(1 for a_, b_ in zip(seq, seq[1:]) if 0 < on[b_] - on[a_] <= 3)
        return fw / float(max(1, len(seq) - 1))
    c0, c50, c100 = succ(0.0), succ(50.0), succ(100.0)
    check("context preservation: the share of successive hits that move FORWARD through the "
          "source (within 3 events) rises with Context_preservation_percent",
          c0 < c50 < c100 and c100 > 0.8, "0 %% -> %.2f, 50 %% -> %.2f, 100 %% -> %.2f"
          % (c0, c50, c100))

    # ---- balanced family routing ----
    def routed(routing):
        cfg = Config(_P("phrasal", routing=routing, memory_mode="freeze", persistence=100.0,
                        overlap="free", pattern=6, seed=3))
        eng = GrooveEngine(sr2, cfg, np)
        for k in range(9):                     # 3 stored events per family
            ev = Event(id=k + 1, samples=0.1 * np.ones(400), onset=k * sr2 // 2,
                       start=k * sr2 // 2, end=k * sr2 // 2 + 400)
            ev.fam = k % 3
            ev.z = (10.0 + k, 0.0, 0.0)
            make_clip(ev, sr2, cfg, np)
            ev.t_in = 0
            eng.mem.pools[ev.fam][0].append(ev)
        for _ in range(8 * 64):
            eng.render(int(eng.step_len) + 1)
        pos = [(h["g"], h["fam"], h["ch"]) for h in eng.hits]
        by = [0, 0, 0]
        for h in eng.hits:
            if h["sounded"]:
                by[h["src"]] += 1
        nopos = [f for f in range(3) if not any(r.any() for r in eng.rh.hit[f])]
        return pos, by, nopos, eng.n_routed
    ps, bs, ns, _r = routed("strict")
    pb, bb, nb, rb = routed("balanced")
    check("family routing: with Sparse Minimal at quarter notes some families have no position; "
          "strict leaves their stored events silent, balanced lends them positions without "
          "changing the rhythm (the same positions)",
          ps == pb and ns and all(bs[f] == 0 for f in ns) and all(bb[f] > 0 for f in nb) and rb > 0,
          "families without positions %s; sounded per family strict %s, balanced %s "
          "(%d positions lent); positions identical %s" % (ns, bs, bb, rb, ps == pb))

    # ---- causality and block-size independence for the new modes ----
    def causal(e, sr_):
        byid = {c.id: c for c in e.cands}
        bad = 0
        for h in e.hits:
            if h["sounded"]:
                c = byid[h["ev"]]
                if c.avail > h["onset"] - e.hum - e.det.pre or c.avail < c.end:
                    bad += 1
        return bad
    bad = {nm: causal(offline_render(xm, sr2, Config(_P(nm, out_mode="match")))[2], sr2)
           for nm in ("syllabic", "gestural", "phrasal", "hybrid")}
    check("causal offline processing: no event sounds before it was completely captured and "
          "available (every preset)", not any(bad.values()), "violations %s" % bad)
    kw2 = dict(play_mode="variable", play_min_ms=80.0, play_max_ms=900.0, context=60.0,
               humanize_ms=5.0, swing=25.0, out_mode="match")
    ref, _, er_, _i = offline_render(xm, sr2, Config(_P("hybrid", **kw2)), block=512)
    dd, dec = [], True
    for blk in (97, 1024, 4000):
        yy, _, ee, _i = offline_render(xm, sr2, Config(_P("hybrid", **kw2)), block=blk)
        dd.append(float(np.max(np.abs(yy - ref))) if yy.shape == ref.shape else float("inf"))
        dec &= [(h["g"], h["ev"], h["played"]) for h in ee.hits] == \
            [(h["g"], h["ev"], h["played"]) for h in er_.hits]
    yr, _, _e, _i = offline_render(xm, sr2, Config(_P("hybrid", **kw2)), block=512)
    check("hybrid + variable playback + context: deterministic and independent of the block "
          "size (97 / 512 / 1024 / 4000)", dec and max(dd) < 1e-12 and
          float(np.max(np.abs(yr - ref))) == 0.0, "max difference %s"
          % ", ".join("%.1e" % v for v in dd))

    # ---- accurate scheduling of long events: the attack on the step ----
    imp = np.zeros(int(0.9 * sr2))
    imp[int(0.2 * sr2)] = 0.9
    imp[int(0.2 * sr2) + 1:int(0.7 * sr2)] += 0.05 * np.sin(np.arange(int(0.5 * sr2) - 1) * 0.3) * \
        np.exp(-np.arange(int(0.5 * sr2) - 1) / (0.1 * sr2))
    xi = np.concatenate([imp, 1e-5 * rs.standard_normal(4 * sr2)])
    yi, _, ei, _i = offline_render(xi, sr2, Config(_P("gestural", persistence=100.0,
                                                      out_mode="fixed", out_s=4.5, attack_ms=0.0,
                                                      overlap="free", density=100.0, pattern=5,
                                                      subdiv=4,
                                                      levelling=0.0, accent=0.0)))
    mono = yi[:, 0] + yi[:, 1]
    errs = []
    for h in ei.hits:
        if h["sounded"] and h["onset"] + 64 < len(mono):
            errs.append(int(np.argmax(np.abs(mono[h["onset"] - 8:h["onset"] + 64]))) - 8)
    check("gestural events (25 ms pre-onset, natural length): each attack peaks exactly on its "
          "step", errs and max(abs(v) for v in errs) == 0,
          "%d hits, offsets %s samples" % (len(errs), sorted(set(errs))))

    # ---- bounded memory in a prolonged session ----
    import gc
    srb = 8000
    rb = np.random.default_rng(77)
    cfgb = Config(_P("hybrid", mem_mb=4.0, capacity=8, persistence=100.0))
    eng = GrooveEngine(srb, cfgb, np)
    eng.limiter = None
    blk = 800
    n_blocks = int(600 * srb / blk)                       # 10 minutes of dense input
    peak_live = 0
    seg = _sequence(srb, 6.0, [0.1 + 0.11 * i for i in range(50)],
                    ["low", "mid", "high", "voc", "click"] * 10, rb, level=0.4)
    for bi in range(n_blocks):
        i0 = (bi * blk) % (len(seg) - blk)
        eng.feed(seg[i0:i0 + blk] * (0.7 + 0.3 * math.sin(bi * 0.013)))
        eng.render(blk)
        if bi % 750 == 0:
            gc.collect()
            live_audio = sum(1 for c in eng.cands if c.clip is not None or c.samples is not None)
            peak_live = max(peak_live, live_audio)
    gc.collect()
    held = sum(len(eng.mem.pool(f, t)) for f in range(3) for t in range(3))
    live_audio = sum(1 for c in eng.cands if c.clip is not None or c.samples is not None)
    bound = sum(eng.mem.caps) * 3
    check("10 minutes of dense input (hybrid, 4 MB budget): the audio held never exceeds the "
          "budget; logged events keep no audio once they leave the memory",
          eng.mem.bytes_max <= 4e6 and live_audio <= bound and peak_live <= bound and
          eng.n_acc > 1000, "%d events stored over the session, audio peak %.2f MB, events "
                            "holding audio %d (memory %d, bound %d), budget evictions %d"
          % (eng.n_acc, eng.mem.bytes_max / 1e6, live_audio, held, bound, eng.mem.n_budget))

    # ---- long-event leakage ----
    srl = 16000
    rl = np.random.default_rng(41)
    perf_l, _mk = _speech(srl, rl, phrases=2)
    perf_l = np.concatenate([perf_l, 1e-4 * rl.standard_normal(16 * srl)])
    pend = len(perf_l) / float(srl) - 16.0
    lres = {}
    for prot in (False, True):
        cfgl = Config(_P("gestural", persistence=100.0, density=80.0, overlap="free",
                         tempo=110.0, subdiv=4, classify="fixed"))
        eng, gd, _lk = _leak_scene(srl, perf_l, cfgl, protect=prot, cal=True)
        late = [c for c in eng.cands if c.onset / float(srl) > pend + 0.6]
        own = [c for c in eng.mem.events() if c.onset / float(srl) > pend + 0.6]
        perf_ok = [c for c in eng.cands if c.onset / float(srl) < pend and c.verdict == 1]
        lres[prot] = (len(late), sum(1 for c in late if c.verdict == 1), len(own),
                      len(perf_ok), gd.n_trim if gd else 0,
                      sum(1 for c in eng.cands if c.reason == "long event contaminated by playback"))
    check("long-event leakage (gestural, simulated room, calibrated): the groove's own long "
          "events do not enter the memory; the performer's gestures do",
          lres[False][1] > 3 and lres[True][2] == 0 and lres[True][3] >= 0.7 * lres[False][3],
          "after the performer stops: off %d heard / %d stored; on %d heard / %d stored / %d in "
          "memory; performer gestures stored off %d, on %d; tails cut %d, rejected as contaminated %d"
          % (lres[False][0], lres[False][1], lres[True][0], lres[True][1], lres[True][2],
             lres[False][3], lres[True][3], lres[True][4], lres[True][5]))

    # ---- comparison table: materials x presets ----
    rc = np.random.default_rng(5)
    mats = [("percussive", _sequence(sr2, 8.0, [0.2 + 0.27 * i for i in range(28)],
                                     (["low", "mid", "high", "click"] * 7), rc)),
            ("spoken (synthetic)", _speech(sr2, rc, phrases=3)[0]),
            ("sustained (bowed)", _bowed(sr2, rc)),
            ("articulated figures", _figures(sr2, rc)),
            ("mixed", np.concatenate([_figures(sr2, rc, 3), _speech(sr2, rc, 2)[0], _bowed(sr2, rc, 3)]))]
    print("\nCOMPARISON (synthetic material; quantities only - no perceptual claim)")
    print("preset      events  captured ms min/med/mean/max  played ms min/med/mean/max  "
          "poly  Low/Mid/High  micro/syl/gest/phr  rejections")
    for mn, xx in mats:
        print("-- %s (%.1f s)" % (mn, len(xx) / float(sr2)))
        for nm in PRESET_NAMES[:5]:
            _y, _, ee, _i = offline_render(xx, sr2, Config(_P(nm)))
            line, _r = _diag(ee, sr2)
            print("   %-10s %s" % (nm, line))
    print("")

    # ---------------- 22 Praat <-> Python arguments ----------------
    pf = praat_frontend()
    if pf is None:
        check("Praat front-end found for the argument check", False,
              "Groove_Memory_Delay.praat not next to the engine / in ../Vector Chain (GMD_PRAAT)")
    else:
        import re
        txt = open(pf, encoding="utf-8").read()
        ver = re.search(r'version\$ = "([^"]+)"', txt)
        flags = sorted(set(re.findall(r'"(--[a-z][a-z0-9-]*)(?:"|=)', txt)))
        ap = build_parser()
        known = {}
        for nm, sp in ap._subparsers._group_actions[0].choices.items():
            known[nm] = set(o for a in sp._actions for o in a.option_strings)
        cfg_flags = [f for f in flags if f not in ("--session", "--args-file", "--out", "--live",
                                                   "--base", "--report", "--wait", "--input",
                                                   "--output", "--summary", "--device",
                                                   "--output-device", "--sr", "--session-minutes",
                                                   "--gate-mode", "--calib-burst", "--wait-start",
                                                   "--simulate", "--sim-speed", "--sim-seconds",
                                                   "--heartbeat", "--block")]
        miss_r = [f for f in cfg_flags if f not in known["render"]]
        miss_s = [f for f in flags if f not in known["serve"] and f not in
                  ("--input", "--output", "--summary", "--out", "--live", "--base", "--report",
                   "--wait", "--args-file", "--block")]
        words = {}
        for key, tup in (("rhythmWord", RHYTHM_MODES), ("memWord", MEMORY_MODES),
                         ("classWord", CLASS_MODES), ("outWord", OUT_MODES),
                         ("saveWord", SAVE_MODES)):
            got = tuple(w for _i, w in sorted(re.findall(r'%s\$\[(\d)\] = "([^"]+)"' % key, txt)))
            words[key] = got == tuple(tup)
        names = tuple(w for _i, w in sorted(re.findall(r'patternName\$\[(\d)\] = "([^"]+)"', txt)))
        # v0.2: the preset table prXxx[k] = value (k = 1 .. 5) against PRESETS
        tab = collections.defaultdict(dict)
        for key, k, val in re.findall(r'^pr([A-Za-z_]+)\[(\d)\] = (-?[0-9.]+)\s*$', txt, re.M):
            tab[key][int(k)] = float(val)
        wl = lambda nm: [w for _i, w in sorted(re.findall(r'%s\$\[(\d)\] = "([^"]+)"' % nm, txt))]  # noqa: E731
        segW, playW, ovW, clsW, memW, rhyW = (wl("segWord"), wl("playWord"), wl("overlapWord"),
                                               wl("classWord"), wl("memWord"), wl("rhythmWord"))
        subS = [int(v) for _i, v in sorted(re.findall(r'subSteps\[(\d)\] = (\d+)', txt))]
        conv = dict(seg=lambda v: segW[int(v) - 1], play_mode=lambda v: playW[int(v) - 1],
                    overlap=lambda v: ovW[int(v) - 1], classify=lambda v: clsW[int(v) - 1],
                    memory_mode=lambda v: memW[int(v) - 1], rhythm_mode=lambda v: rhyW[int(v) - 1],
                    subdiv=lambda v: subS[int(v) - 1],
                    routing=lambda v: wl("routingWord")[int(v) - 1])
        mism = []
        for k, nm in enumerate(PRESET_NAMES[:5], 1):
            for key, want in PRESETS[nm].items():
                if key in _P_COMMON and key not in tab:
                    continue
                if key not in tab or k not in tab[key]:
                    mism.append("%s:%s missing" % (nm, key))
                    continue
                got = conv[key](tab[key][k]) if key in conv else tab[key][k]
                if (isinstance(want, str) and got != want) or \
                        (not isinstance(want, str) and abs(float(got) - float(want)) > 1e-9):
                    mism.append("%s:%s %s != %s" % (nm, key, got, want))
        check("Praat preset table = engine PRESETS (every value of the five presets)",
              not mism and len(tab) >= 20, "%d parameters compared; %s"
              % (len(tab), "; ".join(mism[:6]) if mism else "identical"))
        check("Praat front-end <-> engine: version, every argument it writes is accepted, option "
              "words and pattern names identical",
              ver and ver.group(1) == VERSION and not miss_r and not miss_s and all(words.values())
              and names == PATTERN_NAMES,
              "%s: version %s, %d flags, unknown render %s serve %s, word lists %s"
              % (os.path.basename(pf), ver.group(1) if ver else "?", len(flags), miss_r, miss_s,
                 "ok" if all(words.values()) else words))
        # every argument line the Praat script writes parses as a render call
        sample = ["--input", "a.wav", "--output", "b.wav"]
        for f in cfg_flags:
            m = re.search(re.escape('"%s"' % f) + r'\s*\n\s*appendFileLine: \.file\$, ([^\n]+)', txt)
            sample += [f, "1" if f not in ("--rhythm-mode", "--memory-mode", "--classify",
                                           "--out-mode", "--save-mode", "--poly-cycles",
                                           "--save-dir", "--preset", "--seg", "--play-mode",
                                           "--overlap", "--routing") else
                       {"--rhythm-mode": "metric", "--memory-mode": "accumulation",
                        "--classify": "fixed", "--out-mode": "natural", "--save-mode": "off",
                        "--poly-cycles": "16,12,10", "--save-dir": ".", "--preset": "hybrid",
                        "--seg": "phrase", "--play-mode": "variable", "--overlap": "limited",
                        "--routing": "balanced"}[f]]
            if f == "--subdiv":
                sample[-1] = "4"
        try:
            ap.parse_args(["render"] + sample)
            okp = True
        except SystemExit:
            okp = False
        check("a full argument list in the Praat front-end's order parses", okp,
              "%d arguments" % (len(sample) // 2))

    n_fail = sum(1 for _n, ok, _i in res if not ok)
    print("\n%d checks, %d passed, %d failed  (%.0f s)" % (len(res), len(res) - n_fail, n_fail,
                                                         time.time() - T0))
    print("NOTE: objective engineering checks on synthetic signals and a SIMULATED room; no "
          "real microphone, loudspeaker or room has been tested.")
    return 0 if n_fail == 0 else 1


# ============================================================
# command line
# ============================================================
def add_cfg(p):
    p.add_argument("--tempo", type=float, default=120.0)
    p.add_argument("--pattern", type=int, default=1, choices=range(1, 7),
                   help="1 Standard 4/4, 2 Syncopated Funk, 3 Breakbeat, 4 Half-time, "
                        "5 Double-time, 6 Sparse Minimal (Percussive Audio Groove Creator)")
    p.add_argument("--bars", type=int, default=2, choices=(1, 2, 4))
    p.add_argument("--subdiv", type=int, default=4, choices=(1, 2, 3, 4, 6),
                   help="steps per beat (1 = quarters, 4 = sixteenths)")
    p.add_argument("--rhythm-mode", dest="rhythm_mode", default="metric", choices=RHYTHM_MODES)
    p.add_argument("--poly-cycles", dest="poly_cycles", default="16,12,10",
                   help="polymetric: steps per cycle for Low, Mid, High")
    p.add_argument("--density", type=float, default=60.0, help="%%")
    p.add_argument("--swing", type=float, default=0.0, help="%% (100 = triplet feel)")
    p.add_argument("--humanize-ms", dest="humanize_ms", type=float, default=0.0)
    p.add_argument("--accent", type=float, default=40.0, help="metric accent strength %%")
    p.add_argument("--levelling", type=float, default=80.0,
                   help="%%: 100 = every event to peak 0.7 (Groove Creator), 0 = original level")
    p.add_argument("--stereo", type=int, default=1,
                   help="1 = independent L / R grooves (Groove Creator), 0 = one groove")
    p.add_argument("--spread", type=float, default=70.0, help="stereo spread %%")
    p.add_argument("--low-db", dest="low_db", type=float, default=0.0)
    p.add_argument("--mid-db", dest="mid_db", type=float, default=0.0)
    p.add_argument("--high-db", dest="high_db", type=float, default=0.0)
    p.add_argument("--timbral", type=float, default=50.0, help="timbral evolution %%")
    p.add_argument("--rhythmic", type=float, default=20.0, help="rhythmic evolution %%")
    p.add_argument("--persistence", type=float, default=60.0, help="%% (100 = until stopped)")
    p.add_argument("--memory-mode", dest="memory_mode", default="accumulation",
                   choices=MEMORY_MODES)
    p.add_argument("--capacity", type=int, default=16, help="events per family")
    p.add_argument("--half-life", dest="half_life", type=float, default=20.0,
                   help="forgetting: selection weight halves every N s")
    p.add_argument("--onset-db", dest="onset_db", type=float, default=-30.0,
                   help="onsets must reach this level re the (slowly falling) session peak")
    p.add_argument("--flux-db", dest="flux_db", type=float, default=3.0,
                   help="spectral flux threshold (mean band rise, dB) before the adaptive part")
    p.add_argument("--min-ioi-ms", dest="min_ioi_ms", type=float, default=60.0)
    p.add_argument("--min-event-ms", dest="min_event_ms", type=float, default=30.0)
    p.add_argument("--max-event-ms", dest="max_event_ms", type=float, default=300.0)
    p.add_argument("--pre-ms", dest="pre_ms", type=float, default=10.0,
                   help="pre-onset audio kept before the detected attack")
    p.add_argument("--event-ms", dest="event_ms", type=float, default=150.0,
                   help="longest played event (Groove Creator Clip_max_length)")
    p.add_argument("--attack-ms", dest="attack_ms", type=float, default=2.0)
    p.add_argument("--release-ms", dest="release_ms", type=float, default=50.0)
    p.add_argument("--shape", type=float, default=1.2, help="envelope shape intensity")
    p.add_argument("--classify", default="fixed", choices=CLASS_MODES)
    p.add_argument("--low-mid-hz", dest="low_mid_hz", type=float, default=250.0)
    p.add_argument("--mid-high-hz", dest="mid_high_hz", type=float, default=4000.0)
    p.add_argument("--wet-db", dest="wet_db", type=float, default=0.0)
    p.add_argument("--dry-db", dest="dry_db", type=float, default=-100.0,
                   help="dry monitoring (<= -99 = off, the default)")
    p.add_argument("--seed", type=int, default=0, help="0 = a new seed (reported)")
    p.add_argument("--limiter", type=int, default=1)
    p.add_argument("--out-mode", dest="out_mode", default="natural", choices=OUT_MODES,
                   help="offline duration: natural (source + persistence decay), match "
                        "(source length), fixed (--out-s)")
    p.add_argument("--out-s", dest="out_s", type=float, default=0.0)
    p.add_argument("--tail-s", dest="tail_s", type=float, default=0.0,
                   help="offline natural with persistence 100: the finite decay after the source")
    # ---- v0.2 ----
    p.add_argument("--preset", default="percussive", choices=PRESET_NAMES,
                   help="musical preset: loads its values as DEFAULTS (any argument given "
                        "explicitly overrides them); percussive = v0.1.0")
    p.add_argument("--seg", default="transient", choices=SEG_MODES,
                   help="segmentation: transient (v0.1), syllabic, gesture, phrase, hybrid")
    p.add_argument("--gap-ms", dest="gap_ms", type=float, default=0.0,
                   help="Silence_gap_ms: the pause that ends a syllable / gesture / phrase")
    p.add_argument("--play-mode", dest="play_mode", default="fixed", choices=PLAY_MODES)
    p.add_argument("--play-pct", dest="play_pct", type=float, default=100.0)
    p.add_argument("--play-min-ms", dest="play_min_ms", type=float, default=100.0)
    p.add_argument("--play-max-ms", dest="play_max_ms", type=float, default=600.0)
    p.add_argument("--overlap", default="free", choices=OVERLAP_MODES)
    p.add_argument("--routing", default="strict", choices=ROUTING_MODES,
                   help="strict = an event sounds only on its own family's positions (v0.1); "
                        "balanced = a family whose pattern has no position in this cycle "
                        "borrows half of the other families' positions (the rhythm is unchanged)")
    p.add_argument("--max-voices", dest="max_voices", type=int, default=VOICE_MAX)
    p.add_argument("--context", type=float, default=0.0,
                   help="Context_preservation_percent")
    p.add_argument("--mem-mb", dest="mem_mb", type=float, default=MEM_BUDGET_DEFAULT_MB)
    p.add_argument("--legacy-capture", dest="legacy_capture", type=int, default=1,
                   help="1 = v0.1.0: capture limited to Played_event_ms + Pre_onset_ms, the "
                        "Groove Creator envelope on the whole clip")
    p.add_argument("--save-mode", dest="save_mode", default="off", choices=SAVE_MODES)
    p.add_argument("--save-dir", dest="save_dir", default="")
    p.add_argument("--save-log", dest="save_log", type=int, default=0,
                   help="1 = write the event log (events / hits / memory / occupancy) into "
                        "--save-dir")


def add_live(p):
    p.add_argument("--device", default="default")
    p.add_argument("--output-device", dest="output_device", default="default")
    p.add_argument("--sr", type=int, default=44100)
    p.add_argument("--session-minutes", dest="session_minutes", type=float, default=60.0)
    p.add_argument("--gate-mode", dest="gate_mode", default="adaptive", choices=["adaptive", "off"],
                   help="leakage protection of event detection (off for headphones)")
    p.add_argument("--calib-burst", dest="calib_burst", type=int, default=1,
                   help="1 = play the 1.35 s calibration sound before READY (default: a "
                        "groove is periodic, so without it the speaker delay is found late)")
    p.add_argument("--wait-start", dest="wait_start", type=int, default=1)
    p.add_argument("--simulate", default="", help="a WAV file instead of the microphone")
    p.add_argument("--sim-out", dest="sim_out", default="")
    p.add_argument("--sim-speed", dest="sim_speed", type=float, default=1.0)
    p.add_argument("--sim-seconds", dest="sim_seconds", type=float, default=0.0)


def build_parser():
    ap = argparse.ArgumentParser(description="AudioTools Groove Memory Delay engine")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("probe")
    p.add_argument("--out", required=True)
    p.add_argument("--live", action="store_true")
    p = sub.add_parser("devices")
    p.add_argument("--out", default="")
    p = sub.add_parser("render")
    p.add_argument("--input", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--summary", default="")
    p.add_argument("--block", type=int, default=512)
    add_cfg(p)
    p = sub.add_parser("serve")
    p.add_argument("--session", required=True)
    p.add_argument("--heartbeat", type=int, default=1)
    add_cfg(p)
    add_live(p)
    p = sub.add_parser("run", help="standalone live session in the console (Ctrl+C stops)")
    add_cfg(p)
    add_live(p)
    p = sub.add_parser("check", help="tone on the output, 3 s input level, playback")
    p.add_argument("--device", default="default")
    p.add_argument("--output-device", dest="output_device", default="default")
    p.add_argument("--sr", type=int, default=44100)
    p.add_argument("--out", default="")
    p = sub.add_parser("cleanup")
    p.add_argument("--session", required=True)
    p.add_argument("--wait", type=float, default=15.0)
    p.add_argument("--report", action="store_true")
    p = sub.add_parser("cleanup-stale")
    p.add_argument("--base", required=True)
    p = sub.add_parser("self-test")
    p.add_argument("--quick", action="store_true")
    return ap


# ============================================================
# v0.2 musical presets (mirror of the Praat table prXxx[k]; the self-test
# checks that both agree).  A preset sets DEFAULTS only.
# ============================================================
_P_COMMON = dict(rhythm_mode="metric", memory_mode="accumulation", bars=2, swing=0.0,
                 humanize_ms=0.0, accent=40.0, spread=70.0, onset_db=-30.0, shape=1.2,
                 capacity=16, half_life=20.0, play_pct=100.0, play_min_ms=100.0,
                 play_max_ms=600.0, mem_mb=MEM_BUDGET_DEFAULT_MB)
PRESETS = {
    "percussive": dict(_P_COMMON, tempo=120.0, density=60.0, subdiv=4, seg="transient",
                       min_event_ms=30.0, max_event_ms=300.0, min_ioi_ms=60.0, play_mode="fixed",
                       event_ms=150.0, flux_db=3.0, pre_ms=10.0, attack_ms=2.0, release_ms=50.0,
                       levelling=80.0, timbral=50.0, rhythmic=20.0, stereo=1, classify="fixed",
                       overlap="free", max_voices=48, context=0.0, gap_ms=0.0, legacy_capture=1, routing="strict",
                       wet_db=0.0, pattern=1, persistence=60.0),
    "syllabic": dict(_P_COMMON, tempo=90.0, density=45.0, subdiv=2, seg="syllabic",
                     min_event_ms=150.0, max_event_ms=800.0, min_ioi_ms=220.0, play_mode="fixed",
                     event_ms=650.0, flux_db=5.0, pre_ms=20.0, attack_ms=2.0, release_ms=20.0,
                     levelling=30.0, timbral=30.0, rhythmic=0.0, stereo=0, classify="adaptive",
                     overlap="limited", max_voices=4, context=40.0, gap_ms=60.0, routing="balanced", legacy_capture=0,
                     wet_db=-3.0, pattern=1, persistence=60.0),
    "gestural": dict(_P_COMMON, tempo=70.0, density=35.0, subdiv=2, seg="gesture",
                     min_event_ms=300.0, max_event_ms=1500.0, min_ioi_ms=350.0, play_mode="fixed",
                     event_ms=1200.0, flux_db=5.0, pre_ms=25.0, attack_ms=3.0, release_ms=40.0,
                     levelling=20.0, timbral=25.0, rhythmic=10.0, stereo=0, classify="adaptive",
                     overlap="limited", max_voices=3, context=50.0, gap_ms=150.0, routing="balanced",
                     legacy_capture=0, wet_db=-3.0, pattern=4, persistence=70.0),
    "phrasal": dict(_P_COMMON, tempo=60.0, density=25.0, subdiv=1, seg="phrase",
                    min_event_ms=800.0, max_event_ms=4000.0, min_ioi_ms=500.0, play_mode="natural",
                    event_ms=4000.0, flux_db=6.0, pre_ms=40.0, attack_ms=5.0, release_ms=60.0,
                    levelling=10.0, timbral=20.0, rhythmic=0.0, stereo=0, classify="adaptive",
                    overlap="limited", max_voices=2, context=70.0, gap_ms=450.0, routing="balanced", legacy_capture=0,
                    wet_db=-3.0, pattern=6, persistence=80.0),
    "hybrid": dict(_P_COMMON, tempo=90.0, density=50.0, subdiv=4, seg="hybrid",
                   min_event_ms=30.0, max_event_ms=4000.0, min_ioi_ms=80.0, play_mode="natural",
                   event_ms=1500.0, flux_db=4.0, pre_ms=15.0, attack_ms=2.0, release_ms=40.0,
                   levelling=50.0, timbral=40.0, rhythmic=15.0, stereo=1, classify="adaptive",
                   overlap="free", max_voices=24, context=30.0, gap_ms=150.0, routing="balanced", legacy_capture=0,
                   wet_db=-2.0, pattern=2, persistence=70.0),
}
PRESETS["custom"] = dict(PRESETS["percussive"])


def preset_argv(argv):
    """the defaults of --preset X for every subcommand that takes the
    configuration (explicit arguments still win)"""
    name = "percussive"
    for i, a in enumerate(argv):
        if a == "--preset" and i + 1 < len(argv):
            name = argv[i + 1]
        elif a.startswith("--preset="):
            name = a.split("=", 1)[1]
    return PRESETS.get(name, PRESETS["percussive"])


V010_FINGERPRINT = "cefa307016d4e6c3"     # sha256 (16) of the v0.1.0 self-test render


def main_args(argv):
    ap = build_parser()
    pr = preset_argv(argv)
    for nm, sp in ap._subparsers._group_actions[0].choices.items():
        known = {a.dest for a in sp._actions}
        sp.set_defaults(**{k: v for k, v in pr.items() if k in known})
    return ap.parse_args(argv)


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    args = main_args(argv)
    fn = {"probe": cmd_probe, "devices": cmd_devices, "render": cmd_render, "serve": cmd_serve,
          "run": cmd_run, "check": cmd_check, "cleanup": cmd_cleanup,
          "cleanup-stale": cmd_cleanup_stale, "self-test": cmd_self_test}[args.cmd]
    return fn(args)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--self-test":
        sys.argv[1] = "self-test"
    if len(sys.argv) > 1 and sys.argv[1] == "launch":
        sys.exit(cmd_launch(sys.argv[2:]))
    if len(sys.argv) > 3 and sys.argv[2] == "--args-file":
        try:
            sys.argv = sys.argv[:2] + read_args_file(sys.argv[3])
        except (OSError, ValueError) as ex:
            sys.stderr.write("%s\n" % ex)
            sys.exit(2)
    _sess = _serve_boot(sys.argv)
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except BaseException as _ex:                             # noqa: BLE001
        if _sess:
            import traceback
            _boot_status(_sess, "error", "engine crashed: %s | %s" % (
                _ex, traceback.format_exc().replace("\n", " | ")[-600:]))
        raise
