# ============================================================
# Praat AudioTools - Stochastic_Time_Folding.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.9 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Emergent spatial and spectral morphology through recursive temporal
#   relationships. A compositional environment: the composer sets the
#   temporal relationships, their evolution and the number of
#   transformations; the resulting morphology is found by listening.
#
#   Each iteration randomly takes one of two branches:
#     FOLD  every sample is averaged with a FUTURE sample (not yet
#           processed in this pass) and a PAST sample (already
#           processed in this pass, hence recursive).
#     AMP   the material is reshaped in amplitude (four modes).
#
#   In the interior of the sound one fold has the frequency response
#     H(w) = (1 + exp(j*w*F)) / (D - exp(-j*w*B))
#   (F, B = future and past distance in samples, D = divisor >= 3).
#   |H| never exceeds 1: prominent frequencies are those that lose the
#   least, not frequencies that are amplified.
#
#   In stereo, each channel can follow its own temporal relationships.
#   No panning, widening, reverb or decorrelation is applied: channels
#   differ only as far as their folding distances differ.
#
# Changelog v0.9:
#   - NEW preset Spatial Morphology: Default parameters, Hybrid distances,
#     Random per fold, Independent stereo and final peak normalization.
#     Mono sources become stereo with Output_format = From preset.
#   - All previous preset indices, form fields and DSP are unchanged.
#
# Changelog v0.8:
#   CORE UNCHANGED: Linked folding uses the v0.7 formula and random
#     sequence; output is sample-identical with equivalent settings.
#   FORM CHANGED (breaks runScript: calls written for v0.7): two new
#     menus, three new presets, one more Visualization option, and the
#     Edit_parameters window became two pages.
#   - NEW Output_format: Preserve input, or Stereo (a mono source is
#     copied to two identical channels before folding).
#   - NEW Stereo_folding: Linked (v0.7), Related (same schedule, the
#     distances of the channels differ by Stereo_divergence %),
#     Independent (own distance trajectory for the right channel, the
#     left one is that of Linked), Cross-channel (Related distances, and
#     each channel takes the share Cross_channel_coupling of its future
#     and past samples from the other channel, sample-synchronously).
#   - NEW presets Stereo Resonance, Divergent Resonance, Evolving Stereo
#     Resonance. Starting points for listening, not recommendations.
#   - CHANGED Micro Glitch: at most 7 actual folds with Random distances;
#     later FOLD decisions become AMP passes. Maximum_folds = 0 in
#     Edit_parameters restores v0.7.
#   - NEW stereo measurements in the Info window and a Stereo analysis
#     figure. One output gain for both channels; an imbalance is
#     reported, never corrected.
#   - CHANGED Spectral analysis of stereo sounds: mean energy of the
#     channels instead of a mono mix, which could hide components.
#
# Changelog v0.7:
#   CORE UNCHANGED: same fold equation, order of evaluation, boundary
#     weights and random-number sequence as v0.6. With Distance_evolution
#     = Random per fold and the v0.6 modes, output is sample-identical.
#   FORM CHANGED (breaks runScript: calls written for v0.6): Scale_peak
#     and Ensure_at_least_one_fold moved to Edit_parameters;
#     Draw_visualization became the Visualization menu.
#   - NEW preset Emergent Resonance: 20 folds, no AMP passes, absolute
#     distances 2-40 ms, Fixed distances, peak normalization at the end.
#     Fixed because, with a new distance per fold, what was left after
#     16-20 folds in all five recordings tested was a slow residue
#     below 30 Hz and at the file edges. Random remains available.
#   - NEW Processing_mode: Stochastic FOLD / AMP, or Fold only.
#   - NEW Distance_evolution: Random per fold (v0.6), Fixed across folds,
#     Gradual drift (bounded, correlated walk inside the same range).
#     Hybrid keeps one relative and one absolute distance, each fixed or
#     drifting on its own, used in alternation.
#   - NEW Level_mode "From preset" (default). CHANGED: Micro Glitch now
#     ends with Peak normalization; the other v0.6 presets keep Natural
#     decay. Normalization runs once, after all iterations.
#   - Raw level, normalization gain and final level reported separately,
#     with the energy share below 30 Hz and the time of the raw peak.
#   - NEW Keep_intermediate_stages: Sounds after 1, 2, 4, 8, 12 actual
#     folds and the raw final result, at true internal level.
#   - NEW Spectral analysis figure: absolute level, spectral shape,
#     measured against predicted response, distances, measurements.
#
# Changelog v0.6:
#   CORE UNCHANGED: wherever both neighbours exist, the recursive fold
#     is the v0.5 equation: (self + future + processed past) / divisor.
#   FORM CHANGED (breaks runScript: calls written for v0.5): detail
#     parameters moved to a second dialog (Edit_parameters), which
#     replaces the Custom preset. Debug_output is gone; the per-pass
#     report is always printed.
#   - FIX edges: v0.5 left samples without two neighbours untouched and
#     switched abruptly. Each neighbour now has an availability weight
#     with a 20 ms raised-cosine transition, and the divisor follows the
#     available weight. The whole file takes part in every fold.
#   - NEW Distance_mode: Relative (share of the file), Absolute (ms),
#     Hybrid (successive folds alternate between the two).
#     Relative distances are now entered as % of the file, not as
#     divisors; preset ranges and their distribution are the v0.5 ones.
#   - CHANGED Micro Glitch: absolute distances (2-40 ms) by default.
#     Its v0.5 range remains available with Distance_mode = Relative.
#   - NEW Ensure_at_least_one_fold (on by default). If chance produced
#     no fold, one randomly chosen iteration becomes a fold.
#   - NEW Amplitude_mode: Uniform (v0.5), Stochastic envelope, Local
#     energy, Fold-dependent. The last three vary in time, so their
#     order relative to the folds matters.
#   - NEW Level_mode: Natural decay (v0.5), RMS compensation (after each
#     fold, at most +12 dB per pass), Peak normalization (final).
#   - NEW Random_seed: 0 draws a new seed. The seed is always reported,
#     so any result can be reproduced.
#   - Distances are limited to half the file; an averaging divisor below
#     3 is raised to 3. Both are now reported.
#   - Figure: common amplitude scale, FOLD/AMP decisions, past/future
#     reach, RMS per iteration, number of folds actually performed.
#
# Changelog v0.5: Scale_peak became a ceiling; range canonicalization.
# Changelog v0.4: divisor clamped to >= 3 (DC gain <= 1); per-sample
#   random gain replaced by one gain per iteration.
# Changelog v0.2: modern syntax, bounds checking, visualization.
# ============================================================

form Stochastic Time Folding v0.9
    optionmenu Preset: 1
        option Default (balanced)
        option Gentle Folds
        option Aggressive Folds
        option Micro Glitch
        option Emergent Resonance
        option Stereo Resonance
        option Divergent Resonance
        option Evolving Stereo Resonance
        option Spatial Morphology
    optionmenu Processing_mode: 1
        option From preset
        option Stochastic FOLD / AMP
        option Fold only
    optionmenu Distance_mode: 1
        option From preset
        option Relative (share of file)
        option Absolute (ms)
        option Hybrid (alternating)
    optionmenu Distance_evolution: 1
        option From preset
        option Random per fold
        option Fixed across folds
        option Gradual drift
    optionmenu Output_format: 1
        option From preset
        option Preserve input
        option Stereo
    optionmenu Stereo_folding: 1
        option From preset
        option Linked
        option Related
        option Independent
        option Cross-channel (experimental)
    optionmenu Amplitude_mode: 1
        option Uniform
        option Stochastic envelope
        option Local energy
        option Fold-dependent
    optionmenu Level_mode: 1
        option From preset
        option Natural decay
        option RMS compensation
        option Peak normalization
    optionmenu Visualization: 1
        option Process
        option Spectral analysis
        option Stereo analysis
        option None
    integer Random_seed 0
    boolean Keep_intermediate_stages 0
    boolean Edit_parameters 0
    boolean Play_result 1
endform

# === Check Input ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object"
endif
original = selected("Sound")
original_name$ = selected$("Sound")
sampleRate = Get sampling frequency
duration = Get total duration
totalSamples = Get number of samples
inputChannels = Get number of channels
if totalSamples < 3
    exitScript: "Sound must contain at least 3 samples for time folding."
endif

# === Parameters ===
@applyPreset

# Second dialog. Keep Edit_parameters off for batch use: recent Praat
# versions end a script silently at a pause window without a GUI.
if edit_parameters
    repeat
        beginPause: "Time Folding (from " + presetName$ + ") - 1 of 2: folds and distances"
            natural: "Fold_iterations", string$(fold_iterations)
            integer: "Maximum_folds", string$(maximum_folds)
            boolean: "Ensure_at_least_one_fold", ensure_at_least_one_fold
            positive: "Shortest_distance_percent", fixed$(shortest_distance_percent, 4)
            positive: "Longest_distance_percent", fixed$(longest_distance_percent, 4)
            positive: "Shortest_distance_ms", string$(shortest_distance_ms)
            positive: "Longest_distance_ms", string$(longest_distance_ms)
            positive: "Fold_average_divisor", string$(fold_average_divisor)
            positive: "Fold_backward_divisor", string$(fold_backward_divisor)
        clicked = endPause: "Cancel", "Standards", "Next", 3, 1
        if clicked = 2
            @applyPreset
        endif
    until clicked <> 2
    repeat
        beginPause: "Time Folding (from " + presetName$ + ") - 2 of 2: stereo, chance and level"
            real: "Stereo_divergence_percent", string$(stereo_divergence_percent)
            real: "Final_divergence_percent", string$(final_divergence_percent)
            real: "Cross_channel_coupling", string$(cross_channel_coupling)
            positive: "Initial_threshold", string$(initial_threshold)
            positive: "Threshold_step_min", string$(threshold_step_min)
            positive: "Threshold_step_max", string$(threshold_step_max)
            positive: "Threshold_limit_min", string$(threshold_limit_min)
            positive: "Threshold_limit_max", string$(threshold_limit_max)
            positive: "Amplitude_min", string$(amplitude_min)
            positive: "Amplitude_max", string$(amplitude_max)
            positive: "Scale_peak", string$(scale_peak)
        clicked = endPause: "Cancel", "Standards", "OK", 3, 1
        if clicked = 2
            @applySecondPage
        endif
    until clicked <> 2
    presetName$ = "Custom"
