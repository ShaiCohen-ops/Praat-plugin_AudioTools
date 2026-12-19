# ============================================================
# Praat AudioTools Plugin
# Script:      Sound_as_Form.praat
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     1.0 (2026)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# Category:    Generative & Synthesis
#
# Sound as Form
#   The voice defines the form; the synthesis engines create the sound.
#
#   One vocal gesture is recorded from the microphone and analysed.  Its
#   morphology (melodic contour, glissando, vibrato, dynamics, articulation,
#   timbre, voicing, pauses) becomes a set of control trajectories on one
#   shared 10 ms timeline.  Four internal synthesis engines interpret these
#   trajectories; a gesture-driven 2-D vector mixes them; gesture-driven
#   spatial trajectories place the four engines independently on a stereo,
#   quadraphonic or octophonic ring; the performance envelope shapes the
#   whole.  The microphone samples are used ONLY as control information -
#   none of them reach the output.
#
#   Engines (all native Praat, implemented in this script):
#     A  FM            phase-continuous carrier on the F0 trajectory
#                      (phase = running sum of 2*pi*f0/fs, never reset);
#                      modulation index <- pitch-corrected brightness x
#                      dynamics; harmonic (1:1, 2:1) <-> inharmonic (1:sqrt 2)
#                      modulator balance <- spectral variability.
#     B  Formant       glottal source (PitchTier: To Sound (phonation)) on the
#                      F0 trajectory + noise, balanced by voicing, filtered by
#                      a FormantGrid built from validated, smoothed vocal
#                      formants (scaled 1.12x and narrowed: an artificial,
#                      instrument-like voice, not the recorded one).
#     C  Modal / KS    Karplus-Strong string (fractional, time-varying delay
#                      line = fs/f0 - 0.5, two-point averaging loop filter,
#                      loss set by a decay time) computed sample by sample
#                      in an in-place recursive Sound formula, plus two
#                      time-varying two-pole modal resonators at the
#                      inharmonic bar ratios 2.756 and 5.404 x f0 (metallic
#                      component, weighted by spectral variability).
#                      Excitation: a filtered noise burst at every detected
#                      onset (strength <- attack strength), re-plucks every
#                      0.3-0.6 s inside sustained voiced regions, and a
#                      continuous low "bowing" noise while the voice
#                      sustains - a sustained phrase never goes silent.
#     D  Stochastic    (1) a bank of 10 phase-continuous oscillators whose
#                      frequencies spread around a tonal centre (F0 when it
#                      is reliable, else derived from the spectral centroid)
#                      over a range set by brightness, with smoothed random
#                      drift scaled by spectral variability; (2) particles:
#                      Hann-windowed sine grains at a rate set by
#                      articulation density, frequencies drawn from the
#                      brightness distribution; (3) a noise field whose share
#                      follows noisiness (1 - voicing) through a time-varying
#                      low-pass set by brightness.  No recorded grain is used.
#
#   Gesture-driven vector (the only vector mode):
#     X (0 = left, 1 = right)  <- pitch-corrected brightness (log2 centroid/F0)
#                                 and second-formant position
#     Y (0 = bottom, 1 = top)  <- voicing strength (HNR), continuity (1 -
#                                 onset novelty) and pitch stability
#     corners: FM top-left, Formant top-right, Modal bottom-left,
#              Stochastic bottom-right
#     weights: FM (1-X)Y, Formant XY, Modal (1-X)(1-Y), Stochastic X(1-Y)
#              (non-negative, sum 1 exactly).  Weights are ENERGY shares:
#              each engine (normalised to the same active RMS) is scaled by
#              sqrt(weight), so the mix keeps constant power while the
#              vector moves.  Robust per-performance normalisation (10th /
#              90th percentiles) makes ordinary singing move the vector.
#              Vector_motion_depth 0 holds the automatically determined
#              reference mix (the median vector of this performance).
#
#   Gesture-driven space (related to, but not a copy of, the vector):
#     rotation   <- melodic position (one octave = 180 degrees x depth;
#                   rising turns clockwise, falling turns back) + the
#                   vibrato residual as a small oscillation
#     separation <- articulation density and spectral variability (engines
#                   spread apart for articulated / complex material,
#                   gather for sustained tones)
#     spread     <- dynamics (crescendo widens, diminuendo narrows) x
#                   Spatial_spread
#     Each engine sits at its own angle (FM -45, Formant +45, Modal -135,
#     Stochastic +135 degrees, times the separation) around the rotating
#     centre.  Ring layouts: a circular Gaussian window around the engine's
#     azimuth (width = speaker spacing x (0.45 + 1.6 x spread)), squared
#     gains normalised to sum 1 - energy-preserving, continuous across
#     speaker boundaries, and every speaker receives its own mixture of the
#     engines.  Stereo: equal-power pan of sin(azimuth), the spread moving
#     part of the energy to the other side (g^2 = (1-s) g_pan^2 + s/2).
#
#   Channel order / loudspeaker layout (azimuth in degrees, clockwise from
#   the front, the listener at the centre):
#     Stereo (2):       1 = left (-30), 2 = right (+30); azimuth a is
#                       mapped to the pan position sin(a)
#     Quadraphonic (4): circular ring: 1 = front-left (-45), 2 = front-right
#                       (+45), 3 = rear-right (+135), 4 = rear-left (-135)
#     Octophonic (8):   circular ring starting just left of front:
#                       1 = -22.5, 2 = +22.5, 3 = +67.5, 4 = +112.5,
#                       5 = +157.5, 6 = -157.5, 7 = -112.5, 8 = -67.5
#
#   Levels: every engine is normalised to the same envelope-weighted RMS
#   before mixing; the performance envelope is applied ONCE, at the end
#   (Envelope_influence); one common gain brings the whole multichannel
#   result to Peak_ceiling (channels are never normalised separately);
#   5 ms fades at the very ends.
#
# Object hygiene / files
#   Every object the script creates is tracked by ID and removed; your own
#   objects are never touched (no "select all / Remove").  Exactly one new
#   Sound remains: Sound_as_Form_Stereo / _Quad / _8ch (with _2, _3 ... if
#   that name already exists).  Nothing is written to disk: no audio, no
#   text, no logs, no temporary files.  Anticipated failures (no recording
#   device, silent input, too short a gesture) clean up and stop with a
#   message.  An unexpected Praat error can still leave intermediate
#   objects; a crash or forced quit is outside any script's control.
#
# Requirements
#   Praat 6.4 or newer (uses "To Pitch (filtered autocorrelation)").
#   Recording uses "Record Sound (fixed time)..." (New menu, hidden
#   command): microphone input, mono, at the chosen sampling frequency.
#
# Developer test hook (inert in normal use)
#   If the environment variable SOUND_AS_FORM_TEST is set to "selected",
#   the script analyses a COPY of the selected Sound instead of recording
#   (for automated tests without a microphone), and prints extended
#   verification figures in the Info window.  The selected Sound itself is
#   not changed or removed.
# ============================================================

form: "Sound as Form"
    comment: "Recording"
    positive: "Recording_duration_s", "6"
    optionmenu: "Sampling_frequency", 2
        option: "32000"
        option: "44100"
        option: "48000"
    optionmenu: "Output_channels", 1
        option: "Stereo (2)"
        option: "Quadraphonic (4)"
        option: "Octophonic (8)"
    comment: "Synthesis (%)"
    real: "Pitch_following_strength", "100"
    real: "Envelope_influence", "100"
    real: "Vector_motion_depth", "100"
    positive: "Vector_smoothing_ms", "120"
    comment: "Space (%)"
    real: "Spatial_motion_depth", "70"
    real: "Spatial_spread", "60"
    positive: "Spatial_smoothing_ms", "250"
    positive: "Peak_ceiling", "0.99"
    boolean: "Show_graphic_score", 1
endform

# ------------------------------------------------------------
# Settings
# ------------------------------------------------------------
fs = number (sampling_frequency$)
nCh = if output_channels = 1 then 2 else if output_channels = 2 then 4 else 8 fi fi
suffix$ = if nCh = 2 then "Stereo" else if nCh = 4 then "Quad" else "8ch" fi fi
pf = max (0, min (1, pitch_following_strength / 100))
ei = max (0, min (1, envelope_influence / 100))
vd = max (0, min (2, vector_motion_depth / 100))
sd = max (0, min (2, spatial_motion_depth / 100))
spreadUser = max (0, min (1, spatial_spread / 100))
ceiling = max (0.05, min (1, peak_ceiling))
dt = 0.01
testMode = environment$ ("SOUND_AS_FORM_TEST") = "selected"
if testMode and environment$ ("SOUND_AS_FORM_SEED") <> ""
    # reproducible randomness for verification runs only (Praat 7)
    random_initializeWithSeedUnsafelyButPredictably (number (environment$ ("SOUND_AS_FORM_SEED")))
endif
if recording_duration_s < 0.5 or recording_duration_s > 120
    exitScript: "Recording_duration_s must be between 0.5 and 120 s."
endif
if praatVersion < 6400
    exitScript: "Sound as Form needs Praat 6.4 or newer (this is " + praatVersion$ + ")."
endif

# ------------------------------------------------------------
# Object tracking: every object created here is registered and removed
# by @cleanup; the user's objects are never touched.
# ------------------------------------------------------------
nTrack = 0
procedure keep: .id
    nTrack += 1
    track [nTrack] = .id
endproc
procedure cleanup
    for .i to nTrack
        if track [.i] > 0
            nocheck removeObject: track [.i]
            track [.i] = 0
        endif
    endfor
endproc
procedure fail: .msg$
    @cleanup
    exitScript: "Sound as Form: " + .msg$
endproc
procedure release: .id
    # remove one tracked object early (memory) and forget it
    for .i to nTrack
        if track [.i] = .id
            nocheck removeObject: .id
            track [.i] = 0
        endif
    endfor
endproc

# ------------------------------------------------------------
# 1. RECORDING (exactly one performance)
# ------------------------------------------------------------
if testMode
    if numberOfSelected ("Sound") <> 1
        exitScript: "Test mode: select exactly one Sound."
    endif
    src = selected ("Sound")
    selectObject: src
    rec = Copy: "saf_input"
    @keep: rec
    nchIn = Get number of channels
    if nchIn > 1
        tmp = Convert to mono
        @keep: tmp
        @release: rec
        rec = tmp
    endif
    fsIn = Get sampling frequency
    if fsIn <> fs
        tmp = Resample: fs, 50
        @keep: tmp
        @release: rec
        rec = tmp
    endif
