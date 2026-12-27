# ============================================================
# Praat AudioTools - Symmetric_Group_Permuter.praat
# Symmetric Group Permuter
# Segment permutation and iteration in S(n)
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 2.4 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# WHAT THIS DOES
#   Cuts the selected Sound into n segments - equal-duration
#   slices, safe-cut equal slices, silence/intensity events,
#   energy-change points, or intervals lifted from a paired
#   TextGrid - reorders those
#   segments according to a permutation sigma of Sn (the symmetric
#   group on {1..n}), raises sigma to the k-th power, and
#   reassembles the reordered segments into a single new Sound
#   using "Concatenate with overlap...", so no boundary lands as
#   a hard, clicking edit.
#
#   sigma can be typed directly in cycle notation, or generated
#   from a small library of named group elements (Preset, below),
#   which is the more usual way to explore Sn without having to
#   hand-write cycles. Whichever way sigma is obtained, the script
#   also computes and reports its actual group-theoretic profile -
#   cycle type, order, parity, and transposition count - for both
#   sigma itself and sigma^k, and can draw that structure.
#
# PERMUTATION CONVENTION (read this before typing cycles)
#   sigma(i) is read as "segment i MOVES TO output position
#   sigma(i)". So (1 3 2) means: segment 1 -> position 3, segment
#   3 -> position 2, segment 2 -> position 1; any segment not
#   named (e.g. segment 4 when n=4) stays a fixed point. This is
#   the ordinary "where does element i go" reading of cycle
#   notation, not its inverse ("what fills slot i"). Both readings
#   are legitimate conventions and differ only by sigma vs
#   sigma^-1, so the choice is stated explicitly here rather than
#   left to guesswork. sigma^k is sigma composed with itself k
#   times; k = 0 gives the untouched (identity) order and a
#   negative k applies the inverse permutation |k| times. All
#   presets below are built directly as sigma in this same
#   convention, so Iterations_k applies identically to them.
#
# GROUP-THEORETIC PRESETS
#   Preset picks a named element of Sn and overrides
#   Permutation_cycles entirely (that field, and its parser, are
#   only consulted when Preset = Custom):
#     Identity              - sigma(i) = i for all i. Order 1.
#     Reverse                - sigma(i) = n - i + 1. The
#       order-reversing involution; order 2 for n > 1 (order 1
#       only for n = 1). For odd n, the middle segment is a fixed
#       point but the remaining pairs are still transpositions.
#     Adjacent Transposition - swaps segments 1 and 2, identity
#       elsewhere. The simplest odd permutation, a single
#       transposition; needs n >= 2.
#     Pairwise Swap           - (1 2)(3 4)...; a local order-2
#       involution. For odd n the final segment remains fixed.
#     Cyclic Shift            - sigma(i) = ((i - 1 + s) mod n) + 1,
#       s = Shift_amount reduced mod n. An n-cycle whenever
#       gcd(s, n) = 1; otherwise it decomposes into gcd(s, n)
#       disjoint cycles of equal length n / gcd(s, n).
#     Random Permutation      - a uniform-random element of Sn,
#       Fisher-Yates shuffled under Random_seed (0 draws a
#       clock-derived seed, reported in the output).
#     Random Involution       - random maximal set of disjoint
#       transpositions; order 2, with one fixed point only when n
#       is odd.
#     Random Long Cycle       - a uniformly random single n-cycle;
#       all segments belong to one orbit and order = n (n > 1).
#     Derangement              - a uniform-random element of Sn
#       with NO fixed points, found by rejection sampling of the
#       above shuffle (bounded tries; n = 1 has no derangement and
#       falls back to the identity with a warning).
#
# GROUP-THEORETIC DIAGNOSTICS (computed, not asked for)
#   For both sigma and sigma^k the script decomposes the
#   permutation into disjoint cycles and reports:
#     cycle type    - the partition of n given by the cycle
#                      lengths, longest first (e.g. "3+2+1").
#     order           - lcm of the cycle lengths; the smallest
#                      m > 0 with (sigma^k)^m = identity.
#     parity          - "even"/"odd", i.e. the sign of the
#                      permutation, from the parity of
#                      sum(length - 1) over all cycles.
#     transpositions - that same sum(length - 1): the minimum
#                      number of transpositions the permutation
#                      decomposes into.
#     fixed points    - segments that do not move at all (the
#                      1-cycles).
#
# METHOD NOTES / DELIBERATE ADDITIONS
#   - "Concatenate with overlap..." concatenates whichever Sound
#     objects are selected in LIST order (creation order), not in
#     the order they were selected. This script therefore extracts
#     every segment directly into its final sequence position, so
#     the objects list order already IS the permuted order; nothing
#     needs to be re-sorted before concatenation.
#   - The crossfade is capped at half of the shortest of the n
#     segments so a fade can never overrun into a segment's own far
#     boundary.
#   - Equal Durations + Safe Cut keeps the equal temporal grid but
#     moves each interior cut by at most 20 ms (or 20% of one
#     nominal segment) to a local Intensity minimum.
#   - Acoustic Change Points (energy) searches around each nominal
#     boundary for the strongest local Intensity change. It is an
#     energy-change detector intended for legato material, not a
#     full spectral-flux segmentation claim.
#   - Silence/Intensity mode cannot promise exactly n boundaries on
#     arbitrary material. It detects silent/sounding transitions,
#     then either thins them (evenly, if there are more than
#     needed) or pads them (by bisecting the largest remaining gap,
#     if there are fewer than needed) until exactly n-1 interior
#     boundaries exist. Both adjustments are reported.
#   - TextGrid mode reads a single interval tier of a TextGrid that
#     must already be selected together with the Sound. It requires
#     at least n intervals and does not invent boundaries if there
#     are fewer; it exits with a clear message instead.
#   - Added form fields beyond the bare spec: Silence_threshold_dB
#     and Minimum_pitch_for_silence_Hz (Silence/Intensity mode
#     needs both and they should not be hardcoded), TextGrid_tier
#     (a TextGrid can have more than one tier), and Play_result.
#   - Iterations_k accepts 0 and negative integers, not just
#     positive powers, since sigma^0 and sigma^-1 are both
#     well-defined and useful.
#
# REPETITION AND MUSICAL FORM (v2.4)
#   A single permutation reorders the segments once. The repetition
#   modes string several permutation states of the SAME sigma into one
#   Sound. Every state is computed from sigma itself and rendered from
#   the original segments; no state is made from an earlier output.
#
#   Repetition_mode           passes heard            active settings
#     Single Permutation      sigma^k                 Iterations_k
#     Fixed Repetition        sigma^k, repeated       Iterations_k,
#                                                     Number_of_passes
#     Progressive Repetition  k, k+step, k+2 step...  Iterations_k,
#                                                     Number_of_passes,
#                                                     Exponent_step
#     Complete Orbit          sigma^0 .. sigma^(m-1)  Include_closing_
#                             (m = order of sigma)    identity
#     Palindromic Progression out and back; the       as Progressive;
#                             turning point is heard  Number_of_passes =
#                             once                    outward passes
#                                                     (total 2P - 1)
#   Segment repetition (all modes, also Single) repeats chosen source
#   segments in place, Segment_occurrences times in total. It happens
#   at rendering only: sigma stays a bijection, and a sequence with
#   repeated segments is NOT an element of S(n). Fixed Points and Moved
#   Segments are judged per pass; Random Selection is drawn once.
#
#   Joints: segments inside a pass use Crossfade_duration_ms; passes use
#   Inter_pass_crossfade_ms. A silence replaces the crossfade at its
#   joint; the edges next to it get a fade of the segment crossfade
#   length, inside the segments, so the silence keeps its full length.
#
#   Musical_preset fills in these settings (never the permutation).
#   They start at sigma^0 instead of Iterations_k, except Fixed-Point
#   Anchors (sigma^1, because in sigma^0 every segment is a fixed point)
#   and Stuttering Structure (a Single Permutation, uses Iterations_k).
#   Not every combination has an audible effect: the Info window says
#   when all passes are equal, only two states alternate, or nothing was
#   selected for repetition.
# ============================================================

# === Input Validation ===
nSelectedSounds = numberOfSelected("Sound")
if nSelectedSounds <> 1
    exitScript: "Please select exactly one Sound object."
endif

snd = selected("Sound")
sndName$ = selected$("Sound")

# Grab this now: any later "selectObject: snd" (needed just to query
# duration, extract segments, etc.) silently deselects everything
# else, including a TextGrid the user paired with the Sound. Capture
# its ID up front so "Use Selected TextGrid" mode still has it later.
nSelectedTextGridsAtStart = numberOfSelected("TextGrid")
if nSelectedTextGridsAtStart = 1
    pairedTextGrid = selected("TextGrid")
else
    pairedTextGrid = -1
endif

# Changelog v2.4 (2026):
#   - NEW Repetition_mode, segment repetition, silences, eight musical
#     presets, Permutation Evolution Map, optional TextGrid.
#   - Defaults give the same samples and object name as v2.3.
#   - FORM CHANGED: four fields added at the end (runScript: calls need
#     them). Segmentation_mode is now a menu instead of five buttons,
#     which keeps the form at its v2.3 height. The other new settings
#     are in a second window (Edit_repetition_settings).
#   - The order of sigma is reported as "> 1e15" instead of a rounded
#     number when it is too large to be computed exactly.
#   - The random generator is returned to its unpredictable state at the
#     end; v2.3 left it seeded after a random preset.
#
# Changelog v2.3 (2026):
#   - VISUALIZATION / UI STANDARDIZATION ONLY. Audio analysis,
#     DSP, scheduling and rendering are unchanged from the
#     previous version.
#   - Adopted the Praat AudioTools 8-inch visualization header,
#     suite typography, neutral panel backgrounds, summary-style
#     reporting and full-page Picture export restoration.
#   - Preserved the script-specific diagnostic / transformation
#     views rather than replacing them with generic plots.
#
form Symmetric Group Permuter v2.4
    comment Segment permutation and iteration in S(n)
    optionmenu Preset: 1
        option Custom (use Permutation_cycles below)
        option Identity
        option Reverse
        option Adjacent Transposition
        option Pairwise Swap
        option Cyclic Shift
        option Random Permutation
        option Random Involution
        option Random Long Cycle
        option Derangement
    optionmenu Segmentation_mode: 1
        option Equal Durations
        option Equal Durations + Safe Cut
        option Silence/Intensity Threshold
        option Acoustic Change Points (energy)
        option Use Selected TextGrid
    natural Group_degree_n 4
    sentence Permutation_cycles (1 3 2)
    natural Shift_amount 1
    integer Random_seed 0
    positive Crossfade_duration_ms 5.0
    integer Iterations_k 1
    positive Silence_threshold_dB 25.0
    positive Minimum_pitch_for_silence_Hz 100.0
    natural TextGrid_tier 1
    boolean Draw_visualization 1
    boolean Play_result 1
    optionmenu Musical_preset: 1
        option None (use Repetition_mode)
        option Rotating Ostinato
        option Evolving Phrase
        option Cyclic Return
        option Symmetric Arch
        option Stuttering Structure
        option Fixed-Point Anchors
        option Moving Fragments
        option Broken Continuity
    optionmenu Repetition_mode: 1
        option Single Permutation
        option Fixed Repetition
        option Progressive Repetition
        option Complete Orbit
        option Palindromic Progression
    boolean Edit_repetition_settings 0
    boolean Create_TextGrid 0
endform

warnLines$ = ""
usedSeed = 0

# ============================================================
# REPETITION SETTINGS
# ============================================================
maxOccurrences = 5000
chosenMode = repetition_mode
@formDefaults

