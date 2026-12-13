# ============================================================
# Praat AudioTools - Universal_Convolution_Generator.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.4.4 (2026)
# v0.4.4 (2026): Preset menu in Step 1 (20 character presets); Step 1 gains Standards / Edit > / Apply / OK so a preset runs without opening Step 2; Apply reopens the page it was pressed on; validation and parameter text moved to shared procedures; DSP/analysis unchanged.
# v0.4.3 (2026): Added persistent Apply/OK workflow; Apply processes then automatically reopens the same algorithm settings with values preserved.
# v0.4.2 (2026): Two-step wizard supports Back/Generate and preserves entered settings; DSP/analysis unchanged.
# v0.4.1 (2026): Shared left panel-label rails and user-approved Summary geometry; DSP/analysis unchanged.
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Universal Convolution Generator - nine algorithmic impulse-
#   response generators in one interface: Accelerando, Bouncing
#   Ball, Bursts & Taps, Euclidean Rhythm, Fibonacci, Golden Angle,
#   Random Walk, Stereo Fibonacci, and Swing.
#
# Review changes v0.3:
#   - Corrected PointProcess: To Sound (pulse train) semantics:
#     sampling rate, adaptation factor, adaptation time, sinc depth.
#   - Removed repeated peak normalization from IR and wet signal.
#   - IRs are normalized by discrete energy before convolution so
#     algorithms with many taps do not become automatically louder.
#   - Stereo IR normalization uses one common gain, preserving L/R.
#   - Wet/dry uses documented time/channel object() reads.
#   - 0% wet is a true dry-only path with no output normalization.
#   - Final peak protection is down-only and applied once.
#   - Preserves stereo dry signal; mono + Stereo Fibonacci yields
#     a stereo wet field with the mono dry signal centred.
#   - Added optional reproducible random seed.
#   - Added guards for invalid algorithm parameter ranges.
#   - Visualization shows the ACTUAL tap pattern used by the DSP.
#   - Visualization updated to Praat AudioTools house style.
# ============================================================

# === Check Input First ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object first."
endif

originalID = selected("Sound")
originalName$ = selected$("Sound")

selectObject: originalID
inputSR = Get sampling frequency
inputDur = Get total duration
inputStart = Get start time
inputChannels = Get number of channels
inputEnd = inputStart + inputDur

if inputChannels <> 1 and inputChannels <> 2
    exitScript: "Universal Convolution Generator currently supports mono or stereo Sound objects only."
endif

# ---------------------------------------------------------------------------
# UI: Step 1 (preset + shared settings) and Step 2 (algorithm detail)
# ---------------------------------------------------------------------------
#
# Step 1 buttons:  Standards | Edit > | Apply | OK
#   - Preset + OK      -> process immediately (Step 2 is skipped)
#   - Preset + Edit >  -> open Step 2 with the preset values loaded
#   - Apply            -> process, then reopen the page Apply was pressed on
#   - Standards        -> restore all defaults
# Step 2 buttons:  < Back | Apply | OK   (unchanged from v0.4.3)
#
# Presets define processing character only (algorithm, its parameters and
# IR duration). They never change Wet/Dry, Random seed, visualization or
# playback. A preset is (re)loaded only when the Preset menu CHANGES, so
# returning with < Back never overwrites edits made in Step 2.

# Algorithm names, in the same order as the Algorithm option menu.
algoName$[1] = "Accelerando"
algoName$[2] = "Bouncing Ball"
algoName$[3] = "Bursts and Taps"
algoName$[4] = "Euclidean Rhythm"
algoName$[5] = "Fibonacci (Mono)"
algoName$[6] = "Golden Angle Drift"
algoName$[7] = "Random Walk"
algoName$[8] = "Stereo Fibonacci"
algoName$[9] = "Swing"

# PointProcess pulse rendering settings. With adaptation factor = 1,
# adaptation time does not attenuate pulses; sinc depth controls
# band-limited sub-sample interpolation.
sr = inputSR
adaptationFactor = 1
adaptationTime = 0.05
sincDepth = 2000

@setDefaults
loadedPreset = 1
presetAlgo = 0
presetLabel$ = "Manual"
presetSig$ = ""
displayPreset$ = "Manual"

page = 1
returnPage = 1
uiAction = 3
usesRandom = 0
sessionActive = 1

