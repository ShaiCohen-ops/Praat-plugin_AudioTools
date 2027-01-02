# ============================================================
# Praat AudioTools - Beat-Synced_ZigZag.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.0.1 (2027) - temporal polarity and directional counterpoint
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Composition with the direction of time. The Sound is divided into
#   segments; every segment has a temporal polarity:
#       +1 = forward,  -1 = reversed (the same samples, read backwards)
#   Patterns of polarity (directional motifs), the morphology of the
#   segments, nested reversals, several voices and the movement in space are
#   separate layers of one event plan. Playback speed never changes; there
#   is no filter, stretch, pitch shift, delay line or reverberation.
#
# The eight layers, in the order in which they are computed:
#   1 segmentation        integer sample borders; a partition of the source
#   2 morphology          energy, brightness and novelty trajectories
#   3 directional syntax  motifs, development, recall
#   4 hierarchy           macro x meso x micro; resolution over time
#   5 counterpoint        relations between the voices
#   6 form                trajectories over the sequence
#   7 space               position x(t), with its own polarity
#   8 realization         one pass over the finished plan
#
# Priority of the rules that decide a polarity (later rules win):
#   motif -> morphology -> reversal strength and formal trajectory
#   -> symmetry -> relation to voice 1 -> convergence with voice 1
#
# Nested reversal: reversing a group reverses the ORDER of its children and
# the direction INSIDE each child. Final polarity = macro * meso * micro;
# the order of the children follows the product of the signs above them.
#
# The metrical grid is calculated from a tempo or from a number of bars. The
# script does not track beats. Onset detection finds acoustic onsets only.
#
# Changelog v1.0.1 (2027): user interface only
#   - Main form: 13 fields instead of 23.
#   - The Advanced_settings menu opens one dialog directly, or all in order. The Next_step menu in each dialog runs the script or opens
#     another dialog; earlier changes are kept. Segmentation & Morphology is
#     divided over two windows, so that each one fits on a laptop screen.
#   - Every parameter that left the main form is in a dialog. Symmetry,
#     Number_of_cycles and the source channels moved between dialogs.
#   - Priority: defaults, preset (applied once), main form, dialogs, checks.
#     "Standards" gives one dialog the values it had when the script started;
#     it no longer applies the preset again.
#   - Presets and engine are unchanged. Regression against v1.0 with fixed
#     seeds: 134 pairs of runs (29 presets, mono and stereo;
#     menus, numbers and moved fields) gave identical samples, tables and
#     reports in Praat 6.4.06.
#   - Calls with runScript need the 13 new arguments.
#
# Changelog v1.0 (2027): new compositional architecture
#   CORRECTED
#   - Segment borders are integer samples. v0.4.1 cut by time and could
#     repeat or lose a sample at a border (confirmed by test).
#   - A remainder of one sample is kept. v0.4.1 dropped it.
#   - Joins may be hard (as before), edge-faded, or a transition that keeps
#     the timeline. v0.4.1 had hard joins only. The old presets stay hard.
#   - Info and figure say that the grid is calculated, not detected.
#   NEW
#   - One engine. The old effect is the motif "R F" in one voice.
#   - Segmentation: metrical grid with offset, grid pulled to onsets,
#     TextGrid / PointProcess, onsets, acoustic gestures.
#   - Motifs, operations, mutation, recall; morphological strategies;
#     symmetry; macro / meso / micro reversal; changing resolution.
#   - 1-8 voices: parallel, complementary, independent, dialogue, canon,
#     multi-scale; convergence and divergence.
#   - Spatial polarity, independent of temporal polarity; stereo, or a ring
#     of 4 or 8 loudspeakers; separate voices.
#   - Random seed, tables, measured relations, new figure.
#   CHANGED
#   - The form. A field left at "auto" or -1 follows the preset or mode; any
#     other value wins, in every preset. (In v0.4.1 a preset overruled the
#     Subdivision field.) Calls with runScript need the new arguments.
#   - "Tail only" is now Process_from = 0.5 in the first advanced dialog.
#
# Changelog v0.4.1:
#   Visualization-only alignment with the Praat AudioTools library:
#   - Unified title/subtitle, Source, transformation map, Output, Summary layout.
#   - Replaced the old bottom colour strip/legend with a direct segment-direction map.
#   - Full segments show playback direction with in-place arrows; untouched head/tail are explicit.
#   - Escaped underscores in displayed source names.
#   - No DSP or timing changes.
#
# Changelog v0.4:
#   DSP / timing / correctness:
#   - FIXED Tail mode concatenation order. Praat concatenates selected
#     Sounds in Object-list order, not selection order. The head is now
#     created before processed segments so output order is guaranteed:
#       head -> zigzag segments -> trailing remainder.
#   - FIXED 6/8 timing. BPM is treated as quarter-note BPM throughout;
#     therefore one 6/8 bar contains 3 quarter-note units, not 6.
#   - Tail mode is now beat/subdivision-synced: processing starts at the
#     first subdivision boundary at or after the midpoint.
#   - Renamed misleading "Auto-detect from duration" to "Fit bars to
#     duration": this mode derives tempo from duration + declared bar count;
#     it does not detect beats from audio content.
#   - Added minimum segment-duration and maximum segment-count guards.
#   - FIXED reversed-segment count in Info/visualization for odd counts
#     (odd-numbered segments are reversed, so count is ceiling(N/2)).
#   - Visualization title/legend/key now set explicit normalized Axes so
#     text placement cannot inherit stale axes from another panel.
#   - Trailing-duration arithmetic is clamped against floating-point drift.
#
# Changelog v0.3:
#   - Fix: trailing partial segment was silently dropped, shortening the
#     result. Now preserved (appended un-reversed) by default via toggle.
#   - Fix: visualization marked segment boundaries with lines but the
#     legend named regions; now shades reversed/forward regions as a strip.
#   - Removed a dead colour assignment in the viz marker block.
#
# Changelog v0.2:
#   - Added presets
#   - Added visualization
#   - Added play option
#   - Improved info output
# ============================================================

form Beat-Synced ZigZag v1.0.1
    comment "auto", -1 and 0 voices = the value of the preset or mode
    optionmenu Preset: 1
        option Custom
        option Beat Stutter (quarter notes)
        option Fast Glitch (16ths)
        option Ultra Glitch (32nds)
        option Bar Flip (whole bars)
        option Eighth Note Bounce
        option Tail Only (from midpoint)
        option Reversed Articulation
        option Preserved Gestures
        option Directional Motifs
        option Directional Dialogue
        option Temporal Mirrors
        option Polyphonic Time
        option Nested Time
        option From Gesture to Matter
        option From Matter to Gesture
        option Temporal Turbulence
        option Directional Convergence
        option Directional Divergence
        option Remembered Directions
        option Departure and Return
        option Spatial Mirrors
        option Counter-Motion
        option Spatial Canon
        option Temporal Gathering / Spatial Dispersal
        option Temporal Dispersal / Spatial Gathering
        option Spatialized Fragmentation
        option Spatiotemporal Arch
        option Polyphonic Articulation
    optionmenu Mode: 1
        option auto
        option Alternating ZigZag
        option Directional Syntax
        option Morphological Reversal
        option Directional Counterpoint
        option Hierarchical Reversal
        option Temporal Symmetry
        option Directional Memory
        option Adaptive Resolution
        option Temporal Evolution
        option Spatiotemporal Counterpoint
    integer Number_of_voices_(0_=_auto) 0
    optionmenu Subdivision: 1
        option auto
        option Bars (whole bars)
        option Beats (quarter notes)
        option Eighth notes
        option Sixteenth notes
        option Thirty-second notes
    real Reversal_strength_(0-1) -1
    real Morphological_coupling_(0-1) -1
    optionmenu Formal_trajectory: 1
        option auto
        option Stationary
        option Increasing reversal
        option Decreasing reversal
        option Departure and return
        option From gesture to matter
        option From matter to gesture
        option Voices converge
        option Voices diverge (one to many)
        option Converge and diverge
        option Symmetrical arch
        option Cyclic transformation
        option Episodic directionality
    optionmenu Spatial_mode: 1
        option auto
        option Neutral (no movement)
        option Position follows polarity
        option Coupled directions
        option Inverse coupling
        option Independent movement
        option Spatial mirror
        option Spatial canon
        option Spatial counterpoint
        option Fixed voice positions
        option Hierarchical movement
    real Spatial_extent_(0-1) -1
    real Spatiotemporal_coupling_(0-1) -1
    optionmenu Advanced_settings: 1
        option Use current preset settings
        option Segmentation & Morphology
        option Directional Syntax & Memory
        option Hierarchy, Voices & Form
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
maxBase = 10000
maxEvents = 20000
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
@standards: 0
@modeDefaults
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
@describeBase
timeAnalysis = stopwatch
@planVoices
@planSpace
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
# NAMES
# ============================================================
procedure names
    presetName$[1] = "Custom"
    presetName$[2] = "Beat Stutter"
    presetName$[3] = "Fast Glitch"
    presetName$[4] = "Ultra Glitch"
    presetName$[5] = "Bar Flip"
    presetName$[6] = "Eighth Note Bounce"
    presetName$[7] = "Tail Only"
    presetName$[8] = "Reversed Articulation"
    presetName$[9] = "Preserved Gestures"
    presetName$[10] = "Directional Motifs"
    presetName$[11] = "Directional Dialogue"
    presetName$[12] = "Temporal Mirrors"
    presetName$[13] = "Polyphonic Time"
    presetName$[14] = "Nested Time"
    presetName$[15] = "From Gesture to Matter"
    presetName$[16] = "From Matter to Gesture"
    presetName$[17] = "Temporal Turbulence"
    presetName$[18] = "Directional Convergence"
    presetName$[19] = "Directional Divergence"
    presetName$[20] = "Remembered Directions"
    presetName$[21] = "Departure and Return"
    presetName$[22] = "Spatial Mirrors"
    presetName$[23] = "Counter-Motion"
    presetName$[24] = "Spatial Canon"
    presetName$[25] = "Temporal Gathering, Spatial Dispersal"
    presetName$[26] = "Temporal Dispersal, Spatial Gathering"
    presetName$[27] = "Spatialized Fragmentation"
    presetName$[28] = "Spatiotemporal Arch"
    presetName$[29] = "Polyphonic Articulation"
    modeName$[1] = "Alternating ZigZag"
    modeName$[2] = "Directional Syntax"
    modeName$[3] = "Morphological Reversal"
    modeName$[4] = "Directional Counterpoint"
    modeName$[5] = "Hierarchical Reversal"
    modeName$[6] = "Temporal Symmetry"
    modeName$[7] = "Directional Memory"
    modeName$[8] = "Adaptive Resolution"
    modeName$[9] = "Temporal Evolution"
    modeName$[10] = "Spatiotemporal Counterpoint"
    segName$[1] = "metrical grid (calculated)"
    segName$[2] = "metrical grid pulled to onsets"
    segName$[3] = "explicit grid"
    segName$[4] = "acoustic onsets"
    segName$[5] = "acoustic gestures"
    subName$[1] = "bars"
    subName$[2] = "beats"
    subName$[3] = "8ths"
    subName$[4] = "16ths"
    subName$[5] = "32nds"
    sigName$[1] = "4/4"
    sigName$[2] = "3/4"
    sigName$[3] = "6/8"
    sigName$[4] = "5/4"
    relName$[1] = "parallel"
    relName$[2] = "complementary"
    relName$[3] = "independent"
    relName$[4] = "dialogue"
    relName$[5] = "canon"
    relName$[6] = "multi-scale"
    synName$[1] = "alternating"
    synName$[2] = "paired groups"
    synName$[3] = "directional motif"
    synName$[4] = "progressive reversal"
    synName$[5] = "progressive restoration"
    synName$[6] = "directional palindrome"
    synName$[7] = "all reversed"
    synName$[8] = "all forward"
    synName$[9] = "random"
    trajName$[1] = "stationary"
    trajName$[2] = "increasing reversal"
    trajName$[3] = "decreasing reversal"
    trajName$[4] = "departure and return"
    trajName$[5] = "from gesture to matter"
    trajName$[6] = "from matter to gesture"
    trajName$[7] = "voices converge"
    trajName$[8] = "voices diverge"
    trajName$[9] = "converge and diverge"
    trajName$[10] = "symmetrical arch"
    trajName$[11] = "cyclic transformation"
    trajName$[12] = "episodic directionality"
    spaName$[1] = "neutral"
    spaName$[2] = "position follows polarity"
    spaName$[3] = "coupled directions"
    spaName$[4] = "inverse coupling"
    spaName$[5] = "independent movement"
    spaName$[6] = "spatial mirror"
    spaName$[7] = "spatial canon"
    spaName$[8] = "spatial counterpoint"
    spaName$[9] = "fixed voice positions"
    spaName$[10] = "hierarchical movement"
    boundName$[1] = "hard"
    boundName$[2] = "edge smoothing"
    boundName$[3] = "transition, timeline kept"
    strName$[1] = "inversion"
    strName$[2] = "preservation"
    strName$[3] = "selective (threshold)"
    strName$[4] = "directional contrast"
    strName$[5] = "complementarity with voice 1"
    strName$[6] = "abstraction (pace of the motif)"
    desName$[1] = "energy or brightness asymmetry"
    desName$[2] = "energy asymmetry"
    desName$[3] = "brightness asymmetry"
    desName$[4] = "onset salience"
    desName$[5] = "instability (mean novelty)"
    opName$[1] = "none"
    opName$[2] = "rotation"
    opName$[3] = "retrograde"
    opName$[4] = "polarity inversion"
    opName$[5] = "retrograde inversion"
    opName$[6] = "expansion"
    opName$[7] = "contraction"
    opName$[8] = "exchange of halves"
    symName$[1] = "none"
    symName$[2] = "directional palindrome"
    symName$[3] = "complementary symmetry"
    symName$[4] = "progressive symmetry"
    symName$[5] = "nested palindromes"
    symName$[6] = "structural mirror (order)"
    symName$[7] = "complete audio mirror"
    pathName$[1] = "constant"
    pathName$[2] = "fragmentation"
    pathName$[3] = "coalescence"
    pathName$[4] = "fragmentation and restoration"
    pathName$[5] = "morphological"
    pathName$[6] = "episodic"
    canonName$[1] = "pattern only, on the same passage"
    canonName$[2] = "pattern and material, later entry"
    canonName$[3] = "pattern with other material, later entry"
    canonName$[4] = "rotated motif"
    formName$[1] = "stationary"
    formName$[2] = "dispersal"
    formName$[3] = "gathering"
    formName$[4] = "dispersal and return"
    shapeName$[1] = "static"
    shapeName$[2] = "linear"
    shapeName$[3] = "accelerating"
    shapeName$[4] = "decelerating"
    shapeName$[5] = "arch"
    shapeName$[6] = "return"
    shapeName$[7] = "oscillating"
    shapeName$[8] = "control points"
    oppName$[1] = "reflection -x(t)"
    oppName$[2] = "trajectory reversal x(T-t)"
    oppName$[3] = "both -x(T-t)"
    contName$[1] = "continuous path"
    contName$[2] = "independent, with glide"
    contName$[3] = "return to the centre"
    contName$[4] = "independent, with jumps"
    kindName$[1] = "calculated"
    kindName$[2] = "moved_to_onset"
    kindName$[3] = "explicit"
    kindName$[4] = "onset"
    kindName$[5] = "gesture"
    gainName$[1] = "natural"
    gainName$[2] = "attenuate only against clipping"
    gainName$[3] = "normalize to the target peak"
endproc

# ============================================================
# DEFAULTS
# ============================================================
procedure standards: .page
    if .page = 0
        cMode = 1
        cSeg = 1
        cSub = 2
        cVoices = 1
        cRel = 1
        cSyn = 1
        cStrength = -1
        cCoup = 0
        cTraj = 1
        cSpa = 1
        cExt = 0.8
        cST = 1
        cBound = 1
    endif
    if .page = 0 or .page = 1
        bpm_mode = 1
        number_of_bars = 4
        manual_bpm = 120
        time_signature = 1
        grid_offset_s = 0
        process_from = 0
        process_to = 1
        maximum_displacement_ms = 80
        onset_alignment = 1
        grid_preservation = 0.3
        onset_threshold = 0.25
        gesture_dip_dB = 6
        minimum_gesture_ms = 80
        minimum_segment_ms = 10
        analysis_window_ms = 20
        analysis_step_ms = 5
        strategy = 1
        descriptor = 1
        asymmetry_threshold = 0.3
    endif
    if .page = 0 or .page = 2
        motif$ = "FFRFRR"
        voice_motifs$ = "auto"
        motif_operation = 1
        mutation_probability = 0
        mutation_strength = 0.3
        motif_preservation = 0.5
        recall_probability = 0
        memory_depth = 4
        memory_strength = 1
        symmetry = 1
        segment_order = 1
    endif
    if .page = 0 or .page = 3
        hierarchy_depth = 1
        macro_group = 0
        macro_motif$ = "RF"
        micro_divisions = 2
        micro_motif$ = "RF"
        resolution_path = 1
        coarse_levels = 2
        fine_levels = 2
        voice_levels$ = "auto"
        voice_material = 1
        canon_type = 1
        canon_delay = 4
        dialogue_phrase = 4
        formal_sections = 4
        number_of_cycles = 1
    endif
    if .page = 0 or .page = 4
        trajectory_shape = 2
        control_points$ = "0, 1, 0.3, 0.8"
        opposite_movement = 1
        continuity = 1
        glide_ms = 15
        spatial_motif$ = "FFRFR"
        voice_positions$ = "auto"
        spatial_form = 1
        spatial_morphology = 0
        swap_sides = 0
        source_channels = 1
        source_channel = 1
    endif
    if .page = 0 or .page = 5
        cLayout = 1
        random_seed = 0
        cOutput = 1
        keep_trailing_audio = 1
        smoothing_ms = 4
        gain_policy = 2
        target_peak = 0.95
        keep_tables = 0
    endif
