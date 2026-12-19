# ============================================================
# Praat AudioTools Plugin
# Script:      Psychoacoustic_Hearing_Profiler.praat
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email:       Shai.Cohen@biu.ac.il
# Version:     0.2 (2026)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# Category:    Analysis
#
# Description:
#   Interactive psychoacoustic experiment in the Demo window: relative
#   pure-tone detection thresholds per ear (125-8000 Hz), manual or
#   adaptive (Hughson-Westlake-inspired yes/no staircase with silent catch
#   trials), a sensitivity profile (absolute / normalised to 1 kHz) and a
#   result Table with CSV export. Educational - not a clinical audiometer.
#
# Pipeline:
#   form -> 1 Setup (channel check, 1 kHz reference, volume) ->
#   2 Measure (overview grid; manual or adaptive per frequency; Table
#   updated after every result) -> 3 Results (graph, summary, CSV) ->
#   Info-window summary; Table kept in the Objects window.
#
# Requires:
#   Praat 7.x GUI (Demo window, asynchronous Play, clock(), sleep(),
#   askForTrust() for CSV export). Not for headless "praat --run".
#   Stereo headphones. No Python, no external files, nothing written to
#   disk except the CSV you choose to export.
#
# Changelog:
#   0.2 (2026-10-22) - after external review
#     * Stimulus/playback status: playStim returns an explicit ok flag; a
#       stimulus that fails its routing/level check is never counted as
#       played - manual mode cannot save on it, an adaptive run stops
#       without storing a result.
#     * Manual mode verification: after every play the listener answers
#       Heard / Not heard. A threshold is "verified" only with >= 2 "heard"
#       at the saved level AND a "not heard" 1-5 dB softer; otherwise it
#       can still be saved, flagged ManualUnverified. Responses that
#       contradict the saved level are flagged Inconsistent.
#     * Graph: lines are broken wherever a protocol frequency has no valid
#       measurement (no curve is drawn through missing data).
#     * Soft-level stimulus quality: measured 16-bit quantisation products
#       weighted by the threshold in quiet; the softest permitted level is
#       now frequency-dependent (125 Hz: 70 dB, 250 Hz: 75 dB, others
#       80 dB) so products stay >= 15 dB less detectable than the tone.
#       (TPDF dither was evaluated and does not help.)
#     * Protocols: "Quick classroom test" (5 frequencies per ear: 1, 2, 4
#       kHz, 500, 250 Hz) and "Full psychoacoustic profile" (9 frequencies
#       + 1 kHz retest). New Table column Protocol; untested steps are
#       "NotInProtocol" and can still be measured from the overview.
#     * Standard AudioTools header.
#   0.1 (2026-10-22) - first version: manual + adaptive modes, catch
#     trials, reliability flags, results graph, Table, CSV, resume.
#
# Citation:
#   Cohen, S. (2026). Psychoacoustic_Hearing_Profiler.praat (v0.2).
#   Praat AudioTools plugin. https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# ============================================================
#
# WHAT IT IS
#   An interactive, educational psychoacoustics experiment in the Praat Demo
#   window. It measures RELATIVE pure-tone detection thresholds for the right
#   and left ear separately at 125-8000 Hz and draws a sensitivity profile.
#   It is NOT a clinical audiometer and gives no diagnosis.
#
# LEVEL CONVENTION (uncalibrated)
#   Attenuation A_dB is relative to a digital full-scale sine (amplitude 1.0):
#       amplitude = 1.0 * 10^(-A_dB / 20)
#   It is not dB SPL and not dB HL: the acoustic level depends on the
#   headphones and the system volume, which this script cannot know.
#   Usable range: 20 dB (loudest allowed; peak 0.1 = -20 dBFS) to the
#   softest permitted level: 80 dB (peak 1e-4), but 75 dB at 250 Hz and
#   70 dB at 125 Hz. Praat plays 16-bit integers without dither; at soft
#   levels the quantisation products (measured, replicated offline) were
#   weighted by the threshold in quiet, and the limit keeps them >= 15 dB
#   less detectable than the tone (at 125 Hz / 80 dB they were only ~3 dB
#   below: the listener could have detected distortion near 2.4 kHz
#   instead of the 125 Hz tone). A threshold outside the range is reported
#   as a bound (Ceiling / NotDetected), never as an invented number.
#
# STIMULUS
#   Three pure-tone pulses (default 250 ms, raised-cosine 20 ms ramps,
#   200 ms gaps), stereo, with signal ONLY in the tested ear's channel
#   (Praat channel 1 = left, 2 = right). Every stimulus is checked before
#   playing: the tested channel must have the intended peak (within 2 %) and
#   the other channel must be exactly zero. Stimuli play with
#   "asynchronous Play" and the temporary Sound is removed immediately
#   (documented in the Praat manual: the sound keeps playing), so no
#   temporary object is ever left waiting for user input.
#
# SEQUENCE (each ear)
#   Full profile: 1000, 2000, 3000, 4000, 6000, 8000, 500, 250, 125 Hz, then
#   1000 Hz again (retest: test-retest consistency).
#   Quick classroom test: 1000, 2000, 4000, 500, 250 Hz (no retest).
#   Any cell can be (re)measured from the overview - also one outside the
#   chosen protocol; a new value replaces the old one.
#
# MODE A - MANUAL
#   Starts at 40 dB (clearly audible). The listener makes the tone softer in
#   coarse (5 dB) or fine (1 dB) steps, plays it, and answers Heard / Not
#   heard after each play. Save is possible once the level was heard.
#   VERIFIED threshold L: >= 2 "heard" at L and >= 1 "not heard" at a level
#   1-5 dB softer than L. Otherwise the value is stored with the flag
#   ManualUnverified. "Heard" softer than L, or "not heard" >= 5 dB louder
#   than L, adds the flag Inconsistent. Saving at the softest permitted
#   level records "Ceiling" (verified with >= 2 "heard"); "Not heard even at
#   20 dB" records "NotDetected" (verified with >= 2 "not heard" at 20 dB).
#
# MODE B - ADAPTIVE (Hughson-Westlake-inspired, timed single-interval yes/no)
#   * Each trial: the listener presses SPACE to start a listening interval;
#     the stimulus starts after a random 0.5-1.5 s (so the start of the
#     interval does not reveal the tone onset); 0.4 s after the stimulus the
#     question appears and the listener answers Yes (Y) / No (N).
#   * Silent catch trials: an all-zero Sound of identical duration is played
#     through the same path (identical device on/off artefacts) after every
#     3-6 tone trials (the first after 1-3). "Yes" on a catch trial counts
#     as FalsePositiveCount. After any false positive, extra catch trials
#     are added until at least 4 have been run.
#   * Answers already queued when the question appears (pressed during the
#     interval, < 0.12 s after the question) are not accepted; they are
#     counted in UnsolicitedResponses and the question is repeated.
#   * Familiarisation: start at 40 dB; "no" -> 10 dB louder (down to 20 dB).
#     Two "no" at 20 dB -> NotDetected.
#   * Search: "yes" -> 10 dB softer; "no" -> 5 dB louder (larger steps when
#     decreasing level, smaller when increasing).
#   * A presentation that follows a "no" is ASCENDING. Threshold = the first
#     level at which ascending presentations gave >= 2 "yes" and at least
#     half of them (2 of 2, 2 of 3, 2 of 4, 3 of 5 ...). A single accidental
#     "yes" can therefore never set a threshold.
#   * Ceiling: three "yes" at 80 dB -> "Ceiling" (threshold >= 80 dB).
#   * Limits: 30 tone trials or 240 s per frequency -> "Indeterminate".
#   * "Yes" on at least half of >= 4 catch trials (>= 2) -> "Indeterminate"
#     with flag ResponseBias: no threshold or bound is reported.
#   * Flags: FalsePositives (>= 2, or > 25 % of catches), UnsolicitedResponses
#     (>= 3), Inconsistent (heard >= 15 dB softer, or missed >= 15 dB louder,
#     than the threshold), RetestDiff>10dB (1 kHz retest).
#   * WHY NOT "PRESS WHENEVER YOU HEAR IT", AND WHY TRIALS ARE SELF-STARTED:
#     two Praat 7.0 Demo-window problems, both reproduced on Praat 7.0
#     (Linux) with minimal scripts independent of this one:
#     (1) a key press or click arriving during demoPeekInput makes the Demo
#         window resume the script re-entrantly -> error dialog ("script
#         that was waiting for input no longer exists") or an assertion
#         crash of Praat (Interpreter.cpp);
#     (2) closing the Demo window during a sleep()/demoShow() animation loop
#         crashes Praat (segmentation fault).
#     This script therefore takes all input with demoWaitForInput, never
#     calls demoPeekInput, and calls demoShow only once per trial, at once
#     after the listener's SPACE (never after a sleep), so a window-close
#     request made during the interval is handled by the next
#     demoWaitForInput instead (clean "You interrupted the script").
#     Consequences: no reaction times; two key presses per trial.
#   * Timing: sleep() and asynchronous Play are reliable to a few tens of
#     milliseconds; audio-device latency is unknown but is absorbed by the
#     0.4 s tail before the question. Closing the Demo window during the
#     ~2 s interval stops the script cleanly at the next question.
#
# RESULTS
#   Lines join two protocol frequencies only when both have a valid
#   measurement; missing, indeterminate and bounded values break the line.
#   Graph: log frequency vs. attenuation at threshold. Higher = detected at a
#   softer digital signal = more sensitive IN THIS SETUP. Right ear red
#   circles, left ear blue crosses, grey for axes/reference. Two modes:
#   absolute, and normalised per ear to its 1 kHz threshold:
#       RelativeTo1000Hz_dB = Attenuation(f) - Attenuation(1000 Hz)
#   (positive = detected at a softer signal than 1 kHz).
#   Table "HearingProfile_<code>" (kept in the Objects window, updated after
#   every saved measurement, so an interrupted session keeps its data). CSV
#   export via a save dialog; an existing file is never overwritten without
#   explicit confirmation.
#
# RESUME
#   Select a HearingProfile Table before running: a copy is made and the
#   session continues from it (the selected Table itself is not changed).
#
# OBJECTS
#   No Sound needs to be selected. Pre-existing objects are never modified or
#   removed. Created: one Table (kept). Temporary Sounds exist only for a few
#   milliseconds inside one procedure and are removed before any user input.
#
# SAFETY
#   A digital level cannot guarantee a safe sound pressure. Start with low
#   hardware volume. Stop sound / Exit are available on every screen;
#   closing the Demo window also stops the script (the Table remains).
# ============================================================================

form: "Psychoacoustic Hearing Profiler 0.2"
	comment: "Educational relative-threshold experiment - not a clinical audiometer."
	sentence: "Participant_code", "P01"
	sentence: "Headphone_model", ""
	optionmenu: "Measurement_mode", 1
		option: "Manual threshold search"
		option: "Adaptive staircase"
	optionmenu: "Protocol", 2
		option: "Quick classroom test (5 frequencies per ear)"
		option: "Full psychoacoustic profile (9 frequencies + 1 kHz retest)"
	optionmenu: "Ear_order", 1
		option: "Right ear first"
		option: "Left ear first"
	positive: "Pulse_duration_ms", "250"
	comment: "To resume a session, select its HearingProfile Table before running."
endform

# ---------------------------------------------------------------- constants
version$ = "0.2"
if praatVersion < 6434
	exitScript: "This script needs Praat 6.4.34 or newer (Praat 7.x recommended)."
endif
if pulse_duration_ms < 100 or pulse_duration_ms > 1000
	exitScript: "Pulse duration must be between 100 and 1000 ms."
endif

fs = 44100
attMin = 20
attMax = 80
calAtt = 30
startAtt = 40
aRef = 1.0
aCap = aRef * 10 ^ (-attMin / 20)
gapDur = 0.200

