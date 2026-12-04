"""
ddsp_neural_drawing_engine.py - DDSP Neural Drawing Synthesizer engine
Version: 0.3.1 (2026)

Part of Praat AudioTools plugin.
Author: Shai Cohen, Department of Music, Bar-Ilan University.
License: MIT.

Called by DDSPNeuralDrawingSynthesizer.praat - not run directly.

What it does
------------
Turns a gesture drawn in Praat (a pitch curve and a loudness curve, stored as
breakpoints in a plain-text gesture file) into the two conditioning signals of
a pretrained Magenta DDSP solo-instrument model - f0_hz and loudness_db - and
renders them. There is no source audio and CREPE is never run: the curves ARE
the features.

Pipeline
--------
  gesture file (breakpoints)                      GESTURE (drawing)
    -> gesture transforms (transpose, invert,     TRANSFORMATION (symbolic)
       retrograde, contour)
    -> frames at the model's feature rate         CONTROL REPRESENTATION
    -> voicing, smoothing, pitch quantization,
       glide, vibrato / perturbation, unvoiced
       pitch holding, edge tapers
    -> pretrained DDSP Autoencoder                DDSP
    -> silence gate, level, resample, WAV         SOUND

Two modes:
  --mode controls : numpy only (no TensorFlow). Writes the processed control
                    curves for display and an additive SKETCH preview WAV.
                    Fast; this is what Praat's Preview button uses. The sketch
                    is a plain harmonic tone, NOT the neural model.
  --mode synth    : full DDSP render. Model download/cache, dependency check
                    and model inference are reused from
                    ddsp_neural_revoicing_engine.py (must sit in the same
                    folder), so there is exactly one copy of that code.

Changelog
---------
  0.3.1  The relative-preset check now runs from the header, before any data
         row is parsed; in 0.3.0 the "pitch must be > 0 Hz" row check fired
         first, so the dedicated message never appeared.
  0.3.0  Gesture Library release (the library lives entirely in the Praat
         script, which converts relative presets to absolute breakpoints
         before calling the engine). The engine now refuses a relative
         preset file ("units relative") with a clear message instead of
         reading semitone offsets as Hz and 0..1 as dB.
  0.2.1  Second external review.
         * Synth crashed on an all-silent gesture (empty array in the new
           dynamics-restore stats). An all-silent gesture now writes exact
           digital silence of the full output length without running the
           model (warning nothing_voiced:silent_output_model_not_run).
         * Note release vs final tail separated: --release_ms gates the gaps
           between notes; after the LAST note the gate stays open for the
           whole --tail_ms and fades out with a raised cosine over its second
           half, instead of being cut by a 10 ms end fade.
         * The controls table carries a loudness_model_db column (what the
           model actually receives), drawn by Praat next to the drawn curve.
  0.2.0  Fixes from an external review; every item below was reproduced
         numerically on the control path before it was changed.
         * Model-aware conditioning (--conditioning instrument, default): the
           drawn dB range [silence threshold .. loudness maximum] is mapped
           affinely onto the checkpoint's own training loudness range (5th-95th
           percentile from dataset_statistics.pkl; mean +/- 1.645 sd if only
           moments are stored). The drawn curve still sets the OUTPUT level
           ("Match drawn loudness"), so drawn dynamics, model conditioning and
           output amplitude are now three separate things. Because the map
           compresses the drawn range (violin: 55 dB -> 16 dB), a per-frame
           output gain (drawn - conditioning, centred on its voiced median,
           20 ms smoothed) restores the DRAWN dynamic contour after synthesis;
           a single global gain could not (--restore_dynamics, default on). 'raw' = v0.1
           behaviour. No statistics -> raw, with a warning.
           dataset_statistics.pkl is read with a restricted unpickler (numpy
           only; any other class becomes an inert stub), so it no longer needs
           scikit-learn and cannot execute code.
         * Single-gesture mode: loudness came from motion normalised to the
           gesture's own 95th-percentile speed, so a 0.01 Hz drift was as loud
           as an octave glissando (both -15 dB, static -40 dB). Now an absolute
           saturating map m = 1 - exp(-v / motion_ref), v in semitones/s
           (--motion_ref, default 6 st/s).
         * Pitch smoothing no longer crosses pen-lift leaps: each stroke is
           smoothed on its own, so a leap is a leap (a 220->880 Hz leap at
           2.500 s used to start moving at 2.444 s). Glide in the quantised
           modes is unchanged (that is an explicit portamento control).
         * Edge taper is applied in linear amplitude instead of linearly in dB
           from the -120 dB floor; default edge 15 -> 30 ms.
         * Gate: release 0 used to DISABLE the gate; now 0 = close right after
           each note (fade only) and a negative release disables it.
         * Tail: --tail_ms (default 1000) renders extra silent-conditioning
           frames after the canvas so the model's reverb tail is not cropped.
           The output is longer than the drawn duration by that amount.
         * Preview sketch: level now follows the drawn loudness relative to
           the canvas maximum instead of always peaking at 0.7.
         * A transform with wrong arguments is skipped with a warning instead
           of aborting the render.
         * No loudness drawn: the flat default is the middle of the drawable
           range [silence threshold .. loudness max] (-42.5 dB with the form
           defaults) instead of -25 dB, which in match mode always triggered
           ~7 dB of level reduction.
         * The match-mode headroom warning is now
           match_level_reduced_by_XdB(global_gain,no_distortion): the safety
           stage is one gain for the whole file, not a compressor.
  0.1.1  Preview sketch: an all-silent gesture (every loudness point below the
         silence threshold) played at full level, because the sketch envelope
         was normalised to the loudest voiced frame and with nothing voiced
         that reference was the -120 dB floor itself. The envelope is now also
         multiplied by the voicing taper, so gaps and all-silent gestures are
         exact digital silence. DDSP synthesis was not affected (the silence
         gate already zeroed it). Reported by Shai.
  0.1    Initial release.

Honest limitations
------------------
  * The models were trained on real solo recordings. Pitch or loudness drawn
    far outside an instrument's training range still renders, but the timbre
    degrades; the stats report the model's mean training pitch when the
    checkpoint ships dataset statistics.
  * The output is the drawn duration plus --tail_ms (default 1 s) so the
    model's reverb can ring out; --tail_ms 0 restores the exact canvas length.
  * Instrument conditioning keeps dynamics inside the training range; it does
    not move pitch. Pitch far from the model's register still degrades.
  * The synthesis rate is 16 kHz. Resampling to 44.1/48 kHz adds no content
    above ~8 kHz.
"""

import argparse
import math
import os
import sys
import time
import traceback
import wave

VERSION = "0.3.1"
GESTURE_MAGIC = "ddsp_drawing_gesture"
GESTURE_FORMAT_VERSION = 1

MODELS = ["Violin", "Flute", "Flute2", "Trumpet", "Tenor_Saxophone"]
PITCH_MODES = ["continuous", "chromatic", "major", "minor", "pentatonic"]
SCALES = {
    "chromatic": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],        # natural minor
    "pentatonic": [0, 2, 4, 7, 9],           # major pentatonic
}
NOTE_NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
_NOTE_BASE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

# Used when no model is loaded (controls mode). Synth mode reads the real
# values from the checkpoint's gin config and from ddsp.spectral_ops.
DEFAULT_FRAME_RATE = 250          # DDSP solo models: 64000 samples / 1000 steps
DEFAULT_SAMPLE_RATE = 16000
DEFAULT_LD_RANGE = 120.0          # ddsp 1.6.5 spectral_ops.LD_RANGE

