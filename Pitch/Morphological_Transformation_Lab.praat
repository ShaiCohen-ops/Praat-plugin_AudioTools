# ============================================================
# Praat AudioTools - Morphological_Transformation_Lab.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.1.3 (2027)
# Category: Pitch
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Morphological Transformation Lab - reads the course of one dimension of a
#   recording (its loudness, pitch, colour ...), turns it into a sequence of
#   symbols, works on the symbols as on a musical line (inversion, retrograde ...)
#   and uses them to change another dimension of the same recording: its pitch, its
#   time, its level, its place. Several readings of one source make related voices.
#   No note is synthesized: every sound comes from the recording.
#   Everything runs inside Praat. Tested with Praat 6.1.38 to 7.0; older versions
#   have not been tried.
#
# SIX LAYERS
#   1 Analysis      descriptor, one value for every 10 ms
#   2 Symbols       the contour becomes -1 to 1, then a cell of the grid gets a
#                   scale degree or a duration level
#   3 Operations    P, I, R, RI and others, for pitch and duration independently
#   4 Mapping       symbols become semitones, factors, dB, positions. The result is
#                   the score, with one row for every realization cell. Inside the
#                   script it is always made; Create_symbolic_event_table also
#                   leaves it as a Table in the list of objects.
#   5 Realization   General, Smooth, Articulated (granular) or Periodic (PSOLA)
#   6 Voices        entries, total durations, places
#
# DESCRIPTORS
#   Intensity (dB), fundamental frequency (st), spectral centroid and spread (st, so
#   that ratios count), harmonicity (dB; no period = -10), spectral flux (0 to 1),
#   event density (onsets per second).
#   Spectral flux is that of the shape: every spectrum is divided by its sum before
#   two frames are compared, so a crescendo of the same colour gives 0. Changes of
#   level are the business of Intensity.
#   Robust range: the 10th percentile of the sounding frames becomes -1,
#   the 95th becomes 1. A range narrower than 6 dB, 2 st, 3 st, 3 st, 4 dB, 0.05 or
#   1.5 per second is widened around the median: a contour that hardly moves gives
#   hardly any transformation.
#   Silence: more than 35 dB below the loud parts. Silent cells, and cells without
#   a fundamental if F0 is the descriptor, are rests: no transposition, factor 1.
#   Gaps in F0 are bridged up to 80 ms, not beyond. Only F0, absolute quantization
#   and PSOLA need a fundamental.
#
# GRIDS
#   Fixed: cells of equal length. Adaptive: a new event where the contour leaves
#   its level. Pitch and duration have their own grids on the same source time; the
#   borders of both together make the realization cells. The size of the cells has
#   nothing to do with the size of the grains.
#
# RELATIVE AND ABSOLUTE
#   The interval system limits the transpositions, not the pitches that are heard:
#   degree 2 of a pentatonic system moves the material by 4 semitones, whatever it
#   is. This works for speech and noise. Absolute quantization, an option, also
#   moves the measured fundamental of an event to the nearest note above a tonic.
#
# INVERSION
#   About zero or about the median of the voice, in degrees or in semitones. In
#   degrees the result stays in the system: +2 becomes -2, in pentatonic +4 st
#   becomes -5 st. In semitones +4 st becomes -4 st, which may lie outside the
#   system. Durations: the factor becomes its reciprocal (about zero).
#
# THREE KINDS OF BACKWARDS
#   Retrograde (R)            the values are read backwards, the sound goes forward
#   Order of fragments        the fragments of the sound come in reversed order,
#     reversed                each one is played forward
#   Fragments reversed,       the sound itself runs backwards
#   whole recording reversed
#   Retrograde is an operation, the others are a playback of the voice; both can be
#   combined. With a playback the values stay with the fragments they belong to.
#   Reordered values take their durations with them (standard), or stay in the
#   cells that are there: see the procedure sequence.
#
# TIME
#   Factor = Duration_factor ^ symbol, so 1.8 and 1/1.8 are symmetrical.
#   Free: every voice becomes as long as its factors make it.
#   Synchronized: the factors of a voice are divided by their mean, weighted with
#   the durations of the cells. All voices end together, also those that enter
#   later; nothing is cut or padded, and the pitch does not change.
#   No cell is made shorter than 0.1 or longer than 10 times. Cells that reach a
#   limit stay there and the others take up the difference. If the common end cannot
#   be reached within the limits (a very late entry, or a voice that is the source
#   as it is), the notes of the report say so.
#
# REALIZATION
#   Pitch and duration are independent in all of them.
#   General       grains of 50 ms, each read from the source at its own speed and
#                 placed where the waveform fits. For any material. Attacks keep
#                 their natural speed. The spectrum moves with the pitch: a voice
#                 changes its size, as with a tape, but not its tempo.
#   Smooth        grains of 90 ms, no protection of attacks
#   Articulated   grains of 30 ms, attacks protected, closer to the score in time
#   Periodic      PSOLA (Manipulation). Keeps the formants. Parts without a
#                 fundamental are stretched, not transposed. For one voice or
#                 instrument with a rich spectrum, not for pure tones. The result
#                 is the same every time, but Praat 6.4.63 and 7.0 place the pulses
#                 otherwise than 6.4.06 and before. If the duration is wrong by more
#                 than 1 ms, General is used and reported.
#   Automatic     General, or Periodic for a low and steadily voiced sound; the
#                 report says which
#   A voice in which nothing changes is a copy of the samples of the source.
#   A glide moves in steps of one grain.
#
# STEREO SOURCES
#   The channels are averaged (if they cancel each other, the strongest is used),
#   because the voices get places of their own. In Edit_parameters two channels can
#   be kept: the same grains are then cut from both.
#
# SETTINGS
#   Saved on request in Morphological_Transformation_Lab_settings.txt, in the
#   preferences folder of Praat. A field of the form that does not say "preset"
#   changes the preset or the saved settings; nothing else is changed silently.
#
# RECURSION
#   The result stays selected: run the script again to read a new score from it.
#
# PITCH REFERENCE (optional)
#   Original (default): unchanged. Median or Fixed: measured voiced F0 is moved
#   toward the reference in semitones, at 0-100% strength, before symbolic shifts.
#   The analysis and symbolic score still come from the original sound. Corrections
#   are included in the final semitone controls; no additional resynthesis pass.
#   20 ms realization subdivisions approximate the local correction. Unvoiced or
#   silent frames are not flattened. A source (untransformed) voice stays intact.
#   Relative quantization constrains intervals around the reference; absolute
#   quantization uses the estimated flattened base when enabled. Pitch detection
#   and realization quality limit the accuracy, especially in polyphonic material.
#   The existing combined limit of +/-48 st remains in effect.
#
# Changelog v0.1.3 (2027)
#   - Compact main form; seed, event table, playback and fixed reference in edit pages.
#   - Global transposition is added to transformed voices after symbolic/absolute
#     quantization, in addition to each voice offset. Original source voices stay intact.
#   - Main-form zero means preset/saved value; Edit 2 can set an explicit zero.
#   - Main-form argument order changed: update positional runScript callers.
#
# Changelog v0.1.2 (2026)
#   - Optional original/median/fixed pitch reference, with partial flattening.
#   - Category: Pitch. Three main-form fields appended (runScript calls must supply
#     pitch reference option, flattening strength and fixed reference).
#   - Settings persist through the existing registry. Existing presets keep original.
#
# Changelog v0.1.1 (2026)
#   - Corrected: two voices with the same pitches but other durations could be taken
#     for the same voice when only their last cell differed (always with one cell);
#     the longer one then ended in silence.
#   - Corrected: spectral flux followed the level. It is now the change of shape
#     only. Of the presets this changes Cross-Dimensional Exploration, voice 2;
#     all others give the same samples as before.
#   - Corrected: with a synchronized total duration and a late entry a voice could
#     miss the common end without a word. Limits for all factors, and a note if the
#     end cannot be reached.
#   - Corrected: PSOLA was silent after three times the duration of the source, and
#     never quite the same twice.
#   - NEW: Create_symbolic_event_table in the form (off). It replaces Keep score
#     table in the windows; the Table is now called ..._symbolic_events. runScript:
#     calls need one more argument, after Random_seed.
#   - Works in Praat 6.1.38 and 6.2 as well; v0.1.0 needed 6.3.09.
#
# Changelog v0.1.0 (2026)
#   - First version, after three Python proofs of concept (Morphological Mapping,
#     Symbolic Morphology, Symbolic Time). The mapping from centroid to filter was
#     left out.
#   - Differences from them: grains instead of Rubber Band; silent cells are rests
#     (with "Have the lowest value" the score is theirs, except for degrees that
#     lie on the border between two).
#
# Citation:
#   Cohen, S. (2026). Praat AudioTools: An Offline Analysis-Resynthesis
#   Toolkit for Experimental Composition.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# ============================================================

if numberOfSelected ("Sound") <> 1 or numberOfSelected () <> 1
    exitScript: "Please select exactly one Sound object."
endif

form Morphological Transformation Lab v0.1.3
    optionmenu Preset: 6
        option Custom
        option 01 Dynamic Melody
        option 02 Morphological Mirror
        option 03 Retrograde Dialogue
        option 04 Temporal Mirror
        option 05 Double Counterpoint
        option 06 Converging Trajectories
        option 07 Morphological Canon
        option 08 Micro-Morphology
        option 09 Expanded Morphology
        option 10 Fourfold Counterpoint
        option 11 Reversed Memory
        option 12 Cross-Dimensional Exploration
    optionmenu Settings: 1
        option Preset and this form
        option Preset and this form, then save them
        option Last saved settings, changed by this form
        option Restore defaults (delete the saved settings)
    optionmenu Voices: 1
        option From preset
        option P
        option Source / P
        option Source / I
        option P / I
        option P / R
        option P / RI
        option P / I / R / RI
        option Pitch P + duration I / pitch I + duration P
        option One contour, two grids
        option Canon of four voices
        option Eight voices
    optionmenu Pitch_from: 1
        option From preset
        option Nothing (bypass)
        option Intensity
        option Fundamental frequency
        option Spectral centroid
        option Spectral spread
        option Harmonicity
        option Spectral flux
        option Event density
    optionmenu Scale: 1
        option From preset
        option Continuous
        option Chromatic
        option Major
        option Natural minor
        option Harmonic minor
        option Dorian
        option Phrygian
        option Lydian
        option Mixolydian
        option Major pentatonic
        option Minor pentatonic
        option Whole-tone
        option Octatonic
        option Quarter-tone
        option Custom intervals
    real Pitch_range_(+/-_st,_0_=_preset) 0
    real Global_transposition_(st,_0_=_preset) 0
    real Pitch_grid_(ms,_0_=_preset) 0
    optionmenu Pitch_reference: 1
        option From preset or saved settings (default: original)
        option Original pitch
        option Median pitch
        option Fixed pitch (Hz)
    real Flattening_strength_(percent,_-1_=_preset) -1
    optionmenu Duration_from: 1
        option From preset
        option Nothing (bypass)
        option Intensity
        option Fundamental frequency
        option Spectral centroid
        option Spectral spread
        option Harmonicity
        option Spectral flux
        option Event density
    real Duration_factor_(0_=_preset) 0
    real Duration_grid_(ms,_0_=_preset) 0
    optionmenu Total_duration: 1
        option From preset
        option Free (every voice its own)
        option Synchronized (common end)
    optionmenu Realization: 1
        option From preset
        option Automatic
        option Periodic (PSOLA, keeps formants)
        option General
        option Smooth
        option Articulated
    optionmenu Output: 1
        option From preset
        option Mono
        option Stereo
        option Four channels
        option Eight channels
    boolean Edit_parameters 0
    boolean Draw_visualization 1
endform

# the windows of Edit_parameters use some of the same names
fPitch = pitch_from
fDur = duration_from
fScale = scale
fRange = pitch_range
fGlobal = global_transposition
fFactor = duration_factor
fPGrid = pitch_grid
fDGrid = duration_grid
fTotal = total_duration
fReal = realization
fOut = output
fRef = pitch_reference
fFlat = flattening_strength

startTime = stopwatch
elapsed = 0
warn$ = ""
warnCount = 0
savedNote$ = ""
@names
@openSource
@registry
if settings = 4
    @forgetSettings
endif
@startValues
if edit_parameters
    @editWindow
    # the time spent in the windows does not count
    startTime = stopwatch
endif
@checkValues
if settings = 2
    @saveSettings
endif

@analyse
@score
@realize
@mix
@report
if draw_visualization
    @drawResult
endif
if makeEvents
    @makeTable
endif
@cleanUp

selectObject: result_id
if playResult
    Play
endif
selectObject: result_id

# ==============================================================================
# PARAMETERS
# ==============================================================================

procedure names
    descName$# = { "intensity", "fundamental frequency", "spectral centroid", "spectral spread", "harmonicity", "spectral flux", "event density" }
    descUnit$# = { "dB", "st re 100 Hz", "st re 1 kHz", "st re 1 kHz", "dB", "relative", "onsets/s" }
    descTag$# = { "int", "f0", "cent", "spread", "harm", "flux", "dens" }
    opName$# = { "P", "I", "R", "RI" }
    scaleName$# = { "continuous", "chromatic", "major", "natural minor", "harmonic minor", "Dorian", "Phrygian", "Lydian", "Mixolydian", "major pentatonic", "minor pentatonic", "whole-tone", "octatonic", "quarter-tone", "custom" }
    extraName$# = { "none", "transpose", "rotate", "permute", "block retrograde", "repeat", "mirror", "augment", "diminish", "expand" }
    playName$# = { "forward", "every fragment reversed", "order of fragments reversed", "whole recording reversed" }
    realName$# = { "automatic", "periodic (PSOLA)", "general", "smooth", "articulated" }
    axisName$# = { "degrees about zero", "degrees about the median", "semitones about zero", "semitones about the median" }
endproc

# All numbers that can be saved, checked and restored. A new parameter needs a
# line here, a value in presetValues and a field in editWindow.
procedure registry
    nPar = 0
    @par: "smoothMs", 0, 1000, 0, "Descriptor smoothing"
    @par: "silDb", 10, 90, 0, "Silence threshold"
    @par: "loPc", 0, 45, 0, "Lower percentile"
    @par: "hiPc", 55, 100, 0, "Upper percentile"
    @par: "restMode", 1, 2, 1, "Silent cells"
    @par: "f0Lo", 0, 500, 0, "F0 floor"
    @par: "f0Hi", 0, 3000, 0, "F0 ceiling"
    @par: "stereoMode", 1, 2, 1, "Stereo source"
    @par: "pD", 0, 7, 1, "Pitch descriptor"
    @par: "pDir", 1, 2, 1, "Pitch direction"
    @par: "scaleNo", 1, 15, 1, "Scale"
    @par: "tMin", -36, 24, 0, "Minimum transposition"
    @par: "tMax", -24, 36, 0, "Maximum transposition"
    @par: "pLev", 0, 99, 1, "Pitch levels"
    @par: "pCurve", 0.1, 10, 0, "Pitch curve"
    @par: "pStr", 0, 1, 0, "Pitch strength"
    @par: "pQuant", 0, 1, 0, "Quantization strength"
    @par: "degOff", -48, 48, 1, "Degree offset"
    @par: "glide", 0, 2000, 0, "Glide"
    @par: "absOn", 0, 1, 1, "Absolute quantization"
    @par: "refMode", 1, 3, 1, "Pitch reference"
    @par: "refStrength", 0, 100, 0, "Flattening strength (percent)"
    @par: "refHz", 25, 3000, 0, "Fixed pitch reference (Hz)"
    @par: "gTranspose", -36, 36, 0, "Global transposition"
    @par: "seedValue", 1, 2147483646, 1, "Random seed"
    @par: "makeEvents", 0, 1, 1, "Create symbolic event table"
    @par: "playResult", 0, 1, 1, "Play result"
    @par: "tonic", 0, 127, 0, "Tonic"
    @par: "pGrid", 10, 60000, 0, "Pitch grid"
    @par: "pSeg", 1, 2, 1, "Pitch segmentation"
    @par: "dD", 0, 7, 1, "Duration descriptor"
    @par: "dDir", 1, 2, 1, "Duration direction"
    @par: "dRange", 1, 8, 0, "Duration factor"
    @par: "dMode", 1, 3, 1, "Duration values"
    @par: "dLev", 2, 99, 1, "Duration levels"
    @par: "dCurve", 0.1, 10, 0, "Duration curve"
    @par: "dStr", 0, 1, 0, "Duration strength"
    @par: "dGrid", 20, 60000, 0, "Duration grid"
    @par: "dSeg", 1, 2, 1, "Duration segmentation"
    @par: "tMode", 1, 2, 1, "Total duration"
    @par: "gStretch", 0.1, 10, 0, "Global duration factor"
    @par: "aMin", 20, 10000, 0, "Shortest event"
    @par: "aMax", 40, 60000, 0, "Longest event"
    @par: "aHyst", 0, 2, 0, "Hysteresis"
    @par: "aThr", 0, 2, 0, "Smallest change"
    @par: "aMerge", 0, 1, 1, "Merge equal events"
    @par: "gD", 0, 7, 1, "Gain descriptor"
    @par: "gDir", 1, 2, 1, "Gain direction"
    @par: "gRange", 0, 40, 0, "Gain range"
    @par: "gLev", 0, 99, 1, "Gain levels"
    @par: "sD", 0, 7, 1, "Position descriptor"
    @par: "sDir", 1, 2, 1, "Position direction"
    @par: "sDepth", 0, 2, 0, "Position depth"
    @par: "sLev", 0, 99, 1, "Position levels"
    @par: "gsCurve", 0.1, 10, 0, "Gain and position curve"
    @par: "ramp", 2, 2000, 0, "Gain and position ramp"
    @par: "axis", 1, 4, 1, "Inversion axis"
    @par: "policy", 1, 2, 1, "Reordering"
    @par: "pX", 1, 10, 1, "Extra pitch operation"
    @par: "pXn", -100, 100, 0, "Extra pitch number"
    @par: "dX", 1, 10, 1, "Extra duration operation"
    @par: "dXn", -100, 100, 0, "Extra duration number"
    @par: "xWho", 1, 2, 1, "Extra operations in"
    @par: "fragMs", 0, 60000, 0, "Fragment length"
    @par: "real", 1, 5, 1, "Realization"
    @par: "outMode", 1, 4, 1, "Output"
    @par: "keepVoices", 0, 1, 1, "Keep voices"
    @par: "posOwn", 0, 1, 1, "Own positions"
    @par: "nV", 1, 8, 1, "Number of voices"
    nPlain = nPar
    @par: "vT#", 1, 2, 1, "Material"
    @par: "vPD#", 1, 9, 1, "Pitch from"
    @par: "vPO#", 1, 4, 1, "Pitch operation"
    @par: "vDD#", 1, 9, 1, "Duration from"
    @par: "vDO#", 1, 4, 1, "Duration operation"
    @par: "vGO#", 1, 4, 1, "Gain operation"
    @par: "vSc#", 1, 16, 1, "Scale"
    @par: "vPG#", 0, 60000, 0, "Pitch grid"
    @par: "vDG#", 0, 60000, 0, "Duration grid"
    @par: "vOf#", -36, 36, 0, "Transposition"
    @par: "vTS#", 0.1, 10, 0, "Temporal scale"
    @par: "vDl#", 0, 600, 0, "Entry delay"
    @par: "vPl#", 1, 4, 1, "Playback"
    @par: "vPo#", -1, 1, 0, "Position"
endproc

procedure par: .n$, .lo, .hi, .int, .t$
    nPar += 1
    parName$ [nPar] = .n$
    parLo [nPar] = .lo
    parHi [nPar] = .hi
    parInt [nPar] = .int
    parText$ [nPar] = .t$
endproc

# Preset or saved settings first, then whatever the form says. A field of the
# form that does not say "preset" always wins. Standards in the windows comes
# back to these values.
procedure startValues
    @presetValues
    if settings = 3
        @loadSettings
    endif
    @formOverPreset
endproc

