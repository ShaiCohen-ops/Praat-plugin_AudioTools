# ============================================================
# Praat AudioTools - Frozen_Canon_CDP_MC_v0_6.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.6 (2026)
# License: MIT License (script). Bundled CDP programs: LGPL-2.1-or-later.
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Frozen Canon transforms a melodic phrase into an accumulating
#   multichannel harmonic texture. Selected melodic events are sustained
#   using CDP Freeze, with one frozen voice per output channel and the
#   unaltered phrase distributed across all channels. A shared exponential
#   decay extends the frozen harmony beyond the original phrase.
#   CDP Freeze is time-domain iteration of a short excerpt: no spectral
#   freezing and no pitch shift (each voice keeps its note's pitch).
#
# Input:
#   One Sound (a monophonic melodic phrase, at least 0.35 s). Optionally
#   also one PointProcess with note-onset marks in the Sound's own time
#   domain; without it, onsets are found from pitch jumps and voiced
#   restarts (exploratory). A multichannel Sound is folded to mono; a
#   non-zero start time is supported. The original Sound is not changed.
#
# Output:
#   Multichannel (default): one N-channel Sound <name>_FrozenCanon_CDP_MC,
#   N = number of frozen voices (up to 16). Channel i = the original
#   phrase at its own time and pitch + frozen voice i, entering at its
#   note onset.
#   Stereo: one 2-channel Sound <name>_FrozenCanon_CDP_Stereo; the frozen
#   voices are panned (equal power) from left to right in order of entry
#   and the phrase sounds once, in the centre.
#   After the phrase ends, all frozen voices share one exponential decay
#   to -60 dB (Cloud_decay_factor x phrase duration, default 1.5) with a
#   short final fade; the phrase itself is not decayed. A downward-only
#   peak guard keeps the result at or below 0.95.
#
# Dependencies:
#   Praat 6.4 or newer; the CDP category of Praat AudioTools (this script
#   lives in plugin_AudioTools/CDP/ and uses internal/cdp_engine.praat,
#   the registries and engine/windows). No Python.
#
# Usage:
#   Select the Sound (and optionally a PointProcess), run, choose a Preset
#   or Custom. Multichannel playback depends on the audio interface.
#
# Changelog v0.6 (2026):
#   - Presets: Custom (the v0.5 values) plus five compositional settings.
#   - Optional 8-inch visualization: phrase with rendered events and
#     freeze excerpts, channel/accumulation timeline, shared decay curve,
#     real multichannel output, summary strip. Drawing never alters audio.
#   - Output_format: Multichannel (default, as v0.5) or Stereo - the
#     frozen voices panned left to right in order of entry, the phrase
#     once in the centre; named <name>_FrozenCanon_CDP_Stereo.
#   - Standard header, form sections and comments. Processing unchanged:
#     Custom + Multichannel produces the same samples as v0.5.
# ============================================================

include internal/cdp_engine.praat

if numberOfSelected ("Sound") <> 1
    exitScript: "Select exactly one Sound (optionally also one PointProcess)."
endif
if numberOfSelected ("PointProcess") > 1 or numberOfSelected () > 2
    exitScript: "Select one Sound and optionally one PointProcess only."
endif

sourceID = selected ("Sound")
sourceName$ = selected$ ("Sound")
marksID = 0
if numberOfSelected ("PointProcess") = 1
    marksID = selected ("PointProcess")
endif

form Frozen Canon CDP MC v0.6
    comment Composition
    optionmenu Preset: 1
        option Custom
        option Transparent Harmonic Trail
        option Harmonic Accumulation
        option Dense Harmonic Cloud
        option Long Resonance
        option Sparse Canon
    natural Maximum_voices 5
    positive Cloud_decay_factor 1.5
    comment Event Detection
    positive Pitch_floor_Hz 140
    positive Pitch_ceiling_Hz 1500
    positive Min_event_gap_s 0.22
    positive Pitch_jump_semitones 1.5
    comment CDP Freeze
    positive Freeze_window_ms 160
    positive Freeze_delay_ms 45
    real Freeze_randomness 0.08
    comment Mix & Decay
    positive Voice_fade_in_ms 45
    real Original_level 0.85
    real Frozen_level 0.65
    comment Output
    optionmenu Output_format: 1
        option Multichannel (one voice per channel)
        option Stereo (voices panned left to right)
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ---------------------------------------------------------------------
# 1. PRESET (Custom = the form values, identical to v0.5)
# ---------------------------------------------------------------------
# Presets set only parameters the v0.5 engine already has. Pitch range,
# freeze window, freeze delay and fade-in always come from the form.
presetName$ = "Custom"
if preset = 2
    presetName$ = "Transparent Harmonic Trail"
    maximum_voices = 4
    cloud_decay_factor = 0.8
    freeze_randomness = 0.02
    original_level = 0.90
    frozen_level = 0.40
elsif preset = 3
    presetName$ = "Harmonic Accumulation"
    maximum_voices = 5
    cloud_decay_factor = 1.5
    freeze_randomness = 0.08
    original_level = 0.85
    frozen_level = 0.65
elsif preset = 4
    presetName$ = "Dense Harmonic Cloud"
    maximum_voices = 8
    cloud_decay_factor = 1.5
    freeze_randomness = 0.06
    original_level = 0.80
    frozen_level = 0.65
    min_event_gap_s = 0.15
    pitch_jump_semitones = 1.2
