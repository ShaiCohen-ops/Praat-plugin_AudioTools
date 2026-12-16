# ============================================================
# Praat AudioTools Plugin
# Script:      Groove_Memory_Delay.praat
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email:       shai.cohen@biu.ac.il
# Version:     0.2.0 (2026)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Groove Memory Delay - the emergence of rhythm from acoustic memory.
#   The performer's sound is cut into acoustic EVENTS (onsets found by
#   spectral flux; boundaries found in the material: its decay, the next
#   onset, Min / Max_event_ms), each event is classified into a spectral
#   family - Low / Mid / High, the Bass / Snare / Hi-hat functions of
#   Percussive Audio Groove Creator, named neutrally - and kept in a
#   bounded memory.  A rhythmic engine built on the six Groove Creator
#   patterns plays the remembered events back in time.  The performer does
#   not have to play in time: free gestures become a groove, and the groove
#   answers the performer.
#   v0.2 Musical_preset - the time scale of the material, from rhythmic
#   abstraction to source recognition:
#     Percussive  short events, transient segmentation (= v0.1.0 exactly)
#     Syllabic    speech / pizzicato: syllable-like units (energy dips)
#     Gestural    gestures with several attacks, ended by a sustained pause
#     Phrasal     1-4 s phrases ended by pauses, played whole (Natural)
#     Hybrid      short events + gestures + phrases from the same input,
#                 each scale with its own memory and its own positions
#     Custom      every parameter in Advanced Settings
#   Capture (what memory keeps) and playback (what one position plays:
#   Fixed / Natural / Proportional / Variable) are separate; Overlap_mode
#   skips a position rather than cut a sounding event; Context_preservation
#   makes successive positions follow the source order.
#   Events are never pitch-shifted, time-stretched or filtered: only cut to
#   a played length, enveloped (Groove Creator's attack / release / shape)
#   and scaled.  The attack of an event lands on its rhythmic step; its
#   pre-onset audio (Pre_onset_ms) sounds just before.
#
#   Memory_mode    Immediate (the newest events), Accumulation (a diverse
#                  collection), Forgetting (older events fade from the
#                  choice, then leave), Freeze (nothing new enters)
#   Rhythmic_mode  Metric (one shared cycle), Polymetric (one cycle length
#                  per family on a common pulse, e.g. 16 / 12 / 10),
#                  Evolving (the pattern mutates gradually, anchored)
#   Timbral_evolution_percent   how often a rhythmic position takes a new
#                  event from memory (0 = always the same event)
#   Rhythmic_evolution_percent  how fast the rhythmic organisation changes
#                  (0 = a fixed ostinato) - independent of the timbre
#   Persistence_percent  what happens when the performer stops: 0 = the
#                  groove fades within ~2 s, higher = holds longer before
#                  a smooth decay (thinning + level), 100 = until STOP
#
# Sources:
#   Live - microphone        persistent engine (groove_memory_delay.py
#                            serve); Demo window: three-row grid, memory,
#                            events, levels; FREEZE / CLEAR / STOP
#   Selected Sound (offline) the same engine fed from the Sound as if it
#                            were a microphone (causal: nothing is analysed
#                            in advance) -> stereo result, figure, report
#   List audio devices / Check audio
#   Without Praat, from CMD: python groove_memory_delay.py run --tempo 100
#
# Pipeline:
#   Praat -> args file -> Python (launch | render) -> status.txt / WAV +
#   events.tsv, hits.tsv, memory.tsv, occupancy.tsv, summary.txt -> Praat.
#   Same session / heartbeat / cleanup protocol as Bolero Delay Machine.
#
# Leakage protection (live, Feedback_protection = Adaptive):
#   every detected onset is judged against the EchoGate model of what the
#   loudspeakers leak into the microphone (fitted on the actual output):
#   an onset whose energy the playback explains is not stored; a gesture
#   played over the groove is.  NOT echo cancellation (nothing is
#   filtered).  Calibration_sound is ON by default here: a groove is
#   periodic, so without it the loudspeaker delay is confirmed only after
#   a few seconds of playback.  Use Off with headphones.
#
# Changelog v0.2.0 (musical presets, multiscale capture, source identity):
#   NEW Musical_preset (main dialog): Percussive / Syllabic / Gestural /
#     Phrasal / Hybrid / Custom.  The main dialog shows Tempo, pattern,
#     density, memory and persistence as "preset" (= the preset's value) or a
#     number you type (an override, never silently replaced); Advanced (4
#     pages) shows every preset value, Standards restores them; the active
#     preset is labelled "(modified: ...)" when anything differs.
#   NEW segmentation modes (engine): transient (v0.1), syllabic (internal
#     onsets kept unless the level dipped between them), gesture (several
#     attacks per event, ended by Silence_gap_ms of reduced activity),
#     phrase (pauses only), hybrid (all three, separate memories).
#   FIX capture and playback separated: v0.1 limited what was CAPTURED to
#     Played_event_ms + Pre_onset_ms (160 ms by default).  Now Max_event_ms
#     is what memory keeps; Playback_duration_mode decides what is played.
#     Percussive keeps the v0.1 coupling (Couple_capture_to_playback) and is
#     sample-identical to v0.1.0.
#   NEW Family_routing (Advanced 1/4): the Groove Creator patterns give some
#     families no position at slow subdivisions (Sparse Minimal in quarter
#     notes: Mid and High never play).  Balanced (all presets except
#     Percussive) lends half of the other families' positions to a family
#     that has stored events but no position; the rhythm is unchanged.
#   NEW Overlap_mode (Free / Limited polyphony / Per-family / Monophonic),
#     Context_preservation_percent, Memory_budget_MB, reduced levelling in
#     the longer presets (its boost limited to 24 dB x Event_levelling).
#   Live: long events judged whole by the leakage guard (rejected when the
#     playback explains most of their energy; a trailing playback-only
#     stretch is cut off).  Demo: preset / segmentation / playback line,
#     event lengths drawn on the grid, memory by time scale, voices sounding.
#   Offline: the figure draws every hit with its played length; the Info
#     window reports captured / played durations, polyphony, families, scales.
#
# Changelog v0.1.0:
#   First version.  Engine checks: python groove_memory_delay.py self-test
#
# Installation:
#   plugin_AudioTools/Vector Chain/Groove_Memory_Delay.praat
#   plugin_AudioTools/py/groove_memory_delay.py
#   pip install numpy scipy soundfile sounddevice
#
# Requires: Praat 6.4.34+ for Live (clock, sleep, Demo input);
#   Selected Sound runs on Praat 6.3+.
# Citation: Cohen, S. (2026). Praat AudioTools. Springer.
# ============================================================

form: "Groove Memory Delay 0.2.0"
    optionmenu: "Source", 1
        option: "Live - microphone"
        option: "Selected Sound (offline render)"
        option: "List audio devices"
        option: "Check audio (tone, 3 s input level, playback)"
    optionmenu: "Musical_preset", 1
        option: "Percussive Groove (short events - the v0.1 behaviour)"
        option: "Syllabic Groove (speech, pizzicato, short gestures)"
        option: "Gestural Groove (gestures, figures, words)"
        option: "Phrasal Groove (phrases of 1-4 s)"
        option: "Hybrid Groove (short events + gestures + phrases)"
        option: "Custom (every parameter in Advanced Settings)"
    comment: "preset = the preset's value; type a number to override it"
    word: "Tempo_BPM", "preset"
    optionmenu: "Rhythmic_pattern", 1
        option: "Preset pattern"
        option: "Standard 4/4"
        option: "Syncopated Funk"
        option: "Breakbeat"
        option: "Half-time Feel"
        option: "Double-time Feel"
        option: "Sparse Minimal"
    word: "Density_percent", "preset"
    optionmenu: "Memory_mode", 1
        option: "Preset memory mode"
        option: "Immediate"
        option: "Accumulation"
        option: "Forgetting"
        option: "Freeze"
    word: "Persistence_percent", "preset"
    sentence: "Input_device", "default"
    sentence: "Output_device", "default"
    boolean: "Play_result", 1
    boolean: "Draw_visualization", 1
    boolean: "Advanced_settings", 0
endform

# ---- EDIT IF YOUR PYTHON IS NON-STANDARD (empty = auto-detect only) ----
pyCandidate1$ = "C:/Users/user/praat_ddsp_env/Scripts/python.exe"
# ------------------------------------------------------------------------
version$ = "0.2.0"

# ---- words passed to the engine (checked by groove_memory_delay.py self-test) ----
patternName$[1] = "Standard 4/4"
patternName$[2] = "Syncopated Funk"
patternName$[3] = "Breakbeat"
patternName$[4] = "Half-time Feel"
patternName$[5] = "Double-time Feel"
patternName$[6] = "Sparse Minimal"
rhythmWord$[1] = "metric"
rhythmWord$[2] = "polymetric"
rhythmWord$[3] = "evolving"
rhythmName$[1] = "Metric"
rhythmName$[2] = "Polymetric"
rhythmName$[3] = "Evolving"
memWord$[1] = "immediate"
memWord$[2] = "accumulation"
memWord$[3] = "forgetting"
memWord$[4] = "freeze"
memName$[1] = "Immediate"
memName$[2] = "Accumulation"
memName$[3] = "Forgetting"
memName$[4] = "Freeze"
classWord$[1] = "fixed"
classWord$[2] = "adaptive"
outWord$[1] = "natural"
outWord$[2] = "match"
outWord$[3] = "fixed"
outName$[1] = "Natural Completion"
outName$[2] = "Match Source"
outName$[3] = "Fixed Duration"
saveWord$[1] = "off"
saveWord$[2] = "mix"
saveWord$[3] = "input"
saveWord$[4] = "layers"
saveWord$[5] = "all"
saveName$[1] = "Off"
saveName$[2] = "Generated stereo mix"
saveName$[3] = "Original microphone input"
saveName$[4] = "Low / Mid / High layers"
saveName$[5] = "All recordings"
segWord$[1] = "transient"
segWord$[2] = "syllabic"
segWord$[3] = "gesture"
segWord$[4] = "phrase"
segWord$[5] = "hybrid"
playWord$[1] = "fixed"
playWord$[2] = "natural"
playWord$[3] = "proportional"
playWord$[4] = "variable"
overlapWord$[1] = "free"
overlapWord$[2] = "limited"
overlapWord$[3] = "family"
overlapWord$[4] = "mono"
routingWord$[1] = "strict"
routingWord$[2] = "balanced"
presetWord$[1] = "percussive"
presetWord$[2] = "syllabic"
presetWord$[3] = "gestural"
presetWord$[4] = "phrasal"
presetWord$[5] = "hybrid"
presetWord$[6] = "custom"
presetTitle$[1] = "Percussive Groove"
presetTitle$[2] = "Syllabic Groove"
presetTitle$[3] = "Gestural Groove"
presetTitle$[4] = "Phrasal Groove"
presetTitle$[5] = "Hybrid Groove"
presetTitle$[6] = "Custom"
subSteps[1] = 1
subSteps[2] = 2
subSteps[3] = 3
subSteps[4] = 4
subSteps[5] = 6
barsOf[1] = 1
barsOf[2] = 2
barsOf[3] = 4
famName$[1] = "Low"
famName$[2] = "Mid"
famName$[3] = "High"
scaleName$[1] = "micro"
scaleName$[2] = "syllabic"
scaleName$[3] = "gestural"
scaleName$[4] = "phrasal"
# family colours: the Groove Creator palette (Low = Bass red, Mid = Snare
# blue, High = Hi-hat green)
famR[1] = 0.78
famG[1] = 0.28
famB[1] = 0.22
famR[2] = 0.25
famG[2] = 0.45
famB[2] = 0.75
famR[3] = 0.35
famG[3] = 0.60
famB[3] = 0.40