F0_MIN_HZ = 20.0
F0_MAX_HZ = 7000.0
SKETCH_RATE = 22050
MAX_DISPLAY_ROWS = 800

_LOG_PATH = None


def log(msg):
    """User-facing text goes to stderr and is teed to --log (runSubprocess has
    no shell, so Praat cannot redirect stderr itself)."""
    line = str(msg) + "\n"
    sys.stderr.write(line)
    sys.stderr.flush()
    if _LOG_PATH:
        try:
            with open(_LOG_PATH, "a", encoding="utf-8") as f:
                f.write(line)
        except Exception:
            pass


# ===========================================================================
# 1. GESTURE - the drawn control representation (breakpoints, not frames)
# ===========================================================================
class Curve(object):
    """Breakpoints (t, value, brk). brk[i] = 1 means the pen was lifted between
    point i-1 and point i: no line joins them. For loudness that gap is silence;
    for pitch it is a leap (the previous pitch is held, then jumps)."""

    def __init__(self, t=None, v=None, brk=None):
        self.t = list(t or [])
        self.v = list(v or [])
        self.brk = list(brk or [0] * len(self.t))
        self.normalize()

    def __len__(self):
        return len(self.t)

    def copy(self):
        return Curve(self.t, self.v, self.brk)

    def normalize(self):
        """Sort by time (stable) and collapse duplicate times, last one wins -
        the same rule the Praat canvas uses when a click replaces a point."""
        rows = sorted(zip(self.t, self.v, self.brk, range(len(self.t))),
                      key=lambda r: (r[0], r[3]))
        out = []
        for t, v, b, _ in rows:
            if out and abs(out[-1][0] - t) < 1e-9:
                out[-1] = (t, v, b)
            else:
                out.append((t, v, b))
        self.t = [r[0] for r in out]
        self.v = [r[1] for r in out]
        self.brk = [int(r[2]) for r in out]
        if self.brk:
            self.brk[0] = 1


class Gesture(object):
    def __init__(self, duration, pitch=None, loudness=None, meta=None):
        self.duration = float(duration)
        self.pitch = pitch if pitch is not None else Curve()        # Hz
        self.loudness = loudness if loudness is not None else Curve()  # dB
        self.meta = dict(meta or {})

    def copy(self):
        return Gesture(self.duration, self.pitch.copy(), self.loudness.copy(),
                       self.meta)


def _parse_numbers(line):
    parts = line.replace(",", " ").replace("\t", " ").split()
    return [float(p) for p in parts]


def read_gesture(path):
    """Read the human-readable gesture format written by the Praat canvas:

        format ddsp_drawing_gesture 1
        duration 5.0
        [PITCH]
        0.000 220.0 0        <- time_s  value  [break]
        [LOUDNESS]
        0.000 -60 0

    Also accepts two-column rows, comma separators and '#' comments, so hand
    written or externally generated gestures load too."""
    duration = None
    meta = {}
    section = None
    curves = {"pitch": ([], [], []), "loudness": ([], [], [])}
    with open(path, "r", encoding="utf-8-sig") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.split("#", 1)[0].strip()
            if not line:
                continue
            up = line.upper()
            if up in ("[PITCH]", "[LOUDNESS]"):
                if meta.get("units", "").strip().lower() == "relative":
                    raise ValueError(
                        "this is a RELATIVE gesture preset (units relative); "
                        "load it in Praat's Gesture Library, which converts "
                        "it to Hz/dB for the chosen duration and range")
                section = up[1:-1].lower()
                continue
            if section is None:
                key, _, rest = line.partition(" ")
                key = key.lower()
                if key == "duration":
                    duration = float(rest.split()[0])
                elif key:
                    meta[key] = rest.strip()
                continue
            try:
                nums = _parse_numbers(line)
            except ValueError:
                raise ValueError("gesture file line %d is not numeric: %r"
                                 % (lineno, raw.strip()))
            if len(nums) < 2:
                raise ValueError("gesture file line %d needs time and value"
                                 % lineno)
            t, v = nums[0], nums[1]
            b = int(round(nums[2])) if len(nums) > 2 else 0
            if not (math.isfinite(t) and math.isfinite(v)):
                raise ValueError("gesture file line %d is not finite" % lineno)
            if section == "pitch" and v <= 0:
                raise ValueError("gesture file line %d: pitch must be > 0 Hz"
                                 % lineno)
            ts, vs, bs = curves[section]
            ts.append(t)
            vs.append(v)
            bs.append(1 if b else 0)
    if duration is None:
        allt = curves["pitch"][0] + curves["loudness"][0]
        duration = max(allt) if allt else 0.0
    if duration <= 0:
        raise ValueError("gesture has no duration")
    g = Gesture(duration, Curve(*curves["pitch"]), Curve(*curves["loudness"]),
                meta)
    # Points outside the canvas are dropped rather than silently extending it.
    for c in (g.pitch, g.loudness):
        keep = [i for i, t in enumerate(c.t) if -1e-9 <= t <= duration + 1e-9]
        c.t = [min(max(c.t[i], 0.0), duration) for i in keep]
        c.v = [c.v[i] for i in keep]
        c.brk = [c.brk[i] for i in keep]
        c.normalize()
    return g


def write_gesture(g, path):
    lines = ["# DDSP Neural Drawing Synthesizer - gesture file",
             "# rows: time_s value break   (break=1: pen lifted before point)",
             "format %s %d" % (GESTURE_MAGIC, GESTURE_FORMAT_VERSION),
             "duration %.6f" % g.duration]
    for k, v in sorted(g.meta.items()):
        if k not in ("format", "duration"):
            lines.append("%s %s" % (k, v))
    for name, c, fmt in (("PITCH", g.pitch, "%.6f %.4f %d"),
                         ("LOUDNESS", g.loudness, "%.6f %.3f %d")):
        lines.append("[%s]" % name)
        for t, v, b in zip(c.t, c.v, c.brk):
            lines.append(fmt % (t, v, b))
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


# ===========================================================================
# 2. TRANSFORMATIONS
#    Gesture-level transforms act on breakpoints (symbolic, before rendering);
#    frame-level transforms act on the rendered pitch curve. New transforms are
#    one function plus one registry entry each.
# ===========================================================================
def hz_to_st(hz):
    return 69.0 + 12.0 * math.log(hz / 440.0, 2.0)


def st_to_hz(st):
    return 440.0 * 2.0 ** ((st - 69.0) / 12.0)


