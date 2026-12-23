# ============================================================
# Praat AudioTools - Room_Acoustic_Analyzer.praat
# Author: Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Email: shai.cohen@biu.ac.il
# Version: 1.2 (2026)
# License: MIT License
# Repository: https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Measures a physical space with an exponential sine sweep. The script
#   generates and plays the sweep, imports the recording made in Audacity,
#   finds and aligns the sweep, recovers the impulse response by regularized
#   deconvolution, and characterizes the response in time and frequency.
#   Entirely native Praat: no Python, no subprocess, no temporary files.
#
# Workflow:
#   Play -> Load -> Run -> View      (Save is optional)
#   Run draws the dashboard in the Picture window as soon as the essential
#   results exist, completes it, and opens the results window. Every table
#   opens in a native Table window from there.
#
# Output objects:
#   Room_Reference_Sweep, Room_Recording_Original, Room_Recording_Aligned,
#   Room_IR (t = 0 at the direct arrival), Room_IR_Normalized,
#   Room_Transfer_Function (Spectrum), Room_Frequency_Response,
#   Room_Response_Peaks, Room_Energy_Decay, Room_Reverberation_Times,
#   Room_Energy_Time_Curve, Room_Early_Reflections, Room_Acoustic_Metrics,
#   Room_Spectral_Decay (_Low, _Broad), Room_Resonances,
#   Room_Theoretical_Modes, Room_Findings, Room_Processing_Times
#
# Relation to IR Analysis:
#   Decay analysis (Lundeby truncation, Chu compensation, Schroeder EDC,
#   EDT/T20/T30 regression, clarity, band self-decay and leakage checks) is
#   the IR Analysis implementation, adapted to deconvolved responses.
#   Preparation, sculpting and convolution stay in IR Analysis: press
#   "Use IR" in the results window and run IR Analysis on the selection.
#
# Method notes:
#   sweep          x(t) = exp(k(t-T)/2) sin(2 pi f0/k (exp(kt)-1)).
#                  The +3 dB/oct envelope cancels the -3 dB/oct of an
#                  exponential sweep, so |X(f)|^2 is flat inside the band and
#                  no pink compensation belongs in the inverse filter.
#   deconvolution  H = Y X* / (|X|^2 + lambda(f)), zero-padded so that
#                  circular equals linear convolution.
#   lambda(f)      a fixed ratio below the median in-band |X|^2, rising to
#                  0 dB re that level outside the reliable band.
#   t = 0          ISO 3382-1 start point: first sample above -20 dB re peak.
#   octave bands   Praat zero-phase Hann band filters. NOT IEC 61260.
#
#   The result describes loudspeaker -> room -> microphone -> recorder for
#   ONE source and ONE microphone position. Nothing here is calibrated SPL
#   and no conformance with ISO 3382 is claimed.
#
# Batch use (pause windows need the Praat GUI):
#   environment variable RAA_MODE = selftest   runs the numerical self-tests
#   environment variable RAA_MODE = batch      analyses RAA_RECORDING with the
#       default sweep, or with RAA_SWEEP = "f0 f1 T fade rate level", and
#       writes all results to RAA_OUT if that is set. RAA_CHANNEL = 1, 2 or
#       3 (all, independently); RAA_ROOM = "length width height" in metres;
#       RAA_PROFILE = 1 Quick, 2 Full, 3 Advanced; RAA_DRIFT = 1 and
#       RAA_THIRD = 1 switch on the two Advanced options
#
# Citation:
#   Cohen, S. (2025). Praat AudioTools.
#   https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Changelog v1.2 (2026):
#   - Dashboard: drawn once the essential results exist, then completed.
#     Impulse response, reflections, response, decay, bands, spectral decay,
#     key figures and principal findings on one page.
#   - interpretResults: observations, interpretations, limitations and next
#     measurements, each with its evidence, in Room_Findings.
#   - Results window: one list of views, one list of tables; tables open in
#     a native Table window. Display settings moved behind Options.
#   - Curves are drawn as one Sound each. Every Picture command raises the
#     Picture window, and a view used to need up to 6800 of them.
#   - Faster zero padding, inverse filter, band filters and medians.
#   - The free clock-drift check uses sections above 1.5 kHz only. Low
#     sections made it report drift in reverberant rooms that had none.
#   - Room_Processing_Times keeps the time of every stage.
#   - The self-tests left the interface; they run with RAA_MODE = selftest.
#
# Changelog v1.1 (2026):
#   - Speed. Block energies, levels, smoothing, decay curves, fractional
#     octaves and resonance regressions are native Matrix operations instead
#     of one command per value; sweep verification uses one correlation
#     instead of twenty; the FFT is half as long; inverse filter and filter
#     self-decay are kept between recordings.
#   - Profiles Quick, Full (default), Advanced. Secondary results of a Quick
#     run are calculated when their view is opened, then kept.
#   - Exhaustive clock-drift search is off by default, bounded, and part of
#     the Advanced profile. Load reports a rough value from section timing.
#   - Progress lines with elapsed time.
# ============================================================

@initializeSession
raaMode$ = environment$ ("RAA_MODE")
if raaMode$ = "selftest"
    interactive = 0
    @runSelfTests
elsif raaMode$ = "batch"
    interactive = 0
    @runBatch
else
    @displayMainMenu
endif

# ==========================================================================
#  1.  session state
# ==========================================================================
procedure initializeSession
    interactive = 1
    @setDefaults
    maxCh = 16
    refId = 0
    recId = 0
    recWorkId = 0
    refLoId = 0
    refSpId = 0
    kernId = 0
    corrId = 0
    blkId = 0
    diagId = 0
    modeTabId = 0
    sys_key$ = ""
    sdN = 0
    effThird = 0
    effDrift = 0
    run_profile = 0
    clk = 0
    clkLap = 0
    tmN = 0
    tmOp$ = ""
    tmTabId = 0
    tFirst = undefined
    tRun = undefined
    fiId# = zero# (maxCh)
    # 1 = draw during Run without a user (timing runs)
    drawEarly = 0
    cvDash = 0
    rcKey$ = ""
    # AudioTools standard canvas: 8 inches wide, panels from 0.6 to 7.7
    cvW = 8
    profName$ [1] = "Quick"
    profName$ [2] = "Full"
    profName$ [3] = "Advanced"
    dv_key = 0
    alignedId# = zero# (maxCh)
    irFullId# = zero# (maxCh)
    irId# = zero# (maxCh)
    irnId# = zero# (maxCh)
    tfId# = zero# (maxCh)
    frId# = zero# (maxCh)
    pkId# = zero# (maxCh)
    edcId# = zero# (maxCh)
    edcMat# = zero# (maxCh)
    rtId# = zero# (maxCh)
    etcId# = zero# (maxCh)
    rfId# = zero# (maxCh)
    mtId# = zero# (maxCh)
    sdId# = zero# (maxCh)
    sdLowId# = zero# (maxCh)
    sdBroadId# = zero# (maxCh)
    rsId# = zero# (maxCh)
    chNum# = zero# (maxCh)
    qLevel# = zero# (maxCh)
    nCh = 0
    recName$ = ""
    st_rec = 0
    st_align = 0
    al_fatal = 0
    @staleFrom: "ir"
    st_done = 0
    irBad = 0
    v_view = 1
    v_table = 1
    v_ch = 1
    v_smooth = 2
    v_reflWin = 1
    v_decay = 1
    lastOutDir$ = ""
endproc

procedure setDefaults
    a_profile = 2
    # sweep
    s_f0 = 53
    s_f1 = 20000
    s_T = 10
    s_fade = 0.05
    s_fs = 48000
    s_lev = -12
    s_post = 4
    # measurement
    a_channel = 1
    a_pre = 1
    a_tail = 4
    a_manual = 0
    a_manualOnset = 0
    a_drift = 0
    # deconvolution
    a_regDb = -60
    a_fLo = 0
    a_fHi = 0
    a_trans = 0.333
    # decay
    a_noise = 1
    a_margin = 10
    a_r2 = 0.95
    a_third = 0
    adv_blockMs = 1.0
    # reflections
    r_min = -20
    r_sep = 1
    r_smooth = 0.2
    r_prom = 9
    # spectral decay
    d_fLo = 50
    d_fHi = 2000
    d_tMax = 1000
    d_dyn = 50
    d_winMs = 0
    # frequency-response display
    v_frLo = 20
    v_frHi = 20000
    # geometry
    g_L = 0
    g_W = 0
    g_H = 0
    g_temp = 20
    g_fMax = 200
    g_tol = 3
endproc

# A change invalidates only what depends on it.
procedure staleFrom: .stage$
    if .stage$ = "ir"
        dIr = 1
        dDecay = 1
        dFr = 1
        dRefl = 1
        dBand = 1
        dSpec = 1
        dLow = 1
        dBroad = 1
        dRes = 1
        dModes = 1
    elsif .stage$ = "decay"
        # truncation feeds the response window and the resonance limits
        dDecay = 1
        dBand = 1
        dFr = 1
        dRes = 1
        dModes = 1
    elsif .stage$ = "bands"
        dBand = 1
        dRes = 1
        dModes = 1
    elsif .stage$ = "refl"
        dRefl = 1
    elsif .stage$ = "spec"
        dSpec = 1
        dLow = 1
        dBroad = 1
    elsif .stage$ = "modes"
        dModes = 1
    endif
    st_done = 0
endproc

# ==========================================================================
#  2.  main window
# ==========================================================================
procedure displayMainMenu
    running = 1
    # Praat resolves the button width from the button COUNT, so with seven
    # buttons only short labels are readable: Load = import, Save = export.
    while running = 1
        @sessionCheck
        @statusText
        nextBtn = 2
        if st_done = 1 and a_profile <= run_profile
            nextBtn = 5
        elsif st_align = 1
            nextBtn = 4
        elsif refId <> 0
            nextBtn = 3
        endif
        beginPause: "ROOM ACOUSTIC ANALYZER"
            positive: "Start_frequency_Hz", string$ (s_f0)
            positive: "End_frequency_Hz", string$ (s_f1)
            positive: "Sweep_duration_s", string$ (s_T)
            positive: "Fade_out_duration_s", string$ (s_fade)
            positive: "Sampling_rate_Hz", string$ (s_fs)
            real: "Playback_peak_level_dBFS", string$ (s_lev)
            positive: "Expected_post_sweep_recording_s", string$ (s_post)
            optionmenu: "Analysis_profile", a_profile
                option: "Quick"
                option: "Full: bands, decay maps, resonances"
                option: "Advanced: with options from Setup"
            comment: "Reference sweep:   " + stRef$
            comment: "Recording:   " + stRec$
            comment: "Alignment:   " + stAli$
            comment: "Measurement quality:   " + stQua$
            comment: "Acoustic analysis:   " + stAna$
            comment: "Play sweep > Load recording > Run > View.   Save = optional export"
        clicked = endPause: "Exit", "Play", "Load", "Run", "View", "Setup", "Save", nextBtn, 1
        if clicked = 1
            running = 0
        else
            @applySweepFields
            if sweepOk = 1
                if clicked = 2
                    @playReferenceSweep
                elsif clicked = 3
                    @importDialog
                elsif clicked = 4
                    @runAnalysis
                    if st_done = 1
                        @displayResultsMenu
                    endif
                elsif clicked = 5
                    if st_done = 1
                        @displayResultsMenu
                    else
                        @notify: "There are no current results. Load a recording and press Run."
                    endif
                elsif clicked = 6
                    @setupMenu
                elsif clicked = 7
                    @displayExportMenu
                endif
            endif
        endif
    endwhile
    @cleanupSession
endproc

procedure statusText
    stRef$ = "Not generated"
    if refId <> 0
        stRef$ = "Ready"
    endif
    stRec$ = "Not imported"
    if st_rec = 1
        stRec$ = "Imported  (" + left$ (recName$, 40) + ")"
    endif
    stAli$ = "Pending"
    stQua$ = "Pending"
    if st_align = 1
        stAli$ = al_status$ + "  (" + fixed$ (al_conf, 0) + " dB)"
    endif
    stAna$ = "Not performed"
    if al_fatal = 1 and st_align = 1
        stQua$ = "Invalid"
    elsif st_done = 1
        stAna$ = "Complete, " + profName$ [run_profile]
        if run_profile < 2
            stAna$ = stAna$ + ".  Other views are calculated when opened."
        endif
        if tFirst <> undefined and tRun <> undefined
            stAna$ = stAna$ + "  (overview after " + fixed$ (tFirst, 1) + " s, all " + fixed$ (tRun, 1) + " s)"
        endif
        .worst = 0
        for .c to nCh
            if qLevel# [.c] > .worst
                .worst = qLevel# [.c]
            endif
        endfor
        if .worst = 0
            stQua$ = "Valid"
        elsif .worst = 1
            stQua$ = "Valid with limitations"
        else
            stQua$ = "Invalid"
        endif
    endif
endproc

# Validates the seven fields; a change drops the recording association.
procedure applySweepFields
    sweepOk = 1
    a_profile = analysis_profile
    @applyProfile
    .chg = 0
    if start_frequency_Hz <> s_f0 or end_frequency_Hz <> s_f1 or sweep_duration_s <> s_T
        .chg = 1
    endif
    if fade_out_duration_s <> s_fade or sampling_rate_Hz <> s_fs or playback_peak_level_dBFS <> s_lev
        .chg = 1
    endif
    s_post = expected_post_sweep_recording_s
    if .chg = 1
        @validateSweepParameters: start_frequency_Hz, end_frequency_Hz, sweep_duration_s, fade_out_duration_s, sampling_rate_Hz, playback_peak_level_dBFS
        if vsp_msg$ <> ""
            sweepOk = 0
            @notify: vsp_msg$
        else
            .had = st_rec
            s_f0 = start_frequency_Hz
            s_f1 = end_frequency_Hz
            s_T = sweep_duration_s
            s_fade = fade_out_duration_s
            s_fs = sampling_rate_Hz
            s_lev = playback_peak_level_dBFS
            @invalidateSweep
            if .had = 1
                @notify: "The sweep changed, so the recording no longer matches it. Load a recording of the new sweep."
            endif
        endif
    endif
endproc

procedure validateSweepParameters: .f0, .f1, .tt, .fade, .fs, .lev
    vsp_msg$ = ""
    if .f0 <= 0
        vsp_msg$ = "Start frequency must be greater than zero."
    elsif .f1 <= .f0
        vsp_msg$ = "End frequency must be greater than start frequency."
    elsif .fs < 8000 or .fs > 192000
        vsp_msg$ = "Sampling rate must be between 8000 and 192000 Hz."
    elsif .f1 >= .fs / 2
        vsp_msg$ = "End frequency must be below half the sampling rate (" + fixed$ (.fs / 2, 0) + " Hz)."
    elsif .f1 / .f0 < 4
        vsp_msg$ = "The sweep must span at least two octaves."
    elsif .tt < 1 or .tt > 60
        vsp_msg$ = "Sweep duration must be between 1 and 60 s."
    elsif .fade <= 0 or .fade > .tt / 4
        vsp_msg$ = "Fade-out must be positive and at most a quarter of the sweep."
    elsif .lev > 0
        vsp_msg$ = "Playback level must be 0 dBFS or lower; anything above clips."
    elsif .lev < -60
        vsp_msg$ = "Playback level below -60 dBFS is too quiet to measure with."
    endif
endproc

procedure invalidateSweep
    @dropObj: refId
    refId = 0
    @dropObj: refLoId
    refLoId = 0
    @dropObj: refSpId
    refSpId = 0
    @dropObj: kernId
    kernId = 0
    sys_key$ = ""
    @dropResults
    @dropRecording
endproc

procedure dropRecording
    @dropObj: recId
    recId = 0
    @dropObj: recWorkId
    recWorkId = 0
    st_rec = 0
    st_align = 0
    al_fatal = 0
    recName$ = ""
endproc

# Removes this session's derived objects only, always by ID.
procedure dropResults
    for .c to maxCh
        @dropObj: alignedId# [.c]
        @dropObj: irFullId# [.c]
        @dropObj: irId# [.c]
        @dropObj: irnId# [.c]
        @dropObj: tfId# [.c]
        @dropObj: frId# [.c]
        @dropObj: pkId# [.c]
        @dropObj: edcId# [.c]
        @dropObj: edcMat# [.c]
        @dropObj: rtId# [.c]
        @dropObj: etcId# [.c]
        @dropObj: rfId# [.c]
        @dropObj: mtId# [.c]
        @dropObj: sdId# [.c]
        @dropObj: sdLowId# [.c]
        @dropObj: sdBroadId# [.c]
        @dropObj: rsId# [.c]
        @dropObj: fiId# [.c]
    endfor
    @dropObj: tmTabId
    tmTabId = 0
    @dropObj: modeTabId
    modeTabId = 0
    @dropObj: diagId
    diagId = 0
    @forgetResults
endproc

procedure forgetResults
    alignedId# = zero# (maxCh)
    irFullId# = zero# (maxCh)
    irId# = zero# (maxCh)
    irnId# = zero# (maxCh)
    tfId# = zero# (maxCh)
    frId# = zero# (maxCh)
    pkId# = zero# (maxCh)
    edcId# = zero# (maxCh)
    edcMat# = zero# (maxCh)
    rtId# = zero# (maxCh)
    etcId# = zero# (maxCh)
    rfId# = zero# (maxCh)
    mtId# = zero# (maxCh)
    sdId# = zero# (maxCh)
    sdLowId# = zero# (maxCh)
    sdBroadId# = zero# (maxCh)
    rsId# = zero# (maxCh)
    fiId# = zero# (maxCh)
    qLevel# = zero# (maxCh)
    nCh = 0
    st_align = 0
    @staleFrom: "ir"
endproc

procedure objExists: .id
    objExists = 0
    if .id > 0
        nocheck selectObject: .id
        if numberOfSelected () = 1
            objExists = 1
        endif
    endif
endproc

procedure dropObj: .id
    @objExists: .id
    if objExists = 1
        removeObject: .id
    endif
endproc

# The Objects window stays live while a pause window is open, so the user
# can delete anything. One snapshot of the list answers for all objects.
procedure sessionCheck
    select all
    .all# = selected# ()
    scMiss = 0
    @lost: .all#, { refId }
    if lost = 1
        refId = 0
    endif
    @lost: .all#, { refSpId, kernId }
    if lost = 1
        @dropObj: refSpId
        refSpId = 0
        @dropObj: kernId
        kernId = 0
        sys_key$ = ""
    endif
    @lost: .all#, { refLoId }
    if lost = 1
        refLoId = 0
    endif
    @lost: .all#, { recId }
    if lost = 1
        recId = 0
        st_rec = 0
    endif
    if st_align = 1
        for .c to nCh
            @lost: .all#, { alignedId# [.c] }
            if lost = 1
                st_align = 0
            endif
        endfor
        if st_align = 0
            @staleFrom: "ir"
        endif
    endif
    if st_done = 1
        .bad = 0
        for .c to nCh
            @lost: .all#, { irFullId# [.c], irId# [.c], irnId# [.c], tfId# [.c], frId# [.c], pkId# [.c], edcId# [.c], edcMat# [.c], rtId# [.c], etcId# [.c], rfId# [.c], mtId# [.c], sdId# [.c], sdLowId# [.c], sdBroadId# [.c], rsId# [.c] }
            if lost = 1
                .bad = 1
            endif
        endfor
        if .bad = 1
            @staleFrom: "ir"
        endif
    endif
    @lost: .all#, { modeTabId }
    if lost = 1
        modeTabId = 0
        @staleFrom: "modes"
    endif
    for .c to maxCh
        if fiId# [.c] > 0
            @lost: .all#, { fiId# [.c] }
            if lost = 1
                fiId# [.c] = 0
            endif
        endif
    endfor
    @lost: .all#, { tmTabId }
    if lost = 1
        tmTabId = 0
    endif
    @lost: .all#, { diagId }
    if lost = 1
        diagId = 0
    endif
    selectObject ()
endproc

# 1 if an object that should exist (ID above 0) is not in the list
procedure lost: .all#, .ids#
    lost = 0
    for .k to size (.ids#)
        if .ids# [.k] > 0
            .f = 0
            .i = size (.all#)
            while .i > 0 and .f = 0
                if .all# [.i] = .ids# [.k]
                    .f = 1
                endif
                .i = .i - 1
            endwhile
            if .f = 0
                lost = 1
            endif
        endif
    endfor
endproc

procedure notify: .t$
    if interactive = 1
        beginPause: "Room Acoustic Analyzer"
            # long messages are broken at spaces; a pause window does not wrap
            .r$ = .t$
            while length (.r$) > 84
                .p = rindex (left$ (.r$, 84), " ")
                if .p < 20
                    .p = 84
                endif
                comment: left$ (.r$, .p)
                .r$ = mid$ (.r$, .p + 1, length (.r$) - .p)
            endwhile
            comment: .r$
        .c = endPause: "OK", 1, 1
    else
        appendInfoLine: "NOTE: ", .t$
    endif
endproc

# Exit keeps every named result and removes internal helpers only.
procedure cleanupSession
    @dropObj: refLoId
    @dropObj: refSpId
    @dropObj: kernId
    @dropObj: recWorkId
    @dropObj: corrId
    @freeBlocks
    for .c to maxCh
        @dropObj: irFullId# [.c]
        @dropObj: edcMat# [.c]
    endfor
    corrId = 0
    refLoId = 0
    refSpId = 0
    kernId = 0
    recWorkId = 0
    if irId# [1] <> 0
        nocheck selectObject: irId# [1]
    endif
endproc

# ==========================================================================
#  3.  small helpers
# ==========================================================================
procedure niceStep: .span, .target
    ns_v = 1
    if .span > 0 and .target > 0
        .raw = .span / .target
        .ex = floor (log10 (.raw))
        .m = .raw / 10 ^ .ex
        if .m < 1.5
            .m = 1
        elsif .m < 3.5
            .m = 2
        elsif .m < 7.5
            .m = 5
        else
            .m = 10
        endif
        ns_v = .m * 10 ^ .ex
    endif
endproc

procedure fmt: .v, .d
    if .v = undefined
        fmt$ = "N/A"
    else
        .r = round (.v * 10 ^ .d) / 10 ^ .d
        fmt$ = fixed$ (.r, .d)
        # fixed$ ignores the requested precision for zero
        if .r = 0
            fmt$ = "0"
            if .d > 0
                fmt$ = "0."
                for .z to .d
                    fmt$ = fmt$ + "0"
                endfor
            endif
        endif
    endif
endproc

procedure pad: .s$, .w
    pad$ = .s$
    while length (pad$) < .w
        pad$ = " " + pad$
    endwhile
endproc

procedure padR: .s$, .w
    padR$ = .s$
    while length (padR$) < .w
        padR$ = padR$ + " "
    endwhile
endproc

procedure nm: .base$
    nm$ = .base$
    if nCh > 1
        nm$ = .base$ + "_ch" + string$ (chNum# [ch])
    endif
endproc

procedure freqLabel: .f
    if .f >= 1000
        .k = .f / 1000
        if abs (.k - round (.k)) < 0.001
            freqLabel$ = fixed$ (.k, 0) + "k"
        else
            freqLabel$ = fixed$ (.k, 1) + "k"
        endif
    elsif abs (.f - round (.f)) < 0.001
        freqLabel$ = fixed$ (.f, 0)
    else
        freqLabel$ = fixed$ (.f, 1)
    endif
endproc

# Metrics live in a Table, so every view and export reads one source.
procedure putM: .key$, .v, .u$, .d, .status$
    selectObject: mtId# [ch]
    .r = Search column: "metric", .key$
    if .r = 0
        Append row
        .r = Get number of rows
        Set string value: .r, "metric", .key$
    endif
    if .v = undefined or .status$ = "invalid"
        Set string value: .r, "value", "N/A"
    else
        @fmt: .v, .d
        Set string value: .r, "value", fmt$
    endif
    Set string value: .r, "unit", .u$
    Set string value: .r, "status", .status$
    @describe: .key$
    Set string value: .r, "description", describe$
endproc

# what a metric means, for the Table window
procedure describe: .key$
    describe$ = ""
    .k$# = { "peak_to_noise", "noise_floor_re_peak", "truncation_time", "EDT", "T20", "T30", "EDT_r2", "T20_r2", "T30_r2", "curvature", "C50", "C80", "D50", "Ts", "energy_0_5ms", "energy_5_50ms", "energy_50_80ms", "energy_after_80ms", "peak_amplitude", "direct_peak_after_start", "T_mid", "reliable_from", "reliable_to", "2nd_harmonic_re_direct", "3rd_harmonic_re_direct" }
    .d$# = { "decay range available above the noise", "noise level in the response", "where the decay meets the noise", "early decay time, 0 to -10 dB, scaled to 60 dB", "decay time from -5 to -25 dB, scaled to 60 dB", "decay time from -5 to -35 dB, scaled to 60 dB", "fit quality of EDT", "fit quality of T20", "fit quality of T30", "T30 / T20 - 1; above 10 percent the decay is bent", "early (50 ms) to late energy", "early (80 ms) to late energy", "share of the energy in the first 50 ms", "centre of gravity of the energy", "direct sound and its first 5 ms", "energy from 5 to 50 ms", "energy from 50 to 80 ms", "energy later than 80 ms", "largest sample of Room_IR", "strongest direct sample after t = 0", "mid-frequency decay time", "lower limit of the reliable range", "upper limit of the reliable range", "second-harmonic distortion of the chain", "third-harmonic distortion of the chain" }
    for .i to size (.k$#)
        if .k$# [.i] = .key$
            describe$ = .d$# [.i]
        endif
    endfor
endproc

procedure getM: .key$
    gm = undefined
    gm$ = "N/A"
    .r = 0
    if mtId# [ch] <> 0
        selectObject: mtId# [ch]
        .r = Search column: "metric", .key$
    endif
    if .r > 0
        gm = Get value: .r, "value"
        gm$ = Get value: .r, "value"
    endif
endproc

procedure setCell: .row, .col$, .v, .d, .ok
    if .ok = 1 and .v <> undefined
        @fmt: .v, .d
        Set string value: .row, .col$, fmt$
    else
        Set string value: .row, .col$, "N/A"
    endif
endproc

procedure column: .id, .col$
    selectObject: .id
    .n = Get number of rows
    column# = zero# (max (.n, 1))
    for .i to .n
        .v = Get value: .i, .col$
        column# [.i] = .v
    endfor
endproc

procedure addIssue: .level, .t$
    nIss = nIss + 1
    iss$ [ch, nIss] = .t$
    issLev [ch, nIss] = .level
    issN [ch] = nIss
    if .level > qLevel# [ch]
        qLevel# [ch] = .level
    endif
endproc

# ==========================================================================
#  4.  reference sweep
# ==========================================================================
procedure generateReferenceSweep
    lnRange = ln (s_f1 / s_f0)
    multFact = lnRange / s_T
    refId = Create Sound from formula: "Room_Reference_Sweep", 1, 0, s_T, s_fs,
    ... "exp (multFact * 0.5 * (x - s_T)) * sin (2 * pi * s_f0 / multFact * (exp (multFact * x) - 1))" +
    ... " * if x > s_T - s_fade then 0.5 * (1 + cos (pi * (x - (s_T - s_fade)) / s_fade)) else 1 fi"
    # one gain for the whole sweep, so that the digital peak is the set level
    .hi = Get maximum: 0, 0, "None"
    .lo = Get minimum: 0, 0, "None"
    refGain = 10 ^ (s_lev / 20) / max (.hi, -.lo)
    Formula: "self * refGain"
endproc

procedure playReferenceSweep
    if refId = 0
        @generateReferenceSweep
    endif
    beginPause: "Play sweep"
        comment: "1.  Start recording in Audacity 2-3 seconds before you press Play sweep."
        comment: "2.  Keep recording for at least " + fixed$ (max (3, s_post), 0) + " seconds after the sweep ends."
        comment: "3.  Export the recording as an unprocessed WAV file."
        comment: "Turn off automatic gain, noise suppression, compression and EQ."
        comment: "Use a fixed recording gain that does not clip, and start at a moderate volume."
        comment: "The dBFS level is digital. It says nothing about loudness in the room."
        if s_f0 < 50
            comment: "Below 50 Hz the result depends on what the loudspeaker and microphone can do."
        endif
    .c = endPause: "Cancel", "Play sweep", 2, 1
    if .c = 2
        selectObject: refId
        Play
    endif
endproc

# ==========================================================================
#  5.  recording import
# ==========================================================================
procedure importDialog
    .path$ = chooseReadFile$: "Open the recorded sweep (WAV, AIFF, FLAC)"
    if .path$ <> ""
        .go = 1
        if st_done = 1
            beginPause: "Previous results"
                comment: "This session already holds analysed results."
                comment: "Keep = leave those objects in the list, renamed with the suffix _prev."
            .c = endPause: "Cancel", "Replace", "Keep", 2, 1
            if .c = 1
                .go = 0
            elsif .c = 3
                @keepPrevious
            endif
        endif
        if .go = 1
            @importRecording: .path$
        endif
    endif
endproc

procedure keepPrevious
    for .c to nCh
        .ids# = { alignedId# [.c], irId# [.c], irnId# [.c], tfId# [.c], frId# [.c], pkId# [.c], edcId# [.c], rtId# [.c], etcId# [.c], rfId# [.c], mtId# [.c], sdId# [.c], sdLowId# [.c], sdBroadId# [.c], rsId# [.c], fiId# [.c] }
        for .k to size (.ids#)
            @objExists: .ids# [.k]
            if objExists = 1
                .full$ = selected$ ()
                .short$ = mid$ (.full$, index (.full$, " ") + 1, length (.full$) - index (.full$, " "))
                Rename: .short$ + "_prev"
            endif
        endfor
        @dropObj: irFullId# [.c]
        @dropObj: edcMat# [.c]
    endfor
    @objExists: recId
    if objExists = 1
        Rename: "Room_Recording_Original_prev"
    endif
    recId = 0
    @forgetResults
endproc

procedure importRecording: .path$
    # empty the selection first: if reading fails, whatever was selected
    # before (the reference sweep, say) must not pass for the recording
    nocheck selectObject: -1
    nocheck Read from file: .path$
    .ok = 0
    if numberOfSelected () = 1
        if numberOfSelected ("Sound") = 1
            .ok = 1
        endif
    endif
    if .ok = 0
        @notify: "Praat could not read a Sound from that file. Use an uncompressed WAV or AIFF export."
    else
        .new = selected ("Sound")
        @adoptRecording: .new, replace_regex$ (.path$, ".*[/\\]", "", 1)
    endif
endproc

# Takes ownership of a Sound as the recording and aligns it.
procedure adoptRecording: .new, .name$
    @dropResults
    @dropRecording
    recId = .new
    recName$ = .name$
    selectObject: recId
    Rename: "Room_Recording_Original"
    st_rec = 1
    if refId = 0
        @generateReferenceSweep
    endif
    @inspectRecording
    @selectMeasurementChannel
    @processRecording
endproc

procedure inspectRecording
    selectObject: recId
    rec_fs = Get sampling frequency
    rec_dur = Get total duration
    rec_nch = Get number of channels
endproc

procedure selectMeasurementChannel
    .pick = a_channel
    if rec_nch > 1 and interactive = 1
        channel_to_analyse = a_channel
        beginPause: "Recording has " + string$ (rec_nch) + " channels"
            comment: "Channels are never averaged: a sum of microphones cancels energy."
            optionmenu: "Channel_to_analyse", a_channel
                option: "Channel 1"
                option: "Channel 2"
                option: "All channels, independently"
        .c = endPause: "Continue", 1, 1
        .pick = channel_to_analyse
        a_channel = .pick
    endif
    if rec_nch = 1
        nCh = 1
        chNum# [1] = 1
    elsif .pick = 3
        nCh = min (rec_nch, maxCh)
        for .c to nCh
            chNum# [.c] = .c
        endfor
    else
        nCh = 1
        chNum# [1] = .pick
    endif
endproc

# resample -> detect -> verify -> drift -> trim. Works on derived objects.
procedure processRecording
    writeInfoLine: "ROOM ACOUSTIC ANALYZER"
    tmN = 0
    @progStart: "Load"
    @prog: "reading " + recName$ + ", " + fixed$ (rec_dur, 1) + " s"
    @dropObj: recWorkId
    al_notes = 0
    al_resampled = 0
    selectObject: recId
    if rec_fs <> s_fs
        @prog: "resampling " + string$ (rec_fs) + " Hz to " + string$ (s_fs) + " Hz"
        recWorkId = Resample: s_fs, 50
        al_resampled = 1
    else
        recWorkId = Copy: "raaWork"
    endif
    Rename: "raaWork"
    Shift times to: "start time", 0
    @prog: "looking for the sweep"
    @lap: "resampling and copying"
    @detectSweep
    @lap: "sweep detection"
    @prog: "checking the sweep in ten sections"
    @verifySweep
    @lap: "sweep verification"
    if effDrift = 1
        @prog: "clock drift: exhaustive search"
    endif
    @estimateClockDrift
    @lap: "clock drift"
    @prog: "trimming"
    @alignAndTrim
    @alignmentVerdict
    @lap: "trimming and clipping check"
    st_align = 1
    @staleFrom: "ir"
    @importReport
endproc

# --------------------------------------------------------------------------
#  Detection. The sweep has constant energy per Hz, so its plain matched
#  filter already IS a band-limited impulse-response estimate. But constant
#  energy per Hz puts half of all energy in the top octave, where a room
#  recording is weakest. Correlating at 12 kHz removes that dominance.
#  Confidence is peak over background RMS of the correlation, because the
#  textbook normalized coefficient falls with reverberation, not reliability.
# --------------------------------------------------------------------------
procedure detectSweep
    det_fs = s_fs
    if s_fs >= 24000 and s_f0 * 16 < 6000 and s_f1 > 3000
        det_fs = 12000
    endif
    if refLoId = 0
        selectObject: refId
        if det_fs <> s_fs
            refLoId = Resample: det_fs, 50
        else
            refLoId = Copy: "raaRefLo"
        endif
        Rename: "raaRefLo"
    endif
    .best = -1e30
    al_detCh = 1
    for .c to nCh
        @extractRecChannel: chNum# [.c]
        .full = exCh
        if det_fs <> s_fs
            .lo = Resample: det_fs, 50
        else
            .lo = Copy: "raaLo"
        endif
        @matchPeak: refLoId, .lo
        if mp_conf > .best
            .best = mp_conf
            al_detCh = .c
            al_onset = mp_t
            al_conf = mp_conf
        endif
        if .c = al_detCh and mp_conf >= 35
            # far too clear for the reversed sweep to be the better match
            al_confRev = 0
        elsif .c = al_detCh
            # time-reversed reference: a sweep played or stored backwards
            selectObject: refLoId
            .rev = Copy: "raaRev"
            Reverse
            @matchPeak: .rev, .lo
            al_confRev = mp_conf
            removeObject: .rev
        endif
        removeObject: .full, .lo
    endfor
    if a_manual = 1
        al_onset = a_manualOnset
    endif
    al_detected = 0
    al_median = undefined
    if al_conf >= 20
        al_detected = 1
    endif
    al_reversed = 0
    if al_confRev > al_conf + 6 and al_confRev >= 20
        al_reversed = 1
    endif
endproc

procedure extractRecChannel: .n
    selectObject: recWorkId
    if rec_nch > 1
        exCh = Extract one channel: .n
    else
        exCh = Copy: "raaCh"
    endif
    Rename: "raaCh"
endproc

procedure matchPeak: .ref, .rec
    selectObject: .ref, .rec
    .c = Cross-correlate: "sum", "zero"
    .a = Get start time
    .b = Get end time
    .tp = Get time of maximum: 0, 0, "None"
    .hi = Get maximum: 0, 0, "None"
    .tn = Get time of minimum: 0, 0, "None"
    .lo = Get minimum: 0, 0, "None"
    mp_t = .tp
    .pk = .hi
    if -.lo > .hi
        mp_t = .tn
        .pk = -.lo
    endif
    # background: everything except 0.1 s before to 2 s after the peak
    .e = 0
    .d = 0
    if mp_t - 0.1 > .a + 0.2
        .r = Get energy: .a, mp_t - 0.1
        .e = .e + .r
        .d = .d + mp_t - 0.1 - .a
    endif
    if mp_t + 2 < .b - 0.2
        .r = Get energy: mp_t + 2, .b
        .e = .e + .r
        .d = .d + .b - mp_t - 2
    endif
    mp_conf = 0
    if .pk > 0
        if .d > 0 and .e > 0
            mp_conf = 20 * log10 (.pk / sqrt (.e / .d))
        else
            mp_conf = 100
        endif
    endif
    removeObject: .c
endproc

# squared analytic envelope of the selected Sound, same length and domain
procedure envelope2: .id
    selectObject: .id
    env_n = Get number of samples
    .xmin = Get start time
    .xmax = Get end time
    .dx = Get sampling period
    .sp = To Spectrum: "yes"
    .hs = Copy: "raaHs"
    # DC and Nyquist have no Hilbert transform. Leaving an imaginary part at
    # Nyquist would also make To Sound assume an odd length (131073 samples
    # instead of 131072) and take seconds.
    Formula: "if col = 1 or col = ncol then 0 else if row = 1 then object [envelope2.sp, 2, col] else -object [envelope2.sp, 1, col] fi fi"
    .hb = To Sound
    env2 = Create Sound from formula: "raaEnv", 1, .xmin, .xmax, 1 / .dx, "0"
    Formula: "object [envelope2.id, 1, col] ^ 2 + object [envelope2.hb, 1, col] ^ 2"
    removeObject: .sp, .hs, .hb
endproc

# --------------------------------------------------------------------------
#  Verification. Ten equal-time sections of the sweep (each about one octave
#  by default) must agree on one lag; another duration or range spreads the
#  lags. The lag is that of the FIRST arrival in the section, not the
#  strongest: far from the source the strongest is a random reflection.
#
#  A sweep section IS a frequency band, so one full correlation, windowed to
#  +-0.5 s and split into bands in the frequency domain, replaces ten
#  separate correlations. The correlation of a sweep with itself has zero
#  phase, so its bands are symmetric and need no lag calibration.
# --------------------------------------------------------------------------
procedure verifySweep
    sec_n = 10
    sec_f1# = zero# (sec_n)
    sec_f2# = zero# (sec_n)
    sec_tm# = zero# (sec_n)
    sec_lag# = zero# (sec_n)
    sec_conf# = zero# (sec_n)
    sec_state# = zero# (sec_n)
    @dropObj: corrId
    corrId = 0
    @extractRecChannel: chNum# [al_detCh]
    .full = exCh
    .dur = Get total duration
    .a = max (0, al_onset - 0.6)
    .b = min (.dur, al_onset + s_T + 0.6)
    if .b - .a > 0.3 * s_T
        .y = Extract part: .a, .b, "rectangular", 1, "yes"
        selectObject: refId, .y
        .c = Cross-correlate: "sum", "zero"
        .on = round (al_onset * s_fs) / s_fs
        # one common window; also the input of the drift search
        corrId = Extract part: .on - 0.5, .on + 0.5, "rectangular", 1, "yes"
        Rename: "raaCorr"
        removeObject: .y, .c
        @matchSections: .dur, .on
    endif
    removeObject: .full
    @judgeSections
endproc

# state: 0 = not in the recording, 1 = not detected, 2 = found, 3 = consistent
procedure matchSections: .dur, .on
    msK = ln (s_f1 / s_f0) / s_T
    .w = 0.5
    selectObject: corrId
    msS = To Spectrum: "yes"
    for .i to sec_n
        msTa = (.i - 1) * s_T / sec_n
        msTb = .i * s_T / sec_n
        msF1 = s_f0 * exp (msK * msTa)
        msF2 = s_f0 * exp (msK * msTb)
        sec_f1# [.i] = msF1
        sec_f2# [.i] = msF2
        sec_tm# [.i] = (msTa + msTb) / 2
        sec_state# [.i] = 0
        sec_conf# [.i] = 0
        sec_lag# [.i] = undefined
        .in = min (.dur, .on + msTb) - max (0, .on + msTa)
        if .in > 0.6 * (msTb - msTa)
            # Hann window over the section time = over log frequency.
            # Re and Im part of the analytic band signal, then |.|^2
            selectObject: msS
            .p = Copy: "raaBand"
            Formula: "if x <= msF1 or x >= msF2 then 0 else self * (0.5 - 0.5 * cos (2 * pi * (ln (x / s_f0) / msK - msTa) / (msTb - msTa))) fi"
            msP = .p
            .q = Copy: "raaBandH"
            Formula: "if x <= msF1 or x >= msF2 then 0 else if row = 1 then object [msP, 2, col] else -object [msP, 1, col] fi fi"
            selectObject: .q
            msH = To Sound
            selectObject: .p
            .e = To Sound
            Formula: "self ^ 2 + object [msH, 1, col] ^ 2"
            Shift times to: "start time", .on - .w
            removeObject: .p, .q, msH
            .z1 = .on - .w
            .z2 = .on + .w
            .t = Get time of maximum: .z1, .z2, "None"
            .pk = Get maximum: .z1, .z2, "None"
            .mean = Get mean: 0, .z1, .z2
            # expected maximum of pure noise over this many independent cells
            .cells = max (3, (msF2 - msF1) * 2 * .w)
            .need = 10 * log10 (ln (.cells) + 1) + 3
            if .mean > 0
                sec_conf# [.i] = 10 * log10 (.pk / .mean)
            endif
            # first arrival: first crossing of -10 dB re the section peak, but
            # clear of whatever precedes it; then the crest that follows
            .thr = 0.1 * .pk
            if .t - 0.3 > .z1
                .q = Get maximum: .z1, .t - 0.3, "None"
                if .q <> undefined
                    .thr = max (.thr, min (0.7 * .pk, 2 * .q))
                endif
            endif
            .s1 = Get sample number from time: max (.z1, .t - 0.3)
            .s1 = max (1, ceiling (.s1))
            .s2 = Get sample number from time: .t
            .s2 = floor (.s2)
            # bisection on "has the threshold been reached yet"
            .ta1 = Get time from sample number: .s1
            while .s2 - .s1 > 1
                .mid = floor ((.s1 + .s2) / 2)
                .tm = Get time from sample number: .mid
                .v = Get maximum: .ta1, .tm, "None"
                if .v >= .thr
                    .s2 = .mid
                else
                    .s1 = .mid
                endif
            endwhile
            .a = Get time from sample number: .s2
            .cell = max (0.0005, 1.5 / (msF2 - msF1))
            .t = Get time of maximum: .a, .a + .cell, "parabolic"
            sec_lag# [.i] = .t
            sec_state# [.i] = 1
            if sec_conf# [.i] >= .need
                sec_state# [.i] = 2
            endif
            removeObject: .e
        endif
    endfor
    removeObject: msS
endproc

procedure judgeSections
    .n = 0
    .tmp# = zero# (sec_n)
    for .i to sec_n
        if sec_state# [.i] >= 2
            .n = .n + 1
            .tmp# [.n] = sec_lag# [.i]
        endif
    endfor
    al_found = .n
    al_consistent = 0
    al_spread = undefined
    al_fSeenLo = undefined
    al_fSeenHi = undefined
    al_slopeAll = undefined
    if .n > 0
        .v# = zero# (.n)
        for .i to .n
            .v# [.i] = .tmp# [.i]
        endfor
        .v# = sort# (.v#)
        .med = .v# [ceiling (.n / 2)]
        al_spread = .v# [.n] - .v# [1]
        for .i to sec_n
            if sec_state# [.i] >= 2
                # low sections ring longer, so their lag may sit later
                .tol = 0.02
                if sec_f1# [.i] < 300
                    .tol = 0.06
                endif
                if abs (sec_lag# [.i] - .med) <= .tol
                    sec_state# [.i] = 3
                    al_consistent = al_consistent + 1
                    if al_fSeenLo = undefined
                        al_fSeenLo = sec_f1# [.i]
                    endif
                    al_fSeenHi = sec_f2# [.i]
                endif
            endif
        endfor
        @lagSlope: 0, 2
        al_slopeAll = ls_slope
        al_median = .med
    endif
endproc

# Theil-Sen line through section lags: robust to a section whose strongest
# arrival is a reflection.
procedure lagSlope: .fMin, .stateMin
    ls_slope = undefined
    ls_rms = undefined
    ls_n = 0
    ls_span = 0
    .t# = zero# (sec_n)
    .l# = zero# (sec_n)
    for .i to sec_n
        if sec_state# [.i] >= .stateMin and sec_f1# [.i] >= .fMin
            ls_n = ls_n + 1
            .t# [ls_n] = sec_tm# [.i]
            .l# [ls_n] = sec_lag# [.i]
        endif
    endfor
    if ls_n >= 3
        ls_span = .t# [ls_n] - .t# [1]
        .np = ls_n * (ls_n - 1) / 2
        .s# = zero# (.np)
        .m = 0
        for .i to ls_n - 1
            for .j from .i + 1 to ls_n
                .m = .m + 1
                .s# [.m] = (.l# [.j] - .l# [.i]) / (.t# [.j] - .t# [.i])
            endfor
        endfor
        .s# = sort# (.s#)
        if .np mod 2 = 1
            ls_slope = .s# [(.np + 1) / 2]
        else
            ls_slope = (.s# [.np / 2] + .s# [.np / 2 + 1]) / 2
        endif
        .r# = zero# (ls_n)
        for .i to ls_n
            .r# [.i] = .l# [.i] - ls_slope * .t# [.i]
        endfor
        .c = mean (.r#)
        .ss = 0
        for .i to ls_n
            .ss = .ss + (.r# [.i] - .c) ^ 2
        endfor
        ls_rms = sqrt (.ss / ls_n)
    endif
endproc

# --------------------------------------------------------------------------
#  Clock drift, two levels.
#
#  Standard: the slope of the ten section lags, which verification has
#  already produced. It costs nothing and is good to some tens of ppm.
#
#  Exhaustive (Advanced profile AND switched on in Setup): a recorder clock
#  off by e delays frequency f by e t(f), with t(f) = ln(f/f0)/k; the exact
#  phase is -2 pi f e t(f). Undoing that phase on a short window around the
#  direct sound and searching for the e with the highest envelope peak uses
#  the whole band coherently. Its contrast over the background of the search
#  range says whether there is a direct sound to focus at all; without one
#  the best e is random, so nothing is corrected. A loudspeaker whose delay
#  varies with frequency can imitate a few ppm.
# --------------------------------------------------------------------------
procedure estimateClockDrift
    al_drift = undefined
    al_driftRough = undefined
    al_driftSpread = undefined
    al_driftState$ = "not measurable"
    al_driftWarn = 0
    df_evals = 0
    if al_detected = 1 and al_consistent >= 5
        if a_manual = 0
            al_onset = al_median
        endif
        # Only sections well above the room modes: a narrow low section
        # places its arrival late by a fraction of a millisecond, which
        # looks exactly like a slow clock.
        @lagSlope: 1500, 3
        if ls_n >= 3 and ls_rms <> undefined
            al_driftRough = 1e6 * ls_slope
            # worst case of the line fit: scatter at both ends
            al_driftSpread = 1e6 * 2 * ls_rms / ls_span
            .sure = 0
            if abs (al_driftRough) > 2 * al_driftSpread
                .sure = 1
            endif
            if .sure = 1 and abs (al_driftRough) >= 100
                al_driftState$ = "about " + fixed$ (al_driftRough, 0) + " ppm from section timing, not corrected"
                al_driftWarn = 1
            elsif .sure = 1 and abs (al_driftRough) >= 20
                al_driftState$ = "roughly " + fixed$ (al_driftRough, 0) + " ppm from section timing, small"
            else
                @fmt: al_driftRough, 0
                .a$ = fmt$
                @fmt: al_driftSpread, 0
                al_driftState$ = "nothing clear from section timing (rough: " + .a$ + " +- " + fmt$ + " ppm)"
            endif
        else
            al_driftState$ = "not measurable from section timing"
        endif
        if effDrift = 1
            @exhaustiveDrift
        endif
    endif
    @dropObj: corrId
    corrId = 0
endproc

procedure exhaustiveDrift
    al_driftWarn = 0
    # without a trustworthy rough value the whole range has to be searched
    .near = undefined
    if al_driftRough <> undefined
        if al_driftSpread < 60 and abs (al_driftRough) < 600
            .near = al_driftRough
        endif
    endif
    @driftFocus: .near
    if df_ppm = undefined
        al_driftState$ = "not measurable"
    elsif df_contrast < 4
        al_driftState$ = "no estimate: direct sound not distinct enough"
    elsif df_atEdge = 1
        al_driftState$ = "beyond " + fixed$ (df_range, 0) + " ppm, not corrected"
        al_drift = df_ppm
        al_driftWarn = 1
    elsif abs (df_ppm) < 2 or df_gain < 0.3
        al_drift = df_ppm
        al_driftState$ = "not significant"
    else
        al_drift = df_ppm
        .ppm = df_ppm
        .e = .ppm * 1e-6
        @prog: "clock drift: applying " + fixed$ (.ppm, 1) + " ppm and checking it"
        selectObject: recWorkId
        .saved = Copy: "raaSaved"
        selectObject: recWorkId
        Override sampling frequency: s_fs * (1 + .e)
        .new = Resample: s_fs, 50
        Rename: "raaWork"
        Shift times to: "start time", 0
        removeObject: recWorkId
        recWorkId = .new
        .on0 = al_onset
        al_onset = al_onset / (1 + .e)
        @verifySweep
        @driftFocus: 0
        .ok = 0
        if df_ppm <> undefined
            if abs (df_ppm) < max (3, 0.1 * abs (.ppm))
                .ok = 1
            endif
        endif
        if .ok = 1
            removeObject: .saved
            @fmt: df_ppm, 1
            al_driftState$ = "corrected (residual " + fmt$ + " ppm)"
        else
            removeObject: recWorkId
            recWorkId = .saved
            selectObject: recWorkId
            Rename: "raaWork"
            al_onset = .on0
            @verifySweep
            al_driftState$ = "correction did not verify, not applied"
            al_driftWarn = 1
        endif
    endif
endproc

# Bounded: at most 61 coarse and 2 x 11 fine evaluations; about 40 when the
# section lags already say where to look. Each evaluation is one Formula
# pair and two inverse FFTs of 8192 points.
procedure driftFocus: .near
    df_ppm = undefined
    df_contrast = undefined
    df_gain = 0
    df_atEdge = 0
    df_range = undefined
    selectObject: corrId
    .on = al_onset
    .cut = Extract part: .on - 0.015, .on + 0.03, "Hanning", 1, "no"
    # twice the rate: a squared envelope has twice the bandwidth, and an
    # aliased one would make the score depend on where samples fall
    .up = Resample: 2 * s_fs, 50
    dfSp = To Spectrum: "yes"
    removeObject: .cut, .up
    dfK = ln (s_f1 / s_f0) / s_T
    # search step scaled to the width of the focus peak
    .step = 40 * (dfK / 0.593) * (20000 / s_f1)
    .half = min (30, ceiling (1000 / .step))
    df_range = .half * .step
    .n = 2 * .half + 1
    .v# = zero# (.n)
    .c = .half + 1
    .best = 0
    .ib = 0
    .full = 1
    if .near <> undefined
        # neighbourhood of the rough value, plus every fourth point of the
        # range as background
        .full = 0
        .m = max (5, min (.n - 4, .c + round (.near / .step)))
        for .i to .n
            if abs (.i - .m) <= 4 or .i mod 4 = 1
                @focusPeak: (.i - .c) * .step
                .v# [.i] = focusPeak
                if focusPeak > .best
                    .best = focusPeak
                    .ib = .i
                endif
            endif
        endfor
        if abs (.ib - .m) >= 4
            # the rough value was wrong: fill in the rest
            .full = 1
        endif
    endif
    if .full = 1
        for .i to .n
            if .v# [.i] = 0
                @focusPeak: (.i - .c) * .step
                .v# [.i] = focusPeak
                if focusPeak > .best
                    .best = focusPeak
                    .ib = .i
                endif
                if .i mod 10 = 0
                    @prog: "clock drift: coarse search " + string$ (.i) + " of " + string$ (.n)
                endif
            endif
        endfor
    endif
    if .best > 0
        # background: median over the same every-fourth grid in both cases
        .z# = zero# (ceiling (.n / 4))
        .k = 0
        for .i to .n
            if .i mod 4 = 1
                .k = .k + 1
                .z# [.k] = .v# [.i]
            endif
        endfor
        .z# = sort# (.z#)
        .med = .z# [ceiling (.k / 2)]
        df_contrast = 10 * log10 (.best / .med)
        .p0 = (.ib - .c) * .step
        if .ib = 1 or .ib = .n
            df_atEdge = 1
        endif
        dfFull = dfSp
        if df_contrast >= 4
            @prog: "clock drift: fine search"
            for .pass to 2
                # focus with the value so far, keep only 2 ms either side of
                # the arrival, and search again on what is left. This drops
                # most of the reverberation that would pull the estimate.
                .coarse = .p0
                dfSp = dfFull
                @focusRotate: .coarse
                selectObject: fpEnv
                .tp = Get time of maximum: 0, 0, "None"
                selectObject: fpRe
                .nw = Extract part: .tp - 0.002, .tp + 0.002, "Hanning", 1, "no"
                .long = Extract part: 0, 0.02, "rectangular", 1, "no"
                dfSp = To Spectrum: "yes"
                removeObject: fpEnv, fpRe, .nw, .long
                .h = .step / 5
                if .pass = 2
                    .h = .step / 20
                endif
                .y# = zero# (9)
                .b = 5
                for .i to 9
                    @focusPeak: (.i - 5) * .h
                    .y# [.i] = focusPeak
                    if .y# [.i] > .y# [.b]
                        .b = .i
                    endif
                endfor
                .p0 = (.b - 5) * .h
                if .b > 1 and .b < 9
                    .d = .y# [.b - 1] - 2 * .y# [.b] + .y# [.b + 1]
                    if .d < 0
                        .p0 = .p0 + .h * 0.5 * (.y# [.b - 1] - .y# [.b + 1]) / .d
                    endif
                endif
                @focusPeak: -.coarse
                df_gain = 10 * log10 (.y# [.b] / focusPeak)
                removeObject: dfSp
                .p0 = .p0 + .coarse
            endfor
        endif
        dfSp = dfFull
        df_ppm = .p0
    endif
    removeObject: dfSp
endproc

procedure focusPeak: .ppm
    @focusRotate: .ppm
    selectObject: fpEnv
    focusPeak = Get maximum: 0, 0, "sinc70"
    removeObject: fpEnv, fpRe
endproc

# rotation by +2 pi f e t(f); fpRe = the signal, fpEnv = its squared envelope
procedure focusRotate: .ppm
    df_evals = df_evals + 1
    fpE = 2 * pi * .ppm * 1e-6 / dfK
    fpSp = dfSp
    selectObject: dfSp
    .a = Copy: "raaFocus"
    Formula: "if x < s_f0 or col = ncol then 0 else if row = 1 then object [fpSp, 1, col] * cos (fpE * x * ln (x / s_f0)) - object [fpSp, 2, col] * sin (fpE * x * ln (x / s_f0))" +
    ... " else object [fpSp, 1, col] * sin (fpE * x * ln (x / s_f0)) + object [fpSp, 2, col] * cos (fpE * x * ln (x / s_f0)) fi fi"
    fpA = .a
    .b = Copy: "raaFocusH"
    Formula: "if row = 1 then object [fpA, 2, col] else -object [fpA, 1, col] fi"
    fpH = To Sound
    selectObject: .a
    fpRe = To Sound
    fpEnv = Copy: "raaFocusEnv"
    Formula: "self ^ 2 + object [fpH, 1, col] ^ 2"
    removeObject: .a, .b, fpH
endproc

# --------------------------------------------------------------------------
#  Trimming, on whole samples. The aligned recording starts up to 1 s before
#  the sweep; that part carries the background noise used later.
# --------------------------------------------------------------------------
procedure alignAndTrim
    # the common section lag marks the first arrival more closely than the
    # strongest correlation peak does
    if a_manual = 0 and al_consistent >= 5
        al_onset = al_median
    endif
    selectObject: recWorkId
    .n = Get number of samples
    .on = round (al_onset * s_fs)
    .nT = round (s_T * s_fs)
    nLead = min (round (a_pre * s_fs), .on)
    .i1 = .on - nLead
    al_missStart = 0
    if .on < 0
        al_missStart = -.on / s_fs
        nLead = .on
        .i1 = 0
    endif
    nTail = min (round (a_tail * s_fs), .n - (.on + .nT))
    al_missEnd = 0
    if nTail < 0
        al_missEnd = -nTail / s_fs
        nTail = 0
    endif
    al_tail = (.n - (.on + .nT)) / s_fs
    .i2 = min (.n, .on + .nT + nTail)
    al_lead = max (0, nLead) / s_fs
    al_ok = 0
    if .i2 - .i1 > 0.3 * .nT
        al_ok = 1
        for ch to nCh
            @extractRecChannel: chNum# [ch]
            .full = exCh
            .al = Extract part: .i1 / s_fs, .i2 / s_fs, "rectangular", 1, "no"
            Shift times to: "start time", -nLead / s_fs
            @nm: "Room_Recording_Aligned"
            Rename: nm$
            alignedId# [ch] = .al
            removeObject: .full
            # on the ORIGINAL samples: resampling rounds flat tops off
            selectObject: recId
            .x0 = Get start time
            .org = Extract one channel: chNum# [ch]
            .oc = Extract part: .x0 + max (0, al_onset), .x0 + min (rec_dur, al_onset + s_T + 0.5), "rectangular", 1, "no"
            @clipCheck: .oc
            removeObject: .org, .oc
            selectObject: .al
            clipN [ch] = cc_n
            clipPct [ch] = cc_pct
            clipPk [ch] = cc_pk
            selectObject: .al
            preNoise [ch] = undefined
            if al_lead > 0.2
                .r = Get root-mean-square: -al_lead, -0.05
                if .r > 0
                    preNoise [ch] = 20 * log10 (.r)
                endif
            endif
            .r = Get root-mean-square: 0, s_T
            sweepRms [ch] = undefined
            if .r <> undefined
                if .r > 0
                    sweepRms [ch] = 20 * log10 (.r)
                endif
            endif
        endfor
    endif
endproc

# Clipping piles samples up at the extreme value, at whatever level it
# happened. Natural crests also crowd there, but at most about 1.4 times
# as many samples fall in the top slice as in the next slice of double
# width; a clipped side has many times more. Each polarity is tested alone.
procedure clipCheck: .id
    selectObject: .id
    .hi = Get maximum: 0, 0, "None"
    .lo = Get minimum: 0, 0, "None"
    .n = Get number of samples
    cc_pk = max (.hi, -.lo)
    cc_n = 0
    # slice at least two 16-bit steps wide
    ccW = max (2e-4 * cc_pk, 6.2e-5)
    for .side to 2
        ccSg = 1
        ccPk = .hi
        if .side = 2
            ccSg = -1
            ccPk = -.lo
        endif
        if ccPk > 10 * ccW
            selectObject: .id
            .f = Copy: "raaClip"
            Formula: "if ccSg * self > ccPk - ccW then 1 else 0 fi"
            .m1 = Get mean: 0, 0, 0
            ccSrc = .id
            Formula: "if ccSg * object [ccSrc, 1, col] > ccPk - 3 * ccW then 1 - self else 0 fi"
            .m2 = Get mean: 0, 0, 0
            removeObject: .f
            .n1 = round (.m1 * .n)
            .n2 = round (.m2 * .n)
            if .n1 >= 12 and .n1 > 4 * .n2
                cc_n = cc_n + .n1
            endif
        endif
    endfor
    cc_pct = 100 * cc_n / .n
endproc

procedure alignmentVerdict
    al_fatal = 0
    al_status$ = "Successful"
    al_why$ = ""
    if al_ok = 0
        al_fatal = 1
        al_why$ = "Less than a third of the sweep is inside the recording."
    elsif al_reversed = 1
        al_fatal = 1
        al_why$ = "The recording contains the sweep reversed in time."
    elsif a_manual = 0 and al_detected = 0
        al_fatal = 1
        al_why$ = "The sweep was not found. The recording is unrelated, too noisy, or made with other sweep settings."
    elsif a_manual = 0 and al_missEnd < 0.3 * s_T and al_consistent < 5
        al_fatal = 1
        al_why$ = "A sweep is present but does not match the current settings (duration or frequency range)."
        if al_slopeAll <> undefined
            if abs (al_slopeAll) > 0.002 and al_found >= 4
                al_why$ = al_why$ + " Its timing runs " + fixed$ (100 * al_slopeAll, 1) + " percent off the reference."
            endif
        endif
    elsif al_missEnd > 0.02
        al_fatal = 1
        al_why$ = "The recording stops " + fixed$ (al_missEnd, 2) + " s before the sweep ends. Record again and let it run on."
    elsif al_missStart > 0.1 * s_T
        al_fatal = 1
        al_why$ = "The first " + fixed$ (al_missStart, 2) + " s of the sweep are missing. Start recording earlier."
    endif
    if al_fatal = 1
        al_status$ = "Failed"
    else
        if al_conf < 26 or al_consistent < 7 or al_missStart > 0 or al_tail < 1 or al_driftWarn = 1
            al_status$ = "Warning"
        endif
    endif
endproc

procedure importReport
    writeInfoLine: "RECORDING IMPORTED"
    appendInfoLine: "-------------------------------------------------------------"
    appendInfoLine: "file                   ", recName$
    appendInfoLine: "duration               ", fixed$ (rec_dur, 3), " s"
    appendInfoLine: "sampling rate          ", rec_fs, " Hz"
    if al_resampled = 1
        appendInfoLine: "                       resampled to ", s_fs, " Hz (sinc, depth 50)"
    endif
    appendInfoLine: "channels               ", rec_nch, "   analysed: ", nCh
    if a_manual = 1
        appendInfoLine: "sweep onset            ", fixed$ (al_onset, 4), " s  (set manually)"
    else
        appendInfoLine: "sweep onset            ", fixed$ (al_onset, 4), " s"
    endif
    @fmt: undefined, 0
    if al_drift <> undefined
        @fmt: s_T * (1 + al_drift / 1e6), 4
    elsif al_driftRough <> undefined
        @fmt: s_T * (1 + al_driftRough / 1e6), 3
    endif
    appendInfoLine: "sweep duration         ", fmt$, " s  (reference ", s_T, " s)"
    @fmt: max (0, al_tail), 3
    appendInfoLine: "post-sweep recording   ", fmt$, " s"
    if al_tail < min (a_tail, s_post) - 0.01
        appendInfoLine: "                       shorter than the ", min (a_tail, s_post), " s expected; all of it is kept"
    endif
    appendInfoLine: "alignment              ", al_status$, "   confidence ", fixed$ (al_conf, 1), " dB peak over background"
    appendInfoLine: "sweep sections         ", al_consistent, " of ", sec_n, " consistent"
    if al_fSeenLo <> undefined
        appendInfoLine: "                       seen from ", fixed$ (al_fSeenLo, 0), " to ", fixed$ (al_fSeenHi, 0), " Hz"
    endif
    @fmt: al_drift, 1
    .d$ = fmt$
    if al_drift = undefined
        appendInfoLine: "clock drift            ", al_driftState$
    else
        appendInfoLine: "clock drift            ", .d$, " ppm   ", al_driftState$
    endif
    @fmt: clk, 1
    appendInfoLine: "time taken             ", fmt$, " s"
    if al_ok = 1
        for ch to nCh
            .c$ = ""
            if nCh > 1
                .c$ = "ch" + string$ (chNum# [ch]) + "  "
            endif
            if clipN [ch] > 0
                appendInfoLine: "clipping               ", .c$, "YES: ", clipN [ch], " samples piled up at the extreme value"
            else
                appendInfoLine: "clipping               ", .c$, "none found   peak ", fixed$ (20 * log10 (max (1e-10, clipPk [ch])), 1), " dBFS"
            endif
            @fmt: preNoise [ch], 1
            .n$ = fmt$
            @fmt: sweepRms [ch], 1
            appendInfoLine: "noise before sweep     ", .c$, .n$, " dBFS rms   sweep ", fmt$, " dBFS rms"
        endfor
    endif
    if al_fatal = 1
        appendInfoLine: ""
        appendInfoLine: "NOT USABLE: ", al_why$
    endif
    if al_fatal = 1 and interactive = 1
        @notify: al_why$
    endif
endproc

# ==========================================================================
#  6.  analysis driver
# ==========================================================================
# Profiles decide what Run calculates:
#   1 Quick      response, broadband metrics, frequency response, reflections
#   2 Full       + octave bands, spectral decay, resonances, room modes
#   3 Advanced   + third octaves and exhaustive drift search if switched on,
#                  and the sweep-section diagnostics
# Every d... flag means "not calculated for the current data". Run clears
# the ones its profile covers; the rest stay set, are reported as "not
# calculated", and are computed once when their view is opened.
procedure applyProfile
    .third = 0
    .drift = 0
    if a_profile = 3
        .third = a_third
        .drift = a_drift
    endif
    if .third <> effThird
        effThird = .third
        @staleFrom: "bands"
    endif
    if .drift <> effDrift
        effDrift = .drift
        if st_align = 1
            st_align = 0
            @staleFrom: "ir"
        endif
    endif
endproc

# progress line: elapsed time, then what starts now. One line per stage, so
# the reporting itself costs nothing measurable.
procedure prog: .t$
    @tick
    @fmt: clk, 1
    @pad: fmt$, 6
    appendInfoLine: pad$, " s   ", .t$
endproc

# Praat has one stopwatch and reading it resets it, so every reading goes
# through @tick: clk = time since the operation began, clkLap = since the
# last recorded stage.
procedure tick
    .s = stopwatch
    clk = clk + .s
    clkLap = clkLap + .s
endproc

procedure progStart: .op$
    .x = stopwatch
    clk = 0
    clkLap = 0
    tmOp$ = .op$
endproc

# record one finished stage; the records survive until the next Load
procedure lap: .stage$
    @tick
    @lapRow: .stage$, clkLap, "calculated"
    clkLap = 0
endproc

procedure lapRow: .stage$, .sec, .how$
    if tmN < 400
        tmN = tmN + 1
        tmA$ [tmN] = tmOp$
        tmB$ [tmN] = .stage$
        tmC [tmN] = 0
        if nCh > 1 and tmOp$ <> "Load"
            tmC [tmN] = chNum# [max (1, min (nCh, ch))]
        endif
        tmD [tmN] = .sec
        tmE$ [tmN] = .how$
    endif
endproc

# a result that was already there
procedure kept: .stage$
    @lapRow: .stage$, 0, "kept"
endproc

procedure timesTable
    @dropObj: tmTabId
    tmTabId = Create Table with column names: "Room_Processing_Times", max (1, tmN), "operation stage channel seconds result"
    for .i to tmN
        Set string value: .i, "operation", tmA$ [.i]
        Set string value: .i, "stage", tmB$ [.i]
        .c$ = "all"
        if tmC [.i] > 0
            .c$ = string$ (tmC [.i])
        endif
        Set string value: .i, "channel", .c$
        @fmt: tmD [.i], 3
        Set string value: .i, "seconds", fmt$
        Set string value: .i, "result", tmE$ [.i]
    endfor
endproc

# Drawings reach the screen only when Praat handles window events, which a
# running script does not. Its progress window does, so a very short
# analysis with progress reporting makes the finished drawing visible now.
procedure refreshScreen
    if interactive = 1
        # twice: the first call requests the repaint, the second, a screen
        # refresh later, carries it out
        for .i to 2
            .s = Create Sound from formula: "raaRefresh", 1, 0, 0.6, 16000, "randomUniform (-0.1, 0.1)"
            .p = nocheck To Pitch: 0.002, 75, 600
            @dropObj: .p
            @dropObj: .s
        endfor
    endif
endproc

procedure progCh: .t$
    if nCh > 1
        @prog: "channel " + string$ (chNum# [ch]) + ":  " + .t$
    else
        @prog: .t$
    endif
endproc

procedure runAnalysis
    .go = 1
    @applyProfile
    if st_rec = 0
        .go = 0
        @notify: "Load the recording first."
    elsif st_align = 0
        @inspectRecording
        @dropResults
        @selectMeasurementChannel
        @processRecording
    endif
    if .go = 1
        if al_fatal = 1
            .go = 0
            @notify: "Analysis is not possible. " + al_why$
        endif
    endif
    if .go = 1
        .need = dIr + dDecay + dFr + dRefl
        if a_profile > 1
            .need = .need + dBand + dSpec + dRes + dModes
        endif
        if a_profile = 3 and diagId = 0
            .need = .need + 1
        endif
        if .need > 0
            writeInfoLine: "ROOM ACOUSTIC ANALYZER  -  ", profName$ [a_profile], " analysis"
            @progStart: "Run"
            tFirst = undefined
            @dropStale
            irBad = 0
            if dIr = 1
                @prog: "preparing the inverse filter"
                .had$ = sys_key$
                @prepareSystem
                if .had$ = sys_key$ and .had$ <> ""
                    @kept: "inverse filter"
                    @tick
                    clkLap = 0
                else
                    @lap: "inverse filter"
                endif
            else
                @kept: "impulse response"
            endif
            for ch to nCh
                if dIr = 1 and irBad = 0
                    @progCh: "deconvolution"
                    @computeImpulseResponse
                    @detectDirectArrival
                    @lap: "deconvolution and direct arrival"
                endif
                if irBad = 0
                    if dDecay = 1
                        @progCh: "broadband decay"
                        @calculateDecay
                        @lap: "broadband decay"
                    endif
                    if dFr = 1
                        @progCh: "frequency response"
                        @calculateFrequencyResponse
                        @lap: "frequency response"
                    endif
                    if dRefl = 1
                        @progCh: "early reflections"
                        @calculateETC
                        @detectEarlyReflections
                        @lap: "early reflections"
                    endif
                    # essential results of the first channel exist: show them
                    if ch = 1 and (drawEarly = 1 or interactive = 1)
                        v_ch = 1
                        @validateMeasurement
                        @interpretResults
                        @drawDashboard: 1
                        @refreshScreen
                        @lap: "drawing: dashboard, first pass"
                        tFirst = clk
                    endif
                endif
            endfor
            if irBad = 1
                @staleFrom: "ir"
                @notify: "The impulse response could not be recovered: no arrival stands out of the noise."
            else
                dIr = 0
                dDecay = 0
                dFr = 0
                dRefl = 0
                if a_profile > 1
                    @ensureBands
                    @ensureMap: 1
                    @ensureResonances
                    @ensureModes
                endif
                if a_profile = 3
                    @sectionTable
                endif
                @validateAll
                @lap: "quality and findings"
                v_ch = 1
                ch = 1
                if drawEarly = 1 or interactive = 1
                    @drawDashboard: 2
                    @lap: "drawing: dashboard, completed"
                endif
                tRun = clk
                @prog: "finished"
            endif
        endif
        if irBad = 0
            st_done = 1
            run_profile = a_profile
            if interactive = 1
                v_view = 1
                v_ch = 1
                ch = 1
                if .need = 0
                    # nothing changed: the stored results, drawn again
                    @progStart: "Run"
                    @kept: "all results"
                    @drawDashboard: 0
                    @lap: "drawing: dashboard"
                endif
                @displaySummary
            endif
        endif
    endif
endproc

procedure validateAll
    for ch to nCh
        @validateMeasurement
        @interpretResults
    endfor
    ch = v_ch
    if ch > nCh
        ch = 1
        v_ch = 1
    endif
endproc

# results whose inputs changed must not stay in the list looking current
procedure dropStale
    for .c to maxCh
        if dBand = 1
            @dropObj: rtId# [.c]
            rtId# [.c] = 0
        endif
        if dSpec = 1
            @dropObj: sdId# [.c]
            sdId# [.c] = 0
        endif
        if dLow = 1
            @dropObj: sdLowId# [.c]
            sdLowId# [.c] = 0
        endif
        if dBroad = 1
            @dropObj: sdBroadId# [.c]
            sdBroadId# [.c] = 0
        endif
        if dRes = 1
            @dropObj: rsId# [.c]
            rsId# [.c] = 0
        endif
    endfor
endproc

# ---- calculated on demand, then kept -------------------------------------
procedure ensureBands
    if dBand = 1
        for ch to nCh
            @calculateBands
            @lap: "decay by band"
        endfor
        dBand = 0
        ch = v_ch
    endif
endproc

procedure ensureResonances
    # the late window depends on the mid-frequency decay time
    @ensureBands
    if dRes = 1
        for ch to nCh
            @progCh: "persistent resonances"
            @detectPersistentResonances
            @lap: "persistent resonances"
        endfor
        dRes = 0
        ch = v_ch
    endif
endproc

procedure ensureModes
    if g_L > 0 and g_W > 0 and g_H > 0
        @ensureResonances
    endif
    if dModes = 1
        @calculateRoomModes
        dModes = 0
        if modeTabId <> 0
            @lap: "room modes"
        endif
    endif
endproc

# 1 = main range, 2 = low frequencies, 3 = whole sweep
procedure ensureMap: .which
    .need = dSpec
    .n$ = "main range"
    if .which = 2
        .need = dLow
        .n$ = "low frequencies"
    elsif .which = 3
        .need = dBroad
        .n$ = "whole sweep"
    endif
    if .need = 1
        for ch to nCh
            @progCh: "spectral decay, " + .n$
            @calculateSpectralDecay: .which
            @lap: "spectral decay, " + .n$
        endfor
        if .which = 1
            dSpec = 0
        elsif .which = 2
            dLow = 0
        else
            dBroad = 0
        endif
        ch = v_ch
    endif
endproc

# Advanced: what the alignment was based on
procedure sectionTable
    @dropObj: diagId
    diagId = Create Table with column names: "Room_Sweep_Sections", sec_n, "low_Hz high_Hz lag_ms confidence_dB state"
    .s$# = { "not in recording", "not detected", "inconsistent", "consistent" }
    for .i to sec_n
        Set string value: .i, "low_Hz", fixed$ (sec_f1# [.i], 1)
        Set string value: .i, "high_Hz", fixed$ (sec_f2# [.i], 1)
        @setCell: .i, "lag_ms", 1000 * (sec_lag# [.i] - al_onset), 3, 1
        @setCell: .i, "confidence_dB", sec_conf# [.i], 1, 1
        Set string value: .i, "state", .s$# [sec_state# [.i] + 1]
    endfor
endproc

# ==========================================================================
#  7.  regularized deconvolution
# ==========================================================================
# Per-sweep quantities: reference spectrum, lambda(f), band window, and the
# response of the identity system (what a perfect single reflection-free
# path would look like after this deconvolution).
procedure prepareSystem
    dc_k = ln (s_f1 / s_f0) / s_T
    # reliable band. Lower: a sixth of an octave above the abrupt sweep
    # start, clear of its ripple. Upper: where the fade-out begins.
    dc_lo = s_f0 * 2 ^ (1 / 6)
    dc_hi = s_f0 * exp (dc_k * (s_T - s_fade))
    dc_zLo = s_f0 * 2 ^ (-1 / 6)
    dc_zHi = s_f1
    if a_fLo > dc_lo
        dc_lo = a_fLo
        dc_zLo = a_fLo / 2 ^ a_trans
    endif
    if a_fHi > dc_lo * 2 and a_fHi < dc_hi
        dc_hi = a_fHi
        dc_zHi = min (s_f1, a_fHi * 2 ^ a_trans)
    endif
    ir_nNeg = round (min (0.9 * s_T, ln (3) / dc_k + 0.15) * s_fs)

    # FFT length. Lags run from -sweep to +recording. Only -ir_nNeg (third
    # harmonic) to +(pre-roll + tail) are used, so the parts that wrap may
    # overlap each other as long as they miss that range:
    #   recording + ir_nNeg <= N   and   used positive lags + sweep <= N.
    .nMax = 0
    .nPos = 0
    for .c to nCh
        selectObject: alignedId# [.c]
        .n = Get number of samples
        .nMax = max (.nMax, .n)
        .nPos = max (.nPos, max (0, nLead) + max (nTail, round (0.05 * s_fs)))
    endfor
    selectObject: refId
    .nx = Get number of samples
    dc_N = 2 ^ ceiling (log2 (max (.nMax + ir_nNeg, .nPos + .nx)))
    dc_eps = 10 ^ (a_regDb / 10)

    # The inverse filter depends on the sweep and these settings only, so it
    # is kept for the next recording.
    .key$ = string$ (dc_N) + " " + string$ (a_regDb) + " " + string$ (dc_lo) + " " + string$ (dc_hi) + " " + string$ (dc_zLo) + " " + string$ (dc_zHi)
    if .key$ <> sys_key$ or refSpId = 0 or kernId = 0
        sys_key$ = .key$
        @dropObj: refSpId
        @dropObj: kernId
        dcRef = refId
        dcNx = .nx
        @padTo: dcRef, dc_N
        .buf = padTo
        .x = To Spectrum: "yes"
        removeObject: .buf
        dc_df = Get bin width
        dcX = .x
        # row 1 = |X|^2, row 2 = band weight w(f), a raised cosine on a
        # log-frequency axis. Only the two edges need logarithms.
        .pw = To Matrix
        Formula: "if row = 1 then object [dcX, 1, col] ^ 2 + object [dcX, 2, col] ^ 2 else if x <= dc_zLo or x >= dc_zHi then 0 else" +
        ... " if x < dc_lo then 0.5 - 0.5 * cos (pi * ln (x / dc_zLo) / ln (dc_lo / dc_zLo)) else" +
        ... " if x > dc_hi then 0.5 + 0.5 * cos (pi * ln (x / dc_hi) / ln (dc_zHi / dc_hi)) else 1 fi fi fi fi"
        dcP = .pw
        # median in-band power on a log grid
        .m = 400
        .p# = zero# (.m)
        .a = ln (dc_lo * 1.05)
        .b = ln (dc_hi * 0.98)
        for .i to .m
            .bin = round (exp (.a + (.b - .a) * (.i - 1) / (.m - 1)) / dc_df) + 1
            .p# [.i] = object [.pw, 1, .bin]
        endfor
        .p# = sort# (.p#)
        dc_ref = .p# [round (.m / 2)]
        # lambda(f) = median * eps ^ w. The band is flat to a few dB, so a
        # fixed ratio works at every frequency: -60 dB biases the magnitude
        # by less than 0.0001 dB in band, far below any measurement noise,
        # while outside the band lambda reaches 0 dB, which caps the noise
        # gain at half the in-band gain.
        # Inverse filter X* w / (|X|^2 + lambda), divided by s_fs because To
        # Sound returns a density: the identity system becomes a unit
        # impulse for discrete ("sum") convolution. DC and Nyquist have w = 0.
        # The real gain w / (|X|^2 + lambda) / s_fs is worked out once and
        # shared by the inverse filter and the identity system.
        selectObject: .pw
        Formula: "if row = 1 or self = 0 then self else self / (self [1, col] + dc_ref * (if self = 1 then dc_eps else dc_eps ^ self fi)) / s_fs fi"
        selectObject: .x
        refSpId = Copy: "raaInverse"
        Formula: "if row = 1 then self * object [dcP, 2, col] else -self * object [dcP, 2, col] fi"
        # identity system: |X|^2 w / (|X|^2 + lambda)
        selectObject: .x
        Formula: "if row = 1 then object [dcP, 1, col] * object [dcP, 2, col] else 0 fi"
        .h = To Sound
        dcSrc = .h
        # kernel on lags -0.25 .. 0.5 s
        dc_kPre = round (0.25 * s_fs)
        kernId = Create Sound from formula: "raaKernel", 1, 0, 0.75, s_fs,
        ... "object [dcSrc, 1, if col - dc_kPre < 1 then col - dc_kPre + dc_N else col - dc_kPre fi]"
        removeObject: .x, .pw, .h
    endif
endproc

# Zero-pad to n samples. Extract part does this about six times faster than
# a Formula with a condition per sample.
procedure padTo: .id, .n
    selectObject: .id
    .t0 = Get start time
    padTo = Extract part: .t0, .t0 + .n / s_fs, "rectangular", 1, "no"
    .k = Get number of samples
    if .k <> .n
        # never seen, but a wrong length would shift every lag
        removeObject: padTo
        pdSrc = .id
        selectObject: .id
        pdN = Get number of samples
        padTo = Create Sound from formula: "raaPad", 1, 0, .n / s_fs, s_fs, "if col <= pdN then object [pdSrc, 1, col] else 0 fi"
    endif
endproc

# H = Y times the inverse filter, one complex product.
procedure computeImpulseResponse
    dcY = alignedId# [ch]
    selectObject: dcY
    dcNy = Get number of samples
    @padTo: dcY, dc_N
    .buf = padTo
    dcYs = To Spectrum: "yes"
    .h = Copy: "raaH"
    Formula: "if row = 1 then self * object [refSpId, 1, col] - object [dcYs, 2, col] * object [refSpId, 2, col]" +
    ... " else self * object [refSpId, 1, col] + object [dcYs, 1, col] * object [refSpId, 2, col] fi"
    dcSrc = To Sound
    # lag of sample n is n - 1 - nLead. Keep negative lags down to the third
    # harmonic and positive lags as far as the recording supports them.
    ir_nPos = max (round (0.05 * s_fs), nTail)
    dcOff = nLead - ir_nNeg
    @dropObj: irFullId# [ch]
    .full = Create Sound from formula: "raaFull", 1, 0, (ir_nNeg + ir_nPos) / s_fs, s_fs,
    ... "object [dcSrc, 1, if col + dcOff < 1 then col + dcOff + dc_N else col + dcOff fi]"
    irFullId# [ch] = .full
    removeObject: .buf, dcYs, .h, dcSrc
endproc

# ==========================================================================
#  8.  direct arrival
# ==========================================================================
# Uses the IR Analysis start-point rule on a window around the detected lag.
# The window stops short of the second-harmonic response, which sits
# ln(2)/k before the direct sound and is not part of the linear response.
procedure detectDirectArrival
    ir_t2 = ln (2) / dc_k
    .pre = min (0.25, 0.5 * ir_t2)
    .n0 = ir_nNeg - round (.pre * s_fs)
    selectObject: irFullId# [ch]
    .n = Get number of samples
    .seg = Extract part: .n0 / s_fs, .n / s_fs, "rectangular", 1, "no"
    .dur = Get total duration
    @initBlock
    @blockEnergies: .seg, .dur
    @findStart: .seg, .dur, 1
    selectObject: .seg
    .raw = Get sample number from time: startT
    .i0 = max (1, round (.raw))
    # strongest sample of the first arrival cluster (1 ms)
    .t0 = (.i0 - 1) / s_fs
    @absPeakIn: .seg, .t0, min (.dur, .t0 + 0.001)
    .aDir = ap_v
    .tDir = ap_t
    @absPeakIn: .seg, 0, .dur
    .aMax = ap_v
    .tMax = ap_t
    # stationary noise: lags before the arrival, clear of its band-limiting
    # ripple and of the harmonic responses
    .nb = .t0 - 0.05
    .na = max (0, .nb - 0.15)
    .noise = undefined
    if .nb > .na + 0.02
        .noise = Get root-mean-square: .na, .nb
    endif
    ir_snrPk [ch] = undefined
    if .noise <> undefined
        if .noise > 0
            ir_snrPk [ch] = 20 * log10 (.aMax / .noise)
        endif
    endif
    # anything standing out before the start point makes it ambiguous
    .amb = 0
    ir_preDb [ch] = undefined
    if .t0 > 0.004
        @absPeakIn: .seg, max (0, .t0 - 0.2), .t0 - 0.002
        if ap_v > 0
            ir_preDb [ch] = 20 * log10 (ap_v / .aDir)
            if .noise <> undefined
                if ir_preDb [ch] > -35 and ap_v > 8 * .noise
                    .amb = 1
                endif
            endif
        endif
    endif
    ir_amb [ch] = .amb
    ir_late [ch] = 1000 * (.tMax - .tDir)
    ir_dirPk [ch] = 1000 * (.tDir - .t0)
    ir_peak [ch] = .aMax
    removeObject: .seg
    @freeBlocks

    # harmonic responses, as peak level re the direct sound
    .z = (.n0 + .i0 - 1) / s_fs
    ir_h2 [ch] = undefined
    ir_h3 [ch] = undefined
    ir_hNoise [ch] = undefined
    selectObject: irFullId# [ch]
    for .h from 2 to 3
        .c = .z - ln (.h) / dc_k
        if .c > 0.01
            @absPeakIn: irFullId# [ch], .c - 0.005, .c + 0.02
            if ap_v > 0
                .db = 20 * log10 (ap_v / .aDir)
                if .h = 2
                    ir_h2 [ch] = .db
                else
                    ir_h3 [ch] = .db
                endif
            endif
        endif
    endfor
    .a = .z - 0.45 * ir_t2
    @absPeakIn: irFullId# [ch], .a - 0.0125, .a + 0.0125
    if ap_v > 0
        ir_hNoise [ch] = 20 * log10 (ap_v / .aDir)
    endif

    # t = 0 at the left edge of the start sample
    selectObject: irFullId# [ch]
    Shift times to: "start time", -.z
    ir_neg = .z
    ir_end [ch] = (.n / s_fs) - .z
    ir_pre = min (0.2, 0.4 * ir_t2)
    ir_onset [ch] = al_onset + (.n0 + .i0 - 1 - ir_nNeg) / s_fs

    if .aMax <= 0
        irBad = 1
    elsif ir_snrPk [ch] <> undefined
        if ir_snrPk [ch] < 14
            irBad = 1
        endif
    endif
    if irBad = 0
        @dropObj: irId# [ch]
        @dropObj: irnId# [ch]
        selectObject: irFullId# [ch]
        .ir = Extract part: -round (0.02 * s_fs) / s_fs, ir_end [ch], "rectangular", 1, "yes"
        @nm: "Room_IR"
        Rename: nm$
        irId# [ch] = .ir
        # listening copy: one gain, plus a short fade so the end is silent.
        # Nothing is measured on it.
        .nrm = Copy: "raaN"
        nrG = 0.99 / .aMax
        nrE = ir_end [ch]
        nrF = min (0.05, nrE / 4)
        Formula: "self * nrG * if x > nrE - nrF then 0.5 + 0.5 * cos (pi * (x - nrE + nrF) / nrF) else 1 fi"
        @nm: "Room_IR_Normalized"
        Rename: nm$
        irnId# [ch] = .nrm
        @dropObj: mtId# [ch]
        @nm: "Room_Acoustic_Metrics"
        mtId# [ch] = Create Table with column names: nm$, 0, "metric value unit status description"
    endif
endproc

procedure absPeakIn: .id, .a, .b
    selectObject: .id
    ap_v = undefined
    ap_t = undefined
    if .b > .a
        .hi = Get maximum: .a, .b, "None"
        .lo = Get minimum: .a, .b, "None"
        if .hi <> undefined and .lo <> undefined
            if -.lo > .hi
                ap_v = -.lo
                ap_t = Get time of minimum: .a, .b, "None"
            else
                ap_v = .hi
                ap_t = Get time of maximum: .a, .b, "None"
            endif
        endif
    endif
endproc

# ==========================================================================
#  9.  decay core, from IR Analysis v2.1
#      Adapted only where a deconvolved response needs it:
#       - noise margins are a setting (10 dB, as ISO 3382-1 asks) and are
#         also checked on the fitted reverberant line, because a strong
#         direct sound inflates the peak-to-noise figure;
#       - a minimum regression quality;
#       - the probe run returns raw decay times.
# ==========================================================================
procedure initBlock
    g_dt = adv_blockMs / 1000
    srate = s_fs
    if g_dt < 4 / srate
        g_dt = 4 / srate
    endif
endproc

# Energies of consecutive g_dt blocks. One running sum of squares gives every
# block as a difference of two lookups, instead of one Get energy command per
# block (4000 for a 4 s response). The sum runs from the END, so the quiet
# tail that decides the noise floor is not a small difference of large
# numbers. A block edge inside a sample takes its share of that sample.
# blkId row 1 = energy, row 2 = energy from this block to the last one.
procedure blockEnergies: .id, .dur
    @freeBlocks
    g_n = floor (.dur / g_dt + 1e-9)
    if g_n < 8
        g_n = 0
    else
        selectObject: .id
        beFs = Get sampling frequency
        beAll = Get number of samples
        beN = min (beAll, round (.dur * beFs))
        beO = beAll - beN
        beM = g_dt * beFs
        if abs (beM - round (beM)) < 1e-6
            beM = round (beM)
        endif
        beC = Copy: "raaCum"
        Reverse
        if beO = 0
            Formula: "if col > 1 then self ^ 2 + self [1, col - 1] else self ^ 2 fi"
        else
            # an inverse FFT returns its padding too: leave that out
            Formula: "if col <= beO then 0 else self ^ 2 + self [1, col - 1] fi"
        endif
        beG = g_n
        # energy after the left edge of block col; column g_n + 1 = the end
        .t = Create simple Matrix: "raaTail", 1, g_n + 1,
        ... "(if beN - (col - 1) * beM >= 1 then object [beC, 1, beO + floor (beN - (col - 1) * beM)] else 0 fi" +
        ... " + (beN - (col - 1) * beM - floor (beN - (col - 1) * beM)) * (object [beC, 1, beO + min (beN, floor (beN - (col - 1) * beM) + 1)] - if beN - (col - 1) * beM >= 1 then object [beC, 1, beO + floor (beN - (col - 1) * beM)] else 0 fi)) / beFs"
        beT = .t
        blkId = Create simple Matrix: "raaBlk", 2, g_n, "if row = 1 then max (0, object [beT, 1, col] - object [beT, 1, col + 1]) else object [beT, 1, col] - object [beT, 1, beG + 1] fi"
        removeObject: .t
        selectObject: blkId
        .a## = Get all values
        g_be# = row# (.a##, 1)
        g_bc# = row# (.a##, 2)
        g_mx = max (g_be#)
        g_bt# = zero# (g_n)
        g_bt# = from_to# (1, g_n)
        g_bt# = g_bt# * g_dt - g_dt / 2
        removeObject: beC
    endif
endproc

procedure freeBlocks
    if blkId <> 0
        nocheck removeObject: blkId
        blkId = 0
    endif
endproc

procedure blockLevels
    if g_n >= 1
        blFloor = max (g_mx * 1e-12, 1e-30)
        .m = Create simple Matrix: "raaLev", 1, g_n, "10 * log10 (max (blFloor, object [blkId, 1, col]) / g_dt)"
        .a## = Get all values
        g_bl# = row# (.a##, 1)
        removeObject: .m
    endif
endproc

# ==========================================================================
#  4.  start point
# ==========================================================================
procedure findStart: .id, .dur, .rule
    selectObject: .id
    .vp = Get maximum: 0, .dur, "None"
    .vm = Get minimum: 0, .dur, "None"
    if abs (.vm) > abs (.vp)
        .tpk = Get time of minimum: 0, .dur, "None"
        .amp = abs (.vm)
    else
        .tpk = Get time of maximum: 0, .dur, "None"
        .amp = abs (.vp)
    endif
    if .rule = 3
        startT = 0
    elsif .rule = 2
        startT = .tpk
    else
        .thr = .amp * 10 ^ (-20 / 20)
        .rawIpk = Get sample number from time: .tpk
        .ipk = round (.rawIpk)
        if .ipk < 1
            .ipk = 1
        endif
        .lim = g_mx * 10 ^ (-40 / 10)
        .first = 1
        while g_be# [.first] < .lim
            .first = .first + 1
        endwhile
        .from = round ((.first - 1) * g_dt * srate) - round (g_dt * srate)
        if .from < 1
            .from = 1
        endif
        .found = 0
        .k = .from
        .go = 1
        while .go = 1
            if .k > .ipk
                .go = 0
            else
                .v = Get value at sample number: 1, .k
                if abs (.v) >= .thr
                    .found = .k
                    .go = 0
                endif
                .k = .k + 1
            endif
        endwhile
        if .found = 0
            .found = .ipk
        endif
        startT = Get time from sample number: .found
        if startT < 0
            startT = 0
        endif
    endif
endproc

# ==========================================================================
#  5.  least squares on the block levels
# ==========================================================================
procedure regress: .a, .b
    reg_ok = 0
    reg_slope = undefined
    reg_icpt = undefined
    reg_r2 = undefined
    if .b > .a + 1
        # sums over the range in one Matrix instead of an interpreted loop
        .n = .b - .a + 1
        rgA = .a - 1
        .m = Create simple Matrix: "raaReg", 2, .n, "if row = 1 then g_bt# [col + rgA] else g_sm# [col + rgA] fi"
        .v## = Get all values
        removeObject: .m
        .x# = row# (.v##, 1)
        .y# = row# (.v##, 2)
        .sx = sum (.x#)
        .sy = sum (.y#)
        .sxx = inner (.x#, .x#)
        .sxy = inner (.x#, .y#)
        .syy = inner (.y#, .y#)
        .den = .n * .sxx - .sx * .sx
        if .den <> 0
            reg_slope = (.n * .sxy - .sx * .sy) / .den
            reg_icpt = (.sy - reg_slope * .sx) / .n
            .vy = .n * .syy - .sy * .sy
            if .vy > 0
                .r = (.n * .sxy - .sx * .sy) / sqrt (.den * .vy)
                reg_r2 = .r * .r
            endif
            reg_ok = 1
        endif
    endif
endproc

# moving average over .win blocks, then to dB. Lundeby's adaptive averaging
# interval: crossing searches must not be driven by single-block noise.
procedure smoothLevels: .win
    slH = floor (max (1, .win) / 2)
    slN = g_n
    slFloor = max (g_mx * 1e-12, 1e-30)
    .m = Create simple Matrix: "raaSmooth", 1, g_n,
    ... "10 * log10 (max (slFloor, (object [blkId, 2, max (1, col - slH)] - if col + slH < slN then object [blkId, 2, col + slH + 1] else 0 fi)" +
    ... " / (min (slN, col + slH) - max (1, col - slH) + 1)) / g_dt)"
    .a## = Get all values
    g_sm# = row# (.a##, 1)
    removeObject: .m
endproc

# first block at or after .from whose smoothed level has fallen to .level
procedure firstBelow: .from, .level
    fb_i = 0
    if .from < 1
        .from = 1
    endif
    if .from <= g_n
        fbO = .from - 1
        fbL = .level
        .m = Create simple Matrix: "raaFirst", 1, g_n - .from + 1, "if g_sm# [col + fbO] <= fbL then col + fbO else 1e9 fi"
        .v = Get minimum
        removeObject: .m
        if .v < 1e9
            fb_i = .v
        endif
    endif
endproc

# ==========================================================================
#  6.  Lundeby noise floor and truncation crosspoint
# ==========================================================================
procedure lundeby: .dur
    lu_ok = 0
    lu_noise = undefined
    lu_cross = .dur
    lu_slope = undefined
    lu_snr = undefined
    lu_peak = undefined
    lu_ipk = 1
    lu_why$ = ""
    @blockLevels
    .w0 = round (0.02 / g_dt)
    if .w0 < 1
        .w0 = 1
    endif
    @smoothLevels: .w0
    .bail = 0
    if g_n < 20
        .bail = 1
        lu_why$ = "too few blocks"
    endif

    # ---- baseline noise from the last 10 % of the response ----
    if .bail = 0
        .i0 = floor (0.9 * g_n) + 1
        if .i0 > g_n - 2
            .i0 = g_n - 2
        endif
        if .i0 < 2
            .bail = 1
            lu_why$ = "too few blocks"
        endif
    endif
    if .bail = 0
        .sum = g_bc# [.i0]
        .cnt = g_n - .i0 + 1
        if .sum > 0
            lu_noise = 10 * log10 (.sum / (.cnt * g_dt))
        endif
        # the first block that reaches the maximum
        .lpk = max (g_bl#)
        .ipk = 1
        while g_bl# [.ipk] < .lpk
            .ipk = .ipk + 1
        endwhile
        lu_peak = .lpk
        lu_ipk = .ipk
        if lu_noise = undefined
            .bail = 1
            lu_why$ = "no noise estimate"
        else
            lu_snr = .lpk - lu_noise
            .noise = lu_noise
        endif
    endif

    # ---- first slope: peak down to 10 dB above the noise ----
    if .bail = 0
        @firstBelow: .ipk, .noise + 10
        .iend = fb_i
        if .iend = 0
            .iend = g_n
        endif
        if .iend <= .ipk + 3
            .bail = 1
            lu_why$ = "no usable decay above the noise floor"
        endif
    endif
    if .bail = 0
        @regress: .ipk, .iend
        if reg_ok = 0
            .bail = 1
            lu_why$ = "first slope estimate failed"
        elsif reg_slope >= 0
            .bail = 1
            lu_why$ = "no downward slope"
        endif
    endif

    # ---- iterate the crosspoint ----
    if .bail = 0
        .slope = reg_slope
        .cross = (.noise - reg_icpt) / .slope
        # Lundeby step (e): about five averaging intervals per 10 dB of decay
        .win = round ((10 / abs (.slope)) / g_dt / 5)
        if .win < 1
            .win = 1
        endif
        .wcap = round (g_n / 10)
        if .wcap < 1
            .wcap = 1
        endif
        if .win > .wcap
            .win = .wcap
        endif
        @smoothLevels: .win
        .have = 0
        .done = 0
        for .iter to 5
            if .done = 0
                .tn = .cross + 5 / abs (.slope)
                .in = floor (.tn / g_dt) + 1
                .cap = g_n - round (0.1 * g_n)
                if .in > .cap
                    .in = .cap
                endif
                if .in < 2
                    .in = 2
                endif
                .sum = g_bc# [.in]
                .cnt = g_n - .in + 1
                if .cnt < 2
                    .done = 1
                elsif .sum <= 0
                    .done = 1
                endif
            endif
            if .done = 0
                .noise = 10 * log10 (.sum / (.cnt * g_dt))
                @firstBelow: .ipk, .noise + 25
                .ia = fb_i
                @firstBelow: .ipk, .noise + 5
                .ib = fb_i
                if .ia = 0
                    .done = 1
                elsif .ib = 0
                    .done = 1
                elsif .ib <= .ia + 3
                    .done = 1
                endif
            endif
            if .done = 0
                @regress: .ia, .ib
                if reg_ok = 0
                    .done = 1
                elsif reg_slope >= 0
                    .done = 1
                endif
            endif
            if .done = 0
                .prev = .cross
                .slope = reg_slope
                .cross = (.noise - reg_icpt) / .slope
                if .cross > .dur
                    .cross = .dur
                endif
                if .cross > 0
                    lu_cross = .cross
                    lu_slope = .slope
                    lu_noise = .noise
                    lu_snr = lu_peak - .noise
                    .have = 1
                endif
                if abs (.cross - .prev) < 0.01 * abs (.prev)
                    .done = 1
                endif
            endif
        endfor
        if .have = 1
            lu_ok = 1
        else
            lu_why$ = "crosspoint did not converge"
        endif
    endif

    # ---- fallback truncation when the crosspoint search failed ----
    if lu_ok = 0
        if lu_noise <> undefined
            .fw = round (0.02 / g_dt)
            if .fw < 1
                .fw = 1
            endif
            @smoothLevels: .fw
            @firstBelow: lu_ipk, lu_noise + 5
            if fb_i > 0
                lu_cross = g_bt# [fb_i]
            endif
        endif
    endif
endproc

# ==========================================================================
#  7.  Schroeder decay curve
# ==========================================================================
procedure schroeder: .i0, .iEnd, .compensate, .slope, .noise
    ec_ok = 0
    .tail = 0
    .nsub = 0
    if .compensate = 1
        if .slope <> undefined
            if .slope < 0
                .pd = 10 ^ (.noise / 10)
                .tail = .pd * 10 / (abs (.slope) * ln (10))
                .nsub = .pd * g_dt
            endif
        endif
    endif
    # backward running sum: column 1 is the last block
    ecT = .tail
    ecS = .nsub
    ecA = .i0
    ecZ = .iEnd
    .r = Create simple Matrix: "raaBack", 1, .iEnd - .i0 + 1, "max (0, object [blkId, 1, ecZ - col + 1] - ecS)"
    Formula: "self + if col > 1 then self [1, col - 1] else ecT fi"
    .e0 = Get value in cell: 1, .iEnd - .i0 + 1
    if .e0 > 0
        ecR = .r
        ecE = .e0
        .m = Create simple Matrix: "raaEdcLine", 1, g_n,
        ... "if col < ecA or col > ecZ then 0 else 10 * log10 (max (1e-10, object [ecR, 1, ecZ - col + 1] / ecE)) fi"
        .a## = Get all values
        g_ec# = row# (.a##, 1)
        removeObject: .m
        ec_i0 = .i0
        ec_iEnd = .iEnd
        ec_ok = 1
    endif
    removeObject: .r
endproc

# The curve never rises, so the crossing is found by bisection.
procedure edcTime: .level
    edct = undefined
    if g_ec# [ec_iEnd] <= .level
        .a = ec_i0
        .b = ec_iEnd
        if g_ec# [.a] <= .level
            .b = .a + 1
        endif
        while .b - .a > 1
            .m = floor ((.a + .b) / 2)
            if g_ec# [.m] <= .level
                .b = .m
            else
                .a = .m
            endif
        endwhile
        .y1 = g_ec# [.b - 1]
        .y2 = g_ec# [.b]
        if .y1 = .y2
            edct = g_bt# [.b]
        else
            .f = (.level - .y1) / (.y2 - .y1)
            edct = g_bt# [.b - 1] + .f * (g_bt# [.b] - g_bt# [.b - 1])
        endif
    endif
endproc

procedure fitDecay: .upper, .lower
    fit_ok = 0
    fit_T = undefined
    fit_r2 = undefined
    fit_t1 = undefined
    fit_t2 = undefined
    fit_slope = undefined
    fit_icpt = undefined
    .bail = 0
    @edcTime: .upper
    .ta = edct
    @edcTime: .lower
    .tb = edct
    if .ta = undefined
        .bail = 1
    elsif .tb = undefined
        .bail = 1
    endif
    if .bail = 0
        .ia = floor (.ta / g_dt) + 1
        .ib = floor (.tb / g_dt) + 1
        if .ia < ec_i0
            .ia = ec_i0
        endif
        if .ib > ec_iEnd
            .ib = ec_iEnd
        endif
        if .ib <= .ia + 2
            .bail = 1
        endif
    endif
    if .bail = 0
        .n = 0
        .sx = 0
        .sy = 0
        .sxx = 0
        .sxy = 0
        .syy = 0
        for .i from .ia to .ib
            .x = g_bt# [.i]
            .y = g_ec# [.i]
            .n = .n + 1
            .sx = .sx + .x
            .sy = .sy + .y
            .sxx = .sxx + .x * .x
            .sxy = .sxy + .x * .y
            .syy = .syy + .y * .y
        endfor
        .den = .n * .sxx - .sx * .sx
        if .den = 0
            .bail = 1
        endif
    endif
    if .bail = 0
        .slope = (.n * .sxy - .sx * .sy) / .den
        if .slope >= 0
            .bail = 1
        endif
    endif
    if .bail = 0
        .vy = .n * .syy - .sy * .sy
        if .vy > 0
            .r = (.n * .sxy - .sx * .sy) / sqrt (.den * .vy)
            fit_r2 = .r * .r
        endif
        fit_T = 60 / abs (.slope)
        fit_t1 = .ta
        fit_t2 = .tb
        fit_slope = .slope
        fit_icpt = (.sy - .slope * .sx) / .n
        fit_ok = 1
    endif
endproc
procedure analyse: .id, .dur, .t0
    an_ok = 0
    an_edt = undefined
    an_t20 = undefined
    an_t30 = undefined
    an_r2edt = undefined
    an_r2t20 = undefined
    an_r2t30 = undefined
    an_snr = undefined
    an_noise = undefined
    an_curv = undefined
    an_head30 = undefined
    an_edt_ok = 0
    an_t20_ok = 0
    an_t30_ok = 0
    an_cross = .dur
    .bail = 0
    @blockEnergies: .id, .dur
    if g_n < 20
        .bail = 1
    endif
    if .bail = 0
        @lundeby: .dur
        an_noise = lu_noise
        .useTrunc = 1
        if force_no_trunc = 1
            .useTrunc = 0
        endif
        if .useTrunc = 1
            an_cross = lu_cross
        else
            an_cross = .dur
        endif
        .i0 = floor (.t0 / g_dt) + 1
        if .i0 < 1
            .i0 = 1
        endif
        .iEnd = floor (an_cross / g_dt)
        if .iEnd > g_n
            .iEnd = g_n
        endif
        if .iEnd <= .i0 + 8
            .bail = 1
        endif
    endif
    if .bail = 0
        .comp = 0
        if a_noise = 1
            .comp = 1
        endif
        if lu_ok = 0
            .comp = 0
        endif
        if force_no_trunc = 1
            .comp = 0
        endif
        @schroeder: .i0, .iEnd, .comp, lu_slope, lu_noise
        if ec_ok = 0
            .bail = 1
        endif
    endif
    if .bail = 0
        @blockLevels
        an_snr = lu_snr
        @fitDecay: 0, -10
        an_edt = fit_T
        an_r2edt = fit_r2
        an_edt_t1 = fit_t1
        an_edt_t2 = fit_t2
        an_edt_slope = fit_slope
        an_edt_icpt = fit_icpt
        an_edt_ok = fit_ok
        @fitDecay: -5, -25
        an_t20 = fit_T
        an_r2t20 = fit_r2
        an_t20_t1 = fit_t1
        an_t20_t2 = fit_t2
        an_t20_slope = fit_slope
        an_t20_icpt = fit_icpt
        an_t20_ok = fit_ok
        @fitDecay: -5, -35
        an_t30 = fit_T
        an_r2t30 = fit_r2
        an_t30_t1 = fit_t1
        an_t30_t2 = fit_t2
        an_t30_slope = fit_slope
        an_t30_icpt = fit_icpt
        an_t30_ok = fit_ok
        # A fit that converged is not the same as a fit the measurement can
        # support. Two conditions: the noise lies a_margin below the lowest
        # evaluated level re the peak, and the fitted late decay is still
        # a_margin above the noise where the evaluation range ends.
        if force_no_trunc = 0
            if an_snr <> undefined
                if an_snr < 35 + a_margin
                    an_t30_ok = 0
                endif
                if an_snr < 25 + a_margin
                    an_t20_ok = 0
                endif
                if an_snr < 10 + a_margin
                    an_edt_ok = 0
                endif
            endif
            if lu_ok = 1 and lu_slope <> undefined
                if an_t30_ok = 1
                    an_head30 = abs (lu_slope) * (lu_cross - an_t30_t2)
                    if an_head30 < a_margin
                        an_t30_ok = 0
                    endif
                endif
                if an_t20_ok = 1
                    if abs (lu_slope) * (lu_cross - an_t20_t2) < a_margin
                        an_t20_ok = 0
                    endif
                endif
            endif
            if an_t30_ok = 1
                if an_r2t30 = undefined
                    an_t30_ok = 0
                elsif an_r2t30 < a_r2
                    an_t30_ok = 0
                endif
            endif
            if an_t20_ok = 1
                if an_r2t20 = undefined
                    an_t20_ok = 0
                elsif an_r2t20 < a_r2
                    an_t20_ok = 0
                endif
            endif
        endif
        if an_t20_ok = 1 and an_t30_ok = 1
            an_curv = 100 * (an_t30 / an_t20 - 1)
        endif
        an_ok = 1
    endif
endproc

# ==========================================================================
# 10.  broadband and band decay
# ==========================================================================
# All decay work runs on a copy that starts ir_pre before the direct sound,
# so band filters have real signal to ring into.
procedure decayCopy
    selectObject: irFullId# [ch]
    .a = -round (ir_pre * s_fs) / s_fs
    dcId = Extract part: .a, ir_end [ch], "rectangular", 1, "no"
    Rename: "raaDecay"
    dcDur = Get total duration
    dcT0 = -.a
endproc

procedure calculateDecay
    @initBlock
    force_no_trunc = 0
    @decayCopy
    @analyse: dcId, dcDur, dcT0
    dk_ok [ch] = an_ok
    dk_lu [ch] = lu_ok
    dk_why$ [ch] = lu_why$
    .st$ = "valid"
    dk_cross [ch] = max (0.05, an_cross - dcT0)
    dk_noise [ch] = undefined
    if lu_noise <> undefined and lu_peak <> undefined
        dk_noise [ch] = lu_noise - lu_peak
    endif
    dk_snr [ch] = an_snr
    @putM: "peak_to_noise", an_snr, "dB", 1, "valid"
    @putM: "noise_floor_re_peak", dk_noise [ch], "dB", 1, "valid"
    @putM: "truncation_time", 1000 * dk_cross [ch], "ms", 1, "valid"
    @putFit: "EDT", an_edt, an_edt_ok, an_r2edt
    @putFit: "T20", an_t20, an_t20_ok, an_r2t20
    @putFit: "T30", an_t30, an_t30_ok, an_r2t30
    @putM: "curvature", an_curv, "percent", 1, "valid"
    dk_edtOk [ch] = an_edt_ok
    dk_t20Ok [ch] = an_t20_ok
    dk_t30Ok [ch] = an_t30_ok
    dk_t20 [ch] = an_t20
    dk_t30 [ch] = an_t30
    dk_edtR2 [ch] = an_r2edt
    for .q to 3
        dk_s [ch, .q] = undefined
    endfor
    if an_ok = 1
        dk_s [ch, 1] = an_edt_slope
        dk_i [ch, 1] = an_edt_icpt
        dk_a [ch, 1] = an_edt_t1
        dk_b [ch, 1] = an_edt_t2
        dk_s [ch, 2] = an_t20_slope
        dk_i [ch, 2] = an_t20_icpt
        dk_a [ch, 2] = an_t20_t1
        dk_b [ch, 2] = an_t20_t2
        dk_s [ch, 3] = an_t30_slope
        dk_i [ch, 3] = an_t30_icpt
        dk_a [ch, 3] = an_t30_t1
        dk_b [ch, 3] = an_t30_t2
        # to the t = 0 time axis
        for .q to 3
            if dk_s [ch, .q] <> undefined
                dk_i [ch, .q] = dk_i [ch, .q] + dk_s [ch, .q] * dcT0
                dk_a [ch, .q] = dk_a [ch, .q] - dcT0
                dk_b [ch, .q] = dk_b [ch, .q] - dcT0
            endif
        endfor
    endif

    # decay table: built as one Matrix, then converted
    @dropObj: edcId# [ch]
    @dropObj: edcMat# [ch]
    etA = max (1, floor (dcT0 / g_dt) + 1) - 1
    etPk = lu_peak
    if etPk = undefined
        etPk = 0
    endif
    etF = max (g_mx * 1e-12, 1e-30)
    etI0 = 1
    etZ = 0
    if an_ok = 1
        etI0 = ec_i0
        etZ = ec_iEnd
    endif
    .lin = Create simple Matrix: "raaE", 1, g_n, "0"
    if an_ok = 1
        .e## = zero## (1, g_n)
        for .j from ec_i0 to ec_iEnd
            .e## [1, .j] = g_ec# [.j]
        endfor
        removeObject: .lin
        .lin = Create simple Matrix from values: "raaE", .e##
    endif
    etL = .lin
    edcMat# [ch] = Create simple Matrix: "raaDecayTable", g_n - etA, 4,
    ... "if col = 1 then round (((row + etA - 0.5) * g_dt - dcT0) * 1e6) / 1e6 else" +
    ... " if col = 2 then round (1000 * (10 * log10 (max (etF, object [blkId, 1, row + etA]) / g_dt) - etPk)) / 1000 else" +
    ... " if row + etA < etI0 or row + etA > etZ then if col = 3 then undefined else 0 fi else" +
    ... " if col = 3 then round (1000 * object [etL, 1, row + etA]) / 1000 else 1 fi fi fi fi"
    removeObject: .lin
    @nm: "Room_Energy_Decay"
    @matrixToTable: edcMat# [ch], nm$, { "time_s", "ETC_dB", "EDC_dB", "used" }
    edcId# [ch] = mt_id
    Formula: "EDC_dB", ~ if self$ ["EDC_dB"] = "--undefined--" then "N/A" else self$ ["EDC_dB"] fi
    Formula: "used", ~ if self ["used"] = 1 then "yes" else "no" fi

    # clarity: same integration end as IR Analysis (the Lundeby crosspoint)
    .cs$ = "valid"
    if an_snr = undefined
        .cs$ = "invalid"
    elsif an_snr < 20
        .cs$ = "invalid"
    endif
    @clarity: dcId, dcDur, dcT0, an_cross
    @putM: "C50", cl_c50, "dB", 2, .cs$
    @putM: "C80", cl_c80, "dB", 2, .cs$
    @putM: "D50", cl_d50, "percent", 1, .cs$
    @putM: "Ts", cl_ts, "ms", 1, .cs$
    @putM: "energy_0_5ms", cl_e5, "percent", 1, .cs$
    @putM: "energy_5_50ms", cl_e50, "percent", 1, .cs$
    @putM: "energy_50_80ms", cl_e80, "percent", 1, .cs$
    @putM: "energy_after_80ms", cl_eL, "percent", 1, .cs$
    @putM: "peak_amplitude", ir_peak [ch], "linear", 5, "valid"
    @putM: "direct_peak_after_start", ir_dirPk [ch], "ms", 3, "valid"

    removeObject: dcId
    @freeBlocks
    @midTime
endproc

# numeric Matrix -> Table with named columns, without a command per cell
procedure matrixToTable: .m, .name$, .cols$#
    selectObject: .m
    .t = To TableOfReal
    for .i to size (.cols$#)
        Set column label (index): .i, .cols$# [.i]
    endfor
    mt_id = To Table: "row"
    Remove column: "row"
    Rename: .name$
    removeObject: .t
    selectObject: mt_id
endproc

# Bands on their own, so Quick can leave them out
procedure calculateBands
    @initBlock
    force_no_trunc = 0
    @decayCopy
    @calculateBandDecay
    removeObject: dcId
    @freeBlocks
    @midTime
endproc

# representative mid-frequency reverberation time for the Schroeder
# frequency: 500 Hz and 1 kHz octaves if both hold, else broadband
procedure midTime
    rt_mid [ch] = undefined
    rt_midSrc$ [ch] = "none"
    .a = undefined
    .b = undefined
    if rtId# [ch] <> 0
        selectObject: rtId# [ch]
        .nr = Get number of rows
        for .i to .nr
            .f = Get value: .i, "band_Hz"
            if .f = 500 or .f = 1000
                .v = Get value: .i, "T30_s"
                if .v = undefined
                    .v = Get value: .i, "T20_s"
                endif
                if .f = 500
                    .a = .v
                else
                    .b = .v
                endif
            endif
        endfor
    endif
    if .a <> undefined and .b <> undefined
        rt_mid [ch] = (.a + .b) / 2
        rt_midSrc$ [ch] = "mean of the 500 Hz and 1 kHz bands"
    elsif dk_t30Ok [ch] = 1
        rt_mid [ch] = dk_t30 [ch]
        rt_midSrc$ [ch] = "broadband T30"
    elsif dk_t20Ok [ch] = 1
        rt_mid [ch] = dk_t20 [ch]
        rt_midSrc$ [ch] = "broadband T20"
    endif
    @putM: "T_mid", rt_mid [ch], "s", 3, "valid"
endproc

procedure putFit: .key$, .v, .ok, .r2
    .s$ = "invalid"
    if .ok = 1
        .s$ = "valid"
        if .r2 <> undefined
            if .r2 < 0.99
                .s$ = "valid, curved decay"
            endif
        endif
    endif
    @putM: .key$, .v, "s", 3, .s$
    @putM: .key$ + "_r2", .r2, "0 to 1", 4, .s$
endproc

procedure clarity: .id, .dur, .t0, .cross
    cl_c50 = undefined
    cl_c80 = undefined
    cl_d50 = undefined
    cl_ts = undefined
    cl_e5 = undefined
    cl_e50 = undefined
    cl_e80 = undefined
    cl_eL = undefined
    cl_eT = undefined
    .end = .cross
    if .end <= .t0 + 0.1
        .end = .dur
    endif
    .end = min (.dur, round (.end * srate) / srate)
    selectObject: .id
    if .t0 + 0.08 < .end
        .e5 = Get energy: .t0, .t0 + 0.005
        .e50 = Get energy: .t0, .t0 + 0.05
        .e80 = Get energy: .t0, .t0 + 0.08
        .l50 = Get energy: .t0 + 0.05, .end
        .l80 = Get energy: .t0 + 0.08, .end
        cl_eT = Get energy: .t0, .end
        if .e50 > 0 and .l50 > 0
            cl_c50 = 10 * log10 (.e50 / .l50)
        endif
        if .e80 > 0 and .l80 > 0
            cl_c80 = 10 * log10 (.e80 / .l80)
        endif
        if cl_eT > 0
            cl_d50 = 100 * .e50 / cl_eT
            cl_e5 = 100 * .e5 / cl_eT
            cl_e50 = 100 * (.e50 - .e5) / cl_eT
            cl_e80 = 100 * (.e80 - .e50) / cl_eT
            cl_eL = 100 * .l80 / cl_eT
            clT0 = .t0
            .w = Copy: "raaTs"
            Formula (part): .t0, .end, 1, 1, "self * sqrt (x - clT0)"
            .num = Get energy: .t0, .end
            cl_ts = 1000 * .num / cl_eT
            removeObject: .w
        endif
    endif
endproc

# --------------------------------------------------------------------------
#  Octave (or third-octave) bands: Praat zero-phase Hann band filters. A
#  wide transition rings briefly but lets a strong low mode leak into the
#  band above it; a steep one isolates the band but rings longer. The
#  steepest usable one is chosen per band. Four independent refusals:
#   excitation   the band must lie inside the reliable sweep range
#   self-decay   band RT must exceed ten times the decay of filter PLUS
#                deconvolution, measured by filtering the identity system
#   leakage      a band 60 dB below the strongest holds no measured content
#   noise        the same margins as broadband, on the band itself
# --------------------------------------------------------------------------
procedure calculateBandDecay
    .step = 1
    .first = -4
    .last = 4
    .half = 0.5
    if effThird = 1
        .step = 1 / 3
        .first = -13
        .last = 13
        .half = 1 / 6
    endif
    .n = .last - .first + 1
    @dropObj: rtId# [ch]
    @nm: "Room_Reverberation_Times"
    rtId# [ch] = Create Table with column names: nm$, .n,
    ... "band_Hz status low_Hz high_Hz EDT_s T20_s T30_s EDT_r2 T20_r2 T30_r2 C50_dB C80_dB D50_pct Ts_ms level_dB peak_to_noise_dB filter_decay_ms filter_transition_Hz"
    .nom$# = { "50", "63", "80", "100", "125", "160", "200", "250", "315", "400", "500", "630", "800", "1000", "1250", "1600", "2000", "2500", "3150", "4000", "5000", "6300", "8000", "10000", "12500", "16000", "20000" }
    .lev# = zero# (.n)
    .refLev = -1e30
    # one forward FFT serves every band; each filter then costs a window on
    # the spectrum and one inverse FFT
    selectObject: dcId
    .sp = To Spectrum: "yes"
    for .b to .n
        .z = .first + .b - 1
        .fc = 1000 * 2 ^ (.z * .step)
        if effThird = 1
            .lab$ = .nom$# [.b]
        else
            .lab$ = fixed$ (.fc, 0)
            if .fc < 100
                .lab$ = "63"
            endif
        endif
        .lo = .fc * 2 ^ (-.half)
        .hi = .fc * 2 ^ .half
        selectObject: rtId# [ch]
        for .q to 14
            .cn$ = Get column label: .q + 4
            Set string value: .b, .cn$, "N/A"
        endfor
        Set string value: .b, "band_Hz", .lab$
        Set string value: .b, "low_Hz", fixed$ (.lo, 1)
        Set string value: .b, "high_Hz", fixed$ (.hi, 1)
        .lev# [.b] = -999
        if .lo < dc_lo * 0.999 or .hi > dc_hi * 1.001
            Set string value: .b, "status", "outside sweep range"
        elsif .hi * 1.1 > srate / 2
            Set string value: .b, "status", "above Nyquist"
        else
            @progCh: "octave band " + .lab$ + " Hz  (" + string$ (.b) + " of " + string$ (.n) + ")"
            # steepest transition first: an eighth, a quarter, half of the
            # bandwidth. Kept as soon as the band decay clears ten times the
            # decay of filter plus deconvolution.
            .done = 0
            .div = 8
            while .done = 0
                .sm = (.hi - .lo) / .div
                @selfDecay: .lo, .hi, .sm, .fc
                .self = selfDecay
                @bandOf: .sp, .lo, .hi, .sm
                .bf = bandOf
                @analyse: .bf, dcDur, dcT0
                removeObject: .bf
                .t = an_t30
                if .t = undefined
                    .t = an_t20
                endif
                if .div = 2
                    .done = 1
                elsif .t <> undefined
                    if .t >= 10 * .self
                        .done = 1
                    endif
                endif
                if .done = 0
                    .div = .div / 2
                endif
            endwhile
            .sep = 10 * .self
            .e = an_edt_ok
            .t2 = an_t20_ok
            .t3 = an_t30_ok
            if .e = 1
                if an_edt < .sep
                    .e = 0
                endif
            endif
            if .t2 = 1
                if an_t20 < .sep
                    .t2 = 0
                endif
            endif
            if .t3 = 1
                if an_t30 < .sep
                    .t3 = 0
                endif
            endif
            # clarity needs time resolution: always the widest transition
            @bandOf: .sp, .lo, .hi, (.hi - .lo) / 2
            .bf = bandOf
            .snr = an_snr
            @clarity: .bf, dcDur, dcT0, an_cross
            removeObject: .bf
            .c = 0
            if .snr <> undefined
                if .snr >= 20
                    .c = 1
                endif
            endif
            selectObject: rtId# [ch]
            @setCell: .b, "EDT_s", an_edt, 3, .e
            @setCell: .b, "T20_s", an_t20, 3, .t2
            @setCell: .b, "T30_s", an_t30, 3, .t3
            @setCell: .b, "EDT_r2", an_r2edt, 4, .e
            @setCell: .b, "T20_r2", an_r2t20, 4, .t2
            @setCell: .b, "T30_r2", an_r2t30, 4, .t3
            @setCell: .b, "C50_dB", cl_c50, 2, .c
            @setCell: .b, "C80_dB", cl_c80, 2, .c
            @setCell: .b, "D50_pct", cl_d50, 1, .c
            @setCell: .b, "Ts_ms", cl_ts, 1, .c
            @setCell: .b, "peak_to_noise_dB", .snr, 1, 1
            @setCell: .b, "filter_decay_ms", 1000 * .self, 1, 1
            Set string value: .b, "filter_transition_Hz", fixed$ ((.hi - .lo) / .div, 1)
            .s$ = "valid"
            if .t3 = 0 and .t2 = 1
                .s$ = "T20 only"
            elsif .t3 = 0 and .t2 = 0 and .e = 1
                .s$ = "EDT only"
            elsif .t3 = 0 and .t2 = 0
                .s$ = "insufficient decay range"
                if an_t20 <> undefined
                    if an_t20 < .sep
                        .s$ = "too close to filter decay"
                    endif
                endif
            endif
            Set string value: .b, "status", .s$
            if cl_eT <> undefined
                if cl_eT > 0
                    .lev# [.b] = 10 * log10 (cl_eT)
                    .refLev = max (.refLev, .lev# [.b])
                endif
            endif
        endif
    endfor
    removeObject: .sp
    selectObject: rtId# [ch]
    for .b to .n
        if .lev# [.b] > -900
            @setCell: .b, "level_dB", .lev# [.b] - .refLev, 1, 1
            if .lev# [.b] - .refLev < -60
                for .q to 10
                    .cn$ = Get column label: .q + 4
                    Set string value: .b, .cn$, "N/A"
                endfor
                Set string value: .b, "status", "no measured content"
            endif
        endif
    endfor
endproc

# What Sound: Filter (pass Hann band) does, from a spectrum already at hand.
# The result keeps the zero padding; callers pass the true duration.
procedure bandOf: .sp, .lo, .hi, .sm
    selectObject: .sp
    .c = Copy: "raaBand"
    Filter (pass Hann band): .lo, .hi, .sm
    bandOf = To Sound
    removeObject: .c
endproc

# Decay of band filter plus deconvolution, from the identity system. It
# depends on the sweep, the inverse filter and the band edges only, never on
# the recording, so each value is measured once per Praat session of the
# tool and looked up afterwards. No noise search: the kernel has no noise.
procedure selfDecay: .lo, .hi, .sm, .fc
    .key$ = fixed$ (.lo, 3) + " " + fixed$ (.hi, 3) + " " + fixed$ (.sm, 3) + " " + string$ (s_f0) + " " + string$ (s_f1) + " " + string$ (s_T) + " " + string$ (s_fade) + " " + string$ (s_fs) + " " + sys_key$
    .hit = 0
    .i = sdN
    while .i > 0 and .hit = 0
        if sdKey$ [.i] = .key$
            .hit = .i
        endif
        .i = .i - 1
    endwhile
    if .hit > 0
        selfDecay = sdVal [.hit]
    else
        selectObject: kernId
        .kf = Filter (pass Hann band): .lo, .hi, .sm
        .kd = Get total duration
        .keep = g_dt
        g_dt = max (0.0002, 4 / srate, 0.1 / .fc)
        @blockEnergies: .kf, .kd
        selfDecay = 0
        .i0 = floor (dc_kPre / srate / g_dt + 1e-9) + 1
        .iEnd = min (g_n, floor (.kd / g_dt + 1e-9))
        if .iEnd > .i0 + 8
            @schroeder: .i0, .iEnd, 0, undefined, undefined
            if ec_ok = 1
                @fitDecay: -5, -35
                if fit_ok = 0
                    @fitDecay: -5, -25
                endif
                if fit_ok = 0
                    @fitDecay: 0, -10
                endif
                if fit_ok = 1
                    selfDecay = fit_T
                endif
            endif
        endif
        g_dt = .keep
        removeObject: .kf
        sdN = sdN + 1
        sdKey$ [sdN] = .key$
        sdVal [sdN] = selfDecay
    endif
endproc

# ==========================================================================
# 11.  frequency response
# ==========================================================================
# Fractional-octave smoothing integrates POWER over a proportional interval
# and only then converts to dB. The running integral of |H|^2 makes every
# interval two lookups, with interpolation inside the edge bins.
procedure cumPower: .sp
    selectObject: .sp
    cumP = To Matrix
    Formula: "if row = 1 then self ^ 2 + self [2, col] ^ 2 else 0 fi"
    Formula: "if row = 1 and col > 1 then self + self [1, col - 1] else self fi"
endproc

# Mean power per interval for a grid of intervals at once. .edges: rows 1..q
# lower and q+1..2q upper frequency. The running integral reaches the upper
# edge of bin i at (i - 0.5) df, hence f / df + 0.5; edges inside a bin take
# their share. Result: Matrix bpId, q rows.
procedure bandPowers: .edges, .q, .df
    selectObject: cumP
    bpN = Get number of columns
    selectObject: .edges
    .n = Get number of columns
    bpE = .edges
    bpQ = .q
    bpD = .df
    .c = Create simple Matrix: "raaPos", 2 * .q, .n, "max (1, min (bpN, object [bpE, row, col] / bpD + 0.5))"
    bpC = .c
    .v = Create simple Matrix: "raaVal", 2 * .q, .n,
    ... "object [cumP, 1, floor (object [bpC, row, col])] + (object [bpC, row, col] - floor (object [bpC, row, col])) * (object [cumP, 1, min (bpN, floor (object [bpC, row, col]) + 1)] - object [cumP, 1, floor (object [bpC, row, col])])"
    bpV = .v
    bpId = Create simple Matrix: "raaBand", .q, .n,
    ... "(object [bpV, row + bpQ, col] - object [bpV, row, col]) / max (1e-9, object [bpC, row + bpQ, col] - object [bpC, row, col])"
    removeObject: .c, .v
endproc

procedure calculateFrequencyResponse
    # signal window: from ir_pre before the arrival to the truncation point
    selectObject: irFullId# [ch]
    .end = min (ir_end [ch], max (0.1, dk_cross [ch]))
    .w = Extract part: -ir_pre, .end, "rectangular", 1, "yes"
    frA = -ir_pre
    frB = .end
    frIn = 0.01
    frOut = .end * 0.1
    Formula: "self * if x < frA + frIn then 0.5 - 0.5 * cos (pi * (x - frA) / frIn) else 1 fi * if x > frB - frOut then 0.5 + 0.5 * cos (pi * (x - frB + frOut) / frOut) else 1 fi"
    Shift times to: "start time", 0
    .len = Get total duration
    # at least 1 Hz bins, so 1/12 octave holds several bins at the low edge
    if .len < 1
        .pad = Extract part: 0, 1, "rectangular", 1, "no"
        removeObject: .w
        .w = .pad
    endif
    @dropObj: tfId# [ch]
    selectObject: .w
    .sp = To Spectrum: "yes"
    # To Spectrum integrates over time; times s_fs restores H(f)
    Formula: "self * s_fs"
    @nm: "Room_Transfer_Function"
    Rename: nm$
    tfId# [ch] = .sp
    .df = Get bin width

    frG = 48
    frFa = max (10, s_f0 / 2)
    .fb = min (s_f1 * 1.1, s_fs / 2 * 0.98)
    .n = floor (frG * log2 (.fb / frFa)) + 1
    # smoothing widths: 1/48 (called raw), 1/3, 1/6, 1/12 octave. Inside the
    # reliable band the interval is clipped to it, or the empty region next
    # door would pull the edges down.
    .ed = Create simple Matrix: "raaEdges", 8, .n,
    ... "frFa * 2 ^ ((col - 1) / frG + (if row > 4 then 0.5 else -0.5 fi) / (if row mod 4 = 1 then 48 else if row mod 4 = 2 then 3 else if row mod 4 = 3 then 6 else 12 fi fi fi))"
    Formula: "if frFa * 2 ^ ((col - 1) / frG) >= dc_lo and frFa * 2 ^ ((col - 1) / frG) <= dc_hi then max (dc_lo, min (dc_hi, self)) else self fi"
    @cumPower: .sp
    @bandPowers: .ed, 4, .df
    selectObject: bpId
    .p## = Get all values
    removeObject: bpId, cumP, .ed

    # noise: lags between the harmonic responses and the direct sound
    .na = -0.6 * ir_t2
    .nb = -0.06
    fr_noise = 0
    if .nb - .na > 0.1
        fr_noise = 1
        selectObject: irFullId# [ch]
        .ns = Extract part: .na, .nb, "rectangular", 1, "no"
        .nd = Get total duration
        .nsp = To Spectrum: "yes"
        Formula: "self * s_fs"
        .ndf = Get bin width
        .ed = Create simple Matrix: "raaEdges", 2, .n, "frFa * 2 ^ ((col - 1) / frG + if row = 1 then -1 / 6 else 1 / 6 fi)"
        @cumPower: .nsp
        @bandPowers: .ed, 1, .ndf
        selectObject: bpId
        .z## = Get all values
        removeObject: .ns, .nsp, bpId, cumP, .ed
    endif
    removeObject: .w

    # local baseline: median of the 1/12-octave curve over one octave. A
    # power average would be lifted by one strong resonance and turn its
    # ordinary surroundings into dips.
    .g0 = max (1, ceiling (frG * log2 (dc_lo / frFa)) + 1)
    .g1 = min (.n, floor (frG * log2 (dc_hi / frFa)) + 1)
    .t## = zero## (.n, 9)
    .lo = undefined
    .hi = undefined
    .in = 0
    .bad = 0
    for .i to .n
        .t## [.i, 1] = round (1000 * frFa * 2 ^ ((.i - 1) / frG)) / 1000
        for .q to 4
            .t## [.i, .q + 1] = round (10000 * log10 (max (1e-30, .p## [.q, .i]))) / 1000
        endfor
    endfor
    for .i to .n
        .f = frFa * 2 ^ ((.i - 1) / frG)
        .ok = 0
        if .f >= dc_lo and .f <= dc_hi
            .ok = 1
            .in = .in + 1
        endif
        if .i < .g0 or .i > .g1
            .t## [.i, 6] = undefined
        else
            .a = max (.g0, .i - frG / 2)
            .b = min (.g1, .i + frG / 2)
            .w# = zero# (.b - .a + 1)
            for .j to .b - .a + 1
                .w# [.j] = .t## [.a + .j - 1, 5]
            endfor
            .w# = sort# (.w#)
            .t## [.i, 6] = .w# [ceiling ((.b - .a + 1) / 2)]
        endif
        if fr_noise = 1
            .pn = max (1e-30, .z## [1, .i] * .len / .nd)
            .snr = 10 * log10 (max (1e-30, .p## [2, .i]) / .pn)
            .t## [.i, 7] = round (10000 * log10 (.pn)) / 1000
            .t## [.i, 8] = round (100 * .snr) / 100
            if .snr < 10
                if .ok = 1
                    .bad = .bad + 1
                endif
                .ok = 0
            endif
        else
            .t## [.i, 7] = undefined
            .t## [.i, 8] = undefined
        endif
        .t## [.i, 9] = .ok
        if .ok = 1
            if .lo = undefined
                .lo = .f
            endif
            .hi = .f
        endif
    endfor
    fr_lo [ch] = .lo
    fr_hi [ch] = .hi
    fr_badPct [ch] = 100 * .bad / max (1, .in)
    @dropObj: frId# [ch]
    .m = Create simple Matrix from values: "raaFr", .t##
    @nm: "Room_Frequency_Response"
    @matrixToTable: .m, nm$, { "frequency_Hz", "raw_dB", "smooth_3_dB", "smooth_6_dB", "smooth_12_dB", "baseline_dB", "noise_dB", "SNR_dB", "valid" }
    frId# [ch] = mt_id
    Formula: "baseline_dB", ~ if self$ ["baseline_dB"] = "--undefined--" then "N/A" else self$ ["baseline_dB"] fi
    if fr_noise = 0
        Formula: "noise_dB", ~ "N/A"
        Formula: "SNR_dB", ~ "N/A"
    endif
    Formula: "valid", ~ if self ["valid"] = 1 then "yes" else "no" fi
    removeObject: .m
    @putM: "reliable_from", .lo, "Hz", 1, "valid"
    @putM: "reliable_to", .hi, "Hz", 0, "valid"
    @spectralPeaks
endproc

# Local extremes of the 1/12-octave curve against the local median.
procedure spectralPeaks
    @dropObj: pkId# [ch]
    @nm: "Room_Response_Peaks"
    pkId# [ch] = Create Table with column names: nm$, 0, "type frequency_Hz level_dB re_baseline_dB validity"
    @column: frId# [ch], "frequency_Hz"
    .f# = column#
    @column: frId# [ch], "smooth_12_dB"
    .s# = column#
    @column: frId# [ch], "baseline_dB"
    .b# = column#
    .n = size (.f#)
    .half = 6
    for .i from 1 + .half to .n - .half
        # the one-octave baseline must itself be fully inside the band
        if .f# [.i] >= dc_lo * 1.2 and .f# [.i] <= dc_hi / 1.2
            .d = .s# [.i] - .b# [.i]
            if abs (.d) >= 3
                .ext = 1
                for .j from .i - .half to .i + .half
                    if .d > 0 and .s# [.j] > .s# [.i]
                        .ext = 0
                    elsif .d < 0 and .s# [.j] < .s# [.i]
                        .ext = 0
                    endif
                endfor
                selectObject: frId# [ch]
                .v$ = Get value: .i, "valid"
                # a dip can look invalid only because it is a dip
                if .ext = 1 and (.v$ = "yes" or .d < 0)
                    selectObject: pkId# [ch]
                    Append row
                    .r = Get number of rows
                    if .d > 0
                        Set string value: .r, "type", "peak"
                    else
                        Set string value: .r, "type", "dip"
                    endif
                    Set string value: .r, "frequency_Hz", fixed$ (.f# [.i], 1)
                    Set string value: .r, "level_dB", fixed$ (.s# [.i], 1)
                    Set string value: .r, "re_baseline_dB", fixed$ (.d, 1)
                    .w$ = "valid"
                    if .v$ <> "yes"
                        .w$ = "at least this deep (noise)"
                    endif
                    Set string value: .r, "validity", .w$
                endif
            endif
        endif
    endfor
endproc

# ==========================================================================
# 12.  energy-time curve and early reflections
# ==========================================================================
# ETC = squared ANALYTIC envelope (signal^2 + Hilbert^2), smoothed with a
# short Hann window. Unlike h^2 it does not oscillate at twice the carrier.
procedure calculateETC
    selectObject: irFullId# [ch]
    .b = min (ir_end [ch], 0.25)
    .w = Extract part: -min (0.05, ir_pre), .b, "rectangular", 1, "yes"
    @envelope2: .w
    .e = env2
    .m = round (r_smooth / 1000 * s_fs)
    if .m >= 2
        if .m mod 2 = 0
            .m = .m + 1
        endif
        etM = .m
        .k = Create Sound from formula: "raaHann", 1, 0, .m / s_fs, s_fs, "(1 - cos (2 * pi * col / (etM + 1))) / (etM + 1)"
        selectObject: .e, .k
        .s = Convolve: "sum", "zero"
        etS = .s
        etH = (.m - 1) / 2
        selectObject: .e
        Formula: "max (0, object [etS, 1, col + etH])"
        removeObject: .k, .s
    endif
    @dropObj: etcId# [ch]
    selectObject: .e
    .p = Get maximum: 0, 0.001 + ir_dirPk [ch] / 1000, "None"
    et_dirT = Get time of maximum: 0, 0.001 + ir_dirPk [ch] / 1000, "None"
    etG = 1 / .p
    Formula: "self * etG"
    .o = Extract part: -min (0.005, ir_pre / 2), min (.b, 0.205), "rectangular", 1, "yes"
    @nm: "Room_Energy_Time_Curve"
    Rename: nm$
    etcId# [ch] = .o
    et_dir [ch] = et_dirT
    removeObject: .w, .e
endproc

# A peak counts as a reflection event when it (1) exceeds the level
# threshold, (2) stands r_prom dB above the mean dB level of the
# surrounding 10 ms, and (3) is the strongest within r_sep. Condition 2
# separates discrete arrivals from the texture of dense reverberation.
procedure detectEarlyReflections
    @dropObj: rfId# [ch]
    @nm: "Room_Early_Reflections"
    rfId# [ch] = Create Table with column names: nm$, 0, "reflection delay_ms level_dB prominence_dB excess_path_m"
    selectObject: etcId# [ch]
    .m = Down to Matrix
    .a## = Get all values
    .v# = row# (.a##, 1)
    removeObject: .m
    selectObject: etcId# [ch]
    .t1 = Get time from sample number: 1
    .n = size (.v#)
    .db# = zero# (.n)
    .cum# = zero# (.n)
    .s = 0
    for .i to .n
        .x = .v# [.i]
        if .x < 1e-9
            .x = 1e-9
        endif
        .y = 10 * log10 (.x)
        .db# [.i] = .y
        .s = .s + .y
        .cum# [.i] = .s
    endfor
    .c = 331.3 + 0.606 * g_temp
    .first = round ((et_dir [ch] + r_sep / 1000 - .t1) * s_fs) + 1
    .last = min (.n - 1, round ((et_dir [ch] + 0.2 - .t1) * s_fs) + 1)
    .hw = round (0.005 * s_fs)
    .np = 0
    for .i from max (2, .first) to .last
        .y = .db# [.i]
        if .y >= r_min
            if .y > .db# [.i - 1] and .y >= .db# [.i + 1]
                .p1 = max (1, .i - .hw)
                .p2 = min (.n, .i + .hw)
                .bg = (.cum# [.p2] - .cum# [.p1]) / (.p2 - .p1)
                if .y - .bg >= r_prom
                    .np = .np + 1
                    .cI [.np] = .i
                    .cY [.np] = .y
                    .cP [.np] = .y - .bg
                    .cK [.np] = 1
                endif
            endif
        endif
    endfor
    .sep = r_sep / 1000 * s_fs
    for .i to .np
        for .j to .np
            if .i <> .j
                if abs (.cI [.i] - .cI [.j]) < .sep
                    if .cY [.j] > .cY [.i] or (.cY [.j] = .cY [.i] and .j < .i)
                        .cK [.i] = 0
                    endif
                endif
            endif
        endfor
    endfor
    selectObject: rfId# [ch]
    .r = 0
    for .i to .np
        if .cK [.i] = 1 and .r < 40
            .r = .r + 1
            .dt = .t1 + (.cI [.i] - 1) / s_fs - et_dir [ch]
            Append row
            Set numeric value: .r, "reflection", .r
            Set string value: .r, "delay_ms", fixed$ (1000 * .dt, 2)
            Set string value: .r, "level_dB", fixed$ (.cY [.i], 2)
            Set string value: .r, "prominence_dB", fixed$ (.cP [.i], 1)
            Set string value: .r, "excess_path_m", fixed$ (.c * .dt, 2)
        endif
    endfor
endproc

# ==========================================================================
# 13.  spectral decay
# ==========================================================================
# Three native Gaussian spectrograms of the response, each with a window
# suited to its range. One reference (the global maximum) for all slices:
# normalizing each slice would hide the decay being shown.
procedure calculateSpectralDecay: .which
    .t = min (d_tMax / 1000, ir_end [ch])
    if .which = 1
        .win = 0.1
        if d_winMs > 0
            .win = d_winMs / 1000
        endif
        @spectralMap: d_fLo, min (d_fHi, s_fs / 2 * 0.95), .t, .win, "Room_Spectral_Decay"
        @dropObj: sdId# [ch]
        sdId# [ch] = smId
    elsif .which = 2
        @spectralMap: max (20, 0.8 * s_f0), 300, min (ir_end [ch], 2 * .t), 0.25, "Room_Spectral_Decay_Low"
        @dropObj: sdLowId# [ch]
        sdLowId# [ch] = smId
    else
        @spectralMap: max (20, 0.8 * s_f0), min (s_f1, s_fs / 2 * 0.95), .t, 0.04, "Room_Spectral_Decay_Broad"
        @dropObj: sdBroadId# [ch]
        sdBroadId# [ch] = smId
    endif
endproc

# Matrix: x = time (s), y = log10 frequency, z = dB re the maximum
procedure spectralMap: .f1, .f2, .tMax, .win, .name$
    @spectrogramOf: .win, .f2 * 1.05, .tMax, max (0.005, .tMax / 160)
    smSrc = sg_m
    .ny = 160
    .y1 = log10 (.f1)
    .y2 = log10 (.f2)
    .dy = (.y2 - .y1) / .ny
    smDf = sg_df
    smF1 = sg_f1
    smNr = sg_nr
    @nm: .name$
    smId = Create Matrix: nm$, -sg_dt / 2, (sg_nt - 0.5) * sg_dt, sg_nt, sg_dt, 0, .y1, .y2, .ny, .dy, .y1 + .dy / 2,
    ... "10 * log10 (max (1e-30, object [smSrc, max (1, min (smNr, floor ((10 ^ y - smF1) / smDf) + 1)), col] * (1 - max (0, (10 ^ y - smF1) / smDf - floor ((10 ^ y - smF1) / smDf)))" +
    ... " + object [smSrc, max (1, min (smNr, floor ((10 ^ y - smF1) / smDf) + 2)), col] * max (0, (10 ^ y - smF1) / smDf - floor ((10 ^ y - smF1) / smDf))))"
    smMax = Get maximum
    Formula: "self - smMax"
    removeObject: smSrc
endproc

# Power spectrogram of the response from t = 0, zero-extended on both sides
# so frames exist from t = 0 to .tMax. Returns a Matrix with frame 1 at t = 0.
procedure spectrogramOf: .win, .fMax, .tMax, .dt
    selectObject: irFullId# [ch]
    .w = Extract part: -min (0.02, ir_pre), ir_end [ch], "rectangular", 1, "yes"
    # Praat Gaussian frames physically span twice the nominal window
    .ext = Extract part: -1.1 * .win - .dt, .tMax + 1.1 * .win + .dt, "rectangular", 1, "yes"
    .sg = noprogress To Spectrogram: .win, .fMax, .dt, 1 / (4 * .win), "Gaussian"
    .m = To Matrix
    .nc = Get number of columns
    .x1 = Get x of column: 1
    .dxr = Get column distance
    sg_df = Get row distance
    sg_f1 = Get y of row: 1
    sg_nr = Get number of rows
    sg_dt = .dxr
    sg_nt = min (.nc, round (.tMax / .dxr) + 1)
    sgM = .m
    sgX1 = .x1
    sgDx = .dxr
    sg_m = Create simple Matrix: "raaSg", sg_nr, sg_nt, "0"
    Formula: "object [sgM, row, max (1, round (((col - 1) * sgDx - sgX1) / sgDx) + 1)]"
    removeObject: .w, .ext, .sg, .m
endproc

# ==========================================================================
# 14.  persistent resonances
# ==========================================================================
# Three separate findings per frequency line of a 0.25 s spectrogram:
#   early prominence   level of the first frames above the local median
#   late prominence    level after the first decay above the local median
#   line decay time    regression of the line itself, above its own noise
# A candidate needs BOTH late prominence and a decay longer than its
# neighbourhood. A peak that is only loud at the start is not listed.
procedure detectPersistentResonances
    @dropObj: rsId# [ch]
    @nm: "Room_Resonances"
    rsId# [ch] = Create Table with column names: nm$, 0, "frequency_Hz early_prominence_dB late_prominence_dB decay_time_s neighbourhood_s ratio r2 confidence"
    .fMax = min (2000, dc_hi)
    .tMax = min (ir_end [ch], max (0.6, dk_cross [ch] * 1.2))
    rs_ok [ch] = 0
    if .fMax > dc_lo * 1.5 and ir_end [ch] >= 0.6
        rs_ok [ch] = 1
        @spectrogramOf: 0.25, .fMax * 1.1, .tMax, 0.02
        selectObject: sg_m
        Formula: "10 * log10 (max (1e-30, self))"
        rsDb = sg_m
        .nr = sg_nr
        .nt = sg_nt
        .r1 = max (1, ceiling ((dc_lo - sg_f1) / sg_df) + 1)
        .r2 = min (.nr, floor ((.fMax - sg_f1) / sg_df) + 1)
        .td# = zero# (.nr)
        .q# = zero# (.nr)
        .span# = zero# (.nr)
        # late level: 0.1 s average starting where the mid decay has
        # dropped about 20 dB, clear of the 0.25 s analysis window
        .tl = 0.25
        if rt_mid [ch] <> undefined
            .tl = max (0.2, min (0.6, rt_mid [ch] / 3))
        endif
        .c1 = min (.nt - 5, round (.tl / sg_dt) + 1)
        .c1 = max (2, .c1)
        .c2 = min (.nt, .c1 + round (0.1 / sg_dt))
        rsCs = round (0.1 / sg_dt) + 1
        .cn = max (1, floor (0.9 * .nt))
        # all lines at once: row means over three frame ranges
        @rowMeans: 1, rsCs
        .early# = rowMeans#
        @rowMeans: .c1, .c2
        .late# = rowMeans#
        @rowMeans: .cn, .nt
        .floor# = rowMeans# + 10
        # regression of every line from 0.1 s until it falls below 10 dB
        # above its final level, or 35 dB down; rsUse marks the frames in use
        .g## = zero## (.nr, 2)
        for .r to .nr
            .g## [.r, 1] = .floor# [.r]
        endfor
        rsLim = Create simple Matrix from values: "raaLim", .g##
        Formula: "if col = 2 then object [rsDb, row, rsCs] - 35 else self fi"
        .use = Create simple Matrix: "raaUse", .nr, .nt - rsCs + 1, "if object [rsDb, row, col + rsCs - 1] < object [rsLim, row, 1] or object [rsDb, row, col + rsCs - 1] < object [rsLim, row, 2] then 0 else 1 fi"
        Formula: "if col > 1 then self * self [row, col - 1] else self fi"
        .u## = Get all values
        .ym = Create simple Matrix: "raaY", .nr, .nt - rsCs + 1, "object [rsDb, row, col + rsCs - 1]"
        .y## = Get all values
        .xm = Create simple Matrix: "raaXt", .nr, .nt - rsCs + 1, "(col + rsCs - 1) * sg_dt"
        .x## = Get all values
        removeObject: .use, .ym, .xm, rsLim, sg_m
        .n# = rowSums# (.u##)
        .ux## = .u## * .x##
        .uy## = .u## * .y##
        .sx# = rowSums# (.ux##)
        .sy# = rowSums# (.uy##)
        .t## = .ux## * .x##
        .sxx# = rowSums# (.t##)
        .t## = .ux## * .y##
        .sxy# = rowSums# (.t##)
        .t## = .uy## * .y##
        .syy# = rowSums# (.t##)
        for .r from .r1 to .r2
            .n = .n# [.r]
            if .n >= 6
                .den = .n * .sxx# [.r] - .sx# [.r] ^ 2
                .cov = .n * .sxy# [.r] - .sx# [.r] * .sy# [.r]
                .vy = .n * .syy# [.r] - .sy# [.r] ^ 2
                .sl = .cov / .den
                if .sl < 0 and .vy > 0
                    .td# [.r] = -60 / .sl
                    .q# [.r] = .cov ^ 2 / (.den * .vy)
                    .span# [.r] = -.sl * (.n - 1) * sg_dt
                endif
            endif
        endfor
        # candidates
        .nc = 0
        for .r from .r1 + 2 to .r2 - 2
            .f = sg_f1 + (.r - 1) * sg_df
            .y = .late# [.r]
            # the cheap conditions first; the medians only for what is left
            .try = 0
            if .q# [.r] >= 0.9 and .span# [.r] >= 10
                if .y >= .late# [.r - 1] and .y > .late# [.r + 1] and .y > .late# [.r - 2] and .y > .late# [.r + 2]
                    .try = 1
                endif
            endif
            if .try = 1
                # neighbourhood: 35 percent or 40 Hz either side, without the
                # line itself, whose window skirt spans about 12 Hz
                .w = round (max (.f * 0.35, 40) / sg_df)
                .sk = round (12 / sg_df)
                .p1 = max (.r1, .r - .w)
                .p2 = min (.r2, .r + .w)
                .nl = max (0, .r - .sk - .p1)
                .nh = max (0, .p2 - .r - .sk)
                .m = .nl + .nh
                .h = ceiling (.m / 2)
                # late prominence decides first; most lines stop here
                @medianAround: .late#, .p1, .nl, .r + .sk, .nh
                .pl = .y - medianAround
                .pe = 0
                .tn = 0
                if .pl >= 8
                    @medianAround: .td#, .p1, .nl, .r + .sk, .nh
                    .tn = medianAround
                    @medianAround: .early#, .p1, .nl, .r + .sk, .nh
                    .pe = .early# [.r] - medianAround
                endif
                if .pl >= 8 and .td# [.r] > 0 and .tn > 0
                    if .td# [.r] >= 1.3 * .tn and .q# [.r] >= 0.9 and .span# [.r] >= 10
                        .nc = .nc + 1
                        .kF [.nc] = .f
                        .kE [.nc] = .pe
                        .kL [.nc] = .pl
                        .kT [.nc] = .td# [.r]
                        .kN [.nc] = .tn
                        .kQ [.nc] = .q# [.r]
                        .kS [.nc] = .span# [.r]
                        .kU [.nc] = 0
                    endif
                endif
            endif
        endfor
        # strongest first, at least 1/12 octave or 8 Hz apart
        .out = 0
        .more = 1
        while .more = 1 and .out < 12
            .b = 0
            for .i to .nc
                if .kU [.i] = 0
                    if .b = 0
                        .b = .i
                    elsif .kL [.i] > .kL [.b]
                        .b = .i
                    endif
                endif
            endfor
            if .b = 0
                .more = 0
            else
                for .i to .nc
                    if abs (.kF [.i] - .kF [.b]) < max (8, 0.06 * .kF [.b])
                        .kU [.i] = 1
                    endif
                endfor
                .out = .out + 1
                .ratio = .kT [.b] / .kN [.b]
                .cf$ = "low"
                if .kL [.b] >= 12 and .ratio >= 1.6 and .kQ [.b] >= 0.98 and .kS [.b] >= 20
                    .cf$ = "high"
                elsif .kL [.b] >= 10 and .ratio >= 1.4 and .kQ [.b] >= 0.95 and .kS [.b] >= 15
                    .cf$ = "moderate"
                endif
                selectObject: rsId# [ch]
                Append row
                Set string value: .out, "frequency_Hz", fixed$ (.kF [.b], 1)
                Set string value: .out, "early_prominence_dB", fixed$ (.kE [.b], 1)
                Set string value: .out, "late_prominence_dB", fixed$ (.kL [.b], 1)
                Set string value: .out, "decay_time_s", fixed$ (.kT [.b], 2)
                Set string value: .out, "neighbourhood_s", fixed$ (.kN [.b], 2)
                Set string value: .out, "ratio", fixed$ (.ratio, 2)
                Set string value: .out, "r2", fixed$ (.kQ [.b], 3)
                Set string value: .out, "confidence", .cf$
            endif
        endwhile
    endif
endproc

# lower median of .nl values from index .p and .nh values after index .q
procedure medianAround: .v#, .p, .nl, .q, .nh
    maV# = .v#
    maP = .p - 1
    maL = .nl
    maQ = .q - .nl
    .m = Create simple Matrix: "raaMed", 1, .nl + .nh, "if col <= maL then maV# [maP + col] else maV# [maQ + col] fi"
    .a## = Get all values
    removeObject: .m
    .s# = row# (.a##, 1)
    .s# = sort# (.s#)
    medianAround = .s# [ceiling ((.nl + .nh) / 2)]
endproc

# mean of columns .a to .b in every row of rsDb
procedure rowMeans: .a, .b
    rmA = .a
    .m = Create simple Matrix: "raaMean", sg_nr, .b - .a + 1, "object [rsDb, row, col + rmA - 1]"
    .v## = Get all values
    rowMeans# = rowSums# (.v##)
    rowMeans# = rowMeans# / (.b - .a + 1)
    removeObject: .m
endproc

# ==========================================================================
# 15.  theoretical modes of a rigid rectangular room
# ==========================================================================
procedure calculateRoomModes
    @dropObj: modeTabId
    modeTabId = 0
    md_schroeder = undefined
    md_capped = 0
    if g_L > 0 and g_W > 0 and g_H > 0
        md_c = 331.3 + 0.606 * g_temp
        md_V = g_L * g_W * g_H
        .fMax = g_fMax
        # expected count; a hall at 200 Hz has tens of thousands of modes
        .est = 4 * pi / 3 * md_V * (.fMax / md_c) ^ 3 + pi / 4 * 2 * (g_L * g_W + g_L * g_H + g_W * g_H) * (.fMax / md_c) ^ 2
        while .est > 1500
            md_capped = 1
            .fMax = .fMax * 0.95
            .est = 4 * pi / 3 * md_V * (.fMax / md_c) ^ 3 + pi / 4 * 2 * (g_L * g_W + g_L * g_H + g_W * g_H) * (.fMax / md_c) ^ 2
        endwhile
        md_fMax = .fMax
        modeTabId = Create Table with column names: "Room_Theoretical_Modes", 0, "frequency_Hz nx ny nz type degenerate possible_match_Hz"
        .r = 0
        .q = 2 * .fMax / md_c
        for .x from 0 to floor (.q * g_L)
            for .y from 0 to floor (.q * g_W)
                for .z from 0 to floor (.q * g_H)
                    .k = .x + .y + .z
                    .f = md_c / 2 * sqrt ((.x / g_L) ^ 2 + (.y / g_W) ^ 2 + (.z / g_H) ^ 2)
                    if .k > 0 and .f <= .fMax
                        .nz = (.x > 0) + (.y > 0) + (.z > 0)
                        Append row
                        .r = .r + 1
                        Set numeric value: .r, "frequency_Hz", round (.f * 1000) / 1000
                        Set numeric value: .r, "nx", .x
                        Set numeric value: .r, "ny", .y
                        Set numeric value: .r, "nz", .z
                        if .nz = 1
                            Set string value: .r, "type", "axial"
                        elsif .nz = 2
                            Set string value: .r, "type", "tangential"
                        else
                            Set string value: .r, "type", "oblique"
                        endif
                        Set string value: .r, "degenerate", "no"
                        Set string value: .r, "possible_match_Hz", "none"
                    endif
                endfor
            endfor
        endfor
        if .r > 0
            Sort rows: "frequency_Hz"
        endif
        for .i from 2 to .r
            .a = Get value: .i - 1, "frequency_Hz"
            .b = Get value: .i, "frequency_Hz"
            if abs (.b - .a) < 0.0015
                Set string value: .i - 1, "degenerate", "yes"
                Set string value: .i, "degenerate", "yes"
            endif
        endfor
        if rt_mid [1] <> undefined
            md_schroeder = 2000 * sqrt (rt_mid [1] / md_V)
        endif
        @matchCandidateModes
    endif
endproc

procedure matchCandidateModes
    .c = 1
    @column: rsId# [.c], "frequency_Hz"
    .f# = column#
    selectObject: rsId# [.c]
    .n = Get number of rows
    selectObject: modeTabId
    .m = Get number of rows
    for .i to .n
        for .j to .m
            .fm = Get value: .j, "frequency_Hz"
            if abs (.fm / .f# [.i] - 1) <= g_tol / 100
                Set string value: .j, "possible_match_Hz", fixed$ (.f# [.i], 1)
            endif
        endfor
    endfor
endproc

# ==========================================================================
# 16.  measurement quality
# ==========================================================================
procedure validateMeasurement
    qLevel# [ch] = 0
    nIss = 0
    issN [ch] = 0
    if clipPct [ch] > 0.5
        @addIssue: 2, "Heavy clipping: " + fixed$ (clipPct [ch], 1) + " percent of samples. Lower the recording gain and repeat."
    elsif clipN [ch] > 0
        @addIssue: 1, "Clipping: " + string$ (clipN [ch]) + " samples at the limit. Distortion leaks into the response."
    endif
    if al_conf < 26
        @addIssue: 1, "Low alignment confidence (" + fixed$ (al_conf, 0) + " dB)."
    endif
    if al_consistent < 7
        @addIssue: 1, "Only " + string$ (al_consistent) + " of 10 sweep sections were clearly heard."
    endif
    if al_missStart > 0
        @addIssue: 1, "The recording starts " + fixed$ (1000 * al_missStart, 0) + " ms into the sweep; the lowest frequencies are missing."
    endif
    if al_driftWarn = 1
        @addIssue: 1, "Clock drift: " + al_driftState$ + ". It blurs the direct sound at high frequencies. To correct it: Advanced profile, Setup > Measurement."
    elsif effDrift = 1 and al_drift = undefined
        # level 0: a remark that does not lower the classification
        @addIssue: 0, "Clock drift could not be judged; the direct sound does not dominate."
    endif
    if ir_amb [ch] = 1
        @addIssue: 1, "The direct arrival is ambiguous: energy at " + fixed$ (ir_preDb [ch], 0) + " dB precedes it. Check the source-microphone line of sight."
    endif
    if ir_late [ch] > 1
        @addIssue: 1, "The strongest arrival comes " + fixed$ (ir_late [ch], 1) + " ms after the direct sound (focusing, or a masked direct path)."
    endif
    if ir_h2 [ch] <> undefined and ir_hNoise [ch] <> undefined
        if ir_h2 [ch] > -30 and ir_h2 [ch] > ir_hNoise [ch] + 6
            @addIssue: 1, "Strong harmonic distortion (2nd at " + fixed$ (ir_h2 [ch], 0) + " dB re direct). Lower the playback level."
        endif
    endif
    if dk_ok [ch] = 0
        @addIssue: 2, "No usable energy decay."
    else
        if dk_snr [ch] <> undefined
            if dk_snr [ch] < 20
                @addIssue: 2, "Peak-to-noise in the response is only " + fixed$ (dk_snr [ch], 0) + " dB."
            endif
        endif
        if dk_lu [ch] = 0
            @addIssue: 1, "Noise crosspoint search failed (" + dk_why$ [ch] + "); a simpler truncation was used."
        endif
        if dk_t30Ok [ch] = 0 and dk_t20Ok [ch] = 0
            @addIssue: 1, "Neither T30 nor T20 is supported by the available decay range."
        elsif dk_t30Ok [ch] = 0
            @addIssue: 1, "T30 is not supported by the available decay range."
        endif
        if dk_t30Ok [ch] = 1 or dk_t20Ok [ch] = 1
            .t = dk_t20 [ch]
            if al_tail < 0.6 * .t
                @addIssue: 1, "The post-sweep recording is short compared with the reverberation."
            endif
        endif
    endif
    if al_tail < 1
        @addIssue: 1, "Only " + fixed$ (max (0, al_tail), 2) + " s were recorded after the sweep."
    endif
    if fr_badPct [ch] > 5
        @addIssue: 1, fixed$ (fr_badPct [ch], 0) + " percent of the sweep range has less than 10 dB signal-to-noise."
    endif
    if rtId# [ch] <> 0
        selectObject: rtId# [ch]
        .n = Get number of rows
        .bad$ = ""
        for .i to .n
            .s$ = Get value: .i, "status"
            if .s$ = "insufficient decay range" or .s$ = "no measured content" or .s$ = "too close to filter decay" or .s$ = "EDT only"
                .b$ = Get value: .i, "band_Hz"
                .bad$ = .bad$ + " " + .b$
            endif
        endfor
        if .bad$ <> ""
            @addIssue: 1, "No reverberation time in these bands (Hz):" + .bad$
        endif
    endif
    @putM: "2nd_harmonic_re_direct", ir_h2 [ch], "dB", 1, "valid"
    @putM: "3rd_harmonic_re_direct", ir_h3 [ch], "dB", 1, "valid"
    if qLevel# [ch] = 0
        q$ [ch] = "Valid"
    elsif qLevel# [ch] = 1
        q$ [ch] = "Valid with limitations"
    else
        q$ [ch] = "Invalid"
    endif
endproc

# ==========================================================================
# 17.  interpretation
# ==========================================================================
# Turns the stored tables into short statements. Four kinds are kept apart:
#   observation     what was measured
#   limitation      what the measurement cannot support
#   interpretation  what the observation may mean, worded as a possibility
#   suggestion      a further measurement that would settle something
# A statement exists only if the numbers behind it passed their own checks.
# Nothing here judges whether a decay time is desirable, names a reflecting
# surface, or recommends equalization.
procedure interpretResults
    @dropObj: fiId# [ch]
    @nm: "Room_Findings"
    fiId# [ch] = Create Table with column names: nm$, 0, "kind topic statement evidence"
    fiRow = 0
    fiHasMode = 0
    fiHasDip = 0
    fiNoise = 0
    if dk_ok [ch] = 1
        @findLowLimit
        @findBalance
        @findResonances
        @findDecayShape
        @findReflections
        @findPeaks
        @findEnergy
    else
        @finding: "limitation", "decay", "The recording holds no usable energy decay, so no acoustic findings are given.", "decay analysis failed"
        fiNoise = 1
    endif
    @findNext
endproc

procedure finding: .kind$, .topic$, .t$, .why$
    selectObject: fiId# [ch]
    Append row
    fiRow = fiRow + 1
    Set string value: fiRow, "kind", .kind$
    Set string value: fiRow, "topic", .topic$
    Set string value: fiRow, "statement", .t$
    Set string value: fiRow, "evidence", .why$
endproc

procedure hz: .f
    if .f >= 1000
        hz$ = fixed$ (.f / 1000, 1) + " kHz"
        if abs (.f / 1000 - round (.f / 1000)) < 0.05
            hz$ = fixed$ (.f / 1000, 0) + " kHz"
        endif
    elsif .f >= 100
        hz$ = fixed$ (.f, 0) + " Hz"
    else
        hz$ = fixed$ (.f, 1) + " Hz"
        if abs (.f - round (.f)) < 0.05
            hz$ = fixed$ (.f, 0) + " Hz"
        endif
    endif
endproc

# best supported decay time of one band: T30, else T20
procedure bandTime: .i
    selectObject: rtId# [ch]
    bandTime = Get value: .i, "T30_s"
    bandTime$ = "T30"
    if bandTime = undefined
        bandTime = Get value: .i, "T20_s"
        bandTime$ = "T20"
    endif
endproc

# ---- how low the decay times reach ---------------------------------------
procedure findLowLimit
    if rtId# [ch] <> 0
        selectObject: rtId# [ch]
        .n = Get number of rows
        .first = 0
        .bad$ = ""
        .sweep = 0
        .mid$ = ""
        for .i to .n
            @bandTime: .i
            selectObject: rtId# [ch]
            .s$ = Get value: .i, "status"
            .b$ = Get value: .i, "band_Hz"
            if bandTime <> undefined
                if .first = 0
                    .first = .i
                endif
            elsif .first = 0
                if .s$ = "outside sweep range"
                    .sweep = .sweep + 1
                else
                    .bad$ = .bad$ + " " + .b$ + ": " + .s$ + "."
                endif
            elsif .s$ <> "outside sweep range" and .s$ <> "above Nyquist"
                .mid$ = .mid$ + " " + .b$
            endif
        endfor
        if .first = 0
            @finding: "limitation", "decay by band", "No single band supports a decay time.", "see Room_Reverberation_Times, column status"
            fiNoise = 1
        else
            selectObject: rtId# [ch]
            .f = Get value: .first, "low_Hz"
            .f = round (.f)
            @hz: .f
            .e$ = ""
            if .sweep > 0
                @hz: s_f0
                .e$ = "the sweep starts at " + hz$ + "."
                @hz: .f
            endif
            if .bad$ <> ""
                fiNoise = 1
                .e$ = .e$ + .bad$
            endif
            if .e$ <> ""
                @finding: "limitation", "decay by band", "No reliable decay time can be given below about " + hz$ + ".", .e$
            endif
            if .mid$ <> ""
                fiNoise = 1
                @finding: "limitation", "decay by band", "These bands give no reliable decay time either (Hz):" + .mid$ + ".", "see Room_Reverberation_Times, column status"
            endif
        endif
    endif
endproc

# ---- low and high frequencies against the middle -------------------------
procedure findBalance
    .ok = 0
    if rtId# [ch] <> 0 and rt_mid [ch] <> undefined
        if index (rt_midSrc$ [ch], "bands") > 0
            .ok = 1
        endif
    endif
    if .ok = 1
        .even = 1
        .ref = rt_mid [ch]
        .than$ = "the mid range"
        .sides = 2
        # A resonance inside one mid band makes their mean meaningless. Then
        # the median of all bands is the reference.
        selectObject: rtId# [ch]
        .n = Get number of rows
        .v# = zero# (.n)
        .c = 0
        .lo = undefined
        .hi = undefined
        for .i to .n
            selectObject: rtId# [ch]
            .f = Get value: .i, "band_Hz"
            @bandTime: .i
            if bandTime <> undefined
                .c = .c + 1
                .v# [.i] = bandTime
                if .f = 500
                    .lo = bandTime
                elsif .f = 1000
                    .hi = bandTime
                endif
            endif
        endfor
        if .lo <> undefined and .hi <> undefined
            if max (.lo, .hi) > 1.3 * min (.lo, .hi)
                .v# = sort# (.v#)
                .ref = .v# [.n - .c + ceiling (.c / 2)]
                .than$ = "most bands"
                .sides = 3
            endif
        endif
        @fmt: .ref, 2
        .m$ = fmt$
        for .side to .sides
            selectObject: rtId# [ch]
            .n = Get number of rows
            .sum = 0
            .cnt = 0
            .slow$ = ""
            .fast$ = ""
            .nSlow = 0
            .nFast = 0
            .list$ = ""
            for .i to .n
                selectObject: rtId# [ch]
                .f = Get value: .i, "band_Hz"
                .use = 0
                if .side = 1 and .f <= 260
                    .use = 1
                elsif .side = 2 and .f >= 3900
                    .use = 1
                elsif .side = 3 and .f > 260 and .f < 3900
                    .use = 1
                endif
                if .use = 1
                    @bandTime: .i
                    if bandTime <> undefined
                        .sum = .sum + bandTime
                        .cnt = .cnt + 1
                        if bandTime >= 1.25 * .ref
                            .nSlow = .nSlow + 1
                            .slow$ = .slow$ + ", " + string$ (.f)
                        elsif bandTime <= 0.8 * .ref
                            .nFast = .nFast + 1
                            .fast$ = .fast$ + ", " + string$ (.f)
                        endif
                        .list$ = .list$ + "  " + string$ (.f) + " Hz " + fixed$ (bandTime, 2) + " s"
                    endif
                endif
            endfor
            if .cnt > 0
                .v = .sum / .cnt
                .r = .v / .ref
                .w$ = "Low frequencies"
                if .side = 2
                    .w$ = "High frequencies"
                elsif .side = 3
                    .w$ = "Middle frequencies"
                endif
                .t$ = ""
                # a general statement only if every band agrees; one deviating
                # band is named as such
                if .nSlow = .cnt
                    .t$ = .w$ + " decay slower than " + .than$ + ": " + fixed$ (.v, 2) + " s against " + .m$ + " s."
                elsif .nFast = .cnt
                    .t$ = .w$ + " decay faster than " + .than$ + ": " + fixed$ (.v, 2) + " s against " + .m$ + " s."
                elsif .nSlow > 0
                    .t$ = "Slower decay than " + .than$ + " (" + .m$ + " s) in: " + mid$ (.slow$, 3, length (.slow$)) + " Hz."
                elsif .nFast > 0
                    .t$ = "Faster decay than " + .than$ + " (" + .m$ + " s) in: " + mid$ (.fast$, 3, length (.fast$)) + " Hz."
                endif
                if .t$ <> ""
                    .even = 0
                    @finding: "observation", "decay balance", .t$, "band values:" + .list$
                    if .side = 1 and .nSlow = .cnt
                        @finding: "interpretation", "decay balance", "Low notes may ring on longer than the notes above them.", "ratio to the reference = " + fixed$ (.r, 2)
                    endif
                endif
            else
                .even = 0
            endif
        endfor
        if .even = 1
            @finding: "observation", "decay balance", "Low, mid and high bands decay at similar rates, within 25 percent of " + .m$ + " s.", "Room_Reverberation_Times"
        endif
    endif
endproc

# ---- persistent resonances -----------------------------------------------
procedure findResonances
    if rsId# [ch] <> 0
        selectObject: rsId# [ch]
        .n = Get number of rows
        .shown = 0
        .weak = 0
        for .i to .n
            selectObject: rsId# [ch]
            .c$ = Get value: .i, "confidence"
            if .c$ <> "low" and .shown < 3
                .shown = .shown + 1
                .f = Get value: .i, "frequency_Hz"
                .d$ = Get value: .i, "decay_time_s"
                .a$ = Get value: .i, "neighbourhood_s"
                .l$ = Get value: .i, "late_prominence_dB"
                .q$ = Get value: .i, "r2"
                @hz: .f
                @finding: "observation", "resonance", "Persistent resonance near " + hz$ + ": decays in " + .d$ + " s, its surroundings in " + .a$ + " s.", "late level " + .l$ + " dB above its surroundings, r2 " + .q$ + ", " + .c$ + " confidence"
                fiHasMode = 1
            else
                .weak = .weak + 1
            endif
        endfor
        if .weak > 0
            @finding: "observation", "resonance", "Further, less certain resonance candidates in the table: " + string$ (.weak) + ".", "Room_Resonances"
        endif
        if .shown > 0
            @finding: "interpretation", "resonance", "A room mode is one possible cause. Loudspeaker, furniture or fittings can ring in the same way.", "one microphone position cannot separate them"
        endif
        if .n = 0 and rs_ok [ch] = 1
            @hz: min (2000, dc_hi)
            @finding: "observation", "resonance", "No persistent resonance stands out below " + hz$ + ".", "none was both louder late and slower to decay than its surroundings"
        endif
    endif
endproc

# ---- shape of the broadband decay ----------------------------------------
procedure findDecayShape
    .t = undefined
    .n$ = "T30"
    if dk_t30Ok [ch] = 1
        .t = dk_t30 [ch]
    elsif dk_t20Ok [ch] = 1
        .t = dk_t20 [ch]
        .n$ = "T20"
    endif
    if .t = undefined
        fiNoise = 1
        @finding: "limitation", "decay", "The broadband decay does not support T20 or T30.", "peak-to-noise " + fixed$ (dk_snr [ch], 0) + " dB"
    else
        if .n$ = "T20"
            fiNoise = 1
            @finding: "limitation", "decay", "Noise limits the evaluation to T20; T30 is not supported.", "peak-to-noise " + fixed$ (dk_snr [ch], 0) + " dB"
        endif
        .bent = 0
        if dk_edtOk [ch] = 1
            @getM: "EDT"
            .r = gm / .t
            .e$ = "EDT " + fixed$ (gm, 2) + " s, " + .n$ + " " + fixed$ (.t, 2) + " s, ratio " + fixed$ (.r, 2)
            if .r <= 0.8
                .bent = 1
                .w$ = "shorter"
                if .r <= 0.6
                    .w$ = "much shorter"
                endif
                @finding: "observation", "decay shape", "EDT is " + .w$ + " than " + .n$ + ": the level drops quickly at first, then more slowly.", .e$
                @finding: "interpretation", "decay shape", "The decay is not uniform. A strong early part before a weaker tail, or bands that decay at different rates, can give this pattern.", .e$
            elsif .r >= 1.25
                .bent = 1
                @finding: "observation", "decay shape", "EDT is longer than " + .n$ + ": the level falls slowly at first, then faster.", .e$
                @finding: "interpretation", "decay shape", "The decay is not uniform; energy keeps arriving during the first part of the decay.", .e$
            endif
        endif
        @getM: "curvature"
        if gm <> undefined
            if abs (gm) > 10
                .bent = 1
                @finding: "observation", "decay shape", "The late decay bends: T30 differs from T20 by " + fixed$ (abs (gm), 0) + " percent.", "curvature " + fixed$ (gm, 1) + " percent"
            endif
        endif
        if .bent = 0
            @finding: "observation", "decay shape", "The broadband decay is close to a straight line: one time, " + fixed$ (.t, 2) + " s, describes it.", .n$ + " " + fixed$ (.t, 2) + " s"
        endif
    endif
endproc

# ---- early arrivals ------------------------------------------------------
procedure findReflections
    if rfId# [ch] <> 0
        selectObject: rfId# [ch]
        .n = Get number of rows
        .k = 0
        .late = 0
        .bestL = -1e30
        .bestT = 0
        .bestX$ = ""
        .lastT = 0
        for .i to .n
            .t = Get value: .i, "delay_ms"
            .l = Get value: .i, "level_dB"
            if .l >= -10 and .t <= 50
                .k = .k + 1
                .lastT = max (.lastT, .t)
                if .l > .bestL
                    .bestL = .l
                    .bestT = .t
                    .bestX$ = Get value: .i, "excess_path_m"
                endif
            elsif .l >= -10
                .late = .late + 1
            endif
        endfor
        .e$ = "strongest " + fixed$ (.bestL, 1) + " dB at " + fixed$ (.bestT, 1) + " ms, " + .bestX$ + " m longer path"
        if .k >= 3
            @finding: "observation", "early arrivals", "Several strong early arrivals: " + string$ (.k) + " within 10 dB of the direct sound in the first " + fixed$ (ceiling (.lastT), 0) + " ms.", .e$
        elsif .k > 0
            .s$ = " strong early arrival, "
            if .k > 1
                .s$ = " strong early arrivals, the strongest "
            endif
            @finding: "observation", "early arrivals", string$ (.k) + .s$ + fixed$ (.bestL, 1) + " dB at " + fixed$ (.bestT, 1) + " ms after the direct sound.", .e$
        else
            @finding: "observation", "early arrivals", "No early arrival comes within 10 dB of the direct sound.", string$ (.n) + " weaker event(s) listed in Room_Early_Reflections"
        endif
        if .k > 0 and .bestT > 0.3
            @hz: 1000 / .bestT
            @finding: "interpretation", "early arrivals", "Together with the direct sound the strongest arrival can cause response ripples about " + hz$ + " apart.", "1 / delay. The delay alone does not identify the surface."
        endif
        if .late > 0
            .s$ = " strong arrival comes"
            if .late > 1
                .s$ = " strong arrivals come"
            endif
            @finding: "observation", "early arrivals", string$ (.late) + .s$ + " later than 50 ms after the direct sound.", "level at least -10 dB re direct"
        endif
    endif
endproc

# ---- peaks that do not ring, and dips ------------------------------------
procedure findPeaks
    selectObject: pkId# [ch]
    .n = Get number of rows
    .pB = 0
    .pD = 0
    .dB = 0
    .dD = 0
    for .i to .n
        selectObject: pkId# [ch]
        .f = Get value: .i, "frequency_Hz"
        .d = Get value: .i, "re_baseline_dB"
        if .d < 0 and .d < .dD
            .dD = .d
            .dB = .f
        elsif .d > .pD and .f <= 2000 and rsId# [ch] <> 0 and rs_ok [ch] = 1
            # only a peak that the resonance test covered and did not list
            selectObject: rsId# [ch]
            .m = Get number of rows
            .ring = 0
            for .j to .m
                .g = Get value: .j, "frequency_Hz"
                # a third of an octave: the flank of a resonance is not a peak
                if abs (.g - .f) < max (12, 0.26 * .f)
                    .ring = 1
                endif
            endfor
            if .ring = 0
                .pD = .d
                .pB = .f
            endif
        endif
    endfor
    if .pD >= 5
        @hz: .pB
        @finding: "observation", "response", "Spectral peak at " + hz$ + " (+" + fixed$ (.pD, 0) + " dB) without a persistent resonance at that frequency.", "1/12 octave re local median; no resonance candidate within a third of an octave"
    endif
    if .dD <= -6
        fiHasDip = 1
        @hz: .dB
        @finding: "observation", "response", "Deepest dip of the response: " + fixed$ (.dD, 0) + " dB at " + hz$ + ".", "1/12 octave re local median"
        @finding: "interpretation", "response", "A dip often comes from cancellation at this one microphone position and can move with the microphone.", "one position measured"
    endif
endproc

procedure findEnergy
    @getM: "D50"
    if gm <> undefined
        .d$ = fixed$ (gm, 0)
        @getM: "C80"
        .c$ = gm$
        @finding: "observation", "energy", .d$ + " percent of the energy arrives within 50 ms of the direct sound.", "D50 " + .d$ + " percent, C80 " + .c$ + " dB"
    endif
endproc

# ---- what to measure next ------------------------------------------------
procedure findNext
    if fiNoise = 1
        @finding: "suggestion", "next", "Repeat with a longer sweep, more level without distortion, or less background noise to extend the usable decay range.", "limits reported above"
    endif
    if ir_h2 [ch] <> undefined and ir_hNoise [ch] <> undefined
        if ir_h2 [ch] > -30 and ir_h2 [ch] > ir_hNoise [ch] + 6
            @finding: "suggestion", "next", "Repeat at a lower playback level; the loudspeaker distorts.", "2nd harmonic " + fixed$ (ir_h2 [ch], 0) + " dB re direct"
        endif
    endif
    if fiHasMode = 1 or fiHasDip = 1
        @finding: "suggestion", "next", "Move the microphone 0.5 to 1 m and repeat. What stays at the same frequency is less likely to belong to the spot.", "resonances or dips found at one position"
    endif
    if fiHasMode = 1 and modeTabId = 0
        @finding: "suggestion", "next", "Enter the room dimensions under Setup to compare the resonances with the modes of an ideal box.", "no geometry entered"
    endif
    @finding: "suggestion", "next", "For a statement about the whole room, measure several source and microphone positions and compare them.", "one source and one microphone position"
endproc

# ==========================================================================
# 17.  results window
# ==========================================================================
procedure displayResultsMenu
    .open = 1
    .btn = 2
    # one name per list entry, so that no order has to be remembered twice
    while .open = 1
        # kept small: the results are in the Picture window beside it
        beginPause: "Room Acoustic Analyzer - results"
            optionmenu: "View", v_view
                option: "Overview"
                option: "Findings and suggestions"
                option: "Impulse response"
                option: "Frequency response"
                option: "Energy decay"
                option: "Reverberation times"
                option: "Early reflections"
                option: "Spectral decay"
                option: "Waterfall"
                option: "Resonances"
                option: "Room modes"
            optionmenu: "Table", v_table
                option: "Acoustic metrics"
                option: "Reverberation times"
                option: "Response peaks and dips"
                option: "Early reflections"
                option: "Persistent resonances"
                option: "Theoretical room modes"
                option: "Findings with evidence"
                option: "Processing times"
                option: "Frequency response (all points)"
                option: "Energy decay (all points)"
            if nCh > 1
                optionmenu: "Channel", v_ch
                    for .c to nCh
                        option: "Channel " + string$ (chNum# [.c])
                    endfor
            endif
        .c = endPause: "Back", "Show", "Table", "Options", "Play IR", "Use IR", .btn, 1
        if .c = 1
            .open = 0
        else
            v_view = view
            v_table = table
            if nCh > 1
                v_ch = channel
            endif
            @sessionCheck
            if st_done = 0
                .open = 0
                @notify: "Some result objects were removed from the list. Press Run to compute them again."
            elsif .c = 2
                .btn = 2
                @showView
            elsif .c = 3
                .btn = 3
                @showTable
            elsif .c = 4
                @displayOptions
            elsif .c = 5
                selectObject: irnId# [v_ch]
                Play
            elsif .c = 6
                .open = 0
                running = 0
                @useIr
            endif
        endif
    endwhile
endproc

# How results are shown. Nothing here changes a measured value.
procedure displayOptions
    beginPause: "Display options"
        optionmenu: "Response_smoothing", v_smooth
            option: "None (raw)"
            option: "1/3 octave"
            option: "1/6 octave"
            option: "1/12 octave"
        positive: "Response_from_Hz", string$ (v_frLo)
        positive: "Response_to_Hz", string$ (v_frHi)
        optionmenu: "Reflection_window", v_reflWin
            option: "100 ms"
            option: "200 ms"
        optionmenu: "Decay_range", v_decay
            option: "Main range from Setup"
            option: "Low frequencies"
            option: "Whole sweep"
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        v_smooth = response_smoothing
        v_reflWin = reflection_window
        v_decay = decay_range
        if response_to_Hz > response_from_Hz * 2
            v_frLo = response_from_Hz
            v_frHi = response_to_Hz
        endif
        if st_done = 1
            @showView
        endif
    endif
endproc

# Opens a result as a native Table window. The object keeps its name in the
# Objects window; closing the Table window does not remove it.
procedure showTable
    ch = v_ch
    .id = 0
    .no$ = ""
    @progStart: "Table"
    if v_table = 1
        .id = mtId# [ch]
    elsif v_table = 2
        @ensureFor: 6
        .id = rtId# [ch]
    elsif v_table = 3
        .id = pkId# [ch]
        .no$ = "No peak or dip of 3 dB or more was found."
    elsif v_table = 4
        .id = rfId# [ch]
        .no$ = "No reflection event passed the thresholds set under Setup."
    elsif v_table = 5
        @ensureFor: 10
        .id = rsId# [ch]
        .no$ = "No persistent resonance was found."
        if rs_ok [ch] = 0
            .no$ = "Resonances were not evaluated: the response is shorter than 0.6 s."
        endif
    elsif v_table = 6
        @ensureFor: 11
        .id = modeTabId
        .no$ = "Enter length, width and height under Setup > Room geometry to calculate the modes of a rectangular room."
    elsif v_table = 7
        .id = fiId# [ch]
        if .id = 0
            @interpretResults
            .id = fiId# [ch]
        endif
    elsif v_table = 8
        @timesTable
        .id = tmTabId
    elsif v_table = 9
        .id = frId# [ch]
    elsif v_table = 10
        .id = edcId# [ch]
    endif
    ch = v_ch
    .n = 0
    if .id <> 0
        selectObject: .id
        .n = Get number of rows
    endif
    if .n = 0
        @notify: .no$
    elsif interactive = 1
        # an earlier window of the same Table would only be a duplicate
        nocheck editor: .id
        nocheck Close
        nocheck endeditor
        selectObject: .id
        nocheck View & Edit
    endif
endproc

# results that a view or table needs and the last run did not calculate
procedure ensureFor: .view
    .miss = 0
    if .view = 6
        .miss = dBand
    elsif .view = 8 or .view = 9
        .miss = dSpec
        if v_decay = 2
            .miss = dLow
        elsif v_decay = 3
            .miss = dBroad
        endif
    elsif .view = 10
        .miss = max (dRes, dSpec)
    elsif .view = 11 and g_L * g_W * g_H > 0
        .miss = max (dModes, dRes)
    endif
    if .miss = 1
        appendInfoLine: ""
        appendInfoLine: "Calculating what this needs (once):"
        @prog: "start"
        if .view = 6
            @ensureBands
            @validateAll
        elsif .view = 8 or .view = 9
            @ensureMap: v_decay
        elsif .view = 10
            @ensureMap: 1
            @ensureResonances
            @validateAll
        else
            @ensureModes
            @validateAll
        endif
        @prog: "ready"
    endif
    ch = v_ch
endproc

procedure useIr
    ch = v_ch
    .id = irId# [ch]
    @cleanupSession
    selectObject: .id
    .n$ = selected$ ("Sound")
    writeInfoLine: .n$, " is selected."
    appendInfoLine: "Run IR Analysis now to prepare, sculpt or convolve it. No file export is needed."
    appendInfoLine: "t = 0 is the direct arrival; 20 ms before it are included."
    appendInfoLine: "All other Room_ results stay in the object list."
    # leave the selection as the last action of the script
    selectObject: .id
endproc

# Secondary results are calculated when their view is first opened, for all
# channels, and kept until their inputs change.
procedure showView
    ch = v_ch
    @progStart: "View"
    @ensureFor: v_view
    if v_view = 1
        @drawDashboard: 0
        @displaySummary
    elsif v_view = 2
        @drawFindings
    elsif v_view = 3
        @drawImpulseResponse
    elsif v_view = 4
        @drawFrequencyResponse
    elsif v_view = 5
        @drawEnergyDecay
    elsif v_view = 6
        @drawReverberationTimes
    elsif v_view = 7
        @drawEarlyReflections
    elsif v_view = 8
        @drawSpectralDecay
    elsif v_view = 9
        @drawWaterfall
    elsif v_view = 10
        @drawResonances
    elsif v_view = 11
        @drawRoomModes
    endif
    .n$# = { "overview", "findings", "impulse response", "frequency response", "energy decay", "reverberation times", "early reflections", "spectral decay", "waterfall", "resonances", "room modes" }
    @lap: "drawing: " + .n$# [v_view]
endproc

# a panel for something this run did not calculate - not a quality verdict
procedure notCalcPanel: .y1, .y2, .title$, .t$
    @panel: .y1, .y2, 0, 1, 0, 1
    Colour: {0.35, 0.35, 0.35}
    @frame: 7
    Text: 0.5, "centre", 0.5, "half", .t$
    @frame: 6
    Colour: {0.00, 0.00, 0.00}
    Draw inner box
    @ptitle: .title$, ""
endproc

# ==========================================================================
# 18.  text summary
# ==========================================================================
procedure line: .key$, .lab$, .d$
    @getM: .key$
    .u$ = ""
    .s$ = ""
    if mtId# [ch] <> 0
        selectObject: mtId# [ch]
        .r = Search column: "metric", .key$
        if .r > 0
            .u$ = Get value: .r, "unit"
            .s$ = Get value: .r, "status"
        endif
    endif
    @padR: .lab$, 24
    if gm = undefined
        appendInfoLine: "  ", padR$, "N/A — insufficient measurement quality"
    else
        if .u$ = "percent"
            .u$ = "%"
        endif
        if .s$ = "valid"
            .s$ = ""
        endif
        @pad: gm$, 9
        appendInfoLine: "  ", padR$, pad$, " ", .u$, "  ", .d$, " ", .s$
    endif
endproc

procedure displaySummary
    writeInfoLine: "ROOM ACOUSTIC ANALYSIS"
    appendInfoLine: "============================================================="
    appendInfoLine: "Measurement"
    appendInfoLine: "  sweep                 ", s_f0, " - ", s_f1, " Hz, ", s_T, " s, ", s_fs, " Hz, peak ", s_lev, " dBFS"
    appendInfoLine: "  recording             ", recName$, "   ", rec_fs, " Hz, ", rec_nch, " channel(s), ", fixed$ (rec_dur, 2), " s"
    if al_resampled = 1
        appendInfoLine: "                        resampled to ", s_fs, " Hz for analysis"
    endif
    appendInfoLine: "  analysed channel      ", chNum# [ch]
    appendInfoLine: "  alignment             ", al_status$, ", ", fixed$ (al_conf, 0), " dB, ", al_consistent, "/10 sections"
    if al_drift = undefined
        appendInfoLine: "  clock drift           ", al_driftState$
    else
        @fmt: al_drift, 1
        appendInfoLine: "  clock drift           ", fmt$, " ppm, ", al_driftState$
    endif
    appendInfoLine: "  profile               ", profName$ [run_profile]
    appendInfoLine: "  response length       ", fixed$ (ir_end [ch], 2), " s after the direct arrival"
    @fmt: fr_lo [ch], 0
    .a$ = fmt$
    @fmt: fr_hi [ch], 0
    appendInfoLine: "  reliable range        ", .a$, " - ", fmt$, " Hz"
    appendInfoLine: ""
    appendInfoLine: "Quality                 ", q$ [ch]
    for .i to issN [ch]
        appendInfoLine: "  - ", iss$ [ch, .i]
    endfor
    appendInfoLine: ""
    if fiId# [ch] <> 0
        appendInfoLine: "Findings"
        .k$# = { "observation", "interpretation", "limitation", "suggestion" }
        .h$# = { "Measured", "Possible meaning", "Not supported by this measurement", "Useful next measurements" }
        for .q to 4
            selectObject: fiId# [ch]
            .n = Get number of rows
            .first = 1
            for .i to .n
                .a$ = Get value: .i, "kind"
                if .a$ = .k$# [.q]
                    .a$ = Get value: .i, "statement"
                    if .first = 1
                        appendInfoLine: "  ", .h$# [.q]
                        .first = 0
                    endif
                    appendInfoLine: "  - ", .a$
                endif
            endfor
        endfor
        appendInfoLine: ""
    endif
    appendInfoLine: "Broadband"
    @line: "peak_to_noise", "peak-to-noise", ""
    @line: "EDT", "EDT", ""
    @line: "T20", "T20", ""
    @line: "T30", "T30", ""
    @line: "curvature", "curvature T30/T20-1", ""
    @line: "C50", "C50", ""
    @line: "C80", "C80", ""
    @line: "D50", "D50", ""
    @line: "Ts", "centre time Ts", ""
    @line: "energy_0_5ms", "energy 0-5 ms", ""
    @line: "energy_5_50ms", "energy 5-50 ms", ""
    @line: "energy_50_80ms", "energy 50-80 ms", ""
    @line: "energy_after_80ms", "energy after 80 ms", ""
    appendInfoLine: ""
    if rtId# [ch] = 0
        appendInfoLine: "Bands: not calculated (Quick profile)"
    elsif effThird = 1
        appendInfoLine: "Third-octave bands (Praat Hann filters, comparative)"
    else
        appendInfoLine: "Octave bands (Praat Hann filters, comparative)"
    endif
    if rtId# [ch] <> 0
        appendInfoLine: "     Hz      EDT      T20      T30      C50      C80   noise     status"
        selectObject: rtId# [ch]
        .n = Get number of rows
        .cn$# = { "band_Hz", "EDT_s", "T20_s", "T30_s", "C50_dB", "C80_dB", "peak_to_noise_dB" }
        .w# = { 7, 9, 9, 9, 9, 9, 8 }
        for .i to .n
            .l$ = ""
            for .q to 7
                .v$ = Get value: .i, .cn$# [.q]
                @pad: .v$, .w# [.q]
                .l$ = .l$ + pad$
            endfor
            .v$ = Get value: .i, "status"
            appendInfoLine: .l$, "     ", .v$
        endfor
    endif
    appendInfoLine: ""
    appendInfoLine: "Early reflections (level re direct sound)"
    selectObject: rfId# [ch]
    .n = Get number of rows
    if .n = 0
        appendInfoLine: "  none above ", r_min, " dB stands out of its surroundings"
    else
        appendInfoLine: "    no.   delay ms   level dB   excess path m"
        for .i to min (.n, 12)
            .a$ = Get value: .i, "reflection"
            .b$ = Get value: .i, "delay_ms"
            .c$ = Get value: .i, "level_dB"
            .d$ = Get value: .i, "excess_path_m"
            @pad: .a$, 6
            .a$ = pad$
            @pad: .b$, 11
            .b$ = pad$
            @pad: .c$, 11
            .c$ = pad$
            @pad: .d$, 16
            appendInfoLine: .a$, .b$, .c$, pad$
        endfor
        if .n > 12
            appendInfoLine: "    ... ", .n - 12, " more in the table"
        endif
        appendInfoLine: "  Excess path = extra distance travelled, not the distance to a wall."
    endif
    appendInfoLine: ""
    appendInfoLine: "Candidate persistent resonances"
    .n = 0
    if rsId# [ch] <> 0
        selectObject: rsId# [ch]
        .n = Get number of rows
    endif
    if rsId# [ch] = 0
        appendInfoLine: "  not calculated (Quick profile)"
    elsif rs_ok [ch] = 0
        appendInfoLine: "  not evaluated: less than 0.6 s of response"
    elsif .n = 0
        appendInfoLine: "  none found below ", fixed$ (min (2000, dc_hi), 0), " Hz"
    else
        appendInfoLine: "       Hz   decay s   around s   late dB   confidence"
        for .i to .n
            .a$ = Get value: .i, "frequency_Hz"
            .b$ = Get value: .i, "decay_time_s"
            .c$ = Get value: .i, "neighbourhood_s"
            .d$ = Get value: .i, "late_prominence_dB"
            .f$ = Get value: .i, "confidence"
            @pad: .a$, 9
            .a$ = pad$
            @pad: .b$, 10
            .b$ = pad$
            @pad: .c$, 11
            .c$ = pad$
            @pad: .d$, 10
            appendInfoLine: .a$, .b$, .c$, pad$, "   ", .f$
        endfor
        appendInfoLine: "  Candidates only. Loudspeaker, furniture and position produce these too."
    endif
    if modeTabId <> 0
        selectObject: modeTabId
        .n = Get number of rows
        appendInfoLine: ""
        appendInfoLine: "Theoretical room   ", g_L, " x ", g_W, " x ", g_H, " m, ", g_temp, " C, ", fixed$ (md_V, 1), " m3"
        appendInfoLine: "  ", .n, " modes up to ", fixed$ (md_fMax, 0), " Hz (see Room_Theoretical_Modes)"
        if md_capped = 1
            appendInfoLine: "  limit lowered from ", g_fMax, " Hz to keep the list below about 1500 modes"
        endif
        @fmt: md_schroeder, 0
        appendInfoLine: "  Schroeder frequency   ", fmt$, " Hz, from ", rt_midSrc$ [1]
        appendInfoLine: "  Rigid empty box: ignores furniture, openings, absorption and odd shapes."
    endif
    if diagId <> 0
        appendInfoLine: ""
        appendInfoLine: "Diagnostics (Advanced profile)"
        appendInfoLine: "       from        to    lag ms   conf. dB   sweep section"
        selectObject: diagId
        .n = Get number of rows
        for .i to .n
            .a$ = Get value: .i, "low_Hz"
            .b$ = Get value: .i, "high_Hz"
            .c$ = Get value: .i, "lag_ms"
            .d$ = Get value: .i, "confidence_dB"
            .f$ = Get value: .i, "state"
            @pad: .a$, 11
            .l$ = pad$
            @pad: .b$, 10
            .l$ = .l$ + pad$
            @pad: .c$, 10
            .l$ = .l$ + pad$
            @pad: .d$, 11
            appendInfoLine: .l$, pad$, "   ", .f$
        endfor
        @fmt: al_driftRough, 0
        .a$ = fmt$
        @fmt: al_driftSpread, 0
        appendInfoLine: "  drift from sections   ", .a$, " ppm, scatter ", fmt$, " ppm"
        if df_evals > 0
            appendInfoLine: "  exhaustive search     ", df_evals, " evaluations"
        endif
        @fmt: ir_h2 [ch], 1
        .a$ = fmt$
        @fmt: ir_h3 [ch], 1
        appendInfoLine: "  2nd / 3rd harmonic    ", .a$, " / ", fmt$, " dB re direct"
        @fmt: ir_preDb [ch], 1
        appendInfoLine: "  before the direct     ", fmt$, " dB re direct"
        appendInfoLine: "  inverse filter        ", dc_N, " samples, ", a_regDb, " dB regularization"
    endif
    if tmN > 0
        appendInfoLine: ""
        appendInfoLine: "Processing times (all of them: Table > Processing times)"
        .op$ = ""
        .sum = 0
        for .i to tmN
            if tmA$ [.i] = "Load" or tmA$ [.i] = "Run"
                .s$ = tmB$ [.i]
                if tmC [.i] > 0
                    .s$ = .s$ + ", channel " + string$ (tmC [.i])
                endif
                @padR: tmA$ [.i] + "   " + .s$, 46
                @fmt: tmD [.i], 2
                @pad: fmt$, 7
                if tmE$ [.i] = "kept"
                    appendInfoLine: "  ", padR$, "   kept"
                else
                    appendInfoLine: "  ", padR$, pad$, " s"
                endif
            endif
        endfor
        if tFirst <> undefined and tRun <> undefined
            appendInfoLine: "  Overview on screen after ", fixed$ (tFirst, 1), " s, complete after ", fixed$ (tRun, 1), " s."
        endif
    endif
    appendInfoLine: ""
    appendInfoLine: "Limits"
    appendInfoLine: "  One source and one microphone position; includes loudspeaker and microphone."
    appendInfoLine: "  Uncalibrated: no sound pressure level, strength or STI."
    appendInfoLine: "  Bands are not IEC 61260 and nothing here claims ISO 3382 conformance."
    if rt_mid [ch] <> undefined
        appendInfoLine: "  At low frequencies single modes, not a diffuse field, may set the decay."
    endif
endproc

# ==========================================================================
# 19.  drawing
# ==========================================================================
# Order inside every block: Font size, Select inner viewport, Axes, draw.
# Praat derives the margins from the font size, and Text and Draw inner box
# move the drawing frame, so the frame is selected again after each.
procedure canvas: .h, .title$, .sub$
    canvasH = .h
    @side: 0
    Erase all
    Solid line
    Line width: 1
    Font size: 10
    Select inner viewport: 0, cvW, 0, .h
    Axes: 0, 1, 0, 1
    Paint rectangle: {1.00, 1.00, 1.00}, 0, 1, 0, 1
    Colour: {0.00, 0.00, 0.00}
    Font size: 13
    Select inner viewport: pn_x1, pn_x2, 0.15, 0.55
    Axes: 0, 1, 0, 1
    @san: .title$
    Text: 0, "left", 0.68, "half", "##" + san$ + "##"
    Font size: 7
    Select inner viewport: pn_x1, pn_x2, 0.15, 0.55
    Axes: 0, 1, 0, 1
    if .sub$ = ""
        .sub$ = recName$
        if nCh > 1
            .sub$ = .sub$ + "     channel " + string$ (chNum# [ch])
        endif
        .sub$ = .sub$ + "     sweep " + string$ (s_f0) + " - " + string$ (s_f1) + " Hz, " + string$ (s_T) + " s     quality: " + q$ [ch]
    endif
    @san: .sub$
    Text: 0, "left", 0.10, "half", san$
endproc

# generated labels must not trigger Picture-window markup
procedure san: .s$
    san$ = replace$ (.s$, "\", "/", 0)
    san$ = replace$ (san$, "_", "\_ ", 0)
    san$ = replace$ (san$, "%", "\% ", 0)
    san$ = replace$ (san$, "^", "\^ ", 0)
endproc

# horizontal extent of the next panels: 0 whole width, 1 left, 2 right half
procedure side: .k
    pn_x1 = 0.6
    pn_x2 = cvW - 0.3
    pn_tx = 8
    if .k = 1
        pn_x2 = (0.3 + cvW) / 2 - 0.2
        pn_tx = 5
    elsif .k = 2
        pn_x1 = (0.3 + cvW) / 2 + 0.35
        pn_tx = 5
    endif
endproc

procedure panel: .y1, .y2, .xa, .xb, .ya, .yb
    pn_y1 = .y1
    pn_y2 = .y2
    pn_xa = .xa
    pn_xb = .xb
    pn_ya = .ya
    pn_yb = .yb
    @frame: 7
    Paint rectangle: {0.97, 0.97, 0.97}, .xa, .xb, .ya, .yb
endproc

procedure frame: .fs
    Font size: .fs
    Select inner viewport: pn_x1, pn_x2, pn_y1, pn_y2
    Axes: pn_xa, pn_xb, pn_ya, pn_yb
endproc

procedure ptitle: .l$, .r$
    Colour: {0.00, 0.00, 0.00}
    Font size: 7
    Select inner viewport: pn_x1, pn_x2, pn_y1, pn_y2
    Axes: 0, 1, 0, 1
    .y = 1 + 0.05 / (pn_y2 - pn_y1)
    Text: 0, "left", .y, "bottom", "##" + .l$ + "##"
    Font size: 6
    Select inner viewport: pn_x1, pn_x2, pn_y1, pn_y2
    Axes: 0, 1, 0, 1
    Text: 1, "right", .y, "bottom", .r$
endproc

# box, then marks on linear axes; step 0 leaves an axis bare
procedure axesLin: .xs, .ys, .xl$
    Colour: {0.00, 0.00, 0.00}
    Solid line
    Line width: 1
    @frame: 6
    Draw inner box
    @frame: 6
    if .xs > 0
        Marks bottom every: 1, .xs, "yes", "yes", "no"
    endif
    @frame: 6
    if .ys > 0
        Marks left every: 1, .ys, "yes", "yes", "no"
    endif
    if .xl$ <> ""
        @frame: 6
        Text bottom: "yes", .xl$
    endif
endproc

procedure axesLogX: .ys, .xl$
    @axesLin: 0, .ys, .xl$
    @frame: 6
    .t# = { 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000 }
    for .i to size (.t#)
        .x = log10 (.t# [.i])
        if .x >= pn_xa - 1e-6 and .x <= pn_xb + 1e-6
            @freqLabel: .t# [.i]
            One mark bottom: .x, "no", "yes", "no", freqLabel$
        endif
    endfor
endproc

procedure axesLogY: .xs, .xl$
    @axesLin: .xs, 0, .xl$
    @frame: 6
    .t# = { 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000 }
    for .i to size (.t#)
        .y = log10 (.t# [.i])
        if .y >= pn_ya - 1e-6 and .y <= pn_yb + 1e-6
            @freqLabel: .t# [.i]
            One mark left: .y, "no", "yes", "no", freqLabel$
        endif
    endfor
endproc

# polyline clamped to the panel; undefined values break the line
# One curve, drawn as one Sound. A command per line segment would raise the
# Picture window each time, thousands of times per view. The x values must
# be evenly spaced; undefined values interrupt the curve.
procedure poly: .x#, .y#
    .n = size (.x#)
    if .n > 1
        crY# = .y#
        crLo = pn_ya
        crHi = pn_yb
        .dx = (.x# [.n] - .x# [1]) / (.n - 1)
        .s = Create Sound from formula: "raaCurve", 1, .x# [1] - .dx / 2, .x# [.n] + .dx / 2, 1 / .dx,
        ... "if crY# [col] = undefined then -1e9 else max (crLo, min (crHi, crY# [col])) fi"
        Draw where: pn_xa, pn_xb, pn_ya, pn_yb, "no", "Curve", "self > -1e8"
        removeObject: .s
    endif
endproc

procedure strip: .y1, .y2
    pn_y1 = .y1
    pn_y2 = .y2
    pn_xa = 0
    pn_xb = 1
    pn_ya = 0
    pn_yb = 1
    @frame: 7
    Paint rectangle: {0.94, 0.94, 0.94}, 0, 1, 0, 1
    Colour: {0.00, 0.00, 0.00}
    Draw inner box
    @frame: 7
endproc

procedure stripText: .x, .y, .s$
    @frame: 7
    @san: .s$
    Text: .x, "left", .y, "half", san$
endproc

procedure stripHead: .s$
    @frame: 7
    Text: 0.02, "left", 1 - 0.14 / (pn_y2 - pn_y1), "half", "##" + .s$ + "##"
endproc

procedure endCanvas
    # the whole page is the last selection, as everywhere in AudioTools, so
    # that copying or saving the picture takes exactly this canvas
    Select outer viewport: 0, cvW, 0, canvasH
    Font size: 10
    Line width: 1
    Colour: {0.00, 0.00, 0.00}
endproc

procedure mtext: .key$, .lab$, .u$
    @getM: .key$
    mtext$ = .lab$ + "   " + gm$
    if gm <> undefined
        mtext$ = mtext$ + " " + .u$
    endif
endproc

# ---- impulse response ----------------------------------------------------
procedure waveform: .y1, .y2, .t1, .t2, .title$, .right$
    selectObject: irId# [ch]
    .hi = Get maximum: .t1, .t2, "None"
    .lo = Get minimum: .t1, .t2, "None"
    .m = 1.08 * max (.hi, -.lo)
    @panel: .y1, .y2, .t1, .t2, -.m, .m
    Colour: {0.75, 0.75, 0.75}
    Draw line: .t1, 0, .t2, 0
    Colour: {0.20, 0.40, 0.80}
    selectObject: irId# [ch]
    @frame: 7
    Draw: .t1, .t2, -.m, .m, "no", "Curve"
    @frame: 7
    Colour: {0.85, 0.20, 0.20}
    Dashed line
    Line width: 1.5
    Draw line: 0, -.m, 0, .m
    Line width: 1
    Solid line
    @niceStep: .t2 - .t1, pn_tx
    .xs = ns_v
    @niceStep: 2 * .m, 4
    @axesLin: .xs, ns_v, ""
    @ptitle: .title$, .right$
endproc

procedure decayShowTime
    # follows the decay, not the file length
    # one read per result, kept for the other views
    if dv_key <> edcMat# [ch]
        dv_key = edcMat# [ch]
        selectObject: dv_key
        .a## = Get all values
        dv_t# = col# (.a##, 1)
        dv_l# = col# (.a##, 2)
        dv_e# = col# (.a##, 3)
        dv_60 = 0.1
        .i = size (dv_t#)
        .go = 1
        while .go = 1 and .i > 0
            if dv_e# [.i] <> undefined
                if dv_e# [.i] > -60
                    dv_60 = dv_t# [.i]
                    .go = 0
                endif
            endif
            .i = .i - 1
        endwhile
    endif
    dv_show = dv_60
    dv_show = max (dv_show * 1.25, dk_cross [ch] * 1.1)
    dv_show = max (0.12, min (ir_end [ch], dv_show))
endproc

procedure drawImpulseResponse
    @decayShowTime
    @canvas: 7.4, "Impulse response", ""
    @waveform: 0.95, 2.25, -0.01, dv_show, "Whole response", "red = direct arrival, t = 0 s"
    @waveform: 2.80, 4.10, -0.005, 0.1, "First 100 ms", "time in s"
    @levelPanel: 4.65, 6.15
    @strip: 6.65, 7.25
    @fmt: ir_peak [ch], 4
    @stripText: 0.02, 0.72, "peak amplitude   " + fmt$
    @mtext: "peak_to_noise", "peak-to-noise", "dB"
    @stripText: 0.02, 0.28, mtext$
    @mtext: "energy_0_5ms", "energy 0-5 ms", "%"
    @stripText: 0.30, 0.72, mtext$
    @mtext: "energy_5_50ms", "5-50 ms", "%"
    @stripText: 0.30, 0.28, mtext$
    @mtext: "energy_50_80ms", "50-80 ms", "%"
    @stripText: 0.55, 0.72, mtext$
    @mtext: "energy_after_80ms", "after 80 ms", "%"
    @stripText: 0.55, 0.28, mtext$
    @stripText: 0.78, 0.72, "truncation   " + fixed$ (1000 * dk_cross [ch], 0) + " ms"
    @fmt: ir_h2 [ch], 0
    @stripText: 0.78, 0.28, "2nd harmonic   " + fmt$ + " dB"
    @endCanvas
endproc

procedure levelPanel: .y1, .y2
    .lo = -80
    if dk_noise [ch] <> undefined
        .lo = max (-110, min (-50, 10 * floor ((dk_noise [ch] - 12) / 10)))
    endif
    @panel: .y1, .y2, 0, dv_show, .lo, 5
    Colour: {0.35, 0.35, 0.35}
    @poly: dv_t#, dv_l#
    @noiseLines: .lo
    @niceStep: dv_show, pn_tx
    .xs = ns_v
    @axesLin: .xs, 20, "time (s)"
    @ptitle: "Level in 1 ms steps (dB re peak)", "red = noise floor     blue = truncation point"
endproc

procedure noiseLines: .lo
    if dk_noise [ch] <> undefined
        if dk_noise [ch] > .lo
            Colour: {0.85, 0.20, 0.20}
            Dashed line
            Line width: 1.5
            Draw line: 0, dk_noise [ch], pn_xb, dk_noise [ch]
        endif
    endif
    if dk_cross [ch] < pn_xb
        Colour: {0.20, 0.40, 0.80}
        Dotted line
        Line width: 2
        Draw line: dk_cross [ch], pn_ya, dk_cross [ch], pn_yb
    endif
    Line width: 1
    Solid line
endproc

# ---- frequency response --------------------------------------------------
procedure responsePanel: .y1, .y2, .f1, .f2, .sm, .full
    .c$# = { "raw_dB", "smooth_3_dB", "smooth_6_dB", "smooth_12_dB" }
    @column: frId# [ch], "frequency_Hz"
    .f# = column#
    @column: frId# [ch], .c$# [.sm]
    .s# = column#
    @column: frId# [ch], "smooth_12_dB"
    .r# = column#
    @column: frId# [ch], "baseline_dB"
    .b# = column#
    @column: frId# [ch], "noise_dB"
    .n# = column#
    .m = size (.f#)
    .x# = zero# (.m)
    .hi = -1e30
    .lo = 1e30
    for .i to .m
        .x# [.i] = log10 (.f# [.i])
        if .f# [.i] >= max (.f1, dc_lo) and .f# [.i] <= min (.f2, dc_hi)
            .hi = max (.hi, .r# [.i])
            .lo = min (.lo, .r# [.i])
        endif
    endfor
    if .hi < .lo
        .hi = 0
        .lo = -40
    endif
    .top = 10 * ceiling ((.hi + 4) / 10)
    .bot = min (.top - 40, 10 * floor ((.lo - 4) / 10))
    .bot = max (.top - 90, .bot)
    @panel: .y1, .y2, log10 (.f1), log10 (.f2), .bot, .top
    rp_top = .top
    rp_bot = .bot
    # unreliable regions, from the validity column
    selectObject: frId# [ch]
    .start = 0
    for .i to .m
        .v$ = Get value: .i, "valid"
        .bad = 0
        if .v$ = "no"
            .bad = 1
        endif
        if .bad = 1 and .start = 0
            .start = .i
        endif
        if .start > 0 and (.bad = 0 or .i = .m)
            .p = max (pn_xa, .x# [.start])
            .q = min (pn_xb, .x# [.i])
            if .q > .p
                Paint rectangle: {0.88, 0.88, 0.88}, .p, .q, .bot, .top
            endif
            .start = 0
        endif
    endfor
    if .x# [1] > pn_xa
        Paint rectangle: {0.88, 0.88, 0.88}, pn_xa, .x# [1], .bot, .top
    endif
    if .x# [.m] < pn_xb
        Paint rectangle: {0.88, 0.88, 0.88}, .x# [.m], pn_xb, .bot, .top
    endif
    if .sm = 1 or .full = 1
        @rawCurve
        @frame: 7
    endif
    if .full = 1
        Colour: {0.90, 0.60, 0.20}
        Line width: 1
        @poly: .x#, .b#
        Colour: {0.85, 0.20, 0.20}
        Dashed line
        @poly: .x#, .n#
        Solid line
    endif
    if .sm > 1
        Colour: {0.20, 0.40, 0.80}
        Line width: 1.5
        @poly: .x#, .s#
        Line width: 1
    endif
endproc

# every spectrum bin contributes: one vertical min-max stroke per column
procedure rawCurve
    # the columns depend on the spectrum and the frequency range only
    .key$ = string$ (tfId# [ch]) + " " + string$ (pn_xa) + " " + string$ (pn_xb)
    if .key$ <> rcKey$
        @rawColumns
        rcKey$ = .key$
    endif
    Colour: {0.65, 0.65, 0.65}
    @poly: rcX#, rcY#
endproc

procedure rawColumns
    selectObject: tfId# [ch]
    .df = Get bin width
    .m = To Matrix
    Formula: "if row = 1 then 10 * log10 (max (1e-30, self ^ 2 + self [2, col] ^ 2)) else 0 fi"
    .a## = Get all values
    removeObject: .m
    .n = numberOfColumns (.a##)
    .cols = 700
    # two points per column, maximum then minimum
    .x# = zero# (2 * .cols)
    .y# = zero# (2 * .cols)
    .w = (pn_xb - pn_xa) / .cols
    for .c to .cols
        .xl = pn_xa + .w * (.c - 1)
        .x# [2 * .c - 1] = .xl + 0.25 * .w
        .x# [2 * .c] = .xl + 0.75 * .w
        .b1 = max (2, ceiling (10 ^ .xl / .df) + 1)
        .b2 = min (.n - 1, floor (10 ^ (.xl + .w) / .df) + 1)
        .hi = undefined
        .lo = undefined
        if .b2 >= .b1
            .hi = -1e30
            .lo = 1e30
            for .b from .b1 to .b2
                .v = .a## [1, .b]
                if .v > .hi
                    .hi = .v
                endif
                if .v < .lo
                    .lo = .v
                endif
            endfor
            .last = .lo
        elsif .c > 1
            # sparse bins at low frequencies: hold the last value
            .hi = .last
            .lo = .last
        endif
        if .c = 1 and .hi = undefined
            .last = undefined
        endif
        .y# [2 * .c - 1] = .hi
        .y# [2 * .c] = .lo
    endfor
    rcX# = .x#
    rcY# = .y#
endproc

procedure drawFrequencyResponse
    .n$# = { "raw", "1/3 octave", "1/6 octave", "1/12 octave" }
    .f1 = max (10, v_frLo)
    .f2 = min (s_fs / 2, v_frHi)
    @canvas: 7.3, "Frequency response", ""
    @responsePanel: 0.95, 4.55, .f1, .f2, v_smooth, 1
    # strongest peaks and dips, marked on the 1/12-octave curve
    @peakList
    for .i to pl_n
        .x = log10 (pl_f [.i])
        if .x > pn_xa and .x < pn_xb
            .y = max (pn_ya, min (pn_yb, pl_y [.i]))
            if pl_d [.i] > 0
                Paint circle (mm): {0.85, 0.20, 0.20}, .x, .y, 0.8
            else
                Paint circle (mm): {0.10, 0.60, 0.30}, .x, .y, 0.8
            endif
        endif
    endfor
    @axesLogX: 10, "frequency (Hz)"
    @ptitle: "Loudspeaker + room + microphone (dB, relative)", "grey = raw   blue = " + .n$# [v_smooth] + "   orange = local median   red dashed = noise   shaded = unreliable"
    @strip: 5.20, 7.15
    @stripHead: "Largest deviations of the 1/12-octave curve from its local median"
    .np = 0
    .nd = 0
    for .i to pl_n
        @fmt: pl_f [.i], 0
        .s$ = fmt$ + " Hz   "
        @fmt: pl_d [.i], 1
        if pl_d [.i] > 0
            if .np < 6
                .np = .np + 1
                @stripText: 0.02, 0.82 - 0.11 * .np, "peak   " + .s$ + "+" + fmt$ + " dB"
            endif
        elsif .nd < 6
            .nd = .nd + 1
            @stripText: 0.32, 0.82 - 0.11 * .nd, "dip   " + .s$ + fmt$ + " dB"
        endif
    endfor
    if pl_n = 0
        @stripText: 0.02, 0.70, "none of 3 dB or more"
    endif
    @fmt: fr_lo [ch], 0
    .a$ = fmt$
    @fmt: fr_hi [ch], 0
    @stripText: 0.60, 0.71, "reliable range   " + .a$ + " - " + fmt$ + " Hz"
    @stripText: 0.60, 0.60, "red dots = peaks, green dots = dips"
    @stripText: 0.60, 0.49, "A peak here is not proof of a room mode:"
    @stripText: 0.60, 0.38, "loudspeaker, microphone, interference and"
    @stripText: 0.60, 0.27, "position shape this curve as well."
    @endCanvas
endproc

# the twelve largest deviations
procedure peakList
    pl_n = 0
    selectObject: pkId# [ch]
    .n = Get number of rows
    if .n > 0
        @column: pkId# [ch], "frequency_Hz"
        .f# = column#
        @column: pkId# [ch], "level_dB"
        .y# = column#
        @column: pkId# [ch], "re_baseline_dB"
        .d# = column#
        .u# = zero# (.n)
        .np = 0
        .nd = 0
        for .k to .n
            .b = 0
            for .i to .n
                if .u# [.i] = 0
                    if .b = 0
                        .b = .i
                    elsif abs (.d# [.i]) > abs (.d# [.b])
                        .b = .i
                    endif
                endif
            endfor
            .u# [.b] = 1
            .take = 0
            if .d# [.b] > 0 and .np < 6
                .np = .np + 1
                .take = 1
            elsif .d# [.b] < 0 and .nd < 6
                .nd = .nd + 1
                .take = 1
            endif
            if .take = 1
                pl_n = pl_n + 1
                pl_f [pl_n] = .f# [.b]
                pl_y [pl_n] = .y# [.b]
                pl_d [pl_n] = .d# [.b]
            endif
        endfor
    endif
endproc

# ---- energy decay --------------------------------------------------------
procedure decayPanel: .y1, .y2, .xl$
    @panel: .y1, .y2, 0, dv_show, -75, 5
    Colour: {0.75, 0.75, 0.75}
    Dotted line
    for .i to 4
        .y = -5
        if .i = 2
            .y = -10
        elsif .i = 3
            .y = -25
        elsif .i = 4
            .y = -35
        endif
        Draw line: 0, .y, dv_show, .y
    endfor
    Solid line
    Colour: {0.75, 0.75, 0.75}
    @poly: dv_t#, dv_l#
    Colour: {0.20, 0.40, 0.80}
    Line width: 1.5
    @poly: dv_t#, dv_e#
    if dk_t30Ok [ch] = 1
        Colour: {0.85, 0.20, 0.20}
        @fitLine: 3
    endif
    if dk_t20Ok [ch] = 1
        Colour: {0.10, 0.60, 0.30}
        @fitLine: 2
    endif
    if dk_edtOk [ch] = 1
        Colour: {0.90, 0.60, 0.20}
        @fitLine: 1
    endif
    Line width: 1
    @noiseLines: -75
    @niceStep: dv_show, pn_tx
    .xs = ns_v
    @axesLin: .xs, 10, .xl$
endproc

procedure fitLine: .q
    .s = dk_s [ch, .q]
    if .s <> undefined
        .a = dk_a [ch, .q]
        .b = min (pn_xb, dk_b [ch, .q])
        Draw line: .a, min (5, dk_i [ch, .q] + .s * .a), .b, max (-75, dk_i [ch, .q] + .s * .b)
    endif
endproc

procedure fitText: .key$
    @getM: .key$
    .v$ = gm$
    .ok = 0
    if gm <> undefined
        .ok = 1
    endif
    @getM: .key$ + "_r2"
    if .ok = 1
        fitText$ = .key$ + "   " + .v$ + " s     r2 " + gm$
    else
        fitText$ = .key$ + "   N/A — insufficient measurement quality"
    endif
endproc

procedure drawEnergyDecay
    @decayShowTime
    @canvas: 6.4, "Energy decay", ""
    @decayPanel: 0.95, 4.45, "time after the direct arrival (s)"
    @ptitle: "Schroeder decay curve (dB)", "blue = EDC   grey = 1 ms level   orange EDT   green T20   red T30   dashed = noise   dotted = truncation"
    @strip: 5.10, 6.25
    @fitText: "EDT"
    @stripText: 0.02, 0.82, fitText$
    @fitText: "T20"
    @stripText: 0.02, 0.60, fitText$
    @fitText: "T30"
    @stripText: 0.02, 0.38, fitText$
    @mtext: "curvature", "curvature", "%"
    @stripText: 0.02, 0.16, mtext$
    @mtext: "peak_to_noise", "peak-to-noise", "dB"
    @stripText: 0.52, 0.82, mtext$
    .s$ = "truncation   " + fixed$ (1000 * dk_cross [ch], 0) + " ms, "
    if dk_lu [ch] = 1
        .s$ = .s$ + "Lundeby crosspoint"
    else
        .s$ = .s$ + "fallback"
    endif
    @stripText: 0.52, 0.60, .s$
    if a_noise = 1
        @stripText: 0.52, 0.38, "noise subtracted, lost tail compensated (Chu)"
    else
        @stripText: 0.52, 0.38, "no noise compensation"
    endif
    @stripText: 0.52, 0.16, "times are extrapolated to a 60 dB decay"
    @endCanvas
endproc

# ---- reverberation times by band -----------------------------------------
procedure bandPanel: .y1, .y2, .xl$
    @column: rtId# [ch], "EDT_s"
    .v1# = column#
    @column: rtId# [ch], "T20_s"
    .v2# = column#
    @column: rtId# [ch], "T30_s"
    .v3# = column#
    .n = size (.v1#)
    .top = 0
    for .i to .n
        if .v1# [.i] <> undefined
            .top = max (.top, .v1# [.i])
        endif
        if .v2# [.i] <> undefined
            .top = max (.top, .v2# [.i])
        endif
        if .v3# [.i] <> undefined
            .top = max (.top, .v3# [.i])
        endif
    endfor
    if .top <= 0
        .top = 1
    endif
    .top = .top * 1.2
    @panel: .y1, .y2, 0.5, .n + 0.5, 0, .top
    for .i to .n
        if .v1# [.i] = undefined and .v2# [.i] = undefined and .v3# [.i] = undefined
            Paint rectangle: {0.88, 0.88, 0.88}, .i - 0.5, .i + 0.5, 0, .top
        endif
        if .v1# [.i] <> undefined
            Paint rectangle: {0.90, 0.60, 0.20}, .i - 0.36, .i - 0.14, 0, .v1# [.i]
        endif
        if .v2# [.i] <> undefined
            Paint rectangle: {0.10, 0.60, 0.30}, .i - 0.11, .i + 0.11, 0, .v2# [.i]
        endif
        if .v3# [.i] <> undefined
            Paint rectangle: {0.20, 0.40, 0.80}, .i + 0.14, .i + 0.36, 0, .v3# [.i]
        endif
    endfor
    if rt_mid [ch] <> undefined
        Colour: {0.35, 0.35, 0.35}
        Dashed line
        Draw line: 0.5, rt_mid [ch], .n + 0.5, rt_mid [ch]
        Solid line
    endif
    Colour: {0.00, 0.00, 0.00}
    @frame: 6
    for .i to .n
        if .v1# [.i] = undefined and .v2# [.i] = undefined and .v3# [.i] = undefined
            @frame: 6
            Text: .i, "centre", 0.04 * .top, "bottom", "N/A"
        endif
    endfor
    @niceStep: .top, 5
    @axesLin: 0, ns_v, .xl$
    for .i to .n
        selectObject: rtId# [ch]
        .f = Get value: .i, "band_Hz"
        @freqLabel: .f
        @frame: 6
        if .n <= 12 or .i mod 3 = 2 or (pn_tx = 8 and .n <= 27 and cvDash = 0)
            One mark bottom: .i, "no", "yes", "no", freqLabel$
        endif
    endfor
endproc

procedure drawReverberationTimes
    @canvas: 7.6, "Reverberation time by band", ""
    @bandPanel: 0.95, 3.35, "band centre (Hz)"
    @ptitle: "Decay times (s)", "orange = EDT   green = T20   blue = T30   dashed = mid-frequency value   shaded = not measurable"
    # regression quality, as the ISO nonlinearity 1000 (1 - r2)
    @column: rtId# [ch], "T20_r2"
    .a# = column#
    @column: rtId# [ch], "T30_r2"
    .b# = column#
    .n = size (.a#)
    @panel: 3.95, 4.95, 0.5, .n + 0.5, 0, 30
    Colour: {0.75, 0.75, 0.75}
    Dotted line
    Draw line: 0.5, 10, .n + 0.5, 10
    Solid line
    for .i to .n
        if .a# [.i] <> undefined
            Paint rectangle: {0.10, 0.60, 0.30}, .i - 0.11, .i + 0.11, 0, max (0.4, min (30, 1000 * (1 - .a# [.i])))
        endif
        if .b# [.i] <> undefined
            Paint rectangle: {0.20, 0.40, 0.80}, .i + 0.14, .i + 0.36, 0, max (0.4, min (30, 1000 * (1 - .b# [.i])))
        endif
    endfor
    @axesLin: 0, 10, ""
    @ptitle: "Curvature of the decay, 1000 (1 - r2)", "above 10 (dotted) the decay is not a straight line"
    @strip: 5.35, 7.45
    @stripHead: "Bands that differ from the mid-frequency value"
    .k = 0
    selectObject: rtId# [ch]
    for .i to .n
        selectObject: rtId# [ch]
        .v = Get value: .i, "T30_s"
        if .v = undefined
            .v = Get value: .i, "T20_s"
        endif
        .f$ = Get value: .i, "band_Hz"
        if .v <> undefined and rt_mid [ch] <> undefined and .k < 7
            .r = .v / rt_mid [ch]
            if .r >= 1.25 or .r <= 0.8
                .k = .k + 1
                .w$ = "longer"
                if .r < 1
                    .w$ = "shorter"
                endif
                @stripText: 0.02, 0.84 - 0.1 * .k, .f$ + " Hz   " + fixed$ (.v, 2) + " s, " + fixed$ (100 * abs (.r - 1), 0) + " percent " + .w$
            endif
        endif
    endfor
    if rt_mid [ch] = undefined
        @stripText: 0.02, 0.74, "no reliable mid-frequency value to compare with"
    elsif .k = 0
        @stripText: 0.02, 0.74, "none by more than 25 percent"
    endif
    .k = 0
    @stripText: 0.50, 0.74, "Bands without a T30"
    for .i to .n
        selectObject: rtId# [ch]
        .s$ = Get value: .i, "status"
        .f$ = Get value: .i, "band_Hz"
        if .s$ <> "valid" and .k < 6
            .k = .k + 1
            @stripText: 0.52, 0.74 - 0.1 * .k, .f$ + " Hz   " + .s$
        endif
    endfor
    if .k = 0
        @stripText: 0.52, 0.64, "none"
    endif
    @endCanvas
endproc

# ---- early reflections ---------------------------------------------------
procedure etcPanel: .y1, .y2, .tMax, .xl$
    selectObject: etcId# [ch]
    .x1 = Get time from sample number: 1
    .m = Down to Matrix
    .a## = Get all values
    .v# = row# (.a##, 1)
    removeObject: .m
    .n = size (.v#)
    @panel: .y1, .y2, -3, .tMax, -50, 5
    Colour: {0.75, 0.75, 0.75}
    Dotted line
    Draw line: -3, r_min, .tMax, r_min
    Solid line
    # peak-hold per column, so no arrival disappears between pixels
    .cols = 900
    .x# = zero# (.cols)
    .y# = zero# (.cols)
    for .c to .cols
        .ta = -3 + (.tMax + 3) * (.c - 1) / .cols
        .tb = -3 + (.tMax + 3) * .c / .cols
        .i1 = max (1, ceiling ((.ta / 1000 + et_dir [ch] - .x1) * s_fs) + 1)
        .i2 = min (.n, floor ((.tb / 1000 + et_dir [ch] - .x1) * s_fs) + 1)
        .p = 1e-12
        if .i2 >= .i1
            for .i from .i1 to .i2
                if .v# [.i] > .p
                    .p = .v# [.i]
                endif
            endfor
        endif
        .x# [.c] = (.ta + .tb) / 2
        .y# [.c] = 10 * log10 (.p)
    endfor
    Colour: {0.35, 0.35, 0.35}
    @poly: .x#, .y#
    selectObject: rfId# [ch]
    .k = Get number of rows
    for .i to .k
        selectObject: rfId# [ch]
        .t = Get value: .i, "delay_ms"
        .l = Get value: .i, "level_dB"
        if .t <= .tMax
            Paint circle (mm): {0.85, 0.20, 0.20}, .t, .l, 0.8
        endif
    endfor
    Paint circle (mm): {0.20, 0.40, 0.80}, 0, 0, 0.9
    Colour: {0.00, 0.00, 0.00}
    @frame: 6
    .lab = 40
    if pn_tx < 8
        .lab = 0
    endif
    for .i to min (.k, .lab)
        selectObject: rfId# [ch]
        .t = Get value: .i, "delay_ms"
        .l = Get value: .i, "level_dB"
        if .t <= .tMax
            @frame: 6
            Text: .t, "centre", .l + 1.5, "bottom", string$ (.i)
        endif
    endfor
    @axesLin: .tMax / (if pn_tx < 8 then 5 else 10 fi), if pn_tx < 8 then 20 else 10 fi, .xl$
endproc

procedure drawEarlyReflections
    .tm = 100 * v_reflWin
    @canvas: 7.0, "Early reflections", ""
    @etcPanel: 0.95, 4.15, .tm, "delay after the direct sound (ms)"
    @ptitle: "Energy-time curve (dB re direct sound)", "squared analytic envelope, " + string$ (r_smooth) + " ms smoothing   blue = direct   red = reflection event   dotted = threshold"
    @strip: 4.80, 6.85
    @stripHead: "Reflection events"
    selectObject: rfId# [ch]
    .k = Get number of rows
    if .k = 0
        @stripText: 0.02, 0.70, "none above " + string$ (r_min) + " dB that stands out of its surroundings"
    else
        for .q from 0 to 2
            if .k > .q * 8
                @stripText: 0.02 + .q * 0.33, 0.80, "no.    ms       dB      extra path (m)"
            endif
        endfor
        for .i to min (.k, 24)
            selectObject: rfId# [ch]
            .a$ = Get value: .i, "delay_ms"
            .b$ = Get value: .i, "level_dB"
            .c$ = Get value: .i, "excess_path_m"
            .q = floor ((.i - 1) / 8)
            .y = 0.71 - 0.09 * ((.i - 1) - 8 * .q)
            .x = 0.02 + .q * 0.33
            @stripText: .x, .y, string$ (.i)
            @stripText: .x + 0.035, .y, .a$
            @stripText: .x + 0.09, .y, .b$
            @stripText: .x + 0.155, .y, .c$
        endfor
    endif
    @endCanvas
endproc

# ---- spectral decay ------------------------------------------------------
procedure pickDecay
    pd_id = sdId# [ch]
    pd_win = 100
    if d_winMs > 0
        pd_win = d_winMs
    endif
    if v_decay = 2
        pd_id = sdLowId# [ch]
        pd_win = 250
    elsif v_decay = 3
        pd_id = sdBroadId# [ch]
        pd_win = 40
    endif
endproc

procedure heatPanel: .y1, .y2, .id, .xl$
    selectObject: .id
    .t2 = Get highest x
    .f1 = Get lowest y
    .f2 = Get highest y
    @panel: .y1, .y2, 0, .t2, .f1, .f2
    selectObject: .id
    @frame: 7
    Paint image: 0, .t2, .f1, .f2, -d_dyn, 0
    @frame: 7
    .c# = { log10 (dc_lo), log10 (dc_hi) }
    for .i to 2
        if .c# [.i] > .f1 and .c# [.i] < .f2
            Colour: {0.85, 0.20, 0.20}
            Dashed line
            Line width: 1.5
            Draw line: 0, .c# [.i], .t2, .c# [.i]
            Line width: 1
            Solid line
        endif
    endfor
    @niceStep: .t2, pn_tx
    @axesLogY: ns_v, .xl$
endproc

procedure drawSpectralDecay
    @pickDecay
    @canvas: 8.1, "Spectral decay", ""
    @heatPanel: 0.95, 4.75, pd_id, "time after the direct arrival (s)"
    @ptitle: "Level (dB re maximum), frequency in Hz", "black = 0 dB, white = -" + string$ (d_dyn) + " dB     Gaussian window " + string$ (pd_win) + " ms     red = reliable range"
    # slices with the common reference
    selectObject: pd_id
    .ny = Get number of rows
    .f1 = Get lowest y
    .f2 = Get highest y
    .t2 = Get highest x
    .t2 = floor (.t2 * 100) / 100
    @panel: 5.40, 6.90, .f1, .f2, -d_dyn, 3
    .y# = zero# (.ny)
    .v# = zero# (.ny)
    for .s from 0 to 4
        selectObject: pd_id
        .t = .t2 * .s / 5
        for .r to .ny
            .y# [.r] = Get y of row: .r
            .v# [.r] = Get value at xy: .t, .y# [.r]
        endfor
        .g = 0.80 - 0.18 * .s
        Colour: {0.20 + 0.70 * .s / 4, 0.40 + 0.20 * .s / 4, .g}
        Line width: 1.2
        @poly: .y#, .v#
    endfor
    Line width: 1
    @axesLogX: 10, "frequency (Hz)"
    @ptitle: "Slices with one common reference (dB)", "blue to orange = 0, " + fixed$ (200 * .t2, 0) + ", " + fixed$ (400 * .t2, 0) + ", " + fixed$ (600 * .t2, 0) + ", " + fixed$ (800 * .t2, 0) + " ms"
    @strip: 7.40, 7.95
    @stripText: 0.02, 0.70, "A line that stays dark long after its surroundings fade is a persistent frequency (see Resonances)."
    @stripText: 0.02, 0.28, "Resolution: about " + fixed$ (1300 / pd_win, 0) + " Hz and " + string$ (pd_win) + " ms; events closer than that merge."
    @endCanvas
endproc

# Slices from late (back) to early (front), each hiding what lies behind it.
procedure drawWaterfall
    @pickDecay
    selectObject: pd_id
    .ny = Get number of rows
    .f1 = Get lowest y
    .f2 = Get highest y
    .t2 = Get highest x
    .m## = Get all values
    .nc = numberOfColumns (.m##)
    @canvas: 7.2, "Waterfall", ""
    @panel: 0.95, 5.95, 0, 1, 0, 1
    .ns = 32
    # front slice at bottom left, depth to the upper right
    .dx = 0.14
    .dy = 0.28
    .w = 1 - .dx - 0.03
    .h = 1 - .dy - 0.04
    for .k to .ns
        .s = .ns - .k
        .c = 1 + round ((.nc - 1) * .s / (.ns - 1))
        .ox = 0.015 + .dx * .s / (.ns - 1)
        .oy = 0.01 + .dy * .s / (.ns - 1)
        .g = 0.55 * .s / (.ns - 1)
        wfY# = zero# (.ny)
        for .r to .ny
            wfY# [.r] = .oy + .h * max (0, 1 + .m## [.r, .c] / d_dyn)
        endfor
        wfO = .oy + 1e-9
        .s = Create Sound from formula: "raaSlice", 1, .ox, .ox + .w, .ny / .w, "wfY# [col]"
        Paint where: {0.97, 0.97, 0.97}, 0, 1, 0, 1, .oy, "no", "self > wfO"
        Colour: {0.10 + .g, 0.25 + .g, 0.70 + 0.4 * .g}
        Draw where: 0, 1, 0, 1, "no", "Curve", "self > wfO"
        removeObject: .s
    endfor
    Colour: {0.00, 0.00, 0.00}
    Draw line: 0.015, 0.01, 0.015 + .w, 0.01
    Draw line: 0.015 + .w, 0.01, 0.015 + .w + .dx, 0.01 + .dy
    Draw line: 0.015, 0.01, 0.015, 0.01 + .h
    .t# = { 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000 }
    for .i to size (.t#)
        .z = (log10 (.t# [.i]) - .f1) / (.f2 - .f1)
        if .z >= 0 and .z <= 1
            @freqLabel: .t# [.i]
            @frame: 6
            One mark bottom: 0.015 + .w * .z, "no", "yes", "no", freqLabel$
        endif
    endfor
    for .i from 0 to 4
        @frame: 6
        .z = .i / 4
        Text: 0.015 + .w + .dx * .z + 0.008, "left", 0.012 + .dy * .z, "half", fixed$ (1000 * .t2 * .z, 0) + " ms"
    endfor
    for .i from 0 to 2
        @frame: 6
        One mark left: 0.01 + .h * (1 - .i / 2), "no", "yes", "no", fixed$ (0 - d_dyn * .i / 2, 0)
    endfor
    @frame: 6
    Text bottom: "yes", "frequency (Hz)"
    @ptitle: "Spectral slices, early in front (dB re common maximum)", "floor = -" + string$ (d_dyn) + " dB     Gaussian window " + string$ (pd_win) + " ms"
    @strip: 6.50, 7.05
    @stripText: 0.02, 0.70, "Every slice has the same reference, so the fall from front to back is the actual decay."
    .n = 0
    if rsId# [ch] <> 0
        selectObject: rsId# [ch]
        .n = Get number of rows
    endif
    .s$ = "candidate resonances (Hz):"
    for .i to min (.n, 8)
        .v$ = Get value: .i, "frequency_Hz"
        .s$ = .s$ + "   " + .v$
    endfor
    if rsId# [ch] = 0
        .s$ = .s$ + "   not calculated"
    elsif .n = 0
        .s$ = .s$ + "   none"
    endif
    @stripText: 0.02, 0.28, .s$
    @endCanvas
endproc

# ---- resonances ----------------------------------------------------------
procedure drawResonances
    @canvas: 7.6, "Persistent resonances", ""
    @heatPanel: 0.95, 4.35, sdId# [ch], "time after the direct arrival (s)"
    selectObject: rsId# [ch]
    .n = Get number of rows
    for .i to .n
        selectObject: rsId# [ch]
        .f = Get value: .i, "frequency_Hz"
        .c$ = Get value: .i, "confidence"
        .y = log10 (.f)
        if .y > pn_ya and .y < pn_yb
            @frame: 7
            if .c$ = "high"
                Colour: {0.85, 0.20, 0.20}
            else
                Colour: {0.90, 0.60, 0.20}
            endif
            Line width: 1.5
            Draw line: pn_xb * 0.955, .y, pn_xb * 0.995, .y
            Line width: 1
            @frame: 6
            Text: pn_xb * 0.95, "right", .y, "half", fixed$ (.f, 0)
        endif
    endfor
    Colour: {0.00, 0.00, 0.00}
    @ptitle: "Spectral decay with candidates at the right edge", "red = high confidence   orange = moderate or low"
    @strip: 5.00, 7.45
    @stripHead: "Candidates: louder late than their surroundings AND slower to decay"
    if rs_ok [ch] = 0
        @stripText: 0.02, 0.76, "not evaluated: less than 0.6 s of response"
    elsif .n = 0
        @stripText: 0.02, 0.76, "none found"
    else
        .h$# = { "Hz", "decay (s)", "around (s)", "early (dB)", "late (dB)", "r2", "confidence" }
        .k$# = { "frequency_Hz", "decay_time_s", "neighbourhood_s", "early_prominence_dB", "late_prominence_dB", "r2", "confidence" }
        for .q to 7
            @stripText: 0.02 + 0.135 * (.q - 1), 0.82, .h$# [.q]
            for .i to min (.n, 10)
                selectObject: rsId# [ch]
                .v$ = Get value: .i, .k$# [.q]
                @stripText: 0.02 + 0.135 * (.q - 1), 0.82 - 0.07 * .i, .v$
            endfor
        endfor
    endif
    @stripText: 0.02, 0.05, "early / late = level above the median of the surrounding octave in the first 100 ms / after the first decay"
    @endCanvas
endproc

# ---- room modes ----------------------------------------------------------
procedure drawRoomModes
    if modeTabId = 0
        if interactive = 1
            @notify: "Enter length, width and height under Setup > Room geometry to calculate the modes of a rectangular room."
        endif
    else
        .f1 = max (10, 0.8 * min (s_f0, md_c / 2 / max (g_L, g_W, g_H)))
        .f2 = max (md_fMax, .f1 * 4)
        @canvas: 7.2, "Theoretical room modes and measured response", ""
        @responsePanel: 0.95, 3.55, .f1, .f2, 4, 0
        @axesLogX: 10, ""
        if rs_ok [ch] = 1
            selectObject: rsId# [ch]
            .n = Get number of rows
            for .i to .n
                selectObject: rsId# [ch]
                .f = Get value: .i, "frequency_Hz"
                .x = log10 (.f)
                if .x > pn_xa and .x < pn_xb
                    @frame: 7
                    Colour: {0.85, 0.20, 0.20}
                    Dashed line
                    Line width: 2
                    Draw line: .x, pn_ya, .x, pn_yb
                    Line width: 1
                    Solid line
                endif
            endfor
        endif
        @ptitle: "Measured response, 1/12 octave (dB)", "red dashed = candidate resonance   shaded = unreliable"
        @panel: 4.05, 5.05, log10 (.f1), log10 (.f2), 0, 3
        selectObject: modeTabId
        .m = Get number of rows
        .cols = 1500
        .x# = zero# (.cols)
        for .c to .cols
            .x# [.c] = pn_xa + (pn_xb - pn_xa) * (.c - 0.5) / .cols
        endfor
        for .q to 3
            .w$ = "axial"
            .b0 = 2.05
            if .q = 2
                .w$ = "tangential"
                .b0 = 1.05
            elsif .q = 3
                .w$ = "oblique"
                .b0 = 0.05
            endif
            .y# = zero# (.cols) + .b0
            selectObject: modeTabId
            for .i to .m
                .t$ = Get value: .i, "type"
                if .t$ = .w$
                    .f = Get value: .i, "frequency_Hz"
                    .c = ceiling ((log10 (.f) - pn_xa) / (pn_xb - pn_xa) * .cols)
                    if .c >= 1 and .c <= .cols
                        .y# [.c] = .b0 + 0.9
                    endif
                endif
            endfor
            if .q = 1
                Colour: {0.20, 0.40, 0.80}
            elsif .q = 2
                Colour: {0.10, 0.60, 0.30}
            else
                Colour: {0.90, 0.60, 0.20}
            endif
            @poly: .x#, .y#
        endfor
        if md_schroeder <> undefined
            .x = log10 (md_schroeder)
            if .x > pn_xa and .x < pn_xb
                Colour: {0.35, 0.35, 0.35}
                Dashed line
                Line width: 1.5
                Draw line: .x, 0, .x, 3
                Line width: 1
                Solid line
            endif
        endif
        @axesLogX: 0, "frequency (Hz)"
        @ptitle: "Modes of the ideal box", "blue = axial   green = tangential   orange = oblique   grey dashed = Schroeder frequency"
        @strip: 5.65, 7.05
        @stripText: 0.02, 0.86, string$ (g_L) + " x " + string$ (g_W) + " x " + string$ (g_H) + " m,  " + fixed$ (md_V, 1) + " m3,  c = " + fixed$ (md_c, 1) + " m/s"
        @stripText: 0.02, 0.70, string$ (.m) + " modes up to " + fixed$ (md_fMax, 0) + " Hz"
        @fmt: md_schroeder, 0
        @stripText: 0.02, 0.54, "Schroeder frequency   " + fmt$ + " Hz"
        @stripText: 0.02, 0.38, "from " + rt_midSrc$ [1]
        @stripText: 0.02, 0.14, "Rigid empty box. Real rooms shift and damp these."
        @stripText: 0.50, 0.86, "Possible correspondences within " + string$ (g_tol) + " percent"
        .k = 0
        selectObject: modeTabId
        for .i to .m
            selectObject: modeTabId
            .q$ = Get value: .i, "possible_match_Hz"
            if .q$ <> "none" and .k < 5
                .k = .k + 1
                .f = Get value: .i, "frequency_Hz"
                .a$ = Get value: .i, "nx"
                .b$ = Get value: .i, "ny"
                .c$ = Get value: .i, "nz"
                @stripText: 0.52, 0.86 - 0.14 * .k, "mode " + .a$ + "-" + .b$ + "-" + .c$ + "  " + fixed$ (.f, 1) + " Hz  ~  resonance " + .q$ + " Hz"
            endif
        endfor
        if .k = 0
            @stripText: 0.52, 0.72, "none"
        endif
        @endCanvas
    endif
endproc

# ---- dashboard -----------------------------------------------------------
# .stage 1 = essential results only, drawn during Run
#        2 = fills in what stage 1 left open
#        0 = everything
procedure drawDashboard: .stage
    @decayShowTime
    cvDash = 1
    if .stage < 2
        @canvas: 8.95, "Room Acoustic Analyzer", ""
        @side: 1
        @waveform: 1.52, 2.42, -0.01, dv_show, "Impulse response", "red = direct sound   s"
        @side: 2
        @etcPanel: 1.52, 2.42, 50, ""
        @ptitle: "Early reflections (dB re direct)", "red = arrival   ms"
        @side: 0
        @responsePanel: 2.95, 4.10, max (10, v_frLo), min (s_fs / 2, v_frHi), max (2, v_smooth), 0
        @axesLogX: 10, ""
        .n$# = { "1/3 octave", "1/3 octave", "1/6 octave", "1/12 octave" }
        @ptitle: "Frequency response (dB, relative), " + .n$# [v_smooth], "shaded = unreliable   Hz"
        @side: 1
        @decayPanel: 4.63, 5.58, ""
        .r$ = "EDC blue; fits EDT orange, T20 green, T30 red   s"
        @ptitle: "Energy decay (dB)", .r$
    endif
    .wait$ = "not calculated yet - open the view, or run Full"
    if .stage = 1 and a_profile > 1
        .wait$ = "calculating ..."
    endif
    @side: 2
    if .stage = 2
        @wipe: 4.63, 5.58
    endif
    if dBand = 1 or rtId# [ch] = 0
        @notCalcPanel: 4.63, 5.58, "Decay time by band (s)", .wait$
    else
        @bandPanel: 4.63, 5.58, ""
        .r$ = "EDT orange, T20 green, T30 blue   Hz"
        @ptitle: "Decay time by band (s)", .r$
    endif
    @side: 0
    if .stage = 2
        @wipe: 6.11, 7.06
    endif
    if dSpec = 1 or sdId# [ch] = 0
        @notCalcPanel: 6.11, 7.06, "Spectral decay (Hz)", .wait$
    else
        @heatPanel: 6.11, 7.06, sdId# [ch], ""
        @markResonances
        @ptitle: "Spectral decay (Hz)", "black = 0 dB, white = -" + string$ (d_dyn) + " dB   red ticks = persistent resonance   s"
    endif
    @keyFigures
    @findingStrip: 7.42, 8.85
    @endCanvas
    cvDash = 0
endproc

# clears a panel with its title and labels before it is drawn again
procedure wipe: .y1, .y2
    Font size: 6
    Select inner viewport: pn_x1 - 0.5, pn_x2 + 0.1, .y1 - 0.24, .y2 + 0.24
    Axes: 0, 1, 0, 1
    Paint rectangle: {1.00, 1.00, 1.00}, 0, 1, 0, 1
endproc

# candidates of high or moderate confidence at the right edge of the map
procedure markResonances
    if dRes = 0 and rsId# [ch] <> 0
        selectObject: rsId# [ch]
        .n = Get number of rows
        for .i to .n
            selectObject: rsId# [ch]
            .f = Get value: .i, "frequency_Hz"
            .c$ = Get value: .i, "confidence"
            .y = log10 (.f)
            if .c$ <> "low" and .y > pn_ya and .y < pn_yb
                @frame: 6
                Colour: {0.85, 0.20, 0.20}
                Line width: 2
                Draw line: pn_xb * 0.975, .y, pn_xb, .y
                Line width: 1
                Text: pn_xb * 0.97, "right", .y, "half", fixed$ (.f, 0)
            endif
        endfor
        Colour: {0.00, 0.00, 0.00}
    endif
endproc

# six key figures under the title
procedure keyFigures
    @side: 0
    @strip: 0.66, 1.18
    .q$ = "VALID"
    if qLevel# [ch] = 1
        .q$ = "LIMITED"
    elsif qLevel# [ch] = 2
        .q$ = "INVALID"
    endif
    .r$ = "N/A"
    if fr_lo [ch] <> undefined and fr_hi [ch] <> undefined
        @shortHz: fr_lo [ch]
        .r$ = shortHz$
        @shortHz: fr_hi [ch]
        .r$ = .r$ + "-" + shortHz$
    endif
    @keyValue: "T30", "s"
    .t$ = "T30"
    .v$ = keyValue$
    if keyOk = 0
        @keyValue: "T20", "s"
        if keyOk = 1
            .t$ = "T20 (no T30)"
            .v$ = keyValue$
        endif
    endif
    @tile: 1, "measurement", .q$
    @tile: 2, "reliable range, Hz", .r$
    @tile: 3, .t$ + ", decay time", .v$
    @keyValue: "EDT", "s"
    @tile: 4, "EDT, early decay", keyValue$
    @keyValue: "C80", "dB"
    @tile: 5, "C80, clarity", keyValue$
    @keyValue: "peak_to_noise", "dB"
    @tile: 6, "decay above noise", keyValue$
endproc

procedure shortHz: .f
    if .f >= 1000
        shortHz$ = fixed$ (.f / 1000, 1) + "k"
    else
        shortHz$ = fixed$ (.f, 0)
    endif
endproc

procedure keyValue: .key$, .u$
    @getM: .key$
    keyOk = 0
    keyValue$ = "N/A"
    if gm <> undefined
        keyOk = 1
        .d = 2
        if .u$ = "dB"
            .d = 1
        endif
        @fmt: gm, .d
        keyValue$ = fmt$ + " " + .u$
    endif
endproc

procedure tile: .k, .lab$, .v$
    .x = (.k - 0.5) / 6
    @frame: 6
    Colour: {0.35, 0.35, 0.35}
    Text: .x, "centre", 0.80, "half", .lab$
    @frame: 11
    Colour: {0.00, 0.00, 0.00}
    if .v$ = "INVALID"
        Colour: {0.85, 0.20, 0.20}
    elsif .v$ = "LIMITED"
        Colour: {0.70, 0.40, 0.00}
    elsif .v$ = "VALID"
        Colour: {0.10, 0.50, 0.25}
    endif
    Text: .x, "centre", 0.34, "half", "##" + .v$ + "##"
    Colour: {0.00, 0.00, 0.00}
endproc

# breaks a statement into lines of at most .max characters
procedure wrap: .s$, .max
    wrapN = 0
    .r$ = .s$
    while length (.r$) > .max
        .p = rindex (left$ (.r$, .max), " ")
        if .p < 10
            .p = .max
        endif
        wrapN = wrapN + 1
        wrap$ [wrapN] = left$ (.r$, .p)
        .r$ = mid$ (.r$, .p + 1, length (.r$) - .p)
    endwhile
    wrapN = wrapN + 1
    wrap$ [wrapN] = .r$
endproc

# observations and limitations, as many as fit; the rest is one click away
procedure findingStrip: .y1, .y2
    @side: 0
    @strip: .y1, .y2
    @stripHead: "Principal findings"
    .dy = 0.145 / (.y2 - .y1)
    .y = 1 - 0.32 / (.y2 - .y1)
    .max = 150
    .n = 0
    if fiId# [ch] <> 0
        selectObject: fiId# [ch]
        .n = Get number of rows
    endif
    .left = 0
    for .i to .n
        selectObject: fiId# [ch]
        .k$ = Get value: .i, "kind"
        .t$ = Get value: .i, "statement"
        if .k$ = "observation" or .k$ = "limitation"
            @wrap: .t$, .max
            # keep one line for the pointer at the bottom
            if .y - (wrapN - 1) * .dy > 1.35 * .dy
                for .j to wrapN
                    @stripText: 0.035, .y, wrap$ [.j]
                    if .j = 1
                        @stripText: 0.02, .y, "-"
                    endif
                    .y = .y - .dy
                endfor
            else
                .left = .left + 1
            endif
        endif
    endfor
    .p$ = "Possible meanings, evidence and next measurements: view Findings"
    if .left > 0
        .p$ = string$ (.left) + " more.   " + .p$
    endif
    @frame: 6
    Colour: {0.35, 0.35, 0.35}
    Text: 0.98, "right", 0.09, "half", .p$
    Colour: {0.00, 0.00, 0.00}
endproc

# ---- findings ------------------------------------------------------------
procedure drawFindings
    if fiId# [ch] = 0
        @interpretResults
    endif
    @canvas: 8.9, "Findings", ""
    @strip: 0.75, 8.75
    .h = 8.0
    .y = 0.20
    .k$# = { "observation", "interpretation", "limitation", "suggestion" }
    .h$# = { "Measured", "What it may mean - possibilities, not conclusions", "Not supported by this measurement", "Useful next measurements" }
    selectObject: fiId# [ch]
    .n = Get number of rows
    for .q to 4
        .first = 1
        for .i to .n
            selectObject: fiId# [ch]
            .a$ = Get value: .i, "kind"
            if .a$ = .k$# [.q] and .y < .h - 0.4
                .t$ = Get value: .i, "statement"
                .e$ = Get value: .i, "evidence"
                if .first = 1
                    .first = 0
                    @frame: 7
                    Text: 0.02, "left", 1 - .y / .h, "half", "##" + .h$# [.q] + "##"
                    .y = .y + 0.19
                endif
                @wrap: .t$, 145
                for .j to wrapN
                    @stripText: 0.035, 1 - .y / .h, wrap$ [.j]
                    .y = .y + 0.15
                endfor
                @wrap: .e$, 165
                for .j to wrapN
                    @san: wrap$ [.j]
                    @frame: 6
                    Colour: {0.40, 0.40, 0.40}
                    Text: 0.05, "left", 1 - .y / .h, "half", san$
                    .y = .y + 0.13
                endfor
                Colour: {0.00, 0.00, 0.00}
                .y = .y + 0.05
            endif
        endfor
        if .first = 0
            .y = .y + 0.10
        endif
    endfor
    @endCanvas
endproc

# ==========================================================================
# 20.  setup pages, export, batch
# ==========================================================================
procedure setupMenu
    .open = 1
    .page = 1
    while .open = 1
        setup_page = .page
        beginPause: "Setup"
            comment: "The defaults suit ordinary rooms; nothing here has to be changed."
            optionmenu: "Setup_page", .page
                option: "Measurement and alignment"
                option: "Deconvolution"
                option: "Decay analysis"
                option: "Early reflections"
                option: "Spectral decay"
                option: "Room geometry (optional)"
        .c = endPause: "Back", "Open", "Standards", 2, 1
        if .c = 1
            .open = 0
        elsif .c = 2
            .page = setup_page
            if .page = 1
                @setupMeasurement
            elsif .page = 2
                @setupDeconvolution
            elsif .page = 3
                @setupDecay
            elsif .page = 4
                @setupReflections
            elsif .page = 5
                @setupSpectral
            else
                @setupGeometry
            endif
        elsif .c = 3
            # settings only; the sweep fields of the main window stay, so a
            # recording keeps its reference
            .a = s_f0
            .b = s_f1
            .d = s_T
            .f = s_fade
            .g = s_fs
            .h = s_lev
            .p = a_profile
            @setDefaults
            a_profile = .p
            @applyProfile
            s_f0 = .a
            s_f1 = .b
            s_T = .d
            s_fade = .f
            s_fs = .g
            s_lev = .h
            st_align = 0
            @staleFrom: "ir"
            @notify: "All Setup values are back to standard. Press Run to apply them."
        endif
    endwhile
endproc

procedure setupMeasurement
    beginPause: "Measurement and alignment"
        optionmenu: "Channel", a_channel
            option: "Channel 1"
            option: "Channel 2"
            option: "All channels, independently"
        positive: "Kept_before_sweep_s", string$ (a_pre)
        positive: "Kept_after_sweep_s", string$ (a_tail)
        boolean: "Exhaustive_clock_drift_search", a_drift
        comment: "Needs the Advanced profile. Finds and corrects drift; adds a few seconds to Load."
        comment: "Fallback when automatic alignment fails:"
        boolean: "Set_onset_by_hand", a_manual
        real: "Sweep_onset_s", string$ (a_manualOnset)
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        a_channel = channel
        a_pre = min (5, kept_before_sweep_s)
        a_tail = min (30, kept_after_sweep_s)
        a_drift = exhaustive_clock_drift_search
        a_manual = set_onset_by_hand
        a_manualOnset = sweep_onset_s
        st_align = 0
        @staleFrom: "ir"
    endif
endproc

procedure setupDeconvolution
    beginPause: "Deconvolution"
        real: "Regularization_dB", string$ (a_regDb)
        comment: "Relative to the median in-band power of the sweep. Allowed: -100 to -20."
        real: "Lowest_reliable_frequency_Hz", string$ (a_fLo)
        real: "Highest_reliable_frequency_Hz", string$ (a_fHi)
        comment: "0 = automatic, from the sweep itself. The transition applies to limits set here."
        positive: "Band_edge_transition_octaves", string$ (a_trans)
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        a_regDb = max (-100, min (-20, regularization_dB))
        a_fLo = max (0, lowest_reliable_frequency_Hz)
        a_fHi = max (0, highest_reliable_frequency_Hz)
        a_trans = max (0.05, min (1, band_edge_transition_octaves))
        @staleFrom: "ir"
    endif
endproc

procedure setupDecay
    .o1 = a_noise
    .o2 = a_margin
    .o3 = a_r2
    beginPause: "Decay analysis"
        optionmenu: "Noise_handling", a_noise
            option: "Lundeby truncation + Chu compensation"
            option: "Lundeby truncation only"
        real: "Noise_margin_dB", string$ (a_margin)
        comment: "Noise must lie this far below the evaluated range. ISO 3382-1 asks for 10 dB."
        positive: "Minimum_regression_r2", string$ (a_r2)
        boolean: "Third_octave_bands", a_third
        comment: "Third octaves need the Advanced profile. Quick and Full use octaves."
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        a_noise = noise_handling
        a_margin = max (0, min (30, noise_margin_dB))
        a_r2 = min (0.999, minimum_regression_r2)
        a_third = third_octave_bands
        if a_noise <> .o1 or a_margin <> .o2 or a_r2 <> .o3
            @staleFrom: "decay"
        endif
        @applyProfile
    endif
endproc

procedure setupReflections
    beginPause: "Early reflections"
        real: "Minimum_level_dB", string$ (r_min)
        positive: "Minimum_separation_ms", string$ (r_sep)
        positive: "Envelope_smoothing_ms", string$ (r_smooth)
        positive: "Minimum_prominence_dB", string$ (r_prom)
        comment: "Prominence = height above the average level of the surrounding 10 ms."
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        r_min = max (-60, min (0, minimum_level_dB))
        r_sep = max (0.1, min (20, minimum_separation_ms))
        r_smooth = min (5, envelope_smoothing_ms)
        r_prom = minimum_prominence_dB
        @staleFrom: "refl"
    endif
endproc

procedure setupSpectral
    beginPause: "Spectral decay"
        positive: "Lowest_frequency_Hz", string$ (d_fLo)
        positive: "Highest_frequency_Hz", string$ (d_fHi)
        positive: "Time_range_ms", string$ (d_tMax)
        positive: "Dynamic_range_dB", string$ (d_dyn)
        real: "Window_ms", string$ (d_winMs)
        comment: "0 = 100 ms. Gaussian window; frames overlap by at least 90 percent."
        comment: "Frequency resolution is about 1300 / window: 100 ms resolves 13 Hz."
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        if highest_frequency_Hz > 2 * lowest_frequency_Hz
            d_fLo = max (10, lowest_frequency_Hz)
            d_fHi = highest_frequency_Hz
        endif
        d_tMax = max (50, time_range_ms)
        d_dyn = max (10, min (100, dynamic_range_dB))
        d_winMs = 0
        if window_ms > 0
            d_winMs = max (10, min (1000, window_ms))
        endif
        @staleFrom: "spec"
    endif
endproc

procedure setupGeometry
    beginPause: "Room geometry (optional)"
        comment: "For a rectangular room. Leave a dimension at 0 to skip the mode calculation."
        real: "Length_m", string$ (g_L)
        real: "Width_m", string$ (g_W)
        real: "Height_m", string$ (g_H)
        real: "Temperature_C", string$ (g_temp)
        positive: "Highest_mode_Hz", string$ (g_fMax)
        positive: "Matching_tolerance_percent", string$ (g_tol)
    .c = endPause: "Cancel", "OK", 2, 1
    if .c = 2
        g_L = max (0, length_m)
        g_W = max (0, width_m)
        g_H = max (0, height_m)
        g_temp = max (-30, min (50, temperature_C))
        g_fMax = min (1000, highest_mode_Hz)
        g_tol = min (20, matching_tolerance_percent)
        # temperature also sets the excess path of each reflection
        @staleFrom: "modes"
        @staleFrom: "refl"
    endif
endproc

# ---- export --------------------------------------------------------------
procedure displayExportMenu
    if refId = 0
        @notify: "Nothing to save yet. Press Play once to generate the sweep."
    else
        beginPause: "Save results (optional)"
            boolean: "Reference_sweep_WAV", 1 - st_done
            boolean: "Recordings_WAV", 0
            boolean: "Impulse_responses_WAV", st_done
            optionmenu: "Tables_CSV", 1 + st_done
                option: "None"
                option: "All tables"
                option: "Frequency response"
                option: "Energy decay"
                option: "Reverberation times"
                option: "Early reflections"
                option: "Acoustic metrics"
                option: "Resonances"
                option: "Theoretical modes"
            optionmenu: "Figures_PNG", 1
                option: "None"
                option: "All figures"
                option: "The current view"
            boolean: "Measurement_information_TXT", st_done
            boolean: "HTML_report", 0
            comment: "Next you choose a folder. Room_Acoustic_Analysis is created inside it."
            if praatVersion >= 7000
                comment: "Praat 7 then asks for permission to write files. Cancelling THAT question"
                comment: "ends this tool; the results stay in the object list."
            endif
        .c = endPause: "Cancel", "Save", "Save all", 2, 1
        if .c > 1
            ex_ref = reference_sweep_WAV
            ex_rec = recordings_WAV
            ex_ir = impulse_responses_WAV
            ex_tab = tables_CSV - 1
            ex_fig = figures_PNG - 1
            ex_txt = measurement_information_TXT
            # Praat lowers only the first letter of a field name
            ex_html = hTML_report
            if .c = 3
                @exportEverything
            endif
            .dir$ = chooseFolder$: "Choose where to save"
            if .dir$ <> ""
                @exportTo: .dir$ + "/Room_Acoustic_Analysis"
            endif
        endif
    endif
endproc

procedure exportEverything
    ex_ref = 1
    ex_rec = 1
    ex_ir = 1
    ex_tab = 1
    ex_fig = 1
    ex_txt = 1
    ex_html = 1
endproc

procedure exportTo: .dir$
    .ok = 1
    # Praat 7 asks before a script may write files
    if praatVersion >= 7000
        .t = askForTrust ()
        if .t = 0
            .ok = 0
            @notify: "Praat was not given permission to write files, so nothing was saved."
        endif
    endif
    if .ok = 1
        exDir$ = .dir$
        exSkip = 0
        exList = 0
        exOld = 0
        exWrite = 0
        @exportItems
        if exList = 0
            .ok = 0
            @notify: "Nothing was selected, or there are no results yet."
        elsif exOld > 0 and interactive = 1
            beginPause: "Files exist"
                comment: string$ (exOld) + " of " + string$ (exList) + " files already exist in that folder."
            .c = endPause: "Cancel", "Overwrite", "Keep existing", 1, 1
            if .c = 1
                .ok = 0
            elsif .c = 3
                exSkip = 1
            endif
        elsif exOld > 0
            exSkip = 1
        endif
    endif
    if .ok = 1
        nocheck createFolder: exDir$
        exWrite = 1
        exDone = 0
        exFail = 0
        @exportItems
        lastOutDir$ = exDir$
        writeInfoLine: "Saved ", exDone, " file(s) in ", exDir$
        if exFail > 0
            appendInfoLine: exFail, " file(s) could not be written."
        endif
        if exNote$ <> ""
            appendInfoLine: exNote$
        endif
    endif
endproc

# Called twice: first to count and look for existing files, then to write.
procedure item: .name$
    exList = exList + 1
    exPath$ = exDir$ + "/" + .name$
    exGo = 0
    .there = fileReadable (exPath$)
    if exWrite = 0
        if .there = 1
            exOld = exOld + 1
        endif
    elsif .there = 0 or exSkip = 0
        exGo = 1
    endif
endproc

procedure itemDone
    if fileReadable (exPath$)
        exDone = exDone + 1
    else
        exFail = exFail + 1
    endif
endproc

procedure exportItems
    exNote$ = ""
    if ex_ref = 1
        @saveWav: refId, "Reference_Sweep.wav"
    endif
    if ex_rec = 1 and st_rec = 1
        @saveWav: recId, "Recording_Original.wav"
    endif
    .n = 0
    if st_done = 1
        .n = nCh
    endif
    .keepCh = v_ch
    .keepView = v_view
    for .c to .n
        ch = .c
        v_ch = .c
        .x$ = ""
        if nCh > 1
            .x$ = "_ch" + string$ (chNum# [.c])
        endif
        if ex_rec = 1
            @saveWav: alignedId# [ch], "Recording_Aligned" + .x$ + ".wav"
        endif
        if ex_ir = 1
            @saveWav: irId# [ch], "Room_IR" + .x$ + ".wav"
            @saveWav: irnId# [ch], "Room_IR_Normalized" + .x$ + ".wav"
        endif
        if ex_tab = 1 or ex_tab = 2
            @saveCsv: frId# [ch], "Frequency_Response" + .x$ + ".csv"
        endif
        if ex_tab = 1
            @saveCsv: pkId# [ch], "Response_Peaks" + .x$ + ".csv"
        endif
        if ex_tab = 1 or ex_tab = 3
            @saveCsv: edcId# [ch], "Energy_Decay" + .x$ + ".csv"
        endif
        if ex_tab = 1 or ex_tab = 4
            @saveCsv: rtId# [ch], "Reverberation_Times" + .x$ + ".csv"
        endif
        if ex_tab = 1 or ex_tab = 5
            @saveCsv: rfId# [ch], "Early_Reflections" + .x$ + ".csv"
        endif
        if ex_tab = 1 or ex_tab = 6
            @saveCsv: mtId# [ch], "Acoustic_Metrics" + .x$ + ".csv"
        endif
        if ex_tab = 1 or ex_tab = 7
            @saveCsv: rsId# [ch], "Resonances" + .x$ + ".csv"
        endif
        if ex_tab = 1
            @saveCsv: fiId# [ch], "Findings" + .x$ + ".csv"
        endif
        if ch = 1 and modeTabId <> 0 and (ex_tab = 1 or ex_tab = 8)
            @saveCsv: modeTabId, "Theoretical_Modes.csv"
        endif
        if ch = 1 and ex_tab = 1
            @saveCsv: diagId, "Sweep_Sections.csv"
        endif
        if ex_txt = 1
            @item: "Measurement_Parameters" + .x$ + ".txt"
            if exGo = 1
                @displaySummary
                @settingsText
                .t$ = info$ ()
                writeFile: exPath$, .t$
                @itemDone
            endif
        endif
        if ex_html = 1
            @item: "Acoustic_Report" + .x$ + ".html"
            if exGo = 1
                @generateHTMLReport: exPath$
                @itemDone
            endif
        endif
        if ex_fig > 0
            .names$# = { "Overview", "Findings", "Impulse_Response", "Frequency_Response", "Energy_Decay", "Reverberation_Times", "Early_Reflections", "Spectral_Decay", "Waterfall", "Resonances", "Room_Modes" }
            for .v to 11
                .want = 1
                if .v = 11 and modeTabId = 0
                    .want = 0
                endif
                if (.v = 6 and dBand = 1) or (.v = 8 and dSpec = 1) or (.v = 9 and dSpec = 1) or (.v = 10 and dRes = 1)
                    .want = 0
                endif
                if ex_fig = 2 and .v <> .keepView
                    .want = 0
                endif
                if .want = 1
                    @item: .names$# [.v] + .x$ + ".png"
                    if exGo = 1
                        v_view = .v
                        if .v = 1
                            @drawDashboard: 0
                        else
                            @showView
                        endif
                        Select outer viewport: 0, cvW, 0, canvasH
                        nocheck Save as 300-dpi PNG file: exPath$
                        if fileReadable (exPath$) = 0
                            # platforms without PNG export
                            exPath$ = exDir$ + "/" + .names$# [.v] + .x$ + ".pdf"
                            nocheck Save as PDF file: exPath$
                        endif
                        @itemDone
                    endif
                endif
            endfor
        endif
    endfor
    v_ch = .keepCh
    v_view = .keepView
    ch = v_ch
endproc

# 32-bit, so a quiet response keeps its full decay range. An integer file
# cannot hold samples above 1, so such a Sound is scaled and reported.
procedure saveWav: .id, .name$
    @item: .name$
    if exGo = 1
        selectObject: .id
        .hi = Get maximum: 0, 0, "None"
        .lo = Get minimum: 0, 0, "None"
        .p = max (.hi, -.lo)
        if .p > 0.999
            svG = 0.99 / .p
            .t = Copy: "raaSave"
            Formula: "self * svG"
            nocheck Save as 32-bit WAV file: exPath$
            removeObject: .t
            exNote$ = exNote$ + .name$ + " was scaled by " + fixed$ (20 * log10 (svG), 2) + " dB to fit a WAV file. "
        else
            nocheck Save as 32-bit WAV file: exPath$
        endif
        @itemDone
    endif
endproc

procedure saveCsv: .id, .name$
    exGo = 0
    # 0 = not calculated in this profile: nothing to save
    if .id <> 0
        @item: .name$
    endif
    if exGo = 1
        selectObject: .id
        nocheck Save as comma-separated file: exPath$
        if fileReadable (exPath$) = 0
            nocheck Save as comma-separated file: exPath$
        endif
        @itemDone
    endif
endproc

procedure settingsText
    appendInfoLine: ""
    appendInfoLine: "Settings"
    appendInfoLine: "  sweep                 ", s_f0, " Hz to ", s_f1, " Hz in ", s_T, " s, fade-out ", s_fade, " s"
    appendInfoLine: "  sampling rate, peak   ", s_fs, " Hz, ", s_lev, " dBFS"
    appendInfoLine: "  kept before / after   ", a_pre, " s / ", a_tail, " s"
    appendInfoLine: "  drift search          ", effDrift, "   manual onset ", a_manual
    appendInfoLine: "  regularization        ", a_regDb, " dB re median in-band power"
    appendInfoLine: "  deconvolution band    ", fixed$ (dc_lo, 1), " - ", fixed$ (dc_hi, 1), " Hz, zero below ", fixed$ (dc_zLo, 1), " and above ", fixed$ (dc_zHi, 1), " Hz"
    appendInfoLine: "  FFT length            ", dc_N, " samples"
    appendInfoLine: "  noise handling        ", a_noise, "   margin ", a_margin, " dB   minimum r2 ", a_r2
    appendInfoLine: "  reflections           ", r_min, " dB, ", r_sep, " ms apart, ", r_smooth, " ms smoothing, ", r_prom, " dB prominence"
    appendInfoLine: "  Praat                 ", praatVersion$
endproc

# ---- HTML report ---------------------------------------------------------
# One self-contained file: inline style, inline SVG drawn from the tables,
# no script and no external resource. A grave accent stands for a double
# quote in the strings below.
procedure h: .s$
    .t$ = replace$ (.s$, "`", """", 0)
    appendFileLine: hPath$, .t$
endproc

procedure esc: .s$
    esc$ = replace$ (.s$, "&", "&amp;", 0)
    esc$ = replace$ (esc$, "<", "&lt;", 0)
    esc$ = replace$ (esc$, ">", "&gt;", 0)
endproc

procedure svgOpen: .xa, .xb, .ya, .yb, .log, .ystep, .xstep, .xl$
    sv_xa = .xa
    sv_xb = .xb
    sv_ya = .ya
    sv_yb = .yb
    @h: "<svg viewBox=`0 0 760 270` role=`img`><rect x=`50` y=`10` width=`700` height=`215` fill=`#f7f7f7` stroke=`#888`/>"
    .y = .ystep * ceiling (.ya / .ystep)
    while .y <= .yb + 1e-9
        @svgY: .y
        @fmt: .y, max (0, ceiling (-log10 (.ystep) - 1e-9))
        @h: "<line x1=`50` x2=`750` y1=`" + svgY$ + "` y2=`" + svgY$ + "` stroke=`#ddd`/><text x=`45` y=`" + svgY$ + "` text-anchor=`end` dy=`3`>" + fmt$ + "</text>"
        .y = .y + .ystep
    endwhile
    if .log = 1
        .t# = { 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000 }
        for .i to size (.t#)
            .x = log10 (.t# [.i])
            if .x >= .xa and .x <= .xb
                @svgX: .x
                @freqLabel: .t# [.i]
                @h: "<line y1=`10` y2=`225` x1=`" + svgX$ + "` x2=`" + svgX$ + "` stroke=`#ddd`/><text y=`240` x=`" + svgX$ + "` text-anchor=`middle`>" + freqLabel$ + "</text>"
            endif
        endfor
    elsif .xstep > 0
        .x = .xstep * ceiling (.xa / .xstep)
        while .x <= .xb + 1e-9
            @svgX: .x
            @fmt: .x, max (0, ceiling (-log10 (.xstep) - 1e-9))
            @h: "<text y=`240` x=`" + svgX$ + "` text-anchor=`middle`>" + fmt$ + "</text>"
            .x = .x + .xstep
        endwhile
    endif
    @h: "<text x=`400` y=`260` text-anchor=`middle`>" + .xl$ + "</text>"
endproc

procedure svgX: .x
    svgX$ = fixed$ (50 + 700 * (.x - sv_xa) / (sv_xb - sv_xa), 1)
endproc

procedure svgY: .y
    .c = max (sv_ya, min (sv_yb, .y))
    svgY$ = fixed$ (225 - 215 * (.c - sv_ya) / (sv_yb - sv_ya), 1)
endproc

procedure svgPoly: .x#, .y#, .col$, .w
    .p$ = ""
    .n = size (.x#)
    # display only: at most about 700 points
    .step = max (1, floor (.n / 700))
    .i = 1
    while .i <= .n
        if .x# [.i] >= sv_xa and .x# [.i] <= sv_xb and .y# [.i] <> undefined
            @svgX: .x# [.i]
            @svgY: .y# [.i]
            .p$ = .p$ + svgX$ + "," + svgY$ + " "
        endif
        .i = .i + .step
    endwhile
    @h: "<polyline fill=`none` stroke=`" + .col$ + "` stroke-width=`" + string$ (.w) + "` points=`" + .p$ + "`/>"
endproc

procedure htmlTable: .id, .maxRows
    selectObject: .id
    .nr = Get number of rows
    .nc = Get number of columns
    if .nr = 0
        @h: "<p>None.</p>"
    else
        .l$ = "<div class=`t`><table><tr>"
        for .c to .nc
            selectObject: .id
            .h$ [.c] = Get column label: .c
            .l$ = .l$ + "<th>" + replace$ (.h$ [.c], "_", " ", 0) + "</th>"
        endfor
        @h: .l$ + "</tr>"
        for .r to min (.nr, .maxRows)
            selectObject: .id
            .l$ = "<tr>"
            for .c to .nc
                .v$ = Get value: .r, .h$ [.c]
                .l$ = .l$ + "<td>" + replace$ (.v$, "_", " ", 0) + "</td>"
            endfor
            @h: .l$ + "</tr>"
        endfor
        @h: "</table></div>"
        if .nr > .maxRows
            @h: "<p>" + string$ (.nr - .maxRows) + " more rows are in the exported table.</p>"
        endif
    endif
endproc

procedure generateHTMLReport: .path$
    hPath$ = .path$
    writeFile: hPath$, ""
    @esc: recName$
    @h: "<!DOCTYPE html><html lang=`en`><head><meta charset=`utf-8`><meta name=`viewport` content=`width=device-width`><title>Room Acoustic Report</title><style>"
    @h: "body{font:15px/1.5 system-ui,sans-serif;color:#222;background:#fff;max-width:860px;margin:2em auto;padding:0 1em}h1{font-size:1.6em;margin-bottom:0}h2{font-size:1.15em;margin-top:2em;border-bottom:1px solid #ccc}"
    @h: "svg{width:100%;height:auto;font:11px sans-serif}.t{overflow-x:auto}table{border-collapse:collapse;font-size:12px;font-variant-numeric:tabular-nums}td,th{padding:3px 9px;text-align:right;border-bottom:1px solid #e4e4e4;white-space:nowrap}"
    @h: ".k{color:#555;font-size:13px}.q{background:#f0f0f0;padding:.6em 1em}</style></head><body>"
    @h: "<h1>Room Acoustic Report</h1><p class=`k`>" + esc$ + " &middot; channel " + string$ (chNum# [ch]) + " &middot; sweep " + string$ (s_f0) + "&ndash;" + string$ (s_f1) + " Hz, " + string$ (s_T) + " s &middot; " + string$ (s_fs) + " Hz &middot; " + date$ () + "</p>"
    @h: "<div class=`q`><b>Measurement quality: " + q$ [ch] + "</b><ul>"
    for .i to issN [ch]
        @h: "<li>" + iss$ [ch, .i] + "</li>"
    endfor
    if issN [ch] = 0
        @h: "<li>No remarks.</li>"
    endif
    @h: "</ul>Alignment: " + al_status$ + ", " + fixed$ (al_conf, 0) + " dB. Clock drift: " + al_driftState$ + ".</div>"

    # frequency response
    @column: frId# [ch], "frequency_Hz"
    .f# = column#
    .n = size (.f#)
    .x# = zero# (.n)
    .hi = -1e30
    .lo = 1e30
    @column: frId# [ch], "smooth_12_dB"
    .s# = column#
    @column: frId# [ch], "smooth_3_dB"
    .t# = column#
    @column: frId# [ch], "noise_dB"
    .z# = column#
    for .i to .n
        .x# [.i] = log10 (.f# [.i])
        if .f# [.i] >= dc_lo and .f# [.i] <= dc_hi
            .hi = max (.hi, .s# [.i])
            .lo = min (.lo, .s# [.i])
        endif
    endfor
    .top = 10 * ceiling ((.hi + 3) / 10)
    .bot = max (.top - 90, min (.top - 40, 10 * floor ((.lo - 3) / 10)))
    @fmt: fr_lo [ch], 0
    .a$ = fmt$
    @fmt: fr_hi [ch], 0
    @h: "<h2>Frequency response</h2><p class=`k`>Grey 1/12 octave, blue 1/3 octave, red noise floor. dB, uncalibrated. Reliable from " + .a$ + " to " + fmt$ + " Hz.</p>"
    @svgOpen: log10 (max (10, v_frLo)), log10 (v_frHi), .bot, .top, 1, 10, 0, "frequency (Hz)"
    @svgPoly: .x#, .z#, "#d93333", 0.8
    @svgPoly: .x#, .s#, "#999999", 1
    @svgPoly: .x#, .t#, "#3366cc", 2
    @h: "</svg>"

    # decay
    @decayShowTime
    @niceStep: dv_show, 8
    @h: "<h2>Energy decay</h2><p class=`k`>Grey level in 1 ms steps, blue Schroeder curve. dB.</p>"
    @svgOpen: 0, dv_show, -80, 5, 0, 10, ns_v, "time after the direct arrival (s)"
    @svgPoly: dv_t#, dv_l#, "#bbbbbb", 1
    @svgPoly: dv_t#, dv_e#, "#3366cc", 2
    @h: "</svg>"
    @htmlTable: mtId# [ch], 40

    if rtId# [ch] = 0
        @h: "<h2>Reverberation time by band</h2><p>Not calculated in the Quick profile.</p>"
    else
        # bands
        @h: "<h2>Reverberation time by band</h2><p class=`k`>Orange EDT, green T20, blue T30, in seconds. Missing bars were refused; the table gives the reason.</p>"
        .c$# = { "EDT_s", "T20_s", "T30_s" }
        .k$# = { "#e69933", "#1a994d", "#3366cc" }
        .top = 0
        for .q to 3
            @column: rtId# [ch], .c$# [.q]
            for .i to size (column#)
                if column# [.i] <> undefined
                    .top = max (.top, column# [.i])
                endif
            endfor
        endfor
        if .top = 0
            .top = 1
        endif
        .top = .top * 1.15
        @niceStep: .top, 5
        .nb = size (column#)
        @svgOpen: 0.5, .nb + 0.5, 0, .top, 0, ns_v, 0, "band centre (Hz)"
        for .q to 3
            @column: rtId# [ch], .c$# [.q]
            for .i to .nb
                if column# [.i] <> undefined
                    @svgX: .i - 0.36 + 0.25 * (.q - 1)
                    @svgY: column# [.i]
                    .ht = 225 - number (svgY$)
                    @h: "<rect x=`" + svgX$ + "` y=`" + svgY$ + "` width=`" + fixed$ (700 / .nb * 0.22, 1) + "` height=`" + fixed$ (.ht, 1) + "` fill=`" + .k$# [.q] + "`/>"
                endif
            endfor
        endfor
        for .i to .nb
            selectObject: rtId# [ch]
            .f = Get value: .i, "band_Hz"
            @freqLabel: .f
            @svgX: .i
            @h: "<text x=`" + svgX$ + "` y=`240` text-anchor=`middle`>" + freqLabel$ + "</text>"
        endfor
        @h: "</svg>"
        @htmlTable: rtId# [ch], 40
    endif

    # reflections
    @h: "<h2>Early reflections</h2><p class=`k`>Energy-time curve, dB re the direct sound at 0 ms.</p>"
    selectObject: etcId# [ch]
    .x1 = Get time from sample number: 1
    .m = Down to Matrix
    .a## = Get all values
    .v# = row# (.a##, 1)
    removeObject: .m
    .nx = 690
    .x# = zero# (.nx)
    .y# = zero# (.nx)
    .tm = 100 * v_reflWin
    for .i to .nx
        .ta = -3 + (.tm + 3) * (.i - 1) / .nx
        .tb = -3 + (.tm + 3) * .i / .nx
        .i1 = max (1, ceiling ((.ta / 1000 + et_dir [ch] - .x1) * s_fs) + 1)
        .i2 = min (size (.v#), floor ((.tb / 1000 + et_dir [ch] - .x1) * s_fs) + 1)
        .p = 1e-12
        for .j from .i1 to .i2
            .p = max (.p, .v# [.j])
        endfor
        .x# [.i] = (.ta + .tb) / 2
        .y# [.i] = 10 * log10 (.p)
    endfor
    @svgOpen: -3, .tm, -50, 5, 0, 10, .tm / 10, "delay (ms)"
    @svgPoly: .x#, .y#, "#555555", 1
    @h: "</svg>"
    @htmlTable: rfId# [ch], 40
    @h: "<p class=`k`>Excess path is the extra distance travelled, not the distance to a wall.</p>"

    if sdId# [ch] = 0 or rsId# [ch] = 0
        @h: "<h2>Spectral decay and resonances</h2><p>Not calculated in the Quick profile.</p>"
    else
        # spectral decay slices
        @h: "<h2>Spectral decay</h2><p class=`k`>Slices with one common reference, dB re maximum: blue at 0, then after each fifth of the time range, to orange.</p>"
        selectObject: sdId# [ch]
        .ny = Get number of rows
        .f1 = Get lowest y
        .f2 = Get highest y
        .t2 = Get highest x
        .x# = zero# (.ny)
        .y# = zero# (.ny)
        @svgOpen: .f1, .f2, -d_dyn, 3, 1, 10, 0, "frequency (Hz)"
        .k$# = { "#3366cc", "#6677a8", "#998080", "#c08c55", "#e69933" }
        for .s from 0 to 4
            selectObject: sdId# [ch]
            for .r to .ny
                .x# [.r] = Get y of row: .r
                .y# [.r] = Get value at xy: .t2 * .s / 5, .x# [.r]
            endfor
            @svgPoly: .x#, .y#, .k$# [.s + 1], 1.5
        endfor
        @h: "</svg><h2>Candidate persistent resonances</h2>"
        @htmlTable: rsId# [ch], 20
        @h: "<p class=`k`>Candidates are louder late in the decay than their surroundings and decay more slowly. They are not confirmed room modes.</p>"
    endif
    if modeTabId <> 0
        @fmt: md_schroeder, 0
        @h: "<h2>Theoretical modes</h2><p class=`k`>Rigid rectangular box of " + string$ (g_L) + " x " + string$ (g_W) + " x " + string$ (g_H) + " m. Schroeder frequency " + fmt$ + " Hz.</p>"
        @htmlTable: modeTabId, 40
    endif
    @h: "<h2>Method</h2><p>The response is the regularized spectral division of the aligned recording by the exact sweep that was played (" + string$ (a_regDb) + " dB re median in-band power). Time zero is the first sample above &minus;20 dB re peak. Decay times use Lundeby truncation, Chu noise compensation, Schroeder integration and regression over 0 to &minus;10, &minus;5 to &minus;25 and &minus;5 to &minus;35 dB. A time is withheld unless the noise lies " + string$ (a_margin) + " dB below the evaluated range.</p>"
    @h: "<h2>Limits</h2><p>The measurement covers one source and one microphone position and includes the loudspeaker, the microphone and the recorder. Levels are uncalibrated. Bands use Praat Hann filters, not IEC 61260 filters, and no conformance with ISO 3382 is claimed. In small rooms the low-frequency decay may be that of single modes.</p>"
    @h: "<p class=`k`>Room Acoustic Analyzer, Praat AudioTools. Praat " + praatVersion$ + ".</p></body></html>"
endproc

# ---- batch ---------------------------------------------------------------
procedure runBatch
    .sw$ = environment$ ("RAA_SWEEP")
    if .sw$ <> ""
        # "f0 f1 T fade rate level"
        .s$ = .sw$ + " "
        for .i to 6
            .p = index (.s$, " ")
            .v [.i] = undefined
            if .p > 1
                .v [.i] = number (left$ (.s$, .p - 1))
                .s$ = mid$ (.s$, .p + 1, length (.s$) - .p)
            endif
        endfor
        @validateSweepParameters: .v [1], .v [2], .v [3], .v [4], .v [5], .v [6]
        if .v [6] = undefined
            vsp_msg$ = "RAA_SWEEP needs six numbers: f0 f1 T fade rate level."
        endif
        if vsp_msg$ <> ""
            exitScript: vsp_msg$
        endif
        s_f0 = .v [1]
        s_f1 = .v [2]
        s_T = .v [3]
        s_fade = .v [4]
        s_fs = .v [5]
        s_lev = .v [6]
    endif
    .s$ = environment$ ("RAA_CHANNEL")
    if .s$ <> ""
        a_channel = max (1, min (3, number (.s$)))
    endif
    .s$ = environment$ ("RAA_PROFILE")
    if .s$ <> ""
        a_profile = max (1, min (3, number (.s$)))
    endif
    if environment$ ("RAA_DRIFT") = "1"
        a_drift = 1
    endif
    if environment$ ("RAA_THIRD") = "1"
        a_third = 1
    endif
    @applyProfile
    .s$ = environment$ ("RAA_ROOM")
    if .s$ <> ""
        g_L = number (extractWord$ (.s$, ""))
        .s$ = mid$ (.s$, index (.s$, " ") + 1, length (.s$) - index (.s$, " "))
        g_W = number (extractWord$ (.s$, ""))
        .s$ = mid$ (.s$, index (.s$, " ") + 1, length (.s$) - index (.s$, " "))
        g_H = number (extractWord$ (.s$, ""))
    endif
    .rec$ = environment$ ("RAA_RECORDING")
    .out$ = environment$ ("RAA_OUT")
    if .rec$ = ""
        @generateReferenceSweep
        if .out$ <> ""
            @exportEverything
            @exportTo: .out$
        endif
    else
        @importRecording: .rec$
        if al_fatal = 0 and st_rec = 1
            @runAnalysis
            if st_done = 1
                ch = 1
                @displaySummary
                if .out$ <> ""
                    @exportEverything
                    @exportTo: .out$
                endif
            endif
        endif
    endif
endproc

# ==========================================================================
# 21.  numerical self-tests (Setup > Self-test, or RAA_MODE = selftest)
# ==========================================================================
# Synthetic recordings with known truth, pushed through the same procedures
# as a real measurement. Results: Info window and Table Room_Self_Test.
procedure runSelfTests
    .keepInter = interactive
    interactive = 0
    @cleanupSession
    @initializeSession
    interactive = 0
    stTab = Create Table with column names: "Room_Self_Test", 0, "test check expected measured error tolerance unit result"
    stPass = 0
    stFail = 0
    random_initializeWithSeedUnsafelyButPredictably (20261)
    @testIdentity
    @testReflections
    @testDecays
    @testBandDecay
    @testResonance
    @testNoise
    @testIncomplete
    @testDrift
    @testRates
    @testMetrics
    @testRegularization
    @testModes
    @resetAfterTest
    random_initializeSafelyAndUnpredictably ()
    @initializeSession
    interactive = .keepInter
    writeInfoLine: "ROOM ACOUSTIC ANALYZER  -  SELF-TEST    Praat ", praatVersion$
    appendInfoLine: "-------------------------------------------------------------"
    selectObject: stTab
    .n = Get number of rows
    for .i to .n
        .a$ = Get value: .i, "test"
        .b$ = Get value: .i, "check"
        .c$ = Get value: .i, "expected"
        .d$ = Get value: .i, "measured"
        .e$ = Get value: .i, "error"
        .t$ = Get value: .i, "tolerance"
        .u$ = Get value: .i, "unit"
        .r$ = Get value: .i, "result"
        @padR: .a$, 4
        .a$ = padR$
        @padR: .b$, 46
        .b$ = padR$
        @pad: .c$, 12
        .c$ = pad$
        @pad: .d$, 12
        .d$ = pad$
        @pad: .e$, 10
        .e$ = pad$
        @padR: .t$ + " " + .u$, 12
        appendInfoLine: .r$, "  ", .a$, .b$, .c$, .d$, .e$, "  tol ", padR$
    endfor
    appendInfoLine: "-------------------------------------------------------------"
    appendInfoLine: stPass, " passed, ", stFail, " failed"
    selectObject: stTab
endproc

procedure resetAfterTest
    @invalidateSweep
    @setDefaults
endproc

procedure check: .test$, .name$, .exp, .got, .tol, .u$, .d
    .r$ = "FAIL"
    .err = undefined
    if .got <> undefined
        .err = .got - .exp
        if abs (.err) <= .tol
            .r$ = "PASS"
        endif
    endif
    @checkRow: .test$, .name$, .r$
    .n = checkRow.n
    @fmt: .exp, .d
    Set string value: .n, "expected", fmt$
    @fmt: .got, .d
    Set string value: .n, "measured", fmt$
    @fmt: .err, .d
    Set string value: .n, "error", fmt$
    @fmt: .tol, .d
    Set string value: .n, "tolerance", fmt$
    Set string value: .n, "unit", .u$
endproc

procedure checkRow: .test$, .name$, .r$
    selectObject: stTab
    Append row
    .n = Get number of rows
    Set string value: .n, "test", .test$
    Set string value: .n, "check", .name$
    Set string value: .n, "result", .r$
    if .r$ = "PASS"
        stPass = stPass + 1
    else
        stFail = stFail + 1
    endif
endproc

# a yes/no expectation
procedure checkIs: .test$, .name$, .exp$, .got$
    .r$ = "FAIL"
    if .exp$ = .got$
        .r$ = "PASS"
    endif
    @checkRow: .test$, .name$, .r$
    .n = checkRow.n
    Set string value: .n, "expected", .exp$
    Set string value: .n, "measured", .got$
    Set string value: .n, "error", "-"
    Set string value: .n, "tolerance", "-"
    Set string value: .n, "unit", ""
endproc

procedure testSweep: .f0, .f1, .t, .fs
    @invalidateSweep
    s_f0 = .f0
    s_f1 = .f1
    s_T = .t
    s_fs = .fs
    @generateReferenceSweep
endproc

# recording = lead silence + sweep * h + tail + white noise of a given RMS
procedure synth: .h, .lead, .tail, .gain, .noise
    selectObject: refId, .h
    .c = Convolve: "sum", "zero"
    syC = .c
    syLead = round (.lead * s_fs)
    syG = .gain
    syN = .noise
    syId = Create Sound from formula: "syn", 1, 0, .lead + s_T + .tail, s_fs, "if col > syLead then syG * object [syC, 1, col - syLead] else 0 fi"
    if .noise > 0
        Formula: "self + randomGauss (0, syN)"
    endif
    removeObject: .c
endproc

procedure measureSynth
    @adoptRecording: syId, "synthetic"
    if al_fatal = 0
        @runAnalysis
    endif
    ch = 1
endproc

procedure deltaIr: .dur
    dlId = Create Sound from formula: "delta", 1, 0, .dur, s_fs, "if col = 1 then 1 else 0 fi"
endproc

procedure testIdentity
    # T1: the sweep itself as recording
    @testSweep: 53, 20000, 10, 48000
    @deltaIr: 0.01
    @synth: dlId, 0, 4, 1, 0
    @measureSynth
    # a band-limited unit impulse has peak = 2 * bandwidth / fs
    .bw = 2 * (0.5 * (dc_hi + dc_zHi) - 0.5 * (dc_lo + dc_zLo)) / s_fs
    @check: "T1", "impulse peak = 2 x bandwidth / fs", .bw, ir_peak [1], 0.01, "", 4
    @frRange: "smooth_12_dB"
    @check: "T1", "highest 1/12-oct level in band", 0, fx_max, 0.1, "dB", 3
    @check: "T1", "lowest 1/12-oct level in band", 0, fx_min, 0.1, "dB", 3
    @check: "T1", "spectral tilt, 100 Hz to 10 kHz", 0, fx_tilt, 0.01, "dB/oct", 4
    selectObject: rfId# [1]
    .n = Get number of rows
    @check: "T1", "reflections reported", 0, .n, 0, "", 0
    @getM: "T30"
    @checkIs: "T1", "T30 of a room without decay", "N/A", gm$

    # T2: delay and silence
    @synth: dlId, 2.34567, 4, 0.3, 0
    @measureSynth
    .true = round (2.34567 * s_fs) / s_fs
    @check: "T2", "sweep onset after 2.34567 s of silence", .true, al_onset, 0.0005, "s", 5
    @check: "T2", "direct arrival from the response", .true, ir_onset [1], 0.0002, "s", 5
    selectObject: irId# [1]
    .t = Get time of maximum: 0, 0, "sinc70"
    @check: "T2", "peak of Room_IR on its own time axis", 0, 1000 * .t, 0.15, "ms", 3
    selectObject: alignedId# [1]
    .a = Get start time
    .b = Get end time
    @check: "T2", "trim: start before the sweep", -1, .a, 0.001, "s", 4
    @check: "T2", "trim: end after the sweep", s_T + 4, .b, 0.001, "s", 4
    selectObject: dlId
    Remove
endproc

procedure frRange: .col$
    @column: frId# [1], "frequency_Hz"
    .f# = column#
    @column: frId# [1], .col$
    .v# = column#
    fx_max = -1e30
    fx_min = 1e30
    .n = 0
    .sx = 0
    .sy = 0
    .sxx = 0
    .sxy = 0
    for .i to size (.f#)
        # smoothing interval fully inside the reliable band
        if .f# [.i] >= dc_lo * 1.03 and .f# [.i] <= dc_hi / 1.03
            fx_max = max (fx_max, .v# [.i])
            fx_min = min (fx_min, .v# [.i])
        endif
        if .f# [.i] >= 100 and .f# [.i] <= min (10000, dc_hi / 1.5)
            .x = log2 (.f# [.i])
            .n = .n + 1
            .sx = .sx + .x
            .sy = .sy + .v# [.i]
            .sxx = .sxx + .x ^ 2
            .sxy = .sxy + .x * .v# [.i]
        endif
    endfor
    fx_tilt = (.n * .sxy - .sx * .sy) / (.n * .sxx - .sx ^ 2)
endproc

procedure testReflections
    @testSweep: 53, 20000, 10, 48000
    .h = Create Sound from formula: "h3", 1, 0, 0.1, s_fs, "if col = 1 then 1 else if col = 337 then 0.5 else if col = 961 then 0.25 else 0 fi fi fi"
    @synth: .h, 1.5, 4, 0.5, 0
    @measureSynth
    selectObject: rfId# [1]
    .n = Get number of rows
    .d1 = undefined
    .l1 = undefined
    .p1 = undefined
    .d2 = undefined
    .l2 = undefined
    if .n >= 2
        .d1 = Get value: 1, "delay_ms"
        .l1 = Get value: 1, "level_dB"
        .p1 = Get value: 1, "excess_path_m"
        .d2 = Get value: 2, "delay_ms"
        .l2 = Get value: 2, "level_dB"
    endif
    @check: "T3", "number of reflections", 2, .n, 0, "", 0
    @check: "T3", "delay of reflection 1", 7, .d1, 0.05, "ms", 2
    @check: "T3", "level of reflection 1", -6.02, .l1, 0.1, "dB", 2
    @check: "T3", "delay of reflection 2", 20, .d2, 0.05, "ms", 2
    @check: "T3", "level of reflection 2", -12.04, .l2, 0.1, "dB", 2
    @check: "T3", "excess path of reflection 1 (343.42 m/s)", 2.40, .p1, 0.02, "m", 2
    removeObject: .h
endproc

# exponentially decaying Gaussian noise, amplitude envelope 10^(-3 t / T)
procedure noiseIr: .rt, .dur
    niRt = .rt
    niId = Create Sound from formula: "ni", 1, 0, .dur, s_fs, "randomGauss (0, 0.1) * 10 ^ (-3 * x / niRt)"
endproc

procedure testDecays
    .rt# = { 0.3, 0.5, 1, 2 }
    @testSweep: 53, 20000, 10, 48000
    for .i to 4
        .t = .rt# [.i]
        @noiseIr: .t, min (4, 2 * .t)
        @synth: niId, 1.5, 4, 0.05, 0
        @measureSynth
        .n$ = fixed$ (.t, 1) + " s"
        # ISO 3382-1 takes 5 percent as the just noticeable difference
        @getM: "EDT"
        @check: "T4", "EDT, true decay " + .n$, .t, gm, 0.05 * .t, "s", 3
        @getM: "T20"
        @check: "T4", "T20, true decay " + .n$, .t, gm, 0.05 * .t, "s", 3
        @getM: "T30"
        @check: "T4", "T30, true decay " + .n$, .t, gm, 0.05 * .t, "s", 3
        removeObject: niId
    endfor
endproc

procedure testBandDecay
    @testSweep: 53, 20000, 10, 48000
    # below 700 Hz: 1.6 s, above: 0.5 s
    @noiseIr: 1.6, 3
    .a = niId
    .fa = Filter (pass Hann band): 0, 700, 50
    @noiseIr: 0.5, 3
    .b = niId
    .fb = Filter (pass Hann band): 700, 23000, 50
    tbB = .fb
    selectObject: .fa
    Formula: "self * 3 + object [tbB, 1, col]"
    @synth: .fa, 1.5, 4, 0.03, 0
    @measureSynth
    .f# = { 125, 250, 2000, 4000, 8000 }
    .e# = { 1.6, 1.6, 0.5, 0.5, 0.5 }
    # the statistical scatter of a decay time grows as 1 / sqrt (B T)
    .tol# = { 0.2, 0.15, 0.07, 0.05, 0.05 }
    for .i to 5
        @bandValue: .f# [.i], "T30_s"
        @check: "T5", "T30 in the " + string$ (.f# [.i]) + " Hz band", .e# [.i], bv, .tol# [.i] * .e# [.i], "s", 3
    endfor
    @bandValue: 63, "T30_s"
    @checkIs: "T5", "63 Hz band, not covered by a 53 Hz sweep", "outside sweep range", bvStatus$
    removeObject: .a, .b, .fa, .fb
endproc

procedure bandValue: .f, .col$
    bv = undefined
    bvStatus$ = "missing"
    .r = 0
    if rtId# [1] <> 0
        selectObject: rtId# [1]
        .r = Search column: "band_Hz", string$ (.f)
    endif
    if .r > 0
        bv = Get value: .r, .col$
        bvStatus$ = Get value: .r, "status"
    endif
endproc

procedure testResonance
    @testSweep: 53, 20000, 10, 48000
    @noiseIr: 0.5, 3.5
    Formula: "self + 0.012 * sin (2 * pi * 400 * x) * 10 ^ (-3 * x / 2)"
    @synth: niId, 1.5, 4, 0.05, 0
    @measureSynth
    selectObject: rsId# [1]
    .n = Get number of rows
    .f = undefined
    .t = undefined
    .c$ = "none"
    if .n > 0
        .f = Get value: 1, "frequency_Hz"
        .t = Get value: 1, "decay_time_s"
        .c$ = Get value: 1, "confidence"
    endif
    @check: "T6", "strongest candidate", 400, .f, 4, "Hz", 1
    @check: "T6", "its decay time", 2, .t, 0.2, "s", 2
    @checkIs: "T6", "its confidence", "high", .c$
    # visible in the spectral-decay map: 400 Hz against 500 Hz at 0.6 s
    selectObject: sdId# [1]
    .p = Get value at xy: 0.6, log10 (400)
    .q = Get value at xy: 0.6, log10 (500)
    .ok$ = "no"
    if .p - .q > 10
        .ok$ = "yes"
    endif
    @checkIs: "T6", "400 Hz ridge over 10 dB in the decay map", "yes", .ok$
    removeObject: niId
    # false alarms: the same room without the added tone
    .high = 0
    for .i to 3
        @noiseIr: 0.5, 2
        @synth: niId, 1.5, 4, 0.05, 0
        @measureSynth
        selectObject: rsId# [1]
        .n = Get number of rows
        for .j to .n
            .c$ = Get value: .j, "confidence"
            if .c$ = "high"
                .high = .high + 1
            endif
        endfor
        removeObject: niId
    endfor
    @check: "T6", "high-confidence false alarms, 3 plain rooms", 0, .high, 0, "", 0
endproc

procedure testNoise
    @testSweep: 53, 20000, 10, 48000
    @noiseIr: 0.8, 2
    .h = niId
    # noise level re the RMS of the recorded sweep
    .snr# = { 40, 20, 0, -20, -45 }
    for .i to 5
        @synth: .h, 1.5, 4, 0.05, 0
        selectObject: syId
        .r = Get root-mean-square: 1.5, 1.5 + s_T
        syN = .r * 10 ^ (-.snr# [.i] / 20)
        Formula: "self + randomGauss (0, syN)"
        @measureSynth
        .n$ = "SNR " + string$ (.snr# [.i]) + " dB"
        if .snr# [.i] = -45
            .s$ = "usable"
            if al_fatal = 1 or st_done = 0
                .s$ = "refused"
            endif
            @checkIs: "T7", .n$ + ": measurement", "refused", .s$
        else
            @getM: "peak_to_noise"
            .ptn = gm
            @getM: "T30"
            .t3 = gm
            @getM: "T20"
            .t2 = gm
            # whatever is reported must be right; N/A is always acceptable
            .bad = 0
            if .t3 <> undefined
                if abs (.t3 / 0.8 - 1) > 0.08
                    .bad = 1
                endif
            endif
            if .t2 <> undefined
                if abs (.t2 / 0.8 - 1) > 0.08
                    .bad = 1
                endif
            endif
            @fmt: .t2, 3
            .a$ = fmt$
            @fmt: .t3, 3
            .s$ = "wrong"
            if .bad = 0
                .s$ = "true or N/A"
            endif
            @checkIs: "T7", .n$ + ": T20 " + .a$ + ", T30 " + fmt$, "true or N/A", .s$
            if .snr# [.i] >= 20
                .s$ = "no"
                if .t2 <> undefined
                    .s$ = "yes"
                endif
                @checkIs: "T7", .n$ + ": T20 available", "yes", .s$
            endif
            if .snr# [.i] = -20
                .s$ = "no"
                if .t3 = undefined and (qLevel# [1] >= 1 or al_fatal = 1)
                    .s$ = "yes"
                endif
                @checkIs: "T7", .n$ + ": T30 withdrawn and flagged", "yes", .s$
            endif
        endif
    endfor
    removeObject: .h
endproc

procedure verdictIs: .name$, .exp$
    .g$ = "accepted"
    if al_fatal = 1
        .g$ = "refused"
    endif
    @checkIs: "T8", .name$, .exp$, .g$
endproc

procedure testIncomplete
    @testSweep: 53, 20000, 10, 48000
    @noiseIr: 0.6, 1.5
    .h = niId
    # truncated sweep
    @synth: .h, 1, -2, 0.05, 1e-6
    @measureSynth
    @verdictIs: "recording ends 2 s before the sweep does", "refused"
    # no tail
    @synth: .h, 1, 0.15, 0.05, 1e-6
    @measureSynth
    @verdictIs: "only 0.15 s after the sweep", "accepted"
    @getM: "T30"
    @checkIs: "T8", "  T30 from that recording", "N/A", gm$
    .s$ = "no"
    if qLevel# [1] >= 1
        .s$ = "yes"
    endif
    @checkIs: "T8", "  quality flagged", "yes", .s$
    # no leading silence, and a late start
    @synth: .h, 0, 4, 0.05, 1e-6
    selectObject: syId
    .cut = Extract part: 0.5, s_T + 4, "rectangular", 1, "no"
    removeObject: syId
    syId = .cut
    @measureSynth
    @verdictIs: "recording starts 0.5 s into the sweep", "accepted"
    @check: "T8", "  detected onset", -0.5, al_onset, 0.03, "s", 3
    @checkIs: "T8", "  status", "Warning", al_status$
    @getM: "T30"
    @check: "T8", "  T30 (true 0.6)", 0.6, gm, 0.04, "s", 3
    # clipping
    @synth: .h, 1.5, 4, 0.05, 1e-6
    selectObject: syId
    .p = Get maximum: 0, 0, "None"
    syP = .p * 0.6
    Formula: "min (syP, max (-syP, self))"
    @measureSynth
    .s$ = "no"
    if clipN [1] > 0 and qLevel# [1] >= 1
        .s$ = "yes"
    endif
    @checkIs: "T8", "clipped below full scale: detected, flagged", "yes", .s$
    # other sweep settings
    @testSweep: 53, 20000, 9, 48000
    @synth: .h, 1.5, 4, 0.05, 1e-6
    .w = syId
    @testSweep: 53, 20000, 10, 48000
    syId = .w
    @measureSynth
    @verdictIs: "a 9 s sweep read as a 10 s sweep", "refused"
    @testSweep: 20, 20000, 10, 48000
    @synth: .h, 1.5, 4, 0.05, 1e-6
    .w = syId
    @testSweep: 53, 20000, 10, 48000
    syId = .w
    @measureSynth
    @verdictIs: "a 20 Hz sweep read as a 53 Hz sweep", "refused"
    # reversed
    @synth: .h, 1.5, 4, 0.05, 1e-6
    selectObject: syId
    Reverse
    @measureSynth
    @verdictIs: "time-reversed recording", "refused"
    .s$ = "no"
    if al_reversed = 1
        .s$ = "yes"
    endif
    @checkIs: "T8", "  recognized as reversed", "yes", .s$
    # weak bass is a limitation, not a failure
    selectObject: .h
    .hp = Filter (pass Hann band): 300, 0, 60
    @synth: .hp, 1.5, 4, 0.05, 2e-4
    @measureSynth
    @verdictIs: "loudspeaker without output below 300 Hz", "accepted"
    @bandValue: 125, "T30_s"
    .s$ = "N/A"
    if bv <> undefined
        .s$ = "reported"
    endif
    @checkIs: "T8", "  T30 in its empty 125 Hz band", "N/A", .s$
    removeObject: .h, .hp
endproc

procedure testDrift
    # standard Load: rough value only, no correction
    @testSweep: 53, 20000, 10, 48000
    @noiseIr: 0.6, 1.5
    Formula: "if col = 1 then 0.6 else self * 0.05 fi"
    @synth: niId, 1.5, 4, 0.5, 1e-5
    selectObject: syId
    .r = Resample: s_fs * (1 + 300 / 1e6), 50
    Override sampling frequency: s_fs
    removeObject: syId
    syId = .r
    @measureSynth
    @check: "T9", "rough drift from section timing, true 300 ppm", 300, al_driftRough, 40, "ppm", 0
    @check: "T9", "  exhaustive evaluations in the Full profile", 0, df_evals, 0, "", 0
    .s$ = "no"
    if qLevel# [1] >= 1 and al_drift = undefined
        .s$ = "yes"
    endif
    @checkIs: "T9", "  reported, not corrected", "yes", .s$
    removeObject: niId
    a_profile = 3
    a_drift = 1
    @applyProfile
    @testSweep: 53, 20000, 10, 48000
    @noiseIr: 0.6, 1.5
    # direct sound 4 dB below the total reverberant energy
    Formula: "if col = 1 then 0.6 else self * 0.2 fi"
    .h = niId
    .ppm# = { 0, 50, -120, 400 }
    for .i to 4
        .e = .ppm# [.i]
        @synth: .h, 1.5, 4, 0.5, 1e-5
        if .e <> 0
            # recorder clock fast by e: more samples for the same sound
            selectObject: syId
            .r = Resample: s_fs * (1 + .e / 1e6), 50
            Override sampling frequency: s_fs
            removeObject: syId
            syId = .r
        endif
        @measureSynth
        @check: "T9", "drift estimate, true " + string$ (.e) + " ppm", .e, al_drift, max (3, 0.03 * abs (.e)), "ppm", 1
        # what drift destroys is high-frequency coherence of the direct sound
        .bw = 2 * (0.5 * (dc_hi + dc_zHi) - 0.5 * (dc_lo + dc_zLo)) / s_fs
        # interpolated, because the pulse can fall between two samples
        selectObject: irFullId# [1]
        .p = Get maximum: -0.002, 0.002, "sinc70"
        @check: "T9", "  direct-sound peak", 0.5 * 0.6 * .bw, .p, 0.02, "", 3
        @bandValue: 8000, "T30_s"
        @check: "T9", "  T30 at 8 kHz (true 0.6)", 0.6, bv, 0.04, "s", 3
    endfor
    # far position: direct sound 18 dB below the reverberant energy
    selectObject: .h
    Formula: "if col = 1 then self else self * 2.5 * sqrt (1.35) fi"
    @synth: .h, 1.5, 4, 0.5, 1e-5
    selectObject: syId
    .r = Resample: s_fs * (1 + 200 / 1e6), 50
    Override sampling frequency: s_fs
    removeObject: syId
    syId = .r
    @measureSynth
    .s$ = "no"
    if df_evals <= 170
        .s$ = "yes"
    endif
    @checkIs: "T9", "search stays within 170 evaluations", "yes", .s$
    .g = al_drift
    if .g = undefined
        .g = 200
    endif
    @check: "T9", "far position, true 200 ppm (or no estimate)", 200, .g, 12, "ppm", 1
    removeObject: .h
    a_profile = 2
    a_drift = 0
    @applyProfile
endproc

procedure testRates
    .fs# = { 44100, 48000, 96000 }
    for .i to 3
        @testSweep: 53, 20000, 6, .fs# [.i]
        @noiseIr: 0.7, 2
        @synth: niId, 1.5, 3, 0.05, 0
        @measureSynth
        @getM: "T30"
        @check: "T10", "T30 at " + string$ (.fs# [.i]) + " Hz (true 0.7)", 0.7, gm, 0.035, "s", 3
        removeObject: niId
    endfor
    # recording rate different from the sweep rate
    @testSweep: 53, 20000, 6, 48000
    @noiseIr: 0.7, 2
    @synth: niId, 1.5, 3, 0.05, 0
    selectObject: syId
    .r = Resample: 44100, 50
    removeObject: syId
    syId = .r
    @measureSynth
    @getM: "T30"
    @check: "T10", "44100 Hz recording of a 48000 Hz sweep", 0.7, gm, 0.035, "s", 3
    @check: "T10", "  onset after resampling", 1.5, ir_onset [1], 0.0005, "s", 5
    removeObject: niId
    @testSweep: 20, 20000, 10, 48000
    @noiseIr: 1.8, 3.5
    @synth: niId, 1.5, 4, 0.05, 0
    @measureSynth
    @bandValue: 63, "T20_s"
    @check: "T10", "63 Hz T20 with a 20 Hz sweep (true 1.8)", 1.8, bv, 0.45, "s", 3
    removeObject: niId
endproc

# Closed forms. A direct pulse of energy D followed by an exponential decay
# of energy R and rate a = 6 ln 10 / T has
#   early(t) = D + R (1 - exp (-a t)),  late(t) = R exp (-a t),
#   Ts = (R / a) / (D + R).
# The decay uses random signs of fixed size, so its energy envelope is
# exactly the closed form instead of a random draw around it.
procedure testMetrics
    @testSweep: 53, 20000, 10, 48000
    tmT = 0.9
    .a = 6 * ln (10) / tmT
    tmD = 1
    .h = Create Sound from formula: "hm", 1, 0, 3, s_fs, "if randomInteger (0, 1) = 1 then 1 else -1 fi * 0.02 * 10 ^ (-3 * x / tmT)"
    # discrete energy of the tail, then add the direct pulse
    .rr = 0.02 ^ 2 / (1 - exp (-.a / s_fs)) * exp (-.a * 0.5 / s_fs)
    Formula: "if col = 1 then tmD else self fi"
    .rr = .rr - 0.02 ^ 2
    @synth: .h, 1.5, 4, 0.4, 0
    @measureSynth
    .l50 = .rr * exp (-.a * 0.05)
    .l80 = .rr * exp (-.a * 0.08)
    .tot = tmD ^ 2 + .rr
    @getM: "C50"
    @check: "T11", "C50", 10 * log10 ((.tot - .l50) / .l50), gm, 0.2, "dB", 2
    @getM: "C80"
    @check: "T11", "C80", 10 * log10 ((.tot - .l80) / .l80), gm, 0.2, "dB", 2
    @getM: "D50"
    @check: "T11", "D50", 100 * (.tot - .l50) / .tot, gm, 1, "%", 1
    @getM: "Ts"
    @check: "T11", "Ts", 1000 * .rr / .a / .tot, gm, 1, "ms", 1
    removeObject: .h
endproc

procedure testRegularization
    # a recording gain must come back as gain, at any lambda in range
    @testSweep: 53, 20000, 10, 48000
    @deltaIr: 0.01
    for .i to 2
        a_regDb = -80 + 40 * (.i - 1)
        @synth: dlId, 1, 4, 0.25, 0
        @measureSynth
        @frRange: "smooth_3_dB"
        @check: "T12", "gain 0.25 at lambda " + string$ (a_regDb) + " dB, highest", -12.04, fx_max, 0.1, "dB", 2
        @check: "T12", "gain 0.25 at lambda " + string$ (a_regDb) + " dB, lowest", -12.04, fx_min, 0.1, "dB", 2
    endfor
    a_regDb = -60
    # zero-padding: a reflection at the very end of the tail must not wrap
    selectObject: dlId
    Remove
    .h = Create Sound from formula: "hw", 1, 0, 3.9, s_fs, "if col = 1 then 1 else if col = 182401 then 0.5 else 0 fi fi"
    @synth: .h, 1, 4, 1, 0
    @measureSynth
    selectObject: irFullId# [1]
    .p = Get maximum: 3.795, 3.805, "None"
    .m = Get maximum: -5, -0.1, "None"
    .l = Get minimum: -5, -0.1, "None"
    @check: "T12", "echo at 3.8 s, level re direct", -6.02, 20 * log10 (.p / ir_peak [1]), 0.05, "dB", 3
    .q$ = "no"
    if 20 * log10 (max (.m, -.l) / ir_peak [1]) < -60
        .q$ = "yes"
    endif
    @checkIs: "T12", "negative lags empty (below -60 dB)", "yes", .q$
    # out-of-band noise must not be amplified
    @deltaIr: 0.01
    @synth: dlId, 1.5, 4, 1, 0.001
    @measureSynth
    @column: frId# [1], "frequency_Hz"
    .f# = column#
    @column: frId# [1], "smooth_6_dB"
    .v# = column#
    .mx = -1e30
    for .i to size (.f#)
        if .f# [.i] < dc_zLo or .f# [.i] > dc_zHi
            .mx = max (.mx, .v# [.i])
        endif
    endfor
    .q$ = "no"
    if .mx < 0.5
        .q$ = "yes"
    endif
    @checkIs: "T12", "no gain above 0 dB outside the sweep", "yes", .q$
    # phase: a pure delay of 100 samples keeps a symmetric pulse
    selectObject: irId# [1]
    .p1 = Get value at sample number: 1, round (0.02 * s_fs) + round (ir_dirPk [1] / 1000 * s_fs + 0.5) - 8
    .p2 = Get value at sample number: 1, round (0.02 * s_fs) + round (ir_dirPk [1] / 1000 * s_fs + 0.5) + 8
    @check: "T12", "pulse symmetry, 8 samples either side", 0, (.p1 - .p2) / ir_peak [1], 0.01, "", 4
    selectObject: dlId
    Remove
endproc

procedure testModes
    @testSweep: 53, 20000, 10, 48000
    g_L = 5
    g_W = 4
    g_H = 4
    @noiseIr: 0.5, 2
    @synth: niId, 1.5, 3, 0.05, 0
    @measureSynth
    selectObject: modeTabId
    .f = Get value: 1, "frequency_Hz"
    .t$ = Get value: 1, "type"
    .d$ = Get value: 2, "degenerate"
    @check: "M1", "first mode of 5 x 4 x 4 m at 20 C", 343.42 / 10, .f, 0.01, "Hz", 3
    @checkIs: "M1", "its type", "axial", .t$
    @checkIs: "M1", "modes 0-1-0 and 0-0-1 kept as degenerate", "yes", .d$
    @check: "M1", "Schroeder frequency from the measured T", 2000 * sqrt (rt_mid [1] / 80), md_schroeder, 0.01, "Hz", 1
    # changing a decay setting reruns only the affected stages
    @getM: "T30"
    .t = gm
    a_noise = 2
    @staleFrom: "decay"
    @runAnalysis
    ch = 1
    a_noise = 1
    @staleFrom: "decay"
    @runAnalysis
    ch = 1
    @getM: "T30"
    @check: "S1", "T30 after switching a setting and back", .t, gm, 0, "s", 3
    # Quick leaves secondary results out; opening a view adds them, equal to
    # those of a Full run
    @bandValue: 1000, "T30_s"
    .b = bv
    selectObject: recId
    .r = Copy: "again"
    a_profile = 1
    @applyProfile
    @adoptRecording: .r, "synthetic"
    @runAnalysis
    .s$ = "missing"
    if rtId# [1] = 0 and rsId# [1] = 0 and sdId# [1] = 0
        .s$ = "not calculated"
    endif
    @checkIs: "S2", "Quick: bands, resonances, decay map", "not calculated", .s$
    @getM: "T30"
    @check: "S2", "Quick: T30 as in Full", .t, gm, 0, "s", 3
    v_ch = 1
    @ensureBands
    ch = 1
    @bandValue: 1000, "T30_s"
    @check: "S2", "bands on demand: T30 at 1 kHz as in Full", .b, bv, 0, "s", 3
    a_profile = 2
    @applyProfile
    removeObject: niId
endproc