# ============================================================
# v0.2 MUSICAL PRESETS - prXxx[k], k = 1 Percussive, 2 Syllabic, 3 Gestural,
# 4 Phrasal, 5 Hybrid (Custom = 6 starts from Percussive).  Menu values are
# indices (subdiv -> subSteps, seg -> segWord$, play_mode -> playWord$,
# overlap -> overlapWord$, classify -> classWord$, memory_mode -> memWord$).
# groove_memory_delay.py self-test reads this table and compares it with the
# engine's PRESETS (every value).  Starting points for listening, not
# validated optima.
# ============================================================
prtempo[1] = 120
prtempo[2] = 90
prtempo[3] = 70
prtempo[4] = 60
prtempo[5] = 90
prdensity[1] = 60
prdensity[2] = 45
prdensity[3] = 35
prdensity[4] = 25
prdensity[5] = 50
prsubdiv[1] = 4
prsubdiv[2] = 2
prsubdiv[3] = 2
prsubdiv[4] = 1
prsubdiv[5] = 4
prpattern[1] = 1
prpattern[2] = 1
prpattern[3] = 4
prpattern[4] = 6
prpattern[5] = 2
prmemory_mode[1] = 2
prmemory_mode[2] = 2
prmemory_mode[3] = 2
prmemory_mode[4] = 2
prmemory_mode[5] = 2
prpersistence[1] = 60
prpersistence[2] = 60
prpersistence[3] = 70
prpersistence[4] = 80
prpersistence[5] = 70
prseg[1] = 1
prseg[2] = 2
prseg[3] = 3
prseg[4] = 4
prseg[5] = 5
prgap_ms[1] = 0
prgap_ms[2] = 60
prgap_ms[3] = 150
prgap_ms[4] = 450
prgap_ms[5] = 150
prmin_event_ms[1] = 30
prmin_event_ms[2] = 150
prmin_event_ms[3] = 300
prmin_event_ms[4] = 800
prmin_event_ms[5] = 30
prmax_event_ms[1] = 300
prmax_event_ms[2] = 800
prmax_event_ms[3] = 1500
prmax_event_ms[4] = 4000
prmax_event_ms[5] = 4000
prmin_ioi_ms[1] = 60
prmin_ioi_ms[2] = 220
prmin_ioi_ms[3] = 350
prmin_ioi_ms[4] = 500
prmin_ioi_ms[5] = 80
prflux_db[1] = 3
prflux_db[2] = 5
prflux_db[3] = 5
prflux_db[4] = 6
prflux_db[5] = 4
prpre_ms[1] = 10
prpre_ms[2] = 20
prpre_ms[3] = 25
prpre_ms[4] = 40
prpre_ms[5] = 15
prlegacy_capture[1] = 1
prlegacy_capture[2] = 0
prlegacy_capture[3] = 0
prlegacy_capture[4] = 0
prlegacy_capture[5] = 0
prclassify[1] = 1
prclassify[2] = 2
prclassify[3] = 2
prclassify[4] = 2
prclassify[5] = 2
prplay_mode[1] = 1
prplay_mode[2] = 1
prplay_mode[3] = 1
prplay_mode[4] = 2
prplay_mode[5] = 2
prevent_ms[1] = 150
prevent_ms[2] = 650
prevent_ms[3] = 1200
prevent_ms[4] = 4000
prevent_ms[5] = 1500
prattack_ms[1] = 2
prattack_ms[2] = 2
prattack_ms[3] = 3
prattack_ms[4] = 5
prattack_ms[5] = 2
prrelease_ms[1] = 50
prrelease_ms[2] = 20
prrelease_ms[3] = 40
prrelease_ms[4] = 60
prrelease_ms[5] = 40
prlevelling[1] = 80
prlevelling[2] = 30
prlevelling[3] = 20
prlevelling[4] = 10
prlevelling[5] = 50
prtimbral[1] = 50
prtimbral[2] = 30
prtimbral[3] = 25
prtimbral[4] = 20
prtimbral[5] = 40
prrhythmic[1] = 20
prrhythmic[2] = 0
prrhythmic[3] = 10
prrhythmic[4] = 0
prrhythmic[5] = 15
prcontext[1] = 0
prcontext[2] = 40
prcontext[3] = 50
prcontext[4] = 70
prcontext[5] = 30
prstereo[1] = 1
prstereo[2] = 0
prstereo[3] = 0
prstereo[4] = 0
prstereo[5] = 1
proverlap[1] = 1
proverlap[2] = 2
proverlap[3] = 2
proverlap[4] = 2
proverlap[5] = 1
prmax_voices[1] = 48
prmax_voices[2] = 4
prmax_voices[3] = 3
prmax_voices[4] = 2
prmax_voices[5] = 24
prrouting[1] = 1
prrouting[2] = 2
prrouting[3] = 2
prrouting[4] = 2
prrouting[5] = 2
prwet_db[1] = 0
prwet_db[2] = -3
prwet_db[3] = -3
prwet_db[4] = -3
prwet_db[5] = -2

kP = if musical_preset = 6 then 1 else musical_preset fi

# ---- the preset's values, page by page (also the Standards of each page) ----
procedure presetRhythm
    rhythmic_mode = 1
    pattern_length = 2
    subdivision = prsubdiv[kP]
    polymetric_cycles$ = "16, 12, 10"
    swing_percent = 0
    humanize_ms = 0
    accent_strength_percent = 40
    timbral_evolution_percent = prtimbral[kP]
    rhythmic_evolution_percent = prrhythmic[kP]
    context_preservation_percent = prcontext[kP]
    family_routing = prrouting[kP]
    stereo_groove = prstereo[kP]
    stereo_spread_percent = 70
    low_dB = 0
    mid_dB = 0
    high_dB = 0
endproc
procedure presetEvents
    segmentation = prseg[kP]
    silence_gap_ms = prgap_ms[kP]
    onset_threshold_dB = -30
    flux_threshold_dB = prflux_db[kP]
    min_inter_onset_ms = prmin_ioi_ms[kP]
    min_event_ms = prmin_event_ms[kP]
    max_event_ms = prmax_event_ms[kP]
    pre_onset_ms = prpre_ms[kP]
    couple_capture_to_playback = prlegacy_capture[kP]
    classification = prclassify[kP]
    low_mid_split_Hz = 250
    mid_high_split_Hz = 4000
endproc
procedure presetPlay
    playback_duration_mode = prplay_mode[kP]
    played_event_ms = prevent_ms[kP]
    played_percent = 100
    played_min_ms = 100
    played_max_ms = 600
    attack_ms = prattack_ms[kP]
    release_ms = prrelease_ms[kP]
    shape_intensity = 1.2
    event_levelling_percent = prlevelling[kP]
    overlap_mode = proverlap[kP]
    max_voices = prmax_voices[kP]
    memory_capacity = 16
    memory_budget_MB = 128
    forgetting_half_life_s = 20
    wet_level_dB = prwet_db[kP]
    dry_level_dB = -100
endproc
procedure standardsSession
    feedback_protection = 2
    calibration_sound = 1
    sample_rate = 44100
    session_minutes = 60
    offline_duration = 1
    output_duration_s = 60
    persistence_tail_s = 0
    save_performance = 1
    save_folder$ = ""
    save_event_log = 0
    random_seed = 0
endproc
@presetRhythm
@presetEvents
@presetPlay
@standardsSession

# ---- the main dialog: "preset" or an explicit override ----
procedure mainValue: .field$, .text$, .preset
    .v = .preset
    .t$ = replace_regex$ (.text$, "^ +| +$", "", 0)
    if .t$ <> "" and .t$ <> "preset" and .t$ <> "Preset" and .t$ <> "p"
        .v = number (.t$)
        if .v = undefined
            exitScript: .field$ + ": type a number or preset (now: " + .text$ + ")."
        endif
    endif
endproc
@mainValue: "Tempo_BPM", tempo_BPM$, prtempo[kP]
tempo_BPM = mainValue.v
@mainValue: "Density_percent", density_percent$, prdensity[kP]
density_percent = mainValue.v
@mainValue: "Persistence_percent", persistence_percent$, prpersistence[kP]
persistence_percent = mainValue.v
beat_pattern = if rhythmic_pattern = 1 then prpattern[kP] else rhythmic_pattern - 1 fi
memSel = memory_mode
memory_mode = if memSel = 1 then prmemory_mode[kP] else memSel - 1 fi

if praatVersion >= 7000
    trustGranted = askForTrust ()
    if not trustGranted
        exitScript: "Groove Memory Delay needs FULL TRUST (temporary audio files, Python)."
    endif
endif

isLive = source = 1
isSel = source = 2
isDev = source = 3
isChk = source = 4
if musical_preset = 6
    advanced_settings = 1
endif
pTitle$ = presetTitle$[musical_preset]

if advanced_settings and (isLive or isSel)
    c1 = 2
    while c1 = 2
        beginPause: "Groove Memory Delay " + version$ + " - " + pTitle$ + " - advanced (1/4): rhythm"
            comment: "The preset's values are loaded; what you change here is used for this run."
            optionmenu: "Rhythmic_mode", rhythmic_mode
                option: "Metric groove"
                option: "Polymetric groove"
                option: "Evolving groove"
            optionmenu: "Pattern_length", pattern_length
                option: "1 bar"
                option: "2 bars"
                option: "4 bars"
            optionmenu: "Subdivision", subdivision
                option: "Quarter notes (1 per beat)"
                option: "8th notes (2 per beat)"
                option: "8th-note triplets (3 per beat)"
                option: "16th notes (4 per beat)"
                option: "16th-note sextuplets (6 per beat)"
            sentence: "Polymetric_cycles", polymetric_cycles$
            real: "Swing_percent", string$ (swing_percent)
            real: "Humanize_ms", string$ (humanize_ms)
            real: "Accent_strength_percent", string$ (accent_strength_percent)
            comment: "Evolution and source identity"
            real: "Timbral_evolution_percent", string$ (timbral_evolution_percent)
            real: "Rhythmic_evolution_percent", string$ (rhythmic_evolution_percent)
            real: "Context_preservation_percent", string$ (context_preservation_percent)
            comment: "(0 = any event; 100 = successive positions follow the source order)"
            optionmenu: "Family_routing", family_routing
                option: "Strict (an event sounds only on its own family's positions)"
                option: "Balanced (a family without positions borrows half of the others')"
            boolean: "Stereo_groove", stereo_groove
            real: "Stereo_spread_percent", string$ (stereo_spread_percent)
            real: "Low_dB", string$ (low_dB)
            real: "Mid_dB", string$ (mid_dB)
            real: "High_dB", string$ (high_dB)
        c1 = endPause: "Cancel", "Standards", "Continue", 3, 1
        if c1 = 1
            exitScript: "Cancelled."
        elsif c1 = 2
            @presetRhythm
        endif
    endwhile
    c2 = 2
    while c2 = 2
        beginPause: "Groove Memory Delay " + version$ + " - " + pTitle$ + " - advanced (2/4): capture"
            comment: "Segmentation: where an event begins and ends (what memory keeps)"
            optionmenu: "Segmentation", segmentation
                option: "Transient (each onset ends the previous event)"
                option: "Syllabic (onsets kept unless the level dipped between them)"
                option: "Gesture (several attacks; ended by a pause)"
                option: "Phrase (pauses only)"
                option: "Hybrid (short events + gestures + phrases)"
            real: "Silence_gap_ms", string$ (silence_gap_ms)
            comment: "(the pause that ends a syllable / gesture / phrase; Hybrid: phrases 2 x)"
            real: "Onset_threshold_dB", string$ (onset_threshold_dB)
            positive: "Flux_threshold_dB", string$ (flux_threshold_dB)
            positive: "Min_inter_onset_ms", string$ (min_inter_onset_ms)
            positive: "Min_event_ms", string$ (min_event_ms)
            positive: "Max_event_ms", string$ (max_event_ms)
            real: "Pre_onset_ms", string$ (pre_onset_ms)
            boolean: "Couple_capture_to_playback", couple_capture_to_playback
            comment: "(on = v0.1: capture at most Played_event_ms + Pre_onset_ms - Percussive only)"
            optionmenu: "Classification", classification
                option: "Fixed (Groove Creator band ratios)"
                option: "Adaptive (relative to this session's material)"
            positive: "Low_mid_split_Hz", string$ (low_mid_split_Hz)
            positive: "Mid_high_split_Hz", string$ (mid_high_split_Hz)
        c2 = endPause: "Cancel", "Standards", "Continue", 3, 1
        if c2 = 1
            exitScript: "Cancelled."
        elsif c2 = 2
            @presetEvents
        endif
    endwhile
    c3 = 2
    while c3 = 2
        beginPause: "Groove Memory Delay " + version$ + " - " + pTitle$ + " - advanced (3/4): playback and memory"
            comment: "What one rhythmic position plays of a stored event (no stretch, no pitch shift)"
            optionmenu: "Playback_duration_mode", playback_duration_mode
                option: "Fixed (up to Played_event_ms)"
                option: "Natural (the whole captured event)"
                option: "Proportional (Played_percent of the event)"
                option: "Variable (Played_min_ms ... Played_max_ms)"
            positive: "Played_event_ms", string$ (played_event_ms)
            positive: "Played_percent", string$ (played_percent)
            positive: "Played_min_ms", string$ (played_min_ms)
            positive: "Played_max_ms", string$ (played_max_ms)
            real: "Attack_ms", string$ (attack_ms)
            real: "Release_ms", string$ (release_ms)
            positive: "Shape_intensity", string$ (shape_intensity)
            real: "Event_levelling_percent", string$ (event_levelling_percent)
            optionmenu: "Overlap_mode", overlap_mode
                option: "Free (events overlap naturally)"
                option: "Limited polyphony (Max_voices)"
                option: "Per-family (Max_voices in each of Low / Mid / High)"
                option: "Monophonic (one event at a time)"
            natural: "Max_voices", string$ (max_voices)
            comment: "(a full overlap skips the position; a sounding event is never cut short)"
            natural: "Memory_capacity", string$ (memory_capacity)
            positive: "Memory_budget_MB", string$ (memory_budget_MB)
            positive: "Forgetting_half_life_s", string$ (forgetting_half_life_s)
            real: "Wet_level_dB", string$ (wet_level_dB)
            real: "Dry_level_dB", string$ (dry_level_dB)
        c3 = endPause: "Cancel", "Standards", "Continue", 3, 1
        if c3 = 1
            exitScript: "Cancelled."
        elsif c3 = 2
            @presetPlay
        endif
    endwhile
    c4 = 2
    while c4 = 2
        beginPause: "Groove Memory Delay " + version$ + " - " + pTitle$ + " - advanced (4/4): session, output, saving"
            comment: "Live: leakage protection (the loudspeakers' events never enter the memory)"
            optionmenu: "Feedback_protection", feedback_protection
                option: "Off (headphones / isolated microphone)"
                option: "Adaptive (transient guard)"
            boolean: "Calibration_sound", calibration_sound
            comment: "(1.4 s of noise bursts left, then right, before READY - stay quiet)"
            positive: "Sample_rate", string$ (sample_rate)
            positive: "Session_minutes", string$ (session_minutes)
            comment: "Offline (Selected Sound): how the result ends"
            optionmenu: "Offline_duration", offline_duration
                option: "Natural Completion (source + persistence decay)"
                option: "Match Source"
                option: "Fixed Duration"
            positive: "Output_duration_s", string$ (output_duration_s)
            real: "Persistence_tail_s", string$ (persistence_tail_s)
            comment: "Save performance (live: from START; empty folder = Documents/GrooveMemory_Recordings)"
            optionmenu: "Save_performance", save_performance
                option: "Off"
                option: "Generated stereo mix"
                option: "Original microphone input"
                option: "Low / Mid / High layers"
                option: "All recordings"
            sentence: "Save_folder", save_folder$
            boolean: "Save_event_log", save_event_log
            integer: "Random_seed", string$ (random_seed)
            comment: "(0 = a new seed each run, reported; any other value = reproducible)"
        c4 = endPause: "Cancel", "Standards", "Start", 3, 1
        if c4 = 1
            exitScript: "Cancelled."
        elsif c4 = 2
            @standardsSession
        endif
    endwhile
