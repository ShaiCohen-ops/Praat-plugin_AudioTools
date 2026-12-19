# ============================================================
# Praat AudioTools Plugin - Hybrid Systems
# Script:      Interactive_Vocal_Tract_Lab.praat
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email:       shai.cohen@biu.ac.il
# Version:     2.0 (2026)
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# INTERACTIVE VOCAL TRACT LAB
# From an Acoustic Laboratory to a Real-Time Articulatory Instrument
#
#     Geometry generates acoustics.  Acoustics generates timbre.
#     Gesture transforms geometry.
#
# Description:
#   Launches the Python application interactive_vocal_tract_lab.py.  In it a
#   tube of 40 cross-sections (glottis -> lips) is played continuously: drag
#   the tongue, jaw, lips, pharynx and larynx, draw the area function, record
#   and transform articulatory gestures.  Praat's lossy VocalTract model turns
#   the geometry into the transfer function that filters the excitation -
#   internal sources or the selected Sound (a sustained cello note through
#   moving cavities, a voice, percussion...).  "Return to Praat" in the
#   application sends the chosen results back here as new objects.
#
# Changelog v2.0 (2026):
#   - Hybrid system (this launcher + interactive_vocal_tract_lab.py, side by
#     side in plugin_AudioTools/py/), replacing the native Demo-window v1.0.
#     v1.0 remains the numerical reference: the Python Full Quality engine
#     reproduces it to better than -280 dB (see the manual, --selftest).
#   - Session protocol of the AudioTools hybrid scripts (Acoustic Morphology
#     Composer): manifest, probe before the session folder exists, done.tsv
#     written last, error.txt, alive.txt, zero residue.
#   - A selected Sound is optional; Praat's native phone area functions are
#     passed to Python in the manifest (no copy of Praat data in Python).
#   - Praat's "Save as 32-bit WAV file" writes 32-bit INTEGER PCM and clips
#     above +-1 (measured on 6.4.06 and 7.0): a louder source is exported
#     scaled by a power of two and Python restores the factor exactly.
#   - Praat 6.4.06 can refuse to create a NEW file ("Cannot create file ...
#     Hint: this is a folder, not a file") - it reads an uninitialised stat
#     result (strace: stat -> ENOENT, no open). It happened in up to half of
#     the test runs. Praat now writes only into files Python created first,
#     and the dependency probe is passed with -c instead of a file: 0 failures
#     in 100 consecutive runs.
#   - Live audio: the output stream is float32 (float64 was refused by
#     PortAudio: "Invalid output sample format" - silence on every system).
#
# Usage:
#   Select one Sound (any number of channels; mixed to mono) or nothing, run
#   this script.  Praat waits (runSubprocess blocks) until the lab window is
#   closed.
#
# Session protocol (no Objects-list access while Python runs):
#   1. A private session folder is created under the temporary directory.
#   2. The Sound (if any) is exported there as a 32-bit WAV (the original
#      object is never modified), with manifest.json describing the session.
#   3. Python writes its files, then done.json, then done.tsv LAST (atomic
#      rename) - one line per output: kind <TAB> object name <TAB> file.
#   4. Praat imports ONLY what done.tsv lists.  No done.tsv = cancelled:
#      nothing is imported.  error.txt = Python crashed: its traceback goes to
#      the Info window.
#
# Output objects (names are made collision-safe with a _2, _3 ... suffix):
#   <source>_vocal_tract          Full Quality render (current geometry)
#   <source>_gesture              Full Quality render of the gesture
#   <source>_performance          recorded live performance
#   <source>_excitation           excitation used for the render
#   IVTL_geometry                 VocalTract (current geometry)
#   IVTL_transfer_function        Spectrum built here by VocalTract: To Spectrum
#   IVTL_trajectory               VocalTractTier (gesture keyframes, 50 ms)
#   <source>_vocal_tract          Formant (burg) of the render
#   IVTL_geometry_table, IVTL_gesture   Tables
#
# Notes:
#   - Praat 7.0 gates file writing, deletion and subprocesses behind FULL
#     TRUST; askForTrust() is called on 7.0+ only (never evaluated on 6.x).
#   - Python 3.9+ with PySide6, numpy, scipy, soundfile, pyqtgraph,
#     sounddevice (live audio) and praat-parselmouth (measured formants):
#       python -m pip install PySide6 numpy scipy soundfile pyqtgraph sounddevice praat-parselmouth
#   - Paths with spaces and non-ASCII characters are passed to Python as
#     separate arguments (no shell) and in a JSON manifest.
# ============================================================

