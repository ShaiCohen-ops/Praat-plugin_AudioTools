# ============================================================
# Praat AudioTools - PCA_Spectral_Morphology.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 1.0 (2027)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Finds the principal modes of spectral change inside ONE sound and
#   uses those modes themselves as compositional material: amplify,
#   compress, freeze, isolate, invert, recombine, or reorganize in time.
#   Replaces the mechanism of PCA_Tone_Shaper.praat (PCA scores driving
#   a fixed 3-band EQ); no PCA score is mapped to a band by hand here.
#
# ------------------------------------------------------------
# MATHEMATICS
#   Bands.  N bands, equally spaced on the ERB-rate scale, are made as
#     DIFFERENCES OF ZERO-PHASE LOW-PASS FILTERS: b_k = LP_k - LP_(k-1).
#     The differences telescope, so bands + residual = source.
#   Representation.  P_k(t) = band power, averaged over channels (powers
#     are averaged, never waveforms, so opposite phases cannot cancel).
#       R_k(t) = 10 log10 (P_k / sum P + floor)          relative dB
#       X_k(t) = R_k(t) - mean over bands of R_k(t)      spectral SHAPE
#     A pure level change multiplies all P_k alike and leaves X unchanged.
#   PCA.  Energy-weighted COVARIANCE PCA (not correlation): each band
#     keeps its real variance in dB; nothing is scaled to unit variance.
#       X(t) = mu + sum_j p_j(t) v_j
#   Transformation.  X'(t) = mu + sum_j q_j(t) v_j, so the gain is
#       D(t) = X' - X = sum_j r_j (q_j(t) - p_j(t)) v_j            [dB]
#       q_j(t) = a_j p_j(tau_j(t))
#     a_j = coefficient, tau_j = time map, r_j = reliability in 0..1.
#     v_j and p_j only appear as the product p_j v_j, so flipping the
#     sign of an eigenvector changes nothing. If all q_j = p_j, D = 0.
#   Reliability r_j.  A mode is trusted when its variance exceeds what
#     estimation noise alone would give (chi-square variance of a band
#     power estimate, with the Marchenko-Pastur edge for finite samples),
#     OR when its trajectory is self-similar beyond the analysis window.
#     It must also exceed an absolute size in dB. Modes without evidence
#     are left untouched. No trajectory is ever peak-normalized.
#   Synthesis.  y = x + wet * sum_k (g_k(t) - 1) b_k(t), g = 10^(D/20).
#     With D = 0 the output is the source, sample for sample. Everything
#     outside the N bands is the residual and passes at unity gain.
#     An attack guard turns the added part down where filter ringing would
#     otherwise put energy ahead of an attack (see section 6).
#
#   KNOWN APPROXIMATION: neighbouring bands overlap, so the achieved
#   spectrum is close to, not identical with, the target. Tick
#   Measure_result to re-analyse the output and report the difference.
# ------------------------------------------------------------
# Changelog
#   v1.0  First version. Retained from PCA_Tone_Shaper v1.0: full-file
#         zero-phase filtering, continuous gain trajectories, residual
#         handling, channel preservation, neutral reconstruction.
#
# Requires: Praat 6.4 or later (no Python, no files written)
# ============================================================