# Keep Edit_repetition_settings off for batch use: recent Praat versions
# end a script silently at a pause window when there is no GUI.
if edit_repetition_settings
    repeat
        beginPause: "Repetition and Musical Form"
            natural: "Number_of_passes", string$(number_of_passes)
            integer: "Exponent_step", string$(exponent_step)
            boolean: "Include_closing_identity", include_closing_identity
            optionmenu: "Segment_repetition_mode", segment_repetition_mode
                option: "None"
                option: "All Segments"
                option: "Selected Segments"
                option: "Fixed Points"
                option: "Moved Segments"
                option: "Random Selection"
            sentence: "Selected_segment_indices", selected_segment_indices$
            natural: "Segment_occurrences", string$(segment_occurrences)
            real: "Random_selection_probability", string$(random_selection_probability)
            real: "Inter_pass_silence_ms", string$(inter_pass_silence_ms)
            real: "Inter_repeat_silence_ms", string$(inter_repeat_silence_ms)
            real: "Inter_pass_crossfade_ms", string$(inter_pass_crossfade_ms)
            positive: "Maximum_output_duration_seconds", string$(maximum_output_duration_seconds)
        clicked = endPause: "Cancel", "Standards", "OK", 3, 1
        if clicked = 2
            @formDefaults
        endif
    until clicked <> 2
endif

if inter_pass_silence_ms < 0 or inter_repeat_silence_ms < 0 or inter_pass_crossfade_ms < 0
    exitScript: "Silence and crossfade durations cannot be negative."
endif
if random_selection_probability < 0 or random_selection_probability > 1
    exitScript: "Random_selection_probability must lie between 0 and 1."
endif

# Names of the settings in force (a musical preset may have set them)
repName$[1] = "Single Permutation"
repName$[2] = "Fixed Repetition"
repName$[3] = "Progressive Repetition"
repName$[4] = "Complete Orbit"
repName$[5] = "Palindromic Progression"
modeName$ = repName$[repetition_mode]
segName$[1] = "None"
segName$[2] = "All Segments"
segName$[3] = "Selected Segments"
segName$[4] = "Fixed Points"
segName$[5] = "Moved Segments"
segName$[6] = "Random Selection"
segmentModeName$ = segName$[segment_repetition_mode]

# Any pass structure or segment repetition at all? If not, the v2.3 path
# below runs unchanged.
formActive = 0
if repetition_mode > 1
    formActive = 1
elsif segment_repetition_mode > 1 and segment_occurrences > 1
    formActive = 1
endif

procedure formDefaults
    repetition_mode = chosenMode
    startExponent = iterations_k
    number_of_passes = 4
    exponent_step = 1
    include_closing_identity = 1
    segment_repetition_mode = 1
    selected_segment_indices$ = "1 3"
    segment_occurrences = 3
    random_selection_probability = 0.35
    inter_pass_silence_ms = 0
    inter_repeat_silence_ms = 0
    inter_pass_crossfade_ms = crossfade_duration_ms
    maximum_output_duration_seconds = 600
    formName$ = "none"
    if musical_preset > 1
        formName$ = musical_preset$
        repetition_mode = 3
        startExponent = 0
    endif
    if musical_preset = 2
        number_of_passes = 8
    elsif musical_preset = 3
        number_of_passes = 5
        inter_pass_silence_ms = 400
    elsif musical_preset = 4
        repetition_mode = 4
    elsif musical_preset = 5
        repetition_mode = 5
    elsif musical_preset = 6
        repetition_mode = 1
        startExponent = iterations_k
        segment_repetition_mode = 3
    elsif musical_preset = 7
        number_of_passes = 5
        startExponent = 1
        segment_repetition_mode = 4
    elsif musical_preset = 8
        number_of_passes = 5
        segment_repetition_mode = 5
        segment_occurrences = 2
    elsif musical_preset = 9
        number_of_passes = 5
        segment_repetition_mode = 6
    endif
endproc

# ============================================================
# BASIC SOUND GEOMETRY
# ============================================================
selectObject: snd
sndXmin = Get start time
sndXmax = Get end time
dur = sndXmax - sndXmin
fs = Get sampling frequency

if dur <= 0
    exitScript: "Selected Sound has zero or negative duration."
endif

nSegs = group_degree_n

if segmentation_mode = 5 and nSegs < 1
    exitScript: "Group_degree_n must be at least 1."
endif

if dur / nSegs * fs < 4
    warnLines$ = warnLines$ + "  ! Average segment length is under 4 samples at this n; boundaries may collapse." + newline$
endif

# ============================================================
# sigma -> EITHER PARSED FROM Permutation_cycles (Preset = Custom)
# OR GENERATED FROM A NAMED GROUP-THEORETIC PRESET
# ============================================================
sigma# = zero#(nSegs)
for i from 1 to nSegs
    sigma#[i] = i
endfor

