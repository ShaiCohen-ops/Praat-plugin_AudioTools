# ============================================================
# Praat AudioTools - Gestural_Lineage_Composer.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.3.0 (2026)
#   v2.3.0: the reconstructed Sounds of all iterations (and the layouts of All
#   four) are joined into one Sound, name_Preset_Concatenated, which is played
#   and selected at the end. New panel F shows it with its real boundaries.
#   Panel E is more compact, so that A-F fit the 12 inch Picture window. The
#   analysis engine is unchanged (2.2.0).
#   v2.2.0: iterative relational composition. Iterations and a sequence of
#   presets: the Sound made by one iteration is the input of the next, analysed
#   from the beginning. Seven iterative presets; duration policies; iteration
#   table, provenance trace and overview. One iteration works as before. New
#   Timing option "As preset" (default); Compact now always joins.
#   v2.1.4: layout in time is a stage of its own, after the choice of gestures.
#   New Timing (compact, original, expanded, rearticulated, or all four from
#   one analysis) and Target duration; audio is never stretched. The order test
#   is off by default (new Order test box; Strict switches it on): the path is
#   the same with and without it, and most of the running time was the test
#   (strict chains always run it: they choose their lineage by it).
#   Montage and branches can now have silences between different paths.
#   v2.1.3 (seventh review): Gesture windows no longer skip generations (finer
#   window grid, links counted per distinct gesture). Automatic phrases: a few
#   short pauses no longer merge the recording, clear pauses win over the
#   automatic minimum length, stationary sound is not cut, and boundaries set
#   only by length are named so. Presets have distinct roles: Gradual Evolution
#   = cumulative change of the gesture itself (new Evolve toward option),
#   Distant Relatives = links far apart in time, also for phrases (new setting
#   Min time apart). A direction nothing follows gives a continuity path (was a
#   single gesture, or no Sound for phrases). Additional paths are reported as
#   not tested. The order test cuts its shuffles in pauses. TextGrid tier and
#   Phrase TextGrid now take effect (renamed Phrase tier and Make phrase
#   textgrid). Advanced settings on two pages.
#   v2.1.2 (sixth review): phrase durations are measured over the sounding
#   range only - leading or trailing silence no longer forces a cut.
#   v2.1.1 (fifth review): pause threshold never below the silence floor;
#   equal pauses are not mistaken for articulation; identical phrases
#   (distance 0) link; a one-phrase result is not reported as a path;
#   STUMPY required only for strict chains; Surrogates = 0 reported as
#   not tested; a fallback to gesture windows is marked in the name.
#   v2.1: phrase-aware analysis. Analysis unit = Gesture windows (v2.0,
#   unchanged), Phrases (automatic) or Phrases (TextGrid). Automatic phrases
#   adapt Sonic Syntax's pause evidence and add acoustic-change boundaries
#   (texture novelty incl. spectral flux) for continuous material; phrases
#   are compared on contours resampled to a shared grid, with duration and
#   pauses kept; the same evolution-path search composes them; the order is
#   tested against permutations of the same phrases.
#   v2.0 (fourth review - redesign of the selection and composition stage):
#   strict time series chains rarely form in real recordings, and one
#   feature does not carry a gesture's identity. The default engine now
#   builds the best EVOLUTION PATH through the relations found in the
#   recording: windows matched on all three features (or one), linked to
#   their mutual k nearest neighbours in time order (k = 1 is a chain
#   link), and the path is chosen exactly for continuity and steady change
#   toward a direction (Evolve toward). A path is always built; its order
#   is tested against time-shuffled versions. The v1 strict chains remain
#   (Advanced settings: Engine).
#   v1.0.2 (third review): structural evolution (contour) and acoustic
#   evolution (sound) are named separately; a sound change is named by its
#   strength and labelled confirmed or tentative by its chance test; Gradual
#   Evolution with Strict off may choose a lineage for its sound change even
#   when the lineage itself is not beyond chance (reported as Exploratory).
#   v1.0.1 (after external review): the chance test can now say "insufficient
#   data" when a Sound has too few block orders to reach p <= 0.05 (it used
#   to report "weak"); results are significant / exploratory / insufficient;
#   engine errors stop the script instead of returning the source unchanged.
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Gestural Lineage Composer - composing with the evolutionary relations
#   inside one recording.
#
#   Evolution path (default engine): the recording is cut into gestures (all
#   windows of Window_s, or phrases). Two gestures are linked when each is
#   among the other's nearest relatives, in time order. The best path through
#   the links is found exactly. Evolve toward sets what it follows: a change of
#   sound (brighter, softer ...), Continuity only, or Cumulative change (every
#   step small, the distance from the first gesture growing).
#
#   Presets:
#     Hidden Recurrences  short gestures that return, close links, continuity
#     Gradual Evolution   cumulative change: small steps, a distant end
#     Distant Relatives   linked gestures at least 20% of the recording apart
#     Branching Memory    further paths leave the main path at a shared gesture
#     Sparse Lineage      a path with part of its original distances as silence
#   Iterative presets:
#     Recursive Relatives     DR x 4
#     Recursive Condensation  HR x 4, compact
#     Evolving Identity       GE x 4, original timing, duration of the first
#     From Memory to Form     DR+M, HR+M, GE, GE
#     Recursive Branching     BM, DR+M, GE
#     Temporal Metamorphosis  DR compact, original, rearticulated by relation,
#                             expanded
#     Iterative Sparseness    SL x 3, rearticulated by relation, source duration
#
#   Timing (which gestures and how they lie in time are separate choices):
#     Compact         gestures joined (Sparse Lineage: 25% of the original
#                     silences)
#     Original timing the source time between the gestures: one path keeps
#                     the time structure of the recording; in a montage every
#                     path keeps its own pace
#     Expanded timing the same silences doubled
#     Rearticulated   a new rhythm (Advanced settings): a regular pulse,
#                     accelerating, slowing, or longer silence where neighbours
#                     resemble each other less
#     All four        four Sounds of the same gestures
#   Silence scale (Advanced settings) changes the silences of the first three.
#   Target duration: the silences share the time the gestures leave free, in
#   the proportions of the layout (compact: equally; original and expanded are
#   then the same). Gestures are never stretched, so a target shorter than
#   their sum cannot be met; this is reported.
#
#   Iterative relational composition: with more than one iteration every
#   reconstructed Sound is a new recording. It is exported and analysed anew:
#   gestures now include joins, silences and neighbours that the source never
#   had. Nothing is carried over from the analysis before it. The result is
#   the same as selecting each result and running the script again by hand.
#     Iterations      0 = as the preset (1, or the number in the preset)
#     Sequence        Advanced settings, page 3: one step per iteration,
#                     separated by commas, repeated from its start if shorter
#                     than Iterations. Step = preset code, optionally /timing.
#                     HR GE DR BM SL CU = Hidden Recurrences, Gradual
#                     Evolution, Distant Relatives, Branching Memory, Sparse
#                     Lineage, Custom (the settings of the form).
#                     C O E R = compact, original, expanded, rearticulated;
#                     Rp Ra Rs Rr = its rhythm: pulse, accelerating, slowing,
#                     by relation. +M after a code = Evolutionary montage,
#                     several paths instead of one, so that more material
#                     goes on. Example: DR+M, DR/O, GE/Rr
#     What wins       a value changed in Advanced settings applies to every
#                     iteration; then Timing in the form; then the timing in
#                     the sequence; then the preset of the step. Analysis unit,
#                     phrase settings, similarity, order, links per unit and
#                     lineages used are the same in every iteration.
#     Duration        natural; source duration; duration of the first
#                     reconstruction; Target duration (a target in the form
#                     applies to every iteration). Only silences change.
#     Stops           when no two gestures can be linked; the last result is
#                     kept and the reason reported. A repeated result is
#                     reported; stopping there is optional.
#     Phrases (TextGrid): its times describe the source, so later iterations
#                     use automatic phrases (reported).
#     Guided          the anchor follows its gesture into the next Sound.
#     All four        only in the last iteration; the others use Feedback
#                     layout (Advanced settings).
#     Objects         name_Preset_I01, _I02 ... _I04_Final, and two Tables:
#                     _iterations (settings and measures of every step) and
#                     _trace (where every fragment comes from in the source).
#     Complete        name_Preset_Concatenated: the reconstructed Sounds joined
#     composition     in iteration order, then the layouts of All four. Nothing
#                     is added between them and levels are not changed; the
#                     source is not part of it. This is what is played. With
#                     one iteration, All four gives name_GLC_Concatenated.
#
#   Order test (off by default; Order test or Strict): the same search is repeated on the same material in shuffled
#   order. p says whether the ORIGINAL ORDER gives a stronger path than chance
#   orders do. It does not measure resemblance (see r), the size of the change
#   (see Sound change, Drift) or musical value. It covers path 1 only. By
#   default a path is built and labelled whatever p is; with Strict (Advanced
#   settings) a Sound is made only if p <= 0.05.
#
#   What is found and what is made: the gestures, their links and p describe
#   the recording; the choice of a path, its joins and silences are the
#   composition. Phrase boundaries marked "length" were set by the duration
#   limits, not found in the sound.
#
#   Modes (all cut the ORIGINAL audio, all channels; joins are crossfaded, the
#   two ends faded over 5 ms, the level reduced only if the peak passes 0.999):
#     Lineage reconstruction  the path's gestures in order
#     Evolutionary montage    several paths interleaved generation by
#                             generation
#     Branching lineages      the path, then for every branch the gesture it
#                             leaves from and the branch
#     Guided exploration      the best path through a chosen moment
#                             (Anchor_time_s, or the start of the first
#                             labelled interval of a TextGrid selected with
#                             the Sound)
#
#   Strict chains (Advanced settings: Engine) is the v1 method: STUMPY time
#   series chains on one feature, every consecutive pair each other's single
#   nearest neighbour. Lineage choice and Branch root ratio apply to it only.
#
#   Difference from SSM Composer: SSM Composer compares silence-separated
#   EVENTS by their mean features (a symmetric similarity) and walks
#   stochastically through them. This tool compares the SHAPES of feature
#   trajectories, uses the DIRECTION of time, and its result is a
#   deterministic, chronologically ordered path, with an order test.
#
# Dependencies (Python):
#   pip install numpy scipy soundfile
#   Strict chains also need stumpy (the first run compiles its kernels, about
#   10-20 s; later runs reuse a cache in the user's local cache folder)
#
# Citation:
#   Cohen, S. (2026). Gestural Lineage Composer: Composing with Time
#   Series Chains in Praat. Praat AudioTools Plugin.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#   Chains: Zhu, Imamura, Nikovski, Keogh (2017). Matrix Profile VII:
#   Time Series Chains. IEEE ICDM.
# ============================================================

# ---- INPUT CHECK ----
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object (optionally together with one TextGrid)."
endif
origSound = selected("Sound")
origName$ = selected$("Sound")
anchorTg = 0
if numberOfSelected("TextGrid") = 1
    anchorTg = selected("TextGrid")
endif
selectObject: origSound
nChannels = Get number of channels
dur = Get total duration
sr = Get sampling frequency
srcStart = Get start time
srcEnd = Get end time

if praatVersion >= 7000
    trustGranted = askForTrust ()
    if trustGranted = 0
        exitScript: "Gestural Lineage Composer writes temporary files and runs Python; it needs full trust."
    endif
endif

# ---- PATHS ----
pluginDirRaw$ = preferencesDirectory$ + "/plugin_AudioTools/"
pluginDir$ = replace_regex$(pluginDirRaw$, "\\", "/", 0)
pythonScript$ = pluginDir$ + "py/gestural_lineage_engine.py"
if not fileReadable(pythonScript$)
    pythonScript$ = defaultDirectory$ + "/gestural_lineage_engine.py"
endif
if not fileReadable(pythonScript$)
    exitScript: "Cannot find Python script: gestural_lineage_engine.py" + newline$ + "Expected at: " + pluginDir$ + "py/ or next to this script."
endif
tempDir$ = replace_regex$(temporaryDirectory$ + "/", "\\", "/", 0)
uid$ = string$(randomInteger(100000, 999999))
pre$ = tempDir$ + "temp_glc_" + uid$
srcWav$ = pre$ + "_source.wav"
planTsv$ = pre$ + "_plan.tsv"
trajTsv$ = pre$ + "_traj.tsv"
mpTsv$ = pre$ + "_mp.tsv"
linTsv$ = pre$ + "_lineages.tsv"
memTsv$ = pre$ + "_members.tsv"
phrTsv$ = pre$ + "_phrases.tsv"
plinkTsv$ = pre$ + "_phrase_links.tsv"
tgInTsv$ = pre$ + "_tg_in.tsv"
statsTxt$ = pre$ + "_stats.txt"
runLog$ = pre$ + "_runlog.txt"
probePy$ = pre$ + "_probe.py"
probeMarker$ = pre$ + "_probe.ok"
pythonScriptJ$ = replace_regex$(pythonScript$, "\\", "/", 0)

procedure cleanUpTempFiles
    for .k to 13
        if .k = 11
            .f$ = phrTsv$
        elsif .k = 12
            .f$ = plinkTsv$
        elsif .k = 13
            .f$ = tgInTsv$
        elsif .k = 1
            .f$ = srcWav$
        elsif .k = 2
            .f$ = planTsv$
        elsif .k = 3
            .f$ = trajTsv$
        elsif .k = 4
            .f$ = mpTsv$
        elsif .k = 5
            .f$ = linTsv$
        elsif .k = 6
            .f$ = memTsv$
        elsif .k = 7
            .f$ = statsTxt$
        elsif .k = 8
            .f$ = runLog$
        elsif .k = 9
            .f$ = probePy$
        else
            .f$ = probeMarker$
        endif
        if fileReadable(.f$)
            deleteFile: .f$
        endif
    endfor
endproc

# ---- FORM ----
form Gestural Lineage Composer v2.3.0
    comment Presets other than Custom also set Match, Evolve, Window and Mode
    optionmenu Preset: 1
        option Custom
        option Hidden Recurrences
        option Gradual Evolution
        option Distant Relatives
        option Branching Memory
        option Sparse Lineage
        option Recursive Relatives (4 iterations)
        option Recursive Condensation (4)
        option Evolving Identity (4)
        option From Memory to Form (4)
        option Recursive Branching (3)
        option Temporal Metamorphosis (4)
        option Iterative Sparseness (3)
    integer Iterations 0
    optionmenu Analysis_unit: 1
        option Gesture windows
        option Phrases (automatic)
        option Phrases (TextGrid)
    optionmenu Match_on: 1
        option All three features
        option Spectral centroid
        option Loudness
        option Spectral flatness
    optionmenu Evolve_toward: 1
        option Auto (strongest steady change)
        option Brighter
        option Darker
        option Louder
        option Softer
        option Noisier
        option More tonal
        option Continuity only
        option Cumulative change (away from the first gesture)
    positive Window_s 1.0
    optionmenu Mode: 1
        option Lineage reconstruction
        option Evolutionary montage
        option Branching lineages
        option Guided exploration
    comment Guided exploration only (or select a TextGrid with the Sound):
    real Anchor_time_s 0
    optionmenu Timing: 1
        option As preset
        option Compact (gestures joined)
        option Original timing
        option Expanded timing (silences doubled)
        option Rearticulated (new rhythm)
        option All four (four Sounds)
    real Target_duration_s 0
    boolean Order_test 0
    boolean Advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ---- DEFAULTS (Custom) ----
# featureIdx 0 = all three features (evolution-path engine only)
customFeature = match_on - 1
customEvolve = evolve_toward
customWindow = window_s
customMode = mode
engine = 1
unitIdx = analysis_unit
sourceUnitIdx = unitIdx
# 0 = automatic: 4 for gesture windows, 5 for phrases
links_per_unit = 0
min_phrase_s = 0
max_phrase_s = 0
phrase_boundaries = 1
phrase_detail = 50
phrase_tier = 1
make_phrase_textgrid = 1
lineage_choice = 1
order = 1
similarity = 1
rhythm_silence = 0.5
lineages_used = 3
branch_root_ratio = 3.0
max_output_s = 0
surrogates = 99
seed = 1
strict = 0
duration_policy = 1
feedback_layout = 1
test_iteration = 1
keep_intermediate_Sounds = 1
draw_iteration_overview = 1
stop_early = 1

