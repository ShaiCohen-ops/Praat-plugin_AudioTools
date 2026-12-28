# ============================================================
# Praat AudioTools - LatentBarycentric.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.1 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Needs: latent_barycentric.py v2.1 (in the plugin's py folder, or next to
#        this script), Python 3 with numpy, scipy and soundfile. Praat 6.3+.
#
# Description:
#   Latent Barycentric Mutation
#
#   Learns a small map of ONE recording and composes a new sequence from a
#   path through that map. No external training material is used.
#
#     Sound -> events -> similarities -> VAE -> latent space
#           -> path -> neighbouring events and their weights -> new Sound
#
#   The VAE only learns the relations between the events. What sounds is
#   always the original material; the decoder is never used for synthesis.
#
#   Latent space    what counts as similar: spectrum, development in time,
#                   energy gesture, pitch and noise, or a mixture.
#   Navigation      how the path moves between the events. Step size 1 is the
#                   typical distance between neighbouring events.
#   Weight sharpness  0 = equal fusion, about 2 = one leading event with
#                   audible companions, 6 or more = single identities.
#   Rendering       how the weighted events become sound.
#   Duration mode   Fixed: the given duration, divided between the steps.
#                   Emergent: the steps and events decide the duration.
#                   Time-scaled: the emergent form with every onset and every
#                   event length multiplied by one factor, so that it lasts the
#                   given duration. The finished mix itself is not stretched.
#
#   One stereo Sound is created. Both channels are equal, except with
#   Spatial distribution. A stereo source is analysed and used as mono.
#
# What some controls do in detail:
#   Step size       drift, exploration, repulsion: distance per step (the last
#                   two move twice as far). Mutation: size of the leap. Orbit:
#                   angle per step. Attraction, return, settle and journey are
#                   paced by the length of their phase; there it only scales
#                   Wander. 0 = no movement in the first five.
#   Reach           multiplies the position of the events seen from the centre
#                   of the space: above 1 the path passes outside the material,
#                   below 1 nearer to the centre. It is not a distance per step.
#   Memory          above 0 avoids heard events. A return, an attraction and a
#                   settling let this fade, so that the goal itself is heard.
#   Minimum event   smallest distance between two cuts. A shorter sound that
#                   stands alone stays one event; below 0.03 s it is left out.
#   Event fit       Morphological crossfade and Spectral fusion need equal
#                   lengths and always stretch (phase vocoder). The Info window
#                   states what was done and by which factors.
#
# External plan (CSV), one row per step. Only "mode" is required:
#   mode (drift explore mutate attract repel return orbit settle journey),
#   relative_time, step_size, temperature, k_neighbors, return_anchor
#   (-1 = centre, n = position of step n), return_strength,
#   segment_duration_scale, segment_energy_scale,
#   and new: weight_sharpness, memory, target_event (from 1).
#   relative_time (first 0, then rising, at most 1) sets the onsets in Fixed duration; the
#   other duration modes ignore it. Plans of v1.5 load, but step_size is now
#   measured in neighbour distances.
#
# Changelog v2.1:
#   - Temporal interleaving no longer clicks when a short event repeats.
#   - A return brings back the sound of the anchor, not only its place.
#   - Exploration and repulsion cross wide gaps between tight families.
#   - Weight sharpness 0 can be chosen in the main form (-1 = preset).
#   - Pitch floor and ceiling can be set (Edit parameters, page 2).
#   - Selected and heard events, latent weight and energy share are separate;
#     length changes by the phase vocoder are reported.
#   - Step size 0 and Wander 0 are really zero in every mode.
#   - The unused intensity analysis was removed.
#
# Changelog v2.0:
#   This version replaces the behaviour of v1.5; results differ, also for the
#   presets that kept their names. The form changed, so old runScript: calls
#   need new arguments.
#   - Events begin at onsets instead of at intensity peaks.
#   - The whole event is learned; the pitch and harmonicity measured by
#     Praat take part in the Gestural and Harmonic spaces.
#   - The path stays in contact with the material and remembers what was heard.
#   - Weights have an audible range and may change over the piece.
#   - Number of steps and duration no longer force a hidden time compression.
#   - Seven rendering strategies, eleven new presets.
#   - Fixed: Sounds that do not start at 0 s; a silent or cancelling channel;
#     peaks above 1.0; paths with spaces; fixed temporary file names;
#     very short Sounds; overlapping text in the figure.
#   - "loudness (RMS proxy)" was removed: it was identical to RMS.
#
# Citation:
#   Cohen, S. (2026). Praat AudioTools: An Offline Analysis-Resynthesis
#   Toolkit for Experimental Composition.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# ============================================================

form Latent Barycentric Mutation v2.1
    optionmenu Preset: 1
        option Custom
        option Gentle drift
        option Full mutation arc
        option Return focus
        option Slow settle
        option Morphological drift
        option Identity dissolution
        option Identity reconstruction
        option Distant relatives
        option Latent counterpoint
        option Memory and return
        option Continuous mutation
        option Attractor fields
        option Emergent form
        option Spectral journey
        option Gestural journey
    optionmenu Navigation: 1
        option From preset
        option Cycle (drift, mutation, return, settle)
        option Local drift
        option Exploration
        option Mutation
        option Attraction
        option Repulsion
        option Return
        option Orbit
        option Settle
        option Morphological journey
        option External plan (CSV)
    optionmenu Latent_space: 1
        option From preset
        option Spectral
        option Morphological
        option Gestural
        option Harmonic
        option Hybrid
    optionmenu Rendering: 1
        option From preset
        option Waveform fusion
        option Dominant event
        option Temporal interleaving
        option Morphological crossfade
        option Staggered layers
        option Spatial distribution
        option Spectral fusion
    optionmenu Duration_mode: 1
        option From preset
        option Fixed duration
        option Emergent duration
        option Time-scaled composition
    real Duration_(0_=_original) 0
    integer Number_of_steps_(0_=_automatic) 0
    real Weight_sharpness_(-1_=_preset) -1
    integer Random_seed_(0_=_new) 42
    boolean Edit_parameters 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# ---- INPUT CHECK ----
