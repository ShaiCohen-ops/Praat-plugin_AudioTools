#!/usr/bin/env python3
# ============================================================
# Praat AudioTools Plugin
# Script:      run_model_ts.py
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     2.0 (2027)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Runs a TorchScript RAVE (.ts, nn~ export) model on a WAV file for
#   IRCAM_rave_model.praat, and reports what the model exposes.
#
#   Actions:
#     process          forward() = RAVE encode -> decode (unchanged from v1.2)
#     latent           encode() -> one latent operation -> decode() (v1.4):
#                      scale, offset, dimension gain, mute, isolate,
#                      smoothing, freeze, jitter
#     modulate         encode() -> one operation whose value follows a curve
#                      (v2.0): drawn, cyclic, stochastic, or measured from the
#                      source / its latent -> decode()
#     morph            encode() once -> two states -> latent interpolation ->
#                      decode() (v2.0)
#     recompose        encode() -> new temporal organisation of the trajectory
#                      -> decode() (v2.0): reversal, desynchronization,
#                      folding, recurrence, segment recomposition
#     diagnose         load one model, report methods / *_params buffers /
#                      sample rate / latent size; no audio processed
#     diagnose_folder  the same for every .ts file in a folder
#
#   Model metadata (best effort, nothing assumed):
#     * method names via the TorchScript module (forward, encode, decode, ...)
#     * nn~ "<method>_params" buffers = [in_channels, in_ratio,
#       out_channels, out_ratio]; encode_params gives the latent size
#       (out_channels) and the compression ratio (out_ratio)
#     * sample rate from an attribute or buffer named sr / sampling_rate /
#       sample_rate, if the export provides one
#
# Changelog v2.0:
#   - New actions modulate, morph, recompose (see compose_latent). Process and
#     Latent transform compute exactly what v1.5.3 computed.
#   - Source frames are located in the latent by measuring the encoder's share
#     of the delay when possible; descriptors, curves and time mappings use
#     source frames only. Duration changes are explicit and reported.
#   - Shared pieces of action_latent moved to calibrate_delay / guard_energy
#     (same code, same results).
#   - Latent actions stop with a message if encode() or decode() returns NaN or
#     infinite values, instead of writing them to the WAV.
#   - Parameter file: values are passed as --key=value, so small negative
#     numbers such as -1e-05 are accepted; UTF-16 files (written by Praat when
#     a path has non-Latin letters) are read.
#   - Level of the raw model output reported; warning when normalisation raises
#     a nearly silent output.
#
# Changelog v1.5.3:
#   - Default aligned output matches source duration; technical guard is
#     discarded even if the decoder generates sound during input silence.
#   - Optional preserve tail policy retains v1.5.2 behavior.
#   - Uncertain alignment retains the padded result; Freeze unchanged.
#
# Changelog v1.5.2:
#   - Automatic end padding, source-based latency estimation on an unchanged
#     reconstruction, conservative tail trimming, manual and legacy modes.
#   - Latent operations use the nominal source frame window; guard frames
#     are excluded from energy statistics, smoothing and freeze selection.
#   - Freeze uses a separate decoder warm-up/guard and its own duration.
#   - No fixed model latency or guarantee of sample-accurate alignment.
#
# Changelog v1.5.1:
#   - Energy layer draws from its own random stream derived from the Seed
#     (default_rng([seed, tag])); with the Jitter operation and Seeded
#     energy on the same seed, the two noises were identical (correlation
#     1.0). Fresh and Seeded derive it the same way, so a Fresh seed still
#     reproduces in Seeded mode. Energy results in v1.5 seeded runs change.
#   - Mute described as "set to zero in the exported latent coordinate
#     system" (not "the latent centre").
#
# Changelog v1.5:
#   - Latent energy layer after the deterministic transform
#     (encode -> transform -> optional energy -> decode): Off (default,
#     identical every run) / Seeded / Fresh each run (seed reported);
#     Jitter or Smooth drift; amount relative to each dimension's spread in
#     the encoded input (or absolute); target all / one / high-variance
#     dimensions. New operation "none" for energy on the untouched latent.
#     The eight v1.4 operations are unchanged.
#
# Changelog v1.4:
#   - Latent transform action: Sound -> encode -> operation -> decode ->
#     Sound, for models exposing encode and decode (all eight RAVE models in
#     the nn~ help folder, per the v1.3 diagnostics). Eight deterministic
#     operations that assume nothing about what a dimension means. The
#     latent is used exactly as encode() returns it (for exports with
#     latent_pca / latent_mean this is the centred, PCA-ordered space;
#     encode/decode apply and undo that themselves).
#   - Process sound (forward) unchanged.
#
# Changelog v1.3:
#   - Diagnose actions (one model, or every .ts in the models folder).
#   - Sample rate: if the model declares its rate and the input differs,
#     the input is resampled to the model rate (windowed-sinc, rational
#     ratio) and the result back to the input rate; "as is" keeps the v1.2
#     behaviour. v1.2 sent any rate straight into the model.
#   - Output written as 32-bit float WAV (was 16-bit PCM).
#   - Normalisation done once, here; IRCAM_rave_model.praat v1.3 no longer
#     applies "Scale peak: 0.99" on top. Modes now mean what they say:
#       none = untouched model output (no scaling, no clipping)
#       peak = scaled to peak 0.99 (what v1.2 delivered in EVERY mode)
#       rms  = -20 dBFS RMS, attenuated only if the peak would exceed 0.99
#   - Gain applied AFTER normalisation (in v1.2 it was applied before and
#     then cancelled by normalisation, so it had no audible effect).
#   - True latent trajectory for the figure when the model has encode():
#     a separate encode pass, written to a CSV; the audio still comes
#     from forward() exactly as before.
#   - Fast WAV I/O with numpy when available (v1.2 looped per sample in
#     Python); the stdlib path remains as a fallback for reading.
#   - Device option (cpu / auto / cuda); default cpu as before.
#   - Parameters read from a key=value file (one path argument); the
#     v1.2 command-line flags still work. Manifest with everything done.
#
# Requires: Python 3, torch; numpy recommended (fast I/O, resampling).
# ============================================================

import sys
import os
import re
import math
import struct
import traceback
import argparse
import wave
import array as _array
from pathlib import Path

VERSION = "2.0"

try:
    import numpy as np
    HAS_NUMPY = True
except ImportError:
    HAS_NUMPY = False

_error_file = None


def _crash(exc):
    tb = traceback.format_exc()
    msg = f"{type(exc).__name__}: {exc}\n\n{tb}"
    if _error_file:
        try:
            with open(_error_file, "w", encoding="utf-8") as f:
                f.write(msg)
        except Exception:
            pass
    print(msg, file=sys.stderr)
    sys.exit(1)


# =============================================================================
#  Parameters
# =============================================================================

def _bad_parameter(message):
    raise ValueError(f"Parameter not understood: {message}")


def parse_args():
    global _error_file
    p = argparse.ArgumentParser(description=f"RAVE TorchScript runner v{VERSION}")
    p.add_argument("--input", type=Path, default=None)
    p.add_argument("--output", type=Path, default=None)
    p.add_argument("--model", type=Path, default=None)
    p.add_argument("--models_dir", type=Path, default=None)
    p.add_argument("--error", type=Path, default=None)
    p.add_argument("--manifest", type=Path, default=None)
    p.add_argument("--latent_csv", type=Path, default=None)
    p.add_argument("--action", default="process", choices=["process", "latent", "modulate", "morph", "recompose",
                                                            "diagnose", "diagnose_folder"])
    p.add_argument("--latent_op", default="scale",
                   choices=["scale", "offset", "dim_gain", "mute", "isolate", "smooth", "freeze", "jitter",
                            "none"])
    p.add_argument("--latent_dim", type=int, default=0)        # 1-based; 0 = all (where allowed)
    p.add_argument("--latent_amount", type=float, default=1.5)
    p.add_argument("--smooth_ms", type=float, default=200.0)
    p.add_argument("--freeze_pos", type=float, default=0.5)
    p.add_argument("--freeze_dur", type=float, default=5.0)
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--latent_in_csv", type=Path, default=None)
    p.add_argument("--energy_mode", default="off", choices=["off", "seeded", "fresh"])
    p.add_argument("--energy_type", default="drift", choices=["jitter", "drift"])
    p.add_argument("--energy_amount", type=float, default=0.3)
    p.add_argument("--energy_smooth", type=float, default=0.5)
    p.add_argument("--energy_target", default="all", choices=["all", "one", "high_variance"])
    p.add_argument("--energy_dim", type=int, default=1)
    p.add_argument("--energy_scale", default="relative", choices=["relative", "absolute"])
    p.add_argument("--gain", type=float, default=0.0)
    p.add_argument("--normalize", default="peak", choices=["none", "peak", "rms"])
    p.add_argument("--input_shape", default="auto", choices=["auto", "BCT", "B1T", "CT"])
    p.add_argument("--out_ch", default="auto", choices=["auto", "mono", "stereo"])
    p.add_argument("--sr_mode", default="resample", choices=["resample", "as_is"])
    p.add_argument("--out_rate", default="input", choices=["input", "model"])
    p.add_argument("--device", default="cpu", choices=["cpu", "auto", "cuda"])
    p.add_argument("--latent_viz", type=int, default=1)
    p.add_argument("--boundary_mode", default="auto", choices=["auto", "manual", "legacy"])
    p.add_argument("--tail_policy", default="match", choices=["match", "preserve"])
    p.add_argument("--padding_sec", type=float, default=2.0)
    p.add_argument("--latency_ms", type=float, default=0.0)
    # v2.0: control curve (modulate, morph)
    p.add_argument("--curve", default="smooth",
                   choices=["constant", "linear", "smooth", "return", "cyclic", "random"] + list(DESCRIPTORS))
    p.add_argument("--curve_start", type=float, default=0.0)
    p.add_argument("--curve_end", type=float, default=1.0)
    p.add_argument("--curve_cycles", type=float, default=4.0)
    p.add_argument("--curve_time", type=float, default=0.2)
    p.add_argument("--mod_op", default="scale", choices=list(MOD_RULES))
    p.add_argument("--mod_from", type=float, default=1.0)
    p.add_argument("--mod_to", type=float, default=-0.25)
    for st in ("a", "b"):
        p.add_argument(f"--{st}_op", default="none", choices=list(LATENT_OPS))
        p.add_argument(f"--{st}_dim", type=int, default=1)
        p.add_argument(f"--{st}_amount", type=float, default=1.0)
        p.add_argument(f"--{st}_smooth", type=float, default=500.0)
        p.add_argument(f"--{st}_freeze", type=float, default=0.5)
    # v2.0: recomposition
    p.add_argument("--recomp_op", default="desync", choices=list(RECOMP_RULES))
    p.add_argument("--rc_dims", default="all")
    p.add_argument("--rc_reversed", default="")
    p.add_argument("--rc_spread", default="symmetric", choices=["canon", "symmetric", "random"])
    p.add_argument("--rc_shift", type=float, default=1.0)
    p.add_argument("--rc_rate", type=float, default=0.0)
    p.add_argument("--rc_develop", default="constant", choices=["constant", "grow", "return"])
    p.add_argument("--fold_len", type=float, default=2.0)
    p.add_argument("--fold_back", type=float, default=0.4)
    p.add_argument("--fold_irreg", type=float, default=0.0)
    p.add_argument("--rec_basis", default="similar", choices=["previous", "opening", "similar", "contrast"])
    p.add_argument("--rec_mode", default="replace", choices=["replace", "insert"])
    p.add_argument("--rec_count", type=int, default=4)
    p.add_argument("--rec_len", type=float, default=1.0)
    p.add_argument("--rec_variation", type=float, default=0.0)
    p.add_argument("--join_ms", type=float, default=150.0)
    p.add_argument("--seg_basis", default="latent", choices=["latent", "onset", "equal"])
    p.add_argument("--seg_len", type=float, default=0.8)
    p.add_argument("--seg_order", default="random",
                   choices=["random", "reverse", "interleave", "similar", "level"])
    p.add_argument("--seg_strength", type=float, default=1.0)
    p.add_argument("--seg_repeats", type=int, default=1)
    p.add_argument("--seg_alternate", type=int, default=0)
    p.add_argument("--control_csv", type=Path, default=None)
    p.add_argument("--map_csv", type=Path, default=None)
    p.error = _bad_parameter                       # reported in Praat, not on a hidden console
    argv = sys.argv[1:]
    if len(argv) == 1 and os.path.isfile(argv[0]):
        argv = []
        with open(sys.argv[1], "rb") as fh:
            utf16 = fh.read(2) in (b"\xff\xfe", b"\xfe\xff")
        with open(sys.argv[1], "r", encoding="utf-16" if utf16 else "utf-8") as fh:
            for line in fh:
                line = line.rstrip("\r\n")
                if "=" in line and not line.lstrip().startswith("#"):
                    k, v = line.split("=", 1)
                    if k.strip() == "error":
                        _error_file = v.strip()
                    if v.strip() != "":
                        argv.append("--" + k.strip() + "=" + v.strip())
    return p.parse_args(argv)