# ---- PRESETS: each one a different analytical or compositional choice ----
# Sets the settings of preset .c$ (codes: see Iterative relational composition)
procedure applyPreset: .c$
    featureIdx = customFeature
    evolveIdx = customEvolve
    windowSec = customWindow
    modeIdx = customMode
    link_tolerance = 2.0
    min_time_apart = 0
    crossfade_ms = 10
    silence_scale = 0
    if .c$ = "HR"
        stepPreset$ = "Hidden Recurrences"
        featureIdx = 0
        evolveIdx = 8
        link_tolerance = 1.5
        windowSec = 0.5
        modeIdx = 1
        crossfade_ms = 8
    elsif .c$ = "GE"
        stepPreset$ = "Gradual Evolution"
        # small steps, and a distance from the first gesture that keeps growing
        featureIdx = 0
        evolveIdx = 9
        link_tolerance = 1.5
        windowSec = 1.0
        modeIdx = 1
        crossfade_ms = 15
    elsif .c$ = "DR"
        stepPreset$ = "Distant Relatives"
        # each gesture answers one at least 20% of the recording earlier
        featureIdx = 0
        evolveIdx = 8
        min_time_apart = 20
        windowSec = 1.0
        modeIdx = 1
        crossfade_ms = 15
    elsif .c$ = "BM"
        stepPreset$ = "Branching Memory"
        featureIdx = 0
        evolveIdx = 1
        windowSec = 1.0
        modeIdx = 3
        crossfade_ms = 15
    elsif .c$ = "SL"
        stepPreset$ = "Sparse Lineage"
        featureIdx = 0
        evolveIdx = 1
        windowSec = 1.0
        modeIdx = 1
        # its own silences, unless a timing is chosen
        silence_scale = 0.25
        crossfade_ms = 20
    else
        stepPreset$ = "Custom"
    endif
endproc

presetIterations = 1
sequence$ = "CU"
presetName$ = "Custom"
if preset = 2
    presetName$ = "Hidden Recurrences"
    sequence$ = "HR"
elsif preset = 3
    presetName$ = "Gradual Evolution"
    sequence$ = "GE"
elsif preset = 4
    presetName$ = "Distant Relatives"
    sequence$ = "DR"
elsif preset = 5
    presetName$ = "Branching Memory"
    sequence$ = "BM"
elsif preset = 6
    presetName$ = "Sparse Lineage"
    sequence$ = "SL"
elsif preset = 7
    presetName$ = "Recursive Relatives"
    sequence$ = "DR"
    presetIterations = 4
elsif preset = 8
    presetName$ = "Recursive Condensation"
    sequence$ = "HR/C"
    presetIterations = 4
elsif preset = 9
    presetName$ = "Evolving Identity"
    sequence$ = "GE/O"
    presetIterations = 4
    duration_policy = 3
elsif preset = 10
    presetName$ = "From Memory to Form"
    # montage first: one path left only 2 gestures for the evolution steps
    sequence$ = "DR+M, HR+M, GE, GE"
    presetIterations = 4
elsif preset = 11
    presetName$ = "Recursive Branching"
    # branches need a long input: on the 3 - 5 gestures one DR path leaves,
    # DR, BM, GE never branched in the tests
    sequence$ = "BM, DR+M, GE"
    presetIterations = 3
elsif preset = 12
    presetName$ = "Temporal Metamorphosis"
    sequence$ = "DR/C, DR/O, DR/Rr, DR/E"
    presetIterations = 4
elsif preset = 13
    presetName$ = "Iterative Sparseness"
    sequence$ = "SL/Rr"
    presetIterations = 3
    duration_policy = 2
endif
presetSequence$ = sequence$
if target_duration_s < 0
    target_duration_s = 0
endif
if target_duration_s > 0
    duration_policy = 4
endif

# Splits the sequence into steps: stepCode$[k], stepLayout[k] (0 = as preset,
# 1 compact, 2 original, 3 expanded, 4 rearticulated), stepRhythm[k] (0 = none given)
procedure parseSequence
    nSteps = 0
    .rest$ = sequence$ + ","
    while index(.rest$, ",") > 0
        .p = index(.rest$, ",")
        .t$ = replace$(replace$(left$(.rest$, .p - 1), " ", "", 0), tab$, "", 0)
        .rest$ = mid$(.rest$, .p + 1, length(.rest$) - .p)
        if .t$ <> ""
            nSteps = nSteps + 1
            stepLayout[nSteps] = 0
            stepRhythm[nSteps] = 0
            .q = index(.t$, "/")
            .y$ = ""
            if .q > 0
                .y$ = replace_regex$(mid$(.t$, .q + 1, length(.t$) - .q), ".*", "\U&", 1)
                .t$ = left$(.t$, .q - 1)
            endif
            .t$ = replace_regex$(.t$, ".*", "\U&", 1)
            stepMontage[nSteps] = 0
            if right$(.t$, 2) = "+M"
                stepMontage[nSteps] = 1
                .t$ = left$(.t$, length(.t$) - 2)
            endif
            stepCode$[nSteps] = .t$
            if index(" HR GE DR BM SL CU ", " " + .t$ + " ") = 0
                exitScript: "Sequence, step " + string$(nSteps) + ": '" + .t$ + "' is not a preset code. Use HR, GE, DR, BM, SL or CU, e.g. DR, DR/O, GE/Rr."
            endif
            if .y$ = "C"
                stepLayout[nSteps] = 1
            elsif .y$ = "O"
                stepLayout[nSteps] = 2
            elsif .y$ = "E"
                stepLayout[nSteps] = 3
            elsif index(" R RP RA RS RR ", " " + .y$ + " ") > 0 and .y$ <> ""
                stepLayout[nSteps] = 4
                stepRhythm[nSteps] = if .y$ = "RP" then 1 else if .y$ = "RA" then 2 else if .y$ = "RS" then 3 else if .y$ = "RR" then 4 else 0 fi fi fi fi
            elsif .y$ <> "" or .q > 0
                exitScript: "Sequence, step " + string$(nSteps) + ": '" + .y$ + "' is not a timing code. Use C, O, E, R, Rp, Ra, Rs or Rr."
            endif
        endif
    endwhile
    if nSteps = 0
        exitScript: "The sequence is empty. Example: DR, DR/O, GE/Rr"
    endif
endproc

# The settings of iteration .k before any value changed in Advanced settings.
# layoutIdx: 1 compact (or the preset's own silences), 2 original, 3 expanded,
# 4 rearticulated, 5 all four
procedure stepSettings: .k
    .s = ((.k - 1) mod nSteps) + 1
    @applyPreset: stepCode$[.s]
    if stepMontage[.s]
        modeIdx = 2
        stepPreset$ = stepPreset$ + " (montage)"
    endif
    layoutIdx = 1
    rhythm = 1
    if stepRhythm[.s] > 0
        rhythm = stepRhythm[.s]
    endif
    .y = stepLayout[.s]
    if timing > 1
        .y = timing - 1
        if .y = 5 and .k < nIter
            .y = feedback_layout
        endif
    endif
    if .y > 0
        layoutIdx = .y
        silence_scale = if .y = 2 then 1 else if .y = 3 then 2 else 0 fi fi
    endif
endproc

@parseSequence
nIter = if iterations > 0 then iterations else presetIterations fi
nIter = min(10, nIter)
@stepSettings: nIter
@stepSettings: 1

# ---- ADVANCED (pre-filled with the values of the first iteration) ----
# ov...: changed by the user here, so it applies to every iteration
ovFeature = 0
ovEvolve = 0
ovWindow = 0
ovMode = 0
ovTolerance = 0
ovApart = 0
ovCrossfade = 0
ovScale = 0
ovRhythm = 0
if advanced_settings
    pre1 = featureIdx
    pre2 = evolveIdx
    pre3 = windowSec
    pre4 = modeIdx
    pre5 = link_tolerance
    pre6 = min_time_apart
    pre7 = crossfade_ms
    pre8 = silence_scale
    pre9 = rhythm
    # Rhythm is shown when any iteration is rearticulated
    anyRhythm = 0
    for k to nIter
        @stepSettings: k
        if layoutIdx >= 4
            anyRhythm = 1
        endif
    endfor
    @stepSettings: 1
    match_on = featureIdx + 1
    evolve_toward = evolveIdx
    window_s = windowSec
    mode = modeIdx
    advPage = 1
    while advPage > 0
        if advPage = 1
            beginPause: "Gestural Lineage Composer: analysis (1/3)"
                if nIter > 1
                    comment: "Shown: iteration 1. A value changed here applies to every iteration."
                endif
                optionmenu: "Match on", match_on
                    option: "All three features"
                    option: "Spectral centroid"
                    option: "Loudness"
                    option: "Spectral flatness"
                optionmenu: "Evolve toward", evolve_toward
                    option: "Auto (strongest steady change)"
                    option: "Brighter"
                    option: "Darker"
                    option: "Louder"
                    option: "Softer"
                    option: "Noisier"
                    option: "More tonal"
                    option: "Continuity only"
                    option: "Cumulative change (away from the first gesture)"
                positive: "Window s", string$(window_s)
                optionmenu: "Mode", mode
                    option: "Lineage reconstruction"
                    option: "Evolutionary montage"
                    option: "Branching lineages"
                    option: "Guided exploration"
                optionmenu: "Engine", engine
                    option: "Evolution path (mutual nearest links, best path)"
                    option: "Strict chains (v1: reciprocal nearest neighbours only)"
                comment: "Links per unit: 0 = automatic (4 gesture windows, 5 phrases)"
                integer: "Links per unit", string$(links_per_unit)
                positive: "Link tolerance", string$(link_tolerance)
                comment: "Min time apart: percent of the recording between linked gestures (0 = any)"
                real: "Min time apart", string$(min_time_apart)
                optionmenu: "Similarity", similarity
                    option: "Shape (transposition and size ignored)"
                    option: "Absolute (register and range count)"
                if unitIdx = 2
                    comment: "Phrases: 0 = automatic length; Phrase detail 50 = neutral, higher = more phrases"
                    real: "Min phrase s", string$(min_phrase_s)
                    real: "Max phrase s", string$(max_phrase_s)
                    optionmenu: "Phrase boundaries", phrase_boundaries
                        option: "Pauses + acoustic change"
                        option: "Pauses only"
                        option: "Acoustic change only"
                    real: "Phrase detail", string$(phrase_detail)
                elsif unitIdx = 3
                    comment: "Phrases: the labelled intervals of this interval tier"
                    natural: "Phrase tier", string$(phrase_tier)
                endif
                if unitIdx > 1
                    boolean: "Make phrase textgrid", make_phrase_textgrid
                endif
            advClicked = endPause: "Page 2...", "Page 3...", "Continue", 3
            advPage = if advClicked = 3 then 0 else advClicked + 1 fi
        elsif advPage = 2
            beginPause: "Gestural Lineage Composer: composition and test (2/3)"
                optionmenu: "Order", order
                    option: "Forward (ancestor to descendant)"
                    option: "Backward (descendant to ancestor)"
                if layoutIdx <= 3
                    comment: "Silence scale: x the original silences (0 joined, 1 original, 2 doubled)"
                    real: "Silence scale", string$(silence_scale)
                endif
                if anyRhythm
                    optionmenu: "Rhythm", rhythm
                        option: "Regular pulse"
                        option: "Accelerating (silences shrink)"
                        option: "Slowing (silences grow)"
                        option: "By relation (less alike = longer silence)"
                    comment: "Rhythm silence = mean silence / mean gesture length"
                    real: "Rhythm silence", string$(rhythm_silence)
                endif
                natural: "Lineages used", string$(lineages_used)
                real: "Crossfade ms", string$(crossfade_ms)
                real: "Max output s", string$(max_output_s)
                comment: "Used only when Order test (main form) or Strict is on:"
                natural: "Surrogates", string$(surrogates)
                integer: "Seed", string$(seed)
                comment: "Strict = make a Sound only if the order is beyond chance (runs the order test)"
                boolean: "Strict", strict
                comment: "Strict chains only:"
                optionmenu: "Lineage choice", lineage_choice
                    option: "Strongest (most beyond chance)"
                    option: "Tightest (closest links)"
                    option: "Most drift (sound changes most)"
                    option: "Widest span (furthest apart in time)"
                positive: "Branch root ratio", string$(branch_root_ratio)
            advClicked = endPause: "Page 1...", "Page 3...", "Continue", 3
            advPage = if advClicked = 3 then 0 else if advClicked = 1 then 1 else 3 fi fi
        else
            beginPause: "Gestural Lineage Composer: iterations (3/3)"
                natural: "Iterations", string$(nIter)
                comment: "One step per iteration, e.g. DR, DR/O, GE/Rr (repeated if shorter):"
                sentence: "Sequence", sequence$
                comment: "HR GE DR BM SL CU = presets, CU = the form's own settings; +M = montage (DR+M)"
                comment: "/C /O /E /R = compact, original, expanded, rearticulated (Rp Ra Rs Rr = rhythm)"
                optionmenu: "Duration policy", duration_policy
                    option: "Natural (as each iteration gives)"
                    option: "Duration of the source"
                    option: "Duration of the first reconstruction"
                    option: "Target duration s"
                real: "Target duration s", string$(target_duration_s)
                comment: "Timing 'All four' is made in the last iteration; the others feed back:"
                optionmenu: "Feedback layout", feedback_layout
                    option: "Compact"
                    option: "Original timing"
                    option: "Expanded timing"
                    option: "Rearticulated"
                optionmenu: "Stop early", stop_early
                    option: "Only when nothing can be linked"
                    option: "Also when a result repeats the one before"
                    option: "Also when the linked units are not alike (r <= 0)"
                optionmenu: "Test iteration", test_iteration
                    option: "Last (order within its input Sound)"
                    option: "Every iteration"
                    option: "First (order of the source)"
                boolean: "Keep intermediate Sounds", keep_intermediate_Sounds
                boolean: "Draw iteration overview", draw_iteration_overview
            advClicked = endPause: "Page 1...", "Page 2...", "Continue", 3
            nIter = min(10, iterations)
            @parseSequence
            # looking through the steps must not change the values shown here
            keep5 = link_tolerance
            keep6 = min_time_apart
            keep7 = crossfade_ms
            keep8 = silence_scale
            keep9 = rhythm
            anyRhythm = 0
            for k to nIter
                @stepSettings: k
                if layoutIdx >= 4
                    anyRhythm = 1
                endif
            endfor
            @stepSettings: 1
            link_tolerance = keep5
            min_time_apart = keep6
            crossfade_ms = keep7
            silence_scale = keep8
            rhythm = keep9
            advPage = if advClicked = 3 then 0 else advClicked fi
        endif
    endwhile
    featureIdx = match_on - 1
    evolveIdx = evolve_toward
    windowSec = window_s
    modeIdx = mode
    ovFeature = (featureIdx <> pre1)
    ovEvolve = (evolveIdx <> pre2)
    ovWindow = (abs(windowSec - pre3) > 1e-9)
    ovMode = (modeIdx <> pre4)
    ovTolerance = (abs(link_tolerance - pre5) > 1e-9)
    ovApart = (abs(min_time_apart - pre6) > 1e-9)
    ovCrossfade = (abs(crossfade_ms - pre7) > 1e-9)
    ovScale = (abs(silence_scale - pre8) > 1e-9)
    ovRhythm = (rhythm <> pre9)
endif
userFeature = featureIdx
userEvolve = evolveIdx
userWindow = windowSec
userMode = modeIdx
userTolerance = link_tolerance
userApart = min(90, max(0, min_time_apart))
userCrossfade = max(0, crossfade_ms)
userScale = max(0, silence_scale)
userRhythm = rhythm
target_duration_s = max(0, target_duration_s)
rhythm_silence = max(0, rhythm_silence)
if duration_policy = 4 and target_duration_s = 0
    if nIter > 1
        exitScript: "Duration policy 'Target duration s' needs a Target duration above 0."
    endif
    duration_policy = 1
elsif target_duration_s > 0 and duration_policy = 1
    duration_policy = 4
endif
if links_per_unit < 0
    links_per_unit = 0
endif
engineNote$ = ""
if unitIdx > 1 and engine = 2
    # phrase analysis composes evolution paths; strict chains are a gesture-window method
    engine = 1
    engineNote$ = "phrase analysis uses the evolution-path engine (strict chains are gesture-level)"
endif
engineStr$ = if engine = 2 then "chain" else "path" fi
surrogatesAsked = surrogates
verName$[1] = "compact"
verName$[2] = "original"
verName$[3] = "expanded"
verName$[4] = "rearticulated"