def _median(xs):
    s = sorted(xs)
    n = len(s)
    if n == 0:
        return 0.0
    return s[n // 2] if n % 2 else 0.5 * (s[n // 2 - 1] + s[n // 2])


def gx_transpose(g, semitones=0.0):
    f = 2.0 ** (float(semitones) / 12.0)
    g.pitch.v = [v * f for v in g.pitch.v]
    return g


def gx_invert(g, axis_hz=None):
    """Mirror the pitch contour. Default axis = centre of the drawn range, so
    the gesture keeps its register."""
    if not g.pitch.v:
        return g
    st = [hz_to_st(v) for v in g.pitch.v]
    c = hz_to_st(float(axis_hz)) if axis_hz else 0.5 * (min(st) + max(st))
    g.pitch.v = [st_to_hz(2.0 * c - s) for s in st]
    return g


def gx_retrograde(g):
    for c in (g.pitch, g.loudness):
        n = len(c)
        if n == 0:
            continue
        t = [g.duration - c.t[n - 1 - j] for j in range(n)]
        v = [c.v[n - 1 - j] for j in range(n)]
        # brk[j] describes the segment (j-1, j); reversed, that segment was the
        # old segment (n-1-j, n-j), whose flag lives on old point n-j.
        b = [1] + [c.brk[n - j] for j in range(1, n)]
        c.t, c.v, c.brk = t, v, b
        c.normalize()
    return g


def gx_contour(g, factor=1.0):
    """Compress (<1) or expand (>1) every interval around the median pitch."""
    if not g.pitch.v:
        return g
    st = [hz_to_st(v) for v in g.pitch.v]
    c = _median(st)
    g.pitch.v = [st_to_hz(c + float(factor) * (s - c)) for s in st]
    return g


GESTURE_TRANSFORMS = {
    "transpose": gx_transpose,
    "invert": gx_invert,
    "retrograde": gx_retrograde,
    "contour": gx_contour,
}


def fx_vibrato(ctx, rate_hz=5.5, depth_cents=25.0, delay_ms=250.0):
    """Sinusoidal vibrato that fades in after each note onset."""
    import numpy as np
    fr = ctx["frame_rate"]
    voiced = ctx["voiced"]
    since = _frames_since_onset(voiced) / fr
    ramp = np.clip((since - float(delay_ms) / 1000.0) / 0.2, 0.0, 1.0)
    phase = 2.0 * np.pi * float(rate_hz) * ctx["times"]
    ctx["st"] = ctx["st"] + ramp * (float(depth_cents) / 100.0) * np.sin(phase)


def fx_perturb(ctx, depth_cents=20.0, seed=1, speed_hz=3.0):
    """Seeded stochastic pitch drift: Gaussian noise low-passed to ~speed_hz,
    scaled to depth_cents standard deviation."""
    import numpy as np
    fr = ctx["frame_rate"]
    rng = np.random.default_rng(int(seed))
    n = ctx["st"].size
    noise = rng.standard_normal(n)
    sigma = fr / (2.0 * np.pi * max(float(speed_hz), 0.1))
    noise = _gauss_smooth(noise, sigma)
    sd = float(np.std(noise))
    if sd > 1e-12:
        ctx["st"] = ctx["st"] + (float(depth_cents) / 100.0) * noise / sd


FRAME_TRANSFORMS = {
    "vibrato": fx_vibrato,
    "perturb": fx_perturb,
}


def parse_transforms(spec):
    """'transpose 12; vibrato 5.5 30; retrograde' -> [(name, [args])].
    Unknown names are reported, not fatal."""
    out, warnings = [], []
    if not spec or spec.strip().lower() in ("", "none", "-"):
        return out, warnings
    for item in spec.split(";"):
        parts = item.replace(",", " ").replace("=", " ").split()
        if not parts:
            continue
        name = parts[0].lower()
        args = []
        for p in parts[1:]:
            try:
                args.append(float(p))
            except ValueError:
                pass   # tolerate keyword labels like "depth 30"
        if name in GESTURE_TRANSFORMS or name in FRAME_TRANSFORMS:
            out.append((name, args))
        else:
            warnings.append("unknown_transform:%s" % name)
    return out, warnings


# ===========================================================================
# 3. CONTROL RENDERING - breakpoints -> DDSP frames
# ===========================================================================
def _gauss_smooth(x, sigma_frames):
    import numpy as np
    x = np.asarray(x, dtype="float64")
    if sigma_frames < 0.5 or x.size < 3:
        return x.copy()
    r = int(math.ceil(3.0 * sigma_frames))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / float(sigma_frames)) ** 2)
    k /= k.sum()
    xp = np.pad(x, r, mode="edge")
    return np.convolve(xp, k, mode="valid")


def _boxcar(x, width):
    import numpy as np
    w = int(width)
    if w < 2 or x.size < 3:
        return x.copy()
    xp = np.pad(x, w, mode="edge")
    return np.convolve(xp, np.ones(w) / w, mode="same")[w:-w]


def _runs(mask):
    """[(start, end_exclusive), ...] of True runs."""
    import numpy as np
    m = np.asarray(mask, dtype=bool)
    if m.size == 0:
        return []
    d = np.diff(np.concatenate(([0], m.astype(np.int8), [0])))
    return list(zip(np.flatnonzero(d == 1), np.flatnonzero(d == -1)))


def _frames_since_onset(voiced):
    import numpy as np
    out = np.zeros(voiced.size)
    for a, b in _runs(voiced):
        out[a:b] = np.arange(b - a)
    return out


def _fill_from_mask(x, mask):
    """Replace values outside mask with the nearest value inside it."""
    import numpy as np
    x = np.asarray(x, dtype="float64").copy()
    idx = np.flatnonzero(mask)
    if idx.size == 0:
        return x
    pos = np.arange(x.size)
    nearest = idx[np.clip(np.searchsorted(idx, pos), 0, idx.size - 1)]
    left = idx[np.clip(np.searchsorted(idx, pos) - 1, 0, idx.size - 1)]
    pick = np.where(np.abs(pos - left) <= np.abs(nearest - pos), left, nearest)
    return x[pick]


def curve_to_frames(curve, times, to_domain=None):
    """Linear interpolation within strokes. Returns (values, on) where `on`
    marks frames inside a connected stroke. Outside strokes the value is held
    (previous point; first point before the curve starts)."""
    import numpy as np
    n = len(curve)
    if n == 0:
        return None, np.zeros(times.size, dtype=bool)
    pt = np.asarray(curve.t, dtype="float64")
    pv = np.asarray([to_domain(v) if to_domain else v for v in curve.v],
                    dtype="float64")
    pb = np.asarray(curve.brk, dtype=np.int8)
    i = np.searchsorted(pt, times, side="right")        # 0..n
    vals = np.empty(times.size)
    on = np.zeros(times.size, dtype=bool)
    before = i == 0
    vals[before] = pv[0]
    after = i == n
    vals[after] = pv[-1]
    on[after] = np.abs(times[after] - pt[-1]) < 1e-9
    mid = ~(before | after)
    j = i[mid]
    conn = pb[j] == 0
    t0, t1 = pt[j - 1], pt[j]
    frac = np.clip((times[mid] - t0) / np.maximum(t1 - t0, 1e-12), 0.0, 1.0)
    lin = pv[j - 1] + frac * (pv[j] - pv[j - 1])
    vals[mid] = np.where(conn, lin, pv[j - 1])
    on[mid] = conn
    return vals, on


def _onsets_take_next_pitch(curve, times, st, voiced):
    """Also returns the frame index of every pen-lift pitch jump, so pitch
    smoothing can treat each stroke separately."""
    import numpy as np
    pt = np.asarray(curve.t, dtype="float64")
    n = times.size
    jumps = []
    runs = _runs(voiced)
    for i in range(1, len(curve)):
        if not curve.brk[i]:
            continue
        ga = int(np.searchsorted(times, pt[i - 1], side="right"))
        gb = int(np.searchsorted(times, pt[i], side="left"))
        j = gb
        if gb > ga:
            nxt = hz_to_st(curve.v[i])
            for k, (a, b) in enumerate(runs):
                if ga <= a <= gb:
                    # Jump midway through the silence before this onset, so
                    # glide settles there - not in the previous note's tail,
                    # nor in this note's attack.
                    prev_end = runs[k - 1][1] if k > 0 else 0
                    start = max(ga, prev_end)
                    j = (start + a) // 2
                    st[j:gb] = nxt
                    break
        if 0 < j < n:
            jumps.append(int(j))
    return sorted(set(jumps))