while sessionActive = 1
    wizardDone = 0

    while wizardDone = 0
        clicked = 0

        if page = 1
            # ---------------------------------------------------------------
            # STEP 1: Preset + algorithm + shared settings
            # ---------------------------------------------------------------
            beginPause: "Universal Convolver"
                optionmenu: "Preset", ui_preset
                    option: "Manual (current values)"
                    option: "Accelerando: Drum roll"
                    option: "Accelerando: Long rush"
                    option: "Bouncing Ball: Ping-pong"
                    option: "Bouncing Ball: Dead drop"
                    option: "Bursts and Taps: Sparse clusters"
                    option: "Bursts and Taps: Dense swarm"
                    option: "Euclidean: Tresillo E(3,8)"
                    option: "Euclidean: Cinquillo E(5,8)"
                    option: "Euclidean: Bossa E(5,16)"
                    option: "Fibonacci: Tight"
                    option: "Fibonacci: Loose"
                    option: "Golden Angle: Diffuse 64"
                    option: "Golden Angle: Sparse 12"
                    option: "Random Walk: Drunk echo"
                    option: "Random Walk: Flutter"
                    option: "Stereo Fibonacci: Wide"
                    option: "Stereo Fibonacci: Offset"
                    option: "Swing: Shuffle 120"
                    option: "Swing: Lazy 90"
                optionmenu: "Algorithm", ui_algorithm
                    option: "Accelerando"
                    option: "Bouncing Ball"
                    option: "Bursts and Taps"
                    option: "Euclidean Rhythm"
                    option: "Fibonacci (Mono)"
                    option: "Golden Angle Drift"
                    option: "Random Walk"
                    option: "Stereo Fibonacci"
                    option: "Swing"
                positive: "Duration", ui_duration
                real: "Wet_dry_percent", ui_wet_dry
                integer: "Random_seed", ui_random_seed
                boolean: "Draw_visualization", ui_draw_visualization
                boolean: "Play_after_processing", ui_play_after_processing
            clicked = endPause: "Standards", "Edit >", "Apply", "OK", 4

            if clicked = 1
                @setDefaults
                loadedPreset = 1
                presetAlgo = 0
                presetLabel$ = "Manual"
                presetSig$ = ""
            else
                ui_algorithm = algorithm
                ui_duration = duration
                ui_wet_dry = wet_dry_percent
                ui_random_seed = random_seed
                ui_draw_visualization = draw_visualization
                ui_play_after_processing = play_after_processing

                if preset > 1 and preset <> loadedPreset
                    # New preset chosen: it wins over the Algorithm menu.
                    @loadPreset: preset
                    loadedPreset = preset
                elsif preset = 1
                    loadedPreset = 1
                    presetAlgo = 0
                    presetLabel$ = "Manual"
                    presetSig$ = ""
                elsif ui_algorithm <> presetAlgo
                    # Same preset still shown, but the user switched
                    # algorithm by hand: fall back to Manual.
                    loadedPreset = 1
                    presetAlgo = 0
                    presetLabel$ = "Manual"
                    presetSig$ = ""
                endif
                ui_preset = loadedPreset

                if clicked = 2
                    page = 2
                else
                    @validateSettings
                    wizardDone = 1
                    uiAction = clicked - 1
                    returnPage = 1
                endif
            endif

        else
            # ---------------------------------------------------------------
            # STEP 2: Algorithm-specific settings
            # ---------------------------------------------------------------
            if ui_algorithm = 1
                beginPause: "Settings: Accelerando"
                    comment: "Pulses accelerate as successive gaps shrink"
                    positive: "First_hit_time", accel_first
                    natural: "Number_of_pulses", accel_pulses
                    positive: "Gap_shrink_ratio", accel_shrink
                clicked = endPause: "< Back", "Apply", "OK", 2
                accel_first = first_hit_time
                accel_pulses = number_of_pulses
                accel_shrink = gap_shrink_ratio

            elsif ui_algorithm = 2
                beginPause: "Settings: Bouncing Ball"
                    comment: "Restitution-controlled shrinking bounce intervals"
                    positive: "First_bounce_time", ball_first
                    positive: "Gravity", ball_gravity
                    positive: "Initial_velocity", ball_velocity
                    positive: "Bounce_coefficient", ball_bounce
                clicked = endPause: "< Back", "Apply", "OK", 2
                ball_first = first_bounce_time
                ball_gravity = gravity
                ball_velocity = initial_velocity
                ball_bounce = bounce_coefficient

            elsif ui_algorithm = 3
                beginPause: "Settings: Bursts & Taps"
                    comment: "Random Gaussian bursts around independently chosen centres"
                    positive: "Tap_1_time", burst_tap1
                    positive: "Tap_2_time", burst_tap2
                    natural: "Number_of_bursts", burst_num
                    natural: "Points_per_burst", burst_points
                    positive: "Burst_stddev", burst_std
                clicked = endPause: "< Back", "Apply", "OK", 2
                burst_tap1 = tap_1_time
                burst_tap2 = tap_2_time
                burst_num = number_of_bursts
                burst_points = points_per_burst
                burst_std = burst_stddev

            elsif ui_algorithm = 4
                beginPause: "Settings: Euclidean"
                    comment: "Evenly distributed K-pulse Euclidean rhythm in N steps"
                    natural: "Total_steps", euclid_steps
                    natural: "Active_pulses", euclid_pulses
                clicked = endPause: "< Back", "Apply", "OK", 2
                euclid_steps = total_steps
                euclid_pulses = active_pulses

            elsif ui_algorithm = 5
                beginPause: "Settings: Fibonacci"
                    comment: "Fibonacci-positioned impulses with optional timing jitter"
                    natural: "Fibonacci_terms", fib_num
                    positive: "Scale_divisor", fib_scale
                    positive: "Jitter_stddev", fib_jitter
                clicked = endPause: "< Back", "Apply", "OK", 2
                fib_num = fibonacci_terms
                fib_scale = scale_divisor
                fib_jitter = jitter_stddev

            elsif ui_algorithm = 6
                beginPause: "Settings: Golden Angle"
                    comment: "Low-discrepancy golden-ratio distribution"
                    natural: "Number_of_impulses", golden_num
                    positive: "Margin_s", golden_margin
                clicked = endPause: "< Back", "Apply", "OK", 2
                golden_num = number_of_impulses
                golden_margin = margin_s

            elsif ui_algorithm = 7
                beginPause: "Settings: Random Walk"
                    comment: "Successive gaps follow a bounded random walk"
                    positive: "Initial_gap", walk_gap
                    positive: "Gap_variation", walk_var
                clicked = endPause: "< Back", "Apply", "OK", 2
                walk_gap = initial_gap
                walk_var = gap_variation

            elsif ui_algorithm = 8
                beginPause: "Settings: Stereo Fibonacci"
                    comment: "Different Fibonacci seeds and jitter per channel"
                    natural: "Fibonacci_terms_per_channel", sfib_num
                    comment: "Left Channel Seeds:"
                    natural: "Left_seed_1", sfib_L1
                    natural: "Left_seed_2", sfib_L2
                    comment: "Right Channel Seeds:"
                    natural: "Right_seed_1", sfib_R1
                    natural: "Right_seed_2", sfib_R2
                clicked = endPause: "< Back", "Apply", "OK", 2
                sfib_num = fibonacci_terms_per_channel
                sfib_L1 = left_seed_1
                sfib_L2 = left_seed_2
                sfib_R1 = right_seed_1
                sfib_R2 = right_seed_2

            else
                beginPause: "Settings: Swing"
                    comment: "Alternating delayed timing around a tempo grid"
                    positive: "Tempo_BPM", swing_tempo
                    positive: "Swing_delay_s", swing_delay
                clicked = endPause: "< Back", "Apply", "OK", 2
                swing_tempo = tempo_BPM
                swing_delay = swing_delay_s
            endif

            if clicked = 1
                page = 1
            else
                @validateSettings
                wizardDone = 1
                uiAction = clicked
                returnPage = 2
            endif
        endif
    endwhile

