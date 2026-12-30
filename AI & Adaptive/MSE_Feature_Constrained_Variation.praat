# ============================================================
# Praat AudioTools - MSE_Feature_Constrained_Variation.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.1 (2026) - Composing with Invariants
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Which properties of a sound stay, and what may change while they do?
#   The sound is measured in eight separate groups: Timbre, Harmonicity, Pitch,
#   Dynamics, Morphology, Temporal, Spatial and Relational structure. Each
#   group is set to Preserve (stay within a tolerance), Transform (change by a
#   stated amount) or Free. Nine transformation engines with intensities of
#   their own are searched for sounds that satisfy the request, and the script
#   says plainly which constraints were met and which were not.
#   GLOBAL DISTANCE - ORIGINAL keeps the search of v1.6 and its presets.
#   Distances are measurements. They do not say that two sounds are heard as
#   similar, or that a result is musically better.
#
# Select one Sound (mono, stereo or multichannel). Entirely native Praat.
# Praat 6.4 or newer.
#
# Where a control works:
#   Preset, Constraint mode, Random seed, Output mode, Edit parameters: always
#   Processing quality (24, 50 or 110 candidates; never the audio quality),
#   Transformation strength (times the aims), Preservation strictness (divides
#   the tolerances), Duration policy, Number of variations, Output strategy:
#   all modes except Global Distance
#   Target duration: only with Duration policy = Target Duration
#
# Changelog v2.1 (2026) - computational optimization; no new musical features
#
#   A. THE SAME RESULT WITH LESS WORK (difference to v2.0 below -120 dB)
#   - Spectral: the gain curve is calculated for all bins at once instead of
#     cell by cell in a Formula; spectra of the incoming sound are kept.
#   - Noise / LPC: the filtered noise is kept; another intensity is only another
#     mix. Pitch: pulses and pitch are analysed once, not once per channel.
#   - Varispeed: the common shift for the duration is calculated directly,
#     12 * log2 (length at these speeds / wanted length), not by bisection.
#   - Space and the relations between regions are calculated with vectors.
#   - Only the groups that a request uses are measured during the search. A
#     group that is left out is "not measured", never a distance of 0.
#   B. SEARCH (Edit parameters > Search)
#   - Automatic: after the first candidates varispeed is drafted with precision
#     10. Every solution is made again with precision 50 and measured
#     completely; only then it counts. Delivered sounds are never drafts.
#   - The search ends early, and says why, if a requested change never comes
#     near, if nothing improves, or if new solutions only repeat old ones.
#   - Maximum Novelty uses the measured response of the engines for its starts
#     and steps, so it reaches larger changes with fewer candidates.
#   - Reference: every candidate complete and the whole budget. With Balanced
#     quality this is the search of v2.0, decision by decision.
#   - Half sample rate first: optional, only for Maximum Novelty and long
#     searches. It is faster on some sounds, but it lost solutions in tests,
#     so it is not automatic. It is refused if the sound does not suit it.
#   C. CORRECTIONS
#   - FIX: the unit of a distance depended on Processing quality (up to a factor
#     of 2 between Fast and Balanced). The calibration family is now the same
#     for all levels (that of Balanced), so Fast and Full give other results
#     than in v2.0 for the same seed.
#   - FIX: outputs were measured before the common peak limit was applied, so
#     the reported level could be too high. Now after it.
#   - FIX: distances of free groups that were not calibrated are marked.
#   - ADDED time by stage and by operation, with counts, and an optional Table
#     "FCV_calibration": while it is in the Objects window, further runs with
#     the same Sound skip the calibration.
#
# Changelog v2.0 (2026)
#
#   A. CORRECTIONS OF v1.6
#   - FIX (crash): To MelSpectrogram was called with the first filter at 24 mel
#     and a distance of 100 mel. The first filter then starts below 0, and
#     Praat 6.4.06 and 6.1.38 read outside their memory: v1.6 crashed them at
#     the first analysis. (Praat 7.0 survives it.) First filter now 100 mel.
#   - FIX (unit): the upper limit is in mel, but 5000 "Hz" was given, far above
#     Nyquist. The limit is now hertzToMel (Nyquist); Praat's mel is
#     550 * ln (1 + f / 550), not 2595 * log10 (1 + f / 700).
#   - FIX (calibration): distances were divided by the variance of the source.
#     For steady sounds that is almost 0, and distances of 12 to 75 were
#     compared with a target of 1. Every descriptor now has a smallest spread
#     in a physical unit, and variances are compared as ratios (log2). "1 = an
#     average shift of one standard deviation" still holds.
#   - FIX (gating): v1.5 limited the PRODUCT intensity * gateScale to 1, which
#     left Granular and Extreme with every grain silenced (measured: 413 of
#     413 and 495 of 495). Now the intensity is limited before the product, so
#     at most the share given by gateScale (70% and 80%) is left out. THIS
#     CHANGES THE SOUND of Granular and Extreme; the other engines are
#     sample-identical to v1.6 for the same intensity and random state.
#   - RENAMED spectral flux to energy flux: it was the change of the total
#     energy. The coarse four-band centroid is replaced by the centre of all
#     filters.
#   - FIX: undefined values no longer become 0; a candidate that cannot be
#     measured is rejected, never "similar".
#   - CHANGED: multichannel sounds stay multichannel. All frames are measured,
#     not 50. Per-descriptor differences are drawn in comparable units.
#   - Because of these corrections numerical distances differ from v1.6. The
#     targets of the presets are unchanged.
#
#   B. NEW
#   - ADDED eight feature groups with their own calibrated distances. The unit
#     of a group comes from a small fixed family of transformations of the
#     source and has a lower limit; it is frozen for the run.
#   - ADDED Preserve / Transform / Free with aim, tolerance and priority, and
#     four honest results: fully feasible, feasible in what can be measured,
#     approximately feasible, best available with unresolved violations.
#     Requests that exclude each other are named before the search.
#   - ADDED Morphology (shapes of the level, spectral centre and periodicity
#     contours) and Relational structure (which of 12 regions resemble which).
#   - ADDED nine independent engines: displacement of events, varispeed,
#     granular (overlapping windows), spectral, noise (bursts, or a replaced
#     excitation), pitch, contrast, envelope of the source, space. Intensity 0
#     leaves an engine out completely.
#   - ADDED native varispeed as in 8-channel_speed_deviations.praat (Override
#     sampling frequency, Resample with precision 50) and four duration
#     policies. Nothing is compensated by PSOLA.
#   - ADDED an adaptive search over all intensities that learns from what each
#     engine really changed; no genetic algorithm.
#   - ADDED six output strategies, five arrangements, twelve presets, optional
#     Tables, a new figure, and a time report.
#   - The absolute level is kept in the new modes; only a peak above 0.95 is
#     lowered, for all outputs together. Global Distance still scales to 0.95.
#   - NOT included: genuine spectral flux, spatial aims for more than two
#     channels, constraints for single events.
#
# Changelog v1.5 (2026):
#
#   This release exists because v1.4's changelog item 6 described fixes
#   that were never written. The ceiling it added applies to
#   currentIntensity; every per-transform multiplier is applied AFTER
#   that, so nothing downstream was actually bounded.
#
#   CRITICAL - the derived grain probabilities were never clamped, and
#     two built-in presets were destroying their own source material
#     from the first iteration. Measured at each preset's INITIAL
#     intensity:
#       Granular  gi=1.500 -> swap 1.500, reverse 1.500, gate 1.050
#       Extreme   gi=2.250 -> swap 2.250, reverse 2.250, gate 1.800
#       Standard  gi=0.400 -> swap 0.160, reverse 0.120, gate 0.060
#     With gate > 1 every grain is silenced and with reverse > 1 every
#     grain is reversed first, so the granular layer was gone before
#     the noise stage put anything back. swapProb, reverseProb and
#     gateProb are now clamped to [0, 1]. THIS CHANGES GRANULAR AND
#     EXTREME AUDIO - they now actually contain granular material.
#
#   2 - The spectral multiplier (1 + mutAmp * sin) still goes negative,
#     and that is now a stated choice rather than an unnoticed one.
#     Measured ranges at each preset's initial intensity:
#       Standard  mutAmp 1.200 -> -0.20 .. 2.20
#       Spectral  mutAmp 3.375 -> -2.38 .. 4.38
#       Extreme   mutAmp 6.750 -> -5.75 .. 7.75
#     Negative values invert the phase of the affected bins.
#     allowSpectralInversion (script-level, near the top) selects:
#     1 = keep them, which is what every existing render of Spectral
#     and Extreme was made with, and the default; 0 = clamp mutAmp to
#     0.95 so the multiplier stays positive.
#
#   3 - A sub-5 ms final remainder is MERGED into the preceding grain
#     instead of being padded up to 5 ms. The grain arithmetic did
#     overrun: a 0.161 s input at a 0.080 s grain gives 80 + 80 + 1 ms,
#     the 1 ms tail was inflated to 5 ms, and the fragments summed to
#     0.165 s.
#     Measured end to end, though, the OUTPUT duration was correct in
#     both versions - 0.16100 s either way - because the granular pass
#     writes into a buffer pre-allocated at the source length, so the
#     extra 4 ms was clipped rather than appended. The real symptom was
#     therefore a duplicated ~5 ms fragment overlapping the end of the
#     buffer, not a duration error. Merging removes the duplicate and
#     makes the grain arithmetic honest.
#
#   4 - The RNG is returned to its safe state once all random
#     processing is done. v1.4 seeded it and never reset, leaving every
#     later script in the same Praat session running from a predictable
#     global sequence.
#
#   5 - The dead-dimension rationale is restated. Excluding a dimension
#     with near-zero source mean and variance is a NORMALISATION
#     decision, not a claim that the dimension is uninformative: a
#     steady tone's zero spectral flux is meaningful, and excluding it
#     makes the metric blind to a transformation that introduces flux.
#     That blind spot is the accepted cost of stable normalisation.
#
# Changelog v1.6 (2026):
#   - VISUALIZATION STANDARDIZATION ONLY; feature extraction, stochastic
#     transformation search, z-score-normalized distance metric,
#     transform probabilities/intensities and audio rendering are unchanged.
#   - Adopted the Praat AudioTools 8-inch page convention with explicit
#     inner viewports, suite-standard title/subtitle, typography, neutral
#     panel backgrounds, summary strip and full-page export viewport.
#   - Preserved the six analytical views: original/output waveforms,
#     original/output spectrograms, stochastic distance trace and
#     per-dimension feature-difference bars.
#   - Clarified that the iteration plot is a stochastic search trace,
#     not a monotonic convergence/descent curve.
#
# Changelog v1.4 (2026):
#
#   CRITICAL 1 - the reported distance was not the delivered file's
#     distance. Candidates were measured, the best was chosen, and
#     THEN Scale peak 0.95 was applied. Band energies, spectral flux
#     and several MFCC coefficients all scale with gain, so the file
#     the user receives sits at a different distance from the one
#     printed. Measured on a source peaking at 0.60: Scale peak 0.95
#     multiplied its energy by 2.51x - after the distance had been
#     fixed. v1.4 normalises the source AND every candidate to the
#     same peak BEFORE feature extraction, so the measured object and
#     the delivered object are the same object at the same gain. The
#     final Scale peak is gone.
#
#   CRITICAL 2 - degenerate dimensions could still decide the result.
#     v1.3's relative floor, (2% of |mean|)^2, does nothing when the
#     mean is ALSO zero - a steady tone's spectral flux, or a band
#     that is empty at this sample rate. The 10-sigma cap then bounds
#     the term but does not make it small: one saturated statistic
#     contributes 10^2 / 38 = 2.6316 to the distance, which is 263% of
#     the Standard target (1.0), 175% of Granular (1.5) and 658% of
#     Subtle (0.4). One dead dimension could push every iteration past
#     the target band on its own. v1.4 detects dimensions that carry
#     no usable NORMALISER in the original (variance and mean both
#     below an absolute floor), EXCLUDES them from the sum, and divides
#     by the number of statistics actually used. Excluded dimensions
#     are reported. Note this is a normalisation decision, not a claim
#     that such a dimension is uninformative: a steady tone's zero
#     spectral flux is meaningful, and excluding it makes the metric
#     blind to a transformation that introduces flux. The blind spot is
#     the accepted cost of stable normalisation.
#
#   CRITICAL 3 - the metric is a bag-of-frames timbral descriptor and
#     is now described as one. Despite the "50 frames x 19 dimensions
#     = 950 features" line, the distance reduces each dimension to its
#     mean and variance: 19 x 2 = 38 numbers. Both statistics are
#     invariant to frame order - verified on a toy dimension, where
#     reordering left mean and variance identical to six decimals - so
#     granular reordering and grain reversal are very nearly free,
#     while a small overall gain or energy change moves the distance a
#     great deal. That is a legitimate constraint to compose against,
#     but it constrains TIMBRAL DISTRIBUTION, not amount of structural
#     variation, and the header and report now say so. Adding
#     order-sensitivity (delta-MFCC statistics, onset density, envelope
#     autocorrelation) would need the fixed 19-slot layout reworked and
#     every preset target recalibrated; that is a redesign, not a fix,
#     and is deliberately NOT smuggled in here.
#
#   4 - Random_seed added (0 = unpredictable), and the search is
#     described for what it is. Each iteration redraws every swap,
#     reversal, gate, tilt, burst and pitch perturbation from scratch,
#     so consecutive iterations differ by BOTH the intensity change and
#     a fresh random realisation. The distance is therefore not a
#     monotone function of intensity and the "convergence" plot is a
#     stochastic search trace, not a descent curve. A measured 12-step
#     run against a target of 1.0 went
#       19.75, 22.99, 22.46, 18.39, 20.08, 17.29,
#       13.73, 13.00,  6.40,  2.39,  8.86,  7.18
#     - a clear downward trend with the distance nearly quadrupling
#     again at step 11. bestSound keeps the closest candidate
#     regardless, so the result is sound; the shape of the curve is
#     not evidence of convergence, and should not be read as such.
#
#   5 - Short inputs no longer get phantom grains. nGrains was forced
#     to at least 3: at a 0.08 s grain size, a 0.10 s or 0.14 s input
#     produced three intervals of which one started PAST the end of
#     the source, yielding a duplicate 5 ms fragment and breaking the
#     "duration preserved" contract. Now max(1, ceiling(...)).
#
#   6 - Intensity is bounded: the controller no longer raises it
#     without an upper limit, and the run reports when it is pinned at
#     Maximum_intensity.
#     CORRECTION (v1.5): this item ALSO claimed the derived
#     probabilities were clamped and the spectral multiplier was kept
#     positive. Neither was written. The ceiling applies to
#     currentIntensity, but every per-transform multiplier is applied
#     after it, so the derived values were still unbounded. See the
#     v1.5 entry.
#
#   7 - "Intensity contrast expansion" renamed Intensity contrast expansion.
#     It compares local intensity to the mean and scales gain
#     accordingly - dynamic-range expansion. No derivative, onset or
#     attack is computed anywhere in it.
#
#   8 - Band edges and the Mel ceiling follow Nyquist. Band 4 started
#     at a hardcoded 5000 Hz: at an 8 kHz sample rate (Nyquist 4000)
#     the whole band sat above Nyquist and contributed a dead
#     dimension - exactly the kind that CRITICAL 2 lets dominate.
#
#   9 - A silent input is rejected up front rather than being analysed
#     into degenerate dimensions and handed to peak normalisation.
#
#   10 - Output is MONO by design; multichannel input is summed before
#     analysis and rendering. This was never stated.
#
#   ON THE GRAIN JOINS (documented, not changed): every granular grain
#   gets its own fade-in and fade-out and the grains are laid end to
#   end with NO overlap, so each join passes through zero. At the
#   Standard settings that is roughly a 14 ms dip every 88 ms - audible
#   periodic scalloping that is part of this effect's sound, and part
#   of the measured distance, whether or not any reordering happened.
#   The same applies to the spectral-mutation segment joins. Converting
#   to overlap-add would change every preset's character and its
#   calibration; it is left alone deliberately and noted here so it is
#   not mistaken for a defect.
#
# Changelog v1.3 (2026):
#   - FIX: zero-variance feature dimensions exploded the distance;
#     relative floor plus a +/-10 sigma cap per dimension.
#   - FIX: granular pass discarded the tail remainder (floor ->
#     ceiling on the grain count).
#   - FIX: N_mfcc_coeffs locked to 12 (the 19-dim layout depends on it).
#   - ADDED: T5 skips the PSOLA round-trip on fully unvoiced input.
#   - ADDED: Play_result form gate.
#   - FIX: info header erased itself; noise-burst placement used a
#     reversed randomUniform range for very short inputs.
#
# Changelog v1.2 (2026):
#   - FIX: Noise-burst transform was a silent no-op. The mixing
#     Formula used "object[burstId, x - ...]" with x (a time
#     value) as the column index — Praat's object[] expects an
#     integer sample index, so reads always returned 0 and no
#     noise was added. Replaced with Formula (part) and proper
#     col-based indexing. The transform now actually works.
#   - FIX: presetName$ was being overwritten by a second dispatch
#     block that mislabeled presets 3-5 as "Extreme"/"Custom".
#     Removed the duplicate dispatch.
#   - SPEED: Granular grain assembly (T1) and spectral mutation
#     segment assembly (T2) used Concatenate in tight loops, which
#     rebuilds the entire growing buffer on every iteration —
#     classic O(n^2) cost. Replaced with pre-allocated output
#     buffers and Formula (part) in-place mixing per fragment.
#   - METRIC: MSE is now z-score normalized. Previously, the raw
#     MSE summed (mean_diff)^2 + (var_diff)^2 across 19 features
#     of wildly different scales — centroid (~2000-6000 Hz)
#     dominated by ~12 orders of magnitude over band energies
#     (~0.001-0.1). The "0.15 target" was effectively a squared-
#     centroid distance. Now each dimension's mean-diff is divided
#     by sqrt(orig_variance) and each var-diff by orig_variance,
#     so all features contribute proportionally. Distance values
#     now have an interpretation: 1.0 = average one-sigma shift
#     across features.
#   - RECALIBRATION: All preset target_distance values have been
#     adjusted for the new z-score scale. Old 0.05 -> new 0.4
#     (Subtle); old 0.15 -> new 1.0 (Standard); old 0.20 -> new
#     1.5 (Granular); old 0.25 -> new 1.8 (Spectral); old 0.40 ->
#     new 2.5 (Extreme). Custom users should expect targets
#     roughly 6-8x larger than v1.1 for equivalent transformation
#     amount.
#
# Category: Composition
# ============================================================
# ============================================================

if numberOfSelected ("Sound") <> 1
    exitScript: "Please select exactly ONE Sound object."
endif
inputSound = selected ("Sound")
originalName$ = selected$ ("Sound")

form Feature-Constrained Variation v2.1
    optionmenu Preset: 7
        option Custom
        option Subtle (spectral drift only)
        option Standard (balanced)
        option Granular (structural fracture)
        option Spectral (timbral destruction)
        option Extreme (full disruption)
        option Timbral Invariance
        option Morphological Invariance
        option Temporal Invariance
        option Dynamic Invariance
        option Harmonic Dissolution
        option Controlled Metamorphosis
        option Relational Preservation
        option Structural Redistribution
        option Spatial Metamorphosis
        option Maximum Novelty under Constraints
        option Variation Family
        option Contour without Identity
    optionmenu Constraint_mode: 1
        option From preset
        option Global Distance - Original
        option Selective Feature Constraints
        option Morphological Preservation
        option Relational Preservation
        option Diverse Variations under Constraints
    optionmenu Processing_quality: 2
        option Fast Exploration
        option Balanced
        option Full Search
    positive Transformation_strength 1.0
    positive Preservation_strictness 1.0
    optionmenu Duration_policy: 1
        option Preserve Source Duration
        option Free Duration
        option Target Duration
        option Local Varispeed
    positive Target_duration_s 8.0
    integer Number_of_variations_(0_=_preset) 0
    optionmenu Output_strategy: 1
        option From preset
        option Best Match
        option Variation Family
        option Diverse Feasible Solutions
        option Transformation Spectrum
        option Constraint Frontier
        option Maximum Novelty under Constraints
    optionmenu Output_mode: 1
        option Preserve Source Channels
        option Stereo
    integer Random_seed 0
    boolean Edit_parameters 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

@mainRoutine

###############################################################################
###############################################################################
# PROCEDURES
###############################################################################
###############################################################################

procedure mainRoutine
    clockSum# = zero# (7)
    clockNow = 1
    opSum# = zero# (17)
    opCount# = zero# (17)
    opNow = 1
    opDepth = 0
    stopwatch
    nTemp = 0
    nCache = 0
    nAux = 0
    writeInfoLine: "=== Feature-Constrained Variation v2.1: Composing with Invariants ==="
    @presetValues
    @formValues
    if edit_parameters
        @editWindows
        stopwatch
    endif
    # --- PARAMETERS ARE FINAL ---
    @loadSource
    @setUpMeasurement
    @clock: 2
    @analyseSource
    @clock: 1
    @setUpEngines
    rate$ = ""
    resPrec = 50
    lowReady = 0
    lowFs = 0
    if random_seed > 0
        seedBase = random_seed
        seedLabel$ = string$ (random_seed)
    else
        random_initializeSafelyAndUnpredictably ()
        seedBase = randomInteger (1, 1000000000)
        seedLabel$ = "unpredictable (this run: " + string$ (seedBase) + ")"
    endif
    if mode = 1
        @legacySearch
    else
        @presetEngines
        @checkRequest
        @reportRequest
        @constraintSearch
        @makeOutputs
        @reportResult
    endif
    if draw_visualization
        @clock: 7
        if mode = 1
            @legacyFigure
        else
            @constraintFigure
        endif
        @clock: 1
    endif
    random_initializeSafelyAndUnpredictably ()
    if keepTables and mode > 1
        @clock: 7
        @makeTables
        @clock: 1
    endif
    @cleanUp
    @reportClock
    selectObject: finalSound
    if play_result
        Play
    endif
    selectObject: finalSound
    for .i from 2 to nOut
        plusObject: outSound [.i]
    endfor
    if arrangedSound > 0
        plusObject: arrangedSound
    endif
endproc

# Two views of the same time, both without overlap: the stage of the run
# (clock) and the operation (tic ... toc, which may be nested).
procedure lap
    .t = stopwatch
    clockSum# [clockNow] = clockSum# [clockNow] + .t
    opSum# [opNow] = opSum# [opNow] + .t
endproc

procedure clock: .k
    @lap
    clockNow = .k
endproc

procedure tic: .k
    @lap
    opDepth += 1
    opStack [opDepth] = opNow
    opNow = .k
    opCount# [.k] = opCount# [.k] + 1
endproc

procedure toc
    @lap
    opNow = opStack [opDepth]
    opDepth -= 1
endproc

