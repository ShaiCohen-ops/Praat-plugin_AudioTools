# ============================================================
# Praat AudioTools - Relational_Gesture_Diffusion.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.0.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Relational Gesture Diffusion composes independent electroacoustic
#   gestures from the relations between recordings of a sound corpus.
#   Each gesture takes three different recordings (A, B, C). In a cycle,
#   one asks (Query), one is compared (Key) and one supplies the sound
#   (Value). The gesture is diffused from noise as one whole, and a
#   coupling profile decides how strongly neighbouring moments hold
#   together: constantly, as formation and dissolution, or with an
#   internal rupture. Real silence separates the gestures.
#
#   The method is approximate, coupled, empirical mixture diffusion.
#   It is not a trained neural diffusion model.
#
# Pipeline:
#   Praat  - form, Python call, Sound + TextGrid, graphics, playback
#   Python - corpus analysis and cache, triplet selection, diffusion,
#            rendering, stereo, traces
#
# Input:
#   A folder of WAV / AIFF / FLAC / MP3 recordings (sub-folders included),
#   with at least three different usable recordings. No selected object is
#   needed. Corpus files are only read, never changed.
#
# Output:
#   Sound + TextGrid "Relational_Gestures_seed<n>" (gestures and silences,
#   triplets, coupling). With an output folder: listening sequence, trace.json,
#   summary.txt and, if requested, one stereo WAV per gesture.
#
# Python engine: relational_gesture_diffusion.py
#   (plugin_AudioTools/py/ or next to this script)
#
# Dependencies (Python 3.8+):
#   pip install numpy scipy scikit-learn soundfile threadpoolctl
#
# Requires Praat 6.3 or newer.
# ============================================================

form Relational Gesture Diffusion v1.0
    comment Corpus: folder with at least 3 recordings (blank = choose it in a dialog)
    sentence Corpus_folder 
    optionmenu Source_selection: 4
        option Random
        option Similar
        option Contrast
        option Balanced (two similar, one contrasting)
    natural Number_of_gestures 6
    positive left_Gesture_duration_s 5.0
    positive right_Gesture_duration_s 8.0
    optionmenu Coupling_profile: 4
        option Constant
        option Formation and Dissolution
        option Internal Rupture
        option Mixed
    real Coupling_strength 1.0
    real left_Silence_s 0.75
    real right_Silence_s 2.0
    real Stereo_width 1.0
    real Output_gain_dB 0.0
    integer Random_seed 1
    comment Output folder (blank = result only in Praat, unless gestures are exported)
    sentence Output_folder 
    boolean Export_individual_gestures 0
    boolean Create_listening_sequence 1
    boolean Advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

toolName$ = "Relational Gesture Diffusion"

# ---- Advanced settings: defaults first, then the optional dialog ----
representation = 1
longest_source_excerpt_s = 40
dynamic_expansion = 0
corpus_cache = 1
keep_working_files = 0
if advanced_settings
    beginPause: toolName$ + " - advanced settings"
        comment: "Latent space: one PCA per triplet is the original method;"
        comment: "a shared one places all gestures in the same space, with less detail."
        optionmenu: "Representation", representation
            option: "Per triplet (original)"
            option: "Shared by the whole corpus"
        comment: "Longer recordings contribute one excerpt of about this length per gesture (5-60 s)."
        positive: "Longest source excerpt s", longest_source_excerpt_s
        comment: "Lowers quiet moments inside a gesture (0 = off ... 1). Never raises a level."
        real: "Dynamic expansion", dynamic_expansion
        optionmenu: "Corpus cache", corpus_cache
            option: "Persistent - reuse the analysis"
            option: "Temporary - store nothing"
            option: "Rebuild the persistent cache"
        boolean: "Keep working files", keep_working_files
    clicked = endPause: "Cancel", "OK", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
endif

# ---- Checks ----
errs$ = ""
if number_of_gestures > 200
    errs$ = errs$ + newline$ + "  - Number of gestures: 1 to 200."
