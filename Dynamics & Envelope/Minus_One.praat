# ============================================================
# Praat AudioTools - Minus_One.praat
# Minus 1
# Complementary silence recomposition
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.3 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# WHAT THIS DOES
#   Finds where the selected Sound is sounding and where it pauses,
#   then builds a second voice of exactly the same length that lives
#   mainly in the source's pauses:
#     - each eligible pause (at least Minimum_silence_duration_s) is an
#       ENTRY OPPORTUNITY for gestures MOVED from the source's own
#       sounding regions (real audio, original speed and pitch);
#     - a gesture may enter while the preceding source sound decays,
#       develop inside the pause, and let its release run briefly into
#       the next source event - within an adaptive overlap margin of at
#       most Maximum_overlap_ms on each side of the pause;
#     - outside the pauses and these margins the new voice is silent.
#   The voice is predominantly complementary, not mechanically so:
#   gestures are kept whole where possible, and a pause may stay partly
#   or wholly empty rather than end in an arbitrary cut.
#   It is not inverse gating - no envelope is inverted.
#   Optional (Continue_until_next_pause): a gesture that enters a pause
#   may keep sounding through the following sounding region of the
#   original, up to the start of the NEXT pause (or the end of the
#   recording) - see step 8.
#
# PIPELINE
#   1. Silence detection with Praat's own To TextGrid (silences),
#      using the threshold (dB below the maximum intensity), the
#      minimum silent and sounding durations and the minimum pitch
#      of the intensity analysis. Stereo is analysed as is: Praat's
#      intensity averages the channels' energies, so channels that
#      cancel when summed do not hide sound.
#   2. Every boundary is converted to a sample edge, so sounding and
#      silent intervals partition the sample grid exactly.
#   3. Pool = the sounding intervals, in order (intervals too short to
#      carry two edge fades, or 10 ms, are left out and reported).
#   4. Overlap margins per pause, from an intensity envelope:
#        before - how far back the preceding sound is already 10 dB
#                 below its local peak (a long decay allows an earlier
#                 entry, an abrupt stop a later one);
#        after  - how long the following sound takes to come within
#                 10 dB of its local peak (a strong attack allows only
#                 a short overlap, a gradual return a longer release).
#      Each margin is at least 15% of Maximum_overlap_ms, at most
#      Maximum_overlap_ms, and never more than half of the sounding
#      stretch shared with the neighbouring pause.
#   5. Gestures, placed one after another from the entry point; a new
#      gesture starts only while at least 80 ms of the pause remain;
#      a source segment enters a given pause only once.
#      For each candidate the planner prefers, in this order:
#        1 the whole rest of the sounding segment fits in the pause;
#        2 it fits when its release continues into the after-margin;
#        3 a cut at an intensity minimum inside the pause that lies at
#          least 12 dB below the gesture's peak (natural release);
#        4 such a cut inside the after-margin;
#        5 the deepest minimum available, with the full release fade
#          (first gesture of a pause only; later gestures that cannot
#          end naturally are not placed, and the rest stays silent).
#      Up to six candidates are compared before the best is taken:
#        Chronological - continues reading the sounding material where
#          the previous gesture stopped; other candidates are the next
#          segment starts, so the source order is kept.
#        Random        - random sounding segments read from their start,
#          never the same segment twice in a row while the pool holds
#          more than one.
#   6. Envelopes: a gesture that ends where its segment ends keeps its
#      own natural decay (only the short Edge_fade_ms); a cut gets a
#      raised-cosine release whose length grows from Edge_fade_ms (deep
#      minimum, 24 dB or more) to Release_duration_ms (shallow or forced
#      cut). Every gesture starts and ends on an exact zero.
#   7. Gestures never overlap each other, so their gains (all <= 1) are
#      never summed: the result cannot exceed the source's peak. They
#      are written into a silent copy of the source's sample grid by
#      index (no interpolation, no resampling).
#   8. Continue_until_next_pause (off by default; when off, steps 4-7
#      are exactly as above). When on:
#        - a pause's window runs from its entry point to the sample
#          before the next pause (the last pause: to the end of the
#          recording) instead of ending Maximum_overlap_ms after it;
#          the early entry before a pause (step 4) is kept for the
#          first pause only, because every later pause may still be
#          sounding with the previous gesture;
#        - a candidate whose source material ends inside the window
#          plays to its own natural end (edge fade only); a candidate
#          with more material than the window plays continuously up to
#          the window end and closes with a short raised-cosine fade
#          (20 ms, never shorter than Edge_fade_ms) that ends exactly
#          on the sample before the next pause, so it never reaches
#          the next placement;
#        - new gestures still start only inside a pause, one after the
#          other: nothing restarts while a gesture is playing, nothing
#          is looped, and once the material of a gesture is exhausted
#          the rest of the window stays silent;
#        - Maximum_overlap_ms no longer limits the after-side.
#   9. Output_mode (applied only after steps 1-8 are finished and
#      verified; the composition itself is never changed):
#        Minus 1 only - <source>_Minus_One (as before; default);
#        Stereo Canon - <source>_Minus_One_Canon only: a stereo Sound
#          whose left channel is the original and whose right channel
#          is the Minus 1 voice, on the same sample grid;
#        Both         - the two objects above.
#      Each voice is the Sound's own samples when it is mono, or
#      Praat's Convert to mono (the mean of the channels) when it is
#      stereo. No gain, normalization, limiting or time shift is
#      applied. The two mono voices are joined with Combine to stereo;
#      the channel order is then verified sample by sample (left =
#      original, right = Minus 1) and, should Praat have joined them
#      in the other order, rewritten by sample index and verified again.
#
# GUARANTEES (checked by the script and reported)
#   - Same sample count, sampling frequency, channel count and time
#     domain as the source; the source itself is not modified.
#   - Every sample outside the eligible pauses and their overlap
#     margins (or continuation windows) is exactly 0, short pauses
#     included.
#   - Every gesture reads inside one sounding segment and writes inside
#     its own pause window; gestures do not overlap; fade lengths fit.
#   - Stereo Canon: 2 channels, same samples, rate and time domain;
#     left = original (mono), right = Minus 1 (mono), exactly.
#   - Output peak <= source peak. No gain change, normalization, pitch
#     shift or time stretch.
#
# METHOD NOTES / LIMITS
#   - Detection follows Praat's intensity contour, which is smoothed
#     over roughly 3.2 / Minimum_pitch_for_silence_Hz seconds, so the
#     detected sounding intervals reach slightly beyond the audible
#     sound (about 10-15 ms at 100 Hz).
#   - Release points are intensity minima (same smoothing), i.e. phrase-
#     level dips, not phoneme or note segmentation.
#   - Maximum_overlap_ms = 0 gives a strict complement: nothing sounds
#     outside the pauses (with Continue_until_next_pause off).
#   - A recording that is digital silence, or too short for the
#     intensity analysis (under 6.4 / Minimum_pitch_for_silence_Hz
#     seconds), gives a silent output of the same length, with the
#     reason in the Info window.
#   - Random_seed 0 draws a seed from Praat's unpredictable generator
#     and reports it, so any Random result can be reproduced.
# ============================================================