endproc

# Only the layers that define a mode are switched on. Mode numbers here are
# one lower than in the menu of the form, where 1 is "auto".
procedure modeDefaults
    if mode > 1
        cMode = mode - 1
    endif
    @modeLayers
endproc

procedure modeLayers
    if cMode = 2
        cSyn = 3
        cBound = 3
        mutation_probability = 0.5
    elsif cMode = 3
        cSeg = 5
        cCoup = 1
        cBound = 3
    elsif cMode = 4
        cVoices = 2
        cRel = 2
        cSyn = 3
        cSpa = 9
        cBound = 3
    elsif cMode = 5
        cSyn = 3
        hierarchy_depth = 3
        cBound = 3
    elsif cMode = 6
        cSyn = 6
        cBound = 3
    elsif cMode = 7
        cSyn = 3
        mutation_probability = 0.6
        recall_probability = 0.35
        cBound = 3
    elsif cMode = 8
        resolution_path = 4
        cBound = 3
    elsif cMode = 9
        cSyn = 3
        cTraj = 4
        cBound = 3
    elsif cMode = 10
        cVoices = 3
        cRel = 3
        cSyn = 3
        cSpa = 8
        cBound = 3
    endif
endproc

procedure applyPreset
    if preset = 1
        # Custom: the mode decides
    elsif preset = 2
        cSub = 2
    elsif preset = 3
        cSub = 4
    elsif preset = 4
        cSub = 5
    elsif preset = 5
        cSub = 1
    elsif preset = 6
        cSub = 3
    elsif preset = 7
        cSub = 2
        process_from = 0.5
    else
        presetMode# = { 3, 3, 2, 4, 6, 4, 5, 8, 8, 8, 9, 9, 7, 9, 10, 10, 10, 10, 10, 10, 10, 4 }
        if mode = 1
            cMode = presetMode#[preset - 7]
            @modeLayers
        endif
    endif
    if preset = 8
        cSyn = 8
        strategy = 1
    elsif preset = 9
        cSyn = 8
        strategy = 2
    elsif preset = 10
        cSub = 3
        mutation_probability = 0.6
        motif_preservation = 0.6
    elsif preset = 11
        cSeg = 2
        cRel = 4
        motif$ = "RRRF"
        dialogue_phrase = 4
    elsif preset = 12
        # palindromic polarities, then the whole piece mirrored sample by sample
        cSub = 3
        motif$ = "FFRFR"
        symmetry = 7
    elsif preset = 13
        cVoices = 4
        cRel = 3
        cSub = 3
        voice_material = 2
    elsif preset = 14
        cSub = 3
        motif$ = "FRFF"
        macro_motif$ = "FR"
        micro_motif$ = "FR"
    elsif preset = 15
        cTraj = 5
        cSyn = 1
        resolution_path = 2
        fine_levels = 3
    elsif preset = 16
        cTraj = 6
        cSyn = 1
        resolution_path = 3
        fine_levels = 3
    elsif preset = 17
        cVoices = 3
        cRel = 6
        cTraj = 12
        cSyn = 3
        resolution_path = 6
        voice_material = 2
        cSpa = 9
    elsif preset = 18
        cVoices = 3
        cRel = 3
        cSub = 3
        cTraj = 7
        cSpa = 9
    elsif preset = 19
        cVoices = 3
        cRel = 3
        cSub = 3
        cTraj = 8
        cSpa = 9
    elsif preset = 20
        # short segments, so that there are enough statements to recall
        cSub = 4
    elsif preset = 21
        cSub = 3
        cSyn = 7
        cTraj = 4
    elsif preset = 22
        cVoices = 2
        cRel = 2
        cSpa = 6
    elsif preset = 23
        cVoices = 1
        cSpa = 4
        cSeg = 5
        cSyn = 1
    elsif preset = 24
        cVoices = 3
        cRel = 5
        cSpa = 7
        cSub = 3
        canon_type = 3
        canon_delay = 4
    elsif preset = 25
        cTraj = 7
        cSub = 3
        spatial_form = 2
    elsif preset = 26
        cTraj = 8
        cSub = 3
        spatial_form = 3
    elsif preset = 27
        cVoices = 1
        cSyn = 1
        cTraj = 5
        resolution_path = 2
        fine_levels = 2
        cSpa = 10
    elsif preset = 28
        cVoices = 2
        cRel = 3
        cSub = 3
        cTraj = 10
        cSpa = 8
        spatial_form = 4
    elsif preset = 29
        cVoices = 3
        cSeg = 5
        cRel = 3
        # voice 1 follows the motif; voice 2 answers in pairs of gestures and
        # voice 3 in halves of gestures, each against the energy of voice 1
        voice_levels$ = "0, -1, 1"
        cCoup = 1
        strategy = 5
        cSpa = 8
        cST = 0
        spatial_morphology = 1
    endif
endproc

procedure overrides
    if subdivision > 1
        cSub = subdivision - 1
    endif
    if number_of_voices > 0
        cVoices = number_of_voices
    endif
    if reversal_strength >= 0
        cStrength = reversal_strength
    endif
    if morphological_coupling >= 0
        cCoup = morphological_coupling
    endif
    if formal_trajectory > 1
        cTraj = formal_trajectory - 1
    endif
    # a trajectory of resolution needs a path of resolution
    if cTraj = 5 and resolution_path = 1
        resolution_path = 2
    elsif cTraj = 6 and resolution_path = 1
        resolution_path = 3
    elsif cTraj = 12 and resolution_path = 1
        resolution_path = 6
    endif
    if spatial_mode > 1
        cSpa = spatial_mode - 1
    endif
    if spatial_extent >= 0
        cExt = spatial_extent
    endif
    if spatiotemporal_coupling >= 0
        cST = spatiotemporal_coupling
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
    .page = if advanced_settings = 2 or advanced_settings = 7 then 1 else advanced_settings fi
    .until = if advanced_settings = 2 then 2 else if advanced_settings = 7 then 6 else 0 fi fi
    .start$ = presetName$[preset]
    while .page > 0
        # Next_step: 1 = run, 2 to 7 = windows 1 to 6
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
    segmentation = cSeg
    beginPause: "Segmentation - " + .start$
        optionmenu: "Segmentation", segmentation
            option: "Metrical grid"
            option: "Metrical grid pulled to onsets"
            option: "TextGrid or PointProcess"
            option: "Acoustic onsets"
            option: "Acoustic gestures"
        optionmenu: "Bpm mode", bpm_mode
            option: "Fit bars to duration"
            option: "Manual BPM"
        positive: "Number of bars", string$(number_of_bars)
        positive: "Manual bpm", string$(manual_bpm)
        optionmenu: "Time signature", time_signature
            option: "4/4"
            option: "3/4"
            option: "6/8"
            option: "5/4"
        real: "Grid offset s", string$(grid_offset_s)
        real: "Process from", string$(process_from)
        real: "Process to", string$(process_to)
        real: "Maximum displacement ms", string$(maximum_displacement_ms)
        real: "Onset alignment", string$(onset_alignment)
        real: "Grid preservation", string$(grid_preservation)
        positive: "Minimum gesture ms", string$(minimum_gesture_ms)
        positive: "Minimum segment ms", string$(minimum_segment_ms)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cSeg = segmentation
    endif
endproc

procedure dialog2: .start$
    beginPause: "Morphology - " + .start$
        real: "Onset threshold", string$(onset_threshold)
        positive: "Gesture dip dB", string$(gesture_dip_dB)
        positive: "Analysis window ms", string$(analysis_window_ms)
        positive: "Analysis step ms", string$(analysis_step_ms)
        optionmenu: "Strategy", strategy
            option: "Inversion: reverse the asymmetric"
            option: "Preservation: reverse the stable"
            option: "Selective: above the threshold"
            option: "Contrast: rise and fall in turn"
            option: "Complementarity with voice 1"
            option: "Abstraction: pace of the motif"
        optionmenu: "Descriptor", descriptor
            option: "Energy or brightness asymmetry"
            option: "Energy asymmetry"
            option: "Brightness asymmetry"
            option: "Onset salience"
            option: "Instability"
        real: "Asymmetry threshold", string$(asymmetry_threshold)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
endproc

procedure dialog3: .start$
    directional_syntax = cSyn
    beginPause: "Directional Syntax & Memory - " + .start$
        optionmenu: "Directional syntax", directional_syntax
            option: "Alternating (R F)"
            option: "Paired groups (F F R R)"
            option: "Directional motif"
            option: "Progressive reversal"
            option: "Progressive restoration"
            option: "Directional palindrome"
            option: "All reversed"
            option: "All forward"
            option: "Random"
        comment: "Motifs: F = forward, R = reversed, ? = drawn by chance"
        sentence: "Motif", motif$
        comment: "Motifs of voices 2, 3 ... separated by /  (auto = built in)"
        sentence: "Voice motifs", voice_motifs$
        optionmenu: "Motif operation", motif_operation
            option: "None"
            option: "Rotation"
            option: "Retrograde"
            option: "Polarity inversion"
            option: "Retrograde inversion"
            option: "Expansion"
            option: "Contraction"
            option: "Exchange of halves"
        real: "Mutation probability", string$(mutation_probability)
        real: "Mutation strength", string$(mutation_strength)
        real: "Motif preservation", string$(motif_preservation)
        real: "Recall probability", string$(recall_probability)
        natural: "Memory depth", string$(memory_depth)
        real: "Memory strength", string$(memory_strength)
        optionmenu: "Segment order", segment_order
            option: "As in the source"
            option: "Last segment first"
        natural: "Number of cycles", string$(number_of_cycles)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cSyn = directional_syntax
    endif
endproc

procedure dialog4: .start$
    voice_relationship = cRel
    beginPause: "Hierarchy, Voices & Form - " + .start$
        optionmenu: "Voice relationship", voice_relationship
            option: "Parallel"
            option: "Complementary"
            option: "Independent"
            option: "Dialogue"
            option: "Canon"
            option: "Multi-scale"
        optionmenu: "Voice material", voice_material
            option: "All voices on the same passage"
            option: "Each voice starts elsewhere"
        sentence: "Voice levels", voice_levels$
        optionmenu: "Canon type", canon_type
            option: "Pattern only, same passage"
            option: "Pattern and material, later entry"
            option: "Pattern, other material, later entry"
            option: "Rotated motif"
        natural: "Canon delay", string$(canon_delay)
        natural: "Dialogue phrase", string$(dialogue_phrase)
        optionmenu: "Hierarchy depth", hierarchy_depth
            option: "1: segments"
            option: "2: groups and segments"
            option: "3: groups, segments, parts"
        integer: "Macro group", string$(macro_group)
        sentence: "Macro motif", macro_motif$
        natural: "Micro divisions", string$(micro_divisions)
        sentence: "Micro motif", micro_motif$
        optionmenu: "Resolution path", resolution_path
            option: "Constant"
            option: "Fragmentation"
            option: "Coalescence"
            option: "Fragmentation and restoration"
            option: "Morphological"
            option: "Episodic"
        integer: "Coarse levels", string$(coarse_levels)
        integer: "Fine levels", string$(fine_levels)
        optionmenu: "Symmetry", symmetry
            option: "None"
            option: "Directional palindrome"
            option: "Complementary symmetry"
            option: "Progressive symmetry"
            option: "Nested palindromes"
            option: "Structural mirror (doubles the length)"
            option: "Complete audio mirror (doubles)"
        natural: "Formal sections", string$(formal_sections)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cRel = voice_relationship
    endif
endproc

procedure dialog5: .start$
    output_channels = cLayout
    beginPause: "Spatial Organization - " + .start$
        optionmenu: "Output channels", output_channels
            option: "auto"
            option: "Mono"
            option: "Stereo"
            option: "Four channels (ring)"
            option: "Eight channels (ring)"
        optionmenu: "Trajectory shape", trajectory_shape
            option: "Static"
            option: "Linear"
            option: "Accelerating"
            option: "Decelerating"
            option: "Arch"
            option: "Return"
            option: "Oscillating"
            option: "Control points"
        sentence: "Control points", control_points$
        optionmenu: "Opposite movement", opposite_movement
            option: "Reflection -x(t)"
            option: "Trajectory reversal x(T-t)"
            option: "Both -x(T-t)"
        optionmenu: "Continuity", continuity
            option: "Continuous path"
            option: "Independent, with glide"
            option: "Return to the centre"
            option: "Independent, with jumps"
        positive: "Glide ms", string$(glide_ms)
        comment: "Movement where it is independent of time: F = left to right"
        sentence: "Spatial motif", spatial_motif$
        comment: "Voice positions from -1 to 1, separated by commas"
        sentence: "Voice positions", voice_positions$
        optionmenu: "Spatial form", spatial_form
            option: "Stationary"
            option: "Dispersal"
            option: "Gathering"
            option: "Dispersal and return"
        real: "Spatial morphology", string$(spatial_morphology)
        boolean: "Swap sides", swap_sides
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cLayout = output_channels
    endif
endproc

procedure dialog6: .start$
    output = cOutput
    boundaries = cBound
    beginPause: "Output Settings - " + .start$
        optionmenu: "Output", output
            option: "Mix"
            option: "Mix and separate voices"
            option: "Separate voices"
            option: "Structure only (no sound)"
        optionmenu: "Boundaries", boundaries
            option: "Hard"
            option: "Edge smoothing"
            option: "Transition (timeline kept)"
        positive: "Smoothing ms", string$(smoothing_ms)
        boolean: "Keep trailing audio", keep_trailing_audio
        optionmenu: "Source channels", source_channels
            option: "Keep (each channel is moved)"
            option: "Mix to mono"
            option: "Use one channel"
        natural: "Source channel", string$(source_channel)
        optionmenu: "Gain policy", gain_policy
            option: "Natural"
            option: "Attenuate only against clipping"
            option: "Normalize to the target peak"
        positive: "Target peak", string$(target_peak)
        boolean: "Keep tables", keep_tables
        comment: "Seed 0 = a new seed every time; the Info window reports it"
        integer: "Random seed", string$(random_seed)
        optionmenu: "Next step", next_step
            option: "Run"
            option: "Segmentation"
            option: "Morphology"
            option: "Directional Syntax & Memory"
            option: "Hierarchy, Voices & Form"
            option: "Spatial Organization"
            option: "Output Settings"
    clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
    if clicked = 3
        cOutput = output
        cBound = boundaries
    endif
endproc

# The values at the start, page by page, for the button "Standards"
procedure storeStart
    st1# = { cSeg, bpm_mode, number_of_bars, manual_bpm, time_signature, grid_offset_s, process_from, process_to, maximum_displacement_ms, onset_alignment, grid_preservation, minimum_gesture_ms, minimum_segment_ms }
    st2# = { onset_threshold, gesture_dip_dB, analysis_window_ms, analysis_step_ms, strategy, descriptor, asymmetry_threshold }
    st3# = { cSyn, motif_operation, mutation_probability, mutation_strength, motif_preservation, recall_probability, memory_depth, memory_strength, segment_order, number_of_cycles }
    st3$[1] = motif$
    st3$[2] = voice_motifs$
    st4# = { cRel, voice_material, canon_type, canon_delay, dialogue_phrase, hierarchy_depth, macro_group, micro_divisions, resolution_path, coarse_levels, fine_levels, symmetry, formal_sections }
    st4$[1] = voice_levels$
    st4$[2] = macro_motif$
    st4$[3] = micro_motif$
    st5# = { cLayout, trajectory_shape, opposite_movement, continuity, glide_ms, spatial_form, spatial_morphology, swap_sides }
    st5$[1] = control_points$
    st5$[2] = spatial_motif$
    st5$[3] = voice_positions$
    st6# = { cOutput, cBound, smoothing_ms, keep_trailing_audio, source_channels, source_channel, gain_policy, target_peak, keep_tables, random_seed }
endproc

procedure restoreStart: .page
    if .page = 1
        cSeg = st1#[1]
        bpm_mode = st1#[2]
        number_of_bars = st1#[3]
        manual_bpm = st1#[4]
        time_signature = st1#[5]
        grid_offset_s = st1#[6]
        process_from = st1#[7]
        process_to = st1#[8]
        maximum_displacement_ms = st1#[9]
        onset_alignment = st1#[10]
        grid_preservation = st1#[11]
        minimum_gesture_ms = st1#[12]
        minimum_segment_ms = st1#[13]
    elsif .page = 2
        onset_threshold = st2#[1]
        gesture_dip_dB = st2#[2]
        analysis_window_ms = st2#[3]
        analysis_step_ms = st2#[4]
        strategy = st2#[5]
        descriptor = st2#[6]
        asymmetry_threshold = st2#[7]
    elsif .page = 3
        cSyn = st3#[1]
        motif_operation = st3#[2]
        mutation_probability = st3#[3]
        mutation_strength = st3#[4]
        motif_preservation = st3#[5]
        recall_probability = st3#[6]
        memory_depth = st3#[7]
        memory_strength = st3#[8]
        segment_order = st3#[9]
        number_of_cycles = st3#[10]
        motif$ = st3$[1]
        voice_motifs$ = st3$[2]
    elsif .page = 4
        cRel = st4#[1]
        voice_material = st4#[2]
        canon_type = st4#[3]
        canon_delay = st4#[4]
        dialogue_phrase = st4#[5]
        hierarchy_depth = st4#[6]
        macro_group = st4#[7]
        micro_divisions = st4#[8]
        resolution_path = st4#[9]
        coarse_levels = st4#[10]
        fine_levels = st4#[11]
        symmetry = st4#[12]
        formal_sections = st4#[13]
        voice_levels$ = st4$[1]
        macro_motif$ = st4$[2]
        micro_motif$ = st4$[3]
    elsif .page = 5
        cLayout = st5#[1]
        trajectory_shape = st5#[2]
        opposite_movement = st5#[3]
        continuity = st5#[4]
        glide_ms = st5#[5]
        spatial_form = st5#[6]
        spatial_morphology = st5#[7]
        swap_sides = st5#[8]
        control_points$ = st5$[1]
        spatial_motif$ = st5$[2]
        voice_positions$ = st5$[3]
    elsif .page = 6
        cOutput = st6#[1]
        cBound = st6#[2]
        smoothing_ms = st6#[3]
        keep_trailing_audio = st6#[4]
        source_channels = st6#[5]
        source_channel = st6#[6]
        gain_policy = st6#[7]
        target_peak = st6#[8]
        keep_tables = st6#[9]
        random_seed = st6#[10]
    endif
