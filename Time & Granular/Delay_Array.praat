# ============================================================
# Praat AudioTools - Delay_Array.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.5 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Delay Array - a cascade of two-branch temporal displacements.
#   Every stage k combines its input with one displaced copy of it:
#
#     y[n] = a_k * x[n]  +  b_k * x[n + s_k * D_k]
#
#   D_k = displacement, s_k = +1 (copy heard earlier, "anticipation")
#   or -1 (copy heard later, "echo"). K stages imply 2^K branches, each
#   at the sum of the displacements it took. Branches that meet at one
#   moment reinforce or cancel: with a = -1, b = +1 the original FIR
#   difference; 1,2,4,8 gives 16 separate positions, 3,3,3,3 only five,
#   with binomial coefficients.
#
#   Each stage reads a finished copy of its input, so no stage ever
#   feeds back into itself. Samples outside the Sound count as zero.
#   There is one final Sound; it alone is peak-scaled, at the very end.
#
#   Operation     a, b
#     Difference    -1, +1        (the original Delay Array)
#     Addition      +1, +1
#     Alternating   addition in odd stages, difference in even stages
#     Weighted      Stage_weights: "a b" or "a b; a b; ..." per stage
#     Stochastic    random signs, sizes between 1-spread and 1 (>= 0.1)
#     Evolving      +1, cos(pi * Evolution_turns * position): from
#                   accumulation through no interaction to cancellation
#     Adaptive      +1, 1 - 2c(t): c = smoothed intensity, activity or
#                   onset density of the source, 0..1
#   The first five are stationary (one impulse response); Evolving and
#   Adaptive are linear but time-varying and have none.
#
#   Displacement  D_k
#     File divisors   floor(samples / value)          Delay_values
#     Milliseconds    value                           Delay_values
#     Mixed scales    value in ms, e.g. 3 80 700 3000 Delay_values
#     Binary 1 2 4 8.. Fibonacci 1 2 3 5 8.. Prime 2 3 5 7..
#     Repeated 1 1 1.. Arithmetic 1 2 3 4..
#     Irregular 1 4 6 13 27 52.. (all branch positions distinct)
#     Custom multiples (Delay_values)                 all x Base_unit
#     Random          between Shortest_ and Longest_delay_ms, even
#                     distribution over the logarithm of time
#     Material-derived  measured in the Sound, within the same limits
#
#   Direction: Alternating = +, -, +, -; Bidirectional = signs chosen
#   from the largest displacement down so that the running sum stays
#   closest to zero. Neither adds a third branch.
#
#   Final result
#     Final Cascade        output of the last stage
#     Generational Mix     sum of all stage outputs, each divided by its
#                          expected gain sqrt(prod(a^2+b^2)), times
#                          Generation_gains
#     Temporal Evolution   crossfade source -> stage 1 -> ... -> stage K
#                          along the Sound, with the same gains
#     Spatial Branching    direct branch of stage k moved by
#                          +-Stereo_spread/2^k dB (left/right ratio), the
#                          displaced branch by the opposite amount
#
# Changelog v0.5:
#   - NEW operations, displacement structures, directions, expanded
#     timeline, final results, up to 8 stages, 16 compositional presets,
#     optional generations and branches. All of the above.
#   - UNCHANGED: the seven v0.4.1 presets with all menus at "From
#     preset" give the same samples and the same object name.
#   - FORM CHANGED (runScript: calls for v0.4.1 no longer fit). Divisors
#     and milliseconds are typed in Edit_parameters (Delay_values); the
#     v0.4.1 option Use_ms_delay is now Displacement = Milliseconds.
#   - A result that cancels completely (below 1e-10 of the source peak)
#     is no longer amplified to full scale.
#   - "Zero spacing" is reported only for stages that have zeros.
#
# Changelog v0.4.1: visualization aligned to the AudioTools suite.
# Changelog v0.4: zero-padded FIR boundary; millisecond presets;
#   validation of delays, iterations and peak.
# Changelog v0.3: tail no longer silenced; millisecond mode.
# Changelog v0.2: modern syntax, visualization, play option.
# ============================================================

form Delay Array v0.5
    optionmenu Preset: 1
        option Default (2, 4, 8, 10)
        option Fine (2, 3, 5, 7)
        option Coarse (4, 8, 12, 16)
        option Extreme (2, 6, 12, 24)
        option Harmonic (2, 4, 8, 16)
        option Prime (2, 3, 5, 11)
        option Custom
        option Spectral Fracture
        option Resonant Lattice
        option Gestural Multiplication
        option Temporal Counterpoint
        option Fibonacci Interference
        option Binary Branching
        option Rhythmic Lattice
        option Self-Similar Cloud
        option Morphological Erosion
        option Emergent Polyphony
        option Memory and Anticipation
        option Multiscale Composition
        option Material-Driven Structure
        option Evolving Interference
        option Spatial Lineage
        option Temporal Expansion
    optionmenu Operation: 1
        option From preset
        option Difference
        option Addition
        option Alternating
        option Weighted
        option Stochastic
        option Evolving
        option Adaptive
    optionmenu Displacement: 1
        option From preset
        option File divisors
        option Milliseconds
        option Mixed scales (ms)
        option Binary
        option Fibonacci
        option Prime numbers
        option Repeated
        option Arithmetic
        option Irregular
        option Custom multiples
        option Random
        option Material-derived
    optionmenu Direction: 1
        option From preset
        option Anticipation (earlier)
        option Echo (later)
        option Alternating
        option Bidirectional
    optionmenu Timeline: 1
        option From preset
        option Original duration
        option Expanded
    optionmenu Final_result: 1
        option From preset
        option Final Cascade
        option Generational Mix
        option Temporal Evolution
        option Spatial Branching
    integer Number_of_iterations_(0=preset) 0
    integer Random_seed_(0=new) 0
    boolean Edit_parameters 0
    boolean Keep_intermediate_generations 0
    boolean Keep_individual_branches 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# === Check Input ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object"
endif
original = selected("Sound")
original_name$ = selected$("Sound")
totalSamples = Get number of samples
sampleRate = Get sampling frequency
duration = Get total duration
channels = Get number of channels
sourceStart = Get start time
sourcePeak = Get absolute extremum: 0, 0, "None"

if number_of_iterations < 0 or number_of_iterations > 8
    exitScript: "Number of iterations must be between 1 and 8 (0 = from preset)."
endif

# === Parameters ===
notes$ = ""
@presetValues
@menuChoices

# Keep Edit_parameters off for batch use: recent Praat versions end a
# script silently at a pause window when there is no GUI.
if edit_parameters
    repeat
        beginPause: "Delay Array parameters (" + presetName$ + ")"
            sentence: "Delay_values", delay_values$
            positive: "Base_unit", fixed$(base_unit, 4)
            optionmenu: "Base_unit_in", base_unit_in
                option: "milliseconds"
                option: "percent of the source duration"
            positive: "Shortest_delay_ms", string$(shortest_delay_ms)
            positive: "Longest_delay_ms", string$(longest_delay_ms)
            optionmenu: "Material_feature", material_feature
                option: "Onset intervals"
                option: "Energy-peak intervals"
                option: "Envelope periodicity"
                option: "Sounding and silent durations"
                option: "Distances between similar events"
            sentence: "Stage_weights", stage_weights$
            real: "Coefficient_spread", string$(coefficient_spread)
            positive: "Evolution_turns", string$(evolution_turns)
            optionmenu: "Adaptive_feature", adaptive_feature
                option: "Intensity"
                option: "Activity"
                option: "Onset density"
            positive: "Control_smoothing_ms", string$(control_smoothing_ms)
            sentence: "Generation_gains", generation_gains$
            positive: "Stereo_spread_dB", string$(stereo_spread_dB)
            positive: "Scale_peak", string$(scale_peak)
        clicked = endPause: "Cancel", "Standards", "OK", 3, 1
        if clicked = 2
            @presetValues
            @menuChoices
        endif
    until clicked <> 2
endif

if scale_peak <= 0 or scale_peak > 1
    exitScript: "Scale peak must be > 0 and <= 1."
endif
if coefficient_spread < 0 or coefficient_spread > 1
    exitScript: "Coefficient_spread must lie between 0 and 1."
endif

