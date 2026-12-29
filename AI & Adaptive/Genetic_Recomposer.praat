# ============================================================
# Praat AudioTools - Genetic_Recomposer.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version: 2.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Evolution of recompositions of a Sound, in two engines.
#   PARAMETRIC EVOLUTION (LEGACY) is v1.7: a genome is eight numbers that
#   control a random recombination of segments.
#   The STRUCTURAL ENGINE (new) evolves the musical structure itself: a genome
#   is a sequence of events, each one a fixed segment of the source with its
#   varispeed, gain, position, spacing and voice. Children are made of actual
#   stretches of their parents, so motifs can survive, vary, vanish and return,
#   and every result has a real family tree.
#   What the scores measure are properties of sound and structure. They say
#   nothing about musical value.
#
# Select one Sound (for your own segmentation: one Sound and one TextGrid).
# Entirely native Praat. The structural engine needs Praat 6.4 or newer.
#
# Where a control works:
#   Preset, Target duration, Random seed, Edit parameters: always
#   Population size, Generations: always; 0 = the preset (Legacy) or the
#     Processing quality (structural: 12 x 10, 20 x 20, 36 x 40)
#   Processing quality, Mutation strength, Structural preservation, Output
#     strategy, Output mode, Number of voices: structural engine only
#   Voice spread: structural engine with Output mode = Stereo
#   Processing quality changes only the search, never the final sound.
#
# Changelog v2.0 (2026) -- evolution of musical structures:
#   - LEGACY: the code of v1.7 is kept word for word inside this script (as is
#     its figure); two insertions only pass on numbers given by the user and
#     print notes. With the same input, values, seed and Praat version the
#     result is sample-identical to v1.7. The five old presets and Custom
#     still use it. Population size and Generations in the form now override
#     a preset (0 = as in v1.7); the other old form fields are in the window
#     of Edit parameters.
#   - ADDED Evolution mode: Structural, Multi-Objective, Novelty Search and
#     Interactive Evolution. They share one genome, one set of operators, one
#     measurement and one renderer, and differ in how survivors are chosen.
#   - ADDED stable segments (fixed, variable, acoustic events, TextGrid),
#     analysed once. Genomes refer to segments by number, never by object.
#   - ADDED structural genome with provenance: every event keeps its number,
#     its parent and the operator that changed it. All individuals are stored
#     and never overwritten.
#   - ADDED 17 mutation operators (local, motivic, acoustic, formal, one
#     between voices) and four crossovers (single point, multi-point, motif,
#     section) that cut both parents at the same musical time.
#     Mutation strength sets number and size of the changes; Structural
#     preservation sets their reach and protects the founders' motifs.
#   - ADDED varispeed as in 8-channel_speed_deviations.praat (Override
#     sampling frequency, then Resample with precision 50), always from the
#     original segment; speed 1 is not processed. No PSOLA, no pitch analysis.
#   - ADDED objectives: acoustic identity, contrast, recurrence, structural
#     diversity, density shape, rhythm of a species, survival of motifs,
#     relation of voices; plus hard limits against degenerate solutions
#     (one segment only, endless runs, A-B-A-B, copy of the source, mostly
#     silence, fragments too short), which rank below every valid genome.
#   - ADDED exact duration by repair (stretch silences, repeat a group of the
#     same voice, drop the end) instead of a new random sequence.
#   - ADDED up to 6 voices, stereo with equal-power panning (mono) or balance
#     (stereo), inherited positions and five trajectories.
#   - ADDED output strategies: Best Individual, Alternative Individuals,
#     Pareto Collection, Evolutionary Journey (real ancestors in one Sound),
#     Family Portrait, Ancestor and Descendants.
#   - ADDED ten presets, each checked against a control run: Structural
#     Evolution, Motif Survival, Memory and Recurrence, Rhythmic Speciation,
#     Order from Chaos, Dissolving Structure, Evolutionary Counterpoint,
#     Novelty Explorer, Evolutionary Journey, Interactive Selection.
#   - Efficiency: candidates are judged from their structure; only the 3, 5 or
#     8 finalists are rendered, and all of them are measured in the same way.
#     The Info window reports where the time goes.
#   - ADDED a figure for the structural engine and optional Tables (events,
#     history, lineage).
#   - NOT included: segmentation on several time scales at once, separate
#     crossfade per event (spacing and overlap are one signed value), aims for
#     large-scale form, spatial aims in the selection.
#
# Changelog v1.7 (2026) -- review-driven fixes; with the same seed the
# output is bit-identical to v1.6 except where a fix below applies:
#   - FIX (phase-cancelling stereo blinded the whole search): analysis
#     summed the channels to mono, so a stereo source with L = -R
#     (not silent: it passed the input-RMS check) gave a silent
#     reference and silent candidate mixes. Every candidate then scored
#     exactly w_spectral (both chunks "quiet" -> spectralSim 1, onset
#     0, regularity 0), e.g. 0.700 for all of Subtle Texture, every
#     generation, so selection had nothing to select on. Analysis now
#     decides once, from the input: if the channel mix keeps less than
#     10% of the strongest channel's RMS, the reference AND every
#     candidate are analysed on that strongest channel instead (same
#     rule as Causal Recomposer). Synthesis still keeps every channel.
#   - FIX (genome left its search space): with a narrow segment range
#     (e.g. Min 50 / Max 58 / strength 1 -> 48.5-59.74 ms) the
#     initial segMax draw got a reversed range and landed above
#     eff_max_seg_ms, and the v1.5 repair checked only the 10 ms gap,
#     never the ceiling, so such genomes stayed out of range in EVERY
#     generation (2-3 of 5 per generation measured) and could win.
#     segMin's upper bound is now min(initSegUpper, eff_max - 10),
#     so the gap always fits, and one repair procedure clamps all 8
#     genes to their bounds after initialization and after
#     crossover + mutation. For ordinary ranges every clamp is a no-op.
#   - FIX (short inputs crashed): To Intensity with a 100 Hz floor
#     needs at least 0.064 s, but the input check allowed 0.05 s
#     (0.050 and 0.055 s inputs failed). The minimum is now 0.07 s, the
#     shortest length verified to run (0.064 s is the hard limit).
#   - ADDED Random_seed (0 = unpredictable, as before). A positive seed
#     reproduces the WHOLE run: initial population, the per-generation
#     seeds, selection, crossover, mutation and the final render.
#   - VIZ FIX: the playback map drew the last (trimmed) part at its
#     untrimmed length, and Draw line does not clip, so the line ran
#     past the panel's right edge. It is now cut at the target length.
#   - Version line in this header corrected (said 1.5; form said 1.6).
#
# Changelog v1.6 (2026) -- visualization uniformity pass; no change to
# the GA, segmentation, synthesis or fitness evaluation:
#   - FIX: five caption/label collisions. Panels were stacked with
#     ~0.10 in of margin while carrying BOTH a Text top caption and a
#     Text bottom axis label, and Praat does not clip either to the
#     viewport. In v1.5: the GA Result panel's duration caption printed
#     on top of the Original panel's bottom border; "Time (s)" landed on
#     the "Evolution:" caption; "Generation" landed on the "Segment
#     pool" caption; "Output time (s)" landed on "Result spectrogram";
#     and the spectrogram's "Time (s)" was partly hidden behind the
#     summary strip. Every panel now gets 0.15 in of headroom above the
#     inner viewport when it carries a top caption and 0.30 in below it
#     when it carries a bottom label. Page height grows 8.00 -> 8.25 in.
#   - FIX: two bare percent signs. A bare % in Praat drawn text
#     italicizes the following character and prints nothing, so the
#     summary read "Reorder: 0" and "Silence: 8, 30-69 ms" instead of
#     "Reorder: 0\%" and "Silence: 8\%, 30-69 ms".
#   - FIX: the Sound name was drawn raw and Praat reads "_" as a
#     subscript marker, so "a_vox" printed as "a(sub v)ox". Escaped for
#     display only.
#   - FIX: drawing ended inside the summary strip, so Save as PNG and
#     Copy to clipboard exported that strip alone (2375 x 268 px)
#     rather than the page. Drawing now ends on the full page.
#   - Title block to the library standard: explicit inner viewport,
#     title y = 0.68 / subtitle y = 0.22, subtitle font 9 -> 7 and
#     colour {0.4, 0.4, 0.5} -> {0.35, 0.35, 0.50}.
#   - Half-width inner viewports 0.6/3.7 and 4.4/7.7 -> the standard
#     0.60/3.85 and 4.45/7.70.
#   - Fonts: the fitness and genome panels labelled their axes at 6
#     while every other panel used 7; the genome bar labels were at 5,
#     a size used nowhere else in the category. Now 7 and 6.
#   - Colours: three near-identical panel grounds ({0.97, 0.98, 0.97},
#     {0.98, 0.97, 0.97}, {0.98, 0.98, 0.96}) unified to
#     {0.97, 0.97, 0.97}; the two input-waveform greys ({0.6, 0.6, 0.6}
#     and {0.65, 0.65, 0.65}, both meaning "the input") unified to
#     {0.60, 0.60, 0.60}; reference diagonal to {0.80, 0.80, 0.80};
#     bar-label text {0.3, 0.3, 0.3} -> {0.25, 0.25, 0.35}. All tuples
#     rewritten to the 2-decimal convention. Hues otherwise unchanged,
#     pending the palette decision.
#
# Changelog v1.5 (2026) -- fourth review-driven correctness pass:
#   - FIX (spectral silence-gating was still gain-dependent): every
#     candidate is peak-normalized (Scale peak: 0.95) before its chunk
#     RMS values feed the refQuiet/candQuiet gate in
#     calculateFitnessFAST, but refMono (the source of refChunkRms#)
#     was never normalized to that same scale. A quiet-but-not-silent
#     input could then have every reference chunk classified "quiet"
#     while every (now peak-normalized) candidate chunk was classified
#     "active" -- collapsing spectralSim to 0 for the ENTIRE
#     population regardless of actual similarity. refMono is now
#     scaled to the same peak as candidates before any RMS, centroid,
#     or spread is measured from it (centroid/spread are amplitude-
#     invariant, so only the RMS-based gate is actually affected).
#   - FIX (Custom mode could hand Initialize Population a reversed
#     randomUniform range): the earlier validation only checked
#     min_seg_ms < max_seg_ms, but effect_strength scales min_seg_ms
#     DOWN and max_seg_ms UP by different factors, and every gene pair
#     in this genome needs a 10ms gap (segMax >= segMin + 10) to stay
#     repairable. A narrow Custom range could pass the raw min<max
#     check yet leave less than 10ms of room after scaling, handing
#     segMaxMs's randomUniform call a lower bound above its upper
#     bound. A new check on the EFFECTIVE (post-scaling) range now
#     catches this with a clear message before initialization runs.
#   - FIX (rare short-output path after iteration-cap padding): if the
#     hard iteration cap was hit, padding aimed exactly at
#     target_duration_s, but Concatenate with overlap then shortens
#     the whole assembly by safeXfade at the final join -- so the
#     result could still land safeXfade seconds short of target
#     AFTER concatenation, undetected by the existing "trim if too
#     long" check. The result's duration is now checked again after
#     concatenation and topped up with a plain (non-overlapping)
#     silence tail if still short, so target_duration_s is always met
#     exactly regardless of which path produced the shortfall.
#   - FIX (0.0005s exact-boundary gap): the per-segment micro-fade was
#     skipped only when .xfade < 0.0005s, while Concatenate with
#     overlap engaged only when .safeXfade > 0.0005s -- a crossfade of
#     EXACTLY 0.0005s fell into neither protection. The micro-fade
#     condition is now <= 0.0005s, so every value is covered by
#     exactly one of the two.
#
# Changelog v1.5 (2026) -- third review-driven correctness pass:
#   - FIX (mutation could re-break the min/max gene pairs crossover
#     had just repaired): each of the 8 genes mutates independently,
#     so e.g. silenceMin could mutate upward with silenceMax
#     untouched, landing back on min > max even though crossover's
#     repair step had just fixed it. A second repair now runs AFTER
#     mutation, immediately before the new generation replaces the
#     old one, and pushes the pair apart from whichever side has
#     room left within its own bound (not just the max side) so the
#     repair itself can't be pushed out of range.
#   - FIX (onset/regularity noise floor still depended on the
#     original recording's gain): using the candidate's own intensity
#     MINIMUM as a +3dB floor failed whenever the candidate itself
#     contained inserted digital silence (one of the genome's own
#     genes) -- the minimum IS near-silence, so the floor barely
#     filtered anything and onset counting could reward silence-and-
#     repeat patterns instead of real fragmentation. Both the onset
#     floor and the regularity floor are now relative to the
#     CANDIDATE's own intensity MAXIMUM (max - 55 dB / max - 60 dB),
#     computed once per candidate -- gain-invariant regardless of the
#     original recording's level, and no longer confused by the
#     candidate's own silence gene.
#   - FIX (spectral trajectory undefined on silent chunks): a chunk
#     that lands entirely in silence (either from the input's own
#     content, or a candidate's inserted silence gene) has an
#     undefined/degenerate centroid and spread, which could pollute
#     spectralSim (and the fitness comparisons built on it) with a
#     meaningless number. Each chunk pair is now RMS-gated: both
#     sides quiet -> counted as a good match (distance 0); only one
#     side quiet -> counted as a full mismatch (distance 1); both
#     active -> centroid/spread distance as before.
#   - REMOVED Fitness_stride from the form: it no longer had any
#     effect after the cheap/full split was removed in v1.4, but
#     stayed visible under "Quality / Speed" where a user would
#     reasonably expect changing it to do something. It's gone
#     entirely rather than renamed, since a misleading control is
#     worse than a slightly less compatible settings file.
#   - FIX (missing fade-in / threshold mismatch): a final fade-out
#     was added in v1.4 for the exact-duration trim point, but
#     nothing protected the very START of the output -- when
#     crossfade is active, Concatenate with overlap smooths INTERNAL
#     joins but not the leading edge of the first segment, so a
#     waveform-cycle discontinuity at t=0 could still click. A
#     matching final fade-in is now applied alongside the fade-out.
#     Separately, the per-segment micro-fade was skipped whenever
#     .xfade < 0.0005 s while overlap-concatenation required
#     .safeXfade > 0.001 s to engage -- crossfades between roughly
#     0.5-1 ms fell in neither protection. Both thresholds are now
#     the same value.
#   - FIX (iteration cap could silently return short output): if the
#     v1.4 hard iteration cap in synthesizeCandidate is ever actually
#     hit, the candidate is now padded with trailing silence up to
#     the target duration (so downstream trimming/fitness code still
#     sees the expected length), and the run prints a one-line
#     summary warning at the end if this happened for any candidate,
#     instead of staying silent about a short result.
#   - DOC: v1.4's per-generation shared seed makes within-generation
#     comparisons fair, but best-ever is still compared ACROSS
#     generations that each used a different seed, so the winning
#     genome is best described as a winning genome+seed realization
#     found during the search, not a genome verified stable across
#     random draws. No multi-seed re-evaluation is added (would
#     multiply per-candidate cost); documented here as a known,
#     intentional scope limit rather than a bug.
#
# Changelog v1.4 (2026) -- review-driven correctness pass:
#   - FIX (selection bias): "cheap" generations scored onset and
#     regularity as a constant 0.5 for the whole population, so
#     tournament selection was driven ENTIRELY by spectralSim --
#     100% spectral ranking on generations meant to optimize 70-80%
#     onset/regularity presets (Glitch, Extreme Fragmentation,
#     Rhythmic Loops). Every generation now computes full fitness.
#     every generation now computes full fitness. At default
#     population/generation sizes this is at most ~225 candidate
#     evaluations (Extreme preset) -- affordable, and the only way to
#     guarantee selection actually optimizes what each preset
#     declares.
#   - FIX (possible infinite loop): if every pool segment is shorter
#     than 2*crossfade + 2ms, Phase 2's synthesis loop could never
#     advance .currentTime and would spin forever. The pool is now
#     checked for at least one segment long enough to carry the
#     genome's crossfade; if none exists, the crossfade used for that
#     candidate is reduced to fit the pool instead of hanging. A hard
#     iteration cap is also added as a last-resort safety net.
#   - FIX (unstable random realization): every candidate synthesis
#     used a unique seed (base + running counter), so two genomes
#     were never compared under the same random draw, and the elite
#     genome carried forward to the next generation was NOT
#     re-synthesized with its own winning seed during evolution (only
#     at final render) -- fitness was effectively measuring
#     genome + a fresh lucky realization each time. All individuals
#     within one generation now share one per-generation seed, so
#     within-generation comparisons are apples-to-apples; seeds still
#     vary across generations so the search doesn't get stuck on one
#     realization.
#   - FIX (regularity ACF wasn't normalized): num/den used only the
#     lag-0 signal's energy in the denominator, so the "correlation"
#     could exceed 1 (silently clipped) and different envelopes could
#     tie at the clipped ceiling. Now a proper Pearson-style
#     normalization (sqrt of the product of BOTH sides' energy) is
#     used, so it is bounded in [-1, 1] before clipping to [0, 1].
#     Candidate lags are now derived from THIS genome's own typical
#     segment duration (as documented) instead of one fixed list that
#     ignored segMin/segMax entirely.
#   - FIX (silence floor for regularity floored relative to the
#     INPUT's own minimum, which is near -300 dB for near-silent
#     inputs, defeating the floor entirely): floor is now relative to
#     the intensity RANGE (max - 60 dB), not an offset from the
#     minimum.
#   - FIX (click at the very end of trimmed output): the exact-length
#     trim can land mid-segment/mid-waveform-cycle; a short fade-out
#     is now applied AFTER the final trim, not just at the original
#     (now possibly discarded) segment edge.
#   - FIX (onset threshold depended on input gain, not candidate
#     gain): every candidate is peak-normalized (Scale peak: 0.95),
#     but the onset noise floor came from the ORIGINAL input's
#     intensity minimum -- a quiet input made the floor essentially
#     -300 dB and filtered nothing. The floor is now computed from
#     the CANDIDATE's own intensity minimum.
#   - FIX (onset saturation same for every preset): 8 onsets/sec
#     saturated .onsetScore to 1.0 regardless of preset, so
#     Extreme Fragmentation (80% onset weight, 10-80ms segments)
#     could not discriminate among its own high-onset population.
#     The saturation point now scales with the preset's onset weight
#     (higher w_onset -> higher bar to clear 1.0).
#   - FIX (spectralSim barely discriminated within one input):
#     a single whole-file centroid/spread comparison changes very
#     little when segments of the SAME input are merely reordered.
#     spectralSim now compares short-window (chunked) centroid/spread
#     TRAJECTORIES against the input's own trajectory, which is
#     sensitive to how the material was actually recombined in time.
#   - FIX (reorderProb=0 was not sequential): the "sequential-ish"
#     branch always jumped +/-30% of the pool regardless of
#     reorderProb, so reorderProb=0 was already a fairly wide local
#     random walk, not near-original order. The local jump range is
#     now scaled BY reorderProb itself (0 -> next segment exactly,
#     approaching the old wide walk as reorderProb -> 1).
#   - ADDED uniform crossover: evolvePopulation used to clone one
#     tournament-selected parent's genome wholesale before mutation
#     (mutation-only search, no recombination of two parents). Each
#     of the 8 genes is now drawn independently from one of two
#     tournament-selected parents before mutation is applied.
#   - ADDED input/parameter validation: Effect_strength, segment
#     range ordering, Max_silence_prob range, crossfade-vs-segment-
#     range consistency, minimum usable input duration, and
#     population/generation sanity are all checked up front with a
#     clear exitScript message instead of failing deep inside the GA.
#   - FIX (double-fade at crossfaded joins): the 2ms per-segment edge
#     fade is now skipped when the genome's crossfade is actually
#     going to be used for that join (Concatenate with overlap
#     already fades both sides); it still applies when crossfade is
#     effectively off, so raw butt-joints don't click.
#   - DOC: seed and preset weights are printed to the Info window
#     regardless of whether visualization is drawn (previously only
#     shown in the visualization summary strip).
#
# Changelog v1.3 (2026):
#   - FIX: output duration. Concatenate-with-overlap shortens the
#     result by (nParts - 1) * crossfade, but .currentTime ignored
#     the overlap, so glitch presets (hundreds of parts) came out
#     SECONDS short of target. Accounting is now overlap-aware and
#     deliberately conservative (never under-builds; trim handles
#     the small overshoot).
#   - FIX: true reproducibility of the best-ever candidate. The
#     synthesis is stochastic, so re-rendering the best GENOME gave
#     a different random phenotype than the one that actually won.
#     Every synthesis is now seeded (base seed + counter); the
#     winning candidate's seed is snapshotted with its genome, and
#     the final render re-seeds with it -- the output IS the
#     best-ever candidate, sample for sample.
#   - FIX: cheap/expensive fitness scores were compared in the same
#     best-ever ledger (cheap scores pad onset/regularity with a
#     neutral 0.5). Best-ever now only updates on full-fitness
#     generations, and the LAST generation is always full-fitness.
#     Elitism guards against injecting the zero genome before the
#     first full-fitness generation.
#   - FIX: one tiny part in the pool capped safeXfade for the WHOLE
#     concatenation (clicks everywhere). Minimum part duration now
#     covers 2x the genome crossfade, for silences too.
#   - FIX: envelope-regularity ACF was dominated by -300 dB silent
#     frames (deviations of ~250 dB drown the musical envelope);
#     values are now floored at refIntMin - 10 dB before the ACF.
#   - FIX: population init could call randomUniform with a reversed
#     range when min_seg_ms > 0.4 * max_seg_ms.
#   - VIZ: stale "v1.1" title corrected; seed reported in summary.
#
# Changelog v1.2 (2026):
#   - FIX: Best-ever tracking used to store genome INDEX only, which
#     aliased to a different genome after evolution. Now snapshots
#     all 8 parameter values so the final render reproduces the true
#     best-ever candidate, not whatever sits at that slot last.
#   - FIX: Fitness function was dominated by a near-constant term
#     (sd/rms ratio is always ~1 for any audio; mean/rms is always
#     ~0 for AC-coupled audio) plus a voiced-frame term that
#     penalised exactly the aesthetics most presets aimed for
#     (glitch, fragmentation). Replaced with three measurable
#     quantities — onset density, spectral similarity to input,
#     envelope regularity — combined with preset-specific weights.
#   - FIX: Added elitism. The best-ever genome is forced into the
#     next generation, preventing loss through tournament selection.
#   - VIZ: Added segmentation panel showing input waveform with
#     segment boundaries as ticks, plus a playback-order strip
#     showing which original-time each output chunk came from.
#   - VIZ: Fitness curve now shows min/mean/max per generation,
#     not just the best, so population convergence is visible.
#   - DOC: Preset-to-fitness-weight mapping documented inline.
# ============================================================

if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object (and, for your own segmentation, one TextGrid with it)."
endif

inputSound = selected("Sound")
soundName$ = selected$("Sound")
inputGrid = 0
if numberOfSelected ("TextGrid") = 1
    inputGrid = selected ("TextGrid")
endif

form Genetic Recomposer v2.0
    optionmenu Preset: 7
        option Custom
        option Subtle Texture
        option Granular Shimmer
        option Glitch / Stutter
        option Extreme Fragmentation
        option Rhythmic Loops
        option Structural Evolution
        option Motif Survival
        option Memory and Recurrence
        option Rhythmic Speciation
        option Order from Chaos
        option Dissolving Structure
        option Evolutionary Counterpoint
        option Novelty Explorer
        option Evolutionary Journey
        option Interactive Selection
    optionmenu Evolution_mode: 1
        option From preset
        option Parametric Evolution (Legacy)
        option Structural Evolution
        option Multi-Objective Evolution
        option Novelty Search
        option Interactive Evolution
    optionmenu Processing_quality: 2
        option Fast Exploration
        option Balanced
        option Full Search
    positive Target_duration_s 8.0
    integer Population_size_(0_=_auto) 0
    integer Generations_(0_=_auto) 0
    real Mutation_strength_(-1_=_preset) -1
    real Structural_preservation_(-1_=_preset) -1
    optionmenu Output_strategy: 1
        option From preset
        option Best Individual
        option Alternative Individuals
        option Pareto Collection
        option Evolutionary Journey
        option Family Portrait
        option Ancestor and Descendants
    optionmenu Output_mode: 1
        option Preserve Source Channels
        option Stereo
    integer Number_of_voices_(0_=_preset) 0
    real Voice_spread_(0-1) 0.7
    integer Random_seed 0
    boolean Edit_parameters 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

formMode = evolution_mode
formPop = population_size
formGen = generations
formStrength = mutation_strength
formPreserve = structural_preservation
formOut = output_strategy
formVoices = number_of_voices

legacyEdited = 0
@allPresetValues
@formOverPreset
if edit_parameters
    @editWindow
endif
# --- PARAMETERS ARE FINAL ---

if mode = 1

###############################################################################
###############################################################################
# PARAMETRIC EVOLUTION (LEGACY): the code of v1.7, unchanged. Its form fields
# are now set by the procedures at the end of this file.
###############################################################################
###############################################################################


###############################################################################
# APPLY PRESET
#
# Each preset also specifies how the GA's fitness should weight the three
# measurable quantities:
#   w_onset    — reward outputs with high onset density (sharp intensity
#                jumps per second). Good for glitch/fragmentation aesthetics.
#   w_spectral — reward outputs whose spectrum resembles the input's. Good
#                for subtle/coherent aesthetics.
#   w_regular  — reward outputs with high envelope autocorrelation (i.e.,
#                repeating rhythmic patterns). Good for loop aesthetics.
# The weights sum to 1 and drive what the GA actually selects for.
###############################################################################

if preset = 2
    # SubtleTexture: gentle, keep the input's spectral character.
    effect_strength = 3
    pop_size = 8
    generations = 8
    max_crossfade_ms = 8
    max_silence_prob = 0.15
    presetName$ = "SubtleTexture"
    w_onset = 0.10
    w_spectral = 0.70
    w_regular = 0.20
elsif preset = 3
    # GranularShimmer: spectral activity + some onset structure.
    effect_strength = 5
    pop_size = 12
    generations = 12
    max_crossfade_ms = 12
    max_silence_prob = 0.20
    presetName$ = "GranularShimmer"
    w_onset = 0.35
    w_spectral = 0.40
    w_regular = 0.25
elsif preset = 4
    # GlitchStutter: maximum onset density, minimal coherence constraint.
    effect_strength = 8
    pop_size = 10
    generations = 10
    max_crossfade_ms = 3
    max_silence_prob = 0.45
    presetName$ = "GlitchStutter"
    w_onset = 0.70
    w_spectral = 0.10
    w_regular = 0.20
elsif preset = 5
    # ExtremeFrag: all-in on fragmentation.
    effect_strength = 10
    min_seg_ms = 10
    max_seg_ms = 80
    pop_size = 15
    generations = 15
    max_crossfade_ms = 2
    max_silence_prob = 0.50
    presetName$ = "ExtremeFrag"
    w_onset = 0.80
    w_spectral = 0.05
    w_regular = 0.15
elsif preset = 6
    # RhythmicLoops: strong repetition, moderate onsets.
    effect_strength = 6
    min_seg_ms = 50
    max_seg_ms = 250
    pop_size = 12
    generations = 12
    max_crossfade_ms = 8
    max_silence_prob = 0.10
    presetName$ = "RhythmicLoops"
    w_onset = 0.25
    w_spectral = 0.25
    w_regular = 0.50
else
    presetName$ = "Custom"
    w_onset = 0.34
    w_spectral = 0.33
    w_regular = 0.33
endif

# v2.0: numbers given in the new form or in the edit window
pop_size = legacyPop
generations = legacyGen
if legacyEdited
    effect_strength = editStrength
    min_seg_ms = editMin
    max_seg_ms = editMax
    max_crossfade_ms = editFade
    max_silence_prob = editSilence
endif

###############################################################################
# v1.4: VALIDATION -- catch bad parameter combinations here, with a clear
# message, instead of failing deep inside the GA loop or the synthesis loop.
###############################################################################

if effect_strength < 1 or effect_strength > 10
    exitScript: "Effect_strength must be between 1 and 10 (got ", effect_strength, ")."
endif
if min_seg_ms >= max_seg_ms
    exitScript: "Min_seg_ms (", min_seg_ms, ") must be less than Max_seg_ms (", max_seg_ms, ")."
endif
if max_silence_prob < 0 or max_silence_prob > 1
    exitScript: "Max_silence_prob must be between 0 and 1 (got ", max_silence_prob, ")."
endif
if pop_size < 2
    exitScript: "Pop_size must be at least 2 (got ", pop_size, ")."
endif
if generations < 1
    exitScript: "Generations must be at least 1 (got ", generations, ")."
endif
if target_duration_s < 0.2
    exitScript: "Target_duration_s is too short to be usable (got ", target_duration_s, " s)."
endif
if random_seed < 0
    exitScript: "Random_seed must be 0 (unpredictable) or a positive integer (got ", random_seed, ")."
endif

###############################################################################
# SETUP
###############################################################################

clearinfo
writeInfoLine: "=== GA Segment Recomposer v1.7 ==="
if note$ <> ""
    appendInfo: note$
endif
appendInfoLine: "Input: ", soundName$
appendInfoLine: "Target duration: ", target_duration_s, " s"
appendInfoLine: "Preset: ", presetName$
appendInfoLine: "Effect strength: ", effect_strength, "/10"
appendInfoLine: "Fitness weights: onset=", fixed$(w_onset, 2),
    ... " spectral=", fixed$(w_spectral, 2),
    ... " regular=", fixed$(w_regular, 2)
appendInfoLine: ""

selectObject: inputSound
inputDuration = Get total duration
inputSampleRate = Get sampling frequency
inputChannels = Get number of channels

# v1.4: an input too short to hold even one minimal segment, or one
# that is entirely (near-)silent, would produce an unusable segment
# pool and/or undefined spectral reference features -- catch both
# before any GA work starts.
# v1.7: To Intensity with a 100 Hz floor (used on the input and on
# every candidate) needs at least 6.4 / 100 = 0.064 s; 0.05 s inputs
# used to pass this check and then fail. 0.07 s is the shortest length
# verified to run, so no input that worked in v1.6 is now refused.
if inputDuration < 0.07
    exitScript: "Input sound is too short to analyse (", fixed$(inputDuration, 3),
        ... " s; at least 0.07 s is needed)."
endif
inputRms = Get root-mean-square: 0, 0
if inputRms < 1e-6
    exitScript: "Input sound appears to be silent (RMS ~ 0); there is no material to recompose."
endif

appendInfoLine: "Original duration: ", fixed$(inputDuration, 2), " s"
appendInfoLine: "Sample rate: ", inputSampleRate, " Hz"
appendInfoLine: ""

###############################################################################
# COMPUTE REFERENCE FEATURES OF INPUT (once, reused for fitness)
#
# spectralSim fitness component compares a candidate's spectral centroid
# and spread to the INPUT's. We compute the input's reference values
# here, once, rather than per-fitness-call.
###############################################################################

