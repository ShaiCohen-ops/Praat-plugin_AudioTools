# ============================================================
# Praat AudioTools Plugin
# Script:      Bolero_Delay_Machine.praat
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     0.9.0 (2026) - temporal organisation (onset quantization) and duration-aware
#              offline composition
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   A delay with an imposed form, after the technique of Ravel's Bolero.
#   Structure "Loop" (default): recording never stops; the input is cut
#   into blocks of Range_s (default 60 s); every block is played by
#   Repetitions (default 6) in turn, repetition k starting Range_s + (k-1)
#   x Interval_s after the block began.  "Block": one block recorded once,
#   then repeated.  "Continuous delay": repetition k sounds the live stream
#   k x Interval_s later.  The sound is NOT processed: every repetition is
#   the recording itself; only its level grows from the first repetition to
#   the last (R1 at First_repetition_dB, then Crescendo_dB up to the last
#   repetition, 12 dB by default - the opposite of an echo).
#
#   The form is fixed; what passes through it is not.  The memory is cut
#   into cells (0.5 s).  When a cell reaches a repetition, a SELECTION
#   decides at that moment, from what the memory holds at that moment,
#   whether it sounds in that repetition:
#     Arbitrary (chance) ............. a seeded coin, more likely in later
#                                      repetitions (0.40 ... 0.90)
#     Rules (predefined principles) .. one principle per repetition, judged
#                                      against the CURRENT memory: presence,
#                                      loud, bright, dark, attack, sustain
#     Undercurrent (hidden sub-
#       composition) ................. an ostinato mask read in canon AND a
#                                      rule; which rule a repetition obeys
#                                      drifts underground (one swap every
#                                      Undercurrent_period_s)
#     No selection ................... a plain multi-tap delay
#
# Sources:
#   Live - microphone          persistent engine (bolero_delay.py serve),
#                              Demo window: the memory and one lane per
#                              repetition, STOP button (Esc / S)
#   Selected Sound (offline)   one Sound -> stereo result, decisions drawn
#                              in the Picture window, result played
#   List audio devices
#   Check audio                tone on the output, 3 s input level, playback
#                              (the devices and rate of the live session)
#   Without Praat, from CMD:   python bolero_delay.py run --interval 10
#
# Pipeline:
#   Praat -> args file -> Python (launch | render) -> status.txt / WAV +
#   decisions.tsv -> Praat display.  Same session / heartbeat / cleanup
#   protocol as AudioTools_CallResponse.praat.
#
# Changelog v0.9.0 - temporal organisation, duration-aware offline (from v0.8.1):
#   QUANTIZATION (new main-form field, Loop / Block, any process and any
#     selection; Off by default = v0.8.1 unchanged): the ONSET of every
#     return moves toward a grid - its length, speed, material, repetition,
#     gains and routing do not.  Shared Grid (one grid), Independent Grids
#     (G(k) = base x ratio^(k-1)), Custom Grids (one interval per
#     repetition, the count is checked).  Grid phase Aligned / Distributed /
#     Seeded, direction Forward / Nearest, partial strength t + a (q - t).
#     Never before the block is recorded, never before a Responsive
#     release; Nearest that would go too early takes the next legal grid
#     position (reported).  Dynamic strength: Static, Crystallization,
#     Dissolution, Arch, Competing Trajectories (odd / even repetitions in
#     opposite directions), raised cosine on its own transition.
#     Continuous delay + quantization: refused (no read-position jumps).
#   OFFLINE COMPOSITION (Selected Sound): the source is recorded until it
#     ends - no artificial zero blocks; a final block shorter than Range_s
#     is a valid block.  Output duration: Natural Completion (default: the
#     render ends when the memory is exhausted), Match Source, Fit to
#     Target Duration (the spacing is scaled - never the sound), Fixed
#     Duration (a conflict asks: allow completion or truncate).  Process
#     timing Absolute / Relative to Source (default) / Relative to Planned
#     Output scales Temporal Convergence and the quantization trajectory
#     (their proportions kept).  Leading / trailing ENGINE silence trimmed
#     by event boundaries (not by level) - identical cuts for the result,
#     the saved mix and the saved repetitions.  The plan is shown in the
#     Info window before the render.
#   PRESETS: six new compositional presets (Polytemporal Memory ...
#     Responsive Polytemporality); the six earlier ones are unchanged (no
#     quantization).  FIGURE: nominal and actual onsets, displacement, grids,
#     the long-term trajectories, source progress and memory tail.
#
# Changelog v0.8.1 - review fixes (from v0.8.0):
#   Import of saved files: each field of "path|channels|bytes|seconds|ok"
#     is cut out before it is converted (the size limit now reads the real
#     size); an unreadable report line is said so and nothing is imported.
#   Recorder: only the writer thread closes and renames its files.  If the
#     disk does not respond within the stop timeout, nothing is closed under
#     it: the files stay *.wav.part, the error is reported, and the writer
#     names them *_INCOMPLETE.wav if it finishes later.
#   Offline render and export are streamed block by block (result file,
#     mix and repetition files): a long render no longer sits in memory.
#   Offline figure, discrete routing: one strip per output channel in its
#     repetition's colour ("out k = Rk"), no "stereo" caption.
#   Self-test: the front-end is found under any Bolero_Delay_Machine*.praat
#     name (e.g. a downloaded "(3)" copy; the one with the engine's version
#     first; BOLERO_PRAAT=<path> to name it).
#
# Changelog v0.8.0 - compositional memory and multichannel (from v0.7.0):
#   The recorded sound stays the material: the new processes change WHEN
#   and WHETHER it returns, and WHERE - never its pitch, spectrum or speed.
#   Four independent choices:
#     Playback preset      = how the repetitions are selected and balanced
#     Compositional_process = how memory and time develop (main form)
#     Output_routing        = where the repetitions are heard (main form)
#     Save_performance      = what is kept afterwards (Advanced Settings)
#   With Standard / Stereo / Off the engine reproduces v0.7.0 sample for
#   sample (60 offline renders compared).
#   COMPOSITIONAL PROCESS (its own small dialog, only its own controls)
#     Forgetting - every cell draws one reproducible number from the seed;
#       R1 remembers everything, by the last repetition Memory_retention_
#       percent remains (Forgetting_rate shapes the path).  A forgotten cell
#       is absent for every later repetition - no selection rule brings it
#       back, the ring wrap-around cannot revive it (absolute cell index);
#       what remains sounds unchanged (absence, not fading).
#     Temporal Convergence - (Loop / Block) every return of a block is one
#       complete event; the spacing between successive returns follows
#       Interval_s -> Target_interval_s over Transition_duration_s
#       (Converge, Diverge, or Converge - Diverge = there and back).  Only
#       the start moves: each return plays its block at the original
#       sample rate, whole.  Overlapping returns of one repetition are
#       allowed (both complete).  Where a return is cut (its successor
#       does not follow seamlessly) a 10 ms fade replaces the click.
#     Responsive Memory - (Loop / Block) a due return WAITS for the
#       performer: 'Release in silence' or 'Answer a new gesture';
#       Maximum_wait_s bounds every wait; releases at least 0.5 s apart, one
#       gesture releases one memory, Rk always before Rk+1.  Activity: 10 ms
#       levels of the memory (= the protected microphone) seen 0.4 s late,
#       threshold with 6 dB hysteresis and 0.3 s hold.  Live it needs the
#       leakage protection, and a frame counts only if it is 15 dB above what
#       the engine's own output + the calibrated coupling explain.
#     Continuous delay + Temporal / Responsive: refused (would need time
#       stretching).
#   OUTPUT ROUTING
#     Discrete multichannel: repetition k -> output channel k, unpanned.
#       Offline: an n-channel result.  Live: the device must offer n channels
#       (checked before the start, never folded to stereo) and ONLY with
#       Feedback_protection Off - the leakage protection is calibrated and
#       validated for two loudspeakers, not for n; with it, refused.
#   SAVE PERFORMANCE (Advanced; default Off = no recorder, no file)
#     Stereo Mix = the engine's real output (after density and limiter; the
#     ELECTRONIC part only); Separate Repetitions = one mono channel per
#     repetition (R1 = channel 1 ...), before panning and limiter, on the
#     same timeline.  Recording starts at START (never calibration / READY),
#     is streamed to disk by a writer thread through a bounded queue (the
#     audio callback never touches the disk), finalised on STOP, Block
#     completion or shutdown; a failed file is named _INCOMPLETE; nothing is
#     overwritten; folder outside the session (default Documents/
#     Bolero_Recordings); a .json describes channels, timeline and settings
#     (+ _events.csv for scheduled returns).  After STOP the files are read
#     into Praat (Bolero_Mix, Bolero_Repetitions) unless larger than 600 MB.
#
# Changelog v0.7.0 - playback presets (from v0.6.0):
#   NEW first field Playback_preset (default 1).  A preset sets ONLY the
#   musical values below - never Structure, Range_s, Repetitions,
#   Interval_s, the devices, the leakage protection, the calibration or
#   START.  No new processing: the presets choose existing engine values.
#                         selection     normalise R1 dB crescendo density wet
#     1 Faithful Playback  none          off        0       0       0      0
#     2 Gentle Accumulation none         on        -2       6     0.35     0
#     3 Bolero Crescendo   none          on        -4      12     0.75     0
#     4 Selective Memory   rules         off        0       0       0      0
#     5 Undercurrent       undercurrent  off        0       0       0      0
#     6 Custom - opens Advanced Settings (starts from Faithful)
#   Faithful: every repetition alone is the recording at unity gain (equal-
#   power pan: L^2 + R^2 = the recording); the safety limiter stays on and
#   may lower the SUM where overlapping repetitions exceed 0.95.  Where a
#   repetition enters from silence the existing 15 ms de-click ramp applies.
#   Selection moved from the main form into Advanced Settings.  Advanced
#   Settings show the preset's values; changes there are used and the run
#   is labelled "<preset> (modified)"; Standards restores the selected
#   preset (and the technical defaults).  First_repetition_dB acts only with
#   Normalize_level on (otherwise the loudest repetition is at 0 dB).
#   Display: PRESET line with a short description (Demo window, Info,
#   offline figure and report).
#
# Changelog v0.6.0 - fidelity, level balance, explicit START (from v0.5.0):
#   Principle: the machine does not change the material - only how it
#   returns, accumulates and is organised in time.  Nothing is filtered.
#   LEVELS
#     R1 is anchored: First_repetition_dB (default -4 dB) re a normalised
#       material level (-26 dBFS RMS); the crescendo rises from R1
#       (Crescendo_dB, default 12; was R1 18 dB below the last).  Without
#       normalisation the last repetition is at 0 dB as before.
#     Density_compensation (0..1, default 0.75): when several repetitions
#       sound material together, ONE common slow gain (0.5 s) lowers their
#       sum towards the loudest repetition alone; the ratios between the
#       repetitions are untouched, R1 alone is never lowered, pauses do not
#       count.
#     Normalisation follows a SESSION level (RMS of the material cells of
#       each block, silence and room noise excluded) instead of each block's
#       peak: at most +3 / -1.5 dB per block (soft passages stay soft, no
#       jumps), +24 / -12 dB in all, never from noise or near-empty blocks;
#       the loudest repetition alone never peaks above -1 dBFS.
#     The first 50 ms of a repetition are no longer a gain ramp.
#   START
#     Live: calibrating -> READY -> recording.  Recording begins only with
#       START (button, Space or Enter in the Demo window; Enter in CMD).
#       While READY the input level is shown and NOTHING is recorded; at
#       START the memory, clocks and look-ahead begin empty - the check
#       audio, the calibration sound and level tests never reach it.
#   LEAKAGE PROTECTION (engine, measured in simulated rooms only)
#     Faults found with realistic material (speech, singing, instrument,
#       several seeds) and fixed: the noise estimate could jump 30 dB after
#       a word (leakage then passed as "below the noise"); a band rarely
#       excited by a sung line was predicted near zero (floor: the
#       calibrated room -6 dB); the room's decay after a note's end was
#       taken as new material (release 150 dB/s); fluctuating leakage of a
#       sustained tone in a reverberant room opened the gate (an entry now
#       needs 5 strong or 12 weak frames; the look-ahead is 180 ms, so it
#       is still recorded from 60 ms before its first detected frame).
#     Warning in the display when the speakers are loud at the microphone.
#   MONITORING
#     Input peak / clipped samples, output peak, limiter share, density and
#     normalisation gains, input overflows / output underflows, worker
#     backlog - in the Demo window, the Info window and the summary.
#   FIX a cell not yet analysed could be taken - and kept - as silent.
#
# Changelog v0.5.0 - leakage protection + stereo spread (from v0.4.0):
#   NEW leakage protection of the recording (live), copied from
#     AudioTools_CallResponse v0.4.14: the adaptive envelope gate (multiband
#     model of what the speakers leak into the microphone, delay search,
#     residual floor, double-talk) and the optional calibration sound.  In
#     Call & Response it decides whether a phrase starts; here it decides
#     every 10 ms whether the microphone hears only the speakers - such
#     stretches are recorded 40 dB lower, so the repetitions are not
#     recorded into the loop again.  Playing over the repetitions is always
#     recorded (from its first moment: the recording is held back 80 ms).
#     The sound is not filtered: only its level is switched.
#     Advanced: Feedback_protection (Off / Adaptive envelope gate, default)
#     and Calibration_sound (OFF by default; enable for room calibration.
#     Without it, the model may not learn when repetitions and performer
#     sound together almost all the time).  Display: the
#     calibration is announced; a GATE line.  Simulated rooms (-30 .. -12 dB
#     coupling): leakage-only stretches recorded 34-39 dB lower, gestures over
#     playback kept to 0.0 dB, onsets kept - preliminary, not a real room.
#   NEW the repetitions are spread evenly from left (R1) to right (R6),
#     equal-power panning; the lanes show their position.
#   Offline (Selected Sound) has no loudspeakers: no protection there.
#
# Changelog v0.4.0 - the recording itself, unprocessed (from v0.3.0):
#   REMOVED all processing: the Orchestration field and everything behind it
#   (filters, parallel transpositions, saturation, stereo panning).  Every
#   repetition is now the recorded sound itself, sample for sample, the
#   same in both channels; only its level differs: the crescendo
#   (Crescendo_dB, Advanced; 0 = all repetitions equal), the block
#   normalisation (Normalize_block, Advanced) and the safety limiter, which
#   acts only if the stacked repetitions exceed 0.95.
#   "No selection" now passes the recording WHOLE: quiet passages (breaths,
#   consonant tails, the room) were gated out as "silent" before.
#   Engine test: a repetition equals the input within 2e-8.
#
# Changelog v0.3.0 - Loop + no distortion (from v0.2.1):
#   NEW Structure "Loop - record endlessly, each block climbs R1 -> Rn"
#     (default): recording never stops; consecutive blocks of Range_s; each
#     block is played by every repetition in turn (R_k starts Range_s +
#     (k-1) x Interval_s after the block began).  Interval_s = Range_s: the
#     block passes from R1 to R2 ... while the next block is recorded;
#     smaller Interval_s: the repetitions of a block overlap in canon.  Each
#     block normalised by its own peak (not if quieter than -45 dBFS).
#     Runs until STOP / Session_minutes.
#   FIX distortion from stacked voices: parallel transpositions of a voice
#     sum to unity; a 50 ms look-ahead limiter replaces the block limiter:
#     output <= 0.95 at every sample, nothing is clipped.  R5 / R6 keep
#     their deliberate saturation (ORCHESTRA table in bolero_delay.py).
#   Display: Loop - the block being recorded on top, each lane shows which
#     block it plays (b1, b2 ...) and where.
#
# Changelog v0.2.1 - gain staging (from v0.2.0):
#   FIX: the repetitions were inaudible in live use.  Crescendo (R1 -18
#   dB), a base gain of 0.5 (-6 dB) and the equal-power pan (-3 dB) were
#   stacked: R1 came out 27.5 dB below the microphone (about -56 dBFS rms
#   for a -28 dBFS voice).  Now: base gain 1.0, and in Block mode the
#   recorded block is normalised to -3 dBFS peak before it returns (at most
#   +40 dB).  Advanced: Normalize_block (on).  The display shows the gain.
#   R6 then peaks at about -6 dBFS per channel, R1 Crescendo_dB below it.
#
# Changelog v0.2.0 - Block structure (from v0.1.0):
#   NEW form field Structure:
#     Block - record Range_s, then repeat it (default)
#       recording starts with the session; after Range_s the microphone is
#       no longer recorded; repetition k starts at Range_s + (k-1) x
#       Interval_s and plays the whole block (selection, orchestration and
#       crescendo as before); the session stops by itself after the last
#       repetition.  Interval_s is no longer limited to Range / Repetitions
#       (0.5 s .. 4 x Range).  Selected Sound: the block = the first
#       Range_s of the Sound (or all of it if shorter); the output is the
#       block itself (dry) followed by the repetitions.
#     Continuous delay (v0.1) - unchanged.
#   Selection default is now "No selection" (the whole block returns);
#     the three selection principles are unchanged.
#   Display: Block view - the block runs left to right, a red head while
#     recording, one playhead per repetition while it plays.
#   Engine argument: --structure block | delay.
#   NEW Source "Check audio": a 1 s tone on Output_device, 3 s recorded
#     from Input_device with its peak / rms level, then that recording
#     played back - report in the Info window.
#
# Changelog v0.1.0:
#   First version.  Engine checks: python bolero_delay.py self-test
#   (impulse positions, crescendo, block-size invariance, exact
#   transposition, seeded chance, rule "loud", limiter, interval clamp).
#
# Installation:
#   plugin_AudioTools/Vector Chain/Bolero_Delay_Machine.praat
#   plugin_AudioTools/py/bolero_delay.py
#   pip install numpy scipy soundfile sounddevice
#
# Requires: Praat 6.4.34+ for Live (clock, sleep, Demo input);
#   Selected Sound runs on Praat 6.3+.
# Citation: Cohen, S. (2026). Praat AudioTools. Springer.
# ============================================================

form: "Bolero Delay Machine 0.10.0"
    optionmenu: "Compositional_preset", 1
        option: "Manual - use the settings below"
        option: "Competing Memories"
        option: "Disintegrating Memory"
        option: "Temporal Arch"
        option: "Responsive Memory - Gesture"
        option: "Nonlinear Memory Architecture"
        option: "Responsive Memory - Silence"
        option: "Polytemporal Memory"
        option: "Temporal Crystallization"
        option: "Temporal Dissolution"
        option: "Competing Temporal Systems"
        option: "Temporal Morphogenesis"
        option: "Responsive Polytemporality"
        option: "Asymmetric Canon (continuous)"
        option: "Polytemporal Accumulation (continuous)"
        option: "Competing Directions (continuous)"
        option: "Spatial Counterpoint (continuous)"
        option: "Vanishing Memory (continuous)"
        option: "Continuous Morphogenesis (continuous)"
    comment: "A compositional preset loads musical settings; a review dialog allows changes."
    optionmenu: "Playback_preset", 1
        option: "Faithful Playback - Original Level"
        option: "Gentle Accumulation"
        option: "Bolero Crescendo"
        option: "Selective Memory"
        option: "Undercurrent"
        option: "Custom - Advanced Settings"
    optionmenu: "Compositional_process", 1
        option: "Standard"
        option: "Forgetting"
        option: "Temporal Convergence"
        option: "Responsive Memory"
    optionmenu: "Quantization", 1
        option: "Off"
        option: "Shared Grid"
        option: "Independent Grids"
        option: "Custom Grids"
    optionmenu: "Output_routing", 1
        option: "Stereo"
        option: "Discrete multichannel (R1 -> output 1 ... Rn -> output n)"
    optionmenu: "Source", 1
        option: "Live - microphone"
        option: "Selected Sound (offline render)"
        option: "List audio devices"
        option: "Check audio (tone, 3 s input level, playback)"
    optionmenu: "Offline_duration", 1
        option: "Natural Completion (offline)"
        option: "Match Source"
        option: "Fit to Target Duration"
        option: "Fixed Duration"
    optionmenu: "Structure", 1
        option: "Loop - record endlessly, each block climbs R1 -> Rn"
        option: "Block - record Range_s once, then repeat it"
        option: "Continuous delay (v0.1)"
    positive: "Range_s", "60"
    natural: "Repetitions", "6"
    positive: "Interval_s", "10"
    sentence: "Input_device", "default"
    sentence: "Output_device", "default"
    boolean: "Play_result", 1
    boolean: "Draw_visualization", 1
    boolean: "Advanced_settings", 0
endform

# ---- EDIT IF YOUR PYTHON IS NON-STANDARD (empty = auto-detect only) ----
pyCandidate1$ = "C:/Users/user/praat_ddsp_env/Scripts/python.exe"
# ------------------------------------------------------------------------
version$ = "0.10.0"

# ---- v0.7 playback presets -------------------------------------------------
# One row per preset: selection, Normalize_level, First_repetition_dB,
# Crescendo_dB, Density_compensation, Wet_level_dB.  These are the ONLY
# values a preset sets; Structure, Range_s, Repetitions, Interval_s, the
# devices, the leakage protection and the calibration are never touched.
# (bolero_delay.py self-test reads this table and checks each row.)
presetName$[1] = "Faithful Playback"
presetRow$[1] = "none 0 0 0 0 0"
presetText$[1] = "Original level | No crescendo | No selection"
presetName$[2] = "Gentle Accumulation"
presetRow$[2] = "none 1 -2 6 0.35 0"
presetText$[2] = "Everything returns | +6 dB from R1 to the last | light density compensation"
presetName$[3] = "Bolero Crescendo"
presetRow$[3] = "none 1 -4 12 0.75 0"
presetText$[3] = "Everything returns | +12 dB crescendo | normalised, density compensated"
presetName$[4] = "Selective Memory"
presetRow$[4] = "rules 0 0 0 0 0"
presetText$[4] = "Original level | each repetition keeps the cells its rule selects"
presetName$[5] = "Undercurrent"
presetRow$[5] = "undercurrent 0 0 0 0 0"
presetText$[5] = "Original level | ostinato mask in canon, drifting hidden rules"
presetName$[6] = "Custom"
presetRow$[6] = presetRow$[1]
presetText$[6] = "Advanced Settings"
articMs[1] = 10
articMs[2] = 50
articMs[3] = 150
articMs[4] = 500
articName$[1] = "Anti-click"
articName$[2] = "Soft"
articName$[3] = "Smooth"
articName$[4] = "Organic"
articName$[5] = "Custom"
selNames$[1] = "chance"
selNames$[2] = "rules"
selNames$[3] = "undercurrent"
selNames$[4] = "none"

procedure presetValues: .k
    # the musical parameters of preset .k (Custom starts from Faithful)
    .row$ = presetRow$[.k] + " "
    for .i to 6
        .sp = index (.row$, " ")
        .w$[.i] = left$ (.row$, .sp - 1)
        .row$ = mid$ (.row$, .sp + 1, length (.row$) - .sp)
    endfor
    selection = 4
    for .j to 4
        if selNames$[.j] = .w$[1]
            selection = .j
        endif
    endfor
    normalize_level = number (.w$[2])
    first_repetition_dB = number (.w$[3])
    crescendo_dB = number (.w$[4])
    density_compensation = number (.w$[5])
    wet_level_dB = number (.w$[6])
endproc

