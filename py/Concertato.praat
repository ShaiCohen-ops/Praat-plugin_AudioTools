# ============================================================
# Praat AudioTools - Concertato.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 1.1.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Changelog v1.1.0:
#   - FILES: every run works in its own temporary folder
#     (temporaryDirectory$/concertato_run_<id>) that is deleted, folder
#     included, once the Sounds, analysis tables and graphics are in Praat.
#     On failure the folder and its log are KEPT and their location is
#     reported. The stage marker is removed after a successful run.
#   - CORPUS CACHE menu: Temporary analysis (default; nothing persistent is
#     created), Persistent cache (per-sample: only new or modified samples
#     are re-analysed, deleted samples are dropped from the index), Rebuild.
#     Corpus folders are scanned recursively (nested sub-folders).
#   - TIMELINE menu adds Strict alternation (the next phrase waits for the
#     orchestral event's measured audible decay) and Resonant alternation
#     (it may enter in the residual decay, never during the attack or
#     sustained body). The two v1.0 behaviours remain as "Free interaction"
#     and stay the default; presets do not change the timeline.
#   - ANALYSIS (engine 1.1.0): pitch accepted as harmonic material only with
#     spectral, energy and temporal evidence (removes hum / noise-floor /
#     transition pitches; keeps short notes, vibrato, glissandi, microtones);
#     silent phrases stay silent unless Harmonic memory or Anticipation mode
#     is selected; TextGrid intervals are used exactly; microtonal memory
#     keeps cents; corrected spectral-shift direction in the masking model;
#     register-invariant timbre comparison; stems can no longer clip.
#   - VISUALIZATION redesigned. Menu: Concertante Score (default),
#     Detailed Analysis (the v1.0 six-panel analysis), Selected Orchestral
#     Event, None. The score shows the solo line against orchestral sound
#     objects shaped by their MEASURED envelopes, with unpitched energy in a
#     separate field, a measured solo/orchestra energy strip on the same time
#     axis, and a compact corpus constellation.
#   - Presets, preset values, detailed dialogs and all musical controls are
#     unchanged from v1.0.
#
# Changelog v1.0.0:
#   - First release. Corpus-based generative orchestration after Luciano
#     Berio's Tempi Concertati (1959): a monophonic solo provides the musical
#     material, a user-selected corpus provides the acoustic identity of the
#     orchestra, and the relation between soloist and orchestral body evolves.
#
# Description:
#   Concertato — From melodic succession to harmonic simultaneity, through
#   a user-defined acoustic universe.
#
#   The selected Sound (a monophonic solo) is divided into phrases. Each
#   phrase becomes a vertical orchestral object whose pitch content is
#   derived from the melodic material and realized ONLY with samples from
#   the chosen corpus folder. The realization adapts to the nature of each
#   sample: pitched sounds are transposed, inharmonic sounds have a strong
#   partial aligned with the target, noise is used as excitation for
#   resonator banks tuned to the harmony, percussive sounds supply attacks,
#   evolving sounds keep their internal behaviour. The orchestra responds to,
#   interrupts, anticipates, competes with, absorbs, resonates from, or
#   develops independently of the soloist, and these relations evolve.
#
#   The original solo Sound and the corpus files are never modified.
#
# Pipeline:
#   Praat  — Sound/TextGrid selection, form + presets, solo export,
#            Python call, result Sounds, graphics, cleanup, playback.
#   Python — corpus analysis (+ optional cache), solo analysis + phrases,
#            harmonic construction, joint orchestration, adaptive DSP,
#            event scheduling, mixing, planned / rendered / measured tables.
#
# Graphics (Picture window, 8 inch wide):
#   Concertante Score       — score (A), energy (C), corpus constellation (B)
#   Detailed Analysis       — the analytical panels of v1.0
#   Selected Orchestral Event — one event: layers, targets, envelopes,
#                             measured spectrum
#   Picture window File > Save as PNG/PDF exports; "Save figure PNG" writes
#   a 300-dpi copy to ~/Concertato_figures (an explicit export, never
#   deleted).
#
# Input:
#   Select ONE Sound (the solo). For TextGrid segmentation also select one
#   TextGrid; its first interval tier provides the phrases (labelled
#   intervals if any are labelled, otherwise all intervals).
#
# Python engine: concertato.py
#   (plugin_AudioTools/py/ or next to this script)
#
# Dependencies (Python):
#   pip install numpy scipy soundfile
# ============================================================

# ---- OS-Specific Python Discovery ----
if macintosh
    if fileReadable("/opt/homebrew/bin/python3")
        pythonCmd$ = "/opt/homebrew/bin/python3"
    elsif fileReadable("/Library/Frameworks/Python.framework/Versions/3.14/bin/python3")
        pythonCmd$ = "/Library/Frameworks/Python.framework/Versions/3.14/bin/python3"
    elsif fileReadable("/usr/local/bin/python3")
        pythonCmd$ = "/usr/local/bin/python3"
    else
        pythonCmd$ = "python3"
    endif
elsif windows
    pythonCmd$ = "python"
else
    pythonCmd$ = "python3"
endif

# ---- Paths Setup ----
pluginDir$    = preferencesDirectory$ + "/plugin_AudioTools/"
pythonScript$ = pluginDir$ + "py/concertato.py"
if not fileReadable(pythonScript$)
    pythonScript$ = defaultDirectory$ + "/concertato.py"
endif
if not fileReadable(pythonScript$)
    exitScript: "Cannot find concertato.py" + newline$ + "Expected at: " + pluginDir$ + "py/" + newline$ + "or next to this script."
endif

# ---- Selection ----
if numberOfSelected("Sound") <> 1
    exitScript: "Select exactly one Sound (the monophonic solo)." + newline$ + "For TextGrid phrase segmentation, also select one TextGrid."
endif
soundID = selected("Sound")
soundName$ = selected$("Sound")
tgID = 0
if numberOfSelected("TextGrid") = 1
    tgID = selected("TextGrid")
endif

# ---- FORM ----
form Concertato v1.1.0
    comment === Corpus (WAV / AIFF / FLAC folder incl. sub-folders; blank = dialog) ===
    sentence Corpus_folder 
    optionmenu Preset: 1
        option Concertato — Berio Inspired
        option Violent Interruptions
        option Imaginary Orchestra
        option Noise Orchestra
        option Electronic Opposition
        option Metallic Architecture
        option Spectral Resonance
        option Ghost Orchestra
        option Competing Attentions
        option Progressive Alienation
        option Cumulative Memory
        option Chaotic Concertato
        option Custom
    optionmenu Timeline: 1
        option Free interaction — overlap (solo timeline preserved)
        option Free interaction — insertion (orchestra may open time)
        option Strict alternation (wait for the audible decay)
        option Resonant alternation (enter during the residual decay)
    optionmenu Phrase_segmentation: 1
        option Automatic adaptive
        option Silence-based
        option Fixed duration
        option Event count
        option TextGrid (select it with the Sound)
    optionmenu Corpus_cache: 1
        option Temporary analysis — delete after execution
        option Persistent cache — reuse between executions
        option Rebuild persistent cache
    comment === Dynamics and space ===
    real Solo_level_dB 0
    real Orchestra_level_dB 6
    real Stereo_width 0.9
    integer Random_seed 1
    boolean Separate_stems 0
    boolean Detailed_settings 0
    comment === Visualization ===
    optionmenu Visualization: 1
        option Concertante Score
        option Detailed Analysis
        option Selected Orchestral Event
        option None
    natural Event_number 1
    boolean Save_figure_PNG 0
    boolean Play_result 1
endform


# ============================================================
# PRESETS — musical behaviour only. They never set levels, width, seed,
# stems, visualization or playback.
# ============================================================
# harmony_mode: 1 literal 2 octave 3 weighted 4 spectral 5 interval
#               6 memory 7 anticipation 8 microtonal 9 hybrid
# orchestration_strategy: 1 similarity 2 opposition 3 diversity 4 fusion
#               5 complementarity 6 random 7 evolution 8 hybrid
# concertante_relation: 1 response 2 interruption 3 anticipation
#               4 interference 5 fusion 6 resonance 7 counterpoint 8 evolving
# morphology:   1 explosive 2 block 3 emergence 4 blooming 5 fragmented
#               6 acceleration 7 disintegration 8 decay 9 hybrid
presetName$ [1] = "Concertato — Berio Inspired"
presetName$ [2] = "Violent Interruptions"
presetName$ [3] = "Imaginary Orchestra"
presetName$ [4] = "Noise Orchestra"
presetName$ [5] = "Electronic Opposition"
presetName$ [6] = "Metallic Architecture"
presetName$ [7] = "Spectral Resonance"
presetName$ [8] = "Ghost Orchestra"
presetName$ [9] = "Competing Attentions"
presetName$ [10] = "Progressive Alienation"
presetName$ [11] = "Cumulative Memory"
presetName$ [12] = "Chaotic Concertato"
presetName$ [13] = "Custom"

# Base values (= Concertato — Berio Inspired; also the starting point of Custom)
harmony_mode = 9
harmonic_fidelity = 0.70
chord_voices = 7
register_spread = 3.0
harmonic_memory = 0.35
partial_stretch = 0.0
orchestration_strategy = 8
timbral_relation = 0.0
corpus_identity = 0.6
orchestral_memory = 0.6
orchestral_density = 0.6
randomness = 0.15
resonator_bias = 0.0
concertante_relation = 8
temporal_independence = 0.45
morphology = 9
internal_activity = 0.5
event_length = 1.0
resonance_bandwidth = 25
resonance_strength = 0.7
noise_preservation = 0.3
dynamic_contrast = 14
spatial_separation = 0.5
spatial_motion = 0.35
register_panning = 0.6
evolution = 0.6
phrase_length = 6.0
notes_per_phrase = 8
dynCenter = 0
drift$ = "berio"

if preset = 2
    harmony_mode = 3
    harmonic_fidelity = 0.8
    chord_voices = 9
    register_spread = 4.0
    harmonic_memory = 0.2
    orchestration_strategy = 2
    timbral_relation = -0.6
    corpus_identity = 0.5
    orchestral_memory = 0.5
    orchestral_density = 0.85
    randomness = 0.25
    concertante_relation = 2
    temporal_independence = 0.2
    morphology = 9
    internal_activity = 0.35
    event_length = 0.7
    resonance_bandwidth = 30
    resonance_strength = 0.6
    noise_preservation = 0.4
    dynamic_contrast = 24
    spatial_separation = 0.8
    spatial_motion = 0.15
    register_panning = 0.7
    evolution = 0.3
    dynCenter = 3
    drift$ = "violent"
elsif preset = 3
    harmony_mode = 3
    harmonic_fidelity = 0.75
    chord_voices = 8
    register_spread = 3.5
    harmonic_memory = 0.4
    orchestration_strategy = 5
    timbral_relation = 0.2
    corpus_identity = 0.75
    orchestral_memory = 0.9
    orchestral_density = 0.7
    randomness = 0.1
    concertante_relation = 8
    temporal_independence = 0.4
    morphology = 9
    internal_activity = 0.45
    event_length = 1.1
    resonance_bandwidth = 20
    dynamic_contrast = 12
    spatial_separation = 0.4
    spatial_motion = 0.3
    register_panning = 0.8
    evolution = 0.4
    drift$ = "imaginary"
elsif preset = 4
    harmony_mode = 4
    harmonic_fidelity = 0.6
    chord_voices = 9
    register_spread = 3.5
    harmonic_memory = 0.3
    orchestration_strategy = 3
    timbral_relation = 0.0
    corpus_identity = 0.3
    orchestral_memory = 0.5
    orchestral_density = 0.7
    randomness = 0.2
    resonator_bias = 1.0
    concertante_relation = 8
    temporal_independence = 0.45
    morphology = 9
    internal_activity = 0.55
    event_length = 1.2
    resonance_bandwidth = 12
    resonance_strength = 0.95
    noise_preservation = 0.15
    dynamic_contrast = 14
    spatial_separation = 0.5
    spatial_motion = 0.4
    register_panning = 0.6
    evolution = 0.5
    drift$ = "noise"
elsif preset = 5
    harmony_mode = 2
    harmonic_fidelity = 0.9
    chord_voices = 6
    register_spread = 3.0
    harmonic_memory = 0.2
    orchestration_strategy = 2
    timbral_relation = -0.9
    corpus_identity = 0.9
    orchestral_memory = 0.6
    orchestral_density = 0.55
    randomness = 0.15
    resonator_bias = -0.3
    concertante_relation = 4
    temporal_independence = 0.6
    morphology = 5
    internal_activity = 0.75
    event_length = 0.9
    resonance_bandwidth = 30
    resonance_strength = 0.5
    noise_preservation = 0.5
    dynamic_contrast = 12
    spatial_separation = 1.0
    spatial_motion = 0.7
    register_panning = 0.5
    evolution = 0.5
    drift$ = "opposition"
elsif preset = 6
    harmony_mode = 4
    harmonic_fidelity = 0.55
    chord_voices = 9
    register_spread = 4.0
    harmonic_memory = 0.3
    partial_stretch = 0.07
    orchestration_strategy = 3
    timbral_relation = -0.2
    corpus_identity = 0.5
    orchestral_memory = 0.6
    orchestral_density = 0.65
    randomness = 0.15
    resonator_bias = 0.5
    concertante_relation = 6
    temporal_independence = 0.35
    morphology = 8
    internal_activity = 0.3
    event_length = 1.3
    resonance_bandwidth = 8
    resonance_strength = 0.85
    noise_preservation = 0.2
    dynamic_contrast = 16
    spatial_separation = 0.6
    spatial_motion = 0.25
    register_panning = 0.8
    evolution = 0.4
    drift$ = "metallic"