elsif preset = 5
    presetName$ = "Long Resonance"
    maximum_voices = 6
    cloud_decay_factor = 2.5
    freeze_randomness = 0.03
    original_level = 0.80
    frozen_level = 0.60
elsif preset = 6
    presetName$ = "Sparse Canon"
    maximum_voices = 3
    cloud_decay_factor = 1.5
    freeze_randomness = 0.03
    original_level = 0.85
    frozen_level = 0.70
    min_event_gap_s = 0.40
    pitch_jump_semitones = 2.5
endif

# ---------------------------------------------------------------------
# 2. VALIDATION AND MONO WORKING COPY
# ---------------------------------------------------------------------
if maximum_voices > 16
    exitScript: "Maximum voices is limited to 16."
endif
if pitch_ceiling_Hz <= pitch_floor_Hz
    exitScript: "Pitch ceiling must be greater than pitch floor."
endif
if pitch_jump_semitones < 0.2
    exitScript: "Pitch jump threshold must be at least 0.2 semitones."
endif
if freeze_window_ms < 70 or freeze_window_ms > 600
    exitScript: "Freeze window must be between 70 and 600 ms."
endif
if freeze_randomness < 0 or freeze_randomness > 1
    exitScript: "Freeze randomness must be within 0..1."
endif
if original_level < 0 or original_level > 1 or frozen_level < 0 or frozen_level > 1
    exitScript: "Original/Frozen levels must be within 0..1."
endif

selectObject: sourceID
srcStart = Get start time
srcDur = Get total duration
srcSR = Get sampling frequency
srcChannels = Get number of channels

if srcDur < 0.35
    exitScript: "Please select a Sound of at least 0.35 seconds."
endif
if pitch_ceiling_Hz > 0.45 * srcSR
    exitScript: "Pitch ceiling must be below 45% of the sampling frequency."
endif

# One shared exponential tail starts precisely when the original ends.
# A factor of 1.5 means 10 s phrase + 15 s cloud decay = 25 s output.
if cloud_decay_factor > 4
    exitScript: "Cloud decay factor is limited to 4."
endif
tailDur = srcDur * cloud_decay_factor
outDur = srcDur + tailDur
if outDur > 180
    exitScript: "The output would exceed 180 seconds; use a shorter phrase or a smaller Cloud decay factor."
endif

# One zero-based mono working copy. The original Sound is untouched.
selectObject: sourceID
if srcChannels = 1
    monoID = Copy: "FC_source_mono_work"
else
    monoID = Convert to mono
    Rename: "FC_source_mono_work"
endif
selectObject: monoID
Shift times to: "start time", 0
srcRMS = Get root-mean-square: 0, 0
if srcRMS <= 0
    removeObject: monoID
    exitScript: "The selected Sound is silent."
endif

# Pitch is used only to FIND events and set approximately pitch-synchronous
# overlap length. Audio is NEVER transposed or reconstructed from Pitch.
selectObject: monoID
pitchID = To Pitch: 0.01, pitch_floor_Hz, pitch_ceiling_Hz

# ---------------------------------------------------------------------
# 3. COLLECT EVENT CANDIDATES
# ---------------------------------------------------------------------
rawN = 0
if marksID > 0
    selectObject: marksID
    pointN = Get number of points
    for i from 1 to pointN
        selectObject: marksID
        absoluteTime = Get time from index: i
        t = absoluteTime - srcStart
        if t >= 0 and t < srcDur - 0.03
            queryTime = min (srcDur - 0.02, t + 0.09)
            selectObject: pitchID
            f = Get value at time: queryTime, "Hertz", "linear"
            if f = undefined or f <= 0
                queryTime = min (srcDur - 0.02, t + 0.16)
                f = Get value at time: queryTime, "Hertz", "linear"
            endif
            if f <> undefined and f > 0 and rawN < 512
                rawN += 1
                rawT [rawN] = t
                rawF [rawN] = f
            endif
        endif
    endfor
    detection$ = "manual PointProcess"
else
    selectObject: pitchID
    nFrames = Get number of frames
    referenceF = 0
    lastDetectedTime = -100
    lastVoicedTime = -100
    for j from 1 to nFrames - 3
        selectObject: pitchID
        t = Get time from frame: j
        f = Get value in frame: j, "Hertz"
        if f <> undefined and f > 0
            # Verify the candidate lasts for three further pitch frames.
            f1 = Get value in frame: j + 1, "Hertz"
            f2 = Get value in frame: j + 2, "Hertz"
            f3 = Get value in frame: j + 3, "Hertz"
            stable = 0
            if f1 <> undefined and f2 <> undefined and f3 <> undefined
                if f1 > 0 and f2 > 0 and f3 > 0
                    d1 = abs (12 * ln (f1 / f) / ln (2))
                    d2 = abs (12 * ln (f2 / f) / ln (2))
                    d3 = abs (12 * ln (f3 / f) / ln (2))
                    if d1 < 0.8 and d2 < 0.8 and d3 < 0.8
                        stable = 1
                    endif
                endif
            endif

            isNew = 0
            if referenceF = 0
                isNew = 1
            elsif t - lastVoicedTime > 0.10
                # A new note after a short unvoiced separation.
                isNew = 1
            elsif abs (12 * ln (f / referenceF) / ln (2)) >= pitch_jump_semitones
                isNew = 1
            endif

            if stable and isNew and t - lastDetectedTime >= min_event_gap_s
                if rawN < 512
                    rawN += 1
                    rawT [rawN] = t
                    rawF [rawN] = f
                    referenceF = f
                    lastDetectedTime = t
                endif
            endif
            lastVoicedTime = t
        endif
    endfor
    detection$ = "automatic Pitch (jumps / voiced restarts)"