nSteps = 10
stepF# = {1000, 2000, 3000, 4000, 6000, 8000, 500, 250, 125, 1000}
nRows = 2 * nSteps
# softest permitted level per step (16-bit quantisation limit, see header)
for k to nSteps
	attMaxK [k] = 80
	if stepF# [k] = 250
		attMaxK [k] = 75
	elsif stepF# [k] = 125
		attMaxK [k] = 70
	endif
endfor
protocolSel = protocol
@setProtocol

earName$ [1] = "Right"
earName$ [2] = "Left"
earCh [1] = 2
earCh [2] = 1
earCol$ [1] = "{0.80, 0.12, 0.12}"
earCol$ [2] = "{0.12, 0.32, 0.80}"
gText$ = "{0.35, 0.35, 0.35}"
gLine$ = "{0.60, 0.60, 0.60}"
gPanel$ = "{0.94, 0.94, 0.94}"
gBtn$ = "{0.97, 0.97, 0.97}"
gPrim$ = "{0.86, 0.86, 0.86}"

if ear_order = 1
	earOrd [1] = 1
	earOrd [2] = 2
else
	earOrd [1] = 2
	earOrd [2] = 1
endif

# adaptive parameters
stepSofter = 10
stepLouder = 5
maxTone = 30
maxTime = 240
catchMin = 3
catchMax = 6
leadMin = 0.5
leadMax = 1.5
tailDur = 0.4
earlyLimit = 0.12

# ---------------------------------------------------------------- test hooks
# (only active when the environment variable HP_TEST is "1"; normal use never sets it)
testMode = environment$ ("HP_TEST") = "1"
tAct$ = ""
simOn = 0
fastSim = 0
noPlay = 0
logPath$ = ""
if testMode
	tAct$ = environment$ ("HP_TEST_ACTIONS")
	simSpec$ = environment$ ("HP_TEST_LISTENER")
	simOn = simSpec$ <> ""
	fastSim = environment$ ("HP_TEST_FAST") = "1"
	noPlay = environment$ ("HP_TEST_NOPLAY") = "1" or fastSim
	logPath$ = environment$ ("HP_TEST_LOG")
	if environment$ ("HP_TEST_MAXTONE") <> ""
		maxTone = number (environment$ ("HP_TEST_MAXTONE"))
	endif
	if environment$ ("HP_TEST_SEED") <> ""
		random_initializeWithSeedUnsafelyButPredictably (number (environment$ ("HP_TEST_SEED")))
	endif
	if simOn
		simFa = extractNumber (simSpec$, "fa=")
		simSpread = extractNumber (simSpec$, "spread=")
		simUnsol = extractNumber (simSpec$, "unsol=")
		if simFa = undefined
			simFa = 0
		endif
		if simSpread = undefined
			simSpread = 0
		endif
		if simUnsol = undefined
			simUnsol = 0
		endif
	endif
endif

# ---------------------------------------------------------------- session data
pulseDur = pulse_duration_ms / 1000
code$ = participant_code$
hp$ = headphone_model$
sessionDate$ = date$ ()
modeSel = measurement_mode
resumed = 0
tab = 0
stimError$ = ""
srcName$ = ""

for i to nRows
	thr [i] = undefined
	bound [i] = undefined
	rel [i] = undefined
	ik = i - ((i - 1) div nSteps) * nSteps
	stat$ [i] = if stepActive [ik] then "Pending" else "NotInProtocol" fi
	mode$ [i] = "NA"
	trials [i] = 0
	catches [i] = undefined
	fp [i] = undefined
	unsol [i] = undefined
	measFlag$ [i] = ""
	relFlag$ [i] = ""
	when$ [i] = "NA"
endfor

# Resume from a selected HearingProfile Table (a copy is used; the original is untouched)
nTabSel = numberOfSelected ("Table")
if nTabSel = 1
	src = selected ("Table")
	selectObject: src
	nr = Get number of rows
	cStat = Get column index: "ThresholdStatus"
	cFreq = Get column index: "Frequency_Hz"
	cEar = Get column index: "Ear"
	cThr = Get column index: "ThresholdAttenuation_dB"
	cPul = Get column index: "PulseDuration_ms"
	if nr = nRows and cStat > 0 and cFreq > 0 and cEar > 0 and cThr > 0 and cPul > 0
		layoutOK = 1
		for i to nRows
			ri = (i - 1) div nSteps + 1
			rk = i - (ri - 1) * nSteps
			ear$ = Get value: i, "Ear"
			fr = Get value: i, "Frequency_Hz"
			if ear$ <> earName$ [ri] or fr <> stepF# [rk]
				layoutOK = 0
			endif
		endfor
		if layoutOK
			srcName$ = selected$ ("Table")
			p = Get value: 1, "PulseDuration_ms"
			if p <> undefined
				pulseDur = p / 1000
			endif
			cPro = Get column index: "Protocol"
			if cPro > 0
				pr$ = Get value: 1, "Protocol"
				protocolSel = if left$ (pr$, 5) = "Quick" then 1 else 2 fi
				@setProtocol
			endif
			c$ = Get value: 1, "ParticipantCode"
			if c$ <> ""
				code$ = c$
			endif
			h$ = Get value: 1, "HeadphoneModel"
			if h$ <> "" and h$ <> "NA"
				hp$ = h$
			endif
			for i to nRows
				stat$ [i] = Get value: i, "ThresholdStatus"
				v$ = Get value: i, "ThresholdAttenuation_dB"
				thr [i] = number (v$)
				v$ = Get value: i, "RangeBound_dB"
				bound [i] = number (v$)
				mode$ [i] = Get value: i, "MeasurementMode"
				v$ = Get value: i, "TrialCount"
				trials [i] = number (v$)
				if trials [i] = undefined
					trials [i] = 0
				endif
				v$ = Get value: i, "CatchTrials"
				catches [i] = number (v$)
				v$ = Get value: i, "FalsePositiveCount"
				fp [i] = number (v$)
				v$ = Get value: i, "UnsolicitedResponses"
				unsol [i] = number (v$)
				measFlag$ [i] = Get value: i, "MeasurementFlag"
				if measFlag$ [i] = "NA"
					measFlag$ [i] = ""
				endif
				when$ [i] = Get value: i, "MeasuredAt"
			endfor
			resumed = 1
		endif
	endif
endif
rampDur = min (0.020, pulseDur / 4)
stimDur = 3 * pulseDur + 2 * gapDur

if code$ = ""
	code$ = "anonymous"
endif
if hp$ = ""
	hp$ = "not specified"
endif
tabName$ = "HearingProfile_" + replace_regex$ (code$, "[^A-Za-z0-9]", "_", 0)
@createTable
@renorm
@writeAll
@log: "START resumed=" + string$ (resumed) + " pulse=" + fixed$ (pulseDur, 3)

# ---------------------------------------------------------------- main loop
if resumed
	screen$ = "setup"
	resumeNote$ = "Resumed from " + srcName$ + " (copy). Re-check channels and keep the volume as before."
else
	screen$ = "setup"
	resumeNote$ = ""
endif
chkL$ = ""
chkR$ = ""
playedL = 0
playedR = 0
refPlayed = 0
resView = 1
selRow = 0
curE = 0
curK = 0
demoWindowTitle: "Psychoacoustic Hearing Profiler " + version$
while screen$ <> "exit"
	if screen$ = "setup"
		@setupScreen
	elsif screen$ = "hub"
		@hubScreen
	elsif screen$ = "manual"
		@manualScreen
	elsif screen$ = "adaptive"
		@adaptiveScreen
	elsif screen$ = "results"
		@resultsScreen
	else
		screen$ = "exit"
	endif
endwhile
@finish

# ============================================================================
#                                PROCEDURES
# ============================================================================

procedure setProtocol
	for .k to nSteps
		stepActive [.k] = 1
		if protocolSel = 1
			stepActive [.k] = stepF# [.k] = 1000 and .k = 1 or stepF# [.k] = 2000 or stepF# [.k] = 4000 or stepF# [.k] = 500 or stepF# [.k] = 250
		endif
	endfor
	protocolName$ = if protocolSel = 1 then "Quick classroom test" else "Full psychoacoustic profile" fi
endproc

procedure log: .s$
	if logPath$ <> ""
		appendFileLine: logPath$, .s$
	endif
endproc

procedure stopSound
	if not noPlay
		nocheck Stop playing sound
	endif
endproc

# ---------------------------------------------------------------- stimulus
# .ch: 1 = left, 2 = right, 0 = both (reference tone only); .silent = catch trial
procedure playStim: .ch, .f, .att, .silent
	.amp = aRef * 10 ^ (-.att / 20)
	if .amp > aCap
		.amp = aCap
	endif
	.d = pulseDur
	.r = rampDur
	.s = Create Sound from formula: "hp_stimulus", 2, 0, stimDur, fs, "0"
	if not .silent
		for .p to 3
			.t0 = (.p - 1) * (.d + gapDur)
			.t1 = .t0 + .d
			if .ch = 0
				.c1 = 1
				.c2 = 2
			else
				.c1 = .ch
				.c2 = .ch
			endif
			Formula (part): .t0, .t1, .c1, .c2, "if x < .t0 or x > .t1 then 0 else .amp * sin (2 * pi * .f * (x - .t0)) * (if x - .t0 < .r then 0.5 - 0.5 * cos (pi * (x - .t0) / .r) else if .t1 - x < .r then 0.5 - 0.5 * cos (pi * (.t1 - x) / .r) else 1 fi fi) fi"
		endfor
	endif
	# verify routing and level before anything is played
	for .c to 2
		selectObject: .s
		.x = Extract one channel: .c
		.pk [.c] = Get absolute extremum: 0, 0, "Sinc70"
		removeObject: .x
	endfor
	selectObject: .s
	.ok = 1
	for .c to 2
		.want = 0
		if not .silent and (.ch = 0 or .ch = .c)
			.want = .amp
		endif
		if .want = 0
			if .pk [.c] <> 0
				.ok = 0
			endif
		elsif abs (.pk [.c] - .want) > 0.02 * .want
			.ok = 0
		endif
	endfor
	if testMode and environment$ ("HP_TEST_STIMFAIL") = "1"
		.ok = 0
	endif
	# .ok is the explicit result for the caller. It covers generation, routing and level.
	# Praat offers a script no way to detect an asynchronous-playback failure without
	# aborting, so audibility of the device path is confirmed by the listener in Setup.
	if .ok
		if not noPlay
			nocheck asynchronous Play
		endif
	else
		stimError$ = "Stimulus check failed (channel " + string$ (.ch) + ", " + string$ (.f) + " Hz) - not played."
	endif
	removeObject: .s
	@log: "STIM ch=" + string$ (.ch) + " f=" + string$ (.f) + " att=" + string$ (.att) + " silent=" + string$ (.silent) + " amp=" + fixed$ (.amp, 7) + " pkL=" + fixed$ (.pk [1], 7) + " pkR=" + fixed$ (.pk [2], 7) + " ok=" + string$ (.ok)
endproc

# ---------------------------------------------------------------- Table
procedure createTable
	tab = Create Table with column names: tabName$, nRows, "ParticipantCode Protocol Ear Step Frequency_Hz ThresholdAttenuation_dB RelativeTo1000Hz_dB RangeBound_dB MeasurementMode TrialCount CatchTrials FalsePositiveCount UnsolicitedResponses RepeatMeasurement ThresholdStatus ReliabilityFlag MeasurementFlag PulseDuration_ms HeadphoneModel MeasuredAt SessionDate LevelReference ToolVersion"
endproc

procedure setNum: .row, .col$, .v
	if .v = undefined
		Set string value: .row, .col$, "NA"
	else
		Set numeric value: .row, .col$, .v
	endif
endproc