# ---- Compositional presets: independent of the original playback table ----
# Named profiles explicitly load musical defaults; devices, routing, source,
# calibration and saving are never overridden. Manual preserves legacy behaviour.
compositionName$ = ""
# v0.9: every preset defines its temporal organisation too - the six
# earlier presets explicitly WITHOUT quantization (their identity is kept)
cp_quantization = 1
cp_grid_interval_s = 0.5
cp_grid_ratio = 1.3
cp_custom_grid_intervals$ = "0.37, 0.53, 0.79, 1.13, 1.67, 2.31"
cp_grid_phase = 1
cp_quantization_direction = 1
cp_quantization_trajectory = 1
cp_start_strength = 65
cp_target_strength = 100
cp_quantization_transition_s = 300
# v0.9 temporal articulation (Advanced Settings): 1 Anti-click 10 ms,
# 2 Soft 50, 3 Smooth 150, 4 Organic 500, 5 Custom; cell release 15 = the gate
cp_event_boundary_articulation = 1
cp_event_release_ms = 10
cp_cell_release_ms = 15
# v0.10 Continuous Process Counterpoint: the factory values (Classic = the
# continuous delay as before, every new component Off / Fixed)
cp_structure = 1
cp_normalize = 1
cp_continuous_delay_architecture = 1
cp_delay_distribution = 1
cp_delay_base_s = 10
cp_delay_ratio = 2
cp_interval_gap_s = 15
cp_interval_step_s = 5
cp_custom_delays_s$ = "17, 43, 71, 113, 179, 271"
cp_random_min_s = 5
cp_random_max_s = 120
cp_dynamic_trajectory_mode = 1
cp_dynamic_shape = 2
cp_dynamic_shapes$ = ""
cp_start_level_dB = 0
cp_target_level_dB = -30
cp_start_levels_dB$ = ""
cp_target_levels_dB$ = ""
cp_dynamic_start = 0
cp_dynamic_duration = 100
cp_dynamic_starts$ = ""
cp_dynamic_durations$ = ""
cp_peak_position_percent = 50
cp_peak_positions_percent$ = ""
cp_competing_groups$ = ""
cp_spatial_trajectory_mode = 1
cp_spatial_shape = 3
cp_spatial_shapes$ = ""
cp_start_positions$ = ""
cp_target_positions$ = ""
cp_spatial_start = 0
cp_spatial_duration = 100
cp_spatial_starts$ = ""
cp_spatial_durations$ = ""
cp_layer_lifecycle = 1
cp_first_entry = 0
cp_entry_step = 10
cp_entry_fade = 5
cp_first_exit = 50
cp_exit_step = 10
cp_exit_fade = 10
cp_entry_times$ = ""
cp_entry_fades$ = ""
cp_exit_times$ = ""
cp_exit_fades$ = ""
cp_formal_time_reference = 4
cp_live_prospective_duration_s = 600
if compositional_preset > 1
    if compositional_preset = 2
        compositionName$ = "Competing Memories"
        cp_event_boundary_articulation = 2
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 1
        cp_range_s = 37
        cp_repetitions = 6
        cp_interval_s = 11.3
        cp_cell_s = 0.73
        cp_undercurrent_period_s = 17.3
        cp_random_seed = 173
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 6
        cp_density_compensation = 0.45
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
    elsif compositional_preset = 3
        compositionName$ = "Disintegrating Memory"
        cp_event_boundary_articulation = 3
        cp_cell_release_ms = 60
        cp_playback_preset = 4
        cp_compositional_process = 2
        cp_range_s = 43
        cp_repetitions = 6
        cp_interval_s = 9.7
        cp_cell_s = 0.47
        cp_undercurrent_period_s = 12
        cp_random_seed = 271
        cp_first_repetition_dB = -5
        cp_crescendo_dB = 14
        cp_density_compensation = 0.3
        cp_session_minutes = 10
        cp_memory_retention_percent = 18
        cp_forgetting_rate = 0.65
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
    elsif compositional_preset = 4
        compositionName$ = "Temporal Arch"
        cp_event_boundary_articulation = 3
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 3
        cp_range_s = 31
        cp_repetitions = 6
        cp_interval_s = 23.7
        cp_cell_s = 0.83
        cp_undercurrent_period_s = 13.7
        cp_random_seed = 137
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 4
        cp_density_compensation = 0.6
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 3
        cp_target_interval_s = 0.7
        cp_transition_duration_s = 480
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
    elsif compositional_preset = 5
        compositionName$ = "Responsive Memory - Gesture"
        cp_event_boundary_articulation = 2
        cp_cell_release_ms = 25
        cp_playback_preset = 4
        cp_compositional_process = 4
        cp_range_s = 19
        cp_repetitions = 6
        cp_interval_s = 5.3
        cp_cell_s = 0.61
        cp_undercurrent_period_s = 12
        cp_random_seed = 317
        cp_first_repetition_dB = -2
        cp_crescendo_dB = 3
        cp_density_compensation = 0.4
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 2
        cp_activity_threshold_dB = -42
        cp_maximum_wait_s = 12
    elsif compositional_preset = 6
        compositionName$ = "Nonlinear Memory Architecture"
        cp_event_boundary_articulation = 4
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 3
        cp_range_s = 47
        cp_repetitions = 6
        cp_interval_s = 13.7
        cp_cell_s = 0.67
        cp_undercurrent_period_s = 19.1
        cp_random_seed = 137
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 5
        cp_density_compensation = 0.45
        cp_session_minutes = 8
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 3
        cp_target_interval_s = 1.3
        cp_transition_duration_s = 360
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
    elsif compositional_preset = 7
        compositionName$ = "Responsive Memory - Silence"
        cp_event_boundary_articulation = 3
        cp_cell_release_ms = 40
        cp_playback_preset = 4
        cp_compositional_process = 4
        cp_range_s = 19
        cp_repetitions = 6
        cp_interval_s = 5.3
        cp_cell_s = 0.61
        cp_undercurrent_period_s = 12
        cp_random_seed = 317
        cp_first_repetition_dB = -2
        cp_crescendo_dB = 3
        cp_density_compensation = 0.4
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -42
        cp_maximum_wait_s = 12
    elsif compositional_preset = 8
        # v0.9 presets: starting points for musical evaluation, not
        # acoustically validated optimal settings
        compositionName$ = "Polytemporal Memory"
        cp_event_boundary_articulation = 2
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 1
        cp_range_s = 37
        cp_repetitions = 6
        cp_interval_s = 11.3
        cp_cell_s = 0.73
        cp_undercurrent_period_s = 17.3
        cp_random_seed = 401
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 6
        cp_density_compensation = 0.45
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_quantization = 3
        cp_grid_interval_s = 0.47
        cp_grid_ratio = 1.37
        cp_grid_phase = 2
        cp_quantization_direction = 1
        cp_quantization_trajectory = 1
        cp_start_strength = 75
        cp_target_strength = 100
        cp_quantization_transition_s = 300
    elsif compositional_preset = 9
        compositionName$ = "Temporal Crystallization"
        cp_event_boundary_articulation = 3
        cp_cell_release_ms = 40
        cp_playback_preset = 4
        cp_compositional_process = 3
        cp_range_s = 43
        cp_repetitions = 6
        cp_interval_s = 17.3
        cp_cell_s = 0.67
        cp_undercurrent_period_s = 12
        cp_random_seed = 409
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 5
        cp_density_compensation = 0.55
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2.7
        cp_transition_duration_s = 360
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_quantization = 2
        cp_grid_interval_s = 0.61
        cp_grid_ratio = 1.3
        cp_grid_phase = 1
        cp_quantization_direction = 1
        cp_quantization_trajectory = 2
        cp_start_strength = 0
        cp_target_strength = 100
        cp_quantization_transition_s = 360
    elsif compositional_preset = 10
        compositionName$ = "Temporal Dissolution"
        cp_event_boundary_articulation = 4
        cp_cell_release_ms = 120
        cp_playback_preset = 4
        cp_compositional_process = 2
        cp_range_s = 43
        cp_repetitions = 6
        cp_interval_s = 9.7
        cp_cell_s = 0.47
        cp_undercurrent_period_s = 12
        cp_random_seed = 419
        cp_first_repetition_dB = -5
        cp_crescendo_dB = 12
        cp_density_compensation = 0.35
        cp_session_minutes = 10
        cp_memory_retention_percent = 18
        cp_forgetting_rate = 0.65
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_quantization = 2
        cp_grid_interval_s = 0.83
        cp_grid_ratio = 1.3
        cp_grid_phase = 1
        cp_quantization_direction = 1
        cp_quantization_trajectory = 3
        cp_start_strength = 100
        cp_target_strength = 0
        cp_quantization_transition_s = 360
    elsif compositional_preset = 11
        compositionName$ = "Competing Temporal Systems"
        cp_event_boundary_articulation = 2
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 1
        cp_range_s = 47
        cp_repetitions = 6
        cp_interval_s = 13.7
        cp_cell_s = 0.67
        cp_undercurrent_period_s = 19.1
        cp_random_seed = 421
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 4
        cp_density_compensation = 0.45
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_quantization = 3
        cp_grid_interval_s = 0.53
        cp_grid_ratio = 1.43
        cp_grid_phase = 3
        cp_quantization_direction = 1
        cp_quantization_trajectory = 5
        cp_start_strength = 0
        cp_target_strength = 100
        cp_quantization_transition_s = 360
    elsif compositional_preset = 12
        compositionName$ = "Temporal Morphogenesis"
        cp_event_boundary_articulation = 4
        cp_cell_release_ms = 15
        cp_playback_preset = 5
        cp_compositional_process = 3
        cp_range_s = 47
        cp_repetitions = 6
        cp_interval_s = 13.7
        cp_cell_s = 0.67
        cp_undercurrent_period_s = 19.1
        cp_random_seed = 431
        cp_first_repetition_dB = -3
        cp_crescendo_dB = 5
        cp_density_compensation = 0.45
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 3
        cp_target_interval_s = 1.3
        cp_transition_duration_s = 360
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_quantization = 3
        cp_grid_interval_s = 0.41
        cp_grid_ratio = 1.31
        cp_grid_phase = 2
        cp_quantization_direction = 1
        cp_quantization_trajectory = 4
        cp_start_strength = 0
        cp_target_strength = 90
        cp_quantization_transition_s = 240
    elsif compositional_preset = 13
        compositionName$ = "Responsive Polytemporality"
        cp_event_boundary_articulation = 3
        cp_cell_release_ms = 25
        cp_playback_preset = 4
        cp_compositional_process = 4
        cp_range_s = 19
        cp_repetitions = 6
        cp_interval_s = 5.3
        cp_cell_s = 0.61
        cp_undercurrent_period_s = 12
        cp_random_seed = 433
        cp_first_repetition_dB = -2
        cp_crescendo_dB = 3
        cp_density_compensation = 0.4
        cp_session_minutes = 10
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 2
        cp_activity_threshold_dB = -42
        cp_maximum_wait_s = 12
        cp_quantization = 3
        cp_grid_interval_s = 0.37
        cp_grid_ratio = 1.29
        cp_grid_phase = 1
        cp_quantization_direction = 1
        cp_quantization_trajectory = 1
        cp_start_strength = 70
        cp_target_strength = 100
        cp_quantization_transition_s = 300
    elsif compositional_preset >= 14
        # ---- v0.10 Continuous Process Counterpoint family ----
        # Continuous delay, Standard, No selection, Quantization Off,
        # normalisation off, density 0, crescendo 0, wet 0 (Faithful).
        # Every delay is entered explicitly (Custom, order kept); the
        # trajectories run over the Memory Span (offline default).
        cp_structure = 3
        cp_normalize = 0
        cp_playback_preset = 1
        cp_compositional_process = 1
        cp_quantization = 1
        cp_range_s = 60
        cp_interval_s = 10
        cp_cell_s = 0.5
        cp_undercurrent_period_s = 12
        cp_random_seed = 0
        cp_first_repetition_dB = 0
        cp_crescendo_dB = 0
        cp_density_compensation = 0
        cp_session_minutes = 60
        cp_memory_retention_percent = 30
        cp_forgetting_rate = 1
        cp_temporal_trajectory = 1
        cp_target_interval_s = 2
        cp_transition_duration_s = 300
        cp_response_strategy = 1
        cp_activity_threshold_dB = -45
        cp_maximum_wait_s = 8
        cp_event_boundary_articulation = 1
        cp_cell_release_ms = 15
        cp_continuous_delay_architecture = 3
        cp_delay_distribution = 2
        cp_formal_time_reference = 4
        if compositional_preset = 14
            compositionName$ = "Asymmetric Canon"
            cp_repetitions = 5
            cp_custom_delays_s$ = "17, 43, 71, 113, 179"
        elsif compositional_preset = 15
            compositionName$ = "Polytemporal Accumulation"
            cp_repetitions = 6
            cp_custom_delays_s$ = "11, 19, 31, 53, 89, 149"
            cp_dynamic_trajectory_mode = 2
            cp_dynamic_shape = 1
            cp_start_level_dB = 0
            cp_layer_lifecycle = 5
            cp_entry_times$ = "0, 10, 20, 30, 40, 50"
            cp_entry_fades$ = "5, 7, 9, 11, 13, 15"
            cp_exit_times$ = "-1, -1, -1, -1, -1, -1"
            cp_exit_fades$ = ""
        elsif compositional_preset = 16
            compositionName$ = "Competing Directions"
            cp_repetitions = 6
            cp_custom_delays_s$ = "13, 29, 47, 71, 107, 157"
            cp_dynamic_trajectory_mode = 4
            cp_dynamic_shape = 3
            cp_start_level_dB = 0
            cp_target_level_dB = -30
            cp_dynamic_start = 0
            cp_dynamic_duration = 100
        elsif compositional_preset = 17
            compositionName$ = "Spatial Counterpoint"
            cp_repetitions = 5
            cp_custom_delays_s$ = "19, 37, 67, 109, 173"
            cp_spatial_trajectory_mode = 7
            cp_spatial_shape = 3
            cp_start_positions$ = "-1, 1, -0.5, 0.5, 0"
            cp_target_positions$ = "1, -1, 0.5, -0.5, 0"
            cp_spatial_start = 0
            cp_spatial_duration = 100
        elsif compositional_preset = 18
            compositionName$ = "Vanishing Memory"
            cp_repetitions = 6
            cp_custom_delays_s$ = "17, 31, 53, 79, 113, 167"
            cp_dynamic_trajectory_mode = 2
            cp_dynamic_shape = 1
            cp_start_level_dB = 0
            cp_layer_lifecycle = 5
            cp_entry_times$ = "-1, -1, -1, -1, -1, -1"
            cp_entry_fades$ = ""
            cp_exit_times$ = "45, 55, 65, 75, 85, 90"
            cp_exit_fades$ = "10, 10, 10, 10, 10, 10"
        else
            compositionName$ = "Continuous Morphogenesis"
            cp_repetitions = 6
            cp_custom_delays_s$ = "13, 31, 59, 97, 149, 211"
            cp_dynamic_trajectory_mode = 5
            cp_dynamic_shapes$ = "Decrescendo, Crescendo, Arch, Inverse Arch, Delayed Crescendo, Double Arch"
            cp_start_level_dB = 0
            cp_target_level_dB = -30
            cp_dynamic_start = 0
            cp_dynamic_duration = 100
            cp_peak_position_percent = 50
            cp_spatial_trajectory_mode = 6
            cp_spatial_shape = 3
            cp_start_positions$ = "-1, 0.8, -0.4, 0.3, -0.8, 1"
            cp_target_positions$ = "0.6, -0.7, 1, -1, -0.1, 0.2"
            cp_spatial_start = 0
            cp_spatial_duration = 100
            cp_layer_lifecycle = 5
            cp_entry_times$ = "0, 5, 10, 15, 20, 25"
            cp_entry_fades$ = "5, 6, 7, 8, 9, 10"
            cp_exit_times$ = "55, 65, 75, 85, 90, 95"
            cp_exit_fades$ = "10, 10, 10, 10, 10, 5"
        endif
    endif
    structure = cp_structure
    playback_preset = cp_playback_preset
    compositional_process = cp_compositional_process
    quantization = cp_quantization
    range_s = cp_range_s
    repetitions = cp_repetitions
    interval_s = cp_interval_s
endif

# ---- Advanced settings: defaults (also used when the dialog is skipped) ----
procedure standards
    # technical defaults + the musical values of the selected preset
    cell_s = 0.5
    dry_level_dB = 0
    undercurrent_period_s = 12
    random_seed = 0
    sample_rate = 44100
    session_minutes = 60
    feedback_protection = 2
    calibration_sound = 0
    event_boundary_articulation = cp_event_boundary_articulation
    event_release_ms = cp_event_release_ms
    cell_release_ms = cp_cell_release_ms
    @presetValues: playback_preset
    if compositional_preset > 1
        cell_s = cp_cell_s
        undercurrent_period_s = cp_undercurrent_period_s
        random_seed = cp_random_seed
        first_repetition_dB = cp_first_repetition_dB
        crescendo_dB = cp_crescendo_dB
        density_compensation = cp_density_compensation
        session_minutes = cp_session_minutes
        normalize_level = cp_normalize
    endif
endproc
@standards
pSel = selection
pNorm = normalize_level
pFirst = first_repetition_dB
pCres = crescendo_dB
pDens = density_compensation
pWet = wet_level_dB
if playback_preset = 6
    advanced_settings = 1
endif
# v0.8: Save performance - its own choice; Standards never resets it
save_performance = 1
save_folder$ = ""

if praatVersion >= 7000
    trustGranted = askForTrust ()
    if not trustGranted
        exitScript: "Bolero Delay Machine needs FULL TRUST (temporary audio files, Python)."
    endif
endif

if compositional_preset > 1 and (source = 1 or source = 2)
    beginPause: "Compositional preset: " + compositionName$
        comment: "Loaded musical settings. Devices, source and output routing are unchanged."
        comment: "The following values replace the main form's musical settings."
        optionmenu: "Structure", structure
            option: "Loop"
            option: "Block"
            option: "Continuous delay"
        positive: "Range_s", string$ (range_s)
        natural: "Repetitions", string$ (repetitions)
        positive: "Interval_s", string$ (interval_s)
        optionmenu: "Quantization", quantization
            option: "Off"
            option: "Shared Grid"
            option: "Independent Grids"
            option: "Custom Grids"
        boolean: "Advanced_settings", advanced_settings
    cpClick = endPause: "Cancel", "Continue", 2, 1
    if cpClick = 1
        exitScript: "Cancelled."
    endif
endif

clicked = 2
while advanced_settings and clicked = 2
    beginPause: "Bolero Delay Machine " + version$ + " - advanced (preset: " + presetName$[playback_preset] + ")"
        comment: "Preset values are loaded below; what you change here is used for this run"
        optionmenu: "Selection", selection
            option: "Arbitrary (chance)"
            option: "Rules (predefined principles)"
            option: "Undercurrent (hidden sub-composition)"
            option: "No selection (everything passes)"
        positive: "Cell_s", string$ (cell_s)
        positive: "Undercurrent_period_s", string$ (undercurrent_period_s)
        integer: "Random_seed", string$ (random_seed)
        comment: "Levels: R1 re the normalised level (Normalize_level on), crescendo up from R1"
        real: "First_repetition_dB", string$ (first_repetition_dB)
        real: "Crescendo_dB", string$ (crescendo_dB)
        real: "Density_compensation", string$ (density_compensation)
        boolean: "Normalize_level", normalize_level
        real: "Dry_level_dB", string$ (dry_level_dB)
        real: "Wet_level_dB", string$ (wet_level_dB)
        comment: "Articulation: how a cut return ends (event) and how a cell stops before a held-back one"
        optionmenu: "Event_boundary_articulation", event_boundary_articulation
            option: "Anti-click (10 ms)"
            option: "Soft (50 ms)"
            option: "Smooth (150 ms)"
            option: "Organic (500 ms)"
            option: "Custom (Event_release_ms)"
        positive: "Event_release_ms", string$ (event_release_ms)
        positive: "Cell_release_ms", string$ (cell_release_ms)
        comment: "Live only: (offline the render ends with the memory - see Offline_duration)"
        positive: "Sample_rate", string$ (sample_rate)
        positive: "Session_minutes", string$ (session_minutes)
        comment: "Leakage protection: the loop does not record the speakers (Call & Response gate)"
        optionmenu: "Feedback_protection", feedback_protection
            option: "Off"
            option: "Adaptive envelope gate"
        comment: "Optional calibration sound (default Off): 1.4 s of noise bursts - stay quiet"
        boolean: "Calibration_sound", calibration_sound
        comment: "Save performance (from START; empty folder = Documents/Bolero_Recordings)"
        optionmenu: "Save_performance", save_performance
            option: "Off"
            option: "Stereo Mix"
            option: "Separate Repetitions"
            option: "Stereo Mix + Separate Repetitions"
        sentence: "Save_folder", save_folder$
    clicked = endPause: "Cancel", "Standards", "Start", 3, 1
    if clicked = 1
        exitScript: "Cancelled."
    elsif clicked = 2
        @standards
    endif
endwhile
density_compensation = max (0, min (1, density_compensation))

# ---- which preset actually runs ----
presetModified = selection <> pSel or normalize_level <> pNorm or first_repetition_dB <> pFirst
    ... or crescendo_dB <> pCres or density_compensation <> pDens or wet_level_dB <> pWet
presetLabel$ = presetName$[playback_preset]
presetDesc$ = presetText$[playback_preset]
if playback_preset = 6
    presetDesc$ = ""
elsif presetModified
    presetLabel$ = presetLabel$ + " (modified)"
endif
if playback_preset = 6 or presetModified
    presetDesc$ = "selection " + selNames$[selection] + " | " + if normalize_level then "normalised, R1 "
        ... + fixed$ (first_repetition_dB, 1) + " dB" else "original level" fi
        ... + " | crescendo " + fixed$ (crescendo_dB, 1) + " dB | density " + fixed$ (density_compensation, 2)
        ... + if wet_level_dB <> 0 then " | wet " + fixed$ (wet_level_dB, 1) + " dB" else "" fi
endif

# ---- v0.8 compositional process: only its own controls ----
procWord$[1] = "standard"
procWord$[2] = "forgetting"
procWord$[3] = "temporal"
procWord$[4] = "responsive"
procName$[1] = "Standard"
procName$[2] = "Forgetting"
procName$[3] = "Temporal Convergence"
procName$[4] = "Responsive Memory"
procedure processStandards
    memory_retention_percent = 30
    forgetting_rate = 1
    temporal_trajectory = 1
    target_interval_s = 2
    transition_duration_s = 300
    response_strategy = 1
    activity_threshold_dB = -45
    maximum_wait_s = 8
    if compositional_preset > 1
        memory_retention_percent = cp_memory_retention_percent
        forgetting_rate = cp_forgetting_rate
        temporal_trajectory = cp_temporal_trajectory
        target_interval_s = cp_target_interval_s
        transition_duration_s = cp_transition_duration_s
        response_strategy = cp_response_strategy
        activity_threshold_dB = cp_activity_threshold_dB
        maximum_wait_s = cp_maximum_wait_s
    endif
endproc
@processStandards
pclick = 2
while compositional_process > 1 and pclick = 2
    beginPause: "Bolero Delay Machine " + version$ + " - " + procName$[compositional_process]
    if compositional_process = 2
        comment: "Forgetting: an event forgotten by the memory never returns in any later repetition."
        comment: "R1 remembers everything; by the last repetition this share is left:"
        real: "Memory_retention_percent", string$ (memory_retention_percent)
        comment: "Forgetting_rate: 1 = evenly over the repetitions, > 1 earlier, < 1 later"
        positive: "Forgetting_rate", string$ (forgetting_rate)
        comment: "(reproducible with a fixed Random_seed in Advanced Settings)"
    elsif compositional_process = 3
        comment: "Temporal Convergence: the spacing between the returns moves from Interval_s to the"
        comment: "target; each return keeps its own speed and samples (only its start moves)."
        optionmenu: "Temporal_trajectory", temporal_trajectory
            option: "Converge (Interval_s -> shorter target)"
            option: "Diverge (Interval_s -> longer target)"
            option: "Converge - Diverge (arch: to the target and back)"
        positive: "Target_interval_s", string$ (target_interval_s)
        positive: "Transition_duration_s", string$ (transition_duration_s)
    else
        comment: "Responsive Memory: a due return waits for the performer, at most Maximum_wait_s."
        optionmenu: "Response_strategy", response_strategy
            option: "Release in silence"
            option: "Answer a new gesture"
        real: "Activity_threshold_dB", string$ (activity_threshold_dB)
        positive: "Maximum_wait_s", string$ (maximum_wait_s)
        comment: "Live: only sound clearly louder than the loudspeakers counts as the performer."
    endif
    pclick = endPause: "Cancel", "Standards", "Continue", 3, 1
    if pclick = 1
        exitScript: "Cancelled."
    elsif pclick = 2
        @processStandards
    endif
endwhile
# ---- v0.9 temporal organisation: only when Quantization is on ----
quantName$[1] = "Off"
quantName$[2] = "Shared Grid"
quantName$[3] = "Independent Grids"
quantName$[4] = "Custom Grids"
quantWord$[1] = "off"
quantWord$[2] = "shared"
quantWord$[3] = "independent"
quantWord$[4] = "custom"
phaseWord$[1] = "aligned"
phaseWord$[2] = "distributed"
phaseWord$[3] = "seeded"
qtrajWord$[1] = "static"
qtrajWord$[2] = "crystallize"
qtrajWord$[3] = "dissolve"
qtrajWord$[4] = "arch"
qtrajWord$[5] = "competing"
qtrajName$[1] = "Static"
qtrajName$[2] = "Crystallization"
qtrajName$[3] = "Dissolution"
qtrajName$[4] = "Arch"
qtrajName$[5] = "Competing Trajectories"
procedure quantStandards
    grid_interval_s = cp_grid_interval_s
    grid_ratio = cp_grid_ratio
    custom_grid_intervals$ = cp_custom_grid_intervals$
    grid_phase = cp_grid_phase
    quantization_direction = cp_quantization_direction
    quantization_trajectory = cp_quantization_trajectory
    start_strength = cp_start_strength
    target_strength = cp_target_strength
    quantization_transition_s = cp_quantization_transition_s