if numberOfSelected ("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif
origSnd = selected ("Sound")
origName$ = selected$ ("Sound")

form PCA Spectral Morphology v1.0
    optionmenu Preset: 3
        option Manual (opens the settings dialogs)
        option Reveal Hidden Morphology
        option Exaggerate Spectral Gestures
        option Spectral Homogenization
        option Freeze Spectral Identity
        option Dominant Morphological Mode
        option Reveal Secondary Structures
        option Inverted Spectral Behaviour
        option Differential Morphology
        option Retrograde Morphology
        option Temporal Counterpoint
        option Displaced Spectral Memory
        option Extreme Morphological Transformation
    real Strength 1.0
    real Time_scale_ms_(0=preset) 0
    real Maximum_gain_dB_(0=preset) 0
    optionmenu Amplitude_relation: 1
        option Shape only, keep local energy
        option Shape only, free level
        option Coupled (level is part of the morphology)
    real Dry_wet 1.0
    optionmenu Output_level: 2
        option Exact (no level stage)
        option Attenuate only if peak exceeds headroom
        option Scale peak to headroom
    boolean Edit_details 0
    boolean Measure_result 1
    boolean Draw_visualization 1
    boolean Play_result 1
endform

headroom = 0.97

# ============================================================
# SETTINGS
# ============================================================
# Every operation is reduced below to the same three things:
# a coefficient a_j per mode, a time map tau_j, and a set of modes.
opAmplify = 1
opCompress = 2
opStabilize = 3
opIsolate = 4
opSecondary = 5
opInvert = 6
opDifferential = 7
opTemporal = 8
opMagnify = 9

procedure setDefaults
    operation = opAmplify
    from_mode = 1
    to_mode = 4
    factor = 1
    other_modes_factor = 0
    isolated_mode = 1
    dominant_mode_factor = 0.25
    highest_secondary_factor = 4
    pC1_factor = 1
    pC2_factor = 1
    pC3_factor = 1
    remaining_modes_factor = 1
    target_mode_size_dB = 3
    highest_magnification = 5
    reverse_trajectories = 0
    displacement_s = 0
    stagger_between_modes_s = 0
    trajectory_speed = 1
    memory_s = 0
    number_of_bands = 16
    lowest_frequency_Hz = 50
    highest_frequency_Hz = 16000
    spectral_floor_dB = 50
    silence_threshold_dB = 40
    reliability_gate = 1
    protect_attacks = 1
    presetT = 100
    presetG = 18
endproc

procedure setPreset
    @setDefaults
    if preset = 1
        presetName$ = "Manual"
    elsif preset = 2
        presetName$ = "HiddenMorphology"
        operation = opMagnify
        presetG = 24
    elsif preset = 3
        presetName$ = "ExaggeratedGestures"
        operation = opAmplify
        factor = 2.2
        presetT = 80
    elsif preset = 4
        presetName$ = "Homogenized"
        operation = opCompress
        factor = 0.3
        to_mode = 3
    elsif preset = 5
        presetName$ = "FrozenIdentity"
        operation = opStabilize
        factor = 0
        presetT = 60
        presetG = 30
    elsif preset = 6
        presetName$ = "DominantMode"
        operation = opIsolate
        isolated_mode = 1
        factor = 1.5
        other_modes_factor = 0
        presetG = 24
    elsif preset = 7
        presetName$ = "SecondaryStructures"
        operation = opSecondary
        presetG = 24
    elsif preset = 8
        presetName$ = "Inverted"
        operation = opInvert
        factor = 1
        to_mode = 6
        presetG = 24
    elsif preset = 9
        presetName$ = "Differential"
        operation = opDifferential
        pC1_factor = 2
        pC2_factor = 0.2
        pC3_factor = -1.5
        remaining_modes_factor = 1
        presetG = 24
    elsif preset = 10
        presetName$ = "Retrograde"
        operation = opTemporal
        reverse_trajectories = 1
        to_mode = 6
        presetG = 24
    elsif preset = 11
        presetName$ = "TemporalCounterpoint"
        operation = opTemporal
        to_mode = 5
        displacement_s = 0.35
        stagger_between_modes_s = 0.35
        factor = 1.5
    elsif preset = 12
        presetName$ = "DisplacedMemory"
        operation = opTemporal
        to_mode = 6
        displacement_s = 0.8
        memory_s = 0.5
        presetT = 150
    else
        presetName$ = "Extreme"
        operation = opTemporal
        reverse_trajectories = 1
        factor = -2
        to_mode = 8
        presetT = 50
        presetG = 36
    endif
endproc
@setPreset

# ---------- optional dialogs: only the fields that the chosen operation uses ----------
if preset = 1 or edit_details
    repeat
        beginPause: "PCA Spectral Morphology: operation and analysis"
            optionmenu: "Operation", operation
                option: "Morphological amplification"
                option: "Morphological compression"
                option: "Spectral stabilization"
                option: "Principal mode isolation"
                option: "Secondary mode emphasis"
                option: "Morphological inversion"
                option: "Differential morphology"
                option: "Temporal reorganization"
                option: "Magnify subtle modes (adaptive)"
            integer: "Number_of_bands", string$ (number_of_bands)
            positive: "Lowest_frequency_Hz", string$ (lowest_frequency_Hz)
            positive: "Highest_frequency_Hz", string$ (highest_frequency_Hz)
            positive: "Spectral_floor_dB", string$ (spectral_floor_dB)
            positive: "Silence_threshold_dB", string$ (silence_threshold_dB)
            boolean: "Reliability_gate", reliability_gate
            boolean: "Protect_attacks", protect_attacks
        clicked = endPause: "Standards", "Continue", 2
        if clicked = 1
            @setPreset
        endif
    until clicked = 2
    if preset = 1
        if operation = opAmplify
            factor = 2
        elsif operation = opCompress
            factor = 0.3
        elsif operation = opStabilize
            factor = 0
        elsif operation = opDifferential
            pC1_factor = 2
            pC2_factor = 0.2
            pC3_factor = -1
        elsif operation = opTemporal
            displacement_s = 0.5
        endif
    endif
    beginPause: "PCA Spectral Morphology: transformation"
        if operation = opAmplify or operation = opCompress or operation = opInvert
            integer: "From_mode", string$ (from_mode)
            integer: "To_mode", string$ (to_mode)
            if operation = opInvert
                comment: "1 = mirror around the mean spectrum; 2 = mirror and double"
            elsif operation = opCompress
                comment: "Proportion of the variation that remains (0 = none, 1 = all)"
            else
                comment: "Multiplies the variation (1 = unchanged, 2 = doubled in dB)"
            endif
            real: "Factor", string$ (factor)
        elsif operation = opStabilize
            comment: "Proportion of ALL reliable variation that remains (0 = frozen)"
            real: "Factor", string$ (factor)
        elsif operation = opIsolate
            integer: "Isolated_mode", string$ (isolated_mode)
            real: "Factor", string$ (factor)
            comment: "Other modes: 1 = preserved, between = attenuated, 0 = removed"
            real: "Other_modes_factor", string$ (other_modes_factor)
        elsif operation = opSecondary
            real: "Dominant_mode_factor", string$ (dominant_mode_factor)
            integer: "To_mode", string$ (to_mode)
            comment: "Secondary modes are raised toward the size of mode 1, at most by:"
            positive: "Highest_secondary_factor", string$ (highest_secondary_factor)
        elsif operation = opDifferential
            comment: "0 = remove, 1 = preserve, 2 = double, -1 = invert"
            real: "PC1_factor", string$ (pC1_factor)
            real: "PC2_factor", string$ (pC2_factor)
            real: "PC3_factor", string$ (pC3_factor)
            real: "Remaining_modes_factor", string$ (remaining_modes_factor)
        elsif operation = opMagnify
            comment: "Reliable modes smaller than this size are raised toward it; larger ones stay"
            positive: "Target_mode_size_dB", string$ (target_mode_size_dB)
            positive: "Highest_magnification", string$ (highest_magnification)
        else
            integer: "From_mode", string$ (from_mode)
            integer: "To_mode", string$ (to_mode)
            boolean: "Reverse_trajectories", reverse_trajectories
            real: "Displacement_s", string$ (displacement_s)
            real: "Stagger_between_modes_s", string$ (stagger_between_modes_s)
            positive: "Trajectory_speed", string$ (trajectory_speed)
            real: "Memory_s", string$ (memory_s)
            real: "Factor", string$ (factor)
        endif
    endPause: "Run", 1
endif
# ---------- end of settings ----------

if time_scale_ms > 0
    scaleT = time_scale_ms / 1000
else
    scaleT = presetT / 1000
endif
if maximum_gain_dB > 0
    maxGain = maximum_gain_dB
else
    maxGain = presetG
endif

opName1$ = "Morphological amplification"
opName2$ = "Morphological compression"
opName3$ = "Spectral stabilization"
opName4$ = "Principal mode isolation"
opName5$ = "Secondary mode emphasis"
opName6$ = "Morphological inversion"
opName7$ = "Differential morphology"
opName8$ = "Temporal reorganization"
opName9$ = "Magnification of subtle modes"
opName$ = opName'operation'$

# ============================================================
# VALIDATION
# ============================================================
selectObject: origSnd
xmin = Get start time
xmax = Get end time
dur = Get total duration
fs = Get sampling frequency
nch = Get number of channels
nSamples = Get number of samples
srcPeak = Get absolute extremum: 0, 0, "None"

if srcPeak = undefined or srcPeak < 1e-7
    exitScript: "The selected Sound is silent: there is no spectral variation to analyse."
endif
if dur < 0.12
    exitScript: "The Sound is too short (", fixed$ (dur * 1000, 0), " ms). At least 120 ms is needed to observe spectral change."
endif
if fs < 4000
    exitScript: "The sampling frequency (", fixed$ (fs, 0), " Hz) is too low. At least 4000 Hz is needed."
endif
if strength < 0 or strength > 4
    exitScript: "Strength must be between 0 (neutral) and 4."
endif
if dry_wet < 0 or dry_wet > 1
    exitScript: "Dry_wet must be between 0 and 1."
endif
if trajectory_speed <= 0
    exitScript: "Trajectory_speed must be greater than 0."
endif
if memory_s < 0
    exitScript: "Memory_s cannot be negative."
endif

note$ = ""
if scaleT < 0.02
    scaleT = 0.02
    note$ = note$ + "  Time scale raised to 20 ms." + newline$
endif
if scaleT > dur / 6
    scaleT = dur / 6
    note$ = note$ + "  Time scale shortened to " + fixed$ (scaleT * 1000, 0) + " ms: the Sound lasts only " + fixed$ (dur, 2) + " s." + newline$
endif
maxGain = min (maxGain, 48)
spectral_floor_dB = max (20, min (90, spectral_floor_dB))
silence_threshold_dB = max (10, min (90, silence_threshold_dB))

nyq = fs / 2
fLow = max (20, lowest_frequency_Hz)
fHigh = min (highest_frequency_Hz, 0.92 * nyq)
if fHigh < 4 * fLow
    exitScript: "The analysed range is too narrow: ", fixed$ (fLow, 0), " to ", fixed$ (fHigh, 0), " Hz."
endif

# ERB-rate scale (Glasberg & Moore 1990). It is close to logarithmic above
# about 500 Hz, but does not make the low bands so narrow that they ring.
erbLow = 21.4 * log10 (1 + 0.00437 * fLow)
erbHigh = 21.4 * log10 (1 + 0.00437 * fHigh)
nB = max (4, min (32, number_of_bands))
nBmax = floor ((erbHigh - erbLow) / 1.1)
if nB > nBmax
    nB = nBmax
    note$ = note$ + "  Number of bands limited to " + string$ (nB) + " (one band per 1.1 ERB)." + newline$
endif

# Edge k is stored at index k+1 (k = 0..N)
edge# = zero# (nB + 1)
trans# = zero# (nB + 1)
centre# = zero# (nB)
for k from 1 to nB + 1
    erb = erbLow + (k - 1) * (erbHigh - erbLow) / nB
    edge#[k] = (10 ^ (erb / 21.4) - 1) / 0.00437
endfor
for k from 1 to nB
    erb = erbLow + (k - 0.5) * (erbHigh - erbLow) / nB
    centre#[k] = (10 ^ (erb / 21.4) - 1) / 0.00437
endfor
# Half-width of each raised-cosine transition: half the narrower neighbour,
# so that transitions meet but never overlap.
for k from 1 to nB + 1
    if k = 1
        trans#[k] = 0.5 * min (edge#[1], edge#[2] - edge#[1])
    else
        trans#[k] = 0.5 * (edge#[k] - edge#[k - 1])
    endif
endfor

# Time grid
dt = scaleT / 5
if dur / dt > 12000
    dt = dur / 12000
    if dt > scaleT / 3
        dt = scaleT / 3
    endif
endif
padN = ceiling ((scaleT + 3 * dt + 0.05) * fs)
padT = padN / fs

writeInfoLine: "=== PCA Spectral Morphology v1.0 ==="
appendInfoLine: "Source: ", origName$, " | ", fixed$ (dur, 3), " s | ", fixed$ (fs, 0), " Hz | ", nch, " channel(s)"
appendInfoLine: "Preset: ", presetName$, " | Operation: ", opName$, " | Strength ", fixed$ (strength, 2)
appendInfoLine: "Bands: ", nB, " ERB-spaced, ", fixed$ (fLow, 0), "-", fixed$ (fHigh, 0), " Hz | time scale ", fixed$ (scaleT * 1000, 0), " ms"
if note$ <> ""
    appendInfo: note$
endif

# ============================================================
# ANALYSIS PROCEDURES
# ============================================================

# Low-pass at edge .k (stored index), zero phase, all channels.
procedure lowPass: .snd, .k
    selectObject: .snd
    .id = Filter (pass Hann band): 0, edge#[.k], trans#[.k]
endproc

# Band levels in dB of a PADDED Sound -> Matrix (bands x frames).
# The bands are exactly those used for synthesis.
procedure analyseBands: .snd
    @lowPass: .snd, 1
    .prev = lowPass.id
    for .k from 1 to nB
        @lowPass: .snd, .k + 1
        .next = lowPass.id
        selectObject: .prev
        Formula: "object [" + string$ (.next) + ", row, col] - self"
        # To Intensity averages POWER over channels; effective window = scaleT
        .int = To Intensity: 3.2 / scaleT, dt, "no"
        if .k = 1
            .nf = Get number of frames
            .x1 = Get time from frame number: 1
            # keep the frames that cover the unpadded sound, plus one each side
            .i1 = max (1, floor ((padT - .x1) / dt))
            .i2 = min (.nf, ceiling ((padT + dur - .x1) / dt) + 2)
            .n = .i2 - .i1 + 1
            .t1 = .x1 + (.i1 - 1) * dt - padT
            .mat = Create Matrix: "levels", .t1 - dt / 2, .t1 + (.n - 0.5) * dt, .n, dt, .t1, 0.5, nB + 0.5, nB, 1, 1, "-300"
        endif
        selectObject: .int
        .im = Down to Matrix
        selectObject: .mat
        Formula: "if row = " + string$ (.k) + " then object [" + string$ (.im) + ", 1, col + " + string$ (.i1 - 1) + "] else self fi"
        removeObject: .prev, .int, .im
        .prev = .next
    endfor
    removeObject: .prev
endproc

# Levels -> relative power Matrix .rel (dB, unfloored), vector of total level
procedure relativeLevels: .mat
    selectObject: .mat
    .pow = Copy: "power"
    Formula: "10 ^ (self / 10)"
    .p## = Get all values
    .one## = zero## (1, nB)
    for .k from 1 to nB
        .one## [1, .k] = 1
    endfor
    .tot## = mul## (.one##, .p##)
    .totMat = Create simple Matrix from values: "total", .tot##
    Formula: "10 * log10 (self + 1e-30)"
    selectObject: .mat
    .rel = Copy: "relative"
    Formula: "self - object [" + string$ (.totMat) + ", 1, col]"
    removeObject: .pow
endproc

# Representation X (eligible bands only contribute to the shape mean)
procedure representation: .rel, .totMat, .ref
    selectObject: .rel
    .x = Copy: "X"
    Formula: "10 * log10 (10 ^ (self / 10) + 10 ^ (-spectral_floor_dB / 10))"
    if amplitude_relation = 3
        # coupled: absolute level stays in, limited at the silence threshold
        Formula: "self + max (object [" + string$ (.totMat) + ", 1, col] - " + string$ (.ref) + ", -silence_threshold_dB - 10)"
    else
        .v## = Get all values
        .m## = mul## (shapeMean##, .v##)
        .m = Create simple Matrix from values: "m", .m##
        selectObject: .x
        Formula: "self - object [" + string$ (.m) + ", 1, col]"
        removeObject: .m
    endif
endproc

# ============================================================
# 1. ANALYSIS
# ============================================================
appendInfoLine: ""
appendInfoLine: "Analysing ", nB, " bands..."
selectObject: origSnd
padded = Extract part: xmin - padT, xmax + padT, "rectangular", 1, "no"
Rename: "padded"
nPad = Get number of samples
padN = round ((nPad - nSamples) / 2)
padT = padN / fs

@analyseBands: padded
levMat = analyseBands.mat
nF = analyseBands.n
tFirst = analyseBands.t1
@relativeLevels: levMat
relMat = relativeLevels.rel
totMat = relativeLevels.totMat
tot## = relativeLevels.tot##

# ---------- frame weights: silence and file edges ----------
# mask# drives the gains, stat# the statistics. Both are smooth ramps.
maxLev = -1000
lev# = zero# (nF)
for i from 1 to nF
    lev#[i] = 10 * log10 (tot##[1, i] + 1e-30)
    if lev#[i] > maxLev
        maxLev = lev#[i]
    endif
endfor
mask# = zero# (nF)
stat# = zero# (nF)
nActive = 0
sumStat = 0
for i from 1 to nF
    w = (lev#[i] - maxLev + silence_threshold_dB + 10) / 10
    w = max (0, min (1, w))
    mask#[i] = w
    if w > 0
        nActive = nActive + 1
    endif
    t = tFirst + (i - 1) * dt
    # frames whose window crosses the file ends contain the cut itself
    edgeW = max (0, min (1, 2 * min (t, dur - t) / scaleT))
    stat#[i] = w * edgeW
    sumStat = sumStat + stat#[i]
endfor
nEff = max (1, sumStat * dt / scaleT)

# ---------- band eligibility ----------
# A band takes part only if it rises above the spectral floor in at least
# 10 percent of the (weighted) sounding frames.
rel## = zero## (nB, nF)
selectObject: relMat
rel## = Get all values
eligible# = zero# (nB)
nE = 0
bandOf# = zero# (nB)
for k from 1 to nB
    s = 0
    for i from 1 to nF
        if rel##[k, i] > 5 - spectral_floor_dB
            s = s + stat#[i]
        endif
    endfor
    if sumStat > 0 and s / max (sumStat, 1e-9) >= 0.1
        eligible#[k] = 1
        nE = nE + 1
        bandOf#[nE] = k
    endif
endfor

bypass$ = ""
if nE < 2 and amplitude_relation < 3
    bypass$ = "fewer than two bands carry energy, so there is no spectral shape to transform"
elsif nE < 1 or nActive < 6
    bypass$ = "not enough sounding frames"
endif

shapeMean## = zero## (1, nB)
for k from 1 to nB
    shapeMean##[1, k] = eligible#[k] / max (1, nE)
endfor
@representation: relMat, totMat, maxLev
xMat = representation.x
selectObject: xMat
x## = Get all values
# Within half a time scale of the file ends the window contains the cut
# itself. Hold the nearest clean state there instead of transforming a click.
iFirst = max (1, min (nF, ceiling ((scaleT / 2 - tFirst) / dt) + 1))
iLast = max (iFirst, min (nF, floor ((dur - scaleT / 2 - tFirst) / dt) + 1))
for k from 1 to nB
    for i from 1 to iFirst - 1
        x##[k, i] = x##[k, iFirst]
    endfor
    for i from iLast + 1 to nF
        x##[k, i] = x##[k, iLast]
    endfor
endfor

# ============================================================
# 2. WEIGHTED COVARIANCE PCA (eligible bands)
# ============================================================
nM = max (1, nE)
mu# = zero# (nB)
y## = zero## (nM, nF)
yw## = zero## (nM, nF)
sumStat = max (sumStat, 1e-9)
for m from 1 to nE
    k = bandOf#[m]
    s = 0
    for i from 1 to nF
        s = s + stat#[i] * x##[k, i]
    endfor
    mu#[k] = s / sumStat
    for i from 1 to nF
        y##[m, i] = x##[k, i] - mu#[k]
        yw##[m, i] = y##[m, i] * stat#[i] / sumStat
    endfor
endfor
cov## = mul## (yw##, transpose## (y##))

# Cyclic Jacobi eigendecomposition of the symmetric covariance matrix.
procedure jacobi: .n
    .a## = cov##
    .v## = zero## (.n, .n)
    .trace = 0
    for .i from 1 to .n
        .v##[.i, .i] = 1
        .trace = .trace + .a##[.i, .i]
    endfor
    .sweep = 0
    repeat
        .off = 0
        for .p from 1 to .n - 1
            for .q from .p + 1 to .n
                .off = .off + .a##[.p, .q] ^ 2
            endfor
        endfor
        .sweep = .sweep + 1
        if .off > 1e-26 * .trace ^ 2
            for .p from 1 to .n - 1
                for .q from .p + 1 to .n
                    .apq = .a##[.p, .q]
                    if abs (.apq) > 1e-300
                        .th = (.a##[.q, .q] - .a##[.p, .p]) / (2 * .apq)
                        if .th >= 0
                            .t = 1 / (.th + sqrt (1 + .th ^ 2))
                        else
                            .t = -1 / (-.th + sqrt (1 + .th ^ 2))
                        endif
                        .c = 1 / sqrt (1 + .t ^ 2)
                        .s = .t * .c
                        for .r from 1 to .n
                            .x = .a##[.r, .p]
                            .y = .a##[.r, .q]
                            .a##[.r, .p] = .c * .x - .s * .y
                            .a##[.r, .q] = .s * .x + .c * .y
                        endfor
                        for .r from 1 to .n
                            .x = .a##[.p, .r]
                            .y = .a##[.q, .r]
                            .a##[.p, .r] = .c * .x - .s * .y
                            .a##[.q, .r] = .s * .x + .c * .y
                        endfor
                        for .r from 1 to .n
                            .x = .v##[.r, .p]
                            .y = .v##[.r, .q]
                            .v##[.r, .p] = .c * .x - .s * .y
                            .v##[.r, .q] = .s * .x + .c * .y
                        endfor
                    endif
                endfor
            endfor
        endif
    until .off <= 1e-26 * .trace ^ 2 or .sweep >= 30
endproc
@jacobi: nM

# Order by eigenvalue; fix the display sign so that a positive score means
# "more energy in the upper bands" (cosmetic: the sound does not depend on it).
lambda# = zero# (nM)
vec## = zero## (nM, nM)
used# = zero# (nM)
totalVar = 0
for j from 1 to nM
    best = 0
    bestVal = -1e300
    for m from 1 to nM
        if used#[m] = 0 and jacobi.a##[m, m] > bestVal
            best = m
            bestVal = jacobi.a##[m, m]
        endif
    endfor
    used#[best] = 1
    lambda#[j] = max (0, bestVal)
    totalVar = totalVar + lambda#[j]
    tilt = 0
    for m from 1 to nM
        tilt = tilt + jacobi.v##[m, best] * (m - (nM + 1) / 2)
    endfor
    sgn = if tilt < 0 then -1 else 1 fi
    for m from 1 to nM
        vec##[m, j] = sgn * jacobi.v##[m, best]
    endfor
endfor
# ---------- end of PCA ----------

# scores: modes x frames
p## = mul## (transpose## (vec##), y##)

sumSq = 0
for j from 1 to nM
    sumSq = sumSq + lambda#[j] ^ 2
endfor
effRank = if sumSq > 0 then totalVar ^ 2 / sumSq else 0 fi

# ============================================================
# 3. RELIABILITY OF EACH MODE
# ============================================================
# Expected variance (dB^2) of a band level if the band held stationary
# Gaussian noise: gamma-distributed power with shape B*T.
noiseVar# = zero# (nM)
for m from 1 to nE
    k = bandOf#[m]
    kappa = max (0.5, (edge#[k + 1] - edge#[k]) * scaleT)
    noiseVar#[m] = 18.861 * (1 / kappa + 1 / (2 * kappa ^ 2) + 1 / (6 * kappa ^ 3))
endfor
mpEdge = (1 + sqrt (nM / nEff)) ^ 2
rel# = zero# (nM)
ratio# = zero# (nM)
selfSim# = zero# (nM)
rmsMode# = zero# (nM)
nReliable = 0
acLow = max (0.35, 2.2 / sqrt (nEff))
for j from 1 to nM
    rmsMode#[j] = sqrt (lambda#[j] / nM)
    if nE >= 1 and lambda#[j] > 1e-12 * max (totalVar, 1e-12) and lambda#[j] > 1e-9
        nv = 0
        for m from 1 to nM
            nv = nv + vec##[m, j] ^ 2 * noiseVar#[m]
        endfor
        ratio#[j] = lambda#[j] / nv
        # self-similarity at two lags beyond the analysis window
        for g from 1 to 2
            lag = round ((0.5 + g) * scaleT / dt)
            s = 0
            sw = 0
            sa = 0
            sb = 0
            for i from 1 to nF - lag
                w = stat#[i] * stat#[i + lag]
                if w > 0
                    s = s + w * p##[j, i] * p##[j, i + lag]
                    sa = sa + w * p##[j, i] ^ 2
                    sb = sb + w * p##[j, i + lag] ^ 2
                endif
            endfor
            if sa > 0 and sb > 0
                selfSim#[j] = max (selfSim#[j], abs (s) / sqrt (sa * sb))
            endif
        endfor
        rVar = (ratio#[j] / (1.25 * mpEdge) - 1)
        rVar = max (0, min (1, rVar))
        rSim = (selfSim#[j] - acLow) / 0.25
        rSim = max (0, min (1, rSim))
        rAbs = (rmsMode#[j] - 0.1) / 0.2
        rAbs = max (0, min (1, rAbs))
        rel#[j] = rAbs * max (rVar, rSim)
    endif
    if rel#[j] >= 0.5
        nReliable = nReliable + 1
    endif
endfor
gateUsed# = rel#
if not reliability_gate
    for j from 1 to nM
        gateUsed#[j] = if rmsMode#[j] > 0.001 then 1 else 0 fi
    endfor
endif

# ---------- report what was found ----------
appendInfoLine: "Sounding frames: ", nActive, " of ", nF, " (", nF - nActive, " excluded as silence) | bands used: ", nE, " of ", nB
appendInfoLine: "Total variation: ", fixed$ (sqrt (totalVar / nM), 2), " dB RMS per band | effective rank ", fixed$ (effRank, 2), " | reliable modes ", nReliable
appendInfoLine: ""
appendInfoLine: "mode  variance  cumulative  size(dB)  vs.noise  self-sim.  reliability  contrast"

procedure rangeName: .j, .sign
    # the strongest contiguous region on one side of the loading
    .best = 0
    .bm = 1
    for .m from 1 to nM
        if .sign * vec##[.m, .j] > .best
            .best = .sign * vec##[.m, .j]
            .bm = .m
        endif
    endfor
    .lo = .bm
    .hi = .bm
    .go = 1
    while .go
        .go = 0
        if .lo > 1
            if .sign * vec##[.lo - 1, .j] > 0.5 * .best
                .lo = .lo - 1
                .go = 1
            endif
        endif
    endwhile
    .go = 1
    while .go
        .go = 0
        if .hi < nM
            if .sign * vec##[.hi + 1, .j] > 0.5 * .best
                .hi = .hi + 1
                .go = 1
            endif
        endif
    endwhile
    if .best > 0 and nE > 0
        .s$ = fixed$ (edge#[bandOf#[.lo]], 0) + "-" + fixed$ (edge#[bandOf#[.hi] + 1], 0)
    else
        .s$ = "none"
    endif
endproc
procedure num: .v, .d, .w, .unit$
    # fixed$ ignores the precision for 0 and very small values
    .r = round (.v * 10 ^ .d) / 10 ^ .d
    if .r = 0
        .n$ = if .d = 1 then "0.0" else if .d = 2 then "0.00" else "0.000" fi fi
    else
        .n$ = fixed$ (.r, .d)
    endif
    @pad: .n$ + .unit$, .w
endproc
procedure pad: .v$, .w
    .s$ = .v$
    while length (.s$) < .w
        .s$ = " " + .s$
    endwhile
endproc

cum = 0
nShow = min (nM, 6)
for j from 1 to nM
    share = if totalVar > 0 then 100 * lambda#[j] / totalVar else 0 fi
    cum = cum + share
    if j <= nShow and nE > 0
        @pad: "PC" + string$ (j), 4
        line$ = pad.s$
        @num: share, 1, 10, "%"
        line$ = line$ + pad.s$
        @num: cum, 1, 12, "%"
        line$ = line$ + pad.s$
        @num: rmsMode#[j], 2, 10, ""
        line$ = line$ + pad.s$
        @num: min (ratio#[j], 9999), 1, 10, "x"
        line$ = line$ + pad.s$
        @num: selfSim#[j], 2, 11, ""
        line$ = line$ + pad.s$
        @num: rel#[j], 2, 13, ""
        line$ = line$ + pad.s$
        @rangeName: j, 1
        up$ = rangeName.s$
        @rangeName: j, -1
        appendInfoLine: line$, "  ", up$, " against ", rangeName.s$, " Hz"
    endif
endfor

# ============================================================
# 4. TRANSFORMATION OF THE MODES
# ============================================================
# coef#[j] = a_j ; temporal#[j] = 1 if the time map applies to mode j
coef# = zero# (nM)
temporal# = zero# (nM)
for j from 1 to nM
    coef#[j] = 1
endfor
from_mode = max (1, from_mode)
if from_mode > nM and bypass$ = ""
    bypass$ = "the selected modes do not exist (only " + string$ (nM) + " modes were found)"
endif
to_mode = min (nM, max (from_mode, to_mode))
magnification = 1
for j from 1 to nM
    chosen = j >= from_mode and j <= to_mode
    if operation = opAmplify or operation = opCompress
        if chosen
            coef#[j] = factor
        endif
    elsif operation = opStabilize
        coef#[j] = factor
    elsif operation = opIsolate
        if j = isolated_mode
            coef#[j] = factor
        else
            coef#[j] = other_modes_factor
        endif
    elsif operation = opSecondary
        if j = 1
            coef#[j] = dominant_mode_factor
        elsif j <= to_mode and lambda#[j] > 0
            coef#[j] = max (1, min (highest_secondary_factor, sqrt (lambda#[1] / lambda#[j])))
        endif
    elsif operation = opInvert
        if chosen
            coef#[j] = -factor
        endif
    elsif operation = opDifferential
        if j = 1
            coef#[j] = pC1_factor
        elsif j = 2
            coef#[j] = pC2_factor
        elsif j = 3
            coef#[j] = pC3_factor
        else
            coef#[j] = remaining_modes_factor
        endif
    elsif operation = opTemporal
        if chosen
            coef#[j] = factor
            temporal#[j] = 1
        endif
    endif
endfor
if operation = opMagnify
    # Deliberate, reported exaggeration. Each mode smaller than the target
    # size is raised toward it; modes that are already larger are preserved.
    for j from 1 to nM
        if rmsMode#[j] > 0
            coef#[j] = max (1, min (highest_magnification, target_mode_size_dB / rmsMode#[j]))
        endif
        if gateUsed#[j] > 0
            magnification = max (magnification, coef#[j])
        endif
    endfor
endif
if operation = opIsolate and isolated_mode > nM and bypass$ = ""
    bypass$ = "mode " + string$ (isolated_mode) + " does not exist (only " + string$ (nM) + " modes were found)"
endif

# ---------- time maps ----------
# Trajectories are read along SOUNDING time: silent frames are taken out
# first, so nothing is interpolated across a pause. Beyond either end the
# trajectory is reflected (read backwards), which keeps it continuous.
active# = zero# (max (1, nActive))
n = 0
for i from 1 to nF
    if mask#[i] > 0
        n = n + 1
        active#[n] = i
    endif
endfor
q## = p##
nA = nActive

procedure remapMode: .j, .shift
    .seq# = zero# (nA)
    for .n from 1 to nA
        .seq#[.n] = p##[.j, active#[.n]]
    endfor
    # Where a pause was removed two unrelated states meet: join them over
    # one time scale so that the moved trajectory contains no step.
    .h = max (1, round (scaleT / dt / 2))
    for .n from 1 to nA - 1
        if active#[.n + 1] - active#[.n] > 1
            .a = max (1, .n - .h)
            .b = min (nA, .n + 1 + .h)
            .va = .seq#[.a]
            .vb = .seq#[.b]
            for .m from .a to .b
                .u = (.m - .a) / (.b - .a)
                .seq#[.m] = .va + (.vb - .va) * (0.5 - 0.5 * cos (pi * .u))
            endfor
        endif
    endfor
    .last = nA - 1
    .alpha = dt / (memory_s + dt)
    for .n from 1 to nA
        .u = .n - 1
        if reverse_trajectories
            .u = .last - .u
        endif
        .u = .u * trajectory_speed - .shift / dt
        # reflection into 0...last
        .u = .u - 2 * .last * floor (.u / (2 * .last))
        if .u > .last
            .u = 2 * .last - .u
        endif
        .lo = min (nA - 1, floor (.u) + 1)
        .frac = .u - (.lo - 1)
        .val = .seq#[.lo] + .frac * (.seq#[.lo + 1] - .seq#[.lo])
        if .n = 1
            .mem = .val
        else
            .mem = .mem + .alpha * (.val - .mem)
        endif
        q##[.j, active#[.n]] = coef#[.j] * .mem
    endfor
endproc

if bypass$ = ""
    for j from 1 to nM
        if temporal#[j]
            @remapMode: j, displacement_s + (j - from_mode) * stagger_between_modes_s
        elsif coef#[j] <> 1
            for i from 1 to nF
                q##[j, i] = coef#[j] * p##[j, i]
            endfor
        endif
    endfor
endif

# ---------- D = sum_j r_j (q_j - p_j) v_j ----------
d## = zero## (nM, nF)
anyChange = 0
for j from 1 to nM
    if (coef#[j] <> 1 or temporal#[j]) and gateUsed#[j] > 0 and strength > 0 and bypass$ = ""
        anyChange = 1
        for i from 1 to nF
            d##[j, i] = strength * gateUsed#[j] * (q##[j, i] - p##[j, i])
        endfor
    endif
endfor
if bypass$ = "" and anyChange = 0
    if strength = 0
        bypass$ = "strength is 0"
    else
        bypass$ = "no reliable mode of spectral change is addressed by this setting"
    endif
endif
# target scores actually requested, after strength and reliability
target## = p## + d##
req## = mul## (vec##, d##)
full## = zero## (nB, nF)
for m from 1 to nE
    k = bandOf#[m]
    for i from 1 to nF
        full##[k, i] = req##[m, i]
    endfor
endfor

# ============================================================
# 5. GAINS
# ============================================================
# Matrix with a real time axis, in dB first
selectObject: levMat
gainMat = Copy: "gain"
reqMat = Create simple Matrix from values: "requested", full##
maskMat = Create simple Matrix: "mask", 1, nF, "0"
for i from 1 to nF
    Set value: 1, i, mask#[i]
endfor
selectObject: gainMat
# (a) silence mask; (b) no boost for a band that is at the spectral floor:
#     there is nothing there except noise
Formula: "object [reqMat, row, col] * object [maskMat, 1, col] * (if object [reqMat, row, col] > 0 then max (0, min (1, (object [relMat, row, col] + spectral_floor_dB) / 10)) else 1 fi)"
# (c) soft limit: exact up to 75 percent of the maximum, then bending
knee = 0.75 * maxGain
room = 0.25 * maxGain
before## = Get all values
Formula: "if abs (self) <= knee then self else (if self > 0 then 1 else -1 fi) * (knee + room * tanh ((abs (self) - knee) / room)) fi"
after## = Get all values

# (d) optional: restore the local energy of the sum of the bands
if amplitude_relation = 1 and bypass$ = ""
    tmp = Copy: "newpower"
    Formula: "10 ^ ((object [relMat, row, col] + self) / 10)"
    np## = Get all values
    np## = mul## (relativeLevels.one##, np##)
    cMat = Create simple Matrix from values: "comp", np##
    Formula: "-10 * log10 (self + 1e-30)"
    selectObject: gainMat
    Formula: "max (-maxGain - 12, min (maxGain, self + object [cMat, 1, col]))"
    removeObject: tmp, cMat
endif
gain## = Get all values

# how much of the request met the limit?
nLimited = 0
nCells = 0
peakUp = 0
peakDown = 0
for m from 1 to nE
    k = bandOf#[m]
    for i from 1 to nF
        if mask#[i] > 0.5
            nCells = nCells + 1
            if abs (before##[k, i]) > knee
                nLimited = nLimited + 1
            endif
            peakUp = max (peakUp, gain##[k, i])
            peakDown = min (peakDown, gain##[k, i])
        endif
    endfor
endfor
limitedPct = 100 * nLimited / max (1, nCells)

appendInfoLine: ""
if bypass$ <> ""
    appendInfoLine: "RESULT: exact copy of the source, because ", bypass$, "."
else
    line$ = "Transformation:"
    for j from 1 to nShow
        line$ = line$ + "  PC" + string$ (j) + " x" + fixed$ (coef#[j], 2)
        if temporal#[j]
            line$ = line$ + " (time-mapped)"
        endif
    endfor
    appendInfoLine: line$
    if operation = opMagnify
        appendInfoLine: "Modes below ", fixed$ (target_mode_size_dB, 1), " dB were raised toward that size; largest factor used: ", fixed$ (magnification, 2)
    endif
    appendInfoLine: "Applied gain range: ", fixed$ (peakDown, 1), " to +", fixed$ (peakUp, 1), " dB | bent by the gain limit: ", fixed$ (limitedPct, 1), "% of cells"
endif

# ============================================================
# 6. SYNTHESIS:  y = x + wet * sum (g_k - 1) b_k
# ============================================================
selectObject: origSnd
outS = Copy: origName$ + "_PCAMorph_" + presetName$
if bypass$ = "" and dry_wet > 0
    appendInfoLine: "Rendering..."
    selectObject: gainMat
    linMat = Copy: "gminus1"
    Formula: "10 ^ (self / 20) - 1"
    selectObject: padded
    corr = Copy: "correction"
    Formula: "0"
    @lowPass: padded, 1
    prev = lowPass.id
    for k from 1 to nB
        @lowPass: padded, k + 1
        next = lowPass.id
        selectObject: corr
        # the gain is interpolated linearly in time; x - padT = time in the source
        Formula: "self + object (linMat, x - padT, k) * (object [next, row, col] - object [prev, row, col])"
        removeObject: prev
        prev = next
    endfor
    removeObject: prev, linMat
    # Attack guard. Zero-phase band filters ring symmetrically, so with very
    # unequal gains a little energy appears BEFORE an attack. Compare the
    # correction with the source on a fine (6 ms) and on the morphological
    # time scale; where the fine ratio exceeds the coarse one by more than
    # 6 dB the energy is displaced in time, and the correction is turned down.
    # About the last 5 ms before an attack lie within the fine window and keep
    # some ringing. Steady and pitched sounds are normally not affected.
    if protect_attacks
        selectObject: padded
        fineS = To Intensity: 3.2 / 0.006, 0.001, "no"
        fineSm = Down to Matrix
        selectObject: padded
        slowS = To Intensity: 3.2 / scaleT, 0.01, "no"
        slowSm = Down to Matrix
        selectObject: corr
        fineC = To Intensity: 3.2 / 0.006, 0.001, "no"
        fineCm = Down to Matrix
        selectObject: corr
        slowC = To Intensity: 3.2 / scaleT, 0.01, "no"
        slowCm = Down to Matrix
        selectObject: fineCm
        guard = Copy: "guard"
        Formula: "self - object [fineSm, 1, col] - 6 - max (0, if x < padT - scaleT / 4 or x > padT + dur + scaleT / 4 then 0 else object (slowCm, x, 1) - object (slowSm, x, 1) fi)"
        Formula: "10 ^ (-max (0, min (200, self)) / 20)"
        selectObject: corr
        Formula: "self * object (guard, x, 1)"
        removeObject: fineS, fineSm, slowS, slowSm, fineC, fineCm, slowC, slowCm, guard
    endif
    selectObject: outS
    Formula: "self + dry_wet * object [corr, row, col + padN]"
endif

# ============================================================
# 7. WHAT WAS ACHIEVED: re-analysis of the output with the same bands
# ============================================================
measured = 0
if measure_result and bypass$ = "" and dry_wet > 0
    appendInfoLine: "Measuring the result..."
    selectObject: corr
    Formula: "object [padded, row, col] + dry_wet * self"
    @analyseBands: corr
    lev2 = analyseBands.mat
    @relativeLevels: lev2
    @representation: relativeLevels.rel, relativeLevels.totMat, maxLev
    selectObject: representation.x
    x2## = Get all values
    lev2tot## = relativeLevels.tot##
    removeObject: lev2, relativeLevels.rel, relativeLevels.totMat, representation.x
    # what ideal, non-overlapping bands would give with the applied gains
    selectObject: levMat
    ideal = Copy: "ideal"
    Formula: "self + 20 * log10 (abs (1 + dry_wet * (10 ^ (object [gainMat, row, col] / 20) - 1)) + 1e-15)"
    @relativeLevels: ideal
    @representation: relativeLevels.rel, relativeLevels.totMat, maxLev
    selectObject: representation.x
    x3## = Get all values
    removeObject: ideal, relativeLevels.rel, relativeLevels.totMat, representation.x
    y2## = zero## (nM, nF)
    for m from 1 to nE
        k = bandOf#[m]
        for i from 1 to nF
            y2##[m, i] = x2##[k, i] - mu#[k]
        endfor
    endfor
    p2## = mul## (transpose## (vec##), y2##)
    measured = 1
    appendInfoLine: ""
    appendInfoLine: "mode   source(dB)  target(dB)  achieved(dB)  achieved-target correlation"
    achSD# = zero# (nM)
    tarSD# = zero# (nM)
    achR# = zero# (nM)
    for j from 1 to nShow
        st = 0
        sa = 0
        mt = 0
        ma = 0
        for i from 1 to nF
            mt = mt + stat#[i] * target##[j, i] / sumStat
            ma = ma + stat#[i] * p2##[j, i] / sumStat
        endfor
        sta = 0
        for i from 1 to nF
            a = target##[j, i] - mt
            b = p2##[j, i] - ma
            st = st + stat#[i] * a * a / sumStat
            sa = sa + stat#[i] * b * b / sumStat
            sta = sta + stat#[i] * a * b / sumStat
        endfor
        tarSD#[j] = sqrt (st / nM)
        achSD#[j] = sqrt (sa / nM)
        achR#[j] = if st > 1e-9 and sa > 1e-9 then sta / sqrt (st * sa) else 0 fi
        @pad: "PC" + string$ (j), 4
        line$ = pad.s$
        @num: rmsMode#[j], 2, 13, ""
        line$ = line$ + pad.s$
        @num: tarSD#[j], 2, 12, ""
        line$ = line$ + pad.s$
        @num: achSD#[j], 2, 14, ""
        line$ = line$ + pad.s$
        if tarSD#[j] > 0.05
            @num: achR#[j], 3, 12, ""
        else
            @pad: "(target ~ 0)", 16
        endif
        appendInfoLine: line$, pad.s$
    endfor
    # whole-representation error, and change of local level
    tShape## = mul## (vec##, target##)
    errSum = 0
    chgSum = 0
    levSum = 0
    fbSum = 0
    for i from 1 to nF
        if stat#[i] > 0
            for m from 1 to nE
                errSum = errSum + stat#[i] * (y2##[m, i] - tShape##[m, i]) ^ 2
                k = bandOf#[m]
                fbSum = fbSum + stat#[i] * (x2##[k, i] - x3##[k, i]) ^ 2
                chgSum = chgSum + stat#[i] * (tShape##[m, i] - y##[m, i]) ^ 2
            endfor
            levSum = levSum + stat#[i] * (10 * log10 ((lev2tot##[1, i] + 1e-30) / (tot##[1, i] + 1e-30))) ^ 2
        endif
    endfor
    errRms = sqrt (errSum / (sumStat * nM))
    chgRms = sqrt (chgSum / (sumStat * nM))
    levRms = sqrt (levSum / sumStat)
    fbRms = sqrt (fbSum / (sumStat * nM))
    appendInfoLine: "Requested change: ", fixed$ (chgRms, 2), " dB RMS"
    appendInfoLine: "Distance of the output from the target: ", fixed$ (errRms, 2), " dB RMS, of which the filter bank and attack guard alone: ", fixed$ (fbRms, 2), " dB"
    appendInfoLine: "  (the rest comes from the gain limit, the spectral floor and the silence mask)"
    appendInfoLine: "Local level moved by ", fixed$ (levRms, 2), " dB RMS"
endif

# ---------- output level (one constant gain; never a limiter) ----------
selectObject: outS
outPeak = Get absolute extremum: 0, 0, "None"
levelGain = 1
if output_level = 3 or (output_level = 2 and outPeak > headroom and bypass$ = "")
    levelGain = headroom / outPeak
    Formula: "self * levelGain"
endif
finalPeak = Get absolute extremum: 0, 0, "None"
appendInfoLine: ""
appendInfoLine: "Output: ", nch, " channel(s) | peak ", fixed$ (finalPeak, 4), " | constant level change ", fixed$ (20 * log10 (levelGain), 2), " dB"
if finalPeak > 1
    appendInfoLine: "NOTE: the peak exceeds 1. Playback or saving to a WAV file would clip."
endif

# ============================================================
# 8. VISUALIZATION
# ============================================================
procedure panel: .y1, .y2, .xa, .xb, .ya, .yb
    Font size: 6
    Select inner viewport: 0.60, 7.70, .y1, .y2
    Axes: .xa, .xb, .ya, .yb
endproc

# heat map of a (bands x frames) array held in heat##
procedure heat: .y1, .y2, .lim, .title$
    Colour: "Black"
    @panel: .y1, .y2, 0, dur, 0.5, nB + 0.5
    Paint rectangle: "{0.86, 0.86, 0.86}", 0, dur, 0.5, nB + 0.5
    .nc = min (180, nF)
    .cw = dur / .nc
    for .k from 1 to nB
        if eligible#[.k]
            .run = -99
            .from = 0
            for .c from 1 to .nc + 1
                if .c <= .nc
                    .i = round (((.c - 0.5) * .cw - tFirst) / dt) + 1
                    .i = max (1, min (nF, .i))
                    if mask#[.i] > 0.3
                        .lv = round (8 * max (-1, min (1, heat##[.k, .i] / .lim)))
                    else
                        .lv = -99
                    endif
                else
                    .lv = 99
                endif
                if .lv <> .run
                    if .run > -99
                        .a = abs (.run) / 8
                        if .run >= 0
                            .col$ = "{" + fixed$ (1 - 0.20 * .a, 3) + ", " + fixed$ (1 - 0.75 * .a, 3) + ", " + fixed$ (1 - 0.80 * .a, 3) + "}"
                        else
                            .col$ = "{" + fixed$ (1 - 0.85 * .a, 3) + ", " + fixed$ (1 - 0.60 * .a, 3) + ", " + fixed$ (1 - 0.25 * .a, 3) + "}"
                        endif
                        Paint rectangle: .col$, .from, (.c - 1) * .cw, .k - 0.5, .k + 0.5
                    endif
                    .run = .lv
                    .from = (.c - 1) * .cw
                endif
            endfor
        endif
    endfor
    Colour: "Black"
    Draw inner box
    @panel: .y1, .y2, 0, dur, 0.5, nB + 0.5
    @bandMarks
    Text top: "no", "##" + .title$ + "##  red = above, blue = below, full colour at " + fixed$ (.lim, 0) + " dB"
endproc
procedure bandMarks
    .step = max (1, round (nB / 4))
    .k = 1
    while .k <= nB
        .f = centre#[.k]
        if .f < 1000
            .s$ = fixed$ (.f, 0)
        else
            .s$ = fixed$ (.f / 1000, 1) + "k"
        endif
        One mark left: .k, "no", "yes", "no", .s$
        .k = .k + .step
    endwhile
endproc
procedure safe: .s$
    .s$ = replace$ (.s$, "\", "\bs", 0)
    .s$ = replace$ (.s$, "_", "\_ ", 0)
    .s$ = replace$ (.s$, "%", "\% ", 0)
    .s$ = replace$ (.s$, "#", "\# ", 0)
    .s$ = replace$ (.s$, "^", "\^ ", 0)
endproc
procedure niceStep: .span
    .raw = .span / 6
    .mag = 10 ^ floor (log10 (.raw))
    .r = .raw / .mag
    .step = .mag * (if .r < 1.5 then 1 else if .r < 3.5 then 2 else if .r < 7.5 then 5 else 10 fi fi fi)
endproc

if draw_visualization
    appendInfoLine: "Drawing..."
    Erase all
    Solid line
    Line width: 1
    hh = 0.92
    gap = 0.30
    yTop = 0.78
    nHeat = 3 + measured
    yTraj = yTop + nHeat * (hh + gap) + 0.02
    nTraj = min (3, nM)
    th = 0.48
    yBot = yTraj + nTraj * (th + 0.06) + 0.62
    bh = 1.20
    ySum = yBot + bh + 0.48
    pageHeight = ySum + 0.90

    # header
    @safe: origName$
    vizName$ = safe.s$
    Font size: 13
    Select inner viewport: 0.60, 7.70, 0.03, 0.52
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.70, "half", "##PCA Spectral Morphology##"
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.03, 0.52
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.16, "half", vizName$ + "  |  " + opName$ + " (" + presetName$ + ")  |  strength " + fixed$ (strength, 2)

    # common colour scale for source, target and achieved
    sT = 0
    for j from 1 to nM
        for i from 1 to nF
            sT = sT + stat#[i] * target##[j, i] ^ 2
        endfor
    endfor
    lim = max (3, round (2.2 * sqrt (max (totalVar, sT / sumStat) / nM)))

    heat## = zero## (nB, nF)
    tBand## = mul## (vec##, target##)
    for m from 1 to nE
        k = bandOf#[m]
        for i from 1 to nF
            heat##[k, i] = y##[m, i]
        endfor
    endfor
    @heat: yTop, yTop + hh, lim, "Source: deviation from the mean spectrum"
    for m from 1 to nE
        k = bandOf#[m]
        for i from 1 to nF
            heat##[k, i] = tBand##[m, i]
        endfor
    endfor
    yy = yTop + hh + gap
    @heat: yy, yy + hh, lim, "Target: transformed modes"
    heat## = gain##
    yy = yy + hh + gap
    gLim = max (3, round (max (peakUp, -peakDown)))
    @heat: yy, yy + hh, gLim, "Applied gain"
    if measured
        heat## = zero## (nB, nF)
        for m from 1 to nE
            k = bandOf#[m]
            for i from 1 to nF
                heat##[k, i] = y2##[m, i]
            endfor
        endfor
        yy = yy + hh + gap
        @heat: yy, yy + hh, lim, "Achieved: output re-analysed with the same bands"
    endif

    # trajectories
    col1$ = "{0.75, 0.25, 0.25}"
    col2$ = "{0.20, 0.50, 0.25}"
    col3$ = "{0.25, 0.35, 0.75}"
    for j from 1 to nTraj
        y1 = yTraj + (j - 1) * (th + 0.06)
        mx = 0.5
        for i from 1 to nF
            if mask#[i] > 0
                mx = max (mx, max (abs (p##[j, i]), abs (target##[j, i])))
            endif
        endfor
        mx = 1.1 * mx
        @panel: y1, y1 + th, 0, dur, -mx, mx
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, dur, -mx, mx
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, dur, 0
        for pass from 1 to 2
            if pass = 1
                Colour: "{0.55, 0.55, 0.55}"
                Line width: 1
            else
                Colour: col'j'$
                Line width: 1.5
            endif
            hop = max (1, floor (nF / 1500))
            i = 1 + hop
            while i <= nF
                i0 = i - hop
                t0 = max (0, tFirst + (i0 - 1) * dt)
                t1 = min (dur, tFirst + (i - 1) * dt)
                if mask#[i0] > 0 and mask#[i] > 0 and t1 > t0
                    if pass = 1
                        Draw line: t0, p##[j, i0], t1, p##[j, i]
                    else
                        Draw line: t0, target##[j, i0], t1, target##[j, i]
                    endif
                endif
                i = i + hop
            endwhile
        endfor
        Line width: 1
        Colour: "Black"
        Draw inner box
        @panel: y1, y1 + th, 0, dur, -mx, mx
        One mark left: 0, "no", "no", "no", "PC" + string$ (j)
        if j = 1
            Text top: "no", "##Mode trajectories (dB)##  grey = source, colour = target"
        endif
        if j = nTraj
            @niceStep: dur
            Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
            Text bottom: "yes", "Time (s)"
        endif
    endfor

    # bottom row: mean spectrum / explained variance / loadings
    lo = 0
    for m from 1 to nE
        lo = min (lo, mu#[bandOf#[m]])
    endfor
    hi = lo + 1
    for m from 1 to nE
        hi = max (hi, mu#[bandOf#[m]])
    endfor
    lo = lo - 3
    hi = hi + 3
    Font size: 6
    Select inner viewport: 0.60, 2.75, yBot, yBot + bh
    Axes: 0.5, nB + 0.5, lo, hi
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.5, nB + 0.5, lo, hi
    for m from 1 to nE
        k = bandOf#[m]
        Paint rectangle: "{0.45, 0.50, 0.62}", k - 0.4, k + 0.4, lo, mu#[k]
    endfor
    Draw inner box
    Select inner viewport: 0.60, 2.75, yBot, yBot + bh
    Axes: 0.5, nB + 0.5, lo, hi
    Marks left every: 1, 10, "yes", "yes", "no"
    Text top: "no", "##Mean spectral profile (dB)##"
    Text bottom: "no", "band (low to high)"

    Select inner viewport: 3.15, 5.05, yBot, yBot + bh
    Axes: 0.4, nShow + 0.6, 0, 105
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.4, nShow + 0.6, 0, 105
    cum = 0
    oldCum = 0
    for j from 1 to nShow
        share = if totalVar > 0 then 100 * lambda#[j] / totalVar else 0 fi
        cum = cum + share
        if rel#[j] >= 0.5
            Paint rectangle: "{0.30, 0.50, 0.70}", j - 0.35, j + 0.35, 0, share
        else
            Paint rectangle: "{0.78, 0.78, 0.78}", j - 0.35, j + 0.35, 0, share
        endif
        Colour: "{0.75, 0.45, 0.15}"
        if j > 1
            Draw line: j - 1, oldCum, j, cum
        endif
        Paint circle (mm): "{0.75, 0.45, 0.15}", j, cum, 0.5
        oldCum = cum
    endfor
    Colour: "Black"
    Draw inner box
    Select inner viewport: 3.15, 5.05, yBot, yBot + bh
    Axes: 0.4, nShow + 0.6, 0, 105
    Marks left every: 1, 50, "yes", "yes", "no"
    for j from 1 to nShow
        One mark bottom: j, "no", "no", "no", "PC" + string$ (j)
    endfor
    Text top: "no", "##Explained variance \% ## grey = unreliable"

    Select inner viewport: 5.45, 7.70, yBot, yBot + bh
    Axes: 0.5, nB + 0.5, -1, 1
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.5, nB + 0.5, -1, 1
    Colour: "{0.80, 0.80, 0.80}"
    Draw line: 0.5, 0, nB + 0.5, 0
    Line width: 1.5
    for j from 1 to nTraj
        Colour: col'j'$
        for m from 2 to nE
            Draw line: bandOf#[m - 1], vec##[m - 1, j], bandOf#[m], vec##[m, j]
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    Draw inner box
    Select inner viewport: 5.45, 7.70, yBot, yBot + bh
    Axes: 0.5, nB + 0.5, -1, 1
    Marks left every: 1, 1, "yes", "yes", "no"
    Text top: "no", "##Loadings##  PC1 red, PC2 green, PC3 blue"
    Text bottom: "no", "band (low to high)"

    # summary strip
    Font size: 6
    Select inner viewport: 0.60, 7.70, ySum, ySum + 0.78
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    s1$ = "##Found##  " + string$ (nReliable) + " reliable mode(s), effective rank " + fixed$ (effRank, 1) + "  |  variation " + fixed$ (sqrt (totalVar / nM), 2) + " dB RMS per band  |  " + string$ (nF - nActive) + " of " + string$ (nF) + " frames silent  |  " + string$ (nE) + " of " + string$ (nB) + " bands used"
    if bypass$ <> ""
        s2$ = "##Result##  exact copy of the source: " + bypass$
        s3$ = ""
    else
        s2$ = "##Applied##  gain " + fixed$ (peakDown, 1) + " to +" + fixed$ (peakUp, 1) + " dB  |  " + fixed$ (limitedPct, 1) + "\%  of cells bent by the limit  |  time scale " + fixed$ (scaleT * 1000, 0) + " ms  |  dry/wet " + fixed$ (dry_wet, 2)
        if measured
            s3$ = "##Achieved##  requested change " + fixed$ (chgRms, 2) + " dB RMS, distance from target " + fixed$ (errRms, 2) + " dB (filters alone " + fixed$ (fbRms, 2) + " dB)  |  peak " + fixed$ (finalPeak, 3)
        else
            s3$ = "##Achieved##  not measured (Measure\_ result is off)  |  peak " + fixed$ (finalPeak, 3)
        endif
    endif
    Text: 0.02, "left", 0.78, "half", s1$
    Text: 0.02, "left", 0.50, "half", s2$
    Text: 0.02, "left", 0.22, "half", s3$
    Colour: "Black"
    Draw inner box
    Select outer viewport: 0, 8, 0, pageHeight
    Font size: 10
endif

# ============================================================
# CLEANUP
# ============================================================
if bypass$ = "" and dry_wet > 0
    removeObject: corr
endif
removeObject: padded, levMat, relMat, totMat, xMat, gainMat, reqMat, maskMat
appendInfoLine: "Done: ", origName$, "_PCAMorph_", presetName$

selectObject: outS
if play_result
    Play
endif
selectObject: outS