if numberOfSelected ("Sound") <> 1 or numberOfSelected () <> 1
    exitScript: "Please select exactly one Sound object."
endif
sound = selected ("Sound")
soundName$ = selected$ ("Sound")
sourceStart = Get start time
dur = Get total duration
sr = Get sampling frequency
nChannels = Get number of channels
if dur < 0.15
    exitScript: "The Sound is too short: at least 0.15 s is needed."
endif
if duration < 0 or number_of_steps < 0 or random_seed < 0
    exitScript: "Duration, number of steps and seed cannot be negative."
endif
if number_of_steps > 1000
    exitScript: "At most 1000 steps are possible."
endif

navName$# = { "cycle", "drift", "explore", "mutate", "attract", "repel", "return", "orbit", "settle", "journey", "external" }
navLabel$# = { "Cycle", "Local drift", "Exploration", "Mutation", "Attraction", "Repulsion", "Return", "Orbit", "Settle", "Morphological journey", "External plan" }
spaceName$# = { "spectral", "morphological", "gestural", "harmonic", "hybrid" }
renderName$# = { "fusion", "dominant", "interleave", "crossfade", "stagger", "spatial", "spectral" }
renderLabel$# = { "Waveform fusion", "Dominant event", "Temporal interleaving", "Morphological crossfade", "Staggered layers", "Spatial distribution", "Spectral fusion" }
durName$# = { "fixed", "emergent", "scaled" }
durLabel$# = { "Fixed duration", "Emergent duration", "Time-scaled composition" }
segName$# = { "onsets", "regions", "grid" }
anchorName$# = { "opening", "centre", "event", "families", "periodic" }
neighbourName$# = { "nearest", "families" }
methodName$# = { "distance", "convex" }
fitName$# = { "cut", "stretch", "resample" }
levelName$# = { "none", "peak", "rms" }
presetName$# = { "Custom", "Gentle drift", "Full mutation arc", "Return focus", "Slow settle", "Morphological drift", "Identity dissolution", "Identity reconstruction", "Distant relatives", "Latent counterpoint", "Memory and return", "Continuous mutation", "Attractor fields", "Emergent form", "Spectral journey", "Gestural journey" }

@presetValues

# The menus of the main form have priority over the preset.
if navigation > 1
    nav = navigation - 1
endif
if latent_space > 1
    space = latent_space - 1
endif
if rendering > 1
    render = rendering - 1
endif
if duration_mode > 1
    durMode = duration_mode - 1
endif
if weight_sharpness >= 0
    sharp$ = string$ (weight_sharpness)
endif

if edit_parameters
    @editWindow
endif
@checkValues

if random_seed = 0
    seed = randomInteger (1, 999999)
else
    seed = random_seed
endif

# ---- FILES ----
@findPython
pluginPy$ = preferencesDirectory$ + "/plugin_AudioTools/py/"
engine$ = pluginPy$ + "latent_barycentric.py"
if not fileReadable (engine$)
    engine$ = defaultDirectory$ + "/latent_barycentric.py"
endif
if not fileReadable (engine$)
    exitScript: "Cannot find latent_barycentric.py. Expected in " + pluginPy$ + " or next to this script."
endif
planFile$ = ""
if navName$# [nav] = "external"
    planFile$ = plan_file$
    if planFile$ = ""
        planFile$ = pluginPy$ + "latent_nav_plan.csv"
        if not fileReadable (planFile$)
            planFile$ = defaultDirectory$ + "/latent_nav_plan.csv"
        endif
    endif
    if not fileReadable (planFile$)
        exitScript: "Cannot find the navigation plan: " + planFile$
    endif
endif

# Praat 7 asks for permission before a script may write files or start Python.
if praatVersion >= 7000
    trusted = askForTrust ()
    if not trusted
        exitScript: "This script needs permission to write temporary files and to start Python."
    endif
endif

# Every run has its own file names, so runs cannot read each other's files.
repeat
    tag$ = string$ (randomInteger (100000, 999999)) + string$ (randomInteger (100000, 999999))
    base$ = temporaryDirectory$ + "/temp_latbary_" + tag$ + "_"
until not fileReadable (base$ + "settings.txt")
tInput$ = base$ + "input.wav"
tFrames$ = base$ + "frames.csv"
tOutput$ = base$ + "output.wav"
tStats$ = base$ + "stats.txt"
tStatus$ = base$ + "status.txt"
tEvents$ = base$ + "events.csv"
tSteps$ = base$ + "steps.csv"
tWeights$ = base$ + "weights.csv"
tSettings$ = base$ + "settings.txt"

# ---- INFO ----
writeInfoLine: "=== Latent Barycentric Mutation v2.1 ==="
appendInfoLine: "Input:        ", soundName$, "  (", fixed$ (dur, 2), " s, ", sr, " Hz, ", nChannels, " ch)"
appendInfoLine: "Preset:       ", presetName$# [preset]
appendInfoLine: "Latent space: ", spaceName$# [space], ", ", latent_size, " dimensions"
appendInfoLine: "Navigation:   ", navLabel$# [nav]
appendInfoLine: "Rendering:    ", renderLabel$# [render]
appendInfoLine: "Duration:     ", durLabel$# [durMode]
appendInfoLine: "Seed:         ", seed
appendInfoLine: ""

