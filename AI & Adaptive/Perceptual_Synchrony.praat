# ============================================================
# Praat AudioTools - Perceptual_Synchrony.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 4.1 (2027)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Perceptual Synchrony explores the compositional relationships between
#   two independent sonic voices. Through multidimensional morphological
#   analysis, relational matching and controlled temporal transformation,
#   it enables the composer to investigate synchrony, delayed resonance,
#   complementarity, contrast and evolving degrees of temporal
#   independence while preserving the sonic identity of each voice.
#
#   Six interaction modes: Independent Correspondence, Morphological
#   Synchrony, Delayed Resonance, Complementarity, Morphological Contrast,
#   Convergence and Divergence.
#
#   Morphological affinity sets how far acoustic resemblance decides which
#   events are related. Temporal coupling sets how far their timing is
#   changed. The two are independent.
#
#   Select two Sounds. The first in the list is A, the second is B.
#   Written for Praat 6.3 or later.
#
# Changelog v4.1 (2027):
#   - CONSOLIDATION. Perceptual Synchrony is now one compositional system.
#     Both Legacy forms of the v3.2 method are removed: architecture
#     selection, Enhance Only, Align + Enhance, effect presets, the
#     derivative-threshold detector, category-gated matching, the old
#     warping of B to A, spectral and gain enhancement, stereo binding,
#     and their dialog, picture and messages.
#   - The compositional engine, its parameter values, presets, picture,
#     Tables and measurements are unchanged.
#   - FORM: Compositional Settings, then Output and Exploration.
#   - Variables that were assigned but never used are removed.
#
# Changelog v4.0 (2027):
#   - NEW ARCHITECTURE: Relational Composition. Two continuous voices keep
#     their identity; the relation between them is composed. Five layers:
#     1 acoustic analysis, 2 morphological events, 3 relational graph,
#     4 temporal organization, 5 audio realization.
#   - EVENTS are regions between boundaries (change of state at three
#     time scales plus energy valleys), not crossings of a derivative
#     threshold. Slow gestures are found. The five categories of v3.2
#     remain as descriptive labels and no longer decide eligibility.
#   - AFFINITY is continuous: dynamic, spectral, articulatory, duration,
#     periodicity and (where it exists) pitch agreement, in five profiles.
#   - EVIDENCE: a shuffling test reports whether the material contains a
#     common order of gestures. Every selected relation is marked as a close
#     acoustic match or as imposed by the composition.
#   - GRAPH AND ANCHORS are separate. The graph is many-to-many; the
#     anchors are a chronological chain found by dynamic programming that
#     can be realized within the displacement and stretch limits.
#   - SIX MODES: Independent Correspondence, Morphological Synchrony,
#     Delayed Resonance, Complementarity, Morphological Contrast,
#     Convergence and Divergence. Affinity (how far morphology decides
#     the choice of relations) and coupling (how far time is changed) are
#     independent: realized lag = lag + coupling * (target - lag).
#   - FORMAL TRAJECTORIES follow the output time. In Convergence and
#     Divergence the trajectory shapes the distance between the voices.
#   - REALIZATION by waveform-matched splicing: no pitch analysis, all
#     channels together, unmodified regions are exact copies. Pauses are
#     elastic and take time changes before sounding material does. No
#     boosts, filters or separate normalization; no source is cut.
#   - REPORT of asked and achieved values measured in the output, a new
#     picture, and five optional Tables.
#   - LEGACY MODE keeps the v3.2 method in two forms. Both: no crash when
#     drawing is off; Sounds may start at any time; a result without
#     matches is named NOMATCH, not ALIGNED. Corrected form only: warp
#     anchors advance in both sounds and are used once; enhancement
#     follows the achieved position of B; boosts no longer multiply; the
#     relative level of the voices is kept; the longer sound is not cut;
#     no negative gains at extreme width.
#   - FORM: the less used v3.2 controls and the new detailed settings are
#     in dialogs (Open_detailed_settings).
#
# Changelog v3.2:
#   - VISUALIZATION STANDARDIZATION ONLY; gesture analysis, clustering,
#     alignment, binding effects and audio rendering are unchanged.
#   - Adopted the Praat AudioTools 8-inch page/grid convention with
#     explicit inner viewports and safe vertical spacing.
#   - Standardized title/subtitle hierarchy, font sizes, neutral panel
#     backgrounds, reference styling and the bottom summary strip.
#   - Unified centroid and intensity colours across Sound A and Sound B
#     because the curves carry the same semantic meaning in both panels.
#   - Escaped underscores in sound names used in drawn text.
#   - Restores the full-page viewport at the end so Picture export and
#     clipboard operations capture the complete visualization.
#
# Changelog v3.1:
#   - Alignment tier: inter-anchor segments now form real plateaus
#     (leading point placed just after the previous anchor, so Praat no
#     longer silently drops a second point at an existing time)
#   - Alignment tier: feedback walk tracks achievedOut (where output time
#     has actually reached) instead of prevTimeA (where the anchor was
#     supposed to land), so a clamped segment is compensated by the next
#   - Alignment tier: the FINAL segment now holds finalStretch as a
#     plateau instead of ramping into it from the last anchor's factor
#   - Alignment tier: the segment guard has an else branch - an overshoot
#     compresses at the 0.5 floor and is accounted for, and a too-close
#     anchor is folded into the next segment instead of advancing
#     prevTimeB past unaccounted input time
#   - Alignment tier: clamp / overshoot / too-close counts and the
#     achieved-vs-target duration are now reported; tail clamps counted
#   - Clustering: gesture-pair candidates are deduplicated at append
#     time (overlapping local windows and the structural pass could
#     propose the same pair two or three times, and the greedy selector
#     only gated on per-gesture counts, so a duplicate could be selected
#     twice)
#   - Shape analysis: minIntBefore was computed by a test that could
#     never be true and kept its initial value for every gesture; it now
#     has its own pass
#
# Changelog v3.0:
#   - Refactored with procedures (reduced repetition)
#   - Added TRUE TIME-ALIGNMENT mode (duration tier warping)
#   - Two modes: "Enhance Only" vs "Align + Enhance"
#   - Improved documentation and code structure
#   - Fixed: lowercase variable prefixes for Praat compatibility
# ============================================================

# === INPUT VALIDATION ===
if numberOfSelected("Sound") <> 2
    exitScript: "Please select exactly TWO Sound objects."
endif

soundA = selected("Sound", 1)
soundB = selected("Sound", 2)
nameA$ = selected$("Sound", 1)
nameB$ = selected$("Sound", 2)

form Perceptual Synchrony
    comment === Compositional Settings (a preset sets the next four) ===
    optionmenu Preset 1
        option Custom
        option Independent Voices
        option Hidden Correspondences
        option Morphological Unison
        option Distant Echoes
        option Reciprocal Dialogue
        option Complementary Counterpoint
        option Contrasting Voices
        option Converging Voices
        option Meeting and Separation
        option Episodic Encounters
        option Fluid Counterpoint
        option Articulatory Dialogue
        option Spectral Dialogue
    optionmenu Interaction_mode 2
        option Independent Correspondence
        option Morphological Synchrony
        option Delayed Resonance
        option Complementarity
        option Morphological Contrast
        option Convergence and Divergence
    real Morphological_affinity 0.7
    real Temporal_coupling 0.7
    optionmenu Formal_trajectory 1
        option Stationary
        option Gradual Convergence
        option Gradual Divergence
        option Convergence-Divergence
        option Divergence-Convergence
        option Cyclic Coupling
        option Episodic Coupling
    optionmenu Voice_roles 1
        option A fixed, B adaptive
        option B fixed, A adaptive
        option Both adaptive
        option Neither modified
    comment === Output and Exploration ===
    optionmenu Output_mode 1
        option Stereo composite
        option Transformed Voice A
        option Transformed Voice B
        option Both voices and composite
        option Analysis only
    integer Random_seed 0
    boolean Open_detailed_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ============================================================
# SETTINGS
# ============================================================
rcModeName$[1] = "Independent Correspondence"
rcModeName$[2] = "Morphological Synchrony"
rcModeName$[3] = "Delayed Resonance"
rcModeName$[4] = "Complementarity"
rcModeName$[5] = "Morphological Contrast"
rcModeName$[6] = "Convergence and Divergence"
rcPresetName$[1] = "Custom"
rcPresetName$[2] = "Independent Voices"
rcPresetName$[3] = "Hidden Correspondences"
rcPresetName$[4] = "Morphological Unison"
rcPresetName$[5] = "Distant Echoes"
rcPresetName$[6] = "Reciprocal Dialogue"
rcPresetName$[7] = "Complementary Counterpoint"
rcPresetName$[8] = "Contrasting Voices"
rcPresetName$[9] = "Converging Voices"
rcPresetName$[10] = "Meeting and Separation"
rcPresetName$[11] = "Episodic Encounters"
rcPresetName$[12] = "Fluid Counterpoint"
rcPresetName$[13] = "Articulatory Dialogue"
rcPresetName$[14] = "Spectral Dialogue"
rcTrajName$[1] = "Stationary"
rcTrajName$[2] = "Gradual Convergence"
rcTrajName$[3] = "Gradual Divergence"
rcTrajName$[4] = "Convergence-Divergence"
rcTrajName$[5] = "Divergence-Convergence"
rcTrajName$[6] = "Cyclic Coupling"
rcTrajName$[7] = "Episodic Coupling"
rcRole$[1] = "A fixed, B adaptive"
rcRole$[2] = "B fixed, A adaptive"
rcRole$[3] = "both adaptive"
rcRole$[4] = "neither modified"
rcProfile$[1] = "Global"
rcProfile$[2] = "Dynamic"
rcProfile$[3] = "Spectral"
rcProfile$[4] = "Articulatory"
rcProfile$[5] = "Melodic"
rcBasis$[1] = "similarity"
rcBasis$[2] = "complementarity"
rcBasis$[3] = "contrast"
rcDirName$[1] = "B answers A"
rcDirName$[2] = "A answers B"
rcDirName$[3] = "reciprocal"

nNotes = 0
formMode = interaction_mode
formAffinity = morphological_affinity
formCoupling = temporal_coupling
formTrajectory = formal_trajectory
@compositionStandards: 0

if open_detailed_settings
    # ---- Detailed settings 1/2: analysis ----
    repeat
        beginPause: "Detailed settings 1/2: analysis, events, affinity"
            comment: "Analysis"
            positive: "Analysis_window_ms", string$(analysis_window_ms)
            positive: "Analysis_step_ms", string$(analysis_step_ms)
            real: "Temporal_smoothing_ms", string$(temporal_smoothing_ms)
            real: "Shared_normalization", string$(shared_normalization)
            comment: "Events (sensitivity 0 to 1: higher = more and shorter events)"
            real: "Event_sensitivity", string$(event_sensitivity)
            positive: "Segmentation_scale_ms", string$(segmentation_scale_ms)
            positive: "Minimum_event_ms", string$(minimum_event_ms)
            positive: "Maximum_event_ms", string$(maximum_event_ms)
            comment: "Affinity"
            optionmenu: "Affinity_profile", affinity_profile
                option: "Global Morphological Affinity"
                option: "Dynamic Affinity"
                option: "Spectral Affinity"
                option: "Articulatory Affinity"
                option: "Melodic Affinity"
            real: "Matching_threshold", string$(matching_threshold)
            natural: "Contour_points", string$(contour_points)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @compositionStandards: 1
        endif
    until clicked <> 2
    # ---- Detailed settings 2/2: composition ----
    # Only the controls used by the chosen mode are shown.
    repeat
        beginPause: "Detailed settings 2/2: " + rcModeName$[interaction_mode]
            if interaction_mode = 3
                real: "Minimum_delay_s", string$(minimum_delay_s)
                real: "Preferred_delay_s", string$(preferred_delay_s)
                real: "Maximum_delay_s", string$(maximum_delay_s)
                real: "Delay_variability_s", string$(delay_variability_s)
                optionmenu: "Response_direction", response_direction
                    option: "B answers A"
                    option: "A answers B"
                    option: "Reciprocal"
            elsif interaction_mode = 4
                real: "Overlap_allowance", string$(overlap_allowance)
            elsif interaction_mode = 6
                real: "Separation_s", string$(separation_s)
            endif
            if interaction_mode > 1
                optionmenu: "Relation_basis", relation_basis
                    option: "As the mode defines"
                    option: "Similarity"
                    option: "Complementarity"
                    option: "Contrast"
                positive: "Maximum_displacement_s", string$(maximum_displacement_s)
                positive: "Minimum_stretch", string$(minimum_stretch)
                positive: "Maximum_stretch", string$(maximum_stretch)
                boolean: "Elastic_pauses", elastic_pauses
                if interaction_mode < 6
                    real: "Minimum_coupling", string$(minimum_coupling)
                endif
                natural: "Trajectory_cycles", string$(trajectory_cycles)
                if voice_roles = 3
                    real: "Adaptation_balance", string$(adaptation_balance)
                endif
            endif
            real: "Global_offset_s", string$(global_offset_s)
            optionmenu: "Duration_policy", duration_policy
                option: "Preserve both complete sources"
                option: "Duration of the reference voice"
                option: "Output_duration_s below"
            positive: "Output_duration_s", string$(output_duration_s)
            boolean: "Allow_truncation", allow_truncation
            real: "Voice_separation", string$(voice_separation)
            boolean: "Normalize_voices", normalize_voices
            boolean: "Keep_tables", keep_tables
        clicked = endPause: "Cancel", "Standards", "Compose", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @compositionStandards: 2
        endif
    until clicked <> 2
endif

# ============================================================
# RUN
# ============================================================
@checkSettings
clearinfo
writeInfoLine: "=============================================="
appendInfoLine: "  PERCEPTUAL SYNCHRONY v4.1"
appendInfoLine: "=============================================="
# The seed serves the shuffling test and the delay variability.
rcSeed = random_seed
if random_seed = 0
    rcSeed = randomInteger(1, 999999)
endif
random_initializeWithSeedUnsafelyButPredictably(rcSeed)
for i to 5000
    rcJitter[i] = randomGauss(0, 1)
endfor
evidence$ = "not tested"
@perceptualSynchrony
random_initializeSafelyAndUnpredictably()

# ============================================================
# STANDARDS, PRESETS, CHECKS
# ============================================================