procedure presetValues
    presetName$ = replace_regex$ (preset$, "^[0-9]+ ", "", 1)
    smoothMs = 15
    silDb = 35
    loPc = 10
    hiPc = 95
    restMode = 1
    f0Lo = 0
    f0Hi = 0
    stereoMode = 1
    pD = 1
    pDir = 1
    scaleNo = 10
    tMin = -12
    tMax = 12
    pLev = 0
    pCurve = 1
    pStr = 1
    pQuant = 1
    degOff = 0
    glide = 0
    absOn = 0
    refMode = 1
    refStrength = 100
    refHz = 440
    gTranspose = 0
    seedValue = 1987
    makeEvents = 0
    playResult = 1
    tonic = 60
    pGrid = 120
    pSeg = 1
    dD = 1
    dDir = 1
    dRange = 1.8
    dMode = 2
    dLev = 5
    dCurve = 1
    dStr = 1
    dGrid = 240
    dSeg = 1
    tMode = 2
    gStretch = 1
    aMin = 80
    aMax = 800
    aHyst = 0.25
    aThr = 0.1
    aMerge = 1
    gD = 0
    gDir = 1
    gRange = 6
    gLev = 0
    sD = 0
    sDir = 1
    sDepth = 0.8
    sLev = 0
    gsCurve = 1
    ramp = 30
    axis = 1
    policy = 1
    pX = 1
    pXn = 4
    dX = 1
    dXn = 4
    xWho = 1
    fragMs = 0
    real = 1
    outMode = 2
    keepVoices = 0
    posOwn = 0
    custom$ = "0 1 5 6 7 11"
    ratios$ = "0.5 0.67 0.8 1 1.25 1.5 2"
    @voiceSet: 4

    if preset = 2
        # Dynamic Melody: the loudness contour becomes a melody of intervals
        dD = 0
        @voiceSet: 1
    elsif preset = 3
        # Morphological Mirror: where one voice rises the other one falls
        dD = 0
        scaleNo = 6
        tMin = -7
        tMax = 7
        @voiceSet: 4
    elsif preset = 4
        # Retrograde Dialogue: the same recording forwards in both voices, the
        # contour from the beginning in one and from the end in the other
        dD = 0
        pGrid = 240
        @voiceSet: 5
    elsif preset = 5
        # Temporal Mirror: what one voice stretches the other one compresses
        pD = 0
        tMode = 1
        @voiceSet: 4
    elsif preset = 6
        # Double Counterpoint: opposite in pitch and opposite in time
        @voiceSet: 8
    elsif preset = 7
        # Converging Trajectories: strong and slow bending of time, small steps
        # of pitch, one common end
        scaleNo = 11
        tMin = -5
        tMax = 5
        dRange = 2.5
        dMode = 1
        dGrid = 480
        @voiceSet: 6
        vDO# [2] = 2
    elsif preset = 8
        # Morphological Canon
        tMin = -7
        tMax = 7
        tMode = 1
        dRange = 1.25
        @voiceSet: 10
    elsif preset = 9
        # Micro-Morphology: small steps, short cells, gliding
        scaleNo = 14
        tMin = -3
        tMax = 3
        pGrid = 40
        glide = 40
        dD = 0
        smoothMs = 10
        real = 4
        @voiceSet: 2
    elsif preset = 10
        # Expanded Morphology: long cells, wide intervals, long time
        scaleNo = 12
        tMin = -24
        tMax = 24
        pGrid = 500
        dGrid = 1000
        smoothMs = 80
        glide = 60
        dRange = 1.6
        dMode = 1
        tMode = 1
        gStretch = 2
        sD = 3
        ramp = 250
        real = 4
        @voiceSet: 1
    elsif preset = 11
        # Fourfold Counterpoint
        scaleNo = 6
        tMin = -7
        tMax = 7
        @voiceSet: 7
    elsif preset = 12
        # Reversed Memory: the voice that goes forward and two that remember
        tMin = -7
        tMax = 7
        fragMs = 480
        @voiceSet: 6
        nV = 3
        vPO# [2] = 2
        vDO# [2] = 1
        vPl# [2] = 2
        vPO# [3] = 3
        vDO# [3] = 3
        vPl# [3] = 3
        vPo# [1] = 0
        vPo# [2] = -0.8
        vPo# [3] = 0.8
    elsif preset = 13
        # Cross-Dimensional Exploration: colour becomes pitch, noisiness becomes
        # time, change of colour answers, loudness moves the voices
        pD = 3
        dD = 5
        scaleNo = 6
        tMin = -7
        tMax = 7
        sD = 1
        sDepth = 0.4
        ramp = 120
        @voiceSet: 4
        vPO# [2] = 1
        vDO# [2] = 2
        vPD# [2] = 8
        vDD# [2] = 3
        vPo# [1] = -0.5
        vPo# [2] = 0.5
    endif
endproc

# The voice configurations of the form
procedure voiceSet: .k
    vT# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vPD# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vPO# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vDD# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vDO# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vGO# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vSc# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vPG# = zero# (8)
    vDG# = zero# (8)
    vOf# = zero# (8)
    vTS# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vDl# = zero# (8)
    vPl# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    vPo# = { -0.9, 0.9, -0.3, 0.3, -0.6, 0.6, -0.1, 0.1 }
    nV = 2
    if .k = 1
        nV = 1
        vPo# [1] = 0
    elsif .k = 2 or .k = 3
        vT# [1] = 2
        vPO# [2] = .k - 1
        vDO# [2] = .k - 1
    elsif .k >= 4 and .k <= 6
        vPO# [2] = .k - 2
        vDO# [2] = .k - 2
    elsif .k = 7
        nV = 4
        vPO# = { 1, 2, 3, 4, 1, 1, 1, 1 }
        vDO# = { 2, 1, 4, 3, 1, 1, 1, 1 }
    elsif .k = 8
        vPO# [2] = 2
        vDO# [1] = 2
    elsif .k = 9
        # the second voice reads the same contour in cells of three times the length
        vPG# [2] = 3 * pGrid
        vDG# [2] = 3 * dGrid
    elsif .k = 10
        nV = 4
        vOf# = { 0, 7, -5, 12, 0, 0, 0, 0 }
        vTS# = { 1, 1.25, 0.8, 1.5, 1, 1, 1, 1 }
        vDl# = { 0, 1, 2, 3, 0, 0, 0, 0 }
        # a short recording needs closer entries
        .u = min (1, source_dur / 4)
        for .v to 4
            vDl# [.v] = round (1000 * .u * vDl# [.v]) / 1000
        endfor
    elsif .k = 11
        nV = 8
        vPO# = { 1, 2, 3, 4, 1, 2, 3, 4 }
        vDO# = { 2, 1, 4, 3, 1, 2, 3, 4 }
        vPG# = { 0, 0, 0, 0, 2, 2, 2, 2 }
        vPG# = pGrid * vPG#
        vOf# = { 0, 0, 0, 0, -12, 0, 0, -12 }
    endif
endproc

procedure formOverPreset
    if settings = 3 and voices > 1
        posOwn = 0
    endif
    if fPitch > 1
        pD = fPitch - 2
        for .v to 8
            vPD# [.v] = 1
        endfor
    endif
    if fDur > 1
        dD = fDur - 2
        for .v to 8
            vDD# [.v] = 1
        endfor
    endif
    if fScale > 1
        scaleNo = fScale - 1
        vSc# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    endif
    if fRange <> 0
        tMax = abs (fRange)
        tMin = -tMax
    endif
    if fFactor > 0
        dRange = if fFactor < 1 then 1 / fFactor else fFactor fi
    endif
    if fPGrid > 0
        pGrid = fPGrid
        vPG# = zero# (8)
    endif
    if fDGrid > 0
        dGrid = fDGrid
        vDG# = zero# (8)
    endif
    if voices > 1
        # after the grids: some configurations are multiples of them
        @voiceSet: voices - 1
    endif
    if fTotal > 1
        tMode = fTotal - 1
    endif
    if fReal > 1
        real = fReal - 1
    endif
    if fOut > 1
        outMode = fOut - 1
    endif
    if fRef > 1
        refMode = fRef - 1
    endif
    if fFlat <> -1
        refStrength = fFlat
    endif
    if fGlobal <> 0
        gTranspose = fGlobal
    endif
endproc

# ------------------------------------------------------------------------------
# Windows of Edit_parameters. Standards = the values of the preset and the form.
# ------------------------------------------------------------------------------

procedure descriptorMenu: .label$, .default
    optionmenu: .label$, .default + 1
        option: "Nothing (bypass)"
        for .i to 7
            option: descName$# [.i]
        endfor
endproc

procedure directionMenu: .label$, .default
    optionmenu: .label$, .default
        option: "Direct"
        option: "Inverse"
endproc

procedure operationMenu: .label$, .default
    optionmenu: .label$, .default
        option: "Prime"
        option: "Inversion"
        option: "Retrograde"
        option: "Retrograde inversion"
endproc

procedure extraMenu: .label$, .default
    optionmenu: .label$, .default
        option: "None"
        option: "Transpose by N steps"
        option: "Rotate by N events"
        option: "Permute (random seed)"
        option: "Block retrograde, blocks of N events"
        option: "Repeat the first N events"
        option: "Mirror (first half, then backwards)"
        option: "Augment (every value N times)"
        option: "Diminish (every Nth value, N times over)"
        option: "Expand the intervals N times"
endproc