endproc
@quantStandards
qclick = 2
while quantization > 1 and qclick = 2
    beginPause: "Bolero Delay Machine " + version$ + " - Temporal Organization (" + quantName$[quantization] + ")"
        comment: "Each return's ONSET moves toward a grid; its length, speed, material and level stay."
        if quantization = 2
            comment: "Shared Grid: one grid for every repetition (phase aligned)."
            positive: "Grid_interval_s", string$ (grid_interval_s)
        elsif quantization = 3
            comment: "Independent Grids: G(k) = Grid_interval_s x Grid_ratio^(k-1)  (R1 = the base)"
            positive: "Grid_interval_s", string$ (grid_interval_s)
            positive: "Grid_ratio", string$ (grid_ratio)
        else
            comment: "Custom Grids: one interval (s) per repetition, R1 first - exactly Repetitions values"
            sentence: "Custom_grid_intervals", custom_grid_intervals$
        endif
        if quantization > 2
            optionmenu: "Grid_phase", grid_phase
                option: "Aligned (all grids start together)"
                option: "Distributed (fixed offsets per repetition)"
                option: "Seeded (offsets from Random_seed)"
        endif
        optionmenu: "Quantization_direction", quantization_direction
            option: "Forward (to the next grid position)"
            option: "Nearest (never before the legal onset)"
        optionmenu: "Quantization_trajectory", quantization_trajectory
            option: "Static (Start_strength throughout)"
            option: "Crystallization (towards the grid)"
            option: "Dissolution (towards free time)"
            option: "Arch (to the target and back)"
            option: "Competing Trajectories (odd / even repetitions opposed)"
        real: "Start_strength", string$ (start_strength)
        real: "Target_strength", string$ (target_strength)
        positive: "Quantization_transition_s", string$ (quantization_transition_s)
        comment: "Strength in percent: 0 = free, 100 = on the grid.  Offline the transition follows Process timing."
    qclick = endPause: "Cancel", "Standards", "Continue", 3, 1
    if qclick = 1
        exitScript: "Cancelled."
    elsif qclick = 2
        @quantStandards
    endif
endwhile
if quantization = 2
    grid_phase = 1
endif

# ---- v0.9 offline composition (Selected Sound only) ----
odWord$[1] = "natural"
odWord$[2] = "match"
odWord$[3] = "fit"
odWord$[4] = "fixed"
odName$[1] = "Natural Completion"
odName$[2] = "Match Source"
odName$[3] = "Fit to Target Duration"
odName$[4] = "Fixed Duration"
ptWord$[1] = "absolute"
ptWord$[2] = "source"
ptWord$[3] = "output"
ptName$[1] = "Absolute Seconds"
ptName$[2] = "Relative to Source"
ptName$[3] = "Relative to Planned Output"
fxWord$[1] = "ask"
fxWord$[2] = "complete"
fxWord$[3] = "truncate"
procedure offlineStandards
    target_output_duration_s = 300
    if_returns_exceed_the_window = 1
    process_timing = 2
    process_duration_percent = 100
    trim_leading_engine_silence = 1
    trim_trailing_engine_silence = 1
endproc
@offlineStandards
oclick = 2
while source = 2 and (offline_duration > 1 or advanced_settings) and oclick = 2
    beginPause: "Bolero Delay Machine " + version$ + " - Offline Composition (" + odName$[offline_duration] + ")"
        comment: "Offline the whole source is known: recording ends with it, the render ends when the memory is exhausted."
        if offline_duration >= 3
            positive: "Target_output_duration_s", string$ (target_output_duration_s)
        endif
        if offline_duration = 3
            comment: "Fit: the spacing of the returns is scaled (never the sound); the result says how close it came."
        endif
        if offline_duration = 4
            optionmenu: "If_returns_exceed_the_window", if_returns_exceed_the_window
                option: "Ask before rendering"
                option: "Allow completion (longer than the window)"
                option: "Truncate at the boundary (10 ms fade)"
        endif
        optionmenu: "Process_timing", process_timing
            option: "Absolute Seconds (the transitions as entered)"
            option: "Relative to Source"
            option: "Relative to Planned Output"
        positive: "Process_duration_percent", string$ (process_duration_percent)
        comment: "Process timing scales Temporal Convergence and the quantization trajectory, not Range / Cell / Undercurrent."
        boolean: "Trim_leading_engine_silence", trim_leading_engine_silence
        boolean: "Trim_trailing_engine_silence", trim_trailing_engine_silence
        comment: "Only silence the scheduler adds is trimmed; the source's own silences and decays stay."
    oclick = endPause: "Cancel", "Standards", "Continue", 3, 1
    if oclick = 1
        exitScript: "Cancelled."
    elsif oclick = 2
        @offlineStandards
    endif
endwhile
# ---- v0.10 Continuous Delay Architecture (Structure = Continuous delay only) ----
cdWord$[1] = "classic"
cdWord$[2] = "independent"
cdWord$[3] = "counterpoint"
cdName$[1] = "Classic"
cdName$[2] = "Independent Delays"
cdName$[3] = "Process Counterpoint"
distWord$[1] = "equal"
distWord$[2] = "custom"
distWord$[3] = "geometric"
distWord$[4] = "fibonacci"
distWord$[5] = "expanding"
distWord$[6] = "contracting"
distWord$[7] = "random"
distName$[1] = "Equal (k x Interval_s)"
distName$[2] = "Custom"
distName$[3] = "Geometric"
distName$[4] = "Fibonacci"
distName$[5] = "Expanding Intervals"
distName$[6] = "Contracting Intervals"
distName$[7] = "Seeded Random"
dynModeWord$[1] = "off"
dynModeWord$[2] = "shared"
dynModeWord$[3] = "independent"
dynModeWord$[4] = "competing"
dynModeWord$[5] = "custom"
dynModeName$[1] = "Off"
dynModeName$[2] = "Shared"
dynModeName$[3] = "Independent"
dynModeName$[4] = "Competing"
dynModeName$[5] = "Custom Per Layer"
dynShapeWord$[1] = "constant"
dynShapeWord$[2] = "crescendo"
dynShapeWord$[3] = "decrescendo"
dynShapeWord$[4] = "arch"
dynShapeWord$[5] = "inverse_arch"
dynShapeWord$[6] = "delayed_crescendo"
dynShapeWord$[7] = "delayed_decrescendo"
dynShapeWord$[8] = "double_arch"
spModeWord$[1] = "fixed"
spModeWord$[2] = "convergence"
spModeWord$[3] = "divergence"
spModeWord$[4] = "opposing"
spModeWord$[5] = "exchange"
spModeWord$[6] = "independent"
spModeWord$[7] = "custom"
spModeName$[1] = "Fixed"
spModeName$[2] = "Convergence"
spModeName$[3] = "Divergence"
spModeName$[4] = "Opposing Motion"
spModeName$[5] = "Position Exchange"
spModeName$[6] = "Independent"
spModeName$[7] = "Custom"
spShapeWord$[1] = "fixed"
spShapeWord$[2] = "linear"
spShapeWord$[3] = "smooth"
spShapeWord$[4] = "arch"
spShapeWord$[5] = "inverse_arch"
lifeWord$[1] = "off"
lifeWord$[2] = "emergence"
lifeWord$[3] = "dissolution"
lifeWord$[4] = "both"
lifeWord$[5] = "custom"
lifeName$[1] = "Off"
lifeName$[2] = "Emergence"
lifeName$[3] = "Dissolution"
lifeName$[4] = "Emergence and Dissolution"
lifeName$[5] = "Custom"
formalWord$[1] = "absolute"
formalWord$[2] = "source"
formalWord$[3] = "output"
formalWord$[4] = "memory"
formalWord$[5] = "session"
formalName$[1] = "Absolute Seconds"
formalName$[2] = "Relative to Source"
formalName$[3] = "Relative to Planned Output"
formalName$[4] = "Relative to Memory Span"
formalName$[5] = "Relative to Planned Session"

procedure cdStandards
    continuous_delay_architecture = cp_continuous_delay_architecture
    delay_distribution = cp_delay_distribution
    delay_base_s = cp_delay_base_s
    delay_ratio = cp_delay_ratio
    interval_gap_s = cp_interval_gap_s
    interval_step_s = cp_interval_step_s
    custom_delays_s$ = cp_custom_delays_s$
    random_min_s = cp_random_min_s
    random_max_s = cp_random_max_s
    dynamic_trajectory_mode = cp_dynamic_trajectory_mode
    dynamic_shape = cp_dynamic_shape
    dynamic_shapes$ = cp_dynamic_shapes$
    start_level_dB = cp_start_level_dB
    target_level_dB = cp_target_level_dB
    start_levels_dB$ = cp_start_levels_dB$
    target_levels_dB$ = cp_target_levels_dB$
    dynamic_start = cp_dynamic_start
    dynamic_duration = cp_dynamic_duration
    dynamic_starts$ = cp_dynamic_starts$
    dynamic_durations$ = cp_dynamic_durations$
    peak_position_percent = cp_peak_position_percent
    peak_positions_percent$ = cp_peak_positions_percent$
    competing_groups$ = cp_competing_groups$
    spatial_trajectory_mode = cp_spatial_trajectory_mode
    spatial_shape = cp_spatial_shape
    spatial_shapes$ = cp_spatial_shapes$
    start_positions$ = cp_start_positions$
    target_positions$ = cp_target_positions$
    spatial_start = cp_spatial_start
    spatial_duration = cp_spatial_duration
    spatial_starts$ = cp_spatial_starts$
    spatial_durations$ = cp_spatial_durations$
    layer_lifecycle = cp_layer_lifecycle
    first_entry = cp_first_entry
    entry_step = cp_entry_step
    entry_fade = cp_entry_fade
    first_exit = cp_first_exit
    exit_step = cp_exit_step
    exit_fade = cp_exit_fade
    entry_times$ = cp_entry_times$
    entry_fades$ = cp_entry_fades$
    exit_times$ = cp_exit_times$
    exit_fades$ = cp_exit_fades$
    formal_time_reference = cp_formal_time_reference
    live_prospective_duration_s = cp_live_prospective_duration_s
    if source = 1 and formal_time_reference <= 3
        # (live: the source length is unknown before STOP)
        formal_time_reference = 4
    endif
endproc

procedure cdGroupStandards
    # Standards in a group dialog: the values, not the modes chosen before
    .a = continuous_delay_architecture
    .d = delay_distribution
    .dm = dynamic_trajectory_mode
    .sm = spatial_trajectory_mode
    .lm = layer_lifecycle
    .fr = formal_time_reference
    @cdStandards
    continuous_delay_architecture = .a
    delay_distribution = .d
    dynamic_trajectory_mode = .dm
    spatial_trajectory_mode = .sm
    layer_lifecycle = .lm
    formal_time_reference = .fr
endproc

procedure cdSignature
    # every Continuous Delay Architecture value in one string (preset modified?)
    .s$ = string$ (continuous_delay_architecture) + "|" + string$ (delay_distribution) + "|" + fixed$ (delay_base_s, 4)
        ... + "|" + fixed$ (delay_ratio, 4) + "|" + fixed$ (interval_gap_s, 4) + "|" + fixed$ (interval_step_s, 4)
        ... + "|" + custom_delays_s$ + "|" + fixed$ (random_min_s, 3) + "|" + fixed$ (random_max_s, 3)
        ... + "|" + string$ (dynamic_trajectory_mode) + "|" + string$ (dynamic_shape) + "|" + dynamic_shapes$
        ... + "|" + fixed$ (start_level_dB, 3) + "|" + fixed$ (target_level_dB, 3) + "|" + start_levels_dB$
        ... + "|" + target_levels_dB$ + "|" + fixed$ (dynamic_start, 3) + "|" + fixed$ (dynamic_duration, 3)
        ... + "|" + dynamic_starts$ + "|" + dynamic_durations$ + "|" + fixed$ (peak_position_percent, 3)
        ... + "|" + peak_positions_percent$ + "|" + competing_groups$ + "|" + string$ (spatial_trajectory_mode)
        ... + "|" + string$ (spatial_shape) + "|" + spatial_shapes$ + "|" + start_positions$ + "|" + target_positions$
        ... + "|" + fixed$ (spatial_start, 3) + "|" + fixed$ (spatial_duration, 3) + "|" + spatial_starts$
        ... + "|" + spatial_durations$ + "|" + string$ (layer_lifecycle) + "|" + fixed$ (first_entry, 3)
        ... + "|" + fixed$ (entry_step, 3) + "|" + fixed$ (entry_fade, 3) + "|" + fixed$ (first_exit, 3)
        ... + "|" + fixed$ (exit_step, 3) + "|" + fixed$ (exit_fade, 3) + "|" + entry_times$ + "|" + entry_fades$
        ... + "|" + exit_times$ + "|" + exit_fades$ + "|" + string$ (formal_time_reference)
endproc

@cdStandards
@cdSignature
cdSigPreset$ = cdSignature.s$
if structure <> 3
    continuous_delay_architecture = 1
endif
if structure = 3 and (source = 1 or source = 2)
    # (1) the architecture and the components - nothing else in this dialog
    aclick = 2
    while aclick = 2
        beginPause: "Bolero Delay Machine " + version$ + " - Continuous Delay Architecture"
            comment: "Continuous delay only.  Classic: D_k = k x Interval_s (the memory follows the delays, never the reverse)."
            optionmenu: "Continuous_delay_architecture", continuous_delay_architecture
                option: "Classic (k x Interval_s)"
                option: "Independent Delays (temporal counterpoint)"
                option: "Process Counterpoint (+ dynamic, spatial, structural)"
            comment: "Independent Delays / Process Counterpoint: one fixed delay per layer"
            optionmenu: "Delay_distribution", delay_distribution
                option: "Equal (k x Interval_s)"
                option: "Custom (one value per layer)"
                option: "Geometric"
                option: "Fibonacci"
                option: "Expanding Intervals"
                option: "Contracting Intervals"
                option: "Seeded Random"
            comment: "Process Counterpoint only - Off / Fixed bypass the component:"
            optionmenu: "Dynamic_trajectory_mode", dynamic_trajectory_mode
                option: "Off"
                option: "Shared"
                option: "Independent"
                option: "Competing"
                option: "Custom Per Layer"
            optionmenu: "Spatial_trajectory_mode", spatial_trajectory_mode
                option: "Fixed"
                option: "Convergence"
                option: "Divergence"
                option: "Opposing Motion"
                option: "Position Exchange"
                option: "Independent"
                option: "Custom"
            optionmenu: "Layer_lifecycle", layer_lifecycle
                option: "Off"
                option: "Emergence"
                option: "Dissolution"
                option: "Emergence and Dissolution"
                option: "Custom"
            optionmenu: "Formal_time_reference", formal_time_reference
                option: "Absolute Seconds"
                option: "Relative to Source (offline)"
                option: "Relative to Planned Output (offline, before trimming)"
                option: "Relative to Memory Span"
                option: "Relative to Planned Session (live)"
        aclick = endPause: "Cancel", "Standards", "Continue", 3, 1
        if aclick = 1
            exitScript: "Cancelled."
        elsif aclick = 2
            @cdStandards
        endif
    endwhile
    if continuous_delay_architecture > 1
        # (2) unsupported combinations: explained, corrected only by an explicit choice
        cdBad$ = ""
        if compositional_process > 1
            cdBad$ = cdBad$ + "   Compositional process: Standard   (now " + procName$[compositional_process] + ")" + newline$
        endif
        if selection <> 4
            cdBad$ = cdBad$ + "   Selection: No selection   (now " + selNames$[selection] + ")" + newline$
        endif
        if quantization > 1
            cdBad$ = cdBad$ + "   Quantization: Off   (now " + quantName$[quantization] + ")" + newline$
        endif
        if continuous_delay_architecture = 2 and (dynamic_trajectory_mode > 1 or spatial_trajectory_mode > 1 or layer_lifecycle > 1)
            cdBad$ = cdBad$ + "   Independent Delays has no trajectories: Dynamic Off, Spatial Fixed, Lifecycle Off" + newline$
        endif
        if cdBad$ <> ""
            beginPause: "Bolero Delay Machine " + version$ + " - " + cdName$[continuous_delay_architecture] + ": settings not supported"
                comment: cdName$[continuous_delay_architecture] + " reads complete, continuous streams (no cell selection, no forgetting,"
                comment: "no onset quantization).  These settings are needed:"
                @splitBar: replace$ (cdBad$, newline$, "|", 0)
                for cdI to splitBar.n
                    if splitBar.f$[cdI] <> ""
                        comment: splitBar.f$[cdI]
                    endif
                endfor
                comment: "Nothing is changed unless you choose to."
            uclick = endPause: "Cancel", "Use Classic", "Apply these settings", 3, 1
            if uclick = 1
                exitScript: "Cancelled - nothing changed."
            elsif uclick = 2
                continuous_delay_architecture = 1
            else
                compositional_process = 1
                selection = 4
                quantization = 1
                if continuous_delay_architecture = 2
                    dynamic_trajectory_mode = 1
                    spatial_trajectory_mode = 1
                    layer_lifecycle = 1
                endif
            endif
        endif
    endif
    if continuous_delay_architecture > 1
        if continuous_delay_architecture = 2
            dynamic_trajectory_mode = 1
            spatial_trajectory_mode = 1
            layer_lifecycle = 1
        endif
        cdTrajOn = continuous_delay_architecture = 3 and (dynamic_trajectory_mode > 1 or spatial_trajectory_mode > 1 or layer_lifecycle > 1)
        fUnit$ = if formal_time_reference = 1 then "s" else "percent" fi
        # (3) Temporal + Formal Time
        tclick = 2
        while tclick = 2 and (delay_distribution > 1 or cdTrajOn)
            beginPause: "Bolero Delay Machine " + version$ + " - Temporal / Formal Time"
                if delay_distribution = 2
                    comment: "Custom: exactly one delay (s) per layer, R1 first; the order is kept (not sorted)."
                    sentence: "Custom_delays_s", custom_delays_s$
                elsif delay_distribution = 3
                    comment: "Geometric: D_k = Delay_base_s x Delay_ratio^(k-1)"
                    positive: "Delay_base_s", string$ (delay_base_s)
                    positive: "Delay_ratio", string$ (delay_ratio)
                elsif delay_distribution = 4
                    comment: "Fibonacci: D_k = Delay_base_s x 1, 2, 3, 5, 8, 13 ..."
                    positive: "Delay_base_s", string$ (delay_base_s)
                elsif delay_distribution = 5 or delay_distribution = 6
                    comment: "D_1 = Delay_base_s; the gap before R k = Interval_gap_s " + if delay_distribution = 5 then "+" else "-" fi + " (k-2) x Interval_step_s"
                    positive: "Delay_base_s", string$ (delay_base_s)
                    positive: "Interval_gap_s", string$ (interval_gap_s)
                    real: "Interval_step_s", string$ (interval_step_s)
                elsif delay_distribution = 7
                    comment: "Seeded Random: uniform between the limits, from Random_seed (Advanced), drawn once, not sorted"
                    positive: "Random_min_s", string$ (random_min_s)
                    positive: "Random_max_s", string$ (random_max_s)
                endif
                if cdTrajOn
                    comment: "Formal time: " + formalName$[formal_time_reference] + " - trajectory times in " + fUnit$
                    if formal_time_reference = 4 and source = 1
                        comment: "Live Memory Span: a planning reference from an explicit prospective input length"
                        positive: "Live_prospective_duration_s", string$ (live_prospective_duration_s)
                    elsif formal_time_reference = 5
                        positive: "Session_minutes", string$ (session_minutes)
                    endif
                endif
            tclick = endPause: "Cancel", "Standards", "Continue", 3, 1
            if tclick = 1
                exitScript: "Cancelled."
            elsif tclick = 2
                @cdGroupStandards
            endif
        endwhile
        if continuous_delay_architecture = 3 and dynamic_trajectory_mode > 1
            # (4) Dynamic Counterpoint
            dclick = 2
            while dclick = 2
                beginPause: "Bolero Delay Machine " + version$ + " - Dynamic Counterpoint (" + dynModeName$[dynamic_trajectory_mode] + ")"
                    comment: "Layer gain over formal time (raised cosine, holds its end values); the read position never changes."
                    comment: "The shape gives the direction between the two levels (crescendo low -> high, arch low -> high -> low ...)."
                    if dynamic_trajectory_mode = 3 or dynamic_trajectory_mode = 5
                        comment: "Shapes per layer (comma separated; Custom: empty = the shape below):"
                        sentence: "Dynamic_shapes", dynamic_shapes$
                    endif
                    optionmenu: "Dynamic_shape", dynamic_shape
                        option: "Constant"
                        option: "Crescendo"
                        option: "Decrescendo"
                        option: "Arch"
                        option: "Inverse Arch"
                        option: "Delayed Crescendo"
                        option: "Delayed Decrescendo"
                        option: "Double Arch"
                    real: "Start_level_dB", string$ (start_level_dB)
                    real: "Target_level_dB", string$ (target_level_dB)
                    real: "Dynamic_start", string$ (dynamic_start)
                    positive: "Dynamic_duration", string$ (dynamic_duration)
                    positive: "Peak_position_percent", string$ (peak_position_percent)
                    if dynamic_trajectory_mode = 4
                        comment: "Competing: group B takes the mirrored shape.  Groups (A/B per layer; empty = A, B, A, B ...):"
                        sentence: "Competing_groups", competing_groups$
                    elsif dynamic_trajectory_mode = 5
                        comment: "Per layer (comma separated, one value per layer; empty = the shared value above):"
                        sentence: "Start_levels_dB", start_levels_dB$
                        sentence: "Target_levels_dB", target_levels_dB$
                        sentence: "Dynamic_starts", dynamic_starts$
                        sentence: "Dynamic_durations", dynamic_durations$
                        sentence: "Peak_positions_percent", peak_positions_percent$
                    endif
                    comment: "Times in " + fUnit$ + " of " + formalName$[formal_time_reference] + "."
                dclick = endPause: "Cancel", "Standards", "Continue", 3, 1
                if dclick = 1
                    exitScript: "Cancelled."
                elsif dclick = 2
                    @cdGroupStandards
                endif
            endwhile
        endif
        if continuous_delay_architecture = 3 and spatial_trajectory_mode > 1
            # (5) Spatial Counterpoint (stereo pan, equal power; discrete routing keeps one channel per layer)
            sclick = 2
            while sclick = 2
                beginPause: "Bolero Delay Machine " + version$ + " - Spatial Counterpoint (" + spModeName$[spatial_trajectory_mode] + ")"
                    comment: "Pan -1 (left) ... +1 (right), equal power.  Stereo only: Discrete routing is not remapped."
                    optionmenu: "Spatial_shape", spatial_shape
                        option: "Fixed"
                        option: "Linear"
                        option: "Smooth"
                        option: "Arch (to the target and back)"
                        option: "Inverse Arch"
                    comment: "Shapes per layer (comma separated; empty = the shape above):"
                    sentence: "Spatial_shapes", spatial_shapes$
                    if spatial_trajectory_mode >= 6
                        comment: "Start and target positions, one per layer (required):"
                    else
                        comment: "Start and target positions (empty = the " + spModeName$[spatial_trajectory_mode] + " default):"
                    endif
                    sentence: "Start_positions", start_positions$
                    sentence: "Target_positions", target_positions$
                    real: "Spatial_start", string$ (spatial_start)
                    positive: "Spatial_duration", string$ (spatial_duration)
                    if spatial_trajectory_mode = 7
                        comment: "Custom timing per layer (empty = the shared values above):"
                        sentence: "Spatial_starts", spatial_starts$
                        sentence: "Spatial_durations", spatial_durations$
                    endif
                    comment: "Times in " + fUnit$ + " of " + formalName$[formal_time_reference] + "."
                sclick = endPause: "Cancel", "Standards", "Continue", 3, 1
                if sclick = 1
                    exitScript: "Cancelled."
                elsif sclick = 2
                    @cdGroupStandards
                endif
            endwhile
        endif
        if continuous_delay_architecture = 3 and layer_lifecycle > 1
            # (6) Structural Counterpoint
            lclick = 2
            while lclick = 2
                beginPause: "Bolero Delay Machine " + version$ + " - Structural Counterpoint (" + lifeName$[layer_lifecycle] + ")"
                    comment: "Entry = the start of the fade-in, Exit = the start of the fade-out (raised cosine)."
                    comment: "A silent layer keeps reading (never restarted); nothing sounds before it has been recorded."
                    if layer_lifecycle = 2 or layer_lifecycle = 4
                        comment: "Entry of R k = First_entry + (k-1) x Entry_step"
                        real: "First_entry", string$ (first_entry)
                        real: "Entry_step", string$ (entry_step)
                        positive: "Entry_fade", string$ (entry_fade)
                    endif
                    if layer_lifecycle = 3 or layer_lifecycle = 4
                        comment: "Exit of R k = First_exit + (k-1) x Exit_step"
                        real: "First_exit", string$ (first_exit)
                        real: "Exit_step", string$ (exit_step)
                        positive: "Exit_fade", string$ (exit_fade)
                    endif
                    if layer_lifecycle = 5
                        comment: "One value per layer (comma separated); a negative time = no entry / no exit:"
                        sentence: "Entry_times", entry_times$
                        sentence: "Entry_fades", entry_fades$
                        sentence: "Exit_times", exit_times$
                        sentence: "Exit_fades", exit_fades$
                        comment: "(empty fades = Entry_fade / Exit_fade: " + fixed$ (entry_fade, 1) + " / " + fixed$ (exit_fade, 1) + ")"
                    endif
                    comment: "Times in " + fUnit$ + " of " + formalName$[formal_time_reference] + "."
                lclick = endPause: "Cancel", "Standards", "Continue", 3, 1
                if lclick = 1
                    exitScript: "Cancelled."
                elsif lclick = 2
                    @cdGroupStandards
                endif
            endwhile
        endif
    endif