endif

if distance_mode = 1
    distMode = presetDistMode
else
    distMode = distance_mode - 1
endif
distMode$ = "Relative"
if distMode = 2
    distMode$ = "Absolute"
elsif distMode = 3
    distMode$ = "Hybrid"
endif
ampMode$ = amplitude_mode$

# 1 Natural decay, 2 RMS compensation, 3 Peak normalization
levelMode = presetLevelMode
if level_mode > 1
    levelMode = level_mode - 1
endif
levelMode$ = "Natural decay"
if levelMode = 2
    levelMode$ = "RMS compensation"
elsif levelMode = 3
    levelMode$ = "Peak normalization"
endif

foldOnly = presetFoldOnly
if processing_mode > 1
    foldOnly = processing_mode - 2
endif
if foldOnly
    ampMode$ = "none (Fold only)"
endif

# 1 Random per fold, 2 Fixed across folds, 3 Gradual drift
evolution = presetEvolution
if distance_evolution > 1
    evolution = distance_evolution - 1
endif
evolution$ = "Random per fold"
if evolution = 2
    evolution$ = "Fixed"
elsif evolution = 3
    evolution$ = "Gradual drift"
endif

# 1 Linked, 2 Related, 3 Independent, 4 Cross-channel
stereoMode = presetStereoMode
if stereo_folding > 1
    stereoMode = stereo_folding - 1
endif
toStereo = 0
if inputChannels = 1
    toStereo = (output_format = 3) or (output_format = 1 and stereoMode > 1)
endif
outputChannels = inputChannels + toStereo
stereoNote$ = ""
if stereoMode > 1 and outputChannels <> 2
    stereoNote$ = "this Stereo_folding needs two output channels; Linked was used."
    stereoMode = 1
endif
stereoMode$ = "Linked"
if stereoMode = 2
    stereoMode$ = "Related"
elsif stereoMode = 3
    stereoMode$ = "Independent"
elsif stereoMode = 4
    stereoMode$ = "Cross-channel"
endif
divergenceStart = max(-100, min(100, stereo_divergence_percent))
divergenceEnd = max(-100, min(100, final_divergence_percent))
if evolution = 2 and divergenceEnd <> divergenceStart
    divergenceEnd = divergenceStart
    if stereoMode = 2 or stereoMode = 4
        stereoNote$ = "Fixed distances keep Stereo_divergence; Final_divergence was ignored."
    endif
endif
coupling = max(0, min(1, cross_channel_coupling))

# Fold limit: in Fold only it would leave iterations without a task, and
# the preset limit concerns Random distances only.
foldLimit = max(0, maximum_folds)
if foldOnly or (evolution <> 1 and edit_parameters = 0)
    foldLimit = 0
endif

# === Canonicalization ===
stepLow = min(threshold_step_min, threshold_step_max)
stepHigh = max(threshold_step_min, threshold_step_max)
limitLow = min(1, min(threshold_limit_min, threshold_limit_max))
limitHigh = min(1, max(threshold_limit_min, threshold_limit_max))
# Drawing 1/share uniformly keeps the v0.5 distribution
divisorLow = 100 / max(shortest_distance_percent, longest_distance_percent)
divisorHigh = 100 / min(shortest_distance_percent, longest_distance_percent)
msLow = min(shortest_distance_ms, longest_distance_ms)
msHigh = max(shortest_distance_ms, longest_distance_ms)
ampLow = min(amplitude_min, amplitude_max)
ampHigh = max(amplitude_min, amplitude_max)
avgDiv = max(3, fold_average_divisor)
maxDistance = max(1, floor(totalSamples / 2))
fadeSamples = max(1, min(round(0.020 * sampleRate), floor(totalSamples / 8)))

# === Seed ===
seedUsed = random_seed
if seedUsed = 0
    seedUsed = randomInteger(1, 999999)
endif
random_initializeWithSeedUnsafelyButPredictably (seedUsed)

# === Plan all random decisions ===
thresholds# = zero#(fold_iterations)
masks# = zero#(fold_iterations)
isFold# = zero#(fold_iterations)
forward# = zero#(fold_iterations)
backward# = zero#(fold_iterations)
forwardR# = zero#(fold_iterations)
backwardR# = zero#(fold_iterations)
gains# = zero#(fold_iterations)
rmsDb# = zero#(fold_iterations)

threshold = max(limitLow, min(limitHigh, initial_threshold))
foldCount = 0
for i from 1 to fold_iterations
    if i > 1
        change = randomUniform(stepLow, stepHigh)
        if randomUniform(0, 1) <= 0.5
            change = -change
        endif
        threshold = max(limitLow, min(limitHigh, threshold + change))
    endif
    thresholds#[i] = threshold
    masks#[i] = randomUniform(0, 1)
    gains#[i] = randomUniform(ampLow, ampHigh)
    if masks#[i] < threshold or foldOnly
        isFold#[i] = 1
        foldCount = foldCount + 1
    endif
endfor

limitedFolds = 0
if foldLimit > 0 and foldCount > foldLimit
    k = 0
    for i from 1 to fold_iterations
        if isFold#[i]
            k = k + 1
            if k > foldLimit
                isFold#[i] = 0
                limitedFolds = limitedFolds + 1
            endif
        endif
    endfor
    foldCount = foldLimit
endif

forcedFold = 0
if foldCount = 0 and ensure_at_least_one_fold
    forcedFold = randomInteger(1, fold_iterations)
    isFold#[forcedFold] = 1
    foldCount = 1
endif

# Distances. "value" is a divisor of the file length (relative) or a
# duration in ms (absolute). Hybrid alternates over the folds actually
# performed, with a random start. Every iteration draws a value, also
# when Fixed or Gradual drift then ignores it, so that one seed gives
# the same decisions and gains under each Distance_evolution.
kindStart = randomInteger(0, 1)
useRel# = zero#(fold_iterations)
values# = zero#(fold_iterations)
@planValues
valuesR# = values#
if stereoMode = 3
    # Drawn after everything the left channel uses, so that the left
    # channel is the same as in Linked with the same seed.
    keepLeft# = values#
    @planValues
    valuesR# = values#
    values# = keepLeft#
endif

# Related and Cross-channel: the channels lie half the divergence below
# (left) and above (right) the common distance.
cappedCount = 0
foldIndex = 0
divergences# = zero#(fold_iterations)
for i from 1 to fold_iterations
    if isFold#[i]
        foldIndex = foldIndex + 1
    endif
    divergence = 0
    if stereoMode = 2 or stereoMode = 4
        divergence = divergenceStart
        if foldCount > 1 and foldIndex > 1
            divergence = divergenceStart + (divergenceEnd - divergenceStart) * (foldIndex - 1) / (foldCount - 1)
        endif
    endif
    @toSamples: values#[i], useRel#[i], 1 - divergence / 200, isFold#[i]
    forward#[i] = toSamples.fwd
    backward#[i] = toSamples.back
    @toSamples: valuesR#[i], useRel#[i], 1 + divergence / 200, isFold#[i] and stereoMode > 1
    forwardR#[i] = toSamples.fwd
    backwardR#[i] = toSamples.back
    divergences#[i] = divergence
endfor

# === Info ===
writeInfoLine: "=== Stochastic Time Folding v0.9 ==="
appendInfoLine: "Source: ", original_name$, " (", fixed$(duration, 2), " s)"
appendInfoLine: "Preset: ", presetName$, "   Seed: ", seedUsed
appendInfoLine: "Distance: ", distMode$, ", ", evolution$, "   Amplitude: ", ampMode$, "   Level: ", levelMode$
if outputChannels = 2
    appendInfo: "Stereo folding: ", stereoMode$
    if stereoMode = 2 or stereoMode = 4
        appendInfo: ", divergence ", divergenceStart, "%"
        if divergenceEnd <> divergenceStart
            appendInfo: " to ", divergenceEnd, "%"
        endif
    endif
    if stereoMode = 4
        appendInfo: ", coupling ", coupling
    endif
    if toStereo
        appendInfo: "   (mono source copied to two channels)"
    endif
    appendInfoLine: ""
endif
if stereoNote$ <> ""
    appendInfoLine: "NOTE: ", stereoNote$
endif
if limitedFolds > 0
    appendInfoLine: "NOTE: Maximum_folds = ", foldLimit, "; ", limitedFolds, " later FOLD decision(s) became AMP passes."
endif
if fold_average_divisor < 3
    appendInfoLine: "NOTE: averaging divisor ", fold_average_divisor, " raised to 3 (below 3 the recursion gains level)."
endif
if cappedCount > 0
    appendInfoLine: "NOTE: ", cappedCount, " fold distance(s) limited to half the file."
endif
if distMode = 3 and evolution = 2
    appendInfoLine: "NOTE: Hybrid + Fixed keeps one relative and one absolute distance, used in alternation."
endif
if forcedFold > 0
    appendInfoLine: "NOTE: chance produced no fold; iteration ", forcedFold, " was turned into one."
elsif foldCount = 0
    appendInfoLine: "NOTE: no fold occurred; only amplitude passes were applied."
endif
appendInfoLine: ""

# === Processing ===
# The fold of one channel, as text because it is also applied to single
# channels with Formula (part). See procedure foldChannels.
wf$ = "(0.5 - 0.5 * cos(pi * max(0, min(1, (ncol + 1 - col - f) / (fadeSamples + 1)))))"
wb$ = "(0.5 - 0.5 * cos(pi * max(0, min(1, (col - b) / (fadeSamples + 1)))))"
fold$ = "if col + f + fadeSamples <= ncol and col - b > fadeSamples"
... + " then (self + self[col + f] + self[col - b]) / avgDiv"
... + " else (self + " + wf$ + " * self[min(ncol, col + f)] + " + wb$ + " * self[max(1, col - b)])"
... + " / (avgDiv / 3 * (2 - 0.5 * cos(pi * max(0, min(1, (ncol + 1 - col - f) / (fadeSamples + 1))))"
... + " - 0.5 * cos(pi * max(0, min(1, (col - b) / (fadeSamples + 1)))))) fi"

