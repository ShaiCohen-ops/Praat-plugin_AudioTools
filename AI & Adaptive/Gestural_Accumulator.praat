# ============================================================
# Praat AudioTools - Gestural_Accumulator.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.6.4 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Gestural Accumulator - algorithmic composition engine that develops
#   a single sound by budgeting dissimilarity.
#
#   Source-based (legacy): variants are made independently from the
#   source, and a path through them is chosen by a budget schedule.
#
#   Recursive modes (new): every chosen sound becomes the parent of the
#   next. Several offspring are rendered and MEASURED in each generation;
#   the one that fits the budget, the root trajectory and the relation to
#   other lineages is kept. The genealogy (what descends from what) and
#   the timeline (what is heard when) are separate structures.
#
# DEVELOPMENT MODES
#   1 Source-based      the v0.5.1 engine, unchanged.
#   2 Recursive lineage each generation descends from the one before it.
#                       With several voices: one lineage per voice, all
#                       from the same root.
#   3 Branching         voices split off from existing lineages, one after
#                       the other, and then develop at different rates.
#   4 Ancestral memory  as 2, but with probability Memory_strength a step
#                       goes back to an ancestor. Four different operations:
#                         New descendant  a new child of the ancestor; the
#                                         ancestor itself is not heard.
#                         Similar region  a new child of the current sound,
#                                         chosen near the ancestor's sound.
#                         Return          the ancestor is heard again and
#                                         development continues from it.
#                         Literal repeat  an ancestor is heard again;
#                                         development continues as if not.
#
# TRANSFORMATION ENGINES (everything runs inside Praat)
#   1 Praat PSOLA - Original
#       Change gender: pitch, formants and duration change independently.
#       Needs a pitch to transpose; other sounds change formant and duration.
#   2 Sinc Resampling - Varispeed
#       speed = 2 ^ (semitones / 12)
#       Override sampling frequency: fs * speed
#       Resample: fs, 50
#       Pitch, duration and spectrum move together, as on a tape: 12 st higher
#       = half as long = every frequency doubled. No pitch analysis is used, so
#       any material can be transposed, and all channels move as one. There is
#       one mutation parameter, semitones; Time_stretch, Formant_shift_range,
#       Mutation_policy and Mutation_independence do not apply. 0 st is not
#       processed at all. Nothing in it is random.
#       Varispeed_direction: Both, Downward, Upward, or Contrasting voices
#       (voice 1 down, voice 2 up, the others free).
#       Works in every development mode, the Source-based one included.
#
# DISTANCES (all in median units: 1 = the median distance between two random
# variants of the source at +-2 st, +-15 % formant and +-15 % duration,
# measured once and then frozen; the same reference for every preset. With the
# varispeed engine the variants are varispeed too, at +-6 st, so its units are
# not the units of PSOLA and budgets of the two engines do not compare.)
#   local        a node and its actual parent
#   root         a node and the source; can fall as well as rise
#   cumulative   sum of local distances along the path of descent
#   spent        sum of all local distances made by one lineage; this is
#                what the budget schedule controls, and it never falls
#   audible      sum of distances between events that follow each other
#
# PROCESSING QUALITY (how much is searched; the sound quality is always the same)
#   Fast Exploration  12 reference variants, up to 3 candidates per step
#   Balanced          20 reference variants, up to 4 candidates per step
#   Full Search       the search of v0.6.3: N_variants, and all Candidates of
#                     the preset. Same seed, same audio as v0.6.3.
#   With varispeed the first two use a search along one line: every speed
#   change that was measured, the reference variants included, predicts where
#   the best next one is. Only that place is rendered and measured; others
#   follow only if they promise to be clearly better.
#   A seed gives a different piece in each quality. To go on with a result
#   found in Fast or Balanced, keep that quality.
#   Not used in Source-based mode, where N_variants is part of the music.
#
# SPACE (only the rendering; development, distances and onsets never use it)
#   Output_mode         Preserve source channels: nothing is placed, the result
#                       has the channels of the source.
#                       Stereo: two channels, every event is placed.
#                       From preset: Stereo if Voice_spread is above 0 and the
#                       source has 1 or 2 channels, otherwise Preserve.
#   Voice_spread        0 = everything in the centre, 1 = the full width.
#                       Several lineages stand at equal distances, from left to
#                       right; the root, their common origin, is in the centre.
#   Spatial_trajectory  Fixed              every lineage keeps its place
#                       Divergence         from the centre to its place
#                       Convergence        from its place to the centre
#                       Alternating        the other side in every generation
#                       Independent drift  a slow random path for each lineage,
#                                          from its place; it depends on the
#                                          seed, not on the sounds
#                       One lineage has no side of its own: Fixed leaves it in
#                       the centre, and Divergence, Convergence and Alternating
#                       go from side to side (growing, shrinking, equal width).
#   Mono source         equal-power panning, 0 dB per channel in the centre and
#                       +3 dB in one channel at the side.
#   Stereo source       balance, not panning: the channels are never mixed, moved
#                       or removed. At the side one channel is 12 dB weaker than
#                       the other, with the same total power. Balance 0 changes
#                       nothing.
#   More channels       with Stereo, odd channels go to the left and even
#                       channels to the right (mean of each group), then balance.
#   An event keeps its position from beginning to end. The change happens in the
#   fades of the events: the crossfades in Sequential order, 5 ms otherwise.
#
# WHICH CONTROLS WORK WHERE
#   Steps              legacy: K_steps, the number of states on the path
#                      (steps - 1 transitions). New modes: the number of
#                      generations after the root.
#   N_variants         legacy: the family that the path is chosen from.
#                      New modes: size of the calibration family, which is
#                      never heard.
#   Candidates         new modes: offspring rendered per generation.
#   Pitch_range_st, Time_stretch, Formant_shift_range
#                      legacy: distance of a variant from the source.
#                      New modes: largest change in ONE generation.
#   Voices, Temporal_organization, Inheritance, Root_trajectory, Identity,
#   Mutation, Memory   ignored in Source-based mode.
#   Overlap_mode/span  Source-based, and new modes with Sequential order.
#   Coupling, Displacement, Spacing, Time_grid
#                      ignored in Source-based mode and in Sequential order.
#   Memory_strength    only in Ancestral memory.
#
#   Allow_hold         a step may keep the present sound if that fits best. It
#                      is heard again; no node is made and nothing is spent.
#   Priority           which objective gives way when budget and root trajectory
#                      disagree. The Info window says which one was not met.
#
# Changelog v0.6.4 (2026)
#   - NEW: Processing_quality. Full Search is the search of v0.6.3; its audio
#     and tables are identical to it.
#   - NEW: a one-dimensional search for varispeed (Fast and Balanced).
#   - Without any change of the output: the pitch analysis of a PSOLA parent is
#     made once instead of for every candidate, the polyphonic mix computes the
#     fades only where there are fades, and the analysis floor is prepared once.
#   - Cache: a speed change that was measured before, of the same parent, is not
#     measured again. PSOLA has random parts and is never cached.
#   - NEW: times and counts at the end of the report (Report_timing).
#   - Tested and not used: analysis at 22050 Hz (it chose another candidate in
#     61 % of the steps) and two-stage candidates (no gain once 1 to 2
#     candidates per step are enough).
#   - runScript: calls need one more argument, after Preset.
#
# Changelog v0.6.3 (2026)
#   Only the rendering changed. Development, search, distances, onsets and both
#   engines are those of v0.6.2; with Preserve source channels the audio is
#   identical to it.
#   - NEW: Output_mode, Spatial_trajectory and Voice_spread in the main form.
#   - The polyphonic presets are stereo by default (Voice_spread 0.7; Divergent
#     Varispeed 1.0). Presets with one lineage stay as they were.
#   - Stereo also in Sequential order and in the Source-based mode.
#   - Stereo sources get balance. Before, Voice_spread could mute a channel.
#   - The report, the table of events and the figure show the positions.
#   - runScript: calls need three more arguments: Output_mode and
#     Spatial_trajectory after Pacing, Voice_spread after Budget.
#
# Changelog v0.6.2 (2026)
#   - NEW: Transformation_engine. Praat PSOLA is the original one; its audio is
#     identical to v0.6.1 in every mode and preset. Sinc Resampling - Varispeed
#     follows the MC-style varispeed of 8-channel_speed_deviations.praat v0.7.
#   - NEW presets for it: Varispeed Drift, Temporal Expansion, Temporal
#     Compression, Divergent Varispeed.
#   - NEW: Varispeed_direction in Edit_parameters (varispeed only).
#   - The feature space is calibrated with the chosen engine.
#   - When a budget or trajectory is missed with varispeed, the report says how
#     often the range of one step or the accumulated limit was the reason.
#   - Resampling precision 50 was compared with 100 and kept. With tones up to
#     20.5 kHz the errors of both are 80 dB or more below the signal, and
#     100 takes about twice the time.
#   - runScript: calls need one more argument, after Development_mode.
#
# Changelog v0.6.1 (2026)
#   The architecture, the modes and the Source-based audio are unchanged. The
#   recursive modes sound different from v0.6.0 with the same seed.
#   - Measurement: a steady noise floor (-40 dB) in the analysis copy. Before,
#     inaudibly weak artefacts could measure 2 to 3 units, which made a stable
#     identity impossible for clean harmonic sounds.
#   - One reference family for every preset, so units and budgets compare.
#   - Candidates: the size of a step comes from measured gains, and half of the
#     candidates correct the best one.
#   - Hold: a generation may keep its sound. Priority: balanced, identity or
#     budget first. Conflicts are reported, not hidden.
#   - Mutation masks never draw a parameter twice in one generation.
#   - A child that cannot be measured is never accepted: a second round, then
#     the parent is kept and reported. A degenerate feature space stops the run.
#   - Channels are analysed one by one, so opposite polarity cannot cancel.
#   - One voicing threshold for every channel, parent and child. The pitch
#     change asked for and the one measured are shown side by side.
#   - All warnings are listed at the end. The tables say whether node Sounds
#     still exist; Keep can leave them in the list.
#
# Changelog v0.6.0 (2026)
#   NEW: three recursive development modes, genealogy with full metadata,
#     direct and parametric inheritance, selective mutation, identity
#     preservation, root trajectories, ancestral memory, a sample-accurate
#     polyphonic renderer with six temporal organizations, ten presets, a
#     figure for the new modes, optional tables of nodes and events.
#   LEGACY MODE: the audio is identical to v0.5.1. Changes around it:
#   - The main form is shorter. The detailed legacy controls moved to
#     Edit_parameters with the same names and defaults. Old runScript:
#     calls need new arguments.
#   - FIX: the Info window said v0.5.0.
#   - FIX: Formant_shift_range = 0 drew a panel with an empty axis.
#   - The quadratic bubble sort was replaced by sort#; same median.
#   - NOTE added when feature extraction fails and zeros are used.
#   - Reviewed and kept, to protect the output: the "untransformed" source
#     anchor is scaled to peak 0.9 like every variant; for an even number of
#     distances the median is the lower middle value (the new modes use the
#     mean of the two middle values).
#
# Changelog v0.5.1, v0.5.0, v0.4.x: see the previous version of this file.
#   In short: v0.5.0 repaired the MFCC features, the backwards canon and the
#   random seed, introduced z-scored features and budgets in median units;
#   v0.5.1 was a visualization pass.
#
# Citation:
#   Cohen, S. (2026). Praat AudioTools: An Offline Analysis-Resynthesis
#   Toolkit for Experimental Composition.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# ============================================================

if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif

form Gestural Accumulator v0.6.4
    optionmenu Preset: 1
        option Custom
        option Smooth Drift (Hide Ruptures)
        option Violent Rupture (Expose Ruptures)
        option Nervous Energy (High Motion / Glitch)
        option Recursive Drift
        option Cellular Growth
        option Branching Canon
        option Ancestral Echoes
        option Controlled Metamorphosis
        option Departure and Return
        option Polyphonic Divergence
        option Polyphonic Convergence
        option Stable Identity, Unstable Time
        option Stable Time, Unstable Identity
        option Varispeed Drift
        option Temporal Expansion
        option Temporal Compression
        option Divergent Varispeed
    optionmenu Processing_quality: 2
        option Fast Exploration
        option Balanced
        option Full Search
    optionmenu Development_mode: 1
        option From preset
        option Source-based (legacy)
        option Recursive lineage
        option Branching lineages
        option Ancestral memory
    optionmenu Transformation_engine: 1
        option From preset
        option Praat PSOLA - Original
        option Sinc Resampling - Varispeed
    optionmenu Inheritance: 1
        option From preset
        option Direct audio
        option Parametric
    optionmenu Root_trajectory: 1
        option From preset
        option Free exploration
        option Gradual departure
        option Departure and return
        option Oscillation
        option Stable identity
    optionmenu Temporal_organization: 1
        option From preset
        option Sequential
        option Synchronous
        option Staggered canon
        option Independent polyphony
        option Convergence
        option Divergence
    optionmenu Pacing: 1
        option From preset
        option Linear
        option Accelerate
        option Decelerate
    optionmenu Output_mode: 1
        option From preset
        option Preserve source channels
        option Stereo
    optionmenu Spatial_trajectory: 1
        option From preset
        option Fixed
        option Divergence
        option Convergence
        option Alternating
        option Independent drift
    integer Steps_(0_=_preset) 0
    integer Voices_(0_=_preset) 0
    real Budget_(0_=_preset) 0
    real Voice_spread_(-1_=_preset) -1
    natural Random_seed 1987
    boolean Edit_parameters 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

if steps < 0 or voices < 0 or budget < 0
    exitScript: "Steps, voices and budget cannot be negative."
endif

# the presets use the same name
formSpread = voice_spread

@presetValues
@formOverPreset
if edit_parameters
    @editWindow
endif

if devMode = 1
    @legacyEngine
else
    @recursiveEngine
endif

selectObject: result_id
if play_result
    Play
endif
selectObject: result_id

# ==============================================================================
# PARAMETERS
# ==============================================================================

procedure presetValues
    # Legacy defaults, as in the v0.5.1 form
    devMode = 1
    engine = 1
    pacing_curve = 1
    overlap_mode = 1
    overlap_span = 1
    n_variants = 30
    k_steps = 8
    target_budget = 6
    track_motion_variance = 1
    motion_measure = 1
    pitch_range_st = 2
    time_stretch = 0.15
    formant_shift_range = 0.15
    anchor_is_source = 1
    skip_first = 1

    # Defaults of the recursive modes
    inherit = 1
    trajectory = 1
    organization = 1
    n_voices = 1
    candidates = 6
    mutation_policy = 1
    mutation_independence = 0.7
    identity_preservation = 0.5
    memory_strength = 0.4
    memory_operation = 1
    rate_spread = 0.5
    lineage_relation = 1
    temporal_coupling = 1
    temporal_displacement = 0.5
    event_spacing = 1
    time_grid = 1
    pitch_floor = 75
    pitch_ceiling = 600
    voice_spread = 0
    # 0 = Fixed with several lineages, Independent drift with one
    space_path = 0
    keep_tables = 0
    report_timing = 1
    allow_hold = 1
    priority = 1
    varispeed_direction = 1

    # The three presets of v0.5.1
    if preset = 2
        track_motion_variance = 0
        pitch_range_st = 0.5
        target_budget = 4
    elsif preset = 3
        pacing_curve = 2
        overlap_mode = 2
        pitch_range_st = 12
        target_budget = 12
    elsif preset = 4
        pacing_curve = 3
        overlap_mode = 2
        pitch_range_st = 3
        time_stretch = 0.5
        target_budget = 8
    endif

    # Presets of the recursive modes. Each states what it changes.
    if preset = 5
        # Recursive Drift: many small inherited steps, slowly away
        devMode = 2
        trajectory = 2
        k_steps = 12
        target_budget = 7
        pitch_range_st = 1
        time_stretch = 0.08
        formant_shift_range = 0.07
        mutation_independence = 0.5
        identity_preservation = 0.4
    elsif preset = 6
        # Cellular Growth: one parameter at a time, slow start, own clock.
        # Parametric, so that the gesture stays recognizable in noisy sounds.
        devMode = 2
        inherit = 2
        organization = 4
        pacing_curve = 2
        k_steps = 14
        target_budget = 9
        candidates = 8
        pitch_range_st = 3
        time_stretch = 0.25
        mutation_independence = 1
        identity_preservation = 0.7
        event_spacing = 0.7
    elsif preset = 7
        # Branching Canon: related voices, displaced entries, loosening
        devMode = 3
        organization = 3
        n_voices = 3
        k_steps = 9
        target_budget = 7
        rate_spread = 0.6
        temporal_displacement = 0.5
        temporal_coupling = 0.6
        voice_spread = 0.7
    elsif preset = 8
        # Ancestral Echoes: new children of old generations
        devMode = 4
        k_steps = 12
        target_budget = 11
        pitch_range_st = 3
        time_stretch = 0.2
        formant_shift_range = 0.2
        memory_strength = 0.5
        memory_operation = 1
        identity_preservation = 0.4
    elsif preset = 9
        # Controlled Metamorphosis: large inherited changes, all together
        devMode = 2
        trajectory = 2
        pacing_curve = 2
        k_steps = 12
        target_budget = 14
        pitch_range_st = 4
        time_stretch = 0.3
        formant_shift_range = 0.25
        mutation_policy = 4
        identity_preservation = 0.1
    elsif preset = 10
        # Departure and Return: parametric, because direct inheritance keeps
        # its traces and cannot come back
        devMode = 2
        inherit = 2
        trajectory = 3
        k_steps = 12
        target_budget = 11
        pitch_range_st = 3
        time_stretch = 0.25
        formant_shift_range = 0.2
        mutation_policy = 4
        identity_preservation = 0.3
    elsif preset = 11
        # Polyphonic Divergence: together at first, then apart in sound and time
        devMode = 2
        organization = 6
        lineage_relation = 2
        n_voices = 3
        k_steps = 9
        target_budget = 10
        pitch_range_st = 3
        time_stretch = 0.25
        formant_shift_range = 0.2
        mutation_independence = 0.3
        identity_preservation = 0.2
        rate_spread = 0.6
        temporal_displacement = 0.4
        voice_spread = 0.7
        space_path = 2
    elsif preset = 12
        # Polyphonic Convergence: apart at first, then toward each other
        devMode = 2
        inherit = 2
        organization = 5
        lineage_relation = 3
        n_voices = 3
        k_steps = 12
        target_budget = 9
        pitch_range_st = 3
        time_stretch = 0.25
        formant_shift_range = 0.2
        mutation_policy = 4
        identity_preservation = 0.3
        rate_spread = 0
        temporal_displacement = 0.8
        voice_spread = 0.7
        space_path = 3
    elsif preset = 13
        # Stable Identity, Unstable Time
        devMode = 2
        inherit = 2
        trajectory = 5
        priority = 2
        organization = 6
        n_voices = 3
        k_steps = 9
        target_budget = 4
        pitch_range_st = 0.5
        time_stretch = 0.05
        formant_shift_range = 0.03
        identity_preservation = 1
        rate_spread = 0
        temporal_displacement = 1.2
        event_spacing = 1.3
        voice_spread = 0.7
    elsif preset = 14
        # Stable Time, Unstable Identity: durations do not change, one pulse
        devMode = 2
        trajectory = 2
        organization = 2
        time_grid = 2
        n_voices = 2
        k_steps = 12
        target_budget = 16
        pitch_range_st = 5
        time_stretch = 0
        formant_shift_range = 0.3
        mutation_independence = 0.3
        identity_preservation = 0
        rate_spread = 0.8
        voice_spread = 0.7
    elsif preset = 15
        # Varispeed Drift: small inherited speed changes, slowly away
        devMode = 2
        engine = 2
        trajectory = 2
        k_steps = 12
        target_budget = 8
        pitch_range_st = 2
        identity_preservation = 0.4
    elsif preset = 16
        # Temporal Expansion: lower and longer with every generation. The direction
        # makes it progressive; the root distance has only a limit.
        devMode = 2
        engine = 2
        inherit = 2
        varispeed_direction = 2
        k_steps = 10
        target_budget = 7
        pitch_range_st = 3
        identity_preservation = 0
    elsif preset = 17
        # Temporal Compression: higher and shorter with every generation
        devMode = 2
        engine = 2
        inherit = 2
        varispeed_direction = 3
        k_steps = 14
        target_budget = 8
        pitch_range_st = 3
        identity_preservation = 0
    elsif preset = 18
        # Divergent Varispeed: one voice sinks, one rises, one wanders,
        # each on its own clock
        devMode = 2
        engine = 2
        organization = 4
        lineage_relation = 2
        varispeed_direction = 4
        n_voices = 3
        k_steps = 9
        target_budget = 8
        pitch_range_st = 3
        identity_preservation = 0.1
        rate_spread = 0.4
        temporal_displacement = 0.4
        voice_spread = 1
    endif
    presetShort$# = { "Custom", "SmoothDrift", "ViolentRupture", "NervousEnergy", "RecursiveDrift", "CellularGrowth", "BranchingCanon", "AncestralEchoes", "ControlledMetamorphosis", "DepartureReturn", "PolyphonicDivergence", "PolyphonicConvergence", "StableIdentityUnstableTime", "StableTimeUnstableIdentity", "VarispeedDrift", "TemporalExpansion", "TemporalCompression", "DivergentVarispeed" }
    presetName$ = presetShort$# [preset]
endproc

# The main form has priority over the preset.
procedure formOverPreset
    if development_mode > 1
        devMode = development_mode - 1
        if preset <= 4 and devMode > 1
            # presets 1-4 do not define these for the recursive modes
            skip_first = 0
        endif
    elsif preset > 4
        skip_first = 0
    endif
    if transformation_engine > 1
        engine = transformation_engine - 1
    endif
    if inheritance > 1
        inherit = inheritance - 1
    endif
    if root_trajectory > 1
        trajectory = root_trajectory - 1
    endif
    if temporal_organization > 1
        organization = temporal_organization - 1
    endif
    if pacing > 1
        pacing_curve = pacing - 1
    endif
    if steps > 0
        k_steps = steps
    endif
    if voices > 0
        n_voices = voices
    endif
    if budget > 0
        target_budget = budget
    endif
    if spatial_trajectory > 1
        space_path = spatial_trajectory - 1
    endif
    if formSpread >= 0
        voice_spread = formSpread
    elsif output_mode = 3 or spatial_trajectory > 1
        # stereo was asked for, so there must be some width
        if voice_spread = 0
            voice_spread = 0.7
        endif
    elsif devMode = 1
        voice_spread = 0
    endif
endproc

