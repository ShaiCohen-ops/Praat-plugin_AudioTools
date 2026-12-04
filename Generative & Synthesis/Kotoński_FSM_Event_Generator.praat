# ============================================================
# Praat AudioTools - Kotonski_FSM_Event_Generator.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.0.2 - maintenance (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# KOTONSKI-INFORMED EVENT, MONTAGE AND STRUCTURE GENERATOR
#
# WHAT THIS SCRIPT IS
# -------------------
# A source-informed procedural model and a contemporary compositional
# environment. It is NOT a reconstruction of Wlodzimierz Kotonski's tape
# works and does not reproduce any historical realization. Three historically
# documented principles drive three different planners that share one
# event plan, one renderer and one score-drawing layer:
#
#   Preset 1  Etude-inspired       serial organisation of one parent sound
#   Preset 2  Microstructures-insp. fragment identity, loops, superposition
#   Preset 3  AELA-inspired        interdependent stochastic structures
#   Presets 4-6                    the v1.6.1 finite-state field, unchanged
#
# GENERATION PROFILES (presets 1-3)
#   Source-informed     documented procedures + labelled interpretations
#   Creative extension  documented principles extended beyond the sources
#   Legacy FSM (v1.6.1) the previous behaviour, kept for comparison
# Microstructures has NO primary source in the supplied archive, so it has no
# Source-informed profile: that choice runs the Creative extension and the
# Info window says so.
#
# EVIDENCE CLASSES (used in the code, the Info window and the report)
#   [D] source-documented          [M] mathematically derived from [D]
#   [I] interpretive resolution    [E] compositional extension
#   [T] technical adaptation
#
# PRIMARY SOURCES (file keys refer to the source archive)
#   Etude: "Etiuda na jedno uderzenie w talerz / Study for One Cymbal Stroke /
#     Etude auf einen Beckenschlag", concrete music, composed 1959 (score
#     p. 7); (c) 1963 PWM Krakow (PWM 4880); the copy used is Wyd. I, printing
#     finished XII 1972; 2'41". Instructions PL/EN/DE = ms_5/ms_6/ms_7, score
#     = ms_8-ms_18.
#   AELA: "muzyka elektroniczna", composed 1970 (premiere 21 IX 1970, Warsaw
#     Autumn; realised with Eugeniusz Rudnik Jan 1969 - Jun 1970); score
#     (c) 1975 PWM 7398 / Moeck, Celle, printed VII 1975. AELA is a
#     "descriptive programme of a family of electronic pieces"; the score is a
#     graphic image of its FIRST version; detailed instructions are published
#     for Episode I only (PL Untitled1-8, EN Untitled9-16, DE Untitled17-24).
#
# SOURCE-TO-IMPLEMENTATION SUMMARY (full table in the delivery notes)
#   Etude  [D] pitch levels 75,111,162,237,345,500,727,1048,1524,2217,3525 Hz
#          [D] ratio 16:11 about 500 Hz; [M] 500*(16/11)^n differs from the
#              print by -2.3 % (75) ... +8.3 % (3525): both systems selectable
#          [D] six band-width categories, (1) whole band > 5 oct ... (6) about
#              a major third; [I] categories 2-5 measured from the score:
#              category c drawn as 2*(6-c) pitch steps; one 16:11 step =
#              0.54 oct, so adjacent categories differ by 2 steps = 1.08 oct
#              (331 raw marks; 232 classified bands after documented
#              exclusions, 228 = 98.3 % inside the matrix; all 253
#              height-classified marks: 228 = 90.1 %); geometric 4 -> 1/3 oct kept
#              as an alternative
#          [D] 21-cell selection matrix (verified cell by cell, PL/EN/DE)
#          [D] time units .25 .30 .40 .55 .75 1.00 1.30 1.65 2.05 2.50 3.00 s
#          [D] six articulations = sound : following rest, 15 %..100 % of the
#              unit; [I] the four inner values (geometric default)
#          [D] 11 grades 3 dB apart, range -35..0 dB, decays to -45 dB,
#              envelopes 20/8/3 dB/s falling + their reverses; [I] boundary
#              policy for the envelopes (see ETUDE ENVELOPE POLICY)
#          [D] four montage layers; [E] their serial rotations and entrances
#   AELA   [D] f = 25 n Hz, n = 1..400; t = 1.3^i s, i = -11..+12;
#              L = n - 61 dB (PL; EN prints -61, DE prints 60 as minimum)
#          [D] stereo R1..R5 = 100/0 70/30 50/50 30/70 0/100 % ENERGY
#          [D] chance systems 1-4; [D] Episode I draws (1)-(18), A, B, C
#          [I] two-dice mapping of 12 values, Ic stop rule (restatement),
#              Ib/Ic pool exhaustion, draw (11) once for all of Ib
#   Micro  [E] everything (no source in the archive)
#
# v2.0 CHANGES: see the CHANGELOG block at the end of this header.
#
# CHANGELOG v2.0
#   - Three separate planners (Etude, Microstructures, AELA) writing one shared
#     event plan (Table) + one breakpoint Table; one renderer; one score layer.
#   - Generation profiles Source-informed / Creative extension / Legacy FSM.
#   - Timing: Native (time units as generated) or Target duration (uniform,
#     reported scaling; Microstructures fills the horizon instead).
#   - Sound source: synthetic parent or a selected Sound (Etude, Micro).
#   - Presets no longer overwrite sample rate, playback, drawing or the global
#     amplitude; preset amplitude trims are applied relative to 0.60.
#     Preset-specific values live in an optional Advanced dialog, pre-filled.
#   - Legacy path = v1.6.1 code. Verified sample-identical to v1.6.1 for all six
#     presets under equal settings in fresh Praat processes (see test report).
#   - Research report (Off / Full / Anonymous) with the draw log and the plan.
#   - Known Praat behaviour documented: randomGauss keeps a cached value that
#     re-seeding does not clear, so v1.6.1 noise is reproducible only in a fresh
#     Praat process. New planners use randomUniform only (same seed twice in one
#     session = identical audio).
#   - One global headroom gain (predicted mix RMS <= 0.30, reported) replaces
#     per-event normalisation; down-only peak protection kept.
#   - Legacy score page: the whole page is selected at the end so that
#     Save/Copy export the full figure (v1.6.1 exported a 0.4-inch strip).
#
# v2.0.1 - CORRECTNESS AND MUSICAL INTEGRITY (after an external review)
#   - Etude: the serial time-unit grid no longer depends on the material.
#     A sound longer than its (transposed) material ends where the material
#     ends; the rest of the unit is silence. Planned and actual sounding
#     durations are stored separately (columns snd / act).
#   - Target duration: Etude/AELA scale onsets, units, rests and envelopes
#     uniformly; Etude materials are generated AFTER timing is final, long
#     enough for the scaled events (never time-stretched or re-pitched).
#     Microstructures shrinks its sections for short targets and then fits
#     the end exactly by scaling onsets only (fragments unchanged).
#     5 s / 40 s / 180 s targets verified.
#   - Selected Sounds that do not start at 0 s (parts extracted with their
#     original times) now work in Microstructures (were silent) and Etude.
#   - AELA Creative: the voice ceiling is checked over each block's whole
#     interval, not only at its maximum; the 180-s limit is hard (a block that
#     would end later is not realised). Native plans above 180 s are refused
#     with an explanation instead of being shortened.
#   - Spatial "Preset default" (new first option): documented R1-R5 stereo for
#     AELA, layer positions for Etude / Microstructures, Mono for presets 4-6
#     and Legacy (the v1.6.1 default). Explicit choices behave as before.
#   - Material level (Advanced): equalize peaks (default) or preserve the
#     natural energy differences of the material family / corpus.
#   - Research report: stable material indices (cell / fragment numbers, not
#     object ids), native and rendered times side by side, planned vs actual
#     sounding durations, the drawn seed when Random seed = 0 (enter it to
#     reproduce), event-level origin classes naming the interpretations used,
#     and the band-width measurement summary (per-band data delivered as
#     Etude_band_measurements.csv).
#   - AELA score: components below -60 dB (Ib/Ic tones start at -63...-75 dB)
#     are drawn as hairlines instead of disappearing.
#
# v2.0.2 - MAINTENANCE (architecture and musical behaviour unchanged)
#   - Praat 6.1.38: the three max() calls on vectors (material levels in
#     Etude and Microstructures, Microstructures summary) are scalar loops.
#   - Etude: output duration = end of the complete serial structure (the
#     last unit including the final layer's terminal rest) + 0.05 s, not the
#     last sounding event. Target duration scales that structural duration.
#     Info reports last sounding end, structural end and output duration.
#   - Band-width measurement: population reconciled (331 raw marks, 232
#     classified bands after documented exclusions, 228 = 98.3 % inside the
#     matrix; 228 / 253 = 90.1 % if the 21 time-label marks are kept);
#     wording corrected (one 16:11 step = 0.54 oct; categories 1.08 oct apart).
#   - Research report: native (procedural plan) and rendered (after scaling
#     or onset fit) times side by side in the structure, block and section
#     tables as well as the event table; draw-log values labelled native.
#
# TESTED ON Praat 6.4.06 and 7.0.03 (Linux, headless). The Advanced dialog
# needs a display: keep "Advanced settings" off for batch / command-line runs.
# Requires Praat 6.3 or later (optionmenu fields in the Advanced dialog).
# ============================================================

form Kotonski-Informed Event Generator v2.0.2
    optionmenu Preset 1
        option Etude-inspired Serial Parameter Field
        option Microstructures-inspired Fragment Montage
        option Aela-inspired 25-Hz Sine Field
        option Sparse Point Field
        option Dense Mixed State Field
        option Custom Finite-State Field
    optionmenu Generation_profile 1
        option Source-informed
        option Creative extension
        option Legacy FSM (v1.6.1)
    optionmenu Sound_source 1
        option Synthetic material
        option Selected Sound object
    optionmenu Timing 1
        option Native timing
        option Target duration
    positive Target_duration_s 40
    integer Random_seed 0
    optionmenu Spatial_mode 1
        option Preset default
        option Mono
        option Event Spread
        option State Positions
    real Global_amplitude 0.60
    integer Sample_rate_Hz 44100
    boolean Advanced_settings 0
    optionmenu Research_report 1
        option Off
        option Full
        option Anonymous
    boolean Peak_protection 1
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ---------------------------------------------------------------------------
# SELECTED SOUND (captured before any object is created)
# ---------------------------------------------------------------------------
srcSoundId = 0
srcSoundName$ = ""
nSelSound = numberOfSelected ("Sound")
if nSelSound = 1
    srcSoundId = selected ("Sound")
    srcSoundName$ = selected$ ("Sound")
endif

# ---------------------------------------------------------------------------
# ENGINE ROUTING
#   engine$ = "legacy" | "etude" | "micro" | "aela"
# ---------------------------------------------------------------------------
profileNote$ = ""
if preset >= 4
    engine$ = "legacy"
    if generation_profile <> 3
        profileNote$ = "Presets 4-6 always run the v1.6.1 finite-state engine; the profile setting does not apply."
    endif
elsif generation_profile = 3
    engine$ = "legacy"
elsif preset = 1
    engine$ = "etude"
elsif preset = 2
    engine$ = "micro"
    if generation_profile = 1
        profileNote$ = "Microstructures has no primary source in the archive: Source-informed is not offered, the Creative extension was run."
        generation_profile = 2
    endif
else
    engine$ = "aela"
endif
if generation_profile = 1
    profile$ = "Source-informed"
elsif generation_profile = 2
    profile$ = "Creative extension"
else
    profile$ = "Legacy FSM (v1.6.1)"
endif
sourceInformed = (generation_profile = 1)

# Spatial: "Preset default" = Mono for the v1.6.1 engine (its own default),
# documented R1-R5 stereo for AELA, layer positions for Etude/Microstructures.
# Internally spatial_mode keeps the v1.6.1 meaning 1 Mono, 2 Spread, 3 Positions.
spatialChoice = spatial_mode
if spatialChoice = 1
    if engine$ = "legacy"
        spatial_mode = 1
    elsif engine$ = "aela"
        spatial_mode = 2
    else
        spatial_mode = 3
    endif
else
    spatial_mode = spatialChoice - 1
endif

usesSource = (engine$ = "etude" or engine$ = "micro") and sound_source = 2
if sound_source = 2 and not usesSource
    if profileNote$ <> ""
        profileNote$ = profileNote$ + " "
    endif
    profileNote$ = profileNote$ + "Sound source 'Selected Sound' applies only to the Etude and Microstructures planners; ignored here."
endif
if usesSource and nSelSound <> 1
    exitScript: "Sound source 'Selected Sound object': select exactly one Sound in the Objects window first (", nSelSound, " selected)."
endif

# ---------------------------------------------------------------------------
# BASIC VALIDATION (shared)
# ---------------------------------------------------------------------------
if sample_rate_Hz < 8000 or sample_rate_Hz > 192000
    exitScript: "Sample rate must be between 8000 and 192000 Hz."
endif
if global_amplitude <= 0 or global_amplitude > 2
    exitScript: "Global amplitude must be > 0 and <= 2."
endif
if random_seed < 0
    exitScript: "Random seed must be 0 (unpredictable) or a positive integer."
endif
if target_duration_s <= 0 or target_duration_s > 180
    exitScript: "Target duration must be > 0 and <= 180 s."
endif
ampTrimRef = 0.60

# ===========================================================================
# MAIN FLOW
# ===========================================================================
sr = sample_rate_Hz
safeTop = 0.45 * sr

if engine$ = "legacy"
    @runLegacy
    finalSound = master
    if research_report > 1
        appendInfoLine: "Research report: the Legacy FSM engine keeps the v1.6.1 Info output only."
    endif
