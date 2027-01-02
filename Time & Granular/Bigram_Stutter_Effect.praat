# ============================================================
# Praat AudioTools - Bigram_Stutter_Effect.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 2.0.1 (2027) - repetition, persistence, memory and form
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Composition with the relation between repetition and progression. The
#   Sound is divided into source units. Every voice has a progression cursor
#   and, after every event, chooses one operation:
#       advance  present the next unit
#       repeat   stay with the present unit
#       recall   present a unit that was heard before; the cursor waits
#       resume   continue the progression that the recall interrupted
#       return   present the whole unit again after its parts
#   Playback speed never changes. There is no filter, stretch, pitch shift,
#   delay line or reverberation.
#
# The conventional effect is a special case: constant probability p, two
# voices, each on one output channel. It is a restricted first-order Markov
# chain: from unit i, stay with probability p, go to i + 1 with 1 - p, and
#       E(presentations of a unit) = 1 / (1 - p).
# No transition matrix is learned from the source. With fatigue, attraction
# or recall the decision also depends on the history of the run or of the
# piece; then it is no longer a first-order chain over the units.
#
# The probability of one more repetition, after k repetitions or seconds x:
#   local     p0 = (1 - c) base + c (pmin + (pmax - pmin) m)
#             m = descriptor of the unit, 0 to 1;  c = morphological coupling
#   fatigue   p = p0 exp(-F x)
#   attraction  a = 1 - exp(-A x),  p = p0 + (0.97 - p0) a; when a reaches
#             the saturation threshold, release with Release_probability
#   exhaustion  as attraction, then p exp(-F (x - x at saturation))
#   After a release p is lowered for some units (x 0, 1/2, 3/4, 7/8 ...).
#   "Measured in seconds": x is the time since the first repetition could
#   begin, and p is the probability of staying another 0.25 s. An event of
#   h seconds then repeats with p ^ (h / 0.25), so that persistence does not
#   depend on the length of the units.
#
# Recall is tried only when a unit is left. P = memory strength x recall
# probability x form. Candidates were heard before, lie between the two age
# limits, and are weighted by exp(5 score) exp(-age / memory duration).
#
# Order of the decisions (the first that applies wins):
#   release, to keep room for the rest of the source - waiting for a
#   reunion - minimum persistence - maximum repetitions - recalled run
#   length - voice relationship - freeze or release - probability
#
# Progression and duration:
#   Complete source, emergent duration   every voice goes once through the
#       source; repetitions and recalls are added to it in time. With a
#       constant p and no other mechanism: about T(source) / (1 - p).
#   Fixed duration   the target; the source repeats cyclically, or is not
#       reached to its end. This is one policy: cyclic progression and a
#       fixed duration were the same engine in v2.0 already.
#   Complete source within the target   repetition is given up in time. If
#       the source alone is longer than the target, the target is exceeded.
#   Terminal persistence   the last unit repeats until the target.
# The safety limit is not a musical parameter. It is the larger of
# Maximum_duration_s and Maximum_times_the_source, and at most what fits
# into memory. Before it is reached, no more repetitions are added, so that
# the rest of the source is heard.
#
# Changelog v2.0.1 (2027): complete source, emergent duration
#   CHANGED DEFAULTS
#   - The 21 compositional presets, and all modes except Conventional
#     Bigram, now present the complete source in every voice; the duration
#     follows from the repetitions. "Fixed duration" in the main form gives
#     the results of v2.0. The stutter presets are unchanged.
#   NEW
#   - Progression_and_duration in the main form (was in a dialog).
#     Calls with runScript need the new argument.
#   - Source_coverage: free, collective (the voices share the source), or
#     complete in every voice.
#   - Completed voices stay silent, or persist until the last is complete.
#   - Safety limit that grows with the source; at the limit: extend, or stop
#     and report. Report, table and figure of the source coverage, measured
#     from the rendered intervals.
#   CORRECTED, where coverage is asked
#   - A source longer than Maximum_duration_s was cut without a warning.
#   - The remainder after the last window was left out.
#   - Overlaps above half an event removed part of every event. They are now
#     limited to half the shorter event, and the report counts them.
#   - Material before the first and after the last mark of a TextGrid or
#     PointProcess was left out (Cover_outside_the_grid).
#   - A canon voice without an entry, and voices that depend on a voice that
#     has already ended.
#   Regression: with a fixed duration 27 presets, and the 6 stutter presets
#   in all 8 voice relationships, give the samples and events of v2.0;
#   Temporal Reunion (complete already in v2.0) in its default.
#
# Changelog v2.0 (2027): new compositional architecture
#   CORRECTED
#   - Hop: the requested overlap is limited so that every hop has at least
#     one sample. v1.4.1 gave a short output or stopped with an error when
#     the overlap came close to the window.
#   - Overlap above half a window: the hop stays as requested, but the fades
#     are shortened to fit. v1.4.1 had a jump of gain inside every event.
#   - Units, onsets and durations are integer samples, without drift.
#   - Windows that are not a whole number of samples no longer lengthen the
#     piece (25 ms at 44.1 kHz: about half a sample per event in v1.4.1).
#   - The last event is no longer missing when it begins less than one
#     overlap before the end (Glitch Hop at 8 s).
#   - Regression: the 7 old presets in the 6 stereo modes, with the same
#     random decisions, give the samples of v1.4.1 (48 kHz, Praat 6.4.06),
#     apart from the corrections above.
#   - Sources with more than two channels are accepted.
#   NEW
#   - One engine: event plan first, then one rendering pass. All voices are
#     planned together in output time, so that they can react to each other.
#   - Segmentation: windows, metrical grid, onsets, gestures, TextGrid or
#     PointProcess; a policy for the remainder of the source.
#   - Local repetition probability from the morphology of the unit.
#   - Fatigue, attraction, saturation, release, exhaustion, freeze.
#   - Groups, units and parts of units; a scale that changes in time.
#   - Eight structural variations of the repeated interval.
#   - Memory with recall and resume; seven ways to select a memory.
#   - 1-8 voices, eight relationships, reunions at landmarks.
#   - Spatial identity and spatial recall; stereo or ring of 4 or 8.
#   - Random seed, tables, measured relations, new figure.
#   CHANGED
#   - The form. Window, overlap and stereo mode are in the advanced
#     dialogs. Calls with runScript need the new arguments.
#   - The six stereo modes are values of Voice_relationship.
#
# Changelog v1.4.1:
#   Visualization-only suite alignment:
#   - Replaced the legacy decision bars + spectrogram report with the
#     standardized Source -> Bigram transition map -> Output -> Summary view.
#   - The transition map now directly shows first-order Markov behavior:
#     diagonal motion = advance, horizontal motion = self-loop/stutter,
#     with separate L/R lanes so stereo modes remain legible.
#   - Added shared waveform scaling, suite panel styling, safe display names,
#     and compact summary reporting. DSP and timing are unchanged.
#
# Changelog v1.4:
#   DSP / timing / correctness:
#   - FIXED target-duration planning for high overlap. Chain length is now
#     derived from the actual concatenate hop (window-overlap), so output
#     always reaches the requested target before final trimming.
#   - Overlap must be strictly smaller than the window; zero overlap is now
#     allowed and uses plain Concatenate.
#   - Removed manual per-segment Fade in/out. Praat's Concatenate with
#     overlap already performs its own raised-cosine crossfade; v1.3 was
#     therefore windowing every join twice and unnecessarily dulling/pumping
#     the result.
#   - FIXED non-zero Sound time domains: extraction uses absolute source time.
#   - Output steps are extracted directly in chain order, avoiding creation
#     of a full source-segment pool when only a shorter target is requested.
#   - Ping-Pong now truly alternates stutter events L/R while preserving the
#     requested global stutter-event probability.
#   - Offset decision visualization now reflects the actual delayed R chain.
#   - Added mono/stereo validation, sample-rate guards, output complexity
#     guard, safe normalization for silent output, and Nyquist-safe viz.
#   - Final output is renamed after trimming so the requested name is stable.
#
# Changelog v1.3:
#   - Batched the L/R output build: was incremental Concatenate-with-
#     overlap on a growing result (O(n^2)); now copies each chain step
#     and concatenates once per channel (O(n)). Audio-equivalent.
#   - Viz: subtitle was drawn at y=-1.2 (below the title band, over the
#     original waveform); moved into the title band.
#
# BUGFIX v1.2:
#   - Fixed "No sound selected" error at line 665
#   - Ensured stereoResult is properly selected after trimming
# ============================================================

form Bigram Stutter Effect v2.0.1
    comment "auto", -1 and 0 voices = the value of the preset or mode
    optionmenu Preset: 1
        option Custom
        option Subtle Stutter (light glitchy effect)
        option Medium Stutter (noticeable repeats)
        option Heavy Stutter (intense stutter)
        option Glitch Hop (rhythmic, musical)
        option Broken Record (very short, frequent stutters)
        option Tape Malfunction (longer segments, rare stutters)
        option Morphological Stutter
        option Persistent Gestures
        option Repetition Fatigue
        option Obsession and Release
        option Compositional Attention
        option Fragmented Memory
        option Restored Gestures
        option Hierarchical Recurrence
        option Remembered Gestures
        option Repetition with Variation
        option Polyphonic Memory
        option Repetition Dialogue
        option Temporal Reunion
        option Spatial Obsession
        option Spatial Recall
        option Migrating Repetition
        option Spatial Memory Counterpoint
        option Suspension and Release
        option From Gesture to Fragment
        option From Fragment to Gesture
        option Departure and Return
    optionmenu Mode: 1
        option auto
        option Conventional Bigram
        option Morphological Repetition
        option Repetition Dynamics
        option Hierarchical Repetition
        option Repetition with Variation
        option Selective Recurrence
        option Compositional Memory
        option Repetition Counterpoint
        option Spatial Memory
        option Formal Evolution
    integer Number_of_voices_(0_=_auto) 0
    optionmenu Progression_and_duration: 1
        option auto
        option Complete source, emergent duration
        option Fixed duration (source repeats cyclically)
        option Complete source within the target duration
        option Terminal persistence after the source
    positive Target_duration_s_(not_if_emergent) 8.0
    real Repetition_probability_(0-1) -1
    real Morphological_coupling_(0-1) -1
    optionmenu Repetition_dynamics: 1
        option auto
        option Constant
        option Fatigue
        option Attraction and release
        option Attraction, then exhaustion
        option Freeze (held for a fixed time)
    real Memory_strength_(0-1) -1
    real Variation_strength_(0-1) -1
    optionmenu Formal_trajectory: 1
        option auto
        option Stationary
        option Increasing persistence
        option Progressive release
        option Obsession and release
        option Fragmentation
        option Restoration
        option Memory expansion
        option Memory contraction
        option Voices converge
        option Voices diverge
        option Departure and return
        option Spatial gathering
        option Spatial dispersal
        option Episodic development
    optionmenu Spatial_mode: 1
        option auto
        option One channel per voice
        option Neutral (source channels)
        option Fixed voice positions
        option Identity positions
        option Repetition migration
        option Repetition orbit
        option Spatial expansion
        option Spatial accumulation
        option Spatial release
        option Progression as movement
    real Spatial_extent_(0-1) -1
    optionmenu Advanced_settings: 1
        option Use current preset settings
        option Segmentation & Morphology
        option Repetition Dynamics & Hierarchy
        option Memory & Structural Variation
        option Voices, Progression & Form
        option Spatial Organization
        option Output Settings
        option All Advanced Settings
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ============================================================
# LIMITS
# ============================================================
maxVoices = 8
maxUnits = 10000
maxPerVoice = 20000
maxFrames = 40000
maxCells = 4e8

# ============================================================
# MAIN
# ============================================================
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object (a TextGrid or PointProcess may be selected with it)."
endif
origSound = selected("Sound")
origName$ = selected$("Sound")
gridObject = 0
gridType$ = ""
if numberOfSelected("TextGrid") = 1
    gridObject = selected("TextGrid")
    gridType$ = "TextGrid"
elsif numberOfSelected("PointProcess") = 1
    gridObject = selected("PointProcess")
    gridType$ = "PointProcess"
endif

nNotes = 0
@names
@standards
@applyMode
@applyPreset
@overrides
if advanced_settings > 1
    @dialogs
endif
@checkSettings
timer = stopwatch
@buildSource
@analyse
@segmentSource
@describeUnits
timeAnalysis = stopwatch
@planVoices
@planJoins
@measure
timePlan = stopwatch
nResult = 0
if cOutput < 4
    @render
endif
timeRender = stopwatch
nTables = 0
if keep_tables
    @makeTables
endif
@report
if draw_visualization
    @drawComposition
endif
removeObject: src
if nResult > 0
    selectObject: result[1]
    if play_result
        Play
    endif
    for i from 2 to nResult
        plusObject: result[i]
    endfor
else
    selectObject: origSound
endif
random_initializeSafelyAndUnpredictably()

# ============================================================
# NAMES AND DEFAULTS
# ============================================================
procedure names
    presetName$[1] = "Custom"
    presetName$[2] = "Subtle Stutter"
    presetName$[3] = "Medium Stutter"
    presetName$[4] = "Heavy Stutter"
    presetName$[5] = "Glitch Hop"
    presetName$[6] = "Broken Record"
    presetName$[7] = "Tape Malfunction"
    presetName$[8] = "Morphological Stutter"
    presetName$[9] = "Persistent Gestures"
    presetName$[10] = "Repetition Fatigue"
    presetName$[11] = "Obsession and Release"
    presetName$[12] = "Compositional Attention"
    presetName$[13] = "Fragmented Memory"
    presetName$[14] = "Restored Gestures"
    presetName$[15] = "Hierarchical Recurrence"
    presetName$[16] = "Remembered Gestures"
    presetName$[17] = "Repetition with Variation"
    presetName$[18] = "Polyphonic Memory"
    presetName$[19] = "Repetition Dialogue"
    presetName$[20] = "Temporal Reunion"
    presetName$[21] = "Spatial Obsession"
    presetName$[22] = "Spatial Recall"
    presetName$[23] = "Migrating Repetition"
    presetName$[24] = "Spatial Memory Counterpoint"
    presetName$[25] = "Suspension and Release"
    presetName$[26] = "From Gesture to Fragment"
    presetName$[27] = "From Fragment to Gesture"
    presetName$[28] = "Departure and Return"
    modeName$[1] = "Conventional Bigram"
    modeName$[2] = "Morphological Repetition"
    modeName$[3] = "Repetition Dynamics"
    modeName$[4] = "Hierarchical Repetition"
    modeName$[5] = "Repetition with Variation"
    modeName$[6] = "Selective Recurrence"
    modeName$[7] = "Compositional Memory"
    modeName$[8] = "Repetition Counterpoint"
    modeName$[9] = "Spatial Memory"
    modeName$[10] = "Formal Evolution"
    dynName$[1] = "Constant"
    dynName$[2] = "Fatigue"
    dynName$[3] = "Attraction and release"
    dynName$[4] = "Attraction, then exhaustion"
    dynName$[5] = "Freeze"
    trajName$[1] = "Stationary"
    trajName$[2] = "Increasing persistence"
    trajName$[3] = "Progressive release"
    trajName$[4] = "Obsession and release"
    trajName$[5] = "Fragmentation"
    trajName$[6] = "Restoration"
    trajName$[7] = "Memory expansion"
    trajName$[8] = "Memory contraction"
    trajName$[9] = "Voices converge"
    trajName$[10] = "Voices diverge"
    trajName$[11] = "Departure and return"
    trajName$[12] = "Spatial gathering"
    trajName$[13] = "Spatial dispersal"
    trajName$[14] = "Episodic development"
    spaName$[1] = "One channel per voice"
    spaName$[2] = "Neutral (source channels)"
    spaName$[3] = "Fixed voice positions"
    spaName$[4] = "Identity positions"
    spaName$[5] = "Repetition migration"
    spaName$[6] = "Repetition orbit"
    spaName$[7] = "Spatial expansion"
    spaName$[8] = "Spatial accumulation"
    spaName$[9] = "Spatial release"
    spaName$[10] = "Progression as movement"
    n_segmentation$[1] = "Fixed windows"
    n_segmentation$[2] = "Metrical grid"
    n_segmentation$[3] = "Acoustic onsets"
    n_segmentation$[4] = "Acoustic gestures"
    n_segmentation$[5] = "TextGrid or PointProcess"
    n_subdivision$[1] = "Bar of 4 beats"
    n_subdivision$[2] = "Beat"
    n_subdivision$[3] = "Eighth note"
    n_subdivision$[4] = "Sixteenth note"
    n_subdivision$[5] = "Thirty-second note"
    n_source_remainder$[1] = "Preserve as a last unit"
    n_source_remainder$[2] = "Exclude"
    n_source_remainder$[3] = "Merge with the last unit"
    n_descriptor$[1] = "Energy"
    n_descriptor$[2] = "Stability"
    n_descriptor$[3] = "Novelty"
    n_descriptor$[4] = "Onset salience"
    n_descriptor$[5] = "Temporal asymmetry"
    n_descriptor$[6] = "Brightness"
    n_descriptor$[7] = "Distinctiveness"
    n_mapping_direction$[1] = "High value = more repetition"
    n_mapping_direction$[2] = "High value = more progression"
    n_dynamics_measured_in$[1] = "Repetitions"
    n_dynamics_measured_in$[2] = "Seconds"
    n_repetition_scale$[1] = "Stationary"
    n_repetition_scale$[2] = "Progressive fragmentation"
    n_repetition_scale$[3] = "Progressive restoration"
    n_repetition_scale$[4] = "Fragmentation and return"
    n_repetition_scale$[5] = "Morphological"
    n_repetition_scale$[6] = "Episodic"
    n_recall_selection$[1] = "Recent"
    n_recall_selection$[2] = "Distant"
    n_recall_selection$[3] = "Affinity"
    n_recall_selection$[4] = "Contrast"
    n_recall_selection$[5] = "Persistent"
    n_recall_selection$[6] = "Rare"
    n_recall_selection$[7] = "Structural anchors"
    n_recalled_content$[1] = "The sound"
    n_recalled_content$[2] = "Its persistence (run length)"
    n_recalled_content$[3] = "Sound and persistence"
    n_recalled_size$[1] = "The unit"
    n_recalled_size$[2] = "Its group"
    n_memory_scope$[1] = "Own memory"
    n_memory_scope$[2] = "Shared by the voices"
    n_variation$[1] = "Exact"
    n_variation$[2] = "Contraction"
    n_variation$[3] = "Expansion"
    n_variation$[4] = "Internal focus"
    n_variation$[5] = "Boundary migration"
    n_variation$[6] = "Fragmentation"
    n_variation$[7] = "Restoration"
    n_variation$[8] = "Alternating whole and part"
    n_variation$[9] = "Internal reordering"
    n_voice_relationship$[1] = "Parallel (identical decisions)"
    n_voice_relationship$[2] = "Independent"
    n_voice_relationship$[3] = "Complementary"
    n_voice_relationship$[4] = "Offset (one event later)"
    n_voice_relationship$[5] = "Asymmetric (less and less)"
    n_voice_relationship$[6] = "Ping-Pong (repeats in turn)"
    n_voice_relationship$[7] = "Dialogue (persistence in turn)"
    n_voice_relationship$[8] = "Canon (decisions, later entry)"
    n_source_coverage$[1] = "Free"
    n_source_coverage$[2] = "Collective (the voices share the source)"
    n_source_coverage$[3] = "Complete in every voice"
    n_completed_voices$[1] = "Stay silent"
    n_completed_voices$[2] = "Persist until the last voice is complete"
    n_at_the_limit$[1] = "Release, then extend to complete"
    n_at_the_limit$[2] = "Release, then stop and report"
    n_reunion$[1] = "None"
    n_reunion$[2] = "Wait at landmarks"
    n_reunion$[3] = "Wait, and release the late voices"
    n_output_channels$[1] = "auto"
    n_output_channels$[2] = "Stereo"
    n_output_channels$[3] = "Four channels (ring)"
    n_output_channels$[4] = "Eight channels (ring)"
    n_spatial_recall$[1] = "Original position"
    n_spatial_recall$[2] = "Most recent position"
    n_spatial_recall$[3] = "Mean position"
    n_spatial_recall$[4] = "Reflected position"
    n_spatial_recall$[5] = "Displaced position"
    n_spatial_recall$[6] = "Original trajectory"
    n_spatial_recall$[7] = "New position"
    n_joins$[1] = "Crossfade (raised cosine)"
    n_joins$[2] = "Crossfade (equal power)"
    n_joins$[3] = "Edge fades, no overlap"
    n_joins$[4] = "Hard, no overlap"
    n_ending$[1] = "Exact target duration"
    n_ending$[2] = "Keep the last event whole"
    n_ending$[3] = "Finish the last repetition run"
    n_source_channels$[1] = "Keep"
    n_source_channels$[2] = "Mix to mono"
    n_source_channels$[3] = "Use one channel"
    n_gain_policy$[1] = "Natural"
    n_gain_policy$[2] = "Attenuate only against clipping"
    n_gain_policy$[3] = "Normalize to the target peak"
    n_output$[1] = "Mix"
    n_output$[2] = "Mix and separate voices"
    n_output$[3] = "Separate voices"
    n_output$[4] = "Structure only (no sound)"
    n_progression$[1] = "fixed duration, source cyclic"
    n_progression$[2] = "complete source, emergent duration"
    n_progression$[3] = "complete source within the target duration"
    n_progression$[4] = "terminal persistence after the source"
    opName$[1] = "advance"
    opName$[2] = "repeat"
    opName$[3] = "recall"
    opName$[4] = "resume"
    opName$[5] = "return to the whole"
endproc