# ---------------------------------------------------------------------------
# Random-state handling
# ---------------------------------------------------------------------------

if usesRandom = 1
    if random_seed = 0
        random_initializeSafelyAndUnpredictably ()
        seedLabel$ = "random each run"
    else
        random_initializeWithSeedUnsafelyButPredictably (random_seed)
        seedLabel$ = "seed " + string$(random_seed)
    endif
else
    seedLabel$ = "deterministic"
endif

# ---------------------------------------------------------------------------
# Generate ACTUAL tap pattern and keep tap times for visualization
# ---------------------------------------------------------------------------

writeInfoLine: "=== Universal Convolution Generator ==="
appendInfoLine: "Source: ", originalName$
appendInfoLine: "Algorithm: ", algorithm$
appendInfoLine: "Preset: ", displayPreset$
appendInfoLine: "IR duration: ", fixed$(duration_seconds, 3), " s"
appendInfoLine: "Wet/Dry: ", fixed$(wet_dry_percent, 1), "%"
appendInfoLine: "Pattern: ", seedLabel$
appendInfoLine: ""
appendInfoLine: "Generating impulse pattern..."

isStereo = 0
nTaps = 0
nLeft = 0
nRight = 0

if algorithm$ = "Accelerando"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    nTaps = 1
    tapTime[nTaps] = accel_first
    selectObject: ppGen
    Add point: accel_first

    if accel_pulses > 1
        endTarget = duration_seconds - 0.5 / sr
        if accel_first >= endTarget
            removeObject: ppGen
            exitScript: "Accelerando: First hit leaves no room for the requested number of pulses."
        endif

        span = endTarget - accel_first
        if accel_shrink > 0.999999
            firstGap = span / (accel_pulses - 1)
        else
            firstGap = span * (1 - accel_shrink) / (1 - accel_shrink ^ (accel_pulses - 1))
        endif

        t = accel_first
        for i from 1 to accel_pulses - 1
            gap = firstGap * accel_shrink ^ (i - 1)
            t = t + gap
            if t > 0 and t < duration_seconds
                nTaps = nTaps + 1
                tapTime[nTaps] = t
                selectObject: ppGen
                Add point: t
            endif
        endfor
    endif

elsif algorithm$ = "Bouncing Ball"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    t = ball_first
    v = ball_velocity

    if t > 0 and t < duration_seconds
        nTaps = nTaps + 1
        tapTime[nTaps] = t
        selectObject: ppGen
        Add point: t
    endif

    dt = 2 * v / ball_gravity
    count = 0

    while (t + dt < duration_seconds) and (dt >= 0.001) and (count < 500)
        t = t + dt
        nTaps = nTaps + 1
        tapTime[nTaps] = t
        selectObject: ppGen
        Add point: t

        v = ball_bounce * v
        dt = 2 * v / ball_gravity
        count = count + 1
    endwhile

elsif algorithm$ = "Bursts and Taps"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    if burst_tap1 > 0 and burst_tap1 < duration_seconds
        nTaps = nTaps + 1
        tapTime[nTaps] = burst_tap1
        selectObject: ppGen
        Add point: burst_tap1
    endif

    if burst_tap2 > 0 and burst_tap2 < duration_seconds
        nTaps = nTaps + 1
        tapTime[nTaps] = burst_tap2
        selectObject: ppGen
        Add point: burst_tap2
    endif

    burstMargin = min(0.05, 0.20 * duration_seconds)
    centerLow = burstMargin
    centerHigh = duration_seconds - burstMargin

    for b from 1 to burst_num
        if centerHigh > centerLow
            center = randomUniform(centerLow, centerHigh)
        else
            center = 0.5 * duration_seconds
        endif

        for i from 1 to burst_points
            u = center + randomGauss(0, burst_std)
            if u > 0 and u < duration_seconds
                nTaps = nTaps + 1
                tapTime[nTaps] = u
                selectObject: ppGen
                Add point: u
            endif
        endfor
    endfor