# === Input Validation ===
nSelectedSounds = numberOfSelected("Sound")
if nSelectedSounds <> 1
    exitScript: "Please select exactly one Sound object."
endif

snd = selected("Sound")
sndName$ = selected$("Sound")

# Changelog v1.3 (2026):
#   - Output_mode: Minus 1 only (default) | Stereo Canon | Both.
#     Stereo Canon = L original, R Minus 1, same timeline, no gain
#     change; channel assignment verified sample by sample.
# Changelog v1.2 (2026):
#   - Continue_until_next_pause (default off; off = v1.1 behaviour,
#     bit-identical): gestures may continue through the following
#     sounding region up to the next pause, with a short boundary fade.
# Changelog v1.1 (2026):
#   - Natural gestural completion: pauses are entry opportunities, not
#     containers to be filled edge to edge; gestures are kept whole or
#     cut at intensity minima, and a pause may stay partly empty.
#   - Controlled overlap: adaptive margins (Maximum_overlap_ms) let a
#     gesture enter during the preceding decay and release into the
#     next source event.
#   - Release_duration_ms: gradual raised-cosine release for cuts that
#     do not fall on a natural decay.
#   - Crossfade_duration_ms renamed Edge_fade_ms (gestures no longer
#     crossfade; they abut or are separated by silence).
#   - Verification, Info report and complement map updated to the new
#     invariants (no sound outside pause windows; overlap reported).
# Changelog v1.0 (2026):
#   - Initial release.
#
form Minus One v1.3
    comment Complementary silence recomposition - natural gestures
    positive Silence_threshold_dB 25.0
    positive Minimum_silence_duration_s 0.15
    positive Minimum_sounding_duration_s 0.08
    positive Minimum_pitch_for_silence_Hz 100.0
    optionmenu Selection_mode: 1
        option Chronological
        option Random
    real Maximum_overlap_ms 150.0
    boolean Continue_until_next_pause 0
    optionmenu Output_mode: 1
        option Minus 1 only
        option Stereo Canon
        option Both
    real Release_duration_ms 120.0
    real Edge_fade_ms 5.0
    integer Random_seed 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

warnLines$ = ""
usedSeed = 0
if selection_mode = 1
    modeName$ = "Chronological"
else
    modeName$ = "Random"
endif

if edge_fade_ms < 0
    edge_fade_ms = 0
    warnLines$ = warnLines$ + "  ! Edge_fade_ms < 0 -> 0." + newline$
endif
if edge_fade_ms = 0
    warnLines$ = warnLines$ + "  ! Edge_fade_ms = 0: gestures with a natural start or end have no fade there; clicks are possible." + newline$
endif
if maximum_overlap_ms < 0
    maximum_overlap_ms = 0
    warnLines$ = warnLines$ + "  ! Maximum_overlap_ms < 0 -> 0 (strict complement)." + newline$
endif
if release_duration_ms < edge_fade_ms
    release_duration_ms = edge_fade_ms
    warnLines$ = warnLines$ + "  ! Release_duration_ms raised to Edge_fade_ms (" + fixed$(edge_fade_ms, 1) + " ms)." + newline$
endif

clearinfo

# ============================================================
# BASIC SOUND GEOMETRY
# ============================================================
selectObject: snd
sndXmin = Get start time
sndXmax = Get end time
dur = sndXmax - sndXmin
fs = Get sampling frequency
nCh = Get number of channels
nSamp = Get number of samples
x1 = Get time from sample number: 1
dx = 1 / fs
srcPeak = Get absolute extremum: 0, 0, "None"

if dur <= 0 or nSamp < 1
    exitScript: "Selected Sound has no samples."
endif

fadeReq = round(edge_fade_ms / 1000 * fs)
relReq = max(fadeReq, round(release_duration_ms / 1000 * fs))
ovMax = round(maximum_overlap_ms / 1000 * fs)
contMode = continue_until_next_pause
# short boundary fade for gestures that run up to the next pause
bndFade = max(fadeReq, round(0.020 * fs))
minUsable = max(2 * fadeReq, round(0.010 * fs))
if minUsable < 2
    minUsable = 2
endif
minPauseSamp = max(1, round(minimum_silence_duration_s * fs))

# ============================================================
# OUTPUT BUFFER: a silent copy of the source's own sample grid
# (same samples, rate, channels and time domain by construction)
# ============================================================
outName$ = sndName$ + "_Minus_One"
selectObject: snd
outSnd = Copy: outName$
Formula: "0"

# ============================================================
# SILENCE DETECTION -> sample-exact interval partition
# ============================================================
nSeg = 0
nPause = 0
nShortPause = 0
nExcluded = 0
detectNote$ = ""
analysisOk = 1

minAnalysisDur = 6.4 / minimum_pitch_for_silence_Hz
if srcPeak = 0
    analysisOk = 0
    detectNote$ = "The recording is digital silence: there is no sounding material and nothing to complement."
elsif dur < minAnalysisDur
    analysisOk = 0
    detectNote$ = "The recording (" + fixed$(dur, 3) + " s) is shorter than the " + fixed$(minAnalysisDur, 3)
        ... + " s the intensity analysis needs at Minimum_pitch_for_silence_Hz = "
        ... + fixed$(minimum_pitch_for_silence_Hz, 0) + " Hz."
endif

procedure m1Edge: .t
    # sample edge e (0..nSamp): samples e1+1 .. e2 lie between edges e1 and e2
    .e = round((.t - x1) / dx + 0.5)
    if .e < 0
        .e = 0
    endif
    if .e > nSamp
        .e = nSamp
    endif
    m1Edge.result = .e
endproc

# A recording whose intensity never drops by the threshold has no
# pause at all; checking that first also avoids the warning Praat raises
# when the silence detector meets an almost constant intensity.
if analysisOk
    selectObject: snd
    intChk = To Intensity: minimum_pitch_for_silence_Hz, 0, "yes"
    iMax = Get maximum: 0, 0, "Parabolic"
    iMin = Get minimum: 0, 0, "Parabolic"
    removeObject: intChk
    if iMax - iMin < silence_threshold_dB
        analysisOk = 0
        nSeg = 1
        segS[1] = 1
        segE[1] = nSamp
        detectNote$ = "The intensity never falls " + fixed$(silence_threshold_dB, 1)
            ... + " dB below its maximum (range " + fixed$(iMax - iMin, 1)
            ... + " dB): the recording sounds throughout, so there is no pause to fill."
    endif
endif