endif

# ---- which preset actually runs (and what was changed) ----
nMod = 0
procedure modCheck: .name$, .val, .pre
    if abs (.val - .pre) > 1e-9
        nMod += 1
        modList$[nMod] = .name$
    endif
endproc
@modCheck: "tempo", tempo_BPM, prtempo[kP]
@modCheck: "density", density_percent, prdensity[kP]
@modCheck: "pattern", beat_pattern, prpattern[kP]
@modCheck: "memory", memory_mode, prmemory_mode[kP]
@modCheck: "persistence", persistence_percent, prpersistence[kP]
@modCheck: "subdivision", subdivision, prsubdiv[kP]
@modCheck: "segmentation", segmentation, prseg[kP]
@modCheck: "gap", silence_gap_ms, prgap_ms[kP]
@modCheck: "min event", min_event_ms, prmin_event_ms[kP]
@modCheck: "max event", max_event_ms, prmax_event_ms[kP]
@modCheck: "inter-onset", min_inter_onset_ms, prmin_ioi_ms[kP]
@modCheck: "flux", flux_threshold_dB, prflux_db[kP]
@modCheck: "pre-onset", pre_onset_ms, prpre_ms[kP]
@modCheck: "capture coupling", couple_capture_to_playback, prlegacy_capture[kP]
@modCheck: "classification", classification, prclassify[kP]
@modCheck: "playback mode", playback_duration_mode, prplay_mode[kP]
@modCheck: "played ms", played_event_ms, prevent_ms[kP]
@modCheck: "attack", attack_ms, prattack_ms[kP]
@modCheck: "release", release_ms, prrelease_ms[kP]
@modCheck: "levelling", event_levelling_percent, prlevelling[kP]
@modCheck: "timbral", timbral_evolution_percent, prtimbral[kP]
@modCheck: "rhythmic", rhythmic_evolution_percent, prrhythmic[kP]
@modCheck: "context", context_preservation_percent, prcontext[kP]
@modCheck: "routing", family_routing, prrouting[kP]
@modCheck: "stereo", stereo_groove, prstereo[kP]
@modCheck: "overlap", overlap_mode, proverlap[kP]
@modCheck: "voices", max_voices, prmax_voices[kP]
@modCheck: "wet", wet_level_dB, prwet_db[kP]
presetLabel$ = pTitle$
if musical_preset < 6 and nMod > 0
    presetLabel$ = presetLabel$ + " (modified: " + modList$[1]
    for i from 2 to min (nMod, 4)
        presetLabel$ = presetLabel$ + ", " + modList$[i]
    endfor
    presetLabel$ = presetLabel$ + if nMod > 4 then " +" + string$ (nMod - 4) + ")" else ")" fi
elsif musical_preset = 6
    presetLabel$ = "Custom (from Percussive, " + string$ (nMod) + " values changed)"
endif

# ---- checks (refused, never changed silently) ----
if isLive or isSel
    if tempo_BPM < 20 or tempo_BPM > 400
        exitScript: "Tempo_BPM must lie between 20 and 400."
    endif
    if density_percent < 0 or density_percent > 100 or persistence_percent < 0 or persistence_percent > 100
        exitScript: "Density_percent and Persistence_percent are percentages: 0 ... 100."
    endif
    if min_event_ms > max_event_ms
        exitScript: "Min_event_ms must not exceed Max_event_ms."
    endif
    if played_min_ms > played_max_ms
        exitScript: "Played_min_ms must not exceed Played_max_ms."
    endif
    if rhythmic_mode = 2
        pcT$ = replace_regex$ (replace$ (replace$ (polymetric_cycles$, ",", " ", 0), ";", " ", 0), "^ +| +$", "", 0)
        pcT$ = replace_regex$ (pcT$, " +", " ", 0)
        pcN = 0
        if pcT$ <> ""
            pcN = 1 + length (replace_regex$ (pcT$, "[^ ]", "", 0))
        endif
        if pcN <> 3
            exitScript: "Polymetric_cycles: exactly three cycle lengths (Low, Mid, High), e.g. 16, 12, 10 - "
                ... + string$ (pcN) + " given."
        endif
    endif
    if isSel and offline_duration = 1 and persistence_percent >= 100 and persistence_tail_s <= 0
        exitScript: "Natural Completion with Persistence 100 % would never end." + newline$
            ... + "Set Persistence_tail_s > 0 (Advanced 4/4: a finite decay after the source)," + newline$
            ... + "or choose Offline_duration Match Source / Fixed Duration."
    endif
endif
if isLive and praatVersion < 6434
    exitScript: "Live mode needs Praat 6.4.34 or newer (clock, sleep, Demo input)." + newline$
        ... + "This is Praat " + praatVersion$ + ". Use Selected Sound, or run from CMD:" + newline$
        ... + "python groove_memory_delay.py run"
endif
if isSel
    if numberOfSelected ("Sound") <> 1
        exitScript: "Source is Selected Sound: select exactly one Sound object."
    endif
    srcSound = selected ("Sound")
    srcName$ = selected$ ("Sound")
endif
spb = subSteps[subdivision]
nBars = barsOf[pattern_length]
segName$ = segWord$[segmentation]
playName$ = playWord$[playback_duration_mode]
settingsLine$ = presetLabel$ + " | " + patternName$[beat_pattern] + " | " + rhythmName$[rhythmic_mode]
    ... + if rhythmic_mode = 2 then " (" + polymetric_cycles$ + ")" else "" fi
    ... + " | " + fixed$ (tempo_BPM, 0) + " BPM, " + string$ (spb) + " steps/beat | memory "
    ... + memName$[memory_mode] + " | density " + fixed$ (density_percent, 0)
    ... + " | persistence " + fixed$ (persistence_percent, 0)
captureLine$ = "segmentation " + segName$ + " (" + fixed$ (min_event_ms, 0) + " - " + fixed$ (max_event_ms, 0)
    ... + " ms" + if segmentation > 1 then ", gap " + fixed$ (silence_gap_ms, 0) + " ms" else "" fi + ")"
    ... + " | playback " + playName$ + if playback_duration_mode = 1 then " " + fixed$ (played_event_ms, 0) + " ms"
    ... else if playback_duration_mode = 3 then " " + fixed$ (played_percent, 0) + " %" else if playback_duration_mode = 4
    ... then " " + fixed$ (played_min_ms, 0) + "-" + fixed$ (played_max_ms, 0) + " ms" else "" fi fi fi
    ... + " | overlap " + overlapWord$[overlap_mode] + if overlap_mode = 2 or overlap_mode = 3 then " " + string$ (max_voices) else "" fi
    ... + " | routing " + routingWord$[family_routing]
    ... + " | context " + fixed$ (context_preservation_percent, 0) + " | timbral " + fixed$ (timbral_evolution_percent, 0)
    ... + " / rhythmic " + fixed$ (rhythmic_evolution_percent, 0) + " | levelling " + fixed$ (event_levelling_percent, 0)

# ---- engine ----
pyScript$ = ""
c1$ = preferencesDirectory$ + "/plugin_AudioTools/py/groove_memory_delay.py"
c2$ = defaultDirectory$ + "/../py/groove_memory_delay.py"
c3$ = defaultDirectory$ + "/groove_memory_delay.py"
for i to 3
    c$ = c'i'$
    if pyScript$ = "" and fileReadable (c$)
        pyScript$ = c$
    endif
endfor
if pyScript$ = ""
    exitScript: "Cannot find groove_memory_delay.py in plugin_AudioTools/py/ or next to this script."
endif

# ---- session folder (RAM-backed where available) ----
base$ = ""
if unix and folderExists ("/dev/shm")
    base$ = "/dev/shm"
endif
if base$ = "" and windows
    base$ = environment$ ("TEMP")
endif
if base$ = ""
    base$ = environment$ ("TMPDIR")
endif
if base$ = "" and not windows
    base$ = "/tmp"
endif
if base$ = "" or not folderExists (base$)
    base$ = temporaryDirectory$
endif
base$ = replace_regex$ (base$, "[/\\]+$", "", 0)
sessionId$ = replace_regex$ (date$ (), "[^0-9]", "", 0) + "_" + string$ (randomInteger (1000, 9999))
session$ = base$ + "/AudioTools_GMD_" + sessionId$
probe$ = base$ + "/AudioTools_GMD_probe_" + sessionId$ + ".txt"
cleanupReport$ = ""
cleanupDone = 0
python$ = ""

# ---- Python discovery (no shell; file-based probe) ----
nPy = 0
if pyCandidate1$ <> ""
    nPy += 1
    pyC$[nPy] = pyCandidate1$
endif
if macintosh
    nPy += 1
    pyC$[nPy] = "/opt/homebrew/bin/python3"
    nPy += 1
    pyC$[nPy] = "/usr/local/bin/python3"
    nPy += 1
    pyC$[nPy] = "python3"
elsif windows
    nPy += 1
    pyC$[nPy] = "python"
    nPy += 1
    pyC$[nPy] = "py"
    nPy += 1
    pyC$[nPy] = "python3"
else
    nPy += 1
    pyC$[nPy] = "python3"
    nPy += 1
    pyC$[nPy] = "python"
