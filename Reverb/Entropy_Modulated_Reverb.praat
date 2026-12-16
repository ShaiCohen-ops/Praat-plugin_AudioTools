# ============================================================
# Praat AudioTools - Entropy_Modulated_Reverb.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.5.1 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Entropy-Modulated Dynamic Reverb. The normalized spectral
#   entropy of the source (tonal = low, noisy = high) steers two
#   synthetic spaces: a DARK space (long, strong high-frequency
#   damping) and a BRIGHT space (shorter, high frequencies decay
#   almost as slowly as the mids). Entropy also drives a dynamic
#   wet send. Two architectures:
#     Output morphing - both spaces are rendered in full and the
#                       current sound re-weights the whole field,
#                       including tails of earlier events.
#     Input routing   - the source is split before convolution, so
#                       every event leaves its own trace in the
#                       space chosen when it sounded.
#
# ============================================================
#
# Changelog v0.5.1 (form unchanged from v0.5.0):
#   - Per-frame analysis coverage: each frame's in-band energy is
#     compared with its full-band energy; frames with < 1% inside the
#     analysis band (residue, not signal - broadband noise keeps
#     ~20-40% in band and is NOT held) hold the last reliable value, and the energy gate
#     is measured on full-band frame energy. A source living entirely
#     above the band now gives a neutral 0.5, not entropy of residue.
#   - Dry only (0% wet) is decided before any processing and returns
#     a copy of the original, including its time domain.
#   - The short-sound decision is made before resampling (1-2 sample
#     sounds in Fast mode no longer crash).
#   - RT60 inputs below 0.05 s are raised to 0.05 s and reported; the
#     per-band floor (max of 0.05 s and 10% of the mid RT60) is
#     reported when it changes a band. Chart and Info say "Target
#     band RT60" (envelope targets, not measurements).
#   - Summary shows "natural decay" in Input routing.
#   - Bands above the Nyquist frequency are marked n/a in Info and
#     drawn greyed in the RT60 chart.
#
# Changelog v0.5.0 (form changed - see FORM below):
#   IR / reverb
#   - Frequency-dependent decay: each IR is built from four bands
#     (<250, 250-1000, 1000-4000, >4000 Hz, complementary raised-
#     cosine crossovers, exact reconstruction when all RTs are equal),
#     each with its own exponential envelope. Damping now means
#     high-frequency absorption: band RT = RT60 x {1+0.25d, 1,
#     1-0.45d, 1-0.8d}. The dark space really is darker now.
#   - Rt60_dark_s / Rt60_bright_s are the true mid-band (250-1000 Hz)
#     RT60 (envelope exp(-ln(1000) t / RT)); IR length = slowest band
#     RT60, with a 10% raised-cosine end fade. Preset values were
#     converted to the RT60s the v0.4.1 envelopes actually produced,
#     so preset lengths are unchanged in character.
#   - IRs are normalized to unit energy instead of peak; the two
#     intermediate peak normalizations of the convolutions are gone,
#     so dark/bright/dry level relations are preserved. One final,
#     selectable output-level stage remains (default as before).
#   - Random_seed: 0 draws a fresh seed and reports it; any other
#     value reproduces the IRs exactly. Noise is Box-Muller from
#     randomUniform, because randomGauss ignores the seed.
#   - New Processing_mode: Input routing (split before convolution)
#     beside the original Output morphing.
#   Control signal
#   - Entropy is computed in one vectorized pass from the
#     Spectrogram values (no per-frame Spectrum objects).
#   - Timing fix: the control is placed at the real Spectrogram
#     frame times (first frame is not at 0; v0.4.1 led by ~37.5 ms
#     at defaults) and linearly interpolated between frames,
#     replacing the stepped nearest-frame lookup.
#   - The control is built at the original rate directly, so the
#     Resample overshoot (entropy > 1, wet below its minimum, negative
#     dark weight) cannot happen. Controls are clamped to 0..1.
#   - Tail fix: after the source ends the control is no longer
#     zero-padded (which forced full dark + maximum wet). Tail
#     behaviour: Hold (default), Gradual darkening, Neutral.
#   - Smoothing_alpha replaced by Attack_ms / Release_ms (time
#     constants independent of hop size; v0.4.1 alpha 0.15 at 25 ms
#     hop = 154 ms).
#   - Analysis band no longer fixed at 3000 Hz: default is the
#     Nyquist of the analysis rate; advanced override available.
#     A coverage check reports how much source energy lies inside
#     the analysis band.
#   - Energy gate: frames more than Energy_gate_dB below the
#     loudest frame hold the last reliable value (silence is not
#     tonal and missing energy is not noise).
#   Mix / form
#   - 0% wet returns the source unchanged (no rescale, no tail).
#   - Mapping replaces Invert_mapping and offers wet and colour
#     inversion separately (old Invert_mapping 1 = "Invert wet").
#   - Min/Max wet accept 0; 100% now documented as "dynamic mix
#     only" (dry still passes at 1 - dynamic wet; set Min = Max = 1
#     for wet only).
#   - Sounds shorter than twice the analysis window: window adapts;
#     below ~9 ms the analysis is skipped (constant 0.5) instead of
#     crashing.
#   - Processing time measured with a single stopwatch read.
#   - Info header shows the real version.
#   - Advanced settings moved to an optional second dialog to keep
#     the form short.
#   Visualization
#   - Source, result and controls share one time axis that includes
#     the reverb tail. Control panel shows frame entropy (dots), the
#     applied entropy control, bright weight and dynamic wet. IRs on
#     a common time axis; band RT60 chart for both spaces. Summary
#     wording corrected (no claim of reflection-density control).
#
# FORM changes vs v0.4.1 (callers using runScript must update):
#   Smoothing_alpha -> Attack_ms, Release_ms
#   Reverb_time_dark_s / Reverb_time_bright_s -> Rt60_dark_s / Rt60_bright_s
#   Invert_mapping (boolean) -> Mapping (optionmenu)
#   new: Processing_mode, Advanced_settings
#
# Changelog v0.3 / v0.4.1: zero-based work copy, object-ID Formula
#   reads, stereo-safe control routing, silence-safe scaling, shared
#   left panel-label rails and approved Summary geometry (kept).
# ============================================================

