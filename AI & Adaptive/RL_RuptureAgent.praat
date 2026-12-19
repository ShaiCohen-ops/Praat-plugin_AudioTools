# ============================================================
# Praat AudioTools - RL_RuptureAgent.praat
# Tabular Q-learning agent for buffer-repeat rupture placement
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.1.2 (2026) - Markov state, learned rupture flavours, softened Clip action
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# WHAT THIS DOES
#   An offline (non-real-time) waveform reshaper, not a spectral
#   effect. A tabular Q-learning agent walks the sound frame by
#   frame and decides, per frame, whether to leave the audio alone
#   or to trigger one of three flavours of buffer-repeat. The agent
#   trains on a FIXED analysis of the source; only the learned
#   greedy policy is rendered, in a single final synthesis pass.
#
#   STATE  = a triple, all three parts of which the agent can act on:
#            (1) local envelope behaviour (Continuity / Moderate /
#                Rupture), from the velocity of a rectified,
#                low-passed amplitude envelope against an auto tau;
#            (2) how long the current continuity or rupture streak
#                has run (short / long, either sign) - 4 values;
#            (3) whether the rupture ratio so far is below, near or
#                above Target_rupture_ratio - 3 values.
#            3 x 4 x 3 = 36 states.
#   ACTION = Keep / Stutter / Stutter+Invert / Stutter+Clip.
#            Consecutive frames with the SAME non-Keep action merge into one
#            RUPTURE RUN; the run loops one short block of ORIGINAL audio taken
#            from within Lookback_window behind the run's start, so
#            a rupture reads as a deliberate repeat, not a glitch.
#   REWARD = distance to Target_rupture_ratio, plus bonuses for
#            rupturing after a long continuity streak and for
#            returning to continuity after a long rupture streak,
#            minus a penalty for rupturing while already deep in a
#            rupture streak. A small envelope-class term differentiates
#            the three rupture flavours without dominating placement.
#
# WHY THE STATE IS SHAPED THIS WAY (v2.0)
#   Up to v1.1 the state was ONLY the envelope class, so the policy
#   was a map from 3 states to 4 actions - 3 numbers, chosen from 64
#   possibilities. The reward, however, was shaped around streak
#   length and the running rupture ratio, neither of which the agent
#   could see. It was being scored on a signal it could not condition
#   on, so it could not learn "rupture after a long calm stretch" no
#   matter how long it trained.
#   That also made Target_rupture_ratio unreachable in principle: with
#   a state-only policy over a fixed state sequence, the achievable
#   ratio is a subset sum of the three state proportions. On a 66/16/18
#   split the only reachable ratios were 0, 16, 18, 34, 66, 82, 84 and
#   100 per cent, so targets of 8, 25, 35 or 55 per cent could not be
#   hit by ANY policy. Streak and ratio are now part of the state, the
#   reward is a function of state and action alone, and the ratio is
#   tracked continuously.
#
# METHOD NOTES
#   - Analysis (envelope, envelope class) is computed ONCE from the
#     original and is identical in every episode; only the Q-table
#     changes. Because the policy now has memory, the ACTION sequence
#     still evolves over the sound even though the class sequence is
#     fixed.
#   - Exploration decays linearly to zero across the episodes, so the
#     final table is read greedily from a converged policy.
#   - Multichannel input is analysed from a mono downmix; the learned
#     action sequence is applied identically to every channel, so
#     imaging is preserved rather than smeared.
#   - Synthesis is three whole-sound Formula passes (loop, flavour,
#     blend), each O(samples) regardless of how many runs there are.
#     Formula text is assembled from string fragments so the frame
#     lookup appears once in the source instead of a dozen times.
#   - Rupture runs read their looped block from a separate untouched
#     copy ("RL_SourceRef"), never from samples already rewritten.
#   - Random_seed makes a render reproducible; 0 means "different
#     every time", which was the only behaviour available before.
#   - Praat variable names cannot begin with a capital letter, so
#     every script variable here is lower-case (e.g. env#, not E#).
#   - Requires Praat 6.4 or later (vector/matrix literals, seeding).
#
# Changelog v2.1.2 (2026):
#   - CHANGED: Stutter+Clip now uses a gentle soft-knee tanh saturation.
#     Samples below 55% of the source peak pass unchanged; only stronger
#     peaks are progressively compressed. This preserves the rupture
#     flavour without the previous hard, flattened distortion.
#
# Changelog v2.1 (2026):
#   - FIXED: envelope sampling now respects the Sound xmin instead of
#     assuming every source begins at t=0.
#   - FIXED: samples after the last complete analysis frame now map to
#     an explicit Keep sentinel instead of inheriting the last frame's
#     rupture run; the boundary mask is also clamped to [0,1].
#   - CHANGED: rupture flavours are now genuinely action-specific. A
#     small context reward differentiates Stutter, Reverse and Clip by
#     envelope class, and a rendered run ends when the learned rupture
#     action changes so later action choices are no longer discarded.
#
# Changelog v2.0 (2026):
#   - FIXED: the output could be a DC constant. If the learned policy
#     gave any non-Keep action to the Continuity state, frame 1 started
#     a run at sample 1, so blockLen = runStartSample - 1 = 0 was
#     clamped to 1 and "mod 1" made every sample read the SAME source
#     sample. A six-second render measured min = max = rms = 0.02036:
#     a DC level, no audio at all. 48 of the 64 policies v1.1 could
#     learn had that property. A run with too little history behind it
#     now loops its own opening block instead, and block length has a
#     hard musical floor, so the degenerate case cannot arise.
#   - FIXED: runs starting within one block of the file start silently
#     got a shortened block - a run at sample 100 looped a 2 ms block,
#     which is a 445 Hz buzz rather than a stutter.
#   - FIXED: every loop wrap and every run boundary was a hard splice.
#     Measured sample-to-sample steps up to 3.7x the largest step in
#     the source (Granular Flicker, 8 ms blocks, ~125 splices/second).
#     Loop wraps now use an equal-gain crossfade and run boundaries are
#     blended against the dry signal through a mask, so the effect
#     reads as a repeat rather than as a click track.
#   - CHANGED: the state is now Markov (see above). The policy has
#     memory, so Target_rupture_ratio is actually reachable and the
#     reward is learnable.
#   - CHANGED: Action 2 was documented as a phase-invert but, applied
#     to a looped block, inverting is inaudible - a repeated block
#     sounds the same either way, and it was applied to every channel
#     so it did not widen the image either. Its only audible effect was
#     a polarity discontinuity at the run edge, i.e. an extra click.
#     Action 2 is now Stutter+Reverse, which is audibly distinct from
#     a plain stutter and costs nothing extra.
#   - ADDED: Random_seed and Crossfade_ms. Renders are reproducible.
#   - FIXED: tau had no absolute floor, so a perfectly steady tone
#     still produced 6.7% "Rupture" frames out of filter ripple.
#   - FIXED: documentation drift. v1.1's header said the agent could
#     "mute" audio and an inline comment called Action 1 "Mute";
#     neither matched the code, which stuttered.
#   - Output is named after the source and preset instead of the
#     fixed "RL_Processed_Sound".
#   - RENAMED from RL_EnvelopeSculptor to RL_RuptureAgent. The old
#     title described something the script never did: the envelope
#     drives the agent's DECISIONS but is never itself reshaped. What
#     the tool actually produces is buffer-repeat ruptures placed at a
#     learned density, which is what the new name says. "Rupture" is
#     already the script's own vocabulary - it names a state, a reward
#     term, a preset and a summary field - so the filename now matches
#     the language a user meets inside. Output objects are suffixed
#     "_RuptureAgent_<preset>" instead of "_RLSculpt_<preset>".
#   - Visualization: font size is now set BEFORE each viewport
#     selection (Praat derives a panel's inner margins from the
#     current font, so a later change shifts everything drawn next);
#     the action legend no longer collides with the panel above it;
#     axis marks use round steps. The action panel now shows the
#     REALISED run structure, which v1.1 could not - its action
#     timeline was a recolour of the state panel. A training curve
#     panel shows the greedy rupture ratio converging on the target.
#
# ============================================================

