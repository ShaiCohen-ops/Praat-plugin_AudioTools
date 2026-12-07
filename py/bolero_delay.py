#!/usr/bin/env python3
# ============================================================
# Praat AudioTools Plugin
# Script:      bolero_delay.py
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     0.9.0 (2026) - temporal organisation (repetition-onset quantization),
#              duration-aware offline composition
#
# Changelog v0.9.0 (from v0.8.1):
#   QUANTIZATION (--quant off | shared | independent | custom; Loop / Block,
#     any process and selection; off = v0.8.1 sample for sample): a layer
#     between the nominal schedule and playback moves each return's ONSET
#     toward a grid - onset = t + a (q - t), sample-exact; duration, speed,
#     material, repetition identity, gains and routing unchanged.  Grids on
#     session time; phase aligned / distributed / seeded; forward / nearest;
#     never before the block is recorded nor before a Responsive release
#     (an onset that would be is moved to the next legal grid position).
#     Nominal onsets are chained from nominal onsets (no drift); Responsive
#     chains from the release.  Strength: static, crystallize, dissolve,
#     arch, competing (raised cosine, own transition).  The continuous delay
#     refuses it.  Standard / Forgetting with quantization are played as
#     scheduled events (the same decisions and samples).
#   OFFLINE: render = plan, then a duration-aware render: the source ends
#     the recording (no zero blocks), a final partial block is a valid
#     block, the render ends when every return is resolved and finished
#     (--out-mode natural; match / fit scale the spacing, fixed asks /
#     completes / truncates with a 10 ms fade; legacy = v0.8.1 exactly).
#     --process-timing absolute | source | output (bounded bisection) scales
#     Temporal Convergence and the quantization trajectory, proportions
#     kept.  Engine silence trimmed by event boundaries, the same cut for
#     result, saved mix and saved repetitions.  New command "plan".  Logs:
#     *_events.tsv (nominal / actual onset, displacement, strength, grid,
#     sounded), *_traj.tsv (trajectories on the output timeline).
#   Responsive offline: after the source ends no performer can act - due
#     returns are released at once ('exhausted'; release gap kept).
#   Self-test: 121 checks (87 earlier ones unchanged, run on --out-mode legacy).
#
# Changelog v0.5.0 (from v0.4.0):
# Changelog v0.5.0 (from v0.4.0):
#   NEW leakage protection (live; --gate-mode adaptive | off, default
#     adaptive): raised_cosine, Ring, the v0.4.13 EchoGate (constants +
#     class, without the phrase verdict) and calibration_burst are copied
#     verbatim from audiotools_call_response.py v0.4.14.  class LeakProtect
#     applies the gate to the RECORDING, frame by frame (10 ms): a frame the
#     playback explains is recorded 40 dB lower; residual activity for 5
#     frames opens it (the recording is held back 80 ms, so the onset is
#     kept from its first frame), with a 0.3 s hang that runs in real time.
#     The microphone path runs in the worker thread, never in a callback.
#     --calib-burst (default 1 here): the calibration sound, then recording
#     and playback start together.  Simulated rooms -30 .. -12 dB coupling:
#     leakage-only stretches recorded -34 .. -39 dB, gestures over playback
#     0.00 dB, onsets kept; without the calibration sound the model did not
#     learn in that scene (the playback never sounds alone long enough).
#   NEW equal-power stereo spread: R1 hard left .. Rn hard right, evenly.
#
# Changelog v0.4.0 (from v0.3.0):
#   REMOVED all processing: ORCHESTRA (filters, parallel transpositions /
#   phase vocoder, tanh saturation) and the stereo panning; --orchestration
#   is gone.  A repetition is the recording itself in both channels, only
#   scaled (crescendo, block normalisation, safety limiter above 0.95).
#   --selection none passes every recorded cell, quiet ones included (they
#   were gated as "silent" before).  Test: repetition = input within 2e-8.
#
# Changelog v0.3.0 (from v0.2.1):
#   NEW --structure loop (default): recording never stops; the input is cut
#     into consecutive blocks of Range_s; every block is played by R1, R2 ...
#     Rn in turn, repetition k starting Range_s + (k-1) x Interval after the
#     block began.  Interval = Range: a block passes from R1 to R2 to ... as
#     the next block is recorded; Interval < Range: the repetitions of one
#     block overlap in canon.  Each block is normalised by its own peak
#     (a block quieter than -45 dBFS is not boosted - room noise; max +30
#     dB).  The session runs until STOP / Session_minutes.
#   FIX distortion: (1) the parallel transpositions of a voice sum to unity
#     (registration 1-2-3-5 summed to 1.65, tutti to 1.55 - up to +4.3 dB);
#     (2) the block peak limiter (gain stepped once per block, overshoots
#     hard-clipped at 0.99) is replaced by a 50 ms look-ahead limiter whose
#     gain is <= ceiling/peak at every sample: |out| <= 0.95 exactly, no
#     clipping (tests: peak 0.9500, clipped 0 with six stacked voices).
#     R5 / R6 keep their deliberate tanh saturation (ORCHESTRA "sat").
#   Transposition now runs per voice on the stream it reads (no history of
#     transposed audio: memory = the raw ring only, float32).  Block gains
#     are computed in the analysis thread, never in the audio callback.
#
# Changelog v0.2.1 - gain staging (from v0.2.0):
#   FIX: the repetitions were inaudible in live use.  Three attenuations
#   were stacked: crescendo (R1 -18 dB), a base gain of 0.5 (-6 dB) and the
#   equal-power pan (-3 dB): R1 came out 27.5 dB below the input (measured),
#   i.e. about -56 dBFS rms for a -28 dBFS microphone.  Now the base gain is
#   1.0 and, in Block mode, the finished block is normalised to -3 dBFS peak
#   (at most +40 dB; --normalize 0 = off; reported as block_gain_db).
#   Then R6 peaks at about -6 dBFS per channel and R1 18 dB below it.
#
# Changelog v0.2.0 - Block structure (from v0.1.0):
#   --structure block (default): record Range_s once, then play the whole
#   block Reps times, repetition k starting at Range_s + (k-1) x Interval;
#   the session stops itself after the last one.  New command "check".
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Bolero Delay Machine - engine.  A delay with a fixed form (structures
#   loop / block / delay, see --structure): the same material comes back
#   again and again, each time LOUDER (Crescendo_dB from the first to the
#   last repetition - the opposite of an echo).  The sound itself is not
#   processed: a repetition is the recording, sample for sample.
#
#   The form is imposed; what passes through it is not.  The memory is cut
#   into cells (Cell_s, default 0.5 s).  When a cell reaches a repetition,
#   a SELECTION decides - at that moment, from what the memory holds at that
#   moment - whether it sounds in that repetition:
#     chance        arbitrary: a seeded coin, more likely in later
#                   repetitions (0.40 ... 0.90: the accumulation)
#     rules         predefined principles, one per repetition, judged
#                   against the CURRENT contents of the memory (medians /
#                   percentiles move while the performer plays):
#                   presence, loud, bright, dark, attack, sustain
#     undercurrent  a hidden sub-composition: an ostinato mask (read in
#                   canon, rotated per repetition) AND a rule; which rule a
#                   repetition obeys drifts underground (one swap of the
#                   rule assignment every Undercurrent_period_s)
#     none          the recording passes whole (quiet passages included)
#   With chance / rules / undercurrent, silent cells never sound.
#
# Commands:
#   probe / devices / render / launch / serve / run / cleanup /
#   cleanup-stale / self-test
#   run    = standalone from CMD, no Praat: live microphone, the lanes are
#            drawn as text in the console, Ctrl+C stops.
#              python bolero_delay.py run --interval 10 --selection undercurrent
#   render = offline: WAV in -> stereo WAV out + decisions.tsv + summary
#   launch/serve = continuous engine for Bolero_Delay_Machine.praat
#            (status.txt read by the Praat Demo window, stop.request,
#            praat_alive.txt heartbeat), same protocol as Call & Response.
#
# Algorithm (per output sample t, repetition k = 1..N):
#   D_k  = k x Interval x sr                         (delay)
#        = Range x sr + (k-1) x Interval x sr        (block / loop)
#   p    = t - D_k                                   (read position in the memory)
#   cell = floor(p / cellN); gate_k(cell) = selection(k, cell) in {0,1},
#          smoothed by a 15 ms one-pole (no clicks); "none" = always 1
#   out_L = out_R += gate_k * blockgain(p) * 10^(crescendo_k/20) * x[p]
#   crescendo_k = -Crescendo_dB * (N - k) / (N - 1)
#   then a 50 ms look-ahead limiter (ceiling 0.95; acts only above it).
#   Decisions depend only on cell indices (never on the block size): the
#   statistics a rule uses are taken over the cells that existed when the
#   cell reached the repetition - offline renders are reproducible.
#
# Requires: numpy, scipy, soundfile (+ sounddevice for live / run)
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

T_PROCESS_START = time.perf_counter()
VERSION = "0.10.0"
SESSION_PREFIX = "AudioTools_BD_"
HEARTBEAT_TIMEOUT_S = 20.0
SHIFT_WINDOW_S = 0.06          # margins only (v0.1 uses the phase vocoder)
GATE_RAMP_S = 0.015
LIMIT_CEILING = 0.95
LIMIT_RELEASE_S = 0.5
BASE_GAIN = 1.0                # v0.2.1: was 0.5 (-6 dB) - the repetitions were too quiet
BLOCK_PEAK_DB = -3.0           # v0.2.1: a finished block is normalised to this peak
BLOCK_MAX_GAIN_DB = 30.0
BLOCK_QUIET_DB = -45.0         # (v0.5 per-block peak normalisation - replaced in v0.6)
# v0.6 level balance
NORM_TARGET_DB = -26.0         # material RMS (dBFS) of a repetition at 0 dB after normalisation
NORM_MAX_GAIN_DB = 24.0        # normalisation never boosts more than this ...
NORM_MIN_GAIN_DB = -12.0       # ... nor cuts more than this
NORM_QUIET_DB = -50.0          # a block whose material is quieter does not change the level
NORM_MIN_SHARE = 0.1           # ... nor one with less than 10 % material cells
NORM_UP_DB = 3.0               # the session level follows a louder block by <= 3 dB per block
NORM_DOWN_DB = 1.5             # ... a softer one by <= 1.5 dB (soft passages stay soft)
NORM_PEAK_DB = -1.0            # the loudest repetition ALONE never peaks above this
DENSITY_TAU_S = 0.5            # smoothing of the density compensation
LIVE_LATENCY = 2048          # samples between input and the render clock (live)
LIVE_RESYNC = 8192           # resync the render clock if it drifts further

# v0.4.0: NO processing of the sound.  Every repetition is the recording
# itself (same samples, both channels), only its level differs (crescendo,
# block normalisation, the safety limiter).  No filters, no transposition,
# no saturation, no panning.
READ_GUARD = 4096

RULES = ["presence", "loud", "bright", "dark", "attack", "sustain"]
# undercurrent ostinato (x = open), loosely after the snare figure - not a
# transcription; read in canon: repetition k starts 2 (k-1) steps later
OSTINATO = "x.xxx.x.xxx."


# ============================================================
# small helpers (same conventions as audiotools_call_response.py)
# ============================================================
def clamp(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def fnum(x, nd=3):
    if x is None or (isinstance(x, float) and (math.isnan(x) or math.isinf(x))):
        return "nan"
    return ("%." + str(nd) + "f") % x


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


# ============================================================
# the processor (shared by render, serve and run)
# ============================================================
class Config:
    def __init__(self, a):
        self.range_s = float(a.range)
        self.reps = int(clamp(int(a.reps), 1, 8))
        self.interval_req = float(a.interval)
        self.cell_s = clamp(float(a.cell), 0.1, 4.0)
        self.selection = a.selection
        self.crescendo_db = clamp(float(a.crescendo), -40.0, 40.0)
        self.first_db = clamp(float(getattr(a, "first_db", -4.0)), -40.0, 12.0)
        self.density = clamp(float(getattr(a, "density", 0.75)), 0.0, 1.0)
        self.dry_db = float(a.dry_db)
        self.wet_db = float(a.wet_db)
        self.period_s = max(float(a.period), self.cell_s)
        self.seed = int(a.seed)
        if self.seed <= 0:
            self.seed = int(time.time() * 1000) % 2000000000 + 1
        self.limiter = int(getattr(a, "limiter", 1))
        self.structure = getattr(a, "structure", "block")
        self.normalize = int(getattr(a, "normalize", 1))
        if self.structure in ("block", "loop"):
            # v0.2 block / v0.3 loop: the whole block returns every Interval; layers may
            # overlap (Interval < Range) or leave gaps (Interval > Range)
            self.interval = clamp(self.interval_req, 0.5, 4.0 * self.range_s)
        else:
            # continuous delay.  v0.10: the delays are musical decisions, the
            # memory a technical requirement - Interval_s is no longer reduced
            # to Range_s / Repetitions; the memory is allocated for the
            # longest delay (see memory_errors).  Only the 0.5 s floor stays.
            self.interval = max(0.5, self.interval_req)
        self.interval_clamped = abs(self.interval - self.interval_req) > 1e-9
        # ---- v0.8 compositional process / routing / saving ----
        g = lambda name, d: getattr(a, name, d)                     # noqa: E731
        self.process = str(g("process", "standard"))
        self.retention = clamp(float(g("retention", 30.0)), 0.0, 100.0) / 100.0
        self.forget_rate = clamp(float(g("forget_rate", 1.0)), 0.1, 10.0)
        self.trajectory = str(g("trajectory", "converge"))
        self.target = float(g("target", 2.0))
        self.transition = max(1.0, float(g("transition", 300.0)))
        self.resp_strategy = str(g("resp_strategy", "silence"))
        self.resp_threshold = float(g("resp_threshold", -45.0))
        self.max_wait = clamp(float(g("max_wait", 8.0)), 0.5, 120.0)
        self.routing = str(g("routing", "stereo"))
        self.save_mode = str(g("save_mode", "off"))
        self.save_dir = str(g("save_dir", "") or "")
        self.nch = self.reps if self.routing == "discrete" else 2
        # ---- v0.9 temporal organisation: repetition-onset quantization ----
        self.quant = str(g("quant", "off"))
        self.grid = float(g("grid", 0.5))
        self.grid_ratio = float(g("grid_ratio", 1.3))
        self.custom_grids = str(g("custom_grids", "") or "")
        self.grid_phase = str(g("grid_phase", "aligned"))
        self.quant_dir = str(g("quant_dir", "forward"))
        self.q_traj = str(g("q_traj", "static"))
        self.q_raw = (float(g("q_start", 65.0)), float(g("q_target", 100.0)))
        self.q_start = clamp(self.q_raw[0], 0.0, 100.0) / 100.0
        self.q_target = clamp(self.q_raw[1], 0.0, 100.0) / 100.0
        self.q_transition = max(1.0, float(g("q_transition", 300.0)))
        # ---- v0.9 offline composition (render only; live ignores these) ----
        self.out_mode = str(g("out_mode", "natural"))
        self.target_out = float(g("target_out", 0.0))
        self.fixed_overrun = str(g("fixed_overrun", "ask"))
        self.proc_timing = str(g("process_timing", "source"))
        self.proc_pct = float(g("process_pct", 100.0))
        self.trim_lead = int(g("trim_lead", 1))
        self.trim_trail = int(g("trim_trail", 1))
        # ---- v0.9 temporal articulation (live and offline) ----
        # Event_release_ms: how a return that is cut ends (10 ms = the v0.8
        # anti-click edge).  Cell_release_ms: how a sounding cell stops when
        # the next one is held back / forgotten (15 ms = the v0.8 gate).
        self.event_release = float(g("event_release_ms", 1000.0 * EDGE_S)) / 1000.0
        self.cell_release = float(g("cell_release_ms", 1000.0 * GATE_RAMP_S)) / 1000.0
        # ---- v0.10 continuous-delay architecture ----
        self.cd_arch = str(g("cd_arch", "classic"))
        self.delay_dist = str(g("delay_dist", "equal"))
        self.delay_base = float(g("delay_base", 10.0))
        self.delay_ratio = float(g("delay_ratio", 2.0))
        self.delay_gap = float(g("delay_gap", 15.0))
        self.delay_gap_step = float(g("delay_gap_step", 5.0))
        self.delay_list = str(g("delay_list", "") or "")
        self.delay_rmin = float(g("delay_rand_min", 5.0))
        self.delay_rmax = float(g("delay_rand_max", 120.0))
        self.dyn_mode = str(g("dyn_mode", "off"))
        self.dyn_shape = str(g("dyn_shape", "crescendo"))
        self.dyn_shapes = str(g("dyn_shapes", "") or "")
        self.dyn_start_db = float(g("dyn_start_db", 0.0))
        self.dyn_target_db = float(g("dyn_target_db", -30.0))
        self.dyn_starts = str(g("dyn_starts", "") or "")
        self.dyn_targets = str(g("dyn_targets", "") or "")
        self.dyn_t0 = float(g("dyn_t0", 0.0))
        self.dyn_dur = float(g("dyn_dur", 100.0))
        self.dyn_t0s = str(g("dyn_t0s", "") or "")
        self.dyn_durs = str(g("dyn_durs", "") or "")
        self.dyn_peak = float(g("dyn_peak", 50.0))
        self.dyn_peaks = str(g("dyn_peaks", "") or "")
        self.dyn_groups = str(g("dyn_groups", "") or "")
        self.sp_mode = str(g("sp_mode", "fixed"))
        self.sp_shape = str(g("sp_shape", "smooth"))
        self.sp_shapes = str(g("sp_shapes", "") or "")
        self.sp_starts = str(g("sp_starts", "") or "")
        self.sp_targets = str(g("sp_targets", "") or "")
        self.sp_t0 = float(g("sp_t0", 0.0))
        self.sp_dur = float(g("sp_dur", 100.0))
        self.sp_t0s = str(g("sp_t0s", "") or "")
        self.sp_durs = str(g("sp_durs", "") or "")
        self.life_mode = str(g("life_mode", "off"))
        self.life_in_first = float(g("life_in_first", 0.0))
        self.life_in_step = float(g("life_in_step", 10.0))
        self.life_in_fade = float(g("life_in_fade", 5.0))
        self.life_out_first = float(g("life_out_first", 50.0))
        self.life_out_step = float(g("life_out_step", 10.0))
        self.life_out_fade = float(g("life_out_fade", 10.0))
        self.life_entry = str(g("life_entry", "") or "")
        self.life_entry_fade = str(g("life_entry_fade", "") or "")
        self.life_exit = str(g("life_exit", "") or "")
        self.life_exit_fade = str(g("life_exit_fade", "") or "")
        self.formal_ref = str(g("formal_ref", "memory"))
        self.live_source_s = float(g("live_source_s", 600.0))
        self.session_min = float(g("session_minutes", 0.0) or 0.0)
        self.delay_error = ""
        self.delays = self._make_delays() if self.structure == "delay" else []
        self.formal = None               # set by prepare_formal (Process Counterpoint)
        self.layers = None
        # the transitions as the user gave them; the offline planner may
        # replace self.transition / self.q_transition by effective values
        self.transition_abs = self.transition
        self.q_transition_abs = self.q_transition
        self.interval_user, self.target_user = self.interval, self.target
        self.grid_error = ""
        self.grids, self.phases = self._make_grids()

    # ---------------- v0.10 delays ----------------
    def _make_delays(self):
        """the fixed delay of every repetition layer (seconds, layer order).
        Classic, and the Equal distribution: D_k = k x Interval_s.
        Geometric: D_k = base x ratio^(k-1).  Fibonacci: D_k = base x F(k+1)
        with F = 1, 1, 2, 3, 5, 8 ... (base x 1, 2, 3, 5, 8 ...).
        Expanding: D_1 = base, D_k = D_(k-1) + gap + (k-2) x step.
        Contracting: D_1 = base, D_k = D_(k-1) + gap - (k-2) x step (every
        gap must stay > 0).  Seeded Random: D_k = min + u_k (max - min), u_k
        from the seed (rng [seed, 31337, k]), rounded to 1 ms, NOT sorted.
        Custom: exactly one value per repetition, order kept (not sorted)."""
        R = self.reps
        dist = "equal" if self.cd_arch == "classic" else self.delay_dist
        if dist == "equal":
            return [k * self.interval for k in range(1, R + 1)]
        if dist == "geometric":
            return [self.delay_base * self.delay_ratio ** (k - 1) for k in range(1, R + 1)]
        if dist == "fibonacci":
            F = [1, 1]
            while len(F) < R + 2:
                F.append(F[-1] + F[-2])
            return [self.delay_base * F[k] for k in range(1, R + 1)]
        if dist in ("expanding", "contracting"):
            D, sgn = [self.delay_base], (1.0 if dist == "expanding" else -1.0)
            for k in range(2, R + 1):
                gap = self.delay_gap + sgn * (k - 2) * self.delay_gap_step
                if gap <= 0:
                    self.delay_error = ("Contracting Intervals: the gap before R%d would be %.3f s "
                                        "(gap %.3f s - %d x step %.3f s); every gap must stay "
                                        "positive" % (k, gap, self.delay_gap, k - 2,
                                                      self.delay_gap_step))
                    return []
                D.append(D[-1] + gap)
            return D
        if dist == "random":
            import numpy as np
            return [round(self.delay_rmin + float(np.random.default_rng([self.seed, 31337, k])
                                                  .random()) * (self.delay_rmax - self.delay_rmin), 3)
                    for k in range(1, R + 1)]
        if dist == "custom":
            vals, err = parse_list(self.delay_list, R, "Custom_delays_s")
            if err:
                self.delay_error = err
                return []
            return vals
        self.delay_error = "unknown delay distribution '%s'" % dist
        return []

    def cd_errors(self):
        """v0.10: the continuous-delay architecture - refused with a reason,
        never replaced silently"""
        e = []
        if self.cd_arch not in CD_ARCHS:
            return ["unknown continuous-delay architecture '%s'" % self.cd_arch]
        if self.structure != "delay":
            if self.cd_arch != "classic":
                e.append("Continuous_delay_architecture applies to Structure = Continuous delay "
                         "only (here %s)" % self.structure)
            return e
        if self.delay_error:
            return [self.delay_error]
        if self.cd_arch != "classic":
            if self.delay_dist not in DELAY_DISTS:
                e.append("unknown delay distribution '%s'" % self.delay_dist)
            name = "Independent Delays" if self.cd_arch == "independent" else "Process Counterpoint"
            bad = []
            if self.process != "standard":
                bad.append("Compositional process %s -> Standard" % self.process)
            if self.selection != "none":
                bad.append("Selection %s -> No selection" % self.selection)
            if self.quant != "off":
                bad.append("Quantization %s -> Off" % self.quant)
            if bad:
                e.append(name + " reads complete continuous streams: it needs Standard process, "
                         "No selection and Quantization Off (" + "; ".join(bad) + ")")
            if self.cd_arch == "independent" and (self.dyn_mode != "off" or self.sp_mode != "fixed"
                                                  or self.life_mode != "off"):
                e.append("Independent Delays has no dynamic, spatial or lifecycle trajectories - "
                         "choose Process Counterpoint for those (or set them Off / Fixed)")
        for k, d in enumerate(self.delays, 1):
            if not d >= DELAY_MIN_S - 1e-9:
                e.append("the delay of R%d is %.3f s; the shortest delay is %.1f s"
                         % (k, d, DELAY_MIN_S))
                break
        if self.cd_arch == "counterpoint":
            for nm, v, ok in (("dynamic", self.dyn_mode, DYN_MODES),
                              ("spatial", self.sp_mode, SP_MODES),
                              ("lifecycle", self.life_mode, LIFE_MODES),
                              ("formal time reference", self.formal_ref, FORMAL_REFS)):
                if v not in ok:
                    e.append("unknown %s mode '%s'" % (nm, v))
        return e

    # ---------------- v0.9 grids ----------------
    def _make_grids(self):
        """the grid interval and phase of every repetition layer (seconds),
        fixed for the whole session (a stable grid)"""
        R = self.reps
        if self.quant == "shared":
            G = [self.grid] * R
        elif self.quant == "independent":
            G = [self.grid * self.grid_ratio ** (k - 1) for k in range(1, R + 1)]
        elif self.quant == "custom":
            txt = self.custom_grids.replace(",", " ").replace(";", " ").split()
            vals = []
            for w in txt:
                try:
                    vals.append(float(w))
                except ValueError:
                    self.grid_error = "Custom_grid_intervals: '%s' is not a number" % w
                    return [], []
            if len(vals) != R:
                # never substituted or repeated silently
                self.grid_error = ("Custom_grid_intervals: %d value(s) given for %d repetitions - "
                                   "give exactly one interval per repetition" % (len(vals), R))
                return [], []
            G = vals
        else:
            return [], []
        if self.grid_phase == "distributed":
            P = [G[k] * k / float(R) for k in range(R)]
        elif self.grid_phase == "seeded":
            import numpy as np
            P = [G[k] * float(np.random.default_rng([self.seed, 9091, k + 1]).random())
                 for k in range(R)]
        else:
            P = [0.0] * R
        return G, P

    def q_strength(self, t_s, k):
        """v0.9 quantization strength (0..1) of repetition k for an event
        whose NOMINAL onset is t_s seconds after START.  Raised-cosine paths
        as in Temporal Convergence, on their own transition duration."""
        if self.quant == "off":
            return 0.0
        a, b = self.q_start, self.q_target
        if self.q_traj == "static":
            return a
        u = clamp(t_s / self.q_transition, 0.0, 1.0)
        if self.q_traj == "arch":
            u = 2.0 * u if u <= 0.5 else 2.0 - 2.0 * u
        w = 0.5 - 0.5 * math.cos(math.pi * u)
        if self.q_traj == "competing" and k % 2 == 0:
            return b + (a - b) * w           # R2, R4, R6: the opposite direction
        return a + (b - a) * w

    def errors(self):
        """v0.8: combinations that are rejected explicitly (never changed
        silently)"""
        e = []
        if self.process not in PROCESSES:
            e.append("unknown process '%s'" % self.process)
        if self.routing not in ("stereo", "discrete"):
            e.append("unknown routing '%s'" % self.routing)
        if self.save_mode not in SAVE_MODES:
            e.append("unknown save mode '%s'" % self.save_mode)
        if self.process in ("temporal", "responsive") and self.structure == "delay":
            e.append("%s needs Loop or Block: in the continuous delay the repetitions read "
                     "one running memory, so moving them would mean changing the read "
                     "speed (time stretching) - not done" %
                     ("Temporal Convergence" if self.process == "temporal" else
                      "Responsive Memory"))
        if self.process == "temporal":
            if self.trajectory not in ("converge", "diverge", "arch"):
                e.append("unknown temporal trajectory '%s'" % self.trajectory)
            if not (TARGET_MIN_S <= self.target <= 4.0 * self.range_s):
                e.append("Target_interval_s must lie between %.1f s and 4 x Range_s"
                         % TARGET_MIN_S)
            elif self.trajectory in ("converge", "arch") and not self.target < self.interval:
                e.append("Converge%s: Target_interval_s (%.2f s) must be SHORTER than "
                         "Interval_s (%.2f s)" % (" - Diverge" if self.trajectory == "arch"
                                                  else "", self.target, self.interval))
            elif self.trajectory == "diverge" and not self.target > self.interval:
                e.append("Diverge: Target_interval_s (%.2f s) must be LONGER than Interval_s "
                         "(%.2f s)" % (self.target, self.interval))
        if self.process == "responsive" and self.resp_strategy not in ("silence", "onset"):
            e.append("unknown response strategy '%s'" % self.resp_strategy)
        e += self.quant_errors()
        e += self.offline_errors()
        e += self.cd_errors()
        if not (EDGE_S - 1e-9 <= self.event_release <= RELEASE_MAX_S + 1e-9):
            e.append("Event_release_ms must lie between %.0f and %.0f ms (%.0f ms = the anti-click "
                     "edge)" % (1000 * EDGE_S, 1000 * RELEASE_MAX_S, 1000 * EDGE_S))
        if not (GATE_RAMP_S - 1e-9 <= self.cell_release <= RELEASE_MAX_S + 1e-9):
            e.append("Cell_release_ms must lie between %.0f and %.0f ms (%.0f ms = the existing "
                     "gate)" % (1000 * GATE_RAMP_S, 1000 * RELEASE_MAX_S, 1000 * GATE_RAMP_S))
        return e

    def quant_errors(self):
        """v0.9: the temporal organisation layer - unsupported or incomplete
        settings are refused with a reason, never replaced silently"""
        e = []
        if self.quant not in QUANT_MODES:
            return ["unknown quantization mode '%s'" % self.quant]
        if self.quant == "off":
            return e
        if self.structure == "delay":
            e.append("Quantization needs Structure Loop or Block: the continuous delay reads one "
                     "running memory at fixed distances, so moving a repetition's onset would "
                     "mean jumping the read position or changing the read speed - not done")
        if self.grid_phase not in GRID_PHASES:
            e.append("unknown grid phase '%s'" % self.grid_phase)
        if self.quant_dir not in QUANT_DIRS:
            e.append("unknown quantization direction '%s'" % self.quant_dir)
        if self.q_traj not in QUANT_TRAJ:
            e.append("unknown quantization trajectory '%s'" % self.q_traj)
        if self.quant == "shared" and self.grid_phase != "aligned":
            e.append("Shared Grid means ONE grid for every repetition, so its layers cannot have "
                     "different phases (%s).  For equal intervals with different phases use "
                     "Independent Grids with Grid_ratio 1.0" % self.grid_phase.capitalize())
        if self.quant == "independent" and not (GRID_RATIO_MIN <= self.grid_ratio <= GRID_RATIO_MAX):
            e.append("Grid_ratio must lie between %.2f and %.1f" % (GRID_RATIO_MIN, GRID_RATIO_MAX))
        if self.grid_error:
            e.append(self.grid_error)
        elif self.grids and not all(GRID_MIN_S <= G <= GRID_MAX_S for G in self.grids):
            e.append("every grid interval must lie between %.2f s and %.0f s (here %s s)"
                     % (GRID_MIN_S, GRID_MAX_S, ", ".join("%.3f" % G for G in self.grids)))
        a, b = 100 * self.q_start, 100 * self.q_target
        if not all(0.0 <= v <= 100.0 for v in self.q_raw):
            e.append("quantization strengths are percentages 0 ... 100 (given %g / %g)" % self.q_raw)
        if self.q_traj == "crystallize" and not b > a:
            e.append("Crystallization moves towards stronger quantization: Target_strength "
                     "(%.0f %%) must be HIGHER than Start_strength (%.0f %%)" % (b, a))
        elif self.q_traj == "dissolve" and not b < a:
            e.append("Dissolution moves towards free time: Target_strength (%.0f %%) must be "
                     "LOWER than Start_strength (%.0f %%)" % (b, a))
        elif self.q_traj in ("arch", "competing") and a == b:
            e.append("%s needs Target_strength different from Start_strength (both %.0f %%)"
                     % ("Arch" if self.q_traj == "arch" else "Competing Trajectories", a))
        return e

    def offline_errors(self):
        e = []
        if self.out_mode not in OUT_MODES:
            e.append("unknown output duration mode '%s'" % self.out_mode)
        if self.out_mode in ("fit", "fixed") and not self.target_out > 0:
            e.append("%s needs Target_output_duration_s > 0" %
                     ("Fit to Target Duration" if self.out_mode == "fit" else "Fixed Duration"))
        if self.fixed_overrun not in ("ask", "complete", "truncate"):
            e.append("unknown fixed-duration choice '%s'" % self.fixed_overrun)
        if self.proc_timing not in PROC_TIMINGS:
            e.append("unknown process timing '%s'" % self.proc_timing)
        if not (1.0 <= self.proc_pct <= 1000.0):
            e.append("Process_duration_percent must lie between 1 and 1000")
        return e

    def grid_samples(self, sr):
        return [G * sr for G in self.grids], [P * sr for P in self.phases]

    def interval_at(self, t_s):
        """v0.8 Temporal Convergence: the spacing between successive
        repetitions at session time t_s (seconds after START).  A raised-
        cosine path from Interval_s to Target_interval_s over
        Transition_duration_s (arch: there and back), then held."""
        if self.process != "temporal":
            return self.interval
        u = clamp(t_s / self.transition, 0.0, 1.0)
        if self.trajectory == "arch":
            u = 2.0 * u if u <= 0.5 else 2.0 - 2.0 * u
        w = 0.5 - 0.5 * math.cos(math.pi * u)
        return self.interval + (self.target - self.interval) * w

    def max_spacing(self):
        if self.process == "temporal":
            return max(self.interval, self.target)
        return self.interval


# ============================================================
# v0.5.0: copied verbatim from audiotools_call_response.py v0.4.14
#   raised_cosine, Ring, the v0.4.13 adaptive envelope gate (constants +
#   class EchoGate without its phrase verdict), calibration_burst
# ============================================================
def raised_cosine(n, rising=True):
    import numpy as np
    if n <= 0:
        return np.zeros(0, np.float32)
    w = 0.5 - 0.5 * np.cos(np.pi * (np.arange(n) + 0.5) / n)
    return (w if rising else w[::-1]).astype(np.float32)


# ======================= v0.10 continuous process counterpoint =======================
def parse_list(text, n, name, kind=float, allow_empty=False):
    """one value per repetition; returns (values, error).  Empty -> ([], '')
    when allow_empty (the shared value is used), else an error."""
    t = str(text or "").replace(";", ",")
    if kind is not str:
        t = t.replace(" ", ",")         # (numbers may be separated by spaces too)
    items = [w for w in t.split(",") if w.strip() != ""]
    if not items:
        return ([], "") if allow_empty else ([], "%s: no values given" % name)
    if len(items) != n:
        return [], ("%s: exactly one value per repetition is needed (%d given, %d repetitions)"
                    % (name, len(items), n))
    out = []
    for w in items:
        try:
            out.append(kind(w.strip()))
        except ValueError:
            return [], "%s: '%s' is not a valid value" % (name, w.strip())
    if kind is float:
        import math
        if any(not math.isfinite(v) for v in out):
            return [], "%s: values must be finite" % name
    return out, ""


def _rc(u):
    """raised cosine 0 -> 1 on u in [0, 1] (clipped)"""
    import numpy as np
    u = np.clip(u, 0.0, 1.0)
    return 0.5 - 0.5 * np.cos(np.pi * u)


def shape_curve(shape, u, peak=0.5):
    """the normalised path f(u) in [0, 1] of a dynamic / spatial shape,
    u = progress in [0, 1] (the caller holds the end values outside the
    window).  0 = the 'low' end, 1 = the 'high' end (see dyn_db)."""
    import numpy as np
    u = np.clip(np.asarray(u, dtype=np.float64), 0.0, 1.0)
    p = min(max(float(peak), 0.01), 0.99)
    if shape in ("constant", "fixed"):
        return np.zeros_like(u)
    if shape in ("crescendo", "decrescendo", "linear_up"):
        return _rc(u)
    if shape == "linear":
        return u.copy()
    if shape in ("smooth",):
        return _rc(u)
    if shape in ("arch", "inverse_arch"):
        return np.where(u <= p, _rc(u / p), _rc((1.0 - u) / (1.0 - p)))
    if shape in ("delayed_crescendo", "delayed_decrescendo"):
        return np.where(u <= p, 0.0, _rc((u - p) / (1.0 - p)))
    if shape == "double_arch":
        a = np.where(u <= 0.25, _rc(u / 0.25), _rc((0.5 - u) / 0.25))
        b = np.where(u <= 0.75, _rc((u - 0.5) / 0.25), _rc((1.0 - u) / 0.25))
        return np.where(u <= 0.5, a, b)
    raise ValueError("unknown shape " + str(shape))


def dyn_db(shape, start_db, target_db, tf, t0, dur, peak):
    """dynamic level (dB) at formal times tf (s).  Level-pair semantics: the
    shape decides the direction between the two levels -
    lo = min(start, target), hi = max(start, target):
      constant              start level throughout
      crescendo             lo -> hi             decrescendo          hi -> lo
      arch                  lo -> hi (peak) -> lo
      inverse arch          hi -> lo (trough) -> hi
      delayed crescendo     lo held until peak position, then lo -> hi
      delayed decrescendo   hi held until peak position, then hi -> lo
      double arch           lo -> hi -> lo -> hi -> lo (two arches, halves)
    raised-cosine segments; before t0 / after t0 + dur the end values hold."""
    import numpy as np
    tf = np.asarray(tf, dtype=np.float64)
    if shape == "constant":
        return np.full(tf.shape, float(start_db))
    lo, hi = min(start_db, target_db), max(start_db, target_db)
    u = (tf - t0) / max(dur, 1e-9)
    f = shape_curve(shape, u, peak)
    if shape in ("decrescendo", "inverse_arch", "delayed_decrescendo"):
        return hi - (hi - lo) * f
    return lo + (hi - lo) * f


def pan_pos(shape, start, target, tf, t0, dur):
    """spatial position in [-1, 1] at formal times tf: fixed = start; linear /
    smooth move start -> target; arch goes start -> target -> start;
    inverse arch goes target -> start -> target.  End values hold."""
    import numpy as np
    tf = np.asarray(tf, dtype=np.float64)
    if shape == "fixed":
        return np.full(tf.shape, float(start))
    u = (tf - t0) / max(dur, 1e-9)
    if shape == "inverse_arch":
        return target + (start - target) * shape_curve("arch", u)
    f = shape_curve(shape, u)
    return np.clip(start + (target - start) * f, -1.0, 1.0)


def life_gain(L, tf):
    """structural lifecycle envelope (0..1) of one layer at formal times tf:
    raised-cosine fade-in starting at entry, raised-cosine fade-out starting
    at exit.  entry None = present from the start, exit None = never leaves."""
    import numpy as np
    tf = np.asarray(tf, dtype=np.float64)
    g = np.ones(tf.shape)
    if L.get("entry") is not None:
        g = g * _rc((tf - L["entry"]) / max(L["entry_fade"], 1e-9))
    if L.get("exit") is not None:
        g = g * (1.0 - _rc((tf - L["exit"]) / max(L["exit_fade"], 1e-9)))
    return g


def _alt_spread(R, spread=1.0):
    """default positions -1 .. +1 across the layers (the classic spread)"""
    return [(-1.0 + 2.0 * (k - 1) / (R - 1)) * spread if R > 1 else 0.0 for k in range(1, R + 1)]


def formal_window(cfg, source_s=None, live=False):
    """(origin_s, length_s, label) of the formal clock in delay-processor
    time (t = 0 is the first input sample / START).  Errors as a string."""
    D = cfg.delays
    Dmin, Dmax = min(D), max(D)
    ref = cfg.formal_ref
    if ref == "absolute":
        return 0.0, None, "Absolute seconds (from the first source sample / START)", ""
    if ref == "session":
        if not live:
            return 0.0, None, "", ("Relative to Planned Session is a live reference; offline use "
                                   "Relative to Memory Span, Source or Planned Output")
        if not cfg.session_min > 0:
            return 0.0, None, "", ("Relative to Planned Session needs Session_minutes > 0")
        return 0.0, 60.0 * cfg.session_min, "Planned session %.1f min" % cfg.session_min, ""
    if live and ref in ("source", "output"):
        return 0.0, None, "", ("Relative to %s is not available live: the source length is unknown "
                               "before STOP.  Choose Absolute Seconds, Relative to Planned Session, "
                               "or Relative to Memory Span with an explicit prospective duration"
                               % ("Source" if ref == "source" else "Planned Output"))
    T = float(cfg.live_source_s) if live else float(source_s)
    if live and not T > 0:
        return 0.0, None, "", "the prospective live duration must be > 0 s"
    if ref == "source":
        return 0.0, T, "Source %.2f s" % T, ""
    if ref == "output":
        return 0.0, T + Dmax, "Planned output %.2f s (before trimming)" % (T + Dmax), ""
    # memory span: first delayed sample .. natural end of the last delayed stream
    lab = ("Memory span %.2f .. %.2f s" % (Dmin, T + Dmax) if not live else
           "Memory span (live planning reference, prospective input %.1f s): %.2f .. %.2f s"
           % (T, Dmin, T + Dmax))
    return Dmin, T + Dmax - Dmin, lab, ""


def prepare_formal(cfg, sr, source_s=None, live=False):
    """v0.10: resolve every per-layer trajectory into seconds of processor
    time.  Sets cfg.layers (one dict per layer) and cfg.formal; returns a
    list of errors (nothing is replaced silently)."""
    cfg.layers, cfg.formal = None, None
    if cfg.structure != "delay" or cfg.cd_arch == "classic" or not cfg.delays:
        return []
    R, e = cfg.reps, []
    if cfg.cd_arch == "independent":
        cfg.layers = [dict(k=k, D=cfg.delays[k - 1], dyn=None, sp=None, life=None)
                      for k in range(1, R + 1)]
        return []
    org, length, lab, err = formal_window(cfg, source_s, live)
    if err:
        return [err]
    pct = cfg.formal_ref != "absolute"
    if pct and not (length and length > 0):
        return ["the formal reference has no length"]
    unit = "%" if pct else "s"

    def tm(v):          # formal value -> processor seconds
        return org + (v / 100.0 * length if pct else v)

    def dur(v):
        return v / 100.0 * length if pct else v

    def lst(text, name, kind=float):
        vals, er = parse_list(text, R, name, kind, allow_empty=True)
        if er:
            e.append(er)
        return vals

    L = [dict(k=k, D=cfg.delays[k - 1], dyn=None, sp=None, life=None) for k in range(1, R + 1)]
    # ---------------- dynamic ----------------
    dm = cfg.dyn_mode
    if dm != "off":
        shapes = [cfg.dyn_shape] * R
        if dm in ("independent", "custom"):
            sh = lst(cfg.dyn_shapes, "Dynamic shapes", str)
            if sh:
                shapes = [w.strip().lower().replace(" ", "_") for w in sh]
            elif dm == "independent":
                e.append("Independent dynamics: one shape per layer is needed (Dynamic shapes)")
        starts = [cfg.dyn_start_db] * R
        targets = [cfg.dyn_target_db] * R
        t0s = [cfg.dyn_t0] * R
        durs = [cfg.dyn_dur] * R
        peaks = [cfg.dyn_peak] * R
        if dm == "custom":
            starts = lst(cfg.dyn_starts, "Start levels dB") or starts
            targets = lst(cfg.dyn_targets, "Target levels dB") or targets
            t0s = lst(cfg.dyn_t0s, "Dynamic start times") or t0s
            durs = lst(cfg.dyn_durs, "Dynamic durations") or durs
            peaks = lst(cfg.dyn_peaks, "Peak positions %") or peaks
        groups = ["A" if k % 2 == 1 else "B" for k in range(1, R + 1)]
        if dm == "competing":
            g = lst(cfg.dyn_groups, "Competing groups", str)
            if g:
                groups = [w.strip().upper() for w in g]
                if any(w not in ("A", "B") for w in groups):
                    e.append("Competing groups: use A or B for every layer")
        mirror = {"crescendo": "decrescendo", "decrescendo": "crescendo", "arch": "inverse_arch",
                  "inverse_arch": "arch", "delayed_crescendo": "delayed_decrescendo",
                  "delayed_decrescendo": "delayed_crescendo", "double_arch": "double_arch",
                  "constant": "constant"}
        for i in range(R):
            sh = shapes[i]
            if dm == "competing" and groups[i] == "B":
                sh = mirror.get(sh, sh)
            if sh not in DYN_SHAPES:
                e.append("R%d: unknown dynamic shape '%s'" % (i + 1, sh))
                continue
            for nm, v in (("start", starts[i]), ("target", targets[i])):
                if not DYN_DB_MIN <= v <= DYN_DB_MAX:
                    e.append("R%d: dynamic %s level %.1f dB is outside %.0f .. +%.0f dB"
                             % (i + 1, nm, v, DYN_DB_MIN, DYN_DB_MAX))
            if not durs[i] > 0:
                e.append("R%d: the dynamic duration must be > 0" % (i + 1))
            if not 1.0 <= peaks[i] <= 99.0:
                e.append("R%d: Peak_position_percent must be 1 .. 99" % (i + 1))
            L[i]["dyn"] = dict(shape=sh, start_db=starts[i], target_db=targets[i],
                               t0=tm(t0s[i]), dur=dur(durs[i]), peak=peaks[i] / 100.0,
                               group=groups[i] if dm == "competing" else "",
                               f_t0=t0s[i], f_dur=durs[i])
    # ---------------- spatial ----------------
    sm = cfg.sp_mode
    if sm != "fixed":
        spread = _alt_spread(R)
        shapes = [cfg.sp_shape] * R
        sl = lst(cfg.sp_shapes, "Spatial shapes", str)
        if sl:
            shapes = [w.strip().lower().replace(" ", "_") for w in sl]
        st_l = lst(cfg.sp_starts, "Start positions")
        tg_l = lst(cfg.sp_targets, "Target positions")
        if sm == "convergence":
            st, tg = st_l or spread, tg_l or [0.0] * R
        elif sm == "divergence":
            st, tg = st_l or [0.0] * R, tg_l or spread
        elif sm == "opposing":
            st = st_l or [(-1.0 if k % 2 == 1 else 1.0) * (1.0 - 0.5 * ((k - 1) // 2) / max(1, (R - 1) // 2))
                          for k in range(1, R + 1)]
            tg = tg_l or [-v for v in st]
        elif sm == "exchange":
            st = st_l or spread
            tg = list(st)
            for i in range(0, R - 1, 2):
                tg[i], tg[i + 1] = st[i + 1], st[i]
            if tg_l:
                tg = tg_l
        else:   # independent / custom
            st, tg = st_l, tg_l
            if not st or not tg:
                e.append("%s spatial paths need start and target positions for every layer"
                         % ("Independent" if sm == "independent" else "Custom"))
                st, tg = st or spread, tg or spread
        t0s, durs = [cfg.sp_t0] * R, [cfg.sp_dur] * R
        if sm == "custom":
            t0s = lst(cfg.sp_t0s, "Spatial start times") or t0s
            durs = lst(cfg.sp_durs, "Spatial durations") or durs
        for i in range(R):
            if shapes[i] not in SP_SHAPES:
                e.append("R%d: unknown spatial shape '%s'" % (i + 1, shapes[i]))
                continue
            if not (-1.0 <= st[i] <= 1.0 and -1.0 <= tg[i] <= 1.0):
                e.append("R%d: positions must lie in -1 .. +1" % (i + 1))
            if not durs[i] > 0:
                e.append("R%d: the spatial duration must be > 0" % (i + 1))
            L[i]["sp"] = dict(shape=shapes[i], start=st[i], target=tg[i], t0=tm(t0s[i]),
                              dur=dur(durs[i]), f_t0=t0s[i], f_dur=durs[i])
    # ---------------- lifecycle ----------------
    lm = cfg.life_mode
    if lm != "off":
        ent = [None] * R
        efd = [cfg.life_in_fade] * R
        ext = [None] * R
        xfd = [cfg.life_out_fade] * R
        if lm in ("emergence", "both"):
            ent = [cfg.life_in_first + (k - 1) * cfg.life_in_step for k in range(1, R + 1)]
        if lm in ("dissolution", "both"):
            ext = [cfg.life_out_first + (k - 1) * cfg.life_out_step for k in range(1, R + 1)]
        if lm == "custom":
            a = lst(cfg.life_entry, "Entry times")
            b = lst(cfg.life_entry_fade, "Entry fades")
            c = lst(cfg.life_exit, "Exit times")
            d = lst(cfg.life_exit_fade, "Exit fades")
            if not a and not c:
                e.append("Custom lifecycle: give entry times and / or exit times")
            # a negative value in a custom list = no entry / no exit for that layer
            ent = [None if v < 0 else v for v in a] if a else ent
            ext = [None if v < 0 else v for v in c] if c else ext
            efd = b or efd
            xfd = d or xfd
        for i in range(R):
            lf = dict(entry=None, entry_fade=0.0, exit=None, exit_fade=0.0,
                      f_entry=ent[i], f_entry_fade=efd[i], f_exit=ext[i], f_exit_fade=xfd[i])
            if ent[i] is not None:
                lf["entry"], lf["entry_fade"] = tm(ent[i]), dur(efd[i])
                if lf["entry_fade"] < LIFE_FADE_MIN_S:
                    e.append("R%d: the entry fade is %.3f s; at least %.2f s"
                             % (i + 1, lf["entry_fade"], LIFE_FADE_MIN_S))
            if ext[i] is not None:
                lf["exit"], lf["exit_fade"] = tm(ext[i]), dur(xfd[i])
                if lf["exit_fade"] < LIFE_FADE_MIN_S:
                    e.append("R%d: the exit fade is %.3f s; at least %.2f s"
                             % (i + 1, lf["exit_fade"], LIFE_FADE_MIN_S))
                if pct and ext[i] + xfd[i] > 100.0 + 1e-9:
                    e.append("R%d: exit %.1f %s + fade %.1f %s ends after 100 %%"
                             % (i + 1, ext[i], unit, xfd[i], unit))
            if lf["entry"] is not None and lf["exit"] is not None and \
                    lf["entry"] + lf["entry_fade"] > lf["exit"] + 1e-9:
                e.append("R%d: the entry (%.2f + fade %.2f) must be complete before the exit (%.2f)"
                         % (i + 1, ent[i], efd[i], ext[i]))
            if lf["entry"] is not None or lf["exit"] is not None:
                L[i]["life"] = lf
    cfg.layers = L
    cfg.formal = dict(origin=org, length=length, label=lab, pct=pct, ref=cfg.formal_ref,
                      live=live)
    return e


def memory_report(cfg, sr):
    """(required_s, mb, error) of the ring buffer for the continuous delay"""
    if cfg.structure != "delay" or not cfg.delays:
        return 0.0, 0.0, ""
    req = max(cfg.delays)
    mb = (req + MEM_GUARD_S) * sr * 4.0 / 1e6
    if mb > MEM_MAX_MB:
        return req, mb, ("the longest delay (%.2f s) needs %.0f MB of memory at %d Hz; the limit is "
                         "%.0f MB - the delays are not shortened: reduce the longest delay"
                         % (req, mb, sr, MEM_MAX_MB))
    return req, mb, ""


class Ring:
    """Mono float32 history with the wall-clock time of its newest sample.
    segment(t_end, dur) returns the samples that ended at wall time t_end;
    samples outside the history come back as zeros (= silence)."""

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
# v0.5.0 LEAKAGE PROTECTION OF THE RECORDING
#   The gate above is the Call & Response v0.4.13 EchoGate, copied as it is
#   (its phrase verdict is not needed here).  In Call & Response it decides
#   whether a PHRASE begins; here the memory records all the time, so the
#   same gate decides, every 10 ms frame, whether the microphone hears only
#   the loudspeakers.  Such a frame is recorded PROTECT_ATT_DB lower, so the
#   repetitions are not recorded again into the loop (they would pile up
#   block after block).  When the performer adds energy the playback does
#   not explain (the residual stands above the leakage + residual floor for
#   PROTECT_CONFIRM frames), the recording is open - also while the
#   repetitions sound (double-talk): the performer is never cut, and what
#   the speakers add under the performer is recorded with it (no echo
#   cancellation - the audio is not filtered, only its level is switched).
#   The recording is held back PROTECT_LOOKAHEAD frames, so an onset
#   confirmed after 5 frames is recorded from its first frame; the gate
#   stays open PROTECT_HANG_S after the last activity (decays, tails);
#   closing is a smooth fade (PROTECT_CLOSE_DB per frame), opening a 10 ms
#   ramp.  Until the model has heard the speakers (about 1 s of playback,
#   or the optional calibration sound) nothing is held back.
# ============================================================
PROTECT_ATT_DB = -40.0
PROTECT_LOOKAHEAD = 18         # frames (180 ms) the recording is held back
PROTECT_PRE = 6                # v0.6: frames opened BEFORE the first active frame (the
                               #   detector's 40 ms window + 30 ms smoothing lag the onset)
PROTECT_MARGIN_DB = 6.0       # per-band margin over the predicted leakage
PROTECT_CONFIRM = 5            # frames (50 ms) of residual activity that open the gate:
                               #   longer than the 2-3 frames the model needs to catch up
                               #   with leakage that resumes after a pause
PROTECT_CONFIRM_WEAK = 12      # v0.6: ... unless the residual stands PROTECT_STRONG_DB above
PROTECT_JUMP_DB = 5.0          # (or the input jumped this far above its last 100 ms while
                               #   the prediction did not)
PROTECT_STRONG_FRAC = 0.45     # (or the unexplained share of the input is at least this)
PROTECT_STRONG_DB = 6.0        #   the lift in >= 3 of them, 12 frames are needed: the leakage of
                               #   a sustained tone through a reverberant room fluctuates by
                               #   several dB (vibrato across the room's resonances) in bursts
                               #   of ~50-90 ms; a performer's quiet entry lasts longer and is
                               #   still recorded from its first frame (look-ahead)
PROTECT_NOISE_DB = 10.0        # v0.6: a microphone within 10 dB of its noise is 'quiet'
PROTECT_WARN_DB = -12.0        # v0.6: measured coupling above this -> warning in the display
PROTECT_HANG_S = 0.3
PROTECT_CLOSE_DB = 6.0


class LeakProtect:
    def __init__(self, sr, np):
        self.np, self.sr = np, int(sr)
        self.hop = max(1, int(round(0.01 * sr)))
        self.hop_s = self.hop / float(sr)
        self.gate = EchoGate(sr, self.hop, max_phrase_s=12.0, margin_db=PROTECT_MARGIN_DB)
        self.ref_l = Ring(sr, 6.0)
        self.ref_r = Ring(sr, 6.0)
        self.pend = np.zeros(0)
        self.q = collections.deque()
        self.run = self.run_s = self.gap = 0
        self.raw_h = collections.deque(maxlen=10)
        self.pred_h = collections.deque(maxlen=4)
        self.credit = 0
        self.hang = 0
        self.g = 1.0
        self.att = 10 ** (PROTECT_ATT_DB / 20.0)
        self.floor = None
        self.frames = self.held = self.opened_over = 0
        self.is_open = True
        self.lock = threading.Lock()

    def start_recording(self):
        """the memory starts now: frames still held back from before (the
        calibration sound) are dropped; the model is kept"""
        self.q.clear()
        self.pend = self.np.zeros(0)
        self.g = 1.0
        self.held = self.opened_over = 0

    def push_out(self, y, t_end):
        """what the loudspeakers just played (n, 2), last sample at t_end"""
        self.ref_l.append(self.np.asarray(y[:, 0], self.np.float32), t_end)
        self.ref_r.append(self.np.asarray(y[:, 1], self.np.float32), t_end)

    def process(self, x, t_end):
        """mono microphone block, last sample heard at wall time t_end ->
        the protected samples for the memory (held back by the look-ahead)"""
        np = self.np
        h = self.hop
        buf = np.concatenate([self.pend, np.asarray(x, np.float64)])
        nfr = len(buf) // h
        out = []
        gt = self.gate
        for j in range(nfr):
            fr = buf[j * h:(j + 1) * h]
            tf = t_end - (len(buf) - (j + 1) * h) / float(self.sr)
            rl = self.ref_l.segment(tf, self.hop_s)
            rr = self.ref_r.segment(tf, self.hop_s)
            raw = 20 * math.log10(math.sqrt(float(np.mean(fr * fr)) + 1e-20) + 1e-12)
            if self.floor is None or raw < self.floor:
                self.floor = raw
            else:
                self.floor += 0.02                 # the noise floor follows slowly upwards
            quiet = raw < self.floor + 6.0
            off, playing, lift = gt.feed(fr, rl, rr, quiet=quiet, in_phrase=self.hang > 0)
            # nothing to protect: no playback, a model that has not heard the
            # speakers yet, or leakage below the microphone noise (lift -200).
            # Open - but WITHOUT arming the hang: it is armed only by residual
            # activity over audible leakage, so leakage that resumes after a
            # pause is held back from its first frame
            # v0.6: "leakage below the noise" is free only while the
            # MICROPHONE is near its noise too.  When the leakage resumes
            # after a pause the prediction lags by a few frames (its
            # reverberant terms build up); those frames are judged like any
            # other residual - they must be confirmed before they open.
            nb_db = 10 * math.log10(float(gt.nb.sum()) + 1e-20) if gt.nb_set else -200.0
            quiet_mic = raw < max(nb_db, -100.0) + PROTECT_NOISE_DB
            free = not playing or not gt.learned or (lift <= -199.0 and quiet_mic)
            if lift <= -199.0:
                lift = max(nb_db, -100.0) + PROTECT_NOISE_DB
            novel = (not free) and gt.resid_db > lift
            # v0.6 onset credit: the microphone jumps >= PROTECT_JUMP_DB above
            # its last 100 ms while the predicted leakage does not rise - an
            # entry over the playback; residual frames in the next 60 ms count
            # as strong (a note of the same instrument as the playback)
            if len(self.raw_h) == self.raw_h.maxlen and \
                    raw >= 10 * math.log10(sum(10 ** (r / 10.0) for r in self.raw_h) /
                                           len(self.raw_h) + 1e-20) + PROTECT_JUMP_DB and \
                    gt.pred_db < self.pred_h[0] + 3.0:
                self.credit = 6
            self.raw_h.append(raw)
            self.pred_h.append(gt.pred_db)
            strong_now = self.credit > 0
            self.credit = max(0, self.credit - 1)
            # a run of residual activity survives ONE quiet frame (a soft
            # consonant over loud playback flickers around the lift)
            if novel:
                self.run += 1 + self.gap
                self.gap = 0
                if gt.resid_db > lift + PROTECT_STRONG_DB or gt.frac >= PROTECT_STRONG_FRAC \
                        or strong_now:
                    self.run_s += 1
            elif self.run > 0 and self.gap == 0:
                self.gap = 1
            else:
                self.run = self.run_s = self.gap = 0
            confirmed = novel and ((self.run >= PROTECT_CONFIRM and self.run_s >= 3)
                                   or self.run >= PROTECT_CONFIRM_WEAK)
            if free:
                target = 1.0
                self.hang = max(0, self.hang - 1)  # the hang runs in real time
            elif confirmed:
                self.hang = int(round(PROTECT_HANG_S / self.hop_s))
                for item in list(self.q)[-(self.run + PROTECT_PRE):]:
                    item[1] = 1.0                  # the onset is recorded from its start
                target = 1.0
                self.opened_over += 1
            elif self.hang > 0:
                self.hang -= 1
                target = 1.0
            else:
                target = self.att
            self.q.append([fr, target])
            self.frames += 1
            self.is_open = target >= 1.0
            if len(self.q) > PROTECT_LOOKAHEAD:
                f, tg = self.q.popleft()
                g1 = tg if tg >= self.g else max(tg, self.g * 10 ** (-PROTECT_CLOSE_DB / 20.0))
                ramp = self.g + (g1 - self.g) * (np.arange(h) + 1.0) / h
                out.append(f * ramp)
                if g1 < 0.5:
                    self.held += 1
                self.g = g1
        self.pend = buf[nfr * h:]
        return np.concatenate(out) if out else np.zeros(0)

    def status(self):
        gt = self.gate
        return [("gate_mode", "adaptive"), ("gate_state", gt.state(self.hang > 0)),
                ("gate_open", 1 if self.is_open else 0),
                ("gate_leak_db", fnum(gt.leak_db, 1)),
                ("gate_coupling_db", "" if gt.coupling_db is None else fnum(gt.coupling_db, 1)),
                ("gate_delay_ms", "" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s)),
                ("gate_held_s", fnum(self.held * self.hop_s, 1)),
                ("gate_over_s", fnum(self.opened_over * self.hop_s, 1)),
                ("gate_warning", 1 if self.warning() else 0)]

    def warning(self):
        """v0.6: the loudspeakers are loud at the microphone (measured
        coupling above PROTECT_WARN_DB): in the tests the protection then
        begins to hold back quiet playing that is not louder than the
        leakage - lower the speakers, move / turn the microphone, or set
        Feedback_protection Off."""
        c = self.gate.coupling_db
        return c is not None and self.gate.calibrated and c > PROTECT_WARN_DB

    def summary(self):
        gt = self.gate
        return ("gate mode=adaptive learned=%d calibrated=%d delay_ms=%s coupling_db=%s fits=%d "
                "held_s=%.1f recorded_over_playback_s=%.1f warning=%d" % (
                    int(gt.learned), int(gt.calibrated),
                    "none" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s),
                    "none" if gt.coupling_db is None else "%.1f" % gt.coupling_db, gt.fits,
                    self.held * self.hop_s, self.opened_over * self.hop_s, int(self.warning())))


PROCESSES = ("standard", "forgetting", "temporal", "responsive")
SAVE_MODES = ("off", "mix", "stems", "both")
# ---- v0.9 temporal organisation / offline composition ----
QUANT_MODES = ("off", "shared", "independent", "custom")
GRID_PHASES = ("aligned", "distributed", "seeded")
QUANT_DIRS = ("forward", "nearest")
QUANT_TRAJ = ("static", "crystallize", "dissolve", "arch", "competing")
OUT_MODES = ("natural", "match", "fit", "fixed", "legacy")
PROC_TIMINGS = ("absolute", "source", "output")
GRID_MIN_S = 0.02               # the finest grid interval
GRID_MAX_S = 60.0
GRID_RATIO_MIN, GRID_RATIO_MAX = 0.25, 4.0
FIT_TOL_S = 0.010               # Fit / Match: "exact" within one scheduler tick (10 ms)
FIT_ITER = 22                   # bisection steps of the spacing scale
PLAN_ITER = 14                  # bisection steps of 'Relative to Planned Output'
PLAN_CONV_S = 0.05              # ... converged when the estimate moves less than this
OUT_FADE_S = 0.010              # Fixed Duration, explicit Truncate: the existing 10 ms fade
RELEASE_MAX_S = 2.0             # v0.9 articulation: longest cell / event release
# ---- v0.10 continuous-delay architectures (Structure = Continuous delay) ----
CD_ARCHS = ("classic", "independent", "counterpoint")
DELAY_DISTS = ("equal", "custom", "geometric", "fibonacci", "expanding", "contracting", "random")
DYN_MODES = ("off", "shared", "independent", "competing", "custom")
DYN_SHAPES = ("constant", "crescendo", "decrescendo", "arch", "inverse_arch",
              "delayed_crescendo", "delayed_decrescendo", "double_arch")
SP_MODES = ("fixed", "convergence", "divergence", "opposing", "exchange", "independent", "custom")
SP_SHAPES = ("fixed", "linear", "smooth", "arch", "inverse_arch")
LIFE_MODES = ("off", "emergence", "dissolution", "both", "custom")
FORMAL_REFS = ("absolute", "source", "output", "memory", "session")
DELAY_MIN_S = 0.5               # the shortest delay (as the classic Interval_s floor)
MEM_MAX_MB = 1024.0             # the largest memory allocated for the delays (float32)
MEM_GUARD_S = 2.0               # the ring holds Dmax + 2 s (+ read guards), as before
DYN_DB_MIN, DYN_DB_MAX = -90.0, 12.0
LIFE_FADE_MIN_S = 0.01
TARGET_MIN_S = 0.1              # v0.8 Temporal: the closest spacing allowed
EDGE_S = 0.010                  # v0.8 event edge fade (only where an event is cut)
TICK_S = 0.010                  # v0.8 scheduler tick (sample-exact onsets on it)
ACT_LAG_S = 0.40                # v0.8 Responsive: decisions see the activity 0.4 s ago
ACT_HYST_DB = 6.0               #   hysteresis below the threshold ...
ACT_HOLD_S = 0.30               #   ... held this long before "inactive"
RESP_MIN_GAP_S = 0.5            #   two releases are at least this far apart
RESP_ARM_S = 0.5                #   a gesture's claim on a release lasts this long
RESP_LEAK_MARGIN_DB = 15.0      #   live: activity must exceed what the speakers explain
                                #   (calibrated coupling + 15 dB: in the simulated room a
                                #   sung tone on a resonance, plus the reverberation of a
                                #   louder moment, reached ~12 dB above the broadband coupling)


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


class Bolero:
    """structure delay : continuous multi-tap delay, D_k = k x Interval
    structure block : the first Range_s recorded ONCE, played Reps times,
                      D_k = margin + Range + (k-1) x Interval; then the end
    structure loop  : recording never stops; consecutive blocks of Range_s,
                      each one played by every repetition in turn,
                      D_k = margin + Range + (k-1) x Interval  (Interval =
                      Range: a block passes from R1 to R2 to ... R6)"""

    def __init__(self, sr, cfg, np, block_len=None, margin=0, src_end=None, events=False,
                 plan_only=False):
        """v0.9: src_end = the length of the source in samples (offline: the
        whole source is known; None = live, an open-ended stream).  events =
        play Loop / Block as scheduled events even for Standard / Forgetting
        (offline duration-aware rendering).  plan_only = the scheduler
        alone, no cell analysis and no audio (offline planning)."""
        import scipy.signal as ss
        self.np, self.ss = np, ss
        self.sr, self.cfg = int(sr), cfg
        self.src_end = None if src_end is None else int(src_end)
        self.plan_only = bool(plan_only)
        self.cellN = max(1, int(round(cfg.cell_s * self.sr)))
        self.structure = cfg.structure
        self.loop = self.structure == "loop"
        self.block = self.structure in ("block", "loop")       # block-based structure
        self.once = self.structure == "block"
        if self.loop:
            # blocks are whole cells, so a cell never straddles two blocks
            self.blockN = max(1, int(round(cfg.range_s / cfg.cell_s))) * self.cellN
        else:
            self.blockN = int(round(cfg.range_s * self.sr)) if block_len is None else int(block_len)
            self.blockN = max(self.cellN, self.blockN)
        self.margin = int(margin)
        if self.block:
            self.nbc = int(math.ceil(self.blockN / float(self.cellN)))   # cells per block
            self.ncells = self.nbc
        else:
            self.nbc = 0
            self.ncells = int(math.ceil(cfg.range_s / cfg.cell_s))
        self.W = int(round(SHIFT_WINDOW_S * self.sr))
        Ds = [(self.margin + self.blockN + int(round((k - 1) * cfg.interval * self.sr)))
              if self.block else int(round(cfg.delays[k - 1] * self.sr))
              for k in range(1, cfg.reps + 1)]
        # v0.10: the delays come from the continuous-delay architecture
        # (Classic: k x Interval_s as before, no longer limited by Range_s)
        self.cp = (not self.block) and cfg.cd_arch == "counterpoint" and bool(cfg.layers)
        # v0.8: the memory must hold a block until its LATEST possible return
        # (Temporal: the longest spacing; Responsive: + the waiting bound)
        # v0.9: quantization (and the offline duration-aware renderer) play
        # Loop / Block as explicit events; Quantization Off live = v0.8
        self.quant_on = self.block and cfg.quant != "off"
        self.evmode = self.block and (cfg.process in ("temporal", "responsive") or
                                      self.quant_on or bool(events))
        # seamless block continuations smooth a block-gain change (50 ms, as
        # the fixed-distance voices always did); v0.8 event paths unchanged
        self.smooth_seams = self.quant_on or bool(events)
        self.gridN, self.phaseN = cfg.grid_samples(self.sr) if self.quant_on else ([], [])
        extra = 0
        if self.evmode:
            extra = int(round((cfg.reps - 1) * cfg.max_spacing() * self.sr))
            if cfg.process == "responsive":
                extra += int(round(cfg.reps * (cfg.max_wait + 2 * TICK_S) * self.sr))
            if self.quant_on:
                # a quantized onset is postponed by at most one grid interval
                # per repetition (the Responsive order rule can chain them)
                extra += int(round(cfg.reps * max(self.gridN)))
            extra = max(0, extra - (max(Ds) - self.margin - self.blockN))
        self.Dmax = max(Ds) + extra + int(TICK_S * self.sr) + 1
        self.N = self.Dmax + 2 * self.sr + 2 * READ_GUARD
        self.ring = np.zeros(self.N, dtype=np.float32)
        self.written = 0
        self.rendered = 0
        self.cells = {}
        self.next_cell = 0
        self.prev_bands = None
        self.dec = {}                    # (k, c) -> (passed, rule, ost)
        self.mat = {}                    # (k, c) -> material cell (v0.6 density)
        self.log = []                    # offline decision rows
        self.keep_log = False
        self.counts = [[0, 0, 0] for _ in range(cfg.reps)]   # passed, held back, forgotten
        self.assign = []                 # undercurrent rule assignment per epoch
        self.period_cells = max(1, int(round(cfg.period_s / cfg.cell_s)))
        self.keep_cells = int(math.ceil(self.Dmax / float(self.cellN))) + 2 * self.ncells + 16
        self.bgain = {}                  # block index -> normalisation gain
        self.quiet_blocks = set()        # blocks below BLOCK_QUIET_DB (not boosted)
        self.voices = []
        a_g = 1.0 - math.exp(-1.0 / (GATE_RAMP_S * self.sr))
        self.gate_b, self.gate_a = [a_g], [1.0, a_g - 1.0]
        a_b = 1.0 - math.exp(-1.0 / (0.05 * self.sr))
        self.bg_b, self.bg_a = [a_b], [1.0, a_b - 1.0]
        # v0.6: R1 is anchored at First_repetition_dB (re the normalised
        # material level) and the crescendo rises from it.  Without
        # normalisation (delay structure, or Normalize off) the loudest
        # repetition is at 0 dB re the recording, as before.
        self.normed = self.block and bool(cfg.normalize)
        steps = [cfg.crescendo_db * (k - 1) / (cfg.reps - 1) if cfg.reps > 1 else 0.0
                 for k in range(1, cfg.reps + 1)]
        base = cfg.first_db if self.normed else -max(steps)
        self.sess_db = None              # v0.6 session material level (dBFS)
        self.cur_gain = 1.0              # latest normalisation gain
        self.mat_share = {}
        self.blk_level = {}
        self.dens_z = None
        self.dens_now = 1.0
        self.dens_min = 1.0
        a_d = 1.0 - math.exp(-1.0 / (DENSITY_TAU_S * self.sr))
        self.dn_b, self.dn_a = [a_d], [1.0, a_d - 1.0]
        for k in range(1, cfg.reps + 1):
            cres = base + steps[k - 1]
            # v0.5: the repetitions spread evenly from left (R1) to right (Rn),
            # equal-power panning (constant loudness across the image)
            pan = -1.0 + 2.0 * (k - 1) / (cfg.reps - 1) if cfg.reps > 1 else 0.0
            self.voices.append(dict(
                k=k, name="repetition %d" % k,
                D=Ds[k - 1], cres_db=cres, gain=BASE_GAIN * 10 ** ((cres + cfg.wet_db) / 20.0),
                pan=pan, pl=math.cos((pan + 1.0) * math.pi / 4.0),
                pr=math.sin((pan + 1.0) * math.pi / 4.0), gz=[0.0], bgz=None, level_db=-120.0,
                rule="-", now_on=0,
                L=(cfg.layers[k - 1] if self.cp else None), dyn_now=0.0, pan_now=pan,
                life_now=1.0))
        self.nch = cfg.nch                   # v0.8: 2 (stereo) or reps (discrete)
        self.limiter = Limiter(self.sr, np, channels=self.nch) if cfg.limiter else None
        # v0.8 memory policy (Forgetting): cell -> first repetition that has
        # forgotten it (reps + 1 = never); kept until no repetition can reach
        # the cell any more
        self.forget = {}
        self.forgotten_cells = 0
        # v0.8 scheduler (Temporal / Responsive): events (block, k)
        self.events = {}
        self.ev_log = collections.deque(maxlen=20000)
        self.ev_dicts = collections.deque(maxlen=20000)   # v0.9: the same events, full record
        self.ev_count = {"nominal": 0, "silence": 0, "onset": 0, "forced": 0}
        # v0.9 offline: how many blocks the source makes (None = live)
        self.n_blocks = None
        if self.block and self.src_end is not None:
            self.n_blocks = 1 if self.once else max(1, int(math.ceil(self.src_end /
                                                                    float(self.blockN))))
        self.q_stats = dict(n=0, moved=0, resolved=0, max_post=0, max_adv=0, sum_abs=0)
        self.ev_lo, self.ev_hi = None, 0          # planned onsets / ends (all events)
        self.snd_lo, self.snd_hi = None, None     # ... of the events that really sounded
        self.tick = max(1, int(round(TICK_S * self.sr)))
        self.edgeN = max(1, int(round(EDGE_S * self.sr)))
        # v0.9 articulation.  relN: the fade at the end of a CUT return
        # (= edgeN by default: v0.8 exactly).  cellRelN: 0 = the v0.8 gate
        # alone; longer = a raised-cosine release INSIDE the last part of a
        # sounding cell, reaching 0 at its boundary, so held-back / forgotten
        # material never leaks (at most one cell long)
        self.relN = max(self.edgeN, int(round(cfg.event_release * self.sr)))
        self.cellRelN = 0
        self.cell_rel_clamped = False
        if cfg.cell_release > GATE_RAMP_S + 1e-9:
            self.cellRelN = int(round(cfg.cell_release * self.sr))
            if self.cellRelN > self.cellN:
                self.cellRelN, self.cell_rel_clamped = self.cellN, True
        self.shape = {}                  # (k, c) -> the release of cell c was shaped
        self.live_once_rel = False       # v0.10: set by Live for Block (voices path)
        self.rel_stats = dict(shaped=0, unknown=0)
        self.tick_t = 0
        self.next_block_ev = 0
        # v0.8 performer activity (Responsive), 10 ms frames of the MEMORY
        # (= the protected microphone in live use; leakage is held back)
        self.hop = max(1, int(round(0.01 * self.sr)))
        self.act_db = collections.deque()
        self.act_base = 0
        self.act_next = 0
        self.act_state = 0
        self.act_above = -10 ** 9
        self.act_late = 0
        self.act_onsets = 0
        self.last_release = -10 ** 12
        self.armed_until = -1
        # live only: what the loudspeakers can explain.  An activity frame
        # counts only if it is RESP_LEAK_MARGIN_DB above the engine's own
        # output (+ the calibrated coupling) around that moment - the
        # machine never takes its own playback for the performer
        self.leak_coupling_db = None
        self.out_fr = collections.deque(maxlen=int(30.0 / 0.01))
        self.out_fr_base = 0
        self._ofr = None
        self.act_masked = 0
        # v0.8 stems (Save performance): one mono signal per repetition,
        # after its gains and the shared density gain, before panning/limiter
        self.capture_stems = False
        self.last_stems = None
        self.latency = self.limiter.D if self.limiter else 0
        self.clipped = 0
        self.peak = 0.0
        self.resyncs = 0
        self.in_db = -120.0
        self.out_db = -120.0
        self.lock = threading.Lock()         # one render at a time
        self.dlock = threading.Lock()        # cells / decisions (live: two threads)
        self.analyse_in_render = True        # live: a worker thread analyses
        self.dry_block = None

    # ---------------- memory ----------------
    def src_done(self):
        """v0.9 offline: the source is exhausted - nothing more will be
        recorded (live: never)"""
        return self.src_end is not None and self.written >= min(
            self.src_end, self.blockN if self.once else self.src_end)

    def write(self, x):
        np = self.np
        x = np.asarray(x, dtype=np.float64)
        n = len(x)
        if n == 0:
            return
        if self.src_end is not None:
            # v0.9: the end of the source ends the recording - no artificial
            # zero blocks are appended after it
            n = min(n, max(0, self.src_end - self.written))
            if n <= 0:
                return
            x = x[:n]
        r = float(np.sqrt(np.mean(x * x)))
        self.in_db = 20 * math.log10(r + 1e-9)
        if self.once:
            n = min(n, self.blockN - self.written)      # the block is recorded once
            if n <= 0:
                return
            x = x[:n]
        if n >= self.N:
            x = x[-self.N:]
            self.written += n - self.N
            n = self.N
        i0 = self.written % self.N
        e = i0 + n
        if e <= self.N:
            self.ring[i0:e] = x
        else:
            m = self.N - i0
            self.ring[i0:] = x[:m]
            self.ring[:n - m] = x[m:]
        self.written += n

    def block_done(self):
        return self.once and self.written >= self.blockN

    def finished(self):
        """block (once): every repetition has played the whole block"""
        if self.once and self.evmode:
            evs = [self.events.get((0, k)) for k in range(1, self.cfg.reps + 1)]
            return self.block_done() and all(e is not None and e["done"] for e in evs) and \
                self.rendered >= max(e["onset"] for e in evs) + self.blockN + \
                self.latency + int(0.3 * self.sr)
        return self.once and self.block_done() and \
            self.rendered >= max(v["D"] for v in self.voices) + self.blockN + \
            self.latency + int(0.3 * self.sr)

    def read(self, pos):
        """Linear-interpolated read of the memory at absolute positions;
        positions outside the valid part read 0."""
        np = self.np
        i = np.floor(pos)
        fr = pos - i
        i = i.astype(np.int64)
        top = self.written
        ok = (i >= max(0, self.written - self.N + READ_GUARD)) & (i < top) & \
            ((fr == 0) | (i + 1 < top))
        a = self.ring[np.mod(i, self.N)].astype(np.float64)
        b = self.ring[np.mod(i + 1, self.N)].astype(np.float64)
        return np.where(ok, a + fr * (b - a), 0.0)

    # ---------------- analysis of cells ----------------
    def analyse(self):
        np = self.np
        if self.plan_only:
            # v0.9 planning: only what the scheduler needs (performer activity)
            if self.cfg.process == "responsive":
                self._activity_update()
            return
        done = self.block_done() or self.src_done()      # v0.9: the final partial cell
        while ((self.next_cell + 1) * self.cellN <= self.written or
               (done and self.next_cell * self.cellN < self.written)):
            c = self.next_cell
            seg = self.read(np.arange(c * self.cellN, min((c + 1) * self.cellN, self.written),
                                      dtype=np.float64))
            rms = float(np.sqrt(np.mean(seg * seg)))
            lvl = 20 * math.log10(rms + 1e-12)
            win = np.hanning(len(seg))
            mag = np.abs(np.fft.rfft(seg * win))
            fr = np.fft.rfftfreq(len(seg), 1.0 / self.sr)
            pw = mag * mag
            tot = float(np.sum(pw)) + 1e-20
            cen = float(np.sum(fr * pw) / tot)
            edges = np.geomspace(60.0, 0.45 * self.sr, 25)
            idx = np.searchsorted(fr, edges)
            bands = np.array([10 * math.log10(float(np.sum(pw[idx[j]:max(idx[j + 1], idx[j] + 1)]))
                                              + 1e-20) for j in range(24)])
            if self.prev_bands is None:
                flux = 0.0
            else:
                flux = float(np.mean(np.maximum(0.0, bands - self.prev_bands)))
            self.prev_bands = np.maximum(bands, np.max(bands) - 60.0)
            hop = max(1, int(0.01 * self.sr))
            nf = len(seg) // hop
            if nf >= 2:
                fr_db = 20 * np.log10(np.sqrt(np.mean(seg[:nf * hop].reshape(nf, hop) ** 2, axis=1))
                                      + 1e-9)
                att = 0.0
                for j in range(1, nf):
                    att = max(att, fr_db[j] - float(np.min(fr_db[max(0, j - 5):j + 1])))
            else:
                att = 0.0
            with self.dlock:
                self.cells[c] = dict(level=lvl, centroid=cen, flux=flux, attack=att)
                self.next_cell += 1
        if self.cfg.process == "responsive":
            self._activity_update()
        # block gains are computed here (the worker thread in live use), not
        # in the audio callback: a 60 s block is 2.6 M samples to scan
        if self.block and self.cfg.normalize:
            b = 0
            nb_done = (1 if self.block_done() else 0) if self.once else self.written // self.blockN
            if not self.once and self.src_done():
                nb_done = self.n_blocks                   # v0.9: the final partial block too
            for b in range(max(0, nb_done - 2), nb_done):
                if b not in self.bgain:
                    self._block_gain(b)
        old = self.next_cell - self.keep_cells
        if old > 0 and old % 16 == 0:
            with self.dlock:
                for c in [c for c in self.cells if c < old]:
                    del self.cells[c]
                for key in [key for key in self.dec if key[1] < old]:
                    del self.dec[key]
                for key in [key for key in self.mat if key[1] < old]:
                    del self.mat[key]
                for c in [c for c in self.forget if c < old]:
                    del self.forget[c]
                for b in [b for b in self.bgain if (b + 1) * self.nbc < old] if self.nbc else []:
                    del self.bgain[b]

    def _window(self, c_hi):
        """Cells existing at a decision moment: the memory up to c_hi."""
        np = self.np
        rows = [self.cells[c] for c in range(max(0, c_hi - self.ncells + 1), c_hi + 1)
                if c in self.cells]
        if not rows:
            return None
        lv = np.array([r["level"] for r in rows])
        # the floor is the quietest tenth of the memory, but a memory that is
        # all sound (a held tone) must not become "background": the threshold
        # never rises above 10 dB under the loud tenth
        floor = max(-90.0, float(np.percentile(lv, 10)))
        thr = max(-70.0, min(floor + 6.0, float(np.percentile(lv, 90)) - 10.0))
        mat = [r for r in rows if r["level"] > thr]
        st = dict(thr=thr, n=len(mat))
        if len(mat) >= 4:
            for key in ("level", "centroid", "flux", "attack"):
                v = np.array([r[key] for r in mat])
                st[key + "50"] = float(np.percentile(v, 50))
                st[key + "70"] = float(np.percentile(v, 70))
        return st

    def _hidden(self, e):
        np = self.np
        R = len(RULES)
        while len(self.assign) <= e:
            j = len(self.assign)
            if j == 0:
                rng = np.random.default_rng([self.cfg.seed, 5])
                rot = int(rng.integers(0, R))
                self.assign.append([(i + rot) % R for i in range(R)])
            else:
                rng = np.random.default_rng([self.cfg.seed, 11, j])
                nxt = list(self.assign[-1])
                a, b = rng.choice(R, 2, replace=False)
                nxt[a], nxt[b] = nxt[b], nxt[a]
                self.assign.append(nxt)
        return self.assign[e]

    @staticmethod
    def _rule(name, cl, st):
        if st is None or st["n"] < 4 or name == "presence":
            return True
        if name == "loud":
            return cl["level"] >= st["level50"]
        if name == "bright":
            return cl["centroid"] >= st["centroid50"]
        if name == "dark":
            return cl["centroid"] < st["centroid50"]
        if name == "attack":
            return cl["attack"] >= max(6.0, st["attack70"])
        if name == "sustain":
            return cl["attack"] < st["attack50"] and cl["flux"] <= st["flux50"]
        return True

    def forget_from(self, c):
        """v0.8 Forgetting: the first repetition for which cell c is
        forgotten (reps + 1: never).  Each cell (an absolute index - never
        reused when the ring wraps) draws one reproducible number u from the
        seed; it stays in memory for repetition k while u < keep(k), with
        keep(1) = 1 and keep falling to Memory_retention at the last
        repetition (Forgetting_rate shapes the path: > 1 forgets earlier).
        keep never rises, so once forgotten a cell is gone for every later
        repetition - and the answer is stored, not recomputed."""
        fk = self.forget.get(c)
        if fk is not None:
            return fk
        cfg = self.cfg
        u = float(self.np.random.default_rng([cfg.seed, 7919, int(c)]).random())
        fk = cfg.reps + 1
        for k in range(2, cfg.reps + 1):
            x = (k - 1) / float(cfg.reps - 1)
            keep = 1.0 - (1.0 - cfg.retention) * x ** (1.0 / cfg.forget_rate)
            if u >= keep:
                fk = k
                break
        with self.dlock:
            self.forget[c] = fk
            if fk <= cfg.reps:
                self.forgotten_cells += 1
        return fk

    def decide(self, k, c, t_play=None):
        key = (k, c)
        if key in self.dec:
            return self.dec[key]
        np = self.np
        v = self.voices[k - 1]
        # (log only) when the cell sounds: fixed distance, or the event onset
        tD = v["D"] if t_play is None else t_play - c * self.cellN
        if self.cfg.process == "forgetting" and k >= self.forget_from(c):
            # v0.8: absent - not "held back this time": no selection rule can
            # bring it back (checked before any rule)
            res = (0, "forgotten", 1)
            self.counts[k - 1][2] += 1
            if self.keep_log:
                t0 = (c * self.cellN + tD) / self.sr
                lvl = self.cells[c]["level"] if c in self.cells else -120.0
                self.log.append((k, c, c * self.cellN / self.sr, t0, t0 + self.cellN / self.sr,
                                 0, lvl, "forgotten", 1))
            with self.dlock:
                self.dec[key] = res
                self.mat[key] = False
            return res
        cl = self.cells.get(c)
        if self.block:
            # the rules judge against the block the cell belongs to
            c_hi = (c // self.nbc + 1) * self.nbc - 1
            if self.once:
                c_hi = self.nbc - 1
        else:
            c_hi = (c * self.cellN + v["D"]) // self.cellN - 1
        if cl is None:
            # v0.6 timing fix: a cell that is not analysed YET is never taken
            # (and cached) as silent.  With no selection a recorded cell passes
            # as it is; otherwise it waits (provisional, not cached) for its
            # analysis.  Only cells that are gone from the memory are silent.
            if c < self.next_cell:
                res = (0, "silent", 1)
                with self.dlock:
                    self.dec[key] = res
                return res
            if self.cfg.selection == "none" and c * self.cellN < self.written:
                return (1, "all", 1)
            return (0, "pending", 1)
        st = self._window(c_hi)
        ost = 1
        if self.cfg.selection == "none":
            # v0.4: no selection = the recording passes WHOLE, quiet cells
            # (breaths, consonant tails, room) included - no gating at all
            res = (1, "all", 1)
            self.counts[k - 1][0] += 1
            if self.keep_log:
                t0 = (c * self.cellN + tD) / self.sr
                self.log.append((k, c, c * self.cellN / self.sr, t0, t0 + self.cellN / self.sr,
                                 1, cl["level"], "all", 1))
            with self.dlock:
                self.dec[key] = res
                self.mat[key] = st is None or cl["level"] > st["thr"]
            return res
        if st is None or cl["level"] <= st["thr"]:
            res = (0, "silent", 1)
        else:
            mode = self.cfg.selection
            if mode == "none":
                res = (1, "all", 1)
            elif mode == "chance":
                p = 0.4 + 0.5 * (k - 1) / max(1, self.cfg.reps - 1)
                u = float(np.random.default_rng([self.cfg.seed, k, c]).random())
                res = (1 if u < p else 0, "chance %.2f" % p, 1)
            elif mode == "rules":
                rule = RULES[(k - 1) % len(RULES)]
                ok = self._rule(rule, cl, st)
                res = (1 if ok else 0, rule + (" (learning)" if st["n"] < 4 else ""), 1)
            else:
                e = c // self.period_cells
                rule = RULES[self._hidden(e)[(k - 1) % len(RULES)]]
                ost = 1 if OSTINATO[(c + 2 * (k - 1)) % len(OSTINATO)] == "x" else 0
                ok = ost and self._rule(rule, cl, st)
                res = (1 if ok else 0, rule + (" (learning)" if st["n"] < 4 else ""), ost)
            self.counts[k - 1][0 if res[0] else 1] += 1
            if self.keep_log:
                t0 = (c * self.cellN + tD) / self.sr
                self.log.append((k, c, c * self.cellN / self.sr, t0, t0 + self.cellN / self.sr,
                                 res[0], cl["level"], res[1], ost))
        with self.dlock:
            self.dec[key] = res
            self.mat[key] = bool(res[0]) and st is not None and cl["level"] > st["thr"]
        return res

    def material(self, k, c):
        """v0.6: does cell c of repetition k sound MATERIAL (above the
        background threshold)?  Used only by the density compensation."""
        return self.mat.get((k, c), False)

    # ---------------- block normalisation ----------------
    def _ring_peak(self, a, e):
        """peak |x| of absolute samples a .. e-1 straight from the ring"""
        np = self.np
        a = max(a, self.written - self.N + 1)
        if e <= a:
            return 0.0
        i0, i1 = a % self.N, e % self.N
        if i0 < i1 or i1 == 0:
            seg = self.ring[i0:(i1 if i1 else self.N)]
            return float(np.max(np.abs(seg))) if len(seg) else 0.0
        return max(float(np.max(np.abs(self.ring[i0:]))), float(np.max(np.abs(self.ring[:i1]))))

    def _block_gain(self, b):
        """v0.6 normalisation gain of block b, or None while the block (or
        the analysis of its cells) is not complete.

        Not a per-block peak normalisation any more: the gain follows a
        SESSION level - the RMS of the block's material cells (cells above
        the block's own background threshold; silence, breaths below it and
        room noise do not count).  The session level follows a louder block
        by at most NORM_UP_DB, a softer one by at most NORM_DOWN_DB per
        block, so the dynamics between blocks survive and the gain never
        jumps; a block with too little material, or material quieter than
        NORM_QUIET_DB, does not move it (noise is never boosted).  The
        loudest repetition alone never peaks above NORM_PEAK_DB."""
        if not self.normed:
            return 1.0
        if b in self.bgain:
            return self.bgain[b]
        if b > 0 and (b - 1) not in self.bgain and not self.once:
            if self._block_gain(b - 1) is None:
                return None
        end = (b + 1) * self.blockN
        partial = False
        if self.once:
            if not self.block_done() and not self.src_done():
                return None
            end = self.written
        elif self.n_blocks is not None and b == self.n_blocks - 1 and self.src_end < end:
            # v0.9: the final incomplete block of the source - a valid block
            if not self.src_done():
                return None
            end, partial = self.src_end, True
        elif self.written < end:
            return None
        c0, c1 = b * self.nbc, (b + 1) * self.nbc
        if self.once or partial:
            c1 = int(math.ceil(end / float(self.cellN)))
        if self.next_cell < c1:
            return None                                   # cells not analysed yet
        st = self._window(c1 - 1)
        lv = [self.cells[c]["level"] for c in range(c0, c1) if c in self.cells]
        thr = st["thr"] if st is not None else -70.0
        mat = [x for x in lv if x > thr]
        share = len(mat) / float(max(1, c1 - c0))
        L = 10 * math.log10(sum(10 ** (x / 10.0) for x in mat) / len(mat)) if mat else -120.0
        self.mat_share[b], self.blk_level[b] = share, L
        if L > NORM_QUIET_DB and share >= NORM_MIN_SHARE:
            if self.sess_db is None:
                self.sess_db = L
            else:
                self.sess_db += clamp(L - self.sess_db, -NORM_DOWN_DB, NORM_UP_DB)
        else:
            self.quiet_blocks.add(b)
        if self.sess_db is None:
            g_db = 0.0                    # nothing but silence / noise so far: unity
        else:
            g_db = clamp(NORM_TARGET_DB - self.sess_db, NORM_MIN_GAIN_DB, NORM_MAX_GAIN_DB)
        pk = self._ring_peak(b * self.blockN, end)
        top = max(v["cres_db"] for v in self.voices) + self.cfg.wet_db
        if pk > 1e-9:
            g_db = min(g_db, NORM_PEAK_DB - top - 20 * math.log10(pk))
        if (b - 1) in self.bgain:
            # no upward jump between consecutive blocks
            g_db = min(g_db, 20 * math.log10(self.bgain[b - 1]) + NORM_UP_DB)
        g = 10 ** (g_db / 20.0)
        self.bgain[b] = g
        self.cur_gain = g
        return g

    # ---------------- rendering ----------------
    def _voice_signal(self, v, p):
        return self.read(p)             # v0.4: the recording itself

    def render(self, n):
        """n output samples (stereo, or one channel per repetition with
        discrete routing) at the current render clock (internally in chunks
        of at most 2048 samples).  With capture_stems, last_stems holds the
        n x reps repetition signals of the same samples (v0.8)."""
        np = self.np
        with self.lock:
            if self.analyse_in_render:
                self.analyse()
            parts, sparts = [], []
            dry = self.dry_block
            done = 0
            while done < n:
                m = min(2048, n - done)
                self.dry_block = None if dry is None else dry[done:done + m]
                parts.append(self._render_chunk(m))
                if self.capture_stems:
                    sparts.append(self._stems)
                done += m
            self.dry_block = dry
            out = np.concatenate(parts) if len(parts) > 1 else parts[0]
            if self.capture_stems:
                self.last_stems = np.concatenate(sparts) if len(sparts) > 1 else sparts[0]
            over = np.abs(out) > 0.99
            if np.any(over):
                self.clipped += int(np.sum(over))
                out = np.clip(out, -0.99, 0.99)
            if n:
                self.peak = max(self.peak, float(np.max(np.abs(out))))
                r = float(np.sqrt(np.mean(out * out)))
                self.out_db = 20 * math.log10(r + 1e-9)
                if self.cfg.process == "responsive" and self.leak_coupling_db is not None:
                    self._out_frames(out)
            return out

    def _out_frames(self, out):
        """10 ms output levels (render clock), for the Responsive self-check"""
        np = self.np
        e = np.sum(out * out, axis=1) / out.shape[1]
        if self._ofr is not None:
            e = np.concatenate([self._ofr, e])
        nf = len(e) // self.hop
        if nf:
            lv = 10 * np.log10(np.mean(e[:nf * self.hop].reshape(nf, self.hop), axis=1) + 1e-20)
            for v in lv:
                if len(self.out_fr) == self.out_fr.maxlen:
                    self.out_fr_base += 1             # the oldest frame drops out
                self.out_fr.append(float(v))
        self._ofr = e[nf * self.hop:]

    def _route(self, out, v, x):
        """v0.8 spatial router: stereo = the equal-power position of the
        repetition (unchanged); discrete = repetition k -> channel k"""
        if self.nch == 2 and self.cfg.routing != "discrete":
            out[:, 0] += v["pl"] * x
            out[:, 1] += v["pr"] * x
        else:
            out[:, v["k"] - 1] += x

    def _render_chunk(self, n):
        np, ss = self.np, self.ss
        t = self.rendered + np.arange(n, dtype=np.float64)
        out = np.zeros((n, self.nch))
        stems = np.zeros((n, len(self.voices))) if self.capture_stems else None
        P = np.zeros(n)                  # v0.6 planned power of the sounding material
        if self.evmode:
            self._render_events(t, n, out, stems, P)
        else:
            self._render_voices(t, n, out, stems, P)
        if self.cfg.density > 0 and len(self.voices) > 1:
            # v0.6 density compensation: when several repetitions sound
            # material at once, ONE common gain lowers their sum towards the
            # level of the loudest repetition alone - (Pref / P)^(density/2),
            # never above 1.  The planned ratios between the repetitions stay
            # exactly as they are; only material cells count (a repetition
            # in a pause does not lower the others); smoothed (0.5 s), so it
            # is a slow overall level, not a compressor on the sound.
            pref = max(v["gain"] for v in self.voices) ** 2
            m = np.minimum(1.0, (pref / np.maximum(P, 1e-30)) ** (0.5 * self.cfg.density))
            if self.dens_z is None:
                self.dens_z = [(1.0 - self.dn_b[0]) * float(m[0])]
            m, self.dens_z = ss.lfilter(self.dn_b, self.dn_a, m, zi=self.dens_z)
            out *= m[:, None]
            if stems is not None:
                stems *= m[:, None]
            if n:
                self.dens_now = float(m[-1])
                self.dens_min = min(self.dens_min, float(np.min(m)))
        if self.cfg.dry_db > -60 and self.dry_block is not None:
            # (offline only) the source, equal power over the channels
            dg = 10 ** (self.cfg.dry_db / 20.0) * math.sqrt(1.0 / self.nch)
            for ch in range(self.nch):
                out[:, ch] += dg * self.dry_block
        if self.limiter is not None:
            out = self.limiter.process(out)
        self._stems = stems
        self.rendered += n
        return out

    def _render_voices(self, t, n, out, stems, P):
        """Standard scheduling: every repetition reads the memory at a
        fixed distance D_k (v0.1 - v0.7, unchanged)"""
        np, ss = self.np, self.ss
        for v in self.voices:
            p = t - v["D"]
            cells = np.floor(p / self.cellN).astype(np.int64)
            target = np.zeros(n)
            mm = np.zeros(n)
            for c in np.unique(cells):
                if c < 0:
                    continue
                d = self.decide(v["k"], int(c))
                if d[0]:
                    target[cells == c] = 1.0
                    if self.material(v["k"], int(c)):
                        mm[cells == c] = 1.0
                if d[1] != "silent" or v["rule"] == "-":
                    v["rule"] = d[1]
            g, v["gz"] = ss.lfilter(self.gate_b, self.gate_a, target, zi=v["gz"])
            # the gate: a closed
            # gate feeds exact zeros, so skipping it is block-size independent
            g[g < 1e-9] = 0.0
            if self.live_once_rel:
                # v0.10 fix: live Block (Standard / Forgetting, Quantization
                # Off) - the return of the single block ends with the same
                # Event_release_ms fade (and last-cell release) as the
                # offline event path; before, the live return ended with a
                # cut at the block end.  Live only: the offline legacy
                # renderer (v0.8.1 regression) is unchanged.
                B = self._blen(0)
                end = v["D"] + B
                if self.cellRelN:
                    g = g * self._release_env(v["k"], cells, t, v["D"], (B - 1) // self.cellN)
                relE = min(self.relN, B)
                if t[-1] >= end - relE and self.written >= B:
                    r = end - t
                    w = np.where(r <= relE, 0.5 - 0.5 * np.cos(np.pi * np.clip(r, 0, None)
                                                              / float(relE + 1)), 1.0)
                    g = g * w
            elif self.cellRelN:
                g = g * self._release_env(v["k"], cells, t, v["D"], None)
            # block gain: computed and smoothed whether the voice sounds or
            # not, so its state never depends on where render blocks begin
            bg = np.ones(n)
            if self.normed and p[-1] >= 0:
                blk = np.floor(p / self.blockN).astype(np.int64)
                g0 = self._block_gain(0)
                for b in np.unique(blk):
                    # before the voice begins: the gain of its first block, so
                    # the first 50 ms of R1 are not a gain ramp (v0.6)
                    gb = self._block_gain(int(b)) if b >= 0 else g0
                    bg[blk == b] = self.cur_gain if gb is None else gb
                if v["bgz"] is None:
                    v["bgz"] = [(1.0 - self.bg_b[0]) * float(bg[0])]
                bg, v["bgz"] = ss.lfilter(self.bg_b, self.bg_a, bg, zi=v["bgz"])
            if not np.any(g):
                x = np.zeros(n)
            else:
                x = self._voice_signal(v, p) * (g * bg)
            x = x * v["gain"]
            pan_t = None
            if self.cp:
                # v0.10 Process Counterpoint: Layer_k(t) = x(t - D_k) x static
                # gain x DynamicGain(t) x LifecycleGain(t).  The read position
                # p = t - D_k never depends on any gain (a silent layer keeps
                # advancing, it is never restarted).
                G, pan_t = self._cp_gain(v, t, n)
                if G is not None:
                    x = x * G
                    mm = mm * G * G          # density counts the audible power
            P += (v["gain"] ** 2) * mm
            r = float(np.sqrt(np.mean(x * x)))
            v["level_db"] = 20 * math.log10(r + 1e-9)
            v["now_on"] = int(target[-1] > 0)
            if pan_t is not None and self.nch == 2 and self.cfg.routing != "discrete":
                # equal-power position that moves in time (stereo only;
                # discrete routing keeps one channel per layer)
                ang = (pan_t + 1.0) * (math.pi / 4.0)
                out[:, 0] += np.cos(ang) * x
                out[:, 1] += np.sin(ang) * x
            else:
                self._route(out, v, x)
            if stems is not None:
                stems[:, v["k"] - 1] = x       # stems: before spatial positioning

    def _cp_gain(self, v, t, n):
        """v0.10: the dynamic x lifecycle gain (linear) and the pan path of a
        layer at processor samples t; (None, None) for a static layer"""
        np = self.np
        L = v["L"]
        if L is None:
            return None, None
        tf = t / float(self.sr)
        G = None
        if L["dyn"] is not None:
            d = L["dyn"]
            db = dyn_db(d["shape"], d["start_db"], d["target_db"], tf, d["t0"], d["dur"], d["peak"])
            G = 10.0 ** (db / 20.0)
            v["dyn_now"] = float(db[-1]) if n else v["dyn_now"]
        if L["life"] is not None:
            lg = life_gain(L["life"], tf)
            G = lg if G is None else G * lg
            v["life_now"] = float(lg[-1]) if n else v["life_now"]
        pan_t = None
        if L["sp"] is not None:
            sp = L["sp"]
            pan_t = pan_pos(sp["shape"], sp["start"], sp["target"], tf, sp["t0"], sp["dur"])
            v["pan_now"] = float(pan_t[-1]) if n else v["pan_now"]
        return G, pan_t

    # ---------------- v0.8 scheduler: events ----------------
    def _blen(self, b):
        if self.once:
            if self.src_end is not None:
                return min(self.blockN, max(self.src_end, 1))   # v0.9: known offline
            return min(self.blockN, max(self.written, 1))
        if self.src_end is not None and (b + 1) * self.blockN > self.src_end:
            return max(1, self.src_end - b * self.blockN)   # v0.9: the final partial block
        return self.blockN

    def _block_end(self, b):
        """the moment block b is completely recorded (v0.9 offline: the
        final partial block ends with the source)"""
        e = (b + 1) * self.blockN
        if self.src_end is not None:
            e = min(e, max(self.src_end, b * self.blockN + 1)) if not self.once else \
                min(e, max(self.src_end, 1))
        return e

    def _first_onset(self, b):
        return self._block_end(b) + self.margin

    def _new_event(self, b, k, due, onset=None, reason="", legal=None):
        e = dict(b=b, k=k, due=int(due), onset=None, nominal=None, reason=reason, gz=None,
                 done=False, rule="-", sounded=0)
        self.events[(b, k)] = e
        if onset is not None:
            self._set_onset(e, int(onset), reason, legal)
        return e

    def _set_onset(self, e, nominal, reason, legal=None):
        """v0.9: the nominal onset, then the quantization layer, then the
        legality check (an onset is never before its block is recorded,
        nor - Responsive - before the release that authorised it)"""
        e["reason"] = reason
        L = self._first_onset(e["b"]) if legal is None else max(legal, self._first_onset(e["b"]))
        if self.quant_on:
            self._quantize(e, nominal, L)
        else:
            e["nominal"], e["onset"] = nominal, nominal
            e.update(q=None, strength=0.0, grid=0.0, shift=0.0, qpolicy="")
        e["end"] = e["onset"] + self._blen(e["b"])
        self._log_event(e)

    def _quantize(self, e, nominal, L):
        """v0.9 repetition-onset quantization (sample-exact).  Grids live on
        session time (0 = START offline and live, i.e. clock - margin).
          q        = the grid position: Forward = the first at or after the
                     nominal onset, Nearest = the nearer one (ties forward)
          onset    = nominal + strength x (q - nominal)
        If that onset lies before L (the earliest legal onset), the next
        grid position whose attracted onset is >= L is taken instead: a
        moved event only ever goes FORWARD in that case (policy 'forward
        (legal onset)', counted and logged).  Duration, speed, material,
        repetition identity, gains and routing are untouched."""
        cfg = self.cfg
        k = e["k"]
        G, ph = self.gridN[k - 1], self.phaseN[k - 1]
        s = float(nominal - self.margin)
        a = cfg.q_strength(s / self.sr, k)
        x = (s - ph) / G
        qf = ph + math.ceil(x - 1e-9) * G
        qb = ph + math.floor(x + 1e-9) * G
        if cfg.quant_dir == "forward":
            q = qf
        else:
            q = qb if (s - qb) < (qf - s) else qf
        t = int(round(s + a * (q - s))) + self.margin
        policy = ""
        if t < L:
            policy = "forward (legal onset)"
            if a <= 1e-12:
                t, q = L, s
            else:
                need = s + (L - self.margin - s) / a
                q = ph + math.ceil((need - ph) / G - 1e-9) * G
                t = int(round(s + a * (q - s))) + self.margin
                if t < L:
                    t = L                    # (rounding guard)
            self.q_stats["resolved"] += 1
        e.update(nominal=int(nominal), onset=int(t), q=q + self.margin, strength=a,
                 grid=G / self.sr, shift=(t - nominal) / float(self.sr), qpolicy=policy)
        st = self.q_stats
        st["n"] += 1
        st["moved"] += int(t != nominal)
        st["sum_abs"] += abs(t - nominal)
        st["max_post"] = max(st["max_post"], t - nominal)
        st["max_adv"] = max(st["max_adv"], nominal - t)

    def _log_event(self, e):
        self.ev_count[e["reason"]] = self.ev_count.get(e["reason"], 0) + 1
        self.ev_log.append((e["b"] + 1, e["k"], e["b"] * self.blockN / float(self.sr),
                            e["due"] / float(self.sr), e["onset"] / float(self.sr), e["reason"]))
        self.ev_dicts.append(e)
        self.ev_lo = e["onset"] if self.ev_lo is None else min(self.ev_lo, e["onset"])
        self.ev_hi = max(self.ev_hi, e["end"])

    def _plan_temporal(self, t_end):
        """Temporal Convergence: every return of block b is a complete event;
        R1 starts when the block is recorded (+ margin), R(k+1) starts
        interval_at(onset of Rk) later.  Onsets move - never the read speed.
        Blocks are planned one block ahead (deterministic)."""
        cfg = self.cfg
        while True:
            b = self.next_block_ev
            if self.once and b > 0:
                return
            if self.n_blocks is not None and b >= self.n_blocks:
                return                        # v0.9: no events for blocks after the source
            o = self._first_onset(b)
            if o >= t_end + self.blockN:
                return
            for k in range(1, cfg.reps + 1):
                # v0.9: every successive NOMINAL onset is scheduled from the
                # previous NOMINAL onset (never from a quantized one), so the
                # quantization layer cannot accumulate a timing drift
                self._new_event(b, k, o, o, "nominal")
                # the trajectory runs on the recording clock (offline = live)
                o += int(round(cfg.interval_at((o - self.margin) / float(self.sr)) * self.sr))
            self.next_block_ev += 1

    def _activity_update(self):
        """10 ms frames of the memory (live: the PROTECTED microphone - the
        loudspeakers' leakage is held back there; offline: the source)"""
        np = self.np
        while (self.act_next + 1) * self.hop <= self.written and \
                self.act_next * self.hop >= self.written - self.N + READ_GUARD:
            f = self.act_next
            seg = self.read(np.arange(f * self.hop, (f + 1) * self.hop, dtype=np.float64))
            self.act_db.append(10 * math.log10(float(np.mean(seg * seg)) + 1e-20))
            self.act_next += 1
            if len(self.act_db) > int(30.0 / 0.01):
                self.act_db.popleft()
                self.act_base += 1
        if self.act_next * self.hop < self.written - self.N + READ_GUARD:
            # (very far behind: skip what the memory no longer holds)
            self.act_next = (self.written - self.N + READ_GUARD) // self.hop + 1
            self.act_db.clear()
            self.act_base = self.act_next

    def _activity_at(self, tau):
        """performer state seen at tick tau (sample): uses the frame that
        ended ACT_LAG_S earlier.  Returns (active, onset_now)."""
        cfg = self.cfg
        f = (tau - int(round(ACT_LAG_S * self.sr))) // self.hop - 1
        was = self.act_state
        if f >= 0:
            beyond = self.src_end is not None and self.src_done() and \
                (f + 1) * self.hop > self.src_end and f >= self.act_next
            if beyond:
                # v0.9 offline: after the end of the source nobody plays any
                # more - the activity is silence (not "not measured yet")
                if (f - self.act_above) * self.hop >= ACT_HOLD_S * self.sr:
                    self.act_state = 0
            elif f >= self.act_next or f < self.act_base:
                self.act_late += 1 if f >= self.act_next else 0
            else:
                lv = self.act_db[f - self.act_base]
                above = lv > cfg.resp_threshold
                if above and self.leak_coupling_db is not None and self.out_fr:
                    a = max(self.out_fr_base, f - 30)
                    b = min(self.out_fr_base + len(self.out_fr), f + 6)
                    if b > a:
                        top = max(self.out_fr[i - self.out_fr_base] for i in range(a, b))
                        if lv < top + self.leak_coupling_db + RESP_LEAK_MARGIN_DB:
                            above = False
                            self.act_masked += 1
                if above:
                    self.act_state = 1
                    self.act_above = f
                elif lv < cfg.resp_threshold - ACT_HYST_DB and \
                        (f - self.act_above) * self.hop >= ACT_HOLD_S * self.sr:
                    self.act_state = 0
        onset = self.act_state == 1 and was == 0
        if onset:
            self.act_onsets += 1
        return self.act_state, onset

    def _plan_responsive(self, t_end):
        """Responsive Memory: a small state machine on a 10 ms tick.
        A return becomes DUE at its nominal time (R1: the block is recorded;
        R(k+1): Interval_s after Rk actually began).  A due return WAITS and
        is RELEASED - strategy 'silence': while the performer is inactive;
        'onset': at the performer's next new gesture - or FORCED after
        Maximum_wait_s.  One release per tick, releases >= RESP_MIN_GAP_S
        apart: a gesture releases one memory, not all of them, and the
        machine keeps its own order (Rk before Rk+1)."""
        cfg = self.cfg
        gap = int(round(RESP_MIN_GAP_S * self.sr))
        mw = int(round(cfg.max_wait * self.sr))
        lagN = int(round(ACT_LAG_S * self.sr))
        while self.tick_t < t_end:
            tau = self.tick_t
            while not (self.once and self.next_block_ev > 0):
                b = self.next_block_ev
                if self.n_blocks is not None and b >= self.n_blocks:
                    break                     # v0.9: no blocks after the source
                due = self._first_onset(b)
                if due > tau:
                    break
                self._new_event(b, 1, due)
                self.next_block_ev += 1
            # v0.9 END-OF-SOURCE POLICY (offline): once the source has ended
            # and the activity lag has passed, no performer can act any more -
            # a due return no longer waits: it is released at the next tick
            # the release gap allows ('exhausted'); Maximum_wait_s still bounds
            exhausted = self.src_end is not None and self.src_done() and \
                tau - lagN >= self.src_end
            active, onset = self._activity_at(tau)
            if onset:
                # a gesture keeps its claim for RESP_ARM_S (the minimum gap
                # between releases may make it wait that long)
                self.armed_until = tau + int(round(RESP_ARM_S * self.sr))
            waiting = sorted((e for e in self.events.values()
                              if e["onset"] is None and e["due"] <= tau),
                             key=lambda e: (e["due"], e["b"], e["k"]))
            rel = []
            # the bound first: every return that has waited Maximum_wait_s
            # is released now, whatever the performer does (waiting is never
            # longer than Maximum_wait_s + one tick)
            for e in waiting:
                if tau - e["due"] >= mw:
                    rel.append((e, "forced"))
            if not rel and waiting and tau - self.last_release >= gap:
                e = waiting[0]
                if cfg.resp_strategy == "silence" and not active:
                    rel.append((e, "silence"))
                elif cfg.resp_strategy == "onset" and tau <= self.armed_until:
                    rel.append((e, "onset"))
                    self.armed_until = -1
                elif exhausted:
                    rel.append((e, "exhausted"))
            for e, why in rel:
                # v0.9: the release AUTHORISES the return at tau; quantization
                # may only move it later (never before tau), and Rk+1 never
                # sounds before Rk of the same block.  The next return of the
                # block becomes due Interval_s after the AUTHORISATION (as in
                # v0.8), so quantization does not accumulate along the chain
                prev = self.events.get((e["b"], e["k"] - 1))
                legal = tau if prev is None or prev["onset"] is None else max(tau, prev["onset"])
                self._set_onset(e, tau, why, legal=legal)
                self.last_release = tau
                if e["k"] < cfg.reps:
                    self._new_event(e["b"], e["k"] + 1, tau + int(round(cfg.interval * self.sr)))
            self.tick_t += self.tick

    # ---------------- v0.9 temporal articulation ----------------
    def _peek(self, k, c1, t_rs, t_play):
        """the decision for cell c1 of repetition k, taken t_rs (clock)
        BEFORE it plays - only when it can no longer change: the cell is
        forgotten (deterministic), or everything its rule is judged against
        (its block / its window) has been recorded and analysed by t_rs.
        Otherwise None: the release falls back to the v0.8 gate.  A cached
        decision is the same one the cell gets when it plays."""
        key = (k, c1)
        if key in self.dec:
            d = self.dec[key]
            return None if d[1] == "pending" else d
        if self.cfg.process == "forgetting" and k >= self.forget_from(c1):
            return self.decide(k, c1, t_play)
        cN = self.cellN
        if self.block:
            b1 = c1 // self.nbc
            if self.once and b1 > 0:
                return None
            if self.n_blocks is not None and b1 >= self.n_blocks:
                return None
            if self._first_onset(b1) > t_rs:
                return None
            c_hi = self.nbc - 1 if self.once else (b1 + 1) * self.nbc - 1
        else:
            c_hi = (c1 * cN + self.voices[k - 1]["D"]) // cN - 1
            if (c_hi + 1) * cN + self.margin > t_rs:
                return None
        if self.src_end is not None:
            if c1 * cN >= self.src_end:
                return None
            c_hi = min(c_hi, (self.src_end - 1) // cN)
        if self.next_cell <= c_hi:
            return None
        d = self.decide(k, c1, t_play)
        return None if d[1] == "pending" else d

    def _release_env(self, k, cells, tclk, off, last_cell):
        """the cell release (Cell_release_ms > 15 ms) as a multiplier of the
        gate: in the last cellRelN samples of a sounding cell whose
        successor is held back / forgotten, a raised cosine 1 -> 0 that is
        exactly 0 on the cell's last sample; in the held-back cell after it,
        0 (the 15 ms gate tail would play rejected material).  Cell c plays
        from clock c x cellN + off.  last_cell: the last cell of a CUT event
        (its end belongs to Event_release_ms).  Decided once per cell, when
        the clock reaches the release - block-size independent."""
        np = self.np
        cN, R = self.cellN, self.cellRelN
        env = np.ones(len(cells))
        t_end = int(tclk[-1]) + 1
        for c in np.unique(cells):
            c = int(c)
            m = cells == c
            d = self.dec.get((k, c))
            if d is not None and d[0]:
                if last_cell is not None and c == last_cell:
                    continue
                bnd = (c + 1) * cN + off             # clock of the boundary
                t_rs = bnd - R
                sh = self.shape.get((k, c))
                if sh is None:
                    if t_end <= t_rs:
                        continue                     # the release has not begun yet
                    d1 = self._peek(k, c + 1, t_rs, bnd)
                    sh = d1 is not None and not d1[0]
                    self.shape[(k, c)] = sh
                    if d1 is None:
                        self.rel_stats["unknown"] += 1
                    elif sh:
                        self.rel_stats["shaped"] += 1
                if sh:
                    r = (bnd - tclk[m]).astype(np.float64)   # samples left: cellN .. 1
                    x = np.clip((r - 1.0) / max(1.0, R - 1.0), 0.0, 1.0)
                    env[m] = np.where(r <= R, 0.5 - 0.5 * np.cos(np.pi * x), 1.0)
            elif self.shape.get((k, c - 1)):
                env[m] = 0.0
        return env

    def plan(self, t1):
        """v0.9 the scheduler for clock < t1: Responsive releases, or the
        fixed / Temporal spacing (Standard and Forgetting: interval_at is
        the constant Interval_s)"""
        if self.cfg.process == "responsive":
            self._plan_responsive(t1)
        else:
            self._plan_temporal(t1)

    def complete(self):
        """v0.9 offline: every block of the source has been scheduled and
        every return has been resolved (has an onset)"""
        if not self.evmode or self.n_blocks is None:
            return False
        if self.next_block_ev < self.n_blocks:
            return False
        return all(e["onset"] is not None for e in self.events.values()) and \
            all((b, self.cfg.reps) in self.events and self.events[(b, self.cfg.reps)]["onset"]
                is not None for b in range(max(0, self.n_blocks - 1), self.n_blocks))

    def natural_end(self):
        """v0.9 offline: the clock at which the last scheduled return ends
        (evmode, once complete()), or the end of the last fixed-distance
        voice (the continuous delay); never before the source ends"""
        if self.evmode:
            return max(self.ev_hi, self.src_end or 0)
        return (self.src_end or 0) + max(v["D"] for v in self.voices)

    def layer_span(self, v, src_end=None):
        """v0.10: (a, b) samples in which layer v can be heard - its natural
        availability [D_k, T + D_k] intersected with its structural
        lifecycle (entry fade start .. exit fade end); None = never audible"""
        T = self.src_end if src_end is None else src_end
        a, b = v["D"], (T or 0) + v["D"]
        L = v.get("L")
        if L is not None and L.get("life") is not None:
            lf = L["life"]
            if lf["entry"] is not None:
                a = max(a, int(math.floor(lf["entry"] * self.sr)))
            if lf["exit"] is not None:
                b = min(b, int(math.ceil((lf["exit"] + lf["exit_fade"]) * self.sr)))
        return (a, b) if b > a else None

    def plan_bounds(self, dry):
        """(lead, end) of what is planned to sound: the first scheduled
        onset (0 when the dry source is in the output) and the natural end"""
        if self.evmode:
            lead = self.ev_lo if self.ev_lo is not None else 0
        else:
            sp = [self.layer_span(v) for v in self.voices]
            sp = [x for x in sp if x is not None]
            lead = min(a for a, _ in sp) if sp else min(v["D"] for v in self.voices)
        if dry:
            lead = 0
        return lead, self.natural_end()

    def sound_bounds(self, dry):
        """v0.9 trimming boundaries from EVENT BOUNDARIES AND PROVENANCE (not
        from amplitude): the span from the first onset to the last end of
        the returns that really sounded (at least one cell passed by the
        selection / memory), joined with the source itself when the dry
        signal is part of the output.  Everything outside it is silence the
        scheduler introduced; everything inside (pauses, quiet material,
        decays, fades, the source's own silence) is kept."""
        spans = []
        if self.evmode:
            if self.snd_lo is not None:
                spans = [(self.snd_lo, self.snd_hi)]
        else:
            for v in self.voices:
                if self.counts[v["k"] - 1][0] > 0:
                    sp = self.layer_span(v)
                    if sp is not None:
                        spans.append(sp)
        if dry and self.src_end:
            spans.append((0, self.src_end))
        if not spans:
            return 0, 0
        return min(a for a, _ in spans), max(b for _, b in spans)

    def _render_events(self, t, n, out, stems, P):
        np, ss = self.np, self.ss
        t0, t1 = int(t[0]), int(t[0]) + n
        self.plan(t1)
        for v in self.voices:
            v["now_on"] = 0
        acc = {}
        for key in sorted(self.events):
            e = self.events[key]
            o = e["onset"]
            if o is None or e["done"]:
                continue
            B = self._blen(e["b"])
            if o >= t1:
                continue
            end = o + B
            e["end"] = end                       # (live Block: known once recorded)
            i0, i1 = max(0, o - t0), min(n, end - t0)
            if i1 <= i0:
                if end <= t0:
                    e["done"] = True
                continue
            v = self.voices[e["k"] - 1]
            if e["gz"] is None:
                prev = self.events.get((e["b"] - 1, e["k"]))
                # an event that continues its predecessor exactly (same
                # voice, next block, no gap) keeps its gate state: no fade
                seam = prev is not None and prev.get("gz_end") and not prev.get("cut", True) \
                    and prev["onset"] + self._blen(prev["b"]) == o
                e["gz"] = list(prev["gz_end"]) if seam else [0.0]
                e["bg_from"] = prev.get("bg_last") if seam else None
            p = e["b"] * self.blockN + (t[i0:i1] - o)
            cells = np.floor(p / self.cellN).astype(np.int64)
            target = np.zeros(i1 - i0)
            for c in np.unique(cells):
                d = self.decide(e["k"], int(c), o + int(c) * self.cellN - e["b"] * self.blockN)
                if d[0]:
                    target[cells == c] = 1.0
                    if self.material(e["k"], int(c)):
                        P[i0:i1][cells == c] += v["gain"] ** 2
                if d[1] != "silent" or e["rule"] == "-":
                    e["rule"] = d[1]
            g, e["gz"] = ss.lfilter(self.gate_b, self.gate_a, target, zi=e["gz"])
            g[g < 1e-9] = 0.0
            relE = min(self.relN, B)
            if t0 + i1 > end - max(relE, self.cellRelN):
                if "cut" not in e:
                    # decided once, when the last 10 ms (v0.9: the release)
                    # begin: does the next block of this repetition follow
                    # seamlessly?  If not the event is cut here - a fade
                    # (Event_release_ms) instead of a click
                    nxt = self.events.get((e["b"] + 1, e["k"]))
                    e["cut"] = nxt is None or nxt["onset"] != end
            if self.cellRelN:
                lastc = (e["b"] * self.blockN + B - 1) // self.cellN if e.get("cut", True) else None
                off = o - e["b"] * self.blockN
                g = g * self._release_env(e["k"], cells, t[i0:i1], off, lastc)
            if t0 + i1 > end - relE and e.get("cut"):
                r = end - (t0 + np.arange(i0, i1))
                w = np.where(r <= relE, 0.5 - 0.5 * np.cos(np.pi * r / float(relE + 1)), 1.0)
                g = g * w
            if t0 + i1 >= end:
                e["gz_end"] = list(e["gz"])
                e["done"] = True
            if np.any(target) and not e["sounded"]:
                e["sounded"] = 1                  # v0.9: it really sounded (trimming, display)
                self.snd_lo = o if self.snd_lo is None else min(self.snd_lo, o)
                self.snd_hi = max(self.snd_hi or 0, e["end"])
            bgv = 1.0
            if self.normed:
                gb = self._block_gain(e["b"])
                bgv = self.cur_gain if gb is None else gb
                if self.smooth_seams:
                    # v0.9: a seamless continuation glides from the previous
                    # block's gain over 50 ms (no gain step inside the sound)
                    if e.get("bgz") is None:
                        g0 = e.get("bg_from")
                        e["bgz"] = [(1.0 - self.bg_b[0]) * float(bgv if g0 is None else g0)]
                    bgv, e["bgz"] = ss.lfilter(self.bg_b, self.bg_a, np.full(i1 - i0, bgv),
                                               zi=e["bgz"])
                    e["bg_last"] = float(bgv[-1])
            x = np.zeros(n)
            if np.any(g):
                x[i0:i1] = self.read(p) * g * (bgv * v["gain"])
            acc.setdefault(v["k"], np.zeros(n))
            acc[v["k"]] += x
            v["rule"] = e["rule"]
            v["now_on"] = max(v["now_on"], int(target[-1] > 0) if t0 + i1 < end else 0)
            v["cur_ev"] = key
        for v in self.voices:
            x = acc.get(v["k"])
            if x is None:
                v["level_db"] = -120.0
                continue
            v["level_db"] = 20 * math.log10(float(np.sqrt(np.mean(x * x))) + 1e-9)
            self._route(out, v, x)
            if stems is not None:
                stems[:, v["k"] - 1] = x
        # bookkeeping: forget events that ended long ago
        if len(self.events) > 4 * len(self.voices) + 8:
            for key in [kk for kk, e in self.events.items()
                        if e["done"] and e["onset"] + self._blen(e["b"]) < t0 - 2 * self.blockN]:
                del self.events[key]

    def interval_now(self):
        return self.cfg.interval_at(max(0, self.rendered - self.latency - self.margin) /
                                    float(self.sr))

    # ---------------- display ----------------
    def _lv(self, c):
        return str(int(clamp((self.cells[c]["level"] + 60.0) / 6.0, 0, 9)))

    def lanes(self):
        """Age strings, index 0 = newest completed cell.  memory: '.' silent,
        '0'-'9' level; lane k: '.' not reached / silent, '-' blocked,
        '0'-'9' passed with level."""
        if self.block:
            return self._lanes_block()
        cn = self.next_cell - 1
        st = self._window(cn) if cn >= 0 else None
        thr = st["thr"] if st else -70.0
        mem = []
        for j in range(self.ncells):
            c = cn - j
            mem.append(self._lv(c) if (c >= 0 and c in self.cells and
                                       self.cells[c]["level"] > thr) else ".")
        out = ["".join(mem)]
        for v in self.voices:
            s = []
            for j in range(self.ncells):
                c = cn - j
                d = self.dec.get((v["k"], c))
                if d is None or d[1] == "silent":
                    s.append(".")
                elif d[1] == "forgotten":
                    s.append("x")                # v0.8: forgotten (gone for good)
                elif d[0]:
                    s.append(self._lv(c) if c in self.cells else "5")
                else:
                    s.append("-")
            out.append("".join(s))
        return out

    def rec_block(self):
        if self.once:
            return 0
        return self.written // self.blockN

    def lane_block(self, v):
        """block index voice v plays (or will play next), position in s"""
        if self.evmode:
            now = self.rendered - self.latency
            best = None
            for e in self.events.values():
                if e["k"] != v["k"] or e["onset"] is None:
                    continue
                if e["onset"] <= now and (best is None or e["onset"] > best["onset"]):
                    best = e
            if best is None:
                return 0, -1.0
            return best["b"], (now - best["onset"]) / float(self.sr)
        q = self.rendered - self.latency - v["D"]
        if self.once:
            return 0, q / float(self.sr)
        if q < 0:
            return 0, q / float(self.sr)
        b = q // self.blockN
        return int(b), (q - b * self.blockN) / float(self.sr)

    def _lanes_block(self):
        """Block strings, index 0 = first cell of the block (left).  The
        memory lane is the block being recorded; lane k the block repetition
        k is playing."""
        b0 = self.rec_block()
        base = b0 * self.nbc
        st = self._window(base + self.nbc - 1) if self.cells else None
        thr = st["thr"] if st else -70.0
        mem = []
        for j in range(self.nbc):
            c = base + j
            if c in self.cells:
                mem.append(self._lv(c) if self.cells[c]["level"] > thr else ".")
            elif c * self.cellN < self.written:
                mem.append("r")                  # recorded, not analysed yet
            else:
                mem.append(" ")
        out = ["".join(mem)]
        for v in self.voices:
            b, _ = self.lane_block(v)
            s = []
            for j in range(self.nbc):
                c = b * self.nbc + j
                d = self.dec.get((v["k"], c))
                if d is None or d[1] == "silent":
                    s.append(".")
                elif d[1] == "forgotten":
                    s.append("x")                # v0.8: forgotten (gone for good)
                elif d[0]:
                    s.append(self._lv(c) if c in self.cells else "5")
                else:
                    s.append("-")
            out.append("".join(s))
        return out

    def phase(self):
        if not self.block:
            return "delay"
        if self.loop:
            return "looping"
        if not self.block_done():
            return "recording"
        return "done" if self.finished() else "playing"


    def status_pairs(self):
        cfg = self.cfg
        ln = self.lanes()
        el = self.written / float(self.sr)
        now = (self.rendered - self.latency) / float(self.sr) if self.block else el
        lg = self.limiter.g_now if self.limiter else 1.0
        bgs = [self.bgain[b] for b in sorted(self.bgain)]
        rb = self.rec_block()
        pairs = [("elapsed", fnum(el, 1)), ("sr", self.sr), ("range", fnum(cfg.range_s, 2)),
                 ("interval", fnum(cfg.interval, 3)), ("reps", cfg.reps),
                 ("cell", fnum(cfg.cell_s, 3)), ("ncells", self.ncells),
                 ("selection", cfg.selection),
                 ("seed", cfg.seed), ("input_db", fnum(self.in_db, 1)),
                 ("out_db", fnum(self.out_db, 1)),
                 ("limiter_db", fnum(20 * math.log10(max(lg, 1e-6)), 1)),
                 ("clipped", self.clipped), ("mem", ln[0]),
                 ("structure", self.structure), ("phase", self.phase()),
                 ("rec_s", fnum((min(self.written, self.blockN) if self.once else
                                 self.written - rb * self.blockN) / float(self.sr), 1)),
                 ("rec_block", rb + 1),
                 ("block_s", fnum(self.blockN / float(self.sr), 2)),
                 ("clock_s", fnum(self.rendered / float(self.sr), 1)),
                 ("block_gain_db", fnum(20 * math.log10(bgs[-1]), 1) if bgs else ""),
                 ("norm_db", fnum(20 * math.log10(max(self.cur_gain, 1e-6)), 1)
                  if self.normed else "off"),
                 ("session_db", fnum(self.sess_db, 1) if self.sess_db is not None else ""),
                 ("density_db", fnum(20 * math.log10(max(self.dens_now, 1e-6)), 1)),
                 ("out_peak_db", fnum(20 * math.log10(max(self.peak, 1e-6)), 1)),
                 ("limiter_share", fnum(100.0 * self.limiter.share(), 1) if self.limiter else "0"),
                 ("limiter_min_db", fnum(20 * math.log10(max(self.limiter.min_gain, 1e-6)), 1)
                  if self.limiter else "0")]
        if cfg.selection == "undercurrent":
            pairs.append(("epoch", max(0, self.next_cell - 1) // self.period_cells))
        pairs += self.process_pairs()
        for v, s in zip(self.voices, ln[1:]):
            k = v["k"]
            b, pos = self.lane_block(v) if self.block else (0, 0.0)
            pairs += [("lane%d" % k, s), ("lane%d_name" % k, v["name"]),
                      ("lane%d_rule" % k, v["rule"]), ("lane%d_db" % k, fnum(v["level_db"], 1)),
                      ("lane%d_on" % k, v["now_on"]), ("lane%d_pan" % k, fnum(v["pan"], 2)),
                      ("lane%d_in" % k, fnum(self._next_in(v, now), 1)),
                      ("lane%d_pos" % k, fnum(pos, 2)), ("lane%d_blk" % k, b + 1),
                      ("lane%d_pass" % k, self.counts[k - 1][0]),
                      ("lane%d_block" % k, self.counts[k - 1][1]),
                      ("lane%d_forgot" % k, self.counts[k - 1][2])]
            if self.evmode:
                e, est = self.lane_event(k)
                pairs += [("lane%d_state" % k, est),
                          ("lane%d_shift" % k, fnum(e.get("shift", 0.0), 2) if e is not None and
                           e.get("onset") is not None else ""),
                          ("lane%d_grid" % k, fnum(cfg.grids[k - 1], 3) if self.quant_on else "")]
            if not self.block:
                # v0.10: the actual delay and the counterpoint state of the layer
                pairs += [("lane%d_D" % k, fnum(v["D"] / float(self.sr), 3)),
                          ("lane%d_avail" % k, int(self.written >= v["D"] and self.written > 0)),
                          ("lane%d_dyn_db" % k, fnum(v["dyn_now"], 1) if v["L"] is not None and
                           v["L"]["dyn"] is not None else ""),
                          ("lane%d_panpos" % k, fnum(v["pan_now"], 2)),
                          ("lane%d_life" % k, fnum(v["life_now"], 3) if v["L"] is not None and
                           v["L"]["life"] is not None else "")]
        if not self.block:
            pairs += [("cd_arch", cfg.cd_arch), ("cd_dmax", fnum(max(cfg.delays), 3)),
                      ("formal_s", fnum(self.rendered / float(self.sr) -
                                        (cfg.formal["origin"] if cfg.formal else 0.0), 2)),
                      ("formal_len", fnum(cfg.formal["length"], 2) if cfg.formal and
                       cfg.formal["length"] else "")]
        return pairs

    def _next_in(self, v, now):
        """seconds until repetition v next begins (v0.8: scheduled events)"""
        if not self.evmode:
            return max(0.0, v["D"] / float(self.sr) - now)
        t = self.rendered - self.latency
        nxt = [e["onset"] if e["onset"] is not None else e["due"]
               for e in self.events.values() if e["k"] == v["k"] and
               (e["onset"] is None or e["onset"] > t)]
        return max(0.0, (min(nxt) - t) / float(self.sr)) if nxt else 0.0

    def lane_event(self, k):
        """v0.9: the return of repetition k that matters now - the one
        sounding, else the next one (released or still waiting) - and its
        state: active / scheduled (onset known, in the future) / waiting
        (due, not yet released) / idle"""
        now = self.rendered - self.latency
        best, state = None, "idle"
        for e in self.events.values():
            if e["k"] != k:
                continue
            if e["onset"] is not None and e["onset"] <= now < e.get("end", e["onset"]):
                if state != "active" or e["onset"] > best["onset"]:
                    best, state = e, "active"
        if best is None:
            for e in self.events.values():
                if e["k"] != k:
                    continue
                t = e["onset"] if e["onset"] is not None else e["due"]
                if e["onset"] is None and e["due"] > now:
                    continue
                if (e["onset"] is None or e["onset"] > now) and (best is None or t < bt):
                    best, bt = e, t
                    state = "waiting" if e["onset"] is None else "scheduled"
        return best, state

    def quant_pairs(self):
        cfg = self.cfg
        if not self.quant_on:
            return [("quant", "off")]
        now_s = max(0, self.rendered - self.latency - self.margin) / float(self.sr)
        st = self.q_stats
        return [("quant", cfg.quant), ("quant_dir", cfg.quant_dir), ("q_traj", cfg.q_traj),
                ("grid_phase", cfg.grid_phase),
                ("grids", ",".join("%.3f" % g for g in cfg.grids)),
                ("strength_now", ",".join("%.0f" % (100 * cfg.q_strength(now_s, k))
                                          for k in range(1, cfg.reps + 1))),
                ("q_progress", fnum(100 * clamp(now_s / cfg.q_transition, 0, 1), 0)
                 if cfg.q_traj != "static" else "-"),
                ("q_events", st["n"]), ("q_moved", st["moved"]), ("q_resolved", st["resolved"]),
                ("q_mean_shift_s", fnum(st["sum_abs"] / float(max(1, st["n"])) / self.sr, 3)),
                ("q_max_post_s", fnum(st["max_post"] / float(self.sr), 3)),
                ("q_max_adv_s", fnum(st["max_adv"] / float(self.sr), 3))]

    def process_pairs(self):
        """v0.8 status of the compositional process / routing"""
        cfg = self.cfg
        pr = [("process", cfg.process), ("routing", cfg.routing), ("channels", self.nch)]
        pr += self.quant_pairs()
        pr += [("event_release_ms", fnum(1000.0 * self.relN / self.sr, 1)),
               ("cell_release_ms", fnum(1000.0 * (self.cellRelN or GATE_RAMP_S * self.sr) / self.sr, 1)),
               ("cell_release_limited", int(self.cell_rel_clamped)),
               ("cell_releases_shaped", self.rel_stats["shaped"]),
               ("cell_releases_gate", self.rel_stats["unknown"])]
        if cfg.process == "forgetting":
            pr += [("retention", fnum(100 * cfg.retention, 0)), ("forget_rate", fnum(cfg.forget_rate, 2)),
                   ("forgotten_cells", self.forgotten_cells),
                   ("forgotten_heard", sum(c[2] for c in self.counts))]
        elif cfg.process == "temporal":
            X = self.interval_now()
            prog = clamp(max(0, self.rendered - self.latency - self.margin) / float(self.sr) /
                         cfg.transition, 0, 1)
            pr += [("trajectory", cfg.trajectory), ("interval_now", fnum(X, 2)),
                   ("interval_start", fnum(cfg.interval, 2)), ("target", fnum(cfg.target, 2)),
                   ("transition", fnum(cfg.transition, 0)), ("progress", fnum(100 * prog, 0))]
        elif cfg.process == "responsive":
            now = self.rendered
            wait = [e for e in self.events.values() if e["onset"] is None and e["due"] <= now]
            w = min(wait, key=lambda e: e["due"]) if wait else None
            pr += [("strategy", cfg.resp_strategy), ("performer", "active" if self.act_state else "silent"),
                   ("waiting", "R%d of block %d for %.1f s" % (w["k"], w["b"] + 1, (now - w["due"]) / float(self.sr))
                    if w else "-"), ("waiting_n", len(wait)),
                   ("rel_silence", self.ev_count.get("silence", 0)), ("rel_onset", self.ev_count.get("onset", 0)),
                   ("rel_forced", self.ev_count.get("forced", 0)), ("onsets", self.act_onsets),
                   ("activity_late", self.act_late), ("max_wait", fnum(cfg.max_wait, 1)),
                   ("own_playback_ignored", self.act_masked),
                   ("threshold_db", fnum(cfg.resp_threshold, 1))]
        return pr

    def summary_lines(self):
        cfg = self.cfg
        bgs = [20 * math.log10(self.bgain[b]) for b in sorted(self.bgain)
               if b not in self.quiet_blocks]
        lm = self.limiter.min_gain if self.limiter else 1.0
        L = ["version=" + VERSION, "structure=" + self.structure,
             "block_s=%.3f" % (self.blockN / float(self.sr)),
             "block_gain_db=%s" % ("%.2f" % bgs[0] if len(bgs) == 1 else
                                   ("%.2f..%.2f" % (min(bgs), max(bgs)) if bgs else "0.00")),
             "blocks=%d" % len(bgs), "quiet_blocks=%d" % len(self.quiet_blocks),
             "range=%.3f" % cfg.range_s, "reps=%d" % cfg.reps,
             "interval=%.3f" % cfg.interval, "interval_requested=%.3f" % cfg.interval_req,
             "interval_clamped=%d" % int(cfg.interval_clamped), "cell=%.3f" % cfg.cell_s,
             "selection=" + cfg.selection,
             "crescendo_db=%.2f" % cfg.crescendo_db, "seed=%d" % cfg.seed,
             "peak=%.4f" % self.peak,
             "limiter_min_db=%.2f" % (20 * math.log10(max(lm, 1e-6))),
             "limiter_share_pct=%.2f" % (100.0 * self.limiter.share() if self.limiter else 0.0),
             "first_db=%.2f" % cfg.first_db, "density=%.2f" % cfg.density,
             "session_level_db=%s" % ("%.2f" % self.sess_db if self.sess_db is not None else "-"),
             "density_min_db=%.2f" % (20 * math.log10(max(self.dens_min, 1e-6))),
             "clipped=%d" % self.clipped, "resyncs=%d" % self.resyncs,
             "process=" + cfg.process, "routing=" + cfg.routing, "channels=%d" % self.nch]
        L += ["%s=%s" % kv for kv in self.process_pairs()[3:]]
        if self.evmode:
            L.append("events=%d" % sum(self.ev_count.values()))
            L += ["released_%s=%d" % kv for kv in sorted(self.ev_count.items())]
        for v in self.voices:
            k = v["k"]
            L.append("lane%d=%s|%.2f|%d|%d|%.1f|%d" % (k, v["name"], v["D"] / float(self.sr),
                                                        self.counts[k - 1][0],
                                                        self.counts[k - 1][1], v["cres_db"],
                                                        self.counts[k - 1][2]))
        return L


def import_dsp():
    import numpy as np
    import scipy.signal                     # noqa: F401
    import scipy.ndimage                    # noqa: F401
    return np


# ============================================================
# offline render
# ============================================================
def render_array(x, sr, cfg, block=1024, keep_log=True, stems=False, sink=None):
    """Offline render.  Without sink: returns (output, processor) as arrays.
    v0.8.1 with sink(mix_block, stems_block or None): nothing is kept in
    memory - every block goes to sink as soon as it exists (limiter latency
    compensated, stems aligned with it), and (None, processor) returns.
    v0.9: out_mode 'legacy' = the v0.8.1 renderer (zero-padded to a fixed
    length, sample for sample as before); every other mode renders the
    source duration-aware until the memory is exhausted (Natural
    Completion) - the trimming / fitting happens in offline_compose."""
    if cfg.layers is None and cfg.structure == "delay" and cfg.cd_arch != "classic":
        errs = cd_offline_errors(cfg, sr, len(x))
        if errs:
            raise ValueError("; ".join(errs))
    if cfg.out_mode != "legacy":
        return _render_natural(x, sr, cfg, block, keep_log, stems, sink)
    return _render_legacy(x, sr, cfg, block, keep_log, stems, sink)


def cd_offline_errors(cfg, sr, n_in):
    """v0.10 offline: the memory allocation (never shortened, refused above
    the limit) and the formal clock of the counterpoint trajectories"""
    _, _, err = memory_report(cfg, sr)
    if err:
        return [err]
    return prepare_formal(cfg, sr, source_s=n_in / float(sr), live=False)


def _render_natural(x, sr, cfg, block, keep_log, stems, sink):
    """v0.9 duration-aware offline rendering.  The source is recorded until
    it ends - then nothing more is recorded (no zero blocks); a final block
    shorter than Range_s is a valid block (its returns play its real
    length; it is complete - so R1 may start - when the source ends).
    Loop / Block are played as scheduled events (the same samples, gains
    and decisions as the fixed-distance voices).  The render runs until
    every return has been resolved and has finished; the output is exactly
    as long as that (Natural Completion), limiter latency compensated."""
    np = import_dsp()
    n_in = len(x)
    proc = Bolero(sr, cfg, np, block_len=min(n_in, int(round(cfg.range_s * sr))), src_end=n_in,
                  events=True)
    proc.keep_log = keep_log
    proc.capture_stems = bool(stems)
    lat = proc.latency
    cap = n_in + proc.Dmax + int(round(cfg.reps * (cfg.max_wait + 1.0) * sr)) + 10 * sr
    out, st = [], []
    sfifo = np.zeros((0, cfg.reps)) if stems else None
    skip = lat
    end = None
    i = 0
    delivered = 0
    while True:
        if end is None and (not proc.evmode or proc.complete()):
            end = proc.natural_end()
        if end is not None and i >= end + lat:
            break
        if i >= cap + lat:
            raise RuntimeError("the scheduler did not resolve every return within %.0f s - "
                               "please report this" % (cap / float(sr)))
        n = block if end is None else min(block, end + lat - i)
        seg = x[i:i + n] if i < n_in else np.zeros(0)
        if len(seg) < n:
            seg = np.concatenate([seg, np.zeros(n - len(seg))])
        proc.write(seg)                      # stops by itself at the end of the source
        proc.dry_block = seg
        y = proc.render(n)
        if stems:
            sfifo = np.concatenate([sfifo, proc.last_stems])
        i += n
        if skip:
            d = min(skip, len(y))
            y = y[d:]
            skip -= d
        if len(y):
            sb = None
            if stems:
                sb, sfifo = sfifo[:len(y)], sfifo[len(y):]
            if sink is not None:
                sink(y, sb)
            else:
                out.append(y)
                if stems:
                    st.append(sb)
            delivered += len(y)
    proc.out_len = delivered
    if sink is not None:
        return None, proc
    y = np.concatenate(out) if out else np.zeros((0, proc.nch))
    if stems:
        proc.stems_all = np.concatenate(st) if st else np.zeros((0, cfg.reps))
    return y, proc


def _render_legacy(x, sr, cfg, block, keep_log, stems, sink):
    """the v0.8.1 offline renderer, unchanged"""
    np = import_dsp()
    n_in = len(x)
    # block (once): the block is the first Range_s of the input (or all of it);
    # loop: the input is cut into consecutive blocks of Range_s
    proc = Bolero(sr, cfg, np, block_len=min(n_in, int(round(cfg.range_s * sr))))
    proc.keep_log = keep_log
    proc.capture_stems = bool(stems)
    if proc.evmode:
        # v0.8: the scheduled returns may come later than the fixed D_k
        # (Temporal: wider spacing; Responsive: waiting) - render until the
        # last one has played
        extra = proc.Dmax - max(v["D"] for v in proc.voices)
    else:
        extra = 0
    if proc.once:
        body = max(n_in, max(v["D"] for v in proc.voices) + proc.blockN)
    elif proc.loop:
        nblk = int(math.ceil(n_in / float(proc.blockN)))
        body = max(n_in, nblk * proc.blockN + max(v["D"] for v in proc.voices))
    else:
        body = n_in + max(v["D"] for v in proc.voices) + 4 * proc.W
    total = body + int(0.5 * sr) + extra
    lat = proc.latency                   # the limiter look-ahead is compensated
    if sink is not None:
        return _render_stream(x, n_in, proc, total, lat, block, stems, sink, np)
    out = np.zeros((total + lat, proc.nch))
    st = np.zeros((total + lat, cfg.reps)) if stems else None
    i = 0
    while i < total + lat:
        n = min(block, total + lat - i)
        seg = x[i:i + n] if i < n_in else np.zeros(0)
        if len(seg) < n:
            seg = np.concatenate([seg, np.zeros(n - len(seg))])
        proc.write(seg)
        proc.dry_block = seg
        out[i:i + n] = proc.render(n)
        if stems:
            st[i:i + n] = proc.last_stems
        i += n
    if stems:
        proc.stems_all = st[:total]          # stems are not delayed by the limiter
    return out[lat:], proc


def _render_stream(x, n_in, proc, total, lat, block, stems, sink, np):
    """the streaming form of render_array: output sample j is rendered at
    clock j + lat (limiter look-ahead), the stems of sample j at clock j -
    a small FIFO of lat stem samples keeps them together"""
    sfifo = np.zeros((0, proc.cfg.reps)) if stems else None
    skip = lat
    i = 0
    while i < total + lat:
        n = min(block, total + lat - i)
        seg = x[i:i + n] if i < n_in else np.zeros(0)
        if len(seg) < n:
            seg = np.concatenate([seg, np.zeros(n - len(seg))])
        proc.write(seg)
        proc.dry_block = seg
        y = proc.render(n)
        if stems:
            sfifo = np.concatenate([sfifo, proc.last_stems])
        i += n
        if skip:
            d = min(skip, len(y))
            y = y[d:]
            skip -= d
        if len(y):
            sb = None
            if stems:
                sb, sfifo = sfifo[:len(y)], sfifo[len(y):]
            sink(y, sb)
    return None, proc


# ============================================================
# v0.9 offline composition: planning, process timing, output duration
# ============================================================
def plan_pass(x, sr, cfg, chunk_s=1.0):
    """the scheduler alone over the whole source (no analysis, no audio):
    the same events, onsets and ends the renderer will produce"""
    np = import_dsp()
    n_in = len(x)
    p = Bolero(sr, cfg, np, block_len=min(n_in, int(round(cfg.range_s * sr))), src_end=n_in,
               events=True, plan_only=True)
    if not p.evmode:
        return p
    ch = max(1024, int(chunk_s * sr))
    cap = n_in + p.Dmax + int(round(cfg.reps * (cfg.max_wait + 1.0) * sr)) + 10 * sr
    i = 0
    while not p.complete():
        if i > cap:
            raise RuntimeError("planning did not resolve every return")
        p.write(x[i:i + ch] if i < n_in else np.zeros(0))
        p.analyse()
        p.plan(i + ch)
        i += ch
    return p


def _active_transitions(cfg):
    act = []
    if cfg.process == "temporal":
        act.append(("temporal", cfg.transition_abs))
    if cfg.quant != "off" and cfg.q_traj != "static":
        act.append(("quant", cfg.q_transition_abs))
    return act


def _set_transitions(cfg, ref_s):
    """Process timing: Absolute = the transition durations as given.
    Relative (to the source / to the planned output): the LONGEST active
    trajectory lasts Process_duration_percent of the reference; every other
    active trajectory keeps its proportion to it (Temporal Morphogenesis:
    360 s and 240 s -> 100 % and 66.7 %).  Range_s, Cell_s, the
    Undercurrent period and Forgetting are never scaled."""
    act = _active_transitions(cfg)
    cfg.transition, cfg.q_transition = cfg.transition_abs, cfg.q_transition_abs
    if cfg.proc_timing == "absolute" or not act or ref_s is None:
        return None
    f = cfg.proc_pct / 100.0 * ref_s / max(T for _, T in act)
    for name, T in act:
        if name == "temporal":
            cfg.transition = max(1.0, T * f)
        else:
            cfg.q_transition = max(1.0, T * f)
    return f


def _plan_with_timing(x, sr, cfg, dry):
    """one planned composition with the effective transitions; Relative to
    Planned Output is a bounded fixed-point search (the trajectory length
    and the planned output depend on each other).  Returns (D, lead, end,
    proc, timing-info)"""
    n_in = len(x)
    info = dict(ref_s=None, iterations=0, converged=1, delta_s=0.0)

    def once(ref):
        _set_transitions(cfg, ref)
        p = plan_pass(x, sr, cfg)
        lead, end = p.plan_bounds(dry)
        lead_eff = lead if cfg.trim_lead else 0
        return (end - lead_eff) / float(sr), lead_eff, end, p
    if cfg.proc_timing != "output" or not _active_transitions(cfg):
        ref = n_in / float(sr) if cfg.proc_timing == "source" else None
        D, lead, end, p = once(ref)
        info["ref_s"] = ref
        return D, lead, end, p, info
    # the fixed point ref = D(ref) is searched by bisection on g = D(ref) -
    # ref over a bracket (a plain iteration can oscillate: a shorter
    # trajectory changes the spacing, which changes the output again).
    # Bounded: at most PLAN_ITER evaluations after the bracket is found.
    cache = {}

    def g(ref):
        if ref not in cache:
            cache[ref] = once(ref)
        return cache[ref][0] - ref
    a = max(1.0, 0.25 * n_in / float(sr))
    b = max(2.0 * a, 2.0 * (once(n_in / float(sr))[0]))
    it = 0
    while g(a) < 0 and it < 6:
        a *= 0.5
        it += 1
    while g(b) > 0 and it < 12:
        b *= 2.0
        it += 1
    best = min(((abs(g(r)), r) for r in (a, b)))
    if g(a) >= 0 >= g(b):
        for _ in range(PLAN_ITER):
            m = 0.5 * (a + b)
            gm = g(m)
            it += 1
            best = min(best, (abs(gm), m))
            if abs(gm) < PLAN_CONV_S:
                break
            if gm > 0:
                a = m
            else:
                b = m
    ref = best[1]
    D, lead, end, p = once(ref)
    info.update(iterations=len(cache), delta_s=abs(D - ref), converged=int(abs(D - ref) < PLAN_CONV_S),
                ref_s=ref)
    return D, lead, end, p, info


def plan_offline(x, sr, cfg):
    """v0.9: everything that is decided before the render - the effective
    transitions, the spacing scale (Match Source / Fit to Target), the
    planned output and memory tail, a Fixed Duration conflict.  cfg is left
    holding the effective values.  Returns a dict for the summary / Praat."""
    n_in = len(x)
    S = n_in / float(sr)
    dry = cfg.dry_db > -60
    pl = dict(mode=cfg.out_mode, source_s=S)
    if cfg.out_mode == "legacy":
        cfg.proc_timing = "absolute"
        _set_transitions(cfg, None)
        pl.update(status="legacy (v0.8 zero-padded length)", kind="fixed by the v0.8 rule")
        return pl
    I0, T0 = cfg.interval_user, cfg.target_user
    if cfg.structure == "delay" and cfg.cd_arch != "classic" and cfg.out_mode in ("match", "fit"):
        # v0.10: the delays are compositional decisions - Match Source / Fit
        # to Target never scale them.  Report the conflict instead.
        want = S if cfg.out_mode == "match" else cfg.target_out
        D, lead, end, p, tinfo = _plan_with_timing(x, sr, cfg, dry)
        pl.update(requested_s=want, planned_s=D, lead_s=lead / float(sr), end_s=end / float(sr),
                  tail_s=max(0.0, end / float(sr) - S), scale=1.0, fit_status="", constraint="",
                  eff_interval=cfg.interval, eff_target=None, eff_transition=None,
                  eff_q_transition=None, timing="", events=0, blocks=0, proc=p,
                  kind="exact schedule")
        if abs(D - want) <= FIT_TOL_S:
            pl["status"] = "natural length equals the requested length (no scaling needed)"
            return pl
        pl["status"] = "duration_conflict"
        pl["conflict_msg"] = ("%s: the independent delays are not scaled.  The natural "
                              "completion is %.2f s, the requested length %.2f s.  Choose "
                              "Natural Completion, or an explicitly authorised Fixed Duration "
                              "(%s)" % ("Match Source" if cfg.out_mode == "match"
                                         else "Fit to Target", D, want,
                                         "complete or truncate"))
        return pl

    def set_scale(s):
        cfg.interval = I0 * s
        if cfg.process == "temporal":
            cfg.target = T0 * s
    want = None
    if cfg.out_mode == "match":
        want = S
    elif cfg.out_mode == "fit":
        want = cfg.target_out
    scale, fit_status, constraint = 1.0, "", ""
    if want is not None:
        if cfg.structure in ("block", "loop"):
            lo_I, hi_I = 0.5, 4.0 * cfg.range_s
        else:
            # v0.10: the memory follows the delays - the longest Interval is
            # the one whose memory stays under the allocation limit
            mem_s = MEM_MAX_MB * 1e6 / (4.0 * sr) - MEM_GUARD_S
            lo_I, hi_I = 0.5, max(cfg.range_s / cfg.reps, mem_s / cfg.reps)
        s_lo, s_hi = lo_I / I0, hi_I / I0
        if cfg.process == "temporal":
            s_lo = max(s_lo, TARGET_MIN_S / T0)
            s_hi = min(s_hi, 4.0 * cfg.range_s / T0)
        cache = {}

        def D_of(s):
            if s not in cache:
                set_scale(s)
                cache[s] = _plan_with_timing(x, sr, cfg, dry)[0]
            return cache[s]
        if s_lo > s_hi:
            scale, constraint = 1.0, "no admissible spacing scale"
        else:
            d_lo, d_hi = D_of(s_lo), D_of(s_hi)
            if want <= d_lo + FIT_TOL_S:
                scale = s_lo
                if want < d_lo - FIT_TOL_S:
                    constraint = ("the shortest achievable output is %.2f s: Interval_s cannot go "
                                  "below %.2f s, and every block returns WHOLE, the first return "
                                  "only after the block has been recorded" % (d_lo, I0 * s_lo))
            elif want >= d_hi - FIT_TOL_S:
                scale = s_hi
                if want > d_hi + FIT_TOL_S:
                    constraint = ("the longest achievable output is %.2f s: Interval_s cannot "
                                  "exceed %.2f s" % (d_hi, I0 * s_hi))
            else:
                a, b = s_lo, s_hi
                best = min((abs(d_lo - want), s_lo), (abs(d_hi - want), s_hi))
                for _ in range(FIT_ITER):
                    m = 0.5 * (a + b)
                    dm = D_of(m)
                    best = min(best, (abs(dm - want), m))
                    if abs(dm - want) <= 0.5 * FIT_TOL_S:
                        break
                    if dm < want:
                        a = m
                    else:
                        b = m
                scale = best[1]
                if best[0] > FIT_TOL_S:
                    constraint = ("the planned length changes in steps (quantized onsets, the "
                                  "%s): the nearest achievable is used" %
                                  ("Responsive releases" if cfg.process == "responsive"
                                   else "sample / grid positions"))
    set_scale(scale)
    D, lead, end, p, tinfo = _plan_with_timing(x, sr, cfg, dry)
    if want is not None:
        fit_status = "exact" if abs(D - want) <= FIT_TOL_S else "closest achievable"
    pl.update(requested_s=want if want is not None else
              (cfg.target_out if cfg.out_mode == "fixed" else None),
              planned_s=D, lead_s=lead / float(sr), end_s=end / float(sr),
              tail_s=max(0.0, end / float(sr) - S), scale=scale, fit_status=fit_status,
              constraint=constraint, eff_interval=cfg.interval,
              eff_target=cfg.target if cfg.process == "temporal" else None,
              eff_transition=cfg.transition if cfg.process == "temporal" else None,
              eff_q_transition=cfg.q_transition if (cfg.quant != "off" and
                                                    cfg.q_traj != "static") else None,
              timing=tinfo, events=len(p.ev_dicts) if p.evmode else 0,
              blocks=p.n_blocks or 0, proc=p)
    # how certain is the length?  the schedule is exact (deterministic);
    # trimming may still remove returns that turn out entirely silent
    if cfg.trim_trail or cfg.trim_lead:
        pl["kind"] = ("exact schedule; the trimmed length is an upper bound (returns the "
                      "selection or the memory leave silent are trimmed)")
    else:
        pl["kind"] = "exact"
    if cfg.out_mode == "fixed":
        T = cfg.target_out
        pl["fixed_over"] = int(D > T + 0.5 / sr)
        pl["fixed_over_s"] = max(0.0, D - T)
        if pl["fixed_over"] and cfg.fixed_overrun == "ask":
            pl["status"] = "conflict"
            return pl
        pl["status"] = ("events beyond the window: %s" % ("allowed to complete" if
                                                          cfg.fixed_overrun == "complete"
                                                          else "TRUNCATED at the boundary")
                        if pl["fixed_over"] else "fits in the window")
    else:
        pl["status"] = fit_status or "natural completion"
    return pl


def plan_lines(pl, cfg, sr, n_in, src_name=""):
    """the pre-render information, key=value (plan.txt / summary)"""
    S = n_in / float(sr)
    blockN = None
    L = ["plan_version=" + VERSION, "source=" + src_name, "source_s=%.3f" % S,
         "source_samples=%d" % n_in, "sr=%d" % sr, "out_mode=" + cfg.out_mode,
         "plan_status=" + str(pl.get("status", ""))]
    if cfg.structure in ("loop", "block"):
        cellN = max(1, int(round(cfg.cell_s * sr)))
        if cfg.structure == "loop":
            blockN = max(1, int(round(cfg.range_s / cfg.cell_s))) * cellN
            nfull, rem = n_in // blockN, n_in % blockN
        else:
            blockN = max(cellN, min(n_in, int(round(cfg.range_s * sr))))
            nfull, rem = (1, 0) if n_in >= blockN else (0, n_in)
        L += ["range_eff_s=%.3f" % (blockN / float(sr)), "blocks_complete=%d" % nfull,
              "final_block_s=%.3f" % (rem / float(sr)),
              "src_blocks=%d" % (nfull + (1 if rem else 0))]
    else:
        L += ["range_eff_s=%.3f" % cfg.range_s, "blocks_complete=0", "final_block_s=0", "src_blocks=0"]
    L += ["reps=%d" % cfg.reps, "quant=" + cfg.quant,
          "grids=" + ",".join("%.4f" % g for g in cfg.grids),
          "phases=" + ",".join("%.4f" % p for p in cfg.phases),
          "grid_phase=" + cfg.grid_phase, "quant_dir=" + cfg.quant_dir, "q_traj=" + cfg.q_traj,
          "q_start=%.1f" % (100 * cfg.q_start), "q_target=%.1f" % (100 * cfg.q_target),
          "process_timing=" + cfg.proc_timing, "process_pct=%.1f" % cfg.proc_pct,
          "interval_user=%.4f" % cfg.interval_user, "interval_eff=%.4f" % cfg.interval]
    if cfg.process == "temporal":
        L += ["target_user=%.4f" % cfg.target_user, "target_eff=%.4f" % cfg.target,
              "transition_user=%.3f" % cfg.transition_abs, "transition_eff=%.3f" % cfg.transition]
    if cfg.quant != "off" and cfg.q_traj != "static":
        L += ["q_transition_user=%.3f" % cfg.q_transition_abs,
              "q_transition_eff=%.3f" % cfg.q_transition]
    for k in ("requested_s", "planned_s", "lead_s", "end_s", "tail_s", "scale"):
        v = pl.get(k)
        if v is not None:
            L.append("%s=%.4f" % ("plan_" + k, v))
    for k in ("fit_status", "constraint", "kind"):
        if pl.get(k):
            L.append("plan_%s=%s" % (k, pl[k]))
    if pl.get("timing"):
        t = pl["timing"]
        L += ["timing_ref_s=%s" % ("" if t.get("ref_s") is None else "%.3f" % t["ref_s"]),
              "timing_iterations=%d" % t.get("iterations", 0),
              "timing_converged=%d" % t.get("converged", 1),
              "timing_delta_s=%.4f" % t.get("delta_s", 0.0)]
    if cfg.out_mode == "fixed":
        L += ["fixed_target_s=%.3f" % cfg.target_out, "fixed_over=%d" % pl.get("fixed_over", 0),
              "fixed_over_s=%.3f" % pl.get("fixed_over_s", 0.0), "fixed_overrun=" + cfg.fixed_overrun]
    L.append("plan_events=%d" % pl.get("events", 0))
    if pl.get("conflict_msg"):
        L.append("duration_conflict_msg=" + pl["conflict_msg"])
    return L + cd_lines(cfg, sr, S)


def _fmt_f(v, pct):
    return "-" if v is None else ("%.1f%%" % v if pct else "%.2fs" % v)


def cd_lines(cfg, sr, source_s=None, live=False):
    """v0.10: the continuous-delay architecture, key=value - memory, the
    formal clock and one line per layer (Praat review table / score)"""
    if cfg.structure != "delay" or not cfg.delays:
        return []
    req, mb, merr = memory_report(cfg, sr)
    R = cfg.reps
    L = ["cd_arch=" + cfg.cd_arch,
         "cd_dist=" + ("equal" if cfg.cd_arch == "classic" else cfg.delay_dist),
         "cd_delays_req=" + ",".join("%.3f" % d for d in cfg.delays),
         "cd_delays_eff=" + ",".join("%.3f" % (round(d * sr) / float(sr)) for d in cfg.delays),
         "cd_interval_req=%.3f" % cfg.interval_req, "cd_interval_eff=%.3f" % cfg.interval,
         "cd_mem_required_s=%.3f" % req, "cd_mem_mb=%.1f" % mb,
         "cd_mem_limit_mb=%.0f" % MEM_MAX_MB, "cd_mem_ok=%d" % (0 if merr else 1),
         "cd_shortened=0"]
    F = cfg.formal
    if F:
        L += ["cd_formal_ref=" + F["ref"], "cd_formal_label=" + F["label"],
              "cd_formal_origin_s=%.3f" % F["origin"],
              "cd_formal_len_s=%s" % ("" if F["length"] is None else "%.3f" % F["length"]),
              "cd_formal_live=%d" % int(bool(F["live"]))]
    T = source_s if not live else (cfg.live_source_s if cfg.formal_ref == "memory" else None)
    if T is not None:
        L.append("cd_natural_end_s=%.3f" % (T + max(cfg.delays)))
    lays = cfg.layers or [dict(k=k, D=cfg.delays[k - 1], dyn=None, sp=None, life=None)
                          for k in range(1, R + 1)]
    pans = _alt_spread(R)
    audible = []
    for i, Ly in enumerate(lays):
        k, D = i + 1, Ly["D"]
        pct = bool(F and F["pct"])
        d = Ly.get("dyn")
        dyn = ("off" if d is None else "%s %s dB @%s+%s" % (
            d["shape"], ("%+.0f" % d["start_db"]) if d["shape"] == "constant" else
            "%+.0f..%+.0f" % (min(d["start_db"], d["target_db"]), max(d["start_db"], d["target_db"])),
            _fmt_f(d["f_t0"], pct),
            _fmt_f(d["f_dur"], pct)) + (" [%s]" % d["group"] if d["group"] else ""))
        sp = Ly.get("sp")
        spt = ("fixed %+.2f" % pans[i] if sp is None else "%s %+.2f>%+.2f @%s+%s" % (
            sp["shape"], sp["start"], sp["target"], _fmt_f(sp["f_t0"], pct), _fmt_f(sp["f_dur"], pct)))
        lf = Ly.get("life")
        ent = ("-" if lf is None or lf["entry"] is None else "%s (%.2fs) fade %s" % (
            _fmt_f(lf["f_entry"], pct), lf["entry"], _fmt_f(lf["f_entry_fade"], pct)))
        ext = ("-" if lf is None or lf["exit"] is None else "%s (%.2fs) fade %s" % (
            _fmt_f(lf["f_exit"], pct), lf["exit"], _fmt_f(lf["f_exit_fade"], pct)))
        avail = "%.2f..%s" % (D, "open" if T is None else "%.2f" % (T + D))
        a, b = D, (None if T is None else T + D)
        if lf is not None:
            if lf["entry"] is not None:
                a = max(a, lf["entry"])
            if lf["exit"] is not None:
                b = lf["exit"] + lf["exit_fade"] if b is None else min(b, lf["exit"] + lf["exit_fade"])
        aud = (b is None) or (b > a)
        audible.append(int(aud))
        notes = []
        if lf is not None and T is not None:
            if lf["entry"] is not None and lf["entry"] >= T + D:
                notes.append("entry after its stream has ended")
            if lf["exit"] is not None and lf["exit"] + lf["exit_fade"] <= D:
                notes.append("exit before its first sample is available")
            elif lf["exit"] is not None and lf["exit"] >= T + D:
                notes.append("exit after its material has ended (no audible effect)")
            elif lf["exit"] is not None and lf["exit"] + lf["exit_fade"] > T + D:
                notes.append("exit fade cut by the end of its material")
            if lf["entry"] is not None and lf["entry"] + lf["entry_fade"] <= D:
                notes.append("structural entry complete before the material is available "
                             "(the layer begins with its material at D)")
            elif lf["entry"] is not None and lf["entry"] < D:
                notes.append("entry fade partly before the material is available")
        if d is not None and T is not None and (d["t0"] >= T + D or d["t0"] + d["dur"] <= D):
            notes.append("dynamic window outside the available audio")
        if sp is not None and T is not None and (sp["t0"] >= T + D or sp["t0"] + sp["dur"] <= D):
            notes.append("spatial window outside the available audio")
        if not aud:
            notes.append("NEVER AUDIBLE")
        L.append("cd_layer%d=%.3f|%s|%s|%s|%s|%s|%s|%s" % (
            k, D, dyn, spt, ent, ext, avail,
            ("%.2f..%s" % (a, "open" if b is None else "%.2f" % b)) if aud else "none",
            "; ".join(n for n in notes if n)))
    L.append("cd_audible=" + ",".join(str(v) for v in audible))
    return L


def offline_compose(x, sr, cfg, out_path, stems_wanted=False, rec=None, keep_log=True, pl=None):
    """v0.9: plan, render (Natural Completion, into temporary files), then
    cut the output window - the SAME sample boundaries for the result, the
    saved mix and the saved repetitions - and finally apply Fixed Duration.
    Returns (proc, plan, finish-info)."""
    import soundfile as sf
    np = import_dsp()
    if pl is None:                           # (else: cfg already holds the planned values)
        pl = plan_offline(x, sr, cfg)
    if pl.get("status") == "conflict":
        return None, pl, None
    pl.pop("proc", None)
    tmp_mix = out_path + ".untrimmed.wav"
    tmp_st = out_path + ".untrimmed_stems.wav"
    fh = sf.SoundFile(tmp_mix, "w", samplerate=sr, channels=cfg.nch, subtype="FLOAT", format="WAV")
    fs = sf.SoundFile(tmp_st, "w", samplerate=sr, channels=cfg.reps, subtype="FLOAT",
                      format="WAV") if stems_wanted else None

    def sink(y, sb):
        fh.write(y.astype(np.float32))
        if fs is not None:
            fs.write(sb.astype(np.float32))
    try:
        _, proc = render_array(x, sr, cfg, stems=stems_wanted, sink=sink, keep_log=keep_log)
    finally:
        fh.close()
        if fs is not None:
            fs.close()
    n_all = sf.info(tmp_mix).frames
    dry = cfg.dry_db > -60
    fin = dict(untrimmed=n_all)
    if cfg.out_mode == "legacy":
        lead, end = 0, n_all
    else:
        s0, s1 = proc.sound_bounds(dry)
        if s1 <= s0:
            s0, s1 = 0, n_all
            fin["note"] = "nothing sounded - not trimmed"
        lead = s0 if cfg.trim_lead else 0
        end = min(n_all, s1) if cfg.trim_trail else n_all
    fin.update(lead=lead, trail_removed=n_all - end)
    pad, fade_at = 0, None
    if cfg.out_mode == "fixed":
        T = int(round(cfg.target_out * sr))
        if end - lead > T:
            if cfg.fixed_overrun == "truncate":
                fin["truncated"] = end - lead - T
                end = lead + T
                fade_at = end
            else:
                fin["completed_beyond"] = end - lead - T
        elif end - lead < T:
            pad = T - (end - lead)
    fin.update(end=end, pad=pad, out_len=end - lead + pad)
    # stream the window into the result (and the recorder), block by block
    fo = sf.SoundFile(out_path, "w", samplerate=sr, channels=cfg.nch, subtype="FLOAT", format="WAV")
    fe = max(1, int(round(cfg.event_release * sr)))    # (default 10 ms = OUT_FADE_S)
    try:
        with sf.SoundFile(tmp_mix) as fm:
            fst = sf.SoundFile(tmp_st) if stems_wanted else None
            try:
                fm.seek(lead)
                if fst is not None:
                    fst.seek(lead)
                pos = lead
                while pos < end:
                    n = min(65536, end - pos)
                    y = fm.read(n, dtype="float64", always_2d=True)
                    sb = fst.read(n, dtype="float64", always_2d=True) if fst is not None else None
                    if fade_at is not None and pos + n > fade_at - fe:
                        # explicit Truncate: the existing 10 ms fade at the boundary
                        r = fade_at - 1 - (pos + np.arange(len(y)))   # 0 at the last sample
                        w = np.where(r <= fe, 0.5 - 0.5 * np.cos(np.pi * np.clip(r, 0, fe) / fe), 1.0)
                        y = y * w[:, None]
                        if sb is not None:
                            sb = sb * w[:, None]
                    fo.write(y.astype(np.float32))
                    if rec is not None:
                        _rec_push_wait(rec, y, sb)
                    pos += n
                while pad > 0:
                    n = min(65536, pad)
                    z = np.zeros((n, cfg.nch))
                    fo.write(z.astype(np.float32))
                    if rec is not None:
                        _rec_push_wait(rec, z, np.zeros((n, cfg.reps)) if stems_wanted else None)
                    pad -= n
            finally:
                if fst is not None:
                    fst.close()
    finally:
        fo.close()
        for t_ in (tmp_mix, tmp_st):
            try:
                os.remove(t_)
            except OSError:
                pass
    return proc, pl, fin


def _rec_push_wait(rec, y, sb):
    while rec.q.qsize() >= rec.q.maxsize - 1 and not rec.error:
        time.sleep(0.002)                    # offline: wait for the disk, lose nothing
    rec.push(y, sb)


def write_traj(proc, cfg, path, sr, lead, out_len, points=400):
    """v0.9: the long-term trajectories on the OUTPUT timeline, for the
    figure: source activity, the Temporal spacing and the quantization
    strength of every repetition layer (as used for a nominal onset then)"""
    n_in = proc.src_end or 0
    T = max(1, out_len)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("time_s\tsource\tinterval_s\t" + "\t".join("strength%d" % k for k in
                                                         range(1, cfg.reps + 1)) + "\n")
        for j in range(points + 1):
            t = T * j / float(points)
            s = (t + lead - proc.margin) / float(sr)
            src = 1 if t + lead < n_in else 0
            iv = cfg.interval_at(max(0.0, s))
            st = ["%.2f" % (100 * cfg.q_strength(max(0.0, s), k)) for k in range(1, cfg.reps + 1)]
            fh.write("%.4f\t%d\t%.4f\t%s\n" % (t / float(sr), src, iv, "\t".join(st)))


def _cmd_render_v09(args, x, sr, cfg, info, np, sf):
    t0 = time.perf_counter()
    want_stems = cfg.save_mode in ("stems", "both")
    rec, rec_lines = None, []
    # the plan first: a Fixed Duration conflict stops here, before any render
    try:
        pl0 = plan_offline(x, sr, cfg)
    except Exception as ex:                                  # noqa: BLE001
        if args.summary:
            write_text_atomic(args.summary, "error=planning failed: %s\nend=1\n" % ex)
        return 2
    if pl0.get("status") == "duration_conflict":
        if args.summary:
            L = plan_lines(pl0, cfg, sr, len(x), os.path.basename(args.input))
            write_text_atomic(args.summary, "\n".join(
                L + ["error=" + pl0["conflict_msg"], "duration_conflict=1", "end=1"]) + "\n")
        return 3
    if pl0.get("status") == "conflict":
        if args.summary:
            L = plan_lines(pl0, cfg, sr, len(x), os.path.basename(args.input))
            write_text_atomic(args.summary, "\n".join(
                L + ["error=Fixed Duration: the returns end %.2f s after the %.2f s window "
                     "(planned %.2f s) - choose Allow completion or Truncate"
                     % (pl0["fixed_over_s"], cfg.target_out, pl0["planned_s"]),
                     "fixed_conflict=1", "end=1"]) + "\n")
        return 3
    if cfg.save_mode != "off":
        try:
            rec = Recorder(sr, cfg.save_mode, cfg.save_dir or ".", cfg.nch, cfg.reps,
                           meta=dict(mode="offline render", source=os.path.basename(args.input),
                                     structure=cfg.structure, reps=cfg.reps, process=cfg.process,
                                     routing=cfg.routing, selection=cfg.selection, seed=cfg.seed,
                                     quantization=cfg.quant, output_duration_mode=cfg.out_mode,
                                     preset=getattr(args, "preset_name", "")))
        except Exception as ex:                              # noqa: BLE001
            rec_lines = ["save_error=%s" % ex]
    proc, pl, fin = offline_compose(x, sr, cfg, args.output, stems_wanted=want_stems and
                                    rec is not None, rec=rec, keep_log=bool(args.log), pl=pl0)
    lead = fin["lead"]
    if rec is not None:
        ev = None
        if proc.evmode:
            ev = os.path.join(rec.folder, rec.base + "_events.csv")
            write_events_csv(proc, ev, lead)
        rec.close(extra_meta=dict(events_csv=ev or "", trimmed_leading_s=lead / float(sr),
                                  timeline="sample 0 = the first sample of the trimmed result"))
        rec_lines = rec.summary()
    if args.log:
        if proc.evmode:
            write_events_csv(proc, os.path.splitext(args.log)[0] + "_events.tsv", lead)
        write_traj(proc, cfg, os.path.splitext(args.log)[0] + "_traj.tsv", sr, lead, fin["out_len"])
        write_process(cfg, sr, os.path.splitext(args.log)[0] + "_process.tsv", len(x), lead,
                      fin["out_len"])
        with open(args.log, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("lane\tcell\tt_src\tt_out0\tt_out1\tpassed\tlevel_db\trule\tostinato\n")
            ld = lead / float(sr)
            for r in sorted(proc.log, key=lambda r: (r[0], r[1])):
                if r[4] - ld <= 0:
                    continue                 # (before the trimmed start: never sounded)
                r = r[:3] + (max(0.0, r[3] - ld), r[4] - ld) + r[5:]
                fh.write("%d\t%d\t%.4f\t%.4f\t%.4f\t%d\t%.2f\t%s\t%d\n" % r)
    if args.summary:
        n_out = fin["out_len"]
        L = proc.summary_lines() + plan_lines(pl, cfg, sr, len(x), os.path.basename(args.input))
        L += ["channels_in=%d" % info.channels,
              "duration_in=%.3f" % (len(x) / float(sr)),
              "duration_out=%.3f" % (n_out / float(sr)),
              "untrimmed_s=%.3f" % (fin["untrimmed"] / float(sr)),
              "trim_leading_s=%.3f" % (lead / float(sr)),
              "trim_trailing_s=%.3f" % (fin["trail_removed"] / float(sr)),
              "lead_s=%.4f" % (lead / float(sr)),
              "memory_tail_s=%.3f" % max(0.0, (fin["end"] - len(x)) / float(sr)),
              "fixed_truncated_s=%.3f" % (fin.get("truncated", 0) / float(sr)),
              "fixed_completed_beyond_s=%.3f" % (fin.get("completed_beyond", 0) / float(sr)),
              "fixed_padded_s=%.3f" % (fin["pad"] / float(sr)),
              "output_note=" + fin.get("note", ""),
              "seconds=%.2f" % (time.perf_counter() - t0)] + rec_lines + ["end=1"]
        write_text_atomic(args.summary, "\n".join(L) + "\n")
    return 0


def cmd_review(args):
    """v0.10: the per-layer review of the continuous-delay architecture
    without a source (live: the formal clock as a planning reference)"""
    cfg = Config(args)
    sr = int(args.sr)
    live = bool(args.live)
    errs = cfg.errors()
    if not errs:
        _, _, merr = memory_report(cfg, sr)
        errs = [merr] if merr else prepare_formal(
            cfg, sr, source_s=(args.source_s if args.source_s > 0 else None), live=live)
    L = ["review_version=" + VERSION, "live=%d" % int(live)]
    if errs:
        L.append("error=" + "; ".join(errs))
    L += cd_lines(cfg, sr, source_s=(None if live or not args.source_s > 0 else args.source_s),
                  live=live)
    write_text_atomic(args.out, "\n".join(L + ["end=1"]) + "\n")
    return 2 if errs else 0


def write_process(cfg, sr, path, n_in, lead, out_len, points=600):
    """v0.10: the Continuous Process Score data on the OUTPUT timeline (time
    0 = the first sample of the trimmed result): per layer availability
    (0/1), read position in the source (s, -1 = nothing yet / exhausted),
    dynamic dB, pan, lifecycle gain and the combined gain"""
    if cfg.structure != "delay" or not cfg.delays:
        return
    R = cfg.reps
    T = max(1, out_len)
    lays = cfg.layers or [dict(k=k, D=cfg.delays[k - 1], dyn=None, sp=None, life=None)
                          for k in range(1, R + 1)]
    pans = _alt_spread(R)
    import numpy as np
    tt = np.array([T * j / float(points) for j in range(points + 1)])
    tp = (tt + lead) / float(sr)                      # processor seconds
    Ts = n_in / float(sr)
    cols = []
    for i, Ly in enumerate(lays):
        D = Ly["D"]
        rp = tp - D
        av = ((rp >= 0) & (rp < Ts)).astype(int)
        d = Ly.get("dyn")
        db = (dyn_db(d["shape"], d["start_db"], d["target_db"], tp, d["t0"], d["dur"], d["peak"])
              if d is not None else np.zeros(len(tp)))
        sp = Ly.get("sp")
        pn = (pan_pos(sp["shape"], sp["start"], sp["target"], tp, sp["t0"], sp["dur"])
              if sp is not None else np.full(len(tp), pans[i]))
        lf = Ly.get("life")
        lg = life_gain(lf, tp) if lf is not None else np.ones(len(tp))
        comb = av * lg * 10 ** (db / 20.0)
        cols.append((av, np.where(av > 0, rp, -1.0), db, pn, lg, comb))
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        hdr = ["time_s", "source"]
        for k in range(1, R + 1):
            hdr += ["avail%d" % k, "read%d" % k, "dyn%d" % k, "pan%d" % k, "life%d" % k,
                    "gain%d" % k]
        fh.write("\t".join(hdr) + "\n")
        for j in range(len(tt)):
            row = ["%.4f" % (tt[j] / float(sr)), "1" if tt[j] + lead < n_in else "0"]
            for c in cols:
                row += ["%d" % c[0][j], "%.3f" % c[1][j], "%.2f" % c[2][j], "%.3f" % c[3][j],
                        "%.4f" % c[4][j], "%.4f" % c[5][j]]
            fh.write("\t".join(row) + "\n")


def cmd_plan(args):
    """v0.9: the pre-render information only (plan.txt), nothing rendered"""
    import soundfile as sf
    info = sf.info(args.input)
    x, sr = sf.read(args.input, dtype="float64", always_2d=True)
    x = x.mean(axis=1)
    cfg = Config(args)
    errs = cfg.errors()
    if not errs and len(x) == 0:
        errs = ["the source is empty"]
    if not errs:
        errs = cd_offline_errors(cfg, sr, len(x))
    if errs:
        write_text_atomic(args.out, "error=" + "; ".join(errs) + "\n" +
                          "\n".join(cd_lines(cfg, sr)) + "\nend=1\n")
        return 2
    try:
        pl = plan_offline(x, sr, cfg)
    except Exception as ex:                                  # noqa: BLE001
        write_text_atomic(args.out, "error=planning failed: %s\nend=1\n" % ex)
        return 2
    L = plan_lines(pl, cfg, sr, len(x), os.path.basename(args.input)) + \
        ["channels_in=%d" % info.channels, "end=1"]
    write_text_atomic(args.out, "\n".join(L) + "\n")
    return 0


def cmd_render(args):
    import soundfile as sf
    np = import_dsp()
    info = sf.info(args.input)
    x, sr = sf.read(args.input, dtype="float64", always_2d=True)
    x = x.mean(axis=1)
    cfg = Config(args)
    errs = cfg.errors()
    if not errs and len(x) == 0:
        errs = ["the source is empty"]
    if not errs:
        errs = cd_offline_errors(cfg, sr, len(x))
    if errs:
        if args.summary:
            write_text_atomic(args.summary, "error=" + "; ".join(errs) + "\nend=1\n")
        sys.stderr.write("; ".join(errs) + "\n")
        return 2
    if cfg.out_mode != "legacy":
        return _cmd_render_v09(args, x, sr, cfg, info, np, sf)
    t0 = time.perf_counter()
    # v0.8.1: streamed - the result file and the saved performance are
    # written block by block; a long render never sits in memory whole
    want_stems = cfg.save_mode in ("stems", "both")
    nch = cfg.nch
    fh = sf.SoundFile(args.output, "w", samplerate=sr, channels=nch, subtype="FLOAT",
                      format="WAV")
    rec = None
    rec_lines = []
    if cfg.save_mode != "off":
        try:
            rec = Recorder(sr, cfg.save_mode, cfg.save_dir or ".", nch, cfg.reps,
                           meta=dict(mode="offline render", source=os.path.basename(args.input),
                                     structure=cfg.structure, reps=cfg.reps, process=cfg.process,
                                     routing=cfg.routing, selection=cfg.selection, seed=cfg.seed,
                                     preset=getattr(args, "preset_name", "")))
        except Exception as ex:                              # noqa: BLE001
            rec_lines = ["save_error=%s" % ex]
    count = [0]

    def sink(y, sb):
        fh.write(y.astype(np.float32))
        count[0] += len(y)
        if rec is not None:
            while rec.q.qsize() >= rec.q.maxsize - 1 and not rec.error:
                time.sleep(0.002)            # offline: wait for the disk, lose nothing
            rec.push(y, sb)
    try:
        _, proc = render_array(x, sr, cfg, stems=want_stems, sink=sink)
    finally:
        fh.close()
    n_out = count[0]
    if rec is not None:
        ev = None
        if proc.evmode:
            ev = os.path.join(rec.folder, rec.base + "_events.csv")
            write_events_csv(proc, ev)
        rec.close(extra_meta=dict(events_csv=ev or ""))
        rec_lines = rec.summary()
    if proc.evmode and args.log:
        write_events_csv(proc, os.path.splitext(args.log)[0] + "_events.tsv")
    if args.log:
        with open(args.log, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("lane\tcell\tt_src\tt_out0\tt_out1\tpassed\tlevel_db\trule\tostinato\n")
            for r in sorted(proc.log, key=lambda r: (r[0], r[1])):
                fh.write("%d\t%d\t%.4f\t%.4f\t%.4f\t%d\t%.2f\t%s\t%d\n" % r)
    if args.summary:
        L = proc.summary_lines() + ["duration_in=%.3f" % (len(x) / float(sr)),
                                    "duration_out=%.3f" % (n_out / float(sr)),
                                    "seconds=%.2f" % (time.perf_counter() - t0)] + rec_lines + \
            ["end=1"]
        write_text_atomic(args.summary, "\n".join(L) + "\n")
    return 0


# ============================================================
# v0.8 Recorder - optional capture of the performance
# ============================================================
class Recorder:
    """Save performance (Stereo Mix / Separate Repetitions / both).

    push() is called from the audio output callback: it only copies the
    block into a BOUNDED queue (put_nowait) - it never touches the disk and
    never blocks.  A dedicated writer thread streams the blocks to disk in
    chunks (soundfile; 32-bit float WAV), so a long performance never sits
    in RAM.  If the queue is full the block is counted as dropped and its
    length is written as silence later, so the files keep the session
    timeline; the summary reports it.  Files are written as *.wav.part and
    renamed to *.wav only when they were closed cleanly; a failed file is
    renamed *_INCOMPLETE.wav - never presented as a successful recording.
    Existing files are never overwritten (a numbered name is chosen).
    A WAV file is limited to 4 GB: the writer continues in _part02 ... ."""

    PART_BYTES = 3_900_000_000

    def __init__(self, sr, mode, folder, mix_ch, stem_ch, stem_delay=0, meta=None,
                 queue_s=4.0, block=1024):
        import queue
        self.sr, self.mode = int(sr), mode
        self.want_mix = mode in ("mix", "both")
        self.want_stems = mode in ("stems", "both") and stem_ch > 0
        self.folder = os.path.abspath(folder)
        os.makedirs(self.folder, exist_ok=True)
        self.meta = dict(meta or {})
        self.mix_ch, self.stem_ch, self.stem_delay = int(mix_ch), int(stem_ch), int(stem_delay)
        self.q = queue.Queue(maxsize=max(8, int(queue_s * self.sr / float(block))))
        self.dropped = 0          # samples lost because the writer fell behind
        self._gap = 0
        self.error = ""
        self.frames = 0           # frames written (mix timeline)
        self.q_max = 0
        self.closed = False
        self.t_open = time.time()
        stamp = time.strftime("%Y%m%d_%H%M%S")
        self.base = self._free_base(stamp)
        self.files = []           # finished file records
        self._open = {}
        self.late = False         # close() stopped waiting for the writer
        self.finalised = False
        self._th = threading.Thread(target=self._writer, daemon=True)
        self._th.start()

    def _free_base(self, stamp):
        """a name no file uses yet - reserved at once by creating its .json
        exclusively (two recorders in the same second never share it)"""
        n = 1
        while True:
            base = "Bolero_%s" % stamp if n == 1 else "Bolero_%s_%d" % (stamp, n)
            names = ["Bolero_Mix_%s.wav" % base[7:], "Bolero_Repetitions_%s.wav" % base[7:]]
            if not any(os.path.exists(os.path.join(self.folder, x)) or
                       os.path.exists(os.path.join(self.folder, x + ".part")) for x in names):
                try:
                    fd = os.open(os.path.join(self.folder, base + ".json"),
                                 os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                    os.write(fd, b'{"status": "recording"}\n')
                    os.close(fd)
                    return base
                except FileExistsError:
                    pass
            n += 1

    # ---- audio thread side ----
    def push(self, mix, stems):
        """non-blocking; mix (n, mix_ch), stems (n, stem_ch) or None"""
        if self.closed or self.error:
            return
        n = len(mix)
        item = (self._gap, mix.astype("float32") if self.want_mix else None,
                stems.astype("float32") if (self.want_stems and stems is not None) else None, n)
        try:
            self.q.put_nowait(item)
            self._gap = 0
            qs = self.q.qsize()
            if qs > self.q_max:
                self.q_max = qs
        except Exception:                                    # noqa: BLE001 (queue.Full)
            self.dropped += n
            self._gap += n

    # ---- writer thread ----
    def _path(self, kind, part):
        nm = "Bolero_%s_%s%s.wav" % (kind, self.base[7:], "" if part == 1 else "_part%02d" % part)
        return os.path.join(self.folder, nm)

    def _sf_open(self, kind, ch, part):
        import soundfile as sf
        path = self._path(kind, part)
        fh = sf.SoundFile(path + ".part", "w", samplerate=self.sr, channels=ch,
                          subtype="FLOAT", format="WAV")
        return dict(fh=fh, path=path, part=part, frames=0, ch=ch, kind=kind, written_bytes=0)

    def _write(self, kind, ch, data):
        f = self._open.get(kind)
        if f is None:
            f = self._open[kind] = self._sf_open(kind, ch, 1)
            if kind == "Repetitions" and self.stem_delay:
                # stems are taken before the limiter's look-ahead: delayed
                # here by the same amount, so mix and stems share one timeline
                f["fh"].write(self._zeros(self.stem_delay, ch))
                f["frames"] += self.stem_delay
                f["written_bytes"] += self.stem_delay * ch * 4
        if f["written_bytes"] + len(data) * ch * 4 > self.PART_BYTES:
            self._finish_file(f, ok=True)
            f = self._open[kind] = self._sf_open(kind, ch, f["part"] + 1)
        f["fh"].write(data)
        f["frames"] += len(data)
        f["written_bytes"] += len(data) * ch * 4

    def _zeros(self, n, ch):
        import numpy as np
        return np.zeros((n, ch), dtype=np.float32)

    def _finish_file(self, f, ok):
        try:
            f["fh"].close()
        except Exception as ex:                              # noqa: BLE001
            ok = False
            self.error = self.error or "closing %s: %s" % (os.path.basename(f["path"]), ex)
        final = f["path"] if ok else f["path"][:-4] + "_INCOMPLETE.wav"
        try:
            os.replace(f["path"] + ".part", final)
        except OSError as ex:
            self.error = self.error or "renaming %s: %s" % (os.path.basename(f["path"]), ex)
            final = f["path"] + ".part"
        self.files.append(dict(kind=f["kind"], path=final, ok=ok and final.endswith(".wav")
                               and not final.endswith("_INCOMPLETE.wav"),
                               channels=f["ch"], frames=f["frames"], part=f["part"],
                               bytes=os.path.getsize(final) if os.path.exists(final) else 0))

    def _writer(self):
        """the ONLY owner of the open files: it writes them, and it alone
        closes and renames them once the sentinel arrives (v0.8.1) - close()
        never touches a file the writer may still be using"""
        import queue
        while True:
            try:
                item = self.q.get(timeout=0.2)
            except queue.Empty:
                continue
            if item is None:
                break
            if self.error:
                continue                                     # drain, write nothing more
            gap, mix, stems, n = item
            try:
                if gap:
                    if self.want_mix:
                        self._write("Mix", self.mix_ch, self._zeros(gap, self.mix_ch))
                    if self.want_stems:
                        self._write("Repetitions", self.stem_ch, self._zeros(gap, self.stem_ch))
                if mix is not None:
                    self._write("Mix", self.mix_ch, mix)
                if stems is not None:
                    self._write("Repetitions", self.stem_ch, stems)
                self.frames += gap + n
            except Exception as ex:                          # noqa: BLE001
                self.error = "disk write failed: %s" % ex
        late = self.late
        for f in list(self._open.values()):
            # finished after close() gave up waiting: the data may be whole,
            # but the session already reported it as unfinished - _INCOMPLETE
            self._finish_file(f, ok=not self.error and not late)
        self._open = {}
        self.finalised = True
        if late:
            self._write_meta(dict(note="the writer finished after the stop had been reported"))

    def close(self, timeout=30.0, extra_meta=None):
        """finalise (normal STOP, Block completion, orderly shutdown).
        Waits for the writer; if it does not finish within timeout (a disk
        that stopped responding) the files are NOT touched here: they stay
        *.wav.part, the error is reported, and the writer renames them
        *_INCOMPLETE.wav if it ever finishes."""
        if self.closed:
            return self.files
        self.closed = True
        t_end = time.time() + timeout
        try:
            if self._gap:
                # blocks lost at the very end: their length still counts
                self.q.put((self._gap, None, None, 0), timeout=max(0.01, t_end - time.time()))
                self._gap = 0
            self.q.put(None, timeout=max(0.01, t_end - time.time()))
        except Exception:                                    # noqa: BLE001 (queue.Full)
            self.error = self.error or "the disk did not respond: the writer could not be stopped"
        self._th.join(max(0.01, t_end - time.time()))
        if self._th.is_alive():
            self.late = True
            self.error = self.error or ("the disk did not respond within %.0f s: the files stay "
                                        "*.wav.part (renamed *_INCOMPLETE.wav if the writer "
                                        "finishes later)" % timeout)
            if not any(f.get("kind") for f in self.files):
                for kind, f in list(self._open.items()):
                    self.files.append(dict(kind=kind, path=f["path"] + ".part", ok=False,
                                           channels=f["ch"], frames=f["frames"], part=f["part"],
                                           bytes=0))
        self.extra_meta = extra_meta or {}
        self._write_meta(self.extra_meta)
        return self.files

    def _write_meta(self, extra):
        meta = dict(self.meta)
        meta.update(getattr(self, "extra_meta", {}) or {})
        meta.update(extra or {})
        meta.update(dict(
            engine="bolero_delay.py " + VERSION, sample_rate=self.sr,
            timeline="sample 0 = the first output sample after START (live) / the first "
                     "input sample (offline); mix and repetition files share it",
            mix_channels=self.mix_ch, repetition_channels=self.stem_ch,
            repetition_channel_order=["R%d" % (k + 1) for k in range(self.stem_ch)],
            stems_note="channel k = repetition k, mono, after its own gains, the block "
                       "normalisation and the shared density gain, BEFORE panning and the "
                       "master limiter; their sum need not equal the mix sample for sample - "
                       "the mix is the authoritative result",
            dropped_samples=self.dropped, error=self.error,
            seconds=self.frames / float(self.sr),
            files=[dict(f, path=os.path.basename(f["path"])) for f in self.files]))
        try:
            import json
            write_text_atomic(os.path.join(self.folder, self.base + ".json"),
                              json.dumps(meta, indent=1, default=str) + "\n")
        except Exception as ex:                              # noqa: BLE001
            self.error = self.error or "metadata: %s" % ex

    def summary(self):
        L = ["save_mode=" + self.mode, "save_folder=" + self.folder,
             "save_seconds=%.1f" % (self.frames / float(self.sr)),
             "save_dropped_samples=%d" % self.dropped, "save_queue_max=%d" % self.q_max,
             "save_error=" + (self.error or "")]
        for f in self.files:
            L.append("saved_%s=%s|%d|%d|%.1f|%d" % (f["kind"].lower(), f["path"], f["channels"],
                                                    f["bytes"], f["frames"] / float(self.sr),
                                                    int(f["ok"])))
        L.append("saved_meta=" + os.path.join(self.folder, self.base + ".json"))
        return L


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
    def __init__(self, a, session=None, console=False):
        self.a, self.session, self.console = a, session, console
        self.np = import_dsp()
        self.cfg = Config(a)
        self.cfg.dry_db = -100.0          # the performer is acoustically present
        self.sr = int(a.sr)
        # v0.10: the memory and the formal clock are checked BEFORE anything
        # is allocated (a refused delay set never allocates its memory)
        self.pre_error = "; ".join(self.cfg.errors())
        if not self.pre_error and self.cfg.structure == "delay":
            _, _, merr = memory_report(self.cfg, self.sr)
            self.pre_error = merr or "; ".join(prepare_formal(self.cfg, self.sr, live=True))
        if self.pre_error and self.cfg.structure == "delay":
            # nothing will run: a minimal stand-in processor for the status only
            self.cfg.delays = [min(1.0, max(DELAY_MIN_S, d)) for d in (self.cfg.delays or
                                                                     [1.0] * self.cfg.reps)]
            self.cfg.layers = None
            if len(self.cfg.delays) != self.cfg.reps:
                self.cfg.delays = [1.0] * self.cfg.reps
        self.proc = self._new_proc()
        self.state, self.message = "starting", ""
        self.errors = 0
        self.t_start = time.time()
        self.sim_out = []
        # (the simulated output is kept only when it is wanted - a long
        # simulated session must not grow in memory)
        self.keep_sim = bool(getattr(a, "sim_out", "") or getattr(a, "sim_keep", 0))
        # v0.5: leakage protection of the recording (Call & Response EchoGate)
        self.protect = LeakProtect(self.sr, self.np) \
            if getattr(a, "gate_mode", "adaptive") == "adaptive" else None
        self.in_q = collections.deque()
        # (a --simulate session has no loudspeakers: nothing to calibrate)
        self.cal = "pending" if (self.protect is not None and getattr(a, "calib_burst", 0)
                                 and not getattr(a, "simulate", "")) else "off"
        self.burst, self.burst_pos, self.cal_t_end = None, 0, None
        # v0.6 explicit start: calibrating -> armed -> recording.  Nothing that
        # sounds or is heard before START (audio check, calibration sound,
        # level checks while armed) ever reaches the memory: at START a
        # fresh processor begins with an empty memory and zero clocks.
        self.wait_start = bool(getattr(a, "wait_start", 0)) and not getattr(a, "simulate", "")
        self.start_req = False
        self.rec_on = False
        self.live_phase = "calibrating" if self.cal == "pending" else \
            ("armed" if self.wait_start else "recording")
        self.analyse_in_render = True
        self.t_rec = None
        if self.live_phase == "recording":
            self.rec_on = True
            self.t_rec = time.time()
        # v0.6 monitoring
        self.in_pk = 0.0                  # peak since the last status line
        self.in_pk_max = 0.0
        self.in_clips = 0                 # input samples at full scale
        self.in_over = 0                  # input overflows (samples lost)
        self.out_under = 0                # output underflows (dropouts)
        self.q_max = 0                    # largest backlog of the protection queue
        self.in_rms_db = -120.0
        # v0.8 checks that are rejected explicitly - never worked around
        self.rec = None
        self.cfg_error = self.pre_error or "; ".join(self.cfg.errors())
        sim = bool(getattr(a, "simulate", ""))
        if not self.cfg_error and self.cfg.routing == "discrete" and self.protect is not None \
                and not sim:
            self.cfg_error = ("Discrete multichannel routing is not available with the leakage "
                              "protection: the protection's model and calibration know two "
                              "loudspeakers and have not been validated for %d independent ones. "
                              "Use Stereo routing (and save the repetitions as separate channels), "
                              "or choose Feedback_protection Off yourself if the microphone "
                              "cannot hear the loudspeakers (headphones, isolated booth, "
                              "line input)." % self.cfg.nch)
        if not self.cfg_error and self.cfg.process == "responsive" and self.protect is None \
                and not sim:
            self.cfg_error = ("Responsive Memory needs the leakage protection (Feedback_protection "
                              "Adaptive): without it the microphone's loudspeaker sound would be "
                              "taken for the performer's activity.")
        if not self.cfg_error and self.cfg.save_mode != "off":
            sd_ = os.path.abspath(self.cfg.save_dir or ".")
            if session and os.path.abspath(session) in (sd_, os.path.dirname(sd_)) or \
                    (session and sd_.startswith(os.path.abspath(session) + os.sep)):
                self.cfg_error = "the save folder must be outside the session folder"
        if self.live_phase == "recording" and not self.cfg_error:
            self._open_recorder()

    def _open_recorder(self):
        """v0.8: the recorder starts with START - never earlier"""
        cfg = self.cfg
        if cfg.save_mode == "off":
            self.rec = None
            return
        self.proc.capture_stems = cfg.save_mode in ("stems", "both")
        try:
            self.rec = Recorder(self.sr, cfg.save_mode, cfg.save_dir or ".", cfg.nch, cfg.reps,
                                stem_delay=self.proc.latency, meta=self._rec_meta())
        except Exception as ex:                              # noqa: BLE001
            self.rec = None
            self.message = "SAVE FAILED to start: %s" % ex
            self.rec_error = str(ex)

    def _rec_meta(self):
        cfg = self.cfg
        return dict(mode="live" + (" (simulated input)" if getattr(self.a, "simulate", "") else ""),
                    mix_is="the ELECTRONIC playback only (what the engine sent to the "
                           "loudspeakers), not a recording of the acoustic performance",
                    structure=cfg.structure, range_s=cfg.range_s, reps=cfg.reps,
                    interval_s=cfg.interval, selection=cfg.selection, process=cfg.process,
                    routing=cfg.routing, crescendo_db=cfg.crescendo_db, first_db=cfg.first_db,
                    density=cfg.density, normalize=cfg.normalize, seed=cfg.seed,
                    preset=getattr(self.a, "preset_name", ""),
                    limiter_latency_samples=self.proc.latency,
                    started=time.strftime("%Y-%m-%d %H:%M:%S"))

    def _new_proc(self):
        # block / loop: the output clock starts with the input clock; the
        # margin keeps the repetitions behind the newest recorded sample (the
        # protection holds the recording back by ~180 ms, the worker by ~10 ms)
        p = Bolero(self.sr, self.cfg, self.np,
                   margin=int(0.5 * self.sr) if self.cfg.structure in ("block", "loop") else 0)
        p.analyse_in_render = getattr(self, "analyse_in_render", True)
        p.live_once_rel = bool(p.once and not p.evmode)
        return p

    def _start_recording(self):
        """v0.6 START: a new memory from zero (worker thread)"""
        self.rec_on = False
        proc = self._new_proc()
        if self.protect is not None:
            self.in_q.clear()
            self.protect.start_recording()
        if self.cfg.process == "responsive" and self.protect is not None:
            g = self.protect.gate
            # calibrated coupling, or 0 dB (anything not louder than the
            # loudspeakers themselves is ignored) without a calibration
            proc.leak_coupling_db = g.coupling_db if g.calibrated and g.coupling_db is not None \
                else 0.0
        self.proc = proc
        self.t_rec = time.time()
        self._open_recorder()
        self.live_phase = "recording"
        self.rec_on = True

    def monitor_pairs(self):
        pk, self.in_pk = self.in_pk, 0.0
        db = lambda v: fnum(20 * math.log10(max(v, 1e-6)), 1)     # noqa: E731
        return [("live_phase", self.live_phase),
                ("in_peak_db", db(pk)), ("in_peak_max_db", db(self.in_pk_max)),
                ("in_rms_db", fnum(self.in_rms_db, 1)),
                ("in_clips", self.in_clips), ("in_overflows", self.in_over),
                ("out_underflows", self.out_under), ("backlog_max", self.q_max),
                ("backlog", len(self.in_q)), ("callback_errors", self.errors),
                ("rec_seconds", fnum(time.time() - self.t_rec, 1) if self.t_rec else "0"),
                ("save_mode", self.cfg.save_mode),
                ("save_seconds", fnum(self.rec.frames / float(self.sr), 1) if self.rec else "0"),
                ("save_dropped", self.rec.dropped if self.rec else 0),
                ("save_error", (self.rec.error if self.rec else getattr(self, "rec_error", ""))
                 .replace("\n", " "))]

    def status(self):
        if not self.session:
            return
        pairs = [("state", self.state), ("message", self.message),
                 ("version", VERSION), ("heartbeat", "%.3f" % time.time())]
        if self.state in ("running", "stopping", "stopped"):
            pairs += self.monitor_pairs()
            pairs += self.proc.status_pairs()
            pairs += self.protect.status() if self.protect is not None else [("gate_mode", "off")]
            pairs.append(("calibration", self.cal))
        write_kv_retry(os.path.join(self.session, "status.txt"), pairs)

    def _in_cb(self, indata, frames, tinfo, st):
        try:
            if st and getattr(st, "input_overflow", False):
                self.in_over += 1
            pk = float(self.np.max(self.np.abs(indata))) if frames else 0.0
            if pk > self.in_pk:
                self.in_pk = pk
            if pk > self.in_pk_max:
                self.in_pk_max = pk
            if pk >= 0.999:
                self.in_clips += int(self.np.sum(self.np.abs(indata) >= 0.999))
            x = indata[:, 0] if indata.shape[1] == 1 else indata.mean(axis=1)
            r = float(self.np.sqrt(self.np.mean(x * x))) if frames else 0.0
            self.in_rms_db = 20 * math.log10(r + 1e-9)
            if self.protect is None:
                if self.rec_on:
                    self.proc.write(x)
            else:
                # judged by the gate in the worker thread, never in the callback
                self.in_q.append((np_copy(x), time.time()))
        except Exception:                                  # noqa: BLE001
            self.errors += 1

    def _out_cb(self, outdata, frames, tinfo, st):
        np = self.np
        try:
            if st and getattr(st, "output_underflow", False):
                self.out_under += 1
            p = self.proc
            nch = self.cfg.nch
            if self.cal == "playing":
                y = np.zeros((frames, 2))
                part = self.burst[self.burst_pos:self.burst_pos + frames]
                y[:len(part)] = part
                self.burst_pos += frames
                if self.burst_pos >= len(self.burst):
                    self.cal, self.cal_t_end = "tail", time.time()
            elif not self.rec_on:
                y = np.zeros((frames, nch))
            else:
                if not p.block:
                    target = p.written - frames - LIVE_LATENCY
                    if abs(p.rendered - target) > LIVE_RESYNC:
                        p.rendered = target
                        p.resyncs += 1
                y = p.render(frames)
                rec = self.rec
                if rec is not None:
                    rec.push(y, p.last_stems)        # a queue put - never the disk
            if self.protect is not None:
                self.protect.push_out(y, time.time())
            if nch != 2:
                # v0.8 discrete: repetition k -> device channel k (validated
                # before the start: the device has at least nch channels)
                outdata[:, :y.shape[1]] = y
                if outdata.shape[1] > y.shape[1]:
                    outdata[:, y.shape[1]:] = 0
            elif outdata.shape[1] == 1:
                outdata[:, 0] = (0.5 * (y[:, 0] + y[:, 1])).astype(np.float32)
            else:
                outdata[:, 0] = y[:, 0]
                outdata[:, 1] = y[:, 1]
                if outdata.shape[1] > 2:
                    outdata[:, 2:] = 0
        except Exception:                                  # noqa: BLE001
            self.errors += 1
            outdata[:] = 0

    def _events_file(self):
        if not self.proc.evmode or self.rec is None:
            return None
        path = os.path.join(self.rec.folder, self.rec.base + "_events.csv")
        try:
            write_events_csv(self.proc, path)
            return path
        except OSError:
            return None

    def _protect_step(self):
        """worker: microphone blocks through the gate into the memory; the
        optional calibration sound (as in Call & Response)"""
        pr = self.protect
        if pr is None:
            return
        if len(self.in_q) > self.q_max:
            self.q_max = len(self.in_q)
        while self.in_q:
            x, t = self.in_q.popleft()
            y = pr.process(x, t)
            if self.rec_on and len(y):
                self.proc.write(y)
        if self.cal == "pending":
            self.burst = calibration_burst(self.sr)
            self.burst_pos = 0
            self.cal = "playing"
        elif self.cal == "tail" and time.time() - self.cal_t_end > GATE_MAX_DELAY_S + 0.5:
            n = int((len(self.burst) / float(self.sr) + GATE_MAX_DELAY_S + 0.5) / pr.hop_s)
            ok = pr.gate.calibrate(n)
            self.cal = "done" if ok else "failed"
            if self.wait_start:
                self.live_phase = "armed"
            else:
                self._start_recording()

    def _simulate(self, stop_ev):
        """--simulate file.wav: the file plays the role of the microphone,
        paced in real time; the output is collected (tests without audio)."""
        import soundfile as sf
        np = self.np
        x, sr = sf.read(self.a.simulate, dtype="float64", always_2d=True)
        x = x.mean(axis=1)
        if sr != self.sr:
            self.sr = sr
            self.proc = self._new_proc()
        blk = 1024
        i = 0
        t0 = time.time()
        while not stop_ev.is_set():
            seg = x[i:i + blk]
            if len(seg) < blk:
                seg = np.concatenate([seg, np.zeros(blk - len(seg))])
            t_sim = (i + blk) / float(sr)
            if self.protect is not None:
                seg = self.protect.process(seg, t_sim)
            self.proc.write(seg)
            if not self.proc.block:
                self.proc.rendered = self.proc.written - blk
            y = self.proc.render(blk)
            if self.rec is not None:
                self.rec.push(y, self.proc.last_stems)
            if self.protect is not None:
                self.protect.push_out(y, t_sim)
            if self.keep_sim:
                self.sim_out.append(y)
            i += blk
            wait = t0 + i / float(sr) / max(self.a.sim_speed, 0.1) - time.time()
            if wait > 0:
                time.sleep(wait)

    def console_draw_block(self):
        p = self.proc
        ln = p.lanes()
        blk = p.blockN / float(self.sr)
        ph = p.phase()
        rb = p.rec_block()
        rec = (min(p.written, p.blockN) if p.once else p.written - rb * p.blockN) / float(self.sr)
        if ph == "looping":
            head = "RECORDING block %d - the loop never stops   %5.1f / %.0f s" % (rb + 1, rec, blk)
        elif ph == "recording":
            head = "RECORDING THE BLOCK - play now   %5.1f / %.0f s" % (rec, blk)
        else:
            head = "LISTEN - the block returns %d times, every %.1f s" % (self.cfg.reps,
                                                                        self.cfg.interval)
        width = min(p.ncells, 100)
        rows = ["Bolero Delay Machine %s   %s   in %5.1f dB   out %5.1f dB"
                % (VERSION, self.cfg.selection, p.in_db, p.out_db), head,
                "(the block runs left -> right; ^ = where each repetition is now; Ctrl+C stops)", ""]
        rows.append("%-26s|%s|" % ("BLOCK", ln[0][:width]))
        for v, s in zip(p.voices, ln[1:]):
            b, pos = p.lane_block(v)
            tag = ("R%d %s" % (v["k"], v["name"]))[:17]
            if pos < 0:
                info = "in %4.0f s" % -pos
            elif pos > blk:
                info = "done"
            else:
                info = ("b%d " % (b + 1) + v["rule"])[:9]
            rows.append("%-17s%9s|%s| %s" % (tag, info, s[:width], "ON " if v["now_on"] else "   "))
            if 0 <= pos <= blk:
                j = int(pos / blk * width)
                rows.append(" " * 27 + " " * min(j, width - 1) + "^")
        rows.append("")
        rows.append("digits = level of a cell that sounds, '-' = held back by the selection")
        sys.stdout.write("\x1b[H\x1b[J" + "\n".join(rows) + "\n")
        sys.stdout.flush()

    def console_draw(self):
        if self.live_phase != "recording":
            pk = 20 * math.log10(max(self.in_pk, 1e-6))
            self.in_pk = 0.0
            head = ("CALIBRATING - the calibration sound plays (left, then right); "
                    "nothing is recorded" if self.live_phase == "calibrating" else
                    "READY - press Enter to START recording (the memory is empty)")
            rows = ["Bolero Delay Machine %s" % VERSION, head, "",
                    "input peak %6.1f dBFS   clipped samples %d   calibration %s"
                    % (pk, self.in_clips, self.cal)]
            sys.stdout.write("\x1b[H\x1b[J" + "\n".join(rows) + "\n")
            sys.stdout.flush()
            return
        if self.proc.block:
            return self.console_draw_block()
        ln = self.proc.lanes()
        el = self.proc.written / float(self.sr)
        rows = ["Bolero Delay Machine %s   %.1f s   selection %s   in %5.1f dB   out %5.1f dB"
                % (VERSION, el, self.cfg.selection, self.proc.in_db, self.proc.out_db),
                "memory %.0f s, %d repetitions every %.2f s   (now = right edge, Ctrl+C stops)"
                % (self.cfg.range_s, self.cfg.reps, self.cfg.interval), ""]
        width = min(self.proc.ncells, 100)
        rows.append("%-26s|%s|" % ("MEMORY", ln[0][:width][::-1]))
        for v, s in zip(self.proc.voices, ln[1:]):
            k = v["k"]
            wait = v["D"] / float(self.sr) - el
            tag = ("R%d %s" % (k, v["name"]))[:17]
            info = "in %4.0f s" % wait if wait > 0 else "%-8s" % v["rule"][:8]
            rows.append("%-17s%9s|%s| %s" % (tag, info, s[:width][::-1],
                                              "ON " if v["now_on"] else "   "))
        rows.append("")
        rows.append("digits = level of a cell that sounds, '-' = held back by the selection")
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
            if a.simulate:
                sim = threading.Thread(target=self._simulate, args=(stop_ev,), daemon=True)
            else:
                import sounddevice as sd
                in_dev = resolve_device(sd, a.device, "input")
                out_dev = resolve_device(sd, a.output_device, "output")
                info = (sd.query_devices(out_dev) if out_dev is not None
                        else sd.query_devices(kind="output"))
                och = 2 if int(info.get("max_output_channels", 2)) >= 2 else 1
                if self.cfg.nch != 2:
                    # v0.8 discrete routing: the device must really offer the
                    # channels - never folded down to stereo
                    have = int(info.get("max_output_channels", 0))
                    if have < self.cfg.nch:
                        return self.finish("error", "Discrete routing needs %d output channels; "
                                           "'%s' offers %d" % (self.cfg.nch, info.get("name", "?"),
                                                               have))
                    try:
                        sd.check_output_settings(device=out_dev, channels=self.cfg.nch,
                                                 samplerate=self.sr, dtype="float32")
                    except Exception as ex:                  # noqa: BLE001
                        return self.finish("error", "Discrete routing: %d channels at %d Hz "
                                           "cannot be opened on '%s': %s"
                                           % (self.cfg.nch, self.sr, info.get("name", "?"), ex))
                    och = self.cfg.nch
                # the output callback only renders (measured p99 2.6 ms, max 5 ms
                # per 512 samples); cell analysis + transposition run in a
                # worker thread, never in the audio callback
                self.proc.analyse_in_render = False
                self.analyse_in_render = False
                streams = [sd.InputStream(samplerate=self.sr, channels=1, dtype="float32",
                                          blocksize=512, device=in_dev, callback=self._in_cb),
                           sd.OutputStream(samplerate=self.sr, channels=och, dtype="float32",
                                           blocksize=1024, latency="high", device=out_dev,
                                           callback=self._out_cb)]
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot open audio devices: %s" % ex)
        def worker():
            while not stop_ev.is_set():
                try:
                    self._protect_step()
                    if self.start_req and self.live_phase == "armed":
                        self.start_req = False
                        self._start_recording()
                    self.proc.analyse()
                except Exception:                            # noqa: BLE001
                    self.errors += 1
                time.sleep(0.01)
        wk = threading.Thread(target=worker, daemon=True) if not a.simulate else None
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
            os.system("")                                    # ANSI on Windows 10+ consoles
        reason, state = "", "stopped"
        t_status = t_draw = 0.0
        if self.console and self.wait_start:
            def ask():
                try:
                    sys.stdin.readline()
                except Exception:                            # noqa: BLE001
                    pass
                self.start_req = True
            threading.Thread(target=ask, daemon=True).start()
        try:
            while True:
                time.sleep(0.05)
                now = time.time()
                if self.session:
                    if self.live_phase == "armed" and \
                            os.path.exists(os.path.join(self.session, "start.request")):
                        self.start_req = True
                    if os.path.exists(os.path.join(self.session, "stop.request")):
                        reason = "stopped by the user"
                    elif a.heartbeat:
                        try:
                            beat = os.path.getmtime(os.path.join(self.session, "praat_alive.txt"))
                        except OSError:
                            beat = self.t_start
                        if now - beat > HEARTBEAT_TIMEOUT_S:
                            reason = "Praat stopped responding (no heartbeat)"
                if not reason and a.session_minutes > 0 and \
                        now - self.t_start > 60 * a.session_minutes:
                    reason = "session length reached (%g min)" % a.session_minutes
                if not reason and self.proc.finished():
                    reason = "the form is complete - all %d repetitions played" % self.cfg.reps
                if not reason and sim is not None and not sim.is_alive():
                    reason, state = "simulation ended", "error"
                if not reason and a.sim_seconds > 0 and \
                        self.proc.written / float(self.sr) >= a.sim_seconds:
                    reason = "simulation length reached"
                if reason:
                    break
                if now - t_status >= 0.1:
                    self.status()
                    t_status = now
                if self.console and now - t_draw >= 0.5:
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
        return self.finish(state, reason)

    def finish(self, state, reason):
        self.state, self.message = state, reason
        rec_lines = []
        if self.rec is not None:
            ev = self._events_file()
            self.rec.close(extra_meta=dict(stopped=reason, events_csv=ev or ""))
            rec_lines = self.rec.summary()
            if self.rec.error:
                self.message = reason = reason + " | SAVE ERROR: " + self.rec.error
        elif getattr(self, "rec_error", ""):
            rec_lines = ["save_error=" + self.rec_error]
        if getattr(self.a, "sim_out", "") and self.sim_out:
            import soundfile as sf
            y = self.np.concatenate(self.sim_out)
            sf.write(self.a.sim_out, y.astype(self.np.float32), self.sr, subtype="FLOAT")
        if self.session and self.proc.evmode:
            try:
                write_events_csv(self.proc, os.path.join(self.session, "events.tsv"))
            except OSError:
                pass
        if self.session:
            L = ["state=" + state, "reason=" + reason,
                 "seconds=%.1f" % (time.time() - self.t_start),
                 "callback_errors=%d" % self.errors,
                 "start=%s" % ("pressed" if self.t_rec else "never"),
                 "recorded_seconds=%.1f" % ((time.time() - self.t_rec) if self.t_rec else 0.0),
                 "input_peak_max_db=%.1f" % (20 * math.log10(max(self.in_pk_max, 1e-6))),
                 "input_clipped_samples=%d" % self.in_clips,
                 "input_overflows=%d" % self.in_over, "output_underflows=%d" % self.out_under,
                 "backlog_max_blocks=%d" % self.q_max] + self.proc.summary_lines() + \
                [self.protect.summary() if self.protect is not None else "gate mode=off",
                 "calibration=" + self.cal] + rec_lines + ["end=1"]
            try:
                write_text_atomic(os.path.join(self.session, "summary.txt"), "\n".join(L) + "\n")
            except OSError:
                pass
            self.status()
        if self.console:
            print("\n%s: %s" % (state.upper(), reason))
            for line in self.proc.summary_lines():
                if line.startswith("lane"):
                    k, rest = line.split("=", 1)
                    nm, d, ps, bl, cr = rest.split("|")[:5]
                    print("  %s %-22s delay %6s s  passed %4s  held back %4s  %+.1f dB"
                          % (k, nm, d, ps, bl, float(cr)))
        return 0 if state != "error" else 1


def write_events_csv(proc, path, lead=0):
    """v0.8: every scheduled return - capture time of its block, the time it
    became due, the time it actually began, and why.  v0.9 adds the
    nominal onset (before quantization), the end, the displacement, the
    quantization strength / grid used and whether it really sounded.
    captured_s is source time; every other time is on the OUTPUT timeline
    (offline: minus the trimmed leading silence, lead samples)."""
    sr = float(proc.sr)
    ld = lead / sr
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("block\trepetition\tcaptured_s\tdue_s\tonset_s\treason\tnominal_s\tend_s\t"
                 "shift_s\tstrength_pct\tgrid_s\tgrid_pos_s\tsounded\tq_policy\n")
        for r, e in zip(proc.ev_log, proc.ev_dicts):
            qp = e.get("q")
            fh.write("%d\t%d\t%.3f\t%.3f\t%.3f\t%s\t%.4f\t%.4f\t%.4f\t%.1f\t%.4f\t%s\t%d\t%s\n" % (
                r[0], r[1], r[2], r[3] - ld, r[4] - ld, r[5], e["nominal"] / sr - ld,
                e["end"] / sr - ld, e.get("shift", 0.0), 100.0 * e.get("strength", 0.0),
                e.get("grid", 0.0), "%.4f" % (qp / sr - ld) if qp is not None else "-",
                int(e.get("sounded", 0)), (e.get("qpolicy") or "-").replace(" ", "_")))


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


def cmd_check(args):
    """Audio path check (no Praat): 1) a 1 s tone on the output, 2) 3 s
    recorded from the input with its level, 3) that recording played back
    on the output (raised to -12 dBFS peak so it is audible)."""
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
    print("INPUT : %s  (default rate %d Hz, %d ch)" % (iin["name"], int(iin["default_samplerate"]),
                                                       int(iin["max_input_channels"])))
    print("OUTPUT: %s  (default rate %d Hz, %d ch)" % (iout["name"], int(iout["default_samplerate"]),
                                                        int(iout["max_output_channels"])))
    print("rate used: %d Hz" % sr)
    rc = 0
    try:
        print("\n1) TONE: 440 Hz, 1 s, -12 dBFS on the output - do you hear it?")
        t = np.arange(sr) / float(sr)
        tone = (0.25 * np.sin(2 * np.pi * 440 * t) * np.minimum(1, np.minimum(t, 1 - t) / 0.02))
        sd.play(np.tile(tone[:, None], (1, och)).astype(np.float32), sr, device=dout, blocking=True)
    except Exception as ex:                                  # noqa: BLE001
        print("   OUTPUT FAILED: %s" % ex)
        rc = 1
    try:
        print("\n2) RECORD: speak / play now for 3 s ...")
        x = sd.rec(int(3 * sr), samplerate=sr, channels=1, device=din, dtype="float32",
                   blocking=True)[:, 0].astype(np.float64)
        pk = float(np.max(np.abs(x))) if len(x) else 0.0
        rms = float(np.sqrt(np.mean(x * x))) if len(x) else 0.0
        print("   input peak %.1f dBFS, rms %.1f dBFS" % (20 * math.log10(pk + 1e-9),
                                                         20 * math.log10(rms + 1e-9)))
        if pk < 1e-4:
            print("   -> NO SIGNAL: wrong input device / channel, or the gain is at zero")
        elif pk < 0.03:
            print("   -> VERY LOW: raise the input gain (the first repetitions are a further "
                  "18 + 6 dB down)")
        print("\n3) PLAYBACK of the recording (raised to -12 dBFS peak) ...")
        y = x * (0.25 / pk) if pk > 1e-4 else x
        sd.play(np.tile(y[:, None], (1, och)).astype(np.float32), sr, device=dout, blocking=True)
    except Exception as ex:                                  # noqa: BLE001
        print("   INPUT FAILED: %s" % ex)
        rc = 1
    print("\nIf 1) and 3) are heard, the session is heard on the same devices: keep")
    print("Input_device = %s and Output_device = %s in the form." % (args.device, args.output_device))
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


# ============================================================
# probe / devices / launch / session cleanup (Call & Response protocol)
# ============================================================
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
# self-test (objective checks only)
# ============================================================
class _A:
    def __init__(self, **kw):
        d = dict(normalize=0, structure="delay", range=60.0, reps=6, interval=10.0, cell=0.5, selection="none",
                 orchestration="plain", crescendo=18.0, dry_db=-100.0, wet_db=0.0, period=12.0,
                 seed=7, limiter=1, first_db=-4.0, density=0.0,
                 out_mode="legacy", process_timing="absolute", trim_lead=0, trim_trail=0)
        # (v0.9: the v0.1-v0.8 self-tests run the v0.8 offline renderer)
        d.update(kw)
        self.__dict__.update(d)


# ============================================================
# v0.7 playback presets.  The mapping lives in the Praat front-end (it
# passes explicit arguments); this mirror is used by the self-test, which
# also reads the table from Bolero_Delay_Machine.praat when it is found and
# checks that both agree.  Columns: selection, normalize, first_db,
# crescendo, density, wet_db.
# ============================================================
UNDERCURRENT_FP = "e2c6694f7289"     # decisions of v0.6.0 (seed 7, self-test material)
PRESETS = [("Faithful Playback", ("none", 0, 0.0, 0.0, 0.0, 0.0)),
           ("Gentle Accumulation", ("none", 1, -2.0, 6.0, 0.35, 0.0)),
           ("Bolero Crescendo", ("none", 1, -4.0, 12.0, 0.75, 0.0)),
           ("Selective Memory", ("rules", 0, 0.0, 0.0, 0.0, 0.0)),
           ("Undercurrent", ("undercurrent", 0, 0.0, 0.0, 0.0, 0.0))]


# v0.10 Continuous Process Counterpoint presets (mirror of the Praat table;
# Structure = Continuous delay, Standard, No selection, Quantization Off,
# normalisation off, density 0, crescendo 0; the formal clock = Memory Span)
_CP_BASE = dict(structure="delay", cd_arch="counterpoint", delay_dist="custom", process="standard",
                selection="none", quant="off", normalize=0, density=0.0, crescendo=0.0,
                wet_db=0.0, formal_ref="memory")
CP_PRESETS = [
    ("Asymmetric Canon", dict(_CP_BASE, reps=5, delay_list="17,43,71,113,179")),
    ("Polytemporal Accumulation", dict(_CP_BASE, reps=6, delay_list="11,19,31,53,89,149",
                                       dyn_mode="shared", dyn_shape="constant", dyn_start_db=0.0,
                                       life_mode="custom", life_entry="0,10,20,30,40,50",
                                       life_entry_fade="5,7,9,11,13,15",
                                       life_exit="-1,-1,-1,-1,-1,-1")),
    ("Competing Directions", dict(_CP_BASE, reps=6, delay_list="13,29,47,71,107,157",
                                  dyn_mode="competing", dyn_shape="decrescendo",
                                  dyn_start_db=0.0, dyn_target_db=-30.0, dyn_t0=0.0,
                                  dyn_dur=100.0)),
    ("Spatial Counterpoint", dict(_CP_BASE, reps=5, delay_list="19,37,67,109,173",
                                  sp_mode="custom", sp_shape="smooth",
                                  sp_starts="-1,1,-0.5,0.5,0", sp_targets="1,-1,0.5,-0.5,0",
                                  sp_t0=0.0, sp_dur=100.0)),
    ("Vanishing Memory", dict(_CP_BASE, reps=6, delay_list="17,31,53,79,113,167",
                              dyn_mode="shared", dyn_shape="constant", dyn_start_db=0.0,
                              life_mode="custom", life_entry="-1,-1,-1,-1,-1,-1",
                              life_exit="45,55,65,75,85,90", life_exit_fade="10,10,10,10,10,10")),
    ("Continuous Morphogenesis", dict(_CP_BASE, reps=6, delay_list="13,31,59,97,149,211",
                                      dyn_mode="custom",
                                      dyn_shapes="decrescendo,crescendo,arch,inverse_arch,"
                                                 "delayed_crescendo,double_arch",
                                      dyn_start_db=0.0, dyn_target_db=-30.0, dyn_t0=0.0,
                                      dyn_dur=100.0, dyn_peak=50.0,
                                      sp_mode="independent", sp_shape="smooth",
                                      sp_starts="-1,0.8,-0.4,0.3,-0.8,1",
                                      sp_targets="0.6,-0.7,1,-1,-0.1,0.2", sp_t0=0.0,
                                      sp_dur=100.0, life_mode="custom",
                                      life_entry="0,5,10,15,20,25",
                                      life_entry_fade="5,6,7,8,9,10",
                                      life_exit="55,65,75,85,90,95",
                                      life_exit_fade="10,10,10,10,10,5")),
]


def preset_kw(row):
    sel, nrm, fdb, cres, dens, wet = row
    return dict(selection=sel, normalize=int(nrm), first_db=float(fdb), crescendo=float(cres),
                density=float(dens), wet_db=float(wet))


def praat_preset_table():
    """the rows presetRow$[1..5] of the front-end, or None.  v0.8.1: any
    Bolero_Delay_Machine*.praat next to the engine or in ../Vector Chain
    (a downloaded copy may be called "Bolero_Delay_Machine (3).praat"); the
    one whose version$ equals the engine's VERSION is preferred, then the
    newest; BOLERO_PRAAT=<path> names it explicitly."""
    import re
    import glob
    here = os.path.dirname(os.path.abspath(__file__))
    cands = []
    if os.environ.get("BOLERO_PRAAT"):
        cands.append(os.environ["BOLERO_PRAAT"])
    for d in (os.path.join(here, "..", "Vector Chain"), here):
        cands += sorted(glob.glob(os.path.join(d, "Bolero_Delay_Machine*.praat")),
                        key=lambda q: -os.path.getmtime(q))

    def ver(path):
        try:
            m = re.search(r'version\$ = "([^"]+)"',
                          open(path, encoding="utf-8", errors="replace").read())
            return m.group(1) if m else ""
        except OSError:
            return ""
    if not os.environ.get("BOLERO_PRAAT"):
        cands.sort(key=lambda q: 0 if ver(q) == VERSION else 1)
    for path in cands:
        if os.path.isfile(path):
            txt = open(path, encoding="utf-8", errors="replace").read()
            rows = {}
            for k, row in re.findall(r'presetRow\$\[(\d)\] = "([^"]*)"', txt):
                w = row.split()
                rows[int(k)] = (w[0], int(w[1]), float(w[2]), float(w[3]), float(w[4]),
                                float(w[5]))
            return rows, path
    return None, None


def cmd_self_test(args):
    np = import_dsp()
    sr = 16000
    res = []

    def check(name, ok, info=""):
        res.append(ok)
        print("%s  %-46s %s" % ("PASS" if ok else "FAIL", name, info))

    # 1 impulse: positions and crescendo
    x = np.zeros(int(1.0 * sr))
    x[int(0.3 * sr)] = 0.5
    cfg = Config(_A(range=6.0, interval=1.0, limiter=0))
    y, p = render_array(x, sr, cfg, block=333)
    # equal-power panning: the power across both channels is pan-independent
    m = np.sqrt(y[:, 0] ** 2 + y[:, 1] ** 2) * np.sign(y[:, 0] + y[:, 1] + 1e-30)
    pos_ok, gains = True, []
    for k in range(1, 7):
        i = int(0.3 * sr) + k * sr
        w = m[i - 3:i + 4]
        pos_ok &= int(np.argmax(np.abs(w))) == 3
        gains.append(abs(m[i]))
    step = [20 * math.log10(gains[k] / gains[k - 1]) for k in range(1, 6)]
    check("impulse copies at 0.3 + k x 1.0 s", pos_ok)
    exp_step = [18.0 / 5] * 5               # same level in both channels, no panning
    check("crescendo 18 dB over 6 repetitions", max(abs(a - b) for a, b in zip(step, exp_step)) < 0.05,
          "steps " + " ".join("%.2f" % s for s in step))
    check("nothing before the first repetition", float(np.max(np.abs(m[:int(1.29 * sr)]))) < 1e-9)

    # 2 block-size invariance (undercurrent, Bolero orchestration, limiter off)
    rng = np.random.default_rng(3)
    t = np.arange(int(8 * sr)) / sr
    env = (np.sin(2 * np.pi * 0.7 * t) > -0.2).astype(float)
    x2 = env * (0.3 * np.sin(2 * np.pi * 330 * t) + 0.1 * rng.standard_normal(len(t)) *
                (np.sin(2 * np.pi * 0.31 * t) > 0))
    c2 = dict(range=12.0, interval=2.0, selection="undercurrent", orchestration="bolero",
              period=2.0, limiter=0)
    ya, pa = render_array(x2, sr, Config(_A(**c2)), block=256)
    yb, pb = render_array(x2, sr, Config(_A(**c2)), block=1500)
    d = float(np.max(np.abs(ya - yb)))
    check("block-size invariance (256 vs 1500)", d < 1e-7 and sorted(pa.log) == sorted(pb.log), "max diff %.1e" % d)
    passed = sum(r[5] for r in pa.log)
    check("undercurrent passes some, holds back some", 0 < passed < len(pa.log),
          "%d of %d cells" % (passed, len(pa.log)))

    # 3 v0.4: a repetition is the recording itself - sample for sample, both
    #   channels, only scaled by its gain (no filter, no transposition)
    xr = 0.12 * rng.standard_normal(int(3 * sr))      # peaks < 0.99 (limiter off)
    yr, prr = render_array(xr, sr, Config(_A(range=2.0, reps=1, interval=1.0, crescendo=0.0,
                                             limiter=0)))
    gr = prr.voices[0]["gain"]
    a0 = int(1.25 * sr)
    pg = (prr.voices[0]["pl"], prr.voices[0]["pr"])
    er = max(float(np.max(np.abs(yr[a0:a0 + sr, ch] - pg[ch] * gr * xr[a0 - sr:a0])))
             for ch in (0, 1))
    check("repetition = the recording, unprocessed", er < 1e-6, "max error %.1e" % er)
    # 4 chance: same seed same decisions, other seed differs
    ca, _ = render_array(x2, sr, Config(_A(range=12.0, interval=2.0, selection="chance", seed=5)))
    l1 = render_array(x2, sr, Config(_A(range=12.0, interval=2.0, selection="chance", seed=5)))[1].log
    l2 = render_array(x2, sr, Config(_A(range=12.0, interval=2.0, selection="chance", seed=6)))[1].log
    l0 = render_array(x2, sr, Config(_A(range=12.0, interval=2.0, selection="chance", seed=5)))[1].log
    check("chance reproducible with a seed", l0 == l1 and l1 != l2)

    # 5 rule 'loud' passes the loud cells only
    xl = np.zeros(int(8 * sr))
    for c in range(16):
        amp = 0.5 if c % 2 == 0 else 0.05
        xl[c * sr // 2:(c + 1) * sr // 2] = amp * np.sin(2 * np.pi * 200 * np.arange(sr // 2) / sr)
    _, pr = render_array(xl, sr, Config(_A(range=12.0, interval=2.0, selection="rules")))
    loud = [r for r in pr.log if r[0] == 2 and "learning" not in r[7]]
    ok = bool(loud) and all((r[5] == 1) == (r[6] > -15) for r in loud)
    check("rule 'loud' (repetition 2) passes loud cells only", ok, "%d judged" % len(loud))

    # 6 limiter and finite output
    xh = 0.9 * np.sign(np.sin(2 * np.pi * 110 * np.arange(6 * sr) / sr))
    yh, ph = render_array(xh, sr, Config(_A(range=6.0, interval=1.0, crescendo=0.0,
                                            orchestration="bolero")))
    check("finite output, peak <= 0.99", bool(np.all(np.isfinite(yh))) and ph.peak <= 0.99,
          "peak %.3f, limiter %.1f dB, clipped %d" % (ph.peak, 20 * math.log10(ph.limiter.min_gain),
                                                     ph.clipped))

    # 7 v0.10: the continuous delay is no longer clamped to Range / Repetitions
    #   (before: 15 s -> 10 s); the memory follows the delays
    cf = Config(_A(range=60.0, reps=6, interval=15.0))
    mreq, mmb, merr = memory_report(cf, sr)
    check("v0.10: Interval kept (no Range / Repetitions clamp), memory follows",
          cf.interval == 15.0 and not cf.interval_clamped and
          cf.delays == [15.0 * k for k in range(1, 7)] and mreq == 90.0 and not merr,
          "D = %s s, memory %.0f s = %.1f MB" % (",".join("%g" % d for d in cf.delays), mreq, mmb))

    # 8 block: 2 s block, 3 repetitions every 0.7 s, plain, no selection,
    #   no crescendo: every repetition = the WHOLE block, at (block + (k-1) x 0.7)
    xb = 0.3 * np.sin(2 * np.pi * 300 * np.arange(int(3 * sr)) / sr) * \
        (1 + 0.5 * np.sin(2 * np.pi * 1.3 * np.arange(int(3 * sr)) / sr))
    cb = Config(_A(structure="block", range=2.0, reps=3, interval=0.7, crescendo=0.0,
                   dry_db=-100.0, limiter=0))
    yb, pb = render_array(xb, sr, cb, block=700)
    mb = yb.sum(axis=1)
    errs = []
    for k in range(3):
        st0 = int(2.0 * sr) + int(round(k * 0.7 * sr))
        # isolate repetition k by rendering it alone
        ck = Config(_A(structure="block", range=2.0, reps=3, interval=0.7, crescendo=0.0,
                       dry_db=-100.0, limiter=0))
        pk = Bolero(sr, ck, np, block_len=int(2 * sr))
        for v in pk.voices:
            if v["k"] != k + 1:
                v["gain"] = 0.0
        pk.write(xb)
        pk.rendered = st0
        seg = pk.render(int(2 * sr)).sum(axis=1)
        g = pk.voices[k]["gain"] * (pk.voices[k]["pl"] + pk.voices[k]["pr"])
        ref = xb[:int(2 * sr)] * g
        mid = slice(int(0.2 * sr), int(1.95 * sr))        # 15 ms one-pole gate settles
        errs.append(float(np.max(np.abs(seg[mid] - ref[mid]))))
    check("block: each repetition = the whole block", max(errs) < 1e-5,
          "max error %.1e" % max(errs))
    on = [float(np.sqrt(np.mean(mb[int((2.0 + k * 0.7) * sr) + 400:
                                    int((2.0 + k * 0.7) * sr) + 1400] ** 2))) for k in range(3)]
    pre = float(np.max(np.abs(mb[:int(1.99 * sr)])))
    check("block: silent while recording, entries at block + k x 0.7 s",
          pre < 1e-9 and all(o > 0.05 for o in on), "entries rms " + " ".join("%.2f" % o for o in on))
    check("block: input after the block is ignored", pb.written == int(2 * sr))
    tail = yb[int((2.0 + 2 * 0.7 + 2.0 + 0.1) * sr):]
    check("block: the form ends after the last repetition", float(np.max(np.abs(tail))) < 1e-6
          and abs(len(yb) / sr - 5.9) < 1e-3, "%.2f s" % (len(yb) / sr))

    # 9 v0.6 gain staging: a quiet block (-33 dBFS RMS) is brought to the
    #   session target (-26 dBFS material RMS); R1 sits First_repetition_dB
    #   (-4) re that level, the crescendo rises Crescendo_dB above R1
    xq = 0.0316 * np.sin(2 * np.pi * 220 * np.arange(int(2 * sr)) / sr)
    cq = Config(_A(structure="block", range=2.0, reps=6, interval=2.0, normalize=1,
                   orchestration="plain", dry_db=-100.0, limiter=0))
    yq, pq = render_array(xq, sr, cq)
    rmr = []
    for k in range(6):
        a0 = int((2.0 + 2.0 * k + 0.3) * sr)
        seg = yq[a0:a0 + sr]
        rmr.append(10 * math.log10(float(np.mean(seg[:, 0] ** 2 + seg[:, 1] ** 2))))
    check("normalised: R1 at -30 dBFS RMS (-26 - 4), R6 18 dB above",
          abs(20 * math.log10(pq.bgain[0]) - 7.0) < 0.2 and abs(rmr[0] - (-30.0)) < 0.5
          and abs((rmr[5] - rmr[0]) - 18.0) < 0.5,
          "gain %+.1f dB, R1 %.1f / R6 %.1f dBFS RMS" % (20 * math.log10(pq.bgain[0]),
                                                          rmr[0], rmr[5]))
    # 9b v0.6 the loudest repetition alone never peaks above -1 dBFS
    xh = 0.7 * np.sin(2 * np.pi * 220 * np.arange(int(2 * sr)) / sr)
    yh, ph = render_array(xh, sr, Config(_A(structure="block", range=2.0, reps=6, interval=2.0,
                                            normalize=1, dry_db=-100.0, limiter=0)))
    a0 = int((2.0 + 10.0 + 0.3) * sr)
    pk6 = 20 * math.log10(float(np.max(np.abs(yh[a0:a0 + sr]))))
    check("normalised: a loud block - R6 alone peaks <= -1 dBFS", pk6 <= -1.0 + 0.05,
          "R6 peak %.2f dBFS (gain %+.1f dB)" % (pk6, 20 * math.log10(ph.bgain[0])))

    # 10 v0.3 limiter: six loud stacked voices never exceed the ceiling,
    #    nothing is clipped, and the result does not depend on the block size
    xl6 = 0.9 * np.sign(np.sin(2 * np.pi * 110 * np.arange(int(6 * sr)) / sr)) * \
        (0.5 + 0.5 * np.sin(2 * np.pi * 0.9 * np.arange(int(6 * sr)) / sr))
    cl6 = dict(structure="loop", range=1.0, interval=0.25, crescendo=0.0, normalize=1,
               orchestration="bolero", dry_db=0.0, limiter=1)
    y6a, p6a = render_array(xl6, sr, Config(_A(**cl6)), block=300)
    y6b, _ = render_array(xl6, sr, Config(_A(**cl6)), block=2000)
    check("limiter: peak <= 0.95, no clipping, block-size invariant",
          p6a.peak <= LIMIT_CEILING + 1e-9 and p6a.clipped == 0 and
          float(np.max(np.abs(y6a - y6b))) < 1e-9,
          "peak %.4f, max reduction %.1f dB, clipped %d" % (
              p6a.peak, 20 * math.log10(p6a.limiter.min_gain), p6a.clipped))
    # 11 v0.3 loop: R_k = the input delayed by Range + (k-1) x Interval, for
    #    EVERY block (recording never stops); latency of the limiter compensated
    xs3 = 0.2 * rng.standard_normal(int(5 * sr))
    # (the memory holds max delay + 2 s, so the test writes as it renders)
    cfl = dict(structure="loop", range=1.0, reps=3, interval=1.0, crescendo=0.0, normalize=0,
               orchestration="plain", dry_db=-100.0, limiter=1, selection="none")
    errs = []
    for k in range(3):
        # isolate voice k: render with the other voices muted
        pk_ = Bolero(sr, Config(_A(**cfl)), np)
        for v in pk_.voices:
            if v["k"] != k + 1:
                v["gain"] = 0.0
        pk_.limiter = None
        pk_.latency = 0
        ys = []
        for i0 in range(0, len(xs3) + 3 * sr, 1000):
            pk_.write(xs3[i0:i0 + 1000] if i0 < len(xs3) else np.zeros(1000))
            ys.append(pk_.render(1000)[:, 0])
        yk = np.concatenate(ys)
        g = pk_.voices[k]["gain"] * pk_.voices[k]["pl"]
        d = int(1.0 * sr) + int(round(k * 1.0 * sr))
        seg = yk[d + int(0.25 * sr):d + int(4.9 * sr) - int(0.1 * sr) - k * sr]
        ref = g * xs3[int(0.25 * sr):int(0.25 * sr) + len(seg)]
        errs.append(float(np.max(np.abs(seg - ref))))
    check("loop: every block passes R1 -> R2 -> R3 (exact delay)", max(errs) < 1e-6,
          "max error %.1e (blocks 1..5 at delays 1, 2, 3 s)" % max(errs))
    # 12 v0.6 loop: a session level, not a per-block peak - soft (-29),
    #    loud (-9) and noise (-66 dBFS) blocks; the loud one is held by the
    #    peak guard, the noise is not boosted, no upward jump > 3 dB
    xb2 = np.concatenate([0.05 * np.sin(2 * np.pi * 200 * np.arange(sr) / sr),
                          0.5 * np.sin(2 * np.pi * 200 * np.arange(sr) / sr),
                          0.0005 * rng.standard_normal(sr)])
    _, pb2 = render_array(xb2, sr, Config(_A(structure="loop", range=1.0, reps=2, interval=1.0,
                                             normalize=1)))
    gdb = [20 * math.log10(pb2.bgain[b]) for b in range(3)]
    check("loop: session level, peak guard, noise not boosted, no jumps",
          abs(gdb[0] - 3.0) < 0.3 and gdb[1] < -8.0 and gdb[2] <= gdb[1] + 3.0 + 1e-9
          and gdb[2] <= 0.0 and 2 in pb2.quiet_blocks,
          "block gains %+.1f / %+.1f / %+.1f dB" % tuple(gdb))

    # 13 v0.5 panning: R1 hard left, Rn hard right, evenly spaced, equal power
    cpn = Config(_A(range=6.0, interval=1.0, reps=6))
    ppn = Bolero(sr, cpn, np)
    pans = [v["pan"] for v in ppn.voices]
    pw = [v["pl"] ** 2 + v["pr"] ** 2 for v in ppn.voices]
    check("pan: R1 left .. R6 right, evenly spaced, equal power",
          max(abs(a - b) for a, b in zip(pans, [-1, -0.6, -0.2, 0.2, 0.6, 1])) < 1e-12 and
          max(abs(w - 1.0) for w in pw) < 1e-12 and ppn.voices[0]["pr"] < 1e-12 and
          ppn.voices[-1]["pl"] < 1e-12, "pans " + " ".join("%+.1f" % a for a in pans))

    # 14 v0.5 leakage protection, simulated room (preliminary - not a room):
    #    -20 dB coupling with the calibration sound, plus a louder room
    for name, val in _protect_scene(sr, -20.0, True):
        check(name, val[0], val[1])
    sup12, g12, on12 = _protect_scene(sr, -12.0, True, report_only=True)
    check("protection, louder room (-12 dB): held back, playing kept",
          sup12 <= -25.0 and min(g12) > -1.0 and on12 > -3.0,
          "leakage %+.1f dB, gestures %+.2f / %+.2f dB, onset %+.1f dB" % (sup12, g12[0], g12[1],
                                                                          on12))
    sup0, _, _ = _protect_scene(sr, -20.0, False, report_only=True)
    print("INFO  without the calibration sound the model did not learn in this scene "
          "(leakage recorded %+.1f dB): the playback never sounds alone long enough - "
          "keep Calibration_sound on" % sup0)

    # 15 v0.6 realistic material (synthetic speech, singing, instrument;
    #    simulated room, -20 dB coupling, calibration on) in three states:
    #    no repetitions / one repetition / four overlapping repetitions.
    #    Fidelity = memory vs what the microphone heard, per labelled
    #    segment (onsets, consonants, decays) - nothing is filtered, so the
    #    protection can only keep (0 dB) or hold back (-40 dB).
    states = (("no repetitions", dict(reps=1, block_s=40.0, interval_s=1.0)),
              ("1 repetition", dict(reps=1, block_s=3.0, interval_s=3.0)),
              ("4 overlapping", dict(reps=4, block_s=3.0, interval_s=1.0)))
    la = int((PROTECT_LOOKAHEAD + 4) * 0.01 * sr)
    for mat in ("speech", "singing", "instrument"):
        for stn, kw in states:
            mem, perf, leak, segs, _, prr, _ = live_scene(sr, mat, **kw)
            d = scene_metrics(sr, mem, perf, leak, segs)
            worst = min([d[k][1] for k in ("onset", "cons", "tail") if k in d] + [0.0])
            if stn == "no repetitions":
                e = float(np.max(np.abs(mem[:-la] - (perf + leak)[:-la])))
                check("%s, %s: memory = microphone, sample for sample" % (mat, stn), e < 1e-6,
                      "max diff %.1e (the last %d ms are still in the look-ahead)"
                      % (e, int(1000 * la / sr)))
                continue
            ok = d["active"][0] > -0.5 and worst > -3.0 and d.get("leak", -99) <= -30.0
            check("%s, %s: material kept, leakage held back" % (mat, stn), ok,
                  "material %+.2f dB (worst segment %+.1f), leakage-only %+.1f dB"
                  % (d["active"][0], worst, d.get("leak", 0.0)))

    # 16 v0.6 density compensation: one common gain - the ratios between
    #    the repetitions are untouched; the stack is lowered, R1 alone is not
    xd = 0.1 * rng.standard_normal(int(9 * sr))
    cd0 = dict(structure="loop", range=1.0, reps=6, interval=1.0, crescendo=12.0, normalize=0,
               selection="none", limiter=0, dry_db=-100.0)
    y0, _ = render_array(xd, sr, Config(_A(**dict(cd0, density=0.0))))
    y1, p1 = render_array(xd, sr, Config(_A(**dict(cd0, density=1.0))))
    rr = lambda y, a, b: float(np.sqrt(np.mean(y[int(a * sr):int(b * sr)] ** 2)))  # noqa: E731
    solo = 20 * math.log10(rr(y1, 1.6, 1.9) / rr(y0, 1.6, 1.9))          # R1 alone
    full = 20 * math.log10(rr(y1, 7.6, 8.4) / rr(y0, 7.6, 8.4))          # all six
    lr0 = rr(y0[:, :1], 7.6, 8.4) / rr(y0[:, 1:], 7.6, 8.4)
    lr1 = rr(y1[:, :1], 7.6, 8.4) / rr(y1[:, 1:], 7.6, 8.4)
    check("density: R1 alone untouched, the full stack lowered, ratios kept",
          abs(solo) < 0.05 and -4.5 < full < -2.0 and abs(20 * math.log10(lr1 / lr0)) < 0.01,
          "R1 alone %+.2f dB, six together %+.2f dB, L/R balance change %+.3f dB"
          % (solo, full, 20 * math.log10(lr1 / lr0)))
    ya, _ = render_array(xd, sr, Config(_A(**dict(cd0, density=0.75))), block=300)
    yb, _ = render_array(xd, sr, Config(_A(**dict(cd0, density=0.75))), block=2000)
    check("density: block-size invariant", float(np.max(np.abs(ya - yb))) < 1e-9,
          "max diff %.1e" % float(np.max(np.abs(ya - yb))))

    # 17 v0.6 timing: a cell that is not analysed yet is never cached as silent
    pt = Bolero(sr, Config(_A(structure="loop", range=1.0, reps=1, interval=1.0,
                              selection="rules")), np)
    pt.write(0.3 * np.sin(2 * np.pi * 300 * np.arange(int(1.5 * sr)) / sr))
    r1 = pt.decide(1, 1)                         # cell 1 recorded, not analysed
    cached = (1, 1) in pt.dec
    pt.analyse()
    r2 = pt.decide(1, 1)
    pn = Bolero(sr, Config(_A(structure="loop", range=1.0, reps=1, interval=1.0,
                              selection="none")), np)
    pn.write(0.3 * np.ones(int(0.7 * sr)))
    r3 = pn.decide(1, 0)
    check("timing: an unanalysed cell is not taken as silent",
          r1[1] == "pending" and not cached and r2[1] != "pending" and r3[0] == 1,
          "before analysis %s (cached %d), after %s; no selection: %s"
          % (r1[1], int(cached), r2[1], r3[1]))

    # 18 v0.6 START: a fresh memory with zero clocks, nothing from before
    la_ = _A(structure="loop", range=2.0, reps=2, interval=1.0, sr=sr, gate_mode="adaptive",
             calib_burst=1, simulate="", wait_start=1)
    lv = Live(la_, session=None, console=False)
    pre = lv.live_phase
    lv.proc.write(0.5 * np.ones(sr))             # (as if something had been written)
    lv.in_q.append((np.ones(256), 0.0))
    lv.protect.q.append([np.ones(160), 1.0])
    lv._start_recording()
    check("START: memory, clocks and look-ahead start from zero",
          pre == "calibrating" and lv.live_phase == "recording" and lv.proc.written == 0 and
          lv.proc.rendered == 0 and not lv.in_q and not lv.protect.q and lv.rec_on,
          "phase before %s; written %d, rendered %d" % (pre, lv.proc.written, lv.proc.rendered))

    # ===================== 19-26 v0.7 playback presets =====================
    rows, ppath = praat_preset_table()
    if rows is None:
        print("INFO  Bolero_Delay_Machine.praat not found next to the engine: the preset "
              "table of the front-end was not compared")
    else:
        same = all(rows.get(i + 1) == PRESETS[i][1] for i in range(len(PRESETS)))
        check("presets: the Praat table = the tested table", same,
              "%d presets in %s" % (len(rows), os.path.basename(ppath)))
    # realistic material: synthetic speech, singing and a sustained instrument,
    # 3 s each, one after the other; isolated repetitions (Interval > block)
    mats = []
    for kind in ("speech", "singing", "instrument"):
        m, _ = make_material(kind, sr, ((0.0, 3.0),), seed=5)
        mats.append(m[:3 * sr])
    xm = np.concatenate(mats)
    Lb = len(xm) / float(sr)
    iso = dict(structure="block", range=Lb, reps=6, interval=Lb + 0.5, dry_db=-100.0,
               limiter=1, period=12.0, seed=7)

    def iso_render(row, **over):
        kw = dict(iso, **preset_kw(row))
        kw.update(over)
        return render_array(xm, sr, Config(_A(**kw)))

    def rep_seg(y, k, a=0.05, b=0.05):
        d = int(round((Lb + (k - 1) * (Lb + 0.5)) * sr))
        return y[d + int(a * sr):d + len(xm) - int(b * sr)], xm[int(a * sr):len(xm) - int(b * sr)]

    # 19 Faithful: every isolated repetition = the recording, combined stereo
    yF, pF = iso_render(PRESETS[0][1])
    errs, eds = [], []
    for k in range(1, 7):
        # (the first 0.2 s: the existing 15 ms de-click ramp where a
        # repetition enters from silence - measured separately below)
        seg, ref = rep_seg(yF, k, 0.2)
        v = pF.voices[k - 1]
        errs.append(max(float(np.max(np.abs(seg[:, 0] - v["pl"] * ref))),
                        float(np.max(np.abs(seg[:, 1] - v["pr"] * ref)))))
        eds.append(10 * math.log10(float(np.sum(seg ** 2)) / float(np.sum(ref ** 2))))
    check("Faithful: each repetition at the recorded level",
          max(abs(e) for e in eds) < 0.01 and max(errs) < 1e-5 and pF.limiter.min_gain == 1.0,
          "stereo energy re source %+.4f .. %+.4f dB, max sample error %.1e, limiter idle"
          % (min(eds), max(eds), max(errs)))
    seg, ref = rep_seg(yF, 1, 0.0)
    ent = 20 * math.log10(float(np.sqrt(np.mean(seg[:int(0.03 * sr)] ** 2))) /
                          float(np.sqrt(np.mean(ref[:int(0.03 * sr)] ** 2))))
    print("INFO  Faithful: where a repetition ENTERS from silence the existing 15 ms de-click "
          "ramp applies (first 30 ms %+.1f dB here); after 0.2 s the error is below 1e-5" % ent)
    held = sum(c[1] for c in pF.counts)
    check("Faithful: no cell is omitted", held == 0 and
          all(c[0] == pF.nbc for c in pF.counts),
          "%d cells x 6 repetitions sound, %d held back" % (pF.nbc, held))

    # 20 / 21 designed and measured crescendo (isolated: no density effect)
    for name, row, want in (("Gentle", PRESETS[1][1], 6.0), ("Bolero", PRESETS[2][1], 12.0)):
        y, pp = iso_render(row)
        des = pp.voices[-1]["cres_db"] - pp.voices[0]["cres_db"]
        e1 = float(np.sum(rep_seg(y, 1)[0] ** 2))
        e6 = float(np.sum(rep_seg(y, 6)[0] ** 2))
        r1 = rep_seg(y, 1)[0]
        r1db = 10 * math.log10(float(np.mean(r1[:, 0] ** 2 + r1[:, 1] ** 2)))
        check("%s: R1 -> R6 = %+.0f dB (designed and measured)" % (name, want),
              abs(des - want) < 1e-9 and abs(10 * math.log10(e6 / e1) - want) < 0.05,
              "designed %+.2f, measured %+.2f dB; R1 %.1f dBFS RMS, first %+.0f dB"
              % (des, 10 * math.log10(e6 / e1), r1db, pp.cfg.first_db))
    # Bolero with all six together: density lowers the stack, not R1 alone
    yB0, _ = render_array(xm, sr, Config(_A(**dict(iso, interval=0.5,
                                                   **dict(preset_kw(PRESETS[2][1]), density=0.0)))))
    yB1, pB1 = render_array(xm, sr, Config(_A(**dict(iso, interval=0.5,
                                                     **preset_kw(PRESETS[2][1])))))
    t6 = slice(int((Lb + 2.6) * sr), int((Lb + 2.6 + 4.0) * sr))
    t1 = slice(int((Lb + 0.1) * sr), int((Lb + 0.45) * sr))
    g6 = 10 * math.log10(float(np.sum(yB1[t6] ** 2)) / float(np.sum(yB0[t6] ** 2)))
    g1 = 10 * math.log10(float(np.sum(yB1[t1] ** 2)) / float(np.sum(yB0[t1] ** 2)))
    check("Bolero: six together lowered, R1 alone not; peak <= 0.95",
          g6 < -1.0 and abs(g1) < 0.05 and pB1.peak <= LIMIT_CEILING + 1e-9,
          "density + limiter on the stack %+.2f dB, R1 alone %+.3f dB, peak %.3f"
          % (g6, g1, pB1.peak))

    # 22 Selective Memory: the rules select, the gains stay equal
    yS, pS = iso_render(PRESETS[3][1])
    gains = [v["gain"] for v in pS.voices]
    held = [c[1] for c in pS.counts]
    full = []
    for k in range(1, 7):
        seg, ref = rep_seg(yS, k, 0.0, 0.0)
        v = pS.voices[k - 1]
        for c in range(pS.nbc):
            if pS.dec.get((k, c), (0,))[0] and pS.dec.get((k, c - 1), (0,))[0] and \
                    pS.dec.get((k, c + 1), (0,))[0] and (c + 1) * pS.cellN <= len(ref):
                a, b = c * pS.cellN, (c + 1) * pS.cellN
                full.append(float(np.max(np.abs(seg[a:b, 0] - v["pl"] * ref[a:b]))))
    check("Selective: cells held back, equal unity gains",
          max(gains) == min(gains) == 1.0 and sum(held) > 0 and full and max(full) < 1e-5,
          "held back per repetition " + " ".join(str(h) for h in held) +
          "; passed cells max error %.1e" % (max(full) if full else -1))

    # 23 Undercurrent: the v0.6 decisions, unchanged (fingerprint)
    yU, pU = iso_render(PRESETS[4][1])
    fp = "".join("1" if pU.dec.get((k, c), (0,))[0] else "0"
                 for k in range(1, 7) for c in range(pU.nbc))
    import hashlib
    hU = hashlib.sha1(fp.encode()).hexdigest()[:12]
    check("Undercurrent: decisions as in v0.6 (seed 7)", hU == UNDERCURRENT_FP and
          max(v["gain"] for v in pU.voices) == min(v["gain"] for v in pU.voices) == 1.0,
          "fingerprint %s, %d of %d cells sound" % (hU, fp.count("1"), len(fp)))

    # 24 live = offline for every preset (the live processor, no protection)
    dmax = []
    for name, row in PRESETS:
        kw = dict(iso, interval=1.5, **preset_kw(row))
        # v0.10: live Block now ends its return with Event_release_ms like the
        # offline event renderer (Natural Completion, untrimmed); before, it
        # matched the v0.8 legacy renderer, which cuts the return
        yo, po = render_array(xm, sr, Config(_A(**dict(kw, out_mode="natural"))))
        la_ = _A(**dict(kw, sr=sr, gate_mode="off", calib_burst=0, simulate="", wait_start=0))
        lv = Live(la_, session=None, console=False)
        pl_ = lv.proc
        tot = len(yo) + pl_.margin + pl_.latency
        ys = []
        for i0 in range(0, tot, 1024):
            pl_.write(xm[i0:i0 + 1024] if i0 < len(xm) else np.zeros(0))
            ys.append(pl_.render(1024))
        yl = np.concatenate(ys)[pl_.margin + pl_.latency:][:len(yo)]
        dmax.append(float(np.max(np.abs(yl - yo))))
    check("live = offline (Natural Completion), all five presets", max(dmax) < 1e-9,
          "max difference " + " ".join("%.0e" % d for d in dmax))

    # 25 explicit overrides win over the preset values
    yO, pO = iso_render(PRESETS[0][1], crescendo=9.0)
    dO = pO.voices[-1]["cres_db"] - pO.voices[0]["cres_db"]
    yO2, pO2 = iso_render(PRESETS[2][1], density=0.0, selection="rules")
    check("overrides: crescendo 9 on Faithful, rules + no density on Bolero",
          abs(dO - 9.0) < 1e-9 and abs(pO.voices[-1]["cres_db"]) < 1e-9 and
          pO2.cfg.density == 0.0 and pO2.dens_min == 1.0 and sum(c[1] for c in pO2.counts) > 0,
          "Faithful+9: R1 %+.1f .. R6 %+.1f dB; Bolero: density %.2f, %d cells held back"
          % (pO.voices[0]["cres_db"], pO.voices[-1]["cres_db"], pO2.cfg.density,
             sum(c[1] for c in pO2.counts)))

    # 26 nothing before START reaches the memory (READY: level checks)
    la2 = _A(structure="loop", range=2.0, reps=2, interval=1.0, sr=sr, gate_mode="adaptive",
             calib_burst=1, simulate="", wait_start=1, **preset_kw(PRESETS[0][1]))
    lv2 = Live(la2, session=None, console=False)
    lv2.cal, lv2.live_phase = "done", "armed"
    tt = np.arange(4 * 256)
    for j in range(4):
        lv2.in_q.append((0.3 * np.sin(2 * np.pi * 1000 * tt[j * 256:(j + 1) * 256] / sr), j * 0.016))
    lv2._protect_step()
    w_ready = lv2.proc.written
    lv2._start_recording()
    post = 0.3 * np.sin(2 * np.pi * 300 * np.arange(40 * 256) / sr)
    for j in range(40):
        lv2.in_q.append((post[j * 256:(j + 1) * 256], 1.0 + j * 0.016))
    lv2._protect_step()
    mem2 = lv2.proc.read(np.arange(lv2.proc.written, dtype=np.float64))
    e2 = float(np.max(np.abs(mem2 - post[:len(mem2)]))) if len(mem2) else 1.0
    check("READY -> START: nothing before START, then the input exactly",
          w_ready == 0 and len(mem2) > 0 and e2 < 1e-6,
          "written while READY %d; after START %d samples, max error %.1e"
          % (w_ready, len(mem2), e2))

    _tests_v08(np, sr, check)

    print("%d / %d passed" % (sum(res), len(res)))
    return 0 if all(res) else 1


def _tests_v08(np, sr, check):
    """v0.8 self-tests: recording, Forgetting, Temporal Convergence,
    Responsive Memory, discrete routing.  Realistic synthetic material
    (speech, singing, a sustained instrument)."""
    import tempfile
    import shutil
    import soundfile as sf
    mats = []
    for kind in ("speech", "singing", "instrument"):
        m, _ = make_material(kind, sr, ((0.0, 4.0),), seed=21)
        mats.append(m[:4 * sr])
    xm = np.concatenate(mats)                                  # 12 s
    faithful = preset_kw(PRESETS[0][1])
    tmp = tempfile.mkdtemp(prefix="bolero_v08_test_")
    try:
        _tests_v08_record(np, sr, check, xm, faithful, tmp, sf)
        _tests_v08_forget(np, sr, check, xm, faithful)
        _tests_v08_temporal(np, sr, check, xm, faithful)
        _tests_v08_responsive(np, sr, check, xm, faithful)
        _tests_v08_routing(np, sr, check, xm, faithful, tmp)
        _tests_v081(np, sr, check, xm, faithful, tmp, sf)
        _tests_v09(np, sr, check, xm, faithful, tmp, sf)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def _sim_live(sr, x, tmp, name, **kw):
    """a real Live session (Live.run) with the file as the microphone, fast"""
    import soundfile as sf
    wav = os.path.join(tmp, name + "_in.wav")
    sf.write(wav, x.astype("float32"), sr, subtype="FLOAT")
    a = dict(sr=sr, gate_mode="off", calib_burst=0, wait_start=1, simulate=wav, sim_keep=1,
             sim_speed=200.0, sim_seconds=0.0, sim_out="", session_minutes=0.0, heartbeat=0,
             device="default", output_device="default", limiter=1, dry_db=-100.0)
    a.update(kw)
    lv = Live(_A(**a), session=None, console=False)
    rc = lv.run()
    return lv, rc


def _tests_v08_record(np, sr, check, xm, faithful, tmp, sf):
    # A1 Off: no recorder object, no file
    d_off = os.path.join(tmp, "save_off")
    lv, rc = _sim_live(sr, xm, tmp, "off", structure="block", range=4.0, reps=3, interval=4.5,
                       save_mode="off", save_dir=d_off, **faithful)
    check("save Off: no recorder, no files", lv.rec is None and not os.path.exists(d_off) and rc == 0,
          "%s, folder created: %d" % (lv.message, int(os.path.exists(d_off))))
    # A2-A6 Stereo Mix + Separate Repetitions, Block structure (ends by itself)
    d_on = os.path.join(tmp, "save_both")
    lv, rc = _sim_live(sr, xm, tmp, "both", structure="block", range=4.0, reps=3, interval=4.5,
                       save_mode="both", save_dir=d_on, **faithful)
    rec = lv.rec
    files = {f["kind"]: f for f in rec.files} if rec else {}
    ok_files = set(files) == {"Mix", "Repetitions"} and all(f["ok"] for f in files.values())
    parts = [x for x in os.listdir(d_on) if x.endswith(".part")] if os.path.isdir(d_on) else ["?"]
    check("save: Block completion finalises both files",
          ok_files and not parts and "complete" in lv.message,
          "%s; files %s" % (lv.message, ", ".join(os.path.basename(f["path"])
                                                   for f in files.values())))
    if not ok_files:
        return
    mix, _ = sf.read(files["Mix"]["path"], dtype="float64", always_2d=True)
    stems, _ = sf.read(files["Repetitions"]["path"], dtype="float64", always_2d=True)
    sent = np.concatenate(lv.sim_out)
    n = min(len(mix), len(sent))
    e_mix = float(np.max(np.abs(mix[:n] - sent[:n].astype(np.float32))))
    check("save: the mix file = the engine's output, sample for sample",
          len(mix) == len(sent) and e_mix == 0.0,
          "%d frames written, %d sent; max difference %.1e" % (len(mix), len(sent), e_mix))
    # each stem: repetition k, unpanned, on the mix timeline: stem k at t =
    # the recording at t - latency - D_k (Faithful: unity gain)
    lat = lv.proc.latency
    errs = []
    for k in range(1, 4):
        D = lv.proc.voices[k - 1]["D"]
        a0 = lat + D + int(0.2 * sr)
        b0 = lat + D + 4 * sr - int(0.05 * sr)
        ref = xm[a0 - lat - D:b0 - lat - D]
        errs.append(float(np.max(np.abs(stems[a0:b0, k - 1] - ref))))
    pl = np.array([v["pl"] for v in lv.proc.voices])
    nn = min(len(mix), len(stems))
    e_sum = float(np.max(np.abs(mix[:nn, 0] - stems[:nn] @ pl)))
    pre = float(np.max(np.abs(stems[:lat + lv.proc.voices[0]["D"]])))
    check("save: 3 ordered stems on the session timeline",
          stems.shape[1] == 3 and max(errs) < 1e-6 and e_sum < 1e-6 and pre == 0.0,
          "channels %d; stem k = recording delayed by latency + D_k (max error %.1e); "
          "mix L = sum of panned stems (%.1e, limiter idle)" % (stems.shape[1], max(errs), e_sum))
    # A4 nothing before START: calibration sound and READY never reach a file
    d_cal = os.path.join(tmp, "save_cal")
    lv2 = Live(_A(sr=sr, structure="loop", range=2.0, reps=2, interval=1.0, gate_mode="adaptive",
                  calib_burst=1, simulate="", wait_start=1, save_mode="mix", save_dir=d_cal,
                  limiter=1, **faithful), session=None, console=False)
    out = np.zeros((1024, 2), dtype=np.float32)
    lv2.cal, lv2.burst, lv2.burst_pos = "playing", np.ones((3000, 2)) * 0.5, 0
    for _ in range(4):
        lv2._out_cb(out, 1024, None, None)                  # calibration sound
    lv2.cal, lv2.live_phase = "done", "armed"
    for _ in range(4):
        lv2._out_cb(out, 1024, None, None)                  # READY
    before = lv2.rec
    lv2._start_recording()
    lv2.proc.write(0.2 * np.ones(3 * sr))
    for _ in range(10):
        lv2._out_cb(out, 1024, None, None)
    lv2.rec.close()
    f2 = lv2.rec.files[0]
    y2, _ = sf.read(f2["path"], dtype="float64", always_2d=True)
    check("save: calibration and READY never recorded",
          before is None and len(y2) == 10 * 1024 and float(np.max(np.abs(y2))) < 1e-9 + 1.0,
          "recorder before START: %s; file frames %d = the 10 blocks after START"
          % ("none" if before is None else "OPEN", len(y2)))
    # A7 exports live outside the session: removing the session keeps them,
    # a save folder inside the session is refused
    sess = os.path.join(tmp, "AudioTools_BD_x")
    os.makedirs(sess)
    lv3 = Live(_A(sr=sr, structure="loop", range=2.0, reps=2, interval=1.0, gate_mode="off",
                  calib_burst=0, simulate="", wait_start=1, save_mode="mix",
                  save_dir=os.path.join(sess, "rec"), **faithful), session=sess, console=False)
    remove_tree(sess)
    check("save: exports survive the session cleanup; inside the session refused",
          os.path.exists(files["Mix"]["path"]) and "outside the session" in lv3.cfg_error,
          lv3.cfg_error[:60])
    # A8 disk failure: reported, audio side never raises, file marked INCOMPLETE
    d_err = os.path.join(tmp, "save_err")
    rec = Recorder(sr, "mix", d_err, 2, 3)
    calls = [0]
    orig = rec._write

    def bad(kind, ch, data):
        calls[0] += 1
        if calls[0] > 5:
            raise OSError("No space left on device (simulated)")
        orig(kind, ch, data)
    rec._write = bad
    raised = False
    try:
        for _ in range(40):
            rec.push(np.zeros((1024, 2)), None)
            time.sleep(0.001)
    except Exception:                                        # noqa: BLE001
        raised = True
    rec.close()
    fl = rec.files[0] if rec.files else {}
    check("save: disk failure reported, playback side unaffected",
          not raised and "No space" in rec.error and fl.get("path", "").endswith("_INCOMPLETE.wav")
          and not fl.get("ok", True),
          "error '%s'; file %s" % (rec.error[:40], os.path.basename(fl.get("path", "-"))))
    # A9 a writer that falls behind: the queue stays bounded, lost blocks are
    # written as silence (timeline kept) and reported
    d_slow = os.path.join(tmp, "save_slow")
    rec = Recorder(sr, "both", d_slow, 2, 4, queue_s=0.5)
    orig = rec._write

    def slow(kind, ch, data):
        time.sleep(0.004)
        orig(kind, ch, data)
    rec._write = slow
    pushed = 0
    for i in range(300):
        rec.push(np.full((256, 2), 0.1), np.full((256, 4), 0.1))
        pushed += 256
    qmax = rec.q.maxsize
    rec.close()
    fm = [f for f in rec.files if f["kind"] == "Mix"][0]
    check("save: bounded queue; a slow disk loses blocks, never the timeline",
          rec.q_max <= qmax and rec.dropped > 0 and fm["frames"] == pushed,
          "queue max %d of %d, dropped %d samples, file %d = pushed %d frames"
          % (rec.q_max, qmax, rec.dropped, fm["frames"], pushed))
    # never overwrite: a second recorder in the same second gets a new name
    r1 = Recorder(sr, "mix", d_slow, 2, 2)
    r2 = Recorder(sr, "mix", d_slow, 2, 2)
    r1.push(np.zeros((64, 2)), None)
    r2.push(np.zeros((64, 2)), None)
    r1.close()
    r2.close()
    check("save: an existing recording is never overwritten",
          r1.base != r2.base and os.path.exists(r1.files[0]["path"]) and
          os.path.exists(r2.files[0]["path"]),
          "%s / %s" % (r1.base, r2.base))


# ============================================================
# v0.9 self-tests: quantization, duration-aware offline rendering
# ============================================================
def _v09cfg(**kw):
    d = dict(structure="loop", range=6.0, reps=6, interval=2.3, selection="none", normalize=0,
             crescendo=0.0, density=0.0, dry_db=-100.0, out_mode="natural",
             process_timing="absolute", trim_lead=1, trim_trail=1, seed=11, limiter=1)
    d.update(kw)
    c = Config(_A(**d))
    return c


def _same_samples(np, sr, p, x, ev):
    """each return = its block, original samples and speed (its own stem,
    away from where another return of the same repetition overlaps)"""
    errs = []
    for e in ev:
        k, o, L = e["k"], e["onset"], p._blen(e["b"])
        a0, b0 = o + int(0.2 * sr), o + L - int(0.02 * sr)
        for q in ev:
            if q is not e and q["k"] == k and q["onset"] < b0 and q["end"] > a0:
                if q["onset"] < o:
                    a0 = max(a0, q["end"] + int(0.02 * sr))
                else:
                    b0 = min(b0, q["onset"] - int(0.02 * sr))
        if b0 - a0 >= int(0.5 * sr):
            src = x[e["b"] * p.blockN + (a0 - o):e["b"] * p.blockN + (b0 - o)]
            errs.append(float(np.max(np.abs(p.stems_all[a0:b0, k - 1] - src))))
    return errs


def _tests_v09(np, sr, check, xm, faithful, tmp, sf):
    _tests_v09_quant(np, sr, check, xm)
    _tests_v09_duration(np, sr, check, tmp, sf)
    _tests_v09_artic(np, sr, check, xm)
    _tests_v10(np, sr, check, tmp, sf)


# ======================= v0.10 self-tests =======================
def _cd_kw(**kw):
    d = dict(structure="delay", range=6.0, reps=4, interval=1.0, selection="none", normalize=0,
             crescendo=0.0, density=0.0, dry_db=-100.0, out_mode="natural", limiter=0,
             process_timing="absolute", trim_lead=0, trim_trail=0, seed=11,
             cd_arch="independent", delay_dist="custom", delay_list="1.5,0.5,2.75,1.0")
    d.update(kw)
    return d


def _cd_cfg(**kw):
    return Config(_A(**_cd_kw(**kw)))


def _tests_v10(np, sr, check, tmp, sf):
    """v0.10 Continuous Process Counterpoint"""
    rng = np.random.default_rng(5)
    n = int(6.0 * sr)
    xs = rng.standard_normal(n) * 0.2 * (0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * np.arange(n) / sr))
    S = 0.5                                      # (settled gate: skip the first 0.5 s of a layer)

    def shifted(D_s, m):
        Dn = int(round(D_s * sr))
        y = np.zeros(m)
        y[Dn:Dn + n] = xs[:max(0, min(n, m - Dn))]
        return y, Dn

    # T1 distributions: the documented rules, exactly
    c = lambda **k: _cd_cfg(**k).delays
    ok = (c(delay_dist="equal", interval=2.5) == [2.5, 5.0, 7.5, 10.0] and
          c(delay_dist="geometric", delay_base=3.0, delay_ratio=2.0) == [3.0, 6.0, 12.0, 24.0] and
          c(delay_dist="fibonacci", delay_base=10.0, reps=5) == [10.0, 20.0, 30.0, 50.0, 80.0] and
          c(delay_dist="expanding", delay_base=10.0, delay_gap=15.0, delay_gap_step=5.0, reps=5)
          == [10.0, 25.0, 45.0, 70.0, 100.0] and
          c(delay_dist="contracting", delay_base=20.0, delay_gap=40.0, delay_gap_step=10.0,
            reps=5) == [20.0, 60.0, 90.0, 110.0, 120.0])
    check("v0.10 delay distributions: Equal, Geometric, Fibonacci, Expanding, Contracting", ok,
          "fib 10,20,30,50,80; expanding 10,25,45,70,100; contracting 20,60,90,110,120")
    # T2 custom: order kept (non-monotonic), exact count; random: seeded, unsorted, once
    d1 = c(delay_list="3,1,2,0.5")
    r1, r2 = c(delay_dist="random", seed=4), c(delay_dist="random", seed=4)
    r3 = c(delay_dist="random", seed=5)
    bad = [_cd_cfg(delay_list="3,1,2").errors(), _cd_cfg(delay_list="3,1,x,2").errors(),
           _cd_cfg(delay_list="3,1,0.2,2").errors(),
           _cd_cfg(delay_dist="contracting", delay_base=5, delay_gap=10, delay_gap_step=6).errors()]
    check("v0.10 custom order kept, seeded random reproducible, invalid lists refused",
          d1 == [3.0, 1.0, 2.0, 0.5] and r1 == r2 and r1 != r3 and
          all(5.0 <= v <= 120.0 for v in r1) and all(len(b) == 1 for b in bad),
          "random seed 4: %s | %s" % (",".join("%.2f" % v for v in r1), bad[3][0][:50]))
    # T3 source integrity: every layer = the source shifted by D_k, nothing else
    y, p = render_array(xs, sr, _cd_cfg(), stems=True)
    worst, onsets = 0.0, []
    for k, D in enumerate([1.5, 0.5, 2.75, 1.0], 1):
        ref, Dn = shifted(D, len(p.stems_all))
        a = Dn + int(S * sr)
        worst = max(worst, float(np.max(np.abs(p.stems_all[a:, k - 1] - ref[a:]))))
        onsets.append(int(np.argmax(np.abs(p.stems_all[:, k - 1]) > 0)) == Dn)
        worst = max(worst, float(np.max(np.abs(p.stems_all[:Dn, k - 1]))))
    check("v0.10 Independent Delays: layer k = x(t - D_k), non-monotonic order, exact onsets",
          worst < 1e-6 and all(onsets) and len(y) == n + int(round(2.75 * sr)),
          "max error %.1e; output = T + Dmax = %.2f s" % (worst, len(y) / float(sr)))
    # T4 memory: never shortened, allocated for the longest delay, refused above the limit
    big = _cd_cfg(reps=2, delay_list="2.0,700.0")
    pb = Bolero(sr, big, np)
    huge = _cd_cfg(reps=2, delay_list="2.0,40000.0")
    _, mb, merr = memory_report(huge, 44100)
    lv = Live(_A(**dict(_cd_kw(reps=2, delay_list="2.0,40000.0"), sr=44100, gate_mode="off",
                        calib_burst=0, simulate="", wait_start=0)), session=None, console=False)
    check("v0.10 memory follows the delays (700 s allocated, 40000 s refused before allocation)",
          pb.voices[1]["D"] == 700 * sr and pb.N >= 700 * sr and big.delays == [2.0, 700.0] and
          bool(merr) and "not shortened" in merr and "not shortened" in lv.cfg_error and
          lv.proc.N < 10 * 44100,
          "700 s -> ring %.0f s; 40000 s at 44.1 kHz = %.0f MB refused" % (pb.N / sr, mb))
    # T5 unsupported combinations refused with a reason (never silently changed)
    e1 = _cd_cfg(process="forgetting").errors()
    e2 = _cd_cfg(selection="rules").errors()
    e3 = _cd_cfg(cd_arch="counterpoint", quant="shared").errors()
    e4 = _cd_cfg(dyn_mode="shared").errors()
    e5 = Config(_A(structure="loop", cd_arch="independent")).errors()
    check("v0.10 unsupported combinations refused (process / selection / quantization)",
          all(len(e) >= 1 for e in (e1, e2, e3, e4, e5)) and "Standard process" in e1[0] and
          "No selection" in e2[0] and "Continuous delay only" in e5[0],
          e1[0][:70] + "...")
    # T6 dynamics: stem / shifted source = 10^(dyn_db / 20); read position unaffected
    kd = dict(cd_arch="counterpoint", formal_ref="absolute", dyn_mode="custom",
              dyn_shapes="crescendo,decrescendo,arch,double_arch",
              dyn_starts="-30,0,-24,-20", dyn_targets="0,-30,0,-2",
              dyn_t0s="1,0.5,2,1", dyn_durs="4,3,4,5", dyn_peaks="50,50,30,50")
    cfg = _cd_cfg(**kd)
    y, p = render_array(xs, sr, cfg, stems=True)
    tf = np.arange(len(p.stems_all)) / float(sr)
    worst = 0.0
    for k, D in enumerate(cfg.delays, 1):
        dd = cfg.layers[k - 1]["dyn"]
        G = 10 ** (dyn_db(dd["shape"], dd["start_db"], dd["target_db"], tf, dd["t0"], dd["dur"],
                          dd["peak"]) / 20.0)
        ref, Dn = shifted(D, len(tf))
        a = Dn + int(S * sr)
        worst = max(worst, float(np.max(np.abs(p.stems_all[a:, k - 1] - ref[a:] * G[a:]))))
    pk = dyn_db("arch", -24, 0, np.array([2.0 + 0.3 * 4]), 2.0, 4.0, 0.3)[0]
    hold = dyn_db("crescendo", -30, 0, np.array([0.0, 99.0]), 1.0, 4.0, 0.5)
    mid = dyn_db("crescendo", -30, 0, np.array([3.0]), 1.0, 4.0, 0.5)[0]
    check("v0.10 dynamic trajectories: gain applied over formal time, holds its end values",
          worst < 1e-6 and abs(pk) < 1e-9 and list(hold) == [-30.0, 0.0] and abs(mid + 15) < 1e-9,
          "max error %.1e; arch peak at 30 %% = %.2f dB; crescendo mid = %.1f dB" % (worst, pk, mid))
    # T7 competing: group B mirrors the shape
    cc = _cd_cfg(cd_arch="counterpoint", formal_ref="absolute", dyn_mode="competing",
                 dyn_shape="crescendo", dyn_start_db=0.0, dyn_target_db=-30.0)
    prepare_formal(cc, sr, source_s=6.0)
    check("v0.10 competing dynamics: groups A / B opposed (crescendo vs decrescendo)",
          [L["dyn"]["shape"] for L in cc.layers] ==
          ["crescendo", "decrescendo", "crescendo", "decrescendo"], "A,B,A,B")
    # T8 spatial: equal power, the path, stems before panning; discrete unaffected
    ks = dict(cd_arch="counterpoint", formal_ref="absolute", sp_mode="custom",
              sp_shapes="linear,smooth,arch,inverse_arch", sp_starts="-1,1,-0.5,0.5",
              sp_targets="1,-1,0.5,-0.5", sp_t0s="0,1,1,2", sp_durs="6,4,5,3")
    cfg = _cd_cfg(**ks)
    y, p = render_array(xs, sr, cfg, stems=True)
    m = min(len(y), len(p.stems_all))
    ssum = np.sum(p.stems_all[:m], axis=1)
    # (one layer at a time is not isolated here: check power per layer separately)
    errp = 0.0
    for k in range(1, 5):
        c1 = _cd_cfg(**dict(ks, delay_list="1.5,0.5,2.75,1.0"))
        prepare_formal(c1, sr, source_s=6.0)
        L = c1.layers[k - 1]["sp"]
        pan = pan_pos(L["shape"], L["start"], L["target"], np.arange(m) / float(sr), L["t0"],
                      L["dur"])
        ang = (pan + 1.0) * np.pi / 4.0
        errp = max(errp, float(np.max(np.abs((np.cos(ang) ** 2 + np.sin(ang) ** 2) - 1.0))))
    Lr = sum(np.cos((pan_pos(c1.layers[k]["sp"]["shape"], c1.layers[k]["sp"]["start"],
                             c1.layers[k]["sp"]["target"], np.arange(m) / float(sr),
                             c1.layers[k]["sp"]["t0"], c1.layers[k]["sp"]["dur"]) + 1) * np.pi / 4)
             * p.stems_all[:m, k] for k in range(4))
    errL = float(np.max(np.abs(y[:m, 0] - Lr)))
    yd, pd_ = render_array(xs, sr, _cd_cfg(routing="discrete", **ks), stems=True)
    errd = float(np.max(np.abs(yd[:len(pd_.stems_all)] - pd_.stems_all[:len(yd)])))
    ends = pan_pos("arch", -0.5, 0.5, np.array([0.0, 3.5, 9.0]), 1.0, 5.0)
    check("v0.10 spatial paths: equal power, stems before panning, discrete = one channel per layer",
          errp < 1e-12 and errL < 1e-9 and errd < 1e-12 and
          abs(ends[0] + 0.5) < 1e-12 and abs(ends[1] - 0.5) < 1e-12 and abs(ends[2] + 0.5) < 1e-12,
          "L channel = sum cos(theta) x stem: %.1e; discrete: %.1e" % (errL, errd))
    # T9 lifecycle: silence before entry, raised-cosine fades, no restart, never before D
    kl = dict(cd_arch="counterpoint", formal_ref="absolute", life_mode="custom",
              life_entry="0.2,2.0,3.0,-1", life_entry_fade="0.5,1.0,0.25,0.5",
              life_exit="4.0,5.0,-1,3.0", life_exit_fade="0.5,1.5,0.5,0.75")
    cfg = _cd_cfg(**kl)
    y, p = render_array(xs, sr, cfg, stems=True)
    tf = np.arange(len(p.stems_all)) / float(sr)
    worst, before = 0.0, 0.0
    for k, D in enumerate(cfg.delays, 1):
        Lf = cfg.layers[k - 1]["life"]
        lg = life_gain(Lf, tf) if Lf else np.ones(len(tf))
        ref, Dn = shifted(D, len(tf))
        a = Dn + int(S * sr)
        worst = max(worst, float(np.max(np.abs(p.stems_all[a:, k - 1] - ref[a:] * lg[a:]))))
        before = max(before, float(np.max(np.abs(p.stems_all[:Dn, k - 1]))))
    # layer 1 enters at 0.2 s (before D = 1.5 s): nothing before D; layer 2 exits at 5 s:
    # silent afterwards although its stream continues - and its read position never restarts
    after = float(np.max(np.abs(p.stems_all[int(6.5 * sr):, 1])))
    e_bad = _cd_cfg(**dict(kl, life_entry="0,3,0,0", life_entry_fade="1,3,1,1",
                           life_exit="5,4,5,5")).errors() or \
        cd_offline_errors(_cd_cfg(**dict(kl, life_entry="0,3,0,0", life_entry_fade="1,3,1,1",
                                         life_exit="5,4,5,5")), sr, n)
    check("v0.10 lifecycle: envelopes exact, silent layers keep advancing, nothing before D",
          worst < 1e-6 and before == 0.0 and after == 0.0 and len(e_bad) >= 1 and
          "complete before the exit" in e_bad[0],
          "max error %.1e; before availability %.1e; overlap refused" % (worst, before))
    # T10 formal references
    cf = _cd_cfg(cd_arch="counterpoint", delay_list="17,43,71,113", dyn_mode="shared")
    e_ok = prepare_formal(cf, sr, source_s=60.0)
    F = cf.formal
    ok_mem = not e_ok and abs(F["origin"] - 17.0) < 1e-9 and abs(F["length"] - (60 + 113 - 17)) < 1e-9
    cf2 = _cd_cfg(cd_arch="counterpoint", delay_list="17,43,71,113", formal_ref="output")
    prepare_formal(cf2, sr, source_s=60.0)
    l1 = prepare_formal(_cd_cfg(cd_arch="counterpoint", formal_ref="source"), sr, live=True)
    l2 = prepare_formal(_cd_cfg(cd_arch="counterpoint", formal_ref="session"), sr, live=True)
    l3 = prepare_formal(_cd_cfg(cd_arch="counterpoint", formal_ref="session", session_minutes=20),
                        sr, live=True)
    l4 = prepare_formal(_cd_cfg(cd_arch="counterpoint", formal_ref="memory", live_source_s=300),
                        sr, live=True)
    check("v0.10 formal clock: Memory Span, Planned Output; live Source refused, Session explicit",
          ok_mem and abs(cf2.formal["length"] - 173.0) < 1e-9 and l1 and "not available live" in l1[0]
          and l2 and not l3 and not l4,
          "memory span 17 .. 173 s; live: " + l1[0][:44] + "...")
    # T11 offline: no scaling for Match / Fit (conflict reported), Natural = T + Dmax
    ff = os.path.join(tmp, "v10src.wav")
    sf.write(ff, xs.astype("float32"), sr, subtype="FLOAT")
    common = ["--input", ff, "--structure", "delay", "--reps", "4", "--selection", "none",
              "--normalize", "0", "--crescendo", "0", "--density", "0", "--dry-db", "-100",
              "--cd-arch", "independent", "--delay-dist", "custom", "--delay-list", "1.5,0.5,2.75,1"]
    rc_m = main(["render", "--output", os.path.join(tmp, "v10m.wav"), "--summary",
                 os.path.join(tmp, "v10m.txt"), "--out-mode", "match"] + common)
    sm = read_kv(os.path.join(tmp, "v10m.txt"))
    rc_n = main(["render", "--output", os.path.join(tmp, "v10n.wav"), "--summary",
                 os.path.join(tmp, "v10n.txt"), "--trim-lead", "0", "--trim-trail", "0",
                 "--limiter", "0"] + common)
    yn, _ = sf.read(os.path.join(tmp, "v10n.wav"), always_2d=True)
    check("v0.10 offline: Match Source does not scale the delays (conflict), Natural = T + Dmax",
          rc_m == 3 and sm.get("duration_conflict") == "1" and rc_n == 0 and
          len(yn) == n + int(round(2.75 * sr)) and
          read_kv(os.path.join(tmp, "v10n.txt")).get("cd_delays_req") == "1.500,0.500,2.750,1.000",
          (sm.get("error", "")[:70] + "..."))
    # T12 offline: result and stems share the timeline and the trim boundaries
    sd = os.path.join(tmp, "v10save")
    os.makedirs(sd, exist_ok=True)
    rc_s = main(["render", "--output", os.path.join(tmp, "v10s.wav"), "--summary",
                 os.path.join(tmp, "v10s.txt"), "--save-mode", "both", "--save-dir", sd,
                 "--life-mode", "custom", "--life-entry", "2,1.8,3.2,2.6",
                 "--life-exit", "6,4.5,7,5", "--life-entry-fade", "0.4,0.4,0.4,0.4",
                 "--life-exit-fade", "0.5,0.5,0.5,0.5", "--formal-ref", "absolute"] +
                [w if w != "independent" else "counterpoint" for w in common])
    ss_ = read_kv(os.path.join(tmp, "v10s.txt"))
    fm = [f for f in os.listdir(sd) if f.endswith(".wav")]
    yr, _ = sf.read(os.path.join(tmp, "v10s.wav"), always_2d=True)
    lens = sorted(set(sf.info(os.path.join(sd, f)).frames for f in fm))
    check("v0.10 offline: result, mix and stems trimmed identically (lifecycle-aware bounds)",
          rc_s == 0 and lens == [len(yr)] and len(fm) >= 2 and
          abs(float(ss_.get("trim_leading_s", -1)) - 1.8) < 1e-3,
          "%d files, %d samples each; lead trimmed %s s" % (len(fm), len(yr),
                                                           ss_.get("trim_leading_s")))
    # T13 live = offline (Process Counterpoint, absolute formal clock, delay structure)
    kall = dict(cd_arch="counterpoint", formal_ref="absolute", dyn_mode="shared",
                dyn_shape="arch", dyn_start_db=-20, dyn_target_db=0, dyn_t0=0.5, dyn_dur=6,
                sp_mode="opposing", sp_t0=0, sp_dur=8, life_mode="both", life_in_first=0.5,
                life_in_step=0.6, life_in_fade=0.4, life_out_first=5, life_out_step=0.5,
                life_out_fade=0.6, limiter=1)
    yo, _ = render_array(xs, sr, _cd_cfg(**kall))
    lv = Live(_A(**dict(_cd_kw(**kall), sr=sr, gate_mode="off", calib_burst=0, simulate="",
                        wait_start=0)), session=None, console=False)
    pl_ = lv.proc
    ys = []
    for i0 in range(0, len(yo) + pl_.latency, 1024):
        pl_.write(xs[i0:i0 + 1024] if i0 < len(xs) else np.zeros(1024))
        ys.append(pl_.render(1024))
    yl = np.concatenate(ys)[pl_.latency:][:len(yo)]
    dl = float(np.max(np.abs(yl - yo)))
    check("v0.10 live = offline (Process Counterpoint), with the lane status", not lv.cfg_error and
          dl < 1e-9, "max difference %.1e" % dl)
    # T14 block-size independence
    y1, _ = render_array(xs, sr, _cd_cfg(**kall), block=512)
    y2, _ = render_array(xs, sr, _cd_cfg(**kall), block=2048)
    check("v0.10 counterpoint: block-size independent (512 / 2048)",
          len(y1) == len(y2) and float(np.max(np.abs(y1 - y2))) < 1e-12)
    # T15 backward compatibility: Classic = D_k = k x Interval exactly as before
    c0 = Config(_A(structure="delay", interval=1.6, reps=4, range=7.0))
    pc = Bolero(sr, c0, np)
    check("v0.10 Classic: D_k = k x Interval (sufficient memory: unchanged)",
          [v["D"] for v in pc.voices] == [int(round(k * 1.6 * sr)) for k in range(1, 5)] and
          not pc.cp, "D = %s samples" % [v["D"] for v in pc.voices])
    # T16 the six Continuous Process Counterpoint presets are valid
    bad = []
    for name, kw in CP_PRESETS:
        cq = Config(_A(**dict(dict(structure="delay", selection="none", normalize=0,
                                   crescendo=0.0, density=0.0, out_mode="natural"), **kw)))
        er = cq.errors() or cd_offline_errors(cq, sr, int(240 * sr))
        if er:
            bad.append(name + ": " + er[0])
    check("v0.10 the six Continuous Process Counterpoint presets are valid", not bad,
          "; ".join(bad)[:90] if bad else "6 presets, 4 min source: all accepted")
    # T17 the Praat front-end defines the same six presets (delays and lists)
    _, ppath = praat_preset_table()
    if ppath:
        import re
        txt = open(ppath, encoding="utf-8", errors="replace").read()
        mism = []
        norm = lambda v: ",".join(w.strip() for w in str(v).split(",") if w.strip() != "")
        for name, kw in CP_PRESETS:
            i = txt.find('compositionName$ = "%s"' % name)
            seg = txt[i:txt.find("elsif", i + 1) if txt.find("elsif", i + 1) > 0 else i + 3000]
            if i < 0:
                mism.append(name + ": missing")
                continue
            seg = seg.split("        else\n")[0]
            for key, var in (("delay_list", "cp_custom_delays_s$"), ("life_entry", "cp_entry_times$"),
                             ("life_exit", "cp_exit_times$"), ("sp_starts", "cp_start_positions$"),
                             ("sp_targets", "cp_target_positions$")):
                m = re.search(re.escape(var) + r' = "([^"]*)"', seg)
                if key in kw and (m is None or norm(m.group(1)) != norm(kw[key])):
                    mism.append("%s: %s" % (name, key))
        check("v0.10 Praat presets = engine mirror (delays, entries, exits, positions)", not mism,
              ("; ".join(mism) if mism else "6 presets agree") + " (" + os.path.basename(ppath) + ")")


def _tests_v09_artic(np, sr, check, xm):
    """v0.9 temporal articulation: Event_release_ms / Cell_release_ms"""
    x = np.concatenate([xm] * 3)                                 # 36 s
    w_of = lambda r, R: np.where(r <= R, 0.5 - 0.5 * np.cos(np.pi * r / float(R + 1)), 1.0)
    # E1 event release: only the last R of a CUT return changes, by the fade
    kt = dict(process="temporal", trajectory="converge", target=0.9, transition=24.0,
              quant="independent", grid=0.47, grid_ratio=1.3, q_start=80.0)
    y0, p0 = render_array(x, sr, _v09cfg(**kt), stems=True)
    y1, p1 = render_array(x, sr, _v09cfg(event_release_ms=150.0, **kt), stems=True)
    R = int(round(0.150 * sr))
    mask = np.zeros(p0.stems_all.shape, dtype=bool)
    worst = 0.0
    for e in p1.ev_dicts:
        if e.get("cut"):
            a, b = max(e["onset"], e["end"] - R), min(e["end"], len(mask))
            mask[a:b, e["k"] - 1] = True
            r = e["end"] - np.arange(a, b)
            ref = p0.stems_all[a:b, e["k"] - 1] * w_of(r, R) / np.where(
                w_of(r, p0.edgeN) > 0, w_of(r, p0.edgeN), 1.0)
            # (only one return of this repetition sounding here: no overlap)
            if not any(q is not e and q["k"] == e["k"] and q["onset"] < b and q["end"] > a
                       for q in p1.ev_dicts):
                worst = max(worst, float(np.max(np.abs(p1.stems_all[a:b, e["k"] - 1] - ref))))
    same = float(np.max(np.abs(np.where(mask, 0.0, p1.stems_all - p0.stems_all))))
    ncut = sum(1 for e in p1.ev_dicts if e.get("cut"))
    check("Event_release 150 ms: only the end of a cut return changes, by the fade",
          same == 0.0 and worst < 1e-9 and ncut > 0,
          "%d cut returns faded over 150 ms; everything else identical; seamless joins untouched"
          % ncut)
    # E2 cell release: the same decisions, nothing held back leaks, the fade inside the cell
    for proc_kw in (dict(selection="chance", seed=9), dict(process="forgetting", retention=20.0,
                                                           selection="none", seed=9)):
        y0, p0 = render_array(x, sr, _v09cfg(**proc_kw), stems=True)
        y1, p1 = render_array(x, sr, _v09cfg(cell_release_ms=150.0, **proc_kw), stems=True)
        R = int(round(0.150 * sr))
        leak0, leak1, fade_err, n = 0.0, 0.0, 0.0, 0
        for e in p1.ev_dicts:
            k, o, base = e["k"], e["onset"], e["b"] * p1.blockN
            for c in range(e["b"] * p1.nbc, e["b"] * p1.nbc + p1.nbc - 1):
                if p1.shape.get((k, c)):
                    bnd = o + (c + 1) * p1.cellN - base
                    hb = slice(bnd, bnd + p1.cellN)
                    leak0 = max(leak0, float(np.max(np.abs(p0.stems_all[hb, k - 1]))))
                    leak1 = max(leak1, float(np.max(np.abs(p1.stems_all[hb, k - 1]))))
                    r = np.arange(R, 0, -1).astype(float)
                    w = 0.5 - 0.5 * np.cos(np.pi * np.clip((r - 1) / (R - 1), 0, 1))
                    seg = slice(bnd - R, bnd)
                    fade_err = max(fade_err, float(np.max(np.abs(
                        p1.stems_all[seg, k - 1] - p0.stems_all[seg, k - 1] * w))))
                    n += 1
        check("Cell_release 150 ms (%s): same decisions, no leak, fade inside the cell" %
              ("chance" if "seed" in proc_kw and "process" not in proc_kw else "forgetting"),
              p0.dec == p1.dec and n > 0 and leak1 == 0.0 and fade_err < 1e-9,
              "%d releases shaped (%d by the gate); held-back cell after it: 0 (15 ms gate: "
              "peak %.3f); fade error %.1e" % (n, p1.rel_stats["unknown"], leak0, fade_err))
    # E3 block-size independence and live = offline with long releases
    ka = dict(selection="rules", cell_release_ms=300.0, event_release_ms=500.0, process="temporal",
              target=1.2, transition=20.0, quant="shared", grid=0.5, q_start=70.0)
    ya, _ = render_array(x, sr, _v09cfg(**ka), block=512)
    yb, _ = render_array(x, sr, _v09cfg(**ka), block=2048)
    check("articulation: block-size independent (512 / 2048)",
          ya.shape == yb.shape and float(np.max(np.abs(ya - yb))) == 0.0)
    yo, _ = render_array(x, sr, _v09cfg(**ka))
    lv = Live(_A(**dict(_v09cfg_kw(**ka), sr=sr, gate_mode="off", calib_burst=0, simulate="",
                        wait_start=0)), session=None, console=False)
    pl_ = lv.proc
    ys = []
    for i0 in range(0, len(yo) + pl_.margin + pl_.latency, 1024):
        pl_.write(x[i0:i0 + 1024] if i0 < len(x) else np.zeros(1024))
        ys.append(pl_.render(1024))
    yl = np.concatenate(ys)
    sh = pl_.margin + pl_.latency
    lim = len(x) - 2 * pl_.blockN
    dmax = float(np.max(np.abs(yl[sh:sh + lim] - yo[:lim])))
    check("articulation live = offline", dmax < 1e-9, "max difference %.1e" % dmax)
    # E4 limits: longer than a cell -> one cell (reported); out of range refused
    c = _v09cfg(cell=0.47, cell_release_ms=500.0)
    pc = Bolero(sr, c, np)
    bad = [Config(_A(event_release_ms=5.0)).errors(), Config(_A(cell_release_ms=10.0)).errors(),
           Config(_A(event_release_ms=2500.0)).errors()]
    check("articulation limits: a release longer than the cell is one cell; out of range refused",
          pc.cell_rel_clamped and pc.cellRelN == pc.cellN and all(len(b) == 1 for b in bad),
          "500 ms with 0.47 s cells -> %.0f ms; %s" % (1000.0 * pc.cellRelN / sr, bad[0][0][:50]))


def _tests_v09_quant(np, sr, check, xm):
    x = np.concatenate([xm] * 3)                                 # 36 s
    # Q1 0 % strength = quantization off, sample for sample
    y0, p0 = render_array(x, sr, _v09cfg())
    y1, p1 = render_array(x, sr, _v09cfg(quant="shared", grid=0.5, q_start=0.0))
    check("quantization 0 %: identical to Off", y0.shape == y1.shape and
          float(np.max(np.abs(y0 - y1))) == 0.0 and p1.q_stats["moved"] == 0,
          "%d returns, none moved, max difference %.1e" % (p1.q_stats["n"],
                                                           float(np.max(np.abs(y0 - y1)))))
    # Q2 100 %: every onset on its grid (Shared, Independent, Custom)
    res = []
    for kw in (dict(quant="shared", grid=0.5), dict(quant="independent", grid=0.37, grid_ratio=1.3),
               dict(quant="custom", custom_grids="0.37,0.53,0.79,1.13,1.67,2.31")):
        yq, pq = render_array(x, sr, _v09cfg(q_start=100.0, **kw), stems=True)
        off = max(abs(((e["onset"] - pq.margin - pq.phaseN[e["k"] - 1]) / pq.gridN[e["k"] - 1]) -
                      round((e["onset"] - pq.margin - pq.phaseN[e["k"] - 1]) /
                            pq.gridN[e["k"] - 1])) * pq.gridN[e["k"] - 1] for e in pq.ev_dicts)
        fwd = all(e["onset"] >= e["nominal"] for e in pq.ev_dicts)
        errs = _same_samples(np, sr, pq, x, list(pq.ev_dicts))
        res.append((kw["quant"], off, fwd, max(errs), len(errs)))
    check("quantization 100 %: every onset on its grid, forward, same samples",
          all(r[1] <= 0.5 and r[2] and r[3] < 1e-6 for r in res),
          "; ".join("%s: off-grid <= %.2f smp, max error %.1e (%d returns)" % (r[0], r[1], r[3], r[4])
                    for r in res))
    # Q3 partial strength: onset = nominal + a (q - nominal), to the sample
    yp, pp = render_array(x, sr, _v09cfg(quant="independent", grid=0.41, grid_ratio=1.31,
                                         q_start=37.0, quant_dir="nearest"))
    dev = max(abs(e["onset"] - (e["nominal"] + 0.37 * (e["q"] - e["nominal"])))
              for e in pp.ev_dicts if not e["qpolicy"])
    check("quantization 37 %, Nearest: onset = t + a (q - t), sample-exact", dev <= 0.5,
          "max deviation %.2f samples over %d returns (%d resolved forward)"
          % (dev, pp.q_stats["n"], pp.q_stats["resolved"]))
    # Q4 grid phase: aligned 0, distributed G(k)(k-1)/n, seeded reproducible
    ca = _v09cfg(quant="independent", grid=0.5, grid_ratio=1.3)
    cd = _v09cfg(quant="independent", grid=0.5, grid_ratio=1.3, grid_phase="distributed")
    cs1 = _v09cfg(quant="independent", grid=0.5, grid_ratio=1.3, grid_phase="seeded", seed=5)
    cs2 = _v09cfg(quant="independent", grid=0.5, grid_ratio=1.3, grid_phase="seeded", seed=5)
    cs3 = _v09cfg(quant="independent", grid=0.5, grid_ratio=1.3, grid_phase="seeded", seed=6)
    check("grid phase: aligned / distributed / seeded (reproducible, seed-dependent)",
          ca.phases == [0.0] * 6 and all(abs(cd.phases[k] - cd.grids[k] * k / 6.0) < 1e-12
                                         for k in range(6)) and cs1.phases == cs2.phases and
          cs1.phases != cs3.phases and all(0 <= cs1.phases[k] < cs1.grids[k] for k in range(6)),
          "grids " + " ".join("%.3f" % g for g in ca.grids) + " | distributed " +
          " ".join("%.3f" % q for q in cd.phases))
    # Q5 Forward never earlier; Nearest within half a grid, never before L
    yn, pn = render_array(x, sr, _v09cfg(quant="shared", grid=0.83, q_start=100.0,
                                         quant_dir="nearest"))
    G = 0.83 * sr
    near_ok = all(abs(e["shift"]) * sr <= G / 2 + 1 or e["qpolicy"] for e in pn.ev_dicts)
    legal = all(e["onset"] >= pn._first_onset(e["b"]) for e in pn.ev_dicts)
    back = sum(1 for e in pn.ev_dicts if e["onset"] < e["nominal"])
    check("Nearest: within half a grid, never before the block is recorded",
          near_ok and legal and back > 0,
          "%d returns moved earlier, %d resolved forward (earliest legal onset), none illegal"
          % (back, pn.q_stats["resolved"]))
    # Q6 dynamic trajectories: the strength of each return = the path at its
    # nominal time; a scheduled onset never moves afterwards
    for traj, a, b in (("crystallize", 0, 100), ("dissolve", 100, 0), ("arch", 0, 100),
                       ("competing", 0, 100)):
        c = _v09cfg(quant="independent", grid=0.53, grid_ratio=1.43, q_traj=traj, q_start=a,
                    q_target=b, q_transition=24.0)
        p = Bolero(sr, c, np, src_end=len(x), events=True)
        first = {}
        for i in range(0, len(x) + 30 * sr, 1024):
            p.write(x[i:i + 1024] if i < len(x) else np.zeros(0))
            p.render(1024)
            for e in p.ev_dicts:
                first.setdefault((e["b"], e["k"]), e["onset"])
            if p.complete() and i > p.natural_end():
                break
        dev = max(abs(e["strength"] - c.q_strength((e["nominal"] - p.margin) / float(sr), e["k"]))
                  for e in p.ev_dicts)
        stable = all(first[(e["b"], e["k"])] == e["onset"] for e in p.ev_dicts)
        st = [100 * c.q_strength(t, 1) for t in (0, 6, 12, 18, 24)]
        st2 = [100 * c.q_strength(t, 2) for t in (0, 12, 24)]
        check("trajectory %s: strength at the nominal time, onsets stable" % traj,
              dev < 1e-12 and stable,
              "R1 strength 0/6/12/18/24 s: %s %%%s" % (" ".join("%.0f" % v for v in st),
                                                       "; R2 " + " ".join("%.0f" % v for v in st2)
                                                       if traj == "competing" else ""))
    # Q7 seeded renders reproduce, another seed differs
    ka = dict(quant="independent", grid=0.5, grid_ratio=1.37, grid_phase="seeded", q_start=75.0)
    r1, _ = render_array(x, sr, _v09cfg(seed=13, **ka))
    r2, _ = render_array(x, sr, _v09cfg(seed=13, **ka))
    r3, _ = render_array(x, sr, _v09cfg(seed=14, **ka))
    check("quantization: a fixed seed reproduces, another seed differs",
          r1.shape == r2.shape and float(np.max(np.abs(r1 - r2))) == 0.0 and
          (r1.shape != r3.shape or float(np.max(np.abs(r1 - r3))) > 1e-3))
    # Q8 simultaneous events of different layers are not merged
    ys, ps = render_array(x, sr, _v09cfg(quant="shared", grid=2.3, q_start=100.0, interval=2.3),
                          stems=True)
    ons = collections.Counter(e["onset"] for e in ps.ev_dicts)
    shared = sum(1 for o, c in ons.items() if c > 1)
    errs = _same_samples(np, sr, ps, x, list(ps.ev_dicts))
    nb = int(math.ceil(len(x) / float(ps.blockN)))
    check("simultaneous returns of different layers: all kept (no merging)",
          len(ps.ev_dicts) == nb * 6 and max(errs) < 1e-6,
          "%d returns, %d grid positions shared by several layers; each stem exact (%.1e)"
          % (len(ps.ev_dicts), shared, max(errs)))
    # Q9 two returns of ONE layer overlapping: both play whole (polyphony)
    kov = dict(quant="independent", grid=4.5, grid_ratio=1.0, q_start=100.0, reps=2, interval=1.0)
    yo, po = render_array(x, sr, _v09cfg(**kov), stems=True)
    pairs = [(a, b) for a in po.ev_dicts for b in po.ev_dicts if a["k"] == b["k"] and
             a["b"] < b["b"] and b["onset"] < a["end"]]
    errs = []
    for a, b in pairs[:4]:
        s0, s1 = b["onset"] + int(0.2 * sr), min(a["end"], b["end"]) - int(0.05 * sr)
        if s1 - s0 > sr // 4:
            ref = x[a["b"] * po.blockN + (s0 - a["onset"]):a["b"] * po.blockN + (s1 - a["onset"])] \
                + x[b["b"] * po.blockN + (s0 - b["onset"]):b["b"] * po.blockN + (s1 - b["onset"])]
            errs.append(float(np.max(np.abs(po.stems_all[s0:s1, a["k"] - 1] /
                                            po.voices[0]["gain"] - ref))))
    check("overlapping returns of ONE repetition: both sound, summed",
          len(pairs) > 0 and errs and max(errs) < 1e-5,
          "%d overlapping pairs; overlap = the sum of both blocks (max error %.1e)"
          % (len(pairs), max(errs) if errs else -1))
    # (density compensation counts the concurrent returns, not the layers)
    yo0, po0 = render_array(x, sr, _v09cfg(quant="off", reps=2, interval=1.0, density=1.0))
    _, po = render_array(x, sr, _v09cfg(density=1.0, **kov))
    check("density compensation counts concurrent returns (same layer too)",
          po.dens_min < po0.dens_min - 0.05 and po.peak <= LIMIT_CEILING + 1e-9,
          "lowest density gain %.1f dB with same-layer overlaps, %.1f dB without; peak %.3f"
          % (20 * math.log10(po.dens_min), 20 * math.log10(po0.dens_min), po.peak))
    # Q10 + Forgetting: the same cells forgotten, the same decisions
    kf = dict(process="forgetting", retention=25.0, selection="chance", seed=5)
    yf0, pf0 = render_array(x, sr, _v09cfg(**kf))
    yf1, pf1 = render_array(x, sr, _v09cfg(quant="independent", grid=0.6, grid_ratio=1.25,
                                           q_start=100.0, **kf))
    d0 = {k_: v for k_, v in pf0.dec.items()}
    d1 = {k_: v for k_, v in pf1.dec.items()}
    check("quantization + Forgetting: identical memory decisions",
          d0 == d1 and pf1.forgotten_cells == pf0.forgotten_cells and pf1.q_stats["moved"] > 0,
          "%d (repetition, cell) decisions, %d cells forgotten in both; %d returns moved"
          % (len(d0), pf0.forgotten_cells, pf1.q_stats["moved"]))
    # Q11 + Temporal: nominal onsets = the unquantized Temporal onsets (no drift)
    kt = dict(process="temporal", trajectory="converge", target=0.9, transition=24.0)
    _, pt0 = render_array(x, sr, _v09cfg(**kt))
    _, pt1 = render_array(x, sr, _v09cfg(quant="shared", grid=0.61, q_start=100.0, **kt))
    o0 = sorted((e["b"], e["k"], e["onset"]) for e in pt0.ev_dicts)
    n1 = sorted((e["b"], e["k"], e["nominal"]) for e in pt1.ev_dicts)
    check("quantization + Temporal: nominal chain from nominal onsets (no drift)",
          o0 == n1 and pt1.q_stats["moved"] > 0,
          "%d nominal onsets identical to the unquantized Temporal schedule; max shift %.3f s"
          % (len(n1), pt1.q_stats["max_post"] / float(sr)))
    # Q12 + Responsive: never before the release, Rk before Rk+1, bounded
    plan = [(0.0, 3.0), (5.0, 1.0), (8.0, 2.5), (13.0, 1.0), (16.0, 3.5), (22.0, 1.0),
            (25.0, 1.5), (30.0, 1.0)]
    xg = _gesture_input(np, sr, plan)
    for strat in ("onset", "silence"):
        _, pr = render_array(xg, sr, _v09cfg(process="responsive", resp_strategy=strat,
                                             max_wait=4.0, resp_threshold=-45.0, reps=3,
                                             range=3.0, interval=2.0, quant="independent",
                                             grid=0.37, grid_ratio=1.29, q_start=70.0))
        ev = list(pr.ev_dicts)
        auth = all(e["onset"] >= e["nominal"] for e in ev)
        order = all(e["onset"] >= pr_e["onset"] for e in ev for pr_e in ev
                    if pr_e["b"] == e["b"] and pr_e["k"] == e["k"] - 1)
        post = max(e["onset"] - e["nominal"] for e in ev) / float(sr)
        wait = max(e["nominal"] - e["due"] for e in ev) / float(sr)
        check("quantization + Responsive (%s): never before the release, order kept" % strat,
              auth and order and post <= 3 * max(pr.cfg.grids) + 1e-9 and wait <= 4.0 + TICK_S,
              "%d returns; longest wait %.2f s (bound 4.0), longest quantization delay %.3f s "
              "(bound %.3f); end-of-source releases %d" % (len(ev), wait, post,
                                                          3 * max(pr.cfg.grids),
                                                          pr.ev_count.get("exhausted", 0)))
    # Q13 refused combinations: clear messages, nothing converted
    bad = [Config(_A(structure="delay", quant="shared")).errors(),
           Config(_A(structure="loop", quant="shared", grid_phase="seeded")).errors(),
           Config(_A(structure="loop", quant="custom", custom_grids="0.4,0.5")).errors(),
           Config(_A(structure="loop", quant="custom", custom_grids="0.4,x,1,1,1,1")).errors(),
           Config(_A(structure="loop", quant="shared", q_traj="crystallize", q_start=80,
                     q_target=20)).errors(),
           Config(_A(structure="loop", quant="independent", grid=0.001)).errors()]
    check("quantization: unsupported settings refused with a reason",
          all(len(b) == 1 for b in bad) and "Loop or Block" in bad[0][0] and
          "2 value(s) given for 6" in bad[2][0],
          " | ".join(b[0][:38] for b in bad[:3]))
    # Q14 live = offline (the live processor with its margin), quantized
    kq = dict(quant="independent", grid=0.47, grid_ratio=1.37, grid_phase="distributed",
              q_start=75.0, process="temporal", target=1.2, transition=20.0)
    yo, _ = render_array(x, sr, _v09cfg(**kq))
    lv = Live(_A(**dict(_v09cfg_kw(**kq), sr=sr, gate_mode="off", calib_burst=0, simulate="",
                        wait_start=0)), session=None, console=False)
    pl_ = lv.proc
    ys = []
    for i0 in range(0, len(yo) + pl_.margin + pl_.latency, 1024):
        pl_.write(x[i0:i0 + 1024] if i0 < len(x) else np.zeros(1024))
        ys.append(pl_.render(1024))
    yl = np.concatenate(ys)
    sh = pl_.margin + pl_.latency
    lim = len(x) - 2 * pl_.blockN               # (the offline final block differs: it ends)
    dmax = float(np.max(np.abs(yl[sh:sh + lim] - yo[:lim])))
    check("quantization live = offline (grids on the session clock)", dmax < 1e-9 and
          pl_.quant_on, "max difference %.1e over %.0f s" % (dmax, lim / float(sr)))


def _v09cfg_kw(**kw):
    d = dict(structure="loop", range=6.0, reps=6, interval=2.3, selection="none", normalize=0,
             crescendo=0.0, density=0.0, dry_db=-100.0, seed=11, limiter=1)
    d.update(kw)
    return d


def _tests_v09_duration(np, sr, check, tmp, sf):
    srcs = {}
    for name, kind, dur in (("3s", "speech", 3.0), ("15s", "instrument", 15.0),
                            ("47s", "singing", 47.0), ("120s", "speech", 120.0),
                            ("600s", "instrument", 600.0)):
        m, _ = make_material(kind, sr, ((0.0, dur),), seed=31)
        srcs[name] = m[:int(dur * sr)]
    # D1 every duration: natural completion, the final partial block kept,
    # no events for blocks after the source, nothing sounding trimmed
    rows, ok = [], True
    for name, xs in srcs.items():
        c = _v09cfg(range=47.0, reps=4, interval=11.0, selection="rules", normalize=1,
                    crescendo=6.0, density=0.5, cell=0.5)
        y, p = render_array(xs, sr, c)
        n_in = len(xs)
        nb = int(math.ceil(n_in / float(p.blockN)))
        rem = n_in - (nb - 1) * p.blockN
        evb = sorted(set(e["b"] for e in p.ev_dicts))
        last_len = {p._blen(e["b"]) for e in p.ev_dicts if e["b"] == nb - 1}
        s0, s1 = p.sound_bounds(False)
        zero_out = float(np.max(np.abs(np.concatenate([y[:s0].ravel(), y[s1:].ravel()])))) \
            if (s0 > 0 or s1 < len(y)) else 0.0
        good = evb == list(range(nb)) and last_len == {rem} and len(y) == p.natural_end() and \
            zero_out == 0.0 and p.written == n_in and len(p.ev_dicts) == nb * 4
        ok &= good
        rows.append("%s: %d block(s), last %.2f s, out %.1f s" % (name, nb, rem / float(sr),
                                                                 len(y) / float(sr)))
    check("durations 3 / 15 / 47 / 120 / 600 s: natural completion, final block kept",
          ok, "; ".join(rows))
    # D2 / D3 shorter than Range_s, exactly Range_s
    xs = srcs["15s"]
    _, pa = render_array(xs, sr, _v09cfg(range=20.0, reps=3, interval=4.0))
    xe = srcs["47s"][:int(round(47.0 / 0.5)) * int(0.5 * sr)]
    _, pb = render_array(xe, sr, _v09cfg(range=47.0, reps=3, interval=4.0, cell=0.5))
    r1a = min(e["onset"] for e in pa.ev_dicts)
    check("shorter than Range_s: one valid block, R1 when the source ends; = Range_s: one",
          pa.n_blocks == 1 and r1a == len(xs) and pb.n_blocks == 1 and
          {e["b"] for e in pb.ev_dicts} == {0} and min(e["onset"] for e in pb.ev_dicts) == len(xe),
          "15 s source, Range 20 s: R1 at %.2f s; 47 s source, Range 47 s: %d block"
          % (r1a / float(sr), pb.n_blocks))
    # D4 ending inside a cell: the last partial cell is analysed and decided
    xc = srcs["15s"][:int(14.73 * sr)]
    _, pc = render_array(xc, sr, _v09cfg(range=6.0, reps=3, interval=2.0, selection="rules",
                                         cell=0.5))
    lastc = (len(xc) - 1) // pc.cellN
    check("source ending inside a block and a cell: the final partial cell decided",
          lastc in pc.cells and all((k, lastc) in pc.dec for k in range(1, 4)) and
          max(pc.cells) == lastc,
          "last cell %d (%.2f s of %.2f s) analysed, decided for R1..R3; no cell after it"
          % (lastc, (len(xc) - lastc * pc.cellN) / float(sr), pc.cellN / float(sr)))
    # D5 / D6 / D7 leading / trailing / internal silence and very quiet material
    sil = np.zeros(int(5.0 * sr))
    quiet = srcs["15s"] * 10 ** (-45 / 20.0)                     # about -70 dBFS RMS
    xs5 = np.concatenate([sil, srcs["15s"][:8 * sr], np.zeros(3 * sr), quiet[:6 * sr], sil])
    outp = os.path.join(tmp, "sil.wav")
    for dry in (0.0, -100.0):
        c = _v09cfg(range=9.0, reps=3, interval=3.0, dry_db=dry)
        proc, pl, fin = offline_compose(xs5, sr, c, outp)
        y, _ = sf.read(outp, dtype="float64", always_2d=True)
        yu, pu = render_array(xs5, sr, _v09cfg(range=9.0, reps=3, interval=3.0, dry_db=dry))
        same = float(np.max(np.abs(yu[fin["lead"]:fin["end"]] - y)))
        removed = np.concatenate([yu[:fin["lead"]].ravel(), yu[fin["end"]:].ravel()])
        if dry == 0.0:
            d_ok = fin["lead"] == 0 and fin["end"] == len(yu)
            msg = "dry: kept from 0 (5 s of source silence)"
        else:
            r1 = min(e["onset"] for e in pu.ev_dicts)
            d_ok = fin["lead"] == r1 and fin["end"] == pu.natural_end()
            msg = "no dry: starts at R1 (%.1f s), whose own 5 s of silence are kept" % (r1 / float(sr))
        check("silence: source silence, pauses, -70 dBFS material and decays kept (%s)" %
              ("dry" if dry == 0.0 else "no dry"),
              d_ok and same < 1e-6 and (len(removed) == 0 or float(np.max(np.abs(removed))) == 0.0),
              "%s; %.2f s trimmed in all, every removed sample exactly 0" %
              (msg, (fin["lead"] + fin["trail_removed"]) / float(sr)))
    # D8 Responsive after the source is exhausted: resolved, finite
    xr = _gesture_input(np, sr, [(0.0, 3.0), (5.0, 1.0), (8.0, 2.5)])
    _, pr = render_array(xr, sr, _v09cfg(process="responsive", resp_strategy="onset",
                                         max_wait=6.0, reps=4, range=3.0, interval=1.5))
    after = [e for e in pr.ev_dicts if e["nominal"] > len(xr) + ACT_LAG_S * sr]
    check("Responsive after the end of the source: every return resolved, finitely",
          pr.complete() and after and all(e["reason"] in ("exhausted", "silence", "forced")
                                          for e in after) and
          max(e["nominal"] - e["due"] for e in pr.ev_dicts) <= 6.0 * sr + pr.tick,
          "%d returns after the source; reasons %s; last ends %.1f s after the source"
          % (len(after), sorted(collections.Counter(e["reason"] for e in after).items()),
             (pr.natural_end() - len(xr)) / float(sr)))
    # D9 plan = render (every onset), Temporal + quantization and Responsive
    for kw in (dict(process="temporal", target=0.9, transition=24.0, quant="independent",
                    grid=0.41, grid_ratio=1.31, grid_phase="distributed", q_traj="arch",
                    q_start=0.0, q_target=90.0, q_transition=16.0),
               dict(process="responsive", resp_strategy="silence", max_wait=4.0, reps=3,
                    range=3.0, interval=2.0, quant="shared", grid=0.5, q_start=60.0)):
        xx = xr if kw["process"] == "responsive" else srcs["47s"]
        c = _v09cfg(**kw)
        pp = plan_pass(xx, sr, c)
        _, pr2 = render_array(xx, sr, _v09cfg(**kw))
        a = sorted((e["b"], e["k"], e["onset"], e["end"]) for e in pp.ev_dicts)
        b = sorted((e["b"], e["k"], e["onset"], e["end"]) for e in pr2.ev_dicts)
        check("plan = render (%s): every planned onset and end" % kw["process"], a == b,
              "%d returns" % len(a))
    # D10 process timing: absolute / source / planned output (bounded)
    x47 = srcs["47s"]
    kk = dict(process="temporal", trajectory="arch", target=1.3, interval=6.0, transition=360.0,
              quant="independent", grid=0.41, grid_ratio=1.31, q_traj="arch", q_start=0.0,
              q_target=90.0, q_transition=240.0, range=9.0)
    ca = _v09cfg(process_timing="absolute", **kk)
    plan_offline(x47, sr, ca)
    cs = _v09cfg(process_timing="source", process_pct=50.0, **kk)
    plan_offline(x47, sr, cs)
    co = _v09cfg(process_timing="output", **kk)
    po = plan_offline(x47, sr, co)
    check("process timing: absolute / relative to source / planned output (66.7 % kept)",
          ca.transition == 360.0 and ca.q_transition == 240.0 and
          abs(cs.transition - 23.5) < 1e-9 and abs(cs.q_transition / cs.transition - 2 / 3.) < 1e-9
          and po["timing"]["converged"] == 1 and
          abs(co.transition - po["timing"]["ref_s"]) < 1e-9,
          "source 50 %%: %.1f / %.1f s; planned output: %.1f / %.1f s after %d step(s) "
          "(planned %.1f s)" % (cs.transition, cs.q_transition, co.transition, co.q_transition,
                                po["timing"]["iterations"], po["planned_s"]))
    # D11 Fit / Match / Fixed through the whole renderer (cmd_render)
    wav = os.path.join(tmp, "src120.wav")
    sf.write(wav, srcs["120s"].astype("float32"), sr, subtype="FLOAT")

    def rend(name, *extra):
        o, s_, lg = (os.path.join(tmp, name + x_) for x_ in (".wav", ".txt", ".tsv"))
        a = build_parser().parse_args(["render", "--input", wav, "--output", o, "--summary", s_,
                                       "--log", lg, "--structure", "loop", "--range", "20",
                                       "--reps", "6", "--interval", "5", "--selection", "none",
                                       "--normalize", "1", "--crescendo", "6", "--density",
                                       "0.4", "--dry-db", "-100", "--seed", "3"] + list(extra))
        rc = cmd_render(a)
        sm = read_kv(s_)
        n = sf.info(o).frames if os.path.exists(o) and rc == 0 else 0
        return rc, sm, n / float(sr), o
    rc, sm, d, _ = rend("fit", "--out-mode", "fit", "--target-out", "150")
    check("Fit to Target 150 s: the rendered result is 150 s", rc == 0 and abs(d - 150.0) <= 0.01
          and sm.get("plan_fit_status") == "exact",
          "%.3f s, Interval %s -> %s s" % (d, sm.get("interval_user"), sm.get("interval_eff")))
    rc, sm, d, _ = rend("match", "--out-mode", "match")
    check("Match Source (impossible here): closest achievable, the reason reported",
          rc == 0 and sm.get("plan_fit_status") == "closest achievable" and
          "shortest achievable" in sm.get("plan_constraint", "") and d > 120.0,
          "%.2f s for a 120 s source: %s" % (d, sm.get("plan_constraint", "")[:70]))
    rc, sm, d, o = rend("fixa", "--out-mode", "fixed", "--target-out", "100")
    check("Fixed Duration overrun, no choice made: nothing rendered, conflict reported",
          rc == 3 and sm.get("fixed_conflict") == "1" and not os.path.exists(o),
          sm.get("error", "")[:80])
    rc, sm, d, o = rend("fixt", "--out-mode", "fixed", "--target-out", "100", "--fixed-overrun",
                        "truncate")
    yt, _ = sf.read(o, dtype="float64", always_2d=True)
    rc2, sm2, d2, _ = rend("fixc", "--out-mode", "fixed", "--target-out", "100",
                          "--fixed-overrun", "complete")
    rc3, sm3, d3, o3 = rend("fixp", "--out-mode", "fixed", "--target-out", "180")
    yp, _ = sf.read(o3, dtype="float64", always_2d=True)
    check("Fixed Duration: truncate (10 ms fade) / complete / pad - each explicit",
          rc == 0 and abs(d - 100.0) < 1e-9 and float(np.max(np.abs(yt[-1]))) < 1e-6 and
          rc2 == 0 and abs(d2 - 145.0) < 0.01 and rc3 == 0 and abs(d3 - 180.0) < 1e-9 and
          float(np.max(np.abs(yp[-int(35 * sr):]))) == 0.0,
          "truncated %s s; completed %.1f s (%s s beyond); padded %s s" %
          (sm.get("fixed_truncated_s"), d2, sm2.get("fixed_completed_beyond_s"),
           sm3.get("fixed_padded_s")))
    # D12 mix and stems: identical trimming boundaries
    sd = os.path.join(tmp, "save09")
    rc, sm, d, o = rend("both", "--save-mode", "both", "--save-dir", sd, "--routing", "stereo",
                        "--density", "0", "--normalize", "0")
    mixp = sm.get("saved_mix", "").split("|")[0]
    stp = sm.get("saved_repetitions", "").split("|")[0]
    yr, _ = sf.read(o, dtype="float64", always_2d=True)
    ym, _ = sf.read(mixp, dtype="float64", always_2d=True)
    ysx, _ = sf.read(stp, dtype="float64", always_2d=True)
    pl = np.array([math.cos((-1.0 + 2.0 * k / 5.0 + 1.0) * math.pi / 4.0) for k in range(6)])
    e_mix = float(np.max(np.abs(yr - ym)))
    e_sum = float(np.max(np.abs(yr[:, 0] - ysx @ pl)))
    check("trimmed result, saved mix and saved repetitions: one timeline",
          float(sm.get("trim_leading_s", 0)) > 0 and len(yr) == len(ym) == len(ysx) and
          e_mix < 1e-6 and e_sum < 1e-5,
          "%.2f s trimmed at the start; %d frames in all three; mix = result (%.1e); "
          "result L = sum of panned stems (%.1e)" % (float(sm["trim_leading_s"]), len(yr),
                                                     e_mix, e_sum))
    # D13 Session_minutes does not shorten or pad an offline render
    y1, _ = render_array(srcs["15s"], sr, _v09cfg(range=6.0, reps=3, interval=2.0))
    y2, _ = render_array(srcs["15s"], sr, _v09cfg(range=6.0, reps=3, interval=2.0,
                                                  session_minutes=0.05))
    check("Session_minutes is live only: no effect offline",
          y1.shape == y2.shape and float(np.max(np.abs(y1 - y2))) == 0.0,
          "%.2f s either way" % (len(y1) / float(sr)))


def _tests_v081(np, sr, check, xm, faithful, tmp, sf):
    """v0.8.1 review fixes"""
    # close() with a disk that does not respond: no file is closed under
    # the writer, the error is reported, the writer finishes them later
    rec = Recorder(sr, "both", os.path.join(tmp, "save_hang"), 2, 6)
    orig = rec._write
    gate = threading.Event()
    finish_threads = []
    orig_fin = rec._finish_file

    def stuck(kind, ch, data):
        gate.wait(5.0)                   # the "disk" hangs
        orig(kind, ch, data)

    def fin(f, ok):
        finish_threads.append(threading.current_thread() is rec._th)
        orig_fin(f, ok)
    rec._write = stuck
    rec._finish_file = fin
    for _ in range(5):
        rec.push(np.zeros((512, 2)), np.zeros((512, 6)))
    t0 = time.time()
    rec.close(timeout=0.3)
    waited = time.time() - t0
    early = [f for f in os.listdir(rec.folder) if f.endswith(".wav")]
    gate.set()
    rec._th.join(5.0)
    late = sorted(f for f in os.listdir(rec.folder) if f.endswith(".wav"))
    check("close(): a hung disk - nothing closed under the writer",
          waited < 2.0 and not early and "did not respond" in rec.error and
          finish_threads and all(finish_threads) and late and
          all(f.endswith("_INCOMPLETE.wav") for f in late),
          "close returned after %.1f s; no .wav while the writer was busy; afterwards the "
          "writer itself named %d file(s) _INCOMPLETE" % (waited, len(late)))
    # offline: streamed render = the array render, the saved mix = the result
    kw = dict(structure="loop", range=3.0, reps=6, interval=1.5, dry_db=0.0, seed=4,
              process="temporal", target=0.8, transition=20.0, **faithful)
    ya, pa = render_array(xm, sr, Config(_A(**kw)), stems=True)
    got_y, got_s = [], []
    _, pb = render_array(xm, sr, Config(_A(**kw)), stems=True,
                         sink=lambda y, s_: (got_y.append(y), got_s.append(s_)))
    ys = np.concatenate(got_y)
    ss_ = np.concatenate(got_s)
    check("offline streamed render = the in-memory render",
          ys.shape == ya.shape and float(np.max(np.abs(ys - ya))) == 0.0 and
          ss_.shape == pa.stems_all.shape and float(np.max(np.abs(ss_ - pa.stems_all))) == 0.0,
          "%d frames x %d ch, stems %d ch: identical" % (ys.shape[0], ys.shape[1], ss_.shape[1]))
    wav = os.path.join(tmp, "src.wav")
    sf.write(wav, np.tile(xm, 3).astype("float32"), sr, subtype="FLOAT")
    outw = os.path.join(tmp, "out.wav")
    summ = os.path.join(tmp, "sum.txt")
    import tracemalloc
    args = build_parser().parse_args(["render", "--input", wav, "--output", outw, "--summary", summ,
                                      "--structure", "loop", "--range", "4", "--reps", "8",
                                      "--interval", "2", "--save-mode", "both", "--save-dir",
                                      os.path.join(tmp, "save_off8"), "--selection", "none",
                                      "--normalize", "0", "--crescendo", "0", "--density", "0",
                                      "--seed", "3"])
    tracemalloc.start()
    cmd_render(args)
    peak = tracemalloc.get_traced_memory()[1] / 1e6
    tracemalloc.stop()
    res_, _ = sf.read(outw, dtype="float32", always_2d=True)
    sm = open(summ).read()
    mixp = [ln.split("=", 1)[1].split("|")[0] for ln in sm.splitlines() if ln.startswith("saved_mix=")]
    stp = [ln.split("=", 1)[1].split("|")[0] for ln in sm.splitlines()
           if ln.startswith("saved_repetitions=")]
    mx, _ = sf.read(mixp[0], dtype="float32", always_2d=True)
    st8, _ = sf.read(stp[0], dtype="float32", always_2d=True)
    full = len(res_) * (2 + 8) * 8 / 1e6
    check("offline export: streamed, the saved mix = the result file",
          mx.shape == res_.shape and float(np.max(np.abs(mx - res_))) == 0.0 and
          st8.shape == (len(res_), 8) and peak < 0.5 * full,
          "%d frames; 8 stems; peak Python memory of the render %.0f MB (whole arrays "
          "would be %.0f MB)" % (len(res_), peak, full))
    # the preset table is found in a renamed download ("... (3).praat")
    d = os.path.join(tmp, "renamed")
    os.makedirs(d)
    here = os.path.dirname(os.path.abspath(__file__))
    src = None
    for c in (os.path.join(here, "..", "Vector Chain", "Bolero_Delay_Machine.praat"),
              os.path.join(here, "Bolero_Delay_Machine.praat")):
        if os.path.isfile(c):
            src = c
    if src is None:
        print("INFO  front-end not next to the engine: renamed-copy test skipped")
        return
    import shutil
    shutil.copy(__file__, os.path.join(d, "bolero_delay.py"))
    shutil.copy(src, os.path.join(d, "Bolero_Delay_Machine (3).praat"))
    out = subprocess.run([sys.executable, "-c", "import sys; sys.path.insert(0, %r); "
                          "import bolero_delay as b; r, p = b.praat_preset_table(); "
                          "print(len(r or {}), p)" % d], capture_output=True, text=True).stdout
    check("presets: a renamed front-end copy is found", out.startswith("5 ") and "(3)" in out,
          out.strip()[-60:])


def _tests_v08_forget(np, sr, check, xm, faithful):
    x3 = np.concatenate([xm] * 4)                               # 48 s
    kw = dict(structure="loop", range=1.0, reps=6, interval=1.0, dry_db=-100.0, seed=5,
              process="forgetting", retention=25.0, forget_rate=1.0, **faithful)
    kw["selection"] = "chance"
    y1, p1 = render_array(x3, sr, Config(_A(**kw)), block=1024)
    y2, p2 = render_array(x3, sr, Config(_A(**kw)), block=333)
    # B1 / B5: forgotten = absent for every later repetition, whatever the rule
    bad = 0
    nfor = 0
    resurrect = 0
    p1.keep_log = False
    for (k, c), d in list(p1.dec.items()):
        fk = p1.forget_from(c)
        if k >= fk:
            nfor += 1
            if d[1] != "forgotten" or d[0]:
                bad += 1
        elif d[1] == "forgotten":
            bad += 1
    ys, ps = render_array(x3, sr, Config(_A(**dict(kw, process="standard"))), block=1024)
    for (k, c), d in ps.dec.items():
        if d[0] and (k, c) in p1.dec and p1.dec[(k, c)][1] == "forgotten":
            resurrect += 1
    check("forgetting: forgotten = never again, no rule brings it back",
          bad == 0 and nfor > 0 and resurrect > 0,
          "%d forgotten (repetition, cell) pairs, 0 sounding; %d of them the chance rule "
          "would have played" % (nfor, resurrect))
    check("forgetting: block-size invariant", float(np.max(np.abs(y1 - y2))) == 0.0,
          "max difference %.1e" % float(np.max(np.abs(y1 - y2))))
    y3, p3 = render_array(x3, sr, Config(_A(**kw)), block=1024)
    y4, p4 = render_array(x3, sr, Config(_A(**dict(kw, seed=6))), block=1024)
    same = float(np.max(np.abs(y1 - y3))) == 0.0
    diff = sum(1 for c in range(200) if p3.forget_from(c) != p4.forget_from(c))
    check("forgetting: a fixed seed reproduces, another seed differs", same and diff > 0,
          "seed 5 twice identical; seed 6 changes %d of 200 cells" % diff)
    # B4 the ring wrapped many times: decisions still follow each cell's own draw
    wraps = p1.written / float(p1.N)
    exp_ok = all(p1.forget[c] == _forget_ref(p1.cfg, c, np) for c in p1.forget)
    check("forgetting: consistent through the ring wrap-around",
          wraps > 3 and exp_ok,
          "memory wrapped %.1f times; %d live cells re-derived exactly" % (wraps, len(p1.forget)))
    # B6 bookkeeping released only when no repetition can reach the cell
    oldest = min(p1.forget) if p1.forget else 0
    reach = p1.next_cell - p1.keep_cells
    check("forgetting: bookkeeping bounded, released only when unreachable",
          len(p1.forget) <= p1.keep_cells + 16 and oldest >= reach - 16,
          "%d cells kept (limit %d); oldest kept %d, oldest reachable %d"
          % (len(p1.forget), p1.keep_cells + 16, oldest, reach))
    # the trajectory: dense R1 -> retention at the last repetition
    share = [1.0 - sum(1 for c in p1.forget if p1.forget[c] <= k) / float(len(p1.forget))
             for k in range(1, 7)]
    check("forgetting: R1 keeps all, the last ~ Memory_retention",
          share[0] == 1.0 and all(share[i] >= share[i + 1] for i in range(5)) and
          abs(share[5] - 0.25) < 0.1,
          "remembered " + " ".join("%.0f%%" % (100 * v) for v in share))
    # forgetting is absence, not fading: a remembered cell sounds at full level
    yF, pF = render_array(xm, sr, Config(_A(**dict(kw, structure="block", range=12.0, reps=3,
                                                   interval=12.5, selection="none"))))
    errs = []
    for c in range(1, pF.nbc - 1):
        if pF.forget_from(c - 1) > 3 and pF.forget_from(c) > 3 and pF.forget_from(c + 1) > 3:
            D = pF.voices[2]["D"]
            a0, b0 = D + c * pF.cellN, D + (c + 1) * pF.cellN
            errs.append(float(np.max(np.abs(yF[a0:b0, 1] - pF.voices[2]["pr"] *
                                            xm[c * pF.cellN:(c + 1) * pF.cellN]))))
    check("forgetting: what remains sounds unchanged", errs and max(errs) < 1e-6,
          "%d remembered cells of R3 compared, max error %.1e" % (len(errs), max(errs) if errs else -1))


def _forget_ref(cfg, c, np):
    u = float(np.random.default_rng([cfg.seed, 7919, int(c)]).random())
    for k in range(2, cfg.reps + 1):
        keep = 1.0 - (1.0 - cfg.retention) * ((k - 1) / float(cfg.reps - 1)) ** (1.0 / cfg.forget_rate)
        if u >= keep:
            return k
    return cfg.reps + 1


def _tests_v08_temporal(np, sr, check, xm, faithful):
    x3 = np.concatenate([xm] * 3)                               # 36 s
    kw = dict(structure="loop", range=3.0, reps=4, interval=7.0, dry_db=-100.0, seed=3,
              process="temporal", trajectory="converge", target=4.0, transition=24.0,
              limiter=0, **faithful)
    y, p = render_array(x3, sr, Config(_A(**kw)), block=1024)
    ev = sorted(p.ev_log, key=lambda r: (r[0], r[1]))
    on = {(r[0], r[1]): int(round(r[4] * sr)) for r in ev}
    dev = 0
    for (b, k), o in on.items():
        if (b, k + 1) in on:
            want = int(round(p.cfg.interval_at(o / float(sr)) * sr))
            dev = max(dev, abs(on[(b, k + 1)] - o - want))
    X = [p.cfg.interval_at(t) for t in (0, 6, 12, 18, 24, 30)]
    check("temporal: onsets follow the trajectory exactly",
          dev == 0 and all(X[i] >= X[i + 1] for i in range(5)) and abs(X[-1] - 4.0) < 1e-9,
          "%d returns; spacing 0/6/12/18/24 s: %s s" % (len(on), " ".join("%.2f" % v for v in X[:5])))
    # every return: the original samples, at the original speed (the stem
    # of its repetition, away from the edges where its neighbours overlap)
    ys_, ps_ = render_array(x3, sr, Config(_A(**kw)), block=1024, stems=True)
    errs = []
    evs = sorted(ps_.ev_log)
    for e in evs:
        b, k, o = e[0] - 1, e[1], int(round(e[4] * sr))
        a0, b0 = o + int(0.2 * sr), o + ps_.blockN - int(0.02 * sr)
        for q in evs:
            if q[1] == k and q != e:
                oq = int(round(q[4] * sr))
                if oq < b0 and oq + ps_.blockN > a0:              # same voice overlaps
                    if oq < o:
                        a0 = max(a0, oq + ps_.blockN + int(0.02 * sr))
                    else:
                        b0 = min(b0, oq - int(0.02 * sr))
        if b0 - a0 < sr or (b + 1) * ps_.blockN > len(x3):
            continue
        src = x3[b * ps_.blockN + (a0 - o):b * ps_.blockN + (b0 - o)]
        errs.append(float(np.max(np.abs(ps_.stems_all[a0:b0, k - 1] - src))))
    check("temporal: each return = its block, original samples and speed",
          len(errs) > 20 and max(errs) < 1e-6,
          "%d returns compared sample for sample (>= 1 s each), max error %.1e"
          % (len(errs), max(errs) if errs else -1))
    causal = all(int(round(r[4] * sr)) >= (r[0]) * p.blockN + p.margin for r in p.ev_log)
    check("temporal: never before the block is recorded; bounded bookkeeping",
          causal and len(p.events) <= 4 * len(p.voices) + 8 + 2 * len(p.voices),
          "%d returns all after their recording; %d events kept" % (len(p.ev_log), len(p.events)))
    # overlapping returns of one repetition: both play complete (converging to 0.6 s)
    kw2 = dict(kw, interval=3.0, target=0.6, transition=12.0)
    p2 = Bolero(sr, Config(_A(**kw2)), np)
    n_played = {}
    orig = p2._render_events

    def counting(t, n, out, stems, P):
        before = {kk: e.get("_n", 0) for kk, e in p2.events.items()}
        orig(t, n, out, stems, P)
        t0 = int(t[0])
        for kk, e in p2.events.items():
            if e["onset"] is not None:
                a0, b0 = max(e["onset"], t0), min(e["onset"] + p2.blockN, t0 + n)
                if b0 > a0:
                    n_played[kk] = n_played.get(kk, 0) + (b0 - a0)
    p2._render_events = counting
    for i in range(0, len(x3), 1024):
        p2.write(x3[i:i + 1024])
        p2.render(1024)
    for i in range(0, 20 * sr, 1024):
        p2.write(np.zeros(1024))
        p2.render(1024)
    done = [kk for kk, nn in n_played.items() if p2.events.get(kk, {"done": True})["done"]]
    full = all(n_played[kk] == p2.blockN for kk in done)
    ovl = sum(1 for (b, k) in done if (b + 1, k) in n_played and
              p2.events.get((b + 1, k)) is not None and p2.events.get((b, k)) is not None and
              p2.events[(b + 1, k)]["onset"] < p2.events[(b, k)]["onset"] + p2.blockN)
    check("temporal: overlapping returns all play complete (no truncation)",
          full and len(done) > 20,
          "%d returns played %d samples each%s" % (len(done), p2.blockN,
                                                   "; %d overlapped their predecessor" % ovl
                                                   if ovl else ""))
    # live = offline (the live processor with its margin)
    yo, po = render_array(x3, sr, Config(_A(**dict(kw, limiter=1))))
    lv = Live(_A(**dict(kw, limiter=1, sr=sr, gate_mode="off", calib_burst=0, simulate="",
                        wait_start=0)), session=None, console=False)
    pl_ = lv.proc
    ys = []
    for i0 in range(0, len(yo) + pl_.margin + pl_.latency, 1024):
        pl_.write(x3[i0:i0 + 1024] if i0 < len(x3) else np.zeros(0))
        ys.append(pl_.render(1024))
    yl = np.concatenate(ys)
    # (live: onsets later by the margin)
    shift = pl_.margin + pl_.latency
    dmax = float(np.max(np.abs(yl[shift:shift + len(yo) - 4 * sr] - yo[:len(yo) - 4 * sr])))
    check("temporal: live processor = offline (shifted by the live margin)", dmax < 1e-9,
          "max difference %.1e" % dmax)
    check("temporal / responsive in the continuous delay: refused",
          Config(_A(structure="delay", process="temporal", target=1.0)).errors() != [] and
          Config(_A(structure="delay", process="responsive")).errors() != [],
          Config(_A(structure="delay", process="temporal", target=1.0)).errors()[0][:60] + "...")


def _gesture_input(np, sr, plan):
    """speech gestures at the given (start, length) seconds, silence between"""
    tot = int((max(a + b for a, b in plan) + 2.0) * sr)
    x = np.zeros(tot)
    for i, (a, d) in enumerate(plan):
        m, _ = make_material("speech", sr, ((0.0, d),), seed=40 + i)
        m = m[:int(d * sr)]
        x[int(a * sr):int(a * sr) + len(m)] += m
    return x + 1e-5 * np.random.default_rng(1).standard_normal(tot)


def _tests_v08_responsive(np, sr, check, xm, faithful):
    plan = [(0.0, 3.0), (5.0, 1.0), (8.0, 2.5), (13.0, 1.0), (16.0, 3.5), (22.0, 1.0),
            (25.0, 1.5), (30.0, 1.0)]
    x = _gesture_input(np, sr, plan)
    base = dict(structure="loop", range=3.0, reps=3, interval=2.0, dry_db=-100.0, seed=3,
                process="responsive", max_wait=4.0, resp_threshold=-45.0, **faithful)
    yo, po = render_array(x, sr, Config(_A(**dict(base, resp_strategy="onset"))))
    ys, ps = render_array(x, sr, Config(_A(**dict(base, resp_strategy="silence"))))
    ystd, pstd = render_array(x, sr, Config(_A(**dict(base, process="standard"))))
    lag = ACT_LAG_S
    hop = int(0.01 * sr)
    lv_in = 10 * np.log10(np.mean(x[:len(x) // hop * hop].reshape(-1, hop) ** 2, axis=1) + 1e-20)

    def frame(t):                       # the frame the scheduler looked at
        return (int(round(t * sr)) - int(round(lag * sr))) // hop - 1
    onset_ok = 0
    for r in po.ev_log:
        if r[5] == "onset":
            f = frame(r[4])
            # an onset: above the threshold now, below threshold - 6 dB within
            # the hold time before
            if lv_in[f] > -45.0 and np.min(lv_in[max(0, f - 40):f]) < -51.0:
                onset_ok += 1
    n_on = po.ev_count.get("onset", 0)
    check("responsive: a new gesture releases a waiting memory",
          n_on > 0 and onset_ok == n_on,
          "%d releases at a performer onset (seen %.1f s later), %d forced"
          % (n_on, lag, po.ev_count.get("forced", 0)))
    sil = [r for r in ps.ev_log if r[5] == "silence" and frame(r[4]) < len(lv_in)]
    sil_ok = all(np.max(lv_in[max(0, frame(r[4]) - 29):frame(r[4]) + 1]) < -45.0 for r in sil)
    check("responsive: silence releases, never while the performer plays",
          len(sil) > 0 and sil_ok,
          "%d releases in silence (input below the threshold for the hold time), %d forced"
          % (len(sil), ps.ev_count.get("forced", 0)))
    waits = [r[4] - r[3] for r in po.ev_log + ps.ev_log]
    check("responsive: no wait longer than Maximum_wait_s",
          max(waits) <= 4.0 + TICK_S + 1e-9,
          "longest wait %.2f s (bound 4.0 s)" % max(waits))
    # always active: every release is forced after exactly the bound
    xa = np.concatenate([xm, xm]) + 1e-4 * np.random.default_rng(2).standard_normal(2 * len(xm))
    ya, pa = render_array(xa, sr, Config(_A(**dict(base, resp_strategy="silence",
                                                   resp_threshold=-90.0))))
    playing = [r for r in pa.ev_log if r[4] < len(xa) / float(sr) - 0.5]
    wa = [r[4] - r[3] for r in playing]
    check("responsive: a performer who never stops cannot hold memory back",
          all(r[5] == "forced" for r in playing) and playing and max(wa) <= 4.0 + TICK_S + 1e-9,
          "%d releases, all forced after %.2f .. %.2f s" % (len(wa), min(wa), max(wa)))
    # hysteresis: a level hovering 2 dB around the threshold gives few onsets
    tt = np.arange(30 * sr) / float(sr)
    lvl = 10 ** ((-45.0 + 2.0 * np.sign(np.sin(2 * np.pi * 3.0 * tt))) / 20.0)
    xh = lvl * np.sqrt(2) * np.sin(2 * np.pi * 330 * tt)
    yh, ph = render_array(xh, sr, Config(_A(**dict(base, resp_strategy="onset"))))
    check("responsive: no chatter around the threshold",
          ph.act_onsets <= 2,
          "level flipping +-2 dB around the threshold 3x per second for 30 s: %d onset(s)"
          % ph.act_onsets)
    diff = sum(1 for r in po.ev_log
               if abs(r[4] - (r[0] * 3.0 + 3.0 + (r[1] - 1) * 2.0)) > 0.02)
    check("responsive: the timing differs from Standard",
          diff > 0 and float(np.max(np.abs(yo[:len(ystd)] - ystd[:len(yo)]))) > 1e-3,
          "%d of %d returns moved away from the fixed schedule" % (diff, len(po.ev_log)))
    # leakage alone: performer silent after 4 s, the speakers play on
    mem, perf, leak, segs, proc, pr, outs = live_scene(
        sr, "singing", reps=3, block_s=3.0, interval_s=2.0, windows=((0.0, 4.0), (30.0, 30.05)),
        extra=dict(process="responsive", resp_strategy="onset", max_wait=4.0, seed=3,
                   resp_threshold=-45.0, normalize=0, crescendo=0.0, first_db=0.0,
                   density=0.0))
    late = [r for r in proc.ev_log if 6.0 < r[4] < 29.0]
    on_leak = sum(1 for r in late if r[5] == "onset")
    mem2, _, _, _, proc2, _, _ = live_scene(
        sr, "singing", reps=3, block_s=3.0, interval_s=2.0, windows=((0.0, 4.0), (30.0, 30.05)), protect=False,
        extra=dict(process="responsive", resp_strategy="onset", max_wait=4.0, seed=3,
                   resp_threshold=-45.0, normalize=0, crescendo=0.0, first_db=0.0,
                   density=0.0))
    on_noprot = sum(1 for r in proc2.ev_log if 6.0 < r[4] < 29.0 and r[5] == "onset")
    check("responsive: the loudspeakers alone do not trigger returns",
          on_leak == 0 and len(late) > 0,
          "after the performer stops: %d returns, %d by 'onset' with the protection and "
          "the self-check (%d frames ignored as own playback)" % (len(late), on_leak,
                                                                  proc.act_masked))
    # the performer over the playback, in the simulated room: each entry heard
    W = ((0.0, 3.0), (10.0, 12.5), (17.0, 19.5), (24.0, 26.5), (32.0, 32.05))
    det, fal, tot = 0, 0, 0
    for mat in ("speech", "singing", "instrument"):
        _, _, _, _, prc, _, _ = live_scene(
            sr, mat, reps=3, block_s=3.0, interval_s=2.0, windows=W,
            extra=dict(process="responsive", resp_strategy="onset", max_wait=6.0, seed=3,
                       resp_threshold=-45.0, normalize=0, crescendo=0.0, first_db=0.0,
                       density=0.0))
        ons = [r[4] - ACT_LAG_S for r in prc.ev_log if r[5] == "onset"]
        for a, _ in W[1:4]:
            tot += 1
            det += any(a - 0.05 <= t <= a + RESP_ARM_S + 0.1 for t in ons)
        fal += sum(1 for t in ons if not any(a - 0.05 <= t <= e + 0.3 for a, e in W))
    check("responsive (simulated room): entries over the playback heard",
          det == tot and fal == 0,
          "%d of %d entries (speech, singing, instrument) released a memory; %d releases "
          "without an entry" % (det, tot, fal))
    lvr = Live(_A(sr=sr, structure="loop", range=2.0, reps=2, interval=1.0, gate_mode="off",
                  calib_burst=0, simulate="", wait_start=1, process="responsive", **faithful),
               session=None, console=False)
    check("responsive: refused live without the leakage protection",
          "needs the leakage protection" in lvr.cfg_error, lvr.cfg_error[:60] + "...")


def _tests_v08_routing(np, sr, check, xm, faithful, tmp):
    kw = dict(structure="block", range=12.0, reps=4, interval=12.5, dry_db=-100.0,
              routing="discrete", **faithful)
    y, p = render_array(xm, sr, Config(_A(**kw)))
    errs, cross = [], 0.0
    for k in range(1, 5):
        D = p.voices[k - 1]["D"]
        a0, b0 = D + int(0.2 * sr), D + len(xm) - int(0.05 * sr)
        errs.append(float(np.max(np.abs(y[a0:b0, k - 1] - xm[a0 - D:b0 - D]))))
        others = [j for j in range(4) if j != k - 1]
        cross = max(cross, float(np.max(np.abs(y[a0:b0][:, others]))))
    check("discrete: R1..R4 on channels 1..4, unpanned, nothing elsewhere",
          y.shape[1] == 4 and max(errs) < 1e-6 and cross == 0.0,
          "%d channels; each repetition alone on its channel (max error %.1e)"
          % (y.shape[1], max(errs)))
    # the device must really have the channels (fake 2-channel device)
    import types
    fake = types.ModuleType("sounddevice")
    fake.query_devices = lambda *a, **k: {"name": "Fake Stereo", "max_output_channels": 2,
                                          "max_input_channels": 1}
    fake.check_output_settings = lambda **k: None
    real = sys.modules.get("sounddevice")
    sys.modules["sounddevice"] = fake
    try:
        lv = Live(_A(sr=sr, gate_mode="off", calib_burst=0, simulate="", wait_start=1,
                     device="default", output_device="default", session_minutes=0.0,
                     heartbeat=0, structure="loop", range=2.0, reps=6, interval=1.0,
                     routing="discrete", **faithful), session=None, console=False)
        rc = lv.run()
    finally:
        if real is not None:
            sys.modules["sounddevice"] = real
        else:
            del sys.modules["sounddevice"]
    check("discrete: too few device channels -> a clear error",
          rc == 1 and "needs 6 output channels" in lv.message, lv.message[:70])
    lv2 = Live(_A(sr=sr, gate_mode="adaptive", calib_burst=1, simulate="", wait_start=1,
                  structure="loop", range=2.0, reps=6, interval=1.0, routing="discrete",
                  **faithful), session=None, console=False)
    check("discrete + leakage protection live: not offered (unvalidated)",
          "not available with the leakage protection" in lv2.cfg_error,
          lv2.cfg_error[:70] + "...")


# ============================================================
# v0.6.0 test material: synthetic speech, singing and instrument, with
# labelled segments (onsets, consonants, tails) for the fidelity measures.
# Synthetic - a proxy for real performers, not a substitute.
# ============================================================
def _resonate(x, sr, f, bw):
    import numpy as np
    import scipy.signal as ss
    r = math.exp(-math.pi * bw / sr)
    th = 2 * math.pi * f / sr
    return ss.lfilter([1.0 - r], [1.0, -2 * r * math.cos(th), r * r], x)


def _vowel(sr, dur, f0a, f0b, formants, rng, vib=0.0):
    import numpy as np
    n = int(dur * sr)
    t = np.arange(n) / float(sr)
    f0 = f0a + (f0b - f0a) * t / max(dur, 1e-3)
    if vib:
        f0 = f0 * 2 ** (vib / 1200.0 * np.sin(2 * np.pi * 5.5 * t))
    ph = np.cumsum(f0 / sr)
    src = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)      # glottal pulses
    src = np.convolve(src, np.exp(-np.arange(int(0.004 * sr)) / (0.001 * sr)), "same")
    src += 0.02 * rng.standard_normal(n)
    y = np.zeros(n)
    for (f, bw, a) in formants:
        y += a * _resonate(src, sr, f, bw)
    return y / (np.max(np.abs(y)) + 1e-12)


def _noise_band(sr, dur, lo, hi, rng):
    import numpy as np
    n = int(dur * sr)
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


VOWELS = {"a": [(750, 90, 1.0), (1200, 110, 0.6), (2500, 160, 0.25)],
          "i": [(300, 60, 1.0), (2250, 120, 0.5), (3000, 180, 0.3)],
          "u": [(330, 60, 1.0), (850, 90, 0.5), (2300, 160, 0.15)],
          "e": [(480, 70, 1.0), (1900, 120, 0.5), (2600, 160, 0.3)],
          "o": [(520, 80, 1.0), (920, 100, 0.6), (2500, 160, 0.2)]}


def make_material(kind, sr, windows, seed=3, level=0.3):
    """returns (signal, segments); segments: list of (label, t0, t1) with
    label in onset / cons / tail / active.  Material is placed inside the
    given (t0, t1) windows, silence (microphone noise) elsewhere."""
    import numpy as np
    rng = np.random.default_rng(seed)
    total = max(b for _, b in windows) + 1.0
    n = int(total * sr)
    x = np.zeros(n)
    seg = []

    def put(y, t0, lab_active=True):
        i0 = int(t0 * sr)
        m = min(len(y), n - i0)
        x[i0:i0 + m] += y[:m]
        if lab_active:
            seg.append(("active", t0, t0 + m / float(sr)))
    for (w0, w1) in windows:
        t = w0
        if kind == "speech":
            while t < w1 - 0.6:
                for _syl in range(int(rng.integers(2, 4))):         # a word
                    c = rng.choice(["s", "sh", "t", "k", "m", "f", ""])
                    if c in ("s", "sh", "f"):
                        lo, hi = {"s": (4000, 8000), "sh": (2000, 5000), "f": (1500, 6000)}[c]
                        d = float(rng.uniform(0.08, 0.14))
                        y = 0.25 * _noise_band(sr, d, lo, hi, rng) * _env(int(d * sr), sr, 0.02, 0.02)
                        put(level * y, t)
                        seg.append(("cons", t, t + d))
                        t += d
                    elif c in ("t", "k"):
                        d = 0.045
                        y = _noise_band(sr, d, 1500 if c == "t" else 800, 7000, rng) * \
                            np.exp(-np.arange(int(d * sr)) / (0.012 * sr)) * 0.5
                        put(level * y, t)
                        seg.append(("cons", t, t + d))
                        seg.append(("onset", t, t + 0.03))
                        t += d
                    elif c == "m":
                        d = 0.07
                        y = 0.35 * _vowel(sr, d, 120, 125, [(250, 60, 1.0)], rng) * _env(int(d * sr), sr, 0.01, 0.01)
                        put(level * y, t)
                        t += d
                    v = VOWELS[str(rng.choice(list(VOWELS)))]
                    d = float(rng.uniform(0.12, 0.25))
                    f0 = float(rng.uniform(105, 150))
                    y = _vowel(sr, d, f0, f0 * float(rng.uniform(0.85, 1.1)), v, rng) * \
                        _env(int(d * sr), sr, 0.015, 0.04)
                    put(level * y, t)
                    if c in ("", "m"):
                        seg.append(("onset", t, t + 0.03))
                    t += d + float(rng.uniform(0.03, 0.08))                # closure
                t += float(rng.uniform(0.18, 0.35))                        # between words
        elif kind == "singing":
            while t < w1 - 1.0:
                d = float(rng.uniform(0.8, 1.5))
                f0 = float(rng.choice([196, 220, 247, 262, 294, 330]))
                v = VOWELS[str(rng.choice(["a", "o", "e"]))]
                y = _vowel(sr, d, f0, f0, v, rng, vib=30.0)
                nn = len(y)
                e = _env(nn, sr, 0.06, 0.12) * (0.6 + 0.4 * np.sin(np.pi * np.arange(nn) / nn))
                put(level * y * e, t)
                seg.append(("onset", t, t + 0.03))
                t += d + float(rng.uniform(0.05, 0.25))
        else:                                                          # instrument
            while t < w1 - 1.0:
                f0 = float(rng.choice([110, 147, 165, 196, 220, 262]))
                if rng.random() < 0.6:                                 # pluck
                    d = 1.2
                    tt = np.arange(int(d * sr)) / float(sr)
                    y = sum((0.7 ** h) * np.sin(2 * np.pi * f0 * (h + 1) * tt) *
                            np.exp(-tt * (2.5 + 1.5 * h)) for h in range(8))
                    y *= np.minimum(1, tt / 0.003)
                    y /= np.max(np.abs(y))
                    put(level * y, t)
                    seg.append(("onset", t, t + 0.03))
                    env = np.exp(-tt * 2.5)
                    a = int(np.argmax(env < 10 ** (-12 / 20.0)))      # decay -12 .. -24 dB
                    b = int(np.argmax(env < 10 ** (-24 / 20.0)))
                    if b > a:
                        seg.append(("tail", t + a / float(sr), t + b / float(sr)))
                    t += float(rng.uniform(0.6, 1.0))
                else:                                                  # bowed
                    d = float(rng.uniform(1.0, 1.6))
                    tt = np.arange(int(d * sr)) / float(sr)
                    y = sum((0.6 ** h) * np.sin(2 * np.pi * f0 * (h + 1) * tt +
                                                0.3 * np.sin(2 * np.pi * 5 * tt)) for h in range(6))
                    y = y / np.max(np.abs(y)) * _env(len(tt), sr, 0.08, 0.15)
                    put(level * y, t)
                    seg.append(("onset", t, t + 0.03))
                    t += d + float(rng.uniform(0.1, 0.3))
    x += 1e-4 * rng.standard_normal(n)                               # microphone noise
    return x, seg


def live_scene(sr, material="speech", reps=3, block_s=3.0, interval_s=3.0,
               coupling_db=-20.0, cal=True, protect=True, windows=((0.0, 6.0), (9.0, 14.0),
                                                                 (18.0, 22.0)), extra=None,
               seed=3, room_seed=7):
    """A performance in a simulated room (preliminary - not a real room):
    the loudspeakers leak into the microphone (25 ms, coupling_db, 250 ms
    reverberant tail, darker).  Returns (memory, performer, leakage, segments,
    processor, protector).  The memory is index-aligned with the performer."""
    import numpy as np
    rng = np.random.default_rng(room_seed)
    perf, segs = make_material(material, sr, windows, seed=seed)
    n = len(perf)
    ir = np.zeros(int(0.3 * sr))
    cg = 10 ** (coupling_db / 20.0)
    ir[int(0.025 * sr)] = cg
    k0 = int(0.03 * sr)
    tail = rng.standard_normal(len(ir) - k0) * 0.16 * cg * \
        np.exp(-np.arange(len(ir) - k0) / (0.06 * sr))
    ir[k0:] += np.convolve(tail, np.ones(4) / 4.0, "same")
    kw = dict(structure="loop", range=block_s, reps=reps, interval=interval_s,
              selection="none", limiter=1)
    kw.update(extra or {})
    cfg = Config(_A(**kw))
    proc = Bolero(sr, cfg, np)
    pr = LeakProtect(sr, np) if protect else None
    blk = 256
    L = len(ir)
    n_cal = 0
    if cal and pr is not None:
        burst = calibration_burst(sr).astype(np.float64)
        n_cal = (len(burst) + int((GATE_MAX_DELAY_S + 0.5) * sr)) // blk * blk + blk
        ob = np.zeros(n_cal + L)
        for i in range(0, n_cal, blk):
            y = np.zeros((blk, 2))
            part = burst[i:i + blk]
            y[:len(part)] = part
            te = (i + blk) / float(sr)
            pr.push_out(y, te)
            ob[i:i + blk] = 0.5 * (y[:, 0] + y[:, 1])
            hist = ob[max(0, i - L + 1):i + blk]
            if len(hist) < L + blk - 1:
                hist = np.concatenate([np.zeros(L + blk - 1 - len(hist)), hist])
            pr.process(np.convolve(hist, ir, "valid")[:blk] + 1e-4 * rng.standard_normal(blk), te)
        pr.gate.calibrate(int((len(burst) / float(sr) + GATE_MAX_DELAY_S + 0.5) / pr.hop_s))
        pr.start_recording()
        if cfg.process == "responsive":
            proc.leak_coupling_db = pr.gate.coupling_db if pr.gate.coupling_db is not None else 0.0
    omono = np.zeros(n + L)
    leak = np.zeros(n)
    mem = np.zeros(n)
    outs = np.zeros((n, 2))
    for i in range(0, n, blk):
        m = min(blk, n - i)
        hist = omono[max(0, i - L + 1):i + m]
        if len(hist) < L + m - 1:
            hist = np.concatenate([np.zeros(L + m - 1 - len(hist)), hist])
        lk = np.convolve(hist, ir, "valid")[:m]
        leak[i:i + m] = lk
        te = (i + m + n_cal) / float(sr)
        y = proc.render(m)                  # exists before the microphone hears it
        outs[i:i + m] = y
        omono[i:i + m] = 0.5 * (y[:, 0] + y[:, 1])
        if pr is not None:
            pr.push_out(y, te)
        mic = perf[i:i + m] + lk
        w0 = proc.written
        rec = pr.process(mic, te) if pr is not None else mic
        proc.write(rec)
        mem[w0:w0 + len(rec)] = rec[:max(0, n - w0)]
    return mem, perf, leak, segs, proc, pr, outs


def scene_metrics(sr, mem, perf, leak, segs):
    """fidelity of the memory where the performer plays (onsets,
    consonants, tails, all active material) and leakage held back where
    only the speakers sound.  The reference for performer material is
    performer + leakage (what the microphone heard): nothing is filtered,
    so the protection can only keep or attenuate."""
    import numpy as np
    n = len(mem)
    t = np.arange(n) / float(sr)
    out = {}
    ref = perf + leak
    for lab in ("active", "onset", "cons", "tail"):
        es, er, worst = 0.0, 0.0, 0.0
        cnt, wt = 0, None
        for (l, a, b) in segs:
            if l != lab:
                continue
            i0, i1 = int(a * sr), min(n, int(b * sr))
            if i1 <= i0:
                continue
            r = float(np.sum(ref[i0:i1] ** 2))
            mm = float(np.sum(mem[i0:i1] ** 2))
            es += mm
            er += r
            cnt += 1
            v = 10 * math.log10((mm + 1e-30) / (r + 1e-30))
            if v < worst:
                worst, wt = v, a
        if cnt:
            out[lab] = (10 * math.log10((es + 1e-30) / (er + 1e-30)), worst, cnt, wt)
    act = np.zeros(n, bool)
    for (l, a, b) in segs:
        if l == "active":
            act[max(0, int((a - 0.08) * sr)):int((b + 0.6) * sr)] = True
    q = (~act) & (np.abs(leak) > 10 ** (-60 / 20.0))
    el = float(np.sum(leak[q] ** 2))
    if el > 0:
        out["leak"] = 10 * math.log10((float(np.sum(mem[q] ** 2)) + 1e-30) / el)
    return out


def _protect_scene(sr, coupling_db=-20.0, cal=False, report_only=False):
    """The loudspeakers leak into the microphone (25 ms, -12 dB, a 250 ms
    reverberant tail, a darker colour).  Loop of 3 s blocks, 3 repetitions
    (conveyor).  The performer plays 0-2.4 s, 7-8.6 s and 12.5-13.4 s, is
    silent otherwise.  What reaches the MEMORY is compared with what the
    performer played and what leaked."""
    import numpy as np
    rng = np.random.default_rng(42)
    T = 16.0
    n = int(T * sr)
    t = np.arange(n) / float(sr)
    perf = np.zeros(n)
    for a, b, f in ((0.0, 2.4, 220.0), (7.0, 8.6, 330.0), (12.5, 13.4, 262.0)):
        i0, i1 = int(a * sr), int(b * sr)
        tt = t[i0:i1] - a
        env = np.minimum(1, tt / 0.02) * np.minimum(1, (b - a - tt) / 0.05)
        perf[i0:i1] = 0.3 * env * (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(4 * np.pi * f * tt)
                                   + 0.15 * rng.standard_normal(len(tt)) *
                                   (np.sin(2 * np.pi * 3 * tt) > 0.3))
    perf += 1e-4 * rng.standard_normal(n)                  # microphone noise
    ir = np.zeros(int(0.3 * sr))
    cg = 10 ** (coupling_db / 20.0)
    ir[int(0.025 * sr)] = cg
    k0 = int(0.03 * sr)
    tail = rng.standard_normal(len(ir) - k0) * 0.16 * cg * \
        np.exp(-np.arange(len(ir) - k0) / (0.06 * sr))
    ir[k0:] += np.convolve(tail, np.ones(4) / 4.0, "same")  # darker
    out = {}
    for mode in ("off", "adaptive"):
        cfg = Config(_A(structure="loop", range=3.0, reps=3, interval=3.0, crescendo=0.0,
                        normalize=0, limiter=1, selection="none"))
        proc = Bolero(sr, cfg, np)
        pr = LeakProtect(sr, np) if mode == "adaptive" else None
        blk = 256                                          # < the 25 ms path: causal
        omono = np.zeros(n + len(ir))
        burst = calibration_burst(sr).astype(np.float64) if (cal and pr is not None) else None
        n_cal = 0
        if burst is not None:
            n_cal = len(burst) + int((GATE_MAX_DELAY_S + 0.5) * sr)
            n_cal = (n_cal // blk + 1) * blk
            Lb = len(ir)
            ob = np.zeros(n_cal + Lb)
            for i in range(0, n_cal, blk):
                y = np.zeros((blk, 2))
                part = burst[i:i + blk]
                y[:len(part)] = part
                te = (i + blk) / float(sr)
                pr.push_out(y, te)
                ob[i:i + blk] = 0.5 * (y[:, 0] + y[:, 1])
                hist = ob[max(0, i - Lb + 1):i + blk]
                if len(hist) < Lb + blk - 1:
                    hist = np.concatenate([np.zeros(Lb + blk - 1 - len(hist)), hist])
                mic = np.convolve(hist, ir, "valid")[:blk] + 1e-4 * rng.standard_normal(blk)
                pr.process(mic, te)                        # not recorded
            pr.gate.calibrate(int((len(burst) / float(sr) + GATE_MAX_DELAY_S + 0.5) / pr.hop_s))
            pr.start_recording()
        leak = np.zeros(n)
        mem = np.zeros(n)
        L = len(ir)
        for i in range(0, n, blk):
            m = min(blk, n - i)
            hist = omono[max(0, i - L + 1):i + m]
            if len(hist) < L + m - 1:
                hist = np.concatenate([np.zeros(L + m - 1 - len(hist)), hist])
            lk = np.convolve(hist, ir, "valid")[:m]
            leak[i:i + m] = lk
            te = (i + m + n_cal) / float(sr)
            # the output of this interval exists before the microphone hears it
            y = proc.render(m)
            omono[i:i + m] = 0.5 * (y[:, 0] + y[:, 1])
            if pr is not None:
                pr.push_out(y, te)
            mic = perf[i:i + m] + lk
            w0 = proc.written
            rec = pr.process(mic, te) if pr is not None else mic
            proc.write(rec)
            mem[w0:w0 + len(rec)] = rec[:max(0, n - w0)]
        out[mode] = (mem, leak, pr)
    mem0, leak0, _ = out["off"]
    mem1, leak1, pr = out["adaptive"]

    def regions(cond):
        return cond & (t > 5.0) & (t < T - 0.2)
    act = np.zeros(n, bool)
    for a, b in ((0.0, 2.4), (7.0, 8.6), (12.5, 13.4)):
        # the gate stays open 0.3 s after a gesture and then fades (~0.1 s)
        act[int((a - 0.05) * sr):int((b + 0.5) * sr)] = True
    quiet = regions(~act) & (np.abs(leak1) > 0)
    e_leak = float(np.sum(leak1[quiet] ** 2)) + 1e-30
    e_mem = float(np.sum(mem1[quiet] ** 2)) + 1e-30
    sup = 10 * math.log10(e_mem / e_leak)
    e_mem0 = float(np.sum(mem0[regions(~act) & (np.abs(leak0) > 0)] ** 2)) + 1e-30
    e_leak0 = float(np.sum(leak0[regions(~act) & (np.abs(leak0) > 0)] ** 2)) + 1e-30
    g_act = []
    for a, b in ((7.0, 8.6), (12.5, 13.4)):
        sl = slice(int(a * sr), int(b * sr))
        ref = perf[sl] + leak1[sl]
        g_act.append(10 * math.log10(float(np.sum(mem1[sl] ** 2)) / float(np.sum(ref ** 2))))
    on = slice(int(7.0 * sr), int(7.03 * sr))              # the first 30 ms of a gesture
    onset = 10 * math.log10(float(np.sum(mem1[on] ** 2)) /
                            float(np.sum((perf[on] + leak1[on]) ** 2)))
    learned_at = None
    if report_only:
        return sup, g_act, onset
    return [
        ("protection off: leakage recorded as it is (reference)",
         (abs(10 * math.log10(e_mem0 / e_leak0)) < 0.5,
          "memory / leakage %+.1f dB" % (10 * math.log10(e_mem0 / e_leak0)))),
        ("protection: leakage-only stretches recorded >= 30 dB lower",
         (sup <= -30.0, "memory / leakage %+.1f dB (delay found %s ms)" % (
             sup, "none" if pr.gate.d is None else "%.0f" % (1000 * pr.gate.d * pr.gate.hop_s)))),
        ("protection: playing over the repetitions is recorded (double-talk)",
         (min(g_act) > -1.0, "gesture level kept %+.2f / %+.2f dB" % tuple(g_act))),
        ("protection: an onset over playback is kept from its start",
         (onset > -3.0, "first 30 ms %+.1f dB" % onset)),
    ]


# ============================================================
def add_cfg(p):
    p.add_argument("--range", type=float, default=60.0)
    p.add_argument("--reps", type=int, default=6)
    p.add_argument("--interval", type=float, default=10.0)
    p.add_argument("--cell", type=float, default=0.5)
    p.add_argument("--selection", default="undercurrent",
                   choices=["chance", "rules", "undercurrent", "none"])
    p.add_argument("--crescendo", type=float, default=12.0,
                   help="v0.6: dB from R1 up to the last repetition")
    p.add_argument("--first-db", dest="first_db", type=float, default=-4.0,
                   help="v0.6: level of R1 re the normalised material level")
    p.add_argument("--density", type=float, default=0.75,
                   help="v0.6: 0..1 overall reduction when several repetitions sound together")
    p.add_argument("--dry-db", dest="dry_db", type=float, default=0.0)
    p.add_argument("--wet-db", dest="wet_db", type=float, default=0.0)
    p.add_argument("--period", type=float, default=12.0)
    p.add_argument("--seed", type=int, default=0)
    p.add_argument("--limiter", type=int, default=1)
    p.add_argument("--normalize", type=int, default=1,
                   help="loop / block: session-level normalisation of the material level")
    p.add_argument("--structure", default="loop", choices=["loop", "block", "delay"],
                   help="loop: record endlessly, every block of Range_s is played by R1 .. "
                        "Rn in turn (v0.3, default); block: record Range_s once, then play "
                        "it Reps times; delay: continuous multi-tap delay (v0.1)")
    # ---- v0.8 ----
    p.add_argument("--process", default="standard", choices=list(PROCESSES),
                   help="compositional process: standard (v0.7), forgetting, temporal "
                        "(Temporal Convergence), responsive (Responsive Memory)")
    p.add_argument("--retention", type=float, default=30.0,
                   help="forgetting: %% of the cells still remembered by the last repetition")
    p.add_argument("--forget-rate", dest="forget_rate", type=float, default=1.0,
                   help="forgetting: path shape (1 = even, > 1 forgets earlier, < 1 later)")
    p.add_argument("--trajectory", default="converge", choices=["converge", "diverge", "arch"])
    p.add_argument("--target", type=float, default=2.0,
                   help="temporal: the spacing approached (s); Interval is the starting spacing")
    p.add_argument("--transition", type=float, default=300.0,
                   help="temporal: duration of the process (s)")
    p.add_argument("--resp-strategy", dest="resp_strategy", default="silence",
                   choices=["silence", "onset"])
    p.add_argument("--resp-threshold", dest="resp_threshold", type=float, default=-45.0,
                   help="responsive: performer activity threshold, dBFS (10 ms frames)")
    p.add_argument("--max-wait", dest="max_wait", type=float, default=8.0,
                   help="responsive: a due return waits at most this long (s)")
    p.add_argument("--routing", default="stereo", choices=["stereo", "discrete"],
                   help="stereo (default) or discrete: repetition k -> output channel k")
    p.add_argument("--save-mode", dest="save_mode", default="off", choices=list(SAVE_MODES),
                   help="save performance: off, mix (stereo / routed output), stems (one "
                        "channel per repetition), both")
    p.add_argument("--save-dir", dest="save_dir", default="",
                   help="folder for saved performances (outside the session folder)")
    # ---- v0.9 temporal organisation (repetition-onset quantization) ----
    p.add_argument("--quant", default="off", choices=list(QUANT_MODES),
                   help="quantization of the repetition onsets (Loop / Block): off, shared "
                        "(one grid), independent (G(k) = grid x ratio^(k-1)), custom")
    p.add_argument("--grid", type=float, default=0.5, help="(base) grid interval, s")
    p.add_argument("--grid-ratio", dest="grid_ratio", type=float, default=1.3)
    p.add_argument("--custom-grids", dest="custom_grids", default="",
                   help="custom: one interval per repetition, e.g. '0.37,0.53,0.79,1.13,1.67,2.31'")
    p.add_argument("--grid-phase", dest="grid_phase", default="aligned", choices=list(GRID_PHASES))
    p.add_argument("--quant-dir", dest="quant_dir", default="forward", choices=list(QUANT_DIRS))
    p.add_argument("--q-traj", dest="q_traj", default="static", choices=list(QUANT_TRAJ))
    p.add_argument("--q-start", dest="q_start", type=float, default=65.0, help="strength %%")
    p.add_argument("--q-target", dest="q_target", type=float, default=100.0, help="strength %%")
    p.add_argument("--q-transition", dest="q_transition", type=float, default=300.0,
                   help="duration of the strength trajectory, s")
    # ---- v0.9 offline composition (render / plan) ----
    p.add_argument("--out-mode", dest="out_mode", default="natural", choices=list(OUT_MODES),
                   help="offline output duration: natural (default), match (the source), fit "
                        "(--target-out), fixed (--target-out), legacy (v0.8 zero-padded length)")
    p.add_argument("--target-out", dest="target_out", type=float, default=0.0)
    p.add_argument("--fixed-overrun", dest="fixed_overrun", default="ask",
                   choices=["ask", "complete", "truncate"],
                   help="fixed: returns beyond the window - ask (report, render nothing), "
                        "complete (allow), truncate (cut with a 10 ms fade)")
    p.add_argument("--process-timing", dest="process_timing", default="source",
                   choices=list(PROC_TIMINGS),
                   help="offline: the long-term trajectories in absolute seconds, relative to "
                        "the source, or relative to the planned output")
    p.add_argument("--process-pct", dest="process_pct", type=float, default=100.0)
    p.add_argument("--trim-lead", dest="trim_lead", type=int, default=1)
    p.add_argument("--trim-trail", dest="trim_trail", type=int, default=1)
    # ---- v0.9 temporal articulation ----
    p.add_argument("--event-release-ms", dest="event_release_ms", type=float, default=10.0,
                   help="fade at the end of a return that is cut (10 = anti-click; 50 soft, "
                        "150 smooth, 500 organic); also the Fixed-Duration truncation fade")
    p.add_argument("--cell-release-ms", dest="cell_release_ms", type=float, default=15.0,
                   help="release of a sounding cell when the next is held back / forgotten "
                        "(15 = the v0.8 gate; longer = a fade inside the cell, at most one cell)")
    # ---- v0.10 continuous process counterpoint (Structure = delay) ----
    p.add_argument("--cd-arch", dest="cd_arch", default="classic", choices=list(CD_ARCHS),
                   help="continuous-delay architecture: classic (D_k = k x Interval), "
                        "independent (one fixed delay per layer), counterpoint (+ dynamic, "
                        "spatial and lifecycle trajectories over formal time)")
    p.add_argument("--delay-dist", dest="delay_dist", default="equal", choices=list(DELAY_DISTS))
    p.add_argument("--delay-base", dest="delay_base", type=float, default=10.0)
    p.add_argument("--delay-ratio", dest="delay_ratio", type=float, default=2.0)
    p.add_argument("--delay-gap", dest="delay_gap", type=float, default=15.0)
    p.add_argument("--delay-gap-step", dest="delay_gap_step", type=float, default=5.0)
    p.add_argument("--delay-list", dest="delay_list", default="",
                   help="custom: one delay (s) per repetition, order kept, e.g. '17,43,71,113,179'")
    p.add_argument("--delay-rand-min", dest="delay_rand_min", type=float, default=5.0)
    p.add_argument("--delay-rand-max", dest="delay_rand_max", type=float, default=120.0)
    p.add_argument("--dyn-mode", dest="dyn_mode", default="off", choices=list(DYN_MODES))
    p.add_argument("--dyn-shape", dest="dyn_shape", default="crescendo", choices=list(DYN_SHAPES))
    p.add_argument("--dyn-shapes", dest="dyn_shapes", default="")
    p.add_argument("--dyn-start-db", dest="dyn_start_db", type=float, default=0.0)
    p.add_argument("--dyn-target-db", dest="dyn_target_db", type=float, default=-30.0)
    p.add_argument("--dyn-starts", dest="dyn_starts", default="")
    p.add_argument("--dyn-targets", dest="dyn_targets", default="")
    p.add_argument("--dyn-t0", dest="dyn_t0", type=float, default=0.0)
    p.add_argument("--dyn-dur", dest="dyn_dur", type=float, default=100.0)
    p.add_argument("--dyn-t0s", dest="dyn_t0s", default="")
    p.add_argument("--dyn-durs", dest="dyn_durs", default="")
    p.add_argument("--dyn-peak", dest="dyn_peak", type=float, default=50.0)
    p.add_argument("--dyn-peaks", dest="dyn_peaks", default="")
    p.add_argument("--dyn-groups", dest="dyn_groups", default="",
                   help="competing: A/B per layer, e.g. 'A,B,A,B,A,B' (default alternating)")
    p.add_argument("--sp-mode", dest="sp_mode", default="fixed", choices=list(SP_MODES))
    p.add_argument("--sp-shape", dest="sp_shape", default="smooth", choices=list(SP_SHAPES))
    p.add_argument("--sp-shapes", dest="sp_shapes", default="")
    p.add_argument("--sp-starts", dest="sp_starts", default="")
    p.add_argument("--sp-targets", dest="sp_targets", default="")
    p.add_argument("--sp-t0", dest="sp_t0", type=float, default=0.0)
    p.add_argument("--sp-dur", dest="sp_dur", type=float, default=100.0)
    p.add_argument("--sp-t0s", dest="sp_t0s", default="")
    p.add_argument("--sp-durs", dest="sp_durs", default="")
    p.add_argument("--life-mode", dest="life_mode", default="off", choices=list(LIFE_MODES))
    p.add_argument("--life-in-first", dest="life_in_first", type=float, default=0.0)
    p.add_argument("--life-in-step", dest="life_in_step", type=float, default=10.0)
    p.add_argument("--life-in-fade", dest="life_in_fade", type=float, default=5.0)
    p.add_argument("--life-out-first", dest="life_out_first", type=float, default=50.0)
    p.add_argument("--life-out-step", dest="life_out_step", type=float, default=10.0)
    p.add_argument("--life-out-fade", dest="life_out_fade", type=float, default=10.0)
    p.add_argument("--life-entry", dest="life_entry", default="")
    p.add_argument("--life-entry-fade", dest="life_entry_fade", default="")
    p.add_argument("--life-exit", dest="life_exit", default="")
    p.add_argument("--life-exit-fade", dest="life_exit_fade", default="")
    p.add_argument("--formal-ref", dest="formal_ref", default="memory", choices=list(FORMAL_REFS),
                   help="formal clock of the trajectories: absolute (s), source, output (planned, "
                        "before trimming), memory (first delayed sample .. natural end), session (live)")
    p.add_argument("--live-source-s", dest="live_source_s", type=float, default=600.0,
                   help="live + memory reference: the prospective performance length (s)")


def np_copy(x):
    import numpy as np
    return np.array(x, dtype=np.float64)


def add_live(p):
    p.add_argument("--device", default="default")
    p.add_argument("--output-device", dest="output_device", default="default")
    p.add_argument("--sr", type=int, default=44100)
    p.add_argument("--session-minutes", dest="session_minutes", type=float, default=60.0)
    p.add_argument("--gate-mode", dest="gate_mode", default="adaptive",
                   choices=["adaptive", "off"],
                   help="leakage protection of the recording (Call & Response EchoGate)")
    p.add_argument("--calib-burst", dest="calib_burst", type=int, default=1,
                   help="1 = play the 1.35 s calibration sound (left, then right) at start "
                        "(default: in Bolero the playback rarely sounds alone)")
    p.add_argument("--wait-start", dest="wait_start", type=int, default=1,
                   help="v0.6: 1 = after the checks / calibration wait for START (Praat: the "
                        "START button or Space; console: Enter) before recording begins")
    p.add_argument("--simulate", default="", help="a WAV file instead of the microphone")
    p.add_argument("--sim-out", dest="sim_out", default="")
    p.add_argument("--sim-speed", dest="sim_speed", type=float, default=1.0)
    p.add_argument("--sim-seconds", dest="sim_seconds", type=float, default=0.0)


def build_parser():
    ap = argparse.ArgumentParser(description="AudioTools Bolero Delay Machine engine")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("probe")
    p.add_argument("--out", required=True)
    p.add_argument("--live", action="store_true")
    p = sub.add_parser("devices")
    p.add_argument("--out", default="")
    p = sub.add_parser("render")
    p.add_argument("--input", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--log", default="")
    p.add_argument("--summary", default="")
    p.add_argument("--preset-name", dest="preset_name", default="")
    add_cfg(p)
    p = sub.add_parser("plan", help="v0.9: the offline plan only (pre-render information)")
    p.add_argument("--input", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--preset-name", dest="preset_name", default="")
    add_cfg(p)
    p = sub.add_parser("review", help="v0.10: the continuous-delay review (live: no input)")
    p.add_argument("--out", required=True)
    p.add_argument("--sr", type=int, default=44100)
    p.add_argument("--live", type=int, default=1)
    p.add_argument("--source-s", dest="source_s", type=float, default=0.0)
    p.add_argument("--session-minutes", dest="session_minutes", type=float, default=0.0)
    p.add_argument("--preset-name", dest="preset_name", default="")
    add_cfg(p)
    p = sub.add_parser("serve")
    p.add_argument("--session", required=True)
    p.add_argument("--preset-name", dest="preset_name", default="")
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
    p.add_argument("--out", default="", help="write the report to a file (Praat)")
    p = sub.add_parser("cleanup")
    p.add_argument("--session", required=True)
    p.add_argument("--wait", type=float, default=15.0)
    p.add_argument("--report", action="store_true")
    p = sub.add_parser("cleanup-stale")
    p.add_argument("--base", required=True)
    sub.add_parser("self-test")
    return ap


def main(argv=None):
    args = build_parser().parse_args(argv)
    fn = {"probe": cmd_probe, "devices": cmd_devices, "render": cmd_render, "serve": cmd_serve,
          "run": cmd_run, "check": cmd_check, "plan": cmd_plan, "cleanup": cmd_cleanup, "cleanup-stale": cmd_cleanup_stale,
          "self-test": cmd_self_test, "review": cmd_review}[args.cmd]
    return fn(args)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--self-test":
        sys.argv[1] = "self-test"
    if len(sys.argv) > 1 and sys.argv[1] == "launch":
        sys.exit(cmd_launch(sys.argv[2:]))
    # "<command> --args-file F": the arguments come from a file (Praat, long paths)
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