elsif algorithm$ = "Euclidean Rhythm"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    step = duration_seconds / euclid_steps

    for i from 0 to euclid_steps - 1
        if ((i * euclid_pulses) mod euclid_steps) < euclid_pulses
            t = i * step
            nTaps = nTaps + 1
            tapTime[nTaps] = t
            selectObject: ppGen
            Add point: t
        endif
    endfor

elsif algorithm$ = "Fibonacci (Mono)"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    f1 = 1
    f2 = 1

    for i from 1 to fib_num
        tBase = (f1 / fib_scale) * duration_seconds
        t = tBase + randomGauss(0, fib_jitter)

        if t > 0 and t < duration_seconds
            nTaps = nTaps + 1
            tapTime[nTaps] = t
            selectObject: ppGen
            Add point: t
        endif

        ft = f1 + f2
        f1 = f2
        f2 = ft
    endfor

elsif algorithm$ = "Golden Angle Drift"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    phi = (sqrt(5) - 1) / 2

    for i from 1 to golden_num
        u = (i * phi) - floor(i * phi)
        t = golden_margin + u * (duration_seconds - 2 * golden_margin)

        if t > 0 and t < duration_seconds
            nTaps = nTaps + 1
            tapTime[nTaps] = t
            selectObject: ppGen
            Add point: t
        endif
    endfor

elsif algorithm$ = "Random Walk"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    t = min(0.10, 0.10 * duration_seconds)
    gap = walk_gap
    count = 0

    while (t < duration_seconds) and (count < 5000)
        if t > 0
            nTaps = nTaps + 1
            tapTime[nTaps] = t
            selectObject: ppGen
            Add point: t
        endif

        gap = gap + randomGauss(0, walk_var)

        if gap < 0.01
            gap = 0.01
        elsif gap > 0.65
            gap = 0.65
        endif

        t = t + gap
        count = count + 1
    endwhile

elsif algorithm$ = "Swing"
    Create empty PointProcess: "pp_gen", 0, duration_seconds
    ppGen = selected("PointProcess")

    beat = 60 / swing_tempo
    t = beat
    i = 1

    while t < duration_seconds
        if (i mod 2) = 0
            tDraw = t + swing_delay
        else
            tDraw = t
        endif

        if tDraw > 0 and tDraw < duration_seconds
            nTaps = nTaps + 1
            tapTime[nTaps] = tDraw
            selectObject: ppGen
            Add point: tDraw
        endif

        t = t + beat
        i = i + 1
    endwhile

elsif algorithm$ = "Stereo Fibonacci"
    isStereo = 1

    # Left
    Create empty PointProcess: "pp_left", 0, duration_seconds
    ppLeft = selected("PointProcess")

    f1 = sfib_L1
    f2 = sfib_L2

    for i from 1 to sfib_num
        t = (f1 / 100.0) * duration_seconds + randomGauss(0, 0.01)

        if t > 0 and t < duration_seconds
            nLeft = nLeft + 1
            leftTime[nLeft] = t
            selectObject: ppLeft
            Add point: t
        endif

        ft = f1 + f2
        f1 = f2
        f2 = ft
    endfor

    # Right
    Create empty PointProcess: "pp_right", 0, duration_seconds
    ppRight = selected("PointProcess")

    f1 = sfib_R1
    f2 = sfib_R2

    for i from 1 to sfib_num
        t = (f1 / 120.0) * duration_seconds + randomGauss(0, 0.02)

        if t > 0 and t < duration_seconds
            nRight = nRight + 1
            rightTime[nRight] = t
            selectObject: ppRight
            Add point: t
        endif

        ft = f1 + f2
        f1 = f2
        f2 = ft
    endfor
endif

# Do not leave Praat's global RNG in a predictable state.
if usesRandom = 1 and random_seed <> 0
    random_initializeSafelyAndUnpredictably ()
endif

if isStereo = 0
    if nTaps < 1
        removeObject: ppGen
        exitScript: "These settings generated no valid impulse times inside the IR duration."
    endif
    appendInfoLine: "Actual taps: ", nTaps
else
    if nLeft < 1 or nRight < 1
        removeObject: ppLeft, ppRight
        exitScript: "Stereo Fibonacci requires at least one valid tap in both channels. Adjust seeds, count, or duration."
    endif
    appendInfoLine: "Actual taps: L=", nLeft, " | R=", nRight
endif

# ---------------------------------------------------------------------------
# DSP
# ---------------------------------------------------------------------------

if wet_level = 0
    appendInfoLine: "Wet = 0%: bypassing IR rendering and convolution."

    if isStereo = 0
        removeObject: ppGen
    else
        removeObject: ppLeft, ppRight
    endif

    selectObject: originalID
    Copy: originalName$ + "_conv_" + algorithm$
    result = selected("Sound")