else
    beginPause: "Sound as Form - ready"
        comment: "Press Record, then perform ONE vocal gesture."
        comment: "Recording lasts " + fixed$ (recording_duration_s, 1) + " s (microphone, mono, " + sampling_frequency$ + " Hz)."
    clicked = endPause: "Cancel", "Record", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
    writeInfoLine: "Sound as Form: recording ", fixed$ (recording_duration_s, 1), " s - sing now..."
    selectObject ( )
    nocheck Record Sound (fixed time): "microphone", 1.0, 0.5, sampling_frequency$, recording_duration_s
    if numberOfSelected ("Sound") <> 1
        exitScript: "Sound as Form: the microphone could not be recorded (no input device, or access denied)." + newline$ + "Check the input device and microphone permissions, then run the script again."
    endif
    rec = selected ("Sound")
    @keep: rec
    nchIn = Get number of channels
    if nchIn > 1
        tmp = Convert to mono
        @keep: tmp
        @release: rec
        rec = tmp
    endif
endif
selectObject: rec
Rename: "saf_rec"
Subtract mean
dur = Get total duration
if dur < 0.5
    @fail: "the recording is shorter than 0.5 s."
endif
peakIn = Get absolute extremum: 0, 0, "None"
if peakIn = undefined or peakIn < 0.003
    @fail: "the input is silent or extremely weak (peak below -50 dBFS). Check the microphone level and sing closer."
endif
# analysis copy at a fixed working level (analysis becomes gain-invariant)
an = Copy: "saf_an"
@keep: an
Scale peak: 0.9
writeInfoLine: "Sound as Form: analysing ", fixed$ (dur, 2), " s..."

# ------------------------------------------------------------
# 2. ANALYSIS -> control vectors on one timeline (dt = 10 ms)
#    frame k (1..nF) sits at time (k - 0.5) * dt
# ------------------------------------------------------------
tpl = Create Sound from formula: "saf_tpl", 1, 0, dur, 1 / dt, "0"
@keep: tpl
nF = Get number of samples
procedure ctl: .name$, .v#
    # control Sound (100 Hz) from a vector of nF values
    .id = Create Sound from formula: "saf_" + .name$, 1, 0, dur, 1 / dt, ".v# [col]"
    @keep: .id