endproc

# ============================================================
# CHECKS AND SMALL TOOLS
# ============================================================
procedure note: .s$
    nNotes = nNotes + 1
    note$[nNotes] = .s$
endproc

# stop after the working copy has been made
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

# a motif as a string of F, R and ?
procedure cleanMotif: .s$, .name$
    .s$ = replace_regex$(.s$, "[+f]", "F", 0)
    .s$ = replace_regex$(.s$, "[-r]", "R", 0)
    .s$ = replace_regex$(.s$, "[^FR?]", "", 0)
    if length(.s$) = 0
        exitScript: .name$ + " needs at least one F, R or ?"
    endif
    cleanMotif.r$ = left$(.s$, 64)
endproc

# numbers separated by commas or spaces -> numbers.v#, numbers.n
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

procedure checkSettings
    @limit: "Number of voices", cVoices, 1, maxVoices
    nVoi = limit.y
    if cStrength < 0
        cStrength = if cSyn = 9 then 0.5 else 1 fi
    endif
    @limit: "Reversal strength", cStrength, 0, 1
    cStrength = limit.y
    @limit: "Morphological coupling", cCoup, 0, 1
    cCoup = limit.y
    @limit: "Spatial extent", cExt, 0, 1
    cExt = limit.y
    @limit: "Spatiotemporal coupling", cST, 0, 1
    cST = limit.y
    @limit: "Process from", process_from, 0, 1
    process_from = limit.y
    @limit: "Process to", process_to, 0, 1
    process_to = limit.y
    if process_to <= process_from
        exitScript: "Process_to must be larger than Process_from."
    endif
    @limit: "Onset alignment", onset_alignment, 0, 1
    onset_alignment = limit.y
    @limit: "Grid preservation", grid_preservation, 0, 1
    grid_preservation = limit.y
    @limit: "Maximum displacement (ms)", maximum_displacement_ms, 0, 10000
    maximum_displacement_ms = limit.y
    @limit: "Onset threshold", onset_threshold, 0.02, 0.95
    onset_threshold = limit.y
    @limit: "Analysis window (ms)", analysis_window_ms, 5, 200
    analysis_window_ms = limit.y
    @limit: "Analysis step (ms)", analysis_step_ms, analysis_window_ms / 8, 100
    analysis_step_ms = limit.y
    @limit: "Mutation probability", mutation_probability, 0, 1
    mutation_probability = limit.y
    @limit: "Mutation strength", mutation_strength, 0, 1
    mutation_strength = limit.y
    @limit: "Motif preservation", motif_preservation, 0, 1
    motif_preservation = limit.y
    @limit: "Recall probability", recall_probability, 0, 1
    recall_probability = limit.y
    @limit: "Memory strength", memory_strength, 0, 1
    memory_strength = limit.y
    @limit: "Hierarchy depth", hierarchy_depth, 1, 3
    hierarchy_depth = limit.y
    @limit: "Micro divisions", micro_divisions, 2, 64
    micro_divisions = limit.y
    @limit: "Macro group", macro_group, 0, maxBase
    macro_group = limit.y
    @limit: "Coarse levels", coarse_levels, 0, 6
    coarse_levels = limit.y
    @limit: "Fine levels", fine_levels, 0, 6
    fine_levels = limit.y
    @limit: "Formal sections", formal_sections, 1, 64
    nSec = limit.y
    @limit: "Number of cycles", number_of_cycles, 1, 64
    nCyc = limit.y
    @limit: "Spatial morphology", spatial_morphology, 0, 1
    spatial_morphology = limit.y
    @limit: "Target peak", target_peak, 0.01, 1
    target_peak = limit.y

    @cleanMotif: motif$, "Motif"
    motif$ = cleanMotif.r$
    @cleanMotif: macro_motif$, "Macro motif"
    macro_motif$ = cleanMotif.r$
    @cleanMotif: micro_motif$, "Micro motif"
    micro_motif$ = cleanMotif.r$
    @cleanMotif: spatial_motif$, "Spatial motif"
    spatial_motif$ = cleanMotif.r$
    @numbers: control_points$, "Control points"
    nPts = numbers.n
    if nPts < 2
        exitScript: "Control points: at least two values are needed."
    endif
    pts# = zero#(nPts)
    for .i to nPts
        pts#[.i] = max(0, min(1, numbers.v#[.i]))
    endfor

    # Random numbers: seed 0 draws a seed and reports it, so that every
    # result can be made again.
    usedSeed = random_seed
    if random_seed <= 0
        usedSeed = randomInteger(1, 999999999)
    endif
    random_initializeWithSeedUnsafelyButPredictably(usedSeed)

    # the syntax as a motif
    synMotif$ = motif$
    if cSyn = 1
        synMotif$ = "RF"
    elsif cSyn = 2
        synMotif$ = "FFRR"
    elsif cSyn = 4 or cSyn = 5 or cSyn = 7
        synMotif$ = "R"
    elsif cSyn = 8
        synMotif$ = "F"
    elsif cSyn = 9
        synMotif$ = "????????"
    endif
    # symmetry of the polarities, and mirrors that lengthen the output
    polSym = if symmetry >= 2 and symmetry <= 5 then symmetry else if cSyn = 6 then 2 else 1 fi fi
    if cTraj = 10 and polSym = 1
        # the arch is symmetrical: its second half answers the first
        polSym = 2
    endif
    mirror = if symmetry >= 6 then symmetry - 5 else 0 fi
    @operate: synMotif$, motif_operation
    synMotif$ = operate.r$

    if voice_positions$ <> "auto" and voice_positions$ <> ""
        # only a check here; the values are used in planSpace
        @numbers: voice_positions$, "Voice positions"
    endif

    # own motifs for independent voices, of different lengths
    auto$[2] = "RFFRF"
    auto$[3] = "RRFRFFF"
    auto$[4] = "FRRF"
    auto$[5] = "RFRRFFFRF"
    auto$[6] = "RRF"
    auto$[7] = "FFFRRRFRFFR"
    auto$[8] = "FRFFRRRFFRFRR"
    for .v from 2 to 8
        own$[.v] = auto$[.v]
    endfor
    own$[1] = synMotif$
    if voice_motifs$ <> "auto" and voice_motifs$ <> ""
        .s$ = voice_motifs$ + "/"
        .v = 2
        while index(.s$, "/") > 0 and .v <= 8
            .p = index(.s$, "/")
            .t$ = left$(.s$, .p - 1)
            .s$ = right$(.s$, length(.s$) - .p)
            if length(.t$) > 0
                @cleanMotif: .t$, "Motif of voice " + string$(.v)
                own$[.v] = cleanMotif.r$
            endif
            .v = .v + 1
        endwhile
    endif

    # level of resolution of each voice
    level# = zero#(8)
    if voice_levels$ <> "auto" and voice_levels$ <> ""
        @numbers: voice_levels$, "Voice levels"
        for .v to 8
            level#[.v] = round(numbers.v#[min(.v, numbers.n)])
        endfor
    elsif cRel = 6
        level# = { 0, -1, 1, -2, 2, -3, 3, 0 }
    endif
    if cMode = 1 and nVoi = 1 and cSyn = 1
        suffix$ = subName$[cSub]
    else
        .p$ = if preset > 1 then presetName$[preset] else modeName$[cMode] fi
        suffix$ = replace_regex$(.p$, "[^A-Za-z]+", "_", 0)
    endif
endproc

# operations on a motif string
procedure operate: .s$, .kind
    .n = length(.s$)
    .r$ = .s$
    if .kind = 2
        .r$ = right$(.s$, .n - 1) + left$(.s$, 1)
    elsif .kind = 3
        .r$ = ""
        for .i to .n
            .r$ = mid$(.s$, .i, 1) + .r$
        endfor
    elsif .kind = 4
        .r$ = replace$(.s$, "F", "x", 0)
        .r$ = replace$(.r$, "R", "F", 0)
        .r$ = replace$(.r$, "x", "R", 0)
    elsif .kind = 5
        .r$ = ""
        for .i to .n
            .c$ = mid$(.s$, .i, 1)
            .c$ = if .c$ = "F" then "R" else if .c$ = "R" then "F" else .c$ fi fi
            .r$ = .c$ + .r$
        endfor
    elsif .kind = 6
        .r$ = ""
        for .i to .n
            .r$ = .r$ + mid$(.s$, .i, 1) + mid$(.s$, .i, 1)
        endfor
    elsif .kind = 7
        # every run of equal polarities loses one member, but never its last
        .r$ = ""
        for .i to .n
            .c$ = mid$(.s$, .i, 1)
            .next$ = if .i < .n then mid$(.s$, .i + 1, 1) else "" fi
            .prev$ = if .i > 1 then mid$(.s$, .i - 1, 1) else "" fi
            if .c$ <> .next$ and .c$ = .prev$
                # the last member of a run of two or more
            else
                .r$ = .r$ + .c$
            endif
        endfor
    elsif .kind = 8
        .h = floor(.n / 2)
        .r$ = right$(.s$, .n - .h) + left$(.s$, .h)
    endif
endproc

procedure setChar: .s$, .i, .c$
    .r$ = left$(.s$, .i - 1) + .c$ + right$(.s$, length(.s$) - .i)
endproc

# share of equal places; different lengths count as difference
procedure likeness: .a$, .b$
    .la = length(.a$)
    .lb = length(.b$)
    .k = 0
    for .i to min(.la, .lb)
        .k = .k + (mid$(.a$, .i, 1) = mid$(.b$, .i, 1))
    endfor
    .r = .k / max(.la, .lb)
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
    if source_channels = 3
        if source_channel > nOrigCh
            exitScript: "The Sound has " + string$(nOrigCh) + " channel(s); channel " + string$(source_channel) + " does not exist."
        endif
        src = Extract one channel: source_channel
        policy$ = "channel " + string$(source_channel) + " of the source"
    elsif nOrigCh > 1 and (source_channels = 2 or cLayout = 2)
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

    # output channels. ring = 0: stereo or direct; direct = no spatial gain
    if cLayout = 2 and cSpa > 1
        @note: "Mono output: the spatial mode was switched off"
        cSpa = 1
    endif
    if cLayout = 1
        if cSpa = 1 or cExt = 0
            nOut = nCh
        elsif nCh = 4 or nCh = 8
            nOut = nCh
        else
            nOut = 2
        endif
    elsif cLayout = 2
        nOut = 1
    elsif cLayout = 3
        nOut = 2
    elsif cLayout = 4
        nOut = 4
    else
        nOut = 8
    endif
    ring = if nOut = 4 or nOut = 8 then 1 else 0 fi
    direct = if (cSpa = 1 or cExt = 0) and nOut = nCh then 1 else 0 fi
    if direct = 0 and nCh > 1
        policy$ = policy$ + "; each one is a point of a moving image, so the original image is changed"
    endif
    # place of each source channel relative to the centre of the image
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
# ANALYSIS: one set of trajectories, used by every voice and level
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

