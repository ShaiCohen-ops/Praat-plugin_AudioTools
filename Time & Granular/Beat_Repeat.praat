# ============================================================
# Praat AudioTools - Beat_Repeat.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.5.1 (2027)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Beat Repeat effect - extracts a rhythmically-aligned segment
#   and repeats it with optional amplitude decay. Classic DJ/
#   production tool for stutters, fills, and glitch effects.
#
# v0.5.1 Recursive random presets (Random_preset_iterations = N > 0)
#   S1 = Preset1 (S0), S2 = Preset2 (S1) ... SN = PresetN (SN-1).
#   The named presets are shuffled once; every iteration takes the first
#   unused one that can work on the current Sound, so none is used twice.
#   Before each iteration the values of the form and of the Advanced
#   dialog are restored, then the preset changes only what it always
#   changes. Beats, silence and region are analysed anew in every
#   iteration, on the Sound that iteration receives.
#   The Preset menu plays no part when N > 0.
#
# v0.5 terms and laws
#   Num_repeats (N) = TOTAL consecutive presentations of the unit,
#   in every placement (the convention of all earlier versions).
#   Placement:
#     Replace       the region is replaced by N presentations. Region =
#                   the unit itself, or the whole beat range in range mode.
#     Insert        the source stays complete; N-1 copies are inserted
#                   right after the unit.            A B C D D D E F G
#     Repeat entire range   unit = all of Beat_range_start..end; the
#                   source stays complete, N-1 copies inserted after it.
#   Articulated repetitions, k = 1..K: the presentations that the
#   script itself writes. K = N in Replace, K = N-1 in the other two,
#   where the original presentation is left untouched.
#   Gain of repetition k, constant inside it; d = Dynamic depth,
#   x = (k-1)/(K-1), v = |2x-1|, m = 0 (K odd) or 1/(K-1) (K even):
#     Constant            1
#     Exponential decay   1 - d (1 - decay^(k-1));  d = 1: decay^(k-1)
#     Linear decay        1 - d x
#     Crescendo           1 - d (1 - x)
#     Dynamic arch        1 - d (v - m)/(1 - m)     (1 in the middle)
#     Inverted arch       1 - d (1 - v)/(1 - m)     (1 - d in the middle)
#     Alternating         1 for odd k, 1 - d for even k
#     Periodic accents    1 for k = 1, 1+P, 1+2P ...; 1 - d otherwise
#   K = 1 always gives 1 (and K = 2 for both arches). No gain exceeds 1.
#   Position of repetition k: p = centre + extent * s, limited to -1..1:
#     Fixed 0 | Ping-pong -1, +1, ... | Left to right -1 + 2x |
#     Right to left 1 - 2x | Departure and return: 0, out, 0 (towards
#     the side with more room) | Convergence: alternating sides,
#     distance 1 - x | Divergence: alternating sides, distance x
#   Pan law (constant power, 1 at the centre): L = sqrt2 cos(a),
#   R = sqrt2 sin(a), a = (p+1) pi/4, so a centred repetition has the
#   level of the surrounding source and a hard one is +3 dB in one channel.
#   Channels: mono + spatial -> stereo output, the surrounding source
#   identical in both channels. Stereo -> balance: the gains act on the
#   two channels, which are never mixed; this changes the stereo image,
#   and a hard position silences one channel. More than two channels ->
#   no spatial profile (reported). Neutral -> channels untouched.
#   Boundaries: Hard | Edge fades on the written repetitions (the former
#   Fade_repeats) | Crossfade: over the first samples after each join the
#   material that would have followed before it fades out while the new
#   material fades in. None of them changes the duration.
#
# v0.3 adds SILENCE-AWARE beat selection: the script pre-scans
# every beat for RMS energy, marks beats below a configurable
# threshold as silent, and avoids them when picking the source
# segment to repeat. Each mode handles silence differently:
#   - Specific beat: shifts outward (+/- offsets) to the nearest
#     non-silent beat if the requested one is silent
#   - Random beat: picks uniformly from non-silent beats only
#   - Beat range: finds the first non-silent beat WITHIN the
#     range as the source (replacement target stays the user's
#     specified range — only the source shifts)
#   - Auto: searches forward first (then backward as fallback)
#     from the 1-second mark for the first non-silent beat
#
# Algorithmic note (v0.4):
#   Beat Repeat now extracts the source slice RECTANGULARLY so
#   the repeated audio preserves its attack and spectral content.
#   The optional Fade_repeats control applies only short edge
#   fades; it no longer sits on top of a full-duration Hann
#   window. This gives the stutter presets the crisp character
#   expected from a beat-repeat effect while retaining a smooth
#   option for slower repeats.
#
# Citation:
#   Cohen, S. (2026). Praat AudioTools: An Offline
#   Analysis-Resynthesis Toolkit for Experimental Composition.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Changelog v0.5.1:
#   - NEW Random_preset_iterations: a chain of randomly chosen named
#     presets without repetition, each applied to the complete result of
#     the one before. 0 = as in v0.5.0. The limit is the number of named
#     presets, counted from applyPreset.
#   - Advanced dialog: Random seed (0 = new each run; the seed that was
#     drawn is reported) and Keep intermediate results.
#   - A preset that does not fit the current Sound is skipped for that
#     iteration, with the reason, and stays available for later ones. A
#     chain stops, keeping its last result, when nothing unused fits.
#     Limits per intermediate result: one hour and 100 million sample
#     values (samples x channels).
#   - The single pass is now the procedures planPass and renderPass,
#     used by both ways of working; its processing is unchanged.
#
# Changelog v0.5.0:
#   - All cuts are whole sample numbers counted from the first sample;
#     every cut is used by both neighbours, so nothing is doubled or
#     lost, also for Sounds that do not start at 0. Output duration is
#     samples / sampling frequency. Expected and real sample counts are
#     compared on every run. (v0.4.1 could double one boundary sample
#     when a cut fell exactly half-way between two samples.)
#   - NEW Repeat_placement: Replace (as before), Insert, Repeat entire
#     range. Insert and Repeat entire range compare the result with the
#     source on every run and report the difference.
#   - NEW Dynamic_profile (8) and Spatial_profile (8), independent.
#   - NEW boundary option: crossfade at the joins, duration unchanged.
#   - Silence threshold and fades moved to one Advanced dialog, which
#     opens with the values of the preset. Presets 2-7 are unchanged and
#     do not touch placement, dynamic or spatial profile, so these can be
#     combined with them. New presets 8-16 set all three.
#   - Gain is only reduced (whole output, reported) when panning or
#     crossfading would push the peak above 1 and above the source peak.
#   - Scripts that call this one with runScript: the form has changed.
#   - Map panel shows gain and position of every repetition.
#
# Changelog v0.4.1:
#   - Visualization aligned to the current Praat AudioTools suite:
#     Source -> Beat-repeat map -> Output -> Summary.
#   - Signature beat-repeat map now directly shows candidate slice
#     status (active/silent), selected source beat, optional range,
#     and the repeat-amplitude chain produced by decay^k.
#   - Source/output waveforms use a shared amplitude scale and
#     highlight the selected source slice / rendered repeat region.
#   - Visualization display names no longer expose Praat underscore
#     subscript markup. DSP is unchanged from v0.4.
#
# Changelog v0.4:
#   - DSP: source slice extraction changed from full-duration
#     Hanning to rectangular. The old Hann window attenuated both
#     ends of every repeated slice and produced soft "puffs"
#     instead of a crisp DJ-style repeat. Fade_repeats remains
#     available for short click-reducing edge fades.
#   - FIXED non-zero Sound time domains. All analysis/extraction
#     queries now use absolute source time; assembled output and
#     visualization remain zero-based.
#   - Selection now counts only rhythmically aligned beat starts
#     from which the complete chosen note duration fits. This
#     prevents late selections from being silently shifted
#     backwards off the beat grid.
#   - Added validation for BPM, repeat count, amplitude decay,
#     fade duration, and note duration versus source duration.
#   - Silence diagnostic wording now says "candidate slice"
#     because RMS is measured over the actual repeat-slice length,
#     not over an entire quarter-note beat.
#   - Visualization normalizes a shifted/non-zero-domain source
#     copy to a zero-based time domain before drawing.
#
# Changelog v0.3:
#   - Audio output is bit-identical to v0.2 when
#     Skip_silence = 0. Same Hann-windowed extract, same
#     amplitude decay (decay^k), same Concatenate-based
#     repeat assembly, same fade_repeats logic, same 7
#     presets with same values.
#   - NEW: Silence-aware beat selection (Skip_silence default
#     1). When ON, audio may differ from v0.2 in cases where
#     v0.2 would have picked a silent beat. For non-silent
#     inputs (or with Skip_silence = 0), output is identical.
#   - NEW: Silence_threshold_dB form field (default -40 dB).
#     Beats with RMS below this threshold are considered
#     silent. Common values: -30 (strict), -40 (balanced),
#     -50 (lenient).
#   - Output filename includes preset name suffix:
#     `<name>_beatRepeat_<presetName>` (was just
#     `<name>_beatRepeat`).
#   - Form syntax modernized: 3 optionmenus with colons
#     (Preset, Note_value, Beat_selection_mode).
#   - Dropped 7 decorative form lines (5 `comment === ... ===`
#     section dividers, 1 instructional, 1 inline parenthetical).
#     Form went from 19 effective rows to 13 (plus 2 new fields,
#     net 15).
#   - Visualization rewritten to suite 8x8 standard (v0.2 was
#     8x4.8 with title + 2 unconsolidated waveforms + legend):
#       Title bar + metadata subtitle (preset, BPM, note value,
#         mode, beat info, silence stats)
#       Panel A (left, headline): beat energy bar chart — the
#         silence diagnostic. One bar per beat, height = RMS-dB.
#         Color-coded: blue (non-silent), light gray (silent).
#         Selected beat highlighted with orange outline. Red
#         dashed line at silence threshold. Range mode also
#         marks the range bounds.
#       Panel B (right, headline): parameter report with mode,
#         shift info, silence stats, repeat parameters
#       Panel C: zoom centered on the repeated section
#         (gray = original, blue = result, SHARED y-axis)
#       Panel D: full waveform comparison (gray = original,
#         blue = result, SHARED y-axis)
#       Panel E: light-grey summary stats bar (suite standard)
# Changelog v0.2:
#   - Fixed fade out position
#   - Added visualization
#   - Added play option
#   - Added presets
# ============================================================