def _smooth_segments(x, sigma, cuts):
    """Gaussian smoothing inside each segment between cut indices only."""
    out = x.copy()
    edges = [0] + list(cuts) + [x.size]
    for a, b in zip(edges[:-1], edges[1:]):
        if b > a:
            out[a:b] = _gauss_smooth(x[a:b], sigma)
    return out


def _amp_taper(ld, w, floor_db):
    """Taper in linear amplitude: 20log10(w*A + (1-w)*A_floor)."""
    import numpy as np
    a = 10.0 ** ((ld - floor_db) / 20.0)
    return floor_db + 20.0 * np.log10(1.0 + w * (a - 1.0))


def _quantize(st, mode, root_pc, hysteresis=0.15):
    """Snap to the scale with hysteresis so a line hovering on a boundary does
    not chatter between two notes."""
    import numpy as np
    pcs = sorted(set((root_pc + p) % 12 for p in SCALES[mode]))
    lo, hi = int(math.floor(np.min(st))) - 12, int(math.ceil(np.max(st))) + 12
    grid = np.array([m for m in range(lo, hi + 1) if m % 12 in pcs],
                    dtype="float64")
    out = np.empty_like(st)
    cur = None
    for k, s in enumerate(st):
        near = grid[int(np.argmin(np.abs(grid - s)))]
        if cur is None or (near != cur and
                           abs(s - cur) - abs(s - near) > hysteresis):
            cur = near
        out[k] = cur
    return out


def parse_root(name):
    s = (name or "C").strip()
    if not s:
        return 0
    base = _NOTE_BASE.get(s[0].upper())
    if base is None:
        raise ValueError("scale root must be a note name like C, F#, Bb")
    for ch in s[1:]:
        if ch in ("#", "s"):
            base += 1
        elif ch in ("b", "B"):
            base -= 1
    return base % 12


def _raised_cosine_taper(mask, edge_frames):
    """0..1 weight that ramps up at each run start and down at each run end,
    INSIDE the run (so nothing sounds before a drawn onset)."""
    import numpy as np
    w = np.zeros(mask.size)
    e = max(int(edge_frames), 1)
    for a, b in _runs(mask):
        k = np.arange(b - a, dtype="float64")
        d = np.minimum(k + 1.0, (b - a) - k)
        w[a:b] = 0.5 - 0.5 * np.cos(np.pi * np.clip(d / e, 0.0, 1.0))
    return w


def render_controls(gesture, settings, frame_rate, ld_range):
    """The core of the tool: GESTURE -> CONTROL REPRESENTATION.
    Returns a dict of frame arrays plus diagnostics."""
    import numpy as np
    warnings = []
    g = gesture.copy()
    fr = float(frame_rate)
    floor_db = -float(ld_range)

    transforms, tw = parse_transforms(settings["transforms"])
    warnings += tw
    for name, args in transforms:
        if name in GESTURE_TRANSFORMS:
            try:
                GESTURE_TRANSFORMS[name](g, *args)
            except (TypeError, ValueError):
                warnings.append("bad_transform_args:%s" % name)

    if len(g.pitch) == 0:
        raise ValueError("no pitch curve drawn - draw at least two points in "
                         "the PITCH panel")

    n = int(math.ceil(g.duration * fr - 1e-9))
    n = max(n, 2)
    times = np.arange(n) / fr

    st_raw, p_on = curve_to_frames(g.pitch, times, hz_to_st)
    gesture_mode = settings["draw_mode"] == "gesture"

    # ---- voicing ----------------------------------------------------------
    if gesture_mode:
        voiced = p_on.copy()
        ld_raw = None
    else:
        ld_raw, l_on = curve_to_frames(g.loudness, times)
        if ld_raw is None:
            # Middle of the drawable range: in "match" mode the drawn dB is an
            # absolute output target, and -25 dB (the old default) is already
            # near full scale for a violin, so it was always level-reduced.
            default_db = 0.5 * (settings["silence_threshold"]
                                + settings["loudness_max"])
            warnings.append("no_loudness_drawn:flat_%.0fdB_under_pitch"
                            % default_db)
            ld_raw = np.full(n, default_db)
            l_on = p_on.copy()
        voiced = l_on & (ld_raw >= settings["silence_threshold"])
    for a, b in _runs(voiced):                 # drop sub-12 ms fragments
        if b - a < 3:
            voiced[a:b] = False

    # A note whose onset falls inside a pitch gap (pen lifted between two
    # pitch strokes) starts on the NEXT stroke's pitch, not on the held end
    # of the previous one - otherwise it would begin on a stale note and leap.
    jumps = _onsets_take_next_pitch(g.pitch, times, st_raw, voiced)

    # ---- pitch: smoothing -> (gesture loudness) -> quantize -> glide --------
    # Smoothed per stroke: a pen-lift leap stays a leap.
    sigma_p = settings["pitch_smoothing"] / 100.0 * 0.25 * fr
    st = _smooth_segments(st_raw, sigma_p, jumps)

    if gesture_mode:
        vel = np.abs(np.gradient(st)) * fr               # semitones per second
        excl = ~voiced.copy()
        for a, b in _runs(voiced):
            excl[a] = True
            excl[b - 1] = True
        for j in jumps:                                   # leaps are not motion
            excl[max(j - 1, 0):min(j + 2, n)] = True
        vel[excl] = 0.0
        vel = _gauss_smooth(vel, 0.05 * fr)
        # Absolute, saturating: the same motion gives the same loudness in
        # every gesture (no per-gesture normalisation).
        m = 1.0 - np.exp(-vel / max(settings.get("motion_ref", 6.0), 1e-3))
        ld_raw = settings["loudness_max"] - settings["motion_depth"] * (1.0 - m)

    mode = settings["pitch_mode"]
    if mode != "continuous":
        st = _quantize(st, mode, settings["root_pc"])
        glide = settings["glide_ms"] / 1000.0 * fr
        if glide >= 2:
            half = max(int(round(glide / 2.0)), 1)
            st = _boxcar(_boxcar(st, half), half)

    ctx = {"st": st, "times": times, "voiced": voiced, "frame_rate": fr}
    for name, args in transforms:
        if name in FRAME_TRANSFORMS:
            st_before = ctx["st"]
            try:
                FRAME_TRANSFORMS[name](ctx, *args)
            except (TypeError, ValueError):
                ctx["st"] = st_before
                warnings.append("bad_transform_args:%s" % name)
    st = ctx["st"]

    # ---- unvoiced pitch: hold the previous note, switch just before the next
    # onset, so no phantom glide is rendered through a gap.
    edge = max(int(round(settings["edge_ms"] / 1000.0 * fr)), 1)
    vruns = _runs(voiced)
    if vruns:
        prev_end = 0
        first = True
        for a, b in vruns:
            if a > prev_end:
                if first:
                    st[prev_end:a] = st[a]
                else:
                    sw = max(prev_end, a - edge - 2)
                    st[prev_end:sw] = st[prev_end - 1]
                    st[sw:a] = st[a]
            first = False
            prev_end = b
        if prev_end < n:
            st[prev_end:] = st[prev_end - 1]
    else:
        warnings.append("nothing_voiced")

    f0 = np.clip(440.0 * 2.0 ** ((st - 69.0) / 12.0), F0_MIN_HZ, F0_MAX_HZ)
    if np.any(f0[voiced] >= F0_MAX_HZ - 1e-6) or np.any(f0[voiced] <= F0_MIN_HZ + 1e-6):
        warnings.append("pitch_clamped_to_%d-%dHz" % (F0_MIN_HZ, F0_MAX_HZ))

    # ---- loudness: hold into gaps, smooth, taper at voicing edges ----------
    ld = _fill_from_mask(ld_raw, voiced) if voiced.any() else ld_raw.copy()
    sigma_l = settings["loudness_smoothing"] / 100.0 * 0.25 * fr
    ld = _gauss_smooth(ld, sigma_l)
    ld = np.clip(ld, floor_db, 0.0)
    w = _raised_cosine_taper(voiced, edge)
    # Conditioning for the model: the drawn range mapped onto the
    # checkpoint's training loudness range (instrument mode), else as drawn.
    ld_map = settings.get("ld_map")
    if ld_map:
        ld_model = np.clip(ld_map[0] * ld + ld_map[1], floor_db, 0.0)
    else:
        ld_model = ld
    # Output dynamics restore (instrument mode): per-frame dB that brings the
    # rendered level back onto the DRAWN contour. Taken before the edge taper
    # (both curves share it), held into gaps, lightly smoothed, and centred on
    # its voiced median so the overall level stays with the output-level mode.
    restore = ld - ld_model
    if voiced.any():
        restore = _fill_from_mask(restore, voiced)
        restore = _gauss_smooth(restore, 0.02 * fr)
        restore = restore - float(np.median(restore[voiced]))
    else:
        restore = np.zeros(n)
    ld_model = _amp_taper(ld_model, w, floor_db)
    ld = _amp_taper(ld, w, floor_db)

    vf = f0[voiced]
    return {
        "times": times, "f0_hz": f0.astype("float32"),
        "loudness_db": ld.astype("float32"), "voiced": voiced, "taper": w,
        "loudness_model_db": ld_model.astype("float32"),
        "restore_db": restore,
        "level_ref_db": float(settings["loudness_max"]),
        "frame_rate": fr, "floor_db": floor_db, "n_frames": n,
        "duration": g.duration, "warnings": warnings,
        "n_notes": len(vruns),
        "voiced_fraction": float(voiced.mean()),
        "f0_min": float(vf.min()) if vf.size else 0.0,
        "f0_max": float(vf.max()) if vf.size else 0.0,
        "f0_median": float(np.median(vf)) if vf.size else 0.0,
        "loudness_max": float(ld[voiced].max()) if voiced.any() else floor_db,
    }


