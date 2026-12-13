#!/usr/bin/env python3
# ============================================================
# Praat AudioTools - cellular_ensemble.py
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.1.0 (2026)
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
# Category: Generative & Synthesis (Praat front-end + Python engine)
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
# Requires: Python 3.8+, numpy, scipy (standard library otherwise).
# ============================================================

import sys
import os
import json
import math
import time
import heapq
import shutil
import traceback

VERSION = "1.1.0"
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
}

CHOICES = {
    "mode": ("riley", "generative", "corpus", "adaptive"),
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
              "peak_db", "target_lufs"):
        P[k] = float(P[k])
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


def main(argv):
    if len(argv) >= 3 and argv[1] == "--probe":
        missing = check_dependencies()
        if not missing:
            write_text(argv[2], "ok " + VERSION + "\n")
            return 0
        print("Missing Python packages: " + ", ".join(missing))
        return 2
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
    print("Usage: cellular_ensemble.py --params <file.json> | --probe <marker> | --cleanup <folder>")
    return 64


if __name__ == "__main__":
    sys.exit(main(sys.argv))