endif

if rawN < 1
    removeObject: pitchID, monoID
    exitScript: "No reliable voiced events were found. Try another Pitch range, or mark note onsets with a PointProcess."
endif

# ---------------------------------------------------------------------
# 4. SELECT THE VOICES
# ---------------------------------------------------------------------
# Keep an ordered, evenly sampled subset when too many notes are found.
nVoices = min (rawN, maximum_voices)
for i from 1 to nVoices
    idx = 1
    if nVoices > 1
        idx = 1 + round ((i - 1) * (rawN - 1) / (nVoices - 1))
    endif
    onset [i] = rawT [idx]
    eventF [i] = rawF [idx]
endfor

# ---------------------------------------------------------------------
# 5. INITIALIZE THE CDP ENGINE
# ---------------------------------------------------------------------
# This script must live in the CDP folder (same engine API as the CDP
# chains and compositions).
@cdpx_init: defaultDirectory$
if cdpx_error$ <> ""
    removeObject: pitchID, monoID
    exitScript: "CDP initialization failed: " + cdpx_error$ + newline$ + "Place this script inside plugin_AudioTools/CDP/."
endif
@cdpx_findProcess: "freeze"
if cdpx_findProcess.row = 0
    removeObject: pitchID, monoID
    exitScript: "The CDP registry does not contain process 'freeze'."
endif

# ---------------------------------------------------------------------
# 6. FREEZE EACH NOTE INTO ITS OWN OUTPUT CHANNEL
# ---------------------------------------------------------------------
Create Sound from formula: "FC_multichannel_work", nVoices, 0, outDur, srcSR, "0"
wetID = selected ("Sound")

writeInfoLine: "=== Frozen Canon CDP MC v0.6 ===  (preset: ", presetName$, ")"
appendInfoLine: "Source: ", sourceName$, ", original duration ", fixed$ (srcDur, 3), " s"
appendInfoLine: "Detection: ", detection$, "; candidates ", rawN, "; voices ", nVoices
if output_format = 1
    appendInfoLine: "Output: ", nVoices, " channels, ", fixed$ (outDur, 3), " s"
    appendInfoLine: "Original on ALL channels (unchanged timing, mono-folded if needed)"
    appendInfoLine: "Each frozen voice has ONE dedicated channel; pitch shift = 0"
else
    appendInfoLine: "Output: stereo, ", fixed$ (outDur, 3), " s; ", nVoices, " frozen voices panned left to right in order of entry"
    appendInfoLine: "Original once, centred in both channels (unchanged timing, mono-folded if needed); pitch shift = 0"
endif
appendInfoLine: "Shared cloud decay: starts at ", fixed$ (srcDur, 3), " s; lasts ", fixed$ (tailDur, 3), " s"
appendInfoLine: "No source envelope is imposed on the frozen layer"
appendInfoLine: ""

# Stems are not summed into one channel: no 1/sqrt(N) wet attenuation.
voiceHeadroom = frozen_level * 0.70
fadeSec = voice_fade_in_ms / 1000