# ---- everything iteration .k is run with ----
procedure prepareStep: .k, .final
    @stepSettings: .k
    if .final and timing = 6
        # the last result, also when the process stopped early
        layoutIdx = 5
        silence_scale = 0
    endif
    if ovFeature
        featureIdx = userFeature
    endif
    if ovEvolve
        evolveIdx = userEvolve
    endif
    if ovWindow
        windowSec = userWindow
    endif
    if ovMode
        modeIdx = userMode
    endif
    if ovTolerance
        link_tolerance = userTolerance
    endif
    if ovApart
        min_time_apart = userApart
    endif
    if ovCrossfade
        crossfade_ms = userCrossfade
    endif
    if ovScale and layoutIdx <= 3
        silence_scale = userScale
    endif
    if ovRhythm
        rhythm = userRhythm
    endif
    # the source's TextGrid does not describe a reconstructed Sound
    unitIdx = if sourceUnitIdx = 3 and .k > 1 then 2 else sourceUnitIdx fi
    # duration policy
    stepTarget = 0
    if duration_policy = 2
        stepTarget = sourceDur
    elsif duration_policy = 3 and .k > 1
        stepTarget = firstDur
    elsif duration_policy = 4
        stepTarget = target_duration_s
    endif
    # order test: strict chains choose their lineage by it
    .tested = 0
    if order_test or strict
        .tested = (test_iteration = 2 or (test_iteration = 1 and .final) or (test_iteration = 3 and .k = 1))
    endif
    stepStrict = (strict and .tested)
    surrogates = if .tested or engine = 2 then surrogatesAsked else 0 fi
    testNote$ = "off"
    if engine = 2
        testNote$ = "on (strict chains choose their lineage by it)"
    elsif stepStrict
        testNote$ = "on (Strict)"
    elsif .tested
        testNote$ = "on"
    endif
    if .tested and nIter > 1
        testNote$ = testNote$ + if .k = 1 then ", order of the source" else ", order within the Sound made by iteration " + string$(.k - 1) + ", not of the source" fi
    endif

    if featureIdx = 0 and engine = 2
        # strict chains match on one feature
        featureIdx = 1
    endif
    if featureIdx = 0
        featStr$ = "centroid"
        featLabel$ = "Spectral centroid"
        matchStr$ = "all"
        matchLabel$ = "all three features"
    elsif featureIdx = 1
        featStr$ = "centroid"
        featLabel$ = "Spectral centroid"
    elsif featureIdx = 2
        featStr$ = "loudness"
        featLabel$ = "Loudness"
    else
        featStr$ = "flatness"
        featLabel$ = "Spectral flatness"
    endif
    if featureIdx > 0
        matchStr$ = "feature"
        matchLabel$ = featLabel$
    endif
    if evolveIdx = 1
        dirStr$ = "auto"
    elsif evolveIdx = 2
        dirStr$ = "brighter"
    elsif evolveIdx = 3
        dirStr$ = "darker"
    elsif evolveIdx = 4
        dirStr$ = "louder"
    elsif evolveIdx = 5
        dirStr$ = "softer"
    elsif evolveIdx = 6
        dirStr$ = "noisier"
    elsif evolveIdx = 7
        dirStr$ = "more_tonal"
    elsif evolveIdx = 9
        dirStr$ = "cumulative"
    else
        dirStr$ = "continuity"
    endif
    dirLabel$ = replace$(dirStr$, "_", " ", 0)
    if dirStr$ = "cumulative"
        dirLabel$ = "cumulative change"
    endif
    if unitIdx = 1
        unitStr$ = "gesture"
        unitLabel$ = "gesture windows"
    elsif unitIdx = 2
        unitStr$ = "phrase_auto"
        unitLabel$ = "phrases (automatic)"
    else
        unitStr$ = "phrase_textgrid"
        unitLabel$ = "phrases (TextGrid)"
    endif
    if phrase_boundaries = 2
        boundStr$ = "silence"
    elsif phrase_boundaries = 3
        boundStr$ = "change"
    else
        boundStr$ = "both"
    endif
    if modeIdx = 1
        modeStr$ = "lineage"
        modeLabel$ = "Lineage reconstruction"
    elsif modeIdx = 2
        modeStr$ = "montage"
        modeLabel$ = "Evolutionary montage"
    elsif modeIdx = 3
        modeStr$ = "branching"
        modeLabel$ = "Branching lineages"
    else
        modeStr$ = "guided"
        modeLabel$ = "Guided exploration"
    endif
    if lineage_choice = 1
        selStr$ = "strongest"
    elsif lineage_choice = 2
        selStr$ = "tightest"
    elsif lineage_choice = 3
        selStr$ = "drift"
    else
        selStr$ = "span"
    endif
    orderStr$ = if order = 2 then "backward" else "forward" fi
    simStr$ = if similarity = 2 then "absolute" else "shape" fi
    if layoutIdx = 5
        timeStr$ = "all"
    elsif layoutIdx = 4
        timeStr$ = "rearticulated"
    else
        timeStr$ = "scaled"
    endif
    if rhythm = 2
        rhythmStr$ = "accelerating"
    elsif rhythm = 3
        rhythmStr$ = "slowing"
    elsif rhythm = 4
        rhythmStr$ = "relation"
    else
        rhythmStr$ = "pulse"
    endif
    if layoutIdx = 5
        timeLabel$ = "all four (compact, original, expanded, rearticulated: " + rhythmStr$ + ")"
    elsif layoutIdx = 4
        timeLabel$ = "rearticulated: " + rhythmStr$
    elsif silence_scale = 0
        timeLabel$ = "compact"
    else
        timeLabel$ = verName$[layoutIdx] + ", silences x " + fixed$(silence_scale, 2)
        if layoutIdx = 1
            timeLabel$ = "original silences x " + fixed$(silence_scale, 2)
        endif
    endif
    if stepTarget > 0
        timeLabel$ = timeLabel$ + ", target " + fixed$(stepTarget, 1) + " s"
    endif
endproc

