# ============================================================
# Praat AudioTools - Perceptual_Graph.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 4.0 (2027)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Perceptual Graph Explorer - treats sound as a temporal graph
#   where time frames are projected into a 3D perceptual space
#   (Energy, Stability, Brightness). Clusters similar textures
#   and separates them into independent audio streams.
#   Since v4.0 the graph can also compose: it learns how the source moves
#   between its sonic identities and builds new successions from them.
#
# Features v3.0:
#   - 3D Isometric scatter plot
#   - 3D cluster bounding-box visualization
#   - Cluster transition matrix
#   - Fixed audio scaling for all clusters
#   - Enhanced cluster colors
#
# Features v4.0 (relational composition):
#   - Event-level representation of the source (variable durations)
#   - Event-level transition graph, separate from acoustic distances
#   - Five compositional modes, structural and musical memory,
#     formal trajectories, five realization strategies
#   - Recomposition from continuous intervals of the original Sound
#
# Changelog v4.0 (2027):
#   - NEW: compositional extension. The graph found by the analysis can
#     now generate new structures from the relations between sonic
#     identities. The sounds themselves are not transformed.
#     Original Behaviour remains the default: analysis, cluster Sounds,
#     names, playback, selection and picture are those of v3.3.
#   - THREE LAYERS. Identity: the k-means families. Syntax: the sequence
#     of families. Realization: the source event chosen for each family.
#   - EVENTS. Equal consecutive frame labels are joined into events whose
#     limits lie midway between frame centres, on exact samples, from the
#     true beginning to the true end of the Sound. Optional stabilization
#     (majority vote) and minimum duration (short events join the
#     acoustically nearest neighbour). Frame labels are not modified, and
#     no family is lost in the process.
#   - TWO MATRICES. The frame-level matrix is unchanged. The event-level
#     matrix has no self-transitions: durations are described separately.
#     This is semi-Markov in spirit, not a hidden semi-Markov model.
#   - SYNTAX. P_effective = memory * P_source + (1 - memory) * P_mode.
#     P_mode: Structural Memory = uniform over the open destinations;
#     Structural Deviation = inverse of the learned probability;
#     Attraction = uniform plus a pull towards the attractor that grows
#     with the length of the excursion; Migration = near families, drawn
#     towards a moving horizon (the least visited family);
#     Contrast = distant families, with damping of A-B-A oscillation.
#   - MUSICAL MEMORY of the new composition (depth, event avoidance,
#     family avoidance, revisit preference) shapes P_mode and the choice
#     of events. It does not touch P_source, so at memory 1 the family
#     order follows the learned syntax alone.
#   - FORMAL TRAJECTORIES change the structural memory with the elapsed
#     composition time. They move between Structural_memory and
#     Second_structural_memory; the higher value is always the
#     source-syntax pole. Stationary uses Structural_memory alone.
#   - AUDIO. Whole events are copied from the original Sound into one
#     preallocated buffer, sample for sample, with short equal-power
#     crossfades centred on the junctions. At most one global gain.
#   - Random_seed controls clustering and composition. With seed 0 a
#     composition draws its own seed and reports it.
#   - FORM: seven fields appended after the existing ones. The remaining
#     settings are in two dialogs (Edit_composition_settings).
#   - FIX: analysis and extraction assumed that the Sound starts at time
#     0. A Sound with another starting time was read at the wrong place.
#     Sounds that start at 0 give the same result as v3.3.
#
# Changelog v3.3 (2026):
#   - VISUALIZATION STANDARDIZATION ONLY; feature extraction,
#     normalization, k-means clustering, transition analysis and
#     cluster-audio synthesis are unchanged.
#   - Adopted the Praat AudioTools 8-inch page/grid convention with
#     explicit 0.60/3.85 and 4.45/7.70 two-column inner viewports.
#   - Standardized title/subtitle hierarchy, neutral panel colours,
#     reference lines, font sizes and numeric colour formatting.
#   - Added dynamic vertical layout for cluster waveforms so the page
#     grows with the number of generated layers instead of compressing.
#   - Rebuilt the legend and added a suite-standard three-line summary.
#   - Escaped underscores in drawn source/cluster names.
#   - Restores the full-page viewport at the end so Picture export and
#     clipboard operations capture the complete visualization.
#
# Changelog v3.2 (2026):
#   - FIX (audible): montage fragments were full-length Hanning
#     windows placed with only Overlap_time_ms (5 ms) of overlap --
#     at every junction BOTH windows are near zero, stamping a deep
#     ~22 Hz amplitude dip across the whole montage (v3.0's
#     Concatenate path had the same double-taper flaw; v3.1 was
#     faithfully equivalent to it). v3.2 places fragments at fixed
#     50% Hann overlap-add, avoiding the old double-taper junction
#     dip. When the analysis hop is also half the window, contiguous
#     same-cluster frames retain matching source spacing; other hop
#     settings are intentionally remapped to the fixed 50% montage
#     spacing. Each cluster montage duration therefore follows the
#     number of assigned frames rather than preserving source time.
#     Overlap_time_ms is deprecated (kept in the form for argument
#     compatibility; ignored, with an info note).
#   - FIX: the analysis grid started at t = step, skipping the
#     first frame of audio entirely; it now starts at t = 0.
#   - FIX: the info header erased itself (three consecutive
#     writeInfoLine calls -- each clears the Info window).
#   - FIX: the final "select all created sounds" ran BEFORE the
#     per-sound info loop, whose selectObject clobbered it -- the
#     script always ended with only the last cluster selected. The
#     multi-selection now happens last.
#   - VIZ: title strip uses an explicit inner viewport (the
#     outer-only form let font margins compress the mapping and
#     collide the two text lines).
#
# Changelog v3.1 (2026):
#   - PORTABILITY: The k-means convergence loop terminated early
#     by mutating its own iteration counter (iteration =
#     max_iterations) at line 361. v3.1 uses the standard "converged"
#     flag pattern that wraps the loop body — same behavior, no
#     loop-var mutation. Fragile across Praat versions.
#   - SPEED: Replaced Concatenate-in-loop cluster audio synthesis
#     with pre-allocated buffer + Formula (part) overlap-add.
#     v3.0's Concatenate-with-overlap inside the per-cluster loop
#     was O(N^2): each iteration rebuilt the entire growing buffer.
#     v3.1 pre-computes the total duration, allocates a zero-filled
#     Sound, then writes each Hanning-windowed fragment via a
#     Formula (part) at its calculated offset. Mathematically
#     equivalent (same Hanning OLA), much faster on long inputs.
#     For 200+ frames per cluster, runtime drops from O(N^2 * L)
#     to O(N * L) where L is window length.
#   - CLEANUP: Removed an unused whole-input Spectrum allocation
#     (was created and immediately removed without being read,
#     dead code from a previous version).
# ============================================================

form Perceptual Graph Explorer v4.0
    comment Select a Sound object first
    
    comment === Preset ===
    optionmenu Preset 1
        option Custom (use settings below)
        option 2 Clusters - Basic Split
        option 3 Clusters - Detailed
        option 4 Clusters - Fine Analysis
        option 5 Clusters - Very Fine
    
    comment === Analysis Parameters ===
    positive Window_length_ms 50
    positive Step_size_ms 25
    natural Number_of_clusters 3
    
    comment === Smoothing ===
    comment (Overlap_time is deprecated since v3.2: placement is 50% Hann OLA)
    positive Overlap_time_ms 5
    
    comment === Output ===
    positive Scale_peak 0.95
    boolean Draw_visualization 1
    boolean Play_result 1
    
    comment === Composition (a preset replaces the mode and the memory) ===
    optionmenu Compositional_mode 1
        option Original Behaviour
        option Structural Memory
        option Structural Deviation
        option Attraction
        option Migration
        option Contrast
    optionmenu Compositional_preset 1
        option Custom (use settings below)
        option Remembering the Source
        option Distant Syntax
        option Morphological Migration
        option Recurring Identity
        option Dramatic Contrast
        option Departure and Return
        option Evolving Morphology
        option Fragmented Syntax
        option Extended Gestures
        option Memory and Transformation
    real Structural_memory 0.7
    positive Target_duration_s 30
    integer Random_seed 0
    optionmenu Output_mode 1
        option Original Cluster Sounds
        option Composition Only
        option Cluster Sounds + Composition
    boolean Edit_composition_settings 0
endform

# ============================================================
# Check Selection
# ============================================================
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif

originalSoundID = selected("Sound")
originalName$ = selected$("Sound")

selectObject: originalSoundID
duration = Get total duration
sr = Get sampling frequency
nch = Get number of channels
soundStart = Get start time

# ============================================================
# Apply Presets
# ============================================================
if preset = 2
    number_of_clusters = 2
    window_length_ms = 60
    step_size_ms = 30
    presetName$ = "Basic_2"
elsif preset = 3
    number_of_clusters = 3
    window_length_ms = 50
    step_size_ms = 25
    presetName$ = "Detailed_3"
elsif preset = 4
    number_of_clusters = 4
    window_length_ms = 40
    step_size_ms = 20
    presetName$ = "Fine_4"
elsif preset = 5
    number_of_clusters = 5
    window_length_ms = 35
    step_size_ms = 18
    presetName$ = "VeryFine_5"
else
    presetName$ = "Custom"
endif

# Validation that depends on the final preset/custom values.
if number_of_clusters < 2 or number_of_clusters > 8
    exitScript: "Number_of_clusters must be between 2 and 8."
endif
if scale_peak <= 0 or scale_peak > 1
    exitScript: "Scale_peak must be greater than 0 and at most 1."
endif

# Convert to seconds
window_length = window_length_ms / 1000
step_size = step_size_ms / 1000
overlap_time = overlap_time_ms / 1000

# ============================================================
# v4.0: COMPOSITION SETUP
# Nothing in this section alters the analysis. In Original Behaviour
# the only active statement is the optional random seed.
# ============================================================
compModeName$[1] = "Original_Behaviour"
compModeName$[2] = "Structural_Memory"
compModeName$[3] = "Structural_Deviation"
compModeName$[4] = "Attraction"
compModeName$[5] = "Migration"
compModeName$[6] = "Contrast"
compPresetName$[1] = "Custom"
compPresetName$[2] = "Remembering the Source"
compPresetName$[3] = "Distant Syntax"
compPresetName$[4] = "Morphological Migration"
compPresetName$[5] = "Recurring Identity"
compPresetName$[6] = "Dramatic Contrast"
compPresetName$[7] = "Departure and Return"
compPresetName$[8] = "Evolving Morphology"
compPresetName$[9] = "Fragmented Syntax"
compPresetName$[10] = "Extended Gestures"
compPresetName$[11] = "Memory and Transformation"
attractorName$[1] = "most dominant (duration)"
attractorName$[2] = "most visited (events)"
attractorName$[3] = "acoustically central"
attractorName$[4] = "acoustically distinctive"
attractorName$[5] = "manual"
durationName$[1] = "natural distribution"
durationName$[2] = "prefer short"
durationName$[3] = "prefer long"
durationName$[4] = "short to long"
durationName$[5] = "long to short"
trajectoryName$[1] = "Stationary"
trajectoryName$[2] = "Departure"
trajectoryName$[3] = "Return"
trajectoryName$[4] = "Arch"
trajectoryName$[5] = "Inverted Arch"
trajectoryName$[6] = "Cyclic"
realizationName$[1] = "Random"
realizationName$[2] = "Representative"
realizationName$[3] = "Diverse"
realizationName$[4] = "Sequential"
realizationName$[5] = "Contextual"

nNotes = 0
formMode = compositional_mode
formMemory = structural_memory
@compositionStandards
compose = if compositional_mode > 1 then 1 else 0 fi

if compose and compositional_preset > 1 and formMode > 1 and formMode <> compositional_mode
    @addNote: "The compositional preset defines its own mode; Compositional_mode in the form was ignored."
endif

# --- Optional settings dialog (pre-filled with the preset values) ---
if compose and edit_composition_settings
    repeat
        beginPause: "Composition 1/2: events, relations, memory (" + replace$(compModeName$[compositional_mode], "_", " ", 0) + ")"
            comment: "Events (0 = keep every raw event)"
            real: "Minimum_event_duration_ms", string$(minimum_event_duration_ms)
            real: "Temporal_stabilization_ms", string$(temporal_stabilization_ms)
            comment: "Syntax: 1 = learned from the source, 0 = principle of the mode"
            real: "Structural_memory", string$(structural_memory)
            boolean: "Allow_unobserved_transitions", allow_unobserved_transitions
            if compositional_mode = 4
                real: "Attraction_strength", string$(attraction_strength)
                optionmenu: "Attractor", attractor
                    option: "Most dominant (duration)"
                    option: "Most visited (events)"
                    option: "Acoustically central"
                    option: "Acoustically distinctive"
                    option: "Manual (cluster number below)"
                integer: "Manual_attractor_cluster", string$(manual_attractor_cluster)
            endif
            comment: "Musical memory of the new composition (0 to 1; depth in events)"
            integer: "Memory_depth", string$(memory_depth)
            real: "Event_repetition_avoidance", string$(event_repetition_avoidance)
            real: "Family_repetition_avoidance", string$(family_repetition_avoidance)
            real: "Revisit_preference", string$(revisit_preference)
        compClicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if compClicked = 1
            exitScript: "Cancelled."
        elsif compClicked = 2
            @compositionStandards
        endif
    until compClicked <> 2
    repeat
        beginPause: "Composition 2/2: time, realization, output"
            optionmenu: "Formal_trajectory", formal_trajectory
                option: "Stationary"
                option: "Departure (from the source syntax)"
                option: "Return (to the source syntax)"
                option: "Arch (departure, then return)"
                option: "Inverted Arch"
                option: "Cyclic"
            comment: "Trajectories move between Structural_memory and this value (Stationary ignores it)"
            real: "Second_structural_memory", string$(second_structural_memory)
            natural: "Cycles_if_cyclic", string$(cycles_if_cyclic)
            optionmenu: "Duration_strategy", duration_strategy
                option: "Natural duration distribution"
                option: "Prefer short events"
                option: "Prefer long events"
                option: "Gradual: short to long"
                option: "Gradual: long to short"
            optionmenu: "Realization_strategy", realization_strategy
                option: "Random Exemplars"
                option: "Representative Exemplars"
                option: "Diverse Exemplars"
                option: "Sequential Exemplars"
                option: "Contextual Exemplars"
            real: "Crossfade_ms", string$(crossfade_ms)
            boolean: "Preserve_original_dynamics", preserve_original_dynamics
            optionmenu: "Compositional_picture", compositional_picture
                option: "Analysis and composition"
                option: "Composition only"
                option: "Analysis only"
            boolean: "Keep_tables", keep_tables
        compClicked = endPause: "Cancel", "Standards", "Compose", 3, 1
        if compClicked = 1
            exitScript: "Cancelled."
        elsif compClicked = 2
            @compositionStandardsPage2
        endif
    until compClicked <> 2