for i from 1 to nVoices
    eventTime = onset [i]
    f0 = eventF [i]

    # Input to CDP must be one short, stable note, not the entire phrase.
    # A small part before/after the frozen section is retained by CDP.
    nextTime = srcDur
    if i < nVoices
        nextTime = onset [i + 1]
    endif
    stableCentre = min (eventTime + 0.12, nextTime - 0.045)
    stableCentre = max (0.08, min (srcDur - 0.08, stableCentre))
    requestedLen = freeze_window_ms / 1000
    extractStart = max (eventTime + 0.015, stableCentre - requestedLen / 2)
    extractEnd = min (srcDur - 0.005, nextTime - 0.010, stableCentre + requestedLen / 2)
    if extractEnd - extractStart < 0.065
        # Allow a smaller window for tightly spaced notes.
        extractStart = max (0, stableCentre - 0.055)
        extractEnd = min (srcDur, stableCentre + 0.055)
    endif
    if extractEnd - extractStart < 0.065
        removeObject: wetID, pitchID, monoID
        exitScript: "Cannot select an adequate freeze window for voice " + string$ (i) + "."
    endif

    selectObject: monoID
    snippetID = Extract part: extractStart, extractEnd, "rectangular", 1, "no"
    selectObject: snippetID
    snippetLen = Get total duration
    # Leave a short, unfrozen head and tail, within a SINGLE note.
    margin = min (0.025, snippetLen * 0.20)
    fstart = margin
    fend = snippetLen - margin
    freezeLength = fend - fstart
    if freezeLength <= 0.03
        removeObject: snippetID, wetID, pitchID, monoID
        exitScript: "Freeze region is too short for CDP, voice " + string$ (i) + "."
    endif

    # Entries align to ORIGINAL melodic onset times, so the dry phrase
    # and the emerging harmony stay in sync. No time scaling of entries.
    entry = max (0, eventTime)
    remaining = outDur - entry
    # The CDP freeze registry requires outdur >= 2.5 seconds. Render the
    # minimum even if less time remains, then paste only the needed part.
    cdpRenderDur = max (2.5, remaining)
    # CDP allows the delay to be no larger than the frozen segment.
    delay = min (freeze_delay_ms / 1000, 0.65 * freezeLength)
    delay = max (0.001, delay)

    # Read CDP parameter order from the existing registry, never hard-code
    # a positional mapping. Set EVERY parameter explicitly.
    @cdpx_collectParams: "freeze"
    for k from 1 to cdpx_collectParams.n
        pr = cdpx_paramRow [k]
        param$ = cdpx_t2_param_id$ [pr]
        if param$ = "outdur"
            cdpx_value [k] = cdpRenderDur
        elsif param$ = "delay"
            cdpx_value [k] = delay
        elsif param$ = "rand"
            cdpx_value [k] = freeze_randomness
        elsif param$ = "pshift"
            cdpx_value [k] = 0
        elsif param$ = "ampcut"
            cdpx_value [k] = 0
        elsif param$ = "fstart"
            cdpx_value [k] = fstart
        elsif param$ = "fend"
            cdpx_value [k] = fend
        elsif param$ = "gain"
            cdpx_value [k] = 1
        elsif param$ = "seed"
            cdpx_value [k] = 101 + i
        else
            removeObject: snippetID, wetID, pitchID, monoID
            exitScript: "Unexpected parameter in CDP freeze: " + param$
        endif
        @cdpx_checkValue: pr, cdpx_value [k]
        if cdpx_checkValue.msg$ <> ""
            removeObject: snippetID, wetID, pitchID, monoID
            exitScript: "CDP freeze parameter " + param$ + ": " + cdpx_checkValue.msg$
        endif
    endfor

    cdpx_sourceID = snippetID
    cdpx_pid$ = "freeze"
    @cdpx_process
    if cdpx_error$ <> ""
        removeObject: snippetID, wetID, pitchID, monoID
        exitScript: "CDP Freeze failed for voice " + string$ (i) + ": " + cdpx_error$ + newline$ + cdpx_commandLine$
    endif
    frozenID = cdpx_resultID
    selectObject: frozenID
    frozenLen = Get total duration

    selectObject: monoID
    localRMS = Get root-mean-square: extractStart, extractEnd
    if localRMS = undefined or localRMS < 0.000001
        localRMS = srcRMS
    endif
    localBalance = min (3, srcRMS / localRMS)
    voiceGain = voiceHeadroom * localBalance

    # No pan: each frozen note is a discrete multichannel voice/stem.
    # The short fade shapes the voice entrance but does not reintroduce
    # the source's global dynamics.
    mixEnd = min (outDur, entry + frozenLen)
    thisFade = min (fadeSec, max (0.002, (mixEnd - entry) * 0.4))
    entry$ = fixed$ (entry, 9)
    fade$ = fixed$ (thisFade, 9)
    voiceGain$ = fixed$ (voiceGain, 9)
    frozenID$ = string$ (frozenID)
    gate$ = "(if x < " + entry$ + " + " + fade$ + " then 0.5 - 0.5*cos(pi*(x - " + entry$ + ")/" + fade$ + ") else 1 fi)"
    paste$ = "self + " + voiceGain$ + " * " + gate$ + " * object(" + frozenID$ + ", x - " + entry$ + ")"

    selectObject: wetID
    Formula (part): entry, mixEnd, i, i, paste$
    appendInfoLine: "Channel ", i, ": onset ", fixed$ (eventTime, 3), " s, F0~", fixed$ (f0, 1), " Hz; CDP freeze ", fixed$ (frozenLen, 2), " s; excerpt ", fixed$ (extractStart, 3), "-", fixed$ (extractEnd, 3), " s"
    # Values for the visualization only (audio is already written).
    vizExStart [i] = extractStart
    vizExEnd [i] = extractEnd
    vizFrzStart [i] = extractStart + fstart
    vizFrzEnd [i] = extractStart + fend
    vizMixEnd [i] = mixEnd
    vizFrozenLen [i] = frozenLen
    removeObject: frozenID, snippetID
endfor

# ---------------------------------------------------------------------
# 7. ONE SHARED DECAY FOR THE WHOLE FROZEN CLOUD
# ---------------------------------------------------------------------
# Keep all voices at their rendered levels until the ORIGINAL phrase ends.
# Then fade only the frozen cloud exponentially, to -60 dB at outDur.
# The same gain is used on ALL channels, so relative harmony is intact.
selectObject: wetID
srcDur$ = fixed$ (srcDur, 9)
tailDur$ = fixed$ (tailDur, 9)
Formula (part): srcDur, outDur, 1, nVoices,
    ... "self * exp(-6.907755278982137 * (x - " + srcDur$ + ") / " + tailDur$ + ")"

# Last 20 ms closes the already quiet (-60 dB) tail exactly to zero.
endFade = min (0.020, tailDur / 10)
outDur$ = fixed$ (outDur, 9)
endFade$ = fixed$ (endFade, 9)
Formula (part): outDur - endFade, outDur, 1, nVoices,
    ... "self * (0.5 + 0.5*cos(pi*(x - (" + outDur$ + " - " + endFade$ + "))/" + endFade$ + "))"