# .page: 0 = everything, 1 = analysis dialog, 2 = composition dialog
procedure compositionStandards: .page
    if .page <> 2
        analysis_window_ms = 25
        analysis_step_ms = 10
        temporal_smoothing_ms = 40
        shared_normalization = 0.3
        event_sensitivity = 0.5
        segmentation_scale_ms = 120
        minimum_event_ms = 80
        maximum_event_ms = 1500
        affinity_profile = 1
        matching_threshold = 0.5
        contour_points = 16
    endif
    if .page <> 1
        minimum_delay_s = 0.15
        preferred_delay_s = 0.4
        maximum_delay_s = 0.8
        delay_variability_s = 0
        response_direction = 1
        overlap_allowance = 0.2
        separation_s = 0.5
        relation_basis = 1
        maximum_displacement_s = 1
        minimum_stretch = 0.8
        maximum_stretch = 1.25
        elastic_pauses = 1
        pauseMin = 0.4
        pauseMax = 2.5
        minimum_coupling = 0
        trajectory_cycles = 2
        adaptation_balance = 0.5
        global_offset_s = 0
        duration_policy = 1
        output_duration_s = 10
        allow_truncation = 0
        voice_separation = 1
        normalize_voices = 0
        keep_tables = 0
    endif
    # Presets set the relational strategy only. Voice roles, output, seed,
    # offset, levels, duration policy, drawing and playback stay as chosen.
    interaction_mode = formMode
    morphological_affinity = formAffinity
    temporal_coupling = formCoupling
    formal_trajectory = formTrajectory
    if preset > 1
        formal_trajectory = 1
    endif
    if preset = 2
        # Independent Voices
        interaction_mode = 1
        morphological_affinity = 0.5
        temporal_coupling = 0
    elsif preset = 3
        # Hidden Correspondences: very selective, hardly moved
        interaction_mode = 2
        morphological_affinity = 1
        temporal_coupling = 0.15
        matching_threshold = 0.6
    elsif preset = 4
        # Morphological Unison
        interaction_mode = 2
        morphological_affinity = 0.8
        temporal_coupling = 1
    elsif preset = 5
        # Distant Echoes: long, one-directional, irregular
        interaction_mode = 3
        morphological_affinity = 0.8
        temporal_coupling = 0.9
        minimum_delay_s = 0.5
        preferred_delay_s = 0.8
        maximum_delay_s = 1.2
        delay_variability_s = 0.1
        maximum_displacement_s = 1.5
    elsif preset = 6
        # Reciprocal Dialogue: short answers in alternating direction
        interaction_mode = 3
        morphological_affinity = 0.6
        temporal_coupling = 1
        minimum_delay_s = 0.1
        preferred_delay_s = 0.22
        maximum_delay_s = 0.4
        response_direction = 3
    elsif preset = 7
        # Complementary Counterpoint
        interaction_mode = 4
        morphological_affinity = 0.7
        temporal_coupling = 1
        matching_threshold = 0.4
        overlap_allowance = 0.15
        maximum_displacement_s = 1.5
    elsif preset = 8
        # Contrasting Voices: opposed events made simultaneous
        interaction_mode = 5
        morphological_affinity = 0.8
        temporal_coupling = 0.9
        matching_threshold = 0.45
    elsif preset = 9
        # Converging Voices
        interaction_mode = 2
        morphological_affinity = 0.7
        temporal_coupling = 1
        formal_trajectory = 2
    elsif preset = 10
        # Meeting and Separation: the distance itself has a form
        interaction_mode = 6
        morphological_affinity = 0.7
        temporal_coupling = 1
        formal_trajectory = 4
        separation_s = 0.5
    elsif preset = 11
        # Episodic Encounters
        interaction_mode = 2
        morphological_affinity = 0.7
        temporal_coupling = 1
        formal_trajectory = 7
        trajectory_cycles = 2
    elsif preset = 12
        # Fluid Counterpoint: small free delays, breathing coupling
        interaction_mode = 3
        morphological_affinity = 0.4
        temporal_coupling = 0.7
        minimum_coupling = 0.2
        formal_trajectory = 6
        trajectory_cycles = 2
        minimum_delay_s = 0.05
        preferred_delay_s = 0.15
        maximum_delay_s = 0.35
        delay_variability_s = 0.08
    elsif preset = 13
        # Articulatory Dialogue: short events, attack and decay
        interaction_mode = 3
        morphological_affinity = 0.9
        temporal_coupling = 0.9
        affinity_profile = 4
        event_sensitivity = 0.7
        segmentation_scale_ms = 80
        minimum_event_ms = 60
        minimum_delay_s = 0.08
        preferred_delay_s = 0.15
        maximum_delay_s = 0.3
    elsif preset = 14
        # Spectral Dialogue: broad events, spectral contour, A answers B
        interaction_mode = 3
        morphological_affinity = 0.9
        temporal_coupling = 0.9
        affinity_profile = 3
        event_sensitivity = 0.35
        segmentation_scale_ms = 200
        temporal_smoothing_ms = 60
        minimum_delay_s = 0.2
        preferred_delay_s = 0.35
        maximum_delay_s = 0.6
        response_direction = 2
    endif
endproc

procedure clampTo: .name$, .in, .lo, .hi
    .v = min(.hi, max(.lo, .in))
    if .v <> .in
        @rcNote: .name$ + " was outside its range and was set to " + string$(.v) + "."
    endif
endproc

procedure checkSettings
    if preset > 1 and formMode <> interaction_mode
        @rcNote: "The preset defines the interaction mode; the mode in the form was not used."
    endif
    if random_seed < 0
        exitScript: "Random_seed must be 0 or a positive integer."
    endif
    if minimum_stretch > 1 or maximum_stretch < 1
        exitScript: "Minimum_stretch must be at most 1 and Maximum_stretch at least 1."
    endif
    if minimum_event_ms > maximum_event_ms
        exitScript: "Minimum_event_ms must not exceed Maximum_event_ms."
    endif
    if minimum_delay_s > maximum_delay_s
        exitScript: "Minimum_delay_s must not exceed Maximum_delay_s."
    endif
    @clampTo: "Morphological_affinity", morphological_affinity, 0, 1
    morphological_affinity = clampTo.v
    @clampTo: "Temporal_coupling", temporal_coupling, 0, 1
    temporal_coupling = clampTo.v
    @clampTo: "Minimum_coupling", minimum_coupling, 0, temporal_coupling
    minimum_coupling = clampTo.v
    @clampTo: "Shared_normalization", shared_normalization, 0, 1
    shared_normalization = clampTo.v
    @clampTo: "Event_sensitivity", event_sensitivity, 0, 1
    event_sensitivity = clampTo.v
    @clampTo: "Matching_threshold", matching_threshold, 0, 0.99
    matching_threshold = clampTo.v
    @clampTo: "Adaptation_balance", adaptation_balance, 0, 1
    adaptation_balance = clampTo.v
    @clampTo: "Overlap_allowance", overlap_allowance, 0, 0.9
    overlap_allowance = clampTo.v
    @clampTo: "Voice_separation", voice_separation, 0, 1
    voice_separation = clampTo.v
    @clampTo: "Minimum_stretch", minimum_stretch, 0.5, 1
    minimum_stretch = clampTo.v
    @clampTo: "Maximum_stretch", maximum_stretch, 1, 2
    maximum_stretch = clampTo.v
    @clampTo: "Contour_points", contour_points, 8, 64
    contour_points = clampTo.v
    @clampTo: "Analysis_step_ms", analysis_step_ms, 2, 50
    analysis_step_ms = clampTo.v
    @clampTo: "Analysis_window_ms", analysis_window_ms, 5, 100
    analysis_window_ms = clampTo.v
    @clampTo: "Temporal_smoothing_ms", temporal_smoothing_ms, 0, 500
    temporal_smoothing_ms = clampTo.v
    @clampTo: "Minimum_delay_s", minimum_delay_s, 0, 60
    minimum_delay_s = clampTo.v
    @clampTo: "Separation_s", separation_s, 0, 60
    separation_s = clampTo.v
    pauseMin = min(pauseMin, minimum_stretch)
    pauseMax = max(pauseMax, maximum_stretch)
endproc

# ############################################################
# PERCEPTUAL SYNCHRONY: THE FIVE LAYERS
#   Layer 1  acoustic analysis            @rcAnalyse
#   Layer 2  morphological events         @rcEvents, @rcDescribe
#   Layer 3  relational graph             @rcAffinity, @rcEvidence
#   Layer 4  temporal organization        @rcTargets, @rcChain, @rcMapping
#   Layer 5  audio realization            @rcRender
# Voice 1 = Sound A, voice 2 = Sound B. Times inside this part run from
# 0 (the start of each Sound) to its duration.
# ############################################################

procedure perceptualSynchrony
    rcTimer = stopwatch
    @rcPrepare
    appendInfoLine: "Layer 1-2: analysis and morphological events..."
    @rcAnalyse: 1
    @rcAnalyse: 2
    @rcNormalize
    nEv = 0
    @rcEvents: 1
    @rcEvents: 2
    evN[1] = evLast[1]
    evN[2] = nEv - evLast[1]
    evOff[1] = 0
    evOff[2] = evN[1]
    appendInfoLine: "  Events: A ", evN[1], ", B ", evN[2]
    rcPossible = 1
    if evN[1] = 0 or evN[2] = 0
        rcPossible = 0
        @rcNote: "No events in " + if evN[1] = 0 then "Sound A" else "Sound B" fi + ": no relationship can be formed, and no timing is changed."
    endif
    nSel = 0
    evidenceP = undefined
    lagEstimate = undefined
    if rcPossible
        appendInfoLine: "Layer 3: relational graph..."
        @rcAffinity
        @rcEvidence
        appendInfoLine: "Layer 4: temporal organization..."
        @rcTargets
        @rcChain
        if interaction_mode = 4 and rcMoves and nSel > 0
            @rcComplement
        endif
    endif
    @rcMapping
    appendInfoLine: "Layer 5: realization..."
    @rcSplice: 1
    @rcSplice: 2
    @rcMeasure
    @rcCheckOutput
    if output_mode < 5
        @rcRender
    endif
    if keep_tables
        @rcTables
    endif
    rcTime = stopwatch
    @rcReport
    if draw_visualization
        @rcDraw
    endif
    removeObject: rcWork[1], rcWork[2]
    @rcFinish
endproc

procedure rcNote: .s$
    nNotes = nNotes + 1
    rcNote$[nNotes] = .s$
endproc

procedure rcPrepare
    rcSrc[1] = soundA
    rcSrc[2] = soundB
    rcName$[1] = nameA$
    rcName$[2] = nameB$
    for v to 2
        selectObject: rcSrc[v]
        rcDur[v] = Get total duration
        rcSR[v] = Get sampling frequency
        rcCh[v] = Get number of channels
        rcPeak[v] = Get absolute extremum: 0, 0, "None"
        if rcDur[v] < 0.1
            exitScript: "Both Sounds must last at least 0.1 s."
        endif
    endfor
    srOut = max(rcSR[1], rcSR[2])
    for v to 2
        # Working copy: all channels, time from 0, common sampling rate.
        selectObject: rcSrc[v]
        .c = Copy: "rc_work"
        Shift times to: "start time", 0
        if rcSR[v] <> srOut
            .r = Resample: srOut, 50
            removeObject: .c
            .c = .r
            @rcNote: "Sound " + mid$("AB", v, 1) + " was resampled from " + string$(rcSR[v]) + " to " + string$(srOut) + " Hz to share the output timeline."
        endif
        rcWork[v] = .c
        rcNs[v] = Get number of samples
    endfor
    # Both voices are analysed in the band that both contain.
    fMax = min(10000, min(rcSR[1], rcSR[2]) / 2)
    stepS = analysis_step_ms / 1000
    nFr[1] = max(1, floor(rcDur[1] / stepS))
    nFr[2] = max(1, floor(rcDur[2] / stepS))
    .m = max(nFr[1], nFr[2])
    # raw descriptors
    xE## = zero##(2, .m)
    xC## = zero##(2, .m)
    xS## = zero##(2, .m)
    xB## = zero##(2, .m)
    xH## = zero##(2, .m)
    xP## = zero##(2, .m)
    xF## = zero##(2, .m)
    act## = zero##(2, .m)
    # normalized descriptors
    nE## = zero##(2, .m)
    nC## = zero##(2, .m)
    nS## = zero##(2, .m)
    bnd## = zero##(2, .m)
    actSum## = zero##(2, .m + 1)
endproc

# ------------------------------------------------------------
# LAYER 1: descriptors, each with one purpose
#   E energy (dB)             dynamic contour, activity, attack, decay
#   C spectral centre (oct)   spectral contour
#   S spectral spread (oct)   dense or sparse spectrum
#   F spectral flux (0..1)    local temporal activity
#   H periodicity (0..1)      tonal or noisy; from harmonicity, so that
#                             silent and noisy frames give 0, never -200
#   P pitch (semitones)       melodic contour; stays undefined (0 here)
#                             where there is no reliable pitch
#   B high/low balance (dB)   descriptive labels only (it follows C)
# These are acoustic measurements, not measurements of perception.
# ------------------------------------------------------------
procedure rcAnalyse: .v
    .n = nFr[.v]
    selectObject: rcWork[.v]
    if rcCh[.v] > 1
        .mono = Convert to mono
    else
        .mono = Copy: "rc_mono"
    endif
    .pad = max(0.1, 2 * analysis_window_ms / 1000)
    .long = Extract part: -.pad, rcDur[.v] + .pad, "rectangular", 1, "yes"
    .spec = noprogress To Spectrogram: analysis_window_ms / 1000, fMax, stepS, 40, "Gaussian"
    .mat = To Matrix
    .rows = Get number of rows
    .cols = Get number of columns
    .x1 = Get x of column: 1
    .dx = Get column distance
    .y1 = Get y of row: 1
    .dy = Get row distance
    # column nearest to the centre of frame 1
    .c0 = round((stepS / 2 - .x1) / .dx)
    .one# = zero#(.rows) + 1
    .lf# = zero#(.rows)
    .lo# = zero#(.rows)
    .hi# = zero#(.rows)
    for .r to .rows
        .f = .y1 + (.r - 1) * .dy
        if .f >= 60
            .lf#[.r] = log2(.f / 100)
        endif
        .lo#[.r] = if .f <= 1000 then 1 else 0 fi
        .hi#[.r] = if .f >= 2000 then 1 else 0 fi
    endfor
    .p## = Get all values
    .tot# = mul#(.one#, .p##)
    .m1# = mul#(.lf#, .p##)
    .m2# = mul#(.lf# * .lf#, .p##)
    .pl# = mul#(.lo#, .p##)
    .ph# = mul#(.hi#, .p##)
    # Flux: distance between successive spectra of unit energy
    rcTot# = .tot#
    Formula: "if rcTot#[col] > 1e-20 then sqrt(self / rcTot#[col]) else 0 fi"
    .mat2 = Copy: "rc_flux"
    Formula: "if col = 1 then 0 else (object[" + string$(.mat) + ", row, col] - object[" + string$(.mat) + ", row, col - 1]) ^ 2 fi"
    .p## = Get all values
    .fl# = mul#(.one#, .p##)
    removeObject: .spec, .mat, .mat2
    selectObject: .long
    .harm = noprogress To Harmonicity (cc): stepS, 75, 0.1, 1
    selectObject: .long
    .pitch = noprogress To Pitch: stepS, 75, 600
    for .i to .n
        .c = min(.cols, max(1, .c0 + .i))
        .t = .tot#[.c]
        xE##[.v, .i] = 10 * log10(.t + 1e-20)
        if .t > 1e-20
            .mu = .m1#[.c] / .t
            xC##[.v, .i] = .mu
            xS##[.v, .i] = sqrt(max(0, .m2#[.c] / .t - .mu ^ 2))
            xB##[.v, .i] = 10 * log10((.ph#[.c] + 1e-6 * .t) / (.pl#[.c] + 1e-6 * .t))
            xF##[.v, .i] = sqrt(min(1, .fl#[.c] / 2))
        endif
    endfor
    selectObject: .harm
    for .i to .n
        .h = Get value at time: (.i - 0.5) * stepS, "nearest"
        if .h <> undefined
            if .h > -100
                xH##[.v, .i] = 1 / (1 + 10 ^ (-.h / 10))
            endif
        endif
    endfor
    selectObject: .pitch
    for .i to .n
        .f = Get value at time: (.i - 0.5) * stepS, "Hertz", "linear"
        if .f <> undefined
            xP##[.v, .i] = 12 * log2(.f / 100) + 100
        endif
    endfor
    removeObject: .harm, .pitch, .long, .mono

    # Activity: clearly above the background of this recording. A texture
    # without quiet moments is active throughout.
    .e# = zero#(.n)
    for .i to .n
        .e#[.i] = xE##[.v, .i]
    endfor
    .s# = sort#(.e#)
    .loE = .s#[max(1, round(0.05 * .n))]
    .hiE = .s#[max(1, round(0.95 * .n))]
    rcSilent[.v] = if rcPeak[.v] < 1e-5 or .hiE < -150 then 1 else 0 fi
    if .hiE - .loE > 12
        rcThr[.v] = max(.loE + 0.25 * (.hiE - .loE), .hiE - 45)
    else
        rcThr[.v] = .loE - 6
    endif
    for .i to .n
        act##[.v, .i] = if .e#[.i] > rcThr[.v] and .e#[.i] > -150 and rcSilent[.v] = 0 then 1 else 0 fi
    endfor
    # close interruptions under 60 ms, then drop islands under 30 ms
    for .pass to 2
        .state = .pass - 1
        .maxRun = if .pass = 1 then 0.06 else 0.03 fi
        .run = 0
        for .i to .n
            if act##[.v, .i] = .state
                .run = .run + 1
            else
                if .run > 0 and .run * stepS < .maxRun and (.i - .run > 1)
                    for .j from .i - .run to .i - 1
                        act##[.v, .j] = 1 - .state
                    endfor
                endif
                .run = 0
            endif
        endfor
    endfor
    for .i to .n
        actSum##[.v, .i + 1] = actSum##[.v, .i] + act##[.v, .i]
    endfor
    actTime[.v] = actSum##[.v, .n + 1] * stepS
endproc