form Beat Repeat v0.5.1
    optionmenu Preset: 1
        option Custom
        option Stutter 1/16
        option Fast Stutter 1/32
        option Slow Repeat 1/4
        option Triplet Fill
        option Decaying Echo
        option Glitch Burst
        option Inserted Repetition
        option Phrase Repetition (whole beat range)
        option Crescendo Repeat
        option Dynamic Arch
        option Accent Pattern
        option Spatial Ping-Pong
        option Spatial Migration
        option Spatial Arch
        option Dynamic-Spatial Articulation
    integer Random_preset_iterations 0
    real Bpm 120
    optionmenu Note_value: 2
        option 1/32
        option 1/16
        option 1/8
        option 1/4
        option 1/2
        option 1/16 triplet
        option 1/8 triplet
        option 1/4 triplet
        option dotted 1/16
        option dotted 1/8
        option dotted 1/4
        option dotted 1/2
    optionmenu Beat_selection_mode: 1
        option Specific beat number
        option Random beat
        option Beat range
        option Auto (1 second in)
    integer Specific_beat 4
    integer Beat_range_start 2
    integer Beat_range_end 4
    optionmenu Repeat_placement: 1
        option Replace
        option Insert (source kept complete)
        option Repeat entire range (source kept complete)
    integer Num_repeats 4
    optionmenu Dynamic_profile: 2
        option Constant
        option Exponential decay
        option Linear decay
        option Crescendo
        option Dynamic arch
        option Inverted arch
        option Alternating accents
        option Periodic accents
    real Amplitude_decay 0.9
    optionmenu Spatial_profile: 1
        option Neutral
        option Fixed position
        option Ping-pong
        option Left to right
        option Right to left
        option Departure and return
        option Convergence
        option Divergence
    boolean Skip_silence 1
    boolean Advanced_settings 0
    boolean Draw_visualization 1
    boolean Play_result 1
endform

# === Values of the Advanced dialog ===
silence_threshold_dB = -40
fade_repeats = 0
fade_duration_s = 0.01
accent_period = 3
spatial_extent = 1
spatial_centre = 0
# depth 1 keeps the exponential decay exactly as before; the other
# profiles start from 0.7 so that no repetition is silent
dynamic_depth = 0.7
if dynamic_profile = 2
    dynamic_depth = 1
endif
random_seed = 0
keep_intermediate = 0

# ============================================================
# MAIN
# ============================================================
# Count the named presets (Custom is number 1 and does not count).
@saveBaseline
nNamed = 0
repeat
    @applyPreset: nNamed + 2
    if presetName$ <> ""
        nNamed = nNamed + 1
    endif
until presetName$ = ""
@restoreBaseline
if random_preset_iterations < 0 or random_preset_iterations > nNamed
    exitScript: "Random preset iterations must be between 0 and " + string$(nNamed) + ": there are " + string$(nNamed) + " named presets and none is used twice. 0 = normal operation with the Preset menu."
endif

if random_preset_iterations = 0
    @applyPreset: preset
endif

# 1 hard, 2 edge fades (formerly Fade_repeats), 3 crossfade at the joins
boundary = fade_repeats + 1

# === Advanced dialog (opens with the values the preset has set; for a
# recursive chain: the common starting values of all its presets) ===
if advanced_settings
    silence_threshold = silence_threshold_dB
    keep_intermediate_results = keep_intermediate
    boundary_treatment = boundary
    boundary_duration = fade_duration_s * 1000
    beginPause: "Beat Repeat - advanced settings"
        comment: "Depth 0 = constant gain. Exponential: 1 = full Amplitude decay."
        real: "Dynamic depth (0-1)", string$(dynamic_depth)
        integer: "Accent period", string$(accent_period)
        comment: "Extent 0 = all at the centre. Centre: -1 left, 0 middle, 1 right."
        real: "Spatial extent (0-1)", string$(spatial_extent)
        real: "Spatial centre (-1 to 1)", string$(spatial_centre)
        comment: "None of the boundary treatments changes the duration."
        optionMenu: "Boundary treatment", boundary
            option: "Hard (no smoothing)"
            option: "Edge fades on the repetitions"
            option: "Crossfade at the joins"
        real: "Boundary duration (ms)", string$(fade_duration_s * 1000)
        real: "Silence threshold (dB)", string$(silence_threshold_dB)
        comment: "Seed 0 = new random choices on every run."
        integer: "Random seed", string$(random_seed)
        boolean: "Keep intermediate results", keep_intermediate
    endPause: "Continue", 1
    keep_intermediate = keep_intermediate_results
    boundary = boundary_treatment
    fade_duration_s = boundary_duration / 1000
    silence_threshold_dB = silence_threshold
endif
fade_repeats = boundary = 2

# === Check Input ===
if numberOfSelected("Sound") <> 1
    exitScript: "Please select exactly one Sound object"
endif

originalSound = selected("Sound")
sound = originalSound
sound_name$ = selected$("Sound")

@checkParameters
if random_seed < 0
    exitScript: "Random seed must be 0 (new choices on every run) or a positive whole number"
endif

if random_preset_iterations = 0
    # ----- Normal operation: one pass -----
    if random_seed > 0
        random_initializeWithSeedUnsafelyButPredictably (random_seed)
    endif
    verbose = 1
    maxValues = 1e300
    @planPass
    if passError$ <> ""
        exitScript: passError$
    endif
    @renderPass
    @drawSingle
    @reportSingle
else
    # ----- A chain of random presets -----
    @recursiveComposition
endif
if random_seed > 0
    random_initializeSafelyAndUnpredictably ()
endif

# === Play ===
if play_result
    selectObject: result
    Play
endif

selectObject: result

# ============================================================
# RECURSIVE COMPOSITION
# ============================================================
# Everything a preset can change. A value that a future preset sets must be
# added to both procedures, or it would leak into the next iteration.
procedure saveBaseline
    b_note_value = note_value
    b_num_repeats = num_repeats
    b_amplitude_decay = amplitude_decay
    b_repeat_placement = repeat_placement
    b_dynamic_profile = dynamic_profile
    b_dynamic_depth = dynamic_depth
    b_accent_period = accent_period
    b_spatial_profile = spatial_profile
    b_spatial_extent = spatial_extent
    b_spatial_centre = spatial_centre
    b_fade_repeats = fade_repeats
    b_fade_duration_s = fade_duration_s
endproc

procedure restoreBaseline
    note_value = b_note_value
    num_repeats = b_num_repeats
    amplitude_decay = b_amplitude_decay
    repeat_placement = b_repeat_placement
    dynamic_profile = b_dynamic_profile
    dynamic_depth = b_dynamic_depth
    accent_period = b_accent_period
    spatial_profile = b_spatial_profile
    spatial_extent = b_spatial_extent
    spatial_centre = b_spatial_centre
    fade_repeats = b_fade_repeats
    fade_duration_s = b_fade_duration_s
endproc

# Baseline, then the preset, as if it were chosen in a fresh form.
procedure setUpPreset: .p
    @restoreBaseline
    boundary = b_boundary
    fade_repeats = -1
    @applyPreset: .p
    if fade_repeats >= 0
        boundary = fade_repeats + 1
    endif
    fade_repeats = boundary = 2
endproc