endif

# --- Output routing ---
makeClusterSounds = 1
if compose
    if output_mode = 1
        @addNote: "Output_mode was Original Cluster Sounds while a compositional mode was active: both the cluster sounds and the composition were made."
    elsif output_mode = 2
        makeClusterSounds = 0
    endif
endif
montageClusters = if makeClusterSounds then number_of_clusters else 0 fi

# --- Validation of the compositional parameters ---
if random_seed < 0
    exitScript: "Random_seed must be 0 (non-deterministic) or a positive integer."
endif
if compose
    if target_duration_s > 3600
        exitScript: "Target_duration_s must be at most 3600 s."
    endif
    if step_size * sr < 8
        exitScript: "Step_size_ms is too small for event analysis (at least 8 samples are needed)."
    endif
    @clampParameter: "Structural_memory", structural_memory, 0, 1
    structural_memory = clampParameter.v
    @clampParameter: "Second_structural_memory", second_structural_memory, 0, 1
    second_structural_memory = clampParameter.v
    @clampParameter: "Attraction_strength", attraction_strength, 0, 1
    attraction_strength = clampParameter.v
    @clampParameter: "Event_repetition_avoidance", event_repetition_avoidance, 0, 1
    event_repetition_avoidance = clampParameter.v
    @clampParameter: "Family_repetition_avoidance", family_repetition_avoidance, 0, 1
    family_repetition_avoidance = clampParameter.v
    @clampParameter: "Revisit_preference", revisit_preference, 0, 1
    revisit_preference = clampParameter.v
    @clampParameter: "Memory_depth", memory_depth, 0, 100
    memory_depth = clampParameter.v
    @clampParameter: "Minimum_event_duration_ms", minimum_event_duration_ms, 0, 60000
    minimum_event_duration_ms = clampParameter.v
    @clampParameter: "Temporal_stabilization_ms", temporal_stabilization_ms, 0, 5000
    temporal_stabilization_ms = clampParameter.v
    @clampParameter: "Crossfade_ms", crossfade_ms, 0, 1000
    crossfade_ms = clampParameter.v
endif

# --- Random seed: one seed for clustering initialization AND composition.
# In compositional modes, seed 0 draws a fresh seed and reports it, so a
# result that turns out to be worth keeping can be generated again.
usedSeed = random_seed
if compose and random_seed = 0
    usedSeed = randomInteger(1, 999999)
endif
if usedSeed > 0
    random_initializeWithSeedUnsafelyButPredictably(usedSeed)
endif
if compose
    compTimer = stopwatch
endif

# Define cluster colors (up to 8 clusters)
clusterColor$[1] = "{0.85, 0.35, 0.35}"
clusterColor$[2] = "{0.35, 0.55, 0.85}"
clusterColor$[3] = "{0.35, 0.75, 0.45}"
clusterColor$[4] = "{0.85, 0.65, 0.25}"
clusterColor$[5] = "{0.65, 0.35, 0.75}"
clusterColor$[6] = "{0.25, 0.75, 0.75}"
clusterColor$[7] = "{0.75, 0.55, 0.65}"
clusterColor$[8] = "{0.55, 0.65, 0.45}"

# Lighter versions for fills
clusterColorLight$[1] = "{0.95, 0.75, 0.75}"
clusterColorLight$[2] = "{0.75, 0.85, 0.95}"
clusterColorLight$[3] = "{0.75, 0.92, 0.8}"
clusterColorLight$[4] = "{0.95, 0.88, 0.7}"
clusterColorLight$[5] = "{0.88, 0.75, 0.92}"
clusterColorLight$[6] = "{0.7, 0.92, 0.92}"
clusterColorLight$[7] = "{0.92, 0.82, 0.88}"
clusterColorLight$[8] = "{0.82, 0.88, 0.78}"

clearinfo
writeInfoLine: "=============================================="
appendInfoLine: "  PERCEPTUAL GRAPH EXPLORER v4.0"
appendInfoLine: "=============================================="
appendInfoLine: ""
appendInfoLine: "Source: ", originalName$, " (", fixed$(duration, 2), " s)"
appendInfoLine: "Preset: ", presetName$
appendInfoLine: ""
appendInfoLine: "STEP 1: Extracting Feature Nodes..."

# ============================================================
# STEP 1: MULTI-DIMENSIONAL FEATURE EXTRACTION
# ============================================================

# 1. Dimension A: ENERGY (Intensity)
selectObject: originalSoundID
To Intensity: 100, 0, "yes"
intensityID = selected("Intensity")

# 2. Dimension B: STABILITY (Harmonicity)
selectObject: originalSoundID
To Harmonicity (cc): 0.01, 75, 0.1, 1.0
harmonicityID = selected("Harmonicity")

# v3.1: removed unused whole-input Spectrum allocation.
# v3.0 created a Spectrum here but never read from it before
# removing — dead code from a previous version. Per-frame
# spectral centroid is computed below via per-frame Extract +
# To Spectrum + Get centre of gravity.

# Prepare Data Table
# v3.2: grid starts at t = 0 (the old i*step grid skipped the
# first frame of audio entirely)
numFrames = floor((duration - window_length) / step_size) + 1
if numFrames < number_of_clusters
    removeObject: intensityID, harmonicityID
    exitScript: "Audio too short for ", number_of_clusters, " clusters. Reduce clusters or use longer audio."
endif

Create Table with column names: "nodes", numFrames, "time energy stability brightness cluster"
tableID = selected("Table")

# 4. Populate Nodes
for i from 1 to numFrames
    t = soundStart + (i - 1) * step_size
    t_center = t + window_length / 2
    
    # --- Get Energy ---
    selectObject: intensityID
    en = Get value at time: t_center, "cubic"
    if en = undefined
        en = 50
    endif
    
    # --- Get Stability ---
    selectObject: harmonicityID
    stab = Get value at time: t_center, "cubic"
    if stab = undefined
        stab = 0
    endif
    
    # --- Get Brightness (Spectral Centroid) ---
    selectObject: originalSoundID
    Extract part: t, t + window_length, "rectangular", 1, "no"
    tempSound = selected("Sound")
    To Spectrum: "yes"
    tempSpec = selected("Spectrum")
    bright = Get centre of gravity: 2
    removeObject: tempSound, tempSpec
    
    if bright = undefined
        bright = 1000
    endif
    
    # Save to Table
    selectObject: tableID
    Set numeric value: i, "time", t
    Set numeric value: i, "energy", en
    Set numeric value: i, "stability", stab
    Set numeric value: i, "brightness", bright
endfor

removeObject: intensityID, harmonicityID

appendInfoLine: "  Extracted ", numFrames, " feature nodes"

# ============================================================
# STEP 2: NORMALIZATION
# ============================================================
appendInfoLine: ""
appendInfoLine: "STEP 2: Constructing Graph Space..."

selectObject: tableID

# Store original ranges for display
min_en_orig = Get minimum: "energy"
max_en_orig = Get maximum: "energy"
min_st_orig = Get minimum: "stability"
max_st_orig = Get maximum: "stability"
min_br_orig = Get minimum: "brightness"
max_br_orig = Get maximum: "brightness"

# Normalize Energy
min_en = min_en_orig
max_en = max_en_orig
if max_en > min_en
    Formula: "energy", "(self - min_en) / (max_en - min_en)"
else
    Formula: "energy", "0.5"
endif

# Normalize Stability
min_st = min_st_orig
max_st = max_st_orig
if max_st > min_st
    Formula: "stability", "(self - min_st) / (max_st - min_st)"
else
    Formula: "stability", "0.5"
endif

# Normalize Brightness
min_br = min_br_orig
max_br = max_br_orig
if max_br > min_br
    Formula: "brightness", "(self - min_br) / (max_br - min_br)"
else
    Formula: "brightness", "0.5"
endif

appendInfoLine: "  Energy range: ", fixed$(min_en_orig, 1), " - ", fixed$(max_en_orig, 1), " dB"
appendInfoLine: "  Stability range: ", fixed$(min_st_orig, 1), " - ", fixed$(max_st_orig, 1)
appendInfoLine: "  Brightness range: ", fixed$(min_br_orig, 0), " - ", fixed$(max_br_orig, 0), " Hz"

# ============================================================
# STEP 3: IMPROVED K-MEANS CLUSTERING
# ============================================================
appendInfoLine: ""
appendInfoLine: "STEP 3: Detecting Communities (k-means)..."

# Initialize centroids using k-means++ style
selectObject: tableID

# First centroid: random
rand_idx = randomInteger(1, numFrames)
cent_en[1] = Get value: rand_idx, "energy"
cent_st[1] = Get value: rand_idx, "stability"
cent_br[1] = Get value: rand_idx, "brightness"

# Remaining centroids: choose far from existing
for k from 2 to number_of_clusters
    maxMinDist = 0
    bestIdx = 1
    
    for i from 1 to numFrames
        selectObject: tableID
        val_e = Get value: i, "energy"
        val_s = Get value: i, "stability"
        val_b = Get value: i, "brightness"
        
        # Find distance to nearest existing centroid
        minDist = 1000
        for j from 1 to k - 1
            de = val_e - cent_en[j]
            ds = val_s - cent_st[j]
            db = val_b - cent_br[j]
            dist = sqrt(de*de + ds*ds + db*db)
            if dist < minDist
                minDist = dist
            endif
        endfor
        
        if minDist > maxMinDist
            maxMinDist = minDist
            bestIdx = i
        endif
    endfor
    
    selectObject: tableID
    cent_en[k] = Get value: bestIdx, "energy"
    cent_st[k] = Get value: bestIdx, "stability"
    cent_br[k] = Get value: bestIdx, "brightness"
endfor

# Converge with threshold
max_iterations = 30
threshold = 0.001
converged = 0

# v3.1: Replaced "iteration = max_iterations" loop-var mutation with
# the standard "converged" flag pattern. Once converged, the rest
# of the loop iterations are guarded no-ops.
for iteration from 1 to max_iterations
    if converged = 0
        # Assign points to nearest centroid
        selectObject: tableID
        for i from 1 to numFrames
            val_e = Get value: i, "energy"
            val_s = Get value: i, "stability"
            val_b = Get value: i, "brightness"
            
            min_dist = 1000
            best_k = 1
            
            for k from 1 to number_of_clusters
                de = val_e - cent_en[k]
                ds = val_s - cent_st[k]
                db = val_b - cent_br[k]
                dist = sqrt(de*de + ds*ds + db*db)
                
                if dist < min_dist
                    min_dist = dist
                    best_k = k
                endif
            endfor
            
            selectObject: tableID
            Set numeric value: i, "cluster", best_k
        endfor
        
        # Store old centroids
        for k from 1 to number_of_clusters
            old_en[k] = cent_en[k]
            old_st[k] = cent_st[k]
            old_br[k] = cent_br[k]
        endfor
        
        # Update centroids
        for k from 1 to number_of_clusters
            selectObject: tableID
            Extract rows where column (number): "cluster", "equal to", k
            tempID = selected("Table")
            nRows = Get number of rows
            
            if nRows > 0
                cent_en[k] = Get mean: "energy"
                cent_st[k] = Get mean: "stability"
                cent_br[k] = Get mean: "brightness"
            endif
            removeObject: tempID
        endfor
        
        # Check convergence
        max_shift = 0
        for k from 1 to number_of_clusters
            shift = sqrt((cent_en[k] - old_en[k])^2 + (cent_st[k] - old_st[k])^2 + (cent_br[k] - old_br[k])^2)
            if shift > max_shift
                max_shift = shift
            endif
        endfor
        
        if max_shift < threshold
            converged = 1
            appendInfoLine: "  Converged after ", iteration, " iterations"
        endif
    endif
endfor

if converged = 0
    appendInfoLine: "  Reached max iterations (", max_iterations, ")"
endif

# Final authoritative assignment using the final centroids. The regular
# k-means loop assigns before each centroid update, so this pass makes the
# stored cluster labels consistent with the centroids used downstream.
selectObject: tableID
for i from 1 to numFrames
    val_e = Get value: i, "energy"
    val_s = Get value: i, "stability"
    val_b = Get value: i, "brightness"

    min_dist = 1000
    best_k = 1
    for k from 1 to number_of_clusters
        de = val_e - cent_en[k]
        ds = val_s - cent_st[k]
        db = val_b - cent_br[k]
        dist = sqrt(de*de + ds*ds + db*db)
        if dist < min_dist
            min_dist = dist
            best_k = k
        endif
    endfor
    Set numeric value: i, "cluster", best_k
endfor

# ============================================================
# STEP 4: CLUSTER CHARACTERIZATION & BOUNDING-BOX COMPUTATION
# ============================================================
appendInfoLine: ""
appendInfoLine: "STEP 4: Characterizing Clusters..."

for k from 1 to number_of_clusters
    selectObject: tableID
    Extract rows where column (number): "cluster", "equal to", k
    clusterTable = selected("Table")
    nPoints = Get number of rows
    
    if nPoints > 0
        avg_e = Get mean: "energy"
        avg_s = Get mean: "stability"
        avg_b = Get mean: "brightness"
        
        # Get axis-aligned 3D bounding box for visualization
        hull_min_e[k] = Get minimum: "energy"
        hull_max_e[k] = Get maximum: "energy"
        hull_min_s[k] = Get minimum: "stability"
        hull_max_s[k] = Get maximum: "stability"
        hull_min_b[k] = Get minimum: "brightness"
        hull_max_b[k] = Get maximum: "brightness"
        
        # Characterize cluster
        label$ = "C" + string$(k)
        
        if avg_e > 0.66
            label$ = label$ + "_Loud"
        elsif avg_e < 0.33
            label$ = label$ + "_Quiet"
        else
            label$ = label$ + "_Mid"
        endif
        
        if avg_s > 0.66
            label$ = label$ + "_Tonal"
        elsif avg_s < 0.33
            label$ = label$ + "_Noisy"
        endif
        
        if avg_b > 0.66
            label$ = label$ + "_Bright"
        elsif avg_b < 0.33
            label$ = label$ + "_Dark"
        endif
        
        clusterLabel$[k] = label$
        clusterSize[k] = nPoints
        clusterEnergy[k] = avg_e
        clusterStability[k] = avg_s
        clusterBrightness[k] = avg_b
        
        appendInfoLine: "  ", label$, ": ", nPoints, " frames (", fixed$(nPoints / numFrames * 100, 1), "%)"
        appendInfoLine: "    E=", fixed$(avg_e, 2), " S=", fixed$(avg_s, 2), " B=", fixed$(avg_b, 2)
    else
        clusterLabel$[k] = "C" + string$(k) + "_Empty"
        clusterSize[k] = 0
        hull_min_e[k] = 0.5
        hull_max_e[k] = 0.5
        hull_min_s[k] = 0.5
        hull_max_s[k] = 0.5
        hull_min_b[k] = 0.5
        hull_max_b[k] = 0.5
    endif
    
    removeObject: clusterTable