else
    appendInfoLine: "Rendering band-limited impulse response..."

    if isStereo = 0
        selectObject: ppGen
        To Sound (pulse train): sr, adaptationFactor, adaptationTime, sincDepth
        irSound = selected("Sound")
        removeObject: ppGen

        # Unit discrete energy: sum(h^2) = 1.
        selectObject: irSound
        irEnergy = Get energy: 0, 0

        if irEnergy <= 0
            removeObject: irSound
            exitScript: "Generated impulse response has zero energy."
        endif

        irGain = 1 / sqrt(irEnergy * sr)
        irGainStr$ = string$(irGain)
        Formula: "self * " + irGainStr$

    else
        selectObject: ppLeft
        To Sound (pulse train): sr, adaptationFactor, adaptationTime, sincDepth
        irLeft = selected("Sound")

        selectObject: ppRight
        To Sound (pulse train): sr, adaptationFactor, adaptationTime, sincDepth
        irRight = selected("Sound")

        removeObject: ppLeft, ppRight

        # One common energy gain preserves the relative L/R pattern.
        selectObject: irLeft
        energyLeft = Get energy: 0, 0

        selectObject: irRight
        energyRight = Get energy: 0, 0

        maxIrEnergy = max(energyLeft, energyRight)

        if maxIrEnergy <= 0
            removeObject: irLeft, irRight
            exitScript: "Generated stereo impulse response has zero energy."
        endif

        irGain = 1 / sqrt(maxIrEnergy * sr)
        irGainStr$ = string$(irGain)

        selectObject: irLeft
        Formula: "self * " + irGainStr$

        selectObject: irRight
        Formula: "self * " + irGainStr$

        selectObject: irLeft, irRight
        Combine to stereo
        irSound = selected("Sound")

        removeObject: irLeft, irRight
    endif

    appendInfoLine: "Convolving..."

    # Praat permits mono/multichannel convolution; if one Sound is mono,
    # its impulse response is applied to every channel of the other Sound.
    selectObject: originalID, irSound
    Convolve: "sum", "zero"
    wetSound = selected("Sound")

    removeObject: irSound

    # True wet/dry mix. object() returns zero outside the dry Sound domain,
    # so no explicit dry padding is needed.
    if dry_level > 0
        wetStr$ = string$(wet_level)
        dryStr$ = string$(dry_level)
        originalIdStr$ = string$(originalID)

        selectObject: wetSound

        if inputChannels = 1
            Formula: "self * " + wetStr$ + " + object(" + originalIdStr$ + ", x, 1) * " + dryStr$
        else
            Formula: "self * " + wetStr$ + " + object(" + originalIdStr$ + ", x, row) * " + dryStr$
        endif
    endif

    Rename: originalName$ + "_conv_" + algorithm$
    result = selected("Sound")

    # One down-only safety gain. Never amplify quiet material.
    selectObject: result
    resultPeak = Get absolute extremum: 0, 0, "none"

    if resultPeak > 0.98
        Scale peak: 0.98
    endif
endif

# ---------------------------------------------------------------------------
# Result metadata
# ---------------------------------------------------------------------------

selectObject: result
resultDur = Get total duration
resultStart = Get start time
resultChannels = Get number of channels
resultEnd = resultStart + resultDur
resultPeak = Get absolute extremum: 0, 0, "none"

timelineStart = min(inputStart, resultStart)
timelineEnd = max(inputEnd, resultEnd)

if isStereo = 0
    tapSummary$ = string$(nTaps) + " taps"
else
    tapSummary$ = "L " + string$(nLeft) + " / R " + string$(nRight) + " taps"
endif

# ---------------------------------------------------------------------------
# VISUALIZATION - PRAAT AUDIOTOOLS HOUSE STYLE
# ---------------------------------------------------------------------------

