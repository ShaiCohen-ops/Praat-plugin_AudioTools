# ============================================================
# Praat AudioTools - Generative_Temporal_Polyphony_v0.1.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 0.1.0 (2026) — first prototype, submitted for review
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
# Category: Spatial & Surround
#
# Description:
#   Generative Temporal Polyphony expands a Sound in time and distributes
#   the added time over 2, 4 or 8 output channels, each of which is an
#   independent generative voice. The added time is not produced by
#   stretching: it is produced by a state model of the source.
#
#   1. Analysis: the Sound is analysed frame by frame (energy, spectral
#      centroid, spread, flux, harmonicity, 4-band spectral shape).
#   2. State discovery: non-silent frames are clustered into acoustic
#      states (k-means++); silence is a reserved, legitimate state.
#   3. A first-order Markov transition matrix is estimated from the
#      frame-state sequence (lightly smoothed toward occupancy).
#   4. Structural anchors are selected in the source (Regular, Event-Based
#      or Adaptive). Anchors are the points every channel must reach.
#   5. The added time is allocated between anchors (Uniform, Stability,
#      Transition, Activity or Custom Balance). The total output duration
#      is exact to the sample; an expansion factor of 1 adds no time.
#   6. Between two anchors each channel walks an endpoint-conditioned
#      Markov bridge: the next state is drawn with probability
#      P^d(i,j) * beta_r(j) * W(j), where beta_r = P^r e_b is obtained by
#      backward dynamic programming (normalised at every step) and W is a
#      bounded weight (strategy, coupling). Bounded weights keep every
#      endpoint reachable; the anchor state is reached at the anchor.
#   7. A source frame of the chosen state is selected by a scored choice
#      (expected trajectory, continuity, repetition avoidance, coupling)
#      and rendered as a time-domain grain. Contiguous grains are merged
#      into continuous segments.
#   8. Channels influence each other INSIDE the decisions (state, source
#      position, grain duration, density, direction, energy) through a
#      spatial topology, with coupling from -1 (opposition) to +1
#      (attraction). All channels of a time step read the same snapshot
#      (synchronous update: no channel is favoured by its index).
#
#   Native Praat only: no Python, no external programs, no neural
#   networks, no FFT resynthesis. Descriptors (spectrogram based) are used
#   only for analysis and selection; all audio is time-domain grains of
#   the original samples.
#
# Input:   Select ONE Sound (mono or stereo, any sampling rate).
# Output:  "<name>_GTP_<N>ch" — N-channel Sound (2, 4 or 8), same sampling
#          rate, duration = round(Expansion factor x input samples).
#          The original Sound is never modified.
#
# Graphics (Picture window, 8 inch wide):
#   Generative Temporal Trajectory Map — A source states / energy / anchors,
#   B transition matrix, C expansion allocation (source -> output time),
#   D trajectory map (output time vs source position, every grain),
#   E channel state lanes, plus a measured summary panel.
# ============================================================

# ---- Selection ----
if numberOfSelected("Sound") <> 1
    exitScript: "Select exactly one Sound (mono or stereo)."
endif
soundID = selected("Sound")
soundName$ = selected$("Sound")

# ---- FORM ----
form Generative Temporal Polyphony v0.1
    comment === Character ===
    optionmenu Preset: 1
        option Organic Growth
        option Competing Attentions
        option Parallel Futures
        option Temporal Labyrinth
        option Spatial Fracture
        option Collective Memory
        option Suspended Time
        option Extreme Time Ecology
        option Custom
    comment === Time and space ===
    positive Expansion_factor 3.0
    optionmenu Output_channels: 1
        option 2
        option 4
        option 8
    integer Random_seed 1
    comment (Random seed 0 = a different result on every run)
    boolean Detailed_settings 0
    comment === Output ===
    real Output_ceiling_dB -1.0
    optionmenu Visualization: 1
        option Generative Temporal Trajectory Map
        option None
    boolean Play_result 1
endform

nCh = number (output_channels$)

# ============================================================
# PRESETS — processing character only. They never set the expansion
# factor, channel count, seed, output level, visualization or playback.
# ============================================================
presetName$ [1] = "Organic Growth"
presetName$ [2] = "Competing Attentions"
presetName$ [3] = "Parallel Futures"
presetName$ [4] = "Temporal Labyrinth"
presetName$ [5] = "Spatial Fracture"
presetName$ [6] = "Collective Memory"
presetName$ [7] = "Suspended Time"
presetName$ [8] = "Extreme Time Ecology"
presetName$ [9] = "Custom"

# anchor_mode:          1 Regular 2 Event-Based 3 Adaptive
# expansion_strategy:   1 Uniform 2 Stability 3 Transition 4 Activity 5 Custom Balance
# generative_strategy:  1 Elaboration 2 Proliferation 3 Excursion
# relationship_mode:    1 Parallel Futures 2 Cooperative Development
#                       3 Antagonistic Paths 4 Temporal Complementarity
#                       5 Branching & Recombination 6 Distributed Reconstruction
# topology:             1 All-to-All 2 Nearest Neighbours 3 Opposite Pairs
#                       4 Leader-Followers 5 Two Families 6 Circular Influence
# anchor_distribution:  1 Shared 2 Migrating 3 Distributed
#                       4 Alternating Families 5 Selective Convergence
# grain_scale:          1 Micro 2 Short 3 Meso 4 Phrase 5 Mixed (per channel)

# Developer switch (validation only): 0 = draw states without the
# endpoint factor beta (the anchor is then only forced at the anchor).
use_endpoint_conditioning = 1

# Base values (= Organic Growth; also the starting point of Custom)
number_of_states = 8
silence_threshold = -45
analysis_hop = 0.01
anchor_mode = 3
anchor_interval = 1.5
event_sensitivity = 0.5
expansion_strategy = 2
stability_weight = 1.0
transition_weight = 1.0
activity_weight = 1.0
terminal_decay = 1.5
generative_strategy = 1
exploration = 0.35
continuity = 0.7
repetition_avoidance = 0.5
temperature = 0.7
relationship_mode = 2
coupling = 0.4
couple_state = 1
couple_position = 1
couple_duration = 1
couple_density = 1
couple_direction = 1
couple_energy = 1
topology = 2
anchor_distribution = 2
grain_scale = 2
duration_variation = 0.5
overlap = 2.0
density = 0.85
reversal_probability = 0
rate_variation = 0

if preset = 2
    # Competing Attentions
    anchor_mode = 2
    anchor_interval = 1.0
    event_sensitivity = 0.6
    expansion_strategy = 3
    generative_strategy = 2
    exploration = 0.5
    continuity = 0.5
    repetition_avoidance = 0.7
    relationship_mode = 3
    coupling = 0.6
    topology = 5
    anchor_distribution = 4
    grain_scale = 3
    density = 0.7
elsif preset = 3
    # Parallel Futures
    anchor_mode = 1
    anchor_interval = 2.0
    expansion_strategy = 1
    generative_strategy = 3
    exploration = 0.6
    continuity = 0.6
    relationship_mode = 1
    coupling = 0.0
    topology = 1
    anchor_distribution = 1
    grain_scale = 2
    density = 0.85
elsif preset = 4
    # Temporal Labyrinth
    anchor_mode = 3
    anchor_interval = 1.2
    expansion_strategy = 5
    stability_weight = 0.5
    transition_weight = 1.0
    activity_weight = 0.5
    generative_strategy = 3
    exploration = 0.85
    continuity = 0.35
    repetition_avoidance = 0.6
    relationship_mode = 5
    coupling = 0.7
    topology = 6
    anchor_distribution = 3
    grain_scale = 3
    density = 0.8
    reversal_probability = 0.1
elsif preset = 5
    # Spatial Fracture
    anchor_mode = 2
    anchor_interval = 0.8
    event_sensitivity = 0.7
    expansion_strategy = 3
    generative_strategy = 2
    exploration = 0.5
    continuity = 0.3
    repetition_avoidance = 0.6
    relationship_mode = 4
    coupling = 0.8
    topology = 3
    anchor_distribution = 2
    grain_scale = 1
    duration_variation = 0.8
    density = 0.6
elsif preset = 6
    # Collective Memory
    anchor_mode = 1
    anchor_interval = 1.0
    expansion_strategy = 1
    generative_strategy = 1
    exploration = 0.2
    continuity = 0.8
    repetition_avoidance = 0.3
    relationship_mode = 6
    coupling = 0.5
    topology = 1
    anchor_distribution = 5
    grain_scale = 3
    density = 0.8
elsif preset = 7
    # Suspended Time
    anchor_mode = 3
    anchor_interval = 2.0
    expansion_strategy = 2
    generative_strategy = 1
    exploration = 0.15
    continuity = 0.85
    repetition_avoidance = 0.4
    relationship_mode = 2
    coupling = 0.3
    topology = 2
    anchor_distribution = 1
    grain_scale = 4
    duration_variation = 0.4
    overlap = 3.0
    density = 0.9
    terminal_decay = 3.0
elsif preset = 8
    # Extreme Time Ecology
    anchor_mode = 2
    anchor_interval = 1.0
    event_sensitivity = 0.6
    expansion_strategy = 5
    stability_weight = 1.0
    transition_weight = 0.5
    activity_weight = 1.0
    generative_strategy = 3
    exploration = 0.9
    continuity = 0.4
    repetition_avoidance = 0.7
    relationship_mode = 5
    coupling = -0.4
    topology = 4
    anchor_distribution = 3
    grain_scale = 5
    duration_variation = 0.7
    density = 0.75
endif
# @@TEST_HOOK@@

# ============================================================
# DETAILED SETTINGS (three short pages; always shown for Custom)
# ============================================================
if detailed_settings or preset = 9
    beginPause: "GTP — analysis, anchors and time (" + presetName$ [preset] + ")"
        comment: "Analysis and states"
        natural: "Number of states", number_of_states
        real: "Silence threshold (dB)", silence_threshold
        positive: "Analysis hop (s)", analysis_hop
        comment: "Structural anchors"
        optionmenu: "Anchor mode", anchor_mode
            option: "Regular"
            option: "Event-Based"
            option: "Adaptive"
        positive: "Anchor interval (s)", anchor_interval
        real: "Event sensitivity", event_sensitivity
        comment: "Allocation of the added time"
        optionmenu: "Expansion strategy", expansion_strategy
            option: "Uniform"
            option: "Stability"
            option: "Transition"
            option: "Activity"
            option: "Custom Balance"
        real: "Stability weight", stability_weight
        real: "Transition weight", transition_weight
        real: "Activity weight", activity_weight
        real: "Terminal decay (s)", terminal_decay
    clicked = endPause: "Cancel", "Next", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
    beginPause: "GTP — generation and polyphony"
        comment: "Generative strategy"
        optionmenu: "Generative strategy", generative_strategy
            option: "Elaboration"
            option: "Proliferation"
            option: "Excursion"
        real: "Exploration", exploration
        real: "Continuity", continuity
        real: "Repetition avoidance", repetition_avoidance
        positive: "Temperature", temperature
        comment: "Channel relationships"
        optionmenu: "Relationship mode", relationship_mode
            option: "Parallel Futures"
            option: "Cooperative Development"
            option: "Antagonistic Paths"
            option: "Temporal Complementarity"
            option: "Branching & Recombination"
            option: "Distributed Reconstruction"
        real: "Coupling", coupling
        optionmenu: "Topology", topology
            option: "All-to-All"
            option: "Nearest Neighbours"
            option: "Opposite Pairs"
            option: "Leader-Followers"
            option: "Two Families"
            option: "Circular Influence"
        optionmenu: "Anchor distribution", anchor_distribution
            option: "Shared"
            option: "Migrating"
            option: "Distributed"
            option: "Alternating Families"
            option: "Selective Convergence"
    clicked = endPause: "Cancel", "Next", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
    beginPause: "GTP — coupling dimensions and grains"
        comment: "Coupling acts on (decisions, not gain / pan / delay)"
        boolean: "Couple state", couple_state
        boolean: "Couple position", couple_position
        boolean: "Couple duration", couple_duration
        boolean: "Couple density", couple_density
        boolean: "Couple direction", couple_direction
        boolean: "Couple energy", couple_energy
        comment: "Granular rendering (time domain)"
        optionmenu: "Grain scale", grain_scale
            option: "Micro (10-40 ms)"
            option: "Short (40-120 ms)"
            option: "Meso (120-400 ms)"
            option: "Phrase (0.4-1.5 s)"
            option: "Mixed (per channel)"
        real: "Duration variation", duration_variation
        positive: "Overlap", overlap
        real: "Density", density
        real: "Reversal probability", reversal_probability
        real: "Rate variation (semitones)", rate_variation
    clicked = endPause: "Cancel", "Run", 2, 1
    if clicked = 1
        exitScript: "Cancelled."
    endif