endif
probeReport$ = ""
engineVersion$ = ""
for i to nPy
    if python$ = ""
        p$ = pyC$[i]
        isBare = p$ = "python" or p$ = "python3" or p$ = "py"
        if isBare or fileReadable (p$)
            if fileReadable (probe$)
                deleteFile: probe$
            endif
            if isSel
                nocheck runSubprocess: p$, pyScript$, "probe", "--out", probe$
            else
                nocheck runSubprocess: p$, pyScript$, "probe", "--out", probe$, "--live"
            endif
            if fileReadable (probe$)
                pr$ = newline$ + readFile$ (probe$)
                deleteFile: probe$
                engineVersion$ = extractLine$ (pr$, newline$ + "engine_version=")
                if extractLine$ (pr$, newline$ + "status=") = "ok"
                    python$ = p$
                else
                    probeReport$ = probeReport$ + "  " + p$ + ": missing "
                        ... + extractLine$ (pr$, newline$ + "missing=") + newline$
                endif
            endif
        endif
    endif
endfor
if python$ = ""
    exitScript: "No usable Python found." + newline$ + probeReport$
        ... + "Install: pip install numpy scipy soundfile sounddevice" + newline$
        ... + "or set pyCandidate1$ at the top of this script."
endif
if engineVersion$ <> version$
    exitScript: "groove_memory_delay.py is version " + engineVersion$ + ", this script is " + version$
        ... + "." + newline$ + "Replace the Python file at:" + newline$ + pyScript$
endif
nocheck runSubprocess: python$, pyScript$, "cleanup-stale", "--base", base$
createFolder: session$
if not folderExists (session$)
    exitScript: "Cannot create the session folder " + session$
endif
saveDir$ = save_folder$
if saveDir$ = "" and (save_performance > 1 or save_event_log)
    createFolder: homeDirectory$ + "/Documents"
    saveDir$ = homeDirectory$ + "/Documents/GrooveMemory_Recordings"
endif
if save_performance > 1 or save_event_log
    createFolder: saveDir$
endif

# ============================================================
# procedures
# ============================================================
procedure cleanup
    if fileReadable (probe$)
        deleteFile: probe$
    endif
    cleanupReport$ = "cleanup complete"
    .out$ = ""
    if folderExists (session$) and python$ <> ""
        if praatVersion >= 6427
            .out$ = runSubprocess$ (python$, pyScript$, "cleanup", "--session", session$, "--report")
        else
            nocheck runSubprocess: python$, pyScript$, "cleanup", "--session", session$
        endif
    endif
    if folderExists (session$)
        if index (.out$, "CLEANUP INCOMPLETE") > 0
            cleanupReport$ = replace$ (mid$ (.out$, index (.out$, "CLEANUP INCOMPLETE"), 300),
                ... newline$, " ", 0)
        else
            cleanupReport$ = "CLEANUP INCOMPLETE - remaining: " + session$
        endif
    endif
    cleanupDone = 1
endproc

procedure writeCfgArgs: .file$
    appendFileLine: .file$, "--tempo"
    appendFileLine: .file$, fixed$ (tempo_BPM, 4)
    appendFileLine: .file$, "--pattern"
    appendFileLine: .file$, string$ (beat_pattern)
    appendFileLine: .file$, "--bars"
    appendFileLine: .file$, string$ (nBars)
    appendFileLine: .file$, "--subdiv"
    appendFileLine: .file$, string$ (spb)
    appendFileLine: .file$, "--rhythm-mode"
    appendFileLine: .file$, rhythmWord$[rhythmic_mode]
    appendFileLine: .file$, "--poly-cycles"
    appendFileLine: .file$, polymetric_cycles$
    appendFileLine: .file$, "--density"
    appendFileLine: .file$, fixed$ (density_percent, 3)
    appendFileLine: .file$, "--swing"
    appendFileLine: .file$, fixed$ (swing_percent, 3)
    appendFileLine: .file$, "--humanize-ms"
    appendFileLine: .file$, fixed$ (humanize_ms, 3)
    appendFileLine: .file$, "--accent"
    appendFileLine: .file$, fixed$ (accent_strength_percent, 3)
    appendFileLine: .file$, "--levelling"
    appendFileLine: .file$, fixed$ (event_levelling_percent, 3)
    appendFileLine: .file$, "--stereo"
    appendFileLine: .file$, string$ (stereo_groove)
    appendFileLine: .file$, "--spread"
    appendFileLine: .file$, fixed$ (stereo_spread_percent, 3)
    appendFileLine: .file$, "--low-db=" + fixed$ (low_dB, 3)
    appendFileLine: .file$, "--mid-db=" + fixed$ (mid_dB, 3)
    appendFileLine: .file$, "--high-db=" + fixed$ (high_dB, 3)
    appendFileLine: .file$, "--timbral"
    appendFileLine: .file$, fixed$ (timbral_evolution_percent, 3)
    appendFileLine: .file$, "--rhythmic"
    appendFileLine: .file$, fixed$ (rhythmic_evolution_percent, 3)
    appendFileLine: .file$, "--persistence"
    appendFileLine: .file$, fixed$ (persistence_percent, 3)
    appendFileLine: .file$, "--memory-mode"
    appendFileLine: .file$, memWord$[memory_mode]
    appendFileLine: .file$, "--capacity"
    appendFileLine: .file$, string$ (memory_capacity)
    appendFileLine: .file$, "--half-life"
    appendFileLine: .file$, fixed$ (forgetting_half_life_s, 3)
    appendFileLine: .file$, "--onset-db=" + fixed$ (onset_threshold_dB, 3)
    appendFileLine: .file$, "--flux-db"
    appendFileLine: .file$, fixed$ (flux_threshold_dB, 3)
    appendFileLine: .file$, "--min-ioi-ms"
    appendFileLine: .file$, fixed$ (min_inter_onset_ms, 3)
    appendFileLine: .file$, "--min-event-ms"
    appendFileLine: .file$, fixed$ (min_event_ms, 3)
    appendFileLine: .file$, "--max-event-ms"
    appendFileLine: .file$, fixed$ (max_event_ms, 3)
    appendFileLine: .file$, "--pre-ms"
    appendFileLine: .file$, fixed$ (pre_onset_ms, 3)
    appendFileLine: .file$, "--event-ms"
    appendFileLine: .file$, fixed$ (played_event_ms, 3)
    appendFileLine: .file$, "--attack-ms"
    appendFileLine: .file$, fixed$ (attack_ms, 3)
    appendFileLine: .file$, "--release-ms"
    appendFileLine: .file$, fixed$ (release_ms, 3)
    appendFileLine: .file$, "--shape"
    appendFileLine: .file$, fixed$ (shape_intensity, 4)
    appendFileLine: .file$, "--classify"
    appendFileLine: .file$, classWord$[classification]
    appendFileLine: .file$, "--low-mid-hz"
    appendFileLine: .file$, fixed$ (low_mid_split_Hz, 2)
    appendFileLine: .file$, "--mid-high-hz"
    appendFileLine: .file$, fixed$ (mid_high_split_Hz, 2)
    appendFileLine: .file$, "--wet-db=" + fixed$ (wet_level_dB, 3)
    appendFileLine: .file$, "--dry-db=" + fixed$ (dry_level_dB, 3)
    appendFileLine: .file$, "--seed"
    appendFileLine: .file$, string$ (random_seed)
    appendFileLine: .file$, "--out-mode"
    appendFileLine: .file$, outWord$[offline_duration]
    appendFileLine: .file$, "--out-s"
    appendFileLine: .file$, fixed$ (output_duration_s, 3)
    appendFileLine: .file$, "--tail-s"
    appendFileLine: .file$, fixed$ (persistence_tail_s, 3)
    # v0.2 (--preset first sets the engine's defaults; every value is also
    # written explicitly, so nothing depends on them)
    appendFileLine: .file$, "--preset"
    appendFileLine: .file$, presetWord$[musical_preset]
    appendFileLine: .file$, "--seg"
    appendFileLine: .file$, segWord$[segmentation]
    appendFileLine: .file$, "--gap-ms"
    appendFileLine: .file$, fixed$ (silence_gap_ms, 3)
    appendFileLine: .file$, "--play-mode"
    appendFileLine: .file$, playWord$[playback_duration_mode]
    appendFileLine: .file$, "--play-pct"
    appendFileLine: .file$, fixed$ (played_percent, 3)
    appendFileLine: .file$, "--play-min-ms"
    appendFileLine: .file$, fixed$ (played_min_ms, 3)
    appendFileLine: .file$, "--play-max-ms"
    appendFileLine: .file$, fixed$ (played_max_ms, 3)
    appendFileLine: .file$, "--overlap"
    appendFileLine: .file$, overlapWord$[overlap_mode]
    appendFileLine: .file$, "--max-voices"
    appendFileLine: .file$, string$ (max_voices)
    appendFileLine: .file$, "--context"
    appendFileLine: .file$, fixed$ (context_preservation_percent, 3)
    appendFileLine: .file$, "--routing"
    appendFileLine: .file$, routingWord$[family_routing]
    appendFileLine: .file$, "--mem-mb"
    appendFileLine: .file$, fixed$ (memory_budget_MB, 3)
    appendFileLine: .file$, "--legacy-capture"
    appendFileLine: .file$, string$ (couple_capture_to_playback)
    appendFileLine: .file$, "--save-mode"
    appendFileLine: .file$, saveWord$[save_performance]
    appendFileLine: .file$, "--save-dir"
    appendFileLine: .file$, if saveDir$ = "" then "." else saveDir$ fi
    appendFileLine: .file$, "--save-log"
    appendFileLine: .file$, string$ (save_event_log)
endproc

procedure safeRead: .path$
    .ok = 0
    .text$ = ""
    selectObject ( )
    nocheck Read Strings from raw text file: .path$
    if numberOfSelected ("Strings") = 1
        .n = Get number of strings
        for .i to .n
            .line$ = Get string: .i
            .text$ = .text$ + .line$ + newline$
        endfor
        Remove
        .ok = 1
    endif
endproc

procedure stField: .key$
    .v$ = extractLine$ (st$, newline$ + .key$ + "=")
endproc

