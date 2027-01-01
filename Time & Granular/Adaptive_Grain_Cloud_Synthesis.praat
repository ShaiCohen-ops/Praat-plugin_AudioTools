# ============================================================
# Praat AudioTools - Adaptive_Grain_Cloud_Synthesis.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.0 (2027) - morphology-driven granular composition
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Granular synthesis in which the source recording provides both the
#   material and the rules of its transformation. The local morphology of
#   the source governs grain duration, density, position scatter, pitch
#   scatter, reversal, source traversal and envelope. The composer can
#   preserve these relations, invert, exaggerate or abstract them, give
#   the cloud a memory, and let the relations evolve over time.
#
#   One engine, six layers:
#     1 acoustic analysis       local descriptors, channel by channel
#     2 morphology              robust normalized descriptor curves
#     3 mapping                 descriptor -> bounded parameter change
#     4 cloud behaviour         state with memory, accumulation, recall
#     5 formal organization     coupling and mapping over output time
#     6 granular realization    sample-accurate schedule and summation
#
#   Select one Sound (any number of channels). Run in Praat 6.1.38 to 7.0.
#
# Scheduling in one line:
#   grains per second = Density / (grain duration * (1 - Overlap))
#
# Changelog v1.0 (2027):
#   - ANALYSIS: the fixed 5 to 20 regions are replaced by a local grid
#     (default 30 ms window, 10 ms step) whose resolution does not depend
#     on the source duration. Descriptors: energy, spectral centroid,
#     spread and flux, harmonicity, activity, stability, novelty, and
#     their combination "change". Measured per channel as power, then
#     summed, so opposite phases cannot cancel.
#   - MAPPING: every adaptive parameter uses the same rule. A descriptor
#     gives a deviation between -1 and 1, which moves the parameter within
#     its range. Morphological_coupling scales all deviations; at 0 the
#     result is conventional granular synthesis.
#   - POSITION: grain duration, pitch scatter, reversal and envelope are
#     read at the position from which the grain is really taken. Density,
#     position scatter and reading speed follow the nominal position.
#   - MODES: Preservation, Inversion, Exaggeration, Abstraction, Memory,
#     Evolution: mapping profiles of one engine, not six engines.
#   - CLOUD STATE on a fixed time grid, so that memory lasts equally long
#     at any density. Accumulation and release; recall of earlier states.
#   - FORM: nine trajectories, read at the elapsed output time, move the
#     coupling or interpolate between two mapping profiles.
#   - TRAVERSAL: linear, morphology-weighted, stability dwelling, novelty
#     exploration, local recurrence, freeze; four boundary policies.
#   - SCHEDULER: onsets are the integral of a variable grain rate, rounded
#     to samples without accumulated drift.
#   - ASSEMBLY: each grain is added straight to one output buffer. The
#     track mechanism needed thousands of simultaneous objects; on long
#     sources it cut the density and then stopped at the object limit of
#     Praat. There is no track limit any more. The grain limit is now
#     adjustable, scales the whole density curve equally, and is reported.
#   - CHANNELS are preserved. All channels of a grain share every decision.
#     Previously the source was mixed to mono, and opposite-phase stereo
#     became silence.
#   - Random_seed; each grain draws its random numbers in a fixed order,
#     so a change of one parameter leaves the other choices alone.
#   - Cloud energy policy: natural, overlap compensation, stabilization.
#   - Spectral Freeze is renamed Granular Freeze: it holds the reading
#     position, not a spectrum. Its behaviour is the same.
#   - Conventional presets keep their parameters and schedule. Differences:
#     channels are kept, adaptive duration reads the local grid, and the
#     density is realized where v0.5.1 had to reduce it.
#   - Reverse_random (on/off) became Reverse_probability; on equals 0.5.
#
# Changelog v0.5.1:
#   - Library-aligned visualization: source, grain time map, output, summary
#   - Grain map shows source interval -> output interval for every scheduled grain
#   - Reverse grains are shown with downward mappings; DSP is unchanged
#   - Dynamic object names are display-sanitized for Praat Picture text
#
# Changelog v0.5:
#   - Density now controls the actual event rate: hop / density
#   - Sample-quantized scheduling prevents cumulative onset drift
#   - Track slots preserve exact grain onset times during concatenation
#   - Scheduler automatically relaxes density if track/grain safety caps require it
#   - Adaptive-duration flat-spectrum case now maps to neutral duration (1.0x)
#   - Spectral Freeze preset freezes the source read pointer at the midpoint
#   - Time Stretch preset retuned for the new density semantics
#   - Pitch scatter is limited to +/-3 sigma for bounded scheduling
#   - Safer parameter validation, edge handling, normalization and fades
#   - ID-based mixing replaces fragile object-name formula references
#
# Changelog v0.4:
#   - Hop-based grain scheduling and track offsets
#   - Interleaved tracks: grain g -> track ((g-1) mod N)+1
#   - Source read pointer wraps for stretch/compress presets
#   - Empty-track guard, mix headroom, clearer info
# Changelog v0.3:
#   - FAST: Multi-track approach (concatenate then sum)
# ============================================================

form Adaptive Grain Cloud Synthesis
    optionmenu Preset 1
        option Custom
        option Dense Cloud
        option Sparse Cloud
        option Micro-Grains
        option Long Grains
        option Granular Freeze
        option Rhythmic Scatter
        option Chaotic Swarm
        option Time Stretch 2x
        option Time Compress 0.5x
        option Morphology: Revealing the Source
        option Morphology: Morphological Fragmentation
        option Morphology: Coherent Cloud
        option Morphology: Inverted Morphology
        option Morphology: Exaggerated Morphology
        option Morphology: Accumulating Matter
        option Morphology: Dispersing Matter
        option Morphology: Gestural Swarm
        option Morphology: Morphological Suspension
        option Morphology: Morphological Memory
        option Morphology: Abstract Identity
        option Morphology: Continuity to Fragmentation
        option Morphology: Departure and Return
        option Morphology: Evolving Matter
    optionmenu Compositional_mode 1
        option Morphological Preservation
        option Morphological Inversion
        option Morphological Exaggeration
        option Morphological Abstraction
        option Morphological Memory
        option Morphological Evolution
    real Morphological_coupling_(0-1) 0.0
    real Cloud_memory_(0-1) 0.0
    optionmenu Formal_trajectory 1
        option Stationary
        option Increasing Coupling
        option Decreasing Coupling
        option Preservation to Abstraction
        option Abstraction to Preservation
        option Departure and Return
        option Inverted Arch
        option Cyclic Evolution
        option Episodic Transformation
    positive Grain_size_ms 50
    real Grain_overlap_(0-0.9) 0.5
    positive Density 2.0
    real Position_scatter_(0-1) 0.2
    real Pitch_scatter_semitones 0.0
    real Reverse_probability_(0-1) 0.0
    boolean Adaptive_duration_by_centroid 1
    positive Output_duration_factor 1.0
    optionmenu Source_traversal 1
        option Linear
        option Morphology-weighted
        option Stability dwelling
        option Novelty exploration
        option Local recurrence
        option Freeze at midpoint
    positive Traversal_speed 1.0
    optionmenu Channels 1
        option Preserve source channels
        option Mono mix
    optionmenu Cloud_energy 1
        option Natural accumulation
        option Overlap compensation
        option Energy stabilization
    integer Random_seed 0
    boolean Open_advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object"
endif
original = selected("Sound")
original_name$ = selected$("Sound")

# ============================================================
# SETTINGS
# ============================================================
# Fixed limits of the conventional engine (v0.5.1)
minEventHop_s = 0.001
positionScatterScale = 0.15
adaptiveMinMult = 0.6
adaptiveMaxMult = 1.4
pitchSigmaLimit = 3.0
pitchHardLimit_semitones = 24.0

presetName$[1] = "Custom"
presetName$[2] = "Dense Cloud"
presetName$[3] = "Sparse Cloud"
presetName$[4] = "Micro-Grains"
presetName$[5] = "Long Grains"
presetName$[6] = "Granular Freeze"
presetName$[7] = "Rhythmic Scatter"
presetName$[8] = "Chaotic Swarm"
presetName$[9] = "Time Stretch 2x"
presetName$[10] = "Time Compress 0.5x"
presetName$[11] = "Revealing the Source"
presetName$[12] = "Morphological Fragmentation"
presetName$[13] = "Coherent Cloud"
presetName$[14] = "Inverted Morphology"
presetName$[15] = "Exaggerated Morphology"
presetName$[16] = "Accumulating Matter"
presetName$[17] = "Dispersing Matter"
presetName$[18] = "Gestural Swarm"
presetName$[19] = "Morphological Suspension"
presetName$[20] = "Morphological Memory"
presetName$[21] = "Abstract Identity"
presetName$[22] = "Continuity to Fragmentation"
presetName$[23] = "Departure and Return"
presetName$[24] = "Evolving Matter"
modeName$[1] = "Morphological Preservation"
modeName$[2] = "Morphological Inversion"
modeName$[3] = "Morphological Exaggeration"
modeName$[4] = "Morphological Abstraction"
modeName$[5] = "Morphological Memory"
modeName$[6] = "Morphological Evolution"
trajName$[1] = "Stationary"
trajName$[2] = "Increasing Coupling"
trajName$[3] = "Decreasing Coupling"
trajName$[4] = "Preservation to Abstraction"
trajName$[5] = "Abstraction to Preservation"
trajName$[6] = "Departure and Return"
trajName$[7] = "Inverted Arch"
trajName$[8] = "Cyclic Evolution"
trajName$[9] = "Episodic Transformation"
travName$[1] = "linear"
travName$[2] = "morphology-weighted"
travName$[3] = "stability dwelling"
travName$[4] = "novelty exploration"
travName$[5] = "local recurrence"
travName$[6] = "freeze at midpoint"
boundName$[1] = "automatic"
boundName$[2] = "stop"
boundName$[3] = "clamp"
boundName$[4] = "wrap"
boundName$[5] = "reflect"
energyName$[1] = "natural accumulation"
energyName$[2] = "overlap compensation"
energyName$[3] = "energy stabilization"
# Descriptors (layer 2)
nDesc = 9
descName$[1] = "Energy"
descName$[2] = "Centroid"
descName$[3] = "Spread"
descName$[4] = "Flux"
descName$[5] = "Harmonicity"
descName$[6] = "Activity"
descName$[7] = "Stability"
descName$[8] = "Novelty"
descName$[9] = "Change"
# Adaptive parameters (layer 3)
nPar = 7
parName$[1] = "Duration"
parName$[2] = "Density"
parName$[3] = "Position scatter"
parName$[4] = "Pitch scatter"
parName$[5] = "Reversal"
parName$[6] = "Traversal speed"
parName$[7] = "Attack sharpness"
# Mapping profiles
profName$[1] = "Preservation"
profName$[2] = "Inversion"
profName$[3] = "Exaggeration"
profName$[4] = "Abstraction"
profName$[5] = "Coherent"
profName$[6] = "Fragmented"
profName$[7] = "Custom mapping"

nNotes = 0
formMode = compositional_mode
formCoupling = morphological_coupling
formMemory = cloud_memory
formTraj = formal_trajectory
formGrain = grain_size_ms
formOverlap = grain_overlap
formDensity = density
formPos = position_scatter
formPitch = pitch_scatter_semitones
formReverse = reverse_probability
formAdaptive = adaptive_duration_by_centroid
formFactor = output_duration_factor
formTrav = source_traversal
formSpeed = traversal_speed
@standards: 0