# Robust ranges (5th to 95th percentile of the active frames), within each
# recording and shared by both. The mixture keeps part of the real
# differences between the recordings. A range never falls below a minimum,
# so the small fluctuations of a steady sound are not blown up.
procedure rcNormalize
    .min[1] = 12
    .min[2] = 1
    .min[3] = 0.5
    for .d to 3
        .all# = zero#(nFr[1] + nFr[2])
        .na = 0
        for .v to 2
            .x# = zero#(nFr[.v])
            .k = 0
            for .i to nFr[.v]
                if act##[.v, .i] > 0
                    .k = .k + 1
                    .y = if .d = 1 then xE##[.v, .i] else if .d = 2 then xC##[.v, .i] else xS##[.v, .i] fi fi
                    .x#[.k] = .y
                    .na = .na + 1
                    .all#[.na] = .y
                endif
            endfor
            @rcRange: .x#, .k, .min[.d]
            rcLo[.v, .d] = rcRange.lo
            rcWd[.v, .d] = rcRange.wd
        endfor
        @rcRange: .all#, .na, .min[.d]
        rcLo[3, .d] = rcRange.lo
        rcWd[3, .d] = rcRange.wd
    endfor
    .w = shared_normalization
    .half = round(temporal_smoothing_ms / 1000 / stepS / 2)
    for .v to 2
        for .d to 3
            .cum# = zero#(nFr[.v] + 1)
            for .i to nFr[.v]
                .y = if .d = 1 then xE##[.v, .i] else if .d = 2 then xC##[.v, .i] else xS##[.v, .i] fi fi
                .y = (1 - .w) * (.y - rcLo[.v, .d]) / rcWd[.v, .d] + .w * (.y - rcLo[3, .d]) / rcWd[3, .d]
                .cum#[.i + 1] = .cum#[.i] + min(1.25, max(-0.25, .y))
            endfor
            for .i to nFr[.v]
                .a = max(1, .i - .half)
                .b = min(nFr[.v], .i + .half)
                .y = (.cum#[.b + 1] - .cum#[.a]) / (.b - .a + 1)
                if .d = 1
                    nE##[.v, .i] = .y
                elsif .d = 2
                    nC##[.v, .i] = .y
                else
                    nS##[.v, .i] = .y
                endif
            endfor
        endfor
    endfor
endproc

procedure rcRange: .x#, .n, .min
    .lo = 0
    .wd = .min
    if .n > 0
        .y# = zero#(.n)
        for .i to .n
            .y#[.i] = .x#[.i]
        endfor
        .y# = sort#(.y#)
        .lo = .y#[max(1, round(0.05 * .n))]
        .hi = .y#[max(1, round(0.95 * .n))]
        .wd = .hi - .lo
        if .wd < .min
            .lo = .lo - (.min - .wd) / 2
            .wd = .min
        endif
    endif
endproc

# ------------------------------------------------------------
# LAYER 2: events are regions between boundaries, not crossings of a
# derivative threshold, so a slow gesture is an event like any other.
# Boundary strength = change between the mean state before and after each
# frame (three window lengths) + depth of a local energy valley.
# ------------------------------------------------------------
procedure rcEvents: .v
    .n = nFr[.v]
    .minF = max(2, round(minimum_event_ms / 1000 / stepS))
    .maxF = max(2 * .minF, round(maximum_event_ms / 1000 / stepS))
    .thr = 0.6 - 0.5 * event_sensitivity
    .cE# = zero#(.n + 1)
    .cC# = zero#(.n + 1)
    .cS# = zero#(.n + 1)
    .cH# = zero#(.n + 1)
    for .i to .n
        .cE#[.i + 1] = .cE#[.i] + nE##[.v, .i]
        .cC#[.i + 1] = .cC#[.i] + nC##[.v, .i]
        .cS#[.i + 1] = .cS#[.i] + nS##[.v, .i]
        .cH#[.i + 1] = .cH#[.i] + xH##[.v, .i]
    endfor
    .i = 1
    while .i <= .n
        if act##[.v, .i] = 0
            .i = .i + 1
        else
            # active region .s .. .z
            .s = .i
            while .i <= .n and act##[.v, min(.i, .n)] = 1
                .i = .i + 1
            endwhile
            .z = .i - 1
            if .z - .s + 1 >= .minF
                @rcBoundaries: .v, .s, .z
                # Top-down: cut at the strongest boundary while it is
                # strong enough, or while the piece is too long.
                .stack# = zero#(.z - .s + 4)
                .stack#[1] = .s
                .stack#[2] = .z
                .top = 2
                while .top > 0
                    .q = .stack#[.top]
                    .p = .stack#[.top - 1]
                    .top = .top - 2
                    .best = -1
                    .at = 0
                    for .j from .p + .minF to .q - .minF + 1
                        if bnd##[.v, .j] > .best
                            .best = bnd##[.v, .j]
                            .at = .j
                        endif
                    endfor
                    if .at > 0 and (.best >= .thr or .q - .p + 1 > .maxF)
                        # later part below, earlier part on top: events
                        # leave the stack in chronological order
                        .stack#[.top + 1] = .at
                        .stack#[.top + 2] = .q
                        .stack#[.top + 3] = .p
                        .stack#[.top + 4] = .at - 1
                        .top = .top + 4
                    else
                        nEv = nEv + 1
                        @rcDescribe: .v, nEv, .p, .q
                    endif
                endwhile
            endif
        endif
    endwhile
    evLast[.v] = nEv
endproc

procedure rcBoundaries: .v, .s, .z
    for .j from .s + 1 to .z
        .nov = 0
        for .k to 3
            .w = max(2, round(segmentation_scale_ms / 1000 / stepS * (if .k = 1 then 0.5 else if .k = 2 then 1 else 2 fi fi)))
            .a = max(.s, .j - .w)
            .b = min(.z, .j + .w - 1)
            .la = .j - .a
            .lb = .b - .j + 1
            .dE = (rcEvents.cE#[.b + 1] - rcEvents.cE#[.j]) / .lb - (rcEvents.cE#[.j] - rcEvents.cE#[.a]) / .la
            .dC = (rcEvents.cC#[.b + 1] - rcEvents.cC#[.j]) / .lb - (rcEvents.cC#[.j] - rcEvents.cC#[.a]) / .la
            .dS = (rcEvents.cS#[.b + 1] - rcEvents.cS#[.j]) / .lb - (rcEvents.cS#[.j] - rcEvents.cS#[.a]) / .la
            .dH = (rcEvents.cH#[.b + 1] - rcEvents.cH#[.j]) / .lb - (rcEvents.cH#[.j] - rcEvents.cH#[.a]) / .la
            .nov = .nov + sqrt((.dE ^ 2 + .dC ^ 2 + 0.5 * .dS ^ 2 + 0.5 * .dH ^ 2) / 3) / 3
        endfor
        # energy valley: how far both sides rise above this frame
        .w = max(2, round(segmentation_scale_ms / 1000 / stepS))
        .left = nE##[.v, .j]
        .right = .left
        for .k to .w
            if .j - .k >= .s
                .left = max(.left, nE##[.v, .j - .k])
            endif
            if .j + .k <= .z
                .right = max(.right, nE##[.v, .j + .k])
            endif
        endfor
        bnd##[.v, .j] = .nov + 0.8 * (min(.left, .right) - nE##[.v, .j])
    endfor
endproc

# One event as a morphological object: contours resampled to a common
# number of points (the audio is not touched) plus scalar measurements.
procedure rcDescribe: .v, .g, .p, .q
    .n = .q - .p + 1
    evT1[.g] = (.p - 1) * stepS
    evT2[.g] = min(rcDur[.v], .q * stepS)
    evDur[.g] = evT2[.g] - evT1[.g]
    .mE = 0
    .mC = 0
    .mS = 0
    .mH = 0
    .mF = 0
    .mP = 0
    .nP = 0
    .vE = 0
    .vC = 0
    .top = -9
    .bot = 9
    .pk = .p
    for .i from .p to .q
        .y = nE##[.v, .i]
        .mE = .mE + .y / .n
        .mC = .mC + nC##[.v, .i] / .n
        .mS = .mS + nS##[.v, .i] / .n
        .mH = .mH + xH##[.v, .i] / .n
        .mF = .mF + xF##[.v, .i] / .n
        .vE = .vE + .y ^ 2 / .n
        .vC = .vC + nC##[.v, .i] ^ 2 / .n
        if xP##[.v, .i] > 0
            .mP = .mP + xP##[.v, .i]
            .nP = .nP + 1
        endif
        if .y > .top
            .top = .y
            .pk = .i
        endif
        .bot = min(.bot, .y)
    endfor
    evE[.g] = .mE
    evC[.g] = .mC
    evS[.g] = .mS
    evH[.g] = .mH
    evFlux[.g] = .mF
    evSdE[.g] = sqrt(max(0, .vE - .mE ^ 2))
    evSdC[.g] = sqrt(max(0, .vC - .mC ^ 2))
    evVoiced[.g] = .nP / .n
    evPitch[.g] = if .nP > 0 then .mP / .nP else 0 fi
    # Principal anchor: the energy peak. In a nearly flat event (under
    # 10% of the range) the peak is arbitrary, so the centre is used.
    if .top - .bot < 0.1
        .pk = round((.p + .q) / 2)
    endif
    evAnchor[.g] = (.pk - 0.5) * stepS
    # Attack and decay: share of the duration, and slope per second
    evAttack[.g] = (.pk - .p + 0.5) / .n
    evRise[.g] = (.top - nE##[.v, .p]) / max(stepS, (.pk - .p) * stepS)
    evFall[.g] = (.top - nE##[.v, .q]) / max(stepS, (.q - .pk) * stepS)
    # Internal peaks with at least 10% prominence
    .np = 0
    .dir = 1
    .ext = nE##[.v, .p]
    for .i from .p to .q
        .y = nE##[.v, .i]
        if .dir = 1
            .ext = max(.ext, .y)
            if .y < .ext - 0.1
                .np = .np + 1
                .dir = -1
                .ext = .y
            endif
        else
            .ext = min(.ext, .y)
            if .y > .ext + 0.1
                .dir = 1
                .ext = .y
            endif
        endif
    endfor
    evPeaks[.g] = max(1, .np)
    evWeight[.g] = .mE * sqrt(evDur[.g]) * (0.5 + evSdE[.g] + evSdC[.g])
    # Contours
    for .r to contour_points
        .x = .p + (.r - 1) / (contour_points - 1) * (.n - 1)
        .i = min(.q, floor(.x))
        .j = min(.q, .i + 1)
        .w = .x - floor(.x)
        ctE[.g, .r] = (1 - .w) * nE##[.v, .i] + .w * nE##[.v, .j]
        ctC[.g, .r] = (1 - .w) * nC##[.v, .i] + .w * nC##[.v, .j]
        ctH[.g, .r] = (1 - .w) * xH##[.v, .i] + .w * xH##[.v, .j]
        .pi = xP##[.v, if .w < 0.5 then .i else .j fi]
        ctP[.g, .r] = if .pi > 0 then .pi - evPitch[.g] else undefined fi
    endfor
    # Descriptive label. It never decides which events may correspond.
    .k = max(1, round(.n / 4))
    .dC = 0
    .dB = 0
    for .i to .k
        .dC = .dC + (nC##[.v, .q - .i + 1] - nC##[.v, .p + .i - 1]) / .k
        .dB = .dB + (xB##[.v, .q - .i + 1] - xB##[.v, .p + .i - 1]) / .k
    endfor
    if .dC > 0.25 and .dB > 8
        evLabel$[.g] = "Noise Bloom"
    elsif .dC < -0.25 and .dB < -8
        evLabel$[.g] = "Spectral Drop"
    elsif .dC > 0.25
        evLabel$[.g] = "Brightness Rise"
    elsif .dC < -0.25
        evLabel$[.g] = "Brightness Fall"
    elsif .top - max(nE##[.v, .p], nE##[.v, .q]) > 0.2
        evLabel$[.g] = "Accent Peak"
    else
        evLabel$[.g] = "Sustained"
    endif
endproc

# ------------------------------------------------------------
# LAYER 3: affinity. Each component lies between 0 (no agreement) and 1.
# Contours are compared on normalized time, so events of different
# duration can have the same shape; duration is its own component.
# The value is a measured acoustic agreement, not a probability that
# listeners perceive a correspondence.
# ------------------------------------------------------------
procedure rcAffinity
    .n1 = evN[1]
    .n2 = evN[2]
    # Weights: 1 dynamic contour, 2 spectral contour and level,
    # 3 articulation, 4 duration, 5 periodicity, 6 pitch contour
    if affinity_profile = 1
        .w# = {0.25, 0.25, 0.20, 0.10, 0.10, 0.10}
    elsif affinity_profile = 2
        .w# = {0.55, 0.00, 0.25, 0.20, 0.00, 0.00}
    elsif affinity_profile = 3
        .w# = {0.00, 0.70, 0.00, 0.10, 0.20, 0.00}
    elsif affinity_profile = 4
        .w# = {0.25, 0.00, 0.60, 0.15, 0.00, 0.00}
    else
        .w# = {0.15, 0.00, 0.00, 0.15, 0.10, 0.60}
    endif
    aff## = zero##(.n1, .n2)
    cmp1## = zero##(.n1, .n2)
    cmp2## = zero##(.n1, .n2)
    cmp3## = zero##(.n1, .n2)
    cmp4## = zero##(.n1, .n2)
    cmp5## = zero##(.n1, .n2)
    cmp6## = zero##(.n1, .n2)
    # Squared contour distances for all pairs at once, from inner
    # products: |a - b|^2 = |a|^2 + |b|^2 - 2ab. This is cheap enough to
    # make a preliminary shortlist (or warping of contours) unnecessary.
    for .d to 2
        .a## = zero##(.n1, contour_points)
        .b## = zero##(contour_points, .n2)
        .sa# = zero#(.n1)
        .sb# = zero#(.n2)
        for .i to .n1 + .n2
            .m = 0
            for .r to contour_points
                .m = .m + (if .d = 1 then ctE[.i, .r] else ctC[.i, .r] fi) / contour_points
            endfor
            for .r to contour_points
                .y = (if .d = 1 then ctE[.i, .r] else ctC[.i, .r] fi) - .m
                if .i <= .n1
                    .a##[.i, .r] = .y
                    .sa#[.i] = .sa#[.i] + .y ^ 2
                else
                    .b##[.r, .i - .n1] = .y
                    .sb#[.i - .n1] = .sb#[.i - .n1] + .y ^ 2
                endif
            endfor
        endfor
        .ab## = mul##(.a##, .b##)
        for .i to .n1
            for .j to .n2
                .y = max(0, .sa#[.i] + .sb#[.j] - 2 * .ab##[.i, .j]) / contour_points
                if .d = 1
                    cmp1##[.i, .j] = exp(-.y / 0.05)
                else
                    .h = .n1 + .j
                    .y = .y / 0.05 + ((evC[.i] - evC[.h]) / 0.35) ^ 2 + ((evS[.i] - evS[.h]) / 0.45) ^ 2
                    cmp2##[.i, .j] = exp(-.y / 2)
                endif
            endfor
        endfor
    endfor
    for .i to .n1
        for .j to .n2
            .h = .n1 + .j
            .y = ((evAttack[.i] - evAttack[.h]) / 0.4) ^ 2
            .y = .y + ((ln(evRise[.i] + 1) - ln(evRise[.h] + 1)) / 0.9) ^ 2
            .y = .y + ((ln(evFall[.i] + 1) - ln(evFall[.h] + 1)) / 0.9) ^ 2
            .y = .y + ((evFlux[.i] - evFlux[.h]) / 0.15) ^ 2
            .y = .y + ((evPeaks[.i] - evPeaks[.h]) / 2) ^ 2
            cmp3##[.i, .j] = exp(-.y / 4)
            cmp4##[.i, .j] = exp(-(ln(evDur[.i] / evDur[.h]) / 0.7) ^ 2)
            cmp5##[.i, .j] = exp(-((evH[.i] - evH[.h]) / 0.35) ^ 2)
            # Pitch counts only where both events have it.
            .wp = 0
            .try = 1
            if .n1 * .n2 > 40000
                # shortlist for long recordings: the pitch contours of a
                # pair that already disagrees are not compared
                .try = if cmp1##[.i, .j] * cmp4##[.i, .j] > 0.1 then 1 else 0 fi
            endif
            if .try and evVoiced[.i] >= 0.4 and evVoiced[.h] >= 0.4 and .w#[6] > 0
                .y = 0
                .k = 0
                for .r to contour_points
                    if ctP[.i, .r] <> undefined and ctP[.h, .r] <> undefined
                        .y = .y + (ctP[.i, .r] - ctP[.h, .r]) ^ 2
                        .k = .k + 1
                    endif
                endfor
                if .k >= 4
                    cmp6##[.i, .j] = exp(-.y / .k / 9)
                    .wp = .w#[6]
                endif
            endif
            # Weighted geometric mean: one clear disagreement is not
            # hidden by agreement elsewhere.
            .s = .w#[1] * ln(max(0.01, cmp1##[.i, .j])) + .w#[2] * ln(max(0.01, cmp2##[.i, .j]))
            .s = .s + .w#[3] * ln(max(0.01, cmp3##[.i, .j])) + .w#[4] * ln(max(0.01, cmp4##[.i, .j]))
            .s = .s + .w#[5] * ln(max(0.01, cmp5##[.i, .j])) + .wp * ln(max(0.01, cmp6##[.i, .j]))
            .tw = .w#[1] + .w#[2] + .w#[3] + .w#[4] + .w#[5] + .wp
            aff##[.i, .j] = exp(.s / .tw)
        endfor
    endfor
    # Background: what affinity do these two events usually have with the
    # other voice? A pair is distinctive if it clearly exceeds that.
    .rm# = zero#(.n1)
    .cm# = zero#(.n2)
    affMean = 0
    for .i to .n1
        for .j to .n2
            .rm#[.i] = .rm#[.i] + aff##[.i, .j] / .n2
            .cm#[.j] = .cm#[.j] + aff##[.i, .j] / .n1
            affMean = affMean + aff##[.i, .j] / (.n1 * .n2)
        endfor
    endfor
    affSd = 0
    affGain## = zero##(.n1, .n2)
    for .i to .n1
        for .j to .n2
            .y = aff##[.i, .j] - (.rm#[.i] + .cm#[.j]) / 2
            affGain##[.i, .j] = .y
            affSd = affSd + .y ^ 2 / (.n1 * .n2)
        endfor
    endfor
    affSd = max(0.02, sqrt(affSd))
endproc

# Does the material itself contain an ORDERED correspondence? The best
# chronological chain of distinctive pairs is compared with chains found
# after shuffling the events of B. A high affinity between single events
# is common in any material; a chain that shuffling destroys is not.
procedure rcEvidence
    .n1 = evN[1]
    .n2 = evN[2]
    evidenceRuns = 0
    if min(.n1, .n2) < 4
        @rcNote: "Too few events for the order test (at least 4 in each voice)."
    elsif .n1 * .n2 > 40000
        @rcNote: "The order test was skipped: too many event pairs (" + string$(.n1 * .n2) + ")."
    else
        evidenceRuns = if .n1 * .n2 <= 5000 then 99 else 19 fi
        .ord# = zero#(.n2)
        for .j to .n2
            .ord#[.j] = .j
        endfor
        .ge = 0
        for .run from 0 to evidenceRuns
            if .run > 0
                for .j to .n2 - 1
                    .k = randomInteger(.j, .n2)
                    .y = .ord#[.j]
                    .ord#[.j] = .ord#[.k]
                    .ord#[.k] = .y
                endfor
            endif
            .prev# = zero#(.n2 + 1)
            for .i to .n1
                .cur# = zero#(.n2 + 1)
                for .j to .n2
                    .cur#[.j + 1] = max(.prev#[.j + 1], max(.cur#[.j], .prev#[.j] + max(0, affGain##[.i, .ord#[.j]])))
                endfor
                .prev# = .cur#
            endfor
            .score = .prev#[.n2 + 1] / min(.n1, .n2)
            if .run = 0
                evidenceScore = .score
                .sum = 0
            else
                .sum = .sum + .score / evidenceRuns
                if .score >= evidenceScore
                    .ge = .ge + 1
                endif
            endif
        endfor
        evidenceNull = .sum
        evidenceP = (1 + .ge) / (1 + evidenceRuns)
    endif
    # Global lag at which distinctive pairs accumulate (B minus A).
    .binW = 0.05
    .off = ceiling(rcDur[1] / .binW) + 2
    .nb = .off + ceiling(rcDur[2] / .binW) + 2
    .h# = zero#(.nb)
    for .i to .n1
        for .j to .n2
            .g = affGain##[.i, .j] / affSd
            if .g > 1
                .x = (evAnchor[.n1 + .j] - evAnchor[.i]) / .binW + .off
                .b = floor(.x)
                .f = .x - .b
                .h#[.b] = .h#[.b] + (1 - .f) * .g ^ 2
                .h#[.b + 1] = .h#[.b + 1] + .f * .g ^ 2
            endif
        endfor
    endfor
    .best = 0
    for .b from 2 to .nb - 1
        .y = .h#[.b] + 0.5 * (.h#[.b - 1] + .h#[.b + 1])
        if .y > .best
            .best = .y
            .at = .b
        endif
    endfor
    if .best > 0
        .c = (.at - .off) * .binW
        .sw = 0
        .sx = 0
        for .i to .n1
            for .j to .n2
                .g = affGain##[.i, .j] / affSd
                .x = evAnchor[.n1 + .j] - evAnchor[.i]
                if .g > 1 and abs(.x - .c) <= 0.075
                    .sw = .sw + .g ^ 2
                    .sx = .sx + .g ^ 2 * .x
                endif
            endfor
        endfor
        lagEstimate = if .sw > 0 then .sx / .sw else .c fi
        # share of A events with a distinctive partner at that lag
        .hits = 0
        for .i to .n1
            .hit = 0
            for .j to .n2
                if affGain##[.i, .j] / affSd > 1 and abs(evAnchor[.n1 + .j] - evAnchor[.i] - lagEstimate) <= 0.075
                    .hit = 1
                endif
            endfor
            .hits = .hits + .hit
        endfor
        lagSupport = .hits / .n1
    endif
endproc

# ------------------------------------------------------------
# LAYER 4: temporal organization
# lag       = time of the B anchor minus time of the A anchor
# target    = lag wanted by the relational principle of the mode
# realized  = lag0 + coupling * (target - lag0), divided between the
#             voices by their roles, within the limits of every voice
# ------------------------------------------------------------

# Relational value (0..1) of a pair under the chosen basis.
procedure rcRelation: .i, .j
    .h = evN[1] + .j
    .dom = 0
    if relBasis = 1
        .v = aff##[.i, .j]
    elsif relBasis = 2
        # Complementary morphology: each term asks for a specific
        # opposition, so this is not merely low similarity.
        # 1 one contour rises while the other falls
        .sxy = 0
        .sxx = 0
        .syy = 0
        for .r to contour_points
            .x = ctE[.i, .r] - evE[.i]
            .y = ctE[.h, .r] - evE[.h]
            .sxy = .sxy + .x * .y
            .sxx = .sxx + .x ^ 2
            .syy = .syy + .y ^ 2
        endfor
        .t[1] = 0.5
        if .sxx > 0.01 and .syy > 0.01
            .t[1] = (1 - .sxy / sqrt(.sxx * .syy)) / 2
        endif
        # 2 prominence against recession, 3 dense against sparse spectrum
        # 4 continuity against fragmentation, 5 activity of the texture
        .t[2] = 1 - exp(-((evE[.i] - evE[.h]) / 0.3) ^ 2)
        .t[3] = 1 - exp(-((evS[.i] - evS[.h]) / 0.35) ^ 2)
        .t[4] = 1 - exp(-((evPeaks[.i] - evPeaks[.h]) / 1.5) ^ 2 - (ln(evDur[.i] / evDur[.h]) / 0.8) ^ 2)
        .t[5] = 1 - exp(-((evFlux[.i] - evFlux[.h]) / 0.12) ^ 2)
        .v = 0
        .best = 0
        for .k to 5
            .v = .v + .t[.k] / 5
            if .t[.k] > .best
                .best = .t[.k]
                .dom = .k
            endif
        endfor
    else
        # Organized contrast: clear opposition in the two strongest
        # dimensions, held together by agreement in the closest one.
        .t[1] = 1 - cmp1##[.i, .j]
        .t[2] = 1 - cmp2##[.i, .j]
        .t[3] = 1 - cmp3##[.i, .j]
        .t[4] = 1 - cmp4##[.i, .j]
        .t[5] = 1 - exp(-((evPeaks[.i] - evPeaks[.h]) / 1.5) ^ 2 - ((evSdE[.i] + evSdC[.i] - evSdE[.h] - evSdC[.h]) / 0.2) ^ 2)
        .a = -1
        .b = -1
        .c = 2
        for .k to 5
            if .t[.k] > .a
                .b = .a
                .a = .t[.k]
                .dom = .k
            elsif .t[.k] > .b
                .b = .t[.k]
            endif
            .c = min(.c, .t[.k])
        endfor
        .v = 0.5 * (.a + .b) * (0.4 + 0.6 * (1 - .c))
    endif
endproc

# Share of the time in which voice A is active while an event of B, moved
# to the given lag, sounds. (Measured in the time of A.)
procedure rcOverlapAt: .i, .h, .lag
    .a = (evAnchor[.i] + .lag + evT1[.h] - evAnchor[.h]) / stepS
    .b = (evAnchor[.i] + .lag + evT2[.h] - evAnchor[.h]) / stepS
    .fa = min(nFr[1], max(0, round(.a)))
    .fb = min(nFr[1], max(0, round(.b)))
    .v = (actSum##[1, .fb + 1] - actSum##[1, .fa + 1]) / max(1, round(.b) - round(.a))
endproc

# Formal trajectory: 0..1 at relative composition time .u
procedure rcShape: .u
    .u = min(1, max(0, .u))
    if rcTraj = 1
        .r = 1
    elsif rcTraj = 2
        .r = .u
    elsif rcTraj = 3
        .r = 1 - .u
    elsif rcTraj = 4
        .r = 0.5 - 0.5 * cos(2 * pi * .u)
    elsif rcTraj = 5
        .r = 0.5 + 0.5 * cos(2 * pi * .u)
    elsif rcTraj = 6
        .r = 0.5 - 0.5 * cos(2 * pi * trajectory_cycles * .u)
    else
        # episodes: independence, then interaction, with short transitions
        .p = trajectory_cycles * .u
        .p = .p - floor(.p)
        .r = min(1, max(0, min((.p - 0.45) / 0.1, (1.0 - .p) / 0.05)))
    endif
endproc

# Coupling and target lag of a pair at relative time .u
procedure rcWanted: .n, .u
    @rcShape: .u
    .lag0 = ndLag0[.n]
    if interaction_mode = 6
        # The trajectory shapes the relation itself: the distance between
        # the voices. 1 = together, 0 = apart.
        # One voice leads throughout: the one that leads in the material,
        # if there is a common offset; otherwise A.
        .apart = rcLead * max(rcLead * .lag0, separation_s)
        .target = (1 - rcShape.r) * .apart
        .c = temporal_coupling
    else
        .target = ndLag[.n]
        .c = if rcTraj = 1 then temporal_coupling else minimum_coupling + (temporal_coupling - minimum_coupling) * rcShape.r fi
    endif
endproc

procedure rcTargets
    .n1 = evN[1]
    .n2 = evN[2]
    relBasis = relation_basis - 1
    if relBasis = 0
        relBasis = if interaction_mode = 4 then 2 else if interaction_mode = 5 then 3 else 1 fi fi
    endif
    rcTraj = formal_trajectory
    rcLead = 1
    if lagEstimate <> undefined
        if lagSupport >= 0.5 and lagEstimate + global_offset_s < -0.02
            rcLead = -1
        endif
    endif
    if interaction_mode = 6 and rcTraj = 1
        rcTraj = 4
        @rcNote: "Convergence and Divergence needs a trajectory: Convergence-Divergence was used instead of Stationary."
    endif
    # Roles: how much of a change in lag each voice carries
    wShare[1] = 0
    wShare[2] = 0
    if interaction_mode > 1
        if voice_roles = 1
            wShare[2] = 1
        elsif voice_roles = 2
            wShare[1] = -1
        elsif voice_roles = 3
            wShare[1] = -(1 - adaptation_balance)
            wShare[2] = adaptation_balance
        endif
    endif
    rcMoves = if wShare[2] - wShare[1] > 0 and temporal_coupling > 0 then 1 else 0 fi
    nPairs = .n1 * .n2
    nAbove = 0
    nFarOff = 0
    nNoSpace = 0
    nNodes = 0
    .tot = max(rcDur[1], rcDur[2] + global_offset_s)
    .cap = 20000
    relVal## = zero##(.n1, .n2)
    .far = 3 * maximum_displacement_s + maximum_delay_s + separation_s + 2 * maximum_event_ms / 1000
    # Complementary voices must still sound together: the lag changes by
    # at most half the shorter voice, otherwise they would only follow
    # one another.
    .lagMax = if interaction_mode = 4 then 0.5 * min(rcDur[1], rcDur[2]) else 1e9 fi
    for .i to .n1
        for .j to .n2
            .h = .n1 + .j
            .lag0 = evAnchor[.h] + global_offset_s - evAnchor[.i]
            if relBasis = 1
                .val = aff##[.i, .j]
                rcRelation.dom = 0
            elsif nPairs > 40000 and abs(.lag0) > .far
                # out of reach in a long recording: not evaluated
                .val = 0
                nFarOff = nFarOff + 1
            else
                @rcRelation: .i, .j
                .val = rcRelation.v
            endif
            relVal##[.i, .j] = .val
            # Morphological affinity (0..1) sets how far the relational
            # value decides: it scales the threshold and the reward. What
            # remains is decided by closeness in time to the target.
            if .val >= matching_threshold
                nAbove = nAbove + 1
            endif
            if .val >= matching_threshold * morphological_affinity
                .nv = 1
                .dir = 0
                .bonus = 0
                if interaction_mode = 3
                    .d = min(maximum_delay_s, max(minimum_delay_s, preferred_delay_s + delay_variability_s * rcJitter[.i]))
                    if response_direction = 3
                        .nv = 2
                    endif
                elsif interaction_mode = 4
                    .nv = 2
                endif
                .near = 1e9
                for .k to .nv
                    if interaction_mode = 3
                        .dir = if response_direction = 3 then 3 - 2 * .k else if response_direction = 1 then 1 else -1 fi fi
                        .lag = .dir * .d
                    elsif interaction_mode = 4
                        # B enters as A recedes (1), or has receded as A
                        # enters (2); part of the shorter event may overlap
                        .o = overlap_allowance * min(evDur[.i], evDur[.h])
                        if .k = 1
                            .lag = evT2[.i] - evAnchor[.i] - .o + evAnchor[.h] - evT1[.h]
                        else
                            .lag = -(evT2[.h] - evAnchor[.h] - .o + evAnchor[.i] - evT1[.i])
                        endif
                        @rcOverlapAt: .i, .h, .lag
                        .bonus = 1 - rcOverlapAt.v
                    elsif interaction_mode = 1
                        .lag = .lag0
                    elsif interaction_mode = 6
                        ndLag0[20001] = .lag0
                        @rcWanted: 20001, (evAnchor[.i] + .lag0 / 2) / .tot
                        .lag = rcWanted.target
                    else
                        .lag = 0
                    endif
                    .delta = .lag - .lag0
                    .move = max(abs(wShare[1]), abs(wShare[2])) * abs(.delta)
                    .near = min(.near, .move)
                    # Complementarity is a statement about time as well: the
                    # event must land mostly in space left free by A.
                    .fits = 1
                    if interaction_mode = 4
                        .fits = if .bonus >= 0.6 then 1 else 0 fi
                        if .fits = 0 and .move <= maximum_displacement_s
                            nNoSpace = nNoSpace + 1
                        endif
                    endif
                    if abs(.delta) > .lagMax
                        .fits = 0
                    endif
                    if .fits and .move <= maximum_displacement_s and nNodes < .cap
                        .rel = .val
                        if interaction_mode = 4
                            # the criterion joins morphology and free space
                            .rel = 0.4 * .val + 0.6 * .bonus
                        endif
                        .dist = if interaction_mode = 1 then abs(.lag0) else abs(.delta) fi
                        if interaction_mode = 6
                            # pairs that are far apart already are no shortcut
                            .dist = max(.dist, abs(.lag0) - separation_s)
                        endif
                        .prox = exp(-.dist / (0.4 * maximum_displacement_s))
                        .g = morphological_affinity * max(0, .rel - 0.7 * matching_threshold) / (1 - 0.7 * matching_threshold)
                        .g = .g + (1 - morphological_affinity) * .prox
                        if interaction_mode > 1
                            .g = .g - 0.15 * .dist / maximum_displacement_s
                        endif
                        if .g > 0
                            nNodes = nNodes + 1
                            ndI[nNodes] = .i
                            ndJ[nNodes] = .j
                            ndLag0[nNodes] = .lag0
                            ndLag[nNodes] = .lag
                            ndGain[nNodes] = .g
                            ndDir[nNodes] = if .k = 2 and interaction_mode = 4 then -1 else if interaction_mode = 4 then 1 else .dir fi fi
                            ndDom[nNodes] = rcRelation.dom
                        endif
                    endif
                endfor
                if .near > maximum_displacement_s
                    nFarOff = nFarOff + 1
                endif
            endif
        endfor
    endfor
    # Keep the strongest candidates, in chronological order.
    nDropped = 0
    .max = 300
    if nNodes > .max
        .g# = zero#(nNodes)
        for .n to nNodes
            .g#[.n] = ndGain[.n]
        endfor
        .g# = sort#(.g#)
        .cut = .g#[nNodes - .max + 1]
        .m = 0
        for .n to nNodes
            if ndGain[.n] >= .cut and .m < .max
                .m = .m + 1
                ndI[.m] = ndI[.n]
                ndJ[.m] = ndJ[.n]
                ndLag0[.m] = ndLag0[.n]
                ndLag[.m] = ndLag[.n]
                ndGain[.m] = ndGain[.n]
                ndDir[.m] = ndDir[.n]
                ndDom[.m] = ndDom[.n]
            endif
        endfor
        nDropped = nNodes - .m
        nNodes = .m
        @rcNote: string$(nDropped) + " weaker candidates were set aside before anchor selection (limit " + string$(.max) + ")."
    endif
endproc

# How far may the displacement change between source times .s and .t of
# voice .v? Pauses are elastic and take the change first; sounding
# material then stays within the stretch limits.
procedure rcLimits: .v, .s, .t
    .fa = min(nFr[.v], max(0, round(.s / stepS)))
    .fb = min(nFr[.v], max(0, round(.t / stepS)))
    .len = .t - .s
    .act = min(.len, (actSum##[.v, .fb + 1] - actSum##[.v, .fa + 1]) * stepS)
    if elastic_pauses = 0 or .len - .act < 0.03
        .act = .len
    endif
    .pau = .len - .act
    .lo = .act * (minimum_stretch - 1) + .pau * (pauseMin - 1)
    .hi = .act * (maximum_stretch - 1) + .pau * (pauseMax - 1)
endproc

# Dynamic programming: the chronological chain of pairs with the highest
# total value. Each event is used at most once, both voices move forward,
# and every interval between anchors can be realized within the limits.
procedure rcChain
    nSel = 0
    .best = 0
    .bestN = 0
    for .n to nNodes
        .i = ndI[.n]
        .h = evN[1] + ndJ[.n]
        ndTA[.n] = evAnchor[.i]
        ndTB[.n] = evAnchor[.h]
        ndDelta[.n] = ndLag[.n] - ndLag0[.n]
        ndScore[.n] = ndGain[.n]
        ndPrev[.n] = 0
        for .p to .n - 1
            if ndI[.p] < .i and ndJ[.p] < ndJ[.n]
                .s = ndScore[.p] + ndGain[.n]
                if .s > ndScore[.n]
                    .ok = 1
                    if interaction_mode = 3 and response_direction = 3 and ndDir[.p] = ndDir[.n]
                        .ok = 0
                    endif
                    .dd = ndDelta[.n] - ndDelta[.p]
                    if .ok and abs(.dd) > 1e-9 and interaction_mode > 1
                        .s = .s - 0.25 * min(1, abs(.dd) / min(ndTA[.n] - ndTA[.p], ndTB[.n] - ndTB[.p]))
                        if wShare[1] <> 0
                            @rcLimits: 1, ndTA[.p], ndTA[.n]
                            if wShare[1] * .dd < rcLimits.lo or wShare[1] * .dd > rcLimits.hi
                                .ok = 0
                            endif
                        endif
                        if .ok and wShare[2] <> 0
                            @rcLimits: 2, ndTB[.p], ndTB[.n]
                            if wShare[2] * .dd < rcLimits.lo or wShare[2] * .dd > rcLimits.hi
                                .ok = 0
                            endif
                        endif
                    endif
                    if relBasis = 3 and ndDom[.p] = ndDom[.n]
                        # contrast prefers to change its dimension
                        .s = .s - 0.06
                    endif
                    if .ok and .s > ndScore[.n]
                        ndScore[.n] = .s
                        ndPrev[.n] = .p
                    endif
                endif
            endif
        endfor
        if ndScore[.n] > .best
            .best = ndScore[.n]
            .bestN = .n
        endif
    endfor
    .n = .bestN
    while .n > 0
        nSel = nSel + 1
        .tmp[nSel] = .n
        .n = ndPrev[.n]
    endwhile
    for .k to nSel
        sel[.k] = .tmp[nSel + 1 - .k]
    endfor
    # Why were the other candidates not used?
    nCross = 0
    nStretch = 0
    nWeaker = 0
    for .n to nNodes
        .used = 0
        .cross = 0
        .before = 0
        .after = 0
        for .k to nSel
            .s = sel[.k]
            if ndI[.s] = ndI[.n] and ndJ[.s] = ndJ[.n]
                .used = 1
            elsif (ndI[.s] - ndI[.n]) * (ndJ[.s] - ndJ[.n]) <= 0
                .cross = 1
            elsif ndI[.s] < ndI[.n]
                .before = .s
            elsif .after = 0
                .after = .s
            endif
        endfor
        if .used = 0
            if .cross
                nCross = nCross + 1
            else
                .bad = 0
                for .e to 2
                    .p = if .e = 1 then .before else .n fi
                    .q = if .e = 1 then .n else .after fi
                    if .p > 0 and .q > 0
                        for .v to 2
                            if wShare[.v] <> 0
                                if .v = 1
                                    @rcLimits: 1, ndTA[.p], ndTA[.q]
                                else
                                    @rcLimits: 2, ndTB[.p], ndTB[.q]
                                endif
                                .dd = wShare[.v] * (ndDelta[.q] - ndDelta[.p])
                                if .dd < rcLimits.lo or .dd > rcLimits.hi
                                    .bad = 1
                                endif
                            endif
                        endfor
                    endif
                endfor
                if .bad
                    nStretch = nStretch + 1
                else
                    nWeaker = nWeaker + 1
                endif
            endif
        endif
    endfor
    if nSel = 0
        @rcNote: "No usable relationship was found with the present threshold, displacement and stretch limits. No timing is changed."
    endif
endproc

# Displacement of both voices at every anchor, then the time maps.
procedure rcMapping
    if rcPossible = 0
        nSel = 0
        rcMoves = 0
        rcTraj = formal_trajectory
        relBasis = 1
        wShare[1] = 0
        wShare[2] = 0
    endif
    nReduced = 0
    .tot = max(rcDur[1], rcDur[2] + global_offset_s)
    for .k to nSel
        mpD[1, .k] = 0
        mpD[2, .k] = 0
    endfor
    # The trajectory is read at the output time of each pair, which
    # depends on the displacement: three passes are enough to settle.
    for .pass to 3
        .start = min(0, global_offset_s)
        .end = .tot
        if nSel > 0
            .start = min(mpD[1, 1], global_offset_s + mpD[2, 1])
            .end = max(rcDur[1] + mpD[1, nSel], rcDur[2] + global_offset_s + mpD[2, nSel])
        endif
        for .k to nSel
            .n = sel[.k]
            .mid = (ndTA[.n] + mpD[1, .k] + ndTB[.n] + global_offset_s + mpD[2, .k]) / 2
            mpU[.k] = (.mid - .start) / (.end - .start)
        endfor
        for .k to nSel
            .n = sel[.k]
            @rcWanted: .n, mpU[.k]
            mpC[.k] = rcWanted.c
            mpTarget[.k] = rcWanted.target
            if rcMoves = 0
                mpC[.k] = 0
            endif
            for .v to 2
                .d = wShare[.v] * mpC[.k] * (mpTarget[.k] - ndLag0[.n])
                mpD[.v, .k] = min(maximum_displacement_s, max(-maximum_displacement_s, .d))
                mpAsk[.v, .k] = mpD[.v, .k]
            endfor
        endfor
        # Reduce what cannot be realized: where the change between two
        # anchors exceeds the limits, both move towards each other.
        for .v to 2
            .iter = 0
            repeat
                .worst = 0
                .iter = .iter + 1
                for .k from 2 to nSel
                    .p = sel[.k - 1]
                    .n = sel[.k]
                    if .v = 1
                        @rcLimits: 1, ndTA[.p], ndTA[.n]
                    else
                        @rcLimits: 2, ndTB[.p], ndTB[.n]
                    endif
                    .dd = mpD[.v, .k] - mpD[.v, .k - 1]
                    .x = .dd - min(rcLimits.hi, max(rcLimits.lo, .dd))
                    if abs(.x) > 1e-7
                        mpD[.v, .k] = mpD[.v, .k] - .x / 2
                        mpD[.v, .k - 1] = mpD[.v, .k - 1] + .x / 2
                        .worst = max(.worst, abs(.x))
                    endif
                endfor
            until .worst < 1e-5 or .iter >= 500
        endfor
    endfor
    for .k to nSel
        if abs(mpD[1, .k] - mpAsk[1, .k]) > 0.005 or abs(mpD[2, .k] - mpAsk[2, .k]) > 0.005
            nReduced = nReduced + 1
        endif
    endfor
    if nReduced > 0
        @rcNote: string$(nReduced) + " anchor(s) received less displacement than requested, to respect the stretch limits."
    endif

    # Time maps. Before the first anchor and after the last one the voice
    # moves as a block, so its beginning and ending are not stretched.
    rcOff[1] = 0
    rcOff[2] = global_offset_s
    for .v to 2
        .d1 = rcOff[.v] + if nSel > 0 then mpD[.v, 1] else 0 fi
        .d2 = rcOff[.v] + if nSel > 0 then mpD[.v, nSel] else 0 fi
        rcHead[.v] = .d1
        rcTail[.v] = .d2
    endfor
    rcOrigin = min(rcHead[1], rcHead[2])
    rcTailT[1] = 0
    rcTailT[2] = 0
    rcLimit = undefined
    if duration_policy > 1
        if duration_policy = 2
            .ref = if voice_roles = 2 then 2 else 1 fi
            rcLimit = rcDur[.ref] + rcTail[.ref] - rcOrigin
        else
            rcLimit = output_duration_s
        endif
        for .v to 2
            .over = rcDur[.v] + rcTail[.v] - rcOrigin - rcLimit
            if .over > 0.001
                .from = 0
                if nSel > 0
                    .from = if .v = 1 then ndTA[sel[nSel]] else ndTB[sel[nSel]] fi
                endif
                if voice_roles = 4 or (voice_roles = 1 and .v = 1) or (voice_roles = 2 and .v = 2)
                    @rcNote: "Duration conflict: Sound " + mid$("AB", .v, 1) + " is " + fixed$(.over, 3) + " s too long, and its role does not allow a change."
                else
                    @rcLimits: .v, .from, rcDur[.v]
                    rcTailT[.v] = max(rcLimits.lo, -.over)
                    if -rcTailT[.v] < .over - 0.001
                        @rcNote: "Duration conflict: Sound " + mid$("AB", .v, 1) + " stays " + fixed$(.over + rcTailT[.v], 3) + " s too long within the stretch limits."
                    endif
                endif
            endif
        endfor
    endif
    stMin = 1
    stMax = 1
    paMin = 1
    paMax = 1
    for .v to 2
        nKnot[.v] = 1
        knS[.v, 1] = 0
        knO[.v, 1] = rcHead[.v] - rcOrigin
        .last = 0
        for .k to nSel
            .n = sel[.k]
            .t = if .v = 1 then ndTA[.n] else ndTB[.n] fi
            .dd = 0
            if .k > 1
                .dd = mpD[.v, .k] - mpD[.v, .k - 1]
            endif
            @rcSegment: .v, .last, .t, .dd
            .last = .t
        endfor
        @rcSegment: .v, .last, rcDur[.v], rcTailT[.v]
    endfor
endproc

# One interval of the map: the displacement changes by .dd between .s and
# .t, in the pauses first.
procedure rcSegment: .v, .s, .t, .dd
    if .t > .s
        .rp = 1
        .ra = 1
        if abs(.dd) > 1e-6
            @rcLimits: .v, .s, .t
            if rcLimits.pau > 0
                .rp = min(pauseMax, max(pauseMin, 1 + .dd / rcLimits.pau))
            endif
            .ra = 1 + (.dd - (.rp - 1) * rcLimits.pau) / max(1e-9, rcLimits.act)
            if rcLimits.act < 1e-6
                .ra = .rp
            endif
            stMin = min(stMin, .ra)
            stMax = max(stMax, .ra)
            paMin = min(paMin, .rp)
            paMax = max(paMax, .rp)
        endif
        .n = nKnot[.v]
        if abs(.rp - .ra) < 1e-9
            .n = .n + 1
            knS[.v, .n] = .t
            knO[.v, .n] = knO[.v, .n - 1] + .ra * (.t - .s)
            knR[.v, .n] = .ra
        else
            .fa = min(nFr[.v], max(0, round(.s / stepS)))
            .fb = min(nFr[.v], max(0, round(.t / stepS)))
            .start = .s
            for .f from .fa + 1 to .fb
                .state = act##[.v, .f]
                .end = 0
                if .f = .fb
                    .end = 1
                elsif act##[.v, .f + 1] <> .state
                    .end = 1
                endif
                if .end
                    .x = if .f = .fb then .t else .f * stepS fi
                    if .x > .start
                        .r = if .state > 0 then .ra else .rp fi
                        .n = .n + 1
                        knS[.v, .n] = .x
                        knO[.v, .n] = knO[.v, .n - 1] + .r * (.x - .start)
                        knR[.v, .n] = .r
                        .start = .x
                    endif
                endif
            endfor
            # frame rounding: end exactly where the plan says
            .exact = knO[.v, nKnot[.v]] + .t - .s + .dd
            knO[.v, .n] = .exact
        endif
        nKnot[.v] = .n
    endif
endproc

# ------------------------------------------------------------
# LAYER 5: realization by splicing. The source is copied sample by sample;
# only when the map has drifted by about 9 ms does the reading point jump,
# to the place near the wanted time where the waveform continues best
# (cross-correlation), with a 10 ms crossfade. There is no pitch analysis,
# so the method serves voiced, unvoiced and polyphonic material, leaves
# pitch and spectrum alone, and moves all channels together. Regions whose
# rate is 1 are exact copies.
# ------------------------------------------------------------
procedure rcSplice: .v
    selectObject: rcWork[.v]
    if rcCh[.v] > 1
        .mono = Convert to mono
    else
        .mono = rcWork[.v]
    endif
    .ns = rcNs[.v]
    .w = round(0.010 * srOut)
    .tol = 0.006
    .j1 = 0.009
    .j2 = 0.022
    .o = round(knO[.v, 1] * srOut)
    rnN[.v] = 1
    rnOut[.v, 1] = .o
    rnSrc[.v, 1] = 0
    .off = -.o
    .hop = round(0.005 * srOut)
    .k = 2
    .lowQ = 0
    .flat = 1
    for .n from 2 to nKnot[.v]
        if abs(knR[.v, .n] - 1) > 1e-6
            .flat = 0
        endif
    endfor
    if .flat = 0
        .next = .o + .w
        .o = .o + .hop
        while .o + .off < .ns - 2 * .w - .tol * srOut
            .t = .o / srOut
            while .k < nKnot[.v] and knO[.v, .k] < .t
                .k = .k + 1
            endwhile
            .want = knS[.v, .k] - (knO[.v, .k] - .t) / knR[.v, .k]
            .here = (.o + .off) / srOut
            .drift = .want - .here
            if abs(.drift) >= .j1 and .o >= .next and .want > .tol and .want < (.ns - 2 * .w) / srOut - .tol
                .f = min(nFr[.v], max(1, ceiling(.here / stepS)))
                .quiet = 1 - act##[.v, .f]
                # avoid attacks while the drift is still small
                if abs(.drift) >= .j2 or .quiet or xF##[.v, .f] < 0.35
                    selectObject: .mono
                    .x = Extract part: .here, .here + 0.010, "rectangular", 1, "yes"
                    selectObject: .mono
                    .y = Extract part: .want - .tol, .want + .tol + 0.010, "rectangular", 1, "yes"
                    plusObject: .x
                    .cc = noprogress Cross-correlate: "normalize", "zero"
                    .lag = Get time of maximum: .drift - .tol, .drift + .tol, "parabolic"
                    .q = Get maximum: .drift - .tol, .drift + .tol, "parabolic"
                    removeObject: .x, .y, .cc
                    if .lag = undefined
                        .lag = .drift
                        .q = 0
                    endif
                    if .quiet or .q > 0.4 or abs(.drift) >= .j2
                        .new = round((.here + .lag) * srOut) - .o
                        if .new <> .off
                            .off = .new
                            .r = rnN[.v] + 1
                            rnN[.v] = .r
                            rnOut[.v, .r] = .o
                            rnSrc[.v, .r] = .o + .off
                            .next = .o + .w
                            if .q < 0.4 and .quiet = 0
                                .lowQ = .lowQ + 1
                            endif
                        endif
                    endif
                endif
            endif
            .o = .o + .hop
        endwhile
    endif
    rnLow[.v] = .lowQ
    rnEnd[.v] = .ns - .off
    if rcCh[.v] > 1
        removeObject: .mono
    endif
endproc

# Output time at which source time .s of voice .v really sounds.
procedure rcWhere: .v, .s
    .x = .s * srOut
    .best = 1e18
    for .r to rnN[.v]
        .o = rnOut[.v, .r] + .x - rnSrc[.v, .r]
        .end = if .r < rnN[.v] then rnOut[.v, .r + 1] else rnEnd[.v] fi
        # outside the run: distance to it
        .d = max(0, max(rnOut[.v, .r] - .o, .o - .end))
        if .d < .best
            .best = .d
            .t = min(.end, max(rnOut[.v, .r], .o)) / srOut
        endif
    endfor
endproc

procedure rcMeasure
    .end = max(rnEnd[1], rnEnd[2])
    nOut = .end
    rcCut = 0
    if rcLimit <> undefined
        if allow_truncation and nOut > round(rcLimit * srOut) + 1
            rcCut = nOut - round(rcLimit * srOut)
            nOut = round(rcLimit * srOut)
            @rcNote: "The output was cut by " + fixed$(rcCut / srOut, 3) + " s, as Allow_truncation permits."
        elsif nOut < round(rcLimit * srOut)
            nOut = round(rcLimit * srOut)
        endif
    endif
    outDur = nOut / srOut
    # Lags as they sound: original, target, realized
    sumLag0 = 0
    sumLag1 = 0
    sumResid = 0
    sumAff = 0
    sumRel = 0
    .rn = 0
    .rs = 0
    .cs = 0
    maxShift[1] = 0
    maxShift[2] = 0
    sumShift[1] = 0
    sumShift[2] = 0
    nClear = 0
    for .k to nSel
        .n = sel[.k]
        @rcWhere: 1, ndTA[.n]
        mpOut[1, .k] = rcWhere.t
        @rcWhere: 2, ndTB[.n]
        mpOut[2, .k] = rcWhere.t
        mpLag[.k] = mpOut[2, .k] - mpOut[1, .k]
        sumLag0 = sumLag0 + abs(ndLag0[.n]) / nSel
        sumLag1 = sumLag1 + abs(mpLag[.k]) / nSel
        sumResid = sumResid + abs(mpLag[.k] - mpTarget[.k]) / nSel
        for .v to 2
            .s = mpOut[.v, .k] + rcOrigin - rcOff[.v] - if .v = 1 then ndTA[.n] else ndTB[.n] fi
            mpShift[.v, .k] = .s
            maxShift[.v] = max(maxShift[.v], abs(.s))
            sumShift[.v] = sumShift[.v] + abs(.s) / nSel
        endfor
        # Achieved coupling: realized part of the way from the original
        # lag to the target. Meaningless when they nearly coincide.
        mpAch[.k] = undefined
        .way = mpTarget[.k] - ndLag0[.n]
        if abs(.way) >= 0.03
            mpAch[.k] = (mpLag[.k] - ndLag0[.n]) / .way
            .rn = .rn + abs(.way)
            .rs = .rs + mpAch[.k] * abs(.way)
            .cs = .cs + mpC[.k] * abs(.way)
        endif
        .i = ndI[.n]
        .j = ndJ[.n]
        sumAff = sumAff + aff##[.i, .j] / nSel
        sumRel = sumRel + relVal##[.i, .j] / nSel
        # found in the material: high affinity that also stands out from
        # what these two events have with the rest of the other voice
        mpClear[.k] = if aff##[.i, .j] >= 0.6 and affGain##[.i, .j] >= affSd then 1 else 0 fi
        nClear = nClear + mpClear[.k]
    endfor
    achieved = if .rn > 0 then .rs / .rn else undefined fi
    asked = if .rn > 0 then .cs / .rn else undefined fi
    # Activity in the output, read through the realized maps
    .b = ceiling(outDur / stepS)
    actOut## = zero##(2, .b)
    for .pass to 2
        .both = 0
        .any = 0
        .n1 = 0
        .n2 = 0
        .sxy = 0
        .sx = 0
        .sy = 0
        .sxx = 0
        .syy = 0
        .first = min(0, global_offset_s)
        .bins = if .pass = 1 then ceiling((max(rcDur[1], rcDur[2] + global_offset_s) - .first) / stepS) else .b fi
        .r[1] = 1
        .r[2] = 1
        for .i to .bins
            .t = (.i - 0.5) * stepS
            for .v to 2
                if .pass = 1
                    .s = .t + .first - rcOff[.v]
                else
                    .o = .t * srOut
                    while .r[.v] < rnN[.v] and rnOut[.v, min(.r[.v] + 1, rnN[.v])] <= .o
                        .r[.v] = .r[.v] + 1
                    endwhile
                    .s = (.o - rnOut[.v, .r[.v]] + rnSrc[.v, .r[.v]]) / srOut
                endif
                .f = ceiling(.s / stepS)
                .a[.v] = 0
                .lev[.v] = 0
                if .f >= 1 and .f <= nFr[.v]
                    .a[.v] = act##[.v, .f]
                    .lev[.v] = if .a[.v] > 0 then max(0, nE##[.v, .f]) else 0 fi
                endif
                if .pass = 2
                    actOut##[.v, .i] = .a[.v]
                endif
            endfor
            .both = .both + .a[1] * .a[2]
            .any = .any + max(.a[1], .a[2])
            .n1 = .n1 + .a[1]
            .n2 = .n2 + .a[2]
            .sx = .sx + .lev[1]
            .sy = .sy + .lev[2]
            .sxy = .sxy + .lev[1] * .lev[2]
            .sxx = .sxx + .lev[1] ^ 2
            .syy = .syy + .lev[2] ^ 2
        endfor
        ovl[.pass] = if min(.n1, .n2) > 0 then .both / min(.n1, .n2) else 0 fi
        .den = (.sxx - .sx ^ 2 / .bins) * (.syy - .sy ^ 2 / .bins)
        envR[.pass] = if .den > 1e-9 then (.sxy - .sx * .sy / .bins) / sqrt(.den) else undefined fi
    endfor
    # Source material that reaches the output
    for .v to 2
        .lost = 0
        .reach = 0
        for .r to rnN[.v]
            .a0 = rnSrc[.v, .r]
            .z0 = .a0 + (if .r < rnN[.v] then rnOut[.v, .r + 1] else rnEnd[.v] fi) - rnOut[.v, .r]
            .lost = .lost + max(0, .a0 - .reach)
            .reach = max(.reach, .z0)
        endfor
        kept[.v] = 1 - .lost / rcNs[.v]
    endfor
    rcChanged = 0
    for .v to 2
        if rnN[.v] > 1 or abs(rcHead[.v] - rcOff[.v]) > 1e-6
            rcChanged = 1
        endif
    endfor
endproc

# (called before the report, so that its note is printed)
procedure rcCheckOutput
    if output_mode = 2 or output_mode = 3
        .v = output_mode - 1
        if rnN[.v] = 1
            @rcNote: "The chosen output, voice " + mid$("AB", .v, 1) + ", was not stretched" + if abs(rcHead[.v] - rcOff[.v]) > 1e-6 then " (it was only shifted in time)." else " or moved. Choose the other voice, or other voice roles." fi
        endif
    endif
endproc

procedure rcRender
    .modes$[1] = "Independent"
    .modes$[2] = "Synchrony"
    .modes$[3] = "Resonance"
    .modes$[4] = "Complementary"
    .modes$[5] = "Contrast"
    .modes$[6] = "ConvDiv"
    .tag$ = if rcChanged then .modes$[interaction_mode] else if global_offset_s <> 0 then "OffsetOnly" else "OriginalTiming" fi fi
    for .v to 2
        .id = Create Sound from formula: "PS_" + .tag$ + "_" + mid$("AB", .v, 1) + "_" + rcName$[.v], rcCh[.v], 0, nOut / srOut, srOut, "0"
        voiceOut[.v] = .id
        .w = round(0.010 * srOut)
        .src$ = string$(rcWork[.v])
        for .r to rnN[.v]
            .o1 = rnOut[.v, .r]
            .o2 = if .r < rnN[.v] then rnOut[.v, .r + 1] else rnEnd[.v] fi
            .read$ = "object[" + .src$ + ", row, col + (" + string$(rnSrc[.v, .r] - .o1) + ")]"
            # fade in over the previous run, copy, fade out
            .c1 = .o1
            if .r > 1
                Formula (part): .o1 / srOut, (.o1 + .w) / srOut, 1, rcCh[.v],
                    ... "self + " + .read$ + " * (0.5 - 0.5 * cos(pi * (col - " + string$(.o1) + " - 0.5) / " + string$(.w) + "))"
                .c1 = .o1 + .w
            endif
            .c2 = min(nOut, .o2)
            if .c2 > .c1
                Formula (part): .c1 / srOut, .c2 / srOut, 1, rcCh[.v], .read$
            endif
            if .r < rnN[.v] and .o2 < nOut
                Formula (part): .o2 / srOut, (.o2 + .w) / srOut, 1, rcCh[.v],
                    ... "self + " + .read$ + " * (0.5 + 0.5 * cos(pi * (col - " + string$(.o2) + " - 0.5) / " + string$(.w) + "))"
            endif
        endfor
        if rcCut > 0 and rnEnd[.v] > nOut
            .f = round(0.01 * srOut)
            Formula (part): (nOut - .f) / srOut, nOut / srOut, 1, rcCh[.v], "self * (" + string$(nOut) + " - col) / " + string$(.f)
        endif
    endfor
    compositeID = 0
    rcGain = 1
    if output_mode = 1 or output_mode = 4
        compositeID = Create Sound from formula: "PS_" + .tag$ + "_" + rcName$[1] + "_" + rcName$[2], 2, 0, nOut / srOut, srOut, "0"
        for .v to 2
            .level = 1
            if normalize_voices
                selectObject: voiceOut[.v]
                .p = Get absolute extremum: 0, 0, "None"
                if .p > 0
                    .level = 0.7 / .p
                endif
            endif
            .side = if .v = 1 then -1 else 1 fi
            selectObject: compositeID
            for .c to rcCh[.v]
                # Channels keep their left-right spread, narrowed towards
                # the side of the voice. No channel is discarded.
                .x = 0
                if rcCh[.v] > 1
                    .x = -1 + 2 * (.c - 1) / (rcCh[.v] - 1)
                endif
                .pos = (1 - voice_separation) * .x + voice_separation * .side
                .ang = (.pos + 1) * pi / 4
                # A multichannel voice folded to one side is averaged.
                .k = .level
                if rcCh[.v] > 1
                    .k = .level * ((1 - voice_separation) * min(1, 2 / rcCh[.v]) + voice_separation / rcCh[.v])
                endif
                .gl = .k * cos(.ang)
                .gr = .k * sin(.ang)
                Formula: "self + (if row = 1 then " + fixed$(.gl, 12) + " else " + fixed$(.gr, 12) + " fi) * object[" + string$(voiceOut[.v]) + ", " + string$(.c) + ", col]"
            endfor
        endfor
        .p = Get absolute extremum: 0, 0, "None"
        if .p > 0.99
            rcGain = 0.99 / .p
            Formula: "self * rcGain"
        endif
    endif
endproc

# Complementarity is judged on the whole result, not only event by event.
# The chain is compared with a chain limited to pairs that agree on the
# block shift with the least overlap. The better one is kept, and if
# neither lowers the overlap the original timing stays.
procedure rcOverlapOfPlan
    .end = 0
    for .v to 2
        .end = max(.end, knO[.v, nKnot[.v]])
        .k[.v] = 2
    endfor
    .both = 0
    .n1 = 0
    .n2 = 0
    for .i to ceiling(.end / stepS)
        .t = (.i - 0.5) * stepS
        for .v to 2
            .a[.v] = 0
            if .t >= knO[.v, 1] and .t < knO[.v, nKnot[.v]]
                while .k[.v] < nKnot[.v] and knO[.v, .k[.v]] < .t
                    .k[.v] = .k[.v] + 1
                endwhile
                .s = knS[.v, .k[.v]] - (knO[.v, .k[.v]] - .t) / knR[.v, .k[.v]]
                .a[.v] = act##[.v, min(nFr[.v], max(1, ceiling(.s / stepS)))]
            endif
        endfor
        .both = .both + .a[1] * .a[2]
        .n1 = .n1 + .a[1]
        .n2 = .n2 + .a[2]
    endfor
    .v = if min(.n1, .n2) > 0 then .both / min(.n1, .n2) else 0 fi
endproc

procedure rcComplement
    .notes = nNotes
    # original timing
    .all = nSel
    nSel = 0
    @rcMapping
    @rcOverlapOfPlan
    .before = rcOverlapOfPlan.v
    nSel = .all
    @rcMapping
    @rcOverlapOfPlan
    .chain = rcOverlapOfPlan.v
    for .k to nSel
        .old[.k] = sel[.k]
    endfor
    # best block shift of B against A
    .stride = max(1, ceiling(nFr[2] / 3000))
    .m = round(min(rcTargets.lagMax, maximum_displacement_s / max(abs(wShare[1]), abs(wShare[2]))) / stepS)
    .hop = max(2, round(.m / 50))
    .best = 1e9
    .shift = 0
    .off = round(global_offset_s / stepS)
    for .s from -floor(.m / .hop) to floor(.m / .hop)
        .hit = 0
        for .j to floor(nFr[2] / .stride)
            .f = .j * .stride
            if act##[2, .f] > 0
                .g = .f + .off + .s * .hop
                if .g >= 1 and .g <= nFr[1]
                    .hit = .hit + act##[1, .g]
                endif
            endif
        endfor
        # a slight preference for the smaller shift
        .hit = .hit * (1 + 0.05 * abs(.s * .hop) / .m) + 1e-6 * abs(.s)
        if .hit < .best
            .best = .hit
            .shift = .s * .hop * stepS
        endif
    endfor
    for .n to nNodes
        .gain[.n] = ndGain[.n]
        if abs(ndLag[.n] - ndLag0[.n] - .shift) > 0.12
            ndGain[.n] = -99
        endif
    endfor
    @rcChain
    for .n to nNodes
        ndGain[.n] = .gain[.n]
    endfor
    if nSel > 0
        if ndScore[sel[nSel]] < 0
            nSel = 0
        endif
    endif
    .block = 9
    if nSel > 0
        @rcMapping
        @rcOverlapOfPlan
        .block = rcOverlapOfPlan.v
    endif
    if .block > .chain
        nSel = .all
        for .k to nSel
            sel[.k] = .old[.k]
        endfor
    endif
    nNotes = .notes
    if min(.chain, .block) > .before - 0.01 and .all > 0
        nSel = 0
        @rcNote: "No complementary arrangement within the limits lowers the activity overlap (" + fixed$(.before, 2) + "). The original timing was kept."
    endif
endproc

# ------------------------------------------------------------
# Report, Tables, picture, selection
# ------------------------------------------------------------
procedure rcReport
    .mode$ = rcModeName$[interaction_mode]
    appendInfoLine: ""
    appendInfoLine: "=============================================="
    appendInfoLine: "  ", .mode$
    appendInfoLine: "=============================================="
    appendInfoLine: "PARAMETERS"
    appendInfoLine: "  Preset                  ", rcPresetName$[preset]
    appendInfoLine: "  Morphological affinity  ", fixed$(morphological_affinity, 2), " (", rcProfile$[affinity_profile], "; relation: ", rcBasis$[relBasis], ")"
    if interaction_mode = 1
        appendInfoLine: "  Temporal coupling       (not applied in Independent Correspondence)"
    elsif rcTraj = 1 or interaction_mode = 6
        appendInfoLine: "  Temporal coupling       ", fixed$(temporal_coupling, 2)
    else
        appendInfoLine: "  Temporal coupling       from ", fixed$(minimum_coupling, 2), " to ", fixed$(temporal_coupling, 2)
    endif
    appendInfoLine: "  Formal trajectory       ", rcTrajName$[rcTraj], if interaction_mode = 6 then " (shapes the distance between the voices, up to " + fixed$(separation_s, 2) + " s)" else "" fi
    appendInfoLine: "  Voice roles             ", rcRole$[voice_roles], if voice_roles = 3 then " (share of B " + fixed$(adaptation_balance, 2) + ")" else "" fi
    if interaction_mode = 3
        appendInfoLine: "  Response delay          ", fixed$(preferred_delay_s, 2), " s preferred, ", fixed$(minimum_delay_s, 2), " to ", fixed$(maximum_delay_s, 2), " s, variability ", fixed$(delay_variability_s, 2), " s, ", rcDirName$[response_direction]
    endif
    appendInfoLine: "  Limits                  displacement ", fixed$(maximum_displacement_s, 2), " s; stretch ", fixed$(minimum_stretch, 2), " to ", fixed$(maximum_stretch, 2), if elastic_pauses then "; pauses " + fixed$(pauseMin, 2) + " to " + fixed$(pauseMax, 2) else "" fi
    appendInfoLine: "  Random seed             ", rcSeed, if random_seed = 0 then " (drawn now; enter it to repeat this result)" else "" fi
    appendInfoLine: "SOURCES"
    for .v to 2
        .k$ = mid$("AB", .v, 1)
        appendInfoLine: "  ", .k$, " ", rcName$[.v], ": ", fixed$(rcDur[.v], 3), " s, ", rcSR[.v], " Hz, ", rcCh[.v], " channel(s), ", nFr[.v], " frames, active ", fixed$(actTime[.v], 2), " s"
        if evN[.v] > 0
            .d# = zero#(evN[.v])
            .sum = 0
            for .g to evN[.v]
                .d#[.g] = evDur[evOff[.v] + .g]
                .sum = .sum + .d#[.g] / evN[.v]
            endfor
            .d# = sort#(.d#)
            appendInfoLine: "    events ", evN[.v], ": duration min ", fixed$(.d#[1], 2), ", median ", fixed$(.d#[ceiling(evN[.v] / 2)], 2), ", mean ", fixed$(.sum, 2), ", max ", fixed$(.d#[evN[.v]], 2), " s"
        endif
        appendInfoLine: "    range (5-95%) energy ", fixed$(rcWd[.v, 1], 1), " dB, spectral centre ", fixed$(100 * 2 ^ rcLo[.v, 2], 0), "-", fixed$(100 * 2 ^ (rcLo[.v, 2] + rcWd[.v, 2]), 0), " Hz, spread ", fixed$(rcLo[.v, 3], 2), "-", fixed$(rcLo[.v, 3] + rcWd[.v, 3], 2), " oct"
    endfor
    appendInfoLine: "  Normalization: ", fixed$(100 * (1 - shared_normalization), 0), " percent within each recording, ", fixed$(100 * shared_normalization, 0), " percent shared"
    if rcPossible
        appendInfoLine: "WHAT THE MATERIAL CONTAINS (independent of the mode)"
        appendInfoLine: "  Affinity of all pairs   mean ", fixed$(affMean, 2), ", spread ", fixed$(affSd, 2)
        if evidenceP <> undefined
            .ratio = evidenceScore / max(1e-9, evidenceNull)
            .s$ = "none: shuffled events match as well, so any order is imposed by the composition"
            if evidenceP <= 0.05 and .ratio >= 1.25
                .s$ = "clear: both voices contain a common order of gestures"
            elsif evidenceP <= 0.05
                .s$ = "weak"
            endif
            evidence$ = if left$(.s$, 1) = "n" then "none" else if left$(.s$, 1) = "c" then "clear" else "weak" fi fi
            appendInfoLine: "  Ordered correspondence  ", .s$
            appendInfoLine: "                          (chain ", fixed$(evidenceScore, 3), " against ", fixed$(evidenceNull, 3), " after shuffling, p = ", fixed$(evidenceP, 2), ", ", evidenceRuns, " shuffles)"
        endif
        if lagEstimate <> undefined
            if lagSupport >= 0.5
                appendInfoLine: "  Common time offset      B - A = ", fixed$(lagEstimate, 3), " s, supported by ", fixed$(100 * lagSupport, 0), " percent of the events of A"
            else
                appendInfoLine: "  Common time offset      none (best candidate ", fixed$(lagEstimate, 2), " s has the support of only ", fixed$(100 * lagSupport, 0), " percent)"
            endif
        endif
        appendInfoLine: "RELATIONSHIPS"
        appendInfoLine: "  Event pairs             ", nPairs, "; above the matching threshold (", fixed$(matching_threshold, 2), "): ", nAbove
        appendInfoLine: "  Candidate anchors       ", nNodes
        appendInfoLine: "  Selected                ", nSel, if interaction_mode = 1 then " (not used for timing)" else " temporal anchors" fi
        appendInfoLine: "  Rejected                ", nFarOff, " displacement too large, ", nCross, " crossing or sharing an event, ", nStretch, " stretch limits, ", nWeaker, " weaker in the chain", if interaction_mode = 4 then ", " + string$(nNoSpace) + " without free space" else "" fi
        if nSel > 0
            appendInfoLine: "  Mean affinity           ", fixed$(sumAff, 2), if relBasis > 1 then "; mean " + rcBasis$[relBasis] + " value " + fixed$(sumRel, 2) else "" fi
            .base = 0
            for .i to evN[1]
                for .j to evN[2]
                    if aff##[.i, .j] >= 0.6 and affGain##[.i, .j] >= affSd
                        .base = .base + 1 / nPairs
                    endif
                endfor
            endfor
            appendInfoLine: "  Close matches           ", nClear, " of ", nSel, " (affinity at least 0.60 and distinctive; ", fixed$(100 * .base, 0), " percent of all pairs qualify). The other ", nSel - nClear, " are imposed by the composition."
            if evidence$ = "none" and nClear > 0
                appendInfoLine: "                          These matches are single resemblances: the material does not support their order."
            endif
            appendInfoLine: "TIMING (B anchor minus A anchor)"
            appendInfoLine: "     A     B   affinity  original   target  realized  coupling asked / achieved"
            for .k to min(nSel, 40)
                .n = sel[.k]
                @rcNum: ndI[.n], 0, 6
                .l$ = rcNum.s$
                @rcNum: ndJ[.n], 0, 6
                .l$ = .l$ + rcNum.s$
                @rcNum: aff##[ndI[.n], ndJ[.n]], 2, 10
                .l$ = .l$ + rcNum.s$ + if mpClear[.k] then "*" else " " fi
                @rcNum: ndLag0[.n], 3, 9
                .l$ = .l$ + rcNum.s$
                @rcNum: mpTarget[.k], 3, 9
                .l$ = .l$ + rcNum.s$
                @rcNum: mpLag[.k], 3, 10
                .l$ = .l$ + rcNum.s$
                @rcNum: mpC[.k], 2, 11
                .l$ = .l$ + rcNum.s$
                @rcNum: mpAch[.k], 2, 9
                appendInfoLine: .l$, rcNum.s$
            endfor
            if nSel > 40
                appendInfoLine: "     ... ", nSel - 40, " more (Keep_tables gives all)"
            endif
            appendInfoLine: "     (* close match; - : the target is within 30 ms of the original)"
            appendInfoLine: "  Mean distance |lag|     ", fixed$(round(sumLag0 * 1000) / 1000, 3), " s original, ", fixed$(round(sumLag1 * 1000) / 1000, 3), " s realized"
            appendInfoLine: "  Mean residual           ", fixed$(round(sumResid * 1000) / 1000, 3), " s between realized and target"
            if achieved <> undefined
                appendInfoLine: "  Coupling                ", fixed$(asked, 2), " asked, ", fixed$(achieved, 2), " achieved (realized share of the way to the target)"
            endif
            appendInfoLine: "  Displacement            A mean ", fixed$(round(sumShift[1] * 1000) / 1000, 3), ", max ", fixed$(round(maxShift[1] * 1000) / 1000, 3), " s; B mean ", fixed$(round(sumShift[2] * 1000) / 1000, 3), ", max ", fixed$(round(maxShift[2] * 1000) / 1000, 3), " s"
        endif
    endif
    appendInfoLine: "REALIZATION"
    appendInfoLine: "  Stretch                 sounding ", fixed$(stMin, 2), " to ", fixed$(stMax, 2), ", pauses ", fixed$(paMin, 2), " to ", fixed$(paMax, 2)
    appendInfoLine: "  Splices                 A ", rnN[1] - 1, ", B ", rnN[2] - 1, " (", rnLow[1] + rnLow[2], " with a weak waveform match)"
    appendInfoLine: "  Source material kept    A ", fixed$(100 * kept[1], 1), ", B ", fixed$(100 * kept[2], 1), " percent (the rest was removed by time compression)"
    appendInfoLine: "  Activity overlap        ", fixed$(ovl[1], 2), " original, ", fixed$(ovl[2], 2), " in the output (share of the less active voice)"
    @rcNum: envR[1], 2, 0
    .a$ = rcNum.s$
    @rcNum: envR[2], 2, 0
    appendInfoLine: "  Energy correlation      ", .a$, " original, ", rcNum.s$, " in the output"
    appendInfoLine: "  Output duration         ", fixed$(outDur, 3), " s"
    if output_mode = 5
        appendInfoLine: "  Analysis only: no audio was made; the timing above is the plan."
    elsif rcGain < 1
        appendInfoLine: "  Peak protection         one global gain of ", fixed$(20 * log10(rcGain), 2), " dB on the composite"
    else
        appendInfoLine: "  Level                   original levels, no gain applied"
    endif
    appendInfoLine: "  Processing time         ", fixed$(rcTime, 2), " s (without drawing)"
    if nNotes > 0
        appendInfoLine: "NOTES"
        for .n to nNotes
            appendInfoLine: "  - ", rcNote$[.n]
        endfor
    endif
endproc

procedure rcNum: .x, .dec, .width
    if .x = undefined
        .s$ = "-"
    else
        .x = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .x = 0
            .s$ = if .dec > 0 then "0." + left$("0000", .dec) else "0" fi
        else
            .s$ = fixed$(.x, .dec)
        endif
    endif
    while length(.s$) < .width
        .s$ = " " + .s$
    endwhile
endproc

procedure rcTables
    for .v to 2
        rcTable[.v] = Create Table with column names: "PS_events_" + mid$("AB", .v, 1) + "_" + rcName$[.v], evN[.v],
            ... "event start end duration anchor label energy energy_sd spectral_centre centre_sd spread flux periodicity voiced pitch_semitones attack_share rise_per_s fall_per_s peaks significance energy_contour centre_contour periodicity_contour pitch_contour"
        for .e to evN[.v]
            .g = evOff[.v] + .e
            Set numeric value: .e, "event", .e
            Set numeric value: .e, "start", evT1[.g]
            Set numeric value: .e, "end", evT2[.g]
            Set numeric value: .e, "duration", evDur[.g]
            Set numeric value: .e, "anchor", evAnchor[.g]
            Set string value: .e, "label", replace$(evLabel$[.g], " ", "_", 0)
            Set numeric value: .e, "energy", evE[.g]
            Set numeric value: .e, "energy_sd", evSdE[.g]
            Set numeric value: .e, "spectral_centre", evC[.g]
            Set numeric value: .e, "centre_sd", evSdC[.g]
            Set numeric value: .e, "spread", evS[.g]
            Set numeric value: .e, "flux", evFlux[.g]
            Set numeric value: .e, "periodicity", evH[.g]
            Set numeric value: .e, "voiced", evVoiced[.g]
            if evVoiced[.g] > 0
                Set numeric value: .e, "pitch_semitones", evPitch[.g] - 100
            endif
            Set numeric value: .e, "attack_share", evAttack[.g]
            Set numeric value: .e, "rise_per_s", evRise[.g]
            Set numeric value: .e, "fall_per_s", evFall[.g]
            Set numeric value: .e, "peaks", evPeaks[.g]
            Set numeric value: .e, "significance", evWeight[.g]
            .a$ = ""
            .b$ = ""
            .c$ = ""
            .d$ = ""
            for .r to contour_points
                .a$ = .a$ + "|" + fixed$(ctE[.g, .r], 2)
                .b$ = .b$ + "|" + fixed$(ctC[.g, .r], 2)
                .c$ = .c$ + "|" + fixed$(ctH[.g, .r], 2)
                .d$ = .d$ + "|" + if ctP[.g, .r] = undefined then "u" else fixed$(ctP[.g, .r], 1) fi
            endfor
            Set string value: .e, "energy_contour", .a$
            Set string value: .e, "centre_contour", .b$
            Set string value: .e, "periodicity_contour", .c$
            Set string value: .e, "pitch_contour", .d$
        endfor
    endfor
    if rcPossible
        # The relational graph: many-to-many, above the threshold
        .n = 0
        for .i to evN[1]
            for .j to evN[2]
                if (relVal##[.i, .j] >= matching_threshold or aff##[.i, .j] >= matching_threshold) and .n < 5000
                    .n = .n + 1
                    .pi[.n] = .i
                    .pj[.n] = .j
                endif
            endfor
        endfor
        rcTable[3] = Create Table with column names: "PS_candidates", .n,
            ... "event_A event_B relation affinity distinctiveness original_lag duration_ratio s_dynamic s_spectral s_articulation s_duration s_periodicity s_pitch selected"
        for .k to .n
            .i = .pi[.k]
            .j = .pj[.k]
            .sel = 0
            for .m to nSel
                if ndI[sel[.m]] = .i and ndJ[sel[.m]] = .j
                    .sel = 1
                endif
            endfor
            Set numeric value: .k, "event_A", .i
            Set numeric value: .k, "event_B", .j
            Set numeric value: .k, "relation", relVal##[.i, .j]
            Set numeric value: .k, "affinity", aff##[.i, .j]
            Set numeric value: .k, "distinctiveness", affGain##[.i, .j] / affSd
            Set numeric value: .k, "original_lag", evAnchor[evN[1] + .j] + global_offset_s - evAnchor[.i]
            Set numeric value: .k, "duration_ratio", evDur[evN[1] + .j] / evDur[.i]
            Set numeric value: .k, "s_dynamic", cmp1##[.i, .j]
            Set numeric value: .k, "s_spectral", cmp2##[.i, .j]
            Set numeric value: .k, "s_articulation", cmp3##[.i, .j]
            Set numeric value: .k, "s_duration", cmp4##[.i, .j]
            Set numeric value: .k, "s_periodicity", cmp5##[.i, .j]
            if evVoiced[.i] >= 0.4 and evVoiced[evN[1] + .j] >= 0.4
                Set numeric value: .k, "s_pitch", cmp6##[.i, .j]
            endif
            Set numeric value: .k, "selected", .sel
        endfor
        rcTable[4] = Create Table with column names: "PS_anchors", nSel,
            ... "event_A event_B affinity relation close_match original_A original_B output_A output_B original_lag target_lag realized_lag coupling_asked coupling_achieved displacement_A displacement_B composition_time"
        for .k to nSel
            .n = sel[.k]
            Set numeric value: .k, "event_A", ndI[.n]
            Set numeric value: .k, "event_B", ndJ[.n]
            Set numeric value: .k, "affinity", aff##[ndI[.n], ndJ[.n]]
            Set numeric value: .k, "relation", relVal##[ndI[.n], ndJ[.n]]
            Set numeric value: .k, "close_match", mpClear[.k]
            Set numeric value: .k, "original_A", ndTA[.n]
            Set numeric value: .k, "original_B", ndTB[.n]
            Set numeric value: .k, "output_A", mpOut[1, .k]
            Set numeric value: .k, "output_B", mpOut[2, .k]
            Set numeric value: .k, "original_lag", ndLag0[.n]
            Set numeric value: .k, "target_lag", mpTarget[.k]
            Set numeric value: .k, "realized_lag", mpLag[.k]
            Set numeric value: .k, "coupling_asked", mpC[.k]
            if mpAch[.k] <> undefined
                Set numeric value: .k, "coupling_achieved", mpAch[.k]
            endif
            Set numeric value: .k, "displacement_A", mpShift[1, .k]
            Set numeric value: .k, "displacement_B", mpShift[2, .k]
            Set numeric value: .k, "composition_time", mpU[.k]
        endfor
    endif
    rcTable[5] = Create Table with column names: "PS_time_maps", nKnot[1] + nKnot[2] - 2,
        ... "voice source_start source_end output_start output_end stretch"
    .k = 0
    for .v to 2
        for .n from 2 to nKnot[.v]
            .k = .k + 1
            Set string value: .k, "voice", mid$("AB", .v, 1)
            Set numeric value: .k, "source_start", knS[.v, .n - 1]
            Set numeric value: .k, "source_end", knS[.v, .n]
            Set numeric value: .k, "output_start", knO[.v, .n - 1]
            Set numeric value: .k, "output_end", knO[.v, .n]
            Set numeric value: .k, "stretch", knR[.v, .n]
        endfor
    endfor
endproc

procedure rcFinish
    appendInfoLine: ""
    appendInfoLine: "=============================================="
    appendInfoLine: "  COMPLETE"
    appendInfoLine: "=============================================="
    if output_mode = 5
        selectObject: soundA
        plusObject: soundB
    else
        if output_mode = 2
            removeObject: voiceOut[2]
            selectObject: voiceOut[1]
        elsif output_mode = 3
            removeObject: voiceOut[1]
            selectObject: voiceOut[2]
        elsif output_mode = 1
            removeObject: voiceOut[1], voiceOut[2]
            selectObject: compositeID
        else
            selectObject: compositeID
        endif
        appendInfoLine: "Created: ", selected$("Sound"), if output_mode = 4 then " and both transformed voices" else "" fi
        if play_result
            Play
        endif
        if output_mode = 4
            plusObject: voiceOut[1]
            plusObject: voiceOut[2]
        endif
    endif
endproc

# Font before viewport, viewport before axes: a later font change or a
# box moves the drawing frame.
procedure rcPanel: .f, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .f
    Select inner viewport: 0.60, 7.70, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure rcTitle: .y1, .y2, .s$
    @rcPanel: 7, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 1 + 0.04 / (.y2 - .y1), "bottom", .s$
endproc

procedure rcBox: .y1, .y2
    @rcPanel: 6, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
endproc

procedure rcColour: .k
    # eight distinguishable colours, in turn along the chain
    .k = ((.k - 1) mod 8) + 1
    .s$ = if .k = 1 then "{0.80, 0.25, 0.25}" else if .k = 2 then "{0.20, 0.45, 0.80}" else if .k = 3 then "{0.20, 0.65, 0.35}" else if .k = 4 then "{0.85, 0.55, 0.10}" else if .k = 5 then "{0.55, 0.30, 0.70}" else if .k = 6 then "{0.10, 0.65, 0.65}" else if .k = 7 then "{0.80, 0.35, 0.60}" else "{0.50, 0.50, 0.15}" fi fi fi fi fi fi fi
endproc

procedure rcWave: .id, .y1, .y2, .t1, .t2, .shift, .peak
    # one waveform on a shared time axis
    selectObject: .id
    .tmp = Extract one channel: 1
    .d = Get total duration
    .x1 = 0.60 + 7.10 * (.shift - .t1) / (.t2 - .t1)
    .x2 = 0.60 + 7.10 * (.shift + .d - .t1) / (.t2 - .t1)
    Font size: 6
    Select inner viewport: .x1, .x2, .y1, .y2
    Draw: 0, 0, -.peak, .peak, "no", "Curve"
    removeObject: .tmp
endproc

procedure rcStep: .span
    .raw = .span / 10
    .mag = 10 ^ floor(log10(.raw))
    .q = .raw / .mag
    .v = .mag * (if .q <= 1 then 1 else if .q <= 2 then 2 else if .q <= 5 then 5 else 10 fi fi fi)
endproc

procedure rcDraw
    Erase all
    .page = 9.70
    .grey$ = "{0.97, 0.97, 0.97}"
    .text$ = "{0.35, 0.35, 0.50}"
    .ca$ = "{0.25, 0.45, 0.75}"
    .cb$ = "{0.75, 0.45, 0.35}"
    .na$ = replace$(rcName$[1], "_", "\_ ", 0)
    .nb$ = replace$(rcName$[2], "_", "\_ ", 0)
    @rcPanel: 12, 0.02, 0.50, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Perceptual Synchrony v4.1: " + rcModeName$[interaction_mode] + "##"
    @rcPanel: 7, 0.02, 0.50, 0, 1, 0, 1
    Colour: .text$
    Text: 0.5, "centre", 0.18, "half", "A " + .na$ + " | B " + .nb$ + " | preset " + rcPresetName$[preset] + " | affinity " + fixed$(morphological_affinity, 2) + " | coupling " + fixed$(temporal_coupling, 2) + " | " + rcTrajName$[rcTraj]

    # === A-C. SOURCES, EVENTS, RELATIONAL GRAPH (original timeline) ===
    .t1 = min(0, global_offset_s)
    .t2 = max(rcDur[1], rcDur[2] + global_offset_s)
    .peak = max(1e-5, max(rcPeak[1], rcPeak[2]))
    .ya1 = 0.80
    .ya2 = 1.40
    .yb1 = 2.50
    .yb2 = 3.10
    for .v to 2
        .y1 = if .v = 1 then .ya1 else .yb1 fi
        .y2 = if .v = 1 then .ya2 else .yb2 fi
        @rcPanel: 6, .y1, .y2, .t1, .t2, 0, 1
        Paint rectangle: .grey$, .t1, .t2, 0, 1
        for .g to evN[.v]
            .h = evOff[.v] + .g
            .c$ = if .g mod 2 then "{0.90, 0.90, 0.93}" else "{0.84, 0.84, 0.89}" fi
            for .k to nSel
                .n = sel[.k]
                if (.v = 1 and ndI[.n] = .g) or (.v = 2 and ndJ[.n] = .g)
                    @rcColour: .k
                    .c$ = rcColour.s$
                endif
            endfor
            .a = evT1[.h] + rcOff[.v]
            .b = evT2[.h] + rcOff[.v]
            # event strip on the side that faces the other voice
            if .v = 1
                Paint rectangle: .c$, .a, .b, 0, 0.16
            else
                Paint rectangle: .c$, .a, .b, 0.84, 1
            endif
        endfor
        Colour: if .v = 1 then .ca$ else .cb$ fi
        @rcWave: rcWork[.v], .y1, .y2, .t1, .t2, rcOff[.v], .peak
        @rcPanel: 6, .y1, .y2, .t1, .t2, 0, 1
        Colour: "{0.25, 0.25, 0.35}"
        Line width: 1
        for .g to evN[.v]
            .x = evAnchor[evOff[.v] + .g] + rcOff[.v]
            if .v = 1
                Draw line: .x, 0, .x, 0.24
            else
                Draw line: .x, 0.76, .x, 1
            endif
        endfor
    endfor
    # graph between the two strips
    @rcPanel: 6, .ya2, .yb1, .t1, .t2, 0, 1
    if rcPossible
        Line width: 1
        Colour: "{0.80, 0.80, 0.84}"
        # the two strongest candidates of every event of A
        for .i to evN[1]
            .was = 0
            for .pass to 2
                .best = matching_threshold
                .at = 0
                for .j to evN[2]
                    if relVal##[.i, .j] >= .best and (.pass = 1 or .j <> .was)
                        .best = relVal##[.i, .j]
                        .at = .j
                    endif
                endfor
                .was = .at
                if .at > 0
                    Draw line: evAnchor[.i], 1, evAnchor[evN[1] + .at] + rcOff[2], 0
                endif
            endfor
        endfor
        for .k to nSel
            .n = sel[.k]
            @rcColour: .k
            Colour: rcColour.s$
            Line width: 1 + 2 * relVal##[ndI[.n], ndJ[.n]]
            if mpClear[.k] = 0
                Dashed line
            endif
            Draw line: ndTA[.n], 1, ndTB[.n] + rcOff[2], 0
            Solid line
        endfor
        Line width: 1
    endif
    @rcBox: .ya1, .ya2
    @rcBox: .yb1, .yb2
    @rcStep: .t2 - .t1
    @rcPanel: 6, .yb1, .yb2, .t1, .t2, 0, 1
    Marks bottom every: 1, rcStep.v, "yes", "yes", "no"
    @rcTitle: .ya1, .ya2, "##Sources, events and relational graph## | original time | A above, B below"
    @rcPanel: 6, .yb2 + 0.17, .yb2 + 0.33, 0, 1, 0, 1
    Colour: .text$
    Text: 0, "left", 0.45, "half", "coloured lines: selected relations (solid = close match, dashed = imposed) | grey lines: other candidates | ticks: anchors"

    # === D. TEMPORAL TRANSFORMATION ===
    .y1 = 3.74
    .y2 = 4.60
    .m = 0.05
    for .v to 2
        for .n to nKnot[.v]
            .m = max(.m, abs(knO[.v, .n] + rcOrigin - rcOff[.v] - knS[.v, .n]))
        endfor
    endfor
    .m = .m * 1.25
    @rcPanel: 6, .y1, .y2, 0, outDur, -.m, .m
    Paint rectangle: .grey$, 0, outDur, -.m, .m
    Colour: "{0.80, 0.80, 0.80}"
    Draw line: 0, 0, outDur, 0
    for .v to 2
        # strips: compression (orange) and expansion (blue)
        .b1 = if .v = 1 then .m * 0.88 else -.m fi
        .b2 = if .v = 1 then .m else -.m * 0.88 fi
        for .n from 2 to nKnot[.v]
            .r = knR[.v, .n]
            if abs(.r - 1) > 0.005
                .q = min(1, abs(ln(.r)) / ln(2)) * 0.6 + 0.2
                if .r < 1
                    .c$ = "{" + fixed$(1 - 0.1 * .q, 2) + ", " + fixed$(1 - 0.5 * .q, 2) + ", " + fixed$(1 - 0.9 * .q, 2) + "}"
                else
                    .c$ = "{" + fixed$(1 - 0.9 * .q, 2) + ", " + fixed$(1 - 0.45 * .q, 2) + ", " + fixed$(1 - 0.1 * .q, 2) + "}"
                endif
                Paint rectangle: .c$, knO[.v, .n - 1], knO[.v, .n], .b1, .b2
            endif
        endfor
        Colour: if .v = 1 then .ca$ else .cb$ fi
        Line width: 1.5
        for .n from 2 to nKnot[.v]
            .d0 = knO[.v, .n - 1] + rcOrigin - rcOff[.v] - knS[.v, .n - 1]
            .d1 = knO[.v, .n] + rcOrigin - rcOff[.v] - knS[.v, .n]
            Draw line: knO[.v, .n - 1], .d0, knO[.v, .n], .d1
        endfor
        Line width: 1
        for .k to nSel
            Paint circle (mm): if .v = 1 then .ca$ else .cb$ fi, mpOut[.v, .k], mpShift[.v, .k], 0.7
        endfor
    endfor
    @rcBox: .y1, .y2
    @rcPanel: 6, .y1, .y2, 0, outDur, -.m, .m
    @rcStep: 4 * .m
    Marks left every: 1, rcStep.v, "yes", "yes", "no"
    @rcTitle: .y1, .y2, "##Temporal transformation## | displacement (s) of A (blue) and B (red) | strips: orange = compressed, blue = expanded (A top, B bottom)"

    # === E. COUPLING: asked and achieved ===
    .y1 = 4.88
    .y2 = 5.48
    @rcPanel: 6, .y1, .y2, 0, outDur, -0.15, 1.25
    Paint rectangle: .grey$, 0, outDur, -0.15, 1.25
    Colour: "{0.80, 0.80, 0.80}"
    Draw line: 0, 0, outDur, 0
    Draw line: 0, 1, outDur, 1
    Colour: .text$
    Line width: 1.5
    .prev = undefined
    for .x from 0 to 200
        @rcShape: .x / 200
        if interaction_mode = 6
            .y = rcShape.r
        elsif interaction_mode = 1
            .y = 0
        elsif rcTraj = 1
            .y = temporal_coupling
        else
            .y = minimum_coupling + (temporal_coupling - minimum_coupling) * rcShape.r
        endif
        if .x > 0
            Draw line: (.x - 1) / 200 * outDur, .prev, .x / 200 * outDur, .y
        endif
        .prev = .y
    endfor
    Line width: 1
    for .k to nSel
        if interaction_mode = 6
            .y = 1 - abs(mpLag[.k]) / max(0.001, max(separation_s, abs(ndLag0[sel[.k]])))
        else
            .y = mpAch[.k]
        endif
        if .y <> undefined
            @rcColour: .k
            Paint circle (mm): rcColour.s$, (mpOut[1, .k] + mpOut[2, .k]) / 2, min(1.2, max(-0.1, .y)), 0.8
        endif
    endfor
    @rcBox: .y1, .y2
    @rcPanel: 6, .y1, .y2, 0, outDur, -0.15, 1.25
    One mark left: 0, "yes", "yes", "no", ""
    One mark left: 1, "yes", "yes", "no", ""
    if interaction_mode = 6
        .s$ = "##Formal trajectory## | line: requested closeness (1 = together, 0 = apart) | dots: measured in the output"
    else
        .s$ = "##Temporal coupling## | line: requested | dots: achieved share of the way to the target, measured in the output"
    endif
    @rcTitle: .y1, .y2, .s$

    # === F. REALIZED RELATIONS ===
    .y1 = 5.76
    .y2 = 6.56
    .m = 0.05
    for .k to nSel
        .m = max(.m, max(abs(ndLag0[sel[.k]]), max(abs(mpLag[.k]), abs(mpTarget[.k]))))
    endfor
    .m = .m * 1.15
    @rcPanel: 6, .y1, .y2, 0, outDur, -.m, .m
    Paint rectangle: .grey$, 0, outDur, -.m, .m
    Colour: "{0.70, 0.70, 0.70}"
    Draw line: 0, 0, outDur, 0
    for .k to nSel
        .n = sel[.k]
        .x = (mpOut[1, .k] + mpOut[2, .k]) / 2
        @rcColour: .k
        Colour: rcColour.s$
        Draw line: .x, ndLag0[.n], .x, mpLag[.k]
        Draw circle (mm): .x, ndLag0[.n], 1.4
        Paint circle (mm): rcColour.s$, .x, mpLag[.k], 0.9
        if interaction_mode > 1
            Colour: "Black"
            .w = 0.006 * outDur
            Draw line: .x - .w, mpTarget[.k], .x + .w, mpTarget[.k]
        endif
    endfor
    @rcBox: .y1, .y2
    @rcPanel: 6, .y1, .y2, 0, outDur, -.m, .m
    @rcStep: 4 * .m
    Marks left every: 1, rcStep.v, "yes", "yes", "no"
    @rcTitle: .y1, .y2, "##Realized relations## | lag of B behind A (s) | ring = original, bar = target, dot = in the output"

    # === G. OUTPUT, on the same time axis ===
    .ya1 = 6.84
    .ya2 = 7.34
    .yb1 = 7.62
    .yb2 = 8.12
    if output_mode < 5
        for .v to 2
            .y1 = if .v = 1 then .ya1 else .yb1 fi
            .y2 = if .v = 1 then .ya2 else .yb2 fi
            Colour: if .v = 1 then .ca$ else .cb$ fi
            @rcWave: voiceOut[.v], .y1, .y2, 0, outDur, 0, .peak
        endfor
    endif
    @rcPanel: 6, .ya2, .yb1, 0, outDur, 0, 1
    for .k to nSel
        @rcColour: .k
        Colour: rcColour.s$
        Line width: 1.5
        Draw line: mpOut[1, .k], 1, mpOut[2, .k], 0
    endfor
    # activity: dark where both voices sound
    for .i to numberOfColumns(actOut##)
        if actOut##[1, .i] + actOut##[2, .i] = 2
            Paint rectangle: "{0.60, 0.60, 0.66}", (.i - 1) * stepS, min(outDur, .i * stepS), 0.44, 0.56
        endif
    endfor
    Line width: 1
    @rcBox: .ya1, .ya2
    @rcBox: .yb1, .yb2
    @rcStep: outDur
    @rcPanel: 6, .yb1, .yb2, 0, outDur, 0, 1
    Marks bottom every: 1, rcStep.v, "yes", "yes", "no"
    @rcTitle: .ya1, .ya2, "##Output voices## | same time axis as the three panels above | grey bar: both voices active" + if output_mode = 5 then " | analysis only: no audio" else "" fi
    @rcPanel: 7, .yb2 + 0.17, .yb2 + 0.33, 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", "Time (s)"

    # === SUMMARY ===
    .y1 = 8.62
    .y2 = 9.60
    @rcPanel: 6, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    .s$ = "##Events##  A " + string$(evN[1]) + " | B " + string$(evN[2]) + " | selected relations " + string$(nSel)
    if nSel > 0
        .s$ = .s$ + " (" + string$(nClear) + " close matches) | mean affinity " + fixed$(sumAff, 2)
    endif
    Text: 0.02, "left", 0.86, "half", .s$
    .s$ = "##Material##  ordered correspondence: " + evidence$
    if lagEstimate <> undefined
        if lagSupport >= 0.5
            .s$ = .s$ + " | common offset B - A = " + fixed$(lagEstimate, 3) + " s"
        else
            .s$ = .s$ + " | no common time offset"
        endif
    endif
    Text: 0.02, "left", 0.68, "half", .s$
    .s$ = "##Timing##  "
    if nSel > 0
        .s$ = .s$ + "mean distance " + fixed$(round(sumLag0 * 1000) / 1000, 3) + " -> " + fixed$(round(sumLag1 * 1000) / 1000, 3) + " s | mean residual " + fixed$(round(sumResid * 1000) / 1000, 3) + " s"
        if achieved <> undefined
            .s$ = .s$ + " | coupling asked " + fixed$(asked, 2) + ", achieved " + fixed$(achieved, 2)
        endif
    else
        .s$ = .s$ + "no relation selected, original timing"
    endif
    Text: 0.02, "left", 0.50, "half", .s$
    @rcNum: envR[1], 2, 0
    .a$ = rcNum.s$
    @rcNum: envR[2], 2, 0
    Text: 0.02, "left", 0.32, "half", "##Relation in sound##  activity overlap " + fixed$(ovl[1], 2) + " -> " + fixed$(ovl[2], 2) + " | energy correlation " + .a$ + " -> " + rcNum.s$
    Text: 0.02, "left", 0.14, "half", "##Realization##  stretch " + fixed$(stMin, 2) + "–" + fixed$(stMax, 2) + ", pauses " + fixed$(paMin, 2) + "–" + fixed$(paMax, 2) + " | splices A " + string$(rnN[1] - 1) + ", B " + string$(rnN[2] - 1) + " | kept A " + fixed$(100 * kept[1], 1) + "\%  B " + fixed$(100 * kept[2], 1) + "\%  | output " + fixed$(outDur, 2) + " s"
    @rcBox: .y1, .y2
    Select outer viewport: 0, 8, 0, .page
    Font size: 10
    Colour: "Black"
    Line width: 1
endproc
