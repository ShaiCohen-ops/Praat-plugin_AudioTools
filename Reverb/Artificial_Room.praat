# ============================================================
# Praat AudioTools - Artificial_Room.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.6.0 (2026)
# v0.6.0 (2026): Technical refinement + compositional expansion (see changelog).
# v0.5.2 (2026): Compact main form; Custom/technical room details moved to an optional Advanced dialog. DSP/analysis unchanged.
# v0.5.1 (2026): Shared left panel-label rails and user-approved Summary geometry; DSP/analysis unchanged.
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Artificial Room - physically informed synthetic convolution reverb.
#   Octave-band RT60 targets are computed from room dimensions and
#   material absorption coefficients with the Eyring formula; a
#   synthetic impulse response (discrete early reflections + band-
#   filtered exponentially decaying noise) is generated from those
#   targets and convolved with the input. It is NOT a geometric room
#   simulator: no source/listener positions, no image sources, no
#   computed reflection paths. Includes 20 acoustic materials and
#   4 room presets plus Custom.
#
# Requires: Praat 6.3 or later (optionmenu in the Advanced dialog).
#
# Changelog v0.6.0 (2026):
#   CORRECTIONS
#   - PRE-DELAY: the late field used to be gated at the pre-delay and
#     THEN band-filtered with the zero-phase FFT Hann filter, which
#     smeared reverberant energy back in front of the pre-delay
#     (modelled: about -19 dB of the late energy, peaks about -10 dB
#     re IR peak). Noise is now band-filtered first and the onset +
#     decay envelope is applied afterwards in the time domain, so the
#     late field is exactly zero before the pre-delay. A 3 ms raised-
#     cosine onset replaces the old filter-smeared onset (no click,
#     band balance within ~0.5 dB of v0.5.2).
#   - TERMINATION: adaptive raised-cosine terminal fade on the IR.
#     Its length grows with the level the slowest band still has at
#     the IR end (5% of the decay when that is below -90 dB, up to
#     30% at short IR length factors), minimum 10 ms.
#   - TRUNCATION: with Preserve tail off, the wet signal (only) gets a
#     smooth fade over the last part of the input span; dry untouched.
#   - WET/DRY: the 0.001 threshold is gone; mix = wet*W + dry*(1-W)
#     for every W in [0, 1]. 0% has no wet path, 100% no dry path.
#   - OUTPUT LEVEL MODE (Advanced): Peak normalization (default, as
#     before) / Preserve level / Prevent clipping.
#   - SUMMARY: all four walls are reported with their coverage; model
#     RT60, scaled target RT60, IR duration and MEASURED T20 (Schroeder
#     backward integration of the generated IR, per octave band) are
#     reported separately. Measured wet:dry energy ratio is reported.
#   - The early taps are written with Formula (part) into one buffer
#     instead of one full-length Sound per tap (same pulse shape).
#   COMPOSITIONAL EXTENSIONS
#   - Spatial mode: Mono IR (default, as before) / Stereo Room /
#     Independent Spaces, with Stereo width (%).
#   - Late reverberation gain (dB), independent of early gain; both
#     components share one IR normalization factor so their balance
#     survives normalization.
#   - Decay time scale: multiplies the octave-band targets after the
#     acoustic model; IR duration is derived from the scaled values.
#     Model ceiling raised 5 s -> 12 s; scaled targets limited to
#     0.03-30 s; memory/duration guards with explicit errors.
#   - Random seed (Advanced): 0 = new realization, >0 reproducible.
#   VISUALIZATION: redesigned as six panels - A architecture, B spectral
#     decay profile, C temporal architecture, D octave-band decay map,
#     E interchannel correlation (stereo modes), F input/output.
#   API: form fields were added; runScript callers that pass arguments
#     positionally must be updated. Room preset is now an option menu
#     (runScript passes the option text, as before). Output naming is
#     unchanged: <input>_room_<preset>.
#
# Changelog v0.4 (2026):
#   - FIX: multichannel dry mix now applies to every channel, not only Ch1.
#   - FIX: private zero-based input copy for Sounds whose xmin is not zero.
#   - PHYSICS: tau = RT60 / ln(1000) instead of RT60/6.
#   - FIX: IR_predelay delays the late field as well as the early taps.
#   - FIX: preserve-tail length uses the actual convolution duration.
#   - HARDENING: octave-band synthesis clipped/skipped at Nyquist.
#   - SAFE NORMALIZATION: skip Scale peak on digital silence.
#
# Changelog v0.3 (2026):
#   - Tail preservation; rejection-sampled early taps (3.5 ms spacing);
#     wet always normalized; IR spectrogram panel.
#
# Changelog v0.2:
#   - Wet/dry mix, syntax fixes, RT60 bars and IR waveform, Keep IR.
# ============================================================

# === Check Input ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object."
endif

inputID = selected("Sound")
selectObject: inputID
inputName$ = selected$("Sound")
fs = Get sampling frequency
inputDur = Get total duration
inputChannels = Get number of channels

nyquistHz = fs / 2
safeNyquistHz = nyquistHz * 0.999

# ==============================================================================
# 1) Materials and absorption data
# ==============================================================================

materials$[1] = "BrickPainted"
materials$[2] = "Concrete"
materials$[3] = "WoodFloor"
materials$[4] = "CarpetConcrete"
materials$[5] = "CurtainLight"
materials$[6] = "CurtainHeavy"
materials$[7] = "GypsumBoard"
materials$[8] = "GlassWindow"
materials$[9] = "AcousticFoam25mm"
materials$[10] = "AcousticFoam50mm"
materials$[11] = "Audience"
materials$[12] = "WoodPanel"
materials$[13] = "PlasterWall"
materials$[14] = "PlywoodPanel"
materials$[15] = "MineralWool50mm"
materials$[16] = "MineralWool100mm"
materials$[17] = "CarpetOnFelt"
materials$[18] = "Linoleum"
materials$[19] = "OpenWindow"
materials$[20] = "AcousticCeilingTile"

# Absorption coefficients per octave band
# 125 Hz
alpha125[1] = 0.01
alpha125[2] = 0.01
alpha125[3] = 0.15
alpha125[4] = 0.08
alpha125[5] = 0.05
alpha125[6] = 0.14
alpha125[7] = 0.10
alpha125[8] = 0.35
alpha125[9] = 0.15
alpha125[10] = 0.30
alpha125[11] = 0.30
alpha125[12] = 0.15
alpha125[13] = 0.02
alpha125[14] = 0.10
alpha125[15] = 0.25
alpha125[16] = 0.45
alpha125[17] = 0.10
alpha125[18] = 0.02
alpha125[19] = 1.00
alpha125[20] = 0.70

# 250 Hz
alpha250[1] = 0.01
alpha250[2] = 0.01
alpha250[3] = 0.11
alpha250[4] = 0.24
alpha250[5] = 0.15
alpha250[6] = 0.35
alpha250[7] = 0.08
alpha250[8] = 0.25
alpha250[9] = 0.40
alpha250[10] = 0.60
alpha250[11] = 0.45
alpha250[12] = 0.10
alpha250[13] = 0.02
alpha250[14] = 0.08
alpha250[15] = 0.55
alpha250[16] = 0.80
alpha250[17] = 0.35
alpha250[18] = 0.03
alpha250[19] = 1.00
alpha250[20] = 0.75

# 500 Hz
alpha500[1] = 0.02
alpha500[2] = 0.02
alpha500[3] = 0.10
alpha500[4] = 0.57
alpha500[5] = 0.35
alpha500[6] = 0.55
alpha500[7] = 0.05
alpha500[8] = 0.18
alpha500[9] = 0.70
alpha500[10] = 0.90
alpha500[11] = 0.55
alpha500[12] = 0.08
alpha500[13] = 0.03
alpha500[14] = 0.06
alpha500[15] = 0.85
alpha500[16] = 0.95
alpha500[17] = 0.55
alpha500[18] = 0.04
alpha500[19] = 1.00
alpha500[20] = 0.85

# 1000 Hz
alpha1000[1] = 0.02
alpha1000[2] = 0.02
alpha1000[3] = 0.07
alpha1000[4] = 0.69
alpha1000[5] = 0.55
alpha1000[6] = 0.72
alpha1000[7] = 0.03
alpha1000[8] = 0.12
alpha1000[9] = 0.85
alpha1000[10] = 0.95
alpha1000[11] = 0.60
alpha1000[12] = 0.07
alpha1000[13] = 0.03
alpha1000[14] = 0.05
alpha1000[15] = 0.95
alpha1000[16] = 0.95
alpha1000[17] = 0.65
alpha1000[18] = 0.05
alpha1000[19] = 1.00
alpha1000[20] = 0.90

# 2000 Hz
alpha2000[1] = 0.02
alpha2000[2] = 0.02
alpha2000[3] = 0.06
alpha2000[4] = 0.71
alpha2000[5] = 0.60
alpha2000[6] = 0.70
alpha2000[7] = 0.03
alpha2000[8] = 0.07
alpha2000[9] = 0.90
alpha2000[10] = 0.95
alpha2000[11] = 0.60
alpha2000[12] = 0.06
alpha2000[13] = 0.03
alpha2000[14] = 0.05
alpha2000[15] = 0.95
alpha2000[16] = 0.95
alpha2000[17] = 0.70
alpha2000[18] = 0.05
alpha2000[19] = 1.00
alpha2000[20] = 0.90

# 4000 Hz
alpha4000[1] = 0.02
alpha4000[2] = 0.02
alpha4000[3] = 0.07
alpha4000[4] = 0.73
alpha4000[5] = 0.55
alpha4000[6] = 0.65
alpha4000[7] = 0.03
alpha4000[8] = 0.05
alpha4000[9] = 0.90
alpha4000[10] = 0.90
alpha4000[11] = 0.55
alpha4000[12] = 0.07
alpha4000[13] = 0.03
alpha4000[14] = 0.05
alpha4000[15] = 0.90
alpha4000[16] = 0.90
alpha4000[17] = 0.75
alpha4000[18] = 0.05
alpha4000[19] = 1.00
alpha4000[20] = 0.85

# Octave band centres and edges
sqrtTwo = sqrt(2)
for b from 1 to 6
    cen[b] = 125 * 2 ^ (b - 1)
    low[b] = cen[b] / sqrtTwo
    high[b] = cen[b] * sqrtTwo
endfor
bandLabels$[1] = "125"
bandLabels$[2] = "250"
bandLabels$[3] = "500"
bandLabels$[4] = "1k"
bandLabels$[5] = "2k"
bandLabels$[6] = "4k"

# ==============================================================================
# 2) User Interface
# ==============================================================================

