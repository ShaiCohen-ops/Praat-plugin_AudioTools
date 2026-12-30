# ============================================================
# Praat AudioTools - Multi_Scale_Morphological_Composer.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.1.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Multi-scale Morphological Composer - builds a composition from a few short
#   sound objects of one recording. The inner form of the objects (envelope,
#   spectrum, asymmetry) decides how grains make figures, how figures make
#   sections, and where the figures stand in the stereo field.
#   Conceptual starting point: Horacio Vaggione's micro-temporal syntax and
#   networks of sound objects. Everything runs inside Praat.
#
# THREE LEVELS
#   Micro   an object has four identity points: the strongest moment in each
#           quarter. A figure is a short ordered set of grains cut there. The
#           levels at the four points set its rhythm and its accents.
#   Meso    six figures per object:
#             Statement    the points in order
#             Inversion    backwards, two grains reversed in time
#             Compression  six short grains, close together
#             Expansion    five long grains, far apart
#             Fragment     begins inside the object, points are missing
#             Return       in order again, broader
#   Macro   sections of about 6 s: statement, development, contrast ...,
#           return. Each has an anchor object, and the envelope of that object
#           (0.32 s) is read over the whole section: where the object is loud,
#           figures come faster, shorter and stronger.
#
# FORMAL MODEL
#   Exposition   an object as recorded, then three figures made from it
#   Phrases      a few figures per section, placed by the anchor envelope
#   Continuous   a stream of figures, its rate follows the anchor envelope
#   The three follow the Python proof of concept: 01_micro_syntax,
#   02_cross_scale and 05_continuous. With its values nothing is random.
#
# STEREO STRATEGY
#   Fixed placement          main voice in the centre, answers left and right (POC)
#   Morphological            one voice at each side. The second voice either
#   counterpoint             answers the figures of the first one with another
#                            transformation, or develops by its own clock.
#   Spatial trajectories     voices as in Fixed placement; every position comes
#                            from the analysis of the object that is heard
#   Emergent stereo          independence decides the stage:
#   polyphony                  below 0.12  one voice in the centre
#                              0.12 - 0.30 one figure shared by two places
#                              0.30 - 0.55 heterophony: same object and figure,
#                                          other speed, a little later
#                              above 0.55  counterpoint and own development
#   Only equal-power panning of mono material is used. There is no delay line,
#   chorus, reverb, phase or widening process.
#
# VOICE RELATION (what a second voice does with an object of the first one)
#   Correspondence   same object, a figure of the same kind of motion
#   Complementarity  same object, the contrasting figure
#   Independence     another object of the shared vocabulary
#   Convergence      as Complementarity; independence falls during the piece
#   Divergence       as Complementarity; independence rises during the piece
#
# POSITION (Spatial trajectories and Emergent stereo polyphony)
#   side         temporal centroid of the object: early = left, late = right
#   distance     spectral flux of the object, and the section envelope
#   continuity   an object similar to the last one of its voice stays near it;
#                a very different one goes to the other side
#   movement     Spatial_motion: a figure travels from the last position of its
#                voice to its own. Its energy sets when it moves.
#   memory       an object that returns recalls, develops, mirrors, contrasts or
#                partly rebuilds the position of its first appearance
#   These are compositional choices, not claims about hearing. The speed of a
#   voice is limited, so it cannot jump from side to side.
#
# SHUFFLED CONTROL
#   The same figures, onsets, transformations and positions, but figures and
#   positions are dealt to the events by chance.
#
# STEREO SOURCES
#   The channels are averaged. If they cancel each other by more than 6 dB, the
#   strongest channel is used alone. Voices are placed anew, so the stereo image
#   of the recording is not kept. The sampling frequency is kept.
#
# WHICH CONTROLS WORK WHERE
#   Figure density, silence, coupling, grain controls   all models
#                       (coupling not in Exposition)
#   Formal_contrast, Recurrence, Object_succession      Continuous
#                       (contrast also in Phrases: figure size)
#   Cross_scale_links   Phrases and Continuous
#   Voice_independence, Divergence, Reconvergence, Voice_relation
#                       Counterpoint and Emergent; in Fixed and Trajectories they
#                       set how many answers come and what they are
#                       (Continuous only)
#   Spatial_motion      all but Fixed
#   Spatial_memory      Trajectories and Emergent; Counterpoint too
#   Number_of_voices    Counterpoint and Emergent
#
# Changelog v0.1.0 (2026)
#   - First version. Native port of the Python proof of concept (poc.py and
#     dense.py) with four stereo strategies, five voice relations, spatial
#     memory, a shuffled control, ten presets, report and figure.
#   - Continuous Morphology gives the figures of 05_continuous: same objects,
#     onsets (within 1.5 ms), transformations and voices. Cross-Scale Articulation
#     adds links and positions; for 02_cross_scale itself choose Fixed placement
#     and Envelope to density.
#   - The POC buffer ended every figure at 1.05 s, if necessary inside a grain.
#     Here every grain is played to its end, and the piece may be a little
#     longer than Output_duration when the last figure rings out.
#
# Citation:
#   Cohen, S. (2026). Praat AudioTools: An Offline Analysis-Resynthesis
#   Toolkit for Experimental Composition.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# ============================================================