# v1.7: choose the ANALYSIS channel once, from the input. Summing to
# mono is kept whenever it is safe; if the channel mix cancels (keeps
# less than 10% of the strongest channel's RMS, e.g. L = -R), the
# reference and every candidate are analysed on the strongest channel
# instead. Candidates are recombinations of the same channels, so one
# decision made here is valid for all of them. analysisChannel = 0
# means "channel mix" (the v1.6 behaviour).
analysisChannel = 0
analysisDesc$ = "channel mix"
if inputChannels > 1
    strongestCh = 1
    strongestRms = -1
    for .ch to inputChannels
        selectObject: inputSound
        .tmpCh = Extract one channel: .ch
        .tmpRms = Get root-mean-square: 0, 0
        if .tmpRms > strongestRms
            strongestRms = .tmpRms
            strongestCh = .ch
        endif
        removeObject: .tmpCh
    endfor
    selectObject: inputSound
    .tmpMix = Convert to mono
    mixRms = Get root-mean-square: 0, 0
    removeObject: .tmpMix
    if strongestRms > 0 and mixRms < 0.1 * strongestRms
        analysisChannel = strongestCh
        if mixRms > 1e-6 * strongestRms
            mixLoss$ = fixed$(20 * log10(mixRms / strongestRms), 1) + " dB"
        else
            mixLoss$ = "below -120 dB"
        endif
        analysisDesc$ = "channel " + string$(strongestCh) + " (channel mix cancels: "
            ... + mixLoss$ + " re strongest channel)"
    endif
endif

selectObject: inputSound
inputForRefFeats = Copy: "input_feats_tmp"
if analysisChannel > 0
    refMono = Extract one channel: analysisChannel
    removeObject: inputForRefFeats
elsif inputChannels > 1
    refMono = Convert to mono
    removeObject: inputForRefFeats
else
    refMono = inputForRefFeats
endif

# v1.5: every candidate is peak-normalized (Scale peak: 0.95) before
# its chunk RMS values are computed in calculateFitnessFAST, but
# refMono previously was NOT -- so chunkSilenceRms (an absolute
# threshold) compared the reference and the candidate on two
# different gain scales. A quiet-but-not-silent input could then have
# every refChunk classified "quiet" while every (now-normalized)
# candidate chunk was classified "active", collapsing spectralSim to
# 0 for the whole population regardless of actual similarity.
# Normalizing refMono here, before any RMS/centroid/spread is
# measured from it, puts both sides on the same scale. Centroid and
# spread are amplitude-invariant so this doesn't affect them; it only
# fixes the RMS-based quiet/active gate.
selectObject: refMono
Scale peak: 0.95

selectObject: refMono
refSpec = To Spectrum: "yes"
refCentroid = Get centre of gravity: 2
refSpread = Get standard deviation: 2
removeObject: refSpec

# Reference intensity envelope for onset-density scaling
selectObject: refMono
refIntensity = To Intensity: 100, 0, "yes"
refIntMean = Get mean: 0, 0, "dB"
refIntMin = Get minimum: 0, 0, "Parabolic"
refIntMax = Get maximum: 0, 0, "Parabolic"
removeObject: refIntensity

# v1.4: a single whole-file centroid/spread barely moves when segments
# of the SAME input are merely reordered, so spectralSim could not
# discriminate much between candidates. We additionally record a
# short-window centroid/spread TRAJECTORY across the input (nChunks
# equal windows) so the fitness function can compare how the
# recombination changed the spectral shape over time, not just its
# whole-file average.
#
# v1.5: a chunk that is itself (near-)silent has an undefined or
# meaningless centroid/spread, so its RMS is also recorded here --
# the fitness function gates on it before trusting the spectral
# numbers for that chunk (see calculateFitnessFAST).
chunkSilenceRms = 0.001
nSpecChunks = 6
refChunkCentroid# = zero#(nSpecChunks)
refChunkSpread# = zero#(nSpecChunks)
refChunkRms# = zero#(nSpecChunks)
chunkDur = inputDuration / nSpecChunks
for .c to nSpecChunks
    .t1 = (.c - 1) * chunkDur
    .t2 = .t1 + chunkDur
    selectObject: refMono
    Extract part: .t1, .t2, "rectangular", 1, "no"
    .chunkSnd = selected("Sound")
    refChunkRms#[.c] = Get root-mean-square: 0, 0
    .chunkSpec = To Spectrum: "yes"
    refChunkCentroid#[.c] = Get centre of gravity: 2
    refChunkSpread#[.c] = Get standard deviation: 2
    removeObject: .chunkSnd, .chunkSpec
endfor

removeObject: refMono

appendInfoLine: "Analysis signal: ", analysisDesc$, " (synthesis keeps all ", inputChannels, " channel(s))"
appendInfoLine: "Input reference features:"
appendInfoLine: "  Spectral centroid: ", fixed$(refCentroid, 1), " Hz"
appendInfoLine: "  Spectral spread: ", fixed$(refSpread, 1), " Hz"
appendInfoLine: "  Intensity: mean=", fixed$(refIntMean, 1),
    ... " min=", fixed$(refIntMin, 1), " max=", fixed$(refIntMax, 1), " dB"
appendInfoLine: ""

###############################################################################
# EFFECT STRENGTH SCALING
###############################################################################

strength_factor = effect_strength / 10.0

eff_min_seg_ms = min_seg_ms * (1 - strength_factor * 0.3)
eff_max_seg_ms = max_seg_ms * (1 + strength_factor * 0.3)
eff_max_crossfade_ms = max_crossfade_ms * (1 + strength_factor * 0.5)
eff_silence_prob = max_silence_prob * strength_factor

min_silence_ms = 5
max_silence_ms = 80

# v1.4: onset saturation used to be a flat 8 onsets/sec for every
# preset, so a preset that leans HEAVILY on onset density (Extreme
# Fragmentation, w_onset=0.80) had its whole population clip to 1.0
# and lose all discrimination among its own high-onset candidates.
# The saturation bar now rises with how much the preset actually
# weights onset density.
onsetSatRate = 8 + 32 * w_onset

# v1.5: min_seg_ms < max_seg_ms (checked earlier) is not sufficient --
# the GA requires a genome-level gap of at least 10ms between the
# segMin/segMax genes (see the repair steps in evolvePopulation), but
# effect_strength scales min_seg_ms DOWN and max_seg_ms UP by
# DIFFERENT factors, so a narrow Custom range that passed the earlier
# check (e.g. min=97, max=104 after scaling) can still be too narrow
# for that gap. Without this check, Initialize Population's
# randomUniform calls for segMaxMs could receive a lower bound
# greater than its upper bound.
if eff_max_seg_ms - eff_min_seg_ms < 10
    exitScript: "Min_seg_ms/Max_seg_ms are too close together for the current ",
        ... "Effect_strength: after scaling they become ",
        ... fixed$(eff_min_seg_ms, 1), " - ", fixed$(eff_max_seg_ms, 1),
        ... " ms, which leaves less than the required 10 ms gap between ",
        ... "them. Widen Min_seg_ms/Max_seg_ms or lower Effect_strength."
endif

appendInfoLine: "Effective parameters:"
appendInfoLine: "  Segment range: ", fixed$(eff_min_seg_ms, 1), " - ", fixed$(eff_max_seg_ms, 1), " ms"
appendInfoLine: "  Crossfade: 0 - ", fixed$(eff_max_crossfade_ms, 1), " ms"
appendInfoLine: "  Silence prob: 0 - ", fixed$(eff_silence_prob, 3)
appendInfoLine: ""

# v1.4: if the max crossfade can't fit inside even the shortest
# effective segment (crossfade needs roughly half the segment on
# each side), warn rather than let every candidate silently discard
# nearly its whole pool in synthesizeCandidate's minSegDur check.
if eff_max_crossfade_ms * 2 > eff_min_seg_ms
    appendInfoLine: "  NOTE: Max_crossfade_ms is large relative to the segment range;"
    appendInfoLine: "        synthesizeCandidate will shrink crossfade per-candidate as needed"
    appendInfoLine: "        (see v1.4 fix) rather than stall."
    appendInfoLine: ""
endif

###############################################################################
# INITIALIZE POPULATION
###############################################################################

# v1.7: one seed reproduces the whole run. Every random draw from here
# on (initial population, gaBaseSeed, and through it the per-generation
# synthesis seeds, selection, crossover and mutation) follows from it.
if random_seed > 0
    random_initializeWithSeedUnsafelyButPredictably (random_seed)
    seedLabel$ = string$(random_seed)
else
    seedLabel$ = "unpredictable"
endif
appendInfoLine: "Random seed: ", seedLabel$

appendInfoLine: "Initializing population (", pop_size, " individuals)..."

# v1.3: guard against a reversed randomUniform range when
# eff_min_seg_ms > 0.4 * eff_max_seg_ms (e.g. min 100, max 200).
initSegUpper = max(eff_min_seg_ms + 5, eff_max_seg_ms * 0.4)
# v1.7: segMin may never sit closer than 10 ms below eff_max_seg_ms,
# or segMax (>= segMin + 10) is forced above its own ceiling. For
# ordinary ranges initSegUpper is already far below this and nothing
# changes; validation guarantees eff_max - 10 >= eff_min.
segMinUpper = min(initSegUpper, eff_max_seg_ms - 10)

for ind to pop_size
    segMinMs_'ind' = randomUniform(eff_min_seg_ms, segMinUpper)
    segMaxMs_'ind' = randomUniform(max(segMinMs_'ind' + 10, eff_max_seg_ms * 0.6), eff_max_seg_ms)
    segBias_'ind' = randomUniform(-0.8, 0.8)
    reorderProb_'ind' = randomUniform(0, 1)
    crossfadeMs_'ind' = randomUniform(0, eff_max_crossfade_ms)
    silenceProb_'ind' = randomUniform(0, eff_silence_prob)
    silenceMin_'ind' = randomUniform(min_silence_ms, max_silence_ms * 0.5)
    silenceMax_'ind' = randomUniform(max(silenceMin_'ind' + 5, max_silence_ms * 0.5), max_silence_ms)
    @repairGenome: ind
endfor

###############################################################################
# EVOLUTION
###############################################################################

appendInfoLine: "Evolving over ", generations, " generations..."
appendInfoLine: ""

fitnessHistMax# = zero#(generations)
fitnessHistMean# = zero#(generations)
fitnessHistMin# = zero#(generations)
bestFitness = -100000

# v1.4: seeded synthesis for true reproducibility, as in v1.3, but
# now one seed is shared by every individual IN A GENERATION rather
# than a fresh seed per synthesis call. v1.3 gave every candidate a
# unique seed, so fitness measured "genome + a fresh lucky random
# realization" rather than the genome alone -- two genomes were never
# actually compared under the same random draw, and even the elite
# genome got re-synthesized with a NEW seed every generation (only
# the final render used its snapshotted winning seed). Sharing one
# seed per generation makes within-generation tournament comparisons
# apples-to-apples; seeds still change across generations so the
# search isn't stuck on one realization forever.
gaBaseSeed = randomInteger(1, 1000000000)
bestGenomeSeed = 0
bestEverSet = 0
# v1.5: counts how many candidates ever hit synthesizeCandidate's
# hard iteration cap and had to be padded with trailing silence.
# Reported once at the end of the run (see "Complete" section) rather
# than per-candidate, to avoid spamming the Info window.
iterCapHitCount = 0

# Snapshot of the best genome's parameter VALUES (not index), so the
# final render reproduces the true best-ever candidate. Previous
# versions stored only the index, which aliased to a different genome
# after evolution.
bestGenomeSegMin = 0
bestGenomeSegMax = 0
bestGenomeBias = 0
bestGenomeReorder = 0
bestGenomeXfade = 0
bestGenomeSilProb = 0
bestGenomeSilMin = 0
bestGenomeSilMax = 0

for gen to generations
    appendInfoLine: "Generation ", gen, "/", generations, "..."

    selectObject: inputSound

    # v1.4: cheap/full fitness split removed entirely -- every
    # generation now computes full fitness (see changelog). This is
    # the only way selection reliably optimizes what a preset's
    # weights actually declare, rather than defaulting to pure
    # spectral-similarity ranking whenever a "cheap" generation hit.
    genSeed = gaBaseSeed + gen

    for ind to pop_size
        candSeed_'ind' = genSeed
        random_initializeWithSeedUnsafelyButPredictably: candSeed_'ind'

        @synthesizeCandidate: ind
        candidateSound = synthesizeCandidate.result

        typicalSegDurS = (segMinMs_'ind' + segMaxMs_'ind') / 2 / 1000
        @calculateFitnessFAST: candidateSound, 1, typicalSegDurS
        fitness_'ind' = calculateFitnessFAST.score

        selectObject: candidateSound
        nocheck Remove
    endfor

    # Per-generation min/mean/max + update best-ever with genome snapshot.
    genBestFitness = -100000
    genMinFitness = 100000
    genSumFitness = 0
    for ind to pop_size
        .f = fitness_'ind'
        genSumFitness = genSumFitness + .f
        if .f > genBestFitness
            genBestFitness = .f
        endif
        if .f < genMinFitness
            genMinFitness = .f
        endif
        if .f > bestFitness
            bestFitness = .f
            # Snapshot the winning genome's 8 parameter values. This
            # is the key fix over v1.1: subsequent evolution cannot
            # overwrite these.
            bestGenomeSegMin   = segMinMs_'ind'
            bestGenomeSegMax   = segMaxMs_'ind'
            bestGenomeBias     = segBias_'ind'
            bestGenomeReorder  = reorderProb_'ind'
            bestGenomeXfade    = crossfadeMs_'ind'
            bestGenomeSilProb  = silenceProb_'ind'
            bestGenomeSilMin   = silenceMin_'ind'
            bestGenomeSilMax   = silenceMax_'ind'
            # genome + seed together determine the phenotype exactly.
            bestGenomeSeed     = candSeed_'ind'
            bestEverSet = 1
        endif
    endfor

    fitnessHistMax#[gen]  = genBestFitness
    fitnessHistMean#[gen] = genSumFitness / pop_size
    fitnessHistMin#[gen]  = genMinFitness

    appendInfoLine: "  Max: ", fixed$(genBestFitness, 3),
        ... "  Mean: ", fixed$(genSumFitness / pop_size, 3),
        ... "  Min: ", fixed$(genMinFitness, 3)

    if gen < generations
        @evolvePopulation
        # Elitism: force the best-ever genome into slot 1 of the new
        # population. This prevents the best genome from being lost
        # through tournament selection + mutation.
        # v1.3: guarded -- before generation 1 finishes there is no
        # best-ever snapshot yet (the fields would be 0, and
        # segMin = segMax = 0 hangs Phase 1 forever).
        if bestEverSet = 1
            segMinMs_1   = bestGenomeSegMin
            segMaxMs_1   = bestGenomeSegMax
            segBias_1    = bestGenomeBias
            reorderProb_1 = bestGenomeReorder
            crossfadeMs_1 = bestGenomeXfade
            silenceProb_1 = bestGenomeSilProb
            silenceMin_1 = bestGenomeSilMin
            silenceMax_1 = bestGenomeSilMax
        endif
    endif
endfor

###############################################################################
# FINAL OUTPUT
#
# v1.2 FIX: synthesise using the snapshotted best-ever genome, not
# whatever currently sits at index `bestInd` (which may have been
# overwritten by later evolution). We force the best values into
# slot 1 and synthesise from there.
# v1.3: re-seed the RNG with the winning candidate's seed first.
# Genome + seed determine the phenotype exactly, so the rendered
# output is sample-identical to the candidate that actually won --
# not just a fresh random draw from the same genome.
###############################################################################

appendInfoLine: ""
appendInfoLine: "Generating final output..."

segMinMs_1   = bestGenomeSegMin
segMaxMs_1   = bestGenomeSegMax
segBias_1    = bestGenomeBias
reorderProb_1 = bestGenomeReorder
crossfadeMs_1 = bestGenomeXfade
silenceProb_1 = bestGenomeSilProb
silenceMin_1 = bestGenomeSilMin
silenceMax_1 = bestGenomeSilMax

random_initializeWithSeedUnsafelyButPredictably: bestGenomeSeed
@synthesizeCandidate: 1
random_initializeSafelyAndUnpredictably()
finalSound = synthesizeCandidate.result
finalNumSegs = synthesizeCandidate.numSegs
finalOutputParts = synthesizeCandidate.outputParts
selectObject: finalSound
Rename: "GA_Recombine_" + presetName$

bestSegMin  = bestGenomeSegMin
bestSegMax  = bestGenomeSegMax
bestBias    = bestGenomeBias
bestReorder = bestGenomeReorder
bestXfade   = bestGenomeXfade
bestSilProb = bestGenomeSilProb
bestSilMin  = bestGenomeSilMin
bestSilMax  = bestGenomeSilMax

selectObject: finalSound
finalDuration = Get total duration
appendInfoLine: "Final duration: ", fixed$(finalDuration, 2), " s (target was ", target_duration_s, " s)"
# v1.4: previously only shown in the visualization summary strip, so
# it was lost entirely when Draw_visualization was off.
appendInfoLine: "Best fitness: ", fixed$(bestFitness, 3), "   Run seed: ", seedLabel$, "   Winner synthesis seed: ", bestGenomeSeed
appendInfoLine: "Best genome: Seg ", fixed$(bestGenomeSegMin, 1), "-", fixed$(bestGenomeSegMax, 1),
    ... " ms | Bias ", fixed$(bestGenomeBias, 2),
    ... " | Reorder ", fixed$(bestGenomeReorder * 100, 0), "%",
    ... " | Xfade ", fixed$(bestGenomeXfade, 1), " ms",
    ... " | Silence ", fixed$(bestGenomeSilProb * 100, 0), "%, ",
    ... fixed$(bestGenomeSilMin, 0), "-", fixed$(bestGenomeSilMax, 0), " ms"

if iterCapHitCount > 0
    appendInfoLine: ""
    appendInfoLine: "WARNING: ", iterCapHitCount, " candidate(s) during the search hit the",
        ... " synthesis iteration cap and were padded with trailing silence."
    appendInfoLine: "         This means Min_seg_ms/Max_seg_ms/Max_crossfade_ms left too few",
        ... " usable segments to reach Target_duration_s naturally for those genomes;"
    appendInfoLine: "         consider a shorter crossfade or a wider segment range if this",
        ... " persists across runs."
endif

###############################################################################
# VISUALIZATION
###############################################################################

if draw_visualization
    appendInfoLine: "Creating visualization..."
    
    Erase all
    Select outer viewport: 0, 8, 0, 8.25

    # v1.6: Praat reads "_" in drawn text as a subscript marker, so a
    # Sound named "a_vox" printed as "a(sub v)ox". Escape for display
    # only; the object name itself is untouched.
    vizSoundName$ = replace$(soundName$, "_", "\_ ", 0)

    Select outer viewport: 0, 8, 0, 0.50
    Select inner viewport: 0.60, 7.70, 0.02, 0.48
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##GA Segment Recomposer v1.7##"
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.22, "half",
        ... vizSoundName$ + " | " + presetName$
        ... + " | Strength: " + string$(effect_strength)
    
    Select outer viewport: 0, 8, 0.60, 1.42
    Select inner viewport: 0.60, 7.70, 0.75, 1.37
    selectObject: inputSound
    Colour: "{0.60, 0.60, 0.60}"
    Draw: 0, 0, 0, 0, "no", "Curve"
    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "Original"
    Text top: "no", fixed$(inputDuration, 2) + " s"
    
    Select outer viewport: 0, 8, 1.52, 2.52
    Select inner viewport: 0.60, 7.70, 1.67, 2.22
    selectObject: finalSound
    Colour: "{0.30, 0.60, 0.50}"
    Draw: 0, 0, 0, 0, "no", "Curve"
    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "GA Result"
    Text bottom: "yes", "Time (s)"
    Text top: "no", fixed$(finalDuration, 2) + " s (target: " + fixed$(target_duration_s, 1) + "s)"
    
    Select outer viewport: 0, 4, 2.62, 4.02
    Select inner viewport: 0.60, 3.85, 2.77, 3.72

    # Find overall fitness extent across min and max histories.
    minFit = fitnessHistMin#[1]
    maxFit = fitnessHistMax#[1]
    for g from 2 to generations
        if fitnessHistMin#[g] < minFit
            minFit = fitnessHistMin#[g]
        endif
        if fitnessHistMax#[g] > maxFit
            maxFit = fitnessHistMax#[g]
        endif
    endfor

    fitRange = maxFit - minFit
    if fitRange < 0.1
        fitRange = 0.1
    endif
    minFit = minFit - fitRange * 0.08
    maxFit = maxFit + fitRange * 0.08

    Axes: 0, generations + 1, minFit, maxFit
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, generations + 1, minFit, maxFit

    # Shaded band between min and max (population spread).
    # Drawn as a series of thin vertical rectangles at each generation
    # tick since Praat has no native shaded-band primitive.
    for g from 1 to generations
        Paint rectangle: "{0.85, 0.92, 0.85}",
            ... g - 0.4, g + 0.4,
            ... fitnessHistMin#[g], fitnessHistMax#[g]
    endfor

    # Min line
    Colour: "{0.60, 0.50, 0.40}"
    Line width: 1
    for g from 2 to generations
        Draw line: g - 1, fitnessHistMin#[g - 1], g, fitnessHistMin#[g]
    endfor

    # Mean line
    Colour: "{0.40, 0.55, 0.40}"
    Line width: 1.5
    for g from 2 to generations
        Draw line: g - 1, fitnessHistMean#[g - 1], g, fitnessHistMean#[g]
    endfor

    # Max line (best per generation) — drawn last so it sits on top
    Colour: "{0.20, 0.60, 0.25}"
    Line width: 2
    for g from 2 to generations
        Draw line: g - 1, fitnessHistMax#[g - 1], g, fitnessHistMax#[g]
    endfor
    for g from 1 to generations
        Paint circle: "{0.20, 0.60, 0.25}", g, fitnessHistMax#[g], 0.12
    endfor
    Line width: 1

    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "Fitness"
    Text bottom: "yes", "Generation"
    Text top: "no", "Evolution: green=max, olive=mean, brown=min, shaded=spread"
    
    Select outer viewport: 4, 8, 2.62, 4.02
    Select inner viewport: 4.45, 7.70, 2.77, 3.72
    
    Axes: 0, 8, 0, 1.1
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, 8, 0, 1.1
    
    param1 = (bestSegMin - eff_min_seg_ms) / (eff_max_seg_ms - eff_min_seg_ms + 0.001)
    param2 = (bestSegMax - eff_min_seg_ms) / (eff_max_seg_ms - eff_min_seg_ms + 0.001)
    param3 = (bestBias + 1) / 2
    param4 = bestReorder
    param5 = bestXfade / (eff_max_crossfade_ms + 0.001)
    param6 = bestSilProb / (eff_silence_prob + 0.001)
    param7 = (bestSilMin - min_silence_ms) / (max_silence_ms - min_silence_ms + 0.001)
    param8 = (bestSilMax - min_silence_ms) / (max_silence_ms - min_silence_ms + 0.001)
    
    param1 = max(0, min(1, param1))
    param2 = max(0, min(1, param2))
    param3 = max(0, min(1, param3))
    param4 = max(0, min(1, param4))
    param5 = max(0, min(1, param5))
    param6 = max(0, min(1, param6))
    param7 = max(0, min(1, param7))
    param8 = max(0, min(1, param8))
    
    barW = 0.7
    
    Paint rectangle: "{0.50, 0.70, 0.50}", 0.5 - barW/2, 0.5 + barW/2, 0, param1
    Paint rectangle: "{0.50, 0.70, 0.50}", 1.5 - barW/2, 1.5 + barW/2, 0, param2
    Paint rectangle: "{0.60, 0.60, 0.70}", 2.5 - barW/2, 2.5 + barW/2, 0, param3
    Paint rectangle: "{0.70, 0.50, 0.50}", 3.5 - barW/2, 3.5 + barW/2, 0, param4
    Paint rectangle: "{0.60, 0.70, 0.60}", 4.5 - barW/2, 4.5 + barW/2, 0, param5
    Paint rectangle: "{0.70, 0.60, 0.50}", 5.5 - barW/2, 5.5 + barW/2, 0, param6
    Paint rectangle: "{0.50, 0.60, 0.70}", 6.5 - barW/2, 6.5 + barW/2, 0, param7
    Paint rectangle: "{0.50, 0.60, 0.70}", 7.5 - barW/2, 7.5 + barW/2, 0, param8
    
    Colour: "Black"
    Draw inner box
    Font size: 6
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.5, "centre", -0.08, "half", "SegMin"
    Text: 1.5, "centre", -0.08, "half", "SegMax"
    Text: 2.5, "centre", -0.08, "half", "Bias"
    Text: 3.5, "centre", -0.08, "half", "Reorder"
    Text: 4.5, "centre", -0.08, "half", "Xfade"
    Text: 5.5, "centre", -0.08, "half", "SilProb"
    Text: 6.5, "centre", -0.08, "half", "SilMin"
    Text: 7.5, "centre", -0.08, "half", "SilMax"
    
    Font size: 7
    Text left: "yes", "Normalized"
    Text top: "no", "Best Genome Parameters"
    
    # ========================================================
    # Segmentation panel: input waveform with segment boundaries
    # marked. Reused segments (those that appear in the output) are
    # highlighted in green; unused segments stay grey.
    # ========================================================
    Select outer viewport: 0, 8, 4.12, 5.10
    Select inner viewport: 0.60, 7.70, 4.27, 5.05

    selectObject: inputSound
    Colour: "{0.60, 0.60, 0.60}"
    Draw: 0, 0, 0, 0, "no", "Curve"

    # Determine which segment indices were used in the output.
    # Up to finalNumSegs distinct indices possible; we mark a
    # usage count per segment by scanning the outputPart kinds.
    # We scan segIdx from 1..finalNumSegs for cleanliness.
    segUsed# = zero#(finalNumSegs)
    for .p from 1 to finalOutputParts
        if partKind_'.p' = 1
            .si = partSegIdx_'.p'
            if .si >= 1 and .si <= finalNumSegs
                segUsed#[.si] = segUsed#[.si] + 1
            endif
        endif
    endfor

    Axes: 0, inputDuration, -1, 1

    # Shade each segment by its usage count. Grey for 0, green
    # (darker for higher count) for 1+.
    for .s from 1 to finalNumSegs
        .st = segStart_'.s'
        .en = segEnd_'.s'
        .count = segUsed#[.s]
        if .count = 0
            # Skip — waveform shows grey behind anyway.
        else
            # Green with intensity scaling on usage (cap at 4).
            .cap = .count
            if .cap > 4
                .cap = 4
            endif
            .alpha = 0.25 + 0.15 * .cap
            if .alpha > 0.85
                .alpha = 0.85
            endif
            .rC = 0.55 - 0.35 * (.alpha - 0.25) / 0.6
            .gC = 0.85 - 0.15 * (.alpha - 0.25) / 0.6
            .bC = 0.55 - 0.30 * (.alpha - 0.25) / 0.6
            Paint rectangle: "{" + fixed$(.rC, 2) + "," + fixed$(.gC, 2)
                ... + "," + fixed$(.bC, 2) + "}",
                ... .st, .en, -1.0, -0.85
            Paint rectangle: "{" + fixed$(.rC, 2) + "," + fixed$(.gC, 2)
                ... + "," + fixed$(.bC, 2) + "}",
                ... .st, .en, 0.85, 1.0
        endif
    endfor

    # Thin vertical ticks at each segment boundary
    Colour: "{0.45, 0.45, 0.50}"
    Line width: 0.6
    for .s from 1 to finalNumSegs
        .bT = segStart_'.s'
        Draw line: .bT, -0.95, .bT, 0.95
    endfor
    Line width: 1

    # Redraw waveform on top so it's visible against the shading
    selectObject: inputSound
    Colour: "{0.25, 0.35, 0.55}"
    Draw: 0, 0, 0, 0, "no", "Curve"

    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "Input"
    Text top: "no", "Segment pool ("
        ... + string$(finalNumSegs) + " segments; green = reused in output)"

    # ========================================================
    # Playback-order strip: output time on x, input time on y.
    # Each segment in the output is drawn as a thick line from
    # (outputTime, sourceStart) to (outputTime + duration,
    # sourceStart + duration). Silences are flat lines at y = -1
    # for visibility.
    # ========================================================
    Select outer viewport: 0, 8, 5.20, 6.30
    Select inner viewport: 0.60, 7.70, 5.35, 6.00

    Axes: 0, target_duration_s, -0.1, inputDuration
    Paint rectangle: "{0.97, 0.97, 0.97}",
        ... 0, target_duration_s, -0.1, inputDuration

    # Diagonal reference line (what a pure copy would look like)
    Colour: "{0.80, 0.80, 0.80}"
    Dotted line
    Draw line: 0, 0, target_duration_s,
        ... min(target_duration_s, inputDuration)
    Solid line

    for .p from 1 to finalOutputParts
        .ot = partOutputStart_'.p'
        .od = partDuration_'.p'
        # v1.7: the last part is usually cut by the exact-length trim,
        # and Draw line does not clip, so its line ran past the panel's
        # right edge. Draw only the part of it that is in the output.
        if .ot + .od > target_duration_s
            .od = max(0, target_duration_s - .ot)
        endif
        if partKind_'.p' = 1
            .ss = partSourceStart_'.p'
            Colour: "{0.20, 0.55, 0.30}"
            Line width: 1.8
            Draw line: .ot, .ss, .ot + .od, .ss + .od
        else
            # Silence marker
            Colour: "{0.80, 0.55, 0.25}"
            Line width: 1.0
            Draw line: .ot, -0.05, .ot + .od, -0.05
        endif
    endfor
    Line width: 1

    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "Source time"
    Text bottom: "yes", "Output time (s)"
    Text top: "no", "Playback map: green = where each output chunk came from; orange = silence"

    # ========================================================
    # Output spectrogram (kept; useful reference)
    # ========================================================
    Select outer viewport: 0, 8, 6.40, 7.55
    Select inner viewport: 0.60, 7.70, 6.55, 7.25

    selectObject: finalSound
    if inputChannels > 1
        Extract one channel: 1
        tmpFinal = selected("Sound")
    else
        Copy: "tmpFinal"
        tmpFinal = selected("Sound")
    endif

    To Spectrogram: 0.005, 5000, 0.002, 20, "Gaussian"
    finalSpec = selected("Spectrogram")
    Paint: 0, 0, 0, 5000, 100, "yes", 50, 6, 0, "no"

    Colour: "Black"
    Draw inner box
    Font size: 7
    Text left: "yes", "Freq (Hz)"
    Text bottom: "yes", "Time (s)"
    Text top: "no", "Result spectrogram"

    removeObject: finalSpec, tmpFinal
    
    Select outer viewport: 0, 8, 7.65, 8.25
    Select inner viewport: 0.60, 7.70, 7.70, 8.20

    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1

    Font size: 6
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.02, "left", 0.75, "half",
        ... "##Best genome##   Seg: " + fixed$(bestSegMin, 1)
        ... + "-" + fixed$(bestSegMax, 1) + " ms"
        ... + "   |   Bias: " + fixed$(bestBias, 2)
        ... + "   |   Reorder: " + fixed$(bestReorder * 100, 0) + "\%  "
        ... + "   |   Xfade: " + fixed$(bestXfade, 1) + " ms"
        ... + "   |   Silence: " + fixed$(bestSilProb * 100, 0)
        ... + "\% , " + fixed$(bestSilMin, 0) + "-" + fixed$(bestSilMax, 0) + " ms"
    Text: 0.02, "left", 0.30, "half",
        ... "##Evolution##   Pop: " + string$(pop_size)
        ... + "   Gens: " + string$(generations)
        ... + "   Best fitness: " + fixed$(bestFitness, 3)
        ... + "   Seed: " + seedLabel$ + " (winner " + string$(bestGenomeSeed) + ")"
        ... + "   Weights: onset=" + fixed$(w_onset, 2)
        ... + " spec=" + fixed$(w_spectral, 2)
        ... + " reg=" + fixed$(w_regular, 2)
        ... + "   Target/Actual: " + fixed$(target_duration_s, 1)
        ... + "/" + fixed$(finalDuration, 2) + " s"

    Colour: "Black"
    Draw rectangle: 0, 1, 0, 1

    # Restore the full page as the last drawing action, so Save as PNG /
    # Copy to clipboard capture the whole figure rather than cropping to
    # the summary strip.
    Select outer viewport: 0, 8, 0, 8.25
    Font size: 10
    Colour: "Black"
    Line width: 1