if analysisOk
    selectObject: snd
    tgSil = To TextGrid (silences): minimum_pitch_for_silence_Hz, 0.0,
        ... -silence_threshold_dB, minimum_silence_duration_s, minimum_sounding_duration_s,
        ... "silent", "sounding"
    nInt = Get number of intervals: 1
    for i from 1 to nInt
        selectObject: tgSil
        tA = Get start time of interval: 1, i
        tB = Get end time of interval: 1, i
        lab$ = Get label of interval: 1, i
        @m1Edge: tA
        e1 = m1Edge.result
        @m1Edge: tB
        e2 = m1Edge.result
        if e2 > e1
            if lab$ = "sounding"
                nSeg = nSeg + 1
                segS[nSeg] = e1 + 1
                segE[nSeg] = e2
            else
                if e2 - e1 >= minPauseSamp
                    nPause = nPause + 1
                    pauseS[nPause] = e1 + 1
                    pauseE[nPause] = e2
                else
                    nShortPause = nShortPause + 1
                endif
            endif
        endif
    endfor
    removeObject: tgSil
    if nSeg = 0
        detectNote$ = "No sounding region was detected."
    elsif nPause = 0
        detectNote$ = "No pause of at least " + fixed$(minimum_silence_duration_s, 3)
            ... + " s was detected: the recording sounds throughout at this threshold."
    endif
endif

# Pool of usable sounding segments (indices into segS/segE).
nPool = 0
totalSounding = 0
for k from 1 to nSeg
    totalSounding = totalSounding + (segE[k] - segS[k] + 1)
    if segE[k] - segS[k] + 1 >= minUsable
        nPool = nPool + 1
        pool[nPool] = k
    else
        nExcluded = nExcluded + 1
    endif
endfor
if nExcluded > 0
    warnLines$ = warnLines$ + "  ! " + string$(nExcluded) + " sounding segment(s) shorter than "
        ... + fixed$(1000 * minUsable / fs, 1) + " ms were left out of the material pool." + newline$
endif
if nPause > 0 and nPool = 0
    removeObject: outSnd
    exitScript: "Pauses were detected, but no sounding segment is long enough (at least "
        ... + fixed$(1000 * minUsable / fs, 1) + " ms: twice the edge fade, and at least 10 ms) to fill them."
        ... + " Lower Edge_fade_ms, or raise Silence_threshold_dB so the sounding regions grow."
endif
if nPool = 1 and nPause > 0
    warnLines$ = warnLines$ + "  ! Only one usable sounding segment: every pause is filled from it." + newline$
endif

# ============================================================
# GESTURE PLAN: each eligible pause is an entry opportunity
# ============================================================
if selection_mode = 2 and nPause > 0
    if random_seed = 0
        random_initializeSafelyAndUnpredictably ()
        usedSeed = randomInteger(1, 2000000000)
    else
        usedSeed = abs(random_seed)
    endif
    random_initializeWithSeedUnsafelyButPredictably (usedSeed)
endif

minGest = max(minUsable, round(0.080 * fs))
inLong = max(fadeReq, round(0.030 * fs))
scanStep = max(1, round(0.004 * fs))
lookAround = round(0.100 * fs)
ovFloor = round(0.15 * ovMax)

procedure m1Lev: .s
    # envelope level (dB) at sample .s; -300 where undefined
    selectObject: intEnv
    .db = Get value at time: x1 + (.s - 1) * dx, "linear"
    if .db = undefined
        .db = -300
    endif
endproc

procedure m1Max: .sA, .sB
    # envelope maximum (dB) over samples .sA .. .sB
    selectObject: intEnv
    .v = Get maximum: x1 + (.sA - 1) * dx, x1 + (.sB - 1) * dx, "Parabolic"
    if .v = undefined
        .v = -300
    endif
endproc

procedure m1Cut: .s, .lo, .hi
    # gesture starting at sample .s, ending at the envelope minimum between
    # lengths .lo and .hi; .depth = that minimum re the gesture's own peak
    .ok = 0
    .len = 0
    .depth = 0
    selectObject: intEnv
    .tA = x1 + (.s + .lo - 2) * dx
    .tB = x1 + (.s + .hi - 2) * dx
    .tMin = Get time of minimum: .tA, .tB, "Parabolic"
    if .tMin <> undefined
        .e = round((.tMin - x1) / dx) + 1
        .e = max(.s + .lo - 1, min(.s + .hi - 1, .e))
        .len = .e - .s + 1
        .iMin = Get minimum: .tA, .tB, "Parabolic"
        .iMax = Get maximum: x1 + (.s - 1) * dx, x1 + (.e - 1) * dx, "Parabolic"
        if .iMin <> undefined and .iMax <> undefined
            .depth = .iMin - .iMax
            .ok = 1
        endif
    endif
endproc

procedure m1Fit: .s, .r, .spP, .spW
    # rank 1 whole rest fits the pause | 2 fits with release in the
    # after-margin | 3 deep-minimum cut in the pause | 4 same in the
    # margin | 5 deepest available cut (gradual release) | 99 unusable
    .rank = 99
    .len = 0
    .rel = fadeReq
    .depth = 0
    if contMode
        # 1 ends in the pause | 2 ends naturally in the continuation |
        # 6 plays continuously up to the next pause (short fade there)
        if .r <= .spP
            .rank = 1
            .len = .r
        elsif .r <= .spW
            .rank = 2
            .len = .r
        else
            .rank = 6
            .len = .spW
            .rel = bndFade
        endif
    elsif .r <= .spP
        .rank = 1
        .len = .r
    elsif .r <= .spW
        .rank = 2
        .len = .r
    else
        .bestD = 999
        .bestL = 0
        .lo = max(minGest, floor(.spP / 2))
        .hi = .spP
        if .hi >= .lo
            @m1Cut: .s, .lo, .hi
            if m1Cut.ok
                if m1Cut.depth <= -12
                    .rank = 3
                    .len = m1Cut.len
                    .depth = m1Cut.depth
                else
                    .bestD = m1Cut.depth
                    .bestL = m1Cut.len
                endif
            endif
        endif
        if .rank = 99 and .spW > .spP
            .lo = max(minGest, .spP + 1)
            .hi = .spW
            if .hi >= .lo
                @m1Cut: .s, .lo, .hi
                if m1Cut.ok
                    if m1Cut.depth <= -12
                        .rank = 4
                        .len = m1Cut.len
                        .depth = m1Cut.depth
                    elsif m1Cut.depth < .bestD
                        .bestD = m1Cut.depth
                        .bestL = m1Cut.len
                    endif
                endif
            endif
        endif
        if .rank = 99 and .bestL > 0
            .rank = 5
            .len = .bestL
            .depth = .bestD
        endif
        if .rank < 99
            # release grows from the edge fade (minimum >= 24 dB deep)
            # to the full release (12 dB or shallower, and forced cuts)
            .frac = max(0, min(1, (.depth + 24) / 12))
            .rel = round(fadeReq + .frac * (relReq - fadeReq))
        endif
    endif
endproc

nFrag = 0
nEmptyPause = 0
for r from 1 to 6
    rankCount[r] = 0