endif

stratName$ [1] = "Elaboration"
stratName$ [2] = "Proliferation"
stratName$ [3] = "Excursion"
modeName$ [1] = "Parallel Futures"
modeName$ [2] = "Cooperative Development"
modeName$ [3] = "Antagonistic Paths"
modeName$ [4] = "Temporal Complementarity"
modeName$ [5] = "Branching & Recombination"
modeName$ [6] = "Distributed Reconstruction"
topoName$ [1] = "All-to-All"
topoName$ [2] = "Nearest Neighbours"
topoName$ [3] = "Opposite Pairs"
topoName$ [4] = "Leader-Followers"
topoName$ [5] = "Two Families"
topoName$ [6] = "Circular Influence"
distName$ [1] = "Shared"
distName$ [2] = "Migrating"
distName$ [3] = "Distributed"
distName$ [4] = "Alternating Families"
distName$ [5] = "Selective Convergence"
anchName$ [1] = "Regular"
anchName$ [2] = "Event-Based"
anchName$ [3] = "Adaptive"
expName$ [1] = "Uniform"
expName$ [2] = "Stability"
expName$ [3] = "Transition"
expName$ [4] = "Activity"
expName$ [5] = "Custom Balance"
scaleName$ [1] = "Micro"
scaleName$ [2] = "Short"
scaleName$ [3] = "Meso"
scaleName$ [4] = "Phrase"
scaleName$ [5] = "Mixed"
scaleMin [1] = 0.010
scaleMax [1] = 0.040
scaleMin [2] = 0.040
scaleMax [2] = 0.120
scaleMin [3] = 0.120
scaleMax [3] = 0.400
scaleMin [4] = 0.400
scaleMax [4] = 1.500


# ============================================================
# INPUT AND PARAMETER VALIDATION (stop safely with an explanation)
# ============================================================
selectObject: soundID
nChIn = Get number of channels
fs = Get sampling frequency
nIn = Get number of samples
durIn = nIn / fs
if nChIn > 2
    exitScript: "The Sound has " + string$ (nChIn) + " channels. GTP v0.1 accepts mono or stereo input."
endif
if durIn < 0.5
    exitScript: "The Sound is " + fixed$ (durIn, 3) + " s long. GTP needs at least 0.5 s of material to discover states and anchors."
endif
if expansion_factor < 1
    exitScript: "Expansion factor must be >= 1 (1 = no added time). Got " + fixed$ (expansion_factor, 3) + "."
endif
if expansion_factor > 64
    exitScript: "Expansion factor " + fixed$ (expansion_factor, 2) + " exceeds the supported maximum of 64."
endif
if coupling < -1 or coupling > 1
    exitScript: "Coupling must lie between -1 and +1. Got " + fixed$ (coupling, 3) + "."
endif
if number_of_states < 2 or number_of_states > 16
    exitScript: "Number of states must be between 2 and 16."
endif
if analysis_hop < 0.002 or analysis_hop > 0.05
    exitScript: "Analysis hop must be between 0.002 and 0.05 s."
endif
if overlap < 1 or overlap > 4
    exitScript: "Overlap must be between 1 and 4."
endif
if anchor_interval < 4 * analysis_hop
    exitScript: "Anchor interval must be at least 4 analysis hops (" + fixed$ (4 * analysis_hop, 3) + " s)."
endif
for chk to 7
    if chk = 1
        chkv = exploration
        chk$ = "Exploration"
    elsif chk = 2
        chkv = continuity
        chk$ = "Continuity"
    elsif chk = 3
        chkv = repetition_avoidance
        chk$ = "Repetition avoidance"
    elsif chk = 4
        chkv = density
        chk$ = "Density"
    elsif chk = 5
        chkv = reversal_probability
        chk$ = "Reversal probability"
    elsif chk = 6
        chkv = duration_variation
        chk$ = "Duration variation"
    else
        chkv = event_sensitivity
        chk$ = "Event sensitivity"
    endif
    if chkv < 0 or chkv > 1
        exitScript: chk$ + " must lie between 0 and 1. Got " + fixed$ (chkv, 3) + "."
    endif
endfor
if density <= 0
    exitScript: "Density must be greater than 0 (0 would leave every channel silent)."
endif
if rate_variation < 0 or rate_variation > 12
    exitScript: "Rate variation must be between 0 and 12 semitones."
endif
if terminal_decay < 0 or terminal_decay > 20
    exitScript: "Terminal decay must be between 0 and 20 s."
endif
if stability_weight < 0 or transition_weight < 0 or activity_weight < 0
    exitScript: "Custom Balance weights must be >= 0."
endif
if expansion_strategy = 5 and stability_weight + transition_weight + activity_weight = 0
    exitScript: "Custom Balance needs at least one weight above 0."
endif

nOut = round (expansion_factor * nIn)
durOut = nOut / fs
memBytes = 2 * nCh * nOut * 8
if memBytes > 3e9
    exitScript: "The output would need about " + fixed$ (memBytes / 1e9, 2) + " GB of memory (" + string$ (nCh) + " channels x " + fixed$ (durOut, 1) + " s, plus the overlap-add weight buffer)." + newline$ + "Reduce the expansion factor, the number of channels or the input length. Nothing was reduced automatically."
endif

# ---- Seed ----
if random_seed <> 0
    random_initializeWithSeedUnsafelyButPredictably (random_seed)
endif
stopwatch

# ============================================================
# ANALYSIS
# ============================================================
selectObject: soundID
peakIn = Get absolute extremum: 0, 0, "None"
if peakIn < 1e-6
    if random_seed <> 0
        random_initializeSafelyAndUnpredictably ()
    endif
    exitScript: "The Sound is silent (peak " + fixed$ (peakIn, 8) + "). There is no material to generate from."
endif

# Rendering sources: one mono Sound per input channel
for c to nChIn
    selectObject: soundID
    srcCh [c] = Extract one channel: c
    Rename: "gtp_src_" + string$ (c)
endfor

# Analysis signal: mono mean, with a phase-safe fallback to the louder channel
analysisNote$ = "mono input"
if nChIn = 1
    selectObject: srcCh [1]
    anaID = Copy: "gtp_ana"
else
    selectObject: srcCh [1]
    rmsA = Get root-mean-square: 0, 0
    selectObject: srcCh [2]
    rmsB = Get root-mean-square: 0, 0
    selectObject: soundID
    anaID = Convert to mono
    Rename: "gtp_ana"
    rmsM = Get root-mean-square: 0, 0
    if rmsM < 0.5 * max (rmsA, rmsB)
        removeObject: anaID
        if rmsA >= rmsB
            selectObject: srcCh [1]
            analysisNote$ = "stereo: channel mean cancelled (phase), analysed the left channel"
        else
            selectObject: srcCh [2]
            analysisNote$ = "stereo: channel mean cancelled (phase), analysed the right channel"
        endif
        anaID = Copy: "gtp_ana"
    else
        analysisNote$ = "stereo: analysed the channel mean"
    endif
endif

h = analysis_hop
fmaxA = min (fs / 2, 16000)
selectObject: anaID
spID = To Spectrogram: 0.02, fmaxA, h, 40, "Gaussian"
nFr = Get number of frames
frT1 = Get time from frame number: 1
frDt = Get time step
spM = To Matrix
specM## = Get all values
nFq = Get number of rows
fy1 = Get lowest y
fdy = Get row distance
removeObject: spID, spM
if nFr < 20
    exitScript: "Only " + string$ (nFr) + " analysis frames. Use a longer Sound or a smaller analysis hop."
endif
h = frDt

frq# = zero# (nFq)
for i to nFq
    frq# [i] = fy1 + (i - 1) * fdy
endfor
unit# = zero# (nFq) + 1
en# = mul# (unit#, specM##)
cent# = mul# (frq#, specM##)
mom2# = mul# (frq# * frq#, specM##)

# 4-band masks
bandEdge [1] = 0
bandEdge [2] = 300
bandEdge [3] = 1200
bandEdge [4] = 4000
bandEdge [5] = fmaxA + 1
for b to 4
    mask# = zero# (nFq)
    for i to nFq
        if frq# [i] >= bandEdge [b] and frq# [i] < bandEdge [b + 1]
            mask# [i] = 1
        endif
    endfor
    if b = 1
        band1# = mul# (mask#, specM##)
    elsif b = 2
        band2# = mul# (mask#, specM##)
    elsif b = 3
        band3# = mul# (mask#, specM##)
    else
        band4# = mul# (mask#, specM##)
    endif
endfor