endif
@cdSignature
cdModified = cdSignature.s$ <> cdSigPreset$
cdArch = continuous_delay_architecture
if compositional_preset > 1
    cpModified = structure <> cp_structure or range_s <> cp_range_s or repetitions <> cp_repetitions
        ... or interval_s <> cp_interval_s or cell_s <> cp_cell_s or undercurrent_period_s <> cp_undercurrent_period_s
        ... or random_seed <> cp_random_seed or session_minutes <> cp_session_minutes or presetModified
    if compositional_process = 2
        cpModified = cpModified or memory_retention_percent <> cp_memory_retention_percent or forgetting_rate <> cp_forgetting_rate
    elsif compositional_process = 3
        cpModified = cpModified or temporal_trajectory <> cp_temporal_trajectory or target_interval_s <> cp_target_interval_s
            ... or transition_duration_s <> cp_transition_duration_s
    elsif compositional_process = 4
        cpModified = cpModified or response_strategy <> cp_response_strategy or activity_threshold_dB <> cp_activity_threshold_dB
            ... or maximum_wait_s <> cp_maximum_wait_s
    endif
    cpModified = cpModified or quantization <> cp_quantization or cdModified
        ... or event_boundary_articulation <> cp_event_boundary_articulation or cell_release_ms <> cp_cell_release_ms
        ... or (event_boundary_articulation = 5 and event_release_ms <> cp_event_release_ms)
    if quantization > 1
        cpModified = cpModified or grid_interval_s <> cp_grid_interval_s or grid_ratio <> cp_grid_ratio
            ... or grid_phase <> cp_grid_phase or quantization_direction <> cp_quantization_direction
            ... or quantization_trajectory <> cp_quantization_trajectory or start_strength <> cp_start_strength
            ... or target_strength <> cp_target_strength or quantization_transition_s <> cp_quantization_transition_s
        if quantization = 4
            cpModified = cpModified or custom_grid_intervals$ <> cp_custom_grid_intervals$
        endif
    endif
    presetLabel$ = compositionName$ + if cpModified then " (modified)" else "" fi
    presetDesc$ = "selection " + selNames$[selection] + " | cell " + fixed$ (cell_s, 2) + " s | crescendo " + fixed$ (crescendo_dB, 1) + " dB"
        ... + " | release event " + string$ (if event_boundary_articulation < 5 then articMs[event_boundary_articulation] else event_release_ms fi)
        ... + " / cell " + string$ (cell_release_ms) + " ms"
endif
procWordUsed$ = procWord$[compositional_process]
trajWord$ = if temporal_trajectory = 1 then "converge" else if temporal_trajectory = 2 then "diverge"
    ... else "arch" fi fi
saveWord$[1] = "off"
saveWord$[2] = "mix"
saveWord$[3] = "stems"
saveWord$[4] = "both"
saveName$[1] = "Off"
saveName$[2] = "Stereo Mix"
saveName$[3] = "Separate Repetitions"
saveName$[4] = "Stereo Mix + Separate Repetitions"
saveWordUsed$ = saveWord$[save_performance]
if output_routing = 2 and save_performance <> 1
    saveName$[2] = "Mix (" + string$ (repetitions) + " routed channels)"
    saveName$[4] = "Mix (" + string$ (repetitions) + " routed channels) + Separate Repetitions"
endif
saveDir$ = save_folder$
if saveDir$ = "" and save_performance > 1
    createFolder: homeDirectory$ + "/Documents"
    saveDir$ = homeDirectory$ + "/Documents/Bolero_Recordings"
endif
if save_performance > 1
    createFolder: saveDir$
endif
processLabel$ = procName$[compositional_process]
processDesc$ = ""
if compositional_process = 2
    processDesc$ = fixed$ (memory_retention_percent, 0) + "% still remembered by R" + string$ (repetitions)
        ... + ", rate " + fixed$ (forgetting_rate, 2)
elsif compositional_process = 3
    processDesc$ = if temporal_trajectory = 1 then "converge" else if temporal_trajectory = 2 then
        ... "diverge" else "converge - diverge" fi fi + ": spacing " + fixed$ (interval_s, 2) + " -> "
        ... + fixed$ (target_interval_s, 2) + " s over " + fixed$ (transition_duration_s, 0) + " s"
elsif compositional_process = 4
    processDesc$ = if response_strategy = 1 then "release in silence" else "answer a new gesture" fi
        ... + ", threshold " + fixed$ (activity_threshold_dB, 0) + " dBFS, wait <= "
        ... + fixed$ (maximum_wait_s, 1) + " s"
endif

# ---- v0.9 temporal articulation ----
eventReleaseUsed = if event_boundary_articulation < 5 then articMs[event_boundary_articulation] else event_release_ms fi
if eventReleaseUsed < 10 or eventReleaseUsed > 2000
    exitScript: "Event_release_ms must lie between 10 ms (the anti-click edge) and 2000 ms."
endif
if cell_release_ms < 15 or cell_release_ms > 2000
    exitScript: "Cell_release_ms must lie between 15 ms (the existing gate) and 2000 ms."
endif
articDesc$ = "event " + articName$[event_boundary_articulation] + " " + fixed$ (eventReleaseUsed, 0) + " ms, cell "
    ... + if cell_release_ms <= 15 then "15 ms gate" else fixed$ (min (cell_release_ms, 1000 * cell_s), 0) + " ms"
    ... + if cell_release_ms > 1000 * cell_s then " (limited to the cell)" else "" fi fi

isLive = source = 1
isSel = source = 2
isDev = source = 3
isChk = source = 4
# ---- v0.9 temporal organisation: a short description, then the checks ----
quantLabel$ = quantName$[quantization]
quantDesc$ = ""
if quantization > 1
    if quantization = 2
        quantDesc$ = "grid " + fixed$ (grid_interval_s, 3) + " s"
    elsif quantization = 3
        quantDesc$ = "grids " + fixed$ (grid_interval_s, 3) + " s x " + fixed$ (grid_ratio, 2) + "^(k-1)"
    else
        quantDesc$ = "grids " + custom_grid_intervals$ + " s"
    endif
    quantDesc$ = quantDesc$ + ", " + phaseWord$[grid_phase] + ", " + if quantization_direction = 1
        ... then "forward" else "nearest" fi + ", " + qtrajName$[quantization_trajectory]
    if quantization_trajectory = 1
        quantDesc$ = quantDesc$ + " " + fixed$ (start_strength, 0) + " %"
    else
        quantDesc$ = quantDesc$ + " " + fixed$ (start_strength, 0) + " -> " + fixed$ (target_strength, 0)
            ... + " % over " + fixed$ (quantization_transition_s, 0) + " s entered"
    endif
endif
if quantization > 1 and (isLive or isSel)
    if structure = 3
        exitScript: "Quantization needs Structure Loop or Block." + newline$
            ... + "The continuous delay reads one running memory at fixed distances: moving a return's onset" + newline$
            ... + "would mean jumping the read position or changing the read speed - not done."
    endif
    if quantization = 4
        qTok$ = replace$ (replace$ (custom_grid_intervals$, ",", " ", 0), ";", " ", 0)
        qTok$ = replace_regex$ (replace_regex$ (qTok$, "^ +| +$", "", 0), " +", " ", 0)
        qnTok = 0
        if qTok$ <> ""
            qnTok = 1 + length (replace_regex$ (qTok$, "[^ ]", "", 0))
        endif
        if qnTok <> repetitions
            exitScript: "Custom Grids: " + string$ (qnTok) + " interval(s) entered for " + string$ (repetitions)
                ... + " repetitions." + newline$ + "Enter exactly one interval per repetition (R1 first) - "
                ... + "missing values are never filled in."
        endif
    endif
    if start_strength < 0 or start_strength > 100 or target_strength < 0 or target_strength > 100
        exitScript: "Start_strength and Target_strength are percentages: 0 ... 100."
    endif
    if quantization_trajectory = 2 and target_strength <= start_strength
        exitScript: "Crystallization moves towards the grid: Target_strength (" + fixed$ (target_strength, 0)
            ... + ") must be HIGHER than Start_strength (" + fixed$ (start_strength, 0) + ")."
    elsif quantization_trajectory = 3 and target_strength >= start_strength
        exitScript: "Dissolution moves towards free time: Target_strength (" + fixed$ (target_strength, 0)
            ... + ") must be LOWER than Start_strength (" + fixed$ (start_strength, 0) + ")."
    elsif quantization_trajectory > 3 and target_strength = start_strength
        exitScript: qtrajName$[quantization_trajectory] + " needs Target_strength different from Start_strength."
    endif
endif
# ---- v0.8: unsupported combinations are refused, never changed silently ----
if (compositional_process = 3 or compositional_process = 4) and structure = 3 and (isLive or isSel)
    exitScript: processLabel$ + " needs Structure Loop or Block." + newline$
        ... + "In the continuous delay every repetition reads one running memory: moving the" + newline$
        ... + "returns would mean changing the read speed (time stretching) - not done."
endif
if compositional_process = 3 and (isLive or isSel)
    if temporal_trajectory = 2 and target_interval_s <= interval_s
        exitScript: "Diverge: Target_interval_s (" + fixed$ (target_interval_s, 2)
            ... + " s) must be LONGER than Interval_s (" + fixed$ (interval_s, 2) + " s)."
    elsif temporal_trajectory <> 2 and target_interval_s >= interval_s
        exitScript: "Converge: Target_interval_s (" + fixed$ (target_interval_s, 2)
            ... + " s) must be SHORTER than Interval_s (" + fixed$ (interval_s, 2) + " s)."
    endif
endif
if isLive and compositional_process = 4 and feedback_protection = 1
    exitScript: "Responsive Memory needs Feedback_protection = Adaptive (Advanced Settings):" + newline$
        ... + "without it the loudspeakers' sound at the microphone would be taken for the performer."
endif
if isLive and output_routing = 2 and feedback_protection = 2
    exitScript: "Discrete multichannel routing is not available live with the leakage protection." + newline$
        ... + "The protection's model and calibration know two loudspeakers; with " + string$ (repetitions)
        ... + " independent" + newline$ + "loudspeakers it has not been validated, so it is not offered." + newline$
        ... + "Either: Output_routing = Stereo (and Save performance = Separate Repetitions for "
        ... + string$ (repetitions) + " channels)," + newline$
        ... + "or set Feedback_protection = Off yourself if the microphone cannot hear the loudspeakers" + newline$
        ... + "(headphones, isolated booth, line input).  Offline (Selected Sound) discrete rendering works."
endif
if repetitions > 8
    exitScript: "Repetitions: at most 8."
endif
if isLive and praatVersion < 6434
    exitScript: "Live mode needs Praat 6.4.34 or newer (clock, sleep, Demo input)." + newline$
        ... + "This is Praat " + praatVersion$ + ". Use Selected Sound, or run from CMD:" + newline$
        ... + "python bolero_delay.py run"
endif
if isSel
    if numberOfSelected ("Sound") <> 1
        exitScript: "Source is Selected Sound: select exactly one Sound object."
    endif
    srcSound = selected ("Sound")
    srcName$ = selected$ ("Sound")
endif

selWord$ = "undercurrent"
if selection = 1
    selWord$ = "chance"
elsif selection = 2
    selWord$ = "rules"
elsif selection = 4
    selWord$ = "none"
endif
structWord$ = "loop"
if structure = 2
    structWord$ = "block"
elsif structure = 3
    structWord$ = "delay"
endif
if structure <= 2
    intervalUsed = max (0.5, min (interval_s, 4 * range_s))
else
    # v0.10: the memory follows the delays - Interval_s is never reduced
    intervalUsed = max (0.5, interval_s)
endif

# ---- engine ----
pyScript$ = ""
c1$ = preferencesDirectory$ + "/plugin_AudioTools/py/bolero_delay.py"
c2$ = defaultDirectory$ + "/../py/bolero_delay.py"
c3$ = defaultDirectory$ + "/bolero_delay.py"
for i to 3
    c$ = c'i'$
    if pyScript$ = "" and fileReadable (c$)
        pyScript$ = c$
    endif
endfor
if pyScript$ = ""
    exitScript: "Cannot find bolero_delay.py in plugin_AudioTools/py/ or next to this script."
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
session$ = base$ + "/AudioTools_BD_" + sessionId$
probe$ = base$ + "/AudioTools_BD_probe_" + sessionId$ + ".txt"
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
    exitScript: "bolero_delay.py is version " + engineVersion$ + ", this script is " + version$
        ... + "." + newline$ + "Replace the Python file at:" + newline$ + pyScript$
endif
nocheck runSubprocess: python$, pyScript$, "cleanup-stale", "--base", base$
createFolder: session$
if not folderExists (session$)
    exitScript: "Cannot create the session folder " + session$
endif

# ---- lane colours (repetition 1..8) ----
laneR[1] = 0.20
laneG[1] = 0.40
laneB[1] = 0.80
laneR[2] = 0.55
laneG[2] = 0.60
laneB[2] = 0.20
laneR[3] = 0.90
laneG[3] = 0.55
laneB[3] = 0.15
laneR[4] = 0.75
laneG[4] = 0.25
laneB[4] = 0.65
laneR[5] = 0.15
laneG[5] = 0.60
laneB[5] = 0.55
laneR[6] = 0.80
laneG[6] = 0.25
laneB[6] = 0.25
laneR[7] = 0.45
laneG[7] = 0.45
laneB[7] = 0.50
laneR[8] = 0.30
laneG[8] = 0.30
laneB[8] = 0.42

laneLeftToRight = 0
blockS = range_s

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
    appendFileLine: .file$, "--range"
    appendFileLine: .file$, fixed$ (range_s, 3)
    appendFileLine: .file$, "--reps"
    appendFileLine: .file$, string$ (repetitions)
    appendFileLine: .file$, "--interval"
    appendFileLine: .file$, fixed$ (interval_s, 4)
    appendFileLine: .file$, "--cell"
    appendFileLine: .file$, fixed$ (cell_s, 4)
    appendFileLine: .file$, "--selection"
    appendFileLine: .file$, selWord$
    appendFileLine: .file$, "--crescendo"
    appendFileLine: .file$, fixed$ (crescendo_dB, 3)
    appendFileLine: .file$, "--dry-db"
    appendFileLine: .file$, fixed$ (dry_level_dB, 3)
    appendFileLine: .file$, "--wet-db"
    appendFileLine: .file$, fixed$ (wet_level_dB, 3)
    appendFileLine: .file$, "--period"
    appendFileLine: .file$, fixed$ (undercurrent_period_s, 3)
    appendFileLine: .file$, "--seed"
    appendFileLine: .file$, string$ (random_seed)
    appendFileLine: .file$, "--structure"
    appendFileLine: .file$, structWord$
    appendFileLine: .file$, "--normalize"
    appendFileLine: .file$, string$ (normalize_level)
    appendFileLine: .file$, "--first-db"
    appendFileLine: .file$, fixed$ (first_repetition_dB, 3)
    appendFileLine: .file$, "--density"
    appendFileLine: .file$, fixed$ (density_compensation, 3)
    # v0.8
    appendFileLine: .file$, "--process"
    appendFileLine: .file$, procWordUsed$
    appendFileLine: .file$, "--retention"
    appendFileLine: .file$, fixed$ (memory_retention_percent, 3)
    appendFileLine: .file$, "--forget-rate"
    appendFileLine: .file$, fixed$ (forgetting_rate, 4)
    appendFileLine: .file$, "--trajectory"
    appendFileLine: .file$, trajWord$
    appendFileLine: .file$, "--target"
    appendFileLine: .file$, fixed$ (target_interval_s, 4)
    appendFileLine: .file$, "--transition"
    appendFileLine: .file$, fixed$ (transition_duration_s, 3)
    appendFileLine: .file$, "--resp-strategy"
    appendFileLine: .file$, if response_strategy = 1 then "silence" else "onset" fi
    appendFileLine: .file$, "--resp-threshold"
    appendFileLine: .file$, fixed$ (activity_threshold_dB, 2)
    appendFileLine: .file$, "--max-wait"
    appendFileLine: .file$, fixed$ (maximum_wait_s, 3)
    appendFileLine: .file$, "--routing"
    appendFileLine: .file$, if output_routing = 2 then "discrete" else "stereo" fi
    appendFileLine: .file$, "--save-mode"
    appendFileLine: .file$, saveWordUsed$
    appendFileLine: .file$, "--save-dir"
    appendFileLine: .file$, if saveDir$ = "" then "." else saveDir$ fi
    appendFileLine: .file$, "--preset-name"
    appendFileLine: .file$, presetLabel$
    # v0.9 temporal organisation
    appendFileLine: .file$, "--quant"
    appendFileLine: .file$, quantWord$[quantization]
    appendFileLine: .file$, "--grid"
    appendFileLine: .file$, fixed$ (grid_interval_s, 5)
    appendFileLine: .file$, "--grid-ratio"
    appendFileLine: .file$, fixed$ (grid_ratio, 5)
    appendFileLine: .file$, "--custom-grids"
    appendFileLine: .file$, if quantization = 4 then custom_grid_intervals$ else "0.5" fi
    appendFileLine: .file$, "--grid-phase"
    appendFileLine: .file$, phaseWord$[grid_phase]
    appendFileLine: .file$, "--quant-dir"
    appendFileLine: .file$, if quantization_direction = 1 then "forward" else "nearest" fi
    appendFileLine: .file$, "--q-traj"
    appendFileLine: .file$, qtrajWord$[quantization_trajectory]
    appendFileLine: .file$, "--q-start"
    appendFileLine: .file$, fixed$ (start_strength, 3)
    appendFileLine: .file$, "--q-target"
    appendFileLine: .file$, fixed$ (target_strength, 3)
    appendFileLine: .file$, "--q-transition"
    appendFileLine: .file$, fixed$ (quantization_transition_s, 3)
    # v0.9 offline composition (the live engine ignores these)
    appendFileLine: .file$, "--out-mode"
    appendFileLine: .file$, odWord$[offline_duration]
    appendFileLine: .file$, "--target-out"
    appendFileLine: .file$, fixed$ (target_output_duration_s, 3)
    appendFileLine: .file$, "--fixed-overrun"
    appendFileLine: .file$, fxWord$[if_returns_exceed_the_window]
    appendFileLine: .file$, "--process-timing"
    appendFileLine: .file$, ptWord$[process_timing]
    appendFileLine: .file$, "--process-pct"
    appendFileLine: .file$, fixed$ (process_duration_percent, 3)
    appendFileLine: .file$, "--trim-lead"
    appendFileLine: .file$, string$ (trim_leading_engine_silence)
    appendFileLine: .file$, "--trim-trail"
    appendFileLine: .file$, string$ (trim_trailing_engine_silence)
    # v0.9 temporal articulation
    appendFileLine: .file$, "--event-release-ms"
    appendFileLine: .file$, fixed$ (eventReleaseUsed, 3)
    appendFileLine: .file$, "--cell-release-ms"
    appendFileLine: .file$, fixed$ (cell_release_ms, 3)
    # v0.10 continuous-delay architecture (lists as --name=value: values may begin with "-")
    appendFileLine: .file$, "--cd-arch"
    appendFileLine: .file$, cdWord$[continuous_delay_architecture]
    appendFileLine: .file$, "--delay-dist"
    appendFileLine: .file$, distWord$[delay_distribution]
    appendFileLine: .file$, "--delay-base"
    appendFileLine: .file$, fixed$ (delay_base_s, 4)
    appendFileLine: .file$, "--delay-ratio"
    appendFileLine: .file$, fixed$ (delay_ratio, 5)
    appendFileLine: .file$, "--delay-gap"
    appendFileLine: .file$, fixed$ (interval_gap_s, 4)
    appendFileLine: .file$, "--delay-gap-step=" + fixed$ (interval_step_s, 4)
    appendFileLine: .file$, "--delay-list=" + custom_delays_s$
    appendFileLine: .file$, "--delay-rand-min"
    appendFileLine: .file$, fixed$ (random_min_s, 3)
    appendFileLine: .file$, "--delay-rand-max"
    appendFileLine: .file$, fixed$ (random_max_s, 3)
    appendFileLine: .file$, "--dyn-mode"
    appendFileLine: .file$, dynModeWord$[dynamic_trajectory_mode]
    appendFileLine: .file$, "--dyn-shape"
    appendFileLine: .file$, dynShapeWord$[dynamic_shape]
    appendFileLine: .file$, "--dyn-shapes=" + dynamic_shapes$
    appendFileLine: .file$, "--dyn-start-db=" + fixed$ (start_level_dB, 3)
    appendFileLine: .file$, "--dyn-target-db=" + fixed$ (target_level_dB, 3)
    appendFileLine: .file$, "--dyn-starts=" + start_levels_dB$
    appendFileLine: .file$, "--dyn-targets=" + target_levels_dB$
    appendFileLine: .file$, "--dyn-t0=" + fixed$ (dynamic_start, 4)
    appendFileLine: .file$, "--dyn-dur=" + fixed$ (dynamic_duration, 4)
    appendFileLine: .file$, "--dyn-t0s=" + dynamic_starts$
    appendFileLine: .file$, "--dyn-durs=" + dynamic_durations$
    appendFileLine: .file$, "--dyn-peak=" + fixed$ (peak_position_percent, 3)
    appendFileLine: .file$, "--dyn-peaks=" + peak_positions_percent$
    appendFileLine: .file$, "--dyn-groups=" + competing_groups$
    appendFileLine: .file$, "--sp-mode"
    appendFileLine: .file$, spModeWord$[spatial_trajectory_mode]
    appendFileLine: .file$, "--sp-shape"
    appendFileLine: .file$, spShapeWord$[spatial_shape]
    appendFileLine: .file$, "--sp-shapes=" + spatial_shapes$
    appendFileLine: .file$, "--sp-starts=" + start_positions$
    appendFileLine: .file$, "--sp-targets=" + target_positions$
    appendFileLine: .file$, "--sp-t0=" + fixed$ (spatial_start, 4)
    appendFileLine: .file$, "--sp-dur=" + fixed$ (spatial_duration, 4)
    appendFileLine: .file$, "--sp-t0s=" + spatial_starts$
    appendFileLine: .file$, "--sp-durs=" + spatial_durations$
    appendFileLine: .file$, "--life-mode"
    appendFileLine: .file$, lifeWord$[layer_lifecycle]
    appendFileLine: .file$, "--life-in-first=" + fixed$ (first_entry, 4)
    appendFileLine: .file$, "--life-in-step=" + fixed$ (entry_step, 4)
    appendFileLine: .file$, "--life-in-fade=" + fixed$ (entry_fade, 4)
    appendFileLine: .file$, "--life-out-first=" + fixed$ (first_exit, 4)
    appendFileLine: .file$, "--life-out-step=" + fixed$ (exit_step, 4)
    appendFileLine: .file$, "--life-out-fade=" + fixed$ (exit_fade, 4)
    appendFileLine: .file$, "--life-entry=" + entry_times$
    appendFileLine: .file$, "--life-entry-fade=" + entry_fades$
    appendFileLine: .file$, "--life-exit=" + exit_times$
    appendFileLine: .file$, "--life-exit-fade=" + exit_fades$
    appendFileLine: .file$, "--formal-ref"
    appendFileLine: .file$, formalWord$[formal_time_reference]
    appendFileLine: .file$, "--live-source-s"
    appendFileLine: .file$, fixed$ (live_prospective_duration_s, 3)
endproc

procedure cdLayer: .p$, .k
    # v0.10: one review line of the engine: D|dynamics|spatial|entry|exit|available|audible|notes
    @splitBar: extractLine$ (.p$, newline$ + "cd_layer" + string$ (.k) + "=")
    for .i to 8
        .f$[.i] = if .i <= splitBar.n then splitBar.f$[.i] else "" fi
    endfor
    .dly = number (.f$[1])
endproc