# ---------------------------------------------------------------------
# 8. ADD THE UNALTERED PHRASE (multichannel: every channel; stereo: once)
# ---------------------------------------------------------------------
# Work mono is already zero-based. The dry phrase is never re-enveloped.
monoID$ = string$ (monoID)
dryGain$ = fixed$ (original_level, 9)
if output_format = 1
    # Multichannel: a copy in EACH channel, not just channel 1.
    # All output channels have identical dry, but independent frozen voices.
    selectObject: wetID
    Formula (part): 0, srcDur, 1, nVoices,
        ... "self + " + dryGain$ + " * object(" + monoID$ + ", x)"
    if srcChannels > 1
        appendInfoLine: "Source had ", srcChannels, " channels; mono-folded to replicate original in each output channel."
    endif
else
    # Stereo: the decayed frozen voices (wetID, one per channel) are panned
    # with equal power from left (voice 1) to right (last voice), in order
    # of entry; then the phrase is added once, centred, to both channels.
    stereoID = Create Sound from formula: "FC_stereo_work", 2, 0, outDur, srcSR, "0"
    for i from 1 to nVoices
        vizPan [i] = 0
        if nVoices > 1
            vizPan [i] = -1 + 2 * (i - 1) / (nVoices - 1)
        endif
        panAngle = (vizPan [i] + 1) * pi / 4
        gainL = cos (panAngle)
        gainR = sin (panAngle)
        selectObject: stereoID
        Formula: "self + (if row = 1 then gainL else gainR fi) * object [wetID, i, col]"
    endfor
    removeObject: wetID
    wetID = stereoID
    selectObject: wetID
    Formula (part): 0, srcDur, 1, 2,
        ... "self + " + dryGain$ + " * object(" + monoID$ + ", x)"
    if srcChannels > 1
        appendInfoLine: "Source had ", srcChannels, " channels; mono-folded, then centred in the stereo mix."
    endif
endif

# ---------------------------------------------------------------------
# 9. PEAK GUARD AND NAME
# ---------------------------------------------------------------------
# Downward-only peak guard after the final sum.
selectObject: wetID
outPeak = Get absolute extremum: 0, 0, "None"
if outPeak > 0.95
    Scale peak: 0.95
    appendInfoLine: "Peak safety attenuation: original mix peak was ", fixed$ (outPeak, 3)
endif
if output_format = 1
    Rename: sourceName$ + "_FrozenCanon_CDP_MC"
else
    Rename: sourceName$ + "_FrozenCanon_CDP_Stereo"
endif
finalName$ = selected$ ("Sound")

# ---------------------------------------------------------------------
# 10. VISUALIZATION (optional; reads the finished Sound, never writes it)
# ---------------------------------------------------------------------
if draw_visualization
    @drawFrozenCanon
endif

# ---------------------------------------------------------------------
# 11. CLEANUP, SELECTION, PLAYBACK
# ---------------------------------------------------------------------
removeObject: pitchID, monoID
selectObject: wetID
if output_format = 1
    appendInfoLine: "Created ", nVoices, "-channel Sound: ", finalName$, ". Original object retained."
    appendInfoLine: "Note: multichannel playback depends on the audio interface and Praat configuration."
else
    appendInfoLine: "Created stereo Sound: ", finalName$, ". Original object retained."
endif
if play_result
    Play
endif
selectObject: wetID