elsif preset = 7
    harmony_mode = 4
    harmonic_fidelity = 0.5
    chord_voices = 10
    register_spread = 4.0
    harmonic_memory = 0.4
    orchestration_strategy = 1
    timbral_relation = 0.4
    corpus_identity = 0.5
    orchestral_memory = 0.6
    orchestral_density = 0.7
    randomness = 0.1
    resonator_bias = 0.35
    concertante_relation = 6
    temporal_independence = 0.3
    morphology = 4
    internal_activity = 0.4
    event_length = 1.4
    resonance_bandwidth = 18
    resonance_strength = 0.8
    noise_preservation = 0.25
    dynamic_contrast = 10
    spatial_separation = 0.4
    spatial_motion = 0.3
    register_panning = 0.7
    evolution = 0.5
    drift$ = "spectral"
elsif preset = 8
    harmony_mode = 1
    harmonic_fidelity = 0.85
    chord_voices = 5
    register_spread = 2.5
    harmonic_memory = 0.3
    orchestration_strategy = 1
    timbral_relation = 0.5
    corpus_identity = 0.8
    orchestral_memory = 0.7
    orchestral_density = 0.3
    randomness = 0.15
    resonator_bias = 0.2
    concertante_relation = 3
    temporal_independence = 0.5
    morphology = 3
    internal_activity = 0.25
    event_length = 1.6
    resonance_bandwidth = 30
    resonance_strength = 0.55
    noise_preservation = 0.6
    dynamic_contrast = 8
    spatial_separation = 0.6
    spatial_motion = 0.5
    register_panning = 0.4
    evolution = 0.4
    dynCenter = -12
    drift$ = "ghost"
elsif preset = 9
    harmony_mode = 5
    harmonic_fidelity = 0.6
    chord_voices = 7
    register_spread = 3.5
    harmonic_memory = 0.2
    orchestration_strategy = 2
    timbral_relation = -0.5
    corpus_identity = 0.6
    orchestral_memory = 0.4
    orchestral_density = 0.6
    randomness = 0.3
    concertante_relation = 4
    temporal_independence = 0.85
    morphology = 9
    internal_activity = 0.8
    event_length = 1.0
    dynamic_contrast = 10
    spatial_separation = 0.9
    spatial_motion = 0.6
    register_panning = 0.6
    evolution = 0.6
    drift$ = "competing"
elsif preset = 10
    harmony_mode = 9
    harmonic_fidelity = 0.9
    harmonic_memory = 0.3
    orchestration_strategy = 7
    timbral_relation = 0.6
    corpus_identity = 0.4
    orchestral_memory = 0.4
    orchestral_density = 0.55
    randomness = 0.15
    concertante_relation = 8
    temporal_independence = 0.3
    morphology = 9
    spatial_separation = 0.4
    spatial_motion = 0.3
    evolution = 1.0
    drift$ = "alienation"
elsif preset = 11
    harmony_mode = 6
    harmonic_fidelity = 0.75
    harmonic_memory = 0.85
    orchestration_strategy = 1
    timbral_relation = 0.2
    corpus_identity = 0.6
    orchestral_memory = 0.9
    orchestral_density = 0.5
    randomness = 0.1
    concertante_relation = 1
    temporal_independence = 0.35
    morphology = 8
    internal_activity = 0.4
    event_length = 1.2
    resonance_bandwidth = 22
    dynamic_contrast = 12
    evolution = 0.6
    drift$ = "cumulative"
elsif preset = 12
    harmony_mode = 9
    harmonic_fidelity = 0.4
    chord_voices = 8
    register_spread = 5.0
    harmonic_memory = 0.3
    partial_stretch = 0.03
    orchestration_strategy = 6
    timbral_relation = 0.0
    corpus_identity = 0.3
    orchestral_memory = 0.2
    orchestral_density = 0.7
    randomness = 0.9
    concertante_relation = 8
    temporal_independence = 0.9
    morphology = 9
    internal_activity = 0.9
    event_length = 1.0
    resonance_bandwidth = 40
    resonance_strength = 0.6
    noise_preservation = 0.4
    dynamic_contrast = 20
    spatial_separation = 0.7
    spatial_motion = 0.9
    register_panning = 0.5
    evolution = 0.9
    drift$ = "chaotic"
endif

# ---- Detailed settings: two short dialogs pre-filled with the preset ----
# (Custom always opens them.) Each dialog is kept short enough for a laptop
# screen. The variables were initialised above, so a batch run that skips
# the dialogs still has every value.
detailsShown = 0
if detailed_settings or preset = 13
    detailsShown = 1
    beginPause: "Concertato — harmony and orchestration (" + presetName$ [preset] + ")"
        comment: "Harmonic construction (separate from realization)"
        optionmenu: "Harmony mode", harmony_mode
            option: "Literal pitch collection"
            option: "Octave redistribution"
            option: "Weighted pitch accumulation"
            option: "Spectral expansion"
            option: "Interval projection"
            option: "Harmonic memory"
            option: "Anticipation of next phrase"
            option: "Microtonal preservation"
            option: "Hybrid construction"
        real: "Harmonic fidelity", harmonic_fidelity
        natural: "Chord voices", chord_voices
        real: "Register spread", register_spread
        real: "Harmonic memory", harmonic_memory
        real: "Partial stretch", partial_stretch
        comment: "Orchestration (timbral relation: -1 opposition ... +1 similarity)"
        optionmenu: "Orchestration strategy", orchestration_strategy
            option: "Similarity"
            option: "Opposition"
            option: "Diversity"
            option: "Fusion"
            option: "Spectral complementarity"
            option: "Controlled randomness"
            option: "Progressive evolution"
            option: "Hybrid orchestration"
        real: "Timbral relation", timbral_relation
        real: "Corpus identity", corpus_identity
        real: "Orchestral memory", orchestral_memory
        real: "Orchestral density", orchestral_density
        real: "Randomness", randomness
        real: "Resonator bias", resonator_bias
    clicked = endPause: "Cancel", "Next", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
    beginPause: "Concertato — interaction, morphology, space"
        comment: "Concertante interaction"
        optionmenu: "Concertante relation", concertante_relation
            option: "Response"
            option: "Interruption"
            option: "Anticipation"
            option: "Interference"
            option: "Fusion"
            option: "Resonance"
            option: "Autonomous counterpoint"
            option: "Evolving concertato"
        real: "Temporal independence", temporal_independence
        optionmenu: "Morphology", morphology
            option: "Explosive attack"
            option: "Massive sustained block"
            option: "Slow emergence"
            option: "Spectral blooming"
            option: "Fragmented attack"
            option: "Internal acceleration"
            option: "Progressive disintegration"
            option: "Long resonant decay"
            option: "Hybrid morphology"
        real: "Internal activity", internal_activity
        real: "Event length", event_length
        comment: "Resonators (noise / inharmonic excitation); bandwidth in cents"
        real: "Resonance bandwidth", resonance_bandwidth
        real: "Resonance strength", resonance_strength
        real: "Noise preservation", noise_preservation
        comment: "Dynamics, space, form"
        real: "Dynamic contrast", dynamic_contrast
        real: "Spatial separation", spatial_separation
        real: "Spatial motion", spatial_motion
        real: "Register panning", register_panning
        real: "Evolution", evolution
        real: "Phrase length", phrase_length
        natural: "Notes per phrase", notes_per_phrase
    clicked = endPause: "Cancel", "Run", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
endif

# ---- Option-index -> engine keyword ----
hName$ [1] = "literal"
hName$ [2] = "octave"
hName$ [3] = "weighted"
hName$ [4] = "spectral"
hName$ [5] = "interval"
hName$ [6] = "memory"
hName$ [7] = "anticipation"
hName$ [8] = "microtonal"
hName$ [9] = "hybrid"
sName$ [1] = "similarity"
sName$ [2] = "opposition"
sName$ [3] = "diversity"
sName$ [4] = "fusion"
sName$ [5] = "complementarity"
sName$ [6] = "random"
sName$ [7] = "evolution"
sName$ [8] = "hybrid"
rName$ [1] = "response"
rName$ [2] = "interruption"
rName$ [3] = "anticipation"
rName$ [4] = "interference"
rName$ [5] = "fusion"
rName$ [6] = "resonance"
rName$ [7] = "counterpoint"
rName$ [8] = "evolving"
mName$ [1] = "explosive"
mName$ [2] = "block"
mName$ [3] = "emergence"
mName$ [4] = "blooming"
mName$ [5] = "fragmented"
mName$ [6] = "acceleration"
mName$ [7] = "disintegration"
mName$ [8] = "decay"
mName$ [9] = "hybrid"
gName$ [1] = "adaptive"
gName$ [2] = "silence"
gName$ [3] = "fixed"
gName$ [4] = "events"
gName$ [5] = "textgrid"
harmonyStr$ = hName$ [harmony_mode]
strategyStr$ = sName$ [orchestration_strategy]
relationStr$ = rName$ [concertante_relation]
morphStr$ = mName$ [morphology]
segStr$ = gName$ [phrase_segmentation]
tName$ [1] = "overlap"
tName$ [2] = "insertion"
tName$ [3] = "strict"
tName$ [4] = "resonant"
timelineStr$ = tName$ [timeline]
cName$ [1] = "temporary"
cName$ [2] = "persistent"
cName$ [3] = "rebuild"
cacheStr$ = cName$ [corpus_cache]

if phrase_segmentation = 5 and tgID = 0
    exitScript: "TextGrid segmentation needs a TextGrid: select the solo Sound and its TextGrid together."
endif

# ---- Praat 7 full-trust gate (the run writes temporary files and calls Python) ----
if praatVersion >= 7000
    trusted = askForTrust ()
    if not trusted
        exitScript: "Concertato needs permission to write temporary files and run Python."
    endif
endif

# ---- Corpus folder (typed path, or dialog when blank) ----
corpus_folder$ = replace_regex$(corpus_folder$, "^[ \t]*|[ \t]*$", "", 0)
corpus_folder$ = replace_regex$(corpus_folder$, "^""|""$", "", 0)
corpus_folder$ = replace_regex$(corpus_folder$, "[\\/]+$", "", 0)
if corpus_folder$ = ""
    corpus_folder$ = chooseFolder$: "Choose the corpus folder (WAV / AIFF / FLAC)"
    corpus_folder$ = replace_regex$(corpus_folder$, "[\\/]+$", "", 0)
endif
if corpus_folder$ = ""
    exitScript: "Operation cancelled. Please supply a corpus folder."
endif
corpusJ$ = replace_regex$(corpus_folder$, "\\", "/", 0)


# ---- Per-run working folder (deleted after a successful run) ----
tmpBase$ = replace_regex$(temporaryDirectory$, "\\", "/", 0)
tmpBase$ = replace_regex$(tmpBase$, "/+$", "", 0)
runId$ = replace_regex$(date$ (), "[^0-9]", "", 0) + "_" + string$(randomInteger(100000, 999999))
runDir$ = tmpBase$ + "/concertato_run_" + runId$
createDirectory: runDir$
if not folderExists(runDir$)
    exitScript: "Cannot create the temporary working folder:" + newline$ + runDir$
endif
outDir$   = runDir$
argsFile$ = runDir$ + "/args.txt"
soloWav$  = runDir$ + "/solo_in.wav"
tgTsv$    = runDir$ + "/textgrid.tsv"
pyLog$    = runDir$ + "/log.txt"
crashMarker$ = preferencesDirectory$ + "/Concertato_last_stage.txt"
writeFileLine: crashMarker$, "v1.1.0 wrapper_start " + runDir$

# ---- Export the solo (original object untouched) ----
selectObject: soundID
soloPeak = Get absolute extremum: 0, 0, "None"
soloScale = 1
if soloPeak > 0.999
    tmpSolo = Copy: "concertato_tmp"
    soloScale = 0.99 / soloPeak
    Formula: "self * " + string$(soloScale)
    Save as 32-bit WAV file: soloWav$
    removeObject: tmpSolo
else
    Save as 32-bit WAV file: soloWav$
endif
selectObject: soundID
soloDur = Get total duration
soloChannels = Get number of channels
soloSR = Get sampling frequency

# ---- TextGrid phrases -> tsv (first interval tier) ----
tgNote$ = ""
if phrase_segmentation = 5
    selectObject: tgID
    tgXmin = Get start time
    nTiers = Get number of tiers
    tier = 0
    for t to nTiers
        if tier = 0
            isInt = Is interval tier: t
            if isInt
                tier = t
            endif
        endif
    endfor
    if tier = 0
        exitScript: "The selected TextGrid has no interval tier."
    endif
    nInt = Get number of intervals: tier
    nLab = 0
    for i to nInt
        lab$ = Get label of interval: tier, i
        if replace_regex$(lab$, "[ \t]", "", 0) <> ""
            nLab = nLab + 1
        endif
    endfor
    writeFileLine: tgTsv$, ""
    nWritten = 0
    for i to nInt
        lab$ = Get label of interval: tier, i
        if nLab = 0 or replace_regex$(lab$, "[ \t]", "", 0) <> ""
            a = Get start time of interval: tier, i
            b = Get end time of interval: tier, i
            appendFileLine: tgTsv$, fixed$(a - tgXmin, 6), tab$, fixed$(b - tgXmin, 6)
            nWritten = nWritten + 1
        endif
    endfor
    tgNote$ = "tier " + string$(tier) + ", " + string$(nWritten) + " interval(s)" + if nLab = 0 then " (unlabelled: all)" else " (labelled)" fi
