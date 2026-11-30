# ============================================================
# Praat AudioTools - Gestural_Interplay.praat
# Gestural Interplay
# Similarity counterpoint for 2-4 voices of whole recorded gestures:
# Matched groups or Active (independent) counterpoint
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.2 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# WHAT THIS DOES
#   Native Praat engine of the Gestural Mirror proof of concept (Python) and of its
#   four-voice Phase 1 engine; companion of Gestural_Counterpoint.praat v1.2, which stays
#   the focused two-corpus tool. Every audio file of a voice folder is ONE gesture.
#   Gestures are described by their RMS envelope only. The audio is never transformed:
#   no stretch, pitch shift, filter, reversal or per-gesture gain. Gestures are selected,
#   copied whole by sample index and positioned; the only amplitude changes are 7 ms
#   boundary fades, one gain per voice (level policy + manual trim), the pan coefficients
#   and ONE common safety gain.
#
# SOURCES
#   Voice_folders: 2-4 folders separated by ; (Voice A first); their number IS the number
#   of voices. Empty: one folder dialog per voice after OK; after Voice B, Cancel = no more.
#
# ANALYSIS (identical to the Python POC), through a session cache
#   Stereo files: mean of the channels. Other rates: native port of scipy resample_poly.
#   RMS in 20 ms blocks, Gaussian smoothing sigma 2 blocks (scipy, reflect), 64 points,
#   shape = z-score of log10(envelope + 1e-4), peak position, RMS.
#   Feature cache: Table "Gestural_Interplay_cache" (features only), reused while
#   Praat is open; key = path + sample count + rate + output rate + analysis settings.
#   Audio cache (separate): resampled mono gestures as Sounds "GCE_audio_<n>" indexed by
#   Table "Gestural_Interplay_audio_cache"; key = path + sample count + rate +
#   output rate; least-recently-used eviction above Audio cache MB (8 bytes per sample).
#   Native-rate files are never resampled and not cached (reading them is cheap).
#   Nothing is written to disk. By default both caches are removed at the end of the run
#   (only the result stays); tick "Keep caches between runs" for fast repeated runs. Praat cannot read file dates or a LongSound's channel
#   count: a recording overwritten with the same length and rate is NOT detected - use
#   Cache action: Clear all caches. Features stay computed on the output-rate audio, as in
#   the POC (native-rate features would change the shapes by up to 0.2 z and could change
#   the matching), so a cold run still resamples every off-rate file once.
#
# SCHEDULING
#   Matched groups (Python POC render): Voice A in corpus order; one gesture per voice per
#     group by EXACT Hungarian assignment of the cost
#       0.70 shape + 0.15 peak + 0.12 |ln dur ratio| + 0.03 level term
#     Level term: relative (default) = 3 x |difference of the two gestures' level ranks in
#     their own libraries| (10th-90th percentile of gesture RMS in dB), so recording level
#     does not steer the choice; absolute (POC) = min(|ln RMS ratio|, 3).
#     Reference = every voice against Voice A; Distributed = sum of ALL pairwise costs,
#     solved exactly voice by voice until nothing changes. Peak-aligned staggered
#     entrances; next group after the longest member + 0.17 s.
#   Active counterpoint (Python dense POC): Voice A in corpus order (gap 0.22 s); every
#     other voice keeps its own cursor and time line and picks, at each entrance, the
#     gesture whose RMS shape correlates best with the local contour of the context
#     (Reference: Voice A; Distributed: Voice A + the other voices as placed).
#     Density: Target voice occupancy (default 65 %, 100 = POC) and Maximum concurrent
#     voices - scheduling constraints only; a placed gesture is never cut.
#   Duration_target_s (default 45 s; 0 = the whole Voice A corpus, as in the POC).
#
# LEVEL POLICY (one gain per voice, after selection and timing, then trims, then safety)
#   Common safety gain only (the POC) | Active-region RMS matching to Voice A |
#   Corpus-balanced RMS (default): each rendered voice to the median of the voices'
#   active-region levels | Corpus reference level: each voice corrected by the difference
#   between its LIBRARY's median gesture RMS (dB, gestures above -90 dBFS) and the median
#   of the libraries' medians - a property of the recordings, independent of what was
#   selected; Voice A is then analysed completely.
#   Limited to +/- RMS_match_limit_dB; manual trim per voice (default 0 dB).
#   Safety gain: g = min(1, 0.95 / max(peak of every voice, peak of the mix)).
#
# VALIDATION (Advanced > Validation folder; 2 voices)
#   Against the POC outputs (Gestural_Mirror_*): Matched groups needs level term absolute,
#   target 0, rate 44100 (+ control rotation 8); Active needs occupancy 100, target 0,
#   rate 44100. Python keeps audio in float32, Praat in double: about 1 LSB at 24 bit.
#
# OUTPUT
#   Sound "Gestural_Interplay" (stereo, equal-power pan), optional voice Sounds
#   and shuffled control (groups), events Table; optional export (24-bit mix, voices,
#   multichannel WAV channel k = voice k, events CSV). Praat 7 asks permission to write.
#   The Info window ends with the time taken by every stage.
#
# Requires Praat 6.2 or newer. Tested on 6.4.06 and 7.0.
#
# Changelog v2.2 (2026):
#   - Persistent in-session audio cache of resampled gestures (LRU, budget, hit/miss/
#     eviction counts); Cache action: keep / clear analysis / clear audio / clear all.
#   - Global clock: stage times plus cache-lookup and resampling totals in the report.
#   - Corpus reference level policy; default level policy Corpus-balanced RMS.
#   - Only the result stays in the object list by default (caches kept only on request;
#     events Table only with Create_voice_Sounds).
#   - Loudness report: source-library vs selected vs rendered statistics, final gains,
#     limits, residual spread, final peak and L/R RMS.
# Changelog v2.1 (2026):
#   - Renamed (from Gestural_Counterpoint_2); Active counterpoint (native, validated
#     against the Python engine and the dense POC) with occupancy / concurrency control.
#   - Session analysis cache + Clear; resampled audio reused in the render; per-stage times.
#   - Corpus-balanced level policy and per-voice trims; relative level term (default).
#   - Default duration 45 s; second dialogs split (matching and timing / mix, output, cache).
# Changelog v2.0 (2026): native port of the Python Phase 1 engine (Matched groups).
# ============================================================

form Gestural Interplay
    comment === SOURCES: 2-4 folders, one per voice (empty = choose them after OK) ===
    sentence Voice_folders_(A;B;C;D_separated_by_;)
    comment === COMPOSITION ===
    optionmenu Scheduling: 2
        option Matched groups
        option Active counterpoint (independent voices)
    optionmenu Network: 2
        option Reference (every voice related to Voice A)
        option Distributed (all voice pairs)
    optionmenu Reuse_policy: 1
        option No repetition
        option Repeat after exhaustion
        option Limited reuse
    real Duration_target_s 45.0
    optionmenu Level_policy: 3
        option Common safety gain only
        option Active-region RMS matching to Voice A
        option Corpus-balanced RMS (median of rendered voices)
        option Corpus reference level (median source level per library)
    comment === OUTPUT ===
    boolean Shuffled_control 0
    boolean Create_voice_Sounds 0
    boolean Export_files 0
    boolean Edit_matching_and_timing 0
    boolean Edit_mix_output_and_cache 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

nv = 0
scriptTitle$ = "Gestural Interplay"