# ============================================================
# DESCRIPTORS of any source interval (first sample from 0, length)
#   .asym     asymmetry 0-1: larger of .aE and .aC
#   .aE       sum |E(t) - E(T-t)| / sum (E(t) + E(T-t)), E = amplitude
#   .aC       1 - 2^(-d), d = mean |C(t) - C(T-t)| in octaves, weighted by
#             energy: one octave gives 0.5, two give 0.75
#   .dir      energy direction: -1 all at the start, +1 all at the end
#   .tec      place of the energy centroid, 0-1
#   .trend    slope of brightness, octaves over the segment
#   .nov      mean novelty;  .ons: largest onset salience near the start
# ============================================================
procedure describe: .a, .l
    # the small constants decide ties in the same way in every Praat version
    .f1 = max(1, ceiling((.a / sampleRate - fr1) / frDt - 1e-4) + 1)
    .f2 = min(nF, floor(((.a + .l) / sampleRate - fr1) / frDt + 1e-4) + 1)
    .n = .f2 - .f1 + 1
    .asym = 0
    .aE = 0
    .aC = 0
    .dir = 0
    .tec = 0.5
    .trend = 0
    .nov = 0
    .ons = 0
    .ok = 0
    if .n >= 3 and silent = 0
        .p# = part#(amp#, .f1, .f2)
        .s = sum(.p#)
        if .s > 0.001 * ampMax * .n
            .ok = 1
            .q# = part#(ampR#, nF + 1 - .f2, nF + 1 - .f1)
            .aE = sum(abs#(.p# - .q#)) / (2 * .s)
            .w# = .p# * .q#
            .ws = sum(.w#)
            .c# = part#(cen#, .f1, .f2)
            .d# = part#(cenR#, nF + 1 - .f2, nF + 1 - .f1)
            if .ws > 0
                .aC = 1 - 2 ^ (-sum(.w# * abs#(.c# - .d#)) / .ws)
            endif
            .r# = part#(frIdx#, .f1, .f2)
            .r# = (.r# - (.f1 - 1)) / (.n - 1)
            .dir = sum(.p# * (2 * .r# - 1)) / .s
            .e# = part#(en#, .f1, .f2)
            .es = sum(.e#)
            .tec = sum(.e# * .r#) / .es
            .cm = sum(.e# * .c#) / .es
            .var = sum(.e# * (.r# - .tec) * (.r# - .tec)) / .es
            if .var > 1e-6
                .trend = sum(.e# * (.r# - .tec) * (.c# - .cm)) / .es / .var
            endif
            .asym = max(.aE, .aC)
            .v# = part#(nov#, .f1, .f2)
            .nov = sum(.v#) / .n
        endif
        .g2 = min(.f2, .f1 + max(2, round(0.04 / frDt)))
        .v# = part#(sal#, max(1, .f1 - 1), .g2)
        .ons = min(1, max(.v#))
    endif
    if descriptor = 1
        .use = .asym
    elsif descriptor = 2
        .use = .aE
    elsif descriptor = 3
        .use = .aC
    elsif descriptor = 4
        .use = .ons
    else
        .use = min(1, 2 * .nov)
    endif
endproc

# ============================================================
# SEGMENTATION -> bA# first sample (from 0), bL# length, bK# kind of border
#   kind 1 calculated, 2 moved to an onset, 3 explicit, 4 onset, 5 gesture
# headLen samples before and tailLen after the partition stay forward.
# ============================================================
procedure segmentSource
    edge# = zero#(maxBase + 2)
    eKind# = zero#(maxBase + 2)
    nEdge = 0
    bpm = undefined
    gridN = undefined
    segsPerBar = 1
    offsetN = 0
    nMoved = 0
    sumMove = 0
    maxMove = 0
    bpmSource$ = ""
    minLen = max(1, round(minimum_segment_ms / 1000 * sampleRate))
    if cSeg = 1 or cSeg = 2
        @metricalGrid
        if cSeg = 2
            @pullToOnsets
        endif
    elsif cSeg = 3
        @explicitGrid
    elsif cSeg = 4
        @onsetBorders
    else
        @gestureBorders
    endif

    # part of the sound to process, rounded to borders
    .from = process_from * nSrc
    .to = process_to * nSrc
    .first = 0
    .last = 0
    for .i to nEdge
        if .first = 0 and edge#[.i] >= .from - 1e-6
            .first = .i
        endif
        if edge#[.i] <= .to + 1e-6
            .last = .i
        endif
    endfor
    nBase = .last - .first
    # place of the first processed segment in its bar
    phase = if cSeg <= 2 then (.first - 1) mod segsPerBar else 0 fi
    if .first = 0 or nBase < 1
        @stop: "No complete segment fits in the selected processing range. Use a smaller subdivision, a faster tempo or a larger range."
    endif
    bA# = zero#(nBase)
    bL# = zero#(nBase)
    bK# = zero#(nBase + 1)
    for .i to nBase
        bA#[.i] = edge#[.first + .i - 1]
        bL#[.i] = edge#[.first + .i] - bA#[.i]
        bK#[.i] = eKind#[.first + .i - 1]
    endfor
    bK#[nBase + 1] = eKind#[.last]
    headLen = bA#[1]
    tailStart = edge#[.last]
    tailLen = nSrc - tailStart
    nDropped = 0
    if keep_trailing_audio = 0
        nDropped = tailLen
        tailLen = 0
    endif

    # coarser levels: groups of segments, nested in the bar where there is one
    nGroup = 1
    .u = 1
    if cSeg <= 2
        .left = if cSub = 1 then 1 else segsPerBar fi
        while .left > 1
            .f = 2
            if time_signature = 3 and .left mod 3 = 0 and .left <= 6
                .f = 3
            endif
            while .left mod .f <> 0
                .f = .f + 1
            endwhile
            .u = .u * .f
            .left = .left / .f
            gSize[nGroup] = .u
            nGroup = nGroup + 1
        endwhile
    endif
    while nGroup <= 8
        .u = .u * 2
        gSize[nGroup] = .u
        nGroup = nGroup + 1
    endwhile
    gSize[0] = 1
    if macro_group > 0
        macroSize = macro_group
    elsif cSeg <= 2 and cSub > 1
        macroSize = segsPerBar
    else
        macroSize = 4
    endif
endproc

procedure metricalGrid
    # BPM counts quarter notes in every signature; a 6/8 bar has 3 of them
    quarters = if time_signature = 1 then 4 else if time_signature = 4 then 5 else 3 fi fi
    offsetN = round(grid_offset_s * sampleRate)
    if offsetN < 0 or offsetN >= nSrc
        @stop: "Grid_offset_s must lie inside the sound."
    endif
    if bpm_mode = 1
        .barN = (nSrc - offsetN) / number_of_bars
        bpm = 60 * quarters * sampleRate / .barN
        bpmSource$ = "from the duration"
    else
        bpm = manual_bpm
        .barN = 60 / bpm * quarters * sampleRate
        bpmSource$ = "manual"
    endif
    .q = .barN / quarters
    if cSub = 1
        segsPerBar = 1
        gridN = .barN
    else
        segsPerBar = quarters * 2 ^ (cSub - 2)
        gridN = .barN / segsPerBar
    endif
    if gridN < 2
        @stop: "The subdivision is shorter than two samples. Lower the BPM or use a larger subdivision."
    endif
    .n = floor((nSrc - offsetN) / gridN + 1e-9)
    if .n > maxBase
        @stop: "This setting would create more than " + string$(maxBase) + " segments. Lower the BPM or use a larger subdivision."
    endif
    # every border is rounded from its own time: no drift
    for .i from 0 to .n
        edge#[.i + 1] = min(nSrc, offsetN + round(.i * gridN))
        eKind#[.i + 1] = 1
    endfor
    nEdge = .n + 1
endproc

# A border moves toward the best onset within reach. It never moves further
# than (segment - minimum) / 2, so neighbours cannot cross.
#   score = salience * (1 - preservation * distance / reach)
#   move  = Onset_alignment * (onset - border)
procedure pullToOnsets
    .reach = min(maximum_displacement_ms / 1000 * sampleRate, (gridN - min(minLen, gridN)) / 2 - 1)
    nMoved = 0
    sumMove = 0
    maxMove = 0
    if .reach >= 1
        .lo = 1
        for .i to nEdge
            if edge#[.i] > 0 and edge#[.i] < nSrc
                .best = 0
                .to = 0
                while .lo < nOns and onsS#[.lo] < edge#[.i] - .reach
                    .lo = .lo + 1
                endwhile
                .k = .lo
                .go = if nOns > 0 then 1 else 0 fi
                while .go
                    .d = onsS#[.k] - edge#[.i]
                    if abs(.d) <= .reach
                        .score = onsV#[.k] * (1 - grid_preservation * abs(.d) / .reach)
                        if .score > .best
                            .best = .score
                            .to = .d
                        endif
                    endif
                    .k = .k + 1
                    if .k > nOns
                        .go = 0
                    elsif onsS#[.k] > edge#[.i] + .reach
                        .go = 0
                    endif
                endwhile
                if .best > 0
                    .move = round(onset_alignment * .to)
                    edge#[.i] = edge#[.i] + .move
                    eKind#[.i] = 2
                    nMoved = nMoved + 1
                    sumMove = sumMove + abs(.move)
                    maxMove = max(maxMove, abs(.move))
                endif
            endif
        endfor
    endif
endproc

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

# Gestures: a valley of the energy contour that rises again by at least
# Gesture_dip_dB on both sides, or a strong onset (salience 0.5 or more).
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

# of two borders closer than the minimum, the stronger one stays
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

# descriptors of the basic segments, and their robust range
procedure describeBase
    bAsym# = zero#(nBase)
    bAE# = zero#(nBase)
    bAC# = zero#(nBase)
    bDir# = zero#(nBase)
    bTec# = zero#(nBase)
    bTrend# = zero#(nBase)
    bNov# = zero#(nBase)
    bOns# = zero#(nBase)
    bUse# = zero#(nBase)
    nUnmeasured = 0
    for .i to nBase
        @describe: bA#[.i], bL#[.i]
        bAsym#[.i] = describe.asym
        bAE#[.i] = describe.aE
        bAC#[.i] = describe.aC
        bDir#[.i] = describe.dir
        bTec#[.i] = describe.tec
        bTrend#[.i] = describe.trend
        bNov#[.i] = describe.nov
        bOns#[.i] = describe.ons
        bUse#[.i] = describe.use
        nUnmeasured = nUnmeasured + (describe.ok = 0)
    endfor
    .s# = sort#(bUse#)
    useLow = .s#[max(1, ceiling(0.1 * nBase))]
    useHigh = .s#[max(1, ceiling(0.9 * nBase))]
    .s# = sort#(bNov#)
    novLow = .s#[max(1, ceiling(0.1 * nBase))]
    novHigh = .s#[max(1, ceiling(0.9 * nBase))]
endproc

# 0-1 inside the range of this source; a narrow range is not inflated
procedure relative: .x, .low, .high, .least
    relative.r = max(0, min(1, (.x - .low) / max(.least, .high - .low)))
endproc

# ============================================================
# PLAN: the segments of each voice (arrays m...), then the events (e...)
# ============================================================
procedure planVoices
    nM = 0
    mA# = zero#(maxEvents)
    mL# = zero#(maxEvents)
    mT# = zero#(maxEvents)
    mP# = zero#(maxEvents)
    mB# = zero#(maxEvents)
    mLev# = zero#(maxEvents)
    mProc# = zero#(maxEvents)
    mU# = zero#(maxEvents)
    mSecn# = zero#(maxEvents)
    mStat# = zero#(maxEvents)
    mPos# = zero#(maxEvents)
    mKey# = zero#(maxEvents)
    mCyc# = zero#(maxEvents)
    mAsym# = zero#(maxEvents)
    mDir# = zero#(maxEvents)
    mUse# = zero#(maxEvents)
    mNov# = zero#(maxEvents)
    nEv = 0
    eV# = zero#(maxEvents)
    eA# = zero#(maxEvents)
    eL# = zero#(maxEvents)
    eOn# = zero#(maxEvents)
    eP# = zero#(maxEvents)
    eMac# = zero#(maxEvents)
    eMes# = zero#(maxEvents)
    eMic# = zero#(maxEvents)
    eM# = zero#(maxEvents)
    eProc# = zero#(maxEvents)
    vM1# = zero#(nVoi)
    vM2# = zero#(nVoi)
    vE1# = zero#(nVoi)
    vE2# = zero#(nVoi)
    vDelay# = zero#(nVoi)
    vMirror# = zero#(nVoi)
    nLimited = 0
    nRecall = 0
    nMutation = 0
    nMacroRev = 0
    nMesoRev = 0
    nMicroRev = 0
    for .v to nVoi
        nArch[.v] = 0
        @segmentsOfVoice: .v
        @polarities: .v
    endfor
    for .v to nVoi
        @flatten: .v
    endfor
    outSamples = 0
    for .v to nVoi
        outSamples = max(outSamples, eOn#[vE2#[.v]] + eL#[vE2#[.v]])
    endfor
endproc

# Level 0 is the basic segmentation. Negative levels join neighbours, positive
# levels halve. All levels come from the same borders, so a change of
# resolution leaves no gap and no overlap.
procedure levelAt: .u, .i, .v
    .span = coarse_levels + fine_levels
    .r = 0
    if resolution_path = 2
        .r = -coarse_levels + min(.span, floor((.span + 1) * .u))
    elsif resolution_path = 3
        .r = fine_levels - min(.span, floor((.span + 1) * .u))
    elsif resolution_path = 4
        .r = -coarse_levels + min(.span, floor((.span + 1) * (1 - abs(2 * .u - 1))))
    elsif resolution_path = 5
        @relative: bNov#[.i], novLow, novHigh, 0.05
        .r = -coarse_levels + min(.span, floor((.span + 1) * relative.r))
    elsif resolution_path = 6
        .k = (min(nSec - 1, floor(.u * nSec)) + .v - 1) mod 4
        .r = if .k = 0 then 0 else if .k = 1 then fine_levels else if .k = 2 then -coarse_levels else ceiling(fine_levels / 2) fi fi fi
    endif
    .r = max(-8, min(8, .r + level#[.v]))
endproc

procedure addSegment: .a, .l, .base, .lev, .proc, .cyc
    if nM >= maxEvents
        @stop: "The plan needs more than " + string$(maxEvents) + " events. Use fewer voices, fewer fine levels or a larger subdivision."
    endif
    nM = nM + 1
    mA#[nM] = .a
    mL#[nM] = .l
    mB#[nM] = .base
    mLev#[nM] = .lev
    mProc#[nM] = .proc
    mCyc#[nM] = .cyc
    if .base > 0
        mKey#[nM] = floor((.base - 1 + phase) / macroSize)
        if .lev = 0
            mAsym#[nM] = bAsym#[.base]
            mDir#[nM] = bDir#[.base]
            mUse#[nM] = bUse#[.base]
            mNov#[nM] = bNov#[.base]
        else
            @describe: .a, .l
            mAsym#[nM] = describe.asym
            mDir#[nM] = describe.dir
            mUse#[nM] = describe.use
            mNov#[nM] = describe.nov
        endif
    endif
endproc

procedure segmentsOfVoice: .v
    vM1#[.v] = nM + 1
    .core = tailStart - headLen
    .rot = 0
    if .v > 1 and (voice_material = 2 or (cRel = 5 and canon_type = 3))
        .rot = round((.v - 1) * nBase / nVoi)
    endif
    for .c to nCyc
        if headLen > 0
            @addSegment: 0, headLen, 0, 0, 0, .c
        endif
        .j = 1
        .done = 0
        while .j <= nBase
            .i = (.j - 1 + .rot) mod nBase + 1
            .u = (.c - 1 + .done / .core) / nCyc
            @levelAt: .u, .i, .v
            .lev = levelAt.r
            .take = 1
            if .lev < 0
                .take = gSize[-.lev]
                while .take > 1 and ((.i - 1 + phase) mod .take <> 0 or .i + .take - 1 > nBase or .j + .take - 1 > nBase)
                    .lev = .lev + 1
                    .take = if .lev = 0 then 1 else gSize[-.lev] fi
                endwhile
            endif
            if .lev <= 0
                .last = .i + .take - 1
                .l = bA#[.last] + bL#[.last] - bA#[.i]
                @addSegment: bA#[.i], .l, .i, .lev, 1, .c
            else
                .parts = 2 ^ .lev
                .l = bL#[.i]
                if .l / .parts < minLen and .parts > 1
                    nLimited = nLimited + 1
                endif
                while .parts > 1 and .l / .parts < minLen
                    .parts = .parts / 2
                    .lev = .lev - 1
                endwhile
                for .k to .parts
                    .a1 = round((.k - 1) * .l / .parts)
                    .a2 = round(.k * .l / .parts)
                    @addSegment: bA#[.i] + .a1, .a2 - .a1, .i, .lev, 1, .c
                endfor
            endif
            .done = .done + .l
            .j = .j + .take
        endwhile
        if tailLen > 0
            @addSegment: tailStart, tailLen, 0, 0, 0, .c
        endif
        if segment_order = 2
            @reverseOrder: .v, .c
        endif
    endfor
    vM2#[.v] = nM
endproc

# last processed segment first; the audio inside is not touched
procedure reverseOrder: .v, .c
    .a = 0
    .b = 0
    for .i from vM1#[.v] to nM
        if mCyc#[.i] = .c and mProc#[.i]
            if .a = 0
                .a = .i
            endif
            .b = .i
        endif
    endfor
    while .a < .b
        @swap: .a, .b
        .a = .a + 1
        .b = .b - 1
    endwhile
endproc

procedure swap: .a, .b
    .x = mA#[.a]
    mA#[.a] = mA#[.b]
    mA#[.b] = .x
    .x = mL#[.a]
    mL#[.a] = mL#[.b]
    mL#[.b] = .x
    .x = mB#[.a]
    mB#[.a] = mB#[.b]
    mB#[.b] = .x
    .x = mLev#[.a]
    mLev#[.a] = mLev#[.b]
    mLev#[.b] = .x
    .x = mKey#[.a]
    mKey#[.a] = mKey#[.b]
    mKey#[.b] = .x
    .x = mAsym#[.a]
    mAsym#[.a] = mAsym#[.b]
    mAsym#[.b] = .x
    .x = mDir#[.a]
    mDir#[.a] = mDir#[.b]
    mDir#[.b] = .x
    .x = mUse#[.a]
    mUse#[.a] = mUse#[.b]
    mUse#[.b] = .x
    .x = mNov#[.a]
    mNov#[.a] = mNov#[.b]
    mNov#[.b] = .x
endproc

# ============================================================
# DIRECTIONAL SYNTAX
# ============================================================
# The next statement of the motif of voice .v: cur$ is the motif as it
# develops, act$ is what is played (chance places drawn), arch$ the memory.
procedure nextStatement: .v
    .n = nArch[.v]
    .tag$ = ""
    if .n = 0
        cur$[.v] = init$[.v]
    else
        .x = 1
        if recall_probability > 0
            .x = randomUniform(0, 1)
        endif
        .y = 1
        if mutation_probability > 0
            .y = randomUniform(0, 1)
        endif
        if .x < recall_probability
            # one of the last statements before the present one, or the first
            .lo = max(1, .n - memory_depth)
            .hi = max(1, .n - 1)
            .k = randomInteger(.lo - 1, .hi)
            if .k < .lo
                .k = 1
            endif
            .old$ = arch$[.v, .k]
            if memory_strength < 1
                # only a share of the places is remembered
                .mix$ = act$[.v]
                for .i to min(length(.old$), length(.mix$))
                    if randomUniform(0, 1) < memory_strength
                        @setChar: .mix$, .i, mid$(.old$, .i, 1)
                        .mix$ = setChar.r$
                    endif
                endfor
                .old$ = .mix$
            endif
            act$[.v] = .old$
            if index(init$[.v], "?") = 0
                cur$[.v] = .old$
            endif
            .tag$ = if memory_strength < 1 then "~" else "=" fi + string$(.k)
            nRecall = nRecall + 1
        elsif .y < mutation_probability
            @mutate: cur$[.v], init$[.v]
            cur$[.v] = mutate.r$
            .tag$ = mutate.tag$
            nMutation = nMutation + 1
        endif
    endif
    if .tag$ = "" or left$(.tag$, 1) = "*"
        # draw the chance places
        .s$ = cur$[.v]
        for .i to length(.s$)
            if mid$(.s$, .i, 1) = "?"
                @setChar: .s$, .i, if randomUniform(0, 1) < cStrength then "R" else "F" fi
                .s$ = setChar.r$
            endif
        endfor
        act$[.v] = .s$
    endif
    nArch[.v] = .n + 1
    arch$[.v, .n + 1] = act$[.v]
    tag$[.v, .n + 1] = .tag$
endproc

# One structural change; then places go back to the first motif until the
# likeness is at least Motif_preservation.
procedure mutate: .s$, .first$
    .n = length(.s$)
    .k = randomInteger(1, 5)
    .many = max(1, round(mutation_strength * .n))
    .r$ = .s$
    if .k = 1 or .n < 2
        .tag$ = "*flip"
        for .j to .many
            .i = randomInteger(1, .n)
            .c$ = mid$(.r$, .i, 1)
            @setChar: .r$, .i, if .c$ = "F" then "R" else if .c$ = "R" then "F" else "?" fi fi
            .r$ = setChar.r$
        endfor
    elsif .k = 2
        .tag$ = "*rotate"
        .q = randomInteger(1, max(1, min(.many, .n - 1)))
        .r$ = right$(.r$, .n - .q) + left$(.r$, .q)
    elsif .k = 3
        .tag$ = "*expand"
        if .n < 2 * length(.first$) and .n < 64
            .i = randomInteger(1, .n)
            .r$ = left$(.r$, .i) + mid$(.r$, .i, 1) + right$(.r$, .n - .i)
        endif
    elsif .k = 4
        .tag$ = "*contract"
        # one member of a repeated group, if there is one
        .found = 0
        .from = randomInteger(1, .n - 1)
        for .j to .n - 1
            .i = (.from + .j - 2) mod (.n - 1) + 1
            if .found = 0 and mid$(.r$, .i, 1) = mid$(.r$, .i + 1, 1)
                .found = .i
            endif
        endfor
        if .found
            .r$ = left$(.r$, .found) + right$(.r$, .n - .found - 1)
        endif
    else
        .tag$ = "*exchange"
        @operate: .r$, 8
        .r$ = operate.r$
    endif
    @likeness: .r$, .first$
    while likeness.r < motif_preservation - 1e-9
        .m = min(length(.r$), length(.first$))
        .d = 0
        .diff# = zero#(.m)
        for .i to .m
            if mid$(.r$, .i, 1) <> mid$(.first$, .i, 1)
                .d = .d + 1
                .diff#[.d] = .i
            endif
        endfor
        if .d = 0
            .r$ = .first$
        else
            .i = .diff#[randomInteger(1, .d)]
            @setChar: .r$, .i, mid$(.first$, .i, 1)
            .r$ = setChar.r$
        endif
        @likeness: .r$, .first$
    endwhile
endproc

# polarity and energy direction of voice 1 at an output time (in samples)
procedure voiceOneAt: .t
    while p1 < vM2#[1] and mT#[p1] + mL#[p1] <= .t
        p1 = p1 + 1
    endwhile
    .pol = 1
    .dir = 0
    .proc = 0
    if .t >= mT#[p1] and .t < mT#[p1] + mL#[p1]
        .pol = mP#[p1]
        .dir = mDir#[p1]
        .proc = mProc#[p1]
    endif
endproc

# n-th processed segment of voice 1
procedure nthOfOne: .n
    .i = 0
    if .n >= 1 and .n <= nProc1
        .i = proc1#[.n]
    endif
endproc

procedure polarities: .v
    .a = vM1#[.v]
    .b = vM2#[.v]

    # entry of the voice
    if .v > 1 and cRel = 5 and (canon_type = 2 or canon_type = 3)
        .k = 1 + (.v - 1) * canon_delay
        if .k > nProc1
            @note: "Canon delay of voice " + string$(.v) + " shortened to the length of voice 1"
            .k = nProc1
        endif
        vDelay#[.v] = mT#[proc1#[.k]] - mT#[proc1#[1]]
    endif
    .t = vDelay#[.v]
    for .i from .a to .b
        mT#[.i] = .t
        .t = .t + mL#[.i]
    endfor
    .total = .t - vDelay#[.v]
    for .i from .a to .b
        mU#[.i] = (mT#[.i] - vDelay#[.v] + mL#[.i] / 2) / .total
        mSecn#[.i] = min(nSec, floor(mU#[.i] * nSec) + 1)
        mP#[.i] = 1
    endfor

    init$[.v] = synMotif$
    if .v > 1
        if cRel = 3 or cRel = 4
            if cSyn = 3 or cSyn = 6
                @operate: own$[.v], motif_operation
                init$[.v] = operate.r$
            elsif cSyn = 1
                # an alternation cannot be independent of itself
                init$[.v] = own$[.v]
            endif
        elsif cRel = 5 and canon_type = 4
            .k = ((.v - 1) * canon_delay) mod length(synMotif$)
            init$[.v] = right$(synMotif$, length(synMotif$) - .k) + left$(synMotif$, .k)
        endif
    endif

    # relations that copy voice 1 do not need a syntax of their own
    .copy = 0
    if .v > 1
        if cRel = 1 and level#[.v] = level#[1]
            .copy = 1
        elsif cRel = 2
            .copy = 2
        elsif cRel = 5 and canon_type < 4
            .copy = 3
        endif
    endif

    if .copy = 0
        @ownSequence: .v
        if polSym > 1
            @symmetrize: .v
        endif
    else
        p1 = vM1#[1]
        .n = 0
        for .i from .a to .b
            if mProc#[.i]
                .n = .n + 1
                if .copy < 3
                    @voiceOneAt: mT#[.i] + mL#[.i] / 2
                    mP#[.i] = if .copy = 1 then voiceOneAt.pol else -voiceOneAt.pol fi
                    .from = p1
                else
                    # canon: the pattern of voice 1, some segments later;
                    # with a later entry the delay is already in the onset
                    .k = if canon_type = 1 then .n - (.v - 1) * canon_delay else .n fi
                    @nthOfOne: .k
                    .from = nthOfOne.i
                    mP#[.i] = if .from > 0 then mP#[.from] else 1 fi
                endif
                if .from > 0
                    mStat#[.i] = mStat#[.from]
                    mPos#[.i] = mPos#[.from]
                endif
            endif
        endfor
    endif

    # dialogue: in every phrase one voice, in turn, keeps the gesture forward
    if cRel = 4 and nVoi > 1
        .n = 0
        for .i from .a to .b
            if mProc#[.i]
                if floor(.n / dialogue_phrase) mod nVoi = .v - 1
                    mP#[.i] = 1
                endif
                .n = .n + 1
            endif
        endfor
    endif

    # convergence: where a voice differs from voice 1, a growing share .q of
    # the differences is given up
    if .v > 1 and cTraj >= 7 and cTraj <= 9
        p1 = vM1#[1]
        .acc = 0.5
        for .i from .a to .b
            if mProc#[.i]
                @voiceOneAt: mT#[.i] + mL#[.i] / 2
                .u = mU#[.i]
                .q = if cTraj = 7 then .u else if cTraj = 8 then 1 - .u else sin(pi * .u) fi fi
                if voiceOneAt.proc and mP#[.i] <> voiceOneAt.pol
                    .acc = .acc + .q
                    if .acc >= 1
                        .acc = .acc - 1
                        mP#[.i] = voiceOneAt.pol
                    endif
                endif
            endif
        endfor
    endif

    if .v = 1
        proc1# = zero#(.b - .a + 1)
        nProc1 = 0
        for .i from .a to .b
            if mProc#[.i]
                nProc1 = nProc1 + 1
                proc1#[nProc1] = .i
            endif
        endfor
    endif
endproc

procedure ownSequence: .v
    .ptr = 1e9
    .acc = 0.5
    .sec = 0
    .want = 1
    p1 = vM1#[1]
    @operate: init$[.v], 1
    for .i from vM1#[.v] to vM2#[.v]
        if mProc#[.i]
            .u = mU#[.i]
            @relative: mUse#[.i], useLow, useHigh, 0.1
            .m = relative.r

            # --- motif ---
            .new = 0
            if mSecn#[.i] <> .sec
                .sec = mSecn#[.i]
                if cTraj = 11 and .sec > 1
                    # every cycle starts from the first motif again
                    cur$[.v] = init$[.v]
                    .new = 1
                elsif cTraj = 12
                    .k = (.sec - 1) mod 5
                    .op = if .k = 0 then 1 else if .k = 1 then 4 else if .k = 2 then 3 else if .k = 3 then 6 else 8 fi fi fi fi
                    @operate: init$[.v], .op
                    cur$[.v] = operate.r$
                    act$[.v] = operate.r$
                    .new = 1
                endif
            endif
            if .ptr >= 1e9 and .new = 0
                @nextStatement: .v
                .ptr = 0
            elsif .new
                @plainStatement: .v
                .ptr = 0
            endif
            while floor(.ptr + 1e-9) >= length(act$[.v])
                .ptr = .ptr - length(act$[.v])
                @nextStatement: .v
            endwhile
            .place = floor(.ptr + 1e-9) + 1
            mStat#[.i] = nArch[.v]
            mPos#[.i] = .place
            .s = if mid$(act$[.v], .place, 1) = "R" then -1 else 1 fi
            if strategy = 6
                # abstraction: active material runs through the motif faster
                .ptr = .ptr + 1 - cCoup + cCoup * 2 * .m
            else
                .ptr = .ptr + 1
            endif

            # --- morphology overrules the motif where its own preference
            #     is at least 1 - coupling; at 0 never, at 1 always ---
            if cCoup > 0 and strategy < 6
                .g = 0
                if strategy = 1
                    .g = 1 - 2 * .m
                elsif strategy = 2
                    .g = 2 * .m - 1
                elsif strategy = 3
                    .g = max(-1, min(1, (asymmetry_threshold - mUse#[.i]) / 0.25))
                elsif strategy = 4
                    if abs(mDir#[.i]) > 0.03
                        .g = .want * mDir#[.i] / abs(mDir#[.i]) * min(1, 0.3 + 2 * abs(mDir#[.i]))
                        .want = -.want
                    endif
                elsif strategy = 5 and .v > 1
                    # the energy should fall where that of voice 1 rises
                    @voiceOneAt: mT#[.i] + mL#[.i] / 2
                    .d = voiceOneAt.pol * voiceOneAt.dir * mDir#[.i]
                    if abs(.d) > 0.0005
                        .g = -.d / abs(.d) * min(1, 0.3 + 4 * abs(.d))
                    endif
                endif
                if .g <> 0 and abs(.g) >= 1 - cCoup - 1e-9
                    .s = if .g > 0 then 1 else -1 fi
                endif
            endif

            # --- share of the reversals that is carried out ---
            .q = if cSyn = 9 then 1 else cStrength fi
            if cSyn = 4
                .q = .q * .u
            elsif cSyn = 5
                .q = .q * (1 - .u)
            endif
            if cTraj = 2
                .q = .q * .u
            elsif cTraj = 3
                .q = .q * (1 - .u)
            elsif cTraj = 4 or cTraj = 10
                .q = .q * sin(pi * .u)
            elsif cTraj = 11
                .q = .q * (0.5 - 0.5 * cos(2 * pi * .u * nSec))
            endif
            if .s = -1
                .acc = .acc + .q
                if .acc >= 1 - 1e-9
                    .acc = .acc - 1
                else
                    .s = 1
                endif
            endif
            mP#[.i] = .s
        endif
    endfor
endproc

# a statement that the form prescribes, without chance
procedure plainStatement: .v
    act$[.v] = cur$[.v]
    for .i to length(act$[.v])
        if mid$(act$[.v], .i, 1) = "?"
            @setChar: act$[.v], .i, if randomUniform(0, 1) < cStrength then "R" else "F" fi
            act$[.v] = setChar.r$
        endif
    endfor
    nArch[.v] = nArch[.v] + 1
    arch$[.v, nArch[.v]] = act$[.v]
    tag$[.v, nArch[.v]] = "|form"
endproc

# symmetry of the sequence of polarities of one voice
procedure symmetrize: .v
    .n = 0
    .at# = zero#(vM2#[.v] - vM1#[.v] + 1)
    for .i from vM1#[.v] to vM2#[.v]
        if mProc#[.i]
            .n = .n + 1
            .at#[.n] = .i
        endif
    endfor
    if polSym = 5
        # first a palindrome in every group
        .k = 1
        while .k <= .n
            .z = .k
            .go = 1
            while .go
                if .z < .n
                    if mKey#[.at#[.z + 1]] = mKey#[.at#[.k]]
                        .z = .z + 1
                    else
                        .go = 0
                    endif
                else
                    .go = 0
                endif
            endwhile
            for .j to floor((.z - .k + 1) / 2)
                mP#[.at#[.z + 1 - .j]] = mP#[.at#[.k - 1 + .j]]
            endfor
            .k = .z + 1
        endwhile
    endif
    .acc = 0
    .h = floor(.n / 2)
    for .j to .h
        # from the middle outwards, so that time runs forward
        .k = .n - .h + .j
        .s = mP#[.at#[.n + 1 - .k]]
        if polSym = 3
            .s = -.s
        elsif polSym = 4
            if mP#[.at#[.k]] <> .s
                .acc = .acc + .j / .h
                if .acc >= 1 - 1e-9
                    .acc = .acc - 1
                else
                    .s = mP#[.at#[.k]]
                endif
            endif
        endif
        mP#[.at#[.k]] = .s
    endfor
endproc

# ============================================================
# HIERARCHY: from nested polarities to a flat list of events
# A node with sign s (product of the signs above it and its own) gives its
# children in order if s = +1, in reversed order if s = -1.
# ============================================================
procedure motifSign: .s$, .n
    .c$ = mid$(.s$, (.n - 1) mod length(.s$) + 1, 1)
    .r = if .c$ = "R" then -1 else 1 fi
    if .c$ = "?"
        .r = if randomUniform(0, 1) < cStrength then -1 else 1 fi
    endif
endproc

procedure flatten: .v
    vE1#[.v] = nEv + 1
    .t = vDelay#[.v]
    .i = vM1#[.v]
    .g = 0
    while .i <= vM2#[.v]
        .z = .i
        .mac = 1
        if mProc#[.i] and hierarchy_depth >= 2
            .go = 1
            while .go
                if .z >= vM2#[.v]
                    .go = 0
                elsif mProc#[.z + 1] = 0 or mKey#[.z + 1] <> mKey#[.i] or mCyc#[.z + 1] <> mCyc#[.i]
                    .go = 0
                else
                    .z = .z + 1
                endif
            endwhile
            .g = .g + 1
            @motifSign: macro_motif$, .g
            .mac = motifSign.r
            nMacroRev = nMacroRev + (.mac = -1)
        endif
        for .q from .i to .z
            .m = if .mac = 1 then .q else .i + .z - .q fi
            .sign = .mac * mP#[.m]
            nMesoRev = nMesoRev + (mP#[.m] = -1)
            .parts = 1
            if hierarchy_depth >= 3 and mProc#[.m]
                .parts = max(1, min(micro_divisions, floor(mL#[.m] / minLen)))
                nLimited = nLimited + (.parts < micro_divisions)
            endif
            for .r to .parts
                .k = if .sign = 1 then .r else .parts + 1 - .r fi
                .mic = 1
                if .parts > 1
                    @motifSign: micro_motif$, .k
                    .mic = motifSign.r
                    nMicroRev = nMicroRev + (.mic = -1)
                endif
                .a1 = round((.k - 1) * mL#[.m] / .parts)
                .a2 = round(.k * mL#[.m] / .parts)
                @addEvent: .v, mA#[.m] + .a1, .a2 - .a1, .t, .sign * .mic, .mac, mP#[.m], .mic, .m, mProc#[.m]
                .t = .t + .a2 - .a1
            endfor
        endfor
        .i = .z + 1
    endwhile
    if mirror > 0
        # the finished voice, then its events from last to first;
        # complete audio mirror: also read in the other direction
        .b = nEv
        .s = if mirror = 2 then -1 else 1 fi
        vMirror#[.v] = .t - vDelay#[.v]
        for .j from 0 to .b - vE1#[.v]
            .k = .b - .j
            @addEvent: .v, eA#[.k], eL#[.k], .t, .s * eP#[.k], eMac#[.k], eMes#[.k], eMic#[.k], eM#[.k], eProc#[.k]
            .t = .t + eL#[.k]
        endfor
    endif
    vE2#[.v] = nEv
endproc

procedure addEvent: .v, .a, .l, .on, .p, .mac, .mes, .mic, .m, .proc
    if nEv >= maxEvents
        @stop: "The plan needs more than " + string$(maxEvents) + " events. Use fewer voices, fewer levels or a larger subdivision."
    endif
    nEv = nEv + 1
    eV#[nEv] = .v
    eA#[nEv] = .a
    eL#[nEv] = .l
    eOn#[nEv] = .on
    eP#[nEv] = .p
    eMac#[nEv] = .mac
    eMes#[nEv] = .mes
    eMic#[nEv] = .mic
    eM#[nEv] = .m
    eProc#[nEv] = .proc
endproc

# ============================================================
# SPACE: x(u) = X0 + D g(u) + drift u + glide,  u = 0 ... 1 in the event
# x = -1 left, +1 right; on a ring the angle is 180 x degrees, clockwise.
# sig = spatial polarity: +1 left to right, -1 right to left, 0 static.
# ============================================================
procedure shape: .k, .rev, .u
    .t = if .rev > 0 then 1 - .u else .u fi
    if .k = 1
        .g = 0
    elsif .k = 2
        .g = .t
    elsif .k = 3
        .g = .t ^ 2
    elsif .k = 4
        .g = 1 - (1 - .t) ^ 2
    elsif .k = 5
        .g = sin(pi * .t)
    elsif .k = 6
        .g = 1 - abs(2 * .t - 1)
    elsif .k = 7
        .g = 0.5 - 0.5 * cos(4 * pi * .t)
    else
        .p = min(nPts - 1, floor(.t * (nPts - 1)) + 1)
        .g = pts#[.p] + (pts#[.p + 1] - pts#[.p]) * (.t * (nPts - 1) - .p + 1)
    endif
    if .rev = 2
        .g = 1 - .g
    endif
endproc

# position of event .i at .u, without the glide
procedure place: .i, .u
    @shape: sSh#[.i], sRev#[.i], .u
    .x = max(-1, min(1, sX0#[.i] + sD#[.i] * shape.g + sDr#[.i] * .u))
endproc

procedure homeAt: .v, .t
    .u = max(0, min(1, .t / outSamples))
    .s = if spatial_form = 2 then .u else if spatial_form = 3 then 1 - .u else if spatial_form = 4 then sin(pi * .u) else 1 fi fi fi
    if cSpa = 9
        .x = cExt * vPos#[.v] * .s
    elsif cSpa = 8 or spatial_form > 1
        .x = 0.6 * cExt * vPos#[.v] * .s
    else
        .x = 0
    endif
    if cSpa = 10
        # slow migration of the whole form, left to right
        .x = .x - 0.5 * cExt * cos(pi * .u)
    endif
endproc

procedure planSpace
    sX0# = zero#(maxEvents)
    sD# = zero#(maxEvents)
    sDr# = zero#(maxEvents)
    sGl# = zero#(maxEvents)
    sSh# = zero#(maxEvents)
    sRev# = zero#(maxEvents)
    sSig# = zero#(maxEvents)
    sMv# = zero#(maxEvents)
    vPos# = zero#(8)
    for .v to nVoi
        if ring
            vPos#[.v] = -1 + (2 * .v - 1) / nVoi
        elsif nVoi > 1
            vPos#[.v] = -1 + 2 * (.v - 1) / (nVoi - 1)
        endif
    endfor
    if voice_positions$ <> "auto" and voice_positions$ <> ""
        @numbers: voice_positions$, "Voice positions"
        for .v to nVoi
            vPos#[.v] = max(-1, min(1, numbers.v#[min(.v, numbers.n)]))
        endfor
    endif
    for .i to nEv
        sSh#[.i] = 1
    endfor
    spatial = if cSpa > 1 and cExt > 0 then 1 else 0 fi
    # does a coupling between temporal and spatial direction exist here?
    hasCoupling = if spatial and (cSpa = 2 or cSpa = 3 or cSpa = 4 or cSpa = 6 or cSpa = 10) then 1 else 0 fi
    if spatial
        .range = cExt
        if cSpa = 9
            .range = 0
        elsif cSpa = 10
            .range = 0.5 * cExt
        elsif cSpa = 8 or spatial_form > 1
            .range = 0.4 * cExt
        endif
        .long = 1
        for .i to nEv
            .long = max(.long, eL#[.i])
        endfor
        .nm = length(spatial_motif$)
        for .v to nVoi
            .acc = 0.5
            .n = 0
            .other = vE1#[max(1, .v - 1)]
            @homeAt: .v, eOn#[vE1#[.v]]
            .prev = homeAt.x
            for .i from vE1#[.v] to vE2#[.v]
                .n = .n + 1
                .t0 = eOn#[.i]
                .t1 = .t0 + eL#[.i]

                # --- spatial polarity ---
                .k = if cSpa = 8 then .n + .v - 1 else .n fi
                @motifSign: spatial_motif$, .k
                .sig = motifSign.r
                if hasCoupling
                    .with = if cSpa = 4 then -eP#[.i] else eP#[.i] fi
                    if cSpa = 6 and .v mod 2 = 0
                        # mirrored: opposite to the voice before, at this time
                        .mid = .t0 + eL#[.i] / 2
                        while .other < vE2#[.v - 1] and eOn#[.other] + eL#[.other] <= .mid
                            .other = .other + 1
                        endwhile
                        .sig = -sSig#[.other]
                    elsif .sig <> .with
                        .acc = .acc + cST
                        if .acc >= 1 - 1e-9 and cST > 0
                            .acc = .acc - 1
                            .sig = .with
                        endif
                    endif
                elsif cSpa = 7 and .v > 1
                    .k = .n
                    if cRel <> 5 or canon_type = 1 or canon_type = 4
                        .k = .n - (.v - 1) * canon_delay
                    endif
                    .sig = 0
                    if .k >= 1 and vE1#[1] + .k - 1 <= vE2#[1]
                        .sig = sSig#[vE1#[1] + .k - 1]
                    endif
                endif
                sSig#[.i] = .sig

                # --- size and shape ---
                .share = 1
                .sh = trajectory_shape
                if spatial_morphology > 0
                    .m = eM#[.i]
                    @relative: mUse#[.m], useLow, useHigh, 0.1
                    .share = 1 - spatial_morphology + spatial_morphology * relative.r
                    if spatial_morphology >= 0.5 and .sh >= 2 and .sh <= 4
                        # attack: quick departure; accumulation: late arrival
                        .d = eP#[.i] * mDir#[.m]
                        .sh = if .d < -0.05 then 4 else if .d > 0.05 then 3 else .sh fi fi
                    endif
                endif
                if cSpa = 10
                    .share = .share * sqrt(eL#[.i] / .long)
                endif
                .r = .range * .share
                @homeAt: .v, .t0
                .h0 = homeAt.x
                @homeAt: .v, .t1
                .h1 = homeAt.x
                sDr#[.i] = .h1 - .h0
                .flip = if .sig = -1 and opposite_movement >= 2 then 1 else 0 fi
                # direction of the displacement: reflection changes its sign
                .dirn = if opposite_movement = 2 and .sig = -1 then 1 else .sig fi

                if cSpa = 2
                    # sides instead of movement: forward left, reversed right
                    sX0#[.i] = .h0 - .sig * .r
                    sGl#[.i] = if continuity = 4 then 0 else .prev - sX0#[.i] fi
                elsif cSpa = 9 or .sig = 0 or .sh = 1
                    sX0#[.i] = if cSpa = 9 then .h0 else .prev fi
                    if cSpa <> 9
                        sDr#[.i] = 0
                    endif
                elsif continuity = 1
                    # from the end of the last event, 3/4 of the way to the
                    # wall on the side of the spatial polarity
                    .dirn = if .flip and opposite_movement = 3 then 1 else .sig fi
                    .wall = .h1 + .dirn * .range
                    sD#[.i] = 0.75 * .share * (.wall - .prev)
                    sDr#[.i] = 0
                    sSh#[.i] = .sh
                    sRev#[.i] = if .flip then 2 else 0 fi
                    @shape: .sh, sRev#[.i], 0
                    sX0#[.i] = .prev - sD#[.i] * shape.g
                elsif continuity = 3
                    sX0#[.i] = .h0
                    sD#[.i] = .dirn * .r
                    sSh#[.i] = if .sh <= 4 then 5 else .sh fi
                    sRev#[.i] = .flip
                    @shape: sSh#[.i], .flip, 0
                    sGl#[.i] = .prev - .h0 - sD#[.i] * shape.g
                else
                    sX0#[.i] = .h0 - .dirn * .r
                    sD#[.i] = 2 * .dirn * .r
                    sSh#[.i] = .sh
                    sRev#[.i] = .flip
                    @shape: .sh, .flip, 0
                    sGl#[.i] = if continuity = 4 then 0 else .prev - sX0#[.i] - sD#[.i] * shape.g fi
                endif
                if abs(sGl#[.i]) < 1e-9 or .n = 1
                    sGl#[.i] = 0
                endif
                @place: .i, 0
                .x0 = place.x
                @place: .i, 1
                .prev = place.x
                sMv#[.i] = if cSpa = 2 then 0 else .prev - .x0 fi
            endfor
        endfor
        if swap_sides
            sX0# = -1 * sX0#
            sD# = -1 * sD#
            sDr# = -1 * sDr#
            sGl# = -1 * sGl#
        endif
    endif
endproc

# ============================================================
# JOINS: where the source runs on without a break nothing is done.
# jIn, jOut = half width (transition) or length (edge) of the ramps
# ============================================================
procedure planJoins
    jIn# = zero#(maxEvents)
    jOut# = zero#(maxEvents)
    nBreaks = 0
    smoothN = max(1, round(smoothing_ms / 1000 * sampleRate))
    .most = 1e9
    for .v to nVoi
        for .i from vE1#[.v] to vE2#[.v]
            .whole = 0
            if .i = vE1#[.v]
                # the outer ends of the source itself are left alone
                .first = if eP#[.i] = 1 then eA#[.i] else nSrc - eA#[.i] - eL#[.i] fi
                if cBound > 1 and .first > 0
                    jIn#[.i] = -min(smoothN, floor(eL#[.i] / 2))
                endif
            else
                .j = .i - 1
                if eP#[.i] = 1 and eP#[.j] = 1
                    .whole = if eA#[.j] + eL#[.j] = eA#[.i] then 1 else 0 fi
                elsif eP#[.i] = -1 and eP#[.j] = -1
                    .whole = if eA#[.i] + eL#[.i] = eA#[.j] then 1 else 0 fi
                endif
                if .whole = 0
                    nBreaks = nBreaks + 1
                    if cBound = 2
                        jOut#[.j] = min(smoothN, floor(eL#[.j] / 2))
                        jIn#[.i] = min(smoothN, floor(eL#[.i] / 2))
                    elsif cBound = 3
                        .h = min(max(1, round(smoothN / 2)), floor(min(eL#[.i], eL#[.j]) / 2))
                        jOut#[.j] = .h
                        jIn#[.i] = .h
                    endif
                endif
            endif
            if .i = vE2#[.v] and cBound > 1
                .last = if eP#[.i] = 1 then nSrc - eA#[.i] - eL#[.i] else eA#[.i] fi
                if .last > 0
                    jOut#[.i] = -min(smoothN, floor(eL#[.i] / 2))
                endif
            endif
        endfor
    endfor
endproc

# ============================================================
# MEASURE the finished plan
# ============================================================
procedure toBins: .a, .b, .rev, .asym, .len, .move, .same
    .k = min(nBin, floor(.a / binW) + 1)
    while .k <= nBin and .a < .b
        .z = if .k = nBin then .b else min(.b, .k * binW) fi
        .d = .z - .a
        bDur#[.k] = bDur#[.k] + .d
        bRev#[.k] = bRev#[.k] + .d * .rev
        bWt#[.k] = bWt#[.k] + .d * .asym
        bWr#[.k] = bWr#[.k] + .d * .asym * .rev
        bLen#[.k] = bLen#[.k] + .d * .len
        bMove#[.k] = bMove#[.k] + .d * .move
        bSame#[.k] = bSame#[.k] + .d * .same
        .a = .z
        .k = .k + 1
    endwhile
endproc

procedure measure
    nBin = 12
    binW = outSamples / nBin
    bDur# = zero#(nBin)
    bRev# = zero#(nBin)
    bWt# = zero#(nBin)
    bWr# = zero#(nBin)
    bLen# = zero#(nBin)
    bMove# = zero#(nBin)
    bSame# = zero#(nBin)
    bComp# = zero#(nBin)
    bAgr# = zero#(nBin)
    bDisp# = zero#(nBin)
    nFwd = 0
    nRev = 0
    durFwd = 0
    durRev = 0
    wtAll = 0
    wtRev = 0
    lenMin = 1e12
    lenMax = 0
    lenSum = 0
    asymMin = 1
    asymMax = 0
    nTrans = 0
    moveDur = 0
    sameDur = 0
    staticDur = 0
    for .v to nVoi
        vRev[.v] = 0
        vDur[.v] = 0
        .was = 0
        for .i from vE1#[.v] to vE2#[.v]
            if eProc#[.i]
                .l = eL#[.i]
                .rev = if eP#[.i] = -1 then 1 else 0 fi
                .m = eM#[.i]
                .as = mAsym#[.m]
                if hierarchy_depth >= 3 and eL#[.i] < mL#[.m]
                    @describe: eA#[.i], .l
                    .as = describe.asym
                endif
                nRev = nRev + .rev
                nFwd = nFwd + 1 - .rev
                durRev = durRev + .l * .rev
                durFwd = durFwd + .l * (1 - .rev)
                wtAll = wtAll + .l * .as
                wtRev = wtRev + .l * .as * .rev
                vRev[.v] = vRev[.v] + .l * .rev
                vDur[.v] = vDur[.v] + .l
                lenMin = min(lenMin, .l)
                lenMax = max(lenMax, .l)
                lenSum = lenSum + .l
                asymMin = min(asymMin, .as)
                asymMax = max(asymMax, .as)
                if .was <> 0 and .was <> eP#[.i]
                    nTrans = nTrans + 1
                endif
                .was = eP#[.i]
                .move = 0
                .same = 0
                if spatial
                    if abs(sMv#[.i]) >= 0.01
                        .move = 1
                        .same = if sMv#[.i] * eP#[.i] > 0 then 1 else 0 fi
                    else
                        staticDur = staticDur + .l
                    endif
                endif
                moveDur = moveDur + .l * .move
                sameDur = sameDur + .l * .same
                @toBins: eOn#[.i], eOn#[.i] + .l, .rev, .as, .l, .move, .same
            endif
        endfor
    endfor
    nProcEv = nFwd + nRev

    # agreement of the realized polarities, in time, for every two voices
    .sumA = 0
    .sumC = 0
    for .v to nVoi
        for .w from .v + 1 to nVoi
            .i = vE1#[.v]
            .j = vE1#[.w]
            .agr = 0
            .cmp = 0
            while .i <= vE2#[.v] and .j <= vE2#[.w]
                .a = max(eOn#[.i], eOn#[.j])
                .zi = eOn#[.i] + eL#[.i]
                .zj = eOn#[.j] + eL#[.j]
                .b = min(.zi, .zj)
                if .b > .a and eProc#[.i] and eProc#[.j]
                    .eq = if eP#[.i] = eP#[.j] then 1 else 0 fi
                    .cmp = .cmp + .b - .a
                    .agr = .agr + (.b - .a) * .eq
                    .k = min(nBin, floor((.a + .b) / 2 / binW) + 1)
                    bComp#[.k] = bComp#[.k] + .b - .a
                    bAgr#[.k] = bAgr#[.k] + (.b - .a) * .eq
                endif
                if .zi <= .zj
                    .i = .i + 1
                endif
                if .zj <= .zi
                    .j = .j + 1
                endif
            endwhile
            pairAgr[.v, .w] = if .cmp > 0 then .agr / .cmp else undefined fi
            .sumA = .sumA + .agr
            .sumC = .sumC + .cmp
        endfor
    endfor
    agreement = if .sumC > 0 then .sumA / .sumC else undefined fi

    # spatial dispersion: spread of the voices (one voice: distance from 0)
    if spatial
        .ptr# = vE1#
        .per = 6
        for .k to nBin * .per
            .t = (.k - 0.5) / (nBin * .per) * outSamples
            .n = 0
            .s = 0
            .ss = 0
            for .v to nVoi
                .go = 1
                while .go
                    .i = .ptr#[.v]
                    if .i < vE2#[.v]
                        if eOn#[.i] + eL#[.i] <= .t
                            .ptr#[.v] = .i + 1
                        else
                            .go = 0
                        endif
                    else
                        .go = 0
                    endif
                endwhile
                .u = (.t - eOn#[.i]) / eL#[.i]
                if .u >= 0 and .u <= 1
                    @place: .i, .u
                    .n = .n + 1
                    .s = .s + place.x
                    .ss = .ss + place.x ^ 2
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

    # coverage of the source by voice 1
    .n = vE2#[1] - vE1#[1] + 1
    .s# = zero#(.n)
    .z# = zero#(.n)
    .sum = 0
    for .i to .n
        .s#[.i] = eA#[vE1#[1] + .i - 1]
        .z#[.i] = .s#[.i] + eL#[vE1#[1] + .i - 1]
        .sum = .sum + eL#[vE1#[1] + .i - 1]
    endfor
    .s# = sort#(.s#)
    .z# = sort#(.z#)
    .reach = 0
    covered = 0
    for .i to .n
        .from = max(.reach, .s#[.i])
        if .z#[.i] > .from
            covered = covered + .z#[.i] - .from
            .reach = .z#[.i]
        endif
    endfor
    repeated = .sum - covered

    # measured symmetry of voice 1: share of time with equal polarity when
    # the output is read from the other end
    .i = vE1#[1]
    .j = vE2#[1]
    .len = eOn#[.j] + eL#[.j]
    .agr = 0
    while .i <= vE2#[1] and .j >= vE1#[1]
        .a = max(eOn#[.i], .len - eOn#[.j] - eL#[.j])
        .zi = eOn#[.i] + eL#[.i]
        .zj = .len - eOn#[.j]
        .b = min(.zi, .zj)
        if .b > .a and eP#[.i] = eP#[.j]
            .agr = .agr + .b - .a
        endif
        if .zi <= .zj
            .i = .i + 1
        endif
        if .zj <= .zi
            .j = .j - 1
        endif
    endwhile
    symmetryShare = .agr / .len
endproc

# ============================================================
# RENDER: one pass over the plan, into buffers of the final length
# ============================================================
procedure render
    .cells = outSamples * nOut * (1 + if cOutput = 1 then 0 else nVoi fi)
    if .cells > maxCells
        @stop: "The output would need " + fixed$(.cells * 8 / 1e9, 1) + " GB. Use a shorter sound, fewer voices or only the mix."
    endif
    voiceGain = 1 / sqrt(nVoi)
    rG## = zero##(nCh, nOut)
    glideN = max(1, round(glide_ms / 1000 * sampleRate))
    .base$ = origName$ + "_zigzag_" + suffix$
    mixOut = Create Sound from formula: "mix", nOut, 0, outSamples / sampleRate, sampleRate, "0"
    .got = Get number of samples
    if .got <> outSamples
        @note: "Praat made a buffer of " + string$(.got) + " instead of " + string$(outSamples) + " samples"
    endif
    for .v to nVoi
        target = mixOut
        if cOutput > 1
            stem[.v] = Create Sound from formula: "voice", nOut, 0, outSamples / sampleRate, sampleRate, "0"
            Rename: .base$ + "_voice" + string$(.v)
            target = stem[.v]
        endif
        selectObject: target
        for .i from vE1#[.v] to vE2#[.v]
            @renderEvent: .i
        endfor
        if cOutput > 1
            selectObject: mixOut
            .id = stem[.v]
            Formula: "self + object[render.id, row, col]"
        endif
    endfor

    # one global gain for everything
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
        @note: "The peak is above 1, so playback and integer files will clip" + if gain_policy = 1 then " (natural gain was chosen)" else " (the source itself is that loud)" fi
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
    if eP#[.i] = 1
        rK = eA#[.i] - rOn
        .col$ = "col + rK"
    else
        rK = eA#[.i] + rLen + rOn + 1
        .col$ = "rK - col"
    endif
    .amp$ = if nVoi > 1 then "voiceGain * " else "" fi
    if direct
        .sig$ = .amp$ + "object[src, row, " + .col$ + "]"
    else
        # position of the centre of the image
        rX0 = sX0#[.i]
        .x$ = "rX0"
        if sD#[.i] <> 0 or sDr#[.i] <> 0
            .u$ = "max(0, min(1, (col - rOn - 0.5) / rLen))"
            if sDr#[.i] <> 0
                rDr = sDr#[.i]
                .x$ = .x$ + " + rDr * " + .u$
            endif
            if sD#[.i] <> 0
                rD = sD#[.i]
                .t$ = if sRev#[.i] > 0 then "(1 - " + .u$ + ")" else .u$ fi
                .k = sSh#[.i]
                if .k = 2
                    .g$ = .t$
                elsif .k = 3
                    .g$ = .t$ + " ^ 2"
                elsif .k = 4
                    .g$ = "(1 - (1 - " + .t$ + ") ^ 2)"
                elsif .k = 5
                    .g$ = "sin(pi * " + .t$ + ")"
                elsif .k = 6
                    .g$ = "(1 - abs(2 * " + .t$ + " - 1))"
                elsif .k = 7
                    .g$ = "(0.5 - 0.5 * cos(4 * pi * " + .t$ + "))"
                else
                    # straight lines between the control points
                    .g$ = "(" + string$(pts#[1])
                    .was = 0
                    for .p to nPts - 1
                        .slope = (pts#[.p + 1] - pts#[.p]) * (nPts - 1)
                        .g$ = .g$ + " + (" + string$(.slope - .was) + ") * max(0, " + .t$ + " - " + string$((.p - 1) / (nPts - 1)) + ")"
                        .was = .slope
                    endfor
                    .g$ = .g$ + ")"
                endif
                if sRev#[.i] = 2
                    .g$ = "(1 - " + .g$ + ")"
                endif
                .x$ = .x$ + " + rD * " + .g$
            endif
        endif
        if sGl#[.i] <> 0
            rGl = sGl#[.i]
            rGn = max(1, min(glideN, floor(rLen / 2)))
            .x$ = .x$ + " + rGl * (0.5 + 0.5 * cos(pi * max(0, min(1, (col - rOn - 0.5) / rGn))))"
        endif
        # constant power between two neighbouring loudspeakers
        .still = if .x$ = "rX0" and nOut > 1 then 1 else 0 fi
        .sig$ = ""
        for .c to nCh
            .pos$ = .x$
            if chOff#[.c] <> 0
                .pos$ = .x$ + " + (" + string$(chOff#[.c]) + ")"
            endif
            if nOut = 1
                .g$ = "1"
            elsif .still
                @stillGains: .c, rX0 + chOff#[.c]
                .g$ = "rG##[" + string$(.c) + ", row]"
            elsif ring
                .g$ = "cos(pi / 2 * min(1, abs(((" + .pos$ + ") * nOut / 2 + 1.5 - row + nOut / 2) mod nOut - nOut / 2)))"
            else
                .g$ = "cos(pi / 2 * abs((max(-1, min(1, " + .pos$ + ")) + 1) / 2 - row + 1))"
            endif
            .sig$ = .sig$ + if .c > 1 then " + " else "" fi + "object[src, " + string$(.c) + ", " + .col$ + "] * " + .g$
        endfor
        .sig$ = .amp$ + "(" + .sig$ + ")"
    endif

    # ramps. Negative: a fade at the outer end of a voice
    .in = jIn#[.i]
    .out = jOut#[.i]
    .from = rOn
    .to = rOn + rLen
    if .in <> 0
        rA = rOn
        rW = abs(.in)
        if cBound = 3 and .in > 0
            rA = rOn - .in
            rW = 2 * .in
        endif
        Formula (part): rA / sampleRate, (rA + rW) / sampleRate, 1, nOut, "self + (0.5 - 0.5 * cos(pi * (col - rA - 0.5) / rW)) * " + .sig$
        .from = rA + rW
    endif
    if .out <> 0
        rW = abs(.out)
        rA = .to - rW
        if cBound = 3 and .out > 0
            rW = 2 * .out
            rA = .to - .out
        endif
        Formula (part): rA / sampleRate, (rA + rW) / sampleRate, 1, nOut, "self + (0.5 + 0.5 * cos(pi * (col - rA - 0.5) / rW)) * " + .sig$
        .to = rA
    endif
    if .to > .from
        Formula (part): .from / sampleRate, .to / sampleRate, 1, nOut, "self + " + .sig$
    endif
endproc

# ============================================================
# TABLES
# ============================================================
procedure makeTables
    table[1] = Create Table with column names: "ZigZag_segments", nBase, "segment start_s end_s start_sample samples border bar_unit group asymmetry energy_asymmetry brightness_asymmetry energy_direction energy_centroid brightness_trend_oct novelty onset_salience"
    for .i to nBase
        Set numeric value: .i, "segment", .i
        Set numeric value: .i, "start_s", bA#[.i] / sampleRate
        Set numeric value: .i, "end_s", (bA#[.i] + bL#[.i]) / sampleRate
        Set numeric value: .i, "start_sample", bA#[.i] + 1
        Set numeric value: .i, "samples", bL#[.i]
        Set string value: .i, "border", kindName$[bK#[.i]]
        Set numeric value: .i, "bar_unit", if cSeg <= 2 then (.i - 1 + phase) mod segsPerBar + 1 else 0 fi
        Set numeric value: .i, "group", floor((.i - 1 + phase) / macroSize) + 1
        Set numeric value: .i, "asymmetry", bAsym#[.i]
        Set numeric value: .i, "energy_asymmetry", bAE#[.i]
        Set numeric value: .i, "brightness_asymmetry", bAC#[.i]
        Set numeric value: .i, "energy_direction", bDir#[.i]
        Set numeric value: .i, "energy_centroid", bTec#[.i]
        Set numeric value: .i, "brightness_trend_oct", bTrend#[.i]
        Set numeric value: .i, "novelty", bNov#[.i]
        Set numeric value: .i, "onset_salience", bOns#[.i]
    endfor
    table[2] = Create Table with column names: "ZigZag_direction", nEv, "voice event segment level processed onset_s onset_sample source_sample samples macro meso micro inherited final statement motif_place section asymmetry energy_direction_out"
    .n = 0
    for .i to nEv
        .m = eM#[.i]
        .n = if .i = vE1#[eV#[.i]] then 1 else .n + 1 fi
        Set numeric value: .i, "voice", eV#[.i]
        Set numeric value: .i, "event", .n
        Set numeric value: .i, "segment", mB#[.m]
        Set numeric value: .i, "level", mLev#[.m]
        Set numeric value: .i, "processed", eProc#[.i]
        Set numeric value: .i, "onset_s", eOn#[.i] / sampleRate
        Set numeric value: .i, "onset_sample", eOn#[.i] + 1
        Set numeric value: .i, "source_sample", eA#[.i] + 1
        Set numeric value: .i, "samples", eL#[.i]
        Set numeric value: .i, "macro", eMac#[.i]
        Set numeric value: .i, "meso", eMes#[.i]
        Set numeric value: .i, "micro", eMic#[.i]
        Set numeric value: .i, "inherited", eP#[.i] * eMic#[.i]
        Set numeric value: .i, "final", eP#[.i]
        Set numeric value: .i, "statement", mStat#[.m]
        Set numeric value: .i, "motif_place", mPos#[.m]
        Set numeric value: .i, "section", mSecn#[.m]
        Set numeric value: .i, "asymmetry", mAsym#[.m]
        Set numeric value: .i, "energy_direction_out", mDir#[.m] * eP#[.i]
    endfor
    nTables = 2
    if spatial
        nTables = 3
        table[3] = Create Table with column names: "ZigZag_space", nEv, "voice onset_s temporal_polarity spatial_polarity movement x_0 x_25 x_50 x_75 x_100 shape reversed_trajectory glide_from coupling extent"
        for .i to nEv
            Set numeric value: .i, "voice", eV#[.i]
            Set numeric value: .i, "onset_s", eOn#[.i] / sampleRate
            Set numeric value: .i, "temporal_polarity", eP#[.i]
            Set numeric value: .i, "spatial_polarity", sSig#[.i]
            Set numeric value: .i, "movement", sMv#[.i]
            for .k from 0 to 4
                @place: .i, .k / 4
                Set numeric value: .i, "x_" + string$(25 * .k), place.x
            endfor
            Set string value: .i, "shape", shapeName$[sSh#[.i]]
            Set numeric value: .i, "reversed_trajectory", sRev#[.i]
            Set numeric value: .i, "glide_from", sGl#[.i]
            Set numeric value: .i, "coupling", if hasCoupling then cST else undefined fi
            Set numeric value: .i, "extent", cExt
        endfor
    endif
    nTables = nTables + 1
    table[nTables] = Create Table with column names: "ZigZag_form", nBin, "part start_s reversed_share morphological_reversal_weight mean_segment_s voice_agreement spatial_dispersion direction_agreement"
    for .k to nBin
        Set numeric value: .k, "part", .k
        Set numeric value: .k, "start_s", (.k - 1) * binW / sampleRate
        Set numeric value: .k, "reversed_share", if bDur#[.k] > 0 then bRev#[.k] / bDur#[.k] else undefined fi
        Set numeric value: .k, "morphological_reversal_weight", if bWt#[.k] > 0 then bWr#[.k] / bWt#[.k] else undefined fi
        Set numeric value: .k, "mean_segment_s", if bDur#[.k] > 0 then bLen#[.k] / bDur#[.k] / sampleRate else undefined fi
        Set numeric value: .k, "voice_agreement", if bComp#[.k] > 0 then bAgr#[.k] / bComp#[.k] else undefined fi
        Set numeric value: .k, "spatial_dispersion", if spatial then bDisp#[.k] else undefined fi
        Set numeric value: .k, "direction_agreement", if bMove#[.k] > 0 then bSame#[.k] / bMove#[.k] else undefined fi
    endfor
endproc

# ============================================================
# REPORT
# ============================================================
# rounds first, so that zero and tiny values keep the same width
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
        .x = undefined
        if .kind = 1 and bDur#[.k] > 0
            .x = bRev#[.k] / bDur#[.k]
        elsif .kind = 2 and bWt#[.k] > 0
            .x = bWr#[.k] / bWt#[.k]
        elsif .kind = 3 and bDur#[.k] > 0
            .x = bLen#[.k] / bDur#[.k] / sampleRate
        elsif .kind = 4 and bComp#[.k] > 0
            .x = bAgr#[.k] / bComp#[.k]
        elsif .kind = 5
            .x = bDisp#[.k]
        elsif .kind = 6 and bMove#[.k] > 0
            .x = bSame#[.k] / bMove#[.k]
        endif
        @num: .x, 2
        .s$ = .s$ + " " + num.s$
    endfor
    appendInfoLine: "  ", .name$, .s$
endproc

procedure report
    .ms = 1000 / sampleRate
    writeInfoLine: "=== Beat-Synced ZigZag v1.0.1 ==="
    appendInfoLine: "Source: ", origName$, " | ", fixed$(dur, 3), " s | ", nSrc, " samples | ", sampleRate, " Hz | ", nOrigCh, " channel(s)"
    appendInfoLine: "Preset: ", presetName$[preset], " | Mode: ", modeName$[cMode], " | Seed: ", usedSeed
    appendInfoLine: ""
    appendInfoLine: "--- Segmentation ---"
    appendInfoLine: "Borders: ", segName$[cSeg], if cSeg = 3 then " (" + gridType$ + ")" else "" fi
    if cSeg <= 2
        appendInfoLine: "Tempo: ", fixed$(bpm, 2), " quarter notes/min (", bpmSource$, "; not detected) | ", sigName$[time_signature], " | ", subName$[cSub], " = ", fixed$(gridN * .ms, 2), " ms | grid offset ", fixed$(offsetN / sampleRate, 3), " s"
    endif
    if cSeg = 2
        appendInfoLine: "Borders moved to onsets: ", nMoved, " of ", nEdge, " | mean ", fixed$(if nMoved > 0 then sumMove / nMoved * .ms else 0 fi, 1), " ms, largest ", fixed$(maxMove * .ms, 1), " ms"
    endif
    appendInfoLine: "Basic segments: ", nBase, " | untouched before: ", headLen, " samples, after: ", tailLen, " samples", if nDropped > 0 then " | DROPPED by choice: " + string$(nDropped) + " samples" else "" fi
    appendInfoLine: "Onset candidates: ", nOns, if silent then " | the source is silent" else "" fi, if nUnmeasured > 0 then " | segments too short or silent for descriptors: " + string$(nUnmeasured) else "" fi
    appendInfoLine: "Asymmetry of the events: ", fixed$(asymMin, 3), " to ", fixed$(asymMax, 3)
    appendInfoLine: ""
    appendInfoLine: "--- Direction ---"
    appendInfoLine: "Syntax: ", synName$[cSyn], " | motif ", synMotif$, if motif_operation > 1 then " (after " + opName$[motif_operation] + ")" else "" fi, " | strength ", fixed$(cStrength, 2), " | form: ", trajName$[cTraj]
    appendInfoLine: "Morphology: coupling ", fixed$(cCoup, 2), if cCoup > 0 then " | " + strName$[strategy] + " | " + desName$[descriptor] else " (not used for polarity)" fi
    appendInfoLine: "Resolution: ", pathName$[resolution_path], if resolution_path > 1 then " | levels " + string$(-coarse_levels) + " to +" + string$(fine_levels) else "" fi, if nVoi > 1 and max(level#) > min(level#) then " | voices on different levels" else "" fi, " | events ", fixed$(lenMin * .ms, 1), " / ", fixed$(lenSum / nProcEv * .ms, 1), " / ", fixed$(lenMax * .ms, 1), " ms (min / mean / max)"
    appendInfoLine: "Hierarchy depth: ", hierarchy_depth, if hierarchy_depth > 1 then " | macro " + macro_motif$ + " on groups of " + string$(macroSize) + if hierarchy_depth > 2 then " | micro " + micro_motif$ + " in " + string$(micro_divisions) + " parts" else "" fi else "" fi, " | reversed nodes: ", nMacroRev, " macro, ", nMesoRev, " meso, ", nMicroRev, " micro"
    if hierarchy_depth > 1
        appendInfoLine: "  applied from the inside out: micro, then meso, then macro; final polarity = product"
    endif
    appendInfoLine: "Symmetry: ", symName$[if mirror > 0 then symmetry else polSym fi], if mirror > 0 and polSym > 1 then " over a " + symName$[polSym] else "" fi, if segment_order = 2 then " | segments in reversed order" else "" fi, " | measured: ", fixed$(round(1000 * symmetryShare) / 10, 1), "% of voice 1 has equal polarity when read from the end"
    appendInfoLine: "Events: ", nProcEv, " | forward ", nFwd, ", reversed ", nRev, " (", fixed$(100 * nRev / nProcEv, 1), "%) | transitions ", nTrans
    appendInfoLine: "Reversed share of the time: ", fixed$(100 * durRev / (durRev + durFwd), 1), "%"
    appendInfoLine: "Morphological reversal weight: ", if wtAll > 0 then fixed$(wtRev / wtAll, 3) else "-" fi, "  (sum of duration x asymmetry of reversed events / same sum for all events)"
    for .v to nVoi
        .s$ = ""
        for .k to min(10, nArch[.v])
            .s$ = .s$ + " " + arch$[.v, .k] + tag$[.v, .k]
        endfor
        if nArch[.v] > 0
            appendInfoLine: "  Motifs, voice ", .v, ":", .s$, if nArch[.v] > 10 then " ... (" + string$(nArch[.v]) + ")" else "" fi
        endif
    endfor
    if nRecall + nMutation > 0
        appendInfoLine: "  Statements recalled: ", nRecall, " (=n repeats statement n, ~n in part) | mutated: ", nMutation, " (*)"
    endif
    .s$ = ""
    .last = min(vE2#[1], vE1#[1] + 31)
    for .i from vE1#[1] to .last
        .s$ = .s$ + " " + if eProc#[.i] then string$(mB#[eM#[.i]]) else "(rest)" fi + if eP#[.i] = 1 then "+" else "-" fi
    endfor
    appendInfoLine: "  Order of source segments, voice 1:", .s$, if .last < vE2#[1] then " ..." else "" fi
    if nVoi > 1
        appendInfoLine: ""
        appendInfoLine: "--- Voices ---"
        appendInfoLine: nVoi, " voices | relation: ", relName$[cRel], if cRel = 5 then " (" + canonName$[canon_type] + ", delay " + string$(canon_delay) + " segments)" else "" fi, if voice_material = 2 then " | each voice starts elsewhere in the source" else "" fi
        appendInfoLine: "Agreement of polarity (share of common time): ", fixed$(agreement, 3), " | complementary: ", fixed$(1 - agreement, 3)
        .s$ = ""
        for .v to nVoi
            for .w from .v + 1 to nVoi
                @num: pairAgr[.v, .w], 2
                .s$ = .s$ + " " + string$(.v) + "-" + string$(.w) + ": " + num.s$
            endfor
        endfor
        appendInfoLine: "  Pairs:", .s$
        .s$ = ""
        for .v to nVoi
            .s$ = .s$ + " " + string$(.v) + ": " + fixed$((eOn#[vE2#[.v]] + eL#[vE2#[.v]] - vDelay#[.v]) / sampleRate, 3) + " s (entry " + fixed$(vDelay#[.v] / sampleRate, 3) + ", reversed " + fixed$(100 * vRev[.v] / vDur[.v], 0) + "%)"
        endfor
        appendInfoLine: "  Length of voice", .s$
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Space ---"
    appendInfoLine: "Mode: ", spaName$[cSpa], " | ", nOut, " output channel(s)", if ring then " (ring, clockwise; 1 = front left, 2 = front right)" else "" fi, " | source: ", policy$
    if spatial
        appendInfoLine: "Extent ", fixed$(cExt, 2), " | ", shapeName$[trajectory_shape], " | opposite movement: ", oppName$[opposite_movement], " | ", contName$[continuity], " | form: ", formName$[spatial_form], " | morphology ", fixed$(spatial_morphology, 2)
        if hasCoupling
            appendInfoLine: "Spatiotemporal coupling: ", fixed$(cST, 2), " (share of the disagreements given up in favour of the coupled direction)"
        else
            appendInfoLine: "Spatiotemporal coupling: does not apply to this mode"
        endif
        if moveDur > 0
            appendInfoLine: "Measured: left-to-right when forward, right-to-left when reversed in ", fixed$(100 * sameDur / moveDur, 1), "% of the moving time"
        endif
        appendInfoLine: "Events without net movement: ", fixed$(100 * staticDur / (durFwd + durRev), 1), "% of the time (not counted above)"
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Form, in ", nBin, " equal parts of the output ---"
    @binLine: "reversed share          ", 1
    @binLine: "morphological weight    ", 2
    @binLine: "mean event length (s)   ", 3
    if nVoi > 1
        @binLine: "agreement of the voices ", 4
    endif
    if spatial
        @binLine: "spatial dispersion      ", 5
        @binLine: "directions in agreement ", 6
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Output ---"
    .expect = nSrc - nDropped
    appendInfoLine: "Length: ", outSamples, " samples = ", fixed$(outSamples / sampleRate, 3), " s | source ", nSrc, " | difference ", outSamples - nSrc
    .late = 0
    for .v to nVoi
        .late = max(.late, vDelay#[.v])
    endfor
    if outSamples <> nSrc
        appendInfoLine: "  from: later entries ", .late, ", mirror ", vMirror#[1], ", further cycles ", (nCyc - 1) * .expect, ", dropped ", -nDropped, " samples"
    endif
    appendInfoLine: "Source covered by voice 1: ", covered, " of ", nSrc, " samples | used again: ", repeated
    appendInfoLine: "Joins: ", boundName$[cBound], if cBound > 1 then " (" + fixed$(smoothN * .ms, 1) + " ms)" else "" fi, " | breaks in the source reading: ", nBreaks
    if nResult > 0
        appendInfoLine: "Peak: ", fixed$(peakAfter, 4), " | each voice x ", fixed$(voiceGain, 4), " | global gain x ", fixed$(globalGain, 4), " (", gainName$[gain_policy], ")"
    else
        appendInfoLine: "No sound was made (structure only)."
    endif
    appendInfoLine: "Time: analysis ", fixed$(timeAnalysis, 2), " s, plan ", fixed$(timePlan, 2), " s, rendering ", fixed$(timeRender, 2), " s"
    if nLimited > 0
        @note: string$(nLimited) + " segments were divided less than asked (Minimum_segment_ms = " + string$(minimum_segment_ms) + ")"
    endif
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
        .y = undefined
        if .kind = 1 and bDur#[.k] > 0
            .y = bRev#[.k] / bDur#[.k]
        elsif .kind = 2 and bWt#[.k] > 0
            .y = bWr#[.k] / bWt#[.k]
        elsif .kind = 3 and bDur#[.k] > 0
            .y = bLen#[.k] / bDur#[.k] / .top
        elsif .kind = 4 and bComp#[.k] > 0
            .y = bAgr#[.k] / bComp#[.k]
        elsif .kind = 5
            .y = bDisp#[.k]
        elsif .kind = 6 and bMove#[.k] > 0
            .y = bSame#[.k] / bMove#[.k]
        endif
        if .y <> undefined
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
    .fwd$ = "{0.20, 0.58, 0.28}"
    .rev$ = "{0.78, 0.22, 0.22}"
    .none$ = "{0.80, 0.80, 0.80}"
    .vc$[1] = "{0.16, 0.40, 0.75}"
    .vc$[2] = "{0.90, 0.50, 0.10}"
    .vc$[3] = "{0.50, 0.30, 0.70}"
    .vc$[4] = "{0.05, 0.60, 0.60}"
    .vc$[5] = "{0.75, 0.30, 0.55}"
    .vc$[6] = "{0.45, 0.45, 0.10}"
    .vc$[7] = "{0.35, 0.35, 0.40}"
    .vc$[8] = "{0.55, 0.35, 0.20}"
    .kc$[1] = "{0.45, 0.50, 0.60}"
    .kc$[2] = "{0.90, 0.50, 0.10}"
    .kc$[3] = "{0.50, 0.30, 0.70}"
    .kc$[4] = "{0.16, 0.40, 0.75}"
    .kc$[5] = "{0.05, 0.60, 0.60}"
    .outDur = outSamples / sampleRate
    .name$ = replace$(origName$, "_", "\_ ", 0)

    Erase all
    Solid line
    @panel: 12, 0.60, 7.70, 0.05, 0.35, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Beat-Synced ZigZag##"
    @panel: 7, 0.60, 7.70, 0.35, 0.53, 0, 1, 0, 1
    Colour: .text$
    Text: 0.5, "centre", 0.5, "half", .name$ + "  |  " + presetName$[preset] + "  |  " + modeName$[cMode]

    # === A. SOURCE AND BORDERS ===
    .y1 = 0.78
    .y2 = 1.48
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    Paint rectangle: .grey$, 0, dur, 0, 1
    @drawWave: src, "{0.55, 0.55, 0.55}", .y1, .y2, dur
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    if nBase <= 400
        for .i to nBase + 1
            .s = if .i <= nBase then bA#[.i] else tailStart fi
            Colour: .kc$[bK#[.i]]
            Draw line: .s / sampleRate, 0, .s / sampleRate, 1
        endfor
    endif
    @titleBox: .y1, .y2, "##Source##  |  " + fixed$(dur, 2) + " s, " + string$(nBase) + " segments  |  borders: " + segName$[cSeg] + if cSeg = 2 then ", orange = moved (" + string$(nMoved) + ")" else if cSeg = 5 then ": teal = valley, blue = onset" else "" fi fi + if nBase > 400 then " (too many to draw)" else "" fi
    @timeMarks: .y1, .y2, dur

    # === B. MORPHOLOGY ===
    .y1 = 1.93
    .y2 = 2.53
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, dur, 0, 1
    Paint rectangle: .grey$, 0, dur, 0, 1
    for .i to nBase
        Paint rectangle: "{0.98, 0.84, 0.66}", bA#[.i] / sampleRate, (bA#[.i] + bL#[.i]) / sampleRate, 0, bAsym#[.i]
    endfor
    .span = 0
    if silent = 0
        # curves are thinned for the drawing only
        .hop = max(1, floor(nF / 1200))
        .lo = 1e9
        .hi = 0
        for .i to nF
            if cen#[.i] > 0
                .lo = min(.lo, cen#[.i])
                .hi = max(.hi, cen#[.i])
            endif
        endfor
        .span = max(0.5, .hi - .lo)
        .k = 1 + .hop
        while .k <= nF
            .j = .k - .hop
            .t1 = max(0, min(dur, fr1 + (.j - 1) * frDt))
            .t2 = max(0, min(dur, fr1 + (.k - 1) * frDt))
            if .t2 > .t1
                if cen#[.j] > 0 and cen#[.k] > 0
                    Colour: "{0.50, 0.30, 0.70}"
                    Draw line: .t1, (cen#[.j] - .lo) / .span, .t2, (cen#[.k] - .lo) / .span
                endif
                Colour: "{0.25, 0.25, 0.30}"
                Draw line: .t1, 1 + level_dB#[.j] / 60, .t2, 1 + level_dB#[.k] / 60
            endif
            .k = .k + .hop
        endwhile
    endif
    @titleBox: .y1, .y2, "##Morphology##  |  orange: asymmetry of the segment (0 to 1)  |  dark: energy (60 dB)  |  violet: brightness (" + if silent then "silent)" else fixed$(.span, 1) + " octaves)" fi

    # === C. DIRECTION OF EVERY EVENT, ALL VOICES ===
    .y1 = 2.80
    .rowH = if nVoi = 1 then 0.50 else max(0.20, min(0.34, 1.7 / nVoi)) fi
    .y2 = .y1 + .rowH * nVoi
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 0, nVoi
    Paint rectangle: .grey$, 0, outSamples, 0, nVoi
    .few = if nEv <= 64 then 1 else 0 fi
    for .i to nEv
        .b = nVoi - eV#[.i] + 0.12
        .x1 = eOn#[.i]
        .x2 = .x1 + eL#[.i]
        .gap = min(0.0006 * outSamples, 0.15 * eL#[.i])
        if .few
            Paint rectangle: if eProc#[.i] = 0 then "{0.88, 0.88, 0.88}" else if eP#[.i] = 1 then "{0.82, 0.94, 0.82}" else "{1.00, 0.84, 0.84}" fi fi, .x1 + .gap, .x2 - .gap, .b, .b + 0.76
            Colour: if eProc#[.i] = 0 then "{0.45, 0.45, 0.45}" else if eP#[.i] = 1 then .fwd$ else .rev$ fi fi
            .p = 0.18 * eL#[.i]
            .q = min(0.25 * eL#[.i], 0.010 * outSamples) * eP#[.i]
            .from = if eP#[.i] = 1 then .x1 + .p else .x2 - .p fi
            .to = if eP#[.i] = 1 then .x2 - .p else .x1 + .p fi
            .m = .b + 0.38
            Draw line: .from, .m, .to, .m
            Draw line: .to, .m, .to - .q, .m + 0.16
            Draw line: .to, .m, .to - .q, .m - 0.16
        else
            Paint rectangle: if eProc#[.i] = 0 then .none$ else if eP#[.i] = 1 then .fwd$ else .rev$ fi fi, .x1, max(.x2 - .gap, .x1 + 0.0004 * outSamples), .b, .b + 0.76
        endif
    endfor
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 0, nVoi
    Colour: "Black"
    if nVoi > 1
        for .v to nVoi
            One mark left: nVoi - .v + 0.5, "no", "no", "no", string$(.v)
        endfor
    endif
    @titleBox: .y1, .y2, "##" + if nVoi > 1 then "Voices" else "Direction" fi + "##  |  green: forward, red: reversed, grey: untouched  |  width: real duration" + if nVoi > 1 then "  |  " + relName$[cRel] + ", agreement " + fixed$(agreement, 2) else "" fi

    # === D. HIERARCHY OF VOICE 1 ===
    if hierarchy_depth > 1
        .y1 = .y2 + 0.27
        .rows = hierarchy_depth + 1
        .y2 = .y1 + 0.15 * .rows
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 0, .rows
        Paint rectangle: .grey$, 0, outSamples, 0, .rows
        for .i from vE1#[1] to vE2#[1]
            .x1 = eOn#[.i]
            .x2 = .x1 + eL#[.i]
            for .r to .rows
                .s = if .r = 1 then eMac#[.i] else if .r = 2 then eMes#[.i] else if .r = .rows then eP#[.i] else eMic#[.i] fi fi fi
                Paint rectangle: if eProc#[.i] = 0 then .none$ else if .s = 1 then "{0.55, 0.80, 0.60}" else "{0.90, 0.55, 0.55}" fi fi, .x1, .x2, .rows - .r + 0.12, .rows - .r + 0.88
            endfor
        endfor
        Colour: "{0.10, 0.10, 0.15}"
        for .i from vE1#[1] + 1 to vE2#[1]
            # borders of the groups and of the segments
            if eM#[.i] <> eM#[.i - 1] and nEv <= 400
                .k = if mKey#[eM#[.i]] <> mKey#[eM#[.i - 1]] then .rows else .rows - 1 fi
                Draw line: eOn#[.i], 0, eOn#[.i], .k
            endif
        endfor
        One mark left: .rows - 0.5, "no", "no", "no", "macro"
        One mark left: .rows - 1.5, "no", "no", "no", "meso"
        if .rows = 4
            One mark left: 1.5, "no", "no", "no", "micro"
        endif
        One mark left: 0.5, "no", "no", "no", "final"
        @titleBox: .y1, .y2, "##Hierarchy, voice 1##  |  own polarity of each level; final = product  |  in the order of the output"
    endif

    # === E. SOURCE TO OUTPUT ===
    .y1 = .y2 + 0.27
    .y2 = .y1 + 1.05
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, .outDur, 0, dur
    Paint rectangle: .grey$, 0, .outDur, 0, dur
    Line width: if nEv <= 400 then 1.5 else 1 fi
    for .i to nEv
        Colour: if eProc#[.i] = 0 then "{0.55, 0.55, 0.55}" else if eP#[.i] = 1 then .fwd$ else .rev$ fi fi
        .a = eA#[.i] / sampleRate
        .b = .a + eL#[.i] / sampleRate
        .x1 = eOn#[.i] / sampleRate
        .x2 = .x1 + eL#[.i] / sampleRate
        Draw line: .x1, if eP#[.i] = 1 then .a else .b fi, .x2, if eP#[.i] = 1 then .b else .a fi
    endfor
    Line width: 1
    @titleBox: .y1, .y2, "##Source time against output time##  |  rising: forward, falling: reversed"
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, .outDur, 0, dur
    One mark left: 0.03 * dur, "no", "no", "no", "0"
    One mark left: 0.97 * dur, "no", "no", "no", fixed$(dur, 1)

    # === F. SPACE ===
    if spatial
        .y1 = .y2 + 0.27
        .y2 = .y1 + 0.95
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 1.05, -1.05
        Paint rectangle: .grey$, 0, outSamples, 1.05, -1.05
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, outSamples, 0
        .points = max(1, min(12, floor(6000 / nEv)))
        for .v to nVoi
            for .i from vE1#[.v] to vE2#[.v]
                # one voice: colour = temporal polarity; several: the voice
                Colour: if nVoi > 1 then .vc$[.v] else if eProc#[.i] = 0 then "{0.55, 0.55, 0.55}" else if eP#[.i] = 1 then .fwd$ else .rev$ fi fi fi
                Line width: if nVoi > 1 and eP#[.i] = -1 then 2.2 else 1.1 fi
                @place: .i, 0
                .old = place.x
                for .k to .points
                    @place: .i, .k / .points
                    Draw line: eOn#[.i] + (.k - 1) / .points * eL#[.i], .old, eOn#[.i] + .k / .points * eL#[.i], place.x
                    .old = place.x
                endfor
            endfor
        endfor
        Line width: 1
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, outSamples, 1.05, -1.05
        Colour: "Black"
        One mark left: -0.95, "no", "no", "no", if ring then "-180" else "left" fi
        One mark left: 0, "no", "no", "no", if ring then "front" else "0" fi
        One mark left: 0.95, "no", "no", "no", if ring then "180" else "right" fi
        .s$ = "##Space##  |  " + spaName$[cSpa] + if hasCoupling then ", coupling " + fixed$(cST, 2) else "" fi
        if moveDur > 0
            .s$ = .s$ + "  |  same direction as time: " + fixed$(100 * sameDur / moveDur, 0) + "\%  of the moving time"
        endif
        @titleBox: .y1, .y2, .s$ + if nVoi > 1 then "  |  colour: voice, thick: reversed" else "" fi
    endif

    # === G. FORM, MEASURED ===
    .y1 = .y2 + 0.27
    .y2 = .y1 + 0.75
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, nBin, -0.05, 1.05
    Paint rectangle: .grey$, 0, nBin, -0.05, 1.05
    .top = 1
    for .k to nBin
        if bDur#[.k] > 0
            .top = max(.top, bLen#[.k] / bDur#[.k])
        endif
    endfor
    @curve: 3, .top, "{0.55, 0.55, 0.55}"
    @curve: 2, 1, "{0.90, 0.50, 0.10}"
    @curve: 1, 1, .rev$
    if nVoi > 1
        @curve: 4, 1, "{0.16, 0.40, 0.75}"
    endif
    if spatial
        @curve: 5, 1, "{0.50, 0.30, 0.70}"
    endif
    @titleBox: .y1, .y2, "##Form, measured##  |  red: reversed share, orange: morphological weight, grey: event length (top " + fixed$(1000 * .top / sampleRate, 0) + " ms)" + if nVoi > 1 then ", blue: agreement" else "" fi + if spatial then ", violet: dispersion" else "" fi
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, nBin, -0.05, 1.05
    One mark left: 0, "no", "yes", "no", "0"
    One mark left: 1, "no", "yes", "no", "1"

    # === H. OUTPUT ===
    if nResult > 0
        .y1 = .y2 + 0.27
        .y2 = .y1 + if nOut > 2 then 0.14 * nOut else 0.65 fi
        @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
        Paint rectangle: .grey$, 0, 1, 0, 1
        @drawWave: mixOut, "{0.22, 0.46, 0.82}", .y1, .y2, .outDur
        @titleBox: .y1, .y2, "##Output##  |  " + fixed$(.outDur, 2) + " s, " + string$(nOut) + " channel(s), peak " + fixed$(peakAfter, 2)
    endif
    @timeMarks: .y1, .y2, .outDur

    # === SUMMARY ===
    .y1 = .y2 + 0.32
    .y2 = .y1 + 0.72
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.28, 0.28, 0.28}"
    .s$ = if cSeg <= 2 then fixed$(bpm, 1) + " BPM (" + bpmSource$ + "), " + sigName$[time_signature] + ", " + subName$[cSub] else segName$[cSeg] fi
    Text: 0.01, "left", 0.84, "half", "##Summary##  " + .s$ + "  |  syntax: " + synName$[cSyn] + ", " + if length(synMotif$) <= 16 then synMotif$ else left$(synMotif$, 16) + "..." fi + "  |  form: " + trajName$[cTraj]
    Text: 0.01, "left", 0.60, "half", "Events " + string$(nProcEv) + ", reversed " + string$(nRev) + "  |  reversed time " + fixed$(100 * durRev / (durRev + durFwd), 1) + "\%   |  morphological reversal weight " + if wtAll > 0 then fixed$(wtRev / wtAll, 2) else "-" fi + "  |  coupling to morphology " + fixed$(cCoup, 2)
    Text: 0.01, "left", 0.36, "half", "Resolution: " + pathName$[resolution_path] + "  |  hierarchy depth " + string$(hierarchy_depth) + "  |  symmetry: " + symName$[if mirror > 0 then symmetry else polSym fi] + "  |  voices " + string$(nVoi)
    Text: 0.01, "left", 0.12, "half", "Samples in " + string$(nSrc) + ", out " + string$(outSamples) + ", source covered " + string$(covered) + "  |  joins: " + boundName$[cBound] + "  |  seed " + string$(usedSeed)
    @panel: 6, 0.60, 7.70, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 10
    Select outer viewport: 0, 8, 0, .y2 + 0.15
endproc