endfor

# ============================================================
# STEP 5: CLUSTER TRANSITION MATRIX
# ============================================================
appendInfoLine: ""
appendInfoLine: "STEP 5: Computing Transition Matrix..."

# Initialize transition matrix
for i from 1 to number_of_clusters
    for j from 1 to number_of_clusters
        transitionCount[i, j] = 0
    endfor
endfor

# Count transitions
selectObject: tableID
prevCluster = Get value: 1, "cluster"

for i from 2 to numFrames
    selectObject: tableID
    currCluster = Get value: i, "cluster"
    
    transitionCount[prevCluster, currCluster] += 1
    prevCluster = currCluster
endfor

# Calculate transition probabilities and find max for display
maxTransition = 0
totalTransitions = numFrames - 1

for i from 1 to number_of_clusters
    rowSum = 0
    for j from 1 to number_of_clusters
        rowSum += transitionCount[i, j]
    endfor
    
    for j from 1 to number_of_clusters
        if rowSum > 0
            transitionProb[i, j] = transitionCount[i, j] / rowSum
        else
            transitionProb[i, j] = 0
        endif
        
        if transitionCount[i, j] > maxTransition
            maxTransition = transitionCount[i, j]
        endif
    endfor
endfor

# Display transition matrix
appendInfoLine: ""
appendInfoLine: "  Transition Matrix (probabilities):"
appendInfoLine: ""

# Header
header$ = "       "
for j from 1 to number_of_clusters
    header$ = header$ + "  C" + string$(j) + "   "
endfor
appendInfoLine: header$

for i from 1 to number_of_clusters
    row$ = "  C" + string$(i) + " "
    for j from 1 to number_of_clusters
        row$ = row$ + " " + fixed$(transitionProb[i, j], 2) + " "
    endfor
    appendInfoLine: row$
endfor

# ============================================================
# STEP 6: SMOOTH AUDIO GENERATION (FIXED SCALING)
# ============================================================
appendInfoLine: ""
if makeClusterSounds
    appendInfoLine: "STEP 6: Generating Audio Layers..."
else
    appendInfoLine: "STEP 6: Cluster sounds skipped (Composition Only)"
endif

soundsCreated = 0
for k from 1 to montageClusters
    if clusterSize[k] > 0
        selectObject: tableID
        Extract rows where column (number): "cluster", "equal to", k
        clusterTableID = selected("Table")
        nRows = Get number of rows
        
        # v3.1: pre-allocated buffer + Formula (part) OLA instead of
        # Concatenate-in-loop. v3.0's "Concatenate with overlap"
        # called inside the per-fragment loop rebuilt the entire
        # growing buffer each iteration (O(N^2)). v3.1 computes the
        # total destination length, allocates a zero-filled Sound,
        # and writes each Hanning-windowed fragment via
        # Formula (part) at its calculated offset. Mathematically
        # equivalent (same Hanning OLA) at O(N) cost.
        
        # v3.2: fragments are placed at 50% Hann overlap-add. Hann
        # Fixed 50% Hann overlap-add avoids the old double-taper
        # junction dip. Montage placement is always half a synthesis
        # window, independent of the analysis Step_size_ms. Therefore
        # source spacing is matched only when the analysis hop itself
        # equals half the window; otherwise the selected frames are
        # intentionally remapped to fixed 50% montage spacing.
        # Overlap_time_ms is deprecated and ignored.
        frag_samples = round(window_length * sr)
        step_samples = round(frag_samples / 2)
        if step_samples < 1
            step_samples = 1
        endif
        total_samples = frag_samples + (nRows - 1) * step_samples
        total_dur = total_samples / sr
        
        if nRows = 1
            # Single fragment: no concatenation needed.
            selectObject: clusterTableID
            t1 = Get value: 1, "time"
            selectObject: originalSoundID
            Extract part: t1, t1 + window_length, "Hanning", 1, "no"
            Rename: clusterLabel$[k]
            finalSound = selected("Sound")
        else
            # Pre-allocate destination at the source sample rate and
            # channel count so multichannel sources remain multichannel.
            finalSound = Create Sound from formula: clusterLabel$[k],
                ... nch, 0, total_dur, sr, "0"
            
            # Place each Hanning-windowed fragment via Formula (part).
            # Fragment r writes into samples [(r-1)*step+1 .. (r-1)*step+L].
            for r from 1 to nRows
                selectObject: clusterTableID
                t = Get value: r, "time"
                
                selectObject: originalSoundID
                Extract part: t, t + window_length, "Hanning", 1, "no"
                frag = selected("Sound")
                
                offset_samples = (r - 1) * step_samples
                offset_sec = offset_samples / sr
                # Formula reads frag at col-offset_samples
                fragStr$ = string$(frag)
                offsetStr$ = string$(offset_samples)
                
                selectObject: finalSound
                Formula (part): offset_sec, offset_sec + window_length, 1, nch,
                    ... "self + object[" + fragStr$ + ", row, col - " + offsetStr$ + "]"
                
                removeObject: frag
            endfor
            
            selectObject: finalSound
            Rename: clusterLabel$[k]
        endif
        
        # === FIX: Scale each cluster sound to target peak ===
        selectObject: finalSound
        Scale peak: scale_peak
        
        soundsCreated += 1
        createdSounds[soundsCreated] = finalSound
        createdLabels$[soundsCreated] = clusterLabel$[k]
        createdCluster[soundsCreated] = k
        
        # Get duration for info
        selectObject: finalSound
        finalDur = Get total duration
        appendInfoLine: "  ", clusterLabel$[k], ": ", fixed$(finalDur, 2), " s"
        
        removeObject: clusterTableID
    endif
endfor

