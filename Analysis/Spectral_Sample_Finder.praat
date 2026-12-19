# ============================================================
# Praat AudioTools - Spectral_Sample_Finder.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 0.2.0 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Spectral Sample Finder - pitch-aware sample retrieval for orchestration.
#   Recursively scans an audio folder, estimates each file's spectral root with
#   the robust harmonic-summation engine developed for SpectraScore, and keeps
#   only files whose detected sounding pitch falls within a requested tolerance.
#
#   Files are loaded only temporarily during analysis. At the end, only the
#   best matching Sounds are loaded into Praat, together with a persistent Table
#   containing pitch error, confidence and spectral descriptors.
#
# Usage:
#   Run from the Praat Objects window. No Sound selection is required.
#   Enter a target as note name (e.g. C2, F#3, Bb1), Hz, or MIDI number.
#
# Analysis notes:
#   - Multichannel files are analysed by summing per-channel POWER spectra;
#     channels are never phase-cancellingly folded to mono.
#   - The spectral root is chosen by harmonic summation plus direct-
#     fundamental support, then refined from power-weighted parabolic peak
#     interpolation of harmonics 1-6 (sub-bin precision).
#   - Match acceptance is strict: pitch error must be within tolerance and root
#     confidence must meet the user threshold. Ranking then favours smaller
#     pitch error, higher confidence and stronger direct support.
#   - A guarded weak-fundamental rescue handles low-string samples whose H2 is
#     stronger than H1 without accepting a true octave-up sample as the target.
#   - Spectrum centroid/spread are descriptive diagnostics; they do not decide
#     whether a sample matches the requested pitch in v0.1.
#
# Changelog v0.2.0:
#   - FIX (recursion): the recursive folder scan only ever followed the FIRST
#     subfolder branch. Praat procedure variables are shared between recursive
#     calls, so a child call overwrote its parent's folder list and loop index;
#     every later sibling folder was silently skipped (6 of 20 files in the test
#     corpus). Replaced by an iterative breadth-first queue; depth limit kept.
#   - FIX (precision): the "2.5-cent refinement" searched for the densest 2.5-
#     cent band around H1, but it could never resolve finer than one FFT bin
#     (8.9 cents at C2 for a 2 s file, 35 cents - the whole default tolerance -
#     for a 0.4 s file); an in-tune C2 read -10.0 cents. Now: peak frequency of
#     H1-H6 by parabolic interpolation on the power-summed channel spectra,
#     combined as a power/h-weighted log mean. Synthetic test corpus: every
#     tonal file within 1.1 cents (in-tune 0.3, -30 -> -29.9, +20 -> +19.7,
#     0.4 s +10 -> +9.7).
#   - FIX: duplicate paths are removed after sorting (older Praat on Windows
#     returns the same file for *.wav and *.WAV).
#   - FIX: pictureSafe used doubled backslashes ("\\_ "); Praat strings have no
#     escapes, so file names printed with stray characters instead of "_".
#   - NEW: every analysed file is kept for the report (not just matches), with
#     rejection reasons: pitch only / confidence only / both / near-octave.
#   - VIS: redesigned in the AudioTools house style (8 x 9.6 in):
#       A  corpus map: detected root vs target (cents) against root
#          confidence for EVERY analysed file, acceptance region shaded,
#          octave/fifth guides - shows near misses and octave errors;
#       B  ranked matches: pitch error lollipops + confidence bars with the
#          threshold, weak-F0 rescues in the secondary colour;
#       C  spectrum of the best match (or the closest rejected file) with
#          the target's harmonic grid and the detected F0;
#       summary strip with corpus counts, rejection reasons, ranking formula.
#     Visualization now also draws when nothing matched.
#
# Changelog v0.1.0:
#   - Initial release based on the SpectraScore v0.9 spectral-root engine.
#   - Recursive WAV/AIFF/AIF/FLAC corpus scan with safe temporary loading.
#   - Note-name, frequency-Hz and MIDI target input.
#   - Persistent ranked Table plus optional loading of only the top matches.
#   - Guarded weak-fundamental octave rescue for bowed/low-register samples.
#   - Compact AudioTools-style diagnostic visualization.
# ============================================================

clearinfo

form Spectral Sample Finder v0.2.0
    comment === Audio corpus ===
    comment Leave Folder blank to choose it after Apply.
    sentence Folder
    boolean Include_subfolders 1
    comment === Target pitch ===
    optionmenu Pitch_input: 1
        option Note name (C4 = MIDI 60)
        option Frequency in Hz
        option MIDI number
    sentence Target_pitch C2
    positive Pitch_tolerance_cents 35
    positive Minimum_root_confidence 0.20
    integer Maximum_results 12
    comment === Output ===
    boolean Load_matching_sounds 1
    boolean Create_results_table 1
    boolean Draw_visualization 1
    boolean Advanced_settings 0
endform

# --------------------------------------------------------------------------
# Advanced defaults - deliberately kept outside the compact main form.
# --------------------------------------------------------------------------
root_search_span_cents = 1200
root_grid_cents = 25
max_harmonics = 12
minimum_duration_s = 0.03
confidence_weight = 0.25
direct_support_weight = 0.10
weak_fundamental_rescue = 1
rescue_min_direct_ratio = 0.01
rescue_min_harmonic_ratio = 0.70
max_recursion_depth = 64

if advanced_settings
    beginPause: "Spectral Sample Finder - advanced settings"
        comment: "Root analysis"
        positive: "Root search span cents", string$(root_search_span_cents)
        positive: "Root grid cents", string$(root_grid_cents)
        integer: "Maximum harmonics", string$(max_harmonics)
        positive: "Minimum duration s", string$(minimum_duration_s)
        comment: "Ranking weights (accepted files already pass pitch/confidence thresholds)"
        real: "Confidence weight", string$(confidence_weight)
        real: "Direct support weight", string$(direct_support_weight)
        comment: "Weak-fundamental octave rescue"
        boolean: "Weak fundamental rescue", weak_fundamental_rescue
        positive: "Rescue min direct ratio", string$(rescue_min_direct_ratio)
        positive: "Rescue min harmonic ratio", string$(rescue_min_harmonic_ratio)
    clickedAdvanced = endPause: "Cancel", "Continue", 2, 1
    if clickedAdvanced = 1
        exitScript: "Cancelled."
    endif
endif

if pitch_tolerance_cents <= 0 or pitch_tolerance_cents > 600
    exitScript: "Pitch tolerance must be > 0 and <= 600 cents."
endif
if minimum_root_confidence < 0 or minimum_root_confidence > 1
    exitScript: "Minimum root confidence must be between 0 and 1."
endif
if maximum_results < 1 or maximum_results > 500
    exitScript: "Maximum results must be between 1 and 500."
endif
if root_search_span_cents < pitch_tolerance_cents or root_search_span_cents > 3600
    exitScript: "Root search span must be >= pitch tolerance and <= 3600 cents."