else
    # ---------------------------------------------------------------- seed
    # Seed 0 = unpredictable, but the drawn seed is reported so that the run
    # can be reproduced by entering it (the v1.6.1 engine keeps its own rule).
    seedWasFixed = 1
    if random_seed > 0
        effectiveSeed = random_seed
        seedLabel$ = "seed " + string$ (random_seed)
    else
        random_initializeSafelyAndUnpredictably ()
        effectiveSeed = randomInteger (1, 2000000000)
        seedLabel$ = "seed 0 -> drawn " + string$ (effectiveSeed) + " (enter it to reproduce)"
    endif
    random_initializeWithSeedUnsafelyButPredictably (effectiveSeed)
    global_amp = global_amplitude
    stereo = (spatial_mode > 1)

    # ----------------------------------------------------- engine settings
    if engine$ = "aela"
        @aelaSettings
    elsif engine$ = "etude"
        @etudeSettings
    else
        @microSettings
    endif

    # ------------------------------------------------------------- plan
    swReset = stopwatch
    @initPlan
    if engine$ = "aela"
        @aelaEpisodeI
        if not sourceInformed and aelaInvalid = 0
            @aelaChain
        endif
    elsif engine$ = "etude"
        @etudePlan
    else
        @microPlan
    endif
    @planEnd
    nativeLastSound = planEnd.t
    # structural end: for Etude the end of the last serial unit, including
    # the terminal rest of the last layer; for AELA and Microstructures the
    # structure ends with its last sound
    nativeStructEnd = nativeLastSound
    if engine$ = "etude"
        for .ly to nLayers
            nativeStructEnd = max (nativeStructEnd, layerEnd# [.ly])
        endfor
    endif
    nativeEnd = nativeStructEnd
    if nEv = 0 or nativeEnd <= 0
        if seedWasFixed
            random_initializeSafelyAndUnpredictably ()
        endif
        exitScript: "The plan produced no sounding event."
    endif

    # ----------------------------------------------------- resource limit
    if timing = 1 and nativeEnd > 180
        if seedWasFixed
            random_initializeSafelyAndUnpredictably ()
        endif
        exitScript: "The plan's native length is " + fixed$ (nativeEnd, 1) + " s, above the 180-s limit. Nothing was shortened. Reduce layer passes, layers, cells or sections, or choose Target duration."
    endif

    # ----------------------------------------------------------- timing
    timeScale = 1
    onsetFit = 1
    if engine$ = "micro"
        secStart0# = secStart#
    endif
    timingLabel$ = "Native timing (no scaling)"
    if timing = 2 and engine$ <> "micro"
        timeScale = target_duration_s / nativeEnd
        @scalePlanTime: timeScale
        timingLabel$ = "Target duration: uniform time scaling x " + fixed$ (timeScale, 5) + " of onsets, units, rests and envelopes (slopes scale by 1/x); pitch and materials unchanged"
        @noteAdd: "T", timingLabel$
    elsif timing = 2
        @fitOnsets: target_duration_s
        onsetFit = fitOnsets.k
        secStart0# = secStart#
        for .m to nLoopMark
            loopMarkT# [.m] = loopMarkT# [.m] * onsetFit
        endfor
        for .s to nSec
            secStart# [.s] = secStart# [.s] * onsetFit
        endfor
        timingLabel$ = "Target duration: horizon filled, then onsets scaled x " + fixed$ (onsetFit, 5) + " (fragments unchanged)"
        @noteAdd: "T", timingLabel$
    endif

    # ------------------------------------- materials after timing is final
    if engine$ = "etude"
        selectObject: planTab
        .need = 0
        for .e to nEv
            .on = Get value: .e, "onset"
            .en = Get value: .e, "end"
            .need = max (.need, .en - .on)
        endfor
        @etudeMaterials: .need
    endif
    @clipToMaterials
    if clipCount > 0
        @noteAdd: "E", string$ (clipCount) + " sounding portions end early because their material is shorter; the remainder of the unit is silence (onsets and units unchanged)."
    endif
    @planEnd
    lastSound = planEnd.t
    if engine$ = "etude"
        structEnd = nativeStructEnd * timeScale
    else
        structEnd = lastSound
    endif
    # output = complete structure + 50-ms safety margin
    totalDur = max (structEnd, lastSound) + 0.05
    planSec = stopwatch

    # ----------------------------------------------------------- render
    @computeHeadroom: totalDur
    headroom = computeHeadroom.hr
    if headroom < 1
        @noteAdd: "T", "Global plan headroom " + fixed$ (20 * log10 (headroom), 2) + " dB (predicted mix RMS <= 0.30); relative levels untouched."
    endif
    if stereo
        nCh = 2
    else
        nCh = 1
    endif
    master = Create Sound from formula: "Kotonski_v2_" + engine$, nCh, 0, totalDur, sr, "0"
    @renderPlan: master, global_amp * headroom, stereo, totalDur
    renderSec = stopwatch

    selectObject: master
    preProtectPeak = Get absolute extremum: 0, 0, "None"
    protectionApplied = 0
    if peak_protection and preProtectPeak > 0.92
        Scale peak: 0.92
        protectionApplied = 1
    endif
    finalPeak = Get absolute extremum: 0, 0, "None"
    finalRMS = Get root-mean-square: 0, 0
    if finalRMS = undefined
        @noteAdd: "T", "INVALID OUTPUT: the rendered Sound contains undefined samples. Please report seed and settings."
    endif
    finalDuration = Get total duration
    if seedWasFixed
        random_initializeSafelyAndUnpredictably ()
    endif
    finalSound = master
    if engine$ = "aela"
        Rename: "Kotonski_AELA_" + replace$ (profile$, " ", "_", 0)
    elsif engine$ = "etude"
        Rename: "Kotonski_Etude_" + replace$ (profile$, " ", "_", 0)
    else
        Rename: "Kotonski_Microstructures_Creative"
    endif

    @writeInfo
    if draw_visualization
        if engine$ = "aela"
            @drawAela
        elsif engine$ = "etude"
            @drawEtude
        else
            @drawMicro
        endif
    endif
    if research_report > 1
        @writeReport
    endif
    @cleanupNew
endif

if profileNote$ <> ""
    appendInfoLine: ""
    appendInfoLine: "NOTE: ", profileNote$
endif
selectObject: finalSound
if play_result
    Play
endif
selectObject: finalSound

# ===========================================================================
# PROCEDURES
# ===========================================================================
procedure aelaSettings
    icRule = 1
    levelMapping = 1
    exhaustPolicy = 1
    chainMaxLinks = 4
    chainSweeps = 1
    voiceCeiling = 70
    if advanced_settings
        beginPause: "AELA planner - interpretive choices"
            comment: "Defaults are the approved interpretations; alternatives are reported as such."
            optionmenu: "Ic stop rule", icRule
                option: "Restatement: first point after Ib ends"
                option: "Literal: sum from C exceeds Ib span from B"
            optionmenu: "Ia twelve-value mapping", levelMapping
                option: "Two dice + one coin"
                option: "Binomial(11, 1/2)"
            optionmenu: "Pool exhaustion", exhaustPolicy
                option: "Last block takes the remainder (partial)"
                option: "Block that does not fit is not formed"
            if not sourceInformed
                comment: "Creative extension"
                integer: "Chain max links", chainMaxLinks
                boolean: "Chain sweeps", chainSweeps
                integer: "Voice ceiling", voiceCeiling
            endif
        endPause: "Run", 1
    endif
    if chainMaxLinks < 0 or chainMaxLinks > 12
        exitScript: "Chain links must be 0..12."
    endif
    if voiceCeiling < 21 or voiceCeiling > 400
        exitScript: "Voice ceiling must be 21..400 (Ia alone has 21 tones)."
    endif
    if icRule = 1
        icRule$ = "restatement (first point after Ib ends) [I]"
    else
        icRule$ = "literal sum rule [I alternative]"
    endif
    if levelMapping = 1
        levelMapping$ = "two dice + coin [I]"
    else
        levelMapping$ = "Binomial(11,1/2) [I alternative]"
    endif
    if exhaustPolicy = 1
        exhaust$ = "partial final block [I]"
    else
        exhaust$ = "block that does not fit is not formed [I alternative]"
    endif
endproc

procedure cleanupNew
    if research_report = 1
        removeObject: planTab, bpTab, drawTab, noteTab
        if engine$ = "aela"
            removeObject: structTab, blockTab
        endif
    endif
    if engine$ = "etude" or engine$ = "micro"
        @removeMaterials
    endif
endproc

# ===========================================================================
# INFO WINDOW SUMMARY (always) and RESEARCH REPORT (optional)
# ===========================================================================
procedure writeInfo
    clearinfo
    writeInfoLine: "=============================================="
    appendInfoLine: "  KOTONSKI-INFORMED GENERATOR v2.0.2"
    appendInfoLine: "=============================================="
    if engine$ = "aela"
        .p$ = "AELA-inspired 25-Hz Sine Field"
    elsif engine$ = "etude"
        .p$ = "Etude-inspired Serial Parameter Field"
    else
        .p$ = "Microstructures-inspired Fragment Montage"
    endif
    appendInfoLine: "Preset: ", .p$
    appendInfoLine: "Profile: ", profile$, "   (source-informed procedural model, not a reconstruction)"
    appendInfoLine: "Randomness: ", seedLabel$
    appendInfoLine: "Timing: ", timingLabel$
    if stereo
        .sp$ = "stereo"
    else
        .sp$ = "mono reduction"
    endif
    appendInfoLine: "Output: ", .sp$, ", ", sr, " Hz, ", fixed$ (finalDuration, 3), " s, ", nEv, " sounding events"
    if engine$ = "aela"
        @aelaInfo
    elsif engine$ = "etude"
        @etudeInfo
    else
        @microInfo
    endif
    appendInfoLine: ""
    appendInfoLine: "--- Level and rendering ---"
    appendInfoLine: "Global amplitude ", fixed$ (global_amp, 3), " x plan headroom ", fixed$ (headroom, 4), " (", fixed$ (20 * log10 (headroom), 2), " dB; rule: predicted mix RMS <= 0.30 [T])"
    appendInfoLine: "Peak before protection ", fixed$ (preProtectPeak, 4), ", final peak ", fixed$ (finalPeak, 4), ", RMS ", fixed$ (finalRMS, 4), if protectionApplied then " (down-only peak protection applied)" else "" fi
    appendInfoLine: "Plan ", fixed$ (planSec, 2), " s (incl. material preparation); render ", fixed$ (renderSec, 2), " s (stopwatch)"
    if nNote > 0
        appendInfoLine: ""
        appendInfoLine: "--- Decisions taken in this run ---"
        selectObject: noteTab
        for .i to nNote
            .c$ = Get value: .i, "class"
            .t$ = Get value: .i, "text"
            appendInfoLine: "[", .c$, "] ", .t$
        endfor
    endif
endproc

procedure aelaInfo
    appendInfoLine: ""
    appendInfoLine: "--- AELA Episode I (draws 1-18) ---"
    appendInfoLine: "Times below are NATIVE (procedural plan)" + if timeScale = 1 then " = rendered." else "; rendered = native x " + fixed$ (timeScale, 6) + "." fi
    appendInfoLine: "A = 0 s   B = ", fixed$ (aelaB, 3), " s (", aelaM, " turning points)   C = ", fixed$ (aelaC, 3), " s" + if timeScale = 1 then "" else "   [rendered B = " + fixed$ (aelaB * timeScale, 3) + " s, C = " + fixed$ (aelaC * timeScale, 3) + " s]" fi
    appendInfoLine: "Ia: 21 tones, 11 in 75-475 Hz + 10 in 500-1000 Hz; levels by ", levelMapping$
    selectObject: structTab
    for .i to nStruct
        .n$ = Get value: .i, "name"
        .s$ = Get value: .i, "state"
        .b = Get value: .i, "blocks"
        .c = Get value: .i, "comps"
        .st = Get value: .i, "start"
        .se = Get value: .i, "seqEnd"
        .lp = Get value: .i, "lastPeak"
        .en = Get value: .i, "sndEnd"
        if .c > 0
            appendInfoLine: .n$, ": ", .s$, ", ", .b, " block(s), ", .c, " tones; start ", fixed$ (.st, 2), " s, last point ", fixed$ (.se, 2), " s, last maximum ", fixed$ (.lp, 2), " s, sounding end ", fixed$ (.en, 2), " s"
        else
            appendInfoLine: .n$, ": ", .s$
        endif
    endfor
    appendInfoLine: "Ib: ", ibNb, " block(s) formed from the pool of 23, ", ibReal, " realised; maxima every ", ibStep, " points from the 6th after B"
    appendInfoLine: "Ic stop rule: ", icRule$, "; segments drawn after C: ", nQ
    appendInfoLine: "Pool exhaustion: ", exhaust$
    if not sourceInformed
        appendInfoLine: "Creative chain: ", chainLinks, " link(s) realised; stopped by: ", chainStop$
    endif
    appendInfoLine: "Ends kept apart (native): time-point sequence ", fixed$ (aelaSeqEnd, 3), " s | last intensity maximum ", fixed$ (aelaLastPeak, 3), " s | sounding end (Episode I) ", fixed$ (max (ibEnd, icEnd, aelaC), 3), " s"
    if timeScale <> 1
        appendInfoLine: "Ends kept apart (rendered): ", fixed$ (aelaSeqEnd * timeScale, 3), " s | ", fixed$ (aelaLastPeak * timeScale, 3), " s | ", fixed$ (max (ibEnd, icEnd, aelaC) * timeScale, 3), " s"
    endif
    appendInfoLine: "Chance operations logged: ", nDraw
endproc

procedure writeReport
    appendInfoLine: ""
    appendInfoLine: "=================== RESEARCH REPORT ==================="
    if research_report = 2
        appendInfoLine: "Script: Kotonski_FSM_Event_Generator.praat v2.0.2, Praat AudioTools (S. Cohen), MIT licence"
        appendInfoLine: "Praat ", praatVersion$
    else
        appendInfoLine: "Script: Kotonski-informed generator v2.0.2 (anonymised report)"
    endif
    appendInfoLine: "Settings: preset ", preset, ", profile ", profile$, ", ", seedLabel$, ", effective seed ", effectiveSeed, ", timing ", timing, ", sr ", sr, ", spatial ", spatial_mode, " (form choice ", spatialChoice, "), amplitude ", global_amp
    appendInfoLine: "Time transformation: native structural end ", fixed$ (nativeEnd, 4), " s; uniform scale ", fixed$ (timeScale, 6), "; onset fit ", fixed$ (onsetFit, 6), "; rendered structural end ", fixed$ (structEnd, 4), " s; last sound ", fixed$ (lastSound, 4), " s; material-limited sounds ", clipCount
    appendInfoLine: "Which values are scaled: event onsets/ends, units, rests, envelope breakpoints (rendered columns); NOT scaled: draw log, structure/block native columns, frequencies, levels"
    if usesSource
        if research_report = 2
            appendInfoLine: "Source Sound: ", srcSoundName$
        else
            appendInfoLine: "Source Sound: (selected Sound, name withheld)"
        endif
    endif
    appendInfoLine: ""
    appendInfoLine: "Sources (archive keys): see script header. Evidence classes: D documented, M derived, I interpretive, E extension, T technical."
    if engine$ = "aela"
        appendInfoLine: "System 2 as used in Episode I: two dice, P(i) = (6 - |i-6|)/36, i = 1..11"
        if levelMapping = 1
            appendInfoLine: "Draw (7) mapping: two dice + coin, 72*P(k) = 1 3 5 7 9 11 11 9 7 5 3 1 (k = 1..12) [I]"
        else
            appendInfoLine: "Draw (7) mapping: Binomial(11,1/2), 2048*P(k) = 1 11 55 165 330 462 462 330 165 55 11 1 [I]"
        endif
        appendInfoLine: "Variant readings kept on record: Ic peak range PL -23..-8 (used) / EN -23..-3 / DE -23..-6 dB; dB minimum PL -60 (used) / EN -61 / DE 60."
        @reportStructures
        @reportPools
    elsif engine$ = "etude"
        @etudeReport
    else
        @microReport
    endif
    @reportDraws
    @reportPlan
    appendInfoLine: "Tables kept in the Objects window: plan, breakpoints, draws, notes" + if engine$ = "aela" then ", structures, blocks" else "" fi + " (not saved to disk)."
endproc

procedure reportStructures
    appendInfoLine: ""
    appendInfoLine: "--- Structures (native = procedural plan; rendered = native x " + fixed$ (timeScale, 6) + ") ---"
    appendInfoLine: "name  state  start(native)  lastPoint(native)  lastMax(native)  soundEnd(native)  start(rendered)  soundEnd(rendered)  blocks  tones"
    selectObject: structTab
    for .i to nStruct
        .n$ = Get value: .i, "name"
        .s$ = Get value: .i, "state"
        .st = Get value: .i, "start"
        .se = Get value: .i, "seqEnd"
        .lp = Get value: .i, "lastPeak"
        .en = Get value: .i, "sndEnd"
        .b = Get value: .i, "blocks"
        .c = Get value: .i, "comps"
        appendInfoLine: .n$, tab$, .s$, tab$, fixed$ (.st, 3), tab$, fixed$ (.se, 3), tab$, fixed$ (.lp, 3), tab$, fixed$ (.en, 3), tab$, fixed$ (.st * timeScale, 3), tab$, fixed$ (.en * timeScale, 3), tab$, .b, tab$, .c
    endfor
    appendInfoLine: ""
    appendInfoLine: "--- Blocks (native = procedural plan; rendered = native x " + fixed$ (timeScale, 6) + ") ---"
    appendInfoLine: "struct  block  start(native)  max(native)  end(native)  start(rendered)  max(rendered)  end(rendered)  tones  p(L->R)  top dB  realised  note"
    selectObject: blockTab
    for .i to nBlockRow
        .s$ = Get value: .i, "struct"
        .b = Get value: .i, "block"
        .st = Get value: .i, "start"
        .pk = Get value: .i, "peak"
        .en = Get value: .i, "end"
        .nc = Get value: .i, "ncomp"
        .p0 = Get value: .i, "p0"
        .p1 = Get value: .i, "p1"
        .tp = Get value: .i, "top"
        .rl = Get value: .i, "realised"
        .r$ = Get value: .i, "reason"
        appendInfoLine: .s$, tab$, .b, tab$, fixed$ (.st, 3), tab$, fixed$ (.pk, 3), tab$, fixed$ (.en, 3), tab$, fixed$ (.st * timeScale, 3), tab$, fixed$ (.pk * timeScale, 3), tab$, fixed$ (.en * timeScale, 3), tab$, .nc, tab$, fixed$ (.p0, 2), "->", fixed$ (.p1, 2), tab$, .tp, tab$, .rl, tab$, .r$
    endfor
endproc

procedure reportPools
    appendInfoLine: ""
    appendInfoLine: "--- Frequency-pool utilisation (25-Hz grid) ---"
    .cnt# = zero# (20)
    for .n to 400
        .u = use# [.n]
        if .u >= 1 and .u <= 19
            .cnt# [.u] = .cnt# [.u] + 1
        endif
    endfor
    appendInfoLine: "Ia (1) 75-475: ", .cnt# [1], " | Ia (2) 500-1000: ", .cnt# [2], " | inherited by Ib and sounding: ", .cnt# [3], " | Ib (9): ", .cnt# [4], " | Ic (16): ", .cnt# [5]
    appendInfoLine: "inherited but unused (exhaustion): ", .cnt# [7], " | assigned to unrealised Ib blocks: ", .cnt# [8]
    for .k to 8
        if .cnt# [10 + .k] > 0
            appendInfoLine: "chain link X", .k, ": ", .cnt# [10 + .k]
        endif
    endfor
endproc

procedure reportDraws
    appendInfoLine: ""
    appendInfoLine: "--- Chance operations (", nDraw, ") - values are NATIVE plan units (s, Hz, dB, energy share), before any time transformation ---"
    appendInfoLine: "no   operation   system   n   result   value"
    selectObject: drawTab
    for .i to nDraw
        .op$ = Get value: .i, "op"
        .sy$ = Get value: .i, "system"
        .n = Get value: .i, "n"
        .r = Get value: .i, "result"
        .v = Get value: .i, "value"
        appendInfoLine: .i, tab$, .op$, tab$, .sy$, tab$, .n, tab$, .r, tab$, fixed$ (.v, 4)
    endfor
endproc

procedure reportPlan
    appendInfoLine: ""
    appendInfoLine: "--- Event plan (", nEv, " events) ---"
    appendInfoLine: "native = planned time; rendered = after Target-duration scaling / onset fit (equal in Native timing)"
    appendInfoLine: "mat = stable material index (Etude cell no., Microstructures fragment id; 0 = sine)"
    appendInfoLine: "id  struct  block  comp  layer  mat  onset(native)  end(native)  onset(rendered)  end(rendered)  Hz  bw  grade  env  pA  pB  unit  sound(planned)  sound(actual)  rest  breakpoints  origin"
    selectObject: planTab
    for .i to nEv
        .s$ = Get value: .i, "struct"
        .o$ = Get value: .i, "origin"
        .b = Get value: .i, "block"
        .cp = Get value: .i, "comp"
        .ly = Get value: .i, "layer"
        .mt = Get value: .i, "mat"
        .o0 = Get value: .i, "onset0"
        .e0 = Get value: .i, "end0"
        .on = Get value: .i, "onset"
        .en = Get value: .i, "end"
        .f = Get value: .i, "freq"
        .bw = Get value: .i, "bw"
        .gr = Get value: .i, "grade"
        .ev = Get value: .i, "env"
        .pa = Get value: .i, "pA"
        .pb = Get value: .i, "pB"
        .un = Get value: .i, "unit"
        .sn = Get value: .i, "snd"
        .ac = Get value: .i, "act"
        .re = Get value: .i, "rest"
        .nb = Get value: .i, "nbp"
        appendInfoLine: .i, tab$, .s$, tab$, .b, tab$, .cp, tab$, .ly, tab$, .mt, tab$, fixed$ (.o0, 4), tab$, fixed$ (.e0, 4), tab$, fixed$ (.on, 4), tab$, fixed$ (.en, 4), tab$, fixed$ (.f, 3), tab$, .bw, tab$, .gr, tab$, .ev, tab$, fixed$ (.pa, 2), tab$, fixed$ (.pb, 2), tab$, fixed$ (.un, 3), tab$, fixed$ (.sn, 3), tab$, fixed$ (.ac, 3), tab$, fixed$ (.re, 3), tab$, .nb, tab$, .o$
    endfor
endproc

# ===========================================================================
# SHARED INFRASTRUCTURE FOR THE NEW PLANNERS
#   plan  : Table, one row per sounding event
#   bp    : Table, dB breakpoints (ev, t, dB) - the envelope that is rendered
#   draws : Table, every chance operation (research report, AELA)
#   notes : Table, interpretive decisions / adaptations made in this run
# All randomness uses randomInteger / randomUniform only (see header note).
# ===========================================================================
procedure initPlan
    planTab = Create Table with column names: "plan", 0,
        ... "id struct block comp layer mat kind onset end onset0 end0 freq bw grade env pA pB unit snd act rest bp0 nbp origin"
    bpTab = Create Table with column names: "breakpoints", 0, "ev t dB t0"
    drawTab = Create Table with column names: "draws", 0, "no op system n result value"
    noteTab = Create Table with column names: "notes", 0, "class text"
    nEv = 0
    nBp = 0
    nDraw = 0
    nNote = 0
endproc

# .kind: 1 sine (freq), 2 cached material (mat = stable material index:
#        Etude cell number or Microstructures fragment id; the Sound itself is
#        looked up in matSound# at render time, so the plan never stores
#        temporary object ids)
# onset/end = times as rendered (after any Target-duration scaling);
# onset0/end0 = native times as planned; snd = planned sounding duration;
# act = actual sounding duration after envelope and material limits.
procedure planAdd: .struct$, .block, .comp, .layer, .mat, .kind, .onset, .end, .freq, .bw, .grade, .env, .pA, .pB, .unit, .snd, .rest, .origin$
    selectObject: planTab
    Append row
    nEv = nEv + 1
    Set numeric value: nEv, "id", nEv
    Set string value: nEv, "struct", .struct$
    Set numeric value: nEv, "block", .block
    Set numeric value: nEv, "comp", .comp
    Set numeric value: nEv, "layer", .layer
    Set numeric value: nEv, "mat", .mat
    Set numeric value: nEv, "kind", .kind
    Set numeric value: nEv, "onset", .onset
    Set numeric value: nEv, "end", .end
    Set numeric value: nEv, "onset0", .onset
    Set numeric value: nEv, "end0", .end
    Set numeric value: nEv, "act", .end - .onset
    Set numeric value: nEv, "freq", .freq
    Set numeric value: nEv, "bw", .bw
    Set numeric value: nEv, "grade", .grade
    Set numeric value: nEv, "env", .env
    Set numeric value: nEv, "pA", .pA
    Set numeric value: nEv, "pB", .pB
    Set numeric value: nEv, "unit", .unit
    Set numeric value: nEv, "snd", .snd
    Set numeric value: nEv, "rest", .rest
    Set numeric value: nEv, "bp0", nBp + 1
    Set numeric value: nEv, "nbp", 0
    Set string value: nEv, "origin", .origin$
    planAdd.id = nEv
endproc

# breakpoints must be added in time order, directly after planAdd of their event
procedure bpAdd: .ev, .t, .dB
    selectObject: bpTab
    Append row
    nBp = nBp + 1
    Set numeric value: nBp, "ev", .ev
    Set numeric value: nBp, "t", .t
    Set numeric value: nBp, "dB", .dB
    Set numeric value: nBp, "t0", .t
    selectObject: planTab
    .n = Get value: .ev, "nbp"
    Set numeric value: .ev, "nbp", .n + 1
endproc

procedure drawLog: .op$, .system$, .n, .result, .value
    selectObject: drawTab
    Append row
    nDraw = nDraw + 1
    Set numeric value: nDraw, "no", nDraw
    Set string value: nDraw, "op", .op$
    Set string value: nDraw, "system", .system$
    Set numeric value: nDraw, "n", .n
    Set numeric value: nDraw, "result", .result
    Set numeric value: nDraw, "value", .value
endproc

procedure noteAdd: .class$, .text$
    selectObject: noteTab
    Append row
    nNote = nNote + 1
    Set string value: nNote, "class", .class$
    Set string value: nNote, "text", .text$
endproc

# ---------------------------------------------------------------------------
# AELA CHANCE SYSTEMS [D] (PL Untitled3, EN Untitled11, DE Untitled19)
# ---------------------------------------------------------------------------
# System 1: uniform with replacement (die / coin / card put back)
procedure sys1: .n
    .r = randomInteger (1, .n)
endproc

# System 2 as specified for Episode I: sum of TWO dice -> index 1..11 [D]
# P(index i) = (6 - |i - 6|) / 36
procedure dice2
    .r = randomInteger (1, 6) + randomInteger (1, 6) - 1
endproc

# Twelve-value mapping [I]: two dice (0..10) + one fair coin (0/1) -> 1..12
# P(k) = (w(k-1) + w(k)) / 72 with w(j) = 6 - |j - 5| for j = 0..10, else 0:
#   k:   1  2  3  4   5   6   7   8  9  10 11 12
#   72P: 1  3  5  7   9  11  11   9  7   5  3  1
procedure dice2coin
    .r = randomInteger (1, 6) + randomInteger (1, 6) - 2 + randomInteger (0, 1) + 1
endproc

# Alternative twelve-value mapping [I]: Binomial(11, 1/2) + 1 -> 1..12
procedure binom11
    .r = 1
    for .k to 11
        .r = .r + randomInteger (0, 1)
    endfor
endproc

# System 3: one random permutation of 1..n (Fisher-Yates, ascending form)
procedure permute: .n
    perm# = zero# (.n)
    for .i to .n
        perm# [.i] = .i
    endfor
    for .i from 1 to .n - 1
        .j = randomInteger (.i, .n)
        .tmp = perm# [.i]
        perm# [.i] = perm# [.j]
        perm# [.j] = .tmp
    endfor
endproc

# ---------------------------------------------------------------------------
# TIME SCALING (Target duration mode) - uniform, reported, never hidden
# ---------------------------------------------------------------------------
procedure scalePlanTime: .scale
    selectObject: planTab
    Formula: "onset", "self * " + fixed$ (.scale, 12)
    Formula: "end", "self * " + fixed$ (.scale, 12)
    Formula: "snd", "self * " + fixed$ (.scale, 12)
    Formula: "rest", "self * " + fixed$ (.scale, 12)
    Formula: "unit", "self * " + fixed$ (.scale, 12)
    selectObject: bpTab
    Formula: "t", "self * " + fixed$ (.scale, 12)
endproc

procedure planEnd
    selectObject: planTab
    planEnd.t = 0
    if nEv > 0
        planEnd.t = Get maximum: "end"
    endif
endproc

# ---------------------------------------------------------------------------
# MATERIAL LIMIT PASS [T/E], run once after all timing decisions.
# A material is never time-stretched or re-pitched to fit an event. If the
# sounding portion (first to last breakpoint) is longer than the material
# that is available from its start, the sound ends where the material ends
# (level interpolated on the planned envelope) and the remainder of the unit
# becomes silence. Onsets, units and rests are not changed.
# Also fills "act" (actual sounding duration) for every event.
# ---------------------------------------------------------------------------
procedure clipToMaterials
    clipCount = 0
    for .e to nEv
        selectObject: planTab
        .kind = Get value: .e, "kind"
        .bp0 = Get value: .e, "bp0"
        .nbp = Get value: .e, "nbp"
        selectObject: bpTab
        .ta = Get value: .bp0, "t"
        .tb = Get value: .bp0 + .nbp - 1, "t"
        if .kind = 2
            selectObject: planTab
            .mat = Get value: .e, "mat"
            .avail = matLen# [.mat] - 4 / sr
            if .tb - .ta > .avail + 0.5 / sr
                .newEnd = .ta + .avail
                # find the segment containing newEnd, cut there
                selectObject: bpTab
                for .k from .bp0 to .bp0 + .nbp - 2
                    .t1 = Get value: .k, "t"
                    .t2 = Get value: .k + 1, "t"
                    if .newEnd >= .t1 and .newEnd <= .t2
                        .d1 = Get value: .k, "dB"
                        .d2 = Get value: .k + 1, "dB"
                        .dn = .d1 + (.d2 - .d1) * (.newEnd - .t1) / max (1e-12, .t2 - .t1)
                        Set numeric value: .k + 1, "t", .newEnd
                        Set numeric value: .k + 1, "dB", .dn
                        # later breakpoints collapse onto the new end
                        for .q from .k + 2 to .bp0 + .nbp - 1
                            Set numeric value: .q, "t", .newEnd
                            Set numeric value: .q, "dB", .dn
                        endfor
                        .k = .bp0 + .nbp
                    endif
                endfor
                selectObject: planTab
                Set numeric value: .e, "end", .newEnd
                .tb = .newEnd
                clipCount = clipCount + 1
            endif
        endif
        selectObject: planTab
        Set numeric value: .e, "act", .tb - .ta
    endfor
endproc

# ---------------------------------------------------------------------------
# ONSET-ONLY FIT [T] (Microstructures Target duration): onsets are scaled by
# one factor k so that the last sound ends exactly at the target; sounding
# durations (the fragments themselves) are unchanged. k is found by fixed-
# point iteration on  max_i (onset_i * k + dur_i) = target.
# ---------------------------------------------------------------------------
procedure fitOnsets: .target
    selectObject: planTab
    .n = nEv
    .on# = zero# (.n)
    .du# = zero# (.n)
    for .e to .n
        .on# [.e] = Get value: .e, "onset"
        .en = Get value: .e, "end"
        .du# [.e] = .en - .on# [.e]
    endfor
    .k = 1
    for .it to 30
        .mx = 0
        .mo = 0
        for .e to .n
            if .on# [.e] * .k + .du# [.e] > .mx
                .mx = .on# [.e] * .k + .du# [.e]
                .mo = .on# [.e]
                .md = .du# [.e]
            endif
        endfor
        if .mo > 0
            .k = (.target - .md) / .mo
        endif
    endfor
    for .e to .n
        selectObject: planTab
        .bp0 = Get value: .e, "bp0"
        .nbp = Get value: .e, "nbp"
        .shift = .on# [.e] * (.k - 1)
        Set numeric value: .e, "onset", .on# [.e] + .shift
        Set numeric value: .e, "end", .on# [.e] + .shift + .du# [.e]
        selectObject: bpTab
        for .q from .bp0 to .bp0 + .nbp - 1
            .tq = Get value: .q, "t"
            Set numeric value: .q, "t", .tq + .shift
        endfor
    endfor
    fitOnsets.k = .k
endproc

# ---------------------------------------------------------------------------
# HEADROOM [T]: one global gain from the plan's power-sum envelope.
#   power(t) = sum_i rms_i^2 * 10^(dB_i(t)/10) over sounding events, where
#   rms_i = 0.7071 for a sine and the measured RMS of a material.
#   hr = min (1, 0.30 / (global amplitude * sqrt (max power)))
# i.e. the predicted mix RMS is kept at or below 0.30 (about -10 dBFS).
# Computed on a 100-Hz control Sound with the same breakpoint segments.
# Explicit, global, reported; relative levels inside the plan are untouched.
# ---------------------------------------------------------------------------
procedure computeHeadroom: .totalDur
    .ctl = Create Sound from formula: "powerSum", 1, 0, .totalDur + 0.05, 100, "0"
    for .e to nEv
        selectObject: planTab
        .bp0 = Get value: .e, "bp0"
        .nbp = Get value: .e, "nbp"
        .kind = Get value: .e, "kind"
        .mat = Get value: .e, "mat"
        if .kind = 1
            .w = 0.5
        else
            selectObject: matSound# [.mat]
            .w = Get root-mean-square: 0, 0
            .w = .w ^ 2
        endif
        for .k from .bp0 to .bp0 + .nbp - 2
            selectObject: bpTab
            .ta = Get value: .k, "t"
            .da = Get value: .k, "dB"
            .tb = Get value: .k + 1, "t"
            .db = Get value: .k + 1, "dB"
            if .tb > .ta
                selectObject: .ctl
                Formula (part): .ta, .tb, 1, 1, "self + " + fixed$ (.w, 9) + "*10^((" + fixed$ (.da, 6) + " + (" + fixed$ (.db - .da, 6) + ")*(x - " + fixed$ (.ta, 9) + ")/" + fixed$ (.tb - .ta, 9) + ")/10)"
            endif
        endfor
    endfor
    selectObject: .ctl
    .mx = Get maximum: 0, 0, "None"
    removeObject: .ctl
    computeHeadroom.maxPower = .mx
    computeHeadroom.hr = min (1, 0.30 / (global_amp * sqrt (max (1e-12, .mx))))
endproc

# ---------------------------------------------------------------------------
# RENDERER
# Each breakpoint segment is one Formula (part). Segment bounds are snapped to
# sample mid-points (k / sr), so adjacent segments never share a sample.
# A 2-ms raised-cosine guard is applied only on the segments that touch the
# event's first or last breakpoint [T]. Events with a constant pan are summed
# into one mono bus per pan value and mixed into the channels once (exact,
# equal-power gains sqrt(1-p), sqrt(p) on ENERGY fractions); events with a
# moving pan are written to the channels directly. Material events read their
# cached Sound by sample index (no interpolation).
# ---------------------------------------------------------------------------
procedure renderPlan: .master, .gain, .stereo, .dur
    .sr = sr
    .sr$ = fixed$ (.sr, 6)
    .nBus = 0
    busP# = zero# (16)
    busId# = zero# (16)
    for .e to nEv
        selectObject: planTab
        .kind = Get value: .e, "kind"
        .bp0 = Get value: .e, "bp0"
        .nbp = Get value: .e, "nbp"
        .pA = Get value: .e, "pA"
        .pB = Get value: .e, "pB"
        .f = Get value: .e, "freq"
        .mat = Get value: .e, "mat"
        if .nbp >= 2
            # target: a bus (constant pan or mono) or the master (moving pan)
            .target = 0
            .direct = 0
            if .stereo = 0
                .key = -1
            elsif .pA = .pB
                .key = .pA
            else
                .direct = 1
            endif
            if .direct = 0
                for .q to .nBus
                    if busP# [.q] = .key
                        .target = busId# [.q]
                    endif
                endfor
                if .target = 0 and .nBus < 16
                    .nBus = .nBus + 1
                    busP# [.nBus] = .key
                    busId# [.nBus] = Create Sound from formula: "bus" + string$ (.nBus), 1, 0, .dur, .sr, "0"
                    .target = busId# [.nBus]
                elsif .target = 0
                    .direct = 1
                endif
            endif
            selectObject: bpTab
            .t0 = Get value: .bp0, "t"
            .t1 = Get value: .bp0 + .nbp - 1, "t"
            if .kind = 2
                .j = round (.t0 * .sr + 0.5)
                .t0s = (.j - 0.5) / .sr
            else
                .t0s = .t0
            endif
            .g = max (min (0.002, 0.45 * (.t1 - .t0)), 1 / .sr)
            .g$ = fixed$ (.g, 9)
            .t0$ = fixed$ (.t0, 9)
            .t1$ = fixed$ (.t1, 9)
            .gIn$ = "(if x < " + fixed$ (.t0 + .g, 9) + " then 0.5 - 0.5*cos(pi*(x - " + .t0$ + ")/" + .g$ + ") else 1 fi)"
            .gOut$ = "(if x > " + fixed$ (.t1 - .g, 9) + " then 0.5 - 0.5*cos(pi*(" + .t1$ + " - x)/" + .g$ + ") else 1 fi)"
            if .kind = 1
                .src$ = "sin(2*pi*" + fixed$ (.f, 6) + "*(x - " + .t0$ + "))"
            else
                .src$ = "object[" + string$ (matSound# [.mat]) + ", 1, round((x - " + fixed$ (.t0s, 12) + ")*" + .sr$ + ") + 1]"
            endif
            if .direct
                .p$ = "(" + fixed$ (.pA, 6) + " + (" + fixed$ (.pB - .pA, 6) + ")*(x - " + .t0$ + ")/" + fixed$ (max (1e-9, .t1 - .t0), 9) + ")"
                .pan$ = "(if row = 1 then sqrt(max(0, 1 - " + .p$ + ")) else sqrt(max(0, " + .p$ + ")) fi)*"
                .obj = .master
                .chTo = 2
            else
                .pan$ = ""
                .obj = .target
                .chTo = 1
            endif
            for .k from .bp0 to .bp0 + .nbp - 2
                selectObject: bpTab
                .ta = Get value: .k, "t"
                .da = Get value: .k, "dB"
                .tb = Get value: .k + 1, "t"
                .db = Get value: .k + 1, "dB"
                .tas = round (.ta * .sr) / .sr
                .tbs = round (.tb * .sr) / .sr
                if .tbs > .tas and .tb > .ta
                    .env$ = "10^((" + fixed$ (.da, 6) + " + (" + fixed$ (.db - .da, 6) + ")*(x - " + fixed$ (.ta, 9) + ")/" + fixed$ (.tb - .ta, 9) + ")/20)"
                    .gd$ = ""
                    if .ta < .t0 + .g
                        .gd$ = .gd$ + .gIn$ + "*"
                    endif
                    if .tb > .t1 - .g
                        .gd$ = .gd$ + .gOut$ + "*"
                    endif
                    selectObject: .obj
                    Formula (part): .tas, .tbs, 1, .chTo, "self + " + fixed$ (.gain, 12) + "*" + .pan$ + .gd$ + .env$ + "*" + .src$
                endif
            endfor
        endif
    endfor
    # mix buses
    for .q to .nBus
        selectObject: .master
        if .stereo
            Formula (part): 0, .dur, 1, 1, "self + " + fixed$ (sqrt (1 - busP# [.q]), 12) + "*object[" + string$ (busId# [.q]) + ", 1, col]"
            Formula (part): 0, .dur, 2, 2, "self + " + fixed$ (sqrt (busP# [.q]), 12) + "*object[" + string$ (busId# [.q]) + ", 1, col]"
        else
            Formula: "self + object[" + string$ (busId# [.q]) + ", 1, col]"
        endif
        removeObject: busId# [.q]
    endfor
    renderPlan.nBus = .nBus
endproc

# ===========================================================================
# AELA PLANNER
# Source-informed: Episode I, draws (1)-(18) as published (PL Untitled5-8,
# EN Untitled13-16, DE Untitled22-24). Draw numbers in the code = the
# numbers in the source. A = episode start, B = end of draw (4),
# C = 21st point of draw (5).
# Creative extension: Episode I followed by a chain of derived structures
# that inherit pools, points and end times (all [E]).
# ===========================================================================
procedure aelaInit
    aelaQmax = 3000
    qPts# = zero# (aelaQmax)
    nQ = 0
    aelaInvalid = 0
    aelaInvalid$ = ""
    use# = zero# (400)
    structTab = Create Table with column names: "structures", 0, "name state start seqEnd lastPeak sndEnd blocks comps"
    blockTab = Create Table with column names: "blocks", 0, "struct block start peak end ncomp p0 p1 top realised partial reason"
    nStruct = 0
    nBlockRow = 0
endproc

procedure structAdd: .name$, .state$, .start, .seqEnd, .lastPeak, .sndEnd, .blocks, .comps
    selectObject: structTab
    Append row
    nStruct = nStruct + 1
    Set string value: nStruct, "name", .name$
    Set string value: nStruct, "state", .state$
    Set numeric value: nStruct, "start", .start
    Set numeric value: nStruct, "seqEnd", .seqEnd
    Set numeric value: nStruct, "lastPeak", .lastPeak
    Set numeric value: nStruct, "sndEnd", .sndEnd
    Set numeric value: nStruct, "blocks", .blocks
    Set numeric value: nStruct, "comps", .comps
endproc

procedure blockAdd: .s$, .b, .start, .peak, .end, .nc, .p0, .p1, .top, .real, .part, .reason$
    selectObject: blockTab
    Append row
    nBlockRow = nBlockRow + 1
    Set string value: nBlockRow, "struct", .s$
    Set numeric value: nBlockRow, "block", .b
    Set numeric value: nBlockRow, "start", .start
    Set numeric value: nBlockRow, "peak", .peak
    Set numeric value: nBlockRow, "end", .end
    Set numeric value: nBlockRow, "ncomp", .nc
    Set numeric value: nBlockRow, "p0", .p0
    Set numeric value: nBlockRow, "p1", .p1
    Set numeric value: nBlockRow, "top", .top
    Set numeric value: nBlockRow, "realised", .real
    Set numeric value: nBlockRow, "partial", .part
    Set string value: nBlockRow, "reason", .reason$
endproc

# Draw (14): one new Ic segment after C, generated once and stored in qPts#.
procedure aelaNextQ: .requester$
    if nQ >= aelaQmax
        aelaInvalid = 1
        aelaInvalid$ = "Point sequence after C exceeded " + string$ (aelaQmax) + " points."
    else
        @dice2
        .seg = 1.3 ^ (dice2.r - 6)
        if nQ = 0
            .prev = aelaC
        else
            .prev = qPts# [nQ]
        endif
        nQ = nQ + 1
        qPts# [nQ] = .prev + .seg
        @drawLog: "(14) Ic segment " + string$ (nQ) + " [" + .requester$ + "]", "2 (two dice)", 11, dice2.r, .seg
    endif
endproc

# Time point by index on the combined sequence P1..P21 (= C), Q1, Q2, ...
procedure aelaPoint: .idx
    if .idx <= 21
        aelaPoint.t = pPts# [.idx]
    else
        while nQ < .idx - 21 and aelaInvalid = 0
            @aelaNextQ: "needed by Ib"
        endwhile
        if aelaInvalid
            aelaPoint.t = undefined
        else
            aelaPoint.t = qPts# [.idx - 21]
        endif
    endif
endproc

# Pool filling with explicit exhaustion policy [I].
#   sizes# = drawn sizes (System 1, 1..6), stops at maxBlocks or empty pool.
#   policy 1: the last block takes what is left (marked partial)
#   policy 2: a block that does not fit is not formed (pool remainder unused)
procedure aelaBlockSizes: .op$, .poolN, .maxBlocks
    sizes# = zero# (.maxBlocks)
    partialB# = zero# (.maxBlocks)
    .rem = .poolN
    .nb = 0
    .stopNote$ = ""
    .go = 1
    while .go and .rem > 0 and .nb < .maxBlocks
        @sys1: 6
        @drawLog: .op$ + " size of block " + string$ (.nb + 1), "1 (one die)", 6, sys1.r, sys1.r
        if sys1.r <= .rem
            .nb = .nb + 1
            sizes# [.nb] = sys1.r
            .rem = .rem - sys1.r
        elsif exhaustPolicy = 1
            .nb = .nb + 1
            sizes# [.nb] = .rem
            partialB# [.nb] = 1
            .stopNote$ = "block " + string$ (.nb) + " drew " + string$ (sys1.r) + " tones, " + string$ (.rem) + " frequencies left: partial block"
            .rem = 0
        else
            .stopNote$ = "block " + string$ (.nb + 1) + " drew " + string$ (sys1.r) + " tones, only " + string$ (.rem) + " left: not formed"
            .go = 0
        endif
    endwhile
    aelaBlockSizes.nb = .nb
    aelaBlockSizes.unused = .rem
    aelaBlockSizes.note$ = .stopNote$
endproc

procedure aelaEpisodeI
    @aelaInit
    # ------------------------------------------------------------ Ia
    # (1) System 4: 11 of 75..475 Hz (17 grid values)        [D]
    @permute: 17
    iaF# = zero# (21)
    for .k to 11
        iaF# [.k] = 75 + 25 * (perm# [.k] - 1)
        @drawLog: "(1) Ia frequency " + string$ (.k), "4 (ordered selection)", 17, perm# [.k], iaF# [.k]
        use# [iaF# [.k] / 25] = 1
    endfor
    # (2) System 4: 10 of 500..1000 Hz (21 grid values)      [D]
    @permute: 21
    for .k to 10
        iaF# [11 + .k] = 500 + 25 * (perm# [.k] - 1)
        @drawLog: "(2) Ia frequency " + string$ (11 + .k), "4 (ordered selection)", 21, perm# [.k], iaF# [11 + .k]
        use# [iaF# [11 + .k] / 25] = 2
    endfor
    # the 11 not selected in (2) pass to Ib (inheritance)   [D]
    poolA# = zero# (11)
    .na = 0
    for .k from 11 to 21
        .na = .na + 1
        poolA# [.na] = 500 + 25 * (perm# [.k] - 1)
    endfor
    poolA# = sort# (poolA#)
    iaF# = sort# (iaF#)
    # (3) System 1, coin: each tone from the lowest, R1 or R5  [D]
    iaP# = zero# (21)
    for .k to 21
        @sys1: 2
        iaP# [.k] = sys1.r - 1
        @drawLog: "(3) Ia direction tone " + string$ (.k), "1 (coin)", 2, sys1.r, iaP# [.k]
    endfor
    # (4) System 2, two dice, 1.3^i, i = -2..+8, until the sum exceeds 28 s [D]
    tPts# = zero# (200)
    .t = 0
    .m = 0
    while .t <= 28
        @dice2
        .seg = 1.3 ^ (dice2.r - 3)
        .t = .t + .seg
        .m = .m + 1
        tPts# [.m] = .t
        @drawLog: "(4) Ia series I segment " + string$ (.m), "2 (two dice)", 11, dice2.r, .seg
    endwhile
    aelaM = .m
    aelaB = tPts# [.m]
    # (5) System 2, two dice, 21 segments 1.3^i, i = -5..+5 from B   [D]
    pPts# = zero# (21)
    .t = aelaB
    for .k to 21
        @dice2
        .seg = 1.3 ^ (dice2.r - 6)
        .t = .t + .seg
        pPts# [.k] = .t
        @drawLog: "(5) Ia series II segment " + string$ (.k), "2 (two dice)", 11, dice2.r, .seg
    endfor
    aelaC = pPts# [21]
    # (6) System 3: one full permutation = order in which tones end   [D]
    @permute: 21
    iaEnd# = zero# (21)
    for .k to 21
        iaEnd# [perm# [.k]] = pPts# [.k]
        @drawLog: "(6) Ia tone ending at point " + string$ (.k), "3 (permutation)", 21, perm# [.k], pPts# [.k]
    endfor
    # (7) System 2: levels at A and every turning point to B, tone by tone,
    #     12 values -52..-8 dB, 4 dB apart; 12-value mapping [I]
    .npts = aelaM + 1
    iaL## = zero## (21, .npts)
    for .k to 21
        for .j to .npts
            if levelMapping = 1
                @dice2coin
                .r = dice2coin.r
                .sys$ = "2 (two dice + coin) [I]"
            else
                @binom11
                .r = binom11.r
                .sys$ = "2 (Binomial(11,1/2)) [I]"
            endif
            iaL## [.k, .j] = -52 + 4 * (.r - 1)
            @drawLog: "(7) Ia level tone " + string$ (.k) + " point " + string$ (.j - 1), .sys$, 12, .r, iaL## [.k, .j]
        endfor
    endfor
    # Ia events: linear in dB between points; from B linear to -60 dB at the tone's end [D]
    .iaComps = 0
    for .k to 21
        @planAdd: "Ia", 1, .k, 0, 0, 1, 0, iaEnd# [.k], iaF# [.k], 0, iaL## [.k, 1], 0, iaP# [.k], iaP# [.k], 0, iaEnd# [.k], 0, "D draws 1-6; I draw-7 twelve-value mapping"
        .ev = planAdd.id
        @bpAdd: .ev, 0, iaL## [.k, 1]
        for .j to aelaM
            @bpAdd: .ev, tPts# [.j], iaL## [.k, .j + 1]
        endfor
        @bpAdd: .ev, iaEnd# [.k], -60
        .iaComps = .iaComps + 1
    endfor
    @blockAdd: "Ia", 1, 0, aelaB, aelaC, 21, -1, -1, -8, 1, 0, "one block of 21 tones; tones end one by one (draw 6); direction per tone (draw 3), shown as -1"
    @structAdd: "Ia", "realised", 0, aelaC, aelaB, aelaC, 1, 21

    # ------------------------------------------------------------ Ib
    # (8) System 1: tones per block (1..6), at most 12 blocks, pool of 23 [D] + exhaustion [I]
    @aelaBlockSizes: "(8) Ib", 23, 12
    ibNb = aelaBlockSizes.nb
    ibSizes# = sizes#
    ibPartial# = partialB#
    ibUnusedPool = aelaBlockSizes.unused
    if aelaBlockSizes.note$ <> ""
        @noteAdd: "I", "Ib pool exhaustion: " + aelaBlockSizes.note$
    endif
    # (9) System 3: 12 frequencies from 1025..1475 Hz (19 values).
    #     System 3 is defined only for k >= n; here k = 12 < n = 19, so the first
    #     12 terms of one permutation are used (identical to System 4) [I]
    @permute: 19
    ibB# = zero# (12)
    for .k to 12
        ibB# [.k] = 1025 + 25 * (perm# [.k] - 1)
        @drawLog: "(9) Ib frequency " + string$ (.k), "3 (permutation, first 12 of 19) [I]", 19, perm# [.k], ibB# [.k]
        use# [ibB# [.k] / 25] = 4
    endfor
    for .k from 13 to 19
        use# [(1025 + 25 * (perm# [.k] - 1)) / 25] = 0
    endfor
    pool23# = zero# (23)
    for .k to 11
        pool23# [.k] = poolA# [.k]
        use# [poolA# [.k] / 25] = 7
    endfor
    for .k to 12
        pool23# [11 + .k] = ibB# [.k]
    endfor
    # (10) System 4: order of the 23; block 1 takes the first s1 etc. [D]
    @permute: 23
    ibF# = zero# (23)
    .used = 23 - ibUnusedPool
    for .k to .used
        ibF# [.k] = pool23# [perm# [.k]]
        @drawLog: "(10) Ib component " + string$ (.k), "4 (ordered selection)", 23, perm# [.k], ibF# [.k]
        if use# [ibF# [.k] / 25] = 7
            use# [ibF# [.k] / 25] = 3
        endif
    endfor
    # (11) System 1, range 2..4: spacing of block maxima, ONE draw for all of Ib [I]
    @sys1: 3
    ibStep = sys1.r + 1
    @drawLog: "(11) Ib spacing of maxima (every n-th point)", "1", 3, sys1.r, ibStep
    # (12) System 1: direction per block, R1 / R3 / R5  [D]
    ibP# = zero# (12)
    for .b to ibNb
        @sys1: 3
        ibP# [.b] = (sys1.r - 1) / 2
        @drawLog: "(12) Ib direction block " + string$ (.b), "1", 3, sys1.r, ibP# [.b]
    endfor
    # (13) System 1: peak of the first-drawn tone, -18..-3 dB, 3 dB apart [D]
    ibTop# = zero# (12)
    for .b to ibNb
        @sys1: 6
        ibTop# [.b] = -18 + 3 * (sys1.r - 1)
        @drawLog: "(13) Ib peak level block " + string$ (.b), "1 (one die)", 6, sys1.r, ibTop# [.b]
    endfor
    # Timing: blocks 1-4 start at B, 5-8 at block 1's maximum, 9-12 at block 5's.
    # Block k peaks at point 6 + (k-1)*step [I: the 6th point after B is block 1's
    # maximum, by analogy with Ic where the text says so]. After C at most two
    # maxima; later blocks are not realised [D].
    ibPeak# = zero# (12)
    ibStart# = zero# (12)
    ibEndT# = zero# (12)
    .afterC = 0
    ibReal = 0
    ibEnd = aelaB
    ibLastPeak = aelaB
    .comp0 = 0
    .stop = 0
    for .b to ibNb
        .idx = 6 + (.b - 1) * ibStep
        .reason$ = ""
        if .stop
            .reason$ = "not realised: an earlier block was not realised"
        elsif .idx > 21 and .afterC >= 2
            .stop = 1
            .reason$ = "not realised: would be the 3rd Ib maximum after C (limit 2)"
        endif
        if .stop
            @blockAdd: "Ib", .b, 0, 0, 0, ibSizes# [.b], ibP# [.b], ibP# [.b], ibTop# [.b], 0, ibPartial# [.b], .reason$
        else
            if .idx > 21
                .afterC = .afterC + 1
            endif
            @aelaPoint: .idx
            if aelaInvalid
                .stop = 1
            else
                ibPeak# [.b] = aelaPoint.t
                if .b <= 4
                    ibStart# [.b] = aelaB
                elsif .b <= 8
                    ibStart# [.b] = ibPeak# [1]
                else
                    ibStart# [.b] = ibPeak# [5]
                endif
                ibEndT# [.b] = ibPeak# [.b] + (ibTop# [.b] + 60) / 40
                ibReal = ibReal + 1
                ibEnd = max (ibEnd, ibEndT# [.b])
                ibLastPeak = max (ibLastPeak, ibPeak# [.b])
                .why$ = "point " + string$ (.idx)
                if ibPartial# [.b]
                    .why$ = .why$ + "; partial block (pool exhausted)"
                endif
                @blockAdd: "Ib", .b, ibStart# [.b], ibPeak# [.b], ibEndT# [.b], ibSizes# [.b], ibP# [.b], ibP# [.b], ibTop# [.b], 1, ibPartial# [.b], .why$
                for .j to ibSizes# [.b]
                    .f = ibF# [.comp0 + .j]
                    .l0 = -60 - 3 * (.j - 1)
                    .lp = ibTop# [.b] - 3 * (.j - 1)
                    @planAdd: "Ib", .b, .j, 0, 0, 1, ibStart# [.b], ibEndT# [.b], .f, 0, .lp, 0, ibP# [.b], ibP# [.b], 0, ibEndT# [.b] - ibStart# [.b], 0, "D draws 8-13; I draw 11 once / block 1 at 6th point; I pool policy"
                    @bpAdd: planAdd.id, ibStart# [.b], .l0
                    @bpAdd: planAdd.id, ibPeak# [.b], .lp
                    @bpAdd: planAdd.id, ibEndT# [.b], .l0
                endfor
            endif
        endif
        .comp0 = .comp0 + ibSizes# [.b]
    endfor
    .ibComps = 0
    .c0 = 0
    for .b to ibNb
        if ibPeak# [.b] > 0
            .ibComps = .ibComps + ibSizes# [.b]
        else
            for .j to ibSizes# [.b]
                use# [ibF# [.c0 + .j] / 25] = 8
            endfor
        endif
        .c0 = .c0 + ibSizes# [.b]
    endfor
    @structAdd: "Ib", "realised", aelaB, ibLastPeak, ibLastPeak, ibEnd, ibReal, .ibComps
    if ibUnusedPool > 0
        @noteAdd: "I", string$ (ibUnusedPool) + " of the 23 Ib frequencies were left unused (exhaustion policy)."
    endif

    # ------------------------------------------------------------ Ic
    # Omission condition 1 [D]: Ib ends (because of draw 11) before reaching C.
    icState$ = ""
    icM = 0
    icNb = 0
    icEnd = 0
    icLastPeak = 0
    if aelaInvalid
        icState$ = "invalid"
    elsif ibEnd < aelaC
        icState$ = "omitted (condition 1: Ib ended before C)"
    else
        # (14) System 2, segments 1.3^i, i = -5..+5, from C. Stop rule:
        #   restatement [I default]: at the first point after Ib's sounding end
        #   literal [I alternative]: when sum from C exceeds Ib's span from B
        if icRule = 1
            .target = ibEnd
        else
            .target = aelaC + (ibEnd - aelaB)
        endif
        .m = 0
        .done = 0
        while .done = 0 and aelaInvalid = 0
            .m = .m + 1
            while nQ < .m and aelaInvalid = 0
                @aelaNextQ: "Ic"
            endwhile
            if aelaInvalid = 0
                if qPts# [.m] > .target
                    .done = 1
                endif
            endif
        endwhile
        icM = .m
        if aelaInvalid
            icState$ = "invalid"
        elsif icM < 4
            icState$ = "omitted (condition 2: draw 14 stopped at segment " + string$ (icM) + ", before the 4th)"
        elsif icM = 4
            icState$ = "present with 0 blocks (boundary case: exactly 4 segments)"
        else
            icState$ = "realised"
        endif
    endif
    if icState$ = "realised"
        # (15) System 1: tones per block; number of blocks = segments - 4 [D]
        .maxB = icM - 4
        @aelaBlockSizes: "(15) Ic", 47, .maxB
        icNb = aelaBlockSizes.nb
        icSizes# = sizes#
        icPartial# = partialB#
        if aelaBlockSizes.note$ <> ""
            @noteAdd: "I", "Ic pool exhaustion: " + aelaBlockSizes.note$
        endif
        if icNb < .maxB
            @noteAdd: "I", "Ic: " + string$ (.maxB - icNb) + " of " + string$ (.maxB) + " blocks could not be formed (frequency pool of 47 exhausted)."
        endif
        # (16) System 4 over 1025..2475 Hz minus the 12 of draw (9) = 47 values [D]
        icPool# = zero# (47)
        .np = 0
        for .n from 41 to 99
            .in9 = 0
            for .q to 12
                if ibB# [.q] = 25 * .n
                    .in9 = 1
                endif
            endfor
            if .in9 = 0
                .np = .np + 1
                icPool# [.np] = 25 * .n
            endif
        endfor
        @permute: 47
        .used = 47 - aelaBlockSizes.unused
        icF# = zero# (47)
        for .k to .used
            icF# [.k] = icPool# [perm# [.k]]
            use# [icF# [.k] / 25] = 5
            @drawLog: "(16) Ic component " + string$ (.k), "4 (ordered selection)", 47, perm# [.k], icF# [.k]
        endfor
        # (17) System 1: direction per block  [D]
        icP# = zero# (icNb)
        for .b to icNb
            @sys1: 3
            icP# [.b] = (sys1.r - 1) / 2
            @drawLog: "(17) Ic direction block " + string$ (.b), "1", 3, sys1.r, icP# [.b]
        endfor
        # (18) System 1: peak of first-drawn tone, -23..-8 dB (PL reading) [I]
        icTop# = zero# (icNb)
        for .b to icNb
            @sys1: 6
            icTop# [.b] = -23 + 3 * (sys1.r - 1)
            @drawLog: "(18) Ic peak level block " + string$ (.b), "1 (one die)", 6, sys1.r, icTop# [.b]
        endfor
        .comp0 = 0
        .icComps = 0
        icEnd = aelaC
        icLastPeak = aelaC
        for .b to icNb
            .pk = qPts# [.b + 3]
            .en = .pk + (icTop# [.b] + 60) / 40
            icEnd = max (icEnd, .en)
            icLastPeak = max (icLastPeak, .pk)
            .why$ = "point " + string$ (.b + 3) + " after C"
            if icPartial# [.b]
                .why$ = .why$ + "; partial block (pool exhausted)"
            endif
            @blockAdd: "Ic", .b, aelaC, .pk, .en, icSizes# [.b], icP# [.b], icP# [.b], icTop# [.b], 1, icPartial# [.b], .why$
            for .j to icSizes# [.b]
                .l0 = -60 - 3 * (.j - 1)
                .lp = icTop# [.b] - 3 * (.j - 1)
                @planAdd: "Ic", .b, .j, 0, 0, 1, aelaC, .en, icF# [.comp0 + .j], 0, .lp, 0, icP# [.b], icP# [.b], 0, .en - aelaC, 0, "D draws 14-17; I stop rule; I draw-18 range (PL); I pool policy"
                @bpAdd: planAdd.id, aelaC, .l0
                @bpAdd: planAdd.id, .pk, .lp
                @bpAdd: planAdd.id, .en, .l0
            endfor
            .comp0 = .comp0 + icSizes# [.b]
            .icComps = .icComps + icSizes# [.b]
        endfor
        @structAdd: "Ic", "realised", aelaC, qPts# [icM], icLastPeak, icEnd, icNb, .icComps
    else
        .se = aelaC
        if nQ > 0
            .se = qPts# [nQ]
        endif
        @structAdd: "Ic", icState$, aelaC, .se, 0, 0, 0, 0
    endif
    if aelaInvalid
        @noteAdd: "T", "INVALID realisation: " + aelaInvalid$
    endif
    # Three different "ends" kept apart, as required
    aelaSeqEnd = aelaC
    if nQ > 0
        aelaSeqEnd = qPts# [nQ]
    endif
    aelaLastPeak = max (ibLastPeak, icLastPeak)
endproc

# ---------------------------------------------------------------------------
# CREATIVE EXTENSION [E]: a chain of derived structures after Episode I.
# Each link inherits from its predecessor:
#   start          = predecessor's last intensity maximum (delayed activation);
#                    block n enters at the link's point n-1 (cascade) and
#                    peaks at point n+2
#   time scale     = basic scale, or HALVES of it when the predecessor held
#                    12 or more tones (halves are a documented general
#                    resource of AELA, their use here is [E])
#   stop rule      = the link's span from its start must exceed the
#                    predecessor's span (the literal Ic reading, used here
#                    openly as a generative rule, not as the Episode I rule)
#   omission       = fewer than 4 segments -> link omitted, chain ends
#   pool           = unused grid frequencies in the next register window;
#                    above the window limit the chain turns back to the
#                    residue of all earlier pools (replenishment)
#   levels         = six values 3 dB apart, top receding by 4 dB per link
#   stereo         = optional continuous sweep between two drawn R degrees
#   limits         = voice ceiling (Kotonski's ~70 simultaneous tones),
#                    180 s, pool below 3 values
# ---------------------------------------------------------------------------
procedure aelaChain
    # predecessor = the last Episode I structure that actually sounded
    if icState$ = "realised"
        .predStart = aelaC
        .predEnd = icEnd
        .predPeak = icLastPeak
        selectObject: structTab
        .predComps = Get value: nStruct, "comps"
    else
        .predStart = aelaB
        .predEnd = ibEnd
        .predPeak = ibLastPeak
        selectObject: structTab
        .predComps = Get value: 2, "comps"
    endif
    .lo = 2500
    .hi = 4975
    .top = -12
    .residue = 0
    .stopWhy$ = ""
    chainLinks = 0
    for .link to chainMaxLinks
        if .stopWhy$ = ""
            .name$ = "X" + string$ (.link)
            .start = .predPeak
            .half = (.predComps >= 12)
            # points
            .pts# = zero# (400)
            .np = 0
            .t = .start
            .go = 1
            while .go
                @dice2
                .seg = 1.3 ^ (dice2.r - 6)
                if .half
                    .seg = .seg / 2
                endif
                .t = .t + .seg
                .np = .np + 1
                .pts# [.np] = .t
                @drawLog: "[E] " + .name$ + " segment " + string$ (.np), "2 (two dice)" + if .half then ", halves" else "" fi, 11, dice2.r, .seg
                if .t - .start > .predEnd - .predStart or .np >= 400
                    .go = 0
                endif
            endwhile
            if .np < 4
                @structAdd: .name$, "omitted (fewer than 4 segments: chain ends)", .start, .t, 0, 0, 0, 0
                .stopWhy$ = .name$ + " omitted by its own stop rule"
            elsif .start > 180
                .stopWhy$ = "180-s limit"
            else
                # pool for this link: next register window, or the residue
                .gridTop = 25 * floor (min (10000, safeTop) / 25)
                for .attempt to 2
                    if .attempt = 2 and .residue = 0
                        .residue = 1
                        @noteAdd: "E", .name$ + ": register window exhausted, chain turns to the residue of all earlier pools (75-2475 Hz)"
                    endif
                    .pool# = zero# (400)
                    .pn = 0
                    for .n from 3 to 400
                        .fq = 25 * .n
                        if .fq <= .gridTop and use# [.n] = 0
                            if .residue
                                if .fq <= 2475
                                    .pn = .pn + 1
                                    .pool# [.pn] = .fq
                                endif
                            elsif .fq >= .lo and .fq <= .hi
                                .pn = .pn + 1
                                .pool# [.pn] = .fq
                            endif
                        endif
                    endfor
                    if .pn >= 3
                        .attempt = 2
                    endif
                endfor
                if .pn < 3
                    @structAdd: .name$, "omitted (frequency pool exhausted)", .start, .t, 0, 0, 0, 0
                    .stopWhy$ = "pool exhausted"
                else
                    .maxB = .np - 3
                    @aelaBlockSizes: "[E] " + .name$, .pn, .maxB
                    .nb = aelaBlockSizes.nb
                    .sz# = sizes#
                    .pt# = partialB#
                    @permute: .pn
                    .c0 = 0
                    .sndEnd = .start
                    .lastPk = .start
                    .comps = 0
                    .realB = 0
                    for .b to .nb
                        @sys1: 3
                        .pa = (sys1.r - 1) / 2
                        .pb = .pa
                        if chainSweeps
                            @sys1: 3
                            .pb = (sys1.r - 1) / 2
                        endif
                        @sys1: 6
                        .lt = .top - 15 + 3 * (sys1.r - 1)
                        .pk = .pts# [.b + 2]
                        .en = .pk + (.lt + 60) / 40
                        .bst = .start
                        if .b > 1
                            .bst = .pts# [.b - 1]
                        endif
                        # voice ceiling over the WHOLE block interval [bst, en):
                        # the maximum overlap occurs at bst or at an onset inside it
                        selectObject: planTab
                        .eo# = zero# (nEv)
                        .ee# = zero# (nEv)
                        for .e to nEv
                            .eo# [.e] = Get value: .e, "onset"
                            .ee# [.e] = Get value: .e, "end"
                        endfor
                        .active = 0
                        for .c to nEv + 1
                            if .c = nEv + 1
                                .tau = .bst
                            else
                                .tau = .eo# [.c]
                            endif
                            if .tau >= .bst and .tau < .en
                                .cnt = 0
                                for .e to nEv
                                    if .eo# [.e] <= .tau and .ee# [.e] > .tau
                                        .cnt = .cnt + 1
                                    endif
                                endfor
                                .active = max (.active, .cnt)
                            endif
                        endfor
                        if .en > 180
                            @blockAdd: .name$, .b, .bst, .pk, .en, .sz# [.b], .pa, .pb, .lt, 0, .pt# [.b], "not realised: would end after the 180-s limit"
                            .stopWhy$ = "180-s limit"
                        elsif .active + .sz# [.b] > voiceCeiling
                            @blockAdd: .name$, .b, .start, .pk, .en, .sz# [.b], .pa, .pb, .lt, 0, .pt# [.b], "not realised: voice ceiling " + string$ (voiceCeiling)
                        else
                            @blockAdd: .name$, .b, .bst, .pk, .en, .sz# [.b], .pa, .pb, .lt, 1, .pt# [.b], "enters at point " + string$ (.b - 1) + ", maximum at point " + string$ (.b + 2)
                            for .j to .sz# [.b]
                                .fq = .pool# [perm# [.c0 + .j]]
                                use# [.fq / 25] = 10 + .link
                                @planAdd: .name$, .b, .j, 0, 0, 1, .bst, .en, .fq, 0, .lt - 3 * (.j - 1), 0, .pa, .pb, 0, .en - .bst, 0, "E"
                                @bpAdd: planAdd.id, .bst, -60 - 3 * (.j - 1)
                                @bpAdd: planAdd.id, .pk, .lt - 3 * (.j - 1)
                                @bpAdd: planAdd.id, .en, -60 - 3 * (.j - 1)
                            endfor
                            .sndEnd = max (.sndEnd, .en)
                            .lastPk = max (.lastPk, .pk)
                            .comps = .comps + .sz# [.b]
                            .realB = .realB + 1
                        endif
                        .c0 = .c0 + .sz# [.b]
                    endfor
                    @structAdd: .name$, "realised", .start, .pts# [.np], .lastPk, .sndEnd, .realB, .comps
                    chainLinks = chainLinks + 1
                    .predStart = .start
                    .predEnd = .sndEnd
                    .predPeak = .lastPk
                    .predComps = .comps
                    if .realB = 0
                        .stopWhy$ = .name$ + " realised no block"
                    endif
                    .lo = .hi + 25
                    .hi = min (.lo * 2 - 25, 25 * floor (min (10000, safeTop) / 25))
                    .top = .top - 4
                    if .sndEnd > 180
                        .stopWhy$ = "180-s limit"
                    endif
                endif
            endif
        endif
    endfor
    if .stopWhy$ = ""
        .stopWhy$ = "maximum number of links (" + string$ (chainMaxLinks) + ")"
    endif
    chainStop$ = .stopWhy$
endproc

# ===========================================================================
# ETUDE PLANNER
#   One parent sound -> 11 transposition levels -> band categories -> cells.
#   Source-informed: the 21 documented cells, 11 time units, 6 articulations,
#   11 grades, 6 envelope forms, four montage layers.
#   The serial ORDERING (rotations, entrances) is a new design [E] derived
#   from the documented parameter system; it does not imitate the 1959 score.
#
# ETUDE ENVELOPE POLICY [I]  (documented: 3 dB grades, range -35..0 dB,
#   decays to -45 dB, slopes 20 / 8 / 3 dB/s falling and their reverses)
#   - grade g = 1..11 gives the PEAK level L = -3*(g-1) dB (0 .. -30 dB); the
#     printed range of 35 dB is kept as the envelope range, see below.
#   - falling forms start at L at the onset and fall at the slope for the
#     sounding portion D = articulation * unit. If the level would pass
#     -45 dB before D, the sound terminates where it reaches -45 dB.
#   - rising forms are the exact reverse: they END at L at onset + D. If the
#     start would lie below -45 dB, the sound begins where the rising line
#     crosses -45 dB (later than the nominal onset).
#   - slopes are never stretched; durations are never stretched; the rest is
#     the documented remainder of the unit, U - D, and any early termination
#     or late entry lengthens the silence (reported).
#   - the score draws the rendered breakpoints, dashed below -35 dB.
# ===========================================================================
procedure etudeSettings
    pitchSystem = 1
    bandModel = 1
    artMode = 1
    layerPasses = 2
    nLayers = 4
    matSet = 1
    entryMode = 1
    gradeVariation = 0
    restFactor = 1
    materialLevel = 1
    if advanced_settings
        beginPause: "Etude planner - documented alternatives and choices"
            optionmenu: "Pitch system", pitchSystem
                option: "Printed values (75 ... 3525 Hz)"
                option: "Calculated 500*(16/11)^n"
            optionmenu: "Band model", bandModel
                option: "Score-measured (2*(6-c) pitch steps)"
                option: "Geometric 4 oct to 1/3 oct"
            optionmenu: "Art mode", artMode
                option: "Geometric 15 ... 100 %"
                option: "Linear 15 ... 100 %"
            integer: "Layer passes", layerPasses
            optionmenu: "Material level", materialLevel
                option: "Equalize material peaks (each cell to peak 0.7)"
                option: "Preserve material energy (one gain for the family)"
            if not sourceInformed
                comment: "Creative extension"
                integer: "N layers", nLayers
                optionmenu: "Mat set", matSet
                    option: "21 documented cells"
                    option: "All 66 combinations"
                optionmenu: "Entry mode", entryMode
                    option: "Staggered (after one unit cycle)"
                    option: "Simultaneous"
                boolean: "Grade variation", gradeVariation
                positive: "Rest factor", restFactor
            endif
        endPause: "Run", 1
    endif
    if sourceInformed
        nLayers = 4
        matSet = 1
        entryMode = 1
        gradeVariation = 0
        restFactor = 1
    endif
    if layerPasses < 1 or layerPasses > 8
        exitScript: "Layer passes must be 1..8."
    endif
    if nLayers < 1 or nLayers > 8
        exitScript: "Number of layers must be 1..8."
    endif
    if restFactor <= 0 or restFactor > 4
        exitScript: "Rest factor must be > 0 and <= 4."
    endif
endproc

procedure etudeTables
    # [D] printed levels, [M] calculated levels (n = -5..+5 about 500 Hz)
    printedHz# = {75, 111, 162, 237, 345, 500, 727, 1048, 1524, 2217, 3525}
    calcHz# = zero# (11)
    for .k to 11
        calcHz# [.k] = 500 * (16/11) ^ (.k - 6)
    endfor
    if pitchSystem = 1
        levelHz# = printedHz#
    else
        levelHz# = calcHz#
    endif
    # [D] time units (s)
    unitS# = {0.25, 0.30, 0.40, 0.55, 0.75, 1.00, 1.30, 1.65, 2.05, 2.50, 3.00}
    # [D] endpoints 15 % and 100 %; [I] inner values
    artP# = zero# (6)
    for .a to 6
        if artMode = 1
            artP# [.a] = 0.15 * (1 / 0.15) ^ ((.a - 1) / 5)
        else
            artP# [.a] = 0.15 + 0.17 * (.a - 1)
        endif
    endfor
    # [D] slopes (dB/s): forms 1-3 falling, 4-6 rising
    slope# = {20, 8, 3, 20, 8, 3}
    # [D] 21-cell matrix, as level index (1 = 75 Hz) and category
    # 3525:6 2217:5 1524:4,6 1048:3,5 727:2,4,6 500:1,3,5 345:2,4,6 237:3,5 162:4,6 111:5 75:6
    cellLev# = zero# (66)
    cellCat# = zero# (66)
    nCell = 0
    for .k to 11
        for .c to 6
            .d = abs (.k - 6)
            .ok = (.c >= .d + 1) and ((.c - .d - 1) mod 2 = 0)
            if matSet = 2
                .ok = 1
            endif
            if .ok
                nCell = nCell + 1
                cellLev# [nCell] = .k
                cellCat# [nCell] = .c
            endif
        endfor
    endfor
    if matSet = 1 and nCell <> 21
        exitScript: "Internal: matrix has ", nCell, " cells (expected 21)."
    endif
    cellSound# = zero# (nCell)
    cellLo# = zero# (nCell)
    cellHi# = zero# (nCell)
    cellLen# = zero# (nCell)
    cellUse# = zero# (nCell)
endproc

# Edge frequency of the band of a cell [I/M]
procedure etudeBand: .k, .c
    .f = levelHz# [.k]
    if .c = 1
        .lo = 0
        .hi = 0
    elsif bandModel = 1 and .c <= 5
        .m = 6 - .c
        .lo = .f * (11/16) ^ .m
        .hi = .f * (16/11) ^ .m
        if pitchSystem = 1
            # edges on the printed neighbouring levels when they exist
            if .k - .m >= 1
                .lo = levelHz# [.k - .m]
            endif
            if .k + .m <= 11
                .hi = levelHz# [.k + .m]
            endif
        endif
    elsif bandModel = 1
        .lo = .f * 2 ^ (-1/6)
        .hi = .f * 2 ^ (1/6)
    else
        .w = 4 * (1/12) ^ ((.c - 2) / 4)
        .lo = .f * 2 ^ (- .w / 2)
        .hi = .f * 2 ^ (.w / 2)
    endif
    etudeBand.lo = .lo
    etudeBand.hi = .hi
endproc

# ---------------------------------------------------------------------------
# PARENT AND TRANSPOSED LEVELS
#   Synthetic [I]: a stationary cymbal-like parent described spectrally:
#     36 inharmonic partials (log-uniform 120-14000 Hz, slow independent
#     shimmer) weighted by two maxima at 475 Hz and 3000 Hz (the documented
#     450-500 and 2000-4500 Hz maxima), plus noise in the same two regions.
#     Transposition by r = f_level / 500 scales that description, which equals
#     tape-speed transposition of a stationary sound without aliasing and
#     without loss of duration. Partials above 0.45 sr are dropped.
#   Selected Sound [E]: tape-like transposition by resampling (Override
#     sampling frequency, then Resample with anti-alias filtering): duration
#     becomes len / r, content above 0.45 sr / r is lost when r > 1.
#     Events longer than their material are clipped (reported), never looped.
# ---------------------------------------------------------------------------
procedure etudeMaterials: .needLen
    .len = max (3.2, .needLen + 0.2)
    lvlSound# = zero# (11)
    lvlLen# = zero# (11)
    if sound_source = 1
        .np = 36
        pf# = zero# (.np)
        pw# = zero# (.np)
        pm# = zero# (.np)
        pph# = zero# (.np)
        for .i to .np
            pf# [.i] = 120 * (14000 / 120) ^ randomUniform (0, 1)
            .l1 = log2 (pf# [.i] / 475)
            .l2 = log2 (pf# [.i] / 3000)
            pw# [.i] = exp (-.l1 ^ 2 / (2 * 0.35 ^ 2)) + 0.8 * exp (-.l2 ^ 2 / (2 * 0.6 ^ 2)) + 0.05
            pm# [.i] = randomUniform (0.3, 3)
            pph# [.i] = randomUniform (0, 2 * pi)
        endfor
        .noise = Create Sound from formula: "parentNoise", 1, 0, .len, sr, "randomUniform(-1, 1)"
        for .k to 11
            .r = levelHz# [.k] / 500
            .s = Create Sound from formula: "level" + string$ (.k), 1, 0, .len, sr, "0"
            for .i to .np
                .fr = pf# [.i] * .r
                if .fr < safeTop
                    Formula: "self + " + fixed$ (pw# [.i], 6) + "*sin(2*pi*" + fixed$ (.fr, 4) + "*x + " + fixed$ (pph# [.i], 6) + ")*(1 + 0.25*sin(2*pi*" + fixed$ (pm# [.i], 4) + "*x))"
                endif
            endfor
            # noise in the two scaled regions
            for .reg to 2
                if .reg = 1
                    .a = 380 * .r
                    .b = 600 * .r
                    .g = 0.9
                else
                    .a = 1800 * .r
                    .b = 5000 * .r
                    .g = 0.7
                endif
                .b = min (.b, safeTop)
                if .b > .a + 40
                    selectObject: .noise
                    .nf = Filter (pass Hann band): .a, .b, min (200, (.b - .a) / 4)
                    selectObject: .s
                    Formula: "self + " + fixed$ (.g, 4) + "*object[" + string$ (.nf) + ", 1, col]"
                    removeObject: .nf
                endif
            endfor
            lvlSound# [.k] = .s
            lvlLen# [.k] = .len
        endfor
        removeObject: .noise
        parentDesc$ = "synthetic cymbal-like parent (36 partials + noise, maxima 475 / 3000 Hz) [I]"
    else
        selectObject: srcSoundId
        .srcSR = Get sampling frequency
        .srcCh = Get number of channels
        .srcDur = Get total duration
        .p = Copy: "parentCopy"
        # the source may not start at 0 s (e.g. a part extracted with its times)
        Shift times to: "start time", 0
        if .srcCh > 1
            .m = Convert to mono
            removeObject: .p
            .p = .m
            @noteAdd: "T", "Selected Sound has " + string$ (.srcCh) + " channels: converted to mono (channel average) on a copy; the original is unchanged."
        endif
        for .k to 11
            .r = levelHz# [.k] / 500
            selectObject: .p
            .c = Copy: "tmp"
            Override sampling frequency: .srcSR * .r
            .s = Resample: sr, 50
            removeObject: .c
            lvlSound# [.k] = .s
            lvlLen# [.k] = Get total duration
        endfor
        removeObject: .p
        parentDesc$ = "selected Sound (" + fixed$ (.srcDur, 3) + " s, " + string$ (.srcSR) + " Hz, " + string$ (.srcCh) + " ch), tape-like transposition [E]"
        @noteAdd: "E", "Selected-Sound transposition: material length = source length / r (" + fixed$ (.srcDur * 500 / levelHz# [11], 3) + " s at 3525 Hz level, " + fixed$ (.srcDur * 500 / levelHz# [1], 3) + " s at 75 Hz level); content above 0.45 sr / r is removed by the resampling filter."
    endif
    # cells: band-limited copies. Level policy [I]:
    #   1 equalize peaks: each cell scaled to peak 0.7, so a grade is the peak
    #     level of that sound relative to the 0-dB reference
    #   2 preserve energy: ONE gain for the whole family (loudest cell to 0.7),
    #     so filtering and transposition keep their natural level differences
    cellPk# = zero# (nCell)
    for .c to nCell
        .k = cellLev# [.c]
        .cat = cellCat# [.c]
        @etudeBand: .k, .cat
        .lo = max (20, etudeBand.lo)
        .hi = min (safeTop, etudeBand.hi)
        selectObject: lvlSound# [.k]
        if .cat = 1
            .s = Copy: "cell" + string$ (.c)
            .lo = 0
            .hi = 0
        else
            if .hi - .lo < 4
                # only possible when the band lies above the sampling limit [T]
                .lo = max (20, .hi - 4)
                @noteAdd: "T", "Cell " + string$ (.c) + ": band lies at or above 0.45 sr; reduced to the 4 Hz below the limit."
                selectObject: lvlSound# [.k]
            endif
            .s = Filter (pass Hann band): .lo, .hi, max (1, min (200, (.hi - .lo) / 4))
        endif
        .pk = Get absolute extremum: 0, 0, "None"
        cellPk# [.c] = .pk
        if .pk <= 1e-9
            @noteAdd: "T", "Cell " + string$ (.c) + " is silent (no source energy in its band)."
        endif
        cellSound# [.c] = .s
        cellLo# [.c] = .lo
        cellHi# [.c] = .hi
        cellLen# [.c] = Get total duration
    endfor
    for .k to 11
        removeObject: lvlSound# [.k]
    endfor
    # scalar loop: max() of a vector is not available in Praat 6.1.38
    .mx = 0
    for .c to nCell
        .mx = max (.mx, cellPk# [.c])
    endfor
    for .c to nCell
        if cellPk# [.c] > 1e-9
            selectObject: cellSound# [.c]
            if materialLevel = 1
                Formula: "self * " + fixed$ (0.7 / cellPk# [.c], 9)
            else
                Formula: "self * " + fixed$ (0.7 / .mx, 9)
            endif
        endif
    endfor
    if materialLevel = 2
        @noteAdd: "I", "Material level: energy preserved, one common gain " + fixed$ (20 * log10 (0.7 / .mx), 2) + " dB for all " + string$ (nCell) + " cells."
    endif
    matSound# = cellSound#
    matLen# = cellLen#
endproc

procedure removeMaterials
    if engine$ = "etude"
        for .c to nCell
            removeObject: cellSound# [.c]
        endfor
    elsif engine$ = "micro"
        for .c to nFrag
            removeObject: fragSound# [.c]
        endfor
    endif
endproc

# ---------------------------------------------------------------------------
# LAYERS [E]: independent serial rotations with co-prime steps
# ---------------------------------------------------------------------------
procedure etudePlan
    @etudeTables
    # base order of cells: by level, then category (already in that order)
    stepMat# = {1, 8, 5, 13, 2, 4, 10, 11}
    stepUnit# = {1, 10, 3, 4, 2, 5, 7, 9}
    stepArt# = {1, 5, 1, 5, 1, 5, 1, 5}
    stepGrade# = {2, 9, 3, 7, 4, 5, 6, 8}
    stepEnv# = {1, 5, 5, 1, 1, 5, 5, 1}
    # material steps must be co-prime with the number of cells (full cycles)
    for .q to 8
        .ok = 0
        while .ok = 0
            .a = stepMat# [.q]
            .b = nCell
            while .b > 0
                .tmp = .b
                .b = .a mod .b
                .a = .tmp
            endwhile
            if .a = 1
                .ok = 1
            else
                stepMat# [.q] = stepMat# [.q] + 1
            endif
        endwhile
    endfor
    .perLayer = layerPasses * nCell
    layerStart# = zero# (nLayers)
    layerEnd# = zero# (nLayers)
    layerEvents# = zero# (nLayers)
    etClipped = 0
    etEarly = 0
    etLate = 0
    .entry = 0
    for .ly to nLayers
        layerStart# [.ly] = .entry
        if stereo
            if spatial_mode = 3
                .pan = 0.15 + 0.7 * (.ly - 1) / max (1, nLayers - 1)
            endif
        else
            .pan = 0.5
        endif
        .t = .entry
        .nextEntry = -1
        for .i to .perLayer
            .cell = ((stepMat# [.ly] * (.i - 1) + 5 * (.ly - 1)) mod nCell) + 1
            .u = ((stepUnit# [.ly] * (.i - 1) + 3 * (.ly - 1)) mod 11) + 1
            .a = ((stepArt# [.ly] * (.i - 1) + 2 * (.ly - 1)) mod 6) + 1
            .g = ((stepGrade# [.ly] * (.i - 1) + 4 * (.ly - 1)) mod 11) + 1
            .ef = ((stepEnv# [.ly] * (.i - 1) + (.ly - 1)) mod 6) + 1
            .uu = unitS# [.u]
            .dd = artP# [.a] * .uu
            .rr = (.uu - .dd) * restFactor
            .lpk = -3 * (.g - 1)
            if gradeVariation
                .lpk = min (0, .lpk + randomInteger (-3, 3))
            endif
            if stereo and spatial_mode = 2
                .pan = randomUniform (0.04, 0.96)
            endif
            .sl = slope# [.ef]
            .on = .t
            if .ef <= 3
                .ds = min (.dd, (.lpk + 45) / .sl)
                if .ds < .dd
                    etEarly = etEarly + 1
                endif
                .b0 = .on
                .l0 = .lpk
                .b1 = .on + .ds
                .l1 = .lpk - .sl * .ds
            else
                .ds = min (.dd, (.lpk + 45) / .sl)
                if .ds < .dd
                    etLate = etLate + 1
                endif
                .b0 = .on + .dd - .ds
                .l0 = .lpk - .sl * .ds
                .b1 = .on + .dd
                .l1 = .lpk
            endif
            @planAdd: "L" + string$ (.ly), .cell, .i, .ly, .cell, 2, .b0, .b1, levelHz# [cellLev# [.cell]], cellCat# [.cell], .g, .ef, .pan, .pan, .uu, .dd, .rr, "D units,grades,slopes; I articulation,bands,envelope policy; E order"
            @bpAdd: planAdd.id, .b0, .l0
            @bpAdd: planAdd.id, .b1, .l1
            cellUse# [.cell] = cellUse# [.cell] + 1
            .t = .t + .dd + .rr
            if .i = 11
                .nextEntry = .t
            endif
        endfor
        layerEnd# [.ly] = .t
        layerEvents# [.ly] = .perLayer
        if entryMode = 1
            if .nextEntry < 0
                .nextEntry = .t
            endif
            .entry = .nextEntry
        endif
    endfor
    if etEarly > 0
        @noteAdd: "I", string$ (etEarly) + " falling envelopes reached -45 dB before the end of their sounding portion and terminated there."
    endif
    if etLate > 0
        @noteAdd: "I", string$ (etLate) + " rising envelopes would have started below -45 dB and enter late, at -45 dB."
    endif
endproc

procedure etudeInfo
    appendInfoLine: ""
    appendInfoLine: "--- Etude planner ---"
    appendInfoLine: "Parent: ", parentDesc$
    if pitchSystem = 1
        .ps$ = "printed values [D]"
    else
        .ps$ = "calculated 500*(16/11)^n [M]"
    endif
    if bandModel = 1
        .bm$ = "score-measured, category c = 2*(6-c) pitch steps [I]"
    else
        .bm$ = "geometric 4 -> 1/3 octave [I alternative]"
    endif
    if artMode = 1
        .am$ = "geometric"
    else
        .am$ = "linear"
    endif
    appendInfoLine: "Pitch system: ", .ps$, "; bands: ", .bm$
    appendInfoLine: "Articulation (sound share of unit): ", fixed$ (100 * artP# [1], 1), " ", fixed$ (100 * artP# [2], 1), " ", fixed$ (100 * artP# [3], 1), " ", fixed$ (100 * artP# [4], 1), " ", fixed$ (100 * artP# [5], 1), " ", fixed$ (100 * artP# [6], 1), " % (", .am$, "; inner four values [I])"
    appendInfoLine: "Cells: ", nCell, if matSet = 1 then " (documented matrix)" else " (all combinations [E])" fi, "; layers: ", nLayers, " x ", layerPasses * nCell, " events, serial rotations [E]"
    for .ly to nLayers
        if timeScale = 1
            appendInfoLine: "  layer ", .ly, ": ", fixed$ (layerStart# [.ly], 3), " - ", fixed$ (layerEnd# [.ly], 3), " s (native = rendered)"
        else
            appendInfoLine: "  layer ", .ly, ": native ", fixed$ (layerStart# [.ly], 3), " - ", fixed$ (layerEnd# [.ly], 3), " s; rendered ", fixed$ (layerStart# [.ly] * timeScale, 3), " - ", fixed$ (layerEnd# [.ly] * timeScale, 3), " s"
        endif
    endfor
    appendInfoLine: "Ends: last sounding termination ", fixed$ (lastSound, 3), " s | end of the serial structure (last unit incl. its rest) ", fixed$ (structEnd, 3), " s | output Sound ", fixed$ (finalDuration, 3), " s (structure + 0.05-s margin)"
    appendInfoLine: "Envelope boundary events: ", etEarly, " early terminations, ", etLate, " late entries; ", clipCount, " sounding portions ended early because the material is shorter (unit grid unchanged)"
    appendInfoLine: "Material level: ", if materialLevel = 1 then "equalized peaks [I]" else "energy preserved, one common gain [I alternative]" fi
endproc

procedure etudeReport
    appendInfoLine: ""
    appendInfoLine: "--- Band-width categories measured from the PWM score (ms_8-ms_17) ---"
    appendInfoLine: "drawn height in pitch steps, mean (sd, n): c1 10.30 (0.07, 11) c2 8.34 (0.07, 24) c3 6.36 (0.09, 30) c4 4.38 (0.08, 42) c5 2.38 (0.06, 57) c6 0.40 (0.06, 68)"
    appendInfoLine: "outline offset ~0.35-0.40 step -> 10, 8, 6, 4, 2, 0 steps; one 16:11 step = 0.54 oct, so categories are 1.08 oct apart"
    appendInfoLine: "population: 331 raw marks; excluded 72 (height between clusters), 6 (thin marks < 5 px), 21 (centre below the 11 levels = printed time labels); 232 classified bands, 228 inside the matrix (98.3 %); without the time-label exclusion 228 / 253 (90.1 %)"
    appendInfoLine: "centre offset from the nearest level 0.075 (sd 0.157) step"
    appendInfoLine: "per-band data: Etude_band_measurements.csv (delivered with the script; not needed at run time)"
    appendInfoLine: ""
    appendInfoLine: "--- Cells (level Hz, category, band, uses) ---"
    for .c to nCell
        appendInfoLine: .c, tab$, fixed$ (levelHz# [cellLev# [.c]], 1), tab$, cellCat# [.c], tab$, if cellCat# [.c] = 1 then "full band" else fixed$ (cellLo# [.c], 1) + "-" + fixed$ (cellHi# [.c], 1) + " Hz" fi, tab$, cellUse# [.c]
    endfor
    appendInfoLine: "Printed vs calculated level frequencies (Hz):"
    for .k to 11
        appendInfoLine: "  ", printedHz# [.k], tab$, fixed$ (calcHz# [.k], 1), tab$, fixed$ (100 * (printedHz# [.k] - calcHz# [.k]) / calcHz# [.k], 2), " %"
    endfor
endproc

# ===========================================================================
# MICROSTRUCTURES PLANNER - compositional extension [E] throughout.
# No primary source for Microstructures is in the archive; nothing here has
# been verified against the 1963 score. Published descriptions mention short
# fragments of glass / wood / metal impacts, chance sequences and loops; this
# planner turns those three words into a montage system:
#   CORPUS    fragments with persistent identity (created once, reused)
#   SEQUENCE  each layer owns a short ordered cell of fragment IDs + IOIs
#   LOOP      the cell repeats with its own irregular period (no common beat)
#   MEMORY    cells persist across sections and are transformed, never redrawn:
#             substitution, omission, reordering, rhythmic rescaling
#   FORM      the v1.6.1 finite-state controller now chooses SECTION states
#             that set population, persistence, density and layer activation;
#             layers emerge element by element and disappear by omission;
#             the work ends with a dispersal section.
# ===========================================================================
procedure microSettings
    nFrag = 16
    microSections = 8
    microLayers = 4
    microLogic = 3
    microHold = 1
    materialLevel = 1
    if advanced_settings
        beginPause: "Microstructures montage (compositional extension)"
            integer: "N frag", nFrag
            integer: "Micro sections", microSections
            integer: "Micro layers", microLayers
            optionmenu: "Micro logic", microLogic
                option: "Cycle"
                option: "Palindrome"
                option: "Adjacent aleatoric"
                option: "Directed aleatoric graph"
            integer: "Micro hold", microHold
            optionmenu: "Material level", materialLevel
                option: "Equalize fragment peaks (each to peak 0.7)"
                option: "Preserve fragment energy (one gain for the corpus)"
        endPause: "Run", 1
    endif
    if nFrag < 3 or nFrag > 64
        exitScript: "Fragments must be 3..64."
    endif
    if microSections < 1 or microSections > 40
        exitScript: "Sections must be 1..40."
    endif
    if microLayers < 1 or microLayers > 6
        exitScript: "Layers must be 1..6."
    endif
    if microHold < 1
        exitScript: "Hold must be >= 1 section."
    endif
endproc

# ---------------------------------------------------------------------------
# CORPUS: persistent fragments
#   synthetic [E]: three families informed by the description of the sources
#     1 glass-like: 5 inharmonic partials 1.4-8 kHz, decay 25-110 ms
#     2 wood-like : 3 damped modes 150-900 Hz + 2-ms noise click, decay 8-35 ms
#     3 metal-like: 8 inharmonic partials 300-5000 Hz, decay 120-500 ms
#   selected Sound [E]: fragments cut from the source (40-400 ms) at positions
#     whose local RMS reaches 5 % of the source peak (up to 30 tries), with
#     3-ms raised-cosine edges [T]. The source is never modified.
#   Every fragment is scaled to peak 0.7 [T] (same reference as the Etude cells).
# ---------------------------------------------------------------------------
procedure microCorpus
    fragSound# = zero# (nFrag)
    fragLen# = zero# (nFrag)
    fragFam# = zero# (nFrag)
    fragUse# = zero# (nFrag)
    fragPk# = zero# (nFrag)
    if sound_source = 2
        selectObject: srcSoundId
        .srcDur = Get total duration
        .srcSR = Get sampling frequency
        .srcCh = Get number of channels
        .p = Copy: "srcCopy"
        # fragment positions are drawn on 0 .. duration: make the copy start at 0
        # (a Sound extracted with its original times may start anywhere)
        Shift times to: "start time", 0
        if .srcCh > 1
            .m = Convert to mono
            removeObject: .p
            .p = .m
            @noteAdd: "T", "Selected Sound converted to mono (channel average) on a copy; the original is unchanged."
        endif
        if .srcSR <> sr
            selectObject: .p
            .rs = Resample: sr, 50
            removeObject: .p
            .p = .rs
            @noteAdd: "T", "Selected Sound resampled to " + string$ (sr) + " Hz on a copy."
        endif
        selectObject: .p
        .gpk = Get absolute extremum: 0, 0, "None"
        if .srcDur < 0.05
            removeObject: .p
            exitScript: "The selected Sound is shorter than 50 ms."
        endif
        for .i to nFrag
            .len = min (randomUniform (0.04, 0.4), .srcDur - 0.01)
            .found = 0
            .try = 0
            while .found = 0 and .try < 30
                .try = .try + 1
                .t0 = randomUniform (0, .srcDur - .len)
                selectObject: .p
                .r = Get root-mean-square: .t0, .t0 + .len
                if .r >= 0.05 * .gpk
                    .found = 1
                endif
            endwhile
            selectObject: .p
            .f = Extract part: .t0, .t0 + .len, "rectangular", 1, "no"
            .d = Get total duration
            Formula: "self * (if x < 0.003 then 0.5 - 0.5*cos(pi*x/0.003) else if x > " + fixed$ (.d - 0.003, 9) + " then 0.5 - 0.5*cos(pi*(" + fixed$ (.d, 9) + " - x)/0.003) else 1 fi fi)"
            fragFam# [.i] = 0
            @microFinishFrag: .i, .f
            if .found = 0
                @noteAdd: "T", "Fragment " + string$ (.i) + ": no region reached 5 % of the source peak in 30 tries; last position kept."
            endif
        endfor
        removeObject: .p
        corpusDesc$ = string$ (nFrag) + " fragments cut from the selected Sound (" + fixed$ (.srcDur, 3) + " s)"
    else
        for .i to nFrag
            .fam = ((.i - 1) mod 3) + 1
            fragFam# [.i] = .fam
            if .fam = 1
                .tau = randomUniform (0.025, 0.11)
                .np = 5
                .lo = 1400
                .hi = min (8000, safeTop)
            elsif .fam = 2
                .tau = randomUniform (0.008, 0.035)
                .np = 3
                .lo = 150
                .hi = 900
            else
                .tau = randomUniform (0.12, 0.5)
                .np = 8
                .lo = 300
                .hi = min (5000, safeTop)
            endif
            .len = min (0.6, max (0.04, 5 * .tau))
            .f = Create Sound from formula: "frag" + string$ (.i), 1, 0, .len, sr, "0"
            for .k to .np
                .fr = .lo * (.hi / .lo) ^ randomUniform (0, 1)
                .am = randomUniform (0.3, 1)
                .tk = .tau * randomUniform (0.6, 1.4)
                Formula: "self + " + fixed$ (.am, 4) + "*sin(2*pi*" + fixed$ (.fr, 3) + "*x)*exp(-x/" + fixed$ (.tk, 6) + ")"
            endfor
            if .fam = 2
                Formula: "self + (if x < 0.002 then 0.8*randomUniform(-1, 1)*(1 - x/0.002) else 0 fi)"
            endif
            Formula: "self * (if x < 0.0005 then x/0.0005 else 1 fi) * (if x > " + fixed$ (.len - 0.003, 9) + " then 0.5 - 0.5*cos(pi*(" + fixed$ (.len, 9) + " - x)/0.003) else 1 fi)"
            @microFinishFrag: .i, .f
        endfor
        corpusDesc$ = string$ (nFrag) + " synthetic fragments, families glass-like / wood-like / metal-like [E]"
    endif
    # level policy [T]: equalize peaks (default) or one gain for the corpus
    # scalar loop: max() of a vector is not available in Praat 6.1.38
    .mx = 0
    for .i to nFrag
        .mx = max (.mx, fragPk# [.i])
    endfor
    for .i to nFrag
        if fragPk# [.i] > 1e-9
            selectObject: fragSound# [.i]
            if materialLevel = 1
                Formula: "self * " + fixed$ (0.7 / fragPk# [.i], 9)
            else
                Formula: "self * " + fixed$ (0.7 / .mx, 9)
            endif
        else
            @noteAdd: "T", "Fragment " + string$ (.i) + " is silent."
        endif
    endfor
    matSound# = fragSound#
    matLen# = fragLen#
endproc

procedure microFinishFrag: .i, .f
    selectObject: .f
    fragPk# [.i] = Get absolute extremum: 0, 0, "None"
    Rename: "fragment_" + string$ (.i)
    fragSound# [.i] = .f
    fragLen# [.i] = Get total duration
endproc

# State characters [E]: layers, IOI range (s), population share, persistence
# (loops before a transformation), fragment-length cap (s), section length (s)
procedure microStateParams: .st
    if .st = 1
        .layers = 1
        .ioiA = 0.30
        .ioiB = 0.70
        .pop = 0.30
        .persist = 4
        .cap = 0.6
        .secLen = 10
        .lev = -6
    elsif .st = 2
        .layers = 2
        .ioiA = 0.18
        .ioiB = 0.45
        .pop = 0.45
        .persist = 5
        .cap = 0.6
        .secLen = 12
        .lev = -4
    elsif .st = 3
        .layers = 3
        .ioiA = 0.045
        .ioiB = 0.13
        .pop = 0.70
        .persist = 1
        .cap = 0.07
        .secLen = 8
        .lev = -9
    else
        .layers = 4
        .ioiA = 0.07
        .ioiB = 0.22
        .pop = 1.00
        .persist = 2
        .cap = 0.25
        .secLen = 10
        .lev = -7
    endif
    microStateParams.layers = min (.layers, microLayers)
endproc

procedure microPlan
    # Target duration [T]: section lengths shrink for targets under 40 s, so a
    # short target still holds at least one section before the dispersal;
    # the exact end is then set by an onset-only fit (fragments unchanged).
    microSecScale = 1
    if timing = 2
        microSecScale = min (1, target_duration_s / 40)
    endif
    @microCorpus
    # population order: a fixed random ranking of the corpus; a state with
    # share p uses the first ceil(p * nFrag) fragments of that ranking
    @permute: nFrag
    popRank# = perm#
    .maxCell = 7
    cellId## = zero## (microLayers, .maxCell)
    cellIoi## = zero## (microLayers, .maxCell)
    cellLen# = zero# (microLayers)
    cellOmit# = zero# (microLayers)
    layerT# = zero# (microLayers)
    layerOn# = zero# (microLayers)
    layerGrow# = zero# (microLayers)
    layerLoops# = zero# (microLayers)
    layerSince# = zero# (microLayers)
    secStart# = zero# (60)
    secState# = zero# (60)
    loopMarkT# = zero# (4000)
    loopMarkL# = zero# (4000)
    nLoopMark = 0
    microMut# = zero# (4)
    .state = 1
    .dir = 1
    .inState = 0
    .t = 0
    .sec = 0
    .ending = 0
    .done = 0
    while .done = 0
        .sec = .sec + 1
        if .ending = 0
            if timing = 2
                if .sec > 1 and .t >= target_duration_s - 9 * microSecScale
                    .ending = 1
                endif
            elsif .sec > microSections
                .ending = 1
            endif
        endif
        if .sec > 1 and .ending = 0
            .inState = .inState + 1
            if .inState >= microHold
                @chooseNextState: microLogic, .state, .dir
                .state = chooseNextState.next
                .dir = chooseNextState.newDirection
                .inState = 0
            endif
        endif
        @microStateParams: .state
        .nAct = microStateParams.layers
        .popN = max (2, ceiling (microStateParams.pop * nFrag))
        .secLen = microStateParams.secLen * microSecScale
        if .ending
            .nAct = 0
            .secLen = 9 * microSecScale
        endif
        secStart# [.sec] = .t
        secState# [.sec] = if .ending then 0 else .state fi
        .secEnd = .t + .secLen
        # activation / deactivation (layers persist; inactive ones dissolve)
        for .ly to microLayers
            if .ly <= .nAct and layerOn# [.ly] = 0
                layerOn# [.ly] = 1
                layerGrow# [.ly] = 1
                layerT# [.ly] = .t + randomUniform (0, 0.5)
                if cellLen# [.ly] = 0
                    cellLen# [.ly] = randomInteger (3, .maxCell)
                    for .k to cellLen# [.ly]
                        cellId## [.ly, .k] = popRank# [randomInteger (1, .popN)]
                        cellIoi## [.ly, .k] = randomUniform (microStateParams.ioiA, microStateParams.ioiB)
                    endfor
                endif
            elsif .ly <= .nAct and layerOn# [.ly] = 2
                # a dissolving layer is taken up again with its remembered cell
                layerOn# [.ly] = 1
                cellOmit# [.ly] = 0
            elsif .ly > .nAct and layerOn# [.ly] = 1
                layerOn# [.ly] = 2
            endif
        endfor
        # rhythmic memory: rescale existing cells into the new IOI range
        for .ly to microLayers
            if cellLen# [.ly] > 0 and .ending = 0
                .mean = 0
                for .k to cellLen# [.ly]
                    .mean = .mean + cellIoi## [.ly, .k]
                endfor
                .mean = .mean / cellLen# [.ly]
                .target = (microStateParams.ioiA + microStateParams.ioiB) / 2
                for .k to cellLen# [.ly]
                    cellIoi## [.ly, .k] = cellIoi## [.ly, .k] * .target / .mean
                endfor
                # population change: substitute IDs outside the new population
                for .k to cellLen# [.ly]
                    .inPop = 0
                    for .q to .popN
                        if popRank# [.q] = cellId## [.ly, .k]
                            .inPop = 1
                        endif
                    endfor
                    if .inPop = 0
                        cellId## [.ly, .k] = popRank# [randomInteger (1, .popN)]
                        microMut# [1] = microMut# [1] + 1
                    endif
                endfor
            endif
        endfor
        # run the loops of every sounding layer to the end of the section
        for .ly to microLayers
            while layerOn# [.ly] > 0 and layerT# [.ly] < .secEnd
                nLoopMark = min (4000, nLoopMark + 1)
                loopMarkT# [nLoopMark] = layerT# [.ly]
                loopMarkL# [nLoopMark] = .ly
                layerLoops# [.ly] = layerLoops# [.ly] + 1
                # elements sounding in this loop: emergence / dissolution
                .nPlay = cellLen# [.ly]
                if layerGrow# [.ly] > 0
                    .nPlay = min (cellLen# [.ly], layerGrow# [.ly])
                    layerGrow# [.ly] = layerGrow# [.ly] + 1
                    if layerGrow# [.ly] > cellLen# [.ly]
                        layerGrow# [.ly] = 0
                    endif
                endif
                if layerOn# [.ly] = 2
                    # dissolution: one element per loop; proportionally more
                    # when a short Target duration has shrunk the sections
                    cellOmit# [.ly] = cellOmit# [.ly] + max (1, round (1 / microSecScale))
                    .nPlay = cellLen# [.ly] - cellOmit# [.ly]
                    if .nPlay <= 0
                        layerOn# [.ly] = 0
                        cellOmit# [.ly] = 0
                    endif
                endif
                .omitOne = 0
                if layerOn# [.ly] = 1 and .ending = 0 and randomUniform (0, 1) < 0.15
                    .omitOne = randomInteger (1, cellLen# [.ly])
                    microMut# [2] = microMut# [2] + 1
                endif
                .tt = layerT# [.ly]
                for .k to cellLen# [.ly]
                    if .k <= .nPlay and .k <> .omitOne and layerOn# [.ly] > 0
                        .id = cellId## [.ly, .k]
                        .d = min (fragLen# [.id] - 4 / sr, microStateParams.cap)
                        if .ending
                            .d = fragLen# [.id] - 4 / sr
                        endif
                        .lv = microStateParams.lev - 2 * (.ly - 1)
                        if .ending
                            .lv = -8 - 2 * (.ly - 1)
                        endif
                        if stereo and spatial_mode = 2
                            .pan = 0.1 + 0.8 * (.id - 1) / max (1, nFrag - 1)
                        elsif stereo
                            .pan = 0.15 + 0.7 * (.ly - 1) / max (1, microLayers - 1)
                        else
                            .pan = 0.5
                        endif
                        @planAdd: "M" + string$ (.ly), .id, layerLoops# [.ly], .ly, .id, 2, .tt, .tt + .d, 0, 0, .lv, if .ending then 0 else .state fi, .pan, .pan, 0, .d, 0, "E"
                        @bpAdd: planAdd.id, .tt, .lv
                        @bpAdd: planAdd.id, .tt + .d, .lv
                        fragUse# [.id] = fragUse# [.id] + 1
                    endif
                    .tt = .tt + cellIoi## [.ly, .k]
                endfor
                # loop period = sum of IOIs + an irregular gap (no common beat)
                layerT# [.ly] = .tt + randomUniform (0.05, 0.35) * (microStateParams.ioiA + microStateParams.ioiB)
                # transformation after the state's persistence
                layerSince# [.ly] = layerSince# [.ly] + 1
                if layerSince# [.ly] >= microStateParams.persist and layerOn# [.ly] = 1 and .ending = 0
                    layerSince# [.ly] = 0
                    .r = randomUniform (0, 1)
                    if .r < 0.5
                        cellId## [.ly, randomInteger (1, cellLen# [.ly])] = popRank# [randomInteger (1, .popN)]
                        microMut# [1] = microMut# [1] + 1
                    elsif .r < 0.8
                        .a = randomInteger (1, cellLen# [.ly])
                        .b = randomInteger (1, cellLen# [.ly])
                        .x = cellId## [.ly, .a]
                        cellId## [.ly, .a] = cellId## [.ly, .b]
                        cellId## [.ly, .b] = .x
                        microMut# [3] = microMut# [3] + 1
                    else
                        .x = cellId## [.ly, 1]
                        for .k to cellLen# [.ly] - 1
                            cellId## [.ly, .k] = cellId## [.ly, .k + 1]
                        endfor
                        cellId## [.ly, cellLen# [.ly]] = .x
                        microMut# [4] = microMut# [4] + 1
                    endif
                endif
            endwhile
        endfor
        .t = .secEnd
        if .ending
            .alive = 0
            for .ly to microLayers
                if layerOn# [.ly] > 0
                    .alive = 1
                    layerOn# [.ly] = 2
                endif
            endfor
            if .alive = 0 or .sec > 60
                .done = 1
            endif
        endif
        if .sec >= 59
            .ending = 1
        endif
    endwhile
    nSec = .sec
endproc

procedure microInfo
    appendInfoLine: ""
    appendInfoLine: "--- Microstructures montage (compositional extension, no source verification) ---"
    appendInfoLine: "Corpus: ", corpusDesc$
    .line$ = "Fragment uses:"
    .reused = 0
    for .i to nFrag
        .line$ = .line$ + " " + string$ (.i) + ":" + string$ (fragUse# [.i])
        if fragUse# [.i] >= 2
            .reused = .reused + 1
        endif
    endfor
    appendInfoLine: .line$
    appendInfoLine: .reused, " of ", nFrag, " fragments recur (2 or more uses)"
    .s$ = ""
    for .s to nSec
        .s$ = .s$ + if secState# [.s] = 0 then " end" else " S" + string$ (secState# [.s]) fi
    endfor
    appendInfoLine: "Sections (FSM states): ", .s$
    appendInfoLine: "Loops per layer:", if microLayers >= 1 then " " + string$ (layerLoops# [1]) else "" fi, if microLayers >= 2 then " " + string$ (layerLoops# [2]) else "" fi, if microLayers >= 3 then " " + string$ (layerLoops# [3]) else "" fi, if microLayers >= 4 then " " + string$ (layerLoops# [4]) else "" fi
    appendInfoLine: "Transformations: substitutions ", microMut# [1], ", single omissions ", microMut# [2], ", swaps ", microMut# [3], ", rotations ", microMut# [4]
endproc

procedure microReport
    appendInfoLine: ""
    appendInfoLine: "--- Fragments (id, family, length s, uses) ---"
    for .i to nFrag
        appendInfoLine: .i, tab$, fragFam# [.i], tab$, fixed$ (fragLen# [.i], 4), tab$, fragUse# [.i]
    endfor
    appendInfoLine: "--- Sections (start native = planned; start rendered = after the onset-only fit x " + fixed$ (onsetFit, 6) + "; state) ---"
    for .s to nSec
        appendInfoLine: .s, tab$, fixed$ (secStart0# [.s], 3), tab$, fixed$ (secStart# [.s], 3), tab$, secState# [.s]
    endfor
endproc

# ===========================================================================
# REALIZATION SCORES (v2.0). Everything is drawn from the event plan, the
# breakpoint table and the structure tables of THIS run - i.e. the rendered
# envelopes, not idealised ones. Colour is this program's graphic
# convention and says nothing about historical authenticity.
# Layout: 8-inch canvas, inner viewports 0.60 - 7.70 in, summary panel last.
# ===========================================================================
procedure vText: .x0, .x1, .y0, .y1, .size, .hpos, .halign$, .text$
    Font size: .size
    Select inner viewport: .x0, .x1, .y0, .y1
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: .hpos, .halign$, 0.5, "half", .text$
endproc

procedure vRail: .y0, .y1, .size, .text$
    Font size: .size
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text special: -0.045, "centre", 0.5, "bottom", "Times", .size, "90", .text$
endproc

procedure vBox: .y0, .y1
    Font size: 6
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
endproc

procedure vSummary: .y0, .y1
    Font size: 6
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
endproc

procedure vTimeAxis: .y0, .y1, .tEnd
    @tickStep: .tEnd
    Font size: 6
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, .tEnd, 0, 1
    Colour: "Black"
    Marks bottom every: 1, tickStep.s, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"
endproc

# pan p (0 = left, 1 = right) -> colour graded between two colours
# (two colours with a graded transition: Kotonski's own suggestion for
#  showing direction, AELA score footnote)
procedure panColour: .p
    .p = max (0, min (1, .p))
    .r = 0.16 + (0.82 - 0.16) * .p
    .g = 0.36 + (0.24 - 0.36) * .p
    .b = 0.78 + (0.16 - 0.78) * .p
    panColour.c$ = "{" + fixed$ (.r, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.b, 3) + "}"
endproc

procedure idColour: .i
    .h = ((.i - 1) * 0.618034) mod 1
    .v = if (.i mod 2) = 0 then 0.78 else 0.62 fi
    .s = 0.62
    .k = floor (.h * 6)
    .f = .h * 6 - .k
    .p = .v * (1 - .s)
    .q = .v * (1 - .f * .s)
    .t = .v * (1 - (1 - .f) * .s)
    if .k = 0
        .r = .v
        .g = .t
        .b = .p
    elsif .k = 1
        .r = .q
        .g = .v
        .b = .p
    elsif .k = 2
        .r = .p
        .g = .v
        .b = .t
    elsif .k = 3
        .r = .p
        .g = .q
        .b = .v
    elsif .k = 4
        .r = .t
        .g = .p
        .b = .v
    else
        .r = .v
        .g = .p
        .b = .q
    endif
    idColour.c$ = "{" + fixed$ (.r, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.b, 3) + "}"
endproc

procedure tickStep: .span
    .raw = .span / 8
    .p = 10 ^ floor (log10 (.raw))
    .m = .raw / .p
    if .m < 1.5
        .m = 1
    elsif .m < 3.5
        .m = 2
    elsif .m < 7.5
        .m = 5
    else
        .m = 10
    endif
    tickStep.s = .m * .p
endproc

# ---------------------------------------------------------------------------
# AELA: (A) frequency-time strokes, lower edge = frequency, thickness =
# level, colour = direction; A/B/C and turning points; block maxima.
# (B) 25-Hz grid pool ledger. (C) structure timeline incl. omissions.
# ---------------------------------------------------------------------------
procedure drawAela
    Erase all
    Solid line
    Line width: 1
    .tEnd = planEnd.t
    .fMax = 0
    .fMin = 1e9
    selectObject: planTab
    for .e to nEv
        .f = Get value: .e, "freq"
        .fMax = max (.fMax, .f)
        .fMin = min (.fMin, .f)
    endfor
    .yLo = log10 (max (20, .fMin * 0.8))
    .yHi = log10 (.fMax * 1.4)
    .th = 0.036 * (.yHi - .yLo)
    .sc = timeScale

    if sourceInformed
        @vText: 0.60, 7.70, 0.05, 0.38, 13, 0.5, "centre", "##AELA - Episode I realisation score##"
    else
        @vText: 0.60, 7.70, 0.05, 0.38, 13, 0.5, "centre", "##AELA - Episode I and derived structures##"
    endif
    .sub$ = profile$ + "   ·   " + seedLabel$ + "   ·   " + string$ (nEv) + " sine components   ·   " + fixed$ (finalDuration, 1) + " s"
    if timeScale <> 1
        .sub$ = .sub$ + "   ·   time x " + fixed$ (timeScale, 3)
    endif
    @vText: 0.60, 7.70, 0.38, 0.58, 7, 0.5, "centre", .sub$

    # ---------------- panel A
    .a0 = 0.95
    .a1 = 5.10
    Font size: 6
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, .yLo, .yHi
    Colour: "{0.88, 0.88, 0.90}"
    .grid# = {50, 100, 200, 500, 1000, 2000, 5000, 10000}
    for .k to 8
        if log10 (.grid# [.k]) > .yLo and log10 (.grid# [.k]) < .yHi
            Draw line: 0, log10 (.grid# [.k]), .tEnd, log10 (.grid# [.k])
        endif
    endfor
    # structural verticals A, B, C (+ Ic sequence end)
    Colour: "{0.55, 0.55, 0.58}"
    Dotted line
    Draw line: aelaB * .sc, .yLo, aelaB * .sc, .yHi
    Draw line: aelaC * .sc, .yLo, aelaC * .sc, .yHi
    Solid line
    .dt = .tEnd / 700
    for .e to nEv
        selectObject: planTab
        .f = Get value: .e, "freq"
        .pA = Get value: .e, "pA"
        .pB = Get value: .e, "pB"
        .bp0 = Get value: .e, "bp0"
        .nbp = Get value: .e, "nbp"
        .lf = log10 (.f)
        selectObject: bpTab
        .e0 = Get value: .bp0, "t"
        .e1 = Get value: .bp0 + .nbp - 1, "t"
        for .k from .bp0 to .bp0 + .nbp - 2
            selectObject: bpTab
            .ta = Get value: .k, "t"
            .da = Get value: .k, "dB"
            .tb = Get value: .k + 1, "t"
            .db = Get value: .k + 1, "dB"
            .n = max (1, ceiling ((.tb - .ta) / .dt))
            for .s to .n
                .x0 = .ta + (.s - 1) * (.tb - .ta) / .n
                .x1 = .ta + .s * (.tb - .ta) / .n
                .lev = .da + (.db - .da) * (.s - 0.5) / .n
                .h = .th * max (0, (.lev + 60) / 60)
                # levels below -60 dB (Ib/Ic tones start at -63 ... -75 dB) are
                # rendered, so they are drawn as hairlines rather than hidden
                if .lev > -90
                    .pp = .pA + (.pB - .pA) * ((.x0 + .x1) / 2 - .e0) / max (1e-9, .e1 - .e0)
                    @panColour: .pp
                    Paint rectangle: panColour.c$, .x0, .x1, .lf, .lf + max (.h, 0.0025 * (.yHi - .yLo))
                endif
            endfor
        endfor
    endfor
    # turning points of series I (ticks at the top) and block maxima
    Colour: "Black"
    .tk = 0.018 * (.yHi - .yLo)
    for .j to aelaM
        Draw line: tPts# [.j] * .sc, .yHi, tPts# [.j] * .sc, .yHi - .tk
    endfor
    selectObject: blockTab
    for .i to nBlockRow
        .rl = Get value: .i, "realised"
        .s$ = Get value: .i, "struct"
        if .rl = 1 and .s$ <> "Ia"
            .pk = Get value: .i, "peak"
            Draw line: .pk * .sc, .yLo, .pk * .sc, .yLo + .tk
        endif
    endfor
    # labels A B C
    Font size: 7
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    Text: 0, "left", .yHi - 2.2 * .tk, "half", " ##A##"
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    Text: aelaB * .sc, "left", .yHi - 2.2 * .tk, "half", " ##B##"
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    Text: aelaC * .sc, "left", .yHi - 2.2 * .tk, "half", " ##C##"
    @vBox: .a0, .a1
    Font size: 6
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    .ylab# = {75, 125, 250, 500, 1000, 2000, 4000, 8000}
    for .k to 8
        if log10 (.ylab# [.k]) > .yLo and log10 (.ylab# [.k]) < .yHi
            One mark left: log10 (.ylab# [.k]), "no", "yes", "no", string$ (.ylab# [.k])
        endif
    endfor
    @tickStep: .tEnd
    Select inner viewport: 0.60, 7.70, .a0, .a1
    Axes: 0, .tEnd, .yLo, .yHi
    Marks bottom every: 1, tickStep.s, "yes", "yes", "no"
    @vRail: .a0, .a1, 7, "frequency (Hz, log)"
    @vText: 0.60, 7.70, .a1 + 0.22, .a1 + 0.38, 6, 0.5, "centre", "stroke: lower edge = frequency, thickness = level (-60 ... 0 dB; hairline below -60 dB), colour = direction R1 (blue, left) ... R5 (red, right); ticks: turning points (top), block maxima (bottom)"

    # ---------------- panel B: pool ledger on the 25-Hz grid
    .b0 = 5.75
    .b1 = 6.35
    .gMax = 2475
    for .n to 400
        if use# [.n] >= 10
            .gMax = max (.gMax, 25 * .n)
        endif
    endfor
    Font size: 6
    Select inner viewport: 0.60, 7.70, .b0, .b1
    Axes: 50, .gMax + 25, 0, 1
    Paint rectangle: "{0.995, 0.993, 0.987}", 50, .gMax + 25, 0, 1
    for .n from 3 to .gMax / 25
        .u = use# [.n]
        if .u = 1
            .c$ = "{0.12, 0.27, 0.62}"
        elsif .u = 2
            .c$ = "{0.30, 0.52, 0.85}"
        elsif .u = 3
            .c$ = "{0.20, 0.58, 0.32}"
        elsif .u = 4
            .c$ = "{0.55, 0.75, 0.30}"
        elsif .u = 5
            .c$ = "{0.84, 0.50, 0.14}"
        elsif .u = 7 or .u = 8
            .c$ = "{0.70, 0.70, 0.70}"
        elsif .u >= 10
            .c$ = "{0.62, 0.30, 0.55}"
        else
            .c$ = "{0.91, 0.91, 0.92}"
        endif
        Paint rectangle: .c$, 25 * .n - 9, 25 * .n + 9, 0.08, 0.92
    endfor
    @vBox: .b0, .b1
    Font size: 6
    Select inner viewport: 0.60, 7.70, .b0, .b1
    Axes: 50, .gMax + 25, 0, 1
    @tickStep: .gMax
    Marks bottom every: 1, tickStep.s, "yes", "yes", "no"
    Text bottom: "yes", "25-Hz grid (Hz, linear)"
    @vRail: .b0, .b1, 7, "pools"
    @vText: 0.60, 7.70, .b0 - 0.14, .b0 - 0.02, 6, 0, "left", "dark blue Ia (1)  ·  light blue Ia (2)  ·  green inherited by Ib (sounding)  ·  yellow-green Ib (9)  ·  orange Ic (16)  ·  grey selected, unused  ·  violet creative links  ·  pale: never selected"

    # ---------------- panel C: structure timeline
    .c0 = 6.90
    .c1 = 7.75
    Font size: 6
    Select inner viewport: 0.60, 7.70, .c0, .c1
    Axes: 0, .tEnd, 0, nStruct
    Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, 0, nStruct
    selectObject: structTab
    for .i to nStruct
        .st = Get value: .i, "start"
        .en = Get value: .i, "sndEnd"
        .s$ = Get value: .i, "state"
        .y = nStruct - .i
        if .en > .st
            Paint rectangle: "{0.55, 0.60, 0.72}", .st * .sc, .en * .sc, .y + 0.25, .y + 0.75
        endif
    endfor
    selectObject: blockTab
    Colour: "Black"
    for .i to nBlockRow
        .rl = Get value: .i, "realised"
        .s$ = Get value: .i, "struct"
        .pk = Get value: .i, "peak"
        for .q to nStruct
            selectObject: structTab
            .nm$ = Get value: .q, "name"
            if .nm$ = .s$ and .rl = 1 and .s$ <> "Ia"
                Draw line: .pk * .sc, nStruct - .q + 0.2, .pk * .sc, nStruct - .q + 0.8
            endif
        endfor
        selectObject: blockTab
    endfor
    for .i to nStruct
        selectObject: structTab
        .nm$ = Get value: .i, "name"
        .s$ = Get value: .i, "state"
        .st = Get value: .i, "start"
        .lbl$ = .nm$
        if .s$ <> "realised"
            .lbl$ = .nm$ + ": " + .s$
        endif
        Font size: 6
        Select inner viewport: 0.60, 7.70, .c0, .c1
        Axes: 0, .tEnd, 0, nStruct
        if .st * .sc > 0.55 * .tEnd and .s$ <> "realised"
            Text: .tEnd, "right", nStruct - .i + 0.5, "half", .lbl$ + " "
        else
            Text: .st * .sc, "left", nStruct - .i + 0.5, "half", " " + .lbl$
        endif
    endfor
    @vBox: .c0, .c1
    @vTimeAxis: .c0, .c1, .tEnd
    @vRail: .c0, .c1, 7, "structures"

    # ---------------- summary
    .s0 = 8.25
    .s1 = 8.95
    @vSummary: .s0, .s1
    @vText: 0.62, 7.68, .s0 + 0.03, .s0 + 0.17, 7, 0, "left", "##Summary##"
    @vText: 0.62, 7.68, .s0 + 0.17, .s0 + 0.31, 6, 0, "left", "B = " + fixed$ (aelaB, 2) + " s after " + string$ (aelaM) + " turning points; C = " + fixed$ (aelaC, 2) + " s; Ib: " + string$ (ibReal) + " of " + string$ (ibNb) + " blocks realised, maxima every " + string$ (ibStep) + " points; Ic: " + icState$
    @vText: 0.62, 7.68, .s0 + 0.31, .s0 + 0.45, 6, 0, "left", "Interpretations [I]: Ic stop rule = " + icRule$ + "; draw (7) = " + levelMapping$ + "; pools = " + exhaust$
    if sourceInformed
        @vText: 0.62, 7.68, .s0 + 0.45, .s0 + 0.59, 6, 0, "left", "Draws (1)-(18) as documented [D]; all times on the logarithmic 1.3 scale; frequencies on the 25-Hz grid. A source-informed procedural model - not the 1970 realisation."
    else
        @vText: 0.62, 7.68, .s0 + 0.45, .s0 + 0.59, 6, 0, "left", "Episode I as documented [D/I], then " + string$ (chainLinks) + " derived structure(s) X1... [E] inheriting pools, points and spans; chain stopped by: " + chainStop$
    endif
    @vBox: .s0, .s1
    Select outer viewport: 0, 8, 0, 9.1
endproc

# ---------------------------------------------------------------------------
# ETUDE: four layer systems in the manner of the PWM score: above, the band
# on the 11-level staff; below, the rendered dB envelope (dashed line at
# -35 dB, floor -45 dB); a unit bracket shows sound and rest. Inset: the
# 21-cell matrix with use counts.
# ---------------------------------------------------------------------------
procedure etudeY: .f
    # position on the printed-level staff (1 = 75 Hz ... 11 = 3525 Hz),
    # piecewise in log frequency between the levels in use
    if .f <= levelHz# [1]
        .y = 1 + ln (.f / levelHz# [1]) / ln (16/11)
    elsif .f >= levelHz# [11]
        .y = 11 + ln (.f / levelHz# [11]) / ln (16/11)
    else
        .y = 1
        for .k to 10
            if .f >= levelHz# [.k] and .f <= levelHz# [.k + 1]
                .y = .k + ln (.f / levelHz# [.k]) / ln (levelHz# [.k + 1] / levelHz# [.k])
            endif
        endfor
    endif
    etudeY.y = .y
endproc

procedure catColour: .c
    if .c = 1
        catColour.c$ = "{0.55, 0.30, 0.15}"
    elsif .c = 2
        catColour.c$ = "{0.78, 0.42, 0.18}"
    elsif .c = 3
        catColour.c$ = "{0.86, 0.62, 0.20}"
    elsif .c = 4
        catColour.c$ = "{0.40, 0.62, 0.36}"
    elsif .c = 5
        catColour.c$ = "{0.25, 0.50, 0.72}"
    else
        catColour.c$ = "{0.30, 0.30, 0.62}"
    endif
endproc

procedure drawEtude
    Erase all
    Solid line
    Line width: 1
    # time axis = the complete serial structure (incl. the terminal rest)
    .tEnd = structEnd
    .sc = timeScale
    @vText: 0.60, 7.70, 0.05, 0.38, 13, 0.5, "centre", "##ETIUDA-inspired realisation score##"
    .sub$ = profile$ + "   ·   " + seedLabel$ + "   ·   " + string$ (nLayers) + " montage layers   ·   " + string$ (nEv) + " sounds from " + string$ (nCell) + " cells   ·   " + fixed$ (finalDuration, 1) + " s"
    @vText: 0.60, 7.70, 0.38, 0.58, 7, 0.5, "centre", .sub$
    .top = 0.85
    .sysH = min (1.55, 6.3 / nLayers)
    for .ly to nLayers
        .y0 = .top + (.ly - 1) * .sysH
        .hz0 = .y0
        .hz1 = .y0 + 0.58 * .sysH - 0.04
        .db0 = .hz1 + 0.04
        .db1 = .y0 + .sysH - 0.10
        # Hz staff
        Font size: 6
        Select inner viewport: 0.60, 7.70, .hz0, .hz1
        Axes: 0, .tEnd, 0.3, 11.7
        Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, 0.3, 11.7
        Colour: "{0.86, 0.86, 0.88}"
        for .k to 11
            Draw line: 0, .k, .tEnd, .k
        endfor
        selectObject: planTab
        for .e to nEv
            selectObject: planTab
            .l = Get value: .e, "layer"
            if .l = .ly
                .on = Get value: .e, "onset"
                .en = Get value: .e, "end"
                .cell = Get value: .e, "block"
                .un = Get value: .e, "unit"
                .cat = cellCat# [.cell]
                .k = cellLev# [.cell]
                if .cat = 1
                    .ya = 0.5
                    .yb = 11.5
                else
                    @etudeY: cellLo# [.cell]
                    .ya = etudeY.y
                    @etudeY: cellHi# [.cell]
                    .yb = etudeY.y
                endif
                .ya = max (0.35, .ya)
                .yb = min (11.65, max (.yb, .ya + 0.12))
                @catColour: .cat
                Paint rectangle: catColour.c$, .on, max (.en, .on + .tEnd / 900), .ya, .yb
                Colour: "{0.20, 0.20, 0.22}"
                Draw rectangle: .on, max (.en, .on + .tEnd / 900), .ya, .yb
            endif
        endfor
        @vBox: .hz0, .hz1
        Font size: 5
        Select inner viewport: 0.60, 7.70, .hz0, .hz1
        Axes: 0, .tEnd, 0.3, 11.7
        One mark left: 1, "no", "yes", "no", fixed$ (levelHz# [1], 0)
        One mark left: 6, "no", "yes", "no", "500"
        One mark left: 11, "no", "yes", "no", fixed$ (levelHz# [11], 0)
        # dB staff
        Font size: 6
        Select inner viewport: 0.60, 7.70, .db0, .db1
        Axes: 0, .tEnd, -46, 1
        Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, -46, 1
        Colour: "{0.86, 0.86, 0.88}"
        for .k from 0 to 7
            Draw line: 0, -5 * .k, .tEnd, -5 * .k
        endfor
        for .e to nEv
            selectObject: planTab
            .l = Get value: .e, "layer"
            if .l = .ly
                .bp0 = Get value: .e, "bp0"
                .un = Get value: .e, "unit"
                .cell = Get value: .e, "block"
                selectObject: bpTab
                .t0 = Get value: .bp0, "t"
                .l0 = Get value: .bp0, "dB"
                .t1 = Get value: .bp0 + 1, "t"
                .l1 = Get value: .bp0 + 1, "dB"
                @catColour: cellCat# [.cell]
                .ns = max (1, ceiling ((.t1 - .t0) / (.tEnd / 900)))
                for .s to .ns
                    .xa = .t0 + (.s - 1) * (.t1 - .t0) / .ns
                    .xb = .t0 + .s * (.t1 - .t0) / .ns
                    .lv = .l0 + (.l1 - .l0) * (.s - 0.5) / .ns
                    Paint rectangle: catColour.c$, .xa, .xb, -45, .lv
                endfor
                Colour: "Black"
                Draw line: .t0, -45, .t0, .l0
                Draw line: .t0, .l0, .t1, .l1
                Draw line: .t1, .l1, .t1, -45
            endif
        endfor
        Colour: "{0.35, 0.35, 0.38}"
        Dashed line
        Draw line: 0, -35, .tEnd, -35
        Solid line
        @vBox: .db0, .db1
        Font size: 5
        Select inner viewport: 0.60, 7.70, .db0, .db1
        Axes: 0, .tEnd, -46, 1
        One mark left: 0, "no", "yes", "no", "0"
        One mark left: -35, "no", "yes", "no", "-35"
        Select inner viewport: 0.60, 7.70, .db0, .db1
        Axes: 0, .tEnd, -46, 1
        @tickStep: .tEnd
        Marks bottom every: 1, tickStep.s, if .ly = nLayers then "yes" else "no" fi, "yes", "no"
        @vRail: .hz0, .db1, 7, "layer " + string$ (.ly)
    endfor
    .yb = .top + nLayers * .sysH
    @vText: 0.60, 7.70, .yb + 0.08, .yb + 0.22, 6, 0.5, "centre", "time (s)   ·   upper staff: band on the 11 levels (colour = band category 1 wide ... 6 narrow)   ·   lower staff: rendered level, dB (dashed: -35 dB; floor -45 dB)"

    # matrix inset + summary
    .m0 = .yb + 0.40
    .m1 = .m0 + 1.10
    Font size: 6
    Select inner viewport: 0.60, 2.40, .m0, .m1
    Axes: 0.5, 6.5, 0.5, 11.5
    Paint rectangle: "{0.995, 0.993, 0.987}", 0.5, 6.5, 0.5, 11.5
    .mx = 1
    for .c to nCell
        .mx = max (.mx, cellUse# [.c])
    endfor
    for .c to nCell
        .shade = 0.92 - 0.70 * cellUse# [.c] / .mx
        .col$ = "{" + fixed$ (.shade, 3) + ", " + fixed$ (.shade, 3) + ", " + fixed$ (min (1, .shade + 0.05), 3) + "}"
        Paint rectangle: .col$, cellCat# [.c] - 0.45, cellCat# [.c] + 0.45, cellLev# [.c] - 0.45, cellLev# [.c] + 0.45
    endfor
    @vBox: .m0, .m1
    Font size: 5
    Select inner viewport: 0.60, 2.40, .m0, .m1
    Axes: 0.5, 6.5, 0.5, 11.5
    for .k to 11
        One mark left: .k, "no", "no", "no", fixed$ (levelHz# [.k], 0)
    endfor
    for .c to 6
        One mark bottom: .c, "no", "no", "no", string$ (.c)
    endfor
    Font size: 6
    Select inner viewport: 0.60, 2.40, .m0, .m1
    Axes: 0.5, 6.5, 0.5, 11.5
    .mn = 1e9
    for .c to nCell
        .mn = min (.mn, cellUse# [.c])
    endfor
    if .mn = .mx
        Text top: "no", "##cells## used (each " + string$ (.mx) + " times)"
    else
        Text top: "no", "##cells## (shade = uses, " + string$ (.mn) + "-" + string$ (.mx) + ")"
    endif
    .s0 = .m0
    .s1 = .m1
    Font size: 6
    Select inner viewport: 2.70, 7.70, .s0, .s1
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    .lines$ [1] = "##Summary##"
    .lines$ [2] = "Pitch: " + if pitchSystem = 1 then "printed levels [D]" else "calculated 500*(16/11)^n [M]" fi + "; bands: " + if bandModel = 1 then "score-measured [I]" else "geometric [I alt.]" fi
    .lines$ [3] = "Articulation " + fixed$ (100 * artP# [1], 0) + " / " + fixed$ (100 * artP# [2], 0) + " / " + fixed$ (100 * artP# [3], 0) + " / " + fixed$ (100 * artP# [4], 0) + " / " + fixed$ (100 * artP# [5], 0) + " / " + fixed$ (100 * artP# [6], 0) + " \%  of the unit (inner four [I])"
    .lines$ [4] = "Envelope policy [I]: " + string$ (etEarly) + " early terminations at -45 dB, " + string$ (etLate) + " late entries; slopes never stretched"
    .lines$ [5] = "Layer rotations and entrances: new serial design [E]"
    .lines$ [6] = "Parent: " + if sound_source = 1 then "synthetic, spectrum after the documented maxima [I]" else "selected Sound, tape-like transposition [E]" fi
    for .i to 6
        Font size: if .i = 1 then 7 else 6 fi
        Select inner viewport: 2.72, 7.68, .s0 + 0.03 + (.i - 1) * 0.165, .s0 + 0.03 + .i * 0.165
        Axes: 0, 1, 0, 1
        Text: 0, "left", 0.5, "half", .lines$ [.i]
    endfor
    Font size: 6
    Select inner viewport: 2.70, 7.70, .s0, .s1
    Axes: 0, 1, 0, 1
    Draw inner box
    Select outer viewport: 0, 8, 0, .m1 + 0.25
endproc

# ---------------------------------------------------------------------------
# MICROSTRUCTURES: (A) layer lanes, one colour per fragment identity, loop
# starts as ticks, sections with their FSM state; (B) recurrence raster
# (time x fragment id, colour = layer).
# ---------------------------------------------------------------------------
procedure drawMicro
    Erase all
    Solid line
    Line width: 1
    .tEnd = planEnd.t
    @vText: 0.60, 7.70, 0.05, 0.38, 13, 0.5, "centre", "##MICROSTRUCTURES-inspired montage score##"
    .sub$ = "compositional extension (no source verification)   ·   " + seedLabel$ + "   ·   " + string$ (nFrag) + " fragments   ·   " + string$ (nEv) + " occurrences   ·   " + fixed$ (finalDuration, 1) + " s"
    @vText: 0.60, 7.70, 0.38, 0.58, 7, 0.5, "centre", .sub$
    # section ribbon
    .r0 = 0.80
    .r1 = 1.02
    Font size: 6
    Select inner viewport: 0.60, 7.70, .r0, .r1
    Axes: 0, .tEnd, 0, 1
    for .s to nSec
        .a = secStart# [.s]
        .b = if .s < nSec then secStart# [.s + 1] else .tEnd fi
        .st = secState# [.s]
        if .st = 1
            .c$ = "{0.18, 0.55, 0.75}"
        elsif .st = 2
            .c$ = "{0.28, 0.62, 0.36}"
        elsif .st = 3
            .c$ = "{0.84, 0.62, 0.18}"
        elsif .st = 4
            .c$ = "{0.78, 0.34, 0.20}"
        else
            .c$ = "{0.60, 0.60, 0.62}"
        endif
        if .b > .a
            Paint rectangle: .c$, .a, min (.b, .tEnd), 0.1, 0.9
        endif
    endfor
    for .s to nSec
        .lab$ = if secState# [.s] = 0 then "end" else "S" + string$ (secState# [.s]) fi
        Font size: 6
        Select inner viewport: 0.60, 7.70, .r0, .r1
        Axes: 0, .tEnd, 0, 1
        Colour: "White"
        Text: secStart# [.s], "left", 0.5, "half", " ##" + .lab$ + "##"
    endfor
    Colour: "Black"
    @vBox: .r0, .r1
    @vRail: .r0, .r1, 6, "state"
    # lanes
    .l0 = 1.15
    .laneH = 0.62
    for .ly to microLayers
        .y0 = .l0 + (.ly - 1) * .laneH
        .y1 = .y0 + .laneH - 0.06
        Font size: 6
        Select inner viewport: 0.60, 7.70, .y0, .y1
        Axes: 0, .tEnd, 0, 1
        Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, 0, 1
        Colour: "{0.80, 0.80, 0.82}"
        for .s from 2 to nSec
            Draw line: secStart# [.s], 0, secStart# [.s], 1
        endfor
        for .e to nEv
            selectObject: planTab
            .l = Get value: .e, "layer"
            if .l = .ly
                .on = Get value: .e, "onset"
                .en = Get value: .e, "end"
                .id = Get value: .e, "block"
                @idColour: .id
                .yy = 0.12 + 0.76 * (.id - 1) / max (1, nFrag - 1)
                Paint rectangle: idColour.c$, .on, max (.en, .on + .tEnd / 1200), .yy - 0.06, .yy + 0.06
            endif
        endfor
        Colour: "Black"
        for .m to nLoopMark
            if loopMarkL# [.m] = .ly and loopMarkT# [.m] <= .tEnd
                Draw line: loopMarkT# [.m], 0.92, loopMarkT# [.m], 1
            endif
        endfor
        @vBox: .y0, .y1
        @vRail: .y0, .y1, 6, "L" + string$ (.ly)
    endfor
    .lEnd = .l0 + microLayers * .laneH
    @vText: 0.60, 7.70, .lEnd - 0.02, .lEnd + 0.12, 6, 0.5, "centre", "lanes: bar height position = fragment id (1 low ... " + string$ (nFrag) + " high), colour = fragment identity; ticks at the top = loop starts; grey verticals = section changes"
    # recurrence raster
    .q0 = .lEnd + 0.35
    .q1 = .q0 + 1.6
    Font size: 6
    Select inner viewport: 0.60, 7.70, .q0, .q1
    Axes: 0, .tEnd, 0.5, nFrag + 0.5
    Paint rectangle: "{0.995, 0.993, 0.987}", 0, .tEnd, 0.5, nFrag + 0.5
    for .e to nEv
        selectObject: planTab
        .on = Get value: .e, "onset"
        .en = Get value: .e, "end"
        .id = Get value: .e, "block"
        .ly = Get value: .e, "layer"
        @panColour: (.ly - 1) / max (1, microLayers - 1)
        Paint rectangle: panColour.c$, .on, max (.en, .on + .tEnd / 1200), .id - 0.38, .id + 0.38
    endfor
    @vBox: .q0, .q1
    Font size: 5
    Select inner viewport: 0.60, 7.70, .q0, .q1
    Axes: 0, .tEnd, 0.5, nFrag + 0.5
    One mark left: 1, "no", "yes", "no", "1"
    One mark left: nFrag, "no", "yes", "no", string$ (nFrag)
    @vTimeAxis: .q0, .q1, .tEnd
    @vRail: .q0, .q1, 6, "fragment id"
    @vText: 0.60, 7.70, .q1 + 0.38, .q1 + 0.52, 6, 0.5, "centre", "recurrence: every occurrence of every fragment; colour = layer (blue L1 ... red L" + string$ (microLayers) + ")"
    # summary
    .s0 = .q1 + 0.70
    .s1 = .s0 + 0.62
    @vSummary: .s0, .s1
    .reused = 0
    .maxUse = 0
    for .i to nFrag
        if fragUse# [.i] >= 2
            .reused = .reused + 1
        endif
        .maxUse = max (.maxUse, fragUse# [.i])
    endfor
    @vText: 0.62, 7.68, .s0 + 0.03, .s0 + 0.17, 7, 0, "left", "##Summary##"
    @vText: 0.62, 7.68, .s0 + 0.17, .s0 + 0.31, 6, 0, "left", corpusDesc$ + "; " + string$ (.reused) + " of " + string$ (nFrag) + " recur; max " + string$ (.maxUse) + " uses of one fragment"
    @vText: 0.62, 7.68, .s0 + 0.31, .s0 + 0.45, 6, 0, "left", "Transformations: " + string$ (microMut# [1]) + " substitutions, " + string$ (microMut# [2]) + " omissions, " + string$ (microMut# [3]) + " swaps, " + string$ (microMut# [4]) + " rotations; FSM states choose section behaviour [E]"
    @vText: 0.62, 7.68, .s0 + 0.45, .s0 + 0.59, 6, 0, "left", "Microstructures-INSPIRED: no primary source for this work was available; nothing here is verified against the 1963 score."
    @vBox: .s0, .s1
    Select outer viewport: 0, 8, 0, .s1 + 0.2
endproc

# ===========================================================================
# LEGACY FSM ENGINE (v1.6.1 behaviour)
# Everything from "VALIDATION OF STATE MATERIAL CODES" to the end of this
# procedure is the v1.6.1 code, unchanged except for the Info title and the
# name of its drawing procedure. Only this preamble differs: preset values are
# loaded as defaults (editable in the Advanced dialog) instead of silently
# overwriting form fields, and the preset amplitude is a trim relative to 0.60.
# ===========================================================================
procedure runLegacy
    frequency_min_Hz = 100
    frequency_max_Hz = 8000
    density_multiplier = 1.0
    attack_ms = 6
    release_ms = 10
    noise_bandwidth_Hz = 900
    state1_type = 1
    state2_type = 2
    state3_type = 3
    state4_type = 4
    serial_grid_mode = 0
    microstructure_mode = 0
    aela_mode = 0
    preset_name$ = "Custom Finite-State Field"
    presetDur = target_duration_s
    presetAmp = 0.60
    num_events = 140
    transition_logic = 1
    state_hold_events = 8

    if preset = 1
        presetDur = 32
        num_events = 121
        presetAmp = 0.58
        transition_logic = 1
        state_hold_events = 11
        frequency_min_Hz = 120
        frequency_max_Hz = 6500
        density_multiplier = 0.92
        attack_ms = 4
        release_ms = 10
        noise_bandwidth_Hz = 700
        state1_type = 4
        state2_type = 4
        state3_type = 4
        state4_type = 4
        serial_grid_mode = 1
        preset_name$ = "Etude-inspired Serial Parameter Field"
    elsif preset = 2
        presetDur = 36
        num_events = 260
        presetAmp = 0.52
        transition_logic = 3
        state_hold_events = 3
        frequency_min_Hz = 100
        frequency_max_Hz = 9000
        density_multiplier = 0.55
        attack_ms = 2
        release_ms = 8
        noise_bandwidth_Hz = 1500
        state1_type = 3
        state2_type = 2
        state3_type = 4
        state4_type = 4
        microstructure_mode = 1
        preset_name$ = "Microstructures-inspired Fragment Montage"
    elsif preset = 3
        presetDur = 36
        num_events = 190
        presetAmp = 0.50
        transition_logic = 4
        state_hold_events = 1
        frequency_min_Hz = 25
        frequency_max_Hz = 10000
        density_multiplier = 0.90
        attack_ms = 4
        release_ms = 12
        noise_bandwidth_Hz = 500
        state1_type = 1
        state2_type = 1
        state3_type = 1
        state4_type = 1
        aela_mode = 1
        preset_name$ = "Aela-inspired 25-Hz Sine Field"
    elsif preset = 4
        presetDur = 50
        num_events = 90
        presetAmp = 0.56
        transition_logic = 1
        state_hold_events = 12
        frequency_min_Hz = 700
        frequency_max_Hz = 6500
        density_multiplier = 1.25
        attack_ms = 3
        release_ms = 6
        noise_bandwidth_Hz = 500
        state1_type = 1
        state2_type = 1
        state3_type = 3
        state4_type = 4
        preset_name$ = "Sparse Point Field"
    elsif preset = 5
        presetDur = 34
        num_events = 320
        presetAmp = 0.46
        transition_logic = 3
        state_hold_events = 2
        frequency_min_Hz = 180
        frequency_max_Hz = 8500
        density_multiplier = 0.46
        attack_ms = 2
        release_ms = 6
        noise_bandwidth_Hz = 1200
        state1_type = 4
        state2_type = 2
        state3_type = 4
        state4_type = 4
        preset_name$ = "Dense Mixed State Field"
    endif

    # Duration: the preset's own length (Native) or the form value (Target).
    # The Custom preset has no own length and always uses the form value.
    if timing = 2 or preset = 6
        duration_s = target_duration_s
    else
        duration_s = presetDur
    endif
    # Amplitude: preset trim relative to the 0.60 reference.
    global_amplitude = presetAmp * (global_amplitude / ampTrimRef)

    if advanced_settings
        beginPause: "Legacy FSM engine - preset values (editable)"
            integer: "Num events", num_events
            optionmenu: "Transition logic", transition_logic
                option: "Cycle"
                option: "Palindrome"
                option: "Adjacent aleatoric"
                option: "Directed aleatoric graph"
            integer: "State hold events", state_hold_events
            positive: "Frequency minimum (Hz)", frequency_min_Hz
            positive: "Frequency maximum (Hz)", frequency_max_Hz
            positive: "IOI density multiplier", density_multiplier
            positive: "Attack (ms)", attack_ms
            positive: "Release (ms)", release_ms
            positive: "Nominal noise bandwidth (Hz)", noise_bandwidth_Hz
            integer: "State 1 material (1 tone, 2 noise, 3 metallic, 4 mixed)", state1_type
            integer: "State 2 material (1 tone, 2 noise, 3 metallic, 4 mixed)", state2_type
            integer: "State 3 material (1 tone, 2 noise, 3 metallic, 4 mixed)", state3_type
            integer: "State 4 material (1 tone, 2 noise, 3 metallic, 4 mixed)", state4_type
        endPause: "Run", 1
    endif

    if duration_s <= 0 or duration_s > 180
        exitScript: "Duration must be > 0 and <= 180 seconds."
    endif
    if num_events < 2 or num_events > 4000
        exitScript: "Number of events must be between 2 and 4000."
    endif
    if global_amplitude <= 0 or global_amplitude > 2
        exitScript: "Effective amplitude must be > 0 and <= 2."
    endif
    if state_hold_events < 1 or state_hold_events > num_events
        exitScript: "State hold events must be >= 1 and <= number of events."
    endif
    if frequency_min_Hz <= 0 or frequency_max_Hz <= frequency_min_Hz
        exitScript: "Frequency range must satisfy 0 < minimum < maximum."
    endif
    if density_multiplier <= 0 or density_multiplier > 10
        exitScript: "IOI density multiplier must be > 0 and <= 10."
    endif
    if attack_ms <= 0 or release_ms <= 0
        exitScript: "Attack and release must be greater than zero."
    endif
    if noise_bandwidth_Hz <= 0
        exitScript: "Noise bandwidth must be greater than zero."
    endif

    # ---- VALIDATION OF STATE MATERIAL CODES and the v1.6.1 engine follow ----

for s from 1 to 4
    if s = 1
        tt = state1_type
    elsif s = 2
        tt = state2_type
    elsif s = 3
        tt = state3_type
    else
        tt = state4_type
    endif

    if tt < 1 or tt > 4
        exitScript: "Every state material code must be 1, 2, 3 or 4."
    endif
endfor

if transition_logic = 1
    transition_name$ = "Cycle"
elsif transition_logic = 2
    transition_name$ = "Palindrome"
elsif transition_logic = 3
    transition_name$ = "Adjacent aleatoric"
else
    transition_name$ = "Directed aleatoric graph"
endif

if spatial_mode = 1
    spatial_name$ = "Mono"
elsif spatial_mode = 2
    spatial_name$ = "Event Spread"
else
    spatial_name$ = "State Positions"
endif

sr = sample_rate_Hz
safeTop = 0.45*sr
n_events = num_events
total_dur = duration_s
global_amp = global_amplitude
attack_t = attack_ms/1000
release_t = release_ms/1000

# ---------------------------------------------------------------------------
# FREQUENCY SAFETY
# ---------------------------------------------------------------------------
frequency_scale = 1

if aela_mode
    effective_min_Hz = max(25,frequency_min_Hz)
    effective_max_Hz = 25*floor(min(frequency_max_Hz,safeTop)/25)
    if effective_max_Hz < 50
        exitScript: "Sample rate is too low for the requested Aela-inspired grid."
    endif
else
    frequency_scale = min(1,safeTop/frequency_max_Hz)
    effective_min_Hz = frequency_min_Hz*frequency_scale
    effective_max_Hz = frequency_max_Hz*frequency_scale

    if effective_min_Hz < 20
        exitScript: "Sampling-headroom scaling would move the lower frequency below 20 Hz."
    endif
endif

# Metallic transient contains ratios up to 2.13.
metalSafeTop = safeTop/2.13

# ---------------------------------------------------------------------------
# RANDOMNESS
# ---------------------------------------------------------------------------
seedWasFixed = 0
if random_seed > 0
    random_initializeWithSeedUnsafelyButPredictably (random_seed)
    seedWasFixed = 1
    seedLabel$ = "seed " + string$(random_seed)
else
    seedLabel$ = "seed random"
endif

uid$ = string$(randomInteger(10000,99999))

# ---------------------------------------------------------------------------
# EVENT ARRAYS / STATE DATA
# ---------------------------------------------------------------------------
startTime# = zero#(n_events)
dur# = zero#(n_events)
ioi# = zero#(n_events)
amp# = zero#(n_events)
type# = zero#(n_events)
freq# = zero#(n_events)
bandwidth# = zero#(n_events)
state# = zero#(n_events)
pan# = zero#(n_events)
articulation# = zero#(n_events)
# Serial grid positions, logged so the realization score can show the scales
# themselves rather than only their audible consequences.
pitchIdx# = zero#(n_events)
durIdx# = zero#(n_events)
ampIdx# = zero#(n_events)
ioiIdx# = zero#(n_events)

stateType# = zero#(4)
stateType#[1] = state1_type
stateType#[2] = state2_type
stateType#[3] = state3_type
stateType#[4] = state4_type

stateCount# = zero#(4)
transitionCount## = zero##(4,4)
transitionDecisionCount = 0

# ---------------------------------------------------------------------------
# PROCEDURE: MATERIAL TYPE
# ---------------------------------------------------------------------------


# ---------------------------------------------------------------------------
# PROCEDURE: NEXT STATE
# ---------------------------------------------------------------------------


# ---------------------------------------------------------------------------
# EVENT REALIZATION
# ---------------------------------------------------------------------------
clearinfo
writeInfoLine: "=============================================="
writeInfoLine: "  KOTONSKI-INFORMED GENERATOR v2.0 - LEGACY FSM ENGINE (v1.6.1)"
writeInfoLine: "=============================================="
appendInfoLine: "Preset: ", preset_name$
appendInfoLine: "Scope: finite-state study / historical analogy, NOT reconstruction"
appendInfoLine: "Duration: ", fixed$(total_dur,2), " s"
appendInfoLine: "Events: ", n_events
appendInfoLine: "Transition controller: ", transition_name$
appendInfoLine: "State hold: ", state_hold_events, " event(s)"
appendInfoLine: "Spatial mode: ", spatial_name$
appendInfoLine: "Frequency range used: ",
    ... fixed$(effective_min_Hz,1), " - ",
    ... fixed$(effective_max_Hz,1), " Hz"
if aela_mode
    appendInfoLine: "Aela-inspired grid: 25-Hz arithmetic spacing preserved"
else
    appendInfoLine: "Common frequency scale: ", fixed$(frequency_scale,5)
endif
appendInfoLine: "Randomness: ", seedLabel$
appendInfoLine: ""
appendInfoLine: "Generating event/state realization..."

current_state = 1
state_direction = 1
events_in_state = 0
rawTime = 0
rawLatestEnd = 0

for i from 1 to n_events

    state#[i] = current_state
    stateCount#[current_state] = stateCount#[current_state]+1

    # ----------------------------------------------------------
    # STATE CHARACTER
    # ----------------------------------------------------------
    if current_state = 1
        dMin = 0.018
        dMax = 0.070
        ioiMin = 0.18
        ioiMax = 0.55
        regCenter = 0.78
        regSpread = 0.18
        ampMin = 0.38
        ampMax = 0.72

    elsif current_state = 2
        dMin = 0.12
        dMax = 0.35
        ioiMin = 0.09
        ioiMax = 0.24
        regCenter = 0.26
        regSpread = 0.23
        ampMin = 0.42
        ampMax = 0.80

    elsif current_state = 3
        dMin = 0.012
        dMax = 0.050
        ioiMin = 0.025
        ioiMax = 0.095
        regCenter = 0.68
        regSpread = 0.28
        ampMin = 0.30
        ampMax = 0.64

    else
        dMin = 0.080
        dMax = 0.240
        ioiMin = 0.030
        ioiMax = 0.110
        regCenter = 0.46
        regSpread = 0.45
        ampMin = 0.36
        ampMax = 0.76
    endif

    # ----------------------------------------------------------
    # ENGINE-SPECIFIC SERIAL PARAMETER ANALOGY
    # ----------------------------------------------------------
    if serial_grid_mode
        pitchIndex = ((7*(i-1)) mod 11)+1
        durIndex = ((3*(i-1)+2) mod 11)+1
        ampIndex = ((5*(i-1)+4) mod 11)+1
        articulationIndex = ((5*(i-1)) mod 6)+1

        pos = (pitchIndex-1)/10
        dur#[i] = dMin+(dMax-dMin)*(durIndex-1)/10
        amp#[i] = ampMin+(ampMax-ampMin)*(ampIndex-1)/10
        articulation#[i] = articulationIndex
        pitchIdx#[i] = pitchIndex
        durIdx#[i] = durIndex
        ampIdx#[i] = ampIndex
        ioiIdx#[i] = ((2*(i-1)+3) mod 11)+1

        # Six articulation classes are mapped to three synthetic source classes
        # plus envelope tendency. This is an engine analogy, not Kotoński's
        # historical articulation table.
        if articulationIndex <= 2
            type#[i] = 1
        elsif articulationIndex <= 4
            type#[i] = 2
        else
            type#[i] = 3
        endif

        ioi#[i] =
            ... density_multiplier*(ioiMin+(ioiMax-ioiMin)*
            ... (((2*(i-1)+3) mod 11)/10))

    else
        pos = regCenter+randomUniform(-regSpread,regSpread)
        pos = max(0,min(1,pos))

        dur#[i] = randomUniform(dMin,dMax)
        ioi#[i] = density_multiplier*randomUniform(ioiMin,ioiMax)
        amp#[i] = randomUniform(ampMin,ampMax)
        articulation#[i] = randomInteger(1,6)
        pitchIdx#[i] = 0
        durIdx#[i] = 0
        ampIdx#[i] = 0
        ioiIdx#[i] = 0

        if aela_mode
            type#[i] = 1
        else
            @chooseMaterial: stateType#[current_state]
            type#[i] = chooseMaterial.result
        endif
    endif

    # Microstructures-inspired montage: shorten selected fragments and increase
    # overlap variability, while retaining the same explicit state controller.
    if microstructure_mode
        if randomUniform(0,1) < 0.45
            dur#[i] = dur#[i]*randomUniform(0.35,0.75)
        endif
        ioi#[i] = ioi#[i]*randomUniform(0.55,1.15)
    endif

    # ----------------------------------------------------------
    # FREQUENCY
    # ----------------------------------------------------------
    if aela_mode
        rawF =
            ... effective_min_Hz*
            ... (effective_max_Hz/effective_min_Hz)^pos
        f = 25*round(rawF/25)
        f = max(25,min(effective_max_Hz,f))

    else
        f =
            ... effective_min_Hz*
            ... (effective_max_Hz/effective_min_Hz)^pos
        f = max(effective_min_Hz,min(effective_max_Hz,f))
    endif

    if type#[i] = 3
        f = min(f,metalSafeTop)
    endif

    freq#[i] = f

    bwFactor = randomUniform(0.65,1.35)
    bandwidth#[i] = noise_bandwidth_Hz*bwFactor

    # ----------------------------------------------------------
    # SPATIAL POSITION
    # ----------------------------------------------------------
    if spatial_mode = 1
        pan#[i] = 0.5

    elsif spatial_mode = 2
        pan#[i] = randomUniform(0.04,0.96)

    else
        if current_state = 1
            pan#[i] = 0.08
        elsif current_state = 2
            pan#[i] = 0.36
        elsif current_state = 3
            pan#[i] = 0.64
        else
            pan#[i] = 0.92
        endif
    endif

    startTime#[i] = rawTime
    rawLatestEnd = max(rawLatestEnd,rawTime+dur#[i])

    if i < n_events
        rawTime = rawTime+ioi#[i]
    endif

    # ----------------------------------------------------------
    # STATE DECISION
    # ----------------------------------------------------------
    events_in_state = events_in_state+1

    if events_in_state >= state_hold_events and i < n_events
        oldState = current_state

        @chooseNextState:
            ... transition_logic,current_state,state_direction

        current_state = chooseNextState.next
        state_direction = chooseNextState.newDirection
        transitionCount##[oldState,current_state] =
            ... transitionCount##[oldState,current_state]+1
        transitionDecisionCount = transitionDecisionCount+1
        events_in_state = 0
    endif
endfor

# ---------------------------------------------------------------------------
# EXACT-DURATION TIME NORMALIZATION
# ---------------------------------------------------------------------------
if rawLatestEnd <= 0
    if seedWasFixed
        random_initializeSafelyAndUnpredictably ()
    endif
    exitScript: "Internal timing realization is invalid."
endif

timeScale = total_dur/rawLatestEnd
totalEventDur = 0

for i from 1 to n_events
    startTime#[i] = startTime#[i]*timeScale
    dur#[i] = dur#[i]*timeScale
    ioi#[i] = ioi#[i]*timeScale
    totalEventDur = totalEventDur+dur#[i]
endfor

overlapLoad = totalEventDur/total_dur
densityGain = 1/sqrt(max(1,overlapLoad))
realizedDensity = n_events/total_dur

# ---------------------------------------------------------------------------
# TRANSITION STATISTICS
# ---------------------------------------------------------------------------
empiricalTransition## = zero##(4,4)

for s from 1 to 4
    rowTotal = 0
    for j from 1 to 4
        rowTotal = rowTotal+transitionCount##[s,j]
    endfor

    if rowTotal > 0
        for j from 1 to 4
            empiricalTransition##[s,j] =
                ... transitionCount##[s,j]/rowTotal
        endfor
    endif
endfor

toneCount = 0
noiseCount = 0
metalCount = 0
minActualFreq = 1e12
maxActualFreq = 0

for i from 1 to n_events
    if type#[i] = 1
        toneCount = toneCount+1
    elsif type#[i] = 2
        noiseCount = noiseCount+1
    else
        metalCount = metalCount+1
    endif

    minActualFreq = min(minActualFreq,freq#[i])
    maxActualFreq = max(maxActualFreq,freq#[i])
endfor

appendInfoLine: "Realized density: ",
    ... fixed$(realizedDensity,2), " events/s"
appendInfoLine: "Overlap load (sum durations / duration): ",
    ... fixed$(overlapLoad,3)
appendInfoLine: "Density compensation gain: ", fixed$(densityGain,3)
appendInfoLine: "Time normalization scale: ", fixed$(timeScale,4)
appendInfoLine: "Transition decisions: ", transitionDecisionCount
appendInfoLine: "Material counts - tone/noise/metallic: ",
    ... toneCount, " / ", noiseCount, " / ", metalCount
appendInfoLine: ""

# ---------------------------------------------------------------------------
# AUDIO MASTER
# ---------------------------------------------------------------------------
if spatial_mode = 1
    channelCount = 1
else
    channelCount = 2
endif

master = Create Sound from formula:
    ... "Kotonski_state_field_" + uid$,
    ... channelCount,0,total_dur,sr,"0"

renderStart = stopwatch

# ---------------------------------------------------------------------------
# AUDIO RENDER
# ---------------------------------------------------------------------------
for i from 1 to n_events

    t0 = startTime#[i]
    td = dur#[i]
    t1 = min(total_dur,t0+td)

    if t1 > t0
        age$ = "(x-" + fixed$(t0,9) + ")"
        dur$ = fixed$(td,9)

        thisAttack = min(attack_t,0.45*td)
        thisRelease = min(release_t,0.45*td)

        attack$ = fixed$(max(1/sr,thisAttack),9)
        release$ = fixed$(max(1/sr,thisRelease),9)
        releaseStart$ = fixed$(max(0,td-thisRelease),9)

        env$ = "(if " + age$ + "<" + attack$
            ... + " then 0.5-0.5*cos(pi*" + age$ + "/" + attack$
            ... + ") else if " + age$ + ">" + releaseStart$
            ... + " then 0.5+0.5*cos(pi*(" + age$ + "-"
            ... + releaseStart$ + ")/" + release$
            ... + ") else 1 fi fi)"

        eventAmp = global_amp*densityGain*amp#[i]
        pan = pan#[i]

        if channelCount = 1
            leftGain = 1
            rightGain = 1
        else
            leftGain = sqrt(1-pan)
            rightGain = sqrt(pan)
        endif

        # ------------------------------------------------------
        # TONE
        # ------------------------------------------------------
        if type#[i] = 1
            phase = 2*pi*randomUniform(0,1)
            wave$ = "sin(2*pi*" + fixed$(freq#[i],6)
                ... + "*" + age$ + "+" + fixed$(phase,9) + ")"

            selectObject: master

            if channelCount = 1
                Formula (part): t0,t1,1,1,
                    ... "self+" + fixed$(eventAmp,9)
                    ... + "*" + wave$ + "*" + env$
            else
                Formula (part): t0,t1,1,2,
                    ... "self+if row=1 then "
                    ... + fixed$(eventAmp*leftGain,9)
                    ... + "*" + wave$ + "*" + env$
                    ... + " else "
                    ... + fixed$(eventAmp*rightGain,9)
                    ... + "*" + wave$ + "*" + env$ + " fi"
            endif

        # ------------------------------------------------------
        # NOISE BAND
        # ------------------------------------------------------
        elsif type#[i] = 2
            noiseLocal = Create Sound from formula:
                ... "noise_fragment_" + uid$ + "_" + string$(i),
                ... 1,0,td,sr,"randomGauss(0,1)"

            center = freq#[i]
            bw = bandwidth#[i]
            lowCut = max(20,center-bw/2)
            highCut = min(safeTop,center+bw/2)

            if highCut <= lowCut+20
                highCut = min(safeTop,lowCut+50)
            endif

            selectObject: noiseLocal
            smoothHz = min(200,max(10,0.15*(highCut-lowCut)))
            Filter (pass Hann band): lowCut,highCut,smoothHz
            noiseFiltered = selected("Sound")
            removeObject: noiseLocal

            selectObject: noiseFiltered
            nrms = Get root-mean-square: 0,0
            if nrms > 1e-12
                Formula: "self/" + fixed$(nrms,12)
            endif

            selectObject: master
            source$ = "object(" + string$(noiseFiltered)
                ... + "," + age$ + ",1)"

            if channelCount = 1
                Formula (part): t0,t1,1,1,
                    ... "self+" + fixed$(0.50*eventAmp,9)
                    ... + "*" + source$ + "*" + env$
            else
                Formula (part): t0,t1,1,2,
                    ... "self+if row=1 then "
                    ... + fixed$(0.50*eventAmp*leftGain,9)
                    ... + "*" + source$ + "*" + env$
                    ... + " else "
                    ... + fixed$(0.50*eventAmp*rightGain,9)
                    ... + "*" + source$ + "*" + env$ + " fi"
            endif

            removeObject: noiseFiltered

        # ------------------------------------------------------
        # METALLIC TRANSIENT
        # ------------------------------------------------------
        else
            phase = 2*pi*randomUniform(0,1)
            f1 = freq#[i]
            f2 = min(safeTop,1.47*f1)
            f3 = min(safeTop,2.13*f1)

            wave$ = "(sin(2*pi*" + fixed$(f1,6)
                ... + "*" + age$ + "+" + fixed$(phase,9) + ")"
                ... + "+0.45*sin(2*pi*" + fixed$(f2,6)
                ... + "*" + age$ + "+" + fixed$(1.3*phase,9) + ")"
                ... + "+0.28*sin(2*pi*" + fixed$(f3,6)
                ... + "*" + age$ + "+" + fixed$(1.7*phase,9) + "))"
                ... + "*exp(-4*" + age$ + "/" + dur$ + ")"

            selectObject: master

            if channelCount = 1
                Formula (part): t0,t1,1,1,
                    ... "self+" + fixed$(0.70*eventAmp,9)
                    ... + "*" + wave$ + "*" + env$
            else
                Formula (part): t0,t1,1,2,
                    ... "self+if row=1 then "
                    ... + fixed$(0.70*eventAmp*leftGain,9)
                    ... + "*" + wave$ + "*" + env$
                    ... + " else "
                    ... + fixed$(0.70*eventAmp*rightGain,9)
                    ... + "*" + wave$ + "*" + env$ + " fi"
            endif
        endif
    endif
endfor

# ---------------------------------------------------------------------------
# FINAL OUTPUT LEVEL
# ---------------------------------------------------------------------------
selectObject: master

preProtectPeak = Get absolute extremum: 0,0,"None"
preProtectRMS = Get root-mean-square: 0,0
protectionApplied = 0

if peak_protection and preProtectPeak > 0.92
    Scale peak: 0.92
    protectionApplied = 1
endif

safePreset$ = replace$(preset_name$," ","_",0)
Rename: "Kotonski_StateEvent_" + safePreset$
master = selected("Sound")

finalPeak = Get absolute extremum: 0,0,"None"
finalRMS = Get root-mean-square: 0,0
finalDuration = Get total duration
renderTime = stopwatch-renderStart

if seedWasFixed
    random_initializeSafelyAndUnpredictably ()
endif

appendInfoLine: "=== AUDIO RENDER COMPLETE ==="
appendInfoLine: "Render time: ", fixed$(renderTime,2), " s"
appendInfoLine: "Output duration: ", fixed$(finalDuration,4), " s"
appendInfoLine: "Actual center-frequency range: ",
    ... fixed$(minActualFreq,1), " - ", fixed$(maxActualFreq,1), " Hz"
appendInfoLine: "Pre-protection peak/RMS: ",
    ... fixed$(preProtectPeak,4), " / ", fixed$(preProtectRMS,4)
appendInfoLine: "Final peak/RMS: ",
    ... fixed$(finalPeak,4), " / ", fixed$(finalRMS,4)
appendInfoLine: "Peak protection applied: ", protectionApplied
appendInfoLine: ""

# ---------------------------------------------------------------------------
# VISUALIZATION
# ---------------------------------------------------------------------------
if draw_visualization
    @drawLegacyScore
endif

# ---------------------------------------------------------------------------
# PLAY
# ---------------------------------------------------------------------------
selectObject: master
endproc

# ---- v1.6.1 helper procedures (unchanged) ----
procedure chooseMaterial: .preference
    if .preference = 1
        .result = 1
    elsif .preference = 2
        .result = 2
    elsif .preference = 3
        .result = 3
    else
        .r = randomUniform(0,1)
        if .r < 0.44
            .result = 1
        elsif .r < 0.78
            .result = 2
        else
            .result = 3
        endif
    endif
endproc

procedure chooseNextState: .logic,.current,.direction

    .next = .current
    .newDirection = .direction

    if .logic = 1
        .next = .current+1
        if .next > 4
            .next = 1
        endif

    elsif .logic = 2
        .next = .current+.direction

        if .next >= 4
            .next = 4
            .newDirection = -1
        elsif .next <= 1
            .next = 1
            .newDirection = 1
        endif

    elsif .logic = 3
        .r = randomUniform(0,1)

        if .r < 0.30
            .next = .current

        elsif .r < 0.65
            .next = .current-1
            if .next < 1
                .next = 2
            endif

        else
            .next = .current+1
            if .next > 4
                .next = 3
            endif
        endif

    else
        # Directed graph:
        # state 1 -> 1/2/3/4 = .20/.50/.20/.10
        # state 2 ->             .20/.20/.45/.15
        # state 3 ->             .15/.25/.20/.40
        # state 4 ->             .45/.15/.20/.20
        .r = randomUniform(0,1)

        if .current = 1
            if .r < 0.20
                .next = 1
            elsif .r < 0.70
                .next = 2
            elsif .r < 0.90
                .next = 3
            else
                .next = 4
            endif

        elsif .current = 2
            if .r < 0.20
                .next = 1
            elsif .r < 0.40
                .next = 2
            elsif .r < 0.85
                .next = 3
            else
                .next = 4
            endif

        elsif .current = 3
            if .r < 0.15
                .next = 1
            elsif .r < 0.40
                .next = 2
            elsif .r < 0.60
                .next = 3
            else
                .next = 4
            endif

        else
            if .r < 0.45
                .next = 1
            elsif .r < 0.60
                .next = 2
            elsif .r < 0.80
                .next = 3
            else
                .next = 4
            endif
        endif
    endif
endproc

# ---- v1.6.1 realization score (unchanged) ----
procedure drawLegacyScore

    .lo = 1.18
    .hi = 7.70
    .ink$ = "{0.13,0.13,0.15}"
    .paper$ = "{0.995,0.993,0.987}"
    .grid$ = "{0.86,0.86,0.88}"
    .faint$ = "{0.45,0.45,0.50}"
    .s1$ = "{0.18,0.55,0.75}"
    .s2$ = "{0.28,0.62,0.36}"
    .s3$ = "{0.84,0.62,0.18}"
    .s4$ = "{0.78,0.34,0.20}"

    .logLo = ln(max(20, 0.85 * effective_min_Hz))
    .logHi = ln(min(safeTop, 1.15 * effective_max_Hz))
    if .logHi <= .logLo
        .logHi = .logLo + 1
    endif

    if total_dur <= 12
        .tTick = 2
    elsif total_dur <= 45
        .tTick = 5
    elsif total_dur <= 120
        .tTick = 20
    else
        .tTick = 60
    endif

    # Marks are given real extent so they survive at screen resolution, not
    # only in a 300-dpi export.
    .mw = max(total_dur / 420, total_dur / 420)

    if serial_grid_mode
        .src$ = "serial grid as generated"
    else
        .src$ = "realized values binned to the same levels; this preset uses no grid"
    endif

    .dMinR = 1e30
    .dMaxR = -1e30
    .aMinR = 1e30
    .aMaxR = -1e30
    .fMinR = 1e30
    .fMaxR = -1e30
    for .i to n_events
        .dMinR = min(.dMinR, dur#[.i])
        .dMaxR = max(.dMaxR, dur#[.i])
        .aMinR = min(.aMinR, amp#[.i])
        .aMaxR = max(.aMaxR, amp#[.i])
        .fMinR = min(.fMinR, freq#[.i])
        .fMaxR = max(.fMaxR, freq#[.i])
    endfor
    if .dMaxR <= .dMinR
        .dMaxR = .dMinR + 1e-6
    endif
    if .aMaxR <= .aMinR
        .aMaxR = .aMinR + 1e-6
    endif
    if .fMaxR <= .fMinR
        .fMaxR = .fMinR + 1e-6
    endif

    tblP# = zero#(n_events)
    tblD# = zero#(n_events)
    tblA# = zero#(n_events)
    for .i to n_events
        if serial_grid_mode
            tblP#[.i] = pitchIdx#[.i]
            tblD#[.i] = durIdx#[.i]
            tblA#[.i] = ampIdx#[.i]
        else
            tblP#[.i] = 1 + floor(10.999 * (ln(freq#[.i]) - ln(.fMinR))
                ... / (ln(.fMaxR) - ln(.fMinR)))
            tblD#[.i] = 1 + floor(10.999 * (dur#[.i] - .dMinR) / (.dMaxR - .dMinR))
            tblA#[.i] = 1 + floor(10.999 * (amp#[.i] - .aMinR) / (.aMaxR - .aMinR))
        endif
        tblP#[.i] = max(1, min(11, tblP#[.i]))
        tblD#[.i] = max(1, min(11, tblD#[.i]))
        tblA#[.i] = max(1, min(11, tblA#[.i]))
    endfor

    Erase all
    Solid line
    Line width: 1

    # ============================ HEAD ============================
    Select inner viewport: 0.60, 7.70, 0.08, 0.36
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##PARTYTURA REALIZACYJNA##"

    Select inner viewport: 0.60, 7.70, 0.38, 0.54
    Axes: 0, 1, 0, 1
    Font size: 7
    Colour: "{0.30,0.30,0.42}"
    Text: 0.5, "centre", 0.5, "half", preset_name$

    # Realization data, as a score's head-block rather than a QC panel.
    Select inner viewport: 0.60, 7.70, 0.58, 0.74
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: .faint$
    Text: 0.5, "centre", 0.5, "half",
        ... string$(n_events) + " zdarzeń / events   ·   "
        ... + fixed$(total_dur, 1) + " s   ·   "
        ... + fixed$(realizedDensity, 2) + " /s   ·   "
        ... + "ton/szum/metal " + string$(toneCount) + "/" + string$(noiseCount)
        ... + "/" + string$(metalCount) + "   ·   "
        ... + transition_name$ + ", hold " + string$(state_hold_events)
        ... + "   ·   " + spatial_name$ + "   ·   " + seedLabel$

    # ============================ MONTAGE ============================
    Select inner viewport: 0.60, 7.70, 0.94, 1.10
    Axes: 0, 1, 0, 1
    Font size: 7
    Colour: "Black"
    Text: 0.0, "left", 0.5, "half", "##MONTAŻ##"

    Select inner viewport: 0.60, 7.70, 0.94, 1.10
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: .faint$
    Text: 1.0, "right", 0.5, "half",
        ... "bar height = bandwidth of a noise band; colour = state class"

    Select inner viewport: .lo, .hi, 1.16, 3.20
    Axes: 0, total_dur, .logLo, .logHi
    Paint rectangle: .paper$, 0, total_dur, .logLo, .logHi

    Select inner viewport: .lo, .hi, 1.16, 3.20
    Axes: 0, total_dur, .logLo, .logHi
    Colour: .grid$
    Line width: 1
    .tick# = {50, 100, 200, 500, 1000, 2000, 5000, 10000}
    for .k to 8
        .ff = .tick#[.k]
        if ln(.ff) >= .logLo and ln(.ff) <= .logHi
            Draw line: 0, ln(.ff), total_dur, ln(.ff)
        endif
    endfor

    Select inner viewport: .lo, .hi, 1.16, 3.20
    Axes: 0, total_dur, .logLo, .logHi
    for .i to n_events
        .st = state#[.i]
        if .st = 1
            .col$ = .s1$
        elsif .st = 2
            .col$ = .s2$
        elsif .st = 3
            .col$ = .s3$
        else
            .col$ = .s4$
        endif
        .t0 = startTime#[.i]
        .t1 = min(total_dur, .t0 + dur#[.i])
        if .t1 - .t0 < .mw
            .t1 = .t0 + .mw
        endif
        .f = freq#[.i]
        if .t0 < total_dur and ln(.f) > .logLo and ln(.f) < .logHi
            if type#[.i] = 2
                .flo = max(exp(.logLo), .f - bandwidth#[.i] / 2)
                .fhi = min(exp(.logHi), .f + bandwidth#[.i] / 2)
                if .fhi > .flo
                    Paint rectangle: .col$, .t0, .t1, ln(.flo), ln(.fhi)
                endif
            else
                .h = 0.010 * (.logHi - .logLo)
                Paint rectangle: .col$, .t0, .t1, ln(.f) - .h, ln(.f) + .h
            endif
        endif
    endfor

    Select inner viewport: .lo, .hi, 1.16, 3.20
    Axes: 0, total_dur, .logLo, .logHi
    Colour: "Black"
    Line width: 1
    Draw inner box
    Font size: 5
    for .k to 8
        .ff = .tick#[.k]
        if ln(.ff) >= .logLo and ln(.ff) <= .logHi
            if .ff >= 1000
                .lab$ = fixed$(.ff / 1000, 0) + "k"
            else
                .lab$ = fixed$(.ff, 0)
            endif
            One mark left: ln(.ff), "no", "yes", "no", .lab$
        endif
    endfor
    Font size: 6
    Text left: "yes", "Hz"

    # ==================== THE FOUR SCALE SYSTEMS ====================
    # Plotted against TIME, not event number, so a vertical cut through the
    # page reads as one event across every parameter.
    for .sys to 4
        if .sys = 1
            .y0 = 3.40
            .y1 = 3.90
            .nLev = 11
            .name$ = "WYSOKOŚĆ"
        elsif .sys = 2
            .y0 = 4.04
            .y1 = 4.54
            .nLev = 11
            .name$ = "DŁUGOŚĆ"
        elsif .sys = 3
            .y0 = 4.68
            .y1 = 5.18
            .nLev = 11
            .name$ = "DYNAMIKA"
        else
            .y0 = 5.32
            .y1 = 5.74
            .nLev = 6
            .name$ = "ARTYKUL."
        endif

        Select inner viewport: .lo, .hi, .y0, .y1
        Axes: 0, total_dur, 0.5, .nLev + 0.5
        Paint rectangle: .paper$, 0, total_dur, 0.5, .nLev + 1.9

        Select inner viewport: .lo, .hi, .y0, .y1
        Axes: 0, total_dur, 0.5, .nLev + 0.5
        Colour: .grid$
        Line width: 1
        for .r to .nLev
            Draw line: 0, .r, total_dur, .r
        endfor

        Select inner viewport: .lo, .hi, .y0, .y1
        Axes: 0, total_dur, 0.5, .nLev + 0.5
        for .i to n_events
            if .sys = 1
                .lev = tblP#[.i]
            elsif .sys = 2
                .lev = tblD#[.i]
            elsif .sys = 3
                .lev = tblA#[.i]
            else
                .lev = articulation#[.i]
            endif
            .t0 = startTime#[.i]
            if .lev >= 1 and .lev <= .nLev and .t0 < total_dur
                Paint rectangle: .ink$, .t0, min(total_dur, .t0 + .mw),
                    ... .lev - 0.34, .lev + 0.34
            endif
        endfor

        Select inner viewport: .lo, .hi, .y0, .y1
        Axes: 0, total_dur, 0.5, .nLev + 0.5
        Colour: "Black"
        Line width: 1
        Draw inner box
        Font size: 4
        One mark left: 1, "no", "yes", "no", "1"
        if .nLev = 11
            One mark left: 11, "no", "yes", "no", "11"
        else
            One mark left: 6, "no", "yes", "no", "6"
        endif
        Font size: 5
        Text left: "yes", .name$
    endfor

    # ==================== STATE RIBBON + TIME RULER ====================
    Select inner viewport: .lo, .hi, 5.88, 6.06
    Axes: 0, total_dur, 0, 1
    Paint rectangle: .paper$, 0, total_dur, 0, 1

    Select inner viewport: .lo, .hi, 5.88, 6.06
    Axes: 0, total_dur, 0, 1
    for .i to n_events
        .st = state#[.i]
        if .st = 1
            .col$ = .s1$
        elsif .st = 2
            .col$ = .s2$
        elsif .st = 3
            .col$ = .s3$
        else
            .col$ = .s4$
        endif
        .t0 = startTime#[.i]
        if .i < n_events
            .t1 = startTime#[.i + 1]
        else
            .t1 = total_dur
        endif
        if .t1 > .t0 and .t0 < total_dur
            Paint rectangle: .col$, .t0, min(total_dur, .t1), 0.12, 0.88
        endif
    endfor

    Select inner viewport: .lo, .hi, 5.88, 6.06
    Axes: 0, total_dur, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    Font size: 5
    Text left: "yes", "STAN"
    Marks bottom every: 1, .tTick, "yes", "yes", "no"
    Font size: 6
    Text bottom: "yes", "czas / time (s)"

    # ============================ KEY ============================
    Select inner viewport: 0.60, 7.70, 6.62, 6.78
    Axes: 0, 1, 0, 1
    Font size: 6
    Colour: "Black"
    Text: 0.0, "left", 0.5, "half", "##OBJAŚNIENIA / KEY##"

    Select inner viewport: 0.60, 7.70, 6.62, 6.78
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: .faint$
    Text: 1.0, "right", 0.5, "half",
        ... "WYSOKOŚĆ height · DŁUGOŚĆ length · DYNAMIKA dynamics · ARTYKUL. articulation   |   " + .src$

    Select inner viewport: 1.18, 4.60, 6.84, 7.14
    Axes: 0, 4, 0, 1
    for .st to 4
        if .st = 1
            .col$ = .s1$
            .lab$ = "punkty / points"
        elsif .st = 2
            .col$ = .s2$
            .lab$ = "pasma / bands"
        elsif .st = 3
            .col$ = .s3$
            .lab$ = "fragmenty / micro"
        else
            .col$ = .s4$
            .lab$ = "pole / dense"
        endif
        Paint rectangle: .col$, .st - 1 + 0.02, .st - 1 + 0.20, 0.30, 0.78
        Colour: .ink$
        Line width: 1
        Draw rectangle: .st - 1 + 0.02, .st - 1 + 0.20, 0.30, 0.78
        Font size: 5
        Colour: "Black"
        Text: .st - 1 + 0.25, "left", 0.54, "half", "S" + string$(.st)
        Font size: 4
        Colour: .faint$
        Text: .st - 1 + 0.25, "left", 0.16, "half", .lab$
    endfor

    if serial_grid_mode
        .concept$ = "analogia do Etiudy: syntetyczna siatka jedenastostopniowa — NIE rekonstrukcja procesu konkretnego"
        .conceptEn$ = "Etiuda analogy: a synthetic eleven-level grid, not a reconstruction of the concrete-source process"
    elsif microstructure_mode
        .concept$ = "analogia do Mikrostruktur: montaż nakładających się fragmentów syntetycznych"
        .conceptEn$ = "Mikrostruktury analogy: overlapping synthetic fragments, not the glass/wood/metal recordings"
    elsif aela_mode
        .concept$ = "analogia do Aeli: tony sinusoidalne na siatce 25 Hz"
        .conceptEn$ = "Aela analogy: sine tones on a preserved 25-Hz grid"
    else
        .concept$ = "pole zdarzeń sterowane automatem skończonym"
        .conceptEn$ = "engine-specific finite-state event field"
    endif

    Select inner viewport: 4.70, 7.70, 6.86, 7.02
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: "{0.30,0.30,0.35}"
    Text: 1.0, "right", 0.5, "half",
        ... "tusz = metoda udokumentowana   ·   kolor = automat tego programu"

    Select inner viewport: 4.70, 7.70, 7.04, 7.20
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: .faint$
    Text: 1.0, "right", 0.5, "half",
        ... "ink = the documented method   ·   colour = this engine's own controller"

    Select inner viewport: 0.60, 7.70, 7.34, 7.50
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: "{0.30,0.30,0.35}"
    Text: 0.0, "left", 0.5, "half", .concept$

    Select inner viewport: 0.60, 7.70, 7.52, 7.68
    Axes: 0, 1, 0, 1
    Font size: 5
    Colour: .faint$
    Text: 0.0, "left", 0.5, "half", .conceptEn$

    Colour: "Black"
    Line width: 1
    Font size: 10
    # v2.0: select the whole page so that Save/Copy export the full score
    Select outer viewport: 0, 8, 0, 7.8
endproc