if preset = 1
    presetName$ = "Custom"

    # ------------------------------------------------------
    # CYCLE STRING PARSER -> sigma#
    # ------------------------------------------------------
    seenElements# = zero#(nSegs)
    nCyclesParsed = 0

    procedure applyCycle: .inner$
        .len = length(.inner$)
        .token$ = ""
        .nums# = zero#(max(.len, 1))
        .cnt = 0
        for .c from 1 to .len
            .ch$ = mid$(.inner$, .c, 1)
            if .ch$ = " " or .ch$ = tab$
                if length(.token$) > 0
                    .cnt = .cnt + 1
                    .nums#[.cnt] = number(.token$)
                    .token$ = ""
                endif
            else
                .token$ = .token$ + .ch$
            endif
        endfor
        if length(.token$) > 0
            .cnt = .cnt + 1
            .nums#[.cnt] = number(.token$)
        endif

        if .cnt = 1
            warnLines$ = warnLines$ + "  ! Single-element cycle (" + .inner$ + ") ignored (fixed point already)." + newline$
        elsif .cnt >= 2
            for .j from 1 to .cnt
                .a = .nums#[.j]
                if .j < .cnt
                    .b = .nums#[.j + 1]
                else
                    .b = .nums#[1]
                endif
                if .a < 1 or .a > nSegs or .b < 1 or .b > nSegs
                    exitScript: "Cycle element out of range 1.." + string$(nSegs) + " in Permutation_cycles."
                endif
                if seenElements#[.a] = 1
                    warnLines$ = warnLines$ + "  ! Element " + string$(.a) + " appears in more than one cycle; the later assignment wins." + newline$
                endif
                seenElements#[.a] = 1
                sigma#[.a] = .b
            endfor
            nCyclesParsed = nCyclesParsed + 1
        endif
    endproc

    cyclesClean$ = replace_regex$ (permutation_cycles$, "[^0-9() ,]", "", 0)
    cyclesClean$ = replace_regex$ (cyclesClean$, ",", " ", 0)
    remaining$ = cyclesClean$

    while index(remaining$, "(") > 0
        openIdx = index(remaining$, "(")
        closeIdx = index(remaining$, ")")
        if closeIdx = 0 or closeIdx < openIdx
            exitScript: "Malformed Permutation_cycles: unmatched '(' in """ + permutation_cycles$ + """."
        endif
        innerLen = closeIdx - openIdx - 1
        if innerLen > 0
            inner$ = mid$(remaining$, openIdx + 1, innerLen)
        else
            inner$ = ""
        endif
        @applyCycle: inner$
        tailStart = closeIdx + 1
        tailLen = length(remaining$) - closeIdx
        if tailLen > 0
            remaining$ = mid$(remaining$, tailStart, tailLen)
        else
            remaining$ = ""
        endif
    endwhile

    if nCyclesParsed = 0
        warnLines$ = warnLines$ + "  ! No valid cycles parsed; using the identity permutation (sigma(i) = i for all i)." + newline$
    endif

else
    # ------------------------------------------------------
    # NAMED GROUP-THEORETIC PRESET -> sigma# directly
    # ------------------------------------------------------
    if preset = 2
        presetName$ = "Identity"
        # sigma# is already the identity from the initialization above.

    elsif preset = 3
        presetName$ = "Reverse"
        for i from 1 to nSegs
            sigma#[i] = nSegs - i + 1
        endfor

    elsif preset = 4
        presetName$ = "AdjacentTransposition"
        if nSegs >= 2
            sigma#[1] = 2
            sigma#[2] = 1
        else
            warnLines$ = warnLines$ + "  ! Adjacent Transposition needs Group_degree_n >= 2; using the identity instead." + newline$
        endif

    elsif preset = 5
        presetName$ = "PairwiseSwap"
        i = 1
        while i + 1 <= nSegs
            sigma#[i] = i + 1
            sigma#[i + 1] = i
            i = i + 2
        endwhile
        # For odd n the final segment remains a fixed point.

    elsif preset = 6
        presetName$ = "CyclicShift"
        shiftEff = shift_amount mod nSegs
        if shiftEff < 0
            shiftEff = shiftEff + nSegs
        endif
        for i from 1 to nSegs
            sigma#[i] = ((i - 1 + shiftEff) mod nSegs) + 1
        endfor
        if shiftEff <> shift_amount
            warnLines$ = warnLines$ + "  ! Shift_amount reduced modulo n to " + string$(shiftEff) + "." + newline$
        endif

    elsif preset >= 7 and preset <= 10
        if preset = 7
            presetName$ = "RandomPermutation"
        elsif preset = 8
            presetName$ = "RandomInvolution"
        elsif preset = 9
            presetName$ = "RandomLongCycle"
        else
            presetName$ = "Derangement"
        endif

        if random_seed = 0
            now# = date_utc#()
            usedSeed = round(now#[3] * 86400 + now#[4] * 3600 + now#[5] * 60 + now#[6]) + 1
            if usedSeed < 1
                usedSeed = 1
            endif
        else
            usedSeed = abs(random_seed)
        endif
        random_initializeWithSeedUnsafelyButPredictably (usedSeed)

        if preset = 10 and nSegs = 1
            warnLines$ = warnLines$ + "  ! A derangement is impossible for Group_degree_n = 1; using the identity instead." + newline$

        elsif preset = 8
            # Random maximal involution: shuffle the elements, then pair
            # adjacent shuffled entries into disjoint transpositions.
            # For odd n exactly one shuffled element remains fixed.
            pool# = zero#(nSegs)
            for i from 1 to nSegs
                pool#[i] = i
            endfor
            i = nSegs
            while i >= 2
                j = randomInteger(1, i)
                tmp = pool#[i]
                pool#[i] = pool#[j]
                pool#[j] = tmp
                i = i - 1
            endwhile
            i = 1
            while i + 1 <= nSegs
                a = pool#[i]
                b = pool#[i + 1]
                sigma#[a] = b
                sigma#[b] = a
                i = i + 2
            endwhile

        elsif preset = 9
            # Uniform random n-cycle: a Fisher-Yates shuffled ordering of
            # all elements is interpreted as one cycle.  For n=1 this is
            # simply the identity.
            pool# = zero#(nSegs)
            for i from 1 to nSegs
                pool#[i] = i
            endfor
            i = nSegs
            while i >= 2
                j = randomInteger(1, i)
                tmp = pool#[i]
                pool#[i] = pool#[j]
                pool#[j] = tmp
                i = i - 1
            endwhile
            if nSegs > 1
                for i from 1 to nSegs - 1
                    sigma#[pool#[i]] = pool#[i + 1]
                endfor
                sigma#[pool#[nSegs]] = pool#[1]
            endif

        else
            # Random Permutation and Derangement retain the original
            # Fisher-Yates/rejection-sampling law.
            maxTries = 500
            tries = 0
            found = 0
            while found = 0 and tries < maxTries
                tries = tries + 1
                pool# = zero#(nSegs)
                for i from 1 to nSegs
                    pool#[i] = i
                endfor
                i = nSegs
                while i >= 2
                    j = randomInteger(1, i)
                    tmp = pool#[i]
                    pool#[i] = pool#[j]
                    pool#[j] = tmp
                    i = i - 1
                endwhile
                if preset = 7
                    found = 1
                else
                    hasFixed = 0
                    for i from 1 to nSegs
                        if pool#[i] = i
                            hasFixed = 1
                        endif
                    endfor
                    if hasFixed = 0
                        found = 1
                    endif
                endif
            endwhile

            if found = 1
                for i from 1 to nSegs
                    sigma#[i] = pool#[i]
                endfor
            else
                # A cyclic shift by one is a guaranteed derangement for every n > 1.
                warnLines$ = warnLines$ + "  ! Could not find a derangement in " + string$(maxTries) + " random draws; using the guaranteed cyclic derangement i->i+1 (mod n)." + newline$
                for i from 1 to nSegs
                    sigma#[i] = (i mod nSegs) + 1
                endfor
            endif
        endif
    endif
endif

# sigma# must be a genuine bijection on {1..nSegs}, or the inverse
# used below is not well-defined.
checkCount# = zero#(nSegs)
for i from 1 to nSegs
    v = sigma#[i]
    checkCount#[v] = checkCount#[v] + 1
endfor
badPermutation = 0
for i from 1 to nSegs
    if checkCount#[i] <> 1
        badPermutation = 1
    endif
endfor
if badPermutation = 1
    exitScript: "The resulting sigma does not describe a valid bijection on {1.." + string$(nSegs) + "}: an element is missing from or repeated across the cycles."
endif

# ============================================================
# EXPONENTIATION -> sigma^k
# ============================================================
if iterations_k >= 0
    kAbs = iterations_k
    baseSigma# = sigma#
else
    kAbs = -iterations_k
    baseSigma# = zero#(nSegs)
    for i from 1 to nSegs
        baseSigma#[sigma#[i]] = i
    endfor
    warnLines$ = warnLines$ + "  ! Iterations_k is negative: applying the inverse permutation " + string$(kAbs) + " time(s)." + newline$
endif

sigmaK# = zero#(nSegs)
for i from 1 to nSegs
    sigmaK#[i] = i
endfor
for step from 1 to kAbs
    nextSigmaK# = zero#(nSegs)
    for i from 1 to nSegs
        nextSigmaK#[i] = baseSigma#[sigmaK#[i]]
    endfor
    sigmaK# = nextSigmaK#
endfor

# inv#[p] = the source segment that sigma^k sends to output
# position p, i.e. the inverse of sigmaK#.
inv# = zero#(nSegs)
for i from 1 to nSegs
    inv#[sigmaK#[i]] = i
endfor

# ============================================================
# GROUP-THEORETIC ANALYSIS
# Cycle decomposition of both sigma and sigma^k: cycle type,
# order (lcm of cycle lengths), parity, transposition count,
# fixed-point count.
# ============================================================
procedure pgcd: .a, .b
    .x = .a
    .y = .b
    while .y <> 0
        .t = .y
        .y = .x mod .y
        .x = .t
    endwhile
    .result = .x
endproc

procedure analyzePermutation
    # Reads global permWork# (length nSegs). Leaves results in its
    # own dot-fields, copied out by the caller right after @-ing it.
    .visited# = zero#(nSegs)
    .nCycles = 0
    .fixedPoints = 0
    .order = 1
    .orderExact = 1
    .sumLenMinus1 = 0
    .cycleIdOf# = zero#(nSegs)
    .cycleLenList# = zero#(nSegs)
    for .i from 1 to nSegs
        if .visited#[.i] = 0
            .nCycles = .nCycles + 1
            .len = 0
            .j = .i
            while .visited#[.j] = 0
                .visited#[.j] = 1
                .cycleIdOf#[.j] = .nCycles
                .len = .len + 1
                .j = permWork#[.j]
            endwhile
            .cycleLenList#[.nCycles] = .len
            if .len = 1
                .fixedPoints = .fixedPoints + 1
            endif
            .sumLenMinus1 = .sumLenMinus1 + (.len - 1)
            @pgcd: .order, .len
            # 1e15 stays below the largest exactly represented integer
            if .orderExact and .order / pgcd.result <= 1e15 / .len
                .order = .order / pgcd.result * .len
            else
                .orderExact = 0
            endif
        endif
    endfor
    .order$ = string$(.order)
    if .orderExact = 0
        .order$ = "> 1e15"
    endif
    .transpositions = .sumLenMinus1
    if (.sumLenMinus1 mod 2) = 0
        .parity$ = "even"
    else
        .parity$ = "odd"
    endif

    .sortedLen# = zero#(.nCycles)
    for .c from 1 to .nCycles
        .sortedLen#[.c] = .cycleLenList#[.c]
    endfor
    for .a from 1 to .nCycles - 1
        for .b from 1 to .nCycles - .a
            if .sortedLen#[.b] < .sortedLen#[.b + 1]
                .tmp = .sortedLen#[.b]
                .sortedLen#[.b] = .sortedLen#[.b + 1]
                .sortedLen#[.b + 1] = .tmp
            endif
        endfor
    endfor
    .cycleType$ = ""
    for .c from 1 to .nCycles
        .cycleType$ = .cycleType$ + string$(.sortedLen#[.c])
        if .c < .nCycles
            .cycleType$ = .cycleType$ + "+"
        endif
    endfor
endproc

permWork# = sigma#
@analyzePermutation
sBase_nCycles = analyzePermutation.nCycles
sBase_order = analyzePermutation.order
sBase_order$ = analyzePermutation.order$
sBase_orderExact = analyzePermutation.orderExact
sBase_parity$ = analyzePermutation.parity$
sBase_fixedPoints = analyzePermutation.fixedPoints
sBase_transpositions = analyzePermutation.transpositions
sBase_cycleType$ = analyzePermutation.cycleType$
sBase_cycleIdOf# = analyzePermutation.cycleIdOf#
sBase_cycleLenList# = analyzePermutation.cycleLenList#

permWork# = sigmaK#
@analyzePermutation
sK_nCycles = analyzePermutation.nCycles
sK_order = analyzePermutation.order
sK_order$ = analyzePermutation.order$
sK_parity$ = analyzePermutation.parity$
sK_fixedPoints = analyzePermutation.fixedPoints
sK_transpositions = analyzePermutation.transpositions
sK_cycleType$ = analyzePermutation.cycleType$
sK_cycleIdOf# = analyzePermutation.cycleIdOf#
sK_cycleLenList# = analyzePermutation.cycleLenList#

# ============================================================
# TIME BOUNDARY EXTRACTION -> times# (length nSegs + 1)
# ============================================================
times# = zero#(nSegs + 1)
times#[1] = sndXmin
times#[nSegs + 1] = sndXmax

if segmentation_mode = 1
    # --- Equal Durations ---
    segMethodName$ = "equal durations"
    for j from 2 to nSegs
        times#[j] = sndXmin + (j - 1) * dur / nSegs
    endfor

elsif segmentation_mode = 2
    # --- Equal Durations + Safe Cut ---
    # Preserve the equal-duration formal grid, but permit each interior
    # boundary to move by at most +/-20 ms (and at most 20% of one nominal
    # segment) toward the quietest local Intensity sample.  This reduces
    # arbitrary cuts through a sustained waveform without changing the
    # large-scale temporal design.
    segMethodName$ = "equal durations + safe cut"
    nominalSeg = dur / nSegs
    safeWindow = min(0.020, nominalSeg * 0.20)
    safeStep = min(0.002, max(0.0005, safeWindow / 20))
    selectObject: snd
    intSafe = To Intensity: minimum_pitch_for_silence_Hz, 0.005, "yes"
    for j from 2 to nSegs
        targetT = sndXmin + (j - 1) * nominalSeg
        loT = max(sndXmin, targetT - safeWindow)
        hiT = min(sndXmax, targetT + safeWindow)
        bestT = targetT
        selectObject: intSafe
        bestVal = Get value at time: targetT, "Cubic"
        if bestVal = undefined
            bestVal = 1e30
        endif
        t = loT
        while t <= hiT + safeStep * 0.25
            selectObject: intSafe
            val = Get value at time: t, "Cubic"
            if val <> undefined and val < bestVal
                bestVal = val
                bestT = t
            endif
            t = t + safeStep
        endwhile
        times#[j] = bestT
    endfor
    removeObject: intSafe

elsif segmentation_mode = 3
    # --- Silence/Intensity Threshold ---
    segMethodName$ = "silence/intensity threshold"
    selectObject: snd
    tgSil = To TextGrid (silences): minimum_pitch_for_silence_Hz, 0.0,
        ...-silence_threshold_dB, 0.05, 0.05, "silent", "sounding"
    nIntSil = Get number of intervals: 1
    candCount = nIntSil - 1
    needed = nSegs - 1

    if needed = 0
        # nothing to place: nSegs = 1
    elsif candCount <= 0
        warnLines$ = warnLines$ + "  ! No silence/sounding transitions detected; falling back to equal durations." + newline$
        for j from 2 to nSegs
            times#[j] = sndXmin + (j - 1) * dur / nSegs
        endfor
    else
        selectObject: tgSil
        candTimes# = zero#(candCount)
        for j from 1 to candCount
            candTimes#[j] = Get end time of interval: 1, j
        endfor

        chosen# = zero#(needed)
        if candCount >= needed
            if needed = 1
                chosen#[1] = candTimes#[round((candCount + 1) / 2)]
            else
                for j from 1 to needed
                    idx = round(1 + (j - 1) * (candCount - 1) / (needed - 1))
                    if idx < 1
                        idx = 1
                    endif
                    if idx > candCount
                        idx = candCount
                    endif
                    chosen#[j] = candTimes#[idx]
                endfor
            endif
        else
            # Fewer transitions than needed boundaries: use them all,
            # then bisect the largest remaining gap(s) until there
            # are exactly "needed" interior boundaries.
            segStart# = zero#(candCount + 2)
            segStart#[1] = sndXmin
            for j from 1 to candCount
                segStart#[j + 1] = candTimes#[j]
            endfor
            segStart#[candCount + 2] = sndXmax
            nSegCur = candCount + 1
            padNeeded = needed - candCount
            for p from 1 to padNeeded
                biggest = 0
                biggestIdx = 1
                for s from 1 to nSegCur
                    gap = segStart#[s + 1] - segStart#[s]
                    if gap > biggest
                        biggest = gap
                        biggestIdx = s
                    endif
                endfor
                mid = (segStart#[biggestIdx] + segStart#[biggestIdx + 1]) / 2
                newSegStart# = zero#(nSegCur + 2)
                for s from 1 to biggestIdx
                    newSegStart#[s] = segStart#[s]
                endfor
                newSegStart#[biggestIdx + 1] = mid
                for s from biggestIdx + 1 to nSegCur + 1
                    newSegStart#[s + 1] = segStart#[s]
                endfor
                segStart# = newSegStart#
                nSegCur = nSegCur + 1
            endfor
            for j from 1 to needed
                chosen#[j] = segStart#[j + 1]
            endfor
            warnLines$ = warnLines$ + "  ! Detected only " + string$(candCount) + " transition(s) for " + string$(needed) + " needed boundaries; " + string$(padNeeded) + " were filled by bisecting the largest remaining gap(s)." + newline$
        endif

        for j from 1 to needed
            times#[j + 1] = chosen#[j]
        endfor
    endif

    removeObject: tgSil

elsif segmentation_mode = 4
    # --- Acoustic Change Points (energy) ---
    # For each nominal interior boundary, search the middle 80% of the
    # neighbouring nominal segment span for the strongest local change in
    # Intensity.  This is deliberately an energy-change detector, not a
    # claim of full spectral-flux analysis.  It is useful for legato input
    # where silence boundaries do not exist but phrase/note energy changes do.
    segMethodName$ = "acoustic change points (energy)"
    nominalSeg = dur / nSegs
    searchHalf = nominalSeg * 0.40
    changeLag = min(0.015, max(0.003, nominalSeg * 0.05))
    changeStep = min(0.005, max(0.001, nominalSeg / 80))
    selectObject: snd
    intChange = To Intensity: minimum_pitch_for_silence_Hz, 0.005, "yes"
    for j from 2 to nSegs
        targetT = sndXmin + (j - 1) * nominalSeg
        loT = max(sndXmin + changeLag, targetT - searchHalf)
        hiT = min(sndXmax - changeLag, targetT + searchHalf)
        bestT = targetT
        bestScore = -1
        t = loT
        while t <= hiT + changeStep * 0.25
            selectObject: intChange
            v0 = Get value at time: t - changeLag, "Cubic"
            v1 = Get value at time: t + changeLag, "Cubic"
            if v0 <> undefined and v1 <> undefined
                score = abs(v1 - v0)
                if score > bestScore
                    bestScore = score
                    bestT = t
                endif
            endif
            t = t + changeStep
        endwhile
        times#[j] = bestT
    endfor
    removeObject: intChange

elsif segmentation_mode = 5
    # --- Use Selected TextGrid ---
    if pairedTextGrid = -1
        exitScript: "Use Selected TextGrid mode requires exactly one TextGrid, paired with the Sound, to be selected together before running this script."
    endif
    tg = pairedTextGrid
    selectObject: tg
    nTiers = Get number of tiers
    if textGrid_tier < 1 or textGrid_tier > nTiers
        exitScript: "TextGrid_tier " + string$(textGrid_tier) + " does not exist (the TextGrid has " + string$(nTiers) + " tier(s))."
    endif
    nInt = Get number of intervals: textGrid_tier
    if nInt < nSegs
        exitScript: "TextGrid tier " + string$(textGrid_tier) + " has only " + string$(nInt) + " interval(s); Group_degree_n = " + string$(nSegs) + " needs at least that many."
    endif
    for j from 1 to nSegs
        times#[j] = Get start time of interval: textGrid_tier, j
    endfor
    segMethodName$ = "selected TextGrid, tier " + string$(textGrid_tier)
    if nInt > nSegs
        warnLines$ = warnLines$ + "  ! TextGrid tier has " + string$(nInt) + " intervals; only the first " + string$(nSegs) + " boundaries are used and the final segment absorbs everything up to the end of the file." + newline$
    endif
endif
# Every boundary must lie inside the selected Sound's actual time domain.
# This preserves zero-xmin behaviour exactly while making shifted Sounds safe.
for j from 1 to nSegs + 1
    if times#[j] < sndXmin - 1e-10 or times#[j] > sndXmax + 1e-10
        exitScript: "Computed boundary " + string$(j) + " lies outside the Sound domain [" + fixed$(sndXmin, 6) + ", " + fixed$(sndXmax, 6) + "]. Check the selected TextGrid/segmentation settings."
    endif
endfor

for j from 1 to nSegs
    if times#[j + 1] <= times#[j]
        exitScript: "Computed a non-positive-duration segment at position " + string$(j) + "; check Group_degree_n and the segmentation settings."
    endif
endfor

# ============================================================
# CROSSFADE LENGTH, CAPPED TO HALF THE SHORTEST SEGMENT
# ============================================================
segDur# = zero#(nSegs)
minSegDur = times#[2] - times#[1]
for j from 1 to nSegs
    segDur#[j] = times#[j + 1] - times#[j]
    if segDur#[j] < minSegDur
        minSegDur = segDur#[j]
    endif
endfor

fadeSec = crossfade_duration_ms / 1000
if (nSegs > 1 or formActive) and fadeSec > minSegDur / 2
    fadeSec = minSegDur / 2
    warnLines$ = warnLines$ + "  ! Crossfade (" + fixed$(crossfade_duration_ms,2) + " ms) exceeds half of the shortest segment -> capped to " + fixed$(1000 * fadeSec,2) + " ms." + newline$
endif
if fadeSec < 0
    fadeSec = 0
endif

# ============================================================
# FORM PLAN: exponents, states, occurrences, joints
# Nothing is rendered before the size of the result has been checked.
# ============================================================
if formActive
    @planForm
endif

# ============================================================
# SLICING & ASSEMBLY
# Segments are extracted directly INTO their permuted sequence
# position, so objects-list order already equals output order -
# required because "Concatenate with overlap..." concatenates in
# list order, not selection order.
# ============================================================
if formActive
    @renderForm
else

tempIDs# = zero#(nSegs)
segSamples# = zero#(nSegs)
for p from 1 to nSegs
    srcIdx = inv#[p]
    selectObject: snd
    seg = Extract part: times#[srcIdx], times#[srcIdx + 1], "rectangular", 1, "no"
    Rename: "sgp_seg_pos" + string$(p) + "_src" + string$(srcIdx)
    tempIDs#[p] = seg
    segSamples#[p] = Get number of samples
endfor

if nSegs = 1
    outSnd = tempIDs#[1]
else
    selectObject: tempIDs#
    outSnd = Concatenate with overlap: fadeSec
endif

outName$ = sndName$ + "_S" + string$(nSegs) + "_permuted"
selectObject: outSnd
Rename: outName$

# ============================================================
# CLEANUP
# ============================================================
if nSegs > 1
    removeObject: tempIDs#
endif
endif

# Note: a user-supplied TextGrid (segmentation_mode = 5) is never
# removed. Temporary Intensity/TextGrid analysis objects from modes 2-4
# are removed immediately after their boundaries are computed.

selectObject: outSnd
outDur = Get total duration
outSamples = Get number of samples
outChannels = Get number of channels

if formActive = 0 and create_TextGrid
    # One pass, one occurrence per position, for the TextGrid only
    @singleAsForm
endif
if formActive or create_TextGrid
    @locateOccurrences
endif
outTextGrid = 0
if create_TextGrid
    @writeTextGrid
endif

# ============================================================
# VISUALIZATION
# AudioTools 2x2 layout: A permutation matrix, B cycle diagram,
# C reorder slopegraph, D source/output waveform. All measured
# from sigma^k and the actual assembled audio, not from settings.
# ============================================================
# With repetition, panels A and B show the base permutation sigma, and
# the Permutation Evolution Map takes the place of panels C and D.
shownExponent = iterations_k
if formActive
    shownExponent = 1
    sigmaK# = sigma#
    sK_order$ = sBase_order$
    sK_parity$ = sBase_parity$
    sK_transpositions = sBase_transpositions
    sK_fixedPoints = sBase_fixedPoints
    sK_cycleType$ = sBase_cycleType$
    sK_cycleIdOf# = sBase_cycleIdOf#
    sK_cycleLenList# = sBase_cycleLenList#
endif

if draw_visualization
    appendInfoLine: "Drawing group-theoretic visualization..."

    procedure sgpStep: .range, .target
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

    procedure sgpColor: .cycleId, .cycLen
        # AudioTools house palette: primary blue with restrained
        # blue/teal/slate/violet accents. Fixed points stay neutral grey.
        if .cycLen = 1
            .col$ = "{0.58,0.60,0.64}"
        else
            .m = ((.cycleId - 1) mod 7) + 1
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
        endif
    endproc

    selectObject: snd
    srcPeak = Get absolute extremum: 0, 0, "None"
    selectObject: outSnd
    outPeak = Get absolute extremum: 0, 0, "None"
    srcYr = 1.08 * max(1e-6, max(srcPeak, outPeak))

    # Marker geometry is expressed explicitly in each panel's world axes.
    # Do not use Paint circle here: its radius semantics can produce giant
    # discs when the world ranges differ strongly between panels.
    matrixHalf = 0.16
    cycleHalf = 0.085
    slopeXHalf = 0.025
    slopeYHalf = 0.16

    Erase all

    # ---------------- Suite header ----------------
    Select outer viewport: 0, 8, 0, 0.52
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Font size: 12
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Symmetric Group Permuter v2.4##"
    Font size: 7
    Colour: "{0.35, 0.35, 0.50}"
    Text: 0.5, "centre", 0.22, "half", presetName$ + " | S" + string$(nSegs) + " | source i -> position sigma^" + string$(shownExponent) + "(i) | cycle type " + sK_cycleType$ + " | " + segMethodName$

    # ========================================================
    # A  PERMUTATION MATRIX
    # ========================================================
    Select outer viewport: 0.18, 3.92, 0.84, 1.10
    Select inner viewport: 0.18, 3.92, 0.84, 1.10
    Axes: 0, 1, 0, 1
    Font size: 9
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "A  PERMUTATION MATRIX - source i -> position sigma^k(i)"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "identity reference in pale blue-grey | cycle membership in AudioTools colours"

    Select outer viewport: 0.18, 3.92, 1.11, 3.12
    Select inner viewport: 0.62, 3.78, 1.22, 2.94
    Axes: 0.5, nSegs + 0.5, nSegs + 0.5, 0.5
    Paint rectangle: "{0.965,0.972,0.985}", 0.5, nSegs + 0.5, 0.5, nSegs + 0.5

    Colour: "{0.76,0.80,0.88}"
    Draw line: 0.5, 0.5, nSegs + 0.5, nSegs + 0.5

    for i from 1 to nSegs
        Select inner viewport: 0.62, 3.78, 1.22, 2.94
        Axes: 0.5, nSegs + 0.5, nSegs + 0.5, 0.5
        @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
        Paint rectangle: sgpColor.col$, i - matrixHalf, i + matrixHalf, sigmaK#[i] - matrixHalf, sigmaK#[i] + matrixHalf
    endfor

    Select inner viewport: 0.62, 3.78, 1.22, 2.94
    Axes: 0.5, nSegs + 0.5, nSegs + 0.5, 0.5
    Colour: "Black"
    Draw inner box
    Font size: 6
    @sgpStep: nSegs, 5
    Marks bottom every: 1, sgpStep.step, "yes", "yes", "no"
    Marks left every: 1, sgpStep.step, "yes", "yes", "no"
    Font size: 6
    Text bottom: "yes", "source segment i"
    Text left: "yes", "output position"

    # ========================================================
    # B  CYCLE DIAGRAM
    # ========================================================
    Select outer viewport: 4.08, 7.82, 0.84, 1.10
    Select inner viewport: 4.08, 7.82, 0.84, 1.10
    Axes: 0, 1, 0, 1
    Font size: 9
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "B  CYCLE DIAGRAM - sigma^k as a directed graph"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "order " + sK_order$ + " | parity " + sK_parity$ + " | " + string$(sK_transpositions) + " transposition(s)"

    Select outer viewport: 4.08, 7.82, 1.11, 3.12
    Select inner viewport: 5.10, 6.80, 1.27, 2.97
    Axes: -1.15, 1.15, -1.15, 1.15
    Paint rectangle: "{0.965,0.972,0.985}", -1.15, 1.15, -1.15, 1.15

    nodeX# = zero#(nSegs)
    nodeY# = zero#(nSegs)
    for i from 1 to nSegs
        ang = pi / 2 - 2 * pi * (i - 1) / nSegs
        nodeX#[i] = 0.85 * cos(ang)
        nodeY#[i] = 0.85 * sin(ang)
    endfor

    # Edges first, then compact nodes on top.
    for i from 1 to nSegs
        Select inner viewport: 5.10, 6.80, 1.27, 2.97
        Axes: -1.15, 1.15, -1.15, 1.15
        dest = sigmaK#[i]
        if dest <> i
            @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
            Colour: sgpColor.col$
            Draw line: nodeX#[i], nodeY#[i], nodeX#[dest], nodeY#[dest]
            # World-coordinate arrowhead near the destination.
            dx = nodeX#[dest] - nodeX#[i]
            dy = nodeY#[dest] - nodeY#[i]
            edgeLen = sqrt(dx * dx + dy * dy)
            if edgeLen > 1e-8
                ux = dx / edgeLen
                uy = dy / edgeLen
                px = -uy
                py = ux
                tipX = nodeX#[i] + 0.78 * dx
                tipY = nodeY#[i] + 0.78 * dy
                backX = tipX - 0.10 * ux
                backY = tipY - 0.10 * uy
                Draw line: tipX, tipY, backX + 0.055 * px, backY + 0.055 * py
                Draw line: tipX, tipY, backX - 0.055 * px, backY - 0.055 * py
            endif
        endif
    endfor

    for i from 1 to nSegs
        Select inner viewport: 5.10, 6.80, 1.27, 2.97
        Axes: -1.15, 1.15, -1.15, 1.15
        @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
        Paint rectangle: sgpColor.col$, nodeX#[i] - cycleHalf, nodeX#[i] + cycleHalf, nodeY#[i] - cycleHalf, nodeY#[i] + cycleHalf
        Select inner viewport: 5.10, 6.80, 1.27, 2.97
        Axes: -1.15, 1.15, -1.15, 1.15
        Colour: "White"
        Font size: 6
        Text: nodeX#[i], "centre", nodeY#[i], "half", string$(i)
    endfor

    if formActive
        @drawEvolution
    else

    # ========================================================
    # C  REORDER SLOPEGRAPH
    # ========================================================
    Select outer viewport: 0.18, 3.92, 3.30, 3.56
    Select inner viewport: 0.18, 3.92, 3.30, 3.56
    Axes: 0, 1, 0, 1
    Font size: 9
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "C  REORDER MAP - segment 1..n before / after"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "left = source order | right = output order | fixed points in grey"

    Select outer viewport: 0.18, 3.92, 3.57, 5.48
    Select inner viewport: 0.62, 3.78, 3.68, 5.30
    Axes: -0.2, 1.2, nSegs + 0.6, 0.4
    Paint rectangle: "{0.965,0.972,0.985}", -0.2, 1.2, 0.4, nSegs + 0.6

    for i from 1 to nSegs
        @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
        Colour: sgpColor.col$
        Draw line: 0, i, 1, sigmaK#[i]
    endfor
    for i from 1 to nSegs
        Select inner viewport: 0.62, 3.78, 3.68, 5.30
        Axes: -0.2, 1.2, nSegs + 0.6, 0.4
        @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
        Paint rectangle: sgpColor.col$, -slopeXHalf, slopeXHalf, i - slopeYHalf, i + slopeYHalf
        Select inner viewport: 0.62, 3.78, 3.68, 5.30
        Axes: -0.2, 1.2, nSegs + 0.6, 0.4
        Paint rectangle: sgpColor.col$, 1 - slopeXHalf, 1 + slopeXHalf, sigmaK#[i] - slopeYHalf, sigmaK#[i] + slopeYHalf
    endfor
    Select inner viewport: 0.62, 3.78, 3.68, 5.30
    Axes: -0.2, 1.2, nSegs + 0.6, 0.4
    Colour: "Black"
    Font size: 6
    Text: -0.06, "right", 0.4, "bottom", "src"
    Text: 1.06, "left", 0.4, "bottom", "out"

    # ========================================================
    # D  WAVEFORM - SOURCE vs PERMUTED OUTPUT
    # ========================================================
    Select outer viewport: 4.08, 7.82, 3.30, 3.56
    Select inner viewport: 4.08, 7.82, 3.30, 3.56
    Axes: 0, 1, 0, 1
    Font size: 9
    Colour: "Black"
    Text: 0.01, "left", 0.72, "half", "D  WAVEFORM - source (top) vs permuted output (bottom)"
    Font size: 6
    Colour: "{0.34,0.38,0.48}"
    Text: 0.01, "left", 0.18, "half", "dotted lines = splice boundaries | labels use the same cycle colours as A/B/C"

    Select outer viewport: 4.08, 7.82, 3.57, 4.52
    Select inner viewport: 4.50, 7.62, 3.65, 4.48
    Axes: sndXmin, sndXmax, -srcYr, srcYr
    Paint rectangle: "{0.965,0.972,0.985}", sndXmin, sndXmax, -srcYr, srcYr
    selectObject: snd
    Colour: "{0.32,0.34,0.38}"
    Draw: sndXmin, sndXmax, -srcYr, srcYr, "no", "Curve"
    Select inner viewport: 4.50, 7.62, 3.65, 4.48
    Axes: sndXmin, sndXmax, -srcYr, srcYr
    Dotted line
    for j from 2 to nSegs
        Colour: "{0.70,0.74,0.82}"
        Draw line: times#[j], -srcYr, times#[j], srcYr
    endfor
    Solid line
    for i from 1 to nSegs
        @sgpColor: sK_cycleIdOf#[i], sK_cycleLenList#[sK_cycleIdOf#[i]]
        Colour: sgpColor.col$
        Text: (times#[i] + times#[i + 1]) / 2, "centre", 0.92 * srcYr, "half", string$(i)
    endfor
    Select inner viewport: 4.50, 7.62, 3.65, 4.48
    Axes: sndXmin, sndXmax, -srcYr, srcYr
    Colour: "Black"
    Draw inner box
    Font size: 6
    Text left: "yes", "src"

    # Actual segment start positions in the overlapped output. Each join
    # advances by segment duration minus the effective overlap; the final
    # endpoint is the measured output duration.
    outBoundaries# = zero#(nSegs + 1)
    outBoundaries#[1] = 0
    if nSegs > 1
        for p from 1 to nSegs - 1
            outBoundaries#[p + 1] = outBoundaries#[p] + segDur#[inv#[p]] - fadeSec
        endfor
    endif
    outBoundaries#[nSegs + 1] = outDur

    Select outer viewport: 4.08, 7.82, 4.53, 5.48
    Select inner viewport: 4.50, 7.62, 4.61, 5.44
    Axes: 0, outDur, -srcYr, srcYr
    Paint rectangle: "{0.965,0.972,0.985}", 0, outDur, -srcYr, srcYr
    selectObject: outSnd
    Colour: "{0.20,0.40,0.75}"
    Draw: 0, outDur, -srcYr, srcYr, "no", "Curve"
    Select inner viewport: 4.50, 7.62, 4.61, 5.44
    Axes: 0, outDur, -srcYr, srcYr
    Dotted line
    for p from 2 to nSegs
        Colour: "{0.70,0.74,0.82}"
        Draw line: outBoundaries#[p], -srcYr, outBoundaries#[p], srcYr
    endfor
    Solid line
    for p from 1 to nSegs
        @sgpColor: sK_cycleIdOf#[inv#[p]], sK_cycleLenList#[sK_cycleIdOf#[inv#[p]]]
        Colour: sgpColor.col$
        Text: (outBoundaries#[p] + outBoundaries#[p + 1]) / 2, "centre", 0.92 * srcYr, "half", string$(inv#[p])
    endfor
    Select inner viewport: 4.50, 7.62, 4.61, 5.44
    Axes: 0, outDur, -srcYr, srcYr
    Colour: "Black"
    Draw inner box
    Font size: 6
    @sgpStep: outDur, 5
    Marks bottom every: 1, sgpStep.step, "yes", "yes", "no"
    Font size: 6
    Text bottom: "yes", "time (s)"
    Text left: "yes", "out"

    # ---------------- Bottom summary ----------------
    Select outer viewport: 0.18, 7.82, 5.67, 6.18
    Select inner viewport: 0.18, 7.82, 5.67, 6.18
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 7
    Text: 0.02, "left", 0.67, "half", "PRESET " + presetName$ + "   |   n " + string$(nSegs) + "   |   sigma " + sBase_cycleType$ + "  order " + sBase_order$ + "  " + sBase_parity$ + "   |   sigma^" + string$(iterations_k) + " " + sK_cycleType$ + "  order " + sK_order$ + "  " + sK_parity$
    Font size: 7
    Colour: "{0.34,0.38,0.48}"
    seedNote$ = ""
    if preset >= 7 and preset <= 10
        seedNote$ = " | seed " + string$(usedSeed)
    endif
    Text: 0.02, "left", 0.24, "half", "fixed points " + string$(sK_fixedPoints) + "/" + string$(nSegs) + " | transpositions " + string$(sK_transpositions) + " | segmentation " + segMethodName$ + " | crossfade " + fixed$(1000 * fadeSec, 2) + " ms" + seedNote$
    pageHeight = 6.33
    endif

    # Restore complete page for Picture export / clipboard.
    Select outer viewport: 0, 8, 0, pageHeight
    Font size: 10
    Colour: "Black"
    Line width: 1
    Solid line

endif

# ============================================================
# REPORT
# ============================================================
if formActive
    @reportForm
else

sigmaStr$ = ""
sigmaKStr$ = ""
for i from 1 to nSegs
    sigmaStr$ = sigmaStr$ + string$(i) + "->" + string$(sigma#[i])
    sigmaKStr$ = sigmaKStr$ + string$(i) + "->" + string$(sigmaK#[i])
    if i < nSegs
        sigmaStr$ = sigmaStr$ + ", "
        sigmaKStr$ = sigmaKStr$ + ", "
    endif
endfor

orderStr$ = ""
for p from 1 to nSegs
    orderStr$ = orderStr$ + string$(inv#[p])
    if p < nSegs
        orderStr$ = orderStr$ + " "
    endif
endfor

appendInfoLine: ""
appendInfoLine: "=== Symmetric Group Permuter: COMPLETE ==="
appendInfoLine: "Preset: ", presetName$
appendInfoLine: "Segments: ", nSegs, " (", segMethodName$, ")"
appendInfoLine: "sigma:     ", sigmaStr$
appendInfoLine: "  cycle type ", sBase_cycleType$, " | order ", sBase_order$, " | ", sBase_parity$, " | ", sBase_transpositions, " transposition(s) | ", sBase_fixedPoints, " fixed point(s)"
appendInfoLine: "sigma^", iterations_k, ":  ", sigmaKStr$
appendInfoLine: "  cycle type ", sK_cycleType$, " | order ", sK_order$, " | ", sK_parity$, " | ", sK_transpositions, " transposition(s) | ", sK_fixedPoints, " fixed point(s)"
appendInfoLine: "Output sequence (source segment at each output position 1..", nSegs, "): ", orderStr$
if preset >= 7 and preset <= 10
    appendInfoLine: "Random seed used: ", usedSeed
endif
appendInfoLine: "Crossfade: ", fixed$(1000 * fadeSec, 2), " ms effective (", fixed$(crossfade_duration_ms, 2), " ms requested)"
appendInfoLine: "Output duration: ", fixed$(outDur, 3), " s (source ", fixed$(dur, 3), " s)"
appendInfoLine: "New object: Sound ", outName$
if warnLines$ <> ""
    appendInfoLine: ""
    appendInfoLine: "Adjustments made during processing:"
    appendInfo: warnLines$
endif

endif

selectObject: outSnd

if play_result
    appendInfoLine: "Playing..."
    Play
endif
random_initializeSafelyAndUnpredictably ()
if outTextGrid
    plusObject: outTextGrid
endif

# ============================================================
# PROCEDURES: REPETITION AND MUSICAL FORM
# ============================================================

# Positions of the elements inside the cycles of sigma, so that any
# power, also a very large or negative one, is read off directly.
procedure indexCycles
    cycleStart# = zero#(sBase_nCycles)
    cycleMember# = zero#(nSegs)
    cyclePlace# = zero#(nSegs)
    .filled = 0
    .seen# = zero#(nSegs)
    for .i from 1 to nSegs
        if .seen#[.i] = 0
            cycleStart#[sBase_cycleIdOf#[.i]] = .filled
            .place = 0
            .j = .i
            while .seen#[.j] = 0
                .seen#[.j] = 1
                .filled = .filled + 1
                cycleMember#[.filled] = .j
                cyclePlace#[.j] = .place
                .place = .place + 1
                .j = sigma#[.j]
            endwhile
        endif
    endfor
endproc

# Row .s of stateInv##: the source segment at each output position of
# sigma^.exponent, i.e. (sigma^-exponent)(p).
procedure setState: .s, .exponent
    for .p from 1 to nSegs
        .c = sBase_cycleIdOf#[.p]
        .place = (cyclePlace#[.p] - .exponent) mod sBase_cycleLenList#[.c]
        stateInv##[.s, .p] = cycleMember#[cycleStart#[.c] + .place + 1]
    endfor
endproc

procedure planForm
    # --- exponents ---
    modeWord$ = "Single"
    if repetition_mode = 1
        nPasses = 1
    elsif repetition_mode = 2
        modeWord$ = "Fixed"
        nPasses = number_of_passes
    elsif repetition_mode = 3
        modeWord$ = "Progressive"
        nPasses = number_of_passes
    elsif repetition_mode = 4
        modeWord$ = "Orbit"
        nPasses = sBase_order + include_closing_identity
    else
        modeWord$ = "Palindrome"
        nPasses = 2 * number_of_passes - 1
    endif
    if repetition_mode = 4 and sBase_orderExact = 0
        exitScript: "Complete Orbit: the order of this permutation is larger than 1e15. Use Progressive Repetition, a smaller Group_degree_n, or another permutation."
    endif
    if nPasses * nSegs > maxOccurrences
        exitScript: "This form needs at least " + string$(nPasses) + " passes x " + string$(nSegs) + " segments = " + string$(nPasses * nSegs) + " segments (about " + fixed$(nPasses * dur, 0) + " s); the limit is " + string$(maxOccurrences) + ". Nothing was rendered. Use fewer passes or, for Complete Orbit, a permutation of smaller order (this one: " + sBase_order$ + ")."
    endif

    exponents# = zero#(nPasses)
    for .s from 1 to nPasses
        if repetition_mode <= 2
            exponents#[.s] = startExponent
        elsif repetition_mode = 3
            exponents#[.s] = startExponent + (.s - 1) * exponent_step
        elsif repetition_mode = 4
            exponents#[.s] = .s - 1
        else
            .out = min(.s, nPasses + 1 - .s)
            exponents#[.s] = startExponent + (.out - 1) * exponent_step
        endif
    endfor
    if (repetition_mode = 3 or repetition_mode = 5) and exponent_step = 0
        warnLines$ = warnLines$ + "  ! Exponent_step = 0: every pass uses the same state, as in Fixed Repetition." + newline$
    endif
    if repetition_mode = 5 and nPasses = 1
        warnLines$ = warnLines$ + "  ! A palindrome of one outward pass is a single pass." + newline$
    endif

    # --- states ---
    @indexCycles
    stateInv## = zero##(nPasses, nSegs)
    for .s from 1 to nPasses
        @setState: .s, exponents#[.s]
    endfor

    # --- segments to repeat ---
    @chooseSegments
    passFixed# = zero#(nPasses)
    passRepeated# = zero#(nPasses)
    nOcc = 0
    for .s from 1 to nPasses
        for .p from 1 to nSegs
            @copiesAt: .s, .p
            nOcc = nOcc + copiesAt.n
            if stateInv##[.s, .p] = .p
                passFixed#[.s] = passFixed#[.s] + 1
            endif
            if copiesAt.n > 1
                passRepeated#[.s] = passRepeated#[.s] + 1
            endif
        endfor
    endfor
    if nOcc > maxOccurrences
        exitScript: "This form needs " + string$(nOcc) + " rendered segments; the limit is " + string$(maxOccurrences) + ". Nothing was rendered. Use fewer passes or fewer Segment_occurrences."
    endif

    # --- occurrences and the joint in front of each ---
    # 0 segment crossfade, 1 repeat silence, 2 pass crossfade, 3 pass silence
    occSource# = zero#(nOcc)
    occPass# = zero#(nOcc)
    occPosition# = zero#(nOcc)
    occCopy# = zero#(nOcc)
    occCopies# = zero#(nOcc)
    occJoint# = zero#(nOcc)
    passFirst# = zero#(nPasses)
    passLast# = zero#(nPasses)
    .o = 0
    for .s from 1 to nPasses
        passFirst#[.s] = .o + 1
        for .p from 1 to nSegs
            @copiesAt: .s, .p
            for .c from 1 to copiesAt.n
                .o = .o + 1
                occSource#[.o] = stateInv##[.s, .p]
                occPass#[.o] = .s
                occPosition#[.o] = .p
                occCopy#[.o] = .c
                occCopies#[.o] = copiesAt.n
                if .c > 1 and inter_repeat_silence_ms > 0
                    occJoint#[.o] = 1
                elsif .o > 1 and .o = passFirst#[.s]
                    occJoint#[.o] = 2
                    if inter_pass_silence_ms > 0
                        occJoint#[.o] = 3
                    endif
                endif
            endfor
        endfor
        passLast#[.s] = .o
    endfor

    # --- pass crossfade: at most half of any segment it touches ---
    passFade = inter_pass_crossfade_ms / 1000
    if nPasses > 1 and inter_pass_silence_ms = 0
        .limit = 1e30
        for .s from 1 to nPasses - 1
            .limit = min(.limit, segDur#[occSource#[passLast#[.s]]] / 2)
            .limit = min(.limit, segDur#[occSource#[passFirst#[.s + 1]]] / 2)
        endfor
        if passFade > .limit
            passFade = .limit
            warnLines$ = warnLines$ + "  ! Inter-pass crossfade (" + fixed$(inter_pass_crossfade_ms, 2) + " ms) exceeds half of a segment it joins -> capped to " + fixed$(1000 * passFade, 2) + " ms." + newline$
        endif
        if passFade = 0
            warnLines$ = warnLines$ + "  ! Inter-pass crossfade is 0: passes are joined without any transition and may click." + newline$
        endif
    endif

    # --- expected duration ---
    repeatSilenceSamples = round(inter_repeat_silence_ms / 1000 * fs)
    passSilenceSamples = round(inter_pass_silence_ms / 1000 * fs)
    expectedDur = 0
    totalSilence = 0
    for .o from 1 to nOcc
        expectedDur = expectedDur + segDur#[occSource#[.o]]
        if .o > 1
            if occJoint#[.o] = 0
                expectedDur = expectedDur - fadeSec
            elsif occJoint#[.o] = 1
                totalSilence = totalSilence + repeatSilenceSamples / fs
            elsif occJoint#[.o] = 2
                expectedDur = expectedDur - passFade
            else
                totalSilence = totalSilence + passSilenceSamples / fs
            endif
        endif
    endfor
    expectedDur = expectedDur + totalSilence
    if expectedDur > maximum_output_duration_seconds
        exitScript: "The result would last " + fixed$(expectedDur, 1) + " s (" + string$(nPasses) + " passes, " + string$(nOcc) + " segments); Maximum_output_duration_seconds is " + fixed$(maximum_output_duration_seconds, 1) + ". Nothing was rendered."
    endif

    @describeEvolution
endproc

procedure chooseSegments
    chosen_segment# = zero#(nSegs)
    chosen$ = "none"
    if segment_occurrences = 1 and segment_repetition_mode > 1
        warnLines$ = warnLines$ + "  ! Segment_occurrences = 1: no segment is repeated." + newline$
        segment_repetition_mode = 1
    endif
    if segment_repetition_mode = 2
        chosen$ = "all"
    elsif segment_repetition_mode = 3
        .list$ = replace_regex$(selected_segment_indices$, "[,;\t]", " ", 0) + " "
        if index_regex(.list$, "[^0-9 ]")
            exitScript: "Selected_segment_indices may contain only segment numbers, separated by spaces or commas. Found: " + selected_segment_indices$
        endif
        .list$ = replace_regex$(.list$, "^ +", "", 1)
        while length(.list$) > 0
            .cut = index(.list$, " ")
            .index = number(left$(.list$, .cut - 1))
            .rest = length(.list$) - .cut
            .list$ = if .rest > 0 then right$(.list$, .rest) else "" fi
            .list$ = replace_regex$(.list$, "^ +", "", 1)
            if .index < 1 or .index > nSegs
                if musical_preset > 1 and selected_segment_indices$ = "1 3"
                    warnLines$ = warnLines$ + "  ! The preset selects segment " + string$(.index) + ", which does not exist for n = " + string$(nSegs) + "; left out." + newline$
                else
                    exitScript: "Selected_segment_indices: there is no source segment " + string$(.index) + " (Group_degree_n = " + string$(nSegs) + ")."
                endif
            else
                chosen_segment#[.index] = 1
            endif
        endwhile
    elsif segment_repetition_mode = 4
        chosen$ = "fixed points of each pass"
    elsif segment_repetition_mode = 5
        chosen$ = "moved segments of each pass"
    elsif segment_repetition_mode = 6
        # Own sequence, so that the choice does not depend on how many
        # random numbers the permutation used, and sigma stays that of v2.3
        if usedSeed = 0
            usedSeed = abs(random_seed)
            if usedSeed = 0
                usedSeed = randomInteger(1, 999999)
            endif
        endif
        random_initializeWithSeedUnsafelyButPredictably (usedSeed + 1000003)
        for .i from 1 to nSegs
            if randomUniform(0, 1) < random_selection_probability
                chosen_segment#[.i] = 1
            endif
        endfor
    endif
    if segment_repetition_mode = 3 or segment_repetition_mode = 6
        chosen$ = ""
        for .i from 1 to nSegs
            if chosen_segment#[.i]
                chosen$ = chosen$ + " " + string$(.i)
            endif
        endfor
        if chosen$ = ""
            chosen$ = " none"
            warnLines$ = warnLines$ + "  ! No segment was selected for repetition." + newline$
        endif
        chosen$ = right$(chosen$, length(chosen$) - 1)
    endif
endproc

procedure copiesAt: .s, .p
    .src = stateInv##[.s, .p]
    .n = 1
    if segment_repetition_mode = 2
        .n = segment_occurrences
    elsif segment_repetition_mode = 3 or segment_repetition_mode = 6
        if chosen_segment#[.src]
            .n = segment_occurrences
        endif
    elsif segment_repetition_mode = 4
        if .src = .p
            .n = segment_occurrences
        endif
    elsif segment_repetition_mode = 5
        if .src <> .p
            .n = segment_occurrences
        endif
    endif
endproc

# Structural description of the state sequence. These numbers describe
# order relations between segments, not musical quality.
procedure describeEvolution
    fromSource# = zero#(nPasses)
    fromPrevious# = zero#(nPasses)
    adjacencies# = zero#(nPasses)
    .reduced# = zero#(nPasses)
    firstReturn = 0
    .left = 0
    for .s from 1 to nPasses
        fromSource#[.s] = nSegs - passFixed#[.s]
        for .p from 1 to nSegs
            if .s > 1
                if stateInv##[.s, .p] <> stateInv##[.s - 1, .p]
                    fromPrevious#[.s] = fromPrevious#[.s] + 1
                endif
            endif
            if .p < nSegs
                if stateInv##[.s, .p + 1] = stateInv##[.s, .p] + 1
                    adjacencies#[.s] = adjacencies#[.s] + 1
                endif
            endif
        endfor
        # Two powers are equal exactly when they differ by a multiple of
        # the order; an order beyond 1e15 never fits between two passes.
        .reduced#[.s] = exponents#[.s]
        if sBase_orderExact
            .reduced#[.s] = exponents#[.s] mod sBase_order
        endif
        if fromSource#[.s] > 0
            .left = 1
        elsif .left and firstReturn = 0
            firstReturn = .s
        endif
    endfor
    .sorted# = sort#(.reduced#)
    distinctStates = 1
    for .s from 2 to nPasses
        if .sorted#[.s] <> .sorted#[.s - 1]
            distinctStates = distinctStates + 1
        endif
    endfor

    if nPasses > 1 and distinctStates = 1
        warnLines$ = warnLines$ + "  ! All passes have the same segment order: the form is literal repetition." + newline$
    elsif nPasses > 2 and distinctStates = 2
        warnLines$ = warnLines$ + "  ! Only two different orders occur in " + string$(nPasses) + " passes." + newline$
    endif
    if segment_repetition_mode = 4 or segment_repetition_mode = 5
        .none = 0
        .all = 0
        for .s from 1 to nPasses
            if passRepeated#[.s] = 0
                .none = .none + 1
            elsif passRepeated#[.s] = nSegs
                .all = .all + 1
            endif
        endfor
        if .none > 0
            warnLines$ = warnLines$ + "  ! " + string$(.none) + " of " + string$(nPasses) + " passes contain no segment to repeat." + newline$
        endif
        if .all > 0
            warnLines$ = warnLines$ + "  ! " + string$(.all) + " of " + string$(nPasses) + " passes repeat every segment." + newline$
        endif
    endif
endproc

# Every occurrence is cut from the source once and joined once.
# Objects are created in output order, because Praat concatenates in
# list order (see METHOD NOTES).
procedure renderForm
    occSamples# = zero#(nOcc)
    .passIDs# = zero#(2 * nPasses)
    .nPassIDs = 0
    for .s from 1 to nPasses
        .first = passFirst#[.s]
        .last = passLast#[.s]
        .pieceIDs# = zero#(2 * (.last - .first + 1))
        .nPieces = 0
        .o = .first
        while .o <= .last
            # a run of occurrences without silence
            .end = .o
            .more = 1
            while .more
                .more = 0
                if .end < .last
                    if occJoint#[.end + 1] = 0
                        .end = .end + 1
                        .more = 1
                    endif
                endif
            endwhile
            .runIDs# = zero#(.end - .o + 1)
            for .j from .o to .end
                .src = occSource#[.j]
                selectObject: snd
                .runIDs#[.j - .o + 1] = Extract part: times#[.src], times#[.src + 1], "rectangular", 1, "no"
                occSamples#[.j] = Get number of samples
            endfor
            if .end = .o
                .piece = .runIDs#[1]
            else
                selectObject: .runIDs#
                .piece = Concatenate with overlap: fadeSec
                removeObject: .runIDs#
            endif
            if .o > .first or (.s > 1 and passSilenceSamples > 0)
                @fadeEdge: .piece, 1
            endif
            if .end < .last or (.s < nPasses and passSilenceSamples > 0)
                @fadeEdge: .piece, 0
            endif
            .nPieces = .nPieces + 1
            .pieceIDs#[.nPieces] = .piece
            if .end < .last and repeatSilenceSamples > 0
                @makeSilence: repeatSilenceSamples
                .nPieces = .nPieces + 1
                .pieceIDs#[.nPieces] = makeSilence.id
            endif
            .o = .end + 1
        endwhile
        @join: .pieceIDs#, .nPieces, 0
        .nPassIDs = .nPassIDs + 1
        .passIDs#[.nPassIDs] = join.id
        if .s < nPasses and passSilenceSamples > 0
            @makeSilence: passSilenceSamples
            .nPassIDs = .nPassIDs + 1
            .passIDs#[.nPassIDs] = makeSilence.id
        endif
    endfor
    .overlap = passFade
    if passSilenceSamples > 0
        .overlap = 0
    endif
    @join: .passIDs#, .nPassIDs, .overlap
    outSnd = join.id
    outName$ = sndName$ + "_S" + string$(nSegs) + "_" + modeWord$
    if nPasses > 1
        outName$ = outName$ + string$(nPasses)
    endif
    if segment_repetition_mode > 1
        outName$ = outName$ + "_repeats"
    endif
    selectObject: outSnd
    Rename: outName$
endproc

procedure join: .ids#, .n, .overlap
    .id = .ids#[1]
    if .n > 1
        .used# = zero#(.n)
        for .i from 1 to .n
            .used#[.i] = .ids#[.i]
        endfor
        selectObject: .used#
        if .overlap > 0
            .id = Concatenate with overlap: .overlap
        else
            .id = Concatenate
        endif
        removeObject: .used#
    endif
endproc

procedure makeSilence: .samples
    selectObject: snd
    .channels = Get number of channels
    .id = Create Sound from formula: "silence", .channels, 0, .samples / fs, fs, "0"
endproc

# Raised-cosine fade next to a silence, as long as the segment crossfade.
procedure fadeEdge: .id, .atStart
    fadeN = max(1, round(fadeSec * fs))
    selectObject: .id
    if .atStart
        Formula: "if col <= fadeN then self * (0.5 - 0.5 * cos(pi * (col - 0.5) / fadeN)) else self fi"
    else
        Formula: "if col > ncol - fadeN then self * (0.5 - 0.5 * cos(pi * (ncol - col + 0.5) / fadeN)) else self fi"
    endif
endproc

procedure singleAsForm
    nPasses = 1
    nOcc = nSegs
    exponents# = zero#(1)
    exponents#[1] = iterations_k
    occSource# = inv#
    occPass# = zero#(nOcc) + 1
    occCopy# = zero#(nOcc) + 1
    occCopies# = zero#(nOcc) + 1
    occJoint# = zero#(nOcc)
    occSamples# = segSamples#
    passFirst# = zero#(1) + 1
    passLast# = zero#(1) + nOcc
    passFixed# = zero#(1) + sK_fixedPoints
    passFade = 0
    repeatSilenceSamples = 0
    passSilenceSamples = 0
endproc

# Start and end of every occurrence in the result, counted in samples.
# At a crossfade the boundary is the middle of the overlap.
procedure locateOccurrences
    occStart# = zero#(nOcc)
    occEnd# = zero#(nOcc)
    .segOverlap = round(fadeSec * fs)
    .passOverlap = round(passFade * fs)
    .at = 0
    for .o from 1 to nOcc
        if .o > 1
            if occJoint#[.o] = 0
                .at = .at - .segOverlap
                occStart#[.o] = (.at + .segOverlap / 2) / fs
                occEnd#[.o - 1] = occStart#[.o]
            elsif occJoint#[.o] = 2
                .at = .at - .passOverlap
                occStart#[.o] = (.at + .passOverlap / 2) / fs
                occEnd#[.o - 1] = occStart#[.o]
            else
                occEnd#[.o - 1] = .at / fs
                if occJoint#[.o] = 1
                    .at = .at + repeatSilenceSamples
                else
                    .at = .at + passSilenceSamples
                endif
                occStart#[.o] = .at / fs
            endif
        endif
        .at = .at + occSamples#[.o]
    endfor
    occEnd#[nOcc] = .at / fs
    locatedSamples = .at
    if locatedSamples <> outSamples
        warnLines$ = warnLines$ + "  ! Calculated length (" + string$(locatedSamples) + " samples) and measured length (" + string$(outSamples) + ") differ; map and TextGrid times are approximate." + newline$
        occEnd#[nOcc] = outDur
    endif
endproc

procedure writeTextGrid
    selectObject: outSnd
    outTextGrid = To TextGrid: "stage source", ""
    .stage = 1
    .source = 1
    for .o from 1 to nOcc
        if .o > 1
            .gap = (occStart#[.o] > occEnd#[.o - 1])
            Insert boundary: 2, occEnd#[.o - 1]
            .source = .source + 1
            if .gap
                Set interval text: 2, .source, "silence"
                Insert boundary: 2, occStart#[.o]
                .source = .source + 1
            endif
            if occPass#[.o] <> occPass#[.o - 1]
                Insert boundary: 1, occEnd#[.o - 1]
                .stage = .stage + 1
                if .gap
                    Set interval text: 1, .stage, "silence"
                    Insert boundary: 1, occStart#[.o]
                    .stage = .stage + 1
                endif
            endif
        endif
        .label$ = string$(occSource#[.o])
        if occCopies#[.o] > 1
            .label$ = .label$ + " (" + string$(occCopy#[.o]) + "/" + string$(occCopies#[.o]) + ")"
        endif
        Set interval text: 2, .source, .label$
        .s = occPass#[.o]
        if .o = passFirst#[.s]
            .label$ = string$(.s) + ": sigma^" + string$(exponents#[.s])
            if passFixed#[.s] = nSegs
                .label$ = .label$ + " identity"
            endif
            Set interval text: 1, .stage, .label$
        endif
    endfor
endproc

# One muted colour per source segment, the same in all panels.
procedure segmentColour: .i
    .h = 2 * pi * (.i - 1) / max(3, nSegs)
    .r = 0.58 + 0.27 * cos(.h - 3.6)
    .g = 0.62 + 0.20 * cos(.h - 5.6)
    .b = 0.66 + 0.24 * cos(.h - 0.4)
    .col$ = "{" + fixed$(.r, 3) + "," + fixed$(.g, 3) + "," + fixed$(.b, 3) + "}"
endproc

procedure mapTitle: .x1, .x2, .y, .title$, .note$
    Font size: 9
    Select inner viewport: .x1, .x2, .y, .y + 0.26
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0, "left", 0.72, "half", .title$
    Font size: 6
    Select inner viewport: .x1, .x2, .y, .y + 0.26
    Axes: 0, 1, 0, 1
    Colour: "{0.34,0.38,0.48}"
    Text: 0, "left", 0.10, "half", .note$
endproc

procedure mapPanel: .x1, .x2, .y1, .y2, .a1, .a2, .b1, .b2
    Font size: 6
    Select inner viewport: .x1, .x2, .y1, .y2
    Axes: .a1, .a2, .b1, .b2
endproc

procedure drawEvolution
    .left = 0.95
    .right = 7.62
    .grey$ = "{0.965,0.972,0.985}"
    .rowStep = max(1, ceiling(nPasses / 16))

    # --- C: order of the segments in every pass ---
    .note$ = "one colour per source segment | black line under a cell = fixed point | split cell = repeated segment | id = source order"
    if nPasses > 40
        .note$ = "one colour per source segment | split cell = repeated segment | fixed points are not marked above 40 passes"
    endif
    @mapTitle: 0.18, 7.82, 3.30, "C  PERMUTATION EVOLUTION MAP - order of the source segments in each pass", .note$
    @mapPanel: .left, .right, 3.66, 5.60, 0.5, nSegs + 0.5, nPasses + 0.5, 0.5
    Paint rectangle: .grey$, 0.5, nSegs + 0.5, nPasses + 0.5, 0.5
    .o = 0
    for .s from 1 to nPasses
        for .p from 1 to nSegs
            .o = .o + 1
            .src = occSource#[.o]
            .n = occCopies#[.o]
            @segmentColour: .src
            Paint rectangle: segmentColour.col$, .p - 0.5, .p + 0.5, .s + 0.42, .s - 0.42
            if .n > 1
                Colour: "White"
                Line width: 1.5
                for .c from 1 to min(.n, 12) - 1
                    .x = .p - 0.5 + .c / min(.n, 12)
                    Draw line: .x, .s + 0.42, .x, .s - 0.42
                endfor
                Line width: 1
            endif
            if .src = .p and nPasses <= 40
                Colour: "Black"
                Line width: 1.5
                Draw line: .p - 0.42, .s + 0.40, .p + 0.42, .s + 0.40
                Line width: 1
            endif
            .o = .o + .n - 1
        endfor
    endfor
    Colour: "White"
    for .p from 1 to nSegs - 1
        Draw line: .p + 0.5, nPasses + 0.5, .p + 0.5, 0.5
    endfor
    if nPasses <= 14 and nSegs <= 32
        for .o from 1 to nOcc
            if occCopy#[.o] = 1
                .label$ = string$(occSource#[.o])
                if occCopies#[.o] > 1
                    .label$ = .label$ + " x" + string$(occCopies#[.o])
                endif
                Colour: "Black"
                if nSegs > 16
                    .label$ = string$(occSource#[.o])
                endif
                Text: occPosition#[.o], "centre", occPass#[.o], "half", .label$
            endif
        endfor
    endif
    for .s from 1 to nPasses
        if (.s - 1) mod .rowStep = 0
            .label$ = string$(.s) + ":  \si^^" + string$(exponents#[.s]) + "^"
            if passFixed#[.s] = nSegs
                .label$ = "id   " + .label$
            endif
            Colour: "Black"
            Text: 0.5 - 0.008 * nSegs, "right", .s, "half", .label$
        endif
    endfor
    @mapPanel: .left, .right, 3.66, 5.60, 0.5, nSegs + 0.5, nPasses + 0.5, 0.5
    Colour: "Black"
    Draw inner box
    @sgpStep: nSegs, 10
    Marks bottom every: 1, max(1, round(sgpStep.step)), "yes", "yes", "no"
    Text bottom: "yes", "position in the pass"

    # --- D: the same on the real time axis ---
    @mapTitle: 0.18, 7.82, 6.12, "D  RESULT IN TIME - waveform, segments and silences as rendered", "colours as in C | white = silence | vertical lines = start of a pass"
    @mapPanel: .left, .right, 6.48, 7.18, 0, outDur, -srcYr, srcYr
    Paint rectangle: .grey$, 0, outDur, -srcYr, srcYr
    selectObject: outSnd
    Colour: "{0.20,0.40,0.75}"
    Draw: 0, outDur, -srcYr, srcYr, "no", "Curve"
    @mapPanel: .left, .right, 6.48, 7.18, 0, outDur, -srcYr, srcYr
    Colour: "Black"
    Draw inner box
    @mapPanel: .left, .right, 7.18, 7.48, 0, outDur, 0, 1
    for .o from 1 to nOcc
        @segmentColour: occSource#[.o]
        Paint rectangle: segmentColour.col$, occStart#[.o], occEnd#[.o], 0, 1
    endfor
    if nOcc <= 48
        Colour: "Black"
        for .o from 1 to nOcc
            Text: (occStart#[.o] + occEnd#[.o]) / 2, "centre", 0.5, "half", string$(occSource#[.o])
        endfor
    endif
    if nPasses <= 200
        @mapPanel: .left, .right, 6.48, 7.48, 0, outDur, 0, 1
        Colour: "{0.25,0.25,0.30}"
        for .s from 2 to nPasses
            Draw line: occStart#[passFirst#[.s]], 0, occStart#[passFirst#[.s]], 1
        endfor
    endif
    @mapPanel: .left, .right, 7.18, 7.48, 0, outDur, 0, 1
    Colour: "Black"
    Draw inner box
    @sgpStep: outDur, 8
    Marks bottom every: 1, sgpStep.step, "yes", "yes", "no"
    Text bottom: "yes", "time (s)"

    # --- E: structural distances ---
    @mapTitle: 0.18, 7.82, 7.98, "E  STRUCTURAL DISTANCES BETWEEN PASSES - number of positions or pairs, not a quality measure", "blue = positions that differ from the source order | orange = positions that differ from the previous pass | green = source neighbours still in sequence"
    @mapPanel: .left, .right, 8.34, 9.14, 0.5, nPasses + 0.5, -0.06 * nSegs, 1.08 * nSegs
    Paint rectangle: .grey$, 0.5, nPasses + 0.5, -0.06 * nSegs, 1.08 * nSegs
    for .m from 1 to 3
        if .m = 1
            .values# = fromSource#
            .colour$ = "{0.20,0.40,0.75}"
        elsif .m = 2
            .values# = fromPrevious#
            .colour$ = "{0.85,0.50,0.15}"
        else
            .values# = adjacencies#
            .colour$ = "{0.25,0.58,0.40}"
        endif
        .from = 1
        if .m = 2
            .from = 2
        endif
        Colour: .colour$
        Line width: 1.5
        for .s from .from to nPasses
            if .s > .from
                Draw line: .s - 1, .values#[.s - 1], .s, .values#[.s]
            endif
            if nPasses <= 60
                Paint circle (mm): .colour$, .s, .values#[.s], 1.1 - 0.25 * .m
            endif
        endfor
    endfor
    Line width: 1
    Colour: "Black"
    Draw inner box
    @sgpStep: nSegs, 4
    Marks left every: 1, max(1, round(sgpStep.step)), "yes", "yes", "no"
    @sgpStep: nPasses, 12
    Marks bottom every: 1, max(1, round(sgpStep.step)), "yes", "yes", "no"
    Text bottom: "yes", "pass"

    # --- summary ---
    Font size: 7
    Select inner viewport: 0.18, 7.82, 9.68, 10.30
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: "Black"
    Draw inner box
    Font size: 7
    Select inner viewport: 0.18, 7.82, 9.68, 10.30
    Axes: 0, 1, 0, 1
    .line$ = modeName$ + "   |   " + string$(nPasses) + " passes, " + string$(distinctStates) + " different orders   |   \si  " + sBase_cycleType$ + ", order " + sBase_order$
    if musical_preset > 1
        .line$ = "PRESET " + formName$ + "   |   " + .line$
    endif
    Text: 0.02, "left", 0.78, "half", .line$
    Colour: "{0.34,0.38,0.48}"
    .repeat$ = " | no segment repetition"
    if segment_repetition_mode > 1
        .repeat$ = " | repetition " + segmentModeName$ + " x" + string$(segment_occurrences) + ": " + chosen$
    endif
    Text: 0.02, "left", 0.48, "half", "segments " + string$(nSegs) + " (" + segMethodName$ + ") | rendered " + string$(nOcc) + .repeat$
    .line$ = "crossfade " + fixed$(1000 * fadeSec, 2) + " ms"
    if nPasses > 1 and passSilenceSamples = 0
        .line$ = .line$ + ", between passes " + fixed$(1000 * passFade, 2) + " ms"
    endif
    .line$ = .line$ + " | silence " + fixed$(totalSilence, 3) + " s | duration " + fixed$(outDur, 3) + " s"
    if usedSeed > 0
        .line$ = .line$ + " | seed " + string$(usedSeed)
    endif
    Text: 0.02, "left", 0.18, "half", .line$
    pageHeight = 10.45
endproc

procedure reportForm
    .perm$ = ""
    for .i from 1 to nSegs
        .perm$ = .perm$ + string$(.i) + "->" + string$(sigma#[.i])
        if .i < nSegs
            .perm$ = .perm$ + ", "
        endif
    endfor
    appendInfoLine: ""
    appendInfoLine: "=== Symmetric Group Permuter v2.4: COMPLETE ==="
    appendInfoLine: "Preset: ", presetName$, "   Musical preset: ", formName$
    appendInfoLine: "Repetition mode: ", modeName$
    appendInfoLine: "Segments: ", nSegs, " (", segMethodName$, ")"
    appendInfoLine: "sigma:  ", .perm$
    appendInfoLine: "  cycle type ", sBase_cycleType$, " | order ", sBase_order$, " | ", sBase_parity$, " | ", sBase_transpositions, " transposition(s) | ", sBase_fixedPoints, " fixed point(s)"
    if musical_preset > 1 and startExponent <> iterations_k and repetition_mode <> 4
        appendInfoLine: "Starting exponent: ", startExponent, " (set by the musical preset; Iterations_k is not used)"
    elsif repetition_mode = 4
        appendInfoLine: "Complete Orbit starts at sigma^0; Iterations_k, Number_of_passes and Exponent_step are not used"
    endif
    appendInfoLine: ""
    appendInfoLine: "Pass  exponent  source order  [positions unlike source / unlike previous pass | neighbours kept | fixed points]"
    .shown = min(nPasses, 40)
    for .s from 1 to .shown
        .order$ = ""
        for .o from passFirst#[.s] to passLast#[.s]
            .order$ = .order$ + " " + string$(occSource#[.o])
        endfor
        .mark$ = ""
        if passFixed#[.s] = nSegs
            .mark$ = "  = identity"
        endif
        .previous$ = "-"
        if .s > 1
            .previous$ = string$(fromPrevious#[.s])
        endif
        appendInfoLine: "  ", .s, "  sigma^", exponents#[.s], " ", .order$, "  [", fromSource#[.s], " / ", .previous$, " | ", adjacencies#[.s], " | ", passFixed#[.s], "]", .mark$
    endfor
    if nPasses > .shown
        appendInfoLine: "  ... ", nPasses - .shown, " more passes, last exponent ", exponents#[nPasses]
    endif
    appendInfoLine: "  (These numbers describe order relations, not musical quality.)"
    appendInfoLine: ""
    appendInfoLine: "Passes: ", nPasses, "   different orders: ", distinctStates
    if firstReturn > 0
        appendInfoLine: "First return to the source order: pass ", firstReturn, " (sigma^", exponents#[firstReturn], ")"
    else
        appendInfoLine: "First return to the source order: none in this form"
    endif
    if sBase_orderExact
        appendInfoLine: "Mathematical period: sigma^e repeats every ", sBase_order, " exponent(s)"
    endif
    appendInfoLine: "Rendered segments: ", nOcc, " (", nPasses, " x ", nSegs, " = ", nPasses * nSegs, " without segment repetition)"
    if segment_repetition_mode > 1
        appendInfoLine: "Segment repetition: ", segmentModeName$, "; occurrences ", segment_occurrences, "; segments: ", chosen$
    else
        appendInfoLine: "Segment repetition: None"
    endif
    if nOcc > nPasses * nSegs
        appendInfoLine: "  Passes with repeated segments are renderings of sigma^e, not elements of S(", nSegs, ")."
    endif
    appendInfoLine: "Crossfade between segments: ", fixed$(1000 * fadeSec, 2), " ms effective (", fixed$(crossfade_duration_ms, 2), " ms requested)"
    if nPasses > 1
        if passSilenceSamples > 0
            appendInfoLine: "Between passes: silence of ", fixed$(1000 * passSilenceSamples / fs, 2), " ms (no crossfade)"
        else
            appendInfoLine: "Crossfade between passes: ", fixed$(1000 * passFade, 2), " ms effective (", fixed$(inter_pass_crossfade_ms, 2), " ms requested)"
        endif
    endif
    if repeatSilenceSamples > 0
        appendInfoLine: "Between repeated segments: silence of ", fixed$(1000 * repeatSilenceSamples / fs, 2), " ms (no crossfade)"
    endif
    appendInfoLine: "Total silence added: ", fixed$(totalSilence, 4), " s"
    appendInfoLine: "Duration: expected ", fixed$(expectedDur, 4), " s, measured ", fixed$(outDur, 4), " s (source ", fixed$(dur, 4), " s)"
    appendInfoLine: "Sampling rate: ", fs, " Hz   Channels: ", outChannels
    if usedSeed > 0
        appendInfoLine: "Random seed used: ", usedSeed
    endif
    appendInfoLine: "New object: Sound ", outName$
    if outTextGrid
        appendInfoLine: "New object: TextGrid ", outName$, " (tiers stage, source)"
    endif
    if warnLines$ <> ""
        appendInfoLine: ""
        appendInfoLine: "Adjustments and remarks:"
        appendInfo: warnLines$
    endif
endproc