endif
if left_Gesture_duration_s < 0.2 or right_Gesture_duration_s > 60 or left_Gesture_duration_s > right_Gesture_duration_s
    errs$ = errs$ + newline$ + "  - Gesture duration: minimum then maximum, between 0.2 and 60 s."
endif
if left_Silence_s < 0 or right_Silence_s > 60 or left_Silence_s > right_Silence_s
    errs$ = errs$ + newline$ + "  - Silence: minimum then maximum, between 0 and 60 s."
endif
if coupling_strength < 0 or coupling_strength > 4
    errs$ = errs$ + newline$ + "  - Coupling strength: 0 to 4 (1 = original)."
endif
if stereo_width < 0 or stereo_width > 1.4
    errs$ = errs$ + newline$ + "  - Stereo width: 0 to 1.4 (1 = original)."
endif
if output_gain_dB < -60 or output_gain_dB > 40
    errs$ = errs$ + newline$ + "  - Output gain: -60 to 40 dB."
endif
if random_seed < 0
    errs$ = errs$ + newline$ + "  - Random seed: 0 or a positive integer."
endif
if longest_source_excerpt_s < 5 or longest_source_excerpt_s > 60
    errs$ = errs$ + newline$ + "  - Longest source excerpt: 5 to 60 s."
endif
if dynamic_expansion < 0 or dynamic_expansion > 1
    errs$ = errs$ + newline$ + "  - Dynamic expansion: 0 to 1."
endif
if errs$ <> ""
    exitScript: toolName$ + " - please correct:" + errs$
endif

# ---- Engine: same resolution as the other hybrid AudioTools scripts ----
pythonScript$ = preferencesDirectory$ + "/plugin_AudioTools/py/relational_gesture_diffusion.py"
if not fileReadable (pythonScript$)
    pythonScript$ = defaultDirectory$ + "/relational_gesture_diffusion.py"
endif
if not fileReadable (pythonScript$)
    exitScript: "Cannot find relational_gesture_diffusion.py" + newline$ + "Expected in: " + preferencesDirectory$
        ... + "/plugin_AudioTools/py/" + newline$ + "or next to this script."