# spaces, surrounding quotes and trailing slashes removed (as in TimeLine Composer)
procedure gcTrim: .s$
    .s$ = replace_regex$ (.s$, "^[ \t]+", "", 1)
    .s$ = replace_regex$ (.s$, "[ \t]+$", "", 1)
    .s$ = replace_regex$ (.s$, "^""", "", 1)
    .s$ = replace_regex$ (.s$, """$", "", 1)
    .s$ = replace_regex$ (.s$, "[/\\]+$", "", 1)
    .out$ = .s$
endproc

# ---------------- Voice folders: typed list (A;B;C;D) or one dialog per voice ----------------
voiceName$[1] = "A"
voiceName$[2] = "B"
voiceName$[3] = "C"
voiceName$[4] = "D"
@gcTrim: voice_folders$
pathText$ = gcTrim.out$
if pathText$ <> ""
    nTyped = 0
    rest$ = pathText$ + ";"
    while index (rest$, ";") > 0
        p = index (rest$, ";")
        @gcTrim: left$ (rest$, p - 1)
        if gcTrim.out$ <> ""
            nTyped = nTyped + 1
            typedDir$[nTyped] = gcTrim.out$
        endif
        rest$ = mid$ (rest$, p + 1, length (rest$) - p)
    endwhile
    if nTyped < 2 or nTyped > 4
        exitScript: "Voice_folders lists " + string$ (nTyped) + " folder(s); give 2, 3 or 4 folders separated by ; (Voice A first),"
            ... + " or leave the field empty to choose them in dialogs."
    endif
    nv = nTyped
    for v from 1 to nv
        voiceDir$[v] = typedDir$[v]
    endfor
else
    # one dialog per voice; after Voice B, Cancel means "no more voices"
    browsing = 1
    while browsing and nv < 4
        v = nv + 1
        f$ = chooseFolder$: scriptTitle$ + ": choose the folder of Voice " + voiceName$[v]
            ... + (if v > 2 then " (Cancel = only " + string$ (nv) + " voices)" else "" fi)
        @gcTrim: f$
        if gcTrim.out$ = ""
            if v <= 2
                exitScript: "Cancelled at the Voice " + voiceName$[v] + " folder - nothing was done."
                    ... + " (Or type 2-4 folders in Voice_folders, separated by ;)"
            endif
            browsing = 0
        else
            nv = v
            voiceDir$[v] = gcTrim.out$
        endif
    endwhile
endif

# ---------------- Second dialogs: defaults (POC values where the POC defined them) ----------------
shape_weight = 0.70
peak_weight = 0.15
duration_weight = 0.12
rms_weight = 0.03
level_term = 1
entrance_spacing_s = 0.15
group_gap_s = 0.17
tail_s = 0.4
reuse_limit = 2
control_rotation = 0
target_voice_occupancy = 65
maximum_concurrent_voices = 4
output_sampling_rate_Hz = 0
fade_ms = 7.0
safety_peak = 0.95
if nv = 2
    pan_A = -100
    pan_B = 100
    pan_C = 0
    pan_D = 0
elsif nv = 3
    pan_A = -100
    pan_B = 0
    pan_C = 100
    pan_D = 0
else
    pan_A = -100
    pan_B = -33.3
    pan_C = 33.3
    pan_D = 100
endif
trim_A_dB = 0
trim_B_dB = 0
trim_C_dB = 0
trim_D_dB = 0
rms_match_limit_dB = 24
use_analysis_cache = 1
keep_caches_between_runs = 0
cache_action = 1
audio_cache_MB = 200
output_folder$ = ""
validation_folder$ = ""
# >>> ADVANCED DIALOG
if edit_matching_and_timing
    beginPause: scriptTitle$ + " - matching and timing"
        comment: "Matching cost weights (default 0.70 shape, 0.15 peak, 0.12 duration, 0.03 level)"
        real: "Shape weight", shape_weight
        real: "Peak weight", peak_weight
        real: "Duration weight", duration_weight
        real: "Rms weight", rms_weight
        choice: "Level term", level_term
            option: "Relative: level rank within each library (recording level ignored)"
            option: "Absolute RMS ratio (the original POC)"
        comment: "Matched groups (default gap 0.17 s, tail 0.4 s; spacing acts among B, C, D)"
        real: "Entrance spacing s", entrance_spacing_s
        real: "Group gap s", group_gap_s
        real: "Tail s", tail_s
        natural: "Reuse limit", reuse_limit
        integer: "Control rotation", control_rotation
        comment: "Active counterpoint density (100 = the POC's continuous voices; 4 = no limit)"
        real: "Target voice occupancy", target_voice_occupancy
        natural: "Maximum concurrent voices", maximum_concurrent_voices
    clicked = endPause: "Cancel", "OK", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
endif
if edit_mix_output_and_cache
    beginPause: scriptTitle$ + " - mix, output and cache"
        comment: "Output rate (0 = most common source rate); fades (default 7 ms); safety peak (0.95)"
        real: "Output sampling rate Hz", output_sampling_rate_Hz
        real: "Fade ms", fade_ms
        real: "Safety peak", safety_peak
        comment: "Pan per voice (-100 left ... +100 right) and manual level trim per voice (dB, default 0)"
        real: "Pan A", pan_A
        real: "Pan B", pan_B
        real: "Pan C", pan_C
        real: "Pan D", pan_D
        real: "Trim A dB", trim_A_dB
        real: "Trim B dB", trim_B_dB
        real: "Trim C dB", trim_C_dB
        real: "Trim D dB", trim_D_dB
        real: "Rms match limit dB", rms_match_limit_dB
        comment: "Caches (off = only the result stays in the object list; on = faster repeated runs)"
        boolean: "Keep caches between runs", keep_caches_between_runs
        boolean: "Use analysis cache", use_analysis_cache
        real: "Audio cache MB", audio_cache_MB
        choice: "Cache action", cache_action
            option: "Keep caches"
            option: "Clear analysis cache"
            option: "Clear audio cache"
            option: "Clear all caches"
        comment: "Export folder (empty = choose it after OK when Export_files is on)"
        sentence: "Output folder", output_folder$
        comment: "Validation (2 voices): folder with reference Gestural_Mirror_* outputs; empty = off"
        sentence: "Validation folder", validation_folder$
    clicked = endPause: "Cancel", "OK", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
endif
# <<< ADVANCED DIALOG

# ---------------- Fixed POC analysis constants ----------------
rmsWindowMs = 20
smoothSigma = 2
nEnv = 64
rmsCap = 3
peakAlignMin = -0.35
peakAlignMax = 2.4
peakAlignFrac = 0.5
copyPenalty = 0.001
tieEps = 1e-9
# Active counterpoint (dense POC)
refGap = 0.22
activeStart = 0.55
activeStagger = 0.9
activeEndMargin = 1.2
activeMaxDur = 5.2
activePrefDur = 2.3
activeDurPenalty = 0.04
activeGap = 0.10
activeCycleStep = 0.085
activeCycleLen = 4
activeTail = 1.0
restStep = 0.10
voicePan[1] = pan_A
voicePan[2] = pan_B
voicePan[3] = pan_C
voicePan[4] = pan_D
voiceTrim[1] = trim_A_dB
voiceTrim[2] = trim_B_dB
voiceTrim[3] = trim_C_dB
voiceTrim[4] = trim_D_dB
activeMode = scheduling = 2
schedName$ = if activeMode then "Active counterpoint" else "Matched groups" fi
networkName$ = if network = 1 then "Reference" else "Distributed" fi
reuseName$ = if reuse_policy = 1 then "No repetition" else if reuse_policy = 2 then "Repeat after exhaustion" else "Limited reuse (" + string$ (reuse_limit) + ")" fi fi
levelName$ = if level_policy = 1 then "Common safety gain only" else if level_policy = 2 then "Active-region RMS matching to Voice A + common safety gain" else if level_policy = 3 then "Corpus-balanced RMS (median of rendered voices) + common safety gain" else "Corpus reference level (median source gesture level per library) + common safety gain" fi fi fi
levelTermName$ = if level_term = 1 then "relative level rank within each library" else "absolute RMS ratio (POC)" fi
occupancyTarget = target_voice_occupancy / 100

# ---------------- Parameter checks ----------------
warnN = 0
procedure gcWarn: .msg$
    warnN = warnN + 1
    warnLine$[warnN] = .msg$
endproc
errs$ = ""
for v from 1 to nv
    if not folderExists (voiceDir$[v])
        errs$ = errs$ + newline$ + "  - Voice " + voiceName$[v] + " folder not found: " + voiceDir$[v]
    endif
endfor
for v from 1 to nv
    for u from 1 to v - 1
        if voiceDir$[u] = voiceDir$[v] and voiceDir$[v] <> ""
            @gcWarn: "Voices " + voiceName$[u] + " and " + voiceName$[v] + " use the same folder: a gesture may be matched with itself."
        endif
    endfor
endfor
if shape_weight < 0 or peak_weight < 0 or duration_weight < 0 or rms_weight < 0
    errs$ = errs$ + newline$ + "  - Matching weights must be >= 0."
endif
if shape_weight + peak_weight + duration_weight + rms_weight <= 0
    errs$ = errs$ + newline$ + "  - At least one matching weight must be > 0."
endif
if output_sampling_rate_Hz < 0 or (output_sampling_rate_Hz > 0 and output_sampling_rate_Hz < 1000)
    errs$ = errs$ + newline$ + "  - Output sampling rate must be 0 (automatic) or at least 1000 Hz."
endif
if safety_peak <= 0 or safety_peak > 1
    errs$ = errs$ + newline$ + "  - Safety peak must lie in (0, 1]."
endif
for v from 1 to nv
    if voicePan[v] < -100 or voicePan[v] > 100
        errs$ = errs$ + newline$ + "  - Pan " + voiceName$[v] + " must lie in -100..+100."
    endif
    if abs (voiceTrim[v]) > 24
        errs$ = errs$ + newline$ + "  - Trim " + voiceName$[v] + " must lie in -24..+24 dB."
    endif
endfor
if fade_ms < 0
    errs$ = errs$ + newline$ + "  - Fade ms must be >= 0."
endif
if group_gap_s < 0 or tail_s < 0 or entrance_spacing_s < 0
    errs$ = errs$ + newline$ + "  - Group gap, tail and entrance spacing must be >= 0."
endif
if duration_target_s < 0
    errs$ = errs$ + newline$ + "  - Duration target must be >= 0 (0 = whole Voice A corpus)."
endif
if rms_match_limit_dB <= 0
    errs$ = errs$ + newline$ + "  - RMS match limit must be > 0 dB."
endif
if target_voice_occupancy < 10 or target_voice_occupancy > 100
    errs$ = errs$ + newline$ + "  - Target voice occupancy must lie in 10..100 %."
endif
if maximum_concurrent_voices < 1
    errs$ = errs$ + newline$ + "  - Maximum concurrent voices must be at least 1."
endif
if audio_cache_MB < 0
    errs$ = errs$ + newline$ + "  - Audio cache MB must be >= 0 (0 = no audio cache)."
endif
if export_files
    @gcTrim: output_folder$
    outDir$ = gcTrim.out$
    if outDir$ = "" and errs$ = ""
        # asked now, so the computation can run unattended
        outDir$ = chooseFolder$: scriptTitle$ + ": choose the folder for the exported files"
        @gcTrim: outDir$
        outDir$ = gcTrim.out$
    endif
    if outDir$ = ""
        errs$ = errs$ + newline$ + "  - Export_files is on but no export folder was chosen (nothing was written)."
    elsif not folderExists (outDir$)
        errs$ = errs$ + newline$ + "  - Export folder not found: " + outDir$
    else
        for v from 1 to nv
            if outDir$ = voiceDir$[v]
                errs$ = errs$ + newline$ + "  - The export folder is the Voice " + voiceName$[v] + " source folder; choose another one"
                    ... + " (source folders are only read, never written to)."
            endif
        endfor
    endif
endif
@gcTrim: validation_folder$
pocDir$ = gcTrim.out$
if pocDir$ <> "" and nv <> 2
    @gcWarn: "Validation needs exactly 2 voices; it is skipped."
    pocDir$ = ""
endif
if pocDir$ <> ""
    if not folderExists (pocDir$)
        errs$ = errs$ + newline$ + "  - Validation folder not found: " + pocDir$
    endif
endif
if errs$ <> ""
    exitScript: scriptTitle$ + " - please correct:" + errs$
endif
if activeMode and shuffled_control
    @gcWarn: "Shuffled control exists for Matched groups only; it is skipped in Active counterpoint."
endif

clearinfo
appendInfoLine: scriptTitle$, " v2.2 - ", nv, " voices, ", schedName$, ", ", networkName$, ", ", reuseName$
stopwatch
# one global clock: Praat's stopwatch resets on every read, so every timer reads it here
clockNow = 0
lastStageClock = 0
procedure gcClock
    clockNow = clockNow + stopwatch
endproc
nStage = 0
procedure gcStage: .name$
    @gcClock
    nStage = nStage + 1
    stageName$[nStage] = .name$
    stageTime[nStage] = clockNow - lastStageClock
    lastStageClock = clockNow
endproc
tResample = 0
tLookup = 0

# ============================================================
# PROCEDURES
# ============================================================

# Python-style round(): halves go to the even neighbour
procedure gcRoundEven: .x
    .f = floor (.x)
    .d = .x - .f
    if .d > 0.5
        .r = .f + 1
    elsif .d < 0.5
        .r = .f
    else
        .r = if .f mod 2 = 0 then .f else .f + 1 fi
    endif
endproc

procedure gcGcd: .a, .b
    .x = .a
    .y = .b
    while .y > 0
        .t = .x mod .y
        .x = .y
        .y = .t
    endwhile
    .g = .x
endproc

# Natural sort key, equivalent to Python's re.split(r"(\d+)") key:
# text runs lower-cased, digit runs compared as integers
procedure gcNaturalKey: .s$
    .s$ = replace_regex$ (.s$, "([A-Z])", "\L\1", 0)
    .sep$ = unicode$ (1)
    .key$ = ""
    .rest$ = .s$
    .done = 0
    while not .done
        .p = index_regex (.rest$, "[0-9]")
        if .p = 0
            .key$ = .key$ + .rest$ + .sep$
            .done = 1
        else
            .key$ = .key$ + left$ (.rest$, .p - 1) + .sep$
            .rest$ = mid$ (.rest$, .p, length (.rest$) - .p + 1)
            .q = index_regex (.rest$, "[^0-9]")
            if .q = 0
                .num$ = .rest$
                .rest$ = ""
            else
                .num$ = left$ (.rest$, .q - 1)
                .rest$ = mid$ (.rest$, .q, length (.rest$) - .q + 1)
            endif
            while length (.num$) > 1 and left$ (.num$, 1) = "0"
                .num$ = mid$ (.num$, 2, length (.num$) - 1)
            endwhile
            while length (.num$) < 24
                .num$ = "0" + .num$
            endwhile
            .key$ = .key$ + .num$ + .sep$
        endif
    endwhile
endproc

# Audio files of one folder (top level), natural order; fills fName$[v, k], fPath$[v, k], nFile[v]
procedure gcListFolder: .v, .dir$
    .lst = Create Strings as file list: "gc_list", .dir$ + "/*"
    .n = Get number of strings
    .join$ = ""
    .cnt = 0
    nOtherFiles[.v] = 0
    for .i from 1 to .n
        selectObject: .lst
        .name$ = Get string: .i
        if left$ (.name$, 1) <> "."
            .dot = rindex (.name$, ".")
            .ext$ = ""
            if .dot > 0
                .ext$ = replace_regex$ (mid$ (.name$, .dot + 1, length (.name$) - .dot), "([A-Z])", "\L\1", 0)
            endif
            if .ext$ <> "" and index ("|wav|wave|aif|aiff|aifc|flac|", "|" + .ext$ + "|") > 0
                @gcNaturalKey: .name$
                .join$ = .join$ + (if .cnt > 0 then newline$ else "" fi) + gcNaturalKey.key$ + tab$ + .name$
                .cnt = .cnt + 1
            else
                nOtherFiles[.v] = nOtherFiles[.v] + 1
            endif
        endif
    endfor
    removeObject: .lst
    nFile[.v] = .cnt
    if .cnt > 0
        .srt = Create Strings as tokens: .join$, newline$
        Sort
        for .i from 1 to .cnt
            .s$ = Get string: .i
            .t = index (.s$, tab$)
            fName$[.v, .i] = mid$ (.s$, .t + 1, length (.s$) - .t)
            fPath$[.v, .i] = .dir$ + "/" + fName$[.v, .i]
        endfor
        removeObject: .srt
    endif
endproc

# Sampling rate without reading the samples (undefined if unreadable)
procedure gcProbeRate: .path$
    .rate = undefined
    .n = 0
    .marker = Create Sound from formula: "gc_marker", 1, 0, 0.001, 1000, "0"
    nocheck Open long sound file: .path$
    if selected () <> .marker
        if numberOfSelected ("LongSound") = 1
            .rate = Get sampling frequency
            .n = Get number of samples
        endif
        .nSel = numberOfSelected ()
        for .i from 1 to .nSel
            .rid[.i] = selected (.i)
        endfor
        for .i from 1 to .nSel
            removeObject: .rid[.i]
        endfor
    endif
    removeObject: .marker
endproc

# Port of scipy.signal.resample_poly (window kaiser 5.0, padtype constant 0)
# .src: mono Sound at .srIn -> .out: mono Sound at .srOut with ceil(n * up / down) samples
procedure gcResamplePoly: .src, .srIn, .srOut
    .out = 0
    .exact = 1
    if .srIn <> round (.srIn) or .srOut <> round (.srOut)
        # non-integer rates: Praat's own sinc resampling (reported)
        selectObject: .src
        .out = Resample: .srOut, 50
        .exact = 0
    else
        @gcGcd: .srIn, .srOut
        .up = .srOut / gcGcd.g
        .dn = .srIn / gcGcd.g
        .maxRate = max (.up, .dn)
        .half = 10 * .maxRate
        .nt = 2 * .half + 1
        .npp = .dn - (.half mod .dn)
        .npr = floor ((.half + .npp) / .dn)
        .lh = .npp + .nt
        # the filter only depends on the rate pair: cache it
        .key$ = string$ (.srIn) + ">" + string$ (.srOut)
        .hp = 0
        for .k from 1 to nKernel
            if kernelKey$[.k] = .key$
                .hp = kernelId[.k]
            endif
        endfor
        if .hp = 0
            .hraw = Create Sound from formula: "gc_fir", 1, 0, .nt, 1,
                ... "(1 / .maxRate) * sincpi ((1 / .maxRate) * (col - 1 - .half)) * besselI (0, 5 * sqrt (1 - ((col - 1 - .half) / .half) ^ 2)) / besselI (0, 5)"
            .sum = 0
            for .k from 1 to .nt
                .hv = Get value at sample number: 1, .k
                .sum = .sum + .hv
            endfor
            .hp = Create Sound from formula: "gc_fir_pad", 1, 0, .lh, 1,
                ... "if col <= .npp then 0 else object [.hraw, 1, col - .npp] / .sum * .up fi"
            removeObject: .hraw
            nKernel = nKernel + 1
            kernelKey$[nKernel] = .key$
            kernelId[nKernel] = .hp
        endif
        selectObject: .src
        .nIn = Get number of samples
        .nOut = ceiling (.nIn * .up / .dn)
        .out = Create Sound from formula: "gc_resampled", 1, 0, .nOut / .srOut, .srOut, "0"
        .nPass = ceiling (.lh / .up) + 1
        for .j from 0 to .nPass - 1
            Formula: "self + object [.hp, 1, (col - 1 + .npr) * .dn - (floor ((col - 1 + .npr) * .dn / .up) - .j) * .up + 1]
                ... * object [.src, 1, floor ((col - 1 + .npr) * .dn / .up) - .j + 1]"
        endfor
    endif
endproc

# ---------------- Audio cache (resampled mono gestures, across runs) ----------------
# Index Table "Gestural_Interplay_audio_cache" + Sounds "GCE_audio_<n>" in the
# object list. Only files whose rate differs from the output rate are cached (native-rate
# files are read directly; reading is cheap, resampling is not). Least recently used
# entries are evicted when the budget (Audio cache MB, 8 bytes per sample) is exceeded.
procedure gcFindSound: .name$
    .id = 0
    nocheck selectObject: "Sound " + .name$
    if numberOfSelected () = 1
        .id = selected ()
    endif
endproc

procedure gcAudioDropRow: .row
    selectObject: audioTab
    .nr = Get number of rows
    if .nr > 1
        Remove row: .row
    else
        removeObject: audioTab
        audioTab = Create Table with column names: audioCacheName$, 0, "key name samples orig_sr channels last_used uid"
    endif
endproc

procedure gcAudioFind: .key$
    @gcClock
    .t0 = clockNow
    .id = 0
    if audioTab
        selectObject: audioTab
        .row = Search column: "key", .key$
        if .row > 0
            .name$ = Get value: .row, "name"
            .origSr = Get value: .row, "orig_sr"
            .ch = Get value: .row, "channels"
            @gcFindSound: .name$
            if gcFindSound.id
                .id = gcFindSound.id
                useClock = useClock + 1
                selectObject: audioTab
                Set numeric value: .row, "last_used", useClock
            else
                # the Sound was removed by hand: forget the entry
                @gcAudioDropRow: .row
            endif
        endif
    endif
    @gcClock
    tLookup = tLookup + (clockNow - .t0)
endproc

procedure gcAudioTotal
    .samples = 0
    if audioTab
        selectObject: audioTab
        .nr = Get number of rows
        for .i from 1 to .nr
            .x = Get value: .i, "samples"
            .samples = .samples + .x
        endfor
    endif
endproc

# keep .id in the cache (renamed); .kept = 0 if it alone exceeds the budget
procedure gcAudioPut: .key$, .id, .n, .origSr, .ch
    .kept = 0
    if audioTab and .n <= audioBudgetSamples
        @gcAudioTotal
        .total = gcAudioTotal.samples
        selectObject: audioTab
        .nr = Get number of rows
        while .total + .n > audioBudgetSamples and .nr > 0
            .lru = 1
            .lruT = Get value: 1, "last_used"
            for .i from 2 to .nr
                .t = Get value: .i, "last_used"
                if .t < .lruT
                    .lru = .i
                    .lruT = .t
                endif
            endfor
            .nm$ = Get value: .lru, "name"
            .ns = Get value: .lru, "samples"
            @gcFindSound: .nm$
            if gcFindSound.id
                removeObject: gcFindSound.id
            endif
            @gcAudioDropRow: .lru
            .total = .total - .ns
            audioEvictions = audioEvictions + 1
            selectObject: audioTab
            .nr = Get number of rows
        endwhile
        audioUid = audioUid + 1
        useClock = useClock + 1
        selectObject: .id
        Rename: "GCE_audio_" + string$ (audioUid)
        selectObject: audioTab
        Append row
        .r = Get number of rows
        Set string value: .r, "key", .key$
        Set string value: .r, "name", "GCE_audio_" + string$ (audioUid)
        Set numeric value: .r, "samples", .n
        Set numeric value: .r, "orig_sr", .origSr
        Set numeric value: .r, "channels", .ch
        Set numeric value: .r, "last_used", useClock
        Set numeric value: .r, "uid", audioUid
        .kept = 1
    endif
endproc

# Read one file as a mono Sound at the output rate fs (.id = 0 on failure).
# .akey$ (non-empty only for files at another rate) = audio-cache identity.
# .tmp = 1: the caller removes .id after use; 0: it belongs to the audio cache.
procedure gcReadMono: .path$, .akey$
    .id = 0
    .tmp = 1
    .err$ = ""
    .origSr = 0
    .ch = 0
    .resampled = 0
    .fromCache = 0
    if .akey$ <> "" and audioTab
        @gcAudioFind: .akey$
        if gcAudioFind.id
            .id = gcAudioFind.id
            .tmp = 0
            .origSr = gcAudioFind.origSr
            .ch = gcAudioFind.ch
            .resampled = 1
            .fromCache = 1
            audioHits = audioHits + 1
            resampleAvoided = resampleAvoided + 1
        endif
    endif
    if not .fromCache
        .marker = Create Sound from formula: "gc_marker", 1, 0, 0.001, 1000, "0"
        nocheck Read from file: .path$
        .ok = selected () <> .marker
        .snd = 0
        if .ok
            if numberOfSelected () = 1 and numberOfSelected ("Sound") = 1
                .snd = selected ("Sound")
            else
                .nSel = numberOfSelected ()
                for .i from 1 to .nSel
                    .rid[.i] = selected (.i)
                endfor
                for .i from 1 to .nSel
                    removeObject: .rid[.i]
                endfor
            endif
        endif
        removeObject: .marker
        if not .ok
            .err$ = "unreadable"
        elsif .snd = 0
            .err$ = "not a single Sound"
        else
            selectObject: .snd
            .origSr = Get sampling frequency
            .ch = Get number of channels
            .n = Get number of samples
            if .ch > 1
                .frm$ = "("
                for .c from 1 to .ch
                    .frm$ = .frm$ + (if .c > 1 then " + " else "" fi) + "object [.snd, " + string$ (.c) + ", col]"
                endfor
                .frm$ = .frm$ + ") / " + string$ (.ch)
                .mono = Create Sound from formula: "gc_mono", 1, 0, .n / .origSr, .origSr, .frm$
                removeObject: .snd
            else
                .mono = .snd
            endif
            if .origSr <> fs
                if audioTab
                    audioMisses = audioMisses + 1
                endif
                @gcClock
                .t0 = clockNow
                @gcResamplePoly: .mono, .origSr, fs
                @gcClock
                tResample = tResample + (clockNow - .t0)
                nResampleOps = nResampleOps + 1
                removeObject: .mono
                .mono = gcResamplePoly.out
                .resampled = 1
                if not gcResamplePoly.exact
                    nInexactResample = nInexactResample + 1
                endif
                if .akey$ <> "" and audioTab
                    selectObject: .mono
                    .nOut = Get number of samples
                    @gcAudioPut: .akey$, .mono, .nOut, .origSr, .ch
                    .tmp = not gcAudioPut.kept
                endif
            endif
            .id = .mono
        endif
    endif
endproc

# scipy gaussian_filter1d (sigma 2 blocks, radius 8, mode reflect) of ftRaw[1..n] -> segV[1..n]
# summation order as scipy: centre tap first, then the outer-to-inner symmetric pairs
procedure gcGauss: .nb
    for .b from 1 to .nb
        .acc = ftRaw[.b] * gaussW[0]
        for .jj from 1 to gaussR
            .j = gaussR - .jj + 1
            .ka = .b - 1 + .j
            .kb = .b - 1 - .j
            .ma = .ka mod (2 * .nb)
            if .ma < 0
                .ma = .ma + 2 * .nb
            endif
            if .ma >= .nb
                .ma = 2 * .nb - 1 - .ma
            endif
            .mb = .kb mod (2 * .nb)
            if .mb < 0
                .mb = .mb + 2 * .nb
            endif
            if .mb >= .nb
                .mb = 2 * .nb - 1 - .mb
            endif
            .acc = .acc + (ftRaw[.ma + 1] + ftRaw[.mb + 1]) * gaussW[.j]
        endfor
        segV[.b] = .acc
    endfor
endproc

# Local log-z shape of segV[.a+1 .. .en] (dense POC get_shape on frames a..en-1) -> lzShape[1..nEnv]
procedure gcSegShape: .a, .en
    .len = .en - .a
    .ok = .len >= 5
    if .ok
        .step = (.len - 1) / (nEnv - 1)
        .lsum = 0
        for .i from 1 to nEnv
            .x = if .i = nEnv then .len - 1 else (.i - 1) * .step fi
            .j = floor (.x)
            if .j >= .len - 1
                .val = segV[.a + .len]
            else
                .val = (segV[.a + .j + 2] - segV[.a + .j + 1]) * (.x - .j) + segV[.a + .j + 1]
            endif
            lzShape[.i] = log10 (.val + 1e-4)
            .lsum = .lsum + lzShape[.i]
        endfor
        .mean = .lsum / nEnv
        .var = 0
        for .i from 1 to nEnv
            .var = .var + (lzShape[.i] - .mean) ^ 2
        endfor
        .sd = sqrt (.var / nEnv)
        for .i from 1 to nEnv
            lzShape[.i] = (lzShape[.i] - .mean) / (.sd + 1e-5)
        endfor
    endif
endproc

# POC features of a mono Sound at fs -> ftEnv[1..nEnv], ftShape[...], .peak, .rms, .ok
procedure gcFeatures: .snd
    selectObject: .snd
    .n = Get number of samples
    .x1 = Get time from sample number: 1
    .dx = 1 / fs
    .hop = hopSamples
    .nb = floor (.n / .hop)
    .ok = .nb >= 2
    if .ok
        for .b from 1 to .nb
            .rr = Get root-mean-square: .x1 + ((.b - 1) * .hop - 0.5) * .dx, .x1 + (.b * .hop - 0.5) * .dx
            ftRaw[.b] = sqrt (.rr ^ 2 + 1e-12)
        endfor
        @gcGauss: .nb
        # np.interp at np.linspace(0, nb - 1, 64)
        .step = (.nb - 1) / (nEnv - 1)
        .lsum = 0
        .best = 1
        for .i from 1 to nEnv
            .x = if .i = nEnv then .nb - 1 else (.i - 1) * .step fi
            .j = floor (.x)
            if .j >= .nb - 1
                .val = segV[.nb]
            else
                .val = (segV[.j + 2] - segV[.j + 1]) * (.x - .j) + segV[.j + 1]
            endif
            ftEnv[.i] = .val
            if .i > 1
                if .val > ftEnv[.best]
                    .best = .i
                endif
            endif
            ftShape[.i] = log10 (.val + 1e-4)
            .lsum = .lsum + ftShape[.i]
        endfor
        .mean = .lsum / nEnv
        .var = 0
        for .i from 1 to nEnv
            .var = .var + (ftShape[.i] - .mean) ^ 2
        endfor
        .sd = sqrt (.var / nEnv)
        for .i from 1 to nEnv
            ftShape[.i] = (ftShape[.i] - .mean) / (.sd + 1e-5)
        endfor
        .peak = (.best - 1) / (nEnv - 1)
        selectObject: .snd
        .rms = Get root-mean-square: 0, 0
    endif
endproc

# POC pairwise cost between global gestures .a (lower voice) and .b
procedure gcCost: .a, .b
    .d# = row# (shp##, .a) - row# (shp##, .b)
    .se = inner (.d#, .d#) / nEnv / 4
    .pe = abs (gPeak[.a] - gPeak[.b])
    .le = abs (ln (gDur[.a] / gDur[.b]))
    if level_term = 1
        # relative: distance of the two gestures' level ranks inside their own libraries
        # (0..1, 10th-90th percentile of gesture RMS in dB), scaled to the POC range 0..3
        .re = rmsCap * abs (gRel[.a] - gRel[.b])
    else
        .re = abs (ln ((gRms[.a] + 1e-5) / (gRms[.b] + 1e-5)))
    endif
    .c = shape_weight * .se + peak_weight * .pe + duration_weight * .le + rms_weight * min (.re, rmsCap)
endproc

# cost of local gesture .i of voice .u with local gesture .j of voice .w (any order)
procedure gcCuv: .u, .i, .w, .j
    if .u < .w
        .c = costMat## [gOff[.u] + .i, gOff[.w] + .j]
    else
        .c = costMat## [gOff[.w] + .j, gOff[.u] + .i]
    endif
endproc

# Exact rectangular assignment (n rows <= m columns), minimum total of hc##.
# Shortest augmenting paths with potentials (Kuhn-Munkres / Jonker-Volgenant family);
# result hAsg# [row] = column. Same optimum as scipy.optimize.linear_sum_assignment.
procedure gcHungarian: .n, .m
    .u# = zero# (.n + 1)
    .v# = zero# (.m + 1)
    .p# = zero# (.m + 1)
    .way# = zero# (.m + 1)
    for .i from 1 to .n
        .p# [1] = .i
        .j0 = 0
        .minv# = zero# (.m + 1) + 1e300
        .used# = zero# (.m + 1)
        .nUsed = 0
        .go = 1
        while .go
            .used# [.j0 + 1] = 1
            .nUsed = .nUsed + 1
            .usedList[.nUsed] = .j0
            .i0 = .p# [.j0 + 1]
            .delta = 1e300
            .j1 = 0
            .row# = row# (hc##, .i0)
            .ui0 = .u# [.i0 + 1]
            for .j from 1 to .m
                if .used# [.j + 1] = 0
                    .cur = .row# [.j] - .ui0 - .v# [.j + 1]
                    if .cur < .minv# [.j + 1]
                        .minv# [.j + 1] = .cur
                        .way# [.j + 1] = .j0
                    endif
                    if .minv# [.j + 1] < .delta
                        .delta = .minv# [.j + 1]
                        .j1 = .j
                    endif
                endif
            endfor
            for .k from 1 to .nUsed
                .jj = .usedList[.k]
                .pr = .p# [.jj + 1]
                .u# [.pr + 1] = .u# [.pr + 1] + .delta
            endfor
            .v# = .v# - .delta * .used#
            .minv# = .minv# - .delta * (1 - .used#)
            .j0 = .j1
            .go = .p# [.j0 + 1] <> 0
        endwhile
        .go = 1
        while .go
            .j1 = .way# [.j0 + 1]
            .p# [.j0 + 1] = .p# [.j1 + 1]
            .j0 = .j1
            .go = .j0 <> 0
        endwhile
    endfor
    hAsg# = zero# (.n)
    for .j from 1 to .m
        if .p# [.j + 1] > 0
            hAsg# [.p# [.j + 1]] = .j
        endif
    endfor
endproc

# Solve voice .v given hm## (G x m), with reuse copies -> slv[g] (local gesture of voice .v)
procedure gcSolve: .v, .gN
    .m = gN[.v]
    .copies = copies[.v]
    if tieBreak
        # identical rows (a repeated Voice A gesture) are exact ties: a fixed preference of at
        # most 1e-9 makes the choice explicit and identical to the Python engine (v0.1.1)
        for .g from 1 to .gN
            for .j from 1 to .m
                hm## [.g, .j] = hm## [.g, .j] + tieEps * .g * .j / (.gN * .m)
            endfor
        endfor
    endif
    if .copies = 1
        hc## = hm##
    else
        hc## = zero## (.gN, .m * .copies)
        .lo = 1e300
        .hi = -1e300
        for .k from 0 to .copies - 1
            .pen = .k * copyPenalty
            for .g from 1 to .gN
                for .j from 1 to .m
                    .x = hm## [.g, .j] + .pen
                    hc## [.g, .k * .m + .j] = .x
                    .lo = min (.lo, .x)
                    .hi = max (.hi, .x)
                endfor
            endfor
        endfor
        if mandatory[.v] > 0
            # smallest provably sufficient bonus: any full assignment costs between G*lo and
            # G*hi, so a bonus above G*(hi - lo) makes one more mandatory column always better
            .bonus = .gN * (.hi - .lo) + 1
            for .k from 0 to mandatory[.v] - 1
                for .g from 1 to .gN
                    for .j from 1 to .m
                        hc## [.g, .k * .m + .j] = hc## [.g, .k * .m + .j] - .bonus
                    endfor
                endfor
            endfor
        endif
    endif
    @gcHungarian: .gN, .m * .copies
    for .g from 1 to .gN
        slv[.g] = ((hAsg# [.g] - 1) mod .m) + 1
    endfor
endproc

# Total pairwise cost of the current assignment asg[v, g]
procedure gcTotalCost: .gN
    .t = 0
    for .u from 1 to nv
        for .w from .u + 1 to nv
            .s = 0
            for .g from 1 to .gN
                @gcCuv: .u, asg[.u, .g], .w, asg[.w, .g]
                .s = .s + gcCuv.c
            endfor
            pairCostMean[.u, .w] = .s / .gN
            .t = .t + .s
        endfor
    endfor
endproc

# Assignment of groups: asg[1, g] = refSeq[g]; voices 2..nv solved (Reference, then Distributed)
procedure gcAssign: .gN
    tieBreak = 0
    for .g from 1 to .gN
        asg[1, .g] = refSeq[.g]
        for .h from 1 to .g - 1
            if refSeq[.h] = refSeq[.g]
                tieBreak = 1
            endif
        endfor
    endfor
    for .v from 1 to nv
        copies[.v] = 1
        mandatory[.v] = 0
        if .v > 1
            if reuse_policy = 2
                copies[.v] = max (1, ceiling (.gN / gN[.v]))
                mandatory[.v] = floor (.gN / gN[.v])
            elsif reuse_policy = 3
                copies[.v] = max (1, reuse_limit)
            endif
        endif
    endfor
    # Reference: every voice against Voice A
    for .v from 2 to nv
        hm## = zero## (.gN, gN[.v])
        for .g from 1 to .gN
            for .j from 1 to gN[.v]
                hm## [.g, .j] = costMat## [gOff[1] + asg[1, .g], gOff[.v] + .j]
            endfor
        endfor
        @gcSolve: .v, .gN
        for .g from 1 to .gN
            asg[.v, .g] = slv[.g]
        endfor
    endfor
    @gcTotalCost: .gN
    refTotalCost = gcTotalCost.t
    distIterations = 0
    if network = 2 and nv > 2
        .changed = 1
        while .changed and distIterations < 50
            .changed = 0
            distIterations = distIterations + 1
            for .v from 2 to nv
                hm## = zero## (.gN, gN[.v])
                for .u from 1 to nv
                    if .u <> .v
                        for .g from 1 to .gN
                            for .j from 1 to gN[.v]
                                @gcCuv: .u, asg[.u, .g], .v, .j
                                hm## [.g, .j] = hm## [.g, .j] + gcCuv.c
                            endfor
                        endfor
                    endif
                endfor
                @gcSolve: .v, .gN
                for .g from 1 to .gN
                    if slv[.g] <> asg[.v, .g]
                        .changed = 1
                    endif
                    asg[.v, .g] = slv[.g]
                endfor
            endfor
        endwhile
    endif
    @gcTotalCost: .gN
    finalTotalCost = gcTotalCost.t
endproc

# Matched-group schedule (Python schedule_groups). .rot = 1: rotated orders (control)
# -> ev arrays (sample onsets, 0-based), nEv, totalS
procedure gcSchedule: .gN, .rot
    for .v from 1 to nv
        for .g from 1 to .gN
            if .rot and .v > 1
                ord[.v, .g] = asg[.v, ((.g - 1 + rotation[.v]) mod .gN) + 1]
            else
                ord[.v, .g] = asg[.v, .g]
            endif
        endfor
    endfor
    nEv = 0
    .cursor = 0
    for .g from 1 to .gN
        .a = gOff[1] + ord[1, .g]
        .startA = .cursor
        .st[1] = .startA
        for .v from 2 to nv
            .f = gOff[.v] + ord[.v, .g]
            .pd = gPeak[.a] * gDur[.a] - gPeak[.f] * gDur[.f]
            .hi = min (gDur[.a] * peakAlignFrac, peakAlignMax)
            .cl = if .pd < peakAlignMin then peakAlignMin else if .pd > .hi then .hi else .pd fi fi
            .st[.v] = max (.startA, .startA + .cl)
        endfor
        # controlled staggering among voices 2..nv, in order of (start, voice)
        .nO = 0
        for .v from 2 to nv
            .nO = .nO + 1
            .ov[.nO] = .v
        endfor
        for .i from 2 to .nO
            .k = .i
            .moving = 1
            while .moving
                .moving = 0
                if .k > 1
                    .p = .ov[.k - 1]
                    .q = .ov[.k]
                    if .st[.p] > .st[.q] or (.st[.p] = .st[.q] and .p > .q)
                        .ov[.k - 1] = .q
                        .ov[.k] = .p
                        .k = .k - 1
                        .moving = 1
                    endif
                endif
            endwhile
        endfor
        for .i from 2 to .nO
            .prev = .st[.ov[.i - 1]]
            if .st[.ov[.i]] < .prev + entrance_spacing_s
                .st[.ov[.i]] = .prev + entrance_spacing_s
            endif
        endfor
        .span = gDur[.a]
        for .v from 2 to nv
            .f = gOff[.v] + ord[.v, .g]
            .span = max (.span, (.st[.v] - .startA) + gDur[.f])
        endfor
        for .v from 1 to nv
            nEv = nEv + 1
            .gid = gOff[.v] + ord[.v, .g]
            evVoice[nEv] = .v
            evGid[nEv] = .gid
            evGroup[nEv] = .g
            evStart[nEv] = .st[.v]
            @gcRoundEven: .st[.v] * fs
            evOn[nEv] = gcRoundEven.r
        endfor
        .cursor = .cursor + (.span + group_gap_s)
        groupEndS[.g] = 0
    endfor
    totalS = ceiling ((.cursor + tail_s) * fs)
    for .k from 1 to nEv
        .e = evOn[.k] + gN_s[evGid[.k]]
        groupEndS[evGroup[.k]] = max (groupEndS[evGroup[.k]], .e)
    endfor
    # shape correlations (as reported by the POC)
    for .k from 1 to nEv
        .a = gOff[1] + ord[1, evGroup[.k]]
        evCorrA[.k] = undefined
        if evVoice[.k] > 1
            evCorrA[.k] = inner (row# (shp##, .a), row# (shp##, evGid[.k])) / nEnv
        endif
        .s = 0
        for .w from 1 to nv
            if .w <> evVoice[.k]
                .s = .s + inner (row# (shp##, gOff[.w] + ord[.w, evGroup[.k]]), row# (shp##, evGid[.k])) / nEnv
            endif
        endfor
        evCorrG[.k] = .s / (nv - 1)
    endfor
endproc

# Render the current ev arrays into nv mono voice buffers vbuf[v] (double precision).
# Each needed file is read once; samples are copied by index with the POC sin^2 fades.
procedure gcRender: .tag$
    for .v from 1 to nv
        vbuf[.v] = Create Sound from formula: "gc_" + .tag$ + "_voice_" + voiceName$[.v], 1, 0, totalS / fs, fs, "0"
        .nb = Get number of samples
        if .nb <> totalS
            exitScript: "Internal error: voice buffer has " + string$ (.nb) + " samples instead of " + string$ (totalS) + "."
        endif
    endfor
    for .gid from 1 to nGall
        .need = 0
        for .k from 1 to nEv
            if evGid[.k] = .gid
                .need = 1
            endif
        endfor
        if .need
            @gcGetGesture: .gid
            for .k from 1 to nEv
                if evGid[.k] = .gid
                    @gcPlace: vbuf[evVoice[.k]], gcGetGesture.id, evOn[.k]
                endif
            endfor
            if gcGetGesture.tmp
                removeObject: gcGetGesture.id
            endif
        endif
    endfor
endproc

# Mono gesture at fs: the copy kept from the analysis (resampled files, within the memory
# budget) or a fresh read. .tmp = 1: the caller removes it.
procedure gcGetGesture: .gid
    @gcReadMono: gPath$[.gid], gAKey$[.gid]
    if gcReadMono.id = 0
        exitScript: "Could not re-read " + gPath$[.gid] + " (" + gcReadMono.err$ + ")."
    endif
    .id = gcReadMono.id
    .tmp = gcReadMono.tmp
    nRenderLoads = nRenderLoads + 1
    selectObject: .id
    .pn = Get number of samples
    if .pn <> gN_s[.gid]
        lenMismatch = lenMismatch + 1
    endif
endproc

# Add a whole gesture (.mono, every sample) into .buf from sample .on (0-based), with the POC
# sin^2 boundary fades of min(fade, 1/8 of the gesture). Nothing else changes the samples.
procedure gcPlace: .buf, .mono, .on
    selectObject: .mono
    .pn = Get number of samples
    .nf = min (floor (fs * (fade_ms / 1000)), floor (.pn * 0.125))
    selectObject: .buf
    .nb = Get number of samples
    if .on < 0 or .on + .pn > .nb
        exitScript: "Internal error: a gesture would be truncated (onset " + string$ (.on) + ", " + string$ (.pn) + " samples)."
    endif
    if .nf >= 2
        Formula (part): (.on + 0.25) / fs, (.on + .pn - 0.25) / fs, 1, 1,
            ... "self + object [.mono, 1, col - .on] * (if col - .on - 1 < .nf then (if col - .on - 1 = .nf - 1 then sin (pi / 2) ^ 2 else sin ((col - .on - 1) * ((pi / 2) / (.nf - 1))) ^ 2 fi) else if col - .on - 1 >= .pn - .nf then (if .pn - col + .on = .nf - 1 then sin (pi / 2) ^ 2 else sin ((.pn - col + .on) * ((pi / 2) / (.nf - 1))) ^ 2 fi) else 1 fi fi)"
    elsif .nf = 1
        Formula (part): (.on + 0.25) / fs, (.on + .pn - 0.25) / fs, 1, 1,
            ... "self + object [.mono, 1, col - .on] * (if col - .on - 1 = 0 or col - .on = .pn then 0 else 1 fi)"
    else
        Formula (part): (.on + 0.25) / fs, (.on + .pn - 0.25) / fs, 1, 1,
            ... "self + object [.mono, 1, col - .on]"
    endif
endproc

# ============================================================
# ACTIVE COUNTERPOINT (native port of the Python engine's schedule_active / dense POC)
#   Voice A: corpus order, ref gap 0.22 s. Voices B-D: own cursors (entries 0.55 s, then
#   0.9 s apart). The voice whose cursor is earliest chooses next: every allowed candidate
#   is scored by the correlation of its log-z envelope with the local smoothed RMS contour
#   of the CONTEXT over exactly its own duration, minus 0.04 * |ln(dur / 2.3 s)|.
#     Reference: context = Voice A. Distributed (3-4 voices): Voice A + what the other
#     voices have placed so far.
#   Density (scheduling constraints only - a placed gesture is never cut or silenced):
#     Target voice occupancy p < 100 %: after each gesture a voice waits until its sounding
#       time is p of the time since its entry (Voice A too).
#     Maximum concurrent voices: a candidate that would exceed it is passed over; if every
#       candidate is blocked the voice rests 0.1 s and tries again.
#   The voice buffers built here ARE the rendered voices (no second render).
# ============================================================
procedure gcMaxConc: .lo, .hi
    # largest number of placed intervals sounding at one point of [.lo, .hi)
    .m = 0
    for .i from 1 to nIv
        if ivS[.i] < .hi and ivE[.i] > .lo
            .p = max (ivS[.i], .lo)
            .c = 0
            for .j from 1 to nIv
                if ivS[.j] <= .p and ivE[.j] > .p
                    .c = .c + 1
                endif
            endfor
            .m = max (.m, .c)
        endif
    endfor
endproc

procedure gcActive
    @gcReferenceSequence
    nEv = 0
    nIv = 0
    .t = 0
    .occ = 0
    for .i from 1 to nRef
        .gid = gOff[1] + refSeq[.i]
        .aStart[.i] = .t
        .occ = .occ + gDur[.gid]
        @gcRefAdvance: .t, gDur[.gid], .occ
        .t = gcRefAdvance.t
    endfor
    activeEnd = .t
    totalS = ceiling ((.t + activeTail) * fs)
    for .v from 1 to nv
        vbuf[.v] = Create Sound from formula: "gc_voice_" + voiceName$[.v], 1, 0, totalS / fs, fs, "0"
        .nb = Get number of samples
        if .nb <> totalS
            exitScript: "Internal error: voice buffer has " + string$ (.nb) + " samples instead of " + string$ (totalS) + "."
        endif
    endfor
    for .i from 1 to nRef
        .gid = gOff[1] + refSeq[.i]
        @gcRoundEven: .aStart[.i] * fs
        .k = gcRoundEven.r
        @gcGetGesture: .gid
        @gcPlace: vbuf[1], gcGetGesture.id, .k
        if gcGetGesture.tmp
            removeObject: gcGetGesture.id
        endif
        nEv = nEv + 1
        evVoice[nEv] = 1
        evGid[nEv] = .gid
        evGroup[nEv] = 0
        evStart[nEv] = .aStart[.i]
        evOn[nEv] = .k
        evCorrA[nEv] = undefined
        evCorrG[nEv] = undefined
        nIv = nIv + 1
        ivS[nIv] = .k
        ivE[nIv] = .k + gN_s[.gid]
    endfor
    # reference contour: smoothed 20 ms RMS of the whole Voice A stream
    frameS = hopSamples / fs
    nFr = floor (totalS / hopSamples)
    selectObject: vbuf[1]
    .x1 = Get time from sample number: 1
    for .b from 1 to nFr
        .rr = Get root-mean-square: .x1 + ((.b - 1) * hopSamples - 0.5) / fs, .x1 + (.b * hopSamples - 0.5) / fs
        ftRaw[.b] = sqrt (.rr ^ 2 + 1e-12)
    endfor
    @gcGauss: nFr
    for .b from 1 to nFr
        rRef[.b] = segV[.b]
    endfor
    .radius = gaussR
    .distributed = network = 2 and nv > 2
    for .v from 2 to nv
        cursor[.v] = activeStart + (.v - 2) * activeStagger
        finished[.v] = 0
        nEvV[.v] = 0
        rests[.v] = 0
        lastG[.v] = 0
        entry[.v] = undefined
        occV[.v] = 0
        for .j from 1 to gN[.v]
            uses[.v, .j] = 0
        endfor
    endfor
    .endLimit = activeEnd - activeEndMargin
    .go = 1
    while .go
        # the live voice with the earliest cursor chooses next
        .v = 0
        for .w from 2 to nv
            if not finished[.w] and cursor[.w] < .endLimit
                if .v = 0
                    .v = .w
                elsif cursor[.w] < cursor[.v]
                    .v = .w
                endif
            endif
        endfor
        if .v = 0
            .go = 0
        else
            .cur = cursor[.v]
            .m = gN[.v]
            # allowed gestures under the reuse policy
            .minUse = 1e9
            for .j from 1 to .m
                .ok[.j] = gDur[gOff[.v] + .j] <= activeMaxDur
                if .ok[.j] and .j <> lastG[.v]
                    .minUse = min (.minUse, uses[.v, .j])
                endif
            endfor
            if .minUse = 1e9
                .minUse = 0
            endif
            .maxDur = 0
            for .j from 1 to .m
                if .ok[.j]
                    if reuse_policy = 1
                        .ok[.j] = uses[.v, .j] = 0
                    elsif reuse_policy = 3
                        .ok[.j] = uses[.v, .j] < reuse_limit
                    else
                        .ok[.j] = uses[.v, .j] = .minUse and .j <> lastG[.v]
                    endif
                endif
                if .ok[.j]
                    .maxDur = max (.maxDur, gDur[gOff[.v] + .j])
                endif
            endfor
            .off = 0
            if .distributed
                # context = every other voice as placed so far, over the candidates' window
                .a0 = max (0, floor (.cur / frameS) - .radius - 1)
                .a1 = min (nFr, floor ((.cur + .maxDur) / frameS) + .radius + 2)
                .frm$ = ""
                for .u from 1 to nv
                    if .u <> .v
                        .frm$ = .frm$ + (if .frm$ <> "" then " + " else "" fi) + "object [" + string$ (vbuf[.u]) + ", 1, col + " + string$ (.a0 * hopSamples) + "]"
                    endif
                endfor
                .ctx = Create Sound from formula: "gc_context", 1, 0, (.a1 - .a0) * hopSamples / fs, fs, .frm$
                .cx1 = Get time from sample number: 1
                for .b from 1 to .a1 - .a0
                    .rr = Get root-mean-square: .cx1 + ((.b - 1) * hopSamples - 0.5) / fs, .cx1 + (.b * hopSamples - 0.5) / fs
                    ftRaw[.b] = sqrt (.rr ^ 2 + 1e-12)
                endfor
                removeObject: .ctx
                @gcGauss: .a1 - .a0
                .off = .a0
            else
                for .b from 1 to nFr
                    segV[.b] = rRef[.b]
                endfor
            endif
            # score every allowed candidate
            .nc = 0
            for .j from 1 to .m
                .gid = gOff[.v] + .j
                if .ok[.j] and .cur + gDur[.gid] <= activeEnd
                    .a = floor (.cur / frameS)
                    .en = floor ((.cur + gDur[.gid]) / frameS)
                    if .a >= 0 and .en < nFr
                        @gcSegShape: .a - .off, .en - .off
                        if gcSegShape.ok
                            .r = 0
                            for .i from 1 to nEnv
                                .r = .r + lzShape[.i] * gShape[.gid, .i]
                            endfor
                            .r = .r / nEnv
                            .nc = .nc + 1
                            .cj[.nc] = .j
                            .cr[.nc] = .r
                            .cs[.nc] = .r - activeDurPenalty * abs (ln (gDur[.gid] / activePrefDur))
                            .rej[.nc] = 0
                        endif
                    endif
                endif
            endfor
            if .nc = 0
                finished[.v] = 1
            else
                # best (score, then higher index - Python's reverse sort), skipping blocked ones
                .chosen = 0
                .rank = 0
                .searching = 1
                while .searching
                    .best = 0
                    for .c from 1 to .nc
                        if not .rej[.c]
                            if .best = 0
                                .best = .c
                            elsif .cs[.c] > .cs[.best] or (.cs[.c] = .cs[.best] and .cj[.c] > .cj[.best])
                                .best = .c
                            endif
                        endif
                    endfor
                    if .best = 0
                        .searching = 0
                    else
                        .rank = .rank + 1
                        .blocked = 0
                        if maximum_concurrent_voices < nv
                            @gcRoundEven: .cur * fs
                            @gcMaxConc: gcRoundEven.r, gcRoundEven.r + gN_s[gOff[.v] + .cj[.best]]
                            .blocked = gcMaxConc.m + 1 > maximum_concurrent_voices
                        endif
                        if .blocked
                            .rej[.best] = 1
                        else
                            .chosen = .best
                            .searching = 0
                        endif
                    endif
                endwhile
                if .chosen = 0
                    cursor[.v] = .cur + restStep
                    rests[.v] = rests[.v] + 1
                else
                    .j = .cj[.chosen]
                    .gid = gOff[.v] + .j
                    @gcRoundEven: .cur * fs
                    .k = gcRoundEven.r
                    @gcGetGesture: .gid
                    @gcPlace: vbuf[.v], gcGetGesture.id, .k
                    if gcGetGesture.tmp
                        removeObject: gcGetGesture.id
                    endif
                    nEv = nEv + 1
                    evVoice[nEv] = .v
                    evGid[nEv] = .gid
                    evGroup[nEv] = 0
                    evStart[nEv] = .cur
                    evOn[nEv] = .k
                    evCorrA[nEv] = .cr[.chosen]
                    evCorrG[nEv] = .cs[.chosen]
                    evRank[nEv] = .rank
                    evNCand[nEv] = .nc
                    nIv = nIv + 1
                    ivS[nIv] = .k
                    ivE[nIv] = .k + gN_s[.gid]
                    uses[.v, .j] = uses[.v, .j] + 1
                    lastG[.v] = .j
                    nEvV[.v] = nEvV[.v] + 1
                    if entry[.v] = undefined
                        entry[.v] = .cur
                    endif
                    occV[.v] = occV[.v] + gDur[.gid]
                    cursor[.v] = cursor[.v] + (gDur[.gid] + activeGap + ((nEvV[.v] + .v - 2) mod activeCycleLen) * activeCycleStep)
                    # density: wait until the voice's sounding share drops to the target
                    cursor[.v] = max (cursor[.v], entry[.v] + occV[.v] / occupancyTarget)
                endif
            endif
        endif
    endwhile
    for .v from 2 to nv
        if nEvV[.v] = 0
            @gcWarn: "Voice " + voiceName$[.v] + " placed no gesture (no candidate fits the Voice A time line; gestures longer than "
                ... + fixed$ (activeMaxDur, 1) + " s are not used in Active counterpoint)."
        endif
    endfor
endproc

# Equal-power pan; exactly 1/0 at the extremes
procedure gcPan: .p
    if .p <= -100
        .l = 1
        .r = 0
    elsif .p >= 100
        .l = 0
        .r = 1
    else
        .theta = (.p + 100) / 200 * pi / 2
        .l = cos (.theta)
        .r = sin (.theta)
    endif
endproc

# Active-region RMS of voice buffer .v (union of its event intervals)
procedure gcActiveRms: .v
    .n = 0
    for .k from 1 to nEv
        if evVoice[.k] = .v
            .n = .n + 1
            .s[.n] = evOn[.k]
            .e[.n] = evOn[.k] + gN_s[evGid[.k]]
        endif
    endfor
    for .i from 2 to .n
        .k = .i
        while .k > 1
            if .s[.k - 1] > .s[.k]
                .t = .s[.k]
                .s[.k] = .s[.k - 1]
                .s[.k - 1] = .t
                .t = .e[.k]
                .e[.k] = .e[.k - 1]
                .e[.k - 1] = .t
                .k = .k - 1
            else
                .k = 1
            endif
        endwhile
    endfor
    .sumSq = 0
    .act = 0
    if .n > 0
        .cs = .s[1]
        .ce = .e[1]
        for .k from 2 to .n + 1
            .merge = 0
            if .k <= .n
                .merge = .s[.k] <= .ce
            endif
            if .merge
                .ce = max (.ce, .e[.k])
            else
                selectObject: vbuf[.v]
                .r = Get root-mean-square: (.cs + 0.25) / fs, (.ce - 0.25) / fs
                .sumSq = .sumSq + .r ^ 2 * (.ce - .cs)
                .act = .act + (.ce - .cs)
                if .k <= .n
                    .cs = .s[.k]
                    .ce = .e[.k]
                endif
            endif
        endfor
    endif
    .rms = sqrt (.sumSq / max (1, .act))
    .activeS = .act
endproc

# Voice gains, stereo mix, one common safety gain. Creates .out (stereo); scales vbuf in place.
procedure gcMix: .name$
    # one gain per voice for its whole length (applied after selection and timing), then the
    # pan matrix, then ONE common safety gain; dynamics inside every voice are untouched
    for .v from 1 to nv
        vGain[.v] = 1
        vAutoDb[.v] = 0
        vGainRawDb[.v] = 0
        @gcActiveRms: .v
        vRms[.v] = gcActiveRms.rms
        vActiveS[.v] = gcActiveRms.activeS
    endfor
    levelRefDb = undefined
    if level_policy > 1
        .nOk = 0
        for .v from 1 to nv
            if vRms[.v] > 1e-6
                .nOk = .nOk + 1
                .db[.nOk] = 20 * log10 (vRms[.v])
            endif
        endfor
        if level_policy = 2 and vRms[1] > 1e-6
            levelRefDb = 20 * log10 (vRms[1])
        elsif level_policy = 4
            # reference = median of the libraries' median source levels (one value per
            # library, so library size does not weigh)
            .nL = 0
            for .v from 1 to nv
                if libMed[.v] <> undefined
                    .nL = .nL + 1
                    .db[.nL] = libMed[.v]
                endif
            endfor
            for .i from 2 to .nL
                .k = .i
                while .k > 1
                    if .db[.k - 1] > .db[.k]
                        .t = .db[.k]
                        .db[.k] = .db[.k - 1]
                        .db[.k - 1] = .t
                        .k = .k - 1
                    else
                        .k = 1
                    endif
                endwhile
            endfor
            if .nL > 0
                levelRefDb = if .nL mod 2 = 1 then .db[(.nL + 1) / 2] else (.db[.nL / 2] + .db[.nL / 2 + 1]) / 2 fi
            endif
        elsif level_policy = 3 and .nOk > 0
            # median of the voices' active-region levels (dB); even count: mean of the middle two
            for .i from 2 to .nOk
                .k = .i
                while .k > 1
                    if .db[.k - 1] > .db[.k]
                        .t = .db[.k]
                        .db[.k] = .db[.k - 1]
                        .db[.k - 1] = .t
                        .k = .k - 1
                    else
                        .k = 1
                    endif
                endwhile
            endfor
            if .nOk mod 2 = 1
                levelRefDb = .db[(.nOk + 1) / 2]
            else
                levelRefDb = (.db[.nOk / 2] + .db[.nOk / 2 + 1]) / 2
            endif
        endif
        if levelRefDb <> undefined
            for .v from 1 to nv
                if level_policy = 4
                    if libMed[.v] <> undefined
                        .d = levelRefDb - libMed[.v]
                        vGainRawDb[.v] = .d
                        vAutoDb[.v] = max (- rms_match_limit_dB, min (rms_match_limit_dB, .d))
                    endif
                elsif vRms[.v] > 1e-6
                    .d = levelRefDb - 20 * log10 (vRms[.v])
                    vGainRawDb[.v] = .d
                    vAutoDb[.v] = max (- rms_match_limit_dB, min (rms_match_limit_dB, .d))
                endif
            endfor
        else
            @gcWarn: "Level matching not applied: a reference voice is near-silent."
        endif
    endif
    for .v from 1 to nv
        vGain[.v] = 10 ^ ((vAutoDb[.v] + voiceTrim[.v]) / 20)
        if vGain[.v] <> 1
            .vg = vGain[.v]
            selectObject: vbuf[.v]
            Formula: "self * .vg"
        endif
    endfor
    for .v from 1 to nv
        @gcPan: voicePan[.v]
        panL[.v] = gcPan.l
        panR[.v] = gcPan.r
    endfor
    # plain scalar variables: indexed variables inside a Formula are ~10x slower per sample
    mixId1 = vbuf[1]
    mixL1 = panL[1]
    mixR1 = panR[1]
    mixId2 = vbuf[2]
    mixL2 = panL[2]
    mixR2 = panR[2]
    if nv >= 3
        mixId3 = vbuf[3]
        mixL3 = panL[3]
        mixR3 = panR[3]
    endif
    if nv >= 4
        mixId4 = vbuf[4]
        mixL4 = panL[4]
        mixR4 = panR[4]
    endif
    .frmL$ = ""
    .frmR$ = ""
    for .v from 1 to nv
        .frmL$ = .frmL$ + (if .v > 1 then " + " else "" fi) + "mixL" + string$ (.v) + " * object [mixId" + string$ (.v) + ", 1, col]"
        .frmR$ = .frmR$ + (if .v > 1 then " + " else "" fi) + "mixR" + string$ (.v) + " * object [mixId" + string$ (.v) + ", 1, col]"
    endfor
    mixFormula$ = "if row = 1 then " + .frmL$ + " else " + .frmR$ + " fi"
    .out = Create Sound from formula: .name$, 2, 0, totalS / fs, fs, mixFormula$
    .peakMix = Get absolute extremum: 0, 0, "None"
    .peakVoices = 0
    for .v from 1 to nv
        selectObject: vbuf[.v]
        .pk = Get absolute extremum: 0, 0, "None"
        voicePeak[.v] = .pk
        .peakVoices = max (.peakVoices, .pk)
    endfor
    .peakBefore = max (.peakVoices, .peakMix)
    .gain = min (1, safety_peak / max (.peakBefore, 1e-10))
    if .gain < 1
        selectObject: .out
        Formula: "self * .gain"
        for .v from 1 to nv
            selectObject: vbuf[.v]
            Formula: "self * .gain"
        endfor
    endif
    selectObject: .out
    .peakOut = Get absolute extremum: 0, 0, "None"
    # every output sample against the mix formula of the (scaled) voices
    .chk = Copy: "gc_check"
    Formula: "self - (" + mixFormula$ + ")"
    .mixErr = Get absolute extremum: 0, 0, "None"
    removeObject: .chk
endproc

# Compare a voice/mix Sound with a POC WAV written by libsndfile (24-bit, flooring quantiser).
# Emulates libsndfile on our samples, then counts differing 24-bit codes.
procedure gcCompareWav: .ours, .file$, .label$
    .ok = 0
    .maxLsb = undefined
    .nDiff = undefined
    .maxFloat = undefined
    .lenOk = 0
    if not fileReadable (.file$)
        appendInfoLine: "    ", .label$, ": file not found - ", .file$
    else
        .ref = Read from file: .file$
        .nr = Get number of samples
        .cr = Get number of channels
        selectObject: .ours
        .no = Get number of samples
        .co = Get number of channels
        .lenOk = .nr = .no and .cr = .co
        if not .lenOk
            appendInfoLine: "    ", .label$, ": LENGTH/CHANNELS DIFFER - reference ", .nr, " samples x ", .cr, " ch, Praat ", .no, " x ", .co
        else
            .d = Copy: "gc_cmp"
            Formula: "floor (round (self * 2147483648) / 256) - round (object [.ref, row, col] * 8388608)"
            .maxLsb = Get absolute extremum: 0, 0, "None"
            Formula: "abs (self) > 0.5"
            .mean = Get mean: 0, 0, 0
            .nDiff = round (.mean * .no * .co)
            removeObject: .d
            selectObject: .ours
            .d = Copy: "gc_cmp"
            Formula: "self - object [.ref, row, col]"
            .maxFloat = Get absolute extremum: 0, 0, "None"
            removeObject: .d
            .ok = 1
            appendInfoLine: "    ", .label$, ": ", .no, " samples x ", .co, " ch, same length | 24-bit codes differing: ", .nDiff,
                ... " (max ", .maxLsb, " LSB) | max |float diff| ", fixed$ (.maxFloat * 8388608, 3), " LSB"
        endif
        removeObject: .ref
    endif
endproc

# ============================================================
# 1. SCAN AND OUTPUT RATE
# ============================================================
nKernel = 0
nInexactResample = 0
lenMismatch = 0
nRateList = 0
for v from 1 to nv
    @gcListFolder: v, voiceDir$[v]
    if nFile[v] = 0
        exitScript: "Voice " + voiceName$[v] + ": no audio files (.wav .aif .aiff .aifc .flac) in " + voiceDir$[v] + "."
    endif
    for k from 1 to nFile[v]
        @gcProbeRate: fPath$[v, k]
        fRate[v, k] = gcProbeRate.rate
        fProbeN[v, k] = gcProbeRate.n
        if fRate[v, k] <> undefined
            found = 0
            for r from 1 to nRateList
                if rateVal[r] = fRate[v, k]
                    rateCnt[r] = rateCnt[r] + 1
                    found = 1
                endif
            endfor
            if not found
                nRateList = nRateList + 1
                rateVal[nRateList] = fRate[v, k]
                rateCnt[nRateList] = 1
            endif
        endif
    endfor
endfor
if nRateList = 0
    exitScript: "None of the files in the selected folders could be opened."
endif
if output_sampling_rate_Hz > 0
    fs = output_sampling_rate_Hz
    rateRule$ = "fixed by the user"
else
    fs = rateVal[1]
    best = rateCnt[1]
    for r from 2 to nRateList
        if rateCnt[r] > best or (rateCnt[r] = best and rateVal[r] > fs)
            fs = rateVal[r]
            best = rateCnt[r]
        endif
    endfor
    rateRule$ = "most common source rate"
endif
@gcRoundEven: rmsWindowMs / 1000 * fs
hopSamples = gcRoundEven.r
gaussR = floor (4 * smoothSigma + 0.5)
gsum = 0
for j from - gaussR to gaussR
    gsum = gsum + exp (-0.5 / smoothSigma ^ 2 * j ^ 2)
endfor
for j from 0 to gaussR
    gaussW[j] = exp (-0.5 / smoothSigma ^ 2 * j ^ 2) / gsum
endfor
appendInfoLine: "  output rate ", fs, " Hz (", rateRule$, "), RMS block ", hopSamples, " samples"

@gcStage: "scan folders, probe rates"

# ============================================================
# 2. ANALYSIS - one file at a time, through the session cache
# ============================================================
# Cache: a Table in the object list (features only, no audio), kept while Praat is open.
# Key = file path + sample count + rate + output rate + analysis settings. Praat cannot read
# file dates, so a file edited in place with the same length is not detected: use
# "Clear analysis cache" after editing recordings.
cacheName$ = "Gestural_Interplay_cache"
cacheTab = 0
marker = Create Sound from formula: "gc_marker", 1, 0, 0.001, 1000, "0"
nocheck selectObject: "Table " + cacheName$
if numberOfSelected () = 1
    if selected () <> marker
        cacheTab = selected ("Table")
    endif
endif
removeObject: marker
clearAnalysis = cache_action = 2 or cache_action = 4
clearAudio = cache_action = 3 or cache_action = 4
if cacheTab and clearAnalysis
    removeObject: cacheTab
    cacheTab = 0
    appendInfoLine: "  analysis cache cleared"
endif
if cacheTab and not use_analysis_cache
    cacheTab = 0
endif
cacheCols$ = "key status orig_sr channels samples peak rms"
for i from 1 to nEnv
    cacheCols$ = cacheCols$ + " s" + string$ (i)
endfor
for i from 1 to nEnv
    cacheCols$ = cacheCols$ + " e" + string$ (i)
endfor
if use_analysis_cache and cacheTab = 0
    cacheTab = Create Table with column names: cacheName$, 0, cacheCols$
endif
nCacheHit = 0
nCacheNew = 0
# audio cache (resampled gestures)
audioCacheName$ = "Gestural_Interplay_audio_cache"
audioTab = 0
marker = Create Sound from formula: "gc_marker", 1, 0, 0.001, 1000, "0"
nocheck selectObject: "Table " + audioCacheName$
if numberOfSelected () = 1
    if selected () <> marker
        audioTab = selected ("Table")
    endif
endif
removeObject: marker
nAudioCleared = 0
if audioTab and clearAudio
    selectObject: audioTab
    nr = Get number of rows
    for i from 1 to nr
        selectObject: audioTab
        nm$ = Get value: i, "name"
        @gcFindSound: nm$
        if gcFindSound.id
            removeObject: gcFindSound.id
            nAudioCleared = nAudioCleared + 1
        endif
    endfor
    removeObject: audioTab
    audioTab = 0
    appendInfoLine: "  audio cache cleared (", nAudioCleared, " Sound(s) removed)"
endif
audioBudgetSamples = audio_cache_MB * 1000000 / 8
audioUid = 0
useClock = 0
if audioTab
    selectObject: audioTab
    nr = Get number of rows
    for i from 1 to nr
        x = Get value: i, "uid"
        audioUid = max (audioUid, x)
        x = Get value: i, "last_used"
        useClock = max (useClock, x)
    endfor
    if audio_cache_MB = 0
        audioTab = 0
    endif
elsif audio_cache_MB > 0
    audioTab = Create Table with column names: audioCacheName$, 0, "key name samples orig_sr channels last_used uid"
endif
@gcAudioTotal
audioStartSamples = gcAudioTotal.samples
audioHits = 0
audioMisses = 0
audioEvictions = 0
resampleAvoided = 0
nResampleOps = 0
nRenderLoads = 0

# Voice A's time line (to stop analysing Voice A once the duration target is covered)
procedure gcRefAdvance: .t, .dur, .occ
    if activeMode
        .t = max (.t + (.dur + refGap), .occ / occupancyTarget)
    else
        .t = .t + (.dur + group_gap_s)
    endif
endproc

nGall = 0
for v from 1 to nv
    gOff[v] = nGall
    gN[v] = 0
    nSkip[v] = 0
    nResampled[v] = 0
    nStereo[v] = 0
    aTime = 0
    aOcc = 0
    nAnalysed[v] = 0
    for k from 1 to nFile[v]
      # Voice A with a target and No repetition: later gestures can never be used
      if not (v = 1 and duration_target_s > 0 and reuse_policy = 1 and level_policy <> 4 and aTime >= duration_target_s)
        nAnalysed[v] = nAnalysed[v] + 1
        if (nGall + 1) mod 50 = 0
            appendInfoLine: "  analysed ", nGall + 1, " gestures..."
        endif
        why$ = ""
        hit = 0
        key$ = fPath$[v, k] + "|" + string$ (fProbeN[v, k]) + "|" + string$ (fRate[v, k]) + "|" + string$ (fs)
            ... + "|" + string$ (hopSamples) + "|" + string$ (smoothSigma) + "|" + string$ (nEnv)
        aKey$ = if fRate[v, k] <> fs then fPath$[v, k] + "|" + string$ (fProbeN[v, k]) + "|" + string$ (fRate[v, k]) + "|" + string$ (fs) else "" fi
        @gcClock
        tLk0 = clockNow
        if use_analysis_cache
            selectObject: cacheTab
            cRow = Search column: "key", key$
            if cRow > 0
                hit = 1
                nCacheHit = nCacheHit + 1
                st$ = Get value: cRow, "status"
                if st$ <> "ok"
                    why$ = st$
                else
                    cOrig = Get value: cRow, "orig_sr"
                    cCh = Get value: cRow, "channels"
                    cN = Get value: cRow, "samples"
                    cPeak = Get value: cRow, "peak"
                    cRms = Get value: cRow, "rms"
                    for i from 1 to nEnv
                        ftShape[i] = Get value: cRow, "s" + string$ (i)
                        ftEnv[i] = Get value: cRow, "e" + string$ (i)
                    endfor
                endif
            endif
        endif
        @gcClock
        tLookup = tLookup + (clockNow - tLk0)
        if hit and aKey$ <> ""
            resampleAvoided = resampleAvoided + 1
        endif
        if not hit
            @gcReadMono: fPath$[v, k], aKey$
            why$ = gcReadMono.err$
            if gcReadMono.id <> 0
                selectObject: gcReadMono.id
                pk = Get absolute extremum: 0, 0, "None"
                if pk = 0
                    why$ = "silent or empty"
                else
                    @gcFeatures: gcReadMono.id
                    if not gcFeatures.ok
                        why$ = "shorter than two " + string$ (rmsWindowMs) + " ms analysis blocks"
                    else
                        cOrig = gcReadMono.origSr
                        cCh = gcReadMono.ch
                        cN = gcFeatures.n
                        cPeak = gcFeatures.peak
                        cRms = gcFeatures.rms
                    endif
                endif
                if gcReadMono.tmp
                    removeObject: gcReadMono.id
                endif
            endif
            if use_analysis_cache
                selectObject: cacheTab
                Append row
                cRow = Get number of rows
                Set string value: cRow, "key", key$
                Set string value: cRow, "status", if why$ = "" then "ok" else why$ fi
                if why$ = ""
                    Set numeric value: cRow, "orig_sr", cOrig
                    Set numeric value: cRow, "channels", cCh
                    Set numeric value: cRow, "samples", cN
                    Set numeric value: cRow, "peak", cPeak
                    Set numeric value: cRow, "rms", cRms
                    for i from 1 to nEnv
                        Set numeric value: cRow, "s" + string$ (i), ftShape[i]
                        Set numeric value: cRow, "e" + string$ (i), ftEnv[i]
                    endfor
                endif
                nCacheNew = nCacheNew + 1
            endif
        endif
        if why$ = ""
            nGall = nGall + 1
            gN[v] = gN[v] + 1
            gVoice[nGall] = v
            gLocal[nGall] = gN[v]
            gName$[nGall] = fName$[v, k]
            gPath$[nGall] = fPath$[v, k]
            gOrigSr[nGall] = cOrig
            gCh[nGall] = cCh
            gResampled[nGall] = cOrig <> fs
            gN_s[nGall] = cN
            gDur[nGall] = cN / fs
            gPeak[nGall] = cPeak
            gRms[nGall] = cRms
            gAKey$[nGall] = aKey$
            emax = 0
            for i from 1 to nEnv
                gShape[nGall, i] = ftShape[i]
                emax = max (emax, ftEnv[i])
            endfor
            for i from 1 to nEnv
                gEnvN[nGall, i] = ftEnv[i] / emax
            endfor
            nResampled[v] = nResampled[v] + gResampled[nGall]
            nStereo[v] = nStereo[v] + (gCh[nGall] > 1)
            aOcc = aOcc + gDur[nGall]
            @gcRefAdvance: aTime, gDur[nGall], aOcc
            aTime = gcRefAdvance.t
        else
            nSkip[v] = nSkip[v] + 1
            skipName$[v, nSkip[v]] = fName$[v, k]
            skipWhy$[v, nSkip[v]] = why$
        endif
      endif
    endfor
    if gN[v] = 0
        exitScript: "Voice " + voiceName$[v] + " (" + voiceDir$[v] + ") has no usable gesture: " + string$ (nFile[v])
            ... + " audio file(s), all skipped (first: " + skipName$[v, 1] + " - " + skipWhy$[v, 1] + ")."
    endif
    appendInfoLine: "  Voice ", voiceName$[v], ": ", gN[v], " gestures from ", nFile[v], " files",
        ... if nAnalysed[v] < nFile[v] then " (first " + string$ (nAnalysed[v]) + " analysed: enough for the " + fixed$ (duration_target_s, 1) + " s target)" else "" fi,
        ... if nResampled[v] > 0 then " (" + string$ (nResampled[v]) + " resampled)" else "" fi,
        ... if nSkip[v] > 0 then " (" + string$ (nSkip[v]) + " skipped)" else "" fi
    if nResampled[v] > 0
        @gcWarn: "Voice " + voiceName$[v] + ": " + string$ (nResampled[v]) + " file(s) resampled to " + string$ (fs) + " Hz (native port of scipy resample_poly); duration and pitch kept."
    endif
endfor
for k from 1 to nKernel
    removeObject: kernelId[k]
endfor
nKernel = 0
if nInexactResample > 0
    @gcWarn: string$ (nInexactResample) + " file(s) with a non-integer sampling rate were resampled with Praat's Resample (not the POC filter)."
endif
shp## = zero## (nGall, nEnv)
for g from 1 to nGall
    for i from 1 to nEnv
        shp## [g, i] = gShape[g, i]
    endfor
endfor
# level rank of every gesture inside its own library: gesture RMS in dB scaled 0..1 between
# that library's 10th and 90th percentile (clipped; < 1 dB spread -> 0.5), as in v1.2
for v from 1 to nv
    db# = zero# (gN[v])
    for g from 1 to gN[v]
        gDb[gOff[v] + g] = 20 * log10 (max (gRms[gOff[v] + g], 1e-9))
        db# [g] = gDb[gOff[v] + g]
    endfor
    sdb# = sort# (db#)
    @gcRoundEven: 0.10 * (gN[v] - 1)
    refLo[v] = sdb# [1 + gcRoundEven.r]
    @gcRoundEven: 0.90 * (gN[v] - 1)
    refHi[v] = sdb# [1 + gcRoundEven.r]
    for g from 1 to gN[v]
        gid = gOff[v] + g
        if refHi[v] - refLo[v] < 1
            gRel[gid] = 0.5
        else
            gRel[gid] = max (0, min (1, (gDb[gid] - refLo[v]) / (refHi[v] - refLo[v])))
        endif
    endfor
endfor
# source-library level statistics (dBFS of gesture RMS; gestures below -90 dBFS are
# treated as silent and excluded): median, 10th and 90th percentile, per library
libSilentDb = -90
procedure gcPctl: .q, .n
    # value at index 1 + round(q (n - 1)) of the ascending sorted pc# (as for the level ranks)
    @gcRoundEven: .q * (.n - 1)
    .x = pc# [1 + gcRoundEven.r]
endproc
procedure gcMedian: .n
    # true median of the ascending sorted pc#
    if .n mod 2 = 1
        .x = pc# [(.n + 1) / 2]
    else
        .x = (pc# [.n / 2] + pc# [.n / 2 + 1]) / 2
    endif
endproc
for v from 1 to nv
    libValid[v] = 0
    for g from 1 to gN[v]
        if gDb[gOff[v] + g] > libSilentDb
            libValid[v] = libValid[v] + 1
        endif
    endfor
    libMed[v] = undefined
    libP10[v] = undefined
    libP90[v] = undefined
    if libValid[v] > 0
        pc# = zero# (libValid[v])
        i = 0
        for g from 1 to gN[v]
            if gDb[gOff[v] + g] > libSilentDb
                i = i + 1
                pc# [i] = gDb[gOff[v] + g]
            endif
        endfor
        pc# = sort# (pc#)
        @gcMedian: libValid[v]
        libMed[v] = gcMedian.x
        @gcPctl: 0.10, libValid[v]
        libP10[v] = gcPctl.x
        @gcPctl: 0.90, libValid[v]
        libP90[v] = gcPctl.x
    endif
endfor
if level_policy = 4
    for v from 1 to nv
        if libMed[v] = undefined
            @gcWarn: "Voice " + voiceName$[v] + ": the library is silent below " + string$ (libSilentDb) + " dBFS; no level correction for it."
        endif
    endfor
endif
@gcStage: "analysis (" + string$ (nGall) + " gestures)"

# ============================================================
# 3. PAIRWISE COSTS (all voice pairs u < w)
# ============================================================
costMat## = zero## (nGall, nGall)
if not activeMode
appendInfoLine: "Matching..."
for u from 1 to nv
    for w from u + 1 to nv
        for i from 1 to gN[u]
            for j from 1 to gN[w]
                @gcCost: gOff[u] + i, gOff[w] + j
                costMat## [gOff[u] + i, gOff[w] + j] = gcCost.c
            endfor
        endfor
    endfor
endfor
endif
@gcStage: "pairwise costs"

# ============================================================
# 4. GROUPS: reference sequence, reuse limits, assignment
# ============================================================
nA = gN[1]
procedure gcReferenceSequence
    nRef = 0
    if duration_target_s <= 0
        for .i from 1 to nA
            nRef = nRef + 1
            refSeq[nRef] = .i
        endfor
    else
        .limit = if reuse_policy = 1 then 1 else if reuse_policy = 3 then reuse_limit else 1e9 fi fi
        .t = 0
        .occ = 0
        .k = 0
        while .t < duration_target_s
            if .k >= nA * .limit
                @gcWarn: "Duration target " + fixed$ (duration_target_s, 1) + " s is not reachable with Voice A's " + string$ (nA)
                    ... + " gestures under '" + reuseName$ + "'; all of them are used."
                .t = duration_target_s
            else
                nRef = nRef + 1
                refSeq[nRef] = (.k mod nA) + 1
                .occ = .occ + gDur[gOff[1] + refSeq[nRef]]
                @gcRefAdvance: .t, gDur[gOff[1] + refSeq[nRef]], .occ
                .t = gcRefAdvance.t
                .k = .k + 1
            endif
        endwhile
    endif
endproc
nGroups = 0
refTotalCost = undefined
finalTotalCost = undefined
distIterations = 0
if activeMode
    appendInfoLine: "Active counterpoint: scheduling and placing..."
    @gcActive
    @gcStage: "active scheduling and placement"
else
@gcReferenceSequence
if reuse_policy <> 2
    cap = 1e9
    for v from 2 to nv
        cap = min (cap, gN[v] * (if reuse_policy = 3 then reuse_limit else 1 fi))
    endfor
    if cap < nRef
        @gcWarn: "Reuse policy '" + reuseName$ + "' allows only " + string$ (cap) + " groups (smallest corpus); "
            ... + string$ (nRef - cap) + " Voice A gesture(s) left out."
        nRef = cap
    endif
endif
nGroups = nRef
@gcStage: "reference sequence"
@gcAssign: nGroups
@gcStage: "matching and assignment"
@gcSchedule: nGroups, 0
@gcStage: "scheduling"
if duration_target_s > 0
    keep = 1
    for g from 2 to nGroups
        if abs (groupEndS[g] / fs - duration_target_s) < abs (groupEndS[keep] / fs - duration_target_s)
            keep = g
        endif
    endfor
    if keep < nGroups
        nGroups = keep
        @gcAssign: nGroups
        @gcSchedule: nGroups, 0
    endif
endif
appendInfoLine: "  ", nGroups, " groups | total pairwise cost: Reference ", fixed$ (refTotalCost, 4),
    ... if network = 2 and nv > 2 then " -> Distributed " + fixed$ (finalTotalCost, 4) + " (" + string$ (distIterations) + " iterations)" else "" fi
@gcStage: "duration trim (re-assignment and schedule)"

# keep the main schedule (the control overwrites the ev arrays)
nEvMain = nEv
totalSMain = totalS
for k from 1 to nEv
    mVoice[k] = evVoice[k]
    mGid[k] = evGid[k]
    mGroup[k] = evGroup[k]
    mStart[k] = evStart[k]
    mOn[k] = evOn[k]
    mCorrA[k] = evCorrA[k]
    mCorrG[k] = evCorrG[k]
endfor
for v from 1 to nv
    for g from 1 to nGroups
        mAsg[v, g] = asg[v, g]
    endfor
endfor

# ============================================================
# 5. RENDER, MIX, VERIFY
# ============================================================
appendInfoLine: "Rendering ", nEv, " events..."
@gcRender: "main"
@gcStage: "render"
endif
@gcMix: "Gestural_Interplay"
out = gcMix.out
outGain = gcMix.gain
outPeakBefore = gcMix.peakBefore
outPeak = gcMix.peakOut
mixErr = gcMix.mixErr
for v from 1 to nv
    mainBuf[v] = vbuf[v]
    mainVGain[v] = vGain[v]
    mainVRms[v] = vRms[v]
    mainVRawDb[v] = vGainRawDb[v]
    mainVActive[v] = vActiveS[v]
    mainVAutoDb[v] = vAutoDb[v]
    mainPanL[v] = panL[v]
    mainPanR[v] = panR[v]
    mainVPeak[v] = voicePeak[v]
endfor
# independent check of placement: rebuild each voice from fresh reads and subtract
selectObject: out
outN = Get number of samples
outCh = Get number of channels
outDur = Get total duration
gridOk = outN = totalS and outCh = 2

# texture statistics (1 ms grid)
procedure gcTexture
    .res = max (1, floor (fs / 1000))
    .nf = ceiling (totalS / .res)
    .cnt = Create Sound from formula: "gc_cnt", nv, 0, .nf, 1, "0"
    for .k from 1 to nEv
        .a = floor (evOn[.k] / .res) + 1
        .b = ceiling ((evOn[.k] + gN_s[evGid[.k]]) / .res)
        Formula (part): .a - 0.75, .b - 0.25, evVoice[.k], evVoice[.k], "self + 1"
    endfor
    for .v from 1 to nv
        occupancy[.v] = 0
    endfor
    .s = Create Sound from formula: "gc_sounding", 1, 0, .nf, 1, "0"
    for .v from 1 to nv
        Formula: "self + (object [.cnt, " + string$ (.v) + ", col] > 0)"
    endfor
    for .v from 1 to nv
        selectObject: .cnt
        .tmp = Extract one channel: .v
        Formula: "self > 0"
        occupancy[.v] = Get mean: 0, 0, 0
        removeObject: .tmp
    endfor
    selectObject: .s
    .tmp = Copy: "gc_tmp"
    Formula: "self >= 2"
    overlap2 = Get mean: 0, 0, 0
    selectObject: .s
    Formula: "self = 0"
    silenceFrac = Get mean: 0, 0, 0
    removeObject: .tmp
    selectObject: .s
    Formula: "0"
    for .v from 1 to nv
        Formula: "self + (object [.cnt, " + string$ (.v) + ", col] > 0)"
    endfor
    peakVoices = Get maximum: 0, 0, "None"
    for .c from 0 to nv
        selectObject: .s
        .tmp = Copy: "gc_tmp"
        Formula: "self = " + string$ (.c)
        concFrac[.c] = Get mean: 0, 0, 0
        removeObject: .tmp
    endfor
    removeObject: .cnt, .s
    for .v from 1 to nv
        voiceMeanR[.v] = undefined
        voiceMinR[.v] = undefined
        .n = 0
        .sr = 0
        for .k from 1 to nEv
            if evVoice[.k] = .v and evCorrA[.k] <> undefined
                .n = .n + 1
                .sr = .sr + evCorrA[.k]
                voiceMinR[.v] = if .n = 1 then evCorrA[.k] else min (voiceMinR[.v], evCorrA[.k]) fi
            endif
        endfor
        if .n > 0
            voiceMeanR[.v] = .sr / .n
        endif
    endfor
    for .u from 1 to nv
        for .w from .u + 1 to nv
            pairShapeR[.u, .w] = undefined
        endfor
    endfor
    if activeMode
        .skipPairs = 1
    else
        .skipPairs = 0
    endif
    for .u from 1 to nv * (1 - .skipPairs)
        for .w from .u + 1 to nv
            .rs = 0
            .n = 0
            for .k from 1 to nEv
                if evVoice[.k] = .u
                    for .m from 1 to nEv
                        if evVoice[.m] = .w and evGroup[.m] = evGroup[.k]
                            .rs = .rs + inner (row# (shp##, evGid[.k]), row# (shp##, evGid[.m])) / nEnv
                            .n = .n + 1
                        endif
                    endfor
                endif
            endfor
            pairShapeR[.u, .w] = .rs / max (1, .n)
        endfor
    endfor
endproc
@gcStage: "mix, level policy, verification"
@gcTexture
@gcStage: "texture statistics"

# ============================================================
# 6. SHUFFLED CONTROL (optional): same gestures, each voice's order rotated
# ============================================================
controlOut = 0
if shuffled_control and nGroups > 1
    for v from 2 to nv
        if control_rotation <> 0
            rotation[v] = ((v - 1) * control_rotation) mod nGroups
        else
            @gcRoundEven: (v - 1) * nGroups / nv
            rotation[v] = max (1, gcRoundEven.r) mod nGroups
        endif
        if rotation[v] = 0
            @gcWarn: "Shuffled control: the rotation of voice " + voiceName$[v] + " is a multiple of " + string$ (nGroups) + " groups, so that voice is NOT shuffled."
        endif
    endfor
    appendInfoLine: "Rendering shuffled control..."
    @gcSchedule: nGroups, 1
    @gcRender: "control"
    @gcMix: "Gestural_Interplay_control"
    controlOut = gcMix.out
    controlGain = gcMix.gain
    controlTotalS = totalS
    controlShapeR = 0
    cn = 0
    for k from 1 to nEv
        if evVoice[k] > 1
            controlShapeR = controlShapeR + evCorrA[k]
            cn = cn + 1
        endif
    endfor
    controlShapeR = controlShapeR / max (1, cn)
    for v from 1 to nv
        controlBuf[v] = vbuf[v]
    endfor
    # restore the main schedule
    nEv = nEvMain
    totalS = totalSMain
    for k from 1 to nEv
        evVoice[k] = mVoice[k]
        evGid[k] = mGid[k]
        evGroup[k] = mGroup[k]
        evStart[k] = mStart[k]
        evOn[k] = mOn[k]
        evCorrA[k] = mCorrA[k]
        evCorrG[k] = mCorrG[k]
    endfor
endif
for v from 1 to nv
    vbuf[v] = mainBuf[v]
    vGain[v] = mainVGain[v]
    panL[v] = mainPanL[v]
    panR[v] = mainPanR[v]
endfor

if controlOut
    @gcStage: "shuffled control"
endif

# ============================================================
# 7. POC VALIDATION (optional, 2 voices)
# ============================================================
valLines = 0
if pocDir$ <> ""
    appendInfoLine: ""
    appendInfoLine: "VALIDATION against the reference outputs in ", pocDir$
  if activeMode
    # dense POC: Gestural_Mirror_Active_Events.csv + Gestural_Mirror_Active_Counterpoint.wav
    csv$ = pocDir$ + "/Gestural_Mirror_Active_Events.csv"
    if fileReadable (csv$)
        tab = Read Table from comma-separated file: csv$
        nRows = Get number of rows
        nB = 0
        for k from 1 to nEv
            if evVoice[k] = 2
                nB = nB + 1
                bEv[nB] = k
            endif
        endfor
        nameMis = 0
        onMis = 0
        corrMis = 0
        maxOn = 0
        maxCorr = 0
        for r from 1 to min (nRows, nB)
            selectObject: tab
            ff$ = Get value: r, "flute_file"
            os = Get value: r, "onset_s"
            lc = Get value: r, "local_rms_correlation"
            k = bEv[r]
            nameMis = nameMis + (ff$ <> gName$[evGid[k]])
            dOn = abs (os - evStart[k])
            maxOn = max (maxOn, dOn)
            onMis = onMis + (dOn > 0.0005 + 1e-9)
            dC = abs (lc - evCorrA[k])
            maxCorr = max (maxCorr, dC)
            corrMis = corrMis + (dC > 0.0005 + 1e-9)
        endfor
        removeObject: tab
        appendInfoLine: "  Voice B events: reference ", nRows, " | Praat ", nB, " | files differing ", nameMis,
            ... " | onsets beyond CSV rounding ", onMis, " (max ", fixed$ (maxOn * 1000, 3), " ms) | local RMS r beyond rounding ",
            ... corrMis, " (max ", fixed$ (maxCorr, 5), ")"
        appendInfoLine: "  => gesture selection, onsets and local RMS matching: ", if nRows = nB and nameMis = 0 and onMis = 0 and corrMis = 0 then "MATCH" else "DIFFER (see above)" fi
    else
        appendInfoLine: "  Gestural_Mirror_Active_Events.csv not found - event comparison skipped"
    endif
    appendInfoLine: "  rendered samples (reference WAV written by libsndfile; its quantiser is emulated):"
    @gcCompareWav: out, pocDir$ + "/Gestural_Mirror_Active_Counterpoint.wav", "Mix vs Active_Counterpoint"
    if target_voice_occupancy < 100 or maximum_concurrent_voices < nv
        appendInfoLine: "  (the dense POC is reproduced only with Target voice occupancy 100 and no concurrency limit)"
    endif
  else
    csv$ = pocDir$ + "/Gestural_Mirror_Pairs.csv"
    if fileReadable (csv$)
        tab = Read Table from comma-separated file: csv$
        nRows = Get number of rows
        nameMis = 0
        onMis = 0
        corrMis = 0
        costMis = 0
        durMis = 0
        maxOn = 0
        maxCorr = 0
        maxCost = 0
        for r from 1 to min (nRows, nGroups)
            selectObject: tab
            bf$ = Get value: r, "bass_file"
            ff$ = Get value: r, "flute_file"
            bs = Get value: r, "bass_start_s"
            fsv = Get value: r, "flute_start_s"
            sc = Get value: r, "shape_correlation"
            rc = Get value: r, "rms_cost"
            bd = Get value: r, "bass_duration_s"
            fd = Get value: r, "flute_duration_s"
            ka = (r - 1) * 2 + 1
            kb = ka + 1
            if bf$ <> gName$[evGid[ka]] or ff$ <> gName$[evGid[kb]]
                nameMis = nameMis + 1
            endif
            dOn = max (abs (bs - evStart[ka]), abs (fsv - evStart[kb]))
            maxOn = max (maxOn, dOn)
            onMis = onMis + (dOn > 0.0005 + 1e-9)
            dC = abs (sc - evCorrA[kb])
            maxCorr = max (maxCorr, dC)
            corrMis = corrMis + (dC > 0.0005 + 1e-9)
            @gcCuv: 1, gLocal[evGid[ka]], 2, gLocal[evGid[kb]]
            dK = abs (rc - gcCuv.c)
            maxCost = max (maxCost, dK)
            costMis = costMis + (dK > 0.0005 + 1e-9)
            durMis = durMis + (abs (bd - gDur[evGid[ka]]) > 0.0005 + 1e-9) + (abs (fd - gDur[evGid[kb]]) > 0.0005 + 1e-9)
        endfor
        removeObject: tab
        appendInfoLine: "  pairs: reference ", nRows, " | Praat ", nGroups, " | file pairs differing ", nameMis,
            ... " | onsets beyond CSV rounding ", onMis, " (max diff ", fixed$ (maxOn * 1000, 3), " ms)"
        appendInfoLine: "  shape correlation beyond rounding ", corrMis, " (max ", fixed$ (maxCorr, 5), ") | pair cost ", costMis,
            ... " (max ", fixed$ (maxCost, 5), ") | durations ", durMis
        pocPairsOk = nRows = nGroups and nameMis = 0 and onMis = 0 and corrMis = 0 and costMis = 0 and durMis = 0
        appendInfoLine: "  => source selection, onsets, envelope matching and durations: ", if pocPairsOk then "MATCH" else "DIFFER (see above)" fi
    else
        appendInfoLine: "  Gestural_Mirror_Pairs.csv not found - pair comparison skipped"
    endif
    appendInfoLine: "  rendered samples (reference WAVs written by libsndfile; its quantiser is emulated):"
    @gcCompareWav: vbuf[1], pocDir$ + "/Gestural_Mirror_Bass_Stem.wav", "Voice A vs Bass_Stem"
    @gcCompareWav: vbuf[2], pocDir$ + "/Gestural_Mirror_Flute_Stem.wav", "Voice B vs Flute_Stem"
    @gcCompareWav: out, pocDir$ + "/Gestural_Mirror_RMS_Matched.wav", "Mix vs RMS_Matched"
    if controlOut
        @gcCompareWav: controlOut, pocDir$ + "/Gestural_Mirror_Shuffled_Control.wav", "Control vs Shuffled_Control"
    else
        appendInfoLine: "    (shuffled control not rendered: tick Shuffled_control and set Control rotation 8 to compare it)"
    endif
  endif
    appendInfoLine: "  A 1-LSB difference comes from float32 (Python) vs double (Praat) arithmetic in fades, stereo downmix or resampling."
endif

if pocDir$ <> ""
    @gcStage: "validation"
endif

# ============================================================
# 8. EXPORT (optional)
# ============================================================
# events table (also used for the CSV)
evTab = Create Table with column names: "Gestural_Interplay_events", nEv,
    ... "event voice group onset_s onset_sample end_sample duration_s samples source_file source_folder source_index source_rate source_channels resampled peak_pos source_rms match_r group_r_or_score cost_with_A voice_gain_dB safety_gain_dB"
for k from 1 to nEv
    gid = evGid[k]
    v = evVoice[k]
    selectObject: evTab
    Set numeric value: k, "event", k
    Set string value: k, "voice", voiceName$[v]
    Set numeric value: k, "group", evGroup[k]
    Set string value: k, "onset_s", fixed$ (evStart[k], 6)
    Set numeric value: k, "onset_sample", evOn[k]
    Set numeric value: k, "end_sample", evOn[k] + gN_s[gid]
    Set string value: k, "duration_s", fixed$ (gN_s[gid] / fs, 6)
    Set numeric value: k, "samples", gN_s[gid]
    Set string value: k, "source_file", gName$[gid]
    Set string value: k, "source_folder", voiceDir$[v]
    Set numeric value: k, "source_index", gLocal[gid]
    Set numeric value: k, "source_rate", gOrigSr[gid]
    Set numeric value: k, "source_channels", gCh[gid]
    Set numeric value: k, "resampled", gResampled[gid]
    Set string value: k, "peak_pos", fixed$ (gPeak[gid], 4)
    Set string value: k, "source_rms", fixed$ (gRms[gid], 6)
    # Groups: match_r = shape r with Voice A, group_r_or_score = mean shape r in the group
    # Active: match_r = local RMS-contour r with the context, group_r_or_score = selection score
    Set string value: k, "match_r", if evCorrA[k] = undefined then "" else fixed$ (evCorrA[k], 4) fi
    Set string value: k, "group_r_or_score", if evCorrG[k] = undefined then "" else fixed$ (evCorrG[k], 4) fi
    if v = 1 or activeMode
        Set string value: k, "cost_with_A", ""
    else
        @gcCuv: 1, asg[1, evGroup[k]], v, gLocal[gid]
        Set string value: k, "cost_with_A", fixed$ (gcCuv.c, 5)
    endif
    Set string value: k, "voice_gain_dB", fixed$ (20 * log10 (vGain[v]), 3)
    Set string value: k, "safety_gain_dB", fixed$ (20 * log10 (outGain), 3)
endfor
exported$ = ""
if export_files
    trusted = 1
    if praatVersion >= 7000
        trusted = askForTrust ()
    endif
    if not trusted
        @gcWarn: "Export skipped: Praat was not given permission to write files."
    else
        selectObject: out
        Save as 24-bit WAV file: outDir$ + "/Gestural_Interplay_mix.wav"
        exported$ = exported$ + "  " + outDir$ + "/Gestural_Interplay_mix.wav" + newline$
        selectObject: vbuf[1]
        for v from 2 to nv
            plusObject: vbuf[v]
        endfor
        mc = Combine to stereo
        Rename: "Gestural_Interplay_multichannel"
        Save as 24-bit WAV file: outDir$ + "/Gestural_Interplay_multichannel_" + string$ (nv) + "ch.wav"
        exported$ = exported$ + "  " + outDir$ + "/Gestural_Interplay_multichannel_" + string$ (nv) + "ch.wav (channel k = voice k)" + newline$
        removeObject: mc
        for v from 1 to nv
            selectObject: vbuf[v]
            Save as 24-bit WAV file: outDir$ + "/Gestural_Interplay_voice_" + voiceName$[v] + ".wav"
        endfor
        exported$ = exported$ + "  " + outDir$ + "/Gestural_Interplay_voice_A.wav ... (one mono file per voice)" + newline$
        if controlOut
            selectObject: controlOut
            Save as 24-bit WAV file: outDir$ + "/Gestural_Interplay_control_mix.wav"
            exported$ = exported$ + "  " + outDir$ + "/Gestural_Interplay_control_mix.wav" + newline$
        endif
        selectObject: evTab
        Save as comma-separated file: outDir$ + "/Gestural_Interplay_events.csv"
        exported$ = exported$ + "  " + outDir$ + "/Gestural_Interplay_events.csv" + newline$
    endif
endif

@gcStage: "events table and export"

# Test hook (inert in normal use): a validation harness defines gcDebugDir$ to receive
# full-precision features, costs, events and 32-bit voices for comparison with Python.
if variableExists ("gcDebugDir$")
    ft = Create Table with column names: "gc_features", nGall, "gid voice index name samples dur peak rms orig_sr channels resampled"
    for g from 1 to nGall
        Set numeric value: g, "gid", g
        Set numeric value: g, "voice", gVoice[g]
        Set numeric value: g, "index", gLocal[g]
        Set string value: g, "name", gName$[g]
        Set numeric value: g, "samples", gN_s[g]
        Set string value: g, "dur", fixed$ (gDur[g], 17)
        Set string value: g, "peak", fixed$ (gPeak[g], 17)
        Set string value: g, "rms", fixed$ (gRms[g], 17)
        Set numeric value: g, "orig_sr", gOrigSr[g]
        Set numeric value: g, "channels", gCh[g]
        Set numeric value: g, "resampled", gResampled[g]
    endfor
    Save as tab-separated file: gcDebugDir$ + "/features.tsv"
    removeObject: ft
    shapeTxt$ = ""
    for g from 1 to nGall
        for i from 1 to nEnv
            shapeTxt$ = shapeTxt$ + fixed$ (gShape[g, i], 17) + (if i < nEnv then " " else newline$ fi)
        endfor
    endfor
    writeFile: gcDebugDir$ + "/shapes.txt", shapeTxt$
    costTxt$ = ""
    for g from 1 to nGall
        for h from 1 to nGall
            costTxt$ = costTxt$ + fixed$ (costMat## [g, h], 17) + (if h < nGall then " " else newline$ fi)
        endfor
    endfor
    writeFile: gcDebugDir$ + "/costs.txt", costTxt$
    evTxt$ = "voice group gid name onset_s onset_sample samples corrA" + newline$
    for k from 1 to nEv
        evTxt$ = evTxt$ + string$ (evVoice[k]) + " " + string$ (evGroup[k]) + " " + string$ (evGid[k]) + " " + gName$[evGid[k]]
            ... + " " + fixed$ (evStart[k], 17) + " " + string$ (evOn[k]) + " " + string$ (gN_s[evGid[k]]) + " " + fixed$ (evCorrA[k], 17) + newline$
    endfor
    writeFile: gcDebugDir$ + "/events.txt", evTxt$
    writeFile: gcDebugDir$ + "/summary.txt", "gain " + fixed$ (outGain, 17) + newline$ + "refTotal " + fixed$ (refTotalCost, 17)
        ... + newline$ + "finalTotal " + fixed$ (finalTotalCost, 17) + newline$ + "groups " + string$ (nGroups) + newline$
        ... + "totalS " + string$ (totalS) + newline$ + "fs " + string$ (fs) + newline$ + "iterations " + string$ (distIterations) + newline$
    for v from 1 to nv
        selectObject: vbuf[v]
        Save as 32-bit WAV file: gcDebugDir$ + "/voice_" + voiceName$[v] + ".wav"
    endfor
    selectObject: out
    Save as 32-bit WAV file: gcDebugDir$ + "/mix.wav"
    if controlOut
        selectObject: controlOut
        Save as 32-bit WAV file: gcDebugDir$ + "/control_mix.wav"
    endif
endif

# ============================================================
# 9. VISUALIZATION
# ============================================================
if draw_visualization
    appendInfoLine: "Drawing..."
    vCol$[1] = "{0.20, 0.40, 0.75}"
    vCol$[2] = "{0.78, 0.40, 0.20}"
    vCol$[3] = "{0.18, 0.55, 0.34}"
    vCol$[4] = "{0.54, 0.31, 0.69}"
    vFill$[1] = "{0.86, 0.90, 0.97}"
    vFill$[2] = "{0.98, 0.90, 0.84}"
    vFill$[3] = "{0.86, 0.95, 0.89}"
    vFill$[4] = "{0.93, 0.88, 0.97}"

    procedure gcEnvLine: .gid, .xa, .xb, .y0, .yh, .stride
        .px = .xa + 0.5 / nEnv * (.xb - .xa)
        .py = .y0 + .yh * gEnvN[.gid, 1]
        .i = 1 + .stride
        while .i <= nEnv
            .qx = .xa + (.i - 0.5) / nEnv * (.xb - .xa)
            .qy = .y0 + .yh * gEnvN[.gid, .i]
            Draw line: .px, .py, .qx, .qy
            .px = .qx
            .py = .qy
            .i = .i + .stride
        endwhile
    endproc

    procedure gcStep: .range, .target
        .raw = .range / .target
        .mag = 10 ^ floor (log10 (max (1e-12, .raw)))
        .n = .raw / .mag
        if .n < 1.5
            .step = 1 * .mag
        elsif .n < 3.5
            .step = 2 * .mag
        elsif .n < 7.5
            .step = 5 * .mag
        else
            .step = 10 * .mag
        endif
    endproc

    Erase all
    Line width: 1
    Solid line

    # ---------------- Suite header ----------------
    Font size: 12
    Select inner viewport: 0.60, 7.70, 0.05, 0.50
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.70, "half", "##Gestural Interplay##"
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.05, 0.50
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.20, "half", string$ (nv) + " voices | Similarity | " + schedName$ + " | " + networkName$ + " | " + reuseName$
        ... + (if activeMode then " | occupancy target " + fixed$ (target_voice_occupancy, 0) + "\%  | max " + string$ (min (nv, maximum_concurrent_voices)) + " voices" else " | " + string$ (nGroups) + " groups" fi) + " | " + string$ (fs) + " Hz"

    # ========================================================
    # A  MATCHING MAP (groups) / LOCAL MATCHING (active)
    # ========================================================
  if activeMode
    Font size: 9
    Select inner viewport: 0.60, 7.70, 0.62, 0.88
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.72, "half", "##A  LOCAL MATCHING##  - every entrance of Voices B-D against the RMS contour it entered (correlation r)"
    Font size: 6
    Select inner viewport: 0.60, 7.70, 0.62, 0.88
    Axes: 0, 1, 0, 1
    Colour: "{0.34, 0.38, 0.48}"
    Text: 0, "left", 0.18, "half", "x = entrance time | y = r of the gesture's log-RMS shape with the "
        ... + (if network = 2 and nv > 2 then "texture of the other voices" else "Voice A contour" fi) + " over its own duration | colour = voice"
    tEndA = totalS / fs
    Select inner viewport: 0.60, 7.70, 0.98, 1.90
    Axes: 0, tEndA, -1, 1
    Paint rectangle: "White", 0, tEndA, -1, 1
    Colour: "{0.75, 0.75, 0.75}"
    Dotted line
    Draw line: 0, 0, tEndA, 0
    Solid line
    for k from 1 to nEv
        if evVoice[k] > 1
            Paint circle (mm): vCol$[evVoice[k]], evStart[k], max (-1, min (1, evCorrA[k])), 0.6
        endif
    endfor
    Font size: 6
    Select inner viewport: 0.60, 7.70, 0.98, 1.90
    Axes: 0, tEndA, -1, 1
    Colour: "Black"
    Draw inner box
    Marks left every: 1, 0.5, "yes", "yes", "no"
    Text left: "yes", "local r"
  else
    Font size: 9
    Select inner viewport: 0.60, 7.70, 0.62, 0.88
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.72, "half", "##A  MATCHING MAP##  - normalized RMS envelopes of each group (time and level 0..1 per gesture)"
    Font size: 6
    Select inner viewport: 0.60, 7.70, 0.62, 0.88
    Axes: 0, 1, 0, 1
    Colour: "{0.34, 0.38, 0.48}"
    legend$ = ""
    for v from 1 to nv
        legend$ = legend$ + (if v > 1 then " | " else "" fi) + "Voice " + voiceName$[v] + " " + (if v = 1 then "blue" else if v = 2 then "orange" else if v = 3 then "green" else "violet" fi fi fi)
    endfor
    Text: 0, "left", 0.18, "half", legend$ + " | number = group | value = mean shape r of all voice pairs in the group"
    if nGroups <= 30
        cw = 7.10 / nGroups
        for g from 1 to nGroups
            cx1 = 0.60 + (g - 1) * cw + 0.015
            cx2 = cx1 + cw - 0.03
            Select inner viewport: cx1, cx2, 0.95, 1.95
            Axes: 0, 1, -0.45, 1.25
            Paint rectangle: "White", 0, 1, -0.45, 1.25
            Line width: 1
            for v from 1 to nv
                Select inner viewport: cx1, cx2, 0.95, 1.95
                Axes: 0, 1, -0.45, 1.25
                Colour: vCol$[v]
                @gcEnvLine: gOff[v] + asg[v, g], 0.04, 0.96, 0, 1, 2
            endfor
            grs = 0
            for k from 1 to nEv
                if evGroup[k] = g
                    grs = grs + evCorrG[k] / nv
                endif
            endfor
            Font size: 6
            Select inner viewport: cx1, cx2, 0.95, 1.95
            Axes: 0, 1, -0.45, 1.25
            Colour: "Black"
            Text: 0.5, "centre", 1.13, "half", string$ (g)
            Text: 0.5, "centre", -0.24, "half", fixed$ (grs, 2)
            Select inner viewport: cx1, cx2, 0.95, 1.95
            Axes: 0, 1, -0.45, 1.25
            Draw inner box
        endfor
    else
        Font size: 6
        Select inner viewport: 0.60, 7.70, 0.98, 1.90
        Axes: 0.5, nGroups + 0.5, -1, 1
        Paint rectangle: "White", 0.5, nGroups + 0.5, -1, 1
        for g from 1 to nGroups
            grs = 0
            for k from 1 to nEv
                if evGroup[k] = g
                    grs = grs + evCorrG[k] / nv
                endif
            endfor
            Paint rectangle: if grs >= 0 then "{0.45, 0.55, 0.70}" else "{0.85, 0.55, 0.50}" fi, g - 0.38, g + 0.38, 0, max (-1, min (1, grs))
        endfor
        Select inner viewport: 0.60, 7.70, 0.98, 1.90
        Axes: 0.5, nGroups + 0.5, -1, 1
        Colour: "Black"
        Draw inner box
        Marks left every: 1, 0.5, "yes", "yes", "no"
        @gcStep: nGroups, 10
        Marks bottom every: 1, max (1, round (gcStep.step)), "yes", "yes", "no"
        Text left: "yes", "mean group r"
    endif
  endif

    # ========================================================
    # B  TIMELINE
    # ========================================================
    laneH = 0.55
    tTop = 2.40
    tBot = tTop + laneH * nv
    tEnd = totalS / fs
    Font size: 9
    Select inner viewport: 0.60, 7.70, 2.06, 2.32
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.72, "half", "##B  " + string$ (nv) + "-VOICE TIMELINE##  - every gesture whole, at original length, as rendered"
    Font size: 6
    Select inner viewport: 0.60, 7.70, 2.06, 2.32
    Axes: 0, 1, 0, 1
    Colour: "{0.34, 0.38, 0.48}"
    Text: 0, "left", 0.18, "half", "box = gesture (onset and length in samples) | line = its RMS envelope" + (if activeMode then "" else " | number = group" fi) + " | grey background = two or more voices sounding"
    Select inner viewport: 0.60, 7.70, tTop, tBot
    Axes: 0, tEnd, 0, nv
    Paint rectangle: "White", 0, tEnd, 0, nv
    # two or more voices sounding: grey band along the bottom of the lanes area
    nIv = 0
    for k from 1 to nEv
        for m from k + 1 to nEv
            if evVoice[k] <> evVoice[m]
                a1 = max (evOn[k], evOn[m])
                a2 = min (evOn[k] + gN_s[evGid[k]], evOn[m] + gN_s[evGid[m]])
                if a2 > a1
                    Paint rectangle: "{0.86, 0.86, 0.86}", a1 / fs, a2 / fs, 0, nv
                endif
            endif
        endfor
    endfor
    for k from 1 to nEv
        v = evVoice[k]
        y0 = nv - v + 0.10
        Paint rectangle: vFill$[v], evOn[k] / fs, (evOn[k] + gN_s[evGid[k]]) / fs, y0, y0 + 0.80
    endfor
    for k from 1 to nEv
        v = evVoice[k]
        y0 = nv - v + 0.10
        xa = evOn[k] / fs
        xb = (evOn[k] + gN_s[evGid[k]]) / fs
        Select inner viewport: 0.60, 7.70, tTop, tBot
        Axes: 0, tEnd, 0, nv
        Colour: vCol$[v]
        Draw rectangle: xa, xb, y0, y0 + 0.80
        @gcEnvLine: evGid[k], xa, xb, y0 + 0.04, 0.62, if nEv > 160 then 4 else 2 fi
    endfor
    if nGroups <= 60 and not activeMode
        Font size: 6
        for k from 1 to nEv
            if evVoice[k] = 1
                Select inner viewport: 0.60, 7.70, tTop, tBot
                Axes: 0, tEnd, 0, nv
                Colour: "Black"
                Text: (evOn[k] + gN_s[evGid[k]] / 2) / fs, "centre", nv - 0.04, "top", string$ (evGroup[k])
            endif
        endfor
    endif
    Font size: 6
    Select inner viewport: 0.60, 7.70, tTop, tBot
    Axes: 0, tEnd, 0, nv
    Colour: "Black"
    Draw inner box
    for v from 1 to nv
        One mark left: nv - v + 0.5, "no", "no", "no", "Voice " + voiceName$[v]
    endfor
    @gcStep: tEnd, 8
    Marks bottom every: 1, gcStep.step, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"

    # ---------------- Bottom summary ----------------
    sumTop = tBot + 0.62
    Font size: 7
    Select inner viewport: 0.60, 7.70, sumTop, sumTop + 0.52
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    pairTxt$ = ""
    for u from 1 to nv * (1 - activeMode)
        for w from u + 1 to nv
            pairTxt$ = pairTxt$ + (if pairTxt$ <> "" then "  " else "" fi) + voiceName$[u] + "-" + voiceName$[w] + " " + fixed$ (pairShapeR[u, w], 2)
        endfor
    endfor
    occTxt$ = ""
    for v from 1 to nv
        occTxt$ = occTxt$ + " " + voiceName$[v] + " " + fixed$ (100 * occupancy[v], 0) + "\% "
    endfor
    if activeMode
        rTxt$ = ""
        for v from 2 to nv
            rTxt$ = rTxt$ + "  " + voiceName$[v] + " " + (if voiceMeanR[v] = undefined then "-" else fixed$ (voiceMeanR[v], 2) fi)
                ... + " (" + string$ (nEvV[v]) + " ev, " + string$ (rests[v]) + " rests)"
        endfor
        Text: 0.015, "left", 0.70, "half", "ACTIVE  " + networkName$ + " | mean local r:" + rTxt$
    else
        Text: 0.015, "left", 0.70, "half", "MATCHING  " + networkName$ + " | total cost " + fixed$ (finalTotalCost, 3)
            ... + (if network = 2 and nv > 2 then " (Reference " + fixed$ (refTotalCost, 3) + ")" else "" fi) + " | mean shape r: " + pairTxt$
    endif
    Select inner viewport: 0.60, 7.70, sumTop, sumTop + 0.52
    Axes: 0, 1, 0, 1
    Colour: "{0.34, 0.38, 0.48}"
    Text: 0.015, "left", 0.28, "half", fixed$ (outDur, 2) + " s | occupancy" + occTxt$ + "| two or more voices " + fixed$ (100 * overlap2, 0) + "\%  | all "
        ... + string$ (nv) + " " + fixed$ (100 * concFrac[nv], 0) + "\%  | silence " + fixed$ (100 * silenceFrac, 0) + "\%  | safety gain " + fixed$ (20 * log10 (outGain), 2) + " dB"
    Select inner viewport: 0.60, 7.70, sumTop, sumTop + 0.52
    Axes: 0, 1, 0, 1
    Draw inner box
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
    Select outer viewport: 0, 8, 0, sumTop + 0.62
endif

if draw_visualization
    @gcStage: "visualization"
endif

# ============================================================
# 10. REPORT
# ============================================================
appendInfoLine: ""
appendInfoLine: "=== Gestural Interplay v2.2: COMPLETE ==="
for v from 1 to nv
    appendInfoLine: "Voice ", voiceName$[v], ": ", voiceDir$[v]
    appendInfoLine: "  ", nFile[v], " audio file(s) (", nOtherFiles[v], " other file(s) ignored) | ", gN[v], " gestures",
        ... if nAnalysed[v] < nFile[v] then " (first " + string$ (nAnalysed[v]) + " files: enough for the target)" else "" fi,
        ... " | ", nStereo[v], " stereo (mean of channels) | ", nResampled[v], " resampled | ", nSkip[v], " skipped"
    for s from 1 to min (nSkip[v], 10)
        appendInfoLine: "    skipped ", skipName$[v, s], ": ", skipWhy$[v, s]
    endfor
endfor
appendInfoLine: "Analysis: ", rmsWindowMs, " ms RMS blocks (", hopSamples, " samples), Gaussian sigma ", smoothSigma,
    ... " blocks, ", nEnv, "-point log-RMS z-score (analysis only) | output rate ", fs, " Hz (", rateRule$, ")"
if use_analysis_cache
    selectObject: cacheTab
    cacheRows = Get number of rows
    appendInfoLine: "  Analysis cache: hits ", nCacheHit, " | misses (analysed now) ", nCacheNew, " | ", cacheRows, " file(s) | ",
        ... if keep_caches_between_runs then "kept between runs (after editing recordings in place: Cache action Clear all caches)" else "removed at the end (Keep caches between runs is off)" fi
else
    appendInfoLine: "  Analysis cache: off"
endif
@gcAudioTotal
audioEndSamples = gcAudioTotal.samples
nAudioEntries = 0
if audioTab
    selectObject: audioTab
    nAudioEntries = Get number of rows
endif
appendInfoLine: "  Audio cache: ", if audioTab = 0 then "off" else string$ (nAudioEntries) + " resampled gesture(s), " + fixed$ (audioEndSamples * 8 / 1000000, 1)
    ... + " MB of " + fixed$ (audio_cache_MB, 0) + " MB (Sound objects GCE_audio_*, Table " + audioCacheName$ + ")" fi
appendInfoLine: "    hits ", audioHits, " | misses ", audioMisses, " | evictions ", audioEvictions,
    ... " | resampling operations this run ", nResampleOps, " (", fixed$ (tResample, 2), " s) | resamplings avoided ", resampleAvoided,
    ... " | gesture loads for placement ", nRenderLoads
endif
if activeMode
    appendInfoLine: "Active counterpoint: ", networkName$, " context (", if network = 2 and nv > 2 then "Voice A + the other voices as placed" else "Voice A" fi,
        ... ") | ", reuseName$, " | target occupancy ", fixed$ (target_voice_occupancy, 0), "% | max ", min (nv, maximum_concurrent_voices), " voices at once"
    appendInfoLine: "  Voice A: ", nRef, " gestures in corpus order, gap ", fixed$ (refGap, 2), " s", if target_voice_occupancy < 100 then " (or more, for the occupancy target)" else "" fi,
        ... " | time line ", fixed$ (activeEnd, 2), " s", if duration_target_s > 0 then " (target " + fixed$ (duration_target_s, 1) + " s)" else "" fi
    for v from 2 to nv
        appendInfoLine: "  Voice ", voiceName$[v], ": ", nEvV[v], " entrances | local r mean ", if voiceMeanR[v] = undefined then "-" else fixed$ (voiceMeanR[v], 3) fi,
            ... ", min ", if voiceMinR[v] = undefined then "-" else fixed$ (voiceMinR[v], 3) fi, " | rests ", rests[v],
            ... " | occupancy ", fixed$ (100 * occupancy[v], 1), "% (target ", fixed$ (target_voice_occupancy, 0), "%)"
    endfor
    if target_voice_occupancy < 100
        for v from 1 to nv
            if occupancy[v] > occupancyTarget + 0.10
                @gcWarn: "Voice " + voiceName$[v] + " sounds " + fixed$ (100 * occupancy[v], 0) + "% of the time, above the "
                    ... + fixed$ (target_voice_occupancy, 0) + "% target: its gestures are long relative to the piece; nothing was cut."
            endif
        endfor
    endif
else
    appendInfoLine: "Matching: cost = ", fixed$ (shape_weight, 2), " shape + ", fixed$ (peak_weight, 2), " peak + ", fixed$ (duration_weight, 2),
        ... " duration + ", fixed$ (rms_weight, 2), " level (", levelTermName$, ") | exact Hungarian assignment | ", networkName$, " | ", reuseName$
    appendInfoLine: "  total pairwise cost ", fixed$ (finalTotalCost, 4), if network = 2 and nv > 2 then " (Reference " + fixed$ (refTotalCost, 4) + ", " + string$ (distIterations) + " iteration(s))" else "" fi
    pairLine$ = ""
    for u from 1 to nv
        for w from u + 1 to nv
            pairLine$ = pairLine$ + "  " + voiceName$[u] + "-" + voiceName$[w] + " cost " + fixed$ (pairCostMean[u, w], 3) + " / shape r " + fixed$ (pairShapeR[u, w], 3)
        endfor
    endfor
    appendInfoLine: "  per pair (mean over groups):", pairLine$
    for v from 2 to nv
        uses = 0
        maxUse = 0
        for j from 1 to gN[v]
            useCnt[j] = 0
        endfor
        for g from 1 to nGroups
            useCnt[asg[v, g]] = useCnt[asg[v, g]] + 1
        endfor
        for j from 1 to gN[v]
            uses = uses + (useCnt[j] > 0)
            maxUse = max (maxUse, useCnt[j])
        endfor
        appendInfoLine: "  Voice ", voiceName$[v], ": ", uses, " of ", gN[v], " gestures used, at most ", maxUse, " time(s) each"
    endfor
    appendInfoLine: "Schedule: ", nGroups, " groups in Voice A's corpus order | entrance spacing ", fixed$ (entrance_spacing_s, 2),
        ... " s (B-D) | gap ", fixed$ (group_gap_s, 2), " s | tail ", fixed$ (tail_s, 2), " s",
        ... if duration_target_s > 0 then " | target " + fixed$ (duration_target_s, 1) + " s" else "" fi
endif
conc$ = ""
for c from 0 to nv
    conc$ = conc$ + " " + string$ (c) + ":" + fixed$ (100 * concFrac[c], 1) + "%"
endfor
appendInfoLine: "Texture: two or more voices ", fixed$ (100 * overlap2, 1), "% | silence ", fixed$ (100 * silenceFrac, 1),
    ... "% | at most ", peakVoices, " voices at once | share of time with n voices sounding:", conc$
occ$ = ""
for v from 1 to nv
    occ$ = occ$ + " " + voiceName$[v] + " " + fixed$ (100 * occupancy[v], 1) + "%"
endfor
appendInfoLine: "  voice occupancy (share of the whole piece):", occ$
appendInfoLine: ""
appendInfoLine: "OUTPUT AND LEVELS"
appendInfoLine: "  Sound Gestural_Interplay | ", fixed$ (outDur, 4), " s | ", outN, " samples | ", fs, " Hz | ", outCh, " channels"
appendInfoLine: "  Gesture lengths: ", if lenMismatch = 0 then "all " + string$ (nEv) + " events placed whole, at their analysed length" else string$ (lenMismatch) + " LENGTH MISMATCH(ES) - please report" fi
appendInfoLine: "  Fades: ", fixed$ (fade_ms, 1), " ms sin^2 at both ends (at most 1/8 of a gesture)"
appendInfoLine: "  Level policy: ", levelName$, if level_policy > 1 then " | reference " + (if levelRefDb = undefined then "-" else fixed$ (levelRefDb, 2) + " dBFS" fi) + " | correction limit +/-" + fixed$ (rms_match_limit_dB, 0) + " dB" else "" fi
appendInfoLine: "  Order: automatic gain per voice -> manual trim -> equal-power pan -> one common safety gain (no per-gesture gain, no compression or limiting)"
appendInfoLine: ""
appendInfoLine: "LOUDNESS (RMS in dBFS; equal RMS does not guarantee equal perceived loudness)"
appendInfoLine: "  Source libraries (every analysed gesture; below " + string$ (libSilentDb) + " dBFS counted as silent):"
for v from 1 to nv
    appendInfoLine: "    ", voiceName$[v], ": ", libValid[v], " valid of ", gN[v], " gestures | median ",
        ... if libMed[v] = undefined then "-" else fixed$ (libMed[v], 2) fi, " | 10th-90th percentile ",
        ... if libP10[v] = undefined then "-" else fixed$ (libP10[v], 2) + " to " + fixed$ (libP90[v], 2) fi
endfor
appendInfoLine: "  Selected gestures (the events of each voice):"
for v from 1 to nv
    nSel = 0
    for k from 1 to nEv
        if evVoice[k] = v
            nSel = nSel + 1
        endif
    endfor
    if nSel > 0
        pc# = zero# (nSel)
        i = 0
        for k from 1 to nEv
            if evVoice[k] = v
                i = i + 1
                pc# [i] = gDb[evGid[k]]
            endif
        endfor
        pc# = sort# (pc#)
        @gcMedian: nSel
        sMed = gcMedian.x
        @gcPctl: 0.10, nSel
        sP10 = gcPctl.x
        @gcPctl: 0.90, nSel
        sP90 = gcPctl.x
        appendInfoLine: "    ", voiceName$[v], ": ", nSel, " events | median ", fixed$ (sMed, 2), " | 10th-90th percentile ", fixed$ (sP10, 2), " to ", fixed$ (sP90, 2)
    endif
endfor
appendInfoLine: "  Rendered voices (active region = union of the voice's gestures):"
loMix = 1e9
hiMix = -1e9
for v from 1 to nv
    rawDb = 20 * log10 (max (1e-12, mainVRms[v]))
    finalDb = 20 * log10 (vGain[v])
    afterDb = rawDb + finalDb
    loMix = min (loMix, afterDb)
    hiMix = max (hiMix, afterDb)
    appendInfoLine: "    ", voiceName$[v], ": active RMS ", fixed$ (rawDb, 2), " over ", fixed$ (mainVActive[v] / fs, 2), " s | automatic ",
        ... fixed$ (mainVAutoDb[v], 2), " dB", if level_policy > 1 and mainVRawDb[v] <> undefined and abs (mainVRawDb[v]) > rms_match_limit_dB then " (LIMITED: " + fixed$ (mainVRawDb[v], 2) + " dB requested)" else "" fi,
        ... " | trim ", fixed$ (voiceTrim[v], 2), " dB | final voice gain ", fixed$ (finalDb, 2), " dB | active RMS after gain ", fixed$ (afterDb, 2)
endfor
appendInfoLine: "  Remaining spread of the voices' active RMS after their gains: ", fixed$ (hiMix - loMix, 2), " dB (before the common safety gain, which does not change it)"
selectObject: out
chL = Extract one channel: 1
rmsL = Get root-mean-square: 0, 0
removeObject: chL
selectObject: out
chR = Extract one channel: 2
rmsR = Get root-mean-square: 0, 0
removeObject: chR
appendInfoLine: "  Stereo mix: common safety gain ", fixed$ (20 * log10 (outGain), 2), " dB | final peak ", fixed$ (20 * log10 (max (1e-12, outPeak)), 2),
    ... " dBFS | RMS L ", fixed$ (20 * log10 (max (1e-12, rmsL)), 2), " / R ", fixed$ (20 * log10 (max (1e-12, rmsR)), 2), " dBFS (whole piece, silences included)"
panTxt$ = ""
for v from 1 to nv
    panTxt$ = panTxt$ + " " + voiceName$[v] + " " + fixed$ (voicePan[v], 1) + " (L " + fixed$ (panL[v], 4) + " R " + fixed$ (panR[v], 4) + ")"
endfor
appendInfoLine: "  Pan (equal power):", panTxt$
appendInfoLine: "  Peak before safety gain ", fixed$ (outPeakBefore, 4), " | safety gain ", fixed$ (outGain, 6), " (",
    ... fixed$ (20 * log10 (outGain), 2), " dB), applied after the voice gains, common to mix and voices | final peak ", fixed$ (outPeak, 4)
appendInfoLine: "  Mix verification: ", if gridOk and mixErr <= 1e-12 then "every stereo sample equals the pan-weighted sum of the voices (max difference " + string$ (mixErr) + ")" else "FAILED (max difference " + string$ (mixErr) + ") - please report" fi
if controlOut
    rotTxt$ = ""
    for v from 2 to nv
        rotTxt$ = rotTxt$ + " " + voiceName$[v] + " " + string$ (rotation[v])
    endfor
    appendInfoLine: "  Shuffled control: same gestures, orders rotated by", rotTxt$, " group(s) | mean shape r with A ",
        ... fixed$ (controlShapeR, 3), " | safety gain ", fixed$ (20 * log10 (controlGain), 2), " dB | Sound Gestural_Interplay_control"
endif
if exported$ <> ""
    appendInfoLine: "  Exported (24-bit WAV, CSV):"
    appendInfo: exported$
endif
appendInfoLine: ""
if activeMode
    appendInfoLine: "Entrances (time order): voice:file @onset (local r) ..."
    line$ = ""
    nLine = 0
    nShown = 0
    for k from 1 to nEv
        # time order
        ordE[k] = k
    endfor
    for i from 2 to nEv
        j = i
        while j > 1
            if evStart[ordE[j - 1]] > evStart[ordE[j]]
                t = ordE[j]
                ordE[j] = ordE[j - 1]
                ordE[j - 1] = t
                j = j - 1
            else
                j = 1
            endif
        endwhile
    endfor
    for i from 1 to min (nEv, 120)
        k = ordE[i]
        line$ = line$ + " " + voiceName$[evVoice[k]] + ":" + gName$[evGid[k]] + " @" + fixed$ (evStart[k], 2)
            ... + (if evCorrA[k] = undefined then "" else " (" + fixed$ (evCorrA[k], 2) + ")" fi)
        nLine = nLine + 1
        if nLine = 4
            appendInfoLine: " ", line$
            line$ = ""
            nLine = 0
        endif
    endfor
    if line$ <> ""
        appendInfoLine: " ", line$
    endif
    if nEv > 120
        appendInfoLine: "  ... ", nEv - 120, " more: see the events Table (Create_voice_Sounds) or the exported CSV"
    endif
else
    appendInfoLine: "Groups: g. A_file @onset / B_file @onset (r with A, cost with A) ..."
    for g from 1 to min (nGroups, 40)
        line$ = "  " + string$ (g) + "."
        for k from 1 to nEv
            if evGroup[k] = g
                line$ = line$ + " " + voiceName$[evVoice[k]] + ":" + gName$[evGid[k]] + " @" + fixed$ (evStart[k], 3)
                if evVoice[k] > 1
                    @gcCuv: 1, asg[1, g], evVoice[k], gLocal[evGid[k]]
                    line$ = line$ + " (r " + fixed$ (evCorrA[k], 3) + ", c " + fixed$ (gcCuv.c, 3) + ")"
                endif
            endif
        endfor
        appendInfoLine: line$
    endfor
    if nGroups > 40
        appendInfoLine: "  ... ", nGroups - 40, " more group(s): see the events Table (Create_voice_Sounds) or the exported CSV"
    endif
endif
if warnN > 0
    appendInfoLine: ""
    appendInfoLine: "Notes and adjustments:"
    for k from 1 to warnN
        appendInfoLine: "  ! ", warnLine$[k]
    endfor
endif
appendInfoLine: ""
tTotal = 0
st$ = ""
for k from 1 to nStage
    tTotal = tTotal + stageTime[k]
    st$ = st$ + (if k > 1 then " | " else "" fi) + stageName$[k] + " " + fixed$ (stageTime[k], 2)
endfor
appendInfoLine: "Time (s): ", st$
appendInfoLine: "  of which cache lookups ", fixed$ (tLookup, 3), " s and resampling ", fixed$ (tResample, 2), " s (", nResampleOps, " operation(s))"
appendInfoLine: "Total ", fixed$ (tTotal, 1), " s"

# ---------------- objects left in the list ----------------
for k from 1 to nKernel
    removeObject: kernelId[k]
endfor
if not create_voice_Sounds
    for v from 1 to nv
        removeObject: mainBuf[v]
    endfor
else
    for v from 1 to nv
        selectObject: mainBuf[v]
        Rename: "Gestural_Interplay_voice_" + voiceName$[v]
    endfor
endif
if controlOut
    for v from 1 to nv
        removeObject: controlBuf[v]
    endfor
endif
# only the result stays: caches are removed unless they are to be kept between runs
if not keep_caches_between_runs
    if cacheTab
        removeObject: cacheTab
    endif
    if audioTab
        selectObject: audioTab
        nr = Get number of rows
        for i from 1 to nr
            selectObject: audioTab
            nm$ = Get value: i, "name"
            @gcFindSound: nm$
            if gcFindSound.id
                removeObject: gcFindSound.id
            endif
        endfor
        removeObject: audioTab
    endif
endif
if not create_voice_Sounds
    removeObject: evTab
endif
selectObject: out
if play_result
    Play
endif