# =====================================================================
# VISUALIZATION PROCEDURES
# =====================================================================
# Everything drawn is measured or computed by this run: rendered events,
# the actual freeze excerpts, the decay formula used in section 7, and
# the real channels of the finished Sound. Temporary channel extracts are
# removed at once; the output Sound is only read.
procedure drawFrozenCanon
    .bgCol$ = "{0.97, 0.97, 0.99}"
    .gridCol$ = "{0.74, 0.74, 0.80}"
    .axisCol$ = "{0.20, 0.20, 0.28}"
    .dimCol$ = "{0.45, 0.45, 0.55}"
    .srcCol$ = "{0.55, 0.55, 0.55}"
    .origBar$ = "{0.80, 0.80, 0.82}"
    .panelBg$ = "{0.94, 0.94, 0.94}"
    .vL = 0.60
    .vR = 7.70
    .railX = -0.035
    .pageHeight = 8.00

    selectObject: wetID
    .outPeak = Get absolute extremum: 0, 0, "None"
    .outCh = Get number of channels
    .outLen = Get total duration
    selectObject: monoID
    .srcPeak = Get absolute extremum: 0, 0, "None"
    if .srcPeak < 0.001
        .srcPeak = 0.001
    endif
    @vizSafe: sourceName$
    .name$ = vizSafe$
    @niceStep: srcDur, 8
    .stepA = niceStep
    @niceStep: outDur, 10
    .stepT = niceStep

    .pl$ = "s"
    if nVoices = 1
        .pl$ = ""
    endif
    .stereo = output_format = 2
    if .stereo
        .chDesc$ = ", panned left to right in stereo"
        .outDesc$ = "stereo (" + string$ (nVoices) + " voice" + .pl$ + " panned left to right)"
        .laneName$ = "Voices"
    else
        .chDesc$ = " = " + string$ (.outCh) + " channel" + .pl$
        .outDesc$ = string$ (.outCh) + " channel" + .pl$
        .laneName$ = "Channels"
    endif

    Erase all
    Line width: 1
    Colour: "Black"
    Solid line

    # ---- Title -----------------------------------------------------------
    Font size: 12
    Select inner viewport: .vL, .vR, 0.12, 0.32
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Frozen Canon CDP MC v0.6##"
    Font size: 7
    Select inner viewport: .vL, .vR, 0.34, 0.50
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.5, "half", .name$ + "  |  " + presetName$
        ... + "  |  " + string$ (nVoices) + " frozen voice" + .pl$ + .chDesc$
        ... + "  |  phrase " + fixed$ (srcDur, 2) + " s + cloud " + fixed$ (tailDur, 2) + " s"

    # ---- Panel A: phrase, rendered events, freeze excerpts -------------
    .aT = 0.82
    .aB = 1.85
    .aTop = .srcPeak * 2.15
    .aBot = -.srcPeak * 1.10
    Font size: 6
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, srcDur, .aBot, .aTop
    Paint rectangle: .bgCol$, 0, srcDur, .aBot, .aTop
    for .i to nVoices
        @voiceCol: .i, 0.55
        Paint rectangle: voiceCol$, vizFrzStart [.i], vizFrzEnd [.i], .aBot, .srcPeak * 1.08
    endfor
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, srcDur, .aBot, .aTop
    selectObject: monoID
    Colour: .srcCol$
    Draw: 0, srcDur, .aBot, .aTop, "no", "Curve"
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, srcDur, .aBot, .aTop
    # candidates that were not rendered: short dim ticks at the bottom
    if rawN > nVoices
        Colour: .gridCol$
        for .j to rawN
            .used = 0
            for .i to nVoices
                if rawT [.j] = onset [.i]
                    .used = 1
                endif
            endfor
            if not .used
                Draw line: rawT [.j], .aBot, rawT [.j], .aBot + (.aTop - .aBot) * 0.10
            endif
        endfor
    endif
    for .i to nVoices
        @voiceCol: .i, 0
        Colour: voiceCol$
        Line width: 1.5
        Draw line: onset [.i], .aBot, onset [.i], .srcPeak * 1.15
        Line width: 1
        .row = (.i - 1) mod 3
        .y = .srcPeak * (1.30 + 0.27 * .row)
        .lab$ = string$ (.i) + ": " + fixed$ (onset [.i], 2) + " s, " + fixed$ (eventF [.i], 0) + " Hz"
        if onset [.i] > 0.8 * srcDur
            Text: onset [.i], "right", .y, "half", .lab$ + " "
        else
            Text: onset [.i], "left", .y, "half", " " + .lab$
        endif
    endfor
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, srcDur, .aBot, .aTop
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, .stepA, "yes", "yes", "no"
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, 1, 0, 1
    Colour: .dimCol$
    Text special: .railX, "centre", 0.5, "bottom", "Helvetica", 6, "90", "Phrase"
    Select inner viewport: .vL, .vR, .aT, .aB
    Axes: 0, 1, 0, 1
    Colour: .axisCol$
    .foldNote$ = ""
    if srcChannels > 1
        .foldNote$ = "; " + string$ (srcChannels) + " channels folded to mono"
    endif
    .timeNote$ = ""
    if srcStart <> 0
        .timeNote$ = "; time from the Sound's start (" + fixed$ (srcStart, 3) + " s)"
    endif
    Text top: "no", "##Phrase and events## (s) - lines: rendered onsets, detection: " + detection$ + "; shaded: excerpt frozen by CDP"
        ... + .foldNote$ + .timeNote$

    # ---- Panel B: channel lanes, accumulation ---------------------------
    .bT = 2.18
    .bB = 3.45
    Font size: 6
    Select inner viewport: .vL, .vR, .bT, .bB
    Axes: 0, outDur, 0, nVoices
    Paint rectangle: .bgCol$, 0, outDur, 0, nVoices
    for .i to nVoices
        .yb = nVoices - .i
        Paint rectangle: .origBar$, 0, srcDur, .yb + 0.12, .yb + 0.40
        @voiceCol: .i, 0
        Paint rectangle: voiceCol$, onset [.i], min (srcDur, vizMixEnd [.i]), .yb + 0.48, .yb + 0.88
        if vizMixEnd [.i] > srcDur
            @voiceCol: .i, 0.55
            Paint rectangle: voiceCol$, max (srcDur, onset [.i]), vizMixEnd [.i], .yb + 0.48, .yb + 0.88
        endif
    endfor
    Select inner viewport: .vL, .vR, .bT, .bB
    Axes: 0, outDur, 0, nVoices
    Colour: .axisCol$
    Dashed line
    Draw line: srcDur, 0, srcDur, nVoices
    Solid line
    .labStep = 1
    if nVoices > 10
        .labStep = 2
    endif
    for .i to nVoices
        if (.i - 1) mod .labStep = 0
            @voiceCol: .i, 0
            Colour: voiceCol$
            if .stereo
                @panName: vizPan [.i]
                Text: -outDur * 0.004, "right", nVoices - .i + 0.5, "half", "V" + string$ (.i) + " " + panName$
            else
                Text: -outDur * 0.004, "right", nVoices - .i + 0.5, "half", "Ch " + string$ (.i)
            endif
        endif
    endfor
    Select inner viewport: .vL, .vR, .bT, .bB
    Axes: 0, outDur, 0, nVoices
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, .stepT, "yes", "yes", "no"
    Select inner viewport: .vL, .vR, .bT, .bB
    Axes: 0, 1, 0, 1
    Colour: .dimCol$
    Text special: .railX - 0.03, "centre", 0.5, "bottom", "Helvetica", 6, "90", .laneName$
    Select inner viewport: .vL, .vR, .bT, .bB
    Axes: 0, 1, 0, 1
    Colour: .axisCol$
    if .stereo
        Text top: "no", "##Accumulation## (s) - one lane per frozen voice, with its stereo position (L ... R); grey: original phrase"
            ... + " (centre); colour: the voice (light = shared decay); dashed: decay start"
    else
        Text top: "no", "##Accumulation## (s) - grey: original phrase in every channel; colour: the channel's frozen voice"
            ... + " (light = shared decay); dashed: phrase end = decay start; right edge: output end"
    endif

    # ---- Panel C: shared cloud decay (the gain of section 7) -----------
    .cT = 3.80
    .cB = 4.50
    .dbLo = -72
    .dbHi = 6
    Font size: 6
    Select inner viewport: .vL, .vR, .cT, .cB
    Axes: 0, outDur, .dbLo, .dbHi
    Paint rectangle: .bgCol$, 0, outDur, .dbLo, .dbHi
    Colour: .gridCol$
    for .k to 3
        Draw line: 0, -20 * .k, outDur, -20 * .k
    endfor
    Colour: .origBar$
    Paint rectangle: .origBar$, 0, srcDur, 2, 4.5
    .nPts = 400
    Colour: "{0.20, 0.40, 0.80}"
    Line width: 1.5
    .tPrev = 0
    .dPrev = 0
    for .k from 1 to .nPts
        .t = outDur * .k / .nPts
        .g = 1
        if .t > srcDur
            .g = exp (-6.907755278982137 * (.t - srcDur) / tailDur)
        endif
        if .t > outDur - endFade
            .g = .g * (0.5 + 0.5 * cos (pi * (.t - (outDur - endFade)) / endFade))
        endif
        if .g > 0
            .d = max (.dbLo, 20 * log10 (.g))
        else
            .d = .dbLo
        endif
        Draw line: .tPrev, .dPrev, .t, .d
        .tPrev = .t
        .dPrev = .d
    endfor
    Line width: 1
    Colour: .axisCol$
    Dashed line
    Draw line: srcDur, .dbLo, srcDur, .dbHi
    Solid line
    Text: srcDur, "right", -40, "half", "decay starts " + fixed$ (srcDur, 2) + " s "
    Text: outDur, "right", -28, "half", "-60 dB at " + fixed$ (outDur, 2) + " s "
    Select inner viewport: .vL, .vR, .cT, .cB
    Axes: 0, outDur, .dbLo, .dbHi
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, .stepT, "yes", "yes", "no"
    Marks left every: 1, 20, "yes", "yes", "no"
    Select inner viewport: .vL, .vR, .cT, .cB
    Axes: 0, 1, 0, 1
    Colour: .dimCol$
    Text special: .railX - 0.03, "centre", 0.5, "bottom", "Helvetica", 6, "90", "Gain (dB)"
    Select inner viewport: .vL, .vR, .cT, .cB
    Axes: 0, 1, 0, 1
    Colour: .axisCol$
    Text top: "no", "##Shared cloud decay## (s, dB) - frozen voices only: 0 dB during the phrase (grey bar), then exp to -60 dB over "
        ... + fixed$ (tailDur, 2) + " s (x" + fixed$ (cloud_decay_factor, 2) + "), final " + fixed$ (endFade * 1000, 0) + " ms fade"

    # ---- Panel D: real multichannel output ------------------------------
    .dT = 4.85
    .dB = 7.05
    .amp = .outPeak * 1.05
    if .amp <= 0
        .amp = 1
    endif
    .laneH = (.dB - .dT) / .outCh
    Font size: 6
    Select inner viewport: .vL, .vR, .dT, .dB
    Axes: 0, outDur, 0, 1
    Paint rectangle: .bgCol$, 0, outDur, 0, 1
    for .i to .outCh
        .lt = .dT + (.i - 1) * .laneH
        Select inner viewport: .vL, .vR, .lt, .lt + .laneH
        Axes: 0, outDur, -.amp, .amp
        selectObject: wetID
        .ex = Extract one channel: .i
        if .stereo
            @lrCol: .i
            Colour: lrCol$
        else
            @voiceCol: .i, 0
            Colour: voiceCol$
        endif
        Draw: 0, outDur, -.amp, .amp, "no", "Curve"
        removeObject: .ex
        Colour: .gridCol$
        if .i > 1
            Draw line: 0, .amp, outDur, .amp
        endif
        if .stereo
            @lrCol: .i
            Colour: lrCol$
            Text: -outDur * 0.004, "right", 0, "half", mid$ ("LR", .i, 1)
        elsif (.i - 1) mod .labStep = 0
            @voiceCol: .i, 0
            Colour: voiceCol$
            Text: -outDur * 0.004, "right", 0, "half", "Ch " + string$ (.i)
        endif
    endfor
    Select inner viewport: .vL, .vR, .dT, .dB
    Axes: 0, outDur, 0, 1
    Colour: .axisCol$
    Dashed line
    Draw line: srcDur, 0, srcDur, 1
    Solid line
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, .stepT, "yes", "yes", "no"
    Select inner viewport: .vL, .vR, .dT, .dB
    Axes: 0, 1, 0, 1
    Colour: .dimCol$
    Text special: .railX - 0.03, "centre", 0.5, "bottom", "Helvetica", 6, "90", "Output"
    Select inner viewport: .vL, .vR, .dT, .dB
    Axes: 0, 1, 0, 1
    Colour: .axisCol$
    .outWord$ = string$ (.outCh) + "-channel"
    if .stereo
        .outWord$ = "stereo"
    endif
    Text top: "no", "##Output## (s) - the rendered " + .outWord$ + " Sound, all channels on one amplitude scale (+/-"
        ... + fixed$ (.amp, 2) + ")"

    # ---- Summary strip ----------------------------------------------------
    .sT = 7.35
    .sB = 7.90
    Font size: 6
    Select inner viewport: .vL, .vR, .sT, .sB
    Axes: 0, 1, 0, 1
    Paint rectangle: .panelBg$, 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.015, "left", 0.78, "half", "##Input##  " + .name$ + "  |  " + fixed$ (srcDur, 3) + " s  |  "
        ... + string$ (srcChannels) + " ch  |  detection: " + detection$ + "  |  " + string$ (rawN) + " candidate events"
    Text: 0.015, "left", 0.50, "half", "##Composition##  " + presetName$ + "  |  " + string$ (nVoices) + " frozen voice" + .pl$
        ... + " (max " + string$ (maximum_voices) + ")  |  freeze window " + fixed$ (freeze_window_ms, 0) + " ms, delay "
        ... + fixed$ (freeze_delay_ms, 0) + " ms, randomness " + fixed$ (freeze_randomness, 2)
        ... + "  |  levels: original " + fixed$ (original_level, 2) + ", frozen " + fixed$ (frozen_level, 2)
    Text: 0.015, "left", 0.22, "half", "##Output##  " + .outDesc$ + "  |  decay x" + fixed$ (cloud_decay_factor, 2)
        ... + " = " + fixed$ (tailDur, 2) + " s  |  total " + fixed$ (.outLen, 2) + " s  |  final peak " + fixed$ (.outPeak, 3)
    Colour: "Black"
    Draw rectangle: 0, 1, 0, 1

    # Restore the complete page for Picture export / clipboard.
    Select outer viewport: 0, 8, 0, .pageHeight
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endproc

