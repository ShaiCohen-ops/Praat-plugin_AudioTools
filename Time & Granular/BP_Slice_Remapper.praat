# ============================================================
# Praat AudioTools - BP_Slice_Remapper.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.0 (2027) - temporal scales and counterpoint
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Composition with proportional durations. A geometric scale of N
#   durations takes the place of a pitch scale:
#       r[n] = R ^ (n / N),   n = 0 ... N - 1
#   With R = 3 and N = 13 this is the Bohlen-Pierce-inspired scale of the
#   earlier versions; other values of R and N are generalizations of the
#   formula, not Bohlen-Pierce tuning. Degree 0 is the shortest duration.
#   The ratio of two durations is a temporal interval:
#       d[j] / d[i] = R ^ ((j - i) / N)
#   When a sequence wraps round the end of the scale, the degree steps are
#   the same modulo N, but the ratio of the real durations is not.
#
#   Four independent layers, one engine:
#     1 scale         degrees, ratios, durations in whole samples
#     2 syntax        the order of the degrees: steps, patterns,
#                     transformations, memory
#     3 counterpoint  how the sequences, source blocks and onsets of the
#                     voices relate to one another
#     4 form          how syntax and counterpoint change over the sections
#   These layers write a list of events (voice, source, onset, duration,
#   all in samples). One renderer copies the events from the source: no
#   stretching, no pitch change, no effects.
#
#   A section is one pass through the N degrees in every voice. A cycle is
#   as many sections as there are source blocks. In strict syntax every
#   voice uses every source slice exactly once per cycle.
#
#   A degree can rule two different things:
#     Proportional slices   the duration of the fragment cut from the source
#     Natural gestures      the time from one onset to the next; detected
#                           gestures keep their own duration
#
#   Select one Sound. Needs Praat 6.3 or later.
#
# Changelog:
#   2.0 (2027):
#   - ORIGINAL BP REMAPPING is kept as a mode, with its four block presets,
#     directions, block directions, overlap and normalization. It runs on
#     the new engine and gives the samples of v1.2.3.
#   - CORRECTION: when a border fell exactly on a sample (an odd number of
#     samples and 2 or 4 blocks), v1.2.3 put that sample in both slices and
#     the output was one sample too long. Each sample is now used once.
#   - SCALE: explicit degrees; any expansion ratio above 1. Slice borders
#     are rounded from the exact positions, so that the errors never add up
#     and every source sample belongs to exactly one slice.
#   - SYNTAX: modular sequences (start + k * step) mod N with a check of the
#     greatest common divisor; alternating, expanding, contracting and
#     user-defined intervals; retrograde, inversion, rotation,
#     transposition, interval expansion and contraction, bounded mutation.
#   - Strict permutation (verified in the finished event list) or free
#     syntax with repetition and omission (counted and reported).
#   - COUNTERPOINT for 1 to 8 voices: contrary and complementary motion,
#     parallel, mirrors, rotation, canon, independent sequences. Each voice
#     has its own source blocks, onsets, position and optional delay.
#   - SYNCHRONIZATION: reunion at every section, free course, common ending.
#   - BOUNDARY ATTRACTION and REPULSION: a bounded search changes the order
#     of degrees; nothing is moved by gain or panning.
#   - HIERARCHY: proportional source sections (macro), degrees (meso),
#     subdivided slices (micro). Children fill their parent exactly.
#   - NATURAL GESTURES on proportional onset grids, with seven ways to
#     assign gestures to degrees and three overlap policies.
#   - FORM: nine trajectories over the sections; motif memory and recall.
#   - OUTPUT: stereo mix, separate voices, multichannel, structure only.
#     Source channels can be kept instead of mixed to mono.
#   - Random_seed, four tables, and a picture of the real event list.
#   - Edge fades as an alternative to crossfades: they smooth the joints
#     without moving any onset.
#   1.2.3 (2026):
#   - VIZ ONLY: moved the Output panel title away from the frame line.
#   - DSP/rendering unchanged from v1.2.
#   1.2.2 (2026):
#   - VIZ ONLY: moved the BP remap-map title into a dedicated in-panel
#     title band so it no longer collides with the panel frame.
#   - VIZ: source blocks now receive very light categorical tints that
#     match the central block colours; slice/block boundary lines are
#     neutral so colour has one semantic role: source-block identity.
#   - VIZ: increased title/legend/lane spacing in the central map.
#   - DSP/rendering unchanged from v1.2.
#   1.2.1 (2026):
#   - VIZ ONLY: aligned to the current Praat AudioTools suite:
#     Source -> BP remap map -> Output -> Summary.
#   - VIZ: central map now directly shows chronological source slices
#     and their L/R duration-sorted render orders; cell width encodes
#     slice duration and colour identifies the source block.
#   - VIZ: shared waveform scale, suite typography/panels, and safe
#     display names without Praat underscore subscripting.
#   - DSP/rendering unchanged from v1.2.
#   1.2 (2026):
#   - FIX: non-zero Sound time domains. BP grid/visualization remain
#     zero-based, while extraction uses absolute sourceStart + offset.
#   - FIX: Overlap_factor now directly means the fraction of the
#     shortest slice used as crossfade (0..0.45). v1.1 silently
#     multiplied the entered value by 0.45.
#   - FIX: optional overlap no longer claims duration preservation.
#     The exact expected output shortening is calculated and reported.
#   - FIX: removed the arbitrary 5-ms extraction threshold and 10-ms
#     average-slice safety rule. Renderability is checked from the
#     actual shortest BP slice against the sample period; accepted
#     slices are never silently dropped.
#   - FIX: safe normalization for all-zero output.
#   - PERFORMANCE: each stereo side is now assembled with one concatenate
#     after creating copies in sorted Object-list order, instead of repeatedly
#     rebuilding a growing chain slice-by-slice.
#   - VIZ: waveform copy is shifted to zero for correct overlay with
#     BP boundaries when the input time domain does not start at zero.
#   - Clarified Accelerando/Decelerando terminology: rendered order is
#     long->short / short->long respectively.
#
#   1.1 (2026):
#   - FIX (structural, output-preserving): v1.0's ordering was
#     right BY DOUBLE ACCIDENT -- the sort ran opposite to its own
#     comment, and the chain assembly PREPENDED every slice
#     (Praat's Concatenate orders by object-list creation order,
#     and the growing chain was always the newest object). Two
#     inversions canceled. v1.1 makes the assembly a true append
#     (fresh slice copies) and keeps the sort, so the audible
#     ordering is UNCHANGED while both halves of the code now do
#     what they say. Verified: Accelerando plays longest-first.
#   - FIX: stereo sources produced a 4-CHANNEL output (stereo
#     slices through Combine to stereo). Per the design statement
#     -- "both channels use the same source audio [in] different
#     orderings" -- the source is now mixed to mono for slicing;
#     the output is genuinely stereo.
#   - Overlap_factor was a dead knob (defined, clamped, never
#     read). It now does what its name promises: crossfaded
#     slice joins (fraction of the shortest slice), curing the
#     click at every joint between duration-sorted non-adjacent
#     material. Default 0 = the original butt-joins, unchanged.
#   - VIZ: title strip uses an explicit inner viewport (the
#     outer-only negative-offset form is the margin-compression
#     collision geometry).
#   1.0 (2026) -- initial release
# ============================================================

if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif
origSound = selected("Sound")
origName$ = selected$("Sound")

form BP Slice Remapper v2.0
    optionmenu Preset: 1
        option Custom
        option Original: 1 Block
        option Original: 2 Blocks
        option Original: 3 Blocks
        option Original: 4 Blocks
        option Temporal: BP Spiral
        option Temporal: Complementary Voices
        option Temporal: Temporal Mirrors
        option Temporal: Rotating Time
        option Temporal: Temporal Canon
        option Temporal: Structural Reunion
        option Temporal: Temporal Constellation
        option Temporal: Temporal Resonance
        option Temporal: Diverging Voices
        option Temporal: Hierarchical Time
        option Temporal: Fragmented Text
        option Temporal: Polyphonic Text
        option Temporal: Gestural Counterpoint
        option Temporal: Remembered Rhythm
        option Temporal: Meeting and Separation
        option Temporal: From One to Many
        option Temporal: Departure and Return
    optionmenu Mode: 1
        option Original BP Remapping
        option Modular Temporal Sequences
        option Temporal Transformations
        option Temporal Canon
        option Complementary Counterpoint
        option Temporal Constellations
        option Hierarchical BP
        option Morphological Temporal Counterpoint
        option Temporal Resonance
        option Temporal Evolution
    natural Number_of_voices 2
    natural Num_slices 13
    natural Number_of_blocks 1
    natural Number_of_cycles 1
    integer Interval_step 5
    integer Starting_degree 0
    optionmenu Direction: 1
        option Accelerando
        option Decelerando
    optionmenu Voice_relationship: 1
        option As the mode suggests
        option Contrary = complementary (inversion)
        option Parallel
        option Mirrors
        option Rotation
        option Canon
        option Independent sequences
    optionmenu Temporal_transformation: 1
        option None
        option Retrograde
        option Inversion
        option Retrograde inversion
        option Rotation
        option Transposition
        option Interval expansion
        option Interval contraction
        option Mutation
    optionmenu Formal_trajectory: 1
        option As the mode suggests
        option Stationary
        option Increasing Independence
        option Increasing Convergence
        option Convergence and Divergence
        option Departure and Return
        option From Order to Multiplicity
        option From Multiplicity to Order
        option Cyclic Transformation
        option Episodic Counterpoint
    optionmenu Realization: 1
        option As the mode suggests
        option Proportional slices
        option Natural gestures on an onset grid
        option Duration-matched gestures
    real Overlap_factor_(0-0.45) 0.0
    optionmenu Output: 1
        option Stereo mix
        option Separate voices
        option Multichannel (one group per voice)
        option Stereo mix and separate voices
        option Structure only (no sound)
    integer Random_seed 0
    boolean Open_advanced_settings 0
    boolean Normalize_output 1
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ============================================================
# SETTINGS
# ============================================================
maxVoices = 8
maxEvents = 20000
toleranceS = 0.010

@names
fMode = mode
fVoices = number_of_voices
fSlices = num_slices
fBlocks = number_of_blocks
fCycles = number_of_cycles
fStep = interval_step
fStart = starting_degree
fDirection = direction
fRelation = voice_relationship
fTransform = temporal_transformation
fTrajectory = formal_trajectory
fRealization = realization
fOverlap = overlap_factor
nNotes = 0
@standards: 0

if open_advanced_settings
    repeat
        beginPause: "Advanced 1/3: scale and syntax"
            comment: "Duration scale  r = R ^ (n / N);  R = 3 is the BP-inspired scale"
            positive: "Expansion_ratio", string$(expansion_ratio)
            optionmenu: "Block_direction", block_direction
                option: "All same"
                option: "Alternating (A D A D)"
                option: "Alternating (D A D A)"
            optionmenu: "Interval_pattern", interval_pattern
                option: "Scale (step 1)"
                option: "Modular (Interval_step)"
                option: "Alternating intervals (+a, -b)"
                option: "Expanding intervals"
                option: "Contracting intervals"
                option: "User intervals"
            word: "User_intervals", user_intervals$
            optionmenu: "Incomplete_steps", incomplete_steps
                option: "Visit the remaining cycles too"
                option: "Keep the short cycle (free syntax)"
                option: "Stop with an explanation"
            optionmenu: "Syntax", syntax
                option: "Strict permutation"
                option: "Free"
            real: "Repetition_probability", string$(repetition_probability)
            real: "Omission_probability", string$(omission_probability)
            real: "Transformation_amount", string$(transformation_amount)
            comment: "Memory: change from section to section, and return to the motif"
            real: "Section_mutation", string$(section_mutation)
            real: "Motif_recall", string$(motif_recall)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 1
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 2/3: counterpoint and sound"
            comment: "One value for each voice, separated by commas; 0 = automatic"
            word: "Voice_steps", voice_steps$
            word: "Voice_starts", voice_starts$
            word: "Voice_delays_s", voice_delays_s$
            comment: "Canon: delay as a share of a section. Parallel: degrees"
            real: "Canon_delay", string$(canon_delay)
            integer: "Voice_interval", string$(voice_interval)
            optionmenu: "Synchronization", synchronization
                option: "Reunion at every section"
                option: "Free course"
                option: "Common ending"
            optionmenu: "Boundaries", boundaries
                option: "As they fall"
                option: "Attraction"
                option: "Repulsion"
                option: "Attraction and repulsion in turn"
            optionmenu: "Source_blocks", source_blocks
                option: "Shared by the voices"
                option: "Rotated"
                option: "Complementary (from the end)"
                option: "Independent for each degree"
            optionmenu: "Joints", joints
                option: "Crossfade (shortens the sequence)"
                option: "Edge fades (onsets stay)"
            optionmenu: "Source_channels", source_channels
                option: "As the mode suggests"
                option: "Mono mix"
                option: "Keep the source channels"
                option: "One channel"
            natural: "Channel", string$(channel)
            real: "Stereo_width", string$(stereo_width)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 2
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 3/3: hierarchy, gestures, form"
            comment: "Macro: ratio of the source sections (1 = equal blocks), and their order"
            positive: "Macro_ratio", string$(macro_ratio)
            integer: "Macro_step", string$(macro_step)
            comment: "Micro: parts of the longest slices (1 = off)"
            natural: "Micro_divisions", string$(micro_divisions)
            positive: "Micro_ratio", string$(micro_ratio)
            real: "Micro_share", string$(micro_share)
            comment: "Natural gestures"
            optionmenu: "Assignment", assignment
                option: "Chronological"
                option: "Natural duration"
                option: "Energy (long = strong)"
                option: "Stability (long = stable)"
                option: "Affinity with voice 1"
                option: "Contrast with voice 1"
                option: "One of the four best durations"
            optionmenu: "Gesture_overlap", gesture_overlap
                option: "Allowed"
                option: "Avoided where possible"
                option: "Delay the next onset"
            positive: "Grid_duration_factor", string$(grid_duration_factor)
            positive: "Minimum_gesture_ms", string$(minimum_gesture_ms)
            positive: "Gesture_dip_dB", string$(gesture_dip_dB)
            real: "Gesture_threshold_dB", string$(gesture_threshold_dB)
            real: "Gesture_edge_ms", string$(gesture_edge_ms)
            comment: "Form and tables"
            natural: "Form_cycles", string$(form_cycles)
            boolean: "Keep_tables", keep_tables
        clicked = endPause: "Cancel", "Standards", "Compose", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 3
        endif
    until clicked <> 2
endif

# ============================================================
# RUN
# ============================================================
@checkSettings
timer = stopwatch
@buildSource
if usesGestures
    @findGestures
endif
timeAnalysis = stopwatch
if original
    @composeOriginal
else
    @compose
endif
@measure
timeCompose = stopwatch
nResult = 0
if output < 5
    @render
endif
timeRender = stopwatch
if keep_tables
    @makeTables
endif
@report
if draw_visualization
    @drawComposition
