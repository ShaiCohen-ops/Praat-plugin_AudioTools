# ============================================================
# Praat AudioTools - Multi_Scale_Morphological_Composer.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.2.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Multi-scale Morphological Composer - builds a composition from a few short
#   sound objects of one recording. The inner form of the objects (envelope,
#   spectrum, asymmetry) decides how grains make figures, how figures make
#   sections, and where the figures stand in the stereo field.
#   Conceptual starting point: Horacio Vaggione's thinking about micro-temporal
#   syntax and networks of sound objects; it does not model his method.
#   Everything runs inside Praat.
#
#   v0.2 adds, each by itself and off in all older presets: landmarks, adaptive
#   syntax, figures that become new sound objects, feedback from the piece to
#   its figures, and a plan that can be edited and rendered again.
#
# THREE LEVELS
#   Micro   an object has four identity points: the loudest frame in each of
#           four fixed windows (15-85, 85-155, 155-225, 225-300 ms of 320).
#           A figure is a short ordered set of grains cut there. The order and
#           the basic durations come from a table for each kind of figure; the
#           levels at the points stretch the rhythm and set the accents.
#           (Landmarks, below, replace the windows and most of the table.)
#   Meso    six figures per object:
#             Statement    the points in order
#             Inversion    backwards, two grains reversed in time
#             Compression  six short grains, close together
#             Expansion    five long grains, far apart
#             Fragment     begins inside the object, points are missing
#             Return       in order again, broader
#   Macro   sections of about 6 s: statement, development, contrast ...,
#           return. Each has an anchor object, and the envelope of that object
#           (0.32 s) is read over the section: where the object is loud,
#           figures come faster, shorter and stronger. This is one direction
#           only, from the object to the form.
#
# FORMAL MODEL
#   Exposition   an object as recorded, then three figures made from it
#   Phrases      a few figures per section, placed by the anchor envelope
#   Continuous   a stream of figures, its rate follows the anchor envelope
#   The three follow the Python proof of concept: 01_micro_syntax,
#   02_cross_scale and 05_continuous. With Fixed placement and the values of
#   Custom nothing is random; most other presets draw numbers from the seed.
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
#   These are compositional choices, not claims about hearing. From one figure
#   to the next a voice moves at most 0.25 + 1.2 per second (the whole field is
#   2 wide), so it crosses the field only after more than a second.
#
# SHUFFLED CONTROL
#   The same figures, onsets, transformations and positions, but figures and
#   positions are dealt to the events by chance, across all voices.
#
# STEREO SOURCES
#   The channels are averaged. If they cancel each other by more than 6 dB, the
#   strongest channel is used alone. Voices are placed anew, so the stereo image
#   of the recording is not kept. The sampling frequency is kept.
#
# LANDMARKS (Landmark_mode)
#   Three to eight moments of an object, where they really are, not one in each
#   window. Evidence: amplitude peaks, onset strength, flux, change of centroid,
#   change of slope, transitions between stable and unstable, energy minima.
#   Amplitude, Spectral, Combined and Contrast weigh it differently. The frames
#   of the first analysis are used again. A landmark has a time, a level, a
#   salience, a stability and a transition strength. In a figure its distance to
#   the others gives rhythm and grain size, its salience the accent.
#   Fallback: with fewer than three, the loudest places in the largest gaps are
#   added; if there are none, the four points of Legacy quartiles.
#
# ADAPTIVE SYNTAX (strength 0 = the figures as they were)
#   Repetition      the most salient event again, a little later in the object
#                   each time, its spacing opening or closing
#   Development     the last grain goes on where the most salient one ended
#   Omission        weak events go; first, last and strongest stay
#   Redistribution  the time of a figure is divided as its landmarks are
#   Rupture         a break before the strongest transition, the most stable
#                   place is held
#
# EVOLVING OBJECT NETWORK (Object_network_mode)
#   Some figures of the main voice, and of voices with their own clock, become
#   objects: they are rendered, analysed like the others, measured on the scale
#   of the recording's objects, and get landmarks of their own. Later figures cut
#   their grains from this audio; such figures may become objects again.
#     Current generation    from the newest generation, near the planned object
#     Related descendants   from the line of the planned object
#     Contrasting families  from another family, as far away as possible
#     Earlier ancestors     a line is begun, the next figure goes to the parent
#     Mixed                 one of the four, by chance
#   Root_identity_preservation: how often the originals stay (1 = mostly), and
#   how far a new object may be from its root. A figure is refused if it is too
#   short or long, silent, mostly gaps, not new enough, or too far from its root.
#   Sections after the first may be led by a descendant of their anchor.
#   Spatial_kinship: a descendant stands near its parent, every second one
#   opposite it; an ancestor that returns goes back to its first place.
#
# RECIPROCAL FORM (Cross_scale_mode; strength 0 = no effect)
#   Bottom-up   the articulation of the object just heard pushes or holds back
#               the next figure; after strong transitions the phrase breathes;
#               unstable anchors let the voices go apart
#   Top-down    before every figure the state of the piece is read from the
#               figures that really exist: density, use of one object, contrast,
#               share of fragments, distance from the recording. Dense: simpler,
#               shorter figures. Sparse: longer, with restated events. One object
#               too often: a contrast. Long contrast: similar objects, voices
#               closer. Many fragments: a whole figure. Far away: a return.
#   Displaced   the control: every figure reads the state of another moment
#
# THE EDITABLE PLAN: see the comment above the procedure keepPlan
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
#   Landmarks, syntax   all models (not the unchanged object of an Exposition)
#   Object network      promotion in all models, choice of objects in Phrases and
#                       Continuous; Spatial_kinship not with Fixed placement
#   Bottom-up           Continuous, and voices with their own clock
#   Top-down            all models; choice of object and kind not in Exposition
#
# Changelog v0.2.0 (2026)
#   - With the older presets the result is the same as in v0.1.0, sample by
#     sample. The extensions have their own random numbers.
#   - NEW: landmarks, adaptive syntax, evolving object network, reciprocal form,
#     editable plan, spatial kinship. Seven presets, each for one idea.
#   - NEW: three panels in the figure, a section of the report with the counts of
#     what each extension did, a warning when one did nothing.
#   - Corrected: the header said quarters, not random and cannot jump where this
#     was not exact.
#   - runScript: calls need one more argument, Workflow, after Preset. The two
#     tables of Keep_tables end in _object_list and _figures.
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

if numberOfSelected ("Sound") <> 1 and numberOfSelected ("Table") = 0
    exitScript: "Please select exactly one Sound object (or, to render an edited plan, its Table)."
endif

form Multi-scale Morphological Composer v0.2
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
        option Morphological Articulation
        option Micro-Syntax Development
        option Recursive Figures
        option Ancestral Morphology
        option Reciprocal Form
        option Family Counterpoint
        option Emergent Multi-scale Form
    optionmenu Workflow: 1
        option Generate and render
        option Generate, render and keep an editable plan
        option Render the edited plan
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

clockSum# = zero# (6)
clockNow = 1
startTime = stopwatch
if workflow = 3
    @loadPlan
else
    if numberOfSelected ("Sound") <> 1
        exitScript: "Please select exactly one Sound object."
    endif
    @presetValues
    @formOverPreset
    if edit_parameters
        @editWindow
    endif
    @checkValues
    @openSource
    @clock: 2
    @analyseSource
    @chooseObjects
    @describeObjects
    @clock: 4
    random_initializeWithSeedUnsafelyButPredictably (random_seed)
    @compose
    @placeFigures
    if morphology = 2
        @shuffleControl
    endif
    random_initializeSafelyAndUnpredictably ()
endif
@clock: 6
@render
@finishOutput
@clock: 1
@measure
@report
if workflow = 2
    @keepPlan
endif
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

    # The extensions of v0.2, all off
    lmMode = 1
    lmSense = 0.5
    lmMax = 8
    syntax = 0
    syntaxWay = 1
    microRep = 0.5
    netMode = 1
    maxDepth = 2
    maxDerived = 8
    promoteP = 0.3
    rootId = 0.5
    recallP = 0.15
    novelty = 0.15
    derMin = 0.12
    derMax = 1.2
    kinship = 0.5
    ownFamily = 0
    crossMode = 1
    reciprocal = 0
    ctxMemory = 3
    ctxSense = 1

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
    elsif preset = 12
        # Morphological Articulation: the POC form, but every object brings its
        # own number of events and its own inner rhythm
        lmMode = 4
        syntax = 0.35
        syntaxWay = 5
    elsif preset = 13
        # Micro-Syntax Development: few figures, so that repetition, omission
        # and development inside them come to the front
        lmMode = 4
        syntax = 0.9
        microRep = 0.8
        density = 0.55
        rests = 0.15
        path = 2
        indep = 0.25
        relat = 1
    elsif preset = 14
        # Recursive Figures: figures become objects, their figures too; the
        # recording recedes
        lmMode = 4
        netMode = 3
        promoteP = 0.45
        maxDerived = 12
        rootId = 0.25
        recallP = 0.05
        density = 0.8
        strat = 3
        width = 0.8
        kinship = 0.6
    elsif preset = 15
        # Ancestral Morphology: every departure is answered by a return, and
        # with the ancestor its place in space returns
        lmMode = 4
        netMode = 3
        promoteP = 0.4
        rootId = 0.35
        recallP = 0.45
        density = 0.7
        strat = 3
        width = 0.9
        memory = 0.9
        memWay = 1
        kinship = 0.8
    elsif preset = 16
        # Reciprocal Form: no recursion; what has just happened shapes the
        # figures, the figures shape the time
        lmMode = 4
        crossMode = 4
        reciprocal = 0.9
        path = 2
        ctxMemory = 2.5
    elsif preset = 17
        # Family Counterpoint: each voice grows its own family
        strat = 2
        relat = 3
        path = 2
        lmMode = 5
        netMode = 3
        ownFamily = 1
        maxDerived = 10
        promoteP = 0.45
        rootId = 0.3
        density = 0.75
        indep = 0.55
        diverge = 0.6
        width = 0.85
        motion = 0.4
    elsif preset = 18
        # Emergent Multi-scale Form: all relations, each at a moderate strength
        lmMode = 4
        syntax = 0.5
        microRep = 0.4
        netMode = 6
        maxDerived = 10
        promoteP = 0.35
        rootId = 0.4
        recallP = 0.2
        crossMode = 4
        reciprocal = 0.6
        strat = 4
        relat = 2
        path = 2
        links = 2
        density = 0.8
        indep = 0.15
        diverge = 0.85
        reconverge = 0.6
        width = 0.9
        motion = 0.6
        memory = 0.4
    endif
    presetShort$# = { "Custom", "MicroSyntax", "CrossScale", "ContinuousMorphology", "Counterpoint", "SpatialMorphogenesis", "DivergenceReunion", "SpatialMemory", "EmergentPolyphony", "SparseArticulation", "DenseFabric", "MorphologicalArticulation", "MicroSyntaxDevelopment", "RecursiveFigures", "AncestralMorphology", "ReciprocalForm", "FamilyCounterpoint", "EmergentForm" }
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
    .last = 9
    repeat
        if .page = 1
            beginPause: "Edit parameters 1 of 5: grains and figures"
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
            beginPause: "Edit parameters 2 of 5: form"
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
        elsif .page = 3
            beginPause: "Edit parameters 3 of 5: voices and space"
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
            clicked = endPause: "Cancel", "Standards", "Back", "More", "Run", 5, 1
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
        elsif .page = 4
            beginPause: "Edit parameters 4 of 5: landmarks, syntax, reciprocal form"
                optionmenu: "Landmark mode", lmMode
                    option: "Legacy quartiles"
                    option: "Amplitude landmarks"
                    option: "Spectral landmarks"
                    option: "Combined morphology"
                    option: "Morphological contrast"
                real: "Landmark sensitivity", string$ (lmSense)
                natural: "Maximum landmarks", string$ (lmMax)
                real: "Adaptive syntax strength", string$ (syntax)
                optionmenu: "Syntax strategy", syntaxWay
                    option: "All operations"
                    option: "Morphological repetition"
                    option: "Internal development"
                    option: "Selective omission"
                    option: "Morphological redistribution"
                    option: "Stability and rupture"
                real: "Micro repetition tendency", string$ (microRep)
                optionmenu: "Cross scale mode", crossMode
                    option: "Legacy"
                    option: "Bottom-up"
                    option: "Top-down"
                    option: "Reciprocal"
                    option: "Reciprocal, displaced feedback (control)"
                real: "Reciprocal coupling strength", string$ (reciprocal)
                positive: "Context memory (s)", string$ (ctxMemory)
                real: "Context sensitivity", string$ (ctxSense)
            clicked = endPause: "Cancel", "Standards", "Back", "More", "Run", 5, 1
            if clicked >= 3
                lmMode = landmark_mode
                lmSense = landmark_sensitivity
                lmMax = maximum_landmarks
                syntax = adaptive_syntax_strength
                syntaxWay = syntax_strategy
                microRep = micro_repetition_tendency
                crossMode = cross_scale_mode
                reciprocal = reciprocal_coupling_strength
                ctxMemory = context_memory
                ctxSense = context_sensitivity
            endif
        else
            beginPause: "Edit parameters 5 of 5: evolving object network"
                optionmenu: "Object network mode", netMode
                    option: "Original objects only"
                    option: "Current generation"
                    option: "Related descendants"
                    option: "Contrasting families"
                    option: "Earlier ancestors"
                    option: "Mixed evolving network"
                natural: "Maximum generation depth", string$ (maxDepth)
                natural: "Derived object limit", string$ (maxDerived)
                real: "Promotion probability", string$ (promoteP)
                real: "Root identity preservation", string$ (rootId)
                real: "Ancestral recall", string$ (recallP)
                real: "Minimum novelty", string$ (novelty)
                positive: "Shortest derived object (ms)", string$ (1000 * derMin)
                positive: "Longest derived object (ms)", string$ (1000 * derMax)
                real: "Spatial kinship", string$ (kinship)
                boolean: "Each voice keeps its family", ownFamily
            clicked = endPause: "Cancel", "Standards", "Back", "Run", 4, 1
            if clicked >= 3
                netMode = object_network_mode
                maxDepth = maximum_generation_depth
                maxDerived = derived_object_limit
                promoteP = promotion_probability
                rootId = root_identity_preservation
                recallP = ancestral_recall
                novelty = minimum_novelty
                derMin = shortest_derived_object / 1000
                derMax = longest_derived_object / 1000
                kinship = spatial_kinship
                ownFamily = each_voice_keeps_its_family
            endif
        endif
        if clicked = 0
            # no window (batch use): continue with the preset values
            .page = .last
        elsif clicked = 1
            exitScript ()
        elsif clicked = 2
            @presetValues
            @formOverPreset
        elsif .page > 1 and clicked = 3
            .page -= 1
        elsif (.page = 3 or .page = 4) and clicked = 5
            .page = .last
        elsif .page = 5
            .page = .last
        else
            .page += 1
        endif
    until .page = .last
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

    @limit: lmSense, 0, 1, "Landmark_sensitivity"
    lmSense = limit.r
    @limit: lmMax, 3, 8, "Maximum_landmarks"
    lmMax = limit.r
    @limit: syntax, 0, 1, "Adaptive_syntax_strength"
    syntax = limit.r
    @limit: microRep, 0, 1, "Micro_repetition_tendency"
    microRep = limit.r
    @limit: reciprocal, 0, 1, "Reciprocal_coupling_strength"
    reciprocal = limit.r
    @limit: ctxMemory, 0.5, 30, "Context_memory"
    ctxMemory = limit.r
    @limit: ctxSense, 0, 2, "Context_sensitivity"
    ctxSense = limit.r
    @limit: maxDepth, 1, 4, "Maximum_generation_depth"
    maxDepth = limit.r
    @limit: maxDerived, 1, 24, "Derived_object_limit"
    maxDerived = limit.r
    @limit: promoteP, 0, 1, "Promotion_probability"
    promoteP = limit.r
    @limit: rootId, 0, 1, "Root_identity_preservation"
    rootId = limit.r
    @limit: recallP, 0, 0.9, "Ancestral_recall"
    recallP = limit.r
    @limit: novelty, 0, 1, "Minimum_novelty"
    novelty = limit.r
    @limit: derMin, 0.06, 1, "Shortest_derived_object"
    derMin = limit.r
    @limit: derMax, derMin + 0.05, 3, "Longest_derived_object"
    derMax = limit.r
    @limit: kinship, 0, 1, "Spatial_kinship"
    kinship = limit.r
    upR = if crossMode = 2 or crossMode >= 4 then reciprocal else 0 fi
    downR = if crossMode >= 3 then reciprocal else 0 fi
    needLm = lmMode > 1 or syntax > 0 or upR > 0 or downR > 0
    extended = needLm or netMode > 1
    if crossMode > 1 and reciprocal = 0
        @addWarning: "Cross_scale_mode has no effect, because Reciprocal_coupling_strength is 0"
    elsif crossMode = 1 and reciprocal > 0
        @addWarning: "Reciprocal_coupling_strength has no effect in the Legacy mode"
    endif

    # Fixed placement and Spatial trajectories: a main voice and two that answer
    nV = if strat = 1 or strat = 3 then 3 else nVoices fi
    @names
    writeInfoLine: "=== Multi-scale Morphological Composer v0.2.0: ", presetName$, " ==="