form Entropy-Modulated Reverb v0.5.1
    optionmenu Preset: 1
        option Custom (use settings below)
        option Subtle Reactive
        option Medium Reactive
        option Heavy Reactive
        option Extreme Reactive
    optionmenu Processing_mode: 1
        option Output morphing (space follows the current sound)
        option Input routing (each event keeps its own space)
    optionmenu Speed_mode: 2
        option Full Quality (original sample rate)
        option Balanced (downsample to 16 kHz)
        option Fast (downsample to 8 kHz)
    comment === Analysis ===
    positive Analysis_window_s 0.025
    positive Hop_size_s 0.025
    positive Attack_ms 150
    positive Release_ms 150
    comment === Dark space (low entropy) / Bright space (high entropy) ===
    positive Rt60_dark_s 1.3
    real Damping_dark 0.8
    positive Rt60_bright_s 0.8
    real Damping_bright 0.3
    comment === Dynamic mix ===
    real Min_wet_amount 0.1
    real Max_wet_amount 0.9
    optionmenu Mapping: 1
        option Normal (tonal: dark + more wet)
        option Invert wet (tonal: dark + less wet)
        option Invert colour (tonal: bright + more wet)
        option Invert both (tonal: bright + less wet)
    real Wet_dry_percent 70
    comment (0 = dry only, 100 = dynamic mix only)
    boolean Advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# === Check Input ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif

# Single stopwatch read at start; the read at the end is the elapsed time.
stopwatch

original = selected("Sound")
originalName$ = selected$("Sound")

selectObject: original
originalDur = Get total duration
origSR = Get sampling frequency
numChannels = Get number of channels

# === Advanced settings (defaults set first: some Praat builds never
#     assign pause fields when running headless) ===
maximum_analysis_frequency_Hz = 0
energy_gate_dB = -60
tail_behaviour = 1
tail_transition_s = 1.0
random_seed = 0
output_level = 1

if advanced_settings
    beginPause: "Entropy-Modulated Reverb - advanced"
        comment: "Analysis band (0 = Nyquist of the analysis rate)"
        real: "Maximum_analysis_frequency_Hz", string$(maximum_analysis_frequency_Hz)
        real: "Energy_gate_dB", string$(energy_gate_dB)
        comment: "Reverb tail after the source ends (Output morphing only)"
        choice: "Tail_behaviour", tail_behaviour
            option: "Hold last state"
            option: "Gradual darkening"
            option: "Neutral (mid colour, mid wet)"
        positive: "Tail_transition_s", string$(tail_transition_s)
        comment: "Impulse responses (0 = new seed each run, reported in Info)"
        integer: "Random_seed", string$(random_seed)
        choice: "Output_level", output_level
            option: "Normalize peak to 0.95"
            option: "Prevent clipping only"
            option: "Raw (no scaling)"
    clicked = endPause: "Cancel", "OK", 2, 1
    if clicked = 1
        exitScript: ""
    endif
endif

# === Apply Presets (processing character only: never wet/dry,
#     mode, mapping, speed, playback or visualization) ===
if preset = 2
    presetName$ = "Subtle"
    analysis_window_s = 0.03
    hop_size_s = 0.03
    attack_ms = 135
    release_ms = 135
    rt60_dark_s = 1.0
    damping_dark = 0.7
    rt60_bright_s = 0.65
    damping_bright = 0.25
    min_wet_amount = 0.15
    max_wet_amount = 0.6
elsif preset = 3
    presetName$ = "Medium"
    analysis_window_s = 0.025
    hop_size_s = 0.025
    attack_ms = 150
    release_ms = 150
    rt60_dark_s = 1.3
    damping_dark = 0.8
    rt60_bright_s = 0.8
    damping_bright = 0.3
    min_wet_amount = 0.1
    max_wet_amount = 0.9
elsif preset = 4
    presetName$ = "Heavy"
    analysis_window_s = 0.02
    hop_size_s = 0.02
    attack_ms = 190
    release_ms = 190
    rt60_dark_s = 1.8
    damping_dark = 0.85
    rt60_bright_s = 0.9
    damping_bright = 0.35
    min_wet_amount = 0.2
    max_wet_amount = 0.95
elsif preset = 5
    presetName$ = "Extreme"
    analysis_window_s = 0.015
    hop_size_s = 0.015
    attack_ms = 180
    release_ms = 180
    rt60_dark_s = 2.2
    damping_dark = 0.9
    rt60_bright_s = 0.5
    damping_bright = 0.2
    min_wet_amount = 0.05
    max_wet_amount = 1.0
else
    presetName$ = "Custom"
endif

# === Dry only: decided before any processing ===
outName$ = originalName$ + "_entropyReverb_" + presetName$
if wet_dry_percent <= 0
    selectObject: original
    result = Copy: outName$
    writeInfoLine: "=== Entropy-Modulated Reverb v0.5.1 ==="
    appendInfoLine: "Wet/dry 0 %: dry only - the source is returned unchanged (samples and time domain)."
    appendInfoLine: "No analysis, convolution or visualization was performed."
    appendInfoLine: "Output: ", selected$("Sound")
    if play_result
        Play
    endif
    selectObject: original
    exitScript: ""
endif

# Private zero-based processing copy; the caller's original Sound is untouched.
selectObject: original
workSource = Copy: "entropy_reverb_work"
selectObject: workSource
workStart = Get start time
if workStart <> 0
    Shift times by: -workStart
endif