form Interactive Vocal Tract Lab
    comment Select one Sound (or none), press OK: the lab opens and Praat waits.
    comment Results come back when you press "Return to Praat" in the lab.
    optionmenu Initial_geometry 1
        option A /a/
        option E /e/
        option I /i/
        option O /o/
        option U /u/
        option Neutral tract
        option Uniform tube
    optionmenu Initial_source 1
        option Glottal-like pulse
        option Sawtooth
        option Pulse train
        option White noise
        option Pink noise
        option Breath-like noise
        option Mixed pulse + noise
        option Impulse
        option Selected Sound
    boolean Creative_limits 0
    boolean Keep_session_files 0
endform

# ---- EDIT THIS LINE IF YOUR PYTHON ENVIRONMENT IS ELSEWHERE ----
pyCandidate1$ = "C:/Users/user/praat_ddsp_env/Scripts/python.exe"
# ----------------------------------------------------------------

# ---- Praat 7 trust ----
if praatVersion >= 7000
    trustGranted = askForTrust ()
endif

# ---- Selection: one Sound or nothing ----
snd = 0
sndName$ = ""
if numberOfSelected ("Sound") = 1 and numberOfSelected () = 1
    snd = selected ("Sound")
    sndName$ = selected$ ("Sound")
    selectObject: snd
    srcDur = Get total duration
    srcSR = Get sampling frequency
    srcCh = Get number of channels
    srcN = Get number of samples
    if srcDur < 0.01
        exitScript: "The Sound is shorter than 10 ms."
    endif
    if srcDur > 1800
        exitScript: "The Sound is longer than 30 minutes."
    endif
elsif numberOfSelected () > 0
    exitScript: "Select exactly one Sound, or nothing (internal excitation only)."
endif

# ---- Locate the Python application ----
# next to this script (plugin_AudioTools/py/), else the installed plugin folder
pluginDir$ = preferencesDirectory$ + "/plugin_AudioTools/"
pythonScript$ = defaultDirectory$ + "/interactive_vocal_tract_lab.py"
if not fileReadable (pythonScript$)
    pythonScript$ = pluginDir$ + "py/interactive_vocal_tract_lab.py"
endif
if not fileReadable (pythonScript$)
    exitScript: "Cannot find interactive_vocal_tract_lab.py." + newline$
        ... + "Expected at: " + pluginDir$ + "py/" + newline$
        ... + "(it belongs next to this script, in plugin_AudioTools/py/)."
endif

# ---- Temporary folder ----
# On Windows Praat's temporaryDirectory$ can be the user's home folder; the
# system temp folder (%TEMP%) is the right place for short-lived files.
tempBase$ = temporaryDirectory$
if windows
    sysTemp$ = environment$ ("TEMP")
    if sysTemp$ <> ""
        if folderExists (sysTemp$)
            tempBase$ = sysTemp$
        endif
    endif