procedure combinedFlag: .i
	.s$ = measFlag$ [.i]
	if .s$ = ""
		.s$ = "NA"
	endif
	if relFlag$ [.i] <> ""
		if .s$ = "OK" or .s$ = "NA"
			.s$ = relFlag$ [.i]
		else
			.s$ = .s$ + ";" + relFlag$ [.i]
		endif
	endif
endproc

procedure writeAll
	selectObject: tab
	for .i to nRows
		.e = (.i - 1) div nSteps + 1
		.k = .i - (.e - 1) * nSteps
		Set string value: .i, "ParticipantCode", code$
		Set string value: .i, "Protocol", protocolName$
		Set string value: .i, "Ear", earName$ [.e]
		Set numeric value: .i, "Step", .k
		Set numeric value: .i, "Frequency_Hz", stepF# [.k]
		@setNum: .i, "ThresholdAttenuation_dB", thr [.i]
		@setNum: .i, "RelativeTo1000Hz_dB", rel [.i]
		@setNum: .i, "RangeBound_dB", bound [.i]
		Set string value: .i, "MeasurementMode", mode$ [.i]
		Set numeric value: .i, "TrialCount", trials [.i]
		@setNum: .i, "CatchTrials", catches [.i]
		@setNum: .i, "FalsePositiveCount", fp [.i]
		@setNum: .i, "UnsolicitedResponses", unsol [.i]
		Set string value: .i, "RepeatMeasurement", if .k = nSteps then "yes" else "no" fi
		Set string value: .i, "ThresholdStatus", stat$ [.i]
		@combinedFlag: .i
		Set string value: .i, "ReliabilityFlag", combinedFlag.s$
		Set string value: .i, "MeasurementFlag", if measFlag$ [.i] = "" then "NA" else measFlag$ [.i] fi
		Set numeric value: .i, "PulseDuration_ms", round (pulseDur * 1000)
		Set string value: .i, "HeadphoneModel", hp$
		Set string value: .i, "MeasuredAt", when$ [.i]
		Set string value: .i, "SessionDate", sessionDate$
		Set string value: .i, "LevelReference", "dB attenuation re digital full-scale sine (uncalibrated; not dB SPL or dB HL)"
		Set string value: .i, "ToolVersion", "Psychoacoustic_Hearing_Profiler " + version$
	endfor
endproc

# normalisation to each ear's 1 kHz threshold + retest comparison
procedure renorm
	for .e to 2
		.i1 = (.e - 1) * nSteps + 1
		.i10 = .i1 + nSteps - 1
		.ref = undefined
		refSrc$ [.e] = "none"
		if stat$ [.i1] = "Measured"
			.ref = thr [.i1]
			refSrc$ [.e] = "initial"
		elsif stat$ [.i10] = "Measured"
			.ref = thr [.i10]
			refSrc$ [.e] = "retest"
		endif
		refVal [.e] = .ref
		for .k to nSteps
			.i = (.e - 1) * nSteps + .k
			if stat$ [.i] = "Measured" and .ref <> undefined
				rel [.i] = thr [.i] - .ref
			else
				rel [.i] = undefined
			endif
			relFlag$ [.i] = ""
		endfor
		retestD [.e] = undefined
		if stat$ [.i1] = "Measured" and stat$ [.i10] = "Measured"
			retestD [.e] = thr [.i10] - thr [.i1]
			if abs (retestD [.e]) > 10
				relFlag$ [.i1] = "RetestDiff>10dB"
				relFlag$ [.i10] = "RetestDiff>10dB"
			endif
		endif
	endfor
endproc

procedure storeResult: .i, .status$, .thr, .bound, .mode$, .trials, .catches, .fp, .unsol, .flag$
	.old$ = stat$ [.i]
	stat$ [.i] = .status$
	thr [.i] = .thr
	bound [.i] = .bound
	mode$ [.i] = .mode$
	trials [.i] = .trials
	catches [.i] = .catches
	fp [.i] = .fp
	unsol [.i] = .unsol
	measFlag$ [.i] = .flag$
	when$ [.i] = date$ ()
	@renorm
	@writeAll
	@log: "STORE row=" + string$ (.i) + " replaced=" + .old$ + " status=" + .status$ + " thr=" + string$ (.thr) + " bound=" + string$ (.bound) + " trials=" + string$ (.trials) + " catches=" + string$ (.catches) + " fp=" + string$ (.fp) + " unsol=" + string$ (.unsol) + " flag=" + .flag$
endproc

# ---------------------------------------------------------------- drawing helpers
procedure frame
	demo Select inner viewport: 0, 100, 0, 100
	demo Axes: 0, 100, 0, 100
endproc

procedure font: .size
	demo Font size: .size
	@frame
endproc

procedure txt: .x, .align$, .y, .size, .col$, .s$
	@font: .size
	demo Colour: .col$
	demo Text: .x, .align$, .y, "half", .s$
	demo Black
endproc