endfor
pauseTotal = 0
if nPause > 0
    selectObject: snd
    intEnv = To Intensity: minimum_pitch_for_silence_Hz, 0.004, "no"

    # --- adaptive overlap margins (see header, step 4)
    for p from 1 to nPause
        if p = 1
            roomPre = pauseS[1] - 1
        else
            roomPre = floor((pauseS[p] - pauseE[p - 1] - 1) / 2)
        endif
        if p = nPause
            roomPost = nSamp - pauseE[p]
        else
            roomPost = floor((pauseS[p + 1] - pauseE[p] - 1) / 2)
        endif
        limPre = min(ovMax, roomPre)
        limPost = min(ovMax, roomPost)
        if contMode and p > 1
            # the previous gesture may still be sounding here
            limPre = 0
        endif
        pre = 0
        if limPre > 0
            @m1Max: max(1, pauseS[p] - limPre - lookAround), pauseS[p] - 1
            ref = m1Max.v - 10
            @m1Lev: pauseS[p] - 1
            while pre < limPre and m1Lev.db < ref
                pre = min(limPre, pre + scanStep)
                @m1Lev: pauseS[p] - pre - 1
            endwhile
            pre = min(limPre, max(pre, ovFloor))
        endif
        post = 0
        if contMode
            # continuation window: up to the sample before the next pause
            limPost = 0
            if p < nPause
                post = pauseS[p + 1] - 1 - pauseE[p]
            else
                post = nSamp - pauseE[p]
            endif
        endif
        if limPost > 0
            @m1Max: pauseE[p] + 1, min(nSamp, pauseE[p] + limPost + lookAround)
            ref = m1Max.v - 10
            @m1Lev: pauseE[p] + 1
            while post < limPost and m1Lev.db < ref
                post = min(limPost, post + scanStep)
                @m1Lev: pauseE[p] + 1 + post
            endwhile
            post = min(limPost, max(post, ovFloor))
        endif
        winS[p] = pauseS[p] - pre
        winE[p] = pauseE[p] + post
        pauseTotal = pauseTotal + (pauseE[p] - pauseS[p] + 1)
    endfor

    # --- gestures, placed one after another from each entry point
    cursorPool = 1
    cursorOff = 0
    lastPick = 0
    stamp = 0
    for i from 1 to nPool
        triedMark[i] = 0
        usedMark[i] = 0
    endfor
    if selection_mode = 1
        stopRank = 4
        if contMode
            # keep the continuous reading, wherever it ends
            stopRank = 6
        endif
    else
        stopRank = 1
    endif
    for p from 1 to nPause
        dest = winS[p]
        nInPause = 0
        going = 1
        while going and pauseE[p] - dest + 1 >= minGest
            spP = pauseE[p] - dest + 1
            spW = winE[p] - dest + 1
            stamp = stamp + 1
            nAvail = nPool
            if selection_mode = 2 and nPool > 1 and lastPick > 0
                nAvail = nPool - 1
            endif
            nTry = min(nAvail, 6)
            bestRank = 99
            bestDepth = 999
            t = 0
            while t < nTry and bestRank > stopRank
                t = t + 1
                if selection_mode = 1
                    if t = 1
                        cp = cursorPool
                        co = cursorOff
                    else
                        # next gesture start: keeps the source order
                        cp = (cp mod nPool) + 1
                        co = 0
                    endif
                else
                    cp = randomInteger(1, nPool)
                    while (nPool > 1 and cp = lastPick) or triedMark[cp] = stamp
                        cp = randomInteger(1, nPool)
                    endwhile
                    triedMark[cp] = stamp
                    co = 0
                endif
                k = pool[cp]
                s = segS[k] + co
                # a segment enters a pause once (a continued Chronological
                # reading is not a re-entry); after the first gesture only
                # natural or dip endings are chained, else the rest is silence
                candRank = 99
                candDepth = 999
                if usedMark[cp] <> p or (selection_mode = 1 and t = 1 and co > 0)
                    @m1Fit: s, segE[k] - s + 1, spP, spW
                    candRank = m1Fit.rank
                    candDepth = m1Fit.depth
                    if nInPause > 0 and candRank = 5
                        candRank = 99
                    endif
                endif
                better = candRank < bestRank
                if candRank = bestRank and candRank >= 3 and candRank < 99 and candDepth < bestDepth
                    better = 1
                endif
                if better
                    bestRank = candRank
                    bestDepth = candDepth
                    bestCp = cp
                    bestCo = co
                    bestK = k
                    bestS = s
                    bestLen = m1Fit.len
                    bestRel = m1Fit.rel
                endif
            endwhile

            if bestRank = 99
                # nothing completes here: the rest of the pause stays silent
                going = 0
            else
                len = bestLen
                # attack: short fade at a gesture start or a deep dip,
                # 30 ms when continuing from inside a sounding gesture
                a = fadeReq
                if bestS > segS[bestK]
                    @m1Lev: bestS
                    lvS = m1Lev.db
                    @m1Max: bestS, min(segE[bestK], bestS + lookAround)
                    if lvS > m1Max.v - 12
                        a = inLong
                    endif
                endif
                if bestRank <= 2
                    b = fadeReq
                else
                    b = bestRel
                endif
                a = min(a, floor(len / 2))
                b = min(b, floor(len / 2))
                nFrag = nFrag + 1
                fragDest[nFrag] = dest
                fragSrc[nFrag] = bestS
                fragLen[nFrag] = len
                fragSeg[nFrag] = bestK
                fragPause[nFrag] = p
                fragIn[nFrag] = a
                fragInEdge[nFrag] = 1
                fragOut[nFrag] = b
                fragOutEdge[nFrag] = 1
                fragRank[nFrag] = bestRank
                rankCount[bestRank] = rankCount[bestRank] + 1
                dest = dest + len
                lastPick = bestCp
                usedMark[bestCp] = p
                nInPause = nInPause + 1
                if selection_mode = 1
                    cursorPool = bestCp
                    cursorOff = bestCo + len
                    if segE[bestK] - (segS[bestK] + cursorOff) + 1 < minGest
                        cursorPool = (cursorPool mod nPool) + 1
                        cursorOff = 0
                    endif
                endif
            endif
        endwhile
        if nInPause = 0
            nEmptyPause = nEmptyPause + 1
        endif
    endfor
    removeObject: intEnv
endif

if selection_mode = 2 and nPause > 0
    random_initializeSafelyAndUnpredictably ()
endif
if nEmptyPause > 0
    warnLines$ = warnLines$ + "  ! " + string$(nEmptyPause) + " pause(s) left empty: no candidate could enter and complete there"
        ... + " (a gesture needs at least " + fixed$(1000 * minGest / fs, 0) + " ms of the pause)." + newline$
endif

