#!/usr/bin/env python3
# ============================================================
# Praat AudioTools - cellular_ensemble.py
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.4.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Cellular Ensemble - Collective Minimalism Engine (Python backend of
#   Cellular_Ensemble.praat). A virtual ensemble of autonomous performers
#   moves through one shared, ordered sequence of cells on a shared pulse,
#   each performer choosing how often to repeat a cell, when to rest,
#   where to re-enter and when to move on. Inspired by the organisational
#   principles of Terry Riley's "In C" (1964); no material from that score
#   is reproduced - every cell is generated here or cut from the user's
#   Sound.
#
# Pipeline:
#   1. Cells        Riley-inspired model / generative patterns / audio corpus
#   2. Simulation   event-driven multi-agent state machine on the pulse grid
#                   (complete event schedule before any audio is rendered)
#   3. Rendering    cached synthesis or transformed corpus cells, equal-power
#                   panning, optional ensemble room, one global gain
#   4. Analysis     spans / occupancy / collective metrics from the
#                   simulation events (never from the audio)
#
#   6. Live Corpus  (v1.3.0) incremental, causal path: microphone gestures
#                   -> material generations -> the same decisions taken cell
#                   boundary by cell boundary -> voices on a sample clock;
#                   (v1.4.0) optional loudspeaker leakage protection of the
#                   capture gate (section 8)
#
# Category: Hybrid Systems (Praat front-end + Python engine)
#
# Changelog v1.4.0 (2026) - Live Corpus loudspeaker leakage protection:
#   - live_protection: "off" (default; the v1.3.0 code path, sample for
#     sample), "adaptive", "calibrated".  Musical engine, capture protocol,
#     transitions, spatial behaviour, END / STOP and the offline modes are
#     unchanged.
#   - LeakGuard (section 8): Bolero Delay Machine's EchoGate (multiband
#     envelope model: speaker->mic delay, per-band L / R / Mid coupling, two
#     reverberant decay terms, lower-envelope non-negative fit, rate-limited
#     adaptation, calibration floor) driven frame by frame; reference = the
#     final output as sent to the device (output callback, wall clock); plus
#     Groove Memory Delay's short-window delay votes (periodic playback) -
#     made stricter: a vote against the current delay must correlate clearly
#     better - and its no-loudspeaker-path test.  Bolero's phrase acceptance
#     is not used.
#   - Capture gate with protection: decisions on the residual level.  Start:
#     residual >= predicted leakage - 2 dB for 60 ms, or >= leakage - 4 dB for
#     200 ms (plus the v1.3.0 floor / absolute thresholds); end: residual below
#     leakage - 12 dB / the model's error for 0.6 s.  Model fitted but not yet
#     trusted: residual - 6 dB; no model yet: level 10 dB above recent
#     playback-only level; nothing playing or no path heard: v1.3.0 rule.
#     Adaptation is suspended during a capture and for 0.25 s after any
#     unexplained activity (RED included).
#   - Capture integrity: contamination = share of the capture's band energy
#     explained by predicted leakage; >= 0.6 -> refused as playback-only (back
#     to GREEN at once, no development, material untouched).  The audio is
#     never modified (no echo cancellation).
#   - Calibrated: phase "calibrating" plays calibration_burst() through the
#     output gain at START, waits for the slowest echo, fits, then GREEN.
#   - Status keys (guard_state off / calibrating / learning / active /
#     performer / nopath, leakage, residual, delay, coupling, captures,
#     contamination); summary lines.  --simulate accepts sim_leak_db (SimLeak).
#   - GATE_JITTER 2 -> 3 frames (timing tolerance of the prediction).
#   - --leak-test [--quick] [--original13 <cellular_ensemble.py v1.3.0>]:
#     simulated-room tests 1-17.
#
# Changelog v1.3.0 (2026) - Live Corpus:
#   - NEW mode "live" (LiveCorpus / LiveSim / LiveShell): capture gate
#     (GREEN ready / recording: started by sound above the noise floor, never
#     by silence, 0.3 s pre-roll, ended by a silence after the minimum or at
#     the maximum capture; RED analysing / developing for the minimum
#     development time); each gesture is segmented by build_corpus_cells and
#     becomes a material generation; performers adopt it one by one over the
#     Material transition duration at repetition boundaries; unused older
#     generations are released (never while they sound). No target duration:
#     a generation's cells form a circle (laps), with cohesion and the maximum
#     pattern distance on the unwrapped position. END = individual organic
#     withdrawal; STOP = immediate safe stop. Output: fixed Output level,
#     ensemble room (block convolution), -1 dBFS peak limiter. No feedback
#     protection (headphones).
#   - The offline modes (riley / generative / corpus / adaptive) are untouched
#     and give identical output for the same seed.
#   - Commands: --live-launch / --live <params.json>, --probe-live <marker>,
#     --live-test [--original <cellular_ensemble.py v1.1.0>].
#
# Changelog v1.1.0 (2026):
#   - FIX: per-repetition dynamic shapes extrapolated beyond the planned
#     repetitions (+46.5 dB / -29 dB on waiting performers); position now
#     clamped to 0..1.
#   - Timbral loudness balancing between timbre families (equal energy).
#   - Output: ITU-R BS.1770 integrated loudness normalisation with a peak
#     ceiling (one global gain), peak or none; optional look-ahead safety
#     limiter (off by default). Report gives loudness in/out and the
#     per-repetition dynamic range.
#
# Command line (called by Cellular_Ensemble.praat, no shell):
#   python cellular_ensemble.py --params <params.json>
#   python cellular_ensemble.py --probe <marker file>
#   python cellular_ensemble.py --cleanup <temporary folder>
#
# Requires: Python 3.8+, numpy, scipy (standard library otherwise);
#           Live Corpus also sounddevice (and soundfile for its self-test).
# ============================================================

import sys
import os
import json
import math
import time
import heapq
import shutil
import traceback
import collections

VERSION = "1.4.0"
REQUIRED = ("numpy", "scipy")
TEMP_PREFIX = "AudioTools_CellularEnsemble_"


def check_dependencies():
    missing = []
    for name in REQUIRED:
        try:
            __import__(name)
        except Exception:
            missing.append(name)
    return missing


def log(msg):
    print("[cellular] " + msg)
    sys.stdout.flush()


# ----------------------------------------------------------------------------
# Small I/O helpers
# ----------------------------------------------------------------------------

def read_text_any(path):
    """Read a text file written by Praat (UTF-8, UTF-16 with BOM or Latin-1)."""
    with open(path, "rb") as f:
        raw = f.read()
    if raw.startswith(b"\xef\xbb\xbf"):
        return raw[3:].decode("utf-8")
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        return raw.decode("utf-16")
    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError:
        return raw.decode("latin-1")


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def read_wav(path):
    import numpy as np
    from scipy.io import wavfile
    sr, data = wavfile.read(path)
    if data.dtype == np.int16:
        x = data.astype(np.float64) / 32768.0
    elif data.dtype == np.int32:
        x = data.astype(np.float64) / 2147483648.0
    elif data.dtype == np.uint8:
        x = (data.astype(np.float64) - 128.0) / 128.0
    else:
        x = data.astype(np.float64)
    if x.ndim == 1:
        x = x[:, None]
    return int(sr), x


def write_wav(path, x, sr):
    import numpy as np
    from scipy.io import wavfile
    y = np.asarray(x, dtype=np.float32)
    wavfile.write(path, int(sr), y)


# ----------------------------------------------------------------------------
# Parameters
# ----------------------------------------------------------------------------

DEFAULTS = {
    "mode": "riley", "preset": "Classic Cellular Minimalism",
    "input_wav": "", "out_dir": "", "stems_dir": "",
    "n_performers": 12, "n_cells": 53, "target_duration": 180.0,
    "tempo": 120.0, "subdivision": 2, "seed": 42, "tonal_center": 0,
    "pitch_collection": "major", "pitch_low": 60, "pitch_high": 84,
    "rhythmic_complexity": 0.5, "intervallic_complexity": 0.4,
    "motivic_continuity": 0.75, "cell_length": 6.0,
    "repetition_tendency": 0.5, "harmonic_stability": 0.7,
    "timbre": "mixed", "timbral_diversity": 0.6,
    "cohesion": 0.65, "max_distance": 3, "enforce_distance": 1,
    "repetition_variability": 0.6, "persistence": 0.5,
    "leadership_diversity": 0.5, "conformity": 0.65, "listening": 0.5,
    "rest_probability": 0.10, "canon_probability": 0.75,
    "dynamic_independence": 0.4, "microtiming": 0.05,
    "segmentation": "adaptive", "ordering": "original",
    "pitch_transform": 0.0, "time_transform": 0.0,
    "spectral_transform": 0.0, "preserve_identity": 1,
    "spatial_spread": 0.8, "spatial_movement": 0.15,
    "spatial_behaviour": "drift",
    "audible_pulse": 1, "pulse_level": 0.15, "staggered": 1,
    "convergence": 1, "organic_ending": 1, "room": 0.2,
    "normalization": "loudness", "target_lufs": -18.0, "peak_db": -1.0,
    "timbral_balance": 1, "limiter": 0, "export_stems": 0,
    "sample_rate": 44100,
    # Live Corpus (v1.3.0)
    "live_min_capture": 2.0, "live_max_capture": 7.0, "live_min_development": 15.0,
    "live_transition": 10.0, "live_out_db": 0.0, "in_device": "default",
    "out_device": "default", "session_minutes": 120.0, "heartbeat": 1,
    "simulate": "", "sim_speed": 1.0, "sim_seconds": 0.0, "sim_out": "",
    # v1.4.0 loudspeaker leakage protection (off = v1.3.0 exactly)
    "live_protection": "off", "sim_leak_db": -200.0,
}

CHOICES = {
    "mode": ("riley", "generative", "corpus", "adaptive", "live"),
    "pitch_collection": ("major", "minor", "dorian", "mixolydian", "lydian",
                         "pentatonic_major", "pentatonic_minor", "whole_tone",
                         "harmonic_minor", "octatonic", "chromatic",
                         "harmonic_series"),
    "timbre": ("mallet", "pluck", "organ", "reed", "bell", "warm", "mixed"),
    "segmentation": ("adaptive", "onsets", "energy", "uniform"),
    "ordering": ("original", "energy", "brightness", "pitch", "similarity",
                 "random"),
    "spatial_behaviour": ("drift", "group", "progression"),
    "normalization": ("loudness", "peak", "none"),
    "live_protection": ("off", "adaptive", "calibrated"),
}


class ParamError(Exception):
    pass


def load_params(path):
    raw = json.loads(read_text_any(path))
    P = dict(DEFAULTS)
    for k, v in raw.items():
        P[k] = v
    for k in ("n_performers", "n_cells", "subdivision", "seed", "tonal_center",
              "max_distance", "enforce_distance", "preserve_identity",
              "audible_pulse", "staggered", "convergence", "organic_ending",
              "timbral_balance", "limiter", "export_stems", "sample_rate"):
        P[k] = int(round(float(P[k])))
    for k in ("target_duration", "tempo", "pitch_low", "pitch_high",
              "rhythmic_complexity", "intervallic_complexity",
              "motivic_continuity", "cell_length", "repetition_tendency",
              "harmonic_stability", "timbral_diversity", "cohesion",
              "repetition_variability", "persistence", "leadership_diversity",
              "conformity", "listening", "rest_probability",
              "canon_probability", "dynamic_independence", "microtiming",
              "pitch_transform", "time_transform", "spectral_transform",
              "spatial_spread", "spatial_movement", "pulse_level", "room",
              "peak_db", "target_lufs", "live_min_capture", "live_max_capture",
              "live_min_development", "live_transition", "live_out_db", "session_minutes",
              "sim_speed", "sim_seconds", "sim_leak_db"):
        P[k] = float(P[k])
    P["heartbeat"] = int(round(float(P["heartbeat"])))
    for k, opts in CHOICES.items():
        P[k] = str(P[k]).strip().lower()
        if P[k] not in opts:
            raise ParamError("Unknown value '%s' for %s (expected one of %s)"
                             % (P[k], k, ", ".join(opts)))
    # validation (the Praat side validates too; this protects direct calls)
    checks = [
        (2 <= P["n_performers"] <= 64, "Number of performers must be 2-64."),
        (4 <= P["n_cells"] <= 200, "Number of cells must be 4-200."),
        (20 <= P["target_duration"] <= 1800, "Target duration must be 20-1800 s."),
        (30 <= P["tempo"] <= 240, "Tempo must be 30-240 BPM."),
        (P["subdivision"] in (1, 2, 3, 4), "Subdivision must be 1, 2, 3 or 4."),
        (P["seed"] >= 0, "Random seed must be >= 0."),
        (0 <= P["tonal_center"] <= 11, "Tonal center must be 0-11."),
        (24 <= P["pitch_low"] < P["pitch_high"] <= 108,
         "Pitch range must satisfy 24 <= low < high <= 108."),
        (P["pitch_high"] - P["pitch_low"] >= 12, "Pitch range must span at least 12 semitones."),
        (1 <= P["cell_length"] <= 32, "Mean cell length must be 1-32 pulses."),
        (P["max_distance"] >= 1, "Maximum pattern distance must be >= 1."),
        (-30 <= P["peak_db"] <= 0, "Peak ceiling must be between -30 and 0 dBFS."),
        (-40 <= P["target_lufs"] <= -6, "Target loudness must be between -40 and -6 LUFS."),
        (8000 <= P["sample_rate"] <= 192000, "Sample rate must be 8000-192000 Hz."),
    ]
    for ok, msg in checks:
        if not ok:
            raise ParamError(msg)
    for k in ("rhythmic_complexity", "intervallic_complexity", "motivic_continuity",
              "repetition_tendency", "harmonic_stability", "timbral_diversity",
              "cohesion", "repetition_variability", "persistence",
              "leadership_diversity", "conformity", "listening",
              "rest_probability", "canon_probability", "dynamic_independence",
              "microtiming", "pitch_transform", "time_transform",
              "spectral_transform", "spatial_spread", "spatial_movement",
              "pulse_level", "room"):
        if not (0.0 <= P[k] <= 1.0):
            raise ParamError("%s must be between 0 and 1 (got %g)." % (k, P[k]))
    if P["rest_probability"] > 0.6:
        raise ParamError("Rest probability above 0.6 leaves the ensemble mostly silent; use 0-0.6.")
    if P["mode"] == "corpus" and not P["input_wav"]:
        raise ParamError("Audio Corpus mode needs a selected Sound.")
    if P["mode"] == "live":
        lc = [(0.5 <= P["live_min_capture"] <= P["live_max_capture"],
               "Minimum capture must be at least 0.5 s and not above the maximum."),
              (P["live_max_capture"] <= 30, "Maximum capture must be at most 30 s."),
              (0 <= P["live_min_development"] <= 600, "Minimum development time must be 0-600 s."),
              (0 <= P["live_transition"] <= 300, "Material transition duration must be 0-300 s."),
              (-40 <= P["live_out_db"] <= 12, "Output level must be between -40 and +12 dB.")]
        for ok, msg in lc:
            if not ok:
                raise ParamError(msg)
    return P


# ----------------------------------------------------------------------------
# 1a) Pitch collections and the cell data model
# ----------------------------------------------------------------------------

def collection_steps(name):
    if name == "harmonic_series":
        # partials 8..15 of the tonal centre, as fractional semitones
        return [12.0 * math.log2(k / 8.0) for k in range(8, 16)]
    table = {
        "major": [0, 2, 4, 5, 7, 9, 11],
        "minor": [0, 2, 3, 5, 7, 8, 10],
        "dorian": [0, 2, 3, 5, 7, 9, 10],
        "mixolydian": [0, 2, 4, 5, 7, 9, 10],
        "lydian": [0, 2, 4, 6, 7, 9, 11],
        "pentatonic_major": [0, 2, 4, 7, 9],
        "pentatonic_minor": [0, 3, 5, 7, 10],
        "whole_tone": [0, 2, 4, 6, 8, 10],
        "harmonic_minor": [0, 2, 3, 5, 7, 8, 11],
        "octatonic": [0, 1, 3, 4, 6, 7, 9, 10],
        "chromatic": list(range(12)),
    }
    return [float(s) for s in table[name]]


class Note(object):
    __slots__ = ("on", "dur", "deg", "acc", "chrom")

    def __init__(self, on, dur, deg, acc=0.85, chrom=0.0):
        self.on = float(on)      # onset in pulses (multiples of 0.5)
        self.dur = float(dur)    # duration in pulses
        self.deg = deg           # scale degree (int) or None for rest
        self.acc = float(acc)    # accent 0..1
        self.chrom = float(chrom)  # chromatic inflection in semitones

    def copy(self):
        return Note(self.on, self.dur, self.deg, self.acc, self.chrom)


class Cell(object):
    """One cell of the shared sequence: synthetic notes or one audio segment."""

    def __init__(self):
        self.notes = []          # synthetic notes
        self.length = 1          # length in pulses (int >= 1)
        self.field_root = 0
        self.archetype = ""
        self.origin = ""         # "new" / transformation name
        self.audio = None        # corpus: mono numpy array
        self.audio_onset = False  # corpus: starts on a detected onset
        self.feat = None         # corpus: features dict
        self.src_time = 0.0      # corpus: start time in the source
        self.mean_pitch = 60.0
        self.onset_pulses = []   # integer pulse positions of attacks

    def finish(self):
        if self.audio is None:
            end = 0.0
            for n in self.notes:
                end = max(end, n.on + n.dur)
            self.length = max(1, int(math.ceil(end - 1e-9)))
            self.onset_pulses = sorted(set(int(math.floor(n.on + 1e-9))
                                           for n in self.notes if n.deg is not None))
        if not self.onset_pulses:
            self.onset_pulses = [0]


# ----------------------------------------------------------------------------
# 1b) Melodic cell generation (Riley-inspired model and generative patterns)
# ----------------------------------------------------------------------------

ARCHETYPES = ("repeat", "grace", "sustain", "run", "arpeggio", "syncopation",
              "oscillation", "phrase")


class CellGenerator(object):

    def __init__(self, P, rng):
        self.P = P
        self.rng = rng
        self.steps = collection_steps(P["pitch_collection"])
        self.m = len(self.steps)
        self.rc = P["rhythmic_complexity"]
        self.ic = P["intervallic_complexity"]
        self.mc = P["motivic_continuity"]
        self.diatonic = P["pitch_collection"] in ("major", "minor", "dorian", "mixolydian",
                                                  "lydian", "harmonic_minor")
        # tonic MIDI: pitch class = tonal centre, placed about a third into the range
        lo, hi = P["pitch_low"], P["pitch_high"]
        target = lo + 0.33 * (hi - lo)
        cands = [m for m in range(12, 120) if m % 12 == P["tonal_center"]]
        self.tonic = min(cands, key=lambda m: abs(m - target))
        self.lo, self.hi = lo, hi
        # degree limits so that every degree maps inside the pitch range
        self.dmin = self._deg_floor(lo)
        self.dmax = self._deg_ceil(hi)

    # degree <-> midi --------------------------------------------------------
    def midi(self, deg, chrom=0.0):
        octv = int(math.floor(deg / float(self.m)))
        return self.tonic + 12 * octv + self.steps[deg % self.m] + chrom

    def _deg_floor(self, midi_lo):
        d = 0
        while self.midi(d) >= midi_lo:
            d -= 1
        return d + 1

    def _deg_ceil(self, midi_hi):
        d = 0
        while self.midi(d) <= midi_hi:
            d += 1
        return d - 1

    def clamp_deg(self, d):
        while d < self.dmin:
            d += self.m
        while d > self.dmax:
            d -= self.m
        return max(self.dmin, min(self.dmax, d))

    def chord(self, root):
        """Degrees of the 'harmonic field' on a root: root, +2, +4 (+6)."""
        return [root, root + 2, root + 4]

    def nearest_chord_tone(self, d, root):
        ct = self.chord(root)
        best = None
        for o in range(-3, 4):
            for c in ct:
                cand = c + o * self.m
                if best is None or abs(cand - d) < abs(best - d):
                    best = cand
        return best

    # plans -----------------------------------------------------------------
    def riley_plan(self, n):
        """Formal plan for the Riley-inspired model: root, archetype weights,
        length scale and inflection per cell position."""
        plan = []
        for i in range(n):
            u = i / max(1, n - 1)
            if u < 0.14:
                root, w = 0, dict(repeat=3, grace=3, oscillation=2, sustain=1)
            elif u < 0.30:
                root = 0 if (i % 3) else 3
                w = dict(grace=2, repeat=2, arpeggio=2, oscillation=2, syncopation=1, sustain=1)
            elif u < 0.45:
                root = 4
                w = dict(arpeggio=2, run=2, syncopation=2, phrase=1, sustain=1, grace=1)
            elif u < 0.60:
                root = 4 if (i % 2) else 1
                w = dict(phrase=3, run=2, syncopation=2, sustain=2, oscillation=1)
            elif u < 0.76:
                root = 5 if (i % 3) else 2
                w = dict(syncopation=2, phrase=2, sustain=2, arpeggio=1, repeat=1)
            elif u < 0.90:
                root = 4 if u < 0.83 else 0
                w = dict(sustain=2, oscillation=2, arpeggio=1, grace=1, repeat=1)
            else:
                root, w = 0, dict(oscillation=3, repeat=2, sustain=1)
            # chromatic inflection zone (raised 4th degree) in diatonic sets
            inflect = self.diatonic and 0.45 <= u < 0.62
            plan.append((root, w, inflect))
        return plan

    def generative_plan(self, n):
        hs = self.P["harmonic_stability"]
        plan = []
        root = 0
        stable_roots = [0, 4, 3, 0, 5]
        for i in range(n):
            u = i / max(1, n - 1)
            p_change = 0.05 + 0.55 * (1.0 - hs)
            if i > 0 and self.rng.random() < p_change:
                if self.rng.random() < hs:
                    root = int(self.rng.choice(stable_roots))
                else:
                    root = int(self.rng.integers(0, self.m))
            if u > 0.92:
                root = 0
            rt = self.P["repetition_tendency"]
            w = dict(repeat=1 + 4 * rt, oscillation=1 + 3 * rt,
                     grace=1.5, sustain=1.5 + (1 - self.rc),
                     run=0.5 + 3 * self.rc, arpeggio=1 + 2 * self.ic,
                     syncopation=0.3 + 3 * self.rc, phrase=0.5 + 2.5 * self.ic)
            inflect = self.diatonic and self.rng.random() < (1 - hs) * self.ic
            plan.append((root, w, inflect))
        return plan

    # archetypes ------------------------------------------------------------
    def _dur_unit(self):
        # half-pulse notes become available with rhythmic complexity
        return 0.5 if self.rng.random() < 0.15 + 0.6 * self.rc else 1.0

    def _start_degree(self, root):
        ct = self.chord(root)
        mid = int(round((self.dmin + self.dmax) / 2.0 - 2))
        d = int(self.rng.choice(ct)) + self.m * int(round((mid - root) / float(self.m)))
        return self.clamp_deg(d)

    def _leap(self):
        """Melodic step size in degrees, larger with intervallic complexity."""
        r = self.rng.random()
        if r < 0.65 - 0.45 * self.ic:
            return int(self.rng.choice([-1, 1]))
        if r < 0.9 - 0.2 * self.ic:
            return int(self.rng.choice([-2, 2]))
        return int(self.rng.choice([-4, -3, 3, 4, 5]))

    def make_archetype(self, kind, root, target_len=None):
        rng = self.rng
        notes = []
        d0 = self._start_degree(root)
        if kind == "repeat":
            k = int(rng.integers(2, 5))
            u = self._dur_unit()
            for j in range(k):
                notes.append(Note(j * u, u * 0.9 + 0.1 * u, d0, 1.0 if j == 0 else 0.8))
        elif kind == "grace":
            dg = self.clamp_deg(d0 + int(rng.choice([-1, 1, 2])))
            notes.append(Note(0, 0.5, dg, 0.7))
            notes.append(Note(0.5, float(rng.choice([1.5, 2.5, 3.5])), d0, 1.0))
        elif kind == "sustain":
            k = 1 if rng.random() < 0.6 else 2
            t = 0.0
            for j in range(k):
                dur = float(rng.choice([3, 4, 6, 8]))
                d = d0 if j == 0 else self.clamp_deg(d0 + self._leap())
                notes.append(Note(t, dur, d, 0.9))
                t += dur
        elif kind == "run":
            k = int(rng.integers(4, 7))
            direction = 1 if rng.random() < 0.5 else -1
            u = 0.5 if (self.rc > 0.35 and rng.random() < 0.8) else 1.0
            d = d0
            for j in range(k):
                notes.append(Note(j * u, u, self.clamp_deg(d), 1.0 if j == 0 else 0.75))
                d += direction * (1 if rng.random() > self.ic * 0.5 else 2)
        elif kind == "arpeggio":
            ct = self.chord(root)
            k = int(rng.integers(3, 5))
            u = self._dur_unit()
            base = d0 - (d0 - root) % self.m
            seq = [base + ct[j % 3] - root + (self.m if j >= 3 else 0) for j in range(k)]
            if rng.random() < 0.5:
                seq = seq[::-1]
            for j, d in enumerate(seq):
                notes.append(Note(j * u, u, self.clamp_deg(d), 1.0 if j == 0 else 0.8))
        elif kind == "syncopation":
            t = float(rng.choice([0.5, 1.0])) if self.rc > 0.2 else 1.0
            k = int(rng.integers(2, 4))
            d = d0
            for j in range(k):
                dur = float(rng.choice([1.0, 1.5, 2.0])) if self.rc > 0.4 else float(rng.choice([1.0, 2.0]))
                notes.append(Note(t, dur, self.clamp_deg(d), 1.0 if j == 0 else 0.85))
                t += dur
                d += self._leap()
        elif kind == "oscillation":
            k = int(rng.integers(4, 7))
            u = self._dur_unit()
            d1 = self.clamp_deg(d0 + int(rng.choice([1, -1, 2])))
            for j in range(k):
                notes.append(Note(j * u, u, d0 if j % 2 == 0 else d1, 0.9 if j % 2 == 0 else 0.75))
        else:  # phrase
            k = int(rng.integers(5, 9))
            t = 0.0
            d = d0
            apex = int(rng.integers(2, k))
            for j in range(k):
                u = self._dur_unit()
                if j == k - 1:
                    u = float(rng.choice([1.0, 2.0, 3.0]))
                notes.append(Note(t, u, self.clamp_deg(d), 1.0 if j == 0 else 0.8))
                t += u
                step = abs(self._leap())
                d += step if j < apex else -step
        # optional leading rest (syncopated entrance) with rhythmic complexity
        if kind not in ("syncopation",) and rng.random() < 0.25 * self.rc:
            for n_ in notes:
                n_.on += 1.0
        cell = Cell()
        cell.notes = notes
        cell.archetype = kind
        cell.field_root = root
        cell.origin = "new"
        self._fit_length(cell, target_len)
        return cell

    def _fit_length(self, cell, target_len):
        cell.finish()
        if target_len is None:
            # Riley model: occasionally a trailing rest gives breathing space
            if self.rng.random() < 0.18:
                cell.length += 1
            return
        tgt = max(1, int(round(target_len)))
        if cell.length < tgt:
            # extend by repeating the motif or by a rest
            if self.rng.random() < 0.5 and cell.notes:
                span = cell.length
                extra = [n_.copy() for n_ in cell.notes]
                for n_ in extra:
                    n_.on += span
                    n_.acc *= 0.85
                cell.notes += [n_ for n_ in extra if n_.on + n_.dur <= tgt + 0.01]
            cell.finish()
            cell.length = max(cell.length, tgt)
        elif cell.length > tgt * 1.6 and len(cell.notes) > 1:
            keep = [n_ for n_ in cell.notes if n_.on < tgt]
            if keep:
                cell.notes = keep
                last = cell.notes[-1]
                last.dur = max(0.5, min(last.dur, tgt - last.on))
            cell.finish()

    # transformations ------------------------------------------------------
    def transform(self, prev, root, target_len):
        rng = self.rng
        c = Cell()
        c.notes = [n_.copy() for n_ in prev.notes]
        c.field_root = root
        c.archetype = prev.archetype
        ops = ["transpose", "extend", "contract", "displace", "augment", "ornament",
               "invert", "rhythm"]
        weights = [2, 2, 1.5, 1.5 * (0.3 + self.rc), 1, 1, 0.6 + self.ic, 1 + self.rc]
        tot = sum(weights)
        op = ops[int(rng.choice(len(ops), p=[w / tot for w in weights]))]
        sounding = [n_ for n_ in c.notes if n_.deg is not None]
        if op == "transpose" and sounding:
            sh = int(rng.choice([-2, -1, 1, 2]))
            for n_ in sounding:
                n_.deg = self.clamp_deg(n_.deg + sh)
        elif op == "extend" and sounding:
            last = c.notes[-1]
            new = Note(last.on + last.dur, float(rng.choice([0.5, 1.0, 1.0, 2.0])),
                       self.clamp_deg((last.deg if last.deg is not None else 0) + self._leap()), 0.75)
            c.notes.append(new)
        elif op == "contract" and len(c.notes) > 2:
            if rng.random() < 0.5:
                c.notes = c.notes[1:]
                sh = c.notes[0].on
                for n_ in c.notes:
                    n_.on -= sh
            else:
                c.notes = c.notes[:-1]
        elif op == "displace":
            for n_ in c.notes:
                n_.on += 1.0 if self.rc < 0.6 or rng.random() < 0.5 else 0.5
        elif op == "augment" and c.notes:
            j = int(rng.integers(0, len(c.notes)))
            add = c.notes[j].dur
            c.notes[j].dur *= 2
            for n_ in c.notes[j + 1:]:
                n_.on += add
        elif op == "ornament" and sounding:
            j = int(rng.integers(0, len(c.notes)))
            tgt_n = c.notes[j]
            if tgt_n.deg is not None and tgt_n.dur >= 1.0:
                g = Note(tgt_n.on, 0.5, self.clamp_deg(tgt_n.deg + int(rng.choice([-1, 1]))), 0.65)
                tgt_n.on += 0.5
                tgt_n.dur -= 0.5
                c.notes.insert(j, g)
        elif op == "invert" and len(sounding) > 1:
            axis = sounding[0].deg
            for n_ in sounding:
                n_.deg = self.clamp_deg(axis - (n_.deg - axis))
        else:  # rhythm: swap two durations / dot a note
            if len(c.notes) > 1:
                a = int(rng.integers(0, len(c.notes) - 1))
                da, db = c.notes[a].dur, c.notes[a + 1].dur
                c.notes[a].dur, c.notes[a + 1].dur = db, da
                c.notes[a + 1].on = c.notes[a].on + c.notes[a].dur
                for k in range(a + 2, len(c.notes)):
                    c.notes[k].on = c.notes[k - 1].on + c.notes[k - 1].dur
        c.notes.sort(key=lambda n_: n_.on)
        c.origin = op
        self._fit_length(c, target_len)
        return c

    def harmonise(self, cell, root, inflect):
        """Pull notes toward the harmonic field (stability) and apply the
        chromatic inflection of the plan."""
        stability = self.P["harmonic_stability"] if self.P["mode"] == "generative" else 0.75
        for j, n_ in enumerate(cell.notes):
            if n_.deg is None:
                continue
            long_or_first = (j == 0) or n_.dur >= 2
            if long_or_first and self.rng.random() < stability:
                n_.deg = self.clamp_deg(self.nearest_chord_tone(n_.deg, root))
            n_.chrom = 0.0
            if inflect and (n_.deg % self.m) == 3 and self.m == 7:
                n_.chrom = 1.0  # raised fourth
            elif (self.P["mode"] == "generative" and self.ic > 0.6 and n_.dur <= 0.5
                  and self.rng.random() < (self.ic - 0.6) * 0.8):
                n_.chrom = float(self.rng.choice([-1.0, 1.0]))  # chromatic passing tone
        cell.field_root = root

    def generate(self, n, riley):
        plan = self.riley_plan(n) if riley else self.generative_plan(n)
        cells = []
        prev = None
        for i, (root, w, inflect) in enumerate(plan):
            u = i / max(1, n - 1)
            if riley:
                tl = None
            else:
                tl = max(1.0, self.P["cell_length"] * float(self.rng.uniform(0.6, 1.5)))
            use_prev = prev is not None and self.rng.random() < self.mc and i < n - 1
            if i == 0:
                kind = "grace" if riley else self._pick(w)
                c = self.make_archetype(kind, root, tl)
            elif i == n - 1:
                c = self.make_archetype("oscillation", 0, tl)
            elif use_prev and not (riley and plan[i - 1][0] != root and self.rng.random() < 0.5):
                c = self.transform(prev, root, tl)
            else:
                c = self.make_archetype(self._pick(w), root, tl)
            # Riley model: section-level length breathing
            if riley and u > 0.45 and u < 0.8 and c.length < 3 and self.rng.random() < 0.4:
                c.length += 2
            self.harmonise(c, root, inflect)
            c.finish()
            if riley and c.length > 16:
                c.notes = [n_ for n_ in c.notes if n_.on < 16]
                c.finish()
            pitches = [self.midi(n_.deg, n_.chrom) for n_ in c.notes if n_.deg is not None]
            if not pitches:
                c.notes = [Note(0, 1, self._start_degree(root), 1.0)]
                c.finish()
                pitches = [self.midi(c.notes[0].deg)]
            c.mean_pitch = float(sum(pitches) / len(pitches))
            cells.append(c)
            prev = c
        return cells

    def _pick(self, w):
        keys = sorted(w.keys())
        p = [w[k] for k in keys]
        s = sum(p)
        return keys[int(self.rng.choice(len(keys), p=[x / s for x in p]))]


def motivic_similarity(a, b):
    """Rough similarity of two synthetic cells (interval + rhythm profile), 0..1."""
    def prof(c):
        s = [n_ for n_ in c.notes if n_.deg is not None]
        iv = [s[k + 1].deg - s[k].deg for k in range(len(s) - 1)]
        du = [n_.dur for n_ in s]
        return iv, du
    ia, da = prof(a)
    ib, db = prof(b)
    def seq_sim(x, y):
        if not x and not y:
            return 1.0
        if not x or not y:
            return 0.0
        n = max(len(x), len(y))
        m = min(len(x), len(y))
        same = sum(1 for k in range(m) if abs(x[k] - y[k]) < 1e-6)
        return same / float(n)
    return 0.5 * seq_sim(ia, ib) + 0.5 * seq_sim(da, db)


# ----------------------------------------------------------------------------
# 1c) Audio corpus analysis and segmentation
# ----------------------------------------------------------------------------

def stft_mag(x, sr, n_fft=2048, hop=512):
    import numpy as np
    if len(x) < n_fft:
        x = np.pad(x, (0, n_fft - len(x)))
    win = np.hanning(n_fft)
    frames = np.lib.stride_tricks.sliding_window_view(x, n_fft)[::hop]
    return np.abs(np.fft.rfft(frames * win, axis=1)), hop


def frame_features(x, sr):
    import numpy as np
    n_fft = 2048 if sr >= 32000 else 1024
    hop = n_fft // 4
    S, hop = stft_mag(x, sr, n_fft, hop)
    freqs = np.fft.rfftfreq(n_fft, 1.0 / sr)
    rms = np.sqrt(np.mean(S ** 2, axis=1) * 2.0 / n_fft) + 1e-12
    flux = np.concatenate([[0.0], np.sum(np.maximum(0.0, np.diff(np.log1p(S), axis=0)), axis=1)])
    cent = np.sum(S * freqs[None, :], axis=1) / (np.sum(S, axis=1) + 1e-12)
    times = (np.arange(S.shape[0]) * hop + n_fft / 2.0) / sr
    return dict(S=S, freqs=freqs, rms=rms, flux=flux, cent=cent, times=times, hop=hop, n_fft=n_fft)


def estimate_pitch(seg, sr):
    """Autocorrelation pitch (60-1000 Hz) with a confidence 0..1."""
    import numpy as np
    n = min(len(seg), int(0.08 * sr))
    if n < int(0.02 * sr):
        return 0.0, 0.0
    start = max(0, len(seg) // 2 - n // 2)
    y = seg[start:start + n] * np.hanning(n)
    y = y - np.mean(y)
    if np.max(np.abs(y)) < 1e-6:
        return 0.0, 0.0
    f = np.fft.rfft(y, 2 * n)
    ac = np.fft.irfft(np.abs(f) ** 2)[:n]
    ac /= (ac[0] + 1e-12)
    lmin, lmax = int(sr / 1000.0), min(n - 1, int(sr / 60.0))
    if lmax <= lmin + 2:
        return 0.0, 0.0
    k = lmin + int(np.argmax(ac[lmin:lmax]))
    conf = float(max(0.0, min(1.0, ac[k])))
    return float(sr / k), conf


def peak_pick(odf, times, min_gap):
    import numpy as np
    med = np.median(odf)
    mad = np.median(np.abs(odf - med)) + 1e-9
    from scipy.ndimage import median_filter
    local = median_filter(odf, size=9, mode="nearest")
    thr = np.maximum(local + 1.5 * mad, med + 2.0 * mad)
    peaks = []
    last = -1e9
    for k in range(1, len(odf) - 1):
        if odf[k] > thr[k] and odf[k] >= odf[k - 1] and odf[k] >= odf[k + 1]:
            if times[k] - last >= min_gap:
                peaks.append(k)
                last = times[k]
    return peaks


def segment_corpus(x, sr, P, pulse_s, rng):
    """Return a list of (start_sample, end_sample, is_onset) segments."""
    import numpy as np
    from scipy.ndimage import uniform_filter1d
    F = frame_features(x, sr)
    times, rms, flux, cent = F["times"], F["rms"], F["flux"], F["cent"]
    dur = len(x) / float(sr)
    method = P["segmentation"]
    min_len = max(0.06, 0.5 * pulse_s)
    max_len = max(1.2, min(4.0, 6 * pulse_s))
    # onset detection function: flux + positive log-energy derivative
    le = np.log(rms)
    dle = np.concatenate([[0.0], np.maximum(0.0, np.diff(le))])
    odf = flux / (np.max(flux) + 1e-12) + 0.5 * dle / (np.max(dle) + 1e-12)
    # an onset must be an energy rise, not just spectral fluctuation
    # (noise and vibrato produce flux peaks without a real attack)
    cand = peak_pick(odf, times, min_len)
    pre_n = max(2, int(0.06 * sr / F["hop"]))
    post_n = max(1, int(0.04 * sr / F["hop"]))
    onsets = []
    for k in cand:
        before = le[max(0, k - pre_n):max(1, k - 1)]
        after = le[k:min(len(le), k + post_n + 1)]
        if len(before) and len(after) and 8.686 * (np.max(after) - np.mean(before)) >= 6.0:
            onsets.append(float(times[k]))
    onset_rate = len(onsets) / max(dur, 1e-6)

    def energy_valleys(target_len):
        sm = uniform_filter1d(le, size=max(3, int(0.05 * sr / F["hop"])))
        cands = [k for k in range(1, len(sm) - 1) if sm[k] <= sm[k - 1] and sm[k] <= sm[k + 1]]
        bounds = [0.0]
        for k in cands:
            if times[k] - bounds[-1] >= max(min_len, 0.6 * target_len):
                bounds.append(float(times[k]))
        return bounds

    def novelty_split(t0, t1):
        """Split a long stretch at the strongest spectral-centroid / energy change."""
        out = [t0]
        k0 = int(np.searchsorted(times, t0))
        k1 = int(np.searchsorted(times, t1))
        seg_len = t1 - t0
        if k1 - k0 < 6 or seg_len <= max_len:
            return out
        lc = np.log(cent[k0:k1] + 1.0)
        nov = np.abs(np.diff(uniform_filter1d(lc, 5))) + 0.5 * np.abs(np.diff(uniform_filter1d(le[k0:k1], 5)))
        npieces = int(math.ceil(seg_len / max_len))
        for j in range(1, npieces):
            # strongest novelty in a window around the regular split point
            centre = t0 + seg_len * j / npieces
            lo_k = int(np.searchsorted(times, centre - 0.35 * max_len)) - k0
            hi_k = int(np.searchsorted(times, centre + 0.35 * max_len)) - k0
            lo_k, hi_k = max(1, lo_k), min(len(nov) - 1, hi_k)
            if hi_k > lo_k:
                kk = lo_k + int(np.argmax(nov[lo_k:hi_k]))
                out.append(float(times[k0 + kk]))
            else:
                out.append(centre)
        return out

    if method == "uniform":
        L = 4 * pulse_s
        bounds = list(np.arange(0.0, dur, L))
        is_on = [False] * len(bounds)
    elif method == "onsets":
        bounds = [0.0] + [t for t in onsets if t > min_len]
        is_on = [False] + [True] * (len(bounds) - 1)
    elif method == "energy":
        bounds = energy_valleys(max(0.4, 3 * pulse_s))
        is_on = [False] * len(bounds)
    else:  # adaptive
        if onset_rate >= 0.6 and len(onsets) >= 4:
            bounds = [0.0] + [t for t in onsets if t > min_len]
            is_on = [False] + [True] * (len(bounds) - 1)
        else:
            bounds = energy_valleys(max(0.5, 3 * pulse_s))
            is_on = [False] * len(bounds)
            # keep strong onsets inside onset-poor material
            for t in onsets:
                if all(abs(t - b) > min_len for b in bounds):
                    bounds.append(t)
                    is_on.append(True)
            order = np.argsort(bounds)
            bounds = [bounds[k] for k in order]
            is_on = [is_on[k] for k in order]
        # split stretches that are too long for a cell
        nb, ni = [], []
        ends = bounds[1:] + [dur]
        for b, e, o in zip(bounds, ends, is_on):
            pieces = novelty_split(b, e)
            for j, pb in enumerate(pieces):
                nb.append(pb)
                ni.append(o if j == 0 else False)
        bounds, is_on = nb, ni
    # build segments, merge too-short ones forward
    segs = []
    ends = bounds[1:] + [dur]
    for b, e, o in zip(bounds, ends, is_on):
        if segs and (e - b) < min_len:
            s0, _, so = segs[-1]
            segs[-1] = (s0, e, so)
            continue
        segs.append((b, e, o))
    if len(segs) > 1 and segs[-1][1] - segs[-1][0] < min_len:
        s0, _, so = segs[-2]
        segs[-2] = (s0, segs[-1][1], so)
        segs.pop()
    # cap very long segments (methods that do not split)
    capped = []
    for b, e, o in segs:
        if e - b > 2 * max_len:
            n = int(math.ceil((e - b) / max_len))
            for j in range(n):
                capped.append((b + (e - b) * j / n, b + (e - b) * (j + 1) / n, o if j == 0 else False))
        else:
            capped.append((b, e, o))
    # snap boundaries to the quietest sample within +/- 5 ms
    w = int(0.005 * sr)
    out = []
    for b, e, o in capped:
        bs = int(b * sr)
        es = min(len(x), int(e * sr))
        if not o and bs > w:
            lo = max(0, bs - w)
            bs = lo + int(np.argmin(np.abs(x[lo:bs + w])))
        if es < len(x) - w:
            lo = max(bs + 1, es - w)
            if es + w > lo:
                es = lo + int(np.argmin(np.abs(x[lo:es + w])))
        if es - bs > int(0.03 * sr):
            out.append((bs, es, o))
    return out, F, onset_rate


def build_corpus_cells(x, sr, P, pulse_s, rng, notes):
    import numpy as np
    segs, F, onset_rate = segment_corpus(x, sr, P, pulse_s, rng)
    gmax = float(np.max(np.abs(x)) + 1e-12)
    cells = []
    for (bs, es, o) in segs:
        a = x[bs:es].copy()
        rms = float(np.sqrt(np.mean(a ** 2)) + 1e-12)
        if 20 * math.log10(rms / gmax) < -50:
            continue  # silence
        spec = np.abs(np.fft.rfft(a * np.hanning(len(a))))
        fr = np.fft.rfftfreq(len(a), 1.0 / sr)
        cent = float(np.sum(spec * fr) / (np.sum(spec) + 1e-12))
        f0, conf = estimate_pitch(a, sr)
        flat = float(np.exp(np.mean(np.log(spec + 1e-12))) / (np.mean(spec) + 1e-12))
        c = Cell()
        c.audio = a
        c.audio_onset = bool(o)
        c.src_time = bs / float(sr)
        c.feat = dict(rms=rms, cent=cent, f0=f0, conf=conf, dur=len(a) / float(sr),
                      flat=flat, attack=float(np.argmax(np.abs(a)) / float(sr)))
        c.length = max(1, int(math.ceil(c.feat["dur"] / pulse_s - 1e-6)))
        env = np.abs(a)
        # attack positions inside the cell (for coincidence measures)
        k = max(1, int(pulse_s * sr))
        blocks = [float(np.max(env[j:j + k])) for j in range(0, len(env), k)]
        thr = 0.5 * max(blocks)
        c.onset_pulses = [j for j, v in enumerate(blocks)
                          if v >= thr and (j == 0 or blocks[j - 1] < 0.7 * v)] or [0]
        c.archetype = "audio"
        c.origin = "segment"
        c.mean_pitch = 12 * math.log2(f0 / 440.0) + 69 if (f0 > 0 and conf > 0.5) else 0.0
        cells.append(c)
    if not cells:
        raise ParamError("The selected Sound produced no usable (non-silent) segments.")
    n_found = len(cells)
    nmax = P["n_cells"]
    if len(cells) > nmax:
        # keep the most salient segments, in their temporal order
        sal = np.array([c.feat["rms"] * (0.5 + min(1.0, c.feat["dur"])) for c in cells])
        keep = sorted(np.argsort(-sal)[:nmax])
        cells = [cells[k] for k in keep]
        notes.append("Segmentation found %d segments; the %d most salient were kept (Number of cells)."
                     % (n_found, nmax))
    # ordering
    order = P["ordering"]
    idx = list(range(len(cells)))
    if order == "energy":
        idx.sort(key=lambda k: cells[k].feat["rms"])
    elif order == "brightness":
        idx.sort(key=lambda k: cells[k].feat["cent"])
    elif order == "pitch":
        pitched = [k for k in idx if cells[k].feat["conf"] > 0.5 and cells[k].feat["f0"] > 0]
        unp = [k for k in idx if k not in pitched]
        pitched.sort(key=lambda k: cells[k].feat["f0"])
        unp.sort(key=lambda k: cells[k].feat["cent"])
        idx = pitched + unp
        if unp:
            notes.append("Pitch ordering: %d pitched segments by f0, then %d unpitched by centroid."
                         % (len(pitched), len(unp)))
    elif order == "similarity":
        feats = np.array([[math.log(c.feat["rms"]), math.log(c.feat["cent"] + 1.0),
                           c.feat["flat"], math.log(c.feat["dur"])] for c in cells])
        sd = feats.std(axis=0)
        sd[sd < 1e-9] = 1.0
        z = (feats - feats.mean(axis=0)) / sd
        left = set(range(1, len(cells)))
        chain = [0]
        while left:
            last = chain[-1]
            nxt = min(left, key=lambda k: float(np.sum((z[k] - z[last]) ** 2)))
            chain.append(nxt)
            left.remove(nxt)
        idx = chain
    elif order == "random":
        idx = list(rng.permutation(len(cells)))
    cells = [cells[k] for k in idx]
    info = dict(segments_found=n_found, onset_rate=onset_rate,
                strategy=P["segmentation"])
    if P["segmentation"] == "adaptive":
        info["strategy"] = "adaptive (onsets)" if onset_rate >= 0.6 else "adaptive (energy valleys + novelty)"
    return cells, info


# ----------------------------------------------------------------------------
# 2) Performers and the multi-agent simulation
# ----------------------------------------------------------------------------

class Performer(object):
    pass


def make_performers(P, rng, cells, synth):
    import numpy as np
    N = P["n_performers"]
    perf = []
    ld = P["leadership_diversity"]
    tim_profiles = ["mallet", "pluck", "organ", "reed", "bell", "warm"]
    # register preference: spread across the ensemble, then shuffled
    regs = np.linspace(-1.0, 1.0, N)
    rng.shuffle(regs)
    for i in range(N):
        p = Performer()
        p.i = i

        def trait(centre, spread):
            return float(np.clip(centre + spread * rng.normal(), 0.0, 1.0))
        p.persistence = trait(P["persistence"], 0.18)
        p.leadership = trait(0.5, 0.05 + 0.45 * ld)
        p.conformity = trait(P["conformity"], 0.15)
        p.listening = trait(P["listening"], 0.15)
        p.silence = trait(P["rest_probability"], 0.5 * P["rest_probability"] + 0.02)
        p.dyn_indep = trait(P["dynamic_independence"], 0.15)
        p.rhythm_indep = trait(P["canon_probability"], 0.15)
        p.timbre_indep = trait(P["timbral_diversity"], 0.15)
        p.rep_var = trait(P["repetition_variability"], 0.1)
        # personal rate of progression: performers drift apart as cohesion falls
        p.rate = float(2.0 ** np.clip(rng.normal(0.0, 0.7 * (1.0 - P["cohesion"])), -1.5, 1.5))
        p.register = float(regs[i])
        # dynamic identity: a base level and a habitual repetition shape
        p.base_db = float(np.clip(rng.normal(0.0, 5.0 * P["dynamic_independence"]), -9, 6))
        p.dyn_shape = str(rng.choice(["flat", "cresc", "dim", "swell"]))
        # micro-phase: a constant, personal displacement against the pulse
        p.phase_ms = float(np.clip(rng.normal(0.0, 25.0 * P["microtiming"]), -40, 40))
        # timbre
        if synth:
            if P["timbre"] == "mixed":
                k = int((p.register + 1) / 2 * 5.999)
                order = ["warm", "pluck", "organ", "reed", "mallet", "bell"]
                p.timbre = order[k]
                if rng.random() < P["timbral_diversity"] * 0.5:
                    p.timbre = str(rng.choice(tim_profiles))
            else:
                p.timbre = P["timbre"]
            p.octave = int(np.round(p.register * (0.4 + 1.2 * P["timbral_diversity"]) * 0.9))
        else:
            p.timbre = "corpus"
            p.octave = 0
        p.bright = float(np.clip(rng.normal(0.0, 1.0) * 1.2 * p.timbre_indep, -1.5, 1.5))
        p.attack_var = float(rng.uniform(0.6, 1.6) if P["timbral_diversity"] > 0 else 1.0)
        p.detune = float(rng.normal(0.0, 4.0 * P["timbral_diversity"]))  # cents
        # individual partial phases: identical notes from two performers do
        # not add coherently (no artificial +6 dB per doubling in unison)
        p.phase_seed = int(rng.integers(1, 2 ** 31 - 1))
        # corpus transformations (constant identity per performer)
        p.semis = 0.0
        p.stretch = 1.0
        p.filt_tilt = 0.0
        p.filt_peak = 0.0
        if not synth:
            pt, tt, st = P["pitch_transform"], P["time_transform"], P["spectral_transform"]
            if P["preserve_identity"]:
                pt, tt, st = 0.5 * pt, 0.5 * tt, 0.6 * st
            if pt > 0:
                if P["preserve_identity"]:
                    choices = [0.0, 12.0 * np.sign(p.register), 7.0 * np.sign(p.register)]
                    p.semis = float(choices[int(rng.random() * 3 * pt) % 3]) if rng.random() < pt * 1.6 else 0.0
                else:
                    p.semis = float(np.round(np.clip(p.register * 12 * pt + rng.normal(0, 5 * pt), -24, 24)))
            if tt > 0:
                p.stretch = float(np.round(2.0 ** np.clip(rng.normal(0.0, 0.9 * tt), -1.5, 1.5) * 20) / 20)
            if st > 0:
                p.filt_tilt = float(np.clip(p.bright * 6.0 * st, -9, 9))  # dB/oct
                p.filt_peak = float(rng.uniform(300, 4000)) if rng.random() < st else 0.0
        # spatial
        perf.append(p)
    # spatial base positions ordered by register (low left -> high right),
    # then slightly interleaved so neighbours differ
    order = sorted(range(N), key=lambda k: perf[k].register)
    spread = P["spatial_spread"]
    for rank, k in enumerate(order):
        x = -1.0 + 2.0 * rank / max(1, N - 1)
        perf[k].pan0 = float(spread * x)
        perf[k].pan_period = float(rng.uniform(25.0, 70.0))
        perf[k].pan_phase = float(rng.uniform(0, 2 * math.pi))
    # entry order: leaders tend to enter first
    for p in perf:
        p.entry_key = -p.leadership + 0.6 * rng.random()
    return perf


def density_curve(u):
    """Scheduled ensemble density used to shape rests (form), 0..1."""
    base = 0.9
    dips = 0.40 * math.exp(-((u - 0.38) / 0.045) ** 2) + 0.32 * math.exp(-((u - 0.66) / 0.045) ** 2)
    return base - dips


class Simulation(object):

    def __init__(self, P, cells, perf, rng, synth):
        self.P, self.cells, self.perf, self.rng, self.synth = P, cells, perf, rng, synth
        self.n = len(cells)
        self.N = len(perf)
        self.pulse = 60.0 / (P["tempo"] * P["subdivision"])
        self.T = P["target_duration"] / self.pulse            # ticks
        self.Tmax = max(1.6 * self.T, self.T + 60.0 / self.pulse)
        self.adaptive = P["mode"] == "adaptive"
        self.D = P["max_distance"]
        self.enforce = bool(P["enforce_distance"])
        self.coh = P["cohesion"]
        self.events = []          # note/audio events (dicts)
        self.spans = []           # (perf, cell, t0, t1, joined) playing spans in ticks
        self.pos = []             # (perf, cell, t0, t1) position spans incl. rests
        self.violations = 0
        self.max_spread = 0
        self.canon_offsets = 0
        self.cell_starts = 0
        self.coinc_hits = 0
        self.coinc_total = 0
        self.rests = 0
        self.safety = False
        self.t_conv = None
        self.t_all = None
        self.decisions = 0
        self.early_withdrawn = 0
        lead_in = 2 * P["subdivision"] if P["audible_pulse"] else 0
        W = min(0.07 * self.T, 25.0 / self.pulse) if P["staggered"] else 0.0
        self.W = W
        ranked = sorted(range(self.N), key=lambda k: perf[k].entry_key)
        for r, k in enumerate(ranked):
            p = perf[k]
            if P["staggered"] and self.N > 1:
                frac = r / float(self.N - 1)
                frac = frac ** 1.3
                p.entry_tick = int(round(lead_in + W * frac + rng.uniform(0, 0.25) * P["subdivision"] * (r > 0)))
            else:
                p.entry_tick = lead_in
        # body: arrival of the ensemble mean at the last cell around 0.86 T
        self.t_arrive = (0.85 if P["convergence"] else 1.0) * self.T
        self.ticks_per_cell = max(1.0, (self.t_arrive - 0.5 * W) / self.n)

    # per-performer cell geometry (corpus time-stretch changes the slot) ----
    def geom(self, p, ci):
        key = (p.i, ci)
        g = self._geom.get(key)
        if g is not None:
            return g
        c = self.cells[ci]
        if self.synth or abs(p.stretch - 1.0) < 1e-6:
            L, ons = c.length, list(c.onset_pulses)
        else:
            L = max(1, int(math.ceil(c.feat["dur"] * p.stretch / self.pulse - 1e-6)))
            ons = sorted(set(int(op * p.stretch) for op in c.onset_pulses))
        g = (L, ons, set(o % L for o in ons))
        self._geom[key] = g
        return g

    # ensemble observation -------------------------------------------------
    def active(self):
        return [p for p in self.perf if p.state in ("play", "rest")]

    def heard_density(self, p, t):
        """Density the performer heard about 'lag' ticks ago (listening latency)."""
        lag = (2.0 + 4.0 * (1.0 - p.listening)) / self.pulse
        win = 2.0 / self.pulse
        lo, hi = t - lag - win, t - lag
        vals = [c for (tt, c) in self.dens_hist if lo <= tt <= hi]
        if not vals:
            return None
        return sum(vals) / float(len(vals) * self.N)

    def neighbours(self, p, act):
        others = [q for q in act if q is not p]
        k = max(2, min(len(others), self.N // 4))
        return sorted(others, key=lambda q: abs(q.pan - p.pan))[:k]

    def schedule_pos(self, t):
        u = (t - 0.5 * self.W) / max(1.0, self.t_arrive - 0.5 * self.W)
        return max(0.0, min(1.0, u)) * (self.n - 1)

    def reference_cell(self, p, act):
        """What the performer measures as 'where the ensemble is'."""
        others = [q for q in act if q is not p]
        if not others:
            return float(p.cell)
        glob = sum(q.cell for q in others) / float(len(others))
        if self.adaptive:
            # local: spatial neighbours (nearest pans)
            k = max(2, min(len(others), 3))
            near = sorted(others, key=lambda q: abs(q.pan - p.pan))[:k]
            loc = sum(q.cell for q in near) / float(len(near))
        else:
            # local: performers in the same region of the sequence
            win = max(2, self.D)
            near = [q for q in others if abs(q.cell - p.cell) <= win]
            loc = (sum(q.cell for q in near) / float(len(near))) if near else float(p.cell)
        return self.coh * glob + (1.0 - self.coh) * loc

    # decisions --------------------------------------------------------------
    def plan_reps(self, p, cell_idx, t):
        mean_reps = max(1.0, self.ticks_per_cell / self.geom(p, cell_idx)[0])
        mean_reps *= 2.0 ** ((p.persistence - 0.5) * 1.6)
        mean_reps /= p.rate
        act = self.active()
        if act:
            m = sum(q.cell for q in act) / float(len(act))
            lag = self.schedule_pos(t) - m
            mean_reps *= math.exp(-0.45 * max(-4.0, min(4.0, lag)))
        if self.in_convergence(t) and cell_idx < self.n - 1:
            mean_reps = min(mean_reps, 2.0)
        shape = 1.0 / (0.8 * p.rep_var ** 2 + 0.04)
        r = self.rng.gamma(shape, mean_reps / shape)
        return max(1, int(round(r)))

    def in_convergence(self, t):
        if not self.P["convergence"]:
            return False
        if self.t_conv is not None:
            return True
        act = self.active()
        front = max([q.cell for q in act]) if act else 0
        if t >= 0.80 * self.T or (front >= self.n - 1 and t >= 0.75 * self.T):
            self.t_conv = t
            return True
        return False

    def can_advance(self, p, act):
        if not self.enforce:
            return True
        lo = min(q.cell for q in act)
        return (p.cell + 1) - lo <= self.D

    def is_bottleneck(self, p, act):
        if len(act) < 2:
            return False
        lo = min(q.cell for q in act)
        hi = max(q.cell for q in act)
        return p.cell == lo and (hi - lo) >= self.D

    def choose_offset(self, p, cell_idx, t):
        """Canon / phase displacement of a new cell entry, in pulses."""
        L, my_ons, _ = self.geom(p, cell_idx)
        if L <= 1:
            return 0
        if self.adaptive:
            # listen to temporal coincidence with others on nearby cells
            others = [q for q in self.perf if q is not p and q.state == "play"
                      and abs(q.cell - cell_idx) <= 1]
            if others and self.rng.random() < 0.3 + 0.7 * p.listening:
                scores = []
                for k in range(L):
                    hits = 0
                    for op in my_ons:
                        tau = t + k + op
                        for q in others:
                            qL, _, qs = self.geom(q, q.cell)
                            if ((tau - q.cur_start) % qL) in qs:
                                hits += 1
                    scores.append(hits)
                lock = p.conformity * (1.0 - p.rhythm_indep)
                if lock > 0.35:
                    k = int(max(range(L), key=lambda j: (scores[j], -j)))
                else:
                    k = int(min(range(L), key=lambda j: (scores[j], j)))
                if k:
                    self.canon_offsets += 1
                return k
        if self.rng.random() < p.rhythm_indep:
            self.canon_offsets += 1
            return int(self.rng.integers(1, L))
        return 0

    def choose_variant(self, p, cell_idx):
        """Register / spectral alternative (adaptive mode listens for crowding)."""
        if not self.adaptive:
            return 0
        same = [q for q in self.perf if q is not p and q.state == "play" and q.cell == cell_idx]
        if len(same) < 2 or self.rng.random() > p.listening:
            return 0
        home = sum(1 for q in same if q.variant == 0)
        alt = len(same) - home
        return 1 if home > alt + 1 else 0

    def start_cell(self, p, t, cell_idx, joined):
        p.cell = cell_idx
        p.reps = 0
        p.planned = self.plan_reps(p, cell_idx, t)
        p.state = "play"
        off = self.choose_offset(p, cell_idx, t) if (joined or p.just_returned) else 0
        p.just_returned = False
        p.variant = self.choose_variant(p, cell_idx)
        p.cur_start = t + off
        p.span_start = t + off
        p.span_joined = joined and off == 0
        self.cell_starts += 1
        self.play_rep(p, p.cur_start)

    def play_rep(self, p, t):
        c = self.cells[p.cell]
        p.cur_start = t
        rep = p.reps
        # dynamic shape across repetitions
        L = max(1, p.planned)
        # repetition position within the PLANNED repetitions, clamped: a
        # performer that repeats beyond its plan (waiting for others, or on
        # the last cell) holds the end of its shape instead of extrapolating
        # it (v1.0.0 reached +46.5 dB / -29 dB here)
        x = min(1.0, max(0.0, rep / float(L - 1))) if L > 1 else 0.0
        shape_db = {"flat": 0.0, "cresc": -3 + 6 * x, "dim": 3 - 6 * x,
                    "swell": -3 + 6 * math.sin(math.pi * x)}[p.dyn_shape]
        db = p.base_db + 1.2 * p.dyn_indep * shape_db + p.fade_db
        if self.adaptive:
            act = [q for q in self.perf if q.state == "play"]
            load = len(act) / float(self.N)
            db -= 6.0 * p.listening * (load - 0.5)
        gain = 10.0 ** (db / 20.0)
        self.emit(p, c, t, gain)
        self.coincidence_probe(p, t)
        p.next_tick = t + self.geom(p, p.cell)[0]
        heapq.heappush(self.queue, (p.next_tick, self.counter(), p.i))

    def coincidence_probe(self, p, t):
        others = [q for q in self.perf if q is not p and q.state == "play" and q.cur_start <= t]
        if not others:
            return
        # share of the other sounding performers that attack on the same pulse
        for op in self.geom(p, p.cell)[1]:
            tau = t + op
            hits = 0
            for q in others:
                qL, _, qs = self.geom(q, q.cell)
                if ((tau - q.cur_start) % qL) in qs:
                    hits += 1
            self.coinc_hits += hits / float(len(others))
            self.coinc_total += 1

    def emit(self, p, c, t, gain):
        self.events.append((p.i, p.cell, t, gain, p.variant))

    def close_span(self, p, t_end):
        if p.span_start is not None and t_end > p.span_start:
            self.spans.append((p.i, p.cell, p.span_start, t_end, 1 if p.span_joined else 0))
        p.span_start = None

    def close_pos(self, p, t_end):
        if p.pos_start is not None and t_end > p.pos_start:
            self.pos.append((p.i, p.cell, p.pos_start, t_end))
        p.pos_start = None

    def counter(self):
        self._ctr += 1
        return self._ctr

    # main loop ----------------------------------------------------------------
    def run(self):
        P = self.P
        rng = self.rng
        self.queue = []
        self._ctr = 0
        self._geom = {}
        self.dens_hist = []
        for c in self.cells:
            c.onset_set = set(op % c.length for op in c.onset_pulses)
        for p in self.perf:
            p.state = "wait"
            p.cell = 0
            p.reps = 0
            p.planned = 1
            p.variant = 0
            p.span_start = None
            p.pos_start = None
            p.cur_start = 0
            p.fade_db = 0.0
            p.final_left = None
            p.just_returned = False
            p.pan = p.pan0
            heapq.heappush(self.queue, (p.entry_tick, self.counter(), p.i))
        self.end_tick = 0
        guard = 0
        while self.queue:
            guard += 1
            if guard > 5000000:
                raise RuntimeError("Simulation guard exceeded")
            t, _, i = heapq.heappop(self.queue)
            p = self.perf[i]
            self.decisions += 1
            self.dens_hist.append((t, sum(1 for q in self.perf if q.state == "play")))
            if len(self.dens_hist) > 4000:
                self.dens_hist = self.dens_hist[-3000:]
            self.update_pan(p, t)
            if p.state == "wait":
                act = self.active()
                start = 0
                if act and self.enforce:
                    start = max(0, max(q.cell for q in act) - self.D)
                p.pos_start = t
                p.cell = start
                p.just_returned = True
                self.start_cell(p, t, start, joined=False)
                p.pos_start = t
                continue
            if p.state == "done":
                continue
            if p.state == "rest":
                self.end_rest(p, t)
                continue
            # p.state == "play": a repetition just ended at tick t
            p.reps += 1
            self.decide(p, t)
            act = self.active()
            if act:
                spread = max(q.cell for q in act) - min(q.cell for q in act)
                self.max_spread = max(self.max_spread, spread)
                if self.enforce and spread > self.D:
                    self.violations += 1
        self.end_tick = max([s[3] for s in self.spans] + [0])

    def update_pan(self, p, t):
        P = self.P
        sec = t * self.pulse
        mv = P["spatial_movement"]
        drift = 0.35 * mv * math.sin(2 * math.pi * sec / p.pan_period + p.pan_phase)
        beh = P["spatial_behaviour"]
        if beh == "drift":
            target = p.pan0 + drift
        else:
            act = self.active()
            if beh == "group" and act:
                cells_occ = sorted(set(q.cell for q in act))
                if len(cells_occ) > 1:
                    r = cells_occ.index(min(cells_occ, key=lambda c: abs(c - p.cell)))
                    gx = -1.0 + 2.0 * r / (len(cells_occ) - 1)
                else:
                    gx = 0.0
                target = P["spatial_spread"] * (0.75 * gx) + 0.25 * p.pan0 + drift
            elif beh == "progression":
                prog = -1.0 + 2.0 * p.cell / max(1, self.n - 1)
                target = P["spatial_spread"] * 0.6 * prog + 0.4 * p.pan0 + drift
            else:
                target = p.pan0 + drift
        # glide (time constant ~4 s): never jumps
        dt = max(0.0, sec - getattr(p, "pan_time", sec))
        a = 1.0 - math.exp(-dt / 4.0) if hasattr(p, "pan_time") else 1.0
        p.pan = float(max(-1.0, min(1.0, p.pan + a * (target - p.pan))))
        p.pan_time = sec

    def end_rest(self, p, t):
        """Re-entry after a rest, at a non-aligned tick (canon by return)."""
        if self.adaptive and t < getattr(p, "rest_cap", t) and self.t_all is None \
                and not self.in_convergence(t):
            heard = self.heard_density(p, t)
            act0 = self.active()
            sparse = heard is None or heard < 0.5
            if not sparse and not self.is_bottleneck(p, act0) and self.rng.random() < 0.5 + 0.5 * p.listening:
                # keep listening: the texture is still full
                heapq.heappush(self.queue, (t + self.P["subdivision"], self.counter(), p.i))
                p.rest_end = t + self.P["subdivision"]
                return
        act = self.active()
        p.state = "play"
        p.just_returned = True
        nxt = p.cell
        others = [q for q in act if q is not p]
        if others and p.cell < self.n - 1:
            ref = self.reference_cell(p, act)
            if ref - p.cell > 1.0 and self.can_advance(p, act):
                nxt = p.cell + 1
        if nxt != p.cell:
            self.close_pos(p, t)
            p.pos_start = t
        self.start_cell(p, t, nxt, joined=False)

    def maybe_rest(self, p, t, act):
        if self.in_convergence(t) or self.t_all is not None:
            return False
        if not self.P["convergence"] and t >= 0.65 * self.T:
            return False
        if self.is_bottleneck(p, act):
            return False
        u = t / self.T
        pr = p.silence * (density_curve(1.0) / max(0.3, density_curve(u))) ** 2
        nb_rest = []
        if self.adaptive:
            heard = self.heard_density(p, t)
            if heard is not None:
                # delayed negative feedback: a dense texture heard a few
                # seconds ago makes the performer withdraw now
                pr += p.listening * 1.6 * max(0.0, heard - 0.55)
            # silence is contagious between spatial neighbours
            nb = self.neighbours(p, [q for q in self.perf if q.state in ("play", "rest")])
            nb_rest = [q for q in nb if q.state == "rest"]
            if nb:
                pr += p.listening * 1.2 * len(nb_rest) / float(len(nb))
        pr = max(0.0, min(0.8, pr))
        if self.rng.random() < pr:
            cl = self.geom(p, p.cell)[0]
            length = int(cl * self.rng.integers(1, 4) + self.rng.integers(0, max(1, cl)))
            length = max(self.P["subdivision"], length)
            if self.adaptive:
                # rest is re-evaluated every beat by listening (see end_rest)
                p.rest_cap = t + length * 2
                length = max(self.P["subdivision"], min(length, 2 * self.P["subdivision"]))
                # re-enter together with the neighbours already resting
                if nb_rest and self.rng.random() < 0.5 + 0.5 * p.listening:
                    ends = sorted(q.rest_end for q in nb_rest)
                    length = max(self.P["subdivision"], ends[len(ends) // 2] - t)
            self.close_span(p, t)
            p.state = "rest"
            p.rest_end = t + length
            self.rests += 1
            heapq.heappush(self.queue, (t + length, self.counter(), p.i))
            return True
        return False

    def finish(self, p, t):
        if self.t_all is None:
            self.early_withdrawn += 1
        self.close_span(p, t)
        self.close_pos(p, t)
        p.state = "done"

    def decide(self, p, t):
        P = self.P
        rng = self.rng
        act = self.active()
        last = self.n - 1
        # global ending conditions
        if t >= self.Tmax:
            self.safety = True
            self.finish(p, t)
            return
        if self.t_all is None and act and all(q.cell == last for q in act):
            if all(q.state != "wait" for q in self.perf):
                self.t_all = t
                # ending length in time (not repetitions): the rest of the
                # target duration, at least 6 % of it and at least 2 bars
                E = max(min(self.T - t, 0.15 * self.T), 0.06 * self.T, 4.0 * P["subdivision"] * 2)
                self.E = E
                ranks = sorted(act, key=lambda q: q.persistence + 0.35 * rng.random())
                for r, q in enumerate(ranks):
                    if P["organic_ending"]:
                        u = 0.3 + 0.7 * (r + 1) / float(len(ranks))
                        q.stop_at = t + E * u
                    else:
                        q.stop_at = t + max(2 * self.geom(q, last)[0], 0.5 * E)
                    q.end_start = t
        if self.t_all is not None:
            stop = getattr(p, "stop_at", t)
            if t >= stop:
                self.finish(p, t)
                return
            if P["organic_ending"]:
                # gradual individual diminuendo toward the own withdrawal
                start = getattr(p, "end_start", self.t_all)
                frac = (t - start) / max(1.0, stop - start)
                p.fade_db = -9.0 * max(0.0, min(1.0, frac))
            self.play_rep(p, t)
            return
        # dissolution without convergence: from 65 % of the target duration,
        # performers withdraw one by one wherever they are in the sequence
        if not P["convergence"] and t >= 0.65 * self.T:
            uu = (t / self.T - 0.65) / 0.35
            Lc0 = self.geom(p, p.cell)[0]
            hz = 0.02 + 0.10 * uu * uu * (0.5 + p.silence + (1.0 - p.persistence))
            if t >= self.T:
                hz = max(hz, 0.35)
            if rng.random() < 1.0 - (1.0 - min(0.95, hz)) ** min(2.0, Lc0 / 4.0):
                p.fade_db = 0.0
                self.finish(p, t)
                return
            p.fade_db = -6.0 * max(0.0, min(1.0, uu))
        if p.cell == last:
            # wait on the last cell for the others (repeat independently)
            self.play_rep(p, t)
            return
        # ------- normal progression decision at a cell boundary -------
        # probabilities below are per 4 pulses of playing time, so short
        # cells do not make a performer decide (and rush) more often
        Lc = self.geom(p, p.cell)[0]
        f = min(2.0, Lc / 4.0)

        # pace controller: > 0 when the ensemble is behind the schedule that
        # Target Duration implies, < 0 when it is ahead
        mean_c = (sum(q.cell for q in act) / float(len(act))) if act else p.cell
        lagc = self.schedule_pos(t) - mean_c
        pace = math.exp(max(-2.0, min(1.5, 0.6 * lagc)))
        own = self.schedule_pos(t) - p.cell      # personal lead/lag
        # at low cohesion the form guides only the ensemble as a whole
        pace *= math.exp(max(-1.0, min(1.0, 0.25 * self.coh * own)))

        def per_time(pr, paced=True):
            pr = max(0.0, min(0.999, pr * (pace if paced else 1.0)))
            return 1.0 - (1.0 - pr) ** f
        advance = p.reps >= p.planned
        ref = self.reference_cell(p, act)
        gap = ref - p.cell                    # > 0: I am behind
        pull = self.coh * p.conformity * gap * (0.3 + 0.7 * p.listening)
        if gap > 0 and not advance:
            if rng.random() < per_time(min(0.9, 0.35 * pull)):
                advance = True
        elif gap < 0 and advance:
            if rng.random() < min(0.9, 0.4 * (-pull) * (1.0 - 0.7 * p.leadership)):
                advance = False
        if advance and p.reps < 2 * p.planned and lagc < -1.0 and rng.random() < min(0.9, -0.3 * lagc):
            advance = False                   # the ensemble is ahead of the form
        if act and p.cell == max(q.cell for q in act) and not advance and lagc > -1.0:
            if rng.random() < per_time(0.15 * p.leadership):
                advance = True                # initiate progression
        if self.adaptive and not advance:
            # pattern distribution: when most of my spatial neighbours have
            # moved on, follow them (collective transitions / avalanches)
            nb = self.neighbours(p, act)
            if nb:
                ahead = sum(1 for q in nb if q.cell > p.cell) / float(len(nb))
                if ahead >= 0.5 and rng.random() < per_time(0.4 + 0.6 * p.listening):
                    advance = True
            here = sum(1 for q in act if q.cell == p.cell)
            nxt = sum(1 for q in act if q.cell == p.cell + 1)
            if not advance and nxt > here and rng.random() < per_time(0.5 * p.listening):
                advance = True
        if self.in_convergence(t):
            if rng.random() < per_time(0.3 + 0.5 * max(0.0, gap)):
                advance = True
        if self.is_bottleneck(p, act) and p.reps >= 1:
            # the others are waiting for me
            waited = p.reps * Lc
            if waited >= 8 / min(1.0, pace) or rng.random() < per_time(0.5 + 0.5 * p.listening):
                advance = True
        if advance and not self.can_advance(p, act):
            advance = False
        if not advance and p.reps >= 1:
            if self.maybe_rest(p, t, act):
                return
        if advance:
            self.close_span(p, t)
            self.close_pos(p, t)
            p.pos_start = t
            self.start_cell(p, t, p.cell + 1, joined=True)
        else:
            self.play_rep(p, t)


# ----------------------------------------------------------------------------
# 3) Sound generation
# ----------------------------------------------------------------------------

def midi_hz(m):
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


class Synth(object):
    """Cached note synthesis. A note waveform depends only on (performer
    voice, pitch); its duration is applied by cutting a cached long tone with
    a release, so repeated cells cost nothing."""

    def __init__(self, sr, P):
        self.sr = sr
        self.P = P
        self.cache = {}

    def family_gain(self, timbre):
        """Equal-energy balance between timbre families. Measured once per
        family on a neutral voice (mid register, no per-performer variation)
        over the first 0.4 s - a typical note - so a bell, a pluck and an organ
        playing the same note carry the same energy. Envelopes and the
        individual performer variations are untouched."""
        import numpy as np
        if not hasattr(self, "_fam"):
            self._fam = {}
        if timbre in self._fam:
            return self._fam[timbre]

        class Neutral(object):
            pass
        q = Neutral()
        q.i, q.timbre, q.bright, q.attack_var, q.detune, q.phase_seed = -1, timbre, 0.0, 1.0, 0.0, 12345
        saved = self.P["timbral_balance"]
        self.P["timbral_balance"] = 0
        y, _ = self.tone(q, 67.0)
        self.P["timbral_balance"] = saved
        n = int(0.4 * self.sr)
        rms = float(np.sqrt(np.mean(y[:n] ** 2)) + 1e-12)
        g = 0.25 / rms
        self._fam[timbre] = g
        return g

    def voice_key(self, p):
        return (p.i, p.timbre, round(p.bright, 2), round(p.attack_var, 2), round(p.detune, 1))

    def tone(self, p, midi):
        import numpy as np
        key = (self.voice_key(p), round(midi, 3))
        if key in self.cache:
            return self.cache[key]
        sr = self.sr
        f0 = midi_hz(midi) * 2.0 ** (p.detune / 1200.0)
        timbre = p.timbre
        nyq = 0.45 * sr
        b = p.bright
        if timbre == "mallet":
            ratios = [1.0, 3.93, 9.54, 2.0]
            amps = [1.0, 0.35 * 2 ** b, 0.12 * 2 ** b, 0.15]
            decays = [0.9, 0.25, 0.08, 0.5]
            att, sus, dur_s = 0.002, False, 2.2
        elif timbre == "pluck":
            ratios = [k * (1 + 0.0004 * k * k) for k in range(1, 17)]
            amps = [(1.0 / k) * (2 ** (b * (k - 1) / 8.0)) for k in range(1, 17)]
            decays = [1.4 / (1 + 0.35 * k) for k in range(1, 17)]
            att, sus, dur_s = 0.0015, False, 2.4
        elif timbre == "organ":
            ratios = [1, 2, 3, 4, 6, 8]
            amps = [1.0, 0.6, 0.35 * 2 ** b, 0.3, 0.15 * 2 ** b, 0.1 * 2 ** b]
            decays = [None] * 6
            att, sus, dur_s = 0.03, True, 4.0
        elif timbre == "reed":
            ratios = list(range(1, 15))
            amps = [(1.0 / k) * (1.0 if k % 2 else 0.35) * (2 ** (b * (k - 1) / 10.0)) for k in ratios]
            decays = [None] * len(ratios)
            att, sus, dur_s = 0.04, True, 4.0
        elif timbre == "bell":
            ratios = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166]
            amps = [0.6, 1.0, 0.7, 0.5, 0.45, 0.3 * 2 ** b, 0.25, 0.2 * 2 ** b, 0.12 * 2 ** b]
            decays = [3.0, 2.4, 1.6, 1.3, 1.1, 0.8, 0.7, 0.5, 0.35]
            att, sus, dur_s = 0.001, False, 3.5
        else:  # warm additive
            ratios = list(range(1, 11))
            amps = [(1.0 / (k * k)) * (2 ** (b * (k - 1) / 6.0)) for k in ratios]
            decays = [None] * len(ratios)
            att, sus, dur_s = 0.06, True, 4.0
        att *= p.attack_var
        n = int(dur_s * sr)
        t = np.arange(n) / float(sr)
        y = np.zeros(n)
        prng = np.random.default_rng([p.phase_seed, int(round(midi * 1000))])
        phases = prng.uniform(0, 2 * math.pi, len(ratios))
        for (r, a, d), phi in zip(zip(ratios, amps, decays), phases):
            f = f0 * r
            if f >= nyq or a <= 0:
                continue
            fade = 1.0 if f < 0.8 * nyq else (nyq - f) / (0.2 * nyq)   # soft band limit
            # higher partials decay faster at higher pitch (natural damping)
            ph = 2 * math.pi * f * t + phi
            if d is None:
                comp = np.sin(ph)
                if timbre == "warm":
                    comp = 0.5 * (comp + np.sin(ph * (1 + 0.0012) + 0.7))
            else:
                dd = d * (220.0 / max(110.0, f0)) ** 0.35
                comp = np.sin(ph) * np.exp(-t / dd)
            y += a * fade * comp
        ka = max(2, int(att * sr))
        y[:ka] *= 0.5 - 0.5 * np.cos(np.linspace(0, math.pi, ka))
        if timbre == "reed":
            # delayed gentle vibrato as amplitude shimmer (cheap, alias free)
            y *= 1.0 + 0.04 * np.sin(2 * math.pi * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
        y /= (np.max(np.abs(y)) + 1e-12)
        if self.P["timbral_balance"]:
            y = y * self.family_gain(timbre)
        self.cache[key] = (y, sus)
        return self.cache[key]

    def note(self, p, midi, dur_s):
        import numpy as np
        y, sus = self.tone(p, midi)
        sr = self.sr
        if sus:
            length = min(len(y), int((dur_s * 0.92) * sr) + int(0.09 * sr))
            rel = min(int(0.09 * sr), length // 2)
        else:
            length = min(len(y), max(int(dur_s * sr) + int(0.6 * sr), int(0.25 * sr)))
            rel = min(int(0.06 * sr), length // 2)
        out = y[:length].copy()
        if rel > 1:
            out[-rel:] *= 0.5 + 0.5 * np.cos(np.linspace(0, math.pi, rel))
        return out


def pulse_tick(sr, synth_mode, tonic_midi):
    import numpy as np
    n = int(0.12 * sr)
    t = np.arange(n) / float(sr)
    if synth_mode:
        f = midi_hz(tonic_midi + 24)
        while f > 0.4 * sr:
            f /= 2
        y = (np.sin(2 * math.pi * f * t) + 0.25 * np.sin(2 * math.pi * 3.0 * f * t)) * np.exp(-t / 0.035)
    else:
        rng = np.random.default_rng(7)
        y = rng.normal(size=n) * np.exp(-t / 0.006)
        from scipy.signal import butter, sosfilt
        sos = butter(2, [1500 / (sr / 2), min(0.95, 6000 / (sr / 2))], btype="band", output="sos")
        y = sosfilt(sos, y)
    k = int(0.001 * sr)
    y[:k] *= np.linspace(0, 1, k)
    return y / (np.max(np.abs(y)) + 1e-12)


def phase_vocoder(x, rate, n_fft=1024, hop=256):
    """Time-stretch by 1/rate (rate > 1 shortens), vectorised over bins."""
    import numpy as np
    if abs(rate - 1.0) < 1e-6:
        return x.copy()
    pad = n_fft
    xp = np.pad(x, (pad, pad + n_fft))
    win = np.hanning(n_fft)
    frames = np.lib.stride_tricks.sliding_window_view(xp, n_fft)[::hop]
    S = np.fft.rfft(frames * win, axis=1)
    steps = np.arange(0, S.shape[0] - 1, rate)
    omega = 2 * np.pi * hop * np.arange(S.shape[1]) / n_fft
    phase = np.angle(S[0])
    out_frames = np.empty((len(steps), S.shape[1]), dtype=complex)
    for j, s in enumerate(steps):
        k = int(s)
        frac = s - k
        mag = (1 - frac) * np.abs(S[k]) + frac * np.abs(S[k + 1])
        out_frames[j] = mag * np.exp(1j * phase)
        dphi = np.angle(S[k + 1]) - np.angle(S[k]) - omega
        dphi -= 2 * np.pi * np.round(dphi / (2 * np.pi))
        phase = phase + omega + dphi
    y = np.zeros(len(steps) * hop + n_fft)
    wsum = np.zeros_like(y)
    frames_t = np.fft.irfft(out_frames, n_fft, axis=1) * win
    for j in range(len(steps)):
        y[j * hop:j * hop + n_fft] += frames_t[j]
        wsum[j * hop:j * hop + n_fft] += win ** 2
    y /= np.maximum(wsum, 1e-3)
    target = int(round(len(x) / rate))
    y = y[pad:pad + target]
    return y


def resample(x, ratio):
    """Resample by ratio (output length = len(x) / ratio)."""
    import numpy as np
    from fractions import Fraction
    from scipy.signal import resample_poly
    fr = Fraction(ratio).limit_denominator(96)
    if fr.numerator == fr.denominator:
        return x.copy()
    return resample_poly(x, fr.denominator, fr.numerator)


class CorpusVoice(object):
    """Cached per-performer transformations of corpus cells."""

    def __init__(self, sr, P):
        self.sr, self.P = sr, P
        self.cache = {}

    def render(self, p, cell_idx, cell, variant):
        import numpy as np
        semis = p.semis
        if variant == 1:
            semis = float(np.round(semis + (12.0 if p.register < 0 else -12.0)))
        key = (cell_idx, semis, p.stretch, round(p.filt_tilt, 1), round(p.filt_peak, -1))
        if key in self.cache:
            return self.cache[key]
        sr = self.sr
        a = cell.audio
        y = a
        if abs(semis) > 1e-6 or abs(p.stretch - 1.0) > 1e-6:
            pr = 2.0 ** (semis / 12.0)
            # time factor: stretch; pitch: stretch by pr then resample by pr
            total_stretch = p.stretch * pr
            n_fft = 1024 if sr <= 48000 else 2048
            y = phase_vocoder(a, 1.0 / total_stretch, n_fft, n_fft // 4)
            if abs(pr - 1.0) > 1e-6:
                y = resample(y, pr)
        if abs(p.filt_tilt) > 1e-6 or p.filt_peak > 0:
            n = len(y)
            Y = np.fft.rfft(y, 2 * n)
            f = np.fft.rfftfreq(2 * n, 1.0 / sr)
            g_db = p.filt_tilt * np.log2(np.maximum(f, 50.0) / 1000.0)
            if p.filt_peak > 0:
                g_db += 9.0 * self.P["spectral_transform"] * np.exp(-0.5 * (np.log2(np.maximum(f, 1.0) / p.filt_peak) / 0.35) ** 2)
            g_db = np.clip(g_db, -24, 15)
            y = np.fft.irfft(Y * 10 ** (g_db / 20.0), 2 * n)[:n]
        # adaptive fades: keep a real attack sharp, soften a cut attack
        fin = int((0.001 if cell.audio_onset else 0.006) * sr)
        fout = int(min(0.012, 0.15 * len(y) / sr) * sr)
        y = y.copy()
        if fin > 1:
            y[:fin] *= np.linspace(0, 1, fin)
        if fout > 1:
            y[-fout:] *= np.linspace(1, 0, fout)
        rms = float(np.sqrt(np.mean(y ** 2)) + 1e-12)
        self.cache[key] = (y, rms)
        return self.cache[key]


def ensemble_room_ir(sr, amount, rng):
    import numpy as np
    rt = 0.6 + 2.2 * amount
    n = int((rt + 0.05) * sr)
    t = np.arange(n) / float(sr)
    env = np.exp(-6.91 * t / rt)
    pre = int(0.012 * sr)
    ir = np.zeros((n, 2))
    from scipy.signal import butter, sosfilt
    sos = butter(1, min(0.95, 6000.0 / (sr / 2)), output="sos")
    for ch in range(2):
        noise = rng.normal(size=n) * env
        noise[:pre] = 0
        noise = sosfilt(sos, noise)
        ir[:, ch] = noise / (np.sqrt(np.sum(noise ** 2)) + 1e-12)
    return ir


# ----------------------------------------------------------------------------
# 4) Rendering
# ----------------------------------------------------------------------------

def render(P, sim, cells, perf, gen, sr, rng_render, out_dir, notes):
    import numpy as np
    from scipy.signal import butter, sosfilt, oaconvolve
    pulse = sim.pulse
    synth = gen is not None
    N = len(perf)
    end_s = sim.end_tick * pulse
    tail = 3.6 if synth else 0.6
    room_len = (0.65 + 2.2 * P["room"]) if P["room"] > 0 else 0.0
    total = end_s + tail + room_len + 0.5
    n_total = int(total * sr) + 1
    master = np.zeros((n_total, 2))
    sy = Synth(sr, P) if synth else None
    cv = None if synth else CorpusVoice(sr, P)
    density_gain = 1.0 / math.sqrt(max(1.0, N / 6.0))
    # corpus loudness reference: median cell rms -> cells are levelled gently
    if not synth:
        rms_all = np.array([c.feat["rms"] for c in cells])
        ref_rms = float(np.median(rms_all))
    by_perf = [[] for _ in range(N)]
    for ev in sim.events:
        by_perf[ev[0]].append(ev)
    stem_paths = []
    hp = butter(2, 15.0 / (sr / 2), btype="high", output="sos")
    n_events = 0
    jitter = 0.012 * P["microtiming"]
    for i in range(N):
        p = perf[i]
        buf = np.zeros((n_total, 2))
        prng = np.random.default_rng(rng_render.integers(0, 2 ** 31))
        for (_, ci, tick, gain, variant) in by_perf[i]:
            c = cells[ci]
            t_cell = tick * pulse + p.phase_ms / 1000.0
            pan = pan_at(sim, p, tick)
            gl = math.cos((pan + 1) * math.pi / 4)
            gr = math.sin((pan + 1) * math.pi / 4)
            if synth:
                oct_shift = p.octave + (variant * (1 if p.register < 0 else -1))
                for nt in c.notes:
                    if nt.deg is None:
                        continue
                    midi = gen.midi(nt.deg, nt.chrom) + 12 * oct_shift
                    while midi < 28:
                        midi += 12
                    while midi > 100:
                        midi -= 12
                    y = sy.note(p, midi, nt.dur * pulse)
                    t0 = t_cell + nt.on * pulse + prng.normal(0, jitter)
                    k0 = max(0, int(round(t0 * sr)))
                    k1 = min(n_total, k0 + len(y))
                    if k1 <= k0:
                        continue
                    a = gain * nt.acc * density_gain * 0.5
                    seg = y[:k1 - k0] * a
                    buf[k0:k1, 0] += gl * seg
                    buf[k0:k1, 1] += gr * seg
                    n_events += 1
            else:
                y, rms = cv.render(p, ci, c, variant)
                lev = (ref_rms / rms) ** 0.5 if rms > 0 else 1.0   # gentle levelling
                lev = min(lev, 4.0)
                t0 = t_cell + prng.normal(0, jitter)
                k0 = max(0, int(round(t0 * sr)))
                k1 = min(n_total, k0 + len(y))
                if k1 <= k0:
                    continue
                a = gain * density_gain * lev * 0.5
                seg = y[:k1 - k0] * a
                buf[k0:k1, 0] += gl * seg
                buf[k0:k1, 1] += gr * seg
                n_events += 1
        buf = sosfilt(hp, buf, axis=0)
        master += buf
        if P["export_stems"] and P["stems_dir"]:
            path = os.path.join(P["stems_dir"], "performer_%02d_raw.npy" % (i + 1))
            np.save(path, buf.astype(np.float32))
            stem_paths.append(path)
    # audible pulse
    if P["audible_pulse"] and P["pulse_level"] > 0:
        tick_y = pulse_tick(sr, synth, gen.tonic if synth else 60)
        last_tick = int(math.ceil(sim.end_tick / P["subdivision"])) * P["subdivision"]
        pl = P["pulse_level"] * 0.5
        for k in range(0, last_tick + 1):
            k0 = int(round(k * pulse * sr))
            k1 = min(n_total, k0 + len(tick_y))
            if k1 <= k0:
                continue
            acc = 1.0 if k % P["subdivision"] == 0 else 0.7
            master[k0:k1, :] += (pl * acc * tick_y[:k1 - k0])[:, None] * 0.7071
    # ensemble room
    if P["room"] > 0:
        ir = ensemble_room_ir(sr, P["room"], np.random.default_rng(rng_render.integers(0, 2 ** 31)))
        wet_amt = 0.45 * P["room"]
        wet = np.zeros_like(master)
        for ch in range(2):
            mono = master[:, ch]
            w = oaconvolve(mono, ir[:, ch])[:n_total]
            wet[:, ch] = w
        master = master * (1.0 - 0.3 * P["room"]) + wet * wet_amt
    master = np.nan_to_num(master, nan=0.0, posinf=0.0, neginf=0.0)
    # DC check (after the 15 Hz high-pass)
    dc = float(np.max(np.abs(np.mean(master, axis=0))))
    # natural end: trim trailing silence, then a short cosine fade on silence
    peak = float(np.max(np.abs(master))) if master.size else 0.0
    if peak <= 0:
        raise RuntimeError("The rendered ensemble is silent.")
    thr = peak * 10 ** (-90 / 20.0)
    loud = np.where(np.max(np.abs(master), axis=1) > thr)[0]
    last = int(loud[-1]) if len(loud) else n_total - 1
    keep = min(n_total, last + int(0.25 * sr))
    master = master[:keep]
    fl = min(int(0.2 * sr), keep // 4)
    if fl > 1:
        master[-fl:] *= (0.5 + 0.5 * np.cos(np.linspace(0, math.pi, fl)))[:, None]
    # output level: one global gain (optionally a safety limiter)
    lev = output_level(master, sr, P, notes)
    g = lev["gain"]
    gcurve = lev["curve"]
    master *= g
    if gcurve is not None:
        master *= gcurve[:, None]
    master = np.clip(master, -1.0, 1.0)
    write_wav(os.path.join(out_dir, "ensemble.wav"), master, sr)
    # stems: same global gain, dry (no room), written as WAV
    stems_written = 0
    if stem_paths:
        for j, sp in enumerate(stem_paths):
            arr = np.load(sp)[:keep] * g
            if gcurve is not None:
                arr *= gcurve[:, None]
            write_wav(os.path.join(P["stems_dir"], "performer_%02d.wav" % (j + 1)), arr, sr)
            os.remove(sp)
            stems_written += 1
    out = dict(peak_before=peak, gain_db=20 * math.log10(g), duration=keep / float(sr),
               dc=dc, events=n_events, stems=stems_written, out_peak=float(np.max(np.abs(master))))
    out.update(lev)
    out["lufs_out"] = integrated_loudness(master, sr)
    return out


# ----------------------------------------------------------------------------
# Loudness (ITU-R BS.1770-4 / EBU R128 integrated loudness)
# ----------------------------------------------------------------------------

def k_weight(x, sr):
    import numpy as np
    from scipy.signal import lfilter
    f0, G, Q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    K = math.tan(math.pi * f0 / sr)
    Vh = 10 ** (G / 20.0)
    Vb = Vh ** 0.4996667741545416
    a0 = 1.0 + K / Q + K * K
    b1 = [(Vh + Vb * K / Q + K * K) / a0, 2.0 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0]
    a1 = [1.0, 2.0 * (K * K - 1.0) / a0, (1.0 - K / Q + K * K) / a0]
    f0, Q = 38.13547087602444, 0.5003270373238773
    K = math.tan(math.pi * f0 / sr)
    d = 1.0 + K / Q + K * K
    a2 = [1.0, 2.0 * (K * K - 1.0) / d, (1.0 - K / Q + K * K) / d]
    b2 = [1.0, -2.0, 1.0]
    return lfilter(b2, a2, lfilter(b1, a1, x, axis=0), axis=0)


def integrated_loudness(x, sr):
    """Gated integrated loudness in LUFS (stereo: L and R weight 1)."""
    import numpy as np
    if x.ndim == 1:
        x = x[:, None]
    y = k_weight(x, sr)
    blk = int(0.4 * sr)
    hop = int(0.1 * sr)
    if len(y) < blk:
        return float("-inf")
    ms = np.array([np.sum(np.mean(y[k:k + blk] ** 2, axis=0)) for k in range(0, len(y) - blk + 1, hop)])
    with np.errstate(divide="ignore"):
        lk = -0.691 + 10 * np.log10(ms + 1e-30)
    gated = ms[lk > -70.0]
    if not len(gated):
        return float("-inf")
    rel = -0.691 + 10 * np.log10(np.mean(gated)) - 10.0
    gated = ms[(lk > -70.0) & (lk > rel)]
    if not len(gated):
        return float("-inf")
    return float(-0.691 + 10 * np.log10(np.mean(gated)))


def output_level(master, sr, P, notes):
    """Output normalisation by ONE global gain. Loudness mode: reach the
    target integrated loudness unless that would push the peak above the
    ceiling - then the ceiling wins and the shortfall is reported (no
    compression). The optional safety limiter is the only process that
    changes the internal dynamics, and only on the peaks above the ceiling."""
    import numpy as np
    peak = float(np.max(np.abs(master)))
    ceiling = 10 ** (P["peak_db"] / 20.0)
    lufs_in = integrated_loudness(master, sr)
    mode = P["normalization"]
    curve = None
    limited_db = 0.0
    limited_frac = 0.0
    if mode == "loudness" and np.isfinite(lufs_in):
        g = 10 ** ((P["target_lufs"] - lufs_in) / 20.0)
        if peak * g > ceiling:
            if P["limiter"]:
                curve, limited_db, limited_frac = safety_limiter(master * g, sr, ceiling)
            else:
                g_peak = ceiling / peak
                notes.append("Loudness target %.1f LUFS not reached: the peak ceiling (%.1f dBFS) limits the gain; "
                             "the mix is %.1f LU below target (no limiter, dynamics untouched)."
                             % (P["target_lufs"], P["peak_db"], 20 * math.log10(g / g_peak)))
                g = g_peak
    elif mode == "peak" or (mode == "loudness" and not np.isfinite(lufs_in)):
        g = ceiling / peak
    else:  # none: protect against clipping only
        g = 1.0 if peak <= 0.999 else 0.999 / peak
        if g < 1.0:
            notes.append("Normalization off, but the mix peaked at %.2f: attenuated by %.1f dB to avoid clipping."
                         % (peak, 20 * math.log10(g)))
    return dict(gain=g, curve=curve, lufs_in=lufs_in, limited_db=limited_db, limited_frac=limited_frac)


def safety_limiter(x, sr, ceiling):
    """Look-ahead peak limiter: gain = min over a 10 ms window of
    ceiling/|x|, smoothed by a 5 ms Hann window inside that region, so the
    smoothed gain never exceeds what the loudest sample needs."""
    import numpy as np
    from scipy.ndimage import minimum_filter1d
    env = np.max(np.abs(x), axis=1)
    need = np.minimum(1.0, ceiling / np.maximum(env, 1e-12))
    w = max(3, int(0.005 * sr))
    mn = minimum_filter1d(need, size=2 * w + 1, mode="nearest")
    h = np.hanning(w + 2)[1:-1]
    h /= h.sum()
    curve = np.convolve(mn, h, mode="same")
    curve = np.minimum(curve, 1.0)
    red = curve < 0.9999
    return curve, float(-20 * np.log10(np.min(curve))), float(np.mean(red))


def pan_at(sim, p, tick):
    # pan positions were tracked at decision times; use the nearest record
    rec = sim.pan_log.get(p.i)
    if not rec:
        return p.pan0
    import bisect
    ticks = rec[0]
    k = bisect.bisect_right(ticks, tick) - 1
    return rec[1][max(0, k)]


# ----------------------------------------------------------------------------
# 5) Analysis data for the Praat visualisation (from simulation events)
# ----------------------------------------------------------------------------

def write_analysis(P, sim, cells, perf, out_dir, dur_s):
    import numpy as np
    pulse = sim.pulse
    n = len(cells)
    N = len(perf)
    # performer table with colours (ordered by register: warm low -> cool high)
    order = sorted(range(N), key=lambda k: perf[k].register)
    rank = {k: r for r, k in enumerate(order)}
    lines = ["performer\tred\tgreen\tblue\tpan\tregister\tpersistence\tleadership\tconformity\ttimbre\toffset"]
    for p in perf:
        h = 0.02 + 0.70 * rank[p.i] / max(1, N - 1)
        r, g, b = hsv_rgb(h, 0.62, 0.78)
        off = (rank[p.i] - (N - 1) / 2.0) / max(1.0, float(N)) * 0.7
        lines.append("%d\t%.2f\t%.2f\t%.2f\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%s\t%.4f" % (
            p.i + 1, r, g, b, p.pan0, p.register, p.persistence, p.leadership, p.conformity,
            p.timbre, off))
    write_text(os.path.join(out_dir, "performers.tsv"), "\n".join(lines) + "\n")
    # spans (seconds, cells 1-based)
    sl = ["performer\tcell\tstart\tend\tjoined"]
    for (i, c, t0, t1, j) in sorted(sim.spans, key=lambda s: (s[0], s[2])):
        sl.append("%d\t%d\t%.4f\t%.4f\t%d" % (i + 1, c + 1, t0 * pulse, t1 * pulse, j))
    write_text(os.path.join(out_dir, "spans.tsv"), "\n".join(sl) + "\n")
    # occupancy and metrics on a common time grid
    nb = int(min(600, max(60, dur_s / 0.25)))
    edges = np.linspace(0.0, dur_s, nb + 1)
    centres = 0.5 * (edges[:-1] + edges[1:])
    occ = np.zeros((n, nb))
    for (i, c, t0, t1, j) in sim.spans:
        a, b = t0 * pulse, t1 * pulse
        m = (centres >= a) & (centres < b)
        occ[c, m] += 1
    pos_cell = np.full((N, nb), np.nan)
    for (i, c, t0, t1) in sim.pos:
        m = (centres >= t0 * pulse) & (centres < t1 * pulse)
        pos_cell[i, m] = c
    playing = occ.sum(axis=0)
    density = playing / float(N)
    import warnings
    with np.errstate(all="ignore"), warnings.catch_warnings():
        warnings.simplefilter("ignore")
        valid = ~np.all(np.isnan(pos_cell), axis=0)
        disp = np.where(valid, np.nanmax(pos_cell, axis=0) - np.nanmin(pos_cell, axis=0), np.nan)
        prog = np.where(valid, np.nanmean(pos_cell, axis=0) / max(1, n - 1), np.nan)
    ml = ["time\tdensity\tdispersion\tprogression"]
    for k in range(nb):
        d = disp[k]
        pr = prog[k]
        ml.append("%.4f\t%.4f\t%s\t%s" % (centres[k], density[k],
                                          "%.3f" % d if np.isfinite(d) else "--undefined--",
                                          "%.4f" % pr if np.isfinite(pr) else "--undefined--"))
    write_text(os.path.join(out_dir, "metrics.tsv"), "\n".join(ml) + "\n")
    # occupancy as a Praat Matrix (short text format): x = time, y = cell
    dx = dur_s / nb
    hdr = ['File type = "ooTextFile"', 'Object class = "Matrix"', "",
           "0", "%.6f" % dur_s, str(nb), "%.8f" % dx, "%.8f" % (dx / 2),
           "0.5", "%.1f" % (n + 0.5), str(n), "1", "1"]
    body = []
    for c in range(n):
        body.append(" ".join("%d" % v for v in occ[c]))
    write_text(os.path.join(out_dir, "occupancy.Matrix"), "\n".join(hdr) + "\n" + "\n".join(body) + "\n")
    # summary statistics for the report
    act_mask = valid
    stats = dict(
        mean_density=float(np.mean(density[act_mask])) if act_mask.any() else 0.0,
        max_dispersion=float(np.nanmax(disp)) if act_mask.any() else 0.0,
        mean_dispersion=float(np.nanmean(disp)) if act_mask.any() else 0.0,
        max_occupancy=int(occ.max()) if occ.size else 0,
    )
    # subgroups: occupied cells separated by >= 2 empty cells count as separate groups
    groups = []
    for k in range(nb):
        cs = np.where(occ[:, k] > 0)[0]
        if len(cs) == 0:
            continue
        g = 1 + int(np.sum(np.diff(cs) > 2))
        groups.append(g)
    stats["mean_subgroups"] = float(np.mean(groups)) if groups else 0.0
    stats["max_subgroups"] = int(max(groups)) if groups else 0
    return stats


def hsv_rgb(h, s, v):
    i = int(h * 6.0) % 6
    f = h * 6.0 - int(h * 6.0)
    p_, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    return [(v, t, p_), (q, v, p_), (p_, v, t), (p_, q, v), (t, p_, v), (v, p_, q)][i]


# ----------------------------------------------------------------------------
# Orchestration
# ----------------------------------------------------------------------------

INACTIVE = {
    "riley": ["Mean cell length", "Repetition tendency", "Harmonic stability",
              "Segmentation", "Corpus ordering", "Pitch/Time/Spectral transformation",
              "Preserve source identity"],
    "generative": ["Segmentation", "Corpus ordering", "Pitch/Time/Spectral transformation",
                   "Preserve source identity"],
    "corpus": ["Pitch collection", "Pitch range", "Rhythmic/Intervallic complexity",
               "Motivic continuity", "Mean cell length", "Repetition tendency",
               "Harmonic stability", "Timbral profile"],
}


def run(P):
    import numpy as np
    t_start = time.time()
    out_dir = P["out_dir"]
    notes = []
    seed = P["seed"]
    if seed == 0:
        seed = int(time.time() * 1000) % 2147483647 or 1
        notes.append("Random seed 0: this run used seed %d (enter it to reproduce)." % seed)
    ss = np.random.SeedSequence(seed)
    rng_cells, rng_agents, rng_sim, rng_render = [np.random.default_rng(s) for s in ss.spawn(4)]
    mode = P["mode"]
    pulse_s = 60.0 / (P["tempo"] * P["subdivision"])
    corpus_info = None
    gen = None
    use_corpus = mode == "corpus" or (mode == "adaptive" and P["input_wav"])
    if use_corpus:
        log("Analysing and segmenting the corpus ...")
        sr, x = read_wav(P["input_wav"])
        if x.shape[1] > 1:
            notes.append("Input has %d channels: cells are cut from the channel mean; "
                         "each performer is a point source in the stereo field." % x.shape[1])
        mono = np.mean(x, axis=1)
        if not np.any(np.abs(mono) > 1e-7):
            raise ParamError("The selected Sound is silent.")
        if len(mono) / float(sr) < 0.5:
            raise ParamError("The selected Sound is shorter than 0.5 s; too short for a corpus.")
        cells, corpus_info = build_corpus_cells(mono, sr, P, pulse_s, rng_cells, notes)
        synth = False
    else:
        sr = P["sample_rate"]
        log("Generating %d cells (%s) ..." % (P["n_cells"], "Riley-inspired model"
                                              if mode in ("riley", "adaptive") else "generative patterns"))
        gen = CellGenerator(P, rng_cells)
        riley = mode in ("riley", "adaptive")
        if riley and mode == "adaptive":
            P = dict(P)
        cells = gen.generate(P["n_cells"], riley)
        synth = True
        if mode == "adaptive" and not P["input_wav"]:
            notes.append("Adaptive Ensemble without a selected Sound: cells from the Riley-inspired model.")
    # feasibility: one bare pass through the cells (every cell played once)
    # must fit comfortably in the target duration, or the form cannot unfold
    one_pass = sum(c.length for c in cells) * pulse_s
    if one_pass > 0.65 * P["target_duration"]:
        need = one_pass / 0.65
        raise ParamError(
            "Target duration %.0f s is too short for this cell sequence: playing each of the %d cells "
            "just once already takes %.0f s at %g BPM. Use a Target duration of at least %.0f s, "
            "fewer cells, or a faster tempo / finer subdivision."
            % (P["target_duration"], len(cells), one_pass, P["tempo"], math.ceil(need)))
    if one_pass < 0.02 * P["target_duration"]:
        notes.append("The cells are very short for this duration (one pass %.1f s): expect long repetitions."
                     % one_pass)
    perf = make_performers(P, rng_agents, cells, synth)
    log("Simulating %d performers over %d cells ..." % (len(perf), len(cells)))
    sim = Simulation(P, cells, perf, rng_sim, synth)
    # pan log: record pan at every decision for rendering
    sim.pan_log = {}
    orig_update = sim.update_pan

    def logged_update(p, t):
        orig_update(p, t)
        rec = sim.pan_log.setdefault(p.i, ([], []))
        rec[0].append(t)
        rec[1].append(p.pan)
    sim.update_pan = logged_update
    sim.run()
    if not sim.events:
        raise RuntimeError("The simulation produced no events.")
    log("Rendering %d cell repetitions ..." % len(sim.events))
    rinfo = render(P, sim, cells, perf, gen, sr, rng_render, out_dir, notes)
    stats = write_analysis(P, sim, cells, perf, out_dir, rinfo["duration"])
    # ---- report ----
    pulse = sim.pulse
    R = []
    R.append("Engine: cellular_ensemble.py %s   seed %d" % (VERSION, seed))
    R.append("Mode: %s   cells: %d   performers: %d   pulse %.3f s (%g BPM x %d)" % (
        {"riley": "Riley-Inspired Model", "generative": "Generative Patterns",
         "corpus": "Audio Corpus", "adaptive": "Adaptive Ensemble"}[mode],
        len(cells), len(perf), pulse, P["tempo"], P["subdivision"]))
    if corpus_info:
        R.append("Corpus: %d segments found (%s, %.2f onsets/s); %d cells in sequence, ordering: %s" % (
            corpus_info["segments_found"], corpus_info["strategy"], corpus_info["onset_rate"],
            len(cells), P["ordering"]))
        moved = sum(1 for p in perf if abs(p.semis) > 0 or abs(p.stretch - 1) > 0 or abs(p.filt_tilt) > 0 or p.filt_peak > 0)
        R.append("Corpus transformations: %d of %d performers transform the cells (others play them untouched)" % (moved, len(perf)))
    else:
        sims = [motivic_similarity(cells[k], cells[k + 1]) for k in range(len(cells) - 1)]
        trans = sum(1 for c in cells if c.origin not in ("new",))
        lens = [c.length for c in cells]
        R.append("Cells: %d derived by motivic transformation, %d new; length %d-%d pulses (mean %.1f); "
                 "successive similarity %.2f" % (trans, len(cells) - trans, min(lens), max(lens),
                                                  sum(lens) / float(len(lens)), sum(sims) / max(1, len(sims))))
    R.append("Target duration %.1f s; rendered %.1f s (last note ends %.1f s)" % (
        P["target_duration"], rinfo["duration"], sim.end_tick * pulse))
    if sim.t_conv is not None:
        R.append("Convergence phase began at %.1f s" % (sim.t_conv * pulse))
    if sim.t_all is not None and sim.early_withdrawn == 0:
        R.append("All performers reached the last cell at %.1f s" % (sim.t_all * pulse))
    elif sim.t_all is not None:
        R.append("Dissolving ending: %d performer(s) withdrew along the way; the remaining %d gathered on the last cell at %.1f s"
                 % (sim.early_withdrawn, len(perf) - sim.early_withdrawn, sim.t_all * pulse))
    else:
        R.append("Dissolving ending: the ensemble withdrew before gathering on the last cell")
    if sim.safety:
        R.append("SAFETY STOP: the simulation hit its time limit (%.0f s) and the ensemble withdrew." % (sim.Tmax * pulse))
    R.append("Measured: mean density %.2f, mean spread %.2f cells, max spread %d cells%s" % (
        stats["mean_density"], stats["mean_dispersion"], sim.max_spread,
        (" (limit %d, violations %d)" % (P["max_distance"], sim.violations)) if P["enforce_distance"] else " (limit off)"))
    R.append("Measured: subgroups mean %.2f / max %d; onset coincidence %.0f%% (share of other sounding performers attacking on the same pulse); canon offsets %d of %d cell entries; rests %d" % (
        stats["mean_subgroups"], stats["max_subgroups"],
        100.0 * sim.coinc_hits / max(1, sim.coinc_total), sim.canon_offsets, sim.cell_starts, sim.rests))
    R.append("Rendering: %d sounding events; residual DC %.1e; timbral loudness balancing %s" % (
        rinfo["events"], rinfo["dc"], "on" if P["timbral_balance"] else "off"))
    lvl = {"loudness": "loudness (target %.1f LUFS, ceiling %.1f dBFS)" % (P["target_lufs"], P["peak_db"]),
           "peak": "peak (%.1f dBFS)" % P["peak_db"], "none": "none (clip protection only)"}[P["normalization"]]
    R.append("Output level: %s; global gain %.2f dB; integrated loudness %.1f -> %.1f LUFS; peak %.1f dBFS" % (
        lvl, rinfo["gain_db"], rinfo["lufs_in"], rinfo["lufs_out"], 20 * math.log10(max(rinfo["out_peak"], 1e-12))))
    if rinfo["curve"] is not None:
        R.append("Safety limiter: max gain reduction %.1f dB on %.2f%% of the samples" % (
            rinfo["limited_db"], 100 * rinfo["limited_frac"]))
    ev_db = [20 * math.log10(max(e[3], 1e-9)) for e in sim.events]
    R.append("Per-repetition dynamics (performer profiles + shapes): %.1f to %.1f dB" % (min(ev_db), max(ev_db)))
    if rinfo["stems"]:
        R.append("Stems: %d dry performer stems written (same global gain, no ensemble room)" % rinfo["stems"])
    if mode in INACTIVE:
        inact = list(INACTIVE[mode])
        if mode == "riley":
            pass
        R.append("Inactive in this mode: " + ", ".join(inact))
    elif mode == "adaptive":
        R.append("Inactive in this mode: " + ", ".join(INACTIVE["corpus" if use_corpus else "riley"]))
    for nt in notes:
        R.append("Note: " + nt)
    R.append("Processing time %.1f s" % (time.time() - t_start))
    write_text(os.path.join(out_dir, "report.txt"), "\n".join(R) + "\n")
    write_text(os.path.join(out_dir, "status.txt"), "ok\n")
    log("Done.")
    return R


# ----------------------------------------------------------------------------
# 6) LIVE CORPUS (v1.3.0): an incremental, causal execution path
#
# The performer's microphone gestures become successive material
# GENERATIONS.  Each gesture is segmented by the Audio Corpus analysis
# (build_corpus_cells, unchanged); its cells are given global ids so the
# existing per-performer machinery (geom, choose_offset, coincidence_probe,
# CorpusVoice) works across generations.  The ensemble is the offline
# Simulation's decision logic run incrementally, cell boundary by cell
# boundary, with the fixed-duration controllers replaced by local ones:
#   - no target duration, no schedule, no convergence phase;
#   - a generation's sequence is a circle: after its last cell a performer
#     goes on with the first one (a new "lap"); distances, cohesion and the
#     maximum pattern distance use the unwrapped position (lap x n + cell);
#   - a new generation is adopted by each performer at its own time, spread
#     over the Material transition duration (leaders early, persistent
#     performers late), at a repetition boundary; until then it goes on with
#     the previous material.
# Capture gate: GREEN (ready -> recording, started by sound, never by
# silence, with a pre-roll) / RED (analysing, then developing for the
# minimum development time).  Audio: the decisions run a little ahead of
# playback; every repetition becomes a voice placed on the sample clock;
# the mixer (voices + ensemble room + output level + peak limiter) runs in
# a worker thread and fills a short buffer that the output callback copies.
# No feedback protection in this version: use headphones.
# ----------------------------------------------------------------------------

LIVE_VERSION = VERSION
LIVE_DWELL_S = 6.0            # mean playing time per cell (the offline schedule's role)
LIVE_LOOKAHEAD_S = 0.35       # decisions are taken this far ahead of playback
LIVE_BLOCK = 1024             # mixer block (samples)
LIVE_BUFFER_S = 0.5           # mixed audio kept ready for the output callback (covers an analysis)
LIVE_FRAME_S = 0.01           # capture-gate analysis frame
LIVE_PREROLL_S = 0.30         # kept before the trigger
LIVE_ON_DB = 15.0             # trigger: this far above the noise floor ...
LIVE_ON_ABS_DB = -55.0        # ... and above this absolute level ...
LIVE_ON_FRAMES = 3            # ... for this many frames in a row (30 ms)
LIVE_OFF_DB = 8.0             # silence (end of a gesture): below floor + this
LIVE_END_SILENCE_S = 0.6      # silence that ends a gesture after its minimum length
LIVE_MIN_SOUND_S = 0.5        # shorter gestures (after trimming) are refused
LIVE_TARGET_RMS_DB = -26.0    # each gesture's median cell level is set to this
LIVE_END_S = 12.0             # END: the ensemble withdraws over about this long
LIVE_LIMIT = 10 ** (-1.0 / 20.0)    # peak ceiling of the limiter (-1 dBFS)
LIVE_HEARTBEAT_S = 20.0


def _db(v):
    return 20.0 * math.log10(max(float(v), 1e-12))


class LiveSim(Simulation):
    """The offline Simulation's musical decisions, run incrementally."""

    def __init__(self, P, perf, rng, sr):
        import numpy as np
        self.P, self.perf, self.rng, self.synth = P, perf, rng, False
        self.np = np
        self.sr = sr
        self.N = len(perf)
        self.pulse = 60.0 / (P["tempo"] * P["subdivision"])
        self.adaptive = False
        self.D = P["max_distance"]
        self.enforce = bool(P["enforce_distance"])
        self.coh = P["cohesion"]
        self.cells = {}            # global cell id -> Cell
        self.gens = {}             # generation -> dict(base, n, ref_rms, t)
        self.newest = 0
        self.queue = []
        self._ctr = 0
        self._geom = {}
        self.dens_hist = []
        self.events = []           # not kept (bounded): only counters
        self.spans, self.pos = [], []
        self.canon_offsets = self.cell_starts = self.coinc_hits = self.coinc_total = 0
        self.rests = 0
        self.decisions = 0
        self.t_conv = None
        self.t_all = None
        self.ending = False
        self.dwell = LIVE_DWELL_S / self.pulse
        self.out = []              # emitted (perf, cell, tick, gain, variant) not yet voiced
        self.n_events = 0
        self.adoptions = 0
        self.adopt_log = []
        for p in perf:
            p.state = "wait"
            p.gen = 0
            p.idx = 0
            p.lap = 0
            p.cell = -1
            p.reps = 0
            p.planned = 1
            p.variant = 0
            p.span_start = None
            p.pos_start = None
            p.cur_start = 0
            p.fade_db = 0.0
            p.just_returned = False
            p.pan = p.pan0
            p.adopt_tick = None
            p.next_tick = None

    # ---- positions --------------------------------------------------------
    def n_of(self, g):
        return self.gens[g]["n"]

    def upos(self, p):
        return p.lap * self.n_of(p.gen) + p.idx

    def set_pos(self, p, g, u):
        n = self.n_of(g)
        p.gen = g
        p.lap = int(u // n)
        p.idx = int(u % n)
        p.cell = self.gens[g]["base"] + p.idx

    def active(self):
        return [p for p in self.perf if p.state in ("play", "rest")]

    def same_gen(self, p, act):
        return [q for q in act if q.gen == p.gen]

    # ---- material ---------------------------------------------------------
    def add_generation(self, cells, t_now, transition_s):
        """A new gesture: its cells get global ids; each performer receives
        an adoption time inside the transition (leaders first)."""
        import numpy as np
        g = self.newest + 1
        base = (max(self.cells) + 1) if self.cells else 0
        for k, c in enumerate(cells):
            self.cells[base + k] = c
            c.onset_set = set(op % c.length for op in c.onset_pulses)
        rms = np.array([c.feat["rms"] for c in cells])
        self.gens[g] = dict(base=base, n=len(cells), ref_rms=float(np.median(rms)), t=t_now)
        self.newest = g
        W = max(0.0, transition_s) / self.pulse
        keys = sorted(self.perf, key=lambda q: -q.leadership + 0.8 * q.persistence + 0.5 * self.rng.random())
        for r, q in enumerate(keys):
            frac = (r / float(max(1, self.N - 1))) ** 1.3
            if g == 1 and not self.P["staggered"]:
                frac = 0.0
            q.adopt_tick = int(round(t_now + W * frac + (self.rng.uniform(0, 0.25) * self.P["subdivision"] if r else 0)))
            if q.state == "wait":
                heapq.heappush(self.queue, (q.adopt_tick, self.counter(), q.i))
        return g

    def drop_unused(self, live_cells):
        """Generations older than the newest that no performer plays or rests
        on, and no sounding voice uses, are removed."""
        used = set(p.gen for p in self.perf if p.state in ("play", "rest"))
        gone = []
        for g in sorted(self.gens):
            if g == self.newest or g in used:
                continue
            G = self.gens[g]
            ids = range(G["base"], G["base"] + G["n"])
            if any(i in live_cells for i in ids):
                continue
            for i in ids:
                self.cells.pop(i, None)
            self._geom = {k: v for k, v in self._geom.items() if k[1] not in ids}
            del self.gens[g]
            gone.append((g, ids))
        return gone

    # ---- decisions (offline logic, local controllers) ----------------------
    def plan_reps(self, p, cell_idx, t):
        mean_reps = max(1.0, self.dwell / self.geom(p, cell_idx)[0])
        mean_reps *= 2.0 ** ((p.persistence - 0.5) * 1.6)
        mean_reps /= p.rate
        shape = 1.0 / (0.8 * p.rep_var ** 2 + 0.04)
        r = self.rng.gamma(shape, mean_reps / shape)
        return max(1, int(round(r)))

    def in_convergence(self, t):
        return False

    def can_advance(self, p, act):
        if not self.enforce:
            return True
        sg = self.same_gen(p, act)
        lo = min(self.upos(q) for q in sg) if sg else self.upos(p)
        return (self.upos(p) + 1) - lo <= self.D

    def is_bottleneck(self, p, act):
        sg = self.same_gen(p, act)
        if len(sg) < 2:
            return False
        us = [self.upos(q) for q in sg]
        return self.upos(p) == min(us) and (max(us) - min(us)) >= self.D

    def reference_u(self, p, act):
        others = [q for q in self.same_gen(p, act) if q is not p]
        if not others:
            return float(self.upos(p))
        glob = sum(self.upos(q) for q in others) / float(len(others))
        win = max(2, self.D)
        me = self.upos(p)
        near = [self.upos(q) for q in others if abs(self.upos(q) - me) <= win]
        loc = (sum(near) / float(len(near))) if near else float(me)
        return self.coh * glob + (1.0 - self.coh) * loc

    def update_pan(self, p, t):
        P = self.P
        sec = t * self.pulse
        mv = P["spatial_movement"]
        drift = 0.35 * mv * math.sin(2 * math.pi * sec / p.pan_period + p.pan_phase)
        beh = P["spatial_behaviour"]
        target = p.pan0 + drift
        if beh == "group" and p.state in ("play", "rest") and p.gen in self.gens:
            act = self.same_gen(p, self.active())
            occ = sorted(set(self.upos(q) for q in act))
            if len(occ) > 1:
                r = occ.index(min(occ, key=lambda c: abs(c - self.upos(p))))
                gx = -1.0 + 2.0 * r / (len(occ) - 1)
            else:
                gx = 0.0
            target = P["spatial_spread"] * (0.75 * gx) + 0.25 * p.pan0 + drift
        elif beh == "progression" and p.state in ("play", "rest") and p.gen in self.gens:
            prog = -1.0 + 2.0 * p.idx / max(1, self.n_of(p.gen) - 1)
            target = P["spatial_spread"] * 0.6 * prog + 0.4 * p.pan0 + drift
        dt = max(0.0, sec - getattr(p, "pan_time", sec))
        a = 1.0 - math.exp(-dt / 4.0) if hasattr(p, "pan_time") else 1.0
        p.pan = float(max(-1.0, min(1.0, p.pan + a * (target - p.pan))))
        p.pan_time = sec

    def emit(self, p, c, t, gain):
        self.out.append((p.i, p.cell, t, gain, p.variant))
        self.n_events += 1

    def close_span(self, p, t_end):
        p.span_start = None

    def close_pos(self, p, t_end):
        p.pos_start = None

    def start_in(self, p, t, g, u, joined):
        self.set_pos(p, g, u)
        p.reps = 0
        p.planned = self.plan_reps(p, p.cell, t)
        p.state = "play"
        off = self.choose_offset(p, p.cell, t) if (joined or p.just_returned) else 0
        p.just_returned = False
        p.variant = 0
        p.cur_start = t + off
        p.span_start = t + off
        p.span_joined = joined and off == 0
        self.cell_starts += 1
        self.play_rep(p, p.cur_start)

    def play_rep(self, p, t):
        c = self.cells[p.cell]
        p.cur_start = t
        rep = p.reps
        L = max(1, p.planned)
        x = min(1.0, max(0.0, rep / float(L - 1))) if L > 1 else 0.0
        shape_db = {"flat": 0.0, "cresc": -3 + 6 * x, "dim": 3 - 6 * x,
                    "swell": -3 + 6 * math.sin(math.pi * x)}[p.dyn_shape]
        db = p.base_db + 1.2 * p.dyn_indep * shape_db + p.fade_db
        self.emit(p, c, t, 10.0 ** (db / 20.0))
        self.coincidence_probe(p, t)
        p.next_tick = t + self.geom(p, p.cell)[0]
        heapq.heappush(self.queue, (p.next_tick, self.counter(), p.i))

    def adopt(self, p, t):
        """switch to the newest generation, near the others already there"""
        act = [q for q in self.active() if q.gen == self.newest and q is not p]
        start = 0
        if act and self.enforce:
            start = max(0, max(self.upos(q) for q in act) - self.D)
        p.just_returned = True
        self.adoptions += 1
        if len(self.adopt_log) < 20000:
            self.adopt_log.append((p.i, self.newest, t))
        self.start_in(p, t, self.newest, start, joined=False)

    def end_rest(self, p, t):
        act = self.active()
        p.state = "play"
        p.just_returned = True
        if p.gen != self.newest and p.adopt_tick is not None and t >= p.adopt_tick and not self.ending:
            self.adopt(p, t)
            return
        u = self.upos(p)
        others = [q for q in self.same_gen(p, act) if q is not p]
        if others and self.reference_u(p, act) - u > 1.0 and self.can_advance(p, act):
            u += 1
        self.start_in(p, t, p.gen, u, joined=False)

    def maybe_rest(self, p, t, act):
        if self.ending or self.is_bottleneck(p, act):
            return False
        pr = max(0.0, min(0.8, p.silence))
        if self.rng.random() < pr:
            cl = self.geom(p, p.cell)[0]
            length = int(cl * self.rng.integers(1, 4) + self.rng.integers(0, max(1, cl)))
            length = max(self.P["subdivision"], length)
            p.state = "rest"
            p.rest_end = t + length
            self.rests += 1
            heapq.heappush(self.queue, (t + length, self.counter(), p.i))
            return True
        return False

    def finish(self, p, t):
        p.state = "done"

    def request_end(self, t):
        """END: an organic ending - individual withdrawals with diminuendo"""
        if self.ending:
            return
        self.ending = True
        E = LIVE_END_S / self.pulse
        act = self.active()
        ranks = sorted(act, key=lambda q: q.persistence + 0.35 * self.rng.random())
        for r, q in enumerate(ranks):
            u = 0.3 + 0.7 * (r + 1) / float(max(1, len(ranks)))
            q.stop_at = t + E * u
            q.end_start = t
        for q in self.perf:
            if q.state == "wait":
                q.state = "done"

    def decide(self, p, t):
        rng = self.rng
        act = self.active()
        if self.ending:
            stop = getattr(p, "stop_at", t)
            if t >= stop:
                self.finish(p, t)
                return
            start = getattr(p, "end_start", t)
            frac = (t - start) / max(1.0, stop - start)
            p.fade_db = -9.0 * max(0.0, min(1.0, frac))
            if p.state == "play":
                self.play_rep(p, t)
            else:
                self.end_rest(p, t)
            return
        if p.gen != self.newest and p.adopt_tick is not None and t >= p.adopt_tick:
            self.adopt(p, t)
            return
        Lc = self.geom(p, p.cell)[0]
        f = min(2.0, Lc / 4.0)

        def per_time(pr):
            pr = max(0.0, min(0.999, pr))
            return 1.0 - (1.0 - pr) ** f
        advance = p.reps >= p.planned
        u = self.upos(p)
        gap = self.reference_u(p, act) - u
        pull = self.coh * p.conformity * gap * (0.3 + 0.7 * p.listening)
        if gap > 0 and not advance:
            if rng.random() < per_time(min(0.9, 0.35 * pull)):
                advance = True
        elif gap < 0 and advance:
            if rng.random() < min(0.9, 0.4 * (-pull) * (1.0 - 0.7 * p.leadership)):
                advance = False
        sg = self.same_gen(p, act)
        if sg and u == max(self.upos(q) for q in sg) and not advance:
            if rng.random() < per_time(0.15 * p.leadership):
                advance = True
        if self.is_bottleneck(p, act) and p.reps >= 1:
            waited = p.reps * Lc
            if waited >= 8 or rng.random() < per_time(0.5 + 0.5 * p.listening):
                advance = True
        if advance and not self.can_advance(p, act):
            advance = False
        if not advance and p.reps >= 1:
            if self.maybe_rest(p, t, act):
                return
        if advance:
            self.start_in(p, t, p.gen, u + 1, joined=True)
        else:
            self.play_rep(p, t)

    def step(self, until_tick):
        """process every decision up to until_tick"""
        while self.queue and self.queue[0][0] <= until_tick:
            t, _, i = heapq.heappop(self.queue)
            p = self.perf[i]
            self.decisions += 1
            self.update_pan(p, t)
            if p.state == "done":
                continue
            if p.state == "wait":
                if self.newest == 0 or self.ending:
                    continue
                self.adopt(p, t)
                continue
            if p.state == "rest":
                if self.ending:
                    p.state = "play"
                    self.decide(p, t)
                else:
                    self.end_rest(p, t)
                continue
            p.reps += 1
            self.decide(p, t)


class LiveCorpus(object):
    """The whole live instrument without audio devices: feed() microphone
    blocks, render() output blocks.  The device shell (LiveShell) and the
    tests drive it the same way."""

    def __init__(self, P, sr):
        import numpy as np
        self.np, self.P, self.sr = np, P, int(sr)
        seed = P["seed"] or (int(time.time() * 1000) % 2147483647 or 1)
        self.seed = seed
        ss = np.random.SeedSequence(seed)
        self.rng_cells, rng_agents, rng_sim, self.rng_render = [np.random.default_rng(s) for s in ss.spawn(4)]
        self.perf = make_performers(P, rng_agents, [], False)
        self.sim = LiveSim(P, self.perf, rng_sim, sr)
        self.cv = CorpusVoice(self.sr, P)
        self.pulse = self.sim.pulse
        self.t = 0                         # output samples rendered
        self.voices = []                   # [start, y, gl, gr, cell]
        self.density_gain = 1.0 / math.sqrt(max(1.0, len(self.perf) / 6.0))
        self.jitter = 0.012 * P["microtiming"]
        self.out_gain = 10 ** (P["live_out_db"] / 20.0)
        self.lim = 1.0
        self.n_clip_blocks = 0
        self.peak_out = 0.0
        # room (ensemble_room): block overlap-add convolution
        self.room = None
        if P["room"] > 0:
            ir = ensemble_room_ir(self.sr, P["room"], np.random.default_rng(self.rng_render.integers(0, 2 ** 31)))
            L = ir.shape[0]
            nfft = 1
            while nfft < LIVE_BLOCK + L - 1:
                nfft *= 2
            self.room = dict(H=np.fft.rfft(ir, nfft, axis=0), nfft=nfft,
                             tail=np.zeros((nfft, 2)), wet=0.45 * P["room"], dry=1.0 - 0.3 * P["room"])
        # capture gate
        self.min_cap = P["live_min_capture"]
        self.max_cap = P["live_max_capture"]
        self.min_dev = P["live_min_development"]
        self.transition = P["live_transition"]
        self.phase = "idle"                # idle / ready / recording / analysing / developing / ending / ended
        self.fr = max(1, int(round(LIVE_FRAME_S * self.sr)))
        self.pend = np.zeros(0)
        self.pre = collections.deque(maxlen=max(1, int(round(LIVE_PREROLL_S / LIVE_FRAME_S))))
        self.floor = None
        self.above = 0
        self.armed = False
        self.rec = []
        self.rec_len = 0
        self.silent_run = 0
        self.tin = 0                       # microphone samples received
        self.in_db = -120.0
        self.dev_end = None
        self.pending = None                # gesture waiting for analysis
        self.message = ""
        self.gestures = []                 # one dict per accepted / refused gesture
        self.n_refused = 0
        self.gen_log = []
        self.max_cells_held = 0
        self.max_voices = 0
        self.ended = False
        self.t_start_live = None
        self.phase_log = []
        self._last_phase = None
        self.n_missing = 0
        # v1.4.0 loudspeaker leakage protection (None = Off: the v1.3.0 path)
        self.protection = P.get("live_protection", "off")
        self.guard = None
        if self.protection != "off":
            self.guard = LeakGuard(self.sr, np, self.protection)
            self.auto_ref = True           # render() is the reference (tests, simulation);
                                           #   the device shell pushes from its output callback
            self.pre_g = collections.deque(maxlen=self.pre.maxlen)
            self.rec_g = []
            self.g_hang = 0                # frames: unexplained activity was heard
            self.above_slow = 0
            self.above_burst = 0
            self.thr_burst = 1e9
            self.slow_run = 0
            self.fast_run = 0
            self.burst_run = 0
            self.performer_hang = 0
            self.det_db = -200.0
            self.thr_on = self.thr_off = -200.0
            self.det_mode = "raw"
            self.n_playback_refused = 0
            self.n_red_activity = 0        # RED frames with unexplained activity
            self.cal_burst = None
            self.cal_pos = 0
            self.cal_first = None
            self.cal_t0 = None
            self.cal_msg = ""

    # ---- control ---------------------------------------------------------
    def start(self):
        if self.phase == "idle":
            self.phase = "ready"
            self.t_start_live = self.t
            if self.guard is not None and self.protection == "calibrated":
                # the calibration sound goes through the output gain like the ensemble;
                # the performer stays silent; nothing of it reaches the corpus
                self.cal_burst = calibration_burst(self.sr).astype("float64") * self.out_gain
                self.cal_pos = 0
                self.cal_first = None
                self.cal_t0 = self.tin
                self.phase = "calibrating"
                self.message = "calibrating the loudspeakers - stay silent"

    def end(self):
        if self.phase in ("ended",):
            return
        if self.phase == "calibrating":
            self.cal_burst = None
        self.phase = "ending"
        self.pending = None
        self.sim.request_end(self.now_tick())
        if self.sim.newest == 0:
            self.phase = "ended"
            self.ended = True

    def now_tick(self):
        return self.t / float(self.sr) / self.pulse

    # ---- microphone: the capture gate ---------------------------------------
    def feed(self, x, t_end=None):
        """t_end: time of the block's last sample on the clock of push_out()
        (protection only; default: the sample clock of render())"""
        np = self.np
        x = np.asarray(x, dtype=np.float64)
        self.tin += len(x)
        buf = np.concatenate([self.pend, x])
        nf = len(buf) // self.fr
        if self.guard is None:
            for j in range(nf):
                fr = buf[j * self.fr:(j + 1) * self.fr]
                self._frame(fr)
        else:
            if t_end is None:
                t_end = self.tin / float(self.sr)
            for j in range(nf):
                fr = buf[j * self.fr:(j + 1) * self.fr]
                self._frame_p(fr, t_end - (len(buf) - (j + 1) * self.fr) / float(self.sr))
                self._log_phase()
        self.pend = buf[nf * self.fr:]

    def push_out(self, y, t_end):
        """what the loudspeakers played (final output), last sample at t_end"""
        if self.guard is not None:
            self.guard.push_out(y, t_end)

    def _log_phase(self):
        if self.phase != self._last_phase:
            self._last_phase = self.phase
            if len(self.phase_log) < 5000:
                self.phase_log.append((self.t / float(self.sr), self.tin / float(self.sr), self.phase))

    def _frame(self, fr):
        self._frame_(fr)
        self._log_phase()

    def _frame_(self, fr):
        np = self.np
        lv = _db(math.sqrt(float(np.mean(fr * fr)) + 1e-24))
        self.in_db = lv
        if self.floor is None:
            self.floor = lv
        if self.phase != "recording":
            # noise floor: follows quiet frames down at once, up slowly
            self.floor = lv if lv < self.floor else self.floor + 0.02
        if self.phase == "ready":
            self.pre.append(fr.copy())
            if not self.armed:
                # a gesture must START in GREEN: after a quiet moment
                if lv < max(self.floor + LIVE_OFF_DB, LIVE_ON_ABS_DB - 5.0):
                    self.armed = True
                return
            on = lv >= max(self.floor + LIVE_ON_DB, LIVE_ON_ABS_DB)
            self.above = self.above + 1 if on else 0
            if self.above >= LIVE_ON_FRAMES:
                self.phase = "recording"
                self.rec = list(self.pre)
                self.rec_len = sum(len(a) for a in self.rec)
                self.silent_run = 0
                self.rec_floor = self.floor
                self.above = 0
            return
        if self.phase == "recording":
            self.rec.append(fr.copy())
            self.rec_len += len(fr)
            quiet = lv < max(self.rec_floor + LIVE_OFF_DB, LIVE_ON_ABS_DB - 5.0)
            self.silent_run = self.silent_run + 1 if quiet else 0
            dur = self.rec_len / float(self.sr)
            if (dur >= self.min_cap and self.silent_run * LIVE_FRAME_S >= LIVE_END_SILENCE_S) or dur >= self.max_cap:
                self._close_gesture(dur >= self.max_cap)
            return
        # analysing / developing / ending: the gate is closed - level only

    # ---- v1.4.0: the same gate, listening to the residual -----------------------
    def _detector(self, G):
        """level the gate listens to and its thresholds, from one guard frame:
        (mode, det, on_fast, on_slow, off).  Uncertain states are reported
        (status) and handled conservatively, never by muting the performer."""
        g = self.guard
        st = g.state()
        base_on = max(self.floor + LIVE_ON_DB, LIVE_ON_ABS_DB)
        base_off = max(self.floor + LIVE_OFF_DB, LIVE_ON_ABS_DB - 5.0)
        if not G["playing"] or st == "nopath":
            # nothing playing / no loudspeaker path heard: exactly the v1.3.0 gate
            return ("raw" if not G["playing"] else "nopath"), G["raw"], base_on, 1e9, base_off
        if G["learned"]:
            mode = "residual" if st == "active" else "residual+"
            det = G["resid"] - (0.0 if st == "active" else GUARD_LEARN_MARGIN_DB)
            lk, lift = G["leak_db"], G["lift"]
            self.thr_burst = max(base_on, lift, lk + GUARD_ON_BURST_DB)
            return (mode, det, max(base_on, lift, lk + GUARD_ON_FAST_DB),
                    max(base_on, lift, lk + GUARD_ON_SLOW_DB), max(base_off, lift, lk + GUARD_OFF_DB))
        # no model yet: louder than what playback alone has produced here
        ref = float(self.np.percentile(g.play_raw, 90)) if len(g.play_raw) >= 100 else G["raw"] + 1.0
        lift = ref + GUARD_LEARN_RAW_DB
        # 'off' (= suspend learning) already 4 dB lower than the trigger
        return "level", G["raw"], max(base_on, lift), 1e9, max(base_off, lift - 4.0)

    def _frame_p(self, fr, t_end):
        np = self.np
        g = self.guard
        G = g.frame(fr, t_end, hold=(self.phase == "recording" or
                                     (self.g_hang > 0 and self.phase != "calibrating")),
                    recording=self.phase in ("recording", "calibrating"))
        lv = G["raw"]
        self.in_db = lv
        if self.floor is None:
            self.floor = lv
        if self.phase != "recording" and not G["playing"]:
            # noise floor of the room: measured while nothing plays
            self.floor = lv if lv < self.floor else self.floor + 0.02
        mode, det, on, on_slow, off = self._detector(G)
        if self.phase == "recording":
            off = max(off, self.rec_off_min)
        self.det_mode, self.det_db, self.thr_on, self.thr_off = mode, det, on, off
        unexplained = det >= off and mode != "nopath"
        self.g_hang = int(round(GUARD_HANG_S / LIVE_FRAME_S)) if unexplained else max(0, self.g_hang - 1)
        self.slow_run = self.slow_run + 1 if det >= on_slow else 0
        self.fast_run = self.fast_run + 1 if det >= on else 0
        self.burst_run = self.burst_run + 1 if (mode.startswith("residual") and det >= self.thr_burst) else 0
        fast_n = LIVE_ON_FRAMES if mode in ("raw", "nopath", "level") else GUARD_ON_FAST_FRAMES
        if self.fast_run >= fast_n or self.slow_run >= GUARD_ON_SLOW_FRAMES or self.burst_run >= LIVE_ON_FRAMES:
            self.performer_hang = 30
        else:
            self.performer_hang = max(0, self.performer_hang - 1)
        if self.phase in ("developing", "analysing", "ending") and self.performer_hang == 30:
            self.n_red_activity += 1          # heard - never captured (RED)
        frame_g = (G["tot"], G["expl"], det >= off)
        if self.phase == "calibrating":
            self._calibration_step()
            return
        if self.phase == "ready":
            self.pre.append(fr.copy())
            self.pre_g.append(frame_g)
            if not self.armed:
                if det < off:
                    self.armed = True
                return
            self.above = self.above + 1 if det >= on else 0
            self.above_slow = self.above_slow + 1 if det >= on_slow else 0
            burst = mode.startswith("residual") and det >= self.thr_burst
            self.above_burst = self.above_burst + 1 if burst else 0
            if self.above >= fast_n or self.above_slow >= GUARD_ON_SLOW_FRAMES or \
                    self.above_burst >= LIVE_ON_FRAMES:
                self.phase = "recording"
                self.rec = list(self.pre)
                self.rec_g = list(self.pre_g)
                self.rec_len = sum(len(a) for a in self.rec)
                self.silent_run = 0
                self.rec_floor = self.floor
                # the end threshold cannot fall below the room noise at the start
                self.rec_off_min = self.floor + LIVE_OFF_DB
                self.above = self.above_slow = self.above_burst = 0
            return
        if self.phase == "recording":
            self.rec.append(fr.copy())
            self.rec_g.append(frame_g)
            self.rec_len += len(fr)
            # silence = no RESIDUAL activity: the ensemble playing on does not hold it open
            self.silent_run = self.silent_run + 1 if det < off else 0
            dur = self.rec_len / float(self.sr)
            if (dur >= self.min_cap and self.silent_run * LIVE_FRAME_S >= LIVE_END_SILENCE_S) or dur >= self.max_cap:
                self._close_gesture_p(dur >= self.max_cap)

    def _calibration_step(self):
        g = self.guard
        gt = g.gate
        if self.cal_first is None:
            if gt.ref_idle == 0:
                self.cal_first = g.frames
            elif (self.tin - self.cal_t0) / float(self.sr) > 8.0:
                self._calibration_done(False, "no calibration sound reached the reference")
            return
        if self.cal_burst is None or self.cal_pos < len(self.cal_burst):
            return
        # the burst has played: wait for its slowest echo, then fit
        if gt.ref_idle * g.hop_s >= GATE_MAX_DELAY_S + 0.5:
            ok = g.calibrate(g.frames - self.cal_first + 2)
            self._calibration_done(ok, "" if ok else "no loudspeaker path heard")

    def _calibration_done(self, ok, why):
        g = self.guard
        self.cal_burst = None
        if ok:
            self.cal_msg = "calibrated: delay %.0f ms, coupling %s dB" % (
                1000 * g.gate.d * g.gate.hop_s,
                "?" if g.gate.coupling_db is None else "%.1f" % g.gate.coupling_db)
        else:
            self.cal_msg = "calibration failed (%s) - adaptive learning instead" % why
        self.message = self.cal_msg
        self.phase = "ready"
        self.armed = False
        self.above = 0
        self.pre.clear()
        self.pre_g.clear()

    def _close_gesture_p(self, at_max):
        np = self.np
        x = np.concatenate(self.rec) if self.rec else np.zeros(0)
        gg = self.rec_g
        self.rec, self.rec_g = [], []
        cut = max(0, self.silent_run - int(round(0.1 / LIVE_FRAME_S)))
        keep = len(x) - cut * self.fr
        x = x[:max(0, keep)]
        gg = gg[:max(0, len(gg) - cut)]
        info = dict(t=self.t / float(self.sr), dur=len(x) / float(self.sr),
                    ended_by="maximum duration" if at_max else "silence")
        # sounding = frames with residual (unexplained) activity
        snd = sum(1 for a in gg if a[2]) * LIVE_FRAME_S
        tot = sum(a[0] for a in gg)
        contam = (sum(a[1] for a in gg) / tot) if tot > 0 else 0.0
        tot_a = sum(a[0] for a in gg if a[2])
        contam_a = (sum(a[1] for a in gg if a[2]) / tot_a) if tot_a > 0 else 1.0
        info["sounding_s"] = snd
        info["contamination"] = contam
        info["contamination_active"] = contam_a
        refuse = None
        # playback-dominated: even its 'active' frames are mostly predicted
        # playback, or it is mostly playback overall with little activity (a
        # sparse percussive gesture over a loud ensemble is mostly playback
        # by energy, yet its own frames are clearly the performer's)
        if contam_a >= GUARD_CONTAM_ACTIVE_MAX or (contam >= GUARD_CONTAM_MAX and snd < GUARD_CONTAM_MIN_S):
            refuse = "playback only"
            self.n_playback_refused += 1
            self.message = "the capture was mostly loudspeaker playback (%.0f %%) - play again" % (100 * contam)
        elif snd < LIVE_MIN_SOUND_S:
            refuse = "too short"
            self.message = "gesture too short (%.1f s sounding) - play again" % snd
        if refuse:
            info["state"] = "refused (%s)" % refuse
            self.gestures.append(info)
            self.n_refused += 1
            self.phase = "ready"            # GREEN again at once: no development period
            self.armed = False
            self.pre.clear()
            self.pre_g.clear()
            return
        self.pending = (x, info)
        self.phase = "analysing"
        self.message = "analysing the gesture"

    def _close_gesture(self, at_max):
        np = self.np
        x = np.concatenate(self.rec) if self.rec else np.zeros(0)
        self.rec = []
        # trim the trailing silence (keep 0.1 s)
        keep = len(x) - max(0, self.silent_run * self.fr - int(0.1 * self.sr))
        x = x[:max(0, keep)]
        info = dict(t=self.t / float(self.sr), dur=len(x) / float(self.sr),
                    ended_by="maximum duration" if at_max else "silence")
        # sounding duration: frames above the floor
        frames = len(x) // self.fr
        snd = sum(1 for j in range(frames)
                  if _db(math.sqrt(float(np.mean(x[j * self.fr:(j + 1) * self.fr] ** 2)) + 1e-24))
                  >= self.rec_floor + LIVE_OFF_DB) * LIVE_FRAME_S
        info["sounding_s"] = snd
        if snd < LIVE_MIN_SOUND_S:
            info["state"] = "refused (too short)"
            self.gestures.append(info)
            self.n_refused += 1
            self.message = "gesture too short (%.1f s sounding) - play again" % snd
            self.phase = "ready"
            self.armed = False
            return
        self.pending = (x, info)
        self.phase = "analysing"
        self.message = "analysing the gesture"

    def analyse_pending(self):
        """outside the audio callback: segmentation, then a new generation"""
        if self.pending is None or self.phase != "analysing":
            return False
        np = self.np
        x, info = self.pending
        self.pending = None
        t0 = time.perf_counter()
        notes = []
        try:
            cells, cinfo = build_corpus_cells(x, self.sr, self.P, self.pulse, self.rng_cells, notes)
        except ParamError as ex:
            info["state"] = "refused (%s)" % ex
            self.gestures.append(info)
            self.n_refused += 1
            self.message = "no usable segments - play again"
            self.phase = "ready"
            self.armed = False
            return False
        # one level per gesture: the median cell at LIVE_TARGET_RMS_DB
        med = float(np.median([c.feat["rms"] for c in cells]))
        g_lin = 10 ** (LIVE_TARGET_RMS_DB / 20.0) / max(med, 1e-9)
        for c in cells:
            c.audio = c.audio * g_lin
            c.feat["rms"] *= g_lin
        g = self.sim.add_generation(cells, self.now_tick(), self.transition)
        info.update(state="generation %d" % g, gen=g, cells=len(cells),
                    analysis_ms=1000 * (time.perf_counter() - t0), strategy=cinfo["strategy"],
                    gain_db=_db(g_lin))
        self.gestures.append(info)
        self.gen_log.append((g, self.t / float(self.sr), len(cells)))
        self.dev_end = self.t + int(self.min_dev * self.sr)
        self.phase = "developing"
        self.message = "generation %d: %d cells" % (g, len(cells))
        return True

    # ---- the ensemble and the mixer -------------------------------------------
    def _voice(self, ev):
        np = self.np
        i, ci, tick, gain, variant = ev
        p = self.perf[i]
        sim = self.sim
        c = sim.cells.get(ci)
        if c is None:
            self.n_missing += 1
            return
        g = sim.gens.get(next((gg for gg, G in sim.gens.items() if G["base"] <= ci < G["base"] + G["n"]), None))
        y, rms = self.cv.render(p, ci, c, variant)
        ref = g["ref_rms"] if g else rms
        lev = min((ref / rms) ** 0.5 if rms > 0 else 1.0, 4.0)
        t0 = tick * self.pulse + p.phase_ms / 1000.0 + float(self.rng_render.normal(0, self.jitter))
        k0 = int(round(t0 * self.sr))
        pan = p.pan
        a = gain * self.density_gain * lev * 0.5
        self.voices.append([k0, y, a * math.cos((pan + 1) * math.pi / 4),
                            a * math.sin((pan + 1) * math.pi / 4), ci])

    def render(self, n):
        np = self.np
        out = np.zeros((n, 2))
        i = 0
        while i < n:
            m = min(LIVE_BLOCK, n - i)
            out[i:i + m] = self._block(m)
            i += m
        return out

    def _block(self, n):
        if self.guard is not None:
            if self.phase == "calibrating":
                y = self._cal_block(n)
            else:
                y = self._block_(n)
            if self.auto_ref:
                self.guard.push_out(y, self.t / float(self.sr))
            return y
        return self._block_(n)

    def _cal_block(self, n):
        np = self.np
        y = np.zeros((n, 2))
        if self.cal_burst is not None and self.cal_pos < len(self.cal_burst):
            m = min(n, len(self.cal_burst) - self.cal_pos)
            y[:m] = self.cal_burst[self.cal_pos:self.cal_pos + m]
            self.cal_pos += m
        y = np.clip(y, -LIVE_LIMIT, LIVE_LIMIT)
        self.t += n
        self.out_db = _db(math.sqrt(float(np.mean(y * y)) + 1e-24))
        return y

    def _block_(self, n):
        np = self.np
        sim = self.sim
        T0 = self.t
        horizon = (T0 + n) / float(self.sr) + LIVE_LOOKAHEAD_S
        sim.step(horizon / self.pulse)
        if sim.out:
            for ev in sim.out:
                self._voice(ev)
            sim.out = []
        dry = np.zeros((n, 2))
        keep = []
        for v in self.voices:
            k0, y, gl, gr, ci = v
            a = max(T0, k0)
            b = min(T0 + n, k0 + len(y))
            if b > a:
                seg = y[a - k0:b - k0]
                dry[a - T0:b - T0, 0] += gl * seg
                dry[a - T0:b - T0, 1] += gr * seg
            if k0 + len(y) > T0 + n:
                keep.append(v)
        self.voices = keep
        self.max_voices = max(self.max_voices, len(keep))
        y = dry
        if self.room is not None:
            R = self.room
            Y = np.fft.irfft(np.fft.rfft(dry, R["nfft"], axis=0) * R["H"], R["nfft"], axis=0)
            R["tail"][:R["nfft"]] += Y
            wet = R["tail"][:n].copy()
            R["tail"] = np.concatenate([R["tail"][n:], np.zeros((n, 2))])
            y = dry * R["dry"] + wet * R["wet"]
        y = y * self.out_gain
        # peak limiter: instant attack, 0.5 s release, ceiling -1 dBFS
        pk = float(np.max(np.abs(y))) if n else 0.0
        need = min(1.0, LIVE_LIMIT / pk) if pk > 0 else 1.0
        if need < self.lim:
            self.lim = need
            self.n_clip_blocks += 1
            y = y * need
        else:
            rel = math.exp(-n / (0.5 * self.sr))
            g1 = min(need, 1.0 - (1.0 - self.lim) * rel)
            y = y * np.linspace(self.lim, g1, n, endpoint=False)[:, None]
            self.lim = g1
        y = np.clip(y, -1.0, 1.0)
        self.peak_out = max(self.peak_out, float(np.max(np.abs(y))) if n else 0.0)
        self.t += n
        # material management
        live_cells = set(v[4] for v in self.voices)
        gone = sim.drop_unused(live_cells)
        for g, ids in gone:
            self.cv.cache = {k: v for k, v in self.cv.cache.items() if k[0] not in ids}
            self.gen_log.append(("dropped", g, self.t / float(self.sr)))
        self.max_cells_held = max(self.max_cells_held, len(sim.cells))
        # gate timing
        if self.phase == "developing" and self.t >= self.dev_end:
            self.phase = "ready"
            self.armed = False
            self.above = 0
            self.pre.clear()
            self.message = ""
        if self.phase == "ending" and not self.voices and all(p.state == "done" for p in self.perf):
            self.phase = "ended"
            self.ended = True
        self.out_db = _db(math.sqrt(float(np.mean(y * y)) + 1e-24))
        self._log_phase()
        return y

    # ---- what the Praat window shows -----------------------------------------
    def status_pairs(self):
        sim = self.sim
        sr = float(self.sr)
        perf_gen = ""
        for p in self.perf:
            if p.state == "play":
                perf_gen += str(min(9, p.gen % 10)) if p.gen else "-"
            elif p.state == "rest":
                perf_gen += "r"
            elif p.state == "done":
                perf_gen += "x"
            else:
                perf_gen += "."
        act = sum(1 for p in self.perf if p.state == "play")
        cap = 0.0
        if self.phase == "recording":
            cap = min(1.0, self.rec_len / sr / self.max_cap)
        cd = max(0.0, (self.dev_end - self.t) / sr) if (self.phase == "developing" and self.dev_end) else 0.0
        el = (self.t - self.t_start_live) / sr if self.t_start_live is not None else 0.0
        gens_now = sorted(set(p.gen for p in self.perf if p.state in ("play", "rest")))
        return [("phase", self.phase), ("elapsed", "%.1f" % el), ("countdown", "%.1f" % cd),
                ("generation", sim.newest), ("active", act), ("performers", len(self.perf)),
                ("capture", "%.3f" % cap), ("capture_s", "%.1f" % (self.rec_len / sr if self.phase == "recording" else 0.0)),
                ("perf_gens", perf_gen), ("gens_sounding", ",".join(str(g) for g in gens_now)),
                ("in_db", "%.1f" % self.in_db), ("out_db", "%.1f" % self.out_db),
                ("live_message", self.message), ("min_capture", self.min_cap),
                ("max_capture", self.max_cap)] + self.protection_pairs()

    def protection_label(self):
        """compact indicator: off / calibrating / learning / active / performer / nopath"""
        g = self.guard
        if g is None:
            return "off"
        if self.phase == "calibrating":
            return "calibrating"
        if self.performer_hang > 0:
            return "performer"
        st = g.state()
        if st == "idle":
            return "active" if (g.gate.calibrated or g.ever_trusted) else "learning"
        return st

    def protection_pairs(self):
        g = self.guard
        if g is None:
            return [("protection", "off"), ("guard_state", "off")]
        acc = sum(1 for gi in self.gestures if "gen" in gi)
        last = next((gi["contamination"] for gi in reversed(self.gestures) if "contamination" in gi), None)
        return [("protection", self.protection), ("guard_state", self.protection_label()),
                ("guard_detector", self.det_mode), ("guard_det_db", "%.1f" % self.det_db),
                ("guard_on_db", "%.1f" % self.thr_on)] + g.status() + [
                ("guard_cal_message", self.cal_msg), ("captures_accepted", acc),
                ("captures_playback_refused", self.n_playback_refused),
                ("last_contamination", "" if last is None else "%.2f" % last)]

    def summary_lines(self):
        L = ["seed=%d" % self.seed, "generations=%d" % self.sim.newest,
             "gestures_refused=%d" % self.n_refused,
             "events=%d" % self.sim.n_events, "adoptions=%d" % self.sim.adoptions,
             "max_cells_held=%d" % self.max_cells_held, "voices_missing=%d" % self.n_missing, "max_voices=%d" % self.max_voices,
             "limiter_blocks=%d" % self.n_clip_blocks, "peak_out_db=%.1f" % _db(self.peak_out)]
        if self.guard is not None:
            L += [self.guard.summary(), "calibration=" + (self.cal_msg or "none"),
                  "captures_playback_refused=%d" % self.n_playback_refused,
                  "red_activity_frames=%d" % self.n_red_activity]
        for k, gi in enumerate(self.gestures):
            L.append("gesture%d=%.1f s | %.1f s long (%.1f s sounding), ended by %s | %s%s%s" % (
                k + 1, gi["t"], gi["dur"], gi["sounding_s"], gi["ended_by"], gi["state"],
                (" | %d cells, %s" % (gi["cells"], gi["strategy"])) if "cells" in gi else "",
                (" | contamination %.2f (active frames %.2f)" % (gi["contamination"], gi["contamination_active"]))
                if "contamination" in gi else ""))
        return L


# ----------------------------------------------------------------------------
# 8) LOUDSPEAKER LEAKAGE PROTECTION (v1.4.0) - Live Corpus only
#
# Taken from Bolero Delay Machine (EchoGate, calibration_burst, the Ring
# output reference) and Groove Memory Delay (the transient guard's delay
# votes against periodic playback, the no-path test); the phrase
# acceptance of Bolero is NOT used.  What changes for Cellular Ensemble is
# what the capture gate listens to: with protection on, every 10 ms frame
# is judged on its RESIDUAL - the microphone minus the leakage predicted
# from what the loudspeakers actually played (the final output: spatial
# mix, room, output level, limiter), per band, with a margin.  GREEN starts
# a capture only on residual activity (above the noise floor AND above the
# model's own residual error, 'lift'); a capture ends when the residual
# falls silent, even while the ensemble plays on.  RED frames feed the model
# only while nothing unexplained is heard (a performer playing during RED
# suspends adaptation); a capture also suspends it.  Before a gesture
# becomes a generation, its contamination (the share of its microphone
# energy the predicted leakage explains) is measured: mostly playback ->
# refused, back to GREEN at once, the ensemble untouched.
# The audio itself is NOT echo-cancelled: an accepted gesture keeps the
# loudspeaker leakage that sounded with it.
# ----------------------------------------------------------------------------

def clamp(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def raised_cosine(n, rising=True):
    import numpy as np
    if n <= 0:
        return np.zeros(0, np.float32)
    w = 0.5 - 0.5 * np.cos(np.pi * (np.arange(n) + 0.5) / n)
    return (w if rising else w[::-1]).astype(np.float32)


import threading  # noqa: E402  (the Ring's lock)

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
GATE_JITTER = 3                # frames (+-20 ms) of timing tolerance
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

GUARD_MARGIN_DB = 6.0         # residual = input - margin x predicted leakage (per band)
GUARD_FRAC = 0.6              # unexplained share above which the model is not adapted
GUARD_HANG_S = 0.25           # ... for this long after unexplained energy
GUARD_VOTE_S = 3.0            # delay votes: onset correlation over the last 3 s ...
GUARD_VOTE_EVERY_S = 0.5      # ... every 0.5 s
GUARD_VOTES = 3               # ... 3 successive winners within one frame confirm a delay
GUARD_VOTE_CORR = 0.4         # ... each with at least this correlation
GUARD_VOTE_BETTER = 0.15      # ... and, against the current delay, this much better than it
GUARD_VOTE_BETTER_TRUSTED = 0.3   # ... once the model is trusted: much better ...
GUARD_VOTE_CORR_TRUSTED = 0.6     # ... and clearly correlated (reverberant rooms, held tones)
GUARD_SETTLE_FITS = 3         # uncalibrated: fits on a confirmed delay before it is trusted
GUARD_NOPATH_S = 4.0          # this long playing with every recent vote ...
GUARD_NOPATH_CORR = 0.2       # ... below this correlation = no loudspeaker path heard
GUARD_NOPATH_VOTES = 6        # ... over at least this many votes
GUARD_LEARN_MARGIN_DB = 6.0   # model fitted but not yet trusted: the residual needs this much more
GUARD_LEARN_RAW_DB = 10.0     # no model yet: the microphone must exceed recent playback by this
GUARD_CONTAM_MAX = 0.6        # a capture explained this much by playback ...
GUARD_CONTAM_MIN_S = 0.75     # ... with less than this much residual activity is refused
GUARD_CONTAM_ACTIVE_MAX = 0.7 # ... as is one whose active frames are this much playback
# while playback is predicted a capture starts on residual activity that the
# model's own errors do not reach.  Measured in the simulated room (300 s of
# playback-only GREEN per material, tonal / noisy / gliding gestures): model
# errors at note onsets reach about the predicted leakage level for up to
# 30-40 ms, and leakage - 4 dB for up to 120 ms:
GUARD_ON_FAST_DB = -2.0       # residual >= predicted leakage - 2 dB ...
GUARD_ON_FAST_FRAMES = 6      # ... for 60 ms (attacks, percussive), or
GUARD_ON_SLOW_DB = -4.0       # residual >= predicted leakage - 4 dB ...
GUARD_ON_SLOW_FRAMES = 20     # ... for 200 ms (soft, sustained, gradual entrances)
GUARD_ON_BURST_DB = 6.0       # residual >= predicted leakage + 6 dB for LIVE_ON_FRAMES (30 ms):
                              #   short percussive attacks
GUARD_OFF_DB = -6.0           # residual below leakage - 6 dB (and the model's error) = silence


class LeakGuard(object):
    """EchoGate driven frame by frame by the capture gate.
    frame() returns the frame's raw level, its residual level, the model's
    residual error ('lift'), whether playback was present and how much of
    the frame's band energy the predicted leakage explains."""

    def __init__(self, sr, np, mode="adaptive"):
        self.np, self.sr, self.mode = np, int(sr), mode
        self.hop = max(1, int(round(0.01 * sr)))
        self.hop_s = self.hop / float(sr)
        self.gate = EchoGate(sr, self.hop, max_phrase_s=8.0, margin_db=GUARD_MARGIN_DB)
        self.beta = 10 ** (GUARD_MARGIN_DB / 10.0)
        self.ref_l = Ring(sr, 8.0)
        self.ref_r = Ring(sr, 8.0)
        self.frames = 0
        self.hang = 0
        self.floor = None
        self.votes = collections.deque(maxlen=GUARD_VOTES)
        self.recent_c = collections.deque(maxlen=GUARD_NOPATH_VOTES)
        self.delay_ok = False
        self.n_redelay = 0
        self.play_frames = 0
        self.play_raw = collections.deque(maxlen=1000)      # raw mic level while playing (10 s)
        self.calibrated_ok = None
        self.last = None
        self.n_hold = 0
        self.ever_trusted = False
        self.last_hold = -10 ** 9
        self.d_locked = None
        self.n_delay_vetoed = 0

    def push_out(self, y, t_end):
        """what the loudspeakers just played (n, 2), its last sample at t_end"""
        self.ref_l.append(self.np.asarray(y[:, 0], self.np.float32), t_end)
        self.ref_r.append(self.np.asarray(y[:, 1], self.np.float32), t_end)

    def trusted(self):
        g = self.gate
        return g.learned and (g.calibrated or (self.delay_ok and g.fits >= GUARD_SETTLE_FITS))

    def nopath(self):
        return (not self.gate.calibrated and not self.delay_ok and
                self.play_frames * self.hop_s >= GUARD_NOPATH_S and
                len(self.recent_c) >= GUARD_NOPATH_VOTES and max(self.recent_c) < GUARD_NOPATH_CORR)

    def _delay_vote(self):
        """the periodic repetitions of the ensemble alias the delay estimate:
        short-window votes must agree (Groove Memory Delay's transient guard)"""
        gt = self.gate
        n = int(round(GUARD_VOTE_S / self.hop_s))
        if gt.frames < n + gt.Dmax + 8 or not gt.playing or self.frames - self.last_hold < n + gt.Dmax:
            return                         # the window must be free of unexplained activity
        cand, c = gt._delay(gt.p - n - gt.J, gt.p - gt.J)
        self.recent_c.append(0.0 if (cand is None or c is None) else float(c))
        if cand is None or c < GUARD_VOTE_CORR:
            return
        cand = max(gt.J, cand)
        # a vote against the current delay counts only if clearly better there
        # (held tones and repeated cells give ambiguous lags)
        need = GUARD_VOTE_BETTER if not self.trusted() else GUARD_VOTE_BETTER_TRUSTED
        if gt.d is not None and abs(cand - gt.d) >= 2 and (c - gt._corr_at_d < need or
                                                            (self.trusted() and c < GUARD_VOTE_CORR_TRUSTED)):
            self.votes.clear()
            if abs(cand - gt.d) >= 2 and gt._corr_at_d >= GUARD_VOTE_CORR:
                self.delay_ok = True       # the current delay is itself well supported
            return
        self.votes.append(cand)
        if len(self.votes) == GUARD_VOTES and max(self.votes) - min(self.votes) <= 1:
            lag = sorted(self.votes)[GUARD_VOTES // 2]
            if gt.d is None or abs(gt.d - lag) >= 2:
                gt.d = lag
                gt.d_cand = lag
                gt.fits = 0
                gt.learned = False
                gt.fit()
                self.n_redelay += 1
            self.delay_ok = True
            self.d_locked = gt.d

    def calibrate(self, n_frames):
        ok = self.gate.calibrate(n_frames)
        self.calibrated_ok = bool(ok)
        if ok:
            self.d_locked = self.gate.d
        return ok

    def frame(self, fr, t_end, hold, recording=False):
        """one 10 ms microphone frame whose last sample is at t_end;
        hold = do not adapt the model (a capture is running)"""
        np = self.np
        gt = self.gate
        rl = self.ref_l.segment(t_end, self.hop_s)
        rr = self.ref_r.segment(t_end, self.hop_s)
        raw = 20 * math.log10(math.sqrt(float(np.mean(fr * fr)) + 1e-20) + 1e-12)
        if self.floor is None or raw < self.floor:
            self.floor = raw
        else:
            self.floor += 0.02
        quiet = raw < self.floor + 6.0
        frozen = bool(hold) or self.hang > 0
        if frozen:
            self.n_hold += 1
        if frozen:
            # nothing is fitted (not even a first model / delay) while
            # unexplained activity is heard: the performer is not learned
            saved, gt.since_fit = gt.since_fit, -10 ** 9
            self.last_hold = self.frames
        _off, playing, lift = gt.feed(fr, rl, rr, quiet=quiet, in_phrase=frozen)
        if frozen:
            gt.since_fit = saved
        if self.d_locked is not None and gt.d != self.d_locked:
            # the delay changes only by the guard's votes (periodic material
            # misleads a single correlation): undo the gate's own re-estimate
            gt.d = gt.d_cand = self.d_locked
            self.n_delay_vetoed += 1
        pred = gt.ph.copy() if (playing and gt.learned and gt.ph is not None) else None
        M = gt.M[gt.p - 1]
        tot = float(M.sum())
        expl = float(np.minimum(M, pred).sum()) if pred is not None else 0.0
        if pred is not None and gt.frac >= GUARD_FRAC:
            self.hang = max(self.hang, int(round(GUARD_HANG_S / self.hop_s)))
        else:
            self.hang = max(0, self.hang - 1)
        if playing:
            self.play_frames += 1
            if not recording:
                # level of playback as heard (only the no-model fallback uses it;
                # it may include a performer playing in RED - that only makes the
                # fallback more conservative, and it can never lock itself)
                self.play_raw.append(raw)
        self.frames += 1
        every = max(1, int(round(GUARD_VOTE_EVERY_S / self.hop_s)))
        if self.frames % every == 0:
            self._delay_vote()
        if not self.ever_trusted and self.trusted():
            self.ever_trusted = True
        self.last = dict(raw=raw, resid=gt.resid_db, lift=lift, playing=playing,
                         learned=bool(gt.learned), tot=tot, expl=expl,
                         leak_db=gt.leak_db if playing else -200.0,
                         pred_db=gt.pred_db if (playing and gt.learned) else -200.0)
        return self.last

    def state(self):
        """Learning / Protection Active / No loudspeaker path heard / Idle"""
        if not self.gate.playing:
            return "idle"
        if self.trusted():
            return "active"
        if self.nopath():
            return "nopath"
        return "learning"

    def status(self):
        gt = self.gate
        L = self.last or {}
        return [("guard_state", self.state()),
                ("guard_delay_ms", "" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s)),
                ("guard_coupling_db", "" if gt.coupling_db is None else "%.1f" % gt.coupling_db),
                ("guard_calibrated", "" if self.calibrated_ok is None else int(self.calibrated_ok)),
                ("guard_leak_db", "%.1f" % L.get("leak_db", -200.0)),
                ("guard_resid_db", "%.1f" % L.get("resid", -200.0))]

    def summary(self):
        gt = self.gate
        return ("protection mode=%s trusted=%d calibrated=%s delay_ms=%s delay_reset=%d coupling_db=%s fits=%d "
                "no_path=%d delay_vetoed=%d" % (self.mode, int(self.trusted()),
                                "n/a" if self.calibrated_ok is None else int(self.calibrated_ok),
                                "none" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s), self.n_redelay,
                                "none" if gt.coupling_db is None else "%.1f" % gt.coupling_db, gt.fits,
                                int(self.nopath()), self.n_delay_vetoed))


class SimLeak(object):
    """Simulated loudspeaker -> microphone path (NOT a real room; tests and
    --simulate only): left / right paths 25 / 29 ms, the right one darker,
    a 0.25 s dark reverberant tail, coupling in dB."""

    def __init__(self, sr, coupling_db=-20.0, delay_s=0.025, rt=0.25, seed=5, scale=1.0):
        import numpy as np
        self.np = np
        rng = np.random.default_rng(seed)
        L = int(0.6 * sr)
        self.L = L
        self.nfft = 1
        while self.nfft < L + 4096:
            self.nfft *= 2
        self.H = []
        g = 10 ** (coupling_db / 20.0)
        for dd, lp in ((delay_s, 0.0), (delay_s + 0.004, 0.6)):
            ir = np.zeros(L)
            k = int(dd * sr)
            ir[k] = g
            if lp:
                ir[k + 1] = g * lp
                ir[k + 2] = g * lp * lp
            k0 = k + int(0.005 * sr)
            n = L - k0
            tail = rng.standard_normal(n) * 0.16 * g * np.exp(-np.arange(n) * 6.9 / (rt * sr))
            ir[k0:] += np.convolve(tail, np.ones(6) / 6.0, "same")
            self.H.append(np.fft.rfft(ir, self.nfft))
        self.acc = np.zeros(self.nfft)
        self.scale = scale

    def step(self, y):
        np = self.np
        n = len(y)
        Y = sum(np.fft.irfft(np.fft.rfft(y[:, ch], self.nfft) * self.H[ch], self.nfft) for ch in range(2))
        self.acc[:n + self.L] += Y[:n + self.L] * self.scale
        out = self.acc[:n].copy()
        self.acc = np.concatenate([self.acc[n:], np.zeros(n)])
        return out


# ---- the device shell (Praat session protocol, after Bolero / GMD) -----------

def _write_kv(path, pairs):
    tmp = path + ".tmp"
    for _ in range(50):
        try:
            with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
                for k, v in pairs:
                    fh.write("%s=%s\n" % (k, str(v).replace("\n", " ").replace("\r", " ")))
                fh.write("end=1\n")
            os.replace(tmp, path)
            return True
        except OSError:
            time.sleep(0.02)
    return False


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


class LiveShell(object):
    """Audio devices, threads and the session files around LiveCorpus.
    START / END / STOP arrive as start.request / end.request / stop.request;
    praat_alive.txt is Praat's heartbeat."""

    def __init__(self, P, session, simulate="", sim_speed=1.0, sim_out=""):
        import threading
        self.P, self.session = P, session
        self.sr = int(P["sample_rate"])
        self.eng = LiveCorpus(P, self.sr)
        self.simulate, self.sim_speed, self.sim_out = simulate, sim_speed, sim_out
        self.in_q = collections.deque()
        self.out_q = collections.deque()
        self.out_fill = 0
        self.out_part = None
        self.lock = threading.Lock()
        self.state, self.message = "starting", ""
        self.errors = self.under = self.over = 0
        self.t0 = time.time()

    def status(self, extra=()):
        pairs = [("state", self.state), ("message", self.message), ("version", VERSION),
                 ("heartbeat", "%.3f" % time.time()), ("underflows", self.under),
                 ("overflows", self.over), ("errors", self.errors)]
        pairs += self.eng.status_pairs()
        pairs += list(extra)
        _write_kv(os.path.join(self.session, "status.txt"), pairs)

    def _in_cb(self, indata, frames, tinfo, st):
        try:
            if st and getattr(st, "input_overflow", False):
                self.over += 1
            x = indata[:, 0] if indata.shape[1] == 1 else indata.mean(axis=1)
            if self.eng.guard is not None:
                # wall-clock time of the block's last sample: the guard aligns
                # microphone and loudspeaker output by time (its delay search
                # absorbs the device latencies, 0-0.8 s)
                self.in_q.append((x.astype("float64").copy(), time.time()))
            else:
                self.in_q.append(x.astype("float64").copy())
        except Exception:                                    # noqa: BLE001
            self.errors += 1

    def _out_cb(self, outdata, frames, tinfo, st):
        np = self.eng.np
        try:
            if st and getattr(st, "output_underflow", False):
                self.under += 1
            y = np.zeros((frames, 2))
            k = 0
            while k < frames:
                if self.out_part is None:
                    if not self.out_q:
                        self.under += 1
                        break
                    self.out_part = self.out_q.popleft()
                    self.out_pos = 0
                m = min(frames - k, len(self.out_part) - self.out_pos)
                y[k:k + m] = self.out_part[self.out_pos:self.out_pos + m]
                k += m
                self.out_pos += m
                self.out_fill -= m
                if self.out_pos >= len(self.out_part):
                    self.out_part = None
            if self.eng.guard is not None:
                # the leakage reference: exactly what goes to the device now
                self.eng.push_out(y, time.time())
            if outdata.shape[1] == 1:
                outdata[:, 0] = 0.5 * (y[:, 0] + y[:, 1])
            else:
                outdata[:, 0] = y[:, 0]
                outdata[:, 1] = y[:, 1]
                if outdata.shape[1] > 2:
                    outdata[:, 2:] = 0
        except Exception:                                    # noqa: BLE001
            self.errors += 1
            outdata[:] = 0

    def _work(self):
        """worker thread: microphone frames, analysis, mixing ahead"""
        e = self.eng
        while self.in_q:
            item = self.in_q.popleft()
            if isinstance(item, tuple):
                e.feed(item[0], item[1])
            else:
                e.feed(item)
        e.analyse_pending()
        target = int(LIVE_BUFFER_S * self.sr)
        while self.out_fill < target:
            y = e.render(LIVE_BLOCK)
            self.out_q.append(y)
            self.out_fill += len(y)

    def _requests(self):
        s = self.session
        for nm in ("start", "end"):
            p = os.path.join(s, nm + ".request")
            if os.path.exists(p):
                try:
                    os.remove(p)
                except OSError:
                    pass
                if nm == "start":
                    self.eng.start()
                else:
                    self.eng.end()
        if os.path.exists(os.path.join(s, "stop.request")):
            return "stopped by the user"
        return ""

    def run(self):
        import threading
        e = self.eng
        stop_ev = threading.Event()
        streams = []
        outs = []
        try:
            if not self.simulate:
                import sounddevice as sd
                ind = resolve_device(sd, self.P.get("in_device", ""), "input")
                outd = resolve_device(sd, self.P.get("out_device", ""), "output")
                info = sd.query_devices(outd) if outd is not None else sd.query_devices(kind="output")
                och = 2 if int(info.get("max_output_channels", 2)) >= 2 else 1
                if e.guard is not None:
                    e.auto_ref = False         # the output callback pushes the reference
                streams = [sd.InputStream(samplerate=self.sr, channels=1, dtype="float32", blocksize=512,
                                          device=ind, callback=self._in_cb),
                           sd.OutputStream(samplerate=self.sr, channels=och, dtype="float32", blocksize=512,
                                           latency="high", device=outd, callback=self._out_cb)]
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot open the audio devices: %s" % ex)
        sim_x = None
        if self.simulate:
            import soundfile as sf
            sim_x, ssr = sf.read(self.simulate, dtype="float64", always_2d=True)
            sim_x = sim_x.mean(axis=1)
            if ssr != self.sr:
                return self.finish("error", "the simulation file must be %d Hz" % self.sr)

        def worker():
            while not stop_ev.is_set():
                try:
                    with self.lock:
                        self._work()
                except Exception as ex:                      # noqa: BLE001
                    self.errors += 1
                    self.message = "engine error: %s" % ex
                    import traceback
                    sys.stderr.write(traceback.format_exc())
                time.sleep(0.005)

        leak = None
        if self.simulate and self.P.get("sim_leak_db", -200.0) > -150:
            leak = SimLeak(self.sr, self.P["sim_leak_db"])

        def simulator():
            i = 0
            blk = 512
            t0 = time.time()
            while not stop_ev.is_set():
                seg = sim_x[i:i + blk]
                if len(seg) < blk:
                    seg = self.eng.np.concatenate([seg, self.eng.np.zeros(blk - len(seg))])
                with self.lock:
                    if leak is not None:
                        # simulated loudspeaker -> microphone path (tests only)
                        y = e.render(blk)
                        e.feed(seg + leak.step(y))
                        e.analyse_pending()
                    else:
                        e.feed(seg)
                        e.analyse_pending()
                        y = e.render(blk)
                if self.sim_out:
                    outs.append(y)
                i += blk
                wait = t0 + i / float(self.sr) / max(self.sim_speed, 0.01) - time.time()
                if wait > 0:
                    time.sleep(wait)
        th = threading.Thread(target=simulator if self.simulate else worker, daemon=True)
        try:
            for s in streams:
                s.start()
            th.start()
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot start the audio: %s" % ex)
        self.state = "running"
        reason, state = "", "stopped"
        try:
            while True:
                time.sleep(0.05)
                reason = self._requests()
                now = time.time()
                if not reason and self.P.get("heartbeat", 1):
                    try:
                        beat = os.path.getmtime(os.path.join(self.session, "praat_alive.txt"))
                    except OSError:
                        beat = self.t0
                    if now - beat > LIVE_HEARTBEAT_S:
                        reason = "Praat stopped responding (no heartbeat)"
                if not reason and e.ended:
                    reason = "the ensemble ended (END)"
                if not reason and self.P.get("session_minutes", 0) > 0 and now - self.t0 > 60 * self.P["session_minutes"]:
                    reason = "session length reached"
                if not reason and self.simulate and self.P.get("sim_seconds", 0) > 0 and \
                        e.t / float(self.sr) >= self.P["sim_seconds"]:
                    reason = "simulation length reached"
                if reason:
                    break
                with self.lock:
                    self.status()
        except KeyboardInterrupt:
            reason = "stopped (Ctrl+C)"
        self.state, self.message = "stopping", reason
        stop_ev.set()
        th.join(5)
        for s in streams:
            try:
                s.stop()
                s.close()
            except Exception:                                # noqa: BLE001
                pass
        if self.sim_out and outs:
            import soundfile as sf
            sf.write(self.sim_out, self.eng.np.concatenate(outs).astype("float32"), self.sr, subtype="FLOAT")
        return self.finish(state, reason)

    def finish(self, state, reason):
        self.state, self.message = state, reason
        L = ["state=" + state, "reason=" + reason, "seconds=%.1f" % (time.time() - self.t0),
             "underflows=%d" % self.under, "overflows=%d" % self.over, "errors=%d" % self.errors]
        L += self.eng.summary_lines()
        try:
            write_text(os.path.join(self.session, "summary.txt"), "\n".join(L) + "\nend=1\n")
        except OSError:
            pass
        self.status()
        return 0 if state != "error" else 1


def live_serve(params_path):
    """the detached engine process (--live <params.json>)"""
    sess = os.path.dirname(os.path.abspath(params_path))
    try:
        sys.stderr = open(os.path.join(sess, "engine_stderr.txt"), "a", encoding="utf-8", buffering=1)
    except OSError:
        pass
    _write_kv(os.path.join(sess, "status.txt"), [("state", "starting"), ("message", "Python started"),
                                                 ("version", VERSION)])
    try:
        P = load_params(params_path)
        sh = LiveShell(P, sess, simulate=P.get("simulate", ""), sim_speed=float(P.get("sim_speed", 1.0)),
                       sim_out=P.get("sim_out", ""))
        return sh.run()
    except Exception as ex:                                  # noqa: BLE001
        _write_kv(os.path.join(sess, "status.txt"), [("state", "error"),
                                                     ("message", "%s: %s" % (type(ex).__name__, ex)),
                                                     ("version", VERSION)])
        sys.stderr.write(traceback.format_exc())
        return 1


def live_launch(params_path):
    """start the engine as a detached process and return at once"""
    import subprocess
    sess = os.path.dirname(os.path.abspath(params_path))
    argv = [sys.executable, os.path.abspath(__file__), "--live", os.path.abspath(params_path)]
    kw = dict(stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
              close_fds=True, cwd=sess)
    if sys.platform.startswith("win"):
        kw["creationflags"] = 0x00000008 | 0x00000200 | 0x08000000
    else:
        kw["start_new_session"] = True
    try:
        subprocess.Popen(argv, **kw)
    except Exception as ex:                                  # noqa: BLE001
        _write_kv(os.path.join(sess, "status.txt"), [("state", "error"),
                                                     ("message", "cannot start the engine: %s" % ex)])
        return 1
    return 0


# ----------------------------------------------------------------------------
# 7) Live Corpus self-test (--live-test [--original <old cellular_ensemble.py>])
#    simulated microphone, three distinguishable gestures separated by silence
# ----------------------------------------------------------------------------

def _live_gestures(sr, rng):
    """A: a melodic phrase of harmonic tones (3.5 s, ends by silence);
    B: noisy high-band rhythmic bursts (3 s); C: a long vowel-like glide
    (9 s, ended by the maximum capture duration)."""
    import numpy as np

    def tone(f, d, amp=0.3):
        t = np.arange(int(d * sr)) / sr
        y = sum(np.sin(2 * np.pi * f * k * t) / k for k in range(1, 7)) * amp
        e = np.minimum(1, t / 0.01) * np.exp(-t * 1.5)
        return y * e
    A = np.concatenate([np.concatenate([tone(f, 0.38), np.zeros(int(0.06 * sr))])
                        for f in (220, 247, 277, 330, 294, 262, 247, 220)])
    B = np.zeros(int(3.0 * sr))
    for k in range(12):
        p = int((0.05 + 0.24 * k) * sr)
        n = int(0.09 * sr)
        b = np.diff(rng.standard_normal(n + 1)) * np.exp(-np.arange(n) / (0.02 * sr)) * 0.25
        B[p:p + n] += b
    t = np.arange(int(9.0 * sr)) / sr
    f = 180 + 120 * np.sin(2 * np.pi * 0.15 * t)
    ph = 2 * np.pi * np.cumsum(f) / sr
    C = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * 0.25 * (0.6 + 0.4 * np.sin(2 * np.pi * 3 * t))
    C *= np.minimum(1, t / 0.05) * np.minimum(1, (t[-1] - t) / 0.05)
    return A, B, C


def _live_scene(sr, rng, onsets, burst_at=None, total=0.0):
    import numpy as np
    A, B, C = _live_gestures(sr, rng)
    n = int(total * sr)
    x = 3e-4 * rng.standard_normal(n)        # microphone noise (about -70 dBFS)
    for g, t0 in zip((A, B, C), onsets):
        i = int(t0 * sr)
        x[i:i + len(g)] += g[:max(0, n - i)]
    if burst_at is not None:
        i = int(burst_at * sr)
        x[i:i + int(1.5 * sr)] += 0.3 * np.sin(2 * np.pi * 440 * np.arange(int(1.5 * sr)) / sr)
    return x, (A, B, C)


def _live_params(**kw):
    P = dict(DEFAULTS)
    P.update(mode="live", seed=7, n_performers=12, tempo=120.0, subdivision=2, room=0.15,
             live_min_capture=2.0, live_max_capture=7.0, live_min_development=15.0,
             live_transition=10.0, live_out_db=0.0)
    P.update(kw)
    return P


def live_selftest(argv):
    import numpy as np
    sr = 44100
    res = []

    def check(name, ok, info=""):
        res.append(bool(ok))
        print("%s  %s%s" % ("PASS" if ok else "FAIL", name, ("  [" + info + "]") if info else ""))
        sys.stdout.flush()

    rng = np.random.default_rng(3)
    on = (1.0, 34.0, 62.0)
    END_AT, TOTAL = 100.0, 125.0
    x, (A, B, C) = _live_scene(sr, rng, on, burst_at=10.0, total=TOTAL)
    eng = LiveCorpus(_live_params(), sr)
    eng.start()
    blk = 512
    act_hist, out_env, gens_hist = [], [], []
    t_end_req = None
    for i in range(0, len(x), blk):
        tt = i / float(sr)
        if t_end_req is None and tt >= END_AT:
            eng.end()
            t_end_req = tt
        eng.feed(x[i:i + blk])
        eng.analyse_pending()
        y = eng.render(blk)
        out_env.append(float(np.sqrt(np.mean(y * y))))
        if (i // blk) % 43 == 0:
            st = dict(eng.status_pairs())
            act_hist.append((tt, int(st["active"]), st["perf_gens"], st["phase"]))
        if eng.ended:
            break
    t_stop = eng.t / float(sr)
    G = eng.gestures
    gen_ok = [g for g in G if "gen" in g]
    starts = [g["t"] for g in gen_ok]
    # 1 / 2: silence never starts a capture; each gesture starts one promptly
    rec_starts = [a for (a, ti, ph) in eng.phase_log if ph == "recording"]
    lat = [min(abs(r - o) for r in rec_starts) for o in on]
    check("1-2  silence never starts a capture; each of the three gestures starts one "
          "(the 1.5 s tone during RED is ignored)",
          len(rec_starts) == 3 and max(lat) < 0.1 and len(gen_ok) == 3,
          "captures started at %s s (gestures at %s; trigger latency max %.0f ms), %d generations"
          % (", ".join("%.2f" % r for r in rec_starts), ", ".join("%.1f" % o for o in on),
             1000 * max(lat), len(gen_ok)))
    # 3: termination
    ends = [g["ended_by"] for g in gen_ok]
    durs = [g["dur"] for g in gen_ok]
    check("3    a gesture ends after a silence (A 3.5 s, B 3.0 s) or at the maximum (C 9 s -> 7 s)",
          ends == ["silence", "silence", "maximum duration"] and abs(durs[2] - 7.0) < 0.05
          and 3.0 < durs[0] < 4.6 and 2.0 <= durs[1] < 4.2,
          "durations %s s, ended by %s" % (", ".join("%.2f" % d for d in durs), ", ".join(ends)))
    # 4 / 5: gate
    ph = eng.phase_log
    burst_phase = [p for (a, ti, p) in ph if a <= 10.0][-1]
    reopen = [(a, p) for (a, ti, p) in ph if p == "ready" and a > 1.0]
    dev = [(a, p) for (a, ti, p) in ph if p == "developing"]
    gap = [r[0] - d[0] for d, r in zip(dev, reopen)]
    check("4-5  RED admits nothing (the tone at 10 s falls in RED); GREEN returns after the "
          "minimum development time (15 s)",
          burst_phase == "developing" and len(gen_ok) == 3 and all(abs(g - 15.0) < 0.05 for g in gap[:2]),
          "phase at 10 s: %s; RED -> GREEN after %s s" % (burst_phase, ", ".join("%.2f" % g for g in gap)))
    # 6: continuous
    env = np.array(out_env)
    tb = np.arange(len(env)) * blk / float(sr)
    first = gen_ok[0]["t"] + 1.0
    win = []
    for w0 in np.arange(first, END_AT, 2.0):
        m = (tb >= w0) & (tb < w0 + 2.0)
        win.append(_db(np.sqrt(np.mean(env[m] ** 2))) if m.any() else -200)
    check("6    the ensemble plays without interruption from the first gesture to END, also "
          "through the 20-30 s waits for the next gesture",
          min(win) > -45.0, "%d windows of 2 s, quietest %.1f dBFS, loudest %.1f dBFS"
          % (len(win), min(win), max(win)))
    # 7 / 8 / 9 / 10: generations
    sim = eng.sim
    adopt2 = sorted(t * sim.pulse for (pi, g, t) in sim.adopt_log if g == 2)
    adopt3 = sorted(t * sim.pulse for (pi, g, t) in sim.adopt_log if g == 3)
    g2t = gen_ok[1]["t"]
    first2 = adopt2[0] - g2t if adopt2 else 99
    check("7    new material reaches the first performers promptly after the analysis",
          first2 < 2.0 and gen_ok[1]["analysis_ms"] < 1000,
          "generation 2: analysis %.0f ms, first adoption %.2f s after it" % (gen_ok[1]["analysis_ms"], first2))
    co = [h for h in act_hist if h[0] > g2t and "1" in h[2] and "2" in h[2]]
    check("8    previous and new generations sound together during the transition",
          len(co) >= 3, "%d status samples (every ~0.5 s) with performers on generations 1 and 2" % len(co))
    spread2 = adopt2[-1] - adopt2[0] if len(adopt2) > 1 else 0
    per = len(set(round(a, 1) for a in adopt2))
    check("9    each performer changes material at its own time (spread over the transition)",
          len(adopt2) >= 12 and spread2 > 5.0 and per >= 8,
          "generation 2 adopted %d times between +%.1f and +%.1f s (%d distinct times); generation 3: "
          "+%.1f ... +%.1f s" % (len(adopt2), adopt2[0] - g2t, adopt2[-1] - g2t, per,
                                 (adopt3[0] - gen_ok[2]["t"]) if adopt3 else -1,
                                 (adopt3[-1] - gen_ok[2]["t"]) if adopt3 else -1))
    drops = [(g, t) for (k, g, t) in [e for e in eng.gen_log if e[0] == "dropped"]]
    d1 = [t for (g, t) in drops if g == 1]
    d2 = [t for (g, t) in drops if g == 2]
    check("10   older generations disappear once no performer uses them and their last sounds "
          "have ended (never cut)",
          d1 and d2 and d1[0] > adopt2[-1] - LIVE_LOOKAHEAD_S - 0.05 and d1[0] - g2t < 10.0 + 15.0
          and eng.n_missing == 0,
          "generation 1 released at %.1f s (generation 2 at %.1f s, its last adoption decided at "
          "%.1f s), generation 2 at %.1f s (generation 3 at %.1f s); repetitions that found their "
          "material gone: %d" % (d1[0] if d1 else -1, g2t, adopt2[-1] - LIVE_LOOKAHEAD_S,
                                 d2[0] if d2 else -1, gen_ok[2]["t"], eng.n_missing))
    # 12: END
    after = [(t, a) for (t, a, pg, p) in act_hist if t >= END_AT]
    acts = [a for t, a in after]
    steps = sum(1 for k in range(1, len(acts)) if acts[k] < acts[k - 1])
    tail = env[(tb >= END_AT)]
    tail_db = [_db(np.sqrt(np.mean(tail[k:k + 86] ** 2))) for k in range(0, max(1, len(tail) - 86), 86)]
    check("12   END: capture closes, performers withdraw one by one with a diminuendo, the "
          "session ends by itself",
          eng.ended and steps >= 4 and (t_stop - END_AT) < LIVE_END_S + 6.0 and tail_db[0] > tail_db[-1] + 10,
          "%d performers withdrew in %d steps over %.1f s; level %.1f -> %.1f dBFS"
          % (acts[0] if acts else 0, steps, t_stop - END_AT, tail_db[0], tail_db[-1]))
    # 11: bounded memory with many gestures
    P2 = _live_params(live_min_development=4.0, live_transition=3.0, seed=11)
    e2 = LiveCorpus(P2, sr)
    e2.start()
    rng2 = np.random.default_rng(5)
    A, B, Cg = _live_gestures(sr, rng2)
    gs = [A, B, Cg[:int(4 * sr)]]
    held, cache = [], []
    t = 0.0
    k = 0
    while k < 24:
        g = gs[k % 3]
        seg = np.concatenate([3e-4 * rng2.standard_normal(int(1.0 * sr)), g,
                              3e-4 * rng2.standard_normal(int(4.5 * sr))])
        for i in range(0, len(seg), blk):
            e2.feed(seg[i:i + blk])
            e2.analyse_pending()
            e2.render(blk)
        held.append(len(e2.sim.cells))
        cache.append(len(e2.cv.cache))
        k += 1
    gens_live = len(e2.sim.gens)
    check("11   24 gestures in a row (4 s development, 3 s transition): the material held "
          "stays bounded", e2.sim.newest >= 20 and max(held[6:]) <= 3 * max(held[:6]) and gens_live <= 3,
          "%d generations made; cells held max %d (first gestures %d), voice cache max %d, "
          "generations held at the end %d" % (e2.sim.newest, max(held), max(held[:6]), max(cache), gens_live))
    # 13: STOP through the session protocol (simulated microphone, real process)
    import tempfile
    import subprocess
    import soundfile as sf
    td = tempfile.mkdtemp(prefix=TEMP_PREFIX + "test_")
    sim_wav = os.path.join(td, "mic.wav")
    sf.write(sim_wav, x[:int(40 * sr)].astype("float32"), sr, subtype="FLOAT")
    pj = os.path.join(td, "params.json")
    P3 = _live_params(simulate=sim_wav, sim_speed=4.0, heartbeat=0, out_dir=td)
    with open(pj, "w") as fh:
        json.dump(P3, fh)
    t0 = time.time()
    rc = live_launch(pj)
    st = {}
    state_seq = []
    started = False
    while time.time() - t0 < 60:
        time.sleep(0.2)
        try:
            txt = read_text_any(os.path.join(td, "status.txt"))
            st = dict(l.split("=", 1) for l in txt.splitlines() if "=" in l)
        except Exception:                                    # noqa: BLE001
            continue
        if not state_seq or state_seq[-1] != st.get("state", "") + "/" + st.get("phase", ""):
            state_seq.append(st.get("state", "") + "/" + st.get("phase", ""))
        if st.get("state") == "running" and not started:
            open(os.path.join(td, "start.request"), "w").write("1")
            started = True
        if st.get("phase") == "developing" and not os.path.exists(os.path.join(td, "stop.request")):
            time.sleep(1.0)
            open(os.path.join(td, "stop.request"), "w").write("1")
        if st.get("state") in ("stopped", "error"):
            break
    summ = read_text_any(os.path.join(td, "summary.txt")) if os.path.exists(os.path.join(td, "summary.txt")) else ""
    check("13   STOP (session protocol, engine process, simulated microphone): the engine "
          "stops, writes its summary and exits",
          rc == 0 and st.get("state") == "stopped" and "stopped by the user" in summ and "generations=1" in summ,
          "states: %s; %.1f s" % (" -> ".join(state_seq), time.time() - t0))
    shutil.rmtree(td, ignore_errors=True)
    # 14: the offline modes are unchanged
    orig = ""
    if "--original" in argv:
        orig = argv[argv.index("--original") + 1]
    if orig and os.path.exists(orig):
        same = []
        td = tempfile.mkdtemp(prefix=TEMP_PREFIX + "cmp_")
        wav = os.path.join(td, "corpus.wav")
        y16 = np.clip(x[int(0.5 * sr):int(12 * sr)] * 2.0, -0.99, 0.99)
        from scipy.io import wavfile
        wavfile.write(wav, sr, (y16 * 32767).astype(np.int16))
        for mode, inp in (("riley", ""), ("generative", ""), ("corpus", wav), ("adaptive", wav), ("adaptive", "")):
            outs = []
            for k, script in enumerate((orig, os.path.abspath(__file__))):
                od = os.path.join(td, "%s_%d_%d" % (mode, int(bool(inp)), k))
                os.makedirs(od)
                Pj = dict(mode=mode, input_wav=inp, out_dir=od, seed=5, target_duration=40.0,
                          n_cells=12, n_performers=6, room=0.2)
                with open(os.path.join(od, "p.json"), "w") as fh:
                    json.dump(Pj, fh)
                subprocess.run([sys.executable, script, "--params", os.path.join(od, "p.json")],
                               capture_output=True, timeout=600)
                a = open(os.path.join(od, "ensemble.wav"), "rb").read() if os.path.exists(
                    os.path.join(od, "ensemble.wav")) else b""
                outs.append(a)
            same.append((mode + (" + Sound" if inp else ""), bool(outs[0]) and outs[0] == outs[1]))
        shutil.rmtree(td, ignore_errors=True)
        check("14   the offline modes are unchanged: v1.1.0 and this engine write identical "
              "ensemble.wav files (same seed)", all(s for _m, s in same),
              ", ".join("%s %s" % (m, "identical" if s else "DIFFERENT") for m, s in same))
    else:
        print("SKIP 14  (give --original <cellular_ensemble.py v1.1.0> to compare the offline modes)")
    print("\n%d checks, %d passed, %d failed" % (len(res), sum(res), len(res) - sum(res)))
    print("NOTE: simulated microphone (synthetic gestures), no audio hardware; "
          "musical evaluation is the composer's.")
    return 0 if all(res) else 1


# ----------------------------------------------------------------------------
# 9) Leakage protection self-test (--leak-test [--quick]) - SIMULATED ROOM
# ----------------------------------------------------------------------------

def _leak_gestures(sr, rng):
    """the v1.3.0 test gestures plus speech-like and a gradual entrance"""
    import numpy as np
    A, B, C = _live_gestures(sr, rng)
    # speech-like: glottal pulses through moving formants, syllables + pauses
    n = int(3.2 * sr)
    t = np.arange(n) / sr
    f0 = 120 + 25 * np.sin(2 * np.pi * 0.7 * t)
    ph = np.cumsum(f0) / sr
    src = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    S = np.zeros(n)
    from scipy.signal import lfilter
    for k0 in range(0, n, int(0.05 * sr)):
        k1 = min(n, k0 + int(0.05 * sr))
        seg = src[k0:k1]
        y = np.zeros(len(seg))
        j = k0 // int(0.05 * sr)
        for F, bw in ((500 + 300 * math.sin(j * 0.9), 80), (1500 + 600 * math.sin(j * 0.53), 120),
                      (2600, 160)):
            r = math.exp(-math.pi * bw / sr)
            a = [1, -2 * r * math.cos(2 * math.pi * F / sr), r * r]
            y += lfilter([1 - r], a, seg)
        S[k0:k1] = y
    syl = np.zeros(n)
    pos = 0.05
    while pos < 3.0:
        d = 0.12 + 0.12 * rng.random()
        a, b = int(pos * sr), min(n, int((pos + d) * sr))
        syl[a:b] = np.hanning(b - a)
        pos += d + 0.04 + 0.12 * rng.random()
    S = S * syl
    S = S / (np.max(np.abs(S)) + 1e-12) * 0.3
    # gradual entrance: a sustained tone fading in over 2 s (from -40 dB)
    n = int(4.0 * sr)
    t = np.arange(n) / sr
    Gr = sum(np.sin(2 * np.pi * 196 * k * t) / k for k in range(1, 5)) * 0.2
    Gr *= 10 ** (np.minimum(0.0, -40.0 + 20.0 * t) / 20.0) * np.minimum(1, (t[-1] - t) / 0.05)
    return dict(tonal=A, percussive=B, glide=C[:int(5.0 * sr)], speech=S, gradual=Gr)


class _LeakScene(object):
    """engine + simulated room, driven block by block (render -> room -> mic)"""

    def __init__(self, P, sr, room, noise=3e-4, seed=1):
        import numpy as np
        self.np, self.sr = np, sr
        self.eng = LiveCorpus(P, sr)
        self.room = room
        self.rng = np.random.default_rng(seed)
        self.noise = noise
        self.blk = 1024
        self.leak, self.perf = [], []
        self.rec = []
        eng = self.eng
        if eng.guard is not None:
            orig = eng._detector

            def det(G, _o=orig):
                r = _o(G)
                self.rec.append((eng.tin / float(sr), eng.phase, r[0], r[1], G["leak_db"], G["raw"]))
                return r
            eng._detector = det

    def step(self, perf_block):
        np = self.np
        y = self.eng.render(self.blk)
        lk = self.room.step(y) if self.room is not None else np.zeros(self.blk)
        self.leak.append(lk)
        self.perf.append(perf_block)
        self.eng.feed(perf_block + lk + self.noise * self.rng.standard_normal(self.blk))
        self.eng.analyse_pending()
        return y

    def t(self):
        return self.eng.tin / float(self.sr)

    def leak_rms(self, seconds):
        np = self.np
        k = max(1, int(seconds * self.sr / self.blk))
        x = np.concatenate(self.leak[-k:]) if self.leak else np.zeros(1)
        return float(np.sqrt(np.mean(x * x)) + 1e-12)

    def starts(self, after=0.0):
        return [ti for (_a, ti, ph) in self.eng.phase_log if ph == "recording" and ti >= after]


def _gesture_rms(g):
    import numpy as np
    fr = 441
    e = np.array([np.mean(g[i:i + fr] ** 2) for i in range(0, len(g) - fr, fr)])
    s = e[e > 0.1 * e.max()] if e.size else e
    return float(np.sqrt(np.mean(s))) if s.size else 1e-12


def leak_selftest(argv):
    import numpy as np
    sr = 44100
    res = []
    quick = "--quick" in argv
    T_play = 60.0 if quick else 150.0

    def check(name, ok, info=""):
        res.append(bool(ok))
        print("%s  %s%s" % ("PASS" if ok else "FAIL", name, ("  [" + info + "]") if info else ""))
        sys.stdout.flush()

    rng = np.random.default_rng(3)
    GS = _leak_gestures(sr, rng)
    first = GS["tonal"]
    P0 = dict(live_min_development=15.0, live_transition=10.0)
    print("SIMULATED ROOM ONLY (SimLeak: two loudspeaker paths, coupling, reverberant tail, "
          "microphone noise -70 dBFS); no audio hardware.  Model constants were tuned on room "
          "seed 5 / RT 0.25 s; the checks below use other rooms and ensemble seeds.")
    rooms = [("room A (coupling -10 dB, 25 ms, RT 0.4 s)", dict(coupling_db=-10.0, delay_s=0.025, rt=0.4, seed=11)),
             ("room B (coupling -25 dB, 60 ms, RT 0.15 s)", dict(coupling_db=-25.0, delay_s=0.06, rt=0.15, seed=23)),
             ("room C (coupling -15 dB, 40 ms, RT 0.8 s)", dict(coupling_db=-15.0, delay_s=0.04, rt=0.8, seed=31))]
    t_all = time.time()

    # ---- 1 / 8 / 9: playback alone in GREEN, three rooms x three materials x two modes
    false_starts, false_gens, total_green = 0, 0, 0.0
    delays = {}
    lines = []
    cpu = []
    for rname, rk in rooms:
        for mat, seed in (("tonal", 21), ("percussive", 22), ("glide", 23)):
            for mode in ("adaptive", "calibrated"):
                P = _live_params(live_protection=mode, seed=seed, **P0)
                sc = _LeakScene(P, sr, SimLeak(sr, **rk), seed=seed)
                sc.eng.start()
                g = GS[mat]
                n_blocks = int((T_play + 25.0) * sr / sc.blk)
                at = int(4.0 * sr)
                t0 = time.perf_counter()
                for b in range(n_blocks):
                    i = b * sc.blk
                    seg = np.zeros(sc.blk)
                    a, bb = max(i, at), min(i + sc.blk, at + len(g))
                    if bb > a:
                        seg[a - i:bb - i] = g[a - at:bb - at]
                    sc.step(seg)
                cpu.append((time.perf_counter() - t0) / (n_blocks * sc.blk / float(sr)))
                e = sc.eng
                fs = sc.starts(after=8.0 + len(g) / float(sr))
                gens = e.sim.newest
                false_starts += len(fs)
                false_gens += max(0, gens - 1)
                green = sum(1 for r in sc.rec if r[1] == "ready" and r[0] > 25.0) * LIVE_FRAME_S
                total_green += green
                gt = e.guard.gate
                delays[(rname, mat, mode)] = (None if gt.d is None else gt.d, e.guard.n_redelay, e.guard.trusted())
                lines.append("%s %s %s: %d false starts in %.0f s GREEN, generations %d, delay %s ms, "
                             "delay re-locks %d" % (rname.split(" (")[0], mat, mode, len(fs), green, gens,
                                                     "?" if gt.d is None else "%.0f" % (10 * gt.d),
                                                     e.guard.n_redelay))
    for l in lines:
        print("     " + l)
    check("1    playback alone in GREEN never starts a capture (3 rooms x 3 materials x adaptive/"
          "calibrated)", false_starts == 0 and false_gens == 0,
          "%d false capture starts, %d false generations in %.0f s of GREEN with the ensemble playing"
          % (false_starts, false_gens, total_green))
    fsC = sum(int(l.split(": ")[1].split(" false")[0]) for l in lines if l.startswith("room C"))
    check("8    reverberant tails do not trigger: room C (RT 0.8 s), all materials and modes", fsC == 0,
          "%d false starts in room C" % fsC)
    ok9 = True
    info9 = []
    for rname, rk in rooms:
        true_f = rk["delay_s"] / 0.01 + 1.5      # + the 40 ms analysis window's centre offset
        for mode in ("adaptive", "calibrated"):
            ds = [delays[(rname, mat, mode)][0] for mat in ("tonal", "percussive", "glide")]
            nre = [delays[(rname, mat, mode)][1] for mat in ("tonal", "percussive", "glide")]
            good = all(d is not None and abs(d - true_f) <= GATE_JITTER for d in ds)
            ok9 = ok9 and good
            info9.append("%s %s: %s frames (true ~%.1f), re-locks %s" % (rname.split(" (")[0], mode, ds, true_f, nre))
    check("9    periodic repetition does not mislock the delay: every final delay estimate lies within "
          "the prediction's timing tolerance (+-%d frames) of the true path" % GATE_JITTER, ok9, "; ".join(info9))
    print("     CPU (whole engine incl. protection, this machine): %.1f-%.1f %% of real time"
          % (100 * min(cpu), 100 * max(cpu)))

    # ---- 2 / 3 / 4 / 5 / 12 / 13: gestures over the playing ensemble, levels re leakage
    levels = (10.0, 3.0, 0.0, -3.0, -6.0)
    kinds = ("tonal", "percussive", "speech", "glide", "gradual")
    det_tab = {}
    term = []
    lat = []
    contam_true, contam_est = [], []
    adopt_spread = []
    false_series = []
    for mode, rk, seed in (("adaptive", rooms[0][1], 41), ("calibrated", rooms[2][1], 42)):
        P = _live_params(live_protection=mode, seed=seed, live_min_development=5.0, live_transition=4.0)
        sc = _LeakScene(P, sr, SimLeak(sr, **rk), seed=seed)
        e = sc.eng
        e.start()
        plan = [("first", 0.0)] + [(k, L) for L in levels for k in kinds]
        slot = 0
        cur = None          # (kind, level, start sample, gesture)
        perf = np.zeros(0)
        n_total = int((20 + 14.0 * len(plan)) * sr)
        events = []
        b = 0
        next_at = int(4.0 * sr)
        while b * sc.blk < n_total and slot <= len(plan):
            i = b * sc.blk
            if slot < len(plan) and i >= next_at and e.phase == "ready":
                kind, L = plan[slot]
                g = first if kind == "first" else GS[kind]
                if kind != "first":
                    g = g * (sc.leak_rms(2.0) * 10 ** (L / 20.0) / _gesture_rms(g))
                n_before = len(e.gestures)
                events.append(dict(kind=kind, L=L, at=i, g=g, n_before=n_before, gen_before=e.sim.newest))
                cur = (i, g)
                slot += 1
                next_at = i + len(g) + int(9.0 * sr)
            seg = np.zeros(sc.blk)
            if cur is not None:
                a0, g = cur
                a, bb = max(i, a0), min(i + sc.blk, a0 + len(g))
                if bb > a:
                    seg[a - i:bb - i] = g[a - a0:bb - a0]
            sc.step(seg)
            b += 1
        L_all = np.concatenate(sc.leak)
        P_all = np.concatenate(sc.perf)
        st = sc.starts()
        in_win = []
        for ev in events:
            a0 = ev["at"] / float(sr)
            a1 = a0 + len(ev["g"]) / float(sr)
            s = [x for x in st if a0 - 0.05 <= x <= a1]
            in_win.extend(s)
            gi = [x for x in e.gestures[ev["n_before"]:] if "gen" in x]
            ok = bool(s) and bool(gi)
            det_tab[(mode, ev["kind"], ev["L"])] = ok
            if ev["kind"] == "first":
                continue
            if s:
                # latency from the first sample where the gesture is within 6 dB of its own level
                g = ev["g"]
                fr = 441
                env = np.array([np.sqrt(np.mean(g[k:k + fr] ** 2)) for k in range(0, len(g) - fr, fr)])
                on_k = int(np.argmax(env >= 0.5 * env.max()))
                lat.append((ev["kind"], s[0] - (a0 + on_k * 0.01)))
            if ok:
                x = gi[0]
                # the capture ends after the performer's last sound + the end silence
                end_true = a0 + (len(g) - int(np.argmax(np.abs(g[::-1]) > 1e-3 * np.max(np.abs(g))))) / float(sr)
                if x["ended_by"] == "silence":
                    t_close = min((ti for (_a, ti, ph) in e.phase_log if ph != "recording" and ti > s[-1]),
                                  default=None)
                    if t_close is not None:
                        term.append((ev["kind"], ev["L"], t_close - end_true - LIVE_END_SILENCE_S))
                k0 = int((s[0] - LIVE_PREROLL_S) * sr)
                k1 = k0 + int(x["dur"] * sr)
                el = float(np.sum(L_all[k0:k1] ** 2))
                ep = float(np.sum(P_all[k0:k1] ** 2))
                contam_true.append((mode, x["gen"], el / (el + ep + 1e-20)))
                contam_est.append(x["contamination"])
        # adoption spread of the generations (transition 4 s)
        for g_ in range(2, e.sim.newest + 1):
            ts = [tt * e.sim.pulse for (_pi, gg, tt) in e.sim.adopt_log if gg == g_]
            if ts:
                adopt_spread.append(max(ts) - min(ts))
        outside = [x for x in st if x not in in_win]
        green_s = sum(1 for r in sc.rec if r[1] == "ready") * LIVE_FRAME_S
        false_series.append((mode, len(outside), green_s, sum(1 for x in e.gestures if "gen" in x and
                             not any(abs(x["t"] - x["dur"] - 0.3 - LIVE_END_SILENCE_S - v) < 1.5 for v in in_win))))
        print("     %s / %s: %s" % (mode, rk, " ".join(("%s%+.0f:%s" % (k[:4], L, "Y" if det_tab[(mode, k, L)] else "n"))
                                                       for L in levels for k in kinds)))
        print("     summary: " + " | ".join(l for l in e.summary_lines() if l.startswith(("protection", "generations", "gestures_refused", "captures"))))
    def rate(kset, Lmin):
        v = [det_tab[(m, k, L)] for m in ("adaptive", "calibrated") for k in kset for L in levels if L >= Lmin]
        return sum(v), len(v)
    print("     false capture starts outside the gesture windows while the material changes every gesture: " +
          "; ".join("%s %d in %.0f s of GREEN" % (m, k, gs) for m, k, gs, _x in false_series))
    a, n = rate(kinds, 10.0)
    tot_a, tot_n = rate(kinds, -6.0)
    check("2    valid gestures over the playing ensemble start a capture and become generations "
          "(all five kinds at +10 dB re the leakage at the microphone)", a == n,
          "%d / %d at +10 dB; all levels %d / %d; table above (level = performer RMS re leakage RMS)"
          % (a, n, tot_a, tot_n))
    a3, n3 = rate(("glide", "gradual", "speech"), 3.0)
    b3, m3 = rate(("glide", "gradual", "speech"), -6.0)
    check("3    soft / sustained / gradual / speech-like gestures are detected at >= +3 dB re leakage",
          a3 == n3, "%d / %d at >= +3 dB; at 0 / -3 / -6 dB: %d / %d" % (a3, n3, b3 - a3, m3 - n3))
    a4, n4 = rate(("tonal",), 3.0)
    p4 = [det_tab[(m, "percussive", 10.0)] for m in ("adaptive", "calibrated")]
    lat_ok = [1000 * v for k, v in lat if 0 <= v < 1.0]
    check("4    attacked (tonal) gestures at >= +3 dB and short percussive gestures at +10 dB are detected",
          a4 == n4 and all(p4),
          "tonal %d / %d; percussive at +10 dB %d / 2 (percussive at +3 ... -6 dB: %d / 8); trigger latency "
          "median %.0f ms, max %.0f ms" % (a4, n4, sum(p4), sum(det_tab[(m, "percussive", L)] for m in
                                                               ("adaptive", "calibrated") for L in levels[1:]),
                                          float(np.median(lat_ok)) if lat_ok else -1, max(lat_ok) if lat_ok else -1))
    if term:
        te = [v for (_k, _L, v) in term]
        check("5    the performer's silence ends the capture while the ensemble plays on",
              abs(float(np.median(te))) < 0.1 and max(abs(v) for v in te) < 1.0 and len(term) >= 10,
              "%d captures ended by silence; capture end - (last performer sound + the %.1f s end silence): "
              "median %+.2f s, worst %+.2f s" % (len(term), LIVE_END_SILENCE_S,
                                                float(np.median(te)), max(te, key=abs)))
    # ---- 13: eight successive generations at +6 dB re leakage: leakage does not accumulate
    P = _live_params(live_protection="adaptive", seed=45, live_min_development=5.0, live_transition=4.0)
    sc = _LeakScene(P, sr, SimLeak(sr, **rooms[1][1]), seed=45)
    e = sc.eng
    e.start()
    plan13 = [first] + [GS[k] for k in ("speech", "tonal", "glide", "speech", "tonal", "glide", "speech", "tonal")]
    evs = []
    cur = None
    slot = 0
    next_at = int(4.0 * sr)
    for b in range(int(200 * sr / sc.blk)):
        i = b * sc.blk
        if slot < len(plan13) and i >= next_at and e.phase == "ready":
            g = plan13[slot]
            if slot:
                g = g * (sc.leak_rms(2.0) * 10 ** (6.0 / 20.0) / _gesture_rms(g))
            cur = (i, g)
            evs.append(len(e.gestures))
            slot += 1
            next_at = i + len(g) + int(9.0 * sr)
        seg = np.zeros(sc.blk)
        if cur is not None:
            a0, g = cur
            a, bb = max(i, a0), min(i + sc.blk, a0 + len(g))
            if bb > a:
                seg[a - i:bb - i] = g[a - a0:bb - a0]
        sc.step(seg)
    L_all = np.concatenate(sc.leak)
    P_all = np.concatenate(sc.perf)
    st = sc.starts()
    ct = []
    for x in e.gestures:
        if "gen" not in x or x["gen"] < 2:
            continue
        s0 = min(st, key=lambda v: abs(v - (x["t"] - x["dur"] - 0.6)))
        k0 = int((s0 - LIVE_PREROLL_S) * sr)
        k1 = k0 + int(x["dur"] * sr)
        el = float(np.sum(L_all[k0:k1] ** 2))
        ep = float(np.sum(P_all[k0:k1] ** 2))
        ct.append(el / (el + ep + 1e-20))
    check("13   eight successive generations (performer +6 dB re leakage): the leakage share of the "
          "captures (simulation ground truth) stays bounded and does not grow",
          len(ct) >= 6 and max(ct) < 0.7 and np.mean(ct[-3:]) <= np.mean(ct[:3]) + 0.1,
          "%d generations; true leakage share per capture %s (+6 dB gives 0.2 while the performer sounds; pre-roll, pauses and the end silence carry playback only)"
          % (e.sim.newest, ", ".join("%.2f" % v for v in ct)))

    # ---- 6 / 7: activity during RED
    P = _live_params(live_protection="adaptive", seed=51, **P0)
    sc = _LeakScene(P, sr, SimLeak(sr, **rooms[0][1]), seed=51)
    e = sc.eng
    e.start()
    red_at = []
    n_blocks = int(150 * sr / sc.blk)
    loud = GS["speech"] * 3.0
    e.min_dev = 25.0
    sched = [(4.0, first)]
    holds0 = None
    for b in range(n_blocks):
        i = b * sc.blk
        tt = i / float(sr)
        if e.phase == "developing" and (not red_at or tt - red_at[-1] > 4.0) and len(red_at) < 3 and \
                e.sim.newest >= 1 and e.dev_end - e.t > int((len(loud) / float(sr) + 1.5) * sr):
            sched.append((tt, loud))
            red_at.append(tt)
        seg = np.zeros(sc.blk)
        for (t0, g) in sched:
            a0 = int(t0 * sr)
            a, bb = max(i, a0), min(i + sc.blk, a0 + len(g))
            if bb > a:
                seg[a - i:bb - i] += g[a - a0:bb - a0]
        sc.step(seg)
    gens6 = e.sim.newest
    st = sc.starts(after=8.0)
    g6 = e.guard
    check("6    performer activity during RED never creates a generation",
          gens6 == 1 and not st and e.n_red_activity > 0,
          "3 loud speech-like phrases during RED (+%.0f dB re leakage); generations %d, captures after "
          "the first %d; RED frames with detected activity %d" % (
              20 * math.log10(_gesture_rms(loud) / max(sc.leak_rms(5.0), 1e-9)), gens6, len(st), e.n_red_activity))
    # 7: after the RED activity the model still explains playback (no false start in a long GREEN)
    # and the next gesture is detected
    ok7 = not st
    extra = int(60 * sr / sc.blk)
    g = GS["tonal"] * (sc.leak_rms(2.0) * 2.0 / _gesture_rms(GS["tonal"]))
    at = None
    for b in range(extra):
        i = (n_blocks + b) * sc.blk
        if at is None and b * sc.blk > 40 * sr and e.phase == "ready":
            at = i
        seg = np.zeros(sc.blk)
        if at is not None:
            a, bb = max(i, at), min(i + sc.blk, at + len(g))
            if bb > a:
                seg[a - i:bb - i] = g[a - at:bb - at]
        sc.step(seg)
    check("7    RED activity does not corrupt the model: adaptation was suspended while it sounded, "
          "40 s of GREEN playback afterwards start nothing, and a +6 dB gesture is then captured",
          ok7 and g6.n_hold > 0 and e.sim.newest == 2 and len(sc.starts(after=8.0)) == 1,
          "frames held (not adapted) %d; generations %d; %s" % (g6.n_hold, e.sim.newest, g6.summary()))

    # ---- 10: coupling and playback level change during GREEN
    P = _live_params(live_protection="calibrated", seed=61, **P0)
    room = SimLeak(sr, **rooms[1][1])
    sc = _LeakScene(P, sr, room, seed=61)
    e = sc.eng
    e.start()
    n_blocks = int(200 * sr / sc.blk)
    marks = {}
    for b in range(n_blocks):
        i = b * sc.blk
        tt = i / float(sr)
        if tt >= 60 and "c+6" not in marks:
            room.scale = 10 ** (3.0 / 20.0)
            marks["c+6"] = tt
        if tt >= 110 and "c-6" not in marks:
            room.scale = 10 ** (-3.0 / 20.0)
            marks["c-6"] = tt
        if tt >= 140 and "out-6" not in marks:
            e.out_gain *= 0.5
            marks["out-6"] = tt
        seg = np.zeros(sc.blk)
        a0 = int(4.0 * sr)
        a, bb = max(i, a0), min(i + sc.blk, a0 + len(first))
        if bb > a:
            seg[a - i:bb - i] = first[a - a0:bb - a0]
        sc.step(seg)
    st10 = sc.starts(after=10.0)
    # then: a gesture at 0 dB is still detected after the changes
    g = GS["speech"] * (sc.leak_rms(2.0) * 2.0 / _gesture_rms(GS["speech"]))
    at = n_blocks * sc.blk + int(1.0 * sr)
    for b in range(int(15 * sr / sc.blk)):
        i = (n_blocks + b) * sc.blk
        seg = np.zeros(sc.blk)
        a, bb = max(i, at), min(i + sc.blk, at + len(g))
        if bb > a:
            seg[a - i:bb - i] = g[a - at:bb - at]
        sc.step(seg)
    check("10   coupling +3 dB, then -3 dB (from the calibration), then output level -6 dB during GREEN: no false capture, "
          "and a +6 dB gesture is still captured afterwards",
          not st10 and e.sim.newest == 2,
          "false starts %d; generations %d; %s" % (len(st10), e.sim.newest, e.guard.summary()))

    # ---- 11: a capture of playback only is refused without touching the ensemble
    P = _live_params(live_protection="adaptive", seed=71, **P0)
    sc = _LeakScene(P, sr, SimLeak(sr, **rooms[0][1]), seed=71)
    e = sc.eng
    e.start()
    click = 0.3 * np.sign(np.sin(2 * np.pi * 900 * np.arange(int(0.06 * sr)) / sr))
    outs = []
    t_click = None
    phases_after = []
    n_blocks = int(70 * sr / sc.blk)
    for b in range(n_blocks):
        i = b * sc.blk
        tt = i / float(sr)
        seg = np.zeros(sc.blk)
        a0 = int(4.0 * sr)
        a, bb = max(i, a0), min(i + sc.blk, a0 + len(first))
        if bb > a:
            seg[a - i:bb - i] = first[a - a0:bb - a0]
        if t_click is None and tt > 40 and e.phase == "ready":
            t_click = tt
            snap = (e.sim.newest, dict((k, v["n"]) for k, v in e.sim.gens.items()), len(e.sim.cells))
        if t_click is not None:
            a0 = int(t_click * sr)
            a, bb = max(i, a0), min(i + sc.blk, a0 + len(click))
            if bb > a:
                seg[a - i:bb - i] += click[a - a0:bb - a0]
        y = sc.step(seg)
        outs.append(float(np.sqrt(np.mean(y * y))))
        if t_click is not None and tt > t_click:
            phases_after.append(e.phase)
    refused = [x for x in e.gestures if x["state"].startswith("refused")]
    after = (e.sim.newest, dict((k, v["n"]) for k, v in e.sim.gens.items()), len(e.sim.cells))
    k = int(t_click * sr / sc.blk)
    win = outs[k - 40:k + 200]
    check("11   a capture of (almost only) playback is refused: GREEN again at once, no development, "
          "material unchanged, the ensemble plays on",
          len(refused) >= 1 and "developing" not in phases_after and after[0] == snap[0] and
          after[1] == snap[1] and min(win) > 1e-3,
          "a 60 ms click opened a capture; %s; generations %d -> %d; quietest output block around it %.1f dBFS"
          % ("; ".join("%s, contamination %.2f (active %.2f), %.1f s sounding" % (x["state"], x["contamination"], x.get("contamination_active", 0), x["sounding_s"])
                       for x in refused), snap[0], after[0], 20 * math.log10(min(win) + 1e-12)))

    # ---- 12: gradual adoption (protected mode)
    check("12   accepted gestures enter through the gradual transition (adoptions spread over the "
          "transition time, not all at once)",
          len(adopt_spread) >= 5 and float(np.median(adopt_spread)) >= 2.0,
          "%d generations; adoption spread (first to last performer) median %.1f s, min %.1f s "
          "(transition 4 s)" % (len(adopt_spread), float(np.median(adopt_spread)) if adopt_spread else 0,
                                min(adopt_spread) if adopt_spread else 0))

    # ---- 14: weak or absent coupling
    out14 = []
    ok14 = True
    for cdb in (-45.0, -200.0):
        P = _live_params(live_protection="adaptive", seed=81, **P0)
        sc = _LeakScene(P, sr, SimLeak(sr, coupling_db=cdb, delay_s=0.03, rt=0.3, seed=7) if cdb > -150 else None, seed=81)
        e = sc.eng
        e.start()
        sched = [(4.0, first), (40.0, GS["speech"] * 0.3), (70.0, GS["glide"] * 0.3)]
        for b in range(int(95 * sr / sc.blk)):
            i = b * sc.blk
            seg = np.zeros(sc.blk)
            for (t0, g) in sched:
                a0 = int(t0 * sr)
                a, bb = max(i, a0), min(i + sc.blk, a0 + len(g))
                if bb > a:
                    seg[a - i:bb - i] += g[a - a0:bb - a0]
            sc.step(seg)
        ok14 = ok14 and e.sim.newest == 3
        out14.append("coupling %s: generations %d, guard state at the end '%s'" % (
            "absent" if cdb < -150 else "%.0f dB" % cdb, e.sim.newest, e.protection_label()))
    check("14   weak or absent coupling does not block gestures (three gestures -> three generations)",
          ok14, "; ".join(out14))

    # ---- 15: Off = v1.3.0 (same decisions and the same output samples)
    orig = ""
    if "--original13" in argv:
        orig = argv[argv.index("--original13") + 1]
    if orig and os.path.exists(orig):
        import importlib.util
        spec = importlib.util.spec_from_file_location("ce13", orig)
        m13 = importlib.util.module_from_spec(spec)
        sys_argv = sys.argv
        spec.loader.exec_module(m13)
        sys.argv = sys_argv
        x, _abc = _live_scene(sr, np.random.default_rng(3), (1.0, 34.0, 62.0), burst_at=10.0, total=110.0)
        outs = []
        logs = []
        for mod in (m13, sys.modules[__name__]):
            Pm = mod._live_params()
            eng = mod.LiveCorpus(Pm, sr)
            eng.start()
            ys = []
            for i in range(0, len(x), 512):
                if i == int(100 * sr) // 512 * 512:
                    eng.end()
                eng.feed(x[i:i + 512])
                eng.analyse_pending()
                ys.append(eng.render(512))
            outs.append(np.concatenate(ys))
            logs.append([(round(a, 4), round(b, 4), p) for (a, b, p) in eng.phase_log])
        check("15   Feedback protection Off = v1.3.0: identical phase log and identical output samples "
              "(110 s, three gestures, a tone during RED, END)",
              logs[0] == logs[1] and outs[0].shape == outs[1].shape and np.array_equal(outs[0], outs[1]),
              "max |difference| %.3g over %d samples" % (float(np.max(np.abs(outs[0] - outs[1]))) if outs[0].shape == outs[1].shape else -1, len(outs[0])))
    else:
        print("SKIP 15  (give --original13 <cellular_ensemble.py v1.3.0>)")

    # ---- 16: offline modes unchanged (vs v1.3.0 file)
    if orig and os.path.exists(orig):
        import tempfile
        import subprocess
        from scipy.io import wavfile
        td = tempfile.mkdtemp(prefix=TEMP_PREFIX + "cmp_")
        wav = os.path.join(td, "corpus.wav")
        xs = _live_scene(sr, np.random.default_rng(3), (1.0, 34.0, 62.0), total=12.0)[0]
        wavfile.write(wav, sr, (np.clip(xs[int(0.5 * sr):] * 2.0, -0.99, 0.99) * 32767).astype(np.int16))
        same = []
        for mode, inp in (("riley", ""), ("generative", ""), ("corpus", wav), ("adaptive", wav), ("adaptive", "")):
            bufs = []
            for k, script in enumerate((orig, os.path.abspath(__file__))):
                od = os.path.join(td, "%s_%d_%d" % (mode, int(bool(inp)), k))
                os.makedirs(od)
                with open(os.path.join(od, "p.json"), "w") as fh:
                    json.dump(dict(mode=mode, input_wav=inp, out_dir=od, seed=5, target_duration=40.0,
                                   n_cells=12, n_performers=6, room=0.2), fh)
                subprocess.run([sys.executable, script, "--params", os.path.join(od, "p.json")],
                               capture_output=True, timeout=600)
                fp = os.path.join(od, "ensemble.wav")
                bufs.append(open(fp, "rb").read() if os.path.exists(fp) else b"")
            same.append((mode + (" + Sound" if inp else ""), bool(bufs[0]) and bufs[0] == bufs[1]))
        shutil.rmtree(td, ignore_errors=True)
        check("16   offline modes unchanged: v1.3.0 and v1.4.0 write identical ensemble.wav files",
              all(s for _m, s in same), ", ".join("%s %s" % (m, "identical" if s else "DIFFERENT") for m, s in same))
    else:
        print("SKIP 16  (give --original13 <cellular_ensemble.py v1.3.0>)")

    # ---- 17: END and STOP with protection on
    ok17 = []
    for where in ("calibrating", "recording", "developing"):
        P = _live_params(live_protection="calibrated", seed=91, **P0)
        sc = _LeakScene(P, sr, SimLeak(sr, **rooms[0][1]), seed=91)
        e = sc.eng
        e.start()
        ended_req = False
        b = 0
        gens_at_end = None
        while b < int(80 * sr / sc.blk) and not e.ended:
            i = b * sc.blk
            tt = i / float(sr)
            if ended_req is False and e.phase == where and (where != "recording" or e.rec_len > sr):
                e.end()
                ended_req = tt
            seg = np.zeros(sc.blk)
            a0 = int(4.0 * sr)
            a, bb = max(i, a0), min(i + sc.blk, a0 + len(first))
            if bb > a:
                seg[a - i:bb - i] = first[a - a0:bb - a0]
            sc.step(seg)
            b += 1
        ok17.append((where, ended_req is not False and e.ended and e.phase == "ended",
                     (b * sc.blk / float(sr) - (ended_req or 0.0))))
    # STOP through the process protocol with protection + simulated leakage
    import tempfile
    import soundfile as sf
    td = tempfile.mkdtemp(prefix=TEMP_PREFIX + "test_")
    sim_wav = os.path.join(td, "mic.wav")
    xs = np.zeros(int(40 * sr))
    xs[int(5 * sr):int(5 * sr) + len(first)] = first
    xs += 3e-4 * np.random.default_rng(1).standard_normal(len(xs))
    sf.write(sim_wav, xs.astype("float32"), sr, subtype="FLOAT")
    pj = os.path.join(td, "params.json")
    with open(pj, "w") as fh:
        json.dump(_live_params(simulate=sim_wav, sim_speed=4.0, heartbeat=0, out_dir=td,
                               live_protection="calibrated", sim_leak_db=-15.0), fh)
    t0 = time.time()
    rc = live_launch(pj)
    st = {}
    seq = []
    started = False
    while time.time() - t0 < 60:
        time.sleep(0.2)
        try:
            st = dict(l.split("=", 1) for l in read_text_any(os.path.join(td, "status.txt")).splitlines() if "=" in l)
        except Exception:                                    # noqa: BLE001
            continue
        tag = st.get("state", "") + "/" + st.get("phase", "") + "/" + st.get("guard_state", "")
        if not seq or seq[-1] != tag:
            seq.append(tag)
        if st.get("state") == "running" and not started:
            open(os.path.join(td, "start.request"), "w").write("1")
            started = True
        if st.get("phase") == "developing" and not os.path.exists(os.path.join(td, "stop.request")):
            time.sleep(1.0)
            open(os.path.join(td, "stop.request"), "w").write("1")
        if st.get("state") in ("stopped", "error"):
            break
    summ = read_text_any(os.path.join(td, "summary.txt")) if os.path.exists(os.path.join(td, "summary.txt")) else ""
    shutil.rmtree(td, ignore_errors=True)
    check("17   END (during calibration, capture, development) and STOP (engine process, protection on) are safe",
          all(o for _w, o, _d in ok17) and rc == 0 and st.get("state") == "stopped" and "generations=1" in summ
          and "calibrated: delay" in summ,
          "; ".join("END in %s: ended after %.1f s" % (w, d) for w, o, d in ok17) +
          "; STOP: " + " -> ".join(seq) + " | " + " ".join(l for l in summ.splitlines()
                                                              if l.startswith(("reason", "generations", "calibration"))))
    print("\n%d checks, %d passed, %d failed  (%.0f s)" % (len(res), sum(res), len(res) - sum(res), time.time() - t_all))
    print("NOTE: simulated room and synthetic gestures only; no loudspeaker / microphone hardware.")
    return 0 if all(res) else 1


def main(argv):
    if len(argv) >= 3 and argv[1] == "--probe":
        missing = check_dependencies()
        if not missing:
            write_text(argv[2], "ok " + VERSION + "\n")
            return 0
        print("Missing Python packages: " + ", ".join(missing))
        return 2
    if len(argv) >= 3 and argv[1] == "--probe-live":
        missing = check_dependencies()
        for name in ("sounddevice",):
            try:
                __import__(name)
            except Exception:
                missing.append(name)
        if not missing:
            write_text(argv[2], "ok " + VERSION + "\n")
            return 0
        print("Missing Python packages: " + ", ".join(missing))
        return 2
    if len(argv) >= 3 and argv[1] == "--live-launch":
        return live_launch(argv[2])
    if len(argv) >= 3 and argv[1] == "--live":
        return live_serve(argv[2])
    if len(argv) >= 2 and argv[1] == "--leak-test":
        return leak_selftest(argv)
    if len(argv) >= 2 and argv[1] == "--live-test":
        return live_selftest(argv[2:])
    if len(argv) >= 3 and argv[1] == "--cleanup":
        target = os.path.abspath(argv[2])
        if os.path.basename(target.rstrip("/\\")).startswith(TEMP_PREFIX) and os.path.isdir(target):
            shutil.rmtree(target, ignore_errors=True)
            return 0
        print("Refusing to remove a folder that is not a Cellular Ensemble temporary folder: " + target)
        return 3
    if len(argv) >= 3 and argv[1] == "--params":
        out_dir = None
        try:
            missing = check_dependencies()
            if missing:
                raise ParamError("Missing Python packages: %s. Install with: pip install %s"
                                 % (", ".join(missing), " ".join(missing)))
            P = load_params(argv[2])
            out_dir = P["out_dir"] or os.path.dirname(os.path.abspath(argv[2]))
            P["out_dir"] = out_dir
            if P["export_stems"] and P["stems_dir"]:
                os.makedirs(P["stems_dir"], exist_ok=True)
            run(P)
            return 0
        except Exception as e:
            msg = ("%s" % e) if isinstance(e, ParamError) else (
                "%s: %s\n\n%s" % (type(e).__name__, e, traceback.format_exc()))
            if out_dir is None:
                out_dir = os.path.dirname(os.path.abspath(argv[2]))
            try:
                write_text(os.path.join(out_dir, "error.txt"), msg + "\n")
                write_text(os.path.join(out_dir, "status.txt"), "error\n")
            except Exception:
                pass
            print("ERROR: " + msg)
            return 1
    print("Usage: cellular_ensemble.py --params <file.json> | --probe <marker> | --cleanup <folder>\n"
          "       --live-launch <params.json> | --live <params.json> | --probe-live <marker> | --live-test")
    return 64


if __name__ == "__main__":
    sys.exit(main(sys.argv))