# === Internal guards ===
damping_dark = min(1, max(0, damping_dark))
damping_bright = min(1, max(0, damping_bright))
min_wet_amount = min(1, max(0, min_wet_amount))
max_wet_amount = min(1, max(0, max_wet_amount))
if min_wet_amount > max_wet_amount
    tmpWet = min_wet_amount
    min_wet_amount = max_wet_amount
    max_wet_amount = tmpWet
endif
rtInputNote$ = ""
if rt60_dark_s < 0.05 or rt60_bright_s < 0.05
    rtInputNote$ = "RT60 below 0.05 s raised to 0.05 s (minimum supported decay)"
    rt60_dark_s = max(0.05, rt60_dark_s)
    rt60_bright_s = max(0.05, rt60_bright_s)
endif
if tail_transition_s <= 0
    tail_transition_s = 1.0
endif
invertWet = (mapping = 2 or mapping = 4)
invertColour = (mapping = 3 or mapping = 4)
if mapping = 1
    mappingStr$ = "Normal"
elsif mapping = 2
    mappingStr$ = "Invert wet"
elsif mapping = 3
    mappingStr$ = "Invert colour"
else
    mappingStr$ = "Invert both"
endif
if processing_mode = 1
    modeStr$ = "Output morphing"
else
    modeStr$ = "Input routing"
endif
if tail_behaviour = 1
    tailStr$ = "Hold"
elsif tail_behaviour = 2
    tailStr$ = "Gradual darkening"
else
    tailStr$ = "Neutral"
endif
if output_level = 1
    levelStr$ = "Peak 0.95"
elsif output_level = 2
    levelStr$ = "Prevent clipping"
else
    levelStr$ = "Raw"
endif

# Speed mode
if speed_mode = 1
    analysisSR = 0
    speedStr$ = "Full Quality"
elsif speed_mode = 2
    analysisSR = 16000
    speedStr$ = "Balanced"
else
    analysisSR = 8000
    speedStr$ = "Fast"
endif

# Clamp overall wet/dry
overall_wet = min(1, max(0, wet_dry_percent / 100))
overall_dry = 1 - overall_wet

# === Info ===
clearinfo
writeInfoLine: "=== Entropy-Modulated Reverb v0.5.1 ==="
appendInfoLine: "Source: ", originalName$, " (", fixed$(originalDur, 3), " s, ", numChannels, " ch, ", origSR, " Hz)"
appendInfoLine: "Preset: ", presetName$, " | Mode: ", modeStr$, " | Mapping: ", mappingStr$
appendInfoLine: "Speed: ", speedStr$, " | Output level: ", levelStr$
appendInfoLine: ""

# ============================================================
# STAGE 1: ANALYSIS SOUND
# ============================================================
appendInfo: "Stage 1: Preparing analysis... "
# Short-sound decision first: a 1-2 sample source cannot be resampled.
winUsed = analysis_window_s
hopUsed = hop_size_s
analysisDone = 1
analysisNote$ = ""
if originalDur < 2.2 * winUsed
    winUsed = originalDur / 2.2
    hopUsed = min(hopUsed, winUsed)
    analysisNote$ = "window adapted to " + fixed$(winUsed * 1000, 1) + " ms (short sound)"
endif
if winUsed < 0.004
    analysisDone = 0
    analysisNote$ = "sound too short for analysis - constant entropy 0.5"
endif

analysisSound = workSource
sr = origSR
if analysisDone = 0
    appendInfoLine: "skipped (sound too short)"
elsif analysisSR > 0 and origSR > analysisSR
    selectObject: workSource
    analysisSound = Resample: analysisSR, 50
    sr = analysisSR
    appendInfoLine: "downsampled to ", analysisSR, " Hz"
else
    appendInfoLine: "using original SR"
endif

maxFreq = sr / 2
if maximum_analysis_frequency_Hz > 0
    maxFreq = min(sr / 2, max(500, maximum_analysis_frequency_Hz))
endif

# Coverage: share of source energy inside the analysis band, globally
# and (Stage 2) per frame, from squared full-band and band-limited copies.
coverage = 1
localCheck = 0
localCoverageMin = 0.01
if analysisDone and maxFreq < origSR / 2 * 0.999
    selectObject: workSource
    eTot = Get energy: 0, 0
    if eTot > 0
        powBand = Filter (pass Hann band): 0, maxFreq, 100
        eBand = Get energy: 0, 0
        coverage = min(1, eBand / eTot)
        Formula: "self ^ 2"
        selectObject: workSource
        powFull = Copy: "pow_full"
        Formula: "self ^ 2"
        localCheck = 1
    endif
endif

# ============================================================
# STAGE 2: SPECTRAL ENTROPY (vectorized)
# ============================================================
appendInfo: "Stage 2: Computing entropy... "