# --- placement statistics: inside the pauses vs in the overlap margins
coreSamp = 0
preSamp = 0
postSamp = 0
for f from 1 to nFrag
    p = fragPause[f]
    fE = fragDest[f] + fragLen[f] - 1
    pr = max(0, min(fE, pauseS[p] - 1) - fragDest[f] + 1)
    po = max(0, fE - max(fragDest[f], pauseE[p] + 1) + 1)
    fragPre[f] = pr
    fragPost[f] = po
    preSamp = preSamp + pr
    postSamp = postSamp + po
    coreSamp = coreSamp + fragLen[f] - pr - po
endfor

# ============================================================
# ASSEMBLY: each gesture added into the silent buffer by sample
# index (object[src, row, col + shift]), with its attack/release
# gains. Formula (part) touches only the gesture's own samples.
# (The crossfade branch is kept for generality; gestures abut.)
# ============================================================
srcId$ = string$(snd)
for f from 1 to nFrag
    d = fragDest[f]
    len = fragLen[f]
    shift = fragSrc[f] - d
    a = fragIn[f]
    b = fragOut[f]
    k$ = "(col - " + string$(d) + ")"
    if a > 0
        if fragInEdge[f]
            gIn$ = "0.5 - 0.5 * cos(pi * " + k$ + " / " + string$(a) + ")"
        else
            gIn$ = "sin(pi / 2 * (" + k$ + " + 0.5) / " + string$(a) + ") ^ 2"
        endif
    else
        gIn$ = "1"
    endif
    if b > 0
        if fragOutEdge[f]
            gOut$ = "0.5 - 0.5 * cos(pi * (" + string$(len - 1) + " - " + k$ + ") / " + string$(b) + ")"
        else
            gOut$ = "cos(pi / 2 * (" + k$ + " - " + string$(len - b) + " + 0.5) / " + string$(b) + ") ^ 2"
        endif
    else
        gOut$ = "1"
    endif
    gain$ = "(if " + k$ + " < " + string$(a) + " then " + gIn$
        ... + " else if " + k$ + " >= " + string$(len - b) + " then " + gOut$ + " else 1 fi fi)"
    tFrom = x1 + (d - 1) * dx - 0.25 * dx
    tTo = x1 + (d + len - 2) * dx + 0.25 * dx
    selectObject: outSnd
    Formula (part): tFrom, tTo, 1, nCh,
        ... "self + object[" + srcId$ + ", row, col + " + string$(shift) + "] * " + gain$
endfor

# ============================================================
# VERIFICATION (measured on the result)
# ============================================================
selectObject: outSnd
outSamp = Get number of samples
outFs = Get sampling frequency
outCh = Get number of channels
outXmin = Get start time
outXmax = Get end time
outPeak = Get absolute extremum: 0, 0, "None"
gridOk = outSamp = nSamp and outFs = fs and outCh = nCh and outXmin = sndXmin and outXmax = sndXmax

clipOk = outPeak <= srcPeak

# Plan bounds, checked fragment by fragment: reads inside one sounding
# segment, writes inside the pause window, no overlap between gestures,
# valid lengths and fades.
planBad = 0
prevEnd = 0
for f from 1 to nFrag
    p = fragPause[f]
    k = fragSeg[f]
    fE = fragDest[f] + fragLen[f] - 1
    if fragLen[f] < 1 or fragIn[f] < 0 or fragOut[f] < 0 or fragIn[f] + fragOut[f] > fragLen[f]
        planBad = planBad + 1
    elsif fragSrc[f] < segS[k] or fragSrc[f] + fragLen[f] - 1 > segE[k] or fragSrc[f] < 1 or fragSrc[f] + fragLen[f] - 1 > nSamp
        planBad = planBad + 1
    elsif fragDest[f] < winS[p] or fE > winE[p] or fragDest[f] < 1 or fE > nSamp or fragDest[f] <= prevEnd
        planBad = planBad + 1
    endif
    prevEnd = fE
endfor

# outside = every sample not in a pause window (pause + its margins);
# margin = the overlap margins themselves (information only)
outsideMax = 0
marginMax = 0
prevEnd = 0
for p from 1 to nPause + 1
    if p <= nPause
        gS = prevEnd + 1
        gE = winS[p] - 1
        prevEnd = winE[p]
    else
        gS = prevEnd + 1
        gE = nSamp
    endif
    if gE >= gS
        selectObject: outSnd
        v = Get absolute extremum: x1 + (gS - 1) * dx - 0.25 * dx, x1 + (gE - 1) * dx + 0.25 * dx, "None"
        if v <> undefined and v > outsideMax
            outsideMax = v
        endif
    endif
    if p <= nPause
        for side from 1 to 2
            if side = 1
                gS = winS[p]
                gE = pauseS[p] - 1
            else
                gS = pauseE[p] + 1
                gE = winE[p]
            endif
            if gE >= gS
                selectObject: outSnd
                v = Get absolute extremum: x1 + (gS - 1) * dx - 0.25 * dx, x1 + (gE - 1) * dx + 0.25 * dx, "None"
                if v <> undefined and v > marginMax
                    marginMax = v
                endif
            endif
        endfor
    endif
endfor

# ============================================================
# STEREO CANON (Output_mode 2 or 3): built only from the finished,
# verified Minus 1 Sound and the untouched source - no gain change
# ============================================================
canonSnd = 0
canonGridOk = 0
canonDiff = undefined
canonRewritten = 0
canonName$ = sndName$ + "_Minus_One_Canon"

procedure m1CanonCheck
    # grid, then every sample of both channels against the mono voices
    selectObject: canonSnd
    .n = Get number of samples
    .fs = Get sampling frequency
    .ch = Get number of channels
    .xa = Get start time
    .xb = Get end time
    canonGridOk = .n = nSamp and .fs = fs and .ch = 2 and .xa = sndXmin and .xb = sndXmax
    canonDiff = undefined
    if canonGridOk
        .tmp = Copy: "m1_canon_check"
        Formula: "self - (if row = 1 then object[" + string$(canonL) + ", 1, col] else object["
            ... + string$(canonR) + ", 1, col] fi)"
        canonDiff = Get absolute extremum: 0, 0, "None"
        removeObject: .tmp
    endif
endproc

if output_mode >= 2
    # mono voices: the original first, then Minus 1
    selectObject: snd
    if nCh = 1
        canonL = Copy: "m1_canon_L"
    else
        canonL = Convert to mono
        Rename: "m1_canon_L"
    endif
    selectObject: outSnd
    if nCh = 1
        canonR = Copy: "m1_canon_R"
    else
        canonR = Convert to mono
        Rename: "m1_canon_R"
    endif
    selectObject: canonL, canonR
    canonSnd = Combine to stereo
    Rename: canonName$
    @m1CanonCheck
    if canonGridOk and canonDiff <> 0
        # joined in the other order: write each channel by sample index
        selectObject: canonSnd
        Formula: "if row = 1 then object[" + string$(canonL) + ", 1, col] else object["
            ... + string$(canonR) + ", 1, col] fi"
        canonRewritten = 1
        @m1CanonCheck
    endif
    selectObject: canonSnd
    removeObject: canonL, canonR