# Defaults of every parameter. Presets and modes change some of them once.
procedure standards
    cMode = 1
    cVoices = 1
    cProb = 0.3
    cCoup = 0
    cDyn = 1
    cMem = 0
    cVar = 0
    cTraj = 1
    cSpa = 2
    cExt = 0.8
    progression = 1
    segmentation = 1
    window_size_ms = 50
    tempo_bpm = 120
    subdivision = 3
    source_remainder = 2
    region_from = 0
    region_to = 1
    onset_threshold = 0.25
    gesture_dip_dB = 6
    minimum_gesture_ms = 80
    maximum_gesture_ms = 1200
    descriptor = 7
    mapping_direction = 1
    mapping_strength = 1
    minimum_probability = 0.05
    maximum_probability = 0.9
    analysis_window_ms = 20
    analysis_step_ms = 5
    fatigue_strength = 0.4
    attraction_strength = 0.5
    dynamics_measured_in = 1
    saturation_threshold = 0.85
    release_probability = 0.9
    maximum_repetitions = 0
    minimum_persistence_s = 0
    freeze_duration_s = 2
    repetition_scale = 1
    scale_level = 0
    coarse_levels = 1
    fine_levels = 2
    group_size = 3
    return_to_parent = 1
    recall_probability = 0.5
    recall_selection = 1
    recalled_content = 1
    recalled_size = 1
    repetition_within_recall = 0.3
    maximum_within_recall = 3
    minimum_recall_age_s = 1
    maximum_recall_age_s = 60
    memory_duration_s = 20
    memory_capacity = 32
    memory_scope = 1
    variation = 1
    vary_recalled_units = 0
    minimum_fragment_ms = 30
    voice_relationship = 1
    voice_scales$ = "auto"
    voice_start_spread = 0
    canon_delay = 4
    dialogue_phrase_s = 2
    source_coverage = 1
    cover_outside_the_grid = 1
    completed_voices = 1
    maximum_duration_s = 120
    maximum_times_the_source = 12
    at_the_limit = 1
    reunion = 1
    number_of_reunions = 3
    formal_sections = 4
    output_channels = 1
    spatial_coupling = 1
    spatial_memory = 1
    spatial_recall = 1
    migration_step = 0.25
    orbit_length = 8
    gathering_point = 0
    voice_positions$ = "auto"
    glide_ms = 15
    overlap_ms = 5
    joins = 1
    ending = 1
    source_channels = 1
    source_channel = 1
    gain_policy = 2
    target_peak = 0.95
    cOutput = 1
    keep_tables = 0
    random_seed = 0
endproc

# ============================================================
# MODES AND PRESETS
# ============================================================
# A mode switches on the layers that define it. Applied once.
procedure applyMode
    presetMode# = { 1, 1, 1, 1, 1, 1, 1, 2, 3, 3, 3, 2, 5, 5, 4, 6, 5, 8, 8, 8, 9, 9, 9, 9, 10, 10, 10, 10 }
    cMode = if mode > 1 then mode - 1 else presetMode#[preset] fi
    if cMode = 1
        # the conventional effect: two voices, one on each channel
        cVoices = 2
        cSpa = 1
        gain_policy = 3
    else
        segmentation = 4
        maximum_repetitions = 16
        # repetition extends the source instead of taking its place
        progression = 2
        source_coverage = 3
    endif
    if cMode = 2
        cCoup = 0.9
    elsif cMode = 3
        cProb = 0.5
        cDyn = 4
    elsif cMode = 4
        cProb = 0.5
        cDyn = 2
        repetition_scale = 4
    elsif cMode = 5
        cProb = 0.65
        cDyn = 2
        fatigue_strength = 0.15
        cVar = 0.6
        variation = 2
    elsif cMode = 6
        cProb = 0.15
        cMem = 0.7
        recall_selection = 2
    elsif cMode = 7
        cProb = 0.35
        cDyn = 2
        cMem = 0.6
        recalled_content = 3
        cVar = 0.4
        variation = 4
    elsif cMode = 8
        cVoices = 3
        cProb = 0.4
        cDyn = 2
        voice_relationship = 2
        cSpa = 3
    elsif cMode = 9
        cProb = 0.35
        cMem = 0.7
        recall_selection = 2
        cSpa = 4
    elsif cMode = 10
        cProb = 0.3
        cTraj = 4
        cDyn = 2
        fatigue_strength = 0.1
    endif
endproc

procedure applyPreset
    if preset = 2
        window_size_ms = 80
        cProb = 0.2
        overlap_ms = 10
    elsif preset = 3
        window_size_ms = 60
        cProb = 0.35
        overlap_ms = 8
    elsif preset = 4
        window_size_ms = 40
        cProb = 0.55
        overlap_ms = 5
    elsif preset = 5
        window_size_ms = 100
        cProb = 0.4
        overlap_ms = 15
    elsif preset = 6
        window_size_ms = 25
        cProb = 0.6
        overlap_ms = 3
    elsif preset = 7
        window_size_ms = 150
        cProb = 0.15
        overlap_ms = 20
    elsif preset = 8
        # fixed windows whose probability follows the novelty of the source
        segmentation = 1
        window_size_ms = 80
        overlap_ms = 8
        descriptor = 3
        cCoup = 1
    elsif preset = 9
        # a strong gesture, once repeated, is held for a fixed time
        cDyn = 5
        cProb = 0.25
        cCoup = 0.8
        descriptor = 1
        minimum_probability = 0
        maximum_probability = 0.6
        freeze_duration_s = 1.5
        maximum_repetitions = 0
    elsif preset = 10
        cDyn = 2
        cProb = 0.9
        fatigue_strength = 0.35
    elsif preset = 11
        cDyn = 3
        cProb = 0.6
        attraction_strength = 0.35
        saturation_threshold = 0.9
        release_probability = 1
    elsif preset = 12
        # long attention to what is unlike the rest, none to the usual
        descriptor = 7
        cCoup = 1
        mapping_strength = 1.6
        minimum_probability = 0
        maximum_probability = 0.85
        cDyn = 2
        fatigue_strength = 0.08
    elsif preset = 13
        variation = 6
        cVar = 1
    elsif preset = 14
        variation = 7
        cVar = 1
        minimum_persistence_s = 0.5
    elsif preset = 15
        cMem = 0.9
        recalled_size = 2
        recall_selection = 2
    elsif preset = 16
        recall_selection = 1
        minimum_recall_age_s = 1.5
    elsif preset = 17
        variation = 5
        cVar = 0.8
    elsif preset = 18
        cVoices = 4
        cMem = 0.6
        recall_selection = 5
    elsif preset = 19
        cVoices = 2
        voice_relationship = 7
        cProb = 0.4
        cDyn = 1
    elsif preset = 20
        reunion = 3
        cProb = 0.45
    elsif preset = 21
        cSpa = 8
        cMem = 0
        cProb = 0.5
        cDyn = 4
        gathering_point = 0
    elsif preset = 22
        cSpa = 4
        spatial_recall = 1
    elsif preset = 23
        cSpa = 5
        cMem = 0
        cProb = 0.75
        cDyn = 2
        fatigue_strength = 0.05
    elsif preset = 24
        cVoices = 3
        voice_relationship = 2
        memory_scope = 2
        spatial_recall = 4
        recall_selection = 4
    elsif preset = 25
        cTraj = 4
        cSpa = 9
    elsif preset = 26
        cTraj = 5
        cProb = 0.5
    elsif preset = 27
        cTraj = 6
        cProb = 0.5
    elsif preset = 28
        cTraj = 11
        cProb = 0.25
        cMem = 0.8
        recall_selection = 2
        cVar = 0.9
        variation = 4
        cSpa = 4
    endif
endproc

# what is set in the main form wins over the preset
procedure overrides
    if number_of_voices > 0
        cVoices = number_of_voices
    endif
    if progression_and_duration > 1
        # form: 2 complete, 3 fixed, 4 within the target, 5 terminal
        progression = if progression_and_duration = 2 then 2 else if progression_and_duration = 3 then 1 else progression_and_duration - 1 fi fi
        # a fixed duration cannot promise the whole source; the others can
        source_coverage = if progression = 1 then 1 else max(3, source_coverage) fi
    endif
    if repetition_probability >= 0
        cProb = repetition_probability
    endif
    if morphological_coupling >= 0
        cCoup = morphological_coupling
    endif
    if repetition_dynamics > 1
        cDyn = repetition_dynamics - 1
    endif
    if memory_strength >= 0
        cMem = memory_strength
    endif
    if variation_strength >= 0
        cVar = variation_strength
        if cVar > 0 and variation = 1
            # a strength needs a kind of variation
            variation = 2
        endif
    endif
    if formal_trajectory > 1
        cTraj = formal_trajectory - 1
    endif
    if spatial_mode > 1
        cSpa = spatial_mode - 1
    endif
    if spatial_extent >= 0
        cExt = spatial_extent
    endif
    # trajectories of scale
    if cTraj = 5 and repetition_scale = 1
        repetition_scale = 2
    elsif cTraj = 6 and repetition_scale = 1
        repetition_scale = 3
    endif
endproc

# ============================================================
# ADVANCED DIALOGS: they open with the values in force
# ============================================================
procedure dialogs
    # The preset and the main form have been applied; they are not applied
    # again. A dialog reads and writes only the values that it shows.
    @storeStart
    # "Segmentation & Morphology" has two short windows, 1 and 2
    .page = if advanced_settings = 2 or advanced_settings = 8 then 1 else advanced_settings fi
    .until = if advanced_settings = 2 then 2 else if advanced_settings = 8 then 7 else 0 fi fi
    .start$ = presetName$[preset]
    while .page > 0
        # Next_step: 1 = run, 2 to 8 = windows 1 to 7
        next_step = if .page < .until then .page + 2 else 1 fi
        if .page = 1
            @dialog1: .start$
        elsif .page = 2
            @dialog2: .start$
        elsif .page = 3
            @dialog3: .start$
        elsif .page = 4
            @dialog4: .start$
        elsif .page = 5
            @dialog5: .start$
        elsif .page = 6
            @dialog6: .start$
        elsif .page = 7
            @dialog7: .start$
        endif
        if clicked = 1
            # nothing has been made yet, and the selection is as it was
            exitScript ( )
        elsif clicked = 2
            @restoreStart: .page
        else
            if next_step <> .page + 2
                # another route was chosen: the sequence ends
                .until = 0
            endif
            .page = next_step - 1
        endif
    endwhile
endproc

procedure dialog1: .start$
    beginPause: "Segmentation - " + .start$
        optionmenu: "Segmentation", segmentation
            option: "Fixed windows"
            option: "Metrical grid"
            option: "Acoustic onsets"
            option: "Acoustic gestures"
            option: "TextGrid or PointProcess"
        positive: "Window size ms", string$(window_size_ms)
        positive: "Tempo bpm", string$(tempo_bpm)
        optionmenu: "Subdivision", subdivision
            option: "Bar of 4 beats"
            option: "Beat"
            option: "Eighth note"
            option: "Sixteenth note"
            option: "Thirty-second note"
        optionmenu: "Source remainder", source_remainder
            option: "Preserve as a last unit"
            option: "Exclude"
            option: "Merge with the last unit"
        real: "Region from", string$(region_from)
        real: "Region to", string$(region_to)
        real: "Onset threshold", string$(onset_threshold)
        positive: "Gesture dip dB", string$(gesture_dip_dB)
        positive: "Minimum gesture ms", string$(minimum_gesture_ms)
        positive: "Maximum gesture ms", string$(maximum_gesture_ms)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog2: .start$
    beginPause: "Morphology - " + .start$
        optionmenu: "Descriptor", descriptor
            option: "Energy"
            option: "Stability"
            option: "Novelty"
            option: "Onset salience"
            option: "Temporal asymmetry"
            option: "Brightness"
            option: "Distinctiveness"
        optionmenu: "Mapping direction", mapping_direction
            option: "High value = more repetition"
            option: "High value = more progression"
        real: "Mapping strength", string$(mapping_strength)
        real: "Minimum probability", string$(minimum_probability)
        real: "Maximum probability", string$(maximum_probability)
        positive: "Analysis window ms", string$(analysis_window_ms)
        positive: "Analysis step ms", string$(analysis_step_ms)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog3: .start$
    beginPause: "Repetition Dynamics & Hierarchy - " + .start$
        real: "Fatigue strength", string$(fatigue_strength)
        real: "Attraction strength", string$(attraction_strength)
        optionmenu: "Dynamics measured in", dynamics_measured_in
            option: "Repetitions"
            option: "Seconds"
        real: "Saturation threshold", string$(saturation_threshold)
        real: "Release probability", string$(release_probability)
        integer: "Maximum repetitions (0 = no limit)", string$(maximum_repetitions)
        real: "Minimum persistence s", string$(minimum_persistence_s)
        positive: "Freeze duration s", string$(freeze_duration_s)
        optionmenu: "Repetition scale", repetition_scale
            option: "Stationary"
            option: "Progressive fragmentation"
            option: "Progressive restoration"
            option: "Fragmentation and return"
            option: "Morphological"
            option: "Episodic"
        integer: "Scale level (- groups, + parts)", string$(scale_level)
        integer: "Coarse levels", string$(coarse_levels)
        integer: "Fine levels", string$(fine_levels)
        natural: "Group size", string$(group_size)
        boolean: "Return to parent", return_to_parent
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog4: .start$
    beginPause: "Memory & Structural Variation - " + .start$
        real: "Recall probability", string$(recall_probability)
        optionmenu: "Recall selection", recall_selection
            option: "Recent"
            option: "Distant"
            option: "Affinity"
            option: "Contrast"
            option: "Persistent"
            option: "Rare"
            option: "Structural anchors"
        optionmenu: "Recalled content", recalled_content
            option: "The sound"
            option: "Its persistence (run length)"
            option: "Sound and persistence"
        optionmenu: "Recalled size", recalled_size
            option: "The unit"
            option: "Its group"
        real: "Repetition within recall", string$(repetition_within_recall)
        natural: "Maximum within recall", string$(maximum_within_recall)
        real: "Minimum recall age s", string$(minimum_recall_age_s)
        positive: "Maximum recall age s", string$(maximum_recall_age_s)
        positive: "Memory duration s", string$(memory_duration_s)
        natural: "Memory capacity", string$(memory_capacity)
        optionmenu: "Memory scope", memory_scope
            option: "Own memory"
            option: "Shared by the voices"
        optionmenu: "Variation", variation
            option: "Exact"
            option: "Contraction"
            option: "Expansion"
            option: "Internal focus"
            option: "Boundary migration"
            option: "Fragmentation"
            option: "Restoration"
            option: "Alternating whole and part"
            option: "Internal reordering"
        boolean: "Vary recalled units", vary_recalled_units
        positive: "Minimum fragment ms", string$(minimum_fragment_ms)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog5: .start$
    beginPause: "Voices, Progression & Form - " + .start$
        optionmenu: "Voice relationship", voice_relationship
            option: "Parallel (identical decisions)"
            option: "Independent"
            option: "Complementary"
            option: "Offset (one event later)"
            option: "Asymmetric (less and less)"
            option: "Ping-Pong (repeats in turn)"
            option: "Dialogue (persistence in turn)"
            option: "Canon (decisions, later entry)"
        sentence: "Voice scales", voice_scales$
        real: "Voice start spread", string$(voice_start_spread)
        natural: "Canon delay", string$(canon_delay)
        positive: "Dialogue phrase s", string$(dialogue_phrase_s)
        optionmenu: "Source coverage", source_coverage
            option: "Free"
            option: "Collective (the voices share the source)"
            option: "Complete in every voice"
        boolean: "Cover outside the grid", cover_outside_the_grid
        optionmenu: "Completed voices", completed_voices
            option: "Stay silent"
            option: "Persist until the last voice is complete"
        positive: "Maximum duration s", string$(maximum_duration_s)
        real: "Maximum times the source", string$(maximum_times_the_source)
        optionmenu: "At the limit", at_the_limit
            option: "Release, then extend to complete"
            option: "Release, then stop and report"
        optionmenu: "Reunion", reunion
            option: "None"
            option: "Wait at landmarks"
            option: "Wait, and release the late voices"
        natural: "Number of reunions", string$(number_of_reunions)
        natural: "Formal sections", string$(formal_sections)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog6: .start$
    beginPause: "Spatial Organization - " + .start$
        optionmenu: "Output channels", output_channels
            option: "auto"
            option: "Stereo"
            option: "Four channels (ring)"
            option: "Eight channels (ring)"
        real: "Spatial coupling", string$(spatial_coupling)
        real: "Spatial memory", string$(spatial_memory)
        optionmenu: "Spatial recall", spatial_recall
            option: "Original position"
            option: "Most recent position"
            option: "Mean position"
            option: "Reflected position"
            option: "Displaced position"
            option: "Original trajectory"
            option: "New position"
        real: "Migration step", string$(migration_step)
        natural: "Orbit length", string$(orbit_length)
        real: "Gathering point", string$(gathering_point)
        sentence: "Voice positions", voice_positions$
        positive: "Glide ms", string$(glide_ms)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog7: .start$
    output = cOutput
    beginPause: "Output Settings - " + .start$
        real: "Overlap ms", string$(overlap_ms)
        optionmenu: "Joins", joins
            option: "Crossfade (raised cosine)"
            option: "Crossfade (equal power)"
            option: "Edge fades, no overlap"
            option: "Hard, no overlap"
        optionmenu: "Ending", ending
            option: "Exact target duration"
            option: "Keep the last event whole"
            option: "Finish the last repetition run"
        optionmenu: "Source channels", source_channels
            option: "Keep"
            option: "Mix to mono"
            option: "Use one channel"
        natural: "Source channel", string$(source_channel)
        optionmenu: "Gain policy", gain_policy
            option: "Natural"
            option: "Attenuate only against clipping"
            option: "Normalize to the target peak"
        positive: "Target peak", string$(target_peak)
        optionmenu: "Output", output
            option: "Mix"
            option: "Mix and separate voices"
            option: "Separate voices"
            option: "Structure only (no sound)"
        boolean: "Keep tables", keep_tables
        integer: "Random seed", string$(random_seed)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Repetition Dynamics & Hierarchy"
            option: "Memory & Structural Variation"
            option: "Voices, Progression & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cOutput = output
    endif
endproc

# The values at the start, page by page, for the button "Standards"
procedure storeStart
    st1# = { segmentation, window_size_ms, tempo_bpm, subdivision, source_remainder, region_from, region_to, onset_threshold, gesture_dip_dB, minimum_gesture_ms, maximum_gesture_ms }
    st2# = { descriptor, mapping_direction, mapping_strength, minimum_probability, maximum_probability, analysis_window_ms, analysis_step_ms }
    st3# = { fatigue_strength, attraction_strength, dynamics_measured_in, saturation_threshold, release_probability, maximum_repetitions, minimum_persistence_s, freeze_duration_s, repetition_scale, scale_level, coarse_levels, fine_levels, group_size, return_to_parent }
    st4# = { recall_probability, recall_selection, recalled_content, recalled_size, repetition_within_recall, maximum_within_recall, minimum_recall_age_s, maximum_recall_age_s, memory_duration_s, memory_capacity, memory_scope, variation, vary_recalled_units, minimum_fragment_ms }
    st5# = { voice_relationship, voice_start_spread, canon_delay, dialogue_phrase_s, source_coverage, cover_outside_the_grid, completed_voices, maximum_duration_s, maximum_times_the_source, at_the_limit, reunion, number_of_reunions, formal_sections }
    st5$[1] = voice_scales$
    st6# = { output_channels, spatial_coupling, spatial_memory, spatial_recall, migration_step, orbit_length, gathering_point, glide_ms }
    st6$[1] = voice_positions$
    st7# = { overlap_ms, joins, ending, source_channels, source_channel, gain_policy, target_peak, cOutput, keep_tables, random_seed }
endproc

procedure restoreStart: .page
    if .page = 1
        segmentation = st1#[1]
        window_size_ms = st1#[2]
        tempo_bpm = st1#[3]
        subdivision = st1#[4]
        source_remainder = st1#[5]
        region_from = st1#[6]
        region_to = st1#[7]
        onset_threshold = st1#[8]
        gesture_dip_dB = st1#[9]
        minimum_gesture_ms = st1#[10]
        maximum_gesture_ms = st1#[11]
    elsif .page = 2
        descriptor = st2#[1]
        mapping_direction = st2#[2]
        mapping_strength = st2#[3]
        minimum_probability = st2#[4]
        maximum_probability = st2#[5]
        analysis_window_ms = st2#[6]
        analysis_step_ms = st2#[7]
    elsif .page = 3
        fatigue_strength = st3#[1]
        attraction_strength = st3#[2]
        dynamics_measured_in = st3#[3]
        saturation_threshold = st3#[4]
        release_probability = st3#[5]
        maximum_repetitions = st3#[6]
        minimum_persistence_s = st3#[7]
        freeze_duration_s = st3#[8]
        repetition_scale = st3#[9]
        scale_level = st3#[10]
        coarse_levels = st3#[11]
        fine_levels = st3#[12]
        group_size = st3#[13]
        return_to_parent = st3#[14]
    elsif .page = 4
        recall_probability = st4#[1]
        recall_selection = st4#[2]
        recalled_content = st4#[3]
        recalled_size = st4#[4]
        repetition_within_recall = st4#[5]
        maximum_within_recall = st4#[6]
        minimum_recall_age_s = st4#[7]
        maximum_recall_age_s = st4#[8]
        memory_duration_s = st4#[9]
        memory_capacity = st4#[10]
        memory_scope = st4#[11]
        variation = st4#[12]
        vary_recalled_units = st4#[13]
        minimum_fragment_ms = st4#[14]
    elsif .page = 5
        voice_relationship = st5#[1]
        voice_start_spread = st5#[2]
        canon_delay = st5#[3]
        dialogue_phrase_s = st5#[4]
        source_coverage = st5#[5]
        cover_outside_the_grid = st5#[6]
        completed_voices = st5#[7]
        maximum_duration_s = st5#[8]
        maximum_times_the_source = st5#[9]
        at_the_limit = st5#[10]
        reunion = st5#[11]
        number_of_reunions = st5#[12]
        formal_sections = st5#[13]
        voice_scales$ = st5$[1]
    elsif .page = 6
        output_channels = st6#[1]
        spatial_coupling = st6#[2]
        spatial_memory = st6#[3]
        spatial_recall = st6#[4]
        migration_step = st6#[5]
        orbit_length = st6#[6]
        gathering_point = st6#[7]
        glide_ms = st6#[8]
        voice_positions$ = st6$[1]
    elsif .page = 7
        overlap_ms = st7#[1]
        joins = st7#[2]
        ending = st7#[3]
        source_channels = st7#[4]
        source_channel = st7#[5]
        gain_policy = st7#[6]
        target_peak = st7#[7]
        cOutput = st7#[8]
        keep_tables = st7#[9]
        random_seed = st7#[10]
    endif
endproc