endif

# ---- Argument file (avoids the ~1 kB Windows command-line limit) ----
writeFileLine: argsFile$, "solo=", soloWav$
appendFileLine: argsFile$, "corpus=", corpusJ$
appendFileLine: argsFile$, "out_dir=", outDir$
appendFileLine: argsFile$, "cache_mode=", cacheStr$
appendFileLine: argsFile$, "viz_event=", event_number
if phrase_segmentation = 5
    appendFileLine: argsFile$, "textgrid_tsv=", tgTsv$
endif
appendFileLine: argsFile$, "stems=", separate_stems
appendFileLine: argsFile$, "seg_mode=", segStr$
appendFileLine: argsFile$, "phrase_s=", fixed$(phrase_length, 4)
appendFileLine: argsFile$, "events_per_phrase=", notes_per_phrase
appendFileLine: argsFile$, "harmony=", harmonyStr$
appendFileLine: argsFile$, "fidelity=", fixed$(harmonic_fidelity, 4)
appendFileLine: argsFile$, "voices=", chord_voices
appendFileLine: argsFile$, "register_spread=", fixed$(register_spread, 4)
appendFileLine: argsFile$, "harmonic_memory=", fixed$(harmonic_memory, 4)
appendFileLine: argsFile$, "partial_stretch=", fixed$(partial_stretch, 4)
appendFileLine: argsFile$, "strategy=", strategyStr$
appendFileLine: argsFile$, "timbral_relation=", fixed$(timbral_relation, 4)
appendFileLine: argsFile$, "identity=", fixed$(corpus_identity, 4)
appendFileLine: argsFile$, "orch_memory=", fixed$(orchestral_memory, 4)
appendFileLine: argsFile$, "density=", fixed$(orchestral_density, 4)
appendFileLine: argsFile$, "randomness=", fixed$(randomness, 4)
appendFileLine: argsFile$, "realization_bias=", fixed$(resonator_bias, 4)
appendFileLine: argsFile$, "relation=", relationStr$
appendFileLine: argsFile$, "timeline=", timelineStr$
appendFileLine: argsFile$, "independence=", fixed$(temporal_independence, 4)
appendFileLine: argsFile$, "morphology=", morphStr$
appendFileLine: argsFile$, "activity=", fixed$(internal_activity, 4)
appendFileLine: argsFile$, "event_scale=", fixed$(event_length, 4)
appendFileLine: argsFile$, "res_bandwidth=", fixed$(resonance_bandwidth, 4)
appendFileLine: argsFile$, "res_strength=", fixed$(resonance_strength, 4)
appendFileLine: argsFile$, "noise_keep=", fixed$(noise_preservation, 4)
appendFileLine: argsFile$, "solo_db=", fixed$(solo_level_dB, 4)
appendFileLine: argsFile$, "orch_db=", fixed$(orchestra_level_dB, 4)
appendFileLine: argsFile$, "contrast_db=", fixed$(dynamic_contrast, 4)
appendFileLine: argsFile$, "dyn_center_db=", fixed$(dynCenter, 4)
appendFileLine: argsFile$, "width=", fixed$(stereo_width, 4)
appendFileLine: argsFile$, "separation=", fixed$(spatial_separation, 4)
appendFileLine: argsFile$, "motion=", fixed$(spatial_motion, 4)
appendFileLine: argsFile$, "register_pan=", fixed$(register_panning, 4)
appendFileLine: argsFile$, "evolution=", fixed$(evolution, 4)
appendFileLine: argsFile$, "drift=", drift$
appendFileLine: argsFile$, "seed=", random_seed

clearinfo
writeInfoLine: "=== Concertato v1.1.0 ==="
appendInfoLine: "Solo:     ", soundName$, "  (", fixed$(soloDur, 2), " s, ", soloChannels, " ch, ", soloSR, " Hz)"
if soloScale < 1
    appendInfoLine: "          peak ", fixed$(soloPeak, 3), " > 1: exported copy scaled by ", fixed$(soloScale, 4), " (original untouched)"
endif
appendInfoLine: "Corpus:   ", corpusJ$, "  (cache: ", cacheStr$, ")"
appendInfoLine: "Preset:   ", presetName$ [preset], if detailsShown then "  (detailed settings shown)" else "" fi
appendInfoLine: "Phrases:  ", segStr$, if tgNote$ <> "" then "  — " + tgNote$ else "" fi
appendInfoLine: "Timeline: ", timelineStr$
appendInfoLine: "Praat:    ", praatVersion$
appendInfoLine: "Python:   ", pythonCmd$
appendInfoLine: "Engine:   ", pythonScript$
appendInfoLine: ""
appendInfoLine: "[1/3] Running Python engine..."