# ============================================================
# 1. Analysis in Praat
# ============================================================
appendInfoLine: "[1/3] Analysing pitch and harmonicity..."
@prepareMono
@exportFrames
@writeSettings

# ============================================================
# 2. Python: events, latent space, path, sound
# ============================================================
appendInfoLine: "[2/3] Learning the space and composing..."
runSystem_nocheck: pythonCmd$, " """, engine$, """ --args-file """, tSettings$, """"

status$ = ""
if fileReadable (tStatus$)
    status$ = readFile$ (tStatus$)
endif
if left$ (status$, 2) <> "OK" or not fileReadable (tOutput$)
    @cleanUp
    selectObject: sound
    if status$ = ""
        exitScript: "Python did not run. Command used: ", pythonCmd$, newline$, "Install Python 3, then: pip install numpy scipy soundfile"
    endif
    exitScript: "The Python engine stopped.", newline$, status$
endif

# ============================================================
# 3. Result
# ============================================================
appendInfoLine: "[3/3] Importing the result..."
result = Read from file: tOutput$
Rename: soundName$ + "_bary"
stats$ = readFile$ (tStats$)
@reportStats
if draw_visualization
    @drawFigure
endif
@cleanUp

appendInfoLine: ""
appendInfoLine: "Created: ", soundName$, "_bary"
selectObject: result
if play_result
    Play
endif

# ============================================================
# Procedures
# ============================================================

procedure presetValues
    # Values of Custom; every preset states only what it changes.
    nav = 1
    space = 2
    render = 1
    durMode = 1
    sharp$ = "2 2 2"
    latent_size = 8
    neighbours_K = 4
    step_size = 1
    wander = 0.3
    reach = 1
    memory = 0.5
    memory_span = 12
    strength = 0.65
    anchor = 1
    anchor_event = 1
    anchor_period = 15
    neighbour_choice = 1
    weight_method = 1
    hybrid$ = "1 1 1 1"
    duration_scale = 1
    duration_jitter = 0
    energy_scale = 1
    energy_jitter = 0
    event_fit = 1
    segmentation = 1
    minimum_event = 0.2
    maximum_event = 3
    stereo_spread = 0.8
    pitch_floor = 75
    pitch_ceiling = 600
    normalize = 3
    plan_file$ = ""
    if preset = 2
        # small steps between close relatives
        nav = 2
        latent_size = 6
        step_size = 0.6
        wander = 0.15
        energy_jitter = 0.05
    elsif preset = 3
        # drift, leaps, return and rest, with blurred identities in the middle
        latent_size = 10
        neighbours_K = 6
        step_size = 1.5
        wander = 0.5
        sharp$ = "4 1 4"
        duration_jitter = 0.15
        energy_jitter = 0.2
    elsif preset = 4
        # short departures, strong pull back to the first event
        nav = 7
        neighbours_K = 3
        strength = 0.85
        anchor_period = 10
        sharp$ = "3 3 3"
        memory = 0.2
    elsif preset = 5
        # one long convergence on the most typical region
        nav = 9
        latent_size = 6
        anchor = 2
        strength = 0.4
        sharp$ = "1 2 4"
    elsif preset = 6
        nav = 2
        render = 4
        step_size = 0.5
        wander = 0.1
        memory = 0.6
    elsif preset = 7
        # from single identities to an equal fusion
        nav = 2
        neighbours_K = 6
        sharp$ = "8 2 0"
    elsif preset = 8
        # from an equal fusion to single identities
        nav = 5
        neighbours_K = 6
        sharp$ = "0 2 8"
        strength = 0.2
    elsif preset = 9
        # every step joins one member of each family
        nav = 4
        space = 5
        neighbour_choice = 2
        sharp$ = "1 1 1"
        render = 5
    elsif preset = 10
        nav = 2
        render = 3
        neighbours_K = 3
        sharp$ = "1 1 1"
    elsif preset = 11
        # negative memory: the returns prefer heard material, the departures new
        nav = 7
        anchor = 5
        anchor_period = 8
        memory = -0.6
        sharp$ = "4 4 4"
    elsif preset = 12
        # constant leaps, always away from what was just heard
        nav = 4
        memory = 1
        memory_span = 20
        wander = 0.5
        sharp$ = "3 3 3"
    elsif preset = 13
        # the families attract one after the other
        nav = 5
        anchor = 4
        anchor_period = 8
        strength = 0.5
        sharp$ = "1 2 3"
    elsif preset = 14
        nav = 3
        render = 2
        durMode = 2
        duration_jitter = 0.2
        sharp$ = "3 3 3"
    elsif preset = 15
        nav = 10
        space = 1
        render = 7
    elsif preset = 16
        nav = 10
        space = 3
        render = 2
        sharp$ = "3 3 3"
    endif
endproc

# Two pages; Standards restores the values that the form and preset gave.
procedure editWindow
    keepRender = render
    keepNav = nav
    keepSpace = space
    keepDur = durMode
    keepSharp$ = sharp$
    page = 1
    repeat
        if page = 1
            beginPause: "Edit parameters 1 of 2: space, path and weights"
                comment: "Hybrid weights: spectral, morphological, gestural, harmonic."
                comment: "Step size 1 = distance between neighbours. Memory: -1 seeks, +1 avoids heard events."
                comment: "Sharpness: start, middle, end. 0 = fusion, 8 = single identity."
                integer: "Latent_size", string$ (latent_size)
                sentence: "Hybrid_weights", hybrid$
                real: "Step_size", string$ (step_size)
                real: "Wander", string$ (wander)
                real: "Reach", string$ (reach)
                real: "Memory", string$ (memory)
                real: "Memory_span", string$ (memory_span)
                real: "Strength", string$ (strength)
                optionmenu: "Anchor", anchor
                    option: "Opening event"
                    option: "Centre of the material"
                    option: "Chosen event"
                    option: "Families in turn"
                    option: "Earlier point of the path"
                integer: "Anchor_event", string$ (anchor_event)
                integer: "Anchor_period", string$ (anchor_period)
                integer: "Neighbours_K", string$ (neighbours_K)
                optionmenu: "Neighbour_choice", neighbour_choice
                    option: "Nearest events"
                    option: "One from each family"
                optionmenu: "Weight_method", weight_method
                    option: "Distance with sharpness"
                    option: "Convex interpolation"
                sentence: "Sharpness", sharp$
            clicked = endPause: "Cancel", "Standards", "Next", 3, 1
            if clicked = 3
                hybrid$ = hybrid_weights$
                sharp$ = sharpness$
                page = 2
            endif
        else
            beginPause: "Edit parameters 2 of 2: events, time and level"
                comment: "Events in seconds, pitch in Hz. Empty plan file = latent_nav_plan.csv."
                optionmenu: "Segmentation", segmentation
                    option: "Onsets"
                    option: "Sounding regions"
                    option: "Equal parts (minimum event)"
                real: "Minimum_event", string$ (minimum_event)
                real: "Maximum_event", string$ (maximum_event)
                optionmenu: "Event_fit", event_fit
                    option: "Cut to the step"
                    option: "Stretch to the step (pitch kept)"
                    option: "Resample to the step (pitch moves)"
                real: "Duration_scale", string$ (duration_scale)
                real: "Duration_jitter", string$ (duration_jitter)
                real: "Energy_scale", string$ (energy_scale)
                real: "Energy_jitter", string$ (energy_jitter)
                real: "Stereo_spread", string$ (stereo_spread)
                optionmenu: "Normalize", normalize
                    option: "None"
                    option: "Peak"
                    option: "RMS of the source"
                real: "Pitch_floor", string$ (pitch_floor)
                real: "Pitch_ceiling", string$ (pitch_ceiling)
                sentence: "Plan_file", plan_file$
            clicked = endPause: "Cancel", "Standards", "Back", "Run", 4, 1
            if clicked = 3
                page = 1
            elsif clicked = 4
                page = 3
            endif
        endif
        if clicked = 0
            # no window (batch use): continue with the preset values
            page = 3
        elsif clicked = 1
            exitScript ()
        elsif clicked = 2
            @presetValues
            render = keepRender
            nav = keepNav
            space = keepSpace
            durMode = keepDur
            sharp$ = keepSharp$
        endif
    until page = 3
endproc

procedure checkValues
    if latent_size < 2 or latent_size > 32
        exitScript: "Latent size must be between 2 and 32."
    elsif neighbours_K < 1 or neighbours_K > 8
        exitScript: "Neighbours K must be between 1 and 8."
    elsif step_size < 0 or wander < 0 or reach < 0
        exitScript: "Step size, wander and reach cannot be negative."
    elsif memory < -1 or memory > 1
        exitScript: "Memory must be between -1 and 1."
    elsif memory_span < 1
        exitScript: "Memory span must be at least 1 step."
    elsif strength < 0 or strength > 1
        exitScript: "Strength must be between 0 and 1."
    elsif anchor_event < 1 or anchor_period < 2
        exitScript: "Anchor event starts at 1, and the anchor period at 2 steps."
    elsif minimum_event < 0.05 or maximum_event < 2 * minimum_event
        exitScript: "Minimum event: 0.05 s or more. Maximum event: at least twice the minimum."
    elsif duration_scale < 0.25 or duration_scale > 4 or energy_scale < 0.1 or energy_scale > 3
        exitScript: "Duration scale must be 0.25 to 4, energy scale 0.1 to 3."
    elsif duration_jitter < 0 or duration_jitter > 0.9 or energy_jitter < 0 or energy_jitter > 0.9
        exitScript: "The jitters must be between 0 and 0.9."
    elsif stereo_spread < 0 or stereo_spread > 1
        exitScript: "Stereo spread must be between 0 and 1."
    elsif pitch_floor < 20 or pitch_ceiling <= pitch_floor or pitch_ceiling > sr / 2
        exitScript: "Pitch floor: 20 Hz or more. Pitch ceiling: above the floor, at most half the sampling frequency."
    elsif dur < 6 / pitch_floor
        exitScript: "For this pitch floor the Sound must last at least " + fixed$ (6 / pitch_floor, 2) + " s."
    endif
endproc

procedure findPython
    pythonCmd$ = "python3"
    if macintosh
        if fileReadable ("/opt/homebrew/bin/python3")
            pythonCmd$ = "/opt/homebrew/bin/python3"
        elsif fileReadable ("/Library/Frameworks/Python.framework/Versions/3.14/bin/python3")
            pythonCmd$ = "/Library/Frameworks/Python.framework/Versions/3.14/bin/python3"
        elsif fileReadable ("/usr/local/bin/python3")
            pythonCmd$ = "/usr/local/bin/python3"
        endif
    elsif windows
        pythonCmd$ = "python"
    endif
endproc

# Channel mean; the strongest channel if the mean would cancel or half vanish.
procedure prepareMono
    selectObject: sound
    if nChannels > 1
        .strong = 1
        .strongRms = 0
        for .c to nChannels
            selectObject: sound
            .one = Extract one channel: .c
            .rms = Get root-mean-square: 0, 0
            if .rms <> undefined and .rms > .strongRms
                .strong = .c
                .strongRms = .rms
            endif
            removeObject: .one
        endfor
        selectObject: sound
        mono = Convert to mono
        .rms = Get root-mean-square: 0, 0
        monoText$ = "channel mean"
        if .rms < 0.1 * .strongRms
            removeObject: mono
            selectObject: sound
            mono = Extract one channel: .strong
            monoText$ = "channel " + string$ (.strong) + " (the mean cancels)"
        endif
    else
        mono = Copy: "mono"
        monoText$ = "mono"
    endif
    selectObject: mono
    if sourceStart <> 0
        Shift times to: "start time", 0
    endif
    .peak = Get absolute extremum: 0, 0, "None"
    if .peak = undefined or .peak = 0
        removeObject: mono
        selectObject: sound
        exitScript: "The selected Sound is silent."
    endif
    # The file is written at full scale and scaled back in Python.
    inputGain = .peak / 0.9
    .scaled = Copy: "scaled"
    Formula: "self * " + string$ (1 / inputGain)
    Save as 24-bit WAV file: tInput$
    Remove
endproc

procedure exportFrames
    selectObject: mono
    .pitch = To Pitch: 0.01, pitch_floor, pitch_ceiling
    selectObject: mono
    .harm = To Harmonicity (cc): 0.01, pitch_floor, 0.1, 1.0
    .n = floor (dur / 0.01)
    .table = Create Table with column names: "frames", .n, "time f0 hnr"
    for .i to .n
        .t = (.i - 0.5) * 0.01
        selectObject: .pitch
        .f = Get value at time: .t, "Hertz", "linear"
        if .f = undefined
            .f = 0
        endif
        selectObject: .harm
        .h = Get value at time: .t, "nearest"
        selectObject: .table
        Set numeric value: .i, "time", .t
        Set numeric value: .i, "f0", .f
        Set numeric value: .i, "hnr", .h
    endfor
    # Some Praat versions refuse this save now and then; a second try succeeds.
    .try = 0
    repeat
        .try = .try + 1
        nocheck Save as comma-separated file: tFrames$
    until fileReadable (tFrames$) or .try = 10
    removeObject: .table, .pitch, .harm, mono
    if not fileReadable (tFrames$)
        @cleanUp
        selectObject: sound
        exitScript: "Cannot write to the temporary folder: " + temporaryDirectory$
    endif
endproc

procedure writeSettings
    .s$ = "input_wav=" + tInput$ + newline$ + "frames_csv=" + tFrames$ + newline$
    .s$ = .s$ + "output_wav=" + tOutput$ + newline$ + "stats_txt=" + tStats$ + newline$
    .s$ = .s$ + "status_txt=" + tStatus$ + newline$ + "events_out=" + tEvents$ + newline$
    .s$ = .s$ + "steps_out=" + tSteps$ + newline$ + "weights_out=" + tWeights$ + newline$
    .s$ = .s$ + "plan_csv=" + planFile$ + newline$
    .s$ = .s$ + "input_gain=" + string$ (inputGain) + newline$ + "seed=" + string$ (seed) + newline$
    .s$ = .s$ + "segmentation=" + segName$# [segmentation] + newline$
    .s$ = .s$ + "min_event=" + string$ (minimum_event) + newline$ + "max_event=" + string$ (maximum_event) + newline$
    .s$ = .s$ + "latent_space=" + spaceName$# [space] + newline$ + "hybrid_weights=" + hybrid$ + newline$
    .s$ = .s$ + "latent_size=" + string$ (latent_size) + newline$
    .s$ = .s$ + "navigation=" + navName$# [nav] + newline$ + "steps=" + string$ (number_of_steps) + newline$
    .s$ = .s$ + "step_size=" + string$ (step_size) + newline$ + "wander=" + string$ (wander) + newline$
    .s$ = .s$ + "reach=" + string$ (reach) + newline$ + "memory=" + string$ (memory) + newline$
    .s$ = .s$ + "memory_span=" + string$ (memory_span) + newline$ + "strength=" + string$ (strength) + newline$
    .s$ = .s$ + "anchor=" + anchorName$# [anchor] + newline$ + "anchor_event=" + string$ (anchor_event) + newline$
    .s$ = .s$ + "anchor_period=" + string$ (anchor_period) + newline$ + "k=" + string$ (neighbours_K) + newline$
    .s$ = .s$ + "neighbours=" + neighbourName$# [neighbour_choice] + newline$
    .s$ = .s$ + "weight_method=" + methodName$# [weight_method] + newline$ + "sharpness=" + sharp$ + newline$
    .s$ = .s$ + "duration_mode=" + durName$# [durMode] + newline$ + "duration=" + string$ (duration) + newline$
    .s$ = .s$ + "dur_scale=" + string$ (duration_scale) + newline$ + "dur_jitter=" + string$ (duration_jitter) + newline$
    .s$ = .s$ + "eng_scale=" + string$ (energy_scale) + newline$ + "eng_jitter=" + string$ (energy_jitter) + newline$
    .s$ = .s$ + "rendering=" + renderName$# [render] + newline$ + "event_fit=" + fitName$# [event_fit] + newline$
    .s$ = .s$ + "stereo_spread=" + string$ (stereo_spread) + newline$
    .s$ = .s$ + "normalize=" + levelName$# [normalize] + newline$
    writeFile: tSettings$, .s$
endproc

procedure deleteOne: .f$
    if fileReadable (.f$)
        deleteFile: .f$
    endif
endproc

procedure cleanUp
    @deleteOne: tInput$
    @deleteOne: tFrames$
    @deleteOne: tOutput$
    @deleteOne: tStats$
    @deleteOne: tStatus$
    @deleteOne: tEvents$
    @deleteOne: tSteps$
    @deleteOne: tWeights$
    @deleteOne: tSettings$
endproc

procedure stat: .key$
    .r$ = "?"
    .s$ = newline$ + stats$
    .p = index (.s$, newline$ + .key$ + "=")
    if .p > 0
        .a = .p + length (.key$) + 2
        .s$ = mid$ (.s$, .a, length (.s$) - .a + 1)
        .p = index (.s$, newline$)
        if .p > 0
            .s$ = left$ (.s$, .p - 1)
        endif
        .r$ = replace$ (.s$, unicode$ (13), "", 0)
    endif
endproc

procedure reportStats
    @stat: "n_events"
    nEvents$ = stat.r$
    @stat: "n_families"
    nFamilies$ = stat.r$
    @stat: "dropped"
    dropped$ = stat.r$
    @stat: "n_steps"
    nSteps$ = stat.r$
    @stat: "mean_event_dur"
    meanEvent$ = stat.r$
    @stat: "output_duration"
    outDur$ = stat.r$
    @stat: "natural_duration"
    natDur$ = stat.r$
    @stat: "slot_ratio"
    slotRatio$ = stat.r$
    @stat: "timing"
    timing$ = stat.r$
    @stat: "events_used"
    used$ = stat.r$
    @stat: "events_selected"
    selected$ = stat.r$
    @stat: "event_fit"
    fit$ = stat.r$
    @stat: "mean_lead_share"
    share$ = stat.r$
    @stat: "widest_gap"
    gap$ = stat.r$
    @stat: "longest_repeat"
    longest$ = stat.r$
    @stat: "mean_lead_weight"
    lead$ = stat.r$
    @stat: "neighbours_kept"
    kept$ = stat.r$
    @stat: "neighbours_chance"
    chance$ = stat.r$
    @stat: "rms_input"
    rmsIn$ = stat.r$
    @stat: "rms_output"
    rmsOut$ = stat.r$
    @stat: "convex_miss"
    miss$ = stat.r$
    @stat: "note"
    note$ = stat.r$
    phases$ = ""
    for .i from 2 to 10
        @stat: "mode_" + navName$# [.i]
        if stat.r$ <> "0" and stat.r$ <> "?"
            phases$ = phases$ + navName$# [.i] + " " + stat.r$ + "  "
        endif
    endfor
    appendInfoLine: ""
    appendInfoLine: "Source used:  ", monoText$
    appendInfoLine: "Events:       ", nEvents$, " in ", nFamilies$, " families, mean ", meanEvent$, " s (", dropped$, " silent or tiny ones left out)"
    appendInfoLine: "Latent space: keeps ", kept$, "% of each event's nearest relatives (chance ", chance$, "%)"
    appendInfoLine: "Steps:        ", nSteps$, "  (", phases$, ")"
    appendInfoLine: "Widest gap:   ", gap$, " neighbour distances between groups of events"
    appendInfoLine: "Material:     ", used$, " of ", nEvents$, " events heard (", selected$, " selected); one event leads at most ", longest$, " steps in a row"
    appendInfoLine: "Weights:      leading event ", lead$, " on average, with ", share$, " of the energy; sharpness ", sharp$
    if weight_method = 2
        appendInfoLine: "              convex interpolation (sharpness not used), mean distance left ", miss$
    endif
    appendInfoLine: "Duration:     ", fixed$ (dur, 3), " s -> ", outDur$, " s; events at their own length ", natDur$, " s"
    appendInfoLine: "Timing:       ", timing$, "; step / event length ", slotRatio$
    appendInfoLine: "Event fit:    ", fit$
    appendInfoLine: "RMS:          ", rmsIn$, " -> ", rmsOut$
    if note$ <> "?" and note$ <> ""
        appendInfoLine: "Note:         ", note$
    endif
endproc

# ---- FIGURE: source -> space -> path -> result ----

# Font first, then viewport, then axes: this order keeps Praat's frame in place.
procedure panel: .x1, .x2, .y1, .y2, .font
    Font size: .font
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: 0, 1, 0, 1
endproc

procedure caption: .x1, .x2, .y, .t$
    @panel: .x1, .x2, .y - 0.2, .y, 7
    Colour: "Black"
    Text: 0, "left", 0.45, "half", .t$
endproc

procedure plain: .t$
    .r$ = replace$ (.t$, "\", "/", 0)
    .r$ = replace$ (.r$, "_", "\_ ", 0)
    .r$ = replace$ (.r$, "#", "\# ", 0)
    .r$ = replace$ (.r$, "%", "\%  ", 0)
    .r$ = replace$ (.r$, "^", "\^ ", 0)
endproc

# Family colour, mixed with white: .a = 1 full colour, 0 white
procedure familyColour: .f, .a
    .f = (.f - 1) mod 6 + 1
    .r = famR# [.f] * .a + 1 - .a
    .g = famG# [.f] * .a + 1 - .a
    .b = famB# [.f] * .a + 1 - .a
    .c$ = "{" + fixed$ (.r, 3) + "," + fixed$ (.g, 3) + "," + fixed$ (.b, 3) + "}"
endproc

procedure timeStep: .d
    .raw = .d / 8
    .p = 10 ^ floor (log10 (.raw))
    .m = .raw / .p
    if .m <= 1
        .s = .p
    elsif .m <= 2
        .s = 2 * .p
    elsif .m <= 5
        .s = 5 * .p
    else
        .s = 10 * .p
    endif
endproc

procedure drawFigure
    famR# = { 0.12, 0.85, 0.17, 0.55, 0.80, 0.35 }
    famG# = { 0.47, 0.37, 0.63, 0.34, 0.62, 0.70 }
    famB# = { 0.71, 0.05, 0.33, 0.70, 0.00, 0.85 }
    .ev = Read Table from comma-separated file: tEvents$
    .ne = Get number of rows
    .st = Read Table from comma-separated file: tSteps$
    .ns = Get number of rows
    .we = Read Table from comma-separated file: tWeights$
    .nw = Get number of rows
    selectObject: .ev
    evA# = zero# (.ne)
    evB# = zero# (.ne)
    evF# = zero# (.ne)
    evX# = zero# (.ne)
    evY# = zero# (.ne)
    evU# = zero# (.ne)
    for .i to .ne
        evA# [.i] = Get value: .i, "start"
        evB# [.i] = Get value: .i, "end"
        evF# [.i] = Get value: .i, "family"
        evX# [.i] = Get value: .i, "x"
        evY# [.i] = Get value: .i, "y"
        evU# [.i] = Get value: .i, "used"
    endfor
    selectObject: .st
    stA# = zero# (.ns)
    stD# = zero# (.ns)
    stX# = zero# (.ns)
    stY# = zero# (.ns)
    stL# = zero# (.ns)
    stW# = zero# (.ns)
    stE# = zero# (.ns)
    for .i to .ns
        stA# [.i] = Get value: .i, "start"
        stD# [.i] = Get value: .i, "slot"
        stX# [.i] = Get value: .i, "x"
        stY# [.i] = Get value: .i, "y"
        stL# [.i] = Get value: .i, "lead"
        stW# [.i] = Get value: .i, "weight"
        stE# [.i] = Get value: .i, "share"
    endfor
    selectObject: result
    .od = Get total duration
    .l = 0.6
    .r = 7.7

    Erase all
    Solid line
    Line width: 1
    @panel: 0, 8, 0.05, 0.40, 13
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Latent Barycentric Mutation##"
    @plain: soundName$ + "  |  " + presetName$# [preset] + "  |  " + navLabel$# [nav] + "  |  " + spaceName$# [space] + " space  |  " + renderLabel$# [render]
    @panel: 0, 8, 0.40, 0.62, 8
    Colour: "{0.40, 0.40, 0.50}"
    Text: 0.5, "centre", 0.5, "half", plain.r$

    # 1. source and its events
    @caption: .l, .r, 0.90, "##Source##   " + nEvents$ + " events, coloured by family"
    @panel: .l, .r, 0.90, 1.70, 7
    Axes: 0, dur, -1, 1
    for .i to .ne
        @familyColour: evF# [.i], 0.35
        Paint rectangle: familyColour.c$, evA# [.i], evB# [.i], -1, 1
    endfor
    @wave: sound, .l, .r, 0.90, 1.70, "{0.25, 0.25, 0.25}"
    @panel: .l, .r, 0.90, 1.70, 7
    Axes: 0, dur, -1, 1
    Colour: "White"
    for .i to .ne
        Draw line: evA# [.i], -1, evA# [.i], 1
    endfor
    @frame: .l, .r, 0.90, 1.70, dur

    # 2. the path through the recording: which event sounds when
    @caption: .l, .r, 2.30, "##Path##   source event heard (vertical) at each moment of the result (horizontal); darker = more weight"
    @panel: .l, .r, 2.30, 4.05, 7
    Axes: 0, .od, 0, dur
    Paint rectangle: "{0.97, 0.97, 0.98}", 0, .od, 0, dur
    selectObject: .we
    .minH = dur * 0.008
    for .i to .nw
        selectObject: .we
        .a = Get value: .i, "step"
        .e = Get value: .i, "event"
        .w = Get value: .i, "weight"
        .q = Get value: .i, "share"
        # only events that are really heard: at least 1 % of the step's energy
        if .q >= 0.01
            @familyColour: evF# [.e], min (1, 0.12 + 0.95 * .w)
            Paint rectangle: familyColour.c$, stA# [.a], min (.od, stA# [.a] + stD# [.a]), evA# [.e], max (evB# [.e], evA# [.e] + .minH)
        endif
    endfor
    @timeStep: dur * 1.5
    Colour: "Black"
    Marks left every: 1, timeStep.s, "yes", "yes", "no"
    Text left: "yes", "Source (s)"
    @panel: .l, .r, 2.30, 4.05, 7
    Draw inner box

    # 3. result
    @caption: .l, .r, 4.35, "##Result##   coloured by the family of the leading event"
    @panel: .l, .r, 4.35, 5.15, 7
    Axes: 0, .od, -1, 1
    for .i to .ns
        @familyColour: evF# [stL# [.i]], 0.35
        Paint rectangle: familyColour.c$, stA# [.i], min (.od, stA# [.i] + stD# [.i]), -1, 1
    endfor
    @wave: result, .l, .r, 4.35, 5.15, "{0.25, 0.25, 0.25}"
    @frame: .l, .r, 4.35, 5.15, .od

    # 4. latent map, equal scale in both directions
    .x2 = 4.35
    .y1 = 5.85
    .y2 = 8.25
    @caption: .l, .x2, .y1, "##Latent map##   dots = events (size = total weight), line = path from S to E"
    .xa = evX# [1]
    .xb = .xa
    .ya = evY# [1]
    .yb = .ya
    for .i to .ne
        .xa = min (.xa, evX# [.i])
        .xb = max (.xb, evX# [.i])
        .ya = min (.ya, evY# [.i])
        .yb = max (.yb, evY# [.i])
    endfor
    for .i to .ns
        .xa = min (.xa, stX# [.i])
        .xb = max (.xb, stX# [.i])
        .ya = min (.ya, stY# [.i])
        .yb = max (.yb, stY# [.i])
    endfor
    .u = max ((.xb - .xa) / (.x2 - .l), (.yb - .ya) / (.y2 - .y1), 0.2) * 1.15
    .xm = (.xa + .xb) / 2
    .ym = (.ya + .yb) / 2
    .hx = .u * (.x2 - .l) / 2
    .hy = .u * (.y2 - .y1) / 2
    @panel: .l, .x2, .y1, .y2, 7
    Axes: .xm - .hx, .xm + .hx, .ym - .hy, .ym + .hy
    Paint rectangle: "{0.97, 0.97, 0.98}", .xm - .hx, .xm + .hx, .ym - .hy, .ym + .hy
    .top = 0.001
    for .i to .ne
        .top = max (.top, evU# [.i])
    endfor
    for .i to .ne
        @familyColour: evF# [.i], 0.65
        Paint circle: familyColour.c$, evX# [.i], evY# [.i], .u * (0.025 + 0.045 * sqrt (evU# [.i] / .top))
    endfor
    for .i from 2 to .ns
        .g = 0.65 * (1 - .i / .ns)
        Colour: "{" + fixed$ (.g, 3) + "," + fixed$ (.g, 3) + "," + fixed$ (.g, 3) + "}"
        Draw line: stX# [.i - 1], stY# [.i - 1], stX# [.i], stY# [.i]
    endfor
    Paint circle: "White", stX# [1], stY# [1], .u * 0.07
    Paint circle: "White", stX# [.ns], stY# [.ns], .u * 0.07
    Colour: "Black"
    Draw circle: stX# [1], stY# [1], .u * 0.07
    Draw circle: stX# [.ns], stY# [.ns], .u * 0.07
    if sqrt ((stX# [1] - stX# [.ns]) ^ 2 + (stY# [1] - stY# [.ns]) ^ 2) < .u * 0.10
        Text: stX# [.ns], "centre", stY# [.ns], "half", "SE"
    else
        Text: stX# [1], "centre", stY# [1], "half", "S"
        Text: stX# [.ns], "centre", stY# [.ns], "half", "E"
    endif
    @panel: .l, .x2, .y1, .y2, 7
    Draw inner box

    # 5. identity against fusion
    .x1 = 4.95
    @caption: .x1, .r, .y1, "##Latent identity##   bars = weight of the leader, line = its energy"
    @panel: .x1, .r, .y1, .y2, 7
    Axes: 0, .od, 0, 1
    Paint rectangle: "{0.97, 0.97, 0.98}", 0, .od, 0, 1
    for .i to .ns
        @familyColour: evF# [stL# [.i]], 0.75
        Paint rectangle: familyColour.c$, stA# [.i], min (.od, stA# [.i] + stD# [.i]), 0, stW# [.i]
    endfor
    Colour: "Black"
    for .i to .ns
        Draw line: stA# [.i], stE# [.i], min (.od, stA# [.i] + stD# [.i]), stE# [.i]
        if .i > 1
            Draw line: stA# [.i], stE# [.i - 1], stA# [.i], stE# [.i]
        endif
    endfor
    Marks left every: 1, 0.25, "yes", "yes", "no"
    @timeStep: .od * 2
    Marks bottom every: 1, timeStep.s, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
    @panel: .x1, .r, .y1, .y2, 7
    Draw inner box

    # 6. summary
    @panel: .l, .r, 8.75, 9.65, 7
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Text: 0.015, "left", 0.86, "half", "##Summary##"
    Text: 0.015, "left", 0.65, "half", "Heard " + used$ + " of " + nEvents$ + " events (" + selected$ + " selected) in " + nSteps$ + " steps  |  one event leads at most " + longest$ + " steps in a row  |  " + phases$
    Text: 0.015, "left", 0.45, "half", durLabel$# [durMode] + ": " + fixed$ (dur, 2) + " s to " + outDur$ + " s  |  step / event length " + slotRatio$ + "  |  sharpness " + sharp$ + "  |  K " + string$ (neighbours_K)
    Text: 0.015, "left", 0.25, "half", "Learned space keeps " + kept$ + "\%  of the nearest relatives (chance " + chance$ + "\% )  |  RMS " + rmsIn$ + " to " + rmsOut$ + "  |  seed " + string$ (seed)
    if note$ <> "" and note$ <> "?"
        @plain: "Note: " + note$
        Colour: "{0.70, 0.20, 0.10}"
        Text: 0.015, "left", 0.08, "half", plain.r$
    endif
    @panel: .l, .r, 8.75, 9.65, 7
    Colour: "Black"
    Draw inner box

    removeObject: .ev, .st, .we
    Font size: 10
    Select outer viewport: 0, 8, 0, 9.8
endproc

procedure wave: .id, .x1, .x2, .y1, .y2, .c$
    selectObject: .id
    .ch = Get number of channels
    .t0 = Get start time
    .t1 = Get end time
    if .ch > 1
        .tmp = Convert to mono
    else
        .tmp = Copy: "tmp"
    endif
    .m = Get absolute extremum: 0, 0, "None"
    if .m = undefined or .m = 0
        .m = 1
    endif
    Font size: 7
    Select inner viewport: .x1, .x2, .y1, .y2
    Colour: .c$
    Draw: .t0, .t1, -1.05 * .m, 1.05 * .m, "no", "Curve"
    removeObject: .tmp
endproc

procedure frame: .x1, .x2, .y1, .y2, .d
    @panel: .x1, .x2, .y1, .y2, 7
    Axes: 0, .d, -1, 1
    Colour: "Black"
    @timeStep: .d
    Marks bottom every: 1, timeStep.s, "yes", "yes", "no"
    @panel: .x1, .x2, .y1, .y2, 7
    Draw inner box
endproc