def gate_curve(voiced, frame_rate, release_ms, fade_ms=40.0, final_ms=None):
    """Frame-rate gain for the post-synthesis silence gate: 1 while voiced and
    for release_ms after each note (so the model's reverb tail survives), then
    a raised-cosine fade to true digital silence. Opens fade_ms BEFORE onsets
    so the gate never shaves an attack. release_ms = 0 closes right after
    each note (fade only); release_ms < 0 disables the gate."""
    import numpy as np
    n = voiced.size
    if release_ms < 0:
        return np.ones(n)
    rel = int(round(release_ms / 1000.0 * frame_rate))
    fade = max(int(round(fade_ms / 1000.0 * frame_rate)), 1)
    runs = _runs(voiced)
    if final_ms is None or not runs:
        open_ = np.zeros(n, dtype=bool)
        for a, b in runs:
            open_[max(0, a - fade):min(n, b + rel + fade)] = True
        return _raised_cosine_taper(open_, fade)
    # Inner notes: note release as above.
    open_ = np.zeros(n, dtype=bool)
    for a, b in runs[:-1]:
        open_[max(0, a - fade):min(n, b + rel + fade)] = True
    g = _raised_cosine_taper(open_, fade)
    # Last note: open for the whole final tail, raised-cosine fade over its
    # second half (never shorter than the note-release fade).
    # The fade always starts after the note and ends inside the buffer.
    a, b = runs[-1]
    fin = max(int(round(final_ms / 1000.0 * frame_rate)), rel)
    end = min(n, b + fin + fade)
    down = max((end - b) // 2, fade)
    last = np.zeros(n)
    s0 = max(0, a - fade)
    up = np.arange(s0, a)
    last[up] = 0.5 - 0.5 * np.cos(np.pi * (up - s0 + 1) / float(max(a - s0, 1)))
    last[a:end] = 1.0
    d0 = max(b, end - down)
    k = np.arange(d0, end)
    last[k] = 0.5 + 0.5 * np.cos(np.pi * (k - d0 + 1) / float(max(end - d0, 1)))
    return np.maximum(g, last)


def frames_to_samples(x, frame_rate, sr, n_samples):
    import numpy as np
    t_frames = np.arange(x.size) / float(frame_rate)
    t_samp = np.arange(n_samples) / float(sr)
    return np.interp(t_samp, t_frames, x)


# ===========================================================================
# 4. OUTPUT HELPERS
# ===========================================================================
def write_controls_table(ctl, path):
    """Tab-separated, decimated to <= MAX_DISPLAY_ROWS for the Praat overlay.
    Voicing transitions are always kept so gaps are drawn where they are."""
    import numpy as np
    n = ctl["n_frames"]
    step = max(1, int(math.ceil(n / float(MAX_DISPLAY_ROWS))))
    keep = np.zeros(n, dtype=bool)
    keep[::step] = True
    keep[-1] = True
    v = ctl["voiced"]
    trans = np.flatnonzero(np.diff(v.astype(np.int8)) != 0)
    keep[trans] = True
    keep[np.minimum(trans + 1, n - 1)] = True
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        lm = ctl.get("loudness_model_db", ctl["loudness_db"])
        f.write("time\tf0_hz\tloudness_db\tvoiced\tloudness_model_db\n")
        for k in np.flatnonzero(keep):
            f.write("%.5f\t%.3f\t%.3f\t%d\t%.3f\n" % (
                ctl["times"][k], ctl["f0_hz"][k], ctl["loudness_db"][k],
                int(v[k]), lm[k]))


def _write_wav16(path, audio, sr):
    import numpy as np
    a = np.clip(np.asarray(audio, dtype="float64"), -1.0, 1.0)
    pcm = (a * 32767.0).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(int(sr))
        w.writeframes(pcm.tobytes())


def render_sketch(ctl, path, sr=SKETCH_RATE):
    """Plain additive harmonic tone following the processed curves. It is an
    audition of the GESTURE (pitch, loudness, articulation), not of the model."""
    import numpy as np
    fr = ctl["frame_rate"]
    n_s = int(round(ctl["duration"] * sr))
    f0 = frames_to_samples(ctl["f0_hz"].astype("float64"), fr, sr, n_s)
    ld = ctl["loudness_db"].astype("float64")
    # Level relative to the canvas maximum (not to the loudest drawn point),
    # so a quiet gesture previews quietly.
    ref = ctl["level_ref_db"]
    amp_f = np.minimum(10.0 ** ((ld - ref) / 20.0), 1.0)
    amp = frames_to_samples(amp_f, fr, sr, n_s)
    # The voicing taper makes gaps - and an all-silent gesture - exact 0.
    amp *= frames_to_samples(ctl["taper"].astype("float64"), fr, sr, n_s)
    if not ctl["voiced"].any():
        _write_wav16(path, np.zeros(n_s), sr)
        return
    phase = 2.0 * np.pi * np.cumsum(f0) / sr
    nyq = 0.45 * sr
    out = np.zeros(n_s)
    fmin = max(float(np.min(f0)), F0_MIN_HZ)
    for k in range(1, int(min(40, nyq // fmin)) + 1):
        lim = np.clip((nyq - k * f0) / (0.05 * nyq), 0.0, 1.0)
        out += lim * np.sin(k * phase) / (k ** 1.3)
    peak = float(np.max(np.abs(out))) if out.size else 0.0
    if peak > 1e-9:
        out *= 0.7 / peak                    # tone at canvas maximum -> 0.7
    out *= amp
    _apply_end_fades(out, sr)
    _write_wav16(path, out, sr)


def _apply_end_fades(a, sr, start_ms=2.0, end_ms=10.0):
    import numpy as np
    for ms, sl in ((start_ms, "start"), (end_ms, "end")):
        m = min(int(sr * ms / 1000.0), a.size // 2)
        if m < 2:
            continue
        ramp = 0.5 - 0.5 * np.cos(np.pi * np.arange(m) / m)
        if sl == "start":
            a[:m] *= ramp
        else:
            a[-m:] *= ramp[::-1]


STATS_KEYS = [
    "status", "version", "mode", "model", "draw_mode", "pitch_mode",
    "duration_s", "output_duration_s", "frame_rate", "time_steps", "hop_size",
    "synthesis_rate", "output_sample_rate", "loudness_floor_db",
    "n_notes", "voiced_fraction", "f0_min_hz", "f0_max_hz", "f0_median_hz",
    "loudness_max_db", "model_mean_pitch_hz", "transforms",
    "conditioning", "model_loudness_lo_db", "model_loudness_hi_db",
    "conditioning_gain", "conditioning_offset_db", "model_stats_keys",
    "tail_s", "dynamics_restore_db",
    "output_level_mode", "level_gain_db", "peak_limited_db",
    "output_rms", "output_peak", "gate_release_ms",
    "model_source", "model_cache_path",
    "timing_dependencies_s", "timing_model_prepare_s", "timing_controls_s",
    "timing_inference_s", "timing_total_s", "warnings",
]


def write_stats(path, d):
    if not path:
        return
    try:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            for k in STATS_KEYS:
                v = d.get(k, "")
                f.write("%s=%s\n" % (k, "" if v is None else v))
    except Exception as e:
        log("WARNING: could not write stats file: %s" % e)


# ===========================================================================
# 5. MODEL (reused from the revoicing engine)
# ===========================================================================
def import_revoicing_engine():
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    try:
        import ddsp_neural_revoicing_engine as rev
    except ImportError as e:
        raise RuntimeError(
            "ddsp_neural_revoicing_engine.py was not found next to this "
            "engine (%s). The drawing synthesizer reuses its model download, "
            "cache and inference code. (%s)" % (here, e))
    rev._LOG_PATH = _LOG_PATH
    return rev


def model_geometry(model_dir, rev):
    """Feature frame rate, hop and sample rate as the checkpoint was trained,
    read from its operative gin config - not assumed."""
    import gin
    import ddsp.training  # noqa: F401  (registers the gin configurables)
    geo = {"warnings": []}
    with gin.unlock_config():
        gin.parse_config_file(rev._find_gin(model_dir), skip_unknown=True)
    try:
        steps = int(gin.query_parameter("F0LoudnessPreprocessor.time_steps"))
        n_samp = int(gin.query_parameter("Harmonic.n_samples"))
    except Exception:
        steps, n_samp = 1000, 64000
        geo["warnings"].append("gin_geometry_fallback_1000x64000")
    try:
        sr = int(gin.query_parameter("Harmonic.sample_rate"))
    except Exception:
        sr = DEFAULT_SAMPLE_RATE
    if n_samp % steps:
        raise RuntimeError("checkpoint hop is not an integer (%d samples / %d "
                           "steps)" % (n_samp, steps))
    hop = n_samp // steps
    geo.update(sample_rate=sr, hop=hop, frame_rate=sr / float(hop))
    try:
        enc = gin.query_parameter("Autoencoder.encoder")
        if enc is not None:
            geo["warnings"].append("model_has_audio_encoder:silent_reference_used")
    except Exception:
        pass
    return geo


class _Stub(object):
    """Stands in for any non-numpy class in dataset_statistics.pkl (e.g. the
    scikit-learn QuantileTransformer): keeps its attributes, runs no code."""
    def __init__(self, *a, **k):
        pass

    def __setstate__(self, state):
        if isinstance(state, tuple) and len(state) == 2:
            state = state[0] or state[1]
        if isinstance(state, dict):
            self.__dict__.update(state)


def read_dataset_stats(model_dir):
    """dict from dataset_statistics.pkl, or {} if absent/unreadable. Only
    numpy and plain builtins are reconstructed; everything else is a _Stub."""
    import pickle
    p = os.path.join(model_dir, "dataset_statistics.pkl")
    if not os.path.isfile(p):
        return {}

    class _Safe(pickle.Unpickler):
        def find_class(self, module, name):
            if module == "numpy" or module.startswith("numpy."):
                return super(_Safe, self).find_class(module, name)
            if module == "copyreg" and name == "_reconstructor":
                return super(_Safe, self).find_class(module, name)
            if module in ("builtins", "__builtin__") and name in (
                    "object", "dict", "list", "tuple", "set", "frozenset",
                    "float", "int", "str", "bytes", "complex", "slice"):
                return super(_Safe, self).find_class(module, name)
            return _Stub

    try:
        with open(p, "rb") as f:
            st = _Safe(f, encoding="latin1").load()
        return st if isinstance(st, dict) else {}
    except Exception as e:
        log("WARNING: could not read dataset_statistics.pkl (%s)" % e)
        return {}


def model_mean_pitch_hz(stats):
    try:
        mp = float(stats["mean_pitch"])
        return st_to_hz(mp) if mp < 200 else mp
    except Exception:
        return 0.0


def model_loudness_range(stats, lo_p=0.05, hi_p=0.95):
    """(lo_db, hi_db, source) of the training loudness, or None."""
    import numpy as np
    qt = stats.get("quantile_transform")
    try:
        q = np.asarray(getattr(qt, "quantiles_")).reshape(-1)
        r = np.asarray(getattr(qt, "references_")).reshape(-1)
        if q.size == r.size and q.size >= 2 and np.all(np.isfinite(q)):
            lo, hi = float(np.interp(lo_p, r, q)), float(np.interp(hi_p, r, q))
            if hi - lo > 3.0:
                return lo, hi, "quantiles"
    except Exception:
        pass
    try:
        m, s = float(stats["mean_loudness"]), float(stats["std_loudness"])
        if math.isfinite(m) and math.isfinite(s) and s > 0.5:
            return m - 1.645 * s, m + 1.645 * s, "mean_std"
    except Exception:
        pass
    return None


def conditioning_map(settings, rng):
    """Affine map drawn dB -> model dB: [silence threshold, loudness max] of
    the canvas onto the model's [lo, hi] training loudness."""
    hi_d = float(settings["loudness_max"])
    lo_d = float(settings["silence_threshold"])
    if hi_d - lo_d < 6.0:
        lo_d = hi_d - 40.0
    a = (rng[1] - rng[0]) / (hi_d - lo_d)
    return a, rng[0] - a * lo_d


def match_drawn_loudness(audio, ctl, sr):
    """Gain (dB) that makes the rendered sound's DDSP loudness match the drawn
    loudness over the sustained parts of the notes. Returns None if it cannot
    be measured."""
    import numpy as np
    import ddsp.spectral_ops as so
    meas = np.asarray(so.compute_loudness(audio, sample_rate=sr,
                                          frame_rate=int(ctl["frame_rate"])))
    meas = meas.reshape(-1)
    m = min(meas.size, ctl["n_frames"])
    target = ctl["loudness_db"][:m].astype("float64")
    sel = (ctl["taper"][:m] > 0.95) & (target > ctl["floor_db"] + 20.0)
    if sel.sum() < 5:
        return None
    return float(np.clip(np.median(target[sel] - meas[:m][sel]), -60.0, 60.0))


# ===========================================================================
# 6. MAIN
# ===========================================================================
def parse_args(argv=None):
    p = argparse.ArgumentParser(
        description="DDSP Neural Drawing Synthesizer engine (Praat AudioTools).")
    p.add_argument("--mode", choices=["controls", "synth"], default="synth")
    p.add_argument("--gesture", required=True)
    p.add_argument("--model", default="Violin", choices=MODELS)
    p.add_argument("--draw_mode", choices=["curves", "gesture"], default="curves")
    p.add_argument("--pitch_mode", choices=PITCH_MODES, default="continuous")
    p.add_argument("--scale_root", default="C")
    p.add_argument("--pitch_smoothing", type=float, default=10.0)
    p.add_argument("--loudness_smoothing", type=float, default=10.0)
    p.add_argument("--silence_threshold", type=float, default=-70.0)
    p.add_argument("--loudness_max", type=float, default=-15.0)
    p.add_argument("--motion_depth", type=float, default=25.0)
    p.add_argument("--glide_ms", type=float, default=30.0)
    p.add_argument("--edge_ms", type=float, default=30.0)
    p.add_argument("--release_ms", type=float, default=1200.0)
    p.add_argument("--tail_ms", type=float, default=1000.0)
    p.add_argument("--motion_ref", type=float, default=6.0)
    p.add_argument("--conditioning", choices=["instrument", "raw"],
                   default="instrument")
    p.add_argument("--restore_dynamics", choices=["on", "off"], default="on")
    p.add_argument("--transforms", default="none")
    p.add_argument("--output_level", choices=["match", "peak", "raw"],
                   default="match")
    p.add_argument("--output_rate", type=int, default=44100)
    p.add_argument("--controls_out", default="")
    p.add_argument("--preview_wav", default="")
    p.add_argument("--output", default="")
    p.add_argument("--stats", default="")
    p.add_argument("--cache_dir", default="")
    p.add_argument("--log", default="")
    return p.parse_args(argv)


def settings_from_args(a):
    return {
        "draw_mode": a.draw_mode,
        "pitch_mode": a.pitch_mode,
        "root_pc": parse_root(a.scale_root),
        "pitch_smoothing": min(max(a.pitch_smoothing, 0.0), 100.0),
        "loudness_smoothing": min(max(a.loudness_smoothing, 0.0), 100.0),
        "silence_threshold": a.silence_threshold,
        "loudness_max": a.loudness_max,
        "motion_depth": max(a.motion_depth, 0.0),
        "motion_ref": max(a.motion_ref, 0.1),
        "ld_map": None,
        "glide_ms": max(a.glide_ms, 0.0),
        "edge_ms": max(a.edge_ms, 1.0),
        "transforms": a.transforms,
    }


def main(argv=None):
    global _LOG_PATH
    t_total = time.perf_counter()
    a = parse_args(argv)
    if a.log:
        _LOG_PATH = a.log
    stats = {"status": "FAILURE", "version": VERSION, "mode": a.mode,
             "model": a.model, "draw_mode": a.draw_mode,
             "pitch_mode": a.pitch_mode, "transforms": a.transforms,
             "gate_release_ms": a.release_ms, "conditioning": "raw"}
    warnings = []
    try:
        try:
            import numpy as np
        except ImportError:
            raise RuntimeError("numpy is not installed in this Python")
        settings = settings_from_args(a)
        gesture = read_gesture(a.gesture)
        stats["duration_s"] = round(gesture.duration, 4)

        if a.mode == "controls":
            t = time.perf_counter()
            ctl = render_controls(gesture, settings, DEFAULT_FRAME_RATE,
                                  DEFAULT_LD_RANGE)
            warnings += ctl["warnings"]
            _fill_control_stats(stats, ctl)
            if a.controls_out:
                write_controls_table(ctl, a.controls_out)
            if a.preview_wav:
                render_sketch(ctl, a.preview_wav)
            stats["timing_controls_s"] = round(time.perf_counter() - t, 3)
            stats["status"] = "SUCCESS"
            return _finish(stats, warnings, t_total, a.stats, 0)

        # ---------------- synth ----------------
        if not a.output:
            raise RuntimeError("--output is required in synth mode")
        rev = import_revoicing_engine()
        t = time.perf_counter()
        missing = rev.check_dependencies()
        stats["timing_dependencies_s"] = round(time.perf_counter() - t, 3)
        if missing:
            log("ERROR: Missing Python packages (install into the SAME venv "
                "Praat uses):\n  - " + "\n  - ".join(missing))
            warnings.append("missing_dependencies: " + " ; ".join(missing))
            return _finish(stats, warnings, t_total, a.stats, 2)

        cache_dir = rev.resolve_cache_dir(a.cache_dir)
        t = time.perf_counter()
        model_dir, source = rev.ensure_model(a.model, cache_dir)
        stats["timing_model_prepare_s"] = round(time.perf_counter() - t, 3)
        stats["model_source"] = source
        stats["model_cache_path"] = model_dir
        log("Model ready (%s): %s" % (source, model_dir))

        geo = model_geometry(model_dir, rev)
        warnings += geo["warnings"]
        try:
            import ddsp.spectral_ops as so
            ld_range = float(getattr(so, "LD_RANGE", DEFAULT_LD_RANGE))
        except Exception:
            ld_range = DEFAULT_LD_RANGE
        sr, hop, fr = geo["sample_rate"], geo["hop"], geo["frame_rate"]
        stats.update(frame_rate=round(fr, 4), hop_size=hop, synthesis_rate=sr)

        dstats = read_dataset_stats(model_dir)
        stats["model_stats_keys"] = " ".join(sorted(str(k) for k in dstats))
        if a.conditioning == "instrument":
            rng = model_loudness_range(dstats)
            if rng is None:
                warnings.append("no_model_loudness_stats:raw_conditioning_used")
            else:
                settings["ld_map"] = conditioning_map(settings, rng)
                stats.update(conditioning="instrument:" + rng[2],
                             model_loudness_lo_db=round(rng[0], 2),
                             model_loudness_hi_db=round(rng[1], 2),
                             conditioning_gain=round(settings["ld_map"][0], 4),
                             conditioning_offset_db=round(settings["ld_map"][1], 2))
                log("Conditioning: drawn %.1f..%.1f dB -> model %.1f..%.1f dB (%s)"
                    % (settings["silence_threshold"], settings["loudness_max"],
                       rng[0], rng[1], rng[2]))

        t = time.perf_counter()
        ctl = render_controls(gesture, settings, fr, ld_range)
        warnings += ctl["warnings"]
        _fill_control_stats(stats, ctl)
        if a.controls_out:
            write_controls_table(ctl, a.controls_out)
        stats["timing_controls_s"] = round(time.perf_counter() - t, 3)

        if not ctl["voiced"].any():
            # Nothing to render: exact silence of the full output length,
            # without running the model.
            n_tail0 = max(int(round(max(a.tail_ms, 0.0) / 1000.0 * fr)), 0)
            out_rate = int(a.output_rate) if a.output_rate else sr
            n_sil = int(round((gesture.duration + n_tail0 / fr) * out_rate))
            import soundfile as sf
            sf.write(a.output, np.zeros(n_sil, dtype="float32"), out_rate)
            warnings.append("nothing_voiced:silent_output_model_not_run")
            stats.update(output_level_mode=a.output_level, level_gain_db=0.0,
                         peak_limited_db=0.0, output_sample_rate=out_rate,
                         output_duration_s=round(n_sil / float(out_rate), 4),
                         output_rms=0.0, output_peak=0.0,
                         tail_s=round(n_tail0 / fr, 4))
            stats["status"] = "SUCCESS"
            log("Gesture is silent everywhere - wrote %.2f s of silence." %
                (n_sil / float(out_rate)))
            return _finish(stats, warnings, t_total, a.stats, 0)

        mean_hz = model_mean_pitch_hz(dstats)
        if mean_hz > 0:
            stats["model_mean_pitch_hz"] = round(mean_hz, 1)
            if ctl["f0_median"] > 0 and abs(12 * math.log(ctl["f0_median"] / mean_hz, 2)) > 12:
                warnings.append("drawn_register_over_an_octave_from_model_mean")

        # Tail: extra frames after the canvas, pitch held, conditioning at the
        # floor, so the model's reverb can ring out instead of being cropped.
        n_draw = ctl["n_frames"]
        n_tail = max(int(round(max(a.tail_ms, 0.0) / 1000.0 * fr)), 0)
        n = n_draw + n_tail
        f0_feed = np.concatenate([ctl["f0_hz"],
                                  np.full(n_tail, ctl["f0_hz"][-1], "float32")])
        ld_feed = np.concatenate([ctl["loudness_model_db"],
                                  np.full(n_tail, ctl["floor_db"], "float32")])
        voiced_ext = np.concatenate([ctl["voiced"], np.zeros(n_tail, bool)])
        feats = {
            "f0_hz": f0_feed.astype("float32"),
            "loudness_db": ld_feed.astype("float32"),
            "f0_confidence": np.ones(n, dtype="float32"),
            "audio": np.zeros((1, n * hop), dtype="float32"),
        }
        stats["time_steps"] = n
        stats["tail_s"] = round(n_tail / fr, 4)
        t = time.perf_counter()
        log("Running pretrained DDSP model '%s' on %d control frames..."
            % (a.model, n))
        audio = rev.run_model(model_dir, feats).astype("float64")
        stats["timing_inference_s"] = round(time.perf_counter() - t, 3)

        n_out = int(round(gesture.duration * sr)) + n_tail * hop
        if audio.size < n_out:
            audio = np.pad(audio, (0, n_out - audio.size))
        audio = audio[:n_out]

        audio *= frames_to_samples(gate_curve(voiced_ext, fr, a.release_ms,
                                              final_ms=(a.tail_ms if a.tail_ms > 0
                                                        else None)),
                                   fr, sr, n_out)

        # Restore the drawn dynamic contour that instrument conditioning
        # compressed (one global gain cannot). Zero in raw conditioning.
        if settings["ld_map"] and a.restore_dynamics == "on":
            env = np.concatenate([ctl["restore_db"],
                                  np.full(n_tail, ctl["restore_db"][-1])])
            audio *= 10.0 ** (frames_to_samples(env, fr, sr, n_out) / 20.0)
            rv = ctl["restore_db"][ctl["voiced"]]
            stats["dynamics_restore_db"] = ("%.1f..%.1f" % (rv.min(), rv.max())
                                            if rv.size else "0.0..0.0")

        gain_db = 0.0
        mode = a.output_level
        if mode == "match":
            try:
                g_db = match_drawn_loudness(audio.astype("float32"), ctl, sr)
            except Exception as e:
                log("WARNING: loudness match failed (%s); using peak." % e); log(traceback.format_exc())
                g_db = None
            if g_db is None:
                warnings.append("match_unmeasurable:peak_used")
                mode = "peak"
            else:
                gain_db = g_db
                audio *= 10.0 ** (gain_db / 20.0)

        out_rate = sr
        if a.output_rate and int(a.output_rate) != sr:
            audio = rev._resample_to_rate(audio, sr, int(a.output_rate)).astype("float64")
            out_rate = int(a.output_rate)

        peak = float(np.max(np.abs(audio))) if audio.size else 0.0
        limited = 0.0
        if mode == "peak" and peak > 1e-9:
            gain_db += 20.0 * math.log10(0.95 / peak)
            audio *= 0.95 / peak
        elif peak > 0.99:
            limited = 20.0 * math.log10(peak / 0.99)
            audio *= 0.99 / peak
            gain_db -= limited
            if mode == "match" and limited > 1.0:
                warnings.append("match_level_reduced_by_%.1fdB"
                                "(global_gain,no_distortion)" % limited)
        _apply_end_fades(audio, out_rate)

        import soundfile as sf
        sf.write(a.output, audio.astype("float32"), out_rate)
        stats.update(output_level_mode=mode, level_gain_db=round(gain_db, 2),
                     peak_limited_db=round(limited, 2),
                     output_sample_rate=out_rate,
                     output_duration_s=round(audio.size / float(out_rate), 4),
                     output_rms=round(float(np.sqrt(np.mean(audio ** 2))), 5),
                     output_peak=round(float(np.max(np.abs(audio))), 5))
        stats["status"] = "SUCCESS"
        log("Done -> %s (%.2f s @ %d Hz; synthesized at %d Hz, %d frames @ %.1f fps)"
            % (a.output, audio.size / float(out_rate), out_rate, sr, n, fr))
        return _finish(stats, warnings, t_total, a.stats, 0)

    except Exception as e:
        log("ERROR:\n" + traceback.format_exc())
        warnings.append(str(e).replace("\n", " | "))
        return _finish(stats, warnings, t_total, a.stats, 1)


def _fill_control_stats(stats, ctl):
    stats.update(
        frame_rate=stats.get("frame_rate") or ctl["frame_rate"],
        time_steps=ctl["n_frames"], loudness_floor_db=ctl["floor_db"],
        n_notes=ctl["n_notes"],
        voiced_fraction=round(ctl["voiced_fraction"], 4),
        f0_min_hz=round(ctl["f0_min"], 2), f0_max_hz=round(ctl["f0_max"], 2),
        f0_median_hz=round(ctl["f0_median"], 2),
        loudness_max_db=round(ctl["loudness_max"], 2))


def _finish(stats, warnings, t_total, stats_path, code):
    stats["warnings"] = ";".join(w for w in warnings if w)
    stats["timing_total_s"] = round(time.perf_counter() - t_total, 3)
    write_stats(stats_path, stats)
    return code


if __name__ == "__main__":
    sys.exit(main())