# ============================================================
# CHECKS AND SMALL TOOLS
# ============================================================
procedure checkSettings
    @limit: "Number of voices", cVoices, 1, maxVoices
    nVoi = limit.y
    @limit: "Repetition probability", cProb, 0, 1
    cProb = limit.y
    @limit: "Morphological coupling", cCoup, 0, 1
    cCoup = limit.y
    @limit: "Memory strength", cMem, 0, 1
    cMem = limit.y
    @limit: "Variation strength", cVar, 0, 1
    cVar = limit.y
    @limit: "Spatial extent", cExt, 0, 1
    cExt = limit.y
    @limit: "Region from", region_from, 0, 1
    region_from = limit.y
    @limit: "Region to", region_to, 0, 1
    region_to = limit.y
    if region_to <= region_from
        exitScript: "Region_to must be larger than Region_from."
    endif
    @limit: "Onset threshold", onset_threshold, 0.02, 0.95
    onset_threshold = limit.y
    @limit: "Analysis window (ms)", analysis_window_ms, 5, 200
    analysis_window_ms = limit.y
    @limit: "Analysis step (ms)", analysis_step_ms, analysis_window_ms / 8, 100
    analysis_step_ms = limit.y
    @limit: "Mapping strength", mapping_strength, 0, 10
    mapping_strength = limit.y
    @limit: "Minimum probability", minimum_probability, 0, 1
    minimum_probability = limit.y
    @limit: "Maximum probability", maximum_probability, minimum_probability, 1
    maximum_probability = limit.y
    @limit: "Fatigue strength", fatigue_strength, 0, 100
    fatigue_strength = limit.y
    @limit: "Attraction strength", attraction_strength, 0, 100
    attraction_strength = limit.y
    @limit: "Saturation threshold", saturation_threshold, 0.05, 0.999
    saturation_threshold = limit.y
    @limit: "Release probability", release_probability, 0, 1
    release_probability = limit.y
    @limit: "Maximum repetitions", maximum_repetitions, 0, maxPerVoice
    maximum_repetitions = limit.y
    @limit: "Minimum persistence (s)", minimum_persistence_s, 0, 600
    minimum_persistence_s = limit.y
    @limit: "Scale level", scale_level, -3, 6
    scale_level = limit.y
    @limit: "Coarse levels", coarse_levels, 0, 3
    coarse_levels = limit.y
    @limit: "Fine levels", fine_levels, 0, 6
    fine_levels = limit.y
    @limit: "Group size", group_size, 2, 32
    group_size = limit.y
    @limit: "Recall probability", recall_probability, 0, 1
    recall_probability = limit.y
    @limit: "Repetition within recall", repetition_within_recall, 0, 1
    repetition_within_recall = limit.y
    @limit: "Minimum recall age (s)", minimum_recall_age_s, 0, maximum_recall_age_s
    minimum_recall_age_s = limit.y
    @limit: "Memory capacity", memory_capacity, 1, 256
    memory_capacity = limit.y
    @limit: "Voice start spread", voice_start_spread, 0, 1
    voice_start_spread = limit.y
    @limit: "Maximum times the source", maximum_times_the_source, 0, 1000
    maximum_times_the_source = limit.y
    if source_coverage = 2 and nVoi > 1 and voice_start_spread = 0
        # with one common starting point there is nothing to share
        voice_start_spread = 1
        @note: "Collective coverage: the voices start in different places (Voice_start_spread = 1)"
    endif
    @limit: "Number of reunions", number_of_reunions, 1, 64
    nLand = limit.y
    @limit: "Formal sections", formal_sections, 1, 64
    nSec = limit.y
    @limit: "Spatial coupling", spatial_coupling, 0, 1
    spatial_coupling = limit.y
    @limit: "Spatial memory", spatial_memory, 0, 1
    spatial_memory = limit.y
    @limit: "Migration step", migration_step, 0, 1
    migration_step = limit.y
    @limit: "Gathering point", gathering_point, -1, 1
    gathering_point = limit.y
    @limit: "Overlap (ms)", overlap_ms, 0, 100000
    overlap_ms = limit.y
    @limit: "Target peak", target_peak, 0.01, 1
    target_peak = limit.y
    if cDyn = 5 and maximum_repetitions > 0
        @note: "Freeze holds for its own duration; Maximum_repetitions still limits it to " + string$(maximum_repetitions)
    endif

    vScale# = zero#(8)
    if voice_scales$ <> "auto" and voice_scales$ <> ""
        @numbers: voice_scales$, "Voice scales"
        for .v to 8
            vScale#[.v] = round(max(-3, min(6, numbers.v#[min(.v, numbers.n)])))
        endfor
    endif
    if voice_positions$ <> "auto" and voice_positions$ <> ""
        @numbers: voice_positions$, "Voice positions"
    endif

    # Seed 0 draws a seed and reports it. Every voice has five own streams,
    # of fixed length: a change in one process does not shift another one.
    usedSeed = random_seed
    if random_seed <= 0
        usedSeed = randomInteger(1, 999999999)
    endif
    random_initializeWithSeedUnsafelyButPredictably(usedSeed)
    rnd## = randomUniform##(5 * maxVoices, maxPerVoice, 0, 1)

    suffix$ = "_BigramStutter"
    if cMode > 1
        .p$ = if preset > 1 then presetName$[preset] else modeName$[cMode] fi
        suffix$ = "_Bigram_" + replace$(.p$, " ", "_", 0)
    endif
endproc

# streams: 1 repeat, 2 recall, 3 choice of the memory, 4 release, 5 copy
procedure chance: .v, .stream, .k
    chance.r = rnd##[(.v - 1) * 5 + .stream, min(.k, maxPerVoice)]
endproc

procedure note: .s$
    nNotes = nNotes + 1
    note$[nNotes] = .s$
endproc

procedure stop: .s$
    removeObject: src
    selectObject: origSound
    exitScript: .s$
endproc

procedure limit: .name$, .x, .lo, .hi
    limit.y = max(.lo, min(.hi, .x))
    if limit.y <> .x
        @note: .name$ + " changed from " + string$(.x) + " to " + string$(limit.y)
    endif
endproc

procedure numbers: .s$, .what$
    .s$ = replace_regex$(.s$, "[,;]", " ", 0)
    .s$ = replace_regex$(.s$, "[ \t]+", " ", 0)
    .s$ = replace_regex$(.s$, "^ | $", "", 0)
    .n = 0
    .v# = zero#(64)
    while length(.s$) > 0 and .n < 64
        .p = index(.s$, " ")
        if .p = 0
            .t$ = .s$
            .s$ = ""
        else
            .t$ = left$(.s$, .p - 1)
            .s$ = right$(.s$, length(.s$) - .p)
        endif
        .x = number(.t$)
        if .x = undefined
            exitScript: .what$ + ": " + .t$ + " is not a number."
        endif
        .n = .n + 1
        .v#[.n] = .x
    endwhile
    if .n = 0
        exitScript: .what$ + " is empty."
    endif
endproc


# ============================================================
# SOURCE
# ============================================================
procedure buildSource
    selectObject: origSound
    nSrc = Get number of samples
    sampleRate = Get sampling frequency
    srcStart = Get start time
    nOrigCh = Get number of channels
    dur = nSrc / sampleRate
    targetN = round(target_duration_s * sampleRate)
    ovN = round(overlap_ms / 1000 * sampleRate)
    # without overlap this is the length of the edge fades
    fadeN = ovN
    if joins >= 3
        ovN = 0
    endif
    if targetN < 2
        exitScript: "The target duration is shorter than two samples."
    endif
    if source_channels = 3
        if source_channel > nOrigCh
            exitScript: "The Sound has " + string$(nOrigCh) + " channel(s); channel " + string$(source_channel) + " does not exist."
        endif
        src = Extract one channel: source_channel
        policy$ = "channel " + string$(source_channel) + " of the source"
    elsif nOrigCh > 1 and source_channels = 2
        src = Convert to mono
        policy$ = "explicit mix to mono (mean of the channels)"
    else
        src = Copy: "src"
        policy$ = "all source channels kept"
    endif
    selectObject: src
    Rename: "src"
    nCh = Get number of channels
    sourcePeak = Get absolute extremum: 0, 0, "None"

    if cSpa = 1 and nVoi = 1
        @note: "One channel per voice needs two voices; neutral mode was used"
        cSpa = 2
    endif
    if output_channels = 1
        if cSpa = 2
            nOut = nCh
        elsif cSpa > 2 and (nCh = 4 or nCh = 8)
            nOut = nCh
        else
            nOut = 2
        endif
    else
        nOut = 2 ^ (output_channels - 1)
    endif
    ring = if nOut >= 4 and cSpa > 1 then 1 else 0 fi
    perChannel = if cSpa = 1 then 1 else 0 fi
    direct = if cSpa = 2 and nOut = nCh then 1 else 0 fi
    spatial = if cSpa > 2 and cExt > 0 then 1 else 0 fi
    if perChannel
        policy$ = policy$ + "; voice v reads source channel v and sounds on output channel v (cyclically)"
    elsif direct = 0 and nCh > 1
        policy$ = policy$ + "; each one is a point of a moving image, so the original image is changed"
    endif
    chOff# = zero#(nCh)
    if nCh > 1
        for .c to nCh
            if ring
                .n = if nCh > 2 then nCh else nOut fi
                chOff#[.c] = (2 * .c - 3) / .n
            else
                chOff#[.c] = -1 + 2 * (.c - 1) / (nCh - 1)
            endif
        endfor
    endif
endproc