endif
if root_grid_cents <= 0 or root_grid_cents > 100
    exitScript: "Root grid must be > 0 and <= 100 cents."
endif
if max_harmonics < 1 or max_harmonics > 32
    exitScript: "Maximum harmonics must be between 1 and 32."
endif
if minimum_duration_s <= 0
    exitScript: "Minimum duration must be positive."
endif
if confidence_weight < 0 or direct_support_weight < 0
    exitScript: "Ranking weights cannot be negative."
endif
if rescue_min_direct_ratio <= 0 or rescue_min_direct_ratio > 1
    exitScript: "Rescue minimum direct ratio must be > 0 and <= 1."
endif
if rescue_min_harmonic_ratio <= 0 or rescue_min_harmonic_ratio > 1
    exitScript: "Rescue minimum harmonic ratio must be > 0 and <= 1."
endif

# ============================================================================
# HELPERS
# ============================================================================

procedure parseTargetPitch: .mode, .text$
    .ok = 1
    .message$ = ""
    .hz = undefined
    .midi = undefined
    .s$ = replace_regex$(.text$, "^[ \t]*|[ \t]*$", "", 0)

    if .s$ = ""
        .ok = 0
        .message$ = "Target pitch is empty."
    elsif .mode = 1
        .s$ = replace$(.s$, "♯", "#", 0)
        .s$ = replace$(.s$, "♭", "b", 0)
        .s$ = replace$(.s$, " ", "", 0)
        .len = length(.s$)
        if .len < 2
            .ok = 0
            .message$ = "Use a note name such as C2, F#3 or Bb1."
        else
            .step$ = left$(.s$, 1)
            .base = undefined
            if .step$ = "C" or .step$ = "c"
                .base = 0
            elsif .step$ = "D" or .step$ = "d"
                .base = 2
            elsif .step$ = "E" or .step$ = "e"
                .base = 4
            elsif .step$ = "F" or .step$ = "f"
                .base = 5
            elsif .step$ = "G" or .step$ = "g"
                .base = 7
            elsif .step$ = "A" or .step$ = "a"
                .base = 9
            elsif .step$ = "B" or .step$ = "b"
                .base = 11
            else
                .ok = 0
                .message$ = "Unknown note name. Use A-G with optional # or b."
            endif

            if .ok
                .alter = 0
                .octave_start = 2
                if .len >= 3
                    .acc$ = mid$(.s$, 2, 1)
                    if .acc$ = "#"
                        .alter = 1
                        .octave_start = 3
                    elsif .acc$ = "b"
                        .alter = -1
                        .octave_start = 3
                    endif
                endif

                .octave_text$ = mid$(.s$, .octave_start, .len - .octave_start + 1)
                .octave = number(.octave_text$)
                if .octave = undefined
                    .ok = 0
                    .message$ = "Could not read the octave in """ + .text$ + """."
                else
                    .midi = 12 * (.octave + 1) + .base + .alter
                    .hz = 440 * 2 ^ ((.midi - 69) / 12)
                endif
            endif
        endif
    elsif .mode = 2
        .hz = number(.s$)
        if .hz = undefined or .hz <= 0
            .ok = 0
            .message$ = "Frequency must be a positive number in Hz."
        else
            .midi = 69 + 12 * log2(.hz / 440)
        endif
    else
        .midi = number(.s$)
        if .midi = undefined or .midi < 0 or .midi > 127
            .ok = 0
            .message$ = "MIDI target must be between 0 and 127."
        else
            .hz = 440 * 2 ^ ((.midi - 69) / 12)
        endif
    endif
endproc

procedure midiNoteName: .midi
    .nearest = round(.midi)
    .pc = .nearest mod 12
    .oct = floor(.nearest / 12) - 1
    if .pc = 0
        .name$ = "C"
    elsif .pc = 1
        .name$ = "C#"
    elsif .pc = 2
        .name$ = "D"
    elsif .pc = 3
        .name$ = "D#"
    elsif .pc = 4
        .name$ = "E"
    elsif .pc = 5
        .name$ = "F"
    elsif .pc = 6
        .name$ = "F#"
    elsif .pc = 7
        .name$ = "G"
    elsif .pc = 8
        .name$ = "G#"
    elsif .pc = 9
        .name$ = "A"
    elsif .pc = 10
        .name$ = "A#"
    else
        .name$ = "B"
    endif
    .result$ = .name$ + string$(.oct)
endproc

procedure pictureSafe: .s$
    .out$ = replace$(.s$, "\", "\bs", 0)
    .out$ = replace$(.out$, "_", "\_ ", 0)
    .out$ = replace$(.out$, "#", "\# ", 0)
    .out$ = replace$(.out$, "%", "\% ", 0)
    .out$ = replace$(.out$, "^", "\^ ", 0)
endproc

# Current-file multichannel power-spectrum integration. current_spectrum_<n>
# is rebuilt for every scanned file and removed immediately after analysis.
procedure currentBandEnergy: .lo, .hi
    .sum = 0
    if .lo < 0
        .lo = 0
    endif
    if .hi > current_nyquist
        .hi = current_nyquist
    endif
    if .hi > .lo
        for .c from 1 to current_n_channels
            selectObject: current_spectrum_'.c'
            .e = Get band energy: .lo, .hi
            if .e <> undefined
                .sum += .e
            endif
        endfor
    endif
    .result = .sum
endproc

# Folder collector. v0.2: ITERATIVE breadth-first queue. A recursive procedure
# does not work in Praat - procedure variables are shared between recursive
# calls, so a child call overwrites its parent's folder list and loop index.
all_paths = Create Strings as tokens: "", " "
Rename: "AudioTools_SampleFinder_paths"
skipped_deep_folders = 0

procedure collectAudioFiles: .root$
    .queue = Create Strings as tokens: "", " "
    selectObject: .queue
    Insert string: 0, .root$
    queue_depth[1] = 0
    .qi = 0
    .more = 1
    while .more
        selectObject: .queue
        .nq = Get number of strings
        if .qi >= .nq
            .more = 0
        else
            .qi += 1
            .dir$ = Get string: .qi
            .depth = queue_depth[.qi]
            if praatVersion >= 7000
                .patterns_n = 4
                .pattern_1$ = "*.wav"
                .pattern_2$ = "*.aif"
                .pattern_3$ = "*.aiff"
                .pattern_4$ = "*.flac"
            else
                .patterns_n = 8
                .pattern_1$ = "*.wav"
                .pattern_2$ = "*.WAV"
                .pattern_3$ = "*.aif"
                .pattern_4$ = "*.AIF"
                .pattern_5$ = "*.aiff"
                .pattern_6$ = "*.AIFF"
                .pattern_7$ = "*.flac"
                .pattern_8$ = "*.FLAC"
            endif
            for .p from 1 to .patterns_n
                if praatVersion >= 7000
                    .files$# = fileNames_caseInsensitive$#(.dir$ + .pattern_'.p'$)
                else
                    .files$# = fileNames$#(.dir$ + .pattern_'.p'$)
                endif
                for .i from 1 to size(.files$#)
                    selectObject: all_paths
                    Insert string: 0, .dir$ + .files$#[.i]
                endfor
            endfor
            if include_subfolders
                .folders$# = folderNames$#(.dir$ + "*")
                if size(.folders$#) > 0 and .depth >= max_recursion_depth
                    skipped_deep_folders += size(.folders$#)
                else
                    for .j from 1 to size(.folders$#)
                        .sub$ = .folders$#[.j]
                        if .sub$ <> "." and .sub$ <> ".."
                            selectObject: .queue
                            Insert string: 0, .dir$ + .sub$ + "/"
                            .nq = Get number of strings
                            queue_depth[.nq] = .depth + 1
                        endif
                    endfor
                endif
            endif
        endif
    endwhile
    removeObject: .queue
endproc

# ============================================================================
# TARGET + FOLDER RESOLUTION
# ============================================================================

@parseTargetPitch: pitch_input, target_pitch$
if not parseTargetPitch.ok
    removeObject: all_paths
    exitScript: parseTargetPitch.message$
endif

target_hz = parseTargetPitch.hz
target_midi = parseTargetPitch.midi
@midiNoteName: target_midi
target_note$ = midiNoteName.result$

directory$ = replace_regex$(folder$, "^[ \t]*|[ \t]*$", "", 0)
if directory$ = ""
    directory$ = chooseFolder$: "Select audio sample-library folder"
    directory$ = replace_regex$(directory$, "^[ \t]*|[ \t]*$", "", 0)
endif
if directory$ = ""
    removeObject: all_paths
    exitScript: "No folder selected."
endif

directory$ = replace_regex$(directory$, "\\\\", "/", 0)
directory$ = replace_regex$(directory$, "[\\/]+$", "", 0)
if praatVersion >= 7000
    if not folderExists(directory$)
        removeObject: all_paths
        exitScript: "Folder not found: " + directory$
    endif
endif
directory$ = directory$ + "/"

# Collect and sort once so every run is deterministic.
@collectAudioFiles: directory$
selectObject: all_paths
Sort
# remove duplicates (older Praat on Windows matches *.wav and *.WAV alike)
n_raw_paths = Get number of strings
if n_raw_paths > 1
    unique_paths = Create Strings as tokens: "", " "
    prev_path$ = ""
    for i from 1 to n_raw_paths
        selectObject: all_paths
        this_path$ = Get string: i
        if this_path$ <> prev_path$
            selectObject: unique_paths
            Insert string: 0, this_path$
        endif
        prev_path$ = this_path$
    endfor
    removeObject: all_paths
    all_paths = unique_paths
endif
selectObject: all_paths
total_found = Get number of strings
if total_found = 0
    removeObject: all_paths
    exitScript: "No WAV, AIFF, AIF or FLAC files were found in the selected folder."
endif

# Internal results Table doubles as the persistent report when requested.
resultsTable = Create Table with column names: "SampleFinder_Results", 0,
    ... "Rank FileName Path ObjectName TargetNote Target_Hz DetectedNote Detected_Hz Detected_MIDI CentsError AbsCentsError RootConfidence DirectSupport MatchScore Duration_s Channels SampleRate_Hz Centroid_Hz Spread_Hz WeakFundamentalRescue Loaded"

writeInfoLine: "=== Spectral Sample Finder v0.2.0 ==="
appendInfoLine: "Folder: ", directory$
appendInfoLine: "Files found: ", total_found
appendInfoLine: "Target: ", target_note$, "  ", fixed$(target_hz, 3), " Hz  (MIDI ", fixed$(target_midi, 2), ")"
appendInfoLine: "Tolerance: +/-", fixed$(pitch_tolerance_cents, 1), " cents"
appendInfoLine: "Minimum root confidence: ", fixed$(minimum_root_confidence, 2)
appendInfoLine: "Root engine: spectral harmonic summation + direct support, power-summed channels"
appendInfoLine: ""

# ============================================================================
# CORPUS SCAN
# ============================================================================

readable_count = 0
analysed_count = 0
skipped_read = 0
skipped_short = 0
skipped_spectrum = 0
match_count = 0
all_n = 0
rej_pitch = 0
rej_conf = 0
rej_both = 0
rej_octave = 0
progress_step = max(1, floor(total_found / 20))

for file_index from 1 to total_found
    selectObject: all_paths
    current_path$ = Get string: file_index

    if fileReadable(current_path$)
        readable_count += 1
        selectObject: all_paths
        nocheck Read from file: current_path$

        if numberOfSelected("Sound") >= 1
            current_sound = selected("Sound", 1)
            selectObject: current_sound
            current_object_name$ = selected$("Sound")
            current_duration = Get total duration
            current_n_channels = Get number of channels
            current_sample_rate = Get sampling frequency
            current_nyquist = current_sample_rate / 2

            if current_duration >= minimum_duration_s and current_nyquist > target_hz * 1.05
                analysed_count += 1

                # Build one Spectrum per channel; do not fold stereo to mono.
                for ch from 1 to current_n_channels
                    selectObject: current_sound
                    current_channel = Extract one channel: ch
                    current_spectrum = To Spectrum: "yes"
                    current_spectrum_'ch' = current_spectrum
                    removeObject: current_channel
                endfor

                # Global spectral moments for report/QC.
                current_total_energy = 0
                current_centroid_num = 0
                current_second_num = 0
                for ch from 1 to current_n_channels
                    selectObject: current_spectrum_'ch'
                    current_channel_energy = Get band energy: 0, current_nyquist
                    current_channel_centroid = Get centre of gravity: 2
                    current_channel_spread = Get standard deviation: 2
                    if current_channel_energy <> undefined and current_channel_energy > 0 and current_channel_centroid <> undefined and current_channel_spread <> undefined
                        current_total_energy += current_channel_energy
                        current_centroid_num += current_channel_energy * current_channel_centroid
                        current_second_num += current_channel_energy * (current_channel_spread * current_channel_spread + current_channel_centroid * current_channel_centroid)
                    endif
                endfor

                if current_total_energy > 0
                    current_centroid = current_centroid_num / current_total_energy
                    current_variance = current_second_num / current_total_energy - current_centroid * current_centroid
                    if current_variance < 0
                        current_variance = 0
                    endif
                    current_spread = sqrt(current_variance)

                    # Target-centred broad root search. One octave on either side
                    # by default is wide enough to let octave competitors win and
                    # therefore prevents accepting their subharmonic aliases.
                    current_root_min = target_hz * 2 ^ (-root_search_span_cents / 1200)
                    current_root_max = target_hz * 2 ^ ( root_search_span_cents / 1200)
                    if current_root_min < 20
                        current_root_min = 20
                    endif
                    if current_root_max > current_nyquist / 2
                        current_root_max = current_nyquist / 2
                    endif

                    if current_root_max > current_root_min
                        current_n_candidates = floor(1200 * log2(current_root_max / current_root_min) / root_grid_cents) + 1
                        current_max_direct_density = 0

                        for r from 1 to current_n_candidates
                            current_candidate = current_root_min * 2 ^ (((r - 1) * root_grid_cents) / 1200)
                            current_root_freq_'r' = current_candidate
                            current_halfwidth = current_candidate * 0.015
                            if current_halfwidth < 2
                                current_halfwidth = 2
                            endif
                            @currentBandEnergy: current_candidate - current_halfwidth, current_candidate + current_halfwidth
                            current_direct_density = currentBandEnergy.result / (2 * current_halfwidth)
                            current_root_direct_'r' = current_direct_density
                            if current_direct_density > current_max_direct_density
                                current_max_direct_density = current_direct_density
                            endif
                        endfor

                        current_best_score = -1
                        current_best_root = current_root_min
                        current_best_direct_support = 0
                        for r from 1 to current_n_candidates
                            current_candidate = current_root_freq_'r'
                            current_harmonic_sum = 0
                            for h from 1 to max_harmonics
                                current_harmonic_freq = current_candidate * h
                                if current_harmonic_freq <= current_nyquist and current_harmonic_freq <= 5000
                                    current_halfwidth = current_harmonic_freq * 0.015
                                    if current_halfwidth < 2
                                        current_halfwidth = 2
                                    endif
                                    @currentBandEnergy: current_harmonic_freq - current_halfwidth, current_harmonic_freq + current_halfwidth
                                    current_harmonic_density = currentBandEnergy.result / (2 * current_halfwidth)
                                    current_harmonic_sum += current_harmonic_density / (h ^ 0.7)
                                endif
                            endfor

                            current_direct_support = 0
                            if current_max_direct_density > 0
                                current_direct_support = sqrt(current_root_direct_'r' / current_max_direct_density)
                            endif
                            current_harmonic_sum_'r' = current_harmonic_sum
                            current_root_score = current_harmonic_sum * (0.25 + 0.75 * current_direct_support)
                            current_root_score_'r' = current_root_score
                            if current_root_score > current_best_score
                                current_best_score = current_root_score
                                current_best_root = current_candidate
                                current_best_direct_support = current_direct_support
                            endif
                        endfor

                        # Target-aware weak-fundamental rescue. A real low string can
                        # have H2 stronger than H1, causing the general root estimator to
                        # prefer the octave. Rescue is permitted only when (1) the winner
                        # is approximately one octave above the requested target, (2) the
                        # target candidate still explains most of the harmonic structure,
                        # and (3) measurable direct energy exists at the requested F0.
                        # A true octave-up sample has essentially zero direct energy at
                        # the lower target and therefore fails this guard.
                        current_weakfund_rescue = 0
                        current_rescue_confidence = 0
                        if weak_fundamental_rescue
                            current_target_i = 1
                            current_target_sep = 1e9
                            for ri from 1 to current_n_candidates
                                current_sep_target = abs(1200 * log2(current_root_freq_'ri' / target_hz))
                                if current_sep_target < current_target_sep
                                    current_target_sep = current_sep_target
                                    current_target_i = ri
                                endif
                            endfor
                            current_octave_sep = abs(1200 * log2(current_best_root / (2 * target_hz)))
                            if current_octave_sep <= 100 and current_max_direct_density > 0
                                current_target_direct_ratio = current_root_direct_'current_target_i' / current_max_direct_density
                                current_best_i = 1
                                current_best_i_sep = 1e9
                                for ri from 1 to current_n_candidates
                                    current_sep_best = abs(1200 * log2(current_root_freq_'ri' / current_best_root))
                                    if current_sep_best < current_best_i_sep
                                        current_best_i_sep = current_sep_best
                                        current_best_i = ri
                                    endif
                                endfor
                                if current_harmonic_sum_'current_best_i' > 0
                                    current_target_harmonic_ratio = current_harmonic_sum_'current_target_i' / current_harmonic_sum_'current_best_i'
                                else
                                    current_target_harmonic_ratio = 0
                                endif
                                if current_target_direct_ratio >= rescue_min_direct_ratio and current_target_harmonic_ratio >= rescue_min_harmonic_ratio
                                    current_best_root = current_root_freq_'current_target_i'
                                    current_best_score = current_root_score_'current_target_i'
                                    current_best_direct_support = sqrt(current_target_direct_ratio)
                                    current_weakfund_rescue = 1
                                    current_rescue_confidence = min(0.65, 0.25 + 0.50 * current_target_harmonic_ratio + 0.25 * sqrt(current_target_direct_ratio))
                                endif
                            endif
                        endif

                        # Confidence against strongest distinct competitor.
                        current_second_score = 0
                        for r from 1 to current_n_candidates
                            current_candidate = current_root_freq_'r'
                            current_sep = abs(1200 * log2(current_candidate / current_best_root))
                            if current_sep >= 75 and current_root_score_'r' > current_second_score
                                current_second_score = current_root_score_'r'
                            endif
                        endfor
                        if current_best_score > 0
                            current_confidence = (current_best_score - current_second_score) / current_best_score
                        else
                            current_confidence = 0
                        endif
                        current_confidence = max(0, min(1, current_confidence))
                        if current_weakfund_rescue
                            current_confidence = current_rescue_confidence
                        endif

                        # v0.2: precise F0. Peak frequency of H1-H6 by parabolic
                        # interpolation on the power-summed channel spectra (sub-bin
                        # precision), combined as a power/h-weighted log mean.
                        for ch from 1 to current_n_channels
                            selectObject: current_spectrum_'ch'
                            current_ltas_'ch' = To Ltas (1-to-1)
                        endfor
                        current_ltas = current_ltas_1
                        for ch from 2 to current_n_channels
                            current_ltas_other = current_ltas_'ch'
                            selectObject: current_ltas
                            Formula: "10 * log10(10 ^ (self / 10) + 10 ^ (object[current_ltas_other, col] / 10))"
                        endfor
                        selectObject: current_ltas
                        current_f0_num = 0
                        current_f0_den = 0
                        for h from 1 to 6
                            current_hf = current_best_root * h
                            current_hf_lo = current_hf * 2 ^ (-50 / 1200)
                            current_hf_hi = current_hf * 2 ^ (50 / 1200)
                            if current_hf_hi < current_nyquist and current_hf <= 5000
                                current_fpk = Get frequency of maximum: current_hf_lo, current_hf_hi, "Parabolic"
                                current_dbpk = Get maximum: current_hf_lo, current_hf_hi, "Parabolic"
                                if current_fpk <> undefined and current_dbpk <> undefined
                                    current_w = 10 ^ (current_dbpk / 10) / h
                                    current_f0_num += current_w * log2(current_fpk / h)
                                    current_f0_den += current_w
                                endif
                            endif
                        endfor
                        if current_f0_den > 0
                            current_detected_hz = 2 ^ (current_f0_num / current_f0_den)
                        else
                            current_detected_hz = current_best_root
                        endif
                        for ch from 1 to current_n_channels
                            removeObject: current_ltas_'ch'
                        endfor

                        current_detected_midi = 69 + 12 * log2(current_detected_hz / 440)
                        current_cents_error = 1200 * log2(current_detected_hz / target_hz)
                        current_abs_cents = abs(current_cents_error)
                        @midiNoteName: current_detected_midi
                        current_detected_note$ = midiNoteName.result$

                        current_match_score = current_abs_cents / pitch_tolerance_cents
                            ... + confidence_weight * (1 - current_confidence)
                            ... + direct_support_weight * (1 - current_best_direct_support)

                        slash_pos = rindex(current_path$, "/")
                        if slash_pos > 0
                            current_file_name$ = mid$(current_path$, slash_pos + 1, length(current_path$) - slash_pos)
                        else
                            current_file_name$ = current_path$
                        endif

                        # v0.2: keep every analysed file for the report
                        all_n += 1
                        all_cents[all_n] = current_cents_error
                        all_conf[all_n] = current_confidence
                        all_hz[all_n] = current_detected_hz
                        all_path$[all_n] = current_path$
                        all_name$[all_n] = current_file_name$
                        all_state[all_n] = 0
                        current_pitch_ok = current_abs_cents <= pitch_tolerance_cents
                        current_conf_ok = current_confidence >= minimum_root_confidence
                        if current_pitch_ok and current_conf_ok
                            all_state[all_n] = 1 + current_weakfund_rescue
                        elsif current_conf_ok
                            rej_pitch += 1
                        elsif current_pitch_ok
                            rej_conf += 1
                        else
                            rej_both += 1
                        endif
                        if not current_pitch_ok
                            if abs(current_abs_cents - 1200) <= pitch_tolerance_cents
                                rej_octave += 1
                            endif
                        endif

                        if current_pitch_ok and current_conf_ok
                            match_count += 1

                            selectObject: resultsTable
                            Append row
                            row = Get number of rows
                            Set numeric value: row, "Rank", 0
                            Set string value: row, "FileName", current_file_name$
                            Set string value: row, "Path", current_path$
                            Set string value: row, "ObjectName", current_object_name$
                            Set string value: row, "TargetNote", target_note$
                            Set numeric value: row, "Target_Hz", target_hz
                            Set string value: row, "DetectedNote", current_detected_note$
                            Set numeric value: row, "Detected_Hz", current_detected_hz
                            Set numeric value: row, "Detected_MIDI", current_detected_midi
                            Set numeric value: row, "CentsError", current_cents_error
                            Set numeric value: row, "AbsCentsError", current_abs_cents
                            Set numeric value: row, "RootConfidence", current_confidence
                            Set numeric value: row, "DirectSupport", current_best_direct_support
                            Set numeric value: row, "MatchScore", current_match_score
                            Set numeric value: row, "Duration_s", current_duration
                            Set numeric value: row, "Channels", current_n_channels
                            Set numeric value: row, "SampleRate_Hz", current_sample_rate
                            Set numeric value: row, "Centroid_Hz", current_centroid
                            Set numeric value: row, "Spread_Hz", current_spread
                            Set numeric value: row, "WeakFundamentalRescue", current_weakfund_rescue
                            Set numeric value: row, "Loaded", 0
                        endif
                    else
                        skipped_spectrum += 1
                    endif
                else
                    skipped_spectrum += 1
                endif

                # Remove only per-file analysis objects.
                for ch from 1 to current_n_channels
                    removeObject: current_spectrum_'ch'
                endfor
            else
                skipped_short += 1
            endif

            removeObject: current_sound
        else
            skipped_read += 1
        endif
    else
        skipped_read += 1
    endif

    if file_index mod progress_step = 0 or file_index = total_found
        appendInfoLine: "Scanned ", file_index, "/", total_found, "  |  matches so far: ", match_count
    endif
endfor

removeObject: all_paths

# ============================================================================
# RANK, LOAD TOP MATCHES, REPORT
# ============================================================================

selectObject: resultsTable
Sort rows: "MatchScore"
match_count = Get number of rows

if match_count > 0
    for row from 1 to match_count
        Set numeric value: row, "Rank", row
    endfor
endif

top_count = min(match_count, maximum_results)
loaded_count = 0
loaded_ids# = zero#(max(1, top_count))

if load_matching_sounds and top_count > 0
    for rank from 1 to top_count
        selectObject: resultsTable
        load_path$ = object$[resultsTable, rank, "Path"]
        if fileReadable(load_path$)
            selectObject: resultsTable
            nocheck Read from file: load_path$
            if numberOfSelected("Sound") >= 1
                loaded_count += 1
                loaded_id = selected("Sound", 1)
                loaded_ids#[loaded_count] = loaded_id
                selectObject: resultsTable
                Set numeric value: rank, "Loaded", 1
            endif
        endif
    endfor
endif

# Stable object name based on the requested pitch.
object_pitch$ = replace$(target_note$, "#", "sharp", 0)
object_pitch$ = replace$(object_pitch$, "b", "flat", 0)
selectObject: resultsTable
Rename: "SampleFinder_" + object_pitch$ + "_Results"
resultsTable = selected("Table")

appendInfoLine: ""
appendInfoLine: "=== RESULTS ==="
appendInfoLine: "Readable files: ", readable_count
appendInfoLine: "Analysed files: ", analysed_count
appendInfoLine: "Pitch matches: ", match_count
appendInfoLine: "Top results requested: ", maximum_results
appendInfoLine: "Sounds loaded: ", loaded_count
if skipped_read > 0
    appendInfoLine: "Unreadable/unsupported skipped: ", skipped_read
endif
if skipped_short > 0
    appendInfoLine: "Too short / insufficient Nyquist skipped: ", skipped_short
endif
if skipped_spectrum > 0
    appendInfoLine: "Unstable spectrum skipped: ", skipped_spectrum
endif
if skipped_deep_folders > 0
    appendInfoLine: "Folders skipped at recursion-depth limit: ", skipped_deep_folders
endif
appendInfoLine: ""

appendInfoLine: "Rejected - pitch only: ", rej_pitch, "   confidence only: ", rej_conf, "   both: ", rej_both, "   (near-octave: ", rej_octave, ")"
appendInfoLine: ""

if match_count = 0
    appendInfoLine: "No file met both the pitch-tolerance and confidence thresholds."
else
    appendInfoLine: "Best matches:"
    info_count = min(top_count, 12)
    for rank from 1 to info_count
        file_name$ = object$[resultsTable, rank, "FileName"]
        detected_hz = object[resultsTable, rank, "Detected_Hz"]
        cents_error = object[resultsTable, rank, "CentsError"]
        confidence = object[resultsTable, rank, "RootConfidence"]
        detected_note$ = object$[resultsTable, rank, "DetectedNote"]
        rescue_flag = object[resultsTable, rank, "WeakFundamentalRescue"]
        @centsText: cents_error
        rescue_text$ = ""
        if rescue_flag
            rescue_text$ = "  |  weak-F0 rescue"
        endif
        appendInfoLine: "  ", rank, ". ", file_name$, "  |  ", detected_note$, " ", fixed$(detected_hz, 2), " Hz  |  ", centsText.result$, " c  |  conf ", fixed$(confidence, 3), rescue_text$
    endfor
endif

if create_results_table
    selectObject: resultsTable
    appendInfoLine: "Results table: Table ", selected$("Table"), " (", match_count, " matching rows)"
endif

# ============================================================================
# VISUALIZATION - AudioTools house style, 8 x 9.6 in
# ============================================================================

if draw_visualization and all_n > 0
    vzPrim$   = "{0.20, 0.48, 0.75}"
    vzSec$    = "{0.85, 0.38, 0.18}"
    vzGrey$   = "{0.55, 0.55, 0.60}"
    vzGround$ = "{0.97, 0.97, 0.97}"
    vzGrid$   = "{0.80, 0.80, 0.80}"
    vzAccept$ = "{0.87, 0.92, 0.97}"
    vzSubTx$  = "{0.35, 0.35, 0.50}"
    vzSumTx$  = "{0.25, 0.25, 0.35}"
    vzSpan = root_search_span_cents
    vzTol = pitch_tolerance_cents
    display_count = min(top_count, 15)

    Erase all

    # ---------------- Title band ----------------
    Font size: 12
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Text: 0.5, "centre", 0.68, "half", "##Spectral Sample Finder v0.2.0##"
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.02, 0.50
    Axes: 0, 1, 0, 1
    Colour: vzSubTx$
    @pictureSafe: directory$
    vzDir$ = pictureSafe.out$
    if length(directory$) > 60
        @pictureSafe: "..." + right$(directory$, 57)
        vzDir$ = pictureSafe.out$
    endif
    Text: 0.5, "centre", 0.22, "half", "target " + target_note$ + "  " + fixed$(target_hz, 2) + " Hz   |   ±" + fixed$(vzTol, 0) + "¢,  confidence ≥ " + fixed$(minimum_root_confidence, 2) + "   |   " + string$(analysed_count) + " files analysed, " + string$(match_count) + " accepted   |   " + vzDir$

    # ---------------- A  Corpus map ----------------
    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.95, 3.05
    vzXr = vzSpan * 1.06
    Axes: -vzXr, vzXr, 0, 1.08
    Paint rectangle: vzGround$, -vzXr, vzXr, 0, 1.08
    Paint rectangle: vzAccept$, -vzTol, vzTol, minimum_root_confidence, 1.08
    Colour: vzGrid$
    Dotted line
    Draw line: -vzXr, minimum_root_confidence, vzXr, minimum_root_confidence
    for vzI from 1 to 5
        vzX = (vzI - 3) * 600
        if vzI = 2 or vzI = 4
            vzX = (vzI - 3) * 700
        endif
        if abs(vzX) <= vzSpan and vzX <> 0
            Draw line: vzX, 0, vzX, 1.0
        endif
    endfor
    Solid line
    Colour: vzGrey$
    Draw line: 0, 0, 0, 1.0
    # rejected first, accepted on top
    for vzI from 1 to all_n
        if all_state[vzI] = 0
            Paint circle (mm): vzGrey$, max(-vzSpan, min(vzSpan, all_cents[vzI])), all_conf[vzI], 0.9
        endif
    endfor
    for vzI from 1 to all_n
        if all_state[vzI] = 1
            Paint circle (mm): vzPrim$, all_cents[vzI], all_conf[vzI], 1.4
        elsif all_state[vzI] = 2
            Paint circle (mm): vzSec$, all_cents[vzI], all_conf[vzI], 1.4
        endif
    endfor

    Font size: 6
    Select inner viewport: 0.60, 7.70, 0.95, 3.05
    Axes: -vzXr, vzXr, 0, 1.08
    Colour: vzSubTx$
    if vzSpan >= 1200
        Text: -1200, "centre", 1.01, "bottom", "\-- 8ve"
        Text: 1200, "centre", 1.01, "bottom", "+ 8ve"
    endif
    if vzSpan >= 700
        Text: -700, "centre", 1.01, "bottom", "\-- 5th"
        Text: 700, "centre", 1.01, "bottom", "+ 5th"
    endif
    Text: 0, "centre", 1.01, "bottom", "##target##"
    Select inner viewport: 0.60, 7.70, 0.95, 3.05
    Axes: 0, 1, 0, 1
    Paint circle (mm): vzPrim$, 0.015, 0.07, 1.4
    Paint circle (mm): vzSec$, 0.120, 0.07, 1.4
    Paint circle (mm): vzGrey$, 0.315, 0.07, 0.9
    Colour: vzSubTx$
    Text: 0.024, "left", 0.07, "half", "accepted"
    Text: 0.129, "left", 0.07, "half", "accepted by weak-F0 rescue"
    Text: 0.324, "left", 0.07, "half", "rejected"
    Text: 0.415, "left", 0.07, "half", "shaded = acceptance region (pitch and confidence)"

    Font size: 7
    Select inner viewport: 0.60, 7.70, 0.95, 3.05
    Axes: -vzXr, vzXr, 0, 1.08
    Colour: "Black"
    Draw inner box
    @niceStep: 2 * vzSpan, 8
    Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
    Marks left every: 1, 0.25, "yes", "yes", "no"
    Text left: "yes", "Root confidence"
    Text bottom: "yes", "Detected root relative to target (cents)"
    Font size: 8
    Select inner viewport: 0.60, 7.70, 0.95, 3.05
    Text top: "no", "##A   Corpus map \-- every analysed file##"

    # ---------------- B  Ranked matches ----------------
    # rail (names) 0.60-2.55 in | B1 pitch error 2.60-5.05 in | B2 confidence 5.40-7.70 in
    if display_count > 0
        vzRows = max(display_count, 6)
        vzB1w = 2.45
        vzRailL = -vzTol - (2.00 / vzB1w) * 2 * vzTol
        vzRailR = -vzTol - (0.06 / vzB1w) * 2 * vzTol

        Font size: 7
        Select inner viewport: 2.60, 5.05, 3.60, 6.35
        Axes: -vzTol, vzTol, vzRows + 0.5, 0.5
        Paint rectangle: vzGround$, -vzTol, vzTol, vzRows + 0.5, 0.5
        Colour: vzGrid$
        Dotted line
        Draw line: -vzTol / 2, 0.5, -vzTol / 2, vzRows + 0.5
        Draw line: vzTol / 2, 0.5, vzTol / 2, vzRows + 0.5
        Solid line
        Colour: vzGrey$
        Draw line: 0, 0.5, 0, vzRows + 0.5
        for vzR from 1 to display_count
            vzC = object[resultsTable, vzR, "CentsError"]
            if object[resultsTable, vzR, "WeakFundamentalRescue"]
                vzCol$ = vzSec$
            else
                vzCol$ = vzPrim$
            endif
            Colour: vzCol$
            Line width: 2
            Draw line: 0, vzR, vzC, vzR
            Line width: 1
            Paint circle (mm): vzCol$, vzC, vzR, 1.5
        endfor

        # rail text
        Font size: 6
        Select inner viewport: 2.60, 5.05, 3.60, 6.35
        Axes: -vzTol, vzTol, vzRows + 0.5, 0.5
        for vzR from 1 to display_count
            vzName$ = object$[resultsTable, vzR, "FileName"]
            if length(vzName$) > 30
                vzName$ = left$(vzName$, 28) + "..."
            endif
            @pictureSafe: vzName$
            vzC = object[resultsTable, vzR, "CentsError"]
            @centsText: vzC
            vzCt$ = centsText.result$ + "¢"
            Colour: vzSumTx$
            Text: vzRailL, "left", vzR, "half", string$(vzR) + "  " + pictureSafe.out$
            if object[resultsTable, vzR, "WeakFundamentalRescue"]
                Colour: vzSec$
            else
                Colour: vzPrim$
            endif
            Text: vzRailR, "right", vzR, "half", object$[resultsTable, vzR, "DetectedNote"] + " " + vzCt$
        endfor

        Font size: 7
        Select inner viewport: 2.60, 5.05, 3.60, 6.35
        Axes: -vzTol, vzTol, vzRows + 0.5, 0.5
        Colour: "Black"
        Draw inner box
        @niceStep: 2 * vzTol, 4
        Marks bottom every: 1, niceStep.result, "yes", "yes", "no"
        Text bottom: "yes", "Pitch error (cents)"
        Font size: 8
        Select inner viewport: 2.60, 5.05, 3.60, 6.35
        if match_count > display_count
            Text top: "no", "##B   Top " + string$(display_count) + " of " + string$(match_count) + " matches##"
        else
            Text top: "no", "##B   Matches, ranked##"
        endif

        # B2 confidence
        Font size: 7
        Select inner viewport: 5.40, 7.70, 3.60, 6.35
        Axes: 0, 1, vzRows + 0.5, 0.5
        Paint rectangle: vzGround$, 0, 1, vzRows + 0.5, 0.5
        for vzR from 1 to display_count
            vzConf = object[resultsTable, vzR, "RootConfidence"]
            if object[resultsTable, vzR, "WeakFundamentalRescue"]
                vzCol$ = vzSec$
            else
                vzCol$ = vzPrim$
            endif
            Paint rectangle: vzCol$, 0, vzConf, vzR - 0.28, vzR + 0.28
        endfor
        Colour: vzGrey$
        Dotted line
        Draw line: minimum_root_confidence, 0.5, minimum_root_confidence, vzRows + 0.5
        Solid line
        Font size: 6
        Select inner viewport: 5.40, 7.70, 3.60, 6.35
        Axes: 0, 1, vzRows + 0.5, 0.5
        Colour: vzSumTx$
        for vzR from 1 to display_count
            vzConf = object[resultsTable, vzR, "RootConfidence"]
            Text: min(vzConf + 0.02, 0.86), "left", vzR, "half", fixed$(vzConf, 2)
        endfor
        Font size: 7
        Select inner viewport: 5.40, 7.70, 3.60, 6.35
        Axes: 0, 1, vzRows + 0.5, 0.5
        Colour: "Black"
        Draw inner box
        Marks bottom every: 1, 0.25, "yes", "yes", "no"
        Text bottom: "yes", "Root confidence (dotted = threshold)"
        Font size: 8
        Select inner viewport: 5.40, 7.70, 3.60, 6.35
        Text top: "no", "##Confidence##"
    else
        Font size: 7
        Select inner viewport: 0.60, 7.70, 3.60, 6.35
        Axes: 0, 1, 0, 1
        Paint rectangle: vzGround$, 0, 1, 0, 1
        Colour: vzSumTx$
        Text: 0.5, "centre", 0.55, "half", "##No file met both the pitch-tolerance and confidence thresholds.##"
        Text: 0.5, "centre", 0.40, "half", "Panel A shows where the corpus landed; panel C shows the closest rejected file."
        Select inner viewport: 0.60, 7.70, 3.60, 6.35
        Axes: 0, 1, 0, 1
        Colour: "Black"
        Draw inner box
        Font size: 8
        Select inner viewport: 0.60, 7.70, 3.60, 6.35
        Text top: "no", "##B   Matches##"
    endif

    # ---------------- C  Spectrum of the best (or closest) file ----------------
    if match_count > 0
        vzPath$ = object$[resultsTable, 1, "Path"]
        vzName$ = object$[resultsTable, 1, "FileName"]
        vzDetHz = object[resultsTable, 1, "Detected_Hz"]
        vzDetC = object[resultsTable, 1, "CentsError"]
        vzWhat$ = "best match"
    else
        vzBestI = 1
        for vzI from 2 to all_n
            if abs(all_cents[vzI]) < abs(all_cents[vzBestI])
                vzBestI = vzI
            endif
        endfor
        vzPath$ = all_path$[vzBestI]
        vzName$ = all_name$[vzBestI]
        vzDetHz = all_hz[vzBestI]
        vzDetC = all_cents[vzBestI]
        vzWhat$ = "closest rejected file"
    endif
    vzOk = 0
    vzTempSnd = 0
    if match_count > 0 and loaded_count > 0 and object[resultsTable, 1, "Loaded"] = 1
        vzOk = 1
        vzSnd = loaded_ids#[1]
    elsif fileReadable(vzPath$)
        nocheck Read from file: vzPath$
        if numberOfSelected("Sound") >= 1
            vzOk = 1
            vzTempSnd = 1
            vzSnd = selected("Sound", 1)
        endif
    endif
    Font size: 7
    Select inner viewport: 0.60, 7.70, 6.85, 8.25
    if vzOk
        selectObject: vzSnd
        vzNch = Get number of channels
        vzNyq = Get sampling frequency
        vzNyq = vzNyq / 2
        for ch from 1 to vzNch
            selectObject: vzSnd
            vzTmp = Extract one channel: ch
            vzSp = To Spectrum: "yes"
            vzLt_'ch' = To Ltas (1-to-1)
            removeObject: vzTmp, vzSp
        endfor
        vzLt = vzLt_1
        for ch from 2 to vzNch
            vzOther = vzLt_'ch'
            selectObject: vzLt
            Formula: "10 * log10(10 ^ (self / 10) + 10 ^ (object[vzOther, col] / 10))"
        endfor
        selectObject: vzLt
        vzBw = Get bin width
        vzFLo = max(20, target_hz / 2.5)
        vzFHi = min(vzNyq * 0.95, target_hz * 14)
        vzNB = 420
        vzMax = -1e30
        for b from 1 to vzNB
            vzLo = vzFLo * (vzFHi / vzFLo) ^ ((b - 1) / vzNB)
            vzHi = vzFLo * (vzFHi / vzFLo) ^ (b / vzNB)
            vzFc[b] = sqrt(vzLo * vzHi)
            if vzHi - vzLo < 2 * vzBw
                vzLo = vzFc[b] - vzBw
                vzHi = vzFc[b] + vzBw
            endif
            vzDb[b] = Get maximum: vzLo, vzHi, "None"
            if vzDb[b] = undefined
                vzDb[b] = -1e30
            endif
            vzMax = max(vzMax, vzDb[b])
        endfor
        for b from 1 to vzNB
            vzDb[b] = max(-70, vzDb[b] - vzMax)
        endfor
        for ch from 1 to vzNch
            removeObject: vzLt_'ch'
        endfor
        if vzTempSnd
            removeObject: vzSnd
        endif

        vzX1 = log10(vzFLo)
        vzX2 = log10(vzFHi)
        Select inner viewport: 0.60, 7.70, 6.85, 8.25
        Axes: vzX1, vzX2, -70, 8
        Paint rectangle: vzGround$, vzX1, vzX2, -70, 8
        Colour: vzGrid$
        Dotted line
        for h from 1 to 14
            if target_hz * h < vzFHi
                Draw line: log10(target_hz * h), -70, log10(target_hz * h), 0
            endif
        endfor
        Solid line
        Colour: vzPrim$
        Line width: 1
        for b from 2 to vzNB
            vzB0 = b - 1
            Draw line: log10(vzFc[vzB0]), vzDb[vzB0], log10(vzFc[b]), vzDb[b]
        endfor
        Colour: vzSec$
        Line width: 2
        Draw line: log10(vzDetHz), -70, log10(vzDetHz), -58
        Line width: 1

        Font size: 6
        Select inner viewport: 0.60, 7.70, 6.85, 8.25
        Axes: vzX1, vzX2, -70, 8
        Colour: vzSubTx$
        for h from 1 to 12
            if h <= 4 or h = 6 or h = 8 or h = 12
                if target_hz * h < vzFHi
                    Text: log10(target_hz * h), "centre", 1, "bottom", "H" + string$(h)
                endif
            endif
        endfor
        Colour: vzSec$
        @centsText: vzDetC
        vzCt$ = centsText.result$ + "¢"
        Text: log10(vzDetHz), "left", -64, "half", "  detected " + fixed$(vzDetHz, 2) + " Hz  " + vzCt$

        Font size: 7
        Select inner viewport: 0.60, 7.70, 6.85, 8.25
        Axes: vzX1, vzX2, -70, 8
        Colour: "Black"
        Draw inner box
        Marks left every: 1, 20, "yes", "yes", "no"
        vzTk_1 = 20
        vzTk_2 = 50
        vzTk_3 = 100
        vzTk_4 = 200
        vzTk_5 = 500
        vzTk_6 = 1000
        vzTk_7 = 2000
        vzTk_8 = 5000
        vzTk_9 = 10000
        for vzT from 1 to 9
            vzTf = vzTk_'vzT'
            if vzTf >= vzFLo and vzTf <= vzFHi
                if vzTf >= 1000
                    vzTl$ = string$(vzTf / 1000) + "k"
                else
                    vzTl$ = string$(vzTf)
                endif
                One mark bottom: log10(vzTf), "no", "yes", "no", vzTl$
            endif
        endfor
        Text left: "yes", "dB re peak"
        Text bottom: "yes", "Frequency (Hz)  \--  dotted = harmonics of the target"
        @pictureSafe: vzName$
        Font size: 8
        Select inner viewport: 0.60, 7.70, 6.85, 8.25
        Text top: "no", "##C   Spectrum of the " + vzWhat$ + ": " + pictureSafe.out$ + "##"
    else
        Axes: 0, 1, 0, 1
        Colour: vzSumTx$
        Text: 0.5, "centre", 0.5, "half", "Could not re-read the file for the spectrum panel."
        Select inner viewport: 0.60, 7.70, 6.85, 8.25
        Axes: 0, 1, 0, 1
        Colour: "Black"
        Draw inner box
    endif

    # ---------------- Summary strip ----------------
    Font size: 6
    Select inner viewport: 0.60, 7.70, 8.75, 9.45
    Axes: 0, 1, 0, 1
    Paint rectangle: "{0.94, 0.94, 0.94}", 0, 1, 0, 1
    Colour: vzSumTx$
    Text: 0.01, "left", 0.80, "half", "##Corpus:## " + string$(total_found) + " files found, " + string$(readable_count) + " readable, " + string$(analysed_count) + " analysed, " + string$(match_count) + " accepted, " + string$(loaded_count) + " loaded     ##Rejected:## pitch only " + string$(rej_pitch) + ",  confidence only " + string$(rej_conf) + ",  both " + string$(rej_both) + "   (of which near-octave " + string$(rej_octave) + ")"
    Text: 0.01, "left", 0.50, "half", "##Skipped:## unreadable " + string$(skipped_read) + ",  too short / Nyquist " + string$(skipped_short) + ",  unstable spectrum " + string$(skipped_spectrum) + "     ##Ranking:## |error|/tolerance + " + fixed$(confidence_weight, 2) + "(1 \-- confidence) + " + fixed$(direct_support_weight, 2) + "(1 \-- direct support)"
    Text: 0.01, "left", 0.20, "half", "##Pitch:## root chosen by harmonic summation (±" + fixed$(vzSpan, 0) + "¢ search), then refined from power-weighted parabolic peaks of H1\--H6; channels power-summed"
    Select inner viewport: 0.60, 7.70, 8.75, 9.45
    Axes: 0, 1, 0, 1
    Colour: "Black"
    Draw inner box

    Font size: 10
    Colour: "Black"
    Select outer viewport: 0, 8, 0, 9.6
endif

procedure centsText: .c
    .r = round(.c * 10) / 10
    if .r > 0
        .result$ = "+" + fixed$(.r, 1)
    elsif .r < 0
        .result$ = fixed$(.r, 1)
    else
        .result$ = "0.0"
    endif
endproc

procedure niceStep: .span, .target
    .raw = .span / .target
    .mag = 10 ^ floor(log10(.raw))
    .result = 10 * .mag
    if 5 * .mag >= .raw
        .result = 5 * .mag
    endif
    if 2 * .mag >= .raw
        .result = 2 * .mag
    endif
    if .mag >= .raw
        .result = .mag
    endif
endproc

if not create_results_table
    removeObject: resultsTable
    resultsTable = 0
endif

# Final selection: loaded matching Sounds for immediate audition/workflow.
# If loading is disabled or nothing loaded, leave the Results Table selected.
if loaded_count > 0
    selectObject: loaded_ids#[1]
    for i from 2 to loaded_count
        plusObject: loaded_ids#[i]
    endfor
elsif create_results_table
    selectObject: resultsTable
endif

appendInfoLine: ""
appendInfoLine: "=== COMPLETE ==="
if loaded_count > 0
    appendInfoLine: "Top matching Sounds are selected in the Objects window."
elsif create_results_table
    appendInfoLine: "Results Table is selected in the Objects window."
endif