# === Seed ===
seedUsed = 0
if opMode = 5 or dispMode = 11
    seedUsed = abs(random_seed)
    if seedUsed = 0
        seedUsed = randomInteger(1, 999999)
    endif
    random_initializeWithSeedUnsafelyButPredictably (seedUsed)
endif

# === Plan: displacements, directions, coefficients, timeline ===
@planDisplacements
@planDirections
@planCoefficients
if seedUsed
    random_initializeSafelyAndUnpredictably ()
endif
if finalMode = 4 and channels > 2
    @note: "Spatial Branching needs a mono or stereo source; Final Cascade was used."
    finalMode = 1
endif
@planTimeline
@planBranches

# === Info: configuration before processing ===
@reportPlan

# === Processing ===
@prepareSource
@prepareControl
@runCascade

# === Final level (once, on the final Sound only) ===
selectObject: result
rawPeak = Get absolute extremum: 0, 0, "None"
resultPeak = Get absolute extremum: 0, 0, "Sinc70"
outputGain = 1
if resultPeak > 0 and rawPeak > 1e-10 * sourcePeak
    Scale peak: scale_peak
    scaledPeak = Get absolute extremum: 0, 0, "None"
    outputGain = scaledPeak / rawPeak
elsif sourcePeak > 0
    @note: "The branches cancel completely; the result is silent and was not amplified."
endif

keptGenerations = 0
keptBranches = 0
if keep_intermediate_generations
    @finishGenerations
endif
if keep_individual_branches
    @exportBranches
endif

if draw_visualization
    @drawFigure
endif

@cleanUp

# === Final Info ===
selectObject: result
appendInfoLine: ""
appendInfoLine: "=== Done ==="
appendInfoLine: "Raw peak ", fixed$(rawPeak, 4), ", output gain x", fixed$(outputGain, 4)
if keep_intermediate_generations or keep_individual_branches
    appendInfoLine: "Kept: ", keptGenerations, " intermediate generation(s), ", keptBranches, " branch object(s), all with the output gain above"
endif
if notes$ <> ""
    appendInfoLine: "Notes:"
    appendInfo: notes$
endif
appendInfoLine: "Created: ", selected$("Sound"), " (", fixed$(outDuration, 3), " s)"

if play_result
    Play
endif
selectObject: result

###############################################################################
# PARAMETERS
###############################################################################

procedure note: .text$
    notes$ = notes$ + "  - " + .text$ + newline$
endproc

procedure presetValues
    presetName$ = "Custom"
    p_op = 1
    p_disp = 1
    p_dir = 1
    p_time = 1
    p_final = 1
    p_iterations = 4
    divisors$ = "2 4 8 10"
    msValues$ = "3 5 7 11"
    mixed$ = "3 80 700 3000"
    multiples$ = "1 3 9 27 81"
    base_unit = 50
    base_unit_in = 1
    shortest_delay_ms = 20
    longest_delay_ms = 2000
    material_feature = 1
    stage_weights$ = "1 0.7"
    coefficient_spread = 0.7
    evolution_turns = 1
    adaptive_feature = 1
    control_smoothing_ms = 200
    generation_gains$ = "1"
    stereo_spread_dB = 24
    scale_peak = 0.99

    if preset = 1
        presetName$ = "Default"
        msValues$ = "2 4 8 10"
    elsif preset = 2
        presetName$ = "Fine"
        divisors$ = "2 3 5 7"
        msValues$ = divisors$
    elsif preset = 3
        presetName$ = "Coarse"
        divisors$ = "4 8 12 16"
        msValues$ = divisors$
    elsif preset = 4
        presetName$ = "Extreme"
        divisors$ = "2 6 12 24"
        msValues$ = divisors$
    elsif preset = 5
        presetName$ = "Harmonic"
        divisors$ = "2 4 8 16"
        msValues$ = divisors$
    elsif preset = 6
        presetName$ = "Prime"
        divisors$ = "2 3 5 11"
        msValues$ = divisors$

    elsif preset = 8
        # five unrelated millisecond displacements, sum then difference
        presetName$ = "SpectralFracture"
        p_op = 3
        p_disp = 2
        p_iterations = 5
        msValues$ = "1.3 2.9 4.7 7.9 12.1"
    elsif preset = 9
        # (1+z)(1+z^2)(1+z^4)... = 2^K equal pulses: peaks every 1/unit Hz
        presetName$ = "ResonantLattice"
        p_op = 2
        p_disp = 4
        p_iterations = 5
        base_unit = 2.5
        p_dir = 2
    elsif preset = 10
        presetName$ = "GesturalMultiplication"
        p_op = 4
        p_disp = 8
        base_unit = 70
        stage_weights$ = "1 0.75"
        p_dir = 2
        p_time = 2
    elsif preset = 11
        presetName$ = "TemporalCounterpoint"
        p_op = 2
        p_disp = 5
        p_iterations = 3
        base_unit = 9
        base_unit_in = 2
        p_dir = 3
    elsif preset = 12
        # 1+2=3, 2+3=5, 3+5=8: branches of opposite sign meet
        presetName$ = "FibonacciInterference"
        p_disp = 5
        p_iterations = 6
        base_unit = 40
        p_dir = 2
        p_time = 2
    elsif preset = 13
        # 2^K separate positions, signs in Thue-Morse order
        presetName$ = "BinaryBranching"
        p_disp = 4
        p_iterations = 5
        base_unit = 45
        p_dir = 2
        p_time = 2
    elsif preset = 14
        presetName$ = "RhythmicLattice"
        p_op = 3
        p_disp = 8
        base_unit = 125
        p_dir = 2
        p_time = 2
    elsif preset = 15
        presetName$ = "SelfSimilarCloud"
        p_op = 5
        p_disp = 10
        p_iterations = 5
        base_unit = 5
        p_dir = 4
        p_time = 2
    elsif preset = 16
        # equal displacements: binomial coefficients, ever stronger high-pass
        presetName$ = "MorphologicalErosion"
        p_disp = 7
        p_iterations = 8
        base_unit = 0.5
        p_final = 3
    elsif preset = 17
        presetName$ = "EmergentPolyphony"
        p_op = 4
        p_disp = 9
        base_unit = 110
        stage_weights$ = "1 0.9"
        p_dir = 4
        p_time = 2
    elsif preset = 18
        presetName$ = "MemoryAndAnticipation"
        p_op = 2
        p_disp = 6
        base_unit = 4
        base_unit_in = 2
        p_dir = 3
        p_final = 2
    elsif preset = 19
        presetName$ = "MultiscaleComposition"
        p_op = 3
        p_disp = 3
        p_dir = 2
        p_time = 2
    elsif preset = 20
        presetName$ = "MaterialDriven"
        p_disp = 12
        p_dir = 2
        p_time = 2
    elsif preset = 21
        presetName$ = "EvolvingInterference"
        p_op = 6
        p_disp = 3
        mixed$ = "2 7 23 60"
    elsif preset = 22
        presetName$ = "SpatialLineage"
        p_op = 2
        p_disp = 4
        p_iterations = 5
        base_unit = 60
        p_dir = 2
        p_time = 2
        p_final = 4
    elsif preset = 23
        presetName$ = "TemporalExpansion"
        p_op = 4
        p_disp = 4
        base_unit = 25
        base_unit_in = 2
        stage_weights$ = "1 0.85"
        p_dir = 2
        p_time = 2
    endif
endproc