# =============================================================================
#  WAV I/O
# =============================================================================

def read_wav(path):
    """Return (data [channels, samples] float32 list-of-arrays or ndarray, sr)."""
    with wave.open(str(path), "rb") as w:
        nch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        raw = w.readframes(n)
    if HAS_NUMPY:
        if sw == 2:
            x = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
        elif sw == 4:
            x = np.frombuffer(raw, dtype="<i4").astype(np.float32) / 2147483648.0
        elif sw == 1:
            x = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
        elif sw == 3:
            b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3).astype(np.int32)
            v = b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)
            v = np.where(v >= 1 << 23, v - (1 << 24), v)
            x = v.astype(np.float32) / 8388608.0
        else:
            raise RuntimeError(f"Unsupported WAV sample width: {sw} bytes")
        return x.reshape(-1, nch).T.copy(), sr
    # stdlib fallback (v1.2 path)
    if sw == 2:
        arr, scale = _array.array("h", raw), 1.0 / 32768.0
    elif sw == 4:
        arr, scale = _array.array("i", raw), 1.0 / 2147483648.0
    else:
        raise RuntimeError(f"Unsupported WAV sample width without numpy: {sw} bytes")
    floats = [s * scale for s in arr]
    return [floats[c::nch] for c in range(nch)], sr


def write_wav_float(path, data, sr):
    """32-bit IEEE float WAV (format tag 3). data: ndarray [channels, samples]."""
    data = np.asarray(data, dtype=np.float32)
    nch, n = data.shape
    payload = data.T.reshape(-1).astype("<f4").tobytes()
    fmt = struct.pack("<HHIIHH", 3, nch, int(sr), int(sr) * nch * 4, nch * 4, 32)
    fact = struct.pack("<I", n)
    with open(path, "wb") as fh:
        fh.write(b"RIFF" + struct.pack("<I", 4 + (8 + len(fmt)) + (8 + 4) + (8 + len(payload))) + b"WAVE")
        fh.write(b"fmt " + struct.pack("<I", len(fmt)) + fmt)
        fh.write(b"fact" + struct.pack("<I", 4) + fact)
        fh.write(b"data" + struct.pack("<I", len(payload)) + payload)


# =============================================================================
#  Resampling (windowed sinc, rational ratio; numpy)
# =============================================================================

def resample(x, old_sr, new_sr, zeros=24, rolloff=0.945):
    """x: ndarray [channels, samples]. Polyphase windowed-sinc resampler
    (Hann-squared window, cutoff at rolloff * the lower Nyquist)."""
    if old_sr == new_sr:
        return x
    g = math.gcd(int(old_sr), int(new_sr))
    up, down = int(new_sr) // g, int(old_sr) // g
    cutoff = min(up, down) * rolloff
    width = int(math.ceil(zeros * down / cutoff))
    idx = np.arange(-width, width + down, dtype=np.float64)
    kernels = np.empty((up, idx.size))
    for i in range(up):
        t = (-i / up + idx / down) * cutoff
        t = np.clip(t, -zeros, zeros)
        win = np.cos(t * math.pi / zeros / 2) ** 2
        k = np.sinc(t) * win
        kernels[i] = k / k.sum()
    n_in = x.shape[1]
    n_out = int(up * n_in / down)
    out = np.empty((x.shape[0], n_out), dtype=np.float32)
    for c in range(x.shape[0]):
        xp = np.pad(x[c].astype(np.float64), (width, width + down), mode="edge")
        n_frames = (xp.size - idx.size) // down + 1
        frames = np.lib.stride_tricks.as_strided(
            xp, shape=(n_frames, idx.size), strides=(xp.strides[0] * down, xp.strides[0]))
        y = frames @ kernels.T                     # [n_frames, up]
        out[c] = y.reshape(-1)[:n_out]
    return out


# =============================================================================
#  Model
# =============================================================================

def load_model(path, device):
    try:
        import torch
    except ImportError:
        raise RuntimeError("torch is not installed. Install with: pip install torch")
    if not hasattr(torch.jit, "load"):
        raise RuntimeError(f"PyTorch {torch.__version__} can no longer open TorchScript (.ts) models: torch.jit.load "
                           "was removed. Install an earlier version, for example: pip install \"torch<2.16\"")
    if not Path(path).is_file():
        raise FileNotFoundError(f"Model file not found: '{path}'")
    dev = "cpu"
    if device == "cuda" or (device == "auto" and torch.cuda.is_available()):
        if not torch.cuda.is_available():
            raise RuntimeError("Device 'cuda' requested but CUDA is not available")
        dev = "cuda"
    model = torch.jit.load(str(path), map_location=dev)
    model.eval()
    return model, dev


def introspect(model):
    """Everything the TorchScript export reveals. Every probe is optional."""
    info = {"methods": [], "params": {}, "sr": None, "sr_source": "", "attributes": {},
            "buffers": [], "notes": []}
    try:
        info["methods"] = sorted(m for m in model._c._method_names() if not m.startswith("_"))
    except Exception as e:
        info["notes"].append(f"method list unavailable ({type(e).__name__})")
        info["methods"] = [m for m in ("forward", "encode", "decode") if hasattr(model, m)]
    for name in ("get_methods", "get_attributes"):
        if hasattr(model, name):
            try:
                info["attributes"][name] = str(getattr(model, name)())
            except Exception as e:
                info["notes"].append(f"{name}() failed ({type(e).__name__})")
    try:
        for bname, buf in model.named_buffers():
            info["buffers"].append(f"{bname}{list(buf.shape)}")
            m = re.match(r"^(\w+)_params$", bname)
            if m and buf.numel() == 4:
                v = [int(round(float(z))) for z in buf.flatten().tolist()]
                info["params"][m.group(1)] = {"in_ch": v[0], "in_ratio": v[1], "out_ch": v[2], "out_ratio": v[3]}
            if re.search(r"(^|[._])(sr|sampling_rate|sample_rate)$", bname) and buf.numel() == 1:
                info["sr"], info["sr_source"] = int(round(float(buf.item()))), f"buffer {bname}"
    except Exception as e:
        info["notes"].append(f"buffers unavailable ({type(e).__name__})")
    if info["sr"] is None:
        for aname in ("sr", "sampling_rate", "sample_rate"):
            if hasattr(model, aname):
                try:
                    v = getattr(model, aname)
                    v = float(v.item()) if hasattr(v, "item") else float(v)
                    if v > 0:
                        info["sr"], info["sr_source"] = int(round(v)), f"attribute {aname}"
                        break
                except Exception:
                    pass
    enc = info["params"].get("encode")
    info["latent_size"] = enc["out_ch"] if enc else None
    info["compression"] = enc["out_ratio"] if enc else None
    return info


def describe(info, name):
    lines = [f"Model: {name}",
             f"  methods:      {', '.join(info['methods']) or '(none found)'}"]
    for meth, p in sorted(info["params"].items()):
        lines.append(f"  {meth + '_params':16s} in {p['in_ch']} ch / ratio {p['in_ratio']}   "
                     f"out {p['out_ch']} ch / ratio {p['out_ratio']}")
    lines.append(f"  sample rate:  {info['sr']} Hz ({info['sr_source']})" if info["sr"]
                 else "  sample rate:  not declared by the export")
    if info["latent_size"]:
        lines.append(f"  latent:       {info['latent_size']} dimensions, one frame per "
                     f"{info['compression']} samples")
    for k, v in info["attributes"].items():
        lines.append(f"  {k}():  {v[:300]}")
    if info["buffers"]:
        lines.append(f"  buffers:      {', '.join(info['buffers'][:12])}"
                     + (" ..." if len(info["buffers"]) > 12 else ""))
    for n in info["notes"]:
        lines.append(f"  note: {n}")
    return lines


def _shape_candidates(waveform, input_shape):
    """Input tensors to try, in the same order as v1.2."""
    if input_shape == "BCT":
        return [waveform.unsqueeze(0)]
    if input_shape == "B1T":
        return [waveform.mean(dim=0, keepdim=True).unsqueeze(0)]
    if input_shape == "CT":
        return [waveform]
    return [waveform.unsqueeze(0), waveform.mean(dim=0, keepdim=True).unsqueeze(0), waveform]


def run_model(model, waveform, input_shape):
    """forward() — identical behaviour to v1.2 (same shape fallbacks)."""
    import torch

    def _unwrap(out):
        if isinstance(out, (tuple, list)):
            out = out[0]
        if out.dim() == 3:
            out = out.squeeze(0)
        elif out.dim() == 1:
            out = out.unsqueeze(0)
        elif out.dim() != 2:
            raise RuntimeError(f"Unexpected model output shape: {out.shape}")
        return out.float().cpu()

    with torch.no_grad():
        last_exc = None
        for inp in _shape_candidates(waveform, input_shape):
            try:
                return _unwrap(model(inp)), list(inp.shape)
            except Exception as e:
                last_exc = e
                if input_shape != "auto":
                    raise
        raise RuntimeError(f"Model forward pass failed on all input shapes.\nLast error: {last_exc}") from last_exc


def run_decode(model, z_np, device):
    """decode() of a [dims, frames] latent. Returns [channels, samples]."""
    import torch
    zt = torch.from_numpy(np.ascontiguousarray(z_np)).unsqueeze(0).to(device)
    with torch.no_grad():
        y = model.decode(zt)
    if isinstance(y, (tuple, list)):
        y = y[0]
    if y.dim() == 3:
        y = y.squeeze(0)
    elif y.dim() == 1:
        y = y.unsqueeze(0)
    return y.float().cpu().numpy()


def run_encode(model, waveform, input_shape):
    """encode() only, for the latent figure. Returns [latent, frames] or None."""
    import torch
    with torch.no_grad():
        for inp in _shape_candidates(waveform, input_shape):
            try:
                z = model.encode(inp)
                if isinstance(z, (tuple, list)):
                    z = z[0]
                if z.dim() == 3:
                    z = z[0]
                if z.dim() == 2:
                    return z.float().cpu().numpy()
            except Exception:
                continue
    return None


# =============================================================================
#  Latent transformations (numpy; z is [dims, frames] as returned by encode())
# =============================================================================

LATENT_OPS = {
    "scale":    "z' = amount * z (all dimensions)",
    "offset":   "z'[d] = z[d] + amount (d = chosen dimension, 0 = all)",
    "dim_gain": "z'[d] = amount * z[d] (one dimension)",
    "mute":     "z'[d] = 0 (one dimension set to zero in the exported latent coordinate system)",
    "isolate":  "only z[d] kept, every other dimension set to 0",
    "smooth":   "moving average along time, every dimension",
    "freeze":   "one latent frame held for a new duration",
    "jitter":   "z' = z + amount * N(0,1), independent per frame (seeded)",
    "none":     "latent unchanged (energy layer only)",
}


def latent_transform(z, op, dim, amount, smooth_ms, freeze_pos, freeze_dur, seed, frame_dt, rep):
    """Pure function of the encoded latent. Returns the transformed copy."""
    D, T = z.shape
    if op in ("dim_gain", "mute", "isolate") and not (1 <= dim <= D):
        raise ValueError(f"{op} needs a dimension between 1 and {D} (this model's latent size); got {dim}")
    if op == "offset" and not (0 <= dim <= D):
        raise ValueError(f"offset dimension must be 0 (all) or 1..{D}; got {dim}")
    zt = z.copy()
    d = dim - 1
    if op == "scale":
        zt = amount * z
        desc = f"all {D} dimensions x {amount:g}"
    elif op == "offset":
        if dim == 0:
            zt = z + amount
            desc = f"all {D} dimensions {amount:+g}"
        else:
            zt[d] = z[d] + amount
            desc = f"dimension {dim} {amount:+g}"
    elif op == "dim_gain":
        zt[d] = amount * z[d]
        desc = f"dimension {dim} x {amount:g}"
    elif op == "mute":
        zt[d] = 0.0
        desc = f"dimension {dim} set to zero (exported latent coordinates)"
    elif op == "isolate":
        zt = np.zeros_like(z)
        zt[d] = z[d]
        desc = f"only dimension {dim} kept"
    elif op == "smooth":
        k = max(1, int(round(smooth_ms / 1000.0 / frame_dt)))
        if k > 1:
            pad_l, pad_r = k // 2, k - 1 - k // 2
            zp = np.pad(z, ((0, 0), (pad_l, pad_r)), mode="edge")
            ker = np.ones(k) / k
            zt = np.stack([np.convolve(row, ker, mode="valid") for row in zp])
        desc = f"moving average over {k} frames ({k * frame_dt * 1000:.0f} ms)"
    elif op == "freeze":
        if not (0.0 <= freeze_pos <= 1.0) or freeze_dur <= 0:
            raise ValueError("freeze needs a position in 0..1 and a duration > 0")
        j = min(T - 1, int(round(freeze_pos * (T - 1))))
        n = max(1, int(round(freeze_dur / frame_dt)))
        zt = np.repeat(z[:, j:j + 1], n, axis=1)
        desc = f"frame {j} of {T} ({j * frame_dt:.3f} s) held for {n} frames ({n * frame_dt:.2f} s)"
        rep["freeze_time"] = round(j * frame_dt, 4)
    elif op == "none":
        desc = "unchanged"
    elif op == "jitter":
        rng = np.random.default_rng(seed)
        zt = z + amount * rng.standard_normal(z.shape)
        desc = f"Gaussian jitter, std {amount:g}, seed {seed}"
    else:
        raise ValueError(f"unknown latent operation {op}")
    rep["latent_op"] = op
    rep["latent_op_desc"] = desc
    rep["latent_rule"] = LATENT_OPS[op]
    rep["latent_dims"] = D
    rep["latent_frames_in"] = T
    rep["latent_frames_out"] = zt.shape[1]
    rep["frame_ms"] = round(frame_dt * 1000, 3)
    return zt.astype(np.float32)