# === Input Validation ===
nSelected = numberOfSelected("Sound")
if nSelected <> 1
    exitScript: "Please select exactly one Sound object."
endif

snd = selected("Sound")
sndName$ = selected$("Sound")

form RL Rupture Agent v2.1.2
    optionmenu Preset: 1
        option Custom
        option Gentle Continuity
        option Balanced Contrast
        option Rupture Cascade
        option Granular Flicker
    real Frame_duration 0.02
    natural Number_of_episodes 40
    positive Learning_rate 0.30
    positive Discount_factor 0.90
    real Epsilon 0.20
    real Target_rupture_ratio 0.25
    positive Lookback_window 0.6
    positive Stutter_block_duration 0.05
    positive Crossfade_ms 4
    integer Random_seed 0
    boolean Draw_summary 1
    boolean Play_result 1
endform

# ============================================================
# PRESET LOGIC
# ============================================================
if preset = 2
    frame_duration = 0.350
    number_of_episodes = 25
    learning_rate = 0.15
    discount_factor = 0.90
    epsilon = 0.08
    target_rupture_ratio = 0.08
    lookback_window = 1.2
    stutter_block_duration = 0.12
    crossfade_ms = 8
    presetName$ = "GentleContinuity"
elsif preset = 3
    frame_duration = 0.100
    number_of_episodes = 50
    learning_rate = 0.30
    discount_factor = 0.92
    epsilon = 0.20
    target_rupture_ratio = 0.35
    lookback_window = 0.6
    stutter_block_duration = 0.06
    crossfade_ms = 5
    presetName$ = "BalancedContrast"
elsif preset = 4
    frame_duration = 0.030
    number_of_episodes = 65
    learning_rate = 0.35
    discount_factor = 0.88
    epsilon = 0.25
    target_rupture_ratio = 0.55
    lookback_window = 0.35
    stutter_block_duration = 0.03
    crossfade_ms = 3
    presetName$ = "RuptureCascade"
elsif preset = 5
    frame_duration = 0.005
    number_of_episodes = 80
    learning_rate = 0.45
    discount_factor = 0.85
    epsilon = 0.35
    target_rupture_ratio = 0.50
    lookback_window = 0.15
    stutter_block_duration = 0.008
    crossfade_ms = 1.5
    presetName$ = "GranularFlicker"
else
    presetName$ = "Custom"
endif

# ============================================================
# VALIDATION AND SETUP
# ============================================================
warnLines$ = ""

if frame_duration < 0.005
    frame_duration = 0.005
    warnLines$ = warnLines$ + "  ! Frame duration < 5 ms -> 5 ms" + newline$