frT# = zero# (nFr)
loud# = zero# (nFr)
logC# = zero# (nFr)
logS# = zero# (nFr)
flux# = zero# (nFr)
for t to nFr
    frT# [t] = frT1 + (t - 1) * h
    loud# [t] = 10 * log10 (en# [t] + 1e-30)
    if en# [t] > 1e-30
        cc = cent# [t] / en# [t]
        vv = max (0, mom2# [t] / en# [t] - cc * cc)
    else
        cc = 0
        vv = 0
    endif
    logC# [t] = log2 (cc + 50)
    logS# [t] = log2 (sqrt (vv) + 50)
endfor
prevCol# = col# (specM##, 1) / (en# [1] + 1e-30)
for t from 2 to nFr
    thisCol# = col# (specM##, t) / (en# [t] + 1e-30)
    flux# [t] = sum (abs# (thisCol# - prevCol#))
    prevCol# = thisCol#
endfor
flux# [1] = flux# [2]
specM## = zero## (1, 1)

# Harmonicity (clamped; -200 = unmeasurable -> -10 dB)
selectObject: anaID
hID = To Harmonicity (cc): h, 75, 0.1, 1.0
hM = To Matrix
harm## = Get all values
hx1 = Get x of column: 1
hdx = Get column distance
hnc = Get number of columns
removeObject: hID, hM
hnr# = zero# (nFr)
for t to nFr
    hi = round ((frT# [t] - hx1) / hdx) + 1
    hi = max (1, min (hnc, hi))
    hnr# [t] = max (-10, min (40, harm## [1, hi]))
endfor
harm## = zero## (1, 1)

# Silence (reserved state)
peakDB = max (loud#)
silent# = zero# (nFr)
nSil = 0
for t to nFr
    if loud# [t] < peakDB + silence_threshold
        silent# [t] = 1
        nSil += 1
    endif
endfor
nNS = nFr - nSil
if nNS < 10
    exitScript: "Only " + string$ (nNS) + " non-silent analysis frames (threshold " + fixed$ (silence_threshold, 1) + " dB below the peak). Lower the silence threshold or use more material."
endif

# Normalised descriptors (0..1) for anchors, allocation and energy coupling
loudN# = zero# (nFr)
loudFloor = peakDB + silence_threshold
for t to nFr
    loudN# [t] = max (0, min (1, (loud# [t] - loudFloor) / (- silence_threshold)))
endfor
sortedFlux# = sort# (flux#)
fluxRef = sortedFlux# [max (1, round (0.95 * nFr))] + 1e-9
fluxN# = zero# (nFr)
for t to nFr
    fluxN# [t] = min (1, flux# [t] / fluxRef)
endfor

# ============================================================
# STATE DISCOVERY — k-means++ on robust z-scored descriptors
# ============================================================
nDim = 9
featW [1] = 1.0
featW [2] = 1.0
featW [3] = 0.7
featW [4] = 0.7
featW [5] = 0.8
featW [6] = 0.5
featW [7] = 0.5
featW [8] = 0.5
featW [9] = 0.5
nsIdx# = zero# (nNS)
xf## = zero## (nNS, nDim)
nsRow = 0
for t to nFr
    if silent# [t] = 0
        nsRow += 1
        nsIdx# [nsRow] = t
        lb1 = log10 (band1# [t] + 1e-30)
        lb2 = log10 (band2# [t] + 1e-30)
        lb3 = log10 (band3# [t] + 1e-30)
        lb4 = log10 (band4# [t] + 1e-30)
        lbm = (lb1 + lb2 + lb3 + lb4) / 4
        xf## [nsRow, 1] = loud# [t]
        xf## [nsRow, 2] = logC# [t]
        xf## [nsRow, 3] = logS# [t]
        xf## [nsRow, 4] = flux# [t]
        xf## [nsRow, 5] = hnr# [t]
        xf## [nsRow, 6] = lb1 - lbm
        xf## [nsRow, 7] = lb2 - lbm
        xf## [nsRow, 8] = lb3 - lbm
        xf## [nsRow, 9] = lb4 - lbm
    endif
endfor
for d to nDim
    cv# = col# (xf##, d)
    sv# = sort# (cv#)
    med = sv# [max (1, round (0.5 * nNS))]
    q1 = sv# [max (1, round (0.25 * nNS))]
    q3 = sv# [max (1, round (0.75 * nNS))]
    scl = (q3 - q1) / 1.349
    if scl < 1e-9
        scl = sqrt (max (1e-18, sum ((cv# - mean (cv#)) * (cv# - mean (cv#))) / nNS))
    endif
    if scl < 1e-9
        scl = 1
    endif
    for i to nNS
        xf## [i, d] = featW [d] * (xf## [i, d] - med) / scl
    endfor
endfor

nK = number_of_states
statesNote$ = ""
maxK = floor (nNS / 5)
if nK > maxK
    statesNote$ = "WARNING: " + string$ (number_of_states) + " states requested, only " + string$ (nNS) + " non-silent frames; used " + string$ (max (2, maxK)) + " states."
    nK = max (2, maxK)
endif

unitN# = zero# (nNS) + 1
cen## = zero## (nK, nDim)
# k-means++ initialisation (D^2 sampling via the Gumbel-max trick)
first = randomInteger (1, nNS)
for d to nDim
    cen## [1, d] = xf## [first, d]
endfor
dmin# = zero# (nNS) + 1e300
for k from 2 to nK
    cRow# = row# (cen##, k - 1)
    diff## = xf## - outer## (unitN#, cRow#)
    dk# = rowSums# (diff## * diff##)
    xx# = dmin# - dk#
    ind# = (xx# + abs# (xx#)) / (2 * abs# (xx#) + 1e-300)
    dmin# = dmin# - ind# * xx#
    gum# = 0 - ln# (0 - ln# (randomUniform# (nNS, 1e-12, 1)))
    pick = imax (ln# (dmin# + 1e-300) + gum#)
    for d to nDim
        cen## [k, d] = xf## [pick, d]
    endfor
endfor
lab# = zero# (nNS) + 1
kmIter = 0
for iter to 40
    kmIter = iter
    labOld# = lab#
    for k to nK
        cRow# = row# (cen##, k)
        diff## = xf## - outer## (unitN#, cRow#)
        dk# = rowSums# (diff## * diff##)
        if k = 1
            dmin# = dk#
            lab# = zero# (nNS) + 1
        else
            xx# = dmin# - dk#
            ind# = (xx# + abs# (xx#)) / (2 * abs# (xx#) + 1e-300)
            lab# = lab# + ind# * (k - lab#)
            dmin# = dmin# - ind# * xx#
        endif
    endfor
    for k to nK
        ad# = abs# (lab# - k)
        indc# = 1 - (ad# + 1 - abs# (ad# - 1)) / 2
        cnt = sum (indc#)
        if cnt > 0
            newC# = mul# (indc#, xf##) / cnt
            for d to nDim
                cen## [k, d] = newC# [d]
            endfor
        else
            # empty cluster: reseed at the worst-fitting frame
            worst = imax (dmin#)
            for d to nDim
                cen## [k, d] = xf## [worst, d]
            endfor
            dmin# [worst] = 0
        endif
    endfor
    if iter > 1 and sum (abs# (lab# - labOld#)) = 0
        goto KM_DONE
    endif
endfor
label KM_DONE

# Order states by mean brightness (state 1 = darkest); nS = silence
logCz# = col# (xf##, 2)
for k to nK
    ad# = abs# (lab# - k)
    indc# = 1 - (ad# + 1 - abs# (ad# - 1)) / 2
    cnt = sum (indc#)
    stSize [k] = cnt
    if cnt > 0
        stKey [k] = sum (indc# * logCz#) / cnt
    else
        stKey [k] = 1e9 + k
    endif
endfor
for k to nK
    rank = 1
    for k2 to nK
        if stKey [k2] < stKey [k] or (stKey [k2] = stKey [k] and k2 < k)
            rank += 1
        endif
    endfor
    newLab [k] = rank
endfor
ceno## = zero## (nK, nDim)
for k to nK
    for d to nDim
        ceno## [newLab [k], d] = cen## [k, d]
    endfor
endfor
nS = nK + 1
stateOf# = zero# (nFr) + nS
for i to nNS
    stateOf# [nsIdx# [i]] = newLab [lab# [i]]
endfor
xf## = zero## (1, 1)

# State similarity (for state coupling)
simS## = zero## (nS, nS)
dd# = zero# (nK * nK)
nd = 0
for k to nK
    for k2 to nK
        dist = sqrt (sum ((row# (ceno##, k) - row# (ceno##, k2)) * (row# (ceno##, k) - row# (ceno##, k2))))
        simS## [k, k2] = dist
        if k2 > k
            nd += 1
            dd# [nd] = dist
        endif
    endfor
endfor
if nd > 0
    ddv# = zero# (nd)
    for i to nd
        ddv# [i] = dd# [i]
    endfor
    ddv# = sort# (ddv#)
    sigS = max (1e-6, ddv# [max (1, round (nd / 2))])
else
    sigS = 1
endif
for k to nK
    for k2 to nK
        simS## [k, k2] = exp (- simS## [k, k2] ^ 2 / (2 * sigS ^ 2))
    endfor
endfor
simS## [nS, nS] = 1

# State frame lists (time-sorted) for candidate search
stCount# = zero# (nS)
for t to nFr
    stCount# [stateOf# [t]] += 1
endfor
stStart# = zero# (nS)
acc = 0
for s to nS
    stStart# [s] = acc
    acc += stCount# [s]
endfor
stFr# = zero# (nFr)
fill# = zero# (nS)
for t to nFr
    s = stateOf# [t]
    fill# [s] += 1
    stFr# [stStart# [s] + fill# [s]] = t
endfor

# ============================================================
# TRANSITION MODEL — first-order Markov, smoothed toward occupancy
# ============================================================
cntT## = zero## (nS, nS)
for t from 2 to nFr
    cntT## [stateOf# [t - 1], stateOf# [t]] = cntT## [stateOf# [t - 1], stateOf# [t]] + 1
endfor
occ# = stCount# / nFr
epsP = 0.02
pT## = zero## (nS, nS)
for i to nS
    rs = sum (row# (cntT##, i))
    for j to nS
        if rs > 0
            pij = cntT## [i, j] / rs
        else
            pij = occ# [j]
        endif
        pT## [i, j] = (1 - epsP) * pij + epsP * occ# [j]
    endfor
endfor
pRaw## = zero## (nS, nS)
for i to nS
    rs = sum (row# (cntT##, i))
    for j to nS
        if rs > 0
            pRaw## [i, j] = cntT## [i, j] / rs
        endif
    endfor
endfor

# ============================================================
# STRUCTURAL ANCHORS
# ============================================================
nTail = round (min (terminal_decay, durIn / 4) * fs)
termTail = nTail / fs
aEnd = (nIn - nTail) / fs
nov# = zero# (nFr)
for t from 2 to nFr
    chg = 0
    if stateOf# [t] <> stateOf# [t - 1]
        chg = 1
    endif
    nov# [t] = fluxN# [t] + max (0, loud# [t] - loud# [t - 1]) / 6 + chg
endfor
novS# = nov#
for t from 2 to nFr - 1
    novS# [t] = (nov# [t - 1] + 2 * nov# [t] + nov# [t + 1]) / 4
endfor
sortedNov# = sort# (novS#)
novMax = max (novS#) + 1e-9

nAc = 0
if anchor_mode = 1
    aa = anchor_interval
    while aa < aEnd - 0.5 * anchor_interval
        nAc += 1
        cand [nAc] = aa
        aa += anchor_interval
    endwhile
else
    q = 0.97 - 0.3 * event_sensitivity
    thr = sortedNov# [max (1, round (q * nFr))]
    minSp = max (0.1, 0.5 * anchor_interval)
    # local maxima above threshold, greedy by height
    nPk = 0
    for t from 2 to nFr - 1
        if novS# [t] >= thr and novS# [t] >= novS# [t - 1] and novS# [t] > novS# [t + 1]
            if frT# [t] > minSp and frT# [t] < aEnd - minSp
                nPk += 1
                pkT [nPk] = frT# [t]
                pkV [nPk] = novS# [t]
            endif
        endif
    endfor
    for i to nPk
        pkUsed [i] = 0
    endfor
    for round_ to nPk
        best = 0
        bestV = -1
        for i to nPk
            if pkUsed [i] = 0 and pkV [i] > bestV
                best = i
                bestV = pkV [i]
            endif
        endfor
        if best = 0
            goto PK_DONE
        endif
        pkUsed [best] = 1
        ok = 1
        for j to nAc
            if abs (cand [j] - pkT [best]) < minSp
                ok = 0
            endif
        endfor
        if ok
            nAc += 1
            cand [nAc] = pkT [best]
        endif
    endfor
    label PK_DONE
    if anchor_mode = 3
        # Adaptive: fill long gaps with regular anchors, drop crowded ones
        if nAc > 0
            tmp# = zero# (nAc)
            for i to nAc
                tmp# [i] = cand [i]
            endfor
            tmp# = sort# (tmp#)
        endif
        nFill = 0
        prevA = 0
        for i to nAc + 1
            if i <= nAc
                nxtA = tmp# [i]
            else
                nxtA = aEnd
            endif
            gap = nxtA - prevA
            if gap > 2 * anchor_interval
                nPart = ceiling (gap / anchor_interval)
                for p to nPart - 1
                    nFill += 1
                    fillA [nFill] = prevA + p * gap / nPart
                endfor
            endif
            prevA = nxtA
        endfor
        for i to nFill
            nAc += 1
            cand [nAc] = fillA [i]
        endfor
    endif
endif

# assemble: 0, sorted candidates (crowding removed), aEnd
nA = 1
anchSrc [1] = 0
if nAc > 0
    tmp# = zero# (nAc)
    for i to nAc
        tmp# [i] = cand [i]
    endfor
    tmp# = sort# (tmp#)
    crowd = 0.25 * anchor_interval
    if anchor_mode = 2
        crowd = 0.5 * max (0.1, 0.5 * anchor_interval)
    endif
    for i to nAc
        if tmp# [i] - anchSrc [nA] >= crowd and aEnd - tmp# [i] >= crowd
            nA += 1
            anchSrc [nA] = tmp# [i]
        endif
    endfor
endif
nA += 1
anchSrc [nA] = aEnd
if anchSrc [nA] - anchSrc [nA - 1] < 2 * h and nA > 2
    anchSrc [nA - 1] = anchSrc [nA]
    nA -= 1
endif
nSeg = nA - 1

procedure frameOf: .t
    .f = round ((.t - frT1) / h) + 1
    .f = max (1, min (nFr, .f))
endproc

for m to nA
    anchSrc [m] = round (anchSrc [m] * fs) / fs
    @frameOf: anchSrc [m] + 0.025
    anchFr [m] = frameOf.f
    anchState [m] = stateOf# [frameOf.f]
    anchImp [m] = novS# [frameOf.f] / novMax
endfor
anchImp [1] = 1
anchImp [nA] = 1

# ============================================================
# ALLOCATION OF THE ADDED TIME (exact to the sample)
# ============================================================
nDecay = min (round (terminal_decay * fs), nTail + (nOut - nIn))
decayEff = nDecay / fs
nGen = nOut - nDecay
tGen = nGen / fs
extra = tGen - aEnd
if extra < -1e-9
    exitScript: "Internal allocation error (negative added time). Please report this case."
endif
extra = max (0, extra)

segOcc## = zero## (nSeg, nS)
for m to nSeg
    @frameOf: anchSrc [m]
    f0 = frameOf.f
    @frameOf: anchSrc [m + 1]
    f1 = max (f0, frameOf.f - 1)
    nfs = f1 - f0 + 1
    sumFlux = 0
    sumLoud = 0
    nChg = 0
    for t from f0 to f1
        sumFlux += fluxN# [t]
        sumLoud += loudN# [t]
        segOcc## [m, stateOf# [t]] = segOcc## [m, stateOf# [t]] + 1 / nfs
        if t > f0
            if stateOf# [t] <> stateOf# [t - 1]
                nChg += 1
            endif
        endif
    endfor
    segDur [m] = anchSrc [m + 1] - anchSrc [m]
    fStab [m] = 1 - sumFlux / nfs
    fTrans [m] = nChg / max (h, segDur [m])
    fAct [m] = (sumLoud / nfs) * (1 + sumFlux / nfs)
endfor
@minmaxNorm: "fStab"
@minmaxNorm: "fTrans"
@minmaxNorm: "fAct"
procedure minmaxNorm: .name$
    .lo = 1e30
    .hi = -1e30
    for .m to nSeg
        .v = '.name$' [.m]
        .lo = min (.lo, .v)
        .hi = max (.hi, .v)
    endfor
    for .m to nSeg
        if .hi - .lo > 1e-12
            '.name$' [.m] = ('.name$' [.m] - .lo) / (.hi - .lo)
        else
            '.name$' [.m] = 0.5
        endif
    endfor
endproc

wSum = 0
for m to nSeg
    if expansion_strategy = 1
        fw = 1
    elsif expansion_strategy = 2
        fw = 0.15 + fStab [m]
    elsif expansion_strategy = 3
        fw = 0.15 + fTrans [m]
    elsif expansion_strategy = 4
        fw = 0.15 + fAct [m]
    else
        wt = stability_weight + transition_weight + activity_weight
        fw = 0.15 + (stability_weight * fStab [m] + transition_weight * fTrans [m] + activity_weight * fAct [m]) / wt
    endif
    segW [m] = segDur [m] * fw
    wSum += segW [m]
endfor
cumO = 0
anchOut [1] = 0
for m to nSeg
    segOut [m] = segDur [m] + extra * segW [m] / wSum
    cumO += segOut [m]
    anchOut [m + 1] = round (cumO * fs) / fs
endfor
anchOut [nA] = tGen
for m to nSeg
    segOut [m] = anchOut [m + 1] - anchOut [m]
endfor

# ============================================================
# TOPOLOGY (row-normalised by sum of |w|; zero diagonal)
# ============================================================
tw## = zero## (nCh, nCh)
for k to nCh
    for l to nCh
        if k <> l
            w = 0
            if topology = 1
                w = 1
            elsif topology = 2
                if (l - k + nCh) mod nCh = 1 or (k - l + nCh) mod nCh = 1
                    w = 1
                endif
            elsif topology = 3
                if (l - k + nCh) mod nCh = nCh / 2
                    w = 1
                endif
            elsif topology = 4
                if l = 1
                    w = 1
                endif
            elsif topology = 5
                if (k mod 2) = (l mod 2)
                    w = 1
                else
                    w = -1
                endif
            else
                if (k - l + nCh) mod nCh = 1
                    w = 1
                endif
            endif
            tw## [k, l] = w
        endif
    endfor
    rs = sum (abs# (row# (tw##, k)))
    if rs > 0
        for l to nCh
            tw## [k, l] = tw## [k, l] / rs
        endfor
    endif
endfor

# Relationship-mode polarity per dimension: state pos dur dens dir energy
for d to 6
    modeSign [d] = 1
endfor
if relationship_mode = 2
    modeSign [2] = -0.5
elsif relationship_mode = 3
    modeSign [1] = -1
    modeSign [2] = -1
    modeSign [3] = -0.5
    modeSign [4] = -0.5
    modeSign [5] = -1
    modeSign [6] = -1
elsif relationship_mode = 4
    modeSign [1] = 0.5
    modeSign [2] = 0.5
    modeSign [3] = -1
    modeSign [4] = -1
    modeSign [5] = 0.5
    modeSign [6] = -0.5
elsif relationship_mode = 6
    modeSign [4] = -1
endif
dimOn [1] = couple_state
dimOn [2] = couple_position
dimOn [3] = couple_duration
dimOn [4] = couple_density
dimOn [5] = couple_direction
dimOn [6] = couple_energy

# ============================================================
# GRAIN SCALES, POWERS OF P, CAPACITY
# ============================================================
gcSum = 0
for k to nCh
    if grain_scale = 5
        sc = ((k - 1) mod 4) + 1
    else
        sc = grain_scale
    endif
    chScale [k] = sc
    gMin [k] = scaleMin [sc]
    gMax [k] = min (scaleMax [sc], 0.45 * durIn)
    gMin [k] = min (gMin [k], gMax [k])
    gCen [k] = sqrt (gMin [k] * gMax [k])
    gcSum += gCen [k]
endfor
tMinFade = 0.003

maxHop = 0
estGrains = 0
for k to nCh
    hopK = max (0.002, gCen [k] / overlap)
    hopMax = max (0.002, gMax [k] * 2 / overlap)
    maxHop = max (maxHop, hopMax)
    estGrains += tGen / hopK
endfor
estGrains += nA * nCh
if estGrains > 600000
    exitScript: "This setting would generate about " + string$ (round (estGrains)) + " grain decisions (limit 600000)." + newline$ + "Use a larger grain scale, a smaller overlap, fewer channels or a smaller expansion factor. Nothing was reduced automatically."
endif
dMax = min (400, ceiling (maxHop / h) + 2)
ppw## = zero## (dMax * nS, nS)
pCur## = pT##
for dpow to dMax
    for i to nS
        rs = sum (row# (pCur##, i))
        for j to nS
            ppw## [(dpow - 1) * nS + i, j] = pCur## [i, j] / rs
        endfor
    endfor
    pCur## = mul## (pCur##, pT##)
endfor

# Event storage (preallocated, grows if needed)
cap = round (estGrains * 1.3) + 1000
evCh# = zero# (cap)
evOn# = zero# (cap)
evPos# = zero# (cap)
evDur# = zero# (cap)
evState# = zero# (cap)
evKind# = zero# (cap)
evRev# = zero# (cap)
evRate# = zero# (cap)
evExp# = zero# (cap)
evSurp# = zero# (cap)
evJump# = zero# (cap)
nEv = 0

procedure addEvent: .ch, .on, .pos, .dur, .st, .kind, .rev, .rate, .exp, .surp, .jump
    if nEv >= cap
        .z# = zero# (cap)
        evCh# = combine# (evCh#, .z#)
        evOn# = combine# (evOn#, .z#)
        evPos# = combine# (evPos#, .z#)
        evDur# = combine# (evDur#, .z#)
        evState# = combine# (evState#, .z#)
        evKind# = combine# (evKind#, .z#)
        evRev# = combine# (evRev#, .z#)
        evRate# = combine# (evRate#, .z#)
        evExp# = combine# (evExp#, .z#)
        evSurp# = combine# (evSurp#, .z#)
        evJump# = combine# (evJump#, .z#)
        cap = cap * 2
    endif
    nEv += 1
    evCh# [nEv] = .ch
    evOn# [nEv] = .on
    evPos# [nEv] = .pos
    evDur# [nEv] = .dur
    evState# [nEv] = .st
    evKind# [nEv] = .kind
    evRev# [nEv] = .rev
    evRate# [nEv] = .rate
    evExp# [nEv] = .exp
    evSurp# [nEv] = .surp
    evJump# [nEv] = .jump
endproc

# ============================================================
# GENERATION — synchronous endpoint-conditioned bridges
# ============================================================
binW = 0.05
nBins = ceiling (durIn / binW) + 1
usage# = zero# (nBins)
pend# = zero# (nBins)
nTk = ceiling (tGen / h) + 1
laneState## = zero## (nCh, nTk)
lanePos## = zero## (nCh, nTk)

curState# = zero# (nCh) + anchState [1]
curPos# = zero# (nCh)
curLogDur# = zero# (nCh)
curAct# = zero# (nCh)
curDir# = zero# (nCh)
curEn# = zero# (nCh)
lastOn# = zero# (nCh)
curValid# = zero# (nCh)
nextOn# = zero# (nCh)
holdUntil# = zero# (nCh)
for k to nCh
    curLogDur# [k] = ln (gCen [k])
endfor
nFallback = 0
nDecisions = 0
nRests = 0
nAnchorDec = 0
nAnchorMiss = 0
nAnchorImplaus = 0
nTrunc = 0
sumAnchorLogP = 0

procedure binOf: .t
    .b = floor (.t / binW) + 1
    .b = max (1, min (nBins, .b))
endproc

procedure stateAt: .pos, .dur
    @frameOf: .pos + min (0.025, .dur / 2)
    .f = frameOf.f
    .s = stateOf# [.f]
endproc

# binary search: index (within state list s) of the frame nearest to time .t
procedure nearestInState: .s, .t
    .lo = 1
    .hi = stCount# [.s]
    while .hi - .lo > 1
        .mid = floor ((.lo + .hi) / 2)
        if frT# [stFr# [stStart# [.s] + .mid]] < .t
            .lo = .mid
        else
            .hi = .mid
        endif
    endwhile
    .i = .lo
    if abs (frT# [stFr# [stStart# [.s] + .hi]] - .t) < abs (frT# [stFr# [stStart# [.s] + .lo]] - .t)
        .i = .hi
    endif
endproc

procedure audibleAnchor: .m, .k
    .a = 0
    if anchor_distribution = 1
        .a = 1
    elsif anchor_distribution = 2
        if ((.m - 1) mod nCh) + 1 = .k
            .a = 1
        endif
    elsif anchor_distribution = 3
        .a = audSet [.m, .k]
    elsif anchor_distribution = 4
        if (.m mod 2) = (.k mod 2)
            .a = 1
        endif
    else
        if anchImp [.m] >= impThr
            .a = 1
        elsif ((.m - 1) mod nCh) + 1 = .k
            .a = 1
        endif
    endif
endproc

# Distributed anchor sets (random half of the channels, at least one)
for m to nA
    nOn = 0
    for k to nCh
        audSet [m, k] = 0
        if randomUniform (0, 1) < 0.5
            audSet [m, k] = 1
            nOn += 1
        endif
    endfor
    if nOn = 0
        kPick = randomInteger (1, nCh)
        audSet [m, kPick] = 1
    endif
endfor
impV# = zero# (nA)
for m to nA
    impV# [m] = anchImp [m]
endfor
impV# = sort# (impV#)
impThr = impV# [max (1, round (0.7 * nA))]

# beta for the current bridge: bb## row r+1 = normalised P^r e_b
procedure buildBeta: .b, .rMax
    bb## = zero## (.rMax + 1, nS)
    .v# = zero# (nS)
    .v# [.b] = 1
    for .s to nS
        bb## [1, .s] = .v# [.s]
    endfor
    for .r to .rMax
        .v# = mul# (pT##, .v#)
        .mx = max (.v#)
        if .mx > 0
            .v# = .v# / .mx
        endif
        for .s to nS
            bb## [.r + 1, .s] = .v# [.s]
        endfor
    endfor
    bbRows = .rMax + 1
endproc

procedure decide: .k, .tau, .forced
    # bridge geometry
    .u = (.tau - outA0) / max (1e-9, outA1 - outA0)
    .u = max (0, min (1, .u))
    .expd = a0 + .u * (a1 - a0)
    .sinU = sin (pi * .u)
    # effective coupling per dimension
    .branch = 1
    if relationship_mode = 5
        .branch = cos (2 * pi * .u)
    endif
    for .d to 6
        .cpl [.d] = coupling * modeSign [.d] * .branch * dimOn [.d]
    endfor
    # Distributed Reconstruction: ownership of the expected trajectory
    .owner = 0
    .target = .expd
    if relationship_mode = 6
        .op = max (0.4, 2 * gcSum / nCh)
        .owner = ((floor ((.tau - outA0) / .op) + m - 1) mod nCh) + 1
        .dk = (.k - .owner + nCh) mod nCh
        if .dk > 0
            .target = max (0, .expd - .dk * .op * (a1 - a0) / max (1e-9, outA1 - outA0) - .dk * 0.15)
        endif
    endif
    # grain duration (log-uniform within the scale, variation, coupling)
    .lgMin = ln (gMin [.k])
    .lgMax = ln (gMax [.k])
    .lg = ln (gCen [.k]) + duration_variation * (randomUniform (0, 1) - 0.5) * (.lgMax - .lgMin)
    .acc = 0
    .wa = 0
    for .l to nCh
        .w = tw## [.k, .l]
        if .w <> 0 and snapAct# [.l] > 0
            .acc += .w * (snapLogDur# [.l] - .lg)
            .wa += abs (.w)
        endif
    endfor
    .lg = .lg + 0.7 * .cpl [3] * .acc
    .lg = max (.lgMin - ln (2), min (.lgMax + ln (2), .lg))
    .g = exp (.lg)
    .g = min (.g, 0.45 * durIn)
    .hop = max (0.002, max (.g / overlap, min (.g, 2 * tMinFade)))
    # activity (density, density coupling)
    .active = 1
    if .forced = 0
        .pAct = density
        if relationship_mode = 6
            if .k = .owner
                .pAct = 1
            else
                .pAct = 0.6 * density
            endif
        endif
        .acc = 0
        for .l to nCh
            .w = tw## [.k, .l]
            if .w <> 0
                .acc += .w * (snapAct# [.l] - density)
            endif
        endfor
        .pAct = .pAct * exp (1.5 * .cpl [4] * .acc)
        .pAct = max (0.03, min (1, .pAct))
        if randomUniform (0, 1) >= .pAct
            .active = 0
        endif
    endif
    if .active = 0
        nRests += 1
        curAct# [.k] = 0
        curEn# [.k] = 0
        nextOn# [.k] = .tau + .hop
        holdUntil# [.k] = .tau + .hop
        curLogDur# [.k] = .lg
    else
        nDecisions += 1
        # ---- state choice ----
        .i = curState# [.k]
        .dsteps = max (1, round ((.tau - lastOn# [.k]) / h))
        if .dsteps <= dMax
            .tr# = row# (ppw##, (.dsteps - 1) * nS + .i)
        else
            .tr# = occ#
        endif
        .r = max (0, round ((outA1 - .tau) / h))
        .r = min (.r, bbRows - 1)
        .beta# = row# (bb##, .r + 1)
        if use_endpoint_conditioning = 0
            .beta# = zero# (nS) + 1
        endif
        # trajectory scale (seconds of source) for this strategy and moment
        if generative_strategy = 1
            .sig = 0.03 + exploration * 0.5 * max (0.05, a1 - a0)
        elsif generative_strategy = 2
            .sig = 0.03 + exploration * max (0.05, a1 - a0)
        else
            .sig = 0.03 + exploration * .sinU * 0.5 * durIn
        endif
        if relationship_mode = 6 and .k = .owner
            .sig = 0.03
        endif
        # local state occupancy around the target (<= 15 sampled frames)
        .loc# = zero# (nS)
        .halfW = max (h, min (.sig, 2))
        @frameOf: .target - .halfW
        .fa = frameOf.f
        @frameOf: .target + .halfW + min (0.025, .g / 2)
        .fb = frameOf.f
        .stp = max (1, floor ((.fb - .fa) / 14))
        .nl = 0
        for .f from .fa to .fb
            if (.f - .fa) mod .stp = 0
                .loc# [stateOf# [.f]] = .loc# [stateOf# [.f]] + 1
                .nl += 1
            endif
        endfor
        .loc# = .loc# / max (1, .nl)
        # strategy bias (bounded, log domain)
        .lw# = zero# (nS)
        if generative_strategy = 1
            .lw# = .lw# + 3 * (1 - 0.5 * exploration) * .loc#
        elsif generative_strategy = 2
            .lw# = .lw# + 2 * row# (segOcc##, min (m, nSeg))
        else
            .lw# = .lw# + 3 * (1 - .sinU * exploration) * .loc#
            .lw# = .lw# + 1.5 * exploration * .sinU * (1 - row# (segOcc##, min (m, nSeg)))
        endif
        # continuity also acts on the state choice, in proportion to how
        # close the continuation still is to the target (bounded)
        .cont = curPos# [.k] + (.tau - lastOn# [.k])
        if curValid# [.k] > 0 and .cont >= 0 and .cont + .g <= durIn
            @stateAt: .cont, .g
            if generative_strategy = 2
                .near = exp (- ((abs (a0 - .cont) + a0 - .cont) / 2 + (abs (.cont - a1) + .cont - a1) / 2) / .sig)
            else
                .near = exp (- abs (.cont - .target) / .sig)
            endif
            .lw# [stateAt.s] = .lw# [stateAt.s] + 6 * continuity * .near
        endif
        # state coupling
        if .cpl [1] <> 0
            .acc# = zero# (nS)
            for .l to nCh
                .w = tw## [.k, .l]
                if .w <> 0 and snapAct# [.l] > 0
                    .acc# = .acc# + .w * row# (simS##, snapState# [.l])
                endif
            endfor
            .lw# = .lw# + 4 * .cpl [1] * .acc#
        endif
        .q# = .tr# * .beta# * exp# (.lw#)
        if .forced
            .j = anchState [m]
            .q# = .tr# * .beta#
        else
            if sum (.q#) <= 0
                # documented fallback: drop the bounded weights, keep the
                # endpoint factor (never an unconstrained walk)
                nFallback += 1
                .q# = .beta# + 1e-300
            endif
            .gum# = 0 - ln# (0 - ln# (randomUniform# (nS, 1e-12, 1)))
            .j = imax (ln# (.q# + 1e-300) / temperature + .gum#)
        endif
        .pt = .tr# [.j]
        .surp = - log2 (max (1e-12, .pt))
        if .forced
            nAnchorDec += 1
            sumAnchorLogP += log10 (max (1e-12, .pt))
            if .pt < 0.01
                nAnchorImplaus += 1
            endif
        endif
        # ---- source position ----
        .cont = curPos# [.k] + (.tau - lastOn# [.k])
        .contOK = 0
        if curValid# [.k] > 0 and .cont >= 0 and .cont + .g <= durIn
            @stateAt: .cont, .g
            if stateAt.s = .j
                .contOK = 1
            endif
        endif
        .aud = 0
        if .forced
            @audibleAnchor: m, .k
            .aud = audibleAnchor.a
        endif
        if .aud
            .pos = min (a0, max (0, durIn - .g))
            .jump = 0
        else
            # candidates: local window around the target, global randoms,
            # and the contiguous continuation
            @nearestInState: .j, .target
            .ni = nearestInState.i
            .nc = stCount# [.j]
            .nb = 6
            .nCand = 0
            for .o from max (1, .ni - .nb) to min (.nc, .ni + .nb)
                .nCand += 1
                .cf [.nCand] = stFr# [stStart# [.j] + .o]
            endfor
            for .o to 10
                .nCand += 1
                .cf [.nCand] = stFr# [stStart# [.j] + randomInteger (1, .nc)]
            endfor
            .koff = min (0.025, .g / 2)
            if .contOK
                .nCand += 1
                @frameOf: .cont + .koff
                .cf [.nCand] = frameOf.f
            endif
            .cand# = zero# (.nCand)
            .cfr# = zero# (.nCand)
            for .o to .nCand
                .cfr# [.o] = .cf [.o]
                .cand# [.o] = max (0, min (durIn - .g, frT# [.cf [.o]] - .koff))
            endfor
            if .contOK
                .cand# [.nCand] = .cont
            endif
            # trajectory term
            if generative_strategy = 2
                .dist# = (abs# (a0 - .cand#) + (a0 - .cand#)) / 2 + (abs# (.cand# - a1) + (.cand# - a1)) / 2
            else
                .dist# = abs# (.cand# - .target)
            endif
            .sc# = 0 - .dist# / .sig
            # continuity term
            if curValid# [.k] > 0
                .cd# = abs# (.cand# - .cont) / 0.3
                .sc# = .sc# - continuity * (1.5 + 4 * (.cd# + 1 - abs# (.cd# - 1)) / 2)
                if .contOK
                    # the exact continuation carries no splice cost
                    .sc# [.nCand] = .sc# [.nCand] + continuity * 1.5
                endif
            endif
            # repetition, energy and the per-candidate lookups
            .enC# = zero# (.nCand)
            for .o to .nCand
                @binOf: .cand# [.o]
                .sc# [.o] = .sc# [.o] - repetition_avoidance * 2 * usage# [binOf.b] / (1 + usageMean)
                .enC# [.o] = loudN# [.cfr# [.o]]
            endfor
            # position / energy / direction coupling
            for .l to nCh
                .w = tw## [.k, .l]
                if .w <> 0 and snapAct# [.l] > 0
                    if .cpl [2] <> 0
                        .sc# = .sc# + 2.5 * .cpl [2] * .w * exp# (0 - abs# (.cand# - snapPos# [.l]) / 0.25)
                    endif
                    if .cpl [6] <> 0
                        .sc# = .sc# + 2 * .cpl [6] * .w * (1 - abs# (.enC# - snapEn# [.l]))
                    endif
                    if .cpl [5] <> 0 and snapDir# [.l] <> 0
                        .sgn# = (.cand# - .cont) / (abs# (.cand# - .cont) + 0.02)
                        .sc# = .sc# + 1.0 * .cpl [5] * .w * snapDir# [.l] * .sgn#
                    endif
                endif
            endfor
            .gum# = 0 - ln# (0 - ln# (randomUniform# (.nCand, 1e-12, 1)))
            .pick = imax (.sc# / temperature + .gum#)
            .pos = .cand# [.pick]
            .jump = 1
            if .contOK and .pick = .nCand
                .jump = 0
            endif
        endif
        # ---- rendering attributes ----
        .rev = 0
        .rate = 1
        if .aud = 0
            if reversal_probability > 0
                if randomUniform (0, 1) < reversal_probability
                    .rev = 1
                endif
            endif
            if rate_variation > 0
                .rate = 2 ^ (randomUniform (- rate_variation, rate_variation) / 12)
                if .pos + .g * .rate > durIn
                    .rate = 1
                endif
            endif
        endif
        if .j = nS
            .kind = 0
        elsif .forced and .aud
            .kind = 2
        elsif .forced
            .kind = 3
        else
            .kind = 1
        endif
        @addEvent: .k, .tau, .pos, .g, .j, .kind, .rev, .rate, .target, .surp, .jump
        # ---- state update ----
        if .contOK = 0 or .jump = 1
            .dir = 0
            if abs (.pos - .cont) > 0.02 and curAct# [.k] > 0
                .dir = (.pos - .cont) / abs (.pos - .cont)
            endif
            curDir# [.k] = .dir
        endif
        curState# [.k] = .j
        curPos# [.k] = .pos
        curValid# [.k] = 1
        curLogDur# [.k] = .lg
        lastOn# [.k] = .tau
        if .j = nS
            curAct# [.k] = 0
            curEn# [.k] = 0
        else
            curAct# [.k] = 1
            @frameOf: .pos + min (0.025, .g / 2)
            curEn# [.k] = loudN# [frameOf.f]
            @binOf: .pos + .g / 2
            pend# [binOf.b] = pend# [binOf.b] + 1
        endif
        nextOn# [.k] = .tau + .hop
        holdUntil# [.k] = .tau + .g
    endif
endproc

usageMean = 0
for m to nSeg
    outA0 = anchOut [m]
    outA1 = anchOut [m + 1]
    a0 = anchSrc [m]
    a1 = anchSrc [m + 1]
    rMax = ceiling ((outA1 - outA0) / h) + 2
    @buildBeta: anchState [m + 1], rMax
    usage# = usage# * 0.5
    usageMean = mean (usage#)
    # structural anchor at outA0: every channel decides now (synchronously)
    snapState# = curState#
    snapPos# = curPos#
    snapLogDur# = curLogDur#
    snapAct# = curAct#
    snapDir# = curDir#
    snapEn# = curEn#
    for k to nCh
        @decide: k, outA0, 1
    endfor
    usage# = usage# + pend#
    pend# = zero# (nBins)
    tk = outA0
    while tk < outA1 - 1e-9
        tkEnd = min (tk + h, outA1)
        snapState# = curState#
        snapPos# = curPos#
        snapLogDur# = curLogDur#
        snapAct# = curAct#
        snapDir# = curDir#
        snapEn# = curEn#
        for k to nCh
            while nextOn# [k] < tkEnd - 1e-12
                @decide: k, nextOn# [k], 0
            endwhile
        endfor
        usage# = usage# + pend#
        pend# = zero# (nBins)
        usageMean = mean (usage#)
        # lanes for the visualization and inter-channel measures
        ti = round (tk / h) + 1
        if ti >= 1 and ti <= nTk
            for k to nCh
                if curAct# [k] > 0 and tk < holdUntil# [k]
                    laneState## [k, ti] = curState# [k]
                    lanePos## [k, ti] = curPos# [k] + (tk - lastOn# [k])
                elsif curState# [k] = nS and tk < holdUntil# [k]
                    laneState## [k, ti] = nS
                endif
            endfor
        endif
        tk = tkEnd
    endwhile
endfor

# Final structural anchor at tGen (source aEnd) and the terminal decay:
# audible-anchor channels play the source tail [aEnd, end] from tGen.
m = nA
outA0 = anchOut [nA]
outA1 = anchOut [nA] + h
a0 = aEnd
a1 = durIn
@buildBeta: anchState [nA], 1
snapState# = curState#
snapPos# = curPos#
snapLogDur# = curLogDur#
snapAct# = curAct#
snapDir# = curDir#
snapEn# = curEn#
nClosing = 0
for k to nCh
    @audibleAnchor: nA, k
    if audibleAnchor.a and termTail > 0.002
        lastI = curState# [k]
        dsteps = max (1, round ((outA0 - lastOn# [k]) / h))
        if dsteps <= dMax
            pt = ppw## [(dsteps - 1) * nS + lastI, anchState [nA]]
        else
            pt = occ# [anchState [nA]]
        endif
        nAnchorDec += 1
        sumAnchorLogP += log10 (max (1e-12, pt))
        if pt < 0.01
            nAnchorImplaus += 1
        endif
        # the source tail is rendered as it is (its own decay), whatever
        # the state of its first frame
        @addEvent: k, outA0, aEnd, termTail, anchState [nA], 4, 0, 1, aEnd, - log2 (max (1e-12, pt)), 0
        nClosing += 1
    else
        @decide: k, outA0, 1
    endif
endfor
genTime = stopwatch

# ============================================================
# RENDERING — sample-accurate overlap-add into a preallocated buffer
# ============================================================
outID = Create Sound from formula: soundName$ + "_GTP_" + string$ (nCh) + "ch", nCh, 0, durOut, fs, "0"
nOutCheck = Get number of samples
if nOutCheck <> nOut
    exitScript: "Internal error: output buffer has " + string$ (nOutCheck) + " samples, expected " + string$ (nOut) + "."
endif
wID = Create Sound from formula: "gtp_weight", nCh, 0, durOut, fs, "0"

nRendered = 0
nRuns = 0
renderedSamples = 0
for k to nCh
    # indices of this channel's sounding grains, in time order
    nk = 0
    for ev to nEv
        if evCh# [ev] = k and evKind# [ev] > 0
            nk += 1
            idx [nk] = ev
        endif
    endfor
    i = 1
    while i <= nk
        ev = idx [i]
        on = evOn# [ev]
        pos = evPos# [ev]
        dur = evDur# [ev]
        rev = evRev# [ev]
        rate = evRate# [ev]
        endT = on + dur
        # fade-in: complementary to the previous grain's overlap
        fadeIn = min (dur / 2, max (tMinFade, dur * (1 - 1 / overlap)))
        if evJump# [ev] = 0
            # the source continues from what this channel was reading (a
            # silence state or a rest): no splice, so a short fade suffices
            fadeIn = tMinFade
        endif
        if i > 1
            pev = idx [i - 1]
            pEnd = evOn# [pev] + evDur# [pev]
            if pEnd > on
                fadeIn = min (dur / 2, max (tMinFade, pEnd - on))
            endif
        endif
        if evKind# [ev] = 2 and i = 1 and on = 0
            fadeIn = tMinFade
        endif
        # merge contiguous grains into one run (rate 1, forward only)
        j = i
        if rev = 0 and rate = 1
            merging = 1
            while merging and j < nk
                nx = idx [j + 1]
                if evRev# [nx] = 0 and evRate# [nx] = 1 and evKind# [nx] <> 4 and evOn# [nx] <= endT + 0.5 / fs and abs ((evPos# [nx] - pos) - (evOn# [nx] - on)) < 0.6 / fs
                    j += 1
                    endT = max (endT, evOn# [nx] + evDur# [nx])
                else
                    merging = 0
                endif
            endwhile
        endif
        lastEv = idx [j]
        lastDur = evDur# [lastEv]
        fadeOut = min (lastDur / 2, max (tMinFade, lastDur * (1 - 1 / overlap)))
        if j < nk
            nx = idx [j + 1]
            if evOn# [nx] < endT
                fadeOut = min (lastDur / 2, max (tMinFade, endT - evOn# [nx]))
            endif
        endif
        if evKind# [ev] = 4
            fadeOut = max (tMinFade, min (0.3 * dur, 0.05))
        endif
        # sample indices
        n0 = round (on * fs) + 1
        s0 = round (pos * fs) + 1
        lenS = round ((endT - on) * fs)
        if rate = 1
            lenS = min (lenS, nIn - s0 + 1)
        else
            lenS = min (lenS, floor ((nIn - s0) / rate))
        endif
        if n0 + lenS - 1 > nOut
            lenS = nOut - n0 + 1
            fadeOut = min (fadeOut, 0.005)
            nTrunc += 1
        endif
        if lenS >= 4
            fiS = max (1, min (floor (lenS / 2), round (fadeIn * fs)))
            foS = max (1, min (floor (lenS / 2), round (fadeOut * fs)))
            n1 = n0 + lenS - 1
            env$ = "(if col - " + string$ (n0) + " < " + string$ (fiS) + " then 0.5 - 0.5 * cos (pi * (col - " + string$ (n0) + " + 0.5) / " + string$ (fiS) + ") else if " + string$ (n1) + " - col < " + string$ (foS) + " then 0.5 - 0.5 * cos (pi * (" + string$ (n1) + " - col + 0.5) / " + string$ (foS) + ") else 1 fi fi)"
            srcIdx = srcCh [((k - 1) mod nChIn) + 1]
            if rev = 1
                s1 = s0 + lenS - 1
                read$ = "object [" + string$ (srcIdx) + ", 1, " + string$ (s1 + n0) + " - col]"
            elsif rate <> 1
                read$ = "object (" + string$ (srcIdx) + ", " + fixed$ ((s0 - 0.5) / fs, 9) + " + (col - " + string$ (n0) + ") * " + fixed$ (rate / fs, 12) + ")"
            else
                read$ = "object [" + string$ (srcIdx) + ", 1, col + " + string$ (s0 - n0) + "]"
            endif
            t1r = (n0 - 1) / fs
            t2r = n1 / fs
            selectObject: outID
            Formula (part): t1r, t2r, k, k, "if col >= " + string$ (n0) + " and col <= " + string$ (n1) + " then self + " + read$ + " * " + env$ + " else self fi"
            selectObject: wID
            Formula (part): t1r, t2r, k, k, "if col >= " + string$ (n0) + " and col <= " + string$ (n1) + " then self + " + env$ + " else self fi"
            nRuns += 1
            nRendered += j - i + 1
            renderedSamples += lenS
        endif
        i = j + 1
    endwhile
endfor

# Normalised overlap-add: divide only where weights exceed 1 (gaps stay
# silent; single tapered grains keep their fades)
selectObject: outID
Formula: "if object [" + string$ (wID) + ", row, col] > 1 then self / object [" + string$ (wID) + ", row, col] else self fi"
selectObject: wID
maxW = Get maximum: 0, 0, "None"
removeObject: wID

# Safety fade over the last 5 ms (all channels)
nEndF = min (round (0.005 * fs), nOut)
selectObject: outID
Formula: "if col > " + string$ (nOut - nEndF) + " then self * (0.5 - 0.5 * cos (pi * (" + string$ (nOut) + " - col + 0.5) / " + string$ (nEndF) + ")) else self fi"

# Single shared gain (never per channel): limit peaks to the ceiling
pkMax = Get maximum: 0, 0, "None"
pkMin = Get minimum: 0, 0, "None"
peakOut = max (abs (pkMax), abs (pkMin))
ceilLin = 10 ^ (output_ceiling_dB / 20)
gainOut = 1
if peakOut > ceilLin
    gainOut = ceilLin / peakOut
    Formula: "self * " + fixed$ (gainOut, 12)
endif
peakFinal = peakOut * gainOut
renderTime = stopwatch

# ============================================================
# MEASUREMENTS (from the generated events and the rendered Sound)
# ============================================================
# state novelty (surprisal of realised transitions vs source entropy rate)
sumSurp = 0
nSurp = 0
sumJumpDist = 0
nJumps = 0
sumDep = 0
maxDep = 0
nDep = 0
for ev to nEv
    if evKind# [ev] = 1 or evKind# [ev] = 0
        sumSurp += evSurp# [ev]
        nSurp += 1
    endif
    if evKind# [ev] = 1
        sumDep += abs (evPos# [ev] - evExp# [ev])
        maxDep = max (maxDep, abs (evPos# [ev] - evExp# [ev]))
        nDep += 1
    endif
endfor
meanSurp = sumSurp / max (1, nSurp)
# source entropy rate at the mean decision lag
lagMean = 0
for k to nCh
    lagMean += max (0.002, gCen [k] / overlap)
endfor
lagMean = lagMean / nCh / density
dLag = max (1, min (dMax, round (lagMean / h)))
srcH = 0
for i to nS
    if occ# [i] > 0
        for j to nS
            pv = ppw## [(dLag - 1) * nS + i, j]
            if pv > 0
                srcH -= occ# [i] * pv * log2 (pv)
            endif
        endfor
    endif
endfor
meanDep = sumDep / max (1, nDep)
# source distance travelled by jumps (s of source per s of output, per channel)
for k to nCh
    prevP [k] = -1
    prevO [k] = 0
endfor
for ev to nEv
    if evKind# [ev] > 0
        k = evCh# [ev]
        if prevP [k] >= 0 and evJump# [ev] = 1
            sumJumpDist += abs (evPos# [ev] - (prevP [k] + evOn# [ev] - prevO [k]))
            nJumps += 1
        endif
        prevP [k] = evPos# [ev]
        prevO [k] = evOn# [ev]
    endif
endfor
travelRate = sumJumpDist / (nCh * tGen)
# grain-selection diversity (non-silent source bins used, usage entropy)
useAll# = zero# (nBins)
nSound = 0
for ev to nEv
    if evKind# [ev] > 0
        @binOf: evPos# [ev] + evDur# [ev] / 2
        useAll# [binOf.b] = useAll# [binOf.b] + 1
        nSound += 1
    endif
endfor
binNS# = zero# (nBins)
for t to nFr
    if silent# [t] = 0
        @binOf: frT# [t]
        binNS# [binOf.b] = 1
    endif
endfor
nBinNS = sum (binNS#)
nBinUsed = 0
entU = 0
for b to nBins
    if useAll# [b] > 0
        if binNS# [b] > 0
            nBinUsed += 1
        endif
        pb = useAll# [b] / nSound
        entU -= pb * log2 (pb)
    endif
endfor
coverage = nBinUsed / max (1, nBinNS)
entUN = entU / max (1e-9, log2 (max (2, nBinNS)))
# inter-channel state agreement and position spread over the lanes
nPair = 0
nAgree = 0
sumPosSp = 0
for ti to nTk
    for k to nCh - 1
        for l from k + 1 to nCh
            sk = laneState## [k, ti]
            sl = laneState## [l, ti]
            if sk > 0 and sl > 0 and sk < nS and sl < nS
                nPair += 1
                if sk = sl
                    nAgree += 1
                endif
                sumPosSp += abs (lanePos## [k, ti] - lanePos## [l, ti])
            endif
        endfor
    endfor
endfor
agreeRate = nAgree / max (1, nPair)
posSpread = sumPosSp / max (1, nPair)
# chance agreement of two independent draws from the source occupancy
chanceAgree = 0
for s to nK
    chanceAgree += (occ# [s] / max (1e-9, 1 - occ# [nS])) ^ 2
endfor
# rendered Sound: per-channel RMS and DC, activity
selectObject: outID
for k to nCh
    selectObject: outID
    oneCh = Extract one channel: k
    dcK [k] = Get mean: 1, 0, 0
    rmsK [k] = Get root-mean-square: 0, 0
    removeObject: oneCh
endfor
# output silence where the source is silent (Elaboration test aid)
measTime = stopwatch

# ============================================================
# REPORT
# ============================================================
writeInfoLine: "Generative Temporal Polyphony v0.1 — ", soundName$
appendInfoLine: "Praat ", praatVersion$, "   seed ", random_seed, "   preset ", presetName$ [preset]
appendInfoLine: ""
appendInfoLine: "INPUT     ", nChIn, " ch, ", fs, " Hz, ", nIn, " samples (", fixed$ (durIn, 3), " s); ", analysisNote$
appendInfoLine: "OUTPUT    ", nCh, " ch, ", fs, " Hz, ", nOut, " samples (", fixed$ (durOut, 3), " s) = round(", fixed$ (expansion_factor, 3), " x ", nIn, ")"
appendInfoLine: "          generated part ", fixed$ (tGen, 3), " s + terminal decay ", fixed$ (decayEff, 3), " s (source tail ", fixed$ (termTail, 3), " s)"
appendInfoLine: ""
appendInfoLine: "ANALYSIS  ", nFr, " frames, hop ", fixed$ (h * 1000, 2), " ms; silent frames ", nSil, " (", fixed$ (100 * nSil / nFr, 1), " %)"
appendInfoLine: "STATES    ", nK, " acoustic + silence; k-means++ converged after ", kmIter, " iterations"
if statesNote$ <> ""
    appendInfoLine: "          ", statesNote$
endif
stLine$ = "          occupancy:"
for s to nS
    stLine$ = stLine$ + " " + string$ (s) + "=" + fixed$ (100 * occ# [s], 1) + "%"
endfor
appendInfoLine: stLine$, "  (", nS, " = silence)"
appendInfoLine: "ANCHORS   ", nA, " (", anchName$ [anchor_mode], "), interval ", fixed$ (anchor_interval, 2), " s; distribution ", distName$ [anchor_distribution]
appendInfoLine: "TIME      ", expName$ [expansion_strategy], " allocation of ", fixed$ (extra, 3), " s added time over ", nSeg, " bridges"
minR = 1e9
maxR = 0
for m to nSeg
    rr = segOut [m] / max (1e-9, segDur [m])
    minR = min (minR, rr)
    maxR = max (maxR, rr)
endfor
appendInfoLine: "          local expansion per bridge: ", fixed$ (minR, 2), " .. ", fixed$ (maxR, 2), " x"
appendInfoLine: "GENERATION ", stratName$ [generative_strategy], " | ", modeName$ [relationship_mode], " | coupling ", fixed$ (coupling, 2), " | ", topoName$ [topology], " | grains ", scaleName$ [grain_scale], ", overlap ", fixed$ (overlap, 2), ", density ", fixed$ (density, 2)
appendInfoLine: "          decisions ", nDecisions, " (rests ", nRests, "), events ", nEv, ", rendered grains ", nRendered, " in ", nRuns, " runs"
appendInfoLine: "          endpoint conditioning ", use_endpoint_conditioning, "; fallbacks ", nFallback
appendInfoLine: "          anchor decisions ", nAnchorDec, ": anchor state reached in all (forced at the anchor); entries with P(prev, anchor) < 0.01: ", nAnchorImplaus, "; mean log10 P ", fixed$ (sumAnchorLogP / max (1, nAnchorDec), 3)
appendInfoLine: ""
appendInfoLine: "MEASURES (distinct quantities)"
appendInfoLine: "  state novelty        ", fixed$ (meanSurp, 3), " bits/decision (source entropy rate at lag ", dLag, " frames: ", fixed$ (srcH, 3), " bits)"
appendInfoLine: "  source travel        ", fixed$ (travelRate, 3), " s of source jumped per s of output per channel (", nJumps, " jumps)"
appendInfoLine: "  grain diversity      ", fixed$ (100 * coverage, 1), " % of non-silent 50-ms source bins used; usage entropy ", fixed$ (entUN, 3)
appendInfoLine: "  trajectory departure mean ", fixed$ (meanDep, 3), " s, max ", fixed$ (maxDep, 3), " s from the expected source position"
appendInfoLine: "  inter-channel        state agreement ", fixed$ (agreeRate, 3), " (independent-draw baseline ", fixed$ (chanceAgree, 3), "), mean position spread ", fixed$ (posSpread, 3), " s"
appendInfoLine: "LEVEL     peak before gain ", fixed$ (peakOut, 4), ", shared gain ", fixed$ (20 * log10 (gainOut), 2), " dB, final peak ", fixed$ (20 * log10 (max (1e-12, peakFinal)), 2), " dBFS; max OLA weight ", fixed$ (maxW, 3), "; truncated tails ", nTrunc
dcLine$ = "          per-channel RMS / DC:"
for k to nCh
    dcLine$ = dcLine$ + " " + string$ (k) + ":" + fixed$ (20 * log10 (max (1e-12, rmsK [k])), 1) + "dB/" + fixed$ (dcK [k], 5)
endfor
appendInfoLine: dcLine$
appendInfoLine: "TIMING    generation ", fixed$ (genTime, 2), " s, rendering ", fixed$ (renderTime, 2), " s, measures ", fixed$ (measTime, 2), " s"
appendInfoLine: ""
appendInfoLine: "No listening evaluation is implied by these figures."

# ============================================================
# VISUALIZATION — Generative Temporal Trajectory Map
# ============================================================
if visualization = 1
    @drawMap
endif

# ---- cleanup ----
for c to nChIn
    removeObject: srcCh [c]
endfor
removeObject: anaID
if random_seed <> 0
    random_initializeSafelyAndUnpredictably ()
endif
selectObject: outID
if play_result
    Play
endif

procedure stateColour: .s
    if .s = nS
        .c$ = "{0.80, 0.80, 0.80}"
    else
        .k = ((.s - 1) mod 12) + 1
        .c$ = stPal$ [.k]
    endif
endproc

procedure drawMap
    stPal$ [1] = "{0.15, 0.25, 0.55}"
    stPal$ [2] = "{0.20, 0.45, 0.80}"
    stPal$ [3] = "{0.20, 0.65, 0.75}"
    stPal$ [4] = "{0.25, 0.65, 0.35}"
    stPal$ [5] = "{0.55, 0.70, 0.20}"
    stPal$ [6] = "{0.90, 0.75, 0.15}"
    stPal$ [7] = "{0.95, 0.55, 0.15}"
    stPal$ [8] = "{0.85, 0.30, 0.20}"
    stPal$ [9] = "{0.75, 0.25, 0.50}"
    stPal$ [10] = "{0.55, 0.30, 0.70}"
    stPal$ [11] = "{0.45, 0.35, 0.25}"
    stPal$ [12] = "{0.35, 0.35, 0.35}"
    chPal$ [1] = "{0.85, 0.25, 0.20}"
    chPal$ [2] = "{0.20, 0.40, 0.80}"
    chPal$ [3] = "{0.20, 0.60, 0.30}"
    chPal$ [4] = "{0.85, 0.55, 0.10}"
    chPal$ [5] = "{0.55, 0.25, 0.65}"
    chPal$ [6] = "{0.15, 0.60, 0.65}"
    chPal$ [7] = "{0.60, 0.45, 0.25}"
    chPal$ [8] = "{0.85, 0.35, 0.60}"
    soundLabel$ = replace$ (soundName$, "_", "\_ ", 0)
    soundLabel$ = replace$ (soundLabel$, "#", "\# ", 0)
    soundLabel$ = replace$ (soundLabel$, "%", "\% ", 0)
    soundLabel$ = replace$ (soundLabel$, "^", "\^ ", 0)
    Erase all
    Select outer viewport: 0, 8, 0, 11.2
    # ---- title ----
    Select inner viewport: 0.6, 7.7, 0.05, 0.5
    Axes: 0, 1, 0, 1
    Font size: 13
    Colour: "Black"
    Text: 0.5, "centre", 0.65, "half", "##Generative Temporal Trajectory Map##"
    Font size: 7
    Text: 0.5, "centre", 0.15, "half", soundLabel$ + " — " + presetName$ [preset] + " — " + string$ (nCh) + " channels, x" + fixed$ (expansion_factor, 2) + ", " + stratName$ [generative_strategy] + ", " + modeName$ [relationship_mode] + ", coupling " + fixed$ (coupling, 2)

    # ---- A: source states, energy, anchors ----
    Select inner viewport: 0.6, 7.7, 0.85, 2.05
    Axes: 0, durIn, 0, 1
    runS = stateOf# [1]
    runT0 = 0
    for t from 2 to nFr + 1
        if t > nFr
            sNow = -1
        else
            sNow = stateOf# [t]
        endif
        if sNow <> runS
            if t > nFr
                tEndR = durIn
            else
                tEndR = frT# [t] - h / 2
            endif
            @stateColour: runS
            Paint rectangle: stateColour.c$, runT0, tEndR, 0, 0.22
            runS = sNow
            runT0 = tEndR
        endif
    endfor
    Colour: "{0.20, 0.20, 0.20}"
    Line width: 1
    step = max (1, floor (nFr / 1500))
    for t from 1 + step to nFr
        if (t - 1) mod step = 0
            Draw line: frT# [t - step], 0.25 + 0.72 * loudN# [t - step], frT# [t], 0.25 + 0.72 * loudN# [t]
        endif
    endfor
    Colour: "{0.85, 0.15, 0.15}"
    Dashed line
    for m to nA
        Draw line: anchSrc [m], 0, anchSrc [m], 1
    endfor
    Solid line
    Colour: "Black"
    Font size: 6
    Marks bottom every: 1, (if durIn > 20 then 5 else 1 fi), "yes", "yes", "no"
    Text left: "no", "state / energy"
    Draw inner box
    Select inner viewport: 0.6, 7.7, 0.85, 2.05
    Font size: 7
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 1.07, "bottom", "##A  Source: acoustic states (strip), energy (line), structural anchors (red)##"

    # ---- B: transition matrix ----
    Select inner viewport: 0.6, 2.6, 2.55, 4.4
    Axes: 0, nS, 0, nS
    lpMin = 1e9
    lpMax = -1e9
    for i to nS
        for j to nS
            if occ# [i] > 0
                lp = log10 (pRaw## [i, j] + 1e-4)
                lpMin = min (lpMin, lp)
                lpMax = max (lpMax, lp)
            endif
        endfor
    endfor
    for i to nS
        for j to nS
            if occ# [i] > 0
                lp = log10 (pRaw## [i, j] + 1e-4)
                gv = 1 - 0.92 * (lp - lpMin) / max (1e-9, lpMax - lpMin)
            else
                gv = 1
            endif
            Paint rectangle: "{" + fixed$ (gv, 3) + ", " + fixed$ (gv, 3) + ", " + fixed$ (gv, 3) + "}", j - 1, j, nS - i, nS - i + 1
        endfor
    endfor
    for s to nS
        @stateColour: s
        Paint rectangle: stateColour.c$, -0.45, -0.1, nS - s, nS - s + 1
    endfor
    Colour: "Black"
    Font size: 6
    Text bottom: "no", "to state (" + string$ (nS) + " = silence)"
    Text left: "no", "from state"
    Draw inner box
    Select inner viewport: 0.6, 2.6, 2.55, 4.4
    Font size: 7
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 1.07, "bottom", "##B  Transitions (log)##"

    # ---- C: expansion allocation (source time -> output time) ----
    Select inner viewport: 3.1, 7.7, 2.55, 4.4
    Axes: 0, durOut, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", tGen, durOut, 0, 1
    Colour: "{0.45, 0.45, 0.45}"
    Draw line: 0, 0.85, durIn, 0.85
    Draw line: 0, 0.15, durOut, 0.15
    for m to nA
        Colour: "{0.85, 0.15, 0.15}"
        Draw line: anchSrc [m], 0.85, anchOut [m], 0.15
    endfor
    Draw line: durIn, 0.85, durOut, 0.15
    for m to nSeg
        rr = segOut [m] / max (1e-9, segDur [m])
        gv = max (0.15, min (0.9, 1 - (rr - 1) / max (1e-9, maxR - 1 + 1e-9) * 0.75))
        Paint rectangle: "{" + fixed$ (gv, 3) + ", " + fixed$ (gv, 3) + ", 0.95}", anchOut [m], anchOut [m + 1], 0.02, 0.12
    endfor
    Colour: "Black"
    Font size: 6
    Text: 0, "left", 0.93, "half", "source 0 .. " + fixed$ (durIn, 2) + " s"
    Text: 0, "left", 0.24, "half", "output 0 .. " + fixed$ (durOut, 2) + " s (grey = terminal decay)"
    Marks bottom every: 1, (if durOut > 60 then 20 else if durOut > 20 then 5 else 1 fi fi), "yes", "yes", "no"
    Draw inner box
    Select inner viewport: 3.1, 7.7, 2.55, 4.4
    Font size: 7
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 1.07, "bottom", "##C  Allocation of added time (" + expName$ [expansion_strategy] + ")##"

    # ---- D: trajectory map ----
    Select inner viewport: 0.6, 7.7, 4.9, 8.0
    Axes: 0, durOut, 0, durIn
    Paint rectangle: "{0.94, 0.94, 0.94}", tGen, durOut, 0, durIn
    Colour: "{0.70, 0.70, 0.70}"
    Line width: 2
    for m to nSeg
        Draw line: anchOut [m], anchSrc [m], anchOut [m + 1], anchSrc [m + 1]
    endfor
    Line width: 1
    nDrawable = 0
    for ev to nEv
        if evKind# [ev] > 0
            nDrawable += 1
        endif
    endfor
    stride = max (1, ceiling (nDrawable / 9000))
    cnt = 0
    for ev to nEv
        if evKind# [ev] > 0
            cnt += 1
            if (cnt - 1) mod stride = 0
                k = evCh# [ev]
                Colour: chPal$ [k]
                if evRev# [ev] = 1
                    Draw line: evOn# [ev], evPos# [ev] + evDur# [ev], evOn# [ev] + evDur# [ev], evPos# [ev]
                else
                    Draw line: evOn# [ev], evPos# [ev], evOn# [ev] + evDur# [ev], evPos# [ev] + evDur# [ev] * evRate# [ev]
                endif
            endif
        endif
    endfor
    Colour: "{0.85, 0.15, 0.15}"
    for m to nA
        Paint circle: "{0.85, 0.15, 0.15}", anchOut [m], anchSrc [m], durOut / 400
    endfor
    Colour: "Black"
    Font size: 6
    Marks bottom every: 1, (if durOut > 60 then 20 else if durOut > 20 then 5 else 1 fi fi), "yes", "yes", "no"
    Marks left every: 1, (if durIn > 20 then 5 else 1 fi), "yes", "yes", "no"
    Text left: "yes", "source position (s)"
    Draw inner box
    Select inner viewport: 0.6, 7.7, 4.9, 8.0
    Font size: 7
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 1.07, "bottom", "##D  Trajectory map: every rendered grain (output time vs source position), expected trajectory (grey), anchors (red)##"
    for k to nCh
        Colour: chPal$ [k]
        Text: durOut * (0.01 + 0.06 * (k - 1)), "left", durIn * 0.96, "half", "ch" + string$ (k)
    endfor
    Colour: "Black"

    # ---- E: channel state lanes ----
    Select inner viewport: 0.6, 7.7, 8.4, 9.75
    Axes: 0, durOut, 0, nCh
    for k to nCh
        runS = laneState## [k, 1]
        runT0 = 0
        for ti from 2 to nTk + 1
            if ti > nTk
                sNow = -1
            else
                sNow = laneState## [k, ti]
            endif
            if sNow <> runS
                tEndR = min (tGen, (ti - 1) * h)
                if runS > 0
                    @stateColour: runS
                    Paint rectangle: stateColour.c$, runT0, tEndR, nCh - k + 0.1, nCh - k + 0.9
                endif
                runS = sNow
                runT0 = tEndR
            endif
        endfor
        Colour: chPal$ [k]
        Text: 0, "right", nCh - k + 0.5, "half", "ch" + string$ (k) + " "
    endfor
    Colour: "{0.85, 0.15, 0.15}"
    Dashed line
    for m to nA
        Draw line: anchOut [m], 0, anchOut [m], nCh
    endfor
    Solid line
    Colour: "Black"
    Font size: 6
    Marks bottom every: 1, (if durOut > 60 then 20 else if durOut > 20 then 5 else 1 fi fi), "yes", "yes", "no"
    Text bottom: "yes", "output time (s)"
    Draw inner box
    Select inner viewport: 0.6, 7.7, 8.4, 9.75
    Font size: 7
    Axes: 0, 1, 0, 1
    Text: 0.5, "centre", 1.07, "bottom", "##E  Channel state lanes (colour = state, grey = silence state, blank = rest)##"

    # ---- summary ----
    Select inner viewport: 0.6, 7.7, 10.15, 11.1
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Font size: 7
    Text: 0.01, "left", 0.86, "half", "##Measured##   output " + string$ (nOut) + " samples (" + fixed$ (durOut, 3) + " s); " + string$ (nA) + " anchors (" + anchName$ [anchor_mode] + ", " + distName$ [anchor_distribution] + "); " + string$ (nK) + " states + silence; topology " + topoName$ [topology]
    Text: 0.01, "left", 0.66, "half", "state novelty " + fixed$ (meanSurp, 2) + " bits/decision (source " + fixed$ (srcH, 2) + ");  source travel " + fixed$ (travelRate, 3) + " s/s;  bins used " + fixed$ (100 * coverage, 1) + " \% ;  departure " + fixed$ (meanDep, 2) + " s"
    Text: 0.01, "left", 0.46, "half", "state agreement " + fixed$ (agreeRate, 3) + " (independent baseline " + fixed$ (chanceAgree, 3) + ");  position spread " + fixed$ (posSpread, 2) + " s;  decisions " + string$ (nDecisions) + ", rests " + string$ (nRests) + ", fallbacks " + string$ (nFallback)
    Text: 0.01, "left", 0.26, "half", "anchor entries P < 0.01: " + string$ (nAnchorImplaus) + " / " + string$ (nAnchorDec) + ";  shared gain " + fixed$ (20 * log10 (gainOut), 2) + " dB;  final peak " + fixed$ (20 * log10 (max (1e-12, peakFinal)), 2) + " dBFS;  seed " + string$ (random_seed)
    Draw inner box
    Select outer viewport: 0, 8, 0, 11.2
endproc