endif

# ============================================================
# VISUALIZATION
# AudioTools 3-row layout: A original with its intervals, B the
# temporal complement map (which source gesture enters which pause,
# and where it continues into an overlap margin),
# C the Minus 1 waveform on the same time and amplitude axes.
# ============================================================
if draw_visualization
    appendInfoLine: "Drawing complement visualization..."

    procedure m1Step: .range, .target
        .raw = .range / .target
        .mag = 10 ^ floor(log10(max(1e-12, .raw)))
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

    procedure m1Color: .k
        # AudioTools house palette, cycled by source segment number.
        .m = ((.k - 1) mod 7) + 1
        if .m = 1
            .col$ = "{0.20,0.40,0.75}"
        elsif .m = 2
            .col$ = "{0.20,0.58,0.70}"
        elsif .m = 3
            .col$ = "{0.28,0.54,0.52}"
        elsif .m = 4
            .col$ = "{0.40,0.48,0.66}"
        elsif .m = 5
            .col$ = "{0.50,0.40,0.68}"
        elsif .m = 6
            .col$ = "{0.32,0.56,0.72}"
        else
            .col$ = "{0.68,0.55,0.28}"
        endif
    endproc

    # Display copies (channels mixed for display only; removed below).
    selectObject: snd
    if nCh > 1
        vizSrc = Convert to mono
        selectObject: outSnd
        vizOut = Convert to mono
    else
        vizSrc = Copy: "m1_viz_src"
        selectObject: outSnd
        vizOut = Copy: "m1_viz_out"
    endif
    yr = 1.08 * max(1e-6, max(srcPeak, outPeak))

    # Labels are drawn only where they fit and never more than ~40.
    labelEvery = max(1, ceiling(nSeg / 40))
    labelMinWidth = dur / 45
    soundCol$ = "{0.86,0.90,0.97}"
    pauseCol$ = "{0.98,0.92,0.84}"
    marginCol$ = "{0.89,0.85,0.96}"
    contCol$ = "{0.84,0.93,0.88}"
    beyondCol$ = "{0.78,0.24,0.22}"

    Erase all

    # ---------------- Suite header ----------------
    Select outer viewport: 0, 8, 0, 0.52
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Minus One v1.3##" + (if output_mode >= 2 then "   Stereo Canon — L: Original | R: Minus 1" else "" fi)
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    vizName$ = replace$(sndName$, "_", "\_ ", 0)
    Text: 0.5, "centre", 0.22, "half", vizName$ + " | " + modeName$ + " | threshold -" + fixed$(silence_threshold_dB, 1) + " dB | " + string$(nSeg) + " sounding segment(s) | " + string$(nPause) + " pause(s) | " + (if contMode then "continue until next pause" else "max overlap " + fixed$(maximum_overlap_ms, 0) + " ms" fi)

    # ========================================================
    # A  ORIGINAL - sounding and silent intervals
    # ========================================================
    # font first: a font change after the viewport would shift the frame
    Font size: 9
    Select outer viewport: 0.18, 7.82, 0.62, 0.88
    Select inner viewport: 0.18, 7.82, 0.62, 0.88
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "A  ORIGINAL - detected sounding regions (blue) and eligible pauses (orange)"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "grey = original waveform | white = pauses shorter than the minimum (left silent)"

    Select outer viewport: 0.18, 7.82, 0.89, 2.10
    Select inner viewport: 0.60, 7.70, 0.96, 2.02
    Axes: sndXmin, sndXmax, -yr, yr
    Paint rectangle: "White", sndXmin, sndXmax, -yr, yr
    for k from 1 to nSeg
        Paint rectangle: soundCol$, x1 + (segS[k] - 1.5) * dx, x1 + (segE[k] - 0.5) * dx, -yr, yr
    endfor
    for p from 1 to nPause
        Paint rectangle: pauseCol$, x1 + (pauseS[p] - 1.5) * dx, x1 + (pauseE[p] - 0.5) * dx, -yr, yr
    endfor
    selectObject: vizSrc
    Colour: "{0.32,0.34,0.38}"
    Draw: sndXmin, sndXmax, -yr, yr, "no", "Curve"
    Select inner viewport: 0.60, 7.70, 0.96, 2.02
    Axes: sndXmin, sndXmax, -yr, yr
    Colour: "Black"
    Draw inner box
    Font size: 6
    Text left: "no", "original"

    # ========================================================
    # B  TEMPORAL COMPLEMENT MAP
    # ========================================================
    # font first: a font change after the viewport would shift the frame
    Font size: 9
    Select outer viewport: 0.18, 7.82, 2.24, 2.50
    Select inner viewport: 0.18, 7.82, 2.24, 2.50
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "B  COMPLEMENT MAP - which source gesture enters which pause"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "upper lane = source segments | lower lane: orange = pause, " + (if contMode then "violet = early entry, green = continuation window to the next pause" else "violet = permitted overlap" fi) + ", bars = gestures (numbered by source segment), red = beyond the pause"

    Select outer viewport: 0.18, 7.82, 2.51, 3.56
    Select inner viewport: 0.60, 7.70, 2.58, 3.48
    Axes: sndXmin, sndXmax, 0, 2
    Paint rectangle: "{0.97, 0.97, 0.97}", sndXmin, sndXmax, 0, 2
    for k from 1 to nSeg
        @m1Color: k
        Paint rectangle: m1Color.col$, x1 + (segS[k] - 1.5) * dx, x1 + (segE[k] - 0.5) * dx, 1.15, 1.85
    endfor
    for p from 1 to nPause
        if winS[p] < pauseS[p]
            Paint rectangle: marginCol$, x1 + (winS[p] - 1.5) * dx, x1 + (pauseS[p] - 1.5) * dx, 0.10, 0.90
        endif
        if winE[p] > pauseE[p]
            Paint rectangle: if contMode then contCol$ else marginCol$ fi, x1 + (pauseE[p] - 0.5) * dx, x1 + (winE[p] - 0.5) * dx, 0.10, 0.90
        endif
        Paint rectangle: pauseCol$, x1 + (pauseS[p] - 1.5) * dx, x1 + (pauseE[p] - 0.5) * dx, 0.10, 0.90
    endfor
    for f from 1 to nFrag
        @m1Color: fragSeg[f]
        Paint rectangle: m1Color.col$, x1 + (fragDest[f] - 1.5) * dx, x1 + (fragDest[f] + fragLen[f] - 1.5) * dx, 0.22, 0.78
        # the part of a gesture that sounds beyond its pause
        if fragPre[f] > 0
            Paint rectangle: beyondCol$, x1 + (fragDest[f] - 1.5) * dx, x1 + (fragDest[f] + fragPre[f] - 1.5) * dx, 0.10, 0.22
        endif
        if fragPost[f] > 0
            fE = fragDest[f] + fragLen[f] - 1
            Paint rectangle: beyondCol$, x1 + (fE - fragPost[f] + 0.5) * dx, x1 + (fE - 0.5) * dx, 0.10, 0.22
        endif
    endfor
    # pause boundaries, so a gesture crossing them is visible
    for p from 1 to nPause
        Select inner viewport: 0.60, 7.70, 2.58, 3.48
        Axes: sndXmin, sndXmax, 0, 2
        Colour: "{0.55,0.40,0.20}"
        Draw line: x1 + (pauseS[p] - 1.5) * dx, 0.06, x1 + (pauseS[p] - 1.5) * dx, 0.94
        Draw line: x1 + (pauseE[p] - 0.5) * dx, 0.06, x1 + (pauseE[p] - 0.5) * dx, 0.94
    endfor
    # source -> destination links, only while they stay readable
    if nFrag <= 60
        for f from 1 to nFrag
            Select inner viewport: 0.60, 7.70, 2.58, 3.48
            Axes: sndXmin, sndXmax, 0, 2
            @m1Color: fragSeg[f]
            Colour: m1Color.col$
            Dotted line
            sMid = x1 + ((segS[fragSeg[f]] + segE[fragSeg[f]]) / 2 - 1) * dx
            dMid = x1 + (fragDest[f] + fragLen[f] / 2 - 1.5) * dx
            Draw line: sMid, 1.15, dMid, 0.78
            Solid line
        endfor
    endif
    for k from 1 to nSeg
        Select inner viewport: 0.60, 7.70, 2.58, 3.48
        Axes: sndXmin, sndXmax, 0, 2
        if (segE[k] - segS[k]) * dx >= labelMinWidth and (k - 1) mod labelEvery = 0
            Colour: "White"
            Font size: 6
            Text: x1 + ((segS[k] + segE[k]) / 2 - 1) * dx, "centre", 1.5, "half", string$(k)
        endif
    endfor
    for f from 1 to nFrag
        Select inner viewport: 0.60, 7.70, 2.58, 3.48
        Axes: sndXmin, sndXmax, 0, 2
        if fragLen[f] * dx >= labelMinWidth and nFrag <= 80
            Colour: "White"
            Font size: 6
            Text: x1 + (fragDest[f] + fragLen[f] / 2 - 1.5) * dx, "centre", 0.5, "half", string$(fragSeg[f])
        endif
    endfor
    Select inner viewport: 0.60, 7.70, 2.58, 3.48
    Axes: sndXmin, sndXmax, 0, 2
    Colour: "Black"
    Draw inner box
    Font size: 6
    One mark left: 1.5, "no", "no", "no", "source"
    One mark left: 0.5, "no", "no", "no", "Minus 1"

    # ========================================================
    # C  MINUS 1 WAVEFORM - same time and amplitude axes as A
    # ========================================================
    # font first: a font change after the viewport would shift the frame
    Font size: 9
    Select outer viewport: 0.18, 7.82, 3.70, 3.96
    Select inner viewport: 0.18, 7.82, 3.70, 3.96
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "C  MINUS 1 - source gestures in the pauses and their " + (if contMode then "continuations to the next pause" else "overlap margins" fi)
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "same time and amplitude scale as A | blue = original sounding regions | " + (if contMode then "violet = early entry | green = gesture continuing through the original" else "violet = permitted overlap | silent everywhere else" fi)

    Select outer viewport: 0.18, 7.82, 3.97, 5.30
    Select inner viewport: 0.60, 7.70, 4.04, 5.10
    Axes: sndXmin, sndXmax, -yr, yr
    Paint rectangle: "White", sndXmin, sndXmax, -yr, yr
    for k from 1 to nSeg
        Paint rectangle: soundCol$, x1 + (segS[k] - 1.5) * dx, x1 + (segE[k] - 0.5) * dx, -yr, yr
    endfor
    for p from 1 to nPause
        if winS[p] < pauseS[p]
            Paint rectangle: marginCol$, x1 + (winS[p] - 1.5) * dx, x1 + (pauseS[p] - 1.5) * dx, -yr, yr
        endif
        if winE[p] > pauseE[p] and not contMode
            Paint rectangle: marginCol$, x1 + (pauseE[p] - 0.5) * dx, x1 + (winE[p] - 0.5) * dx, -yr, yr
        endif
    endfor
    if contMode
        for f from 1 to nFrag
            if fragPost[f] > 0
                fE = fragDest[f] + fragLen[f] - 1
                Paint rectangle: contCol$, x1 + (fE - fragPost[f] + 0.5) * dx, x1 + (fE - 0.5) * dx, -yr, yr
            endif
        endfor
    endif
    selectObject: vizOut
    Colour: "{0.20,0.40,0.75}"
    Draw: sndXmin, sndXmax, -yr, yr, "no", "Curve"
    Select inner viewport: 0.60, 7.70, 4.04, 5.10
    Axes: sndXmin, sndXmax, -yr, yr
    Colour: "Black"
    Draw inner box
    Font size: 6
    @m1Step: dur, 8
    Marks bottom every: 1, m1Step.step, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"
    Text left: "no", "Minus 1"

    removeObject: vizSrc, vizOut

    # ---------------- Bottom summary ----------------
    Select outer viewport: 0.18, 7.82, 5.62, 6.13
    Select inner viewport: 0.18, 7.82, 5.62, 6.13
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 7
    Text: 0.02, "left", 0.67, "half", "THRESHOLD -" + fixed$(silence_threshold_dB, 1) + " dB   |   MODE " + modeName$ + "   |   sounding segments " + string$(nSeg) + " (" + string$(nPool) + " in pool)   |   pauses " + string$(nPause) + " (" + string$(nEmptyPause) + " left empty)   |   pause coverage " + fixed$(100 * coreSamp / max(1, pauseTotal), 1) + "\%   |   " + (if contMode then "beyond pauses " else "overlap " fi) + fixed$((preSamp + postSamp) / fs, 2) + " s"
    Font size: 7
    Colour: "{0.34,0.38,0.48}"
    seedNote$ = ""
    if selection_mode = 2 and nPause > 0
        seedNote$ = " | seed " + string$(usedSeed)
    endif
    Text: 0.02, "left", 0.24, "half", string$(nFrag) + " gesture(s): " + string$(rankCount[1] + rankCount[2]) + " complete, " + string$(rankCount[3] + rankCount[4]) + " cut at a dip, " + string$(rankCount[5]) + " gradual release" + (if contMode then ", " + string$(rankCount[6]) + " to next pause" else "" fi) + " | edge fade " + fixed$(1000 * fadeReq / fs, 1) + " ms | release " + fixed$(1000 * relReq / fs, 0) + " ms | peak outside windows " + fixed$(outsideMax, 6) + seedNote$
    # Restore complete page for Picture export / clipboard.
    pageHeight = 6.23
    Select outer viewport: 0, 8, 0, pageHeight
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endif