procedure label: .s$
    # Picture / Demo text markup: _ subscript, % italic, # bold, ^ superscript
    .s$ = replace$ (.s$, "\", "/", 0)
    .s$ = replace$ (.s$, "_", "\_ ", 0)
    .s$ = replace$ (.s$, "%", "\% ", 0)
    .s$ = replace$ (.s$, "#", "\# ", 0)
    .s$ = replace$ (.s$, "^", "\^ ", 0)
endproc

procedure famColour: .f, .lvl
    # family colour, lighter for quieter (.lvl 0 .. 1)
    .k = 0.30 + 0.70 * max (0, min (1, .lvl))
    .r = 1 - .k * (1 - famR[.f])
    .g = 1 - .k * (1 - famG[.f])
    .b = 1 - .k * (1 - famB[.f])
    .c$ = "{" + fixed$ (.r, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.b, 3) + "}"
endproc

procedure dtext: .x, .y, .size, .colour$, .txt$
    demo Font size: .size
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Colour: .colour$
    demo Text: .x, "centre", .y, "half", .txt$
endproc

procedure ltext: .x, .y, .size, .colour$, .txt$
    demo Font size: .size
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Colour: .colour$
    demo Text: .x, "left", .y, "half", .txt$
endproc

procedure dbox: .colour$, .x0, .x1, .y0, .y1
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: .colour$, .x0, .x1, .y0, .y1
endproc

procedure demoHit
    # one input event: STOP (button, Esc / S), FREEZE (button, F), CLEAR
    # (button, C), START (button, Space / Enter; only while READY)
    .stop = 0
    .start = 0
    .freeze = 0
    .clear = 0
    demo Font size: 10
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    if demoClicked ()
        .stop = demoClickedIn (68, 90, 3, 11)
        .freeze = demoClickedIn (10, 32, 3, 11)
        .clear = demoClickedIn (39, 61, 3, 11)
        .start = demoClickedIn (30, 70, 30, 46)
    elsif demoKeyPressed ()
        .key$ = demoKey$ ()
        .stop = .key$ = unicode$ (27) or .key$ = "s" or .key$ = "S"
        .freeze = .key$ = "f" or .key$ = "F"
        .clear = .key$ = "c" or .key$ = "C"
        .start = .key$ = " " or .key$ = unicode$ (13) or .key$ = unicode$ (10)
    endif
endproc

procedure pollInput
    if running and not stopSent
        .n = 0
        repeat
            .n += 1
            demo Font size: 10
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            .any = demoPeekInput ()
            if .any
                @demoHit
                if demoHit.stop
                    nocheck writeFileLine: stopFile$, "stop"
                    stopSent = 1
                    tStop = clock ()
                elsif demoHit.start and livePhase$ = "armed" and not startSent
                    nocheck writeFileLine: startFile$, "start"
                    startSent = 1
                elsif demoHit.freeze and livePhase$ = "recording"
                    nocheck writeFileLine: freezeFile$, "toggle"
                elsif demoHit.clear and livePhase$ = "recording"
                    nocheck writeFileLine: clearFile$, "1"
                endif
            endif
        until not .any or stopSent or .n >= 20
    endif
endproc

procedure gateLine
    @stField: "gate_mode"
    if stField.v$ = "adaptive"
        @stField: "gate_state"
        .st$ = stField.v$
        @stField: "gate_delay_ms"
        .d$ = if stField.v$ = "" then "?" else stField.v$ + " ms" fi
        @stField: "gate_leak"
        .lk$ = stField.v$
        @stField: "gate_over"
        .ov$ = stField.v$
        @stField: "gate_learning"
        .le$ = stField.v$
        @stField: "calibration"
        .txt$ = "LEAKAGE GUARD: " + .st$ + "   |   speaker delay " + .d$ + "   |   onsets rejected as leakage "
            ... + .lk$ + ", while learning " + .le$ + "   |   accepted over the groove " + .ov$
            ... + "   |   calibration " + stField.v$
    else
        .txt$ = "LEAKAGE GUARD: off - use headphones (the loudspeakers would be recorded into the memory)"
    endif
endproc

procedure monitorLine
    @stField: "in_peak_db"
    .ip$ = stField.v$
    @stField: "in_clips"
    .ic$ = stField.v$
    @stField: "out_peak_db"
    .op$ = stField.v$
    @stField: "limiter_db"
    .lm$ = stField.v$
    @stField: "in_overflows"
    .xi$ = stField.v$
    @stField: "out_underflows"
    .xo$ = stField.v$
    @stField: "backlog"
    .bl$ = stField.v$
    .txt$ = "IN peak " + .ip$ + " dBFS" + if .ic$ <> "0" and .ic$ <> "" then " (CLIPPED " + .ic$ + ")" else "" fi
        ... + "   |   OUT peak " + .op$ + " dBFS, limiter " + .lm$ + " dB   |   dropouts in " + .xi$
        ... + " / out " + .xo$ + "   |   analysis backlog " + .bl$
    .alarm = (.ic$ <> "0" and .ic$ <> "") or (.xi$ <> "0" and .xi$ <> "") or (.xo$ <> "0" and .xo$ <> "")
endproc

procedure drawReady
    @stField: "live_phase"
    .ph$ = stField.v$
    @stField: "in_peak_db"
    .ip = number (stField.v$)
    if .ph$ = "calibrating"
        @dtext: 50, 78, 18, "{0.35, 0.35, 0.50}", "##CALIBRATION SOUND - stay quiet##"
        @dtext: 50, 72, 11, "{0.35, 0.35, 0.50}",
            ... "a short test sound plays from the speakers, left then right; nothing is recorded"
    else
        @dtext: 50, 78, 18, "{0.15, 0.55, 0.25}", "##READY - nothing enters the memory yet##"
        @dtext: 50, 72, 11, "{0.35, 0.35, 0.50}",
            ... "check your level, then START: the memory begins empty, the groove clock at zero"
        @dbox: "{0.15, 0.55, 0.25}", 30, 70, 30, 46
        @dtext: 50, 40, 24, "{1.00, 1.00, 1.00}", "##START##"
        @dtext: 50, 34, 11, "{1.00, 1.00, 1.00}", "click, Space or Enter"
    endif
    .x0 = 20
    .x1 = 80
    if .ip = undefined
        .ip = -120
    endif
    .f = max (0, min (1, (.ip + 60) / 60))
    @dbox: "{1.00, 1.00, 1.00}", .x0, .x1, 60, 64
    .col$ = if .ip > -3 then "{0.85, 0.20, 0.20}" else if .ip > -12 then "{0.90, 0.60, 0.15}"
        ... else "{0.20, 0.40, 0.80}" fi fi
    if .f > 0
        @dbox: .col$, .x0, .x0 + (.x1 - .x0) * .f, 60, 64
    endif
    demo Colour: "{0.45, 0.45, 0.52}"
    demo Draw rectangle: .x0, .x1, 60, 64
    @ltext: 2, 62, 10, "{0.25, 0.25, 0.35}", "##INPUT##"
    @dtext: 50, 57, 9, "{0.45, 0.45, 0.52}", "-60 ... 0 dBFS   |   peak "
        ... + if .ip <= -119 then "-" else fixed$ (.ip, 1) fi + " dBFS"
    @gateLine
    @dtext: 50, 20, 9, "{0.45, 0.45, 0.52}", gateLine.txt$
endproc

procedure drawGroove
    # ---- header lines ----
    @stField: "elapsed"
    .el$ = stField.v$
    @stField: "frozen"
    .fz = stField.v$ = "1"
    @stField: "memory_mode"
    .mm$ = stField.v$
    @stField: "persist"
    .pg = number (stField.v$)
    @stField: "idle_s"
    .idle$ = stField.v$
    @stField: "step"
    .stp$ = stField.v$
    @stField: "voices_now"
    .vn$ = stField.v$
    @label: presetLabel$
    @dtext: 50, 91.8, 9, "{0.20, 0.40, 0.80}", "##PRESET: " + label.s$ + "##   |   segmentation " + segName$
        ... + "   |   playback " + playName$ + "   |   overlap " + overlapWord$[overlap_mode]
        ... + "   |   ##sounding now " + .vn$ + "##"
    @dtext: 50, 89, 11, "{0.20, 0.40, 0.80}", "##" + fixed$ (tempo_BPM, 0) + " BPM##   |   "
        ... + patternName$[beat_pattern] + "   |   " + rhythmName$[rhythmic_mode] + "   |   memory "
        ... + .mm$ + if .fz then "   |   ##FROZEN##" else "" fi + "   |   step " + .stp$
        ... + "   |   " + .el$ + " s"
    @stField: "in_db"
    .in$ = stField.v$
    @stField: "out_db"
    .od$ = stField.v$
    @stField: "detected"
    .dt$ = stField.v$
    @stField: "accepted"
    .ac$ = stField.v$
    @dtext: 50, 86.2, 9, "{0.35, 0.35, 0.50}", "input " + .in$ + " dB   |   output " + .od$ + " dB   |   events detected "
        ... + .dt$ + ", stored " + .ac$ + "   |   persistence " + if .pg = undefined then "-" else fixed$ (.pg, 2) fi
        ... + if .idle$ <> "" then " (performer silent " + .idle$ + " s)" else "" fi
    # ---- three-row grid (one band per family, L / R sub-rows) ----
    @stField: "nch"
    .nch = number (stField.v$)
    if .nch = undefined
        .nch = 1
    endif
    .gx0 = 20
    .gx1 = 97
    .top = 82
    .bandH = 11.5
    for .f to 3
        .fx = .f - 1
        @stField: "cyc" + string$ (.fx)
        .nL = number (stField.v$)
        @stField: "pos" + string$ (.fx)
        .pos = number (stField.v$)
        @stField: "mem" + string$ (.fx)
        .mem$ = stField.v$
        .yTop = .top - (.f - 1) * (.bandH + 1.2)
        @famColour: .f, 1
        @ltext: 1.5, .yTop - 0.30 * .bandH, 12, famColour.c$, "##" + famName$[.f] + "##"
        @ltext: 1.5, .yTop - 0.68 * .bandH, 8, "{0.40, 0.40, 0.48}", "memory " + .mem$
        if .nL <> undefined and .nL > 0
            .cw = (.gx1 - .gx0) / .nL
            for .ch to .nch
                @stField: "row" + string$ (.fx) + "_" + string$ (.ch - 1)
                .row$ = stField.v$
                .rh = .bandH / .nch
                .y1 = .yTop - (.ch - 1) * .rh - 0.25
                .y0 = .y1 - .rh + 0.5
                @dbox: "{1.00, 1.00, 1.00}", .gx0, .gx1, .y0, .y1
                # runs of equal cells are painted as one rectangle
                .nn = min (.nL, length (.row$))
                .i = 1
                while .i <= .nn
                    .c$ = mid$ (.row$, .i, 1)
                    .j = .i
                    while .j < .nn and mid$ (.row$, .j + 1, 1) = .c$ and (.c$ = "+" or .c$ = "o")
                        .j += 1
                    endwhile
                    .xa = .gx0 + (.i - 1) * .cw + 0.08 * .cw
                    .xb = .gx0 + .j * .cw - 0.08 * .cw
                    if .c$ = "+"
                        @famColour: .f, 0.12
                        @dbox: famColour.c$, .xa, .xb, .y0 + 0.15 * .rh, .y1 - 0.15 * .rh
                    elsif .c$ = "o"
                        @dbox: "{0.62, 0.62, 0.66}", .xa, .xb, .y0 + 0.38 * .rh, .y1 - 0.38 * .rh
                    elsif .c$ <> "." and .c$ <> " "
                        .v = number (.c$)
                        @famColour: .f, 0.35 + 0.65 * .v / 9
                        @dbox: famColour.c$, .xa, .xb, .y0 + 0.08 * .rh, .y1 - 0.08 * .rh
                    endif
                    .i = .j + 1
                endwhile
                # v0.2: the played LENGTH of each sounded event, from its step
                @stField: "dur" + string$ (.fx) + "_" + string$ (.ch - 1)
                .dur$ = stField.v$
                @famColour: .f, 1
                for .i to min (.nL, length (.dur$))
                    .c$ = mid$ (.dur$, .i, 1)
                    if .c$ <> "."
                        .ks = index ("0123456789abcdefghijklmnopqrstuvwxyz", .c$) - 1
                        .xa = .gx0 + (.i - 1) * .cw
                        .xb = min (.gx1, .xa + max (0.3, .ks) * .cw)
                        @dbox: famColour.c$, .xa, .xb, .y0, .y0 + 0.12 * .rh
                    endif
                endfor
                if .nch = 2
                    @ltext: 15.5, (.y0 + .y1) / 2, 8, "{0.45, 0.45, 0.52}", if .ch = 1 then "L" else "R" fi
                endif
                if .pos <> undefined
                    demo Select inner viewport: 0, 100, 0, 100
                    demo Axes: 0, 100, 0, 100
                    demo Colour: "{0.10, 0.10, 0.15}"
                    demo Line width: 2
                    demo Draw rectangle: .gx0 + .pos * .cw, .gx0 + (.pos + 1) * .cw, .y0 - 0.2, .y1 + 0.2
                    demo Line width: 1
                endif
            endfor
            # bar / beat lines (metric grid of this family's cycle)
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            for .b from 1 to floor ((.nL - 1) / spb)
                .xb = .gx0 + .b * spb * .cw
                demo Colour: if (.b mod 4) = 0 then "{0.55, 0.55, 0.60}" else "{0.82, 0.82, 0.85}" fi
                demo Draw line: .xb, .yTop - .bandH + 0.2, .xb, .yTop - 0.2
            endfor
        endif
    endfor
    @dtext: 58, 44.6, 8, "{0.45, 0.45, 0.52}", "coloured = sounded (darker = stronger), strip = played length   |   grey = silent"
        ... + " (empty pool / decayed / polyphony)   |   pale = to come   |   frame = now"
    # ---- memory occupancy ----
    @stField: "cap"
    .cap = number (stField.v$)
    if .cap = undefined or .cap < 1
        .cap = 1
    endif
    @ltext: 2, 40, 10, "{0.25, 0.25, 0.35}", "##MEMORY##"
    for .f to 3
        @stField: "mem" + string$ (.f - 1)
        .n = number (stField.v$)
        if .n = undefined
            .n = 0
        endif
        .y = 40 - .f * 3.2
        @dbox: "{1.00, 1.00, 1.00}", 10, 46, .y - 1.1, .y + 1.1
        @famColour: .f, 1
        if .n > 0
            @dbox: famColour.c$, 10, 10 + 36 * .n / .cap, .y - 1.1, .y + 1.1
        endif
        demo Colour: "{0.55, 0.55, 0.60}"
        demo Draw rectangle: 10, 46, .y - 1.1, .y + 1.1
        @ltext: 2, .y, 9, famColour.c$, famName$[.f]
        @ltext: 47, .y, 8, "{0.40, 0.40, 0.48}", string$ (.n) + " / " + string$ (.cap)
    endfor
    @stField: "scales_mem"
    .sc$ = replace$ (stField.v$, ",", " / ", 0)
    @stField: "cap_med_ms"
    .md$ = stField.v$
    @stField: "cap_last_ms"
    .lc$ = stField.v$
    @ltext: 2, 23.6, 8, "{0.35, 0.35, 0.50}", "time scales in memory (micro / syllabic / gestural / phrasal): "
        ... + .sc$ + "   |   median length " + if .md$ = "" then "-" else .md$ + " ms" fi
        ... + "   |   last captured " + if .lc$ = "" then "-" else .lc$ + " ms" fi
    # ---- detected events: the last 12 s ----
    .ex0 = 58
    .ex1 = 97
    @dtext: (.ex0 + .ex1) / 2, 40, 10, "{0.25, 0.25, 0.35}", "##EVENTS## (last 12 s; grey = rejected as leakage)"
    @dbox: "{1.00, 1.00, 1.00}", .ex0, .ex1, 27.5, 37.5
    demo Colour: "{0.55, 0.55, 0.60}"
    demo Draw rectangle: .ex0, .ex1, 27.5, 37.5
    @stField: "recent"
    .rest$ = stField.v$ + ";"
    while index (.rest$, ";") > 1
        .item$ = left$ (.rest$, index (.rest$, ";") - 1)
        .rest$ = mid$ (.rest$, index (.rest$, ";") + 1, length (.rest$) - index (.rest$, ";"))
        .age = extractNumber (.item$, "")
        .p1 = index (.item$, ":")
        .tail$ = mid$ (.item$, .p1 + 1, length (.item$) - .p1)
        .fam = number (left$ (.tail$, index (.tail$, ":") - 1))
        .ok = number (mid$ (.tail$, index (.tail$, ":") + 1, 3))
        if .age <> undefined and .fam <> undefined
            .x = .ex1 - (.ex1 - .ex0) * .age / 12
            if .fam >= 0 and .fam <= 2
                .y = 35.5 - .fam * 3.2
                if .ok = 1
                    @famColour: .fam + 1, 1
                    @dbox: famColour.c$, .x - 0.35, .x + 0.35, .y - 1.2, .y + 1.2
                else
                    @dbox: "{0.70, 0.70, 0.72}", .x - 0.25, .x + 0.25, .y - 0.7, .y + 0.7
                endif
            endif
        endif
    endwhile
    @ltext: .ex0, 26, 7, "{0.45, 0.45, 0.52}", "-12 s"
    @dtext: .ex1 - 1, 26, 7, "{0.45, 0.45, 0.52}", "now"
endproc

procedure drawLive: .stopping
    demo Erase all
    demo Font size: 10
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: "{0.97, 0.97, 0.97}", 0, 100, 0, 100
    @dtext: 50, 95.5, 18, "{0.20, 0.20, 0.30}", "##Groove Memory Delay " + version$ + "##"
    if engineState$ = "starting"
        @dtext: 50, 60, 26, "{0.35, 0.35, 0.50}", "STARTING..."
        @stField: "message"
        @label: stField.v$
        @dtext: 50, 50, 12, "{0.35, 0.35, 0.50}", label.s$
    elsif engineState$ = "running" and not .stopping and extractLine$ (st$, newline$ + "live_phase=") <> "recording"
        @drawReady
    elsif engineState$ = "running" and not .stopping
        @drawGroove
        @gateLine
        @dtext: 50, 20.5, 8, "{0.45, 0.45, 0.52}", gateLine.txt$
        @monitorLine
        @dtext: 50, 17, 8, if monitorLine.alarm then "{0.85, 0.20, 0.20}" else "{0.45, 0.45, 0.52}" fi,
            ... monitorLine.txt$
        @stField: "frozen"
        @dbox: if stField.v$ = "1" then "{0.20, 0.40, 0.80}" else "{0.55, 0.62, 0.78}" fi, 10, 32, 3, 11
        @dtext: 21, 7, 14, "{1.00, 1.00, 1.00}", if stField.v$ = "1" then "##UNFREEZE## (F)" else "##FREEZE## (F)" fi
        @dbox: "{0.55, 0.50, 0.40}", 39, 61, 3, 11
        @dtext: 50, 7, 14, "{1.00, 1.00, 1.00}", "##CLEAR## (C)"
    elsif .stopping or not cleanupDone
        @dtext: 50, 60, 26, "{0.85, 0.38, 0.18}", "STOPPING..."
    else
        @dtext: 50, 62, 26, "{0.80, 0.25, 0.25}", "##STOPPED##"
        @stField: "message"
        @label: stField.v$
        @dtext: 50, 52, 12, "{0.25, 0.25, 0.35}", label.s$
        @label: cleanupReport$
        @dtext: 50, 45, 10, "{0.25, 0.25, 0.35}", label.s$
        @dtext: 50, 38, 10, "{0.25, 0.25, 0.35}", "the session report is in the Info window"
    endif
    if engineState$ = "running" or engineState$ = "starting"
        @dbox: "{0.80, 0.25, 0.25}", 68, 90, 3, 11
        @dtext: 79, 7, 14, "{1.00, 1.00, 1.00}", "##STOP## (Esc / S)"
    endif
    demoShow ()
endproc

procedure importSaved: .sm$, .tag$
    # the saved performance: report it, and read it into Praat when it was
    # finished cleanly and is not too large for memory
    .report$ = ""
    for .kind to 5
        .key$ = if .kind = 1 then "mix" else if .kind = 2 then "input" else if .kind = 3 then "low"
            ... else if .kind = 4 then "mid" else "high" fi fi fi fi
        .nm$ = if .kind = 1 then "GrooveMemory_Mix" else if .kind = 2 then "GrooveMemory_Input"
            ... else "GrooveMemory_" + famName$[.kind - 2] fi fi
        .ln$ = extractLine$ (.sm$, newline$ + "saved_" + .key$ + "=")
        if .ln$ <> ""
            @splitBar: .ln$
            .ok$ = "unreadable"
            .ch = undefined
            .bytes = undefined
            .sec = undefined
            .path$ = splitBar.f$[1]
            if splitBar.n = 5
                .ch = number (splitBar.f$[2])
                .bytes = number (splitBar.f$[3])
                .sec = number (splitBar.f$[4])
                .ok$ = splitBar.f$[5]
            endif
            if .ch = undefined or .bytes = undefined or .sec = undefined
                .report$ = .report$ + "  " + .nm$ + ": the engine's report line could not be read - not imported"
                    ... + newline$
            else
                .report$ = .report$ + "  " + .nm$ + ": " + .path$ + "  (" + string$ (.ch) + " ch, "
                    ... + fixed$ (.sec, 1) + " s, " + fixed$ (.bytes / 1e6, 1) + " MB)"
                if .ok$ <> "1"
                    .report$ = .report$ + " - INCOMPLETE, not imported" + newline$
                elsif .tag$ = "offline" and .kind = 1
                    .report$ = .report$ + " - the same samples as the result Sound" + newline$
                elsif .tag$ = "offline" and .kind = 2
                    .report$ = .report$ + " - the source itself" + newline$
                elsif .bytes > 600e6
                    .report$ = .report$ + " - kept on disk only (too large to import safely)" + newline$
                elsif fileReadable (.path$)
                    .snd = Read from file: .path$
                    Rename: .nm$
                    .report$ = .report$ + " - imported" + newline$
                else
                    .report$ = .report$ + " - not found" + newline$
                endif
            endif
        endif
    endfor
    .e$ = extractLine$ (.sm$, newline$ + "save_error=")
    if .e$ <> ""
        .report$ = .report$ + "  SAVE ERROR: " + .e$ + newline$
    endif
    if .report$ <> ""
        .report$ = "SAVED (" + saveName$[save_performance] + ") in " + saveDir$ + newline$ + .report$
    endif
endproc

procedure splitBar: .s$
    .n = 0
    .rest$ = .s$
    while index (.rest$, "|") > 0
        .p = index (.rest$, "|")
        .n += 1
        .f$[.n] = left$ (.rest$, .p - 1)
        .rest$ = mid$ (.rest$, .p + 1, length (.rest$) - .p)
    endwhile
    .n += 1
    .f$[.n] = .rest$
endproc

procedure sumLine: .sm$, .key$
    .v$ = extractLine$ (.sm$, newline$ + .key$ + "=")
endproc

# ============================================================
# LIST DEVICES
# ============================================================
if isDev
    devFile$ = session$ + "/devices.txt"
    nocheck runSubprocess: python$, pyScript$, "devices", "--out", devFile$
    if fileReadable (devFile$)
        writeInfoLine: readFile$ (devFile$)
    else
        writeInfoLine: "Device query failed - is sounddevice / PortAudio installed?"
    endif
    @cleanup
    exitScript: ""
endif

# ============================================================
# CHECK AUDIO
# ============================================================
if isChk
    beginPause: "Groove Memory Delay - check audio"
        comment: "Input:  " + input_device$ + "     Output:  " + output_device$
        comment: "1) a 1 s tone plays on the output"
        comment: "2) then play short gestures for 3 seconds (level + events counted)"
        comment: "3) the recording is played back on the output"
    chk = endPause: "Cancel", "Start", 2, 1
    if chk = 1
        @cleanup
        exitScript: "Cancelled."
    endif
    chkFile$ = session$ + "/check.txt"
    nocheck runSubprocess: python$, pyScript$, "check", "--device",
        ... if input_device$ = "" then "default" else input_device$ fi, "--output-device",
        ... if output_device$ = "" then "default" else output_device$ fi,
        ... "--sr", fixed$ (sample_rate, 0), "--out", chkFile$
    if fileReadable (chkFile$)
        writeInfoLine: "Groove Memory Delay " + version$ + " - audio check" + newline$ + newline$
            ... + readFile$ (chkFile$)
    else
        writeInfoLine: "The audio check produced no report - is sounddevice / PortAudio installed?"
    endif
    @cleanup
    exitScript: ""
endif

# ============================================================
# SELECTED SOUND (offline render: the live engine fed from the Sound)
# ============================================================
if isSel
    inWav$ = session$ + "/in.wav"
    outWav$ = session$ + "/out.wav"
    sumFile$ = session$ + "/summary.txt"
    argsFile$ = session$ + "/render_args.txt"
    selectObject: srcSound
    srcCh = Get number of channels
    tIn = Get total duration
    Save as 32-bit WAV file: inWav$
    writeFileLine: argsFile$, "# Groove Memory Delay render arguments"
    appendFileLine: argsFile$, "--input"
    appendFileLine: argsFile$, inWav$
    appendFileLine: argsFile$, "--output"
    appendFileLine: argsFile$, outWav$
    appendFileLine: argsFile$, "--summary"
    appendFileLine: argsFile$, sumFile$
    @writeCfgArgs: argsFile$
    appendFileLine: argsFile$, "#end"
    writeInfoLine: "Groove Memory Delay " + version$ + " - rendering (the source is played into the engine as a microphone) ..."
    nocheck runSubprocess: python$, pyScript$, "render", "--args-file", argsFile$
    if fileReadable (sumFile$) and not fileReadable (outWav$)
        rErr$ = extractLine$ (newline$ + readFile$ (sumFile$), newline$ + "error=")
        if rErr$ <> ""
            @cleanup
            exitScript: "Groove Memory Delay: " + rErr$
        endif
    endif
    if not fileReadable (outWav$) or not fileReadable (sumFile$)
        @cleanup
        exitScript: "The render failed (no output from groove_memory_delay.py)." + newline$
            ... + "Test the engine in CMD:  python groove_memory_delay.py self-test"
    endif
    sm$ = newline$ + readFile$ (sumFile$)
    result = Read from file: outWav$
    Rename: srcName$ + "_groove"
    tOut = Get total duration
    evTable = Read Table from tab-separated file: session$ + "/events.tsv"
    nEv = Get number of rows
    hitTable = Read Table from tab-separated file: session$ + "/hits.tsv"
    nHit = Get number of rows
    occTable = Read Table from tab-separated file: session$ + "/occupancy.tsv"
    nOcc = Get number of rows
    @cleanup

    # ---- counts from the event log ----
    for f to 3
        famAcc[f] = 0
        famRej[f] = 0
    endfor
    nAcc = 0
    nLeak = 0
    for i to nEv
        selectObject: evTable
        fam = Get value: i, "family"
        acc = Get value: i, "accepted"
        if acc = 1
            nAcc += 1
            if fam >= 0
                famAcc[fam + 1] += 1
            endif
        elsif fam >= 0
            famRej[fam + 1] += 1
        endif
    endfor
    @sumLine: sm$, "seed"
    seedUsed$ = sumLine.v$
    @sumLine: sm$, "peak"
    peak = number (sumLine.v$)
    @sumLine: sm$, "end_reason"
    endReason$ = sumLine.v$
    @sumLine: sm$, "memory_final"
    memFinal$ = sumLine.v$
    @sumLine: sm$, "hits_sounded"
    hSnd$ = sumLine.v$
    @sumLine: sm$, "hits_programmed"
    hPrg$ = sumLine.v$
    @sumLine: sm$, "silent_by"
    silBy$ = sumLine.v$
    @sumLine: sm$, "latency_ms_mean"
    latM$ = sumLine.v$
    @sumLine: sm$, "latency_ms_max"
    latX$ = sumLine.v$
    @sumLine: sm$, "wait_ms_mean"
    waitM$ = sumLine.v$
    @sumLine: sm$, "limiter_min_db"
    limDb$ = sumLine.v$
    @sumLine: sm$, "clipped"
    clipped$ = sumLine.v$
    @sumLine: sm$, "cycles"
    cycles$ = sumLine.v$
    @sumLine: sm$, "mutations"
    nMut$ = sumLine.v$
    @sumLine: sm$, "redraws"
    nRed$ = sumLine.v$
    @sumLine: sm$, "seconds"
    secs$ = sumLine.v$
    @sumLine: sm$, "bounds_hz"
    bounds$ = sumLine.v$

    # ---- report ----
    writeInfoLine: "Groove Memory Delay " + version$ + "   (offline: the source fed to the engine as a microphone, causally)"
    appendInfoLine: "Settings: ", settingsLine$
    appendInfoLine: "Source: ", srcName$, "  (", fixed$ (tIn, 2), " s, ", srcCh, " channel(s), mixed to mono)"
    appendInfoLine: "Result: ", srcName$, "_groove  (", fixed$ (tOut, 2), " s, stereo) - ",
        ... outName$[offline_duration], ": ", endReason$
    appendInfoLine: "EVENTS: ", nEv, " detected, ", nAcc, " stored (Low ", famAcc[1], ", Mid ", famAcc[2],
        ... ", High ", famAcc[3], ")  -  classification ", classWord$[classification],
        ... if bounds$ <> "" then " (final boundaries " + bounds$ + " Hz)" else "" fi
    appendInfoLine: "  availability after the onset: mean ", latM$, " ms, max ", latX$,
        ... if couple_capture_to_playback then " ms (the event must be complete: Played_event_ms + Pre_onset_ms at most)"
        ... else " ms (the event must be complete: its ending pause, or Max_event_ms)" fi
    appendInfoLine: "  wait from availability to the first rhythmic use: mean ", waitM$, " ms"
    appendInfoLine: "MEMORY: ", memName$[memory_mode], ", capacity ", memory_capacity,
        ... " per family", if segmentation = 5 then " (micro; gestures and phrases: own smaller memories)" else "" fi, "; at the end Low / Mid / High = ", replace$ (memFinal$, ",", " / ", 0)
    appendInfoLine: "GROOVE: cycles (steps) ", replace$ (cycles$, ",", " / ", 0), "; ", hPrg$,
        ... " programmed hits, ", hSnd$, " sounded; silent: ", if silBy$ = "" then "none" else silBy$ fi
    appendInfoLine: "  rhythmic evolution: ", nRed$, " steps redrawn, ", nMut$, " mutations"
    appendInfoLine: "OUTPUT: peak ", fixed$ (peak, 3), ", limiter max reduction ", limDb$,
        ... " dB, clipped samples ", clipped$, "   |   seed ", seedUsed$, "   |   engine ", secs$, " s"
    # v0.2 diagnostics (quantities that support listening, they do not replace it)
    @sumLine: sm$, "captured_ms"
    capMs$ = replace$ (sumLine.v$, "|", " / ", 0)
    @sumLine: sm$, "played_ms"
    plyMs$ = replace$ (sumLine.v$, "|", " / ", 0)
    @sumLine: sm$, "polyphony_mean"
    poly$ = sumLine.v$
    @sumLine: sm$, "scale_dist"
    scl$ = replace$ (sumLine.v$, ",", " / ", 0)
    @sumLine: sm$, "detect_latency_ms_mean"
    detL$ = sumLine.v$
    @sumLine: sm$, "internal_onsets_mean"
    inOn$ = sumLine.v$
    @sumLine: sm$, "hybrid_dropped"
    hDrop$ = replace$ (sumLine.v$, ",", " / ", 0)
    @sumLine: sm$, "memory_mb_max"
    memMb$ = sumLine.v$
    @sumLine: sm$, "rejected_by"
    rejBy$ = sumLine.v$
    @sumLine: sm$, "routed_hits"
    routed$ = sumLine.v$
    appendInfoLine: "CAPTURE / PLAYBACK: ", captureLine$
    appendInfoLine: "  captured ms (min / median / mean / max): ", if capMs$ = "" then "-" else capMs$ fi,
        ... "   |   played ms: ", if plyMs$ = "" then "-" else plyMs$ fi
    appendInfoLine: "  time scales stored (micro / syllabic / gestural / phrasal): ", scl$,
        ... "   |   internal onsets per event (mean) ", inOn$,
        ... if segmentation = 5 then "   |   hybrid duplicates not stored (gesture / phrase) " + hDrop$ else "" fi
    appendInfoLine: "  mean polyphony ", poly$, "   |   onset detected ", detL$,
        ... " ms after the onset, the event complete later (above)   |   memory audio peak ", memMb$, " MB",
        ... "   |   rejected: ", if rejBy$ = "" then "none" else rejBy$ fi,
        ... if family_routing = 2 then "   |   positions lent to families without positions: " + routed$ else "" fi
    @sumLine: sm$, "saved_log"
    appendInfoLine: if sumLine.v$ <> "" then "LOG: " + sumLine.v$ + "_events.tsv / _hits.tsv / _memory.tsv / _occupancy.tsv"
        ... else "LOG: not saved (Advanced 4/4: Save_event_log)" fi
    appendInfoLine: "No processing of the events: no pitch shift, no time stretch, no filter - cut, envelope, level only."

    # ---- figure ----
    if draw_visualization
        Erase all
        @label: srcName$
        vizName$ = label.s$
        # title
        Font size: 13
        Select inner viewport: 0.6, 7.7, 0.02, 0.55
        Axes: 0, 1, 0, 1
        Colour: "{0.20, 0.20, 0.30}"
        Text: 0.5, "centre", 0.72, "half", "##Groove Memory Delay " + version$ + "##  -  " + vizName$
        Font size: 7
        Select inner viewport: 0.6, 7.7, 0.02, 0.55
        Axes: 0, 1, 0, 1
        Colour: "{0.35, 0.35, 0.50}"
        @label: settingsLine$
        Text: 0.5, "centre", 0.2, "half", label.s$ + "   |   seed " + seedUsed$

        # ---- A: the source and its detected events ----
        selectObject: srcSound
        mx = Get maximum: 0, 0, "None"
        mn = Get minimum: 0, 0, "None"
        rgIn = max (abs (mx), abs (mn), 1e-6) * 1.08
        visIn = min (tIn, tOut)
        Font size: 7
        Select inner viewport: 0.6, 7.7, 0.95, 2.05
        Axes: 0, tOut, -rgIn, rgIn
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, tOut, -rgIn, rgIn
        if visIn > 0.001
            Font size: 7
            Select inner viewport: 0.6, 0.6 + 7.1 * visIn / tOut, 0.95, 2.05
            selectObject: srcSound
            srcStart = Get start time
            Colour: "{0.55, 0.55, 0.55}"
            Draw: srcStart, srcStart + visIn, -rgIn, rgIn, "no", "curve"
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, 0.95, 2.05
        Axes: 0, tOut, -rgIn, rgIn
        for i to nEv
            selectObject: evTable
            on = Get value: i, "onset_s"
            fam = Get value: i, "family"
            acc = Get value: i, "accepted"
            if on <> undefined and on <= tOut
                if acc = 1 and fam >= 0
                    @famColour: fam + 1, 1
                    Colour: famColour.c$
                    Line width: 1.2
                    Draw line: on, -rgIn, on, rgIn
                else
                    Colour: "{0.70, 0.70, 0.72}"
                    Line width: 1
                    Dotted line
                    Draw line: on, -rgIn, on, rgIn
                    Solid line
                endif
            endif
        endfor
        Line width: 1
        Font size: 7
        Select inner viewport: 0.6, 7.7, 0.95, 2.05
        Axes: 0, tOut, -rgIn, rgIn
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Text top: "no", "##Source and detected events## - colour = family of a stored event (red Low, blue Mid, green High); dotted grey = not stored"
        Font size: 7
        Select inner viewport: 0.6, 7.7, 0.95, 2.05
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Source"

        # ---- B: memory occupancy ----
        # v0.2: the y range covers what was held (Hybrid: all time scales together)
        capMax = max (memory_capacity, 1)
        if nOcc > 0
            selectObject: occTable
            for i to nOcc
                for f to 3
                    colNm$ = if f = 1 then "n_low" else if f = 2 then "n_mid" else "n_high" fi fi
                    y = Get value: i, colNm$
                    if y <> undefined
                        capMax = max (capMax, y)
                    endif
                endfor
            endfor
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, 2.45, 3.45
        Axes: 0, tOut, 0, capMax * 1.08
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, tOut, 0, capMax * 1.08
        for f to 3
            Font size: 7
            Select inner viewport: 0.6, 7.7, 2.45, 3.45
            Axes: 0, tOut, 0, capMax * 1.08
            @famColour: f, 1
            Colour: famColour.c$
            Line width: 1.5
            colNm$ = if f = 1 then "n_low" else if f = 2 then "n_mid" else "n_high" fi fi
            selectObject: occTable
            if nOcc > 1
                px = Get value: 1, "t_s"
                py = Get value: 1, colNm$
                for i from 2 to nOcc
                    x = Get value: i, "t_s"
                    y = Get value: i, colNm$
                    if x <= tOut
                        Draw line: px, py, x, py
                        if y <> py
                            Draw line: x, py, x, y
                        endif
                    endif
                    px = x
                    py = y
                endfor
            endif
        endfor
        Line width: 1
        # persistence (from the hits: the gain the scheduler applied)
        if nHit > 1
            Font size: 7
            Select inner viewport: 0.6, 7.7, 2.45, 3.45
            Axes: 0, tOut, 0, 1.08
            Colour: "{0.25, 0.25, 0.35}"
            Dashed line
            selectObject: hitTable
            px = Get value: 1, "onset_s"
            py = Get value: 1, "persistence"
            for i from 2 to nHit
                x = Get value: i, "onset_s"
                y = Get value: i, "persistence"
                if x > px and x <= tOut
                    Draw line: px, py, x, y
                    px = x
                    py = y
                endif
            endfor
            Solid line
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, 2.45, 3.45
        Axes: 0, tOut, 0, capMax * 1.08
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Marks left every: 1, max (1, round (capMax / 4)), "yes", "yes", "no"
        Text top: "no", "##Memory## - events held per family (" + memName$[memory_mode] + ", capacity "
            ... + string$ (memory_capacity) + if segmentation = 5 then " micro; gestures and phrases counted with them" else "" fi
            ... + ");  dashed = persistence gain 0 ... 1"
        Font size: 7
        Select inner viewport: 0.6, 7.7, 2.45, 3.45
        Axes: 0, 1, 0, 1
        Text special: -0.052, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Memory"

        # ---- C: the groove (every programmed hit) ----
        nchV = if stereo_groove then 2 else 1 fi
        Font size: 7
        Select inner viewport: 0.6, 7.7, 3.85, 5.25
        Axes: 0, tOut, 0, 3 * nchV
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, tOut, 0, 3 * nchV
        for i to nHit
            selectObject: hitTable
            x = Get value: i, "onset_s"
            if x <> undefined and x <= tOut
                fam = Get value: i, "family"
                ch = Get value: i, "channel"
                snd = Get value: i, "sounded"
                vel = Get value: i, "velocity"
                yb = (2 - fam) * nchV + (nchV - 1 - ch)
                if snd = 1
                    # v0.2: the played length as a strip from the onset, the
                    # velocity as the height of the attack mark
                    pl = Get value: i, "played_ms"
                    @famColour: fam + 1, 0.30
                    Paint rectangle: famColour.c$, x, min (tOut, x + max (pl / 1000, 0.002 * tOut)), yb + 0.10, yb + 0.30
                    @famColour: fam + 1, 0.35 + 0.65 * vel
                    Paint rectangle: famColour.c$, x, x + 0.004 * tOut, yb + 0.12, yb + 0.12 + 0.76 * vel
                else
                    Paint rectangle: "{0.72, 0.72, 0.75}", x, x + 0.002 * tOut, yb + 0.40, yb + 0.60
                endif
            endif
        endfor
        Font size: 7
        Select inner viewport: 0.6, 7.7, 3.85, 5.25
        Axes: 0, tOut, 0, 3 * nchV
        Colour: "{0.82, 0.82, 0.85}"
        for f to 2
            Draw line: 0, f * nchV, tOut, f * nchV
        endfor
        for f to 3
            @famColour: f, 1
            Colour: famColour.c$
            Text: -0.004 * tOut, "right", (3 - f) * nchV + nchV / 2, "half", famName$[f]
                ... + if nchV = 2 then " L/R" else "" fi
        endfor
        Font size: 7
        Select inner viewport: 0.6, 7.7, 3.85, 5.25
        Axes: 0, tOut, 0, 3 * nchV
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Text top: "no", "##Groove## - every programmed position: bar = sounded (height = velocity), pale strip = its played length; grey = silent (empty pool, decayed, thinned, polyphony)"

        # ---- D: output ----
        selectObject: result
        mx = Get maximum: 0, 0, "None"
        mn = Get minimum: 0, 0, "None"
        rgOut = max (abs (mx), abs (mn), 1e-6) * 1.08
        Font size: 7
        Select inner viewport: 0.6, 7.7, 5.65, 6.85
        Axes: 0, tOut, -rgOut, rgOut
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, tOut, -rgOut, rgOut
        Font size: 7
        Select inner viewport: 0.6, 7.7, 5.65, 6.85
        selectObject: result
        Colour: "{0.35, 0.35, 0.50}"
        Draw: 0, 0, -rgOut, rgOut, "no", "curve"
        Font size: 7
        Select inner viewport: 0.6, 7.7, 5.65, 6.85
        Axes: 0, tOut, 0, 1
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        tick = 10
        if tOut <= 12
            tick = 1
        elsif tOut <= 30
            tick = 2
        elsif tOut <= 70
            tick = 5
        elsif tOut > 400
            tick = 60
        elsif tOut > 160
            tick = 20
        endif
        Marks bottom every: 1, tick, "yes", "yes", "no"
        Text bottom: "yes", "Time (s) - the source timeline (the result starts with the source)"
        Text top: "no", "##Output## (stereo: left above, right below)"
        Font size: 7
        Select inner viewport: 0.6, 7.7, 5.65, 6.85
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Output"

        # ---- summary ----
        Font size: 7
        Select inner viewport: 0.6, 7.7, 7.45, 8.45
        Axes: 0, 1, 0, 1
        Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
        Colour: "{0.20, 0.20, 0.30}"
        @label: captureLine$
        Text: 0.01, "left", 0.88, "half", "##Capture## " + label.s$
        Text: 0.01, "left", 0.66, "half", "##Durations## (min / median / mean / max) captured " + capMs$ + " ms, played " + plyMs$
            ... + " ms   |   scales " + scl$ + "   |   polyphony " + poly$
        Text: 0.01, "left", 0.44, "half", "##Events## " + string$ (nEv) + " detected, " + string$ (nAcc)
            ... + " stored (Low " + string$ (famAcc[1]) + " / Mid " + string$ (famAcc[2]) + " / High "
            ... + string$ (famAcc[3]) + ")   |   available " + latM$ + " ms after the onset (mean), first used "
            ... + waitM$ + " ms later"
        Text: 0.01, "left", 0.27, "half", "##Groove## " + hPrg$ + " programmed, " + hSnd$ + " sounded   |   cycles "
            ... + replace$ (cycles$, ",", " / ", 0) + " steps   |   " + nRed$ + " redrawn, " + nMut$ + " mutations   |   memory at the end "
            ... + replace$ (memFinal$, ",", " / ", 0)
        @label: endReason$
        Text: 0.01, "left", 0.10, "half", "##Output## " + fixed$ (tIn, 2) + " s -> " + fixed$ (tOut, 2) + " s ("
            ... + outName$[offline_duration] + ": " + label.s$ + ")   |   peak " + fixed$ (peak, 3)
            ... + ", limiter " + limDb$ + " dB, clipped " + clipped$
        Font size: 7
        Select inner viewport: 0.6, 7.7, 7.45, 8.45
        Axes: 0, 1, 0, 1
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Select outer viewport: 0, 8, 0, 8.65
    endif
    removeObject: evTable, hitTable, occTable
    if save_performance > 1
        @importSaved: sm$, "offline"
        appendInfoLine: ""
        appendInfoLine: importSaved.report$
    endif
    selectObject: result
    if play_result
        Play
    endif
    exitScript: ""
endif

# ============================================================
# LIVE (persistent engine, Demo window)
# ============================================================
headless = environment$ ("AUDIOTOOLS_GMD_HEADLESS") = "1"
simulate$ = environment$ ("AUDIOTOOLS_GMD_SIMULATE")
argsFile$ = session$ + "/engine_args.txt"
writeFileLine: argsFile$, "# Groove Memory Delay engine arguments"
appendFileLine: argsFile$, "--session"
appendFileLine: argsFile$, session$
appendFileLine: argsFile$, "--device"
appendFileLine: argsFile$, if input_device$ = "" then "default" else input_device$ fi
appendFileLine: argsFile$, "--output-device"
appendFileLine: argsFile$, if output_device$ = "" then "default" else output_device$ fi
appendFileLine: argsFile$, "--sr"
appendFileLine: argsFile$, fixed$ (sample_rate, 0)
appendFileLine: argsFile$, "--session-minutes"
appendFileLine: argsFile$, fixed$ (session_minutes, 2)
appendFileLine: argsFile$, "--gate-mode"
appendFileLine: argsFile$, if feedback_protection = 2 then "adaptive" else "off" fi
appendFileLine: argsFile$, "--calib-burst"
appendFileLine: argsFile$, string$ (calibration_sound and feedback_protection = 2)
appendFileLine: argsFile$, "--wait-start"
appendFileLine: argsFile$, "1"
if simulate$ <> ""
    # tests without audio hardware: a WAV file plays the microphone
    appendFileLine: argsFile$, "--simulate"
    appendFileLine: argsFile$, simulate$
    appendFileLine: argsFile$, "--sim-speed"
    appendFileLine: argsFile$, if environment$ ("AUDIOTOOLS_GMD_SIM_SPEED") = "" then "1" else environment$ ("AUDIOTOOLS_GMD_SIM_SPEED") fi
    appendFileLine: argsFile$, "--sim-seconds"
    appendFileLine: argsFile$, if environment$ ("AUDIOTOOLS_GMD_SIM_SECONDS") = "" then "0" else environment$ ("AUDIOTOOLS_GMD_SIM_SECONDS") fi
endif
@writeCfgArgs: argsFile$
appendFileLine: argsFile$, "#end"
runSubprocess: python$, pyScript$, "launch", "--args-file", argsFile$

statusFile$ = session$ + "/status.txt"
stopFile$ = session$ + "/stop.request"
startFile$ = session$ + "/start.request"
freezeFile$ = session$ + "/freeze.request"
clearFile$ = session$ + "/clear.request"
startSent = 0
aliveFile$ = session$ + "/praat_alive.txt"
t0 = clock ()
lastBeat = -10
running = 1
stopSent = 0
tStop = 0
everGot = 0
lastGood = t0
lastMsg$ = ""
tChange = t0
stopNote$ = ""
engineState$ = "starting"
st$ = newline$ + "state=starting" + newline$
lastFrame$ = ""
lastDraw = -10
livePhase$ = ""
drawEvery = 0.25
while running
    sleep (0.05)
    now = clock ()
    if now - lastBeat >= 1
        nocheck writeFileLine: aliveFile$, fixed$ (now - t0, 2)
        lastBeat = now
    endif
    got = 0
    @safeRead: statusFile$
    if safeRead.ok
        raw$ = newline$ + safeRead.text$
        if index (raw$, newline$ + "state=") > 0 and index (raw$, newline$ + "end=1") > 0
            st$ = raw$
            got = 1
        endif
    endif
    if got
        everGot = 1
        lastGood = now
        engineState$ = extractLine$ (st$, newline$ + "state=")
        msgNow$ = extractLine$ (st$, newline$ + "message=")
        if msgNow$ <> lastMsg$
            lastMsg$ = msgNow$
            tChange = now
        endif
        if engineState$ = "stopped" or engineState$ = "error"
            running = 0
        elsif engineState$ = "starting" and now - tChange > 60
            engineState$ = "error"
            stopNote$ = "the engine start-up stalled for 60 s (" + msgNow$ + ")"
            nocheck writeFileLine: stopFile$, "stop"
            running = 0
        endif
    elsif everGot and now - lastGood > 30
        engineState$ = "error"
        stopNote$ = "the engine status could not be read for 30 s"
        nocheck writeFileLine: stopFile$, "stop"
        running = 0
    elsif not everGot and now - t0 > 20
        engineState$ = "error"
        stopNote$ = "the engine process never ran (no status file after 20 s)"
        nocheck writeFileLine: stopFile$, "stop"
        running = 0
    endif
    if stopSent and running and now - tStop > 15
        stopNote$ = "the engine did not confirm the stop within 15 s"
        running = 0
    endif
    livePhase$ = extractLine$ (st$, newline$ + "live_phase=")
    if headless and livePhase$ = "armed" and not startSent
        nocheck writeFileLine: startFile$, "start"
        startSent = 1
    endif
    if not headless
        # input first, then (at most every drawEvery s) the picture, then input
        # again: a slow redraw must never make STOP / FREEZE / CLEAR unreachable
        @pollInput
        frame$ = replace_regex$ (st$, "heartbeat=[^" + newline$ + "]*", "", 0) + string$ (stopSent)
        if frame$ <> lastFrame$ and (clock () - lastDraw >= drawEvery or not running or stopSent)
            tDraw0 = clock ()
            @drawLive: stopSent and running
            lastFrame$ = frame$
            lastDraw = clock ()
            # the redraw may take at most a fifth of the time
            drawEvery = max (0.25, min (2, 5 * (lastDraw - tDraw0)))
            @pollInput
        else
            demoShow ()
        endif
    endif
endwhile

sm$ = ""
@safeRead: session$ + "/summary.txt"
if safeRead.ok
    sm$ = newline$ + safeRead.text$
endif
err$ = ""
if engineState$ = "error"
    @safeRead: session$ + "/engine_stderr.txt"
    if safeRead.ok
        err$ = safeRead.text$
    endif
endif
@cleanup
if stopNote$ <> ""
    st$ = st$ + newline$ + "message=" + stopNote$ + newline$
endif
if not headless
    @drawLive: 0
endif
savedReport$ = ""
if save_performance > 1
    @importSaved: sm$, "live"
    savedReport$ = importSaved.report$
    if savedReport$ = ""
        savedReport$ = "SAVE PERFORMANCE: nothing was saved (" + if extractLine$ (sm$, newline$ + "start=") = "pressed"
            ... then "see save_error" else "START was never pressed" fi + ")" + newline$
    endif
endif
final$ = "Groove Memory Delay " + version$ + " - " + if engineState$ = "error" then "STOPPED - ERROR" else "STOPPED" fi
    ... + newline$ + "Settings: " + settingsLine$ + newline$ + "Capture / playback: " + captureLine$ + newline$
    ... + savedReport$ + extractLine$ (st$, newline$ + "message=") + newline$ + cleanupReport$ + newline$ + newline$
final$ = final$ + sm$
if err$ <> ""
    if length (err$) > 1500
        err$ = "..." + right$ (err$, 1500)
    endif
    final$ = final$ + newline$ + "Python engine error output:" + newline$ + err$
endif
writeInfoLine: final$