# Only the controls that the chosen mode uses. Standards restores the values
# that the form and the preset gave.
procedure editWindow
    .page = 1
    repeat
        if devMode = 1
            beginPause: "Edit parameters: source-based mode"
                optionmenu: "Overlap_mode", overlap_mode
                    option: "Hide Ruptures (Big Diff = Long Fade)"
                    option: "Expose Ruptures (Big Diff = Hard Cut)"
                optionmenu: "Overlap_span", overlap_span
                    option: "Accumulated composite (multi-layer smear)"
                    option: "Previous variant only (strict pairwise)"
                natural: "N_variants", string$ (n_variants)
                boolean: "Track_motion_variance", track_motion_variance
                optionmenu: "Motion_measure", motion_measure
                    option: "Delta-MFCC (frame-to-frame motion)"
                    option: "Temporal dispersion (per-coefficient SD)"
                positive: "Pitch_range_st", string$ (pitch_range_st)
                if engine = 1
                    positive: "Time_stretch", string$ (time_stretch)
                    real: "Formant_shift_range", string$ (formant_shift_range)
                endif
                boolean: "Anchor_is_source", anchor_is_source
                boolean: "Skip_first", skip_first
            clicked = endPause: "Cancel", "Standards", "Run", 3, 1
        elsif .page = 1
            beginPause: "Edit parameters 1 of 3: mutation and identity"
                comment: "Ranges = largest change in one generation."
                real: "Pitch_range_st", string$ (pitch_range_st)
                if engine = 1
                    real: "Time_stretch", string$ (time_stretch)
                    real: "Formant_shift_range", string$ (formant_shift_range)
                else
                    comment: "Varispeed: duration and spectrum follow the pitch."
                    optionmenu: "Varispeed_direction", varispeed_direction
                        option: "Both"
                        option: "Downward (longer)"
                        option: "Upward (shorter)"
                        option: "Contrasting voices"
                endif
                natural: "Candidates", string$ (candidates)
                if processing_quality < 3
                    comment: "Up to " + if processing_quality = 1 then "3" else "4" fi + " candidates are used in this Processing_quality."
                endif
                if engine = 1
                    optionmenu: "Mutation_policy", mutation_policy
                        option: "Selective (uses independence)"
                        option: "Alternating"
                        option: "Coordinated"
                        option: "All parameters"
                    real: "Mutation_independence", string$ (mutation_independence)
                endif
                real: "Identity_preservation", string$ (identity_preservation)
                optionmenu: "Priority", priority
                    option: "Balanced"
                    option: "Identity first"
                    option: "Budget first"
                boolean: "Allow_hold", allow_hold
            clicked = endPause: "Cancel", "Standards", "Next", 3, 1
        elsif .page = 2
            beginPause: "Edit parameters 2 of 3: lineages, memory, analysis"
                real: "Memory_strength", string$ (memory_strength)
                optionmenu: "Memory_operation", memory_operation
                    option: "New descendant"
                    option: "Similar region"
                    option: "Return"
                    option: "Literal repeat"
                    option: "Mixed"
                optionmenu: "Lineage_relation", lineage_relation
                    option: "Independent"
                    option: "Diverging"
                    option: "Converging"
                real: "Rate_spread", string$ (rate_spread)
                natural: "N_variants", string$ (n_variants)
                boolean: "Track_motion_variance", track_motion_variance
                optionmenu: "Motion_measure", motion_measure
                    option: "Delta-MFCC (frame-to-frame motion)"
                    option: "Temporal dispersion (per-coefficient SD)"
                if engine = 1
                    positive: "Pitch_floor", string$ (pitch_floor)
                    positive: "Pitch_ceiling", string$ (pitch_ceiling)
                endif
            clicked = endPause: "Cancel", "Standards", "Back", "Next", 4, 1
        else
            beginPause: "Edit parameters 3 of 3: time and output"
                comment: "Displacement and spacing: 1 = the duration of the source."
                real: "Temporal_coupling", string$ (temporal_coupling)
                real: "Temporal_displacement", string$ (temporal_displacement)
                positive: "Event_spacing", string$ (event_spacing)
                optionmenu: "Time_grid", time_grid
                    option: "Follows event durations"
                    option: "Regular pulse"
                boolean: "Skip_first", skip_first
                real: "Voice_spread", string$ (voice_spread)
                optionmenu: "Keep", keep_tables + 1
                    option: "Result only"
                    option: "Result and tables"
                    option: "Result, tables and node Sounds"
                boolean: "Report_timing", report_timing
                comment: "Used in Sequential order only:"
                optionmenu: "Overlap_mode", overlap_mode
                    option: "Hide Ruptures (Big Diff = Long Fade)"
                    option: "Expose Ruptures (Big Diff = Hard Cut)"
                optionmenu: "Overlap_span", overlap_span
                    option: "Accumulated composite (multi-layer smear)"
                    option: "Previous variant only (strict pairwise)"
            clicked = endPause: "Cancel", "Standards", "Back", "Run", 4, 1
            if clicked <> 0
                keep_tables = keep - 1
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
        elsif devMode = 1
            .page = 4
        elsif .page > 1 and clicked = 3
            .page -= 1
        else
            .page += 1
        endif
    until .page = 4
endproc

# ==============================================================================
# SOURCE-BASED MODE (LEGACY): the engine of v0.5.1
# ==============================================================================