# Menus other than "From preset" override the preset.
procedure menuChoices
    opMode = if operation > 1 then operation - 1 else p_op fi
    dispMode = if displacement > 1 then displacement - 1 else p_disp fi
    dirMode = if direction > 1 then direction - 1 else p_dir fi
    timeMode = if timeline > 1 then timeline - 1 else p_time fi
    finalMode = if final_result > 1 then final_result - 1 else p_final fi
    iterations = if number_of_iterations > 0 then number_of_iterations else p_iterations fi
    delay_values$ = divisors$
    if dispMode = 2
        delay_values$ = msValues$
    elsif dispMode = 3
        delay_values$ = mixed$
    elsif dispMode >= 4
        delay_values$ = multiples$
    endif

    opName$[1] = "Difference"
    opName$[2] = "Addition"
    opName$[3] = "Alternating"
    opName$[4] = "Weighted"
    opName$[5] = "Stochastic"
    opName$[6] = "Evolving"
    opName$[7] = "Adaptive"
    dispName$[1] = "file divisor"
    dispName$[2] = "milliseconds"
    dispName$[3] = "mixed scales"
    dispName$[4] = "binary"
    dispName$[5] = "Fibonacci"
    dispName$[6] = "prime numbers"
    dispName$[7] = "repeated"
    dispName$[8] = "arithmetic"
    dispName$[9] = "irregular"
    dispName$[10] = "custom multiples"
    dispName$[11] = "random"
    dispName$[12] = "material-derived"
    dispTag$[1] = "div"
    dispTag$[2] = "ms"
    dispTag$[3] = "mixed"
    dispTag$[4] = "binary"
    dispTag$[5] = "fibonacci"
    dispTag$[6] = "primes"
    dispTag$[7] = "repeated"
    dispTag$[8] = "arithmetic"
    dispTag$[9] = "irregular"
    dispTag$[10] = "custom"
    dispTag$[11] = "random"
    dispTag$[12] = "material"
    dirName$[1] = "anticipation"
    dirName$[2] = "echo"
    dirName$[3] = "alternating"
    dirName$[4] = "bidirectional"
    finalName$[1] = "Final Cascade"
    finalName$[2] = "Generational Mix"
    finalName$[3] = "Temporal Evolution"
    finalName$[4] = "Spatial Branching"
endproc

# Numbers in a text field, separated by spaces, commas or semicolons.
procedure readNumbers: .text$, .field$
    .rest$ = replace_regex$(.text$, "[,;\t ]+", " ", 0) + " "
    .n = 0
    .v# = zero#(64)
    while length(.rest$) > 0 and .n < 64
        .cut = index(.rest$, " ")
        .item$ = left$(.rest$, .cut - 1)
        .left = length(.rest$) - .cut
        if .left > 0
            .rest$ = right$(.rest$, .left)
        else
            .rest$ = ""
        endif
        if .item$ <> ""
            .value = number(.item$)
            if .value = undefined
                exitScript: .field$, " contains something that is not a number: ", .item$
            endif
            .n = .n + 1
            .v#[.n] = .value
        endif
    endwhile
endproc