procedure recursiveComposition
    # a pass stays silent here; storeIteration writes the short report
    verbose = 0
    maxValues = 1e8
    @saveBaseline
    b_boundary = boundary
    seedNote$ = ""
    if random_seed = 0
        random_seed = randomInteger(1, 999999999)
        seedNote$ = " (drawn for this run; enter it in the Advanced dialog to repeat it)"
    endif
    random_initializeWithSeedUnsafelyButPredictably (random_seed)

    # shuffled catalogue of the named presets
    order# = zero#(nNamed)
    used# = zero#(nNamed)
    for zi from 1 to nNamed
        order#[zi] = zi + 1
    endfor
    for zi from 1 to nNamed - 1
        zj = randomInteger(zi, nNamed)
        temp = order#[zi]
        order#[zi] = order#[zj]
        order#[zj] = temp
    endfor

    selectObject: originalSound
    oDur = Get total duration
    oN = Get number of samples
    oCh = Get number of channels
    writeInfoLine: "BEAT REPEAT v0.5.1 - RECURSIVE COMPOSITION"
    appendInfoLine: ""
    appendInfoLine: "Original source: ", sound_name$
    appendInfoLine: "Original duration: ", fixed$(oDur, 3), " s, ", oCh, " channel(s)"
    appendInfoLine: "Requested iterations: ", random_preset_iterations
    if preset > 1
        appendInfoLine: "Note: the choice in the Preset menu is not used in a recursive chain."
    endif

    sound = originalSound
    done = 0
    stopped = 0
    for iteration from 1 to random_preset_iterations
        chosen = 0
        skipped$ = ""
        for zi from 1 to nNamed
            if stopped = 0 and chosen = 0 and used#[zi] = 0
                @setUpPreset: order#[zi]
                @planPass
                if passError$ = ""
                    chosen = zi
                else
                    skipped$ = skipped$ + "  Skipped " + presetLabel$ + ": " + passError$ + newline$
                endif
            endif
        endfor
        if stopped = 0
            appendInfoLine: ""
            if chosen
                used#[chosen] = 1
                appendInfoLine: "Iteration ", iteration, ": ", presetLabel$
            else
                stopped = 1
                appendInfoLine: "Iteration ", iteration, ": no unused preset fits; the chain stops here"
            endif
            appendInfo: skipped$
        endif
        if chosen
            @renderPass
            done = iteration
            @storeIteration

            # the Sound this iteration has consumed
            if sound <> originalSound and keep_intermediate = 0
                removeObject: sound
            endif
            selectObject: result
            Rename: sound_name$ + "_beatRepeat_R" + string$(iteration) + "_" + presetName$
            sound = result
        endif
    endfor

    appendInfoLine: ""
    if done = 0
        random_initializeSafelyAndUnpredictably ()
        selectObject: originalSound
        exitScript: "No named preset can work on this Sound; nothing was created. The reasons are in the Info window."
    endif
    selectObject: result
    Rename: sound_name$ + "_beatRepeat_recursive" + string$(done)
    appendInfoLine: "Completed iterations: ", done, " of ", random_preset_iterations
    appendInfoLine: "Unique presets used: ", sum(used#)
    appendInfoLine: "Final duration: ", fixed$(resultDuration, 3), " s (", resultN, " samples, ", resNumCh, " channel(s), peak ", fixed$(finalPeak, 3), ")"
    appendInfoLine: "Random seed: ", random_seed, seedNote$
    if keep_intermediate and done > 1
        appendInfoLine: "Intermediate results kept: ", done - 1
    endif
    appendInfoLine: "Created: ", selected$("Sound")
    if draw_visualization
        @drawRecursive
    endif
    selectObject: result
endproc

# Report one finished iteration and keep its numbers for the figure.
procedure storeIteration
    itName'done'$ = presetLabel$
    itIn'done' = duration
    itOut'done' = resultDuration
    itUnit1'done' = unitA / sampleRate
    itUnit2'done' = unitB / sampleRate
    itReg1'done' = regionA / sampleRate
    itReg2'done' = regionB / sampleRate
    itNew'done' = writtenN / sampleRate
    appendInfoLine: "  Region: ", shiftReport$, "; unit ", fixed$(unitA / sampleRate, 3), " - ", fixed$(unitB / sampleRate, 3), " s of this iteration's input", if repeat_placement = 1 then "" else ", copies inserted at " + fixed$(regionA / sampleRate, 3) + " s" fi
    appendInfoLine: "  Settings: ", plcName$, ", ", if repeat_placement = 3 then "" else note_name$ + ", " fi, num_repeats, " presentations; ", dynName$, ", gains ", fixed$(minGain, 2), " to ", fixed$(maxGain, 2), "; ", spaName$, "; ", if boundary = 1 then "hard boundaries" else if boundary = 2 then "edge fades" else "crossfades" fi fi
    if spatialNote$ <> ""
        appendInfoLine: "  Space ", spatialNote$
    endif
    if omittedN > 0
        appendInfoLine: "  Replaced on purpose: ", fixed$(omittedN / sampleRate, 3), " s of the input"
    endif
    if repeat_placement > 1
        appendInfoLine: "  Input check: ", if sourceDiff < 1e-9 then "complete" else "WARNING, difference " + string$(sourceDiff) fi
    endif
    if globalGain < 1
        appendInfoLine: "  Global gain: ", fixed$(20 * log10(globalGain), 2), " dB, to avoid clipping"
    endif
    appendInfoLine: "  Duration: ", fixed$(duration, 3), " -> ", fixed$(resultDuration, 3), " s (", sourceN, " -> ", resultN, " samples), ", numChannels, if resNumCh <> numChannels then " -> " + string$(resNumCh) else "" fi, " channel(s)"
endproc

# Original, chain (one row per iteration, each on its own timeline), final
procedure drawRecursive
    Erase all
    Solid line
    Line width: 1
    selectObject: originalSound
    vizOrig = Convert to mono
    vizT0 = Get start time
    Shift times by: -vizT0
    oPeak = Get absolute extremum: 0, 0, "None"
    selectObject: result
    vizResult = Convert to mono
    rPeak = Get absolute extremum: 0, 0, "None"
    sharedAmp = max(oPeak, rPeak, 0.001) * 1.15

    Font size: 12
    Select inner viewport: 0.60, 7.70, 0.08, 0.34
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.5, "half", "##Beat Repeat — recursive composition##"
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.36, 0.54
    Axes: 0, 1, 0, 1
    Colour: "{0.35, 0.35, 0.52}"
    Text: 0.5, "centre", 0.5, "half", replace$(sound_name$, "_", "\_ ", 0) + "  |  " + string$(done) + " iterations  |  seed " + string$(random_seed)

    @drawWave: vizOrig, oDur, 0.85, 1.65, "{0.55, 0.55, 0.60}", "##Original##"

    # ---------------- CHAIN ----------------
    chTop = 2.20
    rowH = 0.36
    if done > 10
        rowH = 0.30
    endif
    chBot = chTop + 0.28 + done * rowH + 0.08
    maxDur = oDur
    for zi from 1 to done
        maxDur = max(maxDur, itOut'zi')
    endfor
    Font size: 6
    Select inner viewport: 0.60, 7.70, chTop, chBot
    Axes: 0, 7.10, chBot, chTop
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, 7.10, chBot, chTop
    xb = 1.95
    xs = 4.25 / maxDur
    for zi from 1 to done
        ya = chTop + 0.28 + (zi - 1) * rowH
        yi0 = ya + 0.44 * rowH
        yi1 = ya + 0.06 * rowH
        yo0 = ya + 0.86 * rowH
        yo1 = ya + 0.52 * rowH
        # input of this iteration
        Paint rectangle: "{0.78, 0.78, 0.82}", xb, xb + itIn'zi' * xs, yi0, yi1
        if itReg2'zi' > itReg1'zi'
            Paint rectangle: "{0.48, 0.33, 0.72}", xb + itReg1'zi' * xs, xb + max(itReg2'zi' * xs, itReg1'zi' * xs + 0.015), yi0, yi1
        endif
        Paint rectangle: "{0.95, 0.55, 0.20}", xb + itUnit1'zi' * xs, xb + max(itUnit2'zi' * xs, itUnit1'zi' * xs + 0.015), yi0, yi1
        # its result
        Paint rectangle: "{0.72, 0.80, 0.92}", xb, xb + itOut'zi' * xs, yo0, yo1
        Paint rectangle: "{0.30, 0.53, 0.82}", xb + itReg1'zi' * xs, xb + max((itReg1'zi' + itNew'zi') * xs, itReg1'zi' * xs + 0.015), yo0, yo1
    endfor
    Colour: "{0.20, 0.20, 0.22}"
    for zi from 1 to done
        ya = chTop + 0.28 + (zi - 0.53) * rowH
        Text: 0.08, "left", ya, "half", string$(zi) + "  " + itName'zi'$
        Text: 7.02, "right", ya, "half", fixed$(itOut'zi', 2) + " s"
    endfor
    Text: 0.08, "left", chTop + 0.14, "half", "grey: input of the iteration, orange: repetition unit, purple: region replaced; light blue: its result, blue: written repetitions"
    Font size: 7
    Select inner viewport: 0.60, 7.70, chTop, chBot
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text top: "no", "##Chain## — every row has its own timeline starting at 0; one common scale of seconds"
    Select inner viewport: 0.60, 7.70, chTop, chBot
    Draw inner box

    wTop = chBot + 0.38
    @drawWave: vizResult, resultDuration, wTop, wTop + 0.90, "{0.48, 0.33, 0.72}", "##Final result##" + if resNumCh > 1 then " (channels averaged for display)" else "" fi
    Text bottom: "yes", "Time (s)"

    sumTop = wTop + 1.45
    sumBot = sumTop + 0.62
    Font size: 6
    Select inner viewport: 0.60, 7.70, sumTop, sumBot
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "{0.28, 0.28, 0.28}"
    Text: 0.012, "left", 0.48, "half", "Iterations " + string$(done) + " of " + string$(random_preset_iterations) + "  |  " + fixed$(bpm, 2) + " BPM  |  silence skip " + if skip_silence then "ON (" + fixed$(silence_threshold_dB, 0) + " dB)" else "OFF" fi + "  |  seed " + string$(random_seed)
    Text: 0.012, "left", 0.18, "half", "Duration " + fixed$(oDur, 2) + " to " + fixed$(resultDuration, 2) + " s  |  channels " + string$(oCh) + " to " + string$(resNumCh) + "  |  peak " + fixed$(finalPeak, 3)
    Font size: 7
    Select inner viewport: 0.60, 7.70, sumTop, sumBot
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.012, "left", 0.79, "half", "##Summary##"
    Draw inner box

    Font size: 10
    Line width: 1
    Select outer viewport: 0, 8, 0, sumBot + 0.15
    removeObject: vizOrig, vizResult
endproc

procedure drawWave: .id, .d, .y0, .y1, .col$, .title$
    Font size: 7
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, .d, -sharedAmp, sharedAmp
    Paint rectangle: "{0.97, 0.97, 0.97}", 0, .d, -sharedAmp, sharedAmp
    selectObject: .id
    Colour: .col$
    Draw: 0, .d, -sharedAmp, sharedAmp, "no", "Curve"
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, .d, -sharedAmp, sharedAmp
    Colour: "Black"
    Text top: "no", .title$
    Select inner viewport: 0.60, 7.70, .y0, .y1
    Axes: 0, .d, -sharedAmp, sharedAmp
    Draw inner box
    @niceStep: .d
    Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
endproc

# ============================================================
# PRESETS: number .p of the Preset menu. A preset sets only the values
# written here. An unknown number leaves presetName$ empty; the number of
# named presets is counted that way, so a new preset needs no other change
# than its menu line and its branch.
procedure applyPreset: .p
    presetName$ = ""
    presetLabel$ = ""
    if .p = 1
        presetName$ = "Custom"
        presetLabel$ = "Custom"
    endif
    if .p = 2
        note_value = 2
        num_repeats = 4
        amplitude_decay = 1.0
        fade_repeats = 0
        presetName$ = "Stutter16"
        presetLabel$ = "Stutter 1/16"
    elsif .p = 3
        note_value = 1
        num_repeats = 8
        amplitude_decay = 1.0
        fade_repeats = 0
        presetName$ = "FastStutter32"
        presetLabel$ = "Fast Stutter 1/32"
    elsif .p = 4
        note_value = 4
        num_repeats = 4
        amplitude_decay = 0.85
        fade_repeats = 1
        fade_duration_s = 0.02
        presetName$ = "SlowRepeat4"
        presetLabel$ = "Slow Repeat 1/4"
    elsif .p = 5
        note_value = 7
        num_repeats = 6
        amplitude_decay = 0.95
        fade_repeats = 0
        presetName$ = "TripletFill"
        presetLabel$ = "Triplet Fill"
    elsif .p = 6
        note_value = 3
        num_repeats = 8
        amplitude_decay = 0.7
        fade_repeats = 1
        fade_duration_s = 0.01
        presetName$ = "DecayingEcho"
        presetLabel$ = "Decaying Echo"
    elsif .p = 7
        note_value = 1
        num_repeats = 16
        amplitude_decay = 0.95
        fade_repeats = 0
        presetName$ = "GlitchBurst"
        presetLabel$ = "Glitch Burst"
    elsif .p = 8
        repeat_placement = 2
        note_value = 4
        num_repeats = 3
        dynamic_profile = 1
        spatial_profile = 1
        presetName$ = "Inserted"
        presetLabel$ = "Inserted Repetition"
    elsif .p = 9
        repeat_placement = 3
        num_repeats = 2
        dynamic_profile = 1
        spatial_profile = 1
        presetName$ = "Phrase"
        presetLabel$ = "Phrase Repetition"
    elsif .p = 10
        repeat_placement = 1
        note_value = 2
        num_repeats = 8
        dynamic_profile = 4
        dynamic_depth = 0.85
        spatial_profile = 1
        presetName$ = "Crescendo"
        presetLabel$ = "Crescendo Repeat"
    elsif .p = 11
        repeat_placement = 1
        note_value = 2
        num_repeats = 13
        dynamic_profile = 5
        dynamic_depth = 0.85
        spatial_profile = 1
        presetName$ = "DynamicArch"
        presetLabel$ = "Dynamic Arch"
    elsif .p = 12
        repeat_placement = 1
        note_value = 2
        num_repeats = 12
        dynamic_profile = 8
        dynamic_depth = 0.65
        accent_period = 3
        spatial_profile = 1
        presetName$ = "AccentPattern"
        presetLabel$ = "Accent Pattern"
    elsif .p = 13
        repeat_placement = 1
        note_value = 3
        num_repeats = 8
        dynamic_profile = 1
        spatial_profile = 3
        spatial_extent = 0.8
        spatial_centre = 0
        presetName$ = "PingPong"
        presetLabel$ = "Spatial Ping-Pong"
    elsif .p = 14
        repeat_placement = 2
        note_value = 2
        num_repeats = 13
        dynamic_profile = 1
        spatial_profile = 4
        spatial_extent = 1
        spatial_centre = 0
        presetName$ = "Migration"
        presetLabel$ = "Spatial Migration"
    elsif .p = 15
        repeat_placement = 2
        note_value = 3
        num_repeats = 10
        dynamic_profile = 1
        spatial_profile = 6
        spatial_extent = 1
        spatial_centre = 0
        presetName$ = "SpatialArch"
        presetLabel$ = "Spatial Arch"
    elsif .p = 16
        repeat_placement = 1
        note_value = 2
        num_repeats = 12
        dynamic_profile = 4
        dynamic_depth = 0.8
        spatial_profile = 7
        spatial_extent = 1
        spatial_centre = 0
        presetName$ = "DynamicSpatial"
        presetLabel$ = "Dynamic-Spatial Articulation"
    endif
endproc

# ============================================================
# Values that come from the form and the Advanced dialog
procedure checkParameters
    if bpm <= 0
        exitScript: "BPM must be > 0"
    endif
    if num_repeats < 1
        exitScript: "Number of repeats must be at least 1"
    endif
    if num_repeats > 512
        exitScript: "Number of repeats must not exceed 512"
    endif
    if amplitude_decay < 0 or amplitude_decay > 1
        exitScript: "Amplitude decay must be between 0 and 1"
    endif
    if fade_duration_s < 0
        exitScript: "Fade duration must be >= 0"
    endif
    if dynamic_depth < 0 or dynamic_depth > 1
        exitScript: "Dynamic depth must be between 0 and 1"
    endif
    if accent_period < 1
        exitScript: "Accent period must be at least 1"
    endif
    if spatial_extent < 0 or spatial_extent > 1
        exitScript: "Spatial extent must be between 0 and 1"
    endif
    if spatial_centre < -1 or spatial_centre > 1
        exitScript: "Spatial centre must be between -1 and 1"
    endif
endproc

# ============================================================
# ONE PASS, part 1: measure the current Sound (object number: sound), scan
# its beats, choose region and unit, and calculate the size of the result.
# Nothing is rendered. passError$ says why the settings do not fit.
procedure planPass
    passError$ = ""
    dynName1$ = "Constant"
    dynName2$ = "Exponential decay"
    dynName3$ = "Linear decay"
    dynName4$ = "Crescendo"
    dynName5$ = "Dynamic arch"
    dynName6$ = "Inverted arch"
    dynName7$ = "Alternating accents"
    dynName8$ = "Periodic accents"
    dynName$ = dynName'dynamic_profile'$
    spaName1$ = "Neutral"
    spaName2$ = "Fixed position"
    spaName3$ = "Ping-pong"
    spaName4$ = "Left to right"
    spaName5$ = "Right to left"
    spaName6$ = "Departure and return"
    spaName7$ = "Convergence"
    spaName8$ = "Divergence"
    spaName$ = spaName'spatial_profile'$
    plcName1$ = "Replace"
    plcName2$ = "Insert"
    plcName3$ = "Repeat entire range"
    plcName$ = plcName'repeat_placement'$

    selectObject: sound
    sourceStart = Get start time
    sourceEnd = Get end time
    duration = Get total duration
    sampleRate = Get sampling frequency
    numChannels = Get number of channels
    sourceN = Get number of samples
    dx = Get sampling period
    x1 = Get time from sample number: 1
    sourcePeak = Get absolute extremum: 0, 0, "None"
    # time of the left edge of the first sample: cut k lies at edge0 + k dx
    edge0 = x1 - dx / 2

    spatialOn = spatial_profile > 1
    spatialNote$ = ""
    if spatialOn and numChannels > 2
        spatialOn = 0
        spatialNote$ = "not applied: the source has " + string$(numChannels) + " channels; they are left untouched"
    endif

    # === Calculate Timing ===
    secondsPerBeat = 60 / bpm

    # Note duration
    if note_value = 1
        noteDuration = secondsPerBeat / 8
        note_name$ = "1/32"
    elsif note_value = 2
        noteDuration = secondsPerBeat / 4
        note_name$ = "1/16"
    elsif note_value = 3
        noteDuration = secondsPerBeat / 2
        note_name$ = "1/8"
    elsif note_value = 4
        noteDuration = secondsPerBeat
        note_name$ = "1/4"
    elsif note_value = 5
        noteDuration = secondsPerBeat * 2
        note_name$ = "1/2"
    elsif note_value = 6
        noteDuration = (secondsPerBeat / 4) * (2/3)
        note_name$ = "1/16 triplet"
    elsif note_value = 7
        noteDuration = (secondsPerBeat / 2) * (2/3)
        note_name$ = "1/8 triplet"
    elsif note_value = 8
        noteDuration = secondsPerBeat * (2/3)
        note_name$ = "1/4 triplet"
    elsif note_value = 9
        noteDuration = secondsPerBeat / 4 * 1.5
        note_name$ = "dotted 1/16"
    elsif note_value = 10
        noteDuration = secondsPerBeat / 2 * 1.5
        note_name$ = "dotted 1/8"
    elsif note_value = 11
        noteDuration = secondsPerBeat * 1.5
        note_name$ = "dotted 1/4"
    elsif note_value = 12
        noteDuration = secondsPerBeat * 2 * 1.5
        note_name$ = "dotted 1/2"
    endif

    if repeat_placement = 3
        # the note value plays no part in the unit; keep the beat scan valid
        noteDuration = min(noteDuration, duration)
    endif
    if noteDuration > duration
        passError$ = "The selected note value (" + note_name$ + ", " + fixed$(noteDuration, 3) + " s) is longer than the source Sound (" + fixed$(duration, 3) + " s)"
    endif
    if passError$ = ""
        # Count only beat-grid starts from which the complete slice fits.
        totalBeats = floor((duration - noteDuration) / secondsPerBeat) + 1
        if totalBeats < 1
            totalBeats = 1
        endif

        # Beats of the grid that begin inside the source (Repeat entire range
        # may reach the very end, also when the last beat is incomplete).
        gridBeats = max(1, ceiling(duration / secondsPerBeat - 1e-6))

        # === Info ===
        if verbose
            writeInfoLine: "=== Beat Repeat v0.5.1 ==="
            appendInfoLine: "Source: ", sound_name$, " (", fixed$(duration, 2), " s)"
            appendInfoLine: "Preset: ", presetName$
            appendInfoLine: "BPM: ", bpm, " | Valid beat starts: ", totalBeats
            appendInfoLine: "Placement: ", plcName$, " | Dynamics: ", dynName$, " | Space: ", spaName$
            appendInfoLine: "Note value: ", note_name$, " (", fixed$(noteDuration * 1000, 1), " ms)"
            appendInfoLine: ""
        endif

        # ============================================================
        # SILENCE DETECTION — pre-scan all candidate slices
        # ============================================================
        if verbose
            appendInfoLine: "Scanning beats for silence..."
        endif

        silence_thresh_lin = 10 ^ (silence_threshold_dB / 20)

        beatRMS# = zero#(totalBeats)
        beatRMSdB# = zero#(totalBeats)
        beatSilent# = zero#(totalBeats)

        silentCount = 0

        selectObject: sound
        for b from 1 to totalBeats
            outT1 = (b - 1) * secondsPerBeat
            outT2 = outT1 + noteDuration
            t1 = sourceStart + outT1
            t2 = sourceStart + outT2
    
            if outT2 - outT1 < 0.001
                beatRMS#[b] = 0
                beatRMSdB#[b] = -120
                beatSilent#[b] = 1
                silentCount = silentCount + 1
            else
                rms = Get root-mean-square: t1, t2
                if rms = undefined
                    rms = 0
                endif
                if rms < 1e-12
                    rms = 1e-12
                endif
                beatRMS#[b] = rms
                beatRMSdB#[b] = 20 * log10(rms)
                if rms < silence_thresh_lin
                    beatSilent#[b] = 1
                    silentCount = silentCount + 1
                else
                    beatSilent#[b] = 0
                endif
            endif
        endfor

        nonSilentCount = totalBeats - silentCount
        if verbose
            appendInfoLine: "  Silent candidate slices: ", silentCount, "/", totalBeats, " (threshold: ", silence_threshold_dB, " dB re 1.0)"
        endif

        # ============================================================
        # BEAT SELECTION (silence-aware)
        # ============================================================

        # Track what was requested vs what was used (for reporting)
        shiftReport$ = ""

        if repeat_placement = 3
            # ----- Entire range as one unit -----
            rangeStart = max(1, min(gridBeats, beat_range_start))
            rangeEnd = max(1, min(gridBeats, beat_range_end))
            if rangeStart > rangeEnd
                temp = rangeStart
                rangeStart = rangeEnd
                rangeEnd = temp
            endif
            requestedBeat = rangeStart
            selectedBeat = rangeStart
            shiftReport$ = "unit = beats " + string$(rangeStart) + "-" + string$(rangeEnd) + " complete"
            if verbose
                appendInfoLine: "  Entire range: ", shiftReport$, " (selection mode, note value and silence skip do not apply)"
            endif

        elsif beat_selection_mode = 1
            # ----- Specific beat -----
            requestedBeat = specific_beat
            if requestedBeat < 1
                requestedBeat = 1
            endif
            if requestedBeat > totalBeats
                requestedBeat = totalBeats
            endif
    
            selectedBeat = requestedBeat
    
            if skip_silence and beatSilent#[selectedBeat] = 1
                # Search outward: try +1, -1, +2, -2, ...
                found = 0
                for offset from 1 to totalBeats
                    if found = 0
                        cand = requestedBeat + offset
                        if cand >= 1 and cand <= totalBeats
                            if beatSilent#[cand] = 0
                                selectedBeat = cand
                                found = 1
                            endif
                        endif
                    endif
                    if found = 0
                        cand = requestedBeat - offset
                        if cand >= 1 and cand <= totalBeats
                            if beatSilent#[cand] = 0
                                selectedBeat = cand
                                found = 1
                            endif
                        endif
                    endif
                endfor
        
                if found
                    shiftReport$ = "requested #" + string$(requestedBeat) + " was silent, shifted to #" + string$(selectedBeat) + " (offset " + string$(selectedBeat - requestedBeat) + ")"
                    if verbose
                        appendInfoLine: "  Specific beat: ", shiftReport$
                    endif
                else
                    shiftReport$ = "all beats silent; using #" + string$(requestedBeat)
                    if verbose
                        appendInfoLine: "  Specific beat: ", shiftReport$
                    endif
                endif
            else
                shiftReport$ = "#" + string$(selectedBeat)
                if verbose
                    appendInfoLine: "Mode: Specific beat #", selectedBeat
                endif
            endif
    
        elsif beat_selection_mode = 2
            # ----- Random beat -----
            if skip_silence and nonSilentCount > 0
                # Pick uniformly from non-silent beats
                target = randomInteger(1, nonSilentCount)
                idx = 0
                chosen = 0
                for b from 1 to totalBeats
                    if beatSilent#[b] = 0
                        idx = idx + 1
                        if idx = target and chosen = 0
                            selectedBeat = b
                            chosen = 1
                        endif
                    endif
                endfor
                requestedBeat = selectedBeat
                shiftReport$ = "picked #" + string$(selectedBeat) + " from " + string$(nonSilentCount) + " non-silent beats"
                if verbose
                    appendInfoLine: "  Random beat: ", shiftReport$
                endif
            else
                # v0.2 behavior: random in [2, totalBeats-1] avoiding first/last
                if totalBeats > 2
                    selectedBeat = randomInteger(2, totalBeats - 1)
                else
                    selectedBeat = 1
                endif
                requestedBeat = selectedBeat
                shiftReport$ = "#" + string$(selectedBeat) + " (no silence skip)"
                if verbose
                    appendInfoLine: "Mode: Random beat #", selectedBeat
                endif
            endif
    
        elsif beat_selection_mode = 3
            # ----- Beat range -----
            rangeStart = max(1, min(totalBeats, beat_range_start))
            rangeEnd = max(1, min(totalBeats, beat_range_end))
            if rangeStart > rangeEnd
                temp = rangeStart
                rangeStart = rangeEnd
                rangeEnd = temp
            endif
    
            requestedBeat = rangeStart
            selectedBeat = rangeStart
    
            if skip_silence
                # Find first non-silent in [rangeStart, rangeEnd]
                found = 0
                for b from rangeStart to rangeEnd
                    if found = 0 and beatSilent#[b] = 0
                        selectedBeat = b
                        found = 1
                    endif
                endfor
        
                if found
                    if selectedBeat = rangeStart
                        shiftReport$ = "range [" + string$(rangeStart) + "-" + string$(rangeEnd) + "], source #" + string$(selectedBeat) + " (range start)"
                    else
                        shiftReport$ = "range [" + string$(rangeStart) + "-" + string$(rangeEnd) + "], source #" + string$(selectedBeat) + " (first non-silent in range)"
                    endif
                    if verbose
                        appendInfoLine: "  Beat range: ", shiftReport$
                    endif
                else
                    shiftReport$ = "range [" + string$(rangeStart) + "-" + string$(rangeEnd) + "] all silent; using #" + string$(rangeStart)
                    if verbose
                        appendInfoLine: "  Beat range: ", shiftReport$
                    endif
                endif
            else
                shiftReport$ = "range [" + string$(rangeStart) + "-" + string$(rangeEnd) + "], source #" + string$(rangeStart)
                if verbose
                    appendInfoLine: "Mode: Beat range #", rangeStart, " to #", rangeEnd
                endif
            endif
    
        else
            # ----- Auto mode (1 second in) -----
            autoStartTime = 1.0
            if duration < 2.0
                autoStartTime = duration * 0.25
            endif
            autoBeat = floor(autoStartTime / secondsPerBeat) + 1
            if autoBeat < 1
                autoBeat = 1
            endif
            if autoBeat > totalBeats
                autoBeat = totalBeats
            endif
    
            requestedBeat = autoBeat
            selectedBeat = autoBeat
    
            if skip_silence and beatSilent#[autoBeat] = 1
                # Search forward first
                foundAuto = 0
                for b from autoBeat + 1 to totalBeats
                    if foundAuto = 0 and beatSilent#[b] = 0
                        selectedBeat = b
                        foundAuto = 1
                    endif
                endfor
                # Fallback: search backward
                if foundAuto = 0
                    for offset from 1 to autoBeat - 1
                        cand = autoBeat - offset
                        if foundAuto = 0 and cand >= 1
                            if beatSilent#[cand] = 0
                                selectedBeat = cand
                                foundAuto = 1
                            endif
                        endif
                    endfor
                endif
        
                if foundAuto
                    shiftReport$ = "requested #" + string$(autoBeat) + " (1s in) was silent, advanced to #" + string$(selectedBeat)
                    if verbose
                        appendInfoLine: "  Auto: ", shiftReport$
                    endif
                else
                    shiftReport$ = "all beats silent; using #" + string$(autoBeat)
                    if verbose
                        appendInfoLine: "  Auto: ", shiftReport$
                    endif
                endif
            else
                shiftReport$ = "#" + string$(autoBeat) + " (1s in)"
                if verbose
                    appendInfoLine: "Mode: Auto beat #", selectedBeat
                endif
            endif
        endif

        # ============================================================
        # CALCULATE TIME POINTS
        # ============================================================
        # sourceStartTime: where the segment is extracted from
        # beforeEnd:       where the before-section ends (cut point)
        # afterStart:      where the after-section starts (cut point)
        #
        # For modes 1/2/4, all three correspond to the selected beat.
        # For mode 3 (range), beforeEnd/afterStart use the ORIGINAL
        # user range (replacement target), while sourceStartTime can
        # be inside the range (silence-shifted).

        hasRange = repeat_placement = 3 or beat_selection_mode = 3

        # Whole sample numbers: cut k = k samples lie before it.
        @toCut: (selectedBeat - 1) * secondsPerBeat
        unitA = toCut.k
        if repeat_placement = 3
            @toCut: rangeEnd * secondsPerBeat
        else
            @toCut: (selectedBeat - 1) * secondsPerBeat + noteDuration
        endif
        unitB = toCut.k
        unitN = unitB - unitA
        if unitN < 1
            passError$ = "The repetition unit is shorter than one sample."
        endif

        # Region: [regionA, regionB) is taken out of the source and the written
        # repetitions are put in its place. Insert: an empty region after the unit.
        if repeat_placement > 1
            regionA = unitB
            regionB = unitB
            nWritten = num_repeats - 1
        elsif beat_selection_mode = 3
            @toCut: (rangeStart - 1) * secondsPerBeat
            regionA = toCut.k
            @toCut: rangeEnd * secondsPerBeat
            regionB = toCut.k
            nWritten = num_repeats
        else
            regionA = unitA
            regionB = unitB
            nWritten = num_repeats
        endif
        writtenN = nWritten * unitN
        expectedN = regionA + writtenN + sourceN - regionB
        outChannels = numChannels
        if spatialOn and numChannels = 1
            outChannels = 2
        endif
        if expectedN / sampleRate > 3600 or nWritten > 10000
            passError$ = "The result would last " + fixed$(expectedN / sampleRate, 0) + " s; the limit is one hour."
        elsif expectedN * outChannels > maxValues
            passError$ = "The result would hold " + fixed$(expectedN * outChannels / 1e6, 0) + " million sample values; the limit of a recursive chain is " + fixed$(maxValues / 1e6, 0) + " million."
        endif
    endif
endproc

# ============================================================
# ONE PASS, part 2: write the result planned by planPass (object: result)
procedure renderPass
    # Source samples that do not appear anywhere in the result
    omittedN = 0
    if repeat_placement = 1
        overlap = max(0, min(unitB, regionB) - max(unitA, regionA))
        omittedN = (regionB - regionA) - overlap
    endif

    sourceStartTime = unitA / sampleRate
    unitDuration = unitN / sampleRate
    if hasRange
        if verbose
            appendInfoLine: "Selected region: beats ", rangeStart, "-", rangeEnd, ", ", fixed$((rangeStart - 1) * secondsPerBeat, 4), " - ", fixed$(min(duration, rangeEnd * secondsPerBeat), 4), " s"
        endif
    else
        if verbose
            appendInfoLine: "Selected region: beat ", selectedBeat
        endif
    endif
    if verbose
        appendInfoLine: "Repetition unit: ", fixed$(unitA / sampleRate, 4), " - ", fixed$(unitB / sampleRate, 4), " s = ", unitN, " samples (", unitA + 1, " to ", unitB, ")"
    endif

    # ============================================================
    # GAIN AND POSITION OF EVERY WRITTEN REPETITION
    # ============================================================
    nArr = max(1, nWritten)
    gain# = zero#(nArr)
    pan# = zero#(nArr)
    gL# = zero#(nArr)
    gR# = zero#(nArr)
    for k from 1 to nWritten
        x = 0
        v = 1
        m = 0
        if nWritten > 1
            x = (k - 1) / (nWritten - 1)
            v = abs(2 * x - 1)
            if nWritten mod 2 = 0
                m = 1 / (nWritten - 1)
            endif
        endif
        g = 1
        if nWritten = 1 or dynamic_profile = 1
            g = 1
        elsif dynamic_profile = 2
            g = amplitude_decay ^ (k - 1)
            if k = 1
                g = 1
            endif
            if dynamic_depth <> 1
                g = 1 - dynamic_depth * (1 - g)
            endif
        elsif dynamic_profile = 3
            g = 1 - dynamic_depth * x
        elsif dynamic_profile = 4
            g = 1 - dynamic_depth * (1 - x)
        elsif dynamic_profile = 5 and nWritten > 2
            g = 1 - dynamic_depth * (v - m) / (1 - m)
        elsif dynamic_profile = 6 and nWritten > 2
            g = 1 - dynamic_depth * (1 - v) / (1 - m)
        elsif dynamic_profile = 7 and k mod 2 = 0
            g = 1 - dynamic_depth
        elsif dynamic_profile = 8 and (k - 1) mod accent_period <> 0
            g = 1 - dynamic_depth
        endif
        gain#[k] = g

        side = 1
        if k mod 2 = 1
            side = -1
        endif
        p = 0
        if spatial_profile = 3
            p = side
        elsif spatial_profile = 4 and nWritten > 1
            p = 2 * x - 1
        elsif spatial_profile = 5 and nWritten > 1
            p = 1 - 2 * x
        elsif spatial_profile = 6 and nWritten > 2
            p = (1 - v) / (1 - m)
            if spatial_centre > 0
                p = -p
            endif
        elsif spatial_profile = 7 and nWritten > 1
            p = side * (1 - x)
        elsif spatial_profile = 8 and nWritten > 1
            p = side * x
        endif
        if spatialOn
            p = max(-1, min(1, spatial_centre + spatial_extent * p))
            pan#[k] = p
            gL#[k] = g
            gR#[k] = g
            if p <> 0
                gL#[k] = g * sqrt(2) * cos((p + 1) * pi / 4)
                gR#[k] = g * sqrt(2) * sin((p + 1) * pi / 4)
            endif
        else
            gL#[k] = g
            gR#[k] = g
        endif
    endfor
    minGain = 1
    maxGain = 1
    if nWritten > 0
        minGain = min(gain#)
        maxGain = max(gain#)
    endif

    # ============================================================
    # ASSEMBLY
    # ============================================================
    if verbose
        appendInfoLine: "Writing ", nWritten, " repetitions..."
    endif

    # The source itself is never changed. Mono + spatial works on a stereo copy.
    work = sound
    if spatialOn and numChannels = 1
        selectObject: sound
        work = Convert to stereo
    endif

    @cutPart: unitA, unitB
    segment = cutPart.id
    unitShift = 1
    if repeat_placement < 3
        # Same samples, cut at the unrounded musical times: keeps edge fades
        # exactly where earlier versions put them.
        selectObject: work
        sourceExtractStart = sourceStart + (selectedBeat - 1) * secondsPerBeat
        timed = Extract part: sourceExtractStart, sourceExtractStart + noteDuration, "rectangular", 1.0, "no"
        timedN = Get number of samples
        if timedN = unitN
            removeObject: segment
            segment = timed
            unitShift = 0
        else
            removeObject: timed
        endif
        selectObject: segment
    endif

    # Check level (the pre-scan already informed beat selection)
    segment_rms = Get root-mean-square: 0, 0
    if segment_rms = undefined
        segment_rms = 0
    endif
    if segment_rms < silence_thresh_lin
        if verbose
            appendInfoLine: "Note: the repetition unit is below the silence threshold (RMS = ", fixed$(20 * log10(segment_rms + 1e-12), 1), " dB)"
        endif
    endif

    fadeDur = 0
    if boundary = 2
        # fades follow the musical start and length of the unit, which may lie a
        # fraction of a sample beside its cuts (as in earlier versions)
        segDur = noteDuration
        unitStart = (selectedBeat - 1) * secondsPerBeat
        if repeat_placement = 3
            segDur = unitN * dx
            unitStart = unitA * dx
        endif
        if unitShift
            Shift times by: edge0 + unitA * dx - sourceStart - unitStart
        endif
        fadeDur = min(fade_duration_s, segDur * 0.3)
        if fadeDur > 0
            Fade in: 0, 0, fadeDur, "yes"
            Fade out: 0, segDur - fadeDur, fadeDur, "yes"
        endif
    endif

    # Parts in playing order; joined in one step
    nParts = 0
    if regionA > 0
        @cutPart: 0, regionA
        @addPart: cutPart.id, 0, regionA, 1, 1
    endif
    for k from 1 to nWritten
        selectObject: segment
        copy = Copy: "repetition"
        if spatialOn
            if gL#[k] <> 1 or gR#[k] <> 1
                Formula: "self * if row = 1 then " + string$(gL#[k]) + " else " + string$(gR#[k]) + " fi"
            endif
        elsif gain#[k] <> 1
            Formula: "self * " + string$(gain#[k])
        endif
        @addPart: copy, unitA, unitB, gL#[k], gR#[k]
    endfor
    if regionB < sourceN
        @cutPart: regionB, sourceN
        @addPart: cutPart.id, regionB, sourceN, 1, 1
    endif
    if nParts = 0
        exitScript: "Nothing to write."
    endif

    selectObject: partId1
    for zp from 2 to nParts
        plusObject: partId'zp'
    endfor
    if nParts > 1
        result = Concatenate
    else
        result = Copy: "result"
    endif
    for zp from 1 to nParts
        removeObject: partId'zp'
    endfor
    removeObject: segment

    # --- Crossfade at the joins: duration and timing stay as they are ---
    xfadeMax = 0
    if boundary = 3 and fade_duration_s > 0
        at = partB1 - partA1
        for zp from 2 to nParts
            zq = zp - 1
            len = partB'zp' - partA'zp'
            left = partB'zq'
            # nothing to smooth where the source simply goes on
            if left <> partA'zp' or partL'zq' <> partL'zp' or partR'zq' <> partR'zp'
                f = min(round(fade_duration_s * sampleRate), floor(len / 2))
                if f >= 1
                    xfadeMax = max(xfadeMax, f)
                    selectObject: result
                    w$ = "(0.5 - 0.5 * cos(pi * (col - " + string$(at) + " - 0.5) / " + string$(f) + "))"
                    old$ = "(if " + string$(left - at) + " + col <= " + string$(sourceN) + " then object[" + string$(work) + ", row, " + string$(left - at) + " + col] else 0 fi)"
                    lev$ = "(if row = 1 then " + string$(partL'zq') + " else " + string$(partR'zq') + " fi)"
                    nch = Get number of channels
                    Formula (part): at * dx, (at + f) * dx, 1, nch, w$ + " * self + (1 - " + w$ + ") * " + lev$ + " * " + old$
                endif
            endif
            at = at + len
        endfor
    endif

    selectObject: result
    Rename: sound_name$ + "_beatRepeat_" + presetName$
    resultN = Get number of samples
    resNumCh = Get number of channels
    resultDuration = resultN / sampleRate
    finalPeak = Get absolute extremum: 0, 0, "None"
    if resultN <> expectedN
        exitScript: "Internal check failed: " + string$(resultN) + " samples written, " + string$(expectedN) + " expected."
    endif

    # --- Clipping guard: only for peaks that panning or crossfading caused ---
    globalGain = 1
    if finalPeak > 1 and finalPeak > sourcePeak * 1.000001
        globalGain = max(0.99, sourcePeak) / finalPeak
        Formula: "self * " + string$(globalGain)
        finalPeak = Get absolute extremum: 0, 0, "None"
    endif

    # --- Insert / entire range: is the source really all there? ---
    sourceDiff = undefined
    if repeat_placement > 1
        selectObject: work
        check = Copy: "check"
        Formula: "if col <= " + string$(regionA) + " then self * " + string$(globalGain) + " - object[" + string$(result) + ", row, col] else if col > " + string$(regionA + xfadeMax) + " then self * " + string$(globalGain) + " - object[" + string$(result) + ", row, col + " + string$(writtenN) + "] else 0 fi fi"
        sourceDiff = Get absolute extremum: 0, 0, "None"
        removeObject: check
    endif
    if work <> sound
        removeObject: work
    endif
    coverage = 100 * (sourceN - omittedN) / sourceN
    beforeEnd = regionA / sampleRate
    repeatedDuration = writtenN / sampleRate
endproc

procedure drawSingle
    # ============================================================
    # VISUALIZATION  (current Praat AudioTools suite styling)
    # Source -> beat-repeat map -> Output -> Summary. Everything is drawn
    # from the cuts, gains and positions used in the assembly.
    # ============================================================
    if draw_visualization
        appendInfoLine: ""
        appendInfoLine: "Drawing visualization..."

        Erase all
        Black
        Solid line
        Line width: 1

        display_name$ = replace$(sound_name$, "_", "\_ ", 0)

        # Mono, zero-based display copies.
        selectObject: sound
        vizOrig = Convert to mono
        Shift times by: -sourceStart
        selectObject: result
        vizResult = Convert to mono
        selectObject: vizOrig
        oPeak = Get absolute extremum: 0, 0, "None"
        selectObject: vizResult
        rPeak = Get absolute extremum: 0, 0, "None"
        sharedAmp = max(oPeak, rPeak, 0.001) * 1.15

        if skip_silence and repeat_placement < 3
            skipStr$ = "ON (" + fixed$(silence_threshold_dB, 0) + " dB)"
        else
            skipStr$ = "OFF"
        endif
        boundary1$ = "hard"
        boundary2$ = "edge fades " + fixed$(fadeDur * 1000, 1) + " ms"
        boundary3$ = "crossfade " + fixed$(xfadeMax / sampleRate * 1000, 1) + " ms"
        boundaryStr$ = boundary'boundary'$
        if repeat_placement = 3
            modeStr$ = "Entire range"
        elsif beat_selection_mode = 1
            modeStr$ = "Specific beat"
        elsif beat_selection_mode = 2
            modeStr$ = "Random beat"
        elsif beat_selection_mode = 3
            modeStr$ = "Beat range"
        else
            modeStr$ = "Auto (1 s in)"
        endif

        # ---------------- TITLE ----------------
        Font size: 12
        Select inner viewport: 0.60, 7.70, 0.08, 0.34
        Axes: 0, 1, 0, 1
        Colour: "Black"
        Text: 0.5, "centre", 0.5, "half", "##Beat Repeat##"
        Font size: 7
        Select inner viewport: 0.60, 7.70, 0.36, 0.54
        Axes: 0, 1, 0, 1
        Colour: "{0.35, 0.35, 0.52}"
        Text: 0.5, "centre", 0.5, "half", presetName$ + "  |  " + display_name$ + "  |  " + plcName$ + "  |  " + dynName$ + "  |  " + spaName$

        # ---------------- SOURCE ----------------
        unitT1 = unitA / sampleRate
        unitT2 = unitB / sampleRate
        regT1 = regionA / sampleRate
        regT2 = regionB / sampleRate
        Font size: 7
        Select inner viewport: 0.60, 7.70, 0.85, 1.75
        Axes: 0, duration, -sharedAmp, sharedAmp
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, duration, -sharedAmp, sharedAmp
        if repeat_placement = 1 and regionB > regionA
            Paint rectangle: "{0.94, 0.90, 0.98}", regT1, regT2, -sharedAmp, sharedAmp
        endif
        Paint rectangle: "{1.00, 0.94, 0.86}", unitT1, unitT2, -sharedAmp, sharedAmp
        selectObject: vizOrig
        Colour: "{0.55, 0.55, 0.60}"
        Draw: 0, duration, -sharedAmp, sharedAmp, "no", "Curve"
        Select inner viewport: 0.60, 7.70, 0.85, 1.75
        Axes: 0, duration, -sharedAmp, sharedAmp
        Line width: 1.5
        Colour: "{0.95, 0.55, 0.20}"
        Draw line: unitT1, -sharedAmp, unitT1, sharedAmp
        Draw line: unitT2, -sharedAmp, unitT2, sharedAmp
        Colour: "{0.48, 0.33, 0.72}"
        Dashed line
        Draw line: regT1, -sharedAmp, regT1, sharedAmp
        Draw line: regT2, -sharedAmp, regT2, sharedAmp
        Solid line
        Line width: 1
        Colour: "Black"
        if repeat_placement = 1
            Text top: "no", "##Source## — orange: repetition unit; purple dashed: region replaced"
        else
            Text top: "no", "##Source## — orange: repetition unit; purple dashed: insertion point"
        endif
        Select inner viewport: 0.60, 7.70, 0.85, 1.75
        Axes: 0, duration, -sharedAmp, sharedAmp
        Draw inner box
        @niceStep: duration
        Marks bottom every: 1, niceStep.step, "yes", "yes", "no"

        # ---------------- BEAT-REPEAT MAP ----------------
        # lanes: candidate slices | gain of every presentation | position
        mapTop = 2.30
        mapBot = 4.45
        if spatialOn
            mapBot = 5.15
        endif
        Font size: 6
        Select inner viewport: 0.60, 7.70, mapTop, mapBot
        Axes: 0, 7.10, mapBot, mapTop
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, 7.10, mapBot, mapTop
        xBase = 0.85
        xSpan = 6.05

        lane = totalBeats
        if hasRange
            lane = max(lane, rangeEnd)
        endif
        cellW = xSpan / lane
        yc0 = mapTop + 0.62
        yc1 = mapTop + 0.38
        for b from 1 to lane
            beatColor$ = "{0.88, 0.88, 0.90}"
            if b <= totalBeats
                beatColor$ = "{0.30, 0.53, 0.82}"
                if beatSilent#[b] = 1
                    beatColor$ = "{0.72, 0.72, 0.76}"
                endif
            endif
            Paint rectangle: beatColor$, xBase + (b - 0.95) * cellW, xBase + (b - 0.05) * cellW, yc0, yc1
        endfor
        if hasRange
            Colour: "{0.48, 0.33, 0.72}"
            Line width: 1.5
            Draw rectangle: xBase + (rangeStart - 1) * cellW, xBase + rangeEnd * cellW, yc0 + 0.06, yc1 - 0.06
        endif
        ux0 = xBase + (selectedBeat - 1) * cellW
        ux1 = ux0 + cellW
        if repeat_placement = 3
            ux1 = xBase + rangeEnd * cellW
        endif
        Colour: "{0.95, 0.55, 0.20}"
        Line width: 2
        Draw rectangle: ux0, ux1, yc0 + 0.02, yc1 - 0.02

        # presentations: untouched original (blue), written ones (purple)
        nShow = num_repeats
        nOrig = num_repeats - nWritten
        repW = xSpan / nShow
        yg0 = mapTop + 1.78
        gH = 0.70
        Line width: 1
        Colour: "{0.80, 0.80, 0.84}"
        Draw line: xBase, yg0, xBase + xSpan, yg0
        Draw line: xBase, yg0 - gH, xBase + xSpan, yg0 - gH
        for r from 1 to nShow
            if r <= nOrig
                g = 1
                barColor$ = "{0.30, 0.53, 0.82}"
            else
                g = gain#[r - nOrig]
                barColor$ = "{0.48, 0.33, 0.72}"
            endif
            Paint rectangle: barColor$, xBase + (r - 0.93) * repW, xBase + (r - 0.07) * repW, yg0, yg0 - gH * g
        endfor
        Colour: "{0.95, 0.55, 0.20}"
        Line width: 1.3
        Draw line: 0.5 * (ux0 + ux1), yc0 + 0.06, xBase + 0.5 * repW, yg0 - gH - 0.05
        Line width: 1

        if spatialOn
            ypL = mapTop + 2.12
            ypR = mapTop + 2.62
            yp = 0.5 * (ypL + ypR)
            Colour: "{0.80, 0.80, 0.84}"
            Draw line: xBase, ypL, xBase + xSpan, ypL
            Draw line: xBase, ypR, xBase + xSpan, ypR
            Dotted line
            Draw line: xBase, yp, xBase + xSpan, yp
            Solid line
            for r from 1 to nWritten
                px = xBase + (nOrig + r - 0.5) * repW
                py = yp + pan#[r] * 0.25
                if r > 1
                    Colour: "{0.70, 0.62, 0.84}"
                    Draw line: pxOld, pyOld, px, py
                endif
                pxOld = px
                pyOld = py
            endfor
            for r from 1 to nWritten
                Paint circle (mm): "{0.48, 0.33, 0.72}", xBase + (nOrig + r - 0.5) * repW, yp + pan#[r] * 0.25, 0.7
            endfor
        endif

        Select inner viewport: 0.60, 7.70, mapTop, mapBot
        Axes: 0, 7.10, mapBot, mapTop
        Colour: "{0.28, 0.28, 0.28}"
        Text: 0.08, "left", 0.5 * (yc0 + yc1), "half", "beats"
        Text: 0.08, "left", yg0 - 0.5 * gH, "half", "gain"
        Text: xBase - 0.06, "right", yg0, "half", "0"
        Text: xBase - 0.06, "right", yg0 - gH, "half", "1"
        if spatialOn
            Text: 0.08, "left", yp, "half", "position"
            Text: xBase - 0.06, "right", ypL, "half", "L"
            Text: xBase - 0.06, "right", ypR, "half", "R"
        endif
        Text: xBase, "left", mapTop + 0.17, "half", "blue: active, grey: silent, orange: unit" + if hasRange then ", purple: range" else "" fi
        Text: xBase + xSpan, "right", mapTop + 0.17, "half", modeStr$ + ": " + replace$(shiftReport$, "#", "\# ", 0)
        Text: xBase, "left", yg0 + 0.14, "half", if nOrig > 0 then "blue: original, untouched; purple: written repetitions" else "purple: written repetitions" fi
        Text: xBase + xSpan, "right", yg0 + 0.14, "half", string$(num_repeats) + " presentations, gains " + fixed$(minGain, 2) + " to " + fixed$(maxGain, 2)
        Font size: 7
        Select inner viewport: 0.60, 7.70, mapTop, mapBot
        Axes: 0, 1, 0, 1
        Colour: "Black"
        Text top: "no", "##Beat-repeat map##"
        Select inner viewport: 0.60, 7.70, mapTop, mapBot
        Draw inner box

        # ---------------- OUTPUT ----------------
        outTop = mapBot + 0.32
        outBot = outTop + 0.90
        outT1 = regionA / sampleRate
        outT2 = outT1 + repeatedDuration
        Font size: 7
        Select inner viewport: 0.60, 7.70, outTop, outBot
        Axes: 0, resultDuration, -sharedAmp, sharedAmp
        Paint rectangle: "{0.97, 0.97, 0.97}", 0, resultDuration, -sharedAmp, sharedAmp
        if nWritten > 0
            Paint rectangle: "{0.94, 0.90, 0.98}", outT1, outT2, -sharedAmp, sharedAmp
        endif
        selectObject: vizResult
        Colour: "{0.48, 0.33, 0.72}"
        Draw: 0, resultDuration, -sharedAmp, sharedAmp, "no", "Curve"
        Select inner viewport: 0.60, 7.70, outTop, outBot
        Axes: 0, resultDuration, -sharedAmp, sharedAmp
        Colour: "Black"
        Text top: "no", "##Output## — shaded: written repetitions, " + string$(nWritten) + " x " + fixed$(unitDuration * 1000, 1) + " ms" + if resNumCh > 1 then " (channels averaged for display)" else "" fi
        Select inner viewport: 0.60, 7.70, outTop, outBot
        Axes: 0, resultDuration, -sharedAmp, sharedAmp
        Draw inner box
        @niceStep: resultDuration
        Marks bottom every: 1, niceStep.step, "yes", "yes", "no"
        Text bottom: "yes", "Time (s)"

        # ---------------- SUMMARY ----------------
        sumTop = outBot + 0.55
        sumBot = sumTop + 0.85
        Font size: 6
        Select inner viewport: 0.60, 7.70, sumTop, sumBot
        Axes: 0, 1, 0, 1
        Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
        Colour: "{0.28, 0.28, 0.28}"
        Text: 0.012, "left", 0.62, "half", fixed$(bpm, 2) + " BPM  |  " + note_name$ + "  |  unit " + fixed$(unitDuration * 1000, 1) + " ms  |  " + string$(num_repeats) + " presentations, " + string$(nWritten) + " written  |  source coverage " + fixed$(coverage, 1) + " percent"
        Text: 0.012, "left", 0.39, "half", "Dynamics: " + dynName$ + ", gains " + fixed$(minGain, 2) + " to " + fixed$(maxGain, 2) + "  |  space: " + spaName$ + if spatialOn then ", extent " + fixed$(spatial_extent, 2) + ", centre " + fixed$(spatial_centre, 2) else "" fi + "  |  boundaries: " + boundaryStr$
        Text: 0.012, "left", 0.16, "half", "Silence skip " + skipStr$ + ", silent " + string$(silentCount) + "/" + string$(totalBeats) + "  |  duration " + fixed$(duration, 2) + " to " + fixed$(resultDuration, 2) + " s  |  " + string$(resNumCh) + " ch  |  peak " + fixed$(finalPeak, 3) + "  |  global gain " + fixed$(20 * log10(globalGain), 2) + " dB"
        Font size: 7
        Select inner viewport: 0.60, 7.70, sumTop, sumBot
        Axes: 0, 1, 0, 1
        Colour: "Black"
        Text: 0.012, "left", 0.85, "half", "##Summary##"
        Draw inner box

        Font size: 10
        Line width: 1
        Select outer viewport: 0, 8, 0, sumBot + 0.15
        removeObject: vizOrig, vizResult
    endif
endproc

procedure reportSingle
    # === Final Info ===
    appendInfoLine: ""
    appendInfoLine: "=== Result ==="
    appendInfoLine: "Presentations: ", num_repeats, " in total = ", num_repeats - nWritten, " original + ", nWritten, " written by the script"
    if repeat_placement > 1 and nWritten = 0
        appendInfoLine: "NOTE: 1 presentation is the original itself, so nothing was added; use 2 or more."
    endif
    if repeat_placement = 1
        if omittedN > 0
            appendInfoLine: "Placement: Replace; ", fixed$(omittedN / sampleRate, 4), " s of the range replaced on purpose (not heard)"
        else
            appendInfoLine: "Placement: Replace; the unit takes its own place, no source position lost"
        endif
    else
        appendInfoLine: "Placement: ", plcName$, "; ", fixed$(repeatedDuration, 4), " s added at ", fixed$(beforeEnd, 4), " s"
    endif
    appendInfoLine: "Source coverage: ", fixed$(coverage, 2), " percent"
    if repeat_placement > 1
        if sourceDiff < 1e-9
            appendInfoLine: "Source check: complete, every sample compared", if xfadeMax > 0 then " (except " + string$(xfadeMax) + " inside the crossfade)" else "" fi
        else
            appendInfoLine: "WARNING: source check found a difference of ", sourceDiff
        endif
    endif
    appendInfoLine: "Dynamics: ", dynName$, if dynamic_profile = 1 then "" else ", depth " + string$(dynamic_depth) fi, if dynamic_profile = 2 then ", decay " + string$(amplitude_decay) else "" fi, if dynamic_profile = 8 then ", period " + string$(accent_period) else "" fi, "; gains ", fixed$(minGain, 4), " to ", fixed$(maxGain, 4)
    if spatialOn
        appendInfoLine: "Space: ", spaName$, ", extent ", spatial_extent, ", centre ", spatial_centre, if nWritten > 0 then "; positions " + fixed$(min(pan#), 2) + " to " + fixed$(max(pan#), 2) else "" fi
        if numChannels = 1
            appendInfoLine: "  mono source: output is stereo, surrounding source equal in both channels, constant-power panning"
        else
            appendInfoLine: "  stereo source: balance of the two channels (not mixed); the stereo image of the repetitions changes"
        endif
    elsif spatialNote$ <> ""
        appendInfoLine: "Space: ", spaName$, " ", spatialNote$
    else
        appendInfoLine: "Space: Neutral, channels untouched"
    endif
    if boundary = 1
        appendInfoLine: "Boundaries: hard"
    elsif boundary = 2
        appendInfoLine: "Boundaries: edge fades of ", fixed$(fadeDur * 1000, 1), " ms on the written repetitions; duration unchanged"
    else
        appendInfoLine: "Boundaries: crossfade at the joins, up to ", fixed$(xfadeMax / sampleRate * 1000, 1), " ms; duration unchanged"
    endif
    if globalGain < 1
        appendInfoLine: "Global gain: ", fixed$(20 * log10(globalGain), 2), " dB on the whole output, to avoid clipping"
    else
        appendInfoLine: "Global gain: none"
    endif
    appendInfoLine: "Duration: ", fixed$(duration, 4), " s -> ", fixed$(resultDuration, 4), " s (", sourceN, " -> ", resultN, " samples)"
    selectObject: result
    appendInfoLine: "Created: ", selected$("Sound"), ", ", resNumCh, " channel(s), peak ", fixed$(finalPeak, 3)
endproc

# ============================================================
procedure toCut: .t
    .k = floor((sourceStart + .t - x1) / dx) + 1
    .k = max(0, min(sourceN, .k))
endproc

procedure cutPart: .a, .b
    selectObject: work
    .t1 = edge0 + .a * dx
    .t2 = edge0 + .b * dx
    if .a = 0
        .t1 = sourceStart
    endif
    if .b = sourceN
        .t2 = sourceEnd
    endif
    .id = Extract part: .t1, .t2, "rectangular", 1.0, "no"
endproc

procedure niceStep: .span
    .raw = .span / 8
    .p = 10 ^ floor(log10(.raw))
    .step = 10 * .p
    if .raw / .p < 1.5
        .step = .p
    elsif .raw / .p < 3.5
        .step = 2 * .p
    elsif .raw / .p < 7.5
        .step = 5 * .p
    endif
endproc

procedure addPart: .id, .a, .b, .l, .r
    nParts = nParts + 1
    partId'nParts' = .id
    partA'nParts' = .a
    partB'nParts' = .b
    partL'nParts' = .l
    partR'nParts' = .r
endproc