endif
if frame_duration > 1.5
    frame_duration = 1.5
    warnLines$ = warnLines$ + "  ! Frame duration > 1500 ms -> 1500 ms" + newline$
endif
if learning_rate > 1
    learning_rate = 1
    warnLines$ = warnLines$ + "  ! Learning rate > 1 -> 1" + newline$
endif
if discount_factor > 0.999
    discount_factor = 0.999
    warnLines$ = warnLines$ + "  ! Discount factor > 0.999 -> 0.999" + newline$
endif
if epsilon < 0
    epsilon = 0
endif
if epsilon > 1
    epsilon = 1
    warnLines$ = warnLines$ + "  ! Epsilon > 1 -> 1" + newline$
endif
if target_rupture_ratio < 0
    target_rupture_ratio = 0
endif
if target_rupture_ratio > 1
    target_rupture_ratio = 1
    warnLines$ = warnLines$ + "  ! Target rupture ratio > 1 -> 1" + newline$
endif
if lookback_window < 0.01
    lookback_window = 0.01
    warnLines$ = warnLines$ + "  ! Lookback window < 10 ms -> 10 ms" + newline$
endif
if lookback_window > 10
    lookback_window = 10
    warnLines$ = warnLines$ + "  ! Lookback window > 10 s -> 10 s" + newline$
endif
if stutter_block_duration < 0.002
    stutter_block_duration = 0.002
    warnLines$ = warnLines$ + "  ! Stutter block duration < 2 ms -> 2 ms" + newline$
endif
if stutter_block_duration > lookback_window
    stutter_block_duration = lookback_window
    warnLines$ = warnLines$ + "  ! Stutter block duration > lookback window -> clamped" + newline$
endif
if crossfade_ms < 0.1
    crossfade_ms = 0.1
endif
if crossfade_ms > 1000 * stutter_block_duration / 4
    crossfade_ms = 1000 * stutter_block_duration / 4
    warnLines$ = warnLines$ + "  ! Crossfade > 1/4 of the block -> clamped to block/4" + newline$
endif

# A seed of 0 keeps the old behaviour: a different render every run.
if random_seed <> 0
    random_initializeWithSeedUnsafelyButPredictably: random_seed
endif

selectObject: snd
dur = Get total duration
xmin = Get start time
fs = Get sampling frequency
nChannels = Get number of channels
totalSamples = Get number of samples
peakOrig = Get absolute extremum: 0, 0, "None"
if peakOrig <= 0
    peakOrig = 1
endif
clipThresh = 0.55 * peakOrig
clipSpan = peakOrig - clipThresh

# Quantize the frame grid to whole samples so frame boundaries and
# the per-sample action lookup stay sample-exact.
frameSamples = round(frame_duration * fs)
if frameSamples < 1
    frameSamples = 1
endif
frameDurSec = frameSamples / fs
nFrames = floor(totalSamples / frameSamples)
if nFrames < 3
    exitScript: "Sound too short for the selected frame duration; use a shorter frame or a longer sound."
endif

streakThreshFrames = round(0.4 / frameDurSec)
if streakThreshFrames < 3
    streakThreshFrames = 3
endif

# ============================================================
# 1. ENVELOPE ANALYSIS (fixed once, shared by every episode)
# ============================================================
if nChannels > 1
    selectObject: snd
    monoSnd = Convert to mono
    Rename: "monoAnalysis"
else
    selectObject: snd
    monoSnd = Copy: "monoAnalysis"
endif

selectObject: monoSnd
rectSnd = Copy: "rectified"
Formula: "abs(self)"

selectObject: rectSnd
envSnd = Filter (pass Hann band): 0, 20, 2

env# = zero#(nFrames)
selectObject: envSnd
envMaxVal = 0
for i from 1 to nFrames
    tCenter = xmin + (i - 0.5) * frameDurSec
    env#[i] = Get value at time: 1, tCenter, "Cubic"
    if env#[i] > envMaxVal
        envMaxVal = env#[i]
    endif
endfor
if envMaxVal <= 0
    envMaxVal = 1
endif

adE# = zero#(nFrames)
sumAbsDelta = 0
for i from 2 to nFrames
    adE#[i] = abs(env#[i] - env#[i-1])
    sumAbsDelta = sumAbsDelta + adE#[i]
endfor
tau = sumAbsDelta / (nFrames - 1)

# tau is a MEAN of absolute deltas, so it is purely relative: on a
# perfectly steady tone it collapses onto filter ripple and classified
# 6.7% of frames as "Rupture" out of numerical noise. An absolute floor
# tied to the envelope's own scale keeps a steady sound classified as
# steady.
tauFloor = 0.0005 * envMaxVal
if tau < tauFloor
    tau = tauFloor
    warnLines$ = warnLines$ + "  ! Envelope is near-static; tau raised to its floor" + newline$
endif

state# = zero#(nFrames)
nState0 = 0
nState1 = 0
nState2 = 0
for i from 1 to nFrames
    if i = 1
        state#[i] = 0
    elsif adE#[i] < tau
        state#[i] = 0
    elsif adE#[i] < 2 * tau
        state#[i] = 1
    else
        state#[i] = 2
    endif
    if state#[i] = 0
        nState0 = nState0 + 1
    elsif state#[i] = 1
        nState1 = nState1 + 1
    else
        nState2 = nState2 + 1
    endif
endfor

# ============================================================
# 2. Q-LEARNING (36 Markov states x 4 actions)
# ============================================================
nStates = 36
ratioMargin = 0.05