procedure legacyEngine
    # v0.4.2 Tier 2 fix: rebuild pacing_curve$ and overlap_mode$ from
    # the FINAL numeric values. v0.4.1 left these as the form's
    # original strings, so after a preset override the displayed name
    # could disagree with the actual numeric used during synthesis.
    # Cosmetic-only bug (audio was correct), but the info log and viz
    # stat panel showed wrong labels under presets 2-4.
    if pacing_curve = 1
        pacing_curve$ = "Linear"
    elsif pacing_curve = 2
        pacing_curve$ = "Accelerate"
    else
        pacing_curve$ = "Decelerate"
    endif

    if overlap_mode = 1
        overlap_mode$ = "Hide ruptures"
    else
        overlap_mode$ = "Expose ruptures"
    endif

    if overlap_span = 1
        overlap_span$ = "Composite"
    else
        overlap_span$ = "Pairwise"
    endif

    if motion_measure = 1
        motion_measure$ = "Delta-MFCC"
    else
        motion_measure$ = "Dispersion (SD)"
    endif

    # ==============================================================================
    # 1b. PARAMETER VALIDATION  (v0.5.0)
    # ==============================================================================
    warn_lines$ = ""

    # Formant ratio must stay strictly positive: f_shift is drawn from
    # 1 +/- formant_shift_range, so a range >= 1 can produce ratio <= 0.
    if formant_shift_range < 0
        formant_shift_range = 0
        warn_lines$ = warn_lines$ + "  ! Formant_shift_range < 0 -> clamped to 0" + newline$
    endif
    if formant_shift_range > 0.95
        formant_shift_range = 0.95
        warn_lines$ = warn_lines$ + "  ! Formant_shift_range > 0.95 -> clamped (ratio must stay > 0)" + newline$
    endif

    if engine = 2 and pitch_range_st > 24
        pitch_range_st = 24
        warn_lines$ = warn_lines$ + "  ! Pitch_range_st > 24 -> clamped for varispeed" + newline$
    endif

    # Change gender is documented as unreliable above a duration factor
    # of 3. It does not error above that, but quality degrades.
    if 1 + time_stretch > 3
        time_stretch = 2.0
        warn_lines$ = warn_lines$ + "  ! Time_stretch clamped so 1 + stretch <= 3 (Change gender limit)" + newline$
    endif

    # Variants are never reused, so the path cannot be longer than the family.
    if k_steps > n_variants
        k_steps = n_variants
        warn_lines$ = warn_lines$ + "  ! K_steps > N_variants -> clamped to " + string$(n_variants) + newline$
    endif

    # ==============================================================================
    # 2. SETUP (Stereo-Aware)
    # ==============================================================================
    # v0.5.0 CRITICAL 3: v0.4.2 had `randomseed = random_seed`, which
    # only created a numeric variable and never touched the generator,
    # so the reported seed described nothing. Praat needs the explicit
    # call below; the generator is returned to its safe unpredictable
    # state once the variant family has been drawn.
    random_initializeWithSeedUnsafelyButPredictably (random_seed)

    user_original_id = selected("Sound")
    user_name$ = selected$("Sound")
    n_channels_orig = Get number of channels

    # Create WORK COPY (Stereo if original is stereo)
    selectObject: user_original_id
    Copy: "Work_Copy_Base"
    work_id = selected("Sound")

    # Store original duration for viz
    selectObject: user_original_id
    original_duration = Get total duration

    # Varispeed does not require pitch detection. Keep the legacy PSOLA path intact.
    if engine <> 2
        # Create a MONO version strictly for Pitch Analysis
        if n_channels_orig > 1
            Convert to mono
            analysis_id = selected("Sound")
        else
            Copy: "Analysis_Temp"
            analysis_id = selected("Sound")
        endif

        selectObject: analysis_id
        noprogress To Pitch: 0.0, 75, 600
        base_pitch = Get quantile: 0.0, 0.0, 0.5, "Hertz"
        removeObject: selected("Pitch")
        removeObject: analysis_id

        if base_pitch = undefined or base_pitch < 50
            base_pitch = 150
        endif
    endif

    writeInfoLine: "=== Gestural Accumulator v0.6.4 (source-based): ", preset$, " ==="
    appendInfoLine: "Original: ", user_name$
    appendInfoLine: "Channels: ", n_channels_orig
    if engine = 2
        appendInfoLine: "Engine: Sinc Resampling - Varispeed (duration and spectrum follow the pitch)"
        appendInfoLine: "No pitch analysis: varispeed transposes the whole Sound"
    else
        appendInfoLine: "Base pitch: ", fixed$(base_pitch, 1), " Hz"
    endif
    appendInfoLine: "Seed: ", random_seed, " (generator actually initialized)"
    if warn_lines$ <> ""
        appendInfoLine: ""
        appendInfoLine: "Parameter adjustments:"
        appendInfo: warn_lines$
    endif
    appendInfoLine: ""
    if anchor_is_source
        appendInfoLine: "Generating ", n_variants, " variants (variant 1 = untransformed source)..."
    else
        appendInfoLine: "Generating ", n_variants, " variants..."
    endif

    # ==============================================================================
    # 3. GENERATE VARIANTS (With Physics Safety)
    # ==============================================================================
    selectObject: work_id
    current_dur = Get total duration

    for i from 1 to n_variants
        # 1. Calculate Target Parameters
        # v0.5.0 fix 5: variant 1 is the untransformed source when
        # Anchor_is_source is on, so the path has a real origin and
        # Skip_first means "start at the source but don't sound it".
        is_anchor = 0
        if anchor_is_source and i = 1
            is_anchor = 1
            st_shift = 0
            f_shift = 1.0
            dur_factor = 1.0
        else
            st_shift = randomUniform(-pitch_range_st, pitch_range_st)
            f_shift = randomUniform(1.0 - formant_shift_range, 1.0 + formant_shift_range)

            # 2. DURATION PHYSICS (The Crash Fix)
            min_stretch = 1.0 - time_stretch
            if min_stretch < 0.1
                min_stretch = 0.1
            endif
            dur_factor = randomUniform(min_stretch, 1.0 + time_stretch)

            # SAFETY: Ensure resulting duration is at least 0.064s (Praat Limit)
            projected_dur = current_dur * dur_factor
            if projected_dur < 0.064
                 dur_factor = 0.07 / current_dur
            endif
        endif

        if engine = 2
            # varispeed: one parameter, the other two follow
            f_shift = 2 ^ (st_shift / 12)
            dur_factor = 1 / f_shift
        endif

        if engine <> 2
            target_pitch = base_pitch * (2 ^ (st_shift / 12))
        endif

        # Store transform params for viz
        variant_pitch_shift[i] = st_shift
        variant_formant_shift[i] = f_shift
        variant_duration_factor[i] = dur_factor

        # 3. Process
        selectObject: work_id
        if is_anchor
            # Untouched source - no Change gender pass at all
            Copy: "Variant_source"
            v_id'i' = selected("Sound")
        elsif engine = 2
            @varispeed: work_id, st_shift, 50
            v_id'i' = varispeed.id
        elsif n_channels_orig > 1
            # v0.5.0 fix 10: process EVERY channel, not just the first
            # two. v0.4.2 read only selected("Sound",1) and (,2), so with
            # 4-channel input channels 3-4 were dropped from the output
            # and also leaked into the object list on every iteration.
            Extract all channels
            for c from 1 to n_channels_orig
                ch'c' = selected("Sound", c)
            endfor
            for c from 1 to n_channels_orig
                selectObject: ch'c'
                nowarn noprogress Change gender: 75, 600, f_shift, target_pitch, 1.0, dur_factor
                vch'c' = selected("Sound")
            endfor
            selectObject: vch1
            for c from 2 to n_channels_orig
                plusObject: vch'c'
            endfor
            # Combine to stereo accepts N sounds and yields N channels
            Combine to stereo
            v_id'i' = selected("Sound")
            for c from 1 to n_channels_orig
                removeObject: ch'c'
                removeObject: vch'c'
            endfor
        else
            # MONO PATH
            nowarn noprogress Change gender: 75, 600, f_shift, target_pitch, 1.0, dur_factor
            v_id'i' = selected("Sound")
        endif

        selectObject: v_id'i'
        Scale peak: 0.9
    endfor

    # v0.5.0 CRITICAL 3: all random draws are done; hand the generator
    # back to its safe unpredictable state.
    random_initializeSafelyAndUnpredictably ()

    appendInfoLine: "  Variants created"

    # ==============================================================================
    # 4. FEATURE EXTRACTION (Safety Wrapped)
    # ==============================================================================
    appendInfoLine: "Analyzing timbral features..."
    base_dim = 13
    if track_motion_variance
        total_dim = 26
    else
        total_dim = 13
    endif

    failed_features = 0
    for i from 1 to n_variants
        selectObject: v_id'i'

        # Temp mono for analysis
        if n_channels_orig > 1
            Convert to mono
            analyze_obj = selected("Sound")
        else
            Copy: "Temp_Analyze"
            analyze_obj = selected("Sound")
        endif

        # CRASH PROTECTION: Check duration before MFCC
        dur_check = Get total duration

        if dur_check > 0.025
            nocheck nowarn noprogress To MFCC: base_dim, 0.015, 0.005, 100.0, 100.0, 8000

            if numberOfSelected("MFCC") = 1
                mfcc_id = selected("MFCC")
                To Matrix
                mat_id = selected("Matrix")
                n_cols = Get number of columns

                # 1. Per-coefficient means
                # v0.5.0 CRITICAL 1: v0.4.2 used
                #   Get mean: d, d, 1, n_cols
                # which takes WORLD-COORDINATE ranges, and Praat reads an
                # equal-bounds range as "the whole extent". Verified on
                # 6.4.42: a 3x4 matrix with true row means 102.5/202.5/
                # 302.5 returned 202.5 (the grand mean) for every d. All
                # 13 mean features were therefore the same number, and
                # the "13/26-dimensional space" was really 2-dimensional.
                for d from 1 to base_dim
                    row# = Get all values in row: d
                    f'i'_'d' = mean(row#)
                endfor

                # 2. Motion / dispersion (With Safety Check)
                if track_motion_variance
                    if n_cols > 1
                        for d from 1 to base_dim
                            row# = Get all values in row: d
                            idx = base_dim + d
                            if motion_measure = 1
                                # v0.5.0 fix 6: mean absolute frame-to-frame
                                # difference. SD describes spread, not motion:
                                # a slow glide and a fast alternation between
                                # the same two colours share an SD.
                                acc = 0
                                for c from 2 to n_cols
                                    acc += abs(row#[c] - row#[c - 1])
                                endfor
                                f'i'_'idx' = acc / (n_cols - 1)
                            else
                                # Legacy measure, now honestly named:
                                # MFCC temporal dispersion.
                                f'i'_'idx' = stdev(row#)
                            endif
                        endfor
                    else
                        for d from 1 to base_dim
                            idx = base_dim + d
                            f'i'_'idx' = 0
                        endfor
                    endif
                endif
                removeObject: mfcc_id, mat_id
            else
                failed_features += 1
                for d from 1 to total_dim
                    f'i'_'d' = 0
                endfor
            endif
        else
            failed_features += 1
            for d from 1 to total_dim
                f'i'_'d' = 0
            endfor
        endif

        removeObject: analyze_obj
    endfor

    appendInfoLine: "  Feature extraction complete"
    if failed_features > 0
        appendInfoLine: "  ! ", failed_features, " variants could not be analysed; zeros were used for them."
    endif

    # ==============================================================================
    # 4b. FEATURE STANDARDIZATION  (v0.5.0 fix 7)
    # ==============================================================================
    # MFCC coefficients live on very different scales, and the motion
    # features are on a different scale again. Without z-scoring, a
    # couple of large dimensions dominate the Euclidean distance and
    # the remaining dimensions contribute almost nothing.
    if n_variants > 1
        for d from 1 to total_dim
            sum_d = 0
            for i from 1 to n_variants
                sum_d += f'i'_'d'
            endfor
            mu_d = sum_d / n_variants

            ss_d = 0
            for i from 1 to n_variants
                dev = f'i'_'d' - mu_d
                ss_d += dev * dev
            endfor
            sd_d = sqrt(ss_d / (n_variants - 1))

            # A constant dimension carries no information; leave it at 0.
            if sd_d < 1e-9
                sd_d = 1
            endif

            for i from 1 to n_variants
                f'i'_'d' = (f'i'_'d' - mu_d) / sd_d
            endfor
        endfor
    endif

    # Distance Matrix & Median
    appendInfoLine: "Calculating pairwise distances..."
    count = 0
    for i from 1 to n_variants
        for j from i to n_variants
            if i = j
                d'i'_'j' = 0
            else
                s = 0
                for d from 1 to total_dim
                    diff = f'i'_'d' - f'j'_'d'
                    s += diff * diff
                endfor
                dist = sqrt(s)
                d'i'_'j' = dist
                d'j'_'i' = dist
                count += 1
                dist_list_'count' = dist
            endif
        endfor
    endfor

    # v0.6.0: sort# instead of the quadratic bubble sort. The element taken
    # below is the same one, so the median and the audio do not change.
    if count > 0
        sorted_dist# = zero# (count)
        for i to count
            sorted_dist# [i] = dist_list_'i'
        endfor
        sorted_dist# = sort# (sorted_dist#)
    endif
    if count > 0
        mid_idx = round(count / 2)
        if mid_idx < 1
            mid_idx = 1
        endif
        global_median_dist = sorted_dist# [mid_idx]
    else
        global_median_dist = 1.0
    endif

    # v0.5.0 fix 9: an all-identical variant family (or a failed feature
    # extraction) gives a zero median, which then divides into rel_dist
    # and into the Expose-mode factor.
    degenerate_space = 0
    if global_median_dist < 1e-9
        degenerate_space = 1
        global_median_dist = 1e-9
    endif

    appendInfoLine: "  Median pairwise distance (raw): ", fixed$(global_median_dist, 4)
    if degenerate_space
        appendInfoLine: "  ! WARNING: variants are effectively identical in feature"
        appendInfoLine: "    space. The path and the overlap rhetoric are meaningless"
        appendInfoLine: "    for this input. Widen the transform ranges."
    endif

    # v0.5.0 fix 8: express every distance in units of the median
    # pairwise distance, so the budget means the same thing across
    # different inputs, dimension counts and transform ranges. After
    # this rescale the median distance is 1.0 by construction and
    # Target_budget reads as "about N typical transitions".
    for i from 1 to n_variants
        for j from 1 to n_variants
            d'i'_'j' = d'i'_'j' / global_median_dist
        endfor
    endfor

    appendInfoLine: "  Distances normalized: budget is in median-distance units"

    # ==============================================================================
    # 5. BUDGET-AS-SCHEDULE SELECTION
    # ==============================================================================
    appendInfoLine: ""
    appendInfoLine: "Selecting path through variant space..."
    appendInfoLine: "  Pacing: ", pacing_curve$
    appendInfoLine: "  Target budget: ", target_budget

    # v0.5.0 fix 4: the first state is chosen at cumulative distance 0,
    # so K steps contain K-1 transitions. v0.4.2 used progress = s / K,
    # which aimed the FIRST transition at 1/K of the budget (15.0 of 60
    # with K = 8) instead of 1/(K-1) (8.57). Now schedule[1] = 0 and
    # schedule[K] = target_budget exactly.
    if k_steps > 1
        for s from 1 to k_steps
            progress = (s - 1) / (k_steps - 1)
            if pacing_curve = 1
                # Linear
                sched_accum_'s' = target_budget * progress
            elsif pacing_curve = 2
                # Accelerate
                sched_accum_'s' = target_budget * (progress^2)
            elsif pacing_curve = 3
                # Decelerate
                sched_accum_'s' = target_budget * sqrt(progress)
            endif
        endfor
    else
        sched_accum_1 = 0
    endif

    curr = 1
    used'curr' = 1
    sel_idx_1 = 1
    sel_count = 1
    current_accum = 0

    for step from 2 to k_steps
        ideal_total = sched_accum_'step'
        needed_step = ideal_total - current_accum

        if needed_step < 0.1
            needed_step = 0.1
        endif

        best_cand = 0
        best_score = 1000000

        for cand from 1 to n_variants
            is_used = 0
            if variableExists("used"+string$(cand))
                is_used = used'cand'
            endif

            if is_used = 0
                dist = d'curr'_'cand'
                score = abs(dist - needed_step)
                if score < best_score
                    best_score = score
                    best_cand = cand
                endif
            endif
        endfor

        if best_cand = 0
            # nothing left to choose: leave the loop
            step = k_steps
        else

        sel_count += 1
        sel_idx_'sel_count' = best_cand
        used'best_cand' = 1

        actual_dist = d'curr'_'best_cand'
        sel_dist_'sel_count' = actual_dist
        current_accum += actual_dist
        curr = best_cand
        endif
    endfor

    appendInfoLine: "  Selected ", sel_count, " variants of ", k_steps, " requested"
    appendInfoLine: "  Conceptual budget: ", fixed$(current_accum, 2), " / ",
        ... fixed$(target_budget, 2), " median-distance units"
    if sel_count < k_steps
        appendInfoLine: "  ! Path ended early: no unused variant remained."
    endif

    # ==============================================================================
    # 6. ASSEMBLY (Stereo-Ready)
    # ==============================================================================
    appendInfoLine: ""
    appendInfoLine: "Assembling canon..."

    start_pos = 1
    if skip_first and sel_count > 1
        start_pos = 2
    endif

    # space: one stream of states; only the rendering uses it
    n_ch = n_channels_orig
    @resolveSpace: 1
    if spatial
        @spacePositions: 1, max (1, sel_count - 1)
        random_initializeSafelyAndUnpredictably ()
    endif

    id = sel_idx_'start_pos'
    if spatial
        @spatialCopy: v_id'id', spacePos## [1, start_pos]
    else
        selectObject: v_id'id'
        Copy: "Result"
    endif
    result_id = selected("Sound")
    prev_variant_dur = Get total duration

    # v0.5.0 fix 5: the budget the listener actually hears is not the
    # budget the path accumulated. With Skip_first the transition into
    # the first sounded variant is counted by the selector but never
    # rendered, so report both figures.
    audible_accum = 0

    # Track overlaps for visualization
    for i from start_pos+1 to sel_count
        next_idx = sel_idx_'i'
        selectObject: v_id'next_idx'
        next_dur = Get total duration

        step_dist = sel_dist_'i'
        audible_accum += step_dist

        # Distances are already in median units (median = 1.0), so
        # rel_dist is the step distance itself. Floor it so a degenerate
        # family cannot blow up the Expose-mode division.
        rel_dist = step_dist
        if rel_dist < 0.01
            rel_dist = 0.01
        endif

        # Rhetoric Logic
        if overlap_mode = 1
            # Hide: Big distance = long fade
            factor = rel_dist * 0.4 
            if factor > 0.9
                factor = 0.9
            endif
            if factor < 0.1
                factor = 0.1
            endif
        elsif overlap_mode = 2
            # Expose: Big distance = hard cut
            factor = 0.6 / rel_dist
            if factor > 0.9
                factor = 0.9
            endif
            if factor < 0.05
                factor = 0.05
            endif
        endif

        overlap_sec = next_dur * factor

        # === CRASH FIX: Protect against impossible overlap ===
        selectObject: result_id
        current_canon_dur = Get total duration

        # v0.5.0 fix 12: which sound bounds the overlap is a
        # compositional choice, not just a safety limit. Bounding by the
        # whole accumulated composite lets a long overlap reach back
        # across several earlier layers (the "accumulator" reading);
        # bounding by the previous variant keeps every transition a
        # strict two-sound crossfade.
        if overlap_span = 1
            span_dur = current_canon_dur
        else
            span_dur = prev_variant_dur
        endif

        # Cap overlap to 95% of the shortest involved sound segment
        limit_dur = min(span_dur, next_dur)

        if overlap_sec > limit_dur * 0.95
            overlap_sec = limit_dur * 0.95
        endif
        # ===================================================

        overlap_duration[i] = overlap_sec
        overlap_factor[i] = factor

        # v0.5.0 CRITICAL 2: `Concatenate with overlap` splices in OBJECT
        # LIST order, not selection order. Result is a Copy and therefore
        # sits at the BOTTOM of the list, while every variant was created
        # earlier and sits above it - so v0.4.2 produced next + Result on
        # every pass and rendered the whole path backwards. Copying the
        # next variant here places it below Result and restores the
        # intended order.
        selectObject: v_id'next_idx'
        if spatial
            @spatialCopy: v_id'next_idx', spacePos## [1, i]
        else
            Copy: "Next_Segment"
        endif
        next_copy = selected("Sound")

        selectObject: result_id
        plusObject: next_copy
        Concatenate with overlap: overlap_sec
        temp = selected("Sound")
        removeObject: result_id
        removeObject: next_copy
        result_id = temp
        prev_variant_dur = next_dur
    endfor

    appendInfoLine: "  Audible budget: ", fixed$(audible_accum, 2),
        ... " of ", fixed$(current_accum, 2), " conceptual units"
    if skip_first and sel_count > 1
        appendInfoLine: "    (Skip_first: the transition into the first sounded"
        appendInfoLine: "     variant is part of the path but not of the audio)"
    endif

    if spatial
        @protectLevel
        @spaceReport
        line$ = "  position of each state heard:"
        for i from start_pos to sel_count
            line$ = line$ + " " + fixed$ (spacePos## [1, i], 2)
        endfor
        appendInfoLine: line$
    endif

    selectObject: result_id
    # v0.4.2: output filename now includes preset.
    compositeName$ = user_name$ + "_canon_" + presetName$
    Rename: compositeName$
    final_name$ = selected$("Sound")

    # Get final duration
    final_duration = Get total duration

    # ==============================================================================
    # 7. VISUALIZATION
    # ==============================================================================

    ###############################################################################
    # VISUALIZATION  (8 x 8 canvas, suite styling)
    # Title bar (suite light) + metadata subtitle
    # Panel A: Original waveform              (left half, headline)
    # Panel B: Canon waveform                 (right half, headline)
    # Panel C: Dissimilarity trajectory       (left half, signature)
    # Panel D: Variant transform scatter      (right half, signature)
    # Panel E: Overlap analysis bars          (full width)
    # Panel F: Light-grey 3-line summary      (suite standard)
    ###############################################################################

    if draw_visualization
        Erase all
        Select outer viewport: 0, 8, 0, 6.40
        Black
        Plain line

        # ----------------------------------------------------------
        # TITLE BAR
        # ----------------------------------------------------------
        # v0.5.1: Praat reads "_" in drawn text as a subscript marker, so
        # "a_vox" printed as "a(sub v)ox" and the composite object name
        # "a_vox_canon_Custom" lost both underscores. Escape for display
        # only; the objects themselves are untouched.
        vizUserName$ = replace$(user_name$, "_", "\_ ", 0)
        vizCompositeName$ = replace$(compositeName$, "_", "\_ ", 0)

        Select outer viewport: 0, 8, 0, 0.52
        Select inner viewport: 0.60, 7.70, 0.02, 0.50
        Axes: 0, 1, 0, 1
        Font size: 12
        Colour: "Black"
        Text: 0.5, "centre", 0.68, "half", "##GESTURAL ACCUMULATOR##"
        Font size: 7
        Colour: "{0.35, 0.35, 0.50}"
        Text: 0.5, "centre", 0.22, "half",
            ... vizUserName$
            ... + "  |  " + presetName$
            ... + "  |  " + string$(n_variants) + " variants -> " + string$(sel_count) + " sel"
            ... + "  |  Pacing: " + pacing_curve$
            ... + "  |  Overlap: " + overlap_mode$ + " / " + overlap_span$

        # ----------------------------------------------------------
        # PANEL A (left): ORIGINAL WAVEFORM
        # ----------------------------------------------------------
        Select outer viewport: 0, 4, 0.62, 2.10
        Select inner viewport: 0.60, 3.85, 0.77, 2.05

        selectObject: user_original_id
        Colour: "{0.55, 0.55, 0.60}"
        Draw: 0, 0, 0, 0, "no", "Curve"
        Colour: "Black"
        Line width: 1
        Draw inner box
        Font size: 7
        Text top: "no", "Original waveform  (" + fixed$(original_duration, 2) + " s)"
        Font size: 7
        Text left: "yes", "Amp"

        # ----------------------------------------------------------
        # PANEL B (right): CANON WAVEFORM
        # ----------------------------------------------------------
        Select outer viewport: 4, 8, 0.62, 2.10
        Select inner viewport: 4.45, 7.70, 0.77, 2.05

        selectObject: result_id
        Colour: "{0.20, 0.50, 0.80}"
        Draw: 0, 0, 0, 0, "no", "Curve"
        Colour: "Black"
        Line width: 1
        Draw inner box
        Font size: 7
        Text top: "no", "Canon result  (" + fixed$(final_duration, 2) + " s,  " + fixed$(final_duration / original_duration, 1) + "x)"
        Font size: 7
        Text left: "yes", "Amp"

        # ----------------------------------------------------------
        # PANEL C (left): DISSIMILARITY TRAJECTORY
        # ----------------------------------------------------------
        Select outer viewport: 0, 4, 2.20, 4.25
        Select inner viewport: 0.60, 3.85, 2.35, 3.95

        # Scale axis to the larger of (current_accum, max scheduled value)
        max_accum = current_accum
        for s from 1 to k_steps
            if sched_accum_'s' > max_accum
                max_accum = sched_accum_'s'
            endif
        endfor
        max_accum = max_accum * 1.1
        if max_accum < 0.01
            max_accum = 0.01
        endif

        Axes: 0, sel_count, 0, max_accum
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, sel_count, 0, max_accum

        # Target schedule (dotted grey)
        Colour: "{0.65, 0.65, 0.70}"
        Dotted line
        prev_sched = 0
        for s from 1 to k_steps
            if s <= sel_count
                Draw line: s - 1, prev_sched, s, sched_accum_'s'
                prev_sched = sched_accum_'s'
            endif
        endfor
        Solid line

        # Actual trajectory (red)
        Colour: "{0.90, 0.30, 0.30}"
        Line width: 2
        accum = 0
        Draw line: 0, 0, 1, 0
        for s from 2 to sel_count
            prev_accum = accum
            accum = accum + sel_dist_'s'
            Draw line: s - 1, prev_accum, s, accum
        endfor
        Line width: 1

        # Dots at each step
        accum = 0
        for s from 1 to sel_count
            if s > 1
                accum = accum + sel_dist_'s'
            endif
            Paint circle (mm): "{0.20, 0.50, 0.80}", s, accum, 1.0
        endfor

        Colour: "Black"
        Line width: 1
        Draw inner box
        Font size: 7
        Text top: "no", "Dissimilarity trajectory  (grey dotted = target schedule)"
        Font size: 7
        Text left: "yes", "Cumulative (median units)"
        Text bottom: "yes", "Step"

        # ----------------------------------------------------------
        # PANEL D (right): VARIANT TRANSFORM SCATTER
        # ----------------------------------------------------------
        Select outer viewport: 4, 8, 2.20, 4.25
        Select inner viewport: 4.45, 7.70, 2.35, 3.95

        # v0.6.0: a range of 0 gave an empty axis
        viz_f = max (formant_shift_range, 0.01)
        if engine = 2
            viz_f = 2 ^ (pitch_range_st / 12) - 1
        endif
        Axes: -pitch_range_st, pitch_range_st, 1.0 - viz_f, 1.0 + viz_f
        Paint rectangle: "{0.97, 0.97, 0.97}",
            ... -pitch_range_st, pitch_range_st, 1.0 - viz_f, 1.0 + viz_f

        # Reference cross (faint)
        Colour: "{0.80, 0.80, 0.80}"
        Dotted line
        Draw line: -pitch_range_st, 1.0, pitch_range_st, 1.0
        Draw line: 0, 1.0 - viz_f, 0, 1.0 + viz_f
        Solid line

        # All variants in grey
        for i to n_variants
            Paint circle (mm): "{0.80, 0.80, 0.80}",
                ... variant_pitch_shift[i], variant_formant_shift[i], 0.6
        endfor

        # Selected path connections (dotted, light)
        for s from 2 to sel_count
            prev_s = s - 1
            prev_idx = sel_idx_'prev_s'
            idx = sel_idx_'s'
            Colour: "{0.55, 0.55, 0.60}"
            Dotted line
            Draw line: variant_pitch_shift[prev_idx], variant_formant_shift[prev_idx],
                ... variant_pitch_shift[idx], variant_formant_shift[idx]
            Solid line
        endfor

        # Selected path dots (colored by sequence position)
        for s from 1 to sel_count
            idx = sel_idx_'s'
            hue = (s - 1) / max(sel_count - 1, 1)
            red = 0.20 + hue * 0.70
            green = 0.50
            blue = 0.90 - hue * 0.70
            dotColor$ = "{" + fixed$(red, 2) + ", " + fixed$(green, 2) + ", " + fixed$(blue, 2) + "}"
            Paint circle (mm): dotColor$,
                ... variant_pitch_shift[idx], variant_formant_shift[idx], 1.4
        endfor

        Colour: "Black"
        Line width: 1
        Draw inner box
        Font size: 7
        Text top: "no", "Variant space  (grey = all, blue->red = selected path)"
        Font size: 7
        Text left: "yes", if engine = 2 then "Spectral scale" else "Formant" fi
        Text bottom: "yes", "Pitch shift (st)"

        # ----------------------------------------------------------
        # PANEL E: OVERLAP ANALYSIS  (full width)
        # ----------------------------------------------------------
        Select outer viewport: 0, 8, 4.35, 5.60
        Select inner viewport: 0.60, 7.70, 4.50, 5.30

        # v0.4.2 fix: gate on sel_count > start_pos (not sel_count > 1).
        # v0.4.1 had `if sel_count > 1` which entered the block when
        # skip_first=1 and sel_count=2 (start_pos=2), but the inner
        # loop `for i from start_pos+1 to sel_count` was a no-op and
        # max_overlap stayed at 0, producing Axes: 1, 2, 0, 0.
        if sel_count > start_pos
            max_overlap = 0
            for i from start_pos + 1 to sel_count
                if overlap_duration[i] > max_overlap
                    max_overlap = overlap_duration[i]
                endif
            endfor
            if max_overlap < 0.001
                max_overlap = 0.001
            endif

            # v0.5.1: bars span i - 0.4 to i + 0.4 for i in
            # start_pos+1 .. sel_count, so the last bar reached
            # sel_count + 0.4 while the axis stopped at sel_count and
            # Praat does not clip -- the final bar was drawn straight
            # through the panel's right frame. Half a step of margin on
            # each side frames every bar.
            Axes: start_pos + 0.5, sel_count + 0.5, 0, max_overlap * 1.1
            Paint rectangle: "{0.97, 0.97, 0.97}",
                ... start_pos + 0.5, sel_count + 0.5, 0, max_overlap * 1.1

            for i from start_pos + 1 to sel_count
                norm = overlap_duration[i] / max(max_overlap, 0.001)
                if overlap_mode = 1
                    # Hide: long = smooth (blue)
                    barColor$ = "{" + fixed$(0.30 * (1 - norm), 2) + ", "
                        ... + fixed$(0.50, 2) + ", "
                        ... + fixed$(0.90 - 0.30 * (1 - norm), 2) + "}"
                else
                    # Expose: short = harsh (red)
                    barColor$ = "{" + fixed$(0.90 - 0.60 * norm, 2) + ", "
                        ... + fixed$(0.30 + 0.30 * norm, 2) + ", "
                        ... + fixed$(0.30 * norm, 2) + "}"
                endif
                Paint rectangle: barColor$, i - 0.4, i + 0.4, 0, overlap_duration[i]
            endfor

            Colour: "Black"
            Line width: 1
            Draw inner box
            Font size: 7
            Text top: "no", "Transition overlaps  (color encodes overlap magnitude per " + overlap_mode$ + ")"
            Font size: 7
            Text left: "yes", "Overlap (s)"
            Text bottom: "yes", "Transition \# "
        else
            # Not enough transitions to plot
            Axes: 0, 1, 0, 1
            Paint rectangle: "{0.97, 0.97, 0.97}", 0, 1, 0, 1
            Font size: 7
            Colour: "{0.55, 0.55, 0.60}"
            Text: 0.5, "centre", 0.5, "half",
                ... "(no transitions to display: sel_count=" + string$(sel_count)
                ... + ", start_pos=" + string$(start_pos) + ")"
            Colour: "Black"
            Line width: 1
            Draw inner box
            Font size: 7
            Text top: "no", "Transition overlaps"
        endif

        # ----------------------------------------------------------
        # PANEL F: SUMMARY BAR  (suite standard light grey)
        # ----------------------------------------------------------
        # v0.4.2 fix: explicit Axes: 0, 1, 0, 1 BEFORE any Text().
        # v0.4.1 inherited Axes from the panel above and placed text
        # at unpredictable outer y positions.
        Select outer viewport: 0, 8, 5.70, 6.40
        Select inner viewport: 0.60, 7.70, 5.75, 6.35
        Axes: 0, 1, 0, 1
        Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1

        Font size: 6
        Colour: "{0.25, 0.25, 0.35}"

        if track_motion_variance
            motionLabel$ = motion_measure$
        else
            motionLabel$ = "Off"
        endif

        if anchor_is_source
            anchorLabel$ = "source"
        else
            anchorLabel$ = "random"
        endif

        Text: 0.02, "left", 0.82, "half",
            ... "##" + presetName$ + "##"
            ... + "  " + vizUserName$
            ... + "  |  Variants: " + string$(n_variants) + " -> Selected: " + string$(sel_count)
            ... + "  |  Budget concept/audible/target: " + fixed$(current_accum, 2)
            ... + " / " + fixed$(audible_accum, 2) + " / " + fixed$(target_budget, 2)
            ... + " median units"

        Text: 0.02, "left", 0.50, "half",
            ... "Pacing: " + pacing_curve$
            ... + "  |  Overlap: " + overlap_mode$ + " / " + overlap_span$
            ... + "  |  Motion: " + motionLabel$
            ... + "  |  Pitch: +/-" + fixed$(pitch_range_st, 1) + " st"
            ... + if engine = 2 then "  |  Engine: varispeed" else "  |  Formant: +/-" + fixed$(formant_shift_range, 2) fi

        Text: 0.02, "left", 0.18, "half",
            ... "Obj: " + vizCompositeName$
            ... + "  |  Dur: " + fixed$(final_duration, 2) + " s ("
            ... + fixed$(final_duration / original_duration, 2) + "x)"
            ... + "  |  Med dist: " + fixed$(global_median_dist, 3)
            ... + "  |  Seed: " + string$(random_seed)
            ... + "  |  Anchor: " + anchorLabel$
            ... + "  |  Skip1st: " + string$(skip_first)

        Colour: "Black"
        Draw rectangle: 0, 1, 0, 1

        # Restore the full page as the last drawing action, so Save as PNG /
        # Copy to clipboard capture the whole figure rather than cropping to
        # the summary strip.
        Select outer viewport: 0, 8, 0, 6.40
        Font size: 10
        Colour: "Black"
        Line width: 1
    endif

    # ==============================================================================
    # 8. CLEANUP AND FINALIZE
    # ==============================================================================

    # Cleanup
    for i from 1 to n_variants
        removeObject: v_id'i'
    endfor
    removeObject: work_id

    appendInfoLine: ""
    appendInfoLine: "=== Done ==="
    appendInfoLine: "Created: ", final_name$
    appendInfoLine: "Duration: ", fixed$(final_duration, 2), " s (original: ", fixed$(original_duration, 2), " s)"
    appendInfoLine: "Expansion factor: ", fixed$(final_duration / original_duration, 2), "x"
endproc

# ==============================================================================
# RECURSIVE MODES
# ==============================================================================
#
# Nodes (genealogy), index = unique node ID, node 1 = root:
#   nPar#  parent   nGen#  generation   nLin#  lineage   nSnd#  Sound object
#   nDur#  actual duration   nF0#  measured median F0 (0 = none)
#   nLp# nLf# nLd#   local change: semitones, formant ratio, duration factor
#   nCp# nCf# nCd#   cumulative change along the path of descent
#   nLoc# nRoot# nCum#   local, root and cumulative distance
#   nVal#  1 = features are valid (a node is never made without them)
#   nSlot# step in which it was made
#   nSnd# is valid during the run; afterwards only if the nodes are kept
#   nRaw## raw features   nZ## the same in the frozen, calibrated space
# Events (timeline):
#   eVoi# eNode# eSlot# eOn# eDur# eGain#
#   ePan# eLeft# eRight#   position (-1 left, 1 right) and the gains it gives
#   eKind#  1 root, 2 new node, 3 return, 4 literal repeat, 5 held (the current
#           sound is kept on purpose), 6 kept (no child could be measured)
#
# Fixed settings of the measurement
#   reference family  +-2 st, +-15 % formant, +-15 % duration for every preset,
#                     so 1 unit means the same whatever the mutation ranges are
#   analysis floor    steady noise 40 dB below the level of the source, added
#                     to a copy for the analysis only. Without it the MFCCs
#                     react to inaudibly weak differences in empty frequency
#                     regions: a resynthesis without any change measured up to
#                     2.8 units on a synthetic tone, with the floor 0.4.
#   band              To MFCC takes its highest frequency in mel: 8000 mel is
#                     above any audio band, so the features cover everything up
#                     to half the sampling frequency, not only up to 8 kHz.
#   voicing           a pitch counts as measured if at least 10 % of the frames
#                     are voiced; for every channel, node and candidate

procedure recursiveEngine
    @startClock
    @checkRecursive
    root_id = selected ("Sound")
    source_id = root_id
    source_name$ = selected$ ("Sound")
    n_ch = Get number of channels
    fs = Get sampling frequency
    source_dur = Get total duration
    @resolveSpace: n_voices
    if source_dur < 0.1
        exitScript: "The recursive modes need a Sound of at least 0.1 s."
    endif
    .peak = Get absolute extremum: 0, 0, "None"
    if .peak = undefined
        exitScript: "The Sound contains undefined samples."
    elsif .peak < 1e-7
        exitScript: "The selected Sound is silent."
    endif
    @setQuality
    .work = (n_variants_cal + k_steps * n_voices * candidates) * source_dur * n_ch
    if .work > 40000
        exitScript: "This would render about ", round (.work / 60), " minutes of candidates. Use a shorter Sound, or fewer steps, voices or candidates."
    endif

    modeName$# = { "Source-based", "Recursive lineage", "Branching lineages", "Ancestral memory" }
    inheritName$# = { "Direct audio", "Parametric" }
    trajName$# = { "Free exploration", "Gradual departure", "Departure and return", "Oscillation", "Stable identity" }
    orgName$# = { "Sequential", "Synchronous", "Staggered canon", "Independent polyphony", "Convergence", "Divergence" }
    paceName$# = { "Linear", "Accelerate", "Decelerate" }
    policyName$# = { "Selective", "Alternating", "Coordinated", "All parameters" }
    memName$# = { "New descendant", "Similar region", "Return", "Literal repeat", "Mixed" }
    kindName$# = { "root", "new", "return", "repeat", "held", "kept" }
    engineName$# = { "Praat PSOLA - Original", "Sinc Resampling - Varispeed" }
    directionName$# = { "both ways", "downward only", "upward only", "contrasting voices" }
    priorityName$# = { "Balanced", "Identity first", "Budget first" }
    paramName$# = { "pitch", "formant", "duration" }

    writeInfoLine: "=== Gestural Accumulator v0.6.4: ", presetName$, " ==="
    appendInfoLine: "Source: ", source_name$, " (", fixed$ (source_dur, 3), " s, ", fs, " Hz, ", n_ch, " ch)"
    appendInfoLine: "Development: ", modeName$# [devMode], " | ", inheritName$# [inherit], " inheritance | ", trajName$# [trajectory]
    appendInfoLine: "Engine: ", engineName$# [engine], if engine = 2 then " | direction: " + directionName$# [varispeed_direction] else "" fi
    appendInfoLine: "Priority when budget and root trajectory disagree: ", priorityName$# [priority]
    appendInfoLine: "Search: ", qualityName$# [processing_quality], " | ", n_variants_cal, " reference variants, up to ", candidates, " candidates per step"
    appendInfoLine: "Timeline: ", orgName$# [organization], " | ", n_voices, " voice(s) | ", k_steps, " generations"

    random_initializeWithSeedUnsafelyButPredictably (random_seed)
    calibrating = 1
    @clock: 4
    @newRoot
    @calibrate
    calibrating = 0
    @clock: 7
    @develop
    @clock: 1
    @buildEvents
    @schedule
    @placeEvents
    random_initializeSafelyAndUnpredictably ()
    @measureEvents
    @clock: 9
    if organization = 1
        @renderSequential
    else
        @renderPolyphonic
    endif
    @protectLevel
    @clock: 1
    selectObject: result_id
    Rename: source_name$ + "_canon_" + presetName$
    final_name$ = selected$ ("Sound")
    final_duration = Get total duration
    @report
    if draw_visualization
        @clock: 10
        @drawRecursive
        @clock: 1
    endif
    if keep_tables
        @makeTables
    endif
    if keep_tables < 2
        for .i from 2 to nn
            removeObject: nSnd# [.i]
        endfor
    endif
    @removeFloor
    @emptyPitchCache
    if report_timing
        @reportClock
    endif
endproc

# ------------------------------------------------------------------------------
# Speed: what the quality levels change, clock, caches
# ------------------------------------------------------------------------------

# Fast Exploration and Balanced
#   - fewer reference variants and candidates than Full Search.
#   - varispeed: @searchSpeed instead of the general search. The reference
#     variants, which are never heard, are resampled with precision 20.
#   - PSOLA: the search ends early when a candidate is good enough.
# Every sound that can be heard is made with precision 50, from the full parent
# or root, and is measured as it is.
# Tried and not used, because the chosen candidates changed too often or no time
# was won: analysis at 22050 Hz, and candidates of lower quality in two stages.
# Full Search: the search of v0.6.3.
procedure setQuality
    qualityName$# = { "Fast Exploration", "Balanced", "Full Search" }
    quick = processing_quality < 3 and engine = 2
    if processing_quality < 3
        n_variants_cal = min (n_variants_cal, if processing_quality = 1 then 12 else 20 fi)
        candidates = min (candidates, if processing_quality = 1 then 3 else 4 fi)
    endif
    # the median F0 and the Pitch of the last sounds that PSOLA started from
    pcMax = 6 * n_ch
    pcSnd# = zero# (pcMax)
    pcCh# = zero# (pcMax)
    pcPit# = zero# (pcMax)
    pcF0# = zero# (pcMax)
    pcShare# = zero# (pcMax)
    pcNext = 1
endproc

# One stopwatch for the whole run. @clock: k books the time since the last call
# on the activity that ends now and starts activity k, so nothing is nested and
# the parts add up to the total.
#   1 other   2-4 calibration: transform, features, rest
#   5-7 development: candidates, features, search   8 chosen children
#   9 mix   10 figure
procedure startClock
    clockSum# = zero# (10)
    clockNow = 1
    drafts = 0
    renders = 0
    analyses = 0
    cacheHits = 0
    pitchHits = 0
    .t = stopwatch
endproc

procedure clock: .k
    .t = stopwatch
    clockSum# [clockNow] = clockSum# [clockNow] + .t
    clockNow = .k
endproc

procedure reportClock
    @clock: 1
    appendInfoLine: ""
    appendInfoLine: "TIME (s): total ", fixed$ (sum (clockSum#), 2)
    appendInfoLine: "  calibration ", fixed$ (clockSum# [2] + clockSum# [3] + clockSum# [4], 2), " (transform ", fixed$ (clockSum# [2], 2), ", features ", fixed$ (clockSum# [3], 2), ")"
    appendInfoLine: "  development: candidates ", fixed$ (clockSum# [5], 2), ", features ", fixed$ (clockSum# [6], 2), ", evaluation and search ", fixed$ (clockSum# [7], 2)
    appendInfoLine: "  mix ", fixed$ (clockSum# [9], 2), ", figure ", fixed$ (clockSum# [10], 2), ", other ", fixed$ (clockSum# [1], 2)
    appendInfoLine: "  ", renders, " transformations", if quick then " (" + string$ (drafts) + " of them reference variants at precision 20)" else "" fi, ", ", analyses, " feature analyses (", if n_ch > 1 then string$ (n_ch) + " channels each, " else "" fi, "13 MFCCs)"
    if quick
        appendInfoLine: "  ", cacheHits, " candidates taken from the cache"
    elsif engine = 1
        appendInfoLine: "  ", pitchHits, " pitch analyses taken from the cache"
    endif
endproc

# Pitch of one channel, kept for the next transformations of the same sound.
# (Change gender makes the same analysis itself; with a ready Pitch its output
# is identical.) At most pcMax objects are kept.
procedure cachedPitch: .snd, .c
    .r = 0
    for .i to pcMax
        if pcSnd# [.i] = .snd and pcCh# [.i] = .c
            .r = .i
        endif
    endfor
    if .r > 0
        pitchHits += 1
    else
        selectObject: .snd
        .one = Extract one channel: .c
        @medianF0: .one, 1
        removeObject: .one
        .r = pcNext
        if pcPit# [.r] > 0
            removeObject: pcPit# [.r]
        endif
        pcSnd# [.r] = .snd
        pcCh# [.r] = .c
        pcPit# [.r] = medianF0.p
        pcF0# [.r] = medianF0.f
        pcShare# [.r] = medianF0.share
        pcNext = pcNext mod pcMax + 1
    endif
    .f = pcF0# [.r]
    .share = pcShare# [.r]
    .p = pcPit# [.r]
endproc

procedure removeFloor
    removeObject: floorNoise
    for .c to n_ch
        if chFloor# [.c] > 0
            removeObject: chFloor# [.c]
        endif
    endfor
endproc

procedure emptyPitchCache
    for .i to pcMax
        if pcPit# [.i] > 0
            removeObject: pcPit# [.i]
        endif
    endfor
    pcPit# = zero# (pcMax)
endproc

# Leave the run before any node exists, without leftovers.
procedure stopRun: .t$
    @removeFloor
    @emptyPitchCache
    random_initializeSafelyAndUnpredictably ()
    selectObject: source_id
    exitScript: .t$
endproc

procedure addWarning: .t$
    warn$ = warn$ + "  ! " + .t$ + newline$
    warnCount += 1
endproc

procedure limit: .v, .lo, .hi, .name$
    .r = .v
    if .v < .lo
        .r = .lo
    elsif .v > .hi
        .r = .hi
    endif
    if .r <> .v
        @addWarning: .name$ + " " + string$ (.v) + " changed to " + string$ (.r)
    endif
endproc

procedure checkRecursive
    warn$ = ""
    warnCount = 0
    @limit: k_steps, 1, 32, "Steps"
    k_steps = limit.r
    @limit: n_voices, 1, 4, "Voices"
    n_voices = limit.r
    @limit: candidates, 1, 16, "Candidates"
    candidates = limit.r
    @limit: n_variants, 12, 40, "N_variants (calibration family)"
    n_variants_cal = limit.r
    @limit: pitch_range_st, 0, 12, "Pitch_range_st"
    pitch_range_st = limit.r
    @limit: time_stretch, 0, 0.7, "Time_stretch"
    time_stretch = limit.r
    @limit: formant_shift_range, 0, 0.45, "Formant_shift_range"
    formant_shift_range = limit.r
    @limit: mutation_independence, 0, 1, "Mutation_independence"
    mutation_independence = limit.r
    @limit: identity_preservation, 0, 1, "Identity_preservation"
    identity_preservation = limit.r
    @limit: memory_strength, 0, 1, "Memory_strength"
    memory_strength = limit.r
    @limit: rate_spread, 0, 1, "Rate_spread"
    rate_spread = limit.r
    @limit: temporal_coupling, 0, 1, "Temporal_coupling"
    temporal_coupling = limit.r
    @limit: temporal_displacement, 0, 20, "Temporal_displacement"
    temporal_displacement = limit.r
    @limit: event_spacing, 0.05, 20, "Event_spacing"
    event_spacing = limit.r
    @limit: voice_spread, 0, 1, "Voice_spread"
    voice_spread = limit.r
    @limit: pitch_floor, 40, 300, "Pitch_floor"
    pitch_floor = limit.r
    @limit: pitch_ceiling, 2 * pitch_floor, 2000, "Pitch_ceiling"
    pitch_ceiling = limit.r
    if engine = 2
        # one parameter; the ranges of the others have no meaning here
        if pitch_range_st = 0
            exitScript: "The varispeed engine changes only the speed, so Pitch_range_st must be above 0."
        endif
        if time_stretch = 0
            @addWarning: "This setting asks for constant durations, but with varispeed every change of pitch changes the duration"
        endif
        time_stretch = 0
        formant_shift_range = 0
    endif
    if pitch_range_st = 0 and time_stretch = 0 and formant_shift_range = 0
        exitScript: "At least one of the three mutation ranges must be above 0."
    endif
    if organization = 1 and n_voices > 1
        @addWarning: "Sequential order: the lineages are played in one stream, generation by generation"
    endif
endproc

# ------------------------------------------------------------------------------
# Sound: one transformation, relative to the sound that is given
# ------------------------------------------------------------------------------

# Varispeed: play the Sound .st semitones faster or slower, all channels at once.
# The sampling frequency is reinterpreted, then the Sound is resampled to the
# common rate. 0 st gives an exact copy. (The same two commands as the MC-style
# varispeed of 8-channel_speed_deviations.praat.)
procedure varispeed: .snd, .st, .precision
    selectObject: .snd
    .id = Copy: "node"
    if abs (.st) >= 1e-9
        .rate = Get sampling frequency
        Override sampling frequency: .rate * 2 ^ (.st / 12)
        .new = Resample: .rate, .precision
        removeObject: .id
        .id = .new
        selectObject: .id
        # the domain ends exactly at the last sample
        Override sampling frequency: .rate
    endif
endproc

# Median F0 over the voiced frames, measured with the settings that Change
# gender uses itself. 0 = not measurable (fewer than 10 % voiced frames).
procedure medianF0: .snd, .keep
    selectObject: .snd
    .p = noprogress To Pitch: 0.8 / pitch_floor, pitch_floor, pitch_ceiling
    .n = Get number of frames
    .v = Count voiced frames
    .f = 0
    if .v > 0
        .f = Get quantile: 0, 0, 0.5, "Hertz"
        if .f = undefined
            .f = 0
        endif
    endif
    .share = .v / max (1, .n)
    if .share < 0.1
        .f = 0
    endif
    if .keep = 0
        removeObject: .p
    endif
endproc

# .st semitones and ratios .fo, .du relative to .snd itself. Every channel is
# moved from its own median, so intervals between channels are kept. A channel
# without a reliable pitch is not transposed. The level is not normalized.
#
# With the varispeed engine only .st counts; see @varispeed.
procedure transform: .snd, .st, .fo, .du
    @clock: if calibrating then 2 else 5 fi
    if quick and calibrating
        @varispeed: .snd, .st, 20
        .id = varispeed.id
        drafts += 1
    elsif engine = 2
        @varispeed: .snd, .st, 50
        .id = varispeed.id
    elsif abs (.st) < 1e-9 and abs (.fo - 1) < 1e-9 and abs (.du - 1) < 1e-9
        selectObject: .snd
        .id = Copy: "node"
    else
        selectObject: .snd
        .nc = Get number of channels
        if .nc > 1
            # Resynthesis of unvoiced sound uses random numbers. All channels
            # get the same ones, so that they stay aligned with each other.
            .draw = randomInteger (1, 1000000000)
        endif
        for .c to .nc
            if .nc > 1
                random_initializeWithSeedUnsafelyButPredictably (.draw)
            endif
            selectObject: .snd
            .one = Extract one channel: .c
            @cachedPitch: .snd, .c
            .pit = cachedPitch.p
            .pf = cachedPitch.f
            .target = 0
            if abs (.st) >= 1e-9
                .target = .pf * 2 ^ (.st / 12)
            endif
            selectObject: .one, .pit
            transOut# [.c] = nowarn noprogress Change gender: .fo, .target, 1, .du
            # the formant shift can leave 44099.99999 Hz, which cannot be joined
            Override sampling frequency: fs
            removeObject: .one
        endfor
        .id = transOut# [1]
        if .nc > 1
            random_initializeWithSeedUnsafelyButPredictably (.draw + 1)
            selectObject: transOut# [1]
            for .c from 2 to .nc
                plusObject: transOut# [.c]
            endfor
            .id = Combine to stereo
            for .c to .nc
                removeObject: transOut# [.c]
            endfor
        endif
    endif
    renders += 1
    @clock: if calibrating then 4 else 7 fi
endproc

# ------------------------------------------------------------------------------
# Features: the MFCC space of the legacy mode, but failures are flagged
# ------------------------------------------------------------------------------

procedure channelFeatures: .snd, .c, .floor
    .v# = zero# (n_dim)
    .ok = 1
    selectObject: .snd
    .m = Extract one channel: .c
    .d = Get total duration
    .pk = Get absolute extremum: 0, 0, "None"
    if .pk = undefined or .d <= 0.03
        .ok = 0
    elsif .pk < 1e-7
        .ok = 0
    endif
    if .ok
        Formula: "self + object [" + string$ (.floor) + ", col]"
        nocheck nowarn noprogress To MFCC: 13, 0.015, 0.005, 100, 100, 8000
        if numberOfSelected ("MFCC") = 1
            .mf = selected ("MFCC")
            .mt = To Matrix
            .nt = Get number of columns
            if .nt < 2
                .ok = 0
            else
                for .k to 13
                    .row# = Get all values in row: .k
                    .v# [.k] = mean (.row#)
                    if track_motion_variance and motion_measure = 2
                        .v# [13 + .k] = stdev (.row#)
                    endif
                endfor
                if track_motion_variance and motion_measure = 1
                    .df = Copy: "difference"
                    Formula: "if col = 1 then 0 else abs (object [" + string$ (.mt) + ", row, col] - object [" + string$ (.mt) + ", row, col - 1]) fi"
                    for .k to 13
                        .row# = Get all values in row: .k
                        .v# [13 + .k] = sum (.row#) / (.nt - 1)
                    endfor
                    removeObject: .df
                endif
            endif
            removeObject: .mf, .mt
        else
            .ok = 0
        endif
    endif
    removeObject: .m
    if .ok
        if sum (.v#) = undefined
            .ok = 0
        endif
    endif
endproc

# Every channel is analysed by itself and the results are averaged, weighted by
# the energy of the channels in the source. Nothing is mixed to mono, so
# channels of opposite polarity cannot cancel each other.
procedure featuresOf: .snd
    .v# = zero# (n_dim)
    .ok = 1
    @clock: if calibrating then 3 else 6 fi
    analyses += 1
    for .ch to n_ch
        if chWeight# [.ch] > 0
            @channelFeatures: .snd, .ch, chFloor# [.ch]
            if channelFeatures.ok
                .v# = .v# + channelFeatures.v# * chWeight# [.ch]
            else
                .ok = 0
            endif
        endif
    endfor
    @clock: if calibrating then 4 else 7 fi
endproc

procedure project: .raw#
    .z# = zero# (n_dim)
    for .k to n_dim
        .z# [.k] = (.raw# [.k] - calMean# [.k]) * calScale# [.k]
    endfor
endproc

procedure distance: .a#, .b#
    .s = 0
    for .k to n_dim
        .s += (.a# [.k] - .b# [.k]) ^ 2
    endfor
    .d = sqrt (.s) / calMedian
endproc

procedure nodeDistance: .i, .j
    .s = 0
    for .k to n_dim
        .s += (nZ## [.i, .k] - nZ## [.j, .k]) ^ 2
    endfor
    .d = sqrt (.s) / calMedian
endproc

# ------------------------------------------------------------------------------
# Root, calibration
# ------------------------------------------------------------------------------

procedure newRoot
    n_dim = if track_motion_variance then 26 else 13 fi
    transOut# = zero# (max (1, n_ch))
    maxN = 1 + k_steps * n_voices
    nPar# = zero# (maxN)
    nGen# = zero# (maxN)
    nLin# = zero# (maxN)
    nSlot# = zero# (maxN)
    nSnd# = zero# (maxN)
    nDur# = zero# (maxN)
    nF0# = zero# (maxN)
    nLp# = zero# (maxN)
    nLf# = zero# (maxN) + 1
    nLd# = zero# (maxN) + 1
    nCp# = zero# (maxN)
    nCf# = zero# (maxN) + 1
    nCd# = zero# (maxN) + 1
    nLoc# = zero# (maxN)
    nRoot# = zero# (maxN)
    nCum# = zero# (maxN)
    nVal# = zero# (maxN)
    nWant# = zero# (maxN)
    nAim# = zero# (maxN)
    nRaw## = zero## (maxN, n_dim)
    nZ## = zero## (maxN, n_dim)
    nSt# = zero# (maxN)
    nn = 1
    nLin# [1] = 1
    nSnd# [1] = root_id
    selectObject: root_id
    .nx = Get number of samples
    nDur# [1] = .nx / fs
    # energy and level of the channels, frozen for the run
    chRms# = zero# (n_ch)
    chWeight# = zero# (n_ch)
    for .c to n_ch
        selectObject: root_id
        .one = Extract one channel: .c
        .q = Get root-mean-square: 0, 0
        chRms# [.c] = if .q = undefined then 0 else .q fi
        removeObject: .one
    endfor
    .loud = max (0, chRms# [1])
    for .c to n_ch
        .loud = max (.loud, chRms# [.c])
    endfor
    for .c to n_ch
        # channels more than 50 dB below the loudest are not analysed
        if chRms# [.c] > .loud * 0.00316
            chWeight# [.c] = chRms# [.c] ^ 2
        endif
    endfor
    chWeight# = chWeight# / sum (chWeight#)
    floorNoise = Create Sound from formula: "floor", 1, 0, 3.2 * source_dur + 0.1, fs, "randomGauss (0, 1)"
    # the floor of each analysed channel, at its own level
    chFloor# = zero# (n_ch)
    for .c to n_ch
        if chWeight# [.c] > 0
            selectObject: floorNoise
            chFloor# [.c] = Copy: "floor"
            Formula: string$ (0.01 * chRms# [.c]) + " * self"
        endif
    endfor
    @featuresOf: root_id
    if featuresOf.ok = 0
        @stopRun: "The features of this Sound cannot be measured, so its development cannot be controlled."
    endif
    nVal# [1] = 1
    for .k to n_dim
        nRaw## [1, .k] = featuresOf.v# [.k]
    endfor

    root_f0 = 0
    ref_ch = 1
    appendInfoLine: ""
    if engine = 2
        @varispeedLimits
    else
        @pitchLimits
    endif
    if sum (active#) = 0
        @stopRun: "Only pitch was allowed to change, but this Sound has no measurable pitch. Give Time_stretch or Formant_shift_range a value above 0."
    endif
    appendInfoLine: "Limits of accumulated change: pitch ", fixed$ (cumPlo, 1), " to ", fixed$ (cumPhi, 1), " st, formant ", fixed$ (cumFlo, 2), " to ", fixed$ (cumFhi, 2), ", duration ", fixed$ (cumDlo, 2), " to ", cumDhi
    clampCount = 0
endproc

# Safe limits of the accumulated change. With varispeed the three are one: the
# duration may become 3 times shorter or longer, but not shorter than 0.1 s.
procedure varispeedLimits
    active# = { 1, 0, 0 }
    cumDlo = max (1 / 3, 0.1 / source_dur)
    cumDhi = 3
    cumPlo = -12 * log2 (cumDhi)
    cumPhi = -12 * log2 (cumDlo)
    cumFlo = 1 / cumDhi
    cumFhi = 1 / cumDlo
    appendInfoLine: "No pitch analysis: varispeed transposes the whole Sound, in ", n_ch, " channel(s)"
endproc

procedure pitchLimits
    cumFlo = 0.5
    cumFhi = 2
    cumDlo = max (1 / 3, 0.1 / source_dur)
    cumDhi = 3
    # F0 is reported as measured or as not measurable; there is no stand-in.
    # It is followed in one channel: the strongest one with a reliable pitch.
    ref_ch = 1
    root_f0 = 0
    .best = -1
    .share = 0
    .unreliable = 0
    for .c to n_ch
        if chWeight# [.c] > 0
            @f0OfChannel: root_id, .c
            .share = max (.share, f0OfChannel.share)
            if f0OfChannel.f > 0
                if chWeight# [.c] > .best
                    .best = chWeight# [.c]
                    ref_ch = .c
                    root_f0 = f0OfChannel.f
                endif
            else
                .unreliable += 1
            endif
        endif
    endfor
    nF0# [1] = root_f0
    active# = { pitch_range_st > 0, formant_shift_range > 0, time_stretch > 0 }
    if root_f0 > 0
        appendInfoLine: "F0: median ", fixed$ (root_f0, 1), " Hz (", round (100 * .share), "% of the frames voiced)", if n_ch > 1 then ", followed in channel " + string$ (ref_ch) else "" fi
        if .unreliable > 0
            @addWarning: string$ (.unreliable) + " channel(s) have no reliable pitch and are never transposed"
        endif
        cumPlo = max (-24, 12 * log2 (1.2 * pitch_floor / root_f0))
        cumPhi = min (24, 12 * log2 (0.85 * pitch_ceiling / root_f0))
        if cumPlo > 0
            cumPlo = 0
        endif
        if cumPhi < 0
            cumPhi = 0
        endif
    else
        appendInfoLine: "F0: not measurable (", round (100 * .share), "% of the frames voiced). Pitch mutation is off;"
        appendInfoLine: "    the spectrum is transposed by the formant ratio only."
        active# [1] = 0
        cumPlo = 0
        cumPhi = 0
    endif
endproc

procedure f0OfChannel: .snd, .c
    @cachedPitch: .snd, .c
    .f = cachedPitch.f
    .share = cachedPitch.share
endproc

# One family of random variants fixes the scale of every feature and the unit
# of distance for the whole run. None of these sounds is kept.
procedure calibrate
    .n = n_variants_cal
    .raw## = zero## (.n, n_dim)
    .got = 1
    .at# = zero# (.n)
    for .k to n_dim
        .raw## [1, .k] = nRaw## [1, .k]
    endfor
    for .i from 2 to .n
        # always the same reference ranges, not those of the preset. Varispeed
        # has one dimension; with +-2 st its family is so narrow that features
        # that only fluctuate would weigh as much as the change itself.
        refRange = if engine = 2 then 6 else 2 fi
        .st = if root_f0 > 0 or engine = 2 then randomUniform (max (cumPlo, -refRange), min (cumPhi, refRange)) else 0 fi
        if quick
            # spread evenly, with a random place in each part: with few
            # variants the curve of @searchSpeed should have no large holes
            .st = max (cumPlo, -refRange) + (min (cumPhi, refRange) - max (cumPlo, -refRange)) * (.i - 2 + randomUniform (0, 1)) / (.n - 1)
        endif
        .fo = randomUniform (0.85, 1.15)
        .du = max (cumDlo, randomUniform (0.85, 1.15))
        @transform: root_id, .st, .fo, .du
        @featuresOf: transform.id
        removeObject: transform.id
        if featuresOf.ok
            .got += 1
            .at# [.got] = .st
            for .k to n_dim
                .raw## [.got, .k] = featuresOf.v# [.k]
            endfor
        endif
    endfor
    calMean# = zero# (n_dim)
    calScale# = zero# (n_dim)
    calUnused = 0
    if .got >= 4
        for .k to n_dim
            .c# = zero# (.got)
            for .i to .got
                .c# [.i] = .raw## [.i, .k]
            endfor
            calMean# [.k] = mean (.c#)
            .sd = stdev (.c#)
            # a feature that never moved in the family has no scale of its own
            if .sd > 1e-6 * (1 + abs (calMean# [.k]))
                calScale# [.k] = 1 / .sd
            else
                calUnused += 1
            endif
        endfor
        .q# = zero# (.got * (.got - 1) / 2)
        .m = 0
        for .i to .got - 1
            for .j from .i + 1 to .got
                .s = 0
                for .k to n_dim
                    .s += ((.raw## [.i, .k] - .raw## [.j, .k]) * calScale# [.k]) ^ 2
                endfor
                .m += 1
                .q# [.m] = sqrt (.s)
            endfor
        endfor
        .q# = sort# (.q#)
        calMedian = (.q# [floor ((.m + 1) / 2)] + .q# [floor (.m / 2) + 1]) / 2
    else
        calMedian = 0
    endif
    if calMedian < 1e-6
        # no scale, so no distances and no budget: stop instead of pretending
        @stopRun: "Degenerate feature space: variants of this Sound cannot be told apart, so a development by distance has no meaning here. The Source-based mode does not need this."
    endif
    @rowOf: 1
    @project: rowOf.v#
    for .k to n_dim
        nZ## [1, .k] = project.z# [.k]
    endfor
    nSq# = zero# (maxN)
    nSq# [1] = sum (project.z# * project.z#)
    if quick
        @newCurve
        for .i to .got
            @project: row# (.raw##, .i)
            @addToCurve: 1, .at# [.i], project.z#
        endfor
    endif
    @probe
    appendInfoLine: "Calibration: ", .got, " of ", .n, " reference variants measured, median distance ", fixed$ (calMedian, 3), ", frozen for this run", if calUnused > 0 then " (" + string$ (calUnused) + " constant features unused)" else "" fi
    if engine = 2
        appendInfoLine: "    a change of only 0.02 st already measures ", fixed$ (calFloor, 2), ": smaller distances mean nothing. No change measures 0"
        if quick = 0
            appendInfoLine: "    a step of 2 st from the source measures about ", fixed$ (sqrt (gain# [1] ^ 2 + calFloor ^ 2), 2)
        endif
    else
        appendInfoLine: "    the same change made twice measures ", fixed$ (calFloor, 2), ": smaller distances mean nothing"
        appendInfoLine: "    resynthesis without any change measures ", fixed$ (calOffset, 2), " from the source: only the source itself is nearer"
    endif
endproc

# How far does one step of each parameter lead? The answers start the search
# for candidates and are corrected by every candidate that is measured.
#   gain# [k]  distance caused by one reference step: 2 st, or a factor 1.15
procedure probe
    gain# = { 1, 1, 1 }
    if quick
        # no change gives the root itself, and @searchSpeed has its own curve
        featuresOf.ok = 1
        @rowOf: 1
        featuresOf.v# = rowOf.v#
    else
        @transform: root_id, 0, 1, 1.000001
        @featuresOf: transform.id
        removeObject: transform.id
    endif
    calFloor = 0
    calOffset = 0
    if featuresOf.ok
        @project: featuresOf.v#
        .zero# = project.z#
        for .k to n_dim
            calOffset += (.zero# [.k] - nZ## [1, .k]) ^ 2
        endfor
        calOffset = sqrt (calOffset) / calMedian
        for .k to 3
            if active# [.k] and quick = 0
                .sum = 0
                .count = 0
                for .way to 2
                    .e = if .way = 1 then 1 else -1 fi
                    .st = if .k = 1 then .e * 2 else 0 fi
                    .fo = if .k = 2 then 1.15 ^ .e else 1 fi
                    .du = if .k = 3 then max (cumDlo, 1.15 ^ .e) else 1 fi
                    if .k > 1 or (.st >= cumPlo and .st <= cumPhi)
                        @transform: root_id, .st, .fo, .du
                        @featuresOf: transform.id
                        removeObject: transform.id
                        if featuresOf.ok
                            @project: featuresOf.v#
                            .now# = project.z#
                            @distance: .now#, .zero#
                            .sum += distance.d
                            .count += 1
                        endif
                    endif
                endfor
                if .count > 0
                    gain# [.k] = max (0.05, .sum / .count)
                endif
            endif
        endfor
        # Resynthesis of unvoiced sound has a random part, so the same change
        # made twice does not measure as 0.
        if engine = 2
            # nothing is random, but frames and samples fall differently after
            # any change, so a change too small to hear measures more than 0
            for .way to 2
                @transform: root_id, 0.02 * (3 - 2 * .way), 1, 1
                @featuresOf: transform.id
                removeObject: transform.id
                @project: featuresOf.v#
                @distance: project.z#, .zero#
                calFloor += distance.d / 2
            endfor
            calOffset = calFloor
            gain# [1] = sqrt (max (0.0025, gain# [1] ^ 2 - calFloor ^ 2))
        endif
        for .q to if engine = 2 then 0 else 2 fi
            @transform: root_id, 0, 1.05, 1
            @featuresOf: transform.id
            removeObject: transform.id
            @project: featuresOf.v#
            if .q = 1
                .z1# = project.z#
            else
                .z2# = project.z#
            endif
        endfor
        if engine = 1
            @distance: .z1#, .z2#
            calFloor = distance.d
        endif
    endif
    gainStart# = gain#
endproc

procedure rowOf: .i
    .v# = zero# (n_dim)
    for .k to n_dim
        .v# [.k] = nRaw## [.i, .k]
    endfor
endproc

# ------------------------------------------------------------------------------
# Development
# ------------------------------------------------------------------------------

procedure pace: .u
    if pacing_curve = 1
        .h = .u
    elsif pacing_curve = 2
        .h = .u ^ 2
    else
        .h = sqrt (.u)
    endif
endproc

# Preferred root distance at progress .u. depthMax falls as identity rises.
procedure rootAim: .u
    if trajectory = 1
        .r = depthMax
    elsif trajectory = 2
        .r = depthMax * .u
    elsif trajectory = 3
        .r = depthMax * sin (pi * .u)
    elsif trajectory = 4
        .r = depthMax * (1 - cos (4 * pi * .u)) / 2
    else
        .r = 0.5
    endif
endproc

procedure develop
    depthMax = 0.5 + 3.5 * (1 - identity_preservation)
    vCur# = zero# (n_voices) + 1
    vStart# = zero# (n_voices)
    vFrom# = zero# (n_voices)
    vBudget# = zero# (n_voices) + target_budget
    vSpent# = zero# (n_voices)
    vMask# = zero# (n_voices)
    vSlots# = zero# (n_voices)
    .rate# = { 1, 1 - 0.5 * rate_spread, 1 + 0.5 * rate_spread, 1 - 0.25 * rate_spread }
    for .v to n_voices
        if devMode = 3 and .v > 1
            # voices split off one after the other during the first half
            vStart# [.v] = min (k_steps - 1, max (1, round ((.v - 1) * k_steps / (2 * n_voices))))
            vFrom# [.v] = ceiling (.v / 2)
            if .v = 2
                vFrom# [.v] = 1
            endif
        endif
        vSlots# [.v] = k_steps - vStart# [.v]
        vBudget# [.v] = target_budget * .rate# [.v] * vSlots# [.v] / k_steps
    endfor
    if devMode = 3 and n_voices > 1 and k_steps < 2
        vSlots# = vSlots# * 0 + k_steps
        vStart# = vStart# * 0
    endif
    bag## = zero## (n_voices, 3)
    bagLeft# = zero# (n_voices)
    evN = 0
    maxE = 1 + k_steps * n_voices
    eVoi# = zero# (maxE)
    eNode# = zero# (maxE)
    eSlot# = zero# (maxE)
    eKind# = zero# (maxE)
    @addEvent: 1, 1, 0, 1
    memCount# = zero# (4)
    heldCount = 0
    keptCount = 0
    pitchOff = 0
    # varispeed: how often the one parameter could not go as far as wanted
    vAtRange# = zero# (n_voices)
    vAtLimit# = zero# (n_voices)
    # per event: what the step wanted and what it got
    eWant# = zero# (maxE)
    eGot# = zero# (maxE)
    eAim# = zero# (maxE)
    eSep# = zero# (maxE)
    eSepAim# = zero# (maxE)
    eOthers# = zero# (maxE)
    # weights of the two objectives that can disagree
    wBudget = if priority = 2 then 0.7 else 1 fi
    wRoot = if priority = 2 then 2 else if priority = 3 then 0.35 else 1 fi fi
    for .slot to k_steps
        for .v to n_voices
            if .slot > vStart# [.v]
                if .slot = vStart# [.v] + 1 and vFrom# [.v] > 0
                    # the common ancestor: where the other lineage stood when
                    # this one splits off
                    @nodeAtSlot: vFrom# [.v], vStart# [.v]
                    vCur# [.v] = nodeAtSlot.r
                endif
                @growVoice: .v, .slot
            endif
        endfor
    endfor
endproc

procedure nodeAtSlot: .v, .slot
    .r = 1
    for .i to nn
        if nLin# [.i] = .v and nSlot# [.i] <= .slot
            .r = .i
        endif
    endfor
endproc

procedure addEvent: .voice, .node, .slot, .kind
    evN += 1
    eVoi# [evN] = .voice
    eNode# [evN] = .node
    eSlot# [evN] = .slot
    eKind# [evN] = .kind
endproc

# One step of one voice: usually a new node; with memory perhaps a return.
procedure growVoice: .v, .slot
    .op = 0
    .cur = vCur# [.v]
    if devMode = 4 and memory_strength > 0 and nPar# [.cur] > 0
        if randomUniform (0, 1) < memory_strength
            .op = if memory_operation = 5 then randomInteger (1, 4) else memory_operation fi
            # any ancestor of the current node, the root included
            .depth = nGen# [.cur]
            .up = randomInteger (1, .depth)
            .anc = .cur
            for .q to .up
                .anc = nPar# [.anc]
            endfor
            memCount# [.op] = memCount# [.op] + 1
        endif
    endif
    if .op = 3
        @addEvent: .v, .anc, .slot, 3
        vCur# [.v] = .anc
    elsif .op = 4
        @addEvent: .v, .anc, .slot, 4
    else
        .parent = .cur
        .region = 0
        if .op = 1
            .parent = .anc
        elsif .op = 2
            .region = .anc
        endif
        # A chosen memory operation always asks for a new sound.
        .mayHold = allow_hold and .op = 0
        @offspring: .v, .slot, .parent, .region, .mayHold
        if offspring.made
            vCur# [.v] = nn
            @addEvent: .v, nn, .slot, 2
        else
            # the sound stays as it is and is heard again; no new node
            vCur# [.v] = .parent
            @addEvent: .v, .parent, .slot, if offspring.failed then 6 else 5 fi
        endif
        eWant# [evN] = offspring.want
        eGot# [evN] = offspring.got
        eAim# [evN] = offspring.aim
        eSepAim# [evN] = offspring.sepAim
        eOthers# [evN] = offspring.others
        eSep# [evN] = offspring.gotSep
    endif
endproc

# How many and which parameters may change in this generation. .may# holds the
# parameters that can change now: pitch only if the sound that is transformed
# has a reliable pitch.
procedure chooseMask: .v, .may#
    .m# = .may#
    .na = sum (.may#)
    if mutation_policy <= 2 and .na > 1
        .want = 1
        if mutation_policy = 1
            if randomUniform (0, 1) >= mutation_independence
                .want = randomInteger (2, .na)
            endif
        endif
        .m# = zero# (3)
        for .q to .want
            @drawFromBag: .v, .may# - .m#
            .m# [drawFromBag.r] = 1
        endfor
    endif
endproc

# Every active parameter comes once before any comes again; the order is
# random (Selective) or fixed (Alternating). .free# holds the parameters that
# may be drawn: not those already chosen in this generation, so a bag that is
# refilled in the middle cannot give the same one twice.
procedure drawFromBag: .v, .free#
    .left = 0
    for .k to 3
        .left += bag## [.v, .k] * .free# [.k]
    endfor
    if .left = 0
        for .k to 3
            if .free# [.k]
                bag## [.v, .k] = 1
                .left += 1
            endif
        endfor
    endif
    .pickAt = if mutation_policy = 2 then 1 else randomInteger (1, .left) fi
    .r = 0
    .c = 0
    for .k to 3
        if bag## [.v, .k] * .free# [.k] > 0
            .c += 1
            if .c = .pickAt
                .r = .k
            endif
        endif
    endfor
    bag## [.v, .r] = 0
endproc

# Steps are vectors in reference units: 2 st, ln 1.15 (formant), ln 1.15
# (duration). .r = distance that the gains predict for a step.
procedure predict: .x#
    .r = sqrt ((gain# [1] * .x# [1]) ^ 2 + (gain# [2] * .x# [2]) ^ 2 + (gain# [3] * .x# [3]) ^ 2)
endproc

# Make one step as long as needed for the distance .goal, inside the ranges.
# .base = what the resynthesis costs even without a change.
procedure sizeStep: .x#, .goal, .base
    @predict: .x#
    .need = sqrt (max (0, .goal ^ 2 - .base ^ 2))
    .scale = if predict.r > 1e-9 then max (0.03, .need) / predict.r else 0 fi
    @fitRange: .x# * .scale
    .r# = fitRange.r#
endproc

procedure fitRange: .x#
    .over = 1
    for .k to 3
        if abs (.x# [.k]) > stepMax# [.k] and abs (.x# [.k]) > 1e-12
            .over = min (.over, stepMax# [.k] / abs (.x# [.k]))
        endif
    endfor
    .r# = .x# * .over
endproc

# Everything the objective needs, for a point in feature space.
#   .loc .rt .sep .reg   distances to the parent, the root, the other lineages
#                        and the remembered region
#   .j                   sum of errors in median units, weighted by priority
procedure judge: .z#, .new
    if processing_quality < 3
        @judgeQuick: .z#, .new
    else
        @judgeFull: .z#, .new
    endif
endproc

# The terms are the same; @judgeFull is the code of v0.6.3.
procedure judgeQuick: .z#, .new
    # squared distances to all nodes at once
    .d# = nSq# - 2 * mul# (nZ##, .z#) + sum (.z# * .z#)
    judge.loc = sqrt (max (0, .d# [offspring.parent])) / calMedian
    judge.rt = sqrt (max (0, .d# [1])) / calMedian
    judge.reg = if offspring.region > 0 then sqrt (max (0, .d# [max (1, offspring.region)])) / calMedian else 0 fi
    judge.sep = 0
    for .q to offspring.others
        judge.sep += sqrt (max (0, .d# [offspring.near# [.q]])) / calMedian / offspring.others
    endfor
    @objective: judge.loc, judge.rt, judge.sep, judge.reg
    judge.j = objective.j
    if .new
        .close = 1
        for .i to nn
            if .i <> offspring.parent and .i <> offspring.region
                .close = min (.close, sqrt (max (0, .d# [.i])) / calMedian / 0.15)
            endif
        endfor
        judge.j += 0.5 * (1 - .close)
    endif
endproc

procedure objective: .loc, .rt, .sep, .reg
    .j = wBudget * abs (.loc - offspring.want)
    if offspring.region > 0
        .j += .reg
    elsif trajectory = 1 or trajectory = 5
        .j += wRoot * max (0, .rt - offspring.aim)
    else
        .j += 1.25 * wRoot * abs (.rt - offspring.aim)
    endif
    if lineage_relation > 1 and offspring.others > 0
        .j += 0.75 * abs (.sep - offspring.sepAim)
    endif
endproc

procedure judgeFull: .z#, .new
    .loc = 0
    .rt = 0
    .reg = 0
    .o# = zero# (max (1, offspring.others))
    for .k to n_dim
        .loc += (.z# [.k] - nZ## [offspring.parent, .k]) ^ 2
        .rt += (.z# [.k] - nZ## [1, .k]) ^ 2
        if offspring.region > 0
            .reg += (.z# [.k] - nZ## [offspring.region, .k]) ^ 2
        endif
        for .q to offspring.others
            .o# [.q] = .o# [.q] + (.z# [.k] - nZ## [offspring.near# [.q], .k]) ^ 2
        endfor
    endfor
    .loc = sqrt (.loc) / calMedian
    .rt = sqrt (.rt) / calMedian
    .reg = sqrt (.reg) / calMedian
    .sep = 0
    for .q to offspring.others
        .sep += sqrt (.o# [.q]) / calMedian / offspring.others
    endfor
    .j = wBudget * abs (.loc - offspring.want)
    if offspring.region > 0
        .j += .reg
    elsif trajectory = 1 or trajectory = 5
        # a limit: only the excess counts
        .j += wRoot * max (0, .rt - offspring.aim)
    else
        # above 1, so that coming back is worth its cost
        .j += 1.25 * wRoot * abs (.rt - offspring.aim)
    endif
    if lineage_relation > 1 and offspring.others > 0
        .j += 0.75 * abs (.sep - offspring.sepAim)
    endif
    if .new
        # a sound that already exists elsewhere in the tree costs up to 0.5
        .close = 1
        for .i to nn
            if .i <> offspring.parent and .i <> offspring.region
                .s = 0
                for .k to n_dim
                    .s += (.z# [.k] - nZ## [.i, .k]) ^ 2
                endfor
                .close = min (.close, sqrt (.s) / calMedian / 0.15)
            endif
        endfor
        .j += 0.5 * (1 - .close)
    endif
    judge.loc = .loc
    judge.rt = .rt
    judge.reg = .reg
    judge.sep = .sep
    judge.j = .j
endproc

# ------------------------------------------------------------------------------
# Varispeed: a search along one line
# ------------------------------------------------------------------------------
#
# Two speed changes one after the other are one speed change, so every sound of
# a run lies (nearly) on one curve: accumulated semitones -> features. Every
# measured variant and candidate is a point of this curve:
#   cuC#    accumulated semitones     cuZ##   features     cuSq#   their square sum
#   cuSrc#  the node it was made from cuX#    semitones applied to that node
#   cuOrd#  the points in rising order of cuC#   cuRaw##  features before scaling
# The same table is the cache: the same change of the same node gives the same
# sound. It holds at most cuMax points; then the oldest are replaced.

procedure newCurve
    cuMax = 300
    cuN = 0
    cuNext = 1
    cuC# = zero# (cuMax)
    cuX# = zero# (cuMax)
    cuSrc# = zero# (cuMax)
    cuSq# = zero# (cuMax)
    cuOrd# = zero# (cuMax)
    cuAge# = zero# (cuMax)
    cuCount = 0
    cuZ## = zero## (cuMax, n_dim)
    cuRaw## = zero## (cuMax, n_dim)
endproc

procedure addToCurve: .src, .x, .z#
    .c = nCp# [.src] + .x
    if cuN = cuMax
        # take the oldest point out of the order
        .q = 1
        while cuOrd# [.q] <> cuNext
            .q += 1
        endwhile
        for .i from .q to cuN - 1
            cuOrd# [.i] = cuOrd# [.i + 1]
        endfor
        cuN -= 1
    endif
    .at = cuNext
    cuNext = cuNext mod cuMax + 1
    cuC# [.at] = .c
    cuX# [.at] = .x
    cuSrc# [.at] = .src
    cuCount += 1
    cuAge# [.at] = cuCount
    cuSq# [.at] = sum (.z# * .z#)
    for .k to n_dim
        cuZ## [.at, .k] = .z# [.k]
        cuRaw## [.at, .k] = project.raw# [.k]
    endfor
    .i = cuN
    .go = .i > 0
    while .go
        if cuC# [cuOrd# [.i]] > .c
            cuOrd# [.i + 1] = cuOrd# [.i]
            .i -= 1
            .go = .i > 0
        else
            .go = 0
        endif
    endwhile
    cuOrd# [.i + 1] = .at
    cuN += 1
endproc

# Squared distances of all points of the curve to a point in feature space
procedure curveTo: .z#
    .d# = cuSq# - 2 * mul# (cuZ##, .z#) + sum (.z# * .z#)
endproc

# The objective along the line, expected from the points measured so far.
# Between two points the features are interpolated; for the distance d to any
# target this needs only distances between points that are known:
#   d(t)^2 = (1 - t) da^2 + t db^2 - t (1 - t) dab^2
# Outside the measured range the last 1.5 st are continued. Nothing assumes that
# distances grow steadily with the speed change.
procedure expectJ
    @curveTo: row# (nZ##, offspring.parent)
    .p# = curveTo.d#
    @curveTo: row# (nZ##, 1)
    .r# = curveTo.d#
    if offspring.region > 0
        @curveTo: row# (nZ##, offspring.region)
        .g# = curveTo.d#
    endif
    .others = if lineage_relation > 1 then offspring.others else 0 fi
    .o## = zero## (max (1, .others), cuMax)
    for .q to .others
        @curveTo: row# (nZ##, offspring.near# [.q])
        for .i to cuN
            .o## [.q, .i] = curveTo.d# [.i]
        endfor
    endfor
    .j# = zero# (searchSpeed.m)
    .low = 1
    .lastA = 0
    .lastB = 0
    .m2 = calMedian ^ 2
    for .i to searchSpeed.m
        .c = searchSpeed.c# [.i]
        while .low < cuN - 1 and cuC# [cuOrd# [min (cuN, .low + 1)]] < .c
            .low += 1
        endwhile
        .ia = .low
        .ib = .low + 1
        if .c < cuC# [cuOrd# [1]]
            .ib = 2
            while .ib < cuN and cuC# [cuOrd# [.ib]] < cuC# [cuOrd# [1]] + 1.5
                .ib += 1
            endwhile
        elsif .c > cuC# [cuOrd# [cuN]]
            .ib = cuN
            .ia = cuN - 1
            while .ia > 1 and cuC# [cuOrd# [.ia]] > cuC# [cuOrd# [cuN]] - 1.5
                .ia -= 1
            endwhile
        endif
        .a = cuOrd# [.ia]
        .b = cuOrd# [.ib]
        if .a <> .lastA or .b <> .lastB
            .dif# = row# (cuZ##, .a) - row# (cuZ##, .b)
            .ab = sum (.dif# * .dif#)
            .gap = cuC# [.b] - cuC# [.a]
            .lastA = .a
            .lastB = .b
        endif
        .t = if .gap > 0.001 then (.c - cuC# [.a]) / .gap else 0.5 fi
        .s = .t * (1 - .t) * .ab
        # no change of speed measures less than calFloor
        .loc = max (calFloor, sqrt (max (0, (1 - .t) * .p# [.a] + .t * .p# [.b] - .s) / .m2))
        .rt = sqrt (max (0, (1 - .t) * .r# [.a] + .t * .r# [.b] - .s) / .m2)
        .reg = 0
        if offspring.region > 0
            .reg = sqrt (max (0, (1 - .t) * .g# [.a] + .t * .g# [.b] - .s) / .m2)
        endif
        .sep = 0
        for .q to .others
            .sep += sqrt (max (0, (1 - .t) * .o## [.q, .a] + .t * .o## [.q, .b] - .s) / .m2) / .others
        endfor
        @objective: .loc, .rt, .sep, .reg
        .j# [.i] = objective.j
    endfor
endproc

# The child of this step:
#   1. Expected objective on a grid over everything the range, the limits and
#      the direction allow (both sides, if both are allowed).
#   2. Render and measure the best place. If several valleys are about equally
#      good, one of them is drawn at random, so that the run keeps exploring.
#   3. The measurement joins the curve; expect again. Stop when the best sound is
#      good enough, or when no other place promises to be clearly better.
# Places are multiples of .fine st of accumulated change, so the same place can
# be asked for again and is then found in the cache.
procedure searchSpeed: .v
    .par = offspring.parent
    .src = offspring.from
    .here = nCp# [.par]
    .lo = max (cumPlo, .here - pitch_range_st)
    .hi = min (cumPhi, .here + pitch_range_st)
    if offspring.way < 0
        .hi = .here
    elsif offspring.way > 0
        .lo = .here
    endif
    .fine = 0.1 * max (1, ceiling ((.hi - .lo) / 6.1))
    .c# = zero# (64)
    .m = 0
    for .i from ceiling (.lo / .fine) to floor (.hi / .fine)
        if abs (.i * .fine - .here) >= 0.06 and .m < 64
            .m += 1
            .c# [.m] = .i * .fine
        endif
    endfor
    if .m = 0
        # at a limit: only the unchanged sound is left
        .m = 1
        .c# [1] = .here
    endif
    .done# = zero# (.m)
    .bestJ = undefined
    .pick = 0
    .id = 0
    .valid = 0
    .n = 0
    .most = min (.m, candidates)
    .go = 1
    while .go
        @expectJ
        # valleys that were not measured in this step
        .min = undefined
        for .i to .m
            if .done# [.i] = 0
                if .min = undefined
                    .min = expectJ.j# [.i]
                else
                    .min = min (.min, expectJ.j# [.i])
                endif
            endif
        endfor
        if .min = undefined
            .go = 0
        elsif .bestJ <> undefined
            .go = .min < .bestJ - 0.05
        endif
        if .go
            .k = 0
            .w# = zero# (.m)
            for .i to .m
                if .done# [.i] = 0 and expectJ.j# [.i] <= .min + 0.1
                    .left = if .i > 1 then expectJ.j# [max (1, .i - 1)] else 1e9 fi
                    .right = if .i < .m then expectJ.j# [min (.m, .i + 1)] else 1e9 fi
                    if expectJ.j# [.i] = .min or (expectJ.j# [.i] < .left and expectJ.j# [.i] <= .right)
                        .k += 1
                        .w# [.k] = .i
                    endif
                endif
            endfor
            .i = .w# [randomInteger (1, .k)]
            # neighbours tell nothing new in the same step
            for .q from max (1, .i - 1) to min (.m, .i + 1)
                .done# [.q] = 1
            endfor
            .x = .c# [.i] - nCp# [.src]
            @measurePlace: .src, .x
            .n += 1
            .take = 0
            if measurePlace.ok
                .valid += 1
                @judge: measurePlace.z#, 1
                .take = 1
                if .bestJ <> undefined
                    .take = judge.j < .bestJ
                endif
                if .take
                    .bestJ = judge.j
                    .pick = .i
                    if .id > 0
                        removeObject: .id
                    endif
                    .id = measurePlace.id
                endif
                if .bestJ <= goodEnough
                    .go = 0
                endif
            endif
            if .take = 0 and measurePlace.id > 0
                removeObject: measurePlace.id
            endif
            if .n >= .most and (.valid > 0 or .n >= min (.m, 2 * .most))
                .go = 0
            endif
        endif
    endwhile

    offspring.failed = .valid = 0
    if .pick > 0
        .use = 1
        if offspring.bestJ <> undefined
            # the parent may be held
            .use = .bestJ < offspring.bestJ
        endif
        if .use and .id = 0
            # known from the cache: only now it is made
            .x = .c# [.pick] - nCp# [.src]
            @transform: nSnd# [.src], .x, 1, 1
            .id = transform.id
            @featuresOf: .id
            .use = featuresOf.ok
            offspring.failed = 1 - featuresOf.ok
            if .use
                @project: featuresOf.v#
                @addToCurve: .src, .x, project.z#
            endif
        endif
        if .use
            # the measured point, which is the newest of its kind
            @cached: .src, .c# [.pick] - nCp# [.src]
            .z# = row# (cuZ##, cached.at)
            @judge: .z#, 1
            offspring.best = .id
            offspring.bestJ = judge.j
            offspring.bP = .c# [.pick] - .here
            offspring.bF = 2 ^ (offspring.bP / 12)
            offspring.bD = 1 / offspring.bF
            offspring.bFull = abs (offspring.bP) > pitch_range_st - .fine
            offspring.bHit = .c# [.pick] < cumPlo + .fine or .c# [.pick] > cumPhi - .fine
            offspring.bLoc = judge.loc
            offspring.bRoot = judge.rt
            offspring.bSep = judge.sep
            offspring.bRaw# = row# (cuRaw##, cached.at)
            offspring.bZ# = .z#
        elsif .id > 0
            removeObject: .id
        endif
    endif
endproc

# The newest point made from node .src with .x st; 0 = none
procedure cached: .src, .x
    .at = 0
    .age = -1
    for .i to cuN
        if cuSrc# [.i] = .src
            if abs (cuX# [.i] - .x) < 1e-6 and cuAge# [.i] > .age
                .at = .i
                .age = cuAge# [.i]
            endif
        endif
    endfor
endproc

# Node .src changed by .x st: features from the curve, or rendered (.id) and
# measured now
procedure measurePlace: .src, .x
    .id = 0
    @cached: .src, .x
    if cached.at > 0
        cacheHits += 1
        .ok = 1
        .z# = row# (cuZ##, cached.at)
    else
        @transform: nSnd# [.src], .x, 1, 1
        .id = transform.id
        @featuresOf: .id
        .ok = featuresOf.ok
        if .ok
            @project: featuresOf.v#
            .z# = project.z#
            @addToCurve: .src, .x, .z#
        endif
    endif
endproc

# One generation: look for a child of .parent.
#   0. The parent itself is judged first (if it may be held). It costs nothing.
#   1. The first half of the candidates explores directions. The gains say how
#      long a step must be to reach the wanted distance.
#   2. The second half corrects the best one: its measured distance tells how
#      much longer or shorter the same step should be.
# Every rendered candidate is measured, and corrects the gains.
procedure offspring: .v, .slot, .parent, .region, .mayHold
    .u = (.slot - vStart# [.v]) / vSlots# [.v]
    @pace: .u
    .due = vBudget# [.v] * pace.h
    # What this step should cost. Because it is taken from the schedule minus
    # what was already spent, the error of the step and the error of the
    # running total are the same number; it is counted once.
    .want = max (0, .due - vSpent# [.v])
    @rootAim: .u
    .aim = rootAim.r

    # the newest nodes of the other lineages, and the distance wanted from them
    .others = 0
    .sepAim = 0
    .near# = zero# (n_voices)
    for .w to n_voices
        if .w <> .v and vCur# [.w] > 1 and (vStart# [.w] < .slot)
            if vCur# [.w] <> .parent
                .others += 1
                .near# [.others] = vCur# [.w]
            endif
        endif
    endfor
    if lineage_relation > 1
        .w = .slot / k_steps
        if lineage_relation = 2
            .sepAim = depthMax * .w
        elsif .w < 0.35
            .sepAim = depthMax * .w / 0.35
        else
            .sepAim = depthMax * (1 - .w) / 0.65
        endif
    endif

    # where to go when coming back: root, ancestor, other lineages
    .here# = { nCp# [.parent] / 2, ln (nCf# [.parent]) / ln (1.15), ln (nCd# [.parent]) / ln (1.15) }
    .goal# = zero# (3)
    .home = 0
    if .region > 0
        .home = 1
        .goal# = { nCp# [.region] / 2, ln (nCf# [.region]) / ln (1.15), ln (nCd# [.region]) / ln (1.15) }
    elsif lineage_relation = 3 and .others > 0 and .slot / k_steps >= 0.35
        .home = 1
        for .q to .others
            .o = .near# [.q]
            .goal# = .goal# + { nCp# [.o] / 2, ln (nCf# [.o]) / ln (1.15), ln (nCd# [.o]) / ln (1.15) } * (1 / .others)
        endfor
    elsif nRoot# [.parent] > .aim + 0.1
        .home = 1
    endif
    .away = trajectory > 1 and trajectory < 5 and nRoot# [.parent] < .aim - 0.1

    # varispeed: the direction this voice may take; 0 = both
    .way = 0
    if engine = 2 and .region = 0
        if varispeed_direction = 2 or (varispeed_direction = 4 and .v = 1)
            .way = -1
        elsif varispeed_direction = 3 or (varispeed_direction = 4 and .v = 2)
            .way = 1
        endif
        if .way <> 0
            # one way only: no going home, every candidate goes on
            .home = 0
            .away = 0
        endif
    endif

    # the sound that will be transformed, and whether its pitch can be moved
    .from = if inherit = 1 then .parent else 1 fi
    .may# = active#
    if engine = 1 and active# [1] and nF0# [.from] = 0
        .may# [1] = 0
        pitchOff += 1
    endif
    .made = 0
    .failed = 0
    .got = 0
    .gotSep = 0
    .bestJ = undefined
    .best = 0
    .bestLoc = 0
    .bestX# = zero# (3)
    if .mayHold
        @rowZ: .parent
        @judge: rowZ.v#, 0
        .bestJ = judge.j
        .gotSep = judge.sep
    endif
    goodEnough = 0.1
    # rendered candidates are compared among themselves for the correction
    .refJ = undefined
    .refLoc = 0
    .refX# = zero# (3)
    if quick
        @searchSpeed: .v
    elsif sum (.may#) > 0
        @chooseMask: .v, .may#
        .mask# = chooseMask.m#
        stepMax# = { pitch_range_st / 2, ln (1 + formant_shift_range) / ln (1.15), ln (1 + time_stretch) / ln (1.15) }
        # direct inheritance pays for a resynthesis in every generation
        .base = if inherit = 1 or .parent = 1 then calOffset else calFloor fi
        .tries = candidates
        .explore = ceiling (candidates / 2)
        .valid = 0
        .c = 0
        while .c < .tries
            .c += 1
            .fixed = 0
            if .c > .explore and .refJ <> undefined
                .q = sqrt (max (0.0025, .want ^ 2 - .base ^ 2)) / sqrt (max (0.0025, .refLoc ^ 2 - .base ^ 2))
                .q = min (3, max (0.3, .q))
                if abs (.q - 1) > 0.1
                    @fitRange: .refX# * .q
                    .x# = fitRange.r#
                    # nothing to gain if the range stops it
                    .dif# = .x# - .refX#
                    .fixed = sqrt (sum (.dif# * .dif#)) > 0.02
                endif
            endif
            if .fixed = 0
                .sign# = { 1 - 2 * randomInteger (0, 1), 1 - 2 * randomInteger (0, 1), 1 - 2 * randomInteger (0, 1) }
                .size# = { randomUniform (0.6, 1), randomUniform (0.6, 1), randomUniform (0.6, 1) }
                if mutation_policy = 3
                    # one gesture: higher, brighter and shorter together
                    .sign# = { .sign# [1], .sign# [1], -.sign# [1] }
                    .size# = { .size# [1], .size# [1], .size# [1] }
                endif
                .x# = .sign# * .size# * stepMax#
                if engine = 2
                    # one dimension: try both sides in turn, or the one allowed
                    if .way <> 0
                        .side = .way
                    elsif .c = 1
                        .side = .sign# [1]
                    else
                        .side = -.side
                    endif
                    .x# [1] = .side * abs (.x# [1])
                endif
                .reach = { 1, 0.7, 1.4 } [(.c - 1) mod 3 + 1]
                if .home and .c mod 3 <> 0
                    # two of three go toward the goal, never past it
                    .way# = (.goal# - .here#) * .mask#
                    if sqrt (sum (.way# * .way#)) > 0.02
                        @predict: .way#
                        .need = sqrt (max (0.0025, .want ^ 2 - .base ^ 2)) * (1 + (.c mod 3 = 2))
                        .t = min (1, max (0.25 * (.c mod 3 = 2), .need / max (1e-9, predict.r)))
                        if .c mod 3 = 2 and (trajectory > 2 or .region > 0 or priority = 2)
                            .t = 1
                        endif
                        @fitRange: .way# * .t
                        .x# = fitRange.r#
                        .fixed = 1
                    endif
                elsif .away and .c mod 3 <> 0
                    # two of three go on in the direction already taken
                    for .k to 3
                        if .here# [.k] <> 0
                            .x# [.k] = abs (.x# [.k]) * (1 - 2 * (.here# [.k] < 0))
                        endif
                    endfor
                endif
                if .fixed = 0
                    @sizeStep: .x# * .mask#, .want * .reach, .base
                    .x# = sizeStep.r#
                endif
            endif

            .full = abs (.x# [1]) > 0.999 * stepMax# [1]
            .p = 2 * .x# [1]
            .f = 1.15 ^ .x# [2]
            .d = 1.15 ^ .x# [3]
            .hit = 0
            @keepInside: nCp# [.parent] + .p, cumPlo, cumPhi
            .p = keepInside.r - nCp# [.parent]
            .hit += keepInside.hit
            if engine = 2
                # the other two follow; inside the pitch limits they are safe
                .f = 2 ^ (.p / 12)
                .d = 1 / .f
                .x# = { .p / 2, 0, 0 }
            else
                @keepInside: nCf# [.parent] * .f, cumFlo, cumFhi
                .f = keepInside.r / nCf# [.parent]
                .hit += keepInside.hit
                @keepInside: nCd# [.parent] * .d, cumDlo, cumDhi
                .d = keepInside.r / nCd# [.parent]
                .hit += keepInside.hit
                .x# = { .p / 2, ln (.f) / ln (1.15), ln (.d) / ln (1.15) }
            endif

            if inherit = 1
                # from the audio of the actual parent
                @transform: nSnd# [.parent], .p, .f, .d
            else
                # from the source, with the accumulated parameters
                @transform: root_id, nCp# [.parent] + .p, nCf# [.parent] * .f, nCd# [.parent] * .d
            endif
            .id = transform.id
            @featuresOf: .id
            .take = 0
            if featuresOf.ok
                .valid += 1
                @project: featuresOf.v#
                .z# = project.z#
                @judge: .z#, 1
                @learn: .x#, judge.loc, .base
                if .refJ = undefined
                    .better = 1
                else
                    .better = judge.j < .refJ
                endif
                if .better
                    .refJ = judge.j
                    .refLoc = judge.loc
                    .refX# = .x#
                endif
                if processing_quality < 3 and .refJ <= goodEnough
                    # no other candidate can be much better
                    .c = .tries
                endif
                if .bestJ = undefined
                    .take = 1
                else
                    .take = judge.j < .bestJ
                endif
            elsif .c = candidates and .valid = 0 and .tries = candidates
                # nothing could be measured: one more round before giving up
                .tries = 2 * candidates
            endif
            if .take
                if .best > 0
                    removeObject: .best
                endif
                .best = .id
                .bestJ = judge.j
                .bP = .p
                .bF = .f
                .bD = .d
                .bHit = .hit
                .bFull = .full
                .bLoc = judge.loc
                .bRoot = judge.rt
                .bSep = judge.sep
                .bRaw# = featuresOf.v#
                .bZ# = .z#
            else
                removeObject: .id
            endif
        endwhile
        .failed = .valid = 0
    else
        .failed = 1
    endif

    if engine = 2
        # could the budget not be spent because of the range or the limits?
        if .best > 0
            if .bHit
                vAtLimit# [.v] = vAtLimit# [.v] + 1
            elsif .bFull and .bLoc < .want
                vAtRange# [.v] = vAtRange# [.v] + 1
            endif
        elsif nCp# [.parent] < cumPlo + 0.01 or nCp# [.parent] > cumPhi - 0.01
            vAtLimit# [.v] = vAtLimit# [.v] + 1
        endif
    endif

    if .best > 0
        .made = 1
        nn += 1
        nPar# [nn] = .parent
        nGen# [nn] = nGen# [.parent] + 1
        nLin# [nn] = .v
        nSlot# [nn] = .slot
        nSnd# [nn] = .best
        selectObject: .best
        Rename: "node_" + string$ (nn)
        # by samples: Change gender may leave a domain that is a fraction longer
        .nx = Get number of samples
        nDur# [nn] = .nx / fs
        nLp# [nn] = .bP
        nLf# [nn] = .bF
        nLd# [nn] = .bD
        nCp# [nn] = nCp# [.parent] + .bP
        nCf# [nn] = nCf# [.parent] * .bF
        nCd# [nn] = nCd# [.parent] * .bD
        nVal# [nn] = 1
        nWant# [nn] = .want
        nAim# [nn] = .aim
        clampCount += .bHit
        for .k to n_dim
            nRaw## [nn, .k] = .bRaw# [.k]
            nZ## [nn, .k] = .bZ# [.k]
        endfor
        nSq# [nn] = sum (.bZ# * .bZ#)
        nLoc# [nn] = .bLoc
        nRoot# [nn] = .bRoot
        nCum# [nn] = nCum# [.parent] + nLoc# [nn]
        vSpent# [.v] = vSpent# [.v] + nLoc# [nn]
        .got = .bLoc
        .gotSep = .bSep
        # the pitch that was asked for and the pitch that is measured
        nSt# [nn] = undefined
        if engine = 2
            # by the durations that were really rendered
            nSt# [nn] = 12 * log2 (nDur# [.parent] / nDur# [nn])
        elsif root_f0 > 0
            @f0OfChannel: .best, ref_ch
            nF0# [nn] = f0OfChannel.f
            if nF0# [nn] > 0 and nF0# [.parent] > 0
                nSt# [nn] = 12 * log2 (nF0# [nn] / nF0# [.parent])
            endif
        endif
    else
        if .failed
            keptCount += 1
            @addWarning: "Step " + string$ (.slot) + ", voice " + string$ (.v) + ": no child could be measured, so node " + string$ (.parent) + " is kept"
        else
            heldCount += 1
        endif
    endif
endproc

procedure rowZ: .i
    .v# = zero# (n_dim)
    for .k to n_dim
        .v# [.k] = nZ## [.i, .k]
    endfor
endproc

# A measured candidate corrects the gains of the parameters it changed.
procedure learn: .x#, .seen, .base
    @predict: .x#
    if predict.r > 0.02
        .ratio = sqrt (max (0.0025, .seen ^ 2 - .base ^ 2)) / predict.r
        .ratio = min (3, max (1 / 3, .ratio))
        for .k to 3
            if abs (.x# [.k]) > 0.01
                .g = gain# [.k] * .ratio ^ 0.35
                gain# [.k] = min (5 * gainStart# [.k], max (0.2 * gainStart# [.k], .g))
            endif
        endfor
    endif
endproc

procedure keepInside: .x, .lo, .hi
    .r = min (.hi, max (.lo, .x))
    .hit = abs (.r - .x) > 1e-9
endproc

# ------------------------------------------------------------------------------
# Timeline
# ------------------------------------------------------------------------------

procedure buildEvents
    if skip_first and evN > 1
        # the root is part of the genealogy but is not heard
        for .i from 2 to evN
            eVoi# [.i - 1] = eVoi# [.i]
            eNode# [.i - 1] = eNode# [.i]
            eSlot# [.i - 1] = eSlot# [.i]
            eKind# [.i - 1] = eKind# [.i]
            eWant# [.i - 1] = eWant# [.i]
            eGot# [.i - 1] = eGot# [.i]
            eAim# [.i - 1] = eAim# [.i]
            eSep# [.i - 1] = eSep# [.i]
            eSepAim# [.i - 1] = eSepAim# [.i]
            eOthers# [.i - 1] = eOthers# [.i]
        endfor
        evN -= 1
    endif
    eOn# = zero# (maxE)
    eDur# = zero# (maxE)
    eGain# = zero# (maxE) + 1
    ePan# = zero# (maxE)
    for .i to evN
        eDur# [.i] = nDur# [eNode# [.i]]
    endfor
    guardCount = 0
endproc

# Onset of voice v in step g = c * common grid + (1 - c) * the voice's own clock.
# c = coupling: constant (Synchronous, Canon), 0 (Independent), rising
# (Convergence) or falling (Divergence) over the piece.
procedure schedule
    if organization > 1
        gridOn# = zero# (k_steps + 1)
        .t = 0
        for .g from 0 to k_steps
            gridOn# [.g + 1] = .t
            .longest = 0
            for .i to evN
                if eSlot# [.i] = .g
                    .longest = max (.longest, eDur# [.i])
                endif
            endfor
            if time_grid = 2 and .longest > 0
                .longest = source_dur
            endif
            .t += .longest * event_spacing
        endfor
        for .v to n_voices
            .clock = undefined
            .last = undefined
            for .i to evN
                if eVoi# [.i] = .v
                    .g = eSlot# [.i]
                    .shift = (.v - 1) * temporal_displacement * source_dur
                    if .clock = undefined
                        .clock = gridOn# [.g + 1] + .shift
                    endif
                    .w = if k_steps > 1 then max (0, .g - 1) / (k_steps - 1) else 1 fi
                    .grid = gridOn# [.g + 1]
                    if organization = 2
                        .c = temporal_coupling
                    elsif organization = 3
                        .c = temporal_coupling
                        .grid += .shift
                    elsif organization = 4
                        .c = 0
                    elsif organization = 5
                        .c = temporal_coupling * .w
                    else
                        .c = temporal_coupling * (1 - .w)
                    endif
                    .on = .c * .grid + (1 - .c) * .clock
                    if .last <> undefined
                        if .on < .last + 0.02
                            .on = .last + 0.02
                            guardCount += 1
                        endif
                    endif
                    eOn# [.i] = round (.on * fs) / fs
                    .last = eOn# [.i]
                    # own clock: the event, then a gap or an overlap
                    .len = if time_grid = 2 then source_dur else eDur# [.i] fi
                    .clock += .len * event_spacing * randomUniform (0.6, 1.6)
                endif
            endfor
        endfor
        # the first sound begins at 0
        .first = eOn# [1]
        for .i to evN
            .first = min (.first, eOn# [.i])
        endfor
        for .i to evN
            eOn# [.i] = eOn# [.i] - .first
        endfor
    endif
endproc

# The original rendering: Concatenate with overlap, in the order of the steps.
procedure renderSequential
    if spatial
        @spatialCopy: nSnd# [eNode# [1]], ePan# [1]
        result_id = spatialCopy.id
    else
        selectObject: nSnd# [eNode# [1]]
        result_id = Copy: "Result"
    endif
    overlapUsed# = zero# (maxE)
    .prev = eDur# [1]
    for .i from 2 to evN
        @nodeDistance: eNode# [.i - 1], eNode# [.i]
        .rel = max (0.01, nodeDistance.d)
        if overlap_mode = 1
            .factor = min (0.9, max (0.1, .rel * 0.4))
        else
            .factor = min (0.9, max (0.05, 0.6 / .rel))
        endif
        selectObject: result_id
        .total = Get total duration
        .span = if overlap_span = 1 then .total else .prev fi
        .ov = min (eDur# [.i] * .factor, 0.95 * min (.span, eDur# [.i]))
        .ov = round (.ov * fs) / fs
        overlapUsed# [.i] = .ov
        eOn# [.i] = .total - .ov
        # the list order decides the order of the sounds
        if spatial
            @spatialCopy: nSnd# [eNode# [.i]], ePan# [.i]
            .next = spatialCopy.id
        else
            selectObject: nSnd# [eNode# [.i]]
            .next = Copy: "Next"
        endif
        selectObject: result_id
        plusObject: .next
        if .ov > 0
            .new = Concatenate with overlap: .ov
        else
            .new = Concatenate
        endif
        removeObject: result_id, .next
        result_id = .new
        .prev = eDur# [.i]
    endfor
endproc

# Mixing by samples: every event is added to a silent buffer at its onset.
procedure renderPolyphonic
    .end = 0
    for .i to evN
        .end = max (.end, eOn# [.i] + eDur# [.i])
    endfor
    out_ch = if spatial then 2 else n_ch fi
    .n = ceiling (.end * fs - 1e-6)
    result_id = Create Sound from formula: "Result", out_ch, 0, .n / fs, fs, "0"
    for .i to evN
        selectObject: nSnd# [eNode# [.i]]
        .id = selected ("Sound")
        .nx = Get number of samples
        .shift = round (eOn# [.i] * fs)
        .fade = min (0.005 * fs, .nx / 4)
        .src$ = "object [" + string$ (.id) + ", " + (if n_ch = 1 then "1" else "row" fi) + ", col - " + string$ (.shift) + "]"
        .env$ = "min (1, min (col - " + string$ (.shift) + " - 0.5, " + string$ (.nx + .shift) + " - col + 0.5) / " + string$ (.fade) + ")"
        if spatial
            @twoChannels: .id, "col - " + string$ (.shift)
            .src$ = twoChannels.t$
        endif
        # the envelope is needed at both ends only; between them it is 1
        .qa = ceiling (.fade + 0.5)
        .qb = floor (.nx - .fade + 0.5)
        .from# = { 1, .qa, .qb + 1 }
        .to# = { .qa - 1, .qb, .nx }
        selectObject: result_id
        for .part to 3
            .t1 = (.shift + .from# [.part] - 1 + 0.1) / fs
            .t2 = min (.n, .shift + .to# [.part]) / fs
            if .to# [.part] >= .from# [.part] and .t2 > .t1
                .tail$ = .src$ + if .part = 2 then "" else " * " + .env$ fi
                if spatial
                    Formula (part): .t1, .t2, 1, 1, "self + " + string$ (eGain# [.i] * eLeft# [.i]) + " * " + .tail$
                    Formula (part): .t1, .t2, 2, 2, "self + " + string$ (eGain# [.i] * eRight# [.i]) + " * " + .tail$
                else
                    Formula (part): .t1, .t2, 1, out_ch, "self + " + string$ (eGain# [.i]) + " * " + .tail$
                endif
            endif
        endfor
    endfor
endproc

# ------------------------------------------------------------------------------
# Space: where the events are heard. Only the rendering uses it.
# ------------------------------------------------------------------------------

# Is anything placed at all, and along which trajectory? .lineages = the number
# of lineages that are heard (1 in Source-based mode). Needs n_ch.
procedure resolveSpace: .lineages
    pathName$# = { "Fixed", "Divergence", "Convergence", "Alternating", "Independent drift" }
    voice_spread = max (0, min (1, voice_spread))
    spaceNote$ = ""
    if output_mode = 3
        spatial = 1
    elsif output_mode = 2
        spatial = 0
        if formSpread > 0 or spatial_trajectory > 1
            spaceNote$ = "Preserve source channels: Voice_spread and Spatial_trajectory are not used"
        endif
    else
        spatial = voice_spread > 0 and n_ch <= 2
        if voice_spread > 0 and n_ch > 2
            spaceNote$ = "The " + string$ (n_ch) + " channels of the source are kept; Output_mode Stereo would fold them to two"
        endif
    endif
    if space_path = 0
        space_path = if .lineages = 1 then 5 else 1 fi
    endif
    if spatial and voice_spread = 0
        spaceNote$ = "Voice_spread is 0: everything is in the centre"
    elsif spatial and .lineages = 1 and space_path = 1
        spaceNote$ = "One lineage with a Fixed position stays in the centre"
    endif
    placeName$ = if spatial = 0 then "source" else if n_ch = 1 then "pan" else "balance" fi fi
endproc

# Positions of every lineage in every step (column 1 = step 0), -1 to 1.
# The random path of a lineage depends on the seed alone.
procedure spacePositions: .lineages, .k
    spacePos## = zero## (.lineages, .k + 1)
    random_initializeWithSeedUnsafelyButPredictably (random_seed + 1000003)
    for .v to .lineages
        .home = if .lineages > 1 then 2 * (.v - 1) / (.lineages - 1) - 1 else 0 fi
        .at = .home
        .speed = 0
        for .g from 0 to .k
            .u = if .k > 1 then max (0, .g - 1) / (.k - 1) else 1 fi
            .side = if .g mod 2 = 0 then -1 else 1 fi
            # one lineage goes from side to side
            .place = if .lineages = 1 then .side else .home fi
            if space_path = 1
                .x = .home
            elsif space_path = 2
                .x = .place * .u
            elsif space_path = 3
                .x = .place * (1 - .u)
            elsif space_path = 4
                # a lineage in the middle alternates too, half as wide
                .x = .side * if .lineages = 1 then 1 else if .home = 0 then 0.5 else .home fi fi
            else
                if .g > 0
                    .speed = 0.5 * .speed + randomUniform (-0.25, 0.25)
                    .at += .speed
                    if abs (.at) > 1
                        # turn around at the edge
                        .at = if .at > 0 then 2 - .at else -2 - .at fi
                        .speed = -.speed
                    endif
                endif
                .x = .at
            endif
            spacePos## [.v, .g + 1] = voice_spread * .x
        endfor
    endfor
endproc

# Gains of the two channels at position .x
procedure placeGains: .x
    if n_ch = 1
        # panning with equal power; the centre is the mono sound in both channels
        .l = sqrt (2) * cos ((1 + .x) * pi / 4)
        .r = sqrt (2) * sin ((1 + .x) * pi / 4)
    else
        # balance with equal power: up to 12 dB between the channels
        .weak = 10 ^ (-12 * abs (.x) / 20)
        .strong = sqrt (2 / (1 + .weak ^ 2))
        .l = .strong * if .x > 0 then .weak else 1 fi
        .r = .strong * if .x < 0 then .weak else 1 fi
    endif
endproc

procedure placeEvents
    eLeft# = zero# (maxE) + 1
    eRight# = zero# (maxE) + 1
    if spatial
        @spacePositions: n_voices, k_steps
        for .i to evN
            # the root belongs to all lineages
            ePan# [.i] = if eKind# [.i] = 1 and n_voices > 1 then 0 else spacePos## [eVoi# [.i], eSlot# [.i] + 1] fi
            @placeGains: ePan# [.i]
            eLeft# [.i] = placeGains.l
            eRight# [.i] = placeGains.r
        endfor
    endif
endproc

# The formula that gives row 1 and 2 of a stereo sound from Sound .id
procedure twoChannels: .id, .col$
    if n_ch <= 2
        .t$ = "object [" + string$ (.id) + ", " + if n_ch = 1 then "1" else "row" fi + ", " + .col$ + "]"
    else
        for .side to 2
            .s$ [.side] = "0"
            .n = 0
            for .c to n_ch
                if .c mod 2 = .side mod 2
                    .n += 1
                    .s$ [.side] = .s$ [.side] + " + object [" + string$ (.id) + ", " + string$ (.c) + ", " + .col$ + "]"
                endif
            endfor
            .s$ [.side] = "(" + .s$ [.side] + ") / " + string$ (.n)
        endfor
        .t$ = "(if row = 1 then " + .s$ [1] + " else " + .s$ [2] + " fi)"
    endif
endproc

# A stereo copy of Sound .snd at position .x
procedure spatialCopy: .snd, .x
    @placeGains: .x
    @twoChannels: .snd, "col"
    selectObject: .snd
    .rate = Get sampling frequency
    .nx = Get number of samples
    .id = Create Sound from formula: "Placed", 2, 0, .nx / .rate, .rate, "0"
    Formula: twoChannels.t$ + " * if row = 1 then " + string$ (placeGains.l) + " else " + string$ (placeGains.r) + " fi"
endproc

procedure spaceReport
    if spatial
        selectObject: result_id
        .a = Extract one channel: 1
        .l = Get root-mean-square: 0, 0
        selectObject: result_id
        .b = Extract one channel: 2
        .r = Get root-mean-square: 0, 0
        removeObject: .a, .b
        .t$ = "SPACE: stereo by " + placeName$ + " | " + pathName$# [space_path] + " | spread " + fixed$ (voice_spread, 2)
        if .l > 0 and .r > 0
            .t$ = .t$ + " | right channel " + fixed$ (20 * log10 (.r / .l), 1) + " dB against left"
        endif
        appendInfoLine: .t$
        if mix_gain < 1 and devMode = 1
            appendInfoLine: "  The result was turned down by ", fixed$ (-20 * log10 (mix_gain), 1), " dB to avoid clipping"
        endif
    else
        appendInfoLine: "SPACE: the channels of the source are kept (", n_ch, ")"
    endif
    if spaceNote$ <> ""
        appendInfoLine: "  ", spaceNote$
    endif
endproc

# Levels between events are kept. Only a mix that would clip is turned down,
# as a whole.
procedure protectLevel
    selectObject: result_id
    .peak = Get absolute extremum: 0, 0, "None"
    mix_gain = 1
    if .peak > 0.95
        mix_gain = 0.95 / .peak
        Formula: "self * " + string$ (mix_gain)
    endif
    mix_peak = .peak * mix_gain
endproc

# What the timeline contains: silence, solo, polyphony; audible distances.
procedure measureEvents
    vAud# = zero# (n_voices)
    vEv# = zero# (n_voices)
    .prevOf# = zero# (n_voices)
    streamAud = 0
    for .i to evN
        .v = eVoi# [.i]
        vEv# [.v] = vEv# [.v] + 1
        if .prevOf# [.v] > 0
            @nodeDistance: eNode# [.prevOf# [.v]], eNode# [.i]
            vAud# [.v] = vAud# [.v] + nodeDistance.d
        endif
        .prevOf# [.v] = .i
        if .i > 1
            @nodeDistance: eNode# [.i - 1], eNode# [.i]
            streamAud += nodeDistance.d
        endif
    endfor
    deepest = 1
    farthest = 1
    for .i to nn
        if nGen# [.i] > nGen# [deepest]
            deepest = .i
        endif
        if nRoot# [.i] > nRoot# [farthest]
            farthest = .i
        endif
    endfor
endproc

procedure sweep
    # share of the time with 0, 1, 2 ... events sounding
    .t# = zero# (2 * evN)
    for .i to evN
        .t# [2 * .i - 1] = eOn# [.i]
        .t# [2 * .i] = eOn# [.i] + eDur# [.i]
    endfor
    .t# = sort# (.t#)
    silent = 0
    solo = 0
    poly = 0
    mostVoices = 0
    for .q to 2 * evN - 1
        .len = .t# [.q + 1] - .t# [.q]
        if .len > 1e-9
            .mid = .t# [.q] + .len / 2
            .c = 0
            for .i to evN
                .c += eOn# [.i] <= .mid and eOn# [.i] + eDur# [.i] > .mid
            endfor
            mostVoices = max (mostVoices, .c)
            if .c = 0
                silent += .len
            elsif .c = 1
                solo += .len
            else
                poly += .len
            endif
        endif
    endfor
endproc

# ------------------------------------------------------------------------------
# Report
# ------------------------------------------------------------------------------

procedure pad: .t$, .w
    .r$ = .t$
    while length (.r$) < .w
        .r$ = " " + .r$
    endwhile
endproc

procedure cell: .x, .p, .w
    if .x = 0
        .t$ = "0"
    else
        .t$ = fixed$ (round (.x * 10 ^ .p) / 10 ^ .p, .p)
    endif
    @pad: .t$, .w
    line$ = line$ + pad.r$
endproc

procedure report
    @sweep
    appendInfoLine: ""
    appendInfoLine: "GENEALOGY (local change | accumulated change | distances in median units)"
    if engine = 2
        appendInfoLine: "st = change asked for, heard = change given by the rendered durations; formant = spectral scale"
    else
        appendInfoLine: "st = pitch change asked for, heard = pitch change measured from parent to child (- = no reliable pitch)"
    endif
    appendInfoLine: "node parent gen line step    st heard formant  dur |    st formant  dur |  local  root   cum  F0 (Hz)"
    for .i to nn
        line$ = ""
        @cell: .i, 0, 4
        @cell: nPar# [.i], 0, 7
        @cell: nGen# [.i], 0, 4
        @cell: nLin# [.i], 0, 5
        @cell: nSlot# [.i], 0, 5
        @cell: nLp# [.i], 2, 6
        if .i = 1 or nSt# [.i] = undefined
            line$ = line$ + "     -"
        else
            @cell: nSt# [.i], 2, 6
        endif
        @cell: nLf# [.i], 3, 8
        @cell: nLd# [.i], 2, 5
        line$ = line$ + " |"
        @cell: nCp# [.i], 2, 6
        @cell: nCf# [.i], 3, 8
        @cell: nCd# [.i], 2, 5
        line$ = line$ + " |"
        @cell: nLoc# [.i], 2, 7
        @cell: nRoot# [.i], 2, 6
        @cell: nCum# [.i], 2, 6
        if engine = 2
            @pad: "-", 9
            line$ = line$ + pad.r$
        else
            @cell: nF0# [.i], 1, 9
        endif
        appendInfoLine: line$
    endfor
    if devMode = 4
        appendInfoLine: "Memory: ", memCount# [1], " new descendants of ancestors, ", memCount# [2], " similar regions, ", memCount# [3], " returns, ", memCount# [4], " literal repeats"
    endif
    appendInfoLine: ""
    @compare
    if clampCount > 0
        appendInfoLine: "  ", clampCount, " changes were cut at the limits of accumulated change"
    endif
    appendInfoLine: ""
    @spaceReport
    if spatial
        for .v to n_voices
            .t$ = "  lineage " + string$ (.v) + " position:"
            for .i to evN
                if eVoi# [.i] = .v
                    line$ = ""
                    @cell: ePan# [.i], 2, 6
                    .t$ = .t$ + line$
                endif
            endfor
            appendInfoLine: .t$
        endfor
    endif
    appendInfoLine: ""
    appendInfoLine: "TIMELINE (onset, offset in s", if spatial then "; position, -1 = left, 1 = right" else "" fi, ")"
    for .i to evN
        line$ = ""
        @cell: .i, 0, 4
        line$ = line$ + "  voice " + string$ (eVoi# [.i]) + "  node"
        @cell: eNode# [.i], 0, 4
        @cell: eOn# [.i], 3, 9
        @cell: eOn# [.i] + eDur# [.i], 3, 9
        if spatial
            @cell: ePan# [.i], 2, 7
        endif
        line$ = line$ + "  " + kindName$# [eKind# [.i]]
        appendInfoLine: line$
    endfor
    appendInfoLine: "  silence ", fixed$ (silent, 2), " s, one event ", fixed$ (solo, 2), " s, several ", fixed$ (poly, 2), " s, at most ", mostVoices, " together"
    if organization = 1
        appendInfoLine: "  audible distance along the stream: ", fixed$ (streamAud, 2)
    endif
    if guardCount > 0
        appendInfoLine: "  ", guardCount, " onsets were moved to keep the order inside a voice"
    endif
    if mix_gain < 1
        appendInfoLine: "  The mix was turned down by ", fixed$ (-20 * log10 (mix_gain), 1), " dB to avoid clipping"
    endif
    appendInfoLine: ""
    if warnCount > 0
        appendInfoLine: "WARNINGS (", warnCount, ")"
        appendInfo: warn$
    else
        appendInfoLine: "No warnings."
    endif
    if keep_tables = 1
        appendInfoLine: "The node Sounds are removed at the end of the run, so the column sound_object of the table says removed."
    elsif keep_tables = 2
        appendInfoLine: "The node Sounds stay in the list; sound_object holds their IDs until you remove them."
    endif
    appendInfoLine: ""
    appendInfoLine: "Created: ", final_name$, " (", fixed$ (final_duration, 2), " s, ", fixed$ (final_duration / source_dur, 1), " x the source)"
endproc

# Wanted against achieved, for the two objectives and the other lineages.
# An objective counts as met only if the numbers say so.
procedure compare
    .tol = max (0.25, calFloor)
    appendInfoLine: "OBJECTIVES (median units, tolerance ", fixed$ (.tol, 2), ")"
    conflicts = 0
    vRootMiss# = zero# (n_voices)
    for .v to n_voices
        .dev = vSpent# [.v] - vBudget# [.v]
        .budgetOk = abs (.dev) <= .tol + 0.1 * vBudget# [.v]
        .aim$ = ""
        .got$ = ""
        .sepAim$ = ""
        .sep$ = ""
        .n = 0
        .miss = 0
        .far = 0
        .held = 0
        .sepN = 0
        for .i to evN
            if eVoi# [.i] = .v and eKind# [.i] <> 1
                .n += 1
                .r = nRoot# [eNode# [.i]]
                .a = eAim# [.i]
                if eKind# [.i] = 3 or eKind# [.i] = 4
                    # memory chose this sound; no aim applies
                    @pad: "-", 5
                    .aim$ = .aim$ + pad.r$
                else
                    line$ = ""
                    @cell: .a, 1, 5
                    .aim$ = .aim$ + line$
                    .e = if trajectory = 1 or trajectory = 5 then max (0, .r - .a) else abs (.r - .a) fi
                    .miss += .e
                    .far += .e > .tol
                endif
                line$ = ""
                @cell: .r, 1, 5
                .got$ = .got$ + line$
                line$ = ""
                @cell: eSepAim# [.i], 1, 5
                .sepAim$ = .sepAim$ + line$
                if eOthers# [.i] > 0
                    .sepN += 1
                    line$ = ""
                    @cell: eSep# [.i], 1, 5
                else
                    @pad: "-", 5
                    line$ = pad.r$
                endif
                .sep$ = .sep$ + line$
                .held += eKind# [.i] = 5
            endif
        endfor
        vRootMiss# [.v] = .miss / max (1, .n)
        .rootOk = .far <= 0.2 * .n
        appendInfoLine: "  lineage ", .v, " budget: requested ", fixed$ (vBudget# [.v], 2), ", spent ", fixed$ (vSpent# [.v], 2), ", deviation ", fixed$ (.dev, 2), if .budgetOk then " - met" else " - NOT met" fi, "; audible along the voice ", fixed$ (vAud# [.v], 2)
        appendInfoLine: "    root ", if trajectory = 1 or trajectory = 5 then "limit" else "aim  " fi, .aim$
        appendInfoLine: "    root got  ", .got$, if .rootOk then "  - met" else "  - NOT met, " + string$ (.far) + " of " + string$ (.n) + " steps outside" fi
        if .sepN > 0
            if lineage_relation > 1
                appendInfoLine: "    from others, aim", .sepAim$
            endif
            appendInfoLine: "    from others, got", .sep$
        endif
        if .held > 0
            appendInfoLine: "    held (sound kept on purpose): ", .held, " of ", .n, " steps"
        endif
        if .budgetOk = 0 or .rootOk = 0
            conflicts += 1
            .t$ = "Lineage " + string$ (.v) + ": "
            if .budgetOk = 0 and .rootOk = 0
                .t$ = .t$ + "neither the budget nor the root trajectory was achieved"
            elsif .budgetOk = 0
                .t$ = .t$ + "the root trajectory was kept and the budget was not"
            else
                .t$ = .t$ + "the budget was kept and the root trajectory was not"
            endif
            .t$ = .t$ + " (priority: " + priorityName$# [priority] + ")"
            @addWarning: .t$
            if engine = 2 and vAtRange# [.v] + vAtLimit# [.v] > 0
                .t$ = "Lineage " + string$ (.v) + ", reason: varispeed has only one parameter, and it was at the largest change of one step (" + string$ (pitch_range_st) + " st) in "
                .t$ = .t$ + string$ (vAtRange# [.v]) + " steps and at the limit of accumulated change in " + string$ (vAtLimit# [.v]) + " steps"
                @addWarning: .t$
            endif
        endif
    endfor
    if (trajectory = 5 and calOffset > 0.5) or (trajectory = 1 and calOffset > depthMax)
        @addWarning: if engine = 2 then "The smallest change of speed" else "Resynthesis alone" fi + " moves this Sound " + fixed$ (calOffset, 2) + " units, more than the root limit: only the unchanged source can stay inside"
    endif
    if pitchOff > 0
        @addWarning: string$ (pitchOff) + " steps could not change the pitch, because the sound to be transformed had no reliable pitch"
    endif
    .lost = 0
    for .i from 2 to nn
        if abs (nLp# [.i]) > 0.1 and nSt# [.i] <> undefined
            .lost += abs (nSt# [.i] - nLp# [.i]) > 0.5
        endif
    endfor
    if .lost > 0
        @addWarning: string$ (.lost) + " nodes have a measured pitch change more than 0.5 st away from the one asked for (see st and heard)"
    endif
    appendInfoLine: "  Farthest from the root: node ", farthest, " at ", fixed$ (nRoot# [farthest], 2)
endproc

procedure makeTables
    .t = Create Table with column names: source_name$ + "_nodes", nn, "node parent root generation lineage step sound_object duration f0 local_st measured_st local_formant local_duration cum_st cum_formant cum_duration local_distance root_distance cum_distance wanted root_aim valid engine"
    for .i to nn
        Set numeric value: .i, "node", .i
        Set numeric value: .i, "parent", nPar# [.i]
        Set numeric value: .i, "root", 1
        Set numeric value: .i, "generation", nGen# [.i]
        Set numeric value: .i, "lineage", nLin# [.i]
        Set numeric value: .i, "step", nSlot# [.i]
        # the source always exists; the other nodes only if they are kept
        Set string value: .i, "sound_object", if .i = 1 or keep_tables = 2 then string$ (nSnd# [.i]) else "removed" fi
        Set numeric value: .i, "duration", nDur# [.i]
        Set numeric value: .i, "f0", if engine = 2 then undefined else nF0# [.i] fi
        Set numeric value: .i, "local_st", nLp# [.i]
        Set numeric value: .i, "measured_st", if .i = 1 then undefined else nSt# [.i] fi
        Set numeric value: .i, "local_formant", nLf# [.i]
        Set numeric value: .i, "local_duration", nLd# [.i]
        Set numeric value: .i, "cum_st", nCp# [.i]
        Set numeric value: .i, "cum_formant", nCf# [.i]
        Set numeric value: .i, "cum_duration", nCd# [.i]
        Set numeric value: .i, "local_distance", nLoc# [.i]
        Set numeric value: .i, "root_distance", nRoot# [.i]
        Set numeric value: .i, "cum_distance", nCum# [.i]
        Set numeric value: .i, "wanted", nWant# [.i]
        Set numeric value: .i, "root_aim", nAim# [.i]
        Set numeric value: .i, "valid", nVal# [.i]
        Set string value: .i, "engine", if engine = 2 then "varispeed" else "PSOLA" fi
    endfor
    .t = Create Table with column names: source_name$ + "_events", evN, "event voice node step kind onset offset duration gain pan wanted achieved root_aim root_distance others_aim others_distance placement gain_left gain_right"
    for .i to evN
        Set numeric value: .i, "event", .i
        Set numeric value: .i, "voice", eVoi# [.i]
        Set numeric value: .i, "node", eNode# [.i]
        Set numeric value: .i, "step", eSlot# [.i]
        Set string value: .i, "kind", kindName$# [eKind# [.i]]
        Set numeric value: .i, "onset", eOn# [.i]
        Set numeric value: .i, "offset", eOn# [.i] + eDur# [.i]
        Set numeric value: .i, "duration", eDur# [.i]
        Set numeric value: .i, "gain", eGain# [.i] * mix_gain
        Set numeric value: .i, "pan", ePan# [.i]
        Set numeric value: .i, "wanted", eWant# [.i]
        Set numeric value: .i, "achieved", eGot# [.i]
        Set numeric value: .i, "root_aim", eAim# [.i]
        Set numeric value: .i, "root_distance", nRoot# [eNode# [.i]]
        Set numeric value: .i, "others_aim", eSepAim# [.i]
        Set numeric value: .i, "others_distance", if eOthers# [.i] > 0 then eSep# [.i] else undefined fi
        # gains that were really used, the final gain of the mix included
        Set string value: .i, "placement", placeName$
        Set numeric value: .i, "gain_left", if spatial then eGain# [.i] * eLeft# [.i] * mix_gain else undefined fi
        Set numeric value: .i, "gain_right", if spatial then eGain# [.i] * eRight# [.i] * mix_gain else undefined fi
    endfor
endproc

# ==============================================================================
# FIGURE OF THE RECURSIVE MODES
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

procedure voiceColour: .v, .a
    .r# = { 0.20, 0.85, 0.20, 0.60 }
    .g# = { 0.45, 0.35, 0.60, 0.35 }
    .b# = { 0.75, 0.15, 0.35, 0.70 }
    .c$ = "{" + fixed$ (.r# [.v] * .a + 1 - .a, 2) + ", " + fixed$ (.g# [.v] * .a + 1 - .a, 2) + ", " + fixed$ (.b# [.v] * .a + 1 - .a, 2) + "}"
endproc

procedure stepMarks
    @tick: k_steps, 8
    Colour: "Black"
    Marks bottom every: 1, max (1, tick.s), "yes", "yes", "no"
endproc

procedure sideMarks: .d, .n
    @tick: .d, .n
    Colour: "Black"
    Marks left every: 1, tick.s, "yes", "yes", "no"
endproc

# Two main directions of the nodes in the calibrated feature space
procedure mainAxes
    pcX# = zero# (nn)
    pcY# = zero# (nn)
    pcShare = 0
    .x## = zero## (nn, n_dim)
    .total = 0
    for .k to n_dim
        .m = 0
        for .i to nn
            .m += nZ## [.i, .k] / nn
        endfor
        for .i to nn
            .x## [.i, .k] = nZ## [.i, .k] - .m
            .total += .x## [.i, .k] ^ 2
        endfor
    endfor
    if .total > 1e-12
        .t## = transpose## (.x##)
        for .axis to 2
            # power iteration on the nodes
            .u# = zero# (nn)
            for .i to nn
                .u# [.i] = sin (.i * 1.7 + .axis)
            endfor
            for .it to 60
                .w# = mul# (.x##, mul# (.t##, .u#))
                if .axis = 2
                    .w# = .w# - .first# * sum (.w# * .first#)
                endif
                .len = sqrt (sum (.w# * .w#))
                if .len > 1e-12
                    .u# = .w# / .len
                endif
            endfor
            .p# = mul# (.t##, .u#)
            .sv = sqrt (sum (.p# * .p#))
            if .len <= 1e-12
                .sv = 0
            endif
            pcShare += .sv ^ 2 / .total
            if .axis = 1
                .first# = .u#
                pcX# = .u# * (.sv / calMedian)
            else
                pcY# = .u# * (.sv / calMedian)
            endif
        endfor
    endif
endproc

procedure drawRecursive
    .l = 0.6
    .r = 7.7
    .right = k_steps + 0.5
    Erase all
    Solid line
    Line width: 1
    @area: 0, 8, 0.05, 0.38, 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##GESTURAL ACCUMULATOR##"
    @plain: source_name$ + "  |  " + presetName$ + "  |  " + modeName$# [devMode] + "  |  " + if engine = 2 then "Varispeed, " else "" fi + inheritName$# [inherit] + "  |  Root: " + trajName$# [trajectory] + "  |  Time: " + orgName$# [organization]
    @area: 0, 8, 0.38, 0.58, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.5, "half", plain.r$

    # ---- 1. genealogy ----
    .x2 = 4.90
    @caption: .l, .x2, 0.88, "##Genealogy##   line = descent, number = node, ring = sound held; row = lineage"
    @area: .l, .x2, 0.88, 2.28, -0.5, .right, n_voices + 0.6, 0.4
    @background: -0.5, .right, n_voices + 0.6, 0.4
    # small vertical offsets keep several children of one node apart
    gY# = zero# (nn)
    for .i to nn
        gY# [.i] = nLin# [.i]
    endfor
    for .i from 2 to nn
        .p = nPar# [.i]
        @voiceColour: nLin# [.i], 1
        Colour: voiceColour.c$
        Line width: 1.5
        if nLin# [.p] = nLin# [.i] and nSlot# [.i] - nSlot# [.p] > 1
            # descent from an earlier ancestor: an arch over the nodes between
            .h = min (0.42, 0.14 + 0.05 * (nSlot# [.i] - nSlot# [.p]))
            .xa = nSlot# [.p]
            .ya = gY# [.p]
            for .q to 16
                .xb = nSlot# [.p] + (nSlot# [.i] - nSlot# [.p]) * .q / 16
                .yb = gY# [.i] - .h * sin (pi * .q / 16)
                Draw line: .xa, .ya, .xb, .yb
                .xa = .xb
                .ya = .yb
            endfor
        else
            Draw line: nSlot# [.p], gY# [.p], nSlot# [.i], gY# [.i]
        endif
    endfor
    Line width: 1
    .u = (.right + 0.5) / (.x2 - .l)
    .small = if k_steps > 16 then 0.6 else 1 fi
    for .i to nn
        @voiceColour: nLin# [.i], if nVal# [.i] then 0.35 else 0.05 fi
        Paint circle (mm): if .i = 1 then "{0.80, 0.80, 0.80}" else voiceColour.c$ fi, nSlot# [.i], gY# [.i], 1.9 * .small
        Colour: "Black"
        if k_steps <= 24
            Text special: nSlot# [.i], "centre", gY# [.i], "half", "Helvetica", if k_steps > 16 then 5 else 6 fi, "0", string$ (.i)
        endif
    endfor
    # rings: the present sound was held in this step
    for .i to evN
        if eKind# [.i] >= 5
            @voiceColour: eVoi# [.i], 1
            Colour: voiceColour.c$
            Draw circle (mm): eSlot# [.i], eVoi# [.i], 1.6 * .small
        endif
    endfor
    @area: .l, .x2, 0.88, 2.28, -0.5, .right, n_voices + 0.6, 0.4
    @stepMarks
    for .v to n_voices
        One mark left: .v, "yes", "yes", "no", ""
    endfor
    Text left: "yes", "Lineage"
    @area: .l, .x2, 0.88, 2.28, 0, 1, 0, 1
    Draw inner box

    # ---- 2. feature space ----
    @mainAxes
    .x1 = 5.45
    @caption: .x1, .r, 0.88, "##Feature space##   MFCC, PCA (" + string$ (round (100 * pcShare)) + "\%  of variance)"
    .big = 0.3
    for .i to nn
        .big = max (.big, abs (pcX# [.i]), abs (pcY# [.i]))
    endfor
    .hy = .big * 1.15
    .hx = .hy * (.r - .x1) / 1.40
    @area: .x1, .r, 0.88, 2.28, -.hx, .hx, -.hy, .hy
    @background: -.hx, .hx, -.hy, .hy
    for .i from 2 to nn
        @voiceColour: nLin# [.i], 0.6
        Colour: voiceColour.c$
        Draw line: pcX# [nPar# [.i]], pcY# [nPar# [.i]], pcX# [.i], pcY# [.i]
    endfor
    for .i from 2 to nn
        @voiceColour: nLin# [.i], 0.3 + 0.7 * nSlot# [.i] / k_steps
        Paint circle (mm): voiceColour.c$, pcX# [.i], pcY# [.i], 0.8
    endfor
    Paint circle (mm): "Black", pcX# [1], pcY# [1], 1.1
    @area: .x1, .r, 0.88, 2.28, 0, 1, 0, 1
    Draw inner box
    Text bottom: "no", "black = root, darker = later, median units"

    # ---- 3. budget ----
    .top = 0.5
    for .v to n_voices
        .top = max (.top, vBudget# [.v], vSpent# [.v])
    endfor
    .top = .top * 1.1
    @caption: .l, 3.85, 2.98, "##Budget##   spent (line) and requested (dotted)"
    @area: .l, 3.85, 2.98, 4.28, 0, .right, 0, .top
    @background: 0, .right, 0, .top
    for .v to n_voices
        @voiceColour: .v, 1
        Colour: voiceColour.c$
        Dotted line
        .xa = vStart# [.v]
        .ya = 0
        for .q to 24
            @pace: .q / 24
            .xb = vStart# [.v] + vSlots# [.v] * .q / 24
            .yb = vBudget# [.v] * pace.h
            Draw line: .xa, .ya, .xb, .yb
            .xa = .xb
            .ya = .yb
        endfor
        Solid line
        Line width: 1.5
        .xa = vStart# [.v]
        .ya = 0
        # by events, so that a held sound shows as a flat step
        for .i to evN
            if eVoi# [.i] = .v and eSlot# [.i] > 0
                .yb = .ya
                if eKind# [.i] = 2
                    .yb = .ya + nLoc# [eNode# [.i]]
                endif
                Draw line: .xa, .ya, eSlot# [.i], .yb
                if eKind# [.i] = 2
                    Paint circle (mm): voiceColour.c$, eSlot# [.i], .yb, 0.7
                endif
                .xa = eSlot# [.i]
                .ya = .yb
            endif
        endfor
        Line width: 1
    endfor
    @area: .l, 3.85, 2.98, 4.28, 0, .right, 0, .top
    @stepMarks
    @sideMarks: .top, 4
    Text left: "yes", "Median units"
    @area: .l, 3.85, 2.98, 4.28, 0, 1, 0, 1
    Draw inner box

    # ---- 4. root and local distance ----
    .top = 0.5
    for .i to nn
        .top = max (.top, nRoot# [.i], nLoc# [.i])
        if trajectory > 1
            .top = max (.top, nAim# [.i])
        endif
    endfor
    .top = .top * 1.1
    @caption: 4.45, .r, 2.98, "##Distance##   root (line), local (bars), root " + if trajectory = 1 or trajectory = 5 then "limit" else "aim" fi + " (grey)"
    @area: 4.45, .r, 2.98, 4.28, 0, .right, 0, .top
    @background: 0, .right, 0, .top
    .wd = 0.7 / n_voices
    for .i from 2 to nn
        @voiceColour: nLin# [.i], 0.35
        .xa = nSlot# [.i] - 0.35 + (nLin# [.i] - 1) * .wd
        Paint rectangle: voiceColour.c$, .xa, .xa + .wd, 0, nLoc# [.i]
    endfor
    Colour: "{0.55, 0.55, 0.55}"
    Dashed line
    .xa = 0
    @rootAim: 0
    .ya = rootAim.r
    for .q to 48
        @rootAim: .q / 48
        Draw line: .xa, min (.top, .ya), k_steps * .q / 48, min (.top, rootAim.r)
        .xa = k_steps * .q / 48
        .ya = rootAim.r
    endfor
    Solid line
    Line width: 1.5
    # what is heard, step by step
    for .v to n_voices
        @voiceColour: .v, 1
        Colour: voiceColour.c$
        .xa = vStart# [.v]
        .ya = undefined
        for .i to evN
            if eVoi# [.i] = .v and eSlot# [.i] > 0
                .e = eNode# [.i]
                if .ya = undefined
                    .ya = if eKind# [.i] = 2 then nRoot# [nPar# [.e]] else nRoot# [.e] fi
                endif
                Draw line: .xa, .ya, eSlot# [.i], nRoot# [.e]
                Paint circle (mm): voiceColour.c$, eSlot# [.i], nRoot# [.e], 0.7
                .xa = eSlot# [.i]
                .ya = nRoot# [.e]
            endif
        endfor
    endfor
    Line width: 1
    @area: 4.45, .r, 2.98, 4.28, 0, .right, 0, .top
    @stepMarks
    @sideMarks: .top, 4
    @area: 4.45, .r, 2.98, 4.28, 0, 1, 0, 1
    Draw inner box

    # ---- 5. inheritance ----
    .name$# = { "##Pitch## (st)", "##Formant## (ratio)", "##Duration## (ratio)" }
    if engine = 2
        .name$# = { "##Pitch## (st)", "##Spectral scale##, follows pitch", "##Duration## (ratio), follows pitch" }
    endif
    for .m to 3
        .x1 = 0.60 + (.m - 1) * 2.45
        .x2 = .x1 + 2.20
        .rest = if .m = 1 then 0 else 1 fi
        .lo = .rest - if .m = 1 then 0.5 else 0.05 fi
        .hi = .rest + if .m = 1 then 0.5 else 0.05 fi
        for .i to nn
            @paramOf: .m, .i
            .lo = min (.lo, paramOf.c, paramOf.l)
            .hi = max (.hi, paramOf.c, paramOf.l)
        endfor
        .pad = 0.08 * (.hi - .lo)
        .lo = .lo - .pad
        .hi = .hi + .pad
        @caption: .x1, .x2, 4.98, .name$# [.m] + if .m = 1 then "   line = accumulated, bars = local" else "" fi
        @area: .x1, .x2, 4.98, 5.88, 0, .right, .lo, .hi
        @background: 0, .right, .lo, .hi
        for .i from 2 to nn
            @paramOf: .m, .i
            @voiceColour: nLin# [.i], 0.35
            .xa = nSlot# [.i] - 0.35 + (nLin# [.i] - 1) * .wd
            Paint rectangle: voiceColour.c$, .xa, .xa + .wd, min (.rest, paramOf.l), max (.rest, paramOf.l)
        endfor
        Colour: "{0.70, 0.70, 0.70}"
        Draw line: 0, .rest, .right, .rest
        Line width: 1.5
        for .i from 2 to nn
            @paramOf: .m, nPar# [.i]
            .ya = paramOf.c
            @paramOf: .m, .i
            @voiceColour: nLin# [.i], 1
            Colour: voiceColour.c$
            Draw line: nSlot# [nPar# [.i]], .ya, nSlot# [.i], paramOf.c
        endfor
        Line width: 1
        @area: .x1, .x2, 4.98, 5.88, 0, .right, .lo, .hi
        @stepMarks
        @sideMarks: .hi - .lo, 4
        @area: .x1, .x2, 4.98, 5.88, 0, 1, 0, 1
        Draw inner box
    endfor

    # ---- 6. timeline ----
    .end = final_duration
    # a stereo result gets one more band, and everything below moves down
    .down = if spatial then 0.90 else 0 fi
    @caption: .l, .r, 6.50, "##Timeline##   when each node is heard; dotted edge = a sound heard before; row = voice" + if spatial then "; band below = position, " + pathName$# [space_path] + ", spread " + fixed$ (voice_spread, 2) else "" fi
    @area: .l, .r, 6.50, 7.50, 0, .end, n_voices + 0.5, 0.5
    @background: 0, .end, n_voices + 0.5, 0.5
    for .i to evN
        .v = eVoi# [.i]
        # neighbours alternate a little in height, so overlaps can be seen
        .up = if organization = 1 or n_voices < 3 then 0.36 else 0.32 fi
        .off = if eSlot# [.i] mod 2 = 0 then -0.06 else 0.06 fi
        @voiceColour: .v, if eKind# [.i] = 1 then 0.25 else 0.35 + 0.35 * min (1, nRoot# [eNode# [.i]] / max (0.5, nRoot# [farthest])) fi
        Paint rectangle: voiceColour.c$, eOn# [.i], min (.end, eOn# [.i] + eDur# [.i]), .v + .off + .up, .v + .off - .up
        @voiceColour: .v, 1
        Colour: voiceColour.c$
        if eKind# [.i] >= 3
            Dotted line
            Line width: 2
        endif
        Draw rectangle: eOn# [.i], min (.end, eOn# [.i] + eDur# [.i]), .v + .off + .up, .v + .off - .up
        Solid line
        Line width: 1
    endfor
    Colour: "Black"
    if evN <= 60
        for .i to evN
            .off = if eSlot# [.i] mod 2 = 0 then -0.06 else 0.06 fi
            if eDur# [.i] > .end / 90
                Text special: eOn# [.i] + 0.004 * .end, "left", eVoi# [.i] + .off, "half", "Helvetica", 6, "0", string$ (eNode# [.i])
            endif
        endfor
    endif
    @area: .l, .r, 6.50, 7.50, 0, .end, n_voices + 0.5, 0.5
    for .v to n_voices
        One mark left: .v, "yes", "yes", "no", ""
    endfor
    Text left: "yes", "Voice"
    @area: .l, .r, 6.50, 7.50, 0, 1, 0, 1
    Draw inner box

    if spatial
        # ---- 6b. position ----
        @area: .l, .r, 7.55, 8.30, 0, .end, 1.15, -1.15
        @background: 0, .end, 1.15, -1.15
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, .end, 0
        for .v to n_voices
            @voiceColour: .v, 0.45
            Colour: voiceColour.c$
            Line width: 1
            .xa = undefined
            for .i to evN
                if eVoi# [.i] = .v
                    if .xa <> undefined
                        Draw line: .xa, .ya, eOn# [.i], ePan# [.i]
                    endif
                    .xa = eOn# [.i]
                    .ya = ePan# [.i]
                endif
            endfor
        endfor
        Line width: 3
        for .i to evN
            @voiceColour: eVoi# [.i], 1
            Colour: voiceColour.c$
            Draw line: eOn# [.i], ePan# [.i], min (.end, eOn# [.i] + eDur# [.i]), ePan# [.i]
        endfor
        Line width: 1
        Colour: "Black"
        One mark left: -1, "no", "yes", "no", "L"
        One mark left: 0, "no", "yes", "no", "C"
        One mark left: 1, "no", "yes", "no", "R"
        @area: .l, .r, 7.55, 8.30, 0, 1, 0, 1
        Draw inner box
    endif

    # ---- 7. result ----
    selectObject: result_id
    .nc = Get number of channels
    if spatial
        .w = Copy: "wave"
    elsif .nc > 1
        .w = Convert to mono
    else
        .w = Copy: "wave"
    endif
    .m = Get absolute extremum: 0, 0, "None"
    .m = if .m > 0 then .m * 1.05 else 1 fi
    Font size: 7
    if spatial
        # left above, right below
        for .c to 2
            selectObject: .w
            .one = Extract one channel: .c
            Select inner viewport: .l, .r, 8.35 + (.c - 1) * 0.35, 8.70 + (.c - 1) * 0.35
            Colour: "{0.20, 0.50, 0.80}"
            Draw: 0, 0, -.m, .m, "no", "Curve"
            removeObject: .one
        endfor
        @area: .l, .r, 8.35, 9.05, 0, 1, 0, 1
        Colour: "Black"
        One mark left: 0.75, "no", "yes", "no", "L"
        One mark left: 0.25, "no", "yes", "no", "R"
    else
        Select inner viewport: .l, .r, 7.55, 8.15
        Colour: "{0.20, 0.50, 0.80}"
        Draw: 0, 0, -.m, .m, "no", "Curve"
    endif
    removeObject: .w
    @area: .l, .r, 7.55 + if spatial then 0.80 else 0 fi, 8.15 + .down, 0, .end, -1, 1
    @tick: .end, 9
    Colour: "Black"
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
    @area: .l, .r, 7.55 + if spatial then 0.80 else 0 fi, 8.15 + .down, 0, 1, 0, 1
    Draw inner box

    # ---- 8. summary ----
    @area: .l, .r, 8.75 + .down, 9.45 + .down, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    .spent$ = ""
    for .v to n_voices
        .spent$ = .spent$ + if .v > 1 then ",  " else "" fi + fixed$ (vSpent# [.v], 1) + " of " + fixed$ (vBudget# [.v], 1)
    endfor
    Font size: 7
    Select inner viewport: .l, .r, 8.75 + .down, 9.45 + .down
    Axes: 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.015, "left", 0.80, "half", "##" + string$ (nn) + " nodes, " + string$ (evN) + " events, " + string$ (n_voices) + " voice(s)##  |  Budget spent per lineage: " + .spent$ + "  |  Farthest from root: " + fixed$ (nRoot# [farthest], 2) + "  |  " + string$ (heldCount) + " held"
    Text: 0.015, "left", 0.50, "half", "Silence " + fixed$ (silent, 2) + " s, one event " + fixed$ (solo, 2) + " s, several " + fixed$ (poly, 2) + " s, at most " + string$ (mostVoices) + " together  |  Priority: " + priorityName$# [priority] + "  |  " + fixed$ (source_dur, 2) + " s to " + fixed$ (final_duration, 2) + " s  |  Pacing: " + paceName$# [pacing_curve]
    Text: 0.015, "left", 0.20, "half", "Identity " + fixed$ (identity_preservation, 2) + "  |  Mutation: " + if engine = 2 then "speed, " + directionName$# [varispeed_direction] else policyName$# [mutation_policy] fi + if mutation_policy = 1 and engine = 1 then " " + fixed$ (mutation_independence, 2) else "" fi + if devMode = 4 then "  |  Memory " + fixed$ (memory_strength, 2) + " (" + memName$# [memory_operation] + ")" else "" fi + "  |  Smallest meaningful distance " + fixed$ (calFloor, 2) + "  |  " + string$ (warnCount) + " warning(s)  |  Seed " + string$ (random_seed)
    @area: .l, .r, 8.75 + .down, 9.45 + .down, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 10
    Select outer viewport: 0, 8, 0, 9.60 + .down
endproc

procedure paramOf: .m, .i
    if .m = 1
        .l = nLp# [.i]
        .c = nCp# [.i]
    elsif .m = 2
        .l = nLf# [.i]
        .c = nCf# [.i]
    else
        .l = nLd# [.i]
        .c = nCd# [.i]
    endif
endproc
