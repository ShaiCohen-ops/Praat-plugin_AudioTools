# ============================================================
# Praat AudioTools - Live 7
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Live recording + Polyphonic Improviser v2.7
#   Flow: Record -> Scale -> Trim -> Polyphonic Improviser -> Play
#
# Install this file in:
#   C:/Users/User/Praat/plugin_AudioTools/Vector Chain/Live_7.praat
#
# Processor stays installed in:
#   C:/Users/User/Praat/plugin_AudioTools/Time & Granular/Polyphonic_Improviser.praat
#
# Like Live_6, this calls the installed AudioTools script directly
# with runScript, in the CURRENT Praat instance. There are no worker
# files, external processes, WAV handoffs or further input dialogs.
# Processing runs automatically after recording; playback starts when
# processing has finished (runScript is synchronous, like Live_6).
#
# Preset is fixed here, as the 3-part configuration is in Live_6:
#   Dense Cluster (four voices / 24 chunks / short staggered entries).
# To use another processor preset, edit the presetArg$ line below.
# ============================================================

form Live Recording - Composition 7 Settings
    positive Recording_time_seconds 5.0
endform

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
# PART 2: POLYPHONIC IMPROVISER (AudioTools)
# ============================================================

# The non-Custom preset avoids the processor's advanced settings dialog.
# All 14 arguments match Polyphonic_Improviser v2.7 form order exactly.
# Preset overrides the generic chunk, voice and timing values below.
presetArg$ = "Dense Cluster   (tape, semitone cloud, short entries)"

# Prevent duplicate playback and Picture windows inside the processor;
# Live_7 performs the final playback after processing, like Live_6.
# draw_visualization=0, play_output=0; random_seed=0 (fresh each run).

runScript: path_processor$, presetArg$, 12, 30.0, 3, "Tape speed  (pitch + time)", 1.00, 1.059, 0, 120.0, "Quarter note  (1 beat)", 3.0, 0, 0, 0

sound_result = selected("Sound")
final_name$ = initial_name$ + "_Composition7"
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
appendInfoLine: "  LIVE 7 COMPOSITION COMPLETE"
appendInfoLine: "=============================================="
appendInfoLine: ""
appendInfoLine: "Recording time: ", recording_time_seconds, " seconds"
appendInfoLine: "Processor: Polyphonic Improviser v2.7"
appendInfoLine: "Preset: Dense Cluster"
appendInfoLine: "Output: ", final_name$
appendInfoLine: "Duration: ", fixed$(final_duration, 2), " s"
appendInfoLine: "Channels: ", final_channels
appendInfoLine: ""
appendInfoLine: "Playing..."

selectObject: sound_result
Play