# The state index packs the three observable parts of the situation.
# All of them appear in the reward below, which is what makes the
# reward learnable at all.
procedure stateIndex: .vClass, .contStreak, .ruptStreak, .ruptCount, .totCount
    if .ruptStreak > 0
        if .ruptStreak >= streakThreshFrames
            .streakBucket = 3
        else
            .streakBucket = 2
        endif
    else
        if .contStreak >= streakThreshFrames
            .streakBucket = 1
        else
            .streakBucket = 0
        endif
    endif
    if .totCount > 0
        .ratio = .ruptCount / .totCount
    else
        .ratio = 0
    endif
    if .ratio < target_rupture_ratio - ratioMargin
        .ratioBucket = 0
    elsif .ratio > target_rupture_ratio + ratioMargin
        .ratioBucket = 2
    else
        .ratioBucket = 1
    endif
    .idx = .vClass * 12 + .streakBucket * 3 + .ratioBucket
endproc

procedure argmaxRow: .row
    .bestA = 0
    .bestQ = q##[.row, 1]
    for .c from 2 to 4
        if q##[.row, .c] > .bestQ
            .bestQ = q##[.row, .c]
            .bestA = .c - 1
        endif
    endfor
endproc

procedure maxRow: .row
    .best = q##[.row, 1]
    for .c from 2 to 4
        if q##[.row, .c] > .best
            .best = q##[.row, .c]
        endif
    endfor
endproc

# Greedy walk over the fixed envelope-class sequence. Because the state
# carries streak and ratio, the same envelope class can draw different
# actions at different points in the sound.
procedure rollout: .store
    .contStreak = 0
    .ruptStreak = 0
    .ruptCount = 0
    .totCount = 0
    for .i from 1 to nFrames
        @stateIndex: state#[.i], .contStreak, .ruptStreak, .ruptCount, .totCount
        @argmaxRow: stateIndex.idx + 1
        .a = argmaxRow.bestA
        if .store = 1
            actionPerFrame#[.i] = .a
        endif
        .totCount = .totCount + 1
        if .a > 0
            .ruptCount = .ruptCount + 1
            .ruptStreak = .ruptStreak + 1
            .contStreak = 0
        else
            .contStreak = .contStreak + 1
            .ruptStreak = 0
        endif
    endfor
    .ratio = .ruptCount / .totCount
endproc

q## = zero##(nStates, 4)
actionPerFrame# = zero#(nFrames)
visited# = zero#(nStates)

curveEp# = zero#(number_of_episodes + 1)
curveVal# = zero#(number_of_episodes + 1)
nCurve = 0
rolloutEvery = round(number_of_episodes / 25)
if rolloutEvery < 1
    rolloutEvery = 1
endif

# Episode 0: the greedy ratio of the untrained table, so the curve
# starts from where the agent began rather than after its first pass.
@rollout: 0
nCurve = 1
curveEp#[1] = 0
curveVal#[1] = rollout.ratio

for episode from 1 to number_of_episodes
    # Exploration decays to zero so the final table is read greedily
    # from a converged policy rather than from a still-noisy one.
    epsEp = epsilon * (1 - (episode - 1) / number_of_episodes)

    contStreak = 0
    ruptStreak = 0
    ruptureCount = 0
    totalCount = 0

    for i from 1 to nFrames
        @stateIndex: state#[i], contStreak, ruptStreak, ruptureCount, totalCount
        s = stateIndex.idx
        streakBucketNow = stateIndex.streakBucket
        ratioBucketNow = stateIndex.ratioBucket
        visited#[s+1] = visited#[s+1] + 1

        if randomUniform(0, 1) < epsEp
            a = randomInteger(0, 3)
        else
            @argmaxRow: s + 1
            a = argmaxRow.bestA
        endif

        # --- reward: every term below is a function of the CURRENT
        # state and the action, so the agent can act on all of it ---
        totalCount = totalCount + 1
        if a > 0
            ruptureCount = ruptureCount + 1
        endif
        currentRatio = ruptureCount / totalCount
        reward = -abs(currentRatio - target_rupture_ratio)

        # Push the running ratio toward the target
        if ratioBucketNow = 0 and a > 0
            reward = reward + 0.15
        endif
        if ratioBucketNow = 2 and a = 0
            reward = reward + 0.15
        endif

        # Structural contrast
        if a > 0
            if streakBucketNow = 1
                reward = reward + 0.6
            endif
            if streakBucketNow = 3
                reward = reward - 0.4
            endif
            ruptStreak = ruptStreak + 1
            contStreak = 0
        else
            if streakBucketNow = 3
                reward = reward + 0.6
            endif
            contStreak = contStreak + 1
            ruptStreak = 0
        endif

        # Mild alignment with the envelope itself
        if state#[i] = 0 and a = 0
            reward = reward + 0.05
        elsif state#[i] = 2 and a > 0
            reward = reward + 0.05
        endif

        # Rupture-flavour context. This term is intentionally small so
        # placement and target-density rewards remain dominant, while
        # the three non-Keep actions can still acquire different Q
        # values in the same Markov state.
        if a = 1 and state#[i] = 0
            reward = reward + 0.035
        elsif a = 2 and state#[i] = 1
            reward = reward + 0.035
        elsif a = 3 and state#[i] = 2
            reward = reward + 0.035
        endif

        # --- Bellman update against the NEXT full state ---
        if i < nFrames
            vNext = state#[i+1]
        else
            vNext = state#[i]
        endif
        @stateIndex: vNext, contStreak, ruptStreak, ruptureCount, totalCount
        @maxRow: stateIndex.idx + 1
        maxQNext = maxRow.best
        q##[s+1, a+1] = q##[s+1, a+1] + learning_rate * (reward + discount_factor * maxQNext - q##[s+1, a+1])
    endfor

    if episode mod rolloutEvery = 0 or episode = number_of_episodes
        @rollout: 0
        nCurve = nCurve + 1
        curveEp#[nCurve] = episode
        curveVal#[nCurve] = rollout.ratio
    endif