if open_advanced_settings
    repeat
        beginPause: "Advanced 1/3: analysis"
            comment: "Local analysis grid"
            positive: "Analysis_window_ms", string$(analysis_window_ms)
            positive: "Analysis_step_ms", string$(analysis_step_ms)
            real: "Descriptor_smoothing_ms", string$(descriptor_smoothing_ms)
            positive: "Morphological_scale_ms", string$(morphological_scale_ms)
            comment: "Normalization: outer percentiles ignored on each side"
            real: "Percentile_trim", string$(percentile_trim)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 1
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 2/3: mapping (" + profName$[profileA] + ")"
            comment: "Strength -1 to 1. The sign is the direction; 0 switches the mapping off."
            for p to nPar
                if p = 6
                    comment: "Traversal speed acts only with Morphology-weighted traversal"
                endif
                optionmenu: "Descriptor_" + string$(p), mapDesc[profileA, p]
                for k to nDesc
                    option: parName$[p] + ": " + descName$[k]
                endfor
                real: "Strength_" + string$(p), string$(mapStr[profileA, p])
            endfor
            comment: "Largest change at full deviation (factor)"
            positive: "Duration_range", string$(duration_range)
            positive: "Density_range", string$(density_range)
            positive: "Scatter_range", string$(scatter_range)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 2
        else
            @readMapping
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 3/3: behaviour, form, traversal"
            comment: "Cloud memory and behaviour"
            positive: "Memory_time_s", string$(memory_time_s)
            real: "State_recall", string$(state_recall)
            real: "Accumulation", string$(accumulation)
            positive: "Accumulation_time_s", string$(accumulation_time_s)
            positive: "Release_time_s", string$(release_time_s)
            comment: "Form (2, 3, 7, 8: lowest coupling; 8, 9: cycles)"
            real: "Lowest_coupling", string$(lowest_coupling)
            natural: "Cycles", string$(cycles)
            comment: "Traversal"
            optionmenu: "Boundary", boundary
                option: "Automatic"
                option: "Stop"
                option: "Clamp"
                option: "Wrap"
                option: "Reflect"
            optionmenu: "Scatter_scope", scatter_scope
                option: "Relative to the source duration"
                option: "Local (1 = one second)"
            real: "Recurrence_probability", string$(recurrence_probability)
            comment: "Limits and output"
            natural: "Maximum_grains", string$(maximum_grains)
            boolean: "Keep_event_table", keep_event_table
        clicked = endPause: "Cancel", "Standards", "Synthesize", 3, 1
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
@prepareSource
timer = stopwatch
@analyseSource
@describeMorphology
@buildMappings
timeAnalysis = stopwatch
@runCloud
@scheduleGrains
timeSchedule = stopwatch
@renderGrains
@finishOutput
timeSynthesis = stopwatch
if keep_event_table
    @makeEventTable
endif
@report
if draw_visualization
    @drawCloud
endif
removeObject: source
random_initializeSafelyAndUnpredictably()
selectObject: output
if play_result
    Play
endif

# ============================================================
# STANDARDS AND PRESETS
# ============================================================

# .page 0 = everything, 1 to 3 = one dialog
procedure standards: .page
    if .page = 0 or .page = 1
        analysis_window_ms = 30
        analysis_step_ms = 10
        descriptor_smoothing_ms = 50
        morphological_scale_ms = 250
        percentile_trim = 5
    endif
    if .page = 0 or .page = 2
        duration_range = 2.5
        density_range = 4
        scatter_range = 4
        @profiles
    endif
    if .page = 0 or .page = 3
        memory_time_s = 1.5
        state_recall = 0
        accumulation = 0
        accumulation_time_s = 2
        release_time_s = 2
        lowest_coupling = 0
        cycles = 2
        boundary = 1
        scatter_scope = 1
        recurrence_probability = 0.6
        maximum_grains = 40000
        keep_event_table = 0
    endif
    @applyPreset
endproc

# Mapping profiles: descriptor and signed strength for each parameter,
# plus a constant part (bias) that does not depend on the morphology.
# Inversion and Exaggeration are derived from Preservation, so the
# modes differ in the mapping and in nothing else.
procedure profiles
    for .f to 7
        for .p to nPar
            mapBias[.f, .p] = 0
        endfor
    endfor
    # 1 Preservation: stable -> longer, energetic -> denser, changing ->
    #   wider scatter, periodic -> coherent pitch, changing -> sharper
    @profileRow: 1, 1, 7, 0.7
    @profileRow: 1, 2, 1, 0.5
    @profileRow: 1, 3, 9, 0.5
    @profileRow: 1, 4, 5, -0.6
    @profileRow: 1, 5, 9, 0
    @profileRow: 1, 6, 7, -0.5
    @profileRow: 1, 7, 6, 0.6
    # 2 Inversion: every relation in the opposite direction
    # 3 Exaggeration: stronger and steeper (see shapeValue)
    for .p to nPar
        mapDesc[2, .p] = mapDesc[1, .p]
        mapStr[2, .p] = -mapStr[1, .p]
        mapDesc[3, .p] = mapDesc[1, .p]
        mapStr[3, .p] = max(-1, min(1, 1.6 * mapStr[1, .p]))
    endfor
    # 4 Abstraction: descriptors organize dimensions they do not describe
    @profileRow: 4, 1, 4, -0.9
    @profileRow: 4, 2, 1, 1
    @profileRow: 4, 3, 8, 0.9
    @profileRow: 4, 4, 3, 0.8
    @profileRow: 4, 5, 8, 0.8
    @profileRow: 4, 6, 7, -0.9
    @profileRow: 4, 7, 2, 0.7
    # 5 Coherent: long, concentrated, little dependence on detail
    @profileRow: 5, 1, 7, 0.3
    @profileRow: 5, 2, 1, 0.2
    @profileRow: 5, 3, 9, 0.2
    @profileRow: 5, 4, 5, -0.3
    @profileRow: 5, 5, 9, 0
    @profileRow: 5, 6, 7, -0.3
    @profileRow: 5, 7, 6, 0
    mapBias[5, 1] = 0.5
    mapBias[5, 3] = -0.6
    mapBias[5, 4] = -0.6
    # 6 Fragmented: short, dispersed, driven by change
    @profileRow: 6, 1, 9, -0.5
    @profileRow: 6, 2, 9, 0.5
    @profileRow: 6, 3, 8, 0.4
    @profileRow: 6, 4, 9, 0.4
    @profileRow: 6, 5, 8, 0.3
    @profileRow: 6, 6, 7, 0.5
    @profileRow: 6, 7, 6, 0.5
    mapBias[6, 1] = -0.5
    mapBias[6, 3] = 0.6
    mapBias[6, 4] = 0.3
    mapBias[6, 5] = 0.3
    mapBias[6, 7] = 0.3
    # 7 Custom: starts as Preservation
    for .p to nPar
        mapDesc[7, .p] = mapDesc[1, .p]
        mapStr[7, .p] = mapStr[1, .p]
    endfor
endproc

procedure profileRow: .f, .p, .d, .s
    mapDesc[.f, .p] = .d
    mapStr[.f, .p] = .s
endproc

procedure readMapping
    .changed = 0
    for p to nPar
        .p = p
        .d = descriptor_'p'
        .s = strength_'p'
        if .d <> mapDesc[profileA, .p] or .s <> mapStr[profileA, .p]
            .changed = 1
        endif
        .nd[.p] = .d
        .ns[.p] = .s
    endfor
    if .changed
        for .p to nPar
            mapDesc[7, .p] = .nd[.p]
            mapStr[7, .p] = max(-1, min(1, .ns[.p]))
            mapBias[7, .p] = mapBias[profileA, .p]
        endfor
        if profileA = 3
            customSteep = 1
        endif
        if profileB = profileA
            profileB = 7
        endif
        profileA = 7
    endif
endproc

procedure applyPreset
    customSteep = 0
    compositional_mode = formMode
    morphological_coupling = formCoupling
    cloud_memory = formMemory
    formal_trajectory = formTraj
    grain_size_ms = formGrain
    grain_overlap = formOverlap
    density = formDensity
    position_scatter = formPos
    pitch_scatter_semitones = formPitch
    reverse_probability = formReverse
    adaptive_duration = formAdaptive
    output_duration_factor = formFactor
    source_traversal = formTrav
    traversal_speed = formSpeed
    .a = 0
    .b = 0

    if preset > 1 and preset <= 10
        # Conventional presets (v0.5.1): no morphology-driven mapping
        morphological_coupling = 0
        cloud_memory = 0
        formal_trajectory = 1
        source_traversal = 1
        traversal_speed = 1
    endif
    if preset > 10
        # Morphology presets: duration factor, channels, energy policy,
        # seed, drawing and playback stay as chosen in the form.
        adaptive_duration = 0
        formal_trajectory = 1
        source_traversal = 1
        traversal_speed = 1
        scatter_scope = 2
        reverse_probability = 0
    endif

    if preset = 2
        @material: 40, 0.7, 3.0, 0.1, 0, 0
        adaptive_duration = 1
        output_duration_factor = 1.0
    elsif preset = 3
        @material: 100, 0.4, 0.5, 0.3, 0.5, 0.5
        adaptive_duration = 1
        output_duration_factor = 1.0
    elsif preset = 4
        @material: 10, 0.5, 5.0, 0.1, 1.0, 0
        adaptive_duration = 0
        output_duration_factor = 1.0
    elsif preset = 5
        @material: 200, 0.8, 1.5, 0.05, 0, 0
        adaptive_duration = 1
        output_duration_factor = 1.0
    elsif preset = 6
        @material: 80, 0.9, 2.0, 0, 0, 0
        adaptive_duration = 0
        output_duration_factor = 2.0
        source_traversal = 6
    elsif preset = 7
        @material: 30, 0, 2.0, 0.5, 0.2, 0
        adaptive_duration = 0
        output_duration_factor = 1.0
    elsif preset = 8
        @material: 25, 0.6, 4.0, 0.8, 2.0, 0.5
        adaptive_duration = 1
        output_duration_factor = 1.5
    elsif preset = 9
        @material: 60, 0.75, 1.0, 0, 0, 0
        adaptive_duration = 1
        output_duration_factor = 2.0
    elsif preset = 10
        @material: 40, 0.7, 1.0, 0, 0, 0
        adaptive_duration = 1
        output_duration_factor = 0.5
    elsif preset = 11
        # Revealing the Source
        @material: 60, 0.5, 2, 0.04, 0, 0
        @behaviour: 1, 0.6, 0.2, 1
    elsif preset = 12
        # Morphological Fragmentation: change cuts, multiplies, scatters
        @material: 60, 0.5, 1.5, 0.08, 0.3, 0
        @behaviour: 1, 1, 0.1, 1
        .a = 7
        @profileRow: 7, 1, 9, -1
        @profileRow: 7, 2, 9, 0.9
        @profileRow: 7, 3, 9, 0.6
        @profileRow: 7, 4, 9, 0.4
        @profileRow: 7, 5, 8, 0.3
        @profileRow: 7, 7, 6, 0.9
    elsif preset = 13
        # Coherent Cloud
        @material: 160, 0.75, 1.2, 0.04, 0.1, 0
        @behaviour: 1, 0.8, 0.8, 1
        .a = 5
        memory_time_s = 3
    elsif preset = 14
        # Inverted Morphology (same material as Exaggerated)
        @material: 70, 0.5, 1.5, 0.1, 0.4, 0
        @behaviour: 2, 1, 0.1, 1
    elsif preset = 15
        # Exaggerated Morphology
        @material: 70, 0.5, 1.5, 0.1, 0.4, 0
        @behaviour: 3, 1, 0.1, 1
    elsif preset = 16
        # Accumulating Matter: activity charges the cloud, calm releases it
        @material: 50, 0.5, 0.8, 0.08, 0.2, 0
        @behaviour: 5, 0.7, 0.6, 1
        accumulation = 1
        accumulation_time_s = 2.5
        release_time_s = 2
    elsif preset = 17
        # Dispersing Matter: fragmentation and dispersion grow with time
        @material: 90, 0.6, 1.5, 0.08, 0.3, 0
        @behaviour: 1, 1, 0.3, 2
        .a = 6
    elsif preset = 18
        # Gestural Swarm: micro-grains gather where something new happens
        @material: 14, 0.4, 2, 0.05, 0.6, 0
        @behaviour: 1, 1, 0.1, 1
        .a = 7
        @profileRow: 7, 1, 4, -0.4
        @profileRow: 7, 2, 8, 1
        @profileRow: 7, 3, 8, 0.7
        @profileRow: 7, 4, 8, 0.6
        @profileRow: 7, 7, 6, 0.8
    elsif preset = 19
        # Morphological Suspension: slow reading that rests in stability
        @material: 150, 0.8, 1.5, 0.05, 0, 0
        @behaviour: 1, 1, 0.5, 1
        source_traversal = 3
        traversal_speed = 0.5
    elsif preset = 20
        # Morphological Memory: slow states that return
        @material: 80, 0.5, 1.5, 0.08, 0.3, 0
        @behaviour: 5, 1, 0.95, 1
        memory_time_s = 4
        state_recall = 0.5
    elsif preset = 21
        # Abstract Identity
        @material: 60, 0.5, 2, 0.4, 1.5, 0.2
        @behaviour: 4, 1, 0.2, 1
        source_traversal = 2
    elsif preset = 22
        # Continuity to Fragmentation
        @material: 110, 0.6, 1.5, 0.08, 0.4, 0
        @behaviour: 1, 1, 0.3, 4
        .a = 5
        .b = 6
    elsif preset = 23
        # Departure and Return
        @material: 70, 0.5, 2, 0.1, 0.5, 0
        @behaviour: 4, 1, 0.2, 6
        source_traversal = 2
    elsif preset = 24
        # Evolving Matter: everything interacts
        @material: 80, 0.5, 1.5, 0.1, 0.4, 0
        @behaviour: 6, 0.9, 0.5, 8
        source_traversal = 2
        accumulation = 0.5
    endif

    # Which two mapping profiles are in play? A is the start (or the only
    # one), B the other pole of trajectories 4, 5, 6, 9 and of Evolution.
    profileA = if compositional_mode <= 4 then compositional_mode else 1 fi
    profileB = if compositional_mode >= 2 and compositional_mode <= 4 then compositional_mode else 4 fi
    if formal_trajectory = 4 or formal_trajectory = 5 or formal_trajectory = 6 or formal_trajectory = 9 or compositional_mode = 6
        profileA = 1
    endif
    if formal_trajectory = 4 or formal_trajectory = 5
        profileB = 4
    endif
    if .a > 0
        profileA = .a
    endif
    if .b > 0
        profileB = .b
    endif