if draw_visualization
    Erase all

    # Shared left panel-label rail.
    labelX = -0.035
    labelFont = 7


    # Title.
    Select outer viewport: 0, 8, 0.05, 0.38
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.58, "half", "Universal Convolution Generator | " + algorithm$ + " | v0.4.4"

    # Metadata.
    Select outer viewport: 0, 8, 0.36, 0.58
    Axes: 0, 1, 0, 1
    Font size: 6
    Colour: "{0.35, 0.35, 0.35}"
    Text: 0.5, "centre", 0.5, "half", originalName$ + " | IR " + fixed$(duration_seconds, 2) + " s | " + tapSummary$ + " | Wet " + fixed$(wet_dry_percent, 0) + "%"

    # Dry waveform on the complete result timeline.
    Select outer viewport: 0, 8, 0.65, 1.35
    Select inner viewport: 0.60, 7.70, 0.72, 1.28
    selectObject: originalID
    Colour: "{0.65, 0.65, 0.65}"
    Draw: timelineStart, timelineEnd, 0, 0, "no", "Curve"
    Colour: "Black"
    Draw inner box
    Font size: 6
    Select inner viewport: 0.20, 0.48, 0.72, 1.28
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", labelFont, "90", "Dry"
    Select inner viewport: 0.60, 7.70, 0.72, 1.28
    Axes: 0, 1, 0, 1

    # Output waveform.
    Select outer viewport: 0, 8, 1.42, 2.12
    Select inner viewport: 0.60, 7.70, 1.49, 2.05
    selectObject: result
    Colour: "{0.48, 0.60, 0.76}"
    Draw: timelineStart, timelineEnd, 0, 0, "no", "Curve"
    Colour: "Black"
    Draw inner box
    Font size: 6
    Select inner viewport: 0.20, 0.48, 1.49, 2.05
    Axes: 0, 1, 0, 1
    Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", labelFont, "90", "Output"
    Select inner viewport: 0.60, 7.70, 1.49, 2.05
    Axes: 0, 1, 0, 1
    Text bottom: "yes", "Time (s)"

    # Actual tap-pattern title.
    Select outer viewport: 0, 8, 2.24, 2.48
    Axes: 0, 1, 0, 1
    Font size: 7
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "Actual impulse pattern used by the DSP"

    # Actual tap pattern.
    Select outer viewport: 0, 8, 2.45, 3.82
    Select inner viewport: 0.60, 7.70, 2.60, 3.68

    if isStereo = 0
        Axes: 0, duration_seconds, 0, 1.08
        Paint rectangle: "{0.96, 0.96, 0.96}", 0, duration_seconds, 0, 1.08

        Colour: "{0.82, 0.82, 0.82}"
        Draw line: 0, 0.10, duration_seconds, 0.10

        Colour: "{0.42, 0.58, 0.76}"
        for i from 1 to nTaps
            t = tapTime[i]
            Draw line: t, 0.10, t, 0.80
            Paint circle (mm): "{0.42, 0.58, 0.76}", t, 0.80, 1.2
        endfor

        Colour: "Black"
        Draw inner box
        Font size: 6
        Select inner viewport: 0.20, 0.48, 2.60, 3.68
        Axes: 0, 1, 0, 1
        Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", labelFont, "90", "Impulse"
        Select inner viewport: 0.60, 7.70, 2.60, 3.68
        Axes: 0, duration_seconds, 0, 1.08
        Text bottom: "yes", "IR time (s)"

    else
        Axes: 0, duration_seconds, -1.10, 1.10
        Paint rectangle: "{0.96, 0.96, 0.96}", 0, duration_seconds, -1.10, 1.10

        Colour: "{0.82, 0.82, 0.82}"
        Draw line: 0, 0, duration_seconds, 0

        Colour: "{0.42, 0.58, 0.76}"
        for i from 1 to nLeft
            t = leftTime[i]
            Draw line: t, 0.05, t, 0.78
            Paint circle (mm): "{0.42, 0.58, 0.76}", t, 0.78, 1.2
        endfor

        Colour: "{0.78, 0.48, 0.42}"
        for i from 1 to nRight
            t = rightTime[i]
            Draw line: t, -0.05, t, -0.78
            Paint circle (mm): "{0.78, 0.48, 0.42}", t, -0.78, 1.2
        endfor

        Colour: "Black"
        Draw inner box
        Font size: 6
        Select inner viewport: 0.20, 0.48, 2.60, 3.68
        Axes: 0, 1, 0, 1
        Text special: 0.5, "centre", 0.5, "bottom", "Helvetica", labelFont, "90", "L / R"
        Select inner viewport: 0.60, 7.70, 2.60, 3.68
        Axes: 0, duration_seconds, -1.10, 1.10
        Text bottom: "yes", "IR time (s)"

        Font size: 6
        Colour: "{0.42, 0.58, 0.76}"
        Text: duration_seconds * 0.98, "right", 0.95, "half", "LEFT " + string$(nLeft)
        Colour: "{0.78, 0.48, 0.42}"
        Text: duration_seconds * 0.98, "right", -0.95, "half", "RIGHT " + string$(nRight)
    endif

    # Summary panel.
    Select outer viewport: 0, 8, 3.97, 4.97
    Select inner viewport: 0.60, 7.70, 4.04, 4.90
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1

    Colour: "{0.35, 0.35, 0.35}"
    Font size: 6
    Font size: 7
    Colour: "Black"
    Font size: 7
    Text: 0.02, "left", 0.72, "half", "##Summary##   Preset: " + displayPreset$
    Font size: 6
    Text: 0.02, "left", 0.48, "half", algoParams$
    Font size: 6
    Text: 0.02, "left", 0.24, "half", tapSummary$ + " | " + seedLabel$ + " | IR energy-normalized | Output " + fixed$(resultDur, 2) + " s / " + string$(resultChannels) + " ch"

    Select inner viewport: 0.60, 7.70, 4.04, 4.90
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    Font size: 10
    Colour: "Black"

    # Restore full-page viewport before leaving visualization.
    Select outer viewport: 0, 8, 0, 5.07
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endif

# ---------------------------------------------------------------------------
# FINAL INFO / PLAY
# ---------------------------------------------------------------------------

selectObject: result
appendInfoLine: ""
appendInfoLine: "=== Done ==="
appendInfoLine: "Created: ", selected$("Sound")
appendInfoLine: "Output duration: ", fixed$(resultDur, 3), " s"
appendInfoLine: "Output channels: ", resultChannels
appendInfoLine: "Output peak: ", fixed$(resultPeak, 4)

if play_after_processing
    selectObject: result
    Play
endif

selectObject: result

    # Apply keeps the session alive and reopens the page Apply was pressed
    # on (Step 1 for preset auditioning, Step 2 for detail tweaking).
    # OK applies once and closes the session.
    if uiAction = 2
        selectObject: originalID
        page = returnPage
    else
        sessionActive = 0
    endif
endwhile

selectObject: result

# ===========================================================================
# PROCEDURES
# ===========================================================================