procedure cdReview: .p$, .live
    # the per-layer review (effective values, formal-clock conversions, memory)
    .n = 0
    .n += 1
    .l$[.n] = cdName$[continuous_delay_architecture] + "  |  delays " + distName$[delay_distribution]
        ... + ": requested " + replace$ (extractLine$ (.p$, newline$ + "cd_delays_req="), ",", " / ", 0)
        ... + " s, effective " + replace$ (extractLine$ (.p$, newline$ + "cd_delays_eff="), ",", " / ", 0) + " s"
    .n += 1
    .l$[.n] = "Memory: " + extractLine$ (.p$, newline$ + "cd_mem_required_s=") + " s = "
        ... + extractLine$ (.p$, newline$ + "cd_mem_mb=") + " MB (limit " + extractLine$ (.p$, newline$ + "cd_mem_limit_mb=")
        ... + " MB) - allocated for the longest delay, no delay shortened"
    .fl$ = extractLine$ (.p$, newline$ + "cd_formal_label=")
    if .fl$ <> ""
        .n += 1
        .l$[.n] = "Formal time: " + .fl$
    endif
    .ne$ = extractLine$ (.p$, newline$ + "cd_natural_end_s=")
    if .ne$ <> ""
        .n += 1
        .l$[.n] = "Natural end = T + Dmax = " + .ne$ + " s" + if .live then " (prospective)" else " (before trimming)" fi
    endif
    .n += 1
    .l$[.n] = "Layer | Delay | Dynamics | Spatial path | Entry | Exit | audible span (s)"
    .notes$ = ""
    for .k to repetitions
        @cdLayer: .p$, .k
        .n += 1
        .l$[.n] = "R" + string$ (.k) + " | " + fixed$ (cdLayer.dly, 3) + " s | " + cdLayer.f$[2] + " | " + cdLayer.f$[3]
            ... + " | " + cdLayer.f$[4] + " | " + cdLayer.f$[5] + " | " + cdLayer.f$[7]
        if cdLayer.f$[8] <> ""
            .notes$ = .notes$ + "R" + string$ (.k) + ": " + cdLayer.f$[8] + newline$
        endif
    endfor
    .txt$ = ""
    for .i to .n
        .txt$ = .txt$ + .l$[.i] + newline$
    endfor
    .txt$ = .txt$ + .notes$
endproc

procedure cdReviewPause: .p$, .live, .go$
    @cdReview: .p$, .live
    beginPause: "Bolero Delay Machine " + version$ + " - review: " + presetLabel$
        for .i to cdReview.n
            comment: cdReview.l$[.i]
        endfor
        if cdReview.notes$ <> ""
            @splitBar: replace$ (cdReview.notes$, newline$, "|", 0)
            for .i to splitBar.n
                if splitBar.f$[.i] <> ""
                    comment: splitBar.f$[.i]
                endif
            endfor
        endif
        comment: if .live then "READY: the engine starts and waits for START (nothing is recorded before START)." else "Render: nothing is saved automatically." fi
    .c = endPause: "Cancel", .go$, 2, 1
    if .c = 1
        @cleanup
        exitScript: "Cancelled at the review - nothing " + if .live then "started." else "rendered." fi
    endif
endproc

procedure drawProcessScore
    # v0.10 Continuous Process Score (offline): A temporal, B dynamic,
    # C spatial, D lifecycle, E composite, summary.  Every value comes from
    # the engine (the summary and decisions_process.tsv).
    Erase all
    .nR = repetitions
    .yA0 = 1.05
    .yA1 = .yA0 + 0.30 * (.nR + 1)
    .yB0 = .yA1 + 0.45
    .yB1 = .yB0 + 1.05
    .yC0 = .yB1 + 0.45
    .yC1 = .yC0 + 1.05
    .yD0 = .yC1 + 0.45
    .yD1 = .yD0 + 0.22 * .nR
    .yE0 = .yD1 + 0.45
    .yE1 = .yE0 + 0.95
    .yS0 = .yE1 + 0.50
    .yS1 = .yS0 + 0.95 + 0.19 * .nR
    .tEnd = tOut
    .srcEnd = tIn - leadS
    .natEnd = number (extractLine$ (sm$, newline$ + "cd_natural_end_s=")) - leadS
    .step = 10 ^ floor (log10 (max (.tEnd, 1e-3)))
    if .tEnd / .step < 2.5
        .step = .step / 5
    elsif .tEnd / .step < 5
        .step = .step / 2
    endif
    # ---- title ----
    Font size: 13
    Select inner viewport: 0, 8, 0, 0.75
    Axes: 0, 1, 0, 1
    Colour: "{0.20, 0.20, 0.30}"
    @label: srcName$
    Text: 0.5, "centre", 0.72, "half", "##Continuous Process Score##  -  " + label.s$
    Font size: 7
    @label: presetLabel$
    Text: 0.5, "centre", 0.22, "half", "Bolero Delay Machine " + version$ + "   |   ##" + label.s$ + "##   |   "
        ... + cdName$[continuous_delay_architecture] + "   |   " + string$ (.nR) + " layers   |   formal time: "
        ... + formalName$[formal_time_reference]
    # ---- A temporal ----
    Font size: 7
    Select inner viewport: 0.6, 7.7, .yA0, .yA1
    Axes: 0, .tEnd, 0, .nR + 1
    Paint rectangle: "{1.00, 1.00, 1.00}", 0, .tEnd, 0, .nR + 1
    .a = max (0, -leadS)
    .b = min (.tEnd, .srcEnd)
    if .b > .a
        Paint rectangle: "{0.78, 0.78, 0.86}", .a, .b, .nR + 0.2, .nR + 0.8
    endif
    for .k to .nR
        @cdLayer: sm$, .k
        .dk = cdLayer.dly
        .y0 = .nR - .k + 0.2
        .y1 = .nR - .k + 0.8
        .a = max (0, .dk - leadS)
        .b = min (.tEnd, .dk + tIn - leadS)
        .m = min (.b, max (.a, .srcEnd))
        if .m > .a
            @shade: .k, 5
            Paint rectangle: shade.c$, .a, .m, .y0, .y1
        endif
        if .b > .m
            # the memory tail: still sounding after the source has ended
            @shade: .k, 1
            Paint rectangle: shade.c$, .m, .b, .y0, .y1
        endif
        if .b > .a
            # the reading position: source time 0 at D_k ... T at T + D_k
            @laneColour: .k
            Colour: laneColour.c$
            .r0 = .y0 + (.a - (.dk - leadS)) / tIn * (.y1 - .y0)
            .r1 = .y0 + (.b - (.dk - leadS)) / tIn * (.y1 - .y0)
            Draw line: .a, .r0, .b, .r1
        endif
    endfor
    Colour: "{0.75, 0.20, 0.20}"
    Dotted line
    if .srcEnd > 0 and .srcEnd < .tEnd
        Draw line: .srcEnd, 0, .srcEnd, .nR + 1
    endif
    Colour: "{0.20, 0.50, 0.25}"
    if .natEnd > 0 and .natEnd <= .tEnd + 0.001
        Draw line: .natEnd, 0, .natEnd, .nR + 1
    endif
    Solid line
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Text top: "no", "##A  Temporal##  -  layer k reads the source at the fixed distance D_k (diagonal = read position; pale = memory tail; red: source ends, green: natural end)"
    Marks bottom every: 1, .step, "yes", "yes", "no"
    Select inner viewport: 0.6, 7.7, .yA0, .yA1
    Axes: 0, 1, 0, .nR + 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: -0.005, "right", .nR + 0.5, "half", "source"
    for .k to .nR
        @cdLayer: sm$, .k
        @laneColour: .k
        Colour: laneColour.c$
        Text: -0.005, "right", .nR - .k + 0.5, "half", "R" + string$ (.k) + "  " + fixed$ (cdLayer.dly, 1) + " s"
    endfor
    # ---- B dynamic ----
    .lo = -40
    .hi = 6
    Select inner viewport: 0.6, 7.7, .yB0, .yB1
    Axes: 0, .tEnd, .lo, .hi
    Colour: "{0.85, 0.85, 0.85}"
    Dotted line
    Draw line: 0, 0, .tEnd, 0
    Draw line: 0, -30, .tEnd, -30
    Solid line
    if dynamic_trajectory_mode > 1 and continuous_delay_architecture = 3
        @cdCurves: "dyn", .lo, .hi
    endif
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Text top: "no", "##B  Dynamic##  -  " + if dynamic_trajectory_mode > 1 and continuous_delay_architecture = 3 then
        ... dynModeName$[dynamic_trajectory_mode] + ": layer level in dB over formal time (solid = material available)"
        ... else "Off: every layer keeps its static gain" fi
    Marks left every: 1, 10, "yes", "yes", "no"
    # ---- C spatial ----
    Select inner viewport: 0.6, 7.7, .yC0, .yC1
    Axes: 0, .tEnd, -1.1, 1.1
    Colour: "{0.85, 0.85, 0.85}"
    Dotted line
    Draw line: 0, 0, .tEnd, 0
    Solid line
    @cdCurves: "pan", -1.1, 1.1
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Text top: "no", "##C  Spatial##  -  " + if output_routing = 2 then "discrete routing: one channel per layer (no pan)"
        ... else spModeName$[spatial_trajectory_mode] + ": equal-power position, -1 left ... +1 right" fi
    Marks left every: 1, 1, "yes", "yes", "no"
    # ---- D lifecycle ----
    Select inner viewport: 0.6, 7.7, .yD0, .yD1
    Axes: 0, .tEnd, 0, .nR
    Paint rectangle: "{1.00, 1.00, 1.00}", 0, .tEnd, 0, .nR
    @cdLifeRows: .nR
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Text top: "no", "##D  Structural##  -  white: not yet / no longer available;  grey: available but silent (lifecycle);  colour: audible (darker = fuller)"
    # ---- E composite ----
    selectObject: result
    .mx = Get maximum: 0, 0, "None"
    .mn = Get minimum: 0, 0, "None"
    .rg = max (abs (.mx), abs (.mn), 1e-6)
    Select inner viewport: 0.6, 7.7, .yE0, .yE1
    Axes: 0, .tEnd, -.rg, .rg
    Colour: "{0.30, 0.30, 0.40}"
    Draw: 0, .tEnd, -.rg, .rg, "no", "curve"
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Text top: "no", "##E  Composite##  -  the result (" + if nOutCh = 2 then "stereo" else string$ (nOutCh) + " channels" fi
        ... + "), on the same timeline as A - D"
    Marks bottom every: 1, .step, "yes", "yes", "no"
    Text bottom: "yes", "Time in the result (s)"
    # ---- summary ----
    Select inner viewport: 0.6, 7.7, .yS0, .yS1
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.15, 0.15, 0.20}"
    Font size: 7
    .ln = 0
    .ln += 1
    @cdSumLine: .ln, "##Delays## " + replace$ (extractLine$ (sm$, newline$ + "cd_delays_eff="), ",", " / ", 0)
        ... + " s (" + distName$[delay_distribution] + ")   |   ##memory## " + extractLine$ (sm$, newline$ + "cd_mem_required_s=")
        ... + " s = " + extractLine$ (sm$, newline$ + "cd_mem_mb=") + " MB, nothing shortened"
    .ln += 1
    @cdSumLine: .ln, "##Formal time## " + extractLine$ (sm$, newline$ + "cd_formal_label=")
    .ln += 1
    @cdSumLine: .ln, "##Source## " + fixed$ (tIn, 2) + " s  ->  ##result## " + fixed$ (tOut, 2) + " s   (natural end T + Dmax = "
        ... + extractLine$ (sm$, newline$ + "cd_natural_end_s=") + " s; trimmed " + extractLine$ (sm$, newline$ + "trim_leading_s=")
        ... + " s before, " + extractLine$ (sm$, newline$ + "trim_trailing_s=") + " s after)"
    .ln += 1
    @cdSumLine: .ln, "##Audible layers## " + extractLine$ (sm$, newline$ + "cd_audible=") + "   |   peak " + fixed$ (peak, 3)
        ... + ", limiter " + limDb$ + " dB, clipped " + clipped$ + "   |   normalisation " + if normalize_level then "on" else "off" fi
        ... + ", density " + fixed$ (density_compensation, 2)
    for .k to .nR
        @cdLayer: sm$, .k
        .ln += 1
        .s$ = "R" + string$ (.k) + "   " + replace_regex$ (cdLayer.f$[2], " @.*", "", 0) + "   |   pan "
            ... + replace_regex$ (cdLayer.f$[3], " @.*", "", 0) + "   |   entry " + cdLayer.f$[4] + "   |   exit " + cdLayer.f$[5]
            ... + if cdLayer.f$[8] <> "" then "   |   (see the notes in Info)" else "" fi
        @label: .s$
        @cdSumLine: .ln, label.s$
    endfor
    Select inner viewport: 0.6, 7.7, .yS0, .yS1
    Axes: 0, 1, 0, 1
    Colour: "{0.00, 0.00, 0.00}"
    Draw inner box
    Select outer viewport: 0, 8, 0, .yS1 + 0.15
endproc

procedure cdSumLine: .i, .t$
    Select inner viewport: 0.6, 7.7, drawProcessScore.yS0, drawProcessScore.yS1
    Axes: 0, 1, 0, 1
    Colour: "{0.15, 0.15, 0.20}"
    Text: 0.01, "left", 1 - (.i - 0.5) / (4 + repetitions), "half", .t$
endproc

procedure cdCurves: .what$, .lo, .hi
    # one curve per layer from the process table: solid where the layer's
    # material is available, dotted where it is not (yet / any more)
    selectObject: prTable
    .nr = Get number of rows
    for .k to repetitions
        @laneColour: .k
        .px = Get value: 1, "time_s"
        .py = Get value: 1, .what$ + string$ (.k)
        .pa = Get value: 1, "avail" + string$ (.k)
        for .i from 2 to .nr
            .x = Get value: .i, "time_s"
            .y = Get value: .i, .what$ + string$ (.k)
            .av = Get value: .i, "avail" + string$ (.k)
            .y1 = max (.lo, min (.hi, .py))
            .y2 = max (.lo, min (.hi, .y))
            if .av and .pa
                Colour: laneColour.c$
                Line width: 1.5
                Solid line
            else
                Colour: "{0.75, 0.75, 0.78}"
                Line width: 1
                Dotted line
            endif
            Draw line: .px, .y1, .x, .y2
            .px = .x
            .py = .y
            .pa = .av
        endfor
    endfor
    Line width: 1
    Solid line
endproc

procedure cdLifeRows: .nR
    # run-length painted states per layer: 0 unavailable, 1 available but
    # silent (lifecycle gain < 0.001), 2..10 audible (lifecycle gain in steps)
    selectObject: prTable
    .nr = Get number of rows
    for .k to .nR
        .y0 = .nR - .k + 0.15
        .y1 = .nR - .k + 0.85
        .x0 = Get value: 1, "time_s"
        .st0 = -1
        for .i to .nr
            selectObject: prTable
            .x = Get value: .i, "time_s"
            .av = Get value: .i, "avail" + string$ (.k)
            .lg = Get value: .i, "life" + string$ (.k)
            .st = if .av = 0 then 0 else if .lg < 0.001 then 1 else 2 + round (8 * .lg) fi fi
            if .st <> .st0 or .i = .nr
                if .st0 >= 1
                    if .st0 = 1
                        Paint rectangle: "{0.86, 0.86, 0.86}", .x0, .x, .y0, .y1
                    else
                        @shade: .k, .st0 - 1
                        Paint rectangle: shade.c$, .x0, .x, .y0, .y1
                    endif
                endif
                .x0 = .x
                .st0 = .st
            endif
        endfor
    endfor
    Axes: 0, 1, 0, .nR
    for .k to .nR
        @laneColour: .k
        Colour: laneColour.c$
        Text: -0.005, "right", .nR - .k + 0.5, "half", "R" + string$ (.k)
    endfor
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

procedure shade: .k, .lvl
    # lane colour, lighter for quieter cells (.lvl 0..9)
    .f = 0.35 + 0.65 * max (0, min (9, .lvl)) / 9
    .r = 1 - .f * (1 - laneR[.k])
    .g = 1 - .f * (1 - laneG[.k])
    .b = 1 - .f * (1 - laneB[.k])
    .c$ = "{" + fixed$ (.r, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.b, 3) + "}"
endproc

procedure laneColour: .k
    .c$ = "{" + fixed$ (laneR[.k], 2) + ", " + fixed$ (laneG[.k], 2) + ", " + fixed$ (laneB[.k], 2) + "}"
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

procedure demoStopHit
    # v0.6: one input event -> STOP (button, Esc / S) or START (button,
    # Space / Enter; only while READY)
    .hit = 0
    .start = 0
    demo Font size: 10
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    if demoClicked ()
        .hit = demoClickedIn (36, 64, 3, 13)
        .start = demoClickedIn (30, 70, 26, 42)
    elsif demoKeyPressed ()
        .key$ = demoKey$ ()
        .hit = .key$ = unicode$ (27) or .key$ = "s" or .key$ = "S"
        .start = .key$ = " " or .key$ = unicode$ (13) or .key$ = unicode$ (10)
    endif
endproc

procedure monitorLine
    # v0.6 in / out monitoring
    @stField: "in_peak_db"
    .ip$ = stField.v$
    @stField: "in_clips"
    .ic$ = stField.v$
    @stField: "out_peak_db"
    .op$ = stField.v$
    @stField: "limiter_share"
    .ls$ = stField.v$
    @stField: "density_db"
    .dd$ = stField.v$
    @stField: "norm_db"
    .nd$ = stField.v$
    @stField: "in_overflows"
    .xi$ = stField.v$
    @stField: "out_underflows"
    .xo$ = stField.v$
    .txt$ = "IN peak " + .ip$ + " dBFS" + if .ic$ <> "0" and .ic$ <> "" then " (CLIPPED " + .ic$ + ")" else "" fi
        ... + "   |   OUT peak " + .op$ + " dBFS, limiter active " + .ls$ + " pct of the time   |   density "
        ... + .dd$ + " dB, level " + .nd$ + " dB   |   dropouts in " + .xi$ + " / out " + .xo$
    .alarm = (.ic$ <> "0" and .ic$ <> "") or (.xi$ <> "0" and .xi$ <> "") or (.xo$ <> "0" and .xo$ <> "")
endproc

procedure splitBar: .s$
    # "a|b|c" -> .f$[1..n]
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

procedure splitList: .s$
    # "a,b,c" -> .f$[1..n]  (v0.9 grids / phases)
    .n = 0
    .rest$ = .s$
    if .rest$ <> ""
        while index (.rest$, ",") > 0
            .p = index (.rest$, ",")
            .n += 1
            .f$[.n] = left$ (.rest$, .p - 1)
            .rest$ = mid$ (.rest$, .p + 1, length (.rest$) - .p)
        endwhile
        .n += 1
        .f$[.n] = .rest$
    endif
endproc

procedure planReport: .p$
    # v0.9 the offline plan (before the render) - and what it adjusted
    .v$ = extractLine$ (.p$, newline$ + "range_eff_s=")
    .txt$ = "Bolero Delay Machine " + version$ + " - OFFLINE PLAN (before rendering)" + newline$
        ... + "Source: " + srcName$ + "   " + extractLine$ (.p$, newline$ + "source_s=") + " s, "
        ... + string$ (srcCh) + " channel(s) (mono mix), " + extractLine$ (.p$, newline$ + "sr=") + " Hz" + newline$
    if structWord$ = "delay"
        .txt$ = .txt$ + "Memory: continuous delay, allocated for the longest delay "
            ... + extractLine$ (.p$, newline$ + "cd_mem_required_s=") + " s (" + extractLine$ (.p$, newline$ + "cd_mem_mb=")
            ... + " MB; no delay shortened)" + newline$
    else
        .txt$ = .txt$ + "Memory: Range " + .v$ + " s (effective) -> " + extractLine$ (.p$, newline$ + "src_blocks=")
            ... + " block(s), " + extractLine$ (.p$, newline$ + "blocks_complete=") + " complete, final block "
            ... + extractLine$ (.p$, newline$ + "final_block_s=") + " s" + newline$
    endif
    .txt$ = .txt$ + "Repetition layers: " + string$ (repetitions) + "   |   process: " + processLabel$ + newline$
        ... + "Quantization: " + quantLabel$
    if quantization > 1
        .txt$ = .txt$ + " - effective grid intervals " + replace$ (extractLine$ (.p$, newline$ + "grids="), ",", " / ", 0)
            ... + " s"
    endif
    .txt$ = .txt$ + newline$ + "Process timing: " + ptName$[process_timing]
        ... + if process_timing > 1 then " (" + fixed$ (process_duration_percent, 0) + " percent of "
        ... + if process_timing = 2 then "the source" else "the planned output" fi + ")" else "" fi
    .te$ = extractLine$ (.p$, newline$ + "transition_eff=")
    .qe$ = extractLine$ (.p$, newline$ + "q_transition_eff=")
    if .te$ <> ""
        .txt$ = .txt$ + "   |   Temporal Convergence over " + .te$ + " s (entered "
            ... + extractLine$ (.p$, newline$ + "transition_user=") + " s)"
    endif
    if .qe$ <> ""
        .txt$ = .txt$ + "   |   quantization trajectory over " + .qe$ + " s (entered "
            ... + extractLine$ (.p$, newline$ + "q_transition_user=") + " s)"
    endif
    if .te$ = "" and .qe$ = ""
        .txt$ = .txt$ + "   |   no long-term trajectory to scale"
    endif
    if process_timing = 3 and (.te$ <> "" or .qe$ <> "")
        .txt$ = .txt$ + newline$ + "  planned-output estimate: " + if extractLine$ (.p$, newline$ + "timing_converged=") = "1"
            ... then "converged" else "NOT converged (closest used)" fi + " after "
            ... + extractLine$ (.p$, newline$ + "timing_iterations=") + " step(s), residual "
            ... + extractLine$ (.p$, newline$ + "timing_delta_s=") + " s"
    endif
    .txt$ = .txt$ + newline$ + "Output: " + odName$[offline_duration]
    if offline_duration >= 3
        .txt$ = .txt$ + ", requested " + fixed$ (target_output_duration_s, 2) + " s"
    elsif offline_duration = 2
        .txt$ = .txt$ + ", requested " + extractLine$ (.p$, newline$ + "source_s=") + " s (the source)"
    endif
    .txt$ = .txt$ + "  ->  expected " + extractLine$ (.p$, newline$ + "plan_planned_s=") + " s, memory tail "
        ... + extractLine$ (.p$, newline$ + "plan_tail_s=") + " s after the source"
        ... + newline$ + "  status: " + extractLine$ (.p$, newline$ + "plan_status=") + "   |   "
        ... + extractLine$ (.p$, newline$ + "plan_kind=")
    .c$ = extractLine$ (.p$, newline$ + "plan_constraint=")
    if .c$ <> ""
        .txt$ = .txt$ + newline$ + "  constraint: " + .c$
    endif
    # adjustments made by the planning - never silently
    .adj$ = ""
    .iu = number (extractLine$ (.p$, newline$ + "interval_user="))
    .ie = number (extractLine$ (.p$, newline$ + "interval_eff="))
    if .iu <> undefined and .ie <> undefined
        if abs (.iu - .ie) > 1e-6
            .adj$ = "ADJUSTED for the duration: Interval_s " + fixed$ (.iu, 3) + " -> " + fixed$ (.ie, 3) + " s"
            .tu$ = extractLine$ (.p$, newline$ + "target_user=")
            if .tu$ <> ""
                .adj$ = .adj$ + ", Target_interval_s " + .tu$ + " -> " + extractLine$ (.p$, newline$ + "target_eff=") + " s"
            endif
            .adj$ = .adj$ + " (spacing scale " + extractLine$ (.p$, newline$ + "plan_scale=") + "; the sound is not changed)"
        endif
    endif
    if .te$ <> "" or .qe$ <> ""
        if process_timing > 1
            .adj$ = .adj$ + if .adj$ <> "" then newline$ else "" fi + "ADJUSTED by Process timing: the transition durations above"
                ... + " replace the entered ones for this render"
        endif
    endif
    if .adj$ <> ""
        .txt$ = .txt$ + newline$ + .adj$
    endif
endproc

