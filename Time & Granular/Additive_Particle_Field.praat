# ============================================================
# Praat AudioTools - Additive_Particle_Field.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.0 (2027) - spectral ecology
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Additive synthesis of particles that carry spectral identities. The
#   source recording supplies a vocabulary of spectra, a pitch and an
#   energy contour. New particles take their spectrum from the source,
#   from earlier particles, from remembered ancestors, or from a mixture
#   of these; they mutate, respond to the particles that are sounding, and
#   evolve inside. No fragment of the source waveform is used.
#
#   One engine, seven layers:
#     1 source analysis         spectra, peaks, envelope, pitch, periodicity
#     2 spectral identity       list of (log2 frequency ratio, amplitude,
#                               trait) + noise share; the reference
#                               frequency is kept apart from it
#     3 creation, inheritance   source, parent and founder are blended by
#                               matching components in log frequency
#     4 inner evolution         birth, death and glide of every partial
#     5 field                   occupancy of frequency bands by what sounds
#                               now; attraction, repulsion, competition
#     6 memory and form         memory in seconds, ancestors, trajectories
#     7 realization             phase-continuous oscillators, sample grid
#
#   Three time scales: partials in a particle (4), relations between
#   particles (3, 5), the whole field over the output duration (6).
#
#   Select one Sound (any number of channels). Needs Praat 6.3 or later.
#
# Identity of a new particle:
#   history  = blend (founder of the family, parent; Inheritance)
#   identity = blend (source now, history; 1 - Source_fidelity)
#   then mutation, then the forces of the field, then harmonic divergence.
#   Source_fidelity 1 = source only. It is not a wet/dry control.
#
# Changelog v1.0 (2027):
#   - SILENCE: a silent source now gives a silent output. In v0.5.1 it gave
#     noise particles, normalized to a peak of 0.95, because an undefined
#     pitch was read as "unvoiced" and an undefined intensity maximum was
#     not noticed. Silent frames no longer create particles unless
#     Emergence_from_silence is switched on.
#   - EDGES: particles in the first and last 40 ms or so of the source were
#     silent, because Intensity is undefined there. They now take the
#     nearest measured value.
#   - NOISE: unpitched frames gave white noise. The noise is now shaped by
#     the measured spectral envelope, and its share follows the measured
#     periodicity, so that tone and noise form a continuum.
#   - ANALYSIS: local spectra (power summed over channels), spectral peaks,
#     envelope, centroid, spread, flatness, flux, periodicity.
#   - TEMPLATES: Harmonic and Inharmonic as before; Source peaks, Source
#     envelope and Abstract are new.
#   - INHERITANCE, MUTATION, FAMILIES with parent, generation and measured
#     distances for every particle.
#   - PARTIALS have their own birth, death, edges, amplitude and frequency
#     line. Before, all partials of a particle shared one envelope.
#   - HARMONICITY is continuous: ratios move towards or away from whole
#     numbers, inside a particle and over the form.
#   - FIELD: attraction, repulsion and competition use the particles that
#     really sound at the onset of the new one.
#   - MEMORY is measured in seconds, not in particles.
#   - FORM: ten trajectories over the elapsed output time.
#   - SCHEDULING: source-driven and field-driven timing added. Onsets lie
#     on whole samples.
#   - ENGINE: oscillators are computed as vectors with a phase that is the
#     exact integral of the frequency line.
#   - OUTPUT LEVEL: normalize (as before), attenuate only, or leave.
#   - Random_seed, with a separate random stream for each process.
#   - The conventional presets keep their parameters. Differences: shaped
#     noise, silent frames, and 1.5 ms edges on the Rectangular envelope,
#     which used to start and stop with a step.
#
# Changelog v0.5.1:
#   Visualization alignment only; DSP is unchanged.
#     - Reworked Picture output to the current Praat AudioTools visual system:
#       title/subtitle, Source, one signature Particle field, Output, Summary.
#     - Unified the two legacy particle plots into one direct process view:
#       x = time, y = pitch anchor, colour = pan, marker size = intensity,
#       grey = unvoiced/noise particle.
#     - Moved panel headings inside the panels and added a labelled Summary.
#     - Sanitized underscores in dynamic object names for Picture text.
#
# Changelog v0.5:
#   Spectral particle redesign:
#     - Each voiced particle is now an additive micro-spectrum rather than
#       a single sine oscillator. Custom controls expose partial count,
#       spectral brightness, and harmonic vs bell-inharmonic spectra.
#     - Partial amplitudes are power-law weighted and normalized so adding
#       more partials changes timbre without uncontrolled gain growth.
#     - Partials above 95% of Nyquist are omitted automatically.
#     - Randomized starting phases reduce phase-locked, organ-like buildup.
#     - Unvoiced analysis frames no longer fall back to a fixed 200 Hz sine.
#       They render short broadband noise particles, preserving fricative and
#       transient brightness instead of forcing everything into the low band.
#     - Shimmer and Long Resonance use stretched inharmonic partial ratios
#       for a more bell-like spectrum; other presets remain harmonic.
#     - Visualization and Info output now report spectral configuration and
#       distinguish voiced from unvoiced particles.
#
# Changelog v0.4:
#   DSP / correctness fixes:
#     - Intensity now controls particle amplitude in the correct domain.
#       Intensity values are dB SPL; v0.3 divided dB by 100 and also
#       mixed in one instantaneous waveform sample, making amplitude
#       phase-dependent and compressing the intended dynamic contour.
#       v0.4 converts dB differences to linear amplitude ratios:
#         amp = 10^((I(t) - Imax)/20)
#       and uses the smoothed Intensity contour directly.
#     - FIXED: Linear and Exponential distributions placed their final
#       particle exactly at the Sound end time, giving it zero duration.
#       All distributions now schedule starts over [0, duration-grainDur]
#       so particles can render at their requested full duration.
#     - FIXED: Pitch-derived pan used a cosine cycle, so pan was not
#       monotonic with pitch (low and high pitches could land on the same
#       side). It now maps minPitch..maxPitch directly to L..R.
#     - FIXED: non-zero Sound time domains. Analysis uses absolute source
#       time while synthesis/visualization use a zero-based output time.
#     - Gaussian envelope is now edge-normalized to reach zero at both
#       boundaries, reducing boundary clicks.
#     - Intensity analysis pitch floor now matches the pitch analysis
#       floor (minPitch) instead of using a separate hard-coded 100 Hz.
#     - Sub-millisecond grains are no longer silently discarded; the
#       minimum renderable grain is tied to the Sound sample period.
#     - Added particle-count validation and safe normalization for silent
#       results. Fixed-pan validation is applied only when Fixed mode is used.
#
# Changelog v0.3:
#   TIER 3 (performance, audio bit-identical):
#     - MAJOR speedup. v0.2 placed each grain into the full-length
#       mixL/mixR buffers with a whole-buffer `Formula`:
#         Formula: "if x >= tStart and x <= tEnd then self +
#                   object(grain, x) * gainL else self fi"
#       That iterated EVERY sample of the full-duration buffer for
#       EVERY particle (twice -- L and R), returning `else self`
#       for ~99.9% of samples. For Dense Cloud (300 particles) on
#       a 60 s input that is ~1.5 billion sample evaluations,
#       almost all wasted. v0.3 uses `Formula (part)` over only
#       the grain's time range:
#         Formula (part): grainStart, grainEnd, 1, 1,
#                         "self + object(grain, x) * gainL"
#       Same samples modified, same arithmetic -- bit-identical
#       output -- but each grain touches only ~grain_duration_s
#       worth of samples instead of the whole buffer. Speedup
#       scales with duration / grain_duration_s; typically
#       100-1000x on the synthesis loop, which dominates runtime.
#
#   TIER 2 (real bug, audio bit-identical):
#     - FIXED: legend text positioning. v0.2's legend panel
#       (outer viewport 0,8,5.1,5.4) set no Axes, so it inherited
#       `Axes: 0, duration, 0, 1` from the pan/amplitude panel.
#       The legend `Text: 1.5, "centre", 0.5, ...` was placed at
#       time=1.5 s / pan=0.5 in those inherited axes, so its
#       horizontal position depended on `duration` and fell off
#       the panel entirely for short inputs (duration < 1.5 s).
#       v0.3 sets explicit `Axes: 0, 1, 0, 1` (the legend is now
#       the suite-standard light-grey summary bar).
#
#   TIER 1 (polish, audio bit-identical):
#     - Dropped 7 form comment rows (1 instructional + 6
#       decorative `=== ... ===` dividers).
#     - Added colons to all 4 optionmenus (Preset:, Envelope_shape:,
#       Panning_mode:, Time_distribution:).
#     - Added presetName$ per preset; output filename now includes
#       it: <input>_particles_<preset> (was bare <input>_particles).
#     - Visualization rewritten to suite 8x8:
#         Title bar (suite light) + metadata subtitle
#         Original / Result waveform (side-by-side, headline)
#         Particle field time-vs-pitch (color = pan, signature)
#         Particle field time-vs-pan (color = amplitude)
#         Light-grey 3-line summary (suite standard)
#
#   Changelog v0.2:
#     - Fixed Formula interpolation syntax
#     - Optimized grain creation (short grains, not full-length)
#     - Added visualization

form Additive Particle Field v1.0
    optionmenu Preset: 1
        option Custom
        option Dense Cloud
        option Sparse Field
        option Rhythmic Pulse
        option Shimmer
        option Long Resonance
        option Composition: Spectral Portrait
        option Composition: Spectral Descendants
        option Composition: Persistent Core
        option Composition: Spectral Germination
        option Composition: Spectral Erosion
        option Composition: Harmonic Crystallization
        option Composition: Harmonic Dissolution
        option Composition: Spectral Constellations
        option Composition: Spectral Migration
        option Composition: Attraction Field
        option Composition: Repulsion Field
        option Composition: Spectral Ecology
        option Composition: Remembered Spectra
        option Composition: Autonomous Spectral World
        option Composition: From Order to Multiplicity
        option Composition: Emergence and Dissolution
        option Composition: Departure and Return
    optionmenu Mode: 2
        option Spectral Reflection
        option Spectral Inheritance
        option Spectral Mutation
        option Spectral Emergence
        option Spectral Dissolution
        option Spectral Attraction
        option Spectral Repulsion
        option Spectral Ecology
        option Spectral Memory
    optionmenu Spectral_template: 4
        option Harmonic
        option Inharmonic
        option Source peaks
        option Source envelope
        option Abstract
    optionmenu Formal_trajectory: 1
        option Stationary
        option Source to Autonomy
        option Autonomy to Source
        option Convergence
        option Divergence
        option Convergence and Divergence
        option Departure and Return
        option Emergence and Dissolution
        option Cyclic Transformation
        option Episodic Transformation
    real Source_fidelity_(0-1) 0.7
    real Inheritance_(0-1) 0.8
    real Mutation_(0-1) 0.2
    real Spectral_memory_(0-1) 0.3
    real Attraction_(0-1) 0
    real Repulsion_(0-1) 0
    integer Number_of_particles_(0=density) 0
    positive Particle_density_per_s 15
    positive Grain_duration_s 0.250
    natural Number_of_partials 12
    real Inharmonicity 0.0
    real Noise_contribution_(0-1) 0.35
    positive Output_duration_factor 1.0
    optionmenu Energy_policy: 1
        option Natural accumulation
        option Field energy compensation
        option Dynamic stabilization
    integer Random_seed 0
    boolean Open_advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object"
endif
original = selected("Sound")
original_name$ = selected$("Sound")

# ============================================================
# SETTINGS
# ============================================================
minPitch = 75
maxPitch = 600
bandsPerOctave = 6
maxActive = 200
maxFamilies = 12
maxAncestors = 40
matchTolerance = 2 / 12

@names
formMode = mode
formTemplate = spectral_template
formTrajectory = formal_trajectory
formFidelity = source_fidelity
formInheritance = inheritance
formMutation = mutation
formMemory = spectral_memory
formAttraction = attraction
formRepulsion = repulsion
formNumber = number_of_particles
formDensity = particle_density_per_s
formGrain = grain_duration_s
formPartials = number_of_partials
formInharm = inharmonicity
formNoise = noise_contribution
nNotes = 0
@standards: 0

if open_advanced_settings
    repeat
        beginPause: "Advanced 1/3: particle material and analysis"
            real: "Spectral_brightness", string$(spectral_brightness)
            optionmenu: "Envelope_shape", envelope_shape
                option: "Hann"
                option: "Gaussian"
                option: "Rectangular"
            optionmenu: "Time_distribution", time_distribution
                option: "Linear"
                option: "Exponential"
                option: "Random"
                option: "Source-driven"
                option: "Field-driven"
            optionmenu: "Panning", panning
                option: "Pitch-derived"
                option: "Random"
                option: "Fixed"
                option: "Family positions"
            real: "Fixed_pan", string$(fixed_pan)
            comment: "Amplitude LFO in Hz; 0 = off"
            real: "Lfo_frequency", string$(lfo_frequency)
            comment: "Analysis of the source"
            positive: "Analysis_window_ms", string$(analysis_window_ms)
            positive: "Analysis_step_ms", string$(analysis_step_ms)
            real: "Peak_threshold_dB", string$(peak_threshold_dB)
            real: "Silence_threshold_dB", string$(silence_threshold_dB)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 1
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 2/3: spectral identity"
            optionmenu: "Parent_selection", parent_selection
                option: "Latest of the family"
                option: "Random recent of the family"
                option: "Latest of any family"
                option: "Most similar to the source now"
                option: "Two parents from any family"
            natural: "Number_of_families", string$(number_of_families)
            comment: "Mutation: probability, and the share of each kind"
            real: "Mutation_probability", string$(mutation_probability)
            real: "Frequency_mutation", string$(frequency_mutation)
            real: "Amplitude_mutation", string$(amplitude_mutation)
            real: "Structural_mutation", string$(structural_mutation)
            comment: "Harmonic divergence: -1 whole-number ratios, 0 as they are, 1 widest"
            real: "Harmonic_divergence", string$(harmonic_divergence)
            real: "Maximum_divergence", string$(maximum_divergence)
            comment: "Birth and death of partials inside a particle"
            optionmenu: "Partial_evolution", partial_evolution
                option: "Static"
                option: "Accumulation"
                option: "Dissolution"
                option: "Renewal"
                option: "Persistent core"
                option: "Energy migration"
                option: "Alternating groups"
            real: "Evolution_depth", string$(evolution_depth)
        clicked = endPause: "Cancel", "Standards", "Continue", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 2
        endif
    until clicked <> 2
    repeat
        beginPause: "Advanced 3/3: field, memory, form, output"
            optionmenu: "Attractor", attractor
                option: "Source peaks"
                option: "Sounding field"
                option: "Founder of the family"
                option: "Harmonics of Centre_frequency"
            positive: "Centre_frequency_Hz", string$(centre_frequency_Hz)
            real: "Competition", string$(competition)
            real: "Renewal", string$(renewal)
            positive: "Memory_time_s", string$(memory_time_s)
            real: "Recall_probability", string$(recall_probability)
            optionmenu: "Recall_strategy", recall_strategy
                option: "Random ancestor"
                option: "Oldest first"
                option: "Most similar to the source now"
            real: "Lowest_fidelity", string$(lowest_fidelity)
            natural: "Cycles", string$(cycles)
            real: "Register_drift_octaves", string$(register_drift_octaves)
            real: "Source_energy_influence", string$(source_energy_influence)
            boolean: "Emergence_from_silence", emergence_from_silence
            optionmenu: "Output_level", output_level
                option: "Normalize to Output_peak"
                option: "Attenuate only if needed"
                option: "Leave as it is"
            positive: "Output_peak", string$(output_peak)
            positive: "Maximum_workload", string$(maximum_workload)
            optionmenu: "Keep_tables", keep_tables
                option: "None"
                option: "Particles and field"
                option: "Particles, field and partials"
        clicked = endPause: "Cancel", "Standards", "Synthesize", 3, 1
        if clicked = 1
            exitScript: "Cancelled."
        elsif clicked = 2
            @standards: 3
        endif
    until clicked <> 2
endif

# ============================================================
# RUN
# ============================================================
@checkSettings
timer = stopwatch
@analyseSource
timeAnalysis = stopwatch
@prepareSchedule
@foundFamilies
@growField
timeSchedule = stopwatch
@renderField
@finishOutput
timeSynthesis = stopwatch
@measureField
if keep_tables > 1
    @makeTables
endif
@report
if draw_visualization
    @drawField