selectObject: original
Copy: original_name$ + "_folded_" + presetName$
result = selected("Sound")
if toStereo
    mono = result
    result = Convert to stereo
    Rename: original_name$ + "_folded_" + presetName$
    removeObject: mono
endif
selectObject: result
rmsInput = Get root-mean-square: 0, 0
rmsBefore = rmsInput
lastDistance = 0

# Checkpoints: after 1, 2, 4, 8, 12 actual folds (and the raw end result)
spectral = (visualization = 2)
# Sum of all uniform gains, for the predicted curve of the figure
scalarDb = 0
stageCount = 0
stageFolds# = zero#(7)
stageLtas# = zero#(7)
stageRms# = zero#(7)
keptCount = 0
kept# = zero#(7)
foldsDone = 0
stereoFigure = (visualization = 3 and outputChannels = 2)
if visualization = 3 and outputChannels <> 2
    appendInfoLine: "NOTE: Stereo analysis needs a two-channel result; no figure was drawn."
endif
if stereoFigure
    bandHz = max(20, 4 / duration)
    source = Copy: "source"
    corrTrack# = zero#(foldCount + 1)
    sideTrack# = zero#(foldCount + 1)
    ildTrack# = zero#(foldCount + 1)
    @trackStereo
    selectObject: result
endif
if spectral
    bandHz = max(20, 4 / duration)
    @takeLtas: original
    originalLtas = takeLtas.id
endif