endfor

# Final greedy policy, stored per frame
@rollout: 1
finalRuptureRatio = rollout.ratio

nVisited = 0
for r from 1 to nStates
    if visited#[r] > 0
        nVisited = nVisited + 1
    endif
endfor

# Q-table written out as a Matrix for inspection, then removed again.
qTable = Create Matrix: "Q_table", 1, 4, 4, 1, 1, 1, nStates, nStates, 1, 1, "0"
for r from 1 to nStates
    for c from 1 to 4
        val = q##[r, c]
        Formula: "if row = 'r' and col = 'c' then 'val' else self fi"
    endfor
endfor

# ============================================================
# 3. RUPTURE RUNS
# ============================================================
lookbackSamples = round(lookback_window * fs)
if lookbackSamples < 1
    lookbackSamples = 1
endif
blockLenWanted = round(stutter_block_duration * fs)
if blockLenWanted < 1
    blockLenWanted = 1
endif
xfWanted = round(crossfade_ms / 1000 * fs)
if xfWanted < 1
    xfWanted = 1
endif

# A hard floor on block length. v1.1 let a block shrink to a single
# sample, which is a DC level, and to a few dozen samples, which is a
# buzz. Below about 4 ms nothing reads as a repeat.
minBlock = round(0.004 * fs)
if minBlock > floor(totalSamples / 8)
    minBlock = floor(totalSamples / 8)
endif
if minBlock < 8
    minBlock = 8
endif

frameRunStart# = zero#(nFrames + 1)
frameRunEnd# = zero#(nFrames + 1)
frameBlockStart# = zero#(nFrames + 1)
frameBlockLen# = zero#(nFrames + 1)
frameRunAction# = zero#(nFrames + 1)
frameXfade# = zero#(nFrames + 1)

nRuns = 0
i = 1
while i <= nFrames
    if actionPerFrame#[i] > 0
        runStartFrame = i
        runAction = actionPerFrame#[i]

        j = i
        keepLooking = 1
        while keepLooking = 1
            if j > nFrames
                keepLooking = 0
            elsif actionPerFrame#[j] = 0
                keepLooking = 0
            elsif actionPerFrame#[j] <> runAction
                keepLooking = 0
            else
                j = j + 1
            endif
        endwhile
        runEndFrame = j - 1

        runStartSample = (runStartFrame - 1) * frameSamples + 1
        runEndSample = runEndFrame * frameSamples
        if runEndSample > totalSamples
            runEndSample = totalSamples
        endif
        runLen = runEndSample - runStartSample + 1

        blockLen = blockLenWanted
        if blockLen < minBlock
            blockLen = minBlock
        endif
        if blockLen > floor(totalSamples / 2)
            blockLen = floor(totalSamples / 2)
        endif

        xf = xfWanted
        if xf > floor(blockLen / 4)
            xf = floor(blockLen / 4)
        endif
        if xf > floor(runLen / 4)
            xf = floor(runLen / 4)
        endif
        if xf < 1
            xf = 1
        endif

        # Where does the looped block come from? Behind the run when
        # there is enough history; otherwise the run loops its OWN
        # opening block. v1.1 instead shrank the block to fit the
        # available history, which at the head of a file meant a block
        # of one sample and a DC output.
        if runStartSample - 1 >= blockLen
            lowBound = runStartSample - lookbackSamples
            if lowBound < 1
                lowBound = 1
            endif
            highBound = runStartSample - blockLen
            if highBound < lowBound
                highBound = lowBound
            endif
            blockStart = randomInteger(lowBound, highBound)
        else
            blockStart = runStartSample
        endif

        # The loop crossfade reads one block-plus-fade ahead, so keep
        # that read inside the sound.
        if blockStart + blockLen + xf > totalSamples
            blockStart = totalSamples - blockLen - xf
        endif
        if blockStart < 1
            blockStart = 1
        endif

        for k from runStartFrame to runEndFrame
            frameRunStart#[k] = runStartSample
            frameRunEnd#[k] = runEndSample
            frameBlockStart#[k] = blockStart
            frameBlockLen#[k] = blockLen
            frameRunAction#[k] = runAction
            frameXfade#[k] = xf
        endfor

        nRuns = nRuns + 1
        i = runEndFrame + 1
    else
        i = i + 1
    endif
endwhile

# ============================================================
# 4. SYNTHESIS (three whole-sound passes)
# ============================================================
# Formula text is assembled from fragments, so the frame-index lookup
# is written once here instead of a dozen times inside one unreadable
# string.
fi$ = "min(nFrames+1,floor((col-1)/frameSamples)+1)"
rs$ = "frameRunStart#[" + fi$ + "]"
re$ = "frameRunEnd#[" + fi$ + "]"
bs$ = "frameBlockStart#[" + fi$ + "]"
bl$ = "frameBlockLen#[" + fi$ + "]"
ac$ = "frameRunAction#[" + fi$ + "]"
xf$ = "frameXfade#[" + fi$ + "]"