# ============================================================
# REPORT
# ============================================================
appendInfoLine: ""
appendInfoLine: "=== Minus One: COMPLETE ==="
appendInfoLine: "Input: ", sndName$, " | ", fixed$(dur, 3), " s | ", fs, " Hz | ", nCh, " channel(s)"
appendInfoLine: "Detection: threshold -", fixed$(silence_threshold_dB, 1), " dB re max intensity | min pause ",
    ... fixed$(minimum_silence_duration_s, 3), " s | min sounding ", fixed$(minimum_sounding_duration_s, 3),
    ... " s | min pitch ", fixed$(minimum_pitch_for_silence_Hz, 0), " Hz"
if detectNote$ <> ""
    appendInfoLine: "  NOTE: ", detectNote$
endif
appendInfoLine: "Sounding regions: ", nSeg, " (", nPool, " usable as material) | total ",
    ... fixed$(totalSounding / fs, 3), " s"
appendInfoLine: "Eligible pauses: ", nPause, " (", nPause - nEmptyPause, " with gestures, ", nEmptyPause, " left empty) | ",
    ... nShortPause, " shorter pause(s) left silent"
if nPause > 0
    appendInfoLine: "Pause coverage: ", fixed$(coreSamp / fs, 3), " s of ", fixed$(pauseTotal / fs, 3), " s of pause = ",
        ... fixed$(100 * coreSamp / pauseTotal, 1), "% (the rest is left silent on purpose)"
    if contMode
        appendInfoLine: "Continuation: ON | ", fixed$(postSamp / fs, 3), " s of gestures continue through the original after their pause, ",
            ... fixed$(preSamp / fs, 3), " s enter before the first pause (adaptive, max ", fixed$(maximum_overlap_ms, 0), " ms)"
        appendInfoLine: "Gestures that run up to the next pause (", fixed$(1000 * bndFade / fs, 1), " ms boundary fade): ", rankCount[6],
            ... " | ending naturally after their pause: ", rankCount[2], " | ending inside their pause: ", rankCount[1]
    else
        appendInfoLine: "Overlap audio: ", fixed$((preSamp + postSamp) / fs, 3), " s in the margins (",
            ... fixed$(preSamp / fs, 3), " s entering before pauses, ", fixed$(postSamp / fs, 3), " s releasing after) | max allowed ",
            ... fixed$(maximum_overlap_ms, 0), " ms per side, adaptive"
    endif
    if not contMode
        appendInfoLine: "Gestures: ", nFrag, " | complete in the pause ", rankCount[1], " | complete with release in the margin ", rankCount[2],
            ... " | cut at an intensity dip ", rankCount[3] + rankCount[4], " (", rankCount[4], " in the margin) | gradual-release cuts ", rankCount[5]
    endif