form Artificial Room Reverb v0.6.0
    comment Select a Sound object first
    optionmenu Room_preset 1
        option SmallBooth (very dry)
        option Office (medium)
        option Classroom (larger)
        option LiveRoom (wood floor)
        option Custom (opens room details)

    comment === Reverb ===
    real Wet_dry_percent 70
    real IR_predelay_ms 12.0
    real IR_early_gain_dB -6.0
    real Late_reverb_gain_dB 0.0
    integer Early_reflections_count 8
    positive Decay_time_scale 1.0

    comment === Space (Stereo width: Stereo Room / Independent Spaces only) ===
    optionmenu Spatial_mode 1
        option Mono IR
        option Stereo Room
        option Independent Spaces
    real Stereo_width_percent 50
    boolean Preserve_tail 1

    comment === Output ===
    boolean Advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# Defaults for settings that live in the Advanced dialog. Identical to the
# v0.5.2 defaults; the two new ones are neutral (random seed, peak norm).
# Initialised BEFORE the pause, because some headless Praat builds skip it.
custom_length_m = 5.0
custom_width_m = 4.0
custom_height_m = 2.8
floor_material = 4
ceiling_material = 20
wall_material = 7
audience_area_m2 = 0.1
iR_length_factor = 2.0
random_seed = 0
output_level_mode = 1
keep_IR = 0

if advanced_settings or room_preset = 5
    beginPause: "Artificial Room - Room details / Advanced"
        comment: "Custom room (used only when Room preset = Custom)"
        positive: "Custom_length_m", string$(custom_length_m)
        positive: "Custom_width_m", string$(custom_width_m)
        positive: "Custom_height_m", string$(custom_height_m)

        optionmenu: "Floor_material", floor_material
            option: "BrickPainted"
            option: "Concrete"
            option: "WoodFloor"
            option: "CarpetConcrete"
            option: "CurtainLight"
            option: "CurtainHeavy"
            option: "GypsumBoard"
            option: "GlassWindow"
            option: "AcousticFoam25mm"
            option: "AcousticFoam50mm"
            option: "Audience"
            option: "WoodPanel"
            option: "PlasterWall"
            option: "PlywoodPanel"
            option: "MineralWool50mm"
            option: "MineralWool100mm"
            option: "CarpetOnFelt"
            option: "Linoleum"
            option: "OpenWindow"
            option: "AcousticCeilingTile"
        optionmenu: "Ceiling_material", ceiling_material
            option: "BrickPainted"
            option: "Concrete"
            option: "WoodFloor"
            option: "CarpetConcrete"
            option: "CurtainLight"
            option: "CurtainHeavy"
            option: "GypsumBoard"
            option: "GlassWindow"
            option: "AcousticFoam25mm"
            option: "AcousticFoam50mm"
            option: "Audience"
            option: "WoodPanel"
            option: "PlasterWall"
            option: "PlywoodPanel"
            option: "MineralWool50mm"
            option: "MineralWool100mm"
            option: "CarpetOnFelt"
            option: "Linoleum"
            option: "OpenWindow"
            option: "AcousticCeilingTile"
        optionmenu: "Wall_material", wall_material
            option: "BrickPainted"
            option: "Concrete"
            option: "WoodFloor"
            option: "CarpetConcrete"
            option: "CurtainLight"
            option: "CurtainHeavy"
            option: "GypsumBoard"
            option: "GlassWindow"
            option: "AcousticFoam25mm"
            option: "AcousticFoam50mm"
            option: "Audience"
            option: "WoodPanel"
            option: "PlasterWall"
            option: "PlywoodPanel"
            option: "MineralWool50mm"
            option: "MineralWool100mm"
            option: "CarpetOnFelt"
            option: "Linoleum"
            option: "OpenWindow"
            option: "AcousticCeilingTile"
        real: "Audience_area_m2", string$(audience_area_m2)

        comment: "IR / render / output"
        positive: "IR_length_factor", string$(iR_length_factor)
        integer: "Random_seed", string$(random_seed)
        optionmenu: "Output_level_mode", output_level_mode
            option: "Peak normalization (0.95)"
            option: "Preserve level"
            option: "Prevent clipping (ceiling 0.99)"
        boolean: "Keep_IR", keep_IR
    endPause: "Run", 1
endif

# ==============================================================================
# 3) Validation
# ==============================================================================

notes$ = ""

if wet_dry_percent < 0 or wet_dry_percent > 100
    notes$ = notes$ + "  Wet/dry " + fixed$(wet_dry_percent, 1) + "% clamped to 0..100." + newline$
    wet_dry_percent = max(0, min(100, wet_dry_percent))
endif
if iR_predelay_ms < 0 or iR_predelay_ms > 2000
    exitScript: "IR pre-delay must be between 0 and 2000 ms (got " + fixed$(iR_predelay_ms, 1) + ")."
endif
if iR_early_gain_dB < -60 or iR_early_gain_dB > 12
    exitScript: "IR early gain must be between -60 and +12 dB (got " + fixed$(iR_early_gain_dB, 1) + ")."
endif
if late_reverb_gain_dB < -60 or late_reverb_gain_dB > 12
    exitScript: "Late reverb gain must be between -60 and +12 dB (got " + fixed$(late_reverb_gain_dB, 1) + ")."
endif
if early_reflections_count < 0 or early_reflections_count > 40
    exitScript: "Early reflections count must be between 0 and 40 (got " + string$(early_reflections_count) + ")."
endif
if decay_time_scale < 0.25 or decay_time_scale > 4.0
    exitScript: "Decay time scale must be between 0.25 and 4.0 (got " + fixed$(decay_time_scale, 3) + ")."
endif
if stereo_width_percent < 0 or stereo_width_percent > 100
    exitScript: "Stereo width must be between 0 and 100 % (got " + fixed$(stereo_width_percent, 1) + ")."
endif
if room_preset = 5
    if custom_length_m < 0.3 or custom_width_m < 0.3 or custom_height_m < 0.3
        exitScript: "Custom room dimensions must each be at least 0.3 m."
    endif
    if custom_length_m > 500 or custom_width_m > 500 or custom_height_m > 500
        exitScript: "Custom room dimensions must each be at most 500 m."
    endif
endif
if audience_area_m2 < 0
    exitScript: "Audience area cannot be negative."
endif
if random_seed < 0
    exitScript: "Random seed must be 0 (new realization each run) or a positive integer."
endif
if iR_length_factor < 0.8 or iR_length_factor > 4.0
    notes$ = notes$ + "  IR length factor " + fixed$(iR_length_factor, 2) + " clamped to 0.8..4.0." + newline$
    iR_length_factor = max(0.8, min(4.0, iR_length_factor))
endif

wet_level = wet_dry_percent / 100
dry_level = 1 - wet_level
pre_delay = iR_predelay_ms / 1000
nTaps = early_reflections_count

# Spatial configuration
if spatial_mode = 1
    nIR = 1
    width = 0
else
    nIR = 2
    width = stereo_width_percent / 100
endif
spatialName$[1] = "Mono IR"
spatialName$[2] = "Stereo Room"
spatialName$[3] = "Independent Spaces"

# Late-field correlation target. Two independent, equally filtered noise
# realisations N1, N2 are mixed as L = c*N1 + s*N2, R = c*N1 - s*N2 with
# c = cos(theta), s = sin(theta): equal power in both channels and an
# expected correlation rho = cos(2*theta). Stereo Room keeps a coherent
# field (rho >= 0.2); Independent Spaces may reach rho = 0.
if spatial_mode = 2
    rhoLate = 1 - 0.8 * width
elsif spatial_mode = 3
    rhoLate = 1 - width
else
    rhoLate = 1
endif
theta = 0.5 * arccos(rhoLate)
cTh = cos(theta)
sTh = sin(theta)
if sTh < 1e-9
    sTh = 0
endif

# Output channel map. Mono IR: one output per input channel. Stereo modes:
# mono in -> stereo out; stereo in -> L with IR_L, R with IR_R;
# more than two channels -> odd channels use IR_L, even channels IR_R
# (no channel is ever dropped).
if spatial_mode = 1
    nOut = inputChannels
else
    nOut = max(2, inputChannels)
endif
for k from 1 to nOut
    if inputChannels = 1
        srcCh[k] = 1
    else
        srcCh[k] = k
    endif
    if spatial_mode = 1
        irSide[k] = 1
    elsif (k mod 2) = 1
        irSide[k] = 1
    else
        irSide[k] = 2
    endif
endfor

# ==============================================================================
# 4) Room presets
# ==============================================================================

if room_preset = 1
    roomL = 2.2
    roomW = 1.6
    roomH = 2.2
    mFloor$ = "CarpetConcrete"
    cFloor = 1.0
    mCeil$ = "MineralWool50mm"
    cCeil = 0.7
    mW1$ = "MineralWool50mm"
    cW1 = 0.6
    mW2$ = "MineralWool50mm"
    cW2 = 0.6
    mW3$ = "MineralWool50mm"
    cW3 = 0.6
    mW4$ = "MineralWool50mm"
    cW4 = 0.6
    audience_m2 = 0.0
    presetName$ = "SmallBooth"
elsif room_preset = 2
    roomL = 4.5
    roomW = 3.5
    roomH = 2.7
    mFloor$ = "CarpetOnFelt"
    cFloor = 1.0
    mCeil$ = "AcousticCeilingTile"
    cCeil = 1.0
    mW1$ = "GypsumBoard"
    cW1 = 0.9
    mW2$ = "GypsumBoard"
    cW2 = 0.9
    mW3$ = "GlassWindow"
    cW3 = 0.3
    mW4$ = "CurtainLight"
    cW4 = 0.6
    audience_m2 = 1.5
    presetName$ = "Office"
elsif room_preset = 3
    roomL = 8.0
    roomW = 6.0
    roomH = 3.2
    mFloor$ = "Linoleum"
    cFloor = 1.0
    mCeil$ = "AcousticCeilingTile"
    cCeil = 1.0
    mW1$ = "GypsumBoard"
    cW1 = 1.0
    mW2$ = "GypsumBoard"
    cW2 = 1.0
    mW3$ = "GypsumBoard"
    cW3 = 1.0
    mW4$ = "GypsumBoard"
    cW4 = 1.0
    audience_m2 = 8.0
    presetName$ = "Classroom"
elsif room_preset = 4
    roomL = 7.0
    roomW = 5.0
    roomH = 3.0
    mFloor$ = "WoodFloor"
    cFloor = 1.0
    mCeil$ = "GypsumBoard"
    cCeil = 1.0
    mW1$ = "GypsumBoard"
    cW1 = 1.0
    mW2$ = "GypsumBoard"
    cW2 = 1.0
    mW3$ = "CurtainHeavy"
    cW3 = 0.5
    mW4$ = "MineralWool50mm"
    cW4 = 0.4
    audience_m2 = 0.0
    presetName$ = "LiveRoom"
else
    roomL = custom_length_m
    roomW = custom_width_m
    roomH = custom_height_m
    mFloor$ = materials$[floor_material]
    cFloor = 1.0
    mCeil$ = materials$[ceiling_material]
    cCeil = 1.0
    mW1$ = materials$[wall_material]
    cW1 = 1.0
    mW2$ = materials$[wall_material]
    cW2 = 1.0
    mW3$ = materials$[wall_material]
    cW3 = 1.0
    mW4$ = materials$[wall_material]
    cW4 = 1.0
    audience_m2 = audience_area_m2
    presetName$ = "Custom"