# ============================================================
# Stage 1 — Python engine
# ============================================================
pyCmd$ = pythonCmd$ + " """ + pythonScript$ + """ --args-file """ + argsFile$ + """"
# Never leave Python stdout attached to Praat: one log for stdout + stderr
pyCmd$ = pyCmd$ + " > """ + pyLog$ + """ 2>&1"
if length(pyCmd$) > 900
    appendInfoLine: "  Note: long command line (", length(pyCmd$), " characters)."
endif
writeFileLine: crashMarker$, "before_python_runSystem " + runDir$
runSystem_nocheck: pyCmd$
writeFileLine: crashMarker$, "after_python_runSystem " + runDir$

mixFile$ = outDir$ + "/concertato_mix.wav"
if not fileReadable(mixFile$)
    errMsg$ = ""
    if fileReadable(pyLog$)
        errMsg$ = readFile$(pyLog$)
    endif
    if errMsg$ = ""
        errMsg$ = "(no output captured — is Python on the PATH?)"
    endif
    # diagnostics are KEPT on failure
    exitScript: "Concertato engine failed." + newline$ + newline$ + errMsg$ + newline$ + "Diagnostics kept in: " + runDir$ + newline$ + "(log.txt, args.txt, solo_in.wav)" + newline$ + "Requirements: pip install numpy scipy soundfile"
endif
appendInfoLine: "  Engine complete."

# ============================================================
# Stage 2 — Result Sounds
# ============================================================
appendInfoLine: "[2/3] Reading the composition..."
writeFileLine: crashMarker$, "before_read_mix " + runDir$
mixID = Read from file: mixFile$
outName$ = "Concertato_" + replace_regex$(soundName$, "[^A-Za-z0-9]", "_", 0) + "_" + replace_regex$(presetName$ [preset], "[^A-Za-z]+", "_", 0)
outName$ = replace_regex$(outName$, "_+$", "", 0)
Rename: outName$
outDur = Get total duration
outPeak = Get absolute extremum: 0, 0, "None"
soloStemID = 0
orchStemID = 0
if separate_stems
    if fileReadable(outDir$ + "/concertato_solo.wav")
        soloStemID = Read from file: outDir$ + "/concertato_solo.wav"
        Rename: outName$ + "_solo"
    endif
    if fileReadable(outDir$ + "/concertato_orchestra.wav")
        orchStemID = Read from file: outDir$ + "/concertato_orchestra.wav"
        Rename: outName$ + "_orchestra"
    endif
endif

# ---- Stats ----
statsText$ = ""
if fileReadable(outDir$ + "/stats.txt")
    statsText$ = readFile$(outDir$ + "/stats.txt")
endif
@stat: "n_units"
stUnits$ = stat.v$
@stat: "n_files"
stFiles$ = stat.v$
@stat: "cache_reused"
stReused$ = stat.v$
@stat: "cache_analysed"
stAnalysed$ = stat.v$
@stat: "cache_removed"
stRemoved$ = stat.v$
@stat: "cache_path"
stCachePath$ = stat.v$
@stat: "n_phrases"
stPhrases$ = stat.v$
@stat: "n_silent_phrases"
stSilent$ = stat.v$
@stat: "n_events"
stEvents$ = stat.v$
@stat: "n_tacet"
stTacet$ = stat.v$
@stat: "n_layers"
stLayers$ = stat.v$
@stat: "n_units_used"
stUsed$ = stat.v$
@stat: "n_notes"
stNotes$ = stat.v$
@stat: "n_pitched_notes"
stPitched$ = stat.v$
@stat: "pitch_rejected"
stRejected$ = stat.v$
@stat: "n_measured_pitch"
stMeasured$ = stat.v$
@stat: "inserted_s"
stInserted$ = stat.v$
@stat: "gain_db"
stGain$ = stat.v$
@stat: "limiter_max_db"
stLim$ = stat.v$
@stat: "limited_ms"
stLimMs$ = stat.v$
@stat: "stem_peak_solo"
stPkSolo$ = stat.v$
@stat: "stem_peak_orch"
stPkOrch$ = stat.v$
@stat: "m_shift"
stShift$ = stat.v$
@stat: "m_align"
stAlign$ = stat.v$
@stat: "m_resonate"
stReson$ = stat.v$
@stat: "classes"
stClasses$ = stat.v$
@stat: "relations"
stRelations$ = stat.v$
@stat: "viz_event"
stVizEvent$ = stat.v$
@stat: "warnings"
stWarn$ = stat.v$
@stat: "timing_total_s"
stTime$ = stat.v$

appendInfoLine: "  Corpus: ", stUnits$, " units from ", stFiles$, " files"
if cacheStr$ <> "temporary"
    appendInfoLine: "  Cache: ", stReused$, " samples reused, ", stAnalysed$, " analysed, ", stRemoved$, " obsolete entries removed"
    appendInfoLine: "         ", stCachePath$
endif
appendInfoLine: "  Categories: ", stClasses$
appendInfoLine: "  Solo: ", stNotes$, " notes (", stPitched$, " pitched; ", stRejected$, " pitch frames rejected for lack of evidence), ", stPhrases$, " phrases (", stSilent$, " silent)"
appendInfoLine: "  Relations: ", stRelations$
appendInfoLine: "  Orchestra: ", stEvents$, " events, ", stLayers$, " layers, ", stUsed$, " distinct corpus units"
appendInfoLine: "  Realization: transposed ", stShift$, " | peak-aligned ", stAlign$, " | resonator ", stReson$, "  (pitch confirmed in the audio: ", stMeasured$, "/", stLayers$, ")"
appendInfoLine: "  Gain staging: global ", stGain$, " dB | limiter max ", stLim$, " dB over ", stLimMs$, " ms | stem peaks solo ", stPkSolo$, " orchestra ", stPkOrch$
if stWarn$ <> "0" and stWarn$ <> "?"
    appendInfoLine: "  Engine warnings: ", stWarn$
    for w to 20
        @stat: "warning_" + string$(w)
        if stat.v$ <> "?"
            appendInfoLine: "    - ", stat.v$
        endif
    endfor
endif

# ============================================================
# Stage 3 — Graphics
# ============================================================
figFile$ = ""
canvasH = 6.4
if visualization < 4
    appendInfoLine: "[3/3] Drawing..."
    writeFileLine: crashMarker$, "before_visualization " + runDir$
    if visualization = 1
        canvasH = 6.4
        @drawConcertanteScore
    elsif visualization = 2
        canvasH = 11.75
        @drawDetailed
    else
        canvasH = 6.0
        @drawSelectedEvent
    endif
    writeFileLine: crashMarker$, "after_visualization " + runDir$
    if save_figure_PNG
        figDir$ = homeDirectory$ + "/Concertato_figures"
        createDirectory: figDir$
        figFile$ = figDir$ + "/" + outName$ + "_seed" + string$(random_seed) + "_" + left$(replace$(visualization$, " ", "_", 0), 14) + ".png"
        Select outer viewport: 0, 8, 0, canvasH
        Save as 300-dpi PNG file: figFile$
    endif
endif

# ============================================================
# Cleanup (everything is now in Praat), final info, playback
# ============================================================
cleanCmd$ = pythonCmd$ + " """ + pythonScript$ + """ --cleanup """ + runDir$ + """"
runSystem_nocheck: cleanCmd$
cleaned = 1
if folderExists(runDir$)
    cleaned = 0
endif

appendInfoLine: ""
appendInfoLine: "=== COMPLETE ==="
appendInfoLine: "Output:   ", outName$, " (stereo, ", fixed$(outDur, 2), " s, peak ", fixed$(outPeak, 3), ")"
if separate_stems
    appendInfoLine: "Stems:    ", outName$, "_solo, ", outName$, "_orchestra (same gain staging; they sum to the mix; neither clips)"
endif
appendInfoLine: "Harmony:  ", harmonyStr$, " | fidelity ", fixed$(harmonic_fidelity, 2), " | voices ", chord_voices, " | spread ", fixed$(register_spread, 1), " oct | memory ", fixed$(harmonic_memory, 2)
appendInfoLine: "Orchestr: ", strategyStr$, " | timbral relation ", fixed$(timbral_relation, 2), " | identity ", fixed$(corpus_identity, 2), " | orch. memory ", fixed$(orchestral_memory, 2), " | density ", fixed$(orchestral_density, 2)
appendInfoLine: "Concert.: ", relationStr$, " | timeline ", timelineStr$, " (+", stInserted$, " s) | independence ", fixed$(temporal_independence, 2), " | morphology ", morphStr$
appendInfoLine: "Space:    solo ", fixed$(solo_level_dB, 1), " dB | orchestra ", fixed$(orchestra_level_dB, 1), " dB | contrast ", fixed$(dynamic_contrast, 1), " dB | width ", fixed$(stereo_width, 2), " | separation ", fixed$(spatial_separation, 2), " | motion ", fixed$(spatial_motion, 2)
appendInfoLine: "Seed:     ", random_seed, " (same seed + settings + corpus = same composition)"
if figFile$ <> ""
    appendInfoLine: "Figure:   ", figFile$
endif
if cleaned
    appendInfoLine: "Files:    temporary working folder removed"
else
    appendInfoLine: "Files:    could not remove ", runDir$, " — delete it manually"
endif
appendInfoLine: "Python:   ", stTime$, " s"

selectObject: mixID
if play_result
    Play
endif
if cleaned and fileReadable(crashMarker$)
    deleteFile: crashMarker$
endif

# ============================================================
# Procedures
# ============================================================

procedure stat: .key$
    .v$ = "?"
    .k$ = newline$ + .key$ + "="
    .t$ = newline$ + statsText$
    .p = index(.t$, .k$)
    if .p > 0
        .start = .p + length(.k$)
        .rest$ = mid$(.t$, .start, length(.t$) - .start + 1)
        .nl = index(.rest$, newline$)
        if .nl > 0
            .v$ = left$(.rest$, .nl - 1)
        else
            .v$ = .rest$
        endif
    endif
endproc

procedure san: .s$
    # Picture-text markup escapes (_ subscript, # bold, % italic, ^ superscript)
    .s$ = replace$(.s$, "\", "/", 0)
    .s$ = replace$(.s$, "_", "\_ ", 0)
    .s$ = replace$(.s$, "#", "\# ", 0)
    .s$ = replace$(.s$, "%", "\% ", 0)
    .s$ = replace$(.s$, "^", "\^ ", 0)
endproc

procedure clsColour: .c$
    if .c$ = "pitched"
        .r = 0.20
        .g = 0.40
        .b = 0.80
    elsif .c$ = "inharmonic"
        .r = 0.90
        .g = 0.55
        .b = 0.10
    elsif .c$ = "noise"
        .r = 0.50
        .g = 0.50
        .b = 0.50
    elsif .c$ = "percussive"
        .r = 0.80
        .g = 0.18
        .b = 0.18
    elsif .c$ = "polyphonic"
        .r = 0.50
        .g = 0.25
        .b = 0.70
    else
        .r = 0.15
        .g = 0.60
        .b = 0.45
    endif
    .col$ = "{" + fixed$(.r, 2) + ", " + fixed$(.g, 2) + ", " + fixed$(.b, 2) + "}"
endproc

procedure relColour: .c$
    if .c$ = "response"
        .col$ = "{0.20, 0.45, 0.75}"
    elsif .c$ = "interruption"
        .col$ = "{0.85, 0.15, 0.20}"
    elsif .c$ = "anticipation"
        .col$ = "{0.95, 0.65, 0.10}"
    elsif .c$ = "interference"
        .col$ = "{0.55, 0.20, 0.65}"
    elsif .c$ = "fusion"
        .col$ = "{0.10, 0.60, 0.55}"
    elsif .c$ = "resonance"
        .col$ = "{0.35, 0.70, 0.25}"
    elsif .c$ = "counterpoint"
        .col$ = "{0.65, 0.40, 0.20}"
    else
        .col$ = "{0.80, 0.80, 0.80}"
    endif
endproc

procedure relAbbrev: .c$
    .a$ = left$(.c$, 4)
    if .c$ = "interruption"
        .a$ = "intr"
    elsif .c$ = "interference"
        .a$ = "infr"
    elsif .c$ = "counterpoint"
        .a$ = "cpt"
    elsif .c$ = "anticipation"
        .a$ = "anti"
    elsif .c$ = "response"
        .a$ = "resp"
    elsif .c$ = "resonance"
        .a$ = "reso"
    endif
endproc

procedure roleColour: .c$
    if .c$ = "attack"
        .col$ = "{0.85, 0.15, 0.20}"
    elsif .c$ = "body"
        .col$ = "{0.15, 0.20, 0.55}"
    elsif .c$ = "sustain"
        .col$ = "{0.10, 0.60, 0.60}"
    elsif .c$ = "texture"
        .col$ = "{0.95, 0.60, 0.10}"
    else
        .col$ = "{0.55, 0.30, 0.70}"
    endif
endproc

procedure kindColour: .c$
    if .c$ = "literal"
        .col$ = "{0.20, 0.40, 0.80}"
    elsif .c$ = "octave"
        .col$ = "{0.15, 0.60, 0.45}"
    elsif .c$ = "doubling"
        .col$ = "{0.50, 0.70, 0.90}"
    elsif .c$ = "spectral"
        .col$ = "{0.90, 0.55, 0.10}"
    elsif .c$ = "interval"
        .col$ = "{0.55, 0.30, 0.70}"
    elsif .c$ = "memory"
        .col$ = "{0.55, 0.35, 0.20}"
    elsif .c$ = "anticipation"
        .col$ = "{0.10, 0.65, 0.70}"
    else
        .col$ = "{0.85, 0.25, 0.45}"
    endif
endproc

procedure niceStep: .span, .n
    .raw = .span / max(.n, 1)
    .p = 10 ^ floor(log10(max(.raw, 1e-9)))
    .f = .raw / .p
    if .f < 1.5
        .step = .p
    elsif .f < 3.5
        .step = 2 * .p
    elsif .f < 7.5
        .step = 5 * .p
    else
        .step = 10 * .p
    endif
endproc

procedure pitchMarks: .lo, .hi
    # note-name ticks at every C inside the range
    .m = ceiling(.lo / 12) * 12
    while .m <= .hi
        .oct = .m / 12 - 1
        One mark left: .m, "no", "yes", "no", "C" + string$(.oct)
        .m = .m + 12
    endwhile
endproc


procedure mutedColour: .c$
    # restrained palette, one hue per acoustic category
    if .c$ = "pitched"
        .r = 0.33
        .g = 0.45
        .b = 0.62
    elsif .c$ = "inharmonic"
        .r = 0.72
        .g = 0.56
        .b = 0.30
    elsif .c$ = "noise"
        .r = 0.55
        .g = 0.54
        .b = 0.52
    elsif .c$ = "percussive"
        .r = 0.66
        .g = 0.36
        .b = 0.30
    elsif .c$ = "polyphonic"
        .r = 0.52
        .g = 0.43
        .b = 0.60
    else
        .r = 0.40
        .g = 0.58
        .b = 0.50
    endif
    .edge$ = "{" + fixed$(.r, 3) + ", " + fixed$(.g, 3) + ", " + fixed$(.b, 3) + "}"
    .fill$ = "{" + fixed$(0.5 * .r + 0.5 * 0.99, 3) + ", " + fixed$(0.5 * .g + 0.5 * 0.985, 3) + ", " + fixed$(0.5 * .b + 0.5 * 0.975, 3) + "}"
    .pale$ = "{" + fixed$(0.25 * .r + 0.75 * 0.99, 3) + ", " + fixed$(0.25 * .g + 0.75 * 0.985, 3) + ", " + fixed$(0.25 * .b + 0.75 * 0.975, 3) + "}"
endproc

procedure layerPitch: .tab, .row
    # measured pitch when the audio confirms one, otherwise the rendered
    # (DSP) pitch; .confirmed tells which
    selectObject: .tab
    .m = Get value: .row, "measured"
    .confirmed = 1
    if .m <= 0
        .m = Get value: .row, "realized"
        .confirmed = 0
    endif
endproc

procedure drawConcertanteScore
    # ---------------- data ----------------
    tSolo = Read Table from tab-separated file: outDir$ + "/viz_solo.tsv"
    nSolo = Get number of rows
    tPh = Read Table from tab-separated file: outDir$ + "/viz_phrases.tsv"
    nPh = Get number of rows
    tEv = Read Table from tab-separated file: outDir$ + "/viz_events.tsv"
    nEv = Get number of rows
    tLy = Read Table from tab-separated file: outDir$ + "/viz_layers.tsv"
    nLy = Get number of rows
    tCorp = Read Table from tab-separated file: outDir$ + "/viz_corpus.tsv"
    nCorp = Get number of rows
    tEn = Read Table from tab-separated file: outDir$ + "/viz_energy.tsv"
    nEn = Get number of rows
    tGap = Read Table from tab-separated file: outDir$ + "/viz_gaps.tsv"
    nGap = Get number of rows

    paper$ = "{0.992, 0.988, 0.978}"
    ink$ = "{0.08, 0.08, 0.10}"
    soft$ = "{0.45, 0.43, 0.40}"
    tMax = outDur
    @niceStep: tMax, 10
    tStep = niceStep.step

    # register range: voiced solo + displayed layer pitches
    minM = 200
    maxM = -200
    selectObject: tSolo
    for i to nSolo
        v = Get value: i, "voiced"
        if v = 1
            m = Get value: i, "midi"
            minM = min(minM, m)
            maxM = max(maxM, m)
        endif
    endfor
    for i to nLy
        @layerPitch: tLy, i
        minM = min(minM, layerPitch.m)
        maxM = max(maxM, layerPitch.m)
    endfor
    if minM > maxM
        minM = 48
        maxM = 84
    endif
    minM = floor(minM) - 2
    maxM = ceiling(maxM) + 2
    rangeM = maxM - minM
    # headroom above the highest pitch: a lane for the relation words
    maxM = maxM + 0.10 * rangeM
    fieldH = 0.17 * rangeM
    fieldTop = minM - 0.02 * rangeM
    yLo = fieldTop - fieldH
    fieldC = yLo + 0.5 * fieldH
    hScale = 0.055 * rangeM
    colStep = 1
    if nLy > 250
        colStep = 2
    endif
    nCols = 48 / colStep

    Erase all
    Line width: 1
    Solid line
    Colour: "Black"

    # ---------------- title ----------------
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.04, 0.40
    Axes: 0, 1, 0, 1
    Colour: ink$
    Text: 0, "left", 0.45, "half", "##Concertato##"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.04, 0.40
    Axes: 0, 1, 0, 1
    Colour: soft$
    @san: soundName$
    t1$ = san.s$
    @san: presetName$ [preset]
    Text: 1, "right", 0.45, "half", t1$ + "  ·  " + san.s$ + "  ·  " + timelineStr$ + " timeline  ·  seed " + string$(random_seed)

    # ================= A. Concertante score =================
    Font size: 6
    Select inner viewport: 0.6, 7.7, 0.55, 3.95
    Axes: 0, tMax, yLo, maxM
    Paint rectangle: paper$, 0, tMax, yLo, maxM
    # time opened by the orchestra (insertions in the solo)
    selectObject: tGap
    for i to nGap
        ga = Get value: i, "a"
        gb = Get value: i, "b"
        Paint rectangle: "{0.968, 0.960, 0.945}", ga, gb, yLo, maxM
    endfor
    # octave grid and the boundary of the unpitched field
    Colour: "{0.90, 0.89, 0.87}"
    m = ceiling(minM / 12) * 12
    while m <= maxM
        Draw line: 0, m, tMax, m
        m = m + 12
    endwhile
    Colour: "{0.82, 0.80, 0.77}"
    Dotted line
    Draw line: 0, fieldTop, tMax, fieldTop
    Solid line
    # phrase boundaries: discreet ticks along the top
    Colour: "{0.60, 0.58, 0.55}"
    selectObject: tPh
    for i to nPh
        pa = Get value: i, "out_start"
        sil = Get value: i, "silent"
        if sil = 0
            Draw line: pa, maxM, pa, maxM - 0.035 * rangeM
        endif
    endfor

    # pass 1: fills (pitched body at register, unpitched energy in the field)
    for i to nLy
        @layerPitch: tLy, i
        m = layerPitch.m
        selectObject: tLy
        on = Get value: i, "on"
        dur = Get value: i, "dur"
        c$ = Get value: i, "cls"
        unp = Get value: i, "unpitched"
        @mutedColour: c$
        for kk to nCols
            k = kk * colStep - (colStep - 1)
            ek = Get value: i, "e" + string$(k)
            x0 = on + (k - 1) * dur / 48
            x1 = on + (k - 1 + colStep) * dur / 48
            h = ek * hScale
            if h > 0.003 * rangeM
                Paint rectangle: mutedColour.fill$, x0, x1, m - h, m + h
            endif
            if unp > 0.15
                hf = ek * unp * 0.45 * fieldH
                if hf > 0.003 * rangeM
                    Paint rectangle: mutedColour.pale$, x0, x1, fieldC - hf, fieldC + hf
                endif
            endif
        endfor
    endfor
    # pass 2: outlines (dotted = pitch not confirmed in the audio) and
    # hatching of the unpitched field
    for i to nLy
        @layerPitch: tLy, i
        m = layerPitch.m
        conf = layerPitch.confirmed
        selectObject: tLy
        on = Get value: i, "on"
        dur = Get value: i, "dur"
        c$ = Get value: i, "cls"
        unp = Get value: i, "unpitched"
        @mutedColour: c$
        Colour: mutedColour.edge$
        if conf = 0
            Dotted line
        endif
        px = on
        ph = 0
        for kk to nCols
            k = kk * colStep - (colStep - 1)
            ek = Get value: i, "e" + string$(k)
            x = on + (k - 0.5) * dur / 48
            h = ek * hScale
            if h > 0.003 * rangeM or ph > 0.003 * rangeM
                Draw line: px, m + ph, x, m + h
                Draw line: px, m - ph, x, m - h
            endif
            px = x
            ph = h
        endfor
        Solid line
        if unp > 0.15
            for kk to nCols
                k = kk * colStep - (colStep - 1)
                if k mod 4 = 1
                    ek = Get value: i, "e" + string$(k)
                    hf = ek * unp * 0.45 * fieldH
                    if hf > 0.003 * rangeM
                        x = on + (k - 0.5) * dur / 48
                        Draw line: x, fieldC - hf, x, fieldC + hf
                    endif
                endif
            endfor
        endif
    endfor
    # vertical orchestral interventions: one stroke per event at its onset,
    # spanning the event's register; weight follows its measured peak level
    pkLo = 0
    pkHi = -200
    selectObject: tEv
    for iv to nEv
        pk = Get value: iv, "peak_db"
        pkHi = max(pkHi, pk)
        if iv = 1
            pkLo = pk
        endif
        pkLo = min(pkLo, pk)
    endfor
    for iv to nEv
        selectObject: tEv
        t0 = Get value: iv, "t0"
        pk = Get value: iv, "peak_db"
        lo = 200
        hi = -200
        for i to nLy
            selectObject: tLy
            evv = Get value: i, "ev"
            if evv = iv
                @layerPitch: tLy, i
                lo = min(lo, layerPitch.m)
                hi = max(hi, layerPitch.m)
            endif
        endfor
        if hi >= lo
            Colour: "{0.30, 0.28, 0.26}"
            Line width: 1 + 2 * (pk - pkLo) / max(pkHi - pkLo, 1)
            Draw line: t0, lo - 0.6, t0, hi + 0.6
            Line width: 1
        endif
    endfor
    # the soloist (line weight adapts to the time scale)
    Colour: ink$
    Line width: if tMax < 40 then 2.6 else if tMax < 90 then 2.0 else 1.6 fi fi
    selectObject: tSolo
    pv = 0
    pt = 0
    pm = 0
    for i to nSolo
        v = Get value: i, "voiced"
        t = Get value: i, "t"
        m = Get value: i, "midi"
        if v = 1 and pv = 1 and t - pt < 0.06
            Draw line: pt, pm, t, m
        endif
        pv = v
        pt = t
        pm = m
    endfor
    Line width: 1
    # relation words (thinned so they never collide)
    Select inner viewport: 0.6, 7.7, 0.55, 3.95
    Axes: 0, tMax, yLo, maxM
    Colour: soft$
    # two staggered rows; a word is dropped only if both rows are occupied
    # a relation is named only where it changes (no repeated labels)
    lastX1 = -1e9
    lastX2 = -1e9
    prevRel$ = ""
    selectObject: tEv
    for iv to nEv
        t0 = Get value: iv, "t0"
        rel$ = Get value: iv, "rel"
        wNeed = 0.07 * tMax
        if rel$ = prevRel$
            # unchanged relation: no label
        elsif t0 - lastX1 > wNeed
            Text: t0 + 0.004 * tMax, "left", maxM - 0.045 * rangeM, "top", "%%" + rel$ + "%%"
            lastX1 = t0
        elsif t0 - lastX2 > wNeed
            Text: t0 + 0.004 * tMax, "left", maxM - 0.095 * rangeM, "top", "%%" + rel$ + "%%"
            lastX2 = t0
        endif
        prevRel$ = rel$
    endfor
    Text: -0.008 * tMax, "right", fieldC, "half", "%%unpitched%%"
    Select inner viewport: 0.6, 7.7, 0.55, 3.95
    Axes: 0, tMax, yLo, maxM
    Colour: soft$
    @pitchMarks: minM, maxM

    # ================= C. Solo / orchestra energy =================
    Font size: 6
    dbTop = -200
    selectObject: tEn
    for i to nEn
        sd = Get value: i, "solo_db"
        od = Get value: i, "orch_db"
        dbTop = max(dbTop, max(sd, od))
    endfor
    dbTop = 6 * ceiling((dbTop + 1) / 6)
    dbBot = dbTop - 54
    Select inner viewport: 0.6, 7.7, 4.10, 4.72
    Axes: 0, tMax, dbBot, dbTop
    Paint rectangle: paper$, 0, tMax, dbBot, dbTop
    for i to nEn
        t = Get value: i, "t"
        sd = Get value: i, "solo_db"
        od = Get value: i, "orch_db"
        if od > dbBot
            col$ = if od - sd > 6 then "{0.55, 0.60, 0.68}" else "{0.78, 0.80, 0.84}" fi
            Paint rectangle: col$, max(0, t - 0.025), min(tMax, t + 0.025), dbBot, min(od, dbTop)
        endif
    endfor
    Colour: ink$
    Line width: 1.5
    pt = 0
    pd = dbBot
    for i to nEn
        t = Get value: i, "t"
        sd = Get value: i, "solo_db"
        sd = max(sd, dbBot)
        if i > 1 and (sd > dbBot + 0.5 or pd > dbBot + 0.5)
            Draw line: pt, pd, t, sd
        endif
        pt = t
        pd = sd
    endfor
    Line width: 1
    Select inner viewport: 0.6, 7.7, 4.10, 4.72
    Axes: 0, tMax, dbBot, dbTop
    Colour: soft$
    Text: tMax * 1.004, "left", dbTop, "half", string$(dbTop) + " dB"
    Text: tMax * 1.004, "left", dbBot, "half", string$(dbBot)
    Text: -0.008 * tMax, "right", 0.5 * (dbTop + dbBot), "half", "%%energy%%"
    Select inner viewport: 0.6, 7.7, 4.10, 4.72
    Axes: 0, tMax, dbBot, dbTop
    Colour: soft$
    Marks bottom every: 1, tStep, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"

    # ================= B. Corpus constellation =================
    xLo = 1e9
    xHi = -1e9
    yLo2 = 1e9
    yHi2 = -1e9
    selectObject: tCorp
    for i to nCorp
        x = Get value: i, "x"
        y = Get value: i, "y"
        xLo = min(xLo, x)
        xHi = max(xHi, x)
        yLo2 = min(yLo2, y)
        yHi2 = max(yHi2, y)
    endfor
    padX = max(0.1, 0.08 * (xHi - xLo))
    padY = max(0.1, 0.10 * (yHi2 - yLo2))
    xLo = xLo - padX
    xHi = xHi + padX
    yLo2 = yLo2 - padY
    yHi2 = yHi2 + padY
    Font size: 6
    Select inner viewport: 0.6, 3.3, 5.28, 6.22
    Axes: xLo, xHi, yLo2, yHi2
    Paint rectangle: paper$, xLo, xHi, yLo2, yHi2
    for i to nCorp
        u = Get value: i, "uses"
        if u = 0
            x = Get value: i, "x"
            y = Get value: i, "y"
            Paint circle (mm): "{0.80, 0.79, 0.77}", x, y, 0.7
        endif
    endfor
    Colour: "{0.30, 0.30, 0.32}"
    selectObject: tEv
    pcx = 0
    pcy = 0
    for iv to nEv
        cx = Get value: iv, "cx"
        cy = Get value: iv, "cy"
        if iv > 1
            Draw line: pcx, pcy, cx, cy
        endif
        pcx = cx
        pcy = cy
    endfor
    selectObject: tCorp
    for i to nCorp
        u = Get value: i, "uses"
        if u > 0
            x = Get value: i, "x"
            y = Get value: i, "y"
            c$ = Get value: i, "cls"
            @mutedColour: c$
            dmm = 1.1 + 0.45 * min(u, 6)
            Paint circle (mm): mutedColour.edge$, x, y, dmm
            if u >= 2
                Colour: "{0.20, 0.20, 0.22}"
                Draw circle (mm): x, y, dmm + 0.45
            endif
        endif
    endfor
    selectObject: tEv
    cx1 = Get value: 1, "cx"
    cy1 = Get value: 1, "cy"
    cxN = Get value: nEv, "cx"
    cyN = Get value: nEv, "cy"
    Colour: "{0.15, 0.15, 0.17}"
    Draw circle (mm): cx1, cy1, 1.8
    Paint circle (mm): "{0.15, 0.15, 0.17}", cxN, cyN, 1.0
    selectObject: tPh
    for i to nPh
        sil = Get value: i, "silent"
        if sil = 0
            x = Get value: i, "px"
            y = Get value: i, "py"
            if x >= xLo and x <= xHi and y >= yLo2 and y <= yHi2
                Paint rectangle: "{0.25, 0.25, 0.27}", x - 0.007 * (xHi - xLo), x + 0.007 * (xHi - xLo), y - 0.012 * (yHi2 - yLo2), y + 0.012 * (yHi2 - yLo2)
            endif
        endif
    endfor

    # ================= caption (legend + one-line summary) =================
    Font size: 6
    Select inner viewport: 3.75, 7.7, 5.24, 6.26
    Axes: 0, 1, 0, 1
    Colour: soft$
    Text: 0, "left", 0.94, "half", "##Score##  black line: solo pitch.  Shapes: orchestral layers at their pitch, height = measured"
    Text: 0, "left", 0.82, "half", "amplitude envelope; dotted outline = pitch not confirmed in the audio; hatched field = unpitched"
    Text: 0, "left", 0.70, "half", "energy; stroke = event onset (weight = level); light bands = time opened in the solo."
    # category swatches: only categories present in this composition
    cls$ [1] = "pitched"
    cls$ [2] = "inharmonic"
    cls$ [3] = "noise"
    cls$ [4] = "percussive"
    cls$ [5] = "polyphonic"
    cls$ [6] = "evolving"
    px = 0
    for k to 6
        cname$ = cls$ [k]
        present = 0
        selectObject: tLy
        for i to nLy
            c$ = Get value: i, "cls"
            if c$ = cname$
                present = 1
            endif
        endfor
        if present
            @mutedColour: cname$
            Paint rectangle: mutedColour.fill$, px, px + 0.035, 0.53, 0.63
            Colour: mutedColour.edge$
            Draw rectangle: px, px + 0.035, 0.53, 0.63
            Colour: soft$
            Text: px + 0.045, "left", 0.58, "half", cname$
            px = px + 0.17
        endif
    endfor
    Text: 0, "left", 0.42, "half", "##Energy##  field: orchestra (darker = dominant by > 6 dB); line: solo; both rendered, same dBFS scale."
    Text: 0, "left", 0.30, "half", "##Constellation##  grey: corpus; colour: activated (size = events); ring: recurring;"
    Text: 0, "left", 0.18, "half", "line: orchestral path (open circle = first event); squares: solo phrases."
    Text: 0, "left", 0.04, "half", stEvents$ + " events · " + stLayers$ + " layers · " + stUsed$ + " corpus units · +" + fixed$(number(stInserted$), 1) + " s opened · " + fixed$(outDur, 1) + " s"
    Font size: 10
    Colour: "Black"
    Select outer viewport: 0, 8, 0, canvasH
    removeObject: tSolo, tPh, tEv, tLy, tCorp, tEn, tGap
endproc

procedure drawSelectedEvent
    tSolo = Read Table from tab-separated file: outDir$ + "/viz_solo.tsv"
    nSolo = Get number of rows
    tEv = Read Table from tab-separated file: outDir$ + "/viz_events.tsv"
    nEv = Get number of rows
    tLy = Read Table from tab-separated file: outDir$ + "/viz_layers.tsv"
    nLy = Get number of rows
    tSp = Read Table from tab-separated file: outDir$ + "/viz_event_spectrum.tsv"
    nSp = Get number of rows
    paper$ = "{0.992, 0.988, 0.978}"
    ink$ = "{0.08, 0.08, 0.10}"
    soft$ = "{0.45, 0.43, 0.40}"
    sel = number(stVizEvent$)
    if sel = undefined
        sel = 1
    endif
    sel = max(1, min(nEv, sel))
    selectObject: tEv
    t0 = Get value: sel, "t0"
    aEnd = Get value: sel, "end"
    bEnd = Get value: sel, "body_end"
    rel$ = Get value: sel, "rel"
    mo$ = Get value: sel, "morph"
    st$ = Get value: sel, "strategy"
    hm$ = Get value: sel, "hmode"
    ovm = Get value: sel, "overlap"
    tdp = Get value: sel, "timbre_dist"
    tdm = Get value: sel, "timbre_dist_meas"
    pkdb = Get value: sel, "peak_db"
    # layers of this event
    nL = 0
    emax = 1e-9
    lEnd = t0
    for i to nLy
        selectObject: tLy
        evv = Get value: i, "ev"
        if evv = sel
            nL = nL + 1
            lyRow [nL] = i
            on = Get value: i, "on"
            dur = Get value: i, "dur"
            lEnd = max(lEnd, on + dur)
            for k to 48
                ek = Get value: i, "e" + string$(k)
                emax = max(emax, ek)
            endfor
        endif
    endfor
    wa = max(0, t0 - 1.0)
    wb = max(aEnd, lEnd) + 0.3
    minM = 200
    maxM = -200
    for j to nL
        @layerPitch: tLy, lyRow [j]
        minM = min(minM, layerPitch.m)
        maxM = max(maxM, layerPitch.m)
        selectObject: tLy
        tg = Get value: lyRow [j], "target"
        minM = min(minM, tg)
        maxM = max(maxM, tg)
    endfor
    selectObject: tSolo
    for i to nSolo
        t = Get value: i, "t"
        v = Get value: i, "voiced"
        if v = 1 and t >= wa and t <= wb
            m = Get value: i, "midi"
            minM = min(minM, m)
            maxM = max(maxM, m)
        endif
    endfor
    if minM > maxM
        minM = 48
        maxM = 84
    endif
    minM = floor(minM) - 2
    maxM = ceiling(maxM) + 2
    rangeM = maxM - minM
    hScale = 0.05 * rangeM
    @niceStep: wb - wa, 8
    tStep = niceStep.step

    Erase all
    Line width: 1
    Solid line
    Font size: 13
    Select inner viewport: 0.6, 7.7, 0.04, 0.40
    Axes: 0, 1, 0, 1
    Colour: ink$
    Text: 0, "left", 0.45, "half", "##Concertato — event " + string$(sel) + "## of " + string$(nEv)
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.04, 0.40
    Axes: 0, 1, 0, 1
    Colour: soft$
    Text: 1, "right", 0.45, "half", rel$ + " · " + mo$ + " · " + st$ + " strategy · " + hm$ + " harmony · " + string$(nL) + " layers"

    # ---- zoomed score: planned targets vs measured pitches ----
    Font size: 6
    Select inner viewport: 0.6, 7.7, 0.55, 2.70
    Axes: wa, wb, minM, maxM
    Paint rectangle: paper$, wa, wb, minM, maxM
    Paint rectangle: "{0.965, 0.958, 0.945}", t0, bEnd, minM, minM + 0.025 * rangeM
    Paint rectangle: "{0.985, 0.978, 0.965}", bEnd, aEnd, minM, minM + 0.025 * rangeM
    Colour: "{0.90, 0.89, 0.87}"
    m = ceiling(minM / 12) * 12
    while m <= maxM
        Draw line: wa, m, wb, m
        m = m + 12
    endwhile
    for j to nL
        i = lyRow [j]
        @layerPitch: tLy, i
        m = layerPitch.m
        conf = layerPitch.confirmed
        selectObject: tLy
        on = Get value: i, "on"
        dur = Get value: i, "dur"
        c$ = Get value: i, "cls"
        @mutedColour: c$
        for k to 48
            ek = Get value: i, "e" + string$(k)
            h = ek / emax * hScale
            if h > 0.003 * rangeM
                Paint rectangle: mutedColour.fill$, on + (k - 1) * dur / 48, on + k * dur / 48, m - h, m + h
            endif
        endfor
        Colour: mutedColour.edge$
        if conf = 0
            Dotted line
        endif
        px = on
        ph = 0
        for k to 48
            ek = Get value: i, "e" + string$(k)
            x = on + (k - 0.5) * dur / 48
            h = ek / emax * hScale
            Draw line: px, m + ph, x, m + h
            Draw line: px, m - ph, x, m - h
            px = x
            ph = h
        endfor
        Solid line
    endfor
    # planned target (hollow) and measured pitch (dot) at each layer onset
    for j to nL
        i = lyRow [j]
        selectObject: tLy
        on = Get value: i, "on"
        tg = Get value: i, "target"
        mm = Get value: i, "measured"
        Colour: "{0.25, 0.25, 0.27}"
        Draw circle (mm): on, tg, 1.5
        if mm > 0
            Paint circle (mm): ink$, on + 0.012 * (wb - wa), mm, 0.8
        endif
    endfor
    Colour: ink$
    Line width: 2.4
    selectObject: tSolo
    pv = 0
    pt = 0
    pm = 0
    for i to nSolo
        v = Get value: i, "voiced"
        t = Get value: i, "t"
        m = Get value: i, "midi"
        if t >= wa and t <= wb and v = 1 and pv = 1 and t - pt < 0.06
            Draw line: pt, pm, t, m
        endif
        pv = v
        pt = t
        pm = m
    endfor
    Line width: 1
    Select inner viewport: 0.6, 7.7, 0.55, 2.70
    Axes: wa, wb, minM, maxM
    Colour: soft$
    @pitchMarks: minM, maxM
    Marks bottom every: 1, tStep, "yes", "yes", "no"
    Text top: "no", "hollow circle = planned target · dot = pitch measured in the rendered layer · dotted outline = not confirmed · bottom band: body (dark) and audible decay (light), measured"

    # ---- independent envelopes, one lane per layer ----
    cdur = 0.5
    for j to nL
        selectObject: tLy
        on = Get value: lyRow [j], "on"
        dur = Get value: lyRow [j], "dur"
        cdur = max(cdur, on - t0 + dur)
    endfor
    Font size: 6
    Select inner viewport: 1.75, 4.0, 3.15, 5.45
    Axes: 0, cdur, 0, max(nL, 1)
    Paint rectangle: paper$, 0, cdur, 0, max(nL, 1)
    for j to nL
        i = lyRow [j]
        selectObject: tLy
        on = Get value: i, "on"
        dur = Get value: i, "dur"
        role$ = Get value: i, "role"
        @roleColour: role$
        yb = nL - j
        for k to 48
            ek = Get value: i, "e" + string$(k)
            hh = 0.85 * ek / emax
            if hh > 0.01
                Paint rectangle: roleColour.col$, on - t0 + (k - 1) * dur / 48, on - t0 + k * dur / 48, yb + 0.05, yb + 0.05 + hh
            endif
        endfor
    endfor
    Select inner viewport: 1.75, 4.0, 3.15, 5.45
    Axes: 0, cdur, 0, max(nL, 1)
    Colour: ink$
    for j to nL
        i = lyRow [j]
        selectObject: tLy
        f$ = Get value: i, "file"
        meth$ = Get value: i, "method"
        f$ = replace_regex$(f$, "^.*/", "", 0)
        @san: left$(f$, 14) + " · " + meth$
        Text: -0.02 * cdur, "right", nL - j + 0.45, "half", san.s$
    endfor
    Select inner viewport: 1.75, 4.0, 3.15, 5.45
    Axes: 0, cdur, 0, max(nL, 1)
    Colour: soft$
    Marks bottom every: 1, max(0.5, round(cdur / 4 * 2) / 2), "yes", "yes", "no"
    Text top: "no", "##Layers##  measured envelopes · red attack, navy body, teal sustain, amber texture, violet decay"
    Text bottom: "yes", "s after event onset"

    # ---- spectral realization ----
    dbHi = -200
    selectObject: tSp
    for i to nSp
        od = Get value: i, "orch_db"
        dbHi = max(dbHi, od)
    endfor
    dbHi = 10 * ceiling((dbHi + 3) / 10)
    dbLo = dbHi - 70
    Select inner viewport: 4.55, 7.7, 3.15, 5.45
    Axes: log10(30), log10(16000), dbLo, dbHi
    Paint rectangle: paper$, log10(30), log10(16000), dbLo, dbHi
    Colour: "{0.70, 0.68, 0.65}"
    for i from 2 to nSp
        f1 = Get value: i - 1, "f"
        f2 = Get value: i, "f"
        s1 = Get value: i - 1, "solo_db"
        s2 = Get value: i, "solo_db"
        Draw line: log10(f1), max(dbLo, min(dbHi, s1)), log10(f2), max(dbLo, min(dbHi, s2))
    endfor
    Colour: "{0.33, 0.45, 0.62}"
    Line width: 1.5
    for i from 2 to nSp
        f1 = Get value: i - 1, "f"
        f2 = Get value: i, "f"
        o1 = Get value: i - 1, "orch_db"
        o2 = Get value: i, "orch_db"
        Draw line: log10(f1), max(dbLo, min(dbHi, o1)), log10(f2), max(dbLo, min(dbHi, o2))
    endfor
    Line width: 1
    nConf = 0
    for j to nL
        selectObject: tLy
        tg = Get value: lyRow [j], "target"
        mm = Get value: lyRow [j], "measured"
        ft = 440 * 2 ^ ((tg - 69) / 12)
        if ft > 30 and ft < 16000
            Colour: "{0.40, 0.40, 0.42}"
            Draw line: log10(ft), dbHi, log10(ft), dbHi - 6
        endif
        if mm > 0
            nConf = nConf + 1
            fm = 440 * 2 ^ ((mm - 69) / 12)
            if fm > 30 and fm < 16000
                Paint circle (mm): ink$, log10(fm), dbHi - 8, 0.8
            endif
        endif
    endfor
    Select inner viewport: 4.55, 7.7, 3.15, 5.45
    Axes: log10(30), log10(16000), dbLo, dbHi
    Colour: soft$
    One mark bottom: log10(100), "no", "yes", "no", "100"
    One mark bottom: log10(1000), "no", "yes", "no", "1k"
    One mark bottom: log10(10000), "no", "yes", "no", "10k"
    Text bottom: "yes", "Hz (log)"
    Text top: "no", "##Spectrum##  event (blue) vs solo phrase (grey); ticks = targets, dots = measured"

    Font size: 6
    Select inner viewport: 0.6, 7.7, 5.70, 5.95
    Axes: 0, 1, 0, 1
    Colour: soft$
    Text: 0, "left", 0.5, "half", "Measured: pitch confirmed in " + string$(nConf) + " of " + string$(nL) + " layers · overlap with the soloist " + fixed$(100 * ovm, 0) + "\%  · timbral distance to the phrase: samples " + fixed$(tdp, 2) + ", rendered event " + fixed$(tdm, 2) + " · peak " + fixed$(pkdb, 1) + " dBFS · body ends " + fixed$(bEnd - t0, 2) + " s, audible " + fixed$(aEnd - t0, 2) + " s after onset"
    Font size: 10
    Colour: "Black"
    Select outer viewport: 0, 8, 0, canvasH
    removeObject: tSolo, tEv, tLy, tSp
endproc

procedure drawDetailed
    # v1.0 analytical panels (Detailed Analysis mode), fed by v1.1 data
    # ---------------- data ----------------
    tSolo = Read Table from tab-separated file: outDir$ + "/viz_solo.tsv"
    nSolo = Get number of rows
    tPh = Read Table from tab-separated file: outDir$ + "/viz_phrases.tsv"
    nPh = Get number of rows
    tEv = Read Table from tab-separated file: outDir$ + "/viz_events.tsv"
    nEv = Get number of rows
    tLy = Read Table from tab-separated file: outDir$ + "/viz_layers.tsv"
    nLy = Get number of rows
    tH = Read Table from tab-separated file: outDir$ + "/viz_harmony.tsv"
    nH = Get number of rows
    tAct = Read Table from tab-separated file: outDir$ + "/viz_activation.tsv"
    nAct = Get number of rows
    tCorp = Read Table from tab-separated file: outDir$ + "/viz_corpus.tsv"
    nCorp = Get number of rows

    # shared pitch range (solo + realized layers + intended voices)
    minM = 200
    maxM = -200
    selectObject: tSolo
    for i to nSolo
        v = Get value: i, "voiced"
        if v = 1
            m = Get value: i, "midi"
            minM = min(minM, m)
            maxM = max(maxM, m)
        endif
    endfor
    selectObject: tLy
    for i to nLy
        m = Get value: i, "realized"
        minM = min(minM, m)
        maxM = max(maxM, m)
    endfor
    selectObject: tH
    for i to nH
        m = Get value: i, "midi"
        minM = min(minM, m)
        maxM = max(maxM, m)
    endfor
    if minM > maxM
        minM = 48
        maxM = 84
    endif
    minM = floor(minM) - 2
    maxM = ceiling(maxM) + 2
    rangeM = maxM - minM
    tMax = outDur
    @niceStep: tMax, 10
    tStep = niceStep.step
    soloPan = -0.5 * spatial_separation * stereo_width

    Erase all
    Line width: 1
    Solid line
    Colour: "Black"

    # ---------------- title strip ----------------
    Font size: 13
    Select inner viewport: 0, 8, 0, 0.42
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 0.62, "half", "##Concertato##  —  from melodic succession to harmonic simultaneity"
    Font size: 7
    Select inner viewport: 0, 8, 0, 0.42
    Axes: 0, 1, 0, 1
    @san: soundName$
    titleSolo$ = san.s$
    @san: presetName$ [preset]
    titlePreset$ = san.s$
    Text: 0.5, "centre", 0.12, "half", "Solo: " + titleSolo$ + "   |   preset: " + titlePreset$ + "   |   " + stEvents$ + " orchestral events, " + stLayers$ + " layers from " + stUsed$ + " corpus units   |   seed " + string$(random_seed)
    # legend: acoustic categories and concertante relations
    Font size: 6
    Select inner viewport: 0.6, 7.7, 0.44, 0.70
    Axes: 0, 12, 0, 2
    Text: 0, "left", 1.5, "half", "##Category##"
    Text: 0, "left", 0.5, "half", "##Relation##"
    cls$ [1] = "pitched"
    cls$ [2] = "inharmonic"
    cls$ [3] = "noise"
    cls$ [4] = "percussive"
    cls$ [5] = "polyphonic"
    cls$ [6] = "evolving"
    for k to 6
        @clsColour: cls$ [k]
        Paint rectangle: clsColour.col$, 0.9 + (k - 1) * 1.55, 1.1 + (k - 1) * 1.55, 1.25, 1.75
        Colour: "Black"
        Text: 1.15 + (k - 1) * 1.55, "left", 1.5, "half", cls$ [k]
    endfor
    Line width: 2
    Draw line: 10.2, 1.5, 10.6, 1.5
    Line width: 1
    Text: 10.7, "left", 1.5, "half", "solo pitch"
    rl$ [1] = "response"
    rl$ [2] = "interruption"
    rl$ [3] = "anticipation"
    rl$ [4] = "interference"
    rl$ [5] = "fusion"
    rl$ [6] = "resonance"
    rl$ [7] = "counterpoint"
    for k to 7
        @relColour: rl$ [k]
        Paint rectangle: relColour.col$, 0.9 + (k - 1) * 1.55, 1.1 + (k - 1) * 1.55, 0.25, 0.75
        Colour: "Black"
        Text: 1.15 + (k - 1) * 1.55, "left", 0.5, "half", rl$ [k]
    endfor

    # ================= A. Concertante score =================
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.98, 3.30
    Axes: 0, tMax, minM, maxM
    Paint rectangle: "{0.985, 0.985, 0.975}", 0, tMax, minM, maxM
    # phrase / relation band along the top
    bandLo = maxM - 0.045 * rangeM
    selectObject: tPh
    for i to nPh
        a = Get value: i, "out_on"
        b = Get value: i, "out_off"
        rel$ = Get value: i, "rel"
        @relColour: rel$
        Paint rectangle: relColour.col$, a, max(b, a + 0.02), bandLo, maxM
    endfor
    # octave grid
    Colour: "{0.85, 0.85, 0.85}"
    Dotted line
    m = ceiling(minM / 12) * 12
    while m <= maxM
        Draw line: 0, m, tMax, m
        m = m + 12
    endwhile
    Solid line
    # vertical event structures (chord span at the event onset)
    for ie to nEv
        selectObject: tEv
        t0 = Get value: ie, "t0"
        lo = 200
        hi = -200
        selectObject: tLy
        for i to nLy
            ev = Get value: i, "ev"
            if ev = ie
                m = Get value: i, "realized"
                lo = min(lo, m)
                hi = max(hi, m)
            endif
        endfor
        if hi >= lo
            Colour: "{0.35, 0.35, 0.35}"
            Draw line: t0, lo - 0.6, t0, hi + 0.6
        endif
    endfor
    # orchestral layers: horizontal ribbons at realized pitch; thickness =
    # the layer's own measured amplitude envelope (16 segments)
    hScale = 0.065 * rangeM
    selectObject: tLy
    for i to nLy
        on = Get value: i, "on"
        dur = Get value: i, "dur"
        m = Get value: i, "realized"
        c$ = Get value: i, "cls"
        @clsColour: c$
        for k to 16
            ek = Get value: i, "e" + string$(3 * k - 1)
            h = ek * hScale
            if h > 0.01 * hScale
                x0 = on + (k - 1) * dur / 16
                x1 = on + k * dur / 16
                Paint rectangle: clsColour.col$, x0, x1, m - h, m + h
            endif
        endfor
    endfor
    # intended voices that no layer realized: hollow circles at the onset
    Colour: "{0.30, 0.30, 0.30}"
    for i to nH
        selectObject: tH
        row$ = Get value: i, "row"
        if row$ = "voice"
            r = Get value: i, "realized"
            if r = 0
                ie = Get value: i, "ev"
                m = Get value: i, "midi"
                selectObject: tEv
                t0 = Get value: ie, "t0"
                Draw circle (mm): t0, m, 1.2
            endif
        endif
    endfor
    # solo pitch trajectory
    Colour: "Black"
    Line width: 2
    selectObject: tSolo
    pv = 0
    pt = 0
    pm = 0
    for i to nSolo
        v = Get value: i, "voiced"
        t = Get value: i, "t"
        m = Get value: i, "midi"
        if v = 1 and pv = 1 and t - pt < 0.06
            Draw line: pt, pm, t, m
        endif
        pv = v
        pt = t
        pm = m
    endfor
    Line width: 1
    # relation labels in the band
    Font size: 6
    Select inner viewport: 0.6, 7.7, 0.98, 3.30
    Axes: 0, tMax, minM, maxM
    Colour: "Black"
    selectObject: tPh
    for i to nPh
        a = Get value: i, "out_on"
        b = Get value: i, "out_off"
        rel$ = Get value: i, "rel"
        @relAbbrev: rel$
        if b - a > 0.03 * tMax
            Text: a + 0.004 * tMax, "left", bandLo - 0.012 * rangeM, "top", relAbbrev.a$
        endif
    endfor
    Font size: 7
    Select inner viewport: 0.6, 7.7, 0.98, 3.30
    Axes: 0, tMax, minM, maxM
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, tStep, "no", "yes", "no"
    @pitchMarks: minM, maxM
    Text top: "no", "##A  Layer map##  —  realized layer pitch, ribbon = measured layer amplitude (16 of 48 points); grey stroke = event onset; circle = unrealized voice"
    Text left: "yes", "pitch"

    # ================= E. Solo-orchestra relationships =================
    Font size: 7
    Select inner viewport: 0.6, 7.7, 3.62, 5.02
    Axes: 0, tMax, 0, 6
    Paint rectangle: "{0.985, 0.985, 0.985}", 0, tMax, 0, 6
    # dynamic-contrast range from the data
    selectObject: tEv
    dbLim = 6
    for ie to nEv
        d = Get value: ie, "orch_vs_solo_db"
        dbLim = max(dbLim, abs(d))
    endfor
    dbLim = 6 * ceiling(dbLim / 6)
    Colour: "{0.80, 0.80, 0.80}"
    for j to 5
        Draw line: 0, j, tMax, j
    endfor
    Dotted line
    Draw line: 0, 3.5, tMax, 3.5
    Draw line: 0, 0.5 + 0.45 * soloPan, tMax, 0.5 + 0.45 * soloPan
    Solid line
    for ie to nEv
        selectObject: tEv
        t0 = Get value: ie, "t0"
        t1 = Get value: ie, "core_end"
        rel$ = Get value: ie, "rel"
        hr = Get value: ie, "harm_rel"
        td = Get value: ie, "timbre_dist_meas"
        db = Get value: ie, "orch_vs_solo_db"
        ov = Get value: ie, "overlap"
        nl = Get value: ie, "n_layers"
        pc = Get value: ie, "pan_c"
        ps = Get value: ie, "pan_s"
        @relColour: rel$
        col$ = relColour.col$
        # track 6 (top): harmonic relation
        Paint rectangle: col$, t0, t1, 5.05, 5.05 + 0.85 * min(max(hr, 0), 1)
        # track 5: timbral distance (corpus-spread units, 0..2.5)
        Paint rectangle: col$, t0, t1, 4.05, 4.05 + 0.85 * min(max(td, 0), 2.5) / 2.5
        # track 4: orchestra minus solo level (dB), centred on 0 dB
        Paint rectangle: col$, t0, t1, 3.5, 3.5 + 0.45 * min(max(db / dbLim, -1), 1)
        # track 3: temporal overlap with the phrase
        Paint rectangle: col$, t0, t1, 2.05, 2.05 + 0.85 * min(max(ov, 0), 1)
        # track 2: orchestral density (layers / 16)
        Paint rectangle: col$, t0, t1, 1.05, 1.05 + 0.85 * min(nl / 16, 1)
        # track 1: spatial centre (line) and spread (bar)
        yc = 0.5 + 0.45 * pc
        Paint rectangle: col$, t0, t1, max(0.03, yc - 0.45 * ps), min(0.97, yc + 0.45 * ps)
        Colour: "Black"
        Draw line: t0, yc, t1, yc
    endfor
    Font size: 6
    Select inner viewport: 0.6, 7.7, 3.62, 5.02
    Axes: 0, tMax, 0, 6
    Colour: "Black"
    lab$ [6] = "harmony"
    lab$ [5] = "timbre (meas.)"
    lab$ [4] = "orch-solo dB"
    lab$ [3] = "overlap"
    lab$ [2] = "density"
    lab$ [1] = "space"
    for j to 6
        Text: -0.006 * tMax, "right", j - 0.5, "half", lab$ [j]
    endfor
    Text: tMax * 1.004, "left", 3.5 + 0.45, "half", "+" + string$(dbLim)
    Text: tMax * 1.004, "left", 3.5 - 0.45, "half", "-" + string$(dbLim)
    Text: tMax * 1.004, "left", 0.95, "half", "R"
    Text: tMax * 1.004, "left", 0.05, "half", "L"
    Font size: 7
    Select inner viewport: 0.6, 7.7, 3.62, 5.02
    Axes: 0, tMax, 0, 6
    Colour: "Black"
    Draw inner box
    Marks bottom every: 1, tStep, "yes", "yes", "no"
    Text bottom: "yes", "time (s) — shared by A and E"
    Text top: "no", "##E  Compositional dimensions##  —  bars span each event core (planned); overlap and timbre are MEASURED on the rendered audio"

    # ================= B. Harmonic transformation =================
    hLo = 200
    hHi = -200
    selectObject: tH
    for i to nH
        m = Get value: i, "midi"
        s = Get value: i, "src"
        hLo = min(hLo, min(m, s))
        hHi = max(hHi, max(m, s))
    endfor
    selectObject: tLy
    for i to nLy
        m = Get value: i, "realized"
        hLo = min(hLo, m)
        hHi = max(hHi, m)
    endfor
    hLo = floor(hLo) - 2
    hHi = ceiling(hHi) + 2
    hRange = hHi - hLo
    Font size: 7
    Select inner viewport: 0.6, 7.7, 5.52, 7.12
    Axes: 0.5, nEv + 0.5, hLo, hHi
    Paint rectangle: "{0.985, 0.985, 0.975}", 0.5, nEv + 0.5, hLo, hHi
    Colour: "{0.85, 0.85, 0.85}"
    for ie to nEv - 1
        Draw line: ie + 0.5, hLo, ie + 0.5, hHi
    endfor
    Dotted line
    m = ceiling(hLo / 12) * 12
    while m <= hHi
        Draw line: 0.5, m, nEv + 0.5, m
        m = m + 12
    endwhile
    Solid line
    maxW = 1e-9
    selectObject: tH
    for i to nH
        row$ = Get value: i, "row"
        if row$ = "phrase"
            w = Get value: i, "w"
            maxW = max(maxW, w)
        endif
    endfor
    slotW = min(1, 7.1 / nEv)
    # connections source pitch -> chord voice
    for i to nH
        selectObject: tH
        row$ = Get value: i, "row"
        if row$ = "voice"
            ie = Get value: i, "ev"
            m = Get value: i, "midi"
            s = Get value: i, "src"
            kind$ = Get value: i, "kind"
            @kindColour: kind$
            Colour: kindColour.col$
            Draw line: ie - 0.28, s, ie + 0.06, m
        endif
    endfor
    # phrase pitch collections (size = salience weight)
    for i to nH
        selectObject: tH
        row$ = Get value: i, "row"
        if row$ = "phrase"
            ie = Get value: i, "ev"
            m = Get value: i, "midi"
            w = Get value: i, "w"
            kind$ = Get value: i, "kind"
            col$ = if kind$ = "derived" then "{0.75, 0.60, 0.60}" else "{0.45, 0.45, 0.45}" fi
            Paint circle (mm): col$, ie - 0.28, m, 0.6 + 2.2 * sqrt(w / maxW) * min(1, slotW * 2)
        endif
    endfor
    # chord voices: filled = realized by at least one layer, hollow = intended only
    for i to nH
        selectObject: tH
        row$ = Get value: i, "row"
        if row$ = "voice"
            ie = Get value: i, "ev"
            m = Get value: i, "midi"
            r = Get value: i, "realized"
            kind$ = Get value: i, "kind"
            @kindColour: kind$
            if r = 1
                Paint circle (mm): kindColour.col$, ie + 0.08, m, 1.6 * min(1, slotW * 2.5) + 0.3
            else
                Colour: kindColour.col$
                Draw circle (mm): ie + 0.08, m, 1.6 * min(1, slotW * 2.5) + 0.3
            endif
        endif
    endfor
    # realized pitches of the layers (ticks): blue = transposed,
    # amber = peak-aligned, red = resonator; black dot = measured pitch
    selectObject: tLy
    Line width: 1.5
    for i to nLy
        ie = Get value: i, "ev"
        rm = Get value: i, "realized"
        mm = Get value: i, "measured"
        meth$ = Get value: i, "method"
        if meth$ = "shift"
            Colour: "{0.15, 0.30, 0.70}"
        elsif meth$ = "align"
            Colour: "{0.85, 0.50, 0.05}"
        else
            Colour: "{0.80, 0.15, 0.15}"
        endif
        Draw line: ie + 0.2, rm, ie + 0.36, rm
        if mm > 0
            Paint circle (mm): "Black", ie + 0.42, mm, 0.5
        endif
    endfor
    Line width: 1
    # event labels under each slot
    Font size: 6
    Select inner viewport: 0.6, 7.7, 5.52, 7.12
    Axes: 0.5, nEv + 0.5, hLo, hHi
    Colour: "Black"
    selectObject: tEv
    for ie to nEv
        rel$ = Get value: ie, "rel"
        hm$ = Get value: ie, "hmode"
        @relAbbrev: rel$
        if nEv <= 40
            Text: ie - 0.47, "left", hHi - 0.01 * hRange, "top", string$(ie) + " " + relAbbrev.a$ + " · " + left$(hm$, 5)
        endif
    endfor
    Font size: 7
    Select inner viewport: 0.6, 7.7, 5.52, 7.12
    Axes: 0.5, nEv + 0.5, hLo, hHi
    Colour: "Black"
    Draw inner box
    @pitchMarks: hLo, hHi
    Text left: "yes", "pitch"
    Font size: 6
    Select inner viewport: 0.6, 7.7, 5.52, 7.12
    Axes: 0, 1, 0, 1
    Text bottom: "yes", "filled = realized voice, hollow = intended only · ticks = realized layer pitch (blue transposed, amber peak-aligned, red resonator) · black dot = measured pitch of the rendered layer"
    Text top: "no", "##B  Harmonic transformation##  —  grey phrase pitches (size = salience) → chord voices: blue literal, green octave, orange spectral, purple interval, brown memory, teal anticip., pink microtonal"

    # ================= C. Corpus timbre space =================
    xLo = 1e9
    xHi = -1e9
    yLo = 1e9
    yHi = -1e9
    selectObject: tCorp
    for i to nCorp
        x = Get value: i, "x"
        y = Get value: i, "y"
        xLo = min(xLo, x)
        xHi = max(xHi, x)
        yLo = min(yLo, y)
        yHi = max(yHi, y)
    endfor
    selectObject: tPh
    for i to nPh
        x = Get value: i, "px"
        y = Get value: i, "py"
        xLo = min(xLo, x)
        xHi = max(xHi, x)
        yLo = min(yLo, y)
        yHi = max(yHi, y)
    endfor
    padX = max(0.1, 0.08 * (xHi - xLo))
    padY = max(0.1, 0.08 * (yHi - yLo))
    xLo = xLo - padX
    xHi = xHi + padX
    yLo = yLo - padY
    yHi = yHi + padY
    Font size: 7
    Select inner viewport: 0.6, 3.85, 7.62, 9.42
    Axes: xLo, xHi, yLo, yHi
    Paint rectangle: "{0.985, 0.985, 0.985}", xLo, xHi, yLo, yHi
    # unexplored corpus
    selectObject: tCorp
    for i to nCorp
        u = Get value: i, "uses"
        if u = 0
            x = Get value: i, "x"
            y = Get value: i, "y"
            Paint circle (mm): "{0.78, 0.78, 0.78}", x, y, 1.0
        endif
    endfor
    # orchestral trajectory through timbre space (energy-weighted centroids)
    Colour: "{0.25, 0.25, 0.25}"
    Line width: 1.2
    selectObject: tEv
    pcx = 0
    pcy = 0
    for ie to nEv
        cx = Get value: ie, "cx"
        cy = Get value: ie, "cy"
        if ie > 1
            Draw line: pcx, pcy, cx, cy
        endif
        pcx = cx
        pcy = cy
    endfor
    Line width: 1
    # activated units: colour = category, size = number of events, ring = recurring
    selectObject: tCorp
    for i to nCorp
        u = Get value: i, "uses"
        if u > 0
            x = Get value: i, "x"
            y = Get value: i, "y"
            c$ = Get value: i, "cls"
            @clsColour: c$
            dmm = 1.3 + 0.55 * min(u, 7)
            Paint circle (mm): clsColour.col$, x, y, dmm
            if u >= 2
                Colour: "Black"
                Draw circle (mm): x, y, dmm + 0.5
            endif
        endif
    endfor
    # solo phrases in the same space
    selectObject: tPh
    sq = 0.007
    for i to nPh
        x = Get value: i, "px"
        y = Get value: i, "py"
        Paint rectangle: "Black", x - sq * (xHi - xLo), x + sq * (xHi - xLo), y - sq * 1.6 * (yHi - yLo), y + sq * 1.6 * (yHi - yLo)
    endfor
    Font size: 6
    Select inner viewport: 0.6, 3.85, 7.62, 9.42
    Axes: xLo, xHi, yLo, yHi
    Colour: "{0.10, 0.10, 0.10}"
    selectObject: tEv
    for ie to nEv
        cx = Get value: ie, "cx"
        cy = Get value: ie, "cy"
        if nEv <= 30 or (ie mod 5 = 1)
            Text: cx, "left", cy, "bottom", string$(ie)
        endif
    endfor
    Font size: 7
    Select inner viewport: 0.6, 3.85, 7.62, 9.42
    Axes: xLo, xHi, yLo, yHi
    Colour: "Black"
    Draw inner box
    Text top: "no", "##C  Corpus timbre space##  (PCA of descriptors)"
    Font size: 6
    Select inner viewport: 0.6, 3.85, 7.62, 9.42
    Axes: xLo, xHi, yLo, yHi
    Text bottom: "no", "grey unexplored · colour activated (size = events) · ring recurring · line orchestral path · squares solo"
    Text left: "no", "timbre PC 2"

    # ================= D. Orchestral morphology =================
    nShow = min(nEv, 12)
    if nShow <= 3
        nCol = nShow
    else
        nCol = 4
    endif
    nRow = ceiling(nShow / nCol)
    dx0 = 4.45
    dx1 = 7.7
    dy0 = 7.62
    dy1 = 9.42
    cw = (dx1 - dx0) / nCol
    ch = (dy1 - dy0) / nRow
    for s to nShow
        if nEv <= 12
            ie = s
        else
            ie = round(1 + (s - 1) * (nEv - 1) / (nShow - 1))
        endif
        col = (s - 1) mod nCol
        row = floor((s - 1) / nCol)
        cx0 = dx0 + col * cw + 0.04
        cx1 = dx0 + (col + 1) * cw - 0.04
        cy0 = dy0 + row * ch + 0.13
        cy1 = dy0 + (row + 1) * ch - 0.02
        selectObject: tEv
        t0 = Get value: ie, "t0"
        rel$ = Get value: ie, "rel"
        mo$ = Get value: ie, "morph"
        cdur = 0.5
        selectObject: tLy
        for i to nLy
            ev = Get value: i, "ev"
            if ev = ie
                on = Get value: i, "on"
                dur = Get value: i, "dur"
                cdur = max(cdur, on - t0 + dur)
            endif
        endfor
        Font size: 6
        Select inner viewport: cx0, cx1, cy0, cy1
        Axes: 0, cdur, 0, 1.08
        Paint rectangle: "{0.975, 0.975, 0.975}", 0, cdur, 0, 1.08
        selectObject: tLy
        for i to nLy
            ev = Get value: i, "ev"
            if ev = ie
                on = Get value: i, "on"
                dur = Get value: i, "dur"
                role$ = Get value: i, "role"
                @roleColour: role$
                Colour: roleColour.col$
                px = on - t0
                py = 0
                for k to 16
                    ek = Get value: i, "e" + string$(3 * k - 1)
                    x = on - t0 + (k - 0.5) * dur / 16
                    Draw line: px, py, x, min(ek, 1.05)
                    px = x
                    py = min(ek, 1.05)
                endfor
                Draw line: px, py, on - t0 + dur, 0
            endif
        endfor
        Select inner viewport: cx0, cx1, cy0, cy1
        Axes: 0, cdur, 0, 1.08
        Colour: "Black"
        @relAbbrev: rel$
        Text: 0.02 * cdur, "left", 1.06, "top", string$(ie) + " " + relAbbrev.a$ + " " + left$(mo$, 6)
        Text: 0.98 * cdur, "right", 0.02, "bottom", fixed$(cdur, 1) + " s"
        Select inner viewport: cx0, cx1, cy0, cy1
        Axes: 0, cdur, 0, 1.08
        Draw inner box
    endfor
    Font size: 7
    Select inner viewport: dx0, dx1, dy0, dy1
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text top: "no", "##D  Orchestral morphology##  —  layer envelopes" + if nEv > 12 then " (12 of " + string$(nEv) + " events)" else "" fi
    Font size: 6
    Select inner viewport: dx0, dx1, dy0, dy1
    Axes: 0, 1, 0, 1
    rr$ [1] = "attack"
    rr$ [2] = "body"
    rr$ [3] = "sustain"
    rr$ [4] = "texture"
    rr$ [5] = "decay"
    for k to 5
        @roleColour: rr$ [k]
        Paint rectangle: roleColour.col$, (k - 1) * 0.2, (k - 1) * 0.2 + 0.03, -0.075, -0.045
        Colour: "Black"
        Text: (k - 1) * 0.2 + 0.04, "left", -0.06, "half", rr$ [k]
    endfor

    # ================= F. Corpus activation =================
    # rows: activated units ordered by first use
    selectObject: tCorp
    nUsed = 0
    for i to nCorp
        u = Get value: i, "uses"
        if u > 0
            nUsed = nUsed + 1
            usedRow [nUsed] = i
            usedFirst [nUsed] = Get value: i, "first"
        endif
    endfor
    # insertion sort by first use (explicit flag: Praat's "and" may not short-circuit)
    for a from 2 to nUsed
        keyR = usedRow [a]
        keyF = usedFirst [a]
        b = a - 1
        go = 1
        while go
            if b < 1
                go = 0
            elsif usedFirst [b] <= keyF
                go = 0
            else
                usedRow [b + 1] = usedRow [b]
                usedFirst [b + 1] = usedFirst [b]
                b = b - 1
            endif
        endwhile
        usedRow [b + 1] = keyR
        usedFirst [b + 1] = keyF
    endfor
    nRows = max(1, min(nUsed, 48))
    for i to nCorp
        rowOfUnit [i] = 0
    endfor
    for a to min(nUsed, nRows)
        rowOfUnit [usedRow [a]] = a
    endfor
    maxShare = 1e-9
    selectObject: tAct
    for i to nAct
        sh = Get value: i, "share"
        maxShare = max(maxShare, sh)
    endfor
    Font size: 6
    Select inner viewport: 0.6, 7.7, 9.84, 10.94
    Axes: 0.5, nEv + 0.5, nRows + 0.5, 0.5
    Paint rectangle: "{0.99, 0.99, 0.99}", 0.5, nEv + 0.5, nRows + 0.5, 0.5
    for i to nAct
        selectObject: tAct
        uid = Get value: i, "unit"
        ie = Get value: i, "ev"
        sh = Get value: i, "share"
        meth$ = Get value: i, "method"
        if uid >= 1 and uid <= nCorp
            rowI = rowOfUnit [uid]
            if rowI > 0
                selectObject: tCorp
                c$ = Get value: uid, "cls"
                @clsColour: c$
                f = min(1, 0.25 + 0.75 * sh / maxShare)
                rr = 1 - f * (1 - clsColour.r)
                gg = 1 - f * (1 - clsColour.g)
                bb = 1 - f * (1 - clsColour.b)
                Paint rectangle: "{" + fixed$(rr, 3) + ", " + fixed$(gg, 3) + ", " + fixed$(bb, 3) + "}", ie - 0.45, ie + 0.45, rowI - 0.45, rowI + 0.45
                if meth$ = "resonate"
                    Paint circle (mm): "Black", ie, rowI, 0.6
                elsif meth$ = "align"
                    Colour: "Black"
                    Draw line: ie - 0.2, rowI, ie + 0.2, rowI
                endif
            endif
        endif
    endfor
    if nUsed <= 16
        Colour: "Black"
        for a to nUsed
            selectObject: tCorp
            f$ = Get value: usedRow [a], "file"
            st = Get value: usedRow [a], "start"
            f$ = if st > 0 then left$(f$, 7) + " @" + fixed$(st, 0) + "s" else left$(f$, 11) fi
            @san: f$
            Text: 0.45, "right", a, "half", san.s$
        endfor
    endif
    Font size: 7
    Select inner viewport: 0.6, 7.7, 9.84, 10.94
    Axes: 0.5, nEv + 0.5, nRows + 0.5, 0.5
    Colour: "Black"
    Draw inner box
    @niceStep: nEv, 15
    evStep = max(1, niceStep.step)
    Marks bottom every: 1, evStep, "yes", "yes", "no"
    Text top: "no", "##F  Corpus activation##  —  " + string$(nUsed) + " activated units (rows, by first use" + if nUsed > nRows then "; first " + string$(nRows) + " shown" else "" fi + ") × events; tone = share of event energy; dot resonator, dash peak alignment"

    # ================= Summary =================
    Font size: 7
    Select inner viewport: 0.6, 7.7, 11.12, 11.72
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Text: 0.01, "left", 0.84, "half", "##Summary##"
    Font size: 6
    Select inner viewport: 0.6, 7.7, 11.12, 11.72
    Axes: 0, 1, 0, 1
    Text: 0.01, "left", 0.62, "half", "Corpus " + stUnits$ + " units / " + stFiles$ + " files  |  " + replace$(stClasses$, ":", " ", 0) + "  |  solo " + stNotes$ + " notes, " + stPhrases$ + " phrases (" + segStr$ + "), " + stTacet$ + " tacet"
    Text: 0.01, "left", 0.42, "half", "Harmony " + harmonyStr$ + " (fidelity " + fixed$(harmonic_fidelity, 2) + ", " + string$(chord_voices) + " voices, memory " + fixed$(harmonic_memory, 2) + ")  |  orchestration " + strategyStr$ + " (identity " + fixed$(corpus_identity, 2) + ", orch. memory " + fixed$(orchestral_memory, 2) + ", density " + fixed$(orchestral_density, 2) + ")"
    Text: 0.01, "left", 0.22, "half", "Relation " + relationStr$ + ", timeline " + timelineStr$ + " (+" + stInserted$ + " s)  |  morphology " + morphStr$ + "  |  transposed " + stShift$ + ", aligned " + stAlign$ + ", resonator " + stReson$ + "  |  global " + stGain$ + " dB, limiter " + stLim$ + " dB  |  " + stTime$ + " s"
    Select inner viewport: 0.6, 7.7, 11.12, 11.72
    Axes: 0, 1, 0, 1
    Draw rectangle: 0, 1, 0, 1
    Font size: 10
    Colour: "Black"
    Line width: 1
    Select outer viewport: 0, 8, 0, canvasH

    removeObject: tSolo, tPh, tEv, tLy, tH, tAct, tCorp
endproc