endif
pythonScript$ = replace$ (pythonScript$, "\", "/", 0)

# ---- Folders ----
@cleanPath: corpus_folder$
corpusDir$ = cleanPath.out$
if corpusDir$ = ""
    corpusDir$ = chooseFolder$: "Choose the corpus folder (at least three recordings)"
    @cleanPath: corpusDir$
    corpusDir$ = cleanPath.out$
endif
if corpusDir$ = ""
    exitScript: "No corpus folder was chosen."
endif
if not folderExists (corpusDir$)
    exitScript: "Corpus folder not found:" + newline$ + corpusDir$
endif
@cleanPath: output_folder$
exportDir$ = cleanPath.out$
if exportDir$ = "" and export_individual_gestures
    exportDir$ = chooseFolder$: "Choose the folder for the exported gestures"
    @cleanPath: exportDir$
    exportDir$ = cleanPath.out$
    if exportDir$ = ""
        exitScript: "Export individual gestures is on, but no output folder was chosen."
    endif
endif

# ---- Praat 7 asks for permission to write files and run Python ----
if praatVersion >= 7000
    trusted = askForTrust ()
    if not trusted
        exitScript: toolName$ + " needs permission to write temporary files and run Python."
    endif
endif
if exportDir$ <> ""
    if not folderExists (exportDir$)
        createDirectory: exportDir$
    endif
    if not folderExists (exportDir$)
        exitScript: "The output folder does not exist and could not be created:" + newline$ + exportDir$
    endif
endif

# ---- Working folder of this run ----
@cleanPath: temporaryDirectory$
runDir$ = cleanPath.out$ + "/rgd_run_" + replace_regex$ (date$ (), "[^0-9]", "", 0) + "_" + string$ (randomInteger (100000, 999999))
createDirectory: runDir$
if not folderExists (runDir$)
    exitScript: "Cannot create the working folder:" + newline$ + runDir$
endif
logFile$ = runDir$ + "/log.txt"
marker$ = runDir$ + "/check.ok"

clearinfo
appendInfoLine: "=== ", toolName$, " v1.0 ==="
appendInfoLine: "Corpus:   ", corpusDir$

# ---- Python: first interpreter that has all required packages ----
nCand = 0
procedure addPython: .cmd$, .isPath
    .ok = 1
    if .isPath
        .ok = fileReadable (.cmd$)
        .cmd$ = """" + .cmd$ + """"
    endif
    if .ok
        nCand = nCand + 1
        cand$ [nCand] = .cmd$
    endif
endproc
if macintosh
    @addPython: "/opt/homebrew/bin/python3", 1
    @addPython: "/usr/local/bin/python3", 1
    @addPython: "/Library/Frameworks/Python.framework/Versions/Current/bin/python3", 1
    @addPython: homeDirectory$ + "/miniconda3/bin/python3", 1
    @addPython: homeDirectory$ + "/anaconda3/bin/python3", 1
endif
if windows
    @addPython: "python", 0
    @addPython: "py -3", 0
    @addPython: "python3", 0
else
    @addPython: "python3", 0
    @addPython: "python", 0
endif
pythonCmd$ = ""
missing$ = ""
iCand = 1
while iCand <= nCand and pythonCmd$ = ""
    runSystem_nocheck: cand$ [iCand] + " """ + pythonScript$ + """ --check """ + marker$ + """ > """ + logFile$ + """ 2>&1"
    if fileReadable (marker$)
        pythonCmd$ = cand$ [iCand]
    elsif fileReadable (logFile$)
        checkText$ = readFile$ (logFile$)
        if index (checkText$, "Missing Python packages") > 0 and missing$ = ""
            missing$ = checkText$
        endif
    endif
    iCand = iCand + 1
endwhile
if pythonCmd$ = ""
    if fileReadable (logFile$)
        deleteFile: logFile$
    endif
    if missing$ <> ""
        exitScript: toolName$ + ": Python was found, but it is incomplete." + newline$ + newline$ + missing$
    endif
    exitScript: toolName$ + " needs Python 3.8 or newer with:" + newline$
        ... + "pip install numpy scipy scikit-learn soundfile threadpoolctl"
endif

# ---- Arguments (a file: no command-line length limit, any path) ----
selKey$ [1] = "random"
selKey$ [2] = "similar"
selKey$ [3] = "contrast"
selKey$ [4] = "balanced"
proKey$ [1] = "constant"
proKey$ [2] = "arch"
proKey$ [3] = "inverse"
proKey$ [4] = "mixed"
cacheKey$ [1] = "persistent"
cacheKey$ [2] = "temporary"
cacheKey$ [3] = "rebuild"
args$ = "corpus=" + corpusDir$ + newline$
    ... + "out_dir=" + runDir$ + newline$
    ... + "export_dir=" + exportDir$ + newline$
    ... + "selection=" + selKey$ [source_selection] + newline$
    ... + "n_gestures=" + string$ (number_of_gestures) + newline$
    ... + "min_dur=" + string$ (left_Gesture_duration_s) + newline$
    ... + "max_dur=" + string$ (right_Gesture_duration_s) + newline$
    ... + "profile=" + proKey$ [coupling_profile] + newline$
    ... + "strength=" + string$ (coupling_strength) + newline$
    ... + "min_silence=" + string$ (left_Silence_s) + newline$
    ... + "max_silence=" + string$ (right_Silence_s) + newline$
    ... + "width=" + string$ (stereo_width) + newline$
    ... + "gain_db=" + string$ (output_gain_dB) + newline$
    ... + "seed=" + string$ (random_seed) + newline$
    ... + "export_gestures=" + string$ (export_individual_gestures) + newline$
    ... + "sequence=" + string$ (create_listening_sequence) + newline$
    ... + "representation=" + (if representation = 1 then "triplet" else "shared" fi) + newline$
    ... + "max_source_s=" + string$ (longest_source_excerpt_s) + newline$
    ... + "expansion=" + string$ (dynamic_expansion) + newline$
    ... + "cache_mode=" + cacheKey$ [corpus_cache] + newline$
argsFile$ = runDir$ + "/args.txt"
writeFile: argsFile$, args$

appendInfoLine: "Python:   ", pythonCmd$
appendInfoLine: "Request:  ", number_of_gestures, " gesture(s), ", fixed$ (left_Gesture_duration_s, 2), "-", fixed$ (right_Gesture_duration_s, 2),
    ... " s | ", source_selection$, " | ", coupling_profile$, " x", fixed$ (coupling_strength, 2), " | seed ", random_seed
appendInfoLine: ""
appendInfoLine: "Composing... Praat waits for Python; the first analysis of a large corpus takes longest."

runSystem_nocheck: pythonCmd$ + " """ + pythonScript$ + """ --args-file """ + argsFile$ + """ > """ + logFile$ + """ 2>&1"

log$ = ""
if fileReadable (logFile$)
    log$ = readFile$ (logFile$)
endif
if not fileReadable (runDir$ + "/done.txt")
    appendInfoLine: log$
    p = index (log$, "ERROR: ")
    if p > 0
        reason$ = mid$ (log$, p + 7, length (log$) - p - 6)
    else
        reason$ = right$ (log$, 900)
    endif
    if reason$ = ""
        reason$ = "(Python gave no message)"
    endif
    exitScript: toolName$ + " could not finish." + newline$ + newline$ + reason$ + newline$ + "Log: " + logFile$
endif
appendInfoLine: log$

# ============================================================
# Results
# ============================================================
stats$ = newline$ + readFile$ (runDir$ + "/stats.txt")
outName$ = "Relational_Gestures_seed" + string$ (random_seed)
tG = Read Table from tab-separated file: runDir$ + "/viz_gestures.tsv"
nG = Get number of rows
nOut = 0
if create_listening_sequence
    nOut = 1
    outId [1] = Read from file: runDir$ + "/listening_sequence.wav"
    Rename: outName$
    gridId = Read from file: runDir$ + "/listening_sequence.TextGrid"
    Rename: outName$
else
    for g from 1 to nG
        selectObject: tG
        f$ = Get value: g, "file"
        nOut = nOut + 1
        outId [nOut] = Read from file: runDir$ + "/" + f$
        Rename: outName$ + "_G" + string$ (g)
    endfor
endif

if draw_visualization
    @drawScore
endif

# ---- Report ----
@stat: "total_s"
total$ = stat.v$
@stat: "silence_s"
silence$ = stat.v$
@stat: "gain_db"
gain$ = stat.v$
@stat: "n_files"
nFiles$ = stat.v$
@stat: "n_skipped"
nSkipped$ = stat.v$
@stat: "export_path"
exportPath$ = stat.v$
@stat: "cache_dir"
cacheDir$ = stat.v$
appendInfoLine: "Gestures (share = computed posterior responsibility, not what is recognised by ear):"
for g from 1 to nG
    selectObject: tG
    t0 = Get value: g, "t0"
    t1 = Get value: g, "t1"
    pr$ = Get value: g, "profile"
    line$ = "  G" + string$ (g) + "  " + fixed$ (t1 - t0, 2) + " s  " + pr$ + "  |"
    for k from 1 to 3
        c$ = mid$ ("ABC", k, 1)
        n$ = Get value: g, c$
        s = Get value: g, "s" + c$
        line$ = line$ + "  " + c$ + " " + n$ + " " + string$ (round (100 * s)) + "%"
    endfor
    appendInfoLine: line$
endfor
appendInfoLine: ""
appendInfoLine: "Corpus:   ", nFiles$, " usable recordings, ", nSkipped$, " skipped"
if create_listening_sequence
    appendInfoLine: "Output:   Sound and TextGrid ", outName$, "  (", total$, " s, of which ", silence$, " s silence)"
else
    appendInfoLine: "Output:   ", nOut, " separate Sounds, ", outName$, "_G1 ..."
endif
appendInfoLine: "Gain:     ", gain$, " dB, the same for every gesture"
if exportPath$ <> "-"
    appendInfoLine: "Files:    ", exportPath$
endif
if cacheDir$ <> "-"
    appendInfoLine: "Cache:    ", cacheDir$
endif

removeObject: tG
if keep_working_files
    appendInfoLine: "Working files kept in ", runDir$
else
    runSystem_nocheck: pythonCmd$ + " """ + pythonScript$ + """ --cleanup """ + runDir$ + """"
    if folderExists (runDir$)
        appendInfoLine: "Could not remove the working folder: ", runDir$
    endif
endif
appendInfoLine: "=== COMPLETE ==="

selectObject: outId [1]
for k from 2 to nOut
    plusObject: outId [k]
endfor
if play_result
    Play
endif
if create_listening_sequence
    plusObject: gridId
endif

# ============================================================
# Procedures
# ============================================================

# spaces, surrounding quotes and trailing slashes removed; forward slashes
procedure cleanPath: .s$
    .s$ = replace_regex$ (.s$, "^[ \t]+", "", 1)
    .s$ = replace_regex$ (.s$, "[ \t]+$", "", 1)
    .s$ = replace_regex$ (.s$, "^""", "", 1)
    .s$ = replace_regex$ (.s$, """$", "", 1)
    .s$ = replace$ (.s$, "\", "/", 0)
    if length (.s$) > 1 and index_regex (.s$, "^[A-Za-z]:/$") = 0
        .s$ = replace_regex$ (.s$, "/+$", "", 1)
    endif
    .out$ = .s$
endproc

procedure stat: .key$
    .v$ = "-"
    .p = index (stats$, newline$ + .key$ + "=")
    if .p > 0
        .from = .p + length (.key$) + 2
        .rest$ = mid$ (stats$, .from, length (stats$) - .from + 1)
        .v$ = left$ (.rest$, index (.rest$, newline$) - 1)
    endif
endproc

# file names are shown as typed, not read as Picture markup
procedure san: .s$, .max
    if length (.s$) > .max
        .s$ = left$ (.s$, .max - 1) + "…"
    endif
    .s$ = replace$ (.s$, "\", "/", 0)
    .s$ = replace$ (.s$, "_", "\_ ", 0)
    .s$ = replace$ (.s$, "#", "\# ", 0)
    .s$ = replace$ (.s$, "%", "\% ", 0)
    .s$ = replace$ (.s$, "^", "\^ ", 0)
endproc

procedure niceStep: .range, .target
    .raw = max (.range / .target, 1e-9)
    .p = 10 ^ floor (log10 (.raw))
    .f = .raw / .p
    .step = .p * (if .f < 1.5 then 1 else if .f < 3.5 then 2 else if .f < 7.5 then 5 else 10 fi fi fi)
endproc

# font first, then viewport and axes: a later font change would move the frame
procedure panel: .font, .y0, .y1, .xa, .xb, .ya, .yb
    Font size: .font
    Select inner viewport: 0.6, 7.7, .y0, .y1
    Axes: .xa, .xb, .ya, .yb
endproc

procedure caption: .y, .title$, .note$
    @panel: 8, .y, .y + 0.17, 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.5, "half", "##" + .title$ + "##"
    @panel: 6, .y, .y + 0.17, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.45}"
    Text: 1, "right", 0.5, "half", .note$
endproc

procedure drawScore
    .tS = Read Table from tab-separated file: runDir$ + "/viz_slots.tsv"
    .nS = Get number of rows
    .tE = Read Table from tab-separated file: runDir$ + "/viz_env.tsv"
    .nE = Get number of rows
    @stat: "total_s"
    .end = number (stat.v$)
    @niceStep: .end, 10
    .tick = niceStep.step
    .col$ [1] = "{0.20, 0.40, 0.80}"
    .col$ [2] = "{0.88, 0.55, 0.18}"
    .col$ [3] = "{0.25, 0.62, 0.45}"
    .paper$ = "{0.985, 0.985, 0.985}"
    .nKey = min (nG, 16)
    .keyRows = ceiling (.nKey / 2)
    .yKey = 4.72
    .ySum = .yKey + 0.20 + 0.155 * .keyRows + 0.12
    .bottom = .ySum + 0.62

    Erase all
    Line width: 1
    Solid line
    Select inner viewport: 0, 8, 0, .bottom
    Axes: 0, 1, 0, 1
    Paint rectangle: "White", 0, 1, 0, 1
    @panel: 13, 0.06, 0.32, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Relational Gesture Diffusion##"
    @panel: 7, 0.33, 0.50, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.45}"
    Text: 0.5, "centre", 0.5, "half", string$ (nG) + " gestures  |  " + source_selection$ + "  |  " + coupling_profile$ + "  |  seed " + string$ (random_seed)

    # ---- A: gestures and breath ----
    @caption: 0.62, "A  Gestures and breath", "waveform (mono sum); empty areas are digital silence"
    .pk = 1e-6
    selectObject: .tE
    for .i from 1 to .nE
        .lo = Get value: .i, "lo"
        .hi = Get value: .i, "hi"
        .pk = max (.pk, max (abs (.lo), abs (.hi)))
    endfor
    @panel: 6, 0.82, 1.82, 0, .end, -1.32, 1.32
    Paint rectangle: .paper$, 0, .end, -1.32, 1.32
    selectObject: tG
    for .g from 1 to nG
        .t0 = Get value: .g, "t0"
        .t1 = Get value: .g, "t1"
        Paint rectangle: "{0.92, 0.94, 0.97}", .t0, .t1, -1.32, 1.32
    endfor
    selectObject: .tE
    for .i from 1 to .nE
        .t0 = Get value: .i, "t0"
        .t1 = Get value: .i, "t1"
        .lo = Get value: .i, "lo"
        .hi = Get value: .i, "hi"
        Paint rectangle: "{0.25, 0.30, 0.40}", .t0, .t1, min (.lo / .pk, -0.008), max (.hi / .pk, 0.008)
    endfor
    selectObject: tG
    Colour: "Black"
    .last = -1
    for .g from 1 to nG
        .t0 = Get value: .g, "t0"
        if .t0 - .last > 0.03 * .end or .g = 1
            Text: .t0 + 0.003 * .end, "left", 1.16, "half", "G" + string$ (.g)
            .last = .t0
        endif
    endfor
    @panel: 6, 0.82, 1.82, 0, .end, -1.32, 1.32
    Draw inner box

    # ---- B: computed responsibility ----
    @caption: 1.94, "B  Source responsibility", "posterior share of A (blue), B (amber), C (green); not perceptual recognition"
    @panel: 6, 2.14, 3.04, 0, .end, 0, 1
    Paint rectangle: .paper$, 0, .end, 0, 1
    selectObject: .tS
    for .i from 1 to .nS
        .t0 = Get value: .i, "t0"
        .t1 = Get value: .i, "t1"
        .y = 0
        for .k from 1 to 3
            .m = Get value: .i, "m" + mid$ ("ABC", .k, 1)
            if .m > 0.004
                Paint rectangle: .col$ [.k], .t0, .t1, .y, min (1, .y + .m)
            endif
            .y = .y + .m
        endfor
    endfor
    @panel: 6, 2.14, 3.04, 0, .end, 0, 1
    Colour: "Black"
    Draw inner box
    Marks left every: 1, 0.5, "yes", "yes", "no"

    # ---- C: prescribed coupling against measured overlap difference ----
    @caption: 3.16, "C  Structural cohesion", "line: prescribed coupling (left axis); grey: measured mismatch of neighbouring moments (right axis)"
    .cMax = 0.1
    .oMax = 1e-6
    selectObject: .tS
    for .i from 1 to .nS
        .c = Get value: .i, "coupling"
        .o = Get value: .i, "overlap"
        .cMax = max (.cMax, .c)
        .oMax = max (.oMax, .o)
    endfor
    .cTop = 1.08 * .cMax
    @panel: 6, 3.36, 4.26, 0, .end, 0, .cTop
    Paint rectangle: .paper$, 0, .end, 0, .cTop
    for .i from 1 to .nS
        .t0 = Get value: .i, "t0"
        .t1 = Get value: .i, "t1"
        .o = Get value: .i, "overlap"
        Paint rectangle: "{0.80, 0.80, 0.82}", .t0, .t1, 0, .o / .oMax * .cMax
    endfor
    Colour: "{0.75, 0.15, 0.20}"
    Line width: 2
    .pg = 0
    for .i from 1 to .nS
        .g = Get value: .i, "g"
        .t0 = Get value: .i, "t0"
        .t1 = Get value: .i, "t1"
        .c = Get value: .i, "coupling"
        .x = (.t0 + .t1) / 2
        if .g = .pg
            Draw line: .px, .pc, .x, .c
        endif
        .pg = .g
        .px = .x
        .pc = .c
    endfor
    Line width: 1
    @panel: 6, 3.36, 4.26, 0, .end, 0, .cTop
    Colour: "Black"
    Draw inner box
    @niceStep: .cMax, 3
    Marks left every: 1, niceStep.step, "yes", "yes", "no"
    One mark right: .cMax, "no", "yes", "no", fixed$ (.oMax, 2)
    One mark right: 0, "no", "yes", "no", "0"
    Marks bottom every: 1, .tick, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"

    # ---- triplets ----
    @caption: .yKey, "Triplets", if nG > .nKey then "first " + string$ (.nKey) + " of " + string$ (nG) else "" fi
    .y0 = .yKey + 0.20
    .y1 = .y0 + 0.155 * .keyRows
    @panel: 6, .y0, .y1, 0, 2, .keyRows, 0
    for .g from 1 to .nKey
        selectObject: tG
        .x = if .g <= .keyRows then 0 else 1 fi
        .r = .g - .x * .keyRows - 0.5
        .pr$ = Get value: .g, "profile"
        Colour: "Black"
        Text: .x, "left", .r, "half", "G" + string$ (.g)
        .pr$ = replace$ (.pr$, "Formation and Dissolution", "Formation", 0)
        .pr$ = replace$ (.pr$, "Internal Rupture", "Rupture", 0)
        Text: .x + 0.05, "left", .r, "half", .pr$
        for .k from 1 to 3
            .n$ = Get value: .g, mid$ ("ABC", .k, 1)
            @san: .n$, 19
            Colour: .col$ [.k]
            Text: .x + 0.17 + (.k - 1) * 0.27, "left", .r, "half", san.s$
        endfor
    endfor

    # ---- summary ----
    @panel: 7, .ySum, .ySum + 0.48, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    @stat: "n_files"
    .f$ = stat.v$
    @stat: "silence_s"
    .q = number (stat.v$)
    @stat: "gain_db"
    Text: 0.012, "left", 0.70, "half", "##Summary##   " + .f$ + " recordings  |  " + fixed$ (.end, 1) + " s, " + fixed$ (.q, 1)
        ... + " s of it silence  |  common gain " + stat.v$ + " dB"
    Text: 0.012, "left", 0.28, "half", "coupling strength " + fixed$ (coupling_strength, 2) + "  |  stereo width " + fixed$ (stereo_width, 2)
        ... + "  |  " + (if representation = 1 then "PCA per triplet" else "shared PCA" fi) + "  |  expansion " + (if dynamic_expansion = 0 then "off" else fixed$ (dynamic_expansion, 2) fi)
    @panel: 7, .ySum, .ySum + 0.48, 0, 1, 0, 1
    Draw inner box
    removeObject: .tS, .tE
    Font size: 10
    Colour: "Black"
    Select outer viewport: 0, 8, 0, .bottom
endproc
