# ============================================================
# Praat AudioTools - Live_7_Random.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 2.0 (2026-12-01)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Live_7 with RANDOM PRESET selection (NOT random parameters).
# Record -> Scale -> Trim -> choose ONE of six existing presets ->
# run the ORIGINAL Polyphonic Improviser v2.7 -> Play.
#
# Installation:
#   Vector Chain/Live_7_Random.praat
# Original engine remains unchanged:
#   Time & Granular/Polyphonic_Improviser.praat
#
# Each preset keeps all its original values: chunks, voices, speeds,
# panning, BPM, mode, entry delays and the engine's 40% overlap.
# Only the choice among the six NON-Custom presets is randomized.
# The engine also independently shuffles each voice's chunk order.
#
# Random_seed = 0: new selection on each run.
# Random_seed > 0: same preset and shuffle seed on repeated runs.
# The exact audio additionally requires the same input recording.
# Works within the current Praat instance, like Live_6 and Live_7.
# Processing is synchronous; playback starts after computation.
# ============================================================

form Live Recording - Composition 7 Random Preset Settings
    positive Recording_time_seconds 5.0
    comment 0 = draw a new preset each time; a positive seed reproduces the choice
    integer Random_seed 0
endform

if random_seed < 0
    exitScript: "Random_seed must be zero or positive."
endif

# ============================================================
# PART 0: FIND THE INSTALLED PROCESSOR (before recording)
# ============================================================

# Same discovery method as Live_6: Praat preferences first, then a
# sibling directory relative to this Vector Chain script. The explicit
# Windows 6.x plugin location is the final fallback (Praat 7 may keep
# preferences elsewhere, so preferencesDirectory$ alone is insufficient).
preferencesDir$ = preferencesDirectory$
pluginPath$ = preferencesDir$ + "/plugin_AudioTools/"
path_processor$ = pluginPath$ + "Time & Granular/Polyphonic_Improviser.praat"

if not fileReadable(path_processor$)
    path_processor$ = defaultDirectory$ + "/../Time & Granular/Polyphonic_Improviser.praat"
endif
if not fileReadable(path_processor$)
    path_processor$ = "C:/Users/User/Praat/plugin_AudioTools/Time & Granular/Polyphonic_Improviser.praat"
endif

# Normalise Windows path separators, following Live_6.
path_processor$ = replace_regex$(path_processor$, "\\", "/", 0)

if not fileReadable(path_processor$)
    exitScript: "Cannot find Polyphonic_Improviser.praat in Time & Granular. Expected: C:/Users/User/Praat/plugin_AudioTools/Time & Granular/Polyphonic_Improviser.praat"
endif

# ============================================================
# PART 1: RECORDING & PREPARATION (same as Live_6)
# ============================================================

Record Sound (fixed time): "Microphone", 1.0, 0.5, "44100", recording_time_seconds
recorded = selected("Sound")
Rename: "Recording_raw"

Scale peak: 0.99
Trim silences: 0.08, "yes", 100, 0, -35, 0.1, 0.05, "no", "Trim"
trimmed = selected("Sound")
Rename: "Recording"

selectObject: recorded
Remove

selectObject: trimmed
initial_sound = selected("Sound")
initial_name$ = selected$("Sound")
initial_duration = Get total duration

if initial_duration < 1.0
    exitScript: "The trimmed recording is shorter than 1 second. Polyphonic Improviser needs at least 1 second."
endif

# ============================================================
# PART 2: SELECT ONE OF THE ORIGINAL PRESETS
# ============================================================

# Seed the two choices reproducibly: preset index and engine shuffle seed.
# The engine re-seeds its own RNG when runScript is called, and resets it
# after processing. The source sound is NEVER randomized or regenerated.
if random_seed = 0
    liveSeed = randomInteger(1, 999999999)
else
    liveSeed = random_seed
endif
random_initializeWithSeedUnsafelyButPredictably (liveSeed)

# Non-Custom options are 2..7 in the original processor's form.
presetIndex = randomInteger(2, 7)
processorSeed = randomInteger(1, 999999999)

if presetIndex = 2
    presetArg$ = "Slow Canon      (tape, octave drop, 4-bar entries)"
    presetLabel$ = "Slow Canon"
elsif presetIndex = 3
    presetArg$ = "Dense Cluster   (tape, semitone cloud, short entries)"
    presetLabel$ = "Dense Cluster"
elsif presetIndex = 4
    presetArg$ = "Spectral Drift  (lengthen, subtle ratios, long entries)"
    presetLabel$ = "Spectral Drift"
elsif presetIndex = 5
    presetArg$ = "Rhythmic Echo   (tape, fifth+octave, beat-quantized)"
    presetLabel$ = "Rhythmic Echo"
elsif presetIndex = 6
    presetArg$ = "Mirror Scatter  (tape, inverse ratios, many chunks)"
    presetLabel$ = "Mirror Scatter"
else
    presetArg$ = "Microtonal Haze (lengthen, tiny ratios, 4 voices)"
    presetLabel$ = "Microtonal Haze"
endif

# No Custom mode, no advanced dialog, no companion engine needed.
# All 14 arguments retain the exact original v2.7 form order. The chosen
# preset overrides the placeholder parameters below inside the engine.
# draw_visualization=0 and play_output=0 avoid duplicate windows/playback.
# The original engine applies its own fixed 40% overlap and final fade.
selectObject: initial_sound
runScript: path_processor$, presetArg$, 12, 30.0, 3, "Tape speed  (pitch + time)", 1.00, 1.059, 0, 120.0, "Quarter note  (1 beat)", 3.0, 0, 0, processorSeed

sound_result = selected("Sound")
final_name$ = initial_name$ + "_Composition7_Random"
Rename: final_name$

# ============================================================
# PART 3: CLEANUP & FINISH (same pattern as Live_6)
# ============================================================

# The processor leaves the finished stereo Sound selected.
# Keep the original recording only until the processor succeeds.
nocheck removeObject: initial_sound

selectObject: sound_result
final_duration = Get total duration
final_channels = Get number of channels

appendInfoLine: ""
appendInfoLine: "=============================================="
appendInfoLine: "  LIVE 7 RANDOM PRESET COMPLETE"
appendInfoLine: "=============================================="
appendInfoLine: ""
appendInfoLine: "Recording time: ", recording_time_seconds, " seconds"
appendInfoLine: "Processor: Polyphonic Improviser v2.7 (original)"
appendInfoLine: "Preset: ", presetLabel$
appendInfoLine: "Random preset index: ", presetIndex, " (of 2..7)"
appendInfoLine: "Live seed: ", liveSeed
appendInfoLine: "Processor shuffle seed: ", processorSeed
appendInfoLine: "Output: ", final_name$
appendInfoLine: "Duration: ", fixed$(final_duration, 2), " s"
appendInfoLine: "Channels: ", final_channels
appendInfoLine: ""
appendInfoLine: "Playing..."

selectObject: sound_result
Play