if numberOfSelected ("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif

form Multi-scale Morphological Composer v0.1
    optionmenu Preset: 4
        option Custom (starts from the POC values)
        option Micro Syntax
        option Cross-Scale Articulation
        option Continuous Morphology
        option Morphological Counterpoint
        option Spatial Morphogenesis
        option Divergence and Reunion
        option Spatial Memory
        option Emergent Stereo Polyphony
        option Sparse Articulation
        option Dense Morphological Fabric
    optionmenu Stereo_strategy: 1
        option From preset
        option Fixed placement
        option Morphological counterpoint
        option Spatial trajectories
        option Emergent stereo polyphony
    optionmenu Voice_relation: 1
        option From preset
        option Correspondence
        option Complementarity
        option Independence
        option Convergence
        option Divergence
    optionmenu Morphology: 1
        option From the source
        option Shuffled control
    optionmenu Output: 1
        option Stereo
        option Mono reference
        option Stereo and mono reference
        option Stereo and voice stems
    optionmenu Output_level: 1
        option Same RMS for every result (-25.2 dB)
        option Peak 0.94
    positive Output_duration_(s) 24
    natural Number_of_sound_objects 6
    positive Object_duration_(ms) 320
    real Figure_density_(0_=_preset) 0
    real Stereo_width_(-1_=_preset) -1
    natural Random_seed 1987
    boolean Edit_parameters 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# the windows of Edit_parameters use the same names
formDensity = figure_density
formWidth = stereo_width

startTime = stopwatch
@presetValues
@formOverPreset
if edit_parameters
    @editWindow
endif
@checkValues
@openSource
@analyseSource
@chooseObjects
@describeObjects
random_initializeWithSeedUnsafelyButPredictably (random_seed)
@compose
@placeFigures
if morphology = 2
    @shuffleControl
endif
random_initializeSafelyAndUnpredictably ()
@render
@finishOutput
@measure
@report
if draw_visualization
    @drawResult
endif
if keep_tables
    @makeTables
endif
@cleanUp

selectObject: result_id
if play_result
    Play
endif
selectObject: result_id

# ==============================================================================
# PARAMETERS
# ==============================================================================

procedure presetValues
    # The values of the proof of concept (dense.py). With them no step of the
    # composition is random.
    formMode = 3
    grMin = 10
    grMax = 180
    transform = 1
    identity = 1
    fragm = 0.25
    repeatT = 0
    density = 1
    coupling = 1
    links = 1
    path = 1
    sensitivity = 1
    contrast = 1
    recur = 0
    rests = 0
    strat = 1
    relat = 3
    nVoices = 2
    indep = 0.5
    width = 0.33
    motion = 0.5
    trajSource = 1
    memory = 0
    memWay = 6
    diverge = 0
    reconverge = 0
    keep_tables = 0

    if preset = 2
        # Micro Syntax: every object, then what can be made from it
        formMode = 1
        width = 0
    elsif preset = 3
        # Cross-Scale Articulation: few figures, their places, objects and
        # sizes all read from the anchor objects
        formMode = 2
        links = 2
        width = 0.5
        strat = 3
        motion = 0.3
    elsif preset = 5
        # Morphological Counterpoint: two related voices, one at each side
        strat = 2
        relat = 2
        path = 2
        density = 0.7
        indep = 0.35
        width = 0.8
        motion = 0.3
    elsif preset = 6
        # Spatial Morphogenesis: position and movement from the analysis
        strat = 3
        links = 2
        density = 0.75
        width = 0.9
        motion = 0.9
        memory = 0.2
        memWay = 2
    elsif preset = 7
        # Divergence and Reunion: one voice, two voices, one voice
        strat = 4
        relat = 2
        path = 2
        density = 0.8
        indep = 0
        diverge = 1
        reconverge = 1
        width = 0.9
    elsif preset = 8
        # Spatial Memory: old objects come back and with them old places
        strat = 3
        path = 2
        density = 0.6
        recur = 0.5
        rests = 0.1
        width = 0.9
        motion = 0.4
        memory = 1
        indep = 0.3
    elsif preset = 9
        # Emergent Stereo Polyphony: everything together
        strat = 4
        relat = 2
        path = 2
        links = 2
        density = 0.85
        recur = 0.15
        indep = 0.1
        diverge = 0.9
        reconverge = 0.7
        width = 0.9
        motion = 0.6
        memory = 0.4
        identity = 0.9
    elsif preset = 10
        # Sparse Articulation: single figures between rests
        strat = 3
        path = 2
        density = 0.4
        rests = 0.5
        fragm = 0.4
        grMin = 15
        grMax = 260
        width = 0.7
        motion = 0.2
        memory = 0.5
        memWay = 1
        indep = 0.15
    elsif preset = 11
        # Dense Morphological Fabric: three voices, no gaps
        strat = 4
        relat = 3
        nVoices = 3
        path = 2
        density = 1.5
        contrast = 0.6
        indep = 0.75
        fragm = 0.4
        repeatT = 0.25
        grMax = 240
        identity = 0.8
        width = 0.9
        motion = 0.6
    endif
    presetShort$# = { "Custom", "MicroSyntax", "CrossScale", "ContinuousMorphology", "Counterpoint", "SpatialMorphogenesis", "DivergenceReunion", "SpatialMemory", "EmergentPolyphony", "SparseArticulation", "DenseFabric" }
    presetName$ = presetShort$# [preset]
endproc

# The main form has priority over the preset.
procedure formOverPreset
    if stereo_strategy > 1
        strat = stereo_strategy - 1
        # a strategy that places voices needs some width
        if strat > 1 and width < 0.5
            width = 0.8
        endif
    endif
    if voice_relation > 1
        relat = voice_relation - 1
    endif
    if formDensity > 0
        density = formDensity
    endif
    if formWidth >= 0
        width = formWidth
    endif
endproc

# Standards restores the values that the form and the preset gave.
procedure editWindow
    .page = 1
    repeat
        if .page = 1
            beginPause: "Edit parameters 1 of 3: grains and figures"
                real: "Minimum grain duration (ms)", string$ (grMin)
                real: "Maximum grain duration (ms)", string$ (grMax)
                comment: "Transformation: 0 = every figure is a statement, 1 = complete."
                real: "Transformation strength", string$ (transform)
                comment: "Identity: 1 = only the four points of the object itself."
                real: "Identity preservation", string$ (identity)
                comment: "Fragmentation: 0.25 = one figure of four; above it, grains are left out."
                real: "Fragmentation", string$ (fragm)
                real: "Repetition tendency", string$ (repeatT)
            clicked = endPause: "Cancel", "Standards", "Next", 3, 1
            if clicked = 3
                grMin = minimum_grain_duration
                grMax = maximum_grain_duration
                transform = transformation_strength
                identity = identity_preservation
                fragm = fragmentation
                repeatT = repetition_tendency
            endif
        elsif .page = 2
            beginPause: "Edit parameters 2 of 3: form"
                optionmenu: "Formal model", formMode
                    option: "Exposition (object, then figures)"
                    option: "Phrases"
                    option: "Continuous"
                real: "Figure density", string$ (density)
                real: "Cross scale coupling", string$ (coupling)
                optionmenu: "Cross scale links", links
                    option: "Envelope to density (POC)"
                    option: "Envelope, spectrum, asymmetry and event density"
                optionmenu: "Object succession", path
                    option: "Fixed plan (POC)"
                    option: "Network of similar and contrasting objects"
                real: "Morphological sensitivity", string$ (sensitivity)
                real: "Formal contrast", string$ (contrast)
                real: "Recurrence", string$ (recur)
                real: "Silence proportion", string$ (rests)
            clicked = endPause: "Cancel", "Standards", "Back", "Next", 4, 1
            if clicked >= 3
                formMode = formal_model
                density = figure_density
                coupling = cross_scale_coupling
                links = cross_scale_links
                path = object_succession
                sensitivity = morphological_sensitivity
                contrast = formal_contrast
                recur = recurrence
                rests = silence_proportion
            endif
        else
            beginPause: "Edit parameters 3 of 3: voices and space"
                real: "Voice independence", string$ (indep)
                real: "Divergence", string$ (diverge)
                real: "Reconvergence", string$ (reconverge)
                natural: "Number of voices", string$ (nVoices)
                real: "Stereo width", string$ (width)
                real: "Spatial motion", string$ (motion)
                optionmenu: "Trajectory source", trajSource
                    option: "All relations together"
                    option: "Temporal centroid"
                    option: "Spectral flux"
                    option: "Envelope of the section"
                    option: "Similarity to the home object"
                real: "Spatial memory", string$ (memory)
                optionmenu: "Memory behaviour", memWay
                    option: "Recall"
                    option: "Develop"
                    option: "Mirror"
                    option: "Contrast"
                    option: "Partial reconstruction"
                    option: "One after the other"
                boolean: "Keep tables", keep_tables
            clicked = endPause: "Cancel", "Standards", "Back", "Run", 4, 1
            if clicked >= 3
                indep = voice_independence
                diverge = divergence
                reconverge = reconvergence
                nVoices = number_of_voices
                width = stereo_width
                motion = spatial_motion
                trajSource = trajectory_source
                memory = spatial_memory
                memWay = memory_behaviour
            endif
        endif
        if clicked = 0
            # no window (batch use): continue with the preset values
            .page = 4
        elsif clicked = 1
            exitScript ()
        elsif clicked = 2
            @presetValues
            @formOverPreset
        elsif .page > 1 and clicked = 3
            .page -= 1
        else
            .page += 1
        endif
    until .page = 4
endproc

procedure addWarning: .t$
    warn$ = warn$ + "  ! " + .t$ + newline$
    warnCount += 1
endproc

procedure limit: .v, .lo, .hi, .name$
    .r = .v
    if .v = undefined
        .r = .lo
    elsif .v < .lo
        .r = .lo
    elsif .v > .hi
        .r = .hi
    endif
    if .r <> .v
        @addWarning: .name$ + " " + string$ (.v) + " changed to " + string$ (.r)
    endif
endproc

procedure checkValues
    warn$ = ""
    warnCount = 0
    @limit: output_duration, 4, 600, "Output_duration"
    pieceDur = limit.r
    @limit: number_of_sound_objects, 1, 16, "Number_of_sound_objects"
    nObj = limit.r
    @limit: object_duration, 80, 2000, "Object_duration"
    objDur = limit.r / 1000
    @limit: grMin, 5, 500, "Minimum_grain_duration"
    grMin = limit.r
    @limit: grMax, grMin + 1, 1000, "Maximum_grain_duration"
    grMax = limit.r
    @limit: transform, 0, 1.5, "Transformation_strength"
    transform = limit.r
    @limit: identity, 0, 1, "Identity_preservation"
    identity = limit.r
    @limit: fragm, 0, 1, "Fragmentation"
    fragm = limit.r
    @limit: repeatT, 0, 1, "Repetition_tendency"
    repeatT = limit.r
    @limit: density, 0.1, 4, "Figure_density"
    density = limit.r
    @limit: coupling, 0, 1, "Cross_scale_coupling"
    coupling = limit.r
    @limit: sensitivity, 0, 1.5, "Morphological_sensitivity"
    sensitivity = limit.r
    @limit: contrast, 0, 1.5, "Formal_contrast"
    contrast = limit.r
    @limit: recur, 0, 1, "Recurrence"
    recur = limit.r
    @limit: rests, 0, 0.8, "Silence_proportion"
    rests = limit.r
    @limit: indep, 0, 1, "Voice_independence"
    indep = limit.r
    @limit: diverge, 0, 1, "Divergence"
    diverge = limit.r
    @limit: reconverge, 0, 1, "Reconvergence"
    reconverge = limit.r
    @limit: width, 0, 1, "Stereo_width"
    width = limit.r
    @limit: motion, 0, 1, "Spatial_motion"
    motion = limit.r
    @limit: memory, 0, 1, "Spatial_memory"
    memory = limit.r
    @limit: nVoices, 2, 3, "Number_of_voices"
    nVoices = limit.r

    # Fixed placement and Spatial trajectories: a main voice and two that answer
    nV = if strat = 1 or strat = 3 then 3 else nVoices fi

    kindName$# = { "statement", "inversion", "compression", "expansion", "fragment", "return", "object" }
    typeName$# = { "statement", "development", "contrast", "return", "exposition" }
    modelName$# = { "Exposition", "Phrases", "Continuous" }
    stratName$# = { "Fixed placement", "Morphological counterpoint", "Spatial trajectories", "Emergent stereo polyphony" }
    relatName$# = { "Correspondence", "Complementarity", "Independence", "Convergence", "Divergence" }
    wayName$# = { "recalled", "developed", "mirrored", "contrasted", "partly rebuilt" }
    originName$# = { "main", "answer", "linked", "own clock", "shared", "heterophony" }

    writeInfoLine: "=== Multi-scale Morphological Composer v0.1.0: ", presetName$, " ==="
endproc

# ==============================================================================
# ANALYSIS (made once)
# ==============================================================================

# One mono signal for the analysis and for the grains, mean removed.
procedure openSource
    source_id = selected ("Sound")
    source_name$ = selected$ ("Sound")
    .nc = Get number of channels
    fs = Get sampling frequency
    source_dur = Get total duration
    source_t0 = Get start time
    .peak = Get absolute extremum: 0, 0, "None"
    if .peak = undefined
        exitScript: "The Sound contains undefined samples."
    elsif .peak < 1e-7
        exitScript: "The selected Sound is silent."
    elsif source_dur < 0.15
        exitScript: "The Sound must be at least 0.15 s long."
    endif
    how$ = "mono"
    if .nc = 1
        work_id = Copy: "work"
    else
        # Convert to mono averages the channels
        .rms = Get root-mean-square: 0, 0
        work_id = Convert to mono
        .m = Get root-mean-square: 0, 0
        how$ = string$ (.nc) + " channels, averaged"
        if .m < 0.5 * .rms
            removeObject: work_id
            .best = 0
            for .c to .nc
                selectObject: source_id
                .one = Extract one channel: .c
                .r = Get root-mean-square: 0, 0
                if .r > .best
                    .best = .r
                    .which = .c
                endif
                removeObject: .one
            endfor
            selectObject: source_id
            work_id = Extract one channel: .which
            how$ = string$ (.nc) + " channels that cancel each other, so only channel " + string$ (.which) + " is used"
        endif
    endif
    selectObject: work_id
    Shift times to: "start time", 0
    Subtract mean
    if objDur > 0.6 * source_dur
        .old = objDur
        objDur = max (0.08, 0.5 * source_dur)
        @addWarning: "The recording is short: Object_duration is " + string$ (round (1000 * objDur)) + " ms instead of " + string$ (round (1000 * .old))
    endif
    objN = round (objDur * fs)
    objDur = objN / fs
    appendInfoLine: "Source: ", source_name$, " (", fixed$ (source_dur, 2), " s, ", fs, " Hz, ", how$, ")"
endproc

# Descriptors of the frames at 0, 10, 20 ... ms of a Sound that starts at 0:
#   .env#  level    .cen#  spectral centroid (Hz)    .flux#  spectral flux
# Hann window of 23 ms. The Sound counts as silent outside its domain. Long
# Sounds are analysed in blocks, so that the memory needed stays small.
procedure frames: .snd, .n
    .env# = zero# (.n)
    .cen# = zero# (.n)
    .flux# = zero# (.n)
    .half = 512 / 44100
    .done = 0
    while .done < .n
        .a = max (0, .done - 1)
        .z = min (.n, .done + 2000) - 1
        selectObject: .snd
        .part = Extract part: .a * dt - .half - 0.1 * dt, .z * dt + .half + 0.1 * dt, "rectangular", 1, "yes"
        .sg = To Spectrogram: 2 * .half * 1.00001, fs / 2, dt, 43, "Hanning (sine-squared)"
        .mt = To Matrix
        .nb = Get number of rows
        .nx = Get number of columns
        .y1 = Get y of row: 1
        .dy = Get row distance
        .p# = Get all values in row: 1
        .hz# = zero# (.nb)
        for .k to .nb
            .hz# [.k] = .y1 + (.k - 1) * .dy
        endfor
        Formula: "sqrt (max (0, self))"
        .m## = Get all values
        .sum# = columnSums# (.m##)
        .w# = mul# (.hz#, .m##)
        .fl = Copy: "flux"
        Formula: "if col = 1 then 0 else max (0, object [" + string$ (.mt) + ", row, col] - object [" + string$ (.mt) + ", row, col - 1]) fi"
        .d## = Get all values
        .f# = columnSums# (.d##)
        selectObject: .mt
        Formula: "self ^ 2"
        .q## = Get all values
        .q# = columnSums# (.q##)
        removeObject: .part, .sg, .mt, .fl
        for .i from .done to .z
            .c = .i - .a + 1
            if .c <= .nx
                # the unit: the RMS of the windowed signal
                .env# [.i + 1] = sqrt (0.75 * .q# [.c] * .dy * 2 / fs)
                .cen# [.i + 1] = .w# [.c] / (.sum# [.c] + 1e-10)
                .flux# [.i + 1] = .f# [.c] * sqrt (.dy / fs)
            endif
        endfor
        .done = .z + 1
    endwhile
endproc

# .p between 0 and 100, linear between the sorted values
procedure percentile: .v#, .p
    .s# = sort# (.v#)
    .x = 1 + (size (.s#) - 1) * .p / 100
    .i = floor (.x)
    .r = .s# [.i]
    if .i < size (.s#)
        .r += (.x - .i) * (.s# [.i + 1] - .r)
    endif
endproc

procedure analyseSource
    dt = 0.01
    srcN = floor (source_dur / dt) + 1
    appendInfoLine: "Analysing ", srcN, " frames..."
    @frames: work_id, srcN
    srcEnv# = frames.env#
    srcCen# = frames.cen#
    srcFlux# = frames.flux#
    # onsets of the recording: peaks of the flux
    @percentile: srcFlux#, 50
    .mid = percentile.r
    @percentile: srcFlux#, 85
    .gate = max (2 * .mid, percentile.r)
    @percentile: srcEnv#, 95
    .loud = percentile.r
    srcOnset# = zero# (srcN)
    for .i from 2 to srcN - 1
        if srcFlux# [.i] > .gate and srcEnv# [.i] > 0.03 * .loud
            if srcFlux# [.i] >= srcFlux# [.i - 1] and srcFlux# [.i] > srcFlux# [.i + 1]
                srcOnset# [.i] = 1
            endif
        endif
    endfor
    srcOnsets = sum (srcOnset#)
endproc

# Candidates every 80 ms (or more in long recordings). Five descriptors give each
# one a place in a space where every axis has the median 0 and the deviation 1.
# The first object is the most typical one; every other is the one farthest from
# all those already chosen. Quiet places are not candidates.
procedure chooseObjects
    .nf = max (2, round (objDur / dt))
    .first = 0.04
    .last = source_dur - objDur - 0.02
    if .last < .first + 0.08
        .first = 0
        .last = source_dur - objDur
    endif
    .step = 0.08
    if objDur < 0.16
        .step = 0.04
    endif
    while (.last - .first) / .step > 3000
        .step = .step * 2
    endwhile
    # frames that carry sound, for the two gates
    .above = 0
    .v# = zero# (srcN)
    for .i to srcN
        if srcEnv# [.i] > 1e-5
            .above += 1
            .v# [.above] = srcEnv# [.i]
        endif
    endfor
    .w# = zero# (max (1, .above))
    for .i to .above
        .w# [.i] = .v# [.i]
    endfor
    @percentile: .w#, 90
    .gate1 = 0.12 * percentile.r
    @percentile: srcEnv#, 95
    .gate2 = 0.10 * percentile.r

    .max = floor ((.last - .first) / .step) + 2
    for .try to 2
        nCand = 0
        candAt# = zero# (.max)
        .a## = zero## (.max, 5)
        .q = 0
        .at = .first
        while .at <= .last + 1e-9 and .q < .max
            selectObject: work_id
            .r = Get root-mean-square: .at, .at + objDur
            .r = if .r = undefined then 0 else .r fi
            .f0 = ceiling (.at / dt - 1e-6)
            .n = min (.nf, srcN - .f0)
            .se = 0
            .su = 0
            .sc = 0
            .sf = 0
            .s2 = 0
            .active = 0
            for .i to .n
                .x = srcEnv# [.f0 + .i]
                .se += .x
                .s2 += .x ^ 2
                .su += .x * (.i - 1) / max (1, .n - 1)
                .sc += .x * srcCen# [.f0 + .i]
                .sf += srcFlux# [.f0 + .i]
                .active += .x > .gate2
            endfor
            # the second round, for difficult recordings, takes all that sounds
            if .r > 1e-7 and .se > 0 and (.try = 2 or (.r >= .gate1 and .active / .n >= 0.55))
                nCand += 1
                candAt# [nCand] = .at
                .a## [nCand, 1] = ln (.r + 1e-8)
                .a## [nCand, 2] = ln (.sc / .se + 1)
                .a## [nCand, 3] = ln (.sf / .n + 1e-8)
                .a## [nCand, 4] = .su / .se
                .mean = .se / .n
                .a## [nCand, 5] = sqrt (max (0, .s2 / .n - .mean ^ 2)) / .mean
            endif
            .q += 1
            .at = .first + .q * .step
        endwhile
        if nCand >= nObj
            .try = 2
        endif
    endfor
    if nCand = 0
        removeObject: work_id
        selectObject: source_id
        exitScript: "No part of this Sound is loud enough to be a sound object."
    endif

    .z## = zero## (nCand, 5)
    .widest = 0
    for .k to 5
        .c# = zero# (nCand)
        for .i to nCand
            .c# [.i] = .a## [.i, .k]
        endfor
        if .k = 1
            @percentile: .c#, 12
            .quiet = percentile.r
        endif
        @percentile: .c#, 50
        .mean = sum (.c#) / nCand
        .dev# = .c# - .mean
        .sd = sqrt (sum (.dev# * .dev#) / nCand)
        .widest = max (.widest, .sd)
        for .i to nCand
            .z## [.i, .k] = (.c# [.i] - percentile.r) / (.sd + 1e-8)
        endfor
    endfor

    if .widest < 0.05
        @addWarning: "This recording hardly changes: the sound objects are nearly the same, so contrast and position mean little here"
    endif

    # distance to the nearest chosen object
    .near# = zero# (nCand) + 1e30
    .pick# = zero# (nObj)
    .best = 1e30
    for .i to nCand
        .s = 0
        for .k to 5
            .s += .z## [.i, .k] ^ 2
        endfor
        if .s < .best
            .best = .s
            .pick# [1] = .i
        endif
    endfor
    .n = 1
    .gap = 1.25 * objDur
    .go = nObj > 1
    while .go
        .p = .pick# [.n]
        for .i to nCand
            .s = 0
            for .k to 5
                .s += (.z## [.i, .k] - .z## [.p, .k]) ^ 2
            endfor
            .near# [.i] = min (.near# [.i], sqrt (.s))
        endfor
        .found = 0
        while .found = 0 and .gap > 0.02
            .far = -1
            for .i to nCand
                .ok = .a## [.i, 1] >= .quiet and .near# [.i] > 1e-6
                for .q to .n
                    if abs (candAt# [.i] - candAt# [.pick# [.q]]) < .gap - 1e-9
                        .ok = 0
                    endif
                endfor
                if .ok and .near# [.i] > .far
                    .far = .near# [.i]
                    .found = .i
                endif
            endfor
            if .found = 0
                # short recordings: objects may overlap
                .gap = .gap / 2
            endif
        endwhile
        if .found
            .n += 1
            .pick# [.n] = .found
        endif
        .go = .found > 0 and .n < nObj
    endwhile
    if .n < nObj
        @addWarning: "Only " + string$ (.n) + " different sound objects were found (" + string$ (nObj) + " requested)"
        nObj = .n
    endif
    if .gap < 1.24 * objDur
        @addWarning: "The recording is short for this number of objects: some of them overlap"
    endif

    # in the order of their spectral centroid
    objAt# = zero# (nObj)
    objZ## = zero## (nObj, 5)
    objD## = zero## (nObj, 5)
    .rank# = zero# (nObj)
    lead# = zero# (min (3, nObj))
    .taken# = zero# (nObj)
    for .o to nObj
        .low = 1e30
        for .q to nObj
            if .taken# [.q] = 0 and .z## [.pick# [.q], 2] < .low
                .low = .z## [.pick# [.q], 2]
                .m = .q
            endif
        endfor
        .taken# [.m] = 1
        if .m <= size (lead#)
            lead# [.m] = .o
        endif
        objAt# [.o] = candAt# [.pick# [.m]]
        for .k to 5
            objZ## [.o, .k] = .z## [.pick# [.m], .k]
            objD## [.o, .k] = .a## [.pick# [.m], .k]
        endfor
    endfor
endproc

procedure describeObjects
    objSnd# = zero# (nObj)
    objRms# = zero# (nObj)
    objOnset# = zero# (nObj)
    objLocal# = zero# (nObj)
    centre## = zero## (nObj, 4)
    level## = zero## (nObj, 4)
    env## = zero## (nObj, 32)
    env12## = zero## (nObj, 12)
    traj## = zero## (nObj, 32)
    # quarters in which the four identity points are looked for (of 0.32 s)
    .edge# = { 0.015, 0.085, 0.155, 0.225, 0.300 }
    .nf = max (6, floor (objDur / dt + 0.001) + 1)
    # the smoothing of the envelope: a Gaussian of 1.3 points
    .g# = zero# (11)
    for .k to 11
        .g# [.k] = exp (-0.5 * ((.k - 6) / 1.3) ^ 2)
    endfor
    .g# = .g# / sum (.g#)
    for .o to nObj
        selectObject: work_id
        .i0 = floor (objAt# [.o] * fs + 0.001)
        objSnd# [.o] = Extract part: .i0 / fs, (.i0 + objN) / fs, "rectangular", 1, "no"
        objRms# [.o] = Get root-mean-square: 0, 0
        @frames: objSnd# [.o], .nf
        .top = 0
        for .q to 4
            .best = -1
            for .i to .nf
                .t = (.i - 1) * dt
                if .t >= .edge# [.q] * objDur / 0.32 - 1e-9 and .t < .edge# [.q + 1] * objDur / 0.32 - 1e-9
                    if frames.env# [.i] > .best
                        .best = frames.env# [.i]
                        centre## [.o, .q] = .t
                    endif
                endif
            endfor
            if .best < 0
                # objects shorter than the frame grid
                centre## [.o, .q] = objDur * (.q - 0.5) / 4
                .best = objRms# [.o]
            endif
            level## [.o, .q] = .best
            .top = max (.top, .best)
        endfor
        for .q to 4
            level## [.o, .q] = level## [.o, .q] / (.top + 1e-10)
        endfor
        .sumF = sum (frames.flux#)
        .maxF = 0
        for .i to .nf
            .maxF = max (.maxF, frames.flux# [.i])
        endfor
        objOnset# [.o] = .maxF * .nf / (.sumF + 1e-10)
        # local event density: onsets of the recording from 0.5 s before the
        # object to 0.5 s after it, per second
        .a = max (1, round ((objAt# [.o] - 0.5) / dt))
        .b = min (srcN, round ((objAt# [.o] + objDur + 0.5) / dt))
        .c = 0
        for .i from .a to .b
            .c += srcOnset# [.i]
        endfor
        objLocal# [.o] = .c / ((.b - .a + 1) * dt)

        # the envelope that is read over a section
        selectObject: objSnd# [.o]
        .r# = zero# (32)
        for .i to 32
            .r# [.i] = Get root-mean-square: (.i - 1) * objDur / 32, .i * objDur / 32
        endfor
        for .i to 12
            env12## [.o, .i] = Get root-mean-square: (.i - 1) * objDur / 12, .i * objDur / 12
        endfor
        .top = 0
        for .i to 32
            .s = 0
            for .k to 11
                .j = .i + .k - 6
                .j = if .j < 1 then 1 - .j else if .j > 32 then 65 - .j else .j fi fi
                .s += .g# [.k] * .r# [.j]
            endfor
            env## [.o, .i] = .s
            .top = max (.top, .s)
        endfor
        for .i to 32
            env## [.o, .i] = env## [.o, .i] / (.top + 1e-10)
            .j = min (.nf, 1 + round ((.i - 0.5) / 32 * objDur / dt))
            traj## [.o, .i] = frames.cen# [.j]
        endfor
    endfor

    # the network: distances between the objects, 0 = the same, 1 = the largest
    net## = zero## (nObj, nObj)
    .top = 0
    for .o to nObj
        for .q to nObj
            .s = 0
            for .k to 5
                .s += (objZ## [.o, .k] - objZ## [.q, .k]) ^ 2
            endfor
            net## [.o, .q] = sqrt (.s)
            .top = max (.top, sqrt (.s))
        endfor
    endfor
    if .top > 1e-9
        net## = net## * (1 / .top)
    elsif nObj > 1
        @addWarning: "The sound objects cannot be told apart by their morphology"
    endif
    nearest# = zero# (nObj) + 1
    farthest# = zero# (nObj) + 1
    family# = zero# (nObj) + 1
    for .o to nObj
        .lo = 9
        .hi = -1
        for .q to nObj
            if .q <> .o
                if net## [.o, .q] < .lo
                    .lo = net## [.o, .q]
                    nearest# [.o] = .q
                endif
                if net## [.o, .q] > .hi
                    .hi = net## [.o, .q]
                    farthest# [.o] = .q
                endif
            endif
        endfor
        .lo = 9
        for .q to size (lead#)
            if net## [.o, lead# [.q]] < .lo
                .lo = net## [.o, lead# [.q]]
                family# [.o] = .q
            endif
        endfor
    endfor
    # -1 to 1 for the side, 0 to 1 for the distance from the centre
    @spreadOf: 4
    objSide# = spreadOf.r#
    @spreadOf: 3
    objFar# = 0.5 + 0.5 * spreadOf.r#
endproc

# Descriptor .k of the objects around its middle, scaled to -1 ... 1
procedure spreadOf: .k
    .r# = zero# (nObj)
    .lo = 1e30
    .hi = -1e30
    for .o to nObj
        .lo = min (.lo, objD## [.o, .k])
        .hi = max (.hi, objD## [.o, .k])
    endfor
    if .hi - .lo > 1e-6
        for .o to nObj
            .r# [.o] = 2 * (objD## [.o, .k] - .lo) / (.hi - .lo) - 1
        endfor
    endif
endproc

# ==============================================================================
# FIGURES (micro)
# ==============================================================================
#
# Grains   gObj# gCen# gDur# gOn# (from the start of the figure) gAmp#
#          gRev#  0 forwards, 1 backwards, 2 the whole object, level untouched
# Events   evOn# evObj# evKind# evVoice# evSec# evFrom# evTo# (grains) evLen#
#          evWay#  1 main, 2 answer (POC), 3 linked to a main figure, 4 own
#                  clock, 5 second half of a shared figure, 6 heterophony
#          evMain# the event it is linked to    evU#  section envelope there
#          evP0# evP1#  position at the start and the end, -1 left, 1 right

procedure prepareLists
    maxE = 6000
    maxG = 48000
    gObj# = zero# (maxG)
    gCen# = zero# (maxG)
    gDur# = zero# (maxG)
    gOn# = zero# (maxG)
    gAmp# = zero# (maxG)
    gRev# = zero# (maxG)
    evOn# = zero# (maxE)
    evObj# = zero# (maxE)
    evKind# = zero# (maxE)
    evVoice# = zero# (maxE)
    evSec# = zero# (maxE)
    evFrom# = zero# (maxE)
    evTo# = zero# (maxE)
    evLen# = zero# (maxE)
    evWay# = zero# (maxE)
    evMain# = zero# (maxE)
    evU# = zero# (maxE)
    evP0# = zero# (maxE)
    evP1# = zero# (maxE)
    nG = 0
    nE = 0
    isFull = 0
    foreign = 0
    omitted = 0
    repeated = 0
    quoted = 0
    # rows: statement, inversion, compression, expansion, fragment, return
    figN# = { 4, 5, 6, 5, 4, 4 }
    figTo## = { { 1, 2, 3, 4, 0, 0 }, { 4, 3, 2, 1, 2, 0 }, { 1, 3, 2, 4, 3, 4 }, { 1, 2, 3, 2, 4, 0 }, { 3, 1, 3, 4, 0, 0 }, { 1, 2, 3, 4, 0, 0 } }
    figDur## = { { 0.065, 0.045, 0.075, 0.100, 0, 0 }, { 0.045, 0.060, 0.032, 0.060, 0.095, 0 }, { 0.030, 0.022, 0.037, 0.025, 0.042, 0.065 }, { 0.060, 0.085, 0.045, 0.090, 0.125, 0 }, { 0.032, 0.045, 0.022, 0.110, 0, 0 }, { 0.075, 0.060, 0.085, 0.110, 0, 0 } }
    figFac# = { 1, 0.9, 0.57, 1.48, 0.88, 1.1 }
    gapOf# = { 0.055, 0.075, 0.105, 0.140 }
    # what a second voice makes of a figure
    sameWay# = { 6, 1, 5, 6, 3, 1, 1 }
    otherWay# = { 5, 1, 4, 3, 4, 2, 2 }
    # other grain sizes need other distances between the grains
    gapStretch = sqrt (sqrt (grMin * grMax) / sqrt (10 * 180))
    # fragmentation above the level of the POC leaves grains out
    moreFrag = max (0, (fragm - 0.25) / 0.75)
endproc

procedure addGrain: .o, .c, .d, .at, .amp, .rev
    if nG < maxG
        nG += 1
        gObj# [nG] = .o
        gCen# [nG] = .c
        gDur# [nG] = .d
        gOn# [nG] = .at
        gAmp# [nG] = .amp
        gRev# [nG] = .rev
        makeFigure.len = max (makeFigure.len, .at + .d)
    else
        isFull = 1
    endif
endproc

# One figure of object .o. .scale stretches its time, .amp is its level.
procedure makeFigure: .o, .kind, .scale, .amp
    .from = nG + 1
    .len = 0
    if .kind = 7
        @addGrain: .o, objDur / 2, objDur, 0, 1, 2
    else
        .n = figN# [.kind]
        .fac = figFac# [.kind] ^ transform * .scale * gapStretch
        .t = 0.018
        for .j to .n
            .i = figTo## [.kind, .j]
            .d = figDur## [.kind, .j]
            .rev = .kind = 2 and (.j = 2 or .j = 4)
            if transform <> 1
                if (.j - 0.5) / .n > transform
                    # a weak transformation keeps the order of the statement
                    .i = min (.j, 4)
                    .rev = 0
                endif
                .d = figDur## [1, .i] ^ (1 - transform) * .d ^ transform
            endif
            .d = min (0.18, .d * .scale)
            if grMin <> 10 or grMax <> 180
                .d = grMin / 1000 * (grMax / grMin) ^ (ln (max (0.005, .d) / 0.010) / ln (18))
                .d = min (grMax / 1000, max (grMin / 1000, .d))
            endif
            .d = min (.d, 0.95 * objDur)
            .c = centre## [.o, .i]
            .lev = level## [.o, .i]
            .g = .o
            if identity < 1
                if randomUniform (0, 1) < 0.5 * (1 - identity) and nObj > 1
                    # a grain of the most similar object
                    .g = nearest# [.o]
                    .c = centre## [.g, .i]
                    foreign += 1
                endif
                .c += randomUniform (-0.25, 0.25) * (1 - identity) * objDur
            endif
            .a = (1 - 0.28 * sensitivity * (1 - .lev)) * (0.84 + 0.16 * cos ((.j - 1) * 1.1)) * .amp
            .play = 1
            if moreFrag > 0 and .j > 1
                if randomUniform (0, 1) < 0.5 * moreFrag
                    .play = 0
                    omitted += 1
                endif
            endif
            if .play
                @addGrain: .g, .c, .d, .t, .a, .rev
                .again = repeatT > 0
                .count = 0
                while .again
                    .again = 0
                    if .count < 2 and randomUniform (0, 1) < 0.5 * repeatT
                        # the grain is struck again, shorter and weaker
                        .t += 0.75 * .d
                        .d = max (grMin / 1000, 0.85 * .d)
                        .a = 0.85 * .a
                        @addGrain: .g, .c, .d, .t, .a, .rev
                        repeated += 1
                        .count += 1
                        .again = 1
                    endif
                endwhile
            endif
            .t += gapOf# [.i] * (1 + sensitivity * (0.30 - 0.55 * .lev)) * .fac
        endfor
    endif
    .to = nG
endproc

procedure addEvent: .t, .o, .kind, .v, .sec, .way, .main, .u
    if nE < maxE and makeFigure.to >= makeFigure.from
        nE += 1
        evOn# [nE] = .t
        evObj# [nE] = .o
        evKind# [nE] = .kind
        evVoice# [nE] = .v
        evSec# [nE] = .sec
        evFrom# [nE] = makeFigure.from
        evTo# [nE] = makeFigure.to
        evLen# [nE] = makeFigure.len
        evWay# [nE] = .way
        evMain# [nE] = .main
        evU# [nE] = .u
    else
        isFull = 1
    endif
endproc

# ==============================================================================
# FORM (macro)
# ==============================================================================

procedure smooth: .x
    .x = min (1, max (0, .x))
    .r = .x * .x * (3 - 2 * .x)
endproc

# Independence of the voices at progress .x (0 to 1) of the piece
procedure independence: .x
    .r = indep
    @smooth: .x
    if relat = 4
        .r = indep * (1 - smooth.r)
    elsif relat = 5
        .r = indep * smooth.r
    endif
    @smooth: .x / 0.55
    .r += (1 - .r) * diverge * smooth.r
    @smooth: (.x - 0.65) / 0.3
    .r = .r * (1 - reconverge * smooth.r)
endproc

# The POC numbers its six objects from the darkest (1) to the brightest (6).
# .turn moves the plan to other objects when a type of section comes again.
procedure planned: .p, .turn
    .q = (.p - 1 + .turn) mod 6
    .r = 1 + round (.q * (nObj - 1) / 5)
endproc

# Section envelope of object .o at .x (0 to 1); below, coupling 0 = no relation
procedure readEnv: .o, .x
    if links = 2
        # an object with a late centre of energy moves the section to its end
        .c = min (0.75, max (0.25, objD## [.o, 4]))
        .x = max (0, .x) ^ (1 + coupling * (ln (0.5) / ln (.c) - 1))
    endif
    .p = 1 + min (1, max (0, .x)) * 31
    .i = min (31, floor (.p))
    .raw = env## [.o, .i] + (.p - .i) * (env## [.o, .i + 1] - env## [.o, .i])
    .m = 0
    if coupling < 1
        for .k to 32
            .m += env## [.o, .k] / 32
        endfor
    endif
    .r = (1 - coupling) * .m + coupling * .raw
endproc

# The object whose place in the vocabulary (dark to bright) is the place of the
# anchor's own spectrum at this moment
procedure spectralLink: .o, .x
    .lo = 1e30
    .hi = -1
    for .k to 32
        if env## [.o, .k] > 0.1
            .lo = min (.lo, traj## [.o, .k])
            .hi = max (.hi, traj## [.o, .k])
        endif
    endfor
    .c = traj## [.o, 1 + round (min (1, max (0, .x)) * 31)]
    .c = min (.hi, max (.lo, .c))
    .r = 1 + round ((.c - .lo) / max (1e-6, .hi - .lo) * (nObj - 1))
endproc

# The network: from the present object of voice .v to the next one. .want is the
# distance looked for; objects heard long ago are preferred a little.
procedure nextObject: .v, .want
    .cur = netCur# [.v]
    netStep# [.v] = netStep# [.v] + 1
    .r = .cur
    .best = 1e30
    for .q to nObj
        if .q <> .cur
            .s = sensitivity * abs (net## [.cur, .q] - .want) + 0.4 / (1 + netStep# [.v] - netSeen## [.v, .q]) + randomUniform (0, 0.3)
            if .s < .best
                .best = .s
                .r = .q
            endif
        endif
    endfor
endproc

procedure heard: .v, .o
    netCur# [.v] = .o
    netSeen## [.v, .o] = netStep# [.v]
endproc

procedure compose
    @prepareLists
    @planSections
    appendInfoLine: "Composing ", nS, " sections..."
    netCur# = zero# (nV) + home
    netStep# = zero# (nV)
    netSeen## = zero## (nV, nObj)
    restFrom# = zero# (maxE)
    restTo# = zero# (maxE)
    nRest = 0
    restEnd = 0
    firstEnd = 0
    for sec to nS
        secA = nE + 1
        if formMode = 1
            @expositionSection
        elsif formMode = 2
            @phraseSection
        else
            @continuousSection
        endif
        secB = nE
        if strat = 2 or strat = 4
            for v from 2 to nV
                @secondVoice
            endfor
        endif
        if sec = 1
            firstEnd = secB
        endif
    endfor
    if isFull
        @addWarning: "The lists of events are full; the end of the piece has fewer figures"
    endif
endproc

# Statement, development, contrast ... return. Four sections of 6 s in the POC.
procedure planSections
    if formMode = 1
        nS = max (1, round (pieceDur / 4))
    else
        nS = max (1, round (pieceDur / 6))
    endif
    secLen = pieceDur / nS
    secType# = zero# (nS)
    secAnchor# = zero# (nS)
    secRate# = zero# (nS)
    secScale# = zero# (nS)
    secMain# = zero# (nS)
    secTurn# = zero# (nS)
    .anchor# = { 2, 6, 3, 2 }
    .main# = { 1, 3, 4, 6 }
    if formMode = 2
        # figures per second of the POC phrases
        .rate# = { 0.8, 1.3, 0.8, 0.8 }
        .scale# = { 1, 1, 1, 1 }
    else
        .rate# = { 2.8, 5.3, 2.5, 3.3 }
        .scale# = { 0.94, 0.69, 1.20, 0.98 }
    endif
    .r0 = (.rate# [1] * .rate# [2] * .rate# [3] * .rate# [4]) ^ 0.25
    .s0 = (.scale# [1] * .scale# [2] * .scale# [3] * .scale# [4]) ^ 0.25
    @planned: 2, 0
    home = planned.r
    .median = 0
    for .o to nObj
        .median += objLocal# [.o] / nObj
    endfor
    for .k to nS
        if formMode = 1
            secType# [.k] = 5
            secAnchor# [.k] = (.k - 1) mod nObj + 1
            secRate# [.k] = 1.2
            secScale# [.k] = 0.9
            secMain# [.k] = 1
        else
            .t = if .k = 1 then 1 else if .k = nS then 4 else 2 + (.k mod 2) fi fi
            # the same type again: the plan moves on to other objects
            .turn = if .t = 2 or .t = 3 then floor ((.k - 2) / 2) else 0 fi
            secType# [.k] = .t
            secTurn# [.k] = .turn
            @planned: .anchor# [.t], .turn
            secAnchor# [.k] = planned.r
            secRate# [.k] = .r0 * (.rate# [.t] / .r0) ^ contrast
            secScale# [.k] = .s0 * (.scale# [.t] / .s0) ^ contrast
            secMain# [.k] = .main# [.t]
            if links = 2
                # events around the object in the recording -> rate of the section
                .f = (objLocal# [planned.r] + 0.5) / (.median + 0.5)
                secRate# [.k] = secRate# [.k] * min (1.4, max (0.7, .f)) ^ coupling
            endif
        endif
    endfor
endproc

# An object as it was recorded, then what can be made from it (01_micro_syntax)
procedure expositionSection
    .o = secAnchor# [sec]
    .t0 = (sec - 1) * secLen
    .f = secLen / 4
    .cycle = floor ((sec - 1) / nObj)
    if .cycle mod 2 = 0
        .kind# = { 1, 2, 3, 4, 5, 6 }
        .scale# = { 0.92, 0.83, 0.86, 0.9, 0.95, 1 }
    else
        .kind# = { 4, 5, 6, 1, 2, 3 }
        .scale# = { 0.9, 0.95, 1, 0.92, 0.83, 0.86 }
    endif
    @makeFigure: .o, 7, 1, 1
    @addEvent: .t0 + 0.15, .o, 7, 1, sec, 1, 0, 0.6
    .n = min (12, max (1, round (3 * density * (1 - rests))))
    .three# = { 0.80, 1.65, 2.47 }
    for .j to .n
        if .n = 3
            .at = .three# [.j]
        else
            .at = 0.80 + (.j - 1) * 2.5 / .n
        endif
        .k = .kind# [(.j - 1) mod 6 + 1]
        if moreFrag > 0
            if randomUniform (0, 1) < moreFrag
                .k = 5
            endif
        endif
        @makeFigure: .o, .k, .scale# [(.j - 1) mod 6 + 1], 1
        @addEvent: .t0 + .at * .f, .o, .k, 1, sec, 1, 0, 0.6
    endfor
    netCur# [1] = .o
endproc

# A few figures, placed by the envelope of the anchor (02_cross_scale)
procedure phraseSection
    .t = secType# [sec]
    .f = secLen / 6
    if .t = 1
        .obj# = { 2, 4, 2, 1 }
        .kind# = { 1, 1, 2, 4 }
        .scale# = { 0.90, 0.85, 0.95, 1 }
        .amp# = { 0.95, 0.86, 0.85, 0.78 }
    elsif .t = 2
        .obj# = { 2, 6, 4, 2, 5, 6 }
        .kind# = { 3, 5, 3, 3, 2, 3 }
        .scale# = { 0.82, 0.82, 0.86, 0.90, 0.86, 0.85 }
        .amp# = { 1, 0.90, 0.95, 1, 0.88, 0.80 }
    elsif .t = 3
        .obj# = { 3, 1, 5, 4 }
        .kind# = { 4, 5, 4, 2 }
        .scale# = { 1.05, 1, 1.05, 0.90 }
        .amp# = { 0.80, 0.82, 0.85, 0.90 }
    else
        .obj# = { 2, 4, 2, 1 }
        .kind# = { 1, 2, 6, 6 }
        .scale# = { 0.92, 0.88, 1.06, 1.02 }
        .amp# = { 0.95, 0.86, 0.95, 0.78 }
    endif
    .m = size (.obj#)
    .n = min (60, max (1, round (.m * density * secLen / 6)))
    # In the POC the main object governs every phrase; with all links each phrase
    # is governed by its own anchor.
    .a = if links = 2 then secAnchor# [sec] else home fi
    .top = 0
    for .i to 12
        .top = max (.top, env12## [.a, .i])
    endfor
    .cdf# = zero# (13)
    .mean = 0
    for .i to 12
        .mean += env12## [.a, .i] / (.top + 1e-9) / 12
    endfor
    for .i to 12
        .cdf# [.i + 1] = .cdf# [.i] + 0.38 + 0.62 * (coupling * env12## [.a, .i] / (.top + 1e-9) + (1 - coupling) * .mean)
    endfor
    .cdf# = .cdf# / .cdf# [13]
    for .j to .n
        .q = if .n = 1 then 0.035 else 0.035 + 0.765 * (.j - 1) / (.n - 1) fi
        .i = 1
        while .i < 12 and .cdf# [.i + 1] < .q
            .i += 1
        endwhile
        .x = (.i - 1 + (.q - .cdf# [.i]) / (.cdf# [.i + 1] - .cdf# [.i])) / 12
        @readEnv: .a, .x
        .u = readEnv.r
        .c = (.j - 1) mod .m + 1
        @planned: .obj# [.c], secTurn# [sec] + floor ((.j - 1) / .m)
        .o = planned.r
        .kind = .kind# [.c]
        .s = .scale# [.c]
        .amp = .amp# [.c]
        if links = 2 and .j > 1
            # the level at this moment also sets size and strength, and the
            # spectrum of the anchor leads to the object
            .s = .s * (1 + coupling * 0.35 * (0.6 - .u))
            .amp = .amp * (1 + coupling * 0.35 * (.u - 0.6))
            if randomUniform (0, 1) < 0.75 * coupling
                @spectralLink: .a, .x
                .o = spectralLink.r
            endif
        endif
        if contrast <> 1
            .s = .s * (secScale# [sec] * figFac# [secMain# [sec]]) ^ (0.5 * (contrast - 1))
        endif
        @changeKind: .kind, .j - 1
        .kind = changeKind.r
        # rests: the phrase is pressed together, silence follows it
        .at = (sec - 1) * secLen + (.x * 4.9 * (1 - rests) + 0.15) * .f
        @makeFigure: .o, .kind, .s, .amp
        @addEvent: .at, .o, .kind, 1, sec, 1, 0, .u
        netCur# [1] = .o
    endfor
    if rests > 0
        nRest += 1
        restFrom# [nRest] = .at + makeFigure.len
        restTo# [nRest] = sec * secLen
    endif
endproc

# Fragmentation and formal contrast change the kind of a figure. .slot = its
# number in the section; every fourth figure of the POC is a fragment.
procedure changeKind: .kind, .slot
    .r = .kind
    if formMode = 3
        if .slot mod 4 = 3
            .r = 5
            if fragm < 0.25
                if randomUniform (0, 1) > fragm / 0.25
                    .r = secMain# [sec]
                endif
            endif
        elsif .slot mod 4 = 2
            .r = 2
        elsif contrast < 1
            if randomUniform (0, 1) > contrast
                .r = 1
            endif
        endif
    elsif fragm < 0.25 and .r = 5
        if randomUniform (0, 1) > fragm / 0.25
            .r = 1
        endif
    endif
    if moreFrag > 0
        if randomUniform (0, 1) < moreFrag
            .r = 5
        endif
    endif
endproc

# A stream of figures (05_continuous, dense.py)
procedure continuousSection
    .t = secType# [sec]
    .t0 = (sec - 1) * secLen
    .a = secAnchor# [sec]
    if .t = 1 or .t = 4
        .plan# = { 2, 4, 2, 1 }
    elsif .t = 2
        .plan# = { 2, 6, 4, 2, 5, 6 }
    else
        .plan# = { 3, 1, 5, 4 }
    endif
    .m = size (.plan#)
    .wants# = { 0.3, 0.5, 1, 0.2 }
    .want = .wants# [.t]
    .time = max (0.10, restEnd - .t0)
    .j = 0
    .groupFrom = .time
    .groupN = 0
    .groupEnd = 0
    while .time < secLen - 0.65 and isFull = 0
        .x = .time / (secLen - 0.5)
        @readEnv: .a, .x
        .u = readEnv.r

        # which object
        if path = 1
            @planned: .plan# [.j mod .m + 1], secTurn# [sec]
            .o = planned.r
        elsif .j = 0 or (.t = 4 and .j mod 2 = 0)
            .o = if .t = 1 or .t = 4 then home else .a fi
        else
            @nextObject: 1, .want
            .o = nextObject.r
        endif
        if links = 2 and .j mod 2 = 1
            if randomUniform (0, 1) < coupling
                @spectralLink: .a, .x
                .o = spectralLink.r
            endif
        endif
        @changeKind: secMain# [sec], .j
        .kind = changeKind.r
        if recur > 0 and firstEnd > 0
            if randomUniform (0, 1) < recur
                # a figure of the first section is quoted
                .q = randomInteger (1, firstEnd)
                .o = evObj# [.q]
                .kind = evKind# [.q]
                quoted += 1
            endif
        endif
        if repeatT > 0 and .j > 0
            if randomUniform (0, 1) < 0.5 * repeatT
                .o = netCur# [1]
            endif
        endif
        @heard: 1, .o

        .scale = secScale# [sec] * (0.85 + 0.25 * (1 - .u))
        @makeFigure: .o, .kind, .scale, 0.65 + 0.32 * .u
        @addEvent: .t0 + .time, .o, .kind, 1, sec, 1, 0, .u
        .main = nE
        .groupEnd = max (.groupEnd, .time + makeFigure.len)
        if strat = 1 or strat = 3
            # the answers of the POC
            .rule = ((.t = 2 or .t = 3) and (.j mod 3 = 1 or .u > 0.72)) or (.t = 4 and .j mod 6 = 2)
            @independence: (.t0 + .time) / pieceDur
            .ind = independence.r
            if .ind < 0.5 and .rule
                .rule = randomUniform (0, 1) < .ind / 0.5
            elsif .ind > 0.5 and .rule = 0
                .rule = randomUniform (0, 1) < 1.2 * (.ind - 0.5)
            endif
            if .rule
                .k2 = if .t = 2 then 4 else 3 fi
                if relat = 1
                    .o2 = .o
                    .k2 = sameWay# [.kind]
                elsif relat = 3
                    if path = 1
                        @planned: .plan# [(.j + 1) mod .m + 1], secTurn# [sec]
                        .o2 = planned.r
                    else
                        .o2 = nearest# [.o]
                    endif
                else
                    .o2 = .o
                    .k2 = otherWay# [.kind]
                endif
                .v = 2 + .j mod 2
                @makeFigure: .o2, .k2, 0.88, 0.48
                @addEvent: .t0 + .time + 0.13, .o2, .k2, .v, sec, 2, .main, .u
                .groupEnd = max (.groupEnd, .time + 0.13 + makeFigure.len)
            endif
        endif

        .time += 1 / (secRate# [sec] * density * (0.47 + 0.92 * .u))
        .j += 1
        .groupN += 1
        if rests > 0 and .groupN >= 3 + sec mod 2
            # a rest in proportion to the group that has just been heard
            .len = (.groupEnd - .groupFrom) * rests / (1 - rests)
            nRest += 1
            restFrom# [nRest] = .t0 + .groupEnd
            .time = max (.time, .groupEnd + .len)
            restTo# [nRest] = .t0 + .time
            restEnd = .t0 + .time
            .groupFrom = .time
            .groupN = 0
        endif
    endwhile
endproc

# Voice v in section sec, for Counterpoint and Emergent. Main figures secA to
# secB exist already. The more independent the voice is, the fewer of them it
# answers and the more figures it makes by its own clock.
procedure secondVoice
    .t0 = (sec - 1) * secLen
    .seen = 0
    for .m from secA to secB
        @independence: evOn# [.m] / pieceDur
        .ind = independence.r
        @ownShare: .ind
        .link = randomUniform (0, 1) >= ownShare.r
        if v = 3
            # the third voice answers every other figure only
            .seen += 1
            .link = .link and .seen mod 2 = 0
        endif
        .o = evObj# [.m]
        .kind = evKind# [.m]
        .len = evLen# [.m]
        if .link and (strat = 2 or .ind >= 0.12)
            .n = evTo# [.m] - evFrom# [.m] + 1
            if strat = 4 and .ind < 0.30
                # one figure for two voices: the second takes its last grains
                if v = 2 and .n > 1
                    .h = evTo# [.m] - floor (.n / 2)
                    makeFigure.from = .h + 1
                    makeFigure.to = evTo# [.m]
                    makeFigure.len = .len
                    evTo# [.m] = .h
                    @addEvent: evOn# [.m], .o, .kind, v, sec, 5, .m, evU# [.m]
                endif
            else
                .way = 3
                .o2 = .o
                if strat = 4 and .ind < 0.55
                    .way = 6
                    .k2 = .kind
                    .s = 1.15
                    .shift = 0.4
                else
                    .s = 0.95
                    if relat = 1
                        .k2 = sameWay# [.kind]
                        .shift = 1
                    elsif relat = 3
                        .o2 = nearest# [.o]
                        .k2 = otherWay# [.kind]
                        .shift = 1.5
                    else
                        .k2 = otherWay# [.kind]
                        .shift = 1.5
                    endif
                endif
                if .k2 = 7
                    .k2 = 1
                endif
                # it enters by the inner rhythm of the figure that it answers,
                # so the distance between the voices is never constant
                .g = min (evTo# [.m], evFrom# [.m] + 1)
                .g2 = min (evTo# [.m], evFrom# [.m] + 2)
                .d = if .shift > 1 then gOn# [.g2] else .shift * gOn# [.g] fi
                if .kind = 7
                    .d = objDur * 0.5
                endif
                if v = 3
                    .d = .d * 1.6
                    .s = .s * 1.1
                endif
                @makeFigure: .o2, .k2, .s * secScale# [sec] * (0.85 + 0.25 * (1 - evU# [.m])), 0.9 * (0.65 + 0.32 * evU# [.m])
                @addEvent: evOn# [.m] + .d, .o2, .k2, v, sec, .way, .m, evU# [.m]
            endif
        endif
    endfor

    # own development: another anchor, another speed, own way in the network
    .a = farthest# [secAnchor# [sec]]
    if v = 3
        .a = nearest# [.a]
    endif
    .speed = if v = 2 then 0.8 else 0.6 fi
    .time = if v = 2 then 0.35 else 0.60 fi
    .j = 0
    .wants# = { 0.3, 0.5, 0.8, 0.2, 0.5 }
    .want = .wants# [secType# [sec]]
    while .time < secLen - 0.65 and isFull = 0
        @independence: (.t0 + .time) / pieceDur
        @ownShare: independence.r
        @readEnv: .a, .time / (secLen - 0.5)
        .u = readEnv.r
        .on = .t0 + .time
        .ok = randomUniform (0, 1) < ownShare.r
        for .q to nRest
            if .on > restFrom# [.q] - 0.15 and .on < restTo# [.q]
                .ok = 0
            endif
        endfor
        if .ok
            @nextObject: v, .want
            .o = nextObject.r
            @heard: v, .o
            .kind = otherWay# [secMain# [sec]]
            if .j mod 3 = 2
                .kind = 2
            endif
            @changeKind: .kind, 0
            if changeKind.r = 5
                .kind = 5
            endif
            @makeFigure: .o, .kind, secScale# [sec] * (0.85 + 0.25 * (1 - .u)), 0.9 * (0.65 + 0.32 * .u)
            @addEvent: .on, .o, .kind, v, sec, 4, 0, .u
        endif
        .j += 1
        .time += 1 / (.speed * secRate# [sec] * density * (0.47 + 0.92 * .u))
    endwhile
endproc

# The part of a second voice that is its own
procedure ownShare: .ind
    .r = if strat = 4 then max (0, (.ind - 0.45) / 0.55) else .ind fi
endproc

# ==============================================================================
# SPACE
# ==============================================================================

# The place of every figure, in the order of time. Position 0 = centre.
procedure placeFigures
    # order of time: the number of the event is hidden in the key
    .key# = zero# (nE)
    for .i to nE
        .key# [.i] = round (evOn# [.i] * 1e6) * 10000 + .i
    endfor
    .key# = sort# (.key#)
    order# = zero# (nE)
    .last# = zero# (nV)
    .lastOn# = zero# (nV) - 1
    .lastObj# = zero# (nV)
    memPos# = zero# (nObj)
    memN# = zero# (nObj)
    memAt# = zero# (nObj)
    .famPos# = zero# (3)
    .famN# = zero# (3)
    memCount# = zero# (5)
    memFamily = 0
    .side# = { -1, 1, 0 }
    .fixed# = { 0, -1, 1 }
    evMem# = zero# (maxE)
    for .n to nE
        .i = .key# [.n] - 10000 * floor (.key# [.n] / 10000)
        order# [.n] = .i
        .v = evVoice# [.i]
        .o = evObj# [.i]
        @independence: evOn# [.i] / pieceDur
        .ind = independence.r
        if strat = 1
            .p = width * .fixed# [.v]
            evP0# [.i] = .p
            evP1# [.i] = .p
        else
            if strat = 2
                # the more related the voices are, the nearer they come
                .p = .side# [.v] * width * (1 - 0.6 * motion * (1 - .ind))
                # and each figure leans to the side of its object
                .p += 0.35 * motion * width * objSide# [.o] * min (1, sensitivity)
            else
                @bySound: .o, evU# [.i], .last# [.v] / max (0.01, width), .lastObj# [.v]
                .p = width * bySound.r
                if strat = 4
                    .open = min (1, .ind / 0.3)
                    .p = width * .side# [.v] * .open * (0.35 + 0.35 * .ind) + 0.5 * .open * .p
                endif
            endif
            .new = .p
            if memory > 0
                .force = memory
                if strat = 4
                    .force = memory * min (1, .ind / 0.3)
                endif
                if memN# [.o] > 0 and .n - memAt# [.o] >= 3
                    .way = if memWay = 6 then (memN# [.o] - 1) mod 5 + 1 else memWay fi
                    .old = memPos# [.o]
                    if .way = 1
                        .t = .old
                    elsif .way = 2
                        # farther out in the same direction, further each time
                        .t = .old * (1 + 0.3 * memN# [.o])
                    elsif .way = 3
                        .t = -.old
                    elsif .way = 4
                        .t = if .old > 0 then .old - width else .old + width fi
                    else
                        .t = 0.5 * .old + 0.5 * .new
                    endif
                    .p = (1 - .force) * .p + .force * .t
                    if .force > 0.02
                        memCount# [.way] = memCount# [.way] + 1
                        evMem# [.i] = .way
                    endif
                    memN# [.o] = memN# [.o] + 1
                elsif memN# [.o] = 0
                    if .famN# [family# [.o]] > 0
                        # a new object of a known family begins near it
                        .p = (1 - 0.5 * .force) * .p + 0.5 * .force * .famPos# [family# [.o]]
                        memFamily += 1
                    endif
                endif
            endif
            .p = min (width, max (-width, .p))
            if .lastOn# [.v] < 0
                .from = .p
            else
                # a voice needs time to cross the field
                .most = 0.25 + 1.2 * (evOn# [.i] - .lastOn# [.v])
                .p = .last# [.v] + min (.most, max (-.most, .p - .last# [.v]))
                .from = (1 - motion) * .p + motion * .last# [.v]
            endif
            evP0# [.i] = .from
            evP1# [.i] = .p
            if memN# [.o] = 0
                memN# [.o] = 1
                memPos# [.o] = .p
                if .famN# [family# [.o]] = 0
                    .famN# [family# [.o]] = 1
                    .famPos# [family# [.o]] = .p
                endif
            endif
            memAt# [.o] = .n
            .last# [.v] = .p
        endif
        .lastOn# [.v] = evOn# [.i]
        .lastObj# [.v] = .o
    endfor
endproc

# Position (-1 to 1) that follows from the sound. .was = the last position of
# the voice, .prev = the object heard there.
procedure bySound: .o, .u, .was, .prev
    if trajSource = 3
        .r = 2 * objFar# [.o] - 1
    elsif trajSource = 4
        .r = 2 * .u - 1
    elsif trajSource = 5
        .r = 2 * net## [home, .o] - 1
    else
        .r = objSide# [.o]
    endif
    # sensitivity below 1 pulls the middle values to the centre
    .a = abs (.r)
    .r = (if .r < 0 then -1 else 1 fi) * .a ^ (1 / (0.4 + sensitivity))
    if trajSource = 1
        # flux sets the distance from the centre; the field opens and closes
        # with the envelope of the section
        .r = .r * (0.45 + 0.55 * objFar# [.o]) * (0.7 + 0.45 * .u)
        if .prev > 0
            .d = net## [.prev, .o]
            if .d > 0.6 and .r * .was > 0
                .r = -.r
            endif
            .keep = min (0.9, 0.7 * sensitivity) * max (0, 1 - 1.6 * .d)
            .r = (1 - .keep) * .r + .keep * .was
        endif
    endif
    .r = min (1, max (-1, .r))
endproc

# Figures and positions are dealt to the events by chance. Onsets, voices and
# the two sets themselves stay as they are.
procedure shuffleControl
    .a# = zero# (nE)
    .b# = zero# (nE)
    for .i to nE
        .a# [.i] = .i
        .b# [.i] = .i
    endfor
    .a# = shuffle# (.a#)
    .b# = shuffle# (.b#)
    .o# = evObj#
    .k# = evKind#
    .f# = evFrom#
    .t# = evTo#
    .l# = evLen#
    .p# = evP0#
    .q# = evP1#
    for .i to nE
        evObj# [.i] = .o# [.a# [.i]]
        evKind# [.i] = .k# [.a# [.i]]
        evFrom# [.i] = .f# [.a# [.i]]
        evTo# [.i] = .t# [.a# [.i]]
        evLen# [.i] = .l# [.a# [.i]]
        evP0# [.i] = .p# [.b# [.i]]
        evP1# [.i] = .q# [.b# [.i]]
    endfor
endproc

# ==============================================================================
# SOUND
# ==============================================================================

procedure render
    total = pieceDur
    for .i to nE
        total = max (total, evOn# [.i] + evLen# [.i] + 0.01)
    endfor
    outN = ceiling (total * fs)
    total = outN / fs
    voice# = zero# (nV)
    for .v to nV
        voice# [.v] = Create Sound from formula: "voice", 2, 0, total, fs, "0"
    endfor
    withMono = output = 2 or output = 3
    if withMono
        mono_id = Create Sound from formula: "mono", 1, 0, total, fs, "0"
    endif
    .count = 0
    for .i to nE
        .count += evTo# [.i] - evFrom# [.i] + 1
    endfor
    nGrains = .count
    appendInfoLine: "Rendering ", nE, " figures, ", nGrains, " grains..."
    # energy of each voice in steps of 50 ms, for the report
    binDur = 0.05
    nBin = ceiling (total / binDur)
    act## = zero## (nV, nBin)
    onset# = zero# (nBin)
    grainAt# = zero# (maxG)
    grainRms# = zero# (maxG)
    grainEv# = zero# (maxG)
    .mark = 0.25
    for .n to nE
        .i = order# [.n]
        .v = evVoice# [.i]
        # The energy of the grains sets how far the figure has moved
        .sum = 0
        for .g from evFrom# [.i] to evTo# [.i]
            .sum += gAmp# [.g] ^ 2 * gDur# [.g]
        endfor
        .done = 0
        .b = max (1, min (nBin, ceiling (evOn# [.i] / binDur)))
        onset# [.b] = onset# [.b] + 1
        for .g from evFrom# [.i] to evTo# [.i]
            .p0 = evP0# [.i] + (evP1# [.i] - evP0# [.i]) * .done / (.sum + 1e-20)
            .done += gAmp# [.g] ^ 2 * gDur# [.g]
            .p1 = evP0# [.i] + (evP1# [.i] - evP0# [.i]) * .done / (.sum + 1e-20)
            @grain: .g
            .at = round (evOn# [.i] * fs) + round (gOn# [.g] * fs)
            @mixGrain: voice# [.v], .at, .p0, .p1
            grainAt# [.g] = .at / fs
            grainRms# [.g] = grain.rms * grain.gain
            grainEv# [.g] = .i
            for .b from max (1, floor (.at / fs / binDur) + 1) to min (nBin, floor ((.at + grain.n) / fs / binDur) + 1)
                act## [.v, .b] = act## [.v, .b] + grainRms# [.g] ^ 2
            endfor
            if withMono
                @mixMono: mono_id, .at
            endif
            removeObject: grain.id
        endfor
        if .n / nE >= .mark
            appendInfoLine: "  ", round (100 * .mark), "%"
            .mark += 0.25
        endif
    endfor
endproc

# One grain: cut, turned, faded at both ends, and brought a little nearer to the
# level of its object (exponent 0.38), so that contrasts remain.
procedure grain: .g
    .n = min (objN, max (4, round (gDur# [.g] * fs)))
    .a = round (gCen# [.g] * fs - .n / 2)
    .a = min (objN - .n, max (0, .a))
    selectObject: objSnd# [gObj# [.g]]
    .id = Extract part: .a / fs, (.a + .n) / fs, "rectangular", 1, "no"
    .n = Get number of samples
    if gRev# [.g] = 1
        Reverse
    endif
    .ms = if gRev# [.g] = 2 then 15 else min (12, 280 * gDur# [.g]) fi
    .f = max (2, min (floor (.n / 2), round (.ms / 1000 * fs)))
    Formula (part): 0, (.f + 0.1) / fs, 1, 1, "self * sin (pi / 2 * (col - 1) / " + string$ (.f - 1) + ") ^ 2"
    Formula (part): (.n - .f - 0.1) / fs, .n / fs, 1, 1, "self * sin (pi / 2 * (" + string$ (.n) + " - col) / " + string$ (.f - 1) + ") ^ 2"
    .rms = Get root-mean-square: 0, 0
    .gain = gAmp# [.g]
    if gRev# [.g] <> 2
        .gain = .gain * ((objRms# [gObj# [.g]] + 1e-8) / (.rms + 1e-8)) ^ 0.38
    endif
endproc

# Equal power: left = cos, right = sin of (1 + position) * 45 degrees. The
# position moves evenly from .p0 to .p1 during the grain.
procedure mixGrain: .to, .at, .p0, .p1
    .t1 = (.at + 0.1) / fs
    .t2 = min (outN, .at + grain.n) / fs
    if .t2 > .t1
        .a = (1 + .p0) * pi / 4
        .b = (.p1 - .p0) * pi / 4 / grain.n
        .src$ = " * object [" + string$ (grain.id) + ", 1, col - " + string$ (.at) + "]"
        selectObject: .to
        if abs (.p1 - .p0) < 1e-6
            Formula (part): .t1, .t2, 1, 1, "self + " + string$ (grain.gain * cos (.a)) + .src$
            Formula (part): .t1, .t2, 2, 2, "self + " + string$ (grain.gain * sin (.a)) + .src$
        else
            .w$ = " (" + string$ (.a) + " + (" + string$ (.b) + ") * (col - " + string$ (.at) + "))"
            Formula (part): .t1, .t2, 1, 1, "self + " + string$ (grain.gain) + " * cos" + .w$ + .src$
            Formula (part): .t1, .t2, 2, 2, "self + " + string$ (grain.gain) + " * sin" + .w$ + .src$
        endif
    endif
endproc

procedure mixMono: .to, .at
    .t1 = (.at + 0.1) / fs
    .t2 = min (outN, .at + grain.n) / fs
    if .t2 > .t1
        selectObject: .to
        Formula (part): .t1, .t2, 1, 1, "self + " + string$ (grain.gain) + " * object [" + string$ (grain.id) + ", 1, col - " + string$ (.at) + "]"
    endif
endproc

# One gain for the whole result, voices included.
procedure level: .id
    selectObject: .id
    .rms = Get root-mean-square: 0, 0
    .peak = Get absolute extremum: 0, 0, "None"
    .gain = 0.94 / max (1e-12, .peak)
    if output_level = 1
        .gain = min (.gain, 0.055 / max (1e-12, .rms))
    endif
    Formula: "self * " + string$ (.gain)
endproc

procedure finishOutput
    stereo_id = Create Sound from formula: "stereo", 2, 0, total, fs, "0"
    for .v to nV
        Formula: "self + object [" + string$ (voice# [.v]) + ", row, col]"
    endfor
    @level: stereo_id
    stereoGain = level.gain
    .name$ = source_name$ + "_msm_" + presetName$ + if morphology = 2 then "_shuffled" else "" fi
    selectObject: stereo_id
    Rename: .name$
    result_id = stereo_id
    if withMono
        @level: mono_id
        selectObject: mono_id
        Rename: .name$ + "_mono"
        if output = 2
            result_id = mono_id
        endif
    endif
    result_name$ = .name$ + if output = 2 then "_mono" else "" fi
    if output = 4
        for .v to nV
            selectObject: voice# [.v]
            Formula: "self * " + string$ (stereoGain)
            Rename: .name$ + "_voice" + string$ (.v)
        endfor
    endif
endproc

# ==============================================================================
# MEASURE AND REPORT
# ==============================================================================

# Correlation of the first .n values; undefined if one of them does not change
procedure pearson: .a#, .b#, .n
    .r = undefined
    if .n >= 3
        .ma = 0
        .mb = 0
        for .i to .n
            .ma += .a# [.i] / .n
            .mb += .b# [.i] / .n
        endfor
        .aa = 0
        .bb = 0
        .ab = 0
        for .i to .n
            .aa += (.a# [.i] - .ma) ^ 2
            .bb += (.b# [.i] - .mb) ^ 2
            .ab += (.a# [.i] - .ma) * (.b# [.i] - .mb)
        endfor
        if .aa > 1e-12 and .bb > 1e-12
            .r = .ab / sqrt (.aa * .bb)
        endif
    endif
endproc

procedure measure
    # channels of the stereo result
    for .c to 2
        selectObject: stereo_id
        .one = Extract one channel: .c
        chRms [.c] = Get root-mean-square: 0, 0
        chPeak [.c] = Get absolute extremum: 0, 0, "None"
        removeObject: .one
    endfor
    selectObject: stereo_id
    .m = Convert to mono
    .r = Get root-mean-square: 0, 0
    monoPeak = Get absolute extremum: 0, 0, "None"
    removeObject: .m
    chCorr = undefined
    if chRms [1] > 0 and chRms [2] > 0
        chCorr = (4 * .r ^ 2 - chRms [1] ^ 2 - chRms [2] ^ 2) / (2 * chRms [1] * chRms [2])
    endif
    monoLoss = 20 * log10 (max (1e-9, .r) / sqrt ((chRms [1] ^ 2 + chRms [2] ^ 2) / 2))

    # activity
    .top = 0
    .sum# = zero# (nBin)
    for .b to nBin
        for .v to nV
            .sum# [.b] = .sum# [.b] + act## [.v, .b]
        endfor
        .top = max (.top, .sum# [.b])
    endfor
    gateLevel = 1e-4 * .top
    vActive# = zero# (nV)
    .silent = 0
    .run = 0
    longest = 0
    .two = 0
    for .b to nBin
        .c = 0
        for .v to nV
            if act## [.v, .b] > gateLevel
                vActive# [.v] = vActive# [.v] + 1 / nBin
                .c += 1
            endif
        endfor
        .two += .c >= 2
        if .c = 0
            .silent += 1
            .run += 1
            longest = max (longest, .run * binDur)
        else
            .run = 0
        endif
    endfor
    silentShare = .silent / nBin
    togetherShare = .two / nBin
    vCorr# = zero# (nV)
    .a# = zero# (nBin)
    .b# = zero# (nBin)
    for .v from 2 to nV
        for .b to nBin
            .a# [.b] = sqrt (act## [1, .b])
            .b# [.b] = sqrt (act## [.v, .b])
        endfor
        @pearson: .a#, .b#, nBin
        vCorr# [.v] = pearson.r
    endfor

    # events
    vEvents# = zero# (nV)
    vLow# = zero# (nV) + 9
    vHigh# = zero# (nV) - 9
    vMoved# = zero# (nV)
    vSameObj# = zero# (nV)
    vSameKind# = zero# (nV)
    kindCount# = zero# (7)
    wayCount# = zero# (6)
    objCount# = zero# (nObj)
    secEvents## = zero## (nS, nV)
    .lastP# = zero# (nV)
    .lastO# = zero# (nV)
    .mainO = 0
    .mainK = 0
    .near = 0
    .nearN = 0
    .apart = 0
    .apartN = 0
    .side# = zero# (nE)
    .pos# = zero# (nE)
    for .n to nE
        .i = order# [.n]
        .v = evVoice# [.i]
        .o = evObj# [.i]
        vEvents# [.v] = vEvents# [.v] + 1
        kindCount# [evKind# [.i]] = kindCount# [evKind# [.i]] + 1
        wayCount# [evWay# [.i]] = wayCount# [evWay# [.i]] + 1
        objCount# [.o] = objCount# [.o] + 1
        secEvents## [evSec# [.i], .v] = secEvents## [evSec# [.i], .v] + 1
        vLow# [.v] = min (vLow# [.v], evP0# [.i], evP1# [.i])
        vHigh# [.v] = max (vHigh# [.v], evP0# [.i], evP1# [.i])
        vMoved# [.v] = vMoved# [.v] + abs (evP1# [.i] - evP0# [.i])
        .side# [.n] = objSide# [.o]
        .pos# [.n] = evP1# [.i]
        if .v = 1
            .mainO = .o
            .mainK = evKind# [.i]
        else
            vSameObj# [.v] = vSameObj# [.v] + (.o = .mainO)
            vSameKind# [.v] = vSameKind# [.v] + (evKind# [.i] = .mainK)
        endif
        if .lastO# [.v] > 0
            .d = net## [.lastO# [.v], .o]
            if .d < 0.4
                .near += abs (evP1# [.i] - .lastP# [.v])
                .nearN += 1
            elsif .d > 0.6
                .apart += abs (evP1# [.i] - .lastP# [.v])
                .apartN += 1
            endif
        endif
        .lastO# [.v] = .o
        .lastP# [.v] = evP1# [.i]
    endfor
    @pearson: .side#, .pos#, nE
    sideCorr = pearson.r
    stepNear = if .nearN > 0 then .near / .nearN else undefined fi
    stepApart = if .apartN > 0 then .apart / .apartN else undefined fi

    # Does the envelope of the anchor show in the result?
    # 1. Onsets of all voices in every twelfth of a section against the mean of
    #    the envelope there, both without the mean of their section
    .u# = zero# (12 * nS)
    .rate# = zero# (12 * nS)
    for .k to nS
        for .q to 12
            for .i from round ((.q - 1) * 32 / 12) + 1 to round (.q * 32 / 12)
                .u# [12 * .k - 12 + .q] = .u# [12 * .k - 12 + .q] + env## [secAnchor# [.k], .i] / (round (.q * 32 / 12) - round ((.q - 1) * 32 / 12))
            endfor
        endfor
    endfor
    for .i to nE
        .q = min (12 * nS, 1 + floor (evOn# [.i] / secLen * 12))
        .rate# [.q] = .rate# [.q] + 1
    endfor
    for .k to nS
        .mu = 0
        .mr = 0
        for .q from 12 * .k - 11 to 12 * .k
            .mu += .u# [.q] / 12
            .mr += .rate# [.q] / 12
        endfor
        for .q from 12 * .k - 11 to 12 * .k
            .u# [.q] = .u# [.q] - .mu
            .rate# [.q] = .rate# [.q] - .mr
        endfor
    endfor
    rateCorr = undefined
    if formMode > 1
        @pearson: .u#, .rate#, 12 * nS
        rateCorr = pearson.r
    endif
    # 2. Length of the main figures, against the usual length of their kind
    .w# = zero# (nE)
    .len# = zero# (nE)
    .n2 = 0
    for .n to nE
        .i = order# [.n]
        if evVoice# [.i] = 1
            .n2 += 1
            .w# [.n2] = evU# [.i]
            .len# [.n2] = evLen# [.i] / if evKind# [.i] = 7 then objDur else figFac# [evKind# [.i]] * secScale# [evSec# [.i]] fi
        endif
    endfor
    @pearson: .w#, .len#, .n2
    sizeCorr = pearson.r
endproc

procedure pad: .t$, .w
    .r$ = .t$
    while length (.r$) < .w
        .r$ = " " + .r$
    endwhile
endproc

procedure cell: .x, .p, .w
    if .x = undefined
        .t$ = "-"
    elsif round (.x * 10 ^ .p) = 0
        .t$ = "0"
    else
        .t$ = fixed$ (round (.x * 10 ^ .p) / 10 ^ .p, .p)
    endif
    @pad: .t$, .w
    line$ = line$ + pad.r$
endproc

procedure decibel: .x
    .r = 20 * log10 (max (1e-9, .x))
endproc

procedure number: .x, .p
    line$ = ""
    @cell: .x, .p, 0
    .r$ = line$
endproc

procedure report
    appendInfoLine: ""
    appendInfoLine: "Model: ", modelName$# [formMode], " | stereo: ", stratName$# [strat], " | relation: ", relatName$# [relat], if morphology = 2 then " | SHUFFLED CONTROL" else "" fi
    @neutral
    appendInfoLine: if neutral.r then "Seed " + string$ (random_seed) + ": not used, no step of this composition is random" else "Seed " + string$ (random_seed) fi
    appendInfoLine: ""
    appendInfoLine: "SOUND OBJECTS (", nObj, " of ", nCand, " candidates, ", round (1000 * objDur), " ms; dark to bright)"
    appendInfoLine: "  no  start(s)  RMS(dB)  centroid(Hz)  flux(dB)  centre of time  variability  onset  onsets/s  family  used"
    for .o to nObj
        line$ = ""
        @cell: .o, 0, 4
        @cell: objAt# [.o] + source_t0, 3, 10
        @cell: 20 / ln (10) * objD## [.o, 1], 1, 9
        @cell: exp (objD## [.o, 2]) - 1, 0, 14
        @cell: 20 / ln (10) * objD## [.o, 3], 1, 10
        @cell: objD## [.o, 4], 2, 16
        @cell: objD## [.o, 5], 2, 13
        @cell: objOnset# [.o], 1, 7
        @cell: objLocal# [.o], 1, 10
        @pad: mid$ ("ABC", family# [.o], 1), 8
        line$ = line$ + pad.r$
        @cell: objCount# [.o], 0, 6
        appendInfoLine: line$
    endfor
    appendInfoLine: "  centre of time: 0 = energy at the start, 1 = at the end; onset = flux peak / mean flux;"
    appendInfoLine: "  onsets/s in the recording around the object; family = nearest of the first three objects chosen"
    appendInfoLine: ""
    appendInfoLine: "SECTIONS (figures per second)"
    for .k to nS
        line$ = ""
        @cell: .k, 0, 4
        line$ = line$ + "  " + left$ (typeName$# [secType# [.k]] + "            ", 12)
        @cell: (.k - 1) * secLen, 1, 6
        line$ = line$ + " s  anchor"
        @cell: secAnchor# [.k], 0, 3
        .sum = 0
        for .v to nV
            .sum += secEvents## [.k, .v]
        endfor
        line$ = line$ + "  figures"
        @cell: .sum, 0, 4
        line$ = line$ + "  density"
        @cell: .sum / secLen, 2, 6
        line$ = line$ + "  by voice"
        for .v to nV
            @cell: secEvents## [.k, .v], 0, 4
        endfor
        @independence: (.k - 0.5) / nS
        line$ = line$ + "  independence"
        @cell: independence.r, 2, 5
        appendInfoLine: line$
    endfor
    line$ = "  Transformations:"
    for .k to 7
        if kindCount# [.k] > 0
            line$ = line$ + "  " + kindName$# [.k] + " " + string$ (kindCount# [.k])
        endif
    endfor
    appendInfoLine: line$
    line$ = "  Origin:"
    for .k to 6
        if wayCount# [.k] > 0
            line$ = line$ + "  " + originName$# [.k] + " " + string$ (wayCount# [.k])
        endif
    endfor
    appendInfoLine: line$
    appendInfoLine: "  Together ", nE, " figures, ", nGrains, " grains; ", repeated, " grains repeated, ", omitted, " left out, ", foreign, " taken from a similar object; ", quoted, " figures quoted from section 1"
    appendInfoLine: "  Silence: ", round (100 * silentShare), " % of the time, longest ", fixed$ (longest, 2), " s", if rests > 0 then " (" + string$ (round (100 * rests)) + " % of it added as rests)" else "" fi
    appendInfoLine: ""
    appendInfoLine: "VOICES"
    for .v to nV
        line$ = "  voice " + string$ (.v) + ": figures"
        @cell: vEvents# [.v], 0, 4
        line$ = line$ + ", sounding"
        @cell: 100 * vActive# [.v], 0, 4
        line$ = line$ + " %"
        if vEvents# [.v] > 0
            line$ = line$ + ", position"
            @cell: vLow# [.v], 2, 6
            line$ = line$ + " to"
            @cell: vHigh# [.v], 2, 6
            line$ = line$ + ", movement in a figure"
            @cell: vMoved# [.v] / vEvents# [.v], 2, 5
            if .v > 1
                line$ = line$ + "; same object as the main voice"
                @cell: 100 * vSameObj# [.v] / vEvents# [.v], 0, 4
                line$ = line$ + " %, same figure"
                @cell: 100 * vSameKind# [.v] / vEvents# [.v], 0, 4
                line$ = line$ + " %, envelope correlation"
                @cell: vCorr# [.v], 2, 6
            endif
        endif
        appendInfoLine: line$
    endfor
    appendInfoLine: "  Two or more voices together: ", round (100 * togetherShare), " % of the time"
    appendInfoLine: ""
    appendInfoLine: "RELATIONS BETWEEN THE SCALES (correlations, -1 to 1; - = nothing varies)"
    @number: rateCorr, 2
    appendInfoLine: "  anchor envelope and density of the figures:      ", number.r$
    @number: sizeCorr, 2
    appendInfoLine: "  anchor envelope and length of the main figures:  ", number.r$
    @number: sideCorr, 2
    appendInfoLine: "  temporal centroid of an object and its position: ", number.r$
    @number: stepNear, 2
    .a$ = number.r$
    @number: stepApart, 2
    appendInfoLine: "  mean step in space to a similar object ", .a$, ", to a contrasting one ", number.r$
    if memory > 0 and strat > 1
        line$ = "  Spatial memory:"
        for .k to 5
            line$ = line$ + "  " + wayName$# [.k] + " " + string$ (memCount# [.k])
        endfor
        appendInfoLine: line$, "; new objects placed near their family ", memFamily
    else
        appendInfoLine: "  Spatial memory: not used"
    endif
    appendInfoLine: ""
    appendInfoLine: "SOUND"
    for .c to 2
        @decibel: chRms [.c]
        .a = decibel.r
        @decibel: chPeak [.c]
        appendInfoLine: if .c = 1 then "  left   RMS " else "  right  RMS " fi, fixed$ (.a, 1), " dB, peak ", fixed$ (decibel.r, 1), " dB"
    endfor
    @number: chCorr, 3
    @decibel: monoPeak
    appendInfoLine: "  correlation of the channels ", number.r$, "; mono sum ", fixed$ (monoLoss, 1), " dB against the stereo level (0 = identical channels, -3 = unrelated ones, below -3 = cancellation), peak ", fixed$ (decibel.r, 1), " dB"
    if warnCount > 0
        appendInfoLine: ""
        appendInfoLine: "WARNINGS (", warnCount, ")"
        appendInfo: warn$
    endif
    appendInfoLine: ""
    appendInfoLine: "Created: ", result_name$, " (", fixed$ (total, 2), " s)", if output = 3 then " and its mono reference" else if output = 4 then " and " + string$ (nV) + " voices" else "" fi fi
    .t = stopwatch
    appendInfoLine: "Time: ", fixed$ (.t, 2), " s without the figure"
endproc

# Is there any random step with these settings?
procedure neutral
    .r = identity = 1 and moreFrag = 0 and repeatT = 0 and morphology = 1
    if formMode > 1
        .r = .r and fragm = 0.25
    endif
    if formMode = 2
        .r = .r and (links = 1 or coupling = 0)
    elsif formMode = 3
        .r = .r and path = 1 and recur = 0 and contrast >= 1 and (links = 1 or coupling = 0)
        if strat = 1 or strat = 3
            .r = .r and indep = 0.5 and relat < 4 and diverge = 0 and reconverge = 0
        endif
    endif
    if strat = 2 or strat = 4
        .r = 0
    endif
endproc

procedure makeTables
    .t = Create Table with column names: source_name$ + "_objects", nObj, "object start duration rms_dB centroid_Hz flux_dB temporal_centroid variability onset_strength onsets_per_s family used"
    for .o to nObj
        Set numeric value: .o, "object", .o
        Set numeric value: .o, "start", objAt# [.o] + source_t0
        Set numeric value: .o, "duration", objDur
        Set numeric value: .o, "rms_dB", 20 / ln (10) * objD## [.o, 1]
        Set numeric value: .o, "centroid_Hz", exp (objD## [.o, 2]) - 1
        Set numeric value: .o, "flux_dB", 20 / ln (10) * objD## [.o, 3]
        Set numeric value: .o, "temporal_centroid", objD## [.o, 4]
        Set numeric value: .o, "variability", objD## [.o, 5]
        Set numeric value: .o, "onset_strength", objOnset# [.o]
        Set numeric value: .o, "onsets_per_s", objLocal# [.o]
        Set numeric value: .o, "family", family# [.o]
        Set numeric value: .o, "used", objCount# [.o]
    endfor
    .t = Create Table with column names: source_name$ + "_figures", nE, "figure onset duration section voice object kind origin linked_to grains envelope position_start position_end memory"
    # numbers in the order of time
    .rank# = zero# (nE)
    for .n to nE
        .rank# [order# [.n]] = .n
    endfor
    for .n to nE
        .i = order# [.n]
        Set numeric value: .n, "figure", .n
        Set numeric value: .n, "onset", evOn# [.i]
        Set numeric value: .n, "duration", evLen# [.i]
        Set numeric value: .n, "section", evSec# [.i]
        Set numeric value: .n, "voice", evVoice# [.i]
        Set numeric value: .n, "object", evObj# [.i]
        Set string value: .n, "kind", kindName$# [evKind# [.i]]
        Set string value: .n, "origin", originName$# [evWay# [.i]]
        Set numeric value: .n, "linked_to", if evMain# [.i] > 0 then .rank# [max (1, evMain# [.i])] else 0 fi
        Set numeric value: .n, "grains", evTo# [.i] - evFrom# [.i] + 1
        Set numeric value: .n, "envelope", evU# [.i]
        Set numeric value: .n, "position_start", evP0# [.i]
        Set numeric value: .n, "position_end", evP1# [.i]
        Set string value: .n, "memory", if evMem# [.i] > 0 then wayName$# [max (1, evMem# [.i])] else "none" fi
    endfor
endproc

procedure cleanUp
    removeObject: work_id
    for .o to nObj
        removeObject: objSnd# [.o]
    endfor
    if output <> 4
        for .v to nV
            removeObject: voice# [.v]
        endfor
    endif
    if output = 2
        removeObject: stereo_id
    endif
endproc

# ==============================================================================
# FIGURE
# ==============================================================================

# Font first, then viewport, then axes: this order keeps Praat's frame in place.
procedure area: .x1, .x2, .y1, .y2, .a, .b, .c, .d
    Font size: 7
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a, .b, .c, .d
endproc

procedure background: .a, .b, .c, .d
    Paint rectangle: "{0.97, 0.97, 0.97}", .a, .b, .c, .d
endproc

procedure frame: .x1, .x2, .y1, .y2
    @area: .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
endproc

procedure caption: .x1, .x2, .y, .t$
    @area: .x1, .x2, .y - 0.2, .y, 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.45, "half", .t$
endproc

procedure plain: .t$
    .r$ = replace$ (.t$, "\", "/", 0)
    .r$ = replace$ (.r$, "_", "\_ ", 0)
    .r$ = replace$ (.r$, "#", "\# ", 0)
    .r$ = replace$ (.r$, "%", "\% ", 0)
    .r$ = replace$ (.r$, "^", "\^ ", 0)
endproc

# A round step that gives about .n marks over .d
procedure tick: .d, .n
    .raw = max (1e-6, .d) / .n
    .p = 10 ^ floor (log10 (.raw))
    .m = .raw / .p
    .s = if .m <= 1 then .p else if .m <= 2 then 2 * .p else if .m <= 5 then 5 * .p else 10 * .p fi fi fi
endproc

# Objects from dark (blue) to bright (red); .a = 1 full colour, 0 white
procedure objColour: .o, .a
    .h = if nObj > 1 then 4 * (1 - (.o - 1) / (nObj - 1)) else 3.5 fi
    .r = min (1, max (0, abs (.h - 3) - 1)) * 0.75 + 0.12
    .g = min (1, max (0, 2 - abs (.h - 2))) * 0.62 + 0.10
    .b = min (1, max (0, 2 - abs (.h - 4))) * 0.75 + 0.10
    .c$ = "{" + fixed$ (1 - .a * (1 - .r), 2) + ", " + fixed$ (1 - .a * (1 - .g), 2) + ", " + fixed$ (1 - .a * (1 - .b), 2) + "}"
endproc

procedure voiceColour: .v
    .r# = { 0.15, 0.80, 0.25 }
    .g# = { 0.35, 0.35, 0.60 }
    .b# = { 0.70, 0.15, 0.30 }
    .c$ = "{" + fixed$ (.r# [.v], 2) + ", " + fixed$ (.g# [.v], 2) + ", " + fixed$ (.b# [.v], 2) + "}"
endproc

# Section borders in a panel with time on the x axis
procedure borders: .lo, .hi
    Colour: "{0.70, 0.70, 0.70}"
    Dotted line
    for .k from 2 to nS
        Draw line: (.k - 1) * secLen, .lo, (.k - 1) * secLen, .hi
    endfor
    Solid line
endproc

procedure drawResult
    .l = 0.6
    .r = 7.7
    Erase all
    Solid line
    Line width: 1
    @area: 0, 8, 0.05, 0.38, 0, 1, 0, 1
    Font size: 12
    Select inner viewport: 0, 8, 0.05, 0.38
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##MULTI-SCALE MORPHOLOGICAL COMPOSER##"
    @plain: source_name$ + "  |  " + presetName$ + "  |  " + modelName$# [formMode] + "  |  " + stratName$# [strat] + "  |  " + relatName$# [relat] + if morphology = 2 then "  |  SHUFFLED CONTROL" else "" fi
    @area: 0, 8, 0.38, 0.58, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.5, "half", plain.r$

    # ---- 1. source ----
    @caption: .l, .r, 0.88, "##Source##   the sound objects; number and colour from dark to bright"
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    @background: 0, source_dur, -1, 1
    for .o to nObj
        @objColour: .o, 0.45
        Paint rectangle: objColour.c$, objAt# [.o], objAt# [.o] + objDur, -1, 1
    endfor
    selectObject: work_id
    .m = Get absolute extremum: 0, 0, "None"
    .m = 1.3 * .m
    Colour: "{0.35, 0.35, 0.40}"
    Draw: 0, 0, -.m, .m, "no", "Curve"
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    Colour: "Black"
    for .o to nObj
        Text: objAt# [.o] + objDur / 2, "centre", 0.80, "half", string$ (.o)
    endfor
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    @tick: source_dur, 9
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @frame: .l, .r, 0.88, 1.48

    # ---- 2. objects ----
    .x2 = 2.75
    .top = 0
    for .o to nObj
        .top = max (.top, (exp (objD## [.o, 2]) - 1) / 1000)
    endfor
    .top = 1.25 * .top
    @caption: .l, .x2, 2.08, "##Objects##   size = flux, letter = family"
    @area: .l, .x2, 2.08, 3.18, 0, 1, 0, .top
    @background: 0, 1, 0, .top
    for .o to nObj
        @objColour: .o, 0.6
        Paint circle (mm): objColour.c$, objD## [.o, 4], (exp (objD## [.o, 2]) - 1) / 1000, 1.2 + 1.2 * objFar# [.o]
    endfor
    Colour: "Black"
    for .o to nObj
        Text: objD## [.o, 4], "centre", (exp (objD## [.o, 2]) - 1) / 1000, "half", string$ (.o) + mid$ ("ABC", family# [.o], 1)
    endfor
    @area: .l, .x2, 2.08, 3.18, 0, 1, 0, .top
    Marks bottom every: 1, 0.25, "yes", "yes", "no"
    @tick: .top, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Text left: "yes", "Centroid (kHz)"
    Text bottom: "yes", "Centre of time (0 = early)"
    @frame: .l, .x2, 2.08, 3.18

    # ---- 3. from the object to the section ----
    .x1 = 3.30
    .wide = 1
    .nb = nS * 12
    .count# = zero# (.nb)
    .hi = 1
    for .i to nE
        .b = min (.nb, 1 + floor (evOn# [.i] / pieceDur * .nb))
        .count# [.b] = .count# [.b] + 1
        .hi = max (.hi, .count# [.b])
    endfor
    .hi = .hi / (secLen / 12) * 1.15
    @caption: .x1, .r, 2.08, "##Cross-scale##   bars = figures per second, line = envelope of the anchor object, stretched over its section"
    @area: .x1, .r, 2.08, 3.18, 0, total, 0, .hi
    @background: 0, total, 0, .hi
    for .b to .nb
        if .count# [.b] > 0
            .k = ceiling (.b / 12)
            @objColour: secAnchor# [.k], 0.35
            Paint rectangle: objColour.c$, (.b - 1) * secLen / 12, .b * secLen / 12, 0, .count# [.b] / (secLen / 12)
        endif
    endfor
    @borders: 0, .hi
    Line width: 1.5
    for .k to nS
        @objColour: secAnchor# [.k], 1
        Colour: objColour.c$
        for .i from 2 to 32
            Draw line: (.k - 1 + (.i - 2) / 31) * secLen, 0.92 * .hi * env## [secAnchor# [.k], .i - 1], (.k - 1 + (.i - 1) / 31) * secLen, 0.92 * .hi * env## [secAnchor# [.k], .i]
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    if nS <= 12
        for .k to nS
            Text: (.k - 0.98) * secLen, "left", 0.95 * .hi, "half", if nS <= 4 then typeName$# [secType# [.k]] else left$ (typeName$# [secType# [.k]], 3) fi + " " + string$ (secAnchor# [.k])
        endfor
    endif
    @area: .x1, .r, 2.08, 3.18, 0, total, 0, .hi
    Colour: "Black"
    @tick: total, 8
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @tick: .hi, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
    @frame: .x1, .r, 2.08, 3.18

    # ---- 4. score ----
    .low = nV * (nObj + 1)
    @caption: .l, .r, 3.88, "##Score##   every grain: colour and height = object, thickness = level; one band for each voice"
    @area: .l, .r, 3.88, 5.48, 0, total, .low, 0
    @background: 0, total, .low, 0
    for .v to nV - 1
        Paint rectangle: "{0.80, 0.80, 0.80}", 0, total, .v * (nObj + 1) - 0.06, .v * (nObj + 1) + 0.06
    endfor
    @borders: 0, .low
    .loud = 0
    for .g to nG
        .loud = max (.loud, grainRms# [.g])
    endfor
    for .g to nG
        .i = grainEv# [.g]
        if .i > 0
            .y = (evVoice# [.i] - 1) * (nObj + 1) + nObj + 1 - gObj# [.g]
            .y = if .y <= (evVoice# [.i] - 1) * (nObj + 1) then .y + 1 else .y fi
            .h = 0.12 + 0.36 * sqrt (grainRms# [.g] / .loud)
            @objColour: gObj# [.g], 1
            Paint rectangle: objColour.c$, grainAt# [.g], max (grainAt# [.g] + gDur# [.g], grainAt# [.g] + total / 1500), .y - .h, .y + .h
        endif
    endfor
    for .v to nV
        @area: .l, .r, 3.88 + 1.6 * (.v - 1) / nV, 3.88 + 1.6 * .v / nV, 0, 1, 0, 1
        Colour: "Black"
        Text special: -0.012, "centre", 0.5, "bottom", "Times", 7, "90", "Voice " + string$ (.v)
    endfor
    @frame: .l, .r, 3.88, 5.48

    # ---- 5. space ----
    @caption: .l, .r, 5.78, "##Space##   position of every figure" + if strat = 2 or strat = 4 then "; grey area = independence of the voices, 0 to 1" else "" fi
    @area: .l, .r, 5.78, 6.68, 0, total, 1.1, -1.1
    @background: 0, total, 1.1, -1.1
    if strat = 2 or strat = 4
        for .q to 100
            @independence: (.q - 0.5) / 100
            Paint rectangle: "{0.87, 0.87, 0.87}", (.q - 1) / 100 * pieceDur, .q / 100 * pieceDur, 1.1, 1.1 - 2.2 * independence.r
        endfor
    endif
    @borders: -1.1, 1.1
    Colour: "{0.60, 0.60, 0.60}"
    Draw line: 0, 0, total, 0
    Line width: 2
    for .i to nE
        @voiceColour: evVoice# [.i]
        Colour: voiceColour.c$
        Draw line: evOn# [.i], evP0# [.i], min (total, evOn# [.i] + evLen# [.i]), evP1# [.i]
    endfor
    Line width: 1
    @area: .l, .r, 5.78, 6.68, 0, total, 1.1, -1.1
    Colour: "Black"
    One mark left: -1, "no", "yes", "no", "L"
    One mark left: 0, "no", "yes", "no", "C"
    One mark left: 1, "no", "yes", "no", "R"
    @frame: .l, .r, 5.78, 6.68
    # which colour is which voice
    @area: 5.9, .r, 5.58, 5.78, 0, 3, 0, 1
    for .v to nV
        @voiceColour: .v
        Paint rectangle: voiceColour.c$, 3 - nV + .v - 1 + 0.12, 3 - nV + .v - 1 + 0.32, 0.38, 0.55
        Colour: "Black"
        Text: 3 - nV + .v - 1 + 0.38, "left", 0.45, "half", "voice " + string$ (.v)
    endfor

    # ---- 6. result ----
    selectObject: result_id
    .m = Get absolute extremum: 0, 0, "None"
    .m = max (1e-6, .m) * 1.05
    .n = Get number of channels
    @caption: .l, .r, 6.98, if .n = 2 then "##Result##   left above, right below" else "##Result##   mono reference" fi
    for .c to .n
        selectObject: result_id
        .one = Extract one channel: .c
        Font size: 7
        Select inner viewport: .l, .r, 6.98 + (.c - 1) * 0.80 / .n, 6.98 + .c * 0.80 / .n
        Colour: "{0.20, 0.50, 0.80}"
        Draw: 0, 0, -.m, .m, "no", "Curve"
        removeObject: .one
    endfor
    @area: .l, .r, 6.98, 7.78, 0, total, 0, 1
    Colour: "Black"
    @tick: total, 10
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
    @frame: .l, .r, 6.98, 7.78

    # ---- 7. summary ----
    @area: .l, .r, 8.35, 9.05, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    @number: rateCorr, 2
    .a$ = number.r$
    @number: sideCorr, 2
    .b$ = number.r$
    @number: chCorr, 2
    .c$ = number.r$
    Text: 0.015, "left", 0.80, "half", "##" + string$ (nE) + " figures, " + string$ (nGrains) + " grains, " + string$ (nObj) + " objects, " + string$ (nS) + " sections##  |  Silence " + string$ (round (100 * silentShare)) + "\%   |  Voices together " + string$ (round (100 * togetherShare)) + "\%   |  " + fixed$ (total, 2) + " s"
    Text: 0.015, "left", 0.50, "half", "Density " + fixed$ (density, 2) + "  |  Coupling " + fixed$ (coupling, 2) + "  |  Contrast " + fixed$ (contrast, 2) + "  |  Fragmentation " + fixed$ (fragm, 2) + "  |  Identity " + fixed$ (identity, 2) + "  |  Width " + fixed$ (width, 2) + "  |  Motion " + fixed$ (motion, 2) + "  |  Memory " + fixed$ (memory, 2) + "  |  Seed " + string$ (random_seed)
    Text: 0.015, "left", 0.20, "half", "Correlations: anchor envelope and density " + .a$ + ", object asymmetry and position " + .b$ + ", left and right channel " + .c$ + "  |  Mono sum " + fixed$ (monoLoss, 1) + " dB  |  " + string$ (warnCount) + " warning(s)"
    @frame: .l, .r, 8.35, 9.05
    Font size: 10
    Select outer viewport: 0, 8, 0, 9.20
endproc