# ============================================================
# v4.0 STEP 7: RELATIONAL COMPOSITION
#   Identity     clusters found by the analysis above
#   Syntax       family sequence, from the event-level graph
#   Realization  choice of an actual source event for each family
# The frame labels, the nodes Table and the frame-level matrix are only
# read here, never changed.
# ============================================================
compositionID = 0
if compose
    appendInfoLine: ""
    appendInfoLine: "STEP 7: Building the Event Graph..."

    selectObject: originalSoundID
    srcSamples = Get number of samples
    srcDx = Get sampling period
    srcX1 = Get time from sample number: 1

    # --- 7.1 Frame data (read once from the existing Table) ---
    frameE# = zero#(numFrames)
    frameS# = zero#(numFrames)
    frameB# = zero#(numFrames)
    frameLab# = zero#(numFrames)
    selectObject: tableID
    for i to numFrames
        frameE#[i] = Get value: i, "energy"
        frameS#[i] = Get value: i, "stability"
        frameB#[i] = Get value: i, "brightness"
        frameLab#[i] = Get value: i, "cluster"
    endfor
    nRawEvents = 1
    for i from 2 to numFrames
        if frameLab#[i] <> frameLab#[i - 1]
            nRawEvents = nRawEvents + 1
        endif
    endfor

    # --- 7.2 Temporal stabilization: majority vote in a centred window.
    # Ties keep the present label if it is among the winners, otherwise
    # the winner whose centroid is acoustically nearest to the frame.
    stabLab# = frameLab#
    halfWin = round(temporal_stabilization_ms / 1000 / step_size / 2)
    if halfWin > 0
        for i to numFrames
            votes# = zero#(number_of_clusters)
            for w from max(1, i - halfWin) to min(numFrames, i + halfWin)
                k = frameLab#[w]
                votes#[k] = votes#[k] + 1
            endfor
            k = frameLab#[i]
            bestVotes = votes#[k]
            bestK = k
            bestD = -1
            for k to number_of_clusters
                if votes#[k] > 0 and votes#[k] >= bestVotes and k <> frameLab#[i]
                    d = sqrt((frameE#[i] - cent_en[k]) ^ 2 + (frameS#[i] - cent_st[k]) ^ 2 + (frameB#[i] - cent_br[k]) ^ 2)
                    if votes#[k] > bestVotes or (bestK <> frameLab#[i] and d < bestD)
                        bestVotes = votes#[k]
                        bestK = k
                        bestD = d
                    endif
                endif
            endfor
            stabLab#[i] = bestK
        endfor
        # A family must not disappear: give back its longest raw run.
        for k to number_of_clusters
            stillThere = 0
            runLen = 0
            bestLen = 0
            for i to numFrames
                if stabLab#[i] = k
                    stillThere = 1
                endif
                if frameLab#[i] = k
                    runLen = runLen + 1
                    if runLen > bestLen
                        bestLen = runLen
                        bestEnd = i
                    endif
                else
                    runLen = 0
                endif
            endfor
            if stillThere = 0 and bestLen > 0
                for i from bestEnd - bestLen + 1 to bestEnd
                    stabLab#[i] = k
                endfor
            endif
        endfor
    endif

    # --- 7.3 Runs of equal labels, as a linked list ---
    runLab# = zero#(numFrames)
    runF1# = zero#(numFrames)
    runF2# = zero#(numFrames)
    runE# = zero#(numFrames)
    runS# = zero#(numFrames)
    runB# = zero#(numFrames)
    famRuns# = zero#(number_of_clusters)
    nRuns = 0
    for i to numFrames
        newRun = 1
        if i > 1
            if stabLab#[i] = stabLab#[i - 1]
                newRun = 0
            endif
        endif
        if newRun
            nRuns = nRuns + 1
            k = stabLab#[i]
            runLab#[nRuns] = k
            runF1#[nRuns] = i
            famRuns#[k] = famRuns#[k] + 1
        endif
        runF2#[nRuns] = i
        runE#[nRuns] = runE#[nRuns] + frameE#[i]
        runS#[nRuns] = runS#[nRuns] + frameS#[i]
        runB#[nRuns] = runB#[nRuns] + frameB#[i]
    endfor
    nStabilized = nRuns
    runPrev# = zero#(nRuns)
    runNext# = zero#(nRuns)
    for r to nRuns
        runPrev#[r] = r - 1
        runNext#[r] = if r < nRuns then r + 1 else 0 fi
    endfor

    # --- 7.4 Minimum event duration. Short events are absorbed, shortest
    # first. Between two events of one family they join both; otherwise
    # they go to the neighbour whose centroid is nearest to their own
    # mean descriptors. The only event of a family is never absorbed.
    minEvent = minimum_event_duration_ms / 1000
    nProtected = 0
    runHead = 1
    runsLeft = nRuns
    levels = ceiling(minEvent / step_size)
    for level to levels
        threshold = if level = levels then minEvent else min(minEvent, (level + 0.5) * step_size) fi
        r = runHead
        while r > 0
            rNext = runNext#[r]
            @frameBoundary: runF1#[r] - 1
            n1 = frameBoundary.n
            @frameBoundary: runF2#[r]
            runDur = (frameBoundary.n - n1) * srcDx
            if runDur < threshold - 1e-9 and runsLeft > 1
                k = runLab#[r]
                if famRuns#[k] <= 1
                    if level = levels
                        nProtected = nProtected + 1
                    endif
                else
                    rPrev = runPrev#[r]
                    nf = runF2#[r] - runF1#[r] + 1
                    dPrev = 1e9
                    dNext = 1e9
                    if rPrev > 0
                        c = runLab#[rPrev]
                        dPrev = (runE#[r] / nf - cent_en[c]) ^ 2 + (runS#[r] / nf - cent_st[c]) ^ 2 + (runB#[r] / nf - cent_br[c]) ^ 2
                    endif
                    if rNext > 0
                        c = runLab#[rNext]
                        dNext = (runE#[r] / nf - cent_en[c]) ^ 2 + (runS#[r] / nf - cent_st[c]) ^ 2 + (runB#[r] / nf - cent_br[c]) ^ 2
                    endif
                    famRuns#[k] = famRuns#[k] - 1
                    runsLeft = runsLeft - 1
                    if rPrev > 0 and dPrev <= dNext
                        into = rPrev
                        runF2#[into] = runF2#[r]
                        runNext#[into] = rNext
                        if rNext > 0
                            runPrev#[rNext] = into
                        endif
                    else
                        into = rNext
                        runF1#[into] = runF1#[r]
                        runPrev#[into] = rPrev
                        if rPrev > 0
                            runNext#[rPrev] = into
                        else
                            runHead = into
                        endif
                    endif
                    runE#[into] = runE#[into] + runE#[r]
                    runS#[into] = runS#[into] + runS#[r]
                    runB#[into] = runB#[into] + runB#[r]
                    # Both neighbours belong to one family: join them.
                    if rPrev > 0 and rNext > 0
                        if runLab#[rPrev] = runLab#[rNext]
                            c = runLab#[rPrev]
                            runF2#[rPrev] = runF2#[rNext]
                            # (equal labels give equal distances, so r went to rPrev)
                            runE#[rPrev] = runE#[rPrev] + runE#[rNext]
                            runS#[rPrev] = runS#[rPrev] + runS#[rNext]
                            runB#[rPrev] = runB#[rPrev] + runB#[rNext]
                            r2 = runNext#[rNext]
                            runNext#[rPrev] = r2
                            if r2 > 0
                                runPrev#[r2] = rPrev
                            endif
                            famRuns#[c] = famRuns#[c] - 1
                            runsLeft = runsLeft - 1
                            rNext = r2
                        endif
                    endif
                endif
            endif
            r = rNext
        endwhile
    endfor
    if nProtected > 0
        @addNote: string$(nProtected) + " event(s) shorter than the minimum were kept because they are the only event of their family."
    endif

    # --- 7.5 Source event inventory ---
    # Event n occupies source samples evA#[n]+1 .. evZ#[n].
    nEv = runsLeft
    evFam# = zero#(nEv)
    evF1# = zero#(nEv)
    evF2# = zero#(nEv)
    evA# = zero#(nEv)
    evZ# = zero#(nEv)
    evDur# = zero#(nEv)
    evE# = zero#(nEv)
    evS# = zero#(nEv)
    evB# = zero#(nEv)
    evDist# = zero#(nEv)
    evHeadE# = zero#(nEv)
    evHeadS# = zero#(nEv)
    evHeadB# = zero#(nEv)
    evTailE# = zero#(nEv)
    evTailS# = zero#(nEv)
    evTailB# = zero#(nEv)
    r = runHead
    for n to nEv
        k = runLab#[r]
        f1 = runF1#[r]
        f2 = runF2#[r]
        nf = f2 - f1 + 1
        evFam#[n] = k
        evF1#[n] = f1
        evF2#[n] = f2
        @frameBoundary: f1 - 1
        evA#[n] = frameBoundary.n
        @frameBoundary: f2
        evZ#[n] = frameBoundary.n
        evDur#[n] = (evZ#[n] - evA#[n]) * srcDx
        evE#[n] = runE#[r] / nf
        evS#[n] = runS#[r] / nf
        evB#[n] = runB#[r] / nf
        evDist#[n] = sqrt((evE#[n] - cent_en[k]) ^ 2 + (evS#[n] - cent_st[k]) ^ 2 + (evB#[n] - cent_br[k]) ^ 2)
        # Onset and ending descriptors: mean of up to three frames.
        ne = min(3, nf)
        for w to ne
            evHeadE#[n] = evHeadE#[n] + frameE#[f1 + w - 1] / ne
            evHeadS#[n] = evHeadS#[n] + frameS#[f1 + w - 1] / ne
            evHeadB#[n] = evHeadB#[n] + frameB#[f1 + w - 1] / ne
            evTailE#[n] = evTailE#[n] + frameE#[f2 - w + 1] / ne
            evTailS#[n] = evTailS#[n] + frameS#[f2 - w + 1] / ne
            evTailB#[n] = evTailB#[n] + frameB#[f2 - w + 1] / ne
        endfor
        r = runNext#[r]
    endfor

    # Members of each family, in chronological order.
    famN# = zero#(number_of_clusters)
    famDur# = zero#(number_of_clusters)
    famFirst# = zero#(number_of_clusters)
    for n to nEv
        k = evFam#[n]
        famN#[k] = famN#[k] + 1
        famDur#[k] = famDur#[k] + evDur#[n]
    endfor
    nAct = 0
    actFam# = zero#(number_of_clusters)
    c = 1
    for k to number_of_clusters
        famFirst#[k] = c
        c = c + famN#[k]
        if famN#[k] > 0
            nAct = nAct + 1
            actFam#[nAct] = k
        endif
    endfor
    if nAct < number_of_clusters
        @addNote: string$(number_of_clusters - nAct) + " empty cluster(s) were left out of the graph."
    endif
    member# = zero#(nEv)
    famFill# = zero#(number_of_clusters)
    for n to nEv
        k = evFam#[n]
        member#[famFirst#[k] + famFill#[k]] = n
        famFill#[k] = famFill#[k] + 1
    endfor

    # Duration distribution per family, and the duration rank (0 = the
    # shortest, 1 = the longest event of its family) of each event.
    evRank# = zero#(nEv)
    for a to nAct
        k = actFam#[a]
        nk = famN#[k]
        durs# = zero#(nk)
        meanDist = 0
        for m to nk
            n = member#[famFirst#[k] + m - 1]
            durs#[m] = evDur#[n]
            meanDist = meanDist + evDist#[n] / nk
        endfor
        quantileData# = sort#(durs#)
        famMeanDist[k] = meanDist
        famMin[k] = quantileData#[1]
        famMax[k] = quantileData#[nk]
        @quantileOf: nk, 0.25
        famQ1[k] = quantileOf.v
        @quantileOf: nk, 0.5
        famMed[k] = quantileOf.v
        @quantileOf: nk, 0.75
        famQ3[k] = quantileOf.v
        for m to nk
            n = member#[famFirst#[k] + m - 1]
            lo = 1
            hi = nk
            while lo < hi
                mid = floor((lo + hi) / 2)
                if quantileData#[mid] < evDur#[n]
                    lo = mid + 1
                else
                    hi = mid
                endif
            endwhile
            evRank#[n] = if nk > 1 then (lo - 1) / (nk - 1) else 0.5 fi
        endfor
    endfor

    # --- 7.6 The graph: two independent relations ---
    # Temporal relation: event-level transitions observed in the source.
    srcCount## = zero##(number_of_clusters, number_of_clusters)
    srcP## = zero##(number_of_clusters, number_of_clusters)
    srcRow# = zero#(number_of_clusters)
    for n from 2 to nEv
        i = evFam#[n - 1]
        j = evFam#[n]
        srcCount##[i, j] = srcCount##[i, j] + 1
        srcRow#[i] = srcRow#[i] + 1
    endfor
    # Acoustic relation: distance between centroids in feature space.
    acDist## = zero##(number_of_clusters, number_of_clusters)
    meanAc = 0
    maxAc = 0
    for i to number_of_clusters
        for j to number_of_clusters
            if srcRow#[i] > 0
                srcP##[i, j] = srcCount##[i, j] / srcRow#[i]
            endif
            acDist##[i, j] = sqrt((cent_en[i] - cent_en[j]) ^ 2 + (cent_st[i] - cent_st[j]) ^ 2 + (cent_br[i] - cent_br[j]) ^ 2)
            if famN#[i] > 0 and famN#[j] > 0 and i <> j
                meanAc = meanAc + acDist##[i, j] / (nAct * (nAct - 1))
                maxAc = max(maxAc, acDist##[i, j])
            endif
        endfor
    endfor
    if nAct > 1 and maxAc < 1e-6
        @addNote: "All family centroids coincide: acoustic distance cannot guide Migration, Contrast or the automatic attractor."
    endif
    acScale = max(meanAc, 1e-9)

    # Destinations open to the composition, and the source distribution
    # actually used (ps##): a family that was never left in the source
    # has no learned row, so it falls back to event frequency.
    open## = zero##(number_of_clusters, number_of_clusters)
    ps## = zero##(number_of_clusters, number_of_clusters)
    rareP# = zero#(number_of_clusters)
    for a to nAct
        i = actFam#[a]
        nObserved = 0
        for b to nAct
            j = actFam#[b]
            if j <> i
                if srcCount##[i, j] > 0
                    nObserved = nObserved + 1
                endif
                if srcCount##[i, j] > 0 or allow_unobserved_transitions or srcRow#[i] = 0
                    open##[i, j] = 1
                endif
                if srcRow#[i] > 0
                    ps##[i, j] = srcP##[i, j]
                else
                    ps##[i, j] = famN#[j] / (nEv - famN#[i])
                endif
            endif
        endfor
        # Rare = observed, but below an equal share of the observed exits.
        rareP#[i] = if nObserved > 0 then 1 / nObserved else 0 fi
        if srcRow#[i] = 0 and nAct > 1
            @addNote: "C" + string$(i) + " is never left in the source (dead end): event frequency replaces its learned row, and its exits count as unobserved."
        endif
    endfor
    if nAct = 1
        i = actFam#[1]
        open##[i, i] = 1
        ps##[i, i] = 1
        @addNote: "Only one family has events: there is no syntax to transform, so the composition is a succession of events of that family."
        if nEv = 1
            @addNote: "The source forms a single event: the composition can only repeat it. Try more clusters, less stabilization or a shorter minimum."
        endif
    elsif nAct = 2
        @addNote: "Only two families have events: the syntax can only alternate, so all modes and memory values give the same family order. Only the choice of events differs."
    endif

    # --- 7.7 Attractor ---
    attractorFam = 0
    nextHop# = zero#(number_of_clusters)
    if compositional_mode = 4
        if attractor = 5
            if manual_attractor_cluster >= 1 and manual_attractor_cluster <= number_of_clusters
                if famN#[manual_attractor_cluster] > 0
                    attractorFam = manual_attractor_cluster
                endif
            endif
            if attractorFam = 0
                attractor = 1
                @addNote: "The manual attractor cluster does not exist or is empty: the most dominant family was used."
            endif
        endif
        if attractorFam = 0
            bestScore = -1e9
            for a to nAct
                k = actFam#[a]
                score = famDur#[k]
                if attractor = 2
                    score = famN#[k]
                elsif attractor > 2
                    score = 0
                    for b to nAct
                        score = score + acDist##[k, actFam#[b]]
                    endfor
                    if attractor = 3
                        score = -score
                    endif
                endif
                if score > bestScore + 1e-12
                    bestScore = score
                    attractorFam = k
                endif
            endfor
        endif
        # First step of the shortest open path back to the attractor.
        hops# = zero#(number_of_clusters)
        for pass to nAct
            for a to nAct
                i = actFam#[a]
                for b to nAct
                    j = actFam#[b]
                    if i <> attractorFam and open##[i, j] > 0 and (j = attractorFam or hops#[j] > 0)
                        if hops#[i] = 0 or hops#[j] + 1 < hops#[i]
                            hops#[i] = hops#[j] + 1
                            nextHop#[i] = j
                        endif
                    endif
                endfor
            endfor
        endfor
        for a to nAct
            i = actFam#[a]
            if i <> attractorFam and nextHop#[i] = 0
                @addNote: "No open path leads from C" + string$(i) + " back to the attractor C" + string$(attractorFam) + ". Allow unobserved transitions to open one."
            endif
        endfor
    endif

    # --- 7.8 Generation ---
    appendInfoLine: "  ", nRawEvents, " raw events, ", nEv, " after stabilization, ", nAct, " families"
    appendInfoLine: "  Generating..."
    minLen = 1e12
    for n to nEv
        minLen = min(minLen, evZ#[n] - evA#[n])
    endfor
    targetSamples = max(1, round(target_duration_s * sr))
    maxGen = min(20000, ceiling(targetSamples / max(1, minLen)) + 2)
    genEv# = zero#(maxGen)
    genFam# = zero#(maxGen)
    genOut# = zero#(maxGen)
    genMem# = zero#(maxGen)
    genPs# = zero#(maxGen)
    genPe# = zero#(maxGen)
    genClass# = zero#(maxGen)
    genUse# = zero#(maxGen)
    evUses# = zero#(nEv)
    evLastPick# = zero#(nEv)
    evLastStep# = zero#(nEv)
    famPicks# = zero#(number_of_clusters)
    famLastStep# = zero#(number_of_clusters)
    seqPointer# = zero#(number_of_clusters)
    nGen = 0
    outSamples = 0
    sinceAttractor = 0
    horizon = 0
    oscillation = 0
    nForcedRepeat = 0
    genStop = 0
    attempts = 0
    useMemoryWindow = if memory_depth > 0 then 1 else 0 fi

    while genStop = 0
        u = min(1, outSamples / targetSamples)
        @memoryAt: u
        mem = memoryAt.m

        # ---- SYNTAX ----
        if nGen = 0
            if compositional_mode = 4
                fam = attractorFam
            else
                sampleWeights# = famN#
                @drawIndex: number_of_clusters
                fam = drawIndex.index
            endif
            pSource = 0
            pEffective = 0
        else
            i = genFam#[nGen]
            pMode# = zero#(number_of_clusters)

            if compositional_mode = 5 and nAct > 1
                # Migration horizon: the least visited family, and among
                # equals the most distant one. Renewed on arrival.
                if horizon = 0 or horizon = i
                    bestScore = 1e9
                    for b to nAct
                        j = actFam#[b]
                        if j <> i
                            score = famPicks#[j] - 0.9 * acDist##[i, j] / max(maxAc, 1e-9)
                            if score < bestScore
                                bestScore = score
                                horizon = j
                            endif
                        endif
                    endfor
                endif
            endif
            if compositional_mode = 3
                maxInv = 0
                for b to nAct
                    j = actFam#[b]
                    if srcP##[i, j] > 0
                        maxInv = max(maxInv, 1 / srcP##[i, j])
                    endif
                endfor
                if maxInv = 0
                    maxInv = 1
                endif
            endif

            # a) the relational principle of the mode
            for b to nAct
                j = actFam#[b]
                if open##[i, j] > 0
                    if compositional_mode = 2 or compositional_mode = 4
                        w = 1
                        # A departure should be heard before the return.
                        if j = attractorFam and sinceAttractor = 2
                            w = 1 - 0.7 * attraction_strength
                        endif
                    elsif compositional_mode = 3
                        # Inverse of the learned probability. Unobserved
                        # transitions weigh as much as the rarest observed.
                        w = if srcP##[i, j] > 0 then 1 / srcP##[i, j] else maxInv fi
                    elsif compositional_mode = 5
                        approach = 0
                        if horizon > 0
                            approach = (acDist##[i, horizon] - acDist##[j, horizon]) / acScale
                        endif
                        w = exp(-3 * acDist##[i, j] / acScale + 1.5 * approach)
                    else
                        w = (acDist##[i, j] / acScale) ^ 3 + 1e-6
                        if nGen > 1
                            if j = genFam#[nGen - 1]
                                w = w * 0.5 ^ (1 + oscillation)
                            endif
                        endif
                    endif

                    # b) musical memory: what this composition has done
                    if (useMemoryWindow) and not (compositional_mode = 4 and j = attractorFam)
                        recency = 0
                        if famLastStep#[j] > 0
                            recency = max(0, 1 - (nGen - famLastStep#[j]) / memory_depth)
                        endif
                        w = w * (1 - family_repetition_avoidance * recency)
                        revisit = if famPicks#[j] > 0 then revisit_preference else 1 - revisit_preference fi
                        w = w * 2 * max(0.1, revisit)
                        # A family whose few events were all heard just
                        # now is less available.
                        if famN#[j] <= memory_depth
                            stale = 1
                            for m to famN#[j]
                                n = member#[famFirst#[j] + m - 1]
                                if evLastStep#[n] = 0
                                    stale = 0
                                else
                                    stale = min(stale, max(0, 1 - (nGen - evLastStep#[n]) / memory_depth))
                                endif
                            endfor
                            w = w * (1 - event_repetition_avoidance * stale)
                        endif
                    endif
                    pMode#[j] = w
                endif
            endfor
            total = sum(pMode#)
            if total <= 0
                for b to nAct
                    j = actFam#[b]
                    pMode#[j] = open##[i, j]
                endfor
                total = sum(pMode#)
            endif
            for b to nAct
                j = actFam#[b]
                pMode#[j] = pMode#[j] / total
            endfor

            # c) attraction: the pull grows with the length of the excursion
            if compositional_mode = 4 and i <> attractorFam
                if nextHop#[i] > 0
                    # sinceAttractor = 2 at the first event of an excursion
                    pull = attraction_strength
                    if sinceAttractor = 2
                        pull = 0.15 * attraction_strength
                    elsif sinceAttractor = 3
                        pull = 0.7 * attraction_strength
                    endif
                    for b to nAct
                        j = actFam#[b]
                        pMode#[j] = (1 - pull) * pMode#[j]
                    endfor
                    j = nextHop#[i]
                    pMode#[j] = pMode#[j] + pull
                endif
            endif

            # d) P_effective = memory * P_source + (1 - memory) * P_mode
            pEff# = zero#(number_of_clusters)
            for b to nAct
                j = actFam#[b]
                pEff#[j] = mem * ps##[i, j] + (1 - mem) * pMode#[j]
            endfor
            total = sum(pEff#)
            for b to nAct
                j = actFam#[b]
                pEff#[j] = pEff#[j] / total
            endfor
            sampleWeights# = pEff#
            @drawIndex: number_of_clusters
            fam = drawIndex.index
            pSource = ps##[i, fam]
            pEffective = pEff#[fam]
        endif

        # ---- REALIZATION ----
        nk = famN#[fam]
        first = famFirst#[fam]
        w# = zero#(nk)
        if realization_strategy = 3 and famPicks#[fam] > 0
            # Diverse: distance to the nearest recently used exemplar
            maxNear = 0
            near# = zero#(nk)
            for m to nk
                n = member#[first + m - 1]
                d = 1e9
                for m2 to nk
                    n2 = member#[first + m2 - 1]
                    if evLastPick#[n2] > 0 and famPicks#[fam] - evLastPick#[n2] < max(1, memory_depth)
                        d = min(d, sqrt((evE#[n] - evE#[n2]) ^ 2 + (evS#[n] - evS#[n2]) ^ 2 + (evB#[n] - evB#[n2]) ^ 2))
                    endif
                endfor
                near#[m] = d
                maxNear = max(maxNear, d)
            endfor
        elsif realization_strategy = 5 and nGen > 0
            # Contextual: ending of the previous event against the onset
            # of the candidate
            prev = genEv#[nGen]
            near# = zero#(nk)
            meanNear = 0
            for m to nk
                n = member#[first + m - 1]
                near#[m] = sqrt((evHeadE#[n] - evTailE#[prev]) ^ 2 + (evHeadS#[n] - evTailS#[prev]) ^ 2 + (evHeadB#[n] - evTailB#[prev]) ^ 2)
                meanNear = meanNear + near#[m] / nk
            endfor
        endif
        for m to nk
            n = member#[first + m - 1]
            w = 1
            # duration strategy (rank within the family)
            if duration_strategy = 2
                w = exp(-5 * evRank#[n])
            elsif duration_strategy = 3
                w = exp(-5 * (1 - evRank#[n]))
            elsif duration_strategy = 4
                w = exp(-((evRank#[n] - u) / 0.2) ^ 2) + 1e-6
            elsif duration_strategy = 5
                w = exp(-((evRank#[n] - 1 + u) / 0.2) ^ 2) + 1e-6
            endif
            if realization_strategy <> 4
                if realization_strategy = 2 and famMeanDist[fam] > 0
                    w = w * exp(-3 * evDist#[n] / famMeanDist[fam])
                elsif realization_strategy = 3 and famPicks#[fam] > 0
                    if maxNear > 0
                        w = w * ((near#[m] / maxNear) ^ 3 + 0.001)
                    endif
                elsif realization_strategy = 5 and nGen > 0
                    if meanNear > 0
                        if compositional_mode = 6
                            w = w * exp(4 * min(4, near#[m] / meanNear - 1))
                        else
                            w = w * exp(-4 * near#[m] / meanNear)
                        endif
                    endif
                endif
                # musical memory for the single event
                if evUses#[n] > 0
                    if memory_depth > 0
                        recency = max(0, 1 - (famPicks#[fam] - evLastPick#[n]) / memory_depth)
                        w = w * (1 - event_repetition_avoidance * recency)
                    endif
                    w = w * max(0.1, revisit_preference)
                else
                    w = w * max(0.1, 1 - revisit_preference)
                endif
            endif
            w#[m] = w
        endfor
        if realization_strategy = 4
            # Sequential: the next member in source order. A duration
            # strategy acts by skipping unsuitable members.
            maxW = max(w#)
            pick = seqPointer#[fam]
            tries = 0
            repeat
                pick = pick + 1
                if pick > nk
                    pick = 1
                endif
                tries = tries + 1
                accept = if randomUniform(0, maxW) <= w#[pick] then 1 else 0 fi
            until accept or tries >= 3 * nk
        else
            if sum(w#) <= 0
                # Every candidate is excluded: take the least recent one.
                best = 1e9
                for m to nk
                    n = member#[first + m - 1]
                    if evLastPick#[n] < best
                        best = evLastPick#[n]
                        pick = m
                    endif
                endfor
            else
                sampleWeights# = w#
                @drawIndex: nk
                pick = drawIndex.index
            endif
        endif
        ev = member#[first + pick - 1]
        len = evZ#[ev] - evA#[ev]

        # ---- TIME ----
        # Events are never cut. If one would overshoot the target by more
        # than what is still missing, another is drawn; after 30 attempts
        # the composition ends where it is.
        commit = 1
        missing = targetSamples - outSamples
        if nGen > 0 and len - missing > missing
            commit = 0
            attempts = attempts + 1
            if attempts >= 30
                genStop = 1
            endif
        endif
        if commit
            attempts = 0
            nGen = nGen + 1
            genEv#[nGen] = ev
            genFam#[nGen] = fam
            genOut#[nGen] = outSamples
            genMem#[nGen] = mem
            genPs#[nGen] = pSource
            genPe#[nGen] = pEffective
            if nGen > 1
                # 1 = common, 2 = rare, 3 = unobserved
                i = genFam#[nGen - 1]
                if srcCount##[i, fam] = 0
                    genClass#[nGen] = 3
                elsif srcP##[i, fam] < rareP#[i] - 1e-9
                    genClass#[nGen] = 2
                else
                    genClass#[nGen] = 1
                endif
                if genEv#[nGen - 1] = ev
                    nForcedRepeat = nForcedRepeat + 1
                endif
            endif
            if nGen > 2
                oscillation = if fam = genFam#[nGen - 2] then oscillation + 1 else 0 fi
            endif
            sinceAttractor = if fam = attractorFam then 1 else sinceAttractor + 1 fi
            evUses#[ev] = evUses#[ev] + 1
            genUse#[nGen] = evUses#[ev]
            famPicks#[fam] = famPicks#[fam] + 1
            evLastPick#[ev] = famPicks#[fam]
            evLastStep#[ev] = nGen
            famLastStep#[fam] = nGen
            seqPointer#[fam] = pick
            outSamples = outSamples + len
            if outSamples >= targetSamples or nGen >= maxGen
                genStop = 1
            endif
        endif
    endwhile
    if nGen >= 20000
        @addNote: "The safety limit of 20000 events was reached before the target duration."
    endif
    if abs(outSamples / targetSamples - 1) > 0.1
        @addNote: "The duration differs from the target by more than 10%, because events are kept whole."
    endif
    if nForcedRepeat > 0
        @addNote: string$(nForcedRepeat) + " immediate repetition(s) of one event, in a family that stands alone."
    endif
    if formal_trajectory > 1 and structural_memory = second_structural_memory
        @addNote: "Both memory values are equal, so the formal trajectory is flat."
    endif

    # --- 7.9 Audio: whole source intervals from the original Sound ---
    # Event g occupies output samples genOut#[g]+1 .. genOut#[g]+len. The
    # crossfade is centred on the junction and is fed by the source audio
    # just outside each event, so no event loses duration.
    appendInfoLine: "  Assembling ", nGen, " source events..."
    compositionName$ = originalName$ + "_" + compModeName$[compositional_mode]
    compositionID = Create Sound from formula: compositionName$, nch, 0, outSamples / sr, sr, "0"
    compSamples = Get number of samples
    xfSamples = round(crossfade_ms / 1000 * sr)
    src$ = string$(originalSoundID)
    nLiteral = 0
    nShortened = 0
    nDipped = 0
    genFade# = zero#(nGen)
    for g to nGen
        ev = genEv#[g]
        len = evZ#[ev] - evA#[ev]
        out0 = genOut#[g]
        # Junction on the left was computed in the previous pass.
        if g = 1
            # Opening: fade in only where the event is cut out of its context
            leftKind = 0
            hL = 0
            hR = 0
            if evA#[ev] > 0 and xfSamples > 1
                leftKind = 2
                hR = floor(min(xfSamples / 2, len / 4))
            endif
        else
            leftKind = rightKind
            hL = nextHL
            hR = nextHR
        endif
        rightKind = 0
        nextHL = 0
        nextHR = 0
        if g < nGen
            ev2 = genEv#[g + 1]
            len2 = evZ#[ev2] - evA#[ev2]
            if ev2 = ev + 1
                # The source simply continues: no crossfade is needed.
                nLiteral = nLiteral + 1
            elsif xfSamples > 1
                h = floor(min(xfSamples / 2, min(len, len2) / 4))
                if h < floor(xfSamples / 2)
                    nShortened = nShortened + 1
                endif
                nextHL = min(h, evA#[ev2])
                nextHR = min(h, srcSamples - evZ#[ev])
                rightKind = 1
                if nextHL + nextHR < 2
                    # No audio beyond either edge: fade out, then in.
                    rightKind = 2
                    nextHL = h
                    nextHR = h
                    nDipped = nDipped + 1
                endif
                genFade#[g + 1] = (nextHL + nextHR) / sr
            endif
        elsif evZ#[ev] < srcSamples and xfSamples > 1
            rightKind = 2
            nextHL = floor(min(xfSamples / 2, len / 4))
        endif
        shift$ = string$(evA#[ev] - out0)
        read$ = "object[" + src$ + ", row, col + (" + shift$ + ")]"

        selectObject: compositionID
        # left fade: output samples f1 .. f2
        if leftKind = 1
            f1 = out0 - hL + 1
            f2 = out0 + hR
        else
            f1 = out0 + 1
            f2 = out0 + hR
        endif
        if f2 >= f1 and leftKind > 0
            Formula (part): (f1 - 1) / sr, f2 / sr, 1, nch,
                ... "self + " + read$ + " * sin(pi / 2 * (col - " + string$(f1) + " + 0.5) / " + string$(f2 - f1 + 1) + ")"
        endif
        # interior: an exact copy
        f1 = out0 + hR + 1
        f2 = out0 + len - nextHL
        if f2 >= f1
            Formula (part): (f1 - 1) / sr, f2 / sr, 1, nch, read$
        endif
        # right fade
        f1 = out0 + len - nextHL + 1
        f2 = if rightKind = 1 then out0 + len + nextHR else out0 + len fi
        if f2 >= f1 and rightKind > 0
            Formula (part): (f1 - 1) / sr, f2 / sr, 1, nch,
                ... "self + " + read$ + " * cos(pi / 2 * (col - " + string$(f1) + " + 0.5) / " + string$(f2 - f1 + 1) + ")"
        endif
    endfor

    # One global gain at most; events are never normalized separately.
    selectObject: compositionID
    rawPeak = Get absolute extremum: 0, 0, "None"
    globalGain = 1
    if rawPeak > 0
        if preserve_original_dynamics = 0 or rawPeak > scale_peak
            globalGain = scale_peak / rawPeak
            Formula: "self * globalGain"
        endif
    else
        @addNote: "The composition is silent because the source is silent."
    endif
    compDuration = Get total duration

    # --- 7.10 Measurements of what was generated ---
    genCount## = zero##(number_of_clusters, number_of_clusters)
    genP## = zero##(number_of_clusters, number_of_clusters)
    genRow# = zero#(number_of_clusters)
    genN# = zero#(number_of_clusters)
    genDur# = zero#(number_of_clusters)
    nCommon = 0
    nRare = 0
    nUnobserved = 0
    genAcoustic = 0
    for g to nGen
        k = genFam#[g]
        ev = genEv#[g]
        genN#[k] = genN#[k] + 1
        genDur#[k] = genDur#[k] + (evZ#[ev] - evA#[ev]) / sr
        if g > 1
            i = genFam#[g - 1]
            genCount##[i, k] = genCount##[i, k] + 1
            genRow#[i] = genRow#[i] + 1
            genAcoustic = genAcoustic + acDist##[i, k] / (nGen - 1)
            nCommon = nCommon + if genClass#[g] = 1 then 1 else 0 fi
            nRare = nRare + if genClass#[g] = 2 then 1 else 0 fi
            nUnobserved = nUnobserved + if genClass#[g] = 3 then 1 else 0 fi
        endif
    endfor
    srcAcoustic = 0
    for n from 2 to nEv
        srcAcoustic = srcAcoustic + acDist##[evFam#[n - 1], evFam#[n]] / (nEv - 1)
    endfor
    # Divergence: Jensen-Shannon (bits, 0 to 1) between matching rows,
    # weighted by how often the composition left each family.
    divergence = 0
    divWeight = 0
    nVisited = 0
    for a to nAct
        i = actFam#[a]
        if genN#[i] > 0
            nVisited = nVisited + 1
        endif
        if genRow#[i] > 0
            js = 0
            for b to nAct
                j = actFam#[b]
                genP##[i, j] = genCount##[i, j] / genRow#[i]
                p1 = srcP##[i, j]
                p2 = genP##[i, j]
                pm = (p1 + p2) / 2
                if p1 > 0
                    js = js + 0.5 * p1 * log2(p1 / pm)
                endif
                if p2 > 0
                    js = js + 0.5 * p2 * log2(p2 / pm)
                endif
            endfor
            if srcRow#[i] > 0
                divergence = divergence + js * genRow#[i]
                divWeight = divWeight + genRow#[i]
            endif
        endif
    endfor
    divergence = if divWeight > 0 then divergence / divWeight else undefined fi
    nUnique = 0
    for n to nEv
        if evUses#[n] > 0
            nUnique = nUnique + 1
        endif
    endfor
    if nVisited < nAct
        @addNote: string$(nAct - nVisited) + " famil(y/ies) were never visited: not reached through the open transitions, improbable, or the target is short."
    endif

    # --- 7.11 Optional Tables ---
    if keep_tables
        eventTableID = Create Table with column names: originalName$ + "_source_events", nEv,
            ... "event family start end duration energy stability brightness centroid_distance previous_event previous_family next_event next_family times_used"
        for n to nEv
            Set numeric value: n, "event", n
            Set numeric value: n, "family", evFam#[n]
            Set numeric value: n, "start", soundStart + evA#[n] * srcDx
            Set numeric value: n, "end", soundStart + evZ#[n] * srcDx
            Set numeric value: n, "duration", evDur#[n]
            Set numeric value: n, "energy", evE#[n]
            Set numeric value: n, "stability", evS#[n]
            Set numeric value: n, "brightness", evB#[n]
            Set numeric value: n, "centroid_distance", evDist#[n]
            if n > 1
                Set numeric value: n, "previous_event", n - 1
                Set numeric value: n, "previous_family", evFam#[n - 1]
            endif
            if n < nEv
                Set numeric value: n, "next_event", n + 1
                Set numeric value: n, "next_family", evFam#[n + 1]
            endif
            Set numeric value: n, "times_used", evUses#[n]
        endfor
        sequenceTableID = Create Table with column names: compositionName$ + "_sequence", nGen,
            ... "position event family source_start source_end output_start output_end duration structural_memory p_source p_effective transition acoustic_distance use_of_event crossfade_in"
        for g to nGen
            ev = genEv#[g]
            Set numeric value: g, "position", g
            Set numeric value: g, "event", ev
            Set numeric value: g, "family", genFam#[g]
            Set numeric value: g, "source_start", soundStart + evA#[ev] * srcDx
            Set numeric value: g, "source_end", soundStart + evZ#[ev] * srcDx
            Set numeric value: g, "output_start", genOut#[g] / sr
            Set numeric value: g, "output_end", (genOut#[g] + evZ#[ev] - evA#[ev]) / sr
            Set numeric value: g, "duration", (evZ#[ev] - evA#[ev]) / sr
            Set numeric value: g, "structural_memory", genMem#[g]
            Set numeric value: g, "use_of_event", genUse#[g]
            Set numeric value: g, "crossfade_in", genFade#[g]
            transition$ = "start"
            if g > 1
                Set numeric value: g, "p_source", genPs#[g]
                Set numeric value: g, "p_effective", genPe#[g]
                Set numeric value: g, "acoustic_distance", acDist##[genFam#[g - 1], genFam#[g]]
                transition$ = if genClass#[g] = 1 then "common" else if genClass#[g] = 2 then "rare" else "unobserved" fi fi
            endif
            Set string value: g, "transition", transition$
        endfor
    endif
    compTime = stopwatch

    # --- 7.12 Diagnostics ---
    unused$ = " (ignored in this mode)"
    appendInfoLine: ""
    appendInfoLine: "COMPOSITION: ", replace$(compModeName$[compositional_mode], "_", " ", 0), "  |  preset: ", compPresetName$[compositional_preset]
    appendInfoLine: "  Parameters"
    if formal_trajectory = 1
        appendInfoLine: "    Structural memory       ", fixed$(structural_memory, 2), ", stationary"
    else
        appendInfoLine: "    Structural memory       between ", fixed$(max(structural_memory, second_structural_memory), 2), " and ", fixed$(min(structural_memory, second_structural_memory), 2), ", ", trajectoryName$[formal_trajectory]
    endif
    appendInfoLine: "    Unobserved transitions  ", if allow_unobserved_transitions then "allowed" else "not allowed" fi
    if compositional_mode = 4
        appendInfoLine: "    Attraction              strength ", fixed$(attraction_strength, 2), ", attractor C", attractorFam, " (", attractorName$[attractor], ")"
    else
        appendInfoLine: "    Attraction             ", unused$
    endif
    appendInfoLine: "    Musical memory          depth ", memory_depth, ", event avoidance ", fixed$(event_repetition_avoidance, 2), ", family avoidance ", fixed$(family_repetition_avoidance, 2), ", revisit ", fixed$(revisit_preference, 2)
    if realization_strategy = 4
        appendInfoLine: "                            (event avoidance and revisit do not act on Sequential event choice)"
    endif
    appendInfoLine: "    Events                  minimum ", minimum_event_duration_ms, " ms, stabilization ", temporal_stabilization_ms, " ms (", 2 * halfWin + 1, " frames)"
    appendInfoLine: "    Duration, realization   ", durationName$[duration_strategy], ", ", realizationName$[realization_strategy]
    appendInfoLine: "    Crossfade               ", crossfade_ms, " ms (", nShortened, " shortened, ", nLiteral, " not needed, ", nDipped, " without overlap)"
    appendInfoLine: "    Random seed             ", usedSeed, if random_seed = 0 then " (drawn now; enter it to repeat this result)" else "" fi

    appendInfoLine: "  Source events"
    appendInfoLine: "    Frames ", numFrames, " -> raw events ", nRawEvents, " -> stabilized ", nStabilized, " -> final ", nEv
    appendInfoLine: "    Family  events  total s  occup.   mean    min     Q1  median     Q3     max (s)"
    for a to nAct
        k = actFam#[a]
        line$ = "    C" + string$(k) + "    "
        @num: famN#[k], 0, 7
        line$ = line$ + num.s$
        @num: famDur#[k], 2, 9
        line$ = line$ + num.s$
        @num: famDur#[k] / (srcSamples * srcDx), 2, 8
        line$ = line$ + num.s$
        @num: famDur#[k] / famN#[k], 3, 7
        line$ = line$ + num.s$
        @num: famMin[k], 3, 7
        line$ = line$ + num.s$
        @num: famQ1[k], 3, 7
        line$ = line$ + num.s$
        @num: famMed[k], 3, 8
        line$ = line$ + num.s$
        @num: famQ3[k], 3, 7
        line$ = line$ + num.s$
        @num: famMax[k], 3, 8
        line$ = line$ + num.s$
        appendInfoLine: line$
    endfor

    for which to 3
        if which = 1
            appendInfoLine: "  Source event transitions (row to column)"
        elsif which = 2
            appendInfoLine: "  Generated event transitions"
        else
            appendInfoLine: "  Acoustic distance between families"
        endif
        line$ = "        "
        for a to nAct
            line$ = line$ + "    C" + string$(actFam#[a])
        endfor
        appendInfoLine: line$
        for a to nAct
            i = actFam#[a]
            line$ = "    C" + string$(i) + "  "
            for b to nAct
                j = actFam#[b]
                x = if which = 1 then srcP##[i, j] else if which = 2 then genP##[i, j] else acDist##[i, j] fi fi
                @num: x, 2, 6
                line$ = line$ + num.s$
            endfor
            if which = 1 and srcRow#[i] = 0
                line$ = line$ + "  (never left)"
            endif
            appendInfoLine: line$
        endfor
    endfor

    appendInfoLine: "  Result"
    appendInfoLine: "    Duration                ", fixed$(compDuration, 3), " s (target ", fixed$(target_duration_s, 3), " s)"
    appendInfoLine: "    Events                  ", nGen, ", mean ", fixed$(compDuration / nGen, 3), " s (source mean ", fixed$(srcSamples * srcDx / nEv, 3), " s)"
    appendInfoLine: "    Unique source events    ", nUnique, " of ", nEv, "; reuse rate ", fixed$(1 - nUnique / nGen, 2)
    appendInfoLine: "    Families visited        ", nVisited, " of ", nAct
    line$ = "    Occupancy source/new    "
    for a to nAct
        k = actFam#[a]
        @num: famDur#[k] / (srcSamples * srcDx), 2, 0
        line$ = line$ + "C" + string$(k) + " " + num.s$
        @num: genDur#[k] / compDuration, 2, 0
        line$ = line$ + "/" + num.s$ + "  "
    endfor
    appendInfoLine: line$
    appendInfoLine: "    Transitions             ", nCommon, " common, ", nRare, " rare, ", nUnobserved, " previously unobserved"
    appendInfoLine: "    Literal continuations   ", nLiteral, " (event followed by its own successor in the source)"
    appendInfoLine: "    Acoustic step, mean     ", fixed$(genAcoustic, 3), " (source ", fixed$(srcAcoustic, 3), ", all pairs ", fixed$(meanAc, 3), ")"
    @num: divergence, 3, 0
    appendInfoLine: "    Syntax divergence       ", num.s$, " bits (Jensen-Shannon; 0 = the source matrix, 1 = disjoint)"
    if globalGain = 1
        appendInfoLine: "    Level                   peak ", fixed$(rawPeak, 3), ", no gain applied"
    else
        appendInfoLine: "    Level                   one global gain of ", fixed$(20 * log10(globalGain), 2), " dB"
    endif
    appendInfoLine: "    Processing time         ", fixed$(compTime, 2), " s (analysis and composition, without drawing)"
    if nNotes > 0
        appendInfoLine: "  Fallbacks and notes"
        for n to nNotes
            appendInfoLine: "    - ", compNote$[n]
        endfor
    endif
endif

# ============================================================
# v4.0: PICTURE ROUTING
# The Picture window is 12 inches high. When both pages are drawn, the
# cluster waveforms are left out if they would push the page beyond it.
# ============================================================
drawAnalysis = draw_visualization
drawComposition = 0
drawnWaves = soundsCreated
if compose and draw_visualization
    drawAnalysis = if compositional_picture = 2 then 0 else 1 fi
    drawComposition = if compositional_picture = 3 then 0 else 1 fi
    if drawAnalysis and drawComposition and drawnWaves > 0
        drawnWaves = 0
        appendInfoLine: "  Picture: cluster waveforms left out so that both pages fit (Compositional_picture = Analysis only shows them)."
    endif
endif

# ============================================================
# STEP 7 (8 when composing): ANALYSIS VISUALIZATION
# ============================================================
if drawAnalysis
    appendInfoLine: ""
    appendInfoLine: "STEP ", if compose then 8 else 7 fi, ": Creating Visualization..."

    # Dynamic page: preserve generous spacing even when Custom uses
    # several non-empty clusters.
    waveStart = 3.42
    waveHeight = 0.56
    waveEnd = waveStart + drawnWaves * waveHeight
    legendTop = waveEnd + 0.64
    summaryTop = legendTop + 0.88
    pageHeight = summaryTop + 0.05

    Erase all
    Select outer viewport: 0, 8, 0, pageHeight

    vizOriginalName$ = replace$(originalName$, "_", "\_ ", 0)

    # === HEADER ===
    Select outer viewport: 0, 8, 0, 0.52
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Perceptual Graph Explorer v4.0##"
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.22, "half", vizOriginalName$ + " | " + presetName$ + " | " + string$(number_of_clusters) + " clusters | " + string$(numFrames) + " frames"

    # === 3D ISOMETRIC PERCEPTUAL SPACE ===
    Select outer viewport: 0, 4, 0.68, 3.18
    Select inner viewport: 0.60, 3.85, 0.88, 2.94

    isoAngle = 30 * pi / 180
    cosA = cos(isoAngle)
    sinA = sin(isoAngle)

    plotMinX = -1.2
    plotMaxX = 1.2
    plotMinY = -0.3
    plotMaxY = 1.8
    Axes: plotMinX, plotMaxX, plotMinY, plotMaxY
    Paint rectangle: "{0.97, 0.97, 0.97}", plotMinX, plotMaxX, plotMinY, plotMaxY

    # Floor grid and reference axes remain deliberately secondary.
    Colour: "{0.80, 0.80, 0.80}"
    Line width: 0.5
    for g from 0 to 4
        gVal = g / 4
        x1 = gVal * cosA
        y1 = gVal * sinA
        x2 = gVal * cosA - cosA
        y2 = gVal * sinA + sinA
        Draw line: x1, y1, x2, y2

        x1 = -gVal * cosA
        y1 = gVal * sinA
        x2 = cosA - gVal * cosA
        y2 = sinA + gVal * sinA
        Draw line: x1, y1, x2, y2
    endfor

    Colour: "{0.55, 0.55, 0.62}"
    Line width: 1
    ox = 0
    oy = 0
    ax_x = cosA
    ax_y = sinA
    ay_x = -cosA
    ay_y = sinA
    az_x = 0
    az_y = 1
    Draw arrow: ox, oy, ax_x, ax_y
    Draw arrow: ox, oy, ay_x, ay_y
    Draw arrow: ox, oy, az_x, az_y

    Font size: 6
    Colour: "{0.35, 0.35, 0.50}"
    Text: ax_x + 0.08, "left", ax_y, "half", "Energy"
    Text: ay_x - 0.08, "right", ay_y, "half", "Stability"
    Text: az_x, "centre", az_y + 0.08, "bottom", "Brightness"

    # Axis-aligned 3D cluster bounding boxes.
    Line width: 1.5
    for k from 1 to number_of_clusters
        if clusterSize[k] > 0
            Colour: clusterColorLight$[k]
            e1 = hull_min_e[k]
            e2 = hull_max_e[k]
            s1 = hull_min_s[k]
            s2 = hull_max_s[k]
            b1 = hull_min_b[k]
            b2 = hull_max_b[k]

            p1x = e1 * cosA - s1 * cosA
            p1y = e1 * sinA + s1 * sinA + b1
            p2x = e2 * cosA - s1 * cosA
            p2y = e2 * sinA + s1 * sinA + b1
            p3x = e2 * cosA - s2 * cosA
            p3y = e2 * sinA + s2 * sinA + b1
            p4x = e1 * cosA - s2 * cosA
            p4y = e1 * sinA + s2 * sinA + b1

            Dotted line
            Draw line: p1x, p1y, p2x, p2y
            Draw line: p2x, p2y, p3x, p3y
            Draw line: p3x, p3y, p4x, p4y
            Draw line: p4x, p4y, p1x, p1y

            q1x = e1 * cosA - s1 * cosA
            q1y = e1 * sinA + s1 * sinA + b2
            q2x = e2 * cosA - s1 * cosA
            q2y = e2 * sinA + s1 * sinA + b2
            q3x = e2 * cosA - s2 * cosA
            q3y = e2 * sinA + s2 * sinA + b2
            q4x = e1 * cosA - s2 * cosA
            q4y = e1 * sinA + s2 * sinA + b2

            Draw line: q1x, q1y, q2x, q2y
            Draw line: q2x, q2y, q3x, q3y
            Draw line: q3x, q3y, q4x, q4y
            Draw line: q4x, q4y, q1x, q1y
            Draw line: p1x, p1y, q1x, q1y
            Draw line: p2x, p2y, q2x, q2y
            Draw line: p3x, p3y, q3x, q3y
            Draw line: p4x, p4y, q4x, q4y
            Solid line
        endif
    endfor

    # Feature nodes.
    selectObject: tableID
    for i from 1 to numFrames
        en = Get value: i, "energy"
        st = Get value: i, "stability"
        br = Get value: i, "brightness"
        cl = Get value: i, "cluster"
        px = en * cosA - st * cosA
        py = en * sinA + st * sinA + br
        Paint circle: clusterColor$[cl], px, py, 0.015
    endfor

    # Centroids.
    Line width: 2
    for k from 1 to number_of_clusters
        if clusterSize[k] > 0
            cx = clusterEnergy[k] * cosA - clusterStability[k] * cosA
            cy = clusterEnergy[k] * sinA + clusterStability[k] * sinA + clusterBrightness[k]
            Paint circle: "White", cx, cy, 0.04
            Colour: clusterColor$[k]
            Draw circle: cx, cy, 0.04
            Font size: 6
            Text: cx, "centre", cy + 0.07, "bottom", "C" + string$(k)
        endif
    endfor

    Line width: 1
    Colour: "Black"
    Draw inner box
    Font size: 7
    Text top: "no", "3D Perceptual Space | Energy · Stability · Brightness"

    # === TRANSITION MATRIX ===
    Select outer viewport: 4, 8, 0.68, 3.18
    Select inner viewport: 4.45, 7.70, 0.88, 2.94
    Axes: 0, number_of_clusters, 0, number_of_clusters

    for i from 1 to number_of_clusters
        for j from 1 to number_of_clusters
            prob = transitionProb[i, j]
            if prob > 0
                intensity = prob
                r = 0.95 - intensity * 0.5
                g = 0.95 - intensity * 0.5
                b = 0.95 - intensity * 0.3
                cellColor$ = "{" + fixed$(r, 3) + ", " + fixed$(g, 3) + ", " + fixed$(b, 3) + "}"
            else
                cellColor$ = "{0.97, 0.97, 0.97}"
            endif
            Paint rectangle: cellColor$, j - 1, j, number_of_clusters - i, number_of_clusters - i + 1

            if prob >= 0.1
                Colour: "Black"
            else
                Colour: "{0.55, 0.55, 0.62}"
            endif
            Font size: 6
            Text: j - 0.5, "centre", number_of_clusters - i + 0.5, "half", fixed$(prob, 2)
        endfor
    endfor

    Colour: "{0.80, 0.80, 0.80}"
    Line width: 0.5
    for i from 0 to number_of_clusters
        Draw line: i, 0, i, number_of_clusters
        Draw line: 0, i, number_of_clusters, i
    endfor

    Font size: 6
    Colour: "Black"
    for k from 1 to number_of_clusters
        Text: k - 0.5, "centre", number_of_clusters + 0.14, "bottom", "C" + string$(k)
        Text: -0.14, "right", number_of_clusters - k + 0.5, "half", "C" + string$(k)
    endfor
    Colour: "{0.35, 0.35, 0.50}"
    Text: number_of_clusters / 2, "centre", number_of_clusters + 0.36, "bottom", "To"
    Text special: -0.36, "centre", number_of_clusters / 2, "half", "Helvetica", 6, "90", "From"

    Colour: "Black"
    Line width: 1
    Draw inner box
    Font size: 7
    Text top: "no", "Cluster Transition Matrix | row-normalized probabilities"

    # === CLUSTER WAVEFORMS ===
    vPos = waveStart
    for s from 1 to drawnWaves
        Select outer viewport: 0, 8, vPos, vPos + waveHeight
        Select inner viewport: 0.60, 7.70, vPos + 0.08, vPos + waveHeight - 0.09

        selectObject: createdSounds[s]
        k = createdCluster[s]
        Colour: clusterColor$[k]
        Draw: 0, 0, 0, 0, "no", "Curve"

        Colour: "Black"
        Line width: 0.5
        Draw inner box

        vizClusterLabel$ = replace$(createdLabels$[s], "_", "\_ ", 0)
        Font size: 6
        Colour: clusterColor$[k]
        Text top: "no", vizClusterLabel$ + " | " + string$(clusterSize[k]) + " frames"

        if s = drawnWaves
            Font size: 7
            Colour: "Black"
            Text bottom: "yes", "Time (s)"
        endif

        vPos = vPos + waveHeight
    endfor

    # === CLUSTER LEGEND ===
    legendBottom = waveEnd + 0.12
    Select outer viewport: 0, 8, legendBottom, legendTop
    Select inner viewport: 0.60, 7.70, legendBottom + 0.08, legendTop - 0.08
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, 1, 0, 1

    Font size: 6
    legendStep = 0.96 / number_of_clusters
    for k from 1 to number_of_clusters
        xPos = 0.02 + (k - 1) * legendStep
        Paint rectangle: clusterColor$[k], xPos, xPos + 0.018, 0.37, 0.69
        Colour: "{0.25, 0.25, 0.35}"
        Text: xPos + 0.026, "left", 0.53, "half", "C" + string$(k) + "  n=" + string$(clusterSize[k])
    endfor
    Colour: "Black"
    Draw inner box

    # === SUMMARY STRIP ===
    summaryBottom = legendTop + 0.14
    Select outer viewport: 0, 8, summaryBottom, summaryTop
    Select inner viewport: 0.60, 7.70, summaryBottom + 0.08, summaryTop - 0.08
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1

    Font size: 6
    Colour: "{0.25, 0.25, 0.35}"
    summary1$ = "##Input##  " + vizOriginalName$ + " | " + fixed$(duration, 2) + " s | " + string$(sr) + " Hz | " + string$(numFrames) + " frames"
    summary2$ = "##Features##  Energy " + fixed$(min_en_orig, 1) + "–" + fixed$(max_en_orig, 1) + " dB | Stability " + fixed$(min_st_orig, 1) + "–" + fixed$(max_st_orig, 1) + " | Brightness " + fixed$(min_br_orig, 0) + "–" + fixed$(max_br_orig, 0) + " Hz"
    summary3$ = "##Clustering / Output##  k-means | " + string$(number_of_clusters) + " clusters | " + string$(totalTransitions) + " transitions | Win " + string$(window_length_ms) + " ms | Step " + string$(step_size_ms) + " ms | 50% Hann OLA | peak " + fixed$(scale_peak, 2)
    Text: 0.02, "left", 0.78, "half", summary1$
    Text: 0.02, "left", 0.50, "half", summary2$
    Text: 0.02, "left", 0.22, "half", summary3$

    Colour: "Black"
    Draw inner box

    # Always finish on the full page: Praat exports the last viewport.
    Select outer viewport: 0, 8, 0, pageHeight
    Font size: 10
    Colour: "Black"

    appendInfoLine: "  Visualization complete"
endif

# ============================================================
# v4.0 STEP 9: COMPOSITION PICTURE
# ============================================================
if drawComposition
    appendInfoLine: ""
    appendInfoLine: "STEP 9: Drawing the Composition..."
    y0 = 0
    if drawAnalysis
        y0 = pageHeight + 0.10
    else
        Erase all
    endif
    compPageEnd = y0 + 6.95
    vizName$ = replace$(originalName$, "_", "\_ ", 0)
    modeTitle$ = replace$(compModeName$[compositional_mode], "_", " ", 0)
    srcStart = soundStart
    srcEnd = soundStart + srcSamples * srcDx

    # === HEADER ===
    @panel: 12, 0.60, 7.70, y0 + 0.02, y0 + 0.50, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Relational Composition: " + modeTitle$ + "##"
    @panel: 7, 0.60, 7.70, y0 + 0.02, y0 + 0.50, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.18, "half", vizName$ + " | preset " + compPresetName$[compositional_preset] + " | " + trajectoryName$[formal_trajectory] + " | " + realizationName$[realization_strategy] + " exemplars | " + durationName$[duration_strategy] + " | seed " + string$(usedSeed)

    # === ACTIVE GRAPH ===
    # Ring order follows acoustic proximity (nearest-neighbour chain).
    ringDone# = zero#(number_of_clusters)
    nodeX# = zero#(number_of_clusters)
    nodeY# = zero#(number_of_clusters)
    nodeR# = zero#(number_of_clusters)
    k = actFam#[1]
    for a to nAct
        ringDone#[k] = 1
        angle = pi / 2 - 2 * pi * (a - 1) / nAct
        nodeX#[k] = if nAct > 1 then 1.05 * cos(angle) else 0 fi
        nodeY#[k] = if nAct > 1 then 0.72 * sin(angle) else 0 fi
        nodeR#[k] = 0.07 + 0.16 * sqrt(genDur#[k] / compDuration)
        bestD = 1e9
        kNext = k
        for b to nAct
            j = actFam#[b]
            if ringDone#[j] = 0 and acDist##[k, j] < bestD
                bestD = acDist##[k, j]
                kNext = j
            endif
        endfor
        k = kNext
    endfor
    gx1 = 0.60
    gx2 = 3.85
    gy1 = y0 + 0.82
    gy2 = y0 + 2.88
    gA = 1.0 * (gx2 - gx1) / (gy2 - gy1)
    @panel: 6, gx1, gx2, gy1, gy2, -gA, gA, -1, 1
    Paint rectangle: "{0.97, 0.97, 0.97}", -gA, gA, -1, 1
    # pass 1: source syntax (grey); pass 2: generated syntax (coloured)
    for pass to 2
        for a to nAct
            for b to nAct
                i = actFam#[a]
                j = actFam#[b]
                p = if pass = 1 then srcP##[i, j] else genP##[i, j] fi
                if i <> j and p >= 0.02
                    dx = nodeX#[j] - nodeX#[i]
                    dy = nodeY#[j] - nodeY#[i]
                    d = sqrt(dx ^ 2 + dy ^ 2)
                    dx = dx / d
                    dy = dy / d
                    # each direction keeps to its own side of the line
                    side = 0.035
                    ax = nodeX#[i] + dx * (nodeR#[i] + 0.02) - dy * side
                    ay = nodeY#[i] + dy * (nodeR#[i] + 0.02) + dx * side
                    bx = nodeX#[j] - dx * (nodeR#[j] + 0.03) - dy * side
                    by = nodeY#[j] - dy * (nodeR#[j] + 0.03) + dx * side
                    if pass = 1
                        Colour: "{0.82, 0.82, 0.86}"
                        Line width: 2 + 9 * p
                        Draw line: ax, ay, bx, by
                    else
                        Colour: clusterColor$[i]
                        Line width: 0.5 + 3.5 * p
                        Arrow size: 0.7
                        if srcCount##[i, j] = 0
                            Dashed line
                        endif
                        Draw arrow: ax, ay, bx, by
                        Solid line
                    endif
                endif
            endfor
        endfor
    endfor
    Arrow size: 1
    Line width: 1
    for a to nAct
        k = actFam#[a]
        Paint circle: clusterColor$[k], nodeX#[k], nodeY#[k], nodeR#[k]
        Colour: if k = attractorFam then "Black" else "White" fi
        Line width: 1.5
        Draw circle: nodeX#[k], nodeY#[k], nodeR#[k]
        Line width: 1
        Colour: "{0.35, 0.35, 0.50}"
        Draw circle: nodeX#[k], nodeY#[k], 0.07 + 0.16 * sqrt(famDur#[k] / (srcSamples * srcDx))
    endfor
    @panel: 6, gx1, gx2, gy1, gy2, -gA, gA, -1, 1
    for a to nAct
        k = actFam#[a]
        Colour: "Black"
        Text: nodeX#[k], "centre", nodeY#[k], "half", "##C" + string$(k) + "##"
    endfor
    Colour: "{0.35, 0.35, 0.50}"
    Text: -gA + 0.03, "left", -0.94, "half", "grey: source   colour: new   dashed: unobserved in source"
    @panel: 7, gx1, gx2, gy1, gy2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    @panel: 7, gx1, gx2, gy1, gy2, 0, 1, 0, 1
    Text: 0.5, "centre", 1.03, "bottom", "##Active Graph## | disc = new occupancy, ring = source occupancy"

    # === EVENT TRANSITION MATRICES ===
    @drawEventMatrix: 1, 4.45, 5.92, y0 + 1.05, y0 + 2.58, "##Source events##"
    @drawEventMatrix: 2, 6.23, 7.70, y0 + 1.05, y0 + 2.58, "##New composition##"
    @num: divergence, 3, 0
    @panel: 6, 4.45, 7.70, y0 + 2.62, y0 + 2.88, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.30, "half", "row = from, column = to | divergence " + num.s$ + " bits | orange = unobserved in source"

    # === SOURCE EVENT TIMELINE ===
    ty1 = y0 + 3.14
    ty2 = y0 + 3.38
    @panel: 6, 0.60, 7.70, ty1, ty2, srcStart, srcEnd, 0, 1
    for n to nEv
        # height shows use: unused events are drawn at half height
        Paint rectangle: clusterColor$[evFam#[n]], srcStart + evA#[n] * srcDx, srcStart + evZ#[n] * srcDx, 0, if evUses#[n] > 0 then 1 else 0.45 fi
    endfor
    @panel: 6, 0.60, 7.70, ty1, ty2, srcStart, srcEnd, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    @niceStep: srcEnd - srcStart
    @panel: 6, 0.60, 7.70, ty1, ty2, srcStart, srcEnd, 0, 1
    Marks bottom every: 1, niceStep.v, "yes", "yes", "no"
    @panel: 7, 0.60, 7.70, ty1, ty2, 0, 1, 0, 1
    Text: 0, "left", 1.12, "bottom", "##Source events## | " + string$(nEv) + " events in original order; half height = not used"

    # === FORMAL TRAJECTORY ===
    ty1 = y0 + 3.86
    ty2 = y0 + 4.46
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -0.05, 1.05
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, compDuration, -0.05, 1.05
    Colour: "{0.80, 0.80, 0.80}"
    Draw line: 0, 0, compDuration, 0
    Draw line: 0, 0.5, compDuration, 0.5
    Draw line: 0, 1, compDuration, 1
    Colour: "{0.35, 0.35, 0.50}"
    Line width: 1.5
    for g to nGen
        gEnd = if g < nGen then genOut#[g + 1] / sr else compDuration fi
        Draw line: genOut#[g] / sr, genMem#[g], gEnd, genMem#[g]
        if g < nGen
            Draw line: gEnd, genMem#[g], gEnd, genMem#[g + 1]
        endif
    endfor
    Line width: 1
    # transitions that depart from common source syntax
    for g from 2 to nGen
        if genClass#[g] >= 2
            Paint circle (mm): if genClass#[g] = 2 then "{0.35, 0.55, 0.85}" else "{0.90, 0.50, 0.15}" fi, genOut#[g] / sr, genMem#[g], 0.7
        endif
    endfor
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -0.05, 1.05
    Colour: "Black"
    Draw inner box
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -0.05, 1.05
    One mark left: 0, "yes", "yes", "no", ""
    One mark left: 1, "yes", "yes", "no", ""
    @panel: 7, 0.60, 7.70, ty1, ty2, 0, 1, 0, 1
    Text: 0, "left", 1.05, "bottom", "##Structural memory## used at each event (1 = source syntax) | dots: blue = rare, orange = unobserved transition"

    # === GENERATED TIMELINE ===
    ty1 = y0 + 4.70
    ty2 = y0 + 4.94
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, 0, 1
    for g to nGen
        ev = genEv#[g]
        Paint rectangle: clusterColor$[genFam#[g]], genOut#[g] / sr, (genOut#[g] + evZ#[ev] - evA#[ev]) / sr, 0, 1
    endfor
    if nGen <= 250
        Colour: "White"
        Line width: 0.5
        for g from 2 to nGen
            Draw line: genOut#[g] / sr, 0, genOut#[g] / sr, 1
        endfor
        Line width: 1
    endif
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, 0, 1
    Colour: "Black"
    Draw inner box
    @panel: 7, 0.60, 7.70, ty1, ty2, 0, 1, 0, 1
    Text: 0, "left", 1.12, "bottom", "##New composition## | " + string$(nGen) + " events, " + string$(nUnique) + " different"

    # === OUTPUT WAVEFORM, on the same time axis ===
    ty1 = y0 + 4.98
    ty2 = y0 + 5.58
    selectObject: compositionID
    wavePeak = Get absolute extremum: 0, 0, "None"
    wavePeak = max(wavePeak, 1e-6)
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -wavePeak, wavePeak
    selectObject: compositionID
    if nch > 1
        waveID = Extract one channel: 1
    else
        waveID = compositionID
    endif
    Colour: "{0.35, 0.35, 0.50}"
    Draw: 0, 0, -wavePeak, wavePeak, "no", "Curve"
    if nch > 1
        removeObject: waveID
    endif
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -wavePeak, wavePeak
    Colour: "Black"
    Draw inner box
    @niceStep: compDuration
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, compDuration, -wavePeak, wavePeak
    Marks bottom every: 1, niceStep.v, "yes", "yes", "no"
    @panel: 7, 0.60, 7.70, ty2 + 0.19, ty2 + 0.33, 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", if nch > 1 then "Time (s) | waveform: channel 1 of " + string$(nch) else "Time (s)" fi

    # === SUMMARY STRIP ===
    ty1 = y0 + 6.00
    ty2 = y0 + 6.87
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    @num: divergence, 3, 0
    Text: 0.02, "left", 0.84, "half", "##Duration##  " + fixed$(compDuration, 2) + " s (target " + fixed$(target_duration_s, 2) + " s) | " + string$(nGen) + " events | reuse rate " + fixed$(1 - nUnique / nGen, 2) + " | families " + string$(nVisited) + " of " + string$(nAct)
    Text: 0.02, "left", 0.61, "half", "##Syntax##  " + string$(nCommon) + " common, " + string$(nRare) + " rare, " + string$(nUnobserved) + " unobserved transitions | divergence " + num.s$ + " bits | " + string$(nLiteral) + " literal continuations"
    Text: 0.02, "left", 0.38, "half", "##Acoustic step##  " + fixed$(genAcoustic, 3) + " (source " + fixed$(srcAcoustic, 3) + ", all pairs " + fixed$(meanAc, 3) + ") | mean event " + fixed$(compDuration / nGen, 3) + " s (source " + fixed$(srcSamples * srcDx / nEv, 3) + " s)"
    line$ = "##Musical memory##  depth " + string$(memory_depth) + " | event avoidance " + fixed$(event_repetition_avoidance, 2) + " | family avoidance " + fixed$(family_repetition_avoidance, 2) + " | revisit " + fixed$(revisit_preference, 2) + " | crossfade " + string$(crossfade_ms) + " ms"
    if compositional_mode = 4
        line$ = line$ + " | attractor C" + string$(attractorFam) + " at " + fixed$(attraction_strength, 2)
    endif
    Text: 0.02, "left", 0.15, "half", line$
    @panel: 6, 0.60, 7.70, ty1, ty2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    # Always finish on the full page.
    Select outer viewport: 0, 8, 0, compPageEnd
    Font size: 10
    Colour: "Black"
    Line width: 1
endif

# ============================================================
# CLEANUP AND FINAL SELECTION
# ============================================================
removeObject: tableID

appendInfoLine: ""
appendInfoLine: "=============================================="
appendInfoLine: "  COMPLETE"
appendInfoLine: "=============================================="
appendInfoLine: ""
if makeClusterSounds
    appendInfoLine: "Created ", soundsCreated, " cluster sounds:"
endif
for s from 1 to soundsCreated
    selectObject: createdSounds[s]
    dur = Get total duration
    appendInfoLine: "  ", createdLabels$[s], " (", fixed$(dur, 2), " s)"
endfor

if compose
    appendInfoLine: "Created composition:"
    appendInfoLine: "  ", compositionName$, " (", fixed$(compDuration, 2), " s)"
endif

# Leave the random generator unpredictable again after a fixed seed.
if usedSeed > 0
    random_initializeSafelyAndUnpredictably()
endif

# === Play ===
if play_result and compose
    selectObject: compositionID
    Play
elsif play_result and soundsCreated > 0
    selectObject: createdSounds[1]
    Play
endif

# v3.2: final multi-selection LAST. It used to run before the info
# loop, whose per-sound selectObject clobbered it -- the script
# always ended with only the last cluster selected.
if soundsCreated > 0
    selectObject: createdSounds[1]
    for k from 2 to soundsCreated
        plusObject: createdSounds[k]
    endfor
    if compose
        plusObject: compositionID
    endif
elsif compose
    selectObject: compositionID
endif

# ============================================================
# v4.0 PROCEDURES
# ============================================================

procedure addNote: .s$
    nNotes = nNotes + 1
    compNote$[nNotes] = .s$
endproc

procedure clampParameter: .name$, .in, .lo, .hi
    .v = min(.hi, max(.lo, .in))
    if .in = undefined
        .v = .lo
    endif
    if .v <> .in
        @addNote: .name$ + " was outside its range and was set to " + string$(.v) + "."
    endif
endproc

# Standard values, then the changes made by the compositional preset.
# Presets never touch target duration, seed, output, playback, dynamics
# or drawing.
procedure compositionStandards
    compositional_mode = formMode
    structural_memory = formMemory
    minimum_event_duration_ms = 50
    temporal_stabilization_ms = 60
    allow_unobserved_transitions = 0
    attraction_strength = 0.6
    attractor = 1
    manual_attractor_cluster = 1
    memory_depth = 4
    event_repetition_avoidance = 0.8
    family_repetition_avoidance = 0.3
    revisit_preference = 0.5
    @compositionStandardsPage2

    if compositional_preset = 2
        # Remembering the Source
        compositional_mode = 2
        structural_memory = 0.95
        realization_strategy = 3
    elsif compositional_preset = 3
        # Distant Syntax
        compositional_mode = 3
        structural_memory = 0.1
        allow_unobserved_transitions = 1
        family_repetition_avoidance = 0.2
        revisit_preference = 0.3
    elsif compositional_preset = 4
        # Morphological Migration
        compositional_mode = 5
        structural_memory = 0.1
        allow_unobserved_transitions = 1
        memory_depth = 5
        family_repetition_avoidance = 0.6
        revisit_preference = 0.3
        realization_strategy = 5
    elsif compositional_preset = 5
        # Recurring Identity
        compositional_mode = 4
        structural_memory = 0.1
        allow_unobserved_transitions = 1
        attraction_strength = 0.8
        attractor = 1
        family_repetition_avoidance = 0.5
        revisit_preference = 0.7
        realization_strategy = 2
    elsif compositional_preset = 6
        # Dramatic Contrast
        compositional_mode = 6
        structural_memory = 0
        allow_unobserved_transitions = 1
        event_repetition_avoidance = 1
        family_repetition_avoidance = 0.4
        revisit_preference = 0.2
        realization_strategy = 5
    elsif compositional_preset = 7
        # Departure and Return
        compositional_mode = 3
        structural_memory = 1
        second_structural_memory = 0
        formal_trajectory = 4
        allow_unobserved_transitions = 1
    elsif compositional_preset = 8
        # Evolving Morphology
        compositional_mode = 5
        structural_memory = 0.6
        second_structural_memory = 0
        formal_trajectory = 2
        allow_unobserved_transitions = 1
        duration_strategy = 4
        realization_strategy = 4
    elsif compositional_preset = 9
        # Fragmented Syntax
        compositional_mode = 6
        structural_memory = 0.25
        minimum_event_duration_ms = 0
        temporal_stabilization_ms = 0
        allow_unobserved_transitions = 1
        event_repetition_avoidance = 1
        duration_strategy = 2
        realization_strategy = 3
        crossfade_ms = 4
    elsif compositional_preset = 10
        # Extended Gestures
        compositional_mode = 2
        structural_memory = 0.7
        minimum_event_duration_ms = 300
        temporal_stabilization_ms = 200
        duration_strategy = 3
        event_repetition_avoidance = 1
        crossfade_ms = 20
    elsif compositional_preset = 11
        # Memory and Transformation
        compositional_mode = 4
        structural_memory = 0.85
        second_structural_memory = 0.15
        formal_trajectory = 6
        cycles_if_cyclic = 2
        allow_unobserved_transitions = 1
        attraction_strength = 0.4
        attractor = 3
        memory_depth = 6
        revisit_preference = 0.6
        realization_strategy = 3
    endif
endproc

procedure compositionStandardsPage2
    formal_trajectory = 1
    second_structural_memory = 0.1
    cycles_if_cyclic = 2
    duration_strategy = 1
    realization_strategy = 1
    crossfade_ms = 8
    preserve_original_dynamics = 1
    compositional_picture = 1
    keep_tables = 0
endproc

# Number of source samples lying before the boundary after frame .i.
# Boundaries are midway between neighbouring frame centres; the first and
# last events reach the true beginning and end of the Sound.
procedure frameBoundary: .i
    if .i <= 0
        .n = 0
    elsif .i >= numFrames
        .n = srcSamples
    else
        .t = soundStart + (.i - 0.5) * step_size + window_length / 2
        .n = min(srcSamples, max(0, ceiling((.t - srcX1) / srcDx)))
    endif
endproc

# Index drawn with probability proportional to sampleWeights#.
procedure drawIndex: .n
    .total = 0
    .last = 0
    for .i to .n
        if sampleWeights#[.i] > 0
            .total = .total + sampleWeights#[.i]
            .last = .i
        endif
    endfor
    .index = .last
    if .total > 0
        .r = randomUniform(0, .total)
        .c = 0
        .found = 0
        for .i to .n
            if .found = 0 and sampleWeights#[.i] > 0
                .c = .c + sampleWeights#[.i]
                if .r <= .c
                    .index = .i
                    .found = 1
                endif
            endif
        endfor
    endif
endproc

# Structural memory at relative composition time .u (0 to 1).
# The higher of the two memory values is always the source-syntax pole,
# so each trajectory moves in the direction that its name says.
procedure memoryAt: .u
    .near = max(structural_memory, second_structural_memory)
    .far = min(structural_memory, second_structural_memory)
    if formal_trajectory = 1
        .m = structural_memory
    elsif formal_trajectory = 2
        .m = .near + (.far - .near) * .u
    elsif formal_trajectory = 3
        .m = .far + (.near - .far) * .u
    elsif formal_trajectory = 4
        .m = .near + (.far - .near) * (0.5 - 0.5 * cos(2 * pi * .u))
    elsif formal_trajectory = 5
        .m = .far + (.near - .far) * (0.5 - 0.5 * cos(2 * pi * .u))
    else
        .m = .near + (.far - .near) * (0.5 - 0.5 * cos(2 * pi * cycles_if_cyclic * .u))
    endif
endproc

# Quantile .q of the first .n values of the sorted vector quantileData#.
procedure quantileOf: .n, .q
    .p = 1 + .q * (.n - 1)
    .k = floor(.p)
    if .k >= .n
        .v = quantileData#[.n]
    else
        .v = quantileData#[.k] + (.p - .k) * (quantileData#[.k + 1] - quantileData#[.k])
    endif
endproc

# Right-aligned number with a fixed number of decimals.
procedure num: .x, .dec, .width
    if .x = undefined
        .s$ = "-"
    else
        .x = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .x = 0
            .s$ = "0"
            if .dec > 0
                .s$ = "0." + left$("000000", .dec)
            endif
        else
            .s$ = fixed$(.x, .dec)
        endif
    endif
    while length(.s$) < .width
        .s$ = " " + .s$
    endwhile
endproc

# Font first, then viewport, then axes: a later font change moves the frame.
procedure panel: .font, .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .font
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

# Small transition matrix with row and column labels.
procedure drawEventMatrix: .which, .x1, .x2, .y1, .y2, .title$
    @panel: 6, .x1, .x2, .y1, .y2, 0, nAct, 0, nAct
    Line width: 1
    for .a to nAct
        for .b to nAct
            .i = actFam#[.a]
            .j = actFam#[.b]
            if .which = 1
                .p = srcP##[.i, .j]
                .row = srcRow#[.i]
            else
                .p = genP##[.i, .j]
                .row = genRow#[.i]
            endif
            .c$ = "{0.97, 0.97, 0.97}"
            if .p > 0
                .c$ = "{" + fixed$(0.95 - .p * 0.5, 3) + ", " + fixed$(0.95 - .p * 0.5, 3) + ", " + fixed$(0.95 - .p * 0.3, 3) + "}"
            endif
            if .which = 2 and .p > 0 and srcCount##[.i, .j] = 0
                .c$ = "{" + fixed$(0.98 - .p * 0.1, 3) + ", " + fixed$(0.90 - .p * 0.4, 3) + ", " + fixed$(0.80 - .p * 0.5, 3) + "}"
            endif
            Paint rectangle: .c$, .b - 1, .b, nAct - .a, nAct - .a + 1
        endfor
    endfor
    Colour: "{0.80, 0.80, 0.80}"
    for .a from 0 to nAct
        Draw line: .a, 0, .a, nAct
        Draw line: 0, .a, nAct, .a
    endfor
    .f = if nAct > 5 then 5 else 6 fi
    @panel: .f, .x1, .x2, .y1, .y2, 0, nAct, 0, nAct
    for .a to nAct
        for .b to nAct
            .i = actFam#[.a]
            .j = actFam#[.b]
            .p = if .which = 1 then srcP##[.i, .j] else genP##[.i, .j] fi
            .row = if .which = 1 then srcRow#[.i] else genRow#[.i] fi
            Colour: if .p >= 0.1 then "Black" else "{0.55, 0.55, 0.62}" fi
            .s$ = "–"
            if .row > 0 and .a <> .b
                @num: .p, 2, 0
                .s$ = num.s$
            endif
            Text: .b - 0.5, "centre", nAct - .a + 0.5, "half", .s$
        endfor
    endfor
    Colour: "Black"
    for .a to nAct
        Text: .a - 0.5, "centre", nAct + 0.03 * nAct, "bottom", "C" + string$(actFam#[.a])
        Text: -0.03 * nAct, "right", nAct - .a + 0.5, "half", "C" + string$(actFam#[.a])
    endfor
    @panel: 7, .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Text: 0.5, "centre", 1.13, "bottom", .title$
    @panel: 7, .x1, .x2, .y1, .y2, 0, 1, 0, 1
    Draw inner box
endproc

# Round axis step (1, 2 or 5 times a power of ten), about ten marks.
procedure niceStep: .span
    .raw = .span / 10
    .mag = 10 ^ floor(log10(.raw))
    .q = .raw / .mag
    .v = .mag * if .q <= 1 then 1 else if .q <= 2 then 2 else if .q <= 5 then 5 else 10 fi fi fi
endproc