procedure importSaved: .sm$, .tag$
    # v0.8: the saved performance - report it, and read it into Praat when
    # it was finished cleanly and is not too large for memory
    .report$ = ""
    for .kind to 2
        .key$ = if .kind = 1 then "saved_mix=" else "saved_repetitions=" fi
        .nm$ = if .kind = 1 then "Bolero_Mix" else "Bolero_Repetitions" fi
        .ln$ = extractLine$ (.sm$, newline$ + .key$)
        if .ln$ <> ""
            # v0.8.1: path|channels|bytes|seconds|ok - each field cut out
            # BEFORE it is converted (the path itself never contains "|")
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
                .report$ = .report$ + "  " + .nm$ + ": the engine's report line could not be read - "
                    ... + "not imported" + newline$ + "      " + .ln$ + newline$
                .ok$ = "unreadable"
            else
                .report$ = .report$ + "  " + .nm$ + ": " + .path$ + newline$ + "      " + string$ (.ch)
                    ... + " channel(s), " + fixed$ (.sec, 1) + " s, " + fixed$ (.bytes / 1e6, 1) + " MB"
            endif
            if .ok$ = "unreadable"
                .skip = 1
            elsif .ok$ <> "1"
                .report$ = .report$ + "  - INCOMPLETE, not imported" + newline$
            elsif .tag$ = "offline" and .kind = 1
                .report$ = .report$ + "  (the same samples as the result Sound)" + newline$
            elsif .bytes > 600e6 or index (.ln$, "_part02") > 0
                .report$ = .report$ + "  - kept on disk only (too large to import safely)" + newline$
            elsif fileReadable (.path$)
                .snd = Read from file: .path$
                Rename: .nm$
                .report$ = .report$ + "  - imported as Sound " + .nm$ + newline$
            else
                .report$ = .report$ + "  - not found" + newline$
            endif
        endif
    endfor
    .e$ = extractLine$ (.sm$, newline$ + "save_error=")
    if .e$ <> ""
        .report$ = .report$ + "  SAVE ERROR: " + .e$ + newline$
    endif
    .d$ = extractLine$ (.sm$, newline$ + "save_dropped_samples=")
    if .d$ <> "" and .d$ <> "0"
        .report$ = .report$ + "  " + .d$ + " samples could not be written in time (written as silence: "
            ... + "the timeline is kept)" + newline$
    endif
    if .report$ <> ""
        .report$ = "SAVED PERFORMANCE (" + saveName$[save_performance] + ") in " + saveDir$ + newline$
            ... + .report$ + "  the mix is the ELECTRONIC output only; repetition k = channel k, unpanned, "
            ... + "before the limiter - see the .json next to the files" + newline$
    endif
endproc

procedure processLine
    # v0.8: compositional process / output routing / saving, one line
    .col$ = "{0.35, 0.20, 0.50}"
    .txt$ = "##PROCESS: " + processLabel$ + "##"
    if compositional_process = 2
        @stField: "forgotten_cells"
        .f$ = stField.v$
        @stField: "forgotten_heard"
        .txt$ = .txt$ + "   " + fixed$ (memory_retention_percent, 0) + " percent still remembered by R"
            ... + string$ (repetitions) + "  |  " + .f$ + " cells forgotten, " + stField.v$
            ... + " returns left out for good"
    elsif compositional_process = 3
        @stField: "interval_now"
        .x$ = stField.v$
        @stField: "progress"
        .txt$ = .txt$ + "   spacing now " + .x$ + " s  (" + fixed$ (interval_s, 2) + " -> "
            ... + fixed$ (target_interval_s, 2) + " s" + if temporal_trajectory = 3 then " -> back" else "" fi
            ... + ", " + stField.v$ + " percent of " + fixed$ (transition_duration_s, 0) + " s)"
    elsif compositional_process = 4
        @stField: "performer"
        .p$ = stField.v$
        @stField: "waiting"
        .w$ = stField.v$
        @stField: "rel_onset"
        .ro$ = stField.v$
        @stField: "rel_silence"
        .rs$ = stField.v$
        @stField: "rel_forced"
        .txt$ = .txt$ + " (" + if response_strategy = 1 then "release in silence" else "answer a new gesture" fi
            ... + ")   performer " + if .p$ = "active" then "##ACTIVE##" else .p$ fi
            ... + "  |  waiting: " + .w$ + "  |  released " + .ro$ + " gesture / " + .rs$ + " silence / "
            ... + stField.v$ + " forced"
    endif
    if quantization > 1
        # v0.9 temporal organisation
        @stField: "strength_now"
        .sn$ = stField.v$
        if index (.sn$, ",") > 0
            .sn$ = left$ (.sn$, index (.sn$, ",") - 1)
        endif
        @stField: "q_moved"
        .qm$ = stField.v$
        @stField: "q_events"
        .txt$ = .txt$ + "   |   ##QUANT## " + quantLabel$ + ": strength now " + .sn$ + " percent (R1), "
            ... + .qm$ + " of " + stField.v$ + " returns moved"
    endif
    # second line: where the repetitions are heard, what is kept
    .col2$ = "{0.35, 0.20, 0.50}"
    .txt2$ = if output_routing = 2 then "##OUTPUT: discrete " + string$ (repetitions)
        ... + " channels## (R k -> output k, no leakage protection)" else "OUTPUT: stereo" fi
    if save_performance > 1
        @stField: "save_seconds"
        .ss$ = stField.v$
        @stField: "save_error"
        if stField.v$ <> ""
            .txt2$ = .txt2$ + "   |   ##SAVE ERROR## " + stField.v$
            .col2$ = "{0.85, 0.20, 0.20}"
        else
            .txt2$ = .txt2$ + "   |   SAVING " + saveName$[save_performance] + if .ss$ = "" or .ss$ = "0" then
                ... " (from START)" else ": " + .ss$ + " s" fi
        endif
    else
        .txt2$ = .txt2$ + "   |   not saving"
    endif
endproc

procedure drawReady
    # v0.6: calibrating / READY - nothing is recorded yet
    @stField: "live_phase"
    .ph$ = stField.v$
    @stField: "in_peak_db"
    .ip = number (stField.v$)
    @stField: "in_clips"
    .ic$ = stField.v$
    if .ph$ = "calibrating"
        @dtext: 50, 80, 18, "{0.35, 0.35, 0.50}", "##CALIBRATION SOUND - stay quiet##"
        @dtext: 50, 74, 11, "{0.35, 0.35, 0.50}",
            ... "a short test sound plays from the speakers, left then right; nothing is recorded"
    else
        @dtext: 50, 80, 18, "{0.15, 0.55, 0.25}", "##READY - nothing is recorded yet##"
        @dtext: 50, 74, 11, "{0.35, 0.35, 0.50}",
            ... "check your level, then START: the memory begins empty, the clocks at zero"
        demo Select inner viewport: 0, 100, 0, 100
        demo Axes: 0, 100, 0, 100
        demo Paint rectangle: "{0.15, 0.55, 0.25}", 30, 70, 26, 42
        @dtext: 50, 36, 24, "{1.00, 1.00, 1.00}", "##START##"
        @dtext: 50, 30, 11, "{1.00, 1.00, 1.00}", "click, Space or Enter"
    endif
    # input meter -60 .. 0 dBFS
    .x0 = 20
    .x1 = 80
    if .ip = undefined
        .ip = -120
    endif
    .f = max (0, min (1, (.ip + 60) / 60))
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: "{1.00, 1.00, 1.00}", .x0, .x1, 60, 64
    .col$ = if .ip > -3 then "{0.85, 0.20, 0.20}" else if .ip > -12 then "{0.90, 0.60, 0.15}"
        ... else "{0.20, 0.40, 0.80}" fi fi
    if .f > 0
        demo Paint rectangle: .col$, .x0, .x0 + (.x1 - .x0) * .f, 60, 64
    endif
    demo Colour: "{0.45, 0.45, 0.52}"
    demo Draw rectangle: .x0, .x1, 60, 64
    @ltext: 2, 62, 10, "{0.25, 0.25, 0.35}", "##INPUT##"
    @dtext: 50, 57, 9, "{0.45, 0.45, 0.52}", "-60 ... 0 dBFS   |   peak "
        ... + if .ip <= -119 then "-" else fixed$ (.ip, 1) fi + " dBFS"
        ... + if .ic$ <> "0" and .ic$ <> "" then "   |   CLIPPED SAMPLES " + .ic$ + " - lower the input gain" else "" fi
    @stField: "gate_warning"
    if stField.v$ = "1"
        @stField: "gate_coupling_db"
        @dtext: 50, 50, 11, "{0.85, 0.38, 0.18}", "##the speakers are loud at the microphone## (coupling "
            ... + stField.v$ + " dB): quiet playing may be held back - lower the speakers / turn the microphone"
    endif
    @gateLine
    @dtext: 50, 19, 9, "{0.45, 0.45, 0.52}", gateLine.txt$
endproc

procedure demoLane: .lane$, .k, .yLo, .yHi
    # one string = one lane, index 1 = newest cell (right edge, "now")
    .n = length (.lane$)
    .j = 1
    while .j <= .n
        .ch$ = mid$ (.lane$, .j, 1)
        .j2 = .j
        while .j2 < .n and mid$ (.lane$, .j2 + 1, 1) = .ch$
            .j2 += 1
        endwhile
        if .ch$ <> "." and .ch$ <> " "
            if laneLeftToRight
                .xL = lx0 + lw * (.j - 1) / .n
                .xR = lx0 + lw * .j2 / .n
            else
                .xR = lx1 - lw * (.j - 1) / .n
                .xL = lx1 - lw * .j2 / .n
            endif
            if .ch$ = "-"
                .col$ = "{0.86, 0.86, 0.86}"
            elsif .ch$ = "x"
                .col$ = "{0.42, 0.18, 0.18}"
            elsif .ch$ = "r"
                .col$ = "{0.55, 0.55, 0.60}"
            elsif .k = 0
                .v = number (.ch$)
                .g = 0.80 - 0.065 * .v
                .col$ = "{" + fixed$ (.g, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.g + 0.04, 3) + "}"
            else
                @shade: .k, number (.ch$)
                .col$ = shade.c$
            endif
            demo Paint rectangle: .col$, .xL, .xR, .yLo, .yHi
        endif
        .j = .j2 + 1
    endwhile
endproc

procedure drawBlock
    # v0.2: the block runs left -> right; red head while recording,
    # one playhead per repetition while it plays
    laneLeftToRight = 1
    @stField: "phase"
    .ph$ = stField.v$
    @stField: "rec_s"
    .rec = number (stField.v$)
    @stField: "block_s"
    .blk = number (stField.v$)
    if .rec = undefined
        .rec = 0
    endif
    if .blk = undefined
        .blk = range_s
    endif
    .on$ = ""
    .next$ = ""
    for .k to repetitions
        @stField: "lane" + string$ (.k) + "_on"
        if stField.v$ = "1"
            .on$ = .on$ + " " + string$ (.k)
        endif
        @stField: "lane" + string$ (.k) + "_in"
        .w = number (stField.v$)
        if .next$ = "" and .w <> undefined
            if .w > 0
                .next$ = "repetition " + string$ (.k) + " enters in " + fixed$ (.w, 0) + " s"
            endif
        endif
    endfor
    @stField: "rec_block"
    .rb$ = stField.v$
    @stField: "calibration"
    .cal$ = stField.v$
    if .cal$ = "pending" or .cal$ = "playing"
        @dtext: 50, 83.2, 16, "{0.35, 0.35, 0.50}", "##CALIBRATION SOUND - stay quiet##"
        @dtext: 50, 79.5, 11, "{0.35, 0.35, 0.50}", "a short test sound plays from the speakers, left then right"
    elsif .cal$ = "tail"
        @dtext: 50, 83.2, 16, "{0.35, 0.35, 0.50}", "##CALIBRATION - measuring the room, stay quiet##"
        @dtext: 50, 79.5, 11, "{0.35, 0.35, 0.50}", "recording starts in a moment"
    elsif .ph$ = "looping"
        @dtext: 50, 83.2, 16, "{0.85, 0.20, 0.20}", "##RECORDING BLOCK " + .rb$ + " - the loop never stops   "
            ... + fixed$ (.rec, 0) + " / " + fixed$ (.blk, 0) + " s##"
        .l2$ = "sounding now: " + if .on$ = "" then "-" else .on$ fi
        if .next$ <> ""
            .l2$ = .l2$ + "   |   " + .next$
        endif
        @stField: "block_gain_db"
        if stField.v$ <> ""
            .l2$ = .l2$ + "   |   last block gain " + stField.v$ + " dB"
        endif
        @dtext: 50, 79.5, 11, "{0.48, 0.36, 0.72}", .l2$
    elsif .ph$ = "recording"
        @dtext: 50, 83.2, 16, "{0.85, 0.20, 0.20}", "##RECORDING THE BLOCK - play now   "
            ... + fixed$ (.rec, 0) + " / " + fixed$ (.blk, 0) + " s##"
        @dtext: 50, 79.5, 11, "{0.48, 0.36, 0.72}", "then the whole block returns " + string$ (repetitions)
            ... + " times, one every " + fixed$ (intervalUsed, 1) + " s"
    else
        @stField: "block_gain_db"
        .bg$ = if stField.v$ = "" then "" else "   (block gain " + stField.v$ + " dB)" fi
        @dtext: 50, 83.2, 16, "{0.15, 0.55, 0.25}", "##LISTEN - the block returns##" + .bg$
        .l2$ = "sounding now: " + if .on$ = "" then "-" else .on$ fi
        if .next$ <> ""
            .l2$ = .l2$ + "   |   " + .next$
        endif
        @dtext: 50, 79.5, 11, "{0.48, 0.36, 0.72}", .l2$
    endif
    lx0 = 24
    lx1 = 96
    lw = lx1 - lx0
    .top = 74
    .hMem = 4
    .h = min (6.5, 34 / repetitions)
    @stField: "mem"
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: "{1.00, 1.00, 1.00}", lx0, lx1, .top - .hMem, .top
    @demoLane: stField.v$, 0, .top - .hMem, .top
    @ltext: 2, .top - .hMem / 2, 10, "{0.25, 0.25, 0.35}", if .ph$ = "looping"
        ... then "##BLOCK " + .rb$ + "## (recording)" else "##BLOCK## (recorded)" fi
    if .ph$ = "recording" or .ph$ = "looping"
        .xr = lx0 + lw * min (1, .rec / .blk)
        demo Select inner viewport: 0, 100, 0, 100
        demo Axes: 0, 100, 0, 100
        demo Colour: "{0.85, 0.20, 0.20}"
        demo Line width: 3
        demo Draw line: .xr, .top - .hMem - 0.6, .xr, .top + 0.6
        demo Line width: 1
    endif
    .y = .top - .hMem - 1.5
    for .k to repetitions
        .yHi = .y - (.k - 1) * .h
        .yLo = .yHi - .h * 0.78
        demo Select inner viewport: 0, 100, 0, 100
        demo Axes: 0, 100, 0, 100
        demo Paint rectangle: "{1.00, 1.00, 1.00}", lx0, lx1, .yLo, .yHi
        @stField: "lane" + string$ (.k)
        @demoLane: stField.v$, .k, .yLo, .yHi
        @laneColour: .k
        @stField: "lane" + string$ (.k) + "_pos"
        .pos = number (stField.v$)
        .state$ = ""
        if .pos <> undefined
            if .pos < 0
                .state$ = "in " + fixed$ (-.pos, 0) + " s"
            elsif .pos > .blk
                .state$ = "done"
            else
                .xp = lx0 + lw * .pos / .blk
                demo Select inner viewport: 0, 100, 0, 100
                demo Axes: 0, 100, 0, 100
                demo Colour: laneColour.c$
                demo Line width: 3
                demo Draw line: .xp, .yLo - 0.5, .xp, .yHi + 0.5
                demo Line width: 1
                @stField: "lane" + string$ (.k) + "_rule"
                .state$ = stField.v$
                if .ph$ = "looping"
                    @stField: "lane" + string$ (.k) + "_blk"
                    .state$ = "block " + stField.v$ + "  -  " + .state$
                endif
            endif
        endif
        # v0.9 the state of this repetition's return (and its displacement)
        @stField: "lane" + string$ (.k) + "_state"
        .es$ = stField.v$
        @stField: "lane" + string$ (.k) + "_shift"
        .sh$ = stField.v$
        if .es$ <> "" and .es$ <> "idle"
            .state$ = .state$ + "   [" + .es$ + if quantization > 1 and .sh$ <> "" then ", moved " + .sh$ + " s" else "" fi + "]"
        endif
        @stField: "lane" + string$ (.k) + "_name"
        @label: stField.v$
        .nmb$ = label.s$
        @panText: .k
        @ltext: 2, (.yLo + .yHi) / 2 + .h * 0.15, 10, laneColour.c$, "##R" + string$ (.k) + "##   "
            ... + panText.s$
        @label: .state$
        @ltext: 2, (.yLo + .yHi) / 2 - .h * 0.22, 8, "{0.40, 0.40, 0.48}", label.s$
        @stField: "lane" + string$ (.k) + "_on"
        if stField.v$ = "1"
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            demo Paint circle: laneColour.c$, 21.5, (.yLo + .yHi) / 2, 0.9
        endif
    endfor
    .yAx = .y - repetitions * .h - 1
    .step = 10
    if .blk <= 20
        .step = 2
    elsif .blk <= 40
        .step = 5
    endif
    .a = 0
    while .a <= .blk + 1e-6
        @dtext: lx0 + lw * .a / .blk, .yAx, 8, "{0.45, 0.45, 0.52}", fixed$ (.a, 0) + " s"
        .a += .step
    endwhile
    @stField: "out_db"
    .od$ = stField.v$
    @stField: "limiter_db"
    @dtext: 50, 19, 10, "{0.45, 0.45, 0.52}", "coloured = the cell sounds (darker = louder), grey = held back"
        ... + " by the selection   |   output " + .od$ + " dB, limiter " + stField.v$ + " dB"
    @gateLine
    @dtext: 50, 15.5, 9, "{0.45, 0.45, 0.52}", gateLine.txt$
endproc

procedure trajBars
    # v0.9 the long-term processes, each on its own bar (actual engine state)
    .x0 = 68
    .x1 = 97
    if compositional_process = 3
        @stField: "progress"
        .p = number (stField.v$)
        @stField: "interval_now"
        .iv$ = stField.v$
        if .p <> undefined
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            demo Paint rectangle: "{1.00, 1.00, 1.00}", .x0, .x1, 9.5, 11
            demo Paint rectangle: "{0.48, 0.36, 0.72}", .x0, .x0 + (.x1 - .x0) * max (0, min (1, .p / 100)), 9.5, 11
            demo Colour: "{0.45, 0.45, 0.52}"
            demo Draw rectangle: .x0, .x1, 9.5, 11
            @ltext: .x0, 12.4, 8, "{0.35, 0.35, 0.50}", "TEMPORAL " + fixed$ (.p, 0) + " percent, spacing now " + .iv$ + " s"
        endif
    endif
    if quantization > 1
        @stField: "strength_now"
        .sn$ = stField.v$
        if index (.sn$, ",") > 0
            .sn$ = left$ (.sn$, index (.sn$, ",") - 1)
        endif
        .q = number (.sn$)
        @stField: "q_progress"
        .qp$ = stField.v$
        if .q <> undefined
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            demo Paint rectangle: "{1.00, 1.00, 1.00}", .x0, .x1, 4, 5.5
            demo Paint rectangle: "{0.20, 0.40, 0.80}", .x0, .x0 + (.x1 - .x0) * max (0, min (1, .q / 100)), 4, 5.5
            demo Colour: "{0.45, 0.45, 0.52}"
            demo Draw rectangle: .x0, .x1, 4, 5.5
            @ltext: .x0, 6.9, 8, "{0.35, 0.35, 0.50}", "QUANT strength R1 " + fixed$ (.q, 0) + " percent"
                ... + if .qp$ <> "-" and .qp$ <> "" then ", trajectory " + .qp$ + " percent" else "" fi
        endif
    endif
endproc

procedure panText: .k
    @stField: "lane" + string$ (.k) + "_pan"
    if structure = 3
        # v0.10: the current (possibly moving) position of the layer
        @stField: "lane" + string$ (.k) + "_panpos"
        if stField.v$ = ""
            @stField: "lane" + string$ (.k) + "_pan"
        endif
    endif
    .p = number (stField.v$)
    .s$ = ""
    if .p <> undefined
        if .p <= -0.99
            .s$ = "left"
        elsif .p >= 0.99
            .s$ = "right"
        elsif abs (.p) < 0.01
            .s$ = "centre"
        else
            .s$ = "pan " + fixed$ (.p, 1)
        endif
    endif
    if output_routing = 2
        .s$ = "output " + string$ (.k)
    endif
    if structure = 3 and continuous_delay_architecture > 1
        @stField: "lane" + string$ (.k) + "_D"
        .s$ = .s$ + "   D " + stField.v$ + " s"
        @stField: "lane" + string$ (.k) + "_dyn_db"
        if stField.v$ <> ""
            .s$ = .s$ + "   " + stField.v$ + " dB"
        endif
        @stField: "lane" + string$ (.k) + "_life"
        if stField.v$ <> ""
            .s$ = .s$ + "   life " + stField.v$
        endif
        @stField: "lane" + string$ (.k) + "_avail"
        if stField.v$ = "0"
            .s$ = .s$ + "   (not yet available)"
        endif
    endif
endproc

procedure gateLine
    @stField: "gate_mode"
    if stField.v$ = "adaptive"
        @stField: "gate_state"
        .st$ = stField.v$
        @stField: "gate_held_s"
        .h$ = stField.v$
        @stField: "gate_over_s"
        .o$ = stField.v$
        @stField: "gate_delay_ms"
        .d$ = if stField.v$ = "" then "?" else stField.v$ + " ms" fi
        @stField: "calibration"
        .c$ = stField.v$
        .txt$ = "GATE: " + .st$ + "   |   speaker delay " + .d$ + "   |   leakage held back " + .h$
            ... + " s   |   played over the repetitions " + .o$ + " s   |   calibration " + .c$
    else
        .txt$ = "GATE: off - the speakers are recorded into the loop (use headphones)"
    endif
endproc