procedure setDefaults
    # Single source of defaults: used at start-up and by the Standards button.
    ui_preset = 1
    ui_algorithm = 1
    ui_duration = 2.0
    ui_wet_dry = 70
    ui_random_seed = 0
    ui_draw_visualization = 1
    ui_play_after_processing = 1

    accel_first = 0.10
    accel_pulses = 24
    accel_shrink = 0.85

    ball_first = 0.10
    ball_gravity = 9.81
    ball_velocity = 3.0
    ball_bounce = 0.60

    burst_tap1 = 0.15
    burst_tap2 = 1.20
    burst_num = 3
    burst_points = 10
    burst_std = 0.035

    euclid_steps = 16
    euclid_pulses = 5

    fib_num = 12
    fib_scale = 100.0
    fib_jitter = 0.01

    golden_num = 24
    golden_margin = 0.10

    walk_gap = 0.18
    walk_var = 0.015

    sfib_num = 12
    sfib_L1 = 1
    sfib_L2 = 1
    sfib_R1 = 2
    sfib_R2 = 3

    swing_tempo = 120
    swing_delay = 0.06
endproc

procedure loadPreset: .n
    # Character only: algorithm, its parameters and IR duration.
    # Never touches Wet/Dry, Random seed, visualization or playback.
    # Index .n matches the Preset option menu (1 = Manual).
    if .n = 2
        presetLabel$ = "Accelerando: Drum roll"
        ui_algorithm = 1
        ui_duration = 1.5
        accel_first = 0.05
        accel_pulses = 32
        accel_shrink = 0.90
    elsif .n = 3
        presetLabel$ = "Accelerando: Long rush"
        ui_algorithm = 1
        ui_duration = 4.0
        accel_first = 0.20
        accel_pulses = 48
        accel_shrink = 0.94
    elsif .n = 4
        presetLabel$ = "Bouncing Ball: Ping-pong"
        ui_algorithm = 2
        ui_duration = 2.5
        ball_first = 0.05
        ball_gravity = 9.81
        ball_velocity = 2.5
        ball_bounce = 0.80
    elsif .n = 5
        presetLabel$ = "Bouncing Ball: Dead drop"
        ui_algorithm = 2
        ui_duration = 1.5
        ball_first = 0.02
        ball_gravity = 9.81
        ball_velocity = 1.2
        ball_bounce = 0.45
    elsif .n = 6
        presetLabel$ = "Bursts and Taps: Sparse clusters"
        ui_algorithm = 3
        ui_duration = 2.5
        burst_tap1 = 0.10
        burst_tap2 = 1.80
        burst_num = 3
        burst_points = 6
        burst_std = 0.020
    elsif .n = 7
        presetLabel$ = "Bursts and Taps: Dense swarm"
        ui_algorithm = 3
        ui_duration = 3.0
        burst_tap1 = 0.05
        burst_tap2 = 2.50
        burst_num = 6
        burst_points = 24
        burst_std = 0.060
    elsif .n = 8
        presetLabel$ = "Euclidean: Tresillo E(3,8)"
        ui_algorithm = 4
        ui_duration = 1.0
        euclid_steps = 8
        euclid_pulses = 3
    elsif .n = 9
        presetLabel$ = "Euclidean: Cinquillo E(5,8)"
        ui_algorithm = 4
        ui_duration = 1.0
        euclid_steps = 8
        euclid_pulses = 5
    elsif .n = 10
        presetLabel$ = "Euclidean: Bossa E(5,16)"
        ui_algorithm = 4
        ui_duration = 2.0
        euclid_steps = 16
        euclid_pulses = 5
    elsif .n = 11
        presetLabel$ = "Fibonacci: Tight"
        ui_algorithm = 5
        ui_duration = 1.5
        fib_num = 10
        fib_scale = 100.0
        fib_jitter = 0.002
    elsif .n = 12
        presetLabel$ = "Fibonacci: Loose"
        ui_algorithm = 5
        ui_duration = 3.0
        fib_num = 12
        fib_scale = 150.0
        fib_jitter = 0.020
    elsif .n = 13
        presetLabel$ = "Golden Angle: Diffuse 64"
        ui_algorithm = 6
        ui_duration = 2.0
        golden_num = 64
        golden_margin = 0.05
    elsif .n = 14
        presetLabel$ = "Golden Angle: Sparse 12"
        ui_algorithm = 6
        ui_duration = 2.5
        golden_num = 12
        golden_margin = 0.15
    elsif .n = 15
        presetLabel$ = "Random Walk: Drunk echo"
        ui_algorithm = 7
        ui_duration = 3.0
        walk_gap = 0.25
        walk_var = 0.040
    elsif .n = 16
        presetLabel$ = "Random Walk: Flutter"
        ui_algorithm = 7
        ui_duration = 1.5
        walk_gap = 0.05
        walk_var = 0.008
    elsif .n = 17
        presetLabel$ = "Stereo Fibonacci: Wide"
        ui_algorithm = 8
        ui_duration = 3.0
        sfib_num = 12
        sfib_L1 = 1
        sfib_L2 = 1
        sfib_R1 = 2
        sfib_R2 = 3
    elsif .n = 18
        presetLabel$ = "Stereo Fibonacci: Offset"
        ui_algorithm = 8
        ui_duration = 3.0
        sfib_num = 12
        sfib_L1 = 1
        sfib_L2 = 2
        sfib_R1 = 3
        sfib_R2 = 5
    elsif .n = 19
        presetLabel$ = "Swing: Shuffle 120"
        ui_algorithm = 9
        ui_duration = 2.0
        swing_tempo = 120
        swing_delay = 0.08
    elsif .n = 20
        presetLabel$ = "Swing: Lazy 90"
        ui_algorithm = 9
        ui_duration = 3.0
        swing_tempo = 90
        swing_delay = 0.12
    endif

    presetAlgo = ui_algorithm
    @describeSettings
    presetSig$ = describeSig$
endproc