endif
random_initializeSafelyAndUnpredictably()
selectObject: output
if play_result
    Play
endif

# ============================================================
# NAMES, STANDARDS, PRESETS
# ============================================================
procedure names
    presetName$[1] = "Custom"
    presetName$[2] = "Dense Cloud"
    presetName$[3] = "Sparse Field"
    presetName$[4] = "Rhythmic Pulse"
    presetName$[5] = "Shimmer"
    presetName$[6] = "Long Resonance"
    presetName$[7] = "Spectral Portrait"
    presetName$[8] = "Spectral Descendants"
    presetName$[9] = "Persistent Core"
    presetName$[10] = "Spectral Germination"
    presetName$[11] = "Spectral Erosion"
    presetName$[12] = "Harmonic Crystallization"
    presetName$[13] = "Harmonic Dissolution"
    presetName$[14] = "Spectral Constellations"
    presetName$[15] = "Spectral Migration"
    presetName$[16] = "Attraction Field"
    presetName$[17] = "Repulsion Field"
    presetName$[18] = "Spectral Ecology"
    presetName$[19] = "Remembered Spectra"
    presetName$[20] = "Autonomous Spectral World"
    presetName$[21] = "From Order to Multiplicity"
    presetName$[22] = "Emergence and Dissolution"
    presetName$[23] = "Departure and Return"
    modeName$[1] = "Spectral Reflection"
    modeName$[2] = "Spectral Inheritance"
    modeName$[3] = "Spectral Mutation"
    modeName$[4] = "Spectral Emergence"
    modeName$[5] = "Spectral Dissolution"
    modeName$[6] = "Spectral Attraction"
    modeName$[7] = "Spectral Repulsion"
    modeName$[8] = "Spectral Ecology"
    modeName$[9] = "Spectral Memory"
    templateName$[1] = "Harmonic"
    templateName$[2] = "Inharmonic"
    templateName$[3] = "Source peaks"
    templateName$[4] = "Source envelope"
    templateName$[5] = "Abstract"
    trajName$[1] = "Stationary"
    trajName$[2] = "Source to Autonomy"
    trajName$[3] = "Autonomy to Source"
    trajName$[4] = "Convergence"
    trajName$[5] = "Divergence"
    trajName$[6] = "Convergence and Divergence"
    trajName$[7] = "Departure and Return"
    trajName$[8] = "Emergence and Dissolution"
    trajName$[9] = "Cyclic Transformation"
    trajName$[10] = "Episodic Transformation"
    evoName$[1] = "static"
    evoName$[2] = "accumulation"
    evoName$[3] = "dissolution"
    evoName$[4] = "renewal"
    evoName$[5] = "persistent core"
    evoName$[6] = "energy migration"
    evoName$[7] = "alternating groups"
    parentName$[1] = "latest of the family"
    parentName$[2] = "random recent of the family"
    parentName$[3] = "latest of any family"
    parentName$[4] = "most similar to the source now"
    parentName$[5] = "two parents from any family"
    attName$[1] = "source peaks"
    attName$[2] = "sounding field"
    attName$[3] = "founder of the family"
    attName$[4] = "harmonics of the centre frequency"
    recallName$[1] = "random"
    recallName$[2] = "oldest first"
    recallName$[3] = "most similar to the source now"
    timeName$[1] = "linear"
    timeName$[2] = "exponential"
    timeName$[3] = "random"
    timeName$[4] = "source-driven"
    timeName$[5] = "field-driven"
    panName$[1] = "pitch-derived"
    panName$[2] = "random"
    panName$[3] = "fixed"
    panName$[4] = "family positions"
    envName$[1] = "Hann"
    envName$[2] = "Gaussian"
    envName$[3] = "Rectangular"
    energyName$[1] = "natural accumulation"
    energyName$[2] = "field energy compensation"
    energyName$[3] = "dynamic stabilization"
endproc

# .page 0 = everything, 1 to 3 = the fields of one dialog. A page reset
# returns to the values of the chosen preset and leaves the others alone.
procedure standards: .page
    if .page = 0
        mode = formMode
        spectral_template = formTemplate
        formal_trajectory = formTrajectory
        source_fidelity = formFidelity
        inheritance = formInheritance
        mutation = formMutation
        spectral_memory = formMemory
        attraction = formAttraction
        repulsion = formRepulsion
        number_of_particles = formNumber
        particle_density_per_s = formDensity
        grain_duration_s = formGrain
        number_of_partials = formPartials
        inharmonicity = formInharm
        noise_contribution = formNoise
    endif
    if .page = 0 or .page = 1
        spectral_brightness = 0.78
        envelope_shape = 1
        time_distribution = 1
        panning = 1
        fixed_pan = 0.5
        lfo_frequency = 0
        analysis_window_ms = 50
        analysis_step_ms = 20
        peak_threshold_dB = -50
        silence_threshold_dB = -60
    endif
    if .page = 0 or .page = 2
        parent_selection = 1
        number_of_families = 1
        mutation_probability = 1
        frequency_mutation = 0.5
        amplitude_mutation = 0.5
        structural_mutation = 0.5
        harmonic_divergence = 0
        maximum_divergence = 0.45
        partial_evolution = 1
        evolution_depth = 0.8
    endif
    if .page = 0 or .page = 3
        attractor = 1
        centre_frequency_Hz = 110
        competition = 0.5
        renewal = 0.1
        memory_time_s = 3
        recall_probability = 0.3
        recall_strategy = 1
        lowest_fidelity = 0
        cycles = 2
        register_drift_octaves = 0
        source_energy_influence = 1
        emergence_from_silence = 0
        output_level = 1
        output_peak = 0.95
        maximum_workload = 1000
        keep_tables = 1
    endif
    @modeDefaults: .page
    @applyPreset: .page
endproc

# What a mode adds when the preset is Custom
procedure modeDefaults: .page
    if (.page = 0 or .page = 2) and preset = 1
        if mode = 4
            partial_evolution = 2
        elsif mode = 5
            partial_evolution = 3
        elsif mode = 3
            structural_mutation = 1
        endif
        if mode = 2 or mode = 9
            number_of_families = 3
        elsif mode = 8
            number_of_families = 4
        endif
    endif
    if (.page = 0 or .page = 3) and preset = 1 and mode = 9
        recall_probability = 0.6
    endif
endproc

procedure material: .n, .dens, .dur, .k, .noise
    if p0
        number_of_particles = .n
        particle_density_per_s = .dens
        grain_duration_s = .dur
        number_of_partials = .k
        noise_contribution = .noise
    endif
endproc

procedure behaviour: .mode, .tmpl, .traj, .fid, .inh, .mut, .mem, .att, .rep
    if p0
        mode = .mode
        spectral_template = .tmpl
        formal_trajectory = .traj
        source_fidelity = .fid
        inheritance = .inh
        mutation = .mut
        spectral_memory = .mem
        attraction = .att
        repulsion = .rep
        inharmonicity = 0
    endif
endproc

procedure conventional: .template, .inharm, .bright, .env, .pan, .lfo, .time
    @behaviour: 1, .template, 1, 1, 0, 0, 0, 0, 0
    if p0
        inharmonicity = .inharm
    endif
    if p1
        spectral_brightness = .bright
        envelope_shape = .env
        panning = .pan
        lfo_frequency = .lfo
        time_distribution = .time
    endif
endproc

# Presets leave alone: output duration, energy policy, output level, seed,
# tables, workload limit, drawing and playback.
procedure applyPreset: .page
    p0 = if .page = 0 then 1 else 0 fi
    p1 = if .page = 0 or .page = 1 then 1 else 0 fi
    p2 = if .page = 0 or .page = 2 then 1 else 0 fi
    p3 = if .page = 0 or .page = 3 then 1 else 0 fi
    if preset >= 7 and p1
        panning = 4
        envelope_shape = 1
    endif
    if preset = 2
        @material: 300, 15, 0.030, 9, 0.40
        @conventional: 1, 0, 0.82, 2, 2, 0, 3
    elsif preset = 3
        @material: 30, 15, 0.150, 10, 0.30
        @conventional: 1, 0, 0.68, 1, 1, 0, 1
    elsif preset = 4
        @material: 80, 15, 0.040, 8, 0.45
        @conventional: 1, 0, 0.90, 3, 3, 4, 1
    elsif preset = 5
        @material: 150, 15, 0.060, 18, 0.25
        @conventional: 2, 0.018, 0.96, 2, 2, 0.25, 2
    elsif preset = 6
        @material: 15, 15, 0.800, 14, 0.18
        @conventional: 2, 0.030, 0.80, 1, 1, 0.15, 2
    elsif preset = 7
        # Spectral Portrait: the source, redrawn with its own peaks
        @material: 0, 30, 0.12, 20, 0.35
        @behaviour: 1, 3, 1, 1, 0, 0, 0, 0, 0
    elsif preset = 8
        # Spectral Descendants: slow drift along three lines of descent
        @material: 0, 10, 0.5, 12, 0.15
        @behaviour: 2, 3, 1, 0.1, 0.95, 0.25, 0.3, 0, 0
        if p2
            number_of_families = 3
        endif
    elsif preset = 9
        # Persistent Core: strong partials last, the others come and go
        @material: 0, 5, 1.2, 16, 0.1
        @behaviour: 2, 4, 1, 0.4, 0.8, 0.3, 0.2, 0, 0
        if p2
            partial_evolution = 5
            evolution_depth = 1
        endif
    elsif preset = 10
        # Spectral Germination: particles grow partials one after another
        @material: 0, 6, 1.0, 16, 0.1
        @behaviour: 4, 4, 1, 0.5, 0.8, 0.15, 0.2, 0, 0
        if p2
            partial_evolution = 2
            evolution_depth = 1
        endif
    elsif preset = 11
        # Spectral Erosion: partials drop out, structure is lost
        @material: 0, 6, 1.0, 16, 0.25
        @behaviour: 5, 4, 1, 0.3, 0.9, 0.35, 0.2, 0, 0
        if p2
            partial_evolution = 3
            evolution_depth = 1
            structural_mutation = 1
        endif
    elsif preset = 12
        # Harmonic Crystallization: dispersed ratios settle on a series
        @material: 0, 8, 0.7, 14, 0.1
        @behaviour: 2, 4, 4, 0.4, 0.8, 0.1, 0.2, 0, 0
        if p2
            harmonic_divergence = 1
        endif
    elsif preset = 13
        # Harmonic Dissolution: the opposite way
        @material: 0, 8, 0.7, 14, 0.1
        @behaviour: 2, 4, 5, 0.4, 0.8, 0.1, 0.2, 0, 0
        if p2
            harmonic_divergence = 1
        endif
    elsif preset = 14
        # Spectral Constellations: families side by side
        @material: 0, 14, 0.45, 10, 0.1
        @behaviour: 8, 3, 1, 0.05, 0.9, 0.1, 0.4, 0, 0.3
        if p2
            number_of_families = 5
        endif
        if p3
            competition = 1
            renewal = 0
        endif
    elsif preset = 15
        # Spectral Migration: the register moves, the ratios stay
        @material: 0, 10, 0.6, 10, 0.1
        @behaviour: 2, 3, 1, 0.1, 0.95, 0.05, 0.2, 0, 0
        if p2
            number_of_families = 2
        endif
        if p3
            register_drift_octaves = 2
        endif
    elsif preset = 16
        # Attraction Field
        @material: 0, 14, 0.4, 10, 0.1
        @behaviour: 6, 3, 1, 0.3, 0.7, 0.2, 0.5, 0.8, 0
        if p2
            number_of_families = 3
        endif
        if p3
            attractor = 2
        endif
    elsif preset = 17
        # Repulsion Field (same material as Attraction Field)
        @material: 0, 14, 0.4, 10, 0.1
        @behaviour: 7, 3, 1, 0.3, 0.7, 0.2, 0.5, 0, 0.9
        if p2
            number_of_families = 3
        endif
    elsif preset = 18
        # Spectral Ecology
        @material: 0, 14, 0.45, 12, 0.2
        @behaviour: 8, 3, 9, 0.5, 0.85, 0.3, 0.5, 0.4, 0.5
        if p1
            time_distribution = 5
        endif
        if p2
            number_of_families = 4
            partial_evolution = 4
        endif
        if p3
            attractor = 2
            competition = 0.8
            renewal = 0.3
        endif
    elsif preset = 19
        # Remembered Spectra
        @material: 0, 8, 0.6, 12, 0.15
        @behaviour: 9, 3, 1, 0.15, 0.9, 0.3, 1, 0, 0
        if p2
            number_of_families = 4
        endif
        if p3
            recall_probability = 0.5
            memory_time_s = 4
        endif
    elsif preset = 20
        # Autonomous Spectral World
        @material: 0, 10, 0.6, 12, 0.15
        @behaviour: 8, 5, 1, 0, 0.95, 0.4, 0.8, 0.3, 0.3
        if p1
            time_distribution = 5
        endif
        if p2
            number_of_families = 4
            partial_evolution = 4
        endif
        if p3
            attractor = 3
            source_energy_influence = 0.3
            memory_time_s = 6
        endif
    elsif preset = 21
        # From Order to Multiplicity: one harmonic stem, then many
        @material: 0, 14, 0.4, 12, 0.1
        @behaviour: 8, 1, 5, 0.1, 0.9, 0.5, 0.3, 0.5, 0.7
        if p2
            number_of_families = 1
            harmonic_divergence = 1
        endif
        if p3
            attractor = 3
            renewal = 0.8
        endif
    elsif preset = 22
        # Emergence and Dissolution
        @material: 0, 14, 0.6, 18, 0.15
        @behaviour: 4, 4, 8, 0.4, 0.8, 0.2, 0.3, 0, 0
        if p2
            partial_evolution = 2
        endif
    elsif preset = 23
        # Departure and Return
        @material: 0, 16, 0.3, 14, 0.2
        @behaviour: 8, 3, 7, 1, 0.95, 0.5, 0.4, 0, 0.5
        if p2
            number_of_families = 2
        endif
    endif
endproc

procedure note: .s$
    nNotes = nNotes + 1
    note$[nNotes] = .s$
endproc

procedure limit: .name$, .x, .lo, .hi
    .v = min(.hi, max(.lo, .x))
    if .v <> .x
        @note: .name$ + " was outside its range and was set to " + string$(.v) + "."
    endif
endproc