endif
if nResult > 0
    removeObject: sourceCopy
    selectObject: result[1]
    for i from 2 to nResult
        plusObject: result[i]
    endfor
    if play_result
        # with separate voices only, this plays them one after another
        selectObject: result[1]
        Play
        for i from 2 to nResult
            plusObject: result[i]
        endfor
    endif
else
    removeObject: sourceCopy
    selectObject: origSound
endif
random_initializeSafelyAndUnpredictably()

# ============================================================
# NAMES, STANDARDS, PRESETS
# ============================================================
procedure names
    presetName$[1] = "Custom"
    presetName$[2] = "Original, 1 block"
    presetName$[3] = "Original, 2 blocks"
    presetName$[4] = "Original, 3 blocks"
    presetName$[5] = "Original, 4 blocks"
    presetName$[6] = "BP Spiral"
    presetName$[7] = "Complementary Voices"
    presetName$[8] = "Temporal Mirrors"
    presetName$[9] = "Rotating Time"
    presetName$[10] = "Temporal Canon"
    presetName$[11] = "Structural Reunion"
    presetName$[12] = "Temporal Constellation"
    presetName$[13] = "Temporal Resonance"
    presetName$[14] = "Diverging Voices"
    presetName$[15] = "Hierarchical Time"
    presetName$[16] = "Fragmented Text"
    presetName$[17] = "Polyphonic Text"
    presetName$[18] = "Gestural Counterpoint"
    presetName$[19] = "Remembered Rhythm"
    presetName$[20] = "Meeting and Separation"
    presetName$[21] = "From One to Many"
    presetName$[22] = "Departure and Return"
    modeName$[1] = "Original BP Remapping"
    modeName$[2] = "Modular Temporal Sequences"
    modeName$[3] = "Temporal Transformations"
    modeName$[4] = "Temporal Canon"
    modeName$[5] = "Complementary Counterpoint"
    modeName$[6] = "Temporal Constellations"
    modeName$[7] = "Hierarchical BP"
    modeName$[8] = "Morphological Temporal Counterpoint"
    modeName$[9] = "Temporal Resonance"
    modeName$[10] = "Temporal Evolution"
    relName$[2] = "contrary = complementary"
    relName$[3] = "parallel"
    relName$[4] = "mirrors"
    relName$[5] = "rotation"
    relName$[6] = "canon"
    relName$[7] = "independent"
    trfName$[1] = "none"
    trfName$[2] = "retrograde"
    trfName$[3] = "inversion"
    trfName$[4] = "retrograde inversion"
    trfName$[5] = "rotation"
    trfName$[6] = "transposition"
    trfName$[7] = "interval expansion"
    trfName$[8] = "interval contraction"
    trfName$[9] = "mutation"
    trajName$[2] = "Stationary"
    trajName$[3] = "Increasing Independence"
    trajName$[4] = "Increasing Convergence"
    trajName$[5] = "Convergence and Divergence"
    trajName$[6] = "Departure and Return"
    trajName$[7] = "From Order to Multiplicity"
    trajName$[8] = "From Multiplicity to Order"
    trajName$[9] = "Cyclic Transformation"
    trajName$[10] = "Episodic Counterpoint"
    realName$[2] = "proportional slices"
    realName$[3] = "natural gestures on an onset grid"
    realName$[4] = "duration-matched gestures"
    patName$[1] = "scale"
    patName$[2] = "modular"
    patName$[3] = "alternating intervals"
    patName$[4] = "expanding intervals"
    patName$[5] = "contracting intervals"
    patName$[6] = "user intervals"
    syncName$[1] = "reunion at every section"
    syncName$[2] = "free course"
    syncName$[3] = "common ending"
    boundName$[1] = "as they fall"
    boundName$[2] = "attraction"
    boundName$[3] = "repulsion"
    boundName$[4] = "attraction and repulsion in turn"
    blockName$[1] = "shared"
    blockName$[2] = "rotated"
    blockName$[3] = "complementary"
    blockName$[4] = "independent for each degree"
    asgName$[1] = "chronological"
    asgName$[2] = "natural duration"
    asgName$[3] = "energy"
    asgName$[4] = "stability"
    asgName$[5] = "affinity with voice 1"
    asgName$[6] = "contrast with voice 1"
    asgName$[7] = "one of the four best durations"
    ovName$[1] = "allowed"
    ovName$[2] = "avoided where possible"
    ovName$[3] = "next onset delayed"
endproc

# .page 0 = everything; 1 to 3 = the fields of one dialog, which return to
# the values of the chosen preset and mode. Nothing else is touched.
procedure standards: .page
    if .page = 0
        mode = fMode
        number_of_voices = fVoices
        num_slices = fSlices
        number_of_blocks = fBlocks
        number_of_cycles = fCycles
        interval_step = fStep
        starting_degree = fStart
        direction = fDirection
        voice_relationship = fRelation
        temporal_transformation = fTransform
        formal_trajectory = fTrajectory
        realization = fRealization
        overlap_factor = fOverlap
    endif
    p0 = if .page = 0 then 1 else 0 fi
    p1 = if .page = 0 or .page = 1 then 1 else 0 fi
    p2 = if .page = 0 or .page = 2 then 1 else 0 fi
    p3 = if .page = 0 or .page = 3 then 1 else 0 fi
    if p1
        expansion_ratio = 3
        block_direction = 1
        interval_pattern = 2
        user_intervals$ = "3,-1,4"
        incomplete_steps = 1
        syntax = 1
        repetition_probability = 0
        omission_probability = 0
        transformation_amount = 2
        section_mutation = 0
        motif_recall = 0
    endif
    if p2
        voice_steps$ = "0"
        voice_starts$ = "0"
        voice_delays_s$ = "0"
        canon_delay = 0.25
        voice_interval = 4
        synchronization = 1
        boundaries = 1
        source_blocks = 1
        joints = 1
        source_channels = 1
        channel = 1
        stereo_width = 0.8
    endif
    if p3
        macro_ratio = 1
        macro_step = 1
        micro_divisions = 1
        micro_ratio = 3
        micro_share = 0.25
        assignment = 1
        gesture_overlap = 1
        grid_duration_factor = 1
        minimum_gesture_ms = 80
        gesture_dip_dB = 4
        gesture_threshold_dB = -35
        gesture_edge_ms = 3
        form_cycles = 2
        keep_tables = 0
    endif
    @applyPreset
    @modeDefaults
endproc

# What the mode decides where the composer has left it open
procedure modeDefaults
    original = if mode = 1 then 1 else 0 fi
    if p1 and mode = 3 and preset = 1 and temporal_transformation = 1
        interval_pattern = 2
    endif
    if p2 and preset = 1
        if mode > 1 and overlap_factor = 0
            # a strict sequence of cuts needs smooth joints
            joints = 2
        endif
        if mode = 9
            boundaries = 2
        endif
        if mode = 6
            source_blocks = 2
        endif
    endif
    if p3 and preset = 1 and mode = 7
        macro_ratio = 2
        micro_divisions = 5
    endif
endproc

procedure layout: .mode, .voices, .n, .blocks, .cycles, .step, .rel, .traj, .real
    if p0
        mode = .mode
        number_of_voices = .voices
        num_slices = .n
        number_of_blocks = .blocks
        number_of_cycles = .cycles
        interval_step = .step
        starting_degree = 0
        voice_relationship = .rel
        temporal_transformation = 1
        formal_trajectory = .traj
        realization = .real
        overlap_factor = 0.05
    endif
    if p2
        joints = 2
    endif
endproc

# Presets leave alone: output form, normalization, seed, tables, drawing
# and playback.
procedure applyPreset
    if preset >= 2 and preset <= 5
        if p0
            mode = 1
            number_of_blocks = preset - 1
        endif
    elsif preset = 6
        # BP Spiral: one voice, every degree reached by steps of 5
        @layout: 2, 1, 13, 3, 1, 5, 3, 2, 2
    elsif preset = 7
        # Complementary Voices: d[n] * d[N-1-n] is the same at every event
        @layout: 5, 2, 13, 3, 1, 5, 2, 2, 2
    elsif preset = 8
        # Temporal Mirrors: original, retrograde, inversion, both
        @layout: 3, 4, 13, 2, 1, 4, 4, 2, 2
        if p2
            source_blocks = 2
        endif
    elsif preset = 9
        # Rotating Time: the same circle of degrees, entered elsewhere
        @layout: 3, 3, 13, 3, 1, 3, 5, 2, 2
    elsif preset = 10
        # Temporal Canon: real onset delays, the same slices
        @layout: 4, 3, 13, 2, 1, 5, 6, 2, 2
        if p2
            canon_delay = 0.3
        endif
    elsif preset = 11
        # Structural Reunion: four orders that meet at every section
        @layout: 6, 4, 13, 4, 1, 5, 7, 2, 2
    elsif preset = 12
        # Temporal Constellation: five orders that do not wait
        @layout: 6, 5, 13, 3, 1, 2, 7, 2, 2
        if p2
            source_blocks = 4
            synchronization = 2
            voice_delays_s$ = "0,0.37,0.81,1.3,1.97"
        endif
    elsif preset = 13
        # Temporal Resonance: orders chosen for near boundaries
        @layout: 9, 4, 13, 3, 1, 5, 7, 2, 2
        if p2
            boundaries = 2
            source_blocks = 2
        endif
    elsif preset = 14
        # Diverging Voices: the same material, boundaries kept apart
        @layout: 9, 4, 13, 3, 1, 5, 7, 2, 2
        if p2
            boundaries = 3
            source_blocks = 2
        endif
    elsif preset = 15
        # Hierarchical Time: 4 proportional sections, 13 degrees, 5 parts
        @layout: 7, 3, 13, 4, 1, 5, 7, 2, 2
        if p3
            macro_ratio = 2
            macro_step = 3
            micro_divisions = 5
            micro_share = 0.3
        endif
    elsif preset = 16
        # Fragmented Text: fine slices, two related voices
        @layout: 3, 2, 13, 8, 1, 6, 5, 2, 2
        if p2
            source_blocks = 2
        endif
    elsif preset = 17
        # Polyphonic Text: three readings in order, on different grids
        @layout: 8, 3, 9, 4, 1, 4, 7, 2, 3
        if p3
            assignment = 1
            gesture_overlap = 2
            grid_duration_factor = 1.3
        endif
    elsif preset = 18
        # Gestural Counterpoint: contrasting gestures, contrary grids
        @layout: 8, 2, 11, 3, 1, 4, 2, 2, 3
        if p3
            assignment = 6
        endif
    elsif preset = 19
        # Remembered Rhythm: the motif drifts and comes back
        @layout: 10, 2, 9, 6, 1, 4, 5, 2, 2
        if p1
            section_mutation = 0.35
            motif_recall = 0.35
        endif
        if p2
            source_blocks = 2
        endif
    elsif preset = 20
        # Meeting and Separation
        @layout: 10, 3, 11, 7, 1, 4, 7, 5, 2
        if p2
            source_blocks = 2
        endif
    elsif preset = 21
        # From One to Many
        @layout: 10, 4, 11, 6, 1, 3, 7, 7, 2
        if p2
            source_blocks = 2
        endif
    elsif preset = 22
        # Departure and Return: the motif itself is transformed
        @layout: 10, 2, 13, 7, 1, 5, 2, 6, 2
        if p2
            source_blocks = 2
        endif
    endif
endproc

procedure note: .s$
    nNotes = nNotes + 1
    note$[nNotes] = .s$
endproc

procedure limit: .name$, .x, .lo, .hi
    .v = min(.hi, max(.lo, .x))
    if .v <> .x
        @note: .name$ + " was outside its range and was set to " + string$(.v) + "."
    endif
endproc

procedure gcd: .a, .b
    .a = abs(.a)
    .b = abs(.b)
    while .b > 0
        .c = .a mod .b
        .a = .b
        .b = .c
    endwhile
endproc