# Position inside the looped block, and its mirror for Stutter+Reverse
pf$ = "((col-" + rs$ + ") mod " + bl$ + ")"
pr$ = "(" + bl$ + "-1-" + pf$ + ")"
pp$ = "(if " + ac$ + "=2 then " + pr$ + " else " + pf$ + " fi)"

headS$ = "Sound_RL_SourceRef[row," + bs$ + "+" + pp$ + "]"
tailS$ = "Sound_RL_SourceRef[row," + bs$ + "+" + bl$ + "+" + pp$ + "]"

selectObject: snd
sourceRef = Copy: "RL_SourceRef"

# Pass 1 - the looped block, with an equal-gain crossfade across the
# wrap so a repeat does not click every blockLen samples.
selectObject: snd
stutSnd = Copy: "RL_Stutter"
Formula: "if " + rs$ + " = 0 then self else "
... + "if " + pf$ + " < " + xf$ + " then "
... + headS$ + "*(" + pf$ + "/" + xf$ + ") + " + tailS$ + "*(1-" + pf$ + "/" + xf$ + ") "
... + "else " + headS$ + " fi fi"

# Pass 2 - the action's flavour. Reverse is handled in pass 1 by
# reading the block backwards. Clip uses a soft knee: samples below
# 55% of the source peak are untouched, and only the upper range is
# progressively saturated with a tanh curve.
selectObject: stutSnd
Formula: "if " + ac$ + " = 3 then if abs(self) <= " + fixed$(clipThresh, 9)
... + " then self else if self > 0 then " + fixed$(clipThresh, 9)
... + " + " + fixed$(clipSpan, 9) + " * tanh((self-" + fixed$(clipThresh, 9)
... + ")/" + fixed$(clipSpan, 9) + ") else -" + fixed$(clipThresh, 9)
... + " - " + fixed$(clipSpan, 9) + " * tanh((-self-" + fixed$(clipThresh, 9)
... + ")/" + fixed$(clipSpan, 9) + ") fi fi else self fi"

# Pass 3 - the run mask, fading in and out over the crossfade length
# so run boundaries blend with the dry signal instead of splicing.
selectObject: snd
maskSnd = Copy: "RL_Mask"
Formula: "if " + rs$ + " = 0 then 0 else "
... + "max(0,min(1, min((col-" + rs$ + "+1)/" + xf$ + ",(" + re$ + "-col+1)/" + xf$ + "))) fi"

selectObject: snd
outSnd = Copy: sndName$ + "_RuptureAgent_" + presetName$
Formula: "self*(1-Sound_RL_Mask[1,col]) + Sound_RL_Stutter[row,col]*Sound_RL_Mask[1,col]"

selectObject: outSnd
outPeak = Get absolute extremum: 0, 0, "None"

nKeep = 0
nAct1 = 0
nAct2 = 0
nAct3 = 0
for i from 1 to nFrames
    if actionPerFrame#[i] = 0
        nKeep = nKeep + 1
    elsif actionPerFrame#[i] = 1
        nAct1 = nAct1 + 1
    elsif actionPerFrame#[i] = 2
        nAct2 = nAct2 + 1
    else
        nAct3 = nAct3 + 1
    endif
endfor