# Phrases (TextGrid): the selected TextGrid's intervals are the phrases
tgNote$ = ""
if unitIdx = 3
    if anchorTg = 0
        exitScript: "Analysis unit 'Phrases (TextGrid)' needs a TextGrid selected together with the Sound."
    endif
    selectObject: anchorTg
    nTiers = Get number of tiers
    if phrase_tier < 1 or phrase_tier > nTiers
        exitScript: "The TextGrid has " + string$(nTiers) + " tier(s); tier " + string$(phrase_tier) + " does not exist (Advanced settings: Phrase tier)."
    endif
    isInt = Is interval tier: phrase_tier
    if not isInt
        exitScript: "TextGrid tier " + string$(phrase_tier) + " is a point tier; phrases need an interval tier."
    endif
    tgName$ = Get tier name: phrase_tier
    nI = Get number of intervals: phrase_tier
    tgNote$ = "tier " + string$(phrase_tier) + " """ + tgName$ + """, " + string$(nI) + " intervals"
endif

# Guided anchor: a TextGrid selected with the Sound wins over the number
# (except when the TextGrid's intervals are the phrases)
anchorT = anchor_time_s
anchorSrc$ = "Anchor_time_s"
# guided in iteration 1, or in a later one (the anchor then follows its gesture)
anyGuided = 0
for k to nIter
    @stepSettings: k
    if (if ovMode then userMode else modeIdx fi) = 4
        anyGuided = 1
    endif
endfor
if anyGuided and anchorTg > 0 and sourceUnitIdx <> 3
    selectObject: anchorTg
    nTiers = Get number of tiers
    found = 0
    for iTier to nTiers
        isInt = Is interval tier: iTier
        if isInt and found = 0
            nI = Get number of intervals: iTier
            for iI to nI
                if found = 0
                    lab$ = Get label of interval: iTier, iI
                    if lab$ <> ""
                        anchorT = Get start time of interval: iTier, iI
                        anchorSrc$ = "TextGrid tier " + string$(iTier) + " interval """ + lab$ + """"
                        found = 1
                    endif
                endif
            endfor
        endif
    endfor
    if found = 0
        anchorSrc$ = "Anchor_time_s (the TextGrid has no labelled interval)"
    endif
endif
if anyGuided and (anchorT < srcStart or anchorT > srcEnd)
    exitScript: "Anchor time " + fixed$(anchorT, 3) + " s is outside the Sound (" + fixed$(srcStart, 3) + " - " + fixed$(srcEnd, 3) + " s)."
endif

clearinfo
writeInfoLine: "=== Gestural Lineage Composer v2.3.0 ==="
appendInfoLine: "Input:    ", origName$, " (", fixed$(dur, 2), " s, ", sr, " Hz, ", nChannels, " ch)"
appendInfoLine: "Preset:   ", presetName$
if nIter > 1
    seqLine$ = ""
    for k to nIter
        kk = ((k - 1) mod nSteps) + 1
        seqLine$ = seqLine$ + if k > 1 then " > " else "" fi + stepCode$[kk] + if stepMontage[kk] then "+M" else "" fi
        if timing = 1 and stepLayout[kk] > 0
            seqLine$ = seqLine$ + "/" + verName$[stepLayout[kk]]
        endif
    endfor
    appendInfoLine: "Sequence: ", nIter, " iterations: ", seqLine$
    policyLabel$ = if duration_policy = 2 then "duration of the source" else if duration_policy = 3 then "duration of the first reconstruction" else if duration_policy = 4 then "target " + fixed$(target_duration_s, 2) + " s in every iteration" else "natural" fi fi fi
    appendInfoLine: "Duration: ", policyLabel$
    if timing = 6
        appendInfoLine: "Layouts:  all four in the last iteration; the others feed back '", verName$[feedback_layout], "'"
    endif
    changed$ = if ovFeature then " Match on," else "" fi + if ovEvolve then " Evolve toward," else "" fi + if ovWindow then " Window," else "" fi + if ovMode then " Mode," else "" fi + if ovTolerance then " Link tolerance," else "" fi + if ovApart then " Min time apart," else "" fi + if ovCrossfade then " Crossfade," else "" fi + if ovScale then " Silence scale," else "" fi + if ovRhythm then " Rhythm," else "" fi
    if changed$ <> ""
        appendInfoLine: "Changed for every iteration:", left$(changed$, length(changed$) - 1)
    endif
    if sourceUnitIdx = 3
        appendInfoLine: "Phrases:  TextGrid in iteration 1; automatic afterwards (its times describe the source only)"
    endif
endif
appendInfoLine: ""

# ===========================================================================
# Python with numpy, scipy, soundfile and stumpy
# ===========================================================================
appendInfoLine: "[1/4] Detecting Python..."
@cleanUpTempFiles
writeFileLine: probePy$, "import sys"
appendFileLine: probePy$, "try:"
# STUMPY is needed only by the strict-chain engine
appendFileLine: probePy$, "    import numpy, scipy, soundfile" + if engineStr$ = "chain" then ", stumpy" else "" fi
appendFileLine: probePy$, "    with open(r'" + replace_regex$(probeMarker$, "\\", "/", 0) + "', 'w') as f: f.write('ok')"
appendFileLine: probePy$, "except ImportError:"
appendFileLine: probePy$, "    sys.exit(1)"
if windows
    nCandidates = 4
    candidate1$ = "python"
    candidate2$ = "py"
    candidate3$ = "py -3"
    candidate4$ = "python3"
elsif macintosh
    nCandidates = 4
    candidate1$ = "/opt/homebrew/bin/python3"
    candidate2$ = "/usr/local/bin/python3"
    candidate3$ = "python3"
    candidate4$ = "python"
else
    nCandidates = 3
    candidate1$ = "python3"
    candidate2$ = "python"
    candidate3$ = "py"
    candidate4$ = ""
endif
pythonCmd$ = ""
for iCand from 1 to nCandidates
    if iCand = 1
        tryCmd$ = candidate1$
    elsif iCand = 2
        tryCmd$ = candidate2$
    elsif iCand = 3
        tryCmd$ = candidate3$
    else
        tryCmd$ = candidate4$
    endif
    if fileReadable(probeMarker$)
        deleteFile: probeMarker$
    endif
    runSystem_nocheck: tryCmd$ + " """ + replace_regex$(probePy$, "\\", "/", 0) + """"
    if fileReadable(probeMarker$)
        pythonCmd$ = tryCmd$
        deleteFile: probeMarker$
        iCand = nCandidates + 1
    endif
endfor
if fileReadable(probePy$)
    deleteFile: probePy$
endif
if pythonCmd$ = ""
    @cleanUpTempFiles
    exitScript: "Cannot find Python 3 with the required packages." + newline$ + "Please install: pip install numpy scipy soundfile" + if engineStr$ = "chain" then " stumpy" else "" fi + newline$ + "(stumpy is needed only for Strict chains)"
endif
appendInfoLine: "  Python: ", pythonCmd$

procedure stat: .key$
    .result$ = "?"
    .pos = index(statsText$, newline$ + .key$ + "=")
    if .pos > 0
        .start = .pos + length(.key$) + 2
        .rest$ = mid$(statsText$, .start, length(statsText$) - .start + 1)
        .nl = index(.rest$, newline$)
        if .nl > 0
            .result$ = left$(.rest$, .nl - 1)
        else
            .result$ = .rest$
        endif
    endif
endproc

procedure sf: .key$, .nd
    @stat: .key$
    .x = number(stat.result$)
    if .x = undefined
        .r$ = stat.result$
    else
        .r$ = fixed$(.x, .nd)
    endif
endproc

procedure statNum: .key$
    @stat: .key$
    .result = number(stat.result$)
endproc

# One layout: the same gestures with the silences rowSil#. Sets resultSound.
procedure buildLayout: .v
    nPieces = 0
    for iRow to nRows
        if rowSil#[iRow] > 0.0005
            nPieces = nPieces + 1
            # Concatenate with overlap eats one crossfade at each side
            pieceId#[nPieces] = Create Sound from formula: "glc_sil", nChannels, 0, rowSil#[iRow] + 2 * xfadeEff, sr, "0"
            pieceRow#[nPieces] = 0
        endif
        selectObject: origSound
        nPieces = nPieces + 1
        pieceId#[nPieces] = Extract part: rowStart#[iRow], rowEnd#[iRow], "rectangular", 1, "no"
        pieceRow#[nPieces] = iRow
    endfor
    # output position of every piece (Concatenate with overlap shortens each join by one crossfade)
    .tOut = 0
    for iP to nPieces
        selectObject: pieceId#[iP]
        .dP = Get total duration
        pieceOut0#[iP] = .tOut
        pieceOut1#[iP] = .tOut + .dP
        .tOut = .tOut + .dP - xfadeEff
        if pieceRow#[iP] > 0
            verOn##[.v, pieceRow#[iP]] = pieceOut0#[iP]
        endif
    endfor
    selectObject: pieceId#[1]
    for iP from 2 to nPieces
        plusObject: pieceId#[iP]
    endfor
    if nPieces > 1 and xfadeEff > 0.0005
        Concatenate with overlap: xfadeEff
    else
        Concatenate
    endif
    resultSound = selected("Sound")
    for iP to nPieces
        removeObject: pieceId#[iP]
    endfor
    selectObject: resultSound
    # the first and last cuts are not crossfaded: short raised-cosine fades
    actualOutputDur = Get total duration
    .edge = min(0.005, actualOutputDur / 4)
    if .edge > 0
        Formula (part): 0, .edge, 1, nChannels, "self * (0.5 - 0.5 * cos(pi * x / " + fixed$(.edge, 9) + "))"
        Formula (part): actualOutputDur - .edge, actualOutputDur, 1, nChannels, "self * (0.5 - 0.5 * cos(pi * (" + fixed$(actualOutputDur, 9) + " - x) / " + fixed$(.edge, 9) + "))"
    endif
    peakOut = Get absolute extremum: 0, 0, "none"
    peakScaled = 0
    if peakOut > 0.999
        Scale peak: 0.99
        peakScaled = 1
    endif
endproc

# An error in the first iteration ends the script; later ones end the series,
# and every completed Sound stays
procedure failPass: .m$
    if iterNow = 1 and repeatPass = 0
        @cleanUpTempFiles
        exitScript: .m$
    endif
    failText$ = .m$
endproc

# ===========================================================================
# One complete iteration: analysis of the Sound origSound (Python) and
# reconstruction from it. Nothing is taken from another iteration.
# ===========================================================================
procedure runPass
    failText$ = ""
    appendInfoLine: "Unit:     ", unitLabel$, if tgNote$ <> "" and unitIdx = 3 then " (" + tgNote$ + ")" else "" fi
    if engineNote$ <> ""
        appendInfoLine: "          ", engineNote$
    endif
    if engineStr$ = "path"
        appendInfoLine: "Engine:   evolution path | links per unit ", if links_per_unit = 0 then "auto" else string$(links_per_unit) fi, " | link tolerance ", fixed$(link_tolerance, 2), if min_time_apart > 0 then " | links at least " + fixed$(min_time_apart, 0) + "% of the recording apart" else "" fi
        appendInfoLine: "Match on: ", matchLabel$, if unitIdx = 1 then " | window " + fixed$(windowSec, 3) + " s" else "" fi, " | similarity ", simStr$
        appendInfoLine: "Mode:     ", modeLabel$, " | evolve toward ", dirLabel$, " | order ", orderStr$
    else
        appendInfoLine: "Engine:   strict chains (v1)"
        appendInfoLine: "Feature:  ", featLabel$, " | window ", fixed$(windowSec, 3), " s | similarity ", simStr$
        appendInfoLine: "Mode:     ", modeLabel$, " | lineage choice ", selStr$, " | order ", orderStr$
    endif
    appendInfoLine: "Timing:   ", timeLabel$, " | order test ", testNote$
    if modeStr$ = "guided"
        appendInfoLine: "Anchor:   ", fixed$(anchorT, 3), " s from ", anchorSrc$
    endif
    appendInfoLine: ""

    appendInfoLine: stepTag$, "[2/4] Analysing trajectories, relations, " + if engineStr$ = "path" then "evolution path" else "chains" fi + if surrogates > 0 then " and order test..." else "..." fi
    @cleanUpTempFiles
    # the TextGrid tier's intervals for the engine (written after the temp-file
    # clean-up of the Python detection)
    if unitStr$ = "phrase_textgrid"
        selectObject: anchorTg
        writeFileLine: tgInTsv$, "start" + tab$ + "end" + tab$ + "label"
        for iI to nI
            t0 = Get start time of interval: phrase_tier, iI
            t1 = Get end time of interval: phrase_tier, iI
            lab$ = Get label of interval: phrase_tier, iI
            lab$ = replace$(replace$(lab$, tab$, " ", 0), newline$, " ", 0)
            appendFileLine: tgInTsv$, fixed$(t0, 9) + tab$ + fixed$(t1, 9) + tab$ + lab$
        endfor
    endif
    selectObject: origSound
    Save as 32-bit WAV file: srcWav$
    pythonCall$ = pythonCmd$ + " """ + pythonScriptJ$ + """"
        ... + " --wav """ + replace_regex$(srcWav$, "\\", "/", 0) + """"
        ... + " --out_prefix """ + replace_regex$(pre$, "\\", "/", 0) + """"
        ... + " --xmin " + fixed$(srcStart, 9)
        ... + " --feature " + featStr$
        ... + " --window_s " + fixed$(windowSec, 6)
        ... + " --similarity " + simStr$
        ... + " --mode " + modeStr$
        ... + " --select " + selStr$
        ... + " --order " + orderStr$
        ... + " --timing " + timeStr$
        ... + " --silence_scale " + fixed$(silence_scale, 6)
        ... + " --rhythm " + rhythmStr$
        ... + " --rhythm_silence " + fixed$(rhythm_silence, 6)
        ... + " --target " + fixed$(stepTarget, 6)
        ... + " --n_lineages " + string$(lineages_used)
        ... + " --branch_ratio " + fixed$(branch_root_ratio, 6)
        ... + " --anchor_time " + fixed$(anchorT, 9)
        ... + " --max_output " + fixed$(max_output_s, 6)
        ... + " --surrogates " + string$(surrogates)
        ... + " --seed " + string$(seed)
        ... + " --allow_weak " + string$(1 - stepStrict)
        ... + " --engine " + engineStr$
        ... + " --match " + matchStr$
        ... + " --direction " + dirStr$
        ... + " --k_links " + string$(links_per_unit)
        ... + " --unit " + unitStr$
        ... + " --phrases_tsv """ + replace_regex$(tgInTsv$, "\\", "/", 0) + """"
        ... + " --min_phrase " + fixed$(min_phrase_s, 6)
        ... + " --max_phrase " + fixed$(max_phrase_s, 6)
        ... + " --boundaries " + boundStr$
        ... + " --phrase_detail " + fixed$(phrase_detail, 6)
        ... + " --tolerance " + fixed$(link_tolerance, 6)
        ... + " --min_apart " + fixed$(min_time_apart / 100, 6)
    stopwatch
    runSystem_nocheck: pythonCall$ + " > """ + replace_regex$(runLog$, "\\", "/", 0) + """ 2>&1"
    engineSec = stopwatch
    if not fileReadable(statsTxt$)
        errTail$ = ""
        if fileReadable(runLog$)
            errTail$ = readFile$(runLog$)
            if length(errTail$) > 1500
                errTail$ = "..." + right$(errTail$, 1500)
            endif
        endif
        failMsg$ = "Python engine failed (no statistics written)." + newline$ + newline$ + "Engine output:" + newline$ + errTail$
        if index(errTail$, "unrecognized arguments") > 0
            # an older engine does not know the v2.0 options
            failMsg$ = "Engine version mismatch: the engine at" + newline$ + pythonScript$ + newline$ + "is older than the one this script needs (v2.2.0) and does not accept its options." + newline$ + "Replace it with gestural_lineage_engine.py v2.2.0 (plugin_AudioTools/py is searched before this script's folder)."
        endif
        @failPass: failMsg$
        statsText$ = newline$ + "status=failed" + newline$ + "reason=the analysis engine failed" + newline$ + "engine_version=2.2.0" + newline$
    else
        statsText$ = newline$ + readFile$(statsTxt$)
    endif

    @stat: "status"
    status$ = stat.result$
    @stat: "reason"
    reason$ = stat.result$
    @statNum: "analysis_channel"
    anaCh = statNum.result
    if anaCh = undefined or anaCh < 1 or anaCh > nChannels
        anaCh = 1
    endif
    @statNum: "window_s"
    winEff = statNum.result
    @stat: "adapted"
    adapted$ = stat.result$
    # the engine may have adapted the feature (pauses / constant feature)
    @stat: "feature_used"
    if stat.result$ = "centroid"
        featStr$ = "centroid"
        featLabel$ = "Spectral centroid"
    elsif stat.result$ = "loudness"
        featStr$ = "loudness"
        featLabel$ = "Loudness"
    elsif stat.result$ = "flatness"
        featStr$ = "flatness"
        featLabel$ = "Spectral flatness"
    endif
    # analysis unit actually used (automatic phrases fall back to gesture
    # windows when fewer than two phrases are found - always reported)
    @stat: "unit_used"
    unitUsed$ = stat.result$
    isPhrase = (unitUsed$ = "phrase")
    @stat: "phrase_fallback"
    fallback$ = if stat.result$ = "?" then "" else stat.result$ fi
    @statNum: "n_phrases"
    nPhrases = statNum.result
    @stat: "segmentation"
    segMethod$ = stat.result$
    @statNum: "k_links"
    kLinks = statNum.result
    if isPhrase
        winEffLabel$ = "phrases, median " + fixed$(winEff, 2) + " s"
    else
        winEffLabel$ = fixed$(winEff, 2) + " s windows"
    endif
    isWeak = (status$ = "exploratory" or status$ = "insufficient")
    # the order test was not asked for: a neutral state, not a weak result
    untested = (status$ = "untested")
    if status$ = "insufficient"
        weakTag$ = "insufficient"
        weakLabel$ = "Insufficient data"
        weakTitle$ = "INSUFFICIENT DATA - the " + if isPhrase then "order test cannot decide: too few phrases" else "chance test cannot decide for this Sound and window" fi
    else
        weakTag$ = "exploratory"
        weakLabel$ = "Exploratory"
        weakTitle$ = "EXPLORATORY - not beyond chance: no stronger than " + if isPhrase then "random orders of the same phrases" else "the same material in random order" fi
    endif
    # v1.0.2: the engine is loaded from plugin_AudioTools/py FIRST; a stale copy
    # there would silently run an older engine
    @stat: "engine_version"
    if stat.result$ <> "2.2.0"
        @cleanUpTempFiles
        exitScript: "Engine version mismatch: this script (v2.3.0) works with engine v2.2.0, but the engine it ran reports '" + stat.result$ + "'." + newline$ + "Engine used: " + pythonScript$ + newline$ + "Replace that file with gestural_lineage_engine.py v2.2.0 (note: plugin_AudioTools/py is searched before this script's folder)."
    endif
    if status$ = "error"
        errTail$ = ""
        if fileReadable(runLog$)
            errTail$ = readFile$(runLog$)
            if length(errTail$) > 1500
                errTail$ = "..." + right$(errTail$, 1500)
            endif
        endif
        @failPass: "Engine error: " + reason$ + newline$ + newline$ + errTail$
    endif
    appendInfoLine: "  Engine: ", fixed$(engineSec, 1), " s | status ", status$
    if reason$ <> "" and reason$ <> "?"
        appendInfoLine: "  ", reason$
    endif

    # ===========================================================================
    # Reconstruction from the original Sound (all channels, no processing)
    # ===========================================================================
    resultSound = 0
    nRows = 0
    nVer = 0
    xfadeEff = 0
    actualOutputDur = 0
    peakOut = 0
    peakScaled = 0
    nOverlapPairs = 0
    if (status$ = "ok" or isWeak or untested) and fileReadable(planTsv$)
        appendInfoLine: stepTag$, "[3/4] Reconstructing from the source..."
        planT = Read Table from tab-separated file: planTsv$
        nRows = Get number of rows
        nVer = if layoutIdx = 5 then 4 else 1 fi
        rowStart# = zero# (nRows)
        rowEnd# = zero# (nRows)
        rowSil# = zero# (nRows)
        rowLin# = zero# (nRows)
        rowGen# = zero# (nRows)
        rowCorr# = zero# (nRows)
        verSil## = zero## (4, nRows)
        verOn## = zero## (4, nRows)
        verDur# = zero# (4)
        verId# = zero# (4)
        pieceId# = zero# (2 * nRows)
        pieceRow# = zero# (2 * nRows)
        pieceOut0# = zero# (2 * nRows)
        pieceOut1# = zero# (2 * nRows)
        crossfade_s = crossfade_ms / 1000
        minChunk = 1e9
        for iRow to nRows
            selectObject: planT
            r1 = Get value: iRow, "src_start"
            r2 = Get value: iRow, "src_end"
            rowStart#[iRow] = max(srcStart, r1)
            rowEnd#[iRow] = min(srcEnd, r2)
            rowLin#[iRow] = Get value: iRow, "lineage"
            rowGen#[iRow] = Get value: iRow, "generation"
            rowCorr#[iRow] = Get value: iRow, "link_corr"
            minChunk = min(minChunk, rowEnd#[iRow] - rowStart#[iRow])
            if nVer = 1
                verSil##[1, iRow] = Get value: iRow, "silence_before"
            else
                for iV to 4
                    verSil##[iV, iRow] = Get value: iRow, "sil_" + verName$[iV]
                endfor
            endif
        endfor
        removeObject: planT
        # overlapping source regions inside the output (possible across lineages)
        for iRow to nRows
            for jRow from iRow + 1 to nRows
                if rowStart#[jRow] < rowEnd#[iRow] and rowStart#[iRow] < rowEnd#[jRow]
                    nOverlapPairs = nOverlapPairs + 1
                endif
            endfor
        endfor
        xfadeEff = min(crossfade_s, 0.45 * minChunk)
        baseName$ = origName$ + "_GLC_" + modeStr$ + if isPhrase then "_phrases" else "" fi + if fallback$ <> "" then "_windows_fallback" else "" fi + if isWeak then "_" + weakTag$ else "" fi
        if nIter > 1
            baseName$ = sourceName$ + "_" + seriesTag$ + "_" + iterName$ + if isWeak then "_" + weakTag$ else "" fi
        endif
        for iV to nVer
            for iRow to nRows
                rowSil#[iRow] = verSil##[iV, iRow]
            endfor
            @buildLayout: iV
            verId#[iV] = resultSound
            verDur#[iV] = actualOutputDur
            if nVer = 4
                Rename: baseName$ + "_" + verName$[iV]
            elsif layoutIdx > 1 and nIter = 1
                Rename: baseName$ + "_" + verName$[layoutIdx]
            else
                Rename: baseName$
            endif
            resultName$[iV] = selected$("Sound")
            verPeak[iV] = peakOut
            appendInfoLine: "  ", if nVer = 4 then verName$[iV] + ": " else "" fi, nRows, " gestures | output ", fixed$(actualOutputDur, 3), " s | crossfade ", fixed$(xfadeEff * 1000, 1), " ms | peak ", fixed$(peakOut, 4), if peakScaled then " (scaled to 0.99)" else "" fi
        endfor
    elsif status$ = "unchanged" and iterNow > 1
        # not a result: the process stops before this iteration
        appendInfoLine: stepTag$, "[3/4] Nothing to relate in this Sound."
    elsif status$ = "unchanged"
        # nothing in the recording can be related: the result is the source itself
        appendInfoLine: stepTag$, "[3/4] Nothing to relate: the result is the source, unchanged."
        selectObject: origSound
        resultSound = Copy: origName$ + "_GLC_unchanged"
        resultName$[1] = selected$("Sound")
        nVer = 1
        verId# = { resultSound }
        actualOutputDur = Get total duration
        verPeak[1] = Get absolute extremum: 0, 0, "none"
        verDur# = { actualOutputDur }
        peakOut = Get absolute extremum: 0, 0, "none"
    elsif status$ = "no_relation"
        appendInfoLine: stepTag$, "[3/4] No two gestures are related within the link settings: no path, no Sound made."
    elsif status$ = "no_lineage"
        appendInfoLine: stepTag$, "[3/4] Strict is on and the order is not beyond chance: no Sound made."
    elsif status$ = "insufficient"
        appendInfoLine: stepTag$, "[3/4] Strict is on and the chance test cannot decide for this Sound and window: no Sound made."
    else
        appendInfoLine: stepTag$, "[3/4] No Sound made (engine status: " + status$ + ")."
    endif

endproc

# Two Sounds are the same if they have the same length and differ by less than
# 1% of their level
procedure compareSounds: .a, .b
    .same = 0
    selectObject: .a
    .na = Get number of samples
    selectObject: .b
    .nb = Get number of samples
    if .na = .nb
        .d = Copy: "glc_diff"
        Formula: "self - object[" + string$(.a) + ", row, col]"
        .rd = Get root-mean-square: 0, 0
        selectObject: .b
        .rb = Get root-mean-square: 0, 0
        removeObject: .d
        if .rd <> undefined and .rb <> undefined
            .same = (.rd <= 0.01 * .rb)
        endif
    endif
endproc

# Provenance: frA..frB = place in the current input, frO = place in the source.
# Reads the plan just built (layout 1) and gives the fragments of its result.
procedure traceStep
    .n = 0
    composite = 0
    for iRow to nRows
        .on = verOn##[1, iRow]
        .inUnit = 0
        for .f to nFrag
            .x0 = max(frA#[.f], rowStart#[iRow])
            .x1 = min(frB#[.f], rowEnd#[iRow])
            if .x1 - .x0 > 0.0005
                .n = .n + 1
                .inUnit = .inUnit + 1
                .a[.n] = .on + .x0 - rowStart#[iRow]
                .b[.n] = .on + .x1 - rowStart#[iRow]
                .o[.n] = frO#[.f] + .x0 - frA#[.f]
                if .inUnit = 1
                    .j$ = if iRow = 1 then "start" else if verSil##[1, iRow] > 0.0005 then "silence" else if xfadeEff > 0.0005 then "new_crossfade" else "new_cut" fi fi fi
                else
                    .j$ = if .x0 > .end + 0.0005 then "inherited_silence" else "inherited_join" fi
                endif
                .end = .x1
                selectObject: traceT
                Append row
                .r = Get number of rows
                Set numeric value: .r, "iteration", iterNow
                Set numeric value: .r, "unit", iRow
                Set numeric value: .r, "lineage", rowLin#[iRow]
                Set numeric value: .r, "generation", rowGen#[iRow]
                Set numeric value: .r, "fragment", .inUnit
                Set string value: .r, "enters_by", .j$
                Set numeric value: .r, "output_start", number(fixed$(.a[.n], 6))
                Set numeric value: .r, "output_end", number(fixed$(.b[.n], 6))
                Set numeric value: .r, "input_start", number(fixed$(.x0, 6))
                Set numeric value: .r, "input_end", number(fixed$(.x1, 6))
                Set numeric value: .r, "source_start", number(fixed$(.o[.n], 6))
                Set numeric value: .r, "source_end", number(fixed$(.o[.n] + .x1 - .x0, 6))
            endif
        endfor
        if .inUnit > 1
            composite = composite + 1
        endif
    endfor
    nFrag = .n
    frA# = zero# (nFrag)
    frB# = zero# (nFrag)
    frO# = zero# (nFrag)
    signature$ = ""
    # 10 ms bins of the source and of the result that hold recorded material
    .bins = max(1, ceiling(sourceDur * 100))
    .cov# = zero# (.bins)
    .obins = max(1, ceiling(verDur#[1] * 100))
    .out# = zero# (.obins)
    for .f to nFrag
        frA#[.f] = .a[.f]
        frB#[.f] = .b[.f]
        frO#[.f] = .o[.f]
        signature$ = signature$ + fixed$(frA#[.f] * 50, 0) + ":" + fixed$(frO#[.f] * 50, 0) + " "
        .i0 = max(1, 1 + floor((frO#[.f] - sourceStart) * 100))
        .i1 = min(.bins, .i0 + round((frB#[.f] - frA#[.f]) * 100) - 1)
        for .i from .i0 to .i1
            .cov#[.i] = 1
        endfor
        .i0 = max(1, 1 + floor(frA#[.f] * 100))
        .i1 = min(.obins, .i0 + round((frB#[.f] - frA#[.f]) * 100) - 1)
        for .i from .i0 to .i1
            .out#[.i] = 1
        endfor
    endfor
    coverage = sum(.cov#) / .bins
    material = sum(.out#) / .obins
endproc

procedure sumNum: .col$, .v, .nd
    if .v = undefined
        Set string value: sumRow, .col$, "?"
    else
        Set numeric value: sumRow, .col$, number(fixed$(.v, .nd))
    endif
endproc

procedure sumStat: .col$, .key$, .nd
    @statNum: .key$
    @sumNum: .col$, statNum.result, .nd
endproc

# ===========================================================================
# The iterations: every Sound made is the input of the next analysis
# ===========================================================================
sourceSound = origSound
sourceName$ = origName$
sourceDur = dur
sourceStart = srcStart
sourceAnchor = anchorT
firstDur = 0
iterNow = 1
repeatPass = 0
stopReason$ = ""
stepTag$ = ""
totalSec = 0
nDone = 0
if nIter > 1
    seriesTag$ = replace$(presetName$, " ", "", 0)
    if replace$(sequence$, " ", "", 0) <> replace$(presetSequence$, " ", "", 0)
        seriesTag$ = "Sequence"
    endif
    traceT = Create Table with column names: sourceName$ + "_" + seriesTag$ + "_trace", 0, "iteration unit lineage generation fragment enters_by output_start output_end input_start input_end source_start source_end"
    sumT = Create Table with column names: sourceName$ + "_" + seriesTag$ + "_iterations", 0, "iteration input preset unit match evolve_toward mode window_s link_tolerance min_time_apart_percent links_per_unit similarity order crossfade_ms timing target_s input_s output_s candidates units lineages mean_link_r first_last_r drift_ratio evolution sound_change inserted_silence_s material_share source_coverage composite_units order_p analysis_s total_s same_as notes"
    nFrag = 1
    frA# = { srcStart }
    frB# = { srcEnd }
    frO# = { srcStart }
endif
iterK = 1
while iterK <= nIter
    iterNow = iterK
    isLast = (iterK = nIter)
    iterName$ = "I" + if iterK < 10 then "0" else "" fi + string$(iterK) + if isLast then "_Final" else "" fi
    @prepareStep: iterK, isLast
    stepPreset0$ = stepPreset$
    if nIter > 1
        stepTag$ = "  "
        appendInfoLine: "--- Iteration ", iterK, " of ", nIter, ": ", stepPreset0$, " on ", origName$, " (", fixed$(dur, 2), " s) ---"
    endif
    passStart = stopwatch
    @runPass
    passSec = engineSec + stopwatch
    totalSec = totalSec + passSec
    # at least two linked gestures make a result
    passOk = (nRows >= 2 and nVer > 0)
    if nIter = 1
        nDone = (nVer > 0)
        iterK = 2
    elsif iterK = 1 and nVer = 0 or iterK = 1 and nRows < 2
        stopReason$ = "iteration 1 made no path of two linked gestures (" + status$ + ": " + reason$ + ")"
        iterK = nIter + 1
    elsif passOk = 0
        stopReason$ = "iteration " + string$(iterK) + " could not link two gestures (" + status$ + ": " + if failText$ <> "" then failText$ else reason$ fi + ")"
        for iV to nVer
            removeObject: verId#[iV]
        endfor
        iterK = nIter + 1
    else
        nDone = iterK
        itSound[iterK] = verId#[1]
        itSettings$[iterK] = stepPreset$
        inSound[iterK] = origSound
        inAnchor[iterK] = anchorT
        if iterK = 1
            firstDur = verDur#[1]
        endif
        # ---- measures of this iteration ----
        @traceStep
        itSig$[iterK] = signature$
        sameAs$ = "-"
        for k to iterK - 1
            if itSig$[k] = signature$ and sameAs$ = "-"
                sameAs$ = string$(k)
            endif
        endfor
        stable = 0
        if iterK > 1
            @compareSounds: itSound[iterK - 1], itSound[iterK]
            stable = compareSounds.same
            if stable
                sameAs$ = string$(iterK - 1)
            endif
        endif
        note$ = ""
        if reason$ <> "" and reason$ <> "?"
            note$ = reason$
        endif
        @stat: "timing_note"
        if stat.result$ <> "" and stat.result$ <> "?"
            note$ = note$ + if note$ <> "" then " | " else "" fi + stat.result$
        endif
        @statNum: "sel_mean_link_corr"
        linkR = statNum.result
        notAlike = 0
        if linkR <> undefined and linkR <= 0
            notAlike = 1
            note$ = note$ + if note$ <> "" then " | " else "" fi + "the linked units are the nearest available but not alike (r <= 0)"
        endif
        if peakScaled
            note$ = note$ + if note$ <> "" then " | " else "" fi + "level reduced to avoid clipping (peak " + fixed$(peakOut, 3) + ")"
        endif
        @statNum: "silence_total"
        silTotal = statNum.result
        selectObject: sumT
        Append row
        sumRow = iterK
        Set numeric value: sumRow, "iteration", iterK
        Set string value: sumRow, "input", origName$
        Set string value: sumRow, "preset", stepPreset$
        Set string value: sumRow, "unit", if isPhrase then unitLabel$ else "gesture windows" fi
        Set string value: sumRow, "match", matchLabel$
        Set string value: sumRow, "evolve_toward", dirLabel$
        Set string value: sumRow, "mode", modeLabel$
        @sumNum: "window_s", winEff, 3
        @sumNum: "link_tolerance", link_tolerance, 3
        @sumNum: "min_time_apart_percent", min_time_apart, 1
        @sumNum: "links_per_unit", kLinks, 0
        Set string value: sumRow, "similarity", simStr$
        Set string value: sumRow, "order", orderStr$
        @sumNum: "crossfade_ms", xfadeEff * 1000, 1
        Set string value: sumRow, "timing", timeLabel$
        @sumNum: "target_s", stepTarget, 3
        @sumNum: "input_s", dur, 3
        @sumNum: "output_s", verDur#[1], 3
        @sumStat: "candidates", "n_gesture_windows", 0
        @sumNum: "units", nRows, 0
        @sumStat: "lineages", "used_lineages", 0
        @sumStat: "mean_link_r", "sel_mean_link_corr", 3
        @sumStat: "first_last_r", "sel_end_corr", 3
        @sumStat: "drift_ratio", "sel_drift_ratio", 2
        @stat: "sel_kind"
        Set string value: sumRow, "evolution", stat.result$
        @stat: "sel_acoustic_trend"
        Set string value: sumRow, "sound_change", stat.result$
        @sumNum: "inserted_silence_s", silTotal, 3
        @sumNum: "material_share", material, 3
        @sumNum: "source_coverage", coverage, 3
        @sumNum: "composite_units", composite, 0
        @sumStat: "order_p", "sel_p", 3
        @sumNum: "analysis_s", engineSec, 2
        @sumNum: "total_s", passSec, 2
        Set string value: sumRow, "same_as", sameAs$
        Set string value: sumRow, "notes", if note$ = "" then "-" else note$ fi
        appendInfoLine: "  ", nRows, if isPhrase then " phrases" else " gestures" fi, " | ", composite, " contain joins of earlier iterations | uses ", fixed$(100 * coverage, 0), "% of the source | ", fixed$(passSec, 1), " s"
        if sameAs$ <> "-"
            appendInfoLine: "  Possible stabilization: the same material in the same places as in iteration ", sameAs$, " (within 20 ms)."
        endif
        if notAlike
            appendInfoLine: "  The linked units are the nearest available, but not alike (mean link r ", fixed$(linkR, 2), ")."
        endif
        appendInfoLine: ""
        # the anchor follows its gesture: its place in the new Sound
        if anyGuided
            bestD = 1e9
            newAnchor = verDur#[1] / 2
            for iRow to nRows
                near = min(rowEnd#[iRow], max(rowStart#[iRow], anchorT))
                if abs(near - anchorT) < bestD
                    bestD = abs(near - anchorT)
                    newAnchor = verOn##[1, iRow] + near - rowStart#[iRow]
                endif
            endfor
        endif
        if notAlike and stop_early = 3 and not isLast
            stopReason$ = "the units linked in iteration " + string$(iterK) + " do not resemble each other (mean link r " + fixed$(linkR, 2) + ")"
            iterK = nIter + 1
        elsif stable and stop_early >= 2 and not isLast
            stopReason$ = "iteration " + string$(iterK) + " repeats the result of the one before (Stop early)"
            iterK = nIter + 1
        elsif isLast
            iterK = nIter + 1
        else
            # the Sound just made is the next recording
            origSound = verId#[1]
            origName$ = resultName$[1]
            selectObject: origSound
            dur = Get total duration
            srcStart = Get start time
            srcEnd = Get end time
            if anyGuided
                anchorT = min(srcEnd, max(srcStart, newAnchor))
                anchorSrc$ = "the anchored gesture of iteration " + string$(iterK)
            endif
            iterK = iterK + 1
        endif
    endif
endwhile

# Stopped early: the last completed iteration is made once more as the final
# one (same path and audio), for its picture, order test and All four layouts
if nIter > 1 and nDone > 0 and nDone < nIter
    appendInfoLine: "STOPPED: ", stopReason$
    appendInfoLine: "Kept: iteration ", nDone, ", now made as the final one."
    iterNow = nDone
    repeatPass = 1
    origSound = inSound[nDone]
    selectObject: origSound
    origName$ = selected$("Sound")
    dur = Get total duration
    srcStart = Get start time
    srcEnd = Get end time
    anchorT = inAnchor[nDone]
    iterName$ = "I" + if nDone < 10 then "0" else "" fi + string$(nDone) + "_Final"
    strictAsked = strict
    order_test = (order_test or strict)
    strict = 0
    @prepareStep: nDone, 1
    @runPass
    totalSec = totalSec + engineSec + stopwatch
    if nVer > 0
        removeObject: itSound[nDone]
        itSound[nDone] = verId#[1]
        @statNum: "sel_p"
        pFinal = statNum.result
        selectObject: sumT
        sumRow = nDone
        @sumNum: "order_p", pFinal, 3
        if strictAsked and (isWeak or untested)
            appendInfoLine: "Strict: the order of this Sound is not beyond chance; it is kept as the last completed result."
        endif
    else
        # cannot happen with the same input; the Sound made before stays
        nVer = 1
        verId# = { itSound[nDone] }
    endif
elsif nIter > 1 and nDone = 0
    appendInfoLine: "STOPPED: ", stopReason$
endif
# ===========================================================================
# Visualization: every number drawn comes from the engine's files or the
# reconstructed Sound
# ===========================================================================
# a tick step of 1, 2 or 5 x 10^k giving about .n ticks over .span
procedure niceStep: .span, .n
    .raw = .span / .n
    .p = 10 ^ floor(log10(.raw))
    .f = .raw / .p
    if .f < 1.5
        .result = .p
    elsif .f < 3.5
        .result = 2 * .p
    elsif .f < 7.5
        .result = 5 * .p
    else
        .result = 10 * .p
    endif
endproc

procedure linColour: .k
    .m = ((.k - 1) mod 5) + 1
    if .m = 1
        .c$ = "{0.20, 0.40, 0.80}"
        .light$ = "{0.80, 0.86, 0.97}"
    elsif .m = 2
        .c$ = "{0.85, 0.40, 0.15}"
        .light$ = "{0.98, 0.86, 0.78}"
    elsif .m = 3
        .c$ = "{0.20, 0.58, 0.35}"
        .light$ = "{0.80, 0.93, 0.84}"
    elsif .m = 4
        .c$ = "{0.58, 0.30, 0.65}"
        .light$ = "{0.90, 0.83, 0.93}"
    else
        .c$ = "{0.72, 0.58, 0.10}"
        .light$ = "{0.96, 0.92, 0.78}"
    endif
endproc

if draw_visualization
    appendInfoLine: "[4/4] Drawing..."
    # ---- read display data ----
    nTr = 0
    if fileReadable(trajTsv$)
        trT = Read Table from tab-separated file: trajTsv$
        nTr = Get number of rows
        trX# = zero# (nTr)
        trY# = zero# (nTr)
        for i to nTr
            trX#[i] = Get value: i, "time"
            trY#[i] = Get value: i, "value"
        endfor
        removeObject: trT
    endif
    nMp = 0
    if fileReadable(mpTsv$)
        mpT = Read Table from tab-separated file: mpTsv$
        nMp = Get number of rows
        mpX# = zero# (nMp)
        mpY# = zero# (nMp)
        for i to nMp
            mpX#[i] = Get value: i, "time"
            mpY#[i] = Get value: i, "P"
        endfor
        removeObject: mpT
    endif
    nMem = 0
    if fileReadable(memTsv$)
        memT = Read Table from tab-separated file: memTsv$
        nMem = Get number of rows
        memL# = zero# (nMem)
        memG# = zero# (nMem)
        memS# = zero# (nMem)
        memE# = zero# (nMem)
        memP# = zero# (nMem)
        for i to nMem
            memL#[i] = Get value: i, "lineage"
            memG#[i] = Get value: i, "generation"
            memS#[i] = Get value: i, "start"
            memE#[i] = Get value: i, "end"
            memP#[i] = Get value: i, "P"
        endfor
        removeObject: memT
    endif
    # phrases and their relation graph (phrase units only)
    nPhD = 0
    if isPhrase and fileReadable(phrTsv$)
        pT = Read Table from tab-separated file: phrTsv$
        nPhD = Get number of rows
        pdS# = zero# (nPhD)
        pdE# = zero# (nPhD)
        for i to nPhD
            pdS#[i] = Get value: i, "start"
            pdE#[i] = Get value: i, "end"
            pdKind$[i] = Get value: i, "boundary_after"
        endfor
        removeObject: pT
    endif
    nLk = 0
    if isPhrase and fileReadable(plinkTsv$)
        lT = Read Table from tab-separated file: plinkTsv$
        nLk = Get number of rows
        lkA# = zero# (nLk)
        lkB# = zero# (nLk)
        lkR# = zero# (nLk)
        lkP# = zero# (nLk)
        for i to nLk
            lkA#[i] = Get value: i, "t_i"
            lkB#[i] = Get value: i, "t_j"
            lkR#[i] = Get value: i, "ratio"
            lkP#[i] = Get value: i, "path"
        endfor
        removeObject: lT
    endif
    # lineage ids in the plan -> display slot
    nUsed = 0
    maxGen = 1
    usedId# = zero# (max(1, nMem))
    for i to nMem
        isNew = 1
        for k to nUsed
            if usedId#[k] = memL#[i]
                isNew = 0
            endif
        endfor
        if isNew
            nUsed = nUsed + 1
            usedId#[nUsed] = memL#[i]
        endif
        maxGen = max(maxGen, memG#[i])
    endfor

    @statNum: "mp_median"
    mpMed = statNum.result
    @stat: "sel_kind"
    selKind$ = stat.result$
    @statNum: "sel_p"
    selP = statNum.result
    @statNum: "sel_drift_ratio"
    selDrift = statNum.result
    @statNum: "sel_mean_link_corr"
    selCorr = statNum.result
    @statNum: "sel_end_corr"
    selEndCorr = statNum.result
    @statNum: "sel_length"
    selLen = statNum.result
    @statNum: "n_lineages"
    nLin = statNum.result
    @statNum: "n_significant"
    nSig = statNum.result
    @statNum: "shuffle_versions"
    nSurr = statNum.result
    @statNum: "shuffle_exact"
    shuffleExact = statNum.result
    @stat: "sel_acoustic_trend"
    selTrend$ = stat.result$
    @stat: "sel_acoustic_detail"
    selTrendDetail$ = stat.result$
    @stat: "sel_acoustic_confidence"
    selConf$ = stat.result$
    # structural (contour) and acoustic (sound) evolution are reported separately
    if selTrend$ = "stable"
        soundLabel$ = "acoustic: stable"
    elsif selTrend$ = "n/a" or selTrend$ = ""
        soundLabel$ = "acoustic: not measured"
    else
        soundLabel$ = "acoustic evolution: " + replace$(selTrend$, "_", " ", 0) + " (" + selConf$ + ")"
    endif
    @statNum: "sel_mean_link_dist"
    selDist = statNum.result
    @statNum: "null_longest_median"
    nullMed = statNum.result
    @statNum: "null_longest_max"
    nullMax = statNum.result
    @statNum: "n_gesture_windows"
    nGestW = statNum.result
    @statNum: "n_windows"
    nWinAll = statNum.result
    @statNum: "n_flat_windows"
    nFlatW = statNum.result
    @statNum: "silent_cells"
    nSilent = statNum.result
    @statNum: "grid_cells"
    nCells = statNum.result
    @statNum: "best_p_fwer"
    bestP = statNum.result

    panelC$ = if engineStr$ = "path" then "C. Evolution path" else "C. Gestural lineage" fi
    pLab$ = if engineStr$ = "path" then "order p" else "chance p" fi
    @statNum: "typical_link_distance"
    typLink = statNum.result
    @niceStep: dur, 8
    tStep = niceStep.result
    @niceStep: max(actualOutputDur, 0.01), 8
    tStepOut = niceStep.result
    Erase all
    Line width: 1
    Solid line
    # ---- header ----
    Font size: 12
    Select inner viewport: 0, 8, 0, 0.55
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.70, "half", "##Gestural Lineage Composer v2.3.0##"
    Font size: 7
    Select inner viewport: 0, 8, 0, 0.55
    Axes: 0, 1, 0, 1
    Colour: "{0.40, 0.40, 0.50}"
    if engineStr$ = "path"
        subLine$ = replace$(origName$, "_", "-", 0) + " | " + presetName$ + if nIter > 1 then ", iteration " + string$(iterNow) + ": " + stepPreset$ else "" fi + " | " + modeLabel$ + " | evolution path, evolve toward " + dirLabel$ + if min_time_apart > 0 then ", links " + fixed$(min_time_apart, 0) + " percent apart" else "" fi + " | " + if isPhrase then unitLabel$ + ": " + string$(nPhrases) + " " else "" fi + winEffLabel$ + ", matched on " + matchLabel$ + ", " + simStr$
    else
        subLine$ = replace$(origName$, "_", "-", 0) + " | " + presetName$ + if nIter > 1 then ", iteration " + string$(iterNow) + ": " + stepPreset$ else "" fi + " | " + modeLabel$ + " | strict chains | " + featLabel$ + ", " + fixed$(winEff, 2) + " s windows, " + simStr$ + " similarity"
    endif
    # too long for the page: continue on a second line
    subW = Text width (world coordinates): subLine$
    if subW > 0.96
        subCut = index(subLine$, " | " + modeLabel$ + " | ")
        Text: 0.5, "centre", 0.30, "half", left$(subLine$, subCut - 1)
        Text: 0.5, "centre", 0.04, "half", mid$(subLine$, subCut + 3, length(subLine$))
    else
        Text: 0.5, "centre", 0.22, "half", subLine$
    endif

    # ---- A. Acoustic trajectory ----
    yLo = 1e30
    yHi = -1e30
    for i to nTr
        if trY#[i] <> undefined
            yLo = min(yLo, trY#[i])
            yHi = max(yHi, trY#[i])
        endif
    endfor
    if yLo > yHi
        yLo = 0
        yHi = 1
    endif
    if yHi - yLo < 1e-6
        yHi = yLo + 1
    endif
    yPad = 0.08 * (yHi - yLo)
    aLo = yLo - yPad
    aHi = yHi + 2.2 * yPad
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.95, 2.05
    Axes: srcStart, srcEnd, aLo, aHi
    Paint rectangle: "{0.98, 0.98, 0.99}", srcStart, srcEnd, aLo, aHi
    for i to nMem
        @linColour: memL#[i]
        Paint rectangle: linColour.light$, memS#[i], memE#[i], aLo, aHi
    endfor
    # every analysed phrase: a strip along the bottom (alternating greys),
    # boundaries as thin lines (orange: acoustic change; dashed violet: set by
    # the length limits or Phrase detail without clear acoustic evidence)
    for i to nPhD
        Paint rectangle: if i mod 2 = 1 then "{0.62, 0.64, 0.70}" else "{0.80, 0.82, 0.86}" fi, pdS#[i], pdE#[i], aLo, aLo + 0.045 * (aHi - aLo)
    endfor
    for i to nPhD
        Colour: "{0.70, 0.71, 0.76}"
        Draw line: pdS#[i], aLo, pdS#[i], aHi
        if i < nPhD
            if pdKind$[i] = "change"
                Colour: "{0.88, 0.55, 0.20}"
                Draw line: pdE#[i], aLo, pdE#[i], aHi
            elsif pdKind$[i] = "duration"
                Colour: "{0.55, 0.30, 0.65}"
                Dashed line
                Draw line: pdE#[i], aLo, pdE#[i], aHi
                Solid line
            endif
        endif
    endfor
    Select inner viewport: 0.6, 7.7, 0.95, 2.05
    Axes: srcStart, srcEnd, aLo, aHi
    Colour: "{0.25, 0.25, 0.30}"
    for i from 2 to nTr
        if trY#[i] <> undefined and trY#[i - 1] <> undefined
            Draw line: trX#[i - 1], trY#[i - 1], trX#[i], trY#[i]
        endif
    endfor
    Font size: 6
    Select inner viewport: 0.6, 7.7, 0.95, 2.05
    Axes: srcStart, srcEnd, aLo, aHi
    for i to nMem
        @linColour: memL#[i]
        Colour: linColour.c$
        Text: (memS#[i] + memE#[i]) / 2, "centre", aHi - 0.4 * yPad, "half", string$(memG#[i])
    endfor
    Colour: "Black"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.95, 2.05
    Axes: srcStart, srcEnd, aLo, aHi
    Draw inner box
    if featStr$ = "centroid"
        for k from 5 to 14
            hz = 2 ^ k
            if k >= yLo - 0.01 and k <= yHi + 0.01
                lab$ = if hz >= 1000 then fixed$(hz / 1000, 0) + "k" else fixed$(hz, 0) fi
                One mark left: k, "no", "yes", "no", lab$
            endif
        endfor
        unit$ = "centroid (Hz, log)"
    else
        @niceStep: yHi - yLo, 5
        Marks left every: 1, niceStep.result, "yes", "yes", "no"
        unit$ = if featStr$ = "loudness" then "loudness (dB)" else "flatness (log10)" fi
    endif
    Text left: "yes", unit$
    if isPhrase
        Text top: "no", "##A. Source and phrases##  measured " + featLabel$ + "  |  strip: the " + string$(nPhrases) + " phrases (orange: acoustic change, dashed: by length)  |  shaded: phrases of the path(s), by generation"
    else
        Text top: "no", "##A. Acoustic trajectory##  measured " + featLabel$ + "  |  shaded: gestures of the " + if engineStr$ = "path" then "path(s)" else "lineage(s)" fi + " used, numbered by generation"
    endif
    Marks bottom every: 1, tStep, "no", "yes", "no"

    # ---- B. Phrase relationships (phrase units) / Relations / Matrix profile ----
    if isPhrase
    Font size: 7
    Select inner viewport: 0.6, 7.7, 2.6, 3.55
    Axes: srcStart, srcEnd, 0, 1.08
    Paint rectangle: "{0.98, 0.98, 0.99}", srcStart, srcEnd, 0, 1.08
    spanMax = 0
    for i to nLk
        spanMax = max(spanMax, lkB#[i] - lkA#[i])
    endfor
    if spanMax <= 0
        spanMax = 1
    endif
    # relation arcs: height = time between the two phrases, darker = closer
    for pass to 2
        for i to nLk
            if (pass = 1 and lkP#[i] = 0) or (pass = 2 and lkP#[i] > 0)
                hArc = 0.06 + 0.94 * (lkB#[i] - lkA#[i]) / spanMax
                if lkP#[i] > 0
                    @linColour: lkP#[i]
                    Colour: linColour.c$
                    Line width: 2.2
                else
                    g = 0.40 + 0.45 * min(1, lkR#[i] / link_tolerance)
                    Colour: "{" + fixed$(g, 2) + ", " + fixed$(g, 2) + ", " + fixed$(min(1, g + 0.04), 2) + "}"
                    Line width: 0.8
                endif
                xa = lkA#[i]
                ya = 0
                for kSeg to 16
                    th = pi * kSeg / 16
                    xb = lkA#[i] + (lkB#[i] - lkA#[i]) * (1 - cos(th)) / 2
                    yb = hArc * sin(th)
                    Draw line: xa, ya, xb, yb
                    xa = xb
                    ya = yb
                endfor
            endif
        endfor
    endfor
    Line width: 1
    for i to nPhD
        Paint circle (mm): "{0.35, 0.36, 0.42}", (pdS#[i] + pdE#[i]) / 2, 0, 0.5
    endfor
    Colour: "Black"
    Select inner viewport: 0.6, 7.7, 2.6, 3.55
    Axes: srcStart, srcEnd, 0, 1.08
    Draw inner box
    Text left: "yes", "time apart"
    Text top: "no", "##B. Phrase relationships##  arcs join each phrase to its mutual " + string$(kLinks) + " nearest later relatives (within " + fixed$(link_tolerance, 1) + " x typical)  |  darker = closer  |  coloured: path links"
    Marks bottom every: 1, tStep, "no", "yes", "no"
    else
    pHi = 0
    for i to nMp
        if mpY#[i] <> undefined
            pHi = max(pHi, mpY#[i])
        endif
    endfor
    if pHi <= 0
        pHi = 1
    endif
    pHi = 1.08 * pHi
    Font size: 7
    Select inner viewport: 0.6, 7.7, 2.6, 3.55
    Axes: srcStart, srcEnd, 0, pHi
    Paint rectangle: "{0.98, 0.98, 0.99}", srcStart, srcEnd, 0, pHi
    Select inner viewport: 0.6, 7.7, 2.6, 3.55
    Axes: srcStart, srcEnd, 0, pHi
    Colour: "{0.45, 0.45, 0.55}"
    for i from 2 to nMp
        if mpY#[i] <> undefined and mpY#[i - 1] <> undefined
            Draw line: mpX#[i - 1], mpY#[i - 1], mpX#[i], mpY#[i]
        endif
    endfor
    if mpMed <> undefined
        Colour: "{0.75, 0.35, 0.35}"
        Dashed line
        Draw line: srcStart, mpMed, srcEnd, mpMed
        Solid line
    endif
    for i to nMem
        if memP#[i] <> undefined
            @linColour: memL#[i]
            Paint circle (mm): linColour.c$, (memS#[i] + memE#[i]) / 2, memP#[i], 0.7
        endif
    endfor
    Colour: "Black"
    Select inner viewport: 0.6, 7.7, 2.6, 3.55
    Axes: srcStart, srcEnd, 0, pHi
    Draw inner box
    @niceStep: pHi, 4
    Marks left every: 1, niceStep.result, "yes", "yes", "no"
    Text left: "yes", "distance"
    if engineStr$ = "path"
        Text top: "no", "##B. Relations##  each candidate window's distance to its nearest other gesture (" + matchLabel$ + ")  |  dashed: typical (median)  |  dots: path members"
    else
        Text top: "no", "##B. Matrix profile##  each window's distance to its nearest neighbour  |  dashed: median  |  dots: lineage members"
    endif
    if nMem > 0
        Marks bottom every: 1, tStep, "no", "yes", "no"
    else
        Marks bottom every: 1, tStep, "yes", "yes", "no"
        Text bottom: "yes", "Source time (s)"
    endif
    endif

    # ---- C. Gestural lineage ----
    Font size: 7
    Select inner viewport: 0.6, 7.7, 4.15, 5.45
    Axes: srcStart, srcEnd, 0.4, maxGen + 0.6
    Paint rectangle: "{0.98, 0.98, 0.99}", srcStart, srcEnd, 0.4, maxGen + 0.6
    if nMem > 0
        for k to nUsed
            @linColour: usedId#[k]
            yOff = 0
            if nUsed > 1
                yOff = 0.5 * ((k - 1) / (nUsed - 1) - 0.5)
            endif
            for i to nMem
                if memL#[i] = usedId#[k]
                    Paint rectangle: linColour.c$, memS#[i], memE#[i], memG#[i] + yOff - 0.07, memG#[i] + yOff + 0.07
                endif
            endfor
            Select inner viewport: 0.6, 7.7, 4.15, 5.45
            Axes: srcStart, srcEnd, 0.4, maxGen + 0.6
            Colour: linColour.c$
            prevX = undefined
            for i to nMem
                if memL#[i] = usedId#[k]
                    cx = (memS#[i] + memE#[i]) / 2
                    if prevX <> undefined
                        Draw line: prevX, prevY, cx, memG#[i] + yOff
                    endif
                    prevX = cx
                    prevY = memG#[i] + yOff
                endif
            endfor
        endfor
        # link shape correlations, from the plan (lineage, generation, link_corr)
        Font size: 5
        Select inner viewport: 0.6, 7.7, 4.15, 5.45
        Axes: srcStart, srcEnd, 0.4, maxGen + 0.6
        if nRows <= 40
            for iRow to nRows
                if rowCorr#[iRow] <> undefined and rowGen#[iRow] > 1
                    for i to nMem
                        if memL#[i] = rowLin#[iRow] and memG#[i] = rowGen#[iRow]
                            for j to nMem
                                if memL#[j] = rowLin#[iRow] and memG#[j] = rowGen#[iRow] - 1
                                    Colour: "{0.30, 0.30, 0.30}"
                                    Text: ((memS#[i] + memE#[i]) / 2 + (memS#[j] + memE#[j]) / 2) / 2, "centre", memG#[i] - 0.5, "half", "r " + fixed$(rowCorr#[iRow], 2)
                                endif
                            endfor
                        endif
                    endfor
                endif
            endfor
        endif
        Font size: 7
    else
        Select inner viewport: 0.6, 7.7, 4.15, 5.45
        Axes: 0, 1, 0, 1
        Colour: "{0.55, 0.20, 0.20}"
        Text: 0.5, "centre", 0.55, "half", "No lineage used"
        Font size: 6
        Select inner viewport: 0.6, 7.7, 4.15, 5.45
        Axes: 0, 1, 0, 1
        Colour: "{0.35, 0.35, 0.35}"
        Text: 0.5, "centre", 0.35, "half", replace$(left$(reason$, 150), "_", "-", 0)
        Font size: 7
    endif
    if isWeak and nMem > 0
        # Text top ignores Colour: the warning goes inside the panel, in world coordinates
        Font size: 7
        Select inner viewport: 0.6, 7.7, 4.15, 5.45
        Axes: 0, 1, 0, 1
        Colour: "{0.75, 0.10, 0.10}"
        Text: 0.01, "left", 0.92, "half", "##" + weakTitle$ + if status$ = "exploratory" then " (p = " + fixed$(selP, 3) + ")" else "" fi + "##"
    endif
    Colour: "Black"
    Select inner viewport: 0.6, 7.7, 4.15, 5.45
    Axes: srcStart, srcEnd, 0.4, maxGen + 0.6
    Draw inner box
    if nMem > 0
        Marks left every: 1, if maxGen > 12 then 2 else 1 fi, "yes", "yes", "no"
        Text left: "yes", "generation"
        Marks bottom every: 1, tStep, "yes", "yes", "no"
        Text bottom: "yes", "Source time (s)"
        if isWeak and selP <> undefined
            Text top: "no", "##" + panelC$ + " (" + weakTag$ + ")##  " + soundLabel$ + ", " + selKind$ + ", " + fixed$(selLen, 0) + " generations, " + pLab$ + " = " + fixed$(selP, 3) + if simStr$ = "shape" then "  |  r = shape correlation of each link" else "" fi
        elsif untested
            Text top: "no", "##" + panelC$ + "##  " + soundLabel$ + ", " + selKind$ + ", " + fixed$(selLen, 0) + " generations, drift ratio " + fixed$(selDrift, 2) + "  |  order not tested" + if simStr$ = "shape" then "  |  r = shape correlation of each link" else "" fi
        elsif status$ = "ok" and selP <> undefined
            Text top: "no", "##" + panelC$ + "##  " + soundLabel$ + ", " + selKind$ + ", " + fixed$(selLen, 0) + " generations, " + pLab$ + " = " + fixed$(selP, 3) + ", drift ratio " + fixed$(selDrift, 2) + if simStr$ = "shape" then "  |  r = shape correlation of each link" else "" fi
        else
            Text top: "no", "##" + panelC$ + "##"
        endif
    else
        Text top: "no", "##" + panelC$ + "##"
    endif

    # ---- D. Compositional reconstruction ----
    Font size: 7
    if nVer = 4 and nRows > 0
        # four layouts of the same gestures on one time axis
        maxOut = max(max(verDur#[1], verDur#[2]), max(verDur#[3], verDur#[4]))
        @niceStep: maxOut, 8
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, maxOut, 0, 4
        Paint rectangle: "{0.98, 0.98, 0.99}", 0, maxOut, 0, 4
        for iV to 4
            for iRow to nRows
                @linColour: rowLin#[iRow]
                Paint rectangle: linColour.c$, verOn##[iV, iRow], verOn##[iV, iRow] + rowEnd#[iRow] - rowStart#[iRow], 4.2 - iV, 4.75 - iV
            endfor
        endfor
        Font size: 6
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, maxOut, 0, 4
        Colour: "{0.25, 0.25, 0.30}"
        for iV to 4
            Text: 0, "right", 4.47 - iV, "half", if iV = 4 then "rearticul. " else verName$[iV] + " " fi
            Text: maxOut, "left", 4.47 - iV, "half", " " + fixed$(verDur#[iV], 0) + " s"
        endfor
        Font size: 7
        Colour: "Black"
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, maxOut, 0, 4
        Draw inner box
        Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
        Text bottom: "yes", "Output time (s)"
        Text top: "no", "##D. Temporal composition##  the same " + string$(nRows) + if isPhrase then " phrases" else " gestures" fi + " in four layouts  |  rearticulated: " + rhythmStr$ + if stepTarget > 0 then "  |  target " + fixed$(stepTarget, 1) + " s" else "" fi
    elsif resultSound > 0 and nRows > 0
        selectObject: resultSound
        if nChannels > 1
            vizOut = Extract one channel: anaCh
        else
            vizOut = Copy: "glc_viz"
        endif
        selectObject: vizOut
        wPk = Get absolute extremum: 0, 0, "none"
        if wPk < 1e-6
            wPk = 1
        endif
        wPk = 1.15 * wPk
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, actualOutputDur, -wPk, wPk
        Paint rectangle: "{0.98, 0.98, 0.99}", 0, actualOutputDur, -wPk, wPk
        for iP to nPieces
            if pieceRow#[iP] > 0
                @linColour: rowLin#[pieceRow#[iP]]
                Paint rectangle: linColour.light$, pieceOut0#[iP], pieceOut1#[iP], -wPk, wPk
            endif
        endfor
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        selectObject: vizOut
        Colour: "{0.20, 0.20, 0.25}"
        Draw: 0, 0, -wPk, wPk, "no", "Curve"
        # joins (centre of each crossfade), drawn over the audio
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, actualOutputDur, -wPk, wPk
        Colour: "{0.55, 0.55, 0.62}"
        Dotted line
        for iP from 2 to nPieces
            xj = pieceOut0#[iP] + xfadeEff / 2
            Draw line: xj, -wPk, xj, wPk
        endfor
        Solid line
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, actualOutputDur, -wPk, wPk
        Font size: 5
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, actualOutputDur, -wPk, wPk
        for iP to nPieces
            if pieceRow#[iP] > 0
                iRow = pieceRow#[iP]
                @linColour: rowLin#[iRow]
                Colour: linColour.c$
                Text: (pieceOut0#[iP] + pieceOut1#[iP]) / 2, "centre", 0.86 * wPk, "half", string$(rowGen#[iRow])
                if nRows <= 24
                    Colour: "{0.35, 0.35, 0.35}"
                    Text: (pieceOut0#[iP] + pieceOut1#[iP]) / 2, "centre", -0.86 * wPk, "half", fixed$(rowStart#[iRow], 1) + " s"
                endif
            endif
        endfor
        removeObject: vizOut
        Font size: 7
        Colour: "Black"
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, actualOutputDur, -wPk, wPk
        Draw inner box
        Marks bottom every: 1, tStepOut, "yes", "yes", "no"
        Text bottom: "yes", "Output time (s)"
        Text top: "no", "##D. Compositional reconstruction##  " + fixed$(actualOutputDur, 2) + " s from " + string$(nRows) + if isPhrase then " source phrases (original durations)" else " source gestures" fi + "  |  " + timeLabel$ + "  |  top: generation, bottom: source time"
    else
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, 1, 0, 1
        Paint rectangle: "{0.98, 0.98, 0.99}", 0, 1, 0, 1
        Colour: "{0.55, 0.20, 0.20}"
        Text: 0.5, "centre", 0.5, "half", if resultSound > 0 then "Result = the source, unchanged (nothing in it can be related)" else "No Sound was made (Strict is on and no lineage is beyond chance)" fi
        Colour: "Black"
        Select inner viewport: 0.6, 7.7, 6.1, 7.05
        Axes: 0, 1, 0, 1
        Draw inner box
        Text top: "no", "##D. Compositional reconstruction##"
    endif

    # ---- summary ----
    Font size: 6
    Select inner viewport: 0.6, 7.7, 7.6, 8.45
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 7.6, 8.45
    Axes: 0, 1, 0, 1
    Text: 0.015, "left", 0.84, "half", "##Summary##"
    Font size: 6
    Select inner viewport: 0.6, 7.7, 7.6, 8.45
    Axes: 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.25}"
    if isPhrase
        @statNum: "phrase_dur_min"
        dmin = statNum.result
        @statNum: "phrase_dur_max"
        dmax = statNum.result
        Text: 0.015, "left", 0.62, "half", "Analysis: " + string$(nPhrases) + " phrases, " + segMethod$ + ", " + fixed$(dmin, 2) + " to " + fixed$(dmax, 2) + " s | links: mutual " + string$(kLinks) + " nearest, within " + fixed$(link_tolerance, 1) + " x typical (" + fixed$(typLink, 2) + ") | " + fixed$(nLin, 0) + " path(s) used" + if nLin > 1 and not untested then " (test: path 1 only)" else "" fi
        Text: 0.015, "left", 0.42, "half", if untested then "Order test: off" else "Order test: " + fixed$(nSurr, 0) + if shuffleExact = 1 then " (all possible)" else "" fi + " other orders of the same phrases searched the same way, their best path median " + fixed$(nullMed, 0) + " / max " + fixed$(nullMax, 0) + " phrases | p " + if bestP = undefined then "-" else fixed$(bestP, 3) fi fi
    elsif engineStr$ = "path"
        Text: 0.015, "left", 0.62, "half", "Analysis: " + fixed$(nGestW, 0) + " of " + fixed$(nWinAll, 0) + " windows are candidates (80 percent sounding; silent cells " + fixed$(nSilent, 0) + "/" + fixed$(nCells, 0) + ") | links: mutual " + string$(kLinks) + " nearest, within " + fixed$(link_tolerance, 1) + " x typical (" + fixed$(typLink, 2) + ") | " + fixed$(nLin, 0) + " path(s) used" + if nLin > 1 and not untested then " (test: path 1 only)" else "" fi
        Text: 0.015, "left", 0.42, "half", if untested then "Order test: off" else "Order test: " + fixed$(nSurr, 0) + if shuffleExact = 1 then " (all possible)" else "" fi + " time-shuffled versions searched the same way, their best path median " + fixed$(nullMed, 0) + " / max " + fixed$(nullMax, 0) + " gestures | p " + if bestP = undefined then "-" else fixed$(bestP, 3) fi fi
    else
    Text: 0.015, "left", 0.62, "half", "Analysis: " + fixed$(nGestW, 0) + " of " + fixed$(nWinAll, 0) + " windows carry a gesture (" + fixed$(nFlatW, 0) + " flat, silent cells " + fixed$(nSilent, 0) + "/" + fixed$(nCells, 0) + ") | " + fixed$(nLin, 0) + " distinct lineages, " + fixed$(nSig, 0) + " beyond chance"
    Text: 0.015, "left", 0.42, "half", "Chance test: " + fixed$(nSurr, 0) + if shuffleExact = 1 then " (all possible)" else "" fi + " time-shuffled versions run, their longest chain median " + fixed$(nullMed, 0) + " / max " + fixed$(nullMax, 0) + " | best p " + if bestP = undefined then "-" else fixed$(bestP, 3) fi
    endif
    if fallback$ <> ""
        Colour: "{0.70, 0.15, 0.15}"
        Text: 0.015, "left", 0.05, "half", "FALLBACK: " + replace$(left$(fallback$, 150), "_", "-", 0)
        Colour: "{0.25, 0.25, 0.25}"
    elsif adapted$ <> "" and adapted$ <> "?"
        Colour: "{0.70, 0.15, 0.15}"
        Text: 0.015, "left", 0.05, "half", "Adapted: " + replace$(left$(adapted$, 150), "_", "-", 0)
        Colour: "{0.25, 0.25, 0.25}"
    endif
    if status$ = "ok" or isWeak or untested
        Text: 0.015, "left", 0.22, "half", if isWeak then weakLabel$ + " - " else if untested then "" else "Significant - " fi fi + if simStr$ = "shape" then if engineStr$ = "path" then "Path: mean link shape r " else "Lineage: mean link shape r " fi + fixed$(selCorr, 3) + ", first vs last r " + fixed$(selEndCorr, 3) else "Lineage: mean link distance " + fixed$(selDist, 3) fi + " | " + soundLabel$ + " | " + if nVer = 4 then "four layouts" else "output " + fixed$(actualOutputDur, 2) + " s" fi + ", peak " + fixed$(peakOut, 3) + if peakScaled then " (scaled)" else "" fi + ", crossfade " + fixed$(xfadeEff * 1000, 1) + " ms" + if nOverlapPairs > 0 then ", " + string$(nOverlapPairs) + " overlapping source pairs" else "" fi
    else
        Text: 0.015, "left", 0.22, "half", "Status: " + replace$(status$, "_", " ", 0) + " - " + replace$(left$(reason$, 140), "_", "-", 0)
    endif
    Colour: "Black"
    Select inner viewport: 0.6, 7.7, 7.6, 8.45
    Axes: 0, 1, 0, 1
    Draw rectangle: 0, 1, 0, 1
    Font size: 10
    Select outer viewport: 0, 8, 0, 8.7
endif

# ---- iteration overview: the source and every reconstruction on one time axis ----
# colour = place of the material in the source, white = silence. Measured
# values only (columns: see the _iterations Table).
procedure sourceColour: .p
    .p = min(1, max(0, .p))
    if .p < 0.5
        .q = 2 * .p
        .r = 0.16 + .q * 0.40
        .g = 0.38 - .q * 0.10
        .b = 0.80 - .q * 0.18
    else
        .q = 2 * .p - 1
        .r = 0.56 + .q * 0.38
        .g = 0.28 + .q * 0.34
        .b = 0.62 - .q * 0.50
    endif
    .c$ = "{" + fixed$(.r, 2) + ", " + fixed$(.g, 2) + ", " + fixed$(.b, 2) + "}"
endproc

overviewDrawn = (nIter > 1 and nDone > 0 and draw_iteration_overview)
if overviewDrawn
    oy = if draw_visualization then 8.5 else 0.1 fi
    if not draw_visualization
        Erase all
    endif
    # below panels A-D the lanes share the height left for E (F comes under it)
    if draw_visualization
        laneH = min(0.34, 1.12 / (nDone + 1))
    else
        laneH = if nDone <= 5 then 0.34 else 0.24 fi
    endif
    oTop = oy + 0.5
    oBot = oTop + laneH * (nDone + 1)
    maxT = sourceDur
    selectObject: sumT
    for k to nDone
        maxT = max(maxT, object[sumT, k, "output_s"])
    endfor
    Solid line
    Line width: 1
    Font size: 7
    Select inner viewport: 1.75, 5.55, oTop, oBot
    Axes: 0, maxT, 0, nDone + 1
    Paint rectangle: "{0.98, 0.98, 0.99}", 0, maxT, 0, nDone + 1
    # source lane: its own colour scale
    for i to 100
        @sourceColour: (i - 0.5) / 100
        Paint rectangle: sourceColour.c$, (i - 1) * sourceDur / 100, i * sourceDur / 100, nDone + 0.18, nDone + 0.82
    endfor
    selectObject: traceT
    nTrace = Get number of rows
    for i to nTrace
        k = object[traceT, i, "iteration"]
        o0 = object[traceT, i, "output_start"]
        o1 = object[traceT, i, "output_end"]
        s0 = object[traceT, i, "source_start"]
        s1 = object[traceT, i, "source_end"]
        nSeg = max(1, min(40, ceiling(50 * (s1 - s0) / sourceDur)))
        for q to nSeg
            @sourceColour: (s0 + (s1 - s0) * (q - 0.5) / nSeg - sourceStart) / sourceDur
            Paint rectangle: sourceColour.c$, o0 + (o1 - o0) * (q - 1) / nSeg, o0 + (o1 - o0) * q / nSeg, nDone - k + 0.18, nDone - k + 0.82
        endfor
    endfor
    Colour: "Black"
    Select inner viewport: 1.75, 5.55, oTop, oBot
    Axes: 0, maxT, 0, nDone + 1
    Draw inner box
    @niceStep: maxT, 6
    Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
    Font size: 6
    Select inner viewport: 0.6, 7.7, oTop, oBot
    Axes: 0, 7.1, 0, nDone + 1
    yHead = nDone + 1 + 0.09 / laneH
    Text: 0, "left", nDone + 0.5, "half", "Source"
    Text: 5.05, "left", nDone + 0.5, "half", fixed$(sourceDur, 1)
    Text: 5.05, "left", yHead, "half", "s"
    Text: 5.50, "left", yHead, "half", "units"
    Text: 5.90, "left", yHead, "half", "link r"
    Text: 6.30, "left", yHead, "half", "first-last r"
    Text: 6.85, "left", yHead, "half", "source"
    for k to nDone
        yk = nDone - k + 0.5
        Text: 0, "left", yk, "half", string$(k) + "  " + itSettings$[k]
        Text: 5.05, "left", yk, "half", fixed$(object[sumT, k, "output_s"], 1)
        Text: 5.50, "left", yk, "half", string$(object[sumT, k, "units"])
        selectObject: sumT
        a$ = Get value: k, "mean_link_r"
        b$ = Get value: k, "first_last_r"
        Text: 5.90, "left", yk, "half", a$
        Text: 6.30, "left", yk, "half", b$
        Text: 6.85, "left", yk, "half", fixed$(100 * object[sumT, k, "source_coverage"], 0) + " \% "
    endfor
    Font size: 7
    Select inner viewport: 0.6, 7.7, oy + 0.08, oy + 0.3
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", "##E. Iteration overview##  colour: place of the material in the source  |  white: silence  |  last column: share of the source still used"
    Font size: 10
    Select outer viewport: 0, 8, 0, oBot + 0.34
endif


# ---- report ----
appendInfoLine: ""
appendInfoLine: "=== RESULT", if nIter > 1 then " (iteration " + string$(iterNow) + ", the last one completed)" else "" fi, " ==="
if fileReadable(statsTxt$)
    appendInfoLine: "Status:        ", status$, if reason$ <> "" and reason$ <> "?" then " - " + reason$ else "" fi
    if adapted$ <> "" and adapted$ <> "?"
        appendInfoLine: "Adapted:       ", adapted$
    endif
    @sf: "window_s", 3
    if fallback$ <> ""
        appendInfoLine: "FALLBACK:      ", fallback$
    endif
    if isPhrase
        @sf: "phrase_dur_min", 2
        a$ = sf.r$
        @sf: "phrase_dur_median", 2
        b$ = sf.r$
        @sf: "phrase_dur_max", 2
        c$ = sf.r$
        appendInfoLine: "Phrases:       ", nPhrases, " from ", segMethod$, " | durations ", a$, " / ", b$, " / ", c$, " s (min / median / max)"
        if unitStr$ = "phrase_auto"
            @sf: "min_phrase_s", 2
            a$ = sf.r$
            @sf: "max_phrase_s", 1
            b$ = sf.r$
            @sf: "pause_threshold_db", 1
            appendInfoLine: "Segmentation:  phrase length ", a$, " - ", b$, " s | pause threshold ", sf.r$, " dB | phrase detail ", fixed$(phrase_detail, 0)
            @sf: "n_boundary_pause", 0
            a$ = sf.r$
            @sf: "n_boundary_change", 0
            b$ = sf.r$
            @sf: "n_boundary_duration", 0
            appendInfoLine: "Boundaries:    ", a$, " pauses, ", b$, " acoustic changes (found in the sound) | ", sf.r$, " set by length or Phrase detail"
        endif
        appendInfoLine: "Analysed:      matched on ", matchLabel$, " (contours on a shared grid; duration and pauses kept) | links: mutual ", kLinks, " nearest"
    elsif engineStr$ = "path"
        appendInfoLine: "Analysed:      matched on ", matchLabel$, ", ", sf.r$, " s windows (panel A shows ", featLabel$, ")"
    else
        appendInfoLine: "Analysed:      ", featLabel$, ", ", sf.r$, " s windows"
    endif
    @sf: "n_gesture_windows", 0
    a$ = sf.r$
    @sf: "n_windows", 0
    b$ = sf.r$
    @sf: "n_flat_windows", 0
    c$ = sf.r$
    @sf: "n_undefined_windows", 0
    d$ = sf.r$
    if isPhrase
        @sf: "typical_link_distance", 3
        appendInfoLine: "Relations:     typical nearest phrase distance ", sf.r$
    elsif engineStr$ = "path"
        @sf: "typical_link_distance", 3
        appendInfoLine: "Windows:       ", a$, " of ", b$, " are candidates (at least 80% sounding) | typical nearest distance ", sf.r$
    else
        appendInfoLine: "Windows:       ", a$, " of ", b$, " carry a gesture (", c$, " flat, ", d$, " touch silence)"
    endif
    @sf: "n_lineages", 0
    a$ = sf.r$
    @sf: "n_significant", 0
    b$ = sf.r$
    @sf: "n_raw_chains_ge3", 0
    c$ = sf.r$
    if engineStr$ = "path"
        @statNum: "untested_paths"
        nExtra = statNum.result
        appendInfoLine: "Paths used:    ", a$, if nExtra <> undefined and nExtra > 0 and not untested then " (the order test covers path 1 only)" else "" fi
    else
        appendInfoLine: "Lineages:      ", a$, " distinct (from ", c$, " raw chains of 3+), ", b$, " beyond chance"
    endif
    if untested
        appendInfoLine: "Order test:    off (tick Order test to run it; the path stays the same)"
    else
        @sf: "shuffle_versions", 0
        a$ = sf.r$
        @stat: "shuffle_exact"
        if stat.result$ = "1"
            a$ = a$ + " (every possible order)"
        endif
        @sf: "null_longest_median", 1
        b$ = sf.r$
        @sf: "null_longest_max", 0
        c$ = sf.r$
        if isPhrase
            appendInfoLine: "Order test:    ", a$, " other orders of the same phrases searched the same way; their best path: median ", b$, ", max ", c$, " phrases"
        elsif engineStr$ = "path"
            appendInfoLine: "Order test:    ", a$, " time-shuffled versions searched the same way; their best path: median ", b$, ", max ", c$, " gestures"
        else
            appendInfoLine: "Chance test:   ", a$, " time-shuffled versions; their longest chain: median ", b$, ", max ", c$
        endif
    endif
    @stat: "sel_length"
    if stat.result$ <> "?"
        @sf: "sel_length", 0
        a$ = sf.r$
        @stat: "sel_kind"
        b$ = stat.result$
        @sf: "sel_p", 3
        c$ = sf.r$
        if engineStr$ = "path"
            @stat: "sel_direction"
            appendInfoLine: "Path used:     ", a$, " generations, ", b$, ", evolve toward ", if stat.result$ = "cumulative" then "cumulative change" else replace$(stat.result$, "_", " ", 0) fi, if untested then "" else ", order p = " + c$ fi
            if isPhrase
                @stat: "sel_phrases"
                a$ = stat.result$
                @sf: "sel_duration_ratio", 2
                appendInfoLine: "Phrases used:  ", a$, " (numbers as in the phrase TextGrid) | longest / shortest duration ", sf.r$, "x"
            endif
        else
            appendInfoLine: "Lineage used:  ", a$, " generations, ", b$, ", chance p = ", c$
        endif
        @sf: "sel_mean_link_corr", 3
        a$ = sf.r$
        @sf: "sel_min_link_corr", 3
        b$ = sf.r$
        @sf: "sel_end_corr", 3
        c$ = sf.r$
        if simStr$ = "shape"
            appendInfoLine: "Shape r:       links mean ", a$, " (weakest ", b$, ") | first vs last ", c$, if engineStr$ = "path" and matchStr$ = "all" then " (mean over the three features)" else "" fi
        else
            @sf: "sel_mean_link_dist", 3
            appendInfoLine: "Link distance: mean ", sf.r$, " (absolute feature units x sqrt(window cells))"
        endif
        @stat: "sel_acoustic_trend"
        a$ = stat.result$
        @stat: "sel_acoustic_confidence"
        if stat.result$ <> "-" and stat.result$ <> ""
            a$ = a$ + " (" + stat.result$ + ")"
        endif
        @stat: "sel_acoustic_detail"
        appendInfoLine: "Sound change:  ", a$, " - ", stat.result$
        @sf: "sel_drift_ratio", 2
        a$ = sf.r$
        @sf: "sel_monotonicity", 2
        b$ = sf.r$
        @sf: "sel_span_s", 2
        c$ = sf.r$
        @sf: "sel_first_start", 3
        d$ = sf.r$
        @sf: "sel_last_start", 3
        e$ = sf.r$
        appendInfoLine: "Drift:         ratio ", a$, " | steadiness ", b$, " | span ", c$, " s (", d$, " s -> ", e$, " s)"
        if modeStr$ = "guided"
            @sf: "anchor_window_start", 3
            a$ = sf.r$
            @sf: "anchor_position", 0
            b$ = sf.r$
            appendInfoLine: "Anchor window: starts ", a$, " s, generation ", b$, " of this lineage"
        endif
        if modeStr$ = "branching" or modeStr$ = "montage"
            @sf: "used_lineages", 0
            appendInfoLine: "Lineages used: ", sf.r$
        endif
        if modeStr$ = "branching"
            @stat: "branch_root_ratios"
            appendInfoLine: "Branch roots:  first-gesture distance to the root lineage's (x typical): ", stat.result$
        endif
    endif
endif
if nRows > 0
    @stat: "timing_note"
    if stat.result$ <> "" and stat.result$ <> "?"
        appendInfoLine: "Timing:        ", stat.result$
    endif
    @statNum: "pulse_s"
    if statNum.result <> undefined and layoutIdx >= 4
        appendInfoLine: "Pulse:         ", fixed$(statNum.result, 3), " s"
    endif
endif
for iV to nVer
    appendInfoLine: "Output:        ", resultName$[iV], " | ", fixed$(verDur#[iV], 3), " s | ", nRows, if isPhrase then " phrases" else " gestures" fi, " | peak ", fixed$(verPeak[iV], 4)
endfor
# ---- optional TextGrid of the analysed phrases (path members marked) ----
phraseTg = 0
if isPhrase and unitIdx > 1 and make_phrase_textgrid and fileReadable(phrTsv$)
    phT = Read Table from tab-separated file: phrTsv$
    nPh = Get number of rows
    phS# = zero# (nPh)
    phE# = zero# (nPh)
    for i to nPh
        phS#[i] = Get value: i, "start"
        phE#[i] = Get value: i, "end"
    endfor
    for i to nPh
        phLab$[i] = Get value: i, "label"
        phTag$[i] = ""
    endfor
    removeObject: phT
    if fileReadable(memTsv$)
        mT = Read Table from tab-separated file: memTsv$
        nM = Get number of rows
        for k to nM
            ms = Get value: k, "start"
            ml = Get value: k, "lineage"
            mg = Get value: k, "generation"
            for i to nPh
                if abs(phS#[i] - ms) < 1e-6
                    phTag$[i] = phTag$[i] + " | path " + string$(ml) + " gen " + string$(mg)
                endif
            endfor
        endfor
        removeObject: mT
    endif
    phraseTg = Create TextGrid: srcStart, srcEnd, "phrases", ""
    Rename: origName$ + "_GLC_phrases"
    lastB = srcStart
    for i to nPh
        if phS#[i] > lastB + 1e-6 and phS#[i] < srcEnd - 1e-6
            nocheck Insert boundary: 1, phS#[i]
            lastB = phS#[i]
        endif
        if phE#[i] > lastB + 1e-6 and phE#[i] < srcEnd - 1e-6
            nocheck Insert boundary: 1, phE#[i]
            lastB = phE#[i]
        endif
        iv = Get interval at time: 1, (phS#[i] + phE#[i]) / 2
        Set interval text: 1, iv, phLab$[i] + phTag$[i]
    endfor
    appendInfoLine: "Phrase TextGrid: ", origName$, "_GLC_phrases (", nPh, " phrases; path members marked)"
endif
@cleanUpTempFiles
if nIter > 1
    appendInfoLine: ""
    appendInfoLine: "=== ITERATIONS (", nDone, " of ", nIter, " completed, ", fixed$(totalSec, 1), " s) ==="
    selectObject: sumT
    for k to nDone
        a$ = Get value: k, "mean_link_r"
        b$ = Get value: k, "first_last_r"
        c$ = Get value: k, "evolution"
        appendInfoLine: k, ". ", itSettings$[k], ": ", fixed$(object[sumT, k, "input_s"], 2), " s -> ", fixed$(object[sumT, k, "output_s"], 2), " s | ", object[sumT, k, "units"], " units | link r ", a$, ", first-last r ", b$, " | ", c$, " | silence ", fixed$(object[sumT, k, "inserted_silence_s"], 1), " s | source ", fixed$(100 * object[sumT, k, "source_coverage"], 0), "%"
    endfor
    if stopReason$ <> ""
        appendInfoLine: "Stopped early: ", stopReason$
    endif
    appendInfoLine: "Tables: ", sourceName$, "_", seriesTag$, "_iterations, ", sourceName$, "_", seriesTag$, "_trace", if timing = 6 then " (trace of the last iteration: compact layout)" else "" fi
    if nDone = 0
        removeObject: sumT, traceT
    endif
endif

# Assemble the completed reconstructions in chronological iteration order.
# Include the final layouts once each (the first is already the final iteration).
# Do this before optionally deleting the intermediate Sounds. No extra fades,
# overlaps, silence or normalization: preserve each completed Sound as made.
seriesSound = 0
nSeries = 0
layoutLab$[1] = "Compact"
layoutLab$[2] = "Original timing"
layoutLab$[3] = "Expanded"
layoutLab$[4] = "Rearticulated"
if nIter > 1 and nDone > 0
    for k to nDone - 1
        nSeries = nSeries + 1
        seriesIds[nSeries] = itSound[k]
        secIter[nSeries] = k
        secLayout[nSeries] = 0
    endfor
endif
for iV to nVer
    nSeries = nSeries + 1
    seriesIds[nSeries] = verId#[iV]
    secIter[nSeries] = iterNow
    secLayout[nSeries] = if nVer = 4 then iV else 0 fi
endfor
for k to nSeries
    selectObject: seriesIds[k]
    secN[k] = Get number of samples
    secLab$[k] = "I" + if secIter[k] < 10 then "0" else "" fi + string$(secIter[k])
    if secLayout[k] > 0
        secLab$[k] = secLab$[k] + " " + layoutLab$[secLayout[k]]
    endif
endfor
if nSeries > 1
    selectObject: seriesIds[1]
    for k from 2 to nSeries
        plusObject: seriesIds[k]
    endfor
    seriesSound = Concatenate
    if nIter > 1
        Rename: sourceName$ + "_" + seriesTag$ + "_Concatenated"
    else
        Rename: sourceName$ + "_GLC_Concatenated"
    endif
    seriesDur = Get total duration
    appendInfoLine: "Concatenated result: ", selected$("Sound"), " | ", nSeries, " Sounds | ", fixed$(seriesDur, 3), " s"
elsif nSeries = 1
    seriesSound = seriesIds[1]
endif
if seriesSound > 0
    # where every section lies: counted in samples of the Sound itself
    selectObject: seriesSound
    seriesStart = Get start time
    seriesEnd = Get end time
    seriesDur = seriesEnd - seriesStart
    seriesDx = Get sampling period
    secT1[0] = seriesStart
    for k to nSeries
        secT0[k] = secT1[k - 1]
        secT1[k] = secT0[k] + secN[k] * seriesDx
    endfor
endif

# ---- F. complete composition: the waveform of the Sound that is played ----
# Sections are placed by their numbers of samples in the concatenated Sound.
# Channels are drawn over each other on one axis; the Sound is not changed.
procedure sectionColour: .k, .layout
    .m = ((.k - 1) mod 10) + 1
    .r# = { 0.85, 0.99, 0.85, 0.92, 0.97, 0.82, 0.98, 0.89, 0.90, 0.94 }
    .g# = { 0.90, 0.90, 0.95, 0.87, 0.94, 0.94, 0.87, 0.93, 0.90, 0.88 }
    .b# = { 0.98, 0.82, 0.87, 0.95, 0.80, 0.95, 0.89, 0.78, 0.90, 0.81 }
    # the four layouts of one iteration: one hue, growing deeper
    .w = if .layout = 0 then 1 else 0.4 + 0.45 * .layout fi
    .c$ = "{" + fixed$(1 - .w * (1 - .r#[.m]), 3) + ", " + fixed$(1 - .w * (1 - .g#[.m]), 3) + ", " + fixed$(1 - .w * (1 - .b#[.m]), 3) + "}"
endproc

if seriesSound > 0 and nRows > 0 and (nIter = 1 or nDone > 0) and (draw_visualization or overviewDrawn)
    if overviewDrawn
        fy = oBot + 0.34
    elsif draw_visualization
        fy = 8.55
    else
        fy = 0.1
        Erase all
    endif
    fLab = fy + 0.18
    fTop = fLab + 0.27
    fBot = fTop + if overviewDrawn and draw_visualization then 0.74 else 0.95 fi
    # peak over all channels (one Sound per channel, removed after drawing)
    fPk = 1e-6
    for ch to nChannels
        selectObject: seriesSound
        if nChannels > 1
            fCh[ch] = Extract one channel: ch
        else
            fCh[ch] = Copy: "glc_viz"
        endif
        chPk = Get absolute extremum: 0, 0, "none"
        fPk = max(fPk, chPk)
    endfor
    fPk = 1.1 * fPk
    Solid line
    Line width: 1
    Font size: 7
    Select inner viewport: 0.6, 7.7, fTop, fBot
    Axes: seriesStart, seriesEnd, -fPk, fPk
    for k to nSeries
        @sectionColour: secIter[k], secLayout[k]
        Paint rectangle: sectionColour.c$, secT0[k], secT1[k], -fPk, fPk
    endfor
    Colour: "{0.20, 0.20, 0.25}"
    for ch to nChannels
        Select inner viewport: 0.6, 7.7, fTop, fBot
        selectObject: fCh[ch]
        Draw: 0, 0, -fPk, fPk, "no", "Curve"
        removeObject: fCh[ch]
    endfor
    Select inner viewport: 0.6, 7.7, fTop, fBot
    Axes: seriesStart, seriesEnd, -fPk, fPk
    for k from 2 to nSeries
        # solid: next iteration; dashed: next layout of the same iteration
        Colour: "{0.75, 0.15, 0.15}"
        if secIter[k] = secIter[k - 1]
            Dashed line
        endif
        Draw line: secT0[k], -fPk, secT0[k], fPk
        Solid line
    endfor
    Colour: "Black"
    Draw inner box
    @niceStep: seriesDur, 8
    Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
    Text bottom: "yes", "Time in the complete composition (s)"
    # labels: name and duration above each section; where sections are narrow
    # the labels are moved apart and a line leads to the section
    Font size: 6
    Select inner viewport: 0.6, 7.7, fLab, fTop
    Axes: 0, 7.1, 0, 1
    fGap = 0.06
    for k to nSeries
        secDur$[k] = fixed$(secT1[k] - secT0[k], if secT1[k] - secT0[k] < 9.95 then 2 else 1 fi) + " s"
        fW1 = Text width (world coordinates): secLab$[k]
        fW2 = Text width (world coordinates): secDur$[k]
        labW[k] = max(fW1, fW2) + fGap
        secX[k] = 7.1 * ((secT0[k] + secT1[k]) / 2 - seriesStart) / seriesDur
        labX[k] = max(secX[k], labW[k] / 2)
        if k > 1
            labX[k] = max(labX[k], labX[k - 1] + (labW[k - 1] + labW[k]) / 2)
        endif
    endfor
    fRight = 7.1
    for q to nSeries
        k = nSeries + 1 - q
        labX[k] = min(labX[k], fRight - labW[k] / 2)
        fRight = labX[k] - labW[k] / 2
    endfor
    for k to nSeries
        Colour: "{0.15, 0.15, 0.20}"
        Text: labX[k], "centre", 0.80, "half", secLab$[k]
        Colour: "{0.40, 0.40, 0.45}"
        Text: labX[k], "centre", 0.42, "half", secDur$[k]
        Draw line: labX[k], 0.20, secX[k], 0
    endfor
    Colour: "Black"
    Font size: 7
    Select inner viewport: 0.6, 7.7, fy, fLab
    Axes: 0, 1, 0, 1
    fHead$ = "##F. Complete composition" + if nIter > 1 then ": iterative development" else "" fi + "##  "
    if nSeries = 1
        fHead$ = fHead$ + "one Sound"
    else
        fHead$ = fHead$ + string$(nSeries) + " Sounds joined in order"
    endif
    fHead$ = fHead$ + "  |  total " + fixed$(seriesDur, 2) + " s"
    if nChannels > 1
        fHead$ = fHead$ + "  |  " + string$(nChannels) + " channels overlaid"
    endif
    Text: 0.5, "centre", 0.5, "half", fHead$
    Font size: 10
    Select outer viewport: 0, 8, 0, fBot + 0.35
endif

if nIter > 1 and not keep_intermediate_Sounds
    for k to nDone - 1
        removeObject: itSound[k]
    endfor
endif

# Play only once, after all completed Sounds have been assembled.
if seriesSound > 0
    selectObject: seriesSound
    if play_result
        Play
    endif
else
    selectObject: origSound
endif