procedure syncShared
    # Clamp shared settings and publish the working variables used by the DSP.
    if ui_wet_dry < 0
        ui_wet_dry = 0
    elsif ui_wet_dry > 100
        ui_wet_dry = 100
    endif
    if ui_random_seed < 0
        ui_random_seed = 0
    endif

    wet_dry_percent = ui_wet_dry
    random_seed = ui_random_seed
    draw_visualization = ui_draw_visualization
    play_after_processing = ui_play_after_processing
    wet_level = wet_dry_percent / 100
    dry_level = 1 - wet_level
    duration_seconds = ui_duration
endproc

procedure describeSettings
    # Builds algoParams$ (Summary panel text) and describeSig$ (used to
    # detect whether a loaded preset has since been edited).
    if ui_algorithm = 1
        algoParams$ = "First " + fixed$(accel_first, 3) + " s | Pulses " + string$(accel_pulses) + " | Gap ratio " + fixed$(accel_shrink, 3)
    elsif ui_algorithm = 2
        algoParams$ = "First " + fixed$(ball_first, 3) + " s | g " + fixed$(ball_gravity, 2) + " | v0 " + fixed$(ball_velocity, 2) + " | restitution " + fixed$(ball_bounce, 2)
    elsif ui_algorithm = 3
        algoParams$ = "Taps " + fixed$(burst_tap1, 2) + "/" + fixed$(burst_tap2, 2) + " s | Bursts " + string$(burst_num) + " x " + string$(burst_points) + " | sigma " + fixed$(burst_std, 3) + " s"
    elsif ui_algorithm = 4
        algoParams$ = "Euclidean E(" + string$(euclid_pulses) + "," + string$(euclid_steps) + ")"
    elsif ui_algorithm = 5
        algoParams$ = "Requested " + string$(fib_num) + " | Scale " + fixed$(fib_scale, 1) + " | Jitter sigma " + fixed$(fib_jitter, 3) + " s"
    elsif ui_algorithm = 6
        algoParams$ = "Impulses " + string$(golden_num) + " | Margin " + fixed$(golden_margin, 3) + " s"
    elsif ui_algorithm = 7
        algoParams$ = "Initial gap " + fixed$(walk_gap, 3) + " s | Step sigma " + fixed$(walk_var, 3) + " s"
    elsif ui_algorithm = 8
        algoParams$ = "Requested " + string$(sfib_num) + "/ch | L seeds " + string$(sfib_L1) + "," + string$(sfib_L2) + " | R seeds " + string$(sfib_R1) + "," + string$(sfib_R2)
    else
        algoParams$ = "Tempo " + fixed$(swing_tempo, 1) + " BPM | Alternate delay " + fixed$(swing_delay * 1000, 1) + " ms"
    endif
    describeSig$ = string$(ui_algorithm) + "|" + fixed$(ui_duration, 4) + "|" + algoParams$
endproc

procedure validateSettings
    # Shared by Step 1 OK/Apply and Step 2 OK/Apply.
    @syncShared
    algorithm$ = algoName$[ui_algorithm]
    usesRandom = 0

    if ui_algorithm = 1
        if accel_first >= duration_seconds
            exitScript: "Accelerando: First hit time must be shorter than IR duration."
        endif
        if accel_shrink >= 1
            exitScript: "Accelerando: Gap shrink ratio must be greater than 0 and smaller than 1."
        endif
        if accel_pulses > 5000
            exitScript: "Accelerando: Number of pulses is limited to 5000."
        endif
    elsif ui_algorithm = 2
        if ball_first >= duration_seconds
            exitScript: "Bouncing Ball: First bounce must be shorter than IR duration."
        endif
        if ball_bounce >= 1
            exitScript: "Bouncing Ball: Bounce coefficient must be greater than 0 and smaller than 1."
        endif
    elsif ui_algorithm = 3
        usesRandom = 1
        if burst_num * burst_points > 5000
            exitScript: "Bursts & Taps: total burst points are limited to 5000."
        endif
    elsif ui_algorithm = 4
        if euclid_pulses > euclid_steps
            exitScript: "Euclidean Rhythm: Active pulses cannot exceed total steps."
        endif
        if euclid_steps > 10000
            exitScript: "Euclidean Rhythm: Total steps are limited to 10000."
        endif
    elsif ui_algorithm = 5
        usesRandom = 1
        if fib_num > 80
            exitScript: "Fibonacci: Number of impulses is limited to 80."
        endif
    elsif ui_algorithm = 6
        if 2 * golden_margin >= duration_seconds
            exitScript: "Golden Angle: Margin must be smaller than half the IR duration."
        endif
        if golden_num > 5000
            exitScript: "Golden Angle: Number of impulses is limited to 5000."
        endif
    elsif ui_algorithm = 7
        usesRandom = 1
    elsif ui_algorithm = 8
        usesRandom = 1
        if sfib_num > 80
            exitScript: "Stereo Fibonacci: Number of impulses is limited to 80."
        endif
    else
        if swing_delay >= 60 / swing_tempo
            exitScript: "Swing: Swing delay must be shorter than one beat."
        endif
    endif

    @describeSettings

    if presetLabel$ = "Manual" or ui_algorithm <> presetAlgo
        displayPreset$ = "Manual"
    elsif describeSig$ = presetSig$
        displayPreset$ = presetLabel$
    else
        displayPreset$ = presetLabel$ + " (edited)"
    endif
endproc