endif

# ==============================================================================
# 5) Geometry, material indices, wall description
# ==============================================================================

sfloor = roomL * roomW
sceiling = sfloor
sw1 = roomL * roomH
sw2 = roomL * roomH
sw3 = roomW * roomH
sw4 = roomW * roomH
stotal = sfloor + sceiling + sw1 + sw2 + sw3 + sw4
v = roomL * roomW * roomH

procedure findMaterialIndex: .mat$
    .result = 1
    for .jj from 1 to 20
        if materials$[.jj] = .mat$
            .result = .jj
        endif
    endfor
endproc

@findMaterialIndex: mFloor$
iFloor = findMaterialIndex.result
@findMaterialIndex: mCeil$
iCeil = findMaterialIndex.result
@findMaterialIndex: mW1$
iW1 = findMaterialIndex.result
@findMaterialIndex: mW2$
iW2 = findMaterialIndex.result
@findMaterialIndex: mW3$
iW3 = findMaterialIndex.result
@findMaterialIndex: mW4$
iW4 = findMaterialIndex.result

# Group the four walls into distinct material/coverage entries
wallMat$[1] = mW1$
wallMat$[2] = mW2$
wallMat$[3] = mW3$
wallMat$[4] = mW4$
wallCov[1] = cW1
wallCov[2] = cW2
wallCov[3] = cW3
wallCov[4] = cW4
nWallGroups = 0
for i from 1 to 4
    found = 0
    for j from 1 to nWallGroups
        if wgMat$[j] = wallMat$[i] and wgCov[j] = wallCov[i]
            wgCount[j] += 1
            found = 1
        endif
    endfor
    if found = 0
        nWallGroups += 1
        wgMat$[nWallGroups] = wallMat$[i]
        wgCov[nWallGroups] = wallCov[i]
        wgCount[nWallGroups] = 1
    endif
endfor

procedure coverageText: .c
    if .c < 0.999
        .s$ = " " + fixed$(.c * 100, 0) + "%"
    else
        .s$ = ""
    endif
endproc

wallsText$ = ""
for j from 1 to nWallGroups
    @coverageText: wgCov[j]
    entry$ = wgMat$[j] + coverageText.s$
    if wgCount[j] > 1
        entry$ = entry$ + " x" + string$(wgCount[j])
    endif
    if j > 1
        wallsText$ = wallsText$ + ", "
    endif
    wallsText$ = wallsText$ + entry$
endfor
@coverageText: cFloor
floorText$ = mFloor$ + coverageText.s$
@coverageText: cCeil
ceilText$ = mCeil$ + coverageText.s$

# ==============================================================================
# 6) RT60 per band (Eyring), then Decay Time Scale
# ==============================================================================

procedure bandAlpha: .band, .idx
    if .band = 1
        .a = alpha125[.idx]
    elsif .band = 2
        .a = alpha250[.idx]
    elsif .band = 3
        .a = alpha500[.idx]
    elsif .band = 4
        .a = alpha1000[.idx]
    elsif .band = 5
        .a = alpha2000[.idx]
    else
        .a = alpha4000[.idx]
    endif
endproc

procedure calculateRT60: .band
    @bandAlpha: .band, iFloor
    .aF = bandAlpha.a * cFloor
    @bandAlpha: .band, iCeil
    .aC = bandAlpha.a * cCeil
    @bandAlpha: .band, iW1
    .a1 = bandAlpha.a * cW1
    @bandAlpha: .band, iW2
    .a2 = bandAlpha.a * cW2
    @bandAlpha: .band, iW3
    .a3 = bandAlpha.a * cW3
    @bandAlpha: .band, iW4
    .a4 = bandAlpha.a * cW4
    @bandAlpha: .band, 11
    .aAud = bandAlpha.a * audience_m2

    .absArea = .aF * sfloor + .aC * sceiling + .a1 * sw1 + .a2 * sw2 + .a3 * sw3 + .a4 * sw4 + .aAud
    .alphaBar = .absArea / stotal
    if .alphaBar > 0.98
        .alphaBar = 0.98
    endif
    if .alphaBar < 0.000001
        .alphaBar = 0.000001
    endif

    # Eyring: RT60 = 0.161 * V / (-S * ln(1 - alphaBar))
    .rt60 = 0.161 * v / (stotal * (-ln(1 - .alphaBar)))
    .clamped = 0
    if .rt60 < 0.12
        .rt60 = 0.12
        .clamped = 1
    elsif .rt60 > 12.0
        .rt60 = 12.0
        .clamped = 1
    endif
    result_rt60 = .rt60
    result_alphaBar = .alphaBar
    result_clamped = .clamped
endproc

# Reproducibility: one seed governs every stochastic process below
# (tap placement and gains, late-field noise, spatial draws).
if random_seed > 0
    random_initializeWithSeedUnsafelyButPredictably (random_seed)
endif

# Random draws that every mode makes, in a fixed order, so that a given
# seed gives the same left channel whatever the spatial mode / width.
for b from 1 to 6
    dRaw[b] = randomUniform(-1, 1)
endfor
for k from 1 to nTaps
    pRaw[k] = randomUniform(-1, 1)
endfor

nModelClamped = 0
nScaleClamped = 0
for b from 1 to 6
    @calculateRT60: b
    t60m[b] = result_rt60
    alphaBar[b] = result_alphaBar
    nModelClamped += result_clamped
    t60s[b] = t60m[b] * decay_time_scale
    if t60s[b] < 0.03
        t60s[b] = 0.03
        nScaleClamped += 1
    elsif t60s[b] > 30
        t60s[b] = 30
        nScaleClamped += 1
    endif
    # Independent Spaces: symmetric per-band decay asymmetry (+/-15% x width)
    if spatial_mode = 3
        delta = 0.15 * width * dRaw[b]
    else
        delta = 0
    endif
    t60L[b] = t60s[b] * (1 + delta)
    t60R[b] = t60s[b] * (1 - delta)
endfor
meanAlphaMid = (alphaBar[3] + alphaBar[4]) / 2

# Note whether each band exists below Nyquist
for b from 1 to 6
    bandHi[b] = min(high[b], safeNyquistHz)
    if low[b] < safeNyquistHz and bandHi[b] > low[b]
        bandOK[b] = 1
    else
        bandOK[b] = 0
    endif
endfor

maxT = 0
minT = 1e9
for b from 1 to 6
    if bandOK[b]
        maxT = max(maxT, t60L[b], t60R[b])
        minT = min(minT, t60L[b], t60R[b])
    endif
endfor
if maxT = 0
    exitScript: "No octave band (125 Hz - 4 kHz) lies below the Nyquist frequency of this Sound (" + fixed$(nyquistHz, 0) + " Hz)."
endif

# ==============================================================================
# 7) IR duration, terminal fade, safety limits
# ==============================================================================

# Decay length: IR length factor x slowest band. At least 80 ms so the
# early-reflection window (pre-delay + 4..50 ms) always fits.
decay_length = max(maxT * iR_length_factor, 0.08)
ir_length = pre_delay + decay_length

# Level the slowest band still has at the end of the IR (envelope only)
residual_dB = -60 * (decay_length / maxT)
fadeFrac = 0.05 + 0.25 * max(0, min(1, (residual_dB + 90) / 60))
fadeLen = max(0.010, fadeFrac * decay_length)
fadeLen = min(fadeLen, 0.5 * decay_length)
fadeStart = ir_length - fadeLen

# Late-field onset ramp
rampDur = min(0.003, 0.25 * minT)

irSamples = ceiling(ir_length * fs)
convSamples = round(inputDur * fs) + irSamples
if ir_length > 120
    exitScript: "The impulse response would be " + fixed$(ir_length, 1) + " s long (limit 120 s). Lower Decay time scale or IR length factor."
endif
if convSamples * nOut > 1.5e8
    exitScript: "The convolution output would hold " + fixed$(convSamples * nOut / 1e6, 0) + " million samples (limit 150 million). Use a shorter input, a lower sample rate, or a shorter decay."
endif

# ==============================================================================
# 8) Info: model
# ==============================================================================

procedure fmtNum: .x, .d
    if .x = undefined
        .s$ = "n/a"
    else
        .xr = round(.x * 10 ^ .d) / 10 ^ .d
        if .xr = 0
            .s$ = "0"
            if .d > 0
                .s$ = "0."
                for .q from 1 to .d
                    .s$ = .s$ + "0"
                endfor
            endif
        else
            .s$ = fixed$(.xr, .d)
        endif
    endif
endproc

procedure padLeft: .s$, .w
    .out$ = .s$
    while length(.out$) < .w
        .out$ = " " + .out$
    endwhile
endproc

writeInfoLine: "=== Artificial Room Reverb v0.6.0 ==="
appendInfoLine: "Source: ", inputName$, " (", fixed$(inputDur, 2), " s, ", inputChannels, " ch, ", fs, " Hz)"
appendInfoLine: "Preset: ", presetName$
appendInfoLine: ""
appendInfoLine: "Room: ", fixed$(roomL, 1), " x ", fixed$(roomW, 1), " x ", fixed$(roomH, 1), " m   Volume ", fixed$(v, 1), " m3   Surface ", fixed$(stotal, 1), " m2"
appendInfoLine: "  Floor:   ", floorText$
appendInfoLine: "  Ceiling: ", ceilText$
appendInfoLine: "  Walls:   ", wallsText$
if audience_m2 > 0
    appendInfoLine: "  Audience: ", fixed$(audience_m2, 1), " m2 (absorption added, surface unchanged)"
endif
appendInfoLine: "  Mean absorption coefficient (500 Hz - 1 kHz): ", fixed$(meanAlphaMid, 3)
appendInfoLine: ""
appendInfoLine: "Decay time scale: x", fixed$(decay_time_scale, 3)
appendInfoLine: "IR: ", fixed$(ir_length, 3), " s (pre-delay ", fixed$(iR_predelay_ms, 1), " ms + ", fixed$(decay_length, 3), " s decay); terminal fade ", fixed$(fadeLen * 1000, 0), " ms"
appendInfoLine: "Building impulse response..."

# ==============================================================================
# 9) Build the synthetic IR
# ==============================================================================

pulse_dur = 0.0007
min_tap_spacing = 0.0035
max_attempts = 30

# Rejection-sampled tap placement (v0.3 logic), sorted, with gains.
# Results in ptN, ptT[], ptG[].
procedure placeTaps: .nReq
    ptN = 0
    for .k from 1 to .nReq
        .placed = 0
        .attempts = 0
        while .placed = 0 and .attempts < max_attempts
            .cand = pre_delay + randomUniform(0.004, 0.050)
            .ok = 1
            for .j from 1 to ptN
                if abs(.cand - ptT[.j]) < min_tap_spacing
                    .ok = 0
                endif
            endfor
            if .ok = 1
                ptN += 1
                ptT[ptN] = .cand
                .placed = 1
            endif
            .attempts += 1
        endwhile
    endfor
    for .a from 1 to ptN
        for .bb from .a + 1 to ptN
            if ptT[.bb] < ptT[.a]
                .tmp = ptT[.a]
                ptT[.a] = ptT[.bb]
                ptT[.bb] = .tmp
            endif
        endfor
    endfor
    for .k from 1 to ptN
        .gdb = iR_early_gain_dB - (.k - 1) * 2.5
        ptG[.k] = 10 ^ (.gdb / 20) * randomUniform(0.9, 1.1)
    endfor