endproc
procedure smooth: .v#, .ms
    # zero-phase (forward + backward) one-pole smoothing, time constant .ms
    .n = size (.v#)
    .a = 1 - exp (-1000 * dt / max (.ms, 1))
    .out# = .v#
    for .i from 2 to .n
        .out# [.i] = .out# [.i - 1] + .a * (.out# [.i] - .out# [.i - 1])
    endfor
    for .i from 1 to .n - 1
        .j = .n - .i
        .out# [.j] = .out# [.j + 1] + .a * (.out# [.j] - .out# [.j + 1])
    endfor
endproc
procedure median5: .v#
    .n = size (.v#)
    .out# = .v#
    for .i from 3 to .n - 2
        .w# = sort# ({.v# [.i - 2], .v# [.i - 1], .v# [.i], .v# [.i + 1], .v# [.i + 2]})
        .out# [.i] = .w# [3]
    endfor
endproc
procedure pctl: .v#, .mask#, .q
    # q-quantile of the values where mask = 1 (all values if none)
    .m = sum (.mask#)
    if .m < 3
        .s# = sort# (.v#)
    else
        .s# = zero# (.m)
        .k = 0
        for .i to size (.v#)
            if .mask# [.i] > 0
                .k += 1
                .s# [.k] = .v# [.i]
            endif
        endfor
        .s# = sort# (.s#)
    endif
    .r = max (1, min (size (.s#), round (.q * size (.s#))))
    .val = .s# [.r]
endproc
procedure robust: .v#, .mask#
    # map the 10th / 90th percentiles of the sounding frames to 0.1 / 0.9,
    # clip to 0..1; a nearly constant descriptor stays near 0.5
    @pctl: .v#, .mask#, 0.10
    .lo = pctl.val
    @pctl: .v#, .mask#, 0.90
    .hi = pctl.val
    .out# = .v#
    if .hi - .lo < 1e-9
        .out# = .v# * 0 + 0.5
    else
        for .i to size (.v#)
            .out# [.i] = max (0, min (1, 0.1 + 0.8 * (.v# [.i] - .lo) / (.hi - .lo)))
        endfor
    endif
endproc

# ---- 2.1 amplitude envelope: audio-rate peak follower (attack 3 ms,
#      release 60 ms) computed by an in-place recursive formula ----
selectObject: an
envA = Copy: "saf_envA"
@keep: envA
aAtt = 1 - exp (-1 / (0.003 * fs))
aRel = 1 - exp (-1 / (0.060 * fs))
Formula: "abs (self)"
Formula: "if col = 1 then self else if self > self [col - 1] then self [col - 1] + aAtt * (self - self [col - 1]) else self [col - 1] + aRel * (self - self [col - 1]) fi fi"
env# = zero# (nF)
for k to nF
    env# [k] = object (envA, (k - 0.5) * dt)
endfor
@release: envA
envMax = max (env#)
envDb# = zero# (nF)
active# = zero# (nF)
for k to nF
    envDb# [k] = 20 * log10 (max (env# [k] / envMax, 1e-6))
    # soft gate: -45 dB below the peak is silence, full above -35 dB
    g = max (0, min (1, (envDb# [k] + 45) / 10))
    env# [k] = (env# [k] / envMax) * g
    active# [k] = if envDb# [k] > -40 then 1 else 0 fi
endfor
nActive = sum (active#)
if testMode and environment$ ("SOUND_AS_FORM_FAIL") = "analysis"
    @fail: "injected test failure during analysis."
endif
if nActive < 10
    @fail: "less than 0.1 s of the recording rises above the noise - please sing louder or longer."
endif

# ---- 2.2 fundamental frequency: two-pass (range from the singer's own
#      quantiles), octave-jump removal, 12 Hz smoothing (vibrato kept),
#      gap interpolation ----
selectObject: an
# silence threshold 0.02 (not 0.09): soft passages of a dynamic phrase
# must not be taken for silence
p1 = To Pitch (filtered autocorrelation): 0, 50, 1000, 15, "no", 0.03, 0.02, 0.5, 0.055, 0.35, 0.14
@keep: p1
nv1 = Count voiced frames
f0floor = 50
f0ceil = 1000
if nv1 >= 10
    q15 = Get quantile: 0, 0, 0.15, "Hertz"
    q85 = Get quantile: 0, 0, 0.85, "Hertz"
    f0floor = max (40, 0.7 * q15)
    f0ceil = min (1500, 1.6 * q85)
endif
selectObject: an
p2 = To Pitch (filtered autocorrelation): 0, f0floor, f0ceil, 15, "no", 0.03, 0.02, 0.5, 0.055, 0.35, 0.14
@keep: p2
p3 = Kill octave jumps
@keep: p3
p4 = Smooth: 12
@keep: p4
nVoiced = Count voiced frames
voicedRaw# = zero# (nF)
st# = zero# (nF)
for k to nF
    f = Get value at time: (k - 0.5) * dt, "Hertz", "linear"
    if f <> undefined
        voicedRaw# [k] = 1
        st# [k] = 12 * log2 (f / 100)
    endif
endfor
pitchReliable = nVoiced >= 8 and sum (voicedRaw#) >= 5
# continuous semitone trajectory: hold / interpolate through unvoiced parts
if pitchReliable
    firstV = 0
    for k to nF
        if voicedRaw# [k] and firstV = 0
            firstV = k
        endif
    endfor
    last = st# [firstV]
    for k to nF
        if voicedRaw# [k]
            last = st# [k]
        else
            # linear bridge to the next voiced frame (if any)
            nxt = 0
            for j from k + 1 to min (nF, k + 60)
                if nxt = 0 and voicedRaw# [j]
                    nxt = j
                endif
            endfor
            if nxt > 0 and k > firstV
                st# [k] = last + (st# [nxt] - last) / (nxt - k + 1)
                last = st# [k]
            else
                st# [k] = last
            endif
        endif
    endfor
endif

# ---- 2.3 spectral morphology (spectrogram slices) and voicing ----
selectObject: an
fmaxSp = min (8000, fs / 2 - 100)
spg = To Spectrogram: 0.025, fmaxSp, dt, 40, "Gaussian"
@keep: spg
cent# = zero# (nF)
tilt# = zero# (nF)
flux# = zero# (nF)
nb = 6
bandLo# = {100, 250, 500, 1000, 2000, 4000}
bandHi# = {250, 500, 1000, 2000, 4000, 8000}
prevB# = zero# (nb)
for k to nF
    selectObject: spg
    sl = To Spectrum (slice): (k - 0.5) * dt
    c = Get centre of gravity: 2
    cent# [k] = if c = undefined then 500 else max (60, c) fi
    fl = 0
    for b to nb
        e1 = Get band energy: bandLo# [b], min (bandHi# [b], fmaxSp)
        lb = 10 * log10 (max (e1, 1e-12))
        if k > 1
            fl += max (0, lb - prevB# [b])
        endif
        prevB# [b] = lb
        if b = 2
            lowDb = lb
        endif
        if b = 5
            highDb = lb
        endif
    endfor
    flux# [k] = fl
    tilt# [k] = highDb - lowDb
    removeObject: sl
endfor
@release: spg
selectObject: an
hc = To Harmonicity (cc): dt, max (60, f0floor), 0.1, 1.0
@keep: hc
hnr# = zero# (nF)
for k to nF
    h = Get value at time: (k - 0.5) * dt, "cubic"
    hnr# [k] = if h = undefined then -10 else max (-10, min (35, h)) fi
endfor
@release: hc

# ---- 2.4 vocal resonance: formants, validated and smoothed ----
selectObject: an
fmt = To Formant (burg): dt, 5, 5500, 0.025, 50
@keep: fmt
fF1# = zero# (nF)
fF2# = zero# (nF)
fF3# = zero# (nF)
fB1# = zero# (nF)
fB2# = zero# (nF)
fB3# = zero# (nF)
l1 = 500
l2 = 1500
l3 = 2500
lb1 = 80
lb2 = 120
lb3 = 160
nFmtValid = 0
for k to nF
    tt = (k - 0.5) * dt
    a1 = Get value at time: 1, tt, "hertz", "linear"
    a2 = Get value at time: 2, tt, "hertz", "linear"
    a3 = Get value at time: 3, tt, "hertz", "linear"
    b1 = Get bandwidth at time: 1, tt, "hertz", "linear"
    b2 = Get bandwidth at time: 2, tt, "hertz", "linear"
    b3 = Get bandwidth at time: 3, tt, "hertz", "linear"
    ok = a1 <> undefined and a2 <> undefined and a3 <> undefined and b1 <> undefined and b2 <> undefined and b3 <> undefined
    if ok
        ok = a1 >= 200 and a1 <= 1100 and a2 >= 500 and a2 <= 3000 and a3 >= 1500 and a3 <= 4200 and a1 < a2 and a2 < a3 and b1 < 600 and b2 < 700 and b3 < 900
    endif
    ok = ok and active# [k] and hnr# [k] > 0
    if ok
        # slew limit: at most 15 % change per 10 ms (rejects tracking jumps)
        l1 = max (0.85 * l1, min (1.15 * l1, a1))
        l2 = max (0.85 * l2, min (1.15 * l2, a2))
        l3 = max (0.85 * l3, min (1.15 * l3, a3))
        lb1 = b1
        lb2 = b2
        lb3 = b3
        nFmtValid += 1
    endif
    fF1# [k] = l1
    fF2# [k] = l2
    fF3# [k] = l3
    fB1# [k] = lb1
    fB2# [k] = lb2
    fB3# [k] = lb3
endfor
@release: fmt
@median5: fF1#
@smooth: median5.out#, 40
fF1# = smooth.out#
@median5: fF2#
@smooth: median5.out#, 40
fF2# = smooth.out#
@median5: fF3#
@smooth: median5.out#, 40
fF3# = smooth.out#

# ---- 2.5 final F0 trajectory used by the engines ----
voiced# = voicedRaw#
@smooth: voicedRaw#, 30
voic# = smooth.out#
if pitchReliable
    @pctl: st#, voicedRaw#, 0.5
    stRef = pctl.val
    # pitch following strength: blend towards the singer's median (log)
    stUse# = stRef + pf * (st# - stRef)
    # light smoothing (keeps vibrato: 20 ms)
    @smooth: stUse#, 8
    stUse# = smooth.out#
else
    # no reliable pitch (whisper, noise): a tonal reference derived from
    # the spectral centroid, slowly following it (documented fallback)
    stUse# = zero# (nF)
    for k to nF
        stUse# [k] = 12 * log2 (max (110, min (440, cent# [k] / 4)) / 100)
    endfor
    @smooth: stUse#, 200
    stUse# = smooth.out#
    @pctl: stUse#, active#, 0.5
    stRef = pctl.val
endif
f0# = zero# (nF)
for k to nF
    f0# [k] = 100 * 2 ^ (stUse# [k] / 12)
endfor
f0Ref = 100 * 2 ^ (stRef / 12)

# ---- 2.6 articulation: onsets, attack strength, density, sustain ----
@median5: flux#
@smooth: median5.out#, 15
flux# = smooth.out#
nov# = zero# (nF)
@smooth: envDb#, 8
eS# = smooth.out#
fluxMax = max (flux#)
for k from 4 to nF
    rise = max (0, eS# [k] - eS# [k - 3])
    nov# [k] = rise / 12 + 0.5 * flux# [k] / max (fluxMax, 1e-9)
    # an unvoiced -> voiced transition is an articulation too
    if voicedRaw# [k] and not voicedRaw# [k - 2] and active# [k]
        nov# [k] += 0.4
    endif
endfor
@pctl: nov#, active#, 0.5
novMed = pctl.val
@pctl: nov#, active#, 0.9
novHi = pctl.val
thr = max (0.25, novMed + 0.6 * (novHi - novMed))
nOn = 0
lastOn = -100
for k from 2 to nF - 1
    if nov# [k] > thr and nov# [k] >= nov# [k - 1] and nov# [k] >= nov# [k + 1] and k - lastOn >= 8 and active# [min (nF, k + 2)]
        nOn += 1
        onT [nOn] = (k - 2.5) * dt
        onS [nOn] = min (1, nov# [k] / max (thr * 2, 1e-9))
        lastOn = k
    endif
endfor
# local density: onsets per second in a 1 s window (smoothed)
dens# = zero# (nF)
for i to nOn
    kk = round (onT [i] / dt) + 1
    for k from max (1, kk - 50) to min (nF, kk + 50)
        dens# [k] += 1
    endfor
endfor
@smooth: dens#, 150
dens# = smooth.out#
# sustain: voiced, active, low novelty
sus# = zero# (nF)
for k to nF
    sus# [k] = if voicedRaw# [k] and active# [k] and nov# [k] < thr then 1 else 0 fi
endfor
@smooth: sus#, 80
sus# = smooth.out#
# pitch movement (semitones per second, signed) and vibrato residual
dst# = zero# (nF)
for k from 2 to nF
    dst# [k] = (stUse# [k] - stUse# [k - 1]) / dt
endfor
@smooth: dst#, 60
dst# = smooth.out#
@smooth: stUse#, 150
stSlow# = smooth.out#
vib# = stUse# - stSlow#

# ---- 2.7 derived, pitch-corrected descriptors ----
relB# = zero# (nF)
for k to nF
    relB# [k] = log2 (cent# [k] / f0# [k])
endfor
# spectral variability: local spread of log-centroid (+-150 ms) + flux
var# = zero# (nF)
for k to nF
    lo = max (1, k - 15)
    hi = min (nF, k + 15)
    m = 0
    for j from lo to hi
        m += log2 (cent# [j])
    endfor
    m /= (hi - lo + 1)
    v = 0
    for j from lo to hi
        v += (log2 (cent# [j]) - m) ^ 2
    endfor
    var# [k] = sqrt (v / (hi - lo + 1)) + 0.3 * flux# [k] / max (fluxMax, 1e-9)
endfor
@robust: relB#, active#
brightN# = robust.out#
@robust: var#, active#
varN# = robust.out#
@robust: hnr#, active#
hnrN# = robust.out#
@robust: dens#, active#
densN# = robust.out#
pspd# = abs# (dst#)
@robust: pspd#, active#
pspdN# = robust.out#
f2l# = zero# (nF)
for k to nF
    f2l# [k] = log2 (fF2# [k])
endfor
@robust: f2l#, active#
f2N# = robust.out#
novN# = zero# (nF)
for k to nF
    novN# [k] = min (1, nov# [k] / max (thr, 1e-9))
endfor
@smooth: novN#, 40
novN# = smooth.out#
dyn# = zero# (nF)
for k to nF
    dyn# [k] = sqrt (env# [k])
endfor

# ------------------------------------------------------------
# 3. GESTURE-DRIVEN VECTOR
# ------------------------------------------------------------
xr# = 0.6 * brightN# + 0.4 * f2N#
yr# = 0.4 * hnrN# + 0.25 * voic# + 0.2 * (1 - novN#) + 0.15 * (1 - pspdN#)
@robust: xr#, active#
vx# = robust.out#
@robust: yr#, active#
vy# = robust.out#
# silent frames hold the last sounding vector (no meaningless jumps)
lastX = 0.5
lastY = 0.5
for k to nF
    if active# [k]
        lastX = vx# [k]
        lastY = vy# [k]
    else
        vx# [k] = lastX
        vy# [k] = lastY
    endif
endfor
@smooth: vx#, vector_smoothing_ms
vx# = smooth.out#
@smooth: vy#, vector_smoothing_ms
vy# = smooth.out#
@pctl: vx#, active#, 0.5
xRef = pctl.val
@pctl: vy#, active#, 0.5
yRef = pctl.val
wFM# = zero# (nF)
wFo# = zero# (nF)
wMo# = zero# (nF)
wSt# = zero# (nF)
for k to nF
    vx# [k] = max (0, min (1, xRef + vd * (vx# [k] - xRef)))
    vy# [k] = max (0, min (1, yRef + vd * (vy# [k] - yRef)))
    wFM# [k] = (1 - vx# [k]) * vy# [k]
    wFo# [k] = vx# [k] * vy# [k]
    wMo# [k] = (1 - vx# [k]) * (1 - vy# [k])
    wSt# [k] = vx# [k] * (1 - vy# [k])
endfor

# ------------------------------------------------------------
# 4. CONTROL SOUNDS (100 Hz) and AUDIO-RATE PITCH / PHASE
# ------------------------------------------------------------
@ctl: "f0", f0#
cF0 = ctl.id
@ctl: "bright", brightN#
cBr = ctl.id
@ctl: "var", varN#
cVar = ctl.id
@ctl: "dyn", dyn#
cDyn = ctl.id
@ctl: "voic", voic#
cVoic = ctl.id
@ctl: "sus", sus#
cSus = ctl.id
@ctl: "dens", densN#
cDens = ctl.id
@ctl: "env", env#
cEnv = ctl.id
# audio-rate F0 and running phase: phase continuity by construction
f0a = Create Sound from formula: "saf_f0a", 1, 0, dur, fs, "object (cF0, x)"
@keep: f0a
phC = Create Sound from formula: "saf_phase", 1, 0, dur, fs, "0"
@keep: phC
Formula: "if col = 1 then 2 * pi * object [f0a, 1] / fs else self [col - 1] + 2 * pi * object [f0a, col] / fs fi"
procedure normEngine: .id
    # same envelope-weighted RMS (0.1) for every engine; NaN guard
    selectObject: .id
    Formula: "if abs (self) < 1e6 then self else 0 fi"
    .tmp = Copy: "saf_tmp"
    Formula: "self ^ 2 * object (cEnv, x)"
    .ms = Get mean: 0, 0, 0
    removeObject: .tmp
    selectObject: cEnv
    .me = Get mean: 0, 0, 0
    .rms = sqrt (max (.ms, 1e-20) / max (.me, 1e-9))
    selectObject: .id
    if .rms > 1e-9
        Formula: "self * 0.1 / .rms"
    endif
    .level = .rms
endproc

writeInfoLine: "Sound as Form: synthesising (FM, formant, modal / Karplus-Strong, stochastic)..."

# ------------------------------------------------------------
# 5. ENGINE A - FM
# ------------------------------------------------------------
engFM = Create Sound from formula: "saf_FM", 1, 0, dur, fs, "sin (object [phC, col] + (0.6 + 4.4 * object (cBr, x) * (0.35 + 0.65 * object (cDyn, x))) * ((1 - object (cVar, x)) * (0.65 * sin (object [phC, col]) + 0.35 * sin (2 * object [phC, col])) + object (cVar, x) * sin (1.41421356 * object [phC, col])))"
@keep: engFM
@normEngine: engFM

# ------------------------------------------------------------
# 6. ENGINE B - FORMANT (glottal source + noise -> FormantGrid)
# ------------------------------------------------------------
ptB = Create PitchTier: "saf_ptB", 0, dur
@keep: ptB
for k from 1 to nF
    if k mod 2 = 1 or k = nF
        Add point: (k - 0.5) * dt, f0# [k]
    endif
endfor
src = To Sound (phonation): fs, 1, 0.05, 0.7, 0.03, 3, 4, "no"
@keep: src
Scale peak: 0.5
nz = Create Sound from formula: "saf_nzB", 1, 0, dur, fs, "randomGauss (0, 0.1)"
@keep: nz
Filter (pass Hann band): 400, 0, 200
nzB = selected ("Sound")
@keep: nzB
exB = Create Sound from formula: "saf_exB", 1, 0, dur, fs, "object [src, col] * (0.25 + 0.75 * object (cVoic, x)) + 2.5 * object [nzB, col] * (1 - 0.85 * object (cVoic, x))"
@keep: exB
fg = Create FormantGrid: "saf_fg", 0, dur, 4, 550, 1100, 60, 50
@keep: fg
for i to 4
    Remove formant points between: i, 0, dur
    Remove bandwidth points between: i, 0, dur
endfor
for k from 1 to nF
    if k mod 2 = 1 or k = nF
        tt = (k - 0.5) * dt
        Add formant point: 1, tt, 1.12 * fF1# [k]
        Add formant point: 2, tt, 1.12 * fF2# [k]
        Add formant point: 3, tt, 1.12 * fF3# [k]
        Add formant point: 4, tt, 1.12 * fF3# [k] + 1100
        Add bandwidth point: 1, tt, max (40, min (200, 0.6 * fB1# [k]))
        Add bandwidth point: 2, tt, max (50, min (250, 0.6 * fB2# [k]))
        Add bandwidth point: 3, tt, max (60, min (300, 0.6 * fB3# [k]))
        Add bandwidth point: 4, tt, 250
    endif
endfor
selectObject: exB, fg
engFo = Filter
@keep: engFo
Rename: "saf_Formant"
@normEngine: engFo
@release: src
@release: nz
@release: nzB
@release: exB

# ------------------------------------------------------------
# 7. ENGINE C - MODAL / KARPLUS-STRONG
# ------------------------------------------------------------
# excitation envelope: onset bursts + re-plucks in sustained regions +
# continuous low "bowing" while the voice sustains
burst = Create Sound from formula: "saf_burst", 1, 0, dur, fs, "0.04 * object (cSus, x) * object (cDyn, x)"
@keep: burst
for i to nOn
    t1 = onT [i]
    if t1 >= 0 and t1 < dur - 0.01
        Formula (part): t1, min (dur, t1 + 0.05), 1, 1, "self + (0.4 + 0.6 * onS [i]) * exp (-(x - t1) / 0.008)"
    endif
endfor
# re-plucks every 0.3-0.6 s (faster when brighter) where the voice sustains
tp = 0.15
nReplucks = 0
while tp < dur - 0.05
    kk = max (1, min (nF, round (tp / dt) + 1))
    if sus# [kk] > 0.5
        Formula (part): tp, min (dur, tp + 0.05), 1, 1, "self + 0.45 * object (cDyn, tp) * exp (-(x - tp) / 0.006)"
        nReplucks += 1
        rpT [nReplucks] = tp
    endif
    tp += 0.6 - 0.3 * brightN# [kk]
endwhile
exC = Create Sound from formula: "saf_exC", 1, 0, dur, fs, "randomGauss (0, 1) * object [burst, col]"
@keep: exC
# brightness of the excitation: time-varying one-pole low-pass
Formula: "if col = 1 then self else self [col - 1] + (0.06 + 0.5 * object (cBr, x)) * (self - self [col - 1]) fi"
# Karplus-Strong: y[n] = e[n] + g * mean of the two taps around the
# fractional delay D = fs / f0 - 0.5 (linear interpolation)
ks = Copy: "saf_KS"
@keep: ks
Formula: "if col > fs / object [f0a, col] + 3 then self + (10 ^ (-3 / ((0.6 + 2.4 * (1 - object (cVar, x))) * object [f0a, col]))) * 0.5 * ((1 - ((fs / object [f0a, col] - 0.5) - floor (fs / object [f0a, col] - 0.5))) * (self [col - floor (fs / object [f0a, col] - 0.5)] + self [col - floor (fs / object [f0a, col] - 0.5) - 1]) + ((fs / object [f0a, col] - 0.5) - floor (fs / object [f0a, col] - 0.5)) * (self [col - floor (fs / object [f0a, col] - 0.5) - 1] + self [col - floor (fs / object [f0a, col] - 0.5) - 2])) else self fi"
# two time-varying two-pole modal resonators (bar ratios 2.756, 5.404)
md1 = Copy: "saf_mode1"
@keep: md1
Formula: "object [exC, col]"
Formula: "if col > 2 then self + 2 * 0.9995 * cos (2 * pi * min (0.45 * fs, 2.756 * object [f0a, col]) / fs) * self [col - 1] - 0.9995 ^ 2 * self [col - 2] else self fi"
md2 = Copy: "saf_mode2"
@keep: md2
Formula: "object [exC, col]"
Formula: "if col > 2 then self + 2 * 0.999 * cos (2 * pi * min (0.45 * fs, 5.404 * object [f0a, col]) / fs) * self [col - 1] - 0.999 ^ 2 * self [col - 2] else self fi"
selectObject: ks
@normEngine: ks
selectObject: md1
@normEngine: md1
selectObject: md2
@normEngine: md2
engMo = Create Sound from formula: "saf_Modal", 1, 0, dur, fs, "object [ks, col] + (0.15 + 0.6 * object (cVar, x)) * (0.7 * object [md1, col] + 0.5 * object [md2, col])"
@keep: engMo
@normEngine: engMo
@release: burst
@release: exC
@release: ks
@release: md1
@release: md2

# ------------------------------------------------------------
# 8. ENGINE D - STOCHASTIC
# ------------------------------------------------------------
# tonal centre: F0 when reliable, else the centroid-derived reference
engSt = Create Sound from formula: "saf_Stochastic", 1, 0, dur, fs, "0"
@keep: engSt
bank = Create Sound from formula: "saf_bank", 1, 0, dur, fs, "0"
@keep: bank
for kOsc to 10
    u = randomUniform (0, 1)
    amp = randomUniform (0.4, 1) / (1 + 0.3 * kOsc)
    # smoothed random drift (cents-scale wander, larger when variable)
    drift# = zero# (nF)
    dv = 0
    for k to nF
        dv = 0.97 * dv + randomGauss (0, 0.02)
        drift# [k] = dv
    endfor
    @ctl: "drift", drift#
    cDr = ctl.id
    phk = Create Sound from formula: "saf_phk", 1, 0, dur, fs, "0"
    @keep: phk
    Formula: "if col = 1 then 0 else self [col - 1] + 2 * pi * min (0.45 * fs, object [f0a, col] * 2 ^ (u * (1 + 3 * object (cBr, x)) + object (cDr, x) * (0.3 + 2 * object (cVar, x)))) / fs fi"
    selectObject: bank
    Formula: "self + amp * sin (object [phk, col])"
    @release: phk
    @release: cDr
endfor
# particles: Hann-windowed sine grains, rate <- articulation density,
# frequency <- brightness distribution around the tonal centre
parts = Create Sound from formula: "saf_parts", 1, 0, dur, fs, "0"
@keep: parts
tg = 0.02
nGrains = 0
while tg < dur - 0.1 and nGrains < 2000
    kk = max (1, min (nF, round (tg / dt) + 1))
    if env# [kk] > 0.02
        gl = randomUniform (0.015, 0.08)
        gf = min (0.45 * fs, f0# [kk] * 2 ^ randomUniform (0, 1 + 3.5 * brightN# [kk]))
        ga = randomUniform (0.3, 1)
        Formula (part): tg, min (dur, tg + gl), 1, 1, "self + ga * (0.5 - 0.5 * cos (2 * pi * (x - tg) / gl)) * sin (2 * pi * gf * (x - tg))"
        nGrains += 1
        grT [nGrains] = tg
        grF [nGrains] = gf
        grA [nGrains] = ga
        grL [nGrains] = gl
    endif
    rate = 4 + 36 * densN# [kk] + 10 * varN# [kk]
    tg += -ln (randomUniform (1e-9, 1)) / rate
endwhile
# noise field: noisiness share through a brightness-controlled low-pass
nfield = Create Sound from formula: "saf_nfield", 1, 0, dur, fs, "randomGauss (0, 1)"
@keep: nfield
Formula: "if col = 1 then self else self [col - 1] + (0.03 + 0.6 * object (cBr, x)) * (self - self [col - 1]) fi"
@normEngine: bank
@normEngine: parts
@normEngine: nfield
selectObject: engSt
Formula: "0.9 * object [bank, col] * (0.4 + 0.6 * object (cVoic, x)) + 0.7 * object [parts, col] + 0.8 * object [nfield, col] * (0.2 + 0.8 * (1 - object (cVoic, x)))"
@normEngine: engSt
@release: bank
@release: parts
@release: nfield

# ------------------------------------------------------------
# 9. GESTURE-DRIVEN SPACE
# ------------------------------------------------------------
# rotation (degrees): melodic position (octave = 180 deg) + vibrato
rot# = zero# (nF)
for k to nF
    rot# [k] = sd * 15 * (stUse# [k] - stRef)
endfor
# hold rotation through silences (no motion without sound)
lastR = 0
for k to nF
    if active# [k]
        lastR = rot# [k]
    else
        rot# [k] = lastR
    endif
endfor
@smooth: rot#, spatial_smoothing_ms
rot# = smooth.out#
# vibrato: a subtle oscillation added AFTER the smoothing (which would
# otherwise average it away): +-0.5 semitone vibrato -> about +-9 degrees
for k to nF
    rot# [k] += sd * 25 * vib# [k] * active# [k]
endfor
# separation: articulation density + variability (gathered when sustained)
sep# = 0.5 * densN# + 0.5 * varN#
@smooth: sep#, spatial_smoothing_ms
sep# = smooth.out#
@pctl: sep#, active#, 0.5
sepRef = pctl.val
for k to nF
    sep# [k] = max (0.15, min (1, 0.55 + sd * (sep# [k] - sepRef)))
endfor
# spread: dynamics (crescendo widens, diminuendo narrows)
spr# = zero# (nF)
for k to nF
    spr# [k] = spreadUser * (0.2 + 0.6 * dyn# [k])
endfor
@smooth: spr#, spatial_smoothing_ms
spr# = smooth.out#
@ctl: "spread", spr#
cSpr = ctl.id
# per engine: azimuth and sqrt(weight) -> N-channel gain control Sound
base# = {-45, 45, -135, 135}
for eIdx to 4
    az# = rot# + base# [eIdx] * sep#
    if eIdx = 1
        azFM# = az#
    elsif eIdx = 2
        azFo# = az#
    elsif eIdx = 3
        azMo# = az#
    else
        azSt# = az#
    endif
    if eIdx = 1
        w# = wFM#
    elsif eIdx = 2
        w# = wFo#
    elsif eIdx = 3
        w# = wMo#
    else
        w# = wSt#
    endif
    @ctl: "az", az#
    cAz = ctl.id
    @ctl: "w", w#
    cW = ctl.id
    if nCh = 2
        # stereo: pan position p = sin(azimuth) -> equal-power L/R; the
        # spread moves part of the energy to the other side
        gid = Create Sound from formula: "saf_gain", 2, 0, dur, 1 / dt, "sqrt (max (0, object (cW, x))) * sqrt ((1 - object (cSpr, x)) * (if row = 1 then cos ((sin (object (cAz, x) * pi / 180) + 1) * pi / 4) else sin ((sin (object (cAz, x) * pi / 180) + 1) * pi / 4) fi) ^ 2 + object (cSpr, x) / 2)"
    else
        # ring of nCh speakers, speaker r at th_r = -180/N + (r-1) * 360/N:
        # a circular Gaussian window around the engine's azimuth, width
        # sigma = spacing * (0.45 + 1.6 * spread), normalised so that the
        # squared gains sum to 1 (energy-preserving, smooth across speaker
        # boundaries; every speaker gets its own mixture of the engines)
        spacing = 360 / nCh
        den = Create Sound from formula: "saf_den", 1, 0, dur, 1 / dt, "0"
        @keep: den
        for r to nCh
            th = -180 / nCh + (r - 1) * spacing
            Formula: "self + exp (-((((object (cAz, x) - th + 540) mod 360) - 180) ^ 2) / (2 * (spacing * (0.45 + 1.6 * object (cSpr, x))) ^ 2))"
        endfor
        gid = Create Sound from formula: "saf_gain", nCh, 0, dur, 1 / dt, "sqrt (max (0, object (cW, x))) * sqrt (exp (-((((object (cAz, x) - (-180 / nCh + (row - 1) * spacing) + 540) mod 360) - 180) ^ 2) / (2 * (spacing * (0.45 + 1.6 * object (cSpr, x))) ^ 2)) / object (den, x))"
        @release: den
    endif
    @keep: gid
    gain [eIdx] = gid
    @release: cAz
    @release: cW
endfor

# ------------------------------------------------------------
# 10. MIX, FINAL ENVELOPE, PEAK PROTECTION
# ------------------------------------------------------------
writeInfoLine: "Sound as Form: mixing and spatialising (" + string$ (nCh) + " channels)..."
if testMode and environment$ ("SOUND_AS_FORM_FAIL") = "mix"
    @fail: "injected test failure before mixing."
endif
g1 = gain [1]
g2 = gain [2]
g3 = gain [3]
g4 = gain [4]
outE# = zero# (nF)
for k to nF
    outE# [k] = (1 - ei) + ei * env# [k]
endfor
@ctl: "outEnv", outE#
cOut = ctl.id
res = Create Sound from formula: "saf_result", nCh, 0, dur, fs, "(object [engFM, col] * object (g1, x, row) + object [engFo, col] * object (g2, x, row) + object [engMo, col] * object (g3, x, row) + object [engSt, col] * object (g4, x, row)) * object (cOut, x)"
@keep: res
Formula: "if abs (self) < 1e6 then self else 0 fi"
Formula (part): 0, 0.005, 1, nCh, "self * (x / 0.005)"
Formula (part): dur - 0.005, dur, 1, nCh, "self * ((dur - x) / 0.005)"
pk = Get absolute extremum: 0, 0, "None"
if pk = undefined or pk <= 1e-9
    @fail: "the synthesis produced silence (no sounding frames survived the analysis)."
endif
Formula: "self * ceiling / pk"

# ------------------------------------------------------------
# 11. VERIFICATION FIGURES (always a short summary; extended in test mode)
# ------------------------------------------------------------
@pctl: f0#, voicedRaw#, 0.05
f0lo = pctl.val
@pctl: f0#, voicedRaw#, 0.95
f0hi = pctl.val
wErr = 0
wNeg = 0
for k to nF
    wErr = max (wErr, abs (wFM# [k] + wFo# [k] + wMo# [k] + wSt# [k] - 1))
    wNeg = min (wNeg, min (wFM# [k], wFo# [k], wMo# [k], wSt# [k]))
endfor
report$ = "Sound as Form - " + fixed$ (dur, 2) + " s, " + string$ (nCh) + " channels, " + string$ (fs) + " Hz" + newline$
report$ = report$ + "  pitch: " + (if pitchReliable then fixed$ (f0lo, 0) + "-" + fixed$ (f0hi, 0) + " Hz (" + fixed$ (100 * sum (voicedRaw#) / nF, 0) + " % voiced)" else "no reliable pitch - centroid-derived tonal reference" fi) + newline$
report$ = report$ + "  onsets: " + string$ (nOn) + ", re-plucks: " + string$ (nReplucks) + ", particles: " + string$ (nGrains) + ", valid formant frames: " + string$ (nFmtValid) + newline$
report$ = report$ + "  vector X " + fixed$ (min (vx#), 2) + "-" + fixed$ (max (vx#), 2) + ", Y " + fixed$ (min (vy#), 2) + "-" + fixed$ (max (vy#), 2) + " (reference " + fixed$ (xRef, 2) + ", " + fixed$ (yRef, 2) + "); mean weights FM " + fixed$ (mean (wFM#), 2) + " Formant " + fixed$ (mean (wFo#), 2) + " Modal " + fixed$ (mean (wMo#), 2) + " Stochastic " + fixed$ (mean (wSt#), 2) + newline$
if testMode
    report$ = report$ + "TEST weights: max |sum - 1| = " + fixed$ (wErr, 12) + ", min weight = " + fixed$ (wNeg, 6) + newline$
    report$ = report$ + "TEST vector range X " + fixed$ (max (vx#) - min (vx#), 3) + " Y " + fixed$ (max (vy#) - min (vy#), 3) + newline$
    line$ = "TEST f0 control at 10 points:"
    for i to 10
        line$ = line$ + " " + fixed$ (f0# [max (1, round (i * nF / 11))], 1)
    endfor
    report$ = report$ + line$ + newline$
    report$ = report$ + "TEST rotation range " + fixed$ (max (rot#) - min (rot#), 1) + " deg, separation " + fixed$ (min (sep#), 2) + "-" + fixed$ (max (sep#), 2) + newline$
    # engines: pitch following (FM), distinctness (spectral correlation)
    selectObject: engFM
    # pitch following: analyse the FORMANT engine (glottal source) and the
    # modal engine's Karplus-Strong string against the control trajectory
    # (search range +-0.4 octave around the controlled region)
    for chk to 2
        selectObject: if chk = 1 then engFo else engMo fi
        pChk = To Pitch (filtered autocorrelation): 0, max (40, 0.75 * f0lo), min (1500, 1.33 * f0hi), 15, "no", 0.03, 0.02, 0.5, 0.055, 0.35, 0.14
        @keep: pChk
        nCmp = 0
        errSum = 0
        errMax = 0
        for k to nF
            if voicedRaw# [k] and active# [k]
                fo = Get value at time: (k - 0.5) * dt, "Hertz", "linear"
                if fo <> undefined
                    d = abs (12 * log2 (fo / f0# [k]))
                    nCmp += 1
                    errSum += d
                    errMax = max (errMax, d)
                endif
            endif
        endfor
        @release: pChk
        report$ = report$ + "TEST " + (if chk = 1 then "formant" else "modal/KS" fi) + " pitch vs control: " + string$ (nCmp) + " frames, mean |error| " + fixed$ (if nCmp > 0 then errSum / nCmp else -1 fi, 3) + " st, max " + fixed$ (errMax, 3) + " st" + newline$
    endfor
    # FM: the carrier phase increment equals 2 pi f0 / fs by construction
    phStep = Create Sound from formula: "saf_phs", 1, 0, dur, fs, "if col = 1 then 0 else abs ((object [phC, col] - object [phC, col - 1]) * fs / (2 * pi) - object [f0a, col]) fi"
    @keep: phStep
    phErr = Get maximum: 0, 0, "None"
    @release: phStep
    report$ = report$ + "TEST FM carrier: max |instantaneous frequency - control| " + fixed$ (phErr, 9) + " Hz (no phase reset)" + newline$
    # engine character: spectral centroid, harmonicity, envelope fluctuation
    for eIdx to 4
        eng [eIdx] = if eIdx = 1 then engFM else if eIdx = 2 then engFo else if eIdx = 3 then engMo else engSt fi fi fi
        selectObject: eng [eIdx]
        spE = To Spectrum: "yes"
        @keep: spE
        cgE = Get centre of gravity: 2
        @release: spE
        selectObject: eng [eIdx]
        hE = To Harmonicity (cc): 0.01, max (40, 0.5 * f0lo), 0.1, 1.0
        @keep: hE
        hnrE = Get mean: 0, 0
        @release: hE
        selectObject: eng [eIdx]
        iE = To Intensity: max (40, 0.5 * f0lo), 0.01, "yes"
        @keep: iE
        sdI = Get standard deviation: 0, 0
        @release: iE
        report$ = report$ + "TEST engine " + string$ (eIdx) + ": centroid " + fixed$ (cgE, 0) + " Hz, HNR " + fixed$ (hnrE, 1) + " dB, intensity fluctuation " + fixed$ (sdI, 1) + " dB" + newline$
    endfor
    # FM phase continuity: largest sample step vs the analytic bound
    selectObject: engFM
    stp = Copy: "saf_step"
    @keep: stp
    Formula: "if col = 1 then 0 else abs (object [engFM, col] - object [engFM, col - 1]) fi"
    stepMax = Get maximum: 0, 0, "None"
    selectObject: engFM
    fmPk = Get absolute extremum: 0, 0, "None"
    bound = fmPk * 2 * pi * f0hi * (1 + 2 * 5.0) / fs
    report$ = report$ + "TEST FM largest sample step " + fixed$ (stepMax, 4) + " (smooth-signal bound " + fixed$ (bound, 4) + ")" + newline$
    # spatial: channel RMS + inter-channel correlation + gain power sums
    for c to nCh
        sq = Create Sound from formula: "saf_sq", 1, 0, dur, fs, "object [res, c, col] ^ 2"
        @keep: sq
        msq = Get mean: 0, 0, 0
        chRms [c] = sqrt (msq)
        @release: sq
    endfor
    line$ = "TEST channel rms:"
    for c to nCh
        line$ = line$ + " " + fixed$ (chRms [c], 4)
    endfor
    report$ = report$ + line$ + newline$
    maxCorr = -1
    for a to nCh - 1
        for b from a + 1 to nCh
            caV = chRms [a]
            cbV = chRms [b]
            ccS = Create Sound from formula: "saf_cc", 1, 0, dur, fs, "object [res, a, col] * object [res, b, col]"
            @keep: ccS
            mab = Get mean: 0, 0, 0
            @release: ccS
            maxCorr = max (maxCorr, mab / max (caV * cbV, 1e-20))
        endfor
    endfor
    report$ = report$ + "TEST max inter-channel correlation " + fixed$ (maxCorr, 3) + " (1.000 would be a duplicated channel)" + newline$
    gErr = 0
    gJump = 0
    for eIdx to 4
        selectObject: gain [eIdx]
        nG = Get number of samples
        for k to nG
            pw = 0
            for c to nCh
                pw += object [gain [eIdx], c, k] ^ 2
            endfor
            wk = if eIdx = 1 then wFM# [k] else if eIdx = 2 then wFo# [k] else if eIdx = 3 then wMo# [k] else wSt# [k] fi fi fi
            gErr = max (gErr, abs (pw - wk))
            if k > 1
                for c to nCh
                    gJump = max (gJump, abs (object [gain [eIdx], c, k] - object [gain [eIdx], c, k - 1]))
                endfor
            endif
        endfor
    endfor
    report$ = report$ + "TEST gain power vs weight max error " + fixed$ (gErr, 9) + ", largest 10 ms gain change " + fixed$ (gJump, 4) + newline$
endif

# ------------------------------------------------------------
# LISTENING SCORE - procedures
#   Graphic vocabulary (one colour = one synthesis family, everywhere):
#     FM          violet  continuous ribbon on the pitch trajectory; thin
#                         strands above it = FM sidebands (their number
#                         follows the modulation index; a dashed strand =
#                         the inharmonic 1:sqrt2 component); a dotted
#                         ribbon = pitch bridged through unvoiced sound
#     Formant     amber   nested resonance ellipses at the synthetic
#                         formants (height = bandwidth), joined along F2
#     Modal / KS  teal    excitation strokes at the real plucks / re-plucks,
#                         tapering decay trails at the string pitch and the
#                         two bar modes (length = the engine's decay time);
#                         a faint trail where the string is bowed
#     Stochastic  grey    the actual particles (one dot per grain, at its
#                         frequency), the oscillator-bank region as light
#                         hatching, the filtered noise field as a regular
#                         stipple whose density = the noise share
#   Opacity and thickness of every mark = that engine's ACTUAL contribution
#   at that moment: frame RMS of the engine signal x sqrt(vector weight) x
#   final envelope.  Pauses therefore stay empty, crescendi grow, and the
#   vector's timbral motion appears as one family of marks thinning while
#   another thickens.  Vertical axis of the main score: frequency (log,
#   60 Hz - 8 kHz).  Lower strip: space (stereo: left-right; ring: azimuth
#   with the real speaker positions), each engine's actual azimuth plus
#   the direction measured from the rendered channels (dashed) and its
#   diffuseness (grey band).
# ------------------------------------------------------------
procedure scoreData
    .aS = 1 - exp (-1 / (0.02 * fs))
    for .e to 4
        .id = if .e = 1 then engFM else if .e = 2 then engFo else if .e = 3 then engMo else engSt fi fi fi
        .tmp = Create Sound from formula: "saf_sc", 1, 0, dur, fs, "object [.id, col] ^ 2"
        @keep: .tmp
        Formula: "if col = 1 then self else self [col - 1] + .aS * (self - self [col - 1]) fi"
        .v# = zero# (nF)
        for .k to nF
            .w = if .e = 1 then wFM# [.k] else if .e = 2 then wFo# [.k] else if .e = 3 then wMo# [.k] else wSt# [.k] fi fi fi
            .v# [.k] = sqrt (max (0, object (.tmp, (.k - 0.5) * dt))) * sqrt (max (0, .w)) * outE# [.k]
        endfor
        @release: .tmp
        if .e = 1
            cFM# = .v#
        elsif .e = 2
            cFo# = .v#
        elsif .e = 3
            cMo# = .v#
        else
            cSt# = .v#
        endif
    endfor
    cMax = max (max (cFM#), max (cFo#), max (cMo#), max (cSt#), 1e-12)
    # rendered result: per-channel energy (30 ms smoothing) per frame
    .aR = 1 - exp (-1 / (0.03 * fs))
    for .c to nCh
        .tmp = Create Sound from formula: "saf_ch", 1, 0, dur, fs, "object [res, .c, col] ^ 2"
        @keep: .tmp
        Formula: "if col = 1 then self else self [col - 1] + .aR * (self - self [col - 1]) fi"
        for .k to nF
            chE [.c, .k] = max (0, object (.tmp, (.k - 0.5) * dt))
        endfor
        @release: .tmp
    endfor
    rPos# = zero# (nF)
    rConc# = zero# (nF)
    rTot# = zero# (nF)
    for .k to nF
        .tot = 0
        for .c to nCh
            .tot += chE [.c, .k]
        endfor
        rTot# [.k] = .tot
        if .tot > 1e-12
            if nCh = 2
                .b = (chE [2, .k] - chE [1, .k]) / .tot
                rPos# [.k] = 2 / pi * arcsin (max (-1, min (1, .b)))
                rConc# [.k] = abs (.b)
            else
                .sx = 0
                .sy = 0
                for .c to nCh
                    .th = (-180 / nCh + (.c - 1) * 360 / nCh) * pi / 180
                    .sx += chE [.c, .k] * sin (.th)
                    .sy += chE [.c, .k] * cos (.th)
                endfor
                rPos# [.k] = arctan2 (.sx, .sy) * 180 / pi
                rConc# [.k] = sqrt (.sx ^ 2 + .sy ^ 2) / .tot
            endif
        endif
    endfor
    rMax = max (max (rTot#), 1e-20)
endproc

procedure mixc: .r, .g, .b, .a
    # an engine colour at opacity .a, mixed over the white page
    .a = max (0, min (1, .a))
    .c$ = "{" + fixed$ (1 - .a * (1 - .r), 2) + ", " + fixed$ (1 - .a * (1 - .g), 2) + ", " + fixed$ (1 - .a * (1 - .b), 2) + "}"
endproc

procedure dtx: .x, .y, .size, .col$, .h$, .txt$
    demo Font size: .size
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Colour: .col$
    demo Text: .x, .h$, .y, "half", .txt$
endproc

procedure scoreLayout
    # Demo coordinates 0..100 x 0..100
    sxL = 7.5
    sxR = 97.5
    syB = 33
    syT = 86
    ssB = 14
    ssT = 28.5
    fLo = 60
    fHi = min (8000, fs / 2)
    sxk = (sxR - sxL) / dur
    syk = (syT - syB) / ln (fHi / fLo)
    # engine colours (violet, amber, teal, neutral grey)
    colR [1] = 0.48
    colG [1] = 0.32
    colB [1] = 0.72
    colR [2] = 0.88
    colG [2] = 0.62
    colB [2] = 0.18
    colR [3] = 0.13
    colG [3] = 0.55
    colB [3] = 0.55
    colR [4] = 0.42
    colG [4] = 0.42
    colB [4] = 0.42
    # decimation: at most ~360 columns, whatever the duration
    stp = max (1, floor ((nF + 359) / 360))
endproc

procedure scoreFrame
    demo Erase all
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: "{1.00, 1.00, 1.00}", 0, 100, 0, 100
    # header
    @dtx: 1.5, 95.5, 16, "{0.15, 0.15, 0.20}", "left", "##Sound as Form##"
    @dtx: 1.5, 91, 11, "{0.35, 0.35, 0.42}", "left", "%%Spectromorphological Listening Score%"
    chName$ = if nCh = 2 then "stereo (2)" else if nCh = 4 then "quadraphonic (4)" else "octophonic (8)" fi fi
    @dtx: 98.5, 95.5, 10, "{0.35, 0.35, 0.42}", "right", fixed$ (dur, 1) + " s  -  " + chName$
    @dtx: 98.5, 91, 10, "{0.35, 0.35, 0.42}", "right", "FM  -  Formant  -  Modal  -  Stochastic"
    # time grid (light, behind the notation)
    tStep = if dur <= 3 then 0.5 else if dur <= 12 then 1 else if dur <= 40 then 5 else 10 fi fi fi
    demo Line width: 0.6
    demo Dotted line
    t = tStep
    while t < dur - 1e-9
        demo Colour: "{0.86, 0.86, 0.86}"
        demo Draw line: sxL + t * sxk, syB, sxL + t * sxk, syT
        demo Draw line: sxL + t * sxk, ssB, sxL + t * sxk, ssT
        t += tStep
    endwhile
    demo Solid line
    t = 0
    tDec = if tStep < 1 then 1 else 0 fi
    while t <= dur + 1e-9
        tLab$ = fixed$ (t, tDec) + " s"
        @dtx: sxL + t * sxk, syB - 1.7, 8, "{0.45, 0.45, 0.50}", "centre", tLab$
        t += tStep
    endwhile
    # frequency references (log axis)
    fRef# = {100, 250, 500, 1000, 2000, 4000, 8000}
    for iRef to size (fRef#)
        f = fRef# [iRef]
        if f >= fLo and f <= fHi
            yy = syB + ln (f / fLo) * syk
            demo Colour: "{0.92, 0.92, 0.92}"
            demo Line width: 0.5
            demo Draw line: sxL, yy, sxR, yy
            fLab$ = if f >= 1000 then fixed$ (f / 1000, 0) + "k" else fixed$ (f, 0) fi
            @dtx: sxL - 0.6, yy, 8, "{0.50, 0.50, 0.55}", "right", fLab$
        endif
    endfor
    @dtx: 1.2, syT + 1.6, 8, "{0.50, 0.50, 0.55}", "left", "Hz"
endproc

procedure scoreStochastic
    # 1 oscillator-bank region: light vertical hatching from the tonal
    #   centre up to its brightness-dependent top (2^(1 + 3 b) x centre)
    demo Line width: 0.5
    for k from 1 to nF
        if (k - 1) mod (2 * stp) = 0
            a = sqrt (cSt# [k] / cMax) * 0.9 * (0.4 + 0.6 * voic# [k]) * 0.45
            if a > 0.03
                xx = sxL + (k - 0.5) * dt * sxk
                y1 = max (syB, min (syT, syB + ln (f0# [k] / fLo) * syk))
                y2 = max (syB, min (syT, syB + ln (f0# [k] * 2 ^ (1 + 3 * brightN# [k]) / fLo) * syk))
                @mixc: colR [4], colG [4], colB [4], a
                demo Colour: mixc.c$
                demo Draw line: xx, y1, xx, y2
            endif
        endif
    endfor
    # 2 noise field: regular stipple (no random marks) from 200 Hz up to the
    #   one-pole cut-off; rows per column = noise share x contribution
    for k from 1 to nF
        if (k - 1) mod (3 * stp) = 0
            share = 0.8 * (0.2 + 0.8 * (1 - voic# [k]))
            a = sqrt (cSt# [k] / cMax)
            nDots = round (12 * share * a)
            if nDots >= 1
                alpha = 0.03 + 0.6 * brightN# [k]
                fc = max (250, min (fHi, -ln (1 - alpha) * fs / (2 * pi)))
                xx = sxL + (k - 0.5) * dt * sxk
                @mixc: colR [4], colG [4], colB [4], 0.35 + 0.4 * a
                for q to nDots
                    ff = 200 * (fc / 200) ^ ((q - 0.5) / nDots)
                    yy = max (syB, min (syT, syB + ln (ff / fLo) * syk))
                    demo Paint circle (mm): mixc.c$, xx, yy, 0.35
                endfor
            endif
        endif
    endfor
    # 3 particles: one dot per synthesised grain, at its time and frequency
    for i to nGrains
        k = max (1, min (nF, round (grT [i] / dt) + 1))
        a = sqrt (cSt# [k] / cMax)
        if a > 0.05
            yy = max (syB, min (syT, syB + ln (grF [i] / fLo) * syk))
            @mixc: colR [4], colG [4], colB [4], 0.25 + 0.75 * a
            demo Paint circle (mm): mixc.c$, sxL + (grT [i] + grL [i] / 2) * sxk, yy, 0.5 + 1.8 * grA [i] * sqrt (grL [i] / 0.08) * a
        endif
    endfor
endproc

procedure scoreFormant
    # nested resonance ellipses every ~120 ms (fewer for long phrases)
    fstep = max (12, 4 * stp)
    prevOk = 0
    for k from 1 to nF
        if (k - 1) mod fstep = 0
            a = sqrt (cFo# [k] / cMax)
            if a > 0.06
                xx = sxL + (k - 0.5) * dt * sxk
                hw = 0.42 * fstep * dt * sxk * (0.55 + 0.45 * a)
                for fn to 3
                    ff = 1.12 * (if fn = 1 then fF1# [k] else if fn = 2 then fF2# [k] else fF3# [k] fi fi)
                    bb = 0.6 * (if fn = 1 then fB1# [k] else if fn = 2 then fB2# [k] else fB3# [k] fi fi)
                    bb = max (40, min (300, bb))
                    yc = syB + ln (ff / fLo) * syk
                    hh = max (0.7, (ln ((ff + bb) / fLo) - ln (max (fLo, ff - bb) / fLo)) * syk / 2)
                    if yc > syB and yc < syT
                        @mixc: colR [2], colG [2], colB [2], 0.25 * a
                        demo Paint ellipse: mixc.c$, xx - hw, xx + hw, max (syB, yc - hh), min (syT, yc + hh)
                        @mixc: colR [2], colG [2], colB [2], 0.4 + 0.6 * a
                        demo Colour: mixc.c$
                        demo Line width: 0.6 + 1.2 * a
                        demo Draw ellipse: xx - hw * 0.55, xx + hw * 0.55, max (syB, yc - hh * 0.55), min (syT, yc + hh * 0.55)
                    endif
                endfor
                # joined along F2: a connected vowel-like region
                y2 = syB + ln (1.12 * fF2# [k] / fLo) * syk
                if prevOk
                    @mixc: colR [2], colG [2], colB [2], 0.35 * a
                    demo Colour: mixc.c$
                    demo Line width: 0.8
                    demo Draw line: px, py, xx, y2
                endif
                px = xx
                py = y2
                prevOk = 1
            else
                prevOk = 0
            endif
        endif
    endfor
endproc

procedure scoreFM
    for k from 1 to nF - stp
        if (k - 1) mod stp = 0
            a = sqrt (cFM# [k] / cMax)
            if a > 0.04
                x1 = sxL + (k - 0.5) * dt * sxk
                x2 = sxL + (k - 0.5 + stp) * dt * sxk
                y1 = syB + ln (f0# [k] / fLo) * syk
                y2 = syB + ln (f0# [k + stp] / fLo) * syk
                if y1 > syB and y1 < syT
                    if pitchReliable and voicedRaw# [k]
                        # the tonal ribbon: thickness = contribution
                        hh = 0.25 + 1.7 * a
                        @mixc: colR [1], colG [1], colB [1], 0.3 + 0.7 * a
                        demo Paint rectangle: mixc.c$, x1, x2, max (syB, (y1 + y2) / 2 - hh), min (syT, (y1 + y2) / 2 + hh)
                    else
                        # bridged / centroid-derived pitch: dotted, not a melody
                        if (k - 1) mod (3 * stp) = 0
                            @mixc: colR [1], colG [1], colB [1], 0.25 + 0.5 * a
                            demo Paint circle (mm): mixc.c$, x1, y1, 0.6
                        endif
                    endif
                    # sidebands: number follows the modulation index
                    idx = 0.6 + 4.4 * brightN# [k] * (0.35 + 0.65 * dyn# [k])
                    nSb = min (4, round (idx))
                    demo Line width: 0.6
                    @mixc: colR [1], colG [1], colB [1], 0.15 + 0.45 * a
                    demo Colour: mixc.c$
                    for h from 2 to nSb + 1
                        ya = syB + ln (h * f0# [k] / fLo) * syk
                        yb = syB + ln (h * f0# [k + stp] / fLo) * syk
                        if ya < syT and yb < syT
                            demo Draw line: x1, ya, x2, yb
                        endif
                    endfor
                    if varN# [k] > 0.5
                        demo Dashed line
                        ya = syB + ln (1.414 * f0# [k] / fLo) * syk
                        yb = syB + ln (1.414 * f0# [k + stp] / fLo) * syk
                        demo Draw line: x1, ya, x2, yb
                        demo Solid line
                    endif
                endif
            endif
        endif
    endfor
endproc

procedure scoreModal
    # bowed (sustained) string: a faint continuous trail at the string pitch
    demo Line width: 0.7
    demo Dotted line
    for k from 1 to nF - stp
        if (k - 1) mod stp = 0 and sus# [k] > 0.5
            a = sqrt (cMo# [k] / cMax)
            if a > 0.05
                @mixc: colR [3], colG [3], colB [3], 0.25 + 0.4 * a
                demo Colour: mixc.c$
                demo Draw line: sxL + (k - 0.5) * dt * sxk, syB + ln (f0# [k] / fLo) * syk - 0.8, sxL + (k - 0.5 + stp) * dt * sxk, syB + ln (f0# [k + stp] / fLo) * syk - 0.8
            endif
        endif
    endfor
    demo Solid line
    # excitation events: detected onsets (strength) and sustain re-plucks
    nEv = nOn + nReplucks
    for ev to nEv
        if ev <= nOn
            te = onT [ev]
            se = 0.4 + 0.6 * onS [ev]
        else
            te = rpT [ev - nOn]
            se = 0.45
        endif
        k = max (1, min (nF, round (te / dt) + 1))
        a = sqrt (cMo# [k] / cMax) * se
        if a > 0.05 and te >= 0 and te < dur
            xe = sxL + te * sxk
            # decay time of the string at this moment (the engine's T60)
            t60 = 0.6 + 2.4 * (1 - varN# [k])
            tEnd = min (dur, te + 0.5 * t60)
            modeShare = (0.15 + 0.6 * varN# [k]) / (1 + 0.15 + 0.6 * varN# [k])
            for mi to 3
                ratio = if mi = 1 then 1 else if mi = 2 then 2.756 else 5.404 fi fi
                wpart = if mi = 1 then 1 else modeShare fi
                # tapering trail: four segments, thinner and lighter
                for sg to 4
                    ta = te + (sg - 1) / 4 * (tEnd - te)
                    tb = te + sg / 4 * (tEnd - te)
                    ka = max (1, min (nF, round (ta / dt) + 1))
                    kb = max (1, min (nF, round (tb / dt) + 1))
                    ya = syB + ln (ratio * f0# [ka] / fLo) * syk
                    yb = syB + ln (ratio * f0# [kb] / fLo) * syk
                    if ya < syT and yb < syT
                        @mixc: colR [3], colG [3], colB [3], a * wpart * (1.1 - 0.22 * sg)
                        demo Colour: mixc.c$
                        demo Line width: max (0.4, (2.6 - 0.5 * sg) * a * wpart + 0.3)
                        demo Draw line: sxL + ta * sxk, ya, sxL + tb * sxk, yb
                    endif
                endfor
            endfor
            # the excitation stroke: a sharp vertical attack through the modes
            ylo = max (syB, syB + ln (0.8 * f0# [k] / fLo) * syk)
            yhi = min (syT, syB + ln (5.404 * 1.15 * f0# [k] / fLo) * syk)
            @mixc: colR [3], colG [3], colB [3], 0.35 + 0.65 * a
            demo Colour: mixc.c$
            demo Line width: 0.8 + 2.2 * a
            demo Draw line: xe, ylo, xe, yhi
            demo Draw line: xe, yhi, xe + 0.5, yhi - 1.2
        endif
    endfor
endproc

procedure scoreSpace
    # strip frame, labels, speaker references
    demo Line width: 0.5
    demo Colour: "{0.80, 0.80, 0.82}"
    demo Draw rectangle: sxL, sxR, ssB, ssT
    @dtx: sxR, ssT + 1.5, 8, "{0.50, 0.50, 0.55}", "right", if nCh = 2 then "space: left - right" else "space: azimuth, speakers 1-" + string$ (nCh) fi
    if nCh = 2
        spLo = -1
        spHi = 1
        @dtx: sxL - 0.6, ssT - 0.8, 8, "{0.50, 0.50, 0.55}", "right", "L"
        @dtx: sxL - 0.6, ssB + 0.8, 8, "{0.50, 0.50, 0.55}", "right", "R"
        @dtx: sxL - 0.6, (ssB + ssT) / 2, 8, "{0.50, 0.50, 0.55}", "right", "C"
        demo Colour: "{0.90, 0.90, 0.90}"
        demo Dotted line
        demo Draw line: sxL, (ssB + ssT) / 2, sxR, (ssB + ssT) / 2
        demo Solid line
    else
        spLo = -180
        spHi = 180
        for r to nCh
            th = ((-180 / nCh + (r - 1) * 360 / nCh + 180) mod 360) - 180
            yy = ssT - (th - spLo) / (spHi - spLo) * (ssT - ssB)
            demo Colour: "{0.88, 0.88, 0.90}"
            demo Dotted line
            demo Draw line: sxL, yy, sxR, yy
            demo Solid line
            @dtx: sxL - 0.6, yy, 7, "{0.50, 0.50, 0.55}", "right", string$ (r)
        endfor
    endif
    # spatial position -> strip height (top = left / -180, bottom = right / +180)
    # diffuseness of the rendered image: grey band around its direction
    for k from 1 to nF
        if (k - 1) mod stp = 0 and rTot# [k] > 1e-4 * rMax
            pv = rPos# [k]
            wv = (1 - rConc# [k]) * (if nCh = 2 then 0.6 else 70 fi)
            ya = ssT - (min (spHi, pv + wv) - spLo) / (spHi - spLo) * (ssT - ssB)
            yb = ssT - (max (spLo, pv - wv) - spLo) / (spHi - spLo) * (ssT - ssB)
            @mixc: 0.5, 0.5, 0.5, 0.18 * sqrt (rTot# [k] / rMax)
            demo Paint rectangle: mixc.c$, sxL + (k - 0.5) * dt * sxk, min (sxR, sxL + (k - 0.5 + stp) * dt * sxk), max (ssB, yb), min (ssT, ya)
        endif
    endfor
    # each engine's actual position (shared rotation + its own offset)
    for eg to 4
        for k from 1 to nF - stp
            if (k - 1) mod stp = 0
                ce = if eg = 1 then cFM# [k] else if eg = 2 then cFo# [k] else if eg = 3 then cMo# [k] else cSt# [k] fi fi fi
                a = sqrt (ce / cMax)
                if a > 0.06
                    az1 = if eg = 1 then azFM# [k] else if eg = 2 then azFo# [k] else if eg = 3 then azMo# [k] else azSt# [k] fi fi fi
                    az2 = if eg = 1 then azFM# [k + stp] else if eg = 2 then azFo# [k + stp] else if eg = 3 then azMo# [k + stp] else azSt# [k + stp] fi fi fi
                    if nCh = 2
                        v1 = sin (az1 * pi / 180)
                        v2 = sin (az2 * pi / 180)
                    else
                        v1 = ((az1 + 180) mod 360) - 180
                        v2 = ((az2 + 180) mod 360) - 180
                    endif
                    if abs (v2 - v1) < (spHi - spLo) / 2
                        @mixc: colR [eg], colG [eg], colB [eg], 0.3 + 0.7 * a
                        demo Colour: mixc.c$
                        demo Line width: 0.6 + 2.0 * a
                        demo Draw line: sxL + (k - 0.5) * dt * sxk, ssT - (v1 - spLo) / (spHi - spLo) * (ssT - ssB), sxL + (k - 0.5 + stp) * dt * sxk, ssT - (v2 - spLo) / (spHi - spLo) * (ssT - ssB)
                    endif
                endif
            endif
        endfor
    endfor
    # direction measured from the rendered channels (dashed)
    demo Dashed line
    demo Line width: 1.0
    demo Colour: "{0.15, 0.15, 0.18}"
    for k from 1 to nF - stp
        if (k - 1) mod stp = 0 and rTot# [k] > 1e-3 * rMax and rTot# [k + stp] > 1e-3 * rMax
            v1 = rPos# [k]
            v2 = rPos# [k + stp]
            if abs (v2 - v1) < (spHi - spLo) / 2
                demo Draw line: sxL + (k - 0.5) * dt * sxk, ssT - (v1 - spLo) / (spHi - spLo) * (ssT - ssB), sxL + (k - 0.5 + stp) * dt * sxk, ssT - (v2 - spLo) / (spHi - spLo) * (ssT - ssB)
            endif
        endif
    endfor
    demo Solid line
endproc

procedure scoreLegend
    demo Paint rectangle: "{0.94, 0.94, 0.94}", 0.8, 99.2, 0.8, 10.2
    demo Colour: "{0.82, 0.82, 0.84}"
    demo Line width: 0.5
    demo Draw rectangle: 0.8, 99.2, 0.8, 10.2
    # four families
    demo Paint rectangle: "{0.48, 0.32, 0.72}", 2, 5, 7.0, 8.2
    @dtx: 5.8, 7.6, 9, "{0.25, 0.25, 0.30}", "left", "FM: tonal ribbon on the pitch, strands = sidebands"
    demo Colour: "{0.88, 0.62, 0.18}"
    demo Line width: 1.2
    demo Draw ellipse: 2.2, 4.8, 2.6, 4.4
    @dtx: 5.8, 3.5, 9, "{0.25, 0.25, 0.30}", "left", "Formant: resonance ellipses (height = bandwidth)"
    demo Colour: "{0.13, 0.55, 0.55}"
    demo Line width: 2
    demo Draw line: 36.5, 6.6, 36.5, 9.0
    demo Line width: 1
    demo Draw line: 36.5, 7.2, 39.5, 7.2
    @dtx: 40.3, 7.6, 9, "{0.25, 0.25, 0.30}", "left", "Modal: pluck stroke, decay trails at string + bar modes"
    demo Paint circle (mm): "{0.42, 0.42, 0.42}", 37, 3.5, 1.2
    demo Paint circle (mm): "{0.42, 0.42, 0.42}", 38.3, 4.2, 0.7
    demo Paint circle (mm): "{0.62, 0.62, 0.62}", 39.2, 3.0, 0.4
    @dtx: 40.3, 3.5, 9, "{0.25, 0.25, 0.30}", "left", "Stochastic: grains (dots), oscillator band, noise stipple"
    @dtx: 73, 7.6, 9, "{0.25, 0.25, 0.30}", "left", "Opacity / thickness = engine's actual contribution"
    demo Colour: "{0.15, 0.15, 0.18}"
    demo Dashed line
    demo Line width: 1
    demo Draw line: 73, 3.5, 76, 3.5
    demo Solid line
    @dtx: 76.8, 3.5, 9, "{0.25, 0.25, 0.30}", "left", "space: rendered direction (grey = diffuse)"
endproc

procedure drawScore
    @scoreLayout
    @scoreFrame
    @scoreStochastic
    @scoreFormant
    @scoreFM
    @scoreModal
    @scoreSpace
    # main score frame
    demo Colour: "{0.80, 0.80, 0.82}"
    demo Line width: 0.5
    demo Draw rectangle: sxL, sxR, syB, syT
    @scoreLegend
    demoShow ()
endproc

# ------------------------------------------------------------
# 11b. LISTENING-SCORE DATA (only with Show_graphic_score): measured from
#      the actual engine signals and the rendered multichannel result,
#      reduced to 10 ms frame vectors so that no object outlives this step
# ------------------------------------------------------------
if show_graphic_score
    @scoreData
endif

# ------------------------------------------------------------
# 12. OUTPUT: keep exactly one new Sound, remove everything else
# ------------------------------------------------------------
base$ = "Sound_as_Form_" + suffix$
name$ = base$
# collision-safe name: look at the existing objects without changing them
selectObject ( )
select all
nAll = numberOfSelected ()
for i to nAll
    allId [i] = selected (i)
    allName$ [i] = selected$ (i)
endfor
nTry = 1
taken = 1
while taken
    taken = 0
    for i to nAll
        if allName$ [i] = "Sound " + name$
            taken = 1
        endif
    endfor
    if taken
        nTry += 1
        name$ = base$ + "_" + string$ (nTry)
    endif
endwhile
# untrack the result, remove all intermediates
for i to nTrack
    if track [i] = res
        track [i] = 0
    endif
endfor
@cleanup
selectObject: res
Rename: name$
report$ = report$ + "Result: Sound " + name$ + " (" + string$ (nCh) + " channels, peak " + fixed$ (ceiling, 2) + ")"
writeInfoLine: report$

# ------------------------------------------------------------
# 13. SPECTROMORPHOLOGICAL LISTENING SCORE (Demo window; drawn from the
#     frame vectors only - no Praat object is needed or created, nothing
#     is saved; the Demo window stays open, no waiting loop)
# ------------------------------------------------------------
if show_graphic_score
    @drawScore
    selectObject: res
endif

# Audition the completed output only after all temporary objects are removed.
# Keep the result Sound selected and available in the Objects window.
selectObject: res
# (automated GUI tests on machines without an audio device set
#  SOUND_AS_FORM_NOPLAY=1 together with the test hook; normal use always plays)
if not (testMode and environment$ ("SOUND_AS_FORM_NOPLAY") = "1")
    Play
endif