procedure clean: .s$
	.s$ = replace$ (.s$, "\", "\bs", 0)
	.s$ = replace$ (.s$, "_", "\_ ", 0)
	.s$ = replace$ (.s$, "%", "\% ", 0)
	.s$ = replace$ (.s$, "#", "\# ", 0)
	.s$ = replace$ (.s$, "^", "\^ ", 0)
endproc

procedure resetButtons
	nBtn = 0
endproc

# style: 0 normal, 1 primary, 2 disabled, 3 selected (toggle)
procedure btn: .id$, .x1, .x2, .y1, .y2, .label$, .key$, .style, .col$
	@frame
	if .style = 2
		demo Paint rectangle: "{0.985, 0.985, 0.985}", .x1, .x2, .y1, .y2
		demo Colour: "{0.75, 0.75, 0.75}"
	elsif .style = 1
		demo Paint rectangle: gPrim$, .x1, .x2, .y1, .y2
		demo Colour: .col$
	elsif .style = 3
		demo Paint rectangle: "{0.80, 0.80, 0.80}", .x1, .x2, .y1, .y2
		demo Colour: .col$
	else
		demo Paint rectangle: gBtn$, .x1, .x2, .y1, .y2
		demo Colour: .col$
	endif
	demo Line width: if .style = 1 then 2 else 1 fi
	demo Draw rectangle: .x1, .x2, .y1, .y2
	demo Line width: 1
	@font: 13
	if .style = 2
		demo Colour: "{0.70, 0.70, 0.70}"
	else
		demo Colour: .col$
	endif
	demo Text: (.x1 + .x2) / 2, "centre", (.y1 + .y2) / 2, "half", .label$
	demo Black
	if .style <> 2
		nBtn += 1
		btnId$ [nBtn] = .id$
		bx1 [nBtn] = .x1
		bx2 [nBtn] = .x2
		by1 [nBtn] = .y1
		by2 [nBtn] = .y2
		bKey$ [nBtn] = .key$
	endif
endproc

procedure header: .stage, .sub$
	demo Erase all
	@frame
	demo Paint rectangle: "white", 0, 100, 0, 100
	@txt: 2, "left", 96.5, 18, "Black", "##Psychoacoustic Hearing Profiler## " + version$
	for .s to 3
		.lab$ = if .s = 1 then "1  Setup" else if .s = 2 then "2  Measure" else "3  Results" fi fi
		.x1 = 64 + (.s - 1) * 12
		if .s = .stage
			demo Paint rectangle: gPrim$, .x1, .x1 + 11.5, 94.2, 98.8
			@txt: .x1 + 5.75, "centre", 96.5, 13, "Black", "##" + .lab$ + "##"
		else
			@txt: .x1 + 5.75, "centre", 96.5, 13, gText$, .lab$
		endif
	endfor
	@clean: code$
	.c$ = clean.s$
	@clean: hp$
	.h$ = clean.s$
	.m$ = if modeSel = 1 then "manual" else "adaptive" fi
	@txt: 2, "left", 91.6, 11, gText$, "Participant " + .c$ + "  ·  Headphones " + .h$ + "  ·  Mode " + .m$ + "  ·  3 pulses × " + fixed$ (pulseDur * 1000, 0) + " ms"
	if .sub$ <> ""
		@txt: 98, "right", 91.6, 11, gText$, .sub$
	endif
	@frame
	demo Colour: gLine$
	demo Draw line: 0, 89.5, 100, 89.5
	demo Draw line: 0, 4.5, 100, 4.5
	demo Black
	@txt: 50, "centre", 2.3, 10, gText$, "Levels are dB of attenuation relative to an uncalibrated digital reference (full-scale sine) - not dB SPL, not dB HL.  Educational instrument: no diagnosis."
	if stimError$ <> ""
		@txt: 50, "centre", 6.6, 12, "Black", "##" + stimError$ + "##"
		stimError$ = ""
	endif
	@resetButtons
endproc

# ---------------------------------------------------------------- input
procedure waitAction
	.a$ = ""
	if testMode and tAct$ <> "" and tAct$ <> "END"
		.p = index (tAct$, ";")
		if .p = 0
			.a$ = tAct$
			tAct$ = "END"
		else
			.a$ = left$ (tAct$, .p - 1)
			tAct$ = mid$ (tAct$, .p + 1, length (tAct$) - .p)
			if tAct$ = ""
				tAct$ = "END"
			endif
		endif
		@log: "ACTION " + .a$
		if left$ (.a$, 2) = "zz"
			# test hook: pause (lets the previous stimulus finish), then take the next action
			sleep (number (mid$ (.a$, 3, length (.a$) - 2)))
			@waitAction
			.a$ = waitAction.a$
		endif
		if .a$ = "WAIT"
			# test hook: hand control to real input from here on
			.a$ = ""
			tAct$ = ""
		endif
	elsif testMode and tAct$ = "END"
		.a$ = "exit"
		@log: "ACTION exit (queue empty)"
	endif
	if .a$ = "" and not (testMode and tAct$ = "END")
		@frame
		while .a$ = ""
			demoWaitForInput ()
			@frame
			if demoClicked ()
				for .b to nBtn
					if .a$ = "" and demoClickedIn (bx1 [.b], bx2 [.b], by1 [.b], by2 [.b])
						.a$ = btnId$ [.b]
					endif
				endfor
			elsif demoKeyPressed ()
				.k$ = demoKey$ ()
				for .b to nBtn
					if .a$ = "" and bKey$ [.b] <> "" and index (bKey$ [.b], .k$) > 0
						.a$ = btnId$ [.b]
					endif
				endfor
			endif
		endwhile
		@log: "ACTION " + .a$ + " (user)"
	endif
endproc

# ---------------------------------------------------------------- screen 1: setup
procedure setupScreen
	.done = 0
	.msg$ = resumeNote$
	while .done = 0
		@header: 1, ""
		@txt: 3, "left", 85.5, 15, "Black", "##Before you start##"
		.y = 81
		.ln$ [1] = "1   Use stereo headphones (not loudspeakers) in a quiet room."
		.ln$ [2] = "2   Turn the computer's hardware volume LOW before playing anything."
		.ln$ [3] = "3   Play the 1 kHz reference and raise the volume gradually until the"
		.ln$ [4] = "     tone is clearly audible and comfortable - soft, never loud."
		.ln$ [5] = "4   Do not change the volume, balance or audio effects until the end:"
		.ln$ [6] = "     all levels are relative to this one setting."
		.ln$ [7] = "5   Check the channels: the LEFT tone must be heard only in the left"
		.ln$ [8] = "     ear, the RIGHT tone only in the right ear."
		.ln$ [9] = ""
		.ln$ [10] = "##Safety.## A digital level cannot guarantee a safe sound pressure - it"
		.ln$ [11] = "depends on your device and volume. If any tone is uncomfortable, press"
		.ln$ [12] = "Stop sound or Exit at once and lower the volume."
		.ln$ [13] = ""
		.ln$ [14] = "##Meaning.## Results are dB of attenuation re an uncalibrated digital"
		.ln$ [15] = "reference, not dB SPL or dB HL. This is a psychoacoustics exercise, not"
		.ln$ [16] = "a hearing test; it cannot detect or diagnose hearing loss."
		for .j to 16
			@txt: 3, "left", .y, 12, "Black", .ln$ [.j]
			.y -= 3.9
		endfor
		if .msg$ <> ""
			@txt: 3, "left", 12, 12, "Black", "##" + .msg$ + "##"
		endif
		# right column: controls
		@txt: 60, "left", 85.5, 15, "Black", "##Channel check and volume##"
		@btn: "chkL", 60, 78, 74, 80.5, "Play LEFT-channel tone", "l", 0, earCol$ [2]
		if playedL
			@txt: 80, "left", 82.3, 11, gText$, "heard in:"
			@btn: "aL_left", 80, 86, 74, 80.5, "left", "", if chkL$ = "left" then 3 else 0 fi, "Black"
			@btn: "aL_right", 86.5, 92.5, 74, 80.5, "right", "", if chkL$ = "right" then 3 else 0 fi, "Black"
			@btn: "aL_both", 93, 98, 74, 80.5, "both", "", if chkL$ = "both" then 3 else 0 fi, "Black"
		endif
		@btn: "chkR", 60, 78, 65, 71.5, "Play RIGHT-channel tone", "r", 0, earCol$ [1]
		if playedR
			@btn: "aR_left", 80, 86, 65, 71.5, "left", "", if chkR$ = "left" then 3 else 0 fi, "Black"
			@btn: "aR_right", 86.5, 92.5, 65, 71.5, "right", "", if chkR$ = "right" then 3 else 0 fi, "Black"
			@btn: "aR_both", 93, 98, 65, 71.5, "both", "", if chkR$ = "both" then 3 else 0 fi, "Black"
		endif
		.chanOK = chkL$ = "left" and chkR$ = "right"
		if chkL$ = "right" and chkR$ = "left"
			.cm$ = "Channels are reversed: turn the headphones around and check again."
		elsif chkL$ = "both" or chkR$ = "both"
			.cm$ = "Heard in both ears: check mono / balance / spatial-audio settings."
		elsif chkL$ = "right" or chkR$ = "left"
			.cm$ = "Unexpected side: check the headphone cable and the balance setting."
		elsif .chanOK
			.cm$ = "Channel mapping confirmed: left → left ear, right → right ear."
		else
			.cm$ = "Play each channel and say where you heard it."
		endif
		@txt: 60, "left", 61.5, 11, "Black", .cm$
		@btn: "cal", 60, 98, 50, 57, "Play 1 kHz reference (" + fixed$ (calAtt, 0) + " dB, both ears)", "c", 0, "Black"
		@txt: 60, "left", 46.5, 11, gText$, "Reference played " + string$ (refPlayed) + "×. Adjust the hardware volume between plays; then leave it."
		@btn: "stop", 60, 78, 37, 43, "Stop sound", "s", 0, "Black"
		@btn: "exit", 80, 98, 37, 43, "Exit", "", 0, "Black"
		.ready = .chanOK and refPlayed > 0
		@btn: "begin", 60, 98, 20, 30, "Volume set - begin measuring  ▸", "b", if .ready then 1 else 2 fi, "Black"
		if not .ready
			@txt: 79, "centre", 16.5, 11, gText$, "Enabled after both channel checks and at least one reference play."
		endif
		@frame
		@waitAction
		.a$ = waitAction.a$
		.msg$ = ""
		if .a$ = "chkL"
			@playStim: 1, 1000, calAtt, 0
			playedL = 1
			chkL$ = ""
		elsif .a$ = "chkR"
			@playStim: 2, 1000, calAtt, 0
			playedR = 1
			chkR$ = ""
		elsif left$ (.a$, 3) = "aL_"
			chkL$ = mid$ (.a$, 4, length (.a$) - 3)
		elsif left$ (.a$, 3) = "aR_"
			chkR$ = mid$ (.a$, 4, length (.a$) - 3)
		elsif .a$ = "cal"
			@playStim: 0, 1000, calAtt, 0
			refPlayed += 1
		elsif .a$ = "stop"
			@stopSound
		elsif .a$ = "begin"
			if .ready
				screen$ = "hub"
				.done = 1
			endif
		elsif .a$ = "exit"
			@stopSound
			screen$ = "exit"
			.done = 1
		endif
	endwhile
endproc

# ---------------------------------------------------------------- overview / navigation
procedure nextPending
	nextE = 0
	nextK = 0
	for .o to 2
		.e = earOrd [.o]
		for .k to nSteps
			.i = (.e - 1) * nSteps + .k
			if nextE = 0 and stat$ [.i] = "Pending"
				nextE = .e
				nextK = .k
			endif
		endfor
	endfor
endproc

procedure freqLabel: .k
	.f = stepF# [.k]
	if .f >= 1000
		.s$ = fixed$ (.f / 1000, 0) + " kHz"
	else
		.s$ = fixed$ (.f, 0) + " Hz"
	endif
	if .k = nSteps
		.s$ = .s$ + " re"
	endif
endproc

procedure cellText: .i
	.s$ = "·"
	if stat$ [.i] = "Measured"
		.s$ = fixed$ (thr [.i], 0)
	elsif stat$ [.i] = "Ceiling"
		.s$ = "≥" + fixed$ (bound [.i], 0)
	elsif stat$ [.i] = "NotInProtocol"
		.s$ = "n/t"
	elsif stat$ [.i] = "NotDetected"
		.s$ = "<" + fixed$ (attMin, 0)
	elsif stat$ [.i] = "Indeterminate"
		.s$ = "?"
	elsif stat$ [.i] = "Skipped"
		.s$ = "skip"
	endif
	@combinedFlag: .i
	.flag = combinedFlag.s$ <> "OK" and combinedFlag.s$ <> "NA"
endproc

procedure hubScreen
	.done = 0
	while .done = 0
		@nextPending
		.nDone = 0
		.nTot = 0
		for .i to nRows
			.kk = .i - ((.i - 1) div nSteps) * nSteps
			if stepActive [.kk]
				.nTot += 1
				if stat$ [.i] <> "Pending"
					.nDone += 1
				endif
			endif
		endfor
		@header: 2, protocolName$ + "  ·  completed " + string$ (.nDone) + " of " + string$ (.nTot)
		@txt: 3, "left", 85.5, 15, "Black", "##Measurement overview##"
		@txt: 3, "left", 81.5, 12, gText$, "Click a cell to measure it - or to repeat it (the new result replaces the old one). Values: attenuation at threshold in dB."
		.x0 = 15
		.w = 8.2
		for .k to nSteps
			@freqLabel: .k
			@txt: .x0 + (.k - 0.5) * .w, "centre", 76.5, 12, "Black", freqLabel.s$
		endfor
		for .o to 2
			.e = earOrd [.o]
			.y2 = 73 - (.o - 1) * 11
			.y1 = .y2 - 9
			.cnt = 0
			.nAct = 0
			for .k to nSteps
				if stepActive [.k]
					.nAct += 1
					if stat$ [(.e - 1) * nSteps + .k] <> "Pending"
						.cnt += 1
					endif
				endif
			endfor
			@txt: 3, "left", (.y1 + .y2) / 2 + 1.6, 14, earCol$ [.e], "##" + earName$ [.e] + " ear##"
			@txt: 3, "left", (.y1 + .y2) / 2 - 2.2, 11, gText$, string$ (.cnt) + " / " + string$ (.nAct) + " done"
			for .k to nSteps
				.i = (.e - 1) * nSteps + .k
				.cx1 = .x0 + (.k - 1) * .w + 0.3
				.cx2 = .x0 + .k * .w - 0.3
				@cellText: .i
				.st = 0
				if .e = nextE and .k = nextK
					.st = 1
				endif
				@btn: "cell_" + string$ (.i), .cx1, .cx2, .y1, .y2, cellText.s$, "", .st, earCol$ [.e]
				if cellText.flag
					@txt: .cx2 - 0.8, "right", .y2 - 1.6, 11, "Black", "##!##"
				endif
			endfor
		endfor
		@txt: 3, "left", 47.5, 11, gText$, "·  pending    ≥80  heard at the softest level (ceiling)    <20  not heard at the loudest level    ?  indeterminate    n/t  not in this protocol    !  flag"
		.allDone = nextE = 0
		.firstOfSecond = 0
		if not .allDone
			.e1 = earOrd [1]
			.pend1 = 0
			for .k to nSteps
				if stat$ [(.e1 - 1) * nSteps + .k] = "Pending"
					.pend1 += 1
				endif
			endfor
			if nextE = earOrd [2] and .pend1 = 0 and nextK = 1
				.firstOfSecond = 1
			endif
			@freqLabel: nextK
			@btn: "next", 3, 55, 31, 41, "▶  Next:  " + earName$ [nextE] + " ear  ·  " + freqLabel.s$, "n ", 1, earCol$ [nextE]
			if .firstOfSecond
				@txt: 3, "left", 27, 12, "Black", "##" + earName$ [earOrd [1]] + " ear finished.## Take a short pause if you like - continue when ready. Do not touch the volume."
			endif
		else
			@btn: "results", 3, 55, 31, 41, "All measurements done - view results  ▸", "n ", 1, "Black"
		endif
		.mlab$ = if modeSel = 1 then "Mode: Manual  (switch to Adaptive)" else "Mode: Adaptive  (switch to Manual)" fi
		@btn: "mode", 58, 97, 35.5, 41, .mlab$, "m", 0, "Black"
		@btn: "results", 58, 77, 29, 34.5, "Results  ▸", "", 0, "Black"
		@btn: "setup", 78, 97, 29, 34.5, "Re-check channels", "", 0, "Black"
		@btn: "exit", 78, 97, 9, 15, "Exit (save Table)", "x", 0, "Black"
		@txt: 3, "left", 20, 11, gText$, "Manual: you adjust the level yourself.  Adaptive: timed listening intervals (some silent); after each you answer yes / no."
		@txt: 3, "left", 16.5, 11, gText$, "The Table " + replace$ (tabName$, "_", "\_ ", 0) + " in the Objects window is updated after every saved measurement."
		@frame
		@log: "SCREEN hub"
		@waitAction
		.a$ = waitAction.a$
		if .a$ = "next"
			curE = nextE
			curK = nextK
			screen$ = if modeSel = 1 then "manual" else "adaptive" fi
			.done = 1
		elsif left$ (.a$, 5) = "cell_"
			.i = number (mid$ (.a$, 6, length (.a$) - 5))
			curE = (.i - 1) div nSteps + 1
			curK = .i - (curE - 1) * nSteps
			screen$ = if modeSel = 1 then "manual" else "adaptive" fi
			.done = 1
		elsif .a$ = "mode"
			modeSel = 3 - modeSel
		elsif .a$ = "results"
			screen$ = "results"
			.done = 1
		elsif .a$ = "setup"
			screen$ = "setup"
			.done = 1
		elsif .a$ = "exit"
			screen$ = "exit"
			.done = 1
		endif
	endwhile
endproc

procedure itemTitle: .e, .k, .mode$
	@freqLabel: .k
	.s$ = "##" + earName$ [.e] + " ear##   ·   " + fixed$ (stepF# [.k], 0) + " Hz   ·   step " + string$ (.k) + " of " + string$ (nSteps)
	if .k = nSteps
		.s$ = .s$ + " (1 kHz retest)"
	endif
	.s$ = .s$ + "   ·   " + .mode$
	.i = (.e - 1) * nSteps + .k
	if stat$ [.i] <> "Pending"
		@cellText: .i
		.s$ = .s$ + "   ·   replaces " + cellText.s$
	endif
endproc

# ---------------------------------------------------------------- Mode A: manual
procedure manualScreen
	.e = curE
	.k = curK
	.i = (.e - 1) * nSteps + .k
	.f = stepF# [.k]
	.top = attMaxK [.k]
	.att = startAtt
	.plays = 0
	.await = 0
	for .lv from attMin to attMax
		.played [.lv] = 0
		.hrd [.lv] = 0
		.nhd [.lv] = 0
	endfor
	.done = 0
	.msg$ = ""
	while .done = 0
		@manualVerify: .att, .top
		@header: 2, ""
		@itemTitle: .e, .k, "manual"
		@txt: 3, "left", 85.5, 16, earCol$ [.e], itemTitle.s$
		@txt: 3, "left", 80.5, 12, "Black", "Make the tone softer step by step (+5 dB coarse, +1 dB fine). After every play answer ##Heard## (H) or ##Not heard## (N)."
		@txt: 3, "left", 76.8, 12, "Black", "A threshold is verified when it was heard at least twice AND a level 1-5 dB softer was answered ""not heard""."
		# level display
		@txt: 3, "left", 67.5, 30, earCol$ [.e], "##" + fixed$ (.att, 0) + " dB##"
		@txt: 20, "left", 69.5, 12, gText$, "attenuation (dB re digital full scale)   ·   plays: " + string$ (.plays)
		@txt: 20, "left", 65.8, 12, gText$, "at this level:  heard " + string$ (.hrd [.att]) + "×,  not heard " + string$ (.nhd [.att]) + "×"
		# level scale: loud (20 dB) left, softest permitted level right
		.sx1 = 8
		.sx2 = 92
		.sy = 55
		@frame
		demo Colour: gLine$
		demo Line width: 2
		demo Draw line: .sx1, .sy, .sx2, .sy
		demo Line width: 1
		for .lv from attMin to attMax
			.xx = .sx1 + (.lv - attMin) / (attMax - attMin) * (.sx2 - .sx1)
			if .lv mod 10 = 0
				demo Colour: gLine$
				demo Draw line: .xx, .sy - 1.2, .xx, .sy + 1.2
				@txt: .xx, "centre", .sy - 3, 11, gText$, string$ (.lv)
				@frame
			endif
			for .j to .hrd [.lv]
				demo Paint circle (mm): earCol$ [.e], .xx, .sy + 1.6 + .j * 1.5, 1.2
			endfor
			for .j to .nhd [.lv]
				demo Colour: gText$
				demo Draw line: .xx - 0.35, .sy - 1.6 - .j * 1.5 - 0.5, .xx + 0.35, .sy - 1.6 - .j * 1.5 + 0.5
				demo Draw line: .xx - 0.35, .sy - 1.6 - .j * 1.5 + 0.5, .xx + 0.35, .sy - 1.6 - .j * 1.5 - 0.5
			endfor
		endfor
		if .top < attMax
			.xt = .sx1 + (.top - attMin) / (attMax - attMin) * (.sx2 - .sx1)
			demo Paint rectangle: "{0.90, 0.90, 0.90}", .xt + 0.2, .sx2, .sy - 0.5, .sy + 0.5
			@txt: (.xt + .sx2) / 2, "centre", .sy + 3.2, 10, gText$, "not available at " + string$ (.f) + " Hz"
			@frame
		endif
		.xx = .sx1 + (.att - attMin) / (attMax - attMin) * (.sx2 - .sx1)
		demo Colour: earCol$ [.e]
		demo Line width: 3
		demo Draw line: .xx, .sy - 2, .xx, .sy + 2
		demo Line width: 1
		demo Black
		@txt: .sx1, "left", .sy + 6.5, 11, gText$, "◂ louder"
		@txt: .sx2, "right", .sy + 6.5, 11, gText$, "softer ▸"
		@txt: 50, "centre", .sy + 6.5, 11, gText$, "dots above: heard   ·   crosses below: not heard"
		# level and play controls
		@btn: "l5", 8, 22, 39, 46, "−5 dB  (louder)", "", if .att - 5 < attMin then 2 else 0 fi, "Black"
		@btn: "l1", 23, 33, 39, 46, "−1 dB", "-", if .att - 1 < attMin then 2 else 0 fi, "Black"
		@btn: "play", 35, 65, 39, 46, "▶  Play  (space)", " ", 1, earCol$ [.e]
		@btn: "s1", 67, 77, 39, 46, "+1 dB", "+=", if .att + 1 > .top then 2 else 0 fi, "Black"
		@btn: "s5", 78, 92, 39, 46, "+5 dB  (softer)", "", if .att + 5 > .top then 2 else 0 fi, "Black"
		# answer row (active only right after a play at the current level)
		@txt: 33, "right", 33.5, 12, if .await then "Black" else gLine$ fi, "Did you hear it?"
		@btn: "heard", 35, 49, 30.5, 36.5, "Heard  (H)", "hH", if .await then 1 else 2 fi, "Black"
		@btn: "notheard", 51, 65, 30.5, 36.5, "Not heard  (N)", "nN", if .await then 1 else 2 fi, "Black"
		# save row
		if .att >= .top
			.saveLab$ = "Save: heard at the softest level, " + fixed$ (.top, 0) + " dB (ceiling)"
		elsif manualVerify.ok
			.saveLab$ = "Save threshold = " + fixed$ (.att, 0) + " dB   ✓ verified"
		else
			.saveLab$ = "Save " + fixed$ (.att, 0) + " dB as provisional (unverified)"
		endif
		@btn: "save", 8, 46, 19, 27, .saveLab$, "", if .hrd [.att] > 0 then 1 else 2 fi, earCol$ [.e]
		@btn: "nd", 48, 92, 19, 27, "Not heard even at the loudest level (" + fixed$ (attMin, 0) + " dB)", "", if .att = attMin and .nhd [attMin] > 0 then 0 else 2 fi, "Black"
		@txt: 8, "left", 16.2, 11, gText$, manualVerify.why$
		@btn: "skip", 8, 24, 7, 13.5, "Skip frequency", "", 0, "Black"
		@btn: "back", 26, 50, 7, 13.5, "Back to overview (discard)", "", 0, "Black"
		@btn: "stop", 52, 70, 7, 13.5, "Stop sound", "", 0, "Black"
		@btn: "exit", 74, 92, 7, 13.5, "Exit", "", 0, "Black"
		if .msg$ <> ""
			@txt: 92, "right", 16.2, 11, "Black", "##" + .msg$ + "##"
		endif
		@frame
		@waitAction
		.a$ = waitAction.a$
		.msg$ = ""
		if .a$ = "play"
			@playStim: earCh [.e], .f, .att, 0
			if playStim.ok
				.plays += 1
				.played [.att] = 1
				.await = 1
			else
				.await = 0
				.msg$ = "Stimulus check failed - nothing was played or counted."
			endif
		elsif .a$ = "heard" or .a$ = "notheard"
			if .await
				if .a$ = "heard"
					.hrd [.att] += 1
				else
					.nhd [.att] += 1
				endif
				.await = 0
				@log: "MANUAL-ANSWER att=" + string$ (.att) + " " + .a$
			endif
		elsif .a$ = "l5" or .a$ = "l1" or .a$ = "s1" or .a$ = "s5"
			.step = if .a$ = "l5" then -5 else if .a$ = "l1" then -1 else if .a$ = "s1" then 1 else 5 fi fi fi
			.new = min (.top, max (attMin, .att + .step))
			if .new <> .att
				.att = .new
				.await = 0
			endif
		elsif .a$ = "save"
			if .hrd [.att] > 0
				@manualVerify: .att, .top
				.flag$ = manualVerify.flag$
				if .att >= .top
					@storeResult: .i, "Ceiling", undefined, .top, "Manual", .plays, undefined, undefined, undefined, .flag$
				else
					@storeResult: .i, "Measured", .att, undefined, "Manual", .plays, undefined, undefined, undefined, .flag$
				endif
				screen$ = "hub"
				.done = 1
			else
				.msg$ = "Play this level and answer ""heard"" before saving it."
			endif
		elsif .a$ = "nd"
			if .att = attMin and .nhd [attMin] > 0
				.flag$ = if .nhd [attMin] >= 2 then "OK" else "ManualUnverified" fi
				if .hrd [attMin] > 0
					.flag$ = .flag$ + ";Inconsistent(heard at " + string$ (attMin) + ")"
				endif
				@storeResult: .i, "NotDetected", undefined, attMin, "Manual", .plays, undefined, undefined, undefined, .flag$
				screen$ = "hub"
				.done = 1
			endif
		elsif .a$ = "skip"
			@stopSound
			@storeResult: .i, "Skipped", undefined, undefined, "Manual", .plays, undefined, undefined, undefined, "OK"
			screen$ = "hub"
			.done = 1
		elsif .a$ = "back"
			@stopSound
			screen$ = "hub"
			.done = 1
		elsif .a$ = "stop"
			@stopSound
		elsif .a$ = "exit"
			@stopSound
			screen$ = "exit"
			.done = 1
		endif
	endwhile
endproc

# Verification of a manual threshold at level .lv (uses manualScreen's response tallies)
#   verified: heard >= 2 at .lv AND not heard >= 1 at a level 1-5 dB softer
#   (at the softest permitted level: heard >= 2 at .lv = verified ceiling)
#   inconsistent: heard at any softer level, or not heard >= 5 dB louder
procedure manualVerify: .lv, .top
	.h = manualScreen.hrd [.lv]
	.softNo = 0
	for .j from .lv + 1 to min (.lv + 5, .top)
		.softNo += manualScreen.nhd [.j]
	endfor
	if .lv >= .top
		.ok = .h >= 2
	else
		.ok = .h >= 2 and .softNo >= 1
	endif
	.flag$ = if .ok then "OK" else "ManualUnverified" fi
	.incH = 0
	for .j from .lv + 1 to attMax
		if manualScreen.hrd [.j] > 0 and .incH = 0
			.incH = .j
		endif
	endfor
	.incN = 0
	for .j from attMin to .lv - 5
		if manualScreen.nhd [.j] > 0 and .incN = 0
			.incN = .j
		endif
	endfor
	if .incH > 0
		.flag$ = .flag$ + ";Inconsistent(heard at " + string$ (.incH) + ")"
	endif
	if .incN > 0
		.flag$ = .flag$ + ";Inconsistent(missed at " + string$ (.incN) + ")"
	endif
	if .flag$ <> "OK" and left$ (.flag$, 3) = "OK;"
		.flag$ = mid$ (.flag$, 4, length (.flag$) - 3)
	endif
	if .lv >= .top
		.why$ = "Ceiling: heard " + string$ (.h) + "× at the softest permitted level (" + string$ (.top) + " dB); 2 needed to verify."
	else
		.why$ = "Verification at " + string$ (.lv) + " dB:  heard " + string$ (.h) + "/2" + "   ·   ""not heard"" 1-5 dB softer: " + (if .softNo >= 1 then "yes" else "not yet" fi) + (if .ok then "   ->  verified" else "" fi)
	endif
endproc

# ---------------------------------------------------------------- Mode B: adaptive
procedure adaptiveScreen
	.e = curE
	.k = curK
	.done = 0
	while .done = 0
		@header: 2, ""
		@itemTitle: .e, .k, "adaptive"
		@txt: 3, "left", 85.5, 16, earCol$ [.e], itemTitle.s$
		.ln$ [1] = "Each trial: press ##SPACE## to start a ##listening interval##. A tone may come at any moment within it - or not at all"
		.ln$ [2] = "(some trials are deliberately silent). After the interval, answer the question: ##Y## = I heard a tone,  ##N## = I did not."
		.ln$ [3] = "Answer only when the question appears, and answer honestly: guessing ""yes"" on silent trials is recorded."
		.ln$ [4] = "The level goes 10 dB softer after each ""yes"" and 5 dB louder after each ""no"". The threshold is the softest level heard"
		.ln$ [5] = "on at least 2 of the ascending presentations (and at least half of them). One frequency takes about 1-2 minutes."
		.y = 78
		for .j to 5
			@txt: 3, "left", .y, 12, "Black", .ln$ [.j]
			.y -= 4
		endfor
		@btn: "start", 25, 75, 40, 52, "▶  Start  (space)", " ", 1, earCol$ [.e]
		@btn: "back", 25, 49, 25, 33, "Back to overview", "", 0, "Black"
		@btn: "exit", 51, 75, 25, 33, "Exit", "", 0, "Black"
		@frame
		@log: "SCREEN adaptive-intro"
		@waitAction
		.a$ = waitAction.a$
		if .a$ = "start"
			@adaptiveRun: .e, .k
			if adaptiveRun.ctl$ = "exit"
				screen$ = "exit"
			else
				screen$ = "hub"
			endif
			.done = 1
		elsif .a$ = "back"
			screen$ = "hub"
			.done = 1
		elsif .a$ = "exit"
			screen$ = "exit"
			.done = 1
		endif
	endwhile
endproc

# one screen of an adaptive trial: phase$ = "start" or "ask"
# ("start"/"ask" are shown by demoWaitForInput; "listen" by one demoShow, see trial)
procedure drawTrial: .e, .k, .n, .phase$, .msg$
	@header: 2, ""
	@itemTitle: .e, .k, "adaptive"
	@txt: 3, "left", 85.5, 16, earCol$ [.e], itemTitle.s$
	@txt: 50, "centre", 78, 13, gText$, "Trial " + string$ (.n)
	@frame
	if .phase$ = "start"
		demo Paint rectangle: gPanel$, 15, 85, 34, 72
		demo Colour: gLine$
		demo Draw rectangle: 15, 85, 34, 72
		demo Black
		@txt: 50, "centre", 63, 18, "Black", "Press ##SPACE## to start the listening interval"
		@txt: 50, "centre", 55, 13, "Black", "Then keep still and listen: a tone may come within the next two seconds - or not."
		@txt: 50, "centre", 50.5, 13, "Black", "The question appears when the interval is over."
		@btn: "go", 35, 65, 37, 46, "▶  Start interval  (space)", " ", 1, earCol$ [.e]
	elsif .phase$ = "listen"
		demo Paint rectangle: gPanel$, 15, 85, 34, 72
		demo Colour: "Black"
		demo Line width: 3
		demo Draw rectangle: 15, 85, 34, 72
		demo Line width: 1
		@txt: 50, "centre", 55, 30, "Black", "##LISTEN##"
		@txt: 50, "centre", 44, 13, gText$, "listening interval - the question follows"
	else
		@txt: 50, "centre", 66, 18, "Black", "Did you hear a tone in that interval?"
		@btn: "yes", 22, 48, 42, 58, "Yes, I heard it  (Y)", "yY", 1, "Black"
		@btn: "no", 52, 78, 42, 58, "No  (N)", "nN", 1, "Black"
		if .msg$ <> ""
			@txt: 50, "centre", 37, 12, "Black", "##" + .msg$ + "##"
		endif
	endif
	.st = if .phase$ = "listen" then 2 else 0 fi
	@btn: "pause", 10, 35, 9, 16, "Pause - back to overview", "", .st, "Black"
	@btn: "exit", 65, 90, 9, 16, "Stop and exit", "", .st, "Black"
	@frame
endproc

# One single-interval yes/no trial. The listener starts the interval (SPACE); the
# stimulus (or a silent catch) follows after a random 0.5-1.5 s; the answer is collected
# with demoWaitForInput. demoPeekInput is never used; demoShow only once, right after input.
procedure trial: .isCatch, .att, .e, .k, .n
	.resp = 0
	.unsol = 0
	.ctl$ = ""
	.lead = randomUniform (leadMin, leadMax)
	if not simOn
		.started = 0
		while .started = 0
			@drawTrial: .e, .k, .n, "start", ""
			@log: "READY n=" + string$ (.n)
			@waitAction
			if waitAction.a$ = "go"
				.started = 1
			elsif waitAction.a$ = "pause" or waitAction.a$ = "exit"
				.ctl$ = waitAction.a$
				.started = 1
			endif
		endwhile
	endif
	if .ctl$ = ""
		if not fastSim
			# One demoShow, issued immediately after demoWaitForInput returned (never after a
			# sleep), so no queued window-close event can be processed inside it.
			@drawTrial: .e, .k, .n, "listen", ""
			demoShow ()
			@log: "LISTEN n=" + string$ (.n)
			sleep (.lead)
		endif
		@playStim: earCh [.e], stepF# [.k], .att, .isCatch
		if not playStim.ok
			# nothing was played: no answer may be collected or counted
			.ctl$ = "stimfail"
		elsif not fastSim
			sleep (stimDur + tailDur)
		endif
	endif
	if .ctl$ <> ""
		# paused or stopped before the interval: no trial
	elsif simOn
		.key$ = left$ (earName$ [.e], 1) + string$ (stepF# [.k]) + "="
		.tt = extractNumber (simSpec$, .key$)
		if .isCatch or .tt = undefined
			.p = simFa
		elsif simSpread <= 0
			.p = if .att <= .tt then 1 else simFa fi
		else
			.p = simFa + (1 - simFa) / (1 + exp ((.att - .tt) / simSpread))
		endif
		.resp = randomUniform (0, 1) < .p
		.unsol = randomUniform (0, 1) < simUnsol
	else
		.msg$ = ""
		.answered = 0
		while .answered = 0
			@drawTrial: .e, .k, .n, "ask", .msg$
			@log: "ASK n=" + string$ (.n)
			.tAsk = clock ()
			@waitAction
			.dt = clock () - .tAsk
			.a$ = waitAction.a$
			if (.a$ = "yes" or .a$ = "no") and .dt < earlyLimit
				# an input already queued when the question appeared, i.e. pressed during
				# the interval: not accepted; counted, and the question is repeated
				.unsol += 1
				.msg$ = "Please answer only after the question has appeared."
				@log: "EARLY " + .a$ + " dt=" + fixed$ (.dt, 3)
			elsif .a$ = "yes"
				.resp = 1
				.answered = 1
			elsif .a$ = "no"
				.resp = 0
				.answered = 1
			elsif .a$ = "pause" or .a$ = "exit"
				.ctl$ = .a$
				.answered = 1
			endif
		endwhile
	endif
	@log: "TRIAL e=" + string$ (.e) + " k=" + string$ (.k) + " att=" + string$ (.att) + " catch=" + string$ (.isCatch) + " lead=" + fixed$ (.lead, 3) + " resp=" + string$ (.resp) + " early=" + string$ (.unsol) + " ctl=" + .ctl$
endproc

procedure adaptiveRun: .e, .k
	.i = (.e - 1) * nSteps + .k
	.top = attMaxK [.k]
	.att = startAtt
	.phase = 1
	.nTone = 0
	.nCatch = 0
	.fp = 0
	.unsol = 0
	.prevMiss = 0
	.miss20 = 0
	.hit80 = 0
	.ascN# = zero# (13)
	.ascH# = zero# (13)
	.maxHeard = -1
	.minMiss = 999
	.status$ = ""
	.thr = undefined
	.bound = undefined
	.limit$ = ""
	.ctl$ = ""
	.untilCatch = randomInteger (1, 3)
	.tBegin = clock ()
	while .status$ = ""
		.isCatch = 0
		if .untilCatch <= 0
			.isCatch = 1
			.untilCatch = randomInteger (catchMin, catchMax)
		else
			.untilCatch -= 1
		endif
		@trial: .isCatch, .att, .e, .k, .nTone + .nCatch + 1
		.unsol += trial.unsol
		if trial.ctl$ <> ""
			.ctl$ = trial.ctl$
			.status$ = "aborted"
			@stopSound
		elsif .isCatch
			.nCatch += 1
			if trial.resp
				.fp += 1
			endif
		else
			.nTone += 1
			.heard = trial.resp
			if .phase = 1
				if .heard
					.phase = 2
					.maxHeard = max (.maxHeard, .att)
					.att = min (.att + stepSofter, .top)
					.prevMiss = 0
				elsif .att <= attMin
					.miss20 += 1
					if .miss20 >= 2
						.status$ = "NotDetected"
						.bound = attMin
					endif
				else
					.att = max (.att - stepSofter, attMin)
				endif
			else
				.idx = (.att - attMin) / 5 + 1
				if .prevMiss
					.ascN# [.idx] += 1
					if .heard
						.ascH# [.idx] += 1
					endif
				endif
				if .heard
					.maxHeard = max (.maxHeard, .att)
					if .prevMiss and .ascH# [.idx] >= 2 and 2 * .ascH# [.idx] >= .ascN# [.idx]
						.status$ = "Measured"
						.thr = .att
					elsif .att >= .top
						.hit80 += 1
						if .hit80 >= 3
							.status$ = "Ceiling"
							.bound = .top
						endif
					else
						.att = min (.att + stepSofter, .top)
					endif
					.prevMiss = 0
				else
					.minMiss = min (.minMiss, .att)
					if .att <= attMin
						.miss20 += 1
						if .miss20 >= 3
							.status$ = "Indeterminate"
							.limit$ = "MissedAtLoudestAfterHits"
						endif
					endif
					.att = max (.att - stepLouder, attMin)
					.prevMiss = 1
				endif
			endif
			if .status$ = "" and .nTone >= maxTone
				.status$ = "Indeterminate"
				.limit$ = "TrialLimit"
			elsif .status$ = "" and clock () - .tBegin > maxTime
				.status$ = "Indeterminate"
				.limit$ = "TimeLimit"
			endif
		endif
	endwhile
	# a false positive is weak evidence on few catch trials: add silent catch trials
	# until at least 4 have been run before judging the false-positive rate
	while .status$ <> "aborted" and .fp >= 1 and .nCatch < 4
		@trial: 1, .att, .e, .k, .nTone + .nCatch + 1
		.unsol += trial.unsol
		if trial.ctl$ <> ""
			.ctl$ = trial.ctl$
			.status$ = "aborted"
			@stopSound
		else
			.nCatch += 1
			if trial.resp
				.fp += 1
			endif
		endif
	endwhile
	if .status$ <> "aborted"
		.flag$ = ""
		if .fp >= 2 or (.nCatch > 0 and .fp / .nCatch > 0.25)
			.flag$ = .flag$ + ";FalsePositives"
		endif
		if .unsol >= 3
			.flag$ = .flag$ + ";UnsolicitedResponses"
		endif
		if .status$ = "Measured"
			if .maxHeard >= .thr + 15
				.flag$ = .flag$ + ";Inconsistent(heard at " + string$ (.maxHeard) + ")"
			endif
			if .minMiss <= .thr - 15
				.flag$ = .flag$ + ";Inconsistent(missed at " + string$ (.minMiss) + ")"
			endif
		endif
		if .limit$ <> ""
			.flag$ = .flag$ + ";" + .limit$
		endif
		# "yes" to at least half of >= 4 silent trials: the answers carry no threshold
		# information, so no value (and no bound) is reported
		if .fp >= 2 and .nCatch >= 4 and .fp / .nCatch >= 0.5 and .status$ <> "Indeterminate"
			.status$ = "Indeterminate"
			.thr = undefined
			.bound = undefined
			.flag$ = .flag$ + ";ResponseBias"
		endif
		if .nCatch = 0
			.flag$ = .flag$ + ";NoCatchTrials"
		endif
		if .flag$ = ""
			.flag$ = "OK"
		else
			.flag$ = mid$ (.flag$, 2, length (.flag$) - 1)
		endif
		@storeResult: .i, .status$, .thr, .bound, "Adaptive", .nTone, .nCatch, .fp, .unsol, .flag$
	else
		@log: "ABORT row=" + string$ (.i) + " ctl=" + .ctl$
		if .ctl$ = "stimfail"
			stimError$ = "Stimulus check failed - the adaptive run was stopped; no result was stored."
		endif
	endif
endproc

# ---------------------------------------------------------------- results
procedure gx: .f
	.x = gX1 + (log10 (.f) - log10 (100)) / 2 * (gX2 - gX1)
endproc

procedure gy: .v
	.y = gY1 + (.v - gLo) / (gHi - gLo) * (gY2 - gY1)
endproc

procedure plotValue: .i
	# value to plot (absolute or normalised) and kind: 0 none, 1 point, 2 ceiling (up), 3 below range (down)
	.kind = 0
	.v = undefined
	.e = (.i - 1) div nSteps + 1
	if stat$ [.i] = "Measured"
		.kind = 1
		.v = thr [.i]
	elsif stat$ [.i] = "Ceiling"
		.kind = 2
		.v = bound [.i]
	elsif stat$ [.i] = "NotDetected"
		.kind = 3
		.v = attMin
	endif
	if .kind > 0 and resView = 2
		if refVal [.e] = undefined
			.kind = 0
		else
			.v = .v - refVal [.e]
		endif
	endif
endproc

procedure symbol: .e, .x, .y, .small, .flag
	# circle radius in mm; the cross is drawn in frame units of similar visual size
	.r = if .small then 2.0 else 2.6 fi
	demo Colour: earCol$ [.e]
	demo Line width: 2
	if .e = 1
		if .small
			demo Draw circle (mm): .x, .y, .r
		else
			demo Paint circle (mm): earCol$ [.e], .x, .y, .r
		endif
	else
		.dx = if .small then 0.40 else 0.55 fi
		.dy = if .small then 0.70 else 1.00 fi
		demo Draw line: .x - .dx, .y - .dy, .x + .dx, .y + .dy
		demo Draw line: .x - .dx, .y + .dy, .x + .dx, .y - .dy
	endif
	demo Line width: 1
	demo Black
	if .flag
		@txt: .x + 1.0, "left", .y + 1.8, 11, "Black", "##!##"
		@frame
	endif
endproc

procedure arrow: .e, .x, .y, .up
	demo Colour: earCol$ [.e]
	demo Line width: 2
	.s = if .up then 1 else -1 fi
	demo Draw line: .x, .y, .x, .y + .s * 3.2
	demo Draw line: .x, .y + .s * 3.2, .x - 0.5, .y + .s * 2.1
	demo Draw line: .x, .y + .s * 3.2, .x + 0.5, .y + .s * 2.1
	demo Line width: 1
	demo Black
endproc

procedure summary
	for .e to 2
		.best [.e] = -1
		.bestF [.e] = 0
		.nMeas [.e] = 0
		.nCeil [.e] = 0
		.nND [.e] = 0
		.nInd [.e] = 0
		.nPend [.e] = 0
		.nFlag [.e] = 0
		.nAct [.e] = 0
		.fpTot [.e] = 0
		.catTot [.e] = 0
		for .k to nSteps
			.i = (.e - 1) * nSteps + .k
			.nAct [.e] += stepActive [.k]
			if stat$ [.i] = "Measured"
				.nMeas [.e] += 1
				if .k < nSteps and thr [.i] > .best [.e]
					.best [.e] = thr [.i]
					.bestF [.e] = stepF# [.k]
				endif
			elsif stat$ [.i] = "Ceiling"
				.nCeil [.e] += 1
			elsif stat$ [.i] = "NotDetected"
				.nND [.e] += 1
			elsif stat$ [.i] = "Indeterminate"
				.nInd [.e] += 1
			elsif stat$ [.i] = "Pending"
				.nPend [.e] += 1
			endif
			@combinedFlag: .i
			if combinedFlag.s$ <> "OK" and combinedFlag.s$ <> "NA"
				.nFlag [.e] += 1
			endif
			if fp [.i] <> undefined
				.fpTot [.e] += fp [.i]
				.catTot [.e] += catches [.i]
			endif
		endfor
	endfor
	.l1$ = protocolName$ + ": Right " + string$ (.nAct [1] - .nPend [1]) + "/" + string$ (.nAct [1]) + ", Left " + string$ (.nAct [2] - .nPend [2]) + "/" + string$ (.nAct [2]) + "  ·  measured " + string$ (.nMeas [1] + .nMeas [2]) + ", ceiling (heard at softest level) " + string$ (.nCeil [1] + .nCeil [2]) + ", not heard at loudest (<" + string$ (attMin) + ") " + string$ (.nND [1] + .nND [2]) + ", indeterminate " + string$ (.nInd [1] + .nInd [2]) + ", flagged " + string$ (.nFlag [1] + .nFlag [2]) + "."
	.l2$ = "Greatest measured sensitivity (highest attenuation at threshold):"
	for .e to 2
		if .best [.e] >= 0
			.l2$ = .l2$ + "  " + earName$ [.e] + " " + string$ (.bestF [.e]) + " Hz (" + string$ (.best [.e]) + " dB)"
		else
			.l2$ = .l2$ + "  " + earName$ [.e] + " -"
		endif
		if .nCeil [.e] > 0
			.l2$ = .l2$ + " [" + string$ (.nCeil [.e]) + " ceiling: true value beyond the softest level]"
		endif
	endfor
	.dMax = -1
	.dF = 0
	.dSign = 0
	for .k to nSteps - 1
		.iR = .k
		.iL = nSteps + .k
		if stat$ [.iR] = "Measured" and stat$ [.iL] = "Measured"
			.d = thr [.iR] - thr [.iL]
			if abs (.d) > .dMax
				.dMax = abs (.d)
				.dF = stepF# [.k]
				.dSign = .d
			endif
		endif
	endfor
	if .dMax >= 0
		.who$ = if .dSign > 0 then "right ear detected the softer signal" else if .dSign < 0 then "left ear detected the softer signal" else "equal" fi fi
		.l3$ = "Largest measured left-right difference: " + string$ (.dMax) + " dB at " + string$ (.dF) + " Hz (" + .who$ + "). Judge it against the 1 kHz retest spread below."
	else
		.l3$ = "Left-right difference: needs at least one frequency measured in both ears."
	endif
	if protocolSel = 1 and stat$ [nSteps] = "NotInProtocol" and stat$ [2 * nSteps] = "NotInProtocol"
		.l3$ = replace$ (.l3$, " Judge it against the 1 kHz retest spread below.", " (Quick test: no retest - interpret small differences with caution.)", 1)
	endif
	.l4$ = "Consistency - 1 kHz retest:"
	for .e to 2
		if retestD [.e] <> undefined
			.l4$ = .l4$ + "  " + earName$ [.e] + " " + string$ (thr [(.e - 1) * nSteps + 1]) + " → " + string$ (thr [.e * nSteps]) + " dB (" + (if retestD [.e] > 0 then "+" else "" fi) + string$ (retestD [.e]) + ")"
		else
			.l4$ = .l4$ + "  " + earName$ [.e] + (if stat$ [.e * nSteps] = "NotInProtocol" then " not in protocol" else " n/a" fi)
		endif
	endfor
	if .catTot [1] + .catTot [2] > 0
		.l4$ = .l4$ + "  ·  catch trials: " + string$ (.fpTot [1] + .fpTot [2]) + " false responses in " + string$ (.catTot [1] + .catTot [2])
	endif
	.l5$ = "Caution: headphone frequency response, fit, background noise and the volume setting shape this profile as much as hearing does. Values are relative to an uncalibrated digital reference (not dB HL); no medical meaning."
endproc

procedure resultsScreen
	.done = 0
	.msg$ = ""
	while .done = 0
		@renorm
		@header: 3, ""
		gX1 = 9
		gX2 = 66
		gY1 = 28
		gY2 = 82
		if resView = 1
			gLo = 12
			gHi = 88
			.title$ = "##Relative detection threshold## - absolute attenuation at threshold"
			.ylab$ = "attenuation at threshold (dB re digital full scale)"
		else
			.mx = 10
			for .i to nRows
				@plotValue: .i
				if plotValue.kind > 0
					.mx = max (.mx, abs (plotValue.v))
				endif
			endfor
			.mx = 10 * ceiling (( .mx + 4) / 10)
			gLo = -.mx
			gHi = .mx
			.title$ = "##Frequency-dependent sensitivity## - normalised to each ear's 1 kHz threshold"
			.ylab$ = "attenuation(f) − attenuation(1 kHz)   (dB)"
		endif
		@txt: gX1, "left", 86.3, 13, "Black", .title$
		# grid and axes (neutral grey)
		@frame
		demo Paint rectangle: "white", gX1, gX2, gY1, gY2
		.tickF# = {125, 250, 500, 1000, 2000, 3000, 4000, 6000, 8000}
		for .t to 9
			@gx: .tickF# [.t]
			demo Colour: "{0.88, 0.88, 0.88}"
			demo Draw line: gx.x, gY1, gx.x, gY2
			.lab$ = if .tickF# [.t] >= 1000 then fixed$ (.tickF# [.t] / 1000, 0) + "k" else fixed$ (.tickF# [.t], 0) fi
			@txt: gx.x, "centre", gY1 - 2, 11, gText$, .lab$
			@frame
		endfor
		.v = 10 * ceiling (gLo / 10)
		while .v <= gHi
			@gy: .v
			demo Colour: "{0.88, 0.88, 0.88}"
			demo Draw line: gX1, gy.y, gX2, gy.y
			@txt: gX1 - 0.8, "right", gy.y, 11, gText$, string$ (.v)
			@frame
			.v += 10
		endwhile
		demo Colour: gLine$
		demo Dashed line
		if resView = 1
			@gy: attMin
			demo Draw line: gX1, gy.y, gX2, gy.y
			# softest permitted level per frequency (70 / 75 / 80 dB, see header)
			.lf# = {100, 125, 250, 500, 10000}
			.lv# = {attMaxK [9], attMaxK [9], attMaxK [8], attMaxK [7], attMax}
			for .j to 4
				@gx: .lf# [.j]
				.x1 = gx.x
				@gy: .lv# [.j]
				.y1 = gy.y
				@gx: .lf# [.j + 1]
				@gy: .lv# [.j + 1]
				demo Draw line: .x1, .y1, gx.x, gy.y
			endfor
		else
			@gy: 0
			demo Solid line
			demo Line width: 2
			demo Draw line: gX1, gy.y, gX2, gy.y
			demo Line width: 1
		endif
		demo Solid line
		demo Colour: gLine$
		demo Draw rectangle: gX1, gX2, gY1, gY2
		demo Black
		if resView = 1
			@gy: attMax
			@txt: gX2 - 0.5, "right", gy.y + 1.6, 10, gText$, "softest available level (ceiling)"
			@gy: attMin
			@txt: gX2 - 0.5, "right", gy.y - 1.6, 10, gText$, "loudest available level"
		else
			@gy: 0
			@txt: gX2 - 0.5, "right", gy.y + 1.6, 10, gText$, "1 kHz reference"
		endif
		@txt: (gX1 + gX2) / 2, "centre", gY1 - 5.2, 11, gText$, "frequency (Hz, log scale)"
		@font: 11
		demo Colour: gText$
		demo Text special: 2.6, "centre", (gY1 + gY2) / 2, "half", "Helvetica", 11, "90", .ylab$
		demo Black
		@frame
		# data: lines (initial measurements only), then symbols
		nPts = 0
		for .e to 2
			.xo = if .e = 1 then 0.985 else 1.015 fi
			.havePrev = 0
			for .t to 9
				.f = .tickF# [.t]
				.k = 0
				for .kk to nSteps - 1
					if stepF# [.kk] = .f
						.k = .kk
					endif
				endfor
				.i = (.e - 1) * nSteps + .k
				@plotValue: .i
				# a frequency of the protocol (or one measured anyway) without a valid value
				# breaks the line: no curve is drawn through missing or bounded data
				if plotValue.kind <> 1 and (stepActive [.k] or stat$ [.i] <> "NotInProtocol")
					.havePrev = 0
				endif
				if plotValue.kind = 1
					@gx: .f * .xo
					@gy: plotValue.v
					if .havePrev
						demo Colour: earCol$ [.e]
						demo Line width: 2
						demo Draw line: .px, .py, gx.x, gy.y
						demo Line width: 1
					endif
					.px = gx.x
					.py = gy.y
					.havePrev = 1
				endif
			endfor
			demo Black
			for .k to nSteps
				.i = (.e - 1) * nSteps + .k
				@plotValue: .i
				if plotValue.kind > 0
					.xf = stepF# [.k] * .xo
					if .k = nSteps
						.xf = stepF# [.k] * (if .e = 1 then 0.94 else 1.06 fi)
					endif
					@gx: .xf
					@gy: plotValue.v
					.x = gx.x
					.y = gy.y
					@combinedFlag: .i
					.flag = combinedFlag.s$ <> "OK" and combinedFlag.s$ <> "NA"
					if .k = nSteps
						# retest: dotted connector to the initial 1 kHz point
						@plotValue: (.e - 1) * nSteps + 1
						if plotValue.kind = 1
							@gx: 1000 * .xo
							@gy: plotValue.v
							demo Colour: earCol$ [.e]
							demo Dotted line
							demo Draw line: .x, .y, gx.x, gy.y
							demo Solid line
							demo Black
						endif
					endif
					@symbol: .e, .x, .y, .k = nSteps, .flag
					@plotValue: .i
					if plotValue.kind = 2
						@arrow: .e, .x, .y + 1.5, 1
					elsif plotValue.kind = 3
						@arrow: .e, .x, .y - 1.5, 0
					endif
					nPts += 1
					ptX [nPts] = .x
					ptY [nPts] = .y
					ptI [nPts] = .i
				endif
			endfor
		endfor
		@frame
		# selected-point marker
		if selRow > 0
			for .p to nPts
				if ptI [.p] = selRow
					demo Colour: "Black"
					demo Draw circle (mm): ptX [.p], ptY [.p], 4.2
				endif
			endfor
		endif
		# right panel: legend + controls
		.lx = 70
		@txt: .lx, "left", 86.3, 13, "Black", "##Legend##"
		@frame
		demo Paint circle (mm): earCol$ [1], .lx + 1, 82.3, 2.6
		@txt: .lx + 3, "left", 82.3, 11, earCol$ [1], "Right ear (filled circle)"
		@symbol: 2, .lx + 1, 79, 0, 0
		@txt: .lx + 3, "left", 79, 11, earCol$ [2], "Left ear (cross)"
		@txt: .lx, "left", 75.7, 11, gText$, "small symbol + dotted line: 1 kHz retest"
		@txt: .lx, "left", 72.9, 11, gText$, "↑ ceiling: heard at the softest permitted level"
		@txt: .lx, "left", 70.1, 11, gText$, "↓ not heard at the loudest level (20 dB)"
		@txt: .lx, "left", 67.3, 11, gText$, "!  reliability flag    ·  click a point for details"
		if resView = 1
			@txt: .lx, "left", 63.6, 11, "Black", "Higher = detected at a softer digital signal"
			@txt: .lx, "left", 60.8, 11, "Black", "= more sensitive in this setup."
		else
			@txt: .lx, "left", 63.6, 11, "Black", "Positive = detected at a softer signal than"
			@txt: .lx, "left", 60.8, 11, "Black", "at 1 kHz in the same ear (ref: initial 1 kHz)."
		endif
		@btn: "abs", .lx, .lx + 13.5, 51, 57, "Absolute", "a", if resView = 1 then 3 else 0 fi, "Black"
		@btn: "norm", .lx + 14.5, 97, 51, 57, "Normalised", "n", if resView = 2 then 3 else 0 fi, "Black"
		@btn: "csv", .lx, 97, 44, 50, "Export CSV...", "", 0, "Black"
		@btn: "back", .lx, .lx + 13.5, 37, 43, "◂ Measure", "", 0, "Black"
		@btn: "exit", .lx + 14.5, 97, 37, 43, "Finish & exit", "", 0, "Black"
		# details of the selected point / messages
		if selRow > 0
			.e = (selRow - 1) div nSteps + 1
			.k = selRow - (.e - 1) * nSteps
			@cellText: selRow
			@combinedFlag: selRow
			.d1$ = earName$ [.e] + " · " + string$ (stepF# [.k]) + " Hz" + (if .k = nSteps then " (retest)" else "" fi) + " · " + cellText.s$ + " dB · " + stat$ [selRow]
			.d2$ = mode$ [selRow] + " · trials " + string$ (trials [selRow])
			if catches [selRow] <> undefined
				.d2$ = .d2$ + " · catch " + string$ (catches [selRow]) + " · FP " + string$ (fp [selRow]) + " · unsolicited " + string$ (unsol [selRow])
			endif
			.rv$ = if rel [selRow] = undefined then "n/a" else (if rel [selRow] > 0 then "+" else "" fi) + string$ (rel [selRow]) + " dB" fi
			.d3$ = "re 1 kHz " + .rv$ + " · flag " + combinedFlag.s$
			@txt: .lx, "left", 33.5, 11, "Black", .d1$
			@txt: .lx, "left", 30.9, 11, "Black", .d2$
			@clean: .d3$
			@txt: .lx, "left", 28.3, 11, "Black", clean.s$
		endif
		if .msg$ <> ""
			@clean: .msg$
			@txt: .lx, "left", 25.2, 11, "Black", "##" + clean.s$ + "##"
		endif
		# summary panel
		@summary
		@frame
		demo Paint rectangle: gPanel$, 2, 98, 5.5, 20.5
		@txt: 3, "left", 18.3, 11, "Black", "##Summary##   " + summary.l1$
		@txt: 3, "left", 15.4, 11, "Black", summary.l2$
		@txt: 3, "left", 12.5, 11, "Black", summary.l3$
		@txt: 3, "left", 9.6, 11, "Black", summary.l4$
		@txt: 3, "left", 6.9, 10, gText$, summary.l5$
		@frame
		# clickable points (registered after the buttons)
		for .p to nPts
			nBtn += 1
			btnId$ [nBtn] = "pt_" + string$ (ptI [.p])
			bx1 [nBtn] = ptX [.p] - 1.0
			bx2 [nBtn] = ptX [.p] + 1.0
			by1 [nBtn] = ptY [.p] - 1.8
			by2 [nBtn] = ptY [.p] + 1.8
			bKey$ [nBtn] = ""
		endfor
		@waitAction
		.a$ = waitAction.a$
		.msg$ = ""
		if .a$ = "abs"
			resView = 1
		elsif .a$ = "norm"
			resView = 2
		elsif .a$ = "csv"
			@exportCsv
			.msg$ = exportCsv.msg$
		elsif left$ (.a$, 3) = "pt_"
			selRow = number (mid$ (.a$, 4, length (.a$) - 3))
		elsif .a$ = "back"
			screen$ = "hub"
			.done = 1
		elsif .a$ = "exit"
			screen$ = "exit"
			.done = 1
		endif
	endwhile
endproc

# ---------------------------------------------------------------- CSV export
procedure exportCsv
	.msg$ = ""
	if testMode and environment$ ("HP_TEST_CSV") <> ""
		.path$ = environment$ ("HP_TEST_CSV")
	else
		.path$ = chooseWriteFile$: "Save hearing profile as CSV", tabName$ + ".csv"
	endif
	if .path$ = ""
		.msg$ = "Export cancelled."
	else
		.go = 1
		if fileReadable (.path$)
			if testMode
				.go = environment$ ("HP_TEST_OVERWRITE") = "yes"
			else
				beginPause: "File exists"
					comment: "The file already exists:"
					comment: .path$
					comment: "Overwrite it?"
				.clicked = endPause: "Cancel", "Overwrite", 1, 1
				.go = .clicked = 2
			endif
		endif
		if not .go
			.msg$ = "Not saved: the file exists (choose another name)."
		else
			.trusted = 1
			if praatVersion >= 7000
				.trusted = askForTrust ()
			endif
			if not .trusted
				.msg$ = "Not saved: Praat did not grant permission to write files."
			else
				@renorm
				@writeAll
				selectObject: tab
				Save as comma-separated file: .path$
				.msg$ = "Saved: " + .path$
			endif
		endif
	endif
	@log: "CSV " + .msg$
endproc

# ---------------------------------------------------------------- finish
procedure finish
	@stopSound
	@renorm
	@writeAll
	@summary
	writeInfoLine: "Psychoacoustic Hearing Profiler ", version$, "  (Praat AudioTools · Analysis)"
	appendInfoLine: "Participant: ", code$, "   Headphones: ", hp$, "   Session: ", sessionDate$
	if resumed
		appendInfoLine: "Resumed from: ", srcName$, " (unchanged; this session wrote a copy)"
	endif
	appendInfoLine: "Stimulus: 3 pulses × ", fixed$ (pulseDur * 1000, 0), " ms, ", fixed$ (rampDur * 1000, 0), " ms raised-cosine ramps, ", fixed$ (gapDur * 1000, 0), " ms gaps; one ear at a time."
	appendInfoLine: "Levels: dB attenuation re a digital full-scale sine (uncalibrated; not dB SPL, not dB HL). Range ", attMin, "-", attMax, " dB (softest level 75 dB at 250 Hz, 70 dB at 125 Hz: 16-bit limit)."
	appendInfoLine: "Protocol: ", protocolName$
	appendInfoLine: ""
	appendInfoLine: "Ear", tab$, "Hz", tab$, "Atten_dB", tab$, "Re1k_dB", tab$, "Status", tab$, "Mode", tab$, "Trials", tab$, "Catch", tab$, "FP", tab$, "Flag"
	for .i to nRows
		.e = (.i - 1) div nSteps + 1
		.k = .i - (.e - 1) * nSteps
		@combinedFlag: .i
		.t$ = if thr [.i] = undefined then "NA" else string$ (thr [.i]) fi
		.r$ = if rel [.i] = undefined then "NA" else string$ (rel [.i]) fi
		.c$ = if catches [.i] = undefined then "NA" else string$ (catches [.i]) fi
		.f$ = if fp [.i] = undefined then "NA" else string$ (fp [.i]) fi
		appendInfoLine: earName$ [.e], tab$, stepF# [.k], (if .k = nSteps then " re" else "" fi), tab$, .t$, tab$, .r$, tab$, stat$ [.i], tab$, mode$ [.i], tab$, trials [.i], tab$, .c$, tab$, .f$, tab$, combinedFlag.s$
	endfor
	appendInfoLine: ""
	appendInfoLine: replace$ (summary.l1$, "≥", ">=", 0)
	appendInfoLine: summary.l2$
	appendInfoLine: summary.l3$
	appendInfoLine: summary.l4$
	appendInfoLine: summary.l5$
	appendInfoLine: ""
	appendInfoLine: "Result Table: ", tabName$, " (Objects window). Higher attenuation at threshold = detected at a softer signal = more sensitive in this setup."
	selectObject: tab
	@header: 3, ""
	@txt: 50, "centre", 60, 20, "Black", "##Session ended##"
	@txt: 50, "centre", 52, 13, "Black", "The results are in the Table  " + replace$ (tabName$, "_", "\_ ", 0) + "  in the Objects window,"
	@txt: 50, "centre", 48, 13, "Black", "and a summary is in the Info window. You can close this window."
	@frame
	demoShow ()
	@log: "FINISH"
endproc