endproc

procedure addTap: .id, .t0, .g
    selectObject: .id
    Formula (part): .t0, .t0 + pulse_dur, 1, 1,
        ... "self + " + string$(.g) + " * 0.5 * (1 - cos(2 * pi * (x - " + string$(.t0) + ") / " + string$(pulse_dur) + "))"
endproc

pre$ = string$(pre_delay)
ramp$ = string$(rampDur)
rampEnd$ = string$(pre_delay + rampDur)

# Late-field envelope: zero before the pre-delay, raised-cosine onset,
# exponential decay with tau = RT60 / ln(1000) (exact -60 dB at RT60).
procedure envExpr: .tau
    .s$ = "(if x < " + pre$ + " then 0 else (if x < " + rampEnd$ + " then 0.5 * (1 - cos(pi * (x - " + pre$ + ") / " + ramp$ + ")) else 1 fi) * exp(-(x - " + pre$ + ") / " + string$(.tau) + ") fi)"
endproc

# --- Early reflections, set A (the mono/left set) ---
@placeTaps: nTaps
nA = ptN
for k from 1 to nA
    tA[k] = ptT[k]
    gA[k] = ptG[k]
endfor
if nA < nTaps
    appendInfoLine: "  Note: placed ", nA, " of ", nTaps, " taps (", nTaps - nA, " skipped by the 3.5 ms spacing rule)."
endif

# --- Late field ---
lateGainLin = 10 ^ (late_reverb_gain_dB / 20)

Create Sound from formula: "room_late_L", 1, 0, ir_length, fs, "0"
lateL = selected("Sound")
if nIR = 2
    Create Sound from formula: "room_late_R", 1, 0, ir_length, fs, "0"
    lateR = selected("Sound")
endif

for b from 1 to 6
    tauL[b] = t60L[b] / ln(1000)
    tauR[b] = t60R[b] / ln(1000)
    if cen[b] >= 2000
        bandFac[b] = 10 ^ (-0.75 / 20)
    else
        bandFac[b] = 1
    endif
endfor

# Pass 1: first noise realisation N1 (the only one in Mono IR mode).
# The noise is band-filtered BEFORE the envelope is applied, so the zero-
# phase FFT filter cannot smear energy in front of the pre-delay.
for b from 1 to 6
    if bandOK[b]
        Create Sound from formula: "room_noise", 1, 0, ir_length, fs, "randomGauss(0, 1)"
        noiseSound = selected("Sound")
        Filter (pass Hann band): low[b], bandHi[b], 100
        filtered = selected("Sound")
        removeObject: noiseSound
        f$ = string$(filtered)

        coef = lateGainLin * bandFac[b] * cTh
        @envExpr: tauL[b]
        selectObject: lateL
        Formula: "self + " + string$(coef) + " * " + envExpr.s$ + " * object[" + f$ + ", 1, col]"
        if nIR = 2
            @envExpr: tauR[b]
            selectObject: lateR
            Formula: "self + " + string$(coef) + " * " + envExpr.s$ + " * object[" + f$ + ", 1, col]"
        endif
        removeObject: filtered
    endif
endfor

# Pass 2 (stereo modes, width > 0): independent realisation N2,
# added with +s to the left and -s to the right.
if nIR = 2 and sTh > 0
    for b from 1 to 6
        if bandOK[b]
            Create Sound from formula: "room_noise", 1, 0, ir_length, fs, "randomGauss(0, 1)"
            noiseSound = selected("Sound")
            Filter (pass Hann band): low[b], bandHi[b], 100
            filtered = selected("Sound")
            removeObject: noiseSound
            f$ = string$(filtered)

            coef = lateGainLin * bandFac[b] * sTh
            @envExpr: tauL[b]
            selectObject: lateL
            Formula: "self + " + string$(coef) + " * " + envExpr.s$ + " * object[" + f$ + ", 1, col]"
            @envExpr: tauR[b]
            selectObject: lateR
            Formula: "self - " + string$(coef) + " * " + envExpr.s$ + " * object[" + f$ + ", 1, col]"
            removeObject: filtered
        endif
    endfor
endif

# --- Early reflections per side ---
nB = 0
if spatial_mode = 3
    # Independent Spaces: a second, independently placed tap set B.
    # Right taps interpolate A -> B by width. Interpolating two sorted
    # sets that each respect the 3.5 ms spacing keeps that spacing.
    @placeTaps: nTaps
    nB = ptN
    for k from 1 to nB
        tB[k] = ptT[k]
        gB[k] = ptG[k]
    endfor
endif

Create Sound from formula: "room_early_L", 1, 0, ir_length, fs, "0"
earlyL = selected("Sound")
if nIR = 2
    Create Sound from formula: "room_early_R", 1, 0, ir_length, fs, "0"
    earlyR = selected("Sound")
endif

maxItdMs = 0
for k from 1 to nA
    if spatial_mode = 1
        @addTap: earlyL, tA[k], gA[k]
    elsif spatial_mode = 2
        # Stereo Room: equal-power pan p in [-w, w] (gL^2 + gR^2 = 2 g^2,
        # gL = gR = g at p = 0) and up to 0.6 ms x width of extra delay
        # on the far side.
        p = width * pRaw[k]
        gLk = gA[k] * sqrt(2) * cos((p + 1) * pi / 4)
        gRk = gA[k] * sqrt(2) * sin((p + 1) * pi / 4)
        dItd = 0.0006 * width
        tLk = tA[k] + dItd * max(0, p)
        tRk = tA[k] + dItd * max(0, -p)
        @addTap: earlyL, tLk, gLk
        @addTap: earlyR, tRk, gRk
        maxItdMs = max(maxItdMs, dItd * abs(p) * 1000)
    else
        @addTap: earlyL, tA[k], gA[k]
    endif
endfor

if spatial_mode = 3
    # Right set: interpolate the first min(nA, nB) taps; a left-over A tap
    # is kept only if it still respects the spacing rule (at width 0 every
    # tap passes, so R = L exactly).
    nRT = 0
    for k from 1 to min(nA, nB)
        nRT += 1
        rT[nRT] = (1 - width) * tA[k] + width * tB[k]
        rG[nRT] = (1 - width) * gA[k] + width * gB[k]
    endfor
    for k from nB + 1 to nA
        okTap = 1
        for j from 1 to nRT
            if abs(tA[k] - rT[j]) < min_tap_spacing
                okTap = 0
            endif
        endfor
        if okTap
            nRT += 1
            rT[nRT] = tA[k]
            rG[nRT] = gA[k]
        endif
    endfor
    for k from 1 to nRT
        tRk = rT[k]
        gRk = rG[k]
        @addTap: earlyR, tRk, gRk
    endfor
endif

# --- Terminal fade (applied per component, so the sum is faded too) ---
fadeExpr$ = "self * 0.5 * (1 + cos(pi * (x - " + string$(fadeStart) + ") / " + string$(fadeLen) + "))"
selectObject: earlyL
Formula (part): fadeStart, ir_length, 1, 1, fadeExpr$
selectObject: lateL
Formula (part): fadeStart, ir_length, 1, 1, fadeExpr$
if nIR = 2
    selectObject: earlyR
    Formula (part): fadeStart, ir_length, 1, 1, fadeExpr$
    selectObject: lateR
    Formula (part): fadeStart, ir_length, 1, 1, fadeExpr$
endif

# --- Sum and normalise with ONE factor (keeps early/late and L/R balance) ---
selectObject: earlyL
irL = Copy: "room_IR_L"
Formula: "self + object[" + string$(lateL) + ", 1, col]"
irPeak = Get absolute extremum: 0, 0, "None"
if nIR = 2
    selectObject: earlyR
    irR = Copy: "room_IR_R"
    Formula: "self + object[" + string$(lateR) + ", 1, col]"
    pk = Get absolute extremum: 0, 0, "None"
    irPeak = max(irPeak, pk)
endif
if irPeak > 0
    irGain = 0.6 / irPeak
else
    irGain = 1
    notes$ = notes$ + "  The impulse response is silent (all gains at minimum)." + newline$
endif
g$ = "self * " + string$(irGain)
selectObject: irL
Formula: g$
selectObject: earlyL
Formula: g$
selectObject: lateL
Formula: g$
if nIR = 2
    selectObject: irR
    Formula: g$
    selectObject: earlyR
    Formula: g$
    selectObject: lateR
    Formula: g$
endif

# Measured early/late energy (left side)
selectObject: earlyL
eEarly = Get energy: 0, ir_length
selectObject: lateL
eLate = Get energy: 0, ir_length
if eEarly > 0 and eLate > 0
    earlyLateDb = 10 * log10(eEarly / eLate)
else
    earlyLateDb = undefined
endif

# Analysis IR: mono, or a stereo object (Get energy then averages channels)
if nIR = 2
    selectObject: irL
    plusObject: irR
    irAna = Combine to stereo
    Rename: "IR_" + presetName$
else
    irAna = irL
endif

# ==============================================================================
# 10) Measure the generated IR: per-band T20 and decay map
# ==============================================================================

appendInfoLine: "Measuring the generated IR..."

nGrid = 120
nMap = 120
mapE## = zero## (6, nMap)
for b from 1 to 6
    measT20[b] = undefined
    if bandOK[b]
        selectObject: irAna
        Filter (pass Hann band): low[b], bandHi[b], (bandHi[b] - low[b]) / 2
        bandIR = selected("Sound")

        # Schroeder backward integral from the pre-delay to the IR end
        tS = pre_delay
        tE = ir_length
        eTot = Get energy: tS, tE
        found5 = 0
        found25 = 0
        t5 = undefined
        t25 = undefined
        prevT = tS
        prevDb = 0
        if eTot > 0
            for gi from 1 to nGrid - 1
                tg = tS + (tE - tS) * gi / nGrid
                eg = Get energy: tg, tE
                if eg > 0
                    dbg = 10 * log10(eg / eTot)
                else
                    dbg = -400
                endif
                if found5 = 0 and dbg <= -5
                    t5 = prevT + (tg - prevT) * (-5 - prevDb) / (dbg - prevDb)
                    found5 = 1
                endif
                if found25 = 0 and dbg <= -25
                    t25 = prevT + (tg - prevT) * (-25 - prevDb) / (dbg - prevDb)
                    found25 = 1
                endif
                prevT = tg
                prevDb = dbg
            endfor
        endif
        if found5 and found25
            measT20[b] = 3 * (t25 - t5)
        endif

        # Energy per time cell over the whole IR
        for c from 1 to nMap
            c0 = (c - 1) * ir_length / nMap
            c1 = c * ir_length / nMap
            eCell = Get energy: c0, c1
            mapE##[b, c] = eCell
        endfor
        removeObject: bandIR
    endif