# Voice colour: twelve distinguishable hues, darker after twelve.
# .tint 0 = full colour, 0.55 = light tint (mixed with white).
procedure voiceCol: .i, .tint
    .h = ((.i - 1) mod 12) + 1
    .shade = 1
    if .i > 12
        .shade = 0.70
    endif
    .r# = {0.20, 0.85, 0.16, 0.55, 0.80, 0.20, 0.55, 0.90, 0.35, 0.65, 0.10, 0.70}
    .g# = {0.45, 0.45, 0.58, 0.30, 0.30, 0.60, 0.35, 0.70, 0.35, 0.55, 0.35, 0.20}
    .b# = {0.75, 0.15, 0.30, 0.70, 0.45, 0.65, 0.20, 0.10, 0.60, 0.25, 0.45, 0.20}
    .r = .r# [.h] * .shade
    .g = .g# [.h] * .shade
    .b = .b# [.h] * .shade
    .r = .r + (1 - .r) * .tint
    .g = .g + (1 - .g) * .tint
    .b = .b + (1 - .b) * .tint
    voiceCol$ = "{" + fixed$ (.r, 3) + ", " + fixed$ (.g, 3) + ", " + fixed$ (.b, 3) + "}"
endproc

# Stereo position -1..+1 as a short label: L, R, C or a signed number.
procedure panName: .p
    if .p <= -0.999
        panName$ = "L"
    elsif .p >= 0.999
        panName$ = "R"
    elsif abs (.p) < 0.001
        panName$ = "C"
    else
        panName$ = fixed$ (.p, 2)
    endif
endproc

# Neutral colours for the stereo output lanes (1 = L, 2 = R).
procedure lrCol: .i
    if .i = 1
        lrCol$ = "{0.20, 0.40, 0.80}"
    else
        lrCol$ = "{0.80, 0.35, 0.20}"
    endif
endproc

# Snap an axis step to 1 / 2 / 5 x 10^k.
procedure niceStep: .span, .n
    .raw = .span / .n
    if .raw <= 0
        .raw = 1
    endif
    .pw = 10 ^ floor (log10 (.raw))
    .nm = .raw / .pw
    if .nm < 1.5
        niceStep = 1 * .pw
    elsif .nm < 3.5
        niceStep = 2 * .pw
    elsif .nm < 7.5
        niceStep = 5 * .pw
    else
        niceStep = 10 * .pw
    endif
endproc

# Escape Picture-window markup in names (underscore pass last).
procedure vizSafe: .s$
    vizSafe$ = replace$ (.s$, "#", "\# ", 0)
    vizSafe$ = replace$ (vizSafe$, "%", "\% ", 0)
    vizSafe$ = replace$ (vizSafe$, "^", "\^ ", 0)
    vizSafe$ = replace$ (vizSafe$, "_", "\_ ", 0)
endproc