endif

appendInfoLine: ""
appendInfoLine: "=== Complete ==="

selectObject: finalSound
if play_result
    appendInfoLine: "Playing..."
    Play
endif

else
    @structuralEngine
endif

###############################################################################
# PROCEDURES
###############################################################################

procedure synthesizeCandidate: .ind
    .segMin = segMinMs_'.ind' / 1000
    .segMax = segMaxMs_'.ind' / 1000
    .bias = segBias_'.ind'
    .reorder = reorderProb_'.ind'
    .xfade = crossfadeMs_'.ind' / 1000
    .silProb = silenceProb_'.ind'
    .silMin = silenceMin_'.ind' / 1000
    .silMax = silenceMax_'.ind' / 1000
    
    # === PHASE 1: Create segment pool from input ===
    .time = 0
    .numSegs = 0
    while .time < inputDuration
        .rand = randomUniform(0, 1)
        if .bias < 0
            .rand = .rand ^ (1 - .bias)
        elsif .bias > 0
            .rand = 1 - (1 - .rand) ^ (1 + .bias)
        endif
        .segDur = .segMin + .rand * (.segMax - .segMin)
        .numSegs += 1
        segStart_'.numSegs' = .time
        segEnd_'.numSegs' = min(.time + .segDur, inputDuration)
        .time = segEnd_'.numSegs'
    endwhile
    
    # === PHASE 2: Build output by drawing from segment pool ===
    .currentTime = 0
    .outputParts = 0
    # v1.3: every part must be able to carry the genome's crossfade
    # on both sides -- previously one tiny part capped safeXfade for
    # the WHOLE concatenation, silently disabling all crossfades.
    .minSegDur = max(0.005, 2 / inputSampleRate)
    if 2 * .xfade + 0.002 > .minSegDur
        .minSegDur = 2 * .xfade + 0.002
    endif

    # v1.4: if NO segment in the pool is long enough to carry this
    # candidate's crossfade, Phase 2 below could never advance
    # .currentTime and would loop forever (this genome's Min_seg_ms/
    # Max_seg_ms/crossfade combination is simply infeasible). Rather
    # than hang, shrink the crossfade actually used for THIS
    # candidate to fit the pool's longest segment -- the fitness
    # function will naturally select against genomes that need this.
    .maxPoolSegDur = 0
    for .s to .numSegs
        .d = segEnd_'.s' - segStart_'.s'
        if .d > .maxPoolSegDur
            .maxPoolSegDur = .d
        endif
    endfor
    if .maxPoolSegDur < .minSegDur
        .xfade = max(0, .maxPoolSegDur / 2 - 0.002)
        .minSegDur = max(0.005, 2 / inputSampleRate)
        if 2 * .xfade + 0.002 > .minSegDur
            .minSegDur = 2 * .xfade + 0.002
        endif
    endif

    .lastUsedIdx = randomInteger(1, .numSegs)

    # v1.4: hard iteration cap as a last-resort safety net -- no
    # legitimate parameter combination should need more advances than
    # this many times the theoretical minimum-segment count, but a
    # cap guarantees the loop always terminates even if some future
    # edit reintroduces a stuck case.
    .maxIter = 4 * ceiling(target_duration_s / .minSegDur) + 2000
    .iter = 0

    # Keep looping until we hit target duration
    while .currentTime < target_duration_s and .iter < .maxIter
        .iter += 1
        # Pick a segment from the pool
        if randomUniform(0, 1) < .reorder
            # Random selection
            .idx = randomInteger(1, .numSegs)
        else
            # v1.4: the local jump range now SCALES with .reorder
            # itself. reorderProb=0 used to still jump +/-30% of the
            # whole pool regardless -- not remotely "sequential". Now
            # reorderProb=0 advances to exactly the next segment
            # (with wraparound), and the jitter grows toward the old
            # wide walk as reorderProb approaches 1.
            .range = round(.reorder * .numSegs * 0.3)
            if .range < 1
                .offset = 0
            else
                .offset = randomInteger(-.range, .range)
            endif
            .idx = .lastUsedIdx + 1 + .offset
            # wrap around the pool instead of clamping, so running off
            # either end loops back rather than sticking to an edge
            .idx = ((.idx - 1 + .numSegs * 100) mod .numSegs) + 1
        endif
        
        .lastUsedIdx = .idx
        
        .segStart = segStart_'.idx'
        .segEnd = segEnd_'.idx'
        .segDur = .segEnd - .segStart
        
        if .segDur >= .minSegDur
            selectObject: inputSound
            Extract part: .segStart, .segEnd, "rectangular", 1, "no"
            .segment = selected("Sound")
            
            .dur = Get total duration
            # v1.4: this micro-fade and Concatenate with overlap's own
            # crossfade both taper the same edge when .xfade is
            # actually going to be used at the join, compounding into
            # a slightly deeper dip than either fade alone intends.
            # Only apply it when crossfade is effectively off, so a
            # true butt-join still doesn't click.
            # v1.5: was "< 0.0005" here vs "> 0.0005" at the overlap
            # threshold below -- at exactly .xfade = 0.0005 s, NEITHER
            # branch engaged. Using "<=" here closes that gap: at the
            # boundary, the micro-fade now applies (and overlap
            # concatenation still doesn't, since that side is
            # unchanged), so every crossfade value is covered by
            # exactly one of the two protections.
            if .dur > 0.005 and .xfade <= 0.0005
                Formula: "if x < 0.002 then self * x / 0.002 else if x > xmax - 0.002 then self * (xmax - x) / 0.002 else self fi fi"
            endif
            
            .outputParts += 1
            outputPart_'.outputParts' = .segment
            partDuration_'.outputParts' = .dur
            # v1.2: record the SOURCE time and the OUTPUT time of this
            # part. Used by the visualization to draw the playback-
            # order strip and highlight which input segments were
            # reused. partKind: 1 = segment, 0 = silence.
            partSourceStart_'.outputParts' = .segStart
            partOutputStart_'.outputParts' = .currentTime
            partKind_'.outputParts' = 1
            partSegIdx_'.outputParts' = .idx
            # v1.3: overlap-aware advance. Concatenate-with-overlap
            # shortens the result by xfade per JOIN, which the old
            # accounting ignored -- outputs came out (nParts-1)*xfade
            # short of target (seconds, for glitch presets). Using
            # the genome xfade (>= the safeXfade actually applied)
            # under-counts, so the build can only OVERSHOOT, and the
            # trim step brings it back to the exact target.
            if .outputParts = 1
                .advance = .dur
            else
                .advance = .dur - .xfade
                if .advance < .dur * 0.5
                    .advance = .dur * 0.5
                endif
            endif
            .currentTime += .advance
        endif
        
        # Add silence with probability
        if .currentTime < target_duration_s and randomUniform(0, 1) < .silProb
            .silDur = randomUniform(.silMin, .silMax)
            
            # Don't overshoot target
            if .currentTime + .silDur > target_duration_s
                .silDur = target_duration_s - .currentTime
            endif
            
            # v1.3: silences must also carry the crossfade
            if .silDur > .minSegDur
                Create Sound from formula: "silence", inputChannels, 0, .silDur, inputSampleRate, "0"
                .silence = selected("Sound")
                
                .outputParts += 1
                outputPart_'.outputParts' = .silence
                partDuration_'.outputParts' = .silDur
                partSourceStart_'.outputParts' = -1
                partOutputStart_'.outputParts' = .currentTime
                partKind_'.outputParts' = 0
                partSegIdx_'.outputParts' = 0
                # v1.3: overlap-aware advance (see segment branch)
                if .outputParts = 1
                    .advance = .silDur
                else
                    .advance = .silDur - .xfade
                    if .advance < .silDur * 0.5
                        .advance = .silDur * 0.5
                    endif
                endif
                .currentTime += .advance
            endif
        endif
    endwhile

    # v1.5: if the hard iteration cap above was actually hit before
    # reaching target_duration_s, this candidate would otherwise come
    # out short -- pad with trailing silence so downstream trimming/
    # fitness code still sees the expected length, and flag it so the
    # run can report it once at the end instead of staying silent.
    if .currentTime < target_duration_s
        iterCapHitCount += 1
        .padDur = target_duration_s - .currentTime
        Create Sound from formula: "capPad", inputChannels, 0, .padDur, inputSampleRate, "0"
        .padSilence = selected("Sound")
        .outputParts += 1
        outputPart_'.outputParts' = .padSilence
        partDuration_'.outputParts' = .padDur
        partSourceStart_'.outputParts' = -1
        partOutputStart_'.outputParts' = .currentTime
        partKind_'.outputParts' = 0
        partSegIdx_'.outputParts' = 0
        .currentTime += .padDur
    endif

    # === PHASE 3: Concatenate all parts ===
    if .outputParts > 0
        if .outputParts = 1
            .result = outputPart_1
        else
            .minPartDur = partDuration_1
            for .p from 2 to .outputParts
                if partDuration_'.p' < .minPartDur
                    .minPartDur = partDuration_'.p'
                endif
            endfor
            
            .safeXfade = .xfade
            if .safeXfade > (.minPartDur / 2 - 0.0005)
                .safeXfade = .minPartDur / 2 - 0.0005
            endif
            if .safeXfade < 0
                .safeXfade = 0
            endif
            
            selectObject: outputPart_1
            for .p from 2 to .outputParts
                plusObject: outputPart_'.p'
            endfor
            
            # v1.5: this threshold now matches the micro-fade skip
            # threshold above (.xfade < 0.0005) exactly. They used to
            # differ (0.001 here vs 0.0005 there), so a crossfade of
            # roughly 0.5-1 ms fell into neither protection: too small
            # to trigger Concatenate with overlap, but also too large
            # to still get the per-segment micro-fade.
            if .safeXfade > 0.0005
                Concatenate with overlap: .safeXfade
            else
                Concatenate
            endif
            .result = selected("Sound")
            
            for .p to .outputParts
                nocheck removeObject: outputPart_'.p'
            endfor
        endif
        
        # Trim to exact target duration if exceeded
        selectObject: .result
        .actualDur = Get total duration
        if .actualDur > target_duration_s
            Extract part: 0, target_duration_s, "rectangular", 1, "no"
            .trimmed = selected("Sound")
            removeObject: .result
            .result = .trimmed
        elsif .actualDur < target_duration_s
            # v1.5: this is a rare-path top-up, not the normal case.
            # It only fires when the iteration cap above was hit AND
            # Concatenate with overlap then shortened the result by
            # safeXfade at the final join, landing .actualDur just
            # under target even though the padding loop aimed exactly
            # at target_duration_s. Top up with a plain, non-
            # overlapping silence tail (not run through Concatenate
            # with overlap again, so it can't shave off yet more time)
            # so the result always reaches target_duration_s exactly.
            .shortfall = target_duration_s - .actualDur
            Create Sound from formula: "shortfallPad", inputChannels, 0, .shortfall, inputSampleRate, "0"
            .shortfallSnd = selected("Sound")
            selectObject: .result
            plusObject: .shortfallSnd
            Concatenate
            .padded = selected("Sound")
            removeObject: .result, .shortfallSnd
            .result = .padded
        endif

        # v1.4: the exact-duration trim above can land mid-segment or
        # mid-waveform-cycle, and the original 2ms edge fade (applied
        # before this cut, to a part that may no longer even be the
        # last one) doesn't help at the NEW end point. Apply a short
        # fade-out here, after the cut, so the actual final sample
        # always tapers to zero instead of jumping.
        #
        # v1.5: also apply a matching fade-IN. Concatenate with
        # overlap smooths INTERNAL joins between parts, but nothing
        # protects the very first sample of the very first part --
        # if it starts mid-waveform-cycle, the output could still
        # click at t=0 even with crossfade fully engaged elsewhere.
        selectObject: .result
        .finalDur = Get total duration
        .outFade = min(0.004, .finalDur * 0.2)
        if .outFade > 0.0002
            Formula: "if x < '.outFade' then self * x / '.outFade' else if x > xmax - '.outFade' then self * (xmax - x) / '.outFade' else self fi fi"
        endif

        selectObject: .result
        Scale peak: 0.95
    else
        Create Sound from formula: "empty", inputChannels, 0, target_duration_s, inputSampleRate, "0"
        .result = selected("Sound")
    endif
    
    synthesizeCandidate.result = .result
    # v1.2: publish pool size and output-part count to the caller so
    # the visualization can iterate over the segments and playback
    # order. The segStart_N / segEnd_N / partSourceStart_N / etc.
    # families are already global by construction.
    synthesizeCandidate.numSegs = .numSegs
    synthesizeCandidate.outputParts = .outputParts
endproc