endproc

procedure material: .g, .o, .d, .pos, .pit, .rev
    grain_size_ms = .g
    grain_overlap = .o
    density = .d
    position_scatter = .pos
    pitch_scatter_semitones = .pit
    reverse_probability = .rev
endproc

procedure behaviour: .mode, .c, .m, .t
    compositional_mode = .mode
    morphological_coupling = .c
    cloud_memory = .m
    formal_trajectory = .t
endproc

procedure note: .s$
    nNotes = nNotes + 1
    note$[nNotes] = .s$
endproc

procedure clampTo: .name$, .x, .lo, .hi
    .v = min(.hi, max(.lo, .x))
    if .v <> .x
        @note: .name$ + " was outside its range and was set to " + string$(.v) + "."
    endif
endproc

procedure checkSettings
    # Same rules as v0.5.1 for the conventional parameters
    if grain_overlap < 0 or grain_overlap > 0.9
        exitScript: "Grain overlap must be between 0 and 0.9"
    endif
    if pitch_scatter_semitones < 0
        exitScript: "Pitch scatter must be zero or positive"
    endif
    if position_scatter < 0 or position_scatter > 1
        exitScript: "Position scatter must be between 0 and 1"
    endif
    if reverse_probability < 0 or reverse_probability > 1
        exitScript: "Reverse probability must be between 0 and 1"
    endif
    if random_seed < 0
        exitScript: "Random_seed must be 0 or a positive integer"
    endif
    @clampTo: "Morphological_coupling", morphological_coupling, 0, 1
    morphological_coupling = clampTo.v
    @clampTo: "Cloud_memory", cloud_memory, 0, 1
    cloud_memory = clampTo.v
    @clampTo: "Lowest_coupling", lowest_coupling, 0, morphological_coupling
    lowest_coupling = clampTo.v
    @clampTo: "State_recall", state_recall, 0, 1
    state_recall = clampTo.v
    @clampTo: "Accumulation", accumulation, 0, 1
    accumulation = clampTo.v
    @clampTo: "Recurrence_probability", recurrence_probability, 0, 1
    recurrence_probability = clampTo.v
    @clampTo: "Percentile_trim", percentile_trim, 0, 25
    percentile_trim = clampTo.v
    @clampTo: "Analysis_window_ms", analysis_window_ms, 5, 200
    analysis_window_ms = clampTo.v
    @clampTo: "Analysis_step_ms", analysis_step_ms, 2, 100
    analysis_step_ms = clampTo.v
    @clampTo: "Descriptor_smoothing_ms", descriptor_smoothing_ms, 0, 2000
    descriptor_smoothing_ms = clampTo.v
    @clampTo: "Morphological_scale_ms", morphological_scale_ms, 30, 10000
    morphological_scale_ms = clampTo.v
    @clampTo: "Duration_range", duration_range, 1, 10
    duration_range = clampTo.v
    @clampTo: "Density_range", density_range, 1, 20
    density_range = clampTo.v
    @clampTo: "Scatter_range", scatter_range, 1, 20
    scatter_range = clampTo.v
    @clampTo: "Traversal_speed", traversal_speed, 0.001, 100
    traversal_speed = clampTo.v
    if compositional_mode = 5 and morphological_coupling > 0 and cloud_memory < 0.5
        cloud_memory = 0.8
        @note: "Morphological Memory needs a cloud memory: 0.80 was used."
    endif
    trajectory = formal_trajectory
    if compositional_mode = 6 and trajectory = 1 and morphological_coupling > 0
        trajectory = 6
        @note: "Morphological Evolution needs a trajectory: Departure and Return was used instead of Stationary."
    endif
    usesCloud = if morphological_coupling > 0 then 1 else 0 fi
    twoProfiles = if trajectory = 4 or trajectory = 5 or trajectory = 6 or trajectory = 9 or compositional_mode = 6 then 1 else 0 fi
    if usesCloud = 0
        if formal_trajectory > 1 or cloud_memory > 0 or accumulation > 0 or compositional_mode > 1
            @note: "Morphological coupling is 0: mode, memory, accumulation and trajectory have no effect."
        endif
        if source_traversal >= 2 and source_traversal <= 5
            @note: "Morphological coupling is 0: the source is read linearly."
        endif
    endif
    boundaryUsed = boundary
    if boundary = 1
        boundaryUsed = if source_traversal = 1 then 4 else 5 fi
    endif
    usedSeed = random_seed
    if random_seed = 0
        usedSeed = randomInteger(1, 999999)
    endif
    random_initializeWithSeedUnsafelyButPredictably(usedSeed)
    # Random numbers of the cloud level, apart from those of the grains
    cloudRandom# = zero#(4000)
    for .i to 4000
        cloudRandom#[.i] = randomUniform(0, 1)
    endfor
endproc

# ============================================================
# LAYER 1: SOURCE ACOUSTIC ANALYSIS
# ============================================================
procedure prepareSource
    selectObject: original
    sourceChannels = Get number of channels
    if channels = 2 and sourceChannels > 1
        source = Convert to mono
    else
        source = Copy: "grain_source"
    endif
    nch = Get number of channels
    sourceStart = Get start time
    sourceEnd = Get end time
    sourceDuration = Get total duration
    sampleRate = Get sampling frequency
    sourceSamples = Get number of samples
    sourcePeak = Get absolute extremum: 0, 0, "None"
    if nch < sourceChannels
        selectObject: original
        .peak = Get absolute extremum: 0, 0, "None"
        if sourcePeak < 0.001 * .peak
            @note: "The channels cancel each other in the mono mix. Use Preserve source channels."
        endif
    endif

    grainDurBase = grain_size_ms / 1000
    if sourceDuration < grainDurBase
        removeObject: source
        exitScript: "Sound is shorter than grain size"
    endif
    if round(grainDurBase * sampleRate) < 1
        removeObject: source
        exitScript: "Grain size is shorter than one sample at this sampling frequency"
    endif
    outputSamples = max(1, round(sourceSamples * output_duration_factor))
    outputDuration = outputSamples / sampleRate
    maxSourcePos = max(sourceStart, sourceEnd - grainDurBase)
    readSpan = maxSourcePos - sourceStart
endproc

# One pass over the source. Power spectra are taken channel by channel and
# added, so that phase relations between channels do not matter. Long
# sources are read in blocks of 30 s to bound the memory.
procedure analyseSource
    needAnalysis = 0
    if usesCloud or adaptive_duration
        needAnalysis = 1
    endif
    stepS = analysis_step_ms / 1000
    winS = analysis_window_ms / 1000
    nF = max(1, floor(sourceDuration / stepS))
    raw## = zero##(5, nF)
    isActive# = zero#(nF)
    if needAnalysis
        .fMax = min(16000, sampleRate / 2)
        .lag = max(1, round(winS / 2 / stepS))
        .pad = max(0.05, 2 * winS + .lag * stepS)
        .perBlock = max(1, round(30 / stepS))
        for .b to ceiling(nF / .perBlock)
            .f0 = (.b - 1) * .perBlock
            .f1 = min(nF, .b * .perBlock)
            .t0 = sourceStart + .f0 * stepS - .pad
            .t1 = sourceStart + .f1 * stepS + .pad
            for .c to nch
                selectObject: source
                .one = Extract one channel: .c
                .part = Extract part: .t0, .t1, "rectangular", 1, "yes"
                .spec = noprogress To Spectrogram: winS, .fMax, stepS, 50, "Gaussian"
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
            # Praat may widen a very short step for a long window
            .lag = max(1, round(winS / 2 / .dx))
            .one# = zero#(.rows) + 1
            .fr# = zero#(.rows)
            for .r to .rows
                .fr#[.r] = .y1 + (.r - 1) * .dy
            endfor
            grainTot# = mul#(.one#, .p##)
            .m1# = mul#(.fr#, .p##)
            .m2# = mul#(.fr# * .fr#, .p##)
            # flux: distance between the unit-energy spectra of this frame
            # and of the frame half a window earlier (0 = same, 1 = disjoint)
            .a = Create simple Matrix from values: "grain_spec", .p##
            Formula: "if grainTot#[col] > 1e-20 then sqrt(self / grainTot#[col]) else 0 fi"
            .d = Copy: "grain_flux"
            Formula: "if col <= " + string$(.lag) + " then 0 else (object[" + string$(.a) + ", row, col] - object[" + string$(.a) + ", row, col - " + string$(.lag) + "]) ^ 2 fi"
            .v## = Get all values
            .fx# = mul#(.one#, .v##)
            removeObject: .a, .d
            for .f from .f0 + 1 to .f1
                .t = sourceStart + (.f - 0.5) * stepS
                .c = min(.cols, max(1, round((.t - .x1) / .dx + 1e-6) + 1))
                .e = grainTot#[.c]
                raw##[1, .f] = 10 * log10(.e / nch + 1e-20)
                if .e > 1e-20
                    .mu = .m1#[.c] / .e
                    raw##[2, .f] = .mu
                    raw##[3, .f] = sqrt(max(0, .m2#[.c] / .e - .mu ^ 2))
                    raw##[4, .f] = sqrt(min(1, .fx#[.c] / 2))
                endif
            endfor
        endfor
        # Harmonicity of the strongest channel, as the share of periodic
        # energy (0 to 1). Silent and aperiodic frames give 0, never -200.
        .best = -1
        for .c to nch
            selectObject: source
            .one = Extract one channel: .c
            .x = Get root-mean-square: 0, 0
            if .x > .best
                .best = .x
                .ch = .c
            endif
            removeObject: .one
        endfor
        if usesCloud and sourceDuration >= 0.1
            selectObject: source
            .one = Extract one channel: .ch
            if sampleRate > 16000
                .low = Resample: 16000, 1
                removeObject: .one
                .one = .low
            endif
            .h = noprogress To Harmonicity (cc): max(0.01, stepS), 75, 0.1, 1
            for .f to nF
                .x = Get value at time: sourceStart + (.f - 0.5) * stepS, "nearest"
                if .x <> undefined
                    if .x > -100
                        raw##[5, .f] = 1 / (1 + 10 ^ (-.x / 10))
                    endif
                endif
            endfor
            removeObject: .one, .h
        endif
    endif