endfor

procedure rhoWindow: .t1, .t2
    selectObject: midS
    .em = Get energy: .t1, .t2
    selectObject: sideS
    .es = Get energy: .t1, .t2
    selectObject: irL
    .el = Get energy: .t1, .t2
    selectObject: irR
    .er = Get energy: .t1, .t2
    if .el > 0 and .er > 0
        .rho = (.em - .es) / (4 * sqrt(.el * .er))
    else
        .rho = undefined
    endif
    if .em > 0 and .es > 0
        .smDb = 10 * log10(.es / .em)
    else
        .smDb = undefined
    endif
endproc

# Interchannel analysis (stereo modes): Pearson correlation from energies
# rho = (E[L+R] - E[L-R]) / (4 sqrt(E[L] E[R])), plus Side/Mid energy.
earlyRho = undefined
lateRho = undefined
lateSMdb = undefined
nWin = 40
if nIR = 2
    lStr$ = string$(irL)
    rStr$ = string$(irR)
    Create Sound from formula: "room_mid", 1, 0, ir_length, fs, "object[" + lStr$ + ", 1, col] + object[" + rStr$ + ", 1, col]"
    midS = selected("Sound")
    Create Sound from formula: "room_side", 1, 0, ir_length, fs, "object[" + lStr$ + ", 1, col] - object[" + rStr$ + ", 1, col]"
    sideS = selected("Sound")


    @rhoWindow: pre_delay, pre_delay + 0.055
    earlyRho = rhoWindow.rho
    @rhoWindow: pre_delay + 0.06, ir_length
    lateRho = rhoWindow.rho
    lateSMdb = rhoWindow.smDb
    for wi from 1 to nWin
        w1 = pre_delay + (ir_length - pre_delay) * (wi - 1) / nWin
        w2 = pre_delay + (ir_length - pre_delay) * wi / nWin
        @rhoWindow: w1, w2
        rhoCurve[wi] = rhoWindow.rho
        rhoT[wi] = (w1 + w2) / 2
    endfor
    removeObject: midS, sideS
endif

# ==============================================================================
# 11) Convolve and mix
# ==============================================================================

appendInfoLine: "Convolving..."

# Private zero-based copy of the input (convolution output starts at the
# sum of the operands' start times).
selectObject: inputID
inputWork = Copy: "room_input_work"
inputStart = Get start time
if inputStart <> 0
    Shift times by: -inputStart
endif

if spatial_mode = 1
    # One mono IR applied to every input channel
    selectObject: inputWork, irL
    Convolve: "sum", "zero"
    wetSound = selected("Sound")
else
    for k from 1 to nOut
        selectObject: inputWork
        chanS = Extract one channel: srcCh[k]
        if irSide[k] = 1
            selectObject: chanS, irL
        else
            selectObject: chanS, irR
        endif
        Convolve: "sum", "zero"
        part[k] = selected("Sound")
        removeObject: chanS
    endfor
    selectObject: part[1]
    for k from 2 to nOut
        plusObject: part[k]
    endfor
    wetSound = Combine to stereo
    for k from 1 to nOut
        removeObject: part[k]
    endfor
endif

selectObject: wetSound
convDur = Get total duration
if preserve_tail
    out_length = convDur
else
    out_length = min(inputDur, convDur)
endif
Extract part: 0, out_length, "rectangular", 1, "no"
wetTrimmed = selected("Sound")
removeObject: wetSound

# Wet gain on the whole output
selectObject: wetTrimmed
Formula: "self * " + string$(wet_level)

# Truncation: smooth terminal envelope on the wet component only
trFade = 0
if not preserve_tail
    trFade = min(max(0.02, 0.1 * maxT), 0.25 * out_length, 0.5)
    trStart = out_length - trFade
    Formula (part): trStart, out_length, 1, nOut,
        ... "self * 0.5 * (1 + cos(pi * (x - " + string$(trStart) + ") / " + string$(trFade) + "))"
endif

# Measured wet:dry energy over the input span (before mixing)
dryEnd = min(inputDur, out_length)
selectObject: wetTrimmed
wetE = Get energy: 0, dryEnd
selectObject: inputWork
inE = Get energy: 0, inputDur
dryE = dry_level ^ 2 * inE
if wetE > 0 and dryE > 0
    wetDryDb = 10 * log10(wetE / dryE)
else
    wetDryDb = undefined
endif

# Dry: added over the input span, per output channel, from its source
if dry_level > 0
    input_str$ = string$(inputWork)
    dry_str$ = string$(dry_level)
    for k from 1 to nOut
        selectObject: wetTrimmed
        Formula (part): 0, dryEnd, k, k,
            ... "self + object[" + input_str$ + ", " + string$(srcCh[k]) + ", col] * " + dry_str$
    endfor
endif

# Output level
selectObject: wetTrimmed
rawPeak = Get absolute extremum: 0, 0, "None"
outGainDb = 0
if output_level_mode = 1
    if rawPeak > 0
        Scale peak: 0.95
        outGainDb = 20 * log10(0.95 / rawPeak)
    endif
    levelModeName$ = "Peak normalization (0.95)"
elsif output_level_mode = 2
    levelModeName$ = "Preserve level"
    if rawPeak > 1
        notes$ = notes$ + "  Output peak " + fixed$(rawPeak, 3) + " exceeds 1.0 and will clip if saved to a fixed-point file." + newline$
    endif
else
    levelModeName$ = "Prevent clipping (0.99)"
    if rawPeak > 0.99
        Scale peak: 0.99
        outGainDb = 20 * log10(0.99 / rawPeak)
    endif
endif
outPeak = Get absolute extremum: 0, 0, "None"
Rename: inputName$ + "_room_" + presetName$
result = selected("Sound")
outDur = Get total duration
outChannels = Get number of channels

# ==============================================================================
# 12) Visualization
# ==============================================================================

# Select a panel and remember it; @vpr re-selects the remembered panel.
# Text: and Draw inner box leave Praat's drawing frame on the outer
# viewport, so every world-coordinate drawing call is preceded by @vpr.
procedure vp: .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    vpX1 = .x1
    vpX2 = .x2
    vpY1 = .y1
    vpY2 = .y2
    vpA1 = .a1
    vpA2 = .a2
    vpB1 = .b1
    vpB2 = .b2
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure vpr
    Select inner viewport: vpX1, vpX2, vpY1, vpY2
    Axes: vpA1, vpA2, vpB1, vpB2
endproc

procedure niceStep: .span, .n
    .raw = .span / .n
    .p = 10 ^ floor(log10(.raw))
    .m = .raw / .p
    if .m < 1.5
        .f = 1
    elsif .m < 3.5
        .f = 2
    elsif .m < 7.5
        .f = 5
    else
        .f = 10
    endif
    .s = .f * .p
endproc

procedure picText: .s$
    .out$ = replace$(.s$, "_", "\_ ", 0)
    .out$ = replace$(.out$, "%", "\% ", 0)
    .out$ = replace$(.out$, "#", "\# ", 0)
    .out$ = replace$(.out$, "^", "\^ ", 0)
endproc

# Absorption -> colour (reflective warm -> absorptive cool)
procedure alphaColour: .a
    .a = max(0, min(1, .a))
    .r = 0.80 + (0.22 - 0.80) * .a
    .g = 0.60 + (0.40 - 0.60) * .a
    .bl = 0.38 + (0.64 - 0.38) * .a
    .c$ = "{" + fixed$(.r, 2) + ", " + fixed$(.g, 2) + ", " + fixed$(.bl, 2) + "}"
endproc

procedure surfAlpha: .idx, .cov
    @bandAlpha: 3, .idx
    .a3 = bandAlpha.a
    @bandAlpha: 4, .idx
    .a = (.a3 + bandAlpha.a) / 2 * .cov
endproc

# Isometric projection (x along length, y along width, z up)
iso_c = cos(pi / 6)
procedure iso: .x, .y, .z
    .px = (.x - .y) * iso_c
    .py = (.x + .y) * 0.5 + .z
endproc

procedure isoLine: .x1, .y1, .z1, .x2, .y2, .z2
    @iso: .x1, .y1, .z1
    .ax = iso.px
    .ay = iso.py
    @iso: .x2, .y2, .z2
    Draw line: .ax, .ay, iso.px, iso.py
endproc