# max() and min() of a vector need a newer Praat than the rest of this script
procedure extremes: .v#
    .low = .v#[1]
    .high = .v#[1]
    for .i from 2 to size(.v#)
        .low = min(.low, .v#[.i])
        .high = max(.high, .v#[.i])
    endfor
endproc

###############################################################################
# PLAN
###############################################################################

procedure planDisplacements
    delaySamples# = zero#(iterations)
    stageValue# = zero#(iterations)
    unitMs = base_unit
    if base_unit_in = 2
        unitMs = base_unit / 100 * duration * 1000
    endif
    lowMs = min(shortest_delay_ms, longest_delay_ms)
    highMs = max(shortest_delay_ms, longest_delay_ms)

    if dispMode <= 3 or dispMode = 10
        @readNumbers: delay_values$, "Delay_values"
        if readNumbers.n < iterations
            exitScript: "Delay_values has ", readNumbers.n, " value(s) (", delay_values$, "), but ", iterations, " iterations are requested. Add values in Edit_parameters or use fewer iterations."
        endif
        for .k from 1 to iterations
            stageValue#[.k] = readNumbers.v#[.k]
            if stageValue#[.k] <= 0
                exitScript: "Delay_values must be positive; found ", stageValue#[.k], "."
            endif
        endfor
    elsif dispMode = 4
        for .k from 1 to iterations
            stageValue#[.k] = 2 ^ (.k - 1)
        endfor
    elsif dispMode = 5
        stageValue#[1] = 1
        if iterations > 1
            stageValue#[2] = 2
        endif
        for .k from 3 to iterations
            stageValue#[.k] = stageValue#[.k - 1] + stageValue#[.k - 2]
        endfor
    elsif dispMode = 6
        @readNumbers: "2 3 5 7 11 13 17 19", ""
        for .k from 1 to iterations
            stageValue#[.k] = readNumbers.v#[.k]
        endfor
    elsif dispMode = 7
        for .k from 1 to iterations
            stageValue#[.k] = 1
        endfor
    elsif dispMode = 8
        for .k from 1 to iterations
            stageValue#[.k] = .k
        endfor
    elsif dispMode = 9
        # every sum of a selection of these is different
        @readNumbers: "1 4 6 13 27 52 105 211", ""
        for .k from 1 to iterations
            stageValue#[.k] = readNumbers.v#[.k]
        endfor
    elsif dispMode = 11
        for .k from 1 to iterations
            stageValue#[.k] = exp(randomUniform(ln(lowMs), ln(highMs)))
        endfor
    else
        @materialDelays
    endif

    for .k from 1 to iterations
        if dispMode = 1
            if stageValue#[.k] <= 1
                exitScript: "Active divisors must be > 1 so the delay is shorter than the Sound."
            endif
            delaySamples#[.k] = floor(totalSamples / stageValue#[.k])
        elsif dispMode >= 4 and dispMode <= 10
            delaySamples#[.k] = round(stageValue#[.k] * unitMs / 1000 * sampleRate)
        else
            delaySamples#[.k] = round(stageValue#[.k] / 1000 * sampleRate)
        endif
        delaySamples#[.k] = max(1, delaySamples#[.k])
    endfor

    # In the original duration a displacement must leave some overlap.
    if timeMode = 1
        @extremes: delaySamples#
        .longest = extremes.high
        if .longest >= totalSamples and (dispMode = 1 or dispMode = 2) and preset <= 7
            exitScript: "A delay (", fixed$(.longest / sampleRate * 1000, 1), " ms) is as long as or longer than the Sound. Use shorter delays or the Expanded timeline."
        endif
        .limit = max(1, floor(totalSamples / 2))
        if .longest > .limit and dispMode >= 4 and dispMode <= 10
            # keep the proportions of the structure
            for .k from 1 to iterations
                delaySamples#[.k] = max(1, round(delaySamples#[.k] * .limit / .longest))
            endfor
            @note: "Displacements scaled by " + fixed$(.limit / .longest, 4) + " so that the longest is half of this short Sound; proportions kept."
        elsif .longest > .limit and (dispMode >= 3 or (dispMode = 2 and preset > 7))
            .changed = 0
            for .k from 1 to iterations
                while delaySamples#[.k] > .limit
                    delaySamples#[.k] = max(1, round(delaySamples#[.k] / 2))
                    .changed = 1
                endwhile
            endfor
            if .changed
                @note: "Displacements longer than half of this Sound were halved until they fit."
            endif
        elsif .longest >= totalSamples
            exitScript: "A delay (", fixed$(.longest / sampleRate * 1000, 1), " ms) is as long as or longer than the Sound. Use shorter delays or the Expanded timeline."
        endif
    endif
endproc

# signs#: +1 = copy taken from the future (heard earlier), -1 = later
procedure planDirections
    signs# = zero#(iterations)
    if dirMode < 4
        for .k from 1 to iterations
            signs#[.k] = 1
            if dirMode = 2 or (dirMode = 3 and .k mod 2 = 0)
                signs#[.k] = -1
            endif
        endfor
    else
        .running = 0
        for .turn from 1 to iterations
            .largest = 0
            for .k from 1 to iterations
                if signs#[.k] = 0
                    if .largest = 0
                        .largest = .k
                    elsif delaySamples#[.k] > delaySamples#[.largest]
                        .largest = .k
                    endif
                endif
            endfor
            signs#[.largest] = if .running > 0 then -1 else 1 fi
            .running = .running + signs#[.largest] * delaySamples#[.largest]
        endfor
    endif
endproc

# coefA#, coefB#: stationary part. timeVarying: b is multiplied by a
# control function of time (coefB# is then 1).
procedure planCoefficients
    coefA# = zero#(iterations)
    coefB# = zero#(iterations)
    timeVarying = (opMode >= 6)
    if opMode = 4
        @readNumbers: stage_weights$, "Stage_weights"
        .pairs = floor(readNumbers.n / 2)
        if readNumbers.n < 2 or readNumbers.n mod 2 = 1
            exitScript: "Stage_weights needs pairs of numbers: a b (all stages) or a b; a b; ... Found: ", stage_weights$
        endif
    endif
    for .k from 1 to iterations
        coefA#[.k] = 1
        coefB#[.k] = 1
        if opMode = 1 or (opMode = 3 and .k mod 2 = 0)
            coefA#[.k] = -1
        elsif opMode = 4
            # a shorter list is repeated
            .pair = (.k - 1) mod .pairs
            coefA#[.k] = readNumbers.v#[2 * .pair + 1]
            coefB#[.k] = readNumbers.v#[2 * .pair + 2]
            if coefA#[.k] = 0 and coefB#[.k] = 0
                exitScript: "Stage_weights: both weights of stage ", .k, " are zero."
            endif
        elsif opMode = 5
            .low = max(0.1, 1 - coefficient_spread)
            coefA#[.k] = randomUniform(.low, 1)
            if randomInteger(0, 1)
                coefA#[.k] = -coefA#[.k]
            endif
            coefB#[.k] = randomUniform(.low, 1)
            if randomInteger(0, 1)
                coefB#[.k] = -coefB#[.k]
            endif
        endif
    endfor

    # expected gain for material without correlation between the branches;
    # the mean square of cos() over whole or half turns is 1/2
    modelGain# = zero#(iterations)
    .g = 1
    for .k from 1 to iterations
        .bb = coefB#[.k] ^ 2
        if timeVarying
            .bb = 0.5
        endif
        .g = .g * sqrt(coefA#[.k] ^ 2 + .bb)
        modelGain#[.k] = .g
    endfor

    # Generational Mix weights
    mixWeights# = zero#(iterations)
    @readNumbers: generation_gains$, "Generation_gains"
    for .k from 1 to iterations
        mixWeights#[.k] = 1
        if readNumbers.n > 0
            mixWeights#[.k] = readNumbers.v#[min(.k, readNumbers.n)]
        endif
    endfor

    # Spatial Branching: factors of the left channel; right = 1 / left
    spreadA# = zero#(iterations)
    for .k from 1 to iterations
        spreadA#[.k] = 1
        if finalMode = 4
            spreadA#[.k] = 10 ^ (stereo_spread_dB / 2 ^ .k / 40)
        endif
    endfor
endproc

# Room before and after the source for every branch, also those that
# leave the source range at an intermediate stage.
procedure planTimeline
    padBefore = 0
    padAfter = 0
    if timeMode = 2
        for .k from 1 to iterations
            if signs#[.k] > 0
                padBefore = padBefore + delaySamples#[.k]
            else
                padAfter = padAfter + delaySamples#[.k]
            endif
        endfor
    endif
    outSamples = totalSamples + padBefore + padAfter
    outDuration = outSamples / sampleRate
    outStart = sourceStart - padBefore / sampleRate
    outEnd = outStart + outDuration
    if outDuration > 3600
        exitScript: "The expanded timeline would last ", fixed$(outDuration, 0), " s; the limit is 3600 s. Use shorter displacements or fewer iterations."
    endif
endproc

# All 2^K branches as numbers only (no Sounds). shift < 0 = earlier.
procedure planBranches
    pathCount = 2 ^ iterations
    pathShift# = zero#(pathCount)
    pathCoef# = zero#(pathCount)
    pathPlace# = zero#(pathCount)
    placeCount = 0
    placeShift# = zero#(pathCount)
    placeCoef# = zero#(pathCount)
    placePaths# = zero#(pathCount)
    cancelled = 0
    outside = 0
    coincident = 0
    for .j from 1 to pathCount
        .c = 1
        .t = 0
        for .k from 1 to iterations
            if floor((.j - 1) / 2 ^ (.k - 1)) mod 2
                .t = .t - signs#[.k] * delaySamples#[.k]
                .c = .c * coefB#[.k]
            else
                .c = .c * coefA#[.k]
            endif
        endfor
        pathShift#[.j] = .t
        pathCoef#[.j] = .c
        .place = 0
        for .p from 1 to placeCount
            if placeShift#[.p] = .t
                .place = .p
            endif
        endfor
        if .place = 0
            placeCount = placeCount + 1
            .place = placeCount
            placeShift#[.place] = .t
        endif
        placeCoef#[.place] = placeCoef#[.place] + .c
        placePaths#[.place] = placePaths#[.place] + 1
        pathPlace#[.j] = .place
    endfor
    for .p from 1 to placeCount
        if placePaths#[.p] > 1
            coincident = coincident + 1
        endif
        if abs(placeCoef#[.p]) < 1e-12
            cancelled = cancelled + 1
        endif
        if timeMode = 1 and abs(placeShift#[.p]) >= totalSamples
            outside = outside + 1
        endif
    endfor
endproc

###############################################################################
# MATERIAL ANALYSIS  (envelope at 200 Hz, dB re loudest moment, mean over
# the channels, so that stereo material is not weakened by a mono sum)
###############################################################################

procedure envelopeOf: .sound
    selectObject: .sound
    .from = Get start time
    .to = Get end time
    .work = Copy: "work"
    Formula: "self ^ 2"
    .mono = Convert to mono
    if sampleRate > 200
        env_fine = Filter (pass Hann band): 0, 40, 20
    else
        env_fine = Copy: "fine"
    endif
    env_max = Get maximum: 0, 0, "None"
    .id = Create Sound from formula: "envelope", 1, .from - 0.02, .to + 0.02, 200, "-80"
    .silent = 1
    if env_max > 0
        .silent = 0
        Formula: "10 * log10(max(1e-8, object(env_fine, x) / env_max))"
    endif
    removeObject: .work, .mono, env_fine
    selectObject: .id
endproc

# Onsets: the envelope rises by more than 6 dB within 30 ms and reaches
# -30 dB re the loudest moment; strongest rise within 60 ms.
procedure findOnsets: .envelope
    env_id = .envelope
    selectObject: .envelope
    .rise = Copy: "rise"
    .n = Get number of samples
    Formula: "if col > 5 and col < ncol - 1 then if object[env_id, 1, col + 1] > -30 then max(0, object[env_id, 1, col + 1] - object[env_id, 1, col - 5]) else 0 fi else 0 fi"
    .time# = zero#(2000)
    .count = 0
    .last = -100
    for .i from 1 to .n
        .v = Get value at sample number: 1, .i
        if .v > 6 and .i - .last > 12 and .count < 2000
            # strongest rise in the next 60 ms
            .best = .i
            .bestV = .v
            for .m from .i + 1 to min(.n, .i + 12)
                .w = Get value at sample number: 1, .m
                if .w > .bestV
                    .best = .m
                    .bestV = .w
                endif
            endfor
            .count = .count + 1
            .time#[.count] = Get time from sample number: .best
            .last = .best
        endif
    endfor
    removeObject: .rise
endproc

procedure addCandidate: .ms, .strength
    if .ms >= lowMs and .ms <= highMs and candidateCount < 4000
        candidateCount = candidateCount + 1
        candidate#[candidateCount] = .ms
        strength#[candidateCount] = .strength
    endif
endproc

procedure materialDelays
    candidate# = zero#(4000)
    strength# = zero#(4000)
    candidateCount = 0
    materialFound = 0
    material$ = ""
    ranked = 0
    @envelopeOf: original
    .env = envelopeOf.id
    if envelopeOf.silent = 0
        if material_feature = 1
            material$ = "onset intervals"
            @findOnsets: .env
            .count = findOnsets.count
            for .i from 1 to .count - 1
                @addCandidate: 1000 * (findOnsets.time#[.i + 1] - findOnsets.time#[.i]), 1
            endfor
            # few neighbours: also distances between more distant onsets
            if candidateCount < iterations
                for .i from 1 to min(60, .count)
                    for .m from .i + 2 to min(60, .count)
                        @addCandidate: 1000 * (findOnsets.time#[.m] - findOnsets.time#[.i]), 1
                    endfor
                endfor
            endif
            materialDetail$ = string$(.count) + " onsets"
        elsif material_feature = 2
            material$ = "energy-peak intervals"
            selectObject: .env
            .smooth = Copy: "smooth"
            Formula: "10 ^ (self / 10)"
            # moving average of 45 ms, three times: no ringing, unlike a filter
            for .turn from 1 to 3
                env_id = Copy: "copy"
                selectObject: .smooth
                Formula: "(object[env_id, 1, col - 4] + object[env_id, 1, col - 3] + object[env_id, 1, col - 2] + object[env_id, 1, col - 1] + object[env_id, 1, col] + object[env_id, 1, col + 1] + object[env_id, 1, col + 2] + object[env_id, 1, col + 3] + object[env_id, 1, col + 4]) / 9"
                removeObject: env_id
                selectObject: .smooth
            endfor
            Formula: "10 * log10(max(1e-8, self))"
            .top = Get maximum: 0, 0, "None"
            .n = Get number of samples
            .lastT = undefined
            .peaks = 0
            .valley = 1000
            .highest = -1000
            .highestAt = 1
            # a peak rises and falls by at least 3 dB, within 25 dB of the top
            for .i from 1 to .n
                .v = Get value at sample number: 1, .i
                if .v < .valley
                    .valley = .v
                    .highest = .v
                    .highestAt = .i
                elsif .v > .highest
                    .highest = .v
                    .highestAt = .i
                endif
                if .highest >= .valley + 3 and .v < .highest - 3
                    if .highest > .top - 25
                        .t = Get time from sample number: .highestAt
                        .peaks = .peaks + 1
                        if .lastT <> undefined
                            @addCandidate: 1000 * (.t - .lastT), 1
                        endif
                        .lastT = .t
                    endif
                    .valley = .v
                    .highest = .v
                    .highestAt = .i
                endif
            endfor
            removeObject: .smooth
            materialDetail$ = string$(.peaks) + " energy peaks"
        elsif material_feature = 3
            material$ = "envelope periodicity"
            ranked = 1
            selectObject: .env
            .flat = Copy: "flat"
            Formula: "max(self, -40)"
            Subtract mean
            .ac = Autocorrelate: "sum", "zero"
            .zero = Get value at time: 1, 0, "Nearest"
            .lag = 0.005 * ceiling(lowMs / 5)
            .end = min(highMs / 1000, 0.9 * duration)
            .peaks = 0
            if .zero > 0
                .a = Get value at time: 1, .lag - 0.005, "Nearest"
                .b = Get value at time: 1, .lag, "Nearest"
                while .lag < .end
                    .c = Get value at time: 1, .lag + 0.005, "Nearest"
                    # correct for the shrinking overlap
                    .r = .b / .zero * duration / (duration - .lag)
                    if .b > .a and .b >= .c and .r > 0.1
                        @addCandidate: 1000 * .lag, .r
                        .peaks = .peaks + 1
                    endif
                    .a = .b
                    .b = .c
                    .lag = .lag + 0.005
                endwhile
            endif
            removeObject: .flat, .ac
            materialDetail$ = string$(.peaks) + " periodicity peaks"
        elsif material_feature = 4
            material$ = "sounding and silent durations"
            selectObject: .env
            .n = Get number of samples
            .state = -1
            .since = 1
            .pending = 0
            .regions = 0
            # a change counts when it lasts 50 ms, so that brief dips and
            # flutter around the threshold do not split a region
            for .i from 1 to .n
                .v = Get value at sample number: 1, .i
                .now = (.v > -30)
                if .state = -1
                    .state = .now
                elsif .now = .state
                    .pending = 0
                else
                    .pending = .pending + 1
                    if .pending = 10
                        # the silence before the first sound is not a region
                        if .regions > 0 or .state = 1
                            @addCandidate: 5 * (.i - 9 - .since), 1
                            .regions = .regions + 1
                        endif
                        .state = .now
                        .since = .i - 9
                        .pending = 0
                    endif
                endif
            endfor
            materialDetail$ = string$(.regions) + " regions"
        else
            material$ = "distances between similar events"
            ranked = 1
            @findOnsets: .env
            .count = min(40, findOnsets.count)
            materialDetail$ = string$(.count) + " events compared"
            if .count > 1 and sampleRate >= 4000 and duration > 0.1
                selectObject: original
                .mono = Convert to mono
                .mfcc = To MFCC: 12, 0.015, 0.005, 100, 100, 0
                .frames = Get number of frames
                .shape## = zero##(.count, 12)
                for .i from 1 to .count
                    selectObject: .mfcc
                    .first = Get frame number from time: findOnsets.time#[.i]
                    .first = max(1, min(.frames, round(.first)))
                    .used = min(.frames, .first + 19) - .first + 1
                    for .f from .first to .first + .used - 1
                        for .c from 1 to 12
                            .v = Get value in frame: .f, .c
                            if .v <> undefined
                                .shape##[.i, .c] = .shape##[.i, .c] + .v / .used
                            endif
                        endfor
                    endfor
                endfor
                for .i from 1 to .count - 1
                    for .m from .i + 1 to .count
                        .d = 0
                        for .c from 1 to 12
                            .d = .d + (.shape##[.i, .c] - .shape##[.m, .c]) ^ 2
                        endfor
                        @addCandidate: 1000 * (findOnsets.time#[.m] - findOnsets.time#[.i]), -sqrt(.d)
                    endfor
                endfor
                removeObject: .mono, .mfcc
            endif
        endif
    else
        materialDetail$ = "silent source"
    endif
    removeObject: .env

    # Selection. Ranked features: strongest first, at least 5% apart.
    # Others: evenly spaced positions in the sorted list, i.e. short,
    # middle and long intervals of this Sound.
    .chosen# = zero#(iterations)
    if candidateCount > 0
        if ranked
            .used# = zero#(candidateCount)
            .more = 1
            while .more and materialFound < iterations
                .best = 0
                for .i from 1 to candidateCount
                    if .used#[.i] = 0
                        if .best = 0
                            .best = .i
                        elsif strength#[.i] > strength#[.best]
                            .best = .i
                        endif
                    endif
                endfor
                if .best = 0
                    .more = 0
                else
                    .used#[.best] = 1
                    .new = 1
                    for .k from 1 to materialFound
                        if abs(candidate#[.best] / .chosen#[.k] - 1) < 0.05
                            .new = 0
                        endif
                    endfor
                    if .new
                        materialFound = materialFound + 1
                        .chosen#[materialFound] = candidate#[.best]
                    endif
                endif
            endwhile
        else
            .list# = zero#(candidateCount)
            for .i from 1 to candidateCount
                .list#[.i] = candidate#[.i]
            endfor
            .list# = sort#(.list#)
            materialFound = min(iterations, candidateCount)
            for .k from 1 to materialFound
                .chosen#[.k] = .list#[round((.k - 0.5) / materialFound * candidateCount + 0.5)]
            endfor
        endif
    endif
    materialDetail$ = materialDetail$ + ", " + string$(candidateCount) + " usable values"

    # Fallback: missing values are fractions of the source duration
    if materialFound < iterations
        for .k from materialFound + 1 to iterations
            .chosen#[.k] = 1000 * duration / (2 + .k)
        endfor
        @note: "Material-derived: only " + string$(materialFound) + " of " + string$(iterations) + " displacements could be measured (" + materialDetail$ + "); the others are 1/" + string$(materialFound + 3) + ", ... of the source duration."
    endif
    stageValue# = sort#(.chosen#)
endproc

###############################################################################
# PROCESSING
###############################################################################

# The source on its final timeline; the original is never touched.
procedure prepareSource
    outChannels = channels
    if finalMode = 4 and channels = 1
        outChannels = 2
    endif
    if timeMode = 1 and outChannels = channels
        selectObject: original
        base = Copy: "base"
    else
        base = Create Sound from formula: "base", outChannels, outStart, outEnd, sampleRate, "0"
        Formula: "object[original, min(row, channels), col - padBefore]"
    endif
    selectObject: base
    outSamples = Get number of samples
endproc

# Control function c(t), 0..1, of Adaptive (0 where the source is silent)
procedure prepareControl
    control = 0
    if opMode = 6
        varB$ = " * cos(pi * evolution_turns * (col - 0.5) / ncol)"
    elsif opMode = 7
        varB$ = " * (1 - 2 * object(control, x))"
        @envelopeOf: base
        .env = envelopeOf.id
        if adaptive_feature = 1
            # -40 dB .. loudest moment
            Formula: "max(0, 1 + self / 40)"
        elsif adaptive_feature = 2
            # speed of envelope change above -50 dB
            Formula: "max(self, -50)"
            env_id = Copy: "copy"
            selectObject: .env
            Formula: "if col > 2 and col < ncol - 1 then abs(object[env_id, 1, col + 2] - object[env_id, 1, col - 2]) else 0 fi"
            removeObject: env_id
        else
            @findOnsets: .env
            selectObject: .env
            Formula: "0"
            .sigma = max(0.05, control_smoothing_ms / 1000)
            for .i from 1 to findOnsets.count
                onset_time = findOnsets.time#[.i]
                onset_width = .sigma
                Formula: "self + exp(-0.5 * ((x - onset_time) / onset_width) ^ 2)"
            endfor
        endif
        selectObject: .env
        .cut = max(0.2, min(40, 500 / control_smoothing_ms))
        control = Filter (pass Hann band): 0, .cut, .cut / 2
        Formula: "max(0, self)"
        .top = Get maximum: 0, 0, "None"
        if .top > 0
            control_top = .top
            Formula: "min(1, self / control_top)"
        else
            @note: "Adaptive: the source has no measurable " + adaptiveName$[adaptive_feature] + "; all stages accumulate (b = +1)."
        endif
        removeObject: .env
    else
        varB$ = ""
    endif
endproc

# One stage: a new Sound from the finished Sound .input. .direct and
# .displaced (0 or 1) select the branches; the cascade uses both.
procedure stage: .input, .k, .direct, .displaced
    stageInput = .input
    stageShift = signs#[.k] * delaySamples#[.k]
    aLeft = .direct * coefA#[.k] * spreadA#[.k]
    aRight = .direct * coefA#[.k] / spreadA#[.k]
    bLeft = .displaced * coefB#[.k] / spreadA#[.k]
    bRight = .displaced * coefB#[.k] * spreadA#[.k]
    selectObject: .input
    .id = Copy: "stage"
    if finalMode = 4
        Formula: "(if row = 1 then bLeft else bRight fi)" + varB$ + " * object[stageInput, row, col + stageShift] + (if row = 1 then aLeft else aRight fi) * self"
    else
        Formula: "bLeft" + varB$ + " * object[stageInput, row, col + stageShift] + aLeft * self"
    endif
endproc

procedure runCascade
    generation# = zero#(iterations)
    .current = base
    if finalMode = 2 or finalMode = 3
        selectObject: base
        mix = Copy: "mix"
        if finalMode = 2
            Formula: "0"
        else
            Formula: "self * cos(pi / 2 * min(1, (col - 0.5) / ncol * iterations)) ^ 2"
        endif
    endif
    for .k from 1 to iterations
        @stage: .current, .k, 1, 1
        .next = stage.id
        if finalMode = 2
            gen_id = .next
            gen_gain = mixWeights#[.k] / modelGain#[.k]
            selectObject: mix
            Formula: "self + gen_gain * object[gen_id, row, col]"
        elsif finalMode = 3
            # weight 1 at position k / K of the timeline
            gen_id = .next
            gen_gain = 1 / modelGain#[.k]
            gen_k = .k
            selectObject: mix
            Formula: "self + gen_gain * cos(pi / 2 * min(1, abs((col - 0.5) / ncol * iterations - gen_k))) ^ 2 * object[gen_id, row, col]"
        endif
        if .k > 1 and keep_intermediate_generations = 0
            removeObject: .current
        elsif .k > 1
            generation#[.k - 1] = .current
        endif
        .current = .next
    endfor
    if finalMode = 2 or finalMode = 3
        if keep_intermediate_generations
            # here the last stage is not the final Sound
            generation#[iterations] = .current
        else
            removeObject: .current
        endif
        result = mix
    else
        result = .current
    endif
    outName$ = original_name$ + "_delayArray_" + presetName$ + "_" + dispTag$[dispMode]
    selectObject: result
    Rename: outName$
endproc

procedure finishGenerations
    for .k from 1 to iterations
        if generation#[.k]
            selectObject: generation#[.k]
            Formula: "self * outputGain"
            Rename: outName$ + "_gen" + string$(.k)
            keptGenerations = keptGenerations + 1
        endif
    endfor
endproc

# Every path is computed with the stages of the cascade itself, one
# branch per stage, so boundaries and time-varying weights are included.
procedure exportBranches
    .limit = 32
    .megabytes = (pathCount + coincident) * outSamples * outChannels * 8 / 1e6
    if finalMode = 2 or finalMode = 3
        @note: "Branches were not kept: they belong to the last stage, and " + finalName$[finalMode] + " mixes several stages. Use Final Cascade or Spatial Branching."
    elsif pathCount > .limit
        @note: "Branches were not kept: " + string$(pathCount) + " paths; the limit is " + string$(.limit) + " (5 iterations)."
    elsif .megabytes > 2000
        @note: "Branches were not kept: they would need about " + fixed$(.megabytes, 0) + " MB; the limit is 2000 MB."
    else
        .sum# = zero#(placeCount)
        .skipped = 0
        for .j from 1 to pathCount
            .current = base
            for .k from 1 to iterations
                .bit = floor((.j - 1) / 2 ^ (.k - 1)) mod 2
                @stage: .current, .k, 1 - .bit, .bit
                if .k > 1
                    removeObject: .current
                endif
                .current = stage.id
            endfor
            selectObject: .current
            Formula: "self * outputGain"
            .p = pathPlace#[.j]
            if placePaths#[.p] > 1
                if .sum#[.p] = 0
                    .sum#[.p] = Copy: "sum"
                else
                    path_id = .current
                    selectObject: .sum#[.p]
                    Formula: "self + object[path_id, row, col]"
                endif
            endif
            @branchName: pathShift#[.j]
            if timeVarying
                .coef$ = "_varying"
            else
                .coef$ = "_c" + fixed$(pathCoef#[.j], 2)
            endif
            selectObject: .current
            .peak = Get absolute extremum: 0, 0, "None"
            if .peak > 0
                .index$ = string$(.j)
                if .j < 10
                    .index$ = "0" + .index$
                endif
                Rename: outName$ + "_path" + .index$ + branchName.shift$ + .coef$
                keptBranches = keptBranches + 1
            else
                removeObject: .current
                .skipped = .skipped + 1
            endif
        endfor
        .cancelledHere = 0
        for .p from 1 to placeCount
            if .sum#[.p]
                selectObject: .sum#[.p]
                .peak = Get absolute extremum: 0, 0, "None"
                if .peak > 1e-10 * sourcePeak * outputGain
                    @branchName: placeShift#[.p]
                    .coef$ = "_varying"
                    if timeVarying = 0
                        .coef$ = "_c" + fixed$(placeCoef#[.p], 2)
                    endif
                    selectObject: .sum#[.p]
                    Rename: outName$ + "_sum" + string$(placePaths#[.p]) + "paths" + branchName.shift$ + .coef$
                    keptBranches = keptBranches + 1
                else
                    removeObject: .sum#[.p]
                    .cancelledHere = .cancelledHere + 1
                endif
            endif
        endfor
        if .skipped > 0
            @note: string$(.skipped) + " path(s) are silent (displaced out of the Sound) and were not kept."
        endif
        if .cancelledHere > 0
            @note: string$(.cancelledHere) + " position(s) where coincident paths cancel have no combined Sound."
        endif
        @note: "The path Sounds add up to the final Sound; the sum Sounds repeat paths that meet and must not be added again."
    endif
endproc

procedure branchName: .samples
    .ms = abs(.samples) / sampleRate * 1000
    if .samples < 0
        .shift$ = "_earlier" + fixed$(.ms, 1) + "ms"
    elsif .samples > 0
        .shift$ = "_later" + fixed$(.ms, 1) + "ms"
    else
        .shift$ = "_inplace"
    endif
endproc

procedure cleanUp
    removeObject: base
    if control
        removeObject: control
    endif
endproc

###############################################################################
# REPORT
###############################################################################

procedure reportPlan
    adaptiveName$[1] = "intensity"
    adaptiveName$[2] = "activity"
    adaptiveName$[3] = "onset density"
    writeInfoLine: "=== Delay Array v0.5 ==="
    appendInfoLine: "Source: ", original_name$, " (", fixed$(duration, 2), " s, ", sampleRate, " Hz, ", channels, " channel(s))"
    appendInfoLine: "Preset: ", presetName$
    .changed$ = ""
    if preset <> 7
        if opMode <> p_op
            .changed$ = .changed$ + " operation"
        endif
        if dispMode <> p_disp
            .changed$ = .changed$ + " displacement"
        endif
        if dirMode <> p_dir
            .changed$ = .changed$ + " direction"
        endif
        if timeMode <> p_time
            .changed$ = .changed$ + " timeline"
        endif
        if finalMode <> p_final
            .changed$ = .changed$ + " final-result"
        endif
        if iterations <> p_iterations
            .changed$ = .changed$ + " iterations"
        endif
        if .changed$ <> ""
            appendInfoLine: "  changed against the preset:", .changed$
        endif
    endif
    opText$ = opName$[opMode]
    if opMode = 7
        opText$ = opText$ + " (" + adaptiveName$[adaptive_feature] + ")"
    endif
    timeName$ = "original duration"
    if timeMode = 2
        timeName$ = "expanded"
    endif
    appendInfoLine: "Operation: ", opText$, "   Displacement: ", dispName$[dispMode], "   Direction: ", dirName$[dirMode]
    appendInfoLine: "Timeline: ", timeName$, "   Final result: ", finalName$[finalMode]
    if dispMode >= 4 and dispMode <= 10
        appendInfoLine: "Base unit: ", fixed$(unitMs, 3), " ms"
    elsif dispMode = 12
        appendInfoLine: "Measured: ", material$, " (", materialDetail$, ")"
    endif
    if seedUsed
        appendInfoLine: "Random seed: ", seedUsed
    endif
    appendInfoLine: ""
    appendInfoLine: "Stage  value  displacement  heard  a  b  zeros of this stage alone"
    for .k from 1 to iterations
        .ms = delaySamples#[.k] / sampleRate * 1000
        .heard$ = "earlier"
        if signs#[.k] < 0
            .heard$ = "later"
        endif
        .b$ = fixed$(coefB#[.k], 3)
        if opMode = 6
            .b$ = "cos(t)"
        elsif opMode = 7
            .b$ = "1-2c(t)"
        endif
        @stageZeros: .k
        appendInfoLine: "  ", .k, "  ", fixed$(stageValue#[.k], 3), "  ", fixed$(.ms, 3), " ms (", delaySamples#[.k], " samples)  ", .heard$, "  ", fixed$(coefA#[.k], 3), "  ", .b$, "  ", stageZeros.text$
    endfor
    appendInfoLine: ""
    if timeVarying
        appendInfoLine: "Whole cascade: time-varying, no fixed impulse response; ", pathCount, " branches at ", placeCount, " positions."
    else
        appendInfoLine: "Whole cascade: ", pathCount, " branches at ", placeCount, " positions; ", coincident, " shared by several branches, ", cancelled, " cancelled exactly."
        if outside > 0
            appendInfoLine: "  ", outside, " position(s) lie outside the original duration and are not heard."
        endif
    endif
    if timeMode = 2
        appendInfoLine: "Expanded timeline: ", fixed$(padBefore / sampleRate, 3), " s before + ", fixed$(duration, 3), " s + ", fixed$(padAfter / sampleRate, 3), " s after = ", fixed$(outDuration, 3), " s"
        if padBefore > 0
            appendInfoLine: "  The result starts at ", fixed$(outStart, 3), " s, so that the source keeps its position in time."
        endif
    endif
endproc

procedure stageZeros: .k
    .spacing = sampleRate / delaySamples#[.k]
    .text$ = "none"
    if timeVarying
        .text$ = "vary with time"
    elsif abs(abs(coefA#[.k]) - abs(coefB#[.k])) < 1e-12
        if coefA#[.k] * coefB#[.k] < 0
            .text$ = "0 Hz and every " + fixed$(.spacing, 2) + " Hz"
        elsif .spacing / 2 > sampleRate / 2
            .text$ = "none below Nyquist"
        else
            .text$ = fixed$(.spacing / 2, 2) + " Hz, then every " + fixed$(.spacing, 2) + " Hz"
        endif
    endif
endproc

###############################################################################
# VISUALIZATION:  Source -> Processing structure -> Output -> Summary
###############################################################################

# Font first, then viewport, then axes: Praat derives margins from the font.
procedure panel: .y1, .y2, .a1, .a2, .b1, .b2, .background
    Font size: 6
    Select inner viewport: 0.6, 7.7, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
    if .background
        Paint rectangle: "{0.97, 0.97, 0.97}", .a1, .a2, .b1, .b2
    endif
endproc

procedure panelTitle: .y, .title$, .note$
    Font size: 7
    Select inner viewport: 0.6, 7.7, .y - 0.20, .y
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.45, "half", "##" + .title$ + "##  " + .note$
endproc

procedure tickStep: .range, .target
    .raw = max(1e-12, .range / .target)
    .base = 10 ^ floor(log10(.raw))
    .m = .raw / .base
    .step = 10 * .base
    if .m <= 1
        .step = .base
    elsif .m <= 2
        .step = 2 * .base
    elsif .m <= 5
        .step = 5 * .base
    endif
endproc

procedure waveform: .sound, .y1, .y2, .from, .to, .colour$, .title$, .note$
    selectObject: .sound
    .peak = Get absolute extremum: 0, 0, "None"
    .amp = 1.1 * max(0.001, .peak)
    @panel: .y1, .y2, .from, .to, -.amp, .amp, 1
    .shown = .sound
    .channels = Get number of channels
    if .channels > 1 and .y2 - .y1 < 0.9
        .shown = Convert to mono
    endif
    selectObject: .shown
    Colour: .colour$
    Draw: .from, .to, -.amp, .amp, "no", "Curve"
    if .shown <> .sound
        removeObject: .shown
    endif
    @panel: .y1, .y2, .from, .to, -.amp, .amp, 0
    Colour: "Black"
    Draw inner box
    Marks left: 3, "yes", "yes", "no"
    @tickStep: .to - .from, 8
    Marks bottom every: 1, tickStep.step, "yes", "yes", "no"
    @panelTitle: .y1, .title$, .note$
endproc

procedure drawFigure
    display$ = replace$(original_name$, "_", "\_ ", 0)
    plusCol$ = "{0.25, 0.50, 0.82}"
    minusCol$ = "{0.80, 0.47, 0.20}"
    grey$ = "{0.55, 0.55, 0.60}"

    Erase all
    Solid line
    Line width: 1
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.12, 0.62
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.72, "half", "##Delay Array##"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.12, 0.62
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.52}"
    Text: 0.5, "centre", 0.10, "half", display$ + "  |  " + presetName$ + "  |  " + opText$ + "  |  " + dispName$[dispMode] + "  |  " + dirName$[dirMode] + "  |  " + finalName$[finalMode]

    # --- Source and output share one time axis ---
    @waveform: original, 0.95, 1.70, outStart, outEnd, "{0.58, 0.58, 0.62}", "Source", fixed$(duration, 3) + " s, on the time axis of the result"

    # --- Stages on a logarithmic time scale ---
    .y1 = 2.25
    .y2 = .y1 + 0.35 + 0.17 * iterations
    @extremes: delaySamples#
    .longest = 1000 * extremes.high / sampleRate
    .shortest = 1000 * extremes.low / sampleRate
    .t1 = log10(min(1, .shortest / 1.5))
    .t2 = log10(max(4000, .longest * 1.5))
    # room for the text column
    .t0 = .t1 - 0.62 * (.t2 - .t1)
    @panel: .y1, .y2, .t0, .t2, iterations + 0.7, -0.6, 1
    .bands# = { .t1, log10(20), log10(500), .t2 }
    .band$[1] = "micro: spectrum"
    .band$[2] = "meso: gesture, rhythm"
    .band$[3] = "macro: form"
    for .i from 1 to 3
        if .i = 2
            Paint rectangle: "{0.93, 0.93, 0.95}", .bands#[2], .bands#[3], iterations + 0.7, -0.6
        endif
        Colour: grey$
        Text: (.bands#[.i] + .bands#[.i + 1]) / 2, "centre", 0, "half", .band$[.i]
    endfor
    for .k from 1 to iterations
        .x = log10(1000 * delaySamples#[.k] / sampleRate)
        .colour$ = plusCol$
        if coefA#[.k] * coefB#[.k] < 0
            .colour$ = minusCol$
        elsif timeVarying
            .colour$ = "{0.45, 0.35, 0.70}"
        endif
        Colour: .colour$
        Line width: 1.5
        Draw line: .t1, .k, .x, .k
        Line width: 1
        Paint circle (mm): .colour$, .x, .k, 0.9
        Colour: "Black"
        .arrow$ = "< earlier"
        if signs#[.k] < 0
            .arrow$ = "later >"
        endif
        .b$ = fixed$(coefB#[.k], 2)
        if opMode = 6
            .b$ = "cos(t)"
        elsif opMode = 7
            .b$ = "1-2c(t)"
        endif
        .w = .t1 - .t0
        Text: .t0 + 0.03 * .w, "left", .k, "half", "stage " + string$(.k)
        Text: .t0 + 0.24 * .w, "left", .k, "half", "a " + fixed$(coefA#[.k], 2)
        Text: .t0 + 0.42 * .w, "left", .k, "half", "b " + .b$
        Text: .t0 + 0.65 * .w, "left", .k, "half", .arrow$
        .place$ = "left"
        .dx = 0.03
        if .x > .t2 - 0.18 * (.t2 - .t1)
            .place$ = "right"
            .dx = -0.03
        endif
        Text: .x + .dx * (.t2 - .t1) / 2, .place$, .k - 0.02, "bottom", fixed$(1000 * delaySamples#[.k] / sampleRate, 2) + " ms"
    endfor
    @panel: .y1, .y2, .t0, .t2, iterations + 0.7, -0.6, 0
    Colour: "Black"
    Draw inner box
    for .e from ceiling(.t1) to floor(.t2)
        One mark bottom: .e, "no", "yes", "no", fixed$(10 ^ .e, max(0, -.e))
    endfor
    .note$ = "y = a x[n] + b x[n + sD]; displacement in ms (log); "
    if timeVarying
        .note$ = .note$ + "purple = weight b changes with time"
    else
        .note$ = .note$ + "blue = same sign, orange = opposite sign"
    endif
    @panelTitle: .y1, "Stages", .note$

    # --- Branches (stationary) or control function (time-varying) ---
    .y1 = .y2 + 0.55
    .y2 = .y1 + 1.35
    if timeVarying
        @panel: .y1, .y2, outStart, outEnd, -1.15, 1.15, 1
        Colour: grey$
        Dotted line
        Draw line: outStart, 0, outEnd, 0
        Solid line
        .points = 400
        .previous = 0
        Line width: 1.5
        for .i from 0 to .points
            .x = outStart + (outEnd - outStart) * .i / .points
            if opMode = 6
                .v = cos(pi * evolution_turns * .i / .points)
            else
                selectObject: control
                .c = Get value at time: 1, .x, "Linear"
                if .c = undefined
                    .c = 0
                endif
                .v = 1 - 2 * .c
            endif
            if .i > 0
                Colour: plusCol$
                if .v + .previous < 0
                    Colour: minusCol$
                endif
                Draw line: .x - (outEnd - outStart) / .points, .previous, .x, .v
            endif
            .previous = .v
        endfor
        Line width: 1
        @panel: .y1, .y2, outStart, outEnd, -1.15, 1.15, 0
        Colour: "Black"
        Draw inner box
        One mark left: 1, "yes", "yes", "no", ""
        One mark left: 0, "yes", "yes", "no", ""
        One mark left: -1, "yes", "yes", "no", ""
        @tickStep: outEnd - outStart, 8
        Marks bottom every: 1, tickStep.step, "yes", "yes", "no"
        @panelTitle: .y1, "Weight b(t) of the displaced branch in every stage", "a = 1; +1 accumulation, 0 no interaction, -1 cancellation"
    else
        # leftmost and rightmost of the places in use
        .used# = zero#(placeCount)
        for .p from 1 to placeCount
            .used#[.p] = placeShift#[.p]
        endfor
        @extremes: .used#
        .from = extremes.low / sampleRate * 1000
        .to = extremes.high / sampleRate * 1000
        .margin = 0.04 * max(0.01, .to - .from)
        .from = .from - .margin
        .to = .to + .margin
        .top = 0
        for .p from 1 to placeCount
            .top = max(.top, abs(placeCoef#[.p]))
        endfor
        .top = 1.3 * max(.top, 1e-6)
        @panel: .y1, .y2, .from, .to, -.top, .top, 1
        Colour: grey$
        Draw line: .from, 0, .to, 0
        if .from < 0 and .to > 0
            Dotted line
            Draw line: 0, -.top, 0, .top
            Solid line
        endif
        for .p from 1 to placeCount
            .x = placeShift#[.p] / sampleRate * 1000
            .v = placeCoef#[.p]
            if abs(.v) < 1e-12
                Colour: "{0.35, 0.35, 0.35}"
                Text: .x, "centre", 0, "half", "x"
            else
                .colour$ = plusCol$
                if .v < 0
                    .colour$ = minusCol$
                endif
                if timeMode = 1 and abs(placeShift#[.p]) >= totalSamples
                    .colour$ = "{0.80, 0.80, 0.80}"
                endif
                Colour: .colour$
                Line width: 1.5
                Draw line: .x, 0, .x, .v
                Line width: 1
                Paint circle (mm): .colour$, .x, .v, 0.7
            endif
            if placePaths#[.p] > 1 and coincident <= 24
                Colour: "{0.35, 0.35, 0.35}"
                .at = .v + 0.13 * .top
                if .v < 0
                    .at = .v - 0.13 * .top
                endif
                Text: .x, "centre", .at, "half", string$(placePaths#[.p])
            endif
        endfor
        @panel: .y1, .y2, .from, .to, -.top, .top, 0
        Colour: "Black"
        Draw inner box
        @tickStep: .top, 2
        Marks left every: 1, tickStep.step, "yes", "yes", "no"
        @tickStep: .to - .from, 8
        Marks bottom every: 1, tickStep.step, "yes", "yes", "no"
        @panelTitle: .y1, "Branches of the last stage", "shift in ms (left = earlier), height = weight; number = branches that meet, x = exact cancellation, pale = outside the Sound"
    endif

    # --- Output ---
    .y1 = .y2 + 0.55
    .y2 = .y1 + 0.75
    if outChannels = 2
        .y2 = .y1 + 1.05
    endif
    @waveform: result, .y1, .y2, outStart, outEnd, plusCol$, "Output", fixed$(outDuration, 3) + " s, time axis in s"

    # --- Summary ---
    .y1 = .y2 + 0.45
    .y2 = .y1 + 0.80
    Font size: 6
    Select inner viewport: 0.6, 7.7, .y1, .y2
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.28, 0.28, 0.28}"
    .line$ = "##Structure##  " + string$(iterations) + " stages, " + string$(pathCount) + " branches at " + string$(placeCount) + " positions"
    if timeVarying = 0
        .line$ = .line$ + "; " + string$(coincident) + " shared, " + string$(cancelled) + " cancelled"
    endif
    .line$ = .line$ + "  |  " + dispName$[dispMode] + ", " + fixed$(.shortest, 2) + "-" + fixed$(.longest, 2) + " ms"
    if dispMode = 12
        .line$ = .line$ + "  |  from " + material$ + " (" + materialDetail$ + ")"
    endif
    Text: 0.015, "left", 0.80, "half", .line$
    .line$ = "##Time##  source " + fixed$(duration, 3) + " s, output " + fixed$(outDuration, 3) + " s (" + timeName$ + ")  |  direction " + dirName$[dirMode]
    if seedUsed
        .line$ = .line$ + "  |  seed " + string$(seedUsed)
    endif
    Text: 0.015, "left", 0.50, "half", .line$
    Text: 0.015, "left", 0.20, "half", "##Level##  raw peak " + fixed$(rawPeak, 3) + ", gain x" + fixed$(outputGain, 3) + ", scale peak " + fixed$(scale_peak, 2) + "  |  " + finalName$[finalMode] + ", " + string$(outChannels) + " channel(s)"
    @panel: .y1, .y2, 0, 1, 0, 1, 0
    Colour: "Black"
    Draw inner box

    Font size: 10
    Line width: 1
    Select outer viewport: 0, 8, 0, .y2 + 0.15
endproc