if analysisDone
    selectObject: analysisSound
    spec = To Spectrogram: winUsed, maxFreq, hopUsed, 20, "Gaussian"
    num_frames = Get number of frames
    emrT1 = Get time from frame number: 1
    emrDt = Get time step
    specMat = To Matrix
    numBins = Get number of rows
    p## = Get all values
    colS# = columnSums#(p##)
    Formula: "if self > 0 then self * ln(self) else 0 fi"
    q## = Get all values
    colQ# = columnSums#(q##)
    removeObject: spec, specMat
    p## = zero##(1, 1)
    q## = zero##(1, 1)

    # Explicit loop: max() of a vector is not available on Praat 6.1.
    maxS = 0
    for iframe from 1 to num_frames
        maxS = max(maxS, colS#[iframe])
    endfor
    gateLevel = maxS * 10 ^ (energy_gate_dB / 10)

    # Per-frame full-band energy and in-band share (only when the
    # analysis band is narrower than the source band).
    frameFull# = zero#(num_frames)
    frameCov# = zero#(num_frames)
    maxFull = 0
    if localCheck
        for iframe from 1 to num_frames
            tc = emrT1 + (iframe - 1) * emrDt
            ta = max(0, tc - winUsed / 2)
            tb = min(originalDur, tc + winUsed / 2)
            selectObject: powFull
            pf = Get mean: 0, ta, tb
            selectObject: powBand
            pb = Get mean: 0, ta, tb
            frameFull#[iframe] = pf
            if pf > 0
                frameCov#[iframe] = pb / pf
            endif
            maxFull = max(maxFull, pf)
        endfor
        removeObject: powFull, powBand
    endif
    fullGate = maxFull * 10 ^ (energy_gate_dB / 10)
    numLowCoverage = 0
    lnN = ln(max(2, numBins))
    entropyTime# = zero#(num_frames)
    entropyRaw# = zero#(num_frames)
    reliable# = zero#(num_frames)
    numReliable = 0
    for iframe from 1 to num_frames
        entropyTime#[iframe] = emrT1 + (iframe - 1) * emrDt
        s = colS#[iframe]
        frameOK = (s > 0 and numBins > 1)
        if localCheck
            if frameFull#[iframe] <= 0 or frameFull#[iframe] < fullGate
                frameOK = 0
            elsif frameCov#[iframe] < localCoverageMin
                frameOK = 0
                numLowCoverage = numLowCoverage + 1
            endif
        elsif s < gateLevel
            frameOK = 0
        endif
        if frameOK
            h = (ln(s) - colQ#[iframe] / s) / lnN
            entropyRaw#[iframe] = min(1, max(0, h))
            reliable#[iframe] = 1
            numReliable = numReliable + 1
        endif
    endfor
else
    numLowCoverage = 0
    num_frames = 1
    emrT1 = originalDur / 2
    emrDt = max(originalDur, 0.001)
    entropyTime# = {emrT1}
    entropyRaw# = {0.5}
    reliable# = {1}
    numReliable = 1
endif

# Unreliable frames hold the last reliable value (leading ones take
# the first reliable value; none reliable -> neutral 0.5).
entropyHeld# = entropyRaw#
lastVal = 0.5
firstFound = 0
for iframe from 1 to num_frames
    if reliable#[iframe]
        lastVal = entropyRaw#[iframe]
        if firstFound = 0
            firstFound = 1
            for j from 1 to iframe - 1
                entropyHeld#[j] = lastVal
            endfor
        endif
    endif
    entropyHeld#[iframe] = lastVal
endfor
if firstFound = 0
    for j from 1 to num_frames
        entropyHeld#[j] = 0.5
    endfor
endif

appendInfoLine: num_frames, " frames (", numReliable, " above gate)"
if analysisNote$ <> ""
    appendInfoLine: "   Note: ", analysisNote$
endif

# ============================================================
# STAGE 3: ATTACK / RELEASE SMOOTHING
# ============================================================
appendInfo: "Stage 3: Smoothing... "
alphaAttack = 1 - exp(-emrDt / (attack_ms / 1000))
alphaRelease = 1 - exp(-emrDt / (release_ms / 1000))
emrSm# = entropyHeld#
prev_val = emrSm#[1]
for i from 2 to num_frames
    curr_val = entropyHeld#[i]
    if curr_val > prev_val
        a = alphaAttack
    else
        a = alphaRelease
    endif
    prev_val = prev_val + a * (curr_val - prev_val)
    emrSm#[i] = prev_val
endfor
emrN = num_frames
emrTN = emrT1 + (emrN - 1) * emrDt
appendInfoLine: "done (attack alpha ", fixed$(alphaAttack, 3), ", release alpha ", fixed$(alphaRelease, 3), ")"

# ============================================================
# STAGE 4: BAND-DECAY IMPULSE RESPONSES
# ============================================================
appendInfo: "Stage 4: Creating reverb IRs... "

if random_seed = 0
    usedSeed = randomInteger(1, 999999)
else
    usedSeed = random_seed
endif
random_initializeWithSeedUnsafelyButPredictably (usedSeed)

@makeIR: "ir_dark", rt60_dark_s, damping_dark
irDark = makeIR.id
irDarkLen = makeIR.len
rtDark# = makeIR.rt#
nFlooredDark = makeIR.nFloored
@makeIR: "ir_bright", rt60_bright_s, damping_bright
irBright = makeIR.id
irBrightLen = makeIR.len
rtBright# = makeIR.rt#
nFlooredBright = makeIR.nFloored

random_initializeSafelyAndUnpredictably ()
appendInfoLine: "done (seed ", usedSeed, ")"
# Bands whose nominal lower edge (0 / 250 / 1000 / 4000 Hz) is at or
# above the Nyquist frequency cannot carry energy at this rate.
bandAvail# = {1, 1, 1, 1}
bandEdge# = {0, 250, 1000, 4000}
for k from 1 to 4
    if bandEdge#[k] >= origSR / 2
        bandAvail#[k] = 0
    endif
endfor
@bandCell: 1
@bandCell: 2
@bandCell: 3
@bandCell: 4

# ============================================================
# STAGE 5: CONTROL SIGNALS AT THE ORIGINAL RATE
# ============================================================
appendInfo: "Stage 5: Control signals... "
maxDur = originalDur + max(irDarkLen, irBrightLen)

# Entropy control: frame values at their real times, linear
# interpolation between frames, held before the first and after the
# last frame.
ctlE = Create Sound from formula: "entropy_control", 1, 0, maxDur, origSR,
... "emrSm#[floor((min(emrTN, max(emrT1, x)) - emrT1) / emrDt) + 1]
... + (emrSm#[min(floor((min(emrTN, max(emrT1, x)) - emrT1) / emrDt) + 2, emrN)]
... - emrSm#[floor((min(emrTN, max(emrT1, x)) - emrT1) / emrDt) + 1])
... * ((min(emrTN, max(emrT1, x)) - emrT1) / emrDt - floor((min(emrTN, max(emrT1, x)) - emrT1) / emrDt))"
Formula: "min(1, max(0, self))"

srcEnd = originalDur
tailT = tail_transition_s
ramp$ = "(if x <= srcEnd then 0 else if x >= srcEnd + tailT then 1 else 0.5 - 0.5 * cos(pi * (x - srcEnd) / tailT) fi fi)"

# Bright weight (0 = dark space, 1 = bright space)
selectObject: ctlE
ctlB = Copy: "bright_weight"
if invertColour
    Formula: "1 - self"
endif
if processing_mode = 1 and tail_behaviour = 2
    Formula: "self * (1 - " + ramp$ + ")"
elsif processing_mode = 1 and tail_behaviour = 3
    Formula: "self * (1 - " + ramp$ + ") + 0.5 * " + ramp$
endif

# Dynamic wet amount
wetSpan = max_wet_amount - min_wet_amount
selectObject: ctlE
ctlW = Copy: "wet_amount"
if invertWet
    Formula: "min_wet_amount + self * wetSpan"
else
    Formula: "min_wet_amount + (1 - self) * wetSpan"
endif
if processing_mode = 1 and tail_behaviour = 3
    Formula: "self * (1 - " + ramp$ + ") + (min_wet_amount + 0.5 * wetSpan) * " + ramp$
endif
appendInfoLine: "done"

# ============================================================
# STAGE 6: CONVOLVE
# ============================================================
appendInfo: "Stage 6: Convolving (", modeStr$, ")... "
if processing_mode = 1
    selectObject: workSource, irDark
    reverbDark = Convolve: "sum", "zero"
    selectObject: workSource, irBright
    reverbBright = Convolve: "sum", "zero"
else
    selectObject: workSource
    sendDark = Copy: "send_dark"
    Formula: "self * object[ctlW, 1, col] * (1 - object[ctlB, 1, col])"
    selectObject: workSource
    sendBright = Copy: "send_bright"
    Formula: "self * object[ctlW, 1, col] * object[ctlB, 1, col]"
    selectObject: sendDark, irDark
    reverbDark = Convolve: "sum", "zero"
    selectObject: sendBright, irBright
    reverbBright = Convolve: "sum", "zero"
    removeObject: sendDark, sendBright
endif
appendInfoLine: "done"

# ============================================================
# STAGE 7: MIX
# ============================================================
appendInfo: "Stage 7: Mixing... "

# Dry signal zero-padded to the full tail length.
dryExt = Create Sound from formula: "entropy_dry_extended", numChannels, 0, maxDur, origSR, "0"
Formula: "object[workSource, row, col]"

scaleFactor = 1
if overall_wet <= 0
    # Dry only: the source itself, unscaled and without a silent tail.
    selectObject: workSource
    result = Copy: outName$
    resultDur = originalDur
    levelNote$ = "dry only - source returned unchanged"
else
    selectObject: dryExt
    result = Copy: outName$
    if processing_mode = 1
        Formula: "object[dryExt, row, col] * (1 - object[ctlW, 1, col])
        ... + (object[reverbDark, row, col] * (1 - object[ctlB, 1, col])
        ... + object[reverbBright, row, col] * object[ctlB, 1, col]) * object[ctlW, 1, col]"
    else
        Formula: "object[dryExt, row, col] * (1 - object[ctlW, 1, col])
        ... + object[reverbDark, row, col] + object[reverbBright, row, col]"
    endif
    if overall_dry > 0
        Formula: "self * overall_wet + object[dryExt, row, col] * overall_dry"
    endif
    resultDur = maxDur

    rawPeak = Get absolute extremum: 0, 0, "None"
    levelNote$ = "raw peak " + fixed$(rawPeak, 3)
    if output_level = 1 and rawPeak > 0
        scaleFactor = 0.95 / rawPeak
        Formula: "self * scaleFactor"
    elsif output_level = 2 and rawPeak > 0.99
        scaleFactor = 0.99 / rawPeak
        Formula: "self * scaleFactor"
    endif
    levelNote$ = levelNote$ + ", gain " + fixed$(20 * log10(scaleFactor), 2) + " dB"
    if output_level = 3 and rawPeak > 1
        levelNote$ = levelNote$ + " - WARNING: exceeds 1.0, will clip on export"
    endif
endif

selectObject: result
finalPeak = Get absolute extremum: 0, 0, "None"
processingTime = stopwatch
appendInfoLine: "done"

# Control statistics over the source duration.
selectObject: ctlE
meanEnt = Get mean: 0, 0, originalDur
selectObject: ctlB
meanBright = Get mean: 0, 0, originalDur
selectObject: ctlW
minW = Get minimum: 0, originalDur, "None"
maxW = Get maximum: 0, originalDur, "None"
selectObject: ctlB
brightCopy = Copy: "bright_share"
Formula: "if x <= srcEnd then (self > 0.5) else 0 fi"
brightShare = Get mean: 0, 0, originalDur
removeObject: brightCopy

appendInfoLine: ""
appendInfoLine: "Analysis band: 0-", fixed$(maxFreq, 0), " Hz, window ", fixed$(winUsed * 1000, 1), " ms, frame step ", fixed$(emrDt * 1000, 2), " ms, first frame at ", fixed$(emrT1 * 1000, 1), " ms"
appendInfoLine: "Source energy inside analysis band: ", fixed$(coverage * 100, 1), " %"
if coverage < 0.1
    appendInfoLine: "   WARNING: less than 10 % of the energy lies inside the analysis band; entropy describes a minor"
    appendInfoLine: "   part of the spectrum. Use Full Quality or raise Maximum_analysis_frequency_Hz."
endif
if localCheck
    appendInfoLine: "Energy gate: ", energy_gate_dB, " dB re loudest full-band frame; ", numLowCoverage, " frames with < ", localCoverageMin * 100, " % in-band energy"
else
    appendInfoLine: "Energy gate: ", energy_gate_dB, " dB re loudest frame"
endif
appendInfoLine: "   -> ", num_frames - numReliable, " of ", num_frames, " frames held at the last reliable value"
if numReliable = 0
    appendInfoLine: "   No reliable frame: entropy fixed at neutral 0.5."
endif
appendInfoLine: "Mean entropy ", fixed$(meanEnt, 3), " | mean bright weight ", fixed$(meanBright, 3), " | bright > 0.5 for ", fixed$(brightShare * 100, 1), " % of the source"
appendInfoLine: "Dynamic wet range over the source: ", fixed$(minW, 3), " - ", fixed$(maxW, 3)
appendInfoLine: ""
appendInfoLine: "Target band RT60 (s) <250   250-1k  1k-4k   >4k     IR length"
appendInfoLine: "Dark   (d=", fixed$(damping_dark, 2), ")    ", fixed$(rtDark#[1], 2), bandCell$[1], fixed$(rtDark#[2], 2), bandCell$[2], fixed$(rtDark#[3], 2), bandCell$[3], fixed$(rtDark#[4], 2), bandCell$[4], fixed$(irDarkLen, 2)
appendInfoLine: "Bright (d=", fixed$(damping_bright, 2), ")    ", fixed$(rtBright#[1], 2), bandCell$[1], fixed$(rtBright#[2], 2), bandCell$[2], fixed$(rtBright#[3], 2), bandCell$[3], fixed$(rtBright#[4], 2), bandCell$[4], fixed$(irBrightLen, 2)
appendInfoLine: "   Targets of the decay envelopes; a measured RT60 of one noise IR scatters around them."
if bandAvail#[4] = 0
    appendInfoLine: "   n/a = band above the Nyquist frequency (", origSR / 2, " Hz) - carries no energy"
endif
if rtInputNote$ <> ""
    appendInfoLine: "   Note: ", rtInputNote$
endif
if nFlooredDark + nFlooredBright > 0
    appendInfoLine: "   Note: band floor (max of 0.05 s and 10 % of the mid RT60) raised ", nFlooredDark, " dark and ", nFlooredBright, " bright band(s)"
endif
appendInfoLine: "IR seed: ", usedSeed, " (enter it in Random_seed to reproduce these IRs)"
if processing_mode = 1
    appendInfoLine: "Tail: ", tailStr$, " over ", fixed$(tail_transition_s, 2), " s"
else
    appendInfoLine: "Tail: natural decay of each event's own space (Input routing)"
endif
appendInfoLine: "Overall wet/dry: ", wet_dry_percent, " % | Output: ", levelNote$, " | final peak ", fixed$(finalPeak, 3)
appendInfoLine: ""
appendInfoLine: "=== Complete ==="
appendInfoLine: "Processing time: ", fixed$(processingTime, 2), " seconds"

# ============================================================
# VISUALIZATION
# ============================================================

if draw_visualization
    appendInfoLine: "Drawing visualization..."
    Erase all
    @sanitize: originalName$
    nameDisp$ = sanitize.s$

    colEnt$ = "{0.55, 0.35, 0.60}"
    colBright$ = "{0.20, 0.45, 0.80}"
    colWet$ = "{0.85, 0.50, 0.15}"
    colDark$ = "{0.45, 0.30, 0.25}"
    plotDur = maxDur

    # Title
    Font size: 12
    Select inner viewport: 0, 8, 0.10, 0.50
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Entropy-Modulated Reverb:## " + nameDisp$ + " [" + presetName$ + ", " + modeStr$ + "] | v0.5.1"

    # --- Dry (source), padded to the tail length ---
    selectObject: dryExt
    pkD = Get absolute extremum: 0, 0, "None"
    if pkD <= 0
        pkD = 1
    endif
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.65, 1.20
    Colour: "{0.55, 0.55, 0.55}"
    Draw: 0, plotDur, -pkD, pkD, "no", "Curve"
    Select inner viewport: 0.60, 7.70, 0.65, 1.20
    Axes: 0, plotDur, -1, 1
    Colour: "{0.75, 0.75, 0.75}"
    Dotted line
    Draw line: srcEnd, -1, srcEnd, 1
    Solid line
    Colour: "Black"
    Draw inner box
    Select inner viewport: 0.20, 0.48, 0.65, 1.20
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Dry"

    # --- Result ---
    selectObject: result
    pkR = Get absolute extremum: 0, 0, "None"
    if pkR <= 0
        pkR = 1
    endif
    Font size: 7
    Select inner viewport: 0.60, 7.70, 1.25, 1.80
    Colour: "{0.35, 0.50, 0.65}"
    Draw: 0, plotDur, -pkR, pkR, "no", "Curve"
    Select inner viewport: 0.60, 7.70, 1.25, 1.80
    Axes: 0, plotDur, -1, 1
    Colour: "{0.75, 0.75, 0.75}"
    Dotted line
    Draw line: srcEnd, -1, srcEnd, 1
    Solid line
    Colour: "Black"
    Draw inner box
    Select inner viewport: 0.20, 0.48, 1.25, 1.80
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Result"

    # --- Applied controls ---
    Font size: 7
    Select inner viewport: 0.60, 7.70, 1.85, 3.00
    Axes: 0, plotDur, -0.04, 1.08
    Paint rectangle: "{0.96, 0.96, 0.96}", 0, plotDur, -0.04, 1.08
    Colour: "{0.82, 0.82, 0.82}"
    Dotted line
    Draw line: 0, 0.5, plotDur, 0.5
    Draw line: srcEnd, -0.04, srcEnd, 1.08
    Solid line
    # Frame entropy (unsmoothed, at the real frame times)
    for iframe from 1 to num_frames
        if reliable#[iframe]
            Paint circle (mm): "{0.70, 0.55, 0.74}", entropyTime#[iframe], entropyRaw#[iframe], 0.40
        endif
    endfor
    Line width: 2
    selectObject: ctlB
    Colour: colBright$
    Select inner viewport: 0.60, 7.70, 1.85, 3.00
    Draw: 0, plotDur, -0.04, 1.08, "no", "Curve"
    selectObject: ctlW
    Colour: colWet$
    Select inner viewport: 0.60, 7.70, 1.85, 3.00
    Draw: 0, plotDur, -0.04, 1.08, "no", "Curve"
    # Entropy control last, dotted, so it stays visible where it
    # coincides with the bright weight (Normal / Invert wet mappings).
    selectObject: ctlE
    Colour: colEnt$
    Dotted line
    Select inner viewport: 0.60, 7.70, 1.85, 3.00
    Draw: 0, plotDur, -0.04, 1.08, "no", "Curve"
    Solid line
    Line width: 1
    Colour: "Black"
    Select inner viewport: 0.60, 7.70, 1.85, 3.00
    Axes: 0, plotDur, -0.04, 1.08
    Draw inner box
    Marks left every: 1, 0.5, "yes", "yes", "no"
    @tickStep: plotDur
    Marks bottom every: 1, tickStep.step, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)  -  dotted line = end of source"
    Select inner viewport: 0.20, 0.48, 1.85, 3.00
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Control"

    # --- IR waveforms on one common time axis ---
    irMax = max(irDarkLen, irBrightLen)
    selectObject: irDark
    pkI1 = Get absolute extremum: 0, 0, "None"
    selectObject: irBright
    pkI2 = Get absolute extremum: 0, 0, "None"
    pkI = max(pkI1, pkI2)
    if pkI <= 0
        pkI = 1
    endif
    Font size: 7
    Select inner viewport: 0.60, 3.85, 3.55, 4.00
    selectObject: irDark
    Colour: colDark$
    Draw: 0, irMax, -pkI, pkI, "no", "Curve"
    Colour: "Black"
    Select inner viewport: 0.60, 3.85, 3.55, 4.00
    Axes: 0, irMax, -1, 1
    Draw inner box
    Select inner viewport: 0.20, 0.48, 3.55, 4.00
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Dark IR"

    Font size: 7
    Select inner viewport: 0.60, 3.85, 4.05, 4.50
    selectObject: irBright
    Colour: colBright$
    Draw: 0, irMax, -pkI, pkI, "no", "Curve"
    Colour: "Black"
    Select inner viewport: 0.60, 3.85, 4.05, 4.50
    Axes: 0, irMax, -1, 1
    Draw inner box
    @tickStep: irMax
    Marks bottom every: 1, tickStep.step, "yes", "yes", "no"
    Text bottom: "yes", "IR time (s)"
    Select inner viewport: 0.20, 0.48, 4.05, 4.50
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Bright IR"

    # --- Band RT60 chart ---
    rtTop = 1.15 * max(max(irDarkLen, irBrightLen), max(rtDark#[2], rtBright#[2]))
    Font size: 7
    Select inner viewport: 4.45, 7.70, 3.55, 4.50
    Axes: 0.4, 4.6, 0, rtTop
    Paint rectangle: "{0.96, 0.96, 0.96}", 0.4, 4.6, 0, rtTop
    for k from 1 to 4
        if bandAvail#[k]
            Paint rectangle: colDark$, k - 0.32, k - 0.02, 0, rtDark#[k]
            Paint rectangle: colBright$, k + 0.02, k + 0.32, 0, rtBright#[k]
        else
            Paint rectangle: "{0.86, 0.86, 0.86}", k - 0.32, k - 0.02, 0, rtDark#[k]
            Paint rectangle: "{0.86, 0.86, 0.86}", k + 0.02, k + 0.32, 0, rtBright#[k]
        endif
    endfor
    Select inner viewport: 4.45, 7.70, 3.55, 4.50
    Axes: 0.4, 4.6, 0, rtTop
    Colour: colDark$
    Text: 0.5, "left", rtTop * 0.92, "half", "dark"
    Colour: colBright$
    Text: 0.95, "left", rtTop * 0.92, "half", "bright"
    Colour: "{0.45, 0.45, 0.45}"
    for k from 1 to 4
        if bandAvail#[k] = 0
            Text: k, "centre", max(rtDark#[k], rtBright#[k]) + rtTop * 0.06, "half", "n/a (above Nyquist)"
        endif
    endfor
    Colour: "Black"
    Select inner viewport: 4.45, 7.70, 3.55, 4.50
    Axes: 0.4, 4.6, 0, rtTop
    Draw inner box
    One mark bottom: 1, "no", "yes", "no", "<250"
    One mark bottom: 2, "no", "yes", "no", "250-1k"
    One mark bottom: 3, "no", "yes", "no", "1k-4k"
    One mark bottom: 4, "no", "yes", "no", ">4k Hz"
    @tickStep: rtTop
    Marks right every: 1, tickStep.step, "yes", "yes", "no"
    Text bottom: "yes", "Target band RT60 (s)"
    Select inner viewport: 4.05, 4.33, 3.55, 4.50
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", 7, "90", "RT60"

    # --- Legend / parameters ---
    Font size: 6
    Select inner viewport: 0.60, 7.70, 4.95, 5.20
    Axes: 0, 1, 0, 1
    Colour: "{0.60, 0.48, 0.64}"
    Text: 0.00, "left", 0.5, "half", "• frame entropy"
    Colour: colEnt$
    Text: 0.11, "left", 0.5, "half", "··· entropy control"
    Colour: colBright$
    Text: 0.24, "left", 0.5, "half", "— bright weight"
    Colour: colWet$
    Text: 0.36, "left", 0.5, "half", "— dynamic wet"
    Colour: "{0.40, 0.40, 0.40}"
    Text: 1.00, "right", 0.5, "half", speedStr$ + " | band 0-" + fixed$(maxFreq, 0) + " Hz | seed " + string$(usedSeed) + " | wet/dry " + fixed$(wet_dry_percent, 0) + "\%  | " + mappingStr$ + " | " + fixed$(processingTime, 2) + " s"

    # --- Summary strip (approved geometry: 0.86 in inner height) ---
    Font size: 7
    Select inner viewport: 0.60, 7.70, 5.30, 6.16
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Text: 0.02, "left", 0.76, "half", "##Summary##"
    Font size: 6
    Select inner viewport: 0.60, 7.70, 5.30, 6.16
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    if processing_mode = 1
        tailSummary$ = tailStr$
    else
        tailSummary$ = "natural decay"
    endif
    Text: 0.02, "left", 0.53, "half", "Spectral entropy steers the dark/bright IR balance and the dynamic wet send (" + modeStr$ + "; tail: " + tailSummary$ + ")."
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.02, "left", 0.32, "half", "Mean entropy " + fixed$(meanEnt, 2) + " | bright weight > 0.5 for " + fixed$(brightShare * 100, 0) + "\%  of the source | wet " + fixed$(minW, 2) + "-" + fixed$(maxW, 2) + " | mid-band RT60 dark " + fixed$(rtDark#[2], 2) + " s, bright " + fixed$(rtBright#[2], 2) + " s"
    Text: 0.02, "left", 0.12, "half", "Analysis energy coverage " + fixed$(coverage * 100, 0) + "\%  | " + string$(num_frames - numReliable) + " of " + string$(num_frames) + " frames below the energy gate (held) | output " + levelStr$
    Select inner viewport: 0.60, 7.70, 5.30, 6.16
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    # Restore full-page viewport before leaving visualization.
    Select outer viewport: 0, 8, 0, 6.30
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endif

# ============================================================
# CLEANUP
# ============================================================
if analysisSound <> workSource
    removeObject: analysisSound
endif
removeObject: irDark, irBright, reverbDark, reverbBright
removeObject: dryExt, ctlE, ctlB, ctlW
removeObject: workSource

selectObject: result
appendInfoLine: "Output: ", selected$("Sound")

if play_result
    Play
endif

selectObject: original

# ============================================================
# PROCEDURES
# ============================================================

# Band-decay IR: Gaussian noise split into four complementary bands
# (raised-cosine crossovers, half an octave each side of 250 / 1000 /
# 4000 Hz; the four weights sum to exactly 1), each band shaped by
# exp(-ln(1000) t / RT_band), summed, end-faded, unit-energy.
procedure makeIR: .name$, .rt, .d
    .rt# = zero#(4)
    .rt#[1] = .rt * (1 + 0.25 * .d)
    .rt#[2] = .rt
    .rt#[3] = .rt * (1 - 0.45 * .d)
    .rt#[4] = .rt * (1 - 0.80 * .d)
    .nFloored = 0
    .floor = max(0.05, 0.1 * .rt)
    for .k from 1 to 4
        if .rt#[.k] < .floor
            .rt#[.k] = .floor
            .nFloored = .nFloored + 1
        endif
    endfor
    .len = max(max(.rt#[1], .rt#[2]), max(.rt#[3], .rt#[4]))
    .noise = Create Sound from formula: .name$ + "_noise", 1, 0, .len, origSR,
    ... "sqrt(-2 * ln(1 - randomUniform(0, 1))) * cos(2 * pi * randomUniform(0, 1))"
    .spec = To Spectrum: "yes"
    .id = Create Sound from formula: .name$, 1, 0, .len, origSR, "0"
    .lo$ = "(if x < 1 then 1 else 0.5 - 0.5 * sin(pi / 2 * min(1, max(-1, log2(x / FC) / 0.5))) fi)"
    for .k from 1 to 4
        if .k = 1
            .w$ = replace$(.lo$, "FC", "250", 0)
        elsif .k = 2
            .w$ = "(" + replace$(.lo$, "FC", "1000", 0) + " - " + replace$(.lo$, "FC", "250", 0) + ")"
        elsif .k = 3
            .w$ = "(" + replace$(.lo$, "FC", "4000", 0) + " - " + replace$(.lo$, "FC", "1000", 0) + ")"
        else
            .w$ = "(1 - " + replace$(.lo$, "FC", "4000", 0) + ")"
        endif
        selectObject: .spec
        .bandSpec = Copy: "band"
        Formula: "self * " + .w$
        .bandLong = To Sound
        .band = Extract part: 0, .len, "rectangular", 1, "no"
        .bandRT = .rt#[.k]
        Formula: "self * exp(-ln(1000) * x / makeIR.bandRT)"
        .bandID = .band
        selectObject: .id
        Formula: "self + object[makeIR.bandID, 1, col]"
        removeObject: .bandSpec, .bandLong, .band
    endfor
    removeObject: .noise, .spec
    selectObject: .id
    .fadeStart = 0.9 * .len
    Formula: "if x > makeIR.fadeStart then self * (0.5 + 0.5 * cos(pi * (x - makeIR.fadeStart) / (makeIR.len - makeIR.fadeStart))) else self fi"
    .energy = Get energy: 0, 0
    if .energy > 0
        .norm = 1 / sqrt(.energy * origSR)
        Formula: "self * makeIR.norm"
    endif
endproc

# Info-table spacer after a band value: "n/a" marker when unavailable.
procedure bandCell: .k
    if bandAvail#[.k]
        bandCell$[.k] = "    "
    else
        bandCell$[.k] = " n/a "
    endif
endproc

# Picture-text markup escape for names (_ % # ^ are markup in Praat).
procedure sanitize: .in$
    .s$ = replace$(.in$, "\", "\bs", 0)
    .s$ = replace$(.s$, "_", "\_ ", 0)
    .s$ = replace$(.s$, "%", "\% ", 0)
    .s$ = replace$(.s$, "#", "\# ", 0)
    .s$ = replace$(.s$, "^", "\^ ", 0)
endproc

# Round 1/2/5 x 10^k tick step for roughly five ticks.
procedure tickStep: .span
    .raw = max(.span, 1e-6) / 5
    .p = 10 ^ floor(log10(.raw))
    .m = .raw / .p
    if .m < 1.5
        .step = .p
    elsif .m < 3.5
        .step = 2 * .p
    elsif .m < 7.5
        .step = 5 * .p
    else
        .step = 10 * .p
    endif
endproc