procedure drawLive: .stopping
    demo Erase all
    demo Font size: 10
    demo Select inner viewport: 0, 100, 0, 100
    demo Axes: 0, 100, 0, 100
    demo Paint rectangle: "{0.97, 0.97, 0.97}", 0, 100, 0, 100
    @dtext: 50, 96.2, 18, "{0.20, 0.20, 0.30}", "##Bolero Delay Machine " + version$ + "##"
    @stField: "elapsed"
    .el = number (stField.v$)
    if .el = undefined
        .el = 0
    endif
    @stField: "input_db"
    .in$ = stField.v$
    if extractLine$ (st$, newline$ + "live_phase=") <> "recording"
        @stField: "in_rms_db"
        .in$ = stField.v$
    endif
    @label: presetDesc$
    @dtext: 50, 91.8, 12, "{0.20, 0.40, 0.80}", "##PRESET: " + presetLabel$ + "##   " + label.s$
    @processLine
    @dtext: 50, 88.9, 10, processLine.col$, processLine.txt$
    @dtext: 50, 26.4, 9, processLine.col2$, processLine.txt2$
    @dtext: 50, 86.3, 9, "{0.35, 0.35, 0.50}", if structWord$ = "delay" then "memory " else "block " fi
        ... + fixed$ (range_s, 0) + " s   |   "
        ... + string$ (repetitions) + " repetitions every " + fixed$ (intervalUsed, 2) + " s   |   selection: "
        ... + selWord$ + "   |   input " + .in$ + " dB"
    if engineState$ = "starting"
        @dtext: 50, 60, 26, "{0.35, 0.35, 0.50}", "STARTING..."
        @stField: "message"
        @label: stField.v$
        @dtext: 50, 50, 12, "{0.35, 0.35, 0.50}", label.s$
    elsif engineState$ = "running" and not .stopping and extractLine$ (st$, newline$ + "live_phase=") <> "recording"
        @drawReady
    elsif engineState$ = "running" and not .stopping and structWord$ <> "delay"
        @drawBlock
        @trajBars
        @monitorLine
        @dtext: 50, 23, 9, if monitorLine.alarm then "{0.85, 0.20, 0.20}" else "{0.45, 0.45, 0.52}" fi,
            ... monitorLine.txt$
    elsif engineState$ = "running" and not .stopping
        laneLeftToRight = 0
        # ---- performer line ----
        .next$ = ""
        .on$ = ""
        for .k to repetitions
            @stField: "lane" + string$ (.k) + "_in"
            .w = number (stField.v$)
            if .next$ = "" and .w <> undefined
                if .w > 0
                    .next$ = "repetition " + string$ (.k) + " enters in " + fixed$ (.w, 0) + " s"
                endif
            endif
            @stField: "lane" + string$ (.k) + "_on"
            if stField.v$ = "1"
                .on$ = .on$ + " " + string$ (.k)
            endif
        endfor
        .perf$ = "PLAY - the memory is listening (" + fixed$ (.el, 0) + " s)"
        if .next$ <> ""
            .perf$ = .perf$ + "   -   " + .next$
        endif
        @dtext: 50, 84, 14, "{0.15, 0.55, 0.25}", "##" + .perf$ + "##"
        @dtext: 50, 79.5, 11, "{0.48, 0.36, 0.72}", "sounding now: "
            ... + if .on$ = "" then "-" else .on$ fi
        # ---- memory + lanes ----
        lx0 = 24
        lx1 = 96
        lw = lx1 - lx0
        .top = 74
        .hMem = 4
        .h = min (6.5, 34 / repetitions)
        @stField: "mem"
        .mem$ = stField.v$
        demo Select inner viewport: 0, 100, 0, 100
        demo Axes: 0, 100, 0, 100
        demo Paint rectangle: "{1.00, 1.00, 1.00}", lx0, lx1, .top - .hMem, .top
        @demoLane: .mem$, 0, .top - .hMem, .top
        @ltext: 2, .top - .hMem / 2, 10, "{0.25, 0.25, 0.35}", "##MEMORY## (input)"
        .y = .top - .hMem - 1.5
        for .k to repetitions
            .yHi = .y - (.k - 1) * .h
            .yLo = .yHi - .h * 0.78
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            demo Paint rectangle: "{1.00, 1.00, 1.00}", lx0, lx1, .yLo, .yHi
            @stField: "lane" + string$ (.k)
            @demoLane: stField.v$, .k, .yLo, .yHi
            # where repetition k reads the memory
            .age = .k * intervalUsed
            if structure = 3
                # v0.10: the actual delay of the layer (engine state)
                @stField: "lane" + string$ (.k) + "_D"
                if stField.v$ <> ""
                    .age = number (stField.v$)
                endif
            endif
            .xt = lx1 - lw * min (.age, range_s) / range_s
            demo Select inner viewport: 0, 100, 0, 100
            demo Axes: 0, 100, 0, 100
            @laneColour: .k
            demo Colour: laneColour.c$
            demo Line width: 2
            demo Draw line: .xt, .yLo - 0.4, .xt, .yHi + 0.4
            demo Line width: 1
            @stField: "lane" + string$ (.k) + "_name"
            @label: stField.v$
            .nm$ = label.s$
            @stField: "lane" + string$ (.k) + "_rule"
            @label: stField.v$
            .ru$ = label.s$
            @stField: "lane" + string$ (.k) + "_on"
            .isOn = stField.v$ = "1"
            @panText: .k
            @ltext: 2, (.yLo + .yHi) / 2 + .h * 0.15, 10, laneColour.c$, "##R" + string$ (.k) + "##   "
                ... + panText.s$
            @ltext: 2, (.yLo + .yHi) / 2 - .h * 0.22, 8, "{0.40, 0.40, 0.48}", .ru$
            if .isOn
                demo Select inner viewport: 0, 100, 0, 100
                demo Axes: 0, 100, 0, 100
                demo Paint circle: laneColour.c$, 21.5, (.yLo + .yHi) / 2, 0.9
            endif
        endfor
        # time axis under the lanes
        .yAx = .y - repetitions * .h - 1
        .step = 10
        if range_s <= 20
            .step = 2
        elsif range_s <= 40
            .step = 5
        endif
        .a = 0
        while .a <= range_s + 1e-6
            .xa = lx1 - lw * .a / range_s
            .tl$ = if .a = 0 then "now" else "-" + fixed$ (.a, 0) + " s" fi
            @dtext: .xa, .yAx, 8, "{0.45, 0.45, 0.52}", .tl$
            .a += .step
        endwhile
        @stField: "epoch"
        .ep$ = if stField.v$ = "" then "" else "   |   undercurrent epoch " + stField.v$ fi
        @stField: "out_db"
        .od$ = stField.v$
        @stField: "limiter_db"
        @dtext: 50, 19, 10, "{0.45, 0.45, 0.52}", "coloured = the cell sounds (darker = louder), grey = held back by the selection"
            ... + "   |   output " + .od$ + " dB, limiter " + stField.v$ + " dB" + .ep$
        @gateLine
        @dtext: 50, 15.5, 9, "{0.45, 0.45, 0.52}", gateLine.txt$
        @monitorLine
        @dtext: 50, 23, 9, if monitorLine.alarm then "{0.85, 0.20, 0.20}" else "{0.45, 0.45, 0.52}" fi,
            ... monitorLine.txt$
    elsif .stopping or not cleanupDone
        @dtext: 50, 60, 26, "{0.85, 0.38, 0.18}", "STOPPING..."
    else
        @dtext: 50, 62, 26, "{0.80, 0.25, 0.25}", "##STOPPED##"
        @stField: "message"
        @label: stField.v$
        @dtext: 50, 52, 14, "{0.25, 0.25, 0.35}", label.s$
        @label: cleanupReport$
        @dtext: 50, 44, 12, "{0.25, 0.25, 0.35}", label.s$
    endif
    if engineState$ = "running" or engineState$ = "starting"
        demo Font size: 10
        demo Select inner viewport: 0, 100, 0, 100
        demo Axes: 0, 100, 0, 100
        demo Paint rectangle: "{0.80, 0.25, 0.25}", 36, 64, 3, 13
        @dtext: 50, 8, 20, "{1.00, 1.00, 1.00}", "##STOP##  (Esc / S)"
    endif
    demoShow ()
endproc

procedure infoText
    info$ = "Bolero Delay Machine " + version$ + "   state: " + engineState$ + newline$
        ... + "PRESET: " + presetLabel$ + "   (" + presetDesc$ + ")" + newline$
    if structWord$ <> "delay"
        @stField: "phase"
        .ph$ = stField.v$
        @stField: "rec_s"
        @stField: "rec_block"
        info$ = info$ + "block " + stField.v$ + ": " + .ph$ + "   recorded "
        @stField: "rec_s"
        info$ = info$ + stField.v$ + " / " + fixed$ (range_s, 0) + " s"
        @stField: "block_gain_db"
        if stField.v$ <> ""
            info$ = info$ + "   block gain " + stField.v$ + " dB"
        endif
        info$ = info$ + newline$
    endif
    @gateLine
    info$ = info$ + gateLine.txt$ + newline$
    @stField: "live_phase"
    info$ = info$ + "phase: " + stField.v$ + newline$
    @monitorLine
    info$ = info$ + monitorLine.txt$ + newline$
    @stField: "message"
    if stField.v$ <> ""
        info$ = info$ + stField.v$ + newline$
    endif
    @stField: "elapsed"
    info$ = info$ + "elapsed " + stField.v$ + " s   memory " + fixed$ (range_s, 0) + " s   "
        ... + string$ (repetitions) + " x " + fixed$ (intervalUsed, 2) + " s   selection " + selWord$ + newline$
    for .k to repetitions
        .ks$ = string$ (.k)
        @stField: "lane" + .ks$ + "_name"
        .nm$ = stField.v$
        @stField: "lane" + .ks$ + "_pass"
        .ps$ = stField.v$
        @stField: "lane" + .ks$ + "_block"
        .bl$ = stField.v$
        @stField: "lane" + .ks$ + "_rule"
        info$ = info$ + "  R" + .ks$ + " " + .nm$ + ": " + .ps$ + " sound / " + .bl$
            ... + " held back   (" + stField.v$ + ")" + newline$
    endfor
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
# CHECK AUDIO: the same devices and rate the live session will open
# ============================================================
if isChk
    beginPause: "Bolero Delay Machine - check audio"
        comment: "Input:  " + input_device$ + "     Output:  " + output_device$
        comment: "1) a 1 s tone plays on the output"
        comment: "2) then speak / play for 3 seconds (the level is measured)"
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
        writeInfoLine: "Bolero Delay Machine " + version$ + " - audio check" + newline$ + newline$
            ... + readFile$ (chkFile$)
    else
        writeInfoLine: "The audio check produced no report - is sounddevice / PortAudio installed?"
    endif
    @cleanup
    exitScript: ""
endif