# "a,b,c" -> .v# with .n values; commas or spaces
procedure numbers: .s$, .what$
    .w$# = splitByWhitespace$#(replace$(.s$, ",", " ", 0))
    .n = size(.w$#)
    .v# = zero#(max(1, .n))
    for .i to .n
        .x = number(.w$#[.i])
        if .x = undefined
            exitScript: .what$ + ": """ + .w$#[.i] + """ is not a number."
        endif
        .v#[.i] = .x
    endfor
endproc

procedure checkSettings
    @limit: "Num_slices", num_slices, 2, 64
    nDeg = limit.v
    @limit: "Number_of_blocks", number_of_blocks, 1, 32
    nBlk = limit.v
    @limit: "Number_of_cycles", number_of_cycles, 1, 32
    nCyc = limit.v
    @limit: "Number_of_voices", number_of_voices, 1, maxVoices
    nVoi = limit.v
    @limit: "Overlap_factor", overlap_factor, 0, 0.45
    overlap_factor = limit.v
    if expansion_ratio <= 1
        exitScript: "The expansion ratio must be greater than 1."
    endif
    @limit: "Repetition_probability", repetition_probability, 0, 0.9
    repetition_probability = limit.v
    @limit: "Omission_probability", omission_probability, 0, 0.9
    omission_probability = limit.v
    @limit: "Section_mutation", section_mutation, 0, 1
    section_mutation = limit.v
    @limit: "Motif_recall", motif_recall, 0, 1
    motif_recall = limit.v
    @limit: "Canon_delay", canon_delay, 0, 10
    canon_delay = limit.v
    @limit: "Stereo_width", stereo_width, 0, 1
    stereo_width = limit.v
    @limit: "Micro_share", micro_share, 0, 1
    micro_share = limit.v
    @limit: "Micro_divisions", micro_divisions, 1, 32
    micro_divisions = limit.v
    if macro_ratio < 1
        exitScript: "The macro ratio must be 1 (equal blocks) or greater."
    endif
    @limit: "Gesture_edge_ms", gesture_edge_ms, 0, 50
    gesture_edge_ms = limit.v
    if random_seed < 0
        exitScript: "Random_seed must be 0 or a positive integer."
    endif
    usedSeed = random_seed
    if random_seed = 0
        usedSeed = randomInteger(1, 999999)
    endif
    random_initializeWithSeedUnsafelyButPredictably(usedSeed)

    relation = voice_relationship
    if relation = 1
        .byMode# = {7, 3, 4, 6, 2, 7, 7, 7, 7, 7}
        relation = .byMode#[mode]
    endif
    trajectory = formal_trajectory
    if trajectory = 1
        trajectory = if mode = 10 then 5 else 2 fi
    endif
    material = realization
    if material = 1
        material = if mode = 8 then 3 else 2 fi
    endif
    usesGestures = if material > 2 and original = 0 then 1 else 0 fi
    if material = 4
        assignment = 2
    endif
    chPolicy = source_channels
    if chPolicy = 1
        # the original remapping always worked on a mono mix
        chPolicy = if original then 2 else 3 fi
    endif
    strict = if syntax = 1 then 1 else 0 fi
    nGes = 0
    gL# = zero#(1)
    gA# = zero#(1)
    nMicroDeg = 0
    nRecall = 0

    if original
        nVoi = 2
        nCyc = 1
        strict = 1
        joints = 1
        material = 2
        stereo_width = 1
        macro_ratio = 1
        micro_divisions = 1
        chPolicy = if chPolicy = 3 then 2 else chPolicy fi
        if number_of_voices <> 2 or number_of_cycles > 1 or voice_relationship > 1 or temporal_transformation > 1 or formal_trajectory > 1 or realization > 2
            @note: "Original BP Remapping uses two opposite voices, one cycle and no transformation, trajectory or gestures."
        endif
    endif
    if strict = 0 and repetition_probability = 0 and omission_probability = 0 and interval_pattern <> 6
        @note: "Free syntax without repetition, omission or user intervals gives the same sequences as strict permutation."
    endif
    if strict and (repetition_probability > 0 or omission_probability > 0) and original = 0
        @note: "Strict permutation does not use repetition and omission."
    endif
    nSec = nCyc * nBlk
    if trajectory > 2 and nSec < 3
        @note: "The trajectory has only " + string$(nSec) + " section(s) to develop in. Use more blocks or cycles."
    endif
    if relation = 6 and canon_delay = 0
        canon_delay = 0.25
        @note: "A canon needs a delay: 0.25 of a section was used."
    endif
    if relation = 6 and synchronization = 3
        synchronization = 1
        @note: "A common ending would remove the canon; the delay was kept."
    endif
    if macro_ratio > 1 and source_blocks > 1 and usesGestures = 0
        source_blocks = 1
        @note: "Proportional sections have different durations: the voices share the source blocks, so that they can meet."
    endif
endproc

# ============================================================
# LAYER 1: THE TEMPORAL SCALE AND THE SOURCE GRID
# ============================================================
# Integer borders of a scale of .k degrees inside .len samples from
# .from. Border j = round (len * partial sum / sum): every border is at most
# half a sample from its exact place, and the parts always sum to .len.
procedure divide: .from, .len, .r#
    .k = size(.r#)
    .b# = zero#(.k + 1)
    .sum = sum(.r#)
    .c = 0
    for .j to .k
        .b#[.j] = .from + round(.len * .c / .sum)
        .c = .c + .r#[.j]
    endfor
    .b#[.k + 1] = .from + .len
endproc

procedure geometric: .k, .ratio
    .r# = zero#(.k)
    for .j to .k
        .r#[.j] = .ratio ^ ((.j - 1) / .k)
    endfor
endproc

# Order the degrees of a scale by modular steps, complete in any case
procedure stepOrder: .k, .step
    .o# = zero#(.k)
    .seen# = zero#(.k)
    .d = 0
    for .j to .k
        while .seen#[.d + 1]
            .d = (.d + 1) mod .k
        endwhile
        .o#[.j] = .d
        .seen#[.d + 1] = 1
        .d = (.d + .step) mod .k
    endfor
endproc

procedure buildSource
    selectObject: origSound
    sourceStart = Get start time
    totalDur = Get total duration
    sampleRate = Get sampling frequency
    nSamples = Get number of samples
    sourceChannels = Get number of channels
    sourcePeak = Get absolute extremum: 0, 0, "None"
    if chPolicy = 2 and sourceChannels > 1
        sourceCopy = Convert to mono
        if sourcePeak > 0
            .p = Get absolute extremum: 0, 0, "None"
            if .p < 0.001 * sourcePeak
                @note: "The channels cancel each other in the mono mix. Keep the source channels, or choose one."
            endif
        endif
    elsif chPolicy = 4
        if channel > sourceChannels
            @note: "The source has no channel " + string$(channel) + ": channel 1 was used."
            channel = 1
        endif
        sourceCopy = Extract one channel: channel
    else
        sourceCopy = Copy: "bp_source"
    endif
    nch = Get number of channels
    Shift times to: "start time", 0

    @geometric: nDeg, expansion_ratio
    ratio# = geometric.r#
    ratioSum = 0
    for .n to nDeg
        ratioSum = ratioSum + ratio#[.n]
    endfor

    # Macro level: source sections. Exact positions are kept as real
    # numbers; whole samples are taken from them at the end.
    blockT0# = zero#(nBlk)
    blockT# = zero#(nBlk)
    @geometric: nBlk, if macro_ratio > 1 then macro_ratio else 2 fi
    .m# = geometric.r#
    .msum = sum(.m#)
    .t = 0
    for .b to nBlk
        if macro_ratio > 1
            blockT0#[.b] = .t
            blockT#[.b] = totalDur * .m#[.b] / .msum
            .t = .t + blockT#[.b]
        else
            blockT#[.b] = totalDur / nBlk
            blockT0#[.b] = (.b - 1) * blockT#[.b]
        endif
    endfor
    @stepOrder: nBlk, macro_step
    blockOrder# = stepOrder.o# + 1

    # Meso level: N slices in every section
    nSli = nBlk * nDeg
    sT0# = zero#(nSli)
    sT# = zero#(nSli)
    sA# = zero#(nSli)
    sL# = zero#(nSli)
    sBlk# = zero#(nSli)
    sDeg# = zero#(nSli)
    sliceOf## = zero##(nBlk, nDeg)
    .g = 0
    for .b to nBlk
        .up = if block_direction = 1 then direction = 1 else if block_direction = 2 then .b mod 2 = 1 else .b mod 2 = 0 fi fi
        .cum = blockT0#[.b]
        for .n to nDeg
            .d = if .up then .n else nDeg + 1 - .n fi
            .g = .g + 1
            sT0#[.g] = .cum
            sT#[.g] = blockT#[.b] * ratio#[.d] / ratioSum
            sBlk#[.g] = .b
            sDeg#[.g] = .d - 1
            sliceOf##[.b, .d] = .g
            .cum = .cum + sT#[.g]
        endfor
        sT#[.g] = blockT0#[.b] + blockT#[.b] - sT0#[.g]
    endfor
    for .g to nSli
        sA#[.g] = round(sT0#[.g] * sampleRate)
    endfor
    for .g to nSli
        .next = if .g < nSli then sA#[.g + 1] else nSamples fi
        sL#[.g] = .next - sA#[.g]
        if sL#[.g] < 2 and usesGestures = 0
            removeObject: sourceCopy
            exitScript: "Sound too short for this grid at the current sampling rate." + newline$ + "Shortest slice would be " + fixed$(sT#[.g] * 1000, 4) + " ms; the minimum is two samples."
        endif
    endfor

    # Micro level: how many of the longest degrees are subdivided
    nMicroDeg = 0
    if micro_divisions > 1 and usesGestures = 0
        nMicroDeg = round(micro_share * nDeg)
        @geometric: micro_divisions, max(1.0001, micro_ratio)
        microR# = geometric.r#
        for .g to nSli
            if sDeg#[.g] >= nDeg - nMicroDeg and nMicroDeg > 0
                if sL#[.g] / sum(microR#) < 2
                    nMicroDeg = 0
                    @note: "The slices are too short for " + string$(micro_divisions) + " micro divisions: the micro level was left out."
                endif
            endif
        endfor
    endif
endproc

# ============================================================
# NATURAL GESTURES
# Sounding stretches, divided at the dips of the energy contour. This is
# acoustic segmentation; it does not know syllables or words.
# ============================================================
procedure findGestures
    selectObject: origSound
    .step = 0.005
    .win = 0.025
    .nF = floor(totalDur / .step)
    .lev# = zero#(max(1, .nF))
    .cen# = zero#(max(1, .nF))
    if .nF < 10 or sourcePeak < 0.00001
        nGes = 0
    else
        # power of all channels together, in blocks of 20 s
        .per = round(20 / .step)
        .top = min(8000, sampleRate / 2)
        for .b to ceiling(.nF / .per)
            .f0 = (.b - 1) * .per
            .f1 = min(.nF, .b * .per)
            for .c to sourceChannels
                selectObject: origSound
                .one = Extract one channel: .c
                .part = Extract part: sourceStart + .f0 * .step - 0.1, sourceStart + .f1 * .step + 0.1, "rectangular", 1, "yes"
                .spec = noprogress To Spectrogram: .win, .top, .step, 50, "Gaussian"
                .mat = To Matrix
                .v## = Get all values
                if .c = 1
                    .p## = .v##
                    .rows = Get number of rows
                    .cols = Get number of columns
                    .x1 = Get x of column: 1
                    .dx = Get column distance
                    .y1 = Get y of row: 1
                    .dy = Get row distance
                else
                    .p## = .p## + .v##
                endif
                removeObject: .one, .part, .spec, .mat
            endfor
            .e# = mul#(zero#(.rows) + 1, .p##)
            .m# = mul#(linear#(.y1, .y1 + (.rows - 1) * .dy, .rows), .p##)
            for .f from .f0 + 1 to .f1
                .c = min(.cols, max(1, round((sourceStart + (.f - 0.5) * .step - .x1) / .dx + 1e-6) + 1))
                .lev#[.f] = 10 * log10(.e#[.c] + 1e-30)
                .cen#[.f] = if .e#[.c] > 0 then log2(max(50, .m#[.c] / .e#[.c])) else log2(50) fi
            endfor
        endfor
        # smooth over 25 ms
        .c# = zero#(.nF + 1)
        for .f to .nF
            .c#[.f + 1] = .c#[.f] + .lev#[.f]
        endfor
        .s# = zero#(.nF)
        for .f to .nF
            .a = max(1, .f - 2)
            .z = min(.nF, .f + 2)
            .s#[.f] = (.c#[.z + 1] - .c#[.a]) / (.z - .a + 1)
        endfor
        .floor = max(.s#) + gesture_threshold_dB
        .minF = max(2, round(minimum_gesture_ms / 1000 / .step))

        # Walk through the contour. A border is set at the lowest point
        # since the last peak as soon as the level has risen again by the
        # dip, if both parts are long enough.
        nGes = 0
        gA# = zero#(ceiling(.nF / .minF) + 1)
        gL# = gA#
        .in = 0
        for .f to .nF + 1
            .on = 0
            if .f <= .nF
                .on = if .s#[.f] > .floor then 1 else 0 fi
            endif
            if .on and .in = 0
                .in = 1
                .from = .f
                .peak = .s#[.f]
                .low = .s#[.f]
                .at = .f
            elsif .on
                .x = .s#[.f]
                if .x < .low
                    .low = .x
                    .at = .f
                endif
                if .x > .peak and .peak - .low < gesture_dip_dB
                    .peak = .x
                    .low = .x
                    .at = .f
                elsif .x - .low >= gesture_dip_dB and .peak - .low >= gesture_dip_dB
                    if .at - .from >= .minF
                        @addGesture: .from, .at, .step
                        .from = .at
                    endif
                    .peak = .x
                    .low = .x
                    .at = .f
                endif
            elsif .in
                .in = 0
                if .f - .from >= .minF
                    @addGesture: .from, .f, .step
                endif
            endif
        endfor
    endif
    if nGes < 2
        removeObject: sourceCopy
        exitScript: "Fewer than two gestures were found. Use proportional slices, or lower Gesture_dip_dB, Gesture_threshold_dB or Minimum_gesture_ms."
    endif

    # Descriptors of every gesture: level, centroid, stability, duration;
    # then z-scores for the comparison of gestures
    gD## = zero##(nGes, 4)
    for .g to nGes
        .a = max(1, round(gA#[.g] / sampleRate / .step) + 1)
        .z = min(.nF, max(.a, round((gA#[.g] + gL#[.g]) / sampleRate / .step)))
        .n = .z - .a + 1
        .p = 0
        .m = 0
        .q = 0
        for .f from .a to .z
            .p = .p + 10 ^ (.lev#[.f] / 10) / .n
            .m = .m + .cen#[.f] / .n
            .q = .q + .cen#[.f] ^ 2 / .n
        endfor
        gD##[.g, 1] = 10 * log10(.p + 1e-30)
        gD##[.g, 2] = .m
        # stable = small spread of the centroid, in octaves
        gD##[.g, 3] = -sqrt(max(0, .q - .m ^ 2))
        gD##[.g, 4] = log2(gL#[.g])
    endfor
    gZ## = zero##(nGes, 4)
    gRank## = zero##(nGes, 4)
    for .k to 4
        .m = 0
        .q = 0
        for .g to nGes
            .m = .m + gD##[.g, .k] / nGes
            .q = .q + gD##[.g, .k] ^ 2 / nGes
        endfor
        .sd = sqrt(max(1e-12, .q - .m ^ 2))
        for .g to nGes
            gZ##[.g, .k] = (gD##[.g, .k] - .m) / .sd
            .r = 0
            for .h to nGes
                .r = .r + if gD##[.h, .k] < gD##[.g, .k] then 1 else 0 fi
            endfor
            # 0 = lowest, 1 = highest
            gRank##[.g, .k] = .r / (nGes - 1)
        endfor
    endfor
endproc

procedure addGesture: .f1, .f2, .step
    nGes = nGes + 1
    .a = round((.f1 - 1) * .step * sampleRate)
    gA#[nGes] = .a
    gL#[nGes] = min(nSamples, round((.f2 - 1) * .step * sampleRate)) - .a
endproc

# Choose a gesture for degree .d of voice .v at place .k of section .s.
# .ioi = samples until the next onset. In strict syntax only the gestures
# that this voice has used least are candidates: all of them appear before
# any one returns.
procedure chooseGesture: .v, .s, .k, .d, .ioi
    .least = 1e9
    for .g to nGes
        .least = min(.least, gUse##[.v, .g])
    endfor
    .id = 0
    .best = 1e18
    .short = 0
    if gesture_overlap = 2 and assignment > 1
        for .g to nGes
            if gL#[.g] <= .ioi and (strict = 0 or gUse##[.v, .g] = .least)
                .short = 1
            endif
        endfor
    endif
    if assignment = 1
        # in source order; the voices begin in different places
        gPos#[.v] = gPos#[.v] + 1
        .id = ((gPos#[.v] - 1 + round((.v - 1) * nGes / nVoi)) mod nGes) + 1
        if gesture_overlap = 2
            # look a little ahead for one that fits
            .j = 0
            .found = 0
            while .found = 0 and .j < 3
                .x = ((.id - 1 + .j) mod nGes) + 1
                if gL#[.x] <= .ioi
                    .found = 1
                    .id = .x
                    gPos#[.v] = gPos#[.v] + .j
                endif
                .j = .j + 1
            endwhile
        endif
    else
        .want = .d / (nDeg - 1)
        .ref = 0
        if (assignment = 5 or assignment = 6) and .v > 1
            # the gesture of voice 1 on the same degree, or on the
            # complementary one, in this section
            .ref = firstGes#[if assignment = 5 then .d + 1 else nDeg - .d fi]
        endif
        .n4 = 0
        for .g to nGes
            if (strict = 0 or gUse##[.v, .g] = .least) and (.short = 0 or gL#[.g] <= .ioi)
                if assignment = 2 or assignment = 7
                    .c = abs(ln(gL#[.g] / .ioi))
                elsif assignment = 3
                    .c = abs(gRank##[.g, 1] - .want)
                elsif assignment = 4
                    .c = abs(gRank##[.g, 3] - .want)
                elsif .ref > 0
                    .c = 0
                    for .q to 3
                        .c = .c + (gZ##[.g, .q] - gZ##[.ref, .q]) ^ 2
                    endfor
                    if assignment = 6
                        .c = -.c
                    elsif .g = .ref
                        # related, but not the same gesture again
                        .c = 1000
                    endif
                else
                    .c = .g + 1000 * gUse##[.v, .g]
                endif
                if assignment = 7
                    # keep the four best
                    .n4 = min(4, .n4 + 1)
                    .j = .n4
                    .put = 1
                    if .n4 = 4 and .g > 4
                        .put = if .c < .c4[4] then 1 else 0 fi
                    endif
                    if .put
                        .c4[.j] = .c
                        .g4[.j] = .g
                        for .q from 2 to .n4
                            .r = .n4 + 2 - .q
                            .r1 = .r - 1
                            if .c4[.r] < .c4[.r1]
                                .x = .c4[.r]
                                .c4[.r] = .c4[.r1]
                                .c4[.r1] = .x
                                .x = .g4[.r]
                                .g4[.r] = .g4[.r1]
                                .g4[.r1] = .x
                            endif
                        endfor
                    endif
                elsif .c < .best
                    .best = .c
                    .id = .g
                endif
            endif
        endfor
        if assignment = 7
            .id = .g4[randomInteger(1, .n4)]
        endif
    endif
    gUse##[.v, .id] = gUse##[.v, .id] + 1
    if .v = 1
        firstGes#[.d + 1] = .id
    endif
endproc

# ============================================================
# LAYER 2: SYNTAX - sequences of degrees 0 ... N-1
# ============================================================

# The first sequence of a voice by the chosen pattern
procedure pattern: .start, .step
    .q# = zero#(nDeg)
    .n = nDeg
    .start = .start - nDeg * floor(.start / nDeg)
    .kind = interval_pattern
    if .kind = 1
        .step = if direction = 1 then -1 else 1 fi
        if .start = 0 and direction = 1
            # long to short: begin with the longest
            .start = nDeg - 1
        endif
    elsif .kind = 2 and direction = 2
        .step = -.step
    endif
    if .kind <= 2
        .step = .step - nDeg * floor(.step / nDeg)
        @gcd: .step, nDeg
        .cycle = nDeg / gcd.a
        if .step = 0
            .cycle = 1
        endif
        if .cycle < nDeg
            if incomplete_steps = 3
                removeObject: sourceCopy
                exitScript: "Step " + string$(.step) + " reaches only " + string$(.cycle) + " of " + string$(nDeg) + " degrees: their greatest common divisor is " + string$(gcd.a) + ", and it has to be 1."
            endif
            shortCycles = shortCycles + 1
            shortLength = .cycle
        endif
        if .cycle < nDeg and incomplete_steps = 2
            .n = .cycle
            .q# = zero#(.n)
            for .k to .n
                .q#[.k] = (.start + (.k - 1) * .step) mod nDeg
            endfor
        else
            # after a closed cycle go on from the next degree not yet used
            .seen# = zero#(nDeg)
            .d = .start
            for .k to nDeg
                while .seen#[.d + 1]
                    .d = (.d + 1) mod nDeg
                endwhile
                .q#[.k] = .d
                .seen#[.d + 1] = 1
                .d = (.d + .step) mod nDeg
            endfor
        endif
    elsif .kind = 3
        # from the short to the long half and back: 0, h, 1, h + 1 ...
        for .k to nDeg
            .d = if .k mod 2 = 1 then (.k - 1) / 2 else ceiling(nDeg / 2) + .k / 2 - 1 fi
            .q#[.k] = (.d + .start) mod nDeg
        endfor
    elsif .kind = 4 or .kind = 5
        # from the middle outwards: +1, -2, +3, -4 ...; 5 is the reverse
        .mid = floor((nDeg - 1) / 2)
        for .k to nDeg
            .d = .mid + if .k mod 2 = 0 then .k / 2 else -(.k - 1) / 2 fi
            .q#[if .kind = 4 then .k else nDeg + 1 - .k fi] = (.d + .start) mod nDeg
        endfor
    else
        @numbers: user_intervals$, "User_intervals"
        .iv# = numbers.v#
        .m = max(1, numbers.n)
        .seen# = zero#(nDeg)
        .d = .start
        for .k to nDeg
            if strict
                # a degree already used: take the next free one above it
                while .seen#[.d + 1]
                    .d = (.d + 1) mod nDeg
                    nMoved = nMoved + 1
                endwhile
            endif
            .q#[.k] = .d
            .seen#[.d + 1] = 1
            .d = .d + round(.iv#[((.k - 1) mod .m) + 1])
            .d = .d - nDeg * floor(.d / nDeg)
        endfor
    endif
endproc

# One transformation of .q#. .kind as in the form, .amount as its size.
procedure transform: .q#, .kind, .amount
    .n = size(.q#)
    .y# = .q#
    if .kind = 2 or .kind = 4
        for .k to .n
            .y#[.k] = .q#[.n + 1 - .k]
        endfor
    endif
    if .kind = 3 or .kind = 4
        .y# = (nDeg - 1) - .y#
    elsif .kind = 5
        .a = round(.amount)
        for .k to .n
            .j = .k - 1 + .a
            .y#[.k] = .q#[.j - .n * floor(.j / .n) + 1]
        endfor
    elsif .kind = 6
        for .k to .n
            .j = .q#[.k] + round(.amount)
            .y#[.k] = .j - nDeg * floor(.j / nDeg)
        endfor
    elsif .kind = 7 or .kind = 8
        # intervals from the first degree, multiplied or divided; degrees
        # wrap. Collisions go to the next free degree in strict syntax.
        .f = if .kind = 7 then max(1, .amount) else 1 / max(1, .amount) fi
        .seen# = zero#(nDeg)
        for .k to .n
            .j = round(.q#[1] + .f * (.q#[.k] - .q#[1]))
            .j = .j - nDeg * floor(.j / nDeg)
            if strict
                while .seen#[.j + 1]
                    .j = (.j + 1) mod nDeg
                    nMoved = nMoved + 1
                endwhile
            endif
            .seen#[.j + 1] = 1
            .y#[.k] = .j
        endfor
    elsif .kind = 9
        @mutate: .q#, min(1, max(0, .amount))
        .y# = mutate.y#
    endif
endproc

# Bounded mutation: at most the share .s of the places changes. Pairs of
# places not more than 3 apart exchange their degrees.
procedure mutate: .y#, .s
    .n = size(.y#)
    .pairs = floor(.s * .n / 2)
    .used# = zero#(.n)
    for .p to .pairs
        .i = randomInteger(1, .n)
        .j = .i + randomInteger(1, 3) * if randomUniform(0, 1) < 0.5 then -1 else 1 fi
        if .j >= 1 and .j <= .n
            if .used#[.i] = 0 and .used#[.j] = 0
                .x = .y#[.i]
                .y#[.i] = .y#[.j]
                .y#[.j] = .x
                .used#[.i] = 1
                .used#[.j] = 1
            endif
        endif
    endfor
endproc

# A sequence on the way from .a# to .b#: the degrees at the share .x of
# the places are taken from .b#, each by an exchange inside .a#. The result
# is a permutation at every step; .x = 0 gives .a#, .x = 1 gives .b#.
procedure between: .a#, .b#, .x
    .y# = .a#
    .n = size(.a#)
    if size(.b#) = .n
        .m = round(.x * .n)
        if .m >= .n
            .y# = .b#
        else
            .i = 0
            .was# = zero#(.n)
            for .k to .m
                # places spread over the sequence
                .i = ((.i + max(1, round(0.382 * .n)) - 1) mod .n) + 1
                while .was#[.i]
                    .i = (.i mod .n) + 1
                endwhile
                .was#[.i] = 1
                .want = .b#[.i]
                .j = 0
                for .h to .n
                    if .y#[.h] = .want and .j = 0
                        .j = .h
                    endif
                endfor
                if .j > 0
                    .y#[.j] = .y#[.i]
                endif
                .y#[.i] = .want
            endfor
        endif
    elsif .x >= 0.5
        .y# = .b#
    endif
endproc

# ============================================================
# LAYER 4: FORM at the time .u = 0..1 of the composition
#   .own    0 = all voices have the shared sequence, 1 = their own
#   .change share of the shared motif that is transformed
# ============================================================
procedure formAt: .u, .v
    .own = 1
    .change = 0
    .tri = 1 - abs(2 * .u - 1)
    if trajectory = 3
        .own = .u
    elsif trajectory = 4
        .own = 1 - .u
    elsif trajectory = 5
        .own = 1 - .tri
    elsif trajectory = 6
        .change = .tri
    elsif trajectory = 7
        # the voices leave the shared sequence one after another
        .own = if .v = 1 or .u > (.v - 1) / nVoi then 1 else 0 fi
    elsif trajectory = 8
        .own = if .v = 1 or 1 - .u > (.v - 1) / nVoi then 1 else 0 fi
    elsif trajectory = 9
        .own = 0.5 - 0.5 * cos(2 * pi * form_cycles * .u)
    endif
endproc

# ============================================================
# LAYER 3: COUNTERPOINT - the sequence of voice .v under relation .rel
# Inversion n -> N-1-n makes two voices geometrically complementary
# (d[n] * d[N-1-n] is constant) and at the same time reverses every signed
# interval (contrary motion): both names belong to one operation.
# ============================================================
procedure voiceSequence: .v, .rel, .base#
    .y# = .base#
    if .v > 1
        if .rel = 2
            if .v mod 2 = 0
                @transform: .base#, 3, 0
                .y# = transform.y#
            endif
            if .v > 2
                @transform: .y#, 5, 2 * floor((.v - 1) / 2)
                .y# = transform.y#
            endif
        elsif .rel = 3
            @transform: .base#, 6, (.v - 1) * voice_interval
            .y# = transform.y#
        elsif .rel = 4
            .k = ((.v - 1) mod 4) + 1
            if .k > 1
                @transform: .base#, .k, 0
                .y# = transform.y#
            endif
            if .v > 4
                @transform: .y#, 5, 3
                .y# = transform.y#
            endif
        elsif .rel = 5
            @transform: .base#, 5, round((.v - 1) * size(.base#) / nVoi)
            .y# = transform.y#
        elsif .rel = 6
            # imitation: strict, or transformed in the following voices
            if temporal_transformation > 1
                @transform: .base#, temporal_transformation, transformation_amount
                .y# = transform.y#
            endif
        else
            @pattern: vStart#[.v], vStep#[.v]
            .y# = pattern.q#
            if temporal_transformation > 1
                @transform: .y#, temporal_transformation, transformation_amount
                .y# = transform.y#
            endif
        endif
    endif
endproc

procedure prepareVoices
    vStep# = zero#(nVoi)
    vStart# = zero#(nVoi)
    vDelay# = zero#(nVoi)
    shortCycles = 0
    shortLength = 0
    nMoved = 0
    # automatic steps: coprime with N, each time the next larger one
    .s = interval_step
    for .v to nVoi
        if .v > 1
            .tries = 0
            repeat
                .s = .s + if nDeg > 6 then 2 else 1 fi
                .m = .s - nDeg * floor(.s / nDeg)
                @gcd: .m, nDeg
                .tries = .tries + 1
            until (gcd.a = 1 and .m > 0) or .tries > 2 * nDeg
            .s = .m
        endif
        vStep#[.v] = .s
        vStart#[.v] = starting_degree + round((.v - 1) * nDeg / nVoi)
    endfor
    @numbers: voice_steps$, "Voice_steps"
    for .v to min(nVoi, numbers.n)
        if numbers.v#[.v] <> 0
            vStep#[.v] = round(numbers.v#[.v])
        endif
    endfor
    @numbers: voice_starts$, "Voice_starts"
    if numbers.n > 1 or numbers.v#[1] <> 0
        for .v to min(nVoi, numbers.n)
            vStart#[.v] = round(numbers.v#[.v])
        endfor
    endif
    @numbers: voice_delays_s$, "Voice_delays_s"
    for .v to min(nVoi, numbers.n)
        vDelay#[.v] = round(max(0, numbers.v#[.v]) * sampleRate)
    endfor
    if relation = 6
        # a share of the mean section
        .d = round(canon_delay * secLen * sampleRate)
        for .v to nVoi
            vDelay#[.v] = vDelay#[.v] + (.v - 1) * .d
        endfor
        canonDelay = .d
    endif
    if relation = 3 and voice_interval mod nDeg = 0 and nVoi > 1 and source_blocks = 1 and sum(vDelay#) = 0 and usesGestures = 0
        voice_interval = 1
        @note: "Parallel voices without interval, delay or blocks of their own would be identical: Voice_interval 1 was used."
    endif
endproc

# ============================================================
# COMPOSITION: writes the event list
#   eV voice  eS first source sample (from 0)  eL length  eOn onset
#   eDeg degree  eSrc slice or gesture  eSec section  eMic micro part
#   eGrid intended onset  eFi, eFo fade lengths; all times in samples
# ============================================================
procedure newEvents
    nEv = 0
    eV# = zero#(maxEvents)
    eS# = eV#
    eL# = eV#
    eOn# = eV#
    eDeg# = eV#
    eSrc# = eV#
    eSec# = eV#
    eMic# = eV#
    eGrid# = eV#
    eFi# = eV#
    eFo# = eV#
    eIoi# = eV#
endproc

procedure addEvent: .v, .s, .len, .on, .deg, .src, .sec, .mic
    nEv = nEv + 1
    if nEv > maxEvents
        removeObject: sourceCopy
        exitScript: "More than " + string$(maxEvents) + " events. Use fewer voices, degrees, blocks or cycles."
    endif
    eV#[nEv] = .v
    eS#[nEv] = .s
    eL#[nEv] = .len
    eOn#[nEv] = .on
    eDeg#[nEv] = .deg
    eSrc#[nEv] = .src
    eSec#[nEv] = .sec
    eMic#[nEv] = .mic
    eGrid#[nEv] = .on
    eIoi#[nEv] = .len
endproc

# The remapping of v1: all slices sorted by duration, voice 1 in the
# chosen direction, voice 2 in the opposite one. The sort (an exchange sort on
# the exact durations) is that of v1, so that slices of equal degree come
# in the same order.
procedure composeOriginal
    @newEvents
    secLen = totalDur
    nSec = 1
    canonDelay = 0
    shortCycles = 0
    nMoved = 0
    xfade = 0
    if overlap_factor > 0
        .m = 1e9
        for .g to nSli
            .m = min(.m, min(totalDur, sT0#[.g] + sT#[.g]) - max(0, sT0#[.g]))
        endfor
        xfade = round(overlap_factor * .m * sampleRate)
    endif
    .dur# = zero#(nSli)
    for .g to nSli
        .dur#[.g] = min(totalDur, sT0#[.g] + sT#[.g]) - max(0, sT0#[.g])
    endfor
    for .v to 2
        .down = if (.v = 1 and direction = 1) or (.v = 2 and direction = 2) then 1 else 0 fi
        .o# = linear#(1, nSli, nSli)
        for .i to nSli - 1
            for .j from .i + 1 to nSli
                .si = .o#[.i]
                .sj = .o#[.j]
                .swap = if .down then .dur#[.sj] > .dur#[.si] else .dur#[.sj] < .dur#[.si] fi
                if .swap
                    .o#[.i] = .sj
                    .o#[.j] = .si
                endif
            endfor
        endfor
        .on = 0
        for .k to nSli
            .g = .o#[.k]
            @addEvent: .v, sA#[.g], sL#[.g], .on, sDeg#[.g], .g, 1, 0
            if .k > 1
                eFi#[nEv] = xfade
            endif
            if .k < nSli
                eFo#[nEv] = xfade
            endif
            .on = .on + sL#[.g] - xfade
        endfor
    endfor
    secStart# = zero#(1)
    vStep# = zero#(2)
    vStart# = vStep#
    vDelay# = vStep#
    simil# = zero#(1)
    nReadj = 0
    maxReadj = 0
    maxGridDev = 0
endproc

procedure compose
    @newEvents
    canonDelay = 0
    secLen = totalDur * if usesGestures then grid_duration_factor else 1 fi / nBlk
    @prepareVoices
    gUse## = zero##(nVoi, max(1, if usesGestures then nGes else 1 fi))
    gPos# = zero#(nVoi)
    gesEnd# = zero#(nVoi)
    firstGes# = zero#(nDeg)
    secStart# = zero#(nSec)
    simil# = zero#(nSec)
    secRel# = zero#(nSec)
    secTarget# = zero#(nSec)
    nReadj = 0
    maxReadj = 0
    maxGridDev = 0

    # the shared sequence, and the one each voice begins with
    @pattern: starting_degree, interval_step
    if relation = 7 and vStep#[1] <> interval_step
        @pattern: vStart#[1], vStep#[1]
    endif
    .base# = pattern.q#
    if temporal_transformation > 1 and relation <> 6
        @transform: .base#, temporal_transformation, transformation_amount
        .base# = transform.y#
    endif
    .motif# = .base#
    .far# = .base#
    @mutate: .far#, 1
    @transform: mutate.y#, 4, 0
    .far# = transform.y#

    # for independent slices: one order of the blocks for each degree
    .cursor# = zero#(nVoi)
    .base = 0
    .totalNom = 0
    for .s to nSec
        .b = blockOrder#[((.s - 1) mod nBlk) + 1]
        .nom[.s] = if usesGestures then grid_duration_factor else 1 fi * blockT#[.b]
        .totalNom = .totalNom + .nom[.s]
    endfor
    .elapsed = 0
    .drift# = .base#
    for .s to nSec
        .q = ((.s - 1) mod nBlk) + 1
        if .q = 1
            @newCycle
        endif
        # position in the composition: 0 for the first section, 1 for the
        # last one, measured at their centres
        .x = .elapsed + 0.5 * .nom[.s]
        .u = if nSec > 1 then (.x - 0.5 * .nom[1]) / (.totalNom - 0.5 * .nom[1] - 0.5 * .nom[nSec]) else 0.5 fi
        .elapsed = .elapsed + .nom[.s]
        .rel = relation
        if trajectory = 10
            # successive sections under different relations
            .cycle# = {2, 5, 7, 3}
            .rel = .cycle#[((.s - 1) mod 4) + 1]
        endif
        secRel#[.s] = .rel
        secStart#[.s] = .base

        # --- memory: the motif drifts, or is recalled ---
        if section_mutation > 0 and .s > 1
            if randomUniform(0, 1) < motif_recall
                .drift# = .motif#
                nRecall = nRecall + 1
                recalled[.s] = 1
            else
                @mutate: .drift#, section_mutation
                .drift# = mutate.y#
                recalled[.s] = 0
            endif
        endif
        @formAt: .u, 1
        .lead# = .drift#
        if formAt.change > 0
            @between: .drift#, .far#, formAt.change
            .lead# = between.y#
        endif

        .ends = 0
        for .v to nVoi
            # --- the sequence of this voice in this section ---
            @formAt: .u, .v
            secTarget#[.s] = if trajectory = 6 then formAt.change else formAt.own fi
            @voiceSequence: .v, .rel, .lead#
            @between: .lead#, voiceSequence.y#, formAt.own
            .seq# = between.y#
            .fixed = size(.seq#)
            # --- boundaries: search, except in the first voice ---
            .want = boundaries
            if boundaries = 4
                .want = if .s mod 2 = 1 then 2 else 3 fi
            endif
            if .v > 1 and .want > 1
                @tuneBoundaries: .v, .s, .want
            endif
            for .k to .fixed
                seqOf[.v, .k] = .seq#[.k]
            endfor
            seqLen[.v] = .fixed
            @sameAsFirst
            simil#[.s] = simil#[.s] + if .v > 1 then 1 else 0 fi * compose.same / max(1, nVoi - 1)

            # --- onset of the section in this voice ---
            .from = .base + vDelay#[.v]
            if synchronization >= 2
                .from = if .s = 1 then vDelay#[.v] else .cursor#[.v] fi
            endif
            @place: .v, .s, .q, .seq#, .from
            .cursor#[.v] = place.end
            .ends = max(.ends, place.end - vDelay#[.v])
        endfor
        if synchronization = 1
            # all voices begin the next section together
            for .v to nVoi
                .gap = .ends - (.cursor#[.v] - vDelay#[.v])
                if .gap > 0
                    nReadj = nReadj + 1
                    maxReadj = max(maxReadj, .gap)
                endif
            endfor
        endif
        .base = .ends
    endfor

    if synchronization = 3
        .last = max(.cursor#)
        for .i to nEv
            .v = eV#[.i]
            eOn#[.i] = eOn#[.i] + .last - .cursor#[.v]
            eGrid#[.i] = eGrid#[.i] + .last - .cursor#[.v]
        endfor
    endif
    @orderByVoice
    @makeFades
endproc

# The sections were written voice after voice: bring the events of each
# voice together, in the order of time.
procedure orderByVoice
    .to# = zero#(nEv)
    .k = 0
    for .v to nVoi
        for .i to nEv
            if eV#[.i] = .v
                .k = .k + 1
                .to#[.k] = .i
            endif
        endfor
    endfor
    .m## = zero##(11, nEv)
    for .k to nEv
        .i = .to#[.k]
        .m##[1, .k] = eV#[.i]
        .m##[2, .k] = eS#[.i]
        .m##[3, .k] = eL#[.i]
        .m##[4, .k] = eOn#[.i]
        .m##[5, .k] = eDeg#[.i]
        .m##[6, .k] = eSrc#[.i]
        .m##[7, .k] = eSec#[.i]
        .m##[8, .k] = eMic#[.i]
        .m##[9, .k] = eGrid#[.i]
        .m##[10, .k] = eFi#[.i]
        .m##[11, .k] = eFo#[.i]
        .to#[.k] = eIoi#[.i]
    endfor
    if nEv > 0
        eV# = row#(.m##, 1)
        eS# = row#(.m##, 2)
        eL# = row#(.m##, 3)
        eOn# = row#(.m##, 4)
        eDeg# = row#(.m##, 5)
        eSrc# = row#(.m##, 6)
        eSec# = row#(.m##, 7)
        eMic# = row#(.m##, 8)
        eGrid# = row#(.m##, 9)
        eFi# = row#(.m##, 10)
        eFo# = row#(.m##, 11)
        eIoi# = .to#
    endif
endproc

# Similarity with the sequence of voice 1, as the share of equal places
procedure sameAsFirst
    compose.same = 0
    if compose.v > 1
        for .k to min(seqLen[1], compose.fixed)
            if seqOf[1, .k] = compose.seq#[.k]
                compose.same = compose.same + 1 / compose.fixed
            endif
        endfor
    endif
endproc

procedure newCycle
    # block for every voice, section of the cycle and degree
    if compose.s = 1
        nRecall = 0
    endif
    if source_blocks = 4
        for .v to nVoi
            for .d to nDeg
                @shuffle: nBlk
                for .q to nBlk
                    indep[.v, .q, .d] = shuffle.y#[.q]
                endfor
            endfor
        endfor
    endif
endproc

procedure shuffle: .n
    .y# = linear#(1, max(2, .n), max(2, .n))
    for .i to .n - 1
        .j = randomInteger(.i, .n)
        .x = .y#[.i]
        .y#[.i] = .y#[.j]
        .y#[.j] = .x
    endfor
endproc

# Source block of degree .d in section .q of the cycle. Each rule visits
# every block once per cycle and degree: with a permutation of the degrees,
# no slice is lost or used twice.
procedure blockFor: .v, .q, .d
    if source_blocks = 1
        .b = blockOrder#[.q]
    elsif source_blocks = 2
        .b = blockOrder#[((.q - 1 + .v - 1) mod nBlk) + 1]
    elsif source_blocks = 3
        .b = blockOrder#[if .v mod 2 = 1 then .q else nBlk + 1 - .q fi]
    else
        .b = indep[.v, .q, .d + 1]
    endif
endproc

# Write the events of one section of one voice
procedure place: .v, .s, .q, .seq#, .from
    .on = .from
    .n = size(.seq#)
    if usesGestures
        # onset grid: the degrees divide the section, in whole samples, in
        # the order of the sequence
        .r# = zero#(.n)
        for .k to .n
            .r#[.k] = ratio#[.seq#[.k] + 1]
        endfor
        .len = round(compose.nom[.s] * sampleRate * sum(.r#) / ratioSum)
        @divide: .from, .len, .r#
        .b# = divide.b#
        .prevEnd = gesEnd#[.v]
        for .k to .n
            .d = .seq#[.k]
            .ioi = max(1, .b#[.k + 1] - .b#[.k])
            .times = 1
            @freeSyntax
            for .t to .times
                @chooseGesture: .v, .s, .k, .d, .ioi
                .g = chooseGesture.id
                .at = .b#[.k] + round((.t - 1) * .ioi / .times)
                .real = .at
                if gesture_overlap = 3
                    .real = max(.at, .prevEnd)
                endif
                @addEvent: .v, gA#[.g], gL#[.g], .real, .d, .g, .s, 0
                eGrid#[nEv] = .at
                eIoi#[nEv] = .ioi
                maxGridDev = max(maxGridDev, .real - .at)
                .prevEnd = .real + gL#[.g]
                gesEnd#[.v] = .prevEnd
            endfor
        endfor
        .end = .from + .len
    else
        .first = nEv + 1
        for .k to .n
            .d = .seq#[.k]
            @blockFor: .v, .q, .d
            .g = sliceOf##[blockFor.b, .d + 1]
            .times = 1
            @freeSyntax
            for .t to .times
                if nMicroDeg > 0 and .d >= nDeg - nMicroDeg
                    # micro level: the parts fill the slice exactly; every
                    # voice orders them by a step of its own
                    @divide: 0, sL#[.g], microR#
                    .mb# = divide.b#
                    @stepOrder: micro_divisions, .v + 1
                    for .m to micro_divisions
                        .p = stepOrder.o#[.m] + 1
                        .l = .mb#[.p + 1] - .mb#[.p]
                        @addEvent: .v, sA#[.g] + .mb#[.p], .l, .on, .d, .g, .s, .p
                        .on = .on + .l
                        @joint: .first
                    endfor
                else
                    @addEvent: .v, sA#[.g], sL#[.g], .on, .d, .g, .s, 0
                    .on = .on + sL#[.g]
                    @joint: .first
                endif
            endfor
        endfor
        .end = .on
    endif
endproc

# Crossfade with the event before: both move together by the overlap.
# Neighbours in the source need none.
procedure joint: .first
    if joints = 1 and overlap_factor > 0 and nEv > .first
        .p = nEv - 1
        if eS#[.p] + eL#[.p] <> eS#[nEv]
            .x = round(overlap_factor * min(eL#[.p], eL#[nEv]))
            eOn#[nEv] = eOn#[nEv] - .x
            eGrid#[nEv] = eOn#[nEv]
            eFi#[nEv] = .x
            eFo#[.p] = .x
            place.on = place.on - .x
        endif
    endif
endproc

# Free syntax: 0, 1 or 2 events for a degree
procedure freeSyntax
    place.times = 1
    if strict = 0
        if randomUniform(0, 1) < omission_probability
            place.times = 0
        elsif randomUniform(0, 1) < repetition_probability
            place.times = 2
        endif
    endif
endproc

# Edge fades inside the events: nothing moves. Edges that continue the
# source without a cut stay as they are.
procedure makeFades
    for .i to nEv
        if usesGestures
            .x = min(round(gesture_edge_ms / 1000 * sampleRate), floor(0.45 * eL#[.i]))
            eFi#[.i] = .x
            eFo#[.i] = .x
        elsif joints = 2
            .x = min(round(0.01 * sampleRate), round(max(0.02, overlap_factor) * eL#[.i]))
            eFi#[.i] = .x
            eFo#[.i] = .x
            if .i > 1
                .p = .i - 1
                if eV#[.p] = eV#[.i] and eOn#[.p] + eL#[.p] = eOn#[.i] and eS#[.p] + eL#[.p] = eS#[.i]
                    eFi#[.i] = 0
                    eFo#[.p] = 0
                endif
            endif
        endif
    endfor
endproc

# ============================================================
# BOUNDARY ATTRACTION AND REPULSION
# The measure is the mean distance from each inner boundary of this voice
# to the nearest boundary of the earlier voices in the same section. At most
# 120 exchanges of two degrees are tried; only improvements are kept. The
# result is a permutation of the same degrees.
# ============================================================
procedure tuneBoundaries: .v, .s, .want
    .n = size(compose.seq#)
    # boundaries of the earlier voices, as exact shares of the section
    .m = 0
    for .w to .v - 1
        .m = .m + seqLen[.w] - 1
    endfor
    .others# = zero#(max(1, .m)) - 10
    .j = 0
    for .w to .v - 1
        .c = 0
        for .k to seqLen[.w] - 1
            .c = .c + ratio#[seqOf[.w, .k] + 1]
            .j = .j + 1
            .others#[.j] = .c + (vDelay#[.w] - vDelay#[.v]) / sampleRate / compose.nom[.s] * ratioSum
        endfor
    endfor
    @nearness: .n
    .now = nearness.d
    for .try to 120
        .i = randomInteger(1, .n)
        .j = randomInteger(1, .n)
        if .i <> .j
            .x = compose.seq#[.i]
            compose.seq#[.i] = compose.seq#[.j]
            compose.seq#[.j] = .x
            @nearness: .n
            if (.want = 2 and nearness.d < .now) or (.want = 3 and nearness.d > .now)
                .now = nearness.d
            else
                .x = compose.seq#[.i]
                compose.seq#[.i] = compose.seq#[.j]
                compose.seq#[.j] = .x
            endif
        endif
    endfor
endproc

procedure nearness: .n
    .c = 0
    .d = 0
    for .k to .n - 1
        .c = .c + ratio#[compose.seq#[.k] + 1]
        .a# = abs#(tuneBoundaries.others# - .c)
        .d = .d + .a#[imax(0 - .a#)]
    endfor
endproc

# ============================================================
# MEASUREMENT of the finished event list
# ============================================================
procedure measure
    first# = zero#(nVoi)
    last# = zero#(nVoi)
    vEnd# = zero#(nVoi)
    vUnique# = zero#(nVoi)
    vRepeat# = zero#(nVoi)
    vOmit# = zero#(nVoi)
    vCover# = zero#(nVoi)
    vExact# = zero#(nVoi) + 1
    vFade# = zero#(nVoi)
    for .i to nEv
        .v = eV#[.i]
        if first#[.v] = 0
            first#[.v] = .i
        endif
        last#[.v] = .i
        vEnd#[.v] = max(vEnd#[.v], eOn#[.i] + eL#[.i])
        if joints = 1
            vFade#[.v] = vFade#[.v] + eFi#[.i]
        endif
    endfor
    if nEv = 0
        removeObject: sourceCopy
        exitScript: "Every event was omitted. Lower Omission_probability."
    endif
    outSamples = max(vEnd#)

    # Use of the source. Strict slices: in every cycle the events of a voice,
    # sorted by source position, must follow one another from the first to
    # the last sample without gap or overlap.
    .nId = if usesGestures then nGes else nSli fi
    for .v to nVoi
        .count# = zero#(.nId)
        .prev = 0
        for .i from first#[.v] to last#[.v]
            if first#[.v] > 0
                .id = eSrc#[.i]
                # the parts of a subdivided slice count as one use
                if eMic#[.i] = 0 or (eMic#[.i] > 0 and .prev <> .id * 1000 + eSec#[.i])
                    .count#[.id] = .count#[.id] + 1
                endif
                .prev = if eMic#[.i] > 0 then .id * 1000 + eSec#[.i] else 0 fi
            endif
        endfor
        for .id to .nId
            if .count#[.id] = 0
                vOmit#[.v] = vOmit#[.v] + 1
            else
                vUnique#[.v] = vUnique#[.v] + 1
                .l = if usesGestures then gL#[.id] else sL#[.id] fi
                vCover#[.v] = vCover#[.v] + .l / nSamples
                .usual = if usesGestures then 1 else nCyc fi
                vRepeat#[.v] = vRepeat#[.v] + max(0, .count#[.id] - .usual)
            endif
        endfor
        if usesGestures = 0
            for .c to nCyc
                @checkCycle: .v, .c
                if checkCycle.ok = 0
                    vExact#[.v] = 0
                endif
            endfor
        endif
    endfor

    # events that sound together
    .a# = zero#(nEv)
    .b# = zero#(nEv)
    for .i to nEv
        .a#[.i] = eOn#[.i]
        .b#[.i] = eOn#[.i] + eL#[.i]
    endfor
    .a# = sort#(.a#)
    .b# = sort#(.b#)
    maxTogether = 0
    .e = 1
    for .i to nEv
        while .b#[.e] <= .a#[.i] and .e < nEv
            .e = .e + 1
        endwhile
        maxTogether = max(maxTogether, .i - .e + 1)
    endfor

    # Boundaries: onsets inside the sections (the common section onsets are
    # counted apart). Each one is compared with the nearest onset of every
    # other voice.
    .tol = toleranceS * sampleRate
    nInner = 0
    nShared = 0
    meanNear = 0
    secNear# = zero#(nSec)
    secInner# = zero#(nSec)
    secShared# = zero#(nSec)
    isShared# = zero#(nEv)
    for .v to nVoi
        for .w to nVoi
            if .w <> .v and first#[.v] > 0 and first#[.w] > 0
                .j = first#[.w]
                for .i from first#[.v] to last#[.v]
                    .inner = 0
                    if .i > first#[.v]
                        if eSec#[.i - 1] = eSec#[.i]
                            .inner = 1
                        endif
                    endif
                    while .j < last#[.w] and eOn#[min(nEv, .j + 1)] <= eOn#[.i]
                        .j = .j + 1
                    endwhile
                    .d = abs(eOn#[.i] - eOn#[.j])
                    if .j < last#[.w]
                        .d = min(.d, abs(eOn#[.j + 1] - eOn#[.i]))
                    endif
                    if .inner
                        .s = eSec#[.i]
                        nInner = nInner + 1
                        meanNear = meanNear + .d
                        secInner#[.s] = secInner#[.s] + 1
                        secNear#[.s] = secNear#[.s] + .d
                        if .d <= .tol
                            nShared = nShared + 1
                            secShared#[.s] = secShared#[.s] + 1
                            isShared#[.i] = 1
                        endif
                    endif
                endfor
            endif
        endfor
    endfor
    meanNear = if nInner > 0 then meanNear / nInner / sampleRate else undefined fi
    for .s to nSec
        secNear#[.s] = if secInner#[.s] > 0 then secNear#[.s] / secInner#[.s] / sampleRate else 0 fi
        secShared#[.s] = secShared#[.s] / max(1, secInner#[.s])
    endfor
endproc

procedure checkCycle: .v, .c
    .n = 0
    .x# = zero#(nEv)
    .y# = zero#(nEv)
    for .i from first#[.v] to last#[.v]
        if first#[.v] > 0
            if ceiling(eSec#[.i] / nBlk) = .c or original
                .n = .n + 1
                # start and length in one number, to sort them together
                .x#[.n] = eS#[.i]
                .y#[.n] = eS#[.i] + eL#[.i]
            endif
        endif
    endfor
    .ok = 1
    if .n = 0
        .ok = 0
    else
        .p# = zero#(.n)
        .q# = zero#(.n)
        for .i to .n
            .p#[.i] = .x#[.i]
            .q#[.i] = .y#[.i]
        endfor
        .p# = sort#(.p#)
        .q# = sort#(.q#)
        # sorted starts and sorted ends of a partition interlock
        if .p#[1] <> 0 or .q#[.n] <> nSamples
            .ok = 0
        endif
        for .i from 2 to .n
            if .p#[.i] <> .q#[.i - 1]
                .ok = 0
            endif
        endfor
    endif
endproc

# ============================================================
# REALIZATION: copies every event from the source to its onset
# ============================================================
procedure render
    nResult = 0
    pan# = zero#(nVoi)
    gainL# = pan#
    gainR# = pan#
    for .v to nVoi
        .p = if nVoi = 1 then 0 else stereo_width * (2 * (.v - 1) / (nVoi - 1) - 1) fi
        pan#[.v] = .p
        gainL#[.v] = cos((.p + 1) * pi / 4)
        gainR#[.v] = sin((.p + 1) * pi / 4)
        if abs(.p) = 1
            gainL#[.v] = if .p < 0 then 1 else 0 fi
            gainR#[.v] = 1 - gainL#[.v]
        endif
    endfor
    # Two ways to the same samples. A stereo mix is added up event by event
    # in one buffer, which costs nothing where a voice is silent. Separate
    # voices, and two voices at the far left and right, are put together by
    # Concatenate, which needs no calculation outside the faded edges.
    .mixes = if output = 1 or output = 4 then 1 else 0 fi
    .plain = 0
    if output = 1 and nVoi = 2 and nch = 1 and stereo_width = 1
        .plain = 1
    endif
    if .mixes and .plain = 0
        .out = Create Sound from formula: "BP_" + origName$, 2, 0, outSamples / sampleRate, sampleRate, "0"
        nResult = 1
        result[1] = .out
    endif
    for .v to nVoi
        if .mixes and .plain = 0
            .g# = { gainL#[.v], gainR#[.v] }
            if nch > 2
                .g# = .g# * (1 / sqrt(ceiling(nch / 2)))
            endif
            for .pair to ceiling(nch / 2)
                # one channel goes to both sides; of two or more, the odd
                # ones go left and the even ones right
                .from$ = if nch = 1 then "1" else if nch = 2 then "row" else "min(" + string$(nch) + ", " + string$(2 * (.pair - 1)) + " + row)" fi fi
                @mixVoice: .out, .v
            endfor
        endif
        if output > 1 or .plain
            @renderVoice: .v
            .id[.v] = renderVoice.id
            selectObject: .id[.v]
            Rename: "BP_" + origName$ + "_voice" + string$(.v)
            if output = 2 or output = 4
                nResult = nResult + 1
                result[nResult] = .id[.v]
            endif
        endif
    endfor
    if .plain or output = 3
        selectObject: .id[1]
        for .v from 2 to nVoi
            plusObject: .id[.v]
        endfor
        if nVoi > 1
            .out = Combine to stereo
            for .v to nVoi
                removeObject: .id[.v]
            endfor
        else
            .out = .id[1]
        endif
        selectObject: .out
        Rename: "BP_" + origName$ + if output = 3 then "_multichannel" else "" fi
        nResult = 1
        result[1] = .out
    endif

    # One gain for everything that was made
    rawPeak = 0
    for .i to nResult
        selectObject: result[.i]
        .x = Get absolute extremum: 0, 0, "None"
        rawPeak = max(rawPeak, .x)
    endfor
    globalGain = 1
    if rawPeak > 0
        if normalize_output and nResult = 1
            selectObject: result[1]
            .x = Get absolute extremum: 0, 0, "None"
            Scale peak: 0.99
            .y = Get absolute extremum: 0, 0, "None"
            globalGain = .y / .x
        elsif normalize_output or (rawPeak > 1 and original = 0)
            globalGain = 0.99 / rawPeak
            for .i to nResult
                selectObject: result[.i]
                Formula: "self * globalGain"
            endfor
            if normalize_output = 0
                @note: "The voices added up to a peak of " + fixed$(rawPeak, 3) + ": everything was attenuated to 0.99."
            endif
        endif
    else
        @note: "The output is silent."
    endif
    finalPeak = rawPeak * globalGain
endproc

# Add the events of one voice to the stereo mix
procedure mixVoice: .out, .v
    selectObject: .out
    .head$ = "self + render.g#[row] * object[" + string$(sourceCopy) + ", " + render.from$ + ", col - "
    for .i from max(1, first#[.v]) to last#[.v]
        .on = eOn#[.i]
        .l = eL#[.i]
        .fi = min(eFi#[.i], .l)
        .fo = min(eFo#[.i], .l - .fi)
        .shift$ = string$(.on - eS#[.i]) + "]"
        if .fi > 0
            Formula (part): .on / sampleRate, (.on + .fi) / sampleRate, 1, 2, .head$ + .shift$ + " * (0.5 - 0.5 * cos(pi * (col - " + string$(.on) + " - 0.5) / " + string$(.fi) + "))"
        endif
        if .l > .fi + .fo
            Formula (part): (.on + .fi) / sampleRate, (.on + .l - .fo) / sampleRate, 1, 2, .head$ + .shift$
        endif
        if .fo > 0
            Formula (part): (.on + .l - .fo) / sampleRate, (.on + .l) / sampleRate, 1, 2, .head$ + .shift$ + " * (0.5 + 0.5 * cos(pi * (col - " + string$(.on + .l - .fo) + " - 0.5) / " + string$(.fo) + "))"
        endif
    endfor
endproc

# One voice. Its events are dealt to lanes in which nothing overlaps; each
# lane is put together by one Concatenate of cut parts and silences, and the
# lanes are added. Only the faded edges need a calculation.
procedure renderVoice: .v
    .nLane = 0
    for .i from max(1, first#[.v]) to last#[.v]
        .l = 0
        for .j to .nLane
            if .l = 0 and .busy[.j] <= eOn#[.i]
                .l = .j
            endif
        endfor
        if .l = 0
            .nLane = .nLane + 1
            .l = .nLane
        endif
        .busy[.l] = eOn#[.i] + eL#[.i]
        .lane[.i] = .l
    endfor
    if .nLane = 0
        .id = Create Sound from formula: "voice", nch, 0, outSamples / sampleRate, sampleRate, "0"
    endif
    for .j to .nLane
        .nPart = 0
        .nChunk = 0
        .at = 0
        for .i from first#[.v] to last#[.v]
            if .lane[.i] = .j
                @silence: eOn#[.i] - .at
                selectObject: sourceCopy
                .p = Extract part: eS#[.i] / sampleRate, (eS#[.i] + eL#[.i]) / sampleRate, "rectangular", 1, "no"
                .n = Get number of samples
                if .n <> eL#[.i]
                    exitScript: "Internal error: an event of " + string$(eL#[.i]) + " samples was cut to " + string$(.n) + "."
                endif
                .fi = min(eFi#[.i], .n)
                .fo = min(eFo#[.i], .n - .fi)
                if .fi > 0
                    Formula (part): 0, .fi / sampleRate, 1, nch, "self * (0.5 - 0.5 * cos(pi * (col - 0.5) / renderVoice.fi))"
                endif
                if .fo > 0
                    Formula (part): (.n - .fo) / sampleRate, .n / sampleRate, 1, nch, "self * (0.5 + 0.5 * cos(pi * (col - renderVoice.n + renderVoice.fo - 0.5) / renderVoice.fo))"
                endif
                .nPart = .nPart + 1
                .part[.nPart] = .p
                .at = eOn#[.i] + eL#[.i]
                if .nPart > 1000
                    @joinParts
                endif
            endif
        endfor
        @silence: outSamples - .at
        @joinParts
        .whole = .chunk[1]
        if .nChunk > 1
            selectObject: .chunk[1]
            for .c from 2 to .nChunk
                plusObject: .chunk[.c]
            endfor
            .whole = Concatenate
            for .c to .nChunk
                removeObject: .chunk[.c]
            endfor
        endif
        if .j = 1
            .id = .whole
        else
            selectObject: .id
            Formula: "self + object[" + string$(.whole) + ", row, col]"
            removeObject: .whole
        endif
    endfor
endproc

procedure silence: .n
    if .n > 0
        renderVoice.nPart = renderVoice.nPart + 1
        .s = Create Sound from formula: "gap", nch, 0, .n / sampleRate, sampleRate, "0"
        renderVoice.part[renderVoice.nPart] = .s
    endif
endproc

procedure joinParts
    .n = renderVoice.nPart
    if .n > 0
        selectObject: renderVoice.part[1]
        for .i from 2 to .n
            plusObject: renderVoice.part[.i]
        endfor
        if .n > 1
            .c = Concatenate
            for .i to .n
                removeObject: renderVoice.part[.i]
            endfor
        else
            .c = renderVoice.part[1]
        endif
        renderVoice.nChunk = renderVoice.nChunk + 1
        .k = renderVoice.nChunk
        renderVoice.chunk[.k] = .c
        renderVoice.nPart = 0
    endif
endproc

# ============================================================
# TABLES
# ============================================================
procedure makeTables
    .t = Create Table with column names: origName$ + "_scale", nSli, "block degree ratio theoretical_duration realized_duration realized_samples error_samples start_sample"
    for .g to nSli
        Set numeric value: .g, "block", sBlk#[.g]
        Set numeric value: .g, "degree", sDeg#[.g]
        Set numeric value: .g, "ratio", ratio#[sDeg#[.g] + 1]
        Set numeric value: .g, "theoretical_duration", sT#[.g]
        Set numeric value: .g, "realized_duration", sL#[.g] / sampleRate
        Set numeric value: .g, "realized_samples", sL#[.g]
        Set numeric value: .g, "error_samples", sL#[.g] - sT#[.g] * sampleRate
        Set numeric value: .g, "start_sample", sA#[.g]
    endfor
    if usesGestures
        .t = Create Table with column names: origName$ + "_gestures", nGes, "gesture start end duration level_dB centroid_Hz stability rank_level rank_centroid rank_stability"
        for .g to nGes
            Set numeric value: .g, "gesture", .g
            Set numeric value: .g, "start", sourceStart + gA#[.g] / sampleRate
            Set numeric value: .g, "end", sourceStart + (gA#[.g] + gL#[.g]) / sampleRate
            Set numeric value: .g, "duration", gL#[.g] / sampleRate
            Set numeric value: .g, "level_dB", gD##[.g, 1]
            Set numeric value: .g, "centroid_Hz", 2 ^ gD##[.g, 2]
            Set numeric value: .g, "stability", gD##[.g, 3]
            Set numeric value: .g, "rank_level", gRank##[.g, 1]
            Set numeric value: .g, "rank_centroid", gRank##[.g, 2]
            Set numeric value: .g, "rank_stability", gRank##[.g, 3]
        endfor
    endif
    .t = Create Table with column names: origName$ + "_events", nEv, "voice event section degree source block micro source_sample samples onset_sample onset duration inter_onset grid_onset_sample fade_in fade_out shared"
    .k = 0
    for .i to nEv
        .k = if .i = first#[eV#[.i]] then 1 else .k + 1 fi
        Set numeric value: .i, "voice", eV#[.i]
        Set numeric value: .i, "event", .k
        Set numeric value: .i, "section", eSec#[.i]
        Set numeric value: .i, "degree", eDeg#[.i]
        Set numeric value: .i, "source", eSrc#[.i]
        Set numeric value: .i, "block", if usesGestures then 0 else sBlk#[eSrc#[.i]] fi
        Set numeric value: .i, "micro", eMic#[.i]
        Set numeric value: .i, "source_sample", eS#[.i]
        Set numeric value: .i, "samples", eL#[.i]
        Set numeric value: .i, "onset_sample", eOn#[.i]
        Set numeric value: .i, "onset", eOn#[.i] / sampleRate
        Set numeric value: .i, "duration", eL#[.i] / sampleRate
        Set numeric value: .i, "inter_onset", if .i < last#[eV#[.i]] then (eOn#[min(nEv, .i + 1)] - eOn#[.i]) / sampleRate else eIoi#[.i] / sampleRate fi
        Set numeric value: .i, "grid_onset_sample", eGrid#[.i]
        Set numeric value: .i, "fade_in", eFi#[.i]
        Set numeric value: .i, "fade_out", eFo#[.i]
        Set numeric value: .i, "shared", isShared#[.i]
    endfor
    .t = Create Table with column names: origName$ + "_sections", nSec, "section start relation target similarity nearest_boundary shared_boundaries"
    for .s to nSec
        Set numeric value: .s, "section", .s
        Set numeric value: .s, "start", secStart#[.s] / sampleRate
        if original
            Set string value: .s, "relation", relName$[2]
        else
            Set string value: .s, "relation", relName$[secRel#[.s]]
            Set numeric value: .s, "target", secTarget#[.s]
        endif
        Set numeric value: .s, "similarity", simil#[.s]
        Set numeric value: .s, "nearest_boundary", secNear#[.s]
        Set numeric value: .s, "shared_boundaries", secShared#[.s]
    endfor
endproc

# ============================================================
# REPORT
# ============================================================
procedure num: .x, .dec
    if .x = undefined
        .s$ = "-"
    else
        .y = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .y = 0
            .s$ = if .dec > 0 then "0." + left$("000000", .dec) else "0" fi
        else
            .s$ = fixed$(.y, .dec)
        endif
    endif
endproc

procedure report
    writeInfoLine: "=== BP Slice Remapper v2.0 ==="
    appendInfoLine: "Preset: ", presetName$[preset], " | mode: ", modeName$[mode]
    appendInfoLine: ""
    appendInfoLine: "SOURCE"
    appendInfoLine: "  ", origName$, ": ", fixed$(totalDur, 6), " s, ", nSamples, " samples, ", sampleRate, " Hz, ", sourceChannels, " channel(s)", if nch < sourceChannels then if chPolicy = 4 then ", channel " + string$(channel) + " used" else ", mixed to mono" fi else "" fi

    appendInfoLine: "SCALE"
    appendInfoLine: "  ", nDeg, " degrees, r[n] = ", expansion_ratio, " ^ (n / ", nDeg, ")", if expansion_ratio = 3 then " (Bohlen-Pierce-inspired)" else " (a generalization, not Bohlen-Pierce)" fi
    appendInfoLine: "  ", nBlk, if macro_ratio > 1 then " proportional source section(s), ratio " + string$(macro_ratio) else " equal source block(s)" fi
    .err = 0
    for .g to nSli
        .err = max(.err, abs(sL#[.g] - sT#[.g] * sampleRate))
    endfor
    appendInfoLine: "  Degree   ratio   exact ms   realized ms (source section 1)"
    for .d to nDeg
        .g = sliceOf##[1, .d]
        .r$ = fixed$(ratio#[.d], 4)
        .x$ = fixed$(sT#[.g] * 1000, 4)
        .y$ = fixed$(sL#[.g] / sampleRate * 1000, 4)
        appendInfoLine: "  ", left$("    ", 4 - length(string$(.d - 1))), .d - 1, "   ", .r$, left$("            ", max(0, 11 - length(.x$))), .x$, left$("              ", max(0, 13 - length(.y$))), .y$
    endfor
    @num: .err, 3
    appendInfoLine: "  Largest rounding error of a slice: ", num.s$, " samples; all slices together: ", sum(sL#), " samples"

    appendInfoLine: "SYNTAX AND COUNTERPOINT"
    if original
        appendInfoLine: "  All slices sorted by duration: left ", if direction = 1 then "long to short, right short to long" else "short to long, right long to short" fi
    else
        appendInfoLine: "  Material: ", realName$[material], "; syntax: ", if strict then "strict permutation" else "free" fi, "; pattern: ", patName$[interval_pattern]
        appendInfoLine: "  Transformation: ", trfName$[temporal_transformation], if temporal_transformation >= 5 then " (" + string$(transformation_amount) + ")" else "" fi, if relation = 6 and temporal_transformation > 1 then ", in the following voices only" else "" fi
        appendInfoLine: "  Relation: ", relName$[relation], "; source blocks: ", if usesGestures then "not used (gestures)" else blockName$[source_blocks] fi, "; synchronization: ", syncName$[synchronization]
        appendInfoLine: "  Boundaries: ", boundName$[boundaries]
        if shortCycles > 0
            appendInfoLine: "  Steps that share a divisor with ", nDeg, ": ", shortCycles, "; one cycle has ", shortLength, " degrees, ", if incomplete_steps = 1 then "the remaining cycles were added" else "and only that cycle is used" fi
        endif
        if nMoved > 0
            appendInfoLine: "  Degrees already used, replaced by the next free one: ", nMoved, " step(s)"
        endif
        appendInfoLine: "  Trajectory: ", trajName$[trajectory]
        if section_mutation > 0
            appendInfoLine: "  Memory: mutation ", fixed$(section_mutation, 2), " from section to section, motif recalled ", nRecall, " time(s)"
        endif
        if macro_ratio > 1
            .s$ = ""
            for .b to nBlk
                .s$ = .s$ + " " + string$(blockOrder#[.b])
            endfor
            appendInfoLine: "  Macro: order of the source sections", .s$
        endif
        if nMicroDeg > 0
            appendInfoLine: "  Micro: the ", nMicroDeg, " longest degrees are divided into ", micro_divisions, " parts, ratio ", micro_ratio
        endif
    endif
    if usesGestures
        .mn = 1e9
        .mx = 0
        for .g to nGes
            .mn = min(.mn, gL#[.g])
            .mx = max(.mx, gL#[.g])
        endfor
        appendInfoLine: "  Gestures: ", nGes, " detected, ", fixed$(.mn / sampleRate * 1000, 0), " to ", fixed$(.mx / sampleRate * 1000, 0), " ms; assignment: ", asgName$[assignment], "; overlap: ", ovName$[gesture_overlap]
        if maxGridDev > 0
            appendInfoLine: "  Largest delay behind the grid: ", fixed$(maxGridDev / sampleRate * 1000, 1), " ms"
        endif
    endif

    appendInfoLine: "VOICES"
    for .v to nVoi
        .s$ = "  " + string$(.v) + ": "
        if original = 0 and (relation = 7 or .v = 1) and interval_pattern = 2
            .s$ = .s$ + "step " + string$(vStep#[.v]) + ", start " + string$(vStart#[.v]) + "; "
        endif
        if first#[.v] = 0
            appendInfoLine: .s$, "no events"
        else
            .s$ = .s$ + string$(last#[.v] - first#[.v] + 1) + " events, " + fixed$(eOn#[first#[.v]] / sampleRate, 3) + " to " + fixed$(vEnd#[.v] / sampleRate, 6) + " s"
            .s$ = .s$ + "; " + string$(vUnique#[.v]) + " of " + string$(if usesGestures then nGes else nSli fi) + if usesGestures then " gestures" else " slices" fi
            if vRepeat#[.v] > 0 or vOmit#[.v] > 0
                .s$ = .s$ + ", " + string$(vRepeat#[.v]) + " repetitions, " + string$(vOmit#[.v]) + " unused"
            endif
            .s$ = .s$ + "; source covered " + fixed$(100 * vCover#[.v], 1) + " percent"
            if usesGestures = 0
                .s$ = .s$ + if vExact#[.v] then "; strict: every sample once per cycle" else "; not a strict permutation" fi
            endif
            if vFade#[.v] > 0
                .s$ = .s$ + "; crossfades shorten it by " + fixed$(vFade#[.v] / sampleRate * 1000, 1) + " ms"
            endif
            appendInfoLine: .s$
        endif
    endfor
    appendInfoLine: "  Degrees in order (first section", if nSec > 1 then " | last section" else "" fi, "):"
    for .v to nVoi
        .s$ = ""
        .n = 0
        for .q to if nSec > 1 then 2 else 1 fi
            .want = if .q = 1 then 1 else nSec fi
            .s$ = .s$ + if .q = 2 then " |" else "" fi
            .n = 0
            for .i from max(1, first#[.v]) to last#[.v]
                if eSec#[.i] = .want and eMic#[.i] <= 1 and .n < 40
                    .n = .n + 1
                    if eMic#[.i] = 0 or eMic#[.i] = 1
                        .s$ = .s$ + " " + string$(eDeg#[.i])
                    endif
                endif
            endfor
            if .n = 40
                .s$ = .s$ + " ..."
            endif
        endfor
        appendInfoLine: "   ", .v, ":", .s$
    endfor

    appendInfoLine: "TEMPORAL RELATIONS"
    .lo = min(vEnd#)
    appendInfoLine: "  Endings of the voices differ by ", outSamples - .lo, " samples (", fixed$((outSamples - .lo) / sampleRate * 1000, 2), " ms)"
    if original = 0 and synchronization = 1 and nVoi > 1
        appendInfoLine: "  Reunion at ", nSec, " section onset(s)", if relation = 6 then ", apart from the delays" else "" fi, "; largest wait for the last voice: ", maxReadj, " samples"
    endif
    if relation = 6 and original = 0
        appendInfoLine: "  Canon: each voice follows ", fixed$(canonDelay / sampleRate, 4), " s after the one before (", canonDelay, " samples)"
    endif
    if nInner > 0
        @num: meanNear * 1000, 1
        appendInfoLine: "  Boundaries inside the sections: mean distance to the nearest one of another voice ", num.s$, " ms; within ", fixed$(toleranceS * 1000, 0), " ms: ", nShared, " of ", nInner, " comparisons"
    endif
    appendInfoLine: "  At most ", maxTogether, " events together"
    if nSec > 1 and nVoi > 1 and original = 0
        .s$ = ""
        .t$ = ""
        for .s to min(nSec, 24)
            @num: simil#[.s], 2
            .s$ = .s$ + " " + num.s$
            @num: secNear#[.s] * 1000, 0
            .t$ = .t$ + " " + num.s$
        endfor
        appendInfoLine: "  Likeness of sequences to voice 1, by section (share of equal places):", .s$
        appendInfoLine: "  Distance of boundaries, by section (ms):", .t$
    endif

    appendInfoLine: "OUTPUT"
    appendInfoLine: "  Duration: ", fixed$(outSamples / sampleRate, 6), " s (", outSamples, " samples); source ", fixed$(totalDur, 6), " s"
    if nResult > 0
        appendInfoLine: "  Peak ", fixed$(finalPeak, 4), ", global gain ", fixed$(20 * log10(globalGain), 2), " dB"
        for .i to nResult
            selectObject: result[.i]
            .c = Get number of channels
            appendInfoLine: "  ", selected$("Sound"), ": ", .c, " channel(s)", if output = 3 then "; channels " + "1 to " + string$(nch) + " = voice 1, and so on" else "" fi
        endfor
    else
        appendInfoLine: "  Structure only: no Sound was made"
    endif
    appendInfoLine: "  Random seed: ", usedSeed, if random_seed = 0 then " (drawn now; enter it to repeat this result)" else "" fi
    appendInfoLine: "  Time: analysis ", fixed$(timeAnalysis, 2), " s, composition ", fixed$(timeCompose, 2), " s, sound ", fixed$(timeRender, 2), " s"
    if nNotes > 0
        appendInfoLine: "NOTES"
        for .n to nNotes
            appendInfoLine: "  - ", note$[.n]
        endfor
    endif
endproc

# ============================================================
# PICTURE of the event list. Order in every panel: font, viewport, axes.
# ============================================================
procedure panel: .f, .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .f
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure titleBox: .x1, .x2, .y1, .y2, .s$
    @panel: 7, .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    @panel: 7, .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Text: 0, "left", 1 + 0.04 / (.y2 - .y1), "bottom", .s$
endproc

procedure timeMarks: .y1, .y2, .a, .b
    .raw = (.b - .a) / 10
    .mag = 10 ^ floor(log10(.raw))
    .q = .raw / .mag
    .step = .mag * (if .q <= 1 then 1 else if .q <= 2 then 2 else if .q <= 5 then 5 else 10 fi fi fi)
    @panel: 6, 0.60, 7.70, .y1, .y2, .a, .b, 0, 1
    Colour: "Black"
    Marks bottom every: 1, .step, "yes", "yes", "no"
endproc

# degree: blue (short) - green - ochre - red (long)
procedure degreeColour: .d
    .x = 3 * .d / max(1, nDeg - 1)
    if .x < 1
        .r = 0.20 + 0.05 * .x
        .g = 0.42 + 0.23 * .x
        .b = 0.80 - 0.40 * .x
    elsif .x < 2
        .r = 0.25 + 0.60 * (.x - 1)
        .g = 0.65 - 0.05 * (.x - 1)
        .b = 0.40 - 0.25 * (.x - 1)
    else
        .r = 0.85 - 0.05 * (.x - 2)
        .g = 0.60 - 0.38 * (.x - 2)
        .b = 0.15 + 0.07 * (.x - 2)
    endif
    .s$ = "{" + fixed$(.r, 3) + ", " + fixed$(.g, 3) + ", " + fixed$(.b, 3) + "}"
endproc

procedure drawComposition
    .grey$ = "{0.97, 0.97, 0.97}"
    .text$ = "{0.35, 0.35, 0.50}"
    .vc$[1] = "{0.20, 0.45, 0.80}"
    .vc$[2] = "{0.80, 0.25, 0.25}"
    .vc$[3] = "{0.20, 0.62, 0.35}"
    .vc$[4] = "{0.85, 0.55, 0.10}"
    .vc$[5] = "{0.60, 0.35, 0.74}"
    .vc$[6] = "{0.10, 0.60, 0.65}"
    .vc$[7] = "{0.75, 0.35, 0.60}"
    .vc$[8] = "{0.40, 0.40, 0.45}"
    .bc$[1] = "{0.30, 0.53, 0.82}"
    .bc$[2] = "{0.95, 0.55, 0.20}"
    .bc$[3] = "{0.48, 0.33, 0.72}"
    .bc$[4] = "{0.34, 0.66, 0.55}"
    outDur = outSamples / sampleRate
    .name$ = replace$(origName$, "_", "\_ ", 0)
    Erase all
    Solid line
    @panel: 12, 0.60, 7.70, 0.02, 0.50, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##BP Slice Remapper##"
    @panel: 7, 0.60, 7.70, 0.02, 0.50, 0, 1, 0, 1
    Colour: .text$
    Text: 0.5, "centre", 0.18, "half", .name$ + " | " + presetName$[preset] + " | " + modeName$[mode] + if original then "" else " | " + trajName$[trajectory] fi

    # === SOURCE and its real borders ===
    .y1 = 0.80
    .y2 = 1.40
    .pk = max(1e-6, sourcePeak)
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, totalDur, -.pk, .pk
    Paint rectangle: .grey$, 0, totalDur, -.pk, .pk
    if usesGestures
        for .g to nGes
            Paint rectangle: if .g mod 2 = 1 then "{0.80, 0.87, 0.96}" else "{0.98, 0.89, 0.78}" fi, gA#[.g] / sampleRate, (gA#[.g] + gL#[.g]) / sampleRate, -.pk, .pk
        endfor
    endif
    selectObject: sourceCopy
    .one = Extract one channel: 1
    Shift times to: "start time", 0
    Colour: "{0.45, 0.45, 0.50}"
    Draw: 0, 0, -.pk, .pk, "no", "Curve"
    removeObject: .one
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, totalDur, 0, 1
    if usesGestures = 0
        for .g from 2 to nSli
            Colour: if sBlk#[.g] <> sBlk#[.g - 1] then "{0.10, 0.10, 0.15}" else "{0.66, 0.72, 0.84}" fi
            Line width: if sBlk#[.g] <> sBlk#[.g - 1] then 1.8 else 0.7 fi
            Draw line: sA#[.g] / sampleRate, 0, sA#[.g] / sampleRate, 1
        endfor
    endif
    Line width: 1
    @titleBox: 0.60, 7.70, .y1, .y2, "##Source## | " + fixed$(totalDur, 2) + " s | " + if usesGestures then string$(nGes) + " detected gestures (shaded)" else string$(nSli) + " slices, heavy: borders of the " + string$(nBlk) + " blocks" fi
    @timeMarks: .y1, .y2, 0, totalDur

    # === SCALE ===
    .y1 = 1.88
    .y2 = 2.88
    .top = ratio#[nDeg]
    @panel: 6, 0.60, 1.90, .y1, .y2, 0, nDeg, 0, 1.08 * .top
    Paint rectangle: .grey$, 0, nDeg, 0, 1.08 * .top
    for .d to nDeg
        @degreeColour: .d - 1
        Paint rectangle: degreeColour.s$, .d - 0.9, .d - 0.1, 0, ratio#[.d]
    endfor
    @titleBox: 0.60, 1.90, .y1, .y2, "##Scale## | 1 to " + fixed$(.top, 2)
    @panel: 6, 0.60, 1.90, .y1, .y2, 0, nDeg, 0, 1
    One mark bottom: 0.5, "no", "no", "no", "0"
    One mark bottom: nDeg - 0.5, "no", "no", "no", string$(nDeg - 1)

    # === SYNTAX: degree against place, voice by voice ===
    .most = 0
    for .v to nVoi
        .n = 0
        .prev = 0
        for .i from max(1, first#[.v]) to last#[.v]
            # the parts of one slice count as one degree
            if eMic#[.i] = 0 or .prev <> eSrc#[.i]
                .n = .n + 1
            endif
            .prev = if eMic#[.i] > 0 then eSrc#[.i] else 0 fi
        endfor
        .most = max(.most, .n)
    endfor
    .show = min(.most, 120)
    @panel: 6, 2.35, 7.70, .y1, .y2, 0.5, .show + 0.5, -0.7, nDeg - 0.3
    Paint rectangle: .grey$, 0.5, .show + 0.5, -0.7, nDeg - 0.3
    for .v to nVoi
        Colour: .vc$[.v]
        .k = 0
        .prev = 0
        for .i from max(1, first#[.v]) to last#[.v]
            if eMic#[.i] = 0 or .prev <> eSrc#[.i]
                .k = .k + 1
                .y = eDeg#[.i] + 0.06 * (.v - (nVoi + 1) / 2)
                if .k <= .show
                    if .k > 1
                        if eSec#[.i] = .s0
                            Draw line: .k - 1, .y0, .k, .y
                        endif
                    endif
                    Paint circle (mm): .vc$[.v], .k, .y, 0.45
                endif
                .y0 = .y
                .s0 = eSec#[.i]
            endif
            .prev = if eMic#[.i] > 0 then eSrc#[.i] else 0 fi
        endfor
    endfor
    @titleBox: 2.35, 7.70, .y1, .y2, "##Syntax## | degree (0 = shortest) against place in the sequence | colour: voice, line breaks: sections" + if .most > .show then " | first " + string$(.show) + " events" else "" fi
    @panel: 6, 2.35, 7.70, .y1, .y2, 0.5, .show + 0.5, -0.7, nDeg - 0.3
    One mark left: 0, "no", "yes", "no", "0"
    One mark left: nDeg - 1, "no", "yes", "no", string$(nDeg - 1)

    # === TIMELINE ===
    .rows = nVoi + if original then 1 else 0 fi
    .y1 = 3.28
    .y2 = .y1 + max(0.7, min(1.7, 0.30 * .rows))
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, 0, .rows
    Paint rectangle: .grey$, 0, outDur, 0, .rows
    .pad = 0.0006 * outDur
    if original
        for .g to nSli
            .b = ((sBlk#[.g] - 1) mod 4) + 1
            Paint rectangle: .bc$[.b], sA#[.g] / sampleRate + .pad, max(sA#[.g] / sampleRate + 2 * .pad, (sA#[.g] + sL#[.g]) / sampleRate - .pad), .rows - 0.88, .rows - 0.12
        endfor
    endif
    for .i to nEv
        .v = eV#[.i]
        if original
            .b = ((sBlk#[eSrc#[.i]] - 1) mod 4) + 1
            .col$ = .bc$[.b]
        else
            @degreeColour: eDeg#[.i]
            .col$ = degreeColour.s$
        endif
        .a = eOn#[.i] / sampleRate
        .z = .a + eL#[.i] / sampleRate
        .low = nVoi - .v + 0.12
        .high = nVoi - .v + 0.88
        if usesGestures
            # overlapping gestures: two half rows in turn
            if .i mod 2 = 0
                .low = .low + 0.38
            else
                .high = .high - 0.38
            endif
        endif
        Paint rectangle: .col$, .a + .pad, max(.a + 2 * .pad, .z - .pad), .low, .high
    endfor
    Colour: "{0.10, 0.10, 0.15}"
    if nVoi > 1 and original = 0
        # onsets closer than the tolerance to one of another voice
        Line width: 1
        for .i to nEv
            if isShared#[.i]
                .x = eOn#[.i] / sampleRate
                Draw line: .x, nVoi - eV#[.i], .x, nVoi - eV#[.i] + 1
            endif
        endfor
    endif
    if nSec > 1 and synchronization = 1
        Dotted line
        for .s from 2 to nSec
            Draw line: secStart#[.s] / sampleRate, 0, secStart#[.s] / sampleRate, .rows
        endfor
        Solid line
    endif
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, 0, .rows
    Colour: "Black"
    if original
        One mark left: .rows - 0.5, "no", "no", "no", "source"
        One mark left: 1.5, "no", "no", "no", "left"
        One mark left: 0.5, "no", "no", "no", "right"
        @titleBox: 0.60, 7.70, .y1, .y2, "##BP remap map## | width: real duration, colour: source block | left " + if direction = 1 then "long to short, right short to long" else "short to long, right long to short" fi
    else
        for .v to nVoi
            One mark left: nVoi - .v + 0.5, "no", "no", "no", string$(.v)
        endfor
        @titleBox: 0.60, 7.70, .y1, .y2, "##Voices## | width: real duration, colour: degree (blue short, red long)" + if nVoi > 1 then " | black lines: onsets within " + fixed$(toleranceS * 1000, 0) + " ms of another voice" else "" fi + if nSec > 1 and synchronization = 1 then ", dotted: sections" else "" fi
    endif
    .y = .y2

    # === WHERE THE EVENTS COME FROM ===
    .y1 = .y + 0.26
    .y2 = .y1 + 0.95
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, 0, totalDur
    Paint rectangle: .grey$, 0, outDur, 0, totalDur
    Line width: 1.5
    for .i to nEv
        Colour: .vc$[eV#[.i]]
        Draw line: eOn#[.i] / sampleRate, eS#[.i] / sampleRate, (eOn#[.i] + eL#[.i]) / sampleRate, (eS#[.i] + eL#[.i]) / sampleRate
    endfor
    Line width: 1
    @titleBox: 0.60, 7.70, .y1, .y2, "##Source to output## | source time upwards, 0 to " + fixed$(totalDur, 2) + " s | colour: voice"
    .y = .y2

    # === HIERARCHY ===
    if nMicroDeg > 0 or macro_ratio > 1
        .y1 = .y + 0.26
        .y2 = .y1 + 0.55
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, 0, 3
        Paint rectangle: .grey$, 0, outDur, 0, 3
        for .i from first#[1] to last#[1]
            .a = eOn#[.i] / sampleRate
            .z = .a + eL#[.i] / sampleRate
            @degreeColour: eDeg#[.i]
            Paint rectangle: if eMic#[.i] > 0 then degreeColour.s$ else "{0.90, 0.90, 0.92}" fi, .a + .pad, max(.a + 2 * .pad, .z - .pad), 0.12, 0.88
            Paint rectangle: degreeColour.s$, .a, .z, 1.12, 1.88
        endfor
        for .s to nSec
            .a = secStart#[.s] / sampleRate
            .z = if .s < nSec then secStart#[.s + 1] / sampleRate else outDur fi
            .b = ((blockOrder#[((.s - 1) mod nBlk) + 1] - 1) mod 4) + 1
            Paint rectangle: .bc$[.b], .a + .pad, .z - .pad, 2.12, 2.88
        endfor
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, 0, 3
        Colour: "Black"
        One mark left: 2.5, "no", "no", "no", "macro"
        One mark left: 1.5, "no", "no", "no", "meso"
        One mark left: 0.5, "no", "no", "no", "micro"
        @titleBox: 0.60, 7.70, .y1, .y2, "##Hierarchy## in voice 1 | sections, degrees, parts of the longest degrees"
        .y = .y2
    endif

    # === FORM, as measured in the event list ===
    if nSec > 1 and nVoi > 1 and original = 0
        .y1 = .y + 0.26
        .y2 = .y1 + 0.55
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, -0.03, 1.03
        Paint rectangle: .grey$, 0, outDur, -0.03, 1.03
        .big = max(1e-6, max(secNear#))
        for .q to 3
            Colour: if .q = 1 then "{0.85, 0.55, 0.10}" else if .q = 2 then "{0.25, 0.25, 0.35}" else "{0.80, 0.25, 0.25}" fi fi
            Line width: if .q = 1 then 1 else 1.8 fi
            for .s to nSec
                .a = secStart#[.s] / sampleRate
                .z = if .s < nSec then secStart#[.s + 1] / sampleRate else outDur fi
                .v = if .q = 1 then secTarget#[.s] else if .q = 2 then simil#[.s] else secNear#[.s] / .big fi fi
                Draw line: .a, .v, .z, .v
                if .s > 1
                    Draw line: .a, .v0, .a, .v
                endif
                .v0 = .v
            endfor
        endfor
        Line width: 1
        @titleBox: 0.60, 7.70, .y1, .y2, "##Form## | dark: likeness to voice 1 (share of equal places), red: distance of boundaries (1 = " + fixed$(.big * 1000, 0) + " ms), orange: " + if trajectory = 6 then "set change of the motif" else "set independence" fi
        .y = .y2
    endif

    # === OUTPUT ===
    if nResult > 0
        .y1 = .y + 0.26
        .y2 = .y1 + 0.60
        .pk = max(1e-6, finalPeak)
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outDur, -.pk, .pk
        Paint rectangle: .grey$, 0, outDur, -.pk, .pk
        for .q to min(2, if output = 2 then nResult else 2 fi)
            selectObject: result[if output = 2 then .q else 1 fi]
            .c = Get number of channels
            .one = Extract one channel: if output = 2 then 1 else min(.c, .q) fi
            Colour: if .q = 1 then "{0.22, 0.46, 0.82}" else "{0.80, 0.25, 0.25}" fi
            @panel: 6, 0.60, 7.70, .y1 + 0.30 * (.q - 1), .y1 + 0.30 * .q, 0, outDur, -.pk, .pk
            Draw: 0, 0, -.pk, .pk, "no", "Curve"
            removeObject: .one
        endfor
        @titleBox: 0.60, 7.70, .y1, .y2, "##Output## | " + if output = 2 then "voices 1 and 2" else if output = 3 then "channels 1 and 2" else "left and right" fi fi + " | peak " + fixed$(finalPeak, 2)
    endif
    @timeMarks: .y1, .y2, 0, outDur
    @panel: 7, 0.60, 7.70, .y2 + 0.17, .y2 + 0.31, 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", "Output time (s), same axis from the voices down"

    # === SUMMARY ===
    .y1 = .y2 + 0.42
    .y2 = .y1 + 0.62
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.02, "left", 0.80, "half", "##Scale##  " + string$(nDeg) + " degrees, ratio " + string$(expansion_ratio) + " | " + string$(nBlk) + " blocks, " + string$(nCyc) + " cycle(s) | slices " + fixed$(min(sL#) / sampleRate * 1000, 1) + " to " + fixed$(max(sL#) / sampleRate * 1000, 1) + " ms"
    @num: meanNear * 1000, 1
    Text: 0.02, "left", 0.50, "half", "##Counterpoint##  " + string$(nVoi) + " voice(s), " + if original then "opposite orders by duration" else relName$[relation] + " | " + realName$[material] + " | " + if strict then "strict" else "free" fi fi + " | nearest boundary " + num.s$ + " ms"
    Text: 0.02, "left", 0.20, "half", "##Output##  " + fixed$(totalDur, 3) + " \->  " + fixed$(outDur, 3) + " s | " + string$(nEv) + " events, at most " + string$(maxTogether) + " together | endings differ by " + string$(outSamples - min(vEnd#)) + " samples | seed " + string$(usedSeed)
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Select outer viewport: 0, 8, 0, .y2 + 0.10
    Font size: 10
    Colour: "Black"
endproc