for i from 1 to fold_iterations
    fwd = forward#[i]
    back = backward#[i]
    gain = gains#[i]
    compensation = 1
    selectObject: result
    if isFold#[i]
        if stereoMode = 1
            @foldChannels: fwd, back, 1, 99999
        elsif stereoMode < 4
            @foldChannels: fwd, back, 1, 1
            @foldChannels: forwardR#[i], backwardR#[i], 2, 2
        else
            @foldCrossed: fwd, back, forwardR#[i], backwardR#[i]
        endif
        selectObject: result
        # Middle of the two channels for Related; left one for Independent
        lastDistance = fwd
        if stereoMode = 2 or stereoMode = 4
            lastDistance = round((fwd + forwardR#[i]) / 2)
        endif
        if levelMode = 2
            rmsNow = Get root-mean-square: 0, 0
            if rmsNow > 0
                compensation = min(4, rmsBefore / rmsNow)
                Formula: ~ self * compensation
                scalarDb = scalarDb + 20 * log10(compensation)
            endif
        endif
        what$ = "FOLD  past " + fixed$(back / sampleRate * 1000, 1) + " ms, future " + fixed$(fwd / sampleRate * 1000, 1) + " ms"
        if stereoMode > 1
            fwdR = forwardR#[i]
            backR = backwardR#[i]
            what$ = "FOLD  L past " + string$(back) + ", future " + string$(fwd) + "  |  R past " + string$(backR) + ", future " + string$(fwdR) + " samples  (R/L " + fixed$(100 * (backR / back - 1), 2) + "%, " + fixed$(100 * (fwdR / fwd - 1), 2) + "%)"
        endif
        if levelMode = 2
            what$ = what$ + ", compensated x" + fixed$(compensation, 2)
        endif
    else
        @amplitudePass
        what$ = "AMP   " + ampDetail$
    endif

    selectObject: result
    rmsAfter = Get root-mean-square: 0, 0
    peakAfter = Get absolute extremum: 0, 0, "None"
    if rmsInput > 0 and rmsAfter > 0
        rmsDb#[i] = 20 * log10(rmsAfter / rmsInput)
    endif
    rmsBefore = rmsAfter
    appendInfoLine: i, ". ", what$
    appendInfoLine: "     threshold ", fixed$(thresholds#[i], 2), ", draw ", fixed$(masks#[i], 2), "  |  RMS ", fixed$(rmsDb#[i], 1), " dB re input, peak ", fixed$(peakAfter, 6)

    if isFold#[i]
        foldsDone = foldsDone + 1
        if stereoFigure
            @trackStereo
            selectObject: result
        endif
        if (foldsDone = 1 or foldsDone = 2 or foldsDone = 4 or foldsDone = 8 or foldsDone = 12) and i < fold_iterations
            @checkpoint: "_raw"
        endif
    endif
endfor
@checkpoint: "_rawFinal"
random_initializeSafelyAndUnpredictably ()

# === Output Level (once, after all iterations) ===
selectObject: result
rawPeak = Get absolute extremum: 0, 0, "None"
rawRms = Get root-mean-square: 0, 0
rawMean = Get mean: 0, 0, 0
rawPeakTime = 0
if rawPeak > 0
    maxValue = Get maximum: 0, 0, "None"
    if maxValue >= rawPeak
        rawPeakTime = Get time of maximum: 0, 0, "None"
    else
        rawPeakTime = Get time of minimum: 0, 0, "None"
    endif
    startTime = Get start time
    rawPeakTime = rawPeakTime - startTime
endif
outputGain = 1
levelNote$ = "peak below ceiling, level untouched"
if rawPeak < 1e-200
    levelNote$ = "digital silence, level untouched"
elsif rawPeak > scale_peak or levelMode = 3
    outputGain = scale_peak / rawPeak
    Formula: ~ self * outputGain
    levelNote$ = "gain " + fixed$(20 * log10(outputGain), 1) + " dB to peak " + fixed$(scale_peak, 2)
endif
finalPeak = Get absolute extremum: 0, 0, "None"
rmsFinal = Get root-mean-square: 0, 0
rawDb = 0
finalDb = 0
if rmsInput > 0 and rawRms > 0
    rawDb = 20 * log10(rawRms / rmsInput)
    finalDb = 20 * log10(rmsFinal / rmsInput)
endif
# Share of raw energy below 30 Hz (every fold passes 0 Hz unchanged).
# Measured on the final sound; one common gain does not change it.
lowShare = 0
outputGainNow = outputGain
if outputChannels = 2
    @stereoStats: result
    if stereoStats.allL + stereoStats.allR > 0
        lowShare = 100 * (stereoStats.lowL + stereoStats.lowR) / (stereoStats.allL + stereoStats.allR)
    endif
elsif rawRms > 0
    selectObject: result
    mono = Convert to mono
    spectrum = To Spectrum: "yes"
    allEnergy = Get band energy: 0, 0
    if allEnergy > 0
        lowEnergy = Get band energy: 0, 30
        lowShare = 100 * lowEnergy / allEnergy
    endif
    removeObject: mono, spectrum
endif

if visualization = 1
    @drawFigure
elsif spectral
    @drawSpectra
elsif stereoFigure
    @drawStereo
    removeObject: source
endif

# === Final Info ===
selectObject: result
appendInfoLine: ""
appendInfoLine: "Folds performed: ", foldCount, " of ", fold_iterations, " iterations"
appendInfoLine: "Raw output:    peak ", rawPeak, "   RMS ", rawRms, "   (", fixed$(rawDb, 1), " dB re input)"
appendInfoLine: "Output gain:   x", fixed$(outputGain, 3), "   (", fixed$(20 * log10(outputGain), 1), " dB)   ", levelNote$
appendInfoLine: "Final output:  peak ", fixed$(finalPeak, 4), "   RMS ", fixed$(rmsFinal, 5), "   (", fixed$(finalDb, 1), " dB re input)"
appendInfoLine: "Raw peak at ", fixed$(rawPeakTime, 3), " s; ", fixed$(lowShare, 1), "% of the raw energy lies below 30 Hz"
if outputChannels = 2
    appendInfoLine: "Stereo (raw):  L ", stereoStats.rmsL$, " dB, R ", stereoStats.rmsR$, " dB re input;  L-R level difference ", stereoStats.ild$, " dB"
    appendInfoLine: "               energy below 30 Hz: L ", stereoStats.lowShareL$, "%, R ", stereoStats.lowShareR$, "%"
    appendInfoLine: "   above 30 Hz: correlation ", stereoStats.corr$, ", Side/Mid ", stereoStats.sideMid$, " dB, mono sum ", stereoStats.monoSum$, " dB re stereo"
    if abs(stereoStats.ild) > 3
        appendInfoLine: "NOTE: the channels differ by more than 3 dB. Not corrected."
    endif
endif
if outputGain > 100
    appendInfoLine: "NOTE: large normalization gain. Expected after many folds; it does not change spectral shape."
endif
if lowShare > 50
    appendInfoLine: "NOTE: most of the output is a slow residue below 30 Hz; the spectral structure lies under it."
    appendInfoLine: "      Fewer folds, or Fixed distances, keep the structure on top. Compare the intermediate stages."
endif
if rawDb < -18 and levelMode = 1
    appendInfoLine: "NOTE: strong natural decay. Peak normalization restores output level after the process."
endif
if amplitude_mode = 1 and foldOnly = 0 and rawPeak > 0 and outputGain <> 1
    appendInfoLine: "NOTE: the output gain cancels the Uniform amplitude gains."
endif
if keep_intermediate_stages
    appendInfoLine: "Intermediate stages kept at internal level: ", keptCount
endif
appendInfoLine: "Created: ", selected$("Sound"), "   (seed ", seedUsed, ")"

if play_result
    Play
endif

###############################################################################
# PROCEDURES
###############################################################################

# Distances of one channel in values#, kinds in useRel# (see above).
procedure planValues
    useRelative = kindStart
    for i from 1 to fold_iterations
        if distMode = 1
            useRelative = 1
        elsif distMode = 2
            useRelative = 0
        endif
        useRel#[i] = useRelative
        if useRelative
            values#[i] = randomUniform(divisorLow, divisorHigh)
        else
            values#[i] = randomUniform(msLow, msHigh)
        endif
        if isFold#[i]
            useRelative = 1 - useRelative
        endif
    endfor

    if evolution > 1
        for kind from 0 to 1
            if kind
                low = divisorLow
                high = divisorHigh
            else
                low = msLow
                high = msHigh
            endif
            # Start from the first value drawn for a performed fold of this kind
            started = 0
            for i from 1 to fold_iterations
                if isFold#[i] and useRel#[i] = kind and started = 0
                    started = 1
                    position = 0
                    if high > low
                        position = (values#[i] - low) / (high - low)
                    endif
                    firstValue = values#[i]
                    direction = 1
                    if evolution = 3 and randomInteger(0, 1) = 0
                        direction = -1
                    endif
                elsif isFold#[i] and useRel#[i] = kind
                    if evolution = 3
                        # 0.1-0.4% of the range per fold, same direction, turning at
                        # the limits. Larger steps (0.5% and up) behaved like
                        # Random in the v0.7 measurements.
                        position = position + direction * randomUniform(0.001, 0.004)
                        if position > 1
                            position = 2 - position
                            direction = -1
                        elsif position < 0
                            position = -position
                            direction = 1
                        endif
                        values#[i] = low + position * (high - low)
                    else
                        values#[i] = firstValue
                    endif
                endif
            endfor
        endfor
    endif
endproc

procedure toSamples: .value, .relative, .factor, .counts
    if .relative
        .fwd = round(totalSamples / .value * .factor)
    else
        .fwd = round(.value / 1000 * sampleRate * .factor)
    endif
    if .fwd > maxDistance
        .fwd = maxDistance
        if .counts
            cappedCount = cappedCount + 1
        endif
    endif
    .fwd = max(1, .fwd)
    .back = max(1, min(totalSamples - 1, round(.fwd / fold_backward_divisor)))
endproc

procedure applySecondPage
    # Standards on page 2 leaves page 1 as entered
    keep1 = fold_iterations
    keep2 = maximum_folds
    keep3 = ensure_at_least_one_fold
    keep4 = shortest_distance_percent
    keep5 = longest_distance_percent
    keep6 = shortest_distance_ms
    keep7 = longest_distance_ms
    keep8 = fold_average_divisor
    keep9 = fold_backward_divisor
    @applyPreset
    fold_iterations = keep1
    maximum_folds = keep2
    ensure_at_least_one_fold = keep3
    shortest_distance_percent = keep4
    longest_distance_percent = keep5
    shortest_distance_ms = keep6
    longest_distance_ms = keep7
    fold_average_divisor = keep8
    fold_backward_divisor = keep9
endproc

procedure applyPreset
    fold_iterations = 6
    initial_threshold = 0.5
    threshold_step_min = 0.2
    threshold_step_max = 0.2
    threshold_limit_min = 0.1
    threshold_limit_max = 0.9
    shortest_distance_percent = 100 / 12
    longest_distance_percent = 100 / 3
    shortest_distance_ms = 30
    longest_distance_ms = 400
    amplitude_min = 0.7
    amplitude_max = 1.2
    fold_average_divisor = 3
    fold_backward_divisor = 2
    presetDistMode = 1
    presetLevelMode = 1
    presetFoldOnly = 0
    presetEvolution = 1
    presetStereoMode = 1
    maximum_folds = 0
    stereo_divergence_percent = 1
    final_divergence_percent = 1
    cross_channel_coupling = 0.25
    scale_peak = 0.96
    ensure_at_least_one_fold = 1
    presetName$ = "Default"
    if preset = 2
        presetName$ = "Gentle"
        fold_iterations = 4
        initial_threshold = 0.4
        threshold_step_min = 0.10
        threshold_step_max = 0.15
        threshold_limit_min = 0.15
        threshold_limit_max = 0.85
        shortest_distance_percent = 100 / 15
        longest_distance_percent = 100 / 5
        shortest_distance_ms = 10
        longest_distance_ms = 80
        amplitude_min = 0.9
        amplitude_max = 1.1
    elsif preset = 3
        presetName$ = "Aggressive"
        fold_iterations = 9
        initial_threshold = 0.6
        threshold_step_min = 0.25
        threshold_step_max = 0.35
        threshold_limit_min = 0.05
        threshold_limit_max = 0.95
        shortest_distance_percent = 100 / 10
        longest_distance_percent = 100 / 2
        shortest_distance_ms = 40
        longest_distance_ms = 900
        amplitude_min = 0.5
        amplitude_max = 1.5
    elsif preset = 4
        presetName$ = "MicroGlitch"
        fold_iterations = 12
        initial_threshold = 0.55
        threshold_step_min = 0.15
        threshold_step_max = 0.25
        threshold_limit_min = 0.10
        threshold_limit_max = 0.90
        shortest_distance_percent = 100 / 6
        longest_distance_percent = 100 / 2
        shortest_distance_ms = 2
        longest_distance_ms = 40
        amplitude_min = 0.6
        amplitude_max = 1.4
        fold_backward_divisor = 3
        presetDistMode = 2
        presetLevelMode = 3
        maximum_folds = 7
    elsif preset = 9
        presetName$ = "SpatialMorphology"
        presetDistMode = 3
        presetLevelMode = 3
        presetStereoMode = 3
    elsif preset >= 5
        presetName$ = "EmergentResonance"
        fold_iterations = 20
        shortest_distance_ms = 2
        longest_distance_ms = 40
        fold_backward_divisor = 3
        presetDistMode = 2
        presetLevelMode = 3
        presetFoldOnly = 1
        presetEvolution = 2
        if preset = 6
            presetName$ = "StereoResonance"
            presetStereoMode = 2
            stereo_divergence_percent = 0.5
            final_divergence_percent = 0.5
        elsif preset = 7
            presetName$ = "DivergentResonance"
            presetStereoMode = 3
        elsif preset = 8
            presetName$ = "EvolvingStereoResonance"
            presetStereoMode = 2
            presetEvolution = 3
            fold_iterations = 12
            stereo_divergence_percent = 0.5
            final_divergence_percent = 2
        endif
    endif
endproc

# Keeps a copy at internal level and / or its long-term spectrum.
procedure checkpoint: .suffix$
    selectObject: result
    if keep_intermediate_stages
        .tag$ = string$(foldsDone)
        if foldsDone < 10
            .tag$ = "0" + .tag$
        endif
        keptCount = keptCount + 1
        kept#[keptCount] = Copy: original_name$ + "_" + presetName$ + "_fold" + .tag$ + .suffix$
    endif
    if spectral
        stageCount = stageCount + 1
        stageFolds#[stageCount] = foldsDone
        selectObject: result
        stageRms#[stageCount] = Get root-mean-square: 0, 0
        @takeLtas: result
        stageLtas#[stageCount] = takeLtas.id
    endif
    selectObject: result
endproc

# One recursive fold of the channels .c1 to .c2 of the result.
# LOAD-BEARING RECURSION: Praat evaluates a Sound Formula left to right,
# so self[col - back] is already folded in this pass while
# self[col + fwd] is not. Do not replace this with a snapshot.
# First line: both neighbours fully available (the v0.5 equation).
# Below: each neighbour fades by its availability weight, 0..1 (the
# .5-.5*cos() terms), and the divisor follows the weights.
procedure foldChannels: f, b, .c1, .c2
    selectObject: result
    if .c2 = 99999
        Formula: fold$
    else
        Formula (part): 0, 0, .c1, .c2, fold$
    endif
endproc

# Cross-channel fold, sample-synchronous. The channels are interleaved
# (L1 R1 L2 R2 ...) so that one left-to-right pass advances both in time
# together: the past sample of EITHER channel is already folded, the
# future sample of either is not. No snapshot, no preferred channel.
# With coupling 0 this equals the Related fold.
procedure foldCrossed: fL, bL, fR, bR
    crossed = Create Sound from formula: "crossed", 1, 0, 2 * totalSamples / sampleRate, sampleRate,
        ... "object[result, 1 + (col - 1) mod 2, (col + 1) div 2]"
    n = totalSamples
    @crossTerms
    Formula: crossTerms.formula$
    selectObject: result
    Formula: "object[crossed, 1, 2 * col - 2 + row]"
    removeObject: crossed
endproc

# One branch per channel; in each, first the interior, then the edges.
procedure crossTerms
    @crossBranch: "fL", "bL", "1"
    .left$ = crossBranch.formula$
    @crossBranch: "fR", "bR", "0"
    .formula$ = "if col mod 2 then " + .left$ + " else " + crossBranch.formula$ + " fi"
endproc

# .odd$ = "1" for left (odd columns; the other channel is one column to
# the right), "0" for right (one column to the left).
procedure crossBranch: .f$, .b$, .odd$
    .o$ = "+ 1"
    .last$ = "(2 * n - 1)"
    .first$ = "1"
    if .odd$ = "0"
        .o$ = "- 1"
        .last$ = "(2 * n)"
        .first$ = "2"
    endif
    .t$ = "(col + " + .odd$ + ") / 2"
    .wf$ = "(0.5 - 0.5 * cos(pi * max(0, min(1, (n + 1 - " + .t$ + " - " + .f$ + ") / (fadeSamples + 1)))))"
    .wb$ = "(0.5 - 0.5 * cos(pi * max(0, min(1, (" + .t$ + " - " + .b$ + ") / (fadeSamples + 1)))))"
    .cf$ = "min(" + .last$ + ", col + 2 * " + .f$ + ")"
    .cb$ = "max(" + .first$ + ", col - 2 * " + .b$ + ")"
    .formula$ = "(if col + " + .odd$ + " + 2 * (" + .f$ + " + fadeSamples) <= 2 * n and col + " + .odd$ + " - 2 * " + .b$ + " > 2 * fadeSamples then"
    ... + " (self + (1 - coupling) * (self[col + 2 * " + .f$ + "] + self[col - 2 * " + .b$ + "])"
    ... + " + coupling * (self[col + 2 * " + .f$ + " " + .o$ + "] + self[col - 2 * " + .b$ + " " + .o$ + "])) / avgDiv"
    ... + " else (self + " + .wf$ + " * ((1 - coupling) * self[" + .cf$ + "] + coupling * self[" + .cf$ + " " + .o$ + "])"
    ... + " + " + .wb$ + " * ((1 - coupling) * self[" + .cb$ + "] + coupling * self[" + .cb$ + " " + .o$ + "]))"
    ... + " / (avgDiv / 3 * (1 + " + .wf$ + " + " + .wb$ + ")) fi)"
endproc

# Same estimator for every spectrum: bands of bandHz, mean energy over
# the channels. The ends of the analysed copy are tapered (5% each, at
# most 250 ms) so that a step at the file edge does not mask weak
# components.
procedure takeLtas: .sound
    selectObject: .sound
    .channels = Get number of channels
    @ltasOfChannel: .sound, 1
    .id = ltasOfChannel.id
    if .channels > 1
        Formula: ~ 10 ^ (self / 10)
        for .c from 2 to .channels
            @ltasOfChannel: .sound, .c
            other = ltasOfChannel.id
            selectObject: .id
            Formula: ~ self + 10 ^ (object[other, col] / 10)
            removeObject: other
        endfor
        selectObject: .id
        Formula: "10 * log10(max(1e-300, self / takeLtas.channels))"
    endif
    selectObject: .id
endproc

procedure ltasOfChannel: .sound, .channel
    selectObject: .sound
    .part = Extract one channel: .channel
    taper = max(1, min(round(0.25 * sampleRate), floor(totalSamples / 20)))
    Formula: ~ self * (0.5 - 0.5 * cos(pi * min(1, min(col, ncol + 1 - col) / (taper + 1))))
    .id = To Ltas: bandHz
    removeObject: .part
endproc

# Energies of left, right, mid (L+R)/2 and side (L-R)/2, below and above
# 30 Hz. For these, L*R energy = mid - side, which gives the correlation.
procedure stereoStats: .sound
    for .k from 1 to 4
        selectObject: .sound
        .part = Extract one channel: 1
        if .k = 2
            Formula: "object[stereoStats.sound, 2, col]"
        elsif .k = 3
            Formula: "(self + object[stereoStats.sound, 2, col]) / 2"
        elsif .k = 4
            Formula: "(self - object[stereoStats.sound, 2, col]) / 2"
        endif
        .spectrum = To Spectrum: "yes"
        .low[.k] = Get band energy: 0, 30
        .all[.k] = Get band energy: 0, 0
        .high[.k] = max(0, .all[.k] - .low[.k])
        removeObject: .part, .spectrum
    endfor
    .lowL = .low[1]
    .lowR = .low[2]
    .allL = .all[1]
    .allR = .all[2]
    .corr = 0
    .corr$ = "undefined"
    if .high[1] > 0 and .high[2] > 0
        .corr = max(-1, min(1, (.high[3] - .high[4]) / sqrt(.high[1] * .high[2])))
        .corr$ = fixed$(.corr, 3)
    endif
    @ratioDb: .all[1], .all[2]
    .ild = ratioDb.db
    .ild$ = fixed$(ratioDb.db, 1)
    @ratioDb: .high[4], .high[3]
    .sideMid = ratioDb.db
    .sideMid$ = fixed$(ratioDb.db, 1)
    @ratioDb: .high[3], (.high[1] + .high[2]) / 2
    .monoSum$ = fixed$(ratioDb.db, 1)
    .energyIn = rmsInput ^ 2 * duration * outputGainNow ^ 2
    @ratioDb: .all[1], .energyIn
    .rmsL$ = fixed$(ratioDb.db, 1)
    @ratioDb: .all[2], .energyIn
    .rmsR$ = fixed$(ratioDb.db, 1)
    @ratioDb: .low[1], .all[1]
    .lowShareL$ = fixed$(100 * 10 ^ (ratioDb.db / 10), 1)
    @ratioDb: .low[2], .all[2]
    .lowShareR$ = fixed$(100 * 10 ^ (ratioDb.db / 10), 1)
endproc

# Energy ratio in dB, limited to +-120 dB; 0 when both are empty.
procedure ratioDb: .a, .b
    .db = 0
    if .a > 0 and .b > 0
        .db = max(-120, min(120, 10 * log10(.a / .b)))
    elsif .a > 0
        .db = 120
    elsif .b > 0
        .db = -120
    endif
endproc

procedure trackStereo
    outputGainNow = 1
    @stereoStats: result
    corrTrack#[foldsDone + 1] = stereoStats.corr
    sideTrack#[foldsDone + 1] = stereoStats.sideMid
    ildTrack#[foldsDone + 1] = stereoStats.ild
endproc

# One AMP pass on the selected result. Every gain stays between
# Amplitude_min and Amplitude_max (or between 1 and the drawn gain).
procedure amplitudePass
    if amplitude_mode = 1
        Formula: ~ self * gain
        scalarDb = scalarDb + 20 * log10(gain)
        ampDetail$ = "uniform x" + fixed$(gain, 3)
    elsif amplitude_mode = 2
        # 4-12 random segments across the file, cosine interpolation
        segments = randomInteger(4, 12)
        knots# = zero#(segments + 2)
        for k from 1 to segments + 1
            knots#[k] = randomUniform(ampLow, ampHigh)
        endfor
        knots#[segments + 2] = knots#[segments + 1]
        for k from 1 to segments
            k0 = knots#[k]
            k1 = knots#[k + 1]
            c0 = (k - 1) * totalSamples / segments
            c1 = k * totalSamples / segments
            # sample-exact time window of this segment
            t0 = Get time from sample number: floor(c0) + 1
            t1 = Get time from sample number: floor(c1)
            Formula (part): t0 - 0.5 / sampleRate, t1 + 0.5 / sampleRate, 1, 99999,
                ... "self * (k0 + (k1 - k0) * (0.5 - 0.5 * cos(pi * (col - c0) / (c1 - c0))))"
        endfor
        ampDetail$ = "envelope, " + string$(segments) + " segments"
    elsif amplitude_mode = 3
        # Gain moves from 1 (silence) to the drawn gain (loudest moment)
        Copy: "energy"
        Formula: ~ self ^ 2
        energyMulti = selected("Sound")
        energyMono = Convert to mono
        energy = Filter (pass Hann band): 0, 8, 4
        Formula: ~ sqrt(max(0, self))
        energyMax = Get maximum: 0, 0, "None"
        selectObject: result
        if energyMax > 0
            Formula: ~ self * (1 + (gain - 1) * object[energy, 1, col] / energyMax)
        endif
        removeObject: energyMulti, energyMono, energy
        selectObject: result
        ampDetail$ = "local energy, loudest x" + fixed$(gain, 3)
    else
        # Period = the most recent fold distance (at least 50 ms)
        period = lastDistance
        if period = 0
            period = fwd
        endif
        period = max(period, round(0.050 * sampleRate))
        Formula: ~ self * (1 + (gain - 1) * (0.5 - 0.5 * cos(2 * pi * (col - 1) / period)))
        ampDetail$ = "fold-dependent, x1 to x" + fixed$(gain, 3) + " every " + fixed$(period / sampleRate * 1000, 0) + " ms"
    endif
endproc

# Font first, then viewport, then axes: Praat derives margins from the font.
procedure panel: .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: 7
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure drawFigure
    safeName$ = replace$(original_name$, "_", "\_ ", 0)
    foldCol$ = "{0.20, 0.40, 0.80}"
    ampCol$ = "{0.85, 0.55, 0.20}"
    greyCol$ = "{0.50, 0.50, 0.50}"
    nIt = fold_iterations
    stereoTag$ = ""
    if outputChannels = 2
        stereoTag$ = "stereo: " + stereoMode$ + "  |  "
    endif
    labelStep = ceiling(nIt / 12)

    Erase all
    Solid line
    Line width: 1
    Colour: "Black"
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 0.72, "half", "##Stochastic Time Folding##"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Colour: greyCol$
    Text: 0.5, "centre", 0.12, "half", safeName$ + "  |  " + presetName$ + "  |  " + string$(foldCount) + " folds in " + string$(nIt) + " iterations  |  seed " + string$(seedUsed)

    # --- Waveforms, common amplitude scale ---
    selectObject: original
    yMax = Get absolute extremum: 0, 0, "None"
    selectObject: result
    yMax = max(yMax, do("Get absolute extremum...", 0, 0, "None"))
    if yMax = 0
        yMax = 1
    endif
    for w from 1 to 2
        wx1 = 0.6 + (w - 1) * 3.85
        if w = 1
            wId = original
            wCol$ = "{0.55, 0.55, 0.60}"
            wTitle$ = "##Original##  " + fixed$(duration, 2) + " s"
        else
            wId = result
            wCol$ = "{0.45, 0.35, 0.70}"
            wTitle$ = "##Folded##  final RMS " + fixed$(finalDb, 1) + " dB re original, same scale"
        endif
        @panel: wx1, wx1 + 3.25, 1.10, 2.30, 0, 1, 0, 1
        selectObject: wId
        Colour: wCol$
        Draw: 0, 0, -yMax, yMax, "no", "Curve"
        Colour: "Black"
        @panel: wx1, wx1 + 3.25, 1.10, 2.30, 0, duration, -yMax, yMax
        Draw inner box
        Marks bottom: 3, "yes", "yes", "no"
        Marks left: 3, "yes", "yes", "no"
        Text top: "no", wTitle$
    endfor

    # --- Decisions: draw against threshold ---
    @panel: 0.6, 3.85, 2.95, 4.75, 0.4, nIt + 0.6, 0, 1
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.4, nIt + 0.6, 0, 1
    Colour: "{0.70, 0.70, 0.75}"
    Dotted line
    Draw line: 0.4, limitLow, nIt + 0.6, limitLow
    Draw line: 0.4, limitHigh, nIt + 0.6, limitHigh
    Solid line
    Colour: "{0.30, 0.30, 0.30}"
    for i from 1 to nIt
        Draw line: i - 0.5, thresholds#[i], i + 0.5, thresholds#[i]
        if i < nIt
            Draw line: i + 0.5, thresholds#[i], i + 0.5, thresholds#[i + 1]
        endif
    endfor
    for i from 1 to nIt
        if isFold#[i]
            Paint circle (mm): foldCol$, i, masks#[i], 1.1
        else
            Paint circle (mm): ampCol$, i, masks#[i], 1.1
        endif
    endfor
    Colour: "Black"
    Draw inner box
    Marks left: 3, "yes", "yes", "no"
    for i from 1 to nIt
        if (i - 1) mod labelStep = 0
            One mark bottom: i, "yes", "yes", "no", ""
        endif
    endfor
    if foldOnly
        decision$ = "##Decisions##  Fold only: every iteration folds, threshold not used"
    else
        decision$ = "##Decisions##  line = threshold, dot below = FOLD (blue), above = AMP (orange)"
    endif
    if forcedFold > 0
        decision$ = "##Decisions##  no dot fell below the line; iteration " + string$(forcedFold) + " forced to FOLD"
    endif
    Text top: "no", decision$
    Text bottom: "yes", "Iteration"

    # --- Reach: past / present / future ---
    reachF = 0
    reachB = 0
    for i from 1 to nIt
        if isFold#[i]
            reachF = max(reachF, max(forward#[i], forwardR#[i]) / sampleRate * 1000)
            reachB = max(reachB, max(backward#[i], backwardR#[i]) / sampleRate * 1000)
        endif
    endfor
    if reachF = 0
        reachF = 1
        reachB = 1
    endif
    @panel: 4.45, 7.7, 2.95, 4.75, -reachB * 1.12, reachF * 1.12, nIt + 0.6, 0.4
    Paint rectangle: "{0.97, 0.97, 0.97}", -reachB * 1.12, reachF * 1.12, nIt + 0.6, 0.4
    Colour: "{0.70, 0.70, 0.75}"
    Draw line: 0, 0.4, 0, nIt + 0.6
    for i from 1 to nIt
        if isFold#[i]
            Colour: foldCol$
            Line width: 1.5
            Draw line: -backward#[i] / sampleRate * 1000, i, forward#[i] / sampleRate * 1000, i
            Line width: 1
            Paint circle (mm): "{0.80, 0.25, 0.25}", -backward#[i] / sampleRate * 1000, i, 0.9
            Paint circle (mm): foldCol$, forward#[i] / sampleRate * 1000, i, 0.9
            if stereoMode > 1
                Colour: "{0.45, 0.70, 0.55}"
                Draw line: -backwardR#[i] / sampleRate * 1000, i + 0.3, forwardR#[i] / sampleRate * 1000, i + 0.3
            endif
        else
            Paint circle (mm): ampCol$, 0, i, 0.7
        endif
    endfor
    Colour: "Black"
    Draw inner box
    for i from 1 to nIt
        if (i - 1) mod labelStep = 0
            One mark left: i, "yes", "yes", "no", ""
        endif
    endfor
    @niceStep: (reachF + reachB) / 5
    Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
    reach$ = "##Reach of each fold##  red = processed past, blue = future"
    if stereoMode > 1
        reach$ = "##Reach of each fold##  red - blue = left (past - future), green = right"
    endif
    Text top: "no", reach$
    Text bottom: "yes", "Time from the present sample (ms)"

    # --- RMS per iteration ---
    dbLow = min(0, finalDb)
    dbHigh = max(0, finalDb)
    for i from 1 to nIt
        dbLow = min(dbLow, rmsDb#[i])
        dbHigh = max(dbHigh, rmsDb#[i])
    endfor
    @niceStep: max(4, dbHigh - dbLow) / 4
    dbStep = niceStep.result
    dbLow = dbLow - 0.12 * max(4, dbHigh - dbLow)
    dbHigh = dbHigh + 0.12 * max(4, dbHigh - dbLow)
    @panel: 0.6, 7.7, 5.40, 6.50, -0.4, nIt + 0.6, dbLow, dbHigh
    Paint rectangle: "{0.97, 0.97, 0.97}", -0.4, nIt + 0.6, dbLow, dbHigh
    Colour: "{0.70, 0.70, 0.75}"
    Dotted line
    Draw line: -0.4, 0, nIt + 0.6, 0
    Solid line
    Colour: "{0.30, 0.30, 0.30}"
    previous = 0
    for i from 1 to nIt
        Draw line: i - 1, previous, i, rmsDb#[i]
        previous = rmsDb#[i]
    endfor
    Paint circle (mm): greyCol$, 0, 0, 1
    for i from 1 to nIt
        if isFold#[i]
            Paint circle (mm): foldCol$, i, rmsDb#[i], 1
        else
            Paint circle (mm): ampCol$, i, rmsDb#[i], 1
        endif
    endfor
    Colour: "Black"
    Draw inner box
    Marks left every: 1, dbStep, "yes", "yes", "no"
    One mark bottom: 0, "no", "yes", "no", "input"
    for i from 1 to nIt
        if (i - 1) mod labelStep = 0
            One mark bottom: i, "yes", "yes", "no", ""
        endif
    endfor
    Text top: "no", "##RMS after each iteration##  dB re input, before the output level stage"
    Text bottom: "yes", "Iteration"

    # --- Summary ---
    @panel: 0.6, 7.7, 7.05, 7.80, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.20, 0.20, 0.20}"
    Text: 0.015, "left", 0.80, "half", "##Modes##  " + stereoTag$ + "distance: " + distMode$ + ", " + evolution$ + "  |  amplitude: " + ampMode$ + "  |  level: " + levelMode$
    range$ = ""
    if distMode <> 2
        range$ = fixed$(100 / divisorHigh, 1) + "-" + fixed$(100 / divisorLow, 1) + "\%  of file"
    endif
    if distMode = 3
        range$ = range$ + " / "
    endif
    if distMode <> 1
        range$ = range$ + fixed$(msLow, 0) + "-" + fixed$(msHigh, 0) + " ms"
    endif
    Text: 0.015, "left", 0.50, "half", "##Folds##  distance " + range$ + "  |  past = future / " + string$(fold_backward_divisor) + "  |  averaging divisor " + string$(avgDiv) + "  |  gain range " + fixed$(ampLow, 2) + "-" + fixed$(ampHigh, 2)
    Text: 0.015, "left", 0.20, "half", "##Output##  " + safeName$ + "\_ folded\_ " + presetName$ + "  |  raw RMS " + fixed$(rawDb, 1) + " dB re input  |  " + levelNote$
    @panel: 0.6, 7.7, 7.05, 7.80, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    Font size: 10
    Select outer viewport: 0, 8, 0, 8
endproc

procedure niceStep: .raw
    .base = 10 ^ floor(log10(.raw))
    .m = .raw / .base
    .result = 10 * .base
    if .m <= 1
        .result = .base
    elsif .m <= 2
        .result = 2 * .base
    elsif .m <= 5
        .result = 5 * .base
    endif
endproc

# Measurements on one Ltas, from 50 Hz to fMax.
procedure measureLtas: .id
    selectObject: .id
    .energyMean = Get mean: 50, fMax, "energy"
    .dbMean = Get mean: 50, fMax, "dB"
    # geometric / arithmetic mean of band power: 0 dB = flat
    .flatness = .dbMean - .energyMean
    .bins = Get number of bins
    .work = Copy: "work"
    Formula: ~ if x >= 50 and x <= fMax then 10 ^ (self / 10) else 0 fi
    .matrix = To Matrix
    .sum = Get sum
    Formula: ~ self * x
    .sumF = Get sum
    Formula: ~ self * x
    .sumFF = Get sum
    .centroid = 0
    .bandwidth = 0
    if .sum > 0
        .centroid = .sumF / .sum
        .bandwidth = sqrt(max(0, .sumFF / .sum - .centroid ^ 2))
    endif
    # three strongest peaks, at least 60 Hz or 3 bands apart
    .gap = max(60, 3 * bandHz)
    selectObject: .id
    .search = Copy: "search"
    .peaks$ = ""
    for .p from 1 to 3
        .fp = Get frequency of maximum: 50, fMax, "None"
        .peaks$ = .peaks$ + fixed$(.fp, 0)
        if .p < 3
            .peaks$ = .peaks$ + ", "
        endif
        Formula: ~ if abs(x - measureLtas.fp) < measureLtas.gap then -300 else self fi
    endfor
    removeObject: .work, .matrix, .search
endproc

procedure curve: .id, .offset, .colour$, .width, .low, .high
    selectObject: .id
    .show = Copy: "show"
    Formula: ~ max(curve.low, min(curve.high, self + curve.offset))
    Colour: .colour$
    Line width: .width
    Draw: 0, fShow, .low, .high, "no", "Curve"
    Line width: 1
    removeObject: .show
endproc

# Predicted Ltas of one channel after all folds: source spectrum times
# |H| of every actual fold. Not valid for Cross-channel.
procedure predictChannel: .c
    selectObject: original
    .part = Extract one channel: min(.c, inputChannels)
    .spectrum = To Spectrum: "yes"
    for i from 1 to fold_iterations
        if isFold#[i]
            fwd = forward#[i]
            back = backward#[i]
            if .c = 2 and stereoMode > 1
                fwd = forwardR#[i]
                back = backwardR#[i]
            endif
            Formula: ~ self * sqrt((2 + 2 * cos(2 * pi * x * fwd / sampleRate))
                ... / (avgDiv ^ 2 + 1 - 2 * avgDiv * cos(2 * pi * x * back / sampleRate)))
        endif
    endfor
    .long = To Sound
    .start = Get start time
    .cut = Extract part: .start, .start + duration, "rectangular", 1, "no"
    @takeLtas: .cut
    .id = takeLtas.id
    removeObject: .part, .spectrum, .long, .cut
endproc

# The same as mean energy of all channels (0 for Cross-channel).
procedure predict
    .id = 0
    if stereoMode < 4
        .channels = inputChannels
        if stereoMode > 1
            .channels = 2
        endif
        @predictChannel: 1
        .id = predictChannel.id
        if .channels > 1
            selectObject: .id
            Formula: ~ 10 ^ (self / 10)
            for .c from 2 to .channels
                @predictChannel: .c
                other = predictChannel.id
                selectObject: .id
                Formula: ~ self + 10 ^ (object[other, col] / 10)
                removeObject: other
            endfor
            selectObject: .id
            Formula: "10 * log10(max(1e-300, self / predict.channels))"
        endif
    endif
endproc

procedure drawSpectra
    safeName$ = replace$(original_name$, "_", "\_ ", 0)
    fMax = 0.45 * sampleRate
    fShow = min(5000, sampleRate / 2)
    @niceStep: fShow / 6
    fStep = niceStep.result

    Erase all
    Solid line
    Line width: 1
    Colour: "Black"
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 0.72, "half", "##Stochastic Time Folding: spectral analysis##"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Colour: "{0.50, 0.50, 0.50}"
    Text: 0.5, "centre", 0.12, "half", safeName$ + "  |  " + presetName$ + "  |  " + string$(foldCount) + " folds  |  " + distMode$ + ", " + evolution$ + "  |  seed " + string$(seedUsed)

    # 0 dB in panels A and B = strongest band of the original
    selectObject: originalLtas
    ref = Get maximum: 50, fMax, "None"
    lastLtas = stageLtas#[stageCount]
    selectObject: lastLtas
    lastMax = Get maximum: 50, fMax, "None"
    silent = 0
    if rmsInput = 0 or rawRms = 0
        silent = 1
    endif

    # --- A: absolute level ---
    aLow = -60
    if silent = 0
        aLow = 20 * floor((lastMax - ref - 45) / 20)
    endif
    aLow = max(-300, min(-60, aLow))
    @panel: 0.6, 7.7, 1.10, 2.95, 0, fShow, aLow, 5
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, fShow, aLow, 5
    if silent = 0
        @panel: 0.6, 7.7, 1.10, 2.95, 0, fShow, aLow, 5
        @curve: originalLtas, -ref, "{0.55, 0.55, 0.55}", 1, aLow, 5
        for k from 1 to stageCount
            mix = 1
            if stageCount > 1
                mix = (k - 1) / (stageCount - 1)
            endif
            colours$[k] = "{" + fixed$(0.60 - 0.45 * mix, 2) + ", " + fixed$(0.78 - 0.58 * mix, 2) + ", " + fixed$(0.95 - 0.30 * mix, 2) + "}"
            @panel: 0.6, 7.7, 1.10, 2.95, 0, fShow, aLow, 5
            @curve: stageLtas#[k], -ref, colours$[k], 1, aLow, 5
        endfor
    endif
    @spectrumAxes: 1.10, 2.95, aLow, 5, "##Absolute level##  grey = original, light to dark blue = more folds, before output gain"

    # --- B: shape only ---
    @panel: 0.6, 7.7, 3.40, 4.75, 0, fShow, -60, 5
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, fShow, -60, 5
    if silent = 0
        @panel: 0.6, 7.7, 3.40, 4.75, 0, fShow, -60, 5
        @curve: originalLtas, -ref, "{0.55, 0.55, 0.55}", 1, -60, 5
        @panel: 0.6, 7.7, 3.40, 4.75, 0, fShow, -60, 5
        @curve: lastLtas, -lastMax, "{0.15, 0.20, 0.65}", 1, -60, 5
    endif
    @spectrumAxes: 3.40, 4.75, -60, 5, "##Spectral shape##  each spectrum relative to its own maximum: grey = original, blue = final"

    # --- C: measured change against the product of the fold responses ---
    # Prediction: the source spectrum times |H| of every actual fold
    # (interior response, no boundary effects), same Ltas estimator.
    # Not defined for Cross-channel: there the channels are coupled and
    # no scalar response exists.
    @predict
    theory = predict.id
    if theory
        selectObject: theory
        Formula: ~ self - object[originalLtas, col] + scalarDb
    endif
    cLow = min(-40, 20 * floor(min(0, -9.5 * foldCount) / 20))
    cLow = max(-300, cLow)
    @panel: 0.6, 4.95, 5.20, 6.55, 0, fShow, cLow, 10
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, fShow, cLow, 10
    @panel: 0.6, 4.95, 5.20, 6.55, 0, fShow, cLow, 10
    if theory
        @curve: theory, 0, "{0.90, 0.60, 0.25}", 2, cLow, 10
    endif
    if silent = 0
        selectObject: lastLtas
        change = Copy: "change"
        Formula: ~ self - object[originalLtas, col]
        @panel: 0.6, 4.95, 5.20, 6.55, 0, fShow, cLow, 10
        @curve: change, 0, "{0.15, 0.20, 0.65}", 1, cLow, 10
        removeObject: change
    endif
    note$ = "##Change by folding (dB)##  orange = predicted from the distances, blue = measured"
    if theory = 0
        note$ = "##Change by folding (dB)##  measured (no scalar prediction for Cross-channel)"
    endif
    @spectrumAxes: 5.20, 6.55, cLow, 10, note$
    if theory
        removeObject: theory
    endif

    # --- D: distances of the actual folds ---
    top = 0
    for i from 1 to fold_iterations
        if isFold#[i]
            top = max(top, max(forward#[i], forwardR#[i]) / sampleRate * 1000)
        endif
    endfor
    top = max(top, 0.001) * 1.15
    @panel: 5.45, 7.7, 5.20, 6.55, 0.4, max(1, foldCount) + 0.6, 0, top
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.4, max(1, foldCount) + 0.6, 0, top
    k = 0
    for i from 1 to fold_iterations
        if isFold#[i]
            k = k + 1
            if stereoMode > 1
                Paint circle (mm): "{0.45, 0.70, 0.55}", k + 0.25, forwardR#[i] / sampleRate * 1000, 0.8
                Paint circle (mm): "{0.45, 0.70, 0.55}", k + 0.25, backwardR#[i] / sampleRate * 1000, 0.8
            endif
            Paint circle (mm): "{0.20, 0.40, 0.80}", k, forward#[i] / sampleRate * 1000, 0.8
            Paint circle (mm): "{0.80, 0.25, 0.25}", k, backward#[i] / sampleRate * 1000, 0.8
        endif
    endfor
    Colour: "Black"
    Draw inner box
    @niceStep: top / 4
    Marks left every: 1, niceStep.result, "yes", "yes", "no"
    kStep = ceiling(max(1, foldCount) / 7)
    for k from 1 to foldCount
        if (k - 1) mod kStep = 0
            One mark bottom: k, "yes", "yes", "no", ""
        endif
    endfor
    distances$ = "##Distances (ms)##  blue = future, red = past"
    if stereoMode > 1
        distances$ = "##Distances (ms)##  blue / red = left, green = right"
    endif
    Text top: "no", distances$
    Text bottom: "yes", "Fold"

    # --- Measurements ---
    @panel: 0.6, 7.7, 7.00, 7.90, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.20, 0.20, 0.20}"
    x1 = 0.015
    x2 = 0.13
    x3 = 0.25
    x4 = 0.36
    x5 = 0.48
    x6 = 0.60
    x7 = 0.74
    Text: x2, "left", 0.86, "half", "##RMS (dB)##"
    Text: x3, "left", 0.86, "half", "##Crest (dB)##"
    Text: x4, "left", 0.86, "half", "##Centroid (Hz)##"
    Text: x5, "left", 0.86, "half", "##Bandwidth (Hz)##"
    Text: x6, "left", 0.86, "half", "##Flatness (dB)##"
    Text: x7, "left", 0.86, "half", "##Strongest bands (Hz)##"
    appendInfoLine: ""
    appendInfoLine: "Spectral measurements, ", fixed$(bandHz, 0), " Hz bands, 50-", fixed$(fMax, 0), " Hz (levels re input RMS)"
    if silent = 0
        for row from 1 to 2
            if row = 1
                @measureLtas: originalLtas
                selectObject: original
                rowName$ = "Original"
                rowDb = 0
            else
                @measureLtas: lastLtas
                selectObject: result
                rowName$ = "Raw final"
                rowDb = rawDb
            endif
            rowPeak = Get absolute extremum: 0, 0, "None"
            rowRms = Get root-mean-square: 0, 0
            crest = 20 * log10(rowPeak / rowRms)
            y = 0.86 - 0.23 * row
            Text: x1, "left", y, "half", "##" + rowName$ + "##"
            Text: x2, "left", y, "half", fixed$(rowDb, 1)
            Text: x3, "left", y, "half", fixed$(crest, 1)
            Text: x4, "left", y, "half", fixed$(measureLtas.centroid, 0)
            Text: x5, "left", y, "half", fixed$(measureLtas.bandwidth, 0)
            Text: x6, "left", y, "half", fixed$(measureLtas.flatness, 1)
            Text: x7, "left", y, "half", measureLtas.peaks$
            appendInfoLine: "  ", rowName$, ": RMS ", fixed$(rowDb, 1), " dB, crest ", fixed$(crest, 1), " dB, centroid ", fixed$(measureLtas.centroid, 0), " Hz, bandwidth ", fixed$(measureLtas.bandwidth, 0), " Hz, flatness ", fixed$(measureLtas.flatness, 1), " dB, strongest ", measureLtas.peaks$, " Hz"
        endfor
        for k from 1 to stageCount
            stageDb = -300
            if stageRms#[k] > 0
                stageDb = 20 * log10(stageRms#[k] / rmsInput)
            endif
            @measureLtas: stageLtas#[k]
            appendInfoLine: "  after fold ", stageFolds#[k], ": RMS ", fixed$(stageDb, 1), " dB, centroid ", fixed$(measureLtas.centroid, 0), " Hz, flatness ", fixed$(measureLtas.flatness, 1), " dB, strongest ", measureLtas.peaks$, " Hz"
        endfor
    endif
    Text: x1, "left", 0.15, "half", "##Output##  " + levelNote$ + "  |  " + fixed$(lowShare, 1) + "\%  of raw energy below 30 Hz  |  bands of " + fixed$(bandHz, 0) + " Hz"
    @panel: 0.6, 7.7, 7.00, 7.90, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    removeObject: originalLtas
    for k from 1 to stageCount
        removeObject: stageLtas#[k]
    endfor
    Font size: 10
    Select outer viewport: 0, 8, 0, 8
endproc

procedure spectrumAxes: .y1, .y2, .low, .high, .title$
    .right = 7.7
    if .y1 > 5
        .right = 4.95
    endif
    @panel: 0.6, .right, .y1, .y2, 0, fShow, .low, .high
    Colour: "Black"
    Draw inner box
    @niceStep: (.high - .low) / 4
    Marks left every: 1, niceStep.result, "yes", "yes", "no"
    Marks bottom every: 1, fStep, "yes", "yes", "no"
    Text top: "no", .title$
    if .y1 > 5
        Text bottom: "yes", "Frequency (Hz)"
    endif
endproc

procedure drawStereo
    safeName$ = replace$(original_name$, "_", "\_ ", 0)
    fMax = 0.45 * sampleRate
    fShow = min(5000, sampleRate / 2)
    @niceStep: fShow / 6
    fStep = niceStep.result
    leftCol$ = "{0.20, 0.40, 0.80}"
    rightCol$ = "{0.80, 0.25, 0.25}"
    midCol$ = "{0.25, 0.25, 0.25}"
    sideCol$ = "{0.20, 0.60, 0.40}"
    gainDb = 20 * log10(outputGain)
    silent = (rmsInput = 0 or rawRms = 0)

    # Spectra at raw level: left, right, mid, side
    midSide = Create Sound from formula: "midSide", 2, 0, duration, sampleRate,
        ... "if row = 1 then (object[result, 1, col] + object[result, 2, col]) / 2 else (object[result, 1, col] - object[result, 2, col]) / 2 fi"
    for c from 1 to 2
        @ltasOfChannel: source, c
        sourceLtas[c] = ltasOfChannel.id
        @ltasOfChannel: result, c
        outLtas[c] = ltasOfChannel.id
        @ltasOfChannel: midSide, c
        msLtas[c] = ltasOfChannel.id
    endfor
    removeObject: midSide
    selectObject: sourceLtas[1]
    ref = Get maximum: 50, fMax, "None"
    selectObject: sourceLtas[2]
    ref = max(ref, do("Get maximum...", 50, fMax, "None"))
    aLow = -60
    if silent = 0
        selectObject: outLtas[1]
        top1 = Get maximum: 50, fMax, "None"
        selectObject: outLtas[2]
        top2 = Get maximum: 50, fMax, "None"
        aLow = max(-300, min(-60, 20 * floor((max(top1, top2) - gainDb - ref - 45) / 20)))
    endif

    Erase all
    Solid line
    Line width: 1
    Colour: "Black"
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 0.72, "half", "##Stochastic Time Folding: stereo analysis##"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.15, 0.75
    Axes: 0, 1, 0, 1
    Colour: "{0.50, 0.50, 0.50}"
    Text: 0.5, "centre", 0.12, "half", safeName$ + "  |  " + presetName$ + "  |  " + stereoMode$ + "  |  " + string$(foldCount) + " folds  |  " + distMode$ + ", " + evolution$ + "  |  seed " + string$(seedUsed)

    # --- A: left / right, B: mid / side ---
    for p from 1 to 2
        y1 = 1.10 + (p - 1) * 1.90
        y2 = y1 + 1.45
        @panel: 0.6, 7.7, y1, y2, 0, fShow, aLow, 5
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, fShow, aLow, 5
        if silent = 0
            for c from 1 to 2
                if p = 1
                    id = outLtas[c]
                    colour$ = leftCol$
                    if c = 2
                        colour$ = rightCol$
                    endif
                else
                    id = msLtas[c]
                    colour$ = "{0.65, 0.65, 0.65}"
                    if c = 2
                        colour$ = sideCol$
                    endif
                endif
                width = 1
                if p = 2 and c = 1
                    width = 3
                endif
                @panel: 0.6, 7.7, y1, y2, 0, fShow, aLow, 5
                @curve: id, -ref - gainDb, colour$, width, aLow, 5
            endfor
        endif
        title$ = "##Left and right##  blue = left, red = right; dB re strongest band of the source, before output gain"
        if p = 2
            title$ = "##Mid and side##  grey = (L+R)/2, green = (L-R)/2; same scale"
        endif
        @stereoAxes: 0.6, 7.7, y1, y2, fShow, aLow, 5, fStep, title$, ""
    endfor

    # --- C: change per channel, measured against predicted ---
    cLow = max(-300, min(-40, 20 * floor(min(0, -9.5 * foldCount) / 20)))
    for c from 1 to 2
        x1 = 0.6 + (c - 1) * 3.85
        x2 = x1 + 3.25
        @panel: x1, x2, 4.95, 6.05, 0, fShow, cLow, 10
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, fShow, cLow, 10
        sourceId = sourceLtas[c]
        if stereoMode < 4
            @predictChannel: c
            theory = predictChannel.id
            Formula: ~ self - object[sourceId, col] + scalarDb
            @panel: x1, x2, 4.95, 6.05, 0, fShow, cLow, 10
            @curve: theory, 0, "{0.90, 0.60, 0.25}", 2, cLow, 10
            removeObject: theory
        endif
        if silent = 0
            selectObject: outLtas[c]
            change = Copy: "change"
            Formula: ~ self - object[sourceId, col] - gainDb
            @panel: x1, x2, 4.95, 6.05, 0, fShow, cLow, 10
            @curve: change, 0, "{0.15, 0.20, 0.65}", 1, cLow, 10
            removeObject: change
        endif
        side$ = "Left"
        if c = 2
            side$ = "Right"
        endif
        title$ = "##" + side$ + ", change (dB)##  orange = predicted, blue = measured"
        if stereoMode = 4
            title$ = "##" + side$ + ", change (dB)##  measured (no scalar prediction)"
        endif
        @stereoAxes: x1, x2, 4.95, 6.05, fShow, cLow, 10, 2 * fStep, title$, "Frequency (Hz)"
    endfor

    # --- D: differentiation over the actual folds ---
    kMax = max(1, foldCount)
    kStep = ceiling(kMax / 10)
    corrLow = 0
    dbLow = -6
    dbHigh = 6
    for k from 1 to foldCount + 1
        corrLow = min(corrLow, corrTrack#[k])
        dbLow = min(dbLow, max(-60, min(sideTrack#[k], ildTrack#[k])))
        dbHigh = max(dbHigh, min(60, max(sideTrack#[k], ildTrack#[k])))
    endfor
    corrLow = max(-1.05, corrLow - 0.05)
    for p from 1 to 2
        x1 = 0.6 + (p - 1) * 3.85
        x2 = x1 + 3.25
        low = corrLow
        high = 1.05
        if p = 2
            low = dbLow - 2
            high = dbHigh + 2
        endif
        @panel: x1, x2, 6.75, 7.85, -0.3, kMax + 0.3, low, high
        Paint rectangle: "{0.97, 0.97, 0.97}", -0.3, kMax + 0.3, low, high
        Colour: "{0.70, 0.70, 0.75}"
        Dotted line
        Draw line: -0.3, 0, kMax + 0.3, 0
        Solid line
        for line from p to 1 + p
            if line <> 2 or p = 2
                previous = 0
                for k from 0 to foldCount
                    value = corrTrack#[k + 1]
                    colour$ = midCol$
                    if line = 2
                        value = sideTrack#[k + 1]
                        colour$ = sideCol$
                    elsif line = 3
                        value = ildTrack#[k + 1]
                        colour$ = "{0.55, 0.40, 0.70}"
                    endif
                    value = max(low, min(high, value))
                    Colour: colour$
                    if k > 0
                        Draw line: k - 1, previous, k, value
                    endif
                    Paint circle (mm): colour$, k, value, 0.7
                    previous = value
                endfor
            endif
        endfor
        Colour: "Black"
        Draw inner box
        @niceStep: (high - low) / 4
        Marks left every: 1, niceStep.result, "yes", "yes", "no"
        for k from 0 to foldCount
            if k mod kStep = 0
                One mark bottom: k, "yes", "yes", "no", ""
            endif
        endfor
        if p = 1
            Text top: "no", "##L-R correlation above 30 Hz##  1 = identical"
        else
            Text top: "no", "##Level (dB)##  green = Side/Mid, purple = left - right"
        endif
        Text bottom: "yes", "Actual folds"
    endfor

    # --- Measurements ---
    @panel: 0.6, 7.7, 8.45, 9.35, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.20, 0.20, 0.20}"
    Text: 0.015, "left", 0.84, "half", "##Left##  raw RMS " + stereoStats.rmsL$ + " dB re input, " + stereoStats.lowShareL$ + "\%  of energy below 30 Hz"
    Text: 0.52, "left", 0.84, "half", "##Right##  raw RMS " + stereoStats.rmsR$ + " dB re input, " + stereoStats.lowShareR$ + "\%  of energy below 30 Hz"
    Text: 0.015, "left", 0.61, "half", "##Both##  L-R level " + stereoStats.ild$ + " dB  |  above 30 Hz: correlation " + stereoStats.corr$ + ", Side/Mid " + stereoStats.sideMid$ + " dB, mono sum " + stereoStats.monoSum$ + " dB re stereo"
    k = 0
    for i from 1 to fold_iterations
        if isFold#[i]
            if k = 0
                k = i
            endif
            lastFold = i
        endif
    endfor
    if k > 0
        distances$ = "##Distances##  first fold L " + string$(backward#[k]) + " / " + string$(forward#[k]) + ", R " + string$(backwardR#[k]) + " / " + string$(forwardR#[k])
        distances$ = distances$ + "  |  last fold L " + string$(backward#[lastFold]) + " / " + string$(forward#[lastFold]) + ", R " + string$(backwardR#[lastFold]) + " / " + string$(forwardR#[lastFold]) + "  (past / future, samples)"
        Text: 0.015, "left", 0.38, "half", distances$
    endif
    Text: 0.015, "left", 0.15, "half", "##Output##  one gain for both channels: " + levelNote$ + "  |  bands of " + fixed$(bandHz, 0) + " Hz"
    @panel: 0.6, 7.7, 8.45, 9.35, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    for c from 1 to 2
        removeObject: sourceLtas[c], outLtas[c], msLtas[c]
    endfor
    Font size: 10
    Select outer viewport: 0, 8, 0, 9.5
endproc

procedure stereoAxes: .x1, .x2, .y1, .y2, .xMax, .low, .high, .step, .title$, .bottom$
    @panel: .x1, .x2, .y1, .y2, 0, .xMax, .low, .high
    Colour: "Black"
    Draw inner box
    @niceStep: (.high - .low) / 4
    Marks left every: 1, niceStep.result, "yes", "yes", "no"
    Marks bottom every: 1, .step, "yes", "yes", "no"
    Text top: "no", .title$
    if .bottom$ <> ""
        Text bottom: "yes", .bottom$
    endif
endproc