endif
tempBase$ = replace$ (tempBase$, "\", "/", 0)
sessionTag$ = string$ (randomInteger (100000, 999999))
sessionDir$ = tempBase$ + "/IVTL_session_" + sessionTag$
while folderExists (sessionDir$)
    sessionTag$ = string$ (randomInteger (100000, 999999))
    sessionDir$ = tempBase$ + "/IVTL_session_" + sessionTag$
endwhile
sessionCreated = 0

manifestFile$ = sessionDir$ + "/manifest.json"
inputFile$ = sessionDir$ + "/input.wav"
doneFile$ = sessionDir$ + "/done.tsv"
doneJson$ = sessionDir$ + "/done.json"
errorFile$ = sessionDir$ + "/error.txt"
aliveFile$ = sessionDir$ + "/alive.txt"
# the dependency probe runs BEFORE the session folder exists (plain files in
# the temp folder), so a missing Python never leaves a folder behind
probeScript$ = tempBase$ + "/IVTL_probe_" + sessionTag$ + ".py"
probeOk$ = tempBase$ + "/IVTL_probe_" + sessionTag$ + "_ok.txt"
probeMissing$ = tempBase$ + "/IVTL_probe_" + sessionTag$ + "_missing.txt"

# ---- Python dependency probe (no shell; result written to a file) ----
# The probe code is passed with -c, not written to a file by Praat: Praat
# 6.4.06 sometimes refuses to create a NEW file ("this is a folder, not a
# file": it reads an uninitialised stat result when the file does not exist
# yet - traced with strace). Files that Praat writes are therefore created
# empty by Python first (see the session folder below). Single quotes and \n
# only, so the argument survives Windows command-line quoting unchanged.
probeCode$ = "exec('import sys\nm = []\nfor n in sys.argv[3].split(\',\'):\n    try:\n        __import__(n)\n"
probeCode$ = probeCode$ + "    except Exception:\n        m.append(n)\no = []\nfor n in sys.argv[4].split(\',\'):\n"
probeCode$ = probeCode$ + "    try:\n        __import__(n)\n        o.append(n)\n    except Exception:\n        o.append(\'no \' + n)\n"
probeCode$ = probeCode$ + "v = \'%d.%d\' % sys.version_info[:2]\nif sys.version_info < (3, 9):\n"
probeCode$ = probeCode$ + "    m.append(\'Python >= 3.9 (found \' + v + \')\')\n"
probeCode$ = probeCode$ + "t = v + (\' - missing: \' + \', \'.join(m) if m else \' + \' + \' \'.join(o))\n"
probeCode$ = probeCode$ + "open(sys.argv[2] if m else sys.argv[1], \'w\', encoding=\'utf-8\').write(t)\n')"
probeReq$ = "PySide6,numpy,scipy,soundfile,pyqtgraph"
probeOpt$ = "sounddevice,parselmouth"

nPyCand = 1
if macintosh
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "/opt/homebrew/bin/python3"
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "/usr/local/bin/python3"
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "python3"
elsif windows
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "python"
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "py"
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "python3"
else
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "python3"
    nPyCand = nPyCand + 1
    pyCandidate'nPyCand'$ = "python"
endif

pythonCmd$ = ""
pyInfo$ = ""
pyTried$ = ""
for iPy to nPyCand
    cand$ = pyCandidate'iPy'$
    if pythonCmd$ = ""
        isBare = (cand$ = "python3") or (cand$ = "python") or (cand$ = "py")
        if isBare or fileReadable (cand$)
            if fileReadable (probeOk$)
                deleteFile: probeOk$
            endif
            if fileReadable (probeMissing$)
                deleteFile: probeMissing$
            endif
            nocheck runSubprocess: cand$, "-c", probeCode$, probeOk$, probeMissing$, probeReq$, probeOpt$
            if fileReadable (probeOk$)
                pythonCmd$ = cand$
                pyInfo$ = readFile$ (probeOk$)
            elsif fileReadable (probeMissing$)
                pyTried$ = pyTried$ + "  - " + cand$ + ": Python " + readFile$ (probeMissing$) + newline$
            else
                pyTried$ = pyTried$ + "  - " + cand$ + ": not found / did not run" + newline$
            endif
        else
            pyTried$ = pyTried$ + "  - " + cand$ + ": file not found" + newline$
        endif
    endif
endfor

if pythonCmd$ = ""
    @cleanUp
    exitScript: "No suitable Python found." + newline$ + newline$
        ... + "Tried:" + newline$ + pyTried$ + newline$
        ... + "Install the requirements into one of them, e.g." + newline$
        ... + "    python -m pip install PySide6 numpy scipy soundfile pyqtgraph sounddevice praat-parselmouth" + newline$
        ... + "or point pyCandidate1$ at the top of this script to your environment."
endif

# ---- Private session folder (removed again at the end) ----
createFolder: sessionDir$
if not folderExists (sessionDir$)
    @cleanUp
    exitScript: "Cannot create the session folder:" + newline$ + sessionDir$
endif
sessionCreated = 1
# Praat writes into existing (empty) files only - see the probe note above
nocheck runSubprocess: pythonCmd$, "-c", "import sys; [open(p, 'ab').close() for p in sys.argv[1:]]", inputFile$, manifestFile$
if not fileReadable (manifestFile$)
    @cleanUp
    exitScript: "Cannot create files in the session folder:" + newline$ + sessionDir$
endif

# ---- Export the Sound (32-bit WAV; a source above full scale is scaled ----
# ---- by a power of two first, because 32-bit WAV is integer PCM that clips) --
sourceScale = 1
if snd > 0
    selectObject: snd
    srcPeak = Get absolute extremum: 0, 0, "none"
    if srcPeak >= 1
        sourceScale = 2 ^ (ceiling (log2 (srcPeak)) + 1)
        tmpExport = Copy: "ivtl_export"
        Formula: "self / " + string$ (sourceScale)
        Save as 32-bit WAV file: inputFile$
        removeObject: tmpExport
    else
        Save as 32-bit WAV file: inputFile$
    endif
endif

# ---- Praat's native phone area functions (cm2) for the presets ----
phones$ = ""
for iPh to 6
    if iPh = 1
        ph$ = "a"
    elsif iPh = 2
        ph$ = "e"
    elsif iPh = 3
        ph$ = "i"
    elsif iPh = 4
        ph$ = "o"
    elsif iPh = 5
        ph$ = "u"
    else
        ph$ = "ka"
    endif
    vtPh = Create Vocal Tract from phone: ph$
    mPh = To Matrix
    nSecPh = Get number of columns
    vals$ = ""
    for iSec to nSecPh
        aPh = Get value in cell: 1, iSec
        if iSec > 1
            vals$ = vals$ + ", "
        endif
        vals$ = vals$ + fixed$ (aPh * 1e4, 6)
    endfor
    removeObject: vtPh, mPh
    if iPh > 1
        phones$ = phones$ + ","
    endif
    phones$ = phones$ + newline$ + "    """ + ph$ + """: [" + vals$ + "]"
endfor

# ---- Manifest (JSON; forward slashes; quotes and backslashes escaped) ----
@jsonPath: sessionDir$
sessionJ$ = jsonPath.s$
inputJ$ = ""
if snd > 0
    @jsonPath: inputFile$
    inputJ$ = jsonPath.s$
endif
@jsonPath: doneFile$
doneJ$ = jsonPath.s$
@jsonPath: errorFile$
errorJ$ = jsonPath.s$
nameJ$ = replace$ (sndName$, "\", "/", 0)
nameJ$ = replace$ (nameJ$, """", "'", 0)

nl$ = newline$
m$ = "{" + nl$
m$ = m$ + "  ""format"": ""IVTL-session-1""," + nl$
m$ = m$ + "  ""source_name"": """ + nameJ$ + """," + nl$
m$ = m$ + "  ""input_file"": """ + inputJ$ + """," + nl$
m$ = m$ + "  ""source_scale"": " + string$ (sourceScale) + "," + nl$
m$ = m$ + "  ""session_dir"": """ + sessionJ$ + """," + nl$
m$ = m$ + "  ""done_file"": """ + doneJ$ + """," + nl$
m$ = m$ + "  ""error_file"": """ + errorJ$ + """," + nl$
@jsonPath: temporaryDirectory$
m$ = m$ + "  ""cleanup_dirs"": [""" + jsonPath.s$ + """]," + nl$
m$ = m$ + "  ""initial_geometry"": " + string$ (initial_geometry) + "," + nl$
m$ = m$ + "  ""initial_source"": " + string$ (initial_source) + "," + nl$
m$ = m$ + "  ""creative"": " + string$ (creative_limits) + "," + nl$
m$ = m$ + "  ""lab_sample_rate"": 48000," + nl$
m$ = m$ + "  ""phones"": {" + phones$ + nl$ + "  }," + nl$
m$ = m$ + "  ""praat_version"": """ + praatVersion$ + """" + nl$
m$ = m$ + "}"
writeFile: manifestFile$, m$

clearinfo
appendInfoLine: "=== Interactive Vocal Tract Lab 2.0 ==="
if snd > 0
    appendInfoLine: "Source:   ", sndName$, "  (", fixed$ (srcDur, 3), " s, ", srcSR, " Hz, ", srcCh, " ch)"
    if sourceScale > 1
        appendInfoLine: "          peak ", fixed$ (srcPeak, 3), " exported scaled by 1/", sourceScale, " (restored exactly in Python)"
    endif
else
    appendInfoLine: "Source:   none selected - internal excitation"
endif
appendInfoLine: "Python:   ", pythonCmd$, "  (Python ", pyInfo$, ")"
appendInfoLine: "App:      ", pythonScript$
appendInfoLine: "Session:  ", sessionDir$
appendInfoLine: ""
appendInfoLine: "The lab window is open - Praat waits until you close it."

# ---- Launch (blocks until the window closes) ----
nocheck runSubprocess: pythonCmd$, pythonScript$, manifestFile$

# ---- Python crashed ----
if fileReadable (errorFile$)
    err$ = readFile$ (errorFile$)
    appendInfoLine: ""
    appendInfoLine: "--- Python error ---"
    appendInfoLine: err$
    appendInfoLine: "--------------------"
    @cleanUp
    exitScript: "The lab stopped with an error - see the Info window."
endif

# ---- No completion manifest: cancelled, crashed, or never started ----
if not fileReadable (doneFile$)
    alive$ = ""
    if fileReadable (aliveFile$)
        alive$ = readFile$ (aliveFile$)
    endif
    @cleanUp
    if snd > 0
        selectObject: snd
    endif
    if startsWith (alive$, "closed")
        appendInfoLine: "Closed without 'Return to Praat' - nothing imported."
        exitScript: "Interactive Vocal Tract Lab: cancelled, nothing imported."
    elsif startsWith (alive$, "running")
        appendInfoLine: "The lab ended unexpectedly (no error report) - nothing imported."
        exitScript: "The lab ended unexpectedly - nothing imported." + newline$
            ... + "Run it from a terminal to see the message:" + newline$
            ... + pythonCmd$ + " """ + pythonScript$ + """"
    else
        appendInfoLine: "The lab did not start - nothing imported."
        exitScript: "The lab did not start (" + pythonCmd$ + ")." + newline$
            ... + "Run it from a terminal to see the message:" + newline$
            ... + pythonCmd$ + " """ + pythonScript$ + """"
    endif
endif

# ---- Import exactly what done.tsv lists ----
listing = Read Strings from raw text file: doneFile$
nLines = Get number of strings
nImported = 0
nSkipped = 0
mainSound = 0
imp = 0
for iLine to nLines
    selectObject: listing
    line$ = Get string: iLine
    tab1 = index (line$, tab$)
    if tab1 > 0
        kind$ = left$ (line$, tab1 - 1)
        rest$ = mid$ (line$, tab1 + 1, length (line$) - tab1)
        tab2 = index (rest$, tab$)
        if tab2 > 0
            objName$ = left$ (rest$, tab2 - 1)
            fileName$ = mid$ (rest$, tab2 + 1, length (rest$) - tab2)
            imp = 0
            if kind$ = "formant"
                # built here from the main render; the file column holds the ceiling (Hz)
                if mainSound > 0
                    selectObject: mainSound
                    imp = To Formant (burg): 0.005, 5, number (fileName$), 0.025, 50
                    @importDone: "formant (burg, ceiling " + fileName$ + " Hz)"
                else
                    nSkipped = nSkipped + 1
                    appendInfoLine: "  ! skipped formant analysis (no render imported)"
                endif
            else
                # only plain file names inside the session folder are accepted
                safe = index (fileName$, "/") = 0 and index (fileName$, "\") = 0 and index (fileName$, "..") = 0
                path$ = sessionDir$ + "/" + fileName$
                if safe and fileReadable (path$)
                    if kind$ = "table" or kind$ = "gesture"
                        imp = Read Table from tab-separated file: path$
                        @importDone: kind$
                    elsif kind$ = "tierkeys"
                        keys = Read Table from tab-separated file: path$
                        @buildTier: keys
                        removeObject: keys
                        imp = buildTier.tier
                        @importDone: "VocalTractTier, " + string$ (buildTier.n) + " keyframes"
                    elsif kind$ = "spectrum"
                        vtTmp = Read from file: path$
                        imp = To Spectrum: 4097, 8000, 0.1, "yes", "yes"
                        removeObject: vtTmp
                        @importDone: "Praat VocalTract: To Spectrum (0.02 conj H)"
                    else
                        imp = Read from file: path$
                        @importDone: kind$
                        if kind$ = "render" and mainSound = 0
                            mainSound = imp
                            selectObject: imp
                            mainDur = Get total duration
                            mainSR = Get sampling frequency
                        endif
                    endif
                    if not keep_session_files
                        deleteFile: path$
                    endif
                else
                    nSkipped = nSkipped + 1
                    appendInfoLine: "  ! skipped (missing or unsafe file): ", fileName$
                endif
            endif
        endif
    endif
endfor
removeObject: listing

# ---- Report ----
appendInfoLine: ""
appendInfoLine: "Imported ", nImported, " object(s)", if nSkipped > 0 then ", skipped " + string$ (nSkipped) else "" fi, "."
if mainSound > 0 and snd > 0
    if abs (mainSR - srcSR) > 0.5
        appendInfoLine: "WARNING: rendered sample rate ", mainSR, " Hz differs from the source (", srcSR, " Hz)."
    endif
    if abs (mainDur - srcDur) <= 0.5 / srcSR
        appendInfoLine: "Duration preserved: ", fixed$ (mainDur, 6), " s (source ", fixed$ (srcDur, 6), " s)."
    else
        appendInfoLine: "Duration: ", fixed$ (mainDur, 6), " s (source ", fixed$ (srcDur, 6),
            ... " s) - acoustic decay tail included, as requested in the lab."
    endif
endif
if snd > 0
    appendInfoLine: "The original Sound '", sndName$, "' was not modified."
endif

@cleanUp

if nImported > 0
    selectObject: imp1
    for k from 2 to nImported
        plusObject: imp'k'
    endfor
    if mainSound > 0
        selectObject: mainSound
    endif
elsif snd > 0
    selectObject: snd
endif

# ============================================================
# PROCEDURES
# ============================================================

procedure importDone: .what$
    @uniqueName: objName$
    selectObject: imp
    Rename: uniqueName.s$
    nImported = nImported + 1
    imp'nImported' = imp
    appendInfoLine: "  + ", uniqueName.s$, "  (", .what$, ")"
endproc

# A VocalTractTier from a keyframe table (t, length_cm, a1..a40). A
# VocalTractTier holds one length; the lengths are in the gesture Table.
procedure buildTier: .tab
    selectObject: .tab
    .n = Get number of rows
    .tEnd = Get value: .n, "t"
    .tEnd = max (.tEnd, 0.001)
    .tier = 0
    for .r to .n
        selectObject: .tab
        .t = Get value: .r, "t"
        .len = Get value: .r, "length_cm"
        for .s to 40
            .a[.s] = Get value: .r, "a" + string$ (.s)
        endfor
        .dx = .len / 100 / 40
        .m = Create Matrix: "ivtl_key", 0, .len / 100, 40, .dx, .dx / 2, 1, 1, 1, 1, 1, "0"
        for .s to 40
            Set value: 1, .s, .a[.s] * 1e-4
        endfor
        .vt = To VocalTract
        if .r = 1
            .tier = To VocalTractTier: 0, .tEnd, .t
        else
            selectObject: .tier
            plusObject: .vt
            Add VocalTract: .t
        endif
        removeObject: .m, .vt
    endfor
endproc

procedure jsonPath: .p$
    .s$ = replace$ (.p$, "\", "/", 0)
    .s$ = replace$ (.s$, """", "\""", 0)
endproc

# A name no existing object uses: name, name_2, name_3 ...
procedure uniqueName: .base$
    .s$ = .base$
    .k = 1
    .clash = 1
    while .clash
        .clash = 0
        .n = numberOfSelected ()
        for .i to .n
            .sel[.i] = selected (.i)
        endfor
        nocheck select all
        .nAll = numberOfSelected ()
        for .i to .nAll
            .full$ = selected$ (.i)
            .sp = index (.full$, " ")
            if .sp > 0
                if mid$ (.full$, .sp + 1, length (.full$) - .sp) = .s$ and selected (.i) <> imp
                    .clash = 1
                endif
            endif
        endfor
        selectObject: .sel[1]
        for .i from 2 to .n
            plusObject: .sel[.i]
        endfor
        if .clash
            .k = .k + 1
            .s$ = .base$ + "_" + string$ (.k)
        endif
    endwhile
endproc

procedure cleanUp
    if not keep_session_files
        for .f to 9
            if .f = 9
                .p$ = aliveFile$
            elsif .f = 1
                .p$ = manifestFile$
            elsif .f = 2
                .p$ = inputFile$
            elsif .f = 3
                .p$ = doneFile$
            elsif .f = 4
                .p$ = doneJson$
            elsif .f = 5
                .p$ = errorFile$
            elsif .f = 6
                .p$ = probeScript$
            elsif .f = 7
                .p$ = probeOk$
            else
                .p$ = probeMissing$
            endif
            if fileReadable (.p$)
                deleteFile: .p$
            endif
        endfor
        if sessionCreated
            # any outputs Python wrote but Praat did not import (e.g. after an error)
            .lst = Create Strings as file list: "ivtlLeft", sessionDir$ + "/*"
            .nl = Get number of strings
            for .i to .nl
                selectObject: .lst
                .fn$ = Get string: .i
                deleteFile: sessionDir$ + "/" + .fn$
            endfor
            removeObject: .lst
            # the now empty folder: deleteFile removes it on macOS / Linux, but on
            # Windows Praat's deleteFile cannot remove folders, so Python does it
            # (os.rmdir only ever removes an EMPTY folder)
            deleteFile: sessionDir$
            if folderExists (sessionDir$) and pythonCmd$ <> ""
                nocheck runSubprocess: pythonCmd$, "-c", "import os,sys;os.rmdir(sys.argv[1])", sessionDir$
            endif
        endif
    endif
endproc