# ============================================================
# 5. VISUALIZATION
# ============================================================
procedure drawSummary
    Erase all
    canvasH = 8.10
    Select outer viewport: 0, 8, 0, canvasH

    axMax = 1.1 * envMaxVal

    # --- Title strip ---
    # Font size BEFORE the viewport selection: Praat derives a panel's
    # inner margins from the current font, so a change made afterwards
    # silently re-derives a wider frame and shifts what is drawn next.
    Font size: 12
    Select outer viewport: 0, 8, 0, 0.52
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.70, "half", "##RL Rupture Agent v2.1.2##"

    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.22, "half",
    ... replace$(sndName$, "_", "\_ ", 0)
    ... + "   |   " + presetName$
    ... + "   |   " + string$(nFrames) + " frames x " + fixed$(1000*frameDurSec,1) + " ms"
    ... + "   |   " + string$(number_of_episodes) + " episodes"
    ... + "   |   target rupture " + fixed$(100*target_rupture_ratio,0) + "\% "

    # --- Panel A: envelope over the envelope-class background ---
    Font size: 7
    Select outer viewport: 0, 8, 0.60, 3.35
    Select inner viewport: 0.75, 7.70, 0.85, 3.00
    Axes: 0, dur, 0, axMax
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, dur, 0, axMax
    for i from 1 to nFrames
        t0 = (i - 1) * frameDurSec
        t1 = i * frameDurSec
        if state#[i] = 0
            stateColour$ = "{0.85, 0.92, 0.85}"
        elsif state#[i] = 1
            stateColour$ = "{0.96, 0.90, 0.72}"
        else
            stateColour$ = "{0.95, 0.78, 0.78}"
        endif
        Paint rectangle: stateColour$, t0, t1, 0, axMax
    endfor

    Select inner viewport: 0.75, 7.70, 0.85, 3.00
    Axes: 0, dur, 0, axMax
    Colour: "{0.20, 0.30, 0.55}"
    Line width: 1.6
    for i from 2 to nFrames
        t0 = (i - 1.5) * frameDurSec
        t1 = (i - 0.5) * frameDurSec
        Draw line: t0, env#[i-1], t1, env#[i]
    endfor
    Line width: 1

    Font size: 6
    Select inner viewport: 0.75, 7.70, 0.85, 3.00
    Axes: 0, dur, 0, axMax
    Colour: "{0.30, 0.30, 0.30}"
    Text: dur * 0.995, "right", axMax * 0.95, "half",
    ... "background: green = Continuity, amber = Moderate, red = Rupture"

    Font size: 7
    Select inner viewport: 0.75, 7.70, 0.85, 3.00
    Axes: 0, dur, 0, axMax
    Colour: "Black"
    Draw inner box
    @niceStep: dur
    Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
    @niceStep: axMax
    Marks left every: 1, niceStep.step, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"
    Text left: "yes", "envelope"
    Text top: "no", "##Envelope and envelope-class states##"

    # --- Panel B: the REALISED run structure ---
    # v1.1 drew policy[state] per frame, which for a state-only policy
    # was the panel above in different colours. With a policy that has
    # memory this is genuinely new information, and the run extents are
    # what actually determines what is heard.
    Font size: 7
    Select outer viewport: 0, 8, 3.35, 5.05
    Select inner viewport: 0.75, 7.70, 3.60, 4.55
    Axes: 0, dur, 0, 1
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, dur, 0, 1
    for i from 1 to nFrames
        t0 = (i - 1) * frameDurSec
        t1 = i * frameDurSec
        aHere = actionPerFrame#[i]
        if aHere = 0
            actColour$ = "{0.88, 0.88, 0.88}"
        elsif aHere = 1
            actColour$ = "{0.20, 0.20, 0.20}"
        elsif aHere = 2
            actColour$ = "{0.30, 0.45, 0.80}"
        else
            actColour$ = "{0.82, 0.24, 0.20}"
        endif
        Paint rectangle: actColour$, t0, t1, 0, 1
    endfor

    # Where each run's looped block was taken from
    Select inner viewport: 0.75, 7.70, 3.60, 4.55
    Axes: 0, dur, 0, 1
    Colour: "{0.10, 0.55, 0.30}"
    Line width: 1
    for i from 1 to nFrames
        if frameRunStart#[i] > 0 and (i = 1 or frameRunStart#[i] <> frameRunStart#[i-1])
            tRun = (frameRunStart#[i] - 1) / fs
            tSrc = (frameBlockStart#[i] - 1) / fs
            Draw line: tSrc, 0.12, tRun, 0.12
            Paint circle (mm): "{0.10, 0.55, 0.30}", tSrc, 0.12, 1.0
        endif
    endfor

    Font size: 7
    Select inner viewport: 0.75, 7.70, 3.60, 4.55
    Axes: 0, dur, 0, 1
    Colour: "Black"
    Draw inner box
    @niceStep: dur
    Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"
    Text left: "no", "action"
    Text top: "no", "##Realised actions and rupture runs##"

    # Legend below the panel, not floating above it. v1.1 placed this
    # at y = 1.28 on a 0..1 axis, which landed at 3.54 in - inside the
    # panel above, whose inner edge was at 3.53.
    Font size: 6
    Select outer viewport: 0, 8, 4.72, 5.02
    Select inner viewport: 0.75, 7.70, 4.78, 4.96
    Axes: 0, 1, 0, 1
    Colour: "{0.30, 0.30, 0.30}"
    Text: 0.0, "left", 0.5, "half",
    ... "grey = Keep    black = Stutter    blue = Stutter+Reverse    red = Stutter+Clip"
    Colour: "{0.10, 0.55, 0.30}"
    Text: 1.0, "right", 0.5, "half", "green = where each run's block was copied from"

    # --- Panel C: training curve ---
    Font size: 7
    Select outer viewport: 0, 8, 5.05, 6.95
    Select inner viewport: 0.75, 7.70, 5.30, 6.45
    curveTop = target_rupture_ratio * 1.6
    for i from 1 to nCurve
        if curveVal#[i] * 1.25 > curveTop
            curveTop = curveVal#[i] * 1.25
        endif
    endfor
    if curveTop < 0.15
        curveTop = 0.15
    endif
    if curveTop > 1
        curveTop = 1
    endif
    Axes: 0, number_of_episodes, 0, curveTop
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, number_of_episodes, 0, curveTop

    Select inner viewport: 0.75, 7.70, 5.30, 6.45
    Axes: 0, number_of_episodes, 0, curveTop
    Colour: "{0.25, 0.65, 0.30}"
    Line width: 1.5
    Dashed line
    Draw line: 0, target_rupture_ratio, number_of_episodes, target_rupture_ratio
    Solid line
    Line width: 1

    Select inner viewport: 0.75, 7.70, 5.30, 6.45
    Axes: 0, number_of_episodes, 0, curveTop
    Colour: "{0.20, 0.30, 0.55}"
    Line width: 1.5
    for i from 2 to nCurve
        Draw line: curveEp#[i-1], min(curveVal#[i-1], curveTop),
        ... curveEp#[i], min(curveVal#[i], curveTop)
    endfor
    Line width: 1
    for i from 1 to nCurve
        if curveVal#[i] <= curveTop
            Paint circle (mm): "{0.20, 0.30, 0.55}", curveEp#[i], curveVal#[i], 0.9
        endif
    endfor

    Font size: 6
    Select inner viewport: 0.75, 7.70, 5.30, 6.45
    Axes: 0, number_of_episodes, 0, curveTop
    Colour: "{0.25, 0.65, 0.30}"
    Text: number_of_episodes * 0.99, "right", curveTop * 0.94, "half",
    ... "dashed = Target\_ rupture\_ ratio"

    Font size: 7
    Select inner viewport: 0.75, 7.70, 5.30, 6.45
    Axes: 0, number_of_episodes, 0, curveTop
    Colour: "Black"
    Draw inner box
    @niceStep: number_of_episodes
    Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
    @niceStep: curveTop
    Marks left every: 1, niceStep.step, "yes", "yes", "no"
    Text bottom: "yes", "training episode"
    Text left: "yes", "rupture ratio"
    Text top: "no", "##Greedy rupture ratio during training##"

    # --- Summary strip ---
    Font size: 7
    Select outer viewport: 0, 8, 6.95, 7.95
    Select inner viewport: 0.60, 7.70, 7.05, 7.85
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1

    Select inner viewport: 0.60, 7.70, 7.05, 7.85
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.02, "left", 0.84, "half", "##Summary##"

    Font size: 6
    Select inner viewport: 0.60, 7.70, 7.05, 7.85
    Axes: 0, 1, 0, 1
    Colour: "{0.28, 0.28, 0.28}"
    Text: 0.02, "left", 0.60, "half",
    ... "States  cont " + fixed$(100*nState0/nFrames,1) + "\% "
    ... + "  mod " + fixed$(100*nState1/nFrames,1) + "\% "
    ... + "  rupt " + fixed$(100*nState2/nFrames,1) + "\% "
    ... + "    tau " + fixed$(tau,6)
    ... + "    visited " + string$(nVisited) + "/" + string$(nStates) + " states"
    Text: 0.02, "left", 0.38, "half",
    ... "Actions  Keep " + string$(nKeep)
    ... + "   Stutter " + string$(nAct1)
    ... + "   +Reverse " + string$(nAct2)
    ... + "   +Clip " + string$(nAct3)
    ... + "    runs " + string$(nRuns)
    ... + "    block " + fixed$(1000*stutter_block_duration,0) + " ms"
    ... + "    crossfade " + fixed$(crossfade_ms,1) + " ms"
    Text: 0.02, "left", 0.16, "half",
    ... "Final rupture ratio " + fixed$(100*finalRuptureRatio,1) + "\% "
    ... + "  -  target " + fixed$(100*target_rupture_ratio,0) + "\% "
    ... + "    peak " + fixed$(outPeak,3)
    ... + "    seed " + string$(random_seed)

    Select inner viewport: 0.60, 7.70, 7.05, 7.85
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Draw rectangle: 0, 1, 0, 1

    Select outer viewport: 0, 8, 0, canvasH
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endproc

procedure niceStep: .span
    .raw = .span / 5
    if .raw <= 0
        .step = 1
    else
        .mag = 10 ^ floor(log10(.raw))
        .n = .raw / .mag
        if .n < 1.5
            .step = .mag
        elsif .n < 3.5
            .step = 2 * .mag
        elsif .n < 7.5
            .step = 5 * .mag
        else
            .step = 10 * .mag
        endif
    endif
endproc

if draw_summary
    @drawSummary
endif

# ============================================================
# OUTPUT
# ============================================================
# Each run owns the Info report: discard text left by previous scripts/runs.
clearinfo
appendInfoLine: ""
appendInfoLine: "=== RL Rupture Agent v2.1.2: COMPLETE ==="
appendInfoLine: "Preset: ", presetName$
appendInfoLine: "Source: ", sndName$, " | ", fixed$(dur,2), " s | ", fs, " Hz | ", nChannels, " ch"
appendInfoLine: "Frames: ", nFrames, " x ", fixed$(1000*frameDurSec,1), " ms | episodes: ", number_of_episodes
appendInfoLine: "Seed: ", random_seed, " (0 = unseeded, render differs every run)"
appendInfoLine: "Stutter synthesis -> lookback ", fixed$(lookback_window,3), " s | block ", fixed$(stutter_block_duration,3), " s | crossfade ", fixed$(crossfade_ms,1), " ms"
appendInfoLine: "Auto-derived envelope-velocity threshold (tau): ", fixed$(tau,6)
appendInfoLine: "Envelope classes -> Continuity ", fixed$(100*nState0/nFrames,1), "%  Moderate ", fixed$(100*nState1/nFrames,1), "%  Rupture ", fixed$(100*nState2/nFrames,1), "%"
appendInfoLine: "Q-table: ", nStates, " states x 4 actions | states visited during training: ", nVisited
appendInfoLine: "Realised actions -> Keep ", nKeep, " | Stutter ", nAct1, " | Stutter+Reverse ", nAct2, " | Stutter+Clip ", nAct3
appendInfoLine: "Rupture runs: ", nRuns
appendInfoLine: "Rupture ratio of the greedy policy: ", fixed$(100*finalRuptureRatio,1), "%  (target ", fixed$(100*target_rupture_ratio,1), "%)"
appendInfoLine: "Output peak: ", fixed$(outPeak,4)
if warnLines$ <> ""
    appendInfoLine: ""
    appendInfoLine: "Adjustments made during processing:"
    appendInfo: warnLines$
endif

removeObject: monoSnd, rectSnd, envSnd, qTable, sourceRef, stutSnd, maskSnd
selectObject: outSnd

if play_result
    appendInfoLine: "Playing..."
    Play
endif