ENERGY_STREAM = 0x45E7      # fixed tag that separates the energy stream


def energy_layer(zt, z_ref, mode, etype, amount, smooth, target, dim, scale, seed, frame_dt, rep):
    """Optional controlled instability AFTER the deterministic transform.

    off      -> nothing (identical result every run)
    seeded   -> variation from `seed` (reproducible)
    fresh    -> a new seed each run; the seed drawn is reported so the
                variation can be reproduced later in seeded mode
    jitter   -> independent noise per frame (grain / instability)
    drift    -> noise low-passed along time, correlation time
                tau = 0.05 s * 100 ** smooth (0.05 s .. 5 s), rescaled to
                unit variance so `amount` keeps its meaning
    relative -> per-dimension std measured on the ENCODED INPUT latent:
                z'[d,t] = z[d,t] + amount * std(z_in[d]) * noise[d,t]
    absolute -> z'[d,t] = z[d,t] + amount * noise[d,t]"""
    if mode == "off":
        rep["energy"] = "off (deterministic)"
        return zt
    if not (0.0 <= amount <= 1.0) or not (0.0 <= smooth <= 1.0):
        raise ValueError("energy amount and smoothness must be between 0 and 1")
    D, T = zt.shape
    if mode == "fresh":
        seed = int.from_bytes(os.urandom(4), "little") % 2147483646 + 1
    # Independent stream: the jitter OPERATION uses default_rng(seed); the
    # energy layer derives its own stream from the same user seed, so one
    # Seed field still reproduces everything while the two noises stay
    # uncorrelated. Fresh and Seeded derive it identically, so a seed reported
    # by a Fresh run reproduces that run in Seeded mode.
    rng = np.random.default_rng([seed, ENERGY_STREAM])
    noise = rng.standard_normal((D, T))
    tau = 0.0
    if etype == "drift":
        tau = 0.05 * (100.0 ** smooth)
        sigma = max(tau / frame_dt, 1e-6)                 # kernel width in frames
        half = int(math.ceil(3 * sigma))
        if half >= 1:
            k = np.exp(-0.5 * (np.arange(-half, half + 1) / sigma) ** 2)
            k /= k.sum()
            noise = np.stack([np.convolve(np.pad(row, half, mode="reflect"), k, mode="valid") for row in noise])
            sd = noise.std(axis=1, keepdims=True)
            noise = noise / np.where(sd > 1e-12, sd, 1.0)
    spread = z_ref.std(axis=1)
    floor = max(float(np.median(spread)) * 0.05, 1e-6)
    per_dim = np.maximum(spread, floor) if scale == "relative" else np.ones(D)
    mask = np.zeros(D)
    if target == "all":
        mask[:] = 1
        tdesc = "all dimensions"
    elif target == "one":
        if not (1 <= dim <= D):
            raise ValueError(f"energy dimension must be 1..{D}; got {dim}")
        mask[dim - 1] = 1
        tdesc = f"dimension {dim}"
    else:
        mask[spread >= np.median(spread)] = 1
        tdesc = "high-variance dimensions " + ",".join(str(i + 1) for i in np.flatnonzero(mask))
    added = (amount * per_dim * mask)[:, None] * noise
    rep["energy"] = (f"{mode} {etype}, amount {amount:g} "
                     f"({'x each dimension spread' if scale == 'relative' else 'latent units'}), "
                     f"{tdesc}" + (f", correlation time {tau:.2f} s" if etype == "drift" else "")
                     + f", seed {seed}")
    rep["energy_seed"] = seed
    rep["energy_mode"] = mode
    rep["energy_added_std"] = " ".join(f"{v:.3f}" for v in added.std(axis=1))
    return (zt + added).astype(np.float32)