procedure reportClock
    @clock: 1
    .n$# = { "preparation and report", "source analysis", "calibration", "search", "full-resolution check of candidates", "final outputs and their verification", "visualization and tables" }
    .o$# = { "everything else", "displacement of events", "varispeed (resampling)", "granular", "spectral", "noise / LPC", "pitch (PSOLA)", "contrast", "envelope", "space", "mel spectrum: timbre, level, centroid", "harmonicity", "pitch analysis", "temporal structure", "spatial analysis", "relational structure", "search decisions and selection" }
    appendInfoLine: ""
    appendInfoLine: "TIME (s): total ", fixed$ (sum (clockSum#), 2)
    .t$ = ""
    for .i to size (clockSum#)
        if clockSum# [.i] >= 0.005
            .t$ = .t$ + "  " + .n$# [.i] + " " + fixed$ (clockSum# [.i], 2) + ";"
        endif
    endfor
    appendInfoLine: "  by stage:", .t$
    appendInfoLine: "  by operation (seconds, times):"
    for .i to size (opSum#)
        if opCount# [.i] > 0 or .i = 1
            appendInfoLine: "    ", left$ (.o$# [.i] + "                                        ", 40), " ", fixed$ (opSum# [.i], 2), if .i > 1 then "   " + string$ (opCount# [.i]) else "" fi
        endif
    endfor
    if mode > 1
        appendInfoLine: "  ", nEval, " candidates of at most ", budget, "; calibration family ", famN, "; analyses ", analyses, " (", completeAnalyses, " complete, with harmonicity ", harmAnalyses, ", with pitch ", pitchAnalyses, "); stopped early ", nRejected
        appendInfoLine: "  taken from memory instead of made: transformed sounds ", cacheHits, " of ", cacheHits + engineRuns, "; varispeed segments ", auxHit# [1], " of ", auxAsk# [1], "; spectra ", auxHit# [2], " of ", auxAsk# [2], "; noise and LPC ", auxHit# [3], " of ", auxAsk# [3], "; pulses and pitch ", auxHit# [4], " of ", auxAsk# [4], "; complete measurements ", sameHits, " of ", nEval
        appendInfoLine: "  most memory held for this: ", fixed$ (memPeak * 8 / 1e6, 0), " MB"
    endif
endproc

procedure stopRun: .t$
    @cleanUp
    random_initializeSafelyAndUnpredictably ()
    exitScript: .t$
endproc

procedure keepTemp: .id
    nTemp += 1
    temp_id [nTemp] = .id
endproc

procedure cleanUp
    for .i to nTemp
        nocheck removeObject: temp_id [.i]
    endfor
    nTemp = 0
    @emptyCache
endproc

# ------------------------------------------------------------------------------
# Source
# ------------------------------------------------------------------------------

procedure loadSource
    selectObject: inputSound
    fs = Get sampling frequency
    n_ch = Get number of channels
    srcN = Get number of samples
    srcDur = srcN / fs
    if srcDur < 0.05
        exitScript: "The Sound is too short to analyse (", fixed$ (srcDur, 3), " s; at least 0.05 s is needed)."
    endif
    .rms = Get root-mean-square: 0, 0
    if .rms = undefined or .rms < 1e-6
        exitScript: "The selected Sound is silent (or near-silent); nothing to vary."
    endif
    if fs < 4000
        exitScript: "The sampling frequency is too low (", fs, " Hz; at least 4000 Hz is needed)."
    endif
    base_id = Copy: "source"
    Scale times to: 0, srcDur
    chN = n_ch
    if output_mode = 2 and n_ch > 2
        # downmix: odd channels to the left, even ones to the right (means)
        .l$ = "0"
        .r$ = "0"
        for .c to n_ch
            if .c mod 2
                .l$ = .l$ + " + object [" + string$ (base_id) + ", " + string$ (.c) + ", col]"
            else
                .r$ = .r$ + " + object [" + string$ (base_id) + ", " + string$ (.c) + ", col]"
            endif
        endfor
        .x = Create Sound from formula: "source", 2, 0, srcDur, fs, "if row = 1 then (" + .l$ + ") / " + string$ (ceiling (n_ch / 2)) + " else (" + .r$ + ") / " + string$ (floor (n_ch / 2)) + " fi"
        removeObject: base_id
        base_id = .x
        chN = 2
    endif
    @keepTemp: base_id
    outCh = if output_mode = 2 then 2 else chN fi
    # one channel for harmonicity and pitch: the mix, or the strongest channel
    # where the channels cancel each other
    analysisChannel = 0
    if chN > 1
        .best = -1
        for .c to chN
            selectObject: base_id
            .t = Extract one channel: .c
            .r = Get root-mean-square: 0, 0
            removeObject: .t
            if .r > .best
                .best = .r
                .ch = .c
            endif
        endfor
        selectObject: base_id
        .t = Convert to mono
        .r = Get root-mean-square: 0, 0
        removeObject: .t
        if .r < 0.1 * .best
            analysisChannel = .ch
            appendInfoLine: "NOTE: the channels cancel each other in a mix; harmonicity and pitch are measured in channel ", .ch, "."
        endif
    endif
    appendInfoLine: "Source: ", originalName$, ", ", fixed$ (srcDur, 3), " s, ", fs, " Hz, ", n_ch, " channel(s)"
endproc

procedure analyseSource
    @wantAll
    @analyse: base_id, 1, 1
    if not a_valid
        @stopRun: "The acoustic analysis of the source failed; no distance can be measured."
    endif
    srcF# = a_f#
    srcOk# = a_ok#
    srcVoiced = a_ok# [3]
    srcFrames = a_nf
    srcLevel = a_level
    srcCentroid = a_centroid
    srcHnr = a_hnr
    srcF0 = a_f0
    srcRange = a_range
    srcSil = a_sil
    srcOnsets = a_nOn
    srcPer = a_f# [iHar + 1]
    srcShare = a_f# [iHar + 2]
    srcCorr = a_corr
    srcOnT# = a_onT#
    srcLevBins# = a_levBins#
    srcCenBins# = a_cenBins#
    srcPerBins# = a_perBins#
    srcSsm## = a_ssm##
    @rawDistance: 5, srcF#, srcF#
    srcOk# [5] = rawDistance.ok
    srcOk# [7] = a_ok# [7] and outCh <= 2
    @levelOf: base_id
    srcLev# = levelOf.v#
    srcLevMax = levelOf.max
    # the events: from onset to onset. Stretches longer than eventMax are
    # divided into equal parts; those cuts are no onsets, and they are counted.
    .cut# = zero# (5000)
    .n = 0
    .last = 0
    cutsMade = 0
    for .i to srcOnsets + 1
        .to = if .i > srcOnsets then srcN else round (srcOnT# [.i] * fs) fi
        if .to - .last >= 0.05 * fs and (.i > srcOnsets or srcN - .to >= 0.05 * fs) or .i > srcOnsets
            .k = max (1, ceiling ((.to - .last) / fs / eventMax - 0.2))
            for .j to .k
                if .n < 4999
                    .n += 1
                    .cut# [.n] = round (.last + .j * (.to - .last) / .k)
                    cutsMade += .j < .k
                endif
            endfor
            .last = .to
        endif
    endfor
    .cut# [.n] = srcN
    evN = .n
    evA# = zero# (evN)
    evLen# = zero# (evN)
    .last = 0
    for .i to evN
        evA# [.i] = .last + 1
        evLen# [.i] = .cut# [.i] - .last
        .last = .cut# [.i]
    endfor
    appendInfoLine: "        onsets ", srcOnsets, ", used as ", evN, " movable parts (", cutsMade, " cuts inside long stretches); periodic share ", fixed$ (srcShare, 2), "; median F0 ", if srcVoiced then fixed$ (srcF0, 0) + " Hz" else "not reliable" fi
endproc

# ------------------------------------------------------------------------------
# Presets
# ------------------------------------------------------------------------------

procedure presetValues
    presetTitle$# = { "Custom", "Subtle", "Standard", "Granular", "Spectral", "Extreme", "Timbral Invariance", "Morphological Invariance", "Temporal Invariance", "Dynamic Invariance", "Harmonic Dissolution", "Controlled Metamorphosis", "Relational Preservation", "Structural Redistribution", "Spatial Metamorphosis", "Maximum Novelty under Constraints", "Variation Family", "Contour without Identity" }
    title$ = presetTitle$# [preset]
    legacyPreset = preset <= 6
    keepTables = 0
    editBudget = 0
    # 1 automatic: drafts, complete candidates for everything that counts, and
    #   an end when nothing improves
    # 2 reference: every candidate complete, the whole budget, as in v2.0
    # 3 like 1, but long searches explore at half the sample rate
    searchMode = 1
    keepCalibration = 0
    engineOff$ = ""
    nRejected = 0
    famN = 0
    frontN = 0
    exhausted = 0
    pinned = 0
    budget = 0
    nEval = 0
    arrangedSound = 0
    arrangement = 1
    # groups:  timbre harm pitch dynam morph temp space relat
    # states: 1 preserve, 2 transform, 3 free
    state# = { 1, 3, 3, 3, 3, 2, 3, 3 }
    aim# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    tol# = { 0.5, 0.5, 0.5, 0.5, 0.5, 0.4, 0.5, 0.5 }
    prio# = { 1, 1, 1, 1, 1, 1, 1, 1 }
    # engines: displacement varispeed granular spectral noise pitch contrast envelope space
    enabled# = { 1, 0, 1, 1, 1, 0, 1, 0, 0 }
    # engine settings, in this order: neighbours moved together, varispeed
    # range (st), sign (0 = random), grain ms, scatter ms, share reversed, share
    # left out, spectral segments, spectral range dB, spectral shift Hz, noise
    # kind (1 bursts, 2 replaced excitation), noise grows in time, bursts per s,
    # pitch range st, contrast (1 expand, -1 compress, 0 either), spatial spread
    standard# = { 2, 12, 0, 80, 400, 0.5, 0, 1, 18, 0, 2, 0, 8, 6, 1, 1 }
    set# = standard#
    # 1 the whole sound at one speed, 2 every event at its own
    speedScope = 2
    eventMax = 0.5
    presetStrategy = 1
    presetN = 1
    presetMode = 2
    apart = 0.4
    if legacyPreset
        presetMode = 1
    elsif preset = 7
        # the same sounds in another temporal organization
        state# = { 1, 3, 3, 3, 3, 2, 3, 3 }
        tol# [1] = 0.35
        aim# [6] = 0.9
        enabled# = { 1, 0, 1, 0, 0, 0, 0, 0, 0 }
        set# [4] = 120
        set# [6] = 0.2
    elsif preset = 8
        # the course of level, spectral centre and periodicity stays, the
        # absolute spectrum changes
        state# = { 2, 3, 3, 3, 1, 3, 3, 3 }
        aim# [1] = 1.2
        tol# [5] = 0.4
        enabled# = { 0, 1, 0, 1, 1, 1, 0, 1, 0 }
        speedScope = 1
    elsif preset = 9
        # attacks and pauses stay where they are, the spectrum changes
        state# = { 2, 3, 3, 3, 3, 1, 3, 3 }
        aim# [1] = 1.2
        tol# [6] = 0.4
        enabled# = { 0, 0, 0, 1, 1, 1, 0, 0, 0 }
        set# [8] = 3
    elsif preset = 10
        # the level contour stays; texture and material change
        state# = { 2, 3, 3, 1, 3, 3, 3, 3 }
        aim# [1] = 1
        tol# [4] = 0.4
        enabled# = { 1, 0, 1, 1, 1, 0, 0, 1, 0 }
        set# [4] = 40
        set# [7] = 0.3
        set# [11] = 1
    elsif preset = 11
        # periodic material turns into noise along the time axis
        state# = { 3, 2, 3, 1, 3, 1, 3, 3 }
        aim# [2] = 1.2
        tol# [4] = 0.6
        tol# [6] = 0.6
        enabled# = { 0, 0, 0, 1, 1, 0, 0, 1, 0 }
        set# [12] = 1
        set# [9] = 9
    elsif preset = 12
        # three groups move by a stated amount, two stay inside limits
        state# = { 2, 2, 3, 1, 3, 2, 3, 3 }
        aim# = { 0.7, 0.7, 1, 1, 1, 0.7, 1, 1 }
        tol# = { 0.3, 0.4, 0.5, 0.8, 0.5, 0.3, 0.5, 0.5 }
        enabled# = { 1, 0, 1, 1, 1, 1, 0, 1, 0 }
    elsif preset = 13
        # which regions resemble which stays; what they are changes
        state# = { 2, 3, 3, 3, 3, 3, 3, 1 }
        aim# [1] = 1.2
        tol# [8] = 0.4
        enabled# = { 0, 1, 0, 1, 1, 1, 0, 0, 0 }
        speedScope = 1
        set# [9] = 24
    elsif preset = 14
        # larger groups of events in a new order; global statistics stay
        state# = { 1, 1, 3, 3, 3, 3, 3, 2 }
        tol# [1] = 0.3
        tol# [2] = 0.4
        aim# [8] = 1.2
        enabled# = { 1, 0, 0, 0, 0, 0, 0, 0, 0 }
        set# [1] = 4
    elsif preset = 15
        state# = { 1, 3, 3, 1, 1, 1, 2, 3 }
        tol# = { 0.3, 0.5, 0.5, 0.4, 0.4, 0.4, 0.4, 0.5 }
        aim# [7] = 1
        enabled# = { 0, 0, 0, 0, 0, 0, 0, 0, 1 }
    elsif preset = 16
        # whatever keeps the level contour and the attacks, as far as possible
        state# = { 3, 3, 3, 1, 3, 1, 3, 3 }
        tol# [4] = 0.6
        tol# [6] = 0.5
        enabled# = { 1, 1, 1, 1, 1, 1, 0, 1, 0 }
        set# [8] = 4
        set# [9] = 24
        set# [10] = 600
        presetStrategy = 6
        apart = 0.5
    elsif preset = 17
        state# = { 1, 3, 3, 3, 3, 2, 3, 3 }
        tol# [1] = 0.5
        aim# [6] = 1
        tol# [6] = 0.6
        enabled# = { 1, 1, 1, 0, 0, 0, 1, 0, 0 }
        set# [2] = 5
        set# [6] = 0.4
        presetStrategy = 2
        presetN = 4
    elsif preset = 18
        # a strong contour, and as little as possible of the old material
        state# = { 2, 3, 3, 1, 1, 3, 3, 3 }
        aim# [1] = 1.8
        tol# [1] = 0.5
        tol# [4] = 0.7
        tol# [5] = 0.5
        enabled# = { 0, 1, 0, 1, 1, 0, 0, 1, 0 }
        speedScope = 1
        set# [9] = 30
        set# [10] = 800
    endif
    @legacyPresets
endproc

procedure legacyPresets
    # the values of v1.6; Custom starts from the old form defaults
    useGranular = 1
    useSpectralMutation = 1
    useTransientExagg = 1
    useNoiseBursts = 1
    usePitchJitter = 1
    granularMult = 1.0
    spectralMult = 1.0
    transientMult = 1.0
    noiseMult = 1.0
    pitchMult = 1.0
    grainSizeBase = 0.08
    grainSizeShrink = 0.06
    grainSizeFloor = 0.015
    swapScale = 0.9
    reverseScale = 0.8
    gateScale = 0.5
    targetDistance = 1.0
    tolerance = 0.25
    maxIterations = 15
    initialIntensity = 0.8
    intensityStep = 0.2
    maximumIntensity = 3.0
    nMutSegs = 6
    noiseLevel = 0.02
    tiltScale = 2.0
    segEmphScale = 1.5
    allowSpectralInversion = 1
    if preset = 2
        targetDistance = 0.4
        tolerance = 0.12
        maxIterations = 8
        initialIntensity = 0.4
        intensityStep = 0.1
        nMutSegs = 4
        noiseLevel = 0.005
        tiltScale = 0.8
        segEmphScale = 0.5
        useGranular = 0
        useNoiseBursts = 0
        usePitchJitter = 0
        spectralMult = 0.6
        transientMult = 0.3
    elsif preset = 3
        granularMult = 0.5
        grainSizeBase = 0.12
        grainSizeShrink = 0.04
        grainSizeFloor = 0.04
        swapScale = 0.4
        reverseScale = 0.3
        gateScale = 0.15
        pitchMult = 0.5
        noiseMult = 0.5
    elsif preset = 4
        targetDistance = 1.5
        tolerance = 0.35
        initialIntensity = 1.0
        intensityStep = 0.25
        nMutSegs = 3
        noiseLevel = 0.005
        tiltScale = 0.5
        segEmphScale = 0.3
        granularMult = 1.5
        grainSizeBase = 0.06
        grainSizeShrink = 0.04
        grainSizeFloor = 0.012
        swapScale = 1.0
        reverseScale = 1.0
        gateScale = 0.7
        useSpectralMutation = 0
        useTransientExagg = 0
        pitchMult = 0.3
        noiseMult = 0.3
    elsif preset = 5
        targetDistance = 1.8
        tolerance = 0.30
        initialIntensity = 0.9
        nMutSegs = 10
        noiseLevel = 0.04
        tiltScale = 4.0
        segEmphScale = 2.5
        useGranular = 0
        spectralMult = 1.5
        noiseMult = 2.0
        pitchMult = 1.2
    elsif preset = 6
        targetDistance = 2.5
        tolerance = 0.50
        maxIterations = 20
        initialIntensity = 1.5
        intensityStep = 0.3
        nMutSegs = 8
        noiseLevel = 0.06
        tiltScale = 5.0
        segEmphScale = 3.0
        granularMult = 1.5
        grainSizeBase = 0.05
        grainSizeShrink = 0.04
        grainSizeFloor = 0.010
        swapScale = 1.0
        reverseScale = 1.0
        gateScale = 0.8
        spectralMult = 1.5
        transientMult = 1.5
        noiseMult = 2.0
        pitchMult = 1.5
    endif
endproc

procedure unpack: .v#
    dispGroup = round (.v# [1])
    speedRange = .v# [2]
    speedSign = .v# [3]
    grainMs = .v# [4]
    grainScatter = .v# [5]
    grainReverse = .v# [6]
    grainOmit = .v# [7]
    specSegments = .v# [8]
    specRange = .v# [9]
    specShift = .v# [10]
    noiseKind = .v# [11]
    noiseRamp = .v# [12]
    noiseDensity = .v# [13]
    pitchRange = .v# [14]
    contrastSign = .v# [15]
    spatialSpread = .v# [16]
endproc

procedure standardEngines
    @unpack: standard#
endproc

procedure presetEngines
    @unpack: set#
endproc

procedure formValues
    mode = if constraint_mode = 1 then presetMode else constraint_mode - 1 fi
    # modes: 1 global distance, 2 selective, 3 morphological, 4 relational,
    # 5 diverse. 2 to 5 are one engine; 3 to 5 only change the request.
    if mode = 1 and not legacyPreset
        appendInfoLine: "NOTE: ", title$, " describes constraints; Global Distance uses its Custom values instead."
        title$ = "Custom"
        preset = 1
    endif
    if mode > 1 and legacyPreset and preset > 1
        appendInfoLine: "NOTE: ", title$, " describes the global search only; the constraints start from the Custom values (timbre preserved, temporal structure transformed)."
    endif
    if mode = 3
        state# [5] = 1
        if state# [1] = 1
            state# [1] = 2
        endif
        if state# [6] = 2
            state# [6] = 3
        endif
        enabled# = { 0, 0, 0, 1, 1, 1, 0, 1, 0 }
    elsif mode = 4
        state# [8] = 1
        if state# [1] = 1
            state# [1] = 2
        endif
        if state# [6] = 2
            state# [6] = 3
        endif
        enabled# = { 0, 0, 0, 1, 1, 1, 0, 0, 0 }
    endif
    strategy = if output_strategy = 1 then presetStrategy else output_strategy - 1 fi
    nWant = if number_of_variations > 0 then number_of_variations else presetN fi
    if mode = 5
        if output_strategy = 1
            strategy = 3
        endif
        if number_of_variations = 0
            nWant = max (4, presetN)
        endif
    endif
    if number_of_variations = 0 and strategy > 1 and strategy < 6 and nWant < 2
        nWant = 4
    endif
    if number_of_variations > 1 and strategy = 1
        # several best matches are a family
        strategy = 2
    endif
    durPolicy = duration_policy
    formStrange = processing_quality <> 2 or transformation_strength <> 1 or preservation_strictness <> 1 or duration_policy <> 1 or number_of_variations <> 0 or output_strategy <> 1
    # one speed for everything changes the duration, so it needs a policy that
    # allows it; otherwise the events get speeds of their own that cancel out
    if durPolicy = 1 or durPolicy = 4
        if speedScope = 1 and enabled# [2] and mode > 1
            appendInfoLine: "NOTE: one speed for the whole sound cannot keep the duration. Varispeed works on single events here; choose Free Duration for the whole sound."
        endif
        speedScope = 2
    endif
    if durPolicy = 3 and mode > 1
        if not enabled# [2]
            enabled# [2] = 1
            appendInfoLine: "NOTE: Target Duration is reached by varispeed, so varispeed was switched on."
        endif
    endif
    if durPolicy = 4 and mode > 1
        enabled# [2] = 1
    endif
endproc

# ------------------------------------------------------------------------------
# Windows behind Edit parameters
# ------------------------------------------------------------------------------

procedure editWindows
    if mode = 1
        beginPause: "Global Distance - Original: " + title$
            positive: "Target distance", targetDistance
            positive: "Tolerance", tolerance
            natural: "Max iterations", maxIterations
            positive: "Initial intensity", initialIntensity
            positive: "Intensity step", intensityStep
            positive: "Maximum intensity", maximumIntensity
            natural: "N mut segments", nMutSegs
            positive: "Noise level", noiseLevel
            positive: "Tilt scale", tiltScale
            positive: "Seg emph scale", segEmphScale
            boolean: "Allow spectral inversion", allowSpectralInversion
        .c = endPause: "Cancel", "OK", 2, 1
        if .c = 1
            exitScript ()
        endif
        targetDistance = target_distance
        maxIterations = max_iterations
        initialIntensity = initial_intensity
        intensityStep = intensity_step
        maximumIntensity = maximum_intensity
        nMutSegs = n_mut_segments
        noiseLevel = noise_level
        tiltScale = tilt_scale
        segEmphScale = seg_emph_scale
        allowSpectralInversion = allow_spectral_inversion
    else
        .n$# = { "Timbre", "Harmonicity", "Pitch", "Dynamics", "Morphology", "Temporal", "Spatial", "Relational" }
        beginPause: "Feature constraints: " + title$
            comment: "Distance 1 = a typical change of this group. Preserve: at most the tolerance."
            comment: "Transform: inside aim +/- tolerance. Free: no influence. Aim is used by Transform only."
            for .g to 8
                optionmenu: .n$# [.g], state# [.g]
                    option: "Preserve"
                    option: "Transform"
                    option: "Free"
            endfor
            comment: "One number for each group, in the order above:"
            sentence: "Aims", string$ (aim# [1]) + " " + string$ (aim# [2]) + " " + string$ (aim# [3]) + " " + string$ (aim# [4]) + " " + string$ (aim# [5]) + " " + string$ (aim# [6]) + " " + string$ (aim# [7]) + " " + string$ (aim# [8])
            sentence: "Tolerances", string$ (tol# [1]) + " " + string$ (tol# [2]) + " " + string$ (tol# [3]) + " " + string$ (tol# [4]) + " " + string$ (tol# [5]) + " " + string$ (tol# [6]) + " " + string$ (tol# [7]) + " " + string$ (tol# [8])
            sentence: "Priorities", "1 1 1 1 1 1 1 1"
        .c = endPause: "Cancel", "Next", 2, 1
        if .c = 1
            exitScript ()
        endif
        state# = { timbre, harmonicity, pitch, dynamics, morphology, temporal, spatial, relational }
        @eight: aims$, "Aims"
        aim# = eight.v#
        @eight: tolerances$, "Tolerances"
        tol# = eight.v#
        @eight: priorities$, "Priorities"
        prio# = eight.v#

        beginPause: "Transformation engines: " + title$
            boolean: "Displacement", enabled# [1]
            boolean: "Varispeed", enabled# [2]
            boolean: "Granular", enabled# [3]
            boolean: "Spectral", enabled# [4]
            boolean: "Noise", enabled# [5]
            boolean: "Pitch movement", enabled# [6]
            boolean: "Contrast", enabled# [7]
            boolean: "Envelope of source", enabled# [8]
            boolean: "Space", enabled# [9]
            comment: "Space needs a stereo source or Output mode = Stereo; Pitch needs voiced material."
            natural: "Events moved together", set# [1]
            real: "Varispeed range st", set# [2]
            real: "Pitch range st", set# [14]
            real: "Spatial spread", set# [16]
        .c = endPause: "Cancel", "Next", 2, 1
        if .c = 1
            exitScript ()
        endif
        enabled# = { displacement, varispeed, granular, spectral, noise, pitch_movement, contrast, envelope_of_source, space }
        set# [1] = events_moved_together
        set# [2] = varispeed_range_st
        set# [14] = pitch_range_st
        set# [16] = spatial_spread

        beginPause: "Engine settings and output: " + title$
            positive: "Grain ms", set# [4]
            real: "Grain scatter ms", set# [5]
            real: "Share of grains reversed", set# [6]
            real: "Share of grains left out", set# [7]
            natural: "Spectral segments", set# [8]
            real: "Spectral range dB", set# [9]
            real: "Spectral shift Hz", set# [10]
            optionmenu: "Noise kind", set# [11]
                option: "Bursts"
                option: "Replaced excitation"
            boolean: "Noise grows in time", set# [12]
            optionmenu: "Contrast direction", set# [15] + 2
                option: "Compress"
                option: "Either"
                option: "Expand"
            comment: "Evaluation budget: 0 = from Processing quality"
            integer: "Evaluation budget", 0
            optionmenu: "Search", searchMode
                option: "Automatic (drafts, then complete)"
                option: "Reference: complete, whole budget"
                option: "Half sample rate first (long searches)"
            real: "Smallest difference between variations", apart
            optionmenu: "Arrangement", arrangement
                option: "Separate Sounds"
                option: "+ Variation Sequence"
                option: "+ Source and Variations"
                option: "+ Stereo Comparison (first two)"
                option: "+ Layered Variations"
            boolean: "Keep tables", keepTables
            boolean: "Keep calibration for next runs", keepCalibration
        .c = endPause: "Cancel", "OK", 2, 1
        if .c = 1
            exitScript ()
        endif
        set# [4] = grain_ms
        set# [5] = grain_scatter_ms
        set# [6] = share_of_grains_reversed
        set# [7] = share_of_grains_left_out
        set# [8] = spectral_segments
        set# [9] = spectral_range_dB
        set# [10] = spectral_shift_Hz
        set# [11] = noise_kind
        set# [12] = noise_grows_in_time
        set# [15] = contrast_direction - 2
        editBudget = evaluation_budget
        searchMode = search
        keepCalibration = keep_calibration_for_next_runs
        apart = smallest_difference_between_variations
        keepTables = keep_tables
    endif
endproc

procedure eight: .t$, .name$
    .w$# = splitByWhitespace$# (.t$)
    if size (.w$#) <> 8
        exitScript: .name$, ": please give 8 numbers, one for each group (got ", size (.w$#), ")."
    endif
    .v# = zero# (8)
    for .i to 8
        .v# [.i] = number (.w$# [.i])
        if .v# [.i] = undefined or .v# [.i] < 0
            exitScript: .name$, ": number ", .i, " is not a valid value (", .w$# [.i], ")."
        endif
    endfor
endproc

###############################################################################
###############################################################################
# MEASUREMENT
#
# One MelSpectrogram per channel (power, averaged over the channels, so that
# opposite polarity cannot cancel) gives everything except harmonicity, pitch
# and space. The first filter lies at 100 mel with a distance of 100 mel and
# the upper limit is in mel; Praat's mel is 550 * ln (1 + f / 550).
# A constant floor 50 dB below the loudest frame of the same sound is added to
# the power: digital silence cannot dominate, and a change of the overall gain
# changes nothing except the reported absolute level.
###############################################################################
###############################################################################

procedure setUpMeasurement
    nGroup = 8
    groupName$# = { "Timbre", "Harmonicity", "Pitch", "Dynamics", "Morphology", "Temporal", "Spatial", "Relational" }
    groupUnit$# = { "dB (spectral envelope)", "periodicity (0-1)", "octaves", "dB (level contour)", "1 - correlation", "onset profile", "balance / correlation", "1 - correlation" }
    # places of the groups in one feature row
    nK = 16
    nOn = 24
    nReg = 12
    nPair = nReg * (nReg - 1) / 2
    iTim = 0
    iHar = 12
    iPit = 14
    iDyn = 16
    iMorC = 16 + nK + 1
    iMorP = iMorC + nK
    iTem = iMorP + nK
    iSpa = iTem + nOn + 2
    iRel = iSpa + 9
    nFeat = iRel + nPair
    @setUpMel
    analyses = 0
    completeAnalyses = 0
    regFrames = 0
    @wantAll
    pitchAnalyses = 0
    harmAnalyses = 0
endproc

# The filters below the Nyquist frequency of the current rate
procedure setUpMel
    melTop = hertzToMel (fs / 2)
    # how many filters Praat makes below that limit is asked, not assumed
    .x = Create Sound from formula: "probe", 1, 0, 0.2, fs, "sin (1000 * x)"
    .y = noprogress To MelSpectrogram: 0.025, 0.01, 100, 100, melTop
    .z = To Matrix: "no"
    nMel = Get number of rows
    removeObject: .x, .y, .z
    nCep = min (12, nMel - 1)
    dct## = zero## (12, nMel)
    melAt# = zero# (nMel)
    for .j to nMel
        melAt# [.j] = 100 * .j
        for .k to nCep
            dct## [.k, .j] = cos (pi * .k * (.j - 0.5) / nMel)
        endfor
    endfor
endproc

# Which groups are measured: all of them, or only those that the request, the
# choice between solutions, or another group really uses. A group that is left
# out stays "not measured" (undefined); it never counts as a distance of 0.
# Timbre, level and spectral centre come together from the mel spectrum.
# Morphology needs the periodicity contour, so it asks for harmonicity.
procedure wantAll
    want# = zero# (nGroup) + 1
endproc

procedure wantSearch
    .several = strategy = 2 or strategy = 3 or strategy = 6
    want# = zero# (nGroup) + 1
    want# [6] = state# [6] <= 2 or .several
    want# [7] = state# [7] <= 2 or (.several and outCh = 2)
    want# [8] = state# [8] <= 2 or .several
endproc

# Everything about one sound: feature row a_f#, validity a_ok#, raw values and
# trajectories. .harm and .pitch switch the two slower analyses on.
procedure analyse: .snd, .harm, .pitch
    @tic: 11
    analyses += 1
    completeAnalyses += .harm and .pitch and min (want#) > 0
    a_ok# = zero# (nGroup)
    a_f# = zero# (nFeat)
    selectObject: .snd
    a_dur = Get total duration
    .n = Get number of samples
    .c = Get number of channels
    a_rms = Get root-mean-square: 0, 0
    if a_rms = undefined
        a_rms = 0
    endif
    a_level = if a_rms > 0 then 20 * log10 (a_rms / 2e-5) else undefined fi
    a_valid = a_rms > 1e-7 and a_dur >= 0.05
    if a_valid
        .step = max (0.01, a_dur / 1200)
        .sum = 0
        for .ch to .c
            selectObject: .snd
            .x = if .c = 1 then do ("Copy...", "x") else do ("Extract one channel...", .ch) fi
            selectObject: .x
            .pad = 0
            if a_dur < 0.12
                # the analysis window needs a little room
                .pad = 0.04
                .y = Create Sound from formula: "pad", 1, 0, a_dur + 0.08, fs, "0"
                Formula: "object [" + string$ (.x) + ", 1, col - " + string$ (round (0.04 * fs)) + "]"
                removeObject: .x
                .x = .y
            endif
            selectObject: .x
            .mel = noprogress To MelSpectrogram: 0.025, .step, 100, 100, melTop
            a_nf = Get number of frames
            a_t1 = Get time from frame number: 1
            a_t1 -= .pad
            .mt = To Matrix: "no"
            removeObject: .x, .mel
            if .sum = 0
                .sum = .mt
            else
                selectObject: .sum
                Formula: "self + object [" + string$ (.mt) + ", row, col]"
                removeObject: .mt
            endif
        endfor
        selectObject: .sum
        .r = Get number of rows
        if .r > nMel
            .r = nMel
        endif
        .p## = Get all values
        .one# = zero# (numberOfRows (.p##)) + 1
        a_tot# = mul# (.one#, .p##)
        .max = max (a_tot#)
        if .max = undefined or .max <= 0
            a_valid = 0
        endif
    endif
    if a_valid
        .fl = .max * 1e-5 / nMel
        Formula: "10 * log10 (self + " + string$ (.fl) + ")"
        a_l## = Get all values
        removeObject: .sum
        a_step = .step
        .mel# = zero# (numberOfRows (.p##))
        for .j to size (.mel#)
            .mel# [.j] = 100 * .j
        endfor
        .num# = mul# (.mel#, .p##)
        a_lev# = zero# (a_nf)
        a_cen# = zero# (a_nf)
        a_act# = zero# (a_nf)
        .top = 10 * log10 (.max)
        .nAct = 0
        for .k to a_nf
            .q = 10 * log10 (a_tot# [.k] + .max * 1e-5) - .top
            a_lev# [.k] = .q
            if .q > -40
                a_act# [.k] = 1
                .nAct += 1
                a_cen# [.k] = .num# [.k] / a_tot# [.k]
            else
                a_cen# [.k] = undefined
            endif
        endfor
        a_nAct = .nAct
        # cepstrum of every frame; same definition as Praat's MFCC
        a_c## = mul## (dct##, a_l##)

        # ---- 1 timbre: mean spectral envelope of the active frames
        .m# = mul# (a_c##, a_act#) / .nAct
        for .k to 12
            a_f# [iTim + .k] = .m# [.k]
        endfor
        a_ok# [1] = 1
        .w = 0
        .s = 0
        for .k to a_nf
            if a_act# [.k]
                .w += a_tot# [.k]
                .s += a_tot# [.k] * a_cen# [.k]
            endif
        endfor
        a_centroid = .s / .w

        # ---- 4 dynamics: level contour without the absolute level, and range
        @bins: a_lev#, nK, 0
        .b# = bins.b#
        a_levBins# = .b#
        .b# = .b# - mean (.b#)
        for .k to nK
            a_f# [iDyn + .k] = .b# [.k]
        endfor
        .s# = sort# (a_lev#)
        a_range = .s# [max (1, ceiling (0.95 * a_nf))] - .s# [max (1, ceiling (0.1 * a_nf))]
        a_f# [iDyn + nK + 1] = a_range
        a_ok# [4] = 1

        # ---- centroid trajectory (in semitones of the spectral centre)
        @bins: a_cen#, nK, 1
        a_cenOk = bins.ok
        a_cenBins# = bins.b#
        for .k to nK
            a_f# [iMorC + .k] = 12 * log2 (melToHertz (max (50, bins.b# [.k])))
        endfor

        # ---- 6 temporal structure
        a_sil = 1 - .nAct / a_nf
        if want# [6]
            @tic: 14
            @onsets
            for .k to nOn
                a_f# [iTem + .k] = onsets.prof# [.k]
            endfor
            a_f# [iTem + nOn + 1] = log2 (max (1, a_nOn))
            a_f# [iTem + nOn + 2] = a_sil
            a_ok# [6] = 1
            @toc
        endif

        # ---- 7 space
        if want# [7]
            @tic: 15
            @space: .snd, .c
            a_ok# [7] = space.ok
            @toc
        endif

        # ---- 8 relations between 12 regions
        if want# [8]
            @tic: 16
            @relations
            a_ok# [8] = relations.ok
            @toc
        endif

        a_harm = 0
        if .harm or .pitch
            @slowPart: .snd, .c, .harm, .pitch
        endif
        if sum (a_f#) = undefined
            a_valid = 0
        endif
    endif
    if not a_valid
        a_ok# = zero# (nGroup)
    endif
    @toc
endproc

# Harmonicity and pitch cost more than everything else together, so they can be
# added later, for the candidates that need them
procedure slowPart: .snd, .c, .harm, .pitch
    @tic: if .harm then 12 else 13 fi
    if .harm or .pitch
        @lowCopy: .snd, .c
    endif
    if .harm
        harmAnalyses += 1
        @periodicity: lowCopy.id
        a_harm = 1
        a_f# [iHar + 1] = periodicity.mean
        a_f# [iHar + 2] = periodicity.share
        a_perBins# = periodicity.b#
        for .k to nK
            a_f# [iMorP + .k] = periodicity.b# [.k]
        endfor
        a_ok# [2] = 1
    endif
    if .pitch
        pitchAnalyses += 1
        @tic: 13
        @pitchOf: lowCopy.id
        @toc
        a_ok# [3] = pitchOf.ok
        a_f# [iPit + 1] = pitchOf.median
        a_f# [iPit + 2] = pitchOf.range
    endif
    if .harm or .pitch
        removeObject: lowCopy.id
    endif
    if .harm
        a_ok# [5] = 1
    endif
    @toc
endproc

# Means of .k equal parts of normalized time. .skip: leave undefined frames
# out and take the neighbouring part where a part has none.
procedure bins: .v#, .k, .skip
    .n = size (.v#)
    .b# = zero# (.k)
    .has# = zero# (.k)
    for .i to .n
        if .v# [.i] <> undefined
            # a frame may cover several parts of a very short sound
            .p = min (.k, floor ((.i - 0.5) / .n * .k) + 1)
            .b# [.p] = .b# [.p] + .v# [.i]
            .has# [.p] = .has# [.p] + 1
        endif
    endfor
    .ok = sum (.has#) > 0
    .last = undefined
    for .p to .k
        if .has# [.p] > 0
            .b# [.p] = .b# [.p] / .has# [.p]
            .last = .b# [.p]
        else
            .b# [.p] = .last
        endif
    endfor
    # parts before the first value
    .next = 0
    for .j to .k
        .p = .k + 1 - .j
        if .b# [.p] = undefined
            .b# [.p] = .next
        else
            .next = .b# [.p]
        endif
    endfor
endproc

# Onsets are rises of the spectrum over 30 ms, averaged over the filters (in
# dB); they are found in the sound itself and have nothing to do with grains.
procedure onsets
    .lag = max (1, round (0.03 / a_step))
    .o# = zero# (a_nf)
    for .i from .lag + 1 to a_nf
        .d# = col# (a_l##, .i) - col# (a_l##, .i - .lag)
        .o# [.i] = (sum (.d#) + sum (abs# (.d#))) / 2 / size (.d#)
    endfor
    # an attack at the very beginning
    if a_lev# [1] > -30
        .o# [1] = 12
    endif
    a_on# = .o#
    a_nOn = 0
    a_onT# = zero# (a_nf)
    .gap = max (1, round (0.06 / a_step))
    .prev = -1000
    .prof# = zero# (nOn)
    for .i to a_nf
        if .o# [.i] >= 4
            .ok = 1
            for .j from max (1, .i - .gap) to min (a_nf, .i + .gap)
                if .o# [.j] > .o# [.i] or (.o# [.j] = .o# [.i] and .j < .i)
                    .ok = 0
                endif
            endfor
            if .ok and .i - .prev >= .gap
                a_nOn += 1
                a_onT# [a_nOn] = max (0, a_t1 + (.i - 1) * a_step - if .i = 1 then a_t1 else 0.02 fi)
                .prev = .i
                # weight of the attack, spread over the neighbouring parts
                .x = (.i - 0.5) / a_nf * nOn + 0.5
                .w = min (.o# [.i], 15)
                for .p from max (1, floor (.x) - 1) to min (nOn, floor (.x) + 2)
                    .prof# [.p] = .prof# [.p] + .w * max (0, 1 - abs (.p - .x) / 1.5)
                endfor
            endif
        endif
    endfor
    if sum (.prof#) > 0
        .prof# = .prof# / sum (.prof#)
    endif
endproc

# Balance (dB) in 8 parts of normalized time, and correlation of the channels.
# A mono sound is by definition centred: balance 0, correlation 1.
procedure space: .snd, .c
    .ok = 1
    for .k to 8
        a_f# [iSpa + .k] = 0
    endfor
    a_f# [iSpa + 9] = 1
    a_corr = 1
    if .c = 2
        selectObject: .snd
        .l = Extract one channel: 1
        selectObject: .snd
        .r = Extract one channel: 2
        selectObject: .snd
        .s = Convert to mono
        .pl = 0
        .pr = 0
        .ps = 0
        for .k to 8
            .a = (.k - 1) * a_dur / 8
            .b = .k * a_dur / 8
            selectObject: .l
            .x = Get energy: .a, .b
            selectObject: .r
            .y = Get energy: .a, .b
            selectObject: .s
            .z = Get energy: .a, .b
            .pl += .x
            .pr += .y
            .ps += .z
            .e [.k] = .x + .y
            .bal [.k] = 10 * log10 ((.x + 1e-12) / (.y + 1e-12))
        endfor
        removeObject: .l, .r, .s
        .tot = .pl + .pr
        for .k to 8
            if .e [.k] > .tot * 1e-5
                a_f# [iSpa + .k] = max (-20, min (20, .bal [.k]))
            endif
        endfor
        # mono mix = (L + R) / 2, so 4 * its energy = L + R + 2 * product
        a_corr = if .pl > 0 and .pr > 0 then (4 * .ps - .pl - .pr) / 2 / sqrt (.pl * .pr) else 0 fi
        a_corr = max (-1, min (1, a_corr))
        a_f# [iSpa + 9] = a_corr
    elsif .c > 2
        .ok = 0
    endif
endproc

# Distances (dB) between the mean spectra of 12 regions of normalized time
procedure relations
    # which frame belongs to which region: made once per number of frames
    if a_nf <> regFrames
        regFrames = a_nf
        regOf## = zero## (a_nf, nReg)
        regN# = zero# (nReg)
        for .i to a_nf
            .p = min (nReg, floor ((.i - 0.5) / a_nf * nReg) + 1)
            regN# [.p] = regN# [.p] + 1
            regOf## [.i, .p] = 1
        endfor
    endif
    .n# = regN#
    # one row per region: 12 cepstral sums and the sum of the level
    .c## = transpose## (mul## (a_c##, regOf##))
    .l# = mul# (a_lev#, regOf##)
    .q## = zero## (nReg, nCep + 1)
    for .p to nReg
        for .k to nCep
            .q## [.p, .k] = .c## [.p, .k]
        endfor
        .q## [.p, nCep + 1] = .l# [.p]
    endfor
    .ok = min (.n#) > 0
    a_ssm## = zero## (nReg, nReg)
    if .ok
        .scale = sqrt (2) / nMel
        for .p to nReg
            for .k to nCep
                .q## [.p, .k] = .q## [.p, .k] / .n# [.p] * .scale
            endfor
            .q## [.p, nCep + 1] = .q## [.p, nCep + 1] / .n# [.p]
        endfor
        .j = 0
        .d# = zero# (nPair)
        for .a to nReg - 1
            .ra# = row# (.q##, .a)
            for .b from .a + 1 to nReg
                .j += 1
                .d# [.j] = norm (.ra# - row# (.q##, .b))
                a_ssm## [.a, .b] = .d# [.j]
                a_ssm## [.b, .a] = .d# [.j]
                a_f# [iRel + .j] = .d# [.j]
            endfor
        endfor
        # a constant sound has no internal relations that could be preserved
        .ok = stdev (.d#) > 0.5
    endif
endproc

# One channel at 11 kHz for harmonicity and pitch
procedure lowCopy: .snd, .c
    selectObject: .snd
    if .c = 1
        .x = Copy: "x"
    elsif analysisChannel > 0 or (.c = 2 and a_corr < -0.9)
        # a mix would cancel
        .x = Extract one channel: max (1, min (.c, analysisChannel))
    else
        .x = Convert to mono
    endif
    if a_dur < 0.12
        .y = Create Sound from formula: "pad", 1, 0, 0.16, fs, "0"
        Formula: "object [" + string$ (.x) + ", 1, col - " + string$ (round (0.02 * fs)) + "]"
        removeObject: .x
        .x = .y
    endif
    if fs > 11025
        selectObject: .x
        .id = Resample: 11025, 10
        removeObject: .x
    else
        .id = .x
    endif
endproc

# Periodicity 0-1 per frame, r = 1 / (1 + 10 ^ (-HNR / 10)); 0 = no period
procedure periodicity: .snd
    selectObject: .snd
    .h = noprogress To Harmonicity (cc): max (0.01, a_dur / 1200), 75, 0.1, 1.0
    .m = To Matrix
    .v# = Get all values in row: 1
    removeObject: .h, .m
    .n = size (.v#)
    .mean = 0
    .share = 0
    .cnt = 0
    .hnr = 0
    .hn = 0
    for .i to .n
        .r = if .v# [.i] < -100 or .v# [.i] = undefined then 0 else 1 / (1 + 10 ^ (-.v# [.i] / 10)) fi
        # only frames with sound count
        .f = max (1, min (a_nf, round ((.i - 0.5) / .n * a_nf + 0.5)))
        if a_act# [.f]
            .cnt += 1
            .mean += .r
            .share += .r > 0.7
            if .v# [.i] > -100
                .hnr += .v# [.i]
                .hn += 1
            endif
        endif
        .v# [.i] = .r
    endfor
    .mean = .mean / max (1, .cnt)
    .share = .share / max (1, .cnt)
    a_hnr = if .hn > 0 then .hnr / .hn else undefined fi
    @bins: .v#, nK, 0
    .b# = bins.b#
endproc

# Median and range of F0; valid only if at least 15% of the active time and 5
# frames are voiced. No value is ever invented.
procedure pitchOf: .snd
    selectObject: .snd
    .p = noprogress To Pitch: 0.01, 75, 600
    .f# = List values in all frames: "Hertz"
    removeObject: .p
    .n = 0
    .v# = zero# (size (.f#))
    for .i to size (.f#)
        if .f# [.i] <> undefined
            .n += 1
            .v# [.n] = 12 * log2 (.f# [.i] / 100)
        endif
    endfor
    .ok = .n >= 5 and .n >= 0.15 * a_nAct * a_step / 0.01
    .median = 0
    .range = 0
    a_f0 = undefined
    if .ok
        .s# = zero# (.n)
        for .i to .n
            .s# [.i] = .v# [.i]
        endfor
        .s# = sort# (.s#)
        .median = .s# [ceiling (.n / 2)]
        .range = .s# [max (1, ceiling (0.9 * .n))] - .s# [max (1, ceiling (0.1 * .n))]
        a_f0 = 100 * 2 ^ (.median / 12)
    endif
endproc

###############################################################################
# DISTANCES
# Every group has its own raw distance in its own unit. After the calibration
# it is divided by unit# [group], and only these numbers are compared.
###############################################################################

# Correlation of two contours. A constant contour has no shape: .ok = 0 if the
# first one (the reference) is constant, and .r = 0 if only the second one is.
procedure likeness: .a#, .b#, .least
    .a# = .a# - mean (.a#)
    .b# = .b# - mean (.b#)
    .na = norm (.a#)
    .nb = norm (.b#)
    .n = size (.a#)
    .ok = .na / sqrt (.n) >= .least
    .r = 0
    if .ok and .nb / sqrt (.n) >= .least / 4
        .r = inner (.a#, .b#) / .na / .nb
    endif
endproc

# Raw distance of group .g between two feature rows (.a# is the reference)
procedure rawDistance: .g, .a#, .b#
    .d = undefined
    .ok = 1
    if .g = 1
        # RMS difference of the two smoothed spectra in dB
        .x = 0
        for .k to nCep
            .x += (.a# [iTim + .k] - .b# [iTim + .k]) ^ 2
        endfor
        .d = sqrt (2 * .x) / nMel
    elsif .g = 2
        .d = sqrt (((.a# [iHar + 1] - .b# [iHar + 1]) ^ 2 + (.a# [iHar + 2] - .b# [iHar + 2]) ^ 2) / 2)
    elsif .g = 3
        .d = sqrt (((.a# [iPit + 1] - .b# [iPit + 1]) ^ 2 + (.a# [iPit + 2] - .b# [iPit + 2]) ^ 2) / 2) / 12
    elsif .g = 4
        .x = 0
        for .k to nK
            .x += (.a# [iDyn + .k] - .b# [iDyn + .k]) ^ 2
        endfor
        .d = sqrt (0.75 * .x / nK + 0.25 * (.a# [iDyn + nK + 1] - .b# [iDyn + nK + 1]) ^ 2)
    elsif .g = 5
        # shapes only: level, spectral centre, periodicity; only those that
        # move in the source take part
        .d = 0
        .w = 0
        @likeness: part# (.a#, iDyn + 1, iDyn + nK), part# (.b#, iDyn + 1, iDyn + nK), 1
        if likeness.ok
            .d += 1 - likeness.r
            .w += 1
        endif
        @likeness: part# (.a#, iMorC + 1, iMorC + nK), part# (.b#, iMorC + 1, iMorC + nK), 0.5
        if likeness.ok
            .d += 1 - likeness.r
            .w += 1
        endif
        @likeness: part# (.a#, iMorP + 1, iMorP + nK), part# (.b#, iMorP + 1, iMorP + nK), 0.05
        if likeness.ok
            .d += 1 - likeness.r
            .w += 1
        endif
        .ok = .w > 0
        .d = .d / max (1, .w)
    elsif .g = 6
        .x = 0
        for .k to nOn
            .x += abs (.a# [iTem + .k] - .b# [iTem + .k])
        endfor
        .q = 0
        .w = 1
        # places and number of the onsets only where the reference has events
        if .a# [iTem + nOn + 1] >= 1
            .q = (.x / 2) ^ 2 + (0.5 * (.a# [iTem + nOn + 1] - .b# [iTem + nOn + 1])) ^ 2
            .w = 3
        endif
        .q += (2 * (.a# [iTem + nOn + 2] - .b# [iTem + nOn + 2])) ^ 2
        .d = sqrt (.q / .w)
    elsif .g = 7
        .x = 0
        for .k to 8
            .x += (.a# [iSpa + .k] - .b# [iSpa + .k]) ^ 2
        endfor
        .d = sqrt ((.x / 8 / 36 + (.a# [iSpa + 9] - .b# [iSpa + 9]) ^ 2) / 2)
    else
        @likeness: part# (.a#, iRel + 1, iRel + nPair), part# (.b#, iRel + 1, iRel + nPair), 0.5
        .ok = likeness.ok
        .d = 1 - likeness.r
    endif
endproc

# Calibrated distances of the sound analysed last from the source: dNow#.
# A group that was not measured or is not valid stays undefined; it is never 0.
procedure distancesNow
    dNow# = zero# (nGroup) + undefined
    if a_valid
        for .g to nGroup
            if a_ok# [.g] and srcOk# [.g]
                @rawDistance: .g, srcF#, a_f#
                if rawDistance.ok
                    # rounding errors of the correlation are not a distance
                    dNow# [.g] = if rawDistance.d < 1e-6 then 0 else rawDistance.d / unit# [.g] fi
                endif
            endif
        endfor
    endif
endproc

###############################################################################
###############################################################################
# TRANSFORMATION ENGINES
#
# 1 displacement  2 varispeed  3 granular  4 spectral  5 noise
# 6 pitch         7 contrast   8 envelope  9 space
#
# A candidate is nine intensities x# (0-1) and nine random states s#. Every
# engine starts from its own state, so one engine can change without touching
# the decisions of the others. Intensity 0 leaves the engine out completely.
# The order of the chain is the order above. Results are kept by the exact
# list of everything that made them.
###############################################################################
###############################################################################

procedure setUpEngines
    nEng = 9
    engName$# = { "Displacement", "Varispeed", "Granular", "Spectral", "Noise", "Pitch", "Contrast", "Envelope", "Space" }
    nCache = 0
    cacheHits = 0
    engineRuns = 0
    # Finished sounds of the chain: up to 12 million samples (96 MB) or 40
    # objects, but always enough for one chain with all nine engines.
    cacheMax = max (10, min (40, floor (1.2e7 / (srcN * outCh))))
    # Parts that several candidates share (see auxFind): up to 50 MB
    nAux = 0
    auxTotal = 0
    auxMax = 6e6
    auxAsk# = zero# (4)
    auxHit# = zero# (4)
    memPeak = 0
    sameHits = 0
endproc

# Second memory, for deterministic parts of an engine: 1 resampled varispeed
# segments, 2 spectra, 3 noise, dither and LPC-filtered noise, 4 pulses and
# pitch. The key holds everything the part depends on: the complete history of
# the sound it was made from, the settings of the calibration or of the preset,
# and the random state. The oldest go first, and only between two candidates.
procedure auxFind: .kind, .key$
    .id = 0
    .id2 = 0
    .num = 0
    .i = nAux
    auxAsk# [.kind] = auxAsk# [.kind] + 1
    while .i >= 1 and .id = 0
        if auxKey$ [.i] = .key$
            .id = auxId [.i]
            .num = auxNum [.i]
            .id2 = auxId2 [.i]
            .size = auxSize [.i]
            for .j from .i to nAux - 1
                auxKey$ [.j] = auxKey$ [.j + 1]
                auxId [.j] = auxId [.j + 1]
                auxNum [.j] = auxNum [.j + 1]
                auxId2 [.j] = auxId2 [.j + 1]
                auxSize [.j] = auxSize [.j + 1]
            endfor
            auxKey$ [nAux] = .key$
            auxId [nAux] = .id
            auxNum [nAux] = .num
            auxId2 [nAux] = .id2
            auxSize [nAux] = .size
            auxHit# [.kind] = auxHit# [.kind] + 1
        endif
        .i -= 1
    endwhile
endproc

# .id2 = a second object that lives and goes with the first one, or 0
procedure auxPut: .key$, .id, .id2, .num, .size
    nAux += 1
    auxKey$ [nAux] = .key$
    auxId [nAux] = .id
    auxNum [nAux] = .num
    auxId2 [nAux] = .id2
    auxSize [nAux] = .size
    auxTotal += .size
    memPeak = max (memPeak, auxTotal + nCache * srcN * outCh)
endproc

procedure auxTrim: .most
    .n = 0
    .t = auxTotal
    while .t > .most and .n < nAux
        .n += 1
        .t -= auxSize [.n]
        nocheck removeObject: auxId [.n]
        if auxId2 [.n] > 0
            nocheck removeObject: auxId2 [.n]
        endif
    endwhile
    if .n > 0
        for .j to nAux - .n
            auxKey$ [.j] = auxKey$ [.j + .n]
            auxId [.j] = auxId [.j + .n]
            auxNum [.j] = auxNum [.j + .n]
            auxId2 [.j] = auxId2 [.j + .n]
            auxSize [.j] = auxSize [.j + .n]
        endfor
        nAux -= .n
        auxTotal = .t
    endif
endproc

procedure findCache: .key$
    .id = 0
    .i = nCache
    while .i >= 1 and .id = 0
        if cacheKey$ [.i] = .key$
            .id = cacheId [.i]
            # most recently used goes to the end
            for .j from .i to nCache - 1
                cacheKey$ [.j] = cacheKey$ [.j + 1]
                cacheId [.j] = cacheId [.j + 1]
            endfor
            cacheKey$ [nCache] = .key$
            cacheId [nCache] = .id
        endif
        .i -= 1
    endwhile
    cacheHits += .id > 0
endproc

procedure toCache: .key$, .id
    if nCache >= cacheMax
        removeObject: cacheId [1]
        for .j to nCache - 1
            cacheKey$ [.j] = cacheKey$ [.j + 1]
            cacheId [.j] = cacheId [.j + 1]
        endfor
        nCache -= 1
    endif
    nCache += 1
    cacheKey$ [nCache] = .key$
    cacheId [nCache] = .id
    engineRuns += 1
endproc

procedure emptyCache
    for .i to nCache
        nocheck removeObject: cacheId [.i]
    endfor
    nCache = 0
    if nAux > 0
        @auxTrim: -1
    endif
endproc

# Make the candidate x#, s#. rendered = a sound that belongs to the cache.
procedure build: .x#, .s#
    @auxTrim: auxMax
    .key$ = "source" + rate$
    # the common shift (st) that made the duration fit
    buildShift = 0
    .snd = base_id
    .exact = 1
    # 1 + 2: one arrangement of the source's events
    .needTime = durPolicy = 3 and enabled# [2]
    if .x# [1] > 0 or .x# [2] > 0 or .needTime
        # A draft of the search resamples with precision 10 instead of 50. What
        # is delivered was always made with 50.
        .exact = resPrec = 50 or not enabled# [2] or (.x# [2] = 0 and not .needTime)
        if not .exact
            .key$ = .key$ + "|draft"
        endif
        .key$ = .key$ + "|A " + string$ (.x# [1]) + " " + string$ (.s# [1]) + " " + string$ (.x# [2]) + " " + string$ (.s# [2])
        @findCache: .key$
        if findCache.id = 0
            @tic: 2
            @arrange: .snd, .x# [1], .s# [1], .x# [2], .s# [2]
            @toc
            shiftOf [.key$] = arrangeShift
            if arrange.id <> .snd
                @toCache: .key$, arrange.id
            endif
            .snd = arrange.id
        else
            .snd = findCache.id
        endif
        buildShift = shiftOf [.key$]
    endif
    for .k from 3 to 9
        if .x# [.k] > 0 or (.k = 9 and outCh > chN)
            # what this engine receives; the envelope has no random state
            upKey$ = .key$
            .key$ = .key$ + "|" + string$ (.k) + " " + string$ (.x# [.k]) + if .k = 8 then "" else " " + string$ (.s# [.k]) fi
            @findCache: .key$
            if findCache.id > 0
                .snd = findCache.id
            else
                .new = .snd
                @tic: .k + 1
                if .k = 3
                    @granulate: .snd, .x# [3], .s# [3]
                    .new = granulate.id
                elsif .k = 4
                    @spectral: .snd, .x# [4], .s# [4]
                    .new = spectral.id
                elsif .k = 5
                    @noise: .snd, .x# [5], .s# [5]
                    .new = noise.id
                elsif .k = 6
                    @pitchMove: .snd, .x# [6], .s# [6]
                    .new = pitchMove.id
                elsif .k = 7
                    @contrast: .snd, .x# [7], .s# [7]
                    .new = contrast.id
                elsif .k = 8
                    @envelope: .snd, .x# [8]
                    .new = envelope.id
                else
                    @spread: .snd, .x# [9], .s# [9]
                    .new = spread.id
                endif
                @toc
                if .new <> .snd
                    @toCache: .key$, .new
                endif
                .snd = .new
            endif
        endif
    endfor
    rendered = .snd
    buildKey$ = .key$
    buildExact = .exact and rate$ = ""
endproc

procedure seed: .s
    random_initializeWithSeedUnsafelyButPredictably (.s)
endproc

# Add samples .from ... .from + .n - 1 of sound .src to .canvas at sample .at,
# with raised-cosine ends of .fa and .fb samples (0 = none), backwards if .rev.
# At a join the falling and the rising end add up to 1.
procedure piece: .src, .canvas, .from, .n, .at, .fa, .fb, .rev
    if .n >= 1
        .fa = min (.fa, floor (.n / 2))
        .fb = min (.fb, floor (.n / 2))
        if .rev
            .c$ = string$ (.at + .from + .n - 1) + " - col"
        elsif .from >= .at
            .c$ = "col + " + string$ (.from - .at)
        else
            .c$ = "col - " + string$ (.at - .from)
        endif
        .r$ = if chN = 1 then "1" else "row" fi
        .o$ = "self + object [" + string$ (.src) + ", " + .r$ + ", " + .c$ + "]"
        selectObject: .canvas
        if .fa > 0
            Formula (part): (.at - 0.9) / fs, (.at + .fa - 1.1) / fs, 1, chN, .o$ + " * (0.5 - 0.5 * cos (pi * (col - " + string$ (.at) + " + 0.5) / " + string$ (.fa) + "))"
        endif
        if .n - .fa - .fb > 0
            Formula (part): (.at + .fa - 0.9) / fs, (.at + .n - .fb - 1.1) / fs, 1, chN, .o$
        endif
        if .fb > 0
            Formula (part): (.at + .n - .fb - 0.9) / fs, (.at + .n - 1.1) / fs, 1, chN, .o$ + " * (0.5 + 0.5 * cos (pi * (col - " + string$ (.at + .n - .fb) + " + 0.5) / " + string$ (.fb) + "))"
        endif
    endif
endproc

# Add the first .n samples of the mono sound .src to channel .c of .canvas after
# sample .at, with the same raised-cosine ends as in piece
procedure layChannel: .src, .canvas, .c, .n, .at, .fa, .fb
    .o$ = "self + object [" + string$ (.src) + ", 1, col - " + string$ (.at) + "]"
    selectObject: .canvas
    if .fa > 0
        Formula (part): (.at + 0.1) / fs, (.at + .fa - 0.1) / fs, .c, .c, .o$ + " * (0.5 - 0.5 * cos (pi * (col - " + string$ (.at) + " - 0.5) / " + string$ (.fa) + "))"
    endif
    if .n - .fa - .fb > 0
        Formula (part): (.at + .fa + 0.1) / fs, (.at + .n - .fb - 0.1) / fs, .c, .c, .o$
    endif
    if .fb > 0
        Formula (part): (.at + .n - .fb + 0.1) / fs, (.at + .n - 0.1) / fs, .c, .c, .o$ + " * (0.5 + 0.5 * cos (pi * (col - " + string$ (.at + .n - .fb) + " - 0.5) / " + string$ (.fb) + "))"
    endif
endproc

# ------------------------------------------------------------------------------
# 1 displacement and 2 varispeed: the events of the source in another order and
# at other speeds
# ------------------------------------------------------------------------------

procedure arrange: .src, .xd, .sd, .xv, .sv
    .id = .src
    .order# = zero# (evN)
    for .i to evN
        .order# [.i] = .i
    endfor
    if .xd > 0 and evN > 1
        @seed: .sd
        # groups of 1 to dispGroup neighbours change their place until the
        # requested share of the events has moved
        .goal = max (1, round (.xd * evN))
        .moved = 0
        .try = 0
        while .moved < .goal and .try < 200
            .try += 1
            .g = min (evN - 1, randomInteger (1, dispGroup))
            .a = randomInteger (1, evN - .g + 1)
            .t = randomInteger (1, evN - .g + 1)
            if .t <> .a
                .new# = zero# (evN)
                .rest# = zero# (evN)
                .m = 0
                for .i to evN
                    if .i < .a or .i >= .a + .g
                        .m += 1
                        .rest# [.m] = .order# [.i]
                    endif
                endfor
                .m = 0
                for .i to evN
                    if .i >= .t and .i < .t + .g
                        .new# [.i] = .order# [.a + .i - .t]
                    else
                        .m += 1
                        .new# [.i] = .rest# [.m]
                    endif
                endfor
                .order# = .new#
                .moved = 0
                for .i to evN
                    # an event has moved if it follows another neighbour
                    .q = if .i = 1 then 0 else .order# [.i - 1] fi
                    .moved += .order# [.i] <> .q + 1
                endfor
            endif
        endwhile
    endif
    # speeds in semitones
    .st# = zero# (evN)
    if enabled# [2]
        @seed: .sv
        .sign = if randomUniform (0, 1) < 0.5 then -1 else 1 fi
        if speedSign <> 0
            .sign = speedSign
        endif
        if speedScope = 1
            .st# = .st# + .xv * speedRange * .sign
        else
            for .i to evN
                .st# [.i] = .xv * speedRange * randomUniform (-1, 1)
            endfor
        endif
    endif
    # one common shift makes the total fit: nothing is resynthesized
    .goalN = 0
    if durPolicy = 1
        .goalN = srcN
    elsif durPolicy = 3
        .goalN = round (target_duration_s * fs)
    endif
    .fit = 0
    if .goalN > 0 and enabled# [2] and (.xv > 0 or .goalN <> srcN)
        # length at these speeds is sum (length * 2 ^ (-st / 12)), and a common
        # shift divides all of it by 2 ^ (shift / 12). Every event is rounded
        # to whole samples below, and the total is checked there.
        .fit = 12 * log2 (sum (evLen# * exp# (.st# * (-ln (2) / 12))) / .goalN)
        .fit = max (-36, min (36, .fit))
        .st# = .st# + .fit
    endif
    arrangeShift = .fit
    .len# = zero# (evN)
    .total = 0
    for .i to evN
        .j = .order# [.i]
        if abs (.st# [.j]) < 0.005
            .st# [.j] = 0
        endif
        .len# [.i] = if .st# [.j] = 0 then evLen# [.j] else round (evLen# [.j] / 2 ^ (.st# [.j] / 12)) fi
        .total += .len# [.i]
    endfor
    if durPolicy = 4
        # Local Varispeed: every place in time keeps its start; an event that
        # became shorter leaves a gap, a longer one sounds into the next
        .t = 0
        .total = srcN
        .start# = zero# (evN)
        for .i to evN
            .start# [.i] = .t
            .t += evLen# [.order# [.i]]
            .total = max (.total, .start# [.i] + .len# [.i])
        endfor
    else
        .start# = zero# (evN)
        .t = 0
        for .i to evN
            .start# [.i] = .t
            .t += .len# [.i]
        endfor
        if .goalN > 0 and enabled# [2] and abs (.total - .goalN) <= evN + 1
            .total = .goalN
        endif
    endif
    .same = 1
    for .i to evN
        if .order# [.i] <> .i or .st# [.order# [.i]] <> 0
            .same = 0
        endif
    endfor
    if not .same
        .id = Create Sound from formula: "arranged", chN, 0, .total / fs, fs, "0"
        .f = max (2, 2 * round (0.004 * fs))
        .i = 1
        while .i <= evN
            .j = .order# [.i]
            .s = .st# [.j]
            # neighbours that stay neighbours at the same speed are one piece
            .k = .i
            .n = .len# [.i]
            .raw = evLen# [.j]
            .go = durPolicy <> 4
            while .go and .k < evN
                .go = 0
                if .order# [.k + 1] = .order# [.k] + 1 and .st# [.order# [.k + 1]] = .s
                    .k += 1
                    .n += .len# [.k]
                    .raw += evLen# [.order# [.k]]
                    .go = 1
                endif
            endwhile
            # half a fade outside each boundary, where the source has it
            .sp = 2 ^ (.s / 12)
            .ext = ceiling (.f / 2 * .sp)
            .xa = min (.ext, evA# [.j] - 1)
            .xb = min (.ext, srcN - (evA# [.j] + .raw - 1))
            if .s = 0
                .q = .src
                .from = evA# [.j] - .xa
                .m = .raw + .xa + .xb
                .xl = .xa
                .xr = .xb
            else
                .c$ = "speed" + rate$ + string$ (resPrec) + " " + string$ (evA# [.j] - .xa) + " " + string$ (.raw + .xa + .xb) + " " + string$ (.s)
                @auxFind: 1, .c$
                .q = auxFind.id
                if .q = 0
                    @tic: 3
                    selectObject: .src
                    .p = Extract part: (evA# [.j] - 1 - .xa) / fs, (evA# [.j] - 1 + .raw + .xb) / fs, "rectangular", 1, "no"
                    Override sampling frequency: fs * .sp
                    .q = Resample: fs, resPrec
                    .m = Get number of samples
                    removeObject: .p
                    @auxPut: .c$, .q, 0, 0, .m * chN
                    @toc
                endif
                selectObject: .q
                .m = Get number of samples
                .from = 1
                .xl = round (.xa / .sp)
                .xr = max (0, .m - .n - .xl)
            endif
            .at = .start# [.i] + 1 - .xl
            .fa = if .xl > 0 then 2 * .xl else min (.f, 0.002 * fs) fi
            .fb = if .xr > 0 then 2 * .xr else min (.f, 0.002 * fs) fi
            # the very first and last sample of the source need no fade
            if evA# [.j] - .xa = 1 and .at = 1 and .xl = 0
                .fa = 0
            endif
            if .at < 1
                .from += 1 - .at
                .m -= 1 - .at
                .fa = min (.fa, round (0.002 * fs))
                .at = 1
            endif
            if .at + .m - 1 > .total
                .m = .total - .at + 1
                .fb = min (.fb, round (0.002 * fs))
            endif
            @piece: .q, .id, .from, .m, .at, round (.fa), round (.fb), 0
            .i = .k + 1
        endwhile
    endif
endproc

# ------------------------------------------------------------------------------
# 3 granular: equal grains with overlapping windows. Untouched grains add up to
# the input exactly; only the chosen ones move, turn round or are left out.
# ------------------------------------------------------------------------------

procedure granulate: .src, .x, .s
    @seed: .s
    selectObject: .src
    .total = Get number of samples
    .g = max (round (0.01 * fs), round (grainMs / 1000 * fs))
    .m = max (1, round (.total / .g))
    .g = .total / .m
    .f = 2 * max (1, round (min (0.25 * .g, 0.01 * fs) / 2))
    .o# = zero# (.m)
    .rev# = zero# (.m)
    .out# = zero# (.m)
    for .i to .m
        .o# [.i] = .i
    endfor
    if .m > 1
        # swaps within the scatter range
        .r = max (1, round (grainScatter / 1000 * fs / .g))
        for .j to round (.x * .m / 2)
            .a = randomInteger (1, .m)
            .b = max (1, min (.m, .a + randomInteger (-.r, .r)))
            .t = .o# [.a]
            .o# [.a] = .o# [.b]
            .o# [.b] = .t
        endfor
    endif
    for .i to .m
        .u = randomUniform (0, 1)
        .w = randomUniform (0, 1)
        .rev# [.i] = .u < .x * grainReverse
        .out# [.i] = .w < .x * grainOmit
    endfor
    .id = Create Sound from formula: "granular", chN, 0, .total / fs, fs, "0"
    .i = 1
    while .i <= .m
        .k = .i
        .go = not .rev# [.i]
        while .go and .k < .m
            .go = .o# [.k + 1] = .o# [.k] + 1 and not .rev# [.k + 1] and .out# [.k + 1] = .out# [.i]
            .k += .go
        endwhile
        if not .out# [.i]
            .a = round ((.o# [.i] - 1) * .g)
            .n = round (.o# [.k] * .g) - .a
            .at = round ((.i - 1) * .g)
            .xa = min (.f / 2, min (.a, .at))
            .xb = min (.f / 2, min (.total - .a - .n, .total - .at - .n))
            .xb = max (0, .xb)
            @piece: .src, .id, .a + 1 - .xa, .n + .xa + .xb, .at + 1 - .xa, 2 * .xa, 2 * .xb, .rev# [.i]
        endif
        .i = .k + 1
    endwhile
endproc

# ------------------------------------------------------------------------------
# 4 spectral: a smooth positive gain curve over the frequency (tilt and
# ripples), and an optional shift of the whole spectrum in Hz. Only real gains
# are used, so the result stays real and in phase. With several segments the
# curve changes over time.
# ------------------------------------------------------------------------------

procedure spectral: .src, .x, .s
    @seed: .s
    selectObject: .src
    .total = Get number of samples
    .rms = Get root-mean-square: 0, 0
    .m = max (1, min (specSegments, floor (.total / fs / 0.12)))
    .f = 2 * round (0.015 * fs)
    .id = Create Sound from formula: "spectral", chN, 0, .total / fs, fs, "0"
    .sign = if randomUniform (0, 1) < 0.5 then -1 else 1 fi
    .hz = .x * specShift * .sign
    for .i to .m
        .tilt = randomUniform (-1, 1)
        # not weaker than a third, so that the intensity means something
        .tilt = if .tilt < 0 then -1 else 1 fi * (0.35 + 0.65 * abs (.tilt))
        .q = randomUniform (1.5, 5)
        .ph = randomUniform (0, 2 * pi)
        .a = round ((.i - 1) * .total / .m)
        .n = round (.i * .total / .m) - .a
        .xa = min (.f / 2, .a)
        .xb = min (.f / 2, .total - .a - .n)
        .gain = 0
        for .c to chN
            # the spectrum of this stretch depends only on the incoming sound
            .c$ = upKey$ + "|spectrum " + string$ (.i) + "/" + string$ (.m) + " " + string$ (.c)
            @auxFind: 2, .c$
            .sp = auxFind.id
            if .sp = 0
                selectObject: .src
                if chN > 1
                    .one = Extract one channel: .c
                else
                    .one = .src
                endif
                selectObject: .one
                .seg = Extract part: (.a - .xa) / fs, (.a + .n + .xb) / fs, "rectangular", 1, "no"
                .sp = noprogress To Spectrum: "yes"
                removeObject: .seg
                if chN > 1
                    removeObject: .one
                endif
                selectObject: .sp
                .nb = Get number of bins
                @auxPut: .c$, .sp, 0, 0, 2 * .nb
            endif
            if .gain = 0
                # one gain per bin, calculated for all bins at once; u = 0 to 1
                # on the mel scale from 0 Hz to Nyquist
                selectObject: .sp
                .nb = Get number of bins
                .df = Get bin width
                .u# = ln# (1 + (to# (.nb) - 1) * (.df / 550)) * (1 / ln (1 + fs / 2 / 550))
                .db# = (.x * specRange) * (.tilt * (.u# - 0.5) + 0.5 * sin# ((2 * pi * .q) * .u# + .ph))
                .gain = Create simple Matrix from values: "gain", outer## ({ 1 }, exp# (.db# * (ln (10) / 20)))
            endif
            selectObject: .sp
            .new = Copy: "changed"
            if abs (.hz) >= 1
                Formula: "object [" + string$ (.sp) + ", row, col - (" + string$ (round (.hz / .df)) + ")] * object [" + string$ (.gain) + ", 1, col]"
                # a real sound has no imaginary part at 0 Hz and at Nyquist.
                # Without this Praat takes the spectrum for one of an odd
                # number of samples: wrong length, and a hundred times slower.
                Set imaginary value in bin: 1, 0
                Set imaginary value in bin: .nb, 0
            else
                Formula: "self * object [" + string$ (.gain) + ", 1, col]"
            endif
            .snd = To Sound
            removeObject: .new
            @layChannel: .snd, .id, .c, .n + .xa + .xb, .a - .xa, 2 * .xa, 2 * .xb
            removeObject: .snd
        endfor
        removeObject: .gain
    endfor
    # the overall level is not what this engine is for
    @matchLevel: .id, .rms
endproc

procedure matchLevel: .snd, .rms
    selectObject: .snd
    .r = Get root-mean-square: 0, 0
    if .r > 0 and .r <> undefined
        Multiply: min (30, .rms / .r)
    endif
endproc

# ------------------------------------------------------------------------------
# 5 noise: short band-limited bursts, or replacement of the excitation: white
# noise through the LPC filter of the sound keeps its spectral envelope and its
# level contour, and loses its periods.
# ------------------------------------------------------------------------------

procedure noise: .src, .x, .s
    @seed: .s
    selectObject: .src
    .total = Get number of samples
    .rms = Get root-mean-square: 0, 0
    .id = Copy: "noise"
    if noiseKind = 1
        .n = round (.x * noiseDensity * .total / fs) + 1
        for .i to .n
            .d = min (.total, round (randomUniform (0.02, 0.08) * fs))
            .at = randomInteger (0, .total - .d)
            .fm = 200 * 2 ^ randomUniform (0, log2 (min (8000, 0.4 * fs) / 200))
            .b = Create Sound from formula: "burst", 1, 0, .d / fs, fs, "randomGauss (0, 1)"
            .bf = Filter (pass Hann band): .fm * 0.7, .fm * 1.4, .fm * 0.2
            .r = Get root-mean-square: 0, 0
            Formula: "self * " + string$ (.x * .rms * 1.5 / max (.r, 1e-9)) + " * (0.5 - 0.5 * cos (2 * pi * (col - 0.5) / " + string$ (.d) + "))"
            selectObject: .id
            Formula (part): (.at + 0.1) / fs, (.at + .d - 0.1) / fs, 1, chN, "self + object [" + string$ (.bf) + ", 1, col - " + string$ (.at) + "]"
            removeObject: .b, .bf
        endfor
    else
        # The filtered noise depends on the incoming sound and on the random
        # state, not on the intensity: another intensity is only another mix.
        .c$ = upKey$ + "|lpc " + string$ (.s) + " "
        @auxFind: 3, .c$ + "1"
        if auxFind.id = 0
            # white noise and dither depend on the random state and the length
            .w$ = "white" + rate$ + " " + string$ (.s) + " " + string$ (.total)
            @auxFind: 3, .w$
            .w = auxFind.id
            if .w = 0
                .w = Create Sound from formula: "white", 1, 0, .total / fs, fs, "randomGauss (0, 1)"
                .dith = Create Sound from formula: "dither", chN, 0, .total / fs, fs, "randomGauss (0, 1)"
                @auxPut: .w$, .w, .dith, 0, .total * (chN + 1)
            else
                .dith = auxFind.id2
            endif
            for .c to chN
                selectObject: .src
                if chN > 1
                    .one = Extract one channel: .c
                else
                    .one = Copy: "one"
                endif
                # the pole filter needs some signal in silent places
                Formula: "self + " + string$ (.rms * 1e-4) + " * object [" + string$ (.dith) + ", " + string$ (.c) + ", col]"
                .r1 = Get root-mean-square: 0, 0
                .lpc = noprogress To LPC (autocorrelation): min (50, 2 * round (fs / 2000) + 4), 0.025, 0.005, fs
                plusObject: .w
                .f = Filter: "yes"
                .r2 = Get root-mean-square: 0, 0
                @auxPut: .c$ + string$ (.c), .f, 0, if .r2 > 0 then .r1 / .r2 else 0 fi, .total
                removeObject: .one, .lpc
            endfor
        endif
        for .c to chN
            @auxFind: 3, .c$ + string$ (.c)
            .f$ = "object [" + string$ (auxFind.id) + ", 1, col]"
            selectObject: .id
            if noiseRamp
                .m$ = "(pi / 2 * " + string$ (.x) + " * (col - 1) / (ncol - 1))"
                Formula (part): 0, 0, .c, .c, "self * cos " + .m$ + " + " + string$ (auxFind.num) + " * " + .f$ + " * sin " + .m$
            else
                Formula (part): 0, 0, .c, .c, "self * " + string$ (cos (pi / 2 * .x)) + " + " + string$ (auxFind.num * sin (pi / 2 * .x)) + " * " + .f$
            endif
        endfor
    endif
endproc

# ------------------------------------------------------------------------------
# 6 pitch: the F0 contour moves along a slow random curve (overlap-add). All
# channels share one set of pulses. Without voiced frames nothing is done.
# ------------------------------------------------------------------------------

procedure pitchMove: .src, .x, .s
    .id = .src
    @seed: .s
    .u# = zero# (9)
    for .i to 9
        .u# [.i] = randomUniform (-1, 1)
    endfor
    selectObject: .src
    .dur = Get total duration
    if .dur >= 0.1
        # pulses and pitch depend only on the incoming sound
        .c$ = upKey$ + "|pulses"
        @auxFind: 4, .c$
        .man = auxFind.id
        if .man = 0
            selectObject: .src
            if chN = 1
                .mono = Copy: "mono"
            elsif analysisChannel > 0
                .mono = Extract one channel: min (chN, analysisChannel)
            else
                .mono = Convert to mono
            endif
            .man = noprogress To Manipulation: 0.01, 75, 600
            .tier = Extract pitch tier
            removeObject: .mono
            .n = round (.dur * fs)
            @auxPut: .c$, .man, .tier, 0, .n
        else
            .tier = auxFind.id2
        endif
        selectObject: .tier
        .n = Get number of points
        if .n >= 5
            .tm# = zero# (.n)
            .hz# = zero# (.n)
            for .i to .n
                .tm# [.i] = Get time from index: .i
                .hz# [.i] = Get value at index: .i
            endfor
            .new = Create PitchTier: "new", 0, .dur
            for .i to .n
                .p = .tm# [.i] / .dur * 8 + 1
                .a = min (8, floor (.p))
                .w = 0.5 - 0.5 * cos (pi * (.p - .a))
                .v = (1 - .w) * .u# [.a] + .w * .u# [.a + 1]
                Add point: .tm# [.i], max (40, min (1200, .hz# [.i] * 2 ^ (.x * pitchRange * .v / 12)))
            endfor
            .id = Create Sound from formula: "pitch", chN, 0, .dur, fs, "0"
            selectObject: .man, .new
            Replace pitch tier
            # the pulses are the same for all channels; only the sound under
            # them is exchanged, without analysing every channel again
            for .c to chN
                if chN > 1
                    selectObject: .src
                    .one = Extract one channel: .c
                    plusObject: .man
                    Replace original sound
                    removeObject: .one
                endif
                selectObject: .man
                .r = Get resynthesis (overlap-add)
                selectObject: .id
                Formula (part): 0, 0, .c, .c, "object [" + string$ (.r) + ", 1, col]"
                removeObject: .r
            endfor
            removeObject: .new
        endif
    endif
endproc

# ------------------------------------------------------------------------------
# 7 contrast and 8 envelope: slow gain curves, made from the level contour
# ------------------------------------------------------------------------------

# Level every 10 ms over 64 ms windows, dB; energies of the channels are added
procedure levelOf: .snd
    selectObject: .snd
    .dur = Get total duration
    if .dur >= 0.07
        .i = noprogress To Intensity: 100, 0.01, "yes"
        .n = Get number of frames
        .t1 = Get time from frame number: 1
        .m = Down to Matrix
        .v# = Get all values in row: 1
        removeObject: .i, .m
    else
        .n = 1
        .t1 = .dur / 2
        .l = Get intensity (dB)
        .v# = { .l }
    endif
    for .k to .n
        if .v# [.k] = undefined
            .v# [.k] = -300
        endif
    endfor
    .max = max (.v#)
endproc

procedure applyGain: .snd, .g#, .t1
    selectObject: .snd
    .d = Get total duration
    .tier = Create IntensityTier: "gain", 0, .d
    for .i to size (.g#)
        Add point: .t1 + (.i - 1) * 0.01, .g# [.i]
    endfor
    plusObject: .snd
    .id = Multiply: "no"
    removeObject: .tier
endproc

procedure contrast: .src, .x, .s
    @seed: .s
    .sign = contrastSign
    if .sign = 0
        .sign = if randomUniform (0, 1) < 0.5 then -1 else 1 fi
    endif
    @levelOf: .src
    .v# = levelOf.v#
    .n = levelOf.n
    # around the mean level of the frames within 40 dB of the maximum
    .ref = 0
    .k = 0
    for .i to .n
        if .v# [.i] > levelOf.max - 40
            .ref += .v# [.i]
            .k += 1
        endif
    endfor
    .ref = .ref / .k
    .g# = zero# (.n)
    for .i to .n
        # expansion up to 1 : 2, compression down to 1 : 0.2; what is more
        # than 40 dB below the maximum is not lifted further
        .l = max (.v# [.i], levelOf.max - 40)
        .g# [.i] = max (-30, min (15, .x * if .sign > 0 then 1 else -0.8 fi * (.l - .ref)))
    endfor
    @applyGain: .src, .g#, levelOf.t1
    .id = applyGain.id
endproc

# The level contour of the source, in normalized time, is laid over the sound.
# This is an approximation of a contour (64 ms windows, gains of -24 to +15 dB,
# nothing lifted out of silence), not an exact copy of an envelope.
procedure envelope: .src, .x
    @levelOf: .src
    .v# = levelOf.v#
    .n = levelOf.n
    .m = size (srcLev#)
    .g# = zero# (.n)
    .diff# = zero# (.n)
    for .i to .n
        .p = max (1, min (.m, round ((.i - 0.5) / .n * .m + 0.5)))
        .a = max (srcLev# [.p], srcLevMax - 50) - srcLevMax
        .b = max (.v# [.i], levelOf.max - 50) - levelOf.max
        .g# [.i] = if .v# [.i] < levelOf.max - 45 then min (0, .a - .b) else .a - .b fi
        .g# [.i] = .x * max (-24, min (15, .g# [.i]))
    endfor
    @applyGain: .src, .g#, levelOf.t1
    .id = applyGain.id
endproc

# ------------------------------------------------------------------------------
# 9 space: a slow movement between left and right. Mono: panning with equal
# power. Stereo: balance with equal power, at most 12 dB between the channels.
# ------------------------------------------------------------------------------

procedure spread: .src, .x, .s
    @seed: .s
    .f1 = randomUniform (0.5, 1.5)
    .f2 = randomUniform (1.5, 4)
    .p1 = randomUniform (0, 2 * pi)
    .p2 = randomUniform (0, 2 * pi)
    selectObject: .src
    .n = Get number of samples
    if .x > 0
        # the movement, for all samples at once
        .u# = (to# (.n) - 1) * (1 / .n)
        .p# = (.x * spatialSpread) * (0.7 * sin# ((2 * pi * .f1) * .u# + .p1) + 0.3 * sin# ((2 * pi * .f2) * .u# + .p2))
    endif
    if chN = 1
        if .x = 0
            .id = Create Sound from formula: "space", 2, 0, .n / fs, fs, "object [" + string$ (.src) + ", 1, col]"
        else
            .p# = (1 + .p#) * (pi / 4)
            .g = Create simple Matrix from values: "gain", sqrt (2) * (outer## ({ 1, 0 }, cos# (.p#)) + outer## ({ 0, 1 }, sin# (.p#)))
            .id = Create Sound from formula: "space", 2, 0, .n / fs, fs, "object [" + string$ (.src) + ", 1, col] * object [" + string$ (.g) + ", row, col]"
            removeObject: .g
        endif
    else
        .id = Copy: "space"
        if .x > 0
            # .p# > 0 = to the right: the left channel gets weaker, by at most
            # 12 dB; the sum of the two powers stays
            .a# = abs# (.p#)
            .left# = exp# ((-0.3 * ln (10)) * (.p# + .a#))
            .right# = exp# ((0.3 * ln (10)) * (.p# - .a#))
            .both# = exp# (-0.5 * ln# ((1 + exp# ((-1.2 * ln (10)) * .a#)) * 0.5))
            .g = Create simple Matrix from values: "gain", outer## ({ 1, 0 }, .left# * .both#) + outer## ({ 0, 1 }, .right# * .both#)
            selectObject: .id
            Formula: "self * object [" + string$ (.g) + ", row, col]"
            removeObject: .g
        endif
    endif
endproc

###############################################################################
###############################################################################
# SELECTIVE CONSTRAINTS
#
# Every feature group is preserved (distance at most its tolerance), transformed
# (distance inside aim +/- tolerance) or free. Distances are calibrated: 1 is a
# typical change of this group, for this source, under medium transformation.
#     preserve violation  = max (0, distance - tolerance)
#     transform violation = distance to the interval aim +/- tolerance
#     error = sqrt (sum of priority * violation ^ 2), preserve counting double
# A candidate is feasible only if every single violation is 0.
###############################################################################
###############################################################################

procedure constraintSearch
    @clock: 3
    @calibrate
    @clock: 4
    @prepareSearch
    @wantSearch
    if strategy = 4
        # Transformation Spectrum: the same request at several degrees
        .full# = aim#
        for .k to nWant
            .q = if nWant = 1 then 1 else 0.4 + (.k - 1) * 1.2 / (nWant - 1) fi
            aim# = .full# * .q
            .first = nEval + 1
            nArch = 0
            bestSeen = 1e9
            lastGain = nExplored
            runsAtGain = nRun
            @searchRun: ceiling (budget * .k / nWant), 1
            @bestOf: .first, nEval
            pick# [.k] = bestOf.ev
            pickAim# [.k] = .q
            nPick = .k
        endfor
        aim# = .full#
    else
        .want = if strategy = 1 then 1 else if strategy = 2 then nWant else 3 * nWant fi fi
        @searchRun: budget, .want
        .open = nLow + nDraft > 0 and (strategy = 6 or nArch = 0)
        if .open
            @checkPool
            if nExplored < budget and ((nArch < nWant and stopWhy$ = "") or (strategy = 6 and (nArch < nWant or nChecksOk < nChecks / 2)))
                # not enough of the promising ones survived: go on at full rate
                stopWhy$ = ""
                lastGain = nExplored
                bestSeen = 1e9
                lowState = -1
                @searchRun: budget, .want
            endif
        endif
        if rate$ <> ""
            @fullRate
            lowNow = 0
        endif
        resPrec = 50
        @tic: 17
        @choose
        @toc
    endif
    exhausted = nExplored >= budget
endproc

procedure limit: .v, .lo, .hi, .name$
    if .v < .lo or .v > .hi
        appendInfoLine: "NOTE: ", .name$, " = ", .v, " was limited to the range ", .lo, " to ", .hi, "."
        .v = max (.lo, min (.hi, .v))
    endif
endproc

# ------------------------------------------------------------------------------
# Calibration: a small fixed family of transformations of this source, always
# with the same engine settings and random states, whatever the preset. unit# of
# a group is the mean of the two largest changes in the family (what the engines
# that really reach this group do at medium intensity; the largest alone, if the
# second is less than half of it), but not less than a
# fixed physical size. It does not depend on any variance of the source, and
# it stays the same for the whole run.
# ------------------------------------------------------------------------------

procedure calibrate
    .least# = { 1, 0.05, 0.08, 1.5, 0.3, 0.15, 0.15, 0.3 }
    unit# = zero# (nGroup) + 1
    unitFloor# = zero# (nGroup)
    resp## = zero## (nEng, nGroup)
    .keepOn# = enabled#
    @standardEngines
    enabled# = zero# (nEng) + 1
    canUse# = zero# (nEng) + 1
    canUse# [1] = evN > 1
    canUse# [2] = speedScope = 2 and evN > 1 or durPolicy >= 2
    canUse# [6] = srcVoiced
    canUse# [8] = 0
    canUse# [9] = outCh = 2
    .x## = zero## (16, nEng)
    .m = 0
    for .k to nEng
        if canUse# [.k]
            .m += 1
            .x## [.m, .k] = 0.5
        endif
    endfor
    .single = .m
    # The same three combinations at every quality level: the unit of a
    # distance must not depend on how many candidates are tried afterwards.
    .pairs## = { { 3, 4 }, { 1, 5 }, { 4, 7 } }
    for .j to 3
        if canUse# [.pairs## [.j, 1]] and canUse# [.pairs## [.j, 2]]
            .m += 1
            .x## [.m, .pairs## [.j, 1]] = 0.6
            .x## [.m, .pairs## [.j, 2]] = 0.6
        endif
    endfor
    famN = .m
    @findCalibration
    if calibrationFound
        .m = 0
    endif
    .d## = zero## (max (1, .m), nGroup) + undefined
    for .j to .m
        .s# = zero# (nEng)
        for .k to nEng
            .s# [.k] = 1000 + 17 * .j + .k
        endfor
        @build: row# (.x##, .j), .s#
        @analyse: rendered, needHarm, needPitch
        if a_valid
            for .g to nGroup
                if a_ok# [.g] and srcOk# [.g]
                    @rawDistance: .g, srcF#, a_f#
                    if rawDistance.ok
                        .d## [.j, .g] = rawDistance.d
                    endif
                endif
            endfor
        endif
    endfor
    for .g to if calibrationFound then 0 else nGroup fi
        .v# = zero# (.m)
        .n = 0
        for .j to .m
            if .d## [.j, .g] <> undefined
                .n += 1
                .v# [.n] = .d## [.j, .g]
            endif
        endfor
        if .n > 0
            .v# = sort# (part# (.v#, 1, .n))
            .u = .v# [.n]
            if .n > 1
                # one member alone counts if nothing else reaches this group
                if .v# [.n - 1] >= .u / 2
                    .u = (.u + .v# [.n - 1]) / 2
                endif
            endif
            unit# [.g] = max (.least# [.g], .u)
            unitFloor# [.g] = .u < .least# [.g]
        else
            unit# [.g] = .least# [.g]
            unitFloor# [.g] = 1
        endif
    endfor
    # what one engine alone does, per unit of intensity: the first guess for
    # the search, corrected later by what really happens
    .j = 0
    for .k to if calibrationFound then 0 else nEng fi
        if canUse# [.k]
            .j += 1
            for .g to nGroup
                if .d## [.j, .g] <> undefined
                    resp## [.k, .g] = .d## [.j, .g] / unit# [.g] / 0.5
                endif
            endfor
        endif
    endfor
    enabled# = .keepOn#
    @presetEngines
    @emptyCache
    if not calibrationFound
        @storeCalibration
    endif
endproc

# The calibration is the same for every preset with the same source, duration
# policy and measured groups. If the Objects window has a Table called
# "FCV_calibration", results are looked up and added there. The key holds the
# content of the sound (level and all source features with full precision), its
# format, and everything else the calibration depends on; all numbers are kept
# with full precision, so a looked-up calibration equals a new one exactly.
procedure findCalibration
    calibrationFound = 0
    calTable = 0
    .sum = 0
    for .j to nFeat
        .sum += srcF# [.j] * (1 + .j / 7)
    endfor
    calKey$ = "2.1 " + string$ (fs) + " " + string$ (srcN) + " " + string$ (chN) + " " + string$ (outCh) + " " + string$ (srcLevel) + " " + string$ (.sum) + " " + string$ (sum (srcLev#)) + " p" + string$ (durPolicy) + " " + (if durPolicy = 3 then string$ (target_duration_s) else "-" fi) + " s" + string$ (speedScope) + " e" + string$ (eventMax) + " h" + string$ (needHarm) + string$ (needPitch)
    nocheck selectObject: "Table FCV_calibration"
    if numberOfSelected ("Table") = 1
        if selected$ ("Table") = "FCV_calibration"
            .t = selected ("Table")
            .c = Get number of columns
            .k = Get column index: "values"
            if .c = 2 and .k = 2
                calTable = .t
                .r = Search column: "key", calKey$
                if .r > 0
                    .v$ = Get value: .r, "values"
                    .v$# = splitByWhitespace$# (.v$)
                    .v# = zero# (size (.v$#))
                    for .j to size (.v$#)
                        .v# [.j] = number (.v$# [.j])
                    endfor
                endif
            endif
        endif
    endif
    if calTable > 0
        if .r > 0
            calibrationFound = 1
            for .g to nGroup
                unit# [.g] = .v# [.g]
                unitFloor# [.g] = .v# [nGroup + .g]
                for .j to nEng
                    resp## [.j, .g] = .v# [(1 + .j) * nGroup + .g]
                endfor
            endfor
        endif
    elsif keepCalibration
        calTable = Create Table with column names: "FCV_calibration", 0, { "key", "values" }
    endif
endproc

procedure storeCalibration
    if calTable > 0
        .v$ = ""
        for .g to nGroup
            .v$ = .v$ + string$ (unit# [.g]) + " "
        endfor
        for .g to nGroup
            .v$ = .v$ + string$ (unitFloor# [.g]) + " "
        endfor
        for .j to nEng
            for .g to nGroup
                .v$ = .v$ + string$ (resp## [.j, .g]) + " "
            endfor
        endfor
        selectObject: calTable
        Append row
        .r = Get number of rows
        Set string value: .r, "key", calKey$
        Set string value: .r, "values", .v$
    endif
endproc

procedure prepareSearch
    maxEval = 2 * budget + 20
    # evLow#: 1 = measured at half the sample rate, only a prediction
    evLow# = zero# (maxEval)
    nExplored = 0
    nLow = 0
    nDraft = 0
    dupes = 0
    allowLow = 0
    lowChecks = 0
    lowChecksOk = 0
    nChecks = 0
    nChecksOk = 0
    lowNow = 0
    lowState = 0
    lowWhy$ = ""
    stopWhy$ = ""
    bestSeen = 1e9
    lastGain = 0
    runsAtGain = 0
    reach# = zero# (nGroup)
    evX## = zero## (maxEval, nEng)
    evS## = zero## (maxEval, nEng)
    evD## = zero## (maxEval, nGroup)
    evF## = zero## (maxEval, nFeat)
    evErr# = zero# (maxEval)
    evFeas# = zero# (maxEval)
    evOk# = zero# (maxEval)
    evFull# = zero# (maxEval)
    evMerit# = zero# (maxEval)
    evRun# = zero# (maxEval)
    evDur# = zero# (maxEval)
    nEval = 0
    nRun = 0
    nFeas = 0
    nArch = 0
    arch# = zero# (maxEval)
    pick# = zero# (max (nWant, 1) + 2)
    pickAim# = zero# (max (nWant, 1) + 2) + 1
    nPick = 0
    curErr = 1e9
    curMerit = 1e9
    nUse = 0
    for .k to nEng
        # an engine that cannot work here is switched off, and that is said
        if enabled# [.k] and .k <> 8 and not canUse# [.k]
            enabled# [.k] = 0
            engineOff$ = engineOff$ + " " + engName$# [.k] + ";"
        endif
        if .k <> 8
            nUse += enabled# [.k]
        endif
    endfor
    if engineOff$ <> ""
        appendInfoLine: "NOTE: switched off, because nothing here can be changed by them:", engineOff$
    endif
endproc

procedure freshSeed
    .s = randomInteger (1, 1000000)
endproc

# The decisions of the search have their own random stream; every engine
# reseeds the generator, so the stream is set again before each decision.
procedure searchStream
    random_initializeWithSeedUnsafelyButPredictably (seedBase + 7919 * (nExplored + 1))
endproc

# ------------------------------------------------------------------------------
# One evaluation
# ------------------------------------------------------------------------------

procedure evaluate: .x#, .s#, .best
    @build: .x#, .s#
    nEval += 1
    evKey$ [nEval] = buildKey$
    evLow# [nEval] = not buildExact
    nDraft += evLow# [nEval] and not lowNow
    .same = 0
    for .i to nEval - 1
        if evKey$ [.i] = buildKey$
            if evFull# [.i]
                .same = .i
            endif
        endif
    endfor
    if .same > 0
        sameHits += 1
        a_valid = evOk# [.same]
        a_dur = evDur# [.same]
        a_f# = row# (evF##, .same)
        dNow# = row# (evD##, .same)
        .full = 1
    else
        @measureCandidate: .best
        .full = measureCandidate.full
    endif
    @violations: not .full
    evOk# [nEval] = a_valid
    evFull# [nEval] = .full
    evErr# [nEval] = violations.err
    evFeas# [nEval] = violations.err = 0 and .full and a_valid
    evMerit# [nEval] = violations.merit
    evRun# [nEval] = nRun
    evDur# [nEval] = a_dur
    if not evLow# [nEval]
        nFeas += evFeas# [nEval]
    endif
    for .k to nEng
        evX## [nEval, .k] = .x# [.k]
        evS## [nEval, .k] = .s# [.k]
    endfor
    for .g to nGroup
        evD## [nEval, .g] = dNow# [.g]
        if dNow# [.g] <> undefined
            reach# [.g] = max (reach# [.g], dNow# [.g])
        endif
    endfor
    for .j to nFeat
        evF## [nEval, .j] = a_f# [.j]
    endfor
endproc

procedure measureCandidate: .best
    # the fast measurements first; if they alone are already worse than what
    # has been reached, harmonicity and pitch are not calculated
    @analyse: rendered, 0, 0
    @distancesNow
    @violations: 1
    .full = 1
    if a_valid and (needHarm or needPitch)
        if violations.err < .best
            selectObject: rendered
            .c = Get number of channels
            @slowPart: rendered, .c, needHarm, needPitch
            if sum (a_f#) = undefined
                a_valid = 0
            endif
            @distancesNow
        else
            .full = 0
            nRejected += 1
        endif
    endif
endproc

# From dNow#: violation of every group, the error, and .merit (how well the
# requests are met inside their limits; it only orders feasible candidates)
procedure violations: .partial
    viol# = zero# (nGroup)
    # a measurement at half the rate has to keep a little more distance from
    # the limits, because it is only a prediction
    .guard = if lowNow then 0.05 else 0 fi
    .sum = 0
    .merit = 0
    for .g to nGroup
        if state# [.g] <= 2
            .d = dNow# [.g]
            if .d = undefined
                # not measured yet, or lost in the candidate: the second is a
                # failure, never a similarity of 0
                .v = if .partial then 0 else 2 fi
            elsif state# [.g] = 1
                .v = max (0, .d - max (tol# [.g] / 2, tol# [.g] - .guard))
                .merit += 0.5 * .d / max (0.05, tol# [.g]) * prio# [.g]
            else
                .v = max (0, abs (.d - aim# [.g]) - max (tol# [.g] / 2, tol# [.g] - .guard))
                .merit += abs (.d - aim# [.g]) / max (0.05, tol# [.g]) * prio# [.g]
            endif
            viol# [.g] = .v
            .sum += prio# [.g] * if state# [.g] = 1 then 2 else 1 fi * .v ^ 2
        endif
    endfor
    .err = sqrt (.sum)
    if not a_valid
        .err = 1000
    endif
    if strategy = 6
        # Maximum Novelty: among feasible candidates, more change is better
        .n = 0
        for .g to nGroup
            if state# [.g] <> 1 and dNow# [.g] <> undefined
                .n += min (dNow# [.g], 3)
            endif
        endfor
        .merit = -.n
    endif
endproc

# ------------------------------------------------------------------------------
# The search: from a start with one to three engines, one coordinate at a time.
# Which engine moves, and in which direction, follows from the violated group
# and from what the engines have done to that group so far.
# ------------------------------------------------------------------------------

procedure searchRun: .limit, .want
    .limit = min (.limit, budget)
    wantNow = .want
    .calm = 0
    .go = nUse > 0
    if not .go
        # nothing may change: the source itself is the only candidate
        nExplored += 1
        @evaluate: zero# (nEng), zero# (nEng) + 1, 1e9
    endif
    @start
    while .go
        if nExplored >= .limit
            .go = 0
        elsif nArch >= .want and strategy <> 6
            .go = 0
        elsif lowNow and nExplored >= budget - max (6, round (budget / 6))
            # the rest is kept for the full rate
            .go = 0
        elsif searchMode <> 2
            @enough: .limit
            .go = not enough.yes
        endif
        if .go
            if lowState = 0
                @considerLow
            endif
            @tic: 17
            @searchStream
            if newStart
                .x# = start.x#
                .s# = start.s#
                .k = 0
            else
                @propose
                .x# = propose.x#
                .s# = propose.s#
                .k = propose.k
            endif
            @toc
            .most = if newStart then 1e9 else curErr + 1e-9 fi
            nExplored += 1
            nLow += lowNow
            # drafts pay only in a search that is not over after a few steps
            if searchMode <> 2 and strategy <> 4 and strategy <> 5
                resPrec = if nExplored > (if strategy = 6 then 1 else 4 fi) then 10 else 50 fi
            endif
            @evaluate: .x#, .s#, .most
            .ev = nEval
            if evLow# [.ev] and evFeas# [.ev] and strategy <> 6
                # a prediction: only the complete candidate can confirm it. One
                # that resembles a solution we have is not worth it.
                .new = 1
                if not lowNow and nArch > 0
                    @nearest: .ev
                    .new = nearest.d >= apart
                endif
                if .new
                    @checkFull: .ev
                    .ev = nEval
                endif
            endif
            @tic: 17
            if .k > 0 and evFull# [.ev]
                @learn: .k, propose.dx
            endif
            .better = newStart or evErr# [.ev] < curErr - 1e-9
            if not .better and evErr# [.ev] <= curErr and evFull# [.ev]
                .better = evMerit# [.ev] < curMerit
            endif
            if .k > 0
                step# [.k] = max (0.04, min (0.5, step# [.k] * if .better then 1.3 else 0.65 fi))
            endif
            if .better
                curX# = .x#
                curS# = .s#
                curErr = evErr# [.ev]
                curMerit = evMerit# [.ev]
                curD# = row# (evD##, .ev)
                .calm = 0
            else
                .calm += 1
            endif
            newStart = 0
            # progress of the whole search, for the decision to stop
            if evFull# [.ev]
                if strategy = 6 and evFeas# [.ev]
                    .now = evMerit# [.ev]
                    if bestSeen > 0 or .now < bestSeen * 1.03
                        bestSeen = .now
                        lastGain = nExplored
                        runsAtGain = nRun
                    endif
                elsif bestSeen > 0 and evErr# [.ev] < bestSeen * 0.97
                    bestSeen = max (evErr# [.ev], 1e-9)
                    lastGain = nExplored
                    runsAtGain = nRun
                endif
            endif
            if evFeas# [.ev]
                .was = nArch
                @archive: .ev
                if nArch > .was
                    lastGain = nExplored
                    runsAtGain = nRun
                    dupes = 0
                else
                    dupes += 1
                endif
                if strategy <> 6
                    # look for another solution elsewhere
                    @start
                    .calm = 0
                endif
            endif
            .stuck = 0
            if searchMode <> 2 and nRun < 6 and .calm > 1 and nExplored >= 6 and strategy <> 6
                # nothing at all happens in a group that is to change: go on with
                # other starts soon (the second uses all engines together)
                for .g to nGroup
                    if state# [.g] = 2 and reach# [.g] < 0.1 * (aim# [.g] - tol# [.g])
                        .stuck = 1
                    endif
                endfor
            endif
            if .calm >= patience or .stuck
                @start
                .calm = 0
            endif
            @toc
        endif
    endwhile
endproc

# Is it useful to go on? Only in the efficient search; the reference search
# always goes on to its budget.
procedure enough: .limit
    .yes = 0
    .calm = nExplored - lastGain
    if strategy = 6
        .yes = nFeas + nLow > 0 and .calm >= (if quality < 3 then 12 else 20 fi) and nRun >= (if quality < 3 then 2 else 3 fi) and nArch >= nWant
        if .yes
            stopWhy$ = "no larger change was found in the last " + string$ (.calm) + " candidates"
        endif
    elsif strategy <> 5 and nArch = 0
        # A requested change that no candidate comes near, although all engines
        # were tried alone and together, will not appear by trying longer
        if nExplored >= 16 and nRun >= 3
            for .g to nGroup
                .far = if .calm >= stallWait / 2 and nRun >= 4 then 0.4 else 0.1 fi
                if state# [.g] = 2 and reach# [.g] < .far * (aim# [.g] - tol# [.g])
                    .yes = 1
                    stopWhy$ = groupName$# [.g] + " never came near its aim: the largest distance of all candidates is " + fixed$ (reach# [.g], 2) + ", at least " + fixed$ (aim# [.g] - tol# [.g], 2) + " is asked for"
                endif
            endfor
        endif
        if not .yes and .calm >= stallWait and nRun >= stallRuns
            .yes = 1
            stopWhy$ = "no improvement in the last " + string$ (.calm) + " candidates and " + string$ (nRun) + " starts"
        endif
    elsif strategy = 2 or strategy = 3
        # some are found; no new one that differs enough for a long time
        if .calm >= 1.5 * stallWait and nRun - runsAtGain >= 3 and nArch >= nWant
            .yes = 1
            stopWhy$ = "no further distinct solution in the last " + string$ (.calm) + " candidates"
        elsif dupes >= max (stallWait, budget / 2)
            .yes = 1
            stopWhy$ = "the last " + string$ (dupes) + " solutions all resembled the " + string$ (nArch) + " that were found before"
        endif
    endif
endproc

# ------------------------------------------------------------------------------
# Two stages. A long search explores at half the sample rate and confirms at the
# full rate. The first candidates are always made at the full rate: an easy
# request is solved before the second system would pay. The half rate is used
# only if it measures the source, and one candidate made at both rates, nearly
# as the full rate does.
# ------------------------------------------------------------------------------

procedure considerLow
    # Measured on 9 sources: Best Match and the families end after 6 candidates
    # in the median and close to a tolerance, where a prediction is least
    # certain; there the half rate lost solutions and saved nothing. So it is
    # automatic only for Maximum Novelty.
    .first = if strategy = 6 then 4 else 8 fi
    if searchMode <> 3 or strategy = 4 or strategy = 5 or budget < .first + 12
        lowState = -1
    elsif fs < 44100
        lowState = -1
        lowWhy$ = "the sample rate is already low"
    elsif srcDur * chN < 2
        lowState = -1
        lowWhy$ = "the sound is short"
    elsif nExplored >= .first and not newStart
        lowState = -1
        if not lowReady
            @makeLowRate
        endif
        # the source itself: every group that is used, except timbre, whose
        # curve naturally ends earlier
        .worst = 0
        .name$ = ""
        for .g from 2 to nGroup
            if want# [.g] and (.g <> 2 or needHarm) and (.g <> 3 or needPitch) and (.g <> 5 or needHarm) and hiOk# [.g] and .g <> 5
                if not lowOk# [.g]
                    .worst = 9
                    .name$ = groupName$# [.g]
                else
                    @rawDistance: .g, hiF#, lowF#
                    if rawDistance.ok and rawDistance.d / unit# [.g] > .worst
                        .worst = rawDistance.d / unit# [.g]
                        .name$ = groupName$# [.g]
                    endif
                endif
            endif
        endfor
        selectObject: hiBase
        .a = Get energy: 0, 0
        selectObject: lowBase
        .b = Get energy: 0, 0
        if .b < 0.9 * .a
            lowWhy$ = "too much of the energy (" + fixed$ (100 * (1 - .b / .a), 0) + "%) lies above the half rate's limit"
        elsif .worst > 0.2
            lowWhy$ = "at half the rate " + .name$ + " of the source is measured differently (by " + fixed$ (.worst, 2) + ")"
        else
            # the current candidate at both rates
            .hi# = curD#
            @lowRate
            lowNow = 1
            @evaluate: curX#, curS#, 1e9
            .worst = 0
            for .g to nGroup
                if .hi# [.g] <> undefined and (state# [.g] <= 2 or strategy = 6)
                    if dNow# [.g] = undefined
                        .worst = 9
                    else
                        # a group that is only wanted to change may differ more
                        .worst = max (.worst, abs (dNow# [.g] - .hi# [.g]) * if state# [.g] <= 2 then 1 else 0.5 fi)
                    endif
                endif
            endfor
            if .worst > 0.25
                lowWhy$ = "a candidate made at both rates was measured too differently (" + fixed$ (.worst, 2) + ")"
                # this trial row is only a prediction and is never chosen
                @fullRate
                lowNow = 0
            else
                lowState = 1
                curErr = evErr# [nEval]
                curMerit = evMerit# [nEval]
                curD# = dNow#
                nLow = 1
            endif
        endif
    endif
endproc

# The same intensities and random states at the full rate; the search goes on
# at half the rate
procedure checkFull: .from
    @clock: 5
    .wasLow = lowNow
    .prec = resPrec
    if .wasLow
        @fullRate
        lowNow = 0
    endif
    resPrec = 50
    @evaluate: row# (evX##, .from), row# (evS##, .from), 1e9
    resPrec = .prec
    nChecks += 1
    nChecksOk += evFeas# [nEval]
    evRun# [nEval] = evRun# [.from]
    if .wasLow
        lowChecks += 1
        lowChecksOk += evFeas# [nEval]
        if lowChecks >= 3 and lowChecksOk < lowChecks / 2
            # the predictions do not hold for this request: back to full rate
            lowState = -1
            lowWhy$ = "only " + string$ (lowChecksOk) + " of " + string$ (lowChecks) + " predictions of the half rate were confirmed; the rest was searched at the full rate"
        else
            @lowRate
            lowNow = 1
        endif
    endif
    @clock: 4
endproc
# End of the exploration: the most promising candidates of the half rate are
# made and measured at the full rate, and only those can be chosen.
procedure checkPool
    .last = nEval
    .low# = evLow#
    .most = if strategy = 6 then nWant + 3 else 3 fi
    .n = 0
    .pool# = zero# (.most + nWant + 2)
    if strategy = 6 and nWant > 1
        # members of the archive far from each other
        allowLow = 1
        @choose
        allowLow = 0
        for .i to nPick
            if evLow# [pick# [.i]]
                .n += 1
                .pool# [.n] = pick# [.i]
            endif
        endfor
    endif
    # The best ones: largest change if feasible, else smallest error. A
    # prediction that promises less than what is already certain is left out.
    .sure = 0
    for .i to .last
        if evFeas# [.i] and not .low# [.i]
            if .sure = 0
                .sure = .i
            elsif evMerit# [.i] < evMerit# [.sure]
                .sure = .i
            endif
        endif
    endfor
    if strategy = 6 or nArch = 0
        .go = 1
        .k = 0
        while .go and .k < .most
            .b = 0
            for .i to .last
                .ok = .low# [.i] and evFull# [.i] and evOk# [.i]
                if .ok and .sure > 0
                    .ok = evFeas# [.i] and evMerit# [.i] < evMerit# [.sure]
                endif
                if .ok
                    .used = 0
                    for .j to .n
                        if .pool# [.j] = .i
                            .used = 1
                        endif
                    endfor
                    if not .used
                        if .b = 0
                            .b = .i
                        elsif evErr# [.i] < evErr# [.b] - 1e-9 or (abs (evErr# [.i] - evErr# [.b]) <= 1e-9 and evMerit# [.i] < evMerit# [.b])
                            .b = .i
                        endif
                    endif
                endif
            endfor
            .k += 1
            if .b = 0
                .go = 0
            else
                .n += 1
                .pool# [.n] = .b
            endif
        endwhile
    endif
    @clock: 5
    if rate$ <> ""
        @fullRate
        lowNow = 0
    endif
    resPrec = 50
    for .i to .n
        @evaluate: row# (evX##, .pool# [.i]), row# (evS##, .pool# [.i]), 1e9
        nChecks += 1
        nChecksOk += evFeas# [nEval]
        evRun# [nEval] = evRun# [.pool# [.i]]
    endfor
    if .n > 0 and nFeas = 0
        # All of them miss, usually by very little: the same transformations a
        # little weaker, before anything new is tried
        .b = 0
        for .i from .last + 1 to nEval
            if evFull# [.i] and evOk# [.i]
                if .b = 0
                    .b = .i
                elsif evErr# [.i] < evErr# [.b]
                    .b = .i
                endif
            endif
        endfor
        .f = 0.9
        while .b > 0 and nFeas = 0 and .f > 0.55 and nExplored < budget
            nExplored += 1
            .w# = row# (evX##, .b) * .f
            for .k to nEng
                .w# [.k] = round (1000 * .w# [.k]) / 1000
            endfor
            .w# [8] = evX## [.b, 8]
            @evaluate: .w#, row# (evS##, .b), 1e9
            evRun# [nEval] = evRun# [.b]
            .f -= 0.1
        endwhile
    endif
    if nChecksOk > 0 or strategy = 6
        # the archive again, from confirmed candidates only
        nArch = 0
        if strategy <> 6
            stopWhy$ = ""
        endif
        for .i to nEval
            if evFeas# [.i] and not evLow# [.i]
                @archive: .i
            endif
        endfor
    endif
    @clock: 4
endproc

# A new start: engines that serve the requested change and spare what is to be
# preserved, with the intensity that their known effect suggests
procedure start
    nRun += 1
    newStart = 1
    @searchStream
    step# = zero# (nEng) + 0.2
    .x# = zero# (nEng)
    .s# = zero# (nEng) + 1
    .u# = zero# (nEng)
    for .k to nEng
        @freshSeed
        .s# [.k] = freshSeed.s
        if enabled# [.k] and .k <> 8
            .gain = 0.05
            .harm = 0
            for .g to nGroup
                if state# [.g] = 2
                    .gain += min (1.5, resp## [.k, .g] / max (0.1, aim# [.g]))
                elsif state# [.g] = 1
                    .harm += resp## [.k, .g] / max (0.1, tol# [.g])
                elsif strategy >= 5
                    .gain += 0.3 * min (2, resp## [.k, .g])
                endif
            endfor
            .u# [.k] = .gain / (1 + .harm)
            if searchMode <> 2 and dupes > 0
                # the last solutions resembled those we have: prefer engines
                # that these do not use much
                .used = 0
                for .i to nArch
                    .used += evX## [arch# [.i], .k] / nArch
                endfor
                .u# [.k] = .u# [.k] / (1 + 4 * .used)
            endif
        endif
    endfor
    if nUse > 0 and nRun mod 4 = 2
        # every fourth start: all engines together at one moderate intensity
        .q = randomUniform (0.25, 0.45)
        for .k to nEng
            if enabled# [.k] and .k <> 8
                .x# [.k] = .q
            endif
        endfor
    elsif nUse > 0
        .n = min (nUse, if nRun = 1 then 2 else randomInteger (1, 3) fi)
        .w# = .u#
        for .i to .n
            if nRun = 1
                .k = imax (.w#)
            else
                @roulette: .w#
                .k = roulette.k
            endif
            .w# [.k] = 0
            .most = 0.3
            for .g to nGroup
                if state# [.g] = 2 and resp## [.k, .g] > 0.1
                    .most = max (.most, aim# [.g] / resp## [.k, .g] / .n)
                endif
            endfor
            if strategy = 6 and searchMode <> 2
                # as far as the measured responses say that the preserved
                # groups allow it, shared among the engines of this start
                .most = 0.8
                for .g to nGroup
                    if state# [.g] = 1 and resp## [.k, .g] > 0.05
                        .most = min (.most, tol# [.g] / resp## [.k, .g] / sqrt (.n))
                    endif
                endfor
                .most = max (0.15, .most)
            endif
            .x# [.k] = max (0.08, min (0.9, .most * randomUniform (0.7, 1.2)))
        endfor
    endif
    if enabled# [8] and state# [4] = 1
        .x# [8] = 0.7
    endif
endproc

procedure roulette: .w#
    .r = randomUniform (0, sum (.w#))
    .k = 1
    while .k < size (.w#) and .r > .w# [.k]
        .r -= .w# [.k]
        .k += 1
    endwhile
    if .w# [.k] = 0
        .k = imax (.w#)
    endif
endproc

procedure propose
    .x# = curX#
    .s# = curS#
    .k = 0
    .dx = 0
    # the worst group
    .worst = 0
    .gw = 0
    .dir = 1
    for .g to nGroup
        if state# [.g] <= 2
            .d = curD# [.g]
            if .d = undefined
                .v = 2
                .way = -1
            elsif state# [.g] = 1
                .v = 2 * max (0, .d - tol# [.g])
                .way = -1
            else
                .v = max (0, abs (.d - aim# [.g]) - tol# [.g])
                .way = if .d < aim# [.g] then 1 else -1 fi
            endif
            if .v * prio# [.g] > .worst
                .worst = .v * prio# [.g]
                .gw = .g
                .dir = .way
            endif
        endif
    endfor
    .r = randomUniform (0, 1)
    .w# = zero# (nEng)
    if .r < 0.15 or (.gw = 0 and .r < 0.4)
        # another realization of one engine that is at work
        for .j to nEng
            .w# [.j] = .x# [.j] > 0 and .j <> 8
        endfor
        if sum (.w#) > 0
            @roulette: .w#
            @freshSeed
            .s# [roulette.k] = freshSeed.s
        else
            .gw = 0
            .r = 0.2
        endif
    endif
    if .r >= 0.15 and not (.gw = 0 and .r < 0.4) or sum (.w#) = 0
        if .r < 0.3 or .gw = 0
            # any engine, either way
            .w# = enabled#
            if strategy = 6 and .gw = 0 and searchMode <> 2
                # Maximum Novelty: engines that change the free groups most, for
                # what they cost in the groups that are nearly used up
                for .j to nEng
                    .w# [.j] = 0
                    if enabled# [.j] and .j <> 8 and .x# [.j] < 1
                        .gain = 0
                        .harm = 0
                        for .g to nGroup
                            if state# [.g] = 1
                                if curD# [.g] <> undefined
                                    .harm += resp## [.j, .g] * max (0, curD# [.g] / max (0.05, tol# [.g]) - 0.4)
                                endif
                            elsif curD# [.g] <> undefined
                                .gain += resp## [.j, .g] * max (0, min (1, 3 - curD# [.g]))
                            endif
                        endfor
                        .w# [.j] = max (0.05, .gain) / (1 + .harm)
                    endif
                endfor
                if sum (.w#) = 0
                    .w# = enabled#
                endif
            endif
            @roulette: .w#
            .k = roulette.k
            .dir = if randomUniform (0, 1) < 0.5 then -1 else 1 fi
            if strategy = 6 and .gw = 0
                .dir = if randomUniform (0, 1) < 0.25 then -1 else 1 fi
            endif
            if .x# [.k] = 0
                .dir = 1
            endif
        elsif .dir = 1
            for .j to nEng
                if enabled# [.j] and .j <> 8 and .x# [.j] < 1
                    .harm = 0
                    for .g to nGroup
                        if state# [.g] = 1 and curD# [.g] <> undefined
                            .harm += resp## [.j, .g] * max (0, curD# [.g] / max (0.05, tol# [.g]) - 0.4)
                        endif
                    endfor
                    .w# [.j] = max (0.01, resp## [.j, .gw]) / (1 + .harm)
                endif
            endfor
            if sum (.w#) = 0
                .w# = enabled#
            endif
            @roulette: .w#
            .k = roulette.k
        else
            if enabled# [8] and .x# [8] < 1 and (.gw = 4 or .gw = 5) and randomUniform (0, 1) < 0.5
                .k = 8
                .dir = 1
            else
                for .j to nEng
                    if .j <> 8 and .x# [.j] > 0
                        .w# [.j] = .x# [.j] * max (0.02, resp## [.j, .gw])
                    endif
                endfor
                if sum (.w#) = 0
                    .w# = enabled#
                    .dir = 1
                endif
                @roulette: .w#
                .k = roulette.k
            endif
        endif
        .old = .x# [.k]
        .new = .old + .dir * step# [.k] * randomUniform (0.6, 1.4)
        .new = max (0, min (1, .new))
        if .new < 0.03
            .new = if .dir = 1 then 0.05 else 0 fi
        endif
        .new = round (1000 * .new) / 1000
        if .old = 0
            @freshSeed
            .s# [.k] = freshSeed.s
        endif
        .x# [.k] = .new
        .dx = .new - .old
        if abs (.dx) < 0.001
            @freshSeed
            .s# [.k] = freshSeed.s
            .dx = 0
        endif
    endif
endproc

# What one step of one engine really changed corrects the expectation
procedure learn: .k, .dx
    if abs (.dx) >= 0.02
        for .g to nGroup
            .a = curD# [.g]
            .b = evD## [nEval, .g]
            if .a <> undefined and .b <> undefined
                .q = max (0, min (8, (.b - .a) / .dx))
                resp## [.k, .g] = 0.65 * resp## [.k, .g] + 0.35 * .q
            endif
        endfor
    endif
endproc

# ------------------------------------------------------------------------------
# Several solutions
# ------------------------------------------------------------------------------

# How different two candidates are, in the groups that are not preserved and
# that were measured in both. Neither gain nor length is among them.
procedure between: .a, .b
    .sum = 0
    .n = 0
    if .a < 0
        # two final outputs, which were measured completely
        .ra# = row# (outF##, -.a)
        .rb# = row# (outF##, -.b)
    else
        .ra# = row# (evF##, .a)
        .rb# = row# (evF##, .b)
    endif
    for .g to nGroup
        if state# [.g] <> 1 and (.g = 1 or .g = 4 or .g = 6 or .g = 8 or (.g = 7 and outCh = 2))
            @rawDistance: .g, .ra#, .rb#
            if rawDistance.ok and srcOk# [.g]
                .sum += (rawDistance.d / unit# [.g]) ^ 2
                .n += 1
            endif
        endif
    endfor
    if .n = 0
        # everything that can be compared is preserved: use all of it
        for .g to nGroup
            if .g = 1 or .g = 4 or .g = 6
                @rawDistance: .g, .ra#, .rb#
                .sum += (rawDistance.d / unit# [.g]) ^ 2
                .n += 1
            endif
        endfor
    endif
    .d = sqrt (.sum / .n)
endproc

procedure nearest: .ev
    .d = 1e9
    for .i to nArch
        @between: .ev, arch# [.i]
        .d = min (.d, between.d)
    endfor
endproc

procedure archive: .ev
    @nearest: .ev
    # a draft can only be a member while Maximum Novelty explores
    if nearest.d >= apart and (not evLow# [.ev] or strategy = 6)
        nArch += 1
        arch# [nArch] = .ev
    endif
endproc
# Best evaluation of a range: feasible first, then the smallest error, then merit
procedure bestOf: .a, .b
    .ev = .a
    for .i from .a to .b
        if evFull# [.i] and evOk# [.i] and (allowLow or not evLow# [.i])
            .new = not (evFull# [.ev] and evOk# [.ev] and (allowLow or not evLow# [.ev]))
            if not .new
                .new = evErr# [.i] < evErr# [.ev] - 1e-9 or (abs (evErr# [.i] - evErr# [.ev]) <= 1e-9 and evMerit# [.i] < evMerit# [.ev])
            endif
            if .new
                .ev = .i
            endif
        endif
    endfor
endproc

procedure choose
    @bestOf: 1, nEval
    .best = bestOf.ev
    nPick = 1
    pick# [1] = .best
    if strategy = 5
        # Constraint Frontier: candidates that no other one beats in both
        # preservation and requested change
        .p# = zero# (nEval) + 1e9
        .t# = zero# (nEval) + 1e9
        for .i to nEval
            if evOk# [.i] and evFull# [.i]
                .p# [.i] = 0
                .t# [.i] = 0
                for .g to nGroup
                    .d = evD## [.i, .g]
                    if .d = undefined
                        .d = 5
                    endif
                    if state# [.g] = 1
                        .p# [.i] = .p# [.i] + .d / max (0.05, tol# [.g])
                    elsif state# [.g] = 2
                        .t# [.i] = .t# [.i] + max (0, aim# [.g] - .d) / max (0.05, aim# [.g])
                    endif
                endfor
            endif
        endfor
        .n = 0
        .f# = zero# (nEval)
        for .i to nEval
            .ok = .p# [.i] < 1e8
            for .j to nEval
                if .p# [.j] <= .p# [.i] and .t# [.j] <= .t# [.i] and (.p# [.j] < .p# [.i] or .t# [.j] < .t# [.i])
                    .ok = 0
                endif
            endfor
            if .ok
                .n += 1
                .f# [.n] = .i
            endif
        endfor
        frontN = .n
        # evenly along the front, from the most preserved to the most changed
        .key# = zero# (.n)
        for .i to .n
            .key# [.i] = .p# [.f# [.i]]
        endfor
        nPick = min (nWant, .n)
        for .k to nPick
            .want = if nPick = 1 then 1 else 1 + round ((.k - 1) * (.n - 1) / (nPick - 1)) fi
            .s# = sort# (.key#)
            .i = 1
            while .key# [.i] <> .s# [.want] and .i < .n
                .i += 1
            endwhile
            pick# [.k] = .f# [.i]
        endfor
    elsif strategy = 6
        # the feasible candidate with the largest change
        for .i to nEval
            if evFeas# [.i] and (allowLow or not evLow# [.i]) and (not evFeas# [pick# [1]] or evMerit# [.i] < evMerit# [pick# [1]])
                pick# [1] = .i
            endif
        endfor
    endif
    if (strategy = 2 or strategy = 3 or strategy = 6) and nArch > 1 and nWant > 1
        # the best one, then always the archive member farthest from the chosen
        nPick = 1
        .used# = zero# (nArch)
        .go = 1
        while .go and nPick < nWant
            .far = 0
            .x = 0
            for .i to nArch
                .near = 1e9
                for .j to nPick
                    @between: arch# [.i], pick# [.j]
                    .near = min (.near, between.d)
                endfor
                if .near > .far
                    .far = .near
                    .x = arch# [.i]
                endif
            endfor
            if .far >= apart
                nPick += 1
                pick# [nPick] = .x
            else
                .go = 0
            endif
        endwhile
    endif
endproc

# ------------------------------------------------------------------------------
# Exploration at half the sample rate (see twoStage). The complete system is
# exchanged: source, events, filters, source features. The units of the
# distances are NOT exchanged: they always come from the full rate.
# ------------------------------------------------------------------------------

procedure makeLowRate
    .k = max (2, floor (fs / 22050))
    hiFs = fs
    hiN = srcN
    hiBase = base_id
    hiF# = srcF#
    hiOk# = srcOk#
    hiA# = evA#
    hiLen# = evLen#
    hiLev# = srcLev#
    hiLevMax = srcLevMax
    selectObject: base_id
    fs = hiFs / .k
    lowBase = Resample: fs, 50
    @keepTemp: lowBase
    base_id = lowBase
    srcN = Get number of samples
    .cut = 0
    for .i to evN
        .to = if .i = evN then srcN else round ((hiA# [.i] - 1 + hiLen# [.i]) / .k) fi
        evA# [.i] = .cut + 1
        evLen# [.i] = .to - .cut
        .cut = .to
    endfor
    @setUpMel
    .keep# = want#
    @wantAll
    @analyse: base_id, needHarm, needPitch
    want# = .keep#
    srcF# = a_f#
    srcOk# = srcOk# * a_ok#
    @levelOf: base_id
    srcLev# = levelOf.v#
    srcLevMax = levelOf.max
    lowFs = fs
    lowN = srcN
    lowF# = srcF#
    lowOk# = srcOk#
    lowA# = evA#
    lowLen# = evLen#
    lowLev# = srcLev#
    lowLevMax = srcLevMax
    lowReady = 1
    rate$ = " low"
    @fullRate
endproc

procedure lowRate
    fs = lowFs
    srcN = lowN
    base_id = lowBase
    srcF# = lowF#
    srcOk# = lowOk#
    evA# = lowA#
    evLen# = lowLen#
    srcLev# = lowLev#
    srcLevMax = lowLevMax
    rate$ = " low"
    @setUpMel
endproc

procedure fullRate
    fs = hiFs
    srcN = hiN
    base_id = hiBase
    srcF# = hiF#
    srcOk# = hiOk#
    evA# = hiA#
    evLen# = hiLen#
    srcLev# = hiLev#
    srcLevMax = hiLevMax
    rate$ = ""
    @setUpMel
endproc

###############################################################################
# REQUEST, OUTPUT, REPORT
###############################################################################

procedure checkRequest
    quality = processing_quality
    .b# = { 24, 50, 110 }
    .p# = { 6, 9, 14 }
    budget = if editBudget > 0 then editBudget else .b# [quality] fi
    @limit: budget, 1, 2000, "Evaluation budget"
    budget = limit.v
    patience = .p# [quality]
    # when a search counts as stalled: candidates and starts without progress
    .w# = { 15, 25, 40 }
    stallWait = .w# [quality]
    .w# = { 3, 4, 4 }
    stallRuns = .w# [quality]
    @limit: nWant, 1, 12, "Number of variations"
    nWant = limit.v
    @limit: transformation_strength, 0.05, 4, "Transformation strength"
    strength = limit.v
    @limit: preservation_strictness, 0.1, 10, "Preservation strictness"
    strict = limit.v
    @limit: speedRange, 0, 24, "Varispeed range"
    set# [2] = limit.v
    @limit: pitchRange, 0, 24, "Pitch range"
    set# [14] = limit.v
    @limit: spatialSpread, 0, 1, "Spatial spread"
    set# [16] = limit.v
    @limit: grainMs, 10, 1000, "Grain ms"
    set# [4] = limit.v
    @limit: grainScatter, 0, 60000, "Grain scatter ms"
    set# [5] = limit.v
    @limit: grainReverse, 0, 1, "Share of grains reversed"
    set# [6] = limit.v
    @limit: grainOmit, 0, 0.95, "Share of grains left out"
    set# [7] = limit.v
    @limit: specSegments, 1, 64, "Spectral segments"
    set# [8] = limit.v
    @limit: specRange, 0, 48, "Spectral range dB"
    set# [9] = limit.v
    @limit: specShift, 0, fs / 8, "Spectral shift Hz"
    set# [10] = limit.v
    @limit: apart, 0, 3, "Smallest difference between variations"
    apart = limit.v
    @presetEngines
    if durPolicy = 3
        if target_duration_s < srcDur / 4 or target_duration_s > srcDur * 4
            @stopRun: "Target duration: varispeed can reach " + fixed$ (srcDur / 4, 2) + " to " + fixed$ (srcDur * 4, 2) + " s from this source (24 semitones); " + string$ (target_duration_s) + " s was asked for."
        endif
    endif
    nActive = 0
    lost = 0
    for .g to 8
        if state# [.g] = 2
            aim# [.g] = aim# [.g] * strength
        elsif state# [.g] = 1
            tol# [.g] = tol# [.g] / strict
        endif
        if state# [.g] <= 2 and prio# [.g] = 0
            state# [.g] = 3
        endif
        if state# [.g] <= 2
            if .g = 7 and state# [7] = 2 and outCh <> 2
                @stopRun: "Spatial structure is to be transformed, but the output has " + string$ (outCh) + " channel(s). Choose Output mode = Stereo."
            endif
            if not srcOk# [.g]
                # no invented value: the group leaves the search, and the
                # result can never be called fully feasible
                lost += 1
                lostGroup [lost] = .g
                lostState [lost] = state# [.g]
                state# [.g] = 4
            else
                nActive += 1
            endif
        endif
    endfor
    if preset = 11 and srcShare < 0.2 and mode = 2
        @stopRun: "Harmonic Dissolution needs periodic material; only " + fixed$ (100 * srcShare, 0) + "% of this source is clearly periodic (at least 20% is needed)."
    endif
    needHarm = state# [2] <= 2 or state# [5] <= 2
    needPitch = state# [3] <= 2
    # requests that exclude each other for physical reasons are named before
    # the search, so that they are not mistaken for a search that failed
    conflict$ = ""
    if state# [1] = 1 and enabled# [2] and speedRange > 0 and durPolicy >= 2 and durPolicy <= 3
        conflict$ = conflict$ + "  Varispeed moves the spectrum together with the speed, which works against preserving timbre." + newline$
    endif
    if state# [3] = 1 and enabled# [2] and durPolicy = 3 and abs (target_duration_s - srcDur) > 0.02 * srcDur
        conflict$ = conflict$ + "  Another duration by varispeed changes the pitch by " + fixed$ (12 * log2 (srcDur / target_duration_s), 1) + " semitones, but Pitch is to be preserved." + newline$
    endif
    if state# [4] = 1 and state# [6] = 2
        conflict$ = conflict$ + "  Moving events in time also moves the level contour that is to be preserved; the Envelope engine can only help." + newline$
    endif
    if state# [6] = 2 and srcOnsets < 3
        conflict$ = conflict$ + "  This source has only " + string$ (srcOnsets) + " onset(s). In a continuous sound a new order of its parts makes no new events, so Temporal can hardly change. Transform Relational instead, or set Share of grains left out above 0." + newline$
    endif
    if state# [8] = 1 and state# [6] = 2
        conflict$ = conflict$ + "  A new order of events changes the relations between regions that are to be preserved." + newline$
    endif
    .one = 0
    for .k to nEng
        .one += enabled# [.k]
    endfor
    if .one = 0
        appendInfoLine: "NOTE: every engine is switched off; the result is the source itself."
    endif
endproc

procedure reportRequest
    modeName$# = { "Global Distance - Original", "Selective Feature Constraints", "Morphological Preservation", "Relational Preservation", "Diverse Variations under Constraints" }
    stratName$# = { "Best Match", "Variation Family", "Diverse Feasible Solutions", "Transformation Spectrum", "Constraint Frontier", "Maximum Novelty under Constraints" }
    policyName$# = { "Preserve Source Duration", "Free Duration", "Target Duration", "Local Varispeed" }
    stateName$# = { "Preserve", "Transform", "Free", "not measurable" }
    appendInfoLine: "Request: ", title$, " | ", modeName$# [mode], " | ", stratName$# [strategy], " | ", policyName$# [durPolicy], " | seed ", seedLabel$
    for .g to 8
        if state# [.g] = 1
            appendInfoLine: "  Preserve  ", groupName$# [.g], ": distance at most ", fixed$ (tol# [.g], 2)
        elsif state# [.g] = 2
            appendInfoLine: "  Transform ", groupName$# [.g], ": distance ", fixed$ (max (0, aim# [.g] - tol# [.g]), 2), " to ", fixed$ (aim# [.g] + tol# [.g], 2)
        endif
    endfor
    for .i to lost
        appendInfoLine: "  NOT MEASURABLE: ", groupName$# [lostGroup [.i]], " was to be ", if lostState [.i] = 1 then "preserved" else "transformed" fi, ", but this source has no reliable value for it. It cannot take part, and the result will not be called fully feasible."
    endfor
    if nActive = 0
        appendInfoLine: "  No group is constrained: every valid candidate satisfies the request."
    endif
    if conflict$ <> ""
        appendInfoLine: "These requests work against each other:"
        appendInfo: conflict$
    endif
endproc

procedure statusOf: .feas, .worst
    # worst = largest violation in calibrated units
    if .feas and lost = 0
        .n = 1
    elsif .feas
        .n = 2
    elsif .worst <= 0.15
        .n = 3
    else
        .n = 4
    endif
endproc

procedure makeOutputs
    statusName$# = { "fully feasible", "feasible in everything that could be measured", "approximately feasible", "best available, with unresolved violations" }
    @clock: 6
    nOut = nPick
    outD## = zero## (nOut, nGroup) + undefined
    outV## = zero## (nOut, nGroup)
    outF## = zero## (nOut, nFeat)
    outRaw## = zero## (nOut, 8) + undefined
    outStatus# = zero# (nOut)
    outFit# = zero# (nOut)
    .peak = 0
    checkMax = 0
    .short$ = replace$ (title$, " ", "", 0)
    .short$ = replace$ (.short$, "MaximumNoveltyunderConstraints", "MaximumNovelty", 0)
    for .i to nOut
        .ev = pick# [.i]
        # made again from its nine intensities and nine random states
        @build: row# (evX##, .ev), row# (evS##, .ev)
        outFit# [.i] = buildShift
        selectObject: rendered
        outSound [.i] = Copy: originalName$ + "_" + .short$ + if nOut > 1 then "_" + string$ (.i) else "" fi
        .p = Get absolute extremum: 0, 0, "None"
        .peak = max (.peak, .p)
    endfor
    outGain = if .peak > 0.95 then 0.95 / .peak else 1 fi
    if outGain < 1
        for .i to nOut
            selectObject: outSound [.i]
            Multiply: outGain
        endfor
    endif
    # the final word is a complete measurement of the delivered sounds, after
    # the last change of their level
    @wantAll
    for .i to nOut
        @verify: .i, pick# [.i]
    endfor
    finalSound = outSound [1]
    @arrangement
    @clock: 1
endproc

procedure verify: .i, .ev
    @analyse: outSound [.i], 1, 1
    @distancesNow
    if strategy = 4
        for .g to nGroup
            .keep [.g] = aim# [.g]
        endfor
        aim# = aim# * pickAim# [.i]
    endif
    @violations: 0
    if strategy = 4
        for .g to nGroup
            aim# [.g] = .keep [.g]
        endfor
    endif
    for .j to nFeat
        outF## [.i, .j] = a_f# [.j]
    endfor
    .worst = 0
    for .g to nGroup
        outD## [.i, .g] = dNow# [.g]
        outV## [.i, .g] = viol# [.g]
        .worst = max (.worst, viol# [.g])
        # the search measured the same candidate; the numbers must agree
        if evD## [.ev, .g] <> undefined and dNow# [.g] <> undefined
            checkMax = max (checkMax, abs (evD## [.ev, .g] - dNow# [.g]))
        endif
    endfor
    @statusOf: violations.err = 0 and a_valid, .worst
    outStatus# [.i] = statusOf.n
    outRaw## [.i, 1] = a_dur
    outRaw## [.i, 2] = a_level
    outRaw## [.i, 3] = a_centroid
    outRaw## [.i, 4] = a_f# [iHar + 1]
    outRaw## [.i, 5] = a_f0
    outRaw## [.i, 6] = a_range
    outRaw## [.i, 7] = a_nOn
    outRaw## [.i, 8] = a_corr
    if .i = 1
        firstF# = a_f#
        firstLev# = a_levBins#
        firstCen# = a_cenBins#
        firstPer# = a_perBins#
        firstSsm## = a_ssm##
        firstOnT# = a_onT#
        firstNOn = a_nOn
        firstDur = a_dur
    endif
endproc

# An additional Sound made of the variations; they themselves stay
procedure arrangement
    arrangedSound = 0
    arrangeText$ = ""
    .gap = round (0.4 * fs)
    if (arrangement = 2 and nOut > 1) or arrangement = 3
        .n = 0
        if arrangement = 3
            .n = srcN + .gap
        endif
        for .i to nOut
            selectObject: outSound [.i]
            .k = Get number of samples
            .n += .k + if .i < nOut then .gap else 0 fi
        endfor
        arrangedSound = Create Sound from formula: originalName$ + if arrangement = 3 then "_source_and_variations" else "_sequence" fi, outCh, 0, .n / fs, fs, "0"
        .at = 0
        if arrangement = 3
            Formula (part): 0, srcDur, 1, outCh, "object [" + string$ (base_id) + ", " + (if chN = 1 then "1" else "row" fi) + ", col] * " + string$ (outGain)
            .at = srcN + .gap
        endif
        for .i to nOut
            selectObject: outSound [.i]
            .k = Get number of samples
            selectObject: arrangedSound
            Formula (part): (.at + 0.1) / fs, (.at + .k - 0.1) / fs, 1, outCh, "object [" + string$ (outSound [.i]) + ", row, col - " + string$ (.at) + "]"
            .at += .k + .gap
        endfor
        arrangeText$ = "one after the other, 0.4 s apart"
    elsif arrangement = 4 and nOut > 1
        # the first variation left, the second right
        .n = 0
        for .i to 2
            selectObject: outSound [.i]
            .k = Get number of samples
            .n = max (.n, .k)
            .t$ [.i] = "object [" + string$ (outSound [.i]) + ", 1, col]"
            if outCh > 1
                .t$ [.i] = "(object [" + string$ (outSound [.i]) + ", 1, col] + object [" + string$ (outSound [.i]) + ", 2, col]) / 2"
            endif
        endfor
        arrangedSound = Create Sound from formula: originalName$ + "_stereo_comparison", 2, 0, .n / fs, fs, "if row = 1 then " + .t$ [1] + " else " + .t$ [2] + " fi"
        arrangeText$ = "variation 1 left, variation 2 right"
    elsif arrangement = 5 and nOut > 1
        .n = 0
        for .i to nOut
            selectObject: outSound [.i]
            .k = Get number of samples
            .n = max (.n, .k)
        endfor
        arrangedSound = Create Sound from formula: originalName$ + "_layers", outCh, 0, .n / fs, fs, "0"
        for .i to nOut
            Formula: "self + object [" + string$ (outSound [.i]) + ", row, col] / " + string$ (sqrt (nOut))
        endfor
        .p = Get absolute extremum: 0, 0, "None"
        if .p > 0.95
            Formula: "self * " + string$ (0.95 / .p)
        endif
        # a mixture of valid variations is a sound of its own, so it is measured
        @analyse: arrangedSound, 1, 1
        @distancesNow
        @violations: 0
        .worst = max (viol#)
        @statusOf: violations.err = 0 and a_valid, .worst
        arrangeText$ = "layers, measured as a sound of its own: " + statusName$# [statusOf.n]
    elsif arrangement > 1
        appendInfoLine: "NOTE: this arrangement needs at least two variations."
    endif
endproc

procedure reportResult
    appendInfoLine: ""
    appendInfoLine: "Search: ", nExplored, " candidates in ", max (evRun#), " starts, ", nFeas, " feasible", if strategy = 5 then ", " + string$ (frontN) + " on the frontier" else "" fi
    if nLow + nDraft > 0
        appendInfoLine: "  Two stages: ", nExplored - nLow - nDraft, " candidates complete, ", nDraft, " as drafts (varispeed with precision 10)", if nLow > 0 then ", " + string$ (nLow) + " explored at " + string$ (lowFs) + " Hz" else "" fi, "; ", nChecks, " promising ones made again and measured completely, ", nChecksOk, " of them confirmed. Only confirmed ones count as feasible."
    endif
    if lowWhy$ <> "" and lowWhy$ <> "the sound is short"
        appendInfoLine: "  Half the sample rate was not used", if lowChecks > 0 then " any longer: " else ": " fi, lowWhy$, "."
    endif
    if stopWhy$ <> ""
        appendInfoLine: "  Stopped before the budget of ", budget, ": ", stopWhy$, "."
    endif
    if exhausted and strategy <> 6 and strategy <> 5
        appendInfoLine: "  The evaluation budget (", budget, ") is used up."
    endif
    if nOut < nWant
        appendInfoLine: "  ", nWant, " variations were asked for; only ", nOut, " are at least ", fixed$ (apart, 2), " apart from each other."
    endif
    for .i to nOut
        .ev = pick# [.i]
        appendInfoLine: ""
        selectObject: outSound [.i]
        .n$ = selected$ ("Sound")
        appendInfoLine: .n$, ": ", statusName$# [outStatus# [.i]]
        for .g to 8
            if state# [.g] <= 3 and outD## [.i, .g] <> undefined
                .q = if strategy = 4 then pickAim# [.i] else 1 fi
                .t$ = "  " + left$ (stateName$# [state# [.g]] + "          ", 10) + left$ (groupName$# [.g] + "            ", 12) + " distance " + fixed$ (outD## [.i, .g], 2)
                if state# [.g] = 1
                    .t$ = .t$ + "  (at most " + fixed$ (tol# [.g], 2) + ")"
                elsif state# [.g] = 2
                    .t$ = .t$ + "  (asked " + fixed$ (max (0, aim# [.g] * .q - tol# [.g]), 2) + " to " + fixed$ (aim# [.g] * .q + tol# [.g], 2) + ")"
                endif
                if state# [.g] <= 2
                    .t$ = .t$ + if outV## [.i, .g] = 0 then "  ok" else "  VIOLATED by " + fixed$ (outV## [.i, .g], 2) fi
                endif
                if ((.g = 2 or .g = 5) and not needHarm) or (.g = 3 and not needPitch)
                    # nothing in this run asked for it, so it was not calibrated
                    .t$ = .t$ + "  (unit not calibrated)"
                endif
                appendInfoLine: .t$
            elsif state# [.g] <= 2
                appendInfoLine: "  ", stateName$# [state# [.g]], " ", groupName$# [.g], ": the result has no measurable value; counted as violated"
            endif
        endfor
        .t$ = "  engines:"
        for .k to nEng
            if evX## [.ev, .k] > 0
                .t$ = .t$ + "  " + engName$# [.k] + " " + fixed$ (evX## [.ev, .k], 2)
            endif
        endfor
        appendInfoLine: .t$
        if abs (outFit# [.i]) >= 0.01
            appendInfoLine: "  all varispeed values were shifted by ", fixed$ (outFit# [.i], 2), " st to reach the duration"
        endif
        appendInfoLine: "  duration ", fixed$ (outRaw## [.i, 1], 3), " s (source ", fixed$ (srcDur, 3), "); level ", fixed$ (outRaw## [.i, 2], 1), " dB (", fixed$ (srcLevel, 1), "); spectral centre ", fixed$ (melToHertz (outRaw## [.i, 3]), 0), " Hz (", fixed$ (melToHertz (srcCentroid), 0), "); periodicity ", fixed$ (outRaw## [.i, 4], 2), " (", fixed$ (srcPer, 2), "); onsets ", outRaw## [.i, 7], " (", srcOnsets, ")"
    endfor
    .violated = 0
    for .i to nOut
        .violated = max (.violated, outStatus# [.i] = 4)
    endfor
    if .violated
        appendInfoLine: ""
        if conflict$ <> ""
            appendInfoLine: "The request contains an expected conflict (see above). Widen a tolerance, lower the strength, or free one of the groups."
        else
            appendInfoLine: "No conflict was expected here: the search did not find a solution within its budget. Full Search, another seed, more engines or wider tolerances may help."
        endif
    endif
    appendInfoLine: ""
    if checkMax > 0.001
        appendInfoLine: "WARNING: the final measurement differs from the search by up to ", fixed$ (checkMax, 4), "."
    else
        appendInfoLine: "Verified: every output was measured completely, as it is delivered (after the last change of level); the distances agree with the search."
    endif
    if outGain < 1
        appendInfoLine: "Level: all outputs lowered together by ", fixed$ (-20 * log10 (outGain), 1), " dB, only to avoid clipping."
    endif
    if arrangedSound > 0
        selectObject: arrangedSound
        .n$ = selected$ ("Sound")
        appendInfoLine: "Arrangement: ", .n$, " (", arrangeText$, ")"
    endif
    .t$ = "Distance 1 means, for this source:"
    for .g to 8
        if state# [.g] <= 2
            .t$ = .t$ + "  " + groupName$# [.g] + " " + fixed$ (unit# [.g], 2) + " " + groupUnit$# [.g] + if unitFloor# [.g] then " (lower limit)" else "" fi + ";"
        endif
    endfor
    appendInfoLine: .t$
endproc

procedure makeTables
    .t = Create Table with column names: "FCV_constraints", nOut * 8, { "output", "group", "state", "target", "tolerance", "distance", "measurable", "violation", "satisfied" }
    for .i to nOut
        for .g to 8
            .r = (.i - 1) * 8 + .g
            Set numeric value: .r, "output", .i
            Set string value: .r, "group", groupName$# [.g]
            Set string value: .r, "state", stateName$# [state# [.g]]
            .a = if state# [.g] = 2 then aim# [.g] * if strategy = 4 then pickAim# [.i] else 1 fi else undefined fi
            Set numeric value: .r, "target", .a
            Set numeric value: .r, "tolerance", if state# [.g] <= 2 then tol# [.g] else undefined fi
            Set numeric value: .r, "distance", outD## [.i, .g]
            Set numeric value: .r, "measurable", outD## [.i, .g] <> undefined
            Set numeric value: .r, "violation", if state# [.g] <= 2 then outV## [.i, .g] else undefined fi
            Set string value: .r, "satisfied", if state# [.g] = 4 then "not measurable" else if state# [.g] = 3 then "free" else if outV## [.i, .g] = 0 then "yes" else "no" fi fi fi
        endfor
    endfor
    .t = Create Table with column names: "FCV_transformations", nOut * nEng, { "output", "engine", "intensity", "random_state" }
    for .i to nOut
        for .k to nEng
            .r = (.i - 1) * nEng + .k
            Set numeric value: .r, "output", .i
            Set string value: .r, "engine", engName$# [.k]
            Set numeric value: .r, "intensity", evX## [pick# [.i], .k]
            Set numeric value: .r, "random_state", evS## [pick# [.i], .k]
        endfor
    endfor
    .c$# = { "output", "candidate", "status", "nearest_other", "duration", "channels", "sound", "d_timbre", "d_harmonicity", "d_pitch", "d_dynamics", "d_morphology", "d_temporal", "d_spatial", "d_relational" }
    .t = Create Table with column names: "FCV_variations", nOut, .c$#
    for .i to nOut
        .near = undefined
        for .j to nOut
            if .j <> .i
                @between: -.i, -.j
                .near = if .near = undefined then between.d else min (.near, between.d) fi
            endif
        endfor
        selectObject: outSound [.i]
        .n$ = selected$ ("Sound")
        selectObject: .t
        Set numeric value: .i, "output", .i
        Set numeric value: .i, "candidate", pick# [.i]
        Set string value: .i, "status", statusName$# [outStatus# [.i]]
        Set numeric value: .i, "nearest_other", .near
        Set numeric value: .i, "duration", outRaw## [.i, 1]
        Set numeric value: .i, "channels", outCh
        Set string value: .i, "sound", .n$
        for .g to 8
            Set numeric value: .i, .c$# [7 + .g], outD## [.i, .g]
        endfor
    endfor
    .t = Create Table with column names: "FCV_search", nEval, { "evaluation", "start", "error", "feasible", "complete", "prediction", "displacement", "varispeed", "granular", "spectral", "noise", "pitch", "contrast", "envelope", "space", "d_timbre", "d_harmonicity", "d_pitch", "d_dynamics", "d_morphology", "d_temporal", "d_spatial", "d_relational" }
    for .i to nEval
        Set numeric value: .i, "evaluation", .i
        Set numeric value: .i, "start", evRun# [.i]
        Set numeric value: .i, "error", evErr# [.i]
        Set numeric value: .i, "feasible", evFeas# [.i]
        Set numeric value: .i, "complete", evFull# [.i]
        Set numeric value: .i, "prediction", evLow# [.i]
        for .k to nEng
            .c$ = Get column label: 6 + .k
            Set numeric value: .i, .c$, evX## [.i, .k]
        endfor
        for .g to 8
            .c$ = Get column label: 15 + .g
            Set numeric value: .i, .c$, evD## [.i, .g]
        endfor
    endfor
endproc

###############################################################################
###############################################################################
# GLOBAL DISTANCE - ORIGINAL
#
# The search of v1.6: one intensity for five transformations, moved up or down
# until one global distance reaches the target band. The transformations are the
# code of v1.6 with one correction (grain gating) and with all channels kept.
# The measurement is new (see the changelog): it is still "1 = an average shift
# of one standard deviation", but it can no longer explode.
###############################################################################
###############################################################################

procedure legacyMono: .snd
    selectObject: .snd
    if analysisChannel > 0
        .id = Extract one channel: min (chN, analysisChannel)
    else
        .id = Convert to mono
    endif
endproc

# The same pulses and the same new contour for every channel
procedure legacyPitchChannels
    selectObject: workManip
    .pulses = Extract pulses
    selectObject: workingSound
    .d = Get total duration
    .id = Create Sound from formula: "pitch", chN, 0, .d, fs, "0"
    for .c to chN
        selectObject: workingSound
        .one = Extract one channel: .c
        .m = noprogress To Manipulation: 0.01, 75, 600
        plusObject: .pulses
        Replace pulses
        selectObject: .m, workPitchTier
        Replace pitch tier
        selectObject: .m
        .r = Get resynthesis (overlap-add)
        selectObject: .id
        Formula (part): 0, 0, .c, .c, "object [" + string$ (.r) + ", 1, col]"
        removeObject: .one, .m, .r
    endfor
    removeObject: .pulses
endproc

# One iteration: monoBase -> workingSound, at currentIntensity
procedure legacyTransform
    rowText$ = if chN = 1 then "1" else "row" fi
    # =============================================
    # T1: Micro-segmentation with reorder + reverse
    # =============================================
    if useGranular
        gi_intensity = currentIntensity * granularMult
        
        grainBase = grainSizeBase - gi_intensity * grainSizeShrink
        if grainBase < grainSizeFloor
            grainBase = grainSizeFloor
        endif
        grainDur = grainBase
        fadeDur = grainDur * 0.08
        if fadeDur < 0.002
            fadeDur = 0.002
        endif
        
        selectObject: monoBase
        # v1.3: ceiling, not floor -- floor silently discarded the
        # tail remainder (up to one grain) every granular pass,
        # violating the "duration preserved" contract by ~30-60 ms
        # per run. The last grain is clipped to totalDur below.
        # v1.4 fix 5: do NOT invent grains. Forcing a minimum of
        # 3 meant that at a 0.08 s grain size a 0.10 s or 0.14 s
        # input got three intervals, one of which started past the
        # end of the source - a duplicated 5 ms fragment and a
        # broken "duration preserved" contract. Swaps, reversal
        # and gating all work fine with one or two grains.
        nGrains = ceiling(totalDur / grainDur)
        if nGrains < 1
            nGrains = 1
        endif
        
        for gi from 1 to nGrains
            grainStart_'gi' = (gi - 1) * grainDur
            grainEnd_'gi' = gi * grainDur
            if grainEnd_'gi' > totalDur
                grainEnd_'gi' = totalDur
            endif
        endfor

        # v1.5: MERGE a sub-5 ms final remainder into the grain
        # before it, rather than padding it up to 5 ms. Measured:
        # a 0.161 s input at a 0.080 s grain gives 80 + 80 + 1 ms,
        # and the 1 ms tail was inflated to 5 ms - a 0.165 s output
        # from a 0.161 s input, breaking "duration preserved" by
        # exactly the amount that was invented.
        if nGrains > 1
            lastLen = grainEnd_'nGrains' - grainStart_'nGrains'
            if lastLen < 0.005
                prevG = nGrains - 1
                grainEnd_'prevG' = grainEnd_'nGrains'
                nGrains = nGrains - 1
            endif
        endif
        
        # v1.5 CRITICAL: clamp the derived probabilities to [0, 1].
        # v1.4's changelog claimed this and it was never written -
        # only currentIntensity was capped, which does nothing here
        # because the per-transform multiplier is applied
        # afterwards. Measured at each preset's INITIAL intensity:
        #   Granular  gi=1.500 -> swap 1.500, reverse 1.500, gate 1.050
        #   Extreme   gi=2.250 -> swap 2.250, reverse 2.250, gate 1.800
        #   Standard  gi=0.400 -> swap 0.160, reverse 0.120, gate 0.060
        # So from their very first iteration Granular and Extreme
        # reversed EVERY grain and then gated every grain to
        # silence: the granular layer was gone before the noise
        # stage put anything back.
        swapProb = gi_intensity * swapScale
        if swapProb < 0
            swapProb = 0
        endif
        if swapProb > 1
            swapProb = 1
        endif
        reverseProb = gi_intensity * reverseScale
        if reverseProb < 0
            reverseProb = 0
        endif
        if reverseProb > 1
            reverseProb = 1
        endif
        # v2.0 FIX: the intensity is limited to 1 BEFORE it is multiplied by
        # gateScale. Clamping the product (v1.5) left the probability at 1
        # in Granular and Extreme: every grain was still silenced (413 of
        # 413, 495 of 495), and only the noise bursts were heard.
        gateProb = min (1, gi_intensity) * gateScale
        if gateProb < 0
            gateProb = 0
        endif
        if gateProb > 1
            gateProb = 1
        endif
        
        for gi from 1 to nGrains
            grainOrder_'gi' = gi
            grainReverse_'gi' = 0
            grainGate_'gi' = 0
        endfor
        
        nSwaps = floor(nGrains * swapProb)
        for sw from 1 to nSwaps
            idxA = randomInteger(1, nGrains)
            idxB = randomInteger(1, nGrains)
            tempOrd = grainOrder_'idxA'
            grainOrder_'idxA' = grainOrder_'idxB'
            grainOrder_'idxB' = tempOrd
        endfor
        
        nReversed = 0
        nGated = 0
        for gi from 1 to nGrains
            r = randomUniform(0, 1)
            if r < reverseProb
                grainReverse_'gi' = 1
                nReversed = nReversed + 1
            endif
            r2 = randomUniform(0, 1)
            if r2 < gateProb
                grainGate_'gi' = 1
                nGated = nGated + 1
            endif
        endfor
        
        # v1.2: Pre-allocate output buffer instead of growing
        # via Concatenate. Compute each output grain's start
        # position (cumulative sum of preceding durations after
        # swaps), then write each grain in-place via
        # Formula (part). O(n) instead of O(n^2).
        
        # Pass 1: compute durations and start positions in output
        outTotalDur = 0
        for gi from 1 to nGrains
            srcIdx = grainOrder_'gi'
            gStart = grainStart_'srcIdx'
            gEnd = grainEnd_'srcIdx'
            gDur = gEnd - gStart
            if gDur < 0.005
                gDur = 0.005
                gEnd = gStart + gDur
                if gEnd > totalDur
                    gEnd = totalDur
                    gStart = totalDur - gDur
                    if gStart < 0
                        gStart = 0
                    endif
                endif
            endif
            outStart_'gi' = outTotalDur
            outDur_'gi' = gDur
            outSrcStart_'gi' = gStart
            outSrcEnd_'gi' = gEnd
            outTotalDur = outTotalDur + gDur
        endfor
        
        # Allocate output buffer
        assembledSound = Create Sound from formula: "granular_out", chN,
            ... 0, outTotalDur, sampleRate, "0"
        
        # Pass 2: process each grain and mix into output at outStart
        for gi from 1 to nGrains
            gStart = outSrcStart_'gi'
            gEnd = outSrcEnd_'gi'
            gDur = outDur_'gi'
            gOutStart = outStart_'gi'
            gOutEnd = gOutStart + gDur
            
            selectObject: monoBase
            Extract part: gStart, gEnd, "rectangular", 1, "no"
            grainSnd = selected("Sound")
            
            if grainReverse_'gi' = 1
                selectObject: grainSnd
                Reverse
            endif
            
            if grainGate_'gi' = 1
                selectObject: grainSnd
                Formula: "self * 0"
            endif
            
            selectObject: grainSnd
            gSndDur = Get total duration
            localFade = fadeDur
            if localFade > gSndDur / 3
                localFade = gSndDur / 3
            endif
            fadeStr$ = fixed$(localFade, 8)
            Formula: "if x - xmin < " + fadeStr$
                ... + " then self * ((x - xmin) / " + fadeStr$
                ... + ") else self fi"
            Formula: "if xmax - x < " + fadeStr$
                ... + " then self * ((xmax - x) / " + fadeStr$
                ... + ") else self fi"
            
            # Mix grain into output at gOutStart via Formula (part)
            grainStartCol = round(gOutStart * sampleRate)
            grainStartColStr$ = string$(grainStartCol)
            grainIdStr$ = string$(grainSnd)
            selectObject: assembledSound
            Formula (part): gOutStart, gOutEnd, 1, chN,
                ... "self + object[" + grainIdStr$
                ... + ", " + rowText$ + ", col - " + grainStartColStr$ + "]"
            
            removeObject: grainSnd
        endfor
        
        workingSound = assembledSound
        
        appendInfoLine: "    T1 Granular: ", nGrains, " grains (",
            ... fixed$(grainDur * 1000, 0), "ms) | swaps: ", nSwaps,
            ... " | rev: ", nReversed, " | gate: ", nGated
    else
        # No granular — start from monoBase copy
        selectObject: monoBase
        workingSound = Copy: "working"
        appendInfoLine: "    T1 Granular: OFF"
    endif
    
    # =============================================
    # T2: Per-segment spectral mutation
    # =============================================
    if useSpectralMutation
        sm_intensity = currentIntensity * spectralMult
        
        selectObject: workingSound
        workDur = Get total duration
        mutSegDur = workDur / nMutSegs
        mutFade = 0.003
        
        # v1.2: Pre-allocate output buffer of input duration.
        # Each To Sound (from spectrum) round-trip can shift the
        # segment length by a sample or two due to FFT padding;
        # we clip writes to the planned segment window so any
        # drift is absorbed silently.
        mutAssembled = Create Sound from formula: "spectral_out", chN,
            ... 0, workDur, sampleRate, "0"
        
        for ms from 1 to nMutSegs
            msStart = (ms - 1) * mutSegDur
            msEnd = ms * mutSegDur
            if ms = nMutSegs
                msEnd = workDur
            endif
            
            mutTilt = sm_intensity * tiltScale * randomUniform(-1, 1)
            mutTiltStr$ = fixed$(mutTilt, 8)
            
            mutPhase = randomUniform(0, 6.2832)
            mutFreq = randomUniform(2, 12)
            # v1.5: the spectral multiplier (1 + mutAmp * sin) goes
            # NEGATIVE once mutAmp exceeds 1, inverting the phase of
            # the affected bins. v1.4's changelog wrongly claimed
            # Maximum_intensity prevented this; it does not, because
            # segEmphScale is applied afterwards. Measured ranges at
            # each preset's initial intensity:
            #   Standard  mutAmp 1.200 -> -0.20 .. 2.20
            #   Spectral  mutAmp 3.375 -> -2.38 .. 4.38
            #   Extreme   mutAmp 6.750 -> -5.75 .. 7.75
            # allowSpectralInversion (set near the top of the file)
            # decides. The default KEEPS the inversions, because
            # they are what every existing render of Spectral and
            # Extreme was made with; set it to 0 for a positive-only
            # multiplier bounded at 0.95.
            mutAmp = sm_intensity * segEmphScale
            if allowSpectralInversion = 0
                if mutAmp > 0.95
                    mutAmp = 0.95
                endif
            endif
            if mutAmp < 0
                mutAmp = 0
            endif
            mutPhStr$ = fixed$(mutPhase, 8)
            mutFrStr$ = fixed$(mutFreq, 8)
            mutAmpStr$ = fixed$(mutAmp, 8)
            
            # the same curve for every channel
            for msCh to chN
                selectObject: workingSound
                if chN > 1
                    msOne = Extract one channel: msCh
                endif
                Extract part: msStart, msEnd, "rectangular", 1, "no"
                msSnd = selected("Sound")
            
                To Spectrum: "yes"
                msSpec = selected("Spectrum")
            
                selectObject: msSpec
                Formula: "self * exp(" + mutTiltStr$
                    ... + " * (col / ncol - 0.5))"
                    ... + " * (1 + " + mutAmpStr$
                    ... + " * sin(" + mutFrStr$
                    ... + " * 3.14159 * col / ncol + " + mutPhStr$ + "))"
            
                To Sound
                msResult = selected("Sound")
                Override sampling frequency: sampleRate
                removeObject: msSnd, msSpec
                if chN > 1
                    removeObject: msOne
                endif
            
                selectObject: msResult
                msResDur = Get total duration
                localMutFade = mutFade
                if localMutFade > msResDur / 3
                    localMutFade = msResDur / 3
                endif
                mutFadeStr$ = fixed$(localMutFade, 8)
                Formula: "if x - xmin < " + mutFadeStr$
                    ... + " then self * ((x - xmin) / " + mutFadeStr$
                    ... + ") else self fi"
                Formula: "if xmax - x < " + mutFadeStr$
                    ... + " then self * ((xmax - x) / " + mutFadeStr$
                    ... + ") else self fi"
            
                # Mix into pre-allocated output via Formula (part).
                # Write window is the planned [msStart, msEnd];
                # any FFT-induced drift in msResult length is
                # truncated when col - msStartCol exceeds msResult's
                # column count (object[] returns 0 outside bounds).
                msStartCol = round(msStart * sampleRate)
                msStartColStr$ = string$(msStartCol)
                msResIdStr$ = string$(msResult)
                selectObject: mutAssembled
                Formula (part): msStart, msEnd, msCh, msCh,
                    ... "self + object[" + msResIdStr$
                    ... + ", 1, col - " + msStartColStr$ + "]"
            
                removeObject: msResult
            endfor
        endfor
        
        removeObject: workingSound
        workingSound = mutAssembled
        
        appendInfoLine: "    T2 Spectral mutation: ", nMutSegs,
            ... " segs (x", fixed$(spectralMult, 1), ")"
    else
        appendInfoLine: "    T2 Spectral mutation: OFF"
    endif
    
    # =============================================
    # T3: Intensity contrast expansion / suppression
    # =============================================
    if useTransientExagg
        te_intensity = currentIntensity * transientMult
        
        selectObject: workingSound
        workCopy = Copy: "env_work"
        
        selectObject: workCopy
        To Intensity: 100, 0.005, "yes"
        workIntensity = selected("Intensity")
        
        selectObject: workIntensity
        meanInt = Get mean: 0, 0, "energy"
        
        exaggeration = te_intensity * 0.5
        
        selectObject: workingSound
        workDur2 = Get total duration
        
        intId = workIntensity
        nIntFrames = floor(workDur2 / 0.01)
        if nIntFrames < 1
            nIntFrames = 1
        endif
        
        for ef from 1 to nIntFrames
            efTime = ef * 0.01
            efStart = efTime - 0.005
            efEnd = efTime + 0.005
            if efStart < 0
                efStart = 0
            endif
            if efEnd > workDur2
                efEnd = workDur2
            endif
            
            selectObject: workIntensity
            localInt = Get value at time: efTime, "Cubic"
            if localInt = undefined
                localInt = meanInt
            endif
            
            factor = 1 + exaggeration * (localInt - meanInt) / 40
            if factor < 0.1
                factor = 0.1
            endif
            if factor > 3
                factor = 3
            endif
            
            factorStr$ = fixed$(factor, 8)
            selectObject: workingSound
            Formula (part): efStart, efEnd, 1, chN,
                ... "self * " + factorStr$
        endfor
        
        removeObject: workCopy, workIntensity
        
        appendInfoLine: "    T3 Intensity contrast exagg: ", fixed$(exaggeration, 3),
            ... " (x", fixed$(transientMult, 1), ")"
    else
        appendInfoLine: "    T3 Intensity contrast exagg: OFF"
    endif
    
    # =============================================
    # T4: Band-limited noise bursts
    # =============================================
    if useNoiseBursts
        nb_intensity = currentIntensity * noiseMult
        noiseAmt = nb_intensity * noiseLevel * 3
        nBursts = floor(nb_intensity * 8) + 2
        burstDur = 0.04
        
        selectObject: workingSound
        workDur3 = Get total duration
        
        for nb from 1 to nBursts
            # v1.3: guard against reversed range on inputs
            # shorter than one burst
            burstSpan = workDur3 - burstDur
            if burstSpan < 0
                burstSpan = 0
            endif
            burstTime = randomUniform(0, burstSpan)
            burstFreq = randomUniform(200, 6000)
            burstBW = randomUniform(200, 2000)
            burstLo = burstFreq - burstBW / 2
            burstHi = burstFreq + burstBW / 2
            if burstLo < 50
                burstLo = 50
            endif
            if burstHi > nyquist - 100
                burstHi = nyquist - 100
            endif
            if burstLo >= burstHi
                burstLo = 50
                burstHi = 4000
            endif
            
            noiseAmtStr$ = fixed$(noiseAmt, 8)
            Create Sound from formula: "burst", 1, 0, burstDur, sampleRate,
                ... "randomGauss(0, " + noiseAmtStr$ + ")"
            burstSnd = selected("Sound")
            Filter (pass Hann band): burstLo, burstHi, 100
            filtBurst = selected("Sound")
            removeObject: burstSnd
            
            selectObject: filtBurst
            burstFade = 0.005
            burstFadeStr$ = fixed$(burstFade, 8)
            Formula: "if x - xmin < " + burstFadeStr$
                ... + " then self * ((x - xmin) / " + burstFadeStr$
                ... + ") else self fi"
            Formula: "if xmax - x < " + burstFadeStr$
                ... + " then self * ((xmax - x) / " + burstFadeStr$
                ... + ") else self fi"
            
            # v1.2 FIX: previous Formula used "object[burstId,
            # x - burstTime + object[burstId].xmin]" which
            # passes a TIME value as the column index. Praat's
            # object[id, row, col] requires col to be an integer
            # sample index. The result was always 0 — no noise
            # was ever added. Now uses Formula (part) with col
            # arithmetic so the burst samples are read correctly
            # by their integer index.
            burstStartCol = round(burstTime * sampleRate)
            burstStartColStr$ = string$(burstStartCol)
            burstIdStr$ = string$(filtBurst)
            burstEndTime = burstTime + burstDur
            if burstEndTime > workDur3
                burstEndTime = workDur3
            endif
            selectObject: workingSound
            Formula (part): burstTime, burstEndTime, 1, chN,
                ... "self + object[" + burstIdStr$
                ... + ", 1, col - " + burstStartColStr$ + "]"
            
            removeObject: filtBurst
        endfor
        
        appendInfoLine: "    T4 Noise bursts: ", nBursts,
            ... " x ", fixed$(burstDur * 1000, 0), "ms",
            ... " (x", fixed$(noiseMult, 1), ")"
    else
        appendInfoLine: "    T4 Noise bursts: OFF"
    endif
    
    # =============================================
    # T5: Pitch perturbation (backward iteration)
    # =============================================
    if usePitchJitter
        selectObject: workingSound
        if chN > 1
            @legacyMono: workingSound
            pitchSource = legacyMono.id
        else
            pitchSource = workingSound
        endif
        selectObject: pitchSource
        To Manipulation: 0.01, 75, 600
        workManip = selected("Manipulation")
        
        Extract pitch tier
        workPitchTier = selected("PitchTier")
        
        selectObject: workPitchTier
        nPitchPoints = Get number of points
        
        pitchJitter = currentIntensity * 0.35 * pitchMult
        
        
        if nPitchPoints = 0
            # v1.3: fully unvoiced input -- jitter has nothing to
            # move, and the PSOLA round-trip would only add
            # resynthesis coloration. Skip the whole stage.
            removeObject: workManip, workPitchTier
            appendInfoLine: "    T5 Pitch jitter: skipped (no voiced frames)"
        else
            pp = nPitchPoints
            while pp >= 1
                selectObject: workPitchTier
                ppTime = Get time from index: pp
                ppVal = Get value at index: pp
                if ppVal > 0
                    ppShift = ppVal * pitchJitter * randomUniform(-1, 1)
                    newVal = ppVal + ppShift
                    if newVal < 50
                        newVal = 50
                    endif
                    if newVal > 800
                        newVal = 800
                    endif
                    Remove point: pp
                    Add point: ppTime, newVal
                endif
                pp = pp - 1
            endwhile
        
            if chN > 1
                @legacyPitchChannels
                pitchResult = legacyPitchChannels.id
            else
            selectObject: workManip
            plusObject: workPitchTier
            Replace pitch tier
        
            selectObject: workManip
            Get resynthesis (overlap-add)
            pitchResult = selected("Sound")
            endif
        
            removeObject: workManip, workPitchTier, workingSound
            workingSound = pitchResult
        
            appendInfoLine: "    T5 Pitch jitter: ", fixed$(pitchJitter * 100, 1),
                ... "% (x", fixed$(pitchMult, 1), ")"
        endif
        if chN > 1
            removeObject: pitchSource
        endif
    else
        appendInfoLine: "    T5 Pitch jitter: OFF"
    endif
endproc

# ------------------------------------------------------------------------------
# Global distance. 19 descriptors per frame (12 cepstral coefficients in dB,
# periodicity, 4 band levels relative to the frame, spectral centre in mel,
# energy flux in dB) are reduced to mean and spread:
#     mean term    (mean - mean0) / sqrt (sd0 ^ 2 + least ^ 2)
#     spread term  log2 ((sd ^ 2 + least ^ 2) / (sd0 ^ 2 + least ^ 2))
# D = mean of the 38 squares, each term limited to 10. "least" is a fixed
# physical size, so a steady source can no longer produce a division by almost
# nothing. As in v1.6 the order of the frames does not matter.
# ------------------------------------------------------------------------------

procedure legacyStats
    legLeast# = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0.05, 1, 1, 1, 1, 40, 0.3 }
    .mean# = zero# (19)
    .sd# = zero# (19)
    legUsed# = zero# (19) + 1
    for .k to 12
        .r# = row# (a_c##, .k) * 2 / nMel
        .mean# [.k] = mean (.r#)
        .sd# [.k] = stdev (.r#)
        legUsed# [.k] = .k <= nCep
    endfor
    .n = size (a_perBins#)
    .mean# [13] = a_f# [iHar + 1]
    .sd# [13] = stdev (a_perBins#)
    # bands: up to 500, 2000, 5000 Hz and above, as far as the source has them
    .lo# = { 0, hertzToMel (500), hertzToMel (2000), hertzToMel (5000), 1e9 }
    for .b to 4
        .w# = zero# (numberOfRows (a_l##))
        for .j to size (.w#)
            .w# [.j] = 100 * .j > .lo# [.b] and 100 * .j <= .lo# [.b + 1]
        endfor
        legUsed# [13 + .b] = sum (.w#) > 0
        if sum (.w#) > 0
            .v# = mul# (.w#, a_l##) / sum (.w#) - a_lev#
            .mean# [13 + .b] = mean (.v#)
            .sd# [13 + .b] = stdev (.v#)
        endif
    endfor
    .c# = zero# (a_nAct)
    .m = 0
    .fl# = zero# (max (2, a_nf - 1))
    for .i to a_nf
        if a_cen# [.i] <> undefined
            .m += 1
            .c# [.m] = a_cen# [.i]
        endif
        if .i > 1
            .fl# [.i - 1] = abs (a_lev# [.i] - a_lev# [.i - 1])
        endif
    endfor
    .mean# [18] = mean (.c#)
    .sd# [18] = if .m > 1 then stdev (.c#) else 0 fi
    .mean# [19] = mean (.fl#)
    .sd# [19] = stdev (.fl#)
endproc

procedure legacyDistance
    @legacyStats
    .sum = 0
    .n = 0
    legTerm# = zero# (19)
    for .k to 19
        if legUsed# [.k]
            .v0 = legSd0# [.k] ^ 2 + legLeast# [.k] ^ 2
            .a = (legacyStats.mean# [.k] - legMean0# [.k]) / sqrt (.v0)
            .b = log2 ((legacyStats.sd# [.k] ^ 2 + legLeast# [.k] ^ 2) / .v0)
            .a = max (-10, min (10, .a))
            .b = max (-10, min (10, .b))
            .sum += .a ^ 2 + .b ^ 2
            .n += 2
            legTerm# [.k] = sqrt ((.a ^ 2 + .b ^ 2) / 2)
        endif
    endfor
    .d = .sum / .n
endproc

procedure legacySearch
    nOut = 1
    if output_mode = 2 and chN = 1
        appendInfoLine: "NOTE: the global search has no spatial engine: the stereo output carries the same signal in both channels (centre)."
    endif
    if formStrange
        appendInfoLine: "NOTE: Processing quality, Transformation strength, Preservation strictness, Duration policy, Number of variations and Output strategy have no effect in Global Distance."
    endif
    appendInfoLine: "Preset: ", title$, " (Global Distance - Original), target ", fixed$ (targetDistance, 2), " +/- ", fixed$ (tolerance, 2), ", seed ", seedLabel$
    random_initializeWithSeedUnsafelyButPredictably (seedBase)
    totalDur = srcDur
    sampleRate = fs
    nyquist = fs / 2
    if maximumIntensity < initialIntensity
        maximumIntensity = initialIntensity
    endif
    # as in v1.6 the source and every candidate have the same peak here, so this
    # mode does not keep the absolute level
    selectObject: base_id
    monoBase = Copy: "base"
    @keepTemp: monoBase
    Scale peak: 0.95
    @clock: 2
    @analyse: monoBase, 1, 0
    @legacyStats
    legMean0# = legacyStats.mean#
    legSd0# = legacyStats.sd#
    @clock: 1
    currentIntensity = initialIntensity
    legHist# = zero# (maxIterations)
    legInt# = zero# (maxIterations)
    bestSound = 0
    bestMse = undefined
    converged = 0
    pinned = 0
    nEval = 0
    loBound = targetDistance - tolerance
    hiBound = targetDistance + tolerance
    @clock: 4
    while not converged and nEval < maxIterations
        nEval += 1
        appendInfoLine: "  --- Iteration ", nEval, " (intensity: ", fixed$ (currentIntensity, 3), ") ---"
        @legacyTransform
        selectObject: workingSound
        .p = Get absolute extremum: 0, 0, "None"
        if .p > 1e-9
            Scale peak: 0.95
        endif
        @analyse: workingSound, 1, 0
        if a_valid
            @legacyDistance
            .d = legacyDistance.d
        else
            .d = undefined
        endif
        legHist# [nEval] = .d
        legInt# [nEval] = currentIntensity
        .take = 0
        if .d = undefined
            appendInfoLine: "    Distance: not measurable (silent candidate); rejected"
        else
            appendInfoLine: "    Distance: ", fixed$ (.d, 3), " (target: ", fixed$ (loBound, 3), " - ", fixed$ (hiBound, 3), ")"
            converged = .d >= loBound and .d <= hiBound
            .take = bestSound = 0
            if not .take
                .take = abs (.d - targetDistance) < abs (bestMse - targetDistance)
            endif
        endif
        if .take
            if bestSound > 0
                removeObject: bestSound
            endif
            bestSound = workingSound
            bestMse = .d
            bestInt = currentIntensity
            bestIter = nEval
            bestMean# = legacyStats.mean#
            bestTerm# = legTerm#
            bestLev# = a_levBins#
        else
            removeObject: workingSound
        endif
        if not converged
            if .d <> undefined and .d < loBound
                if currentIntensity + intensityStep > maximumIntensity
                    pinned = 1
                endif
                currentIntensity = min (maximumIntensity, currentIntensity + intensityStep)
            else
                currentIntensity = max (0.05, currentIntensity - intensityStep / 2)
            endif
        endif
    endwhile
    if bestSound = 0
        @stopRun: "No candidate of the global search could be measured."
    endif
    @clock: 6
    if output_mode = 2 and chN = 1
        selectObject: bestSound
        .x = Convert to stereo
        removeObject: bestSound
        bestSound = .x
    endif
    selectObject: bestSound
    Rename: originalName$ + "_experimental"
    finalSound = bestSound
    outSound [1] = bestSound
    @clock: 1
    appendInfoLine: ""
    appendInfoLine: "RESULT: distance ", fixed$ (bestMse, 3), " at intensity ", fixed$ (bestInt, 2), ", iteration ", bestIter, " of ", nEval
    if converged
        appendInfoLine: "  Inside the target band."
    else
        appendInfoLine: "  NOT inside the target band ", fixed$ (loBound, 2), " to ", fixed$ (hiBound, 2), ": this is the closest candidate of ", nEval, if pinned then " (the intensity reached its maximum)" else "" fi, "."
    endif
    appendInfoLine: "  D = 1: an average shift of one standard deviation of the source; it does not see the order of the frames."
endproc

###############################################################################
###############################################################################
# FIGURES: everything comes from the measurements above
###############################################################################
###############################################################################

procedure area: .x1, .x2, .y1, .y2, .a, .b, .c, .d
    Font size: 7
    Select outer viewport: 0, 8, 0, 12
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a, .b, .c, .d
endproc

procedure panel: .x1, .x2, .y1, .y2, .a, .b, .c, .d
    @area: .x1, .x2, .y1, .y2, .a, .b, .c, .d
    Paint rectangle: "{0.97, 0.97, 0.97}", .a, .b, .c, .d
endproc

procedure heading: .x1, .x2, .y, .t$
    @area: .x1, .x2, .y - 0.18, .y, 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.42, "half", .t$
endproc

procedure box
    Colour: "Black"
    Line width: 1
    Solid line
    Draw inner box
endproc

procedure tick: .range, .n
    .x = .range / .n
    .p = 10 ^ floor (log10 (.x))
    .s = if .x / .p <= 1 then .p else if .x / .p <= 2 then 2 * .p else if .x / .p <= 5 then 5 * .p else 10 * .p fi fi fi
endproc

procedure figureTitle: .sub$
    Erase all
    Solid line
    Line width: 1
    @area: 0.6, 7.7, 0.02, 0.48, 0, 1, 0, 1
    Font size: 12
    @area: 0.6, 7.7, 0.02, 0.48, 0, 1, 0, 1
    Colour: "Black"
    Font size: 12
    Text: 0.5, "centre", 0.68, "half", "##Feature-Constrained Variation v2.1##"
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    .n$ = replace$ (originalName$, "_", "\_ ", 0)
    .n$ = replace$ (.n$, "%", "\% ", 0)
    .n$ = replace$ (.n$, "#", "\# ", 0)
    .n$ = replace$ (.n$, "^", "\^ ", 0)
    figName$ = .n$
    Text: 0.5, "centre", 0.20, "half", .n$ + " | " + .sub$
endproc

procedure drawWave: .x1, .x2, .y1, .y2, .snd, .dur, .c$
    @panel: .x1, .x2, .y1, .y2, 0, .dur, -1, 1
    selectObject: .snd
    Colour: .c$
    Draw: 0, .dur, 0, 0, "no", "Curve"
    @area: .x1, .x2, .y1, .y2, 0, .dur, -1, 1
    @box
    @tick: .dur, 5
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
endproc

procedure constraintFigure
    @figureTitle: title$ + " | " + modeName$# [mode] + " | " + stratName$# [strategy] + " | " + policyName$# [durPolicy]
    .dur = max (srcDur, firstDur)
    # ---- waveforms on one time scale
    .y1 = 0.78
    .y2 = 1.35
    @heading: 0.6, 3.85, .y1, "##Source##"
    @drawWave: 0.6, 3.85, .y1, .y2, base_id, .dur, "{0.50, 0.50, 0.50}"
    @heading: 4.45, 7.7, .y1, "##Result##" + if nOut > 1 then " 1 of " + string$ (nOut) else "" fi + ": " + statusName$# [outStatus# [1]]
    @drawWave: 4.45, 7.7, .y1, .y2, outSound [1], .dur, "{0.25, 0.45, 0.75}"

    # ---- constraints
    .y1 = 1.92
    .y2 = 3.32
    @heading: 0.6, 5.3, .y1, "##Constraints##: green = allowed range, bar = measured distance (1 = a typical change)"
    .max = 1.5
    for .g to 8
        if state# [.g] <= 2 and outD## [1, .g] <> undefined
            .max = max (.max, outD## [1, .g])
        endif
        if state# [.g] = 2
            .max = max (.max, aim# [.g] + tol# [.g])
        elsif state# [.g] = 1
            .max = max (.max, tol# [.g])
        endif
    endfor
    .max = min (4, .max * 1.1)
    @panel: 1.95, 4.75, .y1, .y2, 0, .max, 0.5, 8.5
    for .g to 8
        .y = 9 - .g
        if state# [.g] = 1
            Paint rectangle: "{0.80, 0.92, 0.80}", 0, min (.max, tol# [.g]), .y - 0.42, .y + 0.42
        elsif state# [.g] = 2
            .q = if strategy = 4 then pickAim# [1] else 1 fi
            Paint rectangle: "{0.80, 0.92, 0.80}", min (.max, max (0, aim# [.g] * .q - tol# [.g])), min (.max, aim# [.g] * .q + tol# [.g]), .y - 0.42, .y + 0.42
        endif
        .d = outD## [1, .g]
        if .d <> undefined
            .c$ = "{0.72, 0.72, 0.72}"
            if state# [.g] <= 2
                .c$ = if outV## [1, .g] = 0 then "{0.20, 0.50, 0.30}" else "{0.80, 0.25, 0.20}" fi
            endif
            Paint rectangle: .c$, 0, min (.max, max (.d, 0.004 * .max)), .y - 0.16, .y + 0.16
        endif
    endfor
    @box
    @tick: .max, 5
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Distance from the source"
    @area: 0.6, 1.95, .y1, .y2, 0, 1, 0.5, 8.5
    for .g to 8
        Colour: if state# [.g] = 1 then "{0.15, 0.35, 0.65}" else if state# [.g] = 2 then "{0.70, 0.35, 0.05}" else "{0.50, 0.50, 0.50}" fi fi
        Text: 0.96, "right", 9 - .g, "half", if state# [.g] <= 2 then "##" + stateName$# [state# [.g]] + "## " else "" fi + groupName$# [.g]
    endfor
    @area: 4.75, 5.4, .y1, .y2, 0, 1, 0.5, 8.5
    for .g to 8
        .d = outD## [1, .g]
        Colour: if state# [.g] <= 2 and outV## [1, .g] > 0 then "{0.80, 0.25, 0.20}" else "{0.25, 0.25, 0.35}" fi
        Text: 0.06, "left", 9 - .g, "half", if .d = undefined then "n/a" else fixed$ (.d, 2) + if state# [.g] <= 2 then if outV## [1, .g] = 0 then " ok" else " !" fi else "" fi fi
    endfor

    # ---- engines
    @heading: 5.75, 7.7, .y1, "##Transformation##: intensity"
    @panel: 6.45, 7.7, .y1, .y2, 0, 1, 0.5, nEng + 0.5
    for .k to nEng
        Paint rectangle: "{0.55, 0.40, 0.65}", 0, evX## [pick# [1], .k], nEng + 1 - .k - 0.3, nEng + 1 - .k + 0.3
    endfor
    @box
    Marks bottom every: 1, 0.5, "yes", "yes", "no"
    @area: 5.4, 6.45, .y1, .y2, 0, 1, 0.5, nEng + 0.5
    for .k to nEng
        Colour: if enabled# [.k] then "Black" else "{0.65, 0.65, 0.65}" fi
        Text: 0.95, "right", nEng + 1 - .k, "half", engName$# [.k]
    endfor

    # ---- contours over normalized time
    .y1 = 3.98
    .y2 = 4.78
    @contour: 0.6, 2.75, .y1, .y2, srcLevBins#, firstLev#, "##Level## (dB re maximum)", 0
    @contour: 3.08, 5.23, .y1, .y2, srcCenBins#, firstCen#, "##Spectral centre## (kHz)", 1
    @contour: 5.55, 7.7, .y1, .y2, srcPerBins#, firstPer#, "##Periodicity## (0-1)", 0
    @heading: 0.6, 7.7, .y2 + 0.42, "Contours in normalized time, absolute values: grey = source, blue = result. Morphology compares their shapes only."

    # ---- onsets
    .y1 = 5.52
    .y2 = 5.86
    @heading: 0.6, 7.7, .y1, "##Onsets## measured in the sounds, in real time: source above (" + string$ (srcOnsets) + "), result below (" + string$ (firstNOn) + ")"
    @panel: 0.6, 7.7, .y1, .y2, 0, .dur, 0, 2
    Line width: 1.5
    Colour: "{0.45, 0.45, 0.45}"
    for .i to srcOnsets
        Draw line: srcOnT# [.i], 1.12, srcOnT# [.i], 1.9
    endfor
    Colour: "{0.25, 0.45, 0.75}"
    for .i to firstNOn
        Draw line: firstOnT# [.i], 0.1, firstOnT# [.i], 0.88
    endfor
    Line width: 1
    Colour: "{0.75, 0.75, 0.75}"
    Draw line: 0, 1, .dur, 1
    @box
    @tick: .dur, 10
    Marks bottom every: 1, tick.s, "yes", "yes", "no"

    # ---- internal relations and search
    .y1 = 6.46
    .y2 = 7.66
    @heading: 0.6, 3.6, .y1, "##Relations## of 12 regions: dark = alike"
    @ssm: 0.6, 1.8, .y1, .y2, srcSsm##, "source"
    @ssm: 2.1, 3.3, .y1, .y2, firstSsm##, "result"
    @searchPanel: 3.95, 7.7, .y1, .y2

    # ---- variations
    .y = .y2 + 0.4
    if nOut > 1
        .y1 = .y + 0.22
        .y2 = .y1 + 0.95
        @variations: .y1, .y2
        .y = .y2 + 0.42
    endif

    # ---- summary
    .y1 = .y
    .y2 = .y1 + 0.56
    @summary: .y1, .y2
    @closeFigure: .y2
endproc

procedure closeFigure: .y
    Select outer viewport: 0, 8, 0, .y + 0.08
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endproc

procedure contour: .x1, .x2, .y1, .y2, .a#, .b#, .t$, .mel
    if .mel
        for .i to size (.a#)
            .a# [.i] = melToHertz (.a# [.i]) / 1000
            .b# [.i] = melToHertz (.b# [.i]) / 1000
        endfor
    endif
    .lo = min (min (.a#), min (.b#))
    .hi = max (max (.a#), max (.b#))
    .m = max (0.06 * (.hi - .lo), 0.02 * max (abs (.hi), 0.1))
    .lo -= .m
    .hi += .m
    .n = size (.a#)
    @heading: .x1, .x2, .y1, .t$
    @panel: .x1, .x2, .y1, .y2, 0, 1, .lo, .hi
    Line width: 2
    for .k to 2
        Colour: if .k = 1 then "{0.60, 0.60, 0.60}" else "{0.25, 0.45, 0.75}" fi
        for .i from 2 to .n
            if .k = 1
                Draw line: (.i - 1.5) / .n, .a# [.i - 1], (.i - 0.5) / .n, .a# [.i]
            else
                Draw line: (.i - 1.5) / .n, .b# [.i - 1], (.i - 0.5) / .n, .b# [.i]
            endif
        endfor
    endfor
    @box
    @tick: .hi - .lo, 3
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Marks bottom every: 1, 0.5, "yes", "yes", "no"
endproc

procedure ssm: .x1, .x2, .y1, .y2, .m##, .t$
    .n = numberOfRows (.m##)
    .max = 0
    for .i to .n
        .max = max (.max, max (row# (.m##, .i)))
    endfor
    @panel: .x1, .x2, .y1, .y2, 0, .n, 0, .n
    if .max > 0
        for .i to .n
            for .j to .n
                .v = .m## [.i, .j] / .max
                .c$ = "{" + fixed$ (0.15 + 0.82 * .v, 2) + ", " + fixed$ (0.25 + 0.72 * .v, 2) + ", " + fixed$ (0.50 + 0.47 * .v, 2) + "}"
                Paint rectangle: .c$, .i - 1, .i, .j - 1, .j
            endfor
        endfor
    endif
    @box
    Text bottom: "no", .t$
endproc

procedure searchPanel: .x1, .x2, .y1, .y2
    @heading: .x1, .x2, .y1, "##Search##: error of every candidate; green = feasible, ring = chosen, lines = new starts"
    .hi = 0
    for .i to nEval
        if evErr# [.i] < 900
            .hi = max (.hi, evErr# [.i])
        endif
    endfor
    .hi = max (0.2, .hi * 1.08)
    .n = max (2, nEval)
    @panel: .x1, .x2, .y1, .y2, 0.5, .n + 0.5, -0.06 * .hi, .hi
    Colour: "{0.75, 0.75, 0.80}"
    for .i from 2 to nEval
        if evRun# [.i] <> evRun# [.i - 1]
            Draw line: .i - 0.5, -0.06 * .hi, .i - 0.5, .hi
        endif
    endfor
    for .i to nEval
        .e = min (.hi, evErr# [.i])
        Paint circle (mm): if evFeas# [.i] then if evLow# [.i] then "{0.60, 0.80, 0.60}" else "{0.20, 0.60, 0.25}" fi else if evFull# [.i] then "{0.75, 0.35, 0.25}" else "{0.75, 0.70, 0.70}" fi fi, .i, .e, 0.8
    endfor
    Colour: "Black"
    for .i to nPick
        Draw circle (mm): pick# [.i], min (.hi, evErr# [pick# [.i]]), 1.7
    endfor
    @box
    @tick: .hi, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @tick: .n, 8
    Marks bottom every: 1, max (1, tick.s), "yes", "yes", "no"
    Text bottom: "yes", "Candidate"
endproc

procedure variations: .y1, .y2
    @heading: 0.6, 7.7, .y1, "##Variations##: distance from the source in every group; blue names = preserved, orange = transformed, grey = free"
    .max = 1.2
    for .i to nOut
        for .g to 8
            if outD## [.i, .g] <> undefined
                .max = max (.max, min (4, outD## [.i, .g]))
            endif
        endfor
    endfor
    .max = .max * 1.08
    @panel: 0.6, 7.7, .y1, .y2, 0.5, 8.5, 0, .max
    for .g to 8
        if state# [.g] = 1
            Paint rectangle: "{0.80, 0.92, 0.80}", .g - 0.45, .g + 0.45, 0, min (.max, tol# [.g])
        elsif state# [.g] = 2 and strategy <> 4
            Paint rectangle: "{0.80, 0.92, 0.80}", .g - 0.45, .g + 0.45, min (.max, max (0, aim# [.g] - tol# [.g])), min (.max, aim# [.g] + tol# [.g])
        endif
        .w = 0.8 / nOut
        for .i to nOut
            if outD## [.i, .g] <> undefined
                .f = if nOut = 1 then 0 else (.i - 1) / (nOut - 1) fi
                .x = .g - 0.4 + (.i - 1) * .w
                Paint rectangle: "{" + fixed$ (0.20 + 0.55 * .f, 2) + ", " + fixed$ (0.40 + 0.10 * .f, 2) + ", " + fixed$ (0.70 - 0.35 * .f, 2) + "}", .x + 0.1 * .w, .x + 0.9 * .w, 0, max (0.004 * .max, min (.max, outD## [.i, .g]))
            endif
        endfor
    endfor
    @box
    @tick: .max, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @area: 0.6, 7.7, .y2 + 0.02, .y2 + 0.2, 0.5, 8.5, 0, 1
    for .g to 8
        Colour: if state# [.g] = 1 then "{0.15, 0.35, 0.65}" else if state# [.g] = 2 then "{0.70, 0.35, 0.05}" else "{0.50, 0.50, 0.50}" fi fi
        Text: .g, "centre", 0.45, "half", groupName$# [.g]
    endfor
endproc

procedure summary: .y1, .y2
    @area: 0.6, 7.7, .y1, .y2, 0, 1, 0, 1
    Font size: 6
    Select inner viewport: 0.6, 7.7, .y1, .y2
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.01, "left", 0.78, "half", "##Result##  " + statusName$# [outStatus# [1]] + ";  duration " + fixed$ (firstDur, 2) + " s (source " + fixed$ (srcDur, 2) + ");  level " + fixed$ (outRaw## [1, 2], 1) + " dB (" + fixed$ (srcLevel, 1) + ");  spectral centre " + fixed$ (melToHertz (outRaw## [1, 3]), 0) + " Hz (" + fixed$ (melToHertz (srcCentroid), 0) + ");  onsets " + string$ (firstNOn) + " (" + string$ (srcOnsets) + ")"
    Text: 0.01, "left", 0.50, "half", "##Search##  " + string$ (nExplored) + " of at most " + string$ (budget) + " candidates;  " + string$ (nFeas) + " feasible;  " + string$ (max (evRun#)) + " starts;  " + string$ (nOut) + " output(s);  strength " + fixed$ (strength, 2) + ";  strictness " + fixed$ (strict, 2) + ";  seed " + seedLabel$
    .t$ = "##One unit##"
    for .g to 8
        if state# [.g] <= 2
            .t$ = .t$ + "  " + groupName$# [.g] + " " + fixed$ (unit# [.g], 2) + " " + groupUnit$# [.g] + ";"
        endif
    endfor
    Text: 0.01, "left", 0.22, "half", .t$
    Colour: "Black"
    Draw inner box
endproc

# ---- Global Distance: the six views of v1.6 --------------------------------

procedure legacyFigure
    @figureTitle: title$ + " | Global Distance - Original | target " + fixed$ (targetDistance, 2) + " +/- " + fixed$ (tolerance, 2) + " | result " + fixed$ (bestMse, 2)
    @heading: 0.6, 3.85, 0.78, "##Source##"
    @drawWave: 0.6, 3.85, 0.78, 1.38, base_id, srcDur, "{0.50, 0.50, 0.50}"
    @heading: 4.45, 7.7, 0.78, "##Result##, peak 0.95"
    @drawWave: 4.45, 7.7, 0.78, 1.38, finalSound, srcDur, "{0.25, 0.45, 0.75}"
    .top = min (5000, fs * 0.49)
    for .k to 2
        .x1 = if .k = 1 then 0.6 else 4.45 fi
        .x2 = if .k = 1 then 3.85 else 7.7 fi
        @heading: .x1, .x2, 1.95, if .k = 1 then "##Spectrogram of the source##" else "##Spectrogram of the result##" fi
        selectObject: if .k = 1 then base_id else finalSound fi
        .m = Convert to mono
        .s = noprogress To Spectrogram: 0.005, .top, 0.002, 20, "Gaussian"
        @area: .x1, .x2, 1.95, 2.95, 0, srcDur, 0, .top
        selectObject: .s
        Paint: 0, 0, 0, .top, 100, "yes", 50, 6, 0, "no"
        @area: .x1, .x2, 1.95, 2.95, 0, srcDur, 0, .top / 1000
        @box
        Marks left every: 1, 1, "yes", "yes", "no"
        Text left: "yes", "kHz"
        removeObject: .m, .s
    endfor
    # trace
    .y1 = 3.4
    .y2 = 4.5
    @heading: 0.6, 3.85, .y1, "##Stochastic search##: green = target band; not a descent curve"
    .hi = hiBound
    for .i to nEval
        if legHist# [.i] <> undefined
            .hi = max (.hi, legHist# [.i])
        endif
    endfor
    .hi = .hi * 1.08
    @panel: 0.6, 3.85, .y1, .y2, 0.5, nEval + 0.5, 0, .hi
    Paint rectangle: "{0.80, 0.92, 0.80}", 0.5, nEval + 0.5, max (0, loBound), hiBound
    Colour: "{0.75, 0.25, 0.25}"
    Line width: 1.5
    for .i from 2 to nEval
        if legHist# [.i] <> undefined and legHist# [.i - 1] <> undefined
            Draw line: .i - 1, legHist# [.i - 1], .i, legHist# [.i]
        endif
    endfor
    Line width: 1
    for .i to nEval
        if legHist# [.i] <> undefined
            Paint circle (mm): "{0.75, 0.25, 0.25}", .i, legHist# [.i], 0.9
        endif
    endfor
    Colour: "Black"
    Draw circle (mm): bestIter, bestMse, 1.8
    @box
    @tick: .hi, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @tick: nEval, 8
    Marks bottom every: 1, max (1, tick.s), "yes", "yes", "no"
    Text bottom: "yes", "Iteration"
    # terms
    @heading: 4.45, 7.7, .y1, "##Change of each descriptor## in standard deviations of the source"
    .hi = max (1, max (bestTerm#) * 1.08)
    @panel: 4.45, 7.7, .y1, .y2, 0.5, 19.5, 0, .hi
    for .k to 19
        .c$ = if .k <= 12 then "{0.25, 0.45, 0.75}" else if .k = 13 then "{0.55, 0.30, 0.70}" else if .k <= 17 then "{0.80, 0.55, 0.20}" else if .k = 18 then "{0.25, 0.60, 0.60}" else "{0.75, 0.25, 0.25}" fi fi fi fi
        Paint rectangle: .c$, .k - 0.38, .k + 0.38, 0, bestTerm# [.k]
    endfor
    @box
    @tick: .hi, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Marks bottom every: 1, 3, "yes", "yes", "no"
    Text bottom: "yes", "1-12 cepstrum, 13 periodicity, 14-17 bands, 18 centre, 19 energy flux"
    .y1 = 5.0
    .y2 = 5.5
    Font size: 6
    Select inner viewport: 0.6, 7.7, .y1, .y2
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.01, "left", 0.72, "half", "##Search##  distance " + fixed$ (bestMse, 3) + ", " + if converged then "inside" else "NOT inside" fi + " the target band;  iteration " + string$ (bestIter) + " of " + string$ (nEval) + ";  intensity " + fixed$ (bestInt, 2) + if pinned then " (maximum reached)" else "" fi + ";  seed " + seedLabel$
    Text: 0.01, "left", 0.28, "half", "##Output##  spectral centre " + fixed$ (melToHertz (legMean0# [18]), 0) + " -> " + fixed$ (melToHertz (bestMean# [18]), 0) + " Hz;  periodicity " + fixed$ (legMean0# [13], 2) + " -> " + fixed$ (bestMean# [13], 2) + ";  energy flux " + fixed$ (legMean0# [19], 2) + " -> " + fixed$ (bestMean# [19], 2) + " dB;  the metric does not see the order of the frames"
    Colour: "Black"
    Draw inner box
    @closeFigure: .y2
endproc