endif
if selection_mode = 2
    if nPause > 0
        appendInfoLine: "Selection: Random | seed used: ", usedSeed
    else
        appendInfoLine: "Selection: Random | no pauses, so no draw was made"
    endif
else
    appendInfoLine: "Selection: Chronological"
endif
appendInfoLine: "Envelopes: edge fade ", fixed$(1000 * fadeReq / fs, 2), " ms at natural starts and ends | release up to ",
    ... fixed$(1000 * relReq / fs, 1), " ms on cuts | gestures never overlap (each fade capped at half the gesture)"
if gridOk
    appendInfoLine: "Output grid: identical to the source (", outSamp, " samples, ", outFs, " Hz, ", outCh, " ch, ",
        ... fixed$(outXmin, 6), " - ", fixed$(outXmax, 6), " s)"
else
    appendInfoLine: "  ! Output grid DIFFERS from the source - please report this."
endif
appendInfoLine: "Outside pause windows (pauses + ", if contMode then "continuations" else "margins" fi, "): peak ", fixed$(outsideMax, 9),
    ... if outsideMax = 0 then " = exact silence" else " - NOT silent, please report this" fi
appendInfoLine: "Inside the ", if contMode then "continuation windows" else "overlap margins" fi, ": peak ", fixed$(marginMax, 6), " | output peak ", fixed$(outPeak, 6),
    ... " vs source peak ", fixed$(srcPeak, 6), if clipOk then " (no level increase)" else " - EXCEEDS the source, please report this" fi
appendInfoLine: "Plan bounds (reads inside one segment, writes inside the pause window, no overlap): ",
    ... if planBad = 0 then "all " + string$(nFrag) + " gestures OK" else string$(planBad) + " gesture(s) FAILED - please report this" fi
if output_mode = 1
    appendInfoLine: "New object: Sound ", outName$
elsif output_mode = 2
    appendInfoLine: "New object: Sound ", canonName$, " (the standalone Minus 1 Sound was removed)"
else
    appendInfoLine: "New objects: Sound ", outName$, " and Sound ", canonName$
endif
if output_mode >= 2
    selectObject: canonSnd
    canonSamp = Get number of samples
    canonDur = Get total duration
    appendInfoLine: "Output mode: ", if output_mode = 2 then "Stereo Canon" else "Both (Minus 1 + Stereo Canon)" fi
    appendInfoLine: "  Left channel: Original", if nCh > 1 then " (Convert to mono: mean of " + string$(nCh) + " channels)" else " (samples as is)" fi
    appendInfoLine: "  Right channel: Minus 1", if nCh > 1 then " (Convert to mono: mean of " + string$(nCh) + " channels)" else " (samples as is)" fi
    appendInfoLine: "  Stereo output: ", fixed$(canonDur, 6), " s | ", canonSamp, " samples | ", fs, " Hz (original rate) | 2 channels"
    if canonGridOk and canonDiff = 0
        appendInfoLine: "  Synchronization: sample-exact - every sample of L equals the original (mono) and of R the Minus 1 (mono); max difference 0",
            ... if canonRewritten then " (channels were rewritten by index after Combine to stereo)" else "" fi
    else
        appendInfoLine: "  ! Stereo Canon check FAILED (grid ", if canonGridOk then "ok" else "differs" fi, ", max difference ",
            ... fixed$(canonDiff, 9), ") - please report this."
    endif
    appendInfoLine: "  No gain, normalization, compression, limiting or peak matching was applied."
endif
if nPause > 0 and nPool > 0 and nPause > 2 * nPool
    warnLines$ = warnLines$ + "  ! Few usable segments (" + string$(nPool) + ") for " + string$(nPause) + " pauses: material repeats often." + newline$
endif
if warnLines$ <> ""
    appendInfoLine: ""
    appendInfoLine: "Adjustments made during processing:"
    appendInfo: warnLines$
endif

if output_mode = 2
    removeObject: outSnd
    selectObject: canonSnd
elsif output_mode = 3
    selectObject: outSnd, canonSnd
else
    selectObject: outSnd
endif

if play_result
    appendInfoLine: "Playing..."
    if output_mode >= 2
        # the canon is the composition: play it alone, then reselect
        selectObject: canonSnd
        Play
        if output_mode = 3
            selectObject: outSnd, canonSnd
        endif
    else
        Play
    endif
endif