def write_latent_csv(path, z, frame_dt, max_rows=800):
    if not path:
        return
    step = max(1, z.shape[1] // max_rows)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        for j in range(0, z.shape[1], step):
            fh.write(f"{j * frame_dt:.5f} " + " ".join(f"{v:.5f}" for v in z[:, j]) + "\n")


# =============================================================================
#  Post-processing
# =============================================================================

def normalise(y, mode, gain_db, report):
    """y: ndarray [channels, samples]. Normalisation first, then gain."""
    peak0 = float(np.max(np.abs(y))) if y.size else 0.0
    rms0 = float(np.sqrt(np.mean(y ** 2))) if y.size else 0.0
    report["raw_peak"], report["raw_rms"] = round(peak0, 6), round(rms0, 6)
    if mode == "peak" and peak0 > 1e-12:
        y = y * (0.99 / peak0)
        report["normalisation"] = f"peak -> 0.99 (x{0.99 / peak0:.4f})"
    elif mode == "rms" and rms0 > 1e-12:
        g = 0.1 / rms0                                     # -20 dBFS
        if peak0 * g > 0.99:
            report["rms_note"] = f"attenuated to keep the peak at 0.99 (RMS ends at " \
                                 f"{20 * math.log10(0.99 / peak0 * rms0):.1f} dBFS)"
            g = 0.99 / peak0
        y = y * g
        report["normalisation"] = f"rms -20 dBFS (x{g:.4f})"
    else:
        report["normalisation"] = "none (model output untouched)"
    if mode != "none" and y.size and rms0 < 1e-3:
        report["level_warning"] = (f"the model output was nearly silent (RMS {20 * math.log10(max(rms0, 1e-12)):.0f} "
                                   "dBFS); normalisation has raised it")
    if gain_db != 0.0:
        y = y * (10.0 ** (gain_db / 20.0))
    report["gain_db"] = gain_db
    peak = float(np.max(np.abs(y))) if y.size else 0.0
    report["peak"] = round(peak, 6)
    report["rms"] = round(float(np.sqrt(np.mean(y ** 2))) if y.size else 0.0, 6)
    if peak > 1.0:
        report["warning"] = f"peak {peak:.3f} exceeds full scale (float WAV keeps it; playback may clip)"
    return y


def channels(y, out_ch):
    if out_ch == "mono" and y.shape[0] != 1:
        return y.mean(axis=0, keepdims=True)
    if out_ch == "stereo" and y.shape[0] == 1:
        return np.repeat(y, 2, axis=0)
    return y


def write_manifest(path, items):
    if not path:
        return
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(f"version={VERSION}\n")
        for k, v in items:
            fh.write(f"{k}={v}\n")


# =============================================================================
#  Actions
# =============================================================================

def action_diagnose(args, paths):
    out_lines, items = [], []
    for p in paths:
        try:
            model, dev = load_model(p, args.device)
            info = introspect(model)
            out_lines += describe(info, Path(p).name)
            items.append(("model", f"{Path(p).name}|{','.join(info['methods'])}|{info['sr']}|"
                                   f"{info['latent_size']}|{info['compression']}"))
        except Exception as e:
            out_lines += [f"Model: {Path(p).name}", f"  FAILED TO LOAD: {type(e).__name__}: {e}"]
            items.append(("model", f"{Path(p).name}|LOAD FAILED|||"))
        out_lines.append("")
    for ln in out_lines:
        print(ln)
    items += [("report", ln) for ln in out_lines]
    write_manifest(args.manifest, items)


def pad_for_model(x, sr, info, args, rep):
    """Append technical silence, not a compositional extension."""
    if args.boundary_mode == "legacy":
        rep["boundary"] = "Legacy: no padding or latency compensation"
        return x
    if not math.isfinite(args.padding_sec) or not 0.25 <= args.padding_sec <= 30:
        raise ValueError("End padding must be between 0.25 and 30 seconds")
    if not math.isfinite(args.latency_ms) or not 0 <= args.latency_ms <= 30000:
        raise ValueError("Manual latency must be between 0 and 30000 ms")
    sec = args.padding_sec
    if args.boundary_mode == "manual":
        sec = max(sec, args.latency_ms / 1000 + 0.5)
    block = max(1, info["compression"] or 1)
    total = int(math.ceil((x.shape[1] + math.ceil(sec * sr)) / block)) * block
    pad = total - x.shape[1]
    rep["padding"] = f"{pad / sr:.3f} s appended at model rate"
    return np.pad(x, ((0, 0), (0, pad)))


def rms_envelope(x, hop):
    n = x.shape[1] // hop
    if n == 0:
        return np.empty(0)
    a = x[:, :n * hop].reshape(x.shape[0], n, hop).astype(np.float64)
    return np.sqrt(np.mean(a * a, axis=(0, 2)))


def estimate_delay(x, y, sr, guard):
    """Estimate total reconstruction lag, not encoder/decoder separately.

    Compare RMS envelopes on a fixed source interval across candidate lags.
    Reject low-information, weak, ambiguous and search-boundary estimates.
    Returns (samples or None, diagnostic). Resolution about 5 ms.
    """
    hop = max(1, round(sr * 0.005))
    a, b = rms_envelope(x, hop), rms_envelope(y, hop)
    if not np.isfinite(a).all() or not np.isfinite(b).all():
        return None, "non-finite reconstruction envelope"
    n = len(a)
    maxlag = min(max(0, (guard - round(0.1 * sr)) // hop), len(b) - n)
    if n < 40 or maxlag < 1 or a.max(initial=0) < 1e-8:
        return None, "insufficient source duration, level or guard"
    ac = a - a.mean()
    norm = np.linalg.norm(ac)
    if norm < 0.08 * np.linalg.norm(a):
        return None, "source envelope has too little variation"
    b = b[:n + maxlag]
    # FFT cross-correlation, plus running variance for Pearson normalization.
    size = 1 << (len(b) + n - 2).bit_length()
    cross = np.fft.irfft(np.fft.rfft(b, size) * np.conj(np.fft.rfft(ac, size)), size)[:maxlag + 1]
    cs = np.r_[0., np.cumsum(b)]
    cs2 = np.r_[0., np.cumsum(b * b)]
    sums = cs[n:] - cs[:-n]
    ss = cs2[n:] - cs2[:-n] - sums * sums / n
    denom = norm * np.sqrt(np.maximum(ss, 0))
    scores = np.divide(cross, denom, out=np.full_like(cross, -1.), where=denom > 1e-12)
    best = int(np.argmax(scores))
    peak = float(scores[best])
    exclusion = max(1, round(0.10 * sr / hop))
    other = scores[np.abs(np.arange(len(scores)) - best) > exclusion]
    second = float(other.max()) if other.size else -1.
    note = f"envelope r={peak:.3f}, distant alternative r={second:.3f}, candidate {best * hop / sr * 1000:.1f} ms"
    if peak < 0.55 or peak - second < 0.06 or best >= maxlag - 1:
        return None, note + "; confidence insufficient"
    return best * hop, note


def alignment_delay(args, x, reference, sr, guard, rep):
    if args.boundary_mode == "manual":
        delay = round(args.latency_ms * sr / 1000)
        rep["latency"] = f"manual {delay / sr * 1000:.1f} ms (total model delay)"
        return delay
    delay, note = estimate_delay(x, reference, sr, guard)
    rep["latency"] = (f"estimated {delay / sr * 1000:.1f} ms; " if delay is not None else "not applied; ") + note
    return delay


def align_and_keep_tail(y, delay, nominal, sr, rep, tail_policy="match"):
    """Align to source; discard technical guard by default.

    On uncertain lag or insufficient output, retain everything and report.
    Preserve policy retains the previous conservative quiet-tail trimming.
    """
    rep["tail_policy"] = tail_policy
    if delay is None or y.shape[1] < delay + nominal:
        rep["boundary"] = "Unaligned: full padded output retained (uncertain delay or insufficient output)"
        return y
    y = y[:, delay:]
    if tail_policy == "match":
        rep["boundary"] = (f"removed {delay / sr:.3f} s leading delay; "
                           f"discarded {(y.shape[1] - nominal) / sr:.3f} s beyond source window; "
                           f"matched source duration {nominal / sr:.3f} s")
        rep["duration_matched"] = True
        return y[:, :nominal]
    hop = max(1, round(sr * 0.01))
    env = rms_envelope(y, hop)
    # A partial last block is checked too; no signal is silently discarded.
    rest = y[:, len(env) * hop:]
    if rest.size:
        env = np.r_[env, np.sqrt(np.mean(rest.astype(np.float64) ** 2))]
    threshold = max(1e-9, float(env.max(initial=0)) * 0.001)
    active = np.flatnonzero(env > threshold)
    last = (int(active[-1]) + 1) * hop if active.size else 0
    end = min(y.shape[1], max(nominal, last + round(0.05 * sr)))
    # Do not trim a short quiet suffix; leave a little breathing room.
    if y.shape[1] - end < round(0.08 * sr):
        end = y.shape[1]
    rep["boundary"] = (f"removed {delay / sr:.3f} s leading delay; "
                       f"{(y.shape[1] - end) / sr:.3f} s quiet end guard; "
                       f"{max(0, end - nominal) / sr:.3f} s beyond nominal duration retained")
    if end == y.shape[1] and end > nominal + round(0.1 * sr):
        rep["boundary"] += "; tail not confidently quiet (increase padding if needed)"
    return y[:, :end]


def transform_with_guard(z, core_frames, args, dt, rep):
    """Operate on the nominal source frames; extend the operation to guard.

    Smoothing of the core uses its own edge. Energy uses core statistics
    and a core-only random draw, so guard length does not change that draw.
    Guard energy uses a separate deterministic stream, with a short boundary
    blend for drift. Guard frames are not included in the visualization.
    """
    core = z[:, :core_frames]
    kw = (args.latent_op, args.latent_dim, args.latent_amount, args.smooth_ms,
          args.freeze_pos, args.freeze_dur, args.seed, dt)
    zt = latent_transform(core, *kw, rep)
    zte = energy_layer(zt, core, args.energy_mode, args.energy_type, args.energy_amount,
                       args.energy_smooth, args.energy_target, args.energy_dim, args.energy_scale,
                       args.seed, dt, rep)
    if args.latent_op == "freeze" or core_frames == z.shape[1]:
        return core, zte, zte
    # The encoded context is kept rather than replaced by zero latent values:
    # zero is not necessarily silence and delayed source content may be here.
    tail = latent_transform(z, *kw, {})[:, core_frames:]
    if args.energy_mode != "off":
        tail = guard_energy(tail, zt, zte, core, args, dt, rep)
    return core, zte, np.concatenate((zte, tail), axis=1)


def taper_technical_guard(z_full, z, core_frames, delay, sr, dt, rep):
    """Return distant technical guard to the unmodified encoded context.

    Total lag is a conservative heuristic for how much delayed source might
    remain in the guard, not a measurement of encoder delay. If uncertain,
    keep the whole transformed guard rather than risk losing material.
    """
    if delay is None:
        rep["latent_boundary"] += "; transformed guard retained (uncertain lag)"
        return z_full
    n = z.shape[1] - core_frames
    keep = min(n, math.ceil(delay / sr / dt))
    fade = min(n - keep, max(2, math.ceil(0.05 / dt)))
    start = core_frames + keep
    if fade:
        w = (np.arange(1, fade + 1) / fade)[None, :]
        z_full[:, start:start + fade] = (1 - w) * z_full[:, start:start + fade] + w * z[:, start:start + fade]
    z_full[:, start + fade:] = z[:, start + fade:]
    rep["latent_boundary"] += f"; {keep} guard frames transformed, {fade} blended to unmodified context"
    return z_full


def decode_freeze(model, zt, dev, sr, dt, args, rep):
    """Warm up on the first held state and extend the last held state.

    Total reconstruction lag is not a decoder-only delay. No automatic
    total-delay shift is applied to a freeze. Crop to the requested duration
    after warm-up; the exact timing of decoder changes is model-dependent.
    """
    guard = max(1, math.ceil(args.padding_sec / dt))
    zz = np.pad(zt, ((0, 0), (guard, guard)), mode="edge")
    y = run_decode(model, zz, dev)
    start = round(guard * dt * sr)
    n = max(1, round(args.freeze_dur * sr))
    if y.shape[1] < start + n:
        raise RuntimeError("Decoder returned too little audio for requested Freeze duration")
    rep["latency"] = "Freeze: total model delay not used as decoder-only delay"
    rep["boundary"] = f"Freeze: {guard * dt:.3f} s held-state warm-up and guard; output {n / sr:.3f} s"
    return y[:, start:start + n]


# =============================================================================
#  v2.0  Composing transformations: control curves, modulation, state morphing,
#        recomposition. Everything below is numpy on [dims, frames] latents and
#        knows nothing about the model; compose_latent() joins it to the
#        encode / guard / latency / decode machinery shared with v1.5.3.
#
#  Window: source frame t sits at latent frame lag + t, where lag is the
#  encoder's part of the model delay when it can be measured (else 0). All
#  descriptors, curves and time mappings live on that window only; padding and
#  guard frames never enter them.
# =============================================================================

COMPOSE_ACTIONS = ("modulate", "morph", "recompose")
CURVE_STREAM, FOLD_STREAM, DESYNC_STREAM, ORDER_STREAM = 0xC0A1, 0xF01D, 0xDE51, 0x0E6D
MAX_OUTPUT_SECONDS = 1800.0
DESCRIPTORS = {
    "intensity":   "source intensity (RMS level in dB per latent frame, floor 60 dB below the maximum)",
    "flux":        "source spectral change (distance between successive level-normalised spectra)",
    "centroid":    "source spectral centroid (log frequency; interpolated across near-silence)",
    "activity":    "latent activity (speed of the encoded trajectory, each dimension divided by its spread)",
    "familiarity": "latent familiarity (closeness of each state to other moments of the whole recording)",
}


def smoothstep(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gauss_smooth(v, sigma):
    """Zero-phase Gaussian smoothing, renormalised at the edges (no padding)."""
    if sigma < 0.2:
        return np.asarray(v, dtype=np.float64)
    half = int(math.ceil(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-half, half + 1) / sigma) ** 2)
    n = len(v)
    num = np.convolve(v, k, mode="full")[half:half + n]
    return num / np.convolve(np.ones(n), k, mode="full")[half:half + n]


def spread_of(z):
    s = z.std(axis=1)
    return np.maximum(s, max(float(np.median(s)) * 0.05, 1e-6))


def need_finite(a, what):
    if not np.isfinite(a).all():
        raise RuntimeError(f"{what} contains NaN or infinite values; nothing was written")


def in_range(name, v, lo, hi):
    if not math.isfinite(v) or not lo <= v <= hi:
        raise ValueError(f"{name} must be between {lo:g} and {hi:g}; got {v:g}")


def parse_dims(text, D, what="Dimensions"):
    """'all' or '0'; '1 3 5'; '2-4'; 'not 1'. Returns sorted 0-based indices."""
    s = (text or "").strip().lower().replace(",", " ")
    if s in ("", "0", "all"):
        return list(range(D))
    negate = s.startswith("not ")
    picked = set()
    for tok in (s[4:] if negate else s).split():
        m = re.match(r"^(\d+)(?:-(\d+))?$", tok)
        if not m:
            raise ValueError(f"{what}: cannot read '{tok}'. Use all, 1 3 5, 2-4 or not 1")
        a = int(m.group(1))
        b = int(m.group(2) or a)
        if not 1 <= a <= b <= D:
            raise ValueError(f"{what}: '{tok}' is outside 1..{D} (this model has {D} latent dimensions)")
        picked.update(range(a - 1, b))
    out = [d for d in range(D) if (d in picked) != negate]
    if not out:
        raise ValueError(f"{what}: '{text}' selects no dimension of this model (it has {D})")
    return out


def dims_text(dims, D):
    return f"all {D} dimensions" if len(dims) == D else "dimension" + ("s " if len(dims) > 1 else " ") \
        + ", ".join(str(d + 1) for d in dims)


# ---- descriptors (one value per source latent frame) -------------------------

def frame_levels_db(x, n, comp):
    """RMS level per latent frame, dB re the loudest frame, floor -60."""
    m = np.zeros((x.shape[0], n * comp), dtype=np.float64)
    k = min(m.shape[1], x.shape[1])
    m[:, :k] = x[:, :k]
    rms = np.sqrt(np.mean(m.reshape(x.shape[0], n, comp) ** 2, axis=(0, 2)))
    top = rms.max(initial=0)
    return np.full(n, -60.0) if top < 1e-8 else 20 * np.log10(np.maximum(rms / top, 1e-3))


def spectral_descriptors(x, sr, n, comp):
    """(flux, onset, log centroid, audible mask) averaged into latent frames."""
    mono = x.mean(axis=0).astype(np.float64)
    N = 1 << max(6, int(round(math.log2(0.046 * sr))))
    q = max(1, int(round(comp / (0.010 * sr))))          # analysis frames per latent frame
    total = n * q
    centres = np.round((np.arange(total) + 0.5) * comp / q).astype(np.int64)
    sig = np.pad(mono, (N // 2, N // 2 + comp + 1))
    win, f = np.hanning(N), np.fft.rfftfreq(N, 1.0 / sr)
    use = f >= 40.0
    flux, onset, cent, level = (np.zeros(total) for _ in range(4))
    prev_shape = prev_mag = None
    for a in range(0, total, 1024):                       # chunks bound the memory
        c = centres[a:a + 1024]
        idx = np.minimum(c[:, None] + np.arange(N)[None, :], sig.size - 1)
        mag = np.abs(np.fft.rfft(sig[idx] * win, axis=1))[:, use]
        tot = mag.sum(axis=1)
        shape = mag / np.maximum(tot, 1e-12)[:, None]
        comp_mag = np.sqrt(mag)
        ps = np.vstack((shape[:1] if prev_shape is None else prev_shape, shape[:-1]))
        pm = np.vstack((comp_mag[:1] if prev_mag is None else prev_mag, comp_mag[:-1]))
        b = a + len(c)
        flux[a:b] = 0.5 * np.abs(shape - ps).sum(axis=1)
        onset[a:b] = np.maximum(comp_mag - pm, 0).sum(axis=1)
        cent[a:b] = np.log2(np.maximum(shape @ f[use], 40.0))
        level[a:b] = tot
        prev_shape, prev_mag = shape[-1:], comp_mag[-1:]
    loud = level > max(level.max(initial=0), 1e-12) * 10 ** (-50 / 20)
    flux = np.where(loud & np.r_[loud[:1], loud[:-1]], flux, 0.0)
    if loud.any():
        cent = np.interp(np.arange(total), np.flatnonzero(loud), cent[loud])
    r = lambda v: v.reshape(n, q).mean(axis=1)
    return r(flux), onset.reshape(n, q).max(axis=1), r(cent), loud.reshape(n, q).any(axis=1)


def latent_speed(z):
    if z.shape[1] < 2:
        return np.zeros(z.shape[1])
    return np.linalg.norm(np.gradient(z / spread_of(z)[:, None], axis=1), axis=0)


def sq_dist(a, b):
    """Squared distances between columns of a and columns of b."""
    return np.maximum((a * a).sum(0)[:, None] + (b * b).sum(0)[None, :] - 2 * a.T @ b, 0)


def latent_familiarity(z, dt):
    """Minus the mean distance to the nearest tenth of temporally separate states."""
    n = z.shape[1]
    zn = (z / spread_of(z)[:, None]).astype(np.float64)
    ref = np.unique(np.linspace(0, n - 1, min(n, 1500)).astype(int))
    sep = max(1, int(min(round(1.0 / dt), n // 10 + 1)))
    out = np.zeros(n)
    for a in range(0, n, 2048):
        t = np.arange(a, min(n, a + 2048))
        d = np.sqrt(sq_dist(zn[:, t], zn[:, ref]))
        d[np.abs(t[:, None] - ref[None, :]) < sep] = np.inf
        d.sort(axis=1)
        k = max(1, len(ref) // 10)
        near = np.where(np.isfinite(d[:, :k]), d[:, :k], np.nan)
        out[t] = -np.nanmean(near, axis=1) if np.isfinite(near).any(axis=1).all() else 0.0
    return out


def measure_descriptor(kind, x, sr, comp, z):
    """(raw values, smallest range that counts as real variation)."""
    n = z.shape[1]
    if kind == "intensity":
        return frame_levels_db(x, n, comp), 1.0
    if kind in ("flux", "centroid"):
        flux, _, cent, _ = spectral_descriptors(x, sr, n, comp)
        return (flux, 0.01) if kind == "flux" else (cent, 0.02)
    if kind == "activity":
        return latent_speed(z), 1e-4
    return latent_familiarity(z, comp / sr), 1e-4


# ---- control curve: u(t) in 0..1 --------------------------------------------

def control_curve(args, x, sr, comp, z, seed, notes):
    """Returns (u, measured) ; u = 0 is From / state A, u = 1 is To / state B.
    measured = the unsmoothed descriptor on the same 0..1 scale, or None."""
    n, dt, kind = z.shape[1], comp / sr, args.curve
    t = np.arange(n) / max(n - 1, 1)
    a, b = args.curve_start, args.curve_end
    if kind == "constant":
        notes.append("curve: constant")
        return np.zeros(n), None
    if kind in ("linear", "smooth"):
        in_range("Transition start", a, 0, 1)
        in_range("Transition end", b, 0, 1)
        if b <= a:
            raise ValueError("Transition end must be later than its start")
        u = np.clip((t - a) / (b - a), 0, 1)
        notes.append(f"curve: {'straight' if kind == 'linear' else 'smooth (s-shaped)'} transition "
                     f"from {a * n * dt:.2f} s to {b * n * dt:.2f} s, held outside it")
        return (smoothstep(u) if kind == "smooth" else u), None
    if kind == "return":
        in_range("Arrival", a, 0, 1)
        in_range("Departure back", b, 0, 1)
        if b < a:
            raise ValueError("The return must start after the arrival")
        up = smoothstep(t / a) if a > 0 else np.ones(n)
        down = smoothstep((1 - t) / (1 - b)) if b < 1 else np.ones(n)
        notes.append(f"curve: departure and return; fully arrived from {a * n * dt:.2f} s to {b * n * dt:.2f} s")
        return np.minimum(up, down), None
    if kind == "cyclic":
        in_range("Cycles", args.curve_cycles, 0.01, 10000)
        per = n / args.curve_cycles
        if per < 4:
            raise ValueError(f"{args.curve_cycles:g} cycles leave fewer than 4 latent frames per cycle; "
                             f"use at most {n / 4:.1f} for this recording and model")
        notes.append(f"curve: cyclic (raised cosine), {args.curve_cycles:g} cycles, period {per * dt:.2f} s")
        return 0.5 - 0.5 * np.cos(2 * math.pi * args.curve_cycles * t), None
    in_range("Response / change time", args.curve_time, 0, 600)
    if kind == "random":
        sigma = max(args.curve_time / dt / 2.355, 0.5)
        half = int(math.ceil(3 * sigma))
        k = np.exp(-0.5 * (np.arange(-half, half + 1) / sigma) ** 2)
        g = np.random.default_rng([seed, CURVE_STREAM]).standard_normal(n + 2 * half)
        v = np.convolve(g, k, mode="valid")
        v = np.array([0.5 * math.erf(q / math.sqrt(2)) for q in v / np.sqrt((k * k).sum())])
        lo, hi = v.min(), v.max()
        notes.append(f"curve: smooth stochastic, change time {args.curve_time:g} s, seed {seed}, "
                     "stretched so both end values are reached")
        return (v - lo) / (hi - lo) if hi - lo > 1e-9 else np.zeros(n), None
    raw, least = measure_descriptor(kind, x, sr, comp, z)
    need_finite(raw, f"The {kind} descriptor")
    v = gauss_smooth(raw, args.curve_time / dt / 2.355)
    lo, hi = np.percentile(v, [5, 95])
    notes.append(f"curve: measured from {DESCRIPTORS[kind]}")
    if hi - lo < least:
        notes.append("FALLBACK: this descriptor hardly varies in the recording, so the curve is held at its first value")
        return np.zeros(n), None
    unit = {"intensity": " dB", "centroid": " Hz"}.get(kind, "")
    show = (lambda q: 2.0 ** q) if kind == "centroid" else (lambda q: q)
    notes.append(f"  smoothed over {args.curve_time:g} s without delay (whole recording known); measured "
                 f"{show(lo):.4g}{unit} (5th percentile) -> first value, {show(hi):.4g}{unit} (95th) -> second value")
    return np.clip((v - lo) / (hi - lo), 0, 1), np.clip((raw - lo) / (hi - lo), 0, 1)


# ---- modulation --------------------------------------------------------------

MOD_RULES = {
    "scale":    ("z'[d,t] = c(t) * z[d,t], all dimensions", "scale factor"),
    "offset":   ("z'[d,t] = z[d,t] + c(t)", "offset (latent units)"),
    "dim_gain": ("z'[d,t] = c(t) * z[d,t], one dimension", "gain"),
    "mute":     ("z'[d,t] = (1 - c(t)) * z[d,t], one dimension", "mute weight"),
    "isolate":  ("z'[k,t] = (1 - c(t)) * z[k,t] for every dimension k except the chosen one", "isolation weight"),
    "smooth":   ("moving average whose window length is c(t) at every frame", "window (ms)"),
    "jitter":   ("z'[d,t] = z[d,t] + c(t) * N(0,1)", "jitter amount"),
}


def varying_average(z, width):
    """Moving average with its own window length (in frames, may be fractional)
    at every frame: interpolation between the two neighbouring whole lengths.
    A whole constant length gives exactly the static Smooth operation."""
    n = z.shape[1]
    w = np.maximum(width, 1.0)
    k0 = np.floor(w).astype(np.int64)
    f = w - k0
    pad = int(k0.max()) + 2
    cs = np.cumsum(np.pad(z.astype(np.float64), ((0, 0), (pad + 1, pad)), mode="edge"), axis=1)
    t = np.arange(n)

    def mean_of(k):
        first = t - k // 2 + pad                          # same centring as latent_transform
        return (cs[:, first + k] - cs[:, first]) / k

    return (1 - f) * mean_of(k0) + f * mean_of(k0 + 1)


def modulate(z, op, dim, c, seed, dt):
    """One latent operation with its value given per frame."""
    D, n = z.shape
    if op in ("dim_gain", "mute", "isolate") and not 1 <= dim <= D:
        raise ValueError(f"{op} needs a dimension between 1 and {D} (this model's latent size); got {dim}")
    if op == "offset" and not 0 <= dim <= D:
        raise ValueError(f"offset dimension must be 0 (all) or 1..{D}; got {dim}")
    if op == "scale":
        return z * c
    if op == "smooth":
        return varying_average(z, c / 1000.0 / dt)
    if op == "jitter":
        return z + c * np.random.default_rng(seed).standard_normal(z.shape)
    out = z.astype(np.float64)
    if op == "offset":
        if dim == 0:
            return out + c
        out[dim - 1] += c
    elif op == "dim_gain":
        out[dim - 1] *= c
    elif op == "mute":
        out[dim - 1] *= 1 - c
    elif op == "isolate":
        keep = out[dim - 1].copy()
        out *= 1 - c
        out[dim - 1] = keep
    else:
        raise ValueError(f"{op} cannot be modulated")
    return out


# ---- state morphing ----------------------------------------------------------

def state_of(z_src, z, op, dim, amount, smooth_ms, pos, seed, dt):
    """One state on the trajectory z. Freeze holds a frame of z_src for the
    length of z, so every state keeps the source length."""
    info = {}
    if op == "freeze":
        held = latent_transform(z_src, "freeze", dim, amount, smooth_ms, pos, dt, seed, dt, info)
        return np.repeat(held[:, :1], z.shape[1], axis=1), \
            f"frame at {info['freeze_time']:.2f} s held for the source duration"
    zt = latent_transform(z, op, dim, amount, smooth_ms, pos, 1.0, seed, dt, info)
    return zt, "original representation" if op == "none" else info["latent_op_desc"]


def morph(a, b, u):
    if a.shape != b.shape or a.shape[1] != len(u):
        raise ValueError(f"The two states have different lengths ({a.shape[1]} and {b.shape[1]} frames); "
                         "morphing does not stretch or cut them")
    return (1 - u) * a + u * b


# ---- recomposition -----------------------------------------------------------

def reflect(p, n):
    """Fold positions back into 0..n-1 at the edges: no wrap, no jump."""
    if n < 2:
        return np.zeros_like(p, dtype=np.float64)
    m = np.mod(np.asarray(p, dtype=np.float64), 2.0 * (n - 1))
    return np.where(m > n - 1, 2.0 * (n - 1) - m, m)


def sample_path(z, pos):
    """Trajectory read at fractional frame positions. pos: [frames] for every
    dimension alike, or [dims, frames]. Whole positions return exact frames."""
    D, n = z.shape
    P = np.broadcast_to(np.atleast_2d(pos), (D, np.shape(pos)[-1]))
    i = np.clip(np.floor(P).astype(np.int64), 0, n - 1)
    j = np.minimum(i + 1, n - 1)
    f = P - i
    r = np.arange(D)[:, None]
    return (1 - f) * z[r, i] + f * z[r, j]


def development(kind, n):
    t = np.arange(n) / max(n - 1, 1)
    if kind == "grow":
        return smoothstep(t), "growing from none at the start to full at the end"
    if kind == "return":
        return np.sin(math.pi * t) ** 2, "growing to full in the middle and back to none at the end"
    return np.ones(n), "constant"


def plan_desync(n, D, args, dt, seed, notes):
    """Source position for every dimension and output frame."""
    if D < 2:
        raise ValueError("Desynchronization needs a model with at least two latent dimensions")
    dims = parse_dims(args.rc_dims, D)
    back = parse_dims(args.rc_reversed, D, "Reversed dimensions") if args.rc_reversed.strip() else []
    in_range("Displacement (s)", args.rc_shift, 0, 600)
    in_range("Rate difference", args.rc_rate, 0, 0.9)
    m = len(dims)
    ramp = np.arange(m) / (m - 1) if m > 1 else np.ones(1)
    if args.rc_spread == "canon":
        s, r = ramp, 2 * ramp - 1 if m > 1 else ramp
        how = "canon: each selected dimension later than the previous one"
    elif args.rc_spread == "symmetric":
        s = (np.arange(m) // 2 + 1) / ((m + 1) // 2) * np.where(np.arange(m) % 2, -1.0, 1.0)
        r, how = -s, "symmetric: alternately behind and ahead of the source, increasingly far"
    else:
        rng = np.random.default_rng([seed, DESYNC_STREAM])
        s, r = rng.uniform(-1, 1, m), rng.uniform(-1, 1, m)
        how = f"seeded random displacement and rate, seed {seed}"
    env, when = development(args.rc_develop, n)
    t = np.arange(n, dtype=np.float64)
    shift, rate = np.zeros(D), np.zeros(D)
    shift[dims], rate[dims] = s * args.rc_shift / dt, r * args.rc_rate
    P = np.stack([t + env * (rate[d] * (t - (n - 1) / 2) - shift[d]) for d in range(D)])
    P = reflect(P, n)
    P[back] = (n - 1) - P[back]
    notes += [f"distribution: {how}", f"development: {when}",
              "delay per dimension (s): " + ", ".join(f"{d + 1}: {shift[d] * dt:+.2f}" for d in range(D)),
              "rate per dimension: " + ", ".join(f"{d + 1}: {1 + rate[d]:.2f}" for d in range(D)),
              "reversed: " + (dims_text(back, D) if back else "none"),
              "edges: a dimension that reaches the start or end of the recording turns back there (no wrap, no jump)"]
    return P


def fold_gain(back):
    """K in speed = 1 - K cos(phase) for which each fold retraces `back` of its length."""
    lo, hi = 1.0, 20.0
    for _ in range(60):
        k = (lo + hi) / 2
        if (math.sqrt(k * k - 1) - math.acos(1 / k)) / math.pi < back:
            lo = k
        else:
            hi = k
    return (lo + hi) / 2


def plan_fold(n, D, args, dt, seed, notes):
    in_range("Fold length (s)", args.fold_len, 1e-3, 3600)
    in_range("Fold-back", args.fold_back, 0, 1)
    in_range("Irregularity", args.fold_irreg, 0, 1)
    dims = parse_dims(args.rc_dims, D)
    per = args.fold_len / dt
    if per > n or per < 8:
        used = min(max(per, 8), n)
        notes.append(f"LIMITED: fold length {args.fold_len:g} s changed to {used * dt:.2f} s "
                     "(at least 8 latent frames, at most the recording)")
        per = used
    t = np.arange(n, dtype=np.float64)
    env, when = development(args.rc_develop, n)
    pace = np.ones(n)
    if args.fold_irreg > 0:
        g = np.random.default_rng([seed, FOLD_STREAM]).standard_normal(n + 2)
        g = gauss_smooth(g, per / 2)[1:-1]
        g = (g - g.mean()) / max(g.std(), 1e-9)
        pace = np.exp(0.5 * args.fold_irreg * np.clip(g, -2, 2))
        pace /= pace.mean()
    phase = np.r_[0.0, np.cumsum(pace[:-1])] / per
    K = fold_gain(args.fold_back) if args.fold_back > 0 else 0.0
    p = reflect(t - env * K * per / (2 * math.pi) * np.sin(2 * math.pi * phase), n)
    v = np.diff(p)
    P = np.tile(t, (D, 1))
    P[dims] = p
    notes += [f"folds: {phase[-1]:.1f} over the recording, length about {per * dt:.2f} s"
              + (f", irregular (seed {seed})" if args.fold_irreg > 0 else ""),
              f"fold-back: {args.fold_back:g} of each fold length retraced at full depth; development: {when}",
              f"applied to {dims_text(dims, D)}",
              f"measured: {100 * np.mean(v < -1e-9) if v.size else 0:.0f} percent of the time moving backwards, "
              f"speed {v.min() if v.size else 1:+.2f} to {v.max() if v.size else 1:+.2f} x source"]
    return P


def novelty(z, half):
    """Distance between the mean states just before and just after each frame."""
    zn = z / spread_of(z)[:, None]
    n = zn.shape[1]
    cs = np.cumsum(np.pad(zn.astype(np.float64), ((0, 0), (half + 1, half)), mode="edge"), axis=1)
    t = np.arange(n) + half
    before = (cs[:, t] - cs[:, t - half]) / half
    after = (cs[:, t + half] - cs[:, t]) / half
    return np.linalg.norm(after - before, axis=0)


def find_boundaries(strength, count, gap):
    """Strongest local maxima, at least `gap` frames apart and from the ends."""
    n = len(strength)
    if n < 2 * gap + 1:
        return []
    s = strength
    peak = np.r_[False, (s[1:-1] >= s[:-2]) & (s[1:-1] > s[2:]), False] & (s > max(s.max(), 1e-12) * 0.02)
    picked = []
    for i in sorted(np.flatnonzero(peak), key=lambda q: -s[q]):
        if len(picked) >= count:
            break
        if gap <= i <= n - gap and all(abs(i - q) >= gap for q in picked):
            picked.append(int(i))
    return sorted(picked)


def segment_source(x, sr, comp, z, args, notes):
    """List of (start, end) frames covering the recording."""
    n, dt = z.shape[1], comp / sr
    in_range("Segment length (s)", args.seg_len, 1e-3, 3600)
    L = args.seg_len / dt
    if L < 3 or L > n / 2:
        used = min(max(L, 3), n / 2)
        if used < 3:
            raise ValueError(f"The recording has only {n} latent frames ({n * dt:.2f} s); too short to segment")
        notes.append(f"LIMITED: mean segment length {args.seg_len:g} s changed to {used * dt:.2f} s "
                     "(at least 3 latent frames, at most half the recording)")
        L = used
    count, gap = max(1, int(round(n / L)) - 1), max(2, int(round(L / 2)))
    cuts, how = [], "equal lengths"
    if args.seg_basis == "latent":
        cuts = find_boundaries(novelty(z, max(1, int(round(L / 3)))), count, gap)
        how = "changes of latent state (mean before against mean after)"
    elif args.seg_basis == "onset":
        cuts = find_boundaries(spectral_descriptors(x, sr, n, comp)[1], count, gap)
        how = "onsets measured in the source (spectral energy increase)"
    if not cuts:
        if args.seg_basis != "equal":
            notes.append(f"FALLBACK: no boundary found from {how}; equal lengths used")
        cuts = [int(round(n * k / (count + 1))) for k in range(1, count + 1)]
        how = "equal lengths"
    edges = [0] + cuts + [n]
    segs = [(a, b) for a, b in zip(edges[:-1], edges[1:]) if b > a]
    notes.append(f"segmentation: {how}; {len(segs)} segments of "
                 f"{min(b - a for a, b in segs) * dt:.2f} to {max(b - a for a, b in segs) * dt:.2f} s")
    return segs


def assemble(z, parts, join):
    """Join trajectory parts with latent crossfades; the length is exactly the
    sum of the part lengths. Part: dict(start, len, step=+1/-1, present, mix).
    During a join each part continues along the source beyond its own edge, so
    both sides of the crossfade are real trajectory, not padding."""
    merged = []
    for p in parts:
        q = merged[-1] if merged else None
        if q and not q["mix"] and not p["mix"] and q["step"] == p["step"] \
                and p["start"] == q["start"] + q["step"] * q["len"]:
            q["len"] += p["len"]
        else:
            merged.append(dict(p))
    n, total = z.shape[1], sum(p["len"] for p in merged)
    starts = np.r_[0, np.cumsum([p["len"] for p in merged])].astype(int)
    half = [0.0] + [min(join, merged[k - 1]["len"], merged[k]["len"]) / 2 for k in range(1, len(merged))] + [0.0]
    out, pos, ids = np.zeros((z.shape[0], total)), np.zeros(total), np.zeros(total, dtype=int)
    for k, p in enumerate(merged):
        a = max(0, int(math.floor(starts[k] - half[k])))
        b = min(total, int(math.ceil(starts[k + 1] + half[k + 1])))
        t = np.arange(a, b)
        w = np.ones(len(t))
        if half[k] > 0:
            w *= smoothstep((t + 0.5 - starts[k] + half[k]) / (2 * half[k]))
        else:
            w[t < starts[k]] = 0
        if half[k + 1] > 0:
            w *= 1 - smoothstep((t + 0.5 - starts[k + 1] + half[k + 1]) / (2 * half[k + 1]))
        else:
            w[t >= starts[k + 1]] = 0
        src = reflect(p["start"] + p["step"] * (t - starts[k]), n)
        seg = sample_path(z, src)
        if p["mix"]:
            seg = (1 - p["mix"]) * seg + p["mix"] * sample_path(z, reflect(p["present"] + t - starts[k], n))
        out[:, a:b] += w * seg
        inside = (t >= starts[k]) & (t < starts[k + 1])
        pos[t[inside]], ids[t[inside]] = src[inside], k
    return out, pos, ids, len(merged) - 1


def part(start, length, step=1, present=0, mix=0.0):
    return {"start": int(start), "len": int(length), "step": step, "present": int(present), "mix": float(mix)}


def plan_recurrence(z, args, dt, notes):
    n, K = z.shape[1], args.rec_count
    in_range("Number of returns", K, 1, 200)
    in_range("Return length (s)", args.rec_len, 1e-3, 3600)
    in_range("Variation", args.rec_variation, 0, 1)
    insert = args.rec_mode == "insert"
    m = int(round(args.rec_len / dt))
    top = int(n // 3 if insert else n // (1 + 1.5 * K))
    if top < 2:
        raise ValueError(f"The recording has only {n} latent frames ({n * dt:.2f} s); too short for {K} returns")
    if not 2 <= m <= top:
        used = min(max(m, 2), top)
        notes.append(f"LIMITED: return length {args.rec_len:g} s changed to {used * dt:.2f} s "
                     f"so that {K} returns fit this recording")
        m = used
    slot = (n - m) / K
    zn = (z / spread_of(z)[:, None]).astype(np.float64)
    ctx = max(1, min(m, int(round(0.25 / dt))))
    parts, at, used_q, first_note = [], 0, [], len(notes)
    for k in range(K):
        mid = m + k * slot + (slot / 2 if insert else (slot - m) / 2)
        p = int(np.clip(round(mid), m, n - 1 if insert else n - m))
        d_text = ""
        if args.rec_basis == "previous":
            q = p - m
        elif args.rec_basis == "opening":
            q = 0
        else:
            # departure may move a little so that it happens where the
            # trajectory is nearest to (or furthest from) its own past
            room = slot / 4 if insert else max(0.0, (slot - m) / 2 - 1)
            P = np.arange(max(m, at + 1, int(p - room)), min(n - ctx, n - (1 if insert else m), int(p + room)) + 1)
            if P.size == 0:
                P = np.array([min(p, max(m, n - ctx))])
            P = P[::max(1, len(P) // 200)]
            Q = np.arange(0, P[-1] - m + 1)
            dist = sum(sq_dist(zn[:, np.minimum(P + c, n - 1)], zn[:, Q + c]) for c in range(ctx)) / ctx
            bad = np.inf if args.rec_basis == "similar" else -np.inf
            dist[Q[None, :] > P[:, None] - m] = bad
            fresh = np.ones(len(Q), dtype=bool)
            for uq in used_q:
                fresh &= np.abs(Q - uq) >= max(1, m // 2)
            trial = np.where(fresh[None, :], dist, bad)
            if np.isfinite(trial).any():
                dist = trial                              # avoid returning twice to one place
            ij = np.unravel_index(np.argmin(dist) if args.rec_basis == "similar" else np.argmax(dist), dist.shape)
            p, q = int(P[ij[0]]), int(Q[ij[1]])
            d_text = f", latent distance {math.sqrt(max(float(dist[ij]), 0)):.2f}"
        used_q.append(q)
        mix = args.rec_variation * k / (K - 1) if K > 1 else args.rec_variation
        if p > at:
            parts.append(part(at, p - at))
        parts.append(part(q, m, 1, p, mix))
        at = p if insert else p + m
        notes.append(f"  return {k + 1}: at source time {p * dt:.2f} s, back to {q * dt:.2f} s for {m * dt:.2f} s"
                     f", present mixed in {mix:.2f}{d_text}")
    if at < n:
        parts.append(part(at, n - at))
    basis = {"previous": "the segment just heard (echo)", "opening": "the opening of the recording (refrain)",
             "similar": "the most similar earlier state", "contrast": "the most different earlier state"}[args.rec_basis]
    notes.insert(first_note, f"returns: {K}, each to {basis}")
    notes.append("the present trajectory is suspended and resumes where it stopped (longer result)" if insert else
                 "each return replaces the source material of its own time span (source duration kept)")
    return parts


def plan_segments(segs, z, x, comp, args, dt, seed, notes):
    N = len(segs)
    in_range("Order strength", args.seg_strength, 0, 1)
    in_range("Repeats", args.seg_repeats, 1, 16)
    zn = z / spread_of(z)[:, None]
    natural = np.arange(N, dtype=np.float64)
    if args.seg_order == "reverse":
        rank, how = natural[::-1].copy(), "last segment first (each still runs forward)"
    elif args.seg_order == "interleave":
        order = [i // 2 if i % 2 == 0 else N - 1 - i // 2 for i in range(N)]
        how = "beginning and end interleaved, closing on the middle"
    elif args.seg_order == "similar":
        mid = np.stack([zn[:, a:b].mean(axis=1) for a, b in segs])
        left, order = set(range(1, N)), [0]
        while left:
            c = min(left, key=lambda j: (float(np.linalg.norm(mid[j] - mid[order[-1]])), j))
            order.append(c)
            left.remove(c)
        how = "similarity path: each segment followed by the most similar one not yet used"
    elif args.seg_order == "level":
        lev = frame_levels_db(x, z.shape[1], comp)
        order = sorted(range(N), key=lambda i: (lev[segs[i][0]:segs[i][1]].mean(), i))
        how = "ordered from the quietest to the loudest segment"
    else:
        rng = np.random.default_rng([seed, ORDER_STREAM])
        rank = rng.permutation(N).astype(np.float64)
        how = f"seeded permutation, seed {seed}"
    if args.seg_order in ("interleave", "similar", "level"):
        rank = np.empty(N)
        rank[order] = np.arange(N)
    s = args.seg_strength
    order = sorted(range(N), key=lambda i: ((1 - s) * natural[i] + s * rank[i], i))
    parts = []
    for i in order:
        a, b = segs[i]
        for r in range(args.seg_repeats):
            back = bool(args.seg_alternate) and r % 2 == 1
            parts.append(part(b - 1 if back else a, b - a, -1 if back else 1))
    notes += [f"order: {how}; strength {s:g} (0 = source order, 1 = the full new order)",
              "segments by source number: " + " ".join(str(i + 1) for i in order[:60]) + (" ..." if N > 60 else ""),
              f"repeats: {args.seg_repeats}" + (" (every second one runs backwards)"
                                                if args.seg_alternate and args.seg_repeats > 1 else "")]
    return parts


RECOMP_RULES = {
    "reverse": "trajectory reversal: z'[d,t] = z[d, n-1-t] for the selected dimensions, before decoding",
    "desync":  "dimensional desynchronization: z'[d,t] = z[d, p_d(t)], a separate time mapping for each dimension",
    "fold":    "temporal folding: z'[d,t] = z[d, p(t)], p'(t) = 1 - K cos(phase), so the path turns back smoothly",
    "recur":   "latent recurrence: the trajectory leaves the present, runs again through an earlier segment, returns",
    "segment": "segment recomposition: latent segments in a new order, joined by latent crossfades",
}


def recompose(z, x, sr, comp, args, seed, notes):
    """Returns (new trajectory, source positions [1 or D, frames], part ids, seams)."""
    D, n = z.shape
    dt = comp / sr
    if n < 4:
        raise ValueError(f"The recording has only {n} latent frames; too short to recompose")
    op = args.recomp_op
    if op in ("recur", "segment"):
        in_range("Transition (ms)", args.join_ms, 0, 60000)
        parts = plan_recurrence(z, args, dt, notes) if op == "recur" else \
            plan_segments(segment_source(x, sr, comp, z, args, notes), z, x, comp, args, dt, seed, notes)
        total = sum(p["len"] for p in parts) * dt
        if total > MAX_OUTPUT_SECONDS:
            raise ValueError(f"The result would last {total:.0f} s; the limit is {MAX_OUTPUT_SECONDS:.0f} s")
        out, pos, ids, seams = assemble(z, parts, args.join_ms / 1000 / dt)
        notes.append(f"joins: {seams}, latent crossfade up to {args.join_ms:g} ms (never longer than a neighbouring part)")
        return out, pos[None, :], ids, seams
    if op == "reverse":
        dims = parse_dims(args.rc_dims, D)
        P = np.tile(np.arange(n, dtype=np.float64), (D, 1))
        P[dims] = P[dims][:, ::-1]
        notes.append(f"reversed: {dims_text(dims, D)}" + ("" if len(dims) == D else "; the others keep source time"))
    elif op == "desync":
        P = plan_desync(n, D, args, dt, seed, notes)
    else:
        P = plan_fold(n, D, args, dt, seed, notes)
    return sample_path(z, P), (P[:1] if np.ptp(P, axis=0).max() == 0 else P), np.zeros(n, dtype=int), 0


# ---- joining it to the model --------------------------------------------------

def estimate_encoder_lag(x, z, core, comp, delay):
    """Encoder's share of the total delay, in latent frames: source level
    against the latent's distance from its own response to the silent padding.
    Limited to the measured total delay."""
    top = min(int(math.ceil(delay / comp)), z.shape[1] - core)
    if top < 1 or core < 8:
        return 0, "source frame t = latent frame t (total delay below one frame, or source too short)"
    level = frame_levels_db(x, core, comp)
    tail = z[:, -max(4, (z.shape[1] - core) // 3):]
    act = np.linalg.norm((z - np.median(tail, axis=1)[:, None]) / spread_of(z[:, :core])[:, None], axis=0)
    a = level - level.mean()
    best, lag = -1.0, 0
    for k in range(top + 1):
        b = act[k:k + core] - act[k:k + core].mean()
        d = float(np.linalg.norm(a) * np.linalg.norm(b))
        r = float(a @ b) / d if d > 1e-12 else -1.0
        if r > best + 1e-9:
            best, lag = r, k
    if best < 0.5:
        return 0, f"encoder lag not measurable (best r={best:.2f}); source frame t taken as latent frame t"
    return lag, f"encoder lag {lag} frames, {lag * comp} samples (source level against latent activity, r={best:.2f})"


def calibrate_delay(z, xm, sr, guard, args, rep):
    """Total model delay, from an unchanged reconstruction (never from
    transformed audio). A separate loaded decoder avoids contaminating cached
    decoder state."""
    if args.boundary_mode == "manual":
        return alignment_delay(args, xm, None, sr, guard, rep)
    try:
        ref_model, ref_dev = load_model(args.model, args.device)
        reference = run_decode(ref_model, z, ref_dev)
        del ref_model
        return alignment_delay(args, xm, reference, sr, guard, rep)
    except Exception as exc:
        rep["latency"] = f"not applied; calibration failed ({type(exc).__name__})"
        return None


def guard_energy(tail, zt, zte, core, args, dt, rep):
    """Energy for guard frames: a separate deterministic stream, blended from
    the last source frame for drift."""
    seed = (int(rep["energy_seed"]) + 104729) % 2147483647
    tail_e = energy_layer(tail, core, "seeded", args.energy_type, args.energy_amount,
                          args.energy_smooth, args.energy_target, args.energy_dim,
                          args.energy_scale, seed, dt, {})
    if args.energy_type == "drift":
        n = min(tail.shape[1], max(1, round(0.1 / dt)))
        w = np.arange(1, n + 1) / (n + 1)
        tail_e[:, :n] = tail[:, :n] + (zte[:, -1:] - zt[:, -1:]) * (1 - w) + (tail_e[:, :n] - tail[:, :n]) * w
    return tail_e


def check_state(name, op, amount, smooth_ms, pos):
    in_range(f"{name} amount", amount, -100, 100)
    in_range(f"{name} smoothing (ms)", smooth_ms, 0, 600000)
    if op == "freeze":
        in_range(f"{name} freeze position", pos, 0, 1)


def motion_report(z_in, z_out, notes, rep):
    """Objective check for jumps and for coordinates the encoder never produced."""
    s = spread_of(z_in)[:, None]
    step = lambda q: np.linalg.norm(np.diff(q / s, axis=1), axis=0).max(initial=0)
    a, b = float(step(z_in)), float(step(z_out))
    notes.append(f"largest latent step between frames: {b:.2f} (source {a:.2f}), in units of each dimension's spread")
    if b > 3 * a and b > 1:
        rep["latent_warning"] = rep.get("latent_warning", "") + f"the result contains latent jumps {b / max(a, 1e-9):.1f} times the largest source step"
    lo, hi = z_in.min(axis=1, keepdims=True), z_in.max(axis=1, keepdims=True)
    out = float(np.mean((z_out < lo - 1e-6) | (z_out > hi + 1e-6)))
    notes.append(f"coordinates outside the range this recording encodes to: {100 * out:.1f} percent")


def compose_window(zw, zf, a, x, sr, comp, args, seed, rep, notes):
    """The composed trajectory on the source window zw = zf[:, a:a+n].
    Returns (window result, full-length result with the guard treated alike or
    None when the temporal order is new, curve, measured, positions, ids)."""
    D, n = zw.shape
    dt = comp / sr
    if args.action == "recompose":
        notes.append("rule: " + RECOMP_RULES[args.recomp_op])
        out, pos, ids, _ = recompose(zw, x, sr, comp, args, seed, notes)
        rep["compose_short"] = RECOMP_RULES[args.recomp_op].split(":")[0]
        return out, None, None, None, pos, ids
    u, measured = control_curve(args, x, sr, comp, zw, seed, notes)
    uf = np.pad(u, (a, zf.shape[1] - a - n), mode="edge")
    if args.action == "modulate":
        op, v0, v1 = args.mod_op, args.mod_from, args.mod_from if args.curve == "constant" else args.mod_to
        rule, unit = MOD_RULES[op]
        for name, v in (("From value", v0), ("To value", v1)):
            in_range(name, v, *((0, 1) if op in ("mute", "isolate") else (0, 600000) if op == "smooth" else
                                (0, 100) if op == "jitter" else (-100, 100)))
        c, cf = v0 + (v1 - v0) * u, v0 + (v1 - v0) * uf
        which = "" if op in ("scale", "smooth", "jitter") else \
            ", all dimensions" if op == "offset" and args.latent_dim == 0 else f", dimension {args.latent_dim}"
        notes.insert(0, f"rule: {rule}{which}")
        notes.append(f"c(t) = {unit}: from {v0:g} to {v1:g}; actually used {c.min():.4g} to {c.max():.4g}")
        out = modulate(zw, op, args.latent_dim, c, seed, dt)
        full = modulate(zf, op, args.latent_dim, cf, seed, dt)
        rep["curve_label"] = unit
        rep["compose_short"] = f"modulation of {op}{which}, {unit} {v0:g} to {v1:g}, curve {args.curve}"
        meas = None if measured is None else v0 + (v1 - v0) * measured
    else:
        A = (args.a_op, args.a_dim, args.a_amount, args.a_smooth, args.a_freeze)
        B = (args.b_op, args.b_dim, args.b_amount, args.b_smooth, args.b_freeze)
        check_state("State A", A[0], *A[2:])
        check_state("State B", B[0], *B[2:])
        seed_b = seed + 1 if A[0] == B[0] == "jitter" else seed
        za, ta = state_of(zw, zw, *A, seed, dt)
        zb, tb = state_of(zw, zw, *B, seed_b, dt)
        out, c = morph(za, zb, u), u
        full = morph(state_of(zw, zf, *A, seed, dt)[0], state_of(zw, zf, *B, seed_b, dt)[0], uf)
        notes[:0] = ["rule: z'(t) = (1 - m(t)) * A(t) + m(t) * B(t), in the latent space, before decoding",
                     f"state A: {ta}", f"state B: {tb}",
                     "both states come from the same single encoding; lengths equal, nothing stretched or cut"]
        notes.append(f"m(t) = morphing coefficient: actually used {c.min():.3g} to {c.max():.3g}, "
                     f"mean {c.mean():.3g}")
        if A == B:
            notes.append("note: states A and B are identical, so the morph has no effect")
        rep["curve_label"] = "m (0 = A, 1 = B)"
        rep["compose_short"] = f"morph {ta} -> {tb}, curve {args.curve}"
        meas = measured
    full = np.array(full, dtype=np.float64)
    full[:, a:a + n] = out
    return out, full, c, meas, None, None


def resolve_seed(args, rep):
    """One Seed field repeats the whole run, so "new each run" draws one seed
    for everything random: curve, time organisation, jitter, energy, and the
    random numbers that RAVE exports draw inside encode() and decode()."""
    import torch
    if args.seed < 0:
        raise ValueError("Seed must be 0 (new each run) or a positive whole number")
    args.fresh_energy = args.energy_mode == "fresh"
    args.fresh = args.seed == 0 or args.fresh_energy
    if args.fresh:
        args.seed = int.from_bytes(os.urandom(4), "little") % 2147483645 + 1
    if args.fresh_energy:
        args.energy_mode = "seeded"
    rep["seed_used"] = args.seed
    torch.manual_seed(args.seed)


def compose_latent(model, dev, z, xm, xp, comp, sr, args, rep):
    """Latent modulation / morphing / recomposition with the v1.5.3 guard and
    latency handling. Returns (source window, composed window, audio)."""
    dt, legacy, total = comp / sr, args.boundary_mode == "legacy", z.shape[1]
    core = total if legacy else min(total, max(1, math.ceil(xm.shape[1] / comp)))
    if core * dt > MAX_OUTPUT_SECONDS:
        raise ValueError(f"Latent composition is limited to {MAX_OUTPUT_SECONDS:.0f} s of sound")
    notes, delay, a = [], None, 0
    if legacy:
        rep["latency"], lag_note = "Legacy: not estimated", "source frame t taken as latent frame t"
    else:
        delay = calibrate_delay(z, xm, sr, xp.shape[1] - xm.shape[1], args, rep)
        lag_note = "encoder lag not separated (total delay unknown); source frame t taken as latent frame t"
        if delay is not None:
            a, lag_note = estimate_encoder_lag(xm, z, core, comp, delay)
    static_twin = args.action == "modulate" and args.curve == "constant" and \
        (args.mod_op not in ("mute", "isolate") or args.mod_from == 1)
    if static_twin or (args.action == "modulate" and args.curve == "constant"):
        a, lag_note = 0, "constant value: same frame window as Latent transform"
    seed = args.seed
    zw = z[:, a:a + core]
    curve = measured = pos = ids = full = None
    if static_twin:
        twin = argparse.Namespace(**vars(args))
        twin.latent_op, twin.latent_amount = args.mod_op, args.mod_from
        twin.smooth_ms = args.mod_from if args.mod_op == "smooth" else args.smooth_ms
        in_range("From value", args.mod_from, 0 if args.mod_op in ("smooth", "jitter") else -100,
                 600000 if args.mod_op == "smooth" else 100)
        zw, zte, full = transform_with_guard(z, core, twin, dt, rep)
        curve = np.full(core, args.mod_from)
        rep["curve_label"] = MOD_RULES[args.mod_op][1]
        rep["compose_short"] = f"constant {rep['latent_op_desc']}"
        notes += [f"rule: {rep['latent_rule']}", f"constant value: {rep['latent_op_desc']}; identical to Latent transform"]
    else:
        zt, full, curve, measured, pos, ids = compose_window(zw, z, a, xm, sr, comp, args, seed, rep, notes)
        need_finite(zt, "The composed latent")
        zte = energy_layer(zt, zw, args.energy_mode, args.energy_type, args.energy_amount, args.energy_smooth,
                           args.energy_target, args.energy_dim, args.energy_scale, seed, dt, rep)
        head, tail = z[:, :a], z[:, a + core:]
        if full is not None:
            head, tail = full[:, :a], full[:, a + core:]
        elif not legacy:
            # new temporal order: warm the decoder up on the first composed
            # state, leave the last one smoothly into the encoded padding
            head = np.repeat(zt[:, :1], a, axis=1)
            w = smoothstep(np.arange(1, tail.shape[1] + 1) / max(2, round(0.1 / dt)))
            tail = (1 - w) * zt[:, -1:] + w * tail
        if args.energy_mode != "off" and tail.shape[1]:
            tail = guard_energy(tail, zt, zte, zw, args, dt, rep)
        full = np.concatenate((head, zte, tail), axis=1)
    need_finite(full, "The composed latent")
    full, n_out = full.astype(np.float32), zte.shape[1]
    rep["latent_boundary"] = f"{core} source frames from latent frame {a}; {total - core} technical frames; {lag_note}"
    if pos is None and not legacy:
        full = taper_technical_guard(full, z, core, delay, sr, dt, rep)
    nominal = xm.shape[1] + (n_out - core) * comp
    y = run_decode(model, full, dev)
    if not legacy:
        y = align_and_keep_tail(y, delay, nominal, sr, rep, args.tail_policy)
        if n_out != core:
            rep["boundary"] = rep["boundary"].replace("source window", "composed window") \
                .replace("matched source duration", "composed duration")
    if args.fresh_energy:
        rep["energy"] = rep["energy"].replace("seeded", "fresh", 1)
        rep["energy_mode"] = "fresh"
    motion_report(zw, zte, notes, rep)
    notes.append(f"seed: {args.seed}" + (" (drawn for this run; enter it in the Seed field, Variation Off or Seeded, "
                                         "to repeat it)" if args.fresh else ""))
    notes.append(f"duration: {xm.shape[1] / sr:.2f} s in, {nominal / sr:.2f} s composed"
                 + (" (source duration kept)" if n_out == core else " (changed by the operation)"))
    notes.append("repeatability: the seed fixes the latent operation and starts the model's own random numbers; "
                 "a GPU or another computer may still differ")
    rep["compose_notes"], rep["nominal_samples"] = notes, nominal
    write_curves(args, curve, measured, pos, ids, dt, rep)
    return zw, zte, y


def write_curves(args, curve, measured, pos, ids, dt, rep):
    """Figure data: the very arrays used above, thinned to about 1000 rows."""
    if curve is not None and args.control_csv:
        step = max(1, len(curve) // 1000)
        m = curve if measured is None else measured
        rep["curve_measured"] = int(measured is not None)
        with open(args.control_csv, "w", encoding="utf-8", newline="\n") as fh:
            for j in range(0, len(curve), step):
                fh.write(f"{j * dt:.5f} {curve[j]:.6f} {m[j]:.6f}\n")
    if pos is not None and args.map_csv:
        step = max(1, pos.shape[1] // 1000)
        with open(args.map_csv, "w", encoding="utf-8", newline="\n") as fh:
            for j in range(0, pos.shape[1], step):
                fh.write(f"{j * dt:.5f} {ids[j]} " + " ".join(f"{v * dt:.5f}" for v in pos[:8, j]) + "\n")


def action_latent(args):
    """Sound -> encode -> transform / compose -> decode -> Sound."""
    import torch
    if not HAS_NUMPY:
        raise RuntimeError("numpy is required (pip install numpy)")
    if not args.input or not args.input.is_file():
        raise FileNotFoundError(f"Input file not found: '{args.input}'")
    x, sr_in = read_wav(args.input)
    model, dev = load_model(args.model, args.device)
    info = introspect(model)
    for ln in describe(info, args.model.name):
        print(ln)
    if "encode" not in info["methods"] or "decode" not in info["methods"]:
        raise RuntimeError(f"{args.model.name} has no encode/decode methods "
                           f"(methods: {', '.join(info['methods'])}); use Process sound instead")
    rep = {"device": dev, "input_sr": sr_in, "model_sr": info["sr"] or "unknown"}
    if args.action in COMPOSE_ACTIONS:
        resolve_seed(args, rep)
    xm, sr_run = prepare_rate(x, sr_in, info, args, rep)
    xp = pad_for_model(xm, sr_run, info, args, rep)
    wav_t = torch.from_numpy(np.ascontiguousarray(xp)).to(dev)
    z = run_encode(model, wav_t, args.input_shape)
    if z is None:
        raise RuntimeError("encode() failed on every input shape")
    need_finite(z, "encode() output")
    if np.ptp(z) > 1 and np.array_equal(z, np.round(z)):
        rep["latent_warning"] = ("encode() returns whole-number codes (a discrete RAVE model); codes are labels, so "
                                 "operations that calculate with them may not behave as described")
    comp = info["compression"] or max(1, int(round(xp.shape[1] / z.shape[1])))
    frame_dt = comp / sr_run
    if args.action in COMPOSE_ACTIONS:
        z, zt, y = compose_latent(model, dev, z, xm, xp, comp, sr_run, args, rep)
    elif args.boundary_mode == "legacy":
        zt = latent_transform(z, args.latent_op, args.latent_dim, args.latent_amount, args.smooth_ms,
                              args.freeze_pos, args.freeze_dur, args.seed, frame_dt, rep)
        zt = energy_layer(zt, z, args.energy_mode, args.energy_type, args.energy_amount, args.energy_smooth,
                          args.energy_target, args.energy_dim, args.energy_scale, args.seed, frame_dt, rep)
        y = run_decode(model, zt, dev)
    else:
        core_frames = min(z.shape[1], max(1, math.ceil(xm.shape[1] / comp)))
        z_core, zt, z_full = transform_with_guard(z, core_frames, args, frame_dt, rep)
        rep["latent_boundary"] = f"{core_frames} nominal source frames; {z.shape[1] - core_frames} technical guard frames (encoder delay not separately measured)"
        if args.latent_op == "freeze":
            y = decode_freeze(model, zt, dev, sr_run, frame_dt, args, rep)
        else:
            delay = calibrate_delay(z, xm, sr_run, xp.shape[1] - xm.shape[1], args, rep)
            z_full = taper_technical_guard(z_full, z, core_frames, delay, sr_run, frame_dt, rep)
            y = run_decode(model, z_full, dev)
            y = align_and_keep_tail(y, delay, xm.shape[1], sr_run, rep, args.tail_policy)
        z = z_core
    need_finite(y, "decode() output")
    print(f"Latent: {rep.get('compose_short') or rep['latent_op_desc']}; energy: {rep['energy']}")
    rep["output_raw_shape"] = list(y.shape)
    sr_out = sr_run
    if sr_run != sr_in and args.out_rate == "input":
        y = resample(y, sr_run, sr_in)
        sr_out = sr_in
        rep["sr_handling"] += f"; result resampled back to {sr_in} Hz"
    if args.latent_op == "freeze" and args.boundary_mode != "legacy":
        n = max(1, round(args.freeze_dur * sr_out))
        if y.shape[1] < n:
            y = np.pad(y, ((0, 0), (0, n - y.shape[1])), mode="edge")
        y = y[:, :n]
    if rep.get("duration_matched") and sr_out == sr_in:
        n = x.shape[1]
        if rep.get("nominal_samples", xm.shape[1]) != xm.shape[1]:
            n = int(round(rep["nominal_samples"] * sr_out / sr_run))      # composed duration
        # Rational resampling floors its output length. Restore only rounding loss.
        if y.shape[1] < n:
            y = np.pad(y, ((0, 0), (0, n - y.shape[1])), mode="edge")
        y = y[:, :n]
    y = normalise(y, args.normalize, args.gain, rep)
    y = channels(y, args.out_ch)
    rep["output_channels"] = y.shape[0]
    rep["output_sr"] = sr_out
    rep["output_duration"] = round(y.shape[1] / sr_out, 4)
    write_wav_float(args.output, y, sr_out)
    write_latent_csv(args.latent_in_csv, z, frame_dt)
    write_latent_csv(args.latent_csv, zt, frame_dt)
    rep["latent_viz"] = f"encode() latent before (light) and after (solid) the transform: " \
                        f"{z.shape[0]} dims, {frame_dt * 1000:.1f} ms per frame"
    notes = rep.pop("compose_notes", [])
    items = [("detail", ln) for ln in notes] + list(rep.items()) + [("methods", ",".join(info["methods"])),
                                 ("latent_size", info["latent_size"] or z.shape[0]),
                                 ("compression", comp)]
    items += [("report", ln) for ln in describe(info, args.model.name)]
    write_manifest(args.manifest, items)


def prepare_rate(x, sr_in, info, args, rep):
    sr_model = info["sr"]
    if sr_model and sr_model != sr_in:
        if args.sr_mode == "resample":
            rep["sr_handling"] = f"input resampled {sr_in} -> {sr_model} Hz (model rate)"
            return resample(x, sr_in, sr_model), sr_model
        rep["sr_handling"] = f"MISMATCH kept (v1.2 behaviour): {sr_in} Hz fed to a {sr_model} Hz model"
    elif sr_model:
        rep["sr_handling"] = "input already at the model rate"
    else:
        rep["sr_handling"] = "model rate not declared; input used as is"
    return x, sr_in


def action_process(args):
    import torch
    if not HAS_NUMPY:
        raise RuntimeError("numpy is required for v1.3 processing (pip install numpy)")
    if not args.input or not args.input.is_file():
        raise FileNotFoundError(f"Input file not found: '{args.input}'")
    x, sr_in = read_wav(args.input)
    print(f"Loading audio:  {args.input}  shape {list(x.shape)}  SR {sr_in} Hz")
    model, dev = load_model(args.model, args.device)
    info = introspect(model)
    for ln in describe(info, args.model.name):
        print(ln)
    rep = {"device": dev, "input_sr": sr_in, "model_sr": info["sr"] or "unknown"}

    sr_model = info["sr"]
    xm, sr_run = x, sr_in
    if sr_model and sr_model != sr_in:
        if args.sr_mode == "resample":
            xm, sr_run = resample(x, sr_in, sr_model), sr_model
            rep["sr_handling"] = f"input resampled {sr_in} -> {sr_model} Hz (model rate)"
        else:
            rep["sr_handling"] = f"MISMATCH kept (v1.2 behaviour): {sr_in} Hz fed to a {sr_model} Hz model"
    elif sr_model:
        rep["sr_handling"] = "input already at the model rate"
    else:
        rep["sr_handling"] = "model rate not declared; input used as is"

    xp = pad_for_model(xm, sr_run, info, args, rep)
    wav_t = torch.from_numpy(np.ascontiguousarray(xp)).to(dev)
    print(f"Running forward (input_shape={args.input_shape})...")
    y_t, used_shape = run_model(model, wav_t, args.input_shape)
    y = y_t.numpy()
    rep["input_tensor"] = used_shape
    rep["output_raw_shape"] = list(y.shape)
    if args.boundary_mode != "legacy":
        delay = alignment_delay(args, xm, y, sr_run, xp.shape[1] - xm.shape[1], rep)
        y = align_and_keep_tail(y, delay, xm.shape[1], sr_run, rep, args.tail_policy)
    sr_out = sr_run
    if sr_run != sr_in and args.out_rate == "input":
        y = resample(y, sr_run, sr_in)
        sr_out = sr_in
        rep["sr_handling"] += f"; result resampled back to {sr_in} Hz"

    if rep.get("duration_matched") and sr_out == sr_in:
        n = x.shape[1]
        # Rational resampling floors its output length. Restore only rounding loss.
        if y.shape[1] < n:
            y = np.pad(y, ((0, 0), (0, n - y.shape[1])), mode="edge")
        y = y[:, :n]
    y = normalise(y, args.normalize, args.gain, rep)
    y = channels(y, args.out_ch)
    rep["output_channels"] = y.shape[0]
    rep["output_sr"] = sr_out
    rep["output_duration"] = round(y.shape[1] / sr_out, 4)
    write_wav_float(args.output, y, sr_out)
    print(f"Wrote {args.output}  ({y.shape[0]} ch, {sr_out} Hz, float32)")

    if args.latent_viz and "encode" in info["methods"] and args.latent_csv:
        if args.boundary_mode == "legacy":
            z = run_encode(model, wav_t, args.input_shape)
        else:
            try:
                del model
                viz_model, viz_dev = load_model(args.model, args.device)
                viz_t = torch.from_numpy(np.ascontiguousarray(xm)).to(viz_dev)
                z = run_encode(viz_model, viz_t, args.input_shape)
                del viz_model
            except Exception:
                z = None
        if z is not None:
            frame_dt = (info["compression"] / sr_run) if info["compression"] else (x.shape[1] / sr_in) / z.shape[1]
            step = max(1, z.shape[1] // 800)
            with open(args.latent_csv, "w", encoding="utf-8", newline="\n") as fh:
                for j in range(0, z.shape[1], step):
                    fh.write(f"{j * frame_dt:.5f} " + " ".join(f"{v:.5f}" for v in z[:, j]) + "\n")
            rep["latent_viz"] = f"true latent from encode(): {z.shape[0]} dims x {z.shape[1]} frames"
        else:
            rep["latent_viz"] = "encode() exists but could not be run; feature proxy shown instead"
    else:
        rep["latent_viz"] = "model has no encode(); feature proxy shown instead" \
            if "encode" not in info["methods"] else "off"
    items = list(rep.items()) + [("methods", ",".join(info["methods"])),
                                 ("latent_size", info["latent_size"] or ""),
                                 ("compression", info["compression"] or "")]
    items += [("report", ln) for ln in describe(info, args.model.name)]
    write_manifest(args.manifest, items)


def main():
    global _error_file
    try:
        args = parse_args()
    except Exception as exc:
        _crash(exc)
    if args.error:
        _error_file = str(args.error)
    try:
        print(f"=== RAVE TorchScript runner v{VERSION} ===  action {args.action}")
        if args.action == "diagnose":
            action_diagnose(args, [args.model])
        elif args.action == "latent" or args.action in COMPOSE_ACTIONS:
            action_latent(args)
        elif args.action == "diagnose_folder":
            folder = args.models_dir or (args.model.parent if args.model else None)
            if not folder or not Path(folder).is_dir():
                raise FileNotFoundError(f"Models folder not found: '{folder}'")
            paths = sorted(str(p) for p in Path(folder).glob("*.ts"))
            if not paths:
                raise FileNotFoundError(f"No .ts models in '{folder}'")
            action_diagnose(args, paths)
        else:
            action_process(args)
        print("Done.")
        sys.exit(0)
    except Exception as exc:
        _crash(exc)


if __name__ == "__main__":
    main()