procedure calculateFitnessFAST: .sound, .doExpensive, .typicalSegDur
    # Three measurable components:
    #   .onsetScore    — count of sharp intensity jumps per second,
    #                    normalised. High on glitchy/fragmented outputs.
    #   .spectralSim   — 1 - distance(candidate spectral (centroid,
    #                    spread) TRAJECTORY from input's own trajectory,
    #                    both measured in nSpecChunks short windows).
    #                    Higher = more input-like spectral shape over
    #                    time, not just on whole-file average.
    #   .regularScore  — intensity-envelope autocorrelation at lags
    #                    derived from THIS genome's typical segment
    #                    length. High = repeating rhythmic pattern.
    # The final score is the preset-specified weighted sum. All three
    # components are in [0, 1] (clipped), so the fitness is in [0, 1].
    #
    # v1.4: .doExpensive is kept as a parameter for call-site
    # compatibility but is always 1 now -- the cheap/neutral-0.5
    # fallback path was removed because it made selection track
    # spectralSim alone regardless of preset (see changelog).

    selectObject: .sound
    .dur = Get total duration
    .rms = Get root-mean-square: 0, 0

    .onsetScore = 0.5
    .spectralSim = 0.5
    .regularScore = 0.5
    .usable = 1

    # Degenerate outputs (silent / near-silent) fail all components.
    if .rms < 1e-6 or .dur < 0.1
        .usable = 0
        .onsetScore = 0
        .spectralSim = 0
        .regularScore = 0
    endif

    if .usable = 1
        # -- Component 1: spectral similarity to input ----------
        # v1.7: same analysis signal as the reference (see
        # analysisChannel): the channel mix, or the strongest input
        # channel when the mix cancels.
        selectObject: .sound
        if analysisChannel > 0
            .cMono = Extract one channel: analysisChannel
        elsif inputChannels > 1
            .cMono = Convert to mono
        else
            .cMono = Copy: "cand_mono_tmp"
        endif

        # v1.4: whole-file centroid/spread barely moves when segments
        # of the SAME input are just reordered, so this used to
        # discriminate very little (esp. for Subtle Texture, where it
        # carries 70% of the weight). Compare short-window trajectories
        # against the input's own (computed once, in refChunkCentroid#/
        # refChunkSpread#) instead of one number for the whole file.
        .chunkDist = 0
        .cChunkDur = .dur / nSpecChunks
        for .c to nSpecChunks
            .t1 = (.c - 1) * .cChunkDur
            .t2 = .t1 + .cChunkDur
            selectObject: .cMono
            Extract part: .t1, .t2, "rectangular", 1, "no"
            .chunkSnd = selected("Sound")
            .cChunkRms = Get root-mean-square: 0, 0

            # v1.5: a chunk that's itself (near-)silent -- from the
            # input's own content, OR from a candidate's inserted
            # silence gene -- has an undefined/degenerate centroid
            # and spread. Gate on RMS before trusting those numbers:
            # both sides quiet is a genuine match (distance 0); only
            # one side quiet is a genuine mismatch (distance 1);
            # only when both are active do we measure centroid/spread.
            .refQuiet = refChunkRms#[.c] < chunkSilenceRms
            .candQuiet = .cChunkRms < chunkSilenceRms
            if .refQuiet and .candQuiet
                .d = 0
                removeObject: .chunkSnd
            elsif .refQuiet or .candQuiet
                .d = 1
                removeObject: .chunkSnd
            else
                .chunkSpec = To Spectrum: "yes"
                .cc = Get centre of gravity: 2
                .cs = Get standard deviation: 2
                removeObject: .chunkSnd, .chunkSpec

                .dCent = 0
                if refChunkCentroid#[.c] > 1
                    .dCent = abs(.cc - refChunkCentroid#[.c]) / refChunkCentroid#[.c]
                endif
                .dSpread = 0
                if refChunkSpread#[.c] > 1
                    .dSpread = abs(.cs - refChunkSpread#[.c]) / refChunkSpread#[.c]
                endif
                .d = (.dCent + .dSpread) / 2
                if .d > 1
                    .d = 1
                endif
            endif
            .chunkDist = .chunkDist + .d
        endfor
        .chunkDist = .chunkDist / nSpecChunks
        .spectralSim = 1 - .chunkDist

        # -- Components 2 and 3: onset density + regularity -----
        if .doExpensive = 1
            selectObject: .cMono
            .cInt = To Intensity: 100, 0, "yes"
            .nFr = Get number of frames
            .dt = Get time step

            if .nFr > 4
                # v1.5: the candidate's own intensity MINIMUM failed
                # as a floor reference whenever the candidate itself
                # contains inserted digital silence (one of the
                # genome's own genes) -- the minimum IS near-silence
                # in that case, so "min + 3" barely filters anything
                # and onset counting could reward silence-and-repeat
                # patterns instead of real fragmentation. Use the
                # candidate's own intensity MAXIMUM instead (computed
                # once, reused for the regularity floor below too):
                # gain-invariant regardless of the original
                # recording's level, and not confused by the
                # candidate's own silence gene.
                .candIntMax = Get maximum: 0, 0, "Parabolic"
                .noiseFloor = .candIntMax - 55
                .onsetThresh = 3.5
                .prevVal = Get value in frame: 1
                .onsetCount = 0
                for .f from 2 to .nFr
                    .v = Get value in frame: .f
                    if .v > .noiseFloor and (.v - .prevVal) >= .onsetThresh
                        .onsetCount = .onsetCount + 1
                    endif
                    .prevVal = .v
                endfor
                .onsetRate = .onsetCount / .dur

                # v1.4: saturation point now scales with the preset's
                # own onset weight (onsetSatRate, set once in EFFECT
                # STRENGTH SCALING) instead of a flat 8/sec that let
                # high-onset presets' whole populations clip to 1.0.
                .onsetScore = .onsetRate / onsetSatRate
                if .onsetScore > 1
                    .onsetScore = 1
                endif

                # Regularity: autocorrelation at lags derived from
                # THIS genome's own typical segment duration, kept the
                # best. Read values into a vector once.
                # v1.5: floor is now relative to the CANDIDATE's own
                # intensity maximum (reusing .candIntMax above), not
                # the input's -- the candidate is always peak-
                # normalized (Scale peak: 0.95) before fitness runs,
                # so flooring against the un-normalized input's range
                # was not actually gain-invariant: changing only the
                # input's recording level left every candidate at the
                # same normalized level, but shifted this floor.
                .envFloor = .candIntMax - 60
                envVals# = zero#(.nFr)
                for .f from 1 to .nFr
                    .ev = Get value in frame: .f
                    if .ev < .envFloor
                        .ev = .envFloor
                    endif
                    envVals#[.f] = .ev
                endfor
                .envMean = 0
                for .f from 1 to .nFr
                    .envMean = .envMean + envVals#[.f]
                endfor
                .envMean = .envMean / .nFr

                .bestACF = 0
                # v1.4: lags are now multiples of this genome's own
                # typical segment duration (documented behavior that
                # the fixed {0.15, 0.25, 0.4, 0.6, 0.9, 1.3} list
                # never actually implemented), clipped to a sane
                # audible-rhythm range.
                .lagsToTry# = zero#(4)
                for .l to 4
                    .lagCand = .l * .typicalSegDur
                    if .lagCand < 0.08
                        .lagCand = 0.08
                    elsif .lagCand > 2.0
                        .lagCand = 2.0
                    endif
                    .lagsToTry#[.l] = .lagCand
                endfor
                for .l from 1 to size(.lagsToTry#)
                    .lagS = .lagsToTry#[.l]
                    .lagF = round(.lagS / .dt)
                    if .lagF >= 2 and .lagF < .nFr - 2
                        .num = 0
                        .denA = 0
                        .denB = 0
                        for .f from 1 to .nFr - .lagF
                            .a = envVals#[.f] - .envMean
                            .b = envVals#[.f + .lagF] - .envMean
                            .num = .num + .a * .b
                            .denA = .denA + .a * .a
                            .denB = .denB + .b * .b
                        endfor
                        # v1.4: proper Pearson-style normalization
                        # (sqrt of the product of BOTH sides' energy).
                        # The old num/den (energy of the LAG-0 side
                        # only) could exceed 1 and got silently
                        # clipped, letting unrelated envelopes tie at
                        # the ceiling.
                        if .denA > 1e-9 and .denB > 1e-9
                            .acf = .num / sqrt(.denA * .denB)
                            if .acf > .bestACF
                                .bestACF = .acf
                            endif
                        endif
                    endif
                endfor
                .regularScore = .bestACF
                if .regularScore < 0
                    .regularScore = 0
                endif
                if .regularScore > 1
                    .regularScore = 1
                endif
            endif

            removeObject: .cInt
        endif

        removeObject: .cMono
    endif

    .score = w_onset * .onsetScore
        ... + w_spectral * .spectralSim
        ... + w_regular * .regularScore

    calculateFitnessFAST.score = .score
    calculateFitnessFAST.onsetScore = .onsetScore
    calculateFitnessFAST.spectralSim = .spectralSim
    calculateFitnessFAST.regularScore = .regularScore
endproc

procedure evolvePopulation
    # v1.4: uniform crossover. v1.3 ran one tournament and cloned the
    # WHOLE winning genome (mutation-only search, no recombination of
    # two parents' genes). Two tournaments now pick parentA/parentB,
    # and each of the 8 genes is drawn independently from one of them
    # before mutation is applied -- a proper Genetic Algorithm
    # crossover step, not just tournament + mutation.
    for .i to pop_size
        parent1 = randomInteger(1, pop_size)
        parent2 = randomInteger(1, pop_size)
        if fitness_'parent1' > fitness_'parent2'
            .parentA = parent1
        else
            .parentA = parent2
        endif

        parent3 = randomInteger(1, pop_size)
        parent4 = randomInteger(1, pop_size)
        if fitness_'parent3' > fitness_'parent4'
            .parentB = parent3
        else
            .parentB = parent4
        endif

        if randomUniform(0, 1) < 0.5
            newSegMinMs_'.i' = segMinMs_'.parentA'
        else
            newSegMinMs_'.i' = segMinMs_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newSegMaxMs_'.i' = segMaxMs_'.parentA'
        else
            newSegMaxMs_'.i' = segMaxMs_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newSegBias_'.i' = segBias_'.parentA'
        else
            newSegBias_'.i' = segBias_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newReorderProb_'.i' = reorderProb_'.parentA'
        else
            newReorderProb_'.i' = reorderProb_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newCrossfadeMs_'.i' = crossfadeMs_'.parentA'
        else
            newCrossfadeMs_'.i' = crossfadeMs_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newSilenceProb_'.i' = silenceProb_'.parentA'
        else
            newSilenceProb_'.i' = silenceProb_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newSilenceMin_'.i' = silenceMin_'.parentA'
        else
            newSilenceMin_'.i' = silenceMin_'.parentB'
        endif
        if randomUniform(0, 1) < 0.5
            newSilenceMax_'.i' = silenceMax_'.parentA'
        else
            newSilenceMax_'.i' = silenceMax_'.parentB'
        endif

        # v1.4: segMin/segMax and silenceMin/silenceMax are an
        # ordered PAIR of genes -- independent crossover can pull
        # e.g. segMin from parentA and segMax from parentB and land
        # on an inconsistent pair (max < min). Repair unconditionally,
        # regardless of whether mutation touches them below.
        if newSegMaxMs_'.i' < newSegMinMs_'.i' + 10
            newSegMaxMs_'.i' = newSegMinMs_'.i' + 10
        endif
        if newSilenceMax_'.i' < newSilenceMin_'.i' + 5
            newSilenceMax_'.i' = newSilenceMin_'.i' + 5
        endif
    endfor
    
    .mutRate = 0.15
    
    for .i to pop_size
        if randomUniform(0, 1) < .mutRate
            newSegMinMs_'.i' = max(eff_min_seg_ms, min(segMinUpper, newSegMinMs_'.i' + randomGauss(0, 10)))
        endif
        if randomUniform(0, 1) < .mutRate
            newSegMaxMs_'.i' = max(newSegMinMs_'.i' + 10, min(eff_max_seg_ms, newSegMaxMs_'.i' + randomGauss(0, 15)))
        endif
        if randomUniform(0, 1) < .mutRate
            newSegBias_'.i' = max(-0.8, min(0.8, newSegBias_'.i' + randomGauss(0, 0.2)))
        endif
        if randomUniform(0, 1) < .mutRate
            newReorderProb_'.i' = max(0, min(1, newReorderProb_'.i' + randomGauss(0, 0.15)))
        endif
        if randomUniform(0, 1) < .mutRate
            newCrossfadeMs_'.i' = max(0, min(eff_max_crossfade_ms, newCrossfadeMs_'.i' + randomGauss(0, 2)))
        endif
        if randomUniform(0, 1) < .mutRate
            newSilenceProb_'.i' = max(0, min(eff_silence_prob, newSilenceProb_'.i' + randomGauss(0, 0.05)))
        endif
        if randomUniform(0, 1) < .mutRate
            newSilenceMin_'.i' = max(min_silence_ms, min(max_silence_ms * 0.5, newSilenceMin_'.i' + randomGauss(0, 8)))
        endif
        if randomUniform(0, 1) < .mutRate
            newSilenceMax_'.i' = max(newSilenceMin_'.i' + 5, min(max_silence_ms, newSilenceMax_'.i' + randomGauss(0, 10)))
        endif
    endfor

    # v1.5 repaired the min/max pairs here after mutation, but only
    # checked the GAP, never the ceiling, so a segMax pushed above
    # eff_max_seg_ms stayed there. v1.7: the new generation is copied
    # first and then every genome goes through the same @repairGenome
    # used at initialization.
    for .i to pop_size
        segMinMs_'.i' = newSegMinMs_'.i'
        segMaxMs_'.i' = newSegMaxMs_'.i'
        segBias_'.i' = newSegBias_'.i'
        reorderProb_'.i' = newReorderProb_'.i'
        crossfadeMs_'.i' = newCrossfadeMs_'.i'
        silenceProb_'.i' = newSilenceProb_'.i'
        silenceMin_'.i' = newSilenceMin_'.i'
        silenceMax_'.i' = newSilenceMax_'.i'
        @repairGenome: .i
    endfor
endproc

# v1.7: one repair for every genome, used after initialization and
# after crossover + mutation. Clamps each gene to the range it was
# initialized in, then restores the ordered pairs (segMax >= segMin +
# 10, silenceMax >= silenceMin + 5) WITHOUT leaving those ranges: the
# min genes' upper bounds are chosen so the gap always fits under the
# max genes' ceilings. A genome that is already valid is left exactly
# as it is.
procedure repairGenome: .g
    segMinMs_'.g' = max(eff_min_seg_ms, min(segMinUpper, segMinMs_'.g'))
    segMaxMs_'.g' = max(segMinMs_'.g' + 10, min(eff_max_seg_ms, segMaxMs_'.g'))
    segBias_'.g' = max(-0.8, min(0.8, segBias_'.g'))
    reorderProb_'.g' = max(0, min(1, reorderProb_'.g'))
    crossfadeMs_'.g' = max(0, min(eff_max_crossfade_ms, crossfadeMs_'.g'))
    silenceProb_'.g' = max(0, min(eff_silence_prob, silenceProb_'.g'))
    silenceMin_'.g' = max(min_silence_ms, min(max_silence_ms * 0.5, silenceMin_'.g'))
    silenceMax_'.g' = max(silenceMin_'.g' + 5, min(max_silence_ms, silenceMax_'.g'))
endproc

###############################################################################
###############################################################################
# v2.0: PARAMETERS
###############################################################################
###############################################################################

procedure allPresetValues
    presetTitle$# = { "Custom", "Subtle Texture", "Granular Shimmer", "Glitch / Stutter", "Extreme Fragmentation", "Rhythmic Loops", "Structural Evolution", "Motif Survival", "Memory and Recurrence", "Rhythmic Speciation", "Order from Chaos", "Dissolving Structure", "Evolutionary Counterpoint", "Novelty Explorer", "Evolutionary Journey", "Interactive Selection" }
    title$ = presetTitle$# [preset]
    legacyPreset = preset <= 6

    # What v1.7 took from its form (used by Custom, and by the presets that
    # do not set a value themselves)
    effect_strength = 6
    min_seg_ms = 20
    max_seg_ms = 180
    max_crossfade_ms = 6
    max_silence_prob = 0.25
    pop_size = 10

    # Structural engine: the Custom values
    # segmentation: 1 fixed, 2 variable, 3 acoustic events, 4 TextGrid
    seg_mode = 2
    seg_ms = 200
    # founders: 1 motivic, 2 chaotic, 3 coherent, 4 a mixture
    founders = 4
    mut_rate = 0.8
    mut_strength = 0.4
    preserve = 0.5
    # policy: 1 balanced, 2 local, 3 motivic, 4 acoustic, 5 formal
    policy = 1
    # crossover: 1 mixed, 2 single point, 3 multi-point, 4 motif, 5 section
    cross_type = 1
    cross_rate = 0.8
    complementary = 0
    varispeed_range = 3
    silence_prob = 0.15
    silence_max = 0.25
    overlap_ms = 10
    recall = 0.05
    # targets, and the weights of the eight objectives
    aim_contrast = 0.8
    aim_recurrence = 0.4
    aim_diversity = 0.75
    # density: 1 free, 2 stable, 3 increasing, 4 decreasing, 5 arch, 6 alternating
    density_shape = 1
    w_identity = 1
    w_contrast = 1
    w_recurrence = 1
    w_diversity = 1
    w_motif = 0
    w_voices = 0
    n_species = 1
    novelty_weight = 0.6
    # schedule: 0 constant aims, 1 order from chaos, 2 dissolving
    schedule = 0
    n_voices = 1
    entry_delay = 0
    n_alt = 4
    # trajectory: 1 fixed, 2 alternation, 3 divergence, 4 convergence, 5 drift
    trajectory = 1
    spatial_mutation = 0.3
    make_tables = 0
    presetMode = 2
    presetOut = 1

    if legacyPreset
        presetMode = 1
    elsif preset = 7
        # restrained variation of inherited sequences
        founders = 1
        mut_strength = 0.3
        preserve = 0.6
        varispeed_range = 2
    elsif preset = 8
        # motifs protected, their surroundings free
        founders = 1
        mut_rate = 1
        mut_strength = 0.7
        preserve = 0.95
        cross_type = 4
        aim_recurrence = 0.55
        w_motif = 2
        varispeed_range = 4
    elsif preset = 9
        # groups of earlier generations come back
        founders = 1
        mut_rate = 1
        mut_strength = 0.6
        preserve = 0.4
        recall = 0.6
        aim_recurrence = 0.6
        varispeed_range = 4
    elsif preset = 10
        # three rhythmic niches; mating inside a niche only
        founders = 4
        mut_rate = 1
        mut_strength = 0.6
        preserve = 0.3
        n_species = 3
        silence_prob = 0.3
        silence_max = 0.4
        varispeed_range = 2
        presetOut = 2
    elsif preset = 11
        founders = 2
        mut_rate = 1
        mut_strength = 0.5
        preserve = 0.4
        policy = 3
        n_alt = 5
        schedule = 1
        varispeed_range = 5
        presetOut = 4
    elsif preset = 12
        founders = 3
        mut_rate = 1
        mut_strength = 0.8
        preserve = 0.1
        schedule = 2
        n_alt = 5
        varispeed_range = 7
        presetOut = 4
    elsif preset = 13
        # voices that start as transposed copies of one structure
        founders = 1
        mut_rate = 0.9
        mut_strength = 0.4
        preserve = 0.5
        n_voices = 3
        w_voices = 1.5
        entry_delay = 0.06
        silence_prob = 0.3
        silence_max = 0.4
        varispeed_range = 5
        trajectory = 1
    elsif preset = 14
        founders = 4
        mut_rate = 1
        mut_strength = 0.7
        preserve = 0.3
        presetMode = 4
        novelty_weight = 0.7
        varispeed_range = 7
        presetOut = 2
    elsif preset = 15
        n_alt = 5
        founders = 1
        mut_rate = 1
        mut_strength = 0.6
        preserve = 0.35
        varispeed_range = 5
        presetOut = 4
    elsif preset = 16
        founders = 4
        mut_rate = 1
        mut_strength = 0.6
        preserve = 0.4
        varispeed_range = 5
        presetMode = 5
    endif
    if inputGrid > 0
        seg_mode = 4
    endif
endproc

# What the main form says is stronger than the preset
procedure formOverPreset
    note$ = ""
    mode = if formMode = 1 then presetMode else formMode - 1 fi
    # Evolution modes: 1 parametric, 2 structural, 3 multi-objective,
    # 4 novelty, 5 interactive
    if mode > 1 and legacyPreset and preset > 1
        note$ = note$ + "NOTE: the preset " + title$ + " describes the parametric engine only; the structural engine uses its Custom values." + newline$
    endif
    if mode = 1 and not legacyPreset
        note$ = note$ + "NOTE: the preset " + title$ + " describes the structural engine only; the parametric engine uses its Custom values." + newline$
        preset = 1
    endif
    if formStrength >= 0
        mut_strength = min (1, formStrength)
    endif
    if formPreserve >= 0
        preserve = min (1, formPreserve)
    endif
    if formVoices > 0
        n_voices = formVoices
        if n_voices > 1 and w_voices = 0 and preset <> 13
            w_voices = 1
        endif
    endif
    if n_voices = 1
        w_voices = 0
        entry_delay = 0
    endif
    # output: 1 best, 2 alternatives, 3 Pareto, 4 journey, 5 family, 6 ancestor
    out_strategy = if formOut = 1 then presetOut else formOut - 1 fi
    if mode = 3 and formOut = 1
        out_strategy = 3
    endif
    if mode = 1
        # v1.7 presets set the size of their population themselves; a number
        # in the form is now stronger (0 = as in v1.7)
        .p# = { 10, 8, 12, 10, 15, 12 }
        legacyPop = if formPop > 0 then formPop else .p# [preset] fi
        legacyGen = if formGen > 0 then formGen else .p# [preset] fi
        if formStrength >= 0 or formPreserve >= 0 or formOut > 1 or output_mode = 2 or formVoices > 0
            note$ = note$ + "NOTE: Mutation strength, Structural preservation, Output strategy, Output mode, Number of voices and Voice spread have no effect in Parametric Evolution." + newline$
        endif
    else
        .pop# = { 12, 20, 36 }
        .gen# = { 10, 20, 40 }
        .fin# = { 3, 5, 8 }
        .arc# = { 20, 40, 80 }
        popN = if formPop > 0 then formPop else .pop# [processing_quality] fi
        genN = if formGen > 0 then formGen else .gen# [processing_quality] fi
        finalists = .fin# [processing_quality]
        archiveMax = .arc# [processing_quality]
    endif
endproc

procedure legacyPresetValues
    # the values v1.7 will use, shown as the starting point of the window
    .s# = { 6, 3, 5, 8, 10, 6 }
    .a# = { 20, 20, 20, 20, 10, 50 }
    .b# = { 180, 180, 180, 180, 80, 250 }
    .x# = { 6, 8, 12, 3, 2, 8 }
    .q# = { 0.25, 0.15, 0.20, 0.45, 0.50, 0.10 }
    effect_strength = .s# [preset]
    min_seg_ms = .a# [preset]
    max_seg_ms = .b# [preset]
    max_crossfade_ms = .x# [preset]
    max_silence_prob = .q# [preset]
endproc

procedure editWindow
    if mode = 1
        @legacyPresetValues
        beginPause: "Parametric Evolution (Legacy): " + title$
            comment: "These replace the values of the preset; its fitness weights stay."
            positive: "Effect strength 1 to 10", effect_strength
            positive: "Min seg ms", min_seg_ms
            positive: "Max seg ms", max_seg_ms
            positive: "Max crossfade ms", max_crossfade_ms
            real: "Max silence prob", max_silence_prob
        .c = endPause: "Cancel", "OK", 2, 1
        if .c = 1
            exitScript ()
        endif
        effect_strength = effect_strength_1_to_10
        legacyEdited = 1
        editStrength = effect_strength
        editMin = min_seg_ms
        editMax = max_seg_ms
        editFade = max_crossfade_ms
        editSilence = max_silence_prob
    else
        beginPause: "Material and variation: " + title$
            optionmenu: "Segmentation", seg_mode
                option: "Fixed duration"
                option: "Variable duration"
                option: "Acoustic events"
                option: "TextGrid (selected with the Sound)"
            positive: "Segment ms", seg_ms
            optionmenu: "Founders", founders
                option: "Motivic"
                option: "Chaotic"
                option: "Coherent"
                option: "Mixture"
            real: "Mutation rate", mut_rate
            optionmenu: "Mutation policy", policy
                option: "Balanced"
                option: "Local"
                option: "Motivic"
                option: "Acoustic"
                option: "Formal"
            optionmenu: "Crossover", cross_type
                option: "Mixed"
                option: "Single point"
                option: "Multi-point"
                option: "Motif"
                option: "Section"
            real: "Crossover rate", cross_rate
            boolean: "Complementary parents", complementary
            real: "Varispeed range semitones", varispeed_range
            real: "Silence probability", silence_prob
            real: "Longest silence s", silence_max
            real: "Overlap ms", overlap_ms
            real: "Recall of ancestors", recall
        .c = endPause: "Cancel", "Next", 2, 1
        if .c = 1
            exitScript ()
        endif
        seg_mode = segmentation
        seg_ms = segment_ms
        mut_rate = mutation_rate
        policy = mutation_policy
        cross_type = crossover
        cross_rate = crossover_rate
        complementary = complementary_parents
        varispeed_range = varispeed_range_semitones
        silence_prob = silence_probability
        silence_max = longest_silence_s
        recall = recall_of_ancestors
        beginPause: "Aims, selection and space: " + title$
            if mode = 3
                comment: "Multi-Objective: contrast, recurrence and diversity compete; they have no aims."
            elsif schedule > 0
                comment: "This preset moves the three aims itself during the evolution."
            else
                real: "Contrast aim 0 to 2", aim_contrast
                real: "Recurrence aim 0 to 1", aim_recurrence
                real: "Diversity aim 0 to 1", aim_diversity
            endif
            optionmenu: "Density shape", density_shape
                option: "Free"
                option: "Stable"
                option: "Increasing"
                option: "Decreasing"
                option: "Arch"
                option: "Alternating"
            real: "Weight identity", w_identity
            real: "Weight contrast", w_contrast
            real: "Weight recurrence", w_recurrence
            real: "Weight diversity", w_diversity
            real: "Weight motif survival", w_motif
            if n_voices > 1
                real: "Weight voice relation", w_voices
                real: "Voice entry delay", entry_delay
            endif
            if mode = 4
                real: "Novelty weight", novelty_weight
            endif
            if mode = 2
                natural: "Rhythmic species", n_species
            endif
            if output_mode = 2
                optionmenu: "Spatial trajectory", trajectory
                    option: "Fixed"
                    option: "Alternation"
                    option: "Divergence"
                    option: "Convergence"
                    option: "Independent drift"
                real: "Spatial mutation", spatial_mutation
            endif
            if out_strategy > 1
                natural: "Number of alternatives or stages", n_alt
            endif
            boolean: "Make tables", make_tables
        .c = endPause: "Cancel", "OK", 2, 1
        if .c = 1
            exitScript ()
        endif
        if schedule = 0 and mode <> 3
            aim_contrast = contrast_aim_0_to_2
            aim_recurrence = recurrence_aim_0_to_1
            aim_diversity = diversity_aim_0_to_1
        endif
        w_identity = weight_identity
        w_contrast = weight_contrast
        w_recurrence = weight_recurrence
        w_diversity = weight_diversity
        w_motif = weight_motif_survival
        if n_voices > 1
            w_voices = weight_voice_relation
            entry_delay = voice_entry_delay
        endif
        if mode = 2
            n_species = rhythmic_species
        endif
        if output_mode = 2
            trajectory = spatial_trajectory
        endif
        if out_strategy > 1
            n_alt = number_of_alternatives_or_stages
        endif
    endif
endproc

###############################################################################
###############################################################################
# STRUCTURAL ENGINE (v2.0)
#
# store## keeps every individual ever made, in the order of birth, and nothing
# in it is changed afterwards: number .id has nF rows, one row per property and
# one column per event. The population, the archives and the family tree are
# lists of numbers.
###############################################################################
###############################################################################

procedure structuralEngine
    clockSum# = zero# (9)
    clockNow = 1
    stopwatch
    writeInfoLine: "=== Genetic Recomposer v2.0 ==="
    modeName$# = { "Parametric (Legacy)", "Structural Evolution", "Multi-Objective Evolution", "Novelty Search", "Interactive Evolution" }
    if note$ <> ""
        appendInfo: note$
    endif
    @checkStructural
    @loadSource
    if random_seed > 0
        random_initializeWithSeedUnsafelyButPredictably (random_seed)
        seedLabel$ = string$ (random_seed)
    else
        random_initializeSafelyAndUnpredictably ()
        seedLabel$ = "unpredictable"
    endif
    @clock: 2
    @segmentSource
    @clock: 3
    @segmentFeatures
    @clock: 1
    @setUpEvolution
    @referencePopulation
    @firstPopulation
    if mode = 5
        @interactiveEvolution
    else
        for gen to genN
            @nextGeneration
        endfor
        genDone = genN
    endif
    @chooseFinal
    @makeOutputs
    @structuralReport
    if draw_visualization
        @clock: 9
        @structuralFigure
        @clock: 1
    endif
    @reportClock
    random_initializeSafelyAndUnpredictably ()
    @cleanUp
    if make_tables
        @makeTables
    endif
    selectObject: finalSound
    if play_result
        Play
    endif
    selectObject: finalSound
    for .i from 2 to nOut
        plusObject: outSound# [.i]
    endfor
endproc

procedure clock: .k
    .t = stopwatch
    clockSum# [clockNow] = clockSum# [clockNow] + .t
    clockNow = .k
endproc

procedure reportClock
    @clock: 1
    appendInfoLine: ""
    appendInfoLine: "TIME (s): total ", fixed$ (sum (clockSum#), 2)
    .n$# = { "other", "segmentation", "features of the segments", "structural evaluation", "genetic operations", "varispeed transformation", "rendering", "acoustic evaluation", "visualization" }
    for .i from 2 to 9
        appendInfoLine: "  ", .n$# [.i], ": ", fixed$ (clockSum# [.i], 2)
    endfor
    appendInfoLine: "  other: ", fixed$ (clockSum# [1], 2)
    appendInfoLine: "  ", nId, " genomes evaluated from their structure; ", renders, " full audio renders; ", analyses, " acoustic analyses"
    appendInfoLine: "  ", madeTrans, " varispeed transformations, ", cacheHits, " cache hits"
endproc

procedure stopRun: .t$
    @cleanUp
    exitScript: .t$
endproc

procedure cleanUp
    for .i to nTemp
        nocheck removeObject: temp_id [.i]
    endfor
    nTemp = 0
    @emptyTransCache
endproc

procedure keepTemp: .id
    nTemp += 1
    temp_id [nTemp] = .id
endproc

procedure checkStructural
    nTemp = 0
    nTrans = 0
    renders = 0
    analyses = 0
    madeTrans = 0
    cacheHits = 0
    nPicked = 0
    if praatVersion < 6400
        exitScript: "The structural engine needs Praat 6.4 or newer; Parametric Evolution (Legacy) also runs in older versions."
    endif
    if target_duration_s < 0.5 or (target_duration_s < 1 and (out_strategy = 4 or out_strategy = 5)) or target_duration_s > 600
        exitScript: "Target duration must be between 0.5 (Journey and Family Portrait: 1) and 600 s for the structural engine (got ", target_duration_s, ")."
    endif
    if random_seed < 0
        exitScript: "Random seed must be 0 (unpredictable) or a positive integer (got ", random_seed, ")."
    endif
    if popN < 2 or popN > 200
        exitScript: "Population size must be between 2 and 200 (got ", popN, ")."
    endif
    if genN < 1 or genN > 400
        exitScript: "Generations must be between 1 and 400 (got ", genN, ")."
    endif
    if n_voices < 1 or n_voices > 6
        exitScript: "Number of voices must be between 1 and 6 (got ", n_voices, ")."
    endif
    if seg_mode = 4 and inputGrid = 0
        exitScript: "TextGrid segmentation: select one TextGrid together with the Sound."
    endif
    @limit: voice_spread, 0, 1, "Voice spread"
    voice_spread = limit.v
    @limit: mut_rate, 0, 1, "Mutation rate"
    mut_rate = limit.v
    @limit: mut_strength, 0, 1, "Mutation strength"
    mut_strength = limit.v
    @limit: preserve, 0, 1, "Structural preservation"
    preserve = limit.v
    @limit: cross_rate, 0, 1, "Crossover rate"
    cross_rate = limit.v
    @limit: varispeed_range, 0, 24, "Varispeed range"
    varispeed_range = limit.v
    @limit: silence_prob, 0, 1, "Silence probability"
    silence_prob = limit.v
    @limit: silence_max, 0, 5, "Longest silence"
    silence_max = limit.v
    @limit: overlap_ms, 0, 500, "Overlap"
    overlap_ms = limit.v
    @limit: seg_ms, 15, 5000, "Segment duration (ms)"
    seg_ms = limit.v
    @limit: recall, 0, 1, "Recall of ancestors"
    recall = limit.v
    @limit: aim_contrast, 0, 2, "Contrast aim"
    aim_contrast = limit.v
    @limit: aim_recurrence, 0, 1, "Recurrence aim"
    aim_recurrence = limit.v
    @limit: aim_diversity, 0, 1, "Diversity aim"
    aim_diversity = limit.v
    @limit: novelty_weight, 0, 1, "Novelty weight"
    novelty_weight = limit.v
    @limit: spatial_mutation, 0, 1, "Spatial mutation"
    spatial_mutation = limit.v
    @limit: entry_delay, 0, 0.2, "Voice entry delay"
    entry_delay = limit.v
    @limit: n_species, 1, min (4, floor (popN / 2)), "Rhythmic species"
    n_species = limit.v
    @limit: n_alt, 1, 12, "Number of alternatives or stages"
    n_alt = limit.v
    if n_species > 1 and (mode = 3 or mode = 5)
        appendInfoLine: "NOTE: rhythmic species are not used in ", modeName$# [mode], "."
        n_species = 1
    endif
    # rhythm is an aim only where species differ in it
    w_rhythm = if n_species > 1 then 2 else 0 fi
    w_density = if density_shape > 1 then 1 else 0 fi
    weight# = { w_identity, w_contrast, w_recurrence, w_diversity, w_density, w_rhythm, w_motif, w_voices }
    for .i to 8
        weight# [.i] = max (0, weight# [.i])
    endfor
    if sum (weight#) = 0
        exitScript: "All weights are 0: there is nothing to select for."
    endif
    objName$# = { "identity", "contrast", "recurrence", "diversity", "density", "rhythm", "motifs", "voices" }
    spatial = output_mode = 2 and voice_spread > 0
    if output_mode = 1 and voice_spread > 0 and n_voices > 1
        appendInfoLine: "NOTE: Voice spread is heard only with Output mode = Stereo."
    endif
endproc

procedure limit: .v, .lo, .hi, .name$
    if .v < .lo or .v > .hi
        appendInfoLine: "NOTE: ", .name$, " = ", .v, " was limited to the range ", .lo, " to ", .hi, "."
        .v = max (.lo, min (.hi, .v))
    endif
endproc

# ------------------------------------------------------------------------------
# Source, segments, descriptors
# ------------------------------------------------------------------------------

procedure loadSource
    selectObject: inputSound
    inputDuration = Get total duration
    fs = Get sampling frequency
    n_ch = Get number of channels
    srcN = Get number of samples
    if inputDuration < 0.07
        exitScript: "Input sound is too short to analyse (", fixed$ (inputDuration, 3), " s; at least 0.07 s is needed)."
    endif
    .rms = Get root-mean-square: 0, 0
    if .rms = undefined or .rms < 1e-6
        exitScript: "Input sound appears to be silent (RMS ~ 0); there is no material to recompose."
    endif
    src_id = Copy: "gr_source"
    @keepTemp: src_id
    Scale times to: 0, srcN / fs
    # the same rule as v1.7: analyse the channel mix, or the strongest channel
    # if the channels cancel each other
    analysisChannel = 0
    if n_ch > 1
        .best = -1
        for .c to n_ch
            selectObject: src_id
            .t = Extract one channel: .c
            .r = Get root-mean-square: 0, 0
            removeObject: .t
            if .r > .best
                .best = .r
                .ch = .c
            endif
        endfor
        selectObject: src_id
        .t = Convert to mono
        .r = Get root-mean-square: 0, 0
        removeObject: .t
        if .r < 0.1 * .best
            analysisChannel = .ch
        endif
    endif
    @analysisCopy: src_id
    mono_id = analysisCopy.id
    @keepTemp: mono_id
    selectObject: mono_id
    srcPeak = Get absolute extremum: 0, 0, "None"
    # Journey and Family Portrait join several whole structures, so each of
    # them gets an equal part of the target duration (at least 0.5 s)
    totalN = round (target_duration_s * fs)
    stageN = max (2, n_alt)
    tN = totalN
    if out_strategy = 4 or out_strategy = 5
        stageN = max (2, min (stageN, floor (target_duration_s / 0.5)))
        tN = floor (totalN / stageN)
        appendInfoLine: "Each of the ", stageN, " stages is a whole structure of ", fixed$ (tN / fs, 2), " s."
    endif
    gDur = tN / fs
    # The analysis floor (noise, RMS 50 dB below the peak) is the same for the source and
    # for every render. It has its own fixed seed.
    random_initializeWithSeedUnsafelyButPredictably (271828)
    .n = max (tN, srcN)
    floor_id = Create Sound from formula: "gr_floor", 1, 0, .n / fs, fs, "randomGauss (0, " + string$ (srcPeak * 0.0033) + ")"
    @keepTemp: floor_id
endproc

procedure analysisCopy: .snd
    selectObject: .snd
    .c = Get number of channels
    if .c = 1
        .id = Copy: "gr_mono"
    elsif analysisChannel > 0
        .id = Extract one channel: if .c = n_ch then analysisChannel else 2 - (analysisChannel mod 2) fi
    else
        .id = Convert to mono
    endif
endproc

# Boundaries of the segments, in samples: segA# (first) and segN# (number)
procedure segmentSource
    .l = seg_ms / 1000 * fs
    # at least about 8 segments, not shorter than 15 ms
    if seg_mode < 4 and srcN / .l < 8
        .new = max (0.015 * fs, srcN / 8)
        appendInfoLine: "NOTE: the source is short: segments of ", fixed$ (.new / fs * 1000, 0), " ms instead of ", fixed$ (seg_ms, 0), " ms."
        .l = .new
    endif
    # at most 320 events per voice are expected
    if seg_mode < 4 and tN / (.l * 0.85) > 320
        .new = tN / 320 / 0.85
        if .new > srcN / 8
            .new = max (.l, srcN / 8)
        endif
        if .new > .l
            appendInfoLine: "NOTE: segments of ", fixed$ (.new / fs * 1000, 0), " ms instead of ", fixed$ (seg_ms, 0), " ms, so that ", fixed$ (tN / fs, 1), " s stay within the event limit."
            .l = .new
        endif
    endif
    .cut# = zero# (20000)
    .n = 0
    if seg_mode = 1
        .k = max (1, floor (srcN / .l + 0.5))
        for .i to min (19999, .k - 1)
            .cut# [.i] = round (.i * .l)
            .n = .i
        endfor
    elsif seg_mode = 2
        .x = 0
        repeat
            .x += .l * randomUniform (0.5, 1.5)
            if .x < srcN - 0.4 * .l
                .n += 1
                .cut# [.n] = round (.x)
            endif
        until .x >= srcN - 0.4 * .l or .n >= 19998
    elsif seg_mode = 3
        @eventCuts: .l
        .n = eventCuts.n
        for .i to .n
            .cut# [.i] = eventCuts.c# [.i]
        endfor
    endif
    nSeg = 0
    .a# = zero# (20001)
    .b# = zero# (20001)
    if seg_mode < 4
        .prev = 0
        for .i to .n + 1
            .to = if .i > .n then srcN else .cut# [.i] fi
            if .to - .prev >= 0.01 * fs
                nSeg += 1
                .a# [nSeg] = .prev + 1
                .b# [nSeg] = .to
                .prev = .to
            endif
        endfor
        if nSeg > 0
            .b# [nSeg] = srcN
        endif
    else
        @gridCuts
        nSeg = gridCuts.n
        for .i to nSeg
            .a# [.i] = gridCuts.a# [.i]
            .b# [.i] = gridCuts.b# [.i]
        endfor
    endif
    segFound = nSeg
    # leave out segments without material (50 dB below the strongest), unless
    # that leaves fewer than four
    .r# = zero# (max (1, nSeg))
    for .i to nSeg
        selectObject: src_id
        .r# [.i] = Get root-mean-square: (.a# [.i] - 1) / fs, .b# [.i] / fs
        if .r# [.i] = undefined
            .r# [.i] = 0
        endif
    endfor
    .lim = if nSeg > 0 then max (.r#) * 0.00316 else 0 fi
    .keep = 0
    for .i to nSeg
        .keep += .r# [.i] > .lim
    endfor
    if .keep < min (4, nSeg)
        .lim = -1
        .keep = nSeg
    endif
    # at most 240 segments, taken evenly
    .step = max (1, .keep / 240)
    segA# = zero# (min (240, max (1, .keep)))
    segN# = segA#
    segOrig# = segA#
    .seen = 0
    .m = 0
    for .i to nSeg
        if .r# [.i] > .lim
            .seen += 1
            if .seen > .m * .step and .m < 240
                .m += 1
                segA# [.m] = .a# [.i]
                segN# [.m] = .b# [.i] - .a# [.i] + 1
                segOrig# [.m] = .i
            endif
        endif
    endfor
    nSeg = .m
    segActive = .keep
    if nSeg < 2
        @stopRun: "The segmentation found fewer than two usable segments. Use shorter segments or another segmentation."
    endif
    meanSeg = mean (segN#)
    if tN / meanSeg > 1200
        @stopRun: "The segments are too short for this target duration (more than 1200 events per voice). Use longer segments or a shorter target."
    endif
    .names$# = { "fixed duration", "variable duration", "acoustic events", "TextGrid" }
    appendInfoLine: "Segments: ", nSeg, " in the pool (", .names$# [seg_mode], ", mean ", fixed$ (meanSeg / fs * 1000, 0), " ms); found ", segFound, ", with material ", segActive
endproc

# Cuts just before rises of the intensity; long stretches are divided
procedure eventCuts: .l
    .c# = zero# (20000)
    .n = 0
    selectObject: mono_id
    .int = noprogress nowarn To Intensity: 100, 0.005, "yes"
    .nf = Get number of frames
    .max = Get maximum: 0, 0, "None"
    .v# = zero# (.nf)
    .t# = zero# (.nf)
    for .i to .nf
        .v# [.i] = Get value in frame: .i
        .t# [.i] = Get time from frame number: .i
        if .v# [.i] = undefined
            .v# [.i] = .max - 60
        endif
        .v# [.i] = max (.v# [.i], .max - 50)
    endfor
    removeObject: .int
    # rise over 30 ms
    .rise# = zero# (.nf)
    for .i from 7 to .nf
        .rise# [.i] = .v# [.i] - .v# [.i - 6]
    endfor
    .prev = 0
    for .i from 8 to .nf - 1
        if .rise# [.i] >= 6
            if .rise# [.i] >= .rise# [.i - 1] and .rise# [.i] > .rise# [.i + 1]
                .x = round (.t# [.i - 6] * fs)
                if .x - .prev >= 0.35 * .l and srcN - .x >= 0.35 * .l and .n < 9999
                    @divide: .prev, .x, .l
                    .n += 1
                    .c# [.n] = .x
                    .prev = .x
                endif
            endif
        endif
    endfor
    .onsets = .n
    @divide: .prev, srcN, .l
endproc

procedure divide: .from, .to, .l
    .k = floor ((.to - .from) / (2 * .l)) + 1
    if .k > 1
        for .j to .k - 1
            if eventCuts.n < 19990
                eventCuts.n += 1
                eventCuts.c# [eventCuts.n] = round (.from + .j * (.to - .from) / .k)
            endif
        endfor
    endif
endproc

# Labelled intervals of the first interval tier; all intervals if none has text
procedure gridCuts
    selectObject: inputGrid
    .tiers = Get number of tiers
    .tier = 0
    for .i to .tiers
        .is = Is interval tier: .i
        if .is and .tier = 0
            .tier = .i
        endif
    endfor
    if .tier = 0
        @stopRun: "The TextGrid has no interval tier."
    endif
    selectObject: inputSound
    .t0 = Get start time
    selectObject: inputGrid
    .m = Get number of intervals: .tier
    .labelled = 0
    for .i to .m
        .s$ = Get label of interval: .tier, .i
        .labelled += .s$ <> ""
    endfor
    .n = 0
    .a# = zero# (min (20000, .m))
    .b# = .a#
    for .i to min (20000, .m)
        .s$ = Get label of interval: .tier, .i
        if .s$ <> "" or .labelled = 0
            .x = Get start time of interval: .tier, .i
            .y = Get end time of interval: .tier, .i
            .x = max (1, round ((.x - .t0) * fs) + 1)
            .y = min (srcN, round ((.y - .t0) * fs))
            if .y - .x >= 0.01 * fs
                .n += 1
                .a# [.n] = .x
                .b# [.n] = .y
            endif
        endif
    endfor
endproc

# Cumulative sums over the frames of 12 MFCCs and c0 (level), so that the mean
# of any stretch is one subtraction. Row .k, column .j + 1 = sum of frames 1...j
procedure frameSums: .snd
    analyses += 1
    @analysisCopy: .snd
    .m = analysisCopy.id
    selectObject: .m
    Formula: "self + object [" + string$ (floor_id) + ", col]"
    .mf = noprogress nowarn To MFCC: 12, 0.015, 0.005, 100, 100, 8000
    .nf = Get number of frames
    .t1 = Get time from frame number: 1
    .s## = zero## (13, .nf + 1)
    .c# = zero# (.nf)
    for .j to .nf
        .c# [.j] = Get c0 value in frame: .j
    endfor
    .mt = To Matrix
    .ok = 1
    for .k to 13
        selectObject: .mt
        if .k <= 12
            .r# = Get all values in row: .k
        else
            .r# = .c#
        endif
        if sum (.r#) = undefined
            .ok = 0
        else
            .a = 0
            for .j to .nf
                .a += .r# [.j]
                .s## [.k, .j + 1] = .a
            endfor
        endif
    endfor
    removeObject: .m, .mf, .mt
endproc

# Mean of the frames of a stretch given in samples; needs frameSums
procedure stretch: .from, .to
    .a = ceiling (((.from - 0.5) / fs - frameSums.t1) / 0.005) + 1
    .b = floor (((.to - 0.5) / fs - frameSums.t1) / 0.005) + 1
    .a = max (1, min (frameSums.nf, .a))
    .b = max (1, min (frameSums.nf, .b))
    if .b < .a
        .a = max (1, min (frameSums.nf, round ((((.from + .to) / 2) / fs - frameSums.t1) / 0.005) + 1))
        .b = .a
    endif
    .v# = (col# (frameSums.s##, .b + 1) - col# (frameSums.s##, .a)) / (.b - .a + 1)
    .v# = .v# * featScale#
endproc

# Descriptors: 12 MFCC means (one block) and the level, scaled once from the
# pool: the block by its total standard deviation, the level by its own (at
# least 4 dB) with half the weight. What varispeed and gain do to these
# descriptors is measured on six segments of this source: byShift# is the change
# per semitone, byGain# per dB. An event is then estimated as
#     features of its segment + semitones * byShift# + dB * byGain#
# Finally everything is divided by the median distance of two random events (any
# segment, transpositions within the range), so that 1 is a typical difference
# between two events of this run.
procedure segmentFeatures
    featScale# = zero# (13) + 1
    c0perDB = 38
    @frameSums: src_id
    if not frameSums.ok
        @stopRun: "The acoustic analysis of the source failed; nothing can be compared."
    endif
    .f## = zero## (nSeg, 13)
    for .i to nSeg
        @stretch: segA# [.i], segA# [.i] + segN# [.i] - 1
        for .k to 13
            .f## [.i, .k] = stretch.v# [.k]
        endfor
    endfor
    # the source itself, whole and in 6 parts (scaled below)
    @stretch: 1, srcN
    srcMean# = stretch.v#
    .t## = zero## (6, 13)
    for .p to 6
        @stretch: round ((.p - 1) * srcN / 6) + 1, round (.p * srcN / 6)
        for .k to 13
            .t## [.p, .k] = stretch.v# [.k]
        endfor
    endfor
    .block = 0
    for .k to 12
        .c# = col# (.f##, .k)
        .block += norm (.c# - mean (.c#)) ^ 2 / nSeg
    endfor
    .block = sqrt (.block)
    .c# = col# (.f##, 13)
    .level = norm (.c# - mean (.c#)) / sqrt (nSeg)
    for .k to 12
        featScale# [.k] = if .block > 1e-6 then 1 / .block else 0 fi
    endfor
    featScale# [13] = 0.5 / max (.level, 4 * c0perDB)
    .scale# = featScale#
    @calibrateChanges
    # median distance of two random events
    .m = 1500
    .d# = zero# (.m)
    for .j to .m
        .a = randomInteger (1, nSeg)
        .b = randomInteger (1, nSeg - 1)
        .b += .b >= .a
        .st = randomUniform (-0.5, 0.5) * varispeed_range
        .d# [.j] = norm ((row# (.f##, .a) - row# (.f##, .b)) * .scale# + .st * byShift#)
    endfor
    .s# = sort# (.d#)
    .med = .s# [ceiling (.m / 2)]
    flatPool = .med < 1e-6
    if flatPool
        appendInfoLine: "NOTE: all segments have the same descriptors; contrast and identity cannot guide the selection here."
        .med = 1
    endif
    featScale# = .scale# / .med
    byShift# = byShift# / .med
    byGain# = byGain# / .med
    srcMean# = srcMean# * featScale#
    srcTraj## = zero## (6, 13)
    for .p to 6
        for .k to 13
            srcTraj## [.p, .k] = .t## [.p, .k] * featScale# [.k]
        endfor
    endfor
    feat## = zero## (nSeg, 13)
    for .i to nSeg
        .r# = row# (.f##, .i) * featScale#
        for .k to 13
            feat## [.i, .k] = .r# [.k]
        endfor
    endfor
    # distances between all segments
    dist## = zero## (nSeg, nSeg)
    for .a to nSeg - 1
        .ra# = row# (feat##, .a)
        for .b from .a + 1 to nSeg
            .x = norm (.ra# - row# (feat##, .b))
            dist## [.a, .b] = .x
            dist## [.b, .a] = .x
        endfor
    endfor
endproc

# Regression of the descriptors on semitones and on dB, over six segments
procedure calibrateChanges
    byShift# = zero# (13)
    byGain# = zero# (13)
    .n = min (6, nSeg)
    .s = varispeed_range / 2
    .floorN = max (tN, srcN)
    .m = 0
    .g = 0
    for .i to .n
        .seg = 1 + round ((.i - 0.5) / .n * (nSeg - 1))
        for .j to 3
            .st = if .j = 1 then .s else if .j = 2 then -.s else 0 fi fi
            .st = round (4 * .st) / 4
            if (.st <> 0 or .j = 3) and segN# [.seg] / 2 ^ (.st / 12) < .floorN and segN# [.seg] > 0.02 * fs
                @transformed: .seg, .st
                .len = transformed.n
                for .way to if .j = 3 then 2 else 1 fi
                    selectObject: src_id
                    # at least 50 ms, for the analysis window
                    .x = Create Sound from formula: "calibration", n_ch, 0, max (.len, min (.floorN, round (0.05 * fs))) / fs, fs, "0"
                    Formula: "object [" + string$ (transformed.id) + ", row, col + " + string$ (transformed.shift) + "] * " + if .way = 2 then "0.5" else "1" fi
                    @frameSums: .x
                    @stretch: 1, .len
                    removeObject: .x
                    if frameSums.ok
                        if .j < 3
                            byShift# = byShift# + stretch.v# * .st
                            .m += .st ^ 2
                        else
                            byGain# = byGain# + stretch.v# * if .way = 2 then -1 else 1 fi
                            .g += .way = 2
                        endif
                    endif
                endfor
            endif
        endfor
    endfor
    if .m > 0
        byShift# = byShift# / .m
    endif
    if .g > 0
        byGain# = byGain# / (.g * 6.0206)
    endif
endproc

# ------------------------------------------------------------------------------
# The genome
#
# One event = one column with 11 properties:
#   1 segment          identity of the source segment (1...nSeg), never an object
#   2 varispeed        semitones, in steps of 0.25
#   3 gain             dB
#   4 position         -1...1, inherited; used with Output mode = Stereo
#   5 link             what follows: > 0 silence in s, < 0 overlap in s
#   6 part             the share of the segment that is used, from its start
#   7 voice
#   8 origin           1 parent A, 2 parent B, 3 ancestor, 4 new, 5 other voice
#   9 operator         the mutation that changed it last at birth (0 = none)
#  10 event number     inherited with the event; a new event gets a new number
#  11 motif tag        10 * motif + place in the motif; 0 = no motif
# Onset and duration are never stored: @decode computes them.
# ------------------------------------------------------------------------------

procedure setUpEvolution
    nF = 11
    @clock: 5
    maxShift = varispeed_range
    minLen = round (0.012 * fs)
    overlapMax = overlap_ms / 1000
    expected = max (4, tN / (meanSeg * 0.8))
    voiceCap = min (2400, ceiling (expected * 1.8) + 24)
    cap = voiceCap * n_voices
    refN = 30
    maxId = popN * (genN + 1) + refN + genN + 4
    # what one genome costs: about 100 bytes per event
    if maxId * nF * cap * 8 > 1.2e9
        @stopRun: "This run would need about " + fixed$ (maxId * nF * cap * 8 / 1e9, 1) + " GB for its genomes. Use a smaller population, fewer generations, longer segments or a shorter target."
    endif
    store## = zero## (maxId * nF, cap)
    nId = 0
    firstId = 1
    genomeN# = zero# (maxId)
    # a copy of what @decode found, for the crossover only
    onset## = zero## (maxId, cap)
    voiceN## = zero## (maxId, n_voices)
    born# = zero# (maxId)
    parA# = zero# (maxId)
    parB# = zero# (maxId)
    # share of events taken over unchanged; the parent that gave most
    kept# = zero# (maxId)
    mainPar# = zero# (maxId)
    species# = zero# (maxId) + 1
    # structure: how often each pair of neighbours occurs, in 512 classes
    nBins = 512
    bins## = zero## (maxId, nBins)
    nMea = 20
    mea## = zero## (maxId, nMea)
    den## = zero## (maxId, 8)
    voiceGap# = zero# (maxId)
    nBeh = 11
    beh## = zero## (maxId, nBeh)
    behScale# = zero# (nBeh) + 1
    excess# = zero# (maxId)
    fit# = zero# (maxId)
    qual# = zero# (maxId)
    nov# = zero# (maxId)
    obj## = zero## (maxId, 8)
    eventNo = 0
    # the motifs of the founders
    motCap = 3 * (popN + refN + genN + 2)
    nMot = 0
    motLen# = zero# (motCap)
    motSeg## = zero## (motCap, 5)
    nOp = 17
    opName$# = { "replace", "repeat", "delete", "insert", "swap", "spacing", "duplicate motif", "move motif", "vary motif", "varispeed", "gain", "position", "contrasting section", "recall ancestor", "density", "fragment", "imitate voice" }
    opCount# = zero# (nOp)
    crossCount# = zero# (5)
    repairTrim = 0
    repairSpace = 0
    repairGroup = 0
    repairShort = 0
    # history, one row per generation 0...genN
    hist## = zero## (genN + 1, 16)
    memory# = zero# (genN + 1)
    nMemory = 0
    arch# = zero# (archiveMax)
    nArch = 0
    @speciesAims
    @clock: 1
endproc

procedure speciesAims
    # events per second of one voice when segments simply follow each other.
    # The slowest aim needs about 38% silence, inside the limit of 45%.
    .r = fs / meanSeg
    spRate# = zero# (4) + .r
    spVary# = zero# (4) + 0.5
    if n_species = 2
        spRate# = { 0.65 * .r, 1.8 * .r, .r, .r }
        spVary# = { 0.9, 0.3, 0.5, 0.5 }
    elsif n_species = 3
        spRate# = { 0.62 * .r, 1.1 * .r, 2.2 * .r, .r }
        spVary# = { 0.9, 0.35, 0.6, 0.5 }
    elsif n_species = 4
        spRate# = { 0.62 * .r, 1.0 * .r, 1.6 * .r, 2.5 * .r }
        spVary# = { 0.9, 0.3, 0.8, 0.4 }
    endif
endproc

# w## holds one voice while it is being built, wN events; p## holds the
# material (parents); ix# says which columns of p## to take.

procedure newEvent: .i, .seg
    eventNo += 1
    for .f to nF
        w## [.f, .i] = 0
    endfor
    w## [1, .i] = .seg
    w## [6, .i] = 1
    w## [8, .i] = 4
    w## [10, .i] = eventNo
    @newLink
    w## [5, .i] = newLink.x
endproc

procedure newLink
    if randomUniform (0, 1) < silence_prob and silence_max > 0
        .x = 0.02 + (silence_max - 0.02) * randomUniform (0, 1) ^ 2
    else
        .x = -overlapMax * randomUniform (0.3, 1)
    endif
endproc

procedure startVoice
    w## = zero## (nF, voiceCap + 40)
    wN = 0
endproc

procedure gather
    w## = zero## (nF, voiceCap + 40)
    wN = min (ixN, voiceCap + 40)
    for .f to nF
        for .i to wN
            w## [.f, .i] = p## [.f, ix# [.i]]
        endfor
    endfor
endproc

procedure ixClear
    ix# = zero# (3 * voiceCap + 200)
    ixN = 0
endproc

procedure ixAdd: .a, .b
    for .j from .a to .b
        if ixN < size (ix#)
            ixN += 1
            ix# [ixN] = .j
        endif
    endfor
endproc

# Take one voice of a stored genome into p##, from column .off + 1 on
procedure loadVoice: .id, .v, .off
    .from = 0
    for .j to .v - 1
        .from += voiceN## [.id, .j]
    endfor
    .n = voiceN## [.id, .v]
    for .f to nF
        .r# = row# (store##, (.id - 1) * nF + .f)
        for .i to .n
            p## [.f, .off + .i] = .r# [.from + .i]
        endfor
    endfor
endproc

procedure openGenome: .birth, .a, .b
    nId += 1
    newId = nId
    born# [newId] = .birth
    parA# [newId] = .a
    parB# [newId] = .b
endproc

# Append w## to the new genome as its voice .v
procedure closeVoice: .v
    .n0 = genomeN# [newId]
    for .f to nF
        .row = (newId - 1) * nF + .f
        for .i to wN
            store## [.row, .n0 + .i] = w## [.f, .i]
        endfor
    endfor
    for .i to wN
        store## [(newId - 1) * nF + 7, .n0 + .i] = .v
    endfor
    genomeN# [newId] = .n0 + wN
    voiceN## [newId, .v] = wN
endproc

# Number of output samples of a segment after varispeed
procedure lengthOf: .seg, .st
    .n = segN# [.seg]
    if .st <> 0
        .n = round (.n / 2 ^ (.st / 12))
    endif
endproc

# Onsets and lengths of the events in w##, in samples
procedure timeW: .v
    wOn# = zero# (max (1, wN) + 1)
    wLen# = zero# (max (1, wN) + 1)
    .t = round (entry_delay * (.v - 1) * tN)
    for .i to wN
        @lengthOf: w## [1, .i], w## [2, .i]
        wLen# [.i] = max (min (minLen, lengthOf.n), round (lengthOf.n * w## [6, .i]))
    endfor
    for .i to wN
        wOn# [.i] = .t
        if .i < wN
            .t += wLen# [.i] + round (max (w## [5, .i] * fs, -0.4 * min (wLen# [.i], wLen# [.i + 1])))
        else
            .t += wLen# [.i]
        endif
    endfor
    wEnd = .t
endproc

# Is the join before event .i inside a complete motif?
procedure insideMotif: .i
    .yes = 0
    if .i > 1 and .i <= wN
        .t = w## [11, .i]
        if .t mod 10 > 1
            .yes = w## [11, .i - 1] = .t - 1
        endif
    endif
endproc

# The motif around event .i: from .a to .b
procedure motifAt: .i
    .a = .i
    @insideMotif: .a
    while insideMotif.yes
        .a -= 1
        @insideMotif: .a
    endwhile
    .b = .i
    @insideMotif: .b + 1
    while insideMotif.yes
        .b += 1
        @insideMotif: .b + 1
    endwhile
endproc

# A place where new events may be put (before event .i), or the genome may be
# cut. Inside a motif it moves to the start of the motif with the probability
# given by Structural preservation.
procedure cutPlace: .i
    @insideMotif: .i
    if insideMotif.yes and randomUniform (0, 1) < preserve
        @motifAt: .i
        .i = motifAt.a
    endif
endproc

# An event that may be changed. Events of a motif are spared with the
# probability given by Structural preservation; 0 = none found.
procedure pickEvent
    .i = 0
    .try = 0
    while .i = 0 and .try < 8 and wN > 0
        .try += 1
        .j = randomInteger (1, wN)
        if w## [11, .j] = 0 or randomUniform (0, 1) >= preserve
            .i = .j
        endif
    endwhile
endproc

# A group of neighbours: a whole motif if there is one here (more often with
# high preservation), else 3 to 5 events
procedure pickGroup
    .a = randomInteger (1, max (1, wN))
    .b = .a
    .try = 0
    while w## [11, .a] = 0 and .try < 6 and randomUniform (0, 1) < preserve
        .try += 1
        .a = randomInteger (1, wN)
    endwhile
    if w## [11, .a] > 0 and randomUniform (0, 1) < 0.4 + 0.6 * preserve
        @motifAt: .a
        .a = motifAt.a
        .b = motifAt.b
    else
        .b = min (wN, .a + randomInteger (2, 4))
        .a = max (1, min (.a, .b - 2))
    endif
endproc

# ------------------------------------------------------------------------------
# Repair: limits and exact duration, keeping what was inherited
# ------------------------------------------------------------------------------

procedure repairVoice: .v
    for .i to wN
        w## [2, .i] = max (-maxShift, min (maxShift, round (4 * w## [2, .i]) / 4))
        w## [3, .i] = max (-18, min (6, w## [3, .i]))
        w## [4, .i] = max (-1, min (1, w## [4, .i]))
        w## [5, .i] = max (-overlapMax, min (max (silence_max, 0) * 2, w## [5, .i]))
        w## [6, .i] = max (0.1, min (1, w## [6, .i]))
    endfor
    if wN > voiceCap
        wN = voiceCap
        repairTrim += 1
    endif
    @timeW: .v
    # 1. nearly long enough: stretch the silences that are there
    if wEnd < tN and tN - wEnd < 0.05 * tN
        .s = 0
        for .i to wN - 1
            .s += max (0, w## [5, .i])
        endfor
        .f = 1 + (tN - wEnd + 1) / fs / max (.s, 1e-9)
        if .f <= 1.5
            for .i to wN - 1
                if w## [5, .i] > 0
                    w## [5, .i] = w## [5, .i] * .f
                endif
            endfor
            repairSpace += 1
            @timeW: .v
        endif
    endif
    # 2. too short: repeat coherent groups of this same voice at the end;
    # 3. too long: drop events that start after the end; the last one is cut
    .try = 0
    .round = 0
    repeat
        .round += 1
        while wEnd < tN and wN < voiceCap and .try < 400 and wN > 0
            .try += 1
            @pickGroup
            for .j from pickGroup.a to pickGroup.b
                if wN < voiceCap
                    wN += 1
                    for .f to nF
                        w## [.f, wN] = w## [.f, .j]
                    endfor
                endif
            endfor
            repairGroup += 1
            @timeW: .v
        endwhile
        .n = wN
        while wN > 1 and wOn# [wN] > tN - minLen
            wN -= 1
        endwhile
        if wN < .n
            repairTrim += 1
            # the silence before the first dropped event may not become a tail
            .gap = tN - (wOn# [wN] + wLen# [wN])
            if .gap > 0.02 * fs
                wN += 1
                w## [5, wN - 1] = -0.3 * overlapMax
                repairSpace += 1
            endif
        endif
        @timeW: .v
    until wEnd >= tN - 0.02 * fs or .round = 4
    if wEnd < tN - 0.02 * fs
        repairShort += 1
    endif
endproc

# ------------------------------------------------------------------------------
# Founders
# ------------------------------------------------------------------------------

procedure founder: .style, .birth
    @clock: 5
    @openGenome: .birth, 0, 0
    if .style = 4
        .style = randomInteger (1, 3)
    endif
    @startVoice
    if .style = 2
        # chaotic: every event drawn by itself
        while wN < min (voiceCap, ceiling (expected * 1.3))
            wN += 1
            @newEvent: wN, randomInteger (1, nSeg)
            w## [2, wN] = randomUniform (-maxShift, maxShift)
            w## [6, wN] = randomUniform (0.4, 1)
            w## [3, wN] = randomUniform (-6, 0)
        endwhile
    elsif .style = 3
        # coherent: a few long runs in the order of the source, coming back
        .k = max (1, min (3, floor (nSeg / 4)))
        for .j to .k
            .start [.j] = randomInteger (1, nSeg)
        endfor
        .run = max (3, min (min (nSeg, floor (expected / 3)), randomInteger (5, 9)))
        .j = 0
        while wN < min (voiceCap, ceiling (expected * 1.3))
            .j = .j mod .k + 1
            for .q to .run
                if wN < voiceCap
                    wN += 1
                    @newEvent: wN, (.start [.j] + .q - 2) mod nSeg + 1
                endif
            endfor
        endwhile
    else
        # motivic: three motifs of 3 to 5 events, stated between free events
        .m0 = nMot
        for .j to 3
            nMot += 1
            motLen# [nMot] = randomInteger (3, 5)
            .s = randomInteger (1, nSeg)
            .shift [.j] = if randomUniform (0, 1) < 0.5 then 0 else round (4 * randomUniform (-maxShift, maxShift) / 2) / 4 fi
            for .q to motLen# [nMot]
                motSeg## [nMot, .q] = .s
                .s = if randomUniform (0, 1) < 0.6 then .s mod nSeg + 1 else randomInteger (1, nSeg) fi
            endfor
            for .q to 5
                @newLink
                .link [.j, .q] = newLink.x
            endfor
        endfor
        while wN < min (voiceCap - 8, ceiling (expected * 1.3))
            .j = randomInteger (1, 3)
            for .q to motLen# [.m0 + .j]
                wN += 1
                @newEvent: wN, motSeg## [.m0 + .j, .q]
                w## [2, wN] = .shift [.j]
                w## [5, wN] = .link [.j, .q]
                w## [11, wN] = 10 * (.m0 + .j) + .q
            endfor
            for .q to randomInteger (0, 3)
                wN += 1
                @newEvent: wN, randomInteger (1, nSeg)
            endfor
        endwhile
    endif
    if n_species > 1 and founderSpecies > 0
        # a species starts near its own pace: longer gaps or shorter events
        .x = spRate# [founderSpecies] * meanSeg / fs
        for .i to wN
            if .x > 1.3
                w## [6, .i] = randomUniform (0.8, 1.2) / .x
            elsif .x < 0.8
                w## [5, .i] = max (0, w## [5, .i]) + (1 / .x - 1) * meanSeg / fs * randomUniform (0, 1.4)
            endif
        endfor
    endif
    @repairVoice: 1
    @closeVoice: 1
    # further voices: transposed, slightly changed copies of the first one
    for .v from 2 to n_voices
        p## = zero## (nF, voiceCap)
        @loadVoice: newId, 1, 0
        @ixClear
        @ixAdd: 1, voiceN## [newId, 1]
        @gather
        .t = round (4 * randomUniform (-maxShift, maxShift)) / 4
        for .i to wN
            w## [2, .i] = w## [2, .i] + .t
        endfor
        childOf = newId
        for .q to 3
            @mutateOnce: .v
        endfor
        for .i to wN
            w## [8, .i] = 4
            w## [9, .i] = 0
        endfor
        @repairVoice: .v
        @closeVoice: .v
    endfor
    mainPar# [newId] = 0
    @measure: newId
endproc

# ------------------------------------------------------------------------------
# Crossover: the child starts as actual stretches of its parents
# ------------------------------------------------------------------------------

procedure offspring: .a, .b, .birth
    @clock: 5
    @openGenome: .birth, .a, .b
    species# [newId] = species# [.a]
    .cross = randomUniform (0, 1) < cross_rate and .a <> .b
    .kind# = { 0, 1, 2, 4, 3 }
    .type = .kind# [cross_type]
    if .type = 0
        .type = randomInteger (1, 4)
    endif
    if .cross
        crossCount# [.type] = crossCount# [.type] + 1
    else
        crossCount# [5] = crossCount# [5] + 1
    endif
    for .v to n_voices
        p## = zero## (nF, 2 * voiceCap)
        .na = 0
        .nb = 0
        @loadVoice: .a, .v, 0
        .na = loadVoice.n
        for .i to .na
            p## [8, .i] = 1
            p## [9, .i] = 0
        endfor
        @ixClear
        if .cross
            @loadVoice: .b, .v, voiceCap
            .nb = loadVoice.n
            for .i to .nb
                p## [8, voiceCap + .i] = 2
                p## [9, voiceCap + .i] = 0
            endfor
            # onsets and motif tags of both parents, to cut both at the same
            # musical time
            @cutsOf: .a, .v
            .onA# = cutsOf.on#
            .tagA# = cutsOf.tag#
            @cutsOf: .b, .v
            .onB# = cutsOf.on#
            .tagB# = cutsOf.tag#
            if .type = 4
                @crossMotif
            else
                if .type = 1
                    .t1 = tN * randomUniform (0.2, 0.8)
                    .t2 = 2 * tN
                elsif .type = 2
                    .t1 = tN * randomUniform (0.1, 0.5)
                    .t2 = tN * randomUniform (0.5, 0.9)
                else
                    # section: one or two quarters of the form
                    .q = randomInteger (0, 3)
                    .t1 = tN * .q / 4
                    .t2 = tN * min (4, .q + randomInteger (1, 2)) / 4
                endif
                @cutAt: .onA#, .tagA#, .na, .t1
                .a1 = cutAt.i
                @cutAt: .onA#, .tagA#, .na, .t2
                .a2 = max (.a1, cutAt.i)
                @cutAt: .onB#, .tagB#, .nb, .t1
                .b1 = cutAt.i
                @cutAt: .onB#, .tagB#, .nb, .t2
                .b2 = max (.b1, cutAt.i)
                @ixAdd: 1, .a1 - 1
                @ixAdd: voiceCap + .b1, voiceCap + .b2 - 1
                @ixAdd: .a2, .na
            endif
        else
            @ixAdd: 1, .na
        endif
        if ixN = 0
            # with very few events nothing may lie between the cuts
            @ixAdd: 1, .na
        endif
        @gather
        childOf = .a
        # how many mutations: Mutation rate decides whether, Mutation strength
        # and Structural preservation decide how many and how large
        if randomUniform (0, 1) < rateNow
            .ops = 1 + floor (randomUniform (0, 1) * strengthNow * (1 - preserve) * min (wN, 120) / 6 + randomUniform (0, 1))
            for .q to min (12, .ops)
                @mutateOnce: .v
            endfor
        endif
        @repairVoice: .v
        @closeVoice: .v
    endfor
    @inheritance: newId
    @measure: newId
endproc

# Onsets (from @decode) and motif tags of one voice of a stored genome
procedure cutsOf: .id, .v
    .from = 0
    for .j to .v - 1
        .from += voiceN## [.id, .j]
    endfor
    .n = voiceN## [.id, .v]
    .r# = row# (onset##, .id)
    .t# = row# (store##, (.id - 1) * nF + 11)
    .on# = zero# (.n)
    .tag# = zero# (.n)
    for .i to .n
        .on# [.i] = .r# [.from + .i]
        .tag# [.i] = .t# [.from + .i]
    endfor
endproc

# Where to cut a parent for time .t: before the first event that starts then,
# or, inside a motif, before that motif (with the probability given by
# Structural preservation)
procedure cutAt: .on#, .tag#, .n, .t
    @placeAfter: .on#, .n, .t
    .i = placeAfter.i
    if .i > 1 and .i <= .n
        if .tag# [.i] mod 10 > 1 and .tag# [.i - 1] = .tag# [.i] - 1
            if randomUniform (0, 1) < preserve
                .go = 1
                while .go
                    .i -= 1
                    .go = 0
                    if .i > 1
                        .go = .tag# [.i] mod 10 > 1 and .tag# [.i - 1] = .tag# [.i] - 1
                    endif
                endwhile
            endif
        endif
    endif
endproc

# First event that starts at or after time .t (in samples)
procedure placeAfter: .on#, .n, .t
    .i = 1
    while .i <= .n and .on# [min (.i, .n)] < .t
        .i += 1
    endwhile
endproc

# Motif crossover: up to three groups of parent B take the place of as many
# events of parent A at the same time
procedure crossMotif
    # w## holds parent A now; look for groups in B
    ixN = 0
    @ixAdd: voiceCap + 1, voiceCap + offspring.nb
    @gather
    .k = randomInteger (1, 3)
    .m = 0
    .last = 0
    for .j to .k
        @pickGroup
        .m += 1
        .b1 [.m] = pickGroup.a
        .b2 [.m] = pickGroup.b
    endfor
    # in the order of time
    for .i to .m - 1
        for .j from .i + 1 to .m
            if .b1 [.j] < .b1 [.i]
                .x = .b1 [.i]
                .y = .b2 [.i]
                .b1 [.i] = .b1 [.j]
                .b2 [.i] = .b2 [.j]
                .b1 [.j] = .x
                .b2 [.j] = .y
            endif
        endfor
    endfor
    @ixClear
    @ixAdd: 1, offspring.na
    @gather
    @ixClear
    .next = 1
    for .j to .m
        @placeAfter: offspring.onA#, offspring.na, offspring.onB# [.b1 [.j]]
        .at = max (.next, min (offspring.na + 1, placeAfter.i))
        @cutPlace: .at
        if cutPlace.i >= .next
            .at = cutPlace.i
        endif
        .to = .at + .b2 [.j] - .b1 [.j] + 1
        # do not leave half a motif of A behind
        while .to <= offspring.na and w## [11, min (.to, wN)] mod 10 > 1 and randomUniform (0, 1) < preserve
            .to += 1
        endwhile
        @ixAdd: .next, .at - 1
        @ixAdd: voiceCap + .b1 [.j], voiceCap + .b2 [.j]
        .next = min (offspring.na + 1, .to)
    endfor
    @ixAdd: .next, offspring.na
endproc

# ------------------------------------------------------------------------------
# Mutation
# ------------------------------------------------------------------------------

# A segment for the place of .old: with low strength an acoustic neighbour,
# with high strength a distant one
procedure likeSegment: .old, .aim
    .seg = .old
    .best = 1e9
    for .try to 6
        .c = randomInteger (1, nSeg)
        .d = abs (dist## [.old, .c] - .aim)
        if .c <> .old and .d < .best
            .best = .d
            .seg = .c
        endif
    endfor
endproc

procedure operatorWeights: .v
    #        replace repeat delete insert swap spacing | duplicate move vary | speed gain position | contrast recall density fragment | imitate
    if policy = 1
        opW# = { 2, 1, 1.5, 1, 1, 1.5, 1.2, 1.2, 1.5, 1.5, 0.7, 1, 0.6, 0, 0.7, 0.7, 0 }
    elsif policy = 2
        opW# = { 3, 1.5, 2, 1.5, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
    elsif policy = 3
        opW# = { 0.7, 0, 1, 0, 0.3, 0.5, 2.5, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0 }
    elsif policy = 4
        opW# = { 0, 0, 0, 0, 0, 1, 0, 0, 0, 4, 1.5, 1.5, 0, 0, 0, 1, 0 }
    else
        opW# = { 0, 0, 0.5, 0, 0, 0, 1, 1, 1, 0, 0, 0, 3, 0, 3, 1, 0 }
    endif
    # what cannot do anything here is not drawn
    if maxShift = 0
        opW# [10] = 0
    endif
    opW# [12] = opW# [12] * if spatial then 2 * spatial_mutation else 0 fi
    if n_species > 1
        opW# [6] = opW# [6] + 2
        opW# [15] = opW# [15] + 3
        opW# [16] = opW# [16] + 1.5
    endif
    if schedule = 2
        opW# [16] = opW# [16] + 5 * progress
        opW# [6] = opW# [6] + 3 * progress
        opW# [1] = opW# [1] + 3 * progress
        opW# [7] = opW# [7] * (1 - progress)
        opW# [9] = opW# [9] * (1 - progress)
    endif
    if nMemory >= 3
        # the share of recalls among the operations is the parameter itself
        .s = sum (opW#)
        opW# [14] = .s * recall / max (0.05, 1 - recall)
    endif
    if n_voices > 1
        opW# [17] = 0.12 * sum (opW#)
    endif
    if sum (opW#) = 0
        opW# [6] = 1
    endif
endproc

procedure mutateOnce: .v
    @operatorWeights: .v
    .x = randomUniform (0, sum (opW#))
    .op = 1
    while .op < nOp and .x > opW# [.op]
        .x -= opW# [.op]
        .op += 1
    endwhile
    if opW# [.op] = 0
        .op = 1
    endif
    @applyOperator: .op, .v
endproc

procedure markChanged: .i, .op, .origin
    w## [8, .i] = .origin
    w## [9, .i] = .op
    # a changed event leaves its motif only if its segment changed
    if .origin = 4
        eventNo += 1
        w## [10, .i] = eventNo
        w## [11, .i] = 0
    endif
endproc

procedure applyOperator: .op, .v
    .done = 0
    .s = strengthNow
    # how many neighbours one operation may reach
    .reach = 1 + floor (randomUniform (0, 1) * (1 + .s * (1 - preserve) * 8))
    .reach = min (.reach, max (1, floor (wN / 2)))
    if .op = 1
        @pickEvent
        if pickEvent.i > 0
            @likeSegment: w## [1, pickEvent.i], 2 * .s * randomUniform (0.5, 1)
            w## [1, pickEvent.i] = likeSegment.seg
            @markChanged: pickEvent.i, 1, 4
            .done = 1
        endif
    elsif .op = 2 or .op = 4 or .op = 16
        @pickEvent
        .i = pickEvent.i
        if .i > 0 and wN < voiceCap
            if .op = 4
                @cutPlace: .i
                .i = cutPlace.i
            endif
            .k = if .op = 16 then randomInteger (1, 1 + round (2 * .s)) else 1 fi
            p## = w##
            @ixClear
            @ixAdd: 1, .i
            for .j to .k
                @ixAdd: .i, .i
            endfor
            @ixAdd: .i + 1, wN
            @gather
            if .op = 4
                @likeSegment: w## [1, .i], 2 * .s * randomUniform (0.3, 1)
                @newEvent: .i, likeSegment.seg
                @markChanged: .i, 4, 4
            elsif .op = 2
                .o = w## [8, .i]
                @markChanged: .i + 1, 2, .o
                w## [11, .i + 1] = 0
            else
                # the event breaks into shorter pieces of the same segment
                .q = max (0.12, w## [6, .i] / (.k + 1) * randomUniform (0.7, 1.3))
                for .j from .i to .i + .k
                    .o = w## [8, .j]
                    w## [6, .j] = .q
                    @markChanged: .j, 16, .o
                    w## [11, .j] = 0
                endfor
            endif
            .done = 1
        endif
    elsif .op = 3
        @pickEvent
        if pickEvent.i > 0 and wN > 4
            p## = w##
            @ixClear
            @ixAdd: 1, pickEvent.i - 1
            @ixAdd: pickEvent.i + 1, wN
            @gather
            .done = 1
        endif
    elsif .op = 5
        @pickEvent
        .i = pickEvent.i
        if .i > 0 and .i < wN
            if w## [11, .i + 1] = 0 or randomUniform (0, 1) >= preserve
                for .f to nF
                    .x = w## [.f, .i]
                    w## [.f, .i] = w## [.f, .i + 1]
                    w## [.f, .i + 1] = .x
                endfor
                w## [9, .i] = 5
                w## [9, .i + 1] = 5
                .done = 1
            endif
        endif
    elsif .op = 6 or .op = 10 or .op = 11 or .op = 12
        @pickEvent
        .i = pickEvent.i
        if .i > 0
            .g = randomGauss (0, 1)
            if abs (.g) < 0.3
                .g = 0.3 * if .g < 0 then -1 else 1 fi
            endif
            for .j from .i to min (wN, .i + .reach - 1)
                if .op = 6
                    if randomUniform (0, 1) < 0.5
                        @newLink
                        w## [5, .j] = newLink.x
                    else
                        w## [5, .j] = w## [5, .j] + .g * .s * max (0.02, silence_max) * 0.5
                    endif
                elsif .op = 10
                    w## [2, .j] = w## [2, .j] + .g * .s * maxShift
                elsif .op = 11
                    w## [3, .j] = w## [3, .j] + .g * .s * 10
                else
                    w## [4, .j] = w## [4, .j] + .g * (0.2 + 0.8 * .s)
                endif
                w## [9, .j] = .op
            endfor
            .done = 1
        endif
    elsif .op >= 7 and .op <= 9
        if wN >= 4 and wN < voiceCap - 6
            @pickGroup
            .a = pickGroup.a
            .b = pickGroup.b
            .n = .b - .a + 1
            if .op = 9
                .to = .b + 1
            else
                @cutPlace: randomInteger (1, wN + 1)
                .to = cutPlace.i
            endif
            if .op <> 8 or .to < .a or .to > .b + 1
                if .op <> 8 and .to > .a and .to <= .b
                    .to = .b + 1
                endif
                p## = w##
                @ixClear
                if .op = 8 and .to > .b
                    @ixAdd: 1, .a - 1
                    @ixAdd: .b + 1, .to - 1
                    .new = ixN + 1
                    @ixAdd: .a, .b
                    @ixAdd: .to, wN
                elsif .op = 8
                    @ixAdd: 1, .to - 1
                    .new = ixN + 1
                    @ixAdd: .a, .b
                    @ixAdd: .to, .a - 1
                    @ixAdd: .b + 1, wN
                else
                    @ixAdd: 1, .to - 1
                    .new = ixN + 1
                    @ixAdd: .a, .b
                    @ixAdd: .to, wN
                endif
                @gather
                if .op = 9
                    # the same motif again, transposed, or with other spacing,
                    # or with one other segment
                    .way = randomInteger (1, 3)
                    if .way = 1 and maxShift = 0
                        .way = 3
                    endif
                    .t = round (4 * randomGauss (0, 1) * max (0.3, .s) * maxShift) / 4
                    .q = randomInteger (.new, .new + .n - 1)
                    for .j from .new to .new + .n - 1
                        if .way = 1
                            w## [2, .j] = w## [2, .j] + .t
                        elsif .way = 2
                            @newLink
                            w## [5, .j] = newLink.x
                        elsif .j = .q
                            @likeSegment: w## [1, .j], 1.5 * .s
                            w## [1, .j] = likeSegment.seg
                            @markChanged: .j, 9, 4
                        endif
                    endfor
                endif
                for .j from .new to .new + .n - 1
                    w## [9, .j] = .op
                endfor
                .done = 1
            endif
        endif
    elsif .op = 13
        # a stretch is replaced by a run of the source that is far from it
        @pickEvent
        if pickEvent.i > 0
            @cutPlace: pickEvent.i
            .i = cutPlace.i
            .n = min (wN - .i + 1, 3 + floor (randomUniform (0, 1) * (1 + 6 * .s)))
            @likeSegment: w## [1, .i], 2
            .c = likeSegment.seg
            for .j from .i to .i + .n - 1
                if w## [11, .j] = 0 or randomUniform (0, 1) >= preserve
                    @newEvent: .j, (.c + .j - .i - 1) mod nSeg + 1
                    @markChanged: .j, 13, 4
                    .done = 1
                endif
            endfor
        endif
    elsif .op = 14
        @recallAncestor: .v
        .done = recallAncestor.done
    elsif .op = 15
        # a region becomes denser or sparser
        .n = max (2, round (wN * randomUniform (0.15, 0.5)))
        .i = randomInteger (1, max (1, wN - .n + 1))
        .up = randomUniform (0, 1) < 0.5
        for .j from .i to min (wN, .i + .n - 1)
            if .up
                w## [5, .j] = if w## [5, .j] > 0 then w## [5, .j] * (1 - 0.7 * .s) else w## [5, .j] fi
                w## [6, .j] = w## [6, .j] * (1 - 0.4 * .s)
            else
                w## [5, .j] = max (0, w## [5, .j]) + .s * silence_max * randomUniform (0.1, 0.6)
                w## [6, .j] = min (1, w## [6, .j] * (1 + 0.5 * .s))
            endif
            w## [9, .j] = 15
        endfor
        .done = 1
    elsif .op = 17
        # a group of another voice of the parent, at the same place
        .u = randomInteger (1, n_voices - 1)
        .u = if .u >= .v then .u + 1 else .u fi
        @foreignGroup: childOf, .u, 17, 5
        .done = foreignGroup.done
    endif
    if .done
        opCount# [.op] = opCount# [.op] + 1
    endif
endproc

# Memory: a group of the best structure of an earlier generation comes back,
# preferably one whose pairs of neighbours the child does not have
procedure recallAncestor: .v
    .done = 0
    if nMemory >= 3 and wN >= 6
        .k = randomInteger (1, max (1, nMemory - 2))
        @foreignGroup: memory# [.k], .v, 14, 3
        .done = foreignGroup.done
    endif
endproc

procedure foreignGroup: .id, .u, .op, .origin
    .done = 0
    if .id > 0
        .n = voiceN## [.id, .u]
        if .n >= 4 and wN >= 4
            # which pairs are here already
            .here# = zero# (nBins)
            for .i to wN - 1
                .h = (w## [1, .i] * 241 + w## [1, .i + 1]) mod nBins + 1
                .here# [.h] = 1
            endfor
            .w2## = w##
            .wn2 = wN
            p## = zero## (nF, 2 * voiceCap + 80)
            @loadVoice: .id, .u, 0
            @ixClear
            @ixAdd: 1, .n
            @gather
            .best = -1
            for .try to 6
                @pickGroup
                .new = 0
                for .i from pickGroup.a to pickGroup.b - 1
                    .h = (w## [1, .i] * 241 + w## [1, .i + 1]) mod nBins + 1
                    .new += 1 - .here# [.h]
                endfor
                if .op = 14
                    # an ancestor may return with a longer stretch
                    pickGroup.b = min (wN, pickGroup.b + randomInteger (0, round (8 * recall)))
                endif
                .new = .new / max (1, pickGroup.b - pickGroup.a)
                if .new > .best
                    .best = .new
                    .a = pickGroup.a
                    .b = pickGroup.b
                endif
            endfor
            # the child again
            .off = voiceCap + 40
            for .f to nF
                for .i to .wn2
                    p## [.f, .off + .i] = .w2## [.f, .i]
                endfor
            endfor
            w## = .w2##
            wN = .wn2
            @cutPlace: randomInteger (1, wN)
            .to = cutPlace.i
            .m = .b - .a + 1
            # it takes the place of as many events, unless they are protected
            .skip = 0
            while .skip < .m and .to + .skip <= wN and (w## [11, min (wN, .to + .skip)] = 0 or randomUniform (0, 1) >= preserve)
                .skip += 1
            endwhile
            @ixClear
            @ixAdd: .off + 1, .off + .to - 1
            .first = ixN + 1
            @ixAdd: .a, .b
            @ixAdd: .off + .to + .skip, .off + wN
            if ixN <= voiceCap
                @gather
                for .j from .first to .first + .m - 1
                    w## [8, .j] = .origin
                    w## [9, .j] = .op
                endfor
                .done = 1
            else
                w## = .w2##
                wN = .wn2
            endif
        endif
    endif
endproc

# How much of the child was taken over: from whom, and unchanged or not
procedure inheritance: .id
    .o# = row# (store##, (.id - 1) * nF + 8)
    .p# = row# (store##, (.id - 1) * nF + 9)
    .n = genomeN# [.id]
    .na = 0
    .nb = 0
    .same = 0
    for .i to .n
        .na += .o# [.i] = 1
        .nb += .o# [.i] = 2
        .same += .o# [.i] <= 2 and .p# [.i] = 0
    endfor
    kept# [.id] = .same / max (1, .n)
    mainPar# [.id] = if .nb > .na then parB# [.id] else parA# [.id] fi
endproc

# ------------------------------------------------------------------------------
# From the genome to actual onsets and lengths (samples). Everything that
# measures, renders or draws a genome uses this one procedure.
# ------------------------------------------------------------------------------

procedure decode: .id
    .r = (.id - 1) * nF
    evN = genomeN# [.id]
    eSeg# = row# (store##, .r + 1)
    eSt# = row# (store##, .r + 2)
    eGain# = row# (store##, .r + 3)
    ePan# = row# (store##, .r + 4)
    eLink# = row# (store##, .r + 5)
    ePart# = row# (store##, .r + 6)
    eVoi# = row# (store##, .r + 7)
    eOri# = row# (store##, .r + 8)
    eOp# = row# (store##, .r + 9)
    eNo# = row# (store##, .r + 10)
    eTag# = row# (store##, .r + 11)
    eOn# = zero# (evN + 1)
    eLen# = zero# (evN + 1)
    # overlap with the event before and after
    eIn# = zero# (evN + 1)
    eOut# = zero# (evN + 1)
    for .i to evN
        .n = segN# [eSeg# [.i]]
        if eSt# [.i] <> 0
            .n = round (.n / 2 ^ (eSt# [.i] / 12))
        endif
        eLen# [.i] = max (min (minLen, .n), round (.n * ePart# [.i]))
    endfor
    .v = 0
    for .i to evN
        if eVoi# [.i] <> .v
            .v = eVoi# [.i]
            .t = round (entry_delay * (.v - 1) * tN)
        endif
        eOn# [.i] = .t
        if .i < evN
            if eVoi# [.i + 1] = .v
                .g = round (max (eLink# [.i] * fs, -0.4 * min (eLen# [.i], eLen# [.i + 1])))
                .t += eLen# [.i] + .g
                if .g < 0
                    eOut# [.i] = -.g
                    eIn# [.i + 1] = -.g
                endif
            endif
        endif
    endfor
    for .i to evN
        eLen# [.i] = max (1, min (eLen# [.i], tN - eOn# [.i]))
    endfor
endproc

# ------------------------------------------------------------------------------
# Measurements on the structure; no audio is needed
# ------------------------------------------------------------------------------

procedure measure: .id
    @clock: 4
    @decode: .id
    .use## = zero## (6, nSeg)
    .part## = zero## (6, 2)
    .now# = row# (feat##, eSeg# [1]) + eSt# [1] * byShift# + eGain# [1] * byGain#
    .count# = zero# (nSeg)
    .dur# = zero# (nSeg)
    .pair# = zero# (nBins)
    .vp## = zero## (n_voices, nBins)
    .den# = zero# (8)
    .covered# = zero# (evN + 3)
    .pairs = 0
    .sum = 0
    .sum2 = 0
    .sil = 0
    .copy = 0
    .alt = 0
    .run = 1
    .maxRun = 1
    .ioi = 0
    .ioi2 = 0
    .shift = 0
    .plain = 0
    .pan = 0
    .pan2 = 0
    .intact = 0
    .recalled = 0
    .total = 0
    .short = 0
    # table of triples: key and place of the first occurrence
    .tab = 4099 + 2 * evN
    .key# = zero# (.tab)
    .pos# = zero# (.tab)
    for .i to evN
        onset## [.id, .i] = eOn# [.i]
        .s = eSeg# [.i]
        .n = eLen# [.i]
        .v = eVoi# [.i]
        .total += .n
        .c = min (6, floor (6 * eOn# [.i] / tN) + 1)
        .use## [.c, .s] = .use## [.c, .s] + .n
        .part## [.c, 1] = .part## [.c, 1] + .n * eSt# [.i]
        .part## [.c, 2] = .part## [.c, 2] + .n * eGain# [.i]
        .dur# [.s] = .dur# [.s] + .n
        .count# [.s] = .count# [.s] + 1
        .c = min (8, floor (8 * eOn# [.i] / tN) + 1)
        .den# [.c] = .den# [.c] + 1
        .shift += abs (eSt# [.i])
        .plain += .n * exp (-abs (eSt# [.i]) / 6)
        .pan += ePan# [.i]
        .pan2 += ePan# [.i] ^ 2
        .recalled += eOri# [.i] = 3
        .next = 0
        .third = 0
        if .i < evN
            .next = eVoi# [.i + 1] = .v
        endif
        .old# = .now#
        if .i < evN
            .now# = row# (feat##, eSeg# [.i + 1]) + eSt# [.i + 1] * byShift# + eGain# [.i + 1] * byGain#
        endif
        if .next
            .q = eSeg# [.i + 1]
            .pairs += 1
            .h = (.s * 241 + .q) mod nBins + 1
            .pair# [.h] = .pair# [.h] + 1
            .vp## [.v, .h] = .vp## [.v, .h] + 1
            .d = norm (.now# - .old#)
            .sum += .d
            .sum2 += .d ^ 2
            .g = eOn# [.i + 1] - eOn# [.i]
            .ioi += .g
            .ioi2 += .g ^ 2
            .sil += max (0, .g - .n)
            if .q = .s + 1 and eSt# [.i] = 0 and eSt# [.i + 1] = 0 and ePart# [.i] = 1 and eGain# [.i] = eGain# [.i + 1]
                .copy += 1
            endif
            if .q = .s
                .run += 1
                .maxRun = max (.maxRun, .run)
            else
                .run = 1
            endif
            if .i < evN - 1
                .third = eVoi# [.i + 2] = .v
            endif
        else
            .run = 1
            # silence between the last event of a voice and the end
            .short = max (.short, tN - eOn# [.i] - .n)
        endif
        if .third
            .w = eSeg# [.i + 2]
            .alt += .w = .s and .q <> .s
            # a triple counts as a motif only if it has more than one segment
            if .s <> .q or .q <> .w
                .k = .s * 65536 + .q * 256 + .w
                .h = .k mod .tab + 1
                while .key# [.h] <> 0 and .key# [.h] <> .k
                    .h = .h mod .tab + 1
                endwhile
                if .key# [.h] = 0
                    .key# [.h] = .k
                    .pos# [.h] = .i
                elsif .i - .pos# [.h] >= 3
                    # it is back, without overlapping its first occurrence
                    .j = .pos# [.h]
                    .covered# [.j] = 1
                    .covered# [.j + 1] = 1
                    .covered# [.j + 2] = 1
                    .covered# [.i] = 1
                    .covered# [.i + 1] = 1
                    .covered# [.i + 2] = 1
                endif
            endif
        endif
        # a founder's motif that is still whole
        .t = eTag# [.i]
        if .t mod 10 = 1
            .m = motLen# [floor (.t / 10)]
            if .i + .m - 1 <= evN
                .ok = 1
                for .j to .m - 1
                    .ok = .ok * (eTag# [.i + .j] = .t + .j)
                endfor
                .intact += .ok * .m
            endif
        endif
    endfor
    .p = max (1, .pairs)
    # 1-3 the three sides of identity
    .a# = col# (.part##, 1)
    .b# = col# (.part##, 2)
    .z# = (mul# (.dur#, feat##) + sum (.a#) * byShift# + sum (.b#) * byGain#) / .total
    mea## [.id, 1] = exp (-norm (.z# - srcMean#))
    .d = 0
    for .c to 6
        .u# = row# (.use##, .c)
        if sum (.u#) > 0
            .d += exp (-norm ((mul# (.u#, feat##) + .a# [.c] * byShift# + .b# [.c] * byGain#) / sum (.u#) - row# (srcTraj##, .c)))
        endif
    endfor
    mea## [.id, 2] = .d / 6
    mea## [.id, 3] = .plain / .total
    # 4, 5 distance of neighbours: mean and standard deviation
    mea## [.id, 4] = .sum / .p
    mea## [.id, 5] = sqrt (max (0, .sum2 / .p - (.sum / .p) ^ 2))
    # 6 recurrence, 7 entropy of the segments, 8 variety of the pairs
    mea## [.id, 6] = sum (.covered#) / evN
    .h = 0
    .distinct = 0
    for .j to nSeg
        if .count# [.j] > 0
            .h -= .count# [.j] / evN * ln (.count# [.j] / evN)
            .distinct += 1
        endif
    endfor
    mea## [.id, 7] = if evN > 1 then .h / ln (min (evN, nSeg)) else 0 fi
    .u = 0
    for .j to nBins
        if .pair# [.j] > 0
            .u += 1
            bins## [.id, .j] = .pair# [.j] / .p
        endif
    endfor
    mea## [.id, 8] = min (1, .u / min (.p, nBins * (1 - exp (-.p / nBins))))
    # 9 events per second and voice, 10 variation of the onset distances
    mea## [.id, 9] = evN / n_voices / gDur
    .m = .ioi / .p
    mea## [.id, 10] = if .m > 0 then sqrt (max (0, .ioi2 / .p - .m ^ 2)) / .m else 0 fi
    # 11 balance of the density: second half minus first half
    mea## [.id, 11] = (.den# [5] + .den# [6] + .den# [7] + .den# [8] - .den# [1] - .den# [2] - .den# [3] - .den# [4]) / evN
    # 12 silence, 13 mean transposition, 14 spread of the positions
    mea## [.id, 12] = .sil / (tN * n_voices)
    mea## [.id, 13] = .shift / evN
    mea## [.id, 14] = sqrt (max (0, .pan2 / evN - (.pan / evN) ^ 2))
    # 15 largest share of one segment, 16 longest run, 17 alternation,
    # 18 source order, 19 whole motifs, 20 recalled from an ancestor
    mea## [.id, 15] = max (.dur#) / .total
    mea## [.id, 16] = .maxRun
    mea## [.id, 17] = .alt / .p
    mea## [.id, 18] = .copy / .p
    mea## [.id, 19] = .intact / evN
    mea## [.id, 20] = .recalled / evN
    for .c to 8
        den## [.id, .c] = .den# [.c] / evN
    endfor
    if n_voices > 1
        # what share of its pairs a voice has in common with the others
        .x = 0
        .k = 0
        for .a to n_voices - 1
            .ra# = row# (.vp##, .a)
            for .b from .a + 1 to n_voices
                .rb# = row# (.vp##, .b)
                .x += 1 - sum (abs# (.ra# / max (1, sum (.ra#)) - .rb# / max (1, sum (.rb#)))) / 2
                .k += 1
            endfor
        endfor
        voiceGap# [.id] = .x / .k
    endif
    # hard limits: how far a genome is outside them (0 = valid)
    .few = 2 / nSeg
    .e = max (0, mea## [.id, 15] - max (0.4, .few))
    .e += max (0, .maxRun - max (5, 12 / nSeg)) / 10
    .e += max (0, mea## [.id, 17] - min (1, 0.4 + .few))
    .e += max (0, mea## [.id, 18] - 0.85)
    .e += max (0, mea## [.id, 12] - 0.45)
    .e += max (0, min (0.03, 0.6 * meanSeg / fs) - .total / evN / fs) * 10
    if .short > 0.02 * fs
        .e += 1 + .short / tN
    endif
    excess# [.id] = .e
    # behaviour, for novelty and diversity
    .b# = { mea## [.id, 7], mea## [.id, 8], mea## [.id, 6], mea## [.id, 4], mea## [.id, 5], ln (mea## [.id, 9]), mea## [.id, 10], mea## [.id, 11], mea## [.id, 12], mea## [.id, 13], mea## [.id, 14] }
    for .j to nBeh
        beh## [.id, .j] = .b# [.j] * behScale# [.j]
    endfor
    if sum (.b#) = undefined
        @stopRun: "Internal error: genome " + string$ (.id) + " has no valid measurements."
    endif
    @clock: 1
endproc

# 1 inside .tol around .aim, falling smoothly and never flat outside it
procedure near: .x, .aim, .tol, .width
    .d = max (0, abs (.x - .aim) - .tol)
    .y = 1 / (1 + (.d / .width) ^ 2)
endproc

# The weighted modes aim at a value. In Multi-Objective Evolution contrast,
# recurrence and diversity have no aim: more is more, up to a ceiling, so that
# they really compete (recurrence against diversity, contrast against identity).
procedure contrastValue: .x
    if mode = 3
        .y = min (1, .x / 1.6)
    else
        @near: .x, aimC, 0.1, 0.4
        .y = near.y
    endif
endproc

# The objectives of one genome, for the aims of this generation
procedure objectives: .id
    .o# = zero# (8)
    .o# [1] = 0.5 * mea## [.id, 1] + 0.25 * mea## [.id, 2] + 0.25 * mea## [.id, 3]
    @contrastValue: mea## [.id, 4]
    .o# [2] = contrastValue.y
    if mode = 3
        .o# [3] = min (1, mea## [.id, 6] / 0.9)
        .o# [4] = (mea## [.id, 7] + mea## [.id, 8]) / 2
    else
        @near: mea## [.id, 6], aimR, 0.06, 0.25
        .o# [3] = near.y
        @near: (mea## [.id, 7] + mea## [.id, 8]) / 2, aimD, 0.05, 0.2
        .o# [4] = near.y
    endif
    if density_shape > 1
        .o# [5] = max (0, 1 - 2 * sum (abs# (row# (den##, .id) - shape#)))
    endif
    if n_species > 1
        @near: log2 (mea## [.id, 9] / spRate# [species# [.id]]), 0, 0.1, 0.5
        .o# [6] = near.y / 2
        @near: mea## [.id, 10], spVary# [species# [.id]], 0.08, 0.35
        .o# [6] = .o# [6] + near.y / 2
    endif
    @near: mea## [.id, 19], 0.65, 0.1, 0.25
    .o# [7] = near.y
    if n_voices > 1
        @near: voiceGap# [.id], 0.5, 0.05, 0.15
        .o# [8] = near.y
    endif
    for .j to 8
        obj## [.id, .j] = .o# [.j]
    endfor
    qual# [.id] = sum (.o# * weight#) / sum (weight#)
    # an invalid genome ranks below every valid one
    if excess# [.id] > 0
        qual# [.id] = -excess# [.id]
    endif
    fit# [.id] = qual# [.id]
endproc

procedure aimsAt: .u
    progress = .u
    aimC = aim_contrast
    aimR = aim_recurrence
    aimD = aim_diversity
    rateNow = mut_rate
    strengthNow = mut_strength
    if schedule = 1
        # order from chaos: returns appear, contrast and variety settle
        aimR = 0.05 + 0.6 * .u
        aimC = 1.1 - 0.5 * .u
        aimD = 1 - 0.4 * .u
    elsif schedule = 2
        # dissolving: returns disappear, contrast and variety grow
        aimR = 0.85 - 0.85 * .u
        aimC = 0.5 + 0.7 * .u
        aimD = 0.5 + 0.5 * .u
        strengthNow = mut_strength * (0.4 + 0.6 * .u)
    endif
    if density_shape > 1
        shape# = zero# (8)
        for .j to 8
            .x = (.j - 1) / 7
            if density_shape = 2
                shape# [.j] = 1
            elsif density_shape = 3
                shape# [.j] = 0.3 + 1.4 * .x
            elsif density_shape = 4
                shape# [.j] = 1.7 - 1.4 * .x
            elsif density_shape = 5
                shape# [.j] = 0.3 + 1.4 * (1 - abs (2 * .x - 1))
            else
                shape# [.j] = if .j mod 2 then 1.6 else 0.4 fi
            endif
        endfor
        shape# = shape# / sum (shape#)
    endif
endproc

# Share of neighbour pairs that two genomes do NOT have in common (0...1)
procedure structureDistance: .a, .b
    .d = sum (abs# (row# (bins##, .a) - row# (bins##, .b))) / 2
endproc

# ------------------------------------------------------------------------------
# Populations
# ------------------------------------------------------------------------------

# Behaviour is scaled by a fixed population made before the evolution, so that
# distances of different generations can be compared.
procedure referencePopulation
    @aimsAt: 0
    childOf = 0
    founderSpecies = 0
    for .i to refN
        @founder: (.i - 1) mod 3 + 1, -1
    endfor
    behScale# = zero# (nBeh)
    for .j to nBeh
        .c# = zero# (refN)
        for .i to refN
            .c# [.i] = beh## [.i, .j]
        endfor
        .s = stdev (.c#)
        behScale# [.j] = if .s > 1e-6 then 1 / .s else 0 fi
    endfor
    # dimensions without variation in the reference are measured in their own unit
    if behScale# [10] = 0 and maxShift > 0
        behScale# [10] = 4 / maxShift
    endif
    if behScale# [11] = 0
        behScale# [11] = if spatial then 4 else 0 fi
    endif
    refLast = nId
    firstId = nId + 1
endproc

procedure firstPopulation
    popIds# = zero# (popN)
    for .i to popN
        founderSpecies = (.i - 1) mod n_species + 1
        @founder: founders, 0
        species# [newId] = founderSpecies
        popIds# [.i] = newId
    endfor
    for .i to popN
        @objectives: popIds# [.i]
    endfor
    if mode = 4
        @novelties: popIds#, popN
        @toArchive: popIds#, popN
    endif
    @record: 0
    if n_species > 1
        .names$ = "NOTE: rhythmic aims, events per second"
        for .k to n_species
            .names$ = .names$ + if .k = 1 then ": " else ", " fi + "species " + string$ (.k) + " = " + fixed$ (spRate# [.k], 1)
        endfor
        appendInfoLine: .names$
    endif
    appendInfoLine: "Population ", popN, ", generations ", genN, ", seed ", seedLabel$
    appendInfoLine: ""
    appendInfoLine: "gen   best   mean   min   valid  diversity  kept"
    @printGeneration: 0
endproc

procedure chooseParents
    .kind = if n_species > 1 then (childNo - 1) mod n_species + 1 else 0 fi
    @oneOfTwo: .kind
    .a = oneOfTwo.x
    .b = .a
    .try = 0
    .far = -1
    .need = if complementary then 3 else 1 fi
    .got = 0
    while .got < .need and .try < 8
        .try += 1
        @oneOfTwo: .kind
        .x = oneOfTwo.x
        if .x <> .a
            @structureDistance: .a, .x
            # nearly identical parents have nothing to exchange
            if structureDistance.d > 0.05
                .got += 1
                if complementary
                    .d = norm (row# (beh##, .a) - row# (beh##, .x))
                else
                    .d = structureDistance.d
                endif
                if .d > .far
                    .far = .d
                    .b = .x
                endif
            endif
        endif
    endwhile
endproc

# Tournament of two; with .kind > 0 inside one species
procedure oneOfTwo: .kind
    .x = 0
    for .j to 2
        .try = 0
        repeat
            .try += 1
            .y = popIds# [randomInteger (1, popN)]
        until .kind = 0 or species# [.y] = .kind or .try > 40
        if .x = 0
            .x = .y
        elsif fit# [.y] > fit# [.x]
            .x = .y
        endif
    endfor
endproc

procedure nextGeneration
    @aimsAt: gen / genN
    # mating uses the values of this generation's aims
    if schedule > 0
        for .i to popN
            @objectives: popIds# [.i]
        endfor
        if mode = 4
            @novelties: popIds#, popN
        endif
    endif
    .cand# = zero# (2 * popN)
    for .i to popN
        .cand# [.i] = popIds# [.i]
    endfor
    # a little new material if the population has become too uniform
    .fresh = 0
    if diversityNow < 0.3
        .fresh = max (1, round (popN / 10))
        fresh += .fresh
    endif
    for childNo to popN
        if childNo > popN - .fresh
            founderSpecies = (childNo - 1) mod n_species + 1
            @founder: founders, gen
            species# [newId] = founderSpecies
        else
            @chooseParents
            @offspring: chooseParents.a, chooseParents.b, gen
        endif
        .cand# [popN + childNo] = newId
    endfor
    @clock: 5
    for .i from popN + 1 to 2 * popN
        @objectives: .cand# [.i]
    endfor
    if mode = 3
        @selectPareto: .cand#, 2 * popN
    else
        if mode = 4
            @novelties: .cand#, 2 * popN
            @toArchive: .cand#, 2 * popN
        endif
        @selectDistinct: .cand#, 2 * popN
    endif
    @record: gen
    @printGeneration: gen
    @clock: 1
endproc

# The order of .id# by .key#, best first
procedure ranking: .id#, .n
    .k# = zero# (.n)
    .o# = zero# (.n)
    for .i to .n
        .k# [.i] = fit# [.id# [.i]]
    endfor
    for .i to .n
        .x = imax (.k#)
        .o# [.i] = .id# [.x]
        .k# [.x] = -1e30
    endfor
endproc

# Survivors: the best first, but nobody who is nearly a copy of a survivor.
# With species, every species keeps its share of the places.
procedure selectDistinct: .id#, .n
    @ranking: .id#, .n
    .order# = ranking.o#
    .taken# = zero# (.n)
    .m = 0
    for .sp to n_species
        .quota = floor (popN * .sp / n_species) - floor (popN * (.sp - 1) / n_species)
        .have = 0
        .first = .m + 1
        for .limit to 3
            # near copies are let in only if the places cannot be filled
            .gap = if .limit = 1 then 0.12 else if .limit = 2 then 0.02 else -1 fi fi
            for .i to .n
                .x = .order# [.i]
                if .have < .quota and .taken# [.i] = 0 and species# [.x] = .sp
                    .ok = 1
                    if .gap >= 0
                        for .j from .first to .m
                            if .ok
                                @structureDistance: .x, popIds# [.j]
                                .ok = structureDistance.d > .gap
                            endif
                        endfor
                    endif
                    if .ok
                        .m += 1
                        .have += 1
                        popIds# [.m] = .x
                        .taken# [.i] = 1
                    endif
                endif
            endfor
        endfor
    endfor
endproc

# ---- Pareto selection: fronts, then the least crowded of the last front -----

procedure selectPareto: .id#, .n
    @fronts: .id#, .n
    .m = 0
    .f = 1
    while .m < popN
        .c# = zero# (.n)
        .k = 0
        for .i to .n
            if fronts.f# [.i] = .f
                .k += 1
                .c# [.k] = .id# [.i]
            endif
        endfor
        if .k = 0
            .f += 1
        else
            @crowding: .c#, .k
            .d# = crowding.d#
            .take = min (.k, popN - .m)
            .first = .m + 1
            # near copies of a chosen one wait until the others are in
            .wait# = zero# (.n)
            for .pass to 2
                while .take > 0 and max (.d#) >= 0
                    .x = imax (.d#)
                    .ok = 1
                    if .pass = 1
                        for .j from .first to .m
                            if .ok
                                @structureDistance: .c# [.x], popIds# [.j]
                                .ok = structureDistance.d > 0.12
                            endif
                        endfor
                    endif
                    if .ok
                        .m += 1
                        .take -= 1
                        popIds# [.m] = .c# [.x]
                        # for the tournaments: front first, then room around it
                        fit# [.c# [.x]] = -.f + min (0.9, .d# [.x] / 10)
                    else
                        .wait# [.x] = 1 + .d# [.x]
                    endif
                    .d# [.x] = -1
                endwhile
                .d# = .wait# - 1
            endfor
            .f += 1
        endif
    endwhile
endproc

# Front number of every candidate. .a dominates .b if it is not worse in any
# active objective and better in one; a valid genome dominates an invalid one.
procedure fronts: .id#, .n
    .act# = zero# (8)
    .na = 0
    for .j to 8
        if weight# [.j] > 0
            .na += 1
            .act# [.na] = .j
        endif
    endfor
    .o## = zero## (.n, .na)
    for .i to .n
        for .j to .na
            # differences below 0.01 are not differences
            .o## [.i, .j] = round (100 * obj## [.id# [.i], .act# [.j]]) / 100
        endfor
    endfor
    .f# = zero# (.n)
    .left = .n
    .now = 0
    .by# = zero# (.n)
    .dom## = zero## (.n, .n)
    for .a to .n
        .ra# = row# (.o##, .a)
        .ea = excess# [.id# [.a]]
        for .b from .a + 1 to .n
            .eb = excess# [.id# [.b]]
            .w = 0
            if .ea > 0 or .eb > 0
                .w = if .ea < .eb then 1 else if .eb < .ea then -1 else 0 fi fi
            else
                .d# = .ra# - row# (.o##, .b)
                if min (.d#) >= 0 and max (.d#) > 0
                    .w = 1
                elsif max (.d#) <= 0 and min (.d#) < 0
                    .w = -1
                endif
            endif
            if .w = 1
                .dom## [.a, .b] = 1
                .by# [.b] = .by# [.b] + 1
            elsif .w = -1
                .dom## [.b, .a] = 1
                .by# [.a] = .by# [.a] + 1
            endif
        endfor
    endfor
    while .left > 0
        .now += 1
        .here# = zero# (.n)
        for .i to .n
            if .f# [.i] = 0 and .by# [.i] = 0
                .here# [.i] = 1
                .f# [.i] = .now
                .left -= 1
            endif
        endfor
        for .i to .n
            if .here# [.i]
                .by# = .by# - row# (.dom##, .i)
            endif
        endfor
    endwhile
endproc

# Room around each member: distance in the objectives to its nearest
# neighbour plus its structural distance (0 for copies)
procedure crowding: .c#, .k
    .d# = zero# (size (.c#)) - 1
    for .i to .k
        .d# [.i] = 9
    endfor
    for .i to .k - 1
        for .j from .i + 1 to .k
            @structureDistance: .c# [.i], .c# [.j]
            .x = norm (row# (obj##, .c# [.i]) - row# (obj##, .c# [.j])) + structureDistance.d
            .d# [.i] = min (.d# [.i], .x)
            .d# [.j] = min (.d# [.j], .x)
        endfor
    endfor
endproc

# ---- Novelty: mean distance to the 5 nearest behaviours ----------------------

procedure novelties: .id#, .n
    .all = .n + nArch
    .b## = zero## (.all, nBeh)
    for .i to .all
        .x = if .i <= .n then .id# [.i] else arch# [.i - .n] fi
        .r# = row# (beh##, .x)
        for .j to nBeh
            .b## [.i, .j] = .r# [.j]
        endfor
    endfor
    # squared distances to all rows at once
    .q# = zero# (.all)
    for .i to .all
        .q# [.i] = norm (row# (.b##, .i)) ^ 2
    endfor
    for .i to .n
        .r# = row# (.b##, .i)
        .d# = .q# - 2 * mul# (.b##, .r#) + .q# [.i]
        .d# [.i] = 1e30
        for .j from .n + 1 to .all
            # itself in the archive
            if arch# [.j - .n] = .id# [.i]
                .d# [.j] = 1e30
            endif
        endfor
        .s# = sort# (.d#)
        .k = min (5, .all - 1)
        .x = 0
        .m = 0
        for .j to .k
            if .s# [.j] < 1e29
                .x += sqrt (max (0, .s# [.j]) / nBeh)
                .m += 1
            endif
        endfor
        .x = .x / max (1, .m)
        nov# [.id# [.i]] = .x
        # novelty 1 (one standard deviation per dimension) counts as 0.67
        if excess# [.id# [.i]] = 0
            fit# [.id# [.i]] = (1 - novelty_weight) * qual# [.id# [.i]] + novelty_weight * .x / (.x + 0.5)
        else
            fit# [.id# [.i]] = -excess# [.id# [.i]]
        endif
    endfor
endproc

# The two most novel valid candidates enter; if the archive is full, the
# member that lies closest to another member leaves.
procedure toArchive: .id#, .n
    for .turn to 2
        .best = 0
        for .i to .n
            .x = .id# [.i]
            .in = 0
            for .j to nArch
                .in = max (.in, arch# [.j] = .x)
            endfor
            if excess# [.x] = 0 and not .in
                if .best = 0
                    .best = .x
                elsif nov# [.x] > nov# [.best]
                    .best = .x
                endif
            endif
        endfor
        if .best > 0
            if nArch < archiveMax
                nArch += 1
                arch# [nArch] = .best
            else
                .low = 1e30
                .out = 1
                for .a to nArch
                    .near = 1e30
                    .ra# = row# (beh##, arch# [.a])
                    for .b to nArch
                        if .b <> .a
                            .near = min (.near, norm (.ra# - row# (beh##, arch# [.b])))
                        endif
                    endfor
                    if .near < .low
                        .low = .near
                        .out = .a
                    endif
                endfor
                arch# [.out] = .best
            endif
        endif
    endfor
endproc

# ---- History ----------------------------------------------------------------

procedure record: .g
    .row = .g + 1
    if .g = 0
        fresh = 0
    endif
    .best = popIds# [1]
    .sum = 0
    .valid = 0
    .min = 1e30
    .kept = 0
    .o# = zero# (8)
    .motif = 0
    for .i to popN
        .x = popIds# [.i]
        if qual# [.x] > qual# [.best]
            .best = .x
        endif
        if excess# [.x] = 0
            .valid += 1
            .sum += qual# [.x]
            .min = min (.min, qual# [.x])
        endif
        .o# = .o# + row# (obj##, .x) / popN
        .kept += if born# [.x] = .g then kept# [.x] else 1 fi / popN
    endfor
    .div = 0
    .k = 0
    for .i to popN - 1
        for .j from .i + 1 to popN
            @structureDistance: popIds# [.i], popIds# [.j]
            .div += structureDistance.d
            .k += 1
        endfor
    endfor
    diversityNow = .div / .k
    hist## [.row, 1] = qual# [.best]
    hist## [.row, 2] = if .valid > 0 then .sum / .valid else 0 fi
    hist## [.row, 3] = if .valid > 0 then .min else 0 fi
    hist## [.row, 4] = .valid / popN
    hist## [.row, 5] = diversityNow
    hist## [.row, 6] = .kept
    hist## [.row, 7] = nArch
    for .j to 8
        hist## [.row, 8 + .j] = .o# [.j]
    endfor
    # what can be recalled later: the best structure of every generation
    nMemory += 1
    memory# [nMemory] = .best
endproc

procedure printGeneration: .g
    .r = .g + 1
    .step = max (1, ceiling (genN / 10))
    if .g mod .step = 0 or .g = genN
        appendInfoLine: right$ ("   " + string$ (.g), 3), "   ", fixed$ (hist## [.r, 1], 3), "  ", fixed$ (hist## [.r, 2], 3), "  ", fixed$ (hist## [.r, 3], 3), "  ", fixed$ (hist## [.r, 4], 2), "   ", fixed$ (hist## [.r, 5], 2), "       ", fixed$ (hist## [.r, 6], 2)
    endif
endproc

# ------------------------------------------------------------------------------
# Audio
# ------------------------------------------------------------------------------

# A segment after varispeed. Speed 1 is not processed at all: the events read
# the source itself. Everything else is made from the original segment, once.
procedure transformed: .seg, .st
    if .st = 0
        .id = src_id
        .shift = segA# [.seg] - 1
        .n = segN# [.seg]
    else
        if nTrans = 0
            transId## = zero## (nSeg, 193)
        endif
        .c = round (4 * .st) + 97
        .id = transId## [.seg, .c]
        .shift = 0
        if .id > 0
            cacheHits += 1
        else
            if nTrans >= 400
                @emptyTransCache
                transId## = zero## (nSeg, 193)
            endif
            .before = clockNow
            @clock: 6
            selectObject: src_id
            .p = Extract part: (segA# [.seg] - 1) / fs, (segA# [.seg] - 1 + segN# [.seg]) / fs, "rectangular", 1, "no"
            Override sampling frequency: fs * 2 ^ (.st / 12)
            .id = Resample: fs, 50
            removeObject: .p
            nTrans += 1
            madeTrans += 1
            transList [nTrans] = .id
            transId## [.seg, .c] = .id
            @clock: .before
        endif
        selectObject: .id
        .n = Get number of samples
    endif
endproc

procedure emptyTransCache
    for .i to nTrans
        nocheck removeObject: transList [.i]
    endfor
    nTrans = 0
endproc

# Where an event is heard: the place of its voice, moved along the trajectory,
# plus the inherited position
procedure placeOf: .v, .k, .u, .own
    .home = if n_voices = 1 then 0 else -1 + 2 * (.v - 1) / (n_voices - 1) fi
    if trajectory = 1
        .x = .home
    elsif trajectory = 2
        .x = 0.8 * if (.k + .v) mod 2 then -1 else 1 fi
    elsif trajectory = 3
        .x = .u * if n_voices = 1 then (if .k mod 2 then -1 else 1 fi) else .home fi
    elsif trajectory = 4
        .x = (1 - .u) * if n_voices = 1 then (if .k mod 2 then -1 else 1 fi) else .home fi
    else
        .x = 0.8 * sin (2 * pi * (.u * (1 + 0.37 * .v) + 0.31 * .v))
    endif
    .x = voice_spread * max (-1, min (1, .x + .own))
endproc

procedure placeGains: .x
    if n_ch = 1
        # panning with equal power; the centre is the mono sound in both channels
        .l = sqrt (2) * cos ((1 + .x) * pi / 4)
        .r = sqrt (2) * sin ((1 + .x) * pi / 4)
    else
        # balance with equal power: up to 12 dB between the channels
        .weak = 10 ^ (-12 * abs (.x) / 20)
        .strong = sqrt (2 / (1 + .weak ^ 2))
        .l = .strong * if .x > 0 then .weak else 1 fi
        .r = .strong * if .x < 0 then .weak else 1 fi
    endif
endproc

# The text that reads one output row from a sound with the source's channels.
# More than two channels: odd ones to the left, even ones to the right.
procedure sideText: .id, .side, .col$
    if n_ch <= 2
        .t$ = "object [" + string$ (.id) + ", " + string$ (min (n_ch, .side)) + ", " + .col$ + "]"
    else
        .t$ = "0"
        .n = 0
        for .c to n_ch
            if .c mod 2 = .side mod 2
                .n += 1
                .t$ = .t$ + " + object [" + string$ (.id) + ", " + string$ (.c) + ", " + .col$ + "]"
            endif
        endfor
        .t$ = "(" + .t$ + ") / " + string$ (.n)
        .t$ = "(" + .t$ + ")"
    endif
endproc

# Add a genome to sound .canvas, starting .offset samples in
procedure mix: .id, .canvas, .offset
    @decode: .id
    ePlace# = zero# (evN + 1)
    .level = 1 / sqrt (n_voices)
    .k = 0
    .v = 0
    for .i to evN
        if eVoi# [.i] <> .v
            .v = eVoi# [.i]
            .k = 0
        endif
        .k += 1
        @transformed: eSeg# [.i], eSt# [.i]
        .n = min (eLen# [.i], transformed.n)
        .g = .level * 10 ^ (eGain# [.i] / 20)
        .in = if eIn# [.i] > 0 then eIn# [.i] else min (0.003 * fs, .n / 4) fi
        .out = if eOut# [.i] > 0 and .n = eLen# [.i] then eOut# [.i] else min (0.003 * fs, .n / 4) fi
        .in = max (1, min (round (.in), floor (.n / 2)))
        .out = max (1, min (round (.out), floor (.n / 2)))
        .at = .offset + eOn# [.i]
        .col$ = "col - " + string$ (.at - transformed.shift)
        if transformed.shift > .at
            .col$ = "col + " + string$ (transformed.shift - .at)
        endif
        .from# = { 1, .in + 1, .n - .out + 1 }
        .to# = { .in, .n - .out, .n }
        # raised-cosine ends; at a join both sides add up to 1
        .e$ [1] = " * (0.5 - 0.5 * cos (pi * (col - " + string$ (.at) + " - 0.5) / " + string$ (.in) + "))"
        .e$ [2] = ""
        .e$ [3] = " * (0.5 + 0.5 * cos (pi * (col - " + string$ (.at + .n - .out) + " - 0.5) / " + string$ (.out) + "))"
        .rows = 1
        .gain [1] = .g
        if output_mode = 2
            .rows = 2
            .x = 0
            if spatial
                @placeOf: .v, .k, eOn# [.i] / tN, ePan# [.i]
                .x = placeOf.x
            endif
            ePlace# [.i] = .x
            @placeGains: .x
            .gain [1] = .g * placeGains.l
            .gain [2] = .g * placeGains.r
        endif
        selectObject: .canvas
        for .part to 3
            if .to# [.part] >= .from# [.part]
                .t1 = (.at + .from# [.part] - 0.9) / fs
                .t2 = (.at + .to# [.part] - 0.1) / fs
                if output_mode = 2
                    for .r to 2
                        @sideText: transformed.id, .r, .col$
                        Formula (part): .t1, .t2, .r, .r, "self + " + string$ (.gain [.r]) + " * " + sideText.t$ + .e$ [.part]
                    endfor
                else
                    Formula (part): .t1, .t2, 1, n_ch, "self + " + string$ (.g) + " * object [" + string$ (transformed.id) + ", " + (if n_ch = 1 then "1" else "row" fi) + ", " + .col$ + "]" + .e$ [.part]
                endif
            endif
        endfor
    endfor
endproc

procedure canvas: .n, .name$
    .id = Create Sound from formula: .name$, if output_mode = 2 then 2 else n_ch fi, 0, .n / fs, fs, "0"
endproc

procedure render: .id
    .before = clockNow
    @clock: 7
    renders += 1
    @canvas: tN, "render"
    .snd = canvas.id
    @mix: .id, .snd, 0
    @clock: .before
endproc

# Only if a finished sound exceeds 0.95 it is lowered as a whole
procedure protectPeak: .snd
    selectObject: .snd
    .peak = Get absolute extremum: 0, 0, "None"
    .gain = 1
    if .peak > 0.95
        .gain = 0.95 / .peak
        Formula: "self * " + string$ (.gain)
    endif
endproc

# The acoustic side of a rendered genome, measured like the source
procedure listenTo: .id, .snd
    .before = clockNow
    @clock: 8
    @frameSums: .snd
    acOk = frameSums.ok
    if acOk
        @stretch: 1, tN
        acMean = exp (-norm (stretch.v# - srcMean#))
        .d = 0
        for .p to 6
            @stretch: round ((.p - 1) * tN / 6) + 1, round (.p * tN / 6)
            .d += exp (-norm (stretch.v# - row# (srcTraj##, .p)))
        endfor
        acTraj = .d / 6
        # neighbours as they sound in the mix; in polyphony the mix has no
        # neighbours of one voice, so the structural value stays
        acContrast = mea## [.id, 4]
        if n_voices = 1 and evN > 1
            .s = 0
            for .i to evN
                @stretch: eOn# [.i] + 1, eOn# [.i] + eLen# [.i]
                if .i > 1
                    .s += norm (stretch.v# - .last#)
                endif
                .last# = stretch.v#
            endfor
            acContrast = .s / (evN - 1)
        endif
        .o# = row# (obj##, .id)
        .o# [1] = 0.5 * acMean + 0.25 * acTraj + 0.25 * mea## [.id, 3]
        if n_voices = 1
            @contrastValue: acContrast
            .o# [2] = contrastValue.y
        endif
        acScore = sum (.o# * weight#) / sum (weight#)
    else
        # a failed analysis is no result, and certainly not a good one
        acMean = 0
        acTraj = 0
        acContrast = 0
        acScore = -1
    endif
    @clock: .before
endproc

# ------------------------------------------------------------------------------
# The choice among the finalists: all of them are rendered and measured
# ------------------------------------------------------------------------------

procedure chooseFinal
    @clock: 5
    if mode = 3
        # the reported trade-offs belong to the final population
        @fronts: popIds#, popN
        front# = fronts.f#
        frontN = 0
        for .i to popN
            frontN += front# [.i] = 1 and excess# [popIds# [.i]] = 0
        endfor
    endif
    finN = 0
    fin# = zero# (popN)
    if mode = 5
        finN = nPicked
        for .i to finN
            fin# [.i] = picked# [.i]
        endfor
    endif
    if finN = 0
        # Pareto: the members of the first front, by their weighted mean
        if mode = 3
            for .i to popN
                .x = popIds# [.i]
                fit# [.x] = qual# [.x] - 10 * (front# [.i] > 1)
            endfor
        endif
        @ranking: popIds#, popN
        for .i to min (finalists, popN)
            .x = ranking.o# [.i]
            if excess# [.x] = 0
                finN += 1
                fin# [finN] = .x
            endif
        endfor
        if finN = 0
            finN = 1
            fin# [1] = ranking.o# [1]
        endif
    endif
    bestId = fin# [1]
    .top = -10
    fins## = zero## (finN, 6)
    for .i to finN
        @render: fin# [.i]
        finSound [.i] = render.snd
        @listenTo: fin# [.i], render.snd
        fins## [.i, 1] = fin# [.i]
        fins## [.i, 2] = qual# [fin# [.i]]
        fins## [.i, 3] = acScore
        fins## [.i, 4] = acMean
        fins## [.i, 5] = acTraj
        fins## [.i, 6] = acContrast
        # the composer's own first choice stays the first
        if acScore > .top and (mode <> 5 or nPicked = 0)
            .top = acScore
            bestId = fin# [.i]
        endif
    endfor
    bestWarn = excess# [bestId] > 0
    @clock: 1
endproc

# ------------------------------------------------------------------------------
# Family tree
# ------------------------------------------------------------------------------

# The line of main parents of .id, founder first: lin# (nLin)
procedure lineage: .id
    .r# = zero# (genN + 2)
    nLin = 0
    .x = .id
    while .x > 0 and nLin < genN + 2
        nLin += 1
        .r# [nLin] = .x
        .x = mainPar# [.x]
    endwhile
    lin# = zero# (nLin)
    for .i to nLin
        lin# [.i] = .r# [nLin + 1 - .i]
    endfor
endproc

# .k stages from the founder to .id, all of them real ancestors. If the main
# line is too short, ancestors through the other parents join, by birth.
procedure stages: .id, .k
    @lineage: .id
    .all# = lin#
    .n = nLin
    if .n < .k
        .in# = zero# (nId)
        .in# [.id] = 1
        for .j to nId
            .x = nId + 1 - .j
            if .in# [.x]
                if parA# [.x] > 0
                    .in# [parA# [.x]] = 1
                endif
                if parB# [.x] > 0
                    .in# [parB# [.x]] = 1
                endif
            endif
        endfor
        # take the main line, then the best of the other ancestors
        .use# = zero# (nId)
        for .j to nLin
            .use# [lin# [.j]] = 1
        endfor
        while .n < .k and sum (.in#) > .n
            .b = 0
            for .x to nId
                if .in# [.x] and not .use# [.x]
                    if .b = 0
                        .b = .x
                    elsif born# [.x] < born# [.b] or (born# [.x] = born# [.b] and qual# [.x] > qual# [.b])
                        .b = .x
                    endif
                endif
            endfor
            .use# [.b] = 1
            .n += 1
        endwhile
        .all# = zero# (.n)
        .m = 0
        for .x to nId
            if .use# [.x]
                .m += 1
                .all# [.m] = .x
            endif
        endfor
    endif
    .m = min (.k, .n)
    stage# = zero# (.m)
    nStage = .m
    for .i to .m
        stage# [.i] = .all# [if .m = 1 then .n else 1 + round ((.i - 1) * (.n - 1) / (.m - 1)) fi]
    endfor
endproc

# Relatives of .id in the final population: those with the latest common
# ancestor first
procedure relatives: .id, .k
    .mark# = zero# (nId)
    .x = .id
    while .x > 0
        .mark# [.x] = 1
        .x = mainPar# [.x]
    endwhile
    stage# = zero# (.k)
    stage# [1] = .id
    nStage = 1
    .tie# = zero# (popN) - 1
    for .i to popN
        .x = popIds# [.i]
        if .x <> .id
            .y = .x
            while .y > 0 and .mark# [max (1, .y)] = 0
                .y = mainPar# [.y]
            endwhile
            .tie# [.i] = if .y > 0 then born# [.y] else -0.5 fi
        endif
    endfor
    unrelated = 0
    while nStage < .k and max (.tie#) > -1
        .i = imax (.tie#)
        nStage += 1
        stage# [nStage] = popIds# [.i]
        unrelated += .tie# [.i] < 0
        .tie# [.i] = -1
    endwhile
endproc

# .k members of .c# (.n of them) that differ most, starting with .first
procedure mostDifferent: .first, .c#, .n, .k
    stage# = zero# (.k)
    stage# [1] = .first
    nStage = 1
    .d# = zero# (.n) + 100
    repeat
        .x = stage# [nStage]
        .far = -1
        .best = 0
        for .i to .n
            @structureDistance: .x, .c# [.i]
            .y = structureDistance.d + 0.25 * norm (row# (beh##, .x) - row# (beh##, .c# [.i])) / sqrt (nBeh)
            if .c# [.i] = .x
                .y = -1
            endif
            .d# [.i] = min (.d# [.i], .y)
            if .d# [.i] > .far
                .far = .d# [.i]
                .best = .c# [.i]
            endif
        endfor
        if .far > 0.05 and nStage < .k
            nStage += 1
            stage# [nStage] = .best
        else
            .far = -1
        endif
    until .far < 0 or nStage = .k
endproc

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

procedure makeOutputs
    nOut = 1
    unrelated = 0
    stagesFound = 0
    outSound# = zero# (13)
    outId# = zero# (13)
    outName$# = { "Best Individual", "Alternative Individuals", "Pareto Collection", "Evolutionary Journey", "Family Portrait", "Ancestor and Descendants" }
    stage# = { bestId }
    nStage = 1
    .c# = zero# (popN + nArch)
    .n = 0
    if mode = 5 and nPicked > 1 and out_strategy = 1
        nStage = nPicked
        stage# = zero# (nPicked)
        for .i to nPicked
            stage# [.i] = picked# [.i]
        endfor
    elsif out_strategy = 2
        # valid genomes that are not worse than the population's average;
        # with species, the best of each species first
        .mean = hist## [genDone + 1, 2]
        for .i to popN + nArch
            .x = if .i <= popN then popIds# [.i] else arch# [.i - popN] fi
            if excess# [.x] = 0 and (qual# [.x] >= .mean - 0.1 or mode = 4)
                .n += 1
                .c# [.n] = .x
            endif
        endfor
        if n_species > 1
            stage# = zero# (n_species)
            nStage = 0
            for .k to n_species
                .best = 0
                for .i to popN
                    .x = popIds# [.i]
                    if species# [.x] = .k
                        if .best = 0
                            .best = .x
                        elsif qual# [.x] > qual# [.best]
                            .best = .x
                        endif
                    endif
                endfor
                nStage += 1
                stage# [nStage] = .best
            endfor
        elsif .n > 1
            @mostDifferent: bestId, .c#, .n, n_alt
        endif
    elsif out_strategy = 3
        if mode <> 3
            @fronts: popIds#, popN
            front# = fronts.f#
        endif
        for .i to popN
            if front# [.i] = 1 and excess# [popIds# [.i]] = 0
                .n += 1
                .c# [.n] = popIds# [.i]
            endif
        endfor
        if mode <> 3 and .n > 0
            # the winner must be a member itself
            .in = 0
            for .i to .n
                .in = max (.in, .c# [.i] = bestId)
            endfor
            if not .in
                bestId = .c# [1]
                stage# [1] = bestId
            endif
        endif
        if .n > 1
            @mostDifferent: bestId, .c#, .n, n_alt
        endif
    elsif out_strategy = 4 or out_strategy = 6
        @stages: bestId, stageN
    elsif out_strategy = 5
        @relatives: bestId, stageN
    endif
    @clock: 7
    .short$ = replace$ (title$, " ", "", 0)
    if out_strategy = 4 or out_strategy = 5
        # one Sound of the target duration; every stage is a whole structure.
        # Where there are fewer ancestors than places, the last one is repeated.
        @canvas: totalN, "GR_" + .short$ + if out_strategy = 4 then "_journey" else "_family" fi
        outSound# [1] = canvas.id
        .s# = zero# (stageN)
        for .i to stageN
            .s# [.i] = stage# [min (.i, nStage)]
            @mix: .s# [.i], canvas.id, (.i - 1) * tN
        endfor
        stagesFound = nStage
        stage# = .s#
        nStage = stageN
        outId# [1] = bestId
        renders += 1
    else
        nOut = nStage
        for .i to nOut
            outId# [.i] = stage# [.i]
            .id = 0
            for .j to finN
                if fin# [.j] = stage# [.i]
                    selectObject: finSound [.j]
                    .id = Copy: "out"
                endif
            endfor
            if .id = 0
                @render: stage# [.i]
                .id = render.snd
            endif
            outSound# [.i] = .id
            selectObject: .id
            if nOut = 1
                Rename: "GR_" + .short$
            elsif out_strategy = 6
                Rename: "GR_" + .short$ + "_stage" + string$ (.i) + "_gen" + string$ (born# [stage# [.i]])
            elsif out_strategy = 2 and n_species > 1
                Rename: "GR_" + .short$ + "_species" + string$ (.i)
            else
                Rename: "GR_" + .short$ + "_" + string$ (.i)
            endif
        endfor
    endif
    for .j to finN
        removeObject: finSound [.j]
    endfor
    # one common gain, so that the levels of several outputs stay comparable
    .peak = 0
    for .i to nOut
        selectObject: outSound# [.i]
        .x = Get absolute extremum: 0, 0, "None"
        .peak = max (.peak, .x)
    endfor
    outGain = if .peak > 0.95 then 0.95 / .peak else 1 fi
    if outGain < 1
        for .i to nOut
            selectObject: outSound# [.i]
            Formula: "self * " + string$ (outGain)
        endfor
    endif
    finalSound = outSound# [1]
    @clock: 1
endproc

# ------------------------------------------------------------------------------
# Interactive evolution
# ------------------------------------------------------------------------------

procedure interactiveEvolution
    nPicked = 0
    picked# = zero# (4)
    genDone = 0
    .go = 1
    .t$ = "The candidates are also in the Objects window. Tick the ones to breed from."
    while .go
        @aimsAt: 0
        # four that differ, best first
        @ranking: popIds#, popN
        .c# = zero# (popN)
        .n = 0
        for .i to popN
            .x = ranking.o# [.i]
            .old = 0
            for .j to nPicked
                .old = max (.old, picked# [.j] = .x)
            endfor
            # the parents of this round are not shown again
            if not .old and .n < max (4, ceiling (popN / 2))
                .n += 1
                .c# [.n] = .x
            endif
        endfor
        @mostDifferent: .c# [1], .c#, .n, 4
        .m = nStage
        .show# = stage#
        for .i to .m
            @render: .show# [.i]
            @protectPeak: render.snd
            .snd [.i] = render.snd
            selectObject: render.snd
            Rename: "Round" + string$ (genDone + 1) + "_candidate" + string$ (.i)
            .tick [.i] = 0
        endfor
        selectObject: .snd [1]
        for .i from 2 to .m
            plusObject: .snd [.i]
        endfor
        .back = clockNow
        repeat
            beginPause: "Interactive Evolution, round " + string$ (genDone + 1)
                comment: .t$
                for .i to .m
                    .x = .show# [.i]
                    boolean: "Candidate " + string$ (.i), .tick [.i]
                    comment: "      " + string$ (genomeN# [.x]) + " events; recurrence " + fixed$ (mea## [.x, 6], 2) + ", contrast " + fixed$ (mea## [.x, 4], 2) + ", silence " + fixed$ (mea## [.x, 12], 2)
                endfor
                comment: "Breed = a new generation from the ticked ones. Finish = keep the ticked ones."
            .n$ = ""
            if .m = 4
                .k = endPause: "Finish", "Play 1", "Play 2", "Play 3", "Play 4", "Breed", 6, 0
            elsif .m = 3
                .k = endPause: "Finish", "Play 1", "Play 2", "Play 3", "Breed", 5, 0
            elsif .m = 2
                .k = endPause: "Finish", "Play 1", "Play 2", "Breed", 4, 0
            else
                .k = endPause: "Finish", "Play 1", "Breed", 3, 0
            endif
            if .k > 0
                for .i to .m
                    .tick [.i] = candidate_'.i'
                endfor
                if .k >= 2 and .k <= .m + 1
                    selectObject: .snd [.k - 1]
                    Play
                endif
            endif
        until .k <= 1 or .k = .m + 2
        # the time spent listening is not computing time
        .away = stopwatch
        .new = 0
        for .i to .m
            .new += .tick [.i]
        endfor
        if .new > 0
            nPicked = 0
            for .i to .m
                if .tick [.i]
                    nPicked += 1
                    picked# [nPicked] = .show# [.i]
                endif
            endfor
        endif
        for .i to .m
            removeObject: .snd [.i]
        endfor
        if .k <= 1
            .go = 0
        elsif genDone >= genN
            .go = 0
            appendInfoLine: "The limit of ", genN, " rounds is reached."
        else
            genDone += 1
            gen = genDone
            appendInfoLine: "Round ", genDone, ": ", if .new > 0 then string$ (.new) + " candidate(s) chosen" else "nothing ticked: parents as before" fi
            @breedRound
        endif
    endwhile
    if nPicked = 0
        appendInfoLine: "No candidate was chosen: the result is the best-scoring structure."
    endif
endproc

procedure breedRound
    .id# = zero# (2 * popN)
    .n = 0
    for .i to nPicked
        .n += 1
        .id# [.n] = picked# [.i]
    endfor
    if nPicked = 0
        for .i to popN
            .n += 1
            .id# [.n] = popIds# [.i]
        endfor
    endif
    .parents = .n
    .first = .n + 1
    while .n < .parents + popN
        childNo = .n
        .a = .id# [randomInteger (1, .parents)]
        .b = .id# [randomInteger (1, .parents)]
        # one parent alone: sometimes a partner from the rest of the population
        if .parents = 1 and randomUniform (0, 1) < 0.3
            .b = popIds# [randomInteger (1, popN)]
        endif
        @offspring: .a, .b, gen
        .n += 1
        .id# [.n] = newId
        @objectives: newId
    endwhile
    # the composer's choice always survives; the rest by the usual rule
    .kids# = zero# (popN)
    for .i to popN
        .kids# [.i] = .id# [.parents + .i]
    endfor
    if nPicked > 0
        .old# = zero# (nPicked)
        for .i to nPicked
            .old# [.i] = picked# [.i]
        endfor
        @ranking: .kids#, popN
        for .i to popN
            popIds# [.i] = if .i <= nPicked then .old# [.i] else ranking.o# [.i - nPicked] fi
        endfor
    else
        @selectDistinct: .id#, .n
    endif
    @record: gen
endproc

# ------------------------------------------------------------------------------
# Report and tables
# ------------------------------------------------------------------------------

procedure structuralReport
    appendInfoLine: ""
    if mode = 5 and nPicked > 0 and out_strategy = 1
        outName$# [1] = "the composer's choice"
    endif
    appendInfoLine: "RESULT: ", title$, ", ", modeName$# [mode], ", ", outName$# [out_strategy]
    for .i to nOut
        selectObject: outSound# [.i]
        .n$ = selected$ ("Sound")
        .d = Get total duration
        appendInfoLine: "  ", .n$, ": ", fixed$ (.d, 3), " s"
    endfor
    if out_strategy >= 4 or nStage > 1
        appendInfoLine: "  individuals (number/generation of birth/share of events taken over unchanged):"
        .t$ = "   "
        for .i to nStage
            .x = stage# [.i]
            .t$ = .t$ + " " + string$ (.x - refLast) + "/" + string$ (born# [.x]) + "/" + if born# [.x] = 0 then "founder" else fixed$ (kept# [.x], 2) fi
        endfor
        appendInfoLine: .t$
        if out_strategy = 4 and stagesFound < stageN
            appendInfoLine: "  NOTE: only ", stagesFound, " ancestors exist; the last one is repeated."
        endif
        if out_strategy = 5 and unrelated > 0
            appendInfoLine: "  NOTE: ", unrelated, " of them have no common founder with the first one."
        endif
    endif
    @decode: bestId
    appendInfoLine: "First individual: number ", bestId - refLast, ", born in generation ", born# [bestId], ", ", genomeN# [bestId], " events, ", n_voices, " voice(s)"
    .t$ = "  objectives (0-1):"
    for .j to 8
        if weight# [.j] > 0
            .t$ = .t$ + "  " + objName$# [.j] + " " + fixed$ (obj## [bestId, .j], 2)
        endif
    endfor
    appendInfoLine: .t$
    .a$ = if mode = 3 then "" else " (aim " + fixed$ (aimC, 2) + ")" fi
    .b$ = if mode = 3 then "" else " (aim " + fixed$ (aimR, 2) + ")" fi
    .c$ = if mode = 3 then "" else " (aim " + fixed$ (aimD, 2) + ")" fi
    appendInfoLine: "  measured: contrast ", fixed$ (mea## [bestId, 4], 2), .a$, ", recurrence ", fixed$ (mea## [bestId, 6], 2), .b$, ", diversity ", fixed$ ((mea## [bestId, 7] + mea## [bestId, 8]) / 2, 2), .c$
    appendInfoLine: "            silence ", fixed$ (mea## [bestId, 12], 2), ", events per second and voice ", fixed$ (mea## [bestId, 9], 1), ", whole founder motifs ", fixed$ (mea## [bestId, 19], 2), ", recalled from ancestors ", fixed$ (mea## [bestId, 20], 2)
    if bestWarn
        appendInfoLine: "  WARNING: no genome met all hard limits; this is the closest one."
        if excess# [bestId] > 1
            appendInfoLine: "           It is shorter than the target and ends with silence: use longer segments or a shorter target."
        endif
    endif
    appendInfoLine: "Finalists, all rendered and measured (structure score / score with acoustic identity and contrast / contrast in the audio):"
    for .i to finN
        appendInfoLine: "  ", if fins## [.i, 1] = bestId then "* " else "  " fi, fins## [.i, 1] - refLast, ": ", fixed$ (fins## [.i, 2], 3), " / ", fixed$ (fins## [.i, 3], 3), " / ", fixed$ (fins## [.i, 6], 2)
    endfor
    if mode = 3
        appendInfoLine: "Non-dominated individuals in the last population: ", frontN, " of ", popN, " (with respect to the active aims only)"
    endif
    if mode = 4
        appendInfoLine: "Novelty archive: ", nArch, " of ", archiveMax
    endif
    .t$ = "Operators applied:"
    for .i to nOp
        if opCount# [.i] > 0
            .t$ = .t$ + "  " + opName$# [.i] + " " + string$ (opCount# [.i])
        endif
    endfor
    appendInfoLine: .t$
    appendInfoLine: "Crossover: single ", crossCount# [1], ", multi ", crossCount# [2], ", section ", crossCount# [3], ", motif ", crossCount# [4], ", none ", crossCount# [5], "; new founders later: ", fresh
    appendInfoLine: "Duration repairs: end trimmed ", repairTrim, ", spacing adjusted ", repairSpace, ", group repeated ", repairGroup, ", still too short ", repairShort
    if outGain < 1
        appendInfoLine: "Level: lowered by ", fixed$ (-20 * log10 (outGain), 1), " dB as a whole (peak 0.95)"
    endif
endproc

procedure makeTables
    .t = Create Table with column names: "GR_events", 0, { "output", "individual", "voice", "event", "onset_s", "duration_s", "segment", "source_s", "semitones", "gain_dB", "position", "link_s", "part", "origin", "operator", "event_number", "motif" }
    .row = 0
    .o$# = { "parent A", "parent B", "ancestor", "new", "other voice" }
    for .q to nStage
        @decode: stage# [.q]
        for .i to evN
            .row += 1
            selectObject: .t
            Append row
            .v# = { .q, stage# [.q] - refLast, eVoi# [.i], .i, eOn# [.i] / fs, eLen# [.i] / fs, eSeg# [.i], (segA# [eSeg# [.i]] - 1) / fs, eSt# [.i], eGain# [.i], ePan# [.i], eLink# [.i], ePart# [.i] }
            for .j to 13
                .c$ = Get column label: .j
                Set numeric value: .row, .c$, .v# [.j]
            endfor
            Set string value: .row, "origin", .o$# [max (1, eOri# [.i])]
            Set string value: .row, "operator", if eOp# [.i] > 0 then opName$# [eOp# [.i]] else "-" fi
            Set numeric value: .row, "event_number", eNo# [.i]
            Set numeric value: .row, "motif", eTag# [.i]
        endfor
    endfor
    .t = Create Table with column names: "GR_history", genDone + 1, { "generation", "best", "mean", "min", "valid", "diversity", "kept", "archive", "identity", "contrast", "recurrence", "diversity_aim", "density", "rhythm", "motifs", "voices" }
    for .g to genDone + 1
        Set numeric value: .g, "generation", .g - 1
        for .j to 15
            .c$ = Get column label: .j + 1
            Set numeric value: .g, .c$, hist## [.g, if .j <= 7 then .j else .j + 1 fi]
        endfor
    endfor
    @lineage: bestId
    .t = Create Table with column names: "GR_lineage", nLin, { "individual", "generation", "parent_A", "parent_B", "main_parent", "kept", "recurrence", "contrast", "diversity", "events" }
    for .i to nLin
        .x = lin# [.i]
        .v# = { .x - refLast, born# [.x], max (0, parA# [.x] - refLast), max (0, parB# [.x] - refLast), max (0, mainPar# [.x] - refLast), kept# [.x], mea## [.x, 6], mea## [.x, 4], (mea## [.x, 7] + mea## [.x, 8]) / 2, genomeN# [.x] }
        for .j to 10
            .c$ = Get column label: .j
            Set numeric value: .i, .c$, .v# [.j]
        endfor
    endfor
endproc

###############################################################################
# STRUCTURAL ENGINE: FIGURE
# Everything drawn comes from the stored genomes and the rendered Sound.
###############################################################################

procedure area: .y1, .y2, .a, .b, .c, .d
    @areaX: 0.6, 7.7, .y1, .y2, .a, .b, .c, .d
endproc

procedure areaX: .x1, .x2, .y1, .y2, .a, .b, .c, .d
    Select outer viewport: 0, 8, .y1 - 0.2, .y2 + 0.3
    Font size: 7
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a, .b, .c, .d
endproc

procedure ground: .a, .b, .c, .d
    Paint rectangle: "{0.97, 0.97, 0.97}", .a, .b, .c, .d
endproc

procedure heading: .x1, .x2, .y, .t$
    Font size: 7
    Select inner viewport: .x1, .x2, .y - 0.18, .y
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.4, "half", .t$
endproc

# One colour per source segment: the hue runs with the place in the source
procedure segColour: .s
    .h = 5 * (.s - 1) / max (1, nSeg - 1)
    .i = floor (.h)
    .f = .h - .i
    .hi = if .s mod 2 then 0.85 else 0.72 fi
    .lo = 0.25
    .up = .lo + (.hi - .lo) * .f
    .dn = .hi - (.hi - .lo) * .f
    if .i = 0
        .r = .hi
        .g = .up
        .b = .lo
    elsif .i = 1
        .r = .dn
        .g = .hi
        .b = .lo
    elsif .i = 2
        .r = .lo
        .g = .hi
        .b = .up
    elsif .i = 3
        .r = .lo
        .g = .dn
        .b = .hi
    elsif .i = 4
        .r = .up
        .g = .lo
        .b = .hi
    else
        .r = .hi
        .g = .lo
        .b = .hi
    endif
    .c$ = "{" + fixed$ (.r, 2) + ", " + fixed$ (.g, 2) + ", " + fixed$ (.b, 2) + "}"
endproc

procedure tick: .range, .n
    .x = .range / .n
    .p = 10 ^ floor (log10 (.x))
    .s = if .x / .p <= 1 then .p else if .x / .p <= 2 then 2 * .p else if .x / .p <= 5 then 5 * .p else 10 * .p fi fi fi
endproc

# Which part of the output belongs to which individual
procedure pieces
    if out_strategy = 4 or out_strategy = 5
        .n = nStage
        .dur = totalN / fs
        .id# = stage#
    else
        .n = 1
        .dur = tN / fs
        .id# = { stage# [1] }
    endif
endproc

procedure structuralFigure
    @pieces
    .dur = pieces.dur
    .step = tN / fs
    Erase all
    Solid line
    Line width: 1
    # ---- title
    Select outer viewport: 0, 8, 0, 0.5
    Font size: 12
    Select inner viewport: 0.6, 7.7, 0.02, 0.48
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Genetic Recomposer v2.0##"
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    .name$ = replace$ (soundName$, "_", "\_ ", 0)
    .name$ = replace$ (.name$, "%", "\% ", 0)
    .name$ = replace$ (.name$, "#", "\# ", 0)
    .name$ = replace$ (.name$, "^", "\^ ", 0)
    Text: 0.5, "centre", 0.22, "half", .name$ + " | " + title$ + " | " + modeName$# [mode] + " | " + outName$# [out_strategy]

    # ---- source with its segments
    .y1 = 0.78
    .y2 = 1.33
    @heading: 0.6, 7.7, .y1, "##Source##: one colour for each of the " + string$ (nSeg) + " segments; the same colours are used below"
    @area: .y1, .y2, 0, inputDuration, 0, 1
    for .i to nSeg
        @segColour: .i
        Paint rectangle: segColour.c$, (segA# [.i] - 1) / fs, (segA# [.i] - 1 + segN# [.i]) / fs, 0, 0.16
    endfor
    Select inner viewport: 0.6, 7.7, .y1, .y2 - 0.09
    selectObject: src_id
    Colour: "{0.40, 0.40, 0.40}"
    Draw: 0, 0, 0, 0, "no", "Curve"
    @area: .y1, .y2, 0, inputDuration, 0, 1
    Colour: "Black"
    Draw inner box
    @tick: inputDuration, 8
    Marks bottom every: 1, tick.s, "yes", "yes", "no"

    # ---- the structure at its real times, one lane per voice
    .y1 = 1.80
    .y2 = .y1 + if n_voices = 1 then 0.55 else 0.3 * n_voices fi
    @heading: 0.6, 7.7, .y1, "##Structure of the result##: events at their real times" + if n_voices > 1 then ", one lane per voice" else "" fi + "; height = varispeed (middle line = original speed)"
    @area: .y1, .y2, 0, .dur, 0, n_voices
    @ground: 0, .dur, 0, n_voices
    .r = max (1, maxShift)
    for .q to pieces.n
        @decode: pieces.id# [.q]
        for .i to evN
            @segColour: eSeg# [.i]
            .x1 = (.q - 1) * .step + eOn# [.i] / fs
            .x2 = .x1 + eLen# [.i] / fs
            .c = n_voices - eVoi# [.i] + 0.5 + 0.3 * eSt# [.i] / .r
            Paint rectangle: segColour.c$, .x1, .x2, .c - 0.17, .c + 0.17
        endfor
    endfor
    Colour: "{0.60, 0.60, 0.60}"
    Dotted line
    for .v to n_voices
        Draw line: 0, .v - 0.5, .dur, .v - 0.5
    endfor
    Solid line
    Colour: "Black"
    for .v to n_voices - 1
        Draw line: 0, .v, .dur, .v
    endfor
    Draw inner box
    if n_voices > 1
        for .v to n_voices
            One mark left: n_voices - .v + 0.5, "no", "no", "no", "voice " + string$ (.v)
        endfor
    endif
    @stageLines: .step, n_voices, 0

    # ---- where the events come from
    .y1 = .y2 + 0.24
    .y2 = .y1 + 0.18
    @area: .y1, .y2, 0, .dur, 0, 1
    @ground: 0, .dur, 0, 1
    for .q to pieces.n
        @decode: pieces.id# [.q]
        for .i to evN
            .x1 = (.q - 1) * .step + eOn# [.i] / fs
            .x2 = .x1 + eLen# [.i] / fs
            .v = eVoi# [.i]
            .a = 1 - .v / n_voices
            .b = 1 - (.v - 1) / n_voices
            .c$ = "{0.55, 0.55, 0.60}"
            if born# [pieces.id# [.q]] > 0
                .c$ = "{0.20, 0.45, 0.75}"
                if eOri# [.i] = 2
                    .c$ = "{0.30, 0.65, 0.40}"
                elsif eOri# [.i] = 3
                    .c$ = "{0.60, 0.35, 0.70}"
                elsif eOri# [.i] = 4
                    .c$ = "{0.85, 0.35, 0.15}"
                elsif eOri# [.i] = 5
                    .c$ = "{0.90, 0.70, 0.20}"
                endif
            endif
            Paint rectangle: .c$, .x1, .x2, .a, .b
            if eOp# [.i] > 0 and eOri# [.i] <= 2
                # inherited, but changed by an operator
                Paint rectangle: "{0.10, 0.10, 0.10}", .x1, .x2, .a, .a + 0.25 * (.b - .a)
            endif
        endfor
    endfor
    Colour: "Black"
    Draw inner box
    @stageLines: .step, 1, 0
    @heading: 0.6, 7.7, .y1, "##Origin of each event##"
    @legend: .y1

    # ---- result: waveform
    .y1 = .y2 + 0.24
    .y2 = .y1 + 0.5
    @heading: 0.6, 7.7, .y1, "##Result##: " + fixed$ (.dur, 2) + " s" + if nOut > 1 then " (the first of " + string$ (nOut) + " Sounds)" else "" fi
    @area: .y1, .y2, 0, .dur, -1, 1
    selectObject: finalSound
    Colour: "{0.30, 0.60, 0.50}"
    Draw: 0, 0, 0, 0, "no", "Curve"
    @area: .y1, .y2, 0, .dur, -1, 1
    Colour: "Black"
    Draw inner box

    # ---- playback map
    .y1 = .y2 + 0.24
    .y2 = .y1 + 0.75
    @heading: 0.6, 7.7, .y1, "##Playback map##: place in the source against time in the result"
    @area: .y1, .y2, 0, .dur, 0, inputDuration
    @ground: 0, .dur, 0, inputDuration
    Line width: 1.6
    for .q to pieces.n
        @decode: pieces.id# [.q]
        for .i to evN
            .x1 = (.q - 1) * .step + eOn# [.i] / fs
            .a = (segA# [eSeg# [.i]] - 1) / fs
            @voiceColour: eVoi# [.i]
            Colour: voiceColour.c$
            Draw line: .x1, .a, .x1 + eLen# [.i] / fs, min (inputDuration, .a + eLen# [.i] / fs * 2 ^ (eSt# [.i] / 12))
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    Draw inner box
    @tick: inputDuration, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @tick: .dur, 10
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text left: "yes", "Source (s)"
    Text bottom: "yes", "Time (s)"
    @stageLines: .step, inputDuration, 0

    # ---- history, left; diversity, right
    .y1 = .y2 + 0.56
    .y2 = .y1 + 0.85
    @drawHistory: .y1, .y2

    # ---- lineage, left; recurrence or trade-offs, right
    .y1 = .y2 + 0.56
    .y2 = .y1 + 1.25
    @drawLineage: .y1, .y2
    if mode = 3
        @drawTradeOff: .y1, .y2
    else
        @drawRecurrence: .y1, .y2
    endif

    # ---- summary
    .y1 = .y2 + 0.42
    .y2 = .y1 + 0.56
    @summaryPanel: .y1, .y2
    Select outer viewport: 0, 8, 0, .y2 + 0.08
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
endproc

procedure stageLines: .step, .top, .bottom
    if pieces.n > 1
        Colour: "Black"
        for .q to pieces.n - 1
            Draw line: .q * .step, .bottom, .q * .step, .top
        endfor
    endif
endproc

procedure voiceColour: .v
    .r# = { 0.20, 0.85, 0.20, 0.60, 0.75, 0.35 }
    .g# = { 0.45, 0.35, 0.60, 0.35, 0.60, 0.35 }
    .b# = { 0.75, 0.15, 0.35, 0.70, 0.10, 0.40 }
    .c$ = "{" + fixed$ (.r# [.v], 2) + ", " + fixed$ (.g# [.v], 2) + ", " + fixed$ (.b# [.v], 2) + "}"
endproc

procedure legend: .y
    Font size: 6
    Select inner viewport: 2.0, 7.7, .y - 0.18, .y
    Axes: 0, 57, 0, 1
    .t$# = { "parent A", "parent B", "ancestor", "new", "other voice", "founder", "black edge: changed" }
    .c$# = { "{0.20, 0.45, 0.75}", "{0.30, 0.65, 0.40}", "{0.60, 0.35, 0.70}", "{0.85, 0.35, 0.15}", "{0.90, 0.70, 0.20}", "{0.55, 0.55, 0.60}", "{0.10, 0.10, 0.10}" }
    for .i to 7
        .x = 1 + (.i - 1) * 7.5
        Paint rectangle: .c$# [.i], .x, .x + 0.9, 0.2, 0.65
        Colour: "{0.25, 0.25, 0.35}"
        Text: .x + 1.2, "left", 0.4, "half", .t$# [.i]
    endfor
endproc

procedure drawHistory: .y1, .y2
    .g = genDone
    .n = .g + 1
    .lo = 1
    .hi = 0
    for .i to .n
        .lo = min (.lo, hist## [.i, 3])
        .hi = max (.hi, hist## [.i, 1])
    endfor
    .hi = min (1, .hi + 0.03)
    .lo = max (0, min (.lo - 0.03, .hi - 0.1))
    .xm = max (1, .g)
    @heading: 0.6, 3.85, .y1, if mode = 3 then "##Mean of the objectives## (not what selects here): best, mean, lowest" else "##Aims met##: best (green), mean, lowest of the valid" fi
    @areaX: 0.6, 3.85, .y1, .y2, 0, .xm, .lo, .hi
    @ground: 0, .xm, .lo, .hi
    .c$# = { "{0.20, 0.60, 0.25}", "{0.40, 0.55, 0.40}", "{0.60, 0.50, 0.40}" }
    .w# = { 2, 1.5, 1 }
    for .k to 3
        Colour: .c$# [4 - .k]
        Line width: .w# [4 - .k]
        for .i from 2 to .n
            Draw line: .i - 2, max (.lo, hist## [.i - 1, 4 - .k]), .i - 1, max (.lo, hist## [.i, 4 - .k])
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    Draw inner box
    @tick: .hi - .lo, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    @tick: .xm, 6
    Marks bottom every: 1, max (1, tick.s), "yes", "yes", "no"
    Text bottom: "yes", "Generation"

    @heading: 4.45, 7.7, .y1, "##Population##: structural diversity (blue), valid share (grey), taken over (orange)"
    @areaX: 4.45, 7.7, .y1, .y2, 0, .xm, 0, 1.02
    @ground: 0, .xm, 0, 1.02
    .c$# = { "{0.60, 0.60, 0.60}", "{0.20, 0.45, 0.75}", "{0.85, 0.50, 0.15}" }
    for .k to 3
        Colour: .c$# [.k]
        Line width: if .k = 2 then 2 else 1 fi
        for .i from 2 to .n
            if .k < 3 or .i > 2
                Draw line: .i - 2, hist## [.i - 1, 3 + .k], .i - 1, hist## [.i, 3 + .k]
            endif
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    Draw inner box
    Marks left every: 1, 0.25, "yes", "yes", "no"
    Marks bottom every: 1, max (1, tick.s), "yes", "yes", "no"
    Text bottom: "yes", "Generation"
endproc

# Real ancestors of the result, founder on top: what stays, moves and returns
procedure drawLineage: .y1, .y2
    @lineage: outId# [1]
    .m = min (8, nLin)
    @heading: 0.6, 4.75, .y1, "##Line of the result##: its real ancestors (generation of birth; share taken over unchanged)"
    @areaX: 0.75, 4.35, .y1, .y2, 0, tN / fs, 0, .m
    @ground: 0, tN / fs, 0, .m
    for .q to .m
        .x = lin# [if .m = 1 then 1 else 1 + round ((.q - 1) * (nLin - 1) / (.m - 1)) fi]
        @decode: .x
        for .i to evN
            @segColour: eSeg# [.i]
            .c = .m - .q + 0.12 + 0.76 * (n_voices - eVoi# [.i]) / n_voices
            Paint rectangle: segColour.c$, eOn# [.i] / fs, (eOn# [.i] + eLen# [.i]) / fs, .c, .c + 0.76 / n_voices
        endfor
        Colour: "Black"
        Text: -0.01 * tN / fs, "right", .m - .q + 0.5, "half", "g" + string$ (born# [.x])
        Text: 1.01 * tN / fs, "left", .m - .q + 0.5, "half", if born# [.x] = 0 then "founder" else fixed$ (kept# [.x], 2) fi
    endfor
    Draw inner box
    @tick: tN / fs, 6
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Time in the structure (s)"
endproc

# Events against events: a dot where the same segment is used
procedure drawRecurrence: .y1, .y2
    @decode: outId# [1]
    .t = tN / fs
    .side = .y2 - .y1
    @heading: 5.5, 7.95, .y1, "##Recurrence##: same segment; dark = in a motif"
    @areaX: 5.95, 5.95 + .side, .y1, .y2, 0, .t, 0, .t
    @ground: 0, .t, 0, .t
    # by segment, so that only real pairs are visited
    for .p to 2
        for .i to evN
            for .j to evN
                if eSeg# [.i] = eSeg# [.j] and .i <> .j
                    .dark = 0
                    if .i < evN and .j < evN
                        .dark = eSeg# [.i + 1] = eSeg# [.j + 1] and eSeg# [.i + 1] <> eSeg# [.i]
                    endif
                    if .i > 1 and .j > 1 and not .dark
                        .dark = eSeg# [.i - 1] = eSeg# [.j - 1] and eSeg# [.i - 1] <> eSeg# [.i]
                    endif
                    if .dark = .p - 1
                        Paint rectangle: if .dark then "{0.15, 0.25, 0.55}" else "{0.75, 0.80, 0.90}" fi, eOn# [.i] / fs, (eOn# [.i] + eLen# [.i]) / fs, eOn# [.j] / fs, (eOn# [.j] + eLen# [.j]) / fs
                    endif
                endif
            endfor
        endfor
    endfor
    Colour: "{0.60, 0.60, 0.60}"
    Draw line: 0, 0, .t, .t
    Colour: "Black"
    Draw inner box
    @tick: .t, 4
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", "Time (s)"
endproc

procedure drawTradeOff: .y1, .y2
    # the two active aims that vary most in the last population
    .s# = zero# (8)
    for .j to 8
        .c# = zero# (popN)
        for .i to popN
            .c# [.i] = obj## [popIds# [.i], .j]
        endfor
        .s# [.j] = if weight# [.j] > 0 then stdev (.c#) + 1e-9 else 0 fi
    endfor
    .a = imax (.s#)
    .s# [.a] = -1
    .b = imax (.s#)
    .side = .y2 - .y1
    @heading: 5.5, 7.95, .y1, "##Trade-offs##: green = non-dominated, ring = output"
    .r# = { 1, 0, 1, 0 }
    for .i to popN
        .x = obj## [popIds# [.i], .a]
        .y = obj## [popIds# [.i], .b]
        .r# = { min (.r# [1], .x), max (.r# [2], .x), min (.r# [3], .y), max (.r# [4], .y) }
    endfor
    .dx = max (0.02, .r# [2] - .r# [1]) * 0.12
    .dy = max (0.02, .r# [4] - .r# [3]) * 0.12
    .x1 = .r# [1] - .dx
    .x2 = .r# [2] + .dx
    .z1 = .r# [3] - .dy
    .z2 = .r# [4] + .dy
    @areaX: 5.95, 5.95 + .side, .y1, .y2, .x1, .x2, .z1, .z2
    @ground: .x1, .x2, .z1, .z2
    for .i to popN
        Paint circle (mm): if front# [.i] = 1 then "{0.20, 0.60, 0.25}" else "{0.70, 0.70, 0.70}" fi, obj## [popIds# [.i], .a], obj## [popIds# [.i], .b], 1.2
    endfor
    Colour: "Black"
    if out_strategy <= 3
        for .i to nOut
            Draw circle (mm): obj## [outId# [.i], .a], obj## [outId# [.i], .b], 2
        endfor
    endif
    Draw inner box
    @tick: .x2 - .x1, 3
    Marks bottom every: 1, tick.s, "yes", "yes", "no"
    @tick: .z2 - .z1, 3
    Marks left every: 1, tick.s, "yes", "yes", "no"
    Text bottom: "yes", objName$# [.a]
    Text left: "yes", objName$# [.b]
endproc

procedure summaryPanel: .y1, .y2
    Select outer viewport: 0, 8, .y1 - 0.05, .y2 + 0.05
    Font size: 6
    Select inner viewport: 0.6, 7.7, .y1, .y2
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    .x = outId# [1]
    Text: 0.01, "left", 0.78, "half", "##Result##  born in generation " + string$ (born# [.x]) + ";  " + string$ (genomeN# [.x]) + " events;  contrast " + fixed$ (mea## [.x, 4], 2) + ";  recurrence " + fixed$ (mea## [.x, 6], 2) + ";  diversity " + fixed$ ((mea## [.x, 7] + mea## [.x, 8]) / 2, 2) + ";  silence " + fixed$ (mea## [.x, 12], 2) + ";  whole founder motifs " + fixed$ (mea## [.x, 19], 2) + ";  recalled " + fixed$ (mea## [.x, 20], 2)
    .t$ = "##Objectives##"
    for .j to 8
        if weight# [.j] > 0
            .t$ = .t$ + "  " + objName$# [.j] + " " + fixed$ (obj## [.x, .j], 2) + ";"
        endif
    endfor
    .t$ = .t$ + "  mutation strength " + fixed$ (mut_strength, 2) + ";  preservation " + fixed$ (preserve, 2)
    Text: 0.01, "left", 0.5, "half", .t$
    Text: 0.01, "left", 0.22, "half", "##Evolution##  population " + string$ (popN) + ";  generations " + string$ (genDone) + ";  seed " + seedLabel$ + ";  " + string$ (nId - refLast) + " individuals evaluated, " + string$ (renders) + " rendered" + if n_voices > 1 then ";  voices " + string$ (n_voices) else "" fi + if spatial then ";  voice spread " + fixed$ (voice_spread, 2) else "" fi
    Colour: "Black"
    Draw inner box
endproc