endproc

# ============================================================
# LAYER 2: CONTINUOUS MORPHOLOGICAL REPRESENTATION
# Every descriptor becomes a curve between 0 and 1. These are relative
# acoustic measurements within this source, not perceptual quantities.
#   silent frames           energy 0, all others neutral (0.5)
#   too little variation    the whole descriptor is neutral (0.5)
#   outliers                clipped at the outer percentiles
#   undefined, unpitched    harmonicity 0 (no periodic energy found)
# ============================================================
procedure describeMorphology
    desc## = zero##(nDesc, nF) + 0.5
    for .d to nDesc
        flat[.d] = 1
        lowD[.d] = undefined
        highD[.d] = undefined
    endfor
    nActive = 0
    if needAnalysis
        .top = -1000
        for .f to nF
            .top = max(.top, raw##[1, .f])
        endfor
        for .f to nF
            if raw##[1, .f] > .top - 50 and raw##[1, .f] > -130
                isActive#[.f] = 1
                nActive = nActive + 1
            endif
        endfor
        if nActive = 0
            @note: "The source is silent: all descriptors are neutral."
        endif
        # Smallest range that counts as variation (dB, Hz, Hz, 0-1, 0-1)
        .least[1] = 3
        .least[2] = 100
        .least[3] = 60
        .least[4] = 0.05
        .least[5] = 0.1
        for .d to 5
            .x# = zero#(nF)
            for .f to nF
                .x#[.f] = raw##[.d, .f]
            endfor
            @smoothCurve: .x#, descriptor_smoothing_ms / 1000
            @normalizeCurve: smoothCurve.y#, .least[.d], .d
        endfor
        # 6 Activity: rate of change over about 50 ms, all descriptors
        .w = max(1, round(0.025 / stepS))
        .x# = zero#(nF)
        for .f to nF
            .a = max(1, .f - .w)
            .b = min(nF, .f + .w)
            .s = 0
            for .d to 5
                .s = .s + (desc##[.d, .b] - desc##[.d, .a]) ^ 2
            endfor
            .x#[.f] = sqrt(.s / 5) / max(1, .b - .a)
        endfor
        @smoothCurve: .x#, descriptor_smoothing_ms / 1000
        @normalizeCurve: smoothCurve.y#, 0.02 * stepS / 0.05, 6
        # 7 Stability: smallness of the spread of all descriptors within
        #   the morphological scale, before and after this moment
        # 8 Novelty: distance of the present (50 ms) from the mean of the
        #   preceding context (twice the scale). It looks back only and
        #   over a far longer time than flux.
        .half = max(1, round(morphological_scale_ms / 2000 / stepS))
        .back = max(2, round(2 * morphological_scale_ms / 1000 / stepS))
        .now = max(1, round(0.05 / stepS))
        .stab# = zero#(nF)
        .nov# = zero#(nF)
        for .d to 5
            .c1# = zero#(nF + 1)
            .c2# = zero#(nF + 1)
            for .f to nF
                .v = desc##[.d, .f]
                .c1#[.f + 1] = .c1#[.f] + .v
                .c2#[.f + 1] = .c2#[.f] + .v * .v
            endfor
            for .f to nF
                .a = max(1, .f - .half)
                .b = min(nF, .f + .half)
                .n = .b - .a + 1
                .m = (.c1#[.b + 1] - .c1#[.a]) / .n
                .stab#[.f] = .stab#[.f] + max(0, (.c2#[.b + 1] - .c2#[.a]) / .n - .m * .m)
                if .f > 1
                    .a = max(1, .f - .back)
                    .m = (.c1#[.f] - .c1#[.a]) / (.f - .a)
                    .b = min(nF, .f + .now - 1)
                    .nov#[.f] = .nov#[.f] + ((.c1#[.b + 1] - .c1#[.f]) / (.b - .f + 1) - .m) ^ 2
                endif
            endfor
        endfor
        for .f to nF
            .stab#[.f] = -sqrt(.stab#[.f] / 5)
            .nov#[.f] = sqrt(.nov#[.f] / 5)
        endfor
        @normalizeCurve: .stab#, 0.05, 7
        @normalizeCurve: .nov#, 0.05, 8
        # 9 Change: the combined view of 4, 6, 7 and 8
        for .f to nF
            desc##[9, .f] = (desc##[4, .f] + desc##[6, .f] + desc##[8, .f] + 1 - desc##[7, .f]) / 4
        endfor
        if flat[4] = 0 or flat[6] = 0 or flat[7] = 0 or flat[8] = 0
            flat[9] = 0
        endif
    endif
endproc

# Analytical smoothing (moving average). This removes measurement jitter;
# the memory of the cloud is a different mechanism (see runCloud).
procedure smoothCurve: .x#, .len
    .n = size(.x#)
    .y# = .x#
    .h = round(.len / stepS / 2)
    if .h > 0
        .c# = zero#(.n + 1)
        .k# = zero#(.n + 1)
        for .i to .n
            .c#[.i + 1] = .c#[.i] + .x#[.i] * isActive#[.i]
            .k#[.i + 1] = .k#[.i] + isActive#[.i]
        endfor
        for .i to .n
            .a = max(1, .i - .h)
            .b = min(.n, .i + .h)
            .m = .k#[.b + 1] - .k#[.a]
            if .m > 0 and isActive#[.i] > 0
                .y#[.i] = (.c#[.b + 1] - .c#[.a]) / .m
            endif
        endfor
    endif
endproc

procedure normalizeCurve: .x#, .least, .d
    .n = size(.x#)
    if nActive > 0
        .s# = zero#(nActive)
        .k = 0
        for .i to .n
            if isActive#[.i] > 0
                .k = .k + 1
                .s#[.k] = .x#[.i]
            endif
        endfor
        .s# = sort#(.s#)
        .lo = .s#[max(1, round(percentile_trim / 100 * nActive))]
        .hi = .s#[min(nActive, max(1, round((1 - percentile_trim / 100) * nActive)))]
        lowD[.d] = .lo
        highD[.d] = .hi
        if .hi - .lo >= .least
            flat[.d] = 0
            for .i to .n
                if isActive#[.i] > 0
                    desc##[.d, .i] = min(1, max(0, (.x#[.i] - .lo) / (.hi - .lo)))
                elsif .d = 1
                    desc##[.d, .i] = 0
                endif
            endfor
        endif
    endif
endproc

# ============================================================
# LAYER 3: MAPPING
#   deviation = strength * shape(descriptor) + bias        (-1 .. 1)
#   duration, density, scatter, speed:  base * range ^ deviation
#   reversal:                           base + deviation / 2
# A neutral descriptor (0.5) gives deviation 0, that is, the base value.
# The pitch scatter is multiplied, so a base of 0 keeps the pitch.
# ============================================================
procedure shapeValue: .x, .steep
    .y = 2 * .x - 1
    if .steep
        # small differences are enlarged, the limits stay -1 and 1
        .y = tanh(3 * .y) / tanh(3)
    endif
endproc

procedure buildMappings
    for .e to 2
        .f = if .e = 1 then profileA else profileB fi
        .steep = if .f = 3 or (.f = 7 and customSteep) then 1 else 0 fi
        .m## = zero##(nPar, nF)
        for .p to nPar
            .d = mapDesc[.f, .p]
            .s = mapStr[.f, .p]
            .b = mapBias[.f, .p]
            if .s <> 0 or .b <> 0
                for .i to nF
                    @shapeValue: desc##[.d, .i], .steep
                    .m##[.p, .i] = max(-1, min(1, .s * shapeValue.y + .b))
                endfor
            endif
        endfor
        if .e = 1
            mapA## = .m##
        else
            mapB## = .m##
        endif
    endfor
    # Reading speed: two strategies have a mapping of their own
    speedMap# = zero#(nF)
    speedRange = 4
    if source_traversal >= 3 and source_traversal <= 4
        speedRange = 8
        for .i to nF
            # slow where stable (3) or where novel (4)
            speedMap#[.i] = 1 - 2 * desc##[if source_traversal = 3 then 7 else 8 fi, .i]
        endfor
    endif
    # Normalization, so that a speed of 1 covers about the whole
    # source once (memory and form still move the end; see the report)
    speedNorm = 1
    if usesCloud and source_traversal >= 2 and source_traversal <= 4
        .sum = 0
        for .i to nF
            .x = if source_traversal = 2 then mapA##[6, .i] else speedMap#[.i] fi
            .sum = .sum + speedRange ^ (-morphological_coupling * .x) / nF
        endfor
        speedNorm = .sum
    endif
endproc

# Mapped deviation of parameter .p at a source time, interpolated between
# frames and between the two profiles. .w = weight of profile B.
procedure deviationAt: .p, .pos, .w
    .x = (.pos - sourceStart) / stepS + 0.5
    .i = max(1, min(nF, floor(.x)))
    .j = min(nF, .i + 1)
    .f = max(0, min(1, .x - .i))
    .v = (1 - .w) * ((1 - .f) * mapA##[.p, .i] + .f * mapA##[.p, .j])
    if .w > 0
        .v = .v + .w * ((1 - .f) * mapB##[.p, .i] + .f * mapB##[.p, .j])
    endif
endproc

procedure descriptorAt: .d, .pos
    .x = (.pos - sourceStart) / stepS + 0.5
    .i = max(1, min(nF, floor(.x)))
    .j = min(nF, .i + 1)
    .f = max(0, min(1, .x - .i))
    .v = (1 - .f) * desc##[.d, .i] + .f * desc##[.d, .j]
endproc

# ============================================================
# LAYER 5: FORM, read at the elapsed output time .u = 0..1
#   .c  coupling      .w  weight of mapping profile B
# ============================================================
procedure formAt: .u
    .c = morphological_coupling
    .w = 0
    .arch = 0.5 - 0.5 * cos(2 * pi * .u)
    .wave = 0.5 - 0.5 * cos(2 * pi * cycles * .u)
    if trajectory = 2
        .r = .u
    elsif trajectory = 3
        .r = 1 - .u
    elsif trajectory = 7
        .r = 1 - .arch
    elsif trajectory = 8
        .r = .wave
    else
        .r = 1
    endif
    if trajectory = 4
        .w = .u
    elsif trajectory = 5
        .w = 1 - .u
    elsif trajectory = 6
        .w = .arch
    elsif trajectory = 9
        .p = cycles * .u - floor(cycles * .u)
        .w = min(1, max(0, min((.p - 0.45) / 0.1, (1 - .p) / 0.05)))
    elsif compositional_mode = 6
        # Evolution: these trajectories move the mapping, not the coupling
        .w = .r
        .r = 1
    endif
    .c = lowest_coupling + (.c - lowest_coupling) * .r
endproc

# ============================================================
# LAYER 4: CLOUD BEHAVIOUR
# The cloud lives on a fixed time grid, independent of the grains. Hence
# its memory lasts equally long, and the source is read at the same speed,
# at any density. On every tick:
#   1 form (coupling, profile weight)
#   2 nominal reading position
#   3 morphological targets at that position
#   4 state: moves towards the targets with time constant Memory_time
#   5 accumulation, charged by change, discharged by calm (0..1)
#   6 grain rate and reading speed for the following tick
# ============================================================
procedure runCloud
    tick = max(0.005, outputDuration / 12000)
    tick = min(tick, outputDuration / 20)
    nTick = ceiling(outputDuration / tick)
    tkPos# = zero#(nTick + 1)
    tkRate# = zero#(nTick + 1)
    tkC# = zero#(nTick + 1)
    tkW# = zero#(nTick + 1)
    tkAcc# = zero#(nTick + 1)
    tkState## = zero##(nPar, nTick + 1)
    tkTarget## = zero##(nPar, nTick + 1)
    tkPhase# = zero#(nTick + 1)
    tkStop = undefined

    # Base rate, quantized to whole samples as in v0.5.1
    baseHop = grainDurBase * (1 - grain_overlap)
    requestedHop = baseHop / density
    minHopSamples = max(1, round(minEventHop_s * sampleRate))
    baseHopSamples = max(minHopSamples, round(requestedHop * sampleRate))
    if baseHopSamples > round(requestedHop * sampleRate)
        @note: "The grain rate was limited to one grain per millisecond (" + fixed$(1 / requestedHop, 0) + " per second requested)."
    endif
    baseRate = sampleRate / baseHopSamples
    maxRate = sampleRate / minHopSamples

    for .p to nPar
        .q[.p] = 0
    endfor
    .acc = 0
    .alpha = exp(-tick / memory_time_s)
    .x = 0
    .nSnap = 0
    .recall = 0
    .lastSnap = 0
    .rand = 0
    nRecall = 0
    nExcursion = 0
    .excurse = 0
    .until = 0
    .nextChoice = 1.5
    for .i to nTick + 1
        .t = (.i - 1) * tick
        .u = min(1, .t / outputDuration)
        @formAt: .u
        tkC#[.i] = formAt.c
        tkW#[.i] = formAt.w

        # 2 nominal position, from the distance read so far
        if source_traversal = 6
            .pos = sourceStart + 0.5 * readSpan
        else
            @placeDistance: .x
            .pos = placeDistance.pos
            if placeDistance.ended and tkStop = undefined
                tkStop = .t
            endif
        endif
        # local recurrence: at intervals, leave the line for a moment and
        # read an earlier place whose morphology resembles the present one
        if usesCloud and source_traversal = 5
            if .excurse and .t >= .until
                .excurse = 0
            endif
            if .excurse = 0 and .t >= .nextChoice
                .rand = .rand mod 2000 + 1
                .nextChoice = .t + 1.5
                if cloudRandom#[.rand] < recurrence_probability * formAt.c
                    @similarPlace: .pos
                    if similarPlace.found
                        .excurse = 1
                        .from = similarPlace.pos
                        .since = .t
                        .until = .t + 0.8
                        nExcursion = nExcursion + 1
                    endif
                endif
            endif
            if .excurse
                .pos = min(maxSourcePos, .from + (.t - .since) * readSpan / outputDuration * traversal_speed)
            endif
        endif
        tkPos#[.i] = .pos

        .rate = baseRate
        .speed = 1
        if usesCloud
            # 3, 4 targets and state
            if state_recall > 0 and .t - .lastSnap >= memory_time_s
                .lastSnap = .t
                .nSnap = .nSnap + 1
                for .p to nPar
                    .snap[.nSnap, .p] = .q[.p]
                endfor
                .rand = .rand mod 2000 + 1
                .recall = 0
                if .nSnap > 2 and cloudRandom#[2000 + .rand] < state_recall
                    # an earlier state, not the one just left
                    .recall = 1 + floor(cloudRandom#[.rand] * (.nSnap - 2))
                    nRecall = nRecall + 1
                endif
            endif
            for .p to nPar
                @deviationAt: .p, .pos, formAt.w
                .target = formAt.c * deviationAt.v
                if .p = 6 and source_traversal >= 3 and source_traversal <= 4
                    .k = deviationAt.i
                    .target = formAt.c * ((1 - deviationAt.f) * speedMap#[.k] + deviationAt.f * speedMap#[deviationAt.j])
                endif
                if .recall
                    .target = 0.3 * .target + 0.7 * .snap[.recall, .p]
                endif
                if .i = 1
                    .q[.p] = .target
                else
                    .q[.p] = .target + (.q[.p] - .target) * .alpha
                endif
                tkTarget##[.p, .i] = .target
                tkState##[.p, .i] = .q[.p]
                .eff[.p] = (1 - cloud_memory) * .target + cloud_memory * .q[.p]
            endfor
            # 5 accumulation: bounded between 0 and 1 by construction
            if accumulation > 0
                @descriptorAt: 9, .pos
                .drive = max(0, min(1, 2.5 * (descriptorAt.v - 0.3)))
                if flat[9]
                    .drive = 0
                endif
                .acc = .acc + tick * ((1 - .acc) * .drive / accumulation_time_s - .acc * (1 - .drive) / release_time_s)
                .acc = max(0, min(1, .acc))
            endif
            # 6 rate and speed
            .rate = baseRate * density_range ^ .eff[2] * (1 + 3 * accumulation * .acc)
            .rate = min(maxRate, .rate)
            if source_traversal >= 2 and source_traversal <= 4
                .speed = speedNorm * speedRange ^ .eff[6]
            endif
        endif
        tkAcc#[.i] = .acc
        tkRate#[.i] = .rate
        .x = .x + tick * .speed * traversal_speed * readSpan / outputDuration
    endfor
endproc

# Source position for a distance read, by the boundary policy
procedure placeDistance: .x
    .ended = 0
    if readSpan <= 0
        .pos = sourceStart
    elsif .x <= readSpan * (1 + 1e-9)
        .pos = sourceStart + min(.x, readSpan)
    elsif boundaryUsed = 2
        .pos = maxSourcePos
        .ended = 1
    elsif boundaryUsed = 3
        .pos = maxSourcePos
    elsif boundaryUsed = 4
        .pos = sourceStart + .x - readSpan * floor(.x / readSpan)
    else
        .y = .x - 2 * readSpan * floor(.x / (2 * readSpan))
        .pos = sourceStart + if .y <= readSpan then .y else 2 * readSpan - .y fi
    endif
endproc

# The place between 0.5 and 4 s before .pos whose five basic descriptors
# are closest to those at .pos
procedure similarPlace: .pos
    .found = 0
    .i0 = max(1, min(nF, round((.pos - sourceStart) / stepS + 0.5)))
    .best = 1e9
    for .i from max(1, .i0 - round(4 / stepS)) to .i0 - round(0.5 / stepS)
        .s = 0
        for .d to 5
            .s = .s + (desc##[.d, .i] - desc##[.d, .i0]) ^ 2
        endfor
        if .s < .best
            .best = .s
            .found = 1
            .pos2 = sourceStart + (.i - 0.5) * stepS
        endif
    endfor
    if .found
        .pos = .pos2
    endif
endproc

# ============================================================
# LAYER 6: SCHEDULE
# Grain number n starts where the integral of the rate reaches n - 1.
# Onsets come from the integral itself and are rounded to samples one by
# one, so errors do not accumulate. For each grain, in this order:
#   nominal position -> scatter -> actual position -> local descriptors
#   -> duration, pitch, reversal, envelope
# The grain never influences the cloud: there is no circular dependency.
# ============================================================
procedure scheduleGrains
    tkPhase#[1] = 0
    for .i to nTick
        tkPhase#[.i + 1] = tkPhase#[.i] + tkRate#[.i] * tick
    endfor
    .end = outputDuration
    if tkStop <> undefined
        .end = min(.end, tkStop)
    endif
    .j = min(nTick, floor(.end / tick) + 1)
    .expected = tkPhase#[.j] + tkRate#[.j] * (.end - (.j - 1) * tick)
    grainScale = 1
    if .expected > maximum_grains
        # the whole density curve is lowered equally: its shape remains
        grainScale = maximum_grains / .expected
        @note: "LIMIT: about " + fixed$(.expected, 0) + " grains were requested, Maximum_grains is " + string$(maximum_grains) + ". The density was multiplied by " + fixed$(grainScale, 3) + " throughout."
    endif
    .cap = ceiling(.expected * grainScale) + 2
    gOn# = zero#(.cap)
    gPos# = zero#(.cap)
    gNom# = zero#(.cap)
    gDur# = zero#(.cap)
    gShift# = zero#(.cap)
    gRev# = zero#(.cap)
    gEnv# = zero#(.cap)
    gLen# = zero#(.cap)
    gTick# = zero#(.cap)
    gGain# = zero#(.cap) + 1

    # a constant rate has exact whole-sample intervals
    .constant = 1
    if usesCloud
        .constant = 0
    endif
    .hopConst = baseHopSamples
    if grainScale < 1 and .constant
        .hopConst = ceiling(outputSamples / maximum_grains)
    endif
    maxPitchShift = min(pitchHardLimit_semitones, pitchSigmaLimit * pitch_scatter_semitones * if usesCloud then scatter_range else 1 fi)
    nG = 0
    .i = 1
    .more = 1
    while .more
        .n = nG
        if .constant
            .on = .n * .hopConst
            .t = .on / sampleRate
        else
            .need = .n / grainScale
            while .i < nTick and tkPhase#[.i + 1] <= .need
                .i = .i + 1
            endwhile
            .t = (.i - 1) * tick + (.need - tkPhase#[.i]) / tkRate#[.i]
            .on = round(.t * sampleRate)
        endif
        if .on >= outputSamples or .t >= .end or nG >= .cap
            .more = 0
        else
            nG = nG + 1
            .k = min(nTick, floor(.t / tick) + 1)
            .f = min(1, max(0, .t / tick - (.k - 1)))
            # the three random numbers of this grain, always drawn
            .r1 = randomGauss(0, 1)
            .r2 = randomUniform(0, 1)
            .r3 = randomGauss(0, 1)

            # nominal position
            if source_traversal = 6
                .nom = sourceStart + 0.5 * readSpan
            elsif (usesCloud = 0 or source_traversal = 1) and traversal_speed = 1
                .nom = sourceStart + min(1, max(0, .t / outputDuration)) * readSpan
            else
                .nom = tkPos#[.k] + .f * (tkPos#[.k + 1] - tkPos#[.k])
                if abs(tkPos#[.k + 1] - tkPos#[.k]) > 0.25 * readSpan or source_traversal = 5
                    # do not interpolate across a jump
                    .nom = tkPos#[.k]
                endif
            endif

            # scatter: cloud level (nominal position and cloud state)
            .sig = position_scatter * if scatter_scope = 2 then 1 else sourceDuration * positionScatterScale fi
            if usesCloud
                .sig = .sig * scatter_range ^ ((1 - cloud_memory) * tkTarget##[3, .k] + cloud_memory * tkState##[3, .k])
            endif
            .pos = .nom + .r1 * .sig
            if scatter_scope = 2 and position_scatter > 0
                # local: at most 2.5 sigma away, reflected at the borders
                .pos = .nom + max(-2.5, min(2.5, .r1)) * .sig
                if .pos < sourceStart
                    .pos = 2 * sourceStart - .pos
                elsif .pos > maxSourcePos
                    .pos = 2 * maxSourcePos - .pos
                endif
            endif
            .pos = min(maxSourcePos, max(sourceStart, .pos))

            # local properties, at the actual position
            .dur = grainDurBase
            if adaptive_duration
                @descriptorAt: 2, .pos
                .dur = grainDurBase * (adaptiveMaxMult - descriptorAt.v * (adaptiveMaxMult - adaptiveMinMult))
            endif
            .pSig = pitch_scatter_semitones
            .pRev = reverse_probability
            .env = 0
            if usesCloud
                .c = tkC#[.k]
                .w = tkW#[.k]
                @deviationAt: 1, .pos, .w
                .dur = .dur * duration_range ^ ((1 - cloud_memory) * .c * deviationAt.v + cloud_memory * tkState##[1, .k])
                .dur = max(0.004, .dur)
                @deviationAt: 4, .pos, .w
                .pSig = .pSig * scatter_range ^ ((1 - cloud_memory) * .c * deviationAt.v + cloud_memory * tkState##[4, .k])
                @deviationAt: 5, .pos, .w
                .pRev = min(1, max(0, .pRev + 0.5 * ((1 - cloud_memory) * .c * deviationAt.v + cloud_memory * tkState##[5, .k])))
                @deviationAt: 7, .pos, .w
                .env = max(0, (1 - cloud_memory) * .c * deviationAt.v + cloud_memory * tkState##[7, .k])
            endif
            # keep the full grain inside the source
            if .dur > sourceDuration
                .dur = sourceDuration
                .pos = sourceStart
            elsif .pos + .dur > sourceEnd
                .pos = sourceEnd - .dur
            endif
            .pos = max(sourceStart, .pos)
            .shift = 0
            if .pSig > 0
                .shift = max(-maxPitchShift, min(maxPitchShift, .r3 * .pSig))
                if abs(.shift) <= 0.1
                    .shift = 0
                endif
            endif
            gOn#[nG] = .on
            gNom#[nG] = .nom
            gPos#[nG] = .pos
            gDur#[nG] = .dur
            gShift#[nG] = .shift
            gRev#[nG] = if .r2 > 1 - .pRev then 1 else 0 fi
            gEnv#[nG] = .env
            gLen#[nG] = round(.dur * 2 ^ (-.shift / 12) * sampleRate)
            gTick#[nG] = .k
        endif
    endwhile

    @countOverlap
    if cloud_energy = 2
        # each grain is attenuated by the square root of the number of
        # grains sounding at its centre (random phases add in power)
        for .g to nG
            @grainsAt: gOn#[.g] + gLen#[.g] / 2
            gGain#[.g] = 1 / sqrt(max(1, grainsAt.n))
        endfor
    endif
endproc

# True number of simultaneous grains, from the schedule itself
procedure countOverlap
    gEnd# = zero#(max(1, nG))
    .sum = 0
    for .g to nG
        gEnd#[.g] = gOn#[.g] + gLen#[.g]
        .sum = .sum + min(outputSamples, gEnd#[.g]) - gOn#[.g]
    endfor
    gEnd# = sort#(gEnd#)
    meanSimul = .sum / outputSamples
    maxSimul = 0
    .e = 1
    for .g to nG
        while .e <= nG and gEnd#[min(.e, nG)] <= gOn#[.g]
            .e = .e + 1
        endwhile
        maxSimul = max(maxSimul, .g - .e + 1)
    endfor
endproc

# Grains sounding at output sample .x: started minus ended
procedure grainsAt: .x
    for .which to 2
        .lo = 0
        .hi = nG
        while .lo < .hi
            .mid = ceiling((.lo + .hi) / 2)
            .v = if .which = 1 then gOn#[.mid] else gEnd#[.mid] fi
            if .v <= .x
                .lo = .mid
            else
                .hi = .mid - 1
            endif
        endwhile
        .count[.which] = .lo
    endfor
    .n = .count[1] - .count[2]
endproc

# ============================================================
# LAYER 6: REALIZATION
# Extraction, Hann window, reversal and transposition are those of v0.5.1.
# The finished grain is added to the output buffer at its exact sample.
# ============================================================
procedure renderGrains
    output = Create Sound from formula: "grain_output", nch, 0, outputSamples / sampleRate, sampleRate, "0"
    for .g to nG
        selectObject: source
        if gEnv#[.g] < 0.02
            grain = Extract part: gPos#[.g], gPos#[.g] + gDur#[.g], "Hanning", 1, 0
            if gRev#[.g]
                Reverse
            endif
        else
            # Sharper attack: raised cosine whose peak moves from the
            # middle towards 10% of the grain. Both ends remain at zero.
            grain = Extract part: gPos#[.g], gPos#[.g] + gDur#[.g], "rectangular", 1, 0
            if gRev#[.g]
                Reverse
            endif
            .peak = (0.5 - 0.4 * min(1, gEnv#[.g])) * gDur#[.g]
            .rest = gDur#[.g] - .peak
            Formula: "self * if x < " + string$(.peak) + " then 0.5 - 0.5 * cos(pi * x / " + string$(.peak) + ") else 0.5 + 0.5 * cos(pi * min(1, (x - " + string$(.peak) + ") / " + string$(.rest) + ")) fi"
        endif
        if gShift#[.g] <> 0
            Override sampling frequency: sampleRate * 2 ^ (gShift#[.g] / 12)
            .shifted = Resample: sampleRate, 50
            removeObject: grain
            grain = .shifted
        endif
        selectObject: grain
        .n = Get number of samples
        gLen#[.g] = .n
        .n = min(.n, outputSamples - gOn#[.g])
        selectObject: output
        .gain$ = ""
        if gGain#[.g] <> 1
            .gain$ = string$(gGain#[.g]) + " * "
        endif
        Formula (part): gOn#[.g] / sampleRate, (gOn#[.g] + .n) / sampleRate, 1, nch,
            ... "self + " + .gain$ + "object[" + string$(grain) + ", row, col - " + string$(gOn#[.g]) + "]"
        removeObject: grain
    endfor
endproc

procedure finishOutput
    selectObject: output
    if cloud_energy = 3
        @stabilize
    endif
    # One global gain to a peak of 0.9 and 10 ms edge fades, as in v0.5.1.
    # Single grains are never normalized.
    rawPeak = Get absolute extremum: 0, 0, "None"
    globalGain = 1
    if rawPeak > 0
        globalGain = 0.9 / rawPeak
        Scale peak: 0.9
    else
        @note: "The output is silent."
    endif
    .fade = min(0.01, outputDuration / 4)
    if .fade > 0
        Fade in: 0, 0, .fade, "yes"
        Fade out: 0, outputDuration - .fade, .fade, "yes"
    endif
    finalPeak = Get absolute extremum: 0, 0, "None"
    Rename: original_name$ + "_grainCloud"
endproc

# Slow levelling (time scale 1 s, at most 12 dB) towards the median level.
# One gain curve for all channels; silence is not raised.
procedure stabilize
    .hop = max(0.05, outputDuration / 2000)
    .n = max(2, ceiling(outputDuration / .hop))
    .e# = zero#(.n)
    for .i to .n
        .p = Get power: (.i - 1) * .hop, min(outputDuration, .i * .hop)
        if .p <> undefined
            .e#[.i] = .p
        endif
    endfor
    .w = max(1, round(0.5 / .hop))
    .c# = zero#(.n + 1)
    for .i to .n
        .c#[.i + 1] = .c#[.i] + .e#[.i]
    endfor
    .l# = zero#(.n)
    for .i to .n
        .a = max(1, .i - .w)
        .b = min(.n, .i + .w)
        .l#[.i] = (.c#[.b + 1] - .c#[.a]) / (.b - .a + 1)
    endfor
    .s# = sort#(.l#)
    .med = .s#[ceiling(.n / 2)]
    if .med > 0
        .curve = Create Sound from formula: "grain_level", 1, -.hop / 2, (.n + 0.5) * .hop, 1 / .hop, "1"
        .m = Get number of samples
        for .i to .m
            .j = max(1, min(.n, .i - 1))
            .g = sqrt(.med / max(.l#[.j], .med / 1000))
            Set value at sample number: 1, .i, max(0.25, min(4, .g))
        endfor
        selectObject: output
        Formula: "self * object(" + string$(.curve) + ", x)"
        removeObject: .curve
    endif
    selectObject: output
endproc

# ============================================================
# REPORT, EVENT TABLE, PICTURE
# ============================================================
procedure numText: .x, .dec
    if .x = undefined
        .s$ = "-"
    else
        .y = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .y = 0
            .s$ = if .dec > 0 then "0." + left$("0000", .dec) else "0" fi
        else
            .s$ = fixed$(.y, .dec)
        endif
    endif
endproc

procedure measureGrains
    minDur = 1e9
    maxDur = 0
    meanDur = 0
    minHop = 1e9
    maxHop = 0
    minShift = 0
    maxShift = 0
    nRev = 0
    sdScatter = 0
    .cov# = zero#(200)
    for .g to nG
        .d = gLen#[.g] / sampleRate
        minDur = min(minDur, .d)
        maxDur = max(maxDur, .d)
        meanDur = meanDur + .d / nG
        if .g > 1
            .h = (gOn#[.g] - gOn#[.g - 1]) / sampleRate
            minHop = min(minHop, .h)
            maxHop = max(maxHop, .h)
        endif
        minShift = min(minShift, gShift#[.g])
        maxShift = max(maxShift, gShift#[.g])
        nRev = nRev + gRev#[.g]
        sdScatter = sdScatter + (gPos#[.g] - gNom#[.g]) ^ 2 / nG
        .a = max(1, ceiling((gPos#[.g] - sourceStart) / sourceDuration * 200))
        .b = min(200, max(.a, ceiling((gPos#[.g] + gDur#[.g] - sourceStart) / sourceDuration * 200)))
        for .i from .a to .b
            .cov#[.i] = .cov#[.i] + 1
        endfor
    endfor
    if nG < 2
        minHop = undefined
        maxHop = undefined
    endif
    sdScatter = sqrt(sdScatter)
    coverage = 0
    for .i to 200
        coverage = coverage + if .cov#[.i] > 0 then 1 / 200 else 0 fi
    endfor
    # Revisits: the nominal reading enters a 2% region again that it had
    # left before
    .last = 0
    nRevisit = 0
    .seen# = zero#(50)
    for .i to nTick
        .r = min(50, max(1, ceiling((tkPos#[.i] - sourceStart) / sourceDuration * 50)))
        if .r <> .last
            if .seen#[.r] > 0
                nRevisit = nRevisit + 1
            endif
            .seen#[.r] = 1
            .last = .r
        endif
    endfor
endproc

procedure report
    @measureGrains
    writeInfoLine: "=== Adaptive Grain Cloud Synthesis v1.0 ==="
    appendInfoLine: "Preset: ", presetName$[preset]
    appendInfoLine: ""
    appendInfoLine: "SOURCE"
    appendInfoLine: "  ", original_name$, ": ", fixed$(sourceDuration, 3), " s, ", sampleRate, " Hz, ", sourceChannels, " channel(s)", if nch < sourceChannels then ", mixed to mono" else "" fi
    if needAnalysis
        appendInfoLine: "  Analysis: window ", analysis_window_ms, " ms, step ", analysis_step_ms, " ms, ", nF, " frames (", nActive, " not silent)"
        .unit$[1] = " dB"
        .unit$[2] = " Hz"
        .unit$[3] = " Hz"
        .line$ = "  Ranges:"
        .first = if usesCloud then 1 else 2 fi
        .last = if usesCloud then 5 else 2 fi
        for .d from .first to .last
            @numText: lowD[.d], if .d <= 3 then 0 else 2 fi
            .a$ = numText.s$
            @numText: highD[.d], if .d <= 3 then 0 else 2 fi
            .line$ = .line$ + " " + descName$[.d] + " " + .a$ + " to " + numText.s$ + if .d <= 3 then .unit$[.d] else "" fi + if .d < .last then "," else "" fi
        endfor
        appendInfoLine: .line$
        .line$ = ""
        for .d to nDesc
            if flat[.d] and (.d = 2 or usesCloud)
                .line$ = .line$ + " " + descName$[.d]
            endif
        endfor
        if .line$ <> ""
            appendInfoLine: "  Too little variation, neutral:", .line$
        endif
    endif

    appendInfoLine: "COMPOSITION"
    if usesCloud
        appendInfoLine: "  Mode: ", modeName$[compositional_mode], "; trajectory: ", trajName$[trajectory]
        .lo = 1
        .hi = 0
        for .i to nTick
            .lo = min(.lo, tkC#[.i])
            .hi = max(.hi, tkC#[.i])
        endfor
        appendInfoLine: "  Morphological coupling: ", fixed$(morphological_coupling, 2), " (used: ", fixed$(.lo, 2), " to ", fixed$(.hi, 2), ")"
        .two = twoProfiles
        appendInfoLine: "  Mapping: ", profName$[profileA], if .two then " <-> " + profName$[profileB] else "" fi
        for .p to nPar
            .s$ = ""
            for .e to if .two then 2 else 1 fi
                .f = if .e = 1 then profileA else profileB fi
                if .e = 2
                    .s$ = .s$ + "  |  "
                endif
                if .p = 6 and (source_traversal = 1 or source_traversal = 5 or source_traversal = 6)
                    .s$ = "not active with " + travName$[source_traversal] + " traversal"
                elsif .p = 6 and source_traversal = 3
                    .s$ = "slow where stable"
                elsif .p = 6 and source_traversal = 4
                    .s$ = "slow where novel"
                elsif .p = 4 and pitch_scatter_semitones = 0
                    .s$ = "not active: base pitch scatter is 0, pitch is kept"
                elsif .p = 3 and position_scatter = 0
                    .s$ = "not active: base position scatter is 0"
                elsif mapStr[.f, .p] = 0 and mapBias[.f, .p] = 0
                    .s$ = .s$ + "neutral"
                else
                    .s$ = .s$ + if mapStr[.f, .p] >= 0 then "+" else "" fi + fixed$(mapStr[.f, .p], 2) + " " + descName$[mapDesc[.f, .p]]
                    if mapBias[.f, .p] <> 0
                        .s$ = .s$ + if mapBias[.f, .p] > 0 then ", constant +" else ", constant " fi + fixed$(mapBias[.f, .p], 2)
                    endif
                endif
            endfor
            appendInfoLine: "    ", parName$[.p], ": ", .s$
        endfor
        appendInfoLine: "  Cloud memory: ", fixed$(cloud_memory, 2), ", time constant ", fixed$(memory_time_s, 2), " s", if state_recall > 0 then ", earlier states recalled " + string$(nRecall) + " time(s)" else "" fi
        if accumulation > 0
            .hi = 0
            for .i to nTick
                .hi = max(.hi, tkAcc#[.i])
            endfor
            appendInfoLine: "  Accumulation: ", fixed$(accumulation, 2), " (charge ", fixed$(accumulation_time_s, 1), " s, release ", fixed$(release_time_s, 1), " s), highest level ", fixed$(.hi, 2)
        endif
    else
        appendInfoLine: "  Conventional granular synthesis (morphological coupling 0)"
    endif
    appendInfoLine: "  Adaptive duration by centroid: ", if adaptive_duration then "on" else "off" fi

    appendInfoLine: "GRAINS"
    appendInfoLine: "  Base: ", grain_size_ms, " ms, density ", fixed$(density, 2), ", overlap ", fixed$(grain_overlap, 2)
    appendInfoLine: "  Base rate = density / (duration * (1 - overlap)) = ", fixed$(1 / requestedHop, 1), " grains/s; nominal simultaneous grains ", fixed$(density / (1 - grain_overlap), 1)
    if nG > 0
        appendInfoLine: "  Realized: ", nG, " grains, ", fixed$(nG / outputDuration, 1), " per second; simultaneous mean ", fixed$(meanSimul, 1), ", maximum ", maxSimul
        appendInfoLine: "  Duration: ", fixed$(minDur * 1000, 1), " / ", fixed$(meanDur * 1000, 1), " / ", fixed$(maxDur * 1000, 1), " ms (minimum / mean / maximum, after transposition)"
        @numText: minHop * 1000, 2
        .a$ = numText.s$
        @numText: maxHop * 1000, 2
        appendInfoLine: "  Interval: ", .a$, " / ", fixed$(outputDuration / nG * 1000, 2), " / ", numText.s$, " ms"
        @numText: minShift, 2
        .a$ = numText.s$
        @numText: maxShift, 2
        appendInfoLine: "  Transposition: ", .a$, " to ", numText.s$, " semitones"
        @numText: sdScatter * 1000, 1
        appendInfoLine: "  Position scatter: ", numText.s$, " ms (r.m.s. distance from the nominal position)"
        appendInfoLine: "  Reversed: ", nRev, " (", fixed$(100 * nRev / nG, 1), " percent)"
    endif
    appendInfoLine: "SOURCE TRAVERSAL"
    appendInfoLine: "  ", travName$[source_traversal], ", speed ", fixed$(traversal_speed, 2), if source_traversal < 6 then ", boundary " + boundName$[boundaryUsed] else "" fi
    appendInfoLine: "  Coverage: ", fixed$(100 * coverage, 0), " percent of the source", if coverage > 0.95 then " (the whole source)" else " (selected regions)" fi, "; regions revisited ", nRevisit, " time(s)", if nExcursion > 0 then ", " + string$(nExcursion) + " recurrences" else "" fi
    appendInfoLine: "OUTPUT"
    appendInfoLine: "  Duration: ", fixed$(outputSamples / sampleRate, 3), " s (requested ", fixed$(sourceDuration * output_duration_factor, 3), " s), ", nch, " channel(s)"
    if tkStop <> undefined
        appendInfoLine: "  The reading reached the end of the source at ", fixed$(tkStop, 2), " s and stopped there."
    endif
    appendInfoLine: "  Cloud energy: ", energyName$[cloud_energy], "; one global gain of ", if rawPeak > 0 then fixed$(20 * log10(globalGain), 2) else "0" fi, " dB, peak ", fixed$(finalPeak, 3)
    appendInfoLine: "  Random seed: ", usedSeed, if random_seed = 0 then " (drawn now; enter it to repeat this result)" else "" fi
    appendInfoLine: "  Time: analysis ", fixed$(timeAnalysis, 2), " s, scheduling ", fixed$(timeSchedule, 2), " s, synthesis ", fixed$(timeSynthesis, 2), " s"
    if nNotes > 0
        appendInfoLine: "NOTES"
        for .n to nNotes
            appendInfoLine: "  - ", note$[.n]
        endfor
    endif
    appendInfoLine: ""
    appendInfoLine: "Created: ", original_name$, "_grainCloud"
endproc

procedure makeEventTable
    .names$ = "grain onset duration nominal_position source_start source_end transposition reversed attack_sharpness gain rate coupling profile_B_weight accumulation"
    for .d to nDesc
        .names$ = .names$ + " " + descName$[.d]
    endfor
    for .p to nPar
        .names$ = .names$ + " state_" + replace$(parName$[.p], " ", "_", 0)
    endfor
    eventTable = Create Table with column names: original_name$ + "_grains", nG, .names$
    for .g to nG
        .k = gTick#[.g]
        Set numeric value: .g, "grain", .g
        Set numeric value: .g, "onset", gOn#[.g] / sampleRate
        Set numeric value: .g, "duration", gLen#[.g] / sampleRate
        Set numeric value: .g, "nominal_position", gNom#[.g]
        Set numeric value: .g, "source_start", gPos#[.g]
        Set numeric value: .g, "source_end", gPos#[.g] + gDur#[.g]
        Set numeric value: .g, "transposition", gShift#[.g]
        Set numeric value: .g, "reversed", gRev#[.g]
        Set numeric value: .g, "attack_sharpness", gEnv#[.g]
        Set numeric value: .g, "gain", gGain#[.g]
        Set numeric value: .g, "rate", tkRate#[.k] * grainScale
        Set numeric value: .g, "coupling", tkC#[.k]
        Set numeric value: .g, "profile_B_weight", tkW#[.k]
        Set numeric value: .g, "accumulation", tkAcc#[.k]
        for .d to nDesc
            @descriptorAt: .d, gPos#[.g]
            Set numeric value: .g, descName$[.d], descriptorAt.v
        endfor
        for .p to nPar
            Set numeric value: .g, "state_" + replace$(parName$[.p], " ", "_", 0), tkState##[.p, .k]
        endfor
    endfor
endproc

# Font before viewport, viewport before axes: a later font change or a
# box moves the drawing frame.
procedure panel: .f, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .f
    Select inner viewport: 0.60, 7.70, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure titleBox: .y1, .y2, .s$
    @panel: 7, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    @panel: 7, .y1, .y2, 0, 1, 0, 1
    Text: 0, "left", 1 + 0.04 / (.y2 - .y1), "bottom", .s$
endproc

procedure timeMarks: .y1, .y2, .a, .b
    .raw = (.b - .a) / 10
    .mag = 10 ^ floor(log10(.raw))
    .q = .raw / .mag
    .step = .mag * (if .q <= 1 then 1 else if .q <= 2 then 2 else if .q <= 5 then 5 else 10 fi fi fi)
    @panel: 6, .y1, .y2, .a, .b, 0, 1
    Colour: "Black"
    Marks bottom every: 1, .step, "yes", "yes", "no"
endproc

# Colour of a source position, 0..1: blue - green - ochre - red
procedure placeColour: .x
    .x = min(1, max(0, .x)) * 3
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

procedure curve: .which, .p, .lo, .hi
    # one value per tick, at most 800 points
    .n = min(800, nTick)
    for .i to .n
        .k = 1 + round((.i - 1) / max(1, .n - 1) * (nTick - 1))
        .t = (.k - 1) * tick
        if .which = 1
            .y = tkC#[.k]
        elsif .which = 2
            .y = tkW#[.k]
        elsif .which = 3
            .y = tkAcc#[.k]
        else
            .y = (1 - cloud_memory) * tkTarget##[.p, .k] + cloud_memory * tkState##[.p, .k]
        endif
        .y = (.y - .lo) / (.hi - .lo)
        if .i > 1
            Draw line: .t0, .y0, .t, .y
        endif
        .t0 = .t
        .y0 = .y
    endfor
endproc

procedure drawCloud
    Erase all
    Solid line
    .grey$ = "{0.97, 0.97, 0.97}"
    .text$ = "{0.35, 0.35, 0.50}"
    .c$[1] = "{0.80, 0.25, 0.25}"
    .c$[2] = "{0.20, 0.45, 0.80}"
    .c$[3] = "{0.20, 0.62, 0.35}"
    .c$[4] = "{0.85, 0.55, 0.10}"
    .name$ = replace$(original_name$, "_", "\_ ", 0)
    @panel: 12, 0.02, 0.50, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Adaptive Grain Cloud Synthesis##"
    @panel: 7, 0.02, 0.50, 0, 1, 0, 1
    Colour: .text$
    .s$ = .name$ + " | " + presetName$[preset]
    if usesCloud
        .s$ = .s$ + " | " + modeName$[compositional_mode] + " | " + trajName$[trajectory] + " | coupling " + fixed$(morphological_coupling, 2) + " | memory " + fixed$(cloud_memory, 2)
    endif
    Text: 0.5, "centre", 0.18, "half", .s$

    # === A. SOURCE ===
    .y1 = 0.80
    .y2 = 1.34
    .pk = max(1e-6, sourcePeak)
    @panel: 6, .y1, .y2, sourceStart, sourceEnd, -.pk, .pk
    Paint rectangle: .grey$, sourceStart, sourceEnd, -.pk, .pk
    selectObject: source
    .one = Extract one channel: 1
    Colour: "{0.45, 0.45, 0.50}"
    Draw: 0, 0, -.pk, .pk, "no", "Curve"
    removeObject: .one
    @titleBox: .y1, .y2, "##Source## | " + fixed$(sourceDuration, 2) + " s, " + string$(nch) + if nch > 1 then " channels (first shown)" else " channel" fi
    .y = .y2

    # === B. MORPHOLOGY, on the same source time axis ===
    if needAnalysis
        .y1 = .y + 0.22
        .y2 = .y1 + 0.62
        @panel: 6, .y1, .y2, sourceStart, sourceEnd, -0.03, 1.03
        Paint rectangle: .grey$, sourceStart, sourceEnd, -0.03, 1.03
        .list[1] = 2
        .list[2] = 1
        .list[3] = 7
        .list[4] = 9
        .n = if usesCloud then 4 else 1 fi
        Line width: 1.2
        .m = min(900, nF)
        .s$ = "##Morphology## (0 to 1) | "
        for .q to .n
            .d = .list[.q]
            Colour: .c$[.q]
            for .i to .m
                .k = 1 + round((.i - 1) / max(1, .m - 1) * (nF - 1))
                .t = sourceStart + (.k - 0.5) * stepS
                if .i > 1
                    Draw line: .t0, .v0, .t, desc##[.d, .k]
                endif
                .t0 = .t
                .v0 = desc##[.d, .k]
            endfor
        endfor
        Line width: 1
        if usesCloud
            .s$ = .s$ + "red centroid, blue energy, green stability, orange change"
        else
            .s$ = .s$ + "red centroid (adaptive duration)"
        endif
        @titleBox: .y1, .y2, .s$
        .y = .y2
    endif
    @timeMarks: if needAnalysis then .y1 else 0.80 fi, .y, sourceStart, sourceEnd
    .y = .y + 0.20

    # === C. TRAVERSAL: output time across, source time upwards ===
    .y1 = .y + 0.26
    .y2 = .y1 + 1.15
    @panel: 6, .y1, .y2, 0, outputDuration, sourceStart, sourceEnd
    Paint rectangle: .grey$, 0, outputDuration, sourceStart, sourceEnd
    .every = max(1, ceiling(nG / 3000))
    for .g to nG
        if .g mod .every = 0 or nG <= 3000
            .a = gOn#[.g] / sampleRate
            .b = min(outputDuration, .a + gLen#[.g] / sampleRate)
            Colour: if gRev#[.g] then "{0.60, 0.35, 0.74}" else "{0.35, 0.55, 0.85}" fi
            if gRev#[.g]
                Draw line: .a, gPos#[.g] + gDur#[.g], .b, gPos#[.g]
            else
                Draw line: .a, gPos#[.g], .b, gPos#[.g] + gDur#[.g]
            endif
        endif
    endfor
    Colour: "{0.10, 0.10, 0.15}"
    Line width: 1.5
    .m = min(1500, nTick)
    for .i to .m
        .k = 1 + round((.i - 1) / max(1, .m - 1) * (nTick - 1))
        .t = (.k - 1) * tick
        .v = tkPos#[.k]
        if .i > 1
            if abs(.v - .v0) < 0.2 * sourceDuration
                Draw line: .t0, .v0, .t, .v
            endif
        endif
        .t0 = .t
        .v0 = .v
    endfor
    Line width: 1
    @panel: 6, .y1, .y2, 0, outputDuration, sourceStart, sourceEnd
    Colour: "Black"
    One mark left: sourceStart, "yes", "yes", "no", ""
    One mark left: sourceEnd, "yes", "yes", "no", ""
    @titleBox: .y1, .y2, "##Source traversal## | source time (s) against output time | black: nominal reading, blue: grains, purple: reversed grains" + if .every > 1 then " | every " + string$(.every) + "th grain" else "" fi
    .y = .y2

    # === D. GRAIN EVENTS: one row for each simultaneous grain ===
    .y1 = .y + 0.26
    .y2 = .y1 + 0.85
    .rows = max(4, min(40, maxSimul))
    @panel: 6, .y1, .y2, 0, outputDuration, 0, .rows
    Paint rectangle: .grey$, 0, outputDuration, 0, .rows
    .free# = zero#(.rows)
    .hidden = 0
    for .g to nG
        .row = 0
        .i = 1
        while .row = 0 and .i <= .rows
            if .free#[.i] <= gOn#[.g]
                .row = .i
            endif
            .i = .i + 1
        endwhile
        if .row = 0 or (nG > 12000 and .g mod ceiling(nG / 12000) <> 0)
            .hidden = .hidden + 1
        else
            .free#[.row] = gOn#[.g] + gLen#[.g]
            @placeColour: (gPos#[.g] - sourceStart) / sourceDuration
            Paint rectangle: placeColour.s$, gOn#[.g] / sampleRate, min(outputDuration, (gOn#[.g] + gLen#[.g]) / sampleRate), .row - 0.92, .row - 0.08
        endif
    endfor
    @titleBox: .y1, .y2, "##Grain events## | " + string$(nG) + " grains, length = duration, rows = simultaneous | colour: source position (blue start, red end)" + if .hidden > 0 then " | " + string$(.hidden) + " not drawn" else "" fi
    .y = .y2

    if usesCloud
        # === E. CLOUD STATE ===
        .y1 = .y + 0.26
        .y2 = .y1 + 0.70
        @panel: 6, .y1, .y2, 0, outputDuration, -0.03, 1.03
        Paint rectangle: .grey$, 0, outputDuration, -0.03, 1.03
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0.5, outputDuration, 0.5
        Line width: 1.3
        for .p to 4
            Colour: .c$[.p]
            @curve: 4, .p, -1, 1
        endfor
        Line width: 1
        @titleBox: .y1, .y2, "##Cloud state## (-1 to 1, middle = base value) | red duration, blue density, green position scatter, orange pitch scatter"
        .y = .y2

        # === F. FORM AND ACCUMULATION ===
        .y1 = .y + 0.26
        .y2 = .y1 + 0.45
        @panel: 6, .y1, .y2, 0, outputDuration, -0.05, 1.05
        Paint rectangle: .grey$, 0, outputDuration, -0.05, 1.05
        Line width: 1.5
        Colour: "{0.25, 0.25, 0.35}"
        @curve: 1, 0, 0, 1
        if twoProfiles
            Colour: "{0.60, 0.35, 0.74}"
            @curve: 2, 0, 0, 1
        endif
        if accumulation > 0
            Colour: "{0.85, 0.55, 0.10}"
            @curve: 3, 0, 0, 1
        endif
        Line width: 1
        @titleBox: .y1, .y2, "##Form## (0 to 1) | dark: coupling" + if twoProfiles then ", purple: share of the " + profName$[profileB] + " mapping" else "" fi + if accumulation > 0 then ", orange: accumulation" else "" fi
        .y = .y2
    endif

    # === G. REALIZED OVERLAP ===
    .y1 = .y + 0.26
    .y2 = .y1 + 0.45
    @panel: 6, .y1, .y2, 0, outputDuration, 0, maxSimul * 1.05 + 0.1
    Paint rectangle: .grey$, 0, outputDuration, 0, maxSimul * 1.05 + 0.1
    for .i to 700
        @grainsAt: (.i - 0.5) / 700 * outputSamples
        if grainsAt.n > 0
            Paint rectangle: "{0.62, 0.66, 0.78}", (.i - 1) / 700 * outputDuration, .i / 700 * outputDuration, 0, grainsAt.n
        endif
    endfor
    @panel: 6, .y1, .y2, 0, outputDuration, 0, maxSimul * 1.05 + 0.1
    Colour: "Black"
    One mark left: maxSimul, "yes", "yes", "no", ""
    @titleBox: .y1, .y2, "##Simultaneous grains## | counted in the schedule, mean " + fixed$(meanSimul, 1)
    .y = .y2

    # === H. OUTPUT ===
    .y1 = .y + 0.26
    .y2 = .y1 + 0.55
    @panel: 6, .y1, .y2, 0, outputDuration, -1, 1
    Paint rectangle: .grey$, 0, outputDuration, -1, 1
    selectObject: output
    .one = Extract one channel: 1
    Colour: "{0.22, 0.46, 0.82}"
    Draw: 0, 0, -1, 1, "no", "Curve"
    removeObject: .one
    @titleBox: .y1, .y2, "##Output## | " + energyName$[cloud_energy]
    @timeMarks: .y1, .y2, 0, outputDuration
    @panel: 7, .y2 + 0.17, .y2 + 0.31, 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", "Output time (s), same axis from the traversal panel down"
    .y = .y2 + 0.38

    # === SUMMARY ===
    .y1 = .y + 0.06
    .y2 = .y1 + 0.74
    @panel: 6, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.02, "left", 0.84, "half", "##Base##  " + fixed$(grain_size_ms, 0) + " ms | density " + fixed$(density, 2) + " | overlap " + fixed$(grain_overlap, 2) + " | " + fixed$(1 / requestedHop, 1) + " grains/s | pitch scatter " + fixed$(pitch_scatter_semitones, 2) + " st | reversal " + fixed$(reverse_probability, 2)
    if nG > 0
        @numText: minHop * 1000, 1
        .a$ = numText.s$
        @numText: maxHop * 1000, 1
        Text: 0.02, "left", 0.61, "half", "##Realized##  " + string$(nG) + " grains, " + fixed$(nG / outputDuration, 1) + "/s | duration " + fixed$(minDur * 1000, 0) + "–" + fixed$(maxDur * 1000, 0) + " ms | interval " + .a$ + "–" + numText.s$ + " ms | reversed " + string$(nRev)
        @numText: minShift, 1
        .a$ = numText.s$
        @numText: maxShift, 1
        .b$ = numText.s$
        @numText: sdScatter * 1000, 0
        Text: 0.02, "left", 0.38, "half", "##Material##  transposition " + .a$ + " to " + .b$ + " st | position scatter " + numText.s$ + " ms | " + travName$[source_traversal] + " traversal, " + fixed$(100 * coverage, 0) + "\%  of the source"
    endif
    Text: 0.02, "left", 0.15, "half", "##Output##  " + fixed$(outputDuration, 2) + " s, " + string$(nch) + " ch | seed " + string$(usedSeed) + if grainScale < 1 then " | density reduced to " + fixed$(grainScale, 2) + " by the grain limit" else "" fi
    @panel: 6, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Select outer viewport: 0, 8, 0, .y2 + 0.10
    Font size: 10
    Colour: "Black"
endproc