procedure editWindow
    .page = 1
    .done = 0
    repeat
        if .page = 1
            beginPause: "Edit 1: analysis and grids"
                positive: "Pitch grid (ms)", string$ (pGrid)
                optionmenu: "Pitch segmentation", pSeg
                    option: "Fixed grid"
                    option: "Adaptive: events follow the contour"
                positive: "Duration grid (ms)", string$ (dGrid)
                optionmenu: "Duration segmentation", dSeg
                    option: "Fixed grid"
                    option: "Adaptive: events follow the contour"
                comment: "Adaptive events: limits (ms), and what counts as a change"
                positive: "Shortest event (ms)", string$ (aMin)
                positive: "Longest event (ms)", string$ (aMax)
                real: "Hysteresis (part of a step)", string$ (aHyst)
                real: "Smallest change (0 to 2)", string$ (aThr)
                boolean: "Merge equal events", aMerge
                comment: "Descriptors"
                real: "Smoothing (ms)", string$ (smoothMs)
                positive: "Silence below the loud parts (dB)", string$ (silDb)
                real: "Lower percentile", string$ (loPc)
                real: "Upper percentile", string$ (hiPc)
                optionmenu: "Silent cells", restMode
                    option: "Are rests, nothing happens to them"
                    option: "Have the lowest value"
        elsif .page = 2
            beginPause: "Edit 2: pitch"
                @descriptorMenu: "Pitch from", pD
                @directionMenu: "Pitch direction", pDir
                optionmenu: "Interval system", scaleNo
                    for .i to 15
                        option: scaleName$# [.i]
                    endfor
                sentence: "Custom intervals", custom$
                real: "Minimum transposition (st)", string$ (tMin)
                real: "Maximum transposition (st)", string$ (tMax)
                real: "Global transposition (st)", string$ (gTranspose)
                integer: "Levels (0 = all degrees)", string$ (pLev)
                positive: "Curve (1 = linear)", string$ (pCurve)
                real: "Mapping strength", string$ (pStr)
                real: "Quantization strength", string$ (pQuant)
                integer: "Degree offset", string$ (degOff)
                real: "Glide between values (ms)", string$ (glide)
                optionmenu: "Pitch reference", refMode
                    option: "Original pitch"
                    option: "Median pitch"
                    option: "Fixed pitch (Hz)"
                real: "Flattening strength (percent)", string$ (refStrength)
                positive: "Fixed reference (Hz)", string$ (refHz)
                boolean: "Absolute quantization", absOn
                real: "Tonic (MIDI)", string$ (tonic)
                real: "F0 floor (Hz, 0 = automatic)", string$ (f0Lo)
                real: "F0 ceiling (Hz, 0 = automatic)", string$ (f0Hi)
        elsif .page = 3
            beginPause: "Edit 3: time"
                @descriptorMenu: "Duration from", dD
                @directionMenu: "Duration direction", dDir
                optionmenu: "Duration values", dMode
                    option: "Continuous"
                    option: "Levels"
                    option: "List of ratios"
                positive: "Largest factor (smallest = 1/x)", string$ (dRange)
                natural: "Levels", string$ (dLev)
                sentence: "Ratios", ratios$
                positive: "Curve (1 = linear)", string$ (dCurve)
                real: "Mapping strength", string$ (dStr)
                optionmenu: "Total duration", tMode
                    option: "Free (every voice its own)"
                    option: "Synchronized (common end)"
                positive: "Global duration factor", string$ (gStretch)
        elsif .page = 4
            beginPause: "Edit 4: gain, position, operations"
                @descriptorMenu: "Gain from", gD
                @directionMenu: "Gain direction", gDir
                real: "Gain range (dB, up and down)", string$ (gRange)
                @descriptorMenu: "Position from", sD
                @directionMenu: "Position direction", sDir
                real: "Position depth", string$ (sDepth)
                positive: "Gain and position ramp (ms)", string$ (ramp)
                optionmenu: "Inversion axis", axis
                    for .i to 4
                        option: axisName$# [.i]
                    endfor
                optionmenu: "Reordered values", policy
                    option: "Take their durations with them"
                    option: "Go to the cells that are there"
                @extraMenu: "Extra pitch operation", pX
                real: "Pitch N", string$ (pXn)
                @extraMenu: "Extra duration operation", dX
                real: "Duration N", string$ (dXn)
                optionmenu: "Extra operations in", xWho
                    option: "All voices"
                    option: "All but the first voice"
        elsif .page = 5
            beginPause: "Edit 5: realization, voices, output"
                optionmenu: "Realization", real
                    option: "Automatic"
                    option: "Periodic (PSOLA, keeps formants)"
                    option: "General"
                    option: "Smooth"
                    option: "Articulated"
                optionmenu: "Stereo source", stereoMode
                    option: "Average the channels"
                    option: "Keep two channels (not with PSOLA)"
                real: "Fragment length (ms, 0 = pitch grid)", string$ (fragMs)
                optionmenu: "Output", outMode
                    option: "Mono"
                    option: "Stereo"
                    option: "Four channels"
                    option: "Eight channels"
                integer: "Gain levels (0 = continuous)", string$ (gLev)
                integer: "Position levels (0 = continuous)", string$ (sLev)
                positive: "Gain and position curve", string$ (gsCurve)
                boolean: "Keep voices", keepVoices
                natural: "Random seed", string$ (seedValue)
                boolean: "Create symbolic event table", makeEvents
                boolean: "Play result", playResult
                natural: "Number of voices", string$ (nV)
                comment: "Next: one window for every voice."
        else
            .v = .page - 5
            beginPause: "Edit voice " + string$ (.v) + " of " + string$ (nV)
                optionmenu: "Material", vT# [.v]
                    option: "Transformed"
                    option: "The source as it is"
                optionmenu: "Pitch from", vPD# [.v]
                    option: "Main choice"
                    option: "Nothing (bypass)"
                    for .i to 7
                        option: descName$# [.i]
                    endfor
                @operationMenu: "Pitch operation", vPO# [.v]
                optionmenu: "Duration from", vDD# [.v]
                    option: "Main choice"
                    option: "Nothing (bypass)"
                    for .i to 7
                        option: descName$# [.i]
                    endfor
                @operationMenu: "Duration operation", vDO# [.v]
                @operationMenu: "Gain operation", vGO# [.v]
                optionmenu: "Interval system", vSc# [.v]
                    option: "Main choice"
                    for .i to 15
                        option: scaleName$# [.i]
                    endfor
                real: "Pitch grid (ms, 0 = main)", string$ (vPG# [.v])
                real: "Duration grid (ms, 0 = main)", string$ (vDG# [.v])
                real: "Transposition (st)", string$ (vOf# [.v])
                positive: "Temporal scale", string$ (vTS# [.v])
                real: "Entry delay (s)", string$ (vDl# [.v])
                optionmenu: "Playback", vPl# [.v]
                    for .i to 4
                        option: playName$# [.i]
                    endfor
                real: "Position (-1 to 1)", string$ (vPo# [.v])
        endif
        if .page = 1
            clicked = endPause: "Cancel", "Standards", "Next", "Run", 4, 1
            .next = 3
        else
            clicked = endPause: "Cancel", "Standards", "Back", "Next", "Run", 5, 1
            .next = 4
        endif
        if clicked = 1
            exitScript ()
        elsif clicked = 0
            # no window (batch use): go on with the values as they are
            .done = 1
        elsif clicked = 2
            @startValues
        else
            @takeOver: .page
            if clicked = .next
                .page += 1
                if .page > 5 + nV
                    .done = 1
                endif
            elsif clicked > .next
                .done = 1
            else
                .page -= 1
            endif
        endif
    until .done
endproc

procedure takeOver: .page
    if .page = 1
        pGrid = pitch_grid
        pSeg = pitch_segmentation
        dGrid = duration_grid
        dSeg = duration_segmentation
        aMin = shortest_event
        aMax = longest_event
        aHyst = hysteresis
        aThr = smallest_change
        aMerge = merge_equal_events
        smoothMs = smoothing
        silDb = silence_below_the_loud_parts
        loPc = lower_percentile
        hiPc = upper_percentile
        restMode = silent_cells
    elsif .page = 2
        pD = pitch_from - 1
        pDir = pitch_direction
        scaleNo = interval_system
        custom$ = custom_intervals$
        tMin = minimum_transposition
        tMax = maximum_transposition
        gTranspose = global_transposition
        pLev = levels
        pCurve = curve
        pStr = mapping_strength
        pQuant = quantization_strength
        degOff = degree_offset
        glide = glide_between_values
        refMode = pitch_reference
        refStrength = flattening_strength
        refHz = fixed_reference
        absOn = absolute_quantization
        tonic = tonic
        f0Lo = f0_floor
        f0Hi = f0_ceiling
    elsif .page = 3
        dD = duration_from - 1
        dDir = duration_direction
        dMode = duration_values
        dRange = largest_factor
        dLev = levels
        ratios$ = ratios$
        dCurve = curve
        dStr = mapping_strength
        tMode = total_duration
        gStretch = global_duration_factor
    elsif .page = 4
        gD = gain_from - 1
        gDir = gain_direction
        gRange = gain_range
        sD = position_from - 1
        sDir = position_direction
        sDepth = position_depth
        ramp = gain_and_position_ramp
        axis = inversion_axis
        policy = reordered_values
        pX = extra_pitch_operation
        pXn = pitch_N
        dX = extra_duration_operation
        dXn = duration_N
        xWho = extra_operations_in
    elsif .page = 5
        real = realization
        stereoMode = stereo_source
        fragMs = fragment_length
        outMode = output
        gLev = gain_levels
        sLev = position_levels
        gsCurve = gain_and_position_curve
        keepVoices = keep_voices
        seedValue = random_seed
        makeEvents = create_symbolic_event_table
        playResult = play_result
        nV = min (8, number_of_voices)
    else
        .v = .page - 5
        vT# [.v] = material
        vPD# [.v] = pitch_from
        vPO# [.v] = pitch_operation
        vDD# [.v] = duration_from
        vDO# [.v] = duration_operation
        vGO# [.v] = gain_operation
        vSc# [.v] = interval_system
        vPG# [.v] = pitch_grid
        vDG# [.v] = duration_grid
        vOf# [.v] = transposition
        vTS# [.v] = temporal_scale
        vDl# [.v] = entry_delay
        vPl# [.v] = playback
        if vPo# [.v] <> position
            posOwn = 1
        endif
        vPo# [.v] = position
    endif
endproc

# ------------------------------------------------------------------------------
# Limits and saved settings
# ------------------------------------------------------------------------------

procedure addWarning: .t$
    if index (warn$, .t$) = 0
        warn$ = warn$ + "  ! " + .t$ + newline$
        warnCount += 1
    endif
endproc

# Is .x allowed for parameter .p? .r = the allowed value next to it
procedure limit: .p, .x
    .r = .x
    if .x = undefined
        .r = max (parLo [.p], min (parHi [.p], 1))
    endif
    if parInt [.p]
        .r = round (.r)
    endif
    .r = max (parLo [.p], min (parHi [.p], .r))
endproc

procedure checkValues
    for iPar to nPar
        n$ = parName$ [iPar]
        if iPar <= nPlain
            @limit: iPar, 'n$'
            if limit.r <> 'n$'
                @addWarning: parText$ [iPar] + " " + string$ ('n$') + " changed to " + string$ (limit.r)
                'n$' = limit.r
            endif
        else
            for iVoice to nV
                @limit: iPar, 'n$' [iVoice]
                if limit.r <> 'n$' [iVoice]
                    @addWarning: "Voice " + string$ (iVoice) + ": " + parText$ [iPar] + " " + string$ ('n$' [iVoice]) + " changed to " + string$ (limit.r)
                    'n$' [iVoice] = limit.r
                endif
            endfor
        endif
    endfor
    if tMin > tMax
        .x = tMin
        tMin = tMax
        tMax = .x
        @addWarning: "Minimum and maximum transposition were exchanged"
    endif
    if aMax < 2 * aMin
        aMax = 2 * aMin
        @addWarning: "Longest event changed to " + string$ (aMax) + " ms, twice the shortest one"
    endif
    # at most 4000 cells in a grid
    .least = ceiling (1000 * source_dur / 4000)
    if pGrid < .least
        pGrid = .least
        @addWarning: "Pitch grid changed to " + string$ (pGrid) + " ms: at most 4000 cells"
    endif
    if dGrid < .least
        dGrid = .least
        @addWarning: "Duration grid changed to " + string$ (dGrid) + " ms: at most 4000 cells"
    endif
    aMin = max (aMin, .least)
    for .v to nV
        if vPG# [.v] > 0
            vPG# [.v] = max (vPG# [.v], .least, 10)
        endif
        if vDG# [.v] > 0
            vDG# [.v] = max (vDG# [.v], .least, 20)
        endif
    endfor
    if fragMs > 0
        fragMs = max (fragMs, .least, 40)
    endif

    @numberList: custom$, 0, 11.9999
    if numberList.n = 0
        exitScript: "Custom intervals: please give numbers from 0 to 11.99 (semitones within one octave), for example 0 1 5 6 7 11."
    endif
    customScale# = numberList.v#
    @numberList: ratios$, 0.1, 10
    if numberList.n < 2
        exitScript: "Ratios: please give at least two numbers from 0.1 to 10, for example 0.5 0.8 1 1.25 2."
    endif
    ratio# = numberList.v#
    # neutral = the ratio nearest to 1
    ratioOne = 1
    for .i to size (ratio#)
        if abs (ln (ratio# [.i])) < abs (ln (ratio# [ratioOne]))
            ratioOne = .i
        endif
    endfor
    if dMode = 3 and dD > 0 and abs (ratio# [ratioOne] - 1) > 0.001
        @addWarning: "The list of ratios has no 1: rests and neutral cells keep the factor 1 all the same"
    endif
    if dMode = 2 and dLev mod 2 = 0
        dLev += 1
        @addWarning: "Duration levels changed to " + string$ (dLev) + ": an odd number has the neutral factor 1 in the middle"
    endif
endproc

# Numbers in a text, sorted, without doubles; others are left out
procedure numberList: .t$, .lo, .hi
    .s$ = replace_regex$ (.t$, "[,;]", " ", 0)
    .w# = zero# (200)
    .n = 0
    .s$ = replace_regex$ (.s$, "^\s+", "", 0)
    while .s$ <> "" and .n < 200
        .k = index (.s$, " ")
        if .k = 0
            .a$ = .s$
            .s$ = ""
        else
            .a$ = left$ (.s$, .k - 1)
            .s$ = replace_regex$ (mid$ (.s$, .k + 1, length (.s$)), "^\s+", "", 0)
        endif
        .x = number (.a$)
        if .x = undefined
            @addWarning: "Not a number and left out: " + .a$
        elsif .x < .lo or .x > .hi
            @addWarning: "Out of range and left out: " + .a$
        else
            .n += 1
            .w# [.n] = .x
        endif
    endwhile
    if .n > 0
        .u# = zero# (.n)
        for .i to .n
            .u# [.i] = .w# [.i]
        endfor
        .u# = sort# (.u#)
        .m = 1
        for .i from 2 to .n
            if .u# [.i] > .u# [.m] + 1e-6
                .m += 1
                .u# [.m] = .u# [.i]
            endif
        endfor
        .v# = zero# (.m)
        for .i to .m
            .v# [.i] = .u# [.i]
        endfor
        .n = .m
    endif
endproc

# A text file, one line for each value: name, tab, value.
procedure settingsPlace
    settingsFile$ = preferencesDirectory$ + "/Morphological_Transformation_Lab_settings.txt"
endproc

procedure saveSettings
    @settingsPlace
    .t$ = "Morphological Transformation Lab settings" + tab$ + "1" + newline$
    for iPar to nPar
        n$ = parName$ [iPar]
        if iPar <= nPlain
            .t$ = .t$ + n$ + tab$ + string$ ('n$') + newline$
        else
            .t$ = .t$ + n$
            for iVoice to 8
                .t$ = .t$ + tab$ + string$ ('n$' [iVoice])
            endfor
            .t$ = .t$ + newline$
        endif
    endfor
    .t$ = .t$ + "custom" + tab$ + custom$ + newline$ + "ratios" + tab$ + ratios$ + newline$
    @mayWrite
    if mayWrite.ok
        nocheck writeFile: settingsFile$, .t$
    endif
    .ok = 0
    if fileReadable (settingsFile$)
        .now$ = readFile$ (settingsFile$)
        .ok = .now$ = .t$
    endif
    if .ok
        savedNote$ = "Settings saved in " + settingsFile$
    else
        @addWarning: "The settings could not be saved in " + settingsFile$
    endif
endproc

# Praat 7 asks before a script may write files.
procedure mayWrite
    .ok = 1
    if praatVersion >= 7000
        nocheck askForTrust ()
    endif
endproc

procedure forgetSettings
    @settingsPlace
    if fileReadable (settingsFile$)
        @mayWrite
        nocheck deleteFile: settingsFile$
        if fileReadable (settingsFile$)
            @addWarning: "The saved settings could not be deleted: " + settingsFile$
        else
            savedNote$ = "Saved settings deleted; values of the preset and the form"
        endif
    else
        savedNote$ = "There were no saved settings; values of the preset and the form"
    endif
endproc

# Every value is checked. A missing, unreadable or outdated line keeps the value
# of the preset and is reported.
procedure loadSettings
    @settingsPlace
    if not fileReadable (settingsFile$)
        @addWarning: "There are no saved settings yet: values of the preset are used"
    else
        .id = Read Strings from raw text file: settingsFile$
        .n = Get number of strings
        .first$ = Get string: 1
        if index (.first$, "Morphological Transformation Lab settings") <> 1
            @addWarning: "The settings file is not one of this script: values of the preset are used"
        else
            .bad = 0
            .got = 0
            for iPar to nPar
                n$ = parName$ [iPar]
                @settingLine: .id, .n, n$
                .rest$ = settingLine.r$
                if .rest$ = "" and (n$ = "gTranspose" or n$ = "seedValue" or n$ = "makeEvents" or n$ = "playResult")
                    # New in v0.1.3: old files retain the defaults for these keys.
                else
                .count = if iPar <= nPlain then 1 else 8 fi
                for iVoice to .count
                    .k = index (.rest$, tab$)
                    .a$ = if .k > 0 then left$ (.rest$, .k - 1) else .rest$ fi
                    .rest$ = if .k > 0 then mid$ (.rest$, .k + 1, length (.rest$)) else "" fi
                    .x = number (.a$)
                    @limit: iPar, .x
                    if .x = undefined or limit.r <> .x
                        .bad += 1
                    else
                        .got += 1
                        if iPar <= nPlain
                            'n$' = .x
                        else
                            'n$' [iVoice] = .x
                        endif
                    endif
                endfor
                endif
            endfor
            @settingLine: .id, .n, "custom"
            if settingLine.r$ <> ""
                custom$ = settingLine.r$
            endif
            @settingLine: .id, .n, "ratios"
            if settingLine.r$ <> ""
                ratios$ = settingLine.r$
            endif
            savedNote$ = "Saved settings read (" + string$ (.got) + " values)"
            presetName$ = "Saved settings"
            if .bad > 0
                @addWarning: string$ (.bad) + " saved values were missing or not valid: there the values of the preset are used"
            endif
        endif
        removeObject: .id
        selectObject: source_id
    endif
endproc

procedure settingLine: .id, .n, .name$
    .r$ = ""
    selectObject: .id
    for .i from 2 to .n
        .s$ = Get string: .i
        if index (.s$, .name$ + tab$) = 1
            .r$ = mid$ (.s$, length (.name$) + 2, length (.s$))
        endif
    endfor
endproc

# ==============================================================================
# LAYER 1: ANALYSIS
# ==============================================================================

procedure openSource
    source_id = selected ("Sound")
    source_name$ = selected$ ("Sound")
    nChan = Get number of channels
    fs = Get sampling frequency
    srcN = Get number of samples
    source_dur = srcN / fs
    source_t0 = Get start time
    .peak = Get absolute extremum: 0, 0, "None"
    if .peak = undefined
        exitScript: "The Sound contains undefined samples."
    elsif .peak < 1e-7
        exitScript: "The selected Sound is silent."
    elsif source_dur < 0.1
        exitScript: "The Sound must be at least 0.1 s long."
    endif
    source_peak = .peak
endproc

procedure analyse
    dt = 0.01
    # stands for "no value" in a Matrix
    noValue = -1e6
    nF = floor (source_dur / dt) + 1
    # mono_id: what is analysed. work_id: what is heard.
    how$ = "mono"
    if nChan = 1
        mono_id = Copy: "mono"
    else
        .rms = Get root-mean-square: 0, 0
        mono_id = Convert to mono
        .m = Get root-mean-square: 0, 0
        how$ = string$ (nChan) + " channels, averaged"
        if .m < 0.5 * .rms
            removeObject: mono_id
            .best = 0
            for .c to nChan
                selectObject: source_id
                .one = Extract one channel: .c
                .r = Get root-mean-square: 0, 0
                if .r > .best
                    .best = .r
                    .which = .c
                endif
                removeObject: .one
            endfor
            selectObject: source_id
            mono_id = Extract one channel: .which
            how$ = string$ (nChan) + " channels that cancel each other, so only channel " + string$ (.which) + " is used"
        endif
    endif
    selectObject: mono_id
    Scale times to: 0, source_dur
    Rename: "mono"
    work_id = mono_id
    workC = 1
    if nChan = 2 and stereoMode = 2
        selectObject: source_id
        work_id = Copy: "work"
        Scale times to: 0, source_dur
        workC = 2
        how$ = "two channels, kept; analysis of their average"
        if outMode > 2
            @addWarning: "Two kept channels are only possible with Mono or Stereo output: the channels are averaged"
            removeObject: work_id
            work_id = mono_id
            workC = 1
            how$ = "2 channels, averaged"
        endif
    elsif nChan > 2 and stereoMode = 2
        @addWarning: "Only two channels can be kept: the " + string$ (nChan) + " channels are averaged"
    endif
    selectObject: mono_id
    source_rms = Get root-mean-square: 0, 0

    have# = zero# (7)
    dLo# = zero# (7)
    dHi# = zero# (7)
    flat# = zero# (7)
    count# = zero# (7)
    framesDone = 0

    # Which frames are silent? Relative to the loud parts of this recording.
    selectObject: mono_id
    .int = To Intensity: 75, dt, "yes"
    .x1 = Get time from frame number: 1
    .nx = Get number of frames
    .x2 = Get time from frame number: .nx
    raw = Create simple Matrix: "intensity", 1, nF, "max (-200, object (" + string$ (.int) + ", min (max ((col - 1) * dt, " + string$ (.x1) + "), " + string$ (.x2) + ")))"
    removeObject: .int
    db# = Get all values in row: 1
    @percentile: db#, 95
    .p95 = percentile.r
    @percentile: db#, 100
    .ref = max (.p95, percentile.r - 25)
    loud# = zero# (nF)
    nLoud = 0
    for .i to nF
        if db# [.i] > .ref - silDb
            loud# [.i] = 1
            nLoud += 1
        endif
    endfor
    @keep: 1, raw, 6

    f0Median = undefined
    refActive = 0
    refTarget = undefined
    refCount = 0
    voicedShare = 0
    harmMedian = undefined
endproc

# Store descriptor .d: .m = a Matrix of 1 row with noValue where there is no
# value. Silent frames never count. Smoothing only over frames that have a value.
# The range is set by percentiles, and never narrower than .least, so that a
# descriptor that hardly changes gives hardly any transformation.
procedure keep: .d, .m, .least
    selectObject: .m
    .v# = Get all values in row: 1
    .has# = zero# (nF)
    .n = 0
    for .i to nF
        if loud# [.i] and .v# [.i] <> undefined and .v# [.i] > noValue / 2
            .has# [.i] = 1
            .n += 1
        endif
    endfor
    .ok = Create simple Matrix: "ok", 1, nF, "0"
    for .i to nF
        if .has# [.i]
            Set value: 1, .i, 1
        endif
    endfor
    selectObject: .m
    Formula: "if object [" + string$ (.ok) + ", 1, col] = 0 then 0 else self fi"
    .sd = smoothMs / 1000 / dt
    if .sd >= 0.3
        .k = ceiling (3 * .sd)
        .num = Create simple Matrix: "num", 1, nF, "0"
        .den = Create simple Matrix: "den", 1, nF, "0"
        for .j from -.k to .k
            .g$ = string$ (exp (-0.5 * (.j / .sd) ^ 2))
            .c$ = ", 1, col + " + string$ (.j) + "]"
            selectObject: .num
            Formula: "self + " + .g$ + " * object [" + string$ (.m) + .c$
            selectObject: .den
            Formula: "self + " + .g$ + " * object [" + string$ (.ok) + .c$
        endfor
        selectObject: .m
        Formula: "object [" + string$ (.num) + ", 1, col] / max (1e-9, object [" + string$ (.den) + ", 1, col])"
        removeObject: .num, .den
        selectObject: .m
    endif
    .v# = Get all values in row: 1
    removeObject: .ok, .m
    .lo = 0
    .hi = 1
    if .n > 0
        .u# = zero# (.n)
        .j = 0
        for .i to nF
            if .has# [.i]
                .j += 1
                .u# [.j] = .v# [.i]
            else
                .v# [.i] = undefined
            endif
        endfor
        @percentile: .u#, loPc
        .lo = percentile.r
        @percentile: .u#, hiPc
        .hi = percentile.r
        @percentile: .u#, 50
        .mid = percentile.r
        if .hi - .lo < .least
            flat# [.d] = 1
            # around the median, which then is neutral
            .lo = .mid - .least / 2
            .hi = .mid + .least / 2
        endif
    else
        for .i to nF
            .v# [.i] = undefined
        endfor
    endif
    dLo# [.d] = .lo
    dHi# [.d] = .hi
    have# [.d] = 1
    count# [.d] = .n
    if .d = 1
        d1# = .v#
    elsif .d = 2
        d2# = .v#
    elsif .d = 3
        d3# = .v#
    elsif .d = 4
        d4# = .v#
    elsif .d = 5
        d5# = .v#
    elsif .d = 6
        d6# = .v#
    else
        d7# = .v#
    endif
endproc

# The values of descriptor .d, one for every 10 ms; analysed at the first use
procedure descriptor: .d
    if have# [.d] = 0
        if .d = 2
            @fundamental
        elsif .d = 5
            @harmonicity
        else
            @spectral
            .m = Create simple Matrix: "d", 1, nF, "0"
            if .d = 3
                .v# = frames.cen#
                .least = 3
            elsif .d = 4
                .v# = frames.spr#
                .least = 3
            elsif .d = 6
                # no value where the frame before was silent or where one of the two
                # windows reaches over an end of the recording: that is no change of
                # shape
                .v# = frames.flux#
                .v# [1] = noValue
                for .i from 2 to nF
                    if loud# [.i - 1] = 0 or (.i - 2) * dt < frames.half or (.i - 1) * dt + frames.half > source_dur
                        .v# [.i] = noValue
                    endif
                endfor
                # steady noise alone moves by 0.03
                .least = 0.05
            else
                .v# = density#
                .least = 1.5
            endif
            for .i to nF
                Set value: 1, .i, .v# [.i]
            endfor
            @keep: .d, .m, .least
        endif
    endif
    if .d = 1
        .v# = d1#
    elsif .d = 2
        .v# = d2#
    elsif .d = 3
        .v# = d3#
    elsif .d = 4
        .v# = d4#
    elsif .d = 5
        .v# = d5#
    elsif .d = 6
        .v# = d6#
    else
        .v# = d7#
    endif
endproc

# F0 with limits that suit the recording: a first look at 60 to 1600 Hz, then
# from 0.6 times the lower to 2 times the upper quartile.
procedure pitchLimits
    if f0Lo > 0
        .lo = f0Lo
    else
        .lo = 60
    endif
    .hi = if f0Hi > 0 then f0Hi else min (1600, 0.45 * fs) fi
    .lo = max (.lo, 3.2 / source_dur)
    if .hi < 1.5 * .lo
        .hi = min (0.45 * fs, 2 * .lo)
    endif
    if f0Lo = 0 or f0Hi = 0
        selectObject: mono_id
        .p = noprogress To Pitch (ac): dt, .lo, 15, "no", 0.03, 0.45, 0.01, 0.35, 0.14, .hi
        .n = Count voiced frames
        if .n > 5
            .q1 = Get quantile: 0, 0, 0.25, "Hertz"
            .q3 = Get quantile: 0, 0, 0.75, "Hertz"
            if f0Lo = 0
                .lo = max (.lo, 0.6 * .q1)
            endif
            if f0Hi = 0
                .hi = min (.hi, max (1.5 * .lo, 2 * .q3))
            endif
        endif
        removeObject: .p
    endif
    pFloor = .lo
    pCeiling = .hi
endproc

procedure fundamental
    @pitchLimits
    selectObject: mono_id
    .p = noprogress To Pitch (ac): dt, pFloor, 15, "no", 0.03, 0.45, 0.01, 0.35, 0.14, pCeiling
    .x1 = Get time from frame number: 1
    .m = To Matrix
    .r = Create simple Matrix: "f0", 1, nF, "object [" + string$ (.m) + ", 1, round (((col - 1) * dt - " + string$ (.x1) + ") / dt) + 1]"
    .f# = Get all values in row: 1
    # Unbridged, unsmoothed F0 in source coordinates, for pitch-reference correction.
    # No correction on frames with no measured fundamental or below the silence threshold.
    if refMode > 1 and refStrength > 0
        refF0# = zero# (nF)
        for .i to nF
            if loud# [.i] and .f# [.i] <> undefined and .f# [.i] > 0
                refF0# [.i] = .f# [.i]
            endif
        endfor
    endif
    .voiced = 0
    .last = 0
    for .i to nF
        if .f# [.i] > 0
            .s = 12 * ln (.f# [.i] / 100) / ln (2)
            Set value: 1, .i, .s
            # a gap of at most 80 ms is bridged, a longer one stays empty
            if .last > 0 and .i - .last > 1 and .i - .last <= 9
                for .j from .last + 1 to .i - 1
                    Set value: 1, .j, .sLast + (.s - .sLast) * (.j - .last) / (.i - .last)
                endfor
            endif
            .last = .i
            .sLast = .s
            .voiced += loud# [.i]
        else
            Set value: 1, .i, noValue
        endif
    endfor
    voicedShare = .voiced / max (1, nLoud)
    selectObject: .p
    f0Median = Get quantile: 0, 0, 0.5, "Hertz"
    removeObject: .p, .m
    @keep: 2, .r, 2
endproc

procedure harmonicity
    .fl = max (75, 1.05 * 3 / source_dur)
    selectObject: mono_id
    .h = noprogress To Harmonicity (cc): dt, .fl, 0.1, 1
    .x1 = Get time from frame number: 1
    .nx = Get number of frames
    .m = To Matrix
    # frames without any period count as -10 dB
    .r = Create simple Matrix: "h", 1, nF, "max (-10, object [" + string$ (.m) + ", 1, max (1, min (" + string$ (.nx) + ", round (((col - 1) * dt - " + string$ (.x1) + ") / dt) + 1))])"
    removeObject: .h, .m
    @keep: 5, .r, 4
endproc

procedure spectral
    if framesDone = 0
        @frames: mono_id, nF
        framesDone = 1
        @onsets
    endif
endproc

# Onsets: the level of a frame of 23 ms rises by 6 dB or more within 20 ms, more
# than it does within 60 ms around. Density: onsets per second around a moment.
procedure onsets
    .rise# = zero# (nF)
    for .i from 1 to nF
        .old = if .i > 2 then frames.env# [.i - 2] else 0 fi
        if loud# [.i]
            .rise# [.i] = min (60, 20 * log10 (max (1e-9, frames.env# [.i]) / max (1e-7, .old)))
        endif
    endfor
    nOnset = 0
    onset# = zero# (nF)
    .last = -10
    for .i to nF
        if .rise# [.i] >= 6 and .i - .last > 6
            .top = 1
            for .j from max (1, .i - 3) to min (nF, .i + 3)
                if .rise# [.j] > .rise# [.i] or (.j < .i and .rise# [.j] = .rise# [.i])
                    .top = 0
                endif
            endfor
            if .top
                nOnset += 1
                onset# [nOnset] = max (0, (.i - 1.5) * dt)
                .last = .i
            endif
        endif
    endfor
    .m = Create simple Matrix: "density", 1, nF, "0"
    .sd = min (0.4, source_dur / 4)
    for .i to nOnset
        .a = max (1, floor ((onset# [.i] - 4 * .sd) / dt))
        Formula: "self + exp (-0.5 * (((col - 1) * dt - " + string$ (onset# [.i]) + ") / " + string$ (.sd) + ") ^ 2) / " + string$ (.sd * sqrt (2 * pi))
    endfor
    density# = Get all values in row: 1
    removeObject: .m
endproc

# Descriptors of the frames at 0, 10, 20 ... ms of a Sound that starts at 0:
#   .env#  level   .cen#  centroid   .spr#  spread (both in st re 1 kHz)
#   .flux#  change of spectral shape since the last frame: half the sum of the
#           absolute differences of the two amplitude spectra, each divided by its
#           own sum. 0 = the same shape, 1 = nothing in common. A mere change of
#           level gives 0.
# Hann window of 23 ms. Long Sounds are analysed in blocks.
procedure frames: .snd, .n
    .env# = zero# (.n)
    .cen# = zero# (.n)
    .spr# = zero# (.n)
    .flux# = zero# (.n)
    .half = 512 / 44100
    .done = 0
    while .done < .n
        .a = max (0, .done - 1)
        .z = min (.n, .done + 2000) - 1
        selectObject: .snd
        .part = Extract part: .a * dt - .half - 0.1 * dt, .z * dt + .half + 0.1 * dt, "rectangular", 1, "yes"
        .sg = To Spectrogram: 2 * .half * 1.00001, fs / 2, dt, 43, "Hanning (sine-squared)"
        .mt = To Matrix
        .nb = Get number of rows
        .nx = Get number of columns
        .y1 = Get y of row: 1
        .dy = Get row distance
        .hz# = zero# (.nb)
        .hz2# = zero# (.nb)
        for .k to .nb
            .hz# [.k] = .y1 + (.k - 1) * .dy
            .hz2# [.k] = .hz# [.k] ^ 2
        endfor
        Formula: "sqrt (max (0, self))"
        .m## = Get all values
        .sum# = columnSums# (.m##)
        .w# = mul# (.hz#, .m##)
        .w2# = mul# (.hz2#, .m##)
        # every spectrum is divided by its sum first, so that only its shape counts
        .one = Create simple Matrix: "one", 1, .nx, "0"
        for .c to .nx
            Set value: 1, .c, 1 / (.sum# [.c] + 1e-12)
        endfor
        selectObject: .mt
        .fl = Copy: "flux"
        .m$ = "object [" + string$ (.mt) + ", row, col"
        .s$ = "object [" + string$ (.one) + ", 1, col"
        Formula: "if col = 1 then 0 else abs (" + .m$ + "] * " + .s$ + "] - " + .m$ + " - 1] * " + .s$ + " - 1]) / 2 fi"
        .d## = Get all values
        .f# = columnSums# (.d##)
        selectObject: .mt
        Formula: "self ^ 2"
        .q## = Get all values
        .q# = columnSums# (.q##)
        removeObject: .part, .sg, .mt, .fl, .one
        for .i from .done to .z
            .c = .i - .a + 1
            if .c <= .nx
                .env# [.i + 1] = sqrt (0.75 * .q# [.c] * .dy * 2 / fs)
                .s = .sum# [.c] + 1e-12
                .x = max (20, .w# [.c] / .s)
                .cen# [.i + 1] = 12 * ln (.x / 1000) / ln (2)
                .x = sqrt (max (400, .w2# [.c] / .s - .x ^ 2))
                .spr# [.i + 1] = 12 * ln (.x / 1000) / ln (2)
                .flux# [.i + 1] = .f# [.c]
            endif
        endfor
        .done = .z + 1
    endwhile
endproc

# .p between 0 and 100, linear between the sorted values
procedure percentile: .v#, .p
    .s# = sort# (.v#)
    .x = 1 + (size (.s#) - 1) * .p / 100
    .i = floor (.x)
    .r = .s# [.i]
    if .i < size (.s#)
        .r += (.x - .i) * (.s# [.i + 1] - .r)
    endif
endproc

# ==============================================================================
# LAYER 2: FROM THE DESCRIPTOR TO CELLS WITH SYMBOLS
# ==============================================================================

# All cells of all grids lie in one store: cell .i of grid .k is number
# gFrom [.k] + .i. bRaw# = mean of the descriptor, bVal# = the same between
# -1 (lower percentile) and 1 (upper percentile), undefined = rest.
# A grid that has been made already is used again.
procedure grid: .d, .seg, .ms, .lev
    .g = .ms / 1000
    .key$ = string$ (.d) + "|" + string$ (.seg) + "|" + if .seg = 1 then string$ (.ms) else string$ (.lev) fi
    .k = 0
    for .i to nGrid
        if gKey$ [.i] = .key$
            .k = .i
        endif
    endfor
    if .k = 0
        @descriptor: .d
        nGrid += 1
        .k = nGrid
        gKey$ [.k] = .key$
        gFrom [.k] = nBank
        # sums, to get the mean of any stretch of frames at once
        gLo = dLo# [.d]
        gHi = dHi# [.d]
        gSum# = zero# (nF + 1)
        gCnt# = zero# (nF + 1)
        gLoud# = zero# (nF + 1)
        for .i to nF
            gSum# [.i + 1] = gSum# [.i]
            gCnt# [.i + 1] = gCnt# [.i]
            gLoud# [.i + 1] = gLoud# [.i] + loud# [.i]
            if descriptor.v# [.i] <> undefined
                gSum# [.i + 1] = gSum# [.i] + descriptor.v# [.i]
                gCnt# [.i + 1] = gCnt# [.i] + 1
            endif
        endfor
        if .seg = 1
            .n = max (1, ceiling (source_dur / .g - 1e-6))
            if .n > 1 and source_dur - (.n - 1) * .g < 0.01
                .n -= 1
            endif
            for .i to .n
                .a = (.i - 1) * .g
                .b = if .i = .n then source_dur else .i * .g fi
                @bankCell: .a, .b
            endfor
        else
            @adaptive: .lev
        endif
        gN [.k] = nBank - gFrom [.k]
    endif
endproc

# The mean of the descriptor from .a to .b. A cell sounds if a third of its
# frames, or the frame in its middle, has a value.
procedure bankCell: .a, .b
    .i1 = min (nF, ceiling (.a / dt - 1e-6) + 1)
    .i2 = min (nF, ceiling (.b / dt - 1e-6))
    if .i2 < .i1
        .i1 = min (nF, round ((.a + .b) / 2 / dt) + 1)
        .i2 = .i1
    endif
    .c = gCnt# [.i2 + 1] - gCnt# [.i1]
    nBank += 1
    if nBank > size (bAt#)
        exitScript: "Too many cells. Please choose a coarser grid."
    endif
    bAt# [nBank] = .a
    bDur# [nBank] = .b - .a
    bRaw# [nBank] = undefined
    bVal# [nBank] = undefined
    if .c > 0 and .c >= (.i2 - .i1 + 1) / 3
        bRaw# [nBank] = (gSum# [.i2 + 1] - gSum# [.i1]) / .c
        bVal# [nBank] = min (1, max (-1, 2 * (bRaw# [nBank] - gLo) / (gHi - gLo) - 1))
    elsif restMode = 2 and gLoud# [.i2 + 1] - gLoud# [.i1] < (.i2 - .i1 + 1) / 3
        bVal# [nBank] = -1
    endif
endproc

# Events that follow the contour. The value -1 to 1 has .lev levels. A new event
# begins when the contour has left its level by more than the hysteresis (part of
# a step) and by at least the smallest change; also where sound and rest meet.
# No event is shorter than aMin or longer than aMax (rests may be longer).
procedure adaptive: .lev
    .step = 2 / max (1, .lev - 1)
    .min = max (1, round (aMin / 1000 / dt))
    .max = max (.min + 1, round (aMax / 1000 / dt))
    .cut# = zero# (nF + 1)
    .nCut = 1
    .from = 1
    .was = undefined
    for .i to nF
        .x = descriptor.v# [.i]
        if .x <> undefined
            .x = min (1, max (-1, 2 * (.x - gLo) / (gHi - gLo) - 1))
        endif
        .new = 0
        if .i = 1
            .was = .x
        elsif .was = undefined or .x = undefined
            .new = (.was = undefined) <> (.x = undefined)
        else
            .c = -1 + .step * round ((.was + 1) / .step)
            .new = abs (.x - .c) > (0.5 + aHyst) * .step and abs (.x - .was) >= aThr
        endif
        if .new and .i - .from >= .min
            .nCut += 1
            .cut# [.nCut] = .i - 1
            .from = .i
            .was = .x
        elsif .i - .from >= .max and .was <> undefined
            .nCut += 1
            .cut# [.nCut] = .i - 1
            .from = .i
            .was = .x
        elsif .was = undefined and .x <> undefined and .i - .from < .min
            .was = .x
        endif
    endfor
    if .nCut > 1 and source_dur - .cut# [.nCut] * dt < aMin / 1000
        .nCut -= 1
    endif
    .first = nBank
    for .j to .nCut
        .b = if .j = .nCut then source_dur else .cut# [.j + 1] * dt fi
        @bankCell: .cut# [.j] * dt, .b
        if aMerge and nBank > .first + 1
            # the same symbol as the event before? Then they are one, unless too long
            .p = nBank - 1
            .same = 0
            if (bVal# [.p] = undefined) = (bVal# [nBank] = undefined)
                if bVal# [.p] = undefined
                    .same = 1
                elsif bDur# [.p] + bDur# [nBank] <= aMax / 1000
                    .same = round ((bVal# [.p] + 1) / .step) = round ((bVal# [nBank] + 1) / .step)
                endif
            endif
            if .same
                .a = bAt# [.p]
                nBank -= 2
                @bankCell: .a, .b
            endif
        endif
    endfor
endproc

# ==============================================================================
# LAYER 3: SYMBOLIC OPERATIONS
# ==============================================================================

# The same half away from zero, so that a contour and its inversion are exact
# mirrors
procedure rnd: .x
    .r = if .x < 0 then -floor (0.5 - .x) else floor (0.5 + .x) fi
endproc

# From grid .k to a sequence of events with symbols.
#   .v (-1 to 1) goes through direction, curve, levels and strength to a symbol
#   between .bot and .top. If .bot < 0 < .top, 0 stays 0 (neutral), so the middle
#   of the contour is neutral; otherwise the contour fills the range from .bot to
#   .top. .cont = 1: symbols are not rounded.
# Result: .n events, .at# .dur# in source time, .sym# symbol, .x# the same before
# rounding, .was# symbol before the operations, .org# number of the cell in the
# store that the value comes from, .rest#.
#
#   P    the sequence as it is
#   I    symbol = 2 * axis - symbol. Axis: 0, or the median of the sounding events
#   R    the last event comes first. The sound itself is not reversed.
#   RI   both
# Rests stay rests and are not inverted.
#
# Reordered values either take their durations with them (rests too): the borders
# of the events move, as in a retrograde of a score. Or the cells stay where they
# are and only the values of sounding events change places.
# Order: first P/I/R/RI, then the extra operation.
procedure sequence: .k, .bot, .top, .cont, .lev, .dir, .curve, .str, .op, .med, .extra, .num
    .m = gN [.k]
    .f = gFrom [.k]
    .s0# = zero# (.m)
    .x0# = zero# (.m)
    .r0# = zero# (.m)
    .two = .bot < 0 and .top > 0
    for .i to .m
        .v = bVal# [.f + .i]
        if .v = undefined
            .r0# [.i] = 1
        else
            if .curve <> 1
                .v = if .v < 0 then -((-.v) ^ .curve) else .v ^ .curve fi
            endif
            if .dir = 2
                .v = -.v
            endif
            if .lev > 1
                .v = 2 * round ((.v + 1) / 2 * (.lev - 1)) / (.lev - 1) - 1
            endif
            if .two
                .c = if .v < 0 then -.v * .bot else .v * .top fi
            else
                .c = .bot + (.v + 1) / 2 * (.top - .bot)
            endif
            .c = .c * .str
            .x0# [.i] = .c
            .s0# [.i] = .c
            if .cont = 0
                @rnd: .c
                .s0# [.i] = rnd.r
            endif
        endif
    endfor
    .was0# = .s0#
    .axis = 0
    .axisX = 0
    if .op = 2 or .op = 4
        if .med
            @medianOf: .s0#, .r0#, .m
            .axis = medianOf.r
            @medianOf: .x0#, .r0#, .m
            .axisX = medianOf.r
        endif
        for .i to .m
            if .r0# [.i] = 0
                .s0# [.i] = 2 * .axis - .s0# [.i]
                .x0# [.i] = 2 * .axisX - .x0# [.i]
            endif
        endfor
    endif

    # the events that take part, then their new order
    .e# = zero# (.m)
    .ne = 0
    for .i to .m
        if policy = 1 or .r0# [.i] = 0
            .ne += 1
            .e# [.ne] = .i
        endif
    endfor
    .simple = .op <= 2 and (.extra <= 2 or .extra = 10)
    if .simple or .ne = 0
        .n = .m
        .at# = zero# (.n)
        .dur# = zero# (.n)
        .org# = zero# (.n)
        for .i to .n
            .at# [.i] = bAt# [.f + .i]
            .dur# [.i] = bDur# [.f + .i]
            .org# [.i] = .i
        endfor
    else
        @order: .ne, .op >= 3, .extra, .num
        if policy = 2
            .n = .m
            .at# = zero# (.n)
            .dur# = zero# (.n)
            .org# = zero# (.n)
            .j = 0
            for .i to .n
                .at# [.i] = bAt# [.f + .i]
                .dur# [.i] = bDur# [.f + .i]
                .org# [.i] = .i
                if .r0# [.i] = 0
                    .j += 1
                    .org# [.i] = .e# [order.o# [(.j - 1) mod order.n + 1]]
                endif
            endfor
        else
            # lay the events out until the recording is full
            for .pass to 2
                .t = 0
                .j = 0
                while .t < source_dur - 1e-6
                    .i = .e# [order.o# [.j mod order.n + 1]]
                    .j += 1
                    .len = min (bDur# [.f + .i], source_dur - .t)
                    if .pass = 2
                        .at# [.j] = .t
                        .dur# [.j] = .len
                        .org# [.j] = .i
                    endif
                    .t += .len
                endwhile
                if .pass = 1
                    .n = .j
                    .at# = zero# (.n)
                    .dur# = zero# (.n)
                    .org# = zero# (.n)
                endif
            endfor
        endif
    endif

    .sym# = zero# (.n)
    .x# = zero# (.n)
    .was# = zero# (.n)
    .rest# = zero# (.n)
    for .i to .n
        .o = .org# [.i]
        .org# [.i] = .f + .o
        .rest# [.i] = .r0# [.o]
        .was# [.i] = .was0# [.o]
        if .r0# [.o] = 0
            .sym# [.i] = .s0# [.o]
            .x# [.i] = .x0# [.o]
            if .extra = 2
                .sym# [.i] = .sym# [.i] + if .cont then .num else round (.num) fi
                .x# [.i] = .x# [.i] + if .cont then .num else round (.num) fi
            elsif .extra = 10
                .x# [.i] = .x# [.i] * .num
                .sym# [.i] = .sym# [.i] * .num
                if .cont = 0
                    @rnd: .sym# [.i]
                    .sym# [.i] = rnd.r
                endif
            endif
        endif
    endfor
endproc

# One neutral event as long as the recording
procedure noSequence
    .n = 1
    .at# = zero# (1)
    .dur# = zero# (1)
    .dur# [1] = source_dur
endproc

procedure medianOf: .v#, .skip#, .m
    .r = 0
    .c = .m - sum (.skip#)
    if .c > 0
        .w# = zero# (.c)
        .j = 0
        for .i to .m
            if .skip# [.i] = 0
                .j += 1
                .w# [.j] = .v# [.i]
            endif
        endfor
        @percentile: .w#, 50
        .r = percentile.r
    endif
endproc

# New order of .ne events: .o# [1 ... .n]; read again from the start if the
# recording is longer.
procedure order: .ne, .back, .extra, .num
    .b# = zero# (.ne)
    for .i to .ne
        .b# [.i] = if .back then .ne + 1 - .i else .i fi
    endfor
    .n = .ne
    .o# = .b#
    .k = max (1, round (abs (.num)))
    if .extra = 3
        # rotate: 3 = begin with the fourth event, -3 = begin with the last three
        for .i to .ne
            .o# [.i] = .b# [(.i - 1 + round (.num)) mod .ne + 1]
        endfor
    elsif .extra = 4
        # permute
        for .i to .ne - 1
            @chance
            .j = .i + floor (chance.r * (.ne - .i + 1))
            .x = .o# [.i]
            .o# [.i] = .o# [.j]
            .o# [.j] = .x
        endfor
    elsif .extra = 5
        # block retrograde: the order of the blocks stays
        for .i to .ne
            .a = floor ((.i - 1) / .k) * .k
            .z = min (.ne, .a + .k)
            .o# [.i] = .b# [.a + .z - .i + 1]
        endfor
    elsif .extra = 6
        # repeat the first events
        .n = min (.ne, .k)
    elsif .extra = 7
        # mirror
        for .i to .ne
            .o# [.i] = .b# [min (.i, .ne + 1 - .i)]
        endfor
    elsif .extra = 8
        # augment: every value for .k events
        for .i to .ne
            .o# [.i] = .b# [floor ((.i - 1) / .k) + 1]
        endfor
    elsif .extra = 9
        # diminish: every .k-th value, the shortened sequence .k times
        .n = ceiling (.ne / .k)
        for .i to .n
            .o# [.i] = .b# [(.i - 1) * .k + 1]
        endfor
    endif
endproc

# Own random numbers (Lehmer), the same in all versions of Praat
procedure chance
    lcg = lcg * 16807 mod 2147483647
    .r = lcg / 2147483647
endproc

# ==============================================================================
# LAYER 4: FROM SYMBOLS TO PITCH, TIME, GAIN AND POSITION
# ==============================================================================

# Interval systems, in semitones above the first degree. Degrees go on in both
# directions: with n notes, degree d is 12 * floor (d / n) + interval [d mod n].
# In a pentatonic major system 0 2 4 7 9, degree -1 is therefore -12 + 9 = -3 st
# and degree -5 is -12 st. The steps below zero are not the mirror of the steps
# above; an inversion in degrees and one in semitones differ.
procedure scaleOf: .k
    if .k = 2
        .s# = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }
    elsif .k = 3
        .s# = { 0, 2, 4, 5, 7, 9, 11 }
    elsif .k = 4
        .s# = { 0, 2, 3, 5, 7, 8, 10 }
    elsif .k = 5
        .s# = { 0, 2, 3, 5, 7, 8, 11 }
    elsif .k = 6
        .s# = { 0, 2, 3, 5, 7, 9, 10 }
    elsif .k = 7
        .s# = { 0, 1, 3, 5, 7, 8, 10 }
    elsif .k = 8
        .s# = { 0, 2, 4, 6, 7, 9, 11 }
    elsif .k = 9
        .s# = { 0, 2, 4, 5, 7, 9, 10 }
    elsif .k = 10
        .s# = { 0, 2, 4, 7, 9 }
    elsif .k = 11
        .s# = { 0, 3, 5, 7, 10 }
    elsif .k = 12
        .s# = { 0, 2, 4, 6, 8, 10 }
    elsif .k = 13
        .s# = { 0, 2, 3, 5, 6, 8, 9, 11 }
    elsif .k = 14
        .s# = zero# (24)
        for .i to 24
            .s# [.i] = (.i - 1) / 2
        endfor
    elsif .k = 15
        .s# = customScale#
    else
        .s# = { 0 }
    endif
    .n = size (.s#)
endproc

# Semitones of degree .d (whole number) in the system scaleOf
procedure degree: .d
    .o = floor (.d / scaleOf.n)
    .r = 12 * .o + scaleOf.s# [.d - .o * scaleOf.n + 1]
endproc

# The lowest and highest degree inside a range in semitones
procedure degreeRange: .lo, .hi
    .top = floor (.hi / 12) * scaleOf.n
    @degree: .top + 1
    while degree.r <= .hi + 1e-9
        .top += 1
        @degree: .top + 1
    endwhile
    .bot = ceiling (.lo / 12) * scaleOf.n
    @degree: .bot - 1
    while degree.r >= .lo - 1e-9
        .bot -= 1
        @degree: .bot - 1
    endwhile
    # the first note of a custom system need not be 0
    @degree: .top
    while degree.r > .hi + 1e-9 and .top > .bot
        .top -= 1
        @degree: .top
    endwhile
    @degree: .bot
    while degree.r < .lo - 1e-9 and .bot < .top
        .bot += 1
        @degree: .bot
    endwhile
endproc

procedure voiceChoices: .v
    .p = if vPD# [.v] = 1 then pD else vPD# [.v] - 2 fi
    .d = if vDD# [.v] = 1 then dD else vDD# [.v] - 2 fi
    .s = if vSc# [.v] = 1 then scaleNo else vSc# [.v] - 1 fi
    .pg = if vPG# [.v] > 0 then vPG# [.v] else pGrid fi
    .dg = if vDG# [.v] > 0 then vDG# [.v] else dGrid fi
    .px = if xWho = 1 or .v > 1 then pX else 1 fi
    .dx = if xWho = 1 or .v > 1 then dX else 1 fi
    if vT# [.v] = 2
        .p = 0
        .d = 0
    endif
endproc

# Reference preparation is independent of descriptor normalization and operations.
procedure prepareReference
    if refMode > 1 and refStrength > 0
        @descriptor: 2
        .valid# = zero# (nF)
        refCount = 0
        for .i to nF
            if refF0# [.i] > 0
                refCount += 1
                .valid# [refCount] = 12 * ln (refF0# [.i] / 100) / ln (2)
            endif
        endfor
        if refCount > 0
            if refMode = 2
                .u# = zero# (refCount)
                for .i to refCount
                    .u# [.i] = .valid# [.i]
                endfor
                @percentile: .u#, 50
                refTarget = 100 * 2 ^ (percentile.r / 12)
            else
                refTarget = refHz
            endif
            refActive = 1
            if refCount / max (1, nLoud) < 0.5
                @addWarning: "Pitch reference: F0 was found in fewer than half of sounding frames; only measured voiced regions are flattened"
            endif
        else
            @addWarning: "Pitch reference: no valid F0 found; original pitch is kept"
        endif
    endif
endproc

# Add a local semitone correction to the symbolic transposition, without a second
# resynthesis. The 20 ms realization subdivisions are not new symbolic events.
# The F0 is sampled in original source coordinates, before audio reordering.
procedure referenceAt: .t
    .r = 0
    .i = min (nF, max (1, round (.t / dt) + 1))
    if refActive
        if refF0# [.i] > 0
            .r = refStrength / 100 * 12 * ln (refTarget / refF0# [.i]) / ln (2)
        endif
    endif
endproc

procedure score
    @prepareReference
    nGrid = 0
    nBank = 0
    .least = pGrid
    for .v to nV
        @voiceChoices: .v
        .least = min (.least, voiceChoices.pg, voiceChoices.dg)
    endfor
    .cap = 100
    for .v to nV
        @voiceChoices: .v
        .cap += 3 * ceiling (1000 * source_dur / min (voiceChoices.pg, aMin)) + ceiling (1000 * source_dur / min (voiceChoices.dg, aMin)) + 20
    endfor
    bAt# = zero# (.cap)
    bDur# = zero# (.cap)
    bRaw# = zero# (.cap)
    bVal# = zero# (.cap)
    lcg = seedValue mod 2147483646 + 1
    for .i to 10
        @chance
    endfor
    nRow = 0
    # limits of stretching and compression
    leastFactor = 0.1
    mostFactor = 10
    showP = 0
    showD = 0
    for .v to nV
        @scoreVoice: .v
    endfor
endproc

# The score of one voice. The borders of its pitch, duration, gain and position
# events, and of the fragments that are reversed or reordered, are put together to
# one list of realization cells in source time. Every cell knows the event of
# every dimension it belongs to.
procedure scoreVoice: .v
    @voiceChoices: .v
    .p = voiceChoices.p
    .d = voiceChoices.d
    .scale = voiceChoices.s
    .med = axis = 2 or axis = 4
    .play = if vT# [.v] = 2 then 1 else vPl# [.v] fi

    # ---- pitch ----
    @scaleOf: .scale
    .cont = .scale = 1
    if .p > 0
        if .cont
            .bot = tMin
            .top = tMax
        else
            @degreeRange: tMin, tMax
            .bot = degreeRange.bot
            .top = degreeRange.top
        endif
        .lev = if pLev > 1 then pLev else if .cont then 13 else .top - .bot + 1 fi fi
        @grid: .p, pSeg, voiceChoices.pg, .lev
        .op = vPO# [.v]
        .chroma = axis >= 3 and (.op = 2 or .op = 4)
        if .chroma
            # turned over in semitones, after the degrees have become intervals
            .op -= 1
        endif
        @sequence: grid.k, .bot, .top, .cont, pLev, pDir, pCurve, pStr, .op, .med, voiceChoices.px, pXn
        if showP = 0
            # for the figure: the grid and its symbols before any operation
            showP = .p
            showPk = grid.k
            showP# = sequence.was0#
            showPlo = .bot
            showPhi = .top
        endif
        pN = sequence.n
        pAt# = sequence.at#
        pDur# = sequence.dur#
        pSym# = sequence.sym#
        pWas# = sequence.was#
        pOrg# = sequence.org#
        pRest# = sequence.rest#
        .cx# = sequence.x#
        pSt# = zero# (pN)
        for .i to pN
            if pRest# [.i] = 0
                if .cont
                    pSym# [.i] = pSym# [.i] + degOff
                    pSt# [.i] = pSym# [.i]
                else
                    pSym# [.i] = pSym# [.i] + degOff
                    @degree: pSym# [.i]
                    pSt# [.i] = degree.r
                    if pQuant < 1
                        # the place of the unrounded value between two degrees
                        .y = .cx# [.i] + degOff
                        .fl = floor (.y)
                        @degree: .fl
                        .a = degree.r
                        @degree: .fl + 1
                        .a += (.y - .fl) * (degree.r - .a)
                        pSt# [.i] = pQuant * pSt# [.i] + (1 - pQuant) * .a
                    endif
                endif
            endif
        endfor
        if .chroma
            .ax = 0
            if .med
                @medianOf: pSt#, pRest#, pN
                .ax = medianOf.r
            endif
            for .i to pN
                if pRest# [.i] = 0
                    pSt# [.i] = 2 * .ax - pSt# [.i]
                    pSym# [.i] = undefined
                    if .cont
                        pSym# [.i] = pSt# [.i]
                    endif
                endif
            endfor
        endif
        if absOn
            @absolute: .v
        endif
    else
        @noSequence
        pN = 1
        pAt# = noSequence.at#
        pDur# = noSequence.dur#
        pSym# = zero# (1)
        pWas# = zero# (1)
        pOrg# = zero# (1)
        pRest# = zero# (1)
        pSt# = zero# (1)
    endif

    # ---- duration ----
    if .d > 0
        .cont = 0
        .lev = 0
        if dMode = 1
            .cont = 1
            .bot = -1
            .top = 1
        elsif dMode = 2
            .top = (dLev - 1) / 2
            .bot = -.top
        else
            .top = size (ratio#) - ratioOne
            .bot = 1 - ratioOne
        endif
        @grid: .d, dSeg, voiceChoices.dg, if .cont then 9 else .top - .bot + 1 fi
        @sequence: grid.k, .bot, .top, .cont, 0, dDir, dCurve, 1, vDO# [.v], .med, voiceChoices.dx, dXn
        if showD = 0
            showD = .d
            showDk = grid.k
            showD# = sequence.was0#
            showDlo = .bot
            showDhi = .top
        endif
        dN = sequence.n
        dAt# = sequence.at#
        dDur# = sequence.dur#
        dSym# = sequence.sym#
        dWas# = sequence.was#
        dOrg# = sequence.org#
        dRest# = sequence.rest#
        dMul# = zero# (dN)
        for .i to dN
            dMul# [.i] = 1
            if dRest# [.i] = 0
                if dMode = 3
                    dSym# [.i] = min (.top, max (.bot, dSym# [.i]))
                    dMul# [.i] = ratio# [ratioOne + dSym# [.i]] ^ dStr
                else
                    dMul# [.i] = dRange ^ (dStr * dSym# [.i] / .top)
                endif
                dMul# [.i] = min (10, max (0.1, dMul# [.i]))
            endif
        endfor
    else
        @noSequence
        dN = 1
        dAt# = noSequence.at#
        dDur# = noSequence.dur#
        dSym# = zero# (1)
        dWas# = zero# (1)
        dOrg# = zero# (1)
        dRest# = zero# (1)
        dMul# = zero# (1)
        dMul# [1] = 1
    endif

    # ---- gain and position, on the pitch grid ----
    .g = if vT# [.v] = 2 then 0 else gD fi
    if .g > 0
        @grid: .g, pSeg, voiceChoices.pg, if gLev > 1 then gLev else 9 fi
        @sequence: grid.k, -1, 1, 1, gLev, gDir, gsCurve, gRange, vGO# [.v], .med, 1, 0
        gEn = sequence.n
        gAt# = sequence.at#
        gDb# = sequence.sym#
    else
        gEn = 1
        gAt# = zero# (1)
        gDb# = zero# (1)
    endif
    .s = if vT# [.v] = 2 then 0 else sD fi
    if .s > 0
        @grid: .s, pSeg, voiceChoices.pg, if sLev > 1 then sLev else 9 fi
        @sequence: grid.k, -1, 1, 1, sLev, sDir, gsCurve, sDepth, 1, 0, 1, 0
        sEn = sequence.n
        sAt# = sequence.at#
        sPo# = sequence.sym#
    else
        sEn = 1
        sAt# = zero# (1)
        sPo# = zero# (1)
    endif

    # ---- fragments ----
    if .play = 2 or .play = 3
        .len = fragMs
        if .len = 0
            .len = voiceChoices.pg
        endif
        .g = .len / 1000
        fEn = max (1, ceiling (source_dur / .g - 1e-6))
        if fEn > 1 and source_dur - (fEn - 1) * .g < 0.02
            fEn -= 1
        endif
        fAt# = zero# (fEn)
        for .i to fEn
            fAt# [.i] = (.i - 1) * .g
        endfor
    else
        fEn = 1
        fAt# = zero# (1)
    endif

    # ---- one list of borders, in samples; nothing closer than 2 ms ----
    .refN = 0
    if refActive and vT# [.v] = 1
        .refN = ceiling (source_dur / 0.02)
        # Include every transition between detected and undetected F0.
        for .i from 2 to nF
            if (refF0# [.i] > 0) <> (refF0# [.i - 1] > 0)
                .refN += 1
            endif
        endfor
    endif
    .all# = zero# (pN + dN + gEn + sEn + fEn + .refN)
    for .i to pN
        .all# [.i] = pAt# [.i]
    endfor
    for .i to dN
        .all# [pN + .i] = dAt# [.i]
    endfor
    for .i to gEn
        .all# [pN + dN + .i] = gAt# [.i]
    endfor
    for .i to sEn
        .all# [pN + dN + gEn + .i] = sAt# [.i]
    endfor
    for .i to fEn
        .all# [pN + dN + gEn + sEn + .i] = fAt# [.i]
    endfor
    if .refN > 0
        .k = pN + dN + gEn + sEn + fEn
        for .i to ceiling (source_dur / 0.02)
            .k += 1
            .all# [.k] = (.i - 1) * 0.02
        endfor
        for .i from 2 to nF
            if (refF0# [.i] > 0) <> (refF0# [.i - 1] > 0)
                .k += 1
                .all# [.k] = (.i - 1.5) * dt
            endif
        endfor
    endif
    .all# = sort# (.all#)
    .b# = zero# (size (.all#) + 1)
    .n = 1
    .gap = ceiling (0.002 * fs)
    for .i to size (.all#)
        .x = round (.all# [.i] * fs)
        if .x - .b# [.n] >= .gap and srcN - .x >= .gap
            .n += 1
            .b# [.n] = .x
        endif
    endfor
    .b# [.n + 1] = srcN

    # ---- the cells, in the order in which they will be heard ----
    vFrom [.v] = nRow
    vCells [.v] = .n
    @moreRows: .n
    .ip = 1
    .id = 1
    .ig = 1
    .is = 1
    .if = 1
    .frag# = zero# (.n)
    for .i to .n
        .mid = (.b# [.i] + .b# [.i + 1]) / 2 / fs
        while .ip < pN and pAt# [min (pN, .ip + 1)] <= .mid
            .ip += 1
        endwhile
        while .id < dN and dAt# [min (dN, .id + 1)] <= .mid
            .id += 1
        endwhile
        while .ig < gEn and gAt# [min (gEn, .ig + 1)] <= .mid
            .ig += 1
        endwhile
        while .is < sEn and sAt# [min (sEn, .is + 1)] <= .mid
            .is += 1
        endwhile
        while .if < fEn and fAt# [min (fEn, .if + 1)] <= .mid
            .if += 1
        endwhile
        .frag# [.i] = .if
        .r = nRow + .i
        rVoice# [.r] = .v
        rSrc# [.r] = .b# [.i] / fs
        rDur# [.r] = (.b# [.i + 1] - .b# [.i]) / fs
        rP# [.r] = .ip
        rPorg# [.r] = pOrg# [.ip]
        rPwas# [.r] = pWas# [.ip]
        rSym# [.r] = pSym# [.ip]
        rRest# [.r] = pRest# [.ip]
        .st = pSt# [.ip] + vOf# [.v]
        if vT# [.v] = 1
            .st += gTranspose
        endif
        .correction = 0
        if refActive and vT# [.v] = 1
            @referenceAt: .mid
            .correction = referenceAt.r
        endif
        rRef# [.r] = .correction
        rSt# [.r] = min (48, max (-48, .st + .correction))
        if rSt# [.r] <> .st + .correction
            @addWarning: "Transpositions beyond 48 semitones were limited to 48"
        endif
        rD# [.r] = .id
        rDorg# [.r] = dOrg# [.id]
        rDwas# [.r] = dWas# [.id]
        rDsym# [.r] = dSym# [.id]
        rMul# [.r] = dMul# [.id]
        rDb# [.r] = gDb# [.ig]
        rPos# [.r] = sPo# [.is]
    endfor

    # order: fragments backwards, or the cells inside every fragment backwards
    .ord# = zero# (.n)
    if .play = 1
        for .i to .n
            .ord# [.i] = .i
        endfor
    elsif .play = 4
        for .i to .n
            .ord# [.i] = .n + 1 - .i
        endfor
    else
        .j = 0
        for .w to fEn
            .q = if .play = 3 then fEn + 1 - .w else .w fi
            .z = 0
            for .i to .n
                if .frag# [.i] = .q
                    if .z = 0
                        .a = .i
                    endif
                    .z = .i
                endif
            endfor
            if .z > 0
                for .i from .a to .z
                    .j += 1
                    .ord# [.j] = if .play = 2 then .a + .z - .i else .i fi
                endfor
            endif
        endfor
    endif
    .t = 0
    for .i to .n
        .r = nRow + .ord# [.i]
        rOrder# [nRow + .i] = .r
        rPlay# [.r] = .t
        .t += rDur# [.r]
    endfor
    vPlayed [.v] = .play

    # ---- output durations ----
    .goal = 0
    .sum = 0
    for .r from nRow + 1 to nRow + .n
        rOut# [.r] = rDur# [.r] * rMul# [.r]
        .sum += rOut# [.r]
    endfor
    if vT# [.v] = 2
        .fac = 1
        if gStretch <> 1 or vTS# [.v] <> 1
            @addWarning: "Voice " + string$ (.v) + " is the source as it is: its duration does not change"
        endif
    elsif tMode = 2
        # The factors are divided by their mean, weighted with the durations of the
        # cells. A voice that enters later ends together with the others.
        .goal = gStretch * source_dur
        if vDl# [.v] > 0
            .goal = (round (.goal * fs) - round (vDl# [.v] * fs)) / fs
        endif
        .fac = .goal / .sum
        if vTS# [.v] <> 1
            @addWarning: "Temporal scale of voice " + string$ (.v) + " has no effect with a synchronized total duration"
        endif
    else
        .fac = gStretch * vTS# [.v]
    endif
    if vT# [.v] = 1
        @withinLimits: .v, .n, .fac, .goal
        .fac = withinLimits.fac
    endif
    vFac [.v] = .fac
    # borders on whole samples, no rounding error that adds up
    .t = 0
    .last = 0
    for .i to .n
        .r = rOrder# [nRow + .i]
        if vT# [.v] = 1
            .t += rDur# [.r] * min (mostFactor, max (leastFactor, rMul# [.r] * .fac))
        else
            .t += rOut# [.r] * .fac
        endif
        .x = max (.last + 1, round (.t * fs + 1e-4))
        rOn# [.r] = .last / fs
        rOut# [.r] = (.x - .last) / fs
        .last = .x
    endfor
    vLen [.v] = .last / fs
    if tMode = 2
        # does this voice really end with the others?
        .late = (round (vDl# [.v] * fs) + .last - round (gStretch * source_dur * fs)) / fs
        if abs (.late) > 1.5 / fs
            .t$ = if vT# [.v] = 2 then "is the source as it is" else "would need factors below " + string$ (leastFactor) + ", the smallest one allowed" fi
            @addWarning: "SYNCHRONIZATION NOT REACHED: voice " + string$ (.v) + " (enters at " + fixed$ (vDl# [.v], 2) + " s) " + .t$ + "; it ends " + fixed$ (abs (.late), 2) + " s " + if .late > 0 then "after" else "before" fi + " the common end at " + fixed$ (gStretch * source_dur, 2) + " s"
        endif
    endif
    nRow += .n
    vEvP [.v] = if .p > 0 then pN else 0 fi
    vEvD [.v] = if .d > 0 then dN else 0 fi
endproc

# No cell is stretched or compressed beyond the limits. If .fac would do that to
# some cells of a synchronized voice, they stay at the limit and the others take up
# the difference, all by one common factor, so that the voice still gets its
# duration .goal and keeps its shape in time as far as possible. If even that is
# not enough, the voice gets as near as the limits allow.
procedure withinLimits: .v, .n, .fac, .goal
    .out = 0
    for .r from nRow + 1 to nRow + .n
        .x = rMul# [.r] * .fac
        if .x < leastFactor * (1 - 1e-9) or .x > mostFactor * (1 + 1e-9)
            .out += 1
        endif
    endfor
    if .out > 0
        if tMode = 2
            .lo = 1e-6
            .hi = 1e4
            for .step to 60
                .fac = sqrt (.lo * .hi)
                .sum = 0
                for .r from nRow + 1 to nRow + .n
                    .sum += rDur# [.r] * min (mostFactor, max (leastFactor, rMul# [.r] * .fac))
                endfor
                if .sum < .goal
                    .lo = .fac
                else
                    .hi = .fac
                endif
            endfor
            .out = 0
            for .r from nRow + 1 to nRow + .n
                .x = rMul# [.r] * .fac
                .out += .x < leastFactor or .x > mostFactor
            endfor
        endif
        if .out > 0
            @addWarning: "Voice " + string$ (.v) + ": " + string$ (.out) + " of " + string$ (.n) + " cells are held at the smallest or largest factor allowed (" + string$ (leastFactor) + ", " + string$ (mostFactor) + ")"
        endif
    endif
endproc

# Optional: the pitch that is really there, moved to the nearest note of the
# system above the tonic. Only events in which a fundamental was found.
procedure absolute: .v
    @descriptor: 2
    .f# = descriptor.v#
    @scaleOf: scoreVoice.scale
    if scaleOf.n > 1
        .ton = tonic - 69 + 12 * ln (4.4) / ln (2)
        .done = 0
        for .i to pN
            .a = min (nF, ceiling (pAt# [.i] / dt) + 1)
            .z = min (nF, max (.a, ceiling ((pAt# [.i] + pDur# [.i]) / dt)))
            .s = 0
            .c = 0
            for .j from .a to .z
                if .f# [.j] <> undefined
                    .s += .f# [.j]
                    .c += 1
                endif
            endfor
            if .c >= (.z - .a + 1) / 2 and pRest# [.i] = 0
                .base = .s / .c
                if refActive
                    # Estimate the base after flattening, before choosing the absolute scale note.
                    .sum = 0
                    .n = 0
                    for .j from .a to .z
                        if refF0# [.j] > 0
                            .f = 12 * ln (refF0# [.j] / 100) / ln (2)
                            .sum += .f + refStrength / 100 * (12 * ln (refTarget / 100) / ln (2) - .f)
                            .n += 1
                        endif
                    endfor
                    if .n > 0
                        .base = .sum / .n
                    endif
                endif
                .now = .base + pSt# [.i] + vOf# [.v] - .ton
                .d = floor (.now / 12) * scaleOf.n
                .best = 99
                for .j from .d - 1 to .d + scaleOf.n
                    @degree: .j
                    if abs (degree.r - .now) < abs (.best)
                        .best = degree.r - .now
                    endif
                endfor
                pSt# [.i] = pSt# [.i] + .best
                .done += 1
            endif
        endfor
        if .done < pN / 2
            @addWarning: "Absolute quantization: a fundamental was found in only " + string$ (.done) + " of " + string$ (pN) + " events of voice " + string$ (.v) + "; the others keep their relative interval"
        endif
    else
        @addWarning: "Absolute quantization needs an interval system, not Continuous"
    endif
endproc

# Make room for .n more cells
procedure moreRows: .n
    if nRow = 0
        rVoice# = zero# (.n)
        rSrc# = zero# (.n)
        rDur# = zero# (.n)
        rPlay# = zero# (.n)
        rOrder# = zero# (.n)
        rP# = zero# (.n)
        rPorg# = zero# (.n)
        rPwas# = zero# (.n)
        rSym# = zero# (.n)
        rRest# = zero# (.n)
        rSt# = zero# (.n)
        rRef# = zero# (.n)
        rD# = zero# (.n)
        rDorg# = zero# (.n)
        rDwas# = zero# (.n)
        rDsym# = zero# (.n)
        rMul# = zero# (.n)
        rDb# = zero# (.n)
        rPos# = zero# (.n)
        rOn# = zero# (.n)
        rOut# = zero# (.n)
    else
        @longer: rVoice#, .n
        rVoice# = longer.r#
        @longer: rSrc#, .n
        rSrc# = longer.r#
        @longer: rDur#, .n
        rDur# = longer.r#
        @longer: rPlay#, .n
        rPlay# = longer.r#
        @longer: rOrder#, .n
        rOrder# = longer.r#
        @longer: rP#, .n
        rP# = longer.r#
        @longer: rPorg#, .n
        rPorg# = longer.r#
        @longer: rPwas#, .n
        rPwas# = longer.r#
        @longer: rSym#, .n
        rSym# = longer.r#
        @longer: rRest#, .n
        rRest# = longer.r#
        @longer: rSt#, .n
        rSt# = longer.r#
        @longer: rRef#, .n
        rRef# = longer.r#
        @longer: rD#, .n
        rD# = longer.r#
        @longer: rDorg#, .n
        rDorg# = longer.r#
        @longer: rDwas#, .n
        rDwas# = longer.r#
        @longer: rDsym#, .n
        rDsym# = longer.r#
        @longer: rMul#, .n
        rMul# = longer.r#
        @longer: rDb#, .n
        rDb# = longer.r#
        @longer: rPos#, .n
        rPos# = longer.r#
        @longer: rOn#, .n
        rOn# = longer.r#
        @longer: rOut#, .n
        rOut# = longer.r#
    endif
endproc

procedure longer: .a#, .n
    .r# = zero# (size (.a#) + .n)
    for .i to size (.a#)
        .r# [.i] = .a# [.i]
    endfor
endproc

# ==============================================================================
# LAYER 5: AUDIO REALIZATION
# ==============================================================================

# One voice after the other. A voice that was made already is used again.
procedure realize
    nMade = 0
    nReused = 0
    allGrains = 0
    allSearch = 0
    onsetsMapped = 0
    @chooseEngine
    for .v to nV
        # A voice may be used again only if everything that decides about its samples
        # is the same: playback, number and order of the cells, and of every cell
        # source onset, source duration, transposition, rest (it stops a glide),
        # output onset and output duration. Engine, quality, glide and the treatment
        # of stereo are the same for all voices of one run. Entry, gain and place are
        # added later and do not count.
        nC = vCells [.v]
        cAt# = zero# (nC)
        cSrc# = zero# (nC)
        cDur# = zero# (nC)
        cSt# = zero# (nC)
        cRest# = zero# (nC)
        cOn# = zero# (nC)
        cOut# = zero# (nC)
        .most = 0
        .far = 0
        for .i to nC
            .r = rOrder# [vFrom [.v] + .i]
            cAt# [.i] = rPlay# [.r]
            cSrc# [.i] = rSrc# [.r]
            cDur# [.i] = rDur# [.r]
            cSt# [.i] = rSt# [.r]
            cRest# [.i] = rRest# [.r]
            cOn# [.i] = rOn# [.r]
            cOut# [.i] = rOut# [.r]
            .most = max (.most, abs (cSt# [.i]))
            .far = max (.far, abs (cOut# [.i] - cDur# [.i]))
        endfor
        .same = 0
        for .w to .v - 1
            if .same = 0 and vPlayed [.w] = vPlayed [.v] and vCells [.w] = nC
                .same = .w
                for .i to nC
                    if .same > 0
                        .r = rOrder# [vFrom [.w] + .i]
                        .differs = rSrc# [.r] <> cSrc# [.i] or rDur# [.r] <> cDur# [.i]
                        .differs = .differs or rSt# [.r] <> cSt# [.i] or rRest# [.r] <> cRest# [.i]
                        .differs = .differs or rOn# [.r] <> cOn# [.i] or rOut# [.r] <> cOut# [.i]
                        if .differs
                            .same = 0
                        endif
                    endif
                endfor
            endif
        endfor
        vSame [.v] = .same
        if .same > 0
            selectObject: voice [.same]
            voice [.v] = Copy: "voice"
            vHow$ [.v] = vHow$ [.same]
            nReused += 1
        else
            nMade += 1
            @arrange: .v
            # nothing to change: the samples of the source
            if .most = 0 and .far < 0.5 / fs
                voice [.v] = arrange.id
                vHow$ [.v] = if vPlayed [.v] = 1 then "copy of the source" else "samples of the source, " + playName$# [vPlayed [.v]] fi
            else
                .e = engine
                if .e = 2 and workC = 2
                    .e = 3
                    @addWarning: "PSOLA works on one channel: General is used for the two kept channels"
                endif
                if .e = 2
                    @periodic: arrange.id
                    voice [.v] = periodic.id
                    if periodic.id = 0
                        .e = 3
                        @addWarning: "PSOLA gave voice " + string$ (.v) + " a duration that is " + fixed$ (1000 * abs (lengthError), 1) + " ms " + if lengthError > 0 then "longer" else "shorter" fi + " than the score asks for: General is used instead"
                    endif
                endif
                if .e <> 2
                    @grainSizes: .e
                    if protect
                        @mapOnsets: .v
                    endif
                    @general: arrange.id
                    voice [.v] = general.id
                endif
                vHow$ [.v] = realName$# [.e]
                removeObject: arrange.id
                # the level of the source, and short fades at both ends
                selectObject: voice [.v]
                .n = Get number of samples
                .x = Get root-mean-square: 0, 0
                .g = min (2, max (0.5, source_rms / max (1e-9, .x)))
                vGain [.v] = .g
                .w = min (0.005, .n / fs / 4)
                Formula: "self * " + string$ (.g)
                Formula (part): 0, .w, 1, workC, "self * x / " + string$ (.w)
                Formula (part): .n / fs - .w, .n / fs, 1, workC, "self * (" + string$ (.n / fs) + " - x) / " + string$ (.w)
            endif
        endif
    endfor
endproc

# Automatic: General, which measured better on tones, on noise and on mixtures.
# Only a steady voice-like sound (at least 80% of the sounding frames voiced,
# harmonicity 10 dB or more, median F0 below 300 Hz), moved by at most an octave,
# is given to PSOLA, which leaves the formants where they are.
procedure chooseEngine
    engine = real
    engineWhy$ = ""
    if real = 1
        engine = 3
        .far = 0
        for .r to nRow
            .far = max (.far, abs (rSt# [.r]))
        endfor
        if .far <= 12 and workC = 1
            @descriptor: 2
            if voicedShare >= 0.8 and f0Median < 300
                @descriptor: 5
                @valuesOf: 5, 50
                harmMedian = valuesOf.r
                if harmMedian >= 10
                    engine = 2
                endif
            endif
        endif
        engineWhy$ = if engine = 2 then " (chosen: periodic and low)" else " (chosen)" fi
    endif
    if engine = 2
        if have# [2] = 0
            @descriptor: 2
        endif
        if voicedShare < 0.5
            @addWarning: "PSOLA: a fundamental was found in only " + string$ (round (100 * voicedShare)) + "% of the sounding frames. The rest is stretched but not transposed; General transposes everything"
        endif
    endif
endproc

procedure valuesOf: .d, .p
    @descriptor: .d
    .u# = zero# (max (1, count# [.d]))
    .j = 0
    for .i to nF
        if descriptor.v# [.i] <> undefined
            .j += 1
            .u# [.j] = descriptor.v# [.i]
        endif
    endfor
    @percentile: .u#, .p
    .r = percentile.r
endproc

# The window of a grain is twice grHop long. Its size has nothing to do with the
# cells of the score.
procedure grainSizes: .e
    protect = .e <> 4
    if .e = 4
        grHop = 0.045
        grTol = 0.012
        grSearch = 0.016
    elsif .e = 5
        grHop = 0.015
        grTol = 0.004
        grSearch = 0.012
    else
        grHop = 0.025
        grTol = 0.008
        grSearch = 0.012
    endif
endproc

# The source as this voice plays it: forwards, or its fragments in reversed order,
# or reversed inside. Joints are short crossfades (8 ms, equal power). The cells
# of the score go with their fragments.
procedure arrange: .v
    selectObject: work_id
    .id = Copy: "arranged"
    nOn = 0
    if vPlayed [.v] = 4
        Reverse
    elsif vPlayed [.v] > 1
        Formula: "0"
        .h = 0.004
        .i = 1
        .n = 0
        while .i <= nC
            # cells that follow each other in the source belong together
            .z = .i
            .go = 1
            while .go
                .go = 0
                if .z < nC
                    if vPlayed [.v] = 3
                        .go = abs (cSrc# [.z] + cDur# [.z] - cSrc# [.z + 1]) < 0.5 / fs
                    else
                        .go = abs (cSrc# [.z + 1] + cDur# [.z + 1] - cSrc# [.z]) < 0.5 / fs
                    endif
                endif
                .z += .go
            endwhile
            .a = if vPlayed [.v] = 3 then cSrc# [.i] else cSrc# [.z] fi
            .len = cAt# [.z] + cDur# [.z] - cAt# [.i]
            .w = min (.h, .len / 3)
            .w = round (.w * fs) / fs
            selectObject: work_id
            .x = Extract part: .a - .w, .a + .len + .w, "rectangular", 1, "no"
            if vPlayed [.v] = 2
                Reverse
            endif
            .all = Get total duration
            if .i > 1
                Formula (part): 0, 2 * .w, 1, workC, "self * sin (pi / 2 * x / " + string$ (2 * .w) + ")"
            endif
            if .z < nC
                Formula (part): .all - 2 * .w, .all, 1, workC, "self * sin (pi / 2 * (" + string$ (.all) + " - x) / " + string$ (2 * .w) + ")"
            endif
            selectObject: .id
            .s = round ((cAt# [.i] - .w) * fs)
            Formula (part): max (0, .s + 0.1) / fs, min (srcN, .s + round (.all * fs)) / fs, 1, workC, "self + object [" + string$ (.x) + ", row, col - " + string$ (.s) + "]"
            removeObject: .x
            .i = .z + 1
        endwhile
    endif
endproc

# Onsets, where they are after the arrangement; a reversed onset is none
procedure mapOnsets: .v
    nOn = 0
    @spectral
    onAt# = zero# (max (1, nOnset * 2))
    if vPlayed [.v] = 1
        nOn = nOnset
        for .i to nOnset
            onAt# [.i] = onset# [.i]
        endfor
    elsif vPlayed [.v] = 3
        for .i to nC
            for .j to nOnset
                if onset# [.j] >= cSrc# [.i] and onset# [.j] < cSrc# [.i] + cDur# [.i]
                    nOn += 1
                    onAt# [nOn] = onset# [.j] - cSrc# [.i] + cAt# [.i]
                endif
            endfor
        endfor
    endif
endproc

# Transposition at the part .q (0 to 1) of cell .i, with the glide
procedure stAt: .i, .q
    .r = cSt# [.i]
    if glide > 0
        .x = .q * cDur# [.i]
        if .i > 1
            @glideAt: .i
            if .x < glideAt.w
                .r += (cSt# [.i - 1] - cSt# [.i]) * (0.5 - 0.5 * .x / glideAt.w)
            endif
        endif
        if .i < nC
            .y = cDur# [.i] - .x
            @glideAt: .i + 1
            if .y < glideAt.w
                .r += (cSt# [.i + 1] - cSt# [.i]) * (0.5 - 0.5 * .y / glideAt.w)
            endif
        endif
    endif
endproc

# Half the glide at the beginning of cell .i: not longer than half of a cell, none
# next to a rest
procedure glideAt: .i
    .w = 0
    if glide > 0 and .i > 1
        if cSt# [.i] <> cSt# [.i - 1] and cRest# [.i] = 0 and cRest# [.i - 1] = 0
            .w = min (glide / 2000, cDur# [.i] / 2, cDur# [.i - 1] / 2)
        endif
    endif
endproc

# Input of both engines: the arranged source (.in, starts at 0) and nC cells:
#   cAt# cDur#   place and length in the arranged source (s)
#   cSt#         transposition (semitones)
#   cOn# cOut#   place and length in the output (s)
#
# GENERAL ENGINE. The output is divided into short segments. A grain stands at
# every border between two segments: it is read from the source at the place that
# belongs to this moment, faster or slower by the transposition of its cell
# (exact fractional position, sinc interpolation, no aliasing). In a segment one
# grain fades into the next. A grain simply goes on where the last one ended, as
# long as that is not more than grTol from its place; otherwise the place within
# grSearch is taken where the waveform fits best to what is sounding. The
# measured similarity of the two grains sets the shape of the fade, so that the
# level stays even whether they are alike or not. Pitch and time are therefore
# independent, no fundamental frequency is needed, and with 0 st and factor 1
# the source comes out unchanged.
procedure general: .in
    nGrains = 0
    nGoOn = 0
    nSearch = 0
    nProtected = 0
    selectObject: .in
    .nc = Get number of channels
    outN = round ((cOn# [nC] + cOut# [nC]) * fs)
    .id = Create Sound from formula: "voice", .nc, 0, outN / fs, fs, "0"

    # time map, with a bend around protected onsets
    @timeMap

    # borders: every cell gets at least one, in the middle of equal parts, so that
    # changes of pitch lie on the borders of the cells
    .most = 2
    for .i to nC
        .most += max (1, round (cOut# [.i] / grHop))
    endfor
    .t# = zero# (.most)
    .r# = zero# (.most)
    .srcDur = cAt# [nC] + cDur# [nC]
    .n = 0
    for .i to nC
        .m = max (1, round (cOut# [.i] / grHop))
        for .j to .m
            .x = round ((cOn# [.i] + (.j - 0.5) / .m * cOut# [.i]) * fs)
            if .n = 0
                .ok = 1
            else
                .ok = .x - .t# [.n] >= 0.002 * fs
            endif
            if .ok and .x < outN
                .n += 1
                .t# [.n] = .x
                @stAt: .i, (.j - 0.5) / .m
                .r# [.n] = 2 ^ (stAt.r / 12)
            endif
        endfor
    endfor

    .knot = 1
    .p = 0
    .s = 0
    for .k to .n
        # target place in the source
        .x = .t# [.k] / fs
        while .knot < nKnot - 1 and knotOut# [min (nKnot, .knot + 1)] <= .x
            .knot += 1
        endwhile
        .aim = knotSrc# [.knot] + (.x - knotOut# [.knot]) * (knotSrc# [.knot + 1] - knotSrc# [.knot]) / max (1e-9, knotOut# [.knot + 1] - knotOut# [.knot])
        .r = .r# [.k]
        .h1 = if .k = 1 then .t# [1] else .t# [.k] - .t# [.k - 1] fi
        .h2 = if .k = .n then outN - .t# [.k] else .t# [.k + 1] - .t# [.k] fi
        .lo = 0
        .hi = 0
        .same = 0
        .find = 0
        if .k = 1
            .s = .aim
        else
            .nat = .sWas + (.rWas + .r) * .h1 / 2 / fs
            if abs (.nat - .aim) <= grTol
                .s = .nat
                .same = abs (.r - .rWas) < 1e-9
                nGoOn += 1
            else
                .s = .aim
                .find = 1
                nSearch += 1
            endif
        endif
        if .find
            # search on both sides, but not outside the recording
            .srch = round (grSearch * fs * min (2.5, max (1, 1 / .r)))
            .lo = max (0, min (.srch, floor (.s * fs / .r) - .h1))
            .hi = max (0, min (.srch, floor ((.srcDur - .s) * fs / .r) - .h2))
            # what is sounding: the second half of the last grain
            selectObject: .p
            .tpl = Extract part: (.pOff + .h1Was) / fs, (.pOff + .h1Was + .h1) / fs, "rectangular", 1, "no"
        endif
        @readGrain: .in, .s, .r, .h1 + .lo, .h2 + .hi
        .q = readGrain.id
        .qOff = 0
        .rho = 1
        if .k > 1 and .same = 0
            if .find = 0
                selectObject: .p
                .tpl = Extract part: (.pOff + .h1Was) / fs, (.pOff + .h1Was + .h1) / fs, "rectangular", 1, "no"
            endif
            selectObject: .q
            .reg = Extract part: 0, (.h1 + .lo + .hi) / fs, "rectangular", 1, "no"
            @alike: .tpl, .reg, .h1, .lo + .hi, .nc
            .rho = alike.rho
            .qOff = alike.lag
            removeObject: .tpl, .reg
            .s += .r * (.qOff - .lo) / fs
        endif
        # segment from the last border to this one
        if .k = 1
            .from = 0
        else
            .from = .t# [.k - 1]
        endif
        selectObject: .id
        .c$ = "object [" + string$ (.q) + ", row, col - " + string$ (.from) + " + " + string$ (.qOff) + "]"
        if .k = 1 or .same
            if .h1 > 0
                Formula (part): (.from + 0.1) / fs, (.from + .h1) / fs, 1, .nc, .c$
            endif
        else
            .a$ = "object [" + string$ (.p) + ", row, col - " + string$ (.from) + " + " + string$ (.pOff + .h1Was) + "]"
            .w$ = "(0.5 - 0.5 * cos (pi * (col - " + string$ (.from) + " - 0.5) / " + string$ (.h1) + "))"
            if .rho > 0.999
                Formula (part): (.from + 0.1) / fs, (.from + .h1) / fs, 1, .nc, .a$ + " + (" + .c$ + " - " + .a$ + ") * " + .w$
            else
                Formula (part): (.from + 0.1) / fs, (.from + .h1) / fs, 1, .nc, "(" + .a$ + " + (" + .c$ + " - " + .a$ + ") * " + .w$ + ") / sqrt (1 - " + string$ (2 * (1 - .rho)) + " * " + .w$ + " * (1 - " + .w$ + "))"
            endif
        endif
        if .k = .n and .h2 > 0
            Formula (part): (.t# [.k] + 0.1) / fs, outN / fs, 1, .nc, .c$
        endif
        if .p > 0
            removeObject: .p
        endif
        .p = .q
        .pOff = .qOff
        .h1Was = .h1
        .sWas = .s
        .rWas = .r
        nGrains += 1
    endfor
    removeObject: .p
    allGrains += nGrains
    allSearch += nSearch
endproc

# .n1 samples before and .n2 after the place .s of the source, read .r times
# faster. Outside the source there is silence.
procedure readGrain: .in, .s, .r, .n1, .n2
    selectObject: .in
    if abs (.r - 1) < 1e-9
        .a = round (.s * fs) - .n1
        .id = Extract part: .a / fs, (.a + .n1 + .n2) / fs, "rectangular", 1, "no"
    else
        .m = 60
        .x = Extract part: .s - .r * (.n1 + .m) / fs, .s + .r * (.n2 + .m) / fs, "rectangular", 1, "no"
        Scale times by: 1 / .r
        .y = Resample: fs, 40
        # Near-unity ratios can return a copy at a slightly different rate.
        # All grains must share the exact output rate for Cross-correlate.
        .rate = Get sampling frequency
        if abs (.rate - fs) > 1e-7
            Override sampling frequency: fs
        endif
        .id = Extract part: .m / fs, (.m + .n1 + .n2) / fs, "rectangular", 1, "no"
        removeObject: .x, .y
    endif
endproc

# Where in .reg does .tpl (.n samples) fit best, 0 to .most samples from its
# start, and how similar are they there (0 to 1)?
procedure alike: .tpl, .reg, .n, .most, .nc
    .a = .tpl
    .b = .reg
    if .nc > 1
        selectObject: .tpl
        .a = Convert to mono
        selectObject: .reg
        .b = Convert to mono
    endif
    .lag = 0
    .rho = 0
    selectObject: .a
    .ea = Get root-mean-square: 0, 0
    selectObject: .b
    .eb = Get root-mean-square: 0, 0
    if .ea > 1e-7 and .eb > 1e-7
        selectObject: .a, .b
        .x = Cross-correlate: "sum", "zero"
        if .most > 0
            # divide by the level of every candidate, or loud places would win
            selectObject: .b
            .e = Copy: "energy"
            Formula: "self ^ 2 + self [col - 1]"
            selectObject: .x
            .x0 = Get sample number from time: 0
            .y$ = "object [" + string$ (.e) + ", 1, col - " + string$ (round (.x0))
            Formula (part): -0.5 / fs, (.most + 0.5) / fs, 1, 1, "self / sqrt (" + .y$ + " + " + string$ (.n) + "] - " + .y$ + "] + 1e-9)"
            .t = Get time of maximum: -0.5 / fs, (.most + 0.5) / fs, "None"
            .lag = min (.most, max (0, round (.t * fs)))
            selectObject: .b
            .eb = Get root-mean-square: .lag / fs, (.lag + .n) / fs
            selectObject: .x
            .v = Get value at time: 1, .lag / fs, "nearest"
            .v *= .eb * sqrt (.n)
            removeObject: .e
        else
            .v = Get value at time: 1, 0, "nearest"
        endif
        removeObject: .x
        selectObject: .b
        .eb = Get root-mean-square: .lag / fs, (.lag + .n) / fs
        .rho = min (1, max (0, .v / (.n * .ea * .eb + 1e-20)))
    endif
    if .nc > 1
        removeObject: .a, .b
    endif
endproc

# Piecewise linear map from output to source. With protection, the sound from one
# half window before an onset to 30 ms after it runs at its natural speed, so that
# an attack is neither smeared nor heard twice. The stretch up to the next onset or
# the end of the cell takes up the difference: onsets and the borders of cells
# stay where the score puts them.
procedure timeMap
    knotOut# = zero# (4 * nC + 2 * nOn + 4)
    knotSrc# = zero# (4 * nC + 2 * nOn + 4)
    nKnot = 0
    .o = 1
    for .i to nC
        .a = cAt# [.i]
        .b = .a + cDur# [.i]
        .t = cOn# [.i]
        @knot: .t, .a
        if protect
            .r = 2 ^ (cSt# [.i] / 12)
            .f = cOut# [.i] / cDur# [.i]
            .pre = grHop * .r + 0.002
            .free = .a
            .go = 1
            while .go
                .go = 0
                if .o <= nOn
                    .go = onAt# [.o] < .b
                endif
                if .go
                    if onAt# [.o] >= .a
                        .end = .b
                        if .o < nOn
                            .end = min (.b, onAt# [.o + 1] - .pre)
                        endif
                        .x = max (.free, onAt# [.o] - .pre)
                        .y = min (.b, onAt# [.o] + 0.03)
                        # the onset keeps its place; .t1 and .t2 lie around it
                        .on = .t + (onAt# [.o] - .a) * .f
                        .t1 = .on - (onAt# [.o] - .x) / .r
                        .t2 = .on + (.y - onAt# [.o]) / .r
                        .t0 = knotOut# [nKnot]
                        .s0 = knotSrc# [nKnot]
                        .left = .end - .y
                        .room = .t + (.end - .a) * .f - .t2
                        .ok = .room >= 0.25 * .f * .left and .left > 0.004
                        # and before it
                        if .x > .s0 + 1e-6
                            .ok = .ok and .t1 - .t0 >= 0.25 * .f * (.x - .s0)
                        else
                            .ok = .ok and abs (.t1 - .t0) < 0.002
                        endif
                        if .ok
                            @knot: .t1, .x
                            @knot: .t2, .y
                            .free = .y
                            nProtected += 1
                        endif
                    endif
                    .o += 1
                endif
            endwhile
        endif
    endfor
    @knot: cOn# [nC] + cOut# [nC], cAt# [nC] + cDur# [nC]
endproc

procedure knot: .t, .s
    if nKnot = 0
        .new = 1
    else
        .new = .t > knotOut# [nKnot] + 1e-7
    endif
    if .new
        nKnot += 1
        knotOut# [nKnot] = .t
        knotSrc# [nKnot] = .s
    endif
endproc

# PERIODIC ENGINE: PSOLA with Praat's Manipulation. The spectral envelope stays
# where it is, voiceless parts are only stretched. Mono.
#
# Praat reserves at most three times the duration of the material for the result
# and leaves out what does not fit. If more is needed, silence is added to the end
# of the material before, and taken off the result again; the sound itself is not
# touched. Afterwards the duration is measured: up to 1 ms is rounding and is
# trimmed or padded; with more than that the result is refused (.id = 0).
procedure periodic: .in
    outN = round ((cOn# [nC] + cOut# [nC]) * fs)
    .len = cAt# [nC] + cDur# [nC]
    .extra = 0
    .from = .in
    if outN / fs > 2.9 * .len
        .extra = ceiling (((outN / fs - 2.9 * .len) / 1.9 + 0.1) * fs) / fs
        selectObject: .in
        .from = Extract part: 0, .len + .extra, "rectangular", 1, "no"
    endif
    .len += .extra
    selectObject: .from
    .man = noprogress To Manipulation: 0.01, pFloor, pCeiling
    .pt = Extract pitch tier
    .np = Get number of points
    # the steps of the score as a control signal of 2000 values per second
    .ctl = Create Sound from formula: "steps", 1, 0, .len, 2000, "0"
    for .i to nC
        if cSt# [.i] <> 0
            Formula (part): cAt# [.i], cAt# [.i] + cDur# [.i], 1, 1, string$ (cSt# [.i])
        endif
    endfor
    if glide > 0
        for .i from 2 to nC
            @glideAt: .i
            if glideAt.w > 0
                .x = cAt# [.i] - glideAt.w
                Formula (part): .x, cAt# [.i] + glideAt.w, 1, 1, string$ (cSt# [.i - 1]) + " + " + string$ (cSt# [.i] - cSt# [.i - 1]) + " * (x - " + string$ (.x) + ") / " + string$ (2 * glideAt.w)
            endif
        endfor
    endif
    if .np > 0
        # extra points at the borders, so that steps stay steps
        .add = 0
        .tt# = zero# (2 * nC)
        .hz# = zero# (2 * nC)
        selectObject: .pt
        for .i from 2 to nC
            @glideAt: .i
            if cSt# [.i] <> cSt# [.i - 1] and glideAt.w = 0
                for .q to 2
                    .add += 1
                    .tt# [.add] = cAt# [.i] + (.q * 2 - 3) * 0.001
                    .hz# [.add] = Get value at time: .tt# [.add]
                endfor
            endif
        endfor
        for .i to .add
            Add point: .tt# [.i], .hz# [.i]
        endfor
        Formula: "min (3000, max (25, self * 2 ^ (object (" + string$ (.ctl) + ", x) / 12)))"
        selectObject: .man, .pt
        Replace pitch tier
    endif
    .dt = Create DurationTier: "d", 0, .len
    for .i to nC
        .f = cOut# [.i] / cDur# [.i]
        Add point: cAt# [.i] + min (0.0001, cDur# [.i] / 10), .f
        Add point: cAt# [.i] + cDur# [.i] - min (0.0001, cDur# [.i] / 10), .f
    endfor
    if .extra > 0
        Add point: .len - .extra + 0.0001, 1
    endif
    selectObject: .man, .dt
    Replace duration tier
    selectObject: .man
    # where there is no fundamental, Praat places the pulses by chance: always the
    # same chance, so that the same settings give the same sound
    random_initializeWithSeedUnsafelyButPredictably (seedValue)
    .y = Get resynthesis (overlap-add)
    random_initializeSafelyAndUnpredictably ()
    .n = Get number of samples
    lengthError = (.n - outN) / fs - .extra
    if abs (lengthError) > 0.001
        .id = 0
    else
        .id = Extract part: 0, outN / fs, "rectangular", 1, "no"
    endif
    removeObject: .man, .pt, .ctl, .dt, .y
    if .extra > 0
        removeObject: .from
    endif
endproc

# ==============================================================================
# LAYER 6: VOICES AND SPACE
# ==============================================================================

# Mono: the sum. Stereo: position -1 = left, 0 = centre, 1 = right, equal power.
# Four and eight channels: a ring of loudspeakers, clockwise, channel 1 = front
# left, channel 2 = front right; position 0 = front, 0.5 = right, 1 and -1 = back,
# -0.5 = left. A voice between two loudspeakers is heard from both, equal power.
# With four or eight channels the voices stand evenly around the ring, unless
# positions were given in the windows.
procedure mix
    nOut = 2 ^ (outMode - 1)
    total = 0
    for .v to nV
        total = max (total, vDl# [.v] + vLen [.v])
        vPlace [.v] = vPo# [.v]
        if nOut > 2 and posOwn = 0
            .k = (.v - 1) * nOut / nV
            .k = if nV > nOut then (.v - 1) mod nOut + floor ((.v - 1) / nOut) / 2 else floor (.k + 0.001) fi
            vPlace [.v] = -1 / nOut + .k * 2 / nOut
            if vPlace [.v] > 1
                vPlace [.v] = vPlace [.v] - 2
            endif
        endif
    endfor
    totalN = round (total * fs)
    # one voice in the middle of a stereo field keeps the level of the source
    mixGain = if outMode = 1 then 1 / sqrt (nV) else if outMode = 2 then sqrt (2 / nV) else min (1, sqrt (nOut / nV)) fi fi
    result_id = Create Sound from formula: "result", nOut, 0, totalN / fs, fs, "0"
    for .v to nV
        .off = round (vDl# [.v] * fs)
        .n = round (vLen [.v] * fs)
        if gD > 0 and vT# [.v] = 1
            @curve: .v, 1
            selectObject: voice [.v]
            Formula: "self * 10 ^ (object (" + string$ (curve.id) + ", x) / 20)"
            removeObject: curve.id
        endif
        .moves = sD > 0 and vT# [.v] = 1 and nOut > 1
        if .moves
            @curve: .v, 2
        endif
        selectObject: result_id
        for .c to nOut
            .src$ = "object [" + string$ (voice [.v]) + ", " + string$ (min (.c, workC)) + ", col - " + string$ (.off) + "]"
            if nOut = 1 and workC = 2
                .src$ = "0.5 * (" + .src$ + " + object [" + string$ (voice [.v]) + ", 2, col - " + string$ (.off) + "])"
            endif
            if nOut = 1
                .g$ = "1"
                .on = 1
            elsif .moves
                .p$ = "object (" + string$ (curve.id) + ", x - " + string$ (.off / fs) + ")"
                if nOut = 2
                    .g$ = if .c = 1 then "cos" else "sin" fi + " (pi / 4 * (1 + min (1, max (-1, " + .p$ + "))))"
                else
                    # distance on the ring, in loudspeakers
                    .q$ = "((" + .p$ + " + 1 / " + string$ (nOut) + ") * " + string$ (nOut / 2) + " - " + string$ (.c - 1) + ")"
                    .q$ = "abs (" + .q$ + " - " + string$ (nOut) + " * round (" + .q$ + " / " + string$ (nOut) + "))"
                    .g$ = "cos (pi / 2 * min (1, " + .q$ + "))"
                endif
                .on = 1
            else
                @loudspeaker: vPlace [.v], .c
                .g$ = string$ (loudspeaker.g)
                .on = loudspeaker.g > 1e-6
            endif
            if .on
                Formula (part): (.off + 0.1) / fs, (.off + .n) / fs, .c, .c, "self + " + string$ (mixGain) + " * " + .g$ + " * " + .src$
            endif
        endfor
        if .moves
            removeObject: curve.id
        endif
    endfor
    selectObject: result_id
    .peak = Get absolute extremum: 0, 0, "None"
    peakGain = 1
    # no louder than 0.97, or than the source if that is higher; a mere copy stays
    .limit = min (1, max (0.97, source_peak))
    if nV = 1 and vHow$ [1] = "copy of the source" and gD = 0
        .limit = .peak
    endif
    if .peak > .limit
        peakGain = .limit / .peak
        Formula: "self * " + string$ (peakGain)
    endif
    .p$ = replace_regex$ (presetName$, "[^A-Za-z0-9]+", "_", 0)
    result_name$ = source_name$ + "_mtl_" + .p$
    Rename: result_name$
    if keepVoices
        # every voice alone, without panning, at its place in time
        for .v to nV
            .off = round (vDl# [.v] * fs)
            .id = Create Sound from formula: "v", workC, 0, totalN / fs, fs, "0"
            Formula (part): (.off + 0.1) / fs, (.off + round (vLen [.v] * fs)) / fs, 1, workC, string$ (peakGain) + " * object [" + string$ (voice [.v]) + ", row, col - " + string$ (.off) + "]"
            Rename: result_name$ + "_voice" + string$ (.v)
            removeObject: voice [.v]
            voice [.v] = .id
        endfor
    endif
endproc

procedure loudspeaker: .p, .c
    if nOut = 2
        .g = if .c = 1 then cos (pi / 4 * (1 + .p)) else sin (pi / 4 * (1 + .p)) fi
    else
        .d = (.p + 1 / nOut) * nOut / 2 - (.c - 1)
        .d = abs (.d - nOut * round (.d / nOut))
        .g = cos (pi / 2 * min (1, .d))
    endif
endproc

# Gain (dB, .what = 1) or position (.what = 2) of voice .v along its own output
# time, 500 values per second, steps rounded by a moving average as long as the
# ramp
procedure curve: .v, .what
    .id = Create Sound from formula: "curve", 1, 0, vLen [.v] + 0.01, 500, "0"
    .n = Get number of samples
    for .i to vCells [.v]
        .r = vFrom [.v] + .i
        .x = if .what = 1 then rDb# [.r] else rPos# [.r] + vPlace [.v] fi
        Formula (part): rOn# [.r], rOn# [.r] + rOut# [.r] + 0.002, 1, 1, string$ (.x)
    endfor
    .k = round (ramp / 1000 * 500 / 2)
    if .k > 0
        .from = .id
        .id = Create Sound from formula: "curve", 1, 0, vLen [.v] + 0.01, 500, "0"
        for .j from -.k to .k
            Formula: "self + object [" + string$ (.from) + ", 1, max (1, min (" + string$ (.n) + ", col + " + string$ (.j) + "))]"
        endfor
        Formula: "self / " + string$ (2 * .k + 1)
        removeObject: .from
    endif
endproc

# ==============================================================================
# REPORT AND TABLE
# ==============================================================================

procedure pad: .t$, .w
    .r$ = .t$
    while length (.r$) < .w
        .r$ = " " + .r$
    endwhile
endproc

procedure cell: .x, .p, .w
    if .x = undefined
        .t$ = "-"
    elsif round (.x * 10 ^ .p) = 0
        .t$ = "0"
    else
        .t$ = fixed$ (round (.x * 10 ^ .p) / 10 ^ .p, .p)
    endif
    @pad: .t$, .w
    line$ = line$ + pad.r$
endproc

procedure number: .x, .p
    line$ = ""
    @cell: .x, .p, 0
    .r$ = line$
endproc

procedure sourceOf: .choice, .main
    .d = if .choice = 1 then .main else .choice - 2 fi
    .r$ = if .d = 0 then "-" else descTag$# [.d] fi
endproc

procedure report
    writeInfoLine: "MORPHOLOGICAL TRANSFORMATION LAB v0.1.3"
    appendInfoLine: "Preset: ", presetName$
    if savedNote$ <> ""
        appendInfoLine: savedNote$
    endif
    appendInfoLine: "Source: ", source_name$, " (", fixed$ (source_dur, 2), " s, ", fs, " Hz, ", how$, ")"
    appendInfoLine: ""
    if refMode > 1 and refStrength > 0
        if refActive
            appendInfoLine: "Pitch reference: ", if refMode = 2 then "median" else "fixed" fi, " = ", fixed$ (refTarget, 2), " Hz; strength ", fixed$ (refStrength, 1), "%; measured in ", refCount, " sounding frames; source voices unchanged"
        else
            appendInfoLine: "Pitch reference requested but inactive (no valid F0)"
        endif
    endif
    if gTranspose <> 0
        appendInfoLine: "Global transposition: ", fixed$ (gTranspose, 2), " st (transformed voices only, after quantization)"
    endif
    appendInfoLine: "DESCRIPTORS (", nF, " frames of 10 ms, ", round (100 * nLoud / nF), "% of them sounding)"
    for .d to 7
        if have# [.d]
            appendInfoLine: "  ", descName$# [.d], ": ", fixed$ (dLo# [.d], 1), " to ", fixed$ (dHi# [.d], 1), " ", descUnit$# [.d], " becomes -1 to 1", if flat# [.d] then " (hardly changes: range widened, little effect)" else "" fi, if count# [.d] < 0.995 * nLoud then ", defined in " + string$ (round (100 * count# [.d] / max (1, nLoud))) + "% of the sounding frames" else "" fi
        endif
    endfor
    appendInfoLine: ""
    appendInfoLine: "VOICES"
    appendInfoLine: "  no  pitch         time          scale              events  cells   from    to(st)  enter(s)  length(s)  factor min  max   playback"
    lowSt = 0
    highSt = 0
    nEvents = 0
    for .v to nV
        .lo = 1e9
        .hi = -1e9
        .f1 = 1e9
        .f2 = 0
        for .r from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
            .lo = min (.lo, rSt# [.r])
            .hi = max (.hi, rSt# [.r])
            .f1 = min (.f1, rOut# [.r] / rDur# [.r])
            .f2 = max (.f2, rOut# [.r] / rDur# [.r])
        endfor
        vLo [.v] = .lo
        vHi [.v] = .hi
        vF1 [.v] = .f1
        vF2 [.v] = .f2
        lowSt = if .v = 1 then .lo else min (lowSt, .lo) fi
        highSt = if .v = 1 then .hi else max (highSt, .hi) fi
        nEvents += max (vEvP [.v], vEvD [.v])
        line$ = ""
        @cell: .v, 0, 4
        if vT# [.v] = 2
            vLabel$ [.v] = "source"
            line$ = line$ + "  source        source        -                "
        else
            @sourceOf: vPD# [.v], pD
            .p$ = if sourceOf.d = 0 then "-" else opName$# [vPO# [.v]] + " of " + sourceOf.r$ fi
            .a$ = if sourceOf.d = 0 then "" else "pitch " + opName$# [vPO# [.v]] fi
            .hasPitch = sourceOf.d > 0
            @sourceOf: vDD# [.v], dD
            .d$ = if sourceOf.d = 0 then "-" else opName$# [vDO# [.v]] + " of " + sourceOf.r$ fi
            .b$ = if sourceOf.d = 0 then "" else "time " + opName$# [vDO# [.v]] fi
            vLabel$ [.v] = .a$ + if .a$ <> "" and .b$ <> "" then ", " else "" fi + .b$
            if vOf# [.v] <> 0
                vLabel$ [.v] = vLabel$ [.v] + ", " + if vOf# [.v] > 0 then "+" else "" fi + string$ (vOf# [.v]) + " st"
            endif
            if vPlayed [.v] > 1
                vLabel$ [.v] = vLabel$ [.v] + ", " + mid$ ("frag. rev. order rev. all rev.   ", 1 + (vPlayed [.v] - 2) * 11, 11)
            endif
            line$ = line$ + "  " + left$ (.p$ + "              ", 14) + left$ (.d$ + "              ", 14)
            .s$ = if .hasPitch then scaleName$# [if vSc# [.v] = 1 then scaleNo else vSc# [.v] - 1 fi] else "-" fi
            line$ = line$ + left$ (.s$ + "                 ", 17)
        endif
        @cell: max (vEvP [.v], vEvD [.v]), 0, 8
        @cell: vCells [.v], 0, 7
        @cell: .lo, 1, 7
        @cell: .hi, 1, 7
        @cell: vDl# [.v], 2, 11
        @cell: vLen [.v], 2, 11
        @cell: .f1, 2, 11
        @cell: .f2, 2, 7
        appendInfoLine: line$, "  ", playName$# [vPlayed [.v]]
    endfor
    if tMode = 2 and dD > 0
        .t$ = ""
        for .v to nV
            if vT# [.v] = 1
                .t$ = .t$ + if .t$ = "" then "" else ", " fi + fixed$ (vFac [.v], 3)
            endif
        endfor
        appendInfoLine: "  Synchronized: all factors of a voice multiplied by ", .t$
    endif
    if pX > 1 or dX > 1
        appendInfoLine: "  Extra operations", if xWho = 2 then " (not in voice 1)" else "" fi, ": pitch ", extraName$# [pX], if pX > 1 then " " + string$ (pXn) else "" fi, "; time ", extraName$# [dX], if dX > 1 then " " + string$ (dXn) else "" fi, if pX = 4 or dX = 4 then "; seed " + string$ (seedValue) else "" fi
    endif
    appendInfoLine: ""
    elapsed = stopwatch
    totalTime = elapsed
    appendInfoLine: "RESULT: ", result_name$
    appendInfoLine: "  ", nEvents, " symbolic events in ", nV, if nV = 1 then " voice" else " voices" fi, ", transposition ", fixed$ (lowSt, 1), " to ", fixed$ (highSt, 1), " st"
    appendInfoLine: "  Source ", fixed$ (source_dur, 3), " s, result ", fixed$ (totalN / fs, 3), " s, ", nOut, if nOut = 1 then " channel" else " channels" fi, if peakGain < 1 then ", " + fixed$ (20 * log10 (peakGain), 1) + " dB to avoid clipping" else "" fi
    .same$ = ""
    for .v to nV
        .same$ = .same$ + if .v = 1 then "" else ", " fi + vHow$ [.v]
    endfor
    appendInfoLine: "  Realization: ", realName$# [real], if real = 1 then ", for voices 1 to " + string$ (nV) + ": " else ": " fi, .same$
    if allGrains > 0
        appendInfoLine: "  ", allGrains, " grains, ", round (100 * allSearch / allGrains), "% placed by waveform similarity"
    endif
    if nReused > 0
        appendInfoLine: "  ", nReused, " voice(s) identical to an earlier one, not computed again"
    endif
    appendInfoLine: "  Computing time ", fixed$ (totalTime, 1), " s"
    if warn$ <> ""
        appendInfoLine: ""
        appendInfoLine: "NOTES"
        appendInfo: warn$
    endif
endproc

# One row for every realization cell, in the order in which it is heard.
procedure makeTable
    score_id = Create Table with column names: "score", nRow, "voice cell source_onset source_duration pitch_event pitch_raw pitch_normalized pitch_level scale_degree semitones pitch_reference_correction_st duration_event duration_raw duration_normalized duration_level duration_symbol duration_multiplier effective_factor gain_dB position output_onset output_duration"
    .row = 0
    for .v to nV
        for .i to vCells [.v]
            .row += 1
            .r = rOrder# [vFrom [.v] + .i]
            @put: .row, "voice", .v
            @put: .row, "cell", .i
            @put: .row, "source_onset", rSrc# [.r]
            @put: .row, "source_duration", rDur# [.r]
            if vEvP [.v] > 0
                @put: .row, "pitch_event", rP# [.r]
                @put: .row, "pitch_raw", bRaw# [rPorg# [.r]]
                @put: .row, "pitch_normalized", bVal# [rPorg# [.r]]
                if rRest# [.r] = 0
                    @put: .row, "pitch_level", rPwas# [.r]
                    @put: .row, "scale_degree", rSym# [.r]
                endif
            endif
            @put: .row, "semitones", rSt# [.r]
            @put: .row, "pitch_reference_correction_st", rRef# [.r]
            if vEvD [.v] > 0
                @put: .row, "duration_event", rD# [.r]
                @put: .row, "duration_raw", bRaw# [rDorg# [.r]]
                @put: .row, "duration_normalized", bVal# [rDorg# [.r]]
                @put: .row, "duration_level", rDwas# [.r]
                @put: .row, "duration_symbol", rDsym# [.r]
            endif
            @put: .row, "duration_multiplier", rMul# [.r]
            @put: .row, "effective_factor", rOut# [.r] / rDur# [.r]
            @put: .row, "gain_dB", rDb# [.r]
            .x = vPlace [.v] + rPos# [.r]
            if nOut = 1
                .x = 0
            elsif nOut = 2
                .x = min (1, max (-1, .x))
            else
                # once around the ring
                .x = .x - 2 * round (.x / 2)
            endif
            @put: .row, "position", .x
            @put: .row, "output_onset", vDl# [.v] + rOn# [.r]
            @put: .row, "output_duration", rOut# [.r]
        endfor
    endfor
    Rename: result_name$ + "_symbolic_events"
endproc

# An empty cell in the Table = there is no value (a rest, no mapping)
procedure put: .row, .column$, .x
    if .x <> undefined
        Set numeric value: .row, .column$, .x
    endif
endproc

procedure cleanUp
    removeObject: mono_id
    if work_id <> mono_id
        removeObject: work_id
    endif
    if keepVoices = 0
        for .v to nV
            removeObject: voice [.v]
        endfor
    endif
endproc

# ==============================================================================
# FIGURE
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

procedure frame: .x1, .x2, .y1, .y2
    @area: .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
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

procedure voiceColour: .v
    .r# = { 0.15, 0.80, 0.20, 0.60, 0.10, 0.85, 0.45, 0.35 }
    .g# = { 0.35, 0.30, 0.55, 0.30, 0.55, 0.55, 0.45, 0.20 }
    .b# = { 0.70, 0.15, 0.25, 0.65, 0.65, 0.10, 0.45, 0.20 }
    .c$ = "{" + fixed$ (.r# [.v], 2) + ", " + fixed$ (.g# [.v], 2) + ", " + fixed$ (.b# [.v], 2) + "}"
endproc

# Transposition: down = blue, none = grey, up = red
procedure pitchColour: .st
    .q = min (1, max (-1, .st / max (1, widest)))
    .a = abs (.q) ^ 0.7
    if .q < 0
        .r = 0.84 - 0.69 * .a
        .g = 0.84 - 0.44 * .a
        .b = 0.84 - 0.04 * .a
    else
        .r = 0.84 + 0.02 * .a
        .g = 0.84 - 0.59 * .a
        .b = 0.84 - 0.64 * .a
    endif
    .c$ = "{" + fixed$ (.r, 2) + ", " + fixed$ (.g, 2) + ", " + fixed$ (.b, 2) + "}"
endproc

# Descriptor .d in its own unit, over the waveform; dotted: the values that
# become -1 and 1
procedure drawDescriptor: .d, .y, .colour$, .use$
    @caption: 0.6, 7.7, .y, "##Source: " + descName$# [.d] + "##   " + .use$ + "; dotted: the values that become -1 and 1"
    .span = dHi# [.d] - dLo# [.d]
    .a = dLo# [.d] - 0.45 * .span
    .b = dHi# [.d] + 0.35 * .span
    @area: 0.6, 7.7, .y, .y + 0.70, 0, source_dur, .a, .b
    @background: 0, source_dur, .a, .b
    selectObject: mono_id
    .m = Get absolute extremum: 0, 0, "None"
    Colour: "{0.80, 0.80, 0.80}"
    Draw: 0, 0, -1.1 * .m, 1.1 * .m, "no", "Curve"
    @area: 0.6, 7.7, .y, .y + 0.70, 0, source_dur, .a, .b
    Colour: "{0.50, 0.50, 0.50}"
    Dotted line
    Draw line: 0, dLo# [.d], source_dur, dLo# [.d]
    Draw line: 0, dHi# [.d], source_dur, dHi# [.d]
    Solid line
    @descriptor: .d
    Colour: .colour$
    Line width: 1.2
    .every = max (1, floor (nF / 2500))
    for .i from 1 to floor ((nF - 1) / .every)
        .p = 1 + (.i - 1) * .every
        .v1 = descriptor.v# [.p]
        .v2 = descriptor.v# [.p + .every]
        if .v1 <> undefined and .v2 <> undefined
            Draw line: (.p - 1) * dt, max (.a, min (.b, .v1)), (.p - 1 + .every) * dt, max (.a, min (.b, .v2))
        endif
    endfor
    Line width: 1
    @area: 0.6, 7.7, .y, .y + 0.70, 0, source_dur, .a, .b
    Colour: "Black"
    @tick: .b - .a, 3
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @tick: source_dur, 10
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text right: "yes", descUnit$# [.d]
    @frame: 0.6, 7.7, .y, .y + 0.70
endproc

# Normalized contour, means of the cells, and the symbols of the prime form
procedure drawSymbols: .d, .k, .q#, .lo, .hi, .x1, .x2, .y, .colour$, .t$
    @caption: .x1, .x2, .y, .t$
    @area: .x1, .x2, .y, .y + 0.80, 0, source_dur, -1.15, 1.15
    @background: 0, source_dur, -1.15, 1.15
    # as many lines as there are symbols, if they can be told apart
    if .hi - .lo >= 2 and .hi - .lo <= 16
        Colour: "{0.88, 0.88, 0.88}"
        for .i from round (.lo) to round (.hi)
            .s = if .lo < 0 and .hi > 0 then if .i < 0 then -.i / .lo else .i / .hi fi else 2 * (.i - .lo) / (.hi - .lo) - 1 fi
            Draw line: 0, .s, source_dur, .s
        endfor
    endif
    @descriptor: .d
    Colour: "{0.55, 0.55, 0.55}"
    .every = max (1, floor (nF / 1500))
    for .i from 1 to floor ((nF - 1) / .every)
        .p = 1 + (.i - 1) * .every
        .v1 = descriptor.v# [.p]
        .v2 = descriptor.v# [.p + .every]
        if .v1 <> undefined and .v2 <> undefined
            .v1 = min (1, max (-1, 2 * (.v1 - dLo# [.d]) / (dHi# [.d] - dLo# [.d]) - 1))
            .v2 = min (1, max (-1, 2 * (.v2 - dLo# [.d]) / (dHi# [.d] - dLo# [.d]) - 1))
            Draw line: (.p - 1) * dt, .v1, (.p - 1 + .every) * dt, .v2
        endif
    endfor
    for .i to gN [.k]
        .c = gFrom [.k] + .i
        if bVal# [.c] <> undefined
            .s = .q# [.i]
            .s = if .lo < 0 and .hi > 0 then if .s < 0 then -.s / .lo else .s / .hi fi else 2 * (.s - .lo) / max (1e-9, .hi - .lo) - 1 fi
            Paint rectangle: .colour$, bAt# [.c], bAt# [.c] + bDur# [.c], .s - 0.045, .s + 0.045
        endif
    endfor
    @area: .x1, .x2, .y, .y + 0.80, 0, source_dur, -1.15, 1.15
    Colour: "Black"
    Marks left every: 1, 1, "yes", "yes", "no"
    @tick: source_dur, 6
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @frame: .x1, .x2, .y, .y + 0.80
endproc

procedure drawResult
    .l = 0.6
    .r = 7.7
    .m1 = 3.95
    .m2 = 4.45
    widest = 1
    .fast = 0.2
    for .v to nV
        widest = max (widest, abs (vLo [.v]), abs (vHi [.v]))
        .fast = max (.fast, abs (ln (vF1 [.v]) / ln (2)), abs (ln (vF2 [.v]) / ln (2)))
    endfor
    Erase all
    Solid line
    Line width: 1
    @area: 0, 8, 0.05, 0.38, 0, 1, 0, 1
    Font size: 12
    Select inner viewport: 0, 8, 0.05, 0.38
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##MORPHOLOGICAL TRANSFORMATION LAB##"
    .t$ = if showP > 0 then descName$# [showP] + " to pitch (" + scaleName$# [scaleNo] + ")" else "no pitch mapping" fi
    .t$ = .t$ + "  |  " + if showD > 0 then descName$# [showD] + " to duration (" + if tMode = 2 then "synchronized" else "free" fi + ")" else "no duration mapping" fi
    @plain: source_name$ + "  |  " + presetName$ + "  |  " + .t$
    @area: 0, 8, 0.38, 0.58, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.5, "half", plain.r$

    .blue$ = "{0.15, 0.35, 0.70}"
    .orange$ = "{0.85, 0.50, 0.10}"

    # ---- 1. descriptors ----
    .y = 0.88
    if showP > 0
        @drawDescriptor: showP, .y, .blue$, if showD = showP then "gives pitch and duration" else "gives pitch" fi
        .y += 1.10
    endif
    if showD > 0 and showD <> showP
        @drawDescriptor: showD, .y, .orange$, "gives duration"
        .y += 1.10
    endif
    if showP = 0 and showD = 0
        @drawDescriptor: 1, .y, .blue$, "not used by pitch or duration"
        .y += 1.10
    endif

    # ---- 2. from the contour to symbols ----
    if showP > 0
        @drawSymbols: showP, showPk, showP#, showPlo, showPhi, .l, if showD > 0 then .m1 else .r fi, .y, .blue$, "##Pitch symbols##   grey: contour, -1 to 1; bars: prime form"
    endif
    if showD > 0
        @drawSymbols: showD, showDk, showD#, showDlo, showDhi, if showP > 0 then .m2 else .l fi, .r, .y, .orange$, "##Duration symbols##   prime form, own grid"
    endif
    if showP > 0 or showD > 0
        .y += 1.20
    endif

    # ---- 3. the voices, in source time ----
    .h = max (0.38, min (0.62, 2.4 / nV))
    .top = widest * 1.25
    .fast = .fast * 1.3
    @caption: .l, .m1, .y, "##Pitch of every voice##   semitones, relative; x = source time (s)"
    @caption: .m2, .r, .y, "##Duration of every voice##   factor (log); x = source time (s)"
    for .v to nV
        .y1 = .y + (.v - 1) * .h
        @voiceColour: .v
        .c$ = voiceColour.c$
        @area: .l, .m1, .y1, .y1 + .h, 0, source_dur, -.top, .top
        @background: 0, source_dur, -.top, .top
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, source_dur, 0
        if widest >= 12
            Dotted line
            for .i from 1 to floor (widest / 12)
                Draw line: 0, 12 * .i, source_dur, 12 * .i
                Draw line: 0, -12 * .i, source_dur, -12 * .i
            endfor
            Solid line
        endif
        .was = undefined
        for .q from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
            .s = rSt# [.q]
            Paint rectangle: if rRest# [.q] then "{0.70, 0.70, 0.70}" else .c$ fi, rSrc# [.q], rSrc# [.q] + rDur# [.q], .s - 0.055 * .top, .s + 0.055 * .top
            if .was <> undefined and .was <> .s
                Colour: .c$
                Draw line: rSrc# [.q], .was, rSrc# [.q], .s
            endif
            .was = .s
        endfor
        @area: .l, .m1, .y1, .y1 + .h, 0, source_dur, -.top, .top
        Colour: "Black"
        One mark left: 0, "yes", "yes", "no", ""
        One mark left: widest, "no", "yes", "no", (if widest = round (widest) then string$ (widest) else fixed$ (widest, 1) fi)
        One mark left: -widest, "no", "yes", "no", (if widest = round (widest) then string$ (-widest) else fixed$ (-widest, 1) fi)
        if .v = nV
            @tick: source_dur, 6
            Marks bottom every: 1, tick.s, "yes", "yes", "no"
        endif
        @frame: .l, .m1, .y1, .y1 + .h

        @area: .m2, .r, .y1, .y1 + .h, 0, source_dur, -.fast, .fast
        @background: 0, source_dur, -.fast, .fast
        Colour: "{0.80, 0.80, 0.80}"
        Draw line: 0, 0, source_dur, 0
        for .q from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
            .s = ln (rOut# [.q] / rDur# [.q]) / ln (2)
            Paint rectangle: .c$, rSrc# [.q], rSrc# [.q] + rDur# [.q], 0, .s
            Paint rectangle: .c$, rSrc# [.q], rSrc# [.q] + rDur# [.q], .s - 0.03 * .fast, .s + 0.03 * .fast
        endfor
        @area: .m2, .r, .y1, .y1 + .h, 0, source_dur, -.fast, .fast
        Colour: "Black"
        One mark left: 0, "no", "yes", "no", "1"
        One mark left: 0.7 * .fast, "no", "yes", "no", fixed$ (2 ^ (0.7 * .fast), 2)
        One mark left: -0.7 * .fast, "no", "yes", "no", fixed$ (2 ^ (-0.7 * .fast), 2)
        if .v = nV
            @tick: source_dur, 6
            Marks bottom every: 1, tick.s, "yes", "yes", "no"
        endif
        @frame: .m2, .r, .y1, .y1 + .h
    endfor
    .y += nV * .h + 0.42

    # ---- 4. the voices, in output time ----
    .all = totalN / fs
    .h = max (0.34, min (0.50, 2.4 / nV))
    .height = nV * .h
    @tick: source_dur, 12
    .step = tick.s
    @caption: .l, .r, .y, "##Output time##   colour: transposition; numbers: seconds of the source, joined from voice to voice"
    @area: .l, .r, .y, .y + .height, 0, .all, nV, 0
    @background: 0, .all, nV, 0
    for .v to nV
        for .q from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
            @pitchColour: rSt# [.q]
            .a = vDl# [.v] + rOn# [.q]
            Paint rectangle: pitchColour.c$, .a, .a + rOut# [.q], .v - 0.52, .v - 0.10
        endfor
    endfor
    Colour: "Black"
    for .i from 0 to floor (source_dur / .step)
        .x = .i * .step
        .was = undefined
        for .v to nV
            .p = undefined
            for .q from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
                if .x >= rSrc# [.q] and .x < rSrc# [.q] + rDur# [.q]
                    .p = (.x - rSrc# [.q]) / rDur# [.q]
                    if vPlayed [.v] = 2 or vPlayed [.v] = 4
                        .p = 1 - .p
                    endif
                    .p = vDl# [.v] + rOn# [.q] + .p * rOut# [.q]
                endif
            endfor
            if .p <> undefined
                Colour: "Black"
                Draw line: .p, .v - 0.52, .p, .v - 0.10
                Text special: .p, "centre", .v - 0.72, "half", "Times", 6, "0", string$ (.x)
                if .was <> undefined
                    Colour: "{0.60, 0.60, 0.60}"
                    Draw line: .was, .v - 1.10, .p, .v - 0.90
                    Draw line: .p, .v - 0.60, .p, .v - 0.52
                endif
            endif
            .was = .p
        endfor
    endfor
    for .v to nV
        @area: .l, .r, .y + (.v - 1) * .h, .y + .v * .h, 0, 1, 0, 1
        @voiceColour: .v
        Paint rectangle: voiceColour.c$, -0.014, -0.004, 0.10, 0.52
        Colour: "Black"
        Text special: -0.026, "centre", 0.31, "half", "Times", 7, "0", string$ (.v)
    endfor
    @area: .l, .r, .y, .y + .height, 0, .all, nV, 0
    Colour: "Black"
    @tick: .all, 10
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @frame: .l, .r, .y, .y + .height
    .y += .height + 0.42

    # ---- 5. time map ----
    @caption: .l, .m1, .y, "##Time map##   where in the source is every voice?"
    @area: .l, .m1, .y, .y + 1.35, 0, .all, 0, source_dur
    @background: 0, .all, 0, source_dur
    Colour: "{0.75, 0.75, 0.75}"
    Dotted line
    Draw line: 0, 0, source_dur, source_dur
    Solid line
    Line width: 1.5
    for .v to nV
        @voiceColour: .v
        Colour: voiceColour.c$
        for .q from vFrom [.v] + 1 to vFrom [.v] + vCells [.v]
            .a = vDl# [.v] + rOn# [.q]
            if vPlayed [.v] = 2 or vPlayed [.v] = 4
                Draw line: .a, rSrc# [.q] + rDur# [.q], .a + rOut# [.q], rSrc# [.q]
            else
                Draw line: .a, rSrc# [.q], .a + rOut# [.q], rSrc# [.q] + rDur# [.q]
            endif
        endfor
    endfor
    Line width: 1
    @area: .l, .m1, .y, .y + 1.35, 0, .all, 0, source_dur
    Colour: "Black"
    @tick: .all, 6
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @tick: source_dur, 5
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Output time (s)"
    Text left: "yes", "Source time (s)"
    @frame: .l, .m1, .y, .y + 1.35

    # ---- 6. result ----
    selectObject: result_id
    .m = Get absolute extremum: 0, 0, "None"
    .m = max (1e-6, .m) * 1.05
    @caption: .m2, .r, .y, "##Result##   " + if nOut = 1 then "mono" else if nOut = 2 then "left above, right below" else string$ (nOut) + " channels, 1 above" fi fi
    for .c to nOut
        selectObject: result_id
        .one = Extract one channel: .c
        Font size: 7
        Select inner viewport: .m2, .r, .y + (.c - 1) * 1.35 / nOut, .y + .c * 1.35 / nOut
        Colour: "{0.20, 0.50, 0.80}"
        Draw: 0, 0, -.m, .m, "no", "Curve"
        removeObject: .one
    endfor
    @area: .m2, .r, .y, .y + 1.35, 0, .all, 0, 1
    Colour: "Black"
    @tick: .all, 6
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Output time (s)"
    @frame: .m2, .r, .y, .y + 1.35
    .y += 1.35 + 0.55

    # ---- 7. summary ----
    .rows = ceiling (nV / 4)
    .high = 0.52 + 0.17 * .rows
    @area: .l, .r, .y, .y + .high, 0, 1, 0, .high
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, .high
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.015, "left", .high - 0.13, "half", "##" + string$ (nEvents) + " symbolic events, " + string$ (nV) + if nV = 1 then " voice" else " voices" fi + "##  |  Transposition " + fixed$ (lowSt, 1) + " to " + fixed$ (highSt, 1) + " st  |  Source " + fixed$ (source_dur, 2) + " s, result " + fixed$ (.all, 2) + " s  |  " + if tMode = 2 then "Synchronized" else "Free" fi + "  |  Realization: " + realName$# [engine]
    Text: 0.015, "left", .high - 0.32, "half", "Grids: pitch " + (if pSeg = 1 then string$ (pGrid) + " ms" else "adaptive" fi) + ", duration " + (if dSeg = 1 then string$ (dGrid) + " ms" else "adaptive" fi) + "  |  Inversion: " + axisName$# [axis] + "  |  " + (if policy = 1 then "Retrograde with durations" else "Retrograde on the same grid" fi) + "  |  Seed " + string$ (seedValue) + "  |  " + string$ (warnCount) + " note(s)"
    for .v to nV
        .x = 0.015 + 0.25 * ((.v - 1) mod 4)
        .z = .high - 0.51 - 0.17 * floor ((.v - 1) / 4)
        @voiceColour: .v
        Paint rectangle: voiceColour.c$, .x, .x + 0.012, .z - 0.04, .z + 0.04
        Colour: "{0.25, 0.25, 0.35}"
        Text special: .x + 0.018, "left", .z, "half", "Times", 6, "0", string$ (.v) + " " + vLabel$ [.v]
    endfor
    @frame: .l, .r, .y, .y + .high
    Font size: 10
    Select outer viewport: 0, 8, 0, .y + .high + 0.15
endproc