procedure checkSettings
    if number_of_particles < 0 or number_of_particles > 10000
        exitScript: "Number of particles must be between 0 and 10000"
    endif
    if number_of_partials > 48
        exitScript: "Number of partials must not exceed 48"
    endif
    if random_seed < 0
        exitScript: "Random_seed must be 0 or a positive integer"
    endif
    @limit: "Source_fidelity", source_fidelity, 0, 1
    source_fidelity = limit.v
    @limit: "Inheritance", inheritance, 0, 1
    inheritance = limit.v
    @limit: "Mutation", mutation, 0, 1
    mutation = limit.v
    @limit: "Spectral_memory", spectral_memory, 0, 1
    spectral_memory = limit.v
    @limit: "Attraction", attraction, 0, 1
    attraction = limit.v
    @limit: "Repulsion", repulsion, 0, 1
    repulsion = limit.v
    @limit: "Inharmonicity", inharmonicity, 0, 0.1
    inharmonicity = limit.v
    @limit: "Noise_contribution", noise_contribution, 0, 1
    noise_contribution = limit.v
    @limit: "Spectral_brightness", spectral_brightness, 0, 1
    spectral_brightness = limit.v
    @limit: "Fixed_pan", fixed_pan, 0, 1
    fixed_pan = limit.v
    @limit: "Lfo_frequency", lfo_frequency, 0, 100
    lfo_frequency = limit.v
    @limit: "Analysis_window_ms", analysis_window_ms, 10, 200
    analysis_window_ms = limit.v
    @limit: "Analysis_step_ms", analysis_step_ms, 5, 200
    analysis_step_ms = limit.v
    @limit: "Peak_threshold_dB", peak_threshold_dB, -90, -5
    peak_threshold_dB = limit.v
    @limit: "Silence_threshold_dB", silence_threshold_dB, -100, -10
    silence_threshold_dB = limit.v
    @limit: "Number_of_families", number_of_families, 1, maxFamilies
    number_of_families = limit.v
    @limit: "Mutation_probability", mutation_probability, 0, 1
    mutation_probability = limit.v
    @limit: "Frequency_mutation", frequency_mutation, 0, 1
    frequency_mutation = limit.v
    @limit: "Amplitude_mutation", amplitude_mutation, 0, 1
    amplitude_mutation = limit.v
    @limit: "Structural_mutation", structural_mutation, 0, 1
    structural_mutation = limit.v
    @limit: "Harmonic_divergence", harmonic_divergence, -1, 1
    harmonic_divergence = limit.v
    @limit: "Maximum_divergence", maximum_divergence, 0, 0.5
    maximum_divergence = limit.v
    @limit: "Evolution_depth", evolution_depth, 0, 1
    evolution_depth = limit.v
    @limit: "Competition", competition, 0, 1
    competition = limit.v
    @limit: "Renewal", renewal, 0, 1
    renewal = limit.v
    @limit: "Recall_probability", recall_probability, 0, 1
    recall_probability = limit.v
    @limit: "Lowest_fidelity", lowest_fidelity, 0, source_fidelity
    lowest_fidelity = limit.v
    @limit: "Register_drift_octaves", register_drift_octaves, -4, 4
    register_drift_octaves = limit.v
    @limit: "Source_energy_influence", source_energy_influence, 0, 1
    source_energy_influence = limit.v
    @limit: "Output_peak", output_peak, 0.01, 1
    output_peak = limit.v
    @limit: "Centre_frequency_Hz", centre_frequency_Hz, 20, 5000
    centre_frequency_Hz = limit.v

    # Which mechanisms does the mode use? All modes share one engine; a
    # mechanism that is off simply has strength 0.
    #                     1 2 3 4 5 6 7 8 9
    #   inheritance       x x x x x x x x x   (through 1 - fidelity)
    #   mutation          - x x x x x x x x
    #   attraction        - - - - - x - x -
    #   repulsion         - - - - - - x x -
    #   competition,
    #   renewal           - - - - - - - x -
    #   recall            - x x x x x x x x
    usesMutation = if mode = 1 then 0 else 1 fi
    usesAttraction = if mode = 6 or mode = 8 then 1 else 0 fi
    usesRepulsion = if mode = 7 or mode = 8 then 1 else 0 fi
    usesEcology = if mode = 8 then 1 else 0 fi
    usesRecall = if mode = 1 then 0 else 1 fi
    if mode = 6 and attraction = 0
        attraction = 0.6
        @note: "Spectral Attraction needs a strength: 0.6 was used."
    endif
    if mode = 7 and repulsion = 0
        repulsion = 0.6
        @note: "Spectral Repulsion needs a strength: 0.6 was used."
    endif
    if mode = 9 and spectral_memory = 0
        spectral_memory = 0.7
        @note: "Spectral Memory needs a memory: 0.7 was used."
    endif
    if mode = 1
        if number_of_families > 1
            number_of_families = 1
            @note: "Spectral Reflection uses one family."
        endif
        if mutation > 0
            @note: "Spectral Reflection does not use Mutation."
        endif
    endif
    if attraction > 0 and usesAttraction = 0
        @note: "Attraction acts only in the modes Attraction and Ecology."
    endif
    if repulsion > 0 and usesRepulsion = 0
        @note: "Repulsion acts only in the modes Repulsion and Ecology."
    endif
    if source_fidelity = 1 and formal_trajectory <> 2 and formal_trajectory <> 3 and formal_trajectory <> 7 and formal_trajectory <> 9 and formal_trajectory <> 10 and mode > 1
        @note: "Source_fidelity is 1: inheritance has no room to act."
    endif

    usedSeed = random_seed
    if random_seed = 0
        usedSeed = randomInteger(1, 999999)
    endif
    nK = number_of_partials
endproc

# ============================================================
# LAYER 1: SOURCE SPECTRAL ANALYSIS
# One pass over the source. Power spectra are added over the channels, so
# opposite phases cannot cancel. What is kept for each frame, and why:
#   level        silence, energy contour
#   pitch        reference frequency of a pitched frame
#   periodicity  share of noise (0 = noise, 1 = periodic)
#   peaks        template "Source peaks", attractor "Source peaks"
#   envelope     template "Source envelope", colour of the noise, founders
#   centroid, spread, flatness   template "Abstract"
#   flux         source-driven timing
# This is a local description of every frame, not partial tracking.
# ============================================================
procedure analyseSource
    pitchNow = 0
    pitchObj = 0
    selectObject: original
    sourceStart = Get start time
    duration = Get total duration
    sampleRate = Get sampling frequency
    sourceChannels = Get number of channels
    sourcePeak = Get absolute extremum: 0, 0, "None"
    freqLimit = 0.475 * sampleRate
    fMax = min(12000, 0.5 * sampleRate)
    bandLow = log2(40)
    nB = floor((log2(fMax) - bandLow) * bandsPerOctave) + 1
    stepS = max(analysis_step_ms / 1000, duration / 3000)
    if stepS > analysis_step_ms / 1000
        @note: "Long source: the analysis step was widened to " + fixed$(stepS * 1000, 1) + " ms (3000 frames)."
    endif
    nF = max(1, floor(duration / stepS))
    winS = min(analysis_window_ms / 1000, max(0.005, duration / 3))
    isSilentSource = if sourcePeak < 0.00001 then 1 else 0 fi

    fLev# = zero#(nF) - 200
    fF0# = zero#(nF)
    fHar# = zero#(nF)
    fCen# = zero#(nF)
    fSpr# = zero#(nF)
    fFlat# = zero#(nF)
    fFlux# = zero#(nF)
    fSil# = zero#(nF) + 1
    fRef# = zero#(nF) + log2(centre_frequency_Hz)
    nPk# = zero#(nF)
    env## = zero##(nF, nB)
    pkF## = zero##(nF, nK)
    pkA## = zero##(nF, nK)
    nPeaks = 0
    intensityPeak = undefined
    if isSilentSource = 0
        @analyseSpectra
        @analysePitch
    endif
    @classifyFrames
endproc