# ============================================================
# SELECTED SOUND (offline render)
# ============================================================
if isSel
    inWav$ = session$ + "/in.wav"
    outWav$ = session$ + "/out.wav"
    decFile$ = session$ + "/decisions.tsv"
    sumFile$ = session$ + "/summary.txt"
    argsFile$ = session$ + "/render_args.txt"
    planFile$ = session$ + "/plan.txt"
    planArgs$ = session$ + "/plan_args.txt"
    selectObject: srcSound
    srcCh = Get number of channels
    Save as 32-bit WAV file: inWav$
    # ---- v0.9: the plan first (nothing is rendered yet) ----
    writeFileLine: planArgs$, "# Bolero Delay Machine plan arguments"
    appendFileLine: planArgs$, "--input"
    appendFileLine: planArgs$, inWav$
    appendFileLine: planArgs$, "--out"
    appendFileLine: planArgs$, planFile$
    @writeCfgArgs: planArgs$
    appendFileLine: planArgs$, "#end"
    writeInfoLine: "Bolero Delay Machine " + version$ + " - planning..."
    nocheck runSubprocess: python$, pyScript$, "plan", "--args-file", planArgs$
    if not fileReadable (planFile$)
        @cleanup
        exitScript: "The offline plan failed (no output from bolero_delay.py)." + newline$
            ... + "Test the engine in CMD:  python bolero_delay.py self-test"
    endif
    pl$ = newline$ + readFile$ (planFile$)
    pErr$ = extractLine$ (pl$, newline$ + "error=")
    if pErr$ <> ""
        @cleanup
        exitScript: "Bolero Delay Machine: " + pErr$
    endif
    @planReport: pl$
    writeInfoLine: planReport.txt$ + newline$ + "rendering..."
    # v0.10: Match Source / Fit to Target never scale independent delays -
    # the conflict is reported and resolved only by an explicit choice
    if extractLine$ (pl$, newline$ + "plan_status=") = "duration_conflict"
        cfReq$ = extractLine$ (pl$, newline$ + "plan_requested_s=")
        duration_choice = 1
        beginPause: "Bolero Delay Machine " + version$ + " - duration conflict"
            comment: odName$[offline_duration] + " would have to scale the delays; in " + cdName$[continuous_delay_architecture] + " they are"
            comment: "compositional decisions and are never scaled."
            comment: "Natural completion: " + extractLine$ (pl$, newline$ + "plan_planned_s=") + " s   |   requested: " + cfReq$ + " s"
            optionmenu: "Duration_choice", 1
                option: "Natural Completion (T + Dmax)"
                option: "Fixed Duration at the requested length - allow completion"
                option: "Fixed Duration at the requested length - truncate (Event release fade)"
        cfClick = endPause: "Cancel", "Continue", 2, 1
        if cfClick = 1
            @cleanup
            exitScript: "Cancelled - nothing rendered (the delays are not scaled)."
        endif
        if duration_choice = 1
            offline_duration = 1
        else
            offline_duration = 4
            target_output_duration_s = number (cfReq$)
            if_returns_exceed_the_window = duration_choice
        endif
    endif
    if structure = 3 and continuous_delay_architecture > 1
        @cdReviewPause: pl$, 0, "Render"
    endif
    # Fixed Duration: returns beyond the window - an explicit choice, never a silent cut
    if offline_duration = 4 and extractLine$ (pl$, newline$ + "fixed_over=") = "1"
        ... and if_returns_exceed_the_window = 1
        fxClick = 1
        beginPause: "Bolero Delay Machine " + version$ + " - Fixed Duration"
            comment: "The returns end " + extractLine$ (pl$, newline$ + "fixed_over_s=") + " s after the "
                ... + fixed$ (target_output_duration_s, 1) + " s window (planned "
                ... + extractLine$ (pl$, newline$ + "plan_planned_s=") + " s)."
            comment: "Nothing is cut unless you choose to:"
            optionmenu: "Choice", 1
                option: "Allow completion (the result is longer than the window)"
                option: "Truncate at the boundary (10 ms fade)"
        fxClick = endPause: "Cancel", "Render", 2, 1
        if fxClick = 1
            @cleanup
            exitScript: "Cancelled - nothing rendered."
        endif
        if_returns_exceed_the_window = choice + 1
    endif
    writeFileLine: argsFile$, "# Bolero Delay Machine render arguments"
    appendFileLine: argsFile$, "--input"
    appendFileLine: argsFile$, inWav$
    appendFileLine: argsFile$, "--output"
    appendFileLine: argsFile$, outWav$
    appendFileLine: argsFile$, "--log"
    appendFileLine: argsFile$, decFile$
    appendFileLine: argsFile$, "--summary"
    appendFileLine: argsFile$, sumFile$
    @writeCfgArgs: argsFile$
    appendFileLine: argsFile$, "#end"
    nocheck runSubprocess: python$, pyScript$, "render", "--args-file", argsFile$
    if fileReadable (sumFile$) and not fileReadable (outWav$)
        rErr$ = extractLine$ (newline$ + readFile$ (sumFile$), newline$ + "error=")
        if rErr$ <> ""
            @cleanup
            exitScript: "Bolero Delay Machine: " + rErr$
        endif
    endif
    if not fileReadable (outWav$) or not fileReadable (sumFile$)
        @cleanup
        exitScript: "The render failed (no output from bolero_delay.py)." + newline$
            ... + "Test the engine in CMD:  python bolero_delay.py self-test"
    endif
    sm$ = newline$ + readFile$ (sumFile$)
    result = Read from file: outWav$
    Rename: srcName$ + "_bolero"
    nDec = 0
    decTable = 0
    if fileReadable (decFile$)
        decTable = Read Table from tab-separated file: decFile$
        nDec = Get number of rows
    endif
    # v0.8: the scheduled returns (v0.9: every Loop / Block return offline)
    nEv = 0
    evTable = 0
    evFile$ = session$ + "/decisions_events.tsv"
    if fileReadable (evFile$)
        evTable = Read Table from tab-separated file: evFile$
        nEv = Get number of rows
    endif
    # v0.9: the long-term trajectories on the output timeline
    nTr = 0
    trTable = 0
    trFile$ = session$ + "/decisions_traj.tsv"
    if fileReadable (trFile$)
        trTable = Read Table from tab-separated file: trFile$
        nTr = Get number of rows
    endif
    # v0.10: the Continuous Process Score data (output timeline)
    prTable = 0
    prFile$ = session$ + "/decisions_process.tsv"
    if fileReadable (prFile$) and structure = 3 and continuous_delay_architecture > 1
        prTable = Read Table from tab-separated file: prFile$
    endif
    selectObject: result
    nOutCh = Get number of channels
    @cleanup
    selectObject: result
    tOut = Get total duration
    selectObject: srcSound
    tIn = Get total duration
    ivUsed = number (extractLine$ (sm$, newline$ + "interval="))
    blockS = number (extractLine$ (sm$, newline$ + "block_s="))
    seedUsed$ = extractLine$ (sm$, newline$ + "seed=")
    peak = number (extractLine$ (sm$, newline$ + "peak="))
    limDb$ = extractLine$ (sm$, newline$ + "limiter_min_db=")
    clipped$ = extractLine$ (sm$, newline$ + "clipped=")
    secs$ = extractLine$ (sm$, newline$ + "seconds=")
    leadS = number (extractLine$ (sm$, newline$ + "lead_s="))
    if leadS = undefined
        leadS = 0
    endif
    for k to repetitions
        ln$ = extractLine$ (sm$, newline$ + "lane" + string$ (k) + "=")
        b1 = index (ln$, "|")
        laneName$[k] = left$ (ln$, b1 - 1)
        rest$ = mid$ (ln$, b1 + 1, length (ln$) - b1)
        laneDelay[k] = number (rest$) - leadS
        b2 = index (rest$, "|")
        rest$ = mid$ (rest$, b2 + 1, length (rest$) - b2)
        lanePass[k] = number (rest$)
        b3 = index (rest$, "|")
        rest$ = mid$ (rest$, b3 + 1, length (rest$) - b3)
        laneBlock[k] = number (rest$)
        b4 = index (rest$, "|")
        rest$ = mid$ (rest$, b4 + 1, length (rest$) - b4)
        b5 = index (rest$, "|")
        if b5 > 0
            laneCres[k] = number (left$ (rest$, b5 - 1))
            laneForgot[k] = number (mid$ (rest$, b5 + 1, length (rest$) - b5))
        else
            laneCres[k] = number (rest$)
            laneForgot[k] = 0
        endif
        laneGrid[k] = 0
        lanePhase[k] = 0
    endfor
    # v0.9 grids (seconds) of every repetition, for the figure
    if quantization > 1
        @splitList: extractLine$ (sm$, newline$ + "grids=")
        for k to min (repetitions, splitList.n)
            laneGrid[k] = number (splitList.f$[k])
        endfor
        @splitList: extractLine$ (sm$, newline$ + "phases=")
        for k to min (repetitions, splitList.n)
            lanePhase[k] = number (splitList.f$[k])
        endfor
    endif

    # ---- report ----
    @planReport: sm$
    writeInfoLine: "Bolero Delay Machine " + version$
    appendInfoLine: "PRESET: ", presetLabel$, "   (", presetDesc$, ")"
    appendInfoLine: "Input: ", srcName$, "  (", fixed$ (tIn, 2), " s)"
    appendInfoLine: "Result: ", srcName$, "_bolero  (", fixed$ (tOut, 2), " s, ",
        ... if nOutCh = 2 then "stereo" else string$ (nOutCh) + " channels: repetition k = channel k" fi, ")"
    appendInfoLine: "PROCESS: ", processLabel$, if processDesc$ <> "" then "   (" + processDesc$ + ")" else "" fi
    appendInfoLine: "ARTICULATION: ", articDesc$, "   (cell releases shaped ",
        ... extractLine$ (sm$, newline$ + "cell_releases_shaped="), ", left to the gate ",
        ... extractLine$ (sm$, newline$ + "cell_releases_gate="), ")"
    appendInfoLine: "QUANTIZATION: ", quantLabel$, if quantDesc$ <> "" then "   (" + quantDesc$ + ")" else "" fi
    if quantization > 1
        appendInfoLine: "  returns moved ", extractLine$ (sm$, newline$ + "q_moved="), " of ",
            ... extractLine$ (sm$, newline$ + "q_events="), ", mean displacement ",
            ... extractLine$ (sm$, newline$ + "q_mean_shift_s="), " s, latest +",
            ... extractLine$ (sm$, newline$ + "q_max_post_s="), " s, earliest -",
            ... extractLine$ (sm$, newline$ + "q_max_adv_s="), " s; moved forward to stay legal: ",
            ... extractLine$ (sm$, newline$ + "q_resolved=")
    endif
    if compositional_process = 2
        appendInfoLine: "  forgotten: ", extractLine$ (sm$, newline$ + "forgotten_cells="), " cells; returns left out for good: ",
            ... extractLine$ (sm$, newline$ + "forgotten_heard=")
    elsif compositional_process > 2 or nEv > 0
        appendInfoLine: "  returns scheduled: ", extractLine$ (sm$, newline$ + "events="),
            ... if compositional_process = 4 then "  (gesture " + extractLine$ (sm$, newline$ + "released_onset=")
            ... + ", silence " + extractLine$ (sm$, newline$ + "released_silence=") + ", forced "
            ... + extractLine$ (sm$, newline$ + "released_forced=") + ", after the source "
            ... + extractLine$ (sm$, newline$ + "released_exhausted=") + ")" else "" fi
    endif
    appendInfoLine: "DURATION: ", odName$[offline_duration], " - source ", fixed$ (tIn, 2), " s -> result ",
        ... fixed$ (tOut, 2), " s  (", extractLine$ (sm$, newline$ + "plan_status="), ")"
    appendInfoLine: "  engine silence trimmed: start ", extractLine$ (sm$, newline$ + "trim_leading_s="),
        ... " s, end ", extractLine$ (sm$, newline$ + "trim_trailing_s="), " s;  memory tail after the source ",
        ... extractLine$ (sm$, newline$ + "memory_tail_s="), " s"
    if offline_duration = 4
        appendInfoLine: "  Fixed Duration ", fixed$ (target_output_duration_s, 2), " s: truncated ",
            ... extractLine$ (sm$, newline$ + "fixed_truncated_s="), " s, completed beyond ",
            ... extractLine$ (sm$, newline$ + "fixed_completed_beyond_s="), " s, silence added ",
            ... extractLine$ (sm$, newline$ + "fixed_padded_s="), " s"
    endif
    if extractLine$ (sm$, newline$ + "plan_constraint=") <> ""
        appendInfoLine: "  constraint: ", extractLine$ (sm$, newline$ + "plan_constraint=")
    endif
    if planReport.adj$ <> ""
        appendInfoLine: planReport.adj$
    endif
    appendInfoLine: "Form: memory ", fixed$ (range_s, 1), " s, ", repetitions, " repetitions every ",
        ... fixed$ (ivUsed, 3), " s", if abs (ivUsed - interval_s) > 1e-6 then "  (requested " + fixed$ (interval_s, 3)
        ... + " s" + if offline_duration = 2 or offline_duration = 3 then ", scaled to fit the duration)" else
        ... ")" fi else "" fi
        ... + if structure = 3 and continuous_delay_architecture > 1 then "  - not used: the delays are listed below" else "" fi
    if structure = 3
        cdP$ = sm$
        @cdReview: cdP$, 0
        appendInfoLine: "CONTINUOUS DELAY: ", cdName$[continuous_delay_architecture]
            ... + if continuous_delay_architecture = 1 then " - D_k = k x " + fixed$ (ivUsed, 3) + " s, memory "
            ... + extractLine$ (sm$, newline$ + "cd_mem_required_s=") + " s = " + extractLine$ (sm$, newline$ + "cd_mem_mb=")
            ... + " MB (allocated for the longest delay; Range_s no longer limits the delays)" else "" fi
        if continuous_delay_architecture > 1
            appendInfoLine: cdReview.txt$
        endif
    endif
    if structWord$ = "loop"
        appendInfoLine: "Loop: the Sound cut into ", extractLine$ (sm$, newline$ + "src_blocks="), " blocks of ",
            ... fixed$ (blockS, 2), " s (the last one ", extractLine$ (sm$, newline$ + "final_block_s="),
            ... " s if incomplete); each block played by R1 .. R", repetitions,
            ... ", R k starting ", fixed$ (blockS, 2), " + (k-1) x ", fixed$ (ivUsed, 2), " s after the block"
        appendInfoLine: "Block gains: ", extractLine$ (sm$, newline$ + "block_gain_db="), " dB",
            ... if normalize_level then " (session level of the material, -26 dBFS RMS at 0 dB; <= +3 dB per block)" else " (normalisation off)" fi
    endif
    if structWord$ = "block"
        appendInfoLine: "Block: the first ", fixed$ (blockS, 2), " s of the Sound, repeated ", repetitions,
            ... " times; repetition k starts at ", fixed$ (blockS, 2), " + (k-1) x ", fixed$ (ivUsed, 2), " s"
        appendInfoLine: "Block gain: ", extractLine$ (sm$, newline$ + "block_gain_db="), " dB",
            ... if normalize_level then " (material level -> -26 dBFS RMS at 0 dB)" else " (normalisation off)" fi
    endif
    appendInfoLine: "Stereo: R1 left ... R", repetitions, " right (equal power).  Leakage protection: live only (no speakers offline)."
    appendInfoLine: "Selection: ", selWord$, "   (no processing)   cell ", fixed$ (cell_s, 2),
        ... " s   crescendo ", fixed$ (crescendo_dB, 1), " dB   seed ", seedUsed$
    for k to repetitions
        when$ = "delay " + fixed$ (laneDelay[k] + leadS, 2) + " s"
        if nEv > 0
            nK = 0
            tK = 1e9
            for i to nEv
                selectObject: evTable
                rk = Get value: i, "repetition"
                if rk = k
                    nK += 1
                    tOnK = Get value: i, "onset_s"
                    tK = min (tK, tOnK)
                endif
            endfor
            when$ = string$ (nK) + " returns, the first at " + if nK > 0 then fixed$ (tK, 2) else "-" fi
                ... + " s" + if quantization > 1 then ", grid " + fixed$ (laneGrid[k], 3) + " s" else "" fi
        endif
        appendInfoLine: "  R", k, " ", laneName$[k], ": ", when$, ", ",
            ... fixed$ (laneCres[k], 1), " dB, ", lanePass[k], " cells sound, ", laneBlock[k], " held back",
            ... if laneForgot[k] > 0 then ", " + string$ (laneForgot[k]) + " forgotten" else "" fi
    endfor
    appendInfoLine: "Levels: R1 ", fixed$ (laneCres[1], 1), " dB ... R", repetitions, " ",
        ... fixed$ (laneCres[repetitions], 1), " dB", if normalize_level and structWord$ <> "delay"
        ... then " re the normalised material level" else " re the recording" fi,
        ... ", density compensation ", fixed$ (density_compensation, 2),
        ... " (lowest ", extractLine$ (sm$, newline$ + "density_min_db="), " dB)"
    appendInfoLine: "Output peak ", fixed$ (peak, 3), ", limiter max reduction ", limDb$, " dB (active ",
        ... extractLine$ (sm$, newline$ + "limiter_share_pct="), " % of the time), clipped samples ",
        ... clipped$, ", engine ", secs$, " s"
    appendInfoLine: "Times in the figure and the logs are on the result's timeline (",
        ... fixed$ (leadS, 2), " s of engine silence before it were trimmed)."
    appendInfoLine: ""
    appendInfoLine: replace$ (planReport.txt$, "OFFLINE PLAN (before rendering)", "OFFLINE PLAN (as rendered)", 1)

    # ---- figure ----
    if draw_visualization and prTable
        @drawProcessScore
    elsif draw_visualization
        Erase all
        nR = repetitions
        hLanes = 0.30 * nR
        yIn0 = 0.75
        yIn1 = 1.85
        yL0 = 2.25
        yL1 = yL0 + hLanes
        yP0 = yL1 + 0.42
        yP1 = yP0 + 0.85
        yO0 = yP1 + 0.42
        yO1 = yO0 + 1.20
        yS0 = yO1 + 0.55
        yS1 = yS0 + 1.10 + 0.14 * ceiling (nR / 3)
        # title
        Font size: 13
        Select inner viewport: 0, 8, 0, 0.6
        Axes: 0, 1, 0, 1
        Colour: "{0.20, 0.20, 0.30}"
        @label: srcName$
        Text: 0.5, "centre", 0.62, "half", "##Bolero Delay Machine " + version$ + "##  -  " + label.s$
        Font size: 7
        Select inner viewport: 0, 8, 0, 0.6
        Axes: 0, 1, 0, 1
        @label: presetLabel$
        plLab$ = label.s$
        Text: 0.5, "centre", 0.18, "half", if structWord$ = "delay" then "memory " else "block " fi + fixed$ (range_s, 0) + " s   |   " + string$ (nR)
            ... + " repetitions every " + fixed$ (ivUsed, 2) + " s   |   " + structWord$ + "   |   ##preset: "
            ... + plLab$ + "##   |   selection: " + selWord$ + "   |   quantization: " + quantLabel$ + "   |   seed " + seedUsed$
        # input: on the result's timeline (source time - the trimmed lead)
        selectObject: srcSound
        mx = Get maximum: 0, 0, "None"
        mn = Get minimum: 0, 0, "None"
        rgIn = max (abs (mx), abs (mn), 1e-6)
        visIn = min (tIn, leadS + tOut) - leadS
        if visIn > 0.001
            Font size: 7
            Select inner viewport: 0.6, 0.6 + 7.1 * visIn / tOut, yIn0, yIn1
            Axes: leadS, leadS + visIn, -rgIn, rgIn
            Colour: "{0.35, 0.35, 0.50}"
            Draw: leadS, leadS + visIn, -rgIn, rgIn, "no", "curve"
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, yIn0, yIn1
        Axes: 0, tOut, 0, 1
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Font size: 7
        Select inner viewport: 0.6, 7.7, yIn0, yIn1
        Axes: 0, tOut, 0, 1
        inTitle$ = "##Input## (the theme)"
        if structWord$ = "block"
            inTitle$ = "##Input## (the block = the first " + fixed$ (blockS, 1) + " s, heard once, then repeated)"
        elsif structWord$ = "loop"
            inTitle$ = "##Input## (cut into blocks of " + fixed$ (blockS, 1) + " s; every block climbs R1 -> R"
                ... + string$ (repetitions) + ")"
        endif
        if leadS > 0.0005
            inTitle$ = inTitle$ + "  -  the result starts " + fixed$ (leadS, 2) + " s into the source"
                ... + if visIn <= 0.001 then " (after the source has ended)" else "" fi
        endif
        Text top: "no", inTitle$
        Font size: 7
        Select inner viewport: 0.6, 7.7, yIn0, yIn1
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Input"
        # lanes
        Font size: 7
        Select inner viewport: 0.6, 7.7, yL0, yL1
        Axes: 0, tOut, 0, nR
        Paint rectangle: "{1.00, 1.00, 1.00}", 0, tOut, 0, nR
        gridNote$ = ""
        if quantization = 2 and laneGrid[1] > 0
            # Shared Grid: one common background grid
            if 7.1 * laneGrid[1] / tOut >= 0.04
                Font size: 7
                Select inner viewport: 0.6, 7.7, yL0, yL1
                Axes: 0, tOut, 0, nR
                Colour: "{0.84, 0.84, 0.90}"
                Line width: 1
                n0 = ceiling ((leadS - lanePhase[1]) / laneGrid[1])
                n1 = floor ((leadS + tOut - lanePhase[1]) / laneGrid[1])
                for n from n0 to n1
                    gx = lanePhase[1] + n * laneGrid[1] - leadS
                    Draw line: gx, 0, gx, nR
                endfor
            else
                gridNote$ = " (grid too fine to draw)"
            endif
        endif
        for i to nDec
            selectObject: decTable
            k = Get value: i, "lane"
            if k <= nR
                t0 = Get value: i, "t_out0"
                t1 = Get value: i, "t_out1"
                ps = Get value: i, "passed"
                lv = Get value: i, "level_db"
                rl$ = Get value: i, "rule"
                if ps = 1
                    @shade: k, (lv + 60) / 6
                    col$ = shade.c$
                elsif rl$ = "forgotten"
                    col$ = "{0.42, 0.18, 0.18}"
                else
                    col$ = "{0.86, 0.86, 0.86}"
                endif
                Font size: 7
                Select inner viewport: 0.6, 7.7, yL0, yL1
                Axes: 0, tOut, 0, nR
                Paint rectangle: col$, max (0, t0), min (t1, tOut), nR - k + 0.14, nR - k + 0.86
            endif
        endfor
        # Independent / Custom: each repetition its own grid (ticks along its lane)
        if quantization > 2
            for k to nR
                if laneGrid[k] > 0
                    if 7.1 * laneGrid[k] / tOut >= 0.04
                        Font size: 7
                        Select inner viewport: 0.6, 7.7, yL0, yL1
                        Axes: 0, tOut, 0, nR
                        @laneColour: k
                        Colour: laneColour.c$
                        Line width: 1
                        n0 = ceiling ((leadS - lanePhase[k]) / laneGrid[k])
                        n1 = floor ((leadS + tOut - lanePhase[k]) / laneGrid[k])
                        for n from n0 to n1
                            gx = lanePhase[k] + n * laneGrid[k] - leadS
                            Draw line: gx, nR - k + 0.01, gx, nR - k + 0.13
                        endfor
                    else
                        gridNote$ = " (fine grids not drawn)"
                    endif
                endif
            endfor
        endif
        # every return: nominal onset (dotted grey), displacement, actual onset (lane colour)
        for i to nEv
            selectObject: evTable
            k = Get value: i, "repetition"
            tOn = Get value: i, "onset_s"
            tNom = Get value: i, "nominal_s"
            snd = Get value: i, "sounded"
            if k <= nR and tOn < tOut
                Font size: 7
                Select inner viewport: 0.6, 7.7, yL0, yL1
                Axes: 0, tOut, 0, nR
                if quantization > 1 and abs (tNom - tOn) > 0.0005 and tNom >= 0 and tNom <= tOut
                    Colour: "{0.45, 0.45, 0.52}"
                    Dotted line
                    Line width: 1
                    Draw line: tNom, nR - k + 0.10, tNom, nR - k + 0.90
                    Solid line
                    @laneColour: k
                    Colour: laneColour.c$
                    Draw line: tNom, nR - k + 0.50, tOn, nR - k + 0.50
                endif
                @laneColour: k
                Colour: if snd = 1 then laneColour.c$ else "{0.70, 0.70, 0.72}" fi
                Line width: 1.5
                Draw line: tOn, nR - k + 0.05, tOn, nR - k + 0.95
                Line width: 1
            endif
        endfor
        for k to nR
            Font size: 6
            Select inner viewport: 0.6, 7.7, yL0, yL1
            Axes: 0, tOut, 0, nR
            @laneColour: k
            Colour: laneColour.c$
            Line width: 1.5
            if nEv = 0 and laneDelay[k] >= 0
                Draw line: laneDelay[k], nR - k + 0.05, laneDelay[k], nR - k + 0.95
            endif
            Line width: 1
            Font size: 6
            Select inner viewport: 0.6, 7.7, yL0, yL1
            Axes: 0, tOut, 0, nR
            Colour: laneColour.c$
            Text: 0.004 * tOut, "left", nR - k + 0.5, "half", "##R" + string$ (k) + "##"
                ... + if quantization > 2 then " " + fixed$ (laneGrid[k], 2) + " s" else "" fi
        endfor
        Font size: 7
        Select inner viewport: 0.6, 7.7, yL0, yL1
        Axes: 0, tOut, 0, nR
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Font size: 7
        Select inner viewport: 0.6, 7.7, yL0, yL1
        Axes: 0, tOut, 0, nR
        Text top: "no", "##Repetitions## - colour = sounds, grey = held back"
            ... + if quantization > 1 then "; dotted = nominal onset, bar = actual onset"
            ... + if quantization = 2 then ", background = shared grid" else ", ticks = own grid" fi
            ... else "" fi + gridNote$
        Font size: 7
        Select inner viewport: 0.6, 7.7, yL0, yL1
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Repetitions"
        # long-term processes: trajectories, source progress, memory tail
        srcEnd = min (tOut, max (0, tIn - leadS))
        Font size: 7
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, tOut, 0, 1
        Paint rectangle: "{1.00, 1.00, 1.00}", 0, tOut, 0, 1
        if srcEnd > 0
            Paint rectangle: "{0.80, 0.87, 0.80}", 0, srcEnd, 0, 0.14
        endif
        if srcEnd < tOut
            Paint rectangle: "{0.93, 0.89, 0.82}", srcEnd, tOut, 0, 0.14
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, tOut, 0, 1
        Colour: "{0.45, 0.45, 0.52}"
        Line width: 1
        Draw line: 0, 0.20, tOut, 0.20
        Draw line: 0, 0.95, tOut, 0.95
        if srcEnd > 0 and srcEnd < tOut
            Colour: "{0.25, 0.45, 0.25}"
            Line width: 2
            Draw line: srcEnd, 0, srcEnd, 1
            Line width: 1
        endif
        trNote$ = ""
        if nTr > 1
            # the temporal spacing (Temporal Convergence), scaled to its own range
            if compositional_process = 3
                selectObject: trTable
                ivMin = Get minimum: "interval_s"
                ivMax = Get maximum: "interval_s"
                ivSpan = max (ivMax - ivMin, 1e-6)
                Font size: 7
                Select inner viewport: 0.6, 7.7, yP0, yP1
                Axes: 0, tOut, 0, 1
                Colour: "{0.48, 0.36, 0.72}"
                Line width: 2
                Dashed line
                for i from 2 to nTr
                    selectObject: trTable
                    xa = Get value: i - 1, "time_s"
                    xb = Get value: i, "time_s"
                    va = Get value: i - 1, "interval_s"
                    vb = Get value: i, "interval_s"
                    Draw line: xa, 0.22 + 0.71 * (va - ivMin) / ivSpan, xb, 0.22 + 0.71 * (vb - ivMin) / ivSpan
                endfor
                Solid line
                Line width: 1
                trNote$ = trNote$ + "dashed: spacing " + fixed$ (ivMax, 2) + " ... " + fixed$ (ivMin, 2) + " s   "
            endif
            # the quantization strength (0 ... 100 %), R1 - and R2 when they compete
            if quantization > 1
                nCurve = if quantization_trajectory = 5 and nR > 1 then 2 else 1 fi
                for kc to nCurve
                    @laneColour: kc
                    Font size: 7
                    Select inner viewport: 0.6, 7.7, yP0, yP1
                    Axes: 0, tOut, 0, 1
                    Colour: if nCurve = 1 then "{0.20, 0.20, 0.30}" else laneColour.c$ fi
                    Line width: 2
                    for i from 2 to nTr
                        selectObject: trTable
                        xa = Get value: i - 1, "time_s"
                        xb = Get value: i, "time_s"
                        va = Get value: i - 1, "strength" + string$ (kc)
                        vb = Get value: i, "strength" + string$ (kc)
                        Draw line: xa, 0.22 + 0.71 * va / 100, xb, 0.22 + 0.71 * vb / 100
                    endfor
                    Line width: 1
                endfor
                trNote$ = trNote$ + "solid: quantization strength 0 ... 100 percent" + if nCurve = 2 then
                    ... " (R1 = odd, R2 = even repetitions)" else "" fi
            endif
        endif
        Font size: 6
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, tOut, 0, 1
        Colour: "{0.25, 0.25, 0.35}"
        if srcEnd > 0.06 * tOut
            Text: 0.004 * tOut, "left", 0.07, "half", "source active"
        endif
        if tOut - srcEnd > 0.12 * tOut
            Text: srcEnd + 0.004 * tOut, "left", 0.07, "half", "source exhausted - memory tail"
        endif
        if offline_duration = 1
            Text: 0.996 * tOut, "right", 0.07, "half", "natural completion"
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, tOut, 0, 1
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Font size: 7
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, tOut, 0, 1
        Text top: "no", "##Long-term processes## - " + if trNote$ = "" then "no long-term trajectory in this setting" else trNote$ fi
        Font size: 7
        Select inner viewport: 0.6, 7.7, yP0, yP1
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Process"
        # output
        selectObject: result
        mx = Get maximum: 0, 0, "None"
        mn = Get minimum: 0, 0, "None"
        rgOut = max (abs (mx), abs (mn), 1e-6)
        if nOutCh = 2
            Font size: 7
            Select inner viewport: 0.6, 7.7, yO0, yO1
            Axes: 0, tOut, -rgOut, rgOut
            Colour: "{0.20, 0.40, 0.80}"
            Draw: 0, 0, -rgOut, rgOut, "no", "curve"
        else
            for ch to nOutCh
                selectObject: result
                chSnd = Extract one channel: ch
                yHi = yO0 + (yO1 - yO0) * (ch - 1) / nOutCh
                yLo = yO0 + (yO1 - yO0) * ch / nOutCh
                Font size: 7
                Select inner viewport: 0.6, 7.7, yHi, yLo
                Axes: 0, tOut, -rgOut, rgOut
                @laneColour: ch
                Colour: laneColour.c$
                Draw: 0, 0, -rgOut, rgOut, "no", "curve"
                Font size: 6
                Select inner viewport: 0.6, 7.7, yHi, yLo
                Axes: 0, 1, 0, 1
                Text: 0.004, "left", 0.8, "half", "##out " + string$ (ch) + "## = R" + string$ (ch)
                removeObject: chSnd
            endfor
        endif
        Font size: 7
        Select inner viewport: 0.6, 7.7, yO0, yO1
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
        Font size: 7
        Select inner viewport: 0.6, 7.7, yO0, yO1
        Axes: 0, tOut, 0, 1
        Marks bottom every: 1, tick, "yes", "yes", "no"
        Text bottom: "yes", "Time (s), on the result's timeline"
        Text top: "no", if nOutCh = 2 then "##Output## (stereo: left above, right below)"
            ... else "##Output## (discrete: " + string$ (nOutCh) + " channels, R k on output k, unpanned"
            ... + if dry_level_dB > -60 then "; the source (Dry_level_dB " + fixed$ (dry_level_dB, 0)
            ... + " dB) equally on every channel)" else ")" fi fi
        Font size: 7
        Select inner viewport: 0.6, 7.7, yO0, yO1
        Axes: 0, 1, 0, 1
        Text special: -0.035, "centre", 0.5, "bottom", "Helvetica", 7, "90", "Output"
        # summary
        Font size: 7
        Select inner viewport: 0.6, 7.7, yS0, yS1
        Axes: 0, 1, 0, 1
        Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
        nLines = 5 + ceiling (nR / 3)
        dy = 1 / (nLines + 1)
        Font size: 7
        Select inner viewport: 0.6, 7.7, yS0, yS1
        Axes: 0, 1, 0, 1
        Colour: "{0.20, 0.20, 0.30}"
        Text: 0.02, "left", 1 - dy, "half", "##Summary##   input " + fixed$ (tIn, 2) + " s  ->  output "
            ... + fixed$ (tOut, 2) + " s (" + odName$[offline_duration] + ")   |   cell " + fixed$ (cell_s, 2) + " s   |   R1 "
            ... + fixed$ (laneCres[1], 1) + " dB ... R" + string$ (nR) + " " + fixed$ (laneCres[nR], 1)
            ... + " dB   |   density " + fixed$ (density_compensation, 2)
        for k to nR
            row = ceiling (k / 3)
            col = (k - 1) mod 3
            @laneColour: k
            Colour: laneColour.c$
            @label: laneName$[k]
            Text: 0.02 + 0.33 * col, "left", 1 - (row + 1) * dy, "half", "##R" + string$ (k) + "## " + label.s$
                ... + ":  " + if nEv > 0 then "" else fixed$ (laneDelay[k], 1) + " s,  " fi
                ... + fixed$ (lanePass[k], 0) + " sound / " + fixed$ (laneBlock[k], 0) + " held back"
                ... + if laneForgot[k] > 0 then " / " + fixed$ (laneForgot[k], 0) + " forgotten" else "" fi
        endfor
        Colour: "{0.20, 0.20, 0.30}"
        Text: 0.02, "left", 1 - (nLines - 3) * dy, "half", "Engine silence trimmed: start "
            ... + extractLine$ (sm$, newline$ + "trim_leading_s=") + " s, end "
            ... + extractLine$ (sm$, newline$ + "trim_trailing_s=") + " s   |   memory tail after the source "
            ... + extractLine$ (sm$, newline$ + "memory_tail_s=") + " s   |   blocks "
            ... + extractLine$ (sm$, newline$ + "src_blocks=") + ", final block "
            ... + extractLine$ (sm$, newline$ + "final_block_s=") + " s"
        @label: quantDesc$
        Text: 0.02, "left", 1 - (nLines - 2) * dy, "half", "Quantization: " + quantLabel$
            ... + if quantization > 1 then " (" + label.s$ + ")  -  " + extractLine$ (sm$, newline$ + "q_moved=")
            ... + " of " + extractLine$ (sm$, newline$ + "q_events=") + " returns moved, mean "
            ... + extractLine$ (sm$, newline$ + "q_mean_shift_s=") + " s" else "" fi
        Text: 0.02, "left", 1 - (nLines - 1) * dy, "half", "Output peak " + fixed$ (peak, 3)
            ... + "   |   limiter max reduction " + limDb$ + " dB   |   clipped samples " + clipped$
        Text: 0.02, "left", 1 - nLines * dy, "half", "Silent cells are not drawn (nothing to select).  "
            ... + if nEv > 0 then "Vertical bars: where each return begins (grey: it stayed silent)."
            ... else "Vertical lines: where each repetition enters ("
            ... + if structWord$ = "delay" then "k x Interval)." else "Range + (k-1) x Interval after block 1)." fi fi
            ... + if compositional_process = 2 then "  Dark red: forgotten (never returns)." else "" fi
        Font size: 7
        Select inner viewport: 0.6, 7.7, yS0, yS1
        Axes: 0, 1, 0, 1
        Colour: "{0.00, 0.00, 0.00}"
        Draw inner box
        Select outer viewport: 0, 8, 0, yS1 + 0.15
    endif
    if decTable
        removeObject: decTable
    endif
    if evTable
        removeObject: evTable
    endif
    if prTable
        removeObject: prTable
    endif
    if trTable
        removeObject: trTable
    endif
    if save_performance > 1
        @importSaved: sm$, "offline"
        appendInfoLine: ""
        appendInfoLine: importSaved.report$
    endif
    selectObject: result
    if play_result
        if nOutCh > 2
            # discrete: played to as many channels as the sound card offers
            nocheck Play
        else
            Play
        endif
    endif
    exitScript: ""
endif

# ============================================================
# LIVE (persistent engine, Demo window)
# ============================================================
headless = environment$ ("AUDIOTOOLS_BD_HEADLESS") = "1"
simulate$ = environment$ ("AUDIOTOOLS_BD_SIMULATE")
if structure = 3 and continuous_delay_architecture > 1
    # v0.10: configuration -> review -> READY -> START (nothing allocated before the review)
    rvArgs$ = session$ + "/review_args.txt"
    rvFile$ = session$ + "/review.txt"
    writeFileLine: rvArgs$, "# Bolero Delay Machine review arguments"
    appendFileLine: rvArgs$, "--out"
    appendFileLine: rvArgs$, rvFile$
    appendFileLine: rvArgs$, "--sr"
    appendFileLine: rvArgs$, fixed$ (sample_rate, 0)
    appendFileLine: rvArgs$, "--live"
    appendFileLine: rvArgs$, "1"
    appendFileLine: rvArgs$, "--session-minutes"
    appendFileLine: rvArgs$, fixed$ (session_minutes, 2)
    @writeCfgArgs: rvArgs$
    appendFileLine: rvArgs$, "#end"
    nocheck runSubprocess: python$, pyScript$, "review", "--args-file", rvArgs$
    if not fileReadable (rvFile$)
        @cleanup
        exitScript: "The review failed (no output from bolero_delay.py)."
    endif
    rv$ = newline$ + readFile$ (rvFile$)
    rvErr$ = extractLine$ (rv$, newline$ + "error=")
    if rvErr$ <> ""
        @cleanup
        exitScript: "Bolero Delay Machine: " + rvErr$
    endif
    @cdReviewPause: rv$, 1, "READY"
endif
argsFile$ = session$ + "/engine_args.txt"
writeFileLine: argsFile$, "# Bolero Delay Machine engine arguments"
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
    appendFileLine: argsFile$, environment$ ("AUDIOTOOLS_BD_SIM_SPEED")
    appendFileLine: argsFile$, "--sim-seconds"
    appendFileLine: argsFile$, environment$ ("AUDIOTOOLS_BD_SIM_SECONDS")
endif
@writeCfgArgs: argsFile$
appendFileLine: argsFile$, "#end"
runSubprocess: python$, pyScript$, "launch", "--args-file", argsFile$

statusFile$ = session$ + "/status.txt"
stopFile$ = session$ + "/stop.request"
startFile$ = session$ + "/start.request"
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
lastInfo$ = ""
while running
    sleep (0.2)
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
        # tests: START is pressed for you
        nocheck writeFileLine: startFile$, "start"
        startSent = 1
    endif
    @infoText
    # Live GUI monitoring belongs to the Demo; Info is for the final report.
    # Keep progress output in headless test runs only.
    if headless and info$ <> lastInfo$
        writeInfoLine: info$
        lastInfo$ = info$
    endif
    if not headless
        @stField: "mem"
        frame$ = engineState$ + stField.v$ + info$ + string$ (stopSent) + livePhase$
        for k to repetitions
            @stField: "lane" + string$ (k)
            frame$ = frame$ + stField.v$
            @stField: "lane" + string$ (k) + "_on"
            frame$ = frame$ + stField.v$
        endfor
        if frame$ <> lastFrame$
            @drawLive: stopSent and running
            lastFrame$ = frame$
        else
            demoShow ()
        endif
        if running and not stopSent
            @demoStopHit
            hit = demoStopHit.hit
            startHit = demoStopHit.start
            if not hit
                demo Font size: 10
                demo Select inner viewport: 0, 100, 0, 100
                demo Axes: 0, 100, 0, 100
                if demoPeekInput ()
                    @demoStopHit
                    hit = demoStopHit.hit
                    startHit = startHit or demoStopHit.start
                endif
            endif
            if hit
                nocheck writeFileLine: stopFile$, "stop"
                stopSent = 1
                tStop = now
            elsif startHit and livePhase$ = "armed" and not startSent
                nocheck writeFileLine: startFile$, "start"
                startSent = 1
            endif
        endif
    endif
endwhile

sm$ = ""
@safeRead: session$ + "/summary.txt"
if safeRead.ok
    sm$ = safeRead.text$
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
final$ = "Bolero Delay Machine " + version$ + " - " + if engineState$ = "error" then "STOPPED - ERROR" else "STOPPED" fi
    ... + newline$ + "PRESET: " + presetLabel$ + "   (" + presetDesc$ + ")" + newline$
    ... + "QUANTIZATION: " + quantLabel$ + if quantDesc$ <> "" then " (" + quantDesc$ + ")" else "" fi
    ... + "   |   ARTICULATION: " + articDesc$ + newline$
    ... + "PROCESS: " + processLabel$ + if processDesc$ <> "" then "   (" + processDesc$ + ")" else "" fi
    ... + "   |   OUTPUT: " + if output_routing = 2 then "discrete " + string$ (repetitions) + " channels" else "stereo" fi
    ... + newline$ + savedReport$ + extractLine$ (st$, newline$ + "message=") + newline$ + cleanupReport$ + newline$ + newline$
final$ = final$ + sm$
if err$ <> ""
    if length (err$) > 1500
        err$ = "..." + right$ (err$, 1500)
    endif
    final$ = final$ + newline$ + "Python engine error output:" + newline$ + err$
endif
writeInfoLine: final$