endproc

procedure names
    kindName$# = { "statement", "inversion", "compression", "expansion", "fragment", "return", "object" }
    typeName$# = { "statement", "development", "contrast", "return", "exposition" }
    modelName$# = { "Exposition", "Phrases", "Continuous" }
    stratName$# = { "Fixed placement", "Morphological counterpoint", "Spatial trajectories", "Emergent stereo polyphony" }
    relatName$# = { "Correspondence", "Complementarity", "Independence", "Convergence", "Divergence" }
    wayName$# = { "recalled", "developed", "mirrored", "contrasted", "partly rebuilt" }
    originName$# = { "main", "answer", "linked", "own clock", "shared", "heterophony" }
    lmName$# = { "Legacy quartiles", "Amplitude landmarks", "Spectral landmarks", "Combined morphology", "Morphological contrast" }
    syntaxName$# = { "all operations", "repetition", "development", "omission", "redistribution", "stability and rupture" }
    netName$# = { "Original objects only", "Current generation", "Related descendants", "Contrasting families", "Earlier ancestors", "Mixed evolving network" }
    crossName$# = { "Legacy", "Bottom-up", "Top-down", "Reciprocal", "Reciprocal, displaced feedback (CONTROL)" }
    ctlName$# = { "shape", "contrast", "converge", "continuity", "recall" }
    whyName$# = { "too short or too long", "silent", "mostly gaps", "not new enough", "too far from its root" }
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
    srcFluxMid = .mid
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
    calMid# = zero# (5)
    calDev# = zero# (5)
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
        calMid# [.k] = percentile.r
        calDev# [.k] = .sd + 1e-8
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
    maxObj = nObj + if netMode > 1 then maxDerived + 1 else 0 fi
    objAt# = zero# (maxObj)
    objZ## = zero## (maxObj, 5)
    objD## = zero## (maxObj, 5)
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
    objSnd# = zero# (maxObj)
    objRms# = zero# (maxObj)
    objOnset# = zero# (maxObj)
    objLocal# = zero# (maxObj)
    centre## = zero## (maxObj, 4)
    level## = zero## (maxObj, 4)
    env## = zero## (maxObj, 32)
    env12## = zero## (maxObj, 12)
    traj## = zero## (maxObj, 32)
    objN# = zero# (maxObj) + objN
    objLen# = zero# (maxObj) + objDur
    objPar# = zero# (maxObj)
    objRoot# = zero# (maxObj)
    objGen# = zero# (maxObj)
    objBorn# = zero# (maxObj)
    objBirth# = zero# (maxObj)
    objWild# = zero# (maxObj)
    objArt# = zero# (maxObj)
    nLm# = zero# (maxObj) + 4
    lmAt## = zero## (maxObj, 8)
    lmLev## = zero## (maxObj, 8)
    lmSal## = zero## (maxObj, 8)
    lmStab## = zero## (maxObj, 8)
    lmRup## = zero## (maxObj, 8)
    lmType## = zero## (maxObj, 8)
    lmFound = 0
    lmFilled = 0
    lmFallback = 0
    nPool = nObj
    # windows in which the four identity points are looked for (of 0.32 s)
    edge# = { 0.015, 0.085, 0.155, 0.225, 0.300 }
    # the smoothing of the envelope: a Gaussian of 1.3 points
    gauss# = zero# (11)
    for .k to 11
        gauss# [.k] = exp (-0.5 * ((.k - 6) / 1.3) ^ 2)
    endfor
    gauss# = gauss# / sum (gauss#)
    for .o to nObj
        selectObject: work_id
        .i0 = floor (objAt# [.o] * fs + 0.001)
        objSnd# [.o] = Extract part: .i0 / fs, (.i0 + objN) / fs, "rectangular", 1, "no"
        objRoot# [.o] = .o
        @describeOne: .o
        if needLm
            # landmarks from the frames of the recording itself
            @clock: 3
            .a = round (objAt# [.o] / dt)
            .n = min (srcN - .a, round (objDur / dt) + 1)
            .u# = zero# (.n)
            .v# = zero# (.n)
            .w# = zero# (.n)
            for .i to .n
                .u# [.i] = srcEnv# [.a + .i]
                .v# [.i] = srcCen# [.a + .i]
                .w# [.i] = srcFlux# [.a + .i]
            endfor
            @landmarks: .o, .u#, .v#, .w#, .n
            @clock: 2
        endif
    endfor

    # the network: distances between the objects, 0 = the same, 1 = the largest
    net## = zero## (maxObj, maxObj)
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
    netTop = max (.top, 1e-9)
    if .top > 1e-9
        net## = net## * (1 / .top)
    elsif nObj > 1
        @addWarning: "The sound objects cannot be told apart by their morphology"
    endif
    nearest# = zero# (maxObj) + 1
    farthest# = zero# (maxObj) + 1
    family# = zero# (maxObj) + 1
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
    sideLo = spreadOf.lo
    sideHi = spreadOf.hi
    @spreadOf: 3
    objFar# = 0.5 + 0.5 * spreadOf.r#
    farLo = spreadOf.lo
    farHi = spreadOf.hi
endproc

# Points, envelopes and spectral course of one object (needs its Sound)
procedure describeOne: .o
    selectObject: objSnd# [.o]
    objRms# [.o] = Get root-mean-square: 0, 0
    .dur = objLen# [.o]
    .nf = max (6, floor (.dur / dt + 0.001) + 1)
    @frames: objSnd# [.o], .nf
    .top = 0
    for .q to 4
        .best = -1
        for .i to .nf
            .t = (.i - 1) * dt
            if .t >= edge# [.q] * .dur / 0.32 - 1e-9 and .t < edge# [.q + 1] * .dur / 0.32 - 1e-9
                if frames.env# [.i] > .best
                    .best = frames.env# [.i]
                    centre## [.o, .q] = .t
                endif
            endif
        endfor
        if .best < 0
            # objects shorter than the frame grid
            centre## [.o, .q] = .dur * (.q - 0.5) / 4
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
    if .o <= nObj
        # local event density: onsets of the recording from 0.5 s before the
        # object to 0.5 s after it, per second
        .a = max (1, round ((objAt# [.o] - 0.5) / dt))
        .b = min (srcN, round ((objAt# [.o] + .dur + 0.5) / dt))
        .c = 0
        for .i from .a to .b
            .c += srcOnset# [.i]
        endfor
        objLocal# [.o] = .c / ((.b - .a + 1) * dt)
    endif

    # the envelope that is read over a section
    selectObject: objSnd# [.o]
    .r# = zero# (32)
    for .i to 32
        .r# [.i] = Get root-mean-square: (.i - 1) * .dur / 32, .i * .dur / 32
    endfor
    for .i to 12
        env12## [.o, .i] = Get root-mean-square: (.i - 1) * .dur / 12, .i * .dur / 12
    endfor
    .top = 0
    for .i to 32
        .s = 0
        for .k to 11
            .j = .i + .k - 6
            .j = if .j < 1 then 1 - .j else if .j > 32 then 65 - .j else .j fi fi
            .s += gauss# [.k] * .r# [.j]
        endfor
        env## [.o, .i] = .s
        .top = max (.top, .s)
    endfor
    for .i to 32
        env## [.o, .i] = env## [.o, .i] / (.top + 1e-10)
        .j = min (.nf, 1 + round ((.i - 0.5) / 32 * .dur / dt))
        traj## [.o, .i] = frames.cen# [.j]
    endfor
    if .o > nObj and needLm
        @landmarks: .o, frames.env#, frames.cen#, frames.flux#, .nf
    endif
endproc

# Descriptor .k of the objects around its middle, scaled to -1 ... 1
procedure spreadOf: .k
    .r# = zero# (maxObj)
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
    .kindIs = .kind
    if .kind = 7
        @addGrain: .o, objLen# [.o] / 2, objLen# [.o], 0, 1, 2
    else
        # 1. the list of grains
        .fac = figFac# [.kind] ^ transform * .scale * gapStretch
        if lmMode = 1
            @quartileList: .o, .kind, .fac, .scale
        else
            @landmarkList: .o, .kind, .fac, .scale
        endif
        # 2. what the state of the piece and the morphology make of it
        if shapeNow <> 0
            @contextShape: .o, shapeNow
        endif
        if syntax > 0
            @adaptSyntax: .o
        endif
        # 3. the grains
        .t = 0.018
        for .j to fgN
            .i = fgI# [.j]
            .d = fgD# [.j]
            .rev = fgR# [.j]
            .c = fgC# [.j]
            .g = .o
            if identity < 1
                if randomUniform (0, 1) < 0.5 * (1 - identity) and nObj > 1
                    # a grain of the most similar object
                    .g = nearest# [.o]
                    if lmMode = 1
                        .c = centre## [.g, .i]
                    else
                        .c = lmAt## [.g, min (.i, nLm# [.g])]
                    endif
                    .d = min (.d, 0.95 * objLen# [.g])
                    foreign += 1
                endif
                .c += randomUniform (-0.25, 0.25) * (1 - identity) * objLen# [.o]
            endif
            .a = fgA# [.j] * .amp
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
            .t += fgGap# [.j]
        endfor
    endif
    .to = nG
endproc

# The list of v0.1: tables of orders, sizes and gaps for the four points
procedure quartileList: .o, .kind, .fac, .scale
    fgN = figN# [.kind]
    for .j to fgN
        .i = figTo## [.kind, .j]
        .d = figDur## [.kind, .j]
        .rev = .kind = 2 and (.j = 2 or .j = 4)
        if transform <> 1
            if (.j - 0.5) / fgN > transform
                # a weak transformation keeps the order of the statement
                .i = min (.j, 4)
                .rev = 0
            endif
            .d = figDur## [1, .i] ^ (1 - transform) * .d ^ transform
        endif
        @grainSize: .d * .scale, .o
        .lev = level## [.o, .i]
        fgI# [.j] = .i
        fgD# [.j] = grainSize.r
        fgR# [.j] = .rev
        fgC# [.j] = centre## [.o, .i]
        fgA# [.j] = (1 - 0.28 * sensitivity * (1 - .lev)) * (0.84 + 0.16 * cos ((.j - 1) * 1.1))
        fgGap# [.j] = gapOf# [.i] * (1 + sensitivity * (0.30 - 0.55 * .lev)) * .fac
    endfor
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
        evScale# [nE] = makeFigure.scale
        evAmp# [nE] = makeFigure.amp
        evShape# [nE] = shapeNow
        evRecall# [nE] = recallNow
        evPicked# [nE] = pickedNow
        if downR > 0
            evState# [nE] = 1
            for .k to 5
                evCtl## [nE, .k] = ctxNow# [.k]
            endfor
        endif
    else
        isFull = 1
    endif
endproc

# ==============================================================================
# EXTENSIONS OF v0.2
# ==============================================================================

# Numbers for the extensions come from their own generator, so that the random
# numbers of the older mechanisms stay the same whether these are on or off.
procedure chance
    ownState = (ownState * 16807) mod 2147483647
    .r = ownState / 2147483647
endproc

procedure clip: .x, .lo, .hi
    .r = min (.hi, max (.lo, .x))
endproc

# One stopwatch for the run. @clock: k books the time since the last call on the
# stage that ends now and starts stage k.
#   1 other  2 analysis  3 landmarks  4 composing  5 derived objects  6 rendering
procedure clock: .k
    .t = stopwatch
    clockSum# [clockNow] = clockSum# [clockNow] + .t
    clockNow = .k
endproc

# ------------------------------------------------------------------------------
# Morphological landmarks
# ------------------------------------------------------------------------------
#
#   nLm# number of landmarks of an object   lmAt## time   lmLev## level (0 to 1)
#   lmSal## salience (0 to 1)               lmStab## stability around it (0 to 1)
#   lmRup## change from stable to unstable or back (0 to 1)
#   lmType## 1 energy, 2 spectrum, 3 transition, 4 energy minimum, 0 filled in
#
# Seven kinds of evidence, each scaled to 0 ... 1, are weighted by the mode:
# amplitude peaks, onset strength, flux, change of centroid, change of slope of
# the envelope, transitions between stable and unstable, and energy minima.
# They use the frames that the analysis has already made. Fewer than three
# landmarks: the loudest places of the largest gaps are added (type 0); if that
# fails too, the four quartile points are used.
procedure landmarks: .o, .env#, .cen#, .fl#, .n
    .top = 1e-12
    for .i to .n
        .top = max (.top, .env# [.i])
    endfor
    .w## = { { 0.7, 0.5, 0.5, 0.6, 0.4, 0.5, 0.3 }, { 1, 0.5, 0, 0, 0.5, 0, 0.4 }, { 0.1, 0.2, 0.7, 1, 0, 0.4, 0 }, { 0.7, 0.5, 0.5, 0.6, 0.4, 0.5, 0.3 }, { 0.1, 0.3, 0.2, 0.3, 0.1, 1.2, 0.3 } }
    @percentile: .fl#, 90
    # the floors keep a steady sound from having its noise scaled up
    .flTop = max (percentile.r, 0.3 * srcFluxMid, 1e-12)
    .dc# = zero# (.n)
    for .i from 2 to .n - 1
        .dc# [.i] = abs (ln ((.cen# [.i + 1] + 50) / (.cen# [.i - 1] + 50))) * min (1, 4 * .env# [.i] / .top)
    endfor
    @percentile: .dc#, 90
    .dcTop = max (percentile.r, 0.10)
    .wild# = zero# (.n)
    for .i to .n
        .a = max (1, .i - 1)
        .b = min (.n, .i + 1)
        for .k from .a to .b
            .wild# [.i] = .wild# [.i] + 0.5 * (min (1, .fl# [.k] / .flTop) + min (1, .dc# [.k] / .dcTop)) / (.b - .a + 1)
        endfor
    endfor
    .sal# = zero# (.n)
    .rup# = zero# (.n)
    .type# = zero# (.n) + 1
    .f# = zero# (7)
    .best = 0
    for .i from 2 to .n - 1
        .x = .env# [.i] / .top
        # height over the lowest, depth under the highest neighbour within 80 ms
        .loL = .x
        .loR = .x
        .hiL = .x
        .hiR = .x
        for .k to 8
            .y = .env# [max (1, .i - .k)] / .top
            .loL = min (.loL, .y)
            .hiL = max (.hiL, .y)
            .y = .env# [min (.n, .i + .k)] / .top
            .loR = min (.loR, .y)
            .hiR = max (.hiR, .y)
        endfor
        .peak = .env# [.i] >= .env# [.i - 1] and .env# [.i] > .env# [.i + 1]
        .hole = .env# [.i] <= .env# [.i - 1] and .env# [.i] < .env# [.i + 1]
        .f# [1] = .peak * min (1, (.x - max (.loL, .loR)) / 0.5)
        .f# [2] = min (1, max (0, (.env# [.i + 1] - .env# [.i - 1]) / .top) / 0.4)
        .f# [3] = min (1, .fl# [.i] / .flTop)
        .f# [4] = min (1, .dc# [.i] / .dcTop)
        .f# [5] = min (1, abs (.env# [min (.n, .i + 2)] - 2 * .env# [.i] + .env# [max (1, .i - 2)]) / .top / 0.5)
        .before = 0
        .after = 0
        for .k to 4
            .before += .wild# [max (1, .i - .k)] / 4
            .after += .wild# [min (.n, .i + .k)] / 4
        endfor
        .f# [6] = min (1, abs (.after - .before) / 0.4)
        .f# [7] = .hole * min (1, (min (.hiL, .hiR) - .x) / 0.5)
        .rup# [.i] = .f# [6]
        .sum = 0
        .all = 0
        .energy = 0
        .spectrum = 0
        for .k to 7
            .part = .w## [lmMode, .k] * .f# [.k]
            .sum += .part
            .all += .w## [lmMode, .k]
            if .k = 1 or .k = 2 or .k = 5
                .energy += .part
            elsif .k <= 4
                .spectrum += .part
            endif
        endfor
        .type# [.i] = if .energy >= .spectrum then 1 else 2 fi
        if .w## [lmMode, 6] * .f# [6] > max (.energy, .spectrum)
            .type# [.i] = 3
        elsif .w## [lmMode, 7] * .f# [7] > max (.energy, .spectrum)
            .type# [.i] = 4
        endif
        # quiet frames articulate only as a hole between louder ones
        if .x > 0.06 or .f# [7] > 0.3
            .sal# [.i] = .sum / .all
        endif
        .best = max (.best, .sal# [.i])
    endfor
    if lmMode = 1
        # the points of v0.1, with their salience and stability
        nLm# [.o] = 4
        for .q to 4
            .i = min (.n, 1 + round (centre## [.o, .q] / dt))
            lmAt## [.o, .q] = centre## [.o, .q]
            lmLev## [.o, .q] = level## [.o, .q]
            lmSal## [.o, .q] = if .best > 0.06 then .sal# [.i] / .best else level## [.o, .q] fi
            lmStab## [.o, .q] = 1 - min (1, .wild# [.i])
            lmRup## [.o, .q] = .rup# [.i]
            lmType## [.o, .q] = .type# [.i]
        endfor
    else
        .dur = objLen# [.o]
        .most = min (lmMax, max (3, floor (.dur / 0.03)))
        .gap = min (0.045, max (0.02, 0.8 * .dur / (.most + 1)))
        .gate = max (0.06, (0.10 + 0.5 * (1 - lmSense)) * .best)
        .free# = zero# (.n) + 1
        .got# = zero# (8)
        .c = 0
        .go = .best > 0.06
        while .go
            # the most salient free place that is a local maximum
            .at = 0
            .s = .gate
            for .i from 2 to .n - 1
                if .free# [.i] and .sal# [.i] >= .s and .sal# [.i] >= .sal# [.i - 1] and .sal# [.i] >= .sal# [.i + 1]
                    .at = .i
                    .s = .sal# [.i] + 1e-12
                endif
            endfor
            if .at = 0
                .go = 0
            else
                .c += 1
                .got# [.c] = .at
                for .i to .n
                    if abs (.i - .at) * dt < .gap - 1e-9
                        .free# [.i] = 0
                    endif
                endfor
                .go = .c < .most
            endif
        endwhile
        # not enough evidence: the loudest free places, far from the others
        .found = .c
        while .c < 3 and .c >= 0
            .at = 0
            .s = 0
            for .i from 2 to .n - 1
                .far = .n
                for .q to .c
                    .far = min (.far, abs (.i - .got# [.q]))
                endfor
                .far = min (.far, .i, .n - .i + 1)
                if .free# [.i] and .env# [.i] * sqrt (.far) > .s
                    .s = .env# [.i] * sqrt (.far)
                    .at = .i
                endif
            endfor
            if .at = 0
                .c = -1
            else
                .c += 1
                .got# [.c] = .at
                .type# [.at] = 0
                .sal# [.at] = max (.sal# [.at], 0.3 * .best)
                lmFilled += 1
                for .i to .n
                    if abs (.i - .at) * dt < .gap - 1e-9
                        .free# [.i] = 0
                    endif
                endfor
            endif
        endwhile
        if .c < 0
            lmFallback += 1
            nLm# [.o] = 4
            for .q to 4
                lmAt## [.o, .q] = centre## [.o, .q]
                lmLev## [.o, .q] = level## [.o, .q]
                lmSal## [.o, .q] = level## [.o, .q]
                lmStab## [.o, .q] = 1
                lmRup## [.o, .q] = 0
                lmType## [.o, .q] = 0
            endfor
        else
            lmFound += .found
            nLm# [.o] = .c
            .t# = zero# (.c)
            for .q to .c
                .t# [.q] = .got# [.q]
            endfor
            .t# = sort# (.t#)
            .loud = 1e-12
            .most = 1e-12
            for .q to .c
                .loud = max (.loud, .env# [.t# [.q]])
                .most = max (.most, .sal# [.t# [.q]])
            endfor
            for .q to .c
                .i = .t# [.q]
                lmAt## [.o, .q] = min (.dur - 0.005, (.i - 1) * dt)
                lmLev## [.o, .q] = .env# [.i] / .loud
                lmSal## [.o, .q] = .sal# [.i] / .most
                lmStab## [.o, .q] = 1 - min (1, .wild# [.i])
                lmRup## [.o, .q] = .rup# [.i]
                lmType## [.o, .q] = .type# [.i]
            endfor
        endif
    endif
    # what the larger scales read: how unstable, how densely articulated
    .m = 0
    for .i to .n
        .m += .wild# [.i] / .n
    endfor
    objWild# [.o] = .m
    objArt# [.o] = 0
    for .q to nLm# [.o]
        objArt# [.o] = objArt# [.o] + lmSal## [.o, .q] / objLen# [.o]
    endfor
endproc

# The list of grains of a figure, made from landmarks instead of the four points.
# The order follows the kind of figure; the distances between the landmarks give
# the rhythm and the grain sizes, their salience the accents.
#   fgN, fgI# landmark  fgC# centre  fgD# size  fgA# accent  fgR# reversed
#   fgGap# time to the next grain
procedure landmarkList: .o, .kind, .fac, .scale
    .n = nLm# [.o]
    .size# = { 0.071, 0.058, 0.040, 0.081, 0.052, 0.083 }
    .s = 1
    for .q from 2 to .n
        if lmSal## [.o, .q] > lmSal## [.o, .s]
            .s = .q
        endif
    endfor
    .q# = zero# (24)
    .c = 0
    if .kind = 2
        for .k to .n
            .q# [.k] = .n + 1 - .k
        endfor
        .c = .n + 1
        .q# [.c] = min (2, .n)
    elsif .kind = 3
        # the five most salient, in crossing pairs
        .m# = zero# (.n) + 1
        .left = .n
        while .left > 5
            .low = 9
            for .q to .n
                if .m# [.q] and lmSal## [.o, .q] < .low
                    .low = lmSal## [.o, .q]
                    .w = .q
                endif
            endfor
            .m# [.w] = 0
            .left -= 1
        endwhile
        .p# = zero# (.left)
        .k = 0
        for .q to .n
            if .m# [.q]
                .k += 1
                .p# [.k] = .q
            endif
        endfor
        for .k to .left - 2
            .q# [.c + 1] = .p# [.k]
            .q# [.c + 2] = .p# [.k + 2]
            .c += 2
        endfor
        .q# [.c + 1] = .p# [.left - 1]
        .q# [.c + 2] = .p# [.left]
        .c += 2
    elsif .kind = 4
        for .k to .n - 1
            .q# [.k] = .k
        endfor
        .q# [.n] = max (1, .n - 2)
        .q# [.n + 1] = .n
        .c = .n + 1
    elsif .kind = 5
        # begins at the most salient landmark, returns to it, then goes on
        .q# [1] = .s
        .q# [2] = if .s = 1 then 2 else 1 fi
        .q# [3] = .s
        .q# [4] = if .s < .n then .s + 1 else .s - 1 fi
        .c = 4
    else
        for .k to .n
            .q# [.k] = .k
        endfor
        .c = .n
    endif
    .mean = max (0.005, (lmAt## [.o, .n] - lmAt## [.o, 1]) / (.n - 1))
    .g0 = 0.094 * sqrt (4 / .n)
    fgN = .c
    for .j to .c
        .i = .q# [.j]
        fgR# [.j] = .kind = 2 and .j mod 2 = 0
        .d0 = .size# [.kind]
        if transform <> 1
            if (.j - 0.5) / .c > transform
                .i = min (.j, .n)
                fgR# [.j] = 0
            endif
            .d0 = .size# [1] ^ (1 - transform) * .d0 ^ transform
        endif
        fgI# [.j] = .i
        fgC# [.j] = lmAt## [.o, .i]
    endfor
    for .j to .c
        .i = fgI# [.j]
        .lev = lmLev## [.o, .i]
        # room around the landmark -> size of the grain
        .room = 9
        if .i > 1
            .room = min (.room, lmAt## [.o, .i] - lmAt## [.o, .i - 1])
        endif
        if .i < .n
            .room = min (.room, lmAt## [.o, .i + 1] - lmAt## [.o, .i])
        endif
        @clip: .room / .mean, 0.5, 1.8
        .d = .d0 * clip.r ^ 0.7 * (if .j = .c then 1.35 else 0.95 fi)
        @grainSize: .d * .scale, .o
        fgD# [.j] = grainSize.r
        fgA# [.j] = (1 - 0.28 * sensitivity * (1 - .lev)) * (0.76 + 0.24 * lmSal## [.o, .i])
        # distance to the next landmark -> time to the next grain
        .far = 1
        if .j < .c
            @clip: abs (lmAt## [.o, fgI# [.j + 1]] - lmAt## [.o, .i]) / .mean, 0.4, 2.2
            .far = clip.r ^ 0.8
        endif
        fgGap# [.j] = .g0 * .far * (0.8 + 0.4 * (.j - 1) / max (1, .c - 1)) * (1 + sensitivity * (0.30 - 0.55 * .lev)) * .fac
    endfor
endproc

# The range that the user gave for the grains, as in v0.1
procedure grainSize: .d, .o
    .d = min (0.18, .d)
    if grMin <> 10 or grMax <> 180
        .d = grMin / 1000 * (grMax / grMin) ^ (ln (max (0.005, .d) / 0.010) / ln (18))
        .d = min (grMax / 1000, max (grMin / 1000, .d))
    endif
    .r = min (.d, 0.95 * objLen# [.o])
endproc

procedure listMove: .from, .to
    fgI# [.to] = fgI# [.from]
    fgC# [.to] = fgC# [.from]
    fgD# [.to] = fgD# [.from]
    fgA# [.to] = fgA# [.from]
    fgR# [.to] = fgR# [.from]
    fgGap# [.to] = fgGap# [.from]
endproc

# Take grain .j out; its time stays as a hole.
procedure listDrop: .j
    if .j > 1
        fgGap# [.j - 1] = fgGap# [.j - 1] + fgGap# [.j]
    endif
    for .q from .j to fgN - 1
        @listMove: .q + 1, .q
    endfor
    fgN -= 1
endproc

# The least salient grain that may go: not the first, not the last, and not the
# most salient of the figure. 0 = none
procedure weakest: .o
    .r = 0
    .low = 9
    .top = 0
    for .j to fgN
        .top = max (.top, lmSal## [.o, fgI# [.j]])
    endfor
    for .j from 2 to fgN - 1
        .s = lmSal## [.o, fgI# [.j]]
        if .s < .low and .s < .top - 1e-9
            .low = .s
            .r = .j
        endif
    endfor
endproc

# ADAPTIVE SYNTAX: the measured morphology rewrites the list of grains.
# syntax (0 to 1) = strength. syntaxWay: 1 all operations, or one of
#   2 repetition  3 development  4 omission  5 redistribution  6 rupture
procedure adaptSyntax: .o
    .a = syntax
    .changed = 0
    if syntaxWay = 1 or syntaxWay = 5
        # Redistribution: the same total time, divided as the landmarks are;
        # stable places get more of it, and longer grains
        .old = 0
        .new = 0
        .t# = zero# (fgN)
        for .j to fgN - 1
            .i = fgI# [.j]
            .old += fgGap# [.j]
            .t# [.j] = max (0.012, abs (fgC# [.j + 1] - fgC# [.j])) * (0.5 + lmStab## [.o, .i])
            .new += .t# [.j]
        endfor
        for .j to fgN - 1
            .want = .t# [.j] * .old / .new
            .g = fgGap# [.j] ^ (1 - .a) * max (0.018, .want) ^ .a
            if abs (.g / fgGap# [.j] - 1) > 0.05
                nRedist += 1
                .changed = 1
            endif
            fgGap# [.j] = .g
        endfor
        for .j to fgN
            fgD# [.j] = min (0.95 * objLen# [.o], fgD# [.j] * (1 + 0.8 * .a * (lmStab## [.o, fgI# [.j]] - 0.5)))
        endfor
    endif
    if syntaxWay = 1 or syntaxWay = 4
        # Omission: weak events go, the structural ones stay
        .most = floor (fgN / 3)
        for .k to .most
            @weakest: .o
            if weakest.r > 0 and fgN > 3
                @chance
                if weakest.low < 0.25 + 0.4 * .a and chance.r < .a
                    @listDrop: weakest.r
                    nOmit += 1
                    .changed = 1
                endif
            endif
        endfor
    endif
    if syntaxWay = 1 or syntaxWay = 6
        # Rupture: a break before a transition, then a short, sharp grain; a
        # stable place is held and overlaps. Only the strongest transition and
        # the most stable place of the object count, if they are marked at all.
        .hi = 0
        .calm = 0
        for .q to nLm# [.o]
            .hi = max (.hi, lmRup## [.o, .q])
            .calm = max (.calm, lmStab## [.o, .q])
        endfor
        for .j to fgN
            .i = fgI# [.j]
            if .hi > 0.35 and lmRup## [.o, .i] >= 0.9 * .hi
                if .j > 1
                    fgGap# [.j - 1] = fgGap# [.j - 1] * (1 + 0.8 * .a)
                endif
                fgD# [.j] = max (0.012, fgD# [.j] * (1 - 0.45 * .a))
                fgA# [.j] = min (1.15, fgA# [.j] * (1 + 0.2 * .a))
                if .a > 0.5 and .hi > 0.8
                    fgR# [.j] = 1 - fgR# [.j]
                endif
                nRupture += 1
                .changed = 1
            elsif .calm > 0.4 and lmStab## [.o, .i] >= 0.95 * .calm
                fgD# [.j] = min (0.95 * objLen# [.o], fgD# [.j] * (1 + 0.5 * .a))
                fgGap# [.j] = fgGap# [.j] * (1 - 0.15 * .a)
                nHeld += 1
                .changed = 1
            endif
        endfor
    endif
    if (syntaxWay = 1 or syntaxWay = 3) and fgN >= 3
        # Development: the last grain goes on from the most salient earlier one:
        # it begins where that one ended and takes over its size, accent and time
        @chance
        if chance.r < .a
            .s = 1
            for .j from 2 to fgN - 1
                if lmSal## [.o, fgI# [.j]] > lmSal## [.o, fgI# [.s]]
                    .s = .j
                endif
            endfor
            .n = fgN
            fgC# [.n] = min (objLen# [.o], fgC# [.s] + 0.75 * fgD# [.s])
            fgD# [.n] = min (0.95 * objLen# [.o], fgD# [.s] * (1.1 + 0.6 * lmStab## [.o, fgI# [.s]]))
            fgA# [.n] = 0.94 * fgA# [.s]
            fgR# [.n] = fgR# [.s]
            fgGap# [.n - 1] = 1.15 * fgGap# [.s]
            fgI# [.n] = fgI# [.s]
            nDevelop += 1
            .changed = 1
        endif
    endif
    if (syntaxWay = 1 or syntaxWay = 2) and microRep > 0 and fgN < 16
        # Repetition: the most salient event is heard again. Each time it is read
        # a little later in the object, its spacing opens or closes with the
        # level that follows it, and the accent alternates.
        @chance
        if chance.r < .a * (0.3 + 0.7 * microRep)
            .s = 1
            for .j from 2 to fgN
                .x = lmSal## [.o, fgI# [.j]] * (0.6 + 0.4 * lmStab## [.o, fgI# [.j]])
                if .x > lmSal## [.o, fgI# [.s]] * (0.6 + 0.4 * lmStab## [.o, fgI# [.s]])
                    .s = .j
                endif
            endfor
            @chance
            .reps = 1 + floor (chance.r * 3 * microRep)
            .i = fgI# [.s]
            .ratio = 1.28
            if .i < nLm# [.o]
                if lmLev## [.o, .i + 1] > lmLev## [.o, .i]
                    .ratio = 0.78
                endif
            endif
            .last = fgGap# [.s]
            .g = max (0.6 * fgD# [.s], 0.55 * .last)
            for .r to .reps
                for .q to fgN - .s
                    @listMove: fgN + 1 - .q, fgN + 2 - .q
                endfor
                fgN += 1
                .j = .s + 1
                @listMove: .s, .j
                fgGap# [.s] = .g
                fgC# [.j] = min (objLen# [.o], fgC# [.s] + 0.22 * fgD# [.s])
                fgD# [.j] = max (0.012, 0.88 * fgD# [.s])
                fgA# [.j] = fgA# [.s] * if .r mod 2 = 1 then 0.78 else 1.12 fi
                fgGap# [.j] = .last
                .g = max (0.02, .g * .ratio)
                .s = .j
                nMicroRep += 1
            endfor
            .changed = 1
        endif
    endif
    nSyntax += .changed
endproc

# CONTEXT -> SYNTAX. .x > 0: it has become dense, the figure gets simpler and
# shorter. .x < 0: it has become sparse, the figure gets longer and restates its
# two strongest events.
procedure contextShape: .o, .x
    if .x > 0
        for .k to round (0.5 * .x * fgN)
            @weakest: .o
            if weakest.r > 0
                @listDrop: weakest.r
                nCtxOmit += 1
            endif
        endfor
        for .j to fgN
            fgGap# [.j] = fgGap# [.j] * (1 - 0.3 * .x)
            fgD# [.j] = max (0.012, fgD# [.j] * (1 - 0.3 * .x))
        endfor
    else
        .x = -.x
        for .j to fgN
            fgGap# [.j] = fgGap# [.j] * (1 + 0.4 * .x)
            fgD# [.j] = min (0.95 * objLen# [.o], fgD# [.j] * (1 + 0.7 * .x))
        endfor
        if .x > 0.35
            .a = 1
            for .j from 2 to fgN
                if lmSal## [.o, fgI# [.j]] > lmSal## [.o, fgI# [.a]]
                    .a = .j
                endif
            endfor
            .b = if .a = 1 then 2 else 1 fi
            for .j to fgN
                if .j <> .a and lmSal## [.o, fgI# [.j]] > lmSal## [.o, fgI# [.b]]
                    .b = .j
                endif
            endfor
            .n = fgN
            @listMove: min (.a, .b), .n + 1
            @listMove: max (.a, .b), .n + 2
            fgN += 2
            fgGap# [.n] = max (fgGap# [.n], 0.09)
            fgA# [.n + 1] = 0.85 * fgA# [.n + 1]
            nCtxAdd += 2
        endif
    endif
endproc

# ------------------------------------------------------------------------------
# The compositional state (top-down)
# ------------------------------------------------------------------------------
#
# Read from the figures that exist already and begin before .t. Older ones count
# less: weight exp (-age / memory). Five controls follow it slowly, one set for
# each voice, so that they do not swing from figure to figure:
#   1 shape      -1 sparse ... 1 dense, against the density of the last minutes
#   2 contrast   one object comes too often        -> a contrasting one
#   3 converge   strong contrast for a long time   -> a similar object, and the
#                                                      voices move together
#   4 continuity many fragments and compressions   -> a whole figure
#   5 recall     far from the recording            -> back to an ancestor
procedure context: .v, .t
    .w = 0
    .long = 0
    .short = 0
    .frag = 0
    .con = 0
    .away = 0
    .sound = 0
    .own = 0
    .ownEnd = 0
    .use# = zero# (maxObj)
    .prev = 0
    for .i from max (1, nE - 150) to nE
        .age = .t - evOn# [.i]
        if .age > 0 and .age < 6 * ctxMemory
            .x = exp (-.age / ctxMemory)
            if evVoice# [.i] = .v
                # density is that of the own voice: the other voices of a
                # section are written after the main one
                .short += .x / ctxMemory
                .long += exp (-.age / (4 * ctxMemory)) / (4 * ctxMemory)
                .own += .x
                .ownEnd = max (.ownEnd, evOn# [.i] + evLen# [.i])
            endif
            .w += .x
            .o = evObj# [.i]
            .use# [.o] = .use# [.o] + .x
            .frag += .x * (evKind# [.i] = 3 or evKind# [.i] = 5)
            .away += .x * objGen# [.o]
            if .prev > 0
                .con += .x * net## [.prev, .o]
            endif
            .prev = .o
            .sound += evOn# [.i] + evLen# [.i] > .t
        endif
    endfor
    if .w > 0.5
        # both densities as if the piece had always been going on
        .short = .short / (1 - exp (-.t / ctxMemory))
        .long = .long / (1 - exp (-.t / (4 * ctxMemory)))
        .most = 0
        for .o to nPool
            if .use# [.o] > .most
                .most = .use# [.o]
                ctxObject = .o
            endif
        endfor
        .rest = max (0, .t - .ownEnd - 0.3)
        .g = ctxSense
        .aim# = zero# (5)
        if .own > 0.5
            @clip: .g * (1.6 * ln (.short / .long) + 0.25 * max (0, .sound - 1) - 0.8 * .rest), -1, 1
            .aim# [1] = clip.r
        endif
        @clip: .g * (.most / .w - 0.40) / 0.3, 0, 1
        .aim# [2] = clip.r
        @clip: .g * (.con / .w - 0.50) / 0.25, 0, 1
        .aim# [3] = clip.r
        @clip: .g * (.frag / .w - 0.40) / 0.35, 0, 1
        .aim# [4] = clip.r
        @clip: .g * (.away / .w - 0.25) / 0.8, 0, 1
        .aim# [5] = clip.r
        for .k to 5
            ctl## [.v, .k] = ctl## [.v, .k] + 0.4 * (.aim# [.k] - ctl## [.v, .k])
        endfor
    endif
    nCtx = min (maxE, nCtx + 1)
    for .k to 5
        ctxHist## [nCtx, .k] = ctl## [.v, .k]
        ctxNow# [.k] = ctl## [.v, .k]
    endfor
    if crossMode = 5 and nCtx > 1
        # the control: the state of some other, earlier moment
        @chance
        .q = 1 + floor (chance.r * (nCtx - 1))
        for .k to 5
            ctxNow# [.k] = ctxHist## [.q, .k]
        endfor
    endif
endproc

# The state may change what comes next. At most one change for one figure.
procedure contextChoice: .o, .kind
    .r = .o
    .k = .kind
    @chance
    if chance.r < downR * ctxNow# [4] and (.kind = 3 or .kind = 5)
        .k = if chance.r < 0.5 * downR * ctxNow# [4] then 1 else 6 fi
        nCtxKind += 1
    else
        @chance
        if chance.r < downR * ctxNow# [2]
            # original object far from the one heard too often, not heard lately
            .best = -9
            for .q to nObj
                .s = net## [ctxObject, .q] - 0.8 * context.use# [.q] / max (0.1, context.w)
                if .q <> ctxObject and .s > .best
                    .best = .s
                    .r = .q
                endif
            endfor
            .k = otherWay# [.kind]
            nCtxContrast += 1
        else
            @chance
            if chance.r < downR * ctxNow# [3] and nE > 0
                .q = evObj# [nE]
                .r = nearest# [.q]
                nCtxConverge += 1
            endif
        endif
    endif
endproc

# ------------------------------------------------------------------------------
# The evolving network
# ------------------------------------------------------------------------------
#
# Objects 1 to nObj come from the recording. Objects nObj + 1 to nPool are
# figures of this composition: rendered, analysed like the others and measured
# on the same scale (middle, deviation and largest distance of the originals).
#   objPar# parent  objRoot# original ancestor  objGen# generation
#   objBorn# the time from which it may be used  objLen# duration

# Before every figure: what the extensions make of the choice of the older
# mechanisms. With all of them off, nothing changes and no number is drawn.
# .free = 0: the object and the kind are bound to a figure of another voice.
procedure steer: .v, .o, .kind, .t, .free
    shapeNow = 0
    recallNow = 0
    pickedNow = 0
    if downR > 0
        @context: .v, .t
    endif
    if netMode > 1 and .free
        @evolve: .v, .o, .t
        .o = evolve.r
    endif
    if downR > 0
        if .free and recallNow = 0
            @contextChoice: .o, .kind
            .o = contextChoice.r
            .kind = contextChoice.k
        endif
        shapeNow = downR * ctxNow# [1]
        if abs (shapeNow) < 0.08
            shapeNow = 0
        else
            nCtxShape += 1
        endif
    endif
endproc

procedure evolve: .v, .o, .t
    .r = .o
    if ownFamily
        # every voice stays with the descendants of one family
        .f = family# [home]
        if .v > 1
            .f = family# [farthest# [home]]
            if .v = 3
                .f = 6 - .f - family# [home]
                .f = min (size (lead#), max (1, .f))
            endif
        endif
        if family# [.r] <> .f
            .low = 9
            for .q to nObj
                if family# [.q] = .f and net## [.o, .q] < .low
                    .low = net## [.o, .q]
                    .r = .q
                endif
            endfor
        endif
        .o = .r
    endif
    .prev = netCur# [.v]
    if objGen# [.prev] > 0
        .p = recallP
        if downR > 0
            .p = min (0.9, .p + 0.5 * downR * ctxNow# [5])
        endif
        if .p > 0
            @chance
            if chance.r < .p
                # back to the parent, or to the origin itself
                .r = if chance.r < 0.5 * .p then objPar# [.prev] else objRoot# [.prev] fi
                recallNow = 1
                nRecall += 1
            endif
        endif
    endif
    if recallNow = 0 and nPool > nObj
        .way = netMode
        if .way = 6
            @chance
            .way = 2 + floor (3.999 * chance.r)
        endif
        if .way = 5 and objGen# [.prev] > 0
            .r = objPar# [.prev]
            pickedNow = 1
            nPicked += 1
        else
            @chance
            if chance.r < 1 - 0.6 * rootId
                .deep = 0
                for .q from nObj + 1 to nPool
                    if objBorn# [.q] <= .t
                        .deep = max (.deep, objGen# [.q])
                    endif
                endfor
                .best = 1e9
                for .q from nObj + 1 to nPool
                    if objBorn# [.q] <= .t and .q <> .prev
                        .s = 1e9
                        if .way = 2
                            if objGen# [.q] = .deep
                                .s = net## [.o, .q]
                            endif
                        elsif .way = 4
                            if family# [.q] <> family# [.o]
                                .s = -net## [.o, .q]
                            endif
                        elsif objRoot# [.q] = objRoot# [.o]
                            .s = -0.35 * objGen# [.q]
                        endif
                        .s += 0.6 / (1 + netStep# [.v] - netSeen## [.v, .q])
                        if .s < .best and .s < 1e8
                            .best = .s
                            .r = .q
                        endif
                    endif
                endfor
                if .r > nObj
                    pickedNow = 1
                    nPicked += 1
                endif
            endif
        endif
    endif
endproc

# May the figure of event .i become an object? Its audio is rendered here.
procedure promote: .i
    if netMode > 1 and isFull = 0
        .par = evObj# [.i]
        .g = objGen# [.par] + 1
        # not all at the beginning, and room for the later generations
        .open = ceiling (maxDerived * min (1, 0.15 + 1.1 * evOn# [.i] / pieceDur))
        if .g = 1 and maxDepth > 1 and derivedOf# [1] >= ceiling (0.6 * maxDerived)
            .open = 0
        endif
        if evKind# [.i] < 7 and .g <= maxDepth and nPool - nObj < .open
            @chance
            if chance.r < promoteP
                @clock: 5
                @tryPromotion: .i, .par, .g
                @clock: 4
            endif
        endif
    endif
endproc

procedure tryPromotion: .i, .par, .g
    nTried += 1
    .why = 0
    .t0 = gOn# [evFrom# [.i]]
    # a multiple of 96 samples (at most 2 ms of silence are added), so that the
    # 32 and the 12 windows of its envelope begin and end on samples: older and
    # newer Praat versions treat parts of a sample differently
    .n = 96 * ceiling (round ((evLen# [.i] - .t0) * fs) / 96)
    if .n / fs < derMin or .n / fs > derMax
        .why = 1
    else
        .id = Create Sound from formula: "derived", 1, 0, .n / fs, fs, "0"
        for .q from evFrom# [.i] to evTo# [.i]
            @grain: .q
            @mixInto: .id, round ((gOn# [.q] - .t0) * fs), .n
            removeObject: grain.id
        endfor
        selectObject: .id
        .r = Get root-mean-square: 0, 0
        if .r = undefined or .r < 0.02 * objRms# [.par]
            .why = 2
            removeObject: .id
        else
            # at the level of its parent, so that generations do not fade away
            Formula: "self * " + string$ (objRms# [.par] / .r)
            .o = nPool + 1
            objSnd# [.o] = .id
            objN# [.o] = .n
            objLen# [.o] = .n / fs
            objLocal# [.o] = objLocal# [.par]
            objPar# [.o] = .par
            objRoot# [.o] = objRoot# [.par]
            objGen# [.o] = .g
            objBorn# [.o] = evOn# [.i] + evLen# [.i] + 0.02
            objBirth# [.o] = .i
            family# [.o] = family# [objRoot# [.o]]
            .a = lmFound
            .b = lmFilled
            .c = lmFallback
            @describeOne: .o
            @placeInNetwork: .o
            if placeInNetwork.active < 0.4
                .why = 3
            elsif placeInNetwork.near < novelty
                .why = 4
            elsif net## [.o, objRoot# [.o]] > 2.2 - 1.4 * rootId
                .why = 5
            endif
            if .why
                removeObject: .id
                objSnd# [.o] = 0
                lmFound = .a
                lmFilled = .b
                lmFallback = .c
            else
                nPool = .o
                nPromoted += 1
                derivedOf# [.g] = derivedOf# [.g] + 1
                evChild# [.i] = .o
            endif
        endif
    endif
    if .why
        rejected# [.why] = rejected# [.why] + 1
    endif
endproc

procedure mixInto: .to, .at, .n
    .t1 = (.at + 0.1) / fs
    .t2 = min (.n, .at + grain.n) / fs
    if .t2 > .t1
        selectObject: .to
        Formula (part): .t1, .t2, 1, 1, "self + " + string$ (grain.gain) + " * object [" + string$ (grain.id) + ", 1, col - " + string$ (.at) + "]"
    endif
endproc

# The five descriptors of object .o from the frames just measured, and its
# distances to all others, on the frozen scale of the originals.
procedure placeInNetwork: .o
    .n = size (frames.env#)
    .top = 0
    for .i to .n
        .top = max (.top, frames.env# [.i])
    endfor
    .se = 0
    .s2 = 0
    .su = 0
    .sc = 0
    .sf = 0
    .active = 0
    for .i to .n
        .x = frames.env# [.i]
        .se += .x
        .s2 += .x ^ 2
        .su += .x * (.i - 1) / max (1, .n - 1)
        .sc += .x * frames.cen# [.i]
        .sf += frames.flux# [.i]
        .active += (.x > 0.05 * .top) / .n
    endfor
    .mean = .se / .n
    objD## [.o, 1] = ln (objRms# [.o] + 1e-8)
    objD## [.o, 2] = ln (.sc / .se + 1)
    objD## [.o, 3] = ln (.sf / .n + 1e-8)
    objD## [.o, 4] = .su / .se
    objD## [.o, 5] = sqrt (max (0, .s2 / .n - .mean ^ 2)) / .mean
    for .k to 5
        objZ## [.o, .k] = (objD## [.o, .k] - calMid# [.k]) / calDev# [.k]
    endfor
    .near = 9
    .lo = 9
    .hi = -1
    for .q to .o - 1
        .s = 0
        for .k to 5
            .s += (objZ## [.o, .k] - objZ## [.q, .k]) ^ 2
        endfor
        .s = sqrt (.s) / netTop
        net## [.o, .q] = .s
        net## [.q, .o] = .s
        .near = min (.near, .s)
        if .q <= nObj
            if .s < .lo
                .lo = .s
                nearest# [.o] = .q
            endif
            if .s > .hi
                .hi = .s
                farthest# [.o] = .q
            endif
        endif
    endfor
    net## [.o, .o] = 0
    @clip: 2 * (objD## [.o, 4] - sideLo) / max (1e-6, sideHi - sideLo) - 1, -1, 1
    objSide# [.o] = clip.r
    @clip: (objD## [.o, 3] - farLo) / max (1e-6, farHi - farLo), 0, 1
    objFar# [.o] = clip.r
endproc

# A section may be led by a descendant of its planned anchor: a sound that the
# composition has made then shapes the time of what follows.
procedure sectionAnchor
    if netMode > 1 and sec > 1 and nPool > nObj
        .a = secAnchor# [sec]
        .best = 0
        for .q from nObj + 1 to nPool
            if objRoot# [.q] = objRoot# [.a] and objBorn# [.q] <= (sec - 1) * secLen
                if .best = 0
                    .best = .q
                elsif objGen# [.q] >= objGen# [.best]
                    .best = .q
                endif
            endif
        endfor
        if .best > 0
            @chance
            if chance.r < 1 - 0.7 * rootId
                secAnchor# [sec] = .best
                nLed += 1
            endif
        endif
    endif
    if upR > 0
        # an unstable anchor lets the voices go apart, a stable one joins them
        secLift# [sec] = 0.8 * upR * (objWild# [secAnchor# [sec]] - wildMid)
    endif
endproc

# BOTTOM-UP: the object just heard sets the time to the next figure. Dense
# articulation pushes on, a stable object holds the music back; after a strong
# transition the phrase breathes.
procedure pushTime: .o, .step
    .r = .step
    if upR > 0
        @clip: (objArt# [.o] - artMid) / artDev, -1.5, 1.5
        .r = .step * exp (-0.35 * upR * clip.r)
        .rup = 0
        for .q to nLm# [.o]
            .rup = max (.rup, lmRup## [.o, .q] * lmSal## [.o, .q])
        endfor
        phraseN += 1
        if phraseN >= 5 and .rup > 0.6
            .r += 0.3 * upR * .rup
            phraseN = 0
            nBreath += 1
        endif
        nPush += 1
    endif
endproc

procedure prepareExtensions
    ownState = (random_seed * 7919 + 12345) mod 2147483646 + 1
    shapeNow = 0
    recallNow = 0
    pickedNow = 0
    phraseN = 0
    evScale# = zero# (maxE)
    evAmp# = zero# (maxE)
    evShape# = zero# (maxE)
    evState# = zero# (maxE)
    evRecall# = zero# (maxE)
    evPicked# = zero# (maxE)
    evChild# = zero# (maxE)
    evCtl## = zero## (maxE, 5)
    fgI# = zero# (40)
    fgC# = zero# (40)
    fgD# = zero# (40)
    fgA# = zero# (40)
    fgR# = zero# (40)
    fgGap# = zero# (40)
    ctl## = zero## (nV, 5)
    ctxNow# = zero# (5)
    ctxObject = 1
    ctxHist## = zero## (if downR > 0 then maxE else 1 fi, 5)
    nCtx = 0
    nSyntax = 0
    nRedist = 0
    nOmit = 0
    nRupture = 0
    nHeld = 0
    nDevelop = 0
    nMicroRep = 0
    nCtxShape = 0
    nCtxOmit = 0
    nCtxAdd = 0
    nCtxKind = 0
    nCtxContrast = 0
    nCtxConverge = 0
    nRecall = 0
    nPicked = 0
    nLed = 0
    nTried = 0
    nPromoted = 0
    nPush = 0
    nBreath = 0
    nKin = 0
    rejected# = zero# (5)
    derivedOf# = zero# (4)
    # the originals give the scale of the bottom-up relations
    artMid = 0
    artDev = 1
    wildMid = 0
    if needLm
        for .o to nObj
            artMid += objArt# [.o] / nObj
            wildMid += objWild# [.o] / nObj
        endfor
        .s = 0
        for .o to nObj
            .s += (objArt# [.o] - artMid) ^ 2 / nObj
        endfor
        artDev = max (0.05 * artMid + 1e-6, sqrt (.s))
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
    if upR > 0
        .r = min (1, max (0, .r + secLift# [min (nS, 1 + floor (max (0, .x) * nS))]))
    endif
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
    @prepareExtensions
    @planSections
    appendInfoLine: "Composing ", nS, " sections..."
    netCur# = zero# (nV) + home
    netStep# = zero# (nV)
    netSeen## = zero## (nV, maxObj)
    restFrom# = zero# (maxE)
    restTo# = zero# (maxE)
    nRest = 0
    restEnd = 0
    firstEnd = 0
    for sec to nS
        secA = nE + 1
        @sectionAnchor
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
    secLift# = zero# (nS)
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
    shapeNow = 0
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
        @steer: 1, .o, .k, .t0 + .at * .f, 0
        @makeFigure: .o, .k, .scale# [(.j - 1) mod 6 + 1], 1
        @addEvent: .t0 + .at * .f, .o, .k, 1, sec, 1, 0, 0.6
        @promote: nE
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
        @steer: 1, .o, .kind, .at, 1
        .o = steer.o
        .kind = steer.kind
        @makeFigure: .o, .kind, .s, .amp
        @addEvent: .at, .o, .kind, 1, sec, 1, 0, .u
        @promote: nE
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
        @steer: 1, .o, .kind, .t0 + .time, 1
        .o = steer.o
        .kind = steer.kind
        @heard: 1, .o

        .scale = secScale# [sec] * (0.85 + 0.25 * (1 - .u))
        @makeFigure: .o, .kind, .scale, 0.65 + 0.32 * .u
        @addEvent: .t0 + .time, .o, .kind, 1, sec, 1, 0, .u
        .main = nE
        @promote: nE
        .groupEnd = max (.groupEnd, .time + evLen# [.main])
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
                if netMode > 1 and relat = 3 and .o > nObj
                    # a descendant is answered by its parent
                    .o2 = objPar# [.o]
                endif
                @steer: .v, .o2, .k2, .t0 + .time + 0.13, 0
                @makeFigure: .o2, .k2, 0.88, 0.48
                @addEvent: .t0 + .time + 0.13, .o2, .k2, .v, sec, 2, .main, .u
                .groupEnd = max (.groupEnd, .time + 0.13 + makeFigure.len)
            endif
        endif

        .step = 1 / (secRate# [sec] * density * (0.47 + 0.92 * .u))
        @pushTime: .o, .step
        .time += pushTime.r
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
        if downR > 0
            # after long contrast the voices come together
            .ind = .ind * (1 - 0.6 * downR * evCtl## [.m, 3])
        endif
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
                    makeFigure.scale = evScale# [.m]
                    makeFigure.amp = evAmp# [.m]
                    shapeNow = evShape# [.m]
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
                    .d = objLen# [.o] * 0.5
                endif
                if v = 3
                    .d = .d * 1.6
                    .s = .s * 1.1
                endif
                @steer: v, .o2, .k2, evOn# [.m] + .d, 0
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
            .kind = otherWay# [secMain# [sec]]
            if .j mod 3 = 2
                .kind = 2
            endif
            @changeKind: .kind, 0
            if changeKind.r = 5
                .kind = 5
            endif
            @steer: v, .o, .kind, .on, 1
            .o = steer.o
            .kind = steer.kind
            @heard: v, .o
            @makeFigure: .o, .kind, secScale# [sec] * (0.85 + 0.25 * (1 - .u)), 0.9 * (0.65 + 0.32 * .u)
            @addEvent: .on, .o, .kind, v, sec, 4, 0, .u
            @promote: nE
        endif
        .j += 1
        .step = 1 / (.speed * secRate# [sec] * density * (0.47 + 0.92 * .u))
        @pushTime: netCur# [v], .step
        .time += pushTime.r
    endwhile
endproc

# The part of a second voice that is its own
procedure ownShare: .ind
    .r = if strat = 4 then max (0, (.ind - 0.45) / 0.55) else .ind fi
endproc

# ==============================================================================
# THE EDITABLE PLAN
# ==============================================================================
#
# Workflow 2 leaves, beside the result, five objects with one common name:
#   Table ..._plan      one row for each figure; this is the one to edit
#   Table ..._grains    the realized micro-schedule (which grain, where, when)
#   Table ..._objects   the sound objects: ancestry, descriptors, landmarks
#   Table ..._settings  the settings that a rebuilt figure needs
#   Sound ..._pool      the audio of all objects, one after the other
# Workflow 3 needs the selected plan and finds the other four by their names.
# Nothing is analysed or composed again.
#
# TO EDIT                            WHAT HAPPENS
#   start, voice                     the stored grains are used as they are
#   amplitude (factor, 1 = as made)  stored grains, other level
#   position_start, position_end     stored grains, other place (-1 to 1); the
#                                    place does not follow the voice by itself
#   duration_factor                  stored grains; times and sizes multiplied
#   repeats                          stored grains, the whole figure again
#   transformation, object           the figure is built anew, with the seed of
#                                    the event: always the same new figure
# Rows may be removed. New rows need start, transformation, object and voice; an
# empty cell gets a usual value. The level of the whole result is set anew. The columns after "_info" are for reading only.

procedure listSettings
    settingName$# = { "random_seed", "morphology", "pieceDur", "fs", "nObj", "nPool", "nV", "nS", "secLen", "objDur", "nCand", "home", "formMode", "strat", "relat", "path", "links", "lmMode", "lmSense", "lmMax", "syntax", "syntaxWay", "microRep", "netMode", "maxDepth", "maxDerived", "promoteP", "rootId", "recallP", "novelty", "kinship", "crossMode", "reciprocal", "ctxMemory", "ctxSense", "upR", "downR", "needLm", "extended", "grMin", "grMax", "transform", "identity", "fragm", "repeatT", "density", "coupling", "sensitivity", "contrast", "recur", "rests", "indep", "diverge", "reconverge", "width", "motion", "trajSource", "memory", "memWay", "netTop", "source_dur", "source_t0", "planKey" }
endproc

procedure columnNames
    objColumns$ = "object start samples parent root family generation available_from rms onset_strength onsets_per_s side distance nearest farthest instability articulation landmarks"
    for .k to 5
        objColumns$ = objColumns$ + " d" + string$ (.k)
    endfor
    for .k to 4
        objColumns$ = objColumns$ + " point" + string$ (.k) + " level" + string$ (.k)
    endfor
    for .k to 8
        objColumns$ = objColumns$ + " at" + string$ (.k) + " lev" + string$ (.k) + " sal" + string$ (.k) + " stab" + string$ (.k) + " rup" + string$ (.k) + " type" + string$ (.k)
    endfor
    for .k to 32
        objColumns$ = objColumns$ + " env" + string$ (.k)
    endfor
    planColumns$ = "event start transformation object voice duration_factor amplitude position_start position_end repeats _info made_transformation made_object parent_object root_object family generation origin linked_to section duration first_grain last_grain figure_scale figure_level context envelope memory recall network_choice became_object seed has_state shape contrast converge continuity recall_wish plan_key"
endproc

procedure keepPlan
    @listSettings
    @columnNames
    .base$ = source_name$ + "_msm_" + presetName$ + if morphology = 2 then "_shuffled" else "" fi
    # the same settings give the same key; tables of other runs have another one
    planKey = nE * 1000003 + nG * 1009 + random_seed
    for .i to nE
        planKey += round (1000 * evOn# [.i]) + evObj# [.i] * .i
    endfor

    .rank# = zero# (nE)
    for .n to nE
        .rank# [order# [.n]] = .n
    endfor
    plan_id = Create Table with column names: .base$ + "_plan", nE, planColumns$
    for .n to nE
        .i = order# [.n]
        .o = evObj# [.i]
        Set numeric value: .n, "event", .n
        Set numeric value: .n, "start", evOn# [.i]
        Set string value: .n, "transformation", kindName$# [evKind# [.i]]
        Set numeric value: .n, "object", .o
        Set numeric value: .n, "voice", evVoice# [.i]
        Set numeric value: .n, "duration_factor", 1
        Set numeric value: .n, "amplitude", 1
        Set numeric value: .n, "position_start", evP0# [.i]
        Set numeric value: .n, "position_end", evP1# [.i]
        Set numeric value: .n, "repeats", 1
        Set string value: .n, "_info", "|"
        Set string value: .n, "made_transformation", kindName$# [evKind# [.i]]
        Set numeric value: .n, "made_object", .o
        Set numeric value: .n, "parent_object", objPar# [.o]
        Set numeric value: .n, "root_object", objRoot# [.o]
        Set numeric value: .n, "family", family# [.o]
        Set numeric value: .n, "generation", objGen# [.o]
        Set string value: .n, "origin", originName$# [evWay# [.i]]
        Set numeric value: .n, "linked_to", if evMain# [.i] > 0 then .rank# [max (1, evMain# [.i])] else 0 fi
        Set numeric value: .n, "section", evSec# [.i]
        Set numeric value: .n, "duration", evLen# [.i]
        Set numeric value: .n, "first_grain", evFrom# [.i]
        Set numeric value: .n, "last_grain", evTo# [.i]
        Set numeric value: .n, "figure_scale", evScale# [.i]
        Set numeric value: .n, "figure_level", evAmp# [.i]
        Set numeric value: .n, "context", evShape# [.i]
        Set numeric value: .n, "envelope", evU# [.i]
        Set numeric value: .n, "memory", evMem# [.i]
        Set numeric value: .n, "recall", evRecall# [.i]
        Set numeric value: .n, "network_choice", evPicked# [.i]
        Set numeric value: .n, "became_object", evChild# [.i]
        Set numeric value: .n, "seed", random_seed + 7919 * .n
        Set numeric value: .n, "has_state", evState# [.i]
        Set numeric value: .n, "shape", evCtl## [.i, 1]
        Set numeric value: .n, "contrast", evCtl## [.i, 2]
        Set numeric value: .n, "converge", evCtl## [.i, 3]
        Set numeric value: .n, "continuity", evCtl## [.i, 4]
        Set numeric value: .n, "recall_wish", evCtl## [.i, 5]
        Set numeric value: .n, "plan_key", planKey
    endfor

    grains_id = Create Table with column names: .base$ + "_grains", nG, "grain object centre size onset level reversed"
    for .g to nG
        Set numeric value: .g, "grain", .g
        Set numeric value: .g, "object", gObj# [.g]
        Set numeric value: .g, "centre", gCen# [.g]
        Set numeric value: .g, "size", gDur# [.g]
        Set numeric value: .g, "onset", gOn# [.g]
        Set numeric value: .g, "level", gAmp# [.g]
        Set numeric value: .g, "reversed", gRev# [.g]
    endfor

    objects_id = Create Table with column names: .base$ + "_objects", nPool, objColumns$
    for .o to nPool
        Set numeric value: .o, "object", .o
        Set numeric value: .o, "start", objAt# [.o]
        Set numeric value: .o, "samples", objN# [.o]
        Set numeric value: .o, "parent", objPar# [.o]
        Set numeric value: .o, "root", objRoot# [.o]
        Set numeric value: .o, "family", family# [.o]
        Set numeric value: .o, "generation", objGen# [.o]
        Set numeric value: .o, "available_from", objBorn# [.o]
        Set numeric value: .o, "rms", objRms# [.o]
        Set numeric value: .o, "onset_strength", objOnset# [.o]
        Set numeric value: .o, "onsets_per_s", objLocal# [.o]
        Set numeric value: .o, "side", objSide# [.o]
        Set numeric value: .o, "distance", objFar# [.o]
        Set numeric value: .o, "nearest", nearest# [.o]
        Set numeric value: .o, "farthest", farthest# [.o]
        Set numeric value: .o, "instability", objWild# [.o]
        Set numeric value: .o, "articulation", objArt# [.o]
        Set numeric value: .o, "landmarks", nLm# [.o]
        for .k to 5
            Set numeric value: .o, "d" + string$ (.k), objD## [.o, .k]
        endfor
        for .k to 4
            Set numeric value: .o, "point" + string$ (.k), centre## [.o, .k]
            Set numeric value: .o, "level" + string$ (.k), level## [.o, .k]
        endfor
        for .k to 8
            Set numeric value: .o, "at" + string$ (.k), lmAt## [.o, .k]
            Set numeric value: .o, "lev" + string$ (.k), lmLev## [.o, .k]
            Set numeric value: .o, "sal" + string$ (.k), lmSal## [.o, .k]
            Set numeric value: .o, "stab" + string$ (.k), lmStab## [.o, .k]
            Set numeric value: .o, "rup" + string$ (.k), lmRup## [.o, .k]
            Set numeric value: .o, "type" + string$ (.k), lmType## [.o, .k]
        endfor
        for .k to 32
            Set numeric value: .o, "env" + string$ (.k), env## [.o, .k]
        endfor
    endfor

    .n = size (settingName$#)
    settings_id = Create Table with column names: .base$ + "_settings", .n + 12 + 6 * nS, "name value"
    for .k to .n
        setNow$ = settingName$# [.k]
        setValue = 'setNow$'
        Set string value: .k, "name", setNow$
        Set numeric value: .k, "value", setValue
    endfor
    for .k to 5
        Set string value: .n + .k, "name", "calMid" + string$ (.k)
        Set numeric value: .n + .k, "value", calMid# [.k]
        Set string value: .n + 5 + .k, "name", "calDev" + string$ (.k)
        Set numeric value: .n + 5 + .k, "value", calDev# [.k]
    endfor
    Set string value: .n + 11, "name", "source"
    Set string value: .n + 11, "value", source_name$
    Set string value: .n + 12, "name", "preset"
    Set string value: .n + 12, "value", presetName$
    .n += 12
    for .k to nS
        Set string value: .n + 1, "name", "secType"
        Set numeric value: .n + 1, "value", secType# [.k]
        Set string value: .n + 2, "name", "secAnchor"
        Set numeric value: .n + 2, "value", secAnchor# [.k]
        Set string value: .n + 3, "name", "secRate"
        Set numeric value: .n + 3, "value", secRate# [.k]
        Set string value: .n + 4, "name", "secScale"
        Set numeric value: .n + 4, "value", secScale# [.k]
        Set string value: .n + 5, "name", "secMain"
        Set numeric value: .n + 5, "value", secMain# [.k]
        Set string value: .n + 6, "name", "secLift"
        Set numeric value: .n + 6, "value", secLift# [.k]
        .n += 6
    endfor

    # The list order of the objects is their order of birth
    selectObject: objSnd# [1]
    for .o from 2 to nPool
        plusObject: objSnd# [.o]
    endfor
    pool_id = if nPool > 1 then do ("Concatenate") else do ("Copy...", "pool") fi
    selectObject: pool_id
    Rename: .base$ + "_pool"
    appendInfoLine: ""
    appendInfoLine: "EDITABLE PLAN: Table ", .base$, "_plan (", nE, " rows)"
    appendInfoLine: "  To edit: start, transformation, object, voice, duration_factor, amplitude, position_start, position_end, repeats."
    appendInfoLine: "  Then select this Table and run the script with Workflow: Render the edited plan."
    appendInfoLine: "  Keep the Tables _grains, _objects and _settings and the Sound _pool in the list; to go on another day, save the five together."
endproc

procedure needObject: .type$, .name$
    nocheck selectObject: .type$ + " " + .name$
    if numberOfSelected (.type$) <> 1
        exitScript: "The plan needs the ", .type$, " """, .name$, """, which is not in the list. The five objects of a plan belong together."
    endif
    .id = selected (.type$)
endproc

procedure loadPlan
    .n = numberOfSelected ("Table")
    if .n <> 1
        exitScript: "To render an edited plan, select its Table (the name contains ""_plan"")."
    endif
    plan_id = selected ("Table")
    .name$ = selected$ ("Table")
    .cut = rindex (.name$, "_plan")
    if .cut = 0
        exitScript: "This Table is not a plan: its name should contain ""_plan""."
    endif
    planBase$ = left$ (.name$, .cut - 1)
    @needObject: "Table", planBase$ + "_grains"
    grains_id = needObject.id
    @needObject: "Table", planBase$ + "_objects"
    objects_id = needObject.id
    @needObject: "Table", planBase$ + "_settings"
    settings_id = needObject.id
    @needObject: "Sound", planBase$ + "_pool"
    pool_id = needObject.id
    warn$ = ""
    warnCount = 0
    keep_tables = 0
    @names
    @listSettings
    @columnNames

    selectObject: settings_id
    for .k to size (settingName$#)
        setNow$ = settingName$# [.k]
        setValue = Get value: .k, "value"
        'setNow$' = setValue
    endfor
    .n = size (settingName$#)
    calMid# = zero# (5)
    calDev# = zero# (5)
    for .k to 5
        calMid# [.k] = Get value: .n + .k, "value"
        calDev# [.k] = Get value: .n + 5 + .k, "value"
    endfor
    source_name$ = Get value: .n + 11, "value"
    presetName$ = Get value: .n + 12, "value"
    .n += 12
    secType# = zero# (nS)
    secAnchor# = zero# (nS)
    secRate# = zero# (nS)
    secScale# = zero# (nS)
    secMain# = zero# (nS)
    secLift# = zero# (nS)
    for .k to nS
        secType# [.k] = Get value: .n + 1, "value"
        secAnchor# [.k] = Get value: .n + 2, "value"
        secRate# [.k] = Get value: .n + 3, "value"
        secScale# [.k] = Get value: .n + 4, "value"
        secMain# [.k] = Get value: .n + 5, "value"
        secLift# [.k] = Get value: .n + 6, "value"
        .n += 6
    endfor
    writeInfoLine: "=== Multi-scale Morphological Composer v0.2.0: edited plan of ", planBase$, " ==="
    dt = 0.01

    @loadObjects
    @prepareLists
    @prepareExtensions
    selectObject: grains_id
    nG = Get number of rows
    if nG > maxG
        exitScript: "The Table ", planBase$, "_grains has too many rows."
    endif
    for .g to nG
        gObj# [.g] = Get value: .g, "object"
        gCen# [.g] = Get value: .g, "centre"
        gDur# [.g] = Get value: .g, "size"
        gOn# [.g] = Get value: .g, "onset"
        gAmp# [.g] = Get value: .g, "level"
        gRev# [.g] = Get value: .g, "reversed"
    endfor
    madeGrains = nG
    @loadEvents
endproc

procedure loadObjects
    maxObj = nPool
    objAt# = zero# (nPool)
    objN# = zero# (nPool)
    objLen# = zero# (nPool)
    objPar# = zero# (nPool)
    objRoot# = zero# (nPool)
    objGen# = zero# (nPool)
    objBorn# = zero# (nPool)
    objBirth# = zero# (nPool)
    objRms# = zero# (nPool)
    objOnset# = zero# (nPool)
    objLocal# = zero# (nPool)
    objSide# = zero# (nPool)
    objFar# = zero# (nPool)
    objWild# = zero# (nPool)
    objArt# = zero# (nPool)
    objSnd# = zero# (nPool)
    poolAt# = zero# (nPool)
    family# = zero# (nPool)
    nearest# = zero# (nPool)
    farthest# = zero# (nPool)
    nLm# = zero# (nPool)
    objD## = zero## (nPool, 5)
    centre## = zero## (nPool, 4)
    level## = zero## (nPool, 4)
    env## = zero## (nPool, 32)
    lmAt## = zero## (nPool, 8)
    lmLev## = zero## (nPool, 8)
    lmSal## = zero## (nPool, 8)
    lmStab## = zero## (nPool, 8)
    lmRup## = zero## (nPool, 8)
    lmType## = zero## (nPool, 8)
    lmFound = 0
    lmFilled = 0
    lmFallback = 0
    .at = 0
    for .o to nPool
        selectObject: objects_id
        objAt# [.o] = Get value: .o, "start"
        objN# [.o] = Get value: .o, "samples"
        objLen# [.o] = objN# [.o] / fs
        objPar# [.o] = Get value: .o, "parent"
        objRoot# [.o] = Get value: .o, "root"
        family# [.o] = Get value: .o, "family"
        objGen# [.o] = Get value: .o, "generation"
        objBorn# [.o] = Get value: .o, "available_from"
        objRms# [.o] = Get value: .o, "rms"
        objOnset# [.o] = Get value: .o, "onset_strength"
        objLocal# [.o] = Get value: .o, "onsets_per_s"
        objSide# [.o] = Get value: .o, "side"
        objFar# [.o] = Get value: .o, "distance"
        nearest# [.o] = Get value: .o, "nearest"
        farthest# [.o] = Get value: .o, "farthest"
        objWild# [.o] = Get value: .o, "instability"
        objArt# [.o] = Get value: .o, "articulation"
        nLm# [.o] = Get value: .o, "landmarks"
        for .k to 5
            objD## [.o, .k] = Get value: .o, "d" + string$ (.k)
        endfor
        for .k to 4
            centre## [.o, .k] = Get value: .o, "point" + string$ (.k)
            level## [.o, .k] = Get value: .o, "level" + string$ (.k)
        endfor
        for .k to 8
            lmAt## [.o, .k] = Get value: .o, "at" + string$ (.k)
            lmLev## [.o, .k] = Get value: .o, "lev" + string$ (.k)
            lmSal## [.o, .k] = Get value: .o, "sal" + string$ (.k)
            lmStab## [.o, .k] = Get value: .o, "stab" + string$ (.k)
            lmRup## [.o, .k] = Get value: .o, "rup" + string$ (.k)
            lmType## [.o, .k] = Get value: .o, "type" + string$ (.k)
        endfor
        for .k to 32
            env## [.o, .k] = Get value: .o, "env" + string$ (.k)
        endfor
        poolAt# [.o] = .at / fs
        selectObject: pool_id
        objSnd# [.o] = Extract part: .at / fs, (.at + objN# [.o]) / fs, "rectangular", 1, "no"
        .at += objN# [.o]
    endfor
    net## = zero## (nPool, nPool)
    for .o to nPool
        for .q to nPool
            .s = 0
            for .k to 5
                .s += ((objD## [.o, .k] - objD## [.q, .k]) / calDev# [.k]) ^ 2
            endfor
            net## [.o, .q] = sqrt (.s) / netTop
        endfor
    endfor
    lead# = zero# (min (3, nObj))
    selectObject: pool_id
    work_id = Copy: "work"
endproc

procedure wrong: .row, .t$
    if wrongCount < 12
        wrong$ = wrong$ + "row " + string$ (.row) + ": " + .t$ + newline$
    endif
    wrongCount += 1
endproc

# A number of the plan; an empty cell gets .default, a word is an error
procedure cellOf: .row, .column$, .default, .lo, .hi
    .t$ = Get value: .row, .column$
    .r = .default
    if .t$ <> "" and .t$ <> "?" and .t$ <> "--undefined--"
        .r = number (.t$)
        if .r = undefined
            @wrong: .row, .column$ + " is not a number (" + .t$ + ")"
            .r = .default
        elsif .r < .lo or .r > .hi
            @wrong: .row, .column$ + " = " + .t$ + " is outside " + string$ (.lo) + " to " + string$ (.hi)
            .r = .default
        endif
    endif
endproc

procedure loadEvents
    wrong$ = ""
    wrongCount = 0
    selectObject: plan_id
    nE = Get number of rows
    if nE = 0
        exitScript: "The plan has no rows."
    elsif nE > maxE
        exitScript: "The plan has more than ", maxE, " rows."
    endif
    .need$# = { "start", "transformation", "object", "voice", "duration_factor", "amplitude", "position_start", "position_end", "repeats", "made_transformation", "made_object", "first_grain", "last_grain", "seed" }
    for .c to size (.need$#)
        .q = Get column index: .need$# [.c]
        if .q = 0
            exitScript: "The plan has no column """, .need$# [.c], """."
        endif
    endfor
    # tables of an older or newer run with the same name do not fit
    .q = Get column index: "plan_key"
    if .q > 0
        for .i to nE
            .k = Get value: .i, "plan_key"
            if .k <> undefined and .k <> planKey
                @wrong: .i, "belongs to another run than the Tables _grains, _objects and _settings in the list"
            endif
        endfor
    endif
    .factor# = zero# (nE)
    .amp# = zero# (nE)
    .times# = zero# (nE)
    .madeO# = zero# (nE)
    .madeK# = zero# (nE)
    .seed# = zero# (nE)
    .shape# = zero# (nE)
    .event# = zero# (nE)
    .link# = zero# (nE)
    evMem# = zero# (maxE)
    for .i to nE
        @cellOf: .i, "event", 0, 0, 1e6
        .event# [.i] = cellOf.r
        @cellOf: .i, "start", undefined, 0, 3600
        evOn# [.i] = cellOf.r
        if cellOf.r = undefined
            if cellOf.t$ = "" or cellOf.t$ = "?" or cellOf.t$ = "--undefined--"
                @wrong: .i, "start is missing"
            endif
            evOn# [.i] = 0
        endif
        .t$ = Get value: .i, "transformation"
        for .k to 7
            if kindName$# [.k] = .t$
                evKind# [.i] = .k
            endif
        endfor
        if evKind# [.i] = 0
            @wrong: .i, "transformation """ + .t$ + """ is not one of statement, inversion, compression, expansion, fragment, return, object"
            evKind# [.i] = 1
        endif
        .t$ = Get value: .i, "made_transformation"
        for .k to 7
            if kindName$# [.k] = .t$
                .madeK# [.i] = .k
            endif
        endfor
        @cellOf: .i, "object", undefined, 1, nPool
        evObj# [.i] = if cellOf.r = undefined then 1 else cellOf.r fi
        if cellOf.r = undefined
            if cellOf.t$ = "" or cellOf.t$ = "?" or cellOf.t$ = "--undefined--"
                @wrong: .i, "object is missing"
            endif
        elsif cellOf.r <> round (cellOf.r)
            @wrong: .i, "object must be a whole number"
            evObj# [.i] = 1
        endif
        @cellOf: .i, "voice", 1, 1, 3
        evVoice# [.i] = round (cellOf.r)
        nV = max (nV, evVoice# [.i])
        @cellOf: .i, "duration_factor", 1, 0.2, 5
        .factor# [.i] = cellOf.r
        @cellOf: .i, "amplitude", 1, 0, 8
        .amp# [.i] = cellOf.r
        @cellOf: .i, "position_start", 0, -1, 1
        evP0# [.i] = cellOf.r
        @cellOf: .i, "position_end", evP0# [.i], -1, 1
        evP1# [.i] = cellOf.r
        @cellOf: .i, "repeats", 1, 1, 16
        .times# [.i] = round (cellOf.r)
        @cellOf: .i, "made_object", 0, 0, nPool
        .madeO# [.i] = cellOf.r
        @cellOf: .i, "first_grain", 0, 0, nG
        evFrom# [.i] = cellOf.r
        @cellOf: .i, "last_grain", 0, 0, nG
        evTo# [.i] = cellOf.r
        @cellOf: .i, "duration", 0, 0, 100
        evLen# [.i] = cellOf.r
        @cellOf: .i, "section", 0, 0, nS
        evSec# [.i] = cellOf.r
        if evSec# [.i] = 0
            evSec# [.i] = min (nS, 1 + floor (evOn# [.i] / secLen))
        endif
        @cellOf: .i, "figure_scale", 0.9, 0.05, 20
        evScale# [.i] = cellOf.r
        @cellOf: .i, "figure_level", 0.8, 0, 10
        evAmp# [.i] = cellOf.r
        @cellOf: .i, "context", 0, -1, 1
        evShape# [.i] = cellOf.r
        @cellOf: .i, "envelope", 0.6, 0, 2
        evU# [.i] = cellOf.r
        @cellOf: .i, "memory", 0, 0, 5
        evMem# [.i] = cellOf.r
        @cellOf: .i, "recall", 0, 0, 1
        evRecall# [.i] = cellOf.r
        @cellOf: .i, "network_choice", 0, 0, 1
        evPicked# [.i] = cellOf.r
        @cellOf: .i, "became_object", 0, 0, nPool
        evChild# [.i] = cellOf.r
        if cellOf.r > 0
            objBirth# [cellOf.r] = .i
        endif
        @cellOf: .i, "linked_to", 0, 0, 1e6
        .link# [.i] = cellOf.r
        @cellOf: .i, "seed", random_seed + 7919 * .i, 0, 1e12
        .seed# [.i] = cellOf.r
        @cellOf: .i, "has_state", 0, 0, 1
        evState# [.i] = cellOf.r
        .c$# = { "shape", "contrast", "converge", "continuity", "recall_wish" }
        for .k to 5
            @cellOf: .i, .c$# [.k], 0, -1, 1
            evCtl## [.i, .k] = cellOf.r
        endfor
        .t$ = Get value: .i, "origin"
        evWay# [.i] = 1
        for .k to 6
            if originName$# [.k] = .t$
                evWay# [.i] = .k
            endif
        endfor
    endfor
    if wrongCount > 0
        for .o to nPool
            removeObject: objSnd# [.o]
        endfor
        removeObject: work_id
        selectObject: plan_id
        exitScript: "The plan was not rendered. ", wrongCount, " problem(s):", newline$, wrong$
    endif
    for .i to nE
        if .link# [.i] > 0
            for .q to nE
                if .event# [.q] = .link# [.i]
                    evMain# [.i] = .q
                endif
            endfor
        endif
    endfor

    # the figures: reused, changed in time or level, or built anew
    planReused = 0
    planChanged = 0
    planRebuilt = 0
    for .i to nE
        .new = evObj# [.i] <> .madeO# [.i] or evKind# [.i] <> .madeK# [.i] or evFrom# [.i] = 0
        if .new
            random_initializeWithSeedUnsafelyButPredictably (.seed# [.i])
            ownState = .seed# [.i] mod 2147483646 + 1
            shapeNow = evShape# [.i]
            @makeFigure: evObj# [.i], evKind# [.i], evScale# [.i], evAmp# [.i]
            evFrom# [.i] = makeFigure.from
            evTo# [.i] = makeFigure.to
            evLen# [.i] = makeFigure.len
            planRebuilt += 1
        endif
        if .factor# [.i] <> 1 or .amp# [.i] <> 1 or .times# [.i] > 1
            # its own copy of the grains
            .a = nG + 1
            .len = 0
            .period = evLen# [.i] * .factor# [.i] + 0.05
            for .r to .times# [.i]
                for .g from evFrom# [.i] to evTo# [.i]
                    if nG < maxG
                        nG += 1
                        gObj# [nG] = gObj# [.g]
                        gCen# [nG] = gCen# [.g]
                        gDur# [nG] = gDur# [.g]
                        if .factor# [.i] <> 1
                            gDur# [nG] = min (objLen# [gObj# [.g]], max (0.004, gDur# [.g] * .factor# [.i]))
                        endif
                        gOn# [nG] = gOn# [.g] * .factor# [.i] + (.r - 1) * .period
                        gAmp# [nG] = gAmp# [.g] * .amp# [.i] * 0.92 ^ (.r - 1)
                        gRev# [nG] = gRev# [.g]
                        .len = max (.len, gOn# [nG] + gDur# [nG])
                    endif
                endfor
            endfor
            evFrom# [.i] = .a
            evTo# [.i] = nG
            evLen# [.i] = .len
            if .new = 0
                planChanged += 1
            endif
        elsif .new = 0
            planReused += 1
        endif
    endfor
    random_initializeSafelyAndUnpredictably ()

    .key# = zero# (nE)
    for .i to nE
        .key# [.i] = round (evOn# [.i] * 1e6) * 10000 + .i
    endfor
    .key# = sort# (.key#)
    order# = zero# (nE)
    for .n to nE
        order# [.n] = .key# [.n] - 10000 * floor (.key# [.n] / 10000)
    endfor
    memCount# = zero# (5)
    memFamily = 0
    for .i to nE
        if evMem# [.i] > 0
            memCount# [evMem# [.i]] = memCount# [evMem# [.i]] + 1
        endif
        nRecall += evRecall# [.i]
        nPicked += evPicked# [.i]
    endfor
    appendInfoLine: "Figures: ", nE, " in the plan; ", planReused, " as they were made, ", planChanged, " with other duration, level or repeats, ", planRebuilt, " built anew"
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
    memPos# = zero# (maxObj)
    memN# = zero# (maxObj)
    memAt# = zero# (maxObj)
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
            if objGen# [.o] > 0 and kinship > 0 and extended
                # a descendant keeps part of the place of its parent; every
                # second child stands on the opposite side
                .par = objPar# [.o]
                if memN# [.par] > 0
                    .kin = kinship * if strat = 4 then min (1, .ind / 0.3) else 1 fi
                    .sign = if (.o - nObj) mod 2 = 1 then 1 else -1 fi
                    .p = (1 - .kin) * .p + .kin * .sign * memPos# [.par]
                    nKin += 1
                endif
            endif
            if evRecall# [.i] and kinship > 0 and memN# [.o] > 0
                # the ancestor comes back to where it was
                .p = (1 - kinship) * .p + kinship * memPos# [.o]
                nKin += 1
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
    .s# = evScale#
    .m# = evAmp#
    .h# = evShape#
    for .i to nE
        evScale# [.i] = .s# [.a# [.i]]
        evAmp# [.i] = .m# [.a# [.i]]
        evShape# [.i] = .h# [.a# [.i]]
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
    .all = objN# [gObj# [.g]]
    .n = min (.all, max (4, round (gDur# [.g] * fs)))
    .a = round (gCen# [.g] * fs - .n / 2)
    .a = min (.all - .n, max (0, .a))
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
    if workflow = 3
        .name$ = planBase$ + "_edited"
    endif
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
    objCount# = zero# (maxObj)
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
            .len# [.n2] = evLen# [.i] / if evKind# [.i] = 7 then objLen# [evObj# [.i]] else figFac# [evKind# [.i]] * secScale# [evSec# [.i]] fi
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
    if workflow = 3
        neutral.r = 0
    endif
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
    if extended
        @reportExtensions
    endif
    if warnCount > 0
        appendInfoLine: ""
        appendInfoLine: "WARNINGS (", warnCount, ")"
        appendInfo: warn$
    endif
    appendInfoLine: ""
    appendInfoLine: "Created: ", result_name$, " (", fixed$ (total, 2), " s)", if output = 3 then " and its mono reference" else if output = 4 then " and " + string$ (nV) + " voices" else "" fi fi
    @clock: 1
    line$ = "Time without the figure: " + fixed$ (sum (clockSum#), 2) + " s ("
    if workflow < 3
        line$ = line$ + "analysis " + fixed$ (clockSum# [2], 2) + ", landmarks " + fixed$ (clockSum# [3], 2) + ", composing " + fixed$ (clockSum# [4], 2) + ", derived objects " + fixed$ (clockSum# [5], 2) + ", "
    endif
    appendInfoLine: line$, "rendering ", fixed$ (clockSum# [6], 2), ")"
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
    if strat = 2 or strat = 4 or syntax > 0 or netMode > 1 or downR > 0
        .r = 0
    endif
endproc

# What the extensions did, in counts of realized events
procedure reportExtensions
    appendInfoLine: ""
    appendInfoLine: "EXTENSIONS"
    if needLm
        appendInfoLine: "  Landmarks: ", lmName$# [lmMode], if lmMode > 1 and workflow < 3 then "; " + string$ (lmFound) + " detected, " + string$ (lmFilled) + " filled in, " + string$ (lmFallback) + " objects with the quartile points as a fallback" else "" fi
        appendInfoLine: "    object: place in ms and kind (E energy, S spectrum, T transition, M minimum, + filled in), salience in %"
        for .o to nPool
            line$ = "   "
            @cell: .o, 0, 3
            line$ = line$ + ": "
            for .q to nLm# [.o]
                line$ = line$ + "  " + string$ (round (1000 * lmAt## [.o, .q])) + mid$ ("+ESTM", 1 + lmType## [.o, .q], 1) + " " + string$ (round (100 * lmSal## [.o, .q]))
            endfor
            appendInfoLine: line$
        endfor
    endif
    if syntax > 0 and workflow < 3
        appendInfoLine: "  Adaptive syntax ", fixed$ (syntax, 2), " (", syntaxName$# [syntaxWay], "): ", nSyntax, " figures changed; gaps redistributed ", nRedist, ", events left out ", nOmit, ", ruptures ", nRupture, ", stable events held ", nHeld, ", developed from an earlier grain ", nDevelop, ", salient events repeated ", nMicroRep
    endif
    .used = 0
    .deep = 0
    for .o from nObj + 1 to nPool
        .used += objCount# [.o]
        .deep = max (.deep, objGen# [.o])
    endfor
    if netMode > 1
        appendInfoLine: "  Object network: ", netName$# [netMode], if workflow < 3 then "; figures tried " + string$ (nTried) + ", promoted " + string$ (nPromoted) + ", generation reached " + string$ (.deep) + " of " + string$ (maxDepth) else "" fi
        if workflow < 3
            line$ = "    rejected:"
            for .k to 5
                line$ = line$ + "  " + whyName$# [.k] + " " + string$ (rejected# [.k])
            endfor
            appendInfoLine: line$
        endif
        appendInfoLine: "    chosen from the network ", nPicked, ", ancestral returns ", nRecall, ", figures made of derived objects ", .used, " of ", nE, ", sections led by a derived object ", nLed, ", places taken from the parent ", nKin
        if nPool > nObj
            appendInfoLine: "    object  parent  root  gen  family  made at(s)  dur(ms)  centroid(Hz)  centre of time  to parent  to root  landmarks  used"
            for .o from nObj + 1 to nPool
                line$ = ""
                @cell: .o, 0, 10
                @cell: objPar# [.o], 0, 8
                @cell: objRoot# [.o], 0, 6
                @cell: objGen# [.o], 0, 5
                @pad: mid$ ("ABC", family# [.o], 1), 8
                line$ = line$ + pad.r$
                @cell: objBorn# [.o], 2, 12
                @cell: 1000 * objLen# [.o], 0, 9
                @cell: exp (objD## [.o, 2]) - 1, 0, 14
                @cell: objD## [.o, 4], 2, 16
                @cell: net## [.o, objPar# [.o]], 2, 11
                @cell: net## [.o, objRoot# [.o]], 2, 9
                @cell: nLm# [.o], 0, 11
                @cell: objCount# [.o], 0, 6
                appendInfoLine: line$
            endfor
            appendInfoLine: "    distances: 1 = the largest distance between two objects of the recording"
        endif
    endif
    if crossMode > 1 and reciprocal > 0 and workflow < 3
        appendInfoLine: "  Cross-scale: ", crossName$# [crossMode], ", strength ", fixed$ (reciprocal, 2)
        if upR > 0
            appendInfoLine: "    bottom-up: ", nPush, " distances between figures set by the object before, ", nBreath, " breaths after a transition"
        endif
        if downR > 0
            appendInfoLine: "    top-down: ", nCtxShape, " figures shaped (", nCtxOmit, " grains left out, ", nCtxAdd, " added), ", nCtxKind, " fragments made whole, ", nCtxContrast, " contrasts, ", nCtxConverge, " convergences"
            line$ = "    state of the piece, mean (lowest to highest):"
            for .k to 5
                .m = 0
                .lo = 9
                .hi = -9
                .n = 0
                for .i to nE
                    if evState# [.i]
                        .n += 1
                        .m += evCtl## [.i, .k]
                        .lo = min (.lo, evCtl## [.i, .k])
                        .hi = max (.hi, evCtl## [.i, .k])
                    endif
                endfor
                if .n > 0
                    line$ = line$ + "  " + ctlName$# [.k]
                    @cell: .m / .n, 2, 6
                    line$ = line$ + " ("
                    @cell: .lo, 2, 0
                    line$ = line$ + " to "
                    @cell: .hi, 2, 0
                    line$ = line$ + ")"
                endif
            endfor
            appendInfoLine: line$
        endif
    endif
    if workflow < 3
        # enabled, but nothing came of it
        if syntax > 0 and nSyntax = 0
            @addWarning: "Adaptive syntax is on but changed no figure"
        endif
        if netMode > 1
            if nPromoted = 0
                @addWarning: "The evolving network is on, but no figure became an object (see the reasons under Object network)"
            elsif .used = 0
                @addWarning: "Figures became objects, but no figure was made of them"
            endif
            if recallP > 0 and nRecall = 0
                @addWarning: "Ancestral recall is on but no ancestor returned"
            endif
            if ownFamily and nPromoted > 0 and nPicked = 0
                @addWarning: "No voice used its own descendants"
            endif
            if kinship > 0 and strat = 1
                @addWarning: "Spatial kinship has no effect with Fixed placement"
            endif
        endif
        if downR > 0 and nCtxShape + nCtxKind + nCtxContrast + nCtxConverge = 0
            @addWarning: "Top-down influence is on but changed no figure: the state of the piece stayed even"
        endif
        if upR > 0 and nPush = 0
            @addWarning: "Bottom-up influence is on but set no distance between figures (Continuous model, or a second voice, only)"
        endif
        if needLm and lmMode > 1 and lmFound = 0
            @addWarning: "No landmark stood out in this material: all of them were filled in"
        endif
    endif
endproc

procedure makeTables
    .t = Create Table with column names: source_name$ + "_object_list", nPool, "object start duration rms_dB centroid_Hz flux_dB temporal_centroid variability onset_strength onsets_per_s family used parent root generation landmarks"
    for .o to nPool
        Set numeric value: .o, "object", .o
        Set numeric value: .o, "start", objAt# [.o] + source_t0
        Set numeric value: .o, "duration", objLen# [.o]
        Set numeric value: .o, "rms_dB", 20 / ln (10) * objD## [.o, 1]
        Set numeric value: .o, "centroid_Hz", exp (objD## [.o, 2]) - 1
        Set numeric value: .o, "flux_dB", 20 / ln (10) * objD## [.o, 3]
        Set numeric value: .o, "temporal_centroid", objD## [.o, 4]
        Set numeric value: .o, "variability", objD## [.o, 5]
        Set numeric value: .o, "onset_strength", objOnset# [.o]
        Set numeric value: .o, "onsets_per_s", objLocal# [.o]
        Set numeric value: .o, "family", family# [.o]
        Set numeric value: .o, "used", objCount# [.o]
        Set numeric value: .o, "parent", objPar# [.o]
        Set numeric value: .o, "root", objRoot# [.o]
        Set numeric value: .o, "generation", objGen# [.o]
        Set numeric value: .o, "landmarks", nLm# [.o]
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
    for .o to nPool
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
    if .o > nObj
        .o = objRoot# [.o]
    endif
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

# Panels for the extensions, under the result. .y = top of the first caption;
# afterwards .y = the place for the summary.
procedure drawExtensions: .y
    .l = 0.6
    .r = 7.7
    if needLm
        @caption: .l, .r, .y + 0.2, "##Landmarks##   envelope of every object; height = salience; blue energy, red spectrum, violet transition, green minimum, grey filled in"
        .a = .y + 0.2
        .b = .a + 0.75
        @area: .l, .r, .a, .b, 0, nPool, 0, 1.25
        @background: 0, nPool, 0, 1.25
        for .o to nPool
            @objColour: .o, 0.30
            for .k to 32
                Paint rectangle: objColour.c$, .o - 0.96 + (.k - 1) / 32 * 0.92, .o - 0.96 + .k / 32 * 0.92, 0, env## [.o, .k]
            endfor
        endfor
        .c$# = { "{0.55, 0.55, 0.55}", "{0.10, 0.30, 0.75}", "{0.80, 0.15, 0.10}", "{0.55, 0.20, 0.65}", "{0.10, 0.55, 0.25}" }
        Line width: 1.5
        for .o to nPool
            for .q to nLm# [.o]
                Colour: .c$# [1 + lmType## [.o, .q]]
                .x = .o - 0.96 + lmAt## [.o, .q] / objLen# [.o] * 0.92
                Draw line: .x, 0, .x, max (0.05, lmSal## [.o, .q])
            endfor
        endfor
        Line width: 1
        Colour: "Black"
        for .o to nPool
            Text: .o - 0.94, "left", 1.13, "half", string$ (.o) + if .o > nObj then " of " + string$ (objPar# [.o]) else "" fi
        endfor
        @frame: .l, .r, .a, .b
        .y = .b + 0.12
    endif
    if nPool > nObj
        .deep = 0
        for .o to nPool
            .deep = max (.deep, objGen# [.o])
        endfor
        @caption: .l, .r, .y + 0.2, "##Genealogy##   circle = a figure becomes an object, line = its parent, dash = a figure made of a derived object, arrow = return to an ancestor"
        .a = .y + 0.2
        .b = .a + 0.45 + 0.30 * .deep
        @area: .l, .r, .a, .b, 0, total, .deep + 0.6, -0.4
        @background: 0, total, .deep + 0.6, -0.4
        @borders: -0.4, .deep + 0.6
        Line width: 1.5
        for .i to nE
            .o = evObj# [.i]
            if .o > nObj
                @objColour: .o, 0.8
                Colour: objColour.c$
                .yy = objGen# [.o] - 0.24 + 0.48 * ((.o - nObj) mod 5) / 4
                Draw line: evOn# [.i], .yy, min (total, evOn# [.i] + evLen# [.i]), .yy
            endif
        endfor
        for .o from nObj + 1 to nPool
            @objColour: .o, 1
            Colour: objColour.c$
            .yy = objGen# [.o] - 0.24 + 0.48 * ((.o - nObj) mod 5) / 4
            .p = objPar# [.o]
            .x = min (total, objBorn# [.o])
            if .p > nObj
                Draw line: min (total, objBorn# [.p]), objGen# [.p] - 0.24 + 0.48 * ((.p - nObj) mod 5) / 4, .x, .yy
            else
                Draw line: .x, 0, .x, .yy
            endif
        endfor
        Line width: 1
        for .o from nObj + 1 to nPool
            @objColour: .o, 0.55
            Paint circle (mm): objColour.c$, min (total, objBorn# [.o]), objGen# [.o] - 0.24 + 0.48 * ((.o - nObj) mod 5) / 4, 1.3
        endfor
        Colour: "Black"
        for .o from nObj + 1 to nPool
            Text special: min (total, objBorn# [.o]), "centre", objGen# [.o] - 0.24 + 0.48 * ((.o - nObj) mod 5) / 4, "half", "Times", 6, "0", string$ (.o)
        endfor
        for .i to nE
            if evRecall# [.i]
                .g = objGen# [evObj# [.i]]
                @objColour: evObj# [.i], 1
                Paint rectangle: objColour.c$, evOn# [.i], evOn# [.i] + total / 300, .g - 0.36, .g - 0.10
                Draw line: evOn# [.i] - total / 250, .g - 0.12, evOn# [.i] + total / 600, .g + 0.05
                Draw line: evOn# [.i] + total / 140, .g - 0.12, evOn# [.i] + total / 600, .g + 0.05
            endif
        endfor
        @area: .l, .r, .a, .b, 0, total, .deep + 0.6, -0.4
        Colour: "Black"
        for .g from 0 to .deep
            One mark left: .g, "yes", "yes", "no", ""
        endfor
        Text left: "yes", "Generation"
        @frame: .l, .r, .a, .b
        .y = .b + 0.12
    endif
    if downR > 0
        @caption: .l, 5.0, .y + 0.2, "##State of the piece##   what each figure read before it was made"
        .a = .y + 0.2
        .b = .a + 0.80
        # colours of the five controls
        .c$# = { "{0.10, 0.10, 0.10}", "{0.85, 0.35, 0.10}", "{0.15, 0.40, 0.80}", "{0.15, 0.60, 0.30}", "{0.65, 0.25, 0.65}" }
        @area: 4.1, .r, .y, .y + 0.2, 0, 5, 0, 1
        for .k to 5
            Paint rectangle: .c$# [.k], .k - 1 + 0.12, .k - 1 + 0.28, 0.38, 0.55
            Colour: "Black"
            Text: .k - 1 + 0.33, "left", 0.45, "half", ctlName$# [.k]
        endfor
        @area: .l, .r, .a, .b, 0, total, -1.1, 1.1
        @background: 0, total, -1.1, 1.1
        @borders: -1.1, 1.1
        Colour: "{0.70, 0.70, 0.70}"
        Draw line: 0, 0, total, 0
        for .k to 5
            Colour: .c$# [.k]
            .was = 0
            for .n to nE
                .i = order# [.n]
                if evState# [.i] and evVoice# [.i] = 1
                    if .was > 0
                        Draw line: evOn# [.was], evCtl## [.was, .k], evOn# [.i], evCtl## [.i, .k]
                    endif
                    .was = .i
                endif
            endfor
        endfor
        Colour: "Black"
        @area: .l, .r, .a, .b, 0, total, -1.1, 1.1
        One mark left: 1, "yes", "yes", "no", ""
        One mark left: 0, "yes", "yes", "no", ""
        One mark left: -1, "yes", "yes", "no", ""
        @frame: .l, .r, .a, .b
        .y = .b + 0.12
    endif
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
    .shown = nObj
    .from# = objAt#
    if workflow = 3
        # the recording is not needed any more: the stored objects instead
        .shown = nPool
        .from# = poolAt#
        selectObject: work_id
        source_dur = Get total duration
    endif
    @caption: .l, .r, 0.88, if workflow = 3 then "##Object pool##   the stored sound objects of the plan" else "##Source##   the sound objects; number and colour from dark to bright" fi
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    @background: 0, source_dur, -1, 1
    for .o to .shown
        @objColour: .o, 0.45
        Paint rectangle: objColour.c$, .from# [.o], .from# [.o] + objLen# [.o], -1, 1
    endfor
    selectObject: work_id
    .m = Get absolute extremum: 0, 0, "None"
    .m = 1.3 * .m
    Colour: "{0.35, 0.35, 0.40}"
    Draw: 0, 0, -.m, .m, "no", "Curve"
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    Colour: "Black"
    for .o to .shown
        Text: .from# [.o] + objLen# [.o] / 2, "centre", 0.80, "half", string$ (.o)
    endfor
    @area: .l, .r, 0.88, 1.48, 0, source_dur, -1, 1
    @tick: source_dur, 9
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @frame: .l, .r, 0.88, 1.48

    # ---- 2. objects ----
    .x2 = 2.75
    .top = 0
    for .o to nPool
        .top = max (.top, (exp (objD## [.o, 2]) - 1) / 1000)
    endfor
    .top = 1.25 * .top
    @caption: .l, .x2, 2.08, "##Objects##   size = flux, letter = family"
    @area: .l, .x2, 2.08, 3.18, 0, 1, 0, .top
    @background: 0, 1, 0, .top
    for .o to nPool
        @objColour: .o, 0.6
        Paint circle (mm): objColour.c$, objD## [.o, 4], (exp (objD## [.o, 2]) - 1) / 1000, 1.2 + 1.2 * objFar# [.o]
    endfor
    for .o from nObj + 1 to nPool
        # descent
        @objColour: .o, 0.8
        Colour: objColour.c$
        Draw line: objD## [objPar# [.o], 4], (exp (objD## [objPar# [.o], 2]) - 1) / 1000, objD## [.o, 4], (exp (objD## [.o, 2]) - 1) / 1000
    endfor
    Colour: "Black"
    for .o to nPool
        Text: objD## [.o, 4], "centre", (exp (objD## [.o, 2]) - 1) / 1000, "half", string$ (.o) + if .o <= nObj then mid$ ("ABC", family# [.o], 1) else "" fi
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
    @caption: .l, .r, 3.88, "##Score##   every grain: colour and height = object, thickness = level; one band for each voice" + if nPool > nObj then "; black core = derived object" else "" fi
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
            .y = (evVoice# [.i] - 1) * (nObj + 1) + nObj + 1 - objRoot# [gObj# [.g]]
            .y = if .y <= (evVoice# [.i] - 1) * (nObj + 1) then .y + 1 else .y fi
            .h = 0.12 + 0.36 * sqrt (grainRms# [.g] / .loud)
            @objColour: gObj# [.g], 1
            Paint rectangle: objColour.c$, grainAt# [.g], max (grainAt# [.g] + gDur# [.g], grainAt# [.g] + total / 1500), .y - .h, .y + .h
            if gObj# [.g] > nObj
                # the audio of a derived object, in the row of its root
                Paint rectangle: "Black", grainAt# [.g], max (grainAt# [.g] + gDur# [.g], grainAt# [.g] + total / 1500), .y - 0.07, .y + 0.07
            endif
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

    # ---- 7. extensions ----
    .y = 8.35
    if extended
        @drawExtensions: 8.20
        .y = drawExtensions.y + 0.03
    endif

    # ---- 8. summary ----
    @area: .l, .r, .y, .y + 0.70, 0, 1, 0, 1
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
    @frame: .l, .r, .y, .y + 0.70
    Font size: 10
    Select outer viewport: 0, 8, 0, .y + 0.85
endproc