# ============================================================
# ANALYSIS: one set of trajectories, used by every voice
# ============================================================
procedure analyse
    # Power is added over the channels, so opposite phases do not cancel.
    .win = analysis_window_ms / 1000
    .step = max(analysis_step_ms / 1000, dur / maxFrames)
    if .step > analysis_step_ms / 1000 + 1e-9
        @note: "Analysis step enlarged to " + fixed$(1000 * .step, 1) + " ms for a long sound"
    endif
    .pad = 2 * .win + 0.02
    .padN = round(.pad * sampleRate)
    .top = min(11000, sampleRate / 2)
    .sum = 0
    for .c to nCh
        .p = Create Sound from formula: "pad", 1, 0, (nSrc + 2 * .padN) / sampleRate, sampleRate, "object[src, analyse.c, col - analyse.padN]"
        .g = To Spectrogram: .win, .top, .step, 100, "Gaussian"
        .m = To Matrix
        if .sum = 0
            .sum = .m
        else
            selectObject: .sum
            Formula: "self + object[analyse.m, row, col]"
            removeObject: .m
        endif
        removeObject: .p, .g
    endfor
    selectObject: .sum
    nF = Get number of columns
    .nRow = Get number of rows
    frDt = Get column distance
    .x1 = Get x of column: 1
    fr1 = .x1 - .padN / sampleRate
    Formula: "sqrt(max(0, self))"
    .root## = Get all values
    .r# = columnSums#(.root##)
    .max = max(.r#)
    silent = if .max <= 1e-12 then 1 else 0 fi
    .logF# = zero#(.nRow)
    for .i to .nRow
        .y = Get y of row: .i
        .logF#[.i] = log2(max(50, .y))
    endfor
    .rise = Copy: "rise"
    Formula: "if col > 1 and col < ncol then max(0, object[analyse.sum, row, col + 1] - object[analyse.sum, row, col - 1]) else 0 fi"
    .up## = Get all values
    .up# = columnSums#(.up##)
    selectObject: .sum
    Formula: "self ^ 2"
    .pow## = Get all values
    en# = columnSums#(.pow##)
    .cen# = mul#(.logF#, .pow##)
    removeObject: .sum, .rise

    nF = size(en#)
    amp# = en#
    amp# ~ sqrt(max(0, self))
    ampMax = max(amp#)
    cen# = zero#(nF)
    level_dB# = zero#(nF)
    nov# = zero#(nF)
    frIdx# = zero#(nF)
    .eps = 0.002 * .max
    for .i to nF
        frIdx#[.i] = .i - 1
        level_dB#[.i] = -60
        if silent = 0
            level_dB#[.i] = max(-60, 20 * log10(max(1e-30, amp#[.i]) / ampMax))
            if level_dB#[.i] > -59.9
                cen#[.i] = .cen#[.i] / en#[.i]
            endif
            if .i > 1 and .i < nF
                nov#[.i] = .up#[.i] / (.r#[.i + 1] + .r#[.i - 1] + 2 * .eps)
            endif
        endif
    endfor
    # mirrored copies: part# of these is a segment read backwards
    ampR# = zero#(nF)
    cenR# = zero#(nF)
    for .i to nF
        ampR#[.i] = amp#[nF + 1 - .i]
        cenR#[.i] = cen#[nF + 1 - .i]
    endfor

    # onset candidates: local maxima of the novelty above its surroundings
    .half = max(2, round(0.1 / frDt))
    .near = max(1, round(0.025 / frDt))
    .acc# = zero#(nF + 1)
    for .i to nF
        .acc#[.i + 1] = .acc#[.i] + nov#[.i]
    endfor
    nOns = 0
    onsS# = zero#(nF)
    onsV# = zero#(nF)
    sal# = zero#(nF)
    for .i to nF
        .a = max(1, .i - .half)
        .b = min(nF, .i + .half)
        .mean = (.acc#[.b + 1] - .acc#[.a]) / (.b - .a + 1)
        sal#[.i] = max(0, (nov#[.i] - .mean) / (1 - min(0.99, .mean)))
    endfor
    for .i from 2 to nF - 1
        if sal#[.i] >= onset_threshold
            .a = max(1, .i - .near)
            .b = min(nF, .i + .near)
            .w# = part#(sal#, .a, .b)
            if sal#[.i] >= max(.w#)
                # the novelty begins to rise early; the border goes to the
                # steepest rise of the amplitude close to it, less 3 ms
                .at = .i
                .steep = 0
                for .j from max(2, .i - 1) to min(nF - 1, .i + ceiling(.win / frDt))
                    if amp#[.j + 1] - amp#[.j - 1] > .steep
                        .steep = amp#[.j + 1] - amp#[.j - 1]
                        .at = .j
                    endif
                endfor
                .t = fr1 + (.at - 1) * frDt - 0.003
                .s = max(0, min(nSrc, round(.t * sampleRate + 0.001)))
                if nOns = 0
                    .new = 1
                else
                    .new = if .s - onsS#[nOns] > 0.025 * sampleRate then 1 else 0 fi
                endif
                if .new
                    nOns = nOns + 1
                    onsS#[nOns] = .s
                    onsV#[nOns] = min(1, sal#[.i])
                endif
            endif
        endif
    endfor
endproc

# Borders from onsets, from gestures, or from a TextGrid / PointProcess.
# Gestures: valleys of the energy contour that rise again by
# Gesture_dip_dB on both sides, or strong onsets (salience 0.5 or more).
procedure explicitGrid
    if gridObject = 0
        # not selected: look for a grid with the name of the Sound
        nocheck selectObject: "TextGrid " + origName$
        if numberOfSelected("TextGrid") = 1
            gridObject = selected("TextGrid")
            gridType$ = "TextGrid"
        else
            nocheck selectObject: "PointProcess " + origName$
            if numberOfSelected("PointProcess") = 1
                gridObject = selected("PointProcess")
                gridType$ = "PointProcess"
            endif
        endif
    endif
    if gridObject = 0
        @stop: "Select a TextGrid or a PointProcess together with the Sound, or give it the name of the Sound."
    endif
    selectObject: gridObject
    .closed = 0
    if gridType$ = "TextGrid"
        .isInt = Is interval tier: 1
        if .isInt
            .n = Get number of intervals: 1
            .closed = 1
        else
            .n = Get number of points: 1
        endif
    else
        .n = Get number of points
    endif
    .prev = -1
    for .i to .n + .closed
        if .closed
            if .i <= .n
                .t = Get start time of interval: 1, .i
            else
                .t = Get end time of interval: 1, .n
            endif
        elsif gridType$ = "TextGrid"
            .t = Get time of point: 1, .i
        else
            .t = Get time from index: .i
        endif
        .s = round((.t - srcStart) * sampleRate)
        if .s >= 0 and .s <= nSrc and .s > .prev and nEdge <= maxBase
            nEdge = nEdge + 1
            edge#[nEdge] = .s
            eKind#[nEdge] = 3
            .prev = .s
        endif
    endfor
    if nEdge < 2
        @stop: "The " + gridType$ + " has fewer than two different times inside the Sound (tier 1 is used)."
    endif
    if nEdge > maxBase
        @note: "Explicit grid cut off after " + string$(maxBase) + " segments"
    endif
endproc

procedure onsetBorders
    nCand = 0
    cS# = onsS#
    cV# = onsV#
    cK# = zero#(nF)
    for .i to nOns
        cK#[.i] = 4
    endfor
    nCand = nOns
    @bordersFromCandidates
endproc

procedure gestureBorders
    .half = max(1, round(0.015 / frDt))
    .acc# = zero#(nF + 1)
    for .i to nF
        .acc#[.i + 1] = .acc#[.i] + level_dB#[.i]
    endfor
    .top = 0
    .low = 0
    .pos = 1
    .n = 0
    .vS# = zero#(nF)
    for .i to nF
        .a = max(1, .i - .half)
        .b = min(nF, .i + .half)
        .l = (.acc#[.b + 1] - .acc#[.a]) / (.b - .a + 1)
        if .l >= .low + gesture_dip_dB and .top >= .low + gesture_dip_dB
            .n = .n + 1
            .vS#[.n] = max(0, min(nSrc, round((fr1 + (.pos - 1) * frDt) * sampleRate + 0.001)))
            .top = .l
            .low = .l
            .pos = .i
        elsif .l >= .top
            .top = .l
            .low = .l
            .pos = .i
        elsif .l <= .low
            .low = .l
            .pos = .i
        endif
    endfor
    # merge the two sorted lists
    cS# = zero#(2 * nF)
    cV# = zero#(2 * nF)
    cK# = zero#(2 * nF)
    nCand = 0
    .k = 1
    for .i to .n + 1
        .lim = if .i <= .n then .vS#[.i] else nSrc + 1 fi
        .go = 1
        while .go
            if .k > nOns
                .go = 0
            elsif onsS#[.k] >= .lim
                .go = 0
            else
                if onsV#[.k] >= 0.5
                    nCand = nCand + 1
                    cS#[nCand] = onsS#[.k]
                    cV#[nCand] = onsV#[.k]
                    cK#[nCand] = 4
                endif
                .k = .k + 1
            endif
        endwhile
        if .i <= .n
            nCand = nCand + 1
            cS#[nCand] = .vS#[.i]
            cV#[nCand] = 0.45
            cK#[nCand] = 5
        endif
    endfor
    @bordersFromCandidates
endproc

procedure bordersFromCandidates
    .min = max(2, round(minimum_gesture_ms / 1000 * sampleRate))
    nEdge = 1
    edge#[1] = 0
    eKind#[1] = cSeg
    .v = 2
    for .i to nCand
        if nEdge < maxBase and nSrc - cS#[.i] >= .min
            if cS#[.i] - edge#[nEdge] >= .min
                nEdge = nEdge + 1
                edge#[nEdge] = cS#[.i]
                eKind#[nEdge] = cK#[.i]
                .v = cV#[.i]
            elsif nEdge > 1 and cV#[.i] > .v
                edge#[nEdge] = cS#[.i]
                eKind#[nEdge] = cK#[.i]
                .v = cV#[.i]
            endif
        endif
    endfor
    nEdge = nEdge + 1
    edge#[nEdge] = nSrc
    eKind#[nEdge] = cSeg
endproc


# ============================================================
# SOURCE UNITS: uA# first sample (from 0), uL# length. They follow each
# other without gap or overlap. Levels below (parts) and above (groups) are
# made from the same borders.
# ============================================================
procedure segmentSource
    maxBase = maxUnits
    edge# = zero#(maxUnits + 2)
    eKind# = zero#(maxUnits + 2)
    nEdge = 0
    cSeg = segmentation
    regA = round(region_from * nSrc)
    regB = round(region_to * nSrc)
    gridN = undefined
    nSplit = 0
    remainder$ = "none"
    if segmentation <= 2
        # fixed windows and metrical grid: every border from its own time
        if segmentation = 1
            gridN = window_size_ms / 1000 * sampleRate
        else
            .beats = if subdivision = 1 then 4 else 2 ^ (2 - subdivision) fi
            gridN = 60 / tempo_bpm * .beats * sampleRate
        endif
        if gridN < 2
            @stop: "The window is shorter than two samples at this sampling rate."
        endif
        .n = floor((regB - regA) / gridN + 1e-9)
        .remainder = source_remainder
        if .n > maxUnits
            @stop: "More than " + string$(maxUnits) + " windows. Use a longer window or a shorter region."
        endif
        if .n < 1
            @stop: "The sound (or region) is shorter than one window."
        endif
        for .i from 0 to .n
            edge#[.i + 1] = regA + round(.i * gridN)
        endfor
        nEdge = .n + 1
        .rest = regB - edge#[nEdge]
        if .rest > 0
            .ms$ = fixed$(1000 * .rest / sampleRate, 1) + " ms"
            if source_coverage > 1
                # the last samples belong to the source
                if source_remainder = 2
                    .remainder = if .rest < gridN / 4 then 3 else 1 fi
                elsif .rest < 2
                    .remainder = 3
                endif
            endif
            if .remainder = 1 and .rest >= 2
                nEdge = nEdge + 1
                edge#[nEdge] = regB
                remainder$ = .ms$ + ", kept as a last unit"
            elsif .remainder = 3
                edge#[nEdge] = regB
                remainder$ = .ms$ + ", merged with the last unit"
            else
                remainder$ = .ms$ + ", excluded"
            endif
        endif
    else
        if segmentation = 3
            @onsetBorders
        elsif segmentation = 4
            @gestureBorders
        else
            @explicitGrid
            if source_coverage > 1 and cover_outside_the_grid
                # what lies before the first and after the last mark
                if edge#[1] > regA
                    for .i to nEdge
                        edge#[nEdge + 2 - .i] = edge#[nEdge + 1 - .i]
                    endfor
                    edge#[1] = regA
                    nEdge = nEdge + 1
                endif
                if edge#[nEdge] < regB
                    nEdge = nEdge + 1
                    edge#[nEdge] = regB
                endif
            endif
        endif
        # the region, and no unit longer than the maximum
        .e# = zero#(maxUnits + 2)
        .n = 0
        .max = maximum_gesture_ms / 1000 * sampleRate
        .last = -1
        for .i to nEdge
            .x = max(regA, min(regB, edge#[.i]))
            if .x > .last
                if .last >= 0 and segmentation < 5 and .x - .last > 1.5 * .max
                    .parts = ceiling((.x - .last) / .max)
                    nSplit = nSplit + 1
                    for .k to .parts - 1
                        if .n < maxUnits
                            .n = .n + 1
                            .e#[.n] = .last + round(.k * (.x - .last) / .parts)
                        endif
                    endfor
                endif
                if .n <= maxUnits
                    .n = .n + 1
                    .e#[.n] = .x
                    .last = .x
                endif
            endif
        endfor
        nEdge = .n
        edge# = .e#
        if nEdge > maxUnits and source_coverage > 1
            @stop: "The source gives more than " + string$(maxUnits) + " units, so it cannot be covered. Use longer units or a shorter region."
        endif
        if nEdge < 2
            @stop: "No source unit lies in the selected region."
        endif
    endif
    nU = nEdge - 1
    uA# = zero#(nU)
    uL# = zero#(nU)
    for .i to nU
        uA#[.i] = edge#[.i]
        uL#[.i] = edge#[.i + 1] - edge#[.i]
    endfor
    usedN = edge#[nEdge] - edge#[1]
    if ovN > min(uL#) - 1
        @note: "Overlap limited to one sample less than the shorter event of a join (requested " + string$(overlap_ms) + " ms, shortest unit " + fixed$(1000 * min(uL#) / sampleRate, 2) + " ms)"
    endif
endproc

# Descriptors of the units, 0 to 1 within this source (10th to 90th
# percentile; a narrow range is not inflated). uM# is the chosen one.
#   energy, stability (1 - novelty), novelty, onset salience, temporal
#   asymmetry, brightness, distinctiveness (distance from the medians
#   times the activity = share of the unit above -35 dB)
# A silent unit has no morphology: it keeps the base probability.
procedure describeUnits
    uDb# = zero#(nU)
    uNov# = zero#(nU)
    uOns# = zero#(nU)
    uAsym# = zero#(nU)
    uBri# = zero#(nU)
    uLen# = zero#(nU)
    uSil# = zero#(nU)
    uFoc# = zero#(nU)
    uAmp# = zero#(nU)
    uAct# = zero#(nU)
    for .i to nU
        @describe: uA#[.i], uL#[.i]
        uDb#[.i] = describe.db
        uNov#[.i] = describe.nov
        uOns#[.i] = describe.ons
        uAsym#[.i] = describe.asym
        uBri#[.i] = describe.bri
        uLen#[.i] = log2(uL#[.i])
        uSil#[.i] = describe.silent
        uFoc#[.i] = describe.focus
        uAmp#[.i] = describe.peak
        uAct#[.i] = describe.active
    endfor
    @spread: uDb#, 3
    uRdb# = spread.r#
    .d1# = spread.d#
    @spread: uNov#, 0.02
    uRnov# = spread.r#
    .d2# = spread.d#
    @spread: uOns#, 0.1
    uRons# = spread.r#
    @spread: uAsym#, 0.1
    uRasym# = spread.r#
    .d3# = spread.d#
    @spread: uBri#, 0.3
    uRbri# = spread.r#
    .d4# = spread.d#
    @spread: uLen#, 0.3
    uRlen# = spread.r#
    # a pause is unlike the rest, but there is little to attend to: the
    # distance counts in proportion to the acoustic activity of the unit
    uDist# = (.d1# + .d2# + .d3# + .d4#) * uAct#
    @spread: uDist#, 0.2
    uRdist# = spread.r#
    if descriptor = 1
        uM# = uRdb#
    elsif descriptor = 2
        uM# = 1 - uRnov#
    elsif descriptor = 3
        uM# = uRnov#
    elsif descriptor = 4
        uM# = uRons#
    elsif descriptor = 5
        uM# = uRasym#
    elsif descriptor = 6
        uM# = uRbri#
    else
        uM# = uRdist#
    endif
    uP# = zero#(nU)
    for .i to nU
        .m = uM#[.i]
        if mapping_direction = 2
            .m = 1 - .m
        endif
        .m = max(0, min(1, 0.5 + mapping_strength * (.m - 0.5)))
        uP#[.i] = cProb
        if cCoup > 0 and uSil#[.i] = 0
            uP#[.i] = (1 - cCoup) * cProb + cCoup * (minimum_probability + (maximum_probability - minimum_probability) * .m)
        endif
    endfor
    # structural anchors: the most distinctive eighth of the units
    .k = max(1, round(nU / 8))
    .s# = sort#(uDist#)
    .lim = .s#[nU + 1 - .k]
    uAnc# = zero#(nU)
    nAnc = 0
    for .i to nU
        if uDist#[.i] >= .lim and nAnc < .k
            uAnc#[.i] = 1
            nAnc = nAnc + 1
        endif
    endfor
endproc

# .r# = position of each value between the 10th and 90th percentile
# .d# = distance from the median in units of that range
# silent units count neither in the percentiles nor in the distance
procedure spread: .x#, .least
    .n = size(.x#)
    .use = .n - sum(uSil#)
    .r# = zero#(.n)
    .d# = zero#(.n)
    if .use > 0
        .y# = zero#(.use)
        .k = 0
        for .i to .n
            if uSil#[.i] = 0
                .k = .k + 1
                .y#[.k] = .x#[.i]
            endif
        endfor
        .s# = sort#(.y#)
        .lo = .s#[max(1, ceiling(0.1 * .use))]
        .hi = .s#[max(1, ceiling(0.9 * .use))]
        .med = .s#[max(1, ceiling(0.5 * .use))]
        .range = max(.least, .hi - .lo)
        for .i to .n
            if uSil#[.i] = 0
                .r#[.i] = max(0, min(1, (.x#[.i] - .lo) / .range))
                .d#[.i] = min(2, abs(.x#[.i] - .med) / .range)
            endif
        endfor
    endif
endproc

# frames of one unit; .focus = sample of the strongest frame
procedure describe: .a, .l
    .f1 = max(1, ceiling((.a / sampleRate - fr1) / frDt - 1e-4) + 1)
    .f2 = min(nF, floor(((.a + .l) / sampleRate - fr1) / frDt + 1e-4) + 1)
    .f1 = min(.f1, nF)
    .f2 = max(.f1, .f2)
    .n = .f2 - .f1 + 1
    .p# = part#(amp#, .f1, .f2)
    .s = sum(.p#)
    .peak = max(.p#)
    .focus = .a + floor(.l / 2)
    .asym = 0
    .bri = 0
    .nov = 0
    .ons = 0
    .db = -60
    .active = 0
    .silent = if silent or .peak < 0.001 * ampMax then 1 else 0 fi
    if .silent = 0
        .on# = part#(level_dB#, .f1, .f2)
        for .j to .n
            .active = .active + (.on#[.j] > -35) / .n
        endfor
        .db = max(-60, 20 * log10(.s / .n / ampMax))
        .q# = part#(ampR#, nF + 1 - .f2, nF + 1 - .f1)
        .asym = sum(abs#(.p# - .q#)) / (2 * .s)
        .g# = part#(en#, .f1, .f2)
        .c# = part#(cen#, .f1, .f2)
        .bri = sum(.g# * .c#) / sum(.g#)
        .v# = part#(nov#, .f1, .f2)
        .nov = sum(.v#) / .n
        .v# = part#(sal#, max(1, .f1 - 1), min(.f2, .f1 + max(2, round(0.04 / frDt))))
        .ons = min(1, max(.v#))
        for .j to .n
            if .p#[.j] = .peak
                .focus = max(.a, min(.a + .l - 1, round((fr1 + (.f1 + .j - 2) * frDt) * sampleRate + 0.001)))
            endif
        endfor
    endif
endproc

# ============================================================
# PLAN
# All voices grow together: the next event always belongs to the voice whose
# time is earliest. A voice therefore knows only what was decided before.
# ============================================================
procedure planVoices
    .max = maxPerVoice * nVoi
    nEv = 0
    eV# = zero#(.max)
    eOp# = zero#(.max)
    eU# = zero#(.max)
    eN# = zero#(.max)
    eA# = zero#(.max)
    eL# = zero#(.max)
    eOn# = zero#(.max)
    eOv# = zero#(.max)
    eP# = zero#(.max)
    eK# = zero#(.max)
    eAtt# = zero#(.max)
    eFat# = zero#(.max)
    eAbs# = zero#(.max)
    eLev# = zero#(.max)
    eKeep# = zero#(.max)
    eVar# = zero#(.max)
    eWhy# = zero#(.max)
    eX0# = zero#(.max)
    eX1# = zero#(.max)
    eGl# = zero#(.max)
    eIdx# = zero#(.max)
    eRef# = zero#(.max)
    eAge# = zero#(.max)
    eRem# = zero#(.max)
    # index of event k of voice v
    evAt## = zero##(nVoi, maxPerVoice)

    vT# = zero#(nVoi)
    vEnd# = zero#(nVoi)
    vLast# = zero#(nVoi)
    vN# = zero#(nVoi)
    vStart# = zero#(nVoi)
    vAbs# = zero#(nVoi)
    vGoal# = zero#(nVoi)
    vTake# = zero#(nVoi)
    vLev# = zero#(nVoi)
    vU# = zero#(nVoi)
    vObA# = zero#(nVoi)
    vObL# = zero#(nVoi)
    vK# = zero#(nVoi)
    vRunOn# = zero#(nVoi)
    vRunX# = zero#(nVoi)
    vHome# = zero#(nVoi)
    vRec# = zero#(nVoi)
    vRecK# = zero#(nVoi)
    vRecU# = zero#(nVoi)
    vRecN# = zero#(nVoi)
    vForce# = zero#(nVoi)
    vRefr# = zero#(nVoi)
    vJust# = zero#(nVoi)
    vLeave# = zero#(nVoi)
    vDone# = zero#(nVoi)
    vOp# = zero#(nVoi)
    vX# = zero#(nVoi)
    vDir# = zero#(nVoi)
    vSide# = zero#(nVoi)
    vPing# = zero#(nVoi)
    vLm# = zero#(nVoi)
    vMemN# = zero#(nVoi)
    vRunK# = zero#(nVoi)
    memU## = zero##(nVoi, memory_capacity)

    # per voice and unit: index (v - 1) * nU + u
    .z = nVoi * nU
    hN# = zero#(.z)
    hLast# = zero#(.z)
    hRun# = zero#(.z)
    hTime# = zero#(.z)
    hX0# = zero#(.z)
    hX1# = zero#(.z)
    hXl# = zero#(.z)
    hXs# = zero#(.z)
    hEv# = zero#(.z)

    nAdv = 0
    nRep = 0
    nRecall = 0
    nResume = 0
    nReturn = 0
    nVaried = 0
    nRelease = 0
    nSatur = 0
    nForcedRep = 0
    nForcedAdv = 0
    nWait = 0
    nPattern = 0
    nNoMemory = 0
    nRuns = 0
    runEv# = zero#(.max)
    runSec# = zero#(.max)
    vComp# = zero#(nVoi)
    vCompT# = zero#(nVoi)
    nBounded = 0
    nEmergency = 0
    nExtended = 0
    nOvCut = 0
    nTerminal = 0
    stopWhy$ = ""
    # Safety limit: the larger of an absolute time and a multiple of the
    # source, so that a long source is never cut by the limit; at most what
    # fits into memory. It is no musical parameter: near it nothing is
    # repeated or recalled any more, so that the rest of the source is heard.
    safeN = round(max(maximum_duration_s, maximum_times_the_source * usedN / sampleRate) * sampleRate)
    .memory = floor(maxCells / (nOut * (1 + if cOutput = 1 then 0 else nVoi fi)))
    if safeN > .memory
        safeN = .memory
        safeWhy$ = "memory"
    else
        safeWhy$ = "Maximum_duration_s, Maximum_times_the_source"
    endif
    covered = 0
    promised = if source_coverage > 1 and progression > 1 then 1 else 0 fi
    # time that the plan may use
    longN = if progression = 2 or (progression = 4 and promised) then safeN else targetN fi
    # cost of a plain pass, added up over two rounds of the source
    plain# = zero#(2 * nU + 1)
    for .i to 2 * nU
        .k = (.i - 1) mod nU + 1
        @overlap: uL#[.k]
        plain#[.i + 1] = plain#[.i] + uL#[.k] - overlap.r
    endfor

    land# = zero#(nLand)
    arr## = zero##(nVoi, nLand)
    dep## = zero##(nVoi, nLand)
    for .v to nVoi
        vStart#[.v] = round((.v - 1) * voice_start_spread * nU / nVoi) mod nU
        vAbs#[.v] = vStart#[.v]
        vGoal#[.v] = vStart#[.v] + nU
        vDir#[.v] = if .v mod 2 = 1 then 1 else -1 fi
        vSide#[.v] = vDir#[.v]
        vForce#[.v] = -1
        vLm#[.v] = 1
        if ring
            vHome#[.v] = -1 + (2 * .v - 1) / nVoi
        elsif nVoi > 1
            vHome#[.v] = -1 + 2 * (.v - 1) / (nVoi - 1)
        endif
    endfor
    if source_coverage = 2 and progression > 1
        # shares: every voice goes to the place where the next one starts
        for .v to nVoi
            vGoal#[.v] = if .v < nVoi then vStart#[.v + 1] else nU fi
            if vGoal#[.v] <= vStart#[.v]
                # more voices than units: nothing is left for this one
                vDone#[.v] = 1
                vComp#[.v] = 1
            endif
        endfor
    endif
    if voice_positions$ <> "auto" and voice_positions$ <> ""
        @numbers: voice_positions$, "Voice positions"
        for .v to nVoi
            vHome#[.v] = max(-1, min(1, numbers.v#[min(.v, numbers.n)]))
        endfor
    endif
    if reunion > 1
        for .j to nLand
            land#[.j] = round(.j * nU / (nLand + 1))
            for .v to nVoi
                if vStart#[.v] > land#[.j] or (source_coverage = 2 and vGoal#[.v] <= land#[.j])
                    arr##[.v, .j] = -1
                endif
            endfor
        endfor
        if nVoi = 1
            @note: "A reunion needs two voices or more"
        endif
    endif

    # a canon voice enters with the event (v - 1) * delay + 1 of voice 1
    vAsleep# = zero#(nVoi)
    if voice_relationship = 8
        for .v from 2 to nVoi
            vAsleep#[.v] = (.v - 1) * canon_delay + 1
        endfor
    endif

    .go = 1
    while .go
        .who = 0
        if vDone#[1]
            # a canon that is longer than voice 1 still gets its entry
            for .v from 2 to nVoi
                if vAsleep#[.v] > 0 and promised
                    vAsleep#[.v] = 0
                    vT#[.v] = vEnd#[1]
                    vEnd#[.v] = vEnd#[1]
                    @note: "Voice " + string$(.v) + " enters after the end of voice 1, which has fewer events than the canon delay"
                endif
            endfor
        endif
        for .v to nVoi
            if vDone#[.v] = 0 and vAsleep#[.v] = 0
                if .who = 0
                    .who = .v
                elsif vT#[.v] < vT#[.who]
                    .who = .v
                endif
            endif
        endfor
        if .who = 0
            .go = 0
        else
            @step: .who
        endif
    endwhile
    for .v from 2 to nVoi
        if vAsleep#[.v] > 0
            @note: "Voice " + string$(.v) + " never entered: voice 1 made fewer events than the canon delay"
        endif
    endfor

    # length of the output
    outSamples = 0
    for .i to nEv
        outSamples = max(outSamples, eOn#[.i] + eL#[.i])
    endfor
    if ending = 1 and progression <> 2
        if promised = 0
            outSamples = min(outSamples, targetN)
        elsif progression = 4
            # not before the source is complete in every voice
            outSamples = min(outSamples, max(targetN, max(vCompT#)))
        endif
    endif
endproc

# ============================================================
# FORM: u = elapsed output time / target duration. With an emergent duration
# the end is not known: there u = progress of the voice through its part of
# the source.
# ============================================================
procedure formAt: .v, .t
    fu = max(0, min(1, .t / targetN))
    if progression = 2
        fu = max(0, min(1, (vAbs#[.v] - vStart#[.v]) / (vGoal#[.v] - vStart#[.v])))
    endif
    fUp = 0
    fP = 1
    fFat = 1
    fAtt = 1
    fRec = 1
    fAge = 1
    fVar = 1
    fExt = 1
    fCopy = 0
    fLev = 0
    .w = sin(pi * fu)
    if cTraj = 2
        fUp = 0.9 * fu
        fFat = 1 - fu
    elsif cTraj = 3
        fUp = 0.9 * (1 - fu)
        fFat = 0.2 + 2 * fu
        fP = 1 - 0.8 * fu
    elsif cTraj = 4
        fUp = 0.95 * .w ^ 2
        fFat = 1 - .w
        fAtt = 0.5 + 1.5 * .w
        fRec = 1 - .w
    elsif cTraj = 7
        fRec = 2 * fu
        fAge = 0.1 + 0.9 * fu
    elsif cTraj = 8
        fRec = 2 * (1 - fu)
        fAge = 0.1 + 0.9 * (1 - fu)
        fUp = 0.7 * fu
    elsif cTraj = 9
        fCopy = fu
    elsif cTraj = 10
        fCopy = 1 - fu
    elsif cTraj = 11
        fUp = 0.7 * .w
        fVar = .w
        fRec = 1.5 * .w
    elsif cTraj = 12
        fExt = 1 - fu
    elsif cTraj = 13
        fExt = fu
    elsif cTraj = 14
        .k = min(nSec - 1, floor(fu * nSec)) mod 4
        if .k = 1
            fUp = 0.7
            fLev = 1
            fRec = 0
        elsif .k = 2
            fP = 0.3
            fRec = 2
        elsif .k = 3
            fUp = 0.4
            fLev = -1
        endif
    endif
endproc

# level of the object that is repeated: 0 unit, -1 group, -2 group of
# groups, +1 half, +2 quarter ...
procedure levelAt: .v, .u
    .span = coarse_levels + fine_levels
    .r = 0
    if repetition_scale = 2
        .r = -coarse_levels + min(.span, floor((.span + 1) * fu))
    elsif repetition_scale = 3
        .r = fine_levels - min(.span, floor((.span + 1) * fu))
    elsif repetition_scale = 4
        .r = -coarse_levels + min(.span, floor((.span + 1) * (1 - abs(2 * fu - 1))))
    elsif repetition_scale = 5
        # stable material in groups, changing material in parts
        .r = -coarse_levels + min(.span, floor((.span + 1) * uRnov#[.u]))
    elsif repetition_scale = 6
        .k = (min(nSec - 1, floor(fu * nSec)) + .v - 1) mod 4
        .r = if .k = 0 then 0 else if .k = 1 then fine_levels else if .k = 2 then -coarse_levels else ceiling(fine_levels / 2) fi fi fi
    endif
    .r = max(-3, min(6, .r + scale_level + vScale#[.v] + fLev))
endproc

# mean local probability of the units of the present object
procedure localProbability: .v
    .s = 0
    for .i from vU#[.v] to vU#[.v] + vTake#[.v] - 1
        .s = .s + uP#[.i]
    endfor
    .p = min(1, .s / vTake#[.v] * fP)
    .p = .p + max(0, 0.95 - .p) * fUp
endproc

# ============================================================
# ONE STEP OF ONE VOICE: decide, then present
# ============================================================
procedure step: .v
    .t = vT#[.v]
    .j = vN#[.v] + 1
    dP = undefined
    dAtt = 0
    dFat = 1
    dWhy = 0
    dUnit = 0
    dRef = 0
    dAge = undefined
    @formAt: .v, .t
    # units that this voice has not presented yet
    dOwed = if promised and .j > 1 then if vAbs#[.v] + vTake#[.v] < vGoal#[.v] then 1 else 0 fi else 0 fi
    .late = if .t >= longN then 1 else 0 fi
    if progression = 4 and promised and dOwed = 0 and .t >= targetN
        .late = 1
    endif
    .extend = 0
    if .late and dOwed and at_the_limit = 1
        # only plain advances are left, and there is an end to them
        .late = 0
        .extend = 1
        nExtended = nExtended + 1
    elsif .late and dOwed
        stopWhy$ = "stopped at the " + if progression = 3 then "target duration" else "safety limit" fi + " (At_the_limit)"
    endif
    if .late and progression > 1 and .j > 1 and vComp#[.v] = 0
        if vAbs#[.v] + vTake#[.v] >= vGoal#[.v]
            # released after its last unit: this voice is complete
            vComp#[.v] = 1
            vCompT#[.v] = vEnd#[.v]
        endif
    endif
    if .late and ending < 3
        vDone#[.v] = 1
    elsif .t >= 2 * longN and .extend = 0
        vDone#[.v] = 1
        @note: "Voice " + string$(.v) + " was stopped in a repetition run at twice the target duration"
    elsif .j > maxPerVoice
        @stop: "Voice " + string$(.v) + " needs more than " + string$(maxPerVoice) + " events. Use a shorter target, a smaller overlap or longer units."
    elsif .j = 1
        dOp = 1
        @presentNext: .v, .t, 0
    else
        @decide: .v, .t, .j
        if .late and dOp <> 2
            vDone#[.v] = 1
        elsif dOp = 2
            @presentAgain: .v, .t
        elsif dOp = 3
            @presentRecall: .v, .t
        elsif dOp = 5
            nReturn = nReturn + 1
            vLeave#[.v] = 1
            eventAt = .t
            @place: .v, 2
            @emit: .v, 5, vObA#[.v], vObL#[.v], 0
        else
            .n = vAbs#[.v] + vTake#[.v]
            .end = vGoal#[.v]
            if progression > 1 and .n >= .end and vComp#[.v] = 0
                vComp#[.v] = 1
                vCompT#[.v] = vEnd#[.v]
            endif
            .others = 0
            for .w to nVoi
                if .w <> .v and vDone#[.w] = 0 and vComp#[.w] = 0
                    .others = 1
                endif
            endfor
            if .n >= .end and (progression = 4 or (progression > 1 and completed_voices = 2 and .others))
                # terminal persistence: to the target, or for the other voices
                dOp = 2
                dWhy = 8
                vRec#[.v] = 0
                nTerminal = nTerminal + 1
                @presentAgain: .v, .t
            elsif progression > 1 and .n >= .end
                if vRec#[.v] = 0
                    @closeRun: .v, .t
                endif
                vDone#[.v] = 1
            else
                @presentNext: .v, .t, vTake#[.v]
            endif
        endif
    endif
endproc

# dOp: 1 advance, 2 repeat, 3 recall, 4 resume, 5 return to the whole
# dWhy, the reason: 0 probability, 1 waiting for a reunion, 2 minimum
# persistence, 3 maximum, 4 bounded progression, 5 recalled run length,
# 6 voice relationship, 7 release or freeze, 8 last unit
procedure decide: .v, .t, .j
    .decided = 0
    .rep = 0
    .k = vK#[.v]

    # --- release: one more presentation must leave room for the plain rest
    #     of the source, in time and in number of events ---
    .tight = 0
    if progression = 3 or (progression > 1 and dOwed) or progression = 2
        .next = vAbs#[.v] + vTake#[.v]
        .rest = plain#[max(.next, vGoal#[.v]) + 1] - plain#[.next + 1]
        if .t + .rest + 1.5 * vObL#[.v] >= longN
            .tight = 1
        elsif vGoal#[.v] - .next + 8 >= maxPerVoice - .j
            .tight = 1
        endif
    endif
    if .tight
        if progression = 3
            nBounded = nBounded + 1
        else
            nEmergency = nEmergency + 1
        endif
        .l = vLm#[.v]
        if reunion > 1 and .l <= nLand
            if land#[.l] >= vAbs#[.v] and land#[.l] < vAbs#[.v] + vTake#[.v]
                vLm#[.v] = .l + 1
            endif
        endif
        # what would have been recalled or repeated here is given up
        dOp = if vRec#[.v] then 4 else 1 fi
        dWhy = 4
        dP = 0
    elsif vRec#[.v]
        # --- inside a recall: some repetitions, then resume ---
        @chance: .v, 1, .j
        dP = repetition_within_recall
        if vRecK#[.v] < maximum_within_recall and chance.r < repetition_within_recall
            dOp = 2
        else
            dOp = 4
        endif
    else
        if vLeave#[.v]
            .decided = 1
        endif

        # --- reunion at a landmark ---
        .l = vLm#[.v]
        .free = 0
        if reunion > 1 and .decided = 0 and .l <= nLand
            if land#[.l] >= vAbs#[.v] and land#[.l] < vAbs#[.v] + vTake#[.v]
                .decided = 1
                dWhy = 1
                .rep = 0
                for .w to nVoi
                    if arr##[.w, .l] = 0 and vDone#[.w] = 0
                        .rep = 1
                    endif
                endfor
                if .rep
                    nWait = nWait + 1
                else
                    dep##[.v, .l] = .t + 1
                    vLm#[.v] = .l + 1
                    .free = 1
                endif
            endif
        endif

        # --- state of the run ---
        @localProbability: .v
        .p0 = localProbability.p
        .first = vRunK#[.v]
        .sec = max(0, .t - vRunOn#[.v] - .first) / sampleRate
        .x = if dynamics_measured_in = 1 then .k else .sec fi
        .att = 0
        .fat = 1
        .p = .p0
        .full = 0
        if cDyn = 2
            .fat = exp(-fatigue_strength * fFat * .x)
            .p = .p0 * .fat
        elsif cDyn = 3 or cDyn = 4
            .r = attraction_strength * fAtt
            .att = 1 - exp(-.r * .x)
            .p = .p0 + max(0, 0.97 - .p0) * .att
            .full = if .att >= saturation_threshold - 1e-9 then 1 else 0 fi
            if cDyn = 4 and .r > 0
                .xs = -ln(1 - saturation_threshold) / .r
                .fat = exp(-fatigue_strength * fFat * max(0, .x - .xs))
                .p = .p * .fat
                .full = 0
            endif
        endif
        .p = .p * (1 - vRefr#[.v])
        if dynamics_measured_in = 2 and .p < 1
            # the law now speaks of staying another 0.25 s, not of one more
            # event: short units decide more often, each time for less time
            .p = .p ^ (max(1, .first) / sampleRate / 0.25)
        endif
        if reunion = 3 and nVoi > 1
            # a late voice is released, the more the further it is behind
            .p = .p * max(0, 1 - (max(vAbs#) - vAbs#[.v]) / 4)
        endif
        if voice_relationship = 5
            .p = .p * 0.5 ^ (.v - 1)
        elsif voice_relationship = 7 and nVoi > 1
            .p = if floor(.t / sampleRate / dialogue_phrase_s) mod nVoi = .v - 1 then .p + max(0, 0.9 - .p) * 0.8 else .p * 0.15 fi
        endif
        dP = .p
        dAtt = .att
        dFat = .fat

        if .decided = 0 and minimum_persistence_s > 0
            if (.t - vRunOn#[.v]) / sampleRate < minimum_persistence_s
                .decided = 1
                .rep = 1
                dWhy = 2
                nForcedRep = nForcedRep + 1
            endif
        endif
        if .decided = 0 and maximum_repetitions > 0 and .k >= maximum_repetitions
            .decided = 1
            .rep = 0
            dWhy = 3
            nForcedAdv = nForcedAdv + 1
        endif
        if .decided = 0 and vForce#[.v] >= 0
            .decided = 1
            .rep = if .k + 1 < vForce#[.v] then 1 else 0 fi
            dWhy = 5
        endif

        # --- relationships that read another voice ---
        if .decided = 0 and .v > 1
            if voice_relationship = 1 or voice_relationship = 8
                # the decision with the same number in voice 1, if it exists
                if .j <= vN#[1]
                    .o = eOp#[evAt##[1, .j]]
                    .decided = 1
                    .rep = if .o = 2 then 1 else 0 fi
                    dWhy = 6
                endif
            elsif voice_relationship = 3 and vDone#[.v - 1] = 0
                .decided = 1
                .rep = if vOp#[.v - 1] = 2 then 0 else 1 fi
                dWhy = 6
            elsif voice_relationship = 4 and (vDone#[.v - 1] = 0 or .j - 1 <= vN#[.v - 1])
                .decided = 1
                dWhy = 6
                if .j = 2
                    .rep = 1
                else
                    .n = min(.j - 1, vN#[.v - 1])
                    .rep = if eOp#[evAt##[.v - 1, .n]] = 2 then 1 else 0 fi
                endif
            endif
        endif
        if .decided = 0 and voice_relationship = 6 and nVoi > 1
            # one common series of occasions, given to the voices in turn
            @chance: 1, 1, .j
            .decided = 1
            dWhy = 6
            dP = cProb * fP + max(0, 0.95 - cProb * fP) * fUp
            if chance.r < dP
                vPing#[.v] = vPing#[.v] + 1
                .rep = if (vPing#[.v] - 1) mod nVoi = .v - 1 then 1 else 0 fi
            endif
        endif
        if .decided = 0 and .v > 1 and fCopy > 0 and vDone#[1] = 0
            @chance: .v, 5, .j
            if chance.r < fCopy
                .decided = 1
                .rep = if vOp#[1] = 2 then 1 else 0 fi
                dWhy = 6
            endif
        endif

        # --- freeze, release, probability ---
        if .decided = 0 and cDyn = 5 and .k >= 1
            .decided = 1
            dWhy = 7
            .rep = if .sec < freeze_duration_s then 1 else 0 fi
            if .rep = 0
                nRelease = nRelease + 1
                vJust#[.v] = 1
            endif
        endif
        if .decided = 0 and .full
            nSatur = nSatur + 1
            @chance: .v, 4, .j
            if chance.r < release_probability
                .decided = 1
                .rep = 0
                dWhy = 7
                nRelease = nRelease + 1
                vJust#[.v] = 1
            endif
        endif
        if .decided = 0
            @chance: .v, 1, .j
            .rep = if chance.r < .p then 1 else 0 fi
            if .rep = 0 and cDyn = 4 and .fat < 1
                # left during exhaustion: also a release
                nRelease = nRelease + 1
                vJust#[.v] = 1
            endif
        endif

        if .rep
            dOp = 2
        else
            dOp = 1
            .part = if vN#[.v] > 0 then eL#[evAt##[.v, vN#[.v]]] else 0 fi
            if vLev#[.v] > 0 and return_to_parent and .k >= 1 and vLeave#[.v] = 0 and .free = 0 and .part < vObL#[.v]
                dOp = 5
            elsif cMem > 0 and .free = 0
                .pr = min(1, cMem * recall_probability * fRec)
                @chance: if voice_relationship = 1 then 1 else .v fi, 2, .j
                if chance.r < .pr
                    @remember: .v, .t, .j
                    if remember.u > 0
                        if recalled_content = 2
                            nPattern = nPattern + 1
                            vForce#[.v] = -2 - max(1, hRun#[(remember.w - 1) * nU + remember.u])
                        else
                            dOp = 3
                        endif
                    else
                        nNoMemory = nNoMemory + 1
                    endif
                endif
            endif
        endif
    endif
endproc

# ============================================================
# MEMORY: choose a unit that was heard before
# ============================================================
procedure remember: .v, .t, .j
    .u = 0
    .n = 0
    .cu# = zero#(memory_capacity * nVoi)
    .cw# = zero#(memory_capacity * nVoi)
    .cs# = zero#(memory_capacity * nVoi)
    .ca# = zero#(memory_capacity * nVoi)
    .now = vU#[.v]
    .from = if memory_scope = 2 then 1 else .v fi
    .to = if memory_scope = 2 then nVoi else .v fi
    for .w from .from to .to
        for .m to vMemN#[.w]
            .x = memU##[.w, .m]
            .h = (.w - 1) * nU + .x
            .age = (.t - hLast#[.h]) / sampleRate
            .can = if .age >= minimum_recall_age_s and .age <= maximum_recall_age_s * fAge then 1 else 0 fi
            if .x >= .now and .x < .now + vTake#[.v]
                .can = 0
            endif
            if recall_selection = 7 and uAnc#[.x] = 0
                .can = 0
            endif
            if .can
                .n = .n + 1
                .cu#[.n] = .x
                .cw#[.n] = .w
                .ca#[.n] = .age
                if recall_selection = 1
                    .s = -.age
                elsif recall_selection = 2
                    .s = .age
                elsif recall_selection = 3 or recall_selection = 4
                    .s = abs(uRdb#[.x] - uRdb#[.now]) + abs(uRnov#[.x] - uRnov#[.now]) + abs(uRasym#[.x] - uRasym#[.now]) + abs(uRbri#[.x] - uRbri#[.now]) + abs(uRlen#[.x] - uRlen#[.now])
                    if recall_selection = 3
                        .s = -.s
                    endif
                elsif recall_selection = 5
                    .s = hTime#[.h]
                elsif recall_selection = 6
                    .s = -hN#[.h]
                else
                    .s = uDist#[.x]
                endif
                .cs#[.n] = .s
            endif
        endfor
    endfor
    if .n > 0
        .s# = part#(.cs#, 1, .n)
        .lo = min(.s#)
        .hi = max(.s#)
        .sum = 0
        for .i to .n
            .q = if .hi > .lo then (.cs#[.i] - .lo) / (.hi - .lo) else 0 fi
            .s#[.i] = exp(5 * .q) * exp(-min(500, .ca#[.i] / memory_duration_s))
            .sum = .sum + .s#[.i]
        endfor
        @chance: if voice_relationship = 1 then 1 else .v fi, 3, .j
        .r = chance.r * .sum
        .acc = 0
        for .i to .n
            .acc = .acc + .s#[.i]
            if .u = 0 and (.acc >= .r or .i = .n)
                .u = .cu#[.i]
                .w = .cw#[.i]
                .age = .ca#[.i]
            endif
        endfor
        if .u > 0
            dUnit = .u
            dVoice = .w
            dAge = .age
            dRef = hEv#[(.w - 1) * nU + .u]
        endif
    endif
endproc

# ============================================================
# PRESENT: the four kinds of events
# ============================================================
procedure closeRun: .v, .t
    # the run of the present object is over: its persistence is remembered
    if vK#[.v] >= 0 and vN#[.v] > 0
        nRuns = nRuns + 1
        runEv#[nRuns] = vK#[.v] + 1
        runSec#[nRuns] = (.t - vRunOn#[.v]) / sampleRate
        for .i from vU#[.v] to vU#[.v] + vTake#[.v] - 1
            .h = (.v - 1) * nU + .i
            hRun#[.h] = vK#[.v] + 1
            hTime#[.h] = hTime#[.h] + (.t - vRunOn#[.v]) / sampleRate
        endfor
    endif
endproc

# advance (or resume): .by units further
procedure presentNext: .v, .t, .by
    if .by > 0 and vRec#[.v] = 0
        @closeRun: .v, .t
    endif
    .op = if vRec#[.v] then 4 else 1 fi
    if .op = 4
        nResume = nResume + 1
    else
        nAdv = nAdv + 1
    endif
    .hadRun = vK#[.v]
    vRec#[.v] = 0
    vAbs#[.v] = vAbs#[.v] + .by
    .u = vAbs#[.v] mod nU + 1
    @levelAt: .v, .u
    .lev = levelAt.r
    .take = 1
    if .lev < 0
        .take = group_size ^ (-.lev)
        .left = vGoal#[.v] - vAbs#[.v]
        if progression = 1
            .left = nU
        endif
        while .take > 1 and ((.u - 1) mod .take <> 0 or .u + .take - 1 > nU or .take > .left)
            .take = .take / group_size
            .lev = .lev + 1
        endwhile
    endif
    vU#[.v] = .u
    vTake#[.v] = .take
    vLev#[.v] = .lev
    vObA#[.v] = uA#[.u]
    vObL#[.v] = uA#[.u + .take - 1] + uL#[.u + .take - 1] - uA#[.u]
    vK#[.v] = 0
    vLeave#[.v] = 0
    # after a release the tendency to repeat comes back step by step
    if vJust#[.v]
        vRefr#[.v] = 1
        vJust#[.v] = 0
    else
        vRefr#[.v] = if vRefr#[.v] > 0.02 then vRefr#[.v] / 2 else 0 fi
    endif
    # a recalled run length starts to work with the next object
    vForce#[.v] = if vForce#[.v] <= -2 then -2 - vForce#[.v] else -1 fi
    eventAt = .t
    @place: .v, if .by = 0 then 0 else 1 fi
    @emit: .v, .op, vObA#[.v], vObL#[.v], 0
    vRunOn#[.v] = eOn#[nEv]
    vRunK#[.v] = vT#[.v] - eOn#[nEv]
    vRunX#[.v] = vX#[.v]
    # landmarks reached
    if reunion > 1
        for .l to nLand
            if arr##[.v, .l] = 0 and land#[.l] < vAbs#[.v] + .take
                arr##[.v, .l] = eOn#[nEv] + 1
            endif
        endfor
    endif
endproc

procedure presentAgain: .v, .t
    nRep = nRep + 1
    if vRec#[.v]
        vRecK#[.v] = vRecK#[.v] + 1
        .k = vRecK#[.v]
        .a = uA#[vRecU#[.v]]
        .l = uA#[vRecU#[.v] + vRecN#[.v] - 1] + uL#[vRecU#[.v] + vRecN#[.v] - 1] - .a
        .lev = 0
    else
        vK#[.v] = vK#[.v] + 1
        .k = vK#[.v]
        .a = vObA#[.v]
        .l = vObL#[.v]
        .lev = vLev#[.v]
    endif
    if .lev > 0
        # the part of the unit that contains its strongest moment
        .parts = 2 ^ .lev
        .min = max(2, round(minimum_fragment_ms / 1000 * sampleRate))
        while .parts > 1 and .l / .parts < .min
            .parts = .parts / 2
        endwhile
        .q = floor((uFoc#[vU#[.v]] - .a) / .l * .parts + 1e-9)
        .q = max(0, min(.parts - 1, .q))
        .b = round(.q * .l / .parts)
        .e = round((.q + 1) * .l / .parts)
        .a = .a + .b
        .l = .e - .b
    endif
    .s = cVar * fVar
    if vRec#[.v] and vary_recalled_units = 0
        .s = 0
    endif
    eventAt = .t
    @place: .v, 2
    @varied: .v, 2, .a, .l, .k, .s
endproc

procedure presentRecall: .v, .t
    nRecall = nRecall + 1
    @closeRun: .v, .t
    # the run is closed now; it must not be closed again at the resume
    vRec#[.v] = 1
    vRecK#[.v] = 0
    .u = dUnit
    .n = 1
    if recalled_size = 2
        # the group of the unit, if all of it was heard
        .g = floor((.u - 1) / group_size) * group_size + 1
        .z = min(nU, .g + group_size - 1)
        .all = 1
        for .i from .g to .z
            if hN#[(dVoice - 1) * nU + .i] = 0
                .all = 0
            endif
        endfor
        if .all
            .u = .g
            .n = .z - .g + 1
        endif
    endif
    vRecU#[.v] = .u
    vRecN#[.v] = .n
    if recalled_content = 3
        vForce#[.v] = -2 - max(1, hRun#[(dVoice - 1) * nU + dUnit])
        nPattern = nPattern + 1
    endif
    eventAt = .t
    @place: .v, 3
    .l = uA#[.u + .n - 1] + uL#[.u + .n - 1] - uA#[.u]
    @varied: .v, 3, uA#[.u], .l, 2, if vary_recalled_units then cVar * fVar else 0 fi
    vRunX#[.v] = vX#[.v]
endproc

# ============================================================
# STRUCTURAL VARIATION of the interval (.a, .l) in repetition .k with
# strength .s. At 0 the interval is exact. The interval stays inside.
# ============================================================
procedure varied: .v, .op, .a, .l, .k, .s
    .min = min(.l, max(2, round(minimum_fragment_ms / 1000 * sampleRate)))
    .b = 0
    .len = .l
    .foc = uFoc#[if .op = 3 or vRec#[.v] then vRecU#[.v] else vU#[.v] fi] - .a
    .foc = max(0, min(.l - 1, .foc))
    .pieces = 1
    if .s > 0 and variation > 1
        if variation = 2
            # smaller and smaller, from the beginning
            .len = max(.min, round(.l * (1 - 0.5 * .s) ^ .k))
        elsif variation = 3
            # from a part to the whole in four repetitions
            .len = max(.min, round(.l * (1 - .s * 0.8 * max(0, 1 - (.k - 1) / 3))))
            .b = round((.l - .len) * .foc / .l)
        elsif variation = 4
            # smaller and smaller, round the strongest moment
            .len = max(.min, round(.l * (1 - 0.5 * .s) ^ .k))
            .b = round((.l - .len) * .foc / .l)
        elsif variation = 5
            # a window that wanders to the end of the unit and back
            .len = max(.min, round(.l * (1 - 0.5 * .s)))
            .w = ((.k - 1) mod 8) / 4
            .w = if .w > 1 then 2 - .w else .w fi
            .b = round((.l - .len) * .w)
        elsif variation = 6 or variation = 7
            # halves, quarters, eighths: nested parts with the strongest moment
            .deep = round(4 * .s)
            .d = if variation = 6 then min(.k, .deep) else max(0, .deep + 1 - .k) fi
            while .d > 0 and .l / 2 ^ .d < .min
                .d = .d - 1
            endwhile
            .q = min(2 ^ .d - 1, floor(.foc / .l * 2 ^ .d))
            .b = round(.q * .l / 2 ^ .d)
            .len = round((.q + 1) * .l / 2 ^ .d) - .b
        elsif variation = 8
            if .k mod 2 = 1
                .len = max(.min, round(.l * (1 - 0.75 * .s)))
                .b = round((.l - .len) * .foc / .l)
            endif
        else
            # four parts in another order, rotated further every time
            .rot = round(.s * .k) mod 4
            if .rot > 0 and .l >= 4 * max(2, .min)
                .pieces = 4
            endif
        endif
    endif
    if .len < .l or .pieces > 1
        nVaried = nVaried + 1
    endif
    if .pieces = 1
        @emit: .v, .op, .a + .b, .len, if .len < .l then variation else 0 fi
    else
        for .i from 0 to 3
            .q = (.i + .rot) mod 4
            .p1 = round(.q * .l / 4)
            .p2 = round((.q + 1) * .l / 4)
            @emit: .v, .op, .a + .p1, .p2 - .p1, 9
        endfor
    endif
endproc

# ============================================================
# EMIT: the onset follows from the end of the last event and the overlap,
# both in samples. The overlap is at most one sample less than the shorter
# of the two events, so every hop has at least one sample. Where coverage is
# promised it is at most half the shorter event: then the fade-in and the
# fade-out of an event fit side by side and none of its samples is cut off.
# ============================================================
procedure overlap: .short
    .r = max(0, min(ovN, if source_coverage > 1 then floor(.short / 2) else .short - 1 fi))
endproc

procedure emit: .v, .op, .a, .l, .var
    if vN#[.v] >= maxPerVoice
        @stop: "Voice " + string$(.v) + " needs more than " + string$(maxPerVoice) + " events. Use a shorter target, a smaller overlap or longer units."
    endif
    .ov = 0
    .on = vT#[.v]
    if vN#[.v] > 0
        @overlap: min(.l, vLast#[.v])
        .ov = overlap.r
        nOvCut = nOvCut + (.ov < ovN)
        .on = vEnd#[.v] - .ov
    endif
    nEv = nEv + 1
    vN#[.v] = vN#[.v] + 1
    evAt##[.v, vN#[.v]] = nEv
    .rec = if .op = 3 or (vRec#[.v] and .op = 2) then 1 else 0 fi
    .u = if .rec then vRecU#[.v] else vU#[.v] fi
    .n = if .rec then vRecN#[.v] else vTake#[.v] fi
    eV#[nEv] = .v
    eOp#[nEv] = .op
    eU#[nEv] = .u
    eN#[nEv] = .n
    eA#[nEv] = .a
    eL#[nEv] = .l
    eOn#[nEv] = .on
    eOv#[nEv] = .ov
    eP#[nEv] = if dP = undefined then -1 else dP fi
    eK#[nEv] = if .rec then vRecK#[.v] else vK#[.v] fi
    eAtt#[nEv] = dAtt
    eFat#[nEv] = dFat
    eAbs#[nEv] = vAbs#[.v]
    eLev#[nEv] = if .op = 2 then if .rec then 0 else vLev#[.v] fi else min(0, if .rec then 0 else vLev#[.v] fi) fi
    # share of the unit (or group) that this event contains
    .whole = if .rec then uA#[.u + .n - 1] + uL#[.u + .n - 1] - uA#[.u] else vObL#[.v] fi
    eKeep#[nEv] = if .var = 9 then 1 else .l / .whole fi
    eVar#[nEv] = .var
    eWhy#[nEv] = dWhy
    eIdx#[nEv] = .rec
    if .op = 3
        eRef#[nEv] = dRef
        eAge#[nEv] = dAge
        eRem#[nEv] = place.rem
    endif
    eX0#[nEv] = place.x0
    eX1#[nEv] = place.x1
    eGl#[nEv] = if vN#[.v] = 1 then 0 else place.from - place.x0 fi
    vX#[.v] = place.x1
    # several pieces of one presentation: the later ones stand still
    place.from = place.x1
    place.x0 = place.x1
    vLast#[.v] = .l
    vEnd#[.v] = .on + .l
    @overlap: .l
    vT#[.v] = vEnd#[.v] - overlap.r
    vOp#[.v] = .op

    # --- history of the units ---
    for .i from .u to .u + .n - 1
        .h = (.v - 1) * nU + .i
        if hN#[.h] = 0
            hX0#[.h] = eX0#[nEv]
            hX1#[.h] = eX1#[nEv]
        endif
        hN#[.h] = hN#[.h] + 1
        hLast#[.h] = .on
        hEv#[.h] = nEv
        hXl#[.h] = eX1#[nEv]
        hXs#[.h] = hXs#[.h] + eX1#[nEv]
        if .op <> 2
            @store: .v, .i
        endif
    endfor
    if .v = 1 and voice_relationship = 8
        for .w from 2 to nVoi
            if vAsleep#[.w] = vN#[1]
                vAsleep#[.w] = 0
                vT#[.w] = .on
                vEnd#[.w] = .on
            endif
        endfor
    endif
endproc

# the list of remembered units, oldest first, of limited length
procedure store: .v, .u
    .n = vMemN#[.v]
    .at = 0
    for .i to .n
        if memU##[.v, .i] = .u
            .at = .i
        endif
    endfor
    if .at = 0 and .n = memory_capacity
        .at = 1
    endif
    if .at > 0
        for .i from .at to .n - 1
            memU##[.v, .i] = memU##[.v, .i + 1]
        endfor
    else
        .n = .n + 1
        vMemN#[.v] = .n
    endif
    memU##[.v, .n] = .u
endproc

# ============================================================
# SPACE: x = -1 left, +1 right; on a ring the angle is 180 x degrees,
# clockwise from the front. An event goes from x0 to x1.
# .kind 0 first event, 1 advance, 2 repeat, 3 recall
#   state position   follows from the operation and the mode
#   coupling         x = coupling * state + (1 - coupling) * voice position
#   recall           x = memory * remembered + (1 - memory) * new place
# ============================================================
procedure place: .v, .kind
    .from = vX#[.v]
    .e = cExt * fExt
    .home = .e * vHome#[.v]
    .rem = undefined
    .x0 = .home
    .x1 = .home
    if spatial = 0
        .x0 = 0
        .x1 = 0
        .from = 0
    elsif cSpa > 3
        .k = if vRec#[.v] then vRecK#[.v] else vK#[.v] fi
        .gp = gathering_point * cExt
        if .kind = 3
            .h = (dVoice - 1) * nU + dUnit
            .f = 0.25 + 0.7548777 * nEv
            .new = .e * (2 * (.f - floor(.f)) - 1)
            .a = hX0#[.h]
            .b = hX1#[.h]
            if spatial_recall = 1
                .a = .b
            elsif spatial_recall = 2
                .b = hXl#[.h]
                .a = .b
            elsif spatial_recall = 3
                .b = hXs#[.h] / hN#[.h]
                .a = .b
            elsif spatial_recall = 4
                .b = -.b
                .a = .b
            elsif spatial_recall = 5
                .b = if .b > 0 then .b - cExt else .b + cExt fi
                .a = .b
            elsif spatial_recall = 7
                .b = .new
                .a = .b
            endif
            .rem = .b
            .x0 = spatial_memory * .a + (1 - spatial_memory) * .new
            .x1 = spatial_memory * .b + (1 - spatial_memory) * .new
        elsif .kind < 2
            # an advance goes to the place of the unit
            .f = 0.5 + 0.618034 * (vU#[.v] - 1) + 0.31 * (.v - 1)
            .x = .e * (2 * (.f - floor(.f)) - 1)
            if cSpa = 9
                # the longer the persistence was, the wider the dispersal
                .wide = if vRunX#[.v] = 0 and .kind = 0 then 0 else min(1, presentNext.hadRun / 4) fi
                if .wide > 0
                    vSide#[.v] = -vSide#[.v]
                    .x = .gp + vSide#[.v] * .e * .wide
                else
                    .x = .gp + 0.6 * (.from - .gp)
                endif
            elsif cSpa = 10
                .x = .e * (2 * (vU#[.v] - 1) / max(1, nU - 1) - 1)
                if .v mod 2 = 0
                    .x = -.x
                endif
            endif
            .x0 = spatial_coupling * .x + (1 - spatial_coupling) * .home
            .x1 = .x0
        else
            .x0 = .from
            .x = .from
            if cSpa = 5
                .s = migration_step * .e
                if abs(.from + vDir#[.v] * .s) > .e + 1e-9
                    vDir#[.v] = -vDir#[.v]
                endif
                .x = .from + vDir#[.v] * .s
            elsif cSpa = 6 and .e > 0
                .x = .e * sin(arcsin(max(-1, min(1, vRunX#[.v] / .e))) + 2 * pi * .k / orbit_length)
            elsif cSpa = 7
                .x = .e * min(1, .k / 6) * if .k mod 2 = 1 then vDir#[.v] else -vDir#[.v] fi
            elsif cSpa = 8
                .x = .gp + (vRunX#[.v] - .gp) * 0.6 ^ .k
            elsif cSpa = 9
                .x = .gp
            endif
            if cSpa >= 5 and cSpa <= 9
                .x1 = spatial_coupling * .x + (1 - spatial_coupling) * .home
            else
                .x1 = .x
            endif
        endif
        .x0 = max(-1, min(1, .x0))
        .x1 = max(-1, min(1, .x1))
    endif
endproc

# ============================================================
# JOINS. A crossfade lasts as long as the overlap, but it must be finished
# when the next one begins. After its fade-out an event is silent.
# ============================================================
procedure planJoins
    fIn# = zero#(nEv)
    fOut# = zero#(nEv)
    sound# = zero#(nEv)
    nShort = 0
    ovSum = 0
    ovMax = 0
    nJoin = 0
    for .v to nVoi
        for .k to vN#[.v]
            .i = evAt##[.v, .k]
            sound#[.i] = eL#[.i]
            if .k > 1
                .p = evAt##[.v, .k - 1]
                if joins <= 2
                    .f = eOv#[.i]
                    if .k < vN#[.v]
                        .f = min(.f, eOn#[evAt##[.v, .k + 1]] - eOn#[.i])
                    endif
                    if .f < eOv#[.i]
                        nShort = nShort + 1
                    endif
                    fIn#[.i] = .f
                    fOut#[.p] = .f
                    sound#[.p] = eOn#[.i] + .f - eOn#[.p]
                    ovSum = ovSum + eOv#[.i]
                    ovMax = max(ovMax, eOv#[.i])
                    nJoin = nJoin + 1
                elsif joins = 3
                    if eA#[.p] + eL#[.p] <> eA#[.i]
                        fOut#[.p] = min(fadeN, floor(eL#[.p] / 2))
                        fIn#[.i] = min(fadeN, floor(eL#[.i] / 2))
                    endif
                endif
            endif
        endfor
        if vN#[.v] > 0
            # an end inside the output, in the middle of the source
            .i = evAt##[.v, vN#[.v]]
            if joins < 4 and eOn#[.i] + eL#[.i] <= outSamples and eA#[.i] + eL#[.i] < nSrc
                .n = if joins = 3 then fadeN else ovN fi
                fOut#[.i] = min(.n, floor((eL#[.i] - fIn#[.i]) / 2))
            endif
        endif
    endfor
endproc

# ============================================================
# RENDER
# ============================================================
procedure render
    .cells = outSamples * nOut * (1 + if cOutput = 1 then 0 else nVoi fi)
    if .cells > maxCells
        @stop: "The output would need " + fixed$(.cells * 8 / 1e9, 1) + " GB. Use a shorter target, fewer voices or only the mix."
    endif
    voiceGain = if perChannel then 1 / sqrt(ceiling(nVoi / nOut)) else 1 / sqrt(nVoi) fi
    rG## = zero##(nCh, nOut)
    glideN = max(1, round(glide_ms / 1000 * sampleRate))
    .base$ = origName$ + suffix$
    mixOut = Create Sound from formula: "mix", nOut, 0, outSamples / sampleRate, sampleRate, "0"
    for .v to nVoi
        target = mixOut
        if cOutput > 1
            stem[.v] = Create Sound from formula: "voice", nOut, 0, outSamples / sampleRate, sampleRate, "0"
            Rename: .base$ + "_voice" + string$(.v)
            target = stem[.v]
        endif
        selectObject: target
        for .k to vN#[.v]
            .i = evAt##[.v, .k]
            if eOn#[.i] < outSamples
                @renderEvent: .i
            endif
        endfor
        if cOutput > 1
            selectObject: mixOut
            .id = stem[.v]
            Formula: "self + object[render.id, row, col]"
        endif
    endfor
    selectObject: mixOut
    peakBefore = Get absolute extremum: 0, 0, "None"
    globalGain = 1
    if peakBefore > 0
        # a source that already reaches full scale is not turned down
        if gain_policy = 2 and peakBefore > max(0.99, sourcePeak) + 1e-9
            globalGain = max(0.99, min(1, sourcePeak)) / peakBefore
        elsif gain_policy = 3
            globalGain = target_peak / peakBefore
        endif
    endif
    if globalGain <> 1
        Formula: "self * globalGain"
        if cOutput > 1
            for .v to nVoi
                selectObject: stem[.v]
                Formula: "self * globalGain"
            endfor
        endif
    endif
    peakAfter = peakBefore * globalGain
    if peakAfter > 1
        @note: "The peak is above 1, so playback and integer files will clip"
    endif
    selectObject: mixOut
    Rename: .base$
    if cOutput <> 3
        nResult = 1
        result[1] = mixOut
    endif
    if cOutput > 1
        for .v to nVoi
            nResult = nResult + 1
            result[nResult] = stem[.v]
        endfor
    endif
endproc

procedure stillGains: .c, .x
    for .r to nOut
        if ring
            .d = min(1, abs((.x * nOut / 2 + 1.5 - .r + nOut / 2) mod nOut - nOut / 2))
        else
            .d = abs((max(-1, min(1, .x)) + 1) / 2 - .r + 1)
        endif
        rG##[.c, .r] = if .d >= 1 then 0 else cos(pi / 2 * .d) fi
    endfor
endproc

procedure renderEvent: .i
    rOn = eOn#[.i]
    rLen = eL#[.i]
    rK = eA#[.i] - rOn
    .c1 = 1
    .c2 = nOut
    .amp$ = if voiceGain < 1 then "voiceGain * " else "" fi
    if perChannel
        .c1 = (eV#[.i] - 1) mod nOut + 1
        .c2 = .c1
        rCh = (eV#[.i] - 1) mod nCh + 1
        .sig$ = .amp$ + "object[src, rCh, col + rK]"
    elsif direct
        .sig$ = .amp$ + "object[src, row, col + rK]"
    else
        rX0 = eX0#[.i]
        rD = eX1#[.i] - eX0#[.i]
        rGl = eGl#[.i]
        .x$ = "rX0"
        .still = 1
        if abs(rD) > 1e-12
            .x$ = .x$ + " + rD * max(0, min(1, (col - rOn - 0.5) / rLen))"
            .still = 0
        endif
        if abs(rGl) > 1e-12
            rGn = max(1, min(glideN, floor(rLen / 2)))
            .x$ = .x$ + " + rGl * (0.5 + 0.5 * cos(pi * max(0, min(1, (col - rOn - 0.5) / rGn))))"
            .still = 0
        endif
        .sig$ = ""
        for .c to nCh
            .pos$ = .x$
            if chOff#[.c] <> 0
                .pos$ = .x$ + " + (" + string$(chOff#[.c]) + ")"
            endif
            if .still
                @stillGains: .c, rX0 + chOff#[.c]
                .g$ = "rG##[" + string$(.c) + ", row]"
            elsif ring
                .g$ = "cos(pi / 2 * min(1, abs(((" + .pos$ + ") * nOut / 2 + 1.5 - row + nOut / 2) mod nOut - nOut / 2)))"
            else
                .g$ = "cos(pi / 2 * abs((max(-1, min(1, " + .pos$ + ")) + 1) / 2 - row + 1))"
            endif
            .sig$ = .sig$ + if .c > 1 then " + " else "" fi + "object[src, " + string$(.c) + ", col + rK] * " + .g$
        endfor
        .sig$ = .amp$ + "(" + .sig$ + ")"
    endif
    .from = rOn
    .to = rOn + sound#[.i]
    if fIn#[.i] > 0
        rW = fIn#[.i]
        rA = rOn
        .r$ = if joins = 2 then "sin(pi / 2 * (col - rA - 0.5) / rW)" else "(0.5 - 0.5 * cos(pi * (col - rA - 0.5) / rW))" fi
        @part: rA, rA + rW, .c1, .c2, .r$ + " * " + .sig$
        .from = rA + rW
    endif
    if fOut#[.i] > 0
        rW = fOut#[.i]
        rA = .to - rW
        .r$ = if joins = 2 then "cos(pi / 2 * (col - rA - 0.5) / rW)" else "(0.5 + 0.5 * cos(pi * (col - rA - 0.5) / rW))" fi
        @part: rA, rA + rW, .c1, .c2, .r$ + " * " + .sig$
        .to = rA
    endif
    @part: .from, .to, .c1, .c2, .sig$
endproc

procedure part: .a, .b, .c1, .c2, .f$
    .b = min(.b, outSamples)
    if .b > .a
        Formula (part): .a / sampleRate, .b / sampleRate, .c1, .c2, "self + " + .f$
    endif
endproc

# ============================================================
# MEASURE the finished plan
# ============================================================
procedure toBins: .a, .b, .op, .len, .x
    .k = min(nBin, floor(.a / binW) + 1)
    while .k <= nBin and .a < .b
        .z = if .k = nBin then .b else min(.b, .k * binW) fi
        .d = .z - .a
        bDur#[.k] = bDur#[.k] + .d
        bLen#[.k] = bLen#[.k] + .d * .len
        if .op = 2 or .op = 5
            bRep#[.k] = bRep#[.k] + .d
        elsif .op = 3
            bRec#[.k] = bRec#[.k] + .d
        endif
        .a = .z
        .k = .k + 1
    endwhile
endproc

procedure measure
    nBin = 12
    binW = outSamples / nBin
    bDur# = zero#(nBin)
    bLen# = zero#(nBin)
    bRep# = zero#(nBin)
    bRec# = zero#(nBin)
    bAdv# = zero#(nBin)
    bComp# = zero#(nBin)
    bAgr# = zero#(nBin)
    bDisp# = zero#(nBin)
    eH# = zero#(nEv)
    timeAll = 0
    timeBack = 0
    pMin = 1
    pMax = 0
    lenMin = 1e12
    lenMax = 0
    fatMin = 1
    attMax = 0
    ageSum = 0
    ageMax = 0
    ageMin = 1e9
    nMemEv = 0
    remErr = 0
    remMax = 0
    moveSum = 0
    for .l from -3 to 6
        .q = .l + 4
        levN[.q] = 0
    endfor
    recSeen# = zero#(nU)
    for .o to 5
        tOp[.o] = 0
    endfor
    for .v to nVoi
        vBack[.v] = 0
        vAll[.v] = 0
        vUniq[.v] = 0
        for .k to vN#[.v]
            .i = evAt##[.v, .k]
            .z = if .k < vN#[.v] then eOn#[evAt##[.v, .k + 1]] else eOn#[.i] + eL#[.i] fi
            .z = min(.z, outSamples)
            eH#[.i] = max(0, .z - eOn#[.i])
            vAll[.v] = vAll[.v] + eH#[.i]
            .o = eOp#[.i]
            tOp[if eIdx#[.i] then 3 else .o fi] = tOp[if eIdx#[.i] then 3 else .o fi] + eH#[.i]
            if .o = 2 or .o = 3 or .o = 5
                vBack[.v] = vBack[.v] + eH#[.i]
            endif
            @toBins: eOn#[.i], .z, .o, eL#[.i], eX1#[.i]
            if (.o = 1 or .o = 4) and eOn#[.i] < outSamples
                .b = min(nBin, floor(eOn#[.i] / binW) + 1)
                bAdv#[.b] = bAdv#[.b] + eN#[.i]
            endif
            if eP#[.i] >= 0 and eIdx#[.i] = 0
                pMin = min(pMin, eP#[.i])
                pMax = max(pMax, eP#[.i])
            endif
            lenMin = min(lenMin, eL#[.i])
            lenMax = max(lenMax, eL#[.i])
            fatMin = min(fatMin, eFat#[.i])
            attMax = max(attMax, eAtt#[.i])
            .q = eLev#[.i] + 4
            levN[.q] = levN[.q] + 1
            if .o = 3
                nMemEv = nMemEv + 1
                ageSum = ageSum + eAge#[.i]
                ageMax = max(ageMax, eAge#[.i])
                ageMin = min(ageMin, eAge#[.i])
                recSeen#[eU#[.i]] = 1
                if spatial and eRem#[.i] <> undefined
                    remErr = remErr + abs(eX1#[.i] - eRem#[.i])
                    remMax = max(remMax, abs(eX1#[.i] - eRem#[.i]))
                endif
            endif
            if .k > 1
                moveSum = moveSum + abs(eX1#[.i] - eX1#[evAt##[.v, .k - 1]])
            endif
        endfor
        for .i to nU
            vUniq[.v] = vUniq[.v] + (hN#[(.v - 1) * nU + .i] > 0)
        endfor
        timeAll = timeAll + vAll[.v]
        timeBack = timeBack + vBack[.v]
    endfor
    resistance = if timeAll > 0 then timeBack / timeAll else 0 fi
    nDistinct = sum(recSeen#)

    @measureCoverage
    # source covered by all voices, only what sounds inside the output
    .s# = zero#(nEv)
    .z# = zero#(nEv)
    for .i to nEv
        .s#[.i] = eA#[.i]
        .z#[.i] = eA#[.i] + max(0, min(sound#[.i], outSamples - eOn#[.i]))
    endfor
    .s# = sort#(.s#)
    .z# = sort#(.z#)
    .reach = 0
    covered = 0
    for .i to nEv
        .from = max(.reach, .s#[.i])
        if .z#[.i] > .from
            covered = covered + .z#[.i] - .from
            .reach = .z#[.i]
        endif
    endfor
    nHeard = 0
    for .i to nU
        .h = 0
        for .v to nVoi
            .h = .h + hN#[(.v - 1) * nU + .i]
        endfor
        nHeard = nHeard + (.h > 0)
    endfor

    # pairs of voices, on the common time line: same behaviour (both stay or
    # both go on) and same place in the source (same progression unit)
    .sumA = 0
    .sumP = 0
    .sumC = 0
    for .v to nVoi
        for .w from .v + 1 to nVoi
            .i = 1
            .j = 1
            .agr = 0
            .pos = 0
            .cmp = 0
            while .i <= vN#[.v] and .j <= vN#[.w]
                .x = evAt##[.v, .i]
                .y = evAt##[.w, .j]
                .zi = eOn#[.x] + eH#[.x]
                .zj = eOn#[.y] + eH#[.y]
                .a = max(eOn#[.x], eOn#[.y])
                .b = min(.zi, .zj)
                if .b > .a
                    .o = eOp#[.x]
                    .s1 = if .o = 2 or .o = 3 or .o = 5 then 1 else 0 fi
                    .o = eOp#[.y]
                    .s2 = if .o = 2 or .o = 3 or .o = 5 then 1 else 0 fi
                    .cmp = .cmp + .b - .a
                    .agr = .agr + (.b - .a) * (.s1 = .s2)
                    .pos = .pos + (.b - .a) * (eAbs#[.x] = eAbs#[.y])
                    .k = min(nBin, floor((.a + .b) / 2 / binW) + 1)
                    bComp#[.k] = bComp#[.k] + .b - .a
                    bAgr#[.k] = bAgr#[.k] + (.b - .a) * (.s1 = .s2)
                endif
                if .zi <= .zj
                    .i = .i + 1
                endif
                if .zj <= .zi
                    .j = .j + 1
                endif
            endwhile
            pairAgr[.v, .w] = if .cmp > 0 then .agr / .cmp else undefined fi
            pairPos[.v, .w] = if .cmp > 0 then .pos / .cmp else undefined fi
            .sumA = .sumA + .agr
            .sumP = .sumP + .pos
            .sumC = .sumC + .cmp
        endfor
    endfor
    agreement = if .sumC > 0 then .sumA / .sumC else undefined fi
    samePlace = if .sumC > 0 then .sumP / .sumC else undefined fi

    # spatial dispersion: spread of the voices (one voice: distance from 0)
    if spatial
        .ptr# = zero#(nVoi) + 1
        .per = 6
        for .k to nBin * .per
            .t = (.k - 0.5) / (nBin * .per) * outSamples
            .n = 0
            .s = 0
            .ss = 0
            for .v to nVoi
                .go = 1
                while .go
                    .i = if vN#[.v] > 0 then evAt##[.v, .ptr#[.v]] else 1 fi
                    if .ptr#[.v] < vN#[.v] and eOn#[.i] + eH#[.i] <= .t
                        .ptr#[.v] = .ptr#[.v] + 1
                    else
                        .go = 0
                    endif
                endwhile
                .u = (.t - eOn#[.i]) / eL#[.i]
                if .u >= 0 and .u <= 1 and vN#[.v] > 0
                    .x = eX0#[.i] + (eX1#[.i] - eX0#[.i]) * .u
                    .n = .n + 1
                    .s = .s + .x
                    .ss = .ss + .x ^ 2
                endif
            endfor
            .b = floor((.k - 1) / .per) + 1
            if .n = 1 or nVoi = 1
                bDisp#[.b] = bDisp#[.b] + sqrt(.ss) / .per
            elsif .n > 1
                bDisp#[.b] = bDisp#[.b] + sqrt(max(0, .ss / .n - (.s / .n) ^ 2)) / .per
            endif
        endfor
    endif

    # reunions: how far apart the voices leave a landmark that all reached
    nMet = 0
    meetErr = 0
    meetMax = 0
    if reunion > 1 and nVoi > 1
        for .l to nLand
            .lo = 1e15
            .hi = 0
            .all = 1
            for .v to nVoi
                if arr##[.v, .l] >= 0
                    if dep##[.v, .l] = 0
                        .all = 0
                    endif
                    .lo = min(.lo, dep##[.v, .l])
                    .hi = max(.hi, dep##[.v, .l])
                endif
            endfor
            met[.l] = if .all then (.hi - .lo) / sampleRate else undefined fi
            metAt[.l] = .hi / sampleRate
            if .all
                nMet = nMet + 1
                meetErr = meetErr + met[.l]
                meetMax = max(meetMax, met[.l])
            endif
        endfor
    endif
endproc

# ============================================================
# COVERAGE, from the rendered intervals. Row 0 = all voices together.
# Intervals are merged, so that nothing counts twice:
#   planned    the whole interval of every event
#   rendered   what is left after shortened fades and the end of the output
#   full gain  rendered, outside the fades of the joins, at least once
# A unit is complete when the merged rendered intervals contain all of it,
# and "presented" when one single event does.
# ============================================================
procedure merge: .n
    # mS#, mZ# (starts, ends) -> cA#, cB# (1 ... nC), .sum
    nC = 0
    .sum = 0
    cA# = zero#(max(1, .n))
    cB# = zero#(max(1, .n))
    if .n > 0
        .s# = sort#(part#(mS#, 1, .n))
        .z# = sort#(part#(mZ#, 1, .n))
        .from = .s#[1]
        for .i to .n
            .last = if .i = .n then 1 else if .s#[min(.n, .i + 1)] > .z#[.i] then 1 else 0 fi fi
            if .last
                nC = nC + 1
                cA#[nC] = .from
                cB#[nC] = .z#[.i]
                .sum = .sum + .z#[.i] - .from
                if .i < .n
                    .from = .s#[.i + 1]
                endif
            endif
        endfor
    endif
endproc

procedure gather: .v, .kind
    # the intervals of voice .v (0 = all) for merge
    .n = 0
    for .i to nEv
        if .v = 0 or eV#[.i] = .v
            .a = eA#[.i]
            .b = .a + eL#[.i]
            if .kind > 1
                .b = .a + max(0, min(sound#[.i], outSamples - eOn#[.i]))
            endif
            if .kind = 3
                .b = min(.b, .a + sound#[.i] - fOut#[.i])
                .a = .a + fIn#[.i]
            endif
            if .b > .a
                .n = .n + 1
                mS#[.n] = .a
                mZ#[.n] = .b
            endif
        endif
    endfor
    @merge: .n
endproc

procedure measureCoverage
    mS# = zero#(nEv)
    mZ# = zero#(nEv)
    regionN = regB - regA
    # what is asked for: the region, or only the units of an explicit grid
    wantN = if segmentation = 5 and cover_outside_the_grid = 0 then usedN else regionN fi
    nCut = 0
    for .i to nEv
        nCut = nCut + (min(sound#[.i], outSamples - eOn#[.i]) < eL#[.i])
    endfor
    hFull# = zero#(nVoi * nU)
    for .i to nEv
        if min(sound#[.i], outSamples - eOn#[.i]) >= eL#[.i] and eKeep#[.i] >= 1 and eVar#[.i] <> 9
            for .u from eU#[.i] to eU#[.i] + eN#[.i] - 1
                hFull#[(eV#[.i] - 1) * nU + .u] = 1
            endfor
        endif
    endfor
    covOk = 1
    missing$ = ""
    nMissing = 0
    uState# = zero#(nU)
    for .v from 0 to nVoi
        @gather: .v, 1
        covPlan[.v] = merge.sum
        @gather: .v, 3
        covGain[.v] = merge.sum
        @gather: .v, 2
        covSum[.v] = merge.sum
        covN[.v] = nC
        for .c to nC
            covA[.v, .c] = cA#[.c]
            covB[.v, .c] = cB#[.c]
        endfor
        uFull[.v] = 0
        uPart[.v] = 0
        uNone[.v] = 0
        uShown[.v] = 0
        .c = 1
        for .i to nU
            .a = uA#[.i]
            .b = .a + uL#[.i]
            while .c < nC and cB#[.c] <= .a
                .c = .c + 1
            endwhile
            .st = 0
            if nC > 0
                if cA#[.c] <= .a and cB#[.c] >= .b
                    .st = 2
                elsif cA#[.c] < .b and cB#[.c] > .a
                    .st = 1
                endif
            endif
            uFull[.v] = uFull[.v] + (.st = 2)
            uPart[.v] = uPart[.v] + (.st = 1)
            uNone[.v] = uNone[.v] + (.st = 0)
            if .v = 0
                uState#[.i] = .st
                .any = 0
                for .w to nVoi
                    .any = max(.any, hFull#[(.w - 1) * nU + .i])
                endfor
                uShown[0] = uShown[0] + .any
            else
                uShown[.v] = uShown[.v] + hFull#[(.v - 1) * nU + .i]
            endif
        endfor
        if .v = 0
            # the gaps, for the report
            .at = regA
            for .c to nC + 1
                .to = if .c <= nC then cA#[.c] else regB fi
                if .to > .at
                    nMissing = nMissing + 1
                    if nMissing <= 6
                        missing$ = missing$ + "  " + fixed$(.at / sampleRate, 3) + "-" + fixed$(.to / sampleRate, 3) + " s"
                    endif
                endif
                if .c <= nC
                    .at = max(.at, cB#[.c])
                endif
            endfor
        endif
        if source_coverage = 2 and .v = 0 and covSum[.v] < wantN
            covOk = 0
        elsif source_coverage = 3 and .v > 0 and covSum[.v] < wantN
            covOk = 0
        endif
    endfor
    passOk = 1
    for .v to nVoi
        if vComp#[.v] = 0
            passOk = 0
        endif
    endfor
    ovAll = 0
    for .i to nEv
        ovAll = ovAll + eOv#[.i]
    endfor
endproc

# ============================================================
# TABLES
# ============================================================
procedure makeTables
    table[1] = Create Table with column names: "Bigram_units", nU, "unit start_s end_s start_sample samples group silent energy_dB novelty onset_salience asymmetry brightness_oct activity distinctiveness anchor descriptor local_probability"
    for .i to nU
        Set numeric value: .i, "unit", .i
        Set numeric value: .i, "start_s", uA#[.i] / sampleRate
        Set numeric value: .i, "end_s", (uA#[.i] + uL#[.i]) / sampleRate
        Set numeric value: .i, "start_sample", uA#[.i] + 1
        Set numeric value: .i, "samples", uL#[.i]
        Set numeric value: .i, "group", floor((.i - 1) / group_size) + 1
        Set numeric value: .i, "silent", uSil#[.i]
        Set numeric value: .i, "energy_dB", uDb#[.i]
        Set numeric value: .i, "novelty", uNov#[.i]
        Set numeric value: .i, "onset_salience", uOns#[.i]
        Set numeric value: .i, "asymmetry", uAsym#[.i]
        Set numeric value: .i, "brightness_oct", uBri#[.i]
        Set numeric value: .i, "activity", uAct#[.i]
        Set numeric value: .i, "distinctiveness", uDist#[.i]
        Set numeric value: .i, "anchor", uAnc#[.i]
        Set numeric value: .i, "descriptor", uM#[.i]
        Set numeric value: .i, "local_probability", uP#[.i]
    endfor
    table[2] = Create Table with column names: "Bigram_events", nEv, "voice event operation unit units source_sample samples onset_sample overlap onset_s run probability fatigue attraction reason in_recall progression level variation retained"
    .c# = zero#(nVoi)
    for .i to nEv
        .v = eV#[.i]
        .c#[.v] = .c#[.v] + 1
        Set numeric value: .i, "voice", .v
        Set numeric value: .i, "event", .c#[.v]
        Set numeric value: .i, "operation", eOp#[.i]
        Set numeric value: .i, "unit", eU#[.i]
        Set numeric value: .i, "units", eN#[.i]
        Set numeric value: .i, "source_sample", eA#[.i] + 1
        Set numeric value: .i, "samples", eL#[.i]
        Set numeric value: .i, "onset_sample", eOn#[.i] + 1
        Set numeric value: .i, "overlap", eOv#[.i]
        Set numeric value: .i, "onset_s", eOn#[.i] / sampleRate
        Set numeric value: .i, "run", eK#[.i]
        Set numeric value: .i, "probability", if eP#[.i] < 0 then undefined else eP#[.i] fi
        Set numeric value: .i, "fatigue", eFat#[.i]
        Set numeric value: .i, "attraction", eAtt#[.i]
        Set numeric value: .i, "reason", eWhy#[.i]
        Set numeric value: .i, "in_recall", eIdx#[.i]
        Set numeric value: .i, "progression", eAbs#[.i] + 1
        Set numeric value: .i, "level", eLev#[.i]
        Set numeric value: .i, "variation", eVar#[.i]
        Set numeric value: .i, "retained", eKeep#[.i]
    endfor
    nTables = 2
    if nMemEv > 0
        nTables = nTables + 1
        table[nTables] = Create Table with column names: "Bigram_memory", nMemEv, "voice unit from_voice previous_onset_s recall_onset_s age_s selection resume_progression remembered_position position"
        .r = 0
        for .i to nEv
            if eOp#[.i] = 3
                .r = .r + 1
                Set numeric value: .r, "voice", eV#[.i]
                Set numeric value: .r, "unit", eU#[.i]
                Set numeric value: .r, "from_voice", eV#[eRef#[.i]]
                Set numeric value: .r, "previous_onset_s", eOn#[eRef#[.i]] / sampleRate
                Set numeric value: .r, "recall_onset_s", eOn#[.i] / sampleRate
                Set numeric value: .r, "age_s", eAge#[.i]
                Set string value: .r, "selection", n_recall_selection$[recall_selection]
                Set numeric value: .r, "resume_progression", eAbs#[.i] + 2
                Set numeric value: .r, "remembered_position", eRem#[.i]
                Set numeric value: .r, "position", eX1#[.i]
            endif
        endfor
    endif
    if spatial
        nTables = nTables + 1
        table[nTables] = Create Table with column names: "Bigram_space", nEv, "voice unit operation x_start x_end glide_from remembered"
        for .i to nEv
            Set numeric value: .i, "voice", eV#[.i]
            Set numeric value: .i, "unit", eU#[.i]
            Set numeric value: .i, "operation", eOp#[.i]
            Set numeric value: .i, "x_start", eX0#[.i]
            Set numeric value: .i, "x_end", eX1#[.i]
            Set numeric value: .i, "glide_from", eX0#[.i] + eGl#[.i]
            Set numeric value: .i, "remembered", if eOp#[.i] = 3 then eRem#[.i] else undefined fi
        endfor
    endif
    nTables = nTables + 1
    table[nTables] = Create Table with column names: "Bigram_coverage", nVoi + 1, "voice units_complete units_partial units_omitted units_in_one_event planned_samples rendered_samples full_gain_samples wanted_samples coverage end_s completed_s"
    for .v from 0 to nVoi
        Set numeric value: .v + 1, "voice", .v
        Set numeric value: .v + 1, "units_complete", uFull[.v]
        Set numeric value: .v + 1, "units_partial", uPart[.v]
        Set numeric value: .v + 1, "units_omitted", uNone[.v]
        Set numeric value: .v + 1, "units_in_one_event", uShown[.v]
        Set numeric value: .v + 1, "planned_samples", covPlan[.v]
        Set numeric value: .v + 1, "rendered_samples", covSum[.v]
        Set numeric value: .v + 1, "full_gain_samples", covGain[.v]
        Set numeric value: .v + 1, "wanted_samples", wantN
        Set numeric value: .v + 1, "coverage", covSum[.v] / wantN
        Set numeric value: .v + 1, "end_s", if .v = 0 then outSamples else vEnd#[max(1, .v)] fi / sampleRate
        Set numeric value: .v + 1, "completed_s", if .v = 0 then undefined else if vComp#[max(1, .v)] then vCompT#[max(1, .v)] / sampleRate else undefined fi fi
    endfor
    nTables = nTables + 1
    table[nTables] = Create Table with column names: "Bigram_form", nBin, "part start_s repetition_share recall_share units_per_s mean_event_s voice_agreement spatial_dispersion"
    for .k to nBin
        Set numeric value: .k, "part", .k
        Set numeric value: .k, "start_s", (.k - 1) * binW / sampleRate
        for .c from 1 to 6
            @binValue: .c, .k
            .n$ = if .c = 1 then "repetition_share" else if .c = 2 then "recall_share" else if .c = 3 then "units_per_s" else if .c = 4 then "mean_event_s" else if .c = 5 then "voice_agreement" else "spatial_dispersion" fi fi fi fi fi
            Set numeric value: .k, .n$, binValue.x
        endfor
    endfor
endproc

procedure binValue: .kind, .k
    .x = undefined
    if .kind = 1 and bDur#[.k] > 0
        .x = bRep#[.k] / bDur#[.k]
    elsif .kind = 2 and bDur#[.k] > 0
        .x = bRec#[.k] / bDur#[.k]
    elsif .kind = 3 and bDur#[.k] > 0
        .x = bAdv#[.k] / (bDur#[.k] / sampleRate)
    elsif .kind = 4 and bDur#[.k] > 0
        .x = bLen#[.k] / bDur#[.k] / sampleRate
    elsif .kind = 5 and bComp#[.k] > 0
        .x = bAgr#[.k] / bComp#[.k]
    elsif .kind = 6 and spatial
        .x = bDisp#[.k]
    endif
endproc

# ============================================================
# REPORT
# ============================================================
procedure num: .x, .dec
    if .x = undefined
        .s$ = "-"
    else
        .r = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .r = 0
            .s$ = if .dec > 0 then "0." + left$("000000", .dec) else "0" fi
        else
            .s$ = fixed$(.r, .dec)
        endif
    endif
endproc

procedure binLine: .name$, .kind
    .s$ = ""
    for .k to nBin
        @binValue: .kind, .k
        @num: binValue.x, 2
        .s$ = .s$ + " " + num.s$
    endfor
    appendInfoLine: "  ", .name$, .s$
endproc

# 100% only if nothing is missing
procedure percent: .x, .all
    .r = 100 * .x / .all
    .s$ = if .x >= .all then "100.00%" else fixed$(min(99.99, .r), 2) + "%" fi
endproc

procedure reportCoverage
    .s = sampleRate
    appendInfoLine: "--- Progression and source coverage ---"
    appendInfoLine: "Policy: ", n_progression$[progression], " | coverage asked: ", n_source_coverage$[source_coverage], if source_coverage = 1 then " (no promise)" else "" fi
    appendInfoLine: "Source ", fixed$(regionN / .s, 3), " s | output ", fixed$(outSamples / .s, 3), " s = ", fixed$(outSamples / regionN, 2), " x the source | ", if progression = 2 then "target duration not used" else "target " + fixed$(target_duration_s, 3) + " s" fi, " | safety limit ", if progression = 1 then "not needed" else fixed$(safeN / .s, 1) + " s (" + safeWhy$ + ")" fi
    for .v to nVoi
        @percent: covSum[.v], wantN
        appendInfoLine: "  Voice ", .v, ": ", percent.s$, " | units complete ", uFull[.v], ", partial ", uPart[.v], ", omitted ", uNone[.v], " | ", fixed$(vAll[.v] / .s, 3), " s", if vComp#[.v] then ", progression complete at " + fixed$(vCompT#[.v] / .s, 3) + " s" else if progression > 1 then ", progression NOT complete" else "" fi fi
    endfor
    @percent: covSum[0], wantN
    .a$ = percent.s$
    @percent: covGain[0], wantN
    appendInfoLine: "  Together: ", .a$, " of the samples rendered | ", percent.s$, " at full gain at least once (the rest only inside fades)"
    appendInfoLine: "  Units (", nU, "): complete ", uFull[0], " (", uShown[0], " of them in one event), partial ", uPart[0], ", omitted ", uNone[0]
    if regionN > usedN or nSrc > regionN
        appendInfoLine: "  Outside the units, by the choice of segmentation: ", regionN - usedN, " samples of the region; outside the region: ", nSrc - regionN
    endif
    if covPlan[0] > covSum[0]
        appendInfoLine: "  Planned but not rendered: ", covPlan[0] - covSum[0], " samples"
    endif
    if nMissing > 0
        appendInfoLine: "  Not represented:", missing$, if nMissing > 6 then " ... (" + string$(nMissing) + " places)" else "" fi
    endif
    appendInfoLine: "  Time by operation, onset to onset, all voices: progression ", fixed$((tOp[1] + tOp[4]) / .s, 2), " s, repetition ", fixed$((tOp[2] + tOp[5]) / .s, 2), " s, recall ", fixed$(tOp[3] / .s, 2), " s | taken off by overlaps ", fixed$(ovAll / .s, 2), " s"
    appendInfoLine: "  Events cut: ", nCut, " | overlaps made smaller than asked: ", nOvCut
    if nBounded + nEmergency + nExtended + nTerminal > 0
        appendInfoLine: "  Decisions taken from the voices: ", nBounded, " to stay within the target, ", nEmergency, " near the safety limit, ", nExtended, " after it (extension) | terminal repetitions: ", nTerminal
    endif
    appendInfoLine: "Safety limit reached: ", if nEmergency > 0 then "YES" else "no" fi, " | complete progression: ", if progression = 1 then "not asked" else if passOk then "yes" else "NO" fi fi, " | coverage satisfied: ", if source_coverage = 1 then "not asked" else if covOk then "yes" else "NO" fi fi
    if covOk = 0
        appendInfoLine: "  Reason: ", if stopWhy$ <> "" then stopWhy$ else if progression = 1 then "a fixed duration does not wait for the source" else "see the lines above" fi fi
    endif
endproc

procedure report
    .ms = 1000 / sampleRate
    writeInfoLine: "=== Bigram Stutter Effect v2.0.1 ==="
    appendInfoLine: "Source: ", origName$, " | ", fixed$(dur, 3), " s | ", nSrc, " samples | ", sampleRate, " Hz | ", nOrigCh, " channel(s)"
    appendInfoLine: "Preset: ", presetName$[preset], " | Mode: ", modeName$[cMode], " | Seed: ", usedSeed
    appendInfoLine: ""
    appendInfoLine: "--- Source units ---"
    appendInfoLine: "Segmentation: ", n_segmentation$[segmentation], if segmentation = 5 then " (" + gridType$ + ")" else "" fi, if segmentation = 2 then " (from the given tempo " + fixed$(tempo_bpm, 1) + ", not detected)" else "" fi
    appendInfoLine: "Units: ", nU, " | ", fixed$(min(uL#) * .ms, 1), " / ", fixed$(usedN / nU * .ms, 1), " / ", fixed$(max(uL#) * .ms, 1), " ms (min / mean / max) | silent: ", sum(uSil#), if nSplit > 0 then " | longer than Maximum_gesture_ms, divided: " + string$(nSplit) else "" fi
    appendInfoLine: "Source outside the units: ", nSrc - usedN, " samples | remainder after the last window: ", remainder$
    appendInfoLine: ""
    appendInfoLine: "--- Repetition and progression ---"
    appendInfoLine: "Base probability ", fixed$(cProb, 2), if cProb < 1 then " (constant: expected " + fixed$(1 / (1 - cProb), 2) + " presentations of a unit)" else " (constant: the first unit is never left)" fi, " | dynamics: ", dynName$[cDyn]
    appendInfoLine: "Morphological coupling ", fixed$(cCoup, 2), if cCoup > 0 then " | " + n_descriptor$[descriptor] + ", " + n_mapping_direction$[mapping_direction] else "" fi, " | local probability ", fixed$(min(uP#), 2), " to ", fixed$(max(uP#), 2)
    appendInfoLine: "Probability in force at the decisions: ", if pMax >= pMin then fixed$(pMin, 2) + " to " + fixed$(pMax, 2) else "-" fi
    appendInfoLine: "Events: ", nEv, " | advance ", nAdv, ", repeat ", nRep, ", recall ", nRecall, ", resume ", nResume, ", return to the whole ", nReturn
    if nRuns > 0
        .r# = part#(runEv#, 1, nRuns)
        .s# = part#(runSec#, 1, nRuns)
        appendInfoLine: "Runs (presentations of one object before it is left): ", nRuns, " | ", min(.r#), " / ", fixed$(sum(.r#) / nRuns, 2), " / ", max(.r#), " | persistence ", fixed$(sum(.s#) / nRuns, 3), " s mean, ", fixed$(max(.s#), 3), " s longest"
    endif
    if cDyn > 1
        appendInfoLine: "Fatigue factor down to ", fixed$(fatMin, 3), " | attraction up to ", fixed$(attMax, 3), " | decisions in saturation ", nSatur, " | releases ", nRelease
    endif
    if nForcedRep + nForcedAdv > 0
        appendInfoLine: "Decisions set by limits: ", nForcedRep, " repetitions (minimum persistence), ", nForcedAdv, " departures (maximum)"
    endif
    appendInfoLine: "Temporal resistance: ", fixed$(resistance, 3), "  (time of repetitions, recalls and returns / time of all events, onset to onset, all voices added)"
    .s$ = ""
    for .q to 10
        if levN[.q] > 0
            .s$ = .s$ + "  " + string$(.q - 4) + ": " + string$(levN[.q])
        endif
    endfor
    appendInfoLine: "Scale: ", n_repetition_scale$[repetition_scale], " | events per level (0 unit, - groups, + parts):", .s$
    appendInfoLine: "Variation: ", n_variation$[variation], ", strength ", fixed$(cVar, 2), " | varied presentations ", nVaried
    appendInfoLine: ""
    appendInfoLine: "--- Memory ---"
    if cMem > 0
        appendInfoLine: "Strength ", fixed$(cMem, 2), " | selection: ", n_recall_selection$[recall_selection], " | content: ", n_recalled_content$[recalled_content], " | ", n_memory_scope$[memory_scope]
        appendInfoLine: "Recalls ", nRecall, " of ", nDistinct, " different units | age ", if nMemEv > 0 then fixed$(ageMin, 2) + " / " + fixed$(ageSum / nMemEv, 2) + " / " + fixed$(ageMax, 2) else "-" fi, " s (min / mean / max) | run lengths recalled ", nPattern, " | wanted, but nothing old enough: ", nNoMemory
    else
        appendInfoLine: "No recall (memory strength 0)"
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Voices and progression ---"
    appendInfoLine: nVoi, " voice(s) | relationship: ", n_voice_relationship$[voice_relationship], " | progression: ", n_progression$[progression], " | form: ", trajName$[cTraj], if progression = 2 then " (over the progress through the source)" else " (over the output time)" fi
    for .v to nVoi
        appendInfoLine: "  Voice ", .v, ": ", vN#[.v], " events, ", vUniq[.v], " of ", nU, " units heard, cursor at the end ", vAbs#[.v] + 1, " (pass ", floor(vAbs#[.v] / nU) + 1, ", unit ", vAbs#[.v] mod nU + 1, "), resistance ", fixed$(if vAll[.v] > 0 then vBack[.v] / vAll[.v] else 0 fi, 2)
    endfor
    if nVoi > 1
        appendInfoLine: "Same behaviour (both stay or both go on): ", fixed$(agreement, 3), " of the common time | same place in the progression: ", fixed$(samePlace, 3)
    endif
    if reunion > 1 and nVoi > 1
        appendInfoLine: "Reunions: ", nMet, " of ", nLand, " | waiting repetitions ", nWait, if nMet > 0 then " | the voices leave within " + fixed$(1000 * meetErr / nMet, 1) + " ms (mean), " + fixed$(1000 * meetMax, 1) + " ms (largest)" else "" fi
        if nMet < nLand
            appendInfoLine: "  the other landmarks were not reached by every voice before the end"
        endif
    endif
    appendInfoLine: ""
    @reportCoverage
    appendInfoLine: ""
    appendInfoLine: "--- Space ---"
    appendInfoLine: "Mode: ", spaName$[cSpa], " | ", nOut, " output channel(s)", if ring then " (ring, clockwise; 1 = front left, 2 = front right)" else "" fi, " | source: ", policy$
    if spatial
        appendInfoLine: "Extent ", fixed$(cExt, 2), " | coupling to the operation ", fixed$(spatial_coupling, 2), " | mean displacement between events ", fixed$(moveSum / max(1, nEv - nVoi), 3)
        if nMemEv > 0 and cSpa > 3
            appendInfoLine: "Spatial recall: ", n_spatial_recall$[spatial_recall], ", memory ", fixed$(spatial_memory, 2), " | recalls ", nMemEv, " | distance from the remembered position ", fixed$(remErr / nMemEv, 3), " mean, ", fixed$(remMax, 3), " largest"
        endif
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Form, in ", nBin, " equal parts of the output ---"
    @binLine: "repetition share    ", 1
    @binLine: "recall share        ", 2
    @binLine: "units per second    ", 3
    @binLine: "mean event (s)      ", 4
    if nVoi > 1
        @binLine: "same behaviour      ", 5
    endif
    if spatial
        @binLine: "spatial dispersion  ", 6
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Output ---"
    appendInfoLine: "Length: ", outSamples, " samples = ", fixed$(outSamples / sampleRate, 3), " s | ", if progression = 2 then "emergent" else "target " + fixed$(target_duration_s, 3) + " s" fi, " | ending: ", if progression = 2 and ending = 1 then "with the last event" else n_ending$[ending] fi
    if progression <> 2 and outSamples <> targetN
        appendInfoLine: "  difference from the target: ", outSamples - targetN, " samples"
    endif
    appendInfoLine: "Joins: ", n_joins$[joins], if joins <= 2 then " | overlap asked " + string$(overlap_ms) + " ms, given " + fixed$(if nJoin > 0 then ovSum / nJoin * .ms else 0 fi, 2) + " ms on average, " + fixed$(ovMax * .ms, 2) + " ms at most" else "" fi, if nShort > 0 then " | fades shortened to the hop: " + string$(nShort) else "" fi
    appendInfoLine: "Event length: ", fixed$(lenMin * .ms, 1), " to ", fixed$(lenMax * .ms, 1), " ms"
    if nResult > 0
        appendInfoLine: "Peak: ", fixed$(peakAfter, 4), " | each voice x ", fixed$(voiceGain, 4), " | global gain x ", fixed$(globalGain, 4), " (", n_gain_policy$[gain_policy], ")"
    else
        appendInfoLine: "No sound was made (structure only)."
    endif
    appendInfoLine: "Time: analysis ", fixed$(timeAnalysis, 2), " s, plan ", fixed$(timePlan, 2), " s, rendering ", fixed$(timeRender, 2), " s"
    for .i to nNotes
        appendInfoLine: "Note: ", note$[.i]
    endfor
endproc

# ============================================================
# FIGURE
# ============================================================
# Font first, then the viewport, then the axes: any other order moves the frame
procedure panel: .f, .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .f
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure titleBox: .y1, .y2, .s$
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    @panel: 7, 0.60, 7.70, .y1 - 0.18, .y1, 0, 1, 0, 1
    Text: 0, "left", 0.45, "half", .s$
endproc

procedure timeMarks: .y1, .y2, .len
    .raw = .len / 8
    .p = 10 ^ floor(log10(.raw))
    .step = if .raw / .p < 1.5 then .p else if .raw / .p < 3.5 then 2 * .p else if .raw / .p < 7.5 then 5 * .p else 10 * .p fi fi fi
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, .len, 0, 1
    Colour: "Black"
    Marks bottom every: 1, .step, "yes", "yes", "no"
endproc

procedure drawWave: .id, .colour$, .y1, .y2, .len
    selectObject: .id
    .ch = Get number of channels
    .pk = Get absolute extremum: 0, 0, "None"
    .pk = max(1e-6, .pk)
    .rows = min(.ch, 8)
    for .c to .rows
        selectObject: .id
        .one = Extract one channel: .c
        Scale times to: 0, .len
        .h = (.y2 - .y1) / .rows
        @panel: 6, 0.60, 7.70, .y1 + (.c - 1) * .h, .y1 + .c * .h, 0, .len, -.pk, .pk
        Colour: .colour$
        Draw: 0, .len, -.pk, .pk, "no", "Curve"
        removeObject: .one
    endfor
endproc

procedure curve: .kind, .top, .colour$
    Colour: .colour$
    Line width: 1.5
    .had = 0
    for .k to nBin
        @binValue: .kind, .k
        .y = binValue.x
        if .y <> undefined
            .y = .y / .top
            if .had
                Draw line: .k - 1.5, .old, .k - 0.5, .y
            endif
            Paint circle (mm): .colour$, .k - 0.5, .y, 0.5
            .old = .y
        endif
        .had = if .y <> undefined then 1 else 0 fi
    endfor
    Line width: 1
endproc

procedure drawComposition
    .grey$ = "{0.97, 0.97, 0.97}"
    .text$ = "{0.35, 0.35, 0.52}"
    # operations: advance, repeat, recall, resume, return
    .oc$[1] = "{0.30, 0.53, 0.82}"
    .oc$[2] = "{0.88, 0.28, 0.28}"
    .oc$[3] = "{0.10, 0.60, 0.30}"
    .oc$[4] = "{0.10, 0.25, 0.55}"
    .oc$[5] = "{0.95, 0.60, 0.20}"
    .vc$[1] = "{0.16, 0.40, 0.75}"
    .vc$[2] = "{0.90, 0.50, 0.10}"
    .vc$[3] = "{0.50, 0.30, 0.70}"
    .vc$[4] = "{0.05, 0.60, 0.60}"
    .vc$[5] = "{0.75, 0.30, 0.55}"
    .vc$[6] = "{0.45, 0.45, 0.10}"
    .vc$[7] = "{0.35, 0.35, 0.40}"
    .vc$[8] = "{0.55, 0.35, 0.20}"
    .outDur = outSamples / sampleRate
    .name$ = replace$(origName$, "_", "\_ ", 0)

    Erase all
    Solid line
    @panel: 12, 0.60, 7.70, 0.05, 0.35, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Bigram Stutter Effect##"
    @panel: 7, 0.60, 7.70, 0.35, 0.53, 0, 1, 0, 1
    Colour: .text$
    Text: 0.5, "centre", 0.5, "half", .name$ + "  |  " + presetName$[preset] + "  |  " + modeName$[cMode]

    # === SOURCE AND UNITS ===
    .y1 = 0.78
    .y2 = 1.38
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    Paint rectangle: .grey$, 0, dur, 0, 1
    for .i to nU
        if uAnc#[.i]
            Paint rectangle: "{0.99, 0.92, 0.78}", uA#[.i] / sampleRate, (uA#[.i] + uL#[.i]) / sampleRate, 0, 1
        endif
    endfor
    @drawWave: src, "{0.55, 0.55, 0.55}", .y1, .y2, dur
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    if nU <= 400
        Colour: "{0.16, 0.40, 0.75}"
        for .i to nU + 1
            .s = if .i <= nU then uA#[.i] else uA#[nU] + uL#[nU] fi
            Draw line: .s / sampleRate, 0, .s / sampleRate, 1
        endfor
    endif
    @titleBox: .y1, .y2, "##Source##  |  " + fixed$(dur, 2) + " s, " + string$(nU) + " units: " + n_segmentation$[segmentation] + if nU > 400 then " (borders not drawn)" else "" fi + "  |  shaded: structural anchors (most distinctive units)"

    # === MORPHOLOGY AND LOCAL PROBABILITY ===
    .y1 = .y2 + 0.25
    .y2 = .y1 + 0.50
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    Paint rectangle: .grey$, 0, dur, 0, 1
    for .i to nU
        .a = uA#[.i] / sampleRate
        .b = .a + uL#[.i] / sampleRate
        Paint rectangle: "{0.96, 0.76, 0.74}", .a, .b, 0, uP#[.i]
    endfor
    Colour: "{0.50, 0.30, 0.70}"
    Line width: 1.5
    for .i to nU
        .a = uA#[.i] / sampleRate
        Draw line: .a, uM#[.i], .a + uL#[.i] / sampleRate, uM#[.i]
    endfor
    Line width: 1
    if silent = 0
        .hop = max(1, floor(nF / 1200))
        .k = 1 + .hop
        Colour: "{0.25, 0.25, 0.30}"
        while .k <= nF
            .t1 = max(0, min(dur, fr1 + (.k - .hop - 1) * frDt))
            .t2 = max(0, min(dur, fr1 + (.k - 1) * frDt))
            if .t2 > .t1
                Draw line: .t1, 1 + level_dB#[.k - .hop] / 60, .t2, 1 + level_dB#[.k] / 60
            endif
            .k = .k + .hop
        endwhile
    endif
    @titleBox: .y1, .y2, "##Morphology##  |  red: local probability of repetition (0 to 1), coupling " + fixed$(cCoup, 2) + "  |  violet: " + n_descriptor$[descriptor] + "  |  dark: energy (60 dB)"
    @timeMarks: .y1, .y2, dur

    # === PROGRESSION MAP: one lane per voice ===
    .y1 = .y2 + 0.48
    .laneH = if nVoi = 1 then 1.60 else if nVoi = 2 then 1.05 else if nVoi <= 4 then 0.72 else 0.50 fi fi fi
    .top = .y1
    .lo = edge#[1]
    .span = usedN
    for .v to nVoi
        .p1 = .top + (.v - 1) * (.laneH + 0.05)
        .p2 = .p1 + .laneH
        @panel: 6, 0.60, 7.70, .p1, .p2, 0, outSamples, .lo - 0.02 * .span, .lo + 1.02 * .span
        Paint rectangle: .grey$, 0, outSamples, .lo - 0.02 * .span, .lo + 1.02 * .span
        # parts of the source that this voice does not represent
        .at = .lo
        for .c to covN[.v] + 1
            .to = if .c <= covN[.v] then covA[.v, .c] else .lo + .span fi
            if .to > .at + 0.0005 * .span
                Paint rectangle: "{1.00, 0.88, 0.86}", 0, outSamples, .at, .to
            endif
            if .c <= covN[.v]
                .at = max(.at, covB[.v, .c])
            endif
        endfor
        # memory: from the remembered occurrence to the recall
        Colour: "{0.62, 0.84, 0.68}"
        for .k to vN#[.v]
            .i = evAt##[.v, .k]
            if eOp#[.i] = 3 and eOn#[.i] < outSamples
                .r = eRef#[.i]
                Draw line: eOn#[.r], eA#[.r] + eL#[.r] / 2, eOn#[.i], eA#[.i] + eL#[.i] / 2
            endif
        endfor
        # landmarks
        if reunion > 1
            Colour: "{0.75, 0.65, 0.35}"
            Dotted line
            for .l to nLand
                if land#[.l] < nU
                    .y = uA#[land#[.l] + 1]
                    Draw line: 0, .y, outSamples, .y
                endif
            endfor
            Solid line
        endif
        for .k to vN#[.v]
            .i = evAt##[.v, .k]
            if eH#[.i] > 0
                # floor of one printed point, so that no event disappears
                .x1 = eOn#[.i]
                .x2 = max(.x1 + 0.0015 * outSamples, .x1 + eH#[.i])
                .h = max(eL#[.i], 0.022 * .span)
                .o = if eIdx#[.i] then 3 else eOp#[.i] fi
                Paint rectangle: .oc$[.o], .x1, min(outSamples, .x2), eA#[.i], min(.lo + 1.02 * .span, eA#[.i] + .h)
            endif
        endfor
        if vComp#[.v] and vCompT#[.v] < 0.998 * outSamples
            Colour: "{0.10, 0.10, 0.15}"
            Dashed line
            Draw line: vCompT#[.v], .lo - 0.02 * .span, vCompT#[.v], .lo + 1.02 * .span
            Solid line
        endif
        # the cursor at the end
        .u = vAbs#[.v] mod nU + 1
        Paint circle (mm): "{0.10, 0.10, 0.15}", 0.996 * min(outSamples, vEnd#[.v]), uA#[.u] + uL#[.u] / 2, 0.8
        @panel: 6, 0.60, 7.70, .p1, .p2, 0, 1, 0, 1
        Colour: "Black"
        Draw inner box
        @panel: 6, 0.60, 7.70, .p1, .p2, 0, 1, 0, 1
        One mark left: 0.5, "no", "no", "no", if nVoi > 1 then "voice " + string$(.v) else "source" fi
    endfor
    .y1 = .top
    .y2 = .p2
    @panel: 7, 0.60, 7.70, .y1 - 0.18, .y1, 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.45, "half", "##Progression##  |  source against output time  |  blue: advance, red: repeat, green: recall, dark blue: resume, orange: return  |  dashed: complete"

    # === COVERAGE STRIP, over the source time ===
    .y1 = .y2 + 0.27
    .rows = if nVoi = 1 then 1 else nVoi + 1 fi
    .y2 = .y1 + 0.12 * .rows
    @panel: 6, 0.60, 7.70, .y1, .y2, regA, regB, 0, .rows
    Paint rectangle: "{0.96, 0.70, 0.66}", regA, regB, 0, .rows
    for .r to .rows
        # the last row: all voices together
        .v = if .r > nVoi then 0 else .r fi
        for .c to covN[.v]
            Paint rectangle: if .v = 0 then "{0.20, 0.50, 0.30}" else "{0.55, 0.78, 0.60}" fi, covA[.v, .c], covB[.v, .c], .rows - .r, .rows - .r + 1
        endfor
        Colour: "{1.00, 1.00, 1.00}"
        Draw line: regA, .rows - .r, regB, .rows - .r
    endfor
    @panel: 6, 0.60, 7.70, .y1, .y2, regA, regB, 0, .rows
    Colour: "Black"
    if nVoi > 1
        for .r to .rows
            One mark left: .rows - .r + 0.5, "no", "no", "no", if .r > nVoi then "all" else string$(.r) fi
        endfor
    endif
    @percent: covSum[0], wantN
    @titleBox: .y1, .y2, "##Source coverage##  |  over the source time  |  green: rendered, red: not represented  |  " + replace$(percent.s$, "%", "\%  ", 0) + if nVoi > 1 then "together" else "" fi + "  |  asked: " + n_source_coverage$[source_coverage]

    # === DYNAMICS OF VOICE 1 ===
    .y1 = .y2 + 0.27
    .y2 = .y1 + 0.75
    .most = 1
    for .k to vN#[1]
        .most = max(.most, eK#[evAt##[1, .k]])
    endfor
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, -0.03, 1.03
    Paint rectangle: .grey$, 0, outSamples, -0.03, 1.03
    for .k to vN#[1]
        .i = evAt##[1, .k]
        if eK#[.i] > 0 and eH#[.i] > 0
            Paint rectangle: if eIdx#[.i] then "{0.72, 0.88, 0.76}" else "{0.97, 0.80, 0.78}" fi, eOn#[.i], min(outSamples, max(eOn#[.i] + 0.0015 * outSamples, eOn#[.i] + eH#[.i])), 0, eK#[.i] / .most
        endif
    endfor
    Line width: 1.2
    .had = 0
    for .k to vN#[1]
        .i = evAt##[1, .k]
        if eOn#[.i] < outSamples and eP#[.i] >= 0 and eIdx#[.i] = 0
            if .had
                Colour: "{0.95, 0.60, 0.20}"
                if cDyn = 3 or cDyn = 4
                    Draw line: .ox, .oa, eOn#[.i], eAtt#[.i]
                endif
                Colour: "{0.16, 0.20, 0.45}"
                Draw line: .ox, .oy, eOn#[.i], eP#[.i]
            endif
            .ox = eOn#[.i]
            .oy = eP#[.i]
            .oa = eAtt#[.i]
            .had = 1
        endif
    endfor
    Line width: 1
    @titleBox: .y1, .y2, "##Dynamics of voice 1##: " + dynName$[cDyn] + "  |  bars: length of the run (top " + string$(.most) + " repetitions)  |  dark line: probability in force" + if cDyn = 3 or cDyn = 4 then "  |  orange: attraction" else "" fi

    # === SPACE ===
    if spatial
        .y1 = .y2 + 0.27
        .y2 = .y1 + 0.95
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 1.05, -1.05
        Paint rectangle: .grey$, 0, outSamples, 1.05, -1.05
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, outSamples, 0
        for .i to nEv
            if eH#[.i] > 0
                Line width: if nVoi > 1 then 1.6 else 2.2 fi
                Colour: if nVoi > 1 then .vc$[eV#[.i]] else .oc$[if eIdx#[.i] then 3 else eOp#[.i] fi] fi
                .z = min(outSamples, eOn#[.i] + eH#[.i])
                .x = eX0#[.i] + (eX1#[.i] - eX0#[.i]) * (.z - eOn#[.i]) / eL#[.i]
                Draw line: eOn#[.i], eX0#[.i], .z, .x
                if eOp#[.i] = 3
                    Paint circle (mm): "{0.10, 0.60, 0.30}", eOn#[.i], eX0#[.i], 0.7
                endif
            endif
        endfor
        Line width: 1
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 1.05, -1.05
        Colour: "Black"
        One mark left: -0.95, "no", "no", "no", if ring then "-180" else "left" fi
        One mark left: 0, "no", "no", "no", if ring then "front" else "0" fi
        One mark left: 0.95, "no", "no", "no", if ring then "180" else "right" fi
        @titleBox: .y1, .y2, "##Space##  |  " + spaName$[cSpa] + "  |  colour: " + if nVoi > 1 then "voice" else "operation" fi + if nMemEv > 0 and cSpa > 3 then "  |  green dots: recalls, " + n_spatial_recall$[spatial_recall] + ", memory " + fixed$(spatial_memory, 2) else "" fi
    endif

    # === FORM, MEASURED ===
    .y1 = .y2 + 0.27
    .y2 = .y1 + 0.75
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, nBin, -0.05, 1.05
    Paint rectangle: .grey$, 0, nBin, -0.05, 1.05
    .rate = 1e-6
    .long = 1e-6
    for .k to nBin
        @binValue: 3, .k
        if binValue.x <> undefined
            .rate = max(.rate, binValue.x)
        endif
        @binValue: 4, .k
        if binValue.x <> undefined
            .long = max(.long, binValue.x)
        endif
    endfor
    @curve: 4, .long, "{0.60, 0.60, 0.60}"
    @curve: 3, .rate, .oc$[1]
    @curve: 1, 1, .oc$[2]
    if cMem > 0
        @curve: 2, 1, .oc$[3]
    endif
    if nVoi > 1
        @curve: 5, 1, "{0.95, 0.60, 0.20}"
    endif
    if spatial
        @curve: 6, 1, "{0.50, 0.30, 0.70}"
    endif
    @titleBox: .y1, .y2, "##Form, measured##  |  red: repetition" + if cMem > 0 then ", green: recall" else "" fi + " (shares)  |  blue: progression (top " + fixed$(.rate, 1) + " units/s)  |  grey: event length (top " + fixed$(1000 * .long, 0) + " ms)" + if nVoi > 1 then "  |  orange: same behaviour" else "" fi + if spatial then "  |  violet: dispersion" else "" fi
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, nBin, -0.05, 1.05
    One mark left: 0, "no", "yes", "no", "0"
    One mark left: 1, "no", "yes", "no", "1"

    # === OUTPUT ===
    if nResult > 0
        .y1 = .y2 + 0.27
        .y2 = .y1 + if nOut > 2 then 0.14 * nOut else 0.65 fi
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
        Paint rectangle: .grey$, 0, 1, 0, 1
        @drawWave: mixOut, "{0.48, 0.33, 0.72}", .y1, .y2, .outDur
        @titleBox: .y1, .y2, "##Output##  |  " + fixed$(.outDur, 2) + " s, " + string$(nOut) + " channel(s), peak " + fixed$(peakAfter, 2)
    endif
    @timeMarks: .y1, .y2, .outDur

    # === SUMMARY ===
    .y1 = .y2 + 0.32
    .y2 = .y1 + 0.72
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.28, 0.28, 0.28}"
    Text: 0.01, "left", 0.84, "half", "##Summary##  P " + fixed$(cProb, 2) + "  |  dynamics: " + dynName$[cDyn] + "  |  variation: " + n_variation$[variation] + " " + fixed$(cVar, 2) + "  |  memory " + fixed$(cMem, 2) + "  |  form: " + trajName$[cTraj]
    Text: 0.01, "left", 0.60, "half", "Events " + string$(nEv) + ": advance " + string$(nAdv) + ", repeat " + string$(nRep) + ", recall " + string$(nRecall) + ", resume " + string$(nResume) + ", return " + string$(nReturn) + "  |  temporal resistance " + fixed$(resistance, 2)
    Text: 0.01, "left", 0.36, "half", "Voices " + string$(nVoi) + if nVoi > 1 then ": " + n_voice_relationship$[voice_relationship] + ", same behaviour " + fixed$(agreement, 2) + ", same place " + fixed$(samePlace, 2) else "" fi + "  |  scale: " + n_repetition_scale$[repetition_scale]
    Text: 0.01, "left", 0.12, "half", "Source: " + string$(uFull[0]) + " of " + string$(nU) + " units complete  |  " + n_progression$[progression] + ", " + fixed$(outSamples / regionN, 2) + " x the source" + "  |  seed " + string$(usedSeed)
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 10
    Select outer viewport: 0, 8, 0, .y2 + 0.15
endproc