procedure analyseSpectra
    .pad = 2 * winS + 0.05
    .perBlock = max(1, round(20 / stepS))
    for .b to ceiling(nF / .perBlock)
        .f0 = (.b - 1) * .perBlock
        .f1 = min(nF, .b * .perBlock)
        for .c to sourceChannels
            selectObject: original
            .one = Extract one channel: .c
            .part = Extract part: sourceStart + .f0 * stepS - .pad, sourceStart + .f1 * stepS + .pad, "rectangular", 1, "yes"
            .spec = noprogress To Spectrogram: winS, fMax, stepS, 10, "Gaussian"
            .mat = To Matrix
            .v## = Get all values
            if .c = 1
                .p## = .v##
                .rows = Get number of rows
                .cols = Get number of columns
                .x1 = Get x of column: 1
                .dx = Get column distance
                .y1 = Get y of row: 1
                .dy = Get row distance
            else
                .p## = .p## + .v##
            endif
            removeObject: .one, .part, .spec, .mat
        endfor
        .p## = .p## + 1e-30
        .t## = transpose##(.p##)
        .lag = max(1, round(winS / 2 / .dx))
        # Triangular bands on a logarithmic axis, at least 120 Hz to each
        # side, so that single harmonics do not show in the envelope
        .w = Create simple Matrix: "weights", .rows, nB, "0"
        .low$ = string$(bandLow)
        Formula: "max(0, 1 - abs(" + string$(.y1) + " + (row - 1) * " + string$(.dy) + " - 2 ^ (" + .low$ + " + (col - 1) / bandsPerOctave)) / max(120, 0.12 * 2 ^ (" + .low$ + " + (col - 1) / bandsPerOctave)))"
        .w## = Get all values
        removeObject: .w
        .wSum# = mul#(zero#(.rows) + 1, .w##)
        .e## = mul##(.t##, .w##)
        .fr# = linear#(.y1, .y1 + (.rows - 1) * .dy, .rows)
        .old# = zero#(.rows)
        for .f from .f0 + 1 to .f1
            .t = sourceStart + (.f - 0.5) * stepS
            .c = min(.cols, max(1, round((.t - .x1) / .dx + 1e-6) + 1))
            .s# = row#(.t##, .c)
            .sum = sum(.s#)
            fLev#[.f] = 10 * log10(.sum)
            .mu = inner(.s#, .fr#) / .sum
            fCen#[.f] = .mu
            fSpr#[.f] = sqrt(max(0, inner(.s#, .fr# * .fr#) / .sum - .mu * .mu))
            .o = max(1, .c - .lag)
            .old# = row#(.t##, .o)
            fFlux#[.f] = sqrt(max(0, 1 - sum(sqrt#(.s# * .old#)) / sqrt(.sum * sum(.old#))))
            .logs = 0
            for .k to nB
                env##[.f, .k] = .e##[.c, .k] / .wSum#[.k]
                .logs = .logs + ln(env##[.f, .k]) / nB
            endfor
            # flatness of the envelope: geometric over arithmetic mean
            fFlat#[.f] = exp(.logs) / (sum(row#(env##, .f)) / nB)
        endfor
        # Spectral peaks: local maxima, strongest first; the frequency is
        # refined by a parabola through three logarithmic values
        .m = Create simple Matrix from values: "maxima", .p##
        .n = Create simple Matrix from values: "marks", .p##
        .i$ = string$(.m)
        Formula: "if row > 1 and row < nrow and self > object[" + .i$ + ", row - 1, col] and self >= object[" + .i$ + ", row + 1, col] then self else 0 fi"
        .q## = Get all values
        .q## = transpose##(.q##)
        removeObject: .m, .n
        for .f from .f0 + 1 to .f1
            .t = sourceStart + (.f - 0.5) * stepS
            .c = min(.cols, max(1, round((.t - .x1) / .dx + 1e-6) + 1))
            .s# = row#(.q##, .c)
            .top = max(.s#)
            .floor = .top * 10 ^ (peak_threshold_dB / 10)
            .k = 0
            .go = if .top > 0 then 1 else 0 fi
            while .go
                .r = imax(.s#)
                .v = .s#[.r]
                if .v < .floor or .v <= 0 or .k = nK
                    .go = 0
                else
                    .k = .k + 1
                    .l = ln(.p##[.r - 1, .c])
                    .h = ln(.p##[.r + 1, .c])
                    .mid = ln(.v)
                    .d = .l - 2 * .mid + .h
                    .off = if .d < 0 then 0.5 * (.l - .h) / .d else 0 fi
                    pkF##[.f, .k] = max(20, .y1 + (.r - 1 + .off) * .dy)
                    pkA##[.f, .k] = exp(0.5 * (.mid - 0.25 * (.l - .h) * .off))
                    .s#[.r] = 0
                endif
            endwhile
            nPk#[.f] = .k
        endfor
    endfor
endproc

procedure analysePitch
    # Intensity and Pitch combine the channels by energy and
    # autocorrelation: opposite phases do not cancel here either.
    .floor = max(minPitch, 6.41 / duration)
    selectObject: original
    .int = To Intensity: .floor, 0, "yes"
    intensityPeak = Get maximum: 0, 0, "Parabolic"
    # The curve is undefined near both ends of the Sound: take the
    # nearest measured value there
    .n = Get number of frames
    intFirst = Get time from frame number: 1
    intLast = Get time from frame number: .n
    intensityObj = .int
    .floor = max(minPitch, 3.01 / duration)
    if .floor < maxPitch / 2
        selectObject: original
        pitchObj = noprogress To Pitch: 0, .floor, maxPitch
        selectObject: original
        .low = Resample: min(16000, sampleRate), 1
        .har = noprogress To Harmonicity (cc): max(0.01, stepS), .floor, 0.1, 1
        for .f to nF
            .t = sourceStart + (.f - 0.5) * stepS
            selectObject: pitchObj
            .v = Get value at time: .t, "Hertz", "Linear"
            fF0#[.f] = if .v = undefined then 0 else .v fi
            selectObject: .har
            .v = Get value at time: .t, "nearest"
            if .v <> undefined
                # dB to share of periodic energy; -200 dB means none
                fHar#[.f] = if .v > -100 then 1 / (1 + 10 ^ (-.v / 10)) else 0 fi
            endif
        endfor
        removeObject: .low, .har
    endif
endproc

# silent: below the threshold; the others by periodicity. "Low" counts the
# sounding frames more than 30 dB under the strongest one.
procedure classifyFrames
    nSilent = 0
    nLow = 0
    nPeriodic = 0
    nMixed = 0
    nAperiodic = 0
    nVoiced = 0
    .top = max(fLev#)
    hist# = zero#(24 * 10)
    histF# = zero#(24 * 10)
    for .f to nF
        if isSilentSource or fLev#[.f] < .top + silence_threshold_dB
            nSilent = nSilent + 1
            nPk#[.f] = 0
        else
            fSil#[.f] = 0
            nLow = nLow + if fLev#[.f] < .top - 30 then 1 else 0 fi
            nVoiced = nVoiced + if fF0#[.f] > 0 then 1 else 0 fi
            if fHar#[.f] > 0.7
                nPeriodic = nPeriodic + 1
            elsif fHar#[.f] > 0.3
                nMixed = nMixed + 1
            else
                nAperiodic = nAperiodic + 1
            endif
            nPeaks = nPeaks + nPk#[.f]
            if fF0#[.f] > 0
                fRef#[.f] = log2(fF0#[.f])
            elsif nPk#[.f] > 0
                # unpitched: the strongest peak, folded by octaves
                .x = log2(pkF##[.f, 1])
                .x = .x - ceiling(max(0, .x - log2(1200)))
                .x = .x + ceiling(max(0, log2(75) - .x))
                fRef#[.f] = .x
            endif
            for .k to nPk#[.f]
                .x = log2(pkF##[.f, .k])
                .b = min(240, max(1, round((.x - 4) * 24)))
                .w = pkA##[.f, .k] ^ 2
                hist#[.b] = hist#[.b] + .w
                histF#[.b] = histF#[.b] + .w * .x
            endfor
        endif
    endfor
    # Dominant peaks of the whole source, as log2 frequencies
    srcAtt# = zero#(8)
    nSrcAtt = 0
    .first = max(hist#)
    for .k to 8
        .b = imax(hist#)
        if .first > 0 and hist#[.b] > 0.001 * .first
            nSrcAtt = nSrcAtt + 1
            srcAtt#[nSrcAtt] = histF#[.b] / hist#[.b]
            for .j from max(1, .b - 3) to min(240, .b + 3)
                hist#[.j] = 0
            endfor
        endif
    endfor
endproc

# ============================================================
# TIMING AND RANDOM STREAMS
# ============================================================
procedure stream: .n
    random_initializeWithSeedUnsafelyButPredictably(usedSeed * 32 + .n)
endproc

procedure prepareSchedule
    outSamples = max(2, round(duration * output_duration_factor * sampleRate))
    outDur = outSamples / sampleRate
    grainSamples = min(outSamples, round(grain_duration_s * sampleRate))
    if grainSamples < 2
        exitScript: "Grain duration is too short for this sampling rate (minimum is " + fixed$(2000 / sampleRate, 3) + " ms)"
    endif
    if grain_duration_s > outDur
        @note: "The particles are longer than the output and were cut to " + fixed$(outDur, 3) + " s."
    endif
    grainDur = grainSamples / sampleRate
    maxStart = (outSamples - grainSamples) / sampleRate
    nWanted = number_of_particles
    if nWanted = 0
        nWanted = max(1, round(particle_density_per_s * outDur))
    endif
    if nWanted > 10000
        @note: "LIMIT: " + string$(nWanted) + " particles were requested; 10000 is the maximum."
        nWanted = 10000
    endif
    # Workload in millions of partial-samples
    requestedPartials = nK
    workload = nWanted * grainSamples * nK / 1e6
    if workload > maximum_workload
        nK = max(1, floor(nK * maximum_workload / workload))
        @note: "LIMIT: the workload of " + fixed$(workload, 0) + " million partial-samples exceeds Maximum_workload (" + string$(maximum_workload) + "). Partials per particle: " + string$(nK) + " instead of " + string$(requestedPartials) + "."
        workload = nWanted * grainSamples * nK / 1e6
        if workload > maximum_workload
            nWanted = max(1, floor(nWanted * maximum_workload / workload))
            @note: "LIMIT: the number of particles was also reduced, to " + string$(nWanted) + "."
        endif
    endif
    nMax = nWanted
    if time_distribution = 5
        nMax = min(10000, 2 * nWanted + 1)
    endif

    # A stream of its own for every process: a change in one of them does
    # not shift the random numbers of the others.
    @stream: 1
    rTime# = sort#(randomUniform#(nWanted, 0, 1))
    @stream: 2
    rPan# = randomUniform#(nMax, 0, 1)
    @stream: 3
    rChoice## = randomUniform##(nMax, 4, 0, 1)
    @stream: 4
    rMut## = randomUniform##(nMax, 9, 0, 1)
    @stream: 5
    rFreq## = randomGauss##(nMax, nK, 0, 1)
    @stream: 6
    rAmp## = randomGauss##(nMax, nK, 0, 1)
    @stream: 7
    rPhase## = randomUniform##(nMax, nK, 0, 2 * pi)
    @stream: 8
    rTrait## = randomUniform##(nMax + maxFamilies, nK, 0, 1)
    @stream: 9
    rFound## = randomGauss##(maxFamilies, 2 * nK, 0, 1)

    # Cumulative density over the output: form, and source for option 4
    .n = 400
    cumW# = zero#(.n + 1)
    .flat = 1
    for .i to .n
        .u = (.i - 0.5) / .n
        @formAt: .u
        .w = formAt.den
        if time_distribution = 4
            @frameAt: .u * maxStart
            .f = frameAt.f
            .w = .w * (0.05 + if fSil#[.f] then 0 else 10 ^ ((fLev#[.f] - max(fLev#)) / 40) * (0.3 + fFlux#[.f]) fi)
        endif
        if .w <> 1
            .flat = 0
        endif
        cumW#[.i + 1] = cumW#[.i] + .w
    endfor
    onset# = zero#(nMax)
    if time_distribution < 5
        .j = 1
        for .i to nWanted
            .x = if nWanted = 1 then 0.5 else (.i - 1) / (nWanted - 1) fi
            if time_distribution = 2
                .x = (1 - exp(-3 * .x)) / (1 - exp(-3))
            elsif time_distribution = 3
                .x = rTime#[.i]
            endif
            if .flat = 0
                .need = .x * cumW#[.n + 1]
                while .j < .n and cumW#[.j + 1] < .need
                    .j = .j + 1
                endwhile
                .x = (.j - 1 + (.need - cumW#[.j]) / (cumW#[.j + 1] - cumW#[.j])) / .n
            endif
            onset#[.i] = min(outSamples - grainSamples, round(.x * maxStart * sampleRate))
        endfor
    endif
endproc

# Frame of the source that belongs to an output time
procedure frameAt: .t
    .f = min(nF, max(1, floor(.t / output_duration_factor / stepS) + 1))
endproc

# ============================================================
# LAYER 6a: FORM at the elapsed output time .u = 0..1
# The values of the form are the far ends. .x = 0 is the source pole:
# full Source_fidelity, little mutation, no forces. .x = 1 is the
# autonomous pole: Lowest_fidelity and the other values as set.
# ============================================================
procedure formAt: .u
    .fid = source_fidelity
    .inh = inheritance
    .mut = mutation
    .att = attraction
    .rep = repulsion
    # the two sides of harmonic divergence: pull towards whole-number
    # ratios, push away from the present ones
    .pull = max(0, -harmonic_divergence)
    .push = max(0, harmonic_divergence)
    .cpx = 1
    .den = 1
    .arch = 0.5 - 0.5 * cos(2 * pi * .u)
    .x = -1
    .c = -1
    if formal_trajectory = 2
        .x = .u
    elsif formal_trajectory = 3
        .x = 1 - .u
    elsif formal_trajectory = 4
        .c = .u
    elsif formal_trajectory = 5
        .c = 1 - .u
    elsif formal_trajectory = 6
        .c = .arch
    elsif formal_trajectory = 7
        .x = .arch
    elsif formal_trajectory = 8
        # partials and particles gather, then thin out
        .cpx = 0.1 + 0.9 * .arch
        .den = 0.3 + 0.7 * .arch
    elsif formal_trajectory = 9
        .x = 0.5 - 0.5 * cos(2 * pi * cycles * .u)
    elsif formal_trajectory = 10
        .p = cycles * .u - floor(cycles * .u)
        .x = min(1, max(0, min((.p - 0.45) / 0.1, (1 - .p) / 0.05)))
    endif
    if .x >= 0
        .fid = lowest_fidelity + (source_fidelity - lowest_fidelity) * (1 - .x)
        .mut = .mut * .x
        .att = .att * .x
        .rep = .rep * .x
    endif
    if .c >= 0
        # from the widest divergence to whole-number ratios
        .far = if harmonic_divergence = 0 then 1 else abs(harmonic_divergence) fi
        .pull = .c
        .push = .far * (1 - .c)
        .att = .att * .c
        .rep = .rep * (1 - .c)
    endif
    .div = .push - .pull
endproc

# ============================================================
# LAYER 2: SPECTRAL IDENTITY
# The identity in work is held in
#   cR# log2 of the frequency ratio to the reference
#   cA# amplitudes, sum of squares 1; 0 = no component
#   cT# trait 0..1, steers birth, death and divergence of the component
#   cN  share of noise      cE  frame whose envelope colours the noise
#   cF  log2 of the reference frequency, not part of the identity
# ============================================================
procedure unitAmplitudes
    .s = inner(cA#, cA#)
    if .s > 0
        cA# = cA# * (1 / sqrt(.s))
    endif
endproc

# Identity of the source at frame .f, built by the chosen template
procedure sourceIdentity: .f
    cR# = zero#(nK)
    cA# = zero#(nK)
    cF = fRef#[.f]
    if pitchNow > 0 and spectral_template <> 3
        # pitch at the exact moment of the particle, not of the frame
        cF = log2(pitchNow)
    endif
    cE = .f
    cN = 1 - fHar#[.f]
    .decay = 2.6 - 2 * spectral_brightness
    .t = spectral_template
    if .t = 3 and nPk#[.f] = 0
        .t = 1
    endif
    if .t = 3
        for .k to min(nK, nPk#[.f])
            cR#[.k] = log2(pkF##[.f, .k]) - cF
            cA#[.k] = pkA##[.f, .k]
        endfor
    elsif .t = 5
        # ratio h^p: the wider the spread and the flatter the spectrum, the
        # wider the steps; amplitudes form a hill around the centroid
        .q = if fCen#[.f] > 0 then log2(1 + fSpr#[.f] / fCen#[.f]) else 0.5 fi
        .p = min(1.6, max(0.5, 0.6 + 0.8 * .q + 0.3 * fFlat#[.f]))
        .mid = if fCen#[.f] > 0 then log2(fCen#[.f]) - cF else 1 fi
        .sd = max(0.5, 1.5 * .q)
        for .k to nK
            cR#[.k] = .p * log2(.k)
            cA#[.k] = exp(-0.5 * ((cR#[.k] - .mid) / .sd) ^ 2) + 0.001
        endfor
    else
        for .k to nK
            .r = .k
            if .t <> 1
                .r = .k * (1 + inharmonicity * (.k - 1))
            endif
            cR#[.k] = log2(.r)
            if .t = 4 and fSil#[.f] = 0
                .b = 1 + (cF + cR#[.k] - bandLow) * bandsPerOctave
                if .b <= nB
                    .i = min(nB - 1, max(1, floor(.b)))
                    .w = max(0, min(1, .b - .i))
                    cA#[.k] = sqrt((1 - .w) * env##[.f, .i] + .w * env##[.f, .i + 1])
                endif
            else
                cA#[.k] = 1 / .k ^ .decay
            endif
        endfor
    endif
    @unitAmplitudes
endproc

# Match the components of .r#, .a# to those of the identity in work: each
# one goes to the nearest free partner in log frequency, strongest first,
# if it lies within the tolerance (2 semitones). partner#[k] = 0: none.
# Distances:
#   ratio      amplitude-weighted mean shift of the matched ones, semitones
#   amplitude  1 - cosine of the amplitudes, unmatched ones count as new
#   identity   1 - sum of a * b * exp (-(shift / 1 semitone)^2 / 2): 0..1
procedure match: .r#, .a#
    partner# = zero#(nK)
    .free# = .r#
    .left# = cA#
    for .k to nK
        if .a#[.k] <= 0
            .free#[.k] = 1000
        endif
    endfor
    .cos = 0
    .like = 0
    .shift = 0
    .w = 0
    for .n to nK
        .k = imax(.left#)
        if .left#[.k] > 0
            .left#[.k] = 0
            .d# = abs#(.free# - cR#[.k])
            .j = imax(0 - .d#)
            if .d#[.j] <= matchTolerance
                partner#[.k] = .j
                .free#[.j] = 1000
                .ab = cA#[.k] * .a#[.j]
                .cos = .cos + .ab
                .like = .like + .ab * exp(-0.5 * (12 * .d#[.j]) ^ 2)
                .shift = .shift + .ab * 12 * .d#[.j]
                .w = .w + .ab
            endif
        endif
    endfor
    .ratio = if .w > 0 then .shift / .w else undefined fi
    .amplitude = max(0, 1 - .cos)
    .identity = max(0, 1 - .like)
endproc

# Move the identity in work towards another one by the weight .w.
# Matched components move in log frequency and amplitude; those without a
# partner fade out or in. The nK strongest stay.
procedure blend: .r#, .a#, .t#, .noise, .frame, .ref, .w
    if .w >= 1
        cR# = .r#
        cA# = .a#
        cT# = .t#
    elsif .w > 0
        @match: .r#, .a#
        .n = 2 * nK
        .br# = zero#(.n)
        .ba# = zero#(.n)
        .bt# = zero#(.n)
        .taken# = zero#(nK)
        for .k to nK
            .j = partner#[.k]
            if .j > 0
                .taken#[.j] = 1
                .br#[.k] = (1 - .w) * cR#[.k] + .w * .r#[.j]
                .ba#[.k] = (1 - .w) * cA#[.k] + .w * .a#[.j]
                .bt#[.k] = if .w > 0.5 then .t#[.j] else cT#[.k] fi
            else
                .br#[.k] = cR#[.k]
                .ba#[.k] = (1 - .w) * cA#[.k]
                .bt#[.k] = cT#[.k]
            endif
        endfor
        for .j to nK
            if .taken#[.j] = 0
                .br#[nK + .j] = .r#[.j]
                .ba#[nK + .j] = .w * .a#[.j]
                .bt#[nK + .j] = .t#[.j]
            endif
        endfor
        for .k to nK
            .j = imax(.ba#)
            cR#[.k] = .br#[.j]
            cA#[.k] = max(0, .ba#[.j])
            cT#[.k] = .bt#[.j]
            .ba#[.j] = -1
        endfor
    endif
    if .w > 0
        cN = (1 - .w) * cN + .w * .noise
        cF = (1 - .w) * cF + .w * .ref
        if .w > 0.5
            cE = .frame
        endif
        @unitAmplitudes
    endif
endproc

# Bounded variation of the identity in work. .g1#, .g2# Gauss numbers,
# .p particle (row of the uniform numbers), .s strength 0..1
procedure mutate: .g1#, .g2#, .p, .s
    for .k to nK
        if cA#[.k] > 0
            # at full strength: 1.5 semitones and 9 dB (1 sigma, limit 3)
            .x = max(-3, min(3, .g1#[.k])) * .s * frequency_mutation * 0.125
            cR#[.k] = max(-4, min(7, cR#[.k] + .x))
            .x = max(-3, min(3, .g2#[.k])) * .s * amplitude_mutation * 1.5
            cA#[.k] = cA#[.k] * 2 ^ .x
        endif
    endfor
    # the reference wanders too: 3 semitones to either side at full strength
    cF = cF + (rMut##[.p, 9] - 0.5) * .s * frequency_mutation * 0.5
    cF = max(log2(40), min(log2(freqLimit / 6), cF))
    cN = max(0, min(1, cN + (rMut##[.p, 2] - 0.5) * .s * structural_mutation * 0.5))
    if rMut##[.p, 3] < .s * structural_mutation
        # one component is lost (never the strongest), and one appears at
        # a simple interval from a component that is there
        .strong = imax(cA#)
        .k = 1 + floor(rMut##[.p, 4] * nK)
        if .k <> .strong
            .j = 1 + floor(rMut##[.p, 5] * nK)
            .i = 2 + floor(rMut##[.p, 6] * 4)
            .x = log2(.i / (.i - 1)) * if rMut##[.p, 7] < 0.5 then -1 else 1 fi
            if cA#[.j] > 0 and mode <> 5
                cR#[.k] = max(-4, min(7, cR#[.j] + .x))
                cA#[.k] = 0.7 * cA#[.j]
                cT#[.k] = rMut##[.p, 8]
                nAdded = nAdded + 1
            else
                # Dissolution: only loss; its energy goes to the others
                cA#[.k] = 0
            endif
            nRemoved = nRemoved + 1
        endif
    endif
    @unitAmplitudes
endproc

# ============================================================
# LAYER 3: FAMILIES, ANCESTORS, CREATION OF PARTICLES
# ============================================================
procedure foundFamilies
    nFam = 0
    nAnc = 0
    ancR## = zero##(maxAncestors, nK)
    ancA## = zero##(maxAncestors, nK)
    ancT## = zero##(maxAncestors, nK)
    ancN# = zero#(maxAncestors)
    ancE# = zero#(maxAncestors)
    ancF# = zero#(maxAncestors)
    ancTime# = zero#(maxAncestors)
    ancFam# = zero#(maxAncestors)
    ancGen# = zero#(maxAncestors)
    ancUsed# = zero#(maxAncestors)
    famLast# = zero#(maxFamilies)
    famCount# = zero#(maxFamilies)
    famAnc# = zero#(maxFamilies)
    famVital# = zero#(maxFamilies) + 1
    famSnap# = zero#(maxFamilies)
    nAdded = 0
    nRemoved = 0
    nAudible = nF - nSilent
    if nAudible > 0
        # Up to 40 sounding frames, evenly spaced. First founder: the
        # strongest. Next: the frame whose envelope differs most from the
        # founders so far (1 - cosine of the envelope amplitudes).
        .nc = min(40, nAudible)
        .seen = 0
        .c = 0
        .cand# = zero#(.nc)
        for .f to nF
            if fSil#[.f] = 0
                .seen = .seen + 1
                if .c < .nc and .seen >= 1 + .c * nAudible / .nc
                    .c = .c + 1
                    .cand#[.c] = .f
                endif
            endif
        endfor
        .nc = .c
        .best = 1
        .far# = zero#(.nc) + 10
        for .i to .nc
            if fLev#[.cand#[.i]] > fLev#[.cand#[.best]]
                .best = .i
            endif
        endfor
        for .g to number_of_families
            .f = .cand#[.best]
            @found: .f, 0
            .x# = sqrt#(row#(env##, .f))
            for .i to .nc
                .y# = sqrt#(row#(env##, .cand#[.i]))
                .d = 1 - inner(.x#, .y#) / sqrt(inner(.x#, .x#) * inner(.y#, .y#))
                .far#[.i] = min(.far#[.i], .d)
            endfor
            .best = imax(.far#)
        endfor
    elsif emergence_from_silence
        for .g to number_of_families
            @found: 1, 0
        endfor
    endif
endproc

# A new family. Its founder is the source identity at frame .f. With
# templates that are the same for every frame (Harmonic, Inharmonic) the
# second and later founders are varied, or the families would be equal.
procedure found: .f, .time
    nFam = nFam + 1
    .g = nFam
    cT# = row#(rTrait##, nMax + .g)
    @sourceIdentity: .f
    if .g > 1 and (spectral_template <= 2 or nAudible = 0)
        for .k to nK
            cR#[.k] = cR#[.k] + 0.2 * max(-2, min(2, rFound##[.g, .k])) * if .k > 1 then 1 else 0 fi
            cA#[.k] = cA#[.k] * 2 ^ max(-4, min(4, 1.5 * rFound##[.g, nK + .k]))
        endfor
        cF = max(log2(50), min(log2(1200), cF + 0.5 * max(-2, min(2, rFound##[.g, 1]))))
        @unitAmplitudes
    endif
    famSnap#[.g] = .time
    @remember: .g, .time, 0
    famAnc#[.g] = nAnc
endproc

# Long-term memory. Founders are never overwritten; of the later states
# the oldest gives way when the store is full.
procedure remember: .g, .time, .gen
    .k = 0
    if nAnc < maxAncestors
        nAnc = nAnc + 1
        .k = nAnc
    else
        .old = 1e9
        for .i to nAnc
            if ancGen#[.i] > 0 and ancTime#[.i] < .old
                .old = ancTime#[.i]
                .k = .i
            endif
        endfor
    endif
    if .k > 0
        for .i to nK
            ancR##[.k, .i] = cR#[.i]
            ancA##[.k, .i] = cA#[.i]
            ancT##[.k, .i] = cT#[.i]
        endfor
        ancN#[.k] = cN
        ancE#[.k] = cE
        ancF#[.k] = cF
        ancTime#[.k] = .time
        ancFam#[.k] = .g
        ancGen#[.k] = .gen
        ancUsed#[.k] = 0
    endif
endproc

# Which particles sound at output sample .s? Only these make up the field.
procedure activeAt: .s, .upTo
    nActive = 0
    famActive# = zero#(maxFamilies)
    occ# = zero#(nB)
    .j = .upTo
    while .j >= 1 and nActive < maxActive
        if onset#[.j] + grainSamples <= .s
            .j = 0
        else
            if pAmp#[.j] > 0 and onset#[.j] <= .s
                nActive = nActive + 1
                .g = pFam#[.j]
                famActive#[.g] = famActive#[.g] + 1
                # weight: particle envelope (Hann) at this moment
                .x = (.s - onset#[.j]) / grainSamples
                occ# = occ# + row#(pOcc##, .j) * (0.05 + sin(pi * .x) ^ 2)
            endif
            .j = .j - 1
        endif
    endwhile
endproc

procedure growField
    pR## = zero##(nMax, nK)
    pA## = zero##(nMax, nK)
    pT## = zero##(nMax, nK)
    pN# = zero#(nMax)
    pE# = zero#(nMax) + 1
    pF# = zero#(nMax)
    pAmp# = zero#(nMax)
    pPan# = zero#(nMax) + 0.5
    pFam# = zero#(nMax)
    pPar# = zero#(nMax)
    pAnc# = zero#(nMax)
    pGen# = zero#(nMax)
    pMut# = zero#(nMax)
    pRec# = zero#(nMax)
    pDist# = zero#(nMax) + undefined
    pDistR# = zero#(nMax) + undefined
    pDistA# = zero#(nMax) + undefined
    pDistF# = zero#(nMax) + undefined
    pDistS# = zero#(nMax) + undefined
    pHar# = zero#(nMax)
    pCrowd0# = zero#(nMax)
    pCrowd1# = zero#(nMax)
    pAtt0# = zero#(nMax) + undefined
    pAtt1# = zero#(nMax) + undefined
    pVoiced# = zero#(nMax)
    pNact# = zero#(nMax)
    pOcc## = zero##(nMax, nB)
    # realized partials
    qF0## = zero##(nMax, nK)
    qF1## = zero##(nMax, nK)
    qA0## = zero##(nMax, nK)
    qA1## = zero##(nMax, nK)
    qB## = zero##(nMax, nK)
    qD## = zero##(nMax, nK)
    memOcc# = zero#(nB)
    nP = 0
    nSkipped = 0
    nMutated = 0
    nInherited = 0
    nRecalled = 0
    nOmitted = 0
    nBirths = 0
    nDeaths = 0
    .lastT = 0
    .next = 0
    .i = 0
    .more = if nFam > 0 then 1 else 0 fi
    while .more
        .i = .i + 1
        if time_distribution = 5
            onset#[.i] = .next
        endif
        .s = onset#[.i]
        .t = .s / sampleRate
        .u = .t / outDur
        nP = .i
        @formAt: .u
        @frameAt: .t
        .f = frameAt.f

        # the field at this moment
        @activeAt: .s, .i - 1
        pNact#[.i] = nActive
        # field memory: a leaky integral over elapsed time
        .k = exp(-(.t - .lastT) / memory_time_s)
        memOcc# = memOcc# * .k + occ# * (1 - .k)
        famVital# = famVital# + (1 - famVital#) * (1 - .k)
        .lastT = .t
        field# = occ# + spectral_memory * memOcc#

        if time_distribution = 5
            # the busier the field, the later the next particle (0.5 to
            # 1.5 times the mean interval)
            .hop = maxStart * sampleRate / max(1, nWanted - 1) / formAt.den
            .nominal = max(1, grainSamples / max(1, .hop))
            .next = .s + max(1, round(.hop * (0.5 + nActive / (nActive + .nominal))))
            if .next > outSamples - grainSamples or .i >= nMax
                .more = 0
            endif
        elsif .i >= nWanted
            .more = 0
        endif

        if fSil#[.f] and emergence_from_silence = 0
            nSkipped = nSkipped + 1
        else
            @createParticle: .i, .f, .t
        endif
    endwhile
endproc

procedure createParticle: .i, .f, .t
    # --- family: chosen by what sounds now and by the vitality left ---
    if usesEcology and renewal > 0 and nFam < maxFamilies and nActive > 0
        # a field dominated by one family makes room for a new one
        .dominance = max(famActive#) / nActive
        if rChoice##[.i, 1] < 0.2 * renewal * .dominance
            @found: .f, .t
        endif
    endif
    .comp = if usesEcology then competition else 0 fi
    .w# = zero#(nFam)
    for .g to nFam
        .w#[.g] = famVital#[.g] ^ (3 * .comp) / (1 + 4 * .comp * famActive#[.g])
    endfor
    .x = rChoice##[.i, 2] * sum(.w#)
    .g = 1
    .c = .w#[1]
    while .g < nFam and .x > .c
        .g = .g + 1
        .c = .c + .w#[.g]
    endwhile

    # --- parent: among the particles of the last Memory_time_s only ---
    .par = 0
    .par2 = 0
    .anc = 0
    .oldest = (.t - memory_time_s) * sampleRate
    if usesRecall and rChoice##[.i, 3] < recall_probability * spectral_memory and nAnc > 0 and .t > 0
        @recall: .f, rChoice##[.i, 4]
        .anc = recall.k
        .g = ancFam#[.anc]
    elsif parent_selection = 1
        .par = famLast#[.g]
    elsif parent_selection = 4
        @sourceIdentity: .f
        cT# = zero#(nK)
        .best = 2
        .j = .i - 1
        .seen = 0
        while .j >= 1 and .seen < 12
            if pAmp#[.j] > 0 and onset#[.j] >= .oldest
                .seen = .seen + 1
                @match: row#(pR##, .j), row#(pA##, .j)
                if match.identity < .best
                    .best = match.identity
                    .par = .j
                endif
            endif
            .j = .j - 1
        endwhile
        if .par > 0
            .g = pFam#[.par]
        endif
    else
        # 2, 3, 5: list the candidates, newest first
        .n = 0
        .j = .i - 1
        while .j >= 1 and .n < 50
            if onset#[.j] < .oldest
                .j = 0
            else
                if pAmp#[.j] > 0 and (parent_selection <> 2 or pFam#[.j] = .g)
                    .n = .n + 1
                    .list[.n] = .j
                endif
                .j = .j - 1
            endif
        endwhile
        if .n > 0
            if parent_selection = 3
                .par = .list[1]
            else
                .par = .list[1 + floor(rChoice##[.i, 4] * .n)]
            endif
            if parent_selection <> 2
                .g = pFam#[.par]
            endif
            if parent_selection = 5 and .n > 1
                .par2 = .list[1 + floor(rChoice##[.i, 1] * .n)]
            endif
        endif
    endif
    if .par > 0
        if onset#[.par] < .oldest
            .par = 0
        endif
    endif

    # --- identity: founder <- parent (Inheritance), source <- history ---
    .fa = famAnc#[.g]
    @loadAncestor: .fa
    .gen = 1
    if .anc > 0
        @blendAncestor: .anc, 1
        .gen = ancGen#[.anc] + 1
        ancUsed#[.anc] = ancUsed#[.anc] + 1
        nRecalled = nRecalled + 1
        pRec#[.i] = 1
    elsif .par > 0
        @blend: row#(pR##, .par), row#(pA##, .par), row#(pT##, .par), pN#[.par], pE#[.par], pF#[.par], formAt.inh
        .gen = pGen#[.par] + 1
        if .par2 > 0 and .par2 <> .par
            @blend: row#(pR##, .par2), row#(pA##, .par2), row#(pT##, .par2), pN#[.par2], pE#[.par2], pF#[.par2], 0.5 * formAt.inh
        endif
    endif
    .hr# = cR#
    .ha# = cA#
    .ht# = cT#
    .hn = cN
    .he = cE
    .hf = cF
    pitchNow = 0
    if pitchObj > 0 and fF0#[.f] > 0
        selectObject: pitchObj
        .v = Get value at time: sourceStart + .t / output_duration_factor, "Hertz", "Linear"
        pitchNow = if .v = undefined then 0 else .v fi
    endif
    .history = if fSil#[.f] then 1 else 1 - formAt.fid fi
    cT# = .ht#
    @sourceIdentity: .f
    pitchNow = 0
    .sr# = cR#
    .sa# = cA#
    @blend: .hr#, .ha#, .ht#, .hn, .he, .hf, .history
    if .history * formAt.inh > 0 and (.par > 0 or .anc > 0)
        nInherited = nInherited + 1
    endif

    # --- mutation ---
    if usesMutation and formAt.mut > 0 and rMut##[.i, 1] < mutation_probability
        @mutate: row#(rFreq##, .i), row#(rAmp##, .i), .i, formAt.mut
        nMutated = nMutated + 1
        pMut#[.i] = formAt.mut
    endif

    # --- forces of the field ---
    @applyForces: .i, .g, .t

    # --- store the identity and its measured distances ---
    for .k to nK
        pR##[.i, .k] = cR#[.k]
        pA##[.i, .k] = cA#[.k]
        pT##[.i, .k] = cT#[.k]
    endfor
    pN#[.i] = cN
    pE#[.i] = cE
    pF#[.i] = cF
    pFam#[.i] = .g
    pPar#[.i] = .par
    pAnc#[.i] = .anc
    pGen#[.i] = .gen
    if .par > 0
        @match: row#(pR##, .par), row#(pA##, .par)
        pDist#[.i] = match.identity
        pDistR#[.i] = match.ratio
        pDistA#[.i] = match.amplitude
    endif
    @match: row#(ancR##, .fa), row#(ancA##, .fa)
    pDistF#[.i] = match.identity
    if fSil#[.f] = 0
        @match: .sr#, .sa#
        pDistS#[.i] = match.identity
    endif
    famLast#[.g] = .i
    famCount#[.g] = famCount#[.g] + 1
    famVital#[.g] = famVital#[.g] * (1 - 0.1 * .comp)
    # family memory: the state of the family once every Memory_time_s
    if usesRecall and .t - famSnap#[.g] >= memory_time_s
        famSnap#[.g] = .t
        @remember: .g, .t, .gen
    endif

    # --- amplitude, position, realization ---
    .level = 0
    if fSil#[.f] = 0
        selectObject: intensityObj
        .x = min(intLast, max(intFirst, sourceStart + .t / output_duration_factor))
        .v = Get value at time: .x, "Linear"
        .level = if .v = undefined then -200 else min(0, .v - intensityPeak) fi
    else
        .level = -60
    endif
    .amp = 0.2 * 10 ^ (source_energy_influence * .level / 20)
    if lfo_frequency > 0
        .amp = .amp * 0.5 * (1 + sin(2 * pi * lfo_frequency * .t))
    endif
    pVoiced#[.i] = if fF0#[.f] > 0 then 1 else 0 fi
    if panning = 1
        .p = (2 ^ cF - minPitch) / (maxPitch - minPitch)
    elsif panning = 2
        .p = rPan#[.i]
    elsif panning = 3
        .p = fixed_pan
    else
        # families spread evenly over the stereo field, the first one in
        # the middle, with a small individual deviation
        .p = (.g * 0.618 + 0.882) - floor(.g * 0.618 + 0.882)
        .p = 0.1 + 0.8 * .p + 0.1 * (rPan#[.i] - 0.5)
    endif
    pPan#[.i] = max(0, min(1, .p))
    @realize: .i, .t, .amp
endproc

procedure loadAncestor: .k
    cR# = row#(ancR##, .k)
    cA# = row#(ancA##, .k)
    cT# = row#(ancT##, .k)
    cN = ancN#[.k]
    cE = ancE#[.k]
    cF = ancF#[.k]
endproc

procedure blendAncestor: .k, .w
    @blend: row#(ancR##, .k), row#(ancA##, .k), row#(ancT##, .k), ancN#[.k], ancE#[.k], ancF#[.k], .w
endproc

procedure recall: .f, .r
    .k = 1 + floor(.r * nAnc)
    if recall_strategy = 2
        # the least recalled, and of these the oldest
        .best = 1e9
        for .j to nAnc
            .x = ancUsed#[.j] * 1e5 + ancTime#[.j]
            if .x < .best
                .best = .x
                .k = .j
            endif
        endfor
    elsif recall_strategy = 3 and fSil#[.f] = 0
        @sourceIdentity: .f
        .best = 2
        for .j to nAnc
            @match: row#(ancR##, .j), row#(ancA##, .j)
            if match.identity < .best
                .best = match.identity
                .k = .j
            endif
        endfor
    endif
endproc

# ============================================================
# LAYER 5: FORCES OF THE FIELD
# Every component feels a bounded shift in log frequency. The weighted
# mean of the shifts moves the reference, the rest changes the ratios.
#   attraction  towards the nearest attractor, by a fraction of the way
#               (at most 0.85, at most 4 semitones)
#   repulsion   away from the more occupied side, at most 3 semitones,
#               in proportion to the crowding; crowded components also
#               lose amplitude (energy moves to the free regions)
# crowding = occupancy of the band / largest occupancy, 0..1
# ============================================================
procedure crowding
    .v = 0
    .top = max(field#)
    .c# = zero#(nK)
    if .top > 0
        for .k to nK
            if cA#[.k] > 0
                .b = 1 + (cF + cR#[.k] - bandLow) * bandsPerOctave
                if .b >= 1 and .b <= nB
                    .j = min(nB, round(.b))
                    .c#[.k] = field#[.j] / .top
                    .v = .v + cA#[.k] ^ 2 * .c#[.k]
                endif
            endif
        endfor
    endif
endproc

procedure findAttractors: .g
    nT = 0
    target# = zero#(nK + 48)
    if attractor = 1
        for .k to nSrcAtt
            nT = nT + 1
            target#[nT] = srcAtt#[.k]
        endfor
    elsif attractor = 2
        # up to six local maxima of the occupancy
        .x# = field#
        .top = max(.x#)
        for .k to 6
            .b = imax(.x#)
            if .top > 0 and .x#[.b] > 0.02 * .top
                nT = nT + 1
                target#[nT] = bandLow + (.b - 1) / bandsPerOctave
                for .j from max(1, .b - 2) to min(nB, .b + 2)
                    .x#[.j] = 0
                endfor
            endif
        endfor
    elsif attractor = 3
        .a = famAnc#[.g]
        for .k to nK
            if ancA##[.a, .k] > 0.02
                nT = nT + 1
                target#[nT] = ancF#[.a] + ancR##[.a, .k]
            endif
        endfor
    else
        for .k to 48
            nT = nT + 1
            target#[nT] = log2(.k * centre_frequency_Hz)
        endfor
    endif
    for .k from nT + 1 to nK + 48
        target#[.k] = 1000
    endfor
endproc

# amplitude-weighted mean distance to the nearest attractor, semitones
procedure attractorDistance
    .v = 0
    for .k to nK
        if cA#[.k] > 0
            .d# = abs#(target# - (cF + cR#[.k]))
            .v = .v + cA#[.k] ^ 2 * 12 * .d#[imax(0 - .d#)]
        endif
    endfor
endproc

procedure applyForces: .i, .g, .t
    .shift# = zero#(nK)
    .any = 0
    @crowding
    pCrowd0#[.i] = crowding.v
    if usesAttraction and formAt.att > 0
        @findAttractors: .g
        if nT > 0
            .any = 1
            @attractorDistance
            pAtt0#[.i] = attractorDistance.v
            for .k to nK
                .d# = target# - (cF + cR#[.k])
                .d = .d#[imax(0 - abs#(.d#))]
                .shift#[.k] = max(-1 / 3, min(1 / 3, 0.85 * formAt.att * .d))
            endfor
        endif
    endif
    if usesRepulsion and formAt.rep > 0 and crowding.v > 0
        .any = 1
        .cum# = zero#(nB + 1)
        for .b to nB
            .cum#[.b + 1] = .cum#[.b] + field#[.b]
        endfor
        for .k to nK
            .c = crowding.c#[.k]
            if .c > 0
                .b = min(nB, max(1, round(1 + (cF + cR#[.k] - bandLow) * bandsPerOctave)))
                .lo = .cum#[.b] - .cum#[max(1, .b - 3)]
                .hi = .cum#[min(nB + 1, .b + 4)] - .cum#[.b + 1]
                .sign = if .lo > .hi then 1 else if .lo < .hi then -1 else if cT#[.k] > 0.5 then 1 else -1 fi fi fi
                .shift#[.k] = .shift#[.k] + .sign * formAt.rep * .c / 4
                cA#[.k] = cA#[.k] * (1 - 0.7 * formAt.rep * .c)
            endif
        endfor
        @unitAmplitudes
    endif
    if .any
        .mean = inner(cA# * cA#, .shift#)
        # the reference stays between 40 Hz and a sixth of the limit
        .f = max(log2(40), min(log2(freqLimit / 6), cF + .mean))
        .mean = .f - cF
        cF = .f
        cR# = cR# + .shift# - .mean
        for .k to nK
            cR#[.k] = max(-4, min(7, cR#[.k]))
        endfor
    endif
    if pAtt0#[.i] <> undefined
        @attractorDistance
        pAtt1#[.i] = attractorDistance.v
    endif
    @crowding
    pCrowd1#[.i] = crowding.v
endproc

# ============================================================
# LAYER 4: INNER EVOLUTION, from identity to partials in Hz
# ============================================================

# Continuous harmonicity. .pull moves a ratio towards the nearest whole
# number (1 = on it). .push moves it away, by at most Maximum_divergence
# of the spacing between harmonics; the trait of the component decides how
# far and to which side. Ratios below 1 use 1/2, 1/3...
procedure diverge: .r, .trait, .pull, .push
    .inv = 0
    if .r < 0.75
        .inv = 1
        .r = 1 / .r
    endif
    .r = .r + (round(.r) - .r) * .pull + .push * maximum_divergence * (2 * .trait - 1)
    if .inv
        .r = 1 / .r
    endif
endproc

procedure realize: .i, .t, .amp
    .u0 = .t / outDur
    .u1 = min(1, (.t + grainDur) / outDur)
    .pull0 = formAt.pull
    .push0 = formAt.push
    .cpx = formAt.cpx
    @formAt: .u1
    # Form: how many components may sound (strongest first)
    .allowed = max(1, ceiling(.cpx * nK))
    .rank# = cA#
    .order# = zero#(nK)
    for .n to nK
        .k = imax(.rank#)
        .order#[.k] = if .rank#[.k] > 0 then .n else 0 fi
        .rank#[.k] = -1
    endfor
    .drift0 = register_drift_octaves * (.u0 - 0.5)
    .drift1 = register_drift_octaves * (.u1 - 0.5)
    .evo = partial_evolution
    .z = evolution_depth
    .sumA = 0
    .harm = 0
    .harmW = 0
    for .k to nK
        if .order#[.k] > 0 and .order#[.k] <= .allowed
            @diverge: 2 ^ cR#[.k], cT#[.k], .pull0, .push0
            .f0 = 2 ^ (cF + .drift0) * diverge.r
            .rr = if diverge.r < 0.75 then 1 / diverge.r else diverge.r fi
            @diverge: 2 ^ cR#[.k], cT#[.k], formAt.pull, formAt.push
            .f1 = 2 ^ (cF + .drift1) * diverge.r
            if max(.f0, .f1) > freqLimit or min(.f0, .f1) < 20
                # the whole line must lie below the limit
                nOmitted = nOmitted + 1
            else
                .a = cA#[.k]
                .b = 0
                .e = 1
                .a0 = 1
                .a1 = 1
                .x = (.order#[.k] - 1) / max(1, nK - 1)
                if .evo = 2
                    # strongest first, the others join one by one
                    .b = 0.75 * .z * .x
                elsif .evo = 3
                    .e = 1 - 0.75 * .z * .x
                elsif .evo = 4
                    if .order#[.k] mod 2 = 0
                        .e = 1 - .z * (0.3 + 0.4 * cT#[.k])
                    elsif .order#[.k] > 1
                        .b = .z * (0.3 + 0.4 * cT#[.k])
                    endif
                elsif .evo = 5
                    if .order#[.k] > ceiling(nK / 4)
                        .b = .z * 0.65 * cT#[.k]
                        .e = .b + 1 - 0.65 * .z
                    endif
                elsif .evo = 6
                    # energy moves from the lower to the upper half
                    .y = max(0, min(1, 0.5 + 0.25 * (cR#[.k] - 1.5)))
                    .a0 = 1 - .z * .y
                    .a1 = 1 - .z * (1 - .y)
                elsif .evo = 7
                    if .order#[.k] mod 2 = 0
                        .e = 1 - 0.45 * .z
                    else
                        .b = 0.45 * .z
                    endif
                endif
                qF0##[.i, .k] = .f0
                qF1##[.i, .k] = .f1
                qA0##[.i, .k] = .a * .a0
                qA1##[.i, .k] = .a * .a1
                qB##[.i, .k] = .b
                qD##[.i, .k] = .e
                .sumA = .sumA + .a
                .harm = .harm + .a ^ 2 * 2 * abs(.rr - round(.rr))
                .harmW = .harmW + .a ^ 2
            endif
        endif
    endfor
    pAmp#[.i] = .amp
    pHar#[.i] = undefined
    if .sumA > 0
        pHar#[.i] = .harm / .harmW
        # The partials sum to at most the amplitude of the particle: the
        # number of partials changes the colour, not the gain (v0.5)
        # Tone gives way to noise where the source is aperiodic. With the
        # source-derived templates the partials describe noisy frames too,
        # so they only give way as far as Noise_contribution asks for.
        .tone = 1 - cN * if spectral_template <= 2 then 1 else noise_contribution fi
        .scale = .amp * .tone / .sumA
        for .k to nK
            if .tone < 0.001
                qF0##[.i, .k] = 0
            elsif qF0##[.i, .k] > 0
                qA0##[.i, .k] = qA0##[.i, .k] * .scale
                qA1##[.i, .k] = qA1##[.i, .k] * .scale
                .b = round(1 + (log2(0.5 * (qF0##[.i, .k] + qF1##[.i, .k])) - bandLow) * bandsPerOctave)
                if .b >= 1 and .b <= nB
                    .a = 0.5 * (qA0##[.i, .k] + qA1##[.i, .k])
                    pOcc##[.i, .b] = pOcc##[.i, .b] + .a * .a * (qD##[.i, .k] - qB##[.i, .k])
                endif
            endif
        endfor
    endif
endproc

# ============================================================
# LAYER 7: ADDITIVE REALIZATION
# For a line from w0 to w1 (radians per sample) over n samples the phase is
#   phi + w0 * j + (w1 - w0) * j^2 / (2 n),
# the exact integral of the frequency: no phase is ever reset.
# Every partial has its own edges (smoothstep); the particle envelope is
# applied once to the sum.
# ============================================================
procedure renderField
    @stream: 10
    .n = grainSamples
    output = Create Sound from formula: original_name$ + "_particles_" + replace$(presetName$[preset], " ", "", 0), 2, 0, outDur, sampleRate, "0"
    .j# = linear#(0, .n - 1, .n)
    .u# = (.j# + 0.5) * (1 / .n)
    if envelope_shape = 1
        .env# = 0.5 - 0.5 * cos#(2 * pi * .u#)
    elsif envelope_shape = 2
        .x# = (.u# - 0.5) * 6
        .env# = (exp#(-0.5 * .x# * .x#) - exp(-4.5)) * (1 / (1 - exp(-4.5)))
    else
        .x = min(0.5, 0.0015 * sampleRate / .n)
        @edges: .u#, 0, 1, .x, .x
        .env# = edges.y#
    endif
    noiseBins = 0
    nPartials = 0
    partialSamples = 0
    lowestF = 1e9
    highestF = 0
    for .i to nP
        if pAmp#[.i] > 0
            .y# = zero#(.n)
            for .k to nK
                .f0 = qF0##[.i, .k]
                if .f0 > 0
                    .f1 = qF1##[.i, .k]
                    .b = qB##[.i, .k]
                    .d = qD##[.i, .k]
                    .a0 = qA0##[.i, .k]
                    .a1 = qA1##[.i, .k]
                    nPartials = nPartials + 1
                    nBirths = nBirths + if .b > 0 then 1 else 0 fi
                    nDeaths = nDeaths + if .d < 1 then 1 else 0 fi
                    partialSamples = partialSamples + .n * (.d - .b)
                    lowestF = min(lowestF, min(.f0, .f1))
                    highestF = max(highestF, max(.f0, .f1))
                    .w = 2 * pi * .f0 / sampleRate
                    .c = pi * (.f1 - .f0) / sampleRate / .n
                    .p = rPhase##[.i, .k]
                    if .c = 0
                        .s# = sin#(.p + .w * (.j# + 0.5))
                    else
                        .s# = sin#(.p + (.j# + 0.5) * (.w + .c * (.j# + 0.5)))
                    endif
                    if .b > 0 or .d < 1
                        # edges: a quarter of the life, 2 ms at least
                        .x = min(0.5 * (.d - .b), max(0.25 * (.d - .b), 0.002 * sampleRate / .n))
                        @edges: .u#, .b, .d, if .b > 0 then .x else 0 fi, if .d < 1 then .x else 0 fi
                        .s# = .s# * edges.y#
                    endif
                    if .a0 = .a1
                        .y# = .y# + .a0 * .s#
                    else
                        .y# = .y# + (.a0 + (.a1 - .a0) * .u#) * .s#
                    endif
                endif
            endfor
            .gain = 1
            if energy_policy = 2
                .gain = 1 / sqrt(1 + pNact#[.i])
            endif
            .y# = .y# * .env# * .gain
            # Noise coloured by the source envelope. Its r.m.s. before the
            # particle envelope: 0.577 * Noise_contribution * share of noise
            # * amplitude of the particle (the level used by v0.5.1)
            .noise = noise_contribution * pN#[.i] * pAmp#[.i] * .gain / sqrt(3)
            if .noise > 1e-7
                @colouredNoise: .n, pE#[.i]
                .y# = .y# + colouredNoise.y# * .env# * .noise
            endif
            .side# = {sqrt(1 - pPan#[.i]), sqrt(pPan#[.i])}
            selectObject: output
            Formula (part): onset#[.i] / sampleRate, (onset#[.i] + .n) / sampleRate, 1, 2, "self + renderField.side#[row] * renderField.y#[col - " + string$(onset#[.i]) + "]"
        endif
    endfor
endproc

# 0 outside .b .. .d, 1 inside, smoothstep edges of width .in and .out
procedure edges: .u#, .b, .d, .in, .out
    .y# = zero#(size(.u#)) + 1
    if .in > 0
        .x# = (.u# - .b) * (1 / .in)
        .x# = 0.5 * (abs#(.x#) - abs#(.x# - 1) + 1)
        .y# = .x# * .x# * (3 - 2 * .x#)
    endif
    if .out > 0
        .x# = (.d - .u#) * (1 / .out)
        .x# = 0.5 * (abs#(.x#) - abs#(.x# - 1) + 1)
        .y# = .y# * .x# * .x# * (3 - 2 * .x#)
    endif
endproc

# Noise of .n samples with the spectral envelope of frame .f, r.m.s. 1
procedure colouredNoise: .n, .f
    .e# = sqrt#(row#(env##, .f))
    if sum(.e#) <= 0
        .e# = zero#(nB) + 1
    endif
    .white = Create Sound from formula: "noise", 1, 0, .n / sampleRate, sampleRate, "randomGauss(0, 1)"
    .spec = To Spectrum: "yes"
    if noiseBins = 0
        # which band belongs to which bin; the same for every particle.
        # Band nB + 1 is empty: below 40 Hz and above the limit.
        noiseBins = Get number of bins
        .dx = Get bin width
        binBand# = zero#(noiseBins) + nB + 1
        for .k to noiseBins
            .x = (.k - 1) * .dx
            if .x >= 40 and .x <= freqLimit
                binBand#[.k] = min(nB, max(1, round(1 + (log2(.x) - bandLow) * bandsPerOctave)))
            endif
        endfor
    endif
    .e2# = zero#(nB + 1)
    for .k to nB
        .e2#[.k] = .e#[.k]
    endfor
    Formula: "self * colouredNoise.e2#[binBand#[col]]"
    .long = To Sound
    .id = Extract part: 0, .n / sampleRate, "rectangular", 1, "no"
    .m = Down to Matrix
    .all## = Get all values
    .y# = row#(.all##, 1)
    .r = sqrt(inner(.y#, .y#) / .n)
    if .r > 0
        .y# = .y# * (1 / .r)
    endif
    removeObject: .white, .spec, .long, .id, .m
endproc

procedure finishOutput
    if isSilentSource = 0
        removeObject: intensityObj
        if pitchObj > 0
            removeObject: pitchObj
        endif
    endif
    selectObject: output
    if energy_policy = 3
        @stabilize
    endif
    rawPeak = Get absolute extremum: 0, 0, "None"
    globalGain = 1
    if rawPeak > 0
        if output_level = 1 or (output_level = 2 and rawPeak > output_peak)
            globalGain = output_peak / rawPeak
            Formula: "self * globalGain"
        elsif rawPeak > 1
            @note: "The output exceeds 1 (peak " + fixed$(rawPeak, 2) + "): it will clip when played or saved as an integer file."
        endif
    else
        @note: "The output is silent."
    endif
    finalPeak = Get absolute extremum: 0, 0, "None"
endproc

# Slow levelling towards the median level: 1 s, at most 12 dB, one gain
# for both channels; silence is not raised.
procedure stabilize
    .hop = max(0.05, outDur / 2000)
    .n = max(2, ceiling(outDur / .hop))
    .p# = zero#(.n)
    for .i to .n
        .v = Get power: (.i - 1) * .hop, min(outDur, .i * .hop)
        if .v <> undefined
            .p#[.i] = .v
        endif
    endfor
    .h = max(1, round(0.5 / .hop))
    .c# = zero#(.n + 1)
    for .i to .n
        .c#[.i + 1] = .c#[.i] + .p#[.i]
    endfor
    .l# = zero#(.n)
    for .i to .n
        .a = max(1, .i - .h)
        .b = min(.n, .i + .h)
        .l#[.i] = (.c#[.b + 1] - .c#[.a]) / (.b - .a + 1)
    endfor
    .s# = sort#(.l#)
    .med = .s#[ceiling(.n / 2)]
    if .med > 0
        .curve = Create Sound from formula: "level", 1, -.hop / 2, (.n + 0.5) * .hop, 1 / .hop, "1"
        .m = Get number of samples
        for .i to .m
            .j = max(1, min(.n, .i - 1))
            .g = sqrt(.med / max(.l#[.j], .med / 1000))
            Set value at sample number: 1, .i, max(0.25, min(4, .g))
        endfor
        selectObject: output
        Formula: "self * object(" + string$(.curve) + ", x)"
        removeObject: .curve
    endif
    selectObject: output
endproc

# ============================================================
# MEASUREMENT of the field that was really generated
# ============================================================
procedure measureField
    nTick = 240
    tickS = outDur / nTick
    fieldE## = zero##(nTick, nB)
    tkPart# = zero#(nTick)
    tkPartial# = zero#(nTick)
    tkHar# = zero#(nTick)
    tkCen# = zero#(nTick)
    tkSpr# = zero#(nTick)
    tkOcc# = zero#(nTick)
    .a# = zero#(max(1, nPartials))
    .b# = zero#(max(1, nPartials))
    .n = 0
    nSounding = 0
    meanHar = 0
    .nHar = 0
    for .i to nP
        if pAmp#[.i] > 0
            nSounding = nSounding + 1
            .on = onset#[.i] / sampleRate
            .t1 = max(1, ceiling(.on / tickS + 0.5))
            .t2 = min(nTick, floor((.on + grainDur) / tickS + 0.5))
            if pHar#[.i] <> undefined
                meanHar = meanHar + pHar#[.i]
                .nHar = .nHar + 1
            endif
            for .t from .t1 to .t2
                tkPart#[.t] = tkPart#[.t] + 1
                if pHar#[.i] <> undefined
                    tkHar#[.t] = tkHar#[.t] + pHar#[.i]
                endif
            endfor
            for .k to nK
                if qF0##[.i, .k] > 0
                    .n = .n + 1
                    .a#[.n] = .on + qB##[.i, .k] * grainDur
                    .b#[.n] = .on + qD##[.i, .k] * grainDur
                    .t1 = max(1, ceiling(.a#[.n] / tickS + 0.5))
                    .t2 = min(nTick, floor(.b#[.n] / tickS + 0.5))
                    for .t from .t1 to .t2
                        .x = ((.t - 0.5) * tickS - .on) / grainDur
                        .f = log2(qF0##[.i, .k] + (qF1##[.i, .k] - qF0##[.i, .k]) * .x)
                        .b = min(nB, max(1, round(1 + (.f - bandLow) * bandsPerOctave)))
                        .v = (qA0##[.i, .k] + (qA1##[.i, .k] - qA0##[.i, .k]) * .x) ^ 2
                        fieldE##[.t, .b] = fieldE##[.t, .b] + .v
                        tkPartial#[.t] = tkPartial#[.t] + 1
                    endfor
                endif
            endfor
        endif
    endfor
    meanHar = if .nHar > 0 then meanHar / .nHar else undefined fi
    .axis# = bandLow + (linear#(1, nB, nB) - 1) * (1 / bandsPerOctave)
    meanOcc = 0
    .nOcc = 0
    for .t to nTick
        if tkPart#[.t] > 0
            tkHar#[.t] = tkHar#[.t] / tkPart#[.t]
        endif
        .r# = row#(fieldE##, .t)
        .s = sum(.r#)
        if .s > 0
            tkCen#[.t] = inner(.r#, .axis#) / .s
            tkSpr#[.t] = sqrt(max(0, inner(.r#, .axis# * .axis#) / .s - tkCen#[.t] ^ 2))
            .c = 0
            .lim = 0.01 * max(.r#)
            for .b to nB
                .c = .c + if .r#[.b] > .lim then 1 else 0 fi
            endfor
            tkOcc#[.t] = .c / nB
            meanOcc = meanOcc + .c / nB
            .nOcc = .nOcc + 1
        endif
    endfor
    meanOcc = if .nOcc > 0 then meanOcc / .nOcc else 0 fi

    # exact maxima of simultaneous particles and partials
    .a# = sort#(.a#)
    .b# = sort#(.b#)
    maxPartials = 0
    .e = 1
    for .i to .n
        while .b#[.e] <= .a#[.i] and .e < .n
            .e = .e + 1
        endwhile
        maxPartials = max(maxPartials, .i - .e + 1)
    endfor
    maxParticles = 0
    for .i to nP
        if pAmp#[.i] > 0
            .c = 0
            .j = .i
            while .j >= 1
                if onset#[.j] + grainSamples <= onset#[.i]
                    .j = 0
                else
                    .c = .c + if pAmp#[.j] > 0 then 1 else 0 fi
                    .j = .j - 1
                endif
            endwhile
            maxParticles = max(maxParticles, .c)
        endif
    endfor

    @meanOf: pDist#
    meanDist = meanOf.m
    @meanOf: pDistF#
    meanDistF = meanOf.m
    @meanOf: pDistS#
    meanDistS = meanOf.m
    @meanOf: pAtt0#
    meanAtt0 = meanOf.m
    @meanOf: pAtt1#
    meanAtt1 = meanOf.m
    meanCrowd0 = sum(pCrowd0#) / max(1, nSounding)
    meanCrowd1 = sum(pCrowd1#) / max(1, nSounding)
endproc

procedure meanOf: .x#
    .s = 0
    .n = 0
    for .i to nP
        if .x#[.i] <> undefined
            .s = .s + .x#[.i]
            .n = .n + 1
        endif
    endfor
    .m = if .n > 0 then .s / .n else undefined fi
endproc

procedure makeTables
    .particles = Create Table with column names: original_name$ + "_particles", nP, "particle parent ancestor family generation source_time onset duration reference_Hz partials noise_share amplitude pan fidelity inheritance mutation recalled voiced active_particles distance_parent ratio_distance_parent amplitude_distance_parent distance_founder distance_source harmonic_deviation crowding_before crowding_after attractor_before attractor_after"
    for .i to nP
        .t = onset#[.i] / sampleRate
        @formAt: .t / outDur
        .n = 0
        for .k to nK
            .n = .n + if qF0##[.i, .k] > 0 then 1 else 0 fi
        endfor
        Set numeric value: .i, "particle", .i
        Set numeric value: .i, "parent", pPar#[.i]
        Set numeric value: .i, "ancestor", pAnc#[.i]
        Set numeric value: .i, "family", pFam#[.i]
        Set numeric value: .i, "generation", pGen#[.i]
        Set numeric value: .i, "source_time", sourceStart + .t / output_duration_factor
        Set numeric value: .i, "onset", .t
        Set numeric value: .i, "duration", grainDur
        Set numeric value: .i, "reference_Hz", 2 ^ pF#[.i]
        Set numeric value: .i, "partials", .n
        Set numeric value: .i, "noise_share", pN#[.i]
        Set numeric value: .i, "amplitude", pAmp#[.i]
        Set numeric value: .i, "pan", pPan#[.i]
        Set numeric value: .i, "fidelity", formAt.fid
        Set numeric value: .i, "inheritance", formAt.inh
        Set numeric value: .i, "mutation", pMut#[.i]
        Set numeric value: .i, "recalled", pRec#[.i]
        Set numeric value: .i, "voiced", pVoiced#[.i]
        Set numeric value: .i, "active_particles", pNact#[.i]
        Set numeric value: .i, "distance_parent", pDist#[.i]
        Set numeric value: .i, "ratio_distance_parent", pDistR#[.i]
        Set numeric value: .i, "amplitude_distance_parent", pDistA#[.i]
        Set numeric value: .i, "distance_founder", pDistF#[.i]
        Set numeric value: .i, "distance_source", pDistS#[.i]
        Set numeric value: .i, "harmonic_deviation", pHar#[.i]
        Set numeric value: .i, "crowding_before", pCrowd0#[.i]
        Set numeric value: .i, "crowding_after", pCrowd1#[.i]
        Set numeric value: .i, "attractor_before", pAtt0#[.i]
        Set numeric value: .i, "attractor_after", pAtt1#[.i]
    endfor
    .field = Create Table with column names: original_name$ + "_field", nTick, "time active_particles active_partials occupancy centroid_Hz spread_octaves harmonic_deviation fidelity inheritance mutation attraction repulsion divergence complexity density"
    for .t to nTick
        @formAt: (.t - 0.5) / nTick
        Set numeric value: .t, "time", (.t - 0.5) * tickS
        Set numeric value: .t, "active_particles", tkPart#[.t]
        Set numeric value: .t, "active_partials", tkPartial#[.t]
        Set numeric value: .t, "occupancy", tkOcc#[.t]
        Set numeric value: .t, "centroid_Hz", if tkCen#[.t] > 0 then 2 ^ tkCen#[.t] else undefined fi
        Set numeric value: .t, "spread_octaves", tkSpr#[.t]
        Set numeric value: .t, "harmonic_deviation", tkHar#[.t]
        Set numeric value: .t, "fidelity", formAt.fid
        Set numeric value: .t, "inheritance", formAt.inh
        Set numeric value: .t, "mutation", formAt.mut * usesMutation
        Set numeric value: .t, "attraction", formAt.att * usesAttraction
        Set numeric value: .t, "repulsion", formAt.rep * usesRepulsion
        Set numeric value: .t, "divergence", formAt.div
        Set numeric value: .t, "complexity", formAt.cpx
        Set numeric value: .t, "density", formAt.den
    endfor
    if keep_tables = 3
        .partials = Create Table with column names: original_name$ + "_partials", nPartials, "particle ratio trait birth death frequency_start frequency_end amplitude_start amplitude_end phase"
        .r = 0
        for .i to nP
            for .k to nK
                if qF0##[.i, .k] > 0
                    .r = .r + 1
                    .t = onset#[.i] / sampleRate
                    Set numeric value: .r, "particle", .i
                    Set numeric value: .r, "ratio", 2 ^ pR##[.i, .k]
                    Set numeric value: .r, "trait", pT##[.i, .k]
                    Set numeric value: .r, "birth", .t + qB##[.i, .k] * grainDur
                    Set numeric value: .r, "death", .t + qD##[.i, .k] * grainDur
                    Set numeric value: .r, "frequency_start", qF0##[.i, .k]
                    Set numeric value: .r, "frequency_end", qF1##[.i, .k]
                    Set numeric value: .r, "amplitude_start", qA0##[.i, .k]
                    Set numeric value: .r, "amplitude_end", qA1##[.i, .k]
                    Set numeric value: .r, "phase", rPhase##[.i, .k]
                endif
            endfor
        endfor
    endif
endproc

# ============================================================
# REPORT
# ============================================================
procedure num: .x, .dec
    if .x = undefined
        .s$ = "-"
    else
        .y = round(.x * 10 ^ .dec) / 10 ^ .dec
        if .y = 0
            .s$ = if .dec > 0 then "0." + left$("0000", .dec) else "0" fi
        else
            .s$ = fixed$(.y, .dec)
        endif
    endif
endproc

procedure percent: .n
    .s$ = if nF > 0 then fixed$(100 * .n / nF, 0) else "0" fi
endproc

procedure report
    writeInfoLine: "=== Additive Particle Field v1.0 ==="
    appendInfoLine: "Preset: ", presetName$[preset], " | mode: ", modeName$[mode]
    appendInfoLine: ""
    appendInfoLine: "SOURCE"
    appendInfoLine: "  ", original_name$, ": ", fixed$(duration, 3), " s, ", sampleRate, " Hz, ", sourceChannels, " channel(s)"
    @percent: nSilent
    .a$ = percent.s$
    @percent: nLow
    .b$ = percent.s$
    appendInfoLine: "  Analysis: ", nF, " frames every ", fixed$(stepS * 1000, 1), " ms; ", nPeaks, " spectral peaks"
    appendInfoLine: "  Frames: silent ", .a$, " percent, low energy (30 dB under the maximum) ", .b$, " percent"
    @percent: nPeriodic
    .a$ = percent.s$
    @percent: nMixed
    .b$ = percent.s$
    @percent: nAperiodic
    .c$ = percent.s$
    @percent: nVoiced
    .d$ = percent.s$
    @percent: nF - nSilent - nVoiced
    appendInfoLine: "  Periodic ", .a$, ", mixed ", .b$, ", aperiodic ", .c$, " percent; with pitch ", .d$, ", without ", percent.s$, " percent"

    appendInfoLine: "COMPOSITION"
    appendInfoLine: "  Template: ", templateName$[spectral_template], if (spectral_template = 2 or spectral_template = 4) and inharmonicity > 0 then ", inharmonicity " + fixed$(inharmonicity, 3) else "" fi
    appendInfoLine: "  Trajectory: ", trajName$[formal_trajectory]
    @formRange
    appendInfoLine: "  Source fidelity ", formRange.fid$, "; inheritance ", fixed$(inheritance, 2), " (parent: ", parentName$[parent_selection], ")"
    appendInfoLine: "  Mutation ", if usesMutation then formRange.mut$ + " (frequency " + fixed$(frequency_mutation, 2) + ", amplitude " + fixed$(amplitude_mutation, 2) + ", structure " + fixed$(structural_mutation, 2) + ")" else "not used by this mode" fi
    appendInfoLine: "  Attraction ", if usesAttraction then formRange.att$ + ", towards: " + attName$[attractor] else "not used by this mode" fi
    appendInfoLine: "  Repulsion ", if usesRepulsion then formRange.rep$ else "not used by this mode" fi
    appendInfoLine: "  Competition, renewal ", if usesEcology then fixed$(competition, 2) + ", " + fixed$(renewal, 2) else "not used by this mode" fi
    appendInfoLine: "  Harmonic divergence ", formRange.div$
    appendInfoLine: "  Memory: strength ", fixed$(spectral_memory, 2), ", ", fixed$(memory_time_s, 2), " s, ", nAnc, " stored identities (at most ", maxAncestors, "), recall ", if usesRecall then recallName$[recall_strategy] + " with probability " + fixed$(recall_probability * spectral_memory, 2) else "not used by this mode" fi
    appendInfoLine: "  Partials in a particle: ", evoName$[partial_evolution], if partial_evolution > 1 then ", depth " + fixed$(evolution_depth, 2) else "" fi
    if register_drift_octaves <> 0
        appendInfoLine: "  Register drift: ", fixed$(register_drift_octaves, 2), " octaves over the output"
    endif

    appendInfoLine: "PARTICLES"
    appendInfoLine: "  ", nSounding, " sounding, ", nSkipped, " left out because the source is silent there; ", fixed$(nSounding / outDur, 1), " per second, ", timeName$[time_distribution], " timing, ", fixed$(grainDur * 1000, 1), " ms"
    appendInfoLine: "  Envelope ", envName$[envelope_shape], ", panning ", panName$[panning], if panning = 3 then " " + fixed$(fixed_pan, 2) else "" fi, ", LFO ", if lfo_frequency > 0 then fixed$(lfo_frequency, 2) + " Hz" else "off" fi
    appendInfoLine: "  At most ", maxParticles, " particles and ", maxPartials, " partials at the same time"
    appendInfoLine: "  ", nPartials, " partials; born inside a particle ", nBirths, ", died inside a particle ", nDeaths, "; ", nOmitted, " left out (frequency line not within 20 to ", fixed$(freqLimit, 0), " Hz)"
    if nPartials > 0
        appendInfoLine: "  Frequencies ", fixed$(lowestF, 1), " to ", fixed$(highestF, 1), " Hz"
    endif
    appendInfoLine: "  Families: ", nFam, "; inherited ", nInherited, ", mutated ", nMutated, ", recalled from memory ", nRecalled
    if nAdded + nRemoved > 0
        appendInfoLine: "  Structural mutations: ", nRemoved, " components lost, ", nAdded, " new ones"
    endif

    appendInfoLine: "MEASURED (identity distance: 0 = same components and amplitudes, 1 = nothing in common)"
    @num: meanDist, 3
    .a$ = num.s$
    @num: meanDistF, 3
    .b$ = num.s$
    @num: meanDistS, 3
    appendInfoLine: "  Mean distance to the parent ", .a$, ", to the founder of the family ", .b$, ", to the source at that moment ", num.s$
    @num: meanHar, 3
    appendInfoLine: "  Mean harmonic deviation ", num.s$, " (0 = whole-number ratios, 1 = halfway between them)"
    appendInfoLine: "  Occupied bands (above 1 percent of the strongest): ", fixed$(100 * meanOcc, 0), " percent of ", nB, " on average"
    if usesAttraction and meanAtt0 <> undefined
        appendInfoLine: "  Attraction: mean distance to the attractors ", fixed$(meanAtt0, 2), " -> ", fixed$(meanAtt1, 2), " semitones"
    endif
    if usesRepulsion
        appendInfoLine: "  Repulsion: mean crowding ", fixed$(meanCrowd0, 3), " -> ", fixed$(meanCrowd1, 3), " (0 to 1)"
    endif

    appendInfoLine: "OUTPUT"
    appendInfoLine: "  Duration: ", fixed$(outDur, 3), " s (requested ", fixed$(duration * output_duration_factor, 3), " s), 2 channels"
    appendInfoLine: "  Energy: ", energyName$[energy_policy], "; global gain ", fixed$(20 * log10(globalGain), 2), " dB, peak ", fixed$(finalPeak, 3)
    appendInfoLine: "  Random seed: ", usedSeed, if random_seed = 0 then " (drawn now; enter it to repeat this result)" else "" fi
    appendInfoLine: "  Workload: ", fixed$(partialSamples / 1e6, 1), " million partial-samples"
    appendInfoLine: "  Time: analysis ", fixed$(timeAnalysis, 2), " s, field ", fixed$(timeSchedule, 2), " s, synthesis ", fixed$(timeSynthesis, 2), " s"
    if nNotes > 0
        appendInfoLine: "NOTES"
        for .n to nNotes
            appendInfoLine: "  - ", note$[.n]
        endfor
    endif
    selectObject: output
    appendInfoLine: ""
    appendInfoLine: "Created: ", selected$("Sound")
endproc

# Smallest and largest value that the form really used
procedure formRange
    for .k to 5
        .lo[.k] = 1e9
        .hi[.k] = -1e9
    endfor
    for .i from 0 to 100
        @formAt: .i / 100
        .v[1] = formAt.fid
        .v[2] = formAt.mut
        .v[3] = formAt.att
        .v[4] = formAt.rep
        .v[5] = formAt.div
        for .k to 5
            .lo[.k] = min(.lo[.k], .v[.k])
            .hi[.k] = max(.hi[.k], .v[.k])
        endfor
    endfor
    for .k to 5
        @num: .lo[.k], 2
        .s$[.k] = num.s$
        if .hi[.k] > .lo[.k] + 0.001
            @num: .hi[.k], 2
            .s$[.k] = .s$[.k] + " to " + num.s$
        endif
    endfor
    .fid$ = .s$[1]
    .mut$ = .s$[2]
    .att$ = .s$[3]
    .rep$ = .s$[4]
    .div$ = .s$[5]
endproc

# ============================================================
# PICTURE. Everything drawn is read from the arrays used for synthesis.
# Order in every panel: font, viewport, axes.
# ============================================================
procedure panel: .f, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: .f
    Select inner viewport: 0.60, 7.70, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure titleBox: .y1, .y2, .s$
    @panel: 7, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Line width: 1
    Draw inner box
    @panel: 7, .y1, .y2, 0, 1, 0, 1
    Text: 0, "left", 1 + 0.04 / (.y2 - .y1), "bottom", .s$
endproc

procedure timeMarks: .y1, .y2, .a, .b
    .raw = (.b - .a) / 10
    .mag = 10 ^ floor(log10(.raw))
    .q = .raw / .mag
    .step = .mag * (if .q <= 1 then 1 else if .q <= 2 then 2 else if .q <= 5 then 5 else 10 fi fi fi)
    @panel: 6, .y1, .y2, .a, .b, 0, 1
    Colour: "Black"
    Marks bottom every: 1, .step, "yes", "yes", "no"
endproc

procedure familyColour: .g, .pale
    .h = (.g - 1) * 0.381966 + 0.58
    .h = 6 * (.h - floor(.h))
    .i = floor(.h)
    .x = .h - .i
    .hi = 0.80
    .lo = 0.18
    .up = .lo + (.hi - .lo) * .x
    .dn = .hi - (.hi - .lo) * .x
    if .i = 0
        .r = .hi
        .gr = .up
        .b = .lo
    elsif .i = 1
        .r = .dn
        .gr = .hi
        .b = .lo
    elsif .i = 2
        .r = .lo
        .gr = .hi
        .b = .up
    elsif .i = 3
        .r = .lo
        .gr = .dn
        .b = .hi
    elsif .i = 4
        .r = .up
        .gr = .lo
        .b = .hi
    else
        .r = .hi
        .gr = .lo
        .b = .dn
    endif
    .gr = 0.85 * .gr
    .r = .r + (0.92 - .r) * .pale
    .gr = .gr + (0.92 - .gr) * .pale
    .b = .b + (0.92 - .b) * .pale
    .s$ = "{" + fixed$(.r, 3) + ", " + fixed$(.gr, 3) + ", " + fixed$(.b, 3) + "}"
endproc

procedure curve: .x#, .lo, .hi
    .n = size(.x#)
    for .i from 2 to .n
        Draw line: (.i - 1.5) * tickS, (.x#[.i - 1] - .lo) / (.hi - .lo), (.i - 0.5) * tickS, (.x#[.i] - .lo) / (.hi - .lo)
    endfor
endproc

procedure drawField
    Erase all
    Solid line
    .grey$ = "{0.97, 0.97, 0.97}"
    .text$ = "{0.35, 0.35, 0.50}"
    .name$ = replace$(original_name$, "_", "\_ ", 0)
    @panel: 12, 0.02, 0.50, 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Additive Particle Field##"
    @panel: 7, 0.02, 0.50, 0, 1, 0, 1
    Colour: .text$
    Text: 0.5, "centre", 0.18, "half", .name$ + " | " + presetName$[preset] + " | " + modeName$[mode] + " | " + templateName$[spectral_template] + " | " + trajName$[formal_trajectory]

    # === SOURCE with measured periodicity and centroid ===
    .y1 = 0.80
    .y2 = 1.42
    .pk = max(1e-6, sourcePeak)
    @panel: 6, .y1, .y2, sourceStart, sourceStart + duration, -.pk, .pk
    Paint rectangle: .grey$, sourceStart, sourceStart + duration, -.pk, .pk
    selectObject: original
    .one = Extract one channel: 1
    Colour: "{0.70, 0.70, 0.74}"
    Draw: 0, 0, -.pk, .pk, "no", "Curve"
    removeObject: .one
    @panel: 6, .y1, .y2, 0, duration, 0, 1
    .m = min(600, nF)
    for .q to 2
        Colour: if .q = 1 then "{0.20, 0.62, 0.35}" else "{0.80, 0.25, 0.25}" fi
        .was = 0
        for .i to .m
            .f = 1 + round((.i - 1) / max(1, .m - 1) * (nF - 1))
            .t = (.f - 0.5) * stepS
            .v = if .q = 1 then fHar#[.f] else max(0, min(1, (log2(max(40, fCen#[.f])) - bandLow) / (log2(fMax) - bandLow))) fi
            if .was and fSil#[.f] = 0
                Draw line: .t0, .v0, .t, .v
            endif
            .was = if fSil#[.f] then 0 else 1 fi
            .t0 = .t
            .v0 = .v
        endfor
    endfor
    @titleBox: .y1, .y2, "##Source## | " + fixed$(duration, 2) + " s, " + string$(sourceChannels) + " ch | green: periodicity 0 to 1, red: centroid (40 Hz to " + fixed$(fMax / 1000, 0) + " kHz, log)"
    @timeMarks: .y1, .y2, sourceStart, sourceStart + duration

    # === PARTICLES ===
    .y1 = 1.90
    .y2 = 2.55
    .rows = max(3, min(40, maxParticles))
    @panel: 6, .y1, .y2, 0, outDur, 0, .rows
    Paint rectangle: .grey$, 0, outDur, 0, .rows
    .free# = zero#(.rows)
    .hidden = 0
    for .i to nP
        if pAmp#[.i] > 0
            .row = 0
            .r = 1
            while .row = 0 and .r <= .rows
                if .free#[.r] <= onset#[.i]
                    .row = .r
                endif
                .r = .r + 1
            endwhile
            if .row = 0
                .hidden = .hidden + 1
            else
                .free#[.row] = onset#[.i] + grainSamples
                @familyColour: pFam#[.i], if pRec#[.i] then 0.55 else 0 fi
                Paint rectangle: familyColour.s$, onset#[.i] / sampleRate, onset#[.i] / sampleRate + 0.94 * grainDur, .row - 0.92, .row - 0.08
            endif
        endif
    endfor
    @titleBox: .y1, .y2, "##Particles## | " + string$(nSounding) + ", one row for each simultaneous particle | colour: family" + if nRecalled > 0 then ", pale: recalled from memory" else "" fi + if .hidden > 0 then " | " + string$(.hidden) + " not drawn" else "" fi

    # === SPECTRAL FIELD: partials as synthesized ===
    .y1 = 2.81
    .y2 = 4.61
    .b1 = log2(50)
    .b2 = log2(max(400, min(freqLimit, 1.1 * max(100, highestF))))
    @panel: 6, .y1, .y2, 0, outDur, .b1, .b2
    Paint rectangle: .grey$, 0, outDur, .b1, .b2
    .big = 1e-12
    for .i to nP
        .big = max(.big, max(max(row#(qA0##, .i)), max(row#(qA1##, .i))))
    endfor
    .every = max(1, ceiling(nPartials / 8000))
    .n = 0
    # weak partials first, strong ones on top
    for .pass to 3
        for .i to nP
            if pAmp#[.i] > 0
                .on = onset#[.i] / sampleRate
                for .k to nK
                    if qF0##[.i, .k] > 0
                        .a = max(qA0##[.i, .k], qA1##[.i, .k])
                        .db = 20 * log10(.a / .big + 1e-9)
                        .level = if .db > -12 then 3 else if .db > -26 then 2 else 1 fi fi
                        if .level = .pass and .db > -50
                            .n = .n + 1
                            if .n mod .every = 0
                                .x1 = qB##[.i, .k]
                                .x2 = qD##[.i, .k]
                                .f0 = qF0##[.i, .k]
                                .f1 = qF1##[.i, .k]
                                .v1 = log2(.f0 + (.f1 - .f0) * .x1)
                                .v2 = log2(.f0 + (.f1 - .f0) * .x2)
                                if min(.v1, .v2) > .b1 and max(.v1, .v2) < .b2
                                    @familyColour: pFam#[.i], min(0.85, -.db / 45)
                                    Colour: familyColour.s$
                                    Line width: 0.6 + 0.6 * .level
                                    Draw line: .on + .x1 * grainDur, .v1, .on + .x2 * grainDur, .v2
                                endif
                            endif
                        endif
                    endif
                endfor
            endif
        endfor
    endfor
    Line width: 1
    @panel: 6, .y1, .y2, 0, outDur, .b1, .b2
    Colour: "Black"
    for .k to 8
        .f = 50 * 2 ^ .k
        if log2(.f) < .b2 - 0.1
            One mark left: log2(.f), "no", "yes", "no", if .f >= 1000 then fixed$(.f / 1000, 1) + "k" else string$(.f) fi
        endif
    endfor
    @titleBox: .y1, .y2, "##Spectral field## | partials from birth to death, Hz | colour: family, stronger colour: louder" + if .every > 1 then " | every " + string$(.every) + "th drawn" else "" fi

    # === OCCUPANCY ===
    .y1 = 4.87
    .y2 = 5.57
    @panel: 6, .y1, .y2, 0, outDur, 0, 1
    Paint rectangle: "{1.00, 1.00, 1.00}", 0, outDur, 0, 1
    .big = 0
    for .t to nTick
        .big = max(.big, max(row#(fieldE##, .t)))
    endfor
    if .big > 0
        .m = Create simple Matrix from values: "occupancy", transpose##(fieldE##)
        Formula: "max(-50, 10 * log10(self / drawField.big + 1e-9))"
        @panel: 6, .y1, .y2, 0, outDur, 0, 1
        Paint cells: 0, 0, 0, 0, -50, 0
        removeObject: .m
    endif
    @titleBox: .y1, .y2, "##Occupancy## | energy of the partials in " + string$(nB) + " bands, 40 Hz to " + fixed$(fMax / 1000, 0) + " kHz (log), black = strongest, white = -50 dB"

    # === LINEAGE ===
    .y1 = 5.83
    .y2 = 6.73
    @panel: 6, .y1, .y2, 0, outDur, 0, 1.02
    Paint rectangle: .grey$, 0, outDur, 0, 1.02
    .every = max(1, ceiling(nP / 1500))
    for .i to nP
        if pAmp#[.i] > 0 and pPar#[.i] > 0 and .i mod .every = 0
            .j = pPar#[.i]
            @familyColour: pFam#[.i], 0.55
            Colour: familyColour.s$
            Draw line: onset#[.j] / sampleRate, pDistF#[.j], onset#[.i] / sampleRate, pDistF#[.i]
        endif
    endfor
    for .i to nP
        if pAmp#[.i] > 0 and .i mod .every = 0
            @familyColour: pFam#[.i], 0
            Paint circle (mm): familyColour.s$, onset#[.i] / sampleRate, pDistF#[.i], if pRec#[.i] then 0.8 else 0.45 fi
        endif
    endfor
    @titleBox: .y1, .y2, "##Lineage## | identity distance from the founder of the family, 0 to 1 | line: parent to descendant" + if nRecalled > 0 then ", large dot: recalled" else "" fi

    # === INTERACTION ===
    .y1 = 6.99
    .y2 = 7.54
    @panel: 6, .y1, .y2, 0, outDur, -0.03, 1.03
    Paint rectangle: .grey$, 0, outDur, -0.03, 1.03
    Line width: 1.3
    Colour: "{0.25, 0.25, 0.35}"
    @curve: tkHar#, 0, 1
    Colour: "{0.85, 0.55, 0.10}"
    @curve: tkOcc#, 0, 1
    .s$ = "##Measured## (0 to 1) | dark: harmonic deviation, orange: share of occupied bands"
    Line width: 1
    if usesRepulsion
        for .i to nP
            if pAmp#[.i] > 0 and pNact#[.i] > 0 and .i mod .every = 0
                Colour: "{0.80, 0.25, 0.25}"
                Draw line: onset#[.i] / sampleRate, pCrowd0#[.i], onset#[.i] / sampleRate, pCrowd1#[.i]
            endif
        endfor
        .s$ = .s$ + " | red: crowding before and after repulsion"
    elsif usesAttraction
        for .i to nP
            if pAtt0#[.i] <> undefined and .i mod .every = 0
                Colour: "{0.20, 0.45, 0.80}"
                Draw line: onset#[.i] / sampleRate, min(1, pAtt0#[.i] / 6), onset#[.i] / sampleRate, min(1, pAtt1#[.i] / 6)
            endif
        endfor
        .s$ = .s$ + " | blue: distance to attractors before and after, / 6 st"
    endif
    @titleBox: .y1, .y2, .s$

    # === FORM ===
    .y1 = 7.80
    .y2 = 8.35
    @panel: 6, .y1, .y2, 0, outDur, -0.03, 1.03
    Paint rectangle: .grey$, 0, outDur, -0.03, 1.03
    .c$[1] = "{0.25, 0.25, 0.35}"
    .c$[2] = "{0.60, 0.35, 0.74}"
    .c$[3] = "{0.80, 0.25, 0.25}"
    .c$[4] = "{0.20, 0.45, 0.80}"
    .c$[5] = "{0.20, 0.62, 0.35}"
    .c$[6] = "{0.85, 0.55, 0.10}"
    Line width: 1.5
    for .q to 6
        .x# = zero#(nTick)
        for .t to nTick
            @formAt: (.t - 0.5) / nTick
            if .q = 1
                .x#[.t] = formAt.fid
            elsif .q = 2
                .x#[.t] = formAt.mut * usesMutation
            elsif .q = 3
                .x#[.t] = formAt.rep * usesRepulsion
            elsif .q = 4
                .x#[.t] = formAt.att * usesAttraction
            elsif .q = 5
                .x#[.t] = 0.5 + 0.5 * formAt.div
            else
                .x#[.t] = formAt.cpx
            endif
        endfor
        Colour: .c$[.q]
        @curve: .x#, 0, 1
    endfor
    Line width: 1
    @titleBox: .y1, .y2, "##Form## | dark: fidelity, purple: mutation, red: repulsion, blue: attraction, green: divergence (middle = 0), orange: share of partials"

    # === OUTPUT ===
    .y1 = 8.61
    .y2 = 9.16
    .pk = max(0.000001, finalPeak)
    @panel: 6, .y1, .y2, 0, outDur, -.pk, .pk
    Paint rectangle: .grey$, 0, outDur, -.pk, .pk
    selectObject: output
    .one = Extract one channel: 1
    Colour: "{0.48, 0.33, 0.72}"
    Draw: 0, 0, -.pk, .pk, "no", "Curve"
    removeObject: .one
    @titleBox: .y1, .y2, "##Output## | left channel | peak " + fixed$(finalPeak, 2)
    @timeMarks: .y1, .y2, 0, outDur
    @panel: 7, .y2 + 0.17, .y2 + 0.31, 0, 1, 0, 1
    Text: 0.5, "centre", 0.5, "half", "Output time (s), same axis from the particle panel down"

    # === SUMMARY ===
    .y1 = 9.58
    .y2 = 10.28
    @panel: 6, .y1, .y2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.25, 0.25, 0.35}"
    Text: 0.02, "left", 0.84, "half", "##Particles##  " + string$(nSounding) + " of " + fixed$(grainDur * 1000, 0) + " ms | at most " + string$(maxParticles) + " together | " + string$(nPartials) + " partials, at most " + string$(maxPartials) + " together | " + evoName$[partial_evolution]
    @num: meanDist, 2
    .a$ = num.s$
    @num: meanDistF, 2
    .b$ = num.s$
    @num: meanDistS, 2
    .c$ = num.s$
    @num: meanHar, 2
    Text: 0.02, "left", 0.61, "half", "##Identity distance##  parent " + .a$ + " | founder " + .b$ + " | source " + .c$ + " | harmonic deviation " + num.s$
    Text: 0.02, "left", 0.38, "half", "##History##  " + string$(nFam) + " families | " + string$(nMutated) + " mutated | " + string$(nRecalled) + " recalled | memory " + fixed$(memory_time_s, 1) + " s | inheritance " + fixed$(inheritance, 2)
    Text: 0.02, "left", 0.15, "half", "##Output##  " + fixed$(outDur, 2) + " s | " + energyName$[energy_policy] + " | gain " + fixed$(20 * log10(globalGain), 1) + " dB | seed " + string$(usedSeed)
    @panel: 6, .y1, .y2, 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Select outer viewport: 0, 8, 0, .y2 + 0.10
    Font size: 10
    Colour: "Black"
endproc