if draw_visualization
    # Colour semantics used throughout
    colEarly$ = "{0.85, 0.50, 0.20}"
    colLate$ = "{0.20, 0.45, 0.65}"
    colL$ = "{0.20, 0.30, 0.55}"
    colR$ = "{0.75, 0.32, 0.36}"
    colModel$ = "{0.55, 0.55, 0.55}"
    colInk$ = "{0.25, 0.25, 0.25}"
    colIn$ = "{0.60, 0.60, 0.60}"
    colOut$ = "{0.25, 0.42, 0.62}"
    shPre$ = "{0.92, 0.92, 0.92}"
    shEarly$ = "{0.99, 0.94, 0.88}"
    shFade$ = "{0.91, 0.95, 0.98}"

    canvasH = 8.55
    xL = 0.60
    xR = 7.70

    Erase all
    Solid line
    Line width: 1
    Colour: "Black"

    # ---------------------------------------------------------------
    # Title
    # ---------------------------------------------------------------
    @picText: inputName$
    nameTxt$ = picText.out$
    Font size: 13
    @vp: xL, xR, 0.08, 0.50, 0, 1, 0, 1
    Text: 0.5, "centre", 0.72, "half", "##Artificial Room v0.6.0##"
    Font size: 7
    @vp: xL, xR, 0.08, 0.50, 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.52}"
    subtitle$ = nameTxt$ + "   |   " + presetName$ + "   |   " + spatialName$[spatial_mode]
    if spatial_mode > 1
        subtitle$ = subtitle$ + " " + fixed$(stereo_width_percent, 0) + "\% "
    endif
    subtitle$ = subtitle$ + "   |   decay x" + fixed$(decay_time_scale, 2) + "   |   wet " + fixed$(wet_dry_percent, 0) + "\% "
    @vpr
    Text: 0.5, "centre", 0.18, "half", subtitle$
    Colour: "Black"

    # ---------------------------------------------------------------
    # A  Acoustic architecture (schematic, not a geometric model)
    # ---------------------------------------------------------------
    aY1 = 0.78
    aY2 = 2.28
    aX2 = 3.70
    dX1 = 0.68
    dX2 = 2.12
    dY1 = 0.86
    dY2 = 2.22

    # World extents of the projected box, padded, matched to viewport aspect
    wxMin = -roomW * iso_c
    wxMax = roomL * iso_c
    wyMin = 0
    wyMax = (roomL + roomW) * 0.5 + roomH
    padX = 0.16 * (wxMax - wxMin)
    padY = 0.12 * (wyMax - wyMin)
    wxMin -= padX
    wxMax += padX
    wyMin -= padY
    wyMax += padY
    vpRatio = (dX2 - dX1) / (dY2 - dY1)
    wRatio = (wxMax - wxMin) / (wyMax - wyMin)
    if wRatio > vpRatio
        newSpan = (wxMax - wxMin) / vpRatio
        midY = (wyMin + wyMax) / 2
        wyMin = midY - newSpan / 2
        wyMax = midY + newSpan / 2
    else
        newSpan = (wyMax - wyMin) * vpRatio
        midX = (wxMin + wxMax) / 2
        wxMin = midX - newSpan / 2
        wxMax = midX + newSpan / 2
    endif

    Font size: 6
    @vp: dX1, dX2, dY1, dY2, wxMin, wxMax, wyMin, wyMax
    Line width: 1
    nHatch = 16

    # Floor hatch (lines along the width)
    @surfAlpha: iFloor, cFloor
    @alphaColour: surfAlpha.a
    Colour: alphaColour.c$
    for i from 0 to nHatch
        hx = roomL * i / nHatch
        @isoLine: hx, 0, 0, hx, roomW, 0
    endfor
    # Back wall at y = W (wall 2): vertical hatch
    @surfAlpha: iW2, cW2
    @alphaColour: surfAlpha.a
    Colour: alphaColour.c$
    for i from 0 to nHatch
        hx = roomL * i / nHatch
        @isoLine: hx, roomW, 0, hx, roomW, roomH
    endfor
    # Back wall at x = L (wall 3): vertical hatch
    @surfAlpha: iW3, cW3
    @alphaColour: surfAlpha.a
    Colour: alphaColour.c$
    for i from 0 to nHatch
        hy = roomW * i / nHatch
        @isoLine: roomL, hy, 0, roomL, hy, roomH
    endfor

    # Audience patch on the floor
    if audience_m2 > 0
        aud = min(audience_m2, 0.8 * sfloor)
        audL = sqrt(aud * roomL / roomW)
        audW = aud / audL
        ax1 = (roomL - audL) / 2
        ax2 = ax1 + audL
        ay1 = (roomW - audW) / 2
        ay2 = ay1 + audW
        Colour: colInk$
        Dotted line
        @isoLine: ax1, ay1, 0, ax2, ay1, 0
        @isoLine: ax2, ay1, 0, ax2, ay2, 0
        @isoLine: ax2, ay2, 0, ax1, ay2, 0
        @isoLine: ax1, ay2, 0, ax1, ay1, 0
        Solid line
    endif

    # Edges: back and floor solid, ceiling dashed in its absorption colour,
    # cut-away front corner dotted
    Colour: colInk$
    Line width: 1.2
    @isoLine: 0, 0, 0, roomL, 0, 0
    @isoLine: 0, 0, 0, 0, roomW, 0
    @isoLine: roomL, 0, 0, roomL, roomW, 0
    @isoLine: 0, roomW, 0, roomL, roomW, 0
    @isoLine: roomL, roomW, 0, roomL, roomW, roomH
    @isoLine: roomL, 0, 0, roomL, 0, roomH
    @isoLine: 0, roomW, 0, 0, roomW, roomH
    @isoLine: 0, roomW, roomH, roomL, roomW, roomH
    @isoLine: roomL, 0, roomH, roomL, roomW, roomH
    @surfAlpha: iCeil, cCeil
    @alphaColour: surfAlpha.a
    Colour: alphaColour.c$
    Dashed line
    @isoLine: 0, 0, roomH, roomL, 0, roomH
    @isoLine: 0, 0, roomH, 0, roomW, roomH
    Colour: colInk$
    Dotted line
    Line width: 1
    @isoLine: 0, 0, 0, 0, 0, roomH
    Solid line

    # Dimension labels
    Font size: 6
    @vp: dX1, dX2, dY1, dY2, wxMin, wxMax, wyMin, wyMax
    Colour: colInk$
    @iso: roomL / 2, 0, 0
    @vpr
    Text: iso.px, "left", iso.py - 0.05 * (wyMax - wyMin), "half", "L " + fixed$(roomL, 1) + " m"
    @iso: 0, roomW / 2, 0
    @vpr
    Text: iso.px, "right", iso.py - 0.05 * (wyMax - wyMin), "half", "W " + fixed$(roomW, 1) + " m"
    @iso: roomL, 0, roomH / 2
    @vpr
    Text: iso.px + 0.02 * (wxMax - wxMin), "left", iso.py, "half", "H " + fixed$(roomH, 1) + " m"

    # Legend (text column)
    Font size: 6
    @vp: dX2 + 0.05, aX2 - 0.05, aY1 + 0.04, aY2 - 0.04, 0, 1, 0, 1
    lineH = 0.092
    ly = 0.95
    Colour: "Black"
    @vpr
    Text: 0, "left", ly, "half", "V " + fixed$(v, 0) + " m³    S " + fixed$(stotal, 0) + " m²"
    ly -= lineH
    @surfAlpha: iFloor, cFloor
    @alphaColour: surfAlpha.a
    @vpr
    Paint rectangle: alphaColour.c$, 0, 0.06, ly - 0.03, ly + 0.03
    Colour: colInk$
    @picText: floorText$
    @vpr
    Text: 0.09, "left", ly, "half", "floor  " + picText.out$
    ly -= lineH
    @surfAlpha: iCeil, cCeil
    @alphaColour: surfAlpha.a
    @vpr
    Paint rectangle: alphaColour.c$, 0, 0.06, ly - 0.03, ly + 0.03
    Colour: colInk$
    @picText: ceilText$
    @vpr
    Text: 0.09, "left", ly, "half", "ceiling  " + picText.out$
    ly -= lineH
    for j from 1 to nWallGroups
        idxW = 1
        for i from 1 to 4
            if wallMat$[i] = wgMat$[j] and wallCov[i] = wgCov[j]
                idxW = i
            endif
        endfor
        if idxW = 1
            wIdx = iW1
        elsif idxW = 2
            wIdx = iW2
        elsif idxW = 3
            wIdx = iW3
        else
            wIdx = iW4
        endif
        @surfAlpha: wIdx, wgCov[j]
        @alphaColour: surfAlpha.a
        @vpr
        Paint rectangle: alphaColour.c$, 0, 0.06, ly - 0.03, ly + 0.03
        @coverageText: wgCov[j]
        wtxt$ = wgMat$[j] + replace$(coverageText.s$, "%", "\% ", 0)
        if wgCount[j] > 1
            wtxt$ = wtxt$ + " ×" + string$(wgCount[j])
        endif
        Colour: colInk$
        if j = 1
            @vpr
            Text: 0.09, "left", ly, "half", "walls  " + wtxt$
        else
            @vpr
            Text: 0.09, "left", ly, "half", "           " + wtxt$
        endif
        ly -= lineH
    endfor
    if audience_m2 > 0
        @vpr
        Text: 0.09, "left", ly, "half", "audience  " + fixed$(audience_m2, 1) + " m² (dotted)"
        ly -= lineH
    endif
    @vpr
    Text: 0, "left", ly, "half", "mean α 500–1k  " + fixed$(meanAlphaMid, 2)
    # absorption colour key
    for i from 0 to 9
        @alphaColour: i / 9
        @vpr
        Paint rectangle: alphaColour.c$, 0.02 + i * 0.06, 0.08 + i * 0.06, 0.02, 0.08
    endfor
    Font size: 6
    @vp: dX2 + 0.05, aX2 - 0.05, aY1 + 0.04, aY2 - 0.04, 0, 1, 0, 1
    Colour: colInk$
    @vpr
    Text: 0.64, "left", 0.05, "half", "α 0 → 1"

    Font size: 7
    @vp: xL, aX2, aY1, aY2, 0, 1, 0, 1
    Colour: "Black"
    @vpr
    Text top: "no", "##A##  Acoustic architecture (schematic)"
    @vp: xL, aX2, aY1, aY2, 0, 1, 0, 1
    Draw inner box

    # ---------------------------------------------------------------
    # B  Spectral decay profile
    # ---------------------------------------------------------------
    bX1 = 4.35
    bYmax = 0
    for b from 1 to 6
        bYmax = max(bYmax, t60m[b], t60L[b], t60R[b])
        if measT20[b] <> undefined
            bYmax = max(bYmax, measT20[b])
        endif
    endfor
    bYmax = bYmax * 1.45
    @niceStep: bYmax, 4
    bStep = niceStep.s

    Font size: 6
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Paint rectangle: "{0.97, 0.97, 0.97}", 0.5, 6.5, 0, bYmax
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    showModel = abs(decay_time_scale - 1) > 1e-6 or nScaleClamped > 0
    # model (grey, dashed) when it differs from the target
    if showModel
        Colour: colModel$
        Dashed line
        Line width: 1
        for b from 1 to 5
            @vpr
            Draw line: b, t60m[b], b + 1, t60m[b + 1]
        endfor
        Solid line
        for b from 1 to 6
            @vpr
            Draw circle (mm): b, t60m[b], 1.4
        endfor
    endif
    # Independent Spaces: L/R target range
    if spatial_mode = 3
        Colour: colLate$
        Line width: 1
        for b from 1 to 6
            @vpr
            Draw line: b, t60R[b], b, t60L[b]
        endfor
    endif
    # target
    Colour: colLate$
    Line width: 1.5
    for b from 1 to 5
        @vpr
        Draw line: b, t60s[b], b + 1, t60s[b + 1]
    endfor
    Line width: 1
    for b from 1 to 6
        @vpr
        Paint circle (mm): colLate$, b, t60s[b], 1.6
    endfor
    # measured T20 (dark bars)
    Colour: "{0.10, 0.10, 0.10}"
    Line width: 2
    for b from 1 to 6
        if measT20[b] <> undefined
            @vpr
            Draw line: b - 0.2, measT20[b], b + 0.2, measT20[b]
        endif
    endfor
    Line width: 1

    # Spectral character from the targets
    bassRatio = (t60s[1] + t60s[2]) / (t60s[3] + t60s[4])
    trebleRatio = (t60s[5] + t60s[6]) / (t60s[3] + t60s[4])
    if trebleRatio < 0.9
        character$ = "darkens as it decays"
    elsif trebleRatio > 1.1
        character$ = "brightens as it decays"
    else
        character$ = "spectrally balanced decay"
    endif

    Font size: 6
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Colour: colLate$
    @vpr
    Text: 4.15, "left", bYmax * 0.93, "half", "• target RT60"
    Colour: "{0.10, 0.10, 0.10}"
    @vpr
    Text: 4.15, "left", bYmax * 0.84, "half", "– measured T20"
    if showModel
        Colour: colModel$
        @vpr
        Text: 4.15, "left", bYmax * 0.75, "half", "○ Eyring model"
    endif
    Colour: colInk$
    @vpr
    Text: 0.6, "left", bYmax * 0.93, "half", "bass ratio " + fixed$(bassRatio, 2) + "   treble ratio " + fixed$(trebleRatio, 2)
    @vpr
    Text: 0.6, "left", bYmax * 0.84, "half", character$

    Font size: 6
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Colour: "Black"
    @vpr
    Draw inner box
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Marks left every: 1, bStep, "yes", "yes", "no"
    for b from 1 to 6
        @vpr
        One mark bottom: b, "no", "yes", "no", bandLabels$[b]
    endfor
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Text left: "yes", "RT60 (s)"
    Font size: 7
    @vp: bX1, xR, aY1, aY2, 0.5, 6.5, 0, bYmax
    Text top: "no", "##B##  Spectral decay profile (octave bands, Hz)"

    # ---------------------------------------------------------------
    # C  Temporal architecture: onset zoom (C1) + energy envelope (C2)
    # ---------------------------------------------------------------
    cY1 = 2.95
    cY2 = 4.05
    c1X2 = 2.95
    c2X1 = 3.70
    zoomEnd = min(ir_length, pre_delay + 0.075)

    # common amplitude range for the onset view
    selectObject: irL
    zA = Get absolute extremum: 0, zoomEnd, "None"
    if nIR = 2
        selectObject: irR
        zB = Get absolute extremum: 0, zoomEnd, "None"
        zA = max(zA, zB)
    endif
    if zA <= 0
        zA = 1
    endif
    zA = zA * 1.1

    for side from 1 to nIR
        if nIR = 1
            ty1 = cY1
            ty2 = cY2
        elsif side = 1
            ty1 = cY1
            ty2 = (cY1 + cY2) / 2
        else
            ty1 = (cY1 + cY2) / 2
            ty2 = cY2
        endif
        Font size: 6
        @vp: xL, c1X2, ty1, ty2, 0, zoomEnd, -zA, zA
        if pre_delay > 0
            @vpr
            Paint rectangle: shPre$, 0, min(pre_delay, zoomEnd), -zA, zA
        endif
        if side = 1
            lateObj = lateL
            earlyObj = earlyL
        else
            lateObj = lateR
            earlyObj = earlyR
        endif
        selectObject: lateObj
        Colour: colLate$
        Draw: 0, zoomEnd, -zA, zA, "no", "Curve"
        selectObject: earlyObj
        Colour: colEarly$
        Draw: 0, zoomEnd, -zA, zA, "no", "Curve"
        if nIR = 2
            Font size: 6
            @vp: xL, c1X2, ty1, ty2, 0, zoomEnd, -zA, zA
            if side = 1
                Colour: colL$
                @vpr
                Text: zoomEnd * 0.98, "right", zA * 0.7, "half", "L"
            else
                Colour: colR$
                @vpr
                Text: zoomEnd * 0.98, "right", zA * 0.7, "half", "R"
            endif
        endif
    endfor
    Font size: 6
    @vp: xL, c1X2, cY1, cY2, 0, zoomEnd, 0, 1
    Colour: colInk$
    if pre_delay > 0
        @vpr
        Text: pre_delay + zoomEnd * 0.01, "left", 0.92, "half", "pre-delay " + fixed$(iR_predelay_ms, 0) + " ms"
    endif
    Colour: colEarly$
    @vpr
    Text: zoomEnd * 0.99, "right", 0.08, "half", "early"
    Colour: colLate$
    @vpr
    Text: zoomEnd * 0.82, "right", 0.08, "half", "late"
    Font size: 6
    @vp: xL, c1X2, cY1, cY2, 0, zoomEnd, 0, 1
    Colour: "Black"
    @vpr
    Draw inner box
    @niceStep: zoomEnd * 1000, 4
    @vp: xL, c1X2, cY1, cY2, 0, zoomEnd, 0, 1
    Marks bottom every: 0.001, niceStep.s, "yes", "yes", "no"
    @vp: xL, c1X2, cY1, cY2, 0, zoomEnd, 0, 1
    Text bottom: "yes", "Time (ms)"
    Font size: 7
    @vp: xL, c1X2, cY1, cY2, 0, zoomEnd, 0, 1
    Text top: "no", "##C##  Onset (early / late components)"

    # C2: broadband energy envelope in dB over the whole IR
    nEnv = 160
    envE## = zero## (2, nEnv)
    envMax = 0
    for side from 1 to nIR
        if side = 1
            selectObject: irL
        else
            selectObject: irR
        endif
        for c from 1 to nEnv
            c0 = (c - 1) * ir_length / nEnv
            c1 = c * ir_length / nEnv
            ee = Get energy: c0, c1
            envE##[side, c] = ee
            envMax = max(envMax, ee)
        endfor
    endfor
    dbFloor = -90
    Font size: 6
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    if pre_delay > 0
        @vpr
        Paint rectangle: shPre$, 0, pre_delay, dbFloor, 10
    endif
    @vpr
    Paint rectangle: shEarly$, pre_delay, min(pre_delay + 0.055, fadeStart), dbFloor, 10
    @vpr
    Paint rectangle: shFade$, fadeStart, ir_length, dbFloor, 10
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Colour: "{0.75, 0.75, 0.75}"
    Dotted line
    @vpr
    Draw line: 0, -60, ir_length, -60
    Solid line
    if envMax > 0
        Line width: 1.2
        for side from 1 to nIR
            if nIR = 1
                Colour: colInk$
            elsif side = 1
                Colour: colL$
            else
                Colour: colR$
            endif
            for c from 1 to nEnv - 1
                ea = envE##[side, c]
                eb = envE##[side, c + 1]
                if ea > 0
                    da = max(dbFloor, 10 * log10(ea / envMax))
                else
                    da = dbFloor
                endif
                if eb > 0
                    db = max(dbFloor, 10 * log10(eb / envMax))
                else
                    db = dbFloor
                endif
                xa = (c - 0.5) * ir_length / nEnv
                xb = (c + 0.5) * ir_length / nEnv
                @vpr
                Draw line: xa, da, xb, db
            endfor
        endfor
        Line width: 1
    endif
    Font size: 6
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Colour: colInk$
    minLab = 0.07 * ir_length
    if pre_delay > minLab
        @vpr
        Text: pre_delay / 2, "centre", 5, "half", "pre"
    endif
    if 0.055 > minLab
        @vpr
        Text: pre_delay + 0.0275, "centre", 5, "half", "early"
    endif
    @vpr
    Text: (pre_delay + 0.055 + fadeStart) / 2, "centre", 5, "half", "late field"
    if fadeLen > minLab
        @vpr
        Text: (fadeStart + ir_length) / 2, "centre", 5, "half", "terminal fade"
    endif
    if nIR = 2
        Colour: colL$
        @vpr
        Text: ir_length * 0.98, "right", -20, "half", "L"
        Colour: colR$
        @vpr
        Text: ir_length * 0.98, "right", -32, "half", "R"
    endif
    Font size: 6
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Colour: "Black"
    @vpr
    Draw inner box
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Marks left every: 1, 30, "yes", "yes", "no"
    @niceStep: ir_length, 5
    irStep = niceStep.s
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Marks bottom every: 1, irStep, "yes", "yes", "no"
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Text bottom: "yes", "Time (s)"
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Text left: "yes", "dB"
    Font size: 7
    @vp: c2X1, xR, cY1, cY2, 0, ir_length, dbFloor, 10
    Text top: "no", "Energy envelope of the generated IR  (" + fixed$(ir_length, 2) + " s)"

    # ---------------------------------------------------------------
    # D  Octave-band decay map (from the generated IR)
    # ---------------------------------------------------------------
    dY1v = 4.72
    dY2v = 5.82
    if nIR = 2
        dX2v = 4.60
    else
        dX2v = xR
    endif
    nLev = 20
    Font size: 6
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Paint rectangle: "{0.97, 0.97, 0.96}", 0, ir_length, 0, 6
    for b from 1 to 6
        if bandOK[b]
            bmax = 0
            for c from 1 to nMap
                bmax = max(bmax, mapE##[b, c])
            endfor
            if bmax > 0
                runStart = 1
                ec = mapE##[b, 1]
                if ec > 0
                    lev = round(nLev * max(0, min(1, (10 * log10(ec / bmax) + 60) / 60)))
                else
                    lev = 0
                endif
                prevLev = lev
                for c from 2 to nMap + 1
                    if c <= nMap
                        ec = mapE##[b, c]
                        if ec > 0
                            lev = round(nLev * max(0, min(1, (10 * log10(ec / bmax) + 60) / 60)))
                        else
                            lev = 0
                        endif
                    else
                        lev = -1
                    endif
                    if lev <> prevLev
                        if prevLev > 0
                            u = prevLev / nLev
                            cr = 0.97 + (0.10 - 0.97) * u
                            cg = 0.97 + (0.22 - 0.97) * u
                            cb = 0.96 + (0.40 - 0.96) * u
                            mapCol$ = "{" + fixed$(cr, 2) + ", " + fixed$(cg, 2) + ", " + fixed$(cb, 2) + "}"
                            @vpr
                            Paint rectangle: mapCol$, (runStart - 1) * ir_length / nMap, (c - 1) * ir_length / nMap, b - 1, b
                        endif
                        runStart = c
                        prevLev = lev
                    endif
                endfor
            endif
        endif
    endfor
    # target RT60 ticks (time where the model expects -60 dB)
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Colour: colEarly$
    Line width: 2
    for b from 1 to 6
        if bandOK[b]
            tt = pre_delay + t60s[b]
            if tt < ir_length
                @vpr
                Draw line: tt, b - 0.85, tt, b - 0.15
            endif
        endif
    endfor
    Line width: 1
    Font size: 6
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Colour: "Black"
    @vpr
    Draw inner box
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    for b from 1 to 6
        @vpr
        One mark left: b - 0.5, "no", "yes", "no", bandLabels$[b]
    endfor
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Marks bottom every: 1, irStep, "yes", "yes", "no"
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Text bottom: "yes", "Time (s)"
    Font size: 7
    @vp: xL, dX2v, dY1v, dY2v, 0, ir_length, 0, 6
    Text top: "no", "##D##  Octave-band decay (60 dB per band, | = target RT60)"

    # ---------------------------------------------------------------
    # E  Interchannel correlation (stereo modes only)
    # ---------------------------------------------------------------
    if nIR = 2
        eX1 = 5.25
        Font size: 6
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, ir_length, -1, 1
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Colour: "{0.70, 0.70, 0.70}"
        Dotted line
        @vpr
        Draw line: 0, 0, ir_length, 0
        Colour: colModel$
        Dashed line
        @vpr
        Draw line: pre_delay + 0.06, rhoLate, ir_length, rhoLate
        Solid line
        Colour: colInk$
        Line width: 1.2
        for wi from 1 to nWin - 1
            ra = rhoCurve[wi]
            rb = rhoCurve[wi + 1]
            if ra <> undefined and rb <> undefined
                @vpr
                Draw line: rhoT[wi], max(-1, min(1, ra)), rhoT[wi + 1], max(-1, min(1, rb))
            endif
        endfor
        Line width: 1
        Font size: 6
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Colour: colInk$
        @fmtNum: earlyRho, 2
        eTxt$ = "early ρ " + fmtNum.s$
        @fmtNum: lateRho, 2
        eTxt$ = eTxt$ + "   late ρ " + fmtNum.s$
        @fmtNum: lateSMdb, 1
        eTxt$ = eTxt$ + "   S/M " + fmtNum.s$ + " dB"
        @vpr
        Text: ir_length * 0.03, "left", -0.82, "half", eTxt$
        Colour: colModel$
        @vpr
        Text: ir_length * 0.97, "right", rhoLate + 0.12 - 0.3 * (rhoLate > 0.75), "half", "target " + fixed$(rhoLate, 2)
        Font size: 6
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Colour: "Black"
        @vpr
        Draw inner box
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Marks left every: 1, 1, "yes", "yes", "no"
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Marks bottom every: 1, irStep, "yes", "yes", "no"
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Text bottom: "yes", "Time (s)"
        Font size: 7
        @vp: eX1, xR, dY1v, dY2v, 0, ir_length, -1, 1
        Text top: "no", "##E##  Interchannel correlation (L, R)"
    endif

    # ---------------------------------------------------------------
    # F  Input -> output, common amplitude scale and time axis
    # ---------------------------------------------------------------
    fY1 = 6.50
    fYm = 6.95
    fY2 = 7.40
    selectObject: inputWork
    inPk = Get absolute extremum: 0, 0, "None"
    selectObject: result
    resPk = Get absolute extremum: 0, 0, "None"
    fA = max(inPk, resPk)
    if fA <= 0
        fA = 1
    endif
    inX2 = xL + (xR - xL) * min(1, inputDur / outDur)

    Font size: 6
    @vp: xL, xR, fY1, fYm, 0, 1, 0, 1
    Paint rectangle: "{0.98, 0.98, 0.98}", 0, 1, 0, 1
    @vp: xL, inX2, fY1, fYm, 0, inputDur, -fA, fA
    selectObject: inputWork
    Colour: colIn$
    Draw: 0, inputDur, -fA, fA, "no", "Curve"
    @vp: xL, xR, fYm, fY2, 0, outDur, -fA, fA
    selectObject: result
    Colour: colOut$
    Draw: 0, outDur, -fA, fA, "no", "Curve"
    Font size: 6
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Colour: colInk$
    Dashed line
    @vpr
    Draw line: inputDur, 0, inputDur, 1
    Solid line
    @vpr
    Text: outDur * 0.005, "left", 0.92, "half", "input"
    @vpr
    Text: outDur * 0.005, "left", 0.42, "half", "output"
    if preserve_tail and outDur > inputDur
        @vpr
        Text: inputDur + outDur * 0.005, "left", 0.42, "half", "tail +" + fixed$(outDur - inputDur, 2) + " s"
    endif
    Font size: 6
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Colour: "Black"
    @vpr
    Draw inner box
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Colour: "{0.80, 0.80, 0.80}"
    @vpr
    Draw line: 0, 0.5, outDur, 0.5
    Colour: "Black"
    @niceStep: outDur, 6
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Marks bottom every: 1, niceStep.s, "yes", "yes", "no"
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Text bottom: "yes", "Time (s)"
    Font size: 7
    @vp: xL, xR, fY1, fY2, 0, outDur, 0, 1
    Text top: "no", "##F##  Input → output (common amplitude scale, peak " + fixed$(fA, 2) + ")"

    # ---------------------------------------------------------------
    # Summary
    # ---------------------------------------------------------------
    sY1 = 7.95
    sY2 = 8.45
    Font size: 6
    @vp: xL, xR, sY1, sY2, 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    @vp: xL, xR, sY1, sY2, 0, 1, 0, 1
    Font size: 7
    @vp: xL, xR, sY1, sY2, 0, 1, 0, 1
    Colour: "Black"
    @vpr
    Text: 0.01, "left", 0.78, "half", "##Summary##"
    Font size: 6
    @vp: xL, xR, sY1, sY2, 0, 1, 0, 1
    Colour: "{0.30, 0.30, 0.30}"
    s1$ = "Early " + fixed$(iR_early_gain_dB, 1) + " dB (" + string$(nA) + "/" + string$(nTaps) + " taps)   Late " + fixed$(late_reverb_gain_dB, 1) + " dB   "
    @fmtNum: earlyLateDb, 1
    s1$ = s1$ + "measured early:late " + fmtNum.s$ + " dB   |   IR length factor " + fixed$(iR_length_factor, 1)
    if random_seed > 0
        s1$ = s1$ + "   |   seed " + string$(random_seed)
    else
        s1$ = s1$ + "   |   seed: new realization"
    endif
    @vpr
    Text: 0.01, "left", 0.47, "half", s1$
    @fmtNum: wetDryDb, 1
    s2$ = "Wet/Dry " + fixed$(wet_dry_percent, 0) + "\%  coefficient   measured wet:dry " + fmtNum.s$ + " dB over input   |   " + levelModeName$ + "   |   "
    if preserve_tail
        s2$ = s2$ + "tail preserved"
    else
        s2$ = s2$ + "truncated, wet fade " + fixed$(trFade * 1000, 0) + " ms"
    endif
    s2$ = s2$ + "   |   " + string$(inputChannels) + " ch in → " + string$(outChannels) + " ch out"
    @vpr
    Text: 0.01, "left", 0.18, "half", s2$
    Font size: 6
    @vp: xL, xR, sY1, sY2, 0, 1, 0, 1
    Colour: "Black"
    @vpr
    Draw inner box

    # Restore the full canvas (so Save/Copy exports the whole figure)
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line
    Select outer viewport: 0, 8, 0, canvasH
endif

# ==============================================================================
# 13) Info: results
# ==============================================================================

appendInfoLine: ""
appendInfoLine: "Octave-band decay (s):  model = Eyring (clamped 0.12-12 s),"
appendInfoLine: "  target = model x decay scale, measured = T20 of the generated IR"
appendInfoLine: "  (one noise realisation: short low-band decays scatter by up to ~20% between seeds)"
appendInfoLine: "  band     model   target   measured"
for b from 1 to 6
    bandTxt$ = bandLabels$[b] + " Hz"
    @padLeft: bandTxt$, 7
    row$ = padLeft.out$
    @fmtNum: t60m[b], 3
    @padLeft: fmtNum.s$, 8
    row$ = row$ + padLeft.out$
    @fmtNum: t60s[b], 3
    @padLeft: fmtNum.s$, 9
    row$ = row$ + padLeft.out$
    if bandOK[b]
        @fmtNum: measT20[b], 3
    else
        fmtNum.s$ = "above Nyquist"
    endif
    @padLeft: fmtNum.s$, 11
    row$ = row$ + padLeft.out$
    if spatial_mode = 3
        row$ = row$ + "   (L " + fixed$(t60L[b], 3) + " / R " + fixed$(t60R[b], 3) + ")"
    endif
    appendInfoLine: row$
endfor
if nModelClamped > 0
    appendInfoLine: "  ", nModelClamped, " model band(s) clamped to the 0.12-12 s model range."
endif
if nScaleClamped > 0
    appendInfoLine: "  ", nScaleClamped, " scaled target(s) limited to the 0.03-30 s safety range."
endif
if eLate > 0 and eEarly > 0 and eLate < eEarly / 10
    appendInfoLine: "  Late field is >10 dB below the early taps: measured T20 then mostly reflects the taps, not the decay."
endif
appendInfoLine: ""
appendInfoLine: "Early taps: ", nA, "/", nTaps, " at ", fixed$(iR_early_gain_dB, 1), " dB;  late gain ", fixed$(late_reverb_gain_dB, 1), " dB"
@fmtNum: earlyLateDb, 1
appendInfoLine: "  Measured early:late energy ", fmtNum.s$, " dB (left IR)"
appendInfoLine: "Spatial mode: ", spatialName$[spatial_mode]
if spatial_mode = 1
    appendInfoLine: "  Stereo width inactive (Mono IR). One IR applied to each of ", inputChannels, " channel(s)."
else
    appendInfoLine: "  Width ", fixed$(stereo_width_percent, 0), "% -> late-field target correlation ", fixed$(rhoLate, 2)
    @fmtNum: earlyRho, 2
    e1$ = fmtNum.s$
    @fmtNum: lateRho, 2
    e2$ = fmtNum.s$
    @fmtNum: lateSMdb, 1
    appendInfoLine: "  Measured correlation: early ", e1$, ", late ", e2$, ";  late Side/Mid energy ", fmtNum.s$, " dB"
    if spatial_mode = 2
        appendInfoLine: "  Early taps: equal-power panned, far-side delay up to ", fixed$(maxItdMs, 2), " ms"
    else
        appendInfoLine: "  Early taps: right set interpolated toward an independent set by width; band RT60 asymmetry up to +/-", fixed$(15 * width, 1), "%"
    endif
    if inputChannels = 1
        appendInfoLine: "  Mono input -> stereo output (dry duplicated to both channels)."
    elsif inputChannels = 2
        appendInfoLine: "  Stereo input: L convolved with IR_L, R with IR_R; dry channels unchanged."
    else
        appendInfoLine: "  ", inputChannels, "-channel input: odd channels use IR_L, even channels IR_R; all channels kept."
    endif
endif
appendInfoLine: ""
appendInfoLine: "Wet/Dry: ", fixed$(wet_dry_percent, 0), "% (a linear mixing coefficient, not a perceptual or energy ratio)"
@fmtNum: wetDryDb, 1
appendInfoLine: "  Measured wet:dry energy over the input span: ", fmtNum.s$, " dB"
if preserve_tail
    appendInfoLine: "Tail: preserved (output ", fixed$(outDur, 3), " s)"
else
    appendInfoLine: "Tail: truncated to input length; wet faded over the last ", fixed$(trFade * 1000, 0), " ms"
endif
appendInfoLine: "Output level: ", levelModeName$, "; peak before ", fixed$(rawPeak, 3), ", after ", fixed$(outPeak, 3), " (", fixed$(outGainDb, 2), " dB)"
if random_seed > 0
    appendInfoLine: "Random seed: ", random_seed, " (reproducible)"
else
    appendInfoLine: "Random seed: 0 (new realization)"
endif
if notes$ <> ""
    appendInfoLine: ""
    appendInfoLine: "Notes:"
    appendInfo: notes$
endif

# ==============================================================================
# 14) Cleanup
# ==============================================================================

removeObject: earlyL, lateL, inputWork
if nIR = 2
    removeObject: earlyR, lateR
endif
if keep_IR
    if nIR = 2
        removeObject: irL, irR
        keptIR = irAna
    else
        selectObject: irL
        Rename: "IR_" + presetName$
        keptIR = irL
    endif
else
    if nIR = 2
        removeObject: irL, irR, irAna
    else
        removeObject: irL
    endif
endif

if random_seed > 0
    random_initializeSafelyAndUnpredictably ()
endif

selectObject: result
appendInfoLine: ""
appendInfoLine: "=== Done ==="
appendInfoLine: "Created: ", selected$("Sound")
if keep_IR
    appendInfoLine: "IR kept: IR_", presetName$
endif

if play_result
    Play
endif
selectObject: result
