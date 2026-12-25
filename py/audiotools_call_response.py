#!/usr/bin/env python3
# ============================================================
# Praat AudioTools Plugin
# Script:      audiotools_call_response.py
# Author:      Shai Cohen
# Affiliation: Department of Music, Bar-Ilan University, Israel
# Version:     0.5.1 (2026) - Corpus only as a partner
# Explicit passthrough disables musical processing and corpus storage.
# License:     MIT License
# Repository:  https://github.com/ShaiCohen-ops/Praat-plugin_AudioTools
#
# Description:
#   Capture + decision engine for AudioTools Intelligent Musical Call &
#   Response.  Two ways of running:
#
#   v0.2.0 CONTINUOUS ENGINE  (command: serve)
#     Started ONCE per performance (Praat -> blocking "launch" -> detached
#     "serve" process) and alive for the whole session:
#       input callback -> in_q -> DETECT+ANALYSE thread -> render_q
#         -> RENDER thread (headless "praat --run AudioTools_CallResponse.praat"
#            in render mode = the six AudioTools scripts, unmodified)
#         -> play_q -> PLAY thread -> output callback
#     The microphone stream stays open during analysis, rendering and
#     playback.  Python plays ONLY the WAV rendered by Praat (or, exactly as
#     in v0.1.3, the untransformed phrase when nothing qualifies or every
#     render fails - always logged).
#
#   v0.1.3 TURN-TAKING  (commands: listen / analyze, one process per turn)
#     Unchanged: opens the mic, records one phrase, analyses it, writes the
#     phrase WAV + decision file, exits; Praat renders and plays.
#
#   Both paths share the same feature extraction, scoring, eligibility
#   gates, parameter mapping and phrase detector.
#
# Changelog v0.5.1 - Corpus only as a partner (from v0.5.0):
#   Response mode corpus_only; every other mode is unchanged.
#   NO ANSWER to a phrase that is not playing: more than half of its energy
#     is speaker leakage, or it hardly rises above the room noise, or it has
#     no pitch and is 25 dB softer than the performer's median phrase (from
#     the 4th phrase on; needs Follow live input, which the presets switch
#     on).  Such a phrase does not move the follower or the influence history.
#     25 dB: room noise in two live logs was 35 and 42 dB below the median,
#     the softest labelled breath 12 dB.
#   SECOND VOICE: Polyphonic_density was ignored in this mode.  It now adds a
#     second corpus sound to an answer, only one that also reached the
#     minimum similarity (never an unrelated one), also unprocessed.
#   The classifier, the six scripts, similarity and arguments are unchanged.
#
# Changelog v0.5.0 - The choice follows the performer (from v0.4.22):
#   Calibrated on 29 flute gestures labelled by the performer.  0.4.22 agreed
#   with his first choice in 6 of 29, this version in 27 (25 when each gesture
#   is predicted from the other 28; the rules themselves were designed with
#   all of them in view, so expect less on new playing).
#   KINDS: a gesture is first described by what stands out -
#     held tone, crescendo, even air ............ Paulstretch
#     fast scale (steps), changing noise ........ Markov
#     slow melody with leaps .................... MDS
#     trill, bend, continuous glissando ......... Spiral
#     repeated attacks, single short attack ..... Groove
#     none of these ............................. the 0.4 scores
#     The kind has 75 % of the weight, the 0.4 scores 25 %.  8-Channel Speed
#     Deviations was never a first choice: it remains for the rest.  New
#     features: note_rate, held_ratio.  All limits are in KIND.
#   ELIGIBILITY: gates that were musical assumptions (voiced, percussive ...)
#     give way to a clear kind; what a script needs technically stays.  MDS
#     finds legato notes at small dips (smaller Silence_threshold_dB).
#   PAUSES: 42 dB below the loudest playing is a pause, also when breath or
#     key noise stands above the room; gestures were merged across breaths.
#   Unchanged: the six scripts, memory, influence, polyphony, leakage gate,
#     form and arguments.
#   LIMITS: one instrument, one session, one performer.  Repeated notes in any
#     music now lead to Groove.  A wide vibrato (about 1 st) can read as a bend,
#     a glissando with vibrato as a scale.
#   Self-test: 3 new tests; 2 older ones accept Paulstretch for even noise.
#
# Changelog v0.4.22 - Spiral, high sounds (from v0.4.21):
#   Since 0.4.20 fundamentals up to 4200 Hz are recognised, but the pitch
#   range sent to Spiral Pitch Dance still ended at 1200 Hz (floor at most
#   400 Hz): Praat analysed a whistle one or more octaves too low and the
#   answer came out too low.  The limits are now 6300 / 2940 Hz (1.5 x / 0.7 x
#   4200), here and in AudioTools_CallResponse.praat.  Nothing changes while
#   the phrase stays between 50 and ~570 Hz.  Nothing else was changed.
#   Self-test: 1 new test.
#
# Changelog v0.4.21 - Room noise and memory (from v0.4.20):
#   Found in the first physical test of 0.4.20.  Unchanged: classifier,
#   feature formulas, parameters, the six transformations, retrieval,
#   polyphony, the leakage model, form and arguments.
#   PHRASE ENDS: the noise floor follows the quietest moments of the room.
#     Where the noise fluctuates (rumble) it stood 8-10 dB above that floor,
#     over the END threshold: 4 s of silence did not end a phrase, separate
#     gestures were merged, and silence itself started phrases.  Now the
#     detector learns how far the room rises above its floor (95th percentile
#     of the last 10 s without playback) and keeps both thresholds above it;
#     after a pause one stray frame no longer restarts the silence.  In even
#     noise the thresholds are those of 0.4.20.
#   MEMORY: a phrase that is mostly speaker leakage was kept out of Corpus A,
#     but the answer made FROM it entered Corpus B and was recalled later.
#     Now neither is remembered, nor used for the background.  The same holds
#     for a phrase hardly above the room noise (loud frames < 6 dB over the
#     start threshold) and for one over playback with less than Min_phrase_s
#     of its own sound.  All of them are still answered.
#   LIMITS: playing within the first ~2 s, before the room is known, can
#     still merge the first two gestures; very strong, irregular room noise
#     can still trigger.
#   Self-test: 3 new tests; 1 older one adapted (0.4.13 now also has no false
#     trigger there, so automatic calibration can only equal it).
#
# Changelog v0.4.20 - Listening (from v0.4.19):
#   What the engine HEARS.  Unchanged: the scoring weights and thresholds of
#   the classifier, the parameter formulas, the six transformations, sonic
#   memory, influence, polyphony, the adaptive gate, form and arguments.
#   NOISY GESTURES: steady noise was discarded as "background" after 1.5 s.
#     A gesture ends, a fan does not:
#       - a clear entry (>= 12 dB above the floor within 0.25 s) may stay
#         steady for up to 8 s; if it ends before, it is a phrase;
#       - noise whose spectrum moves (> 2 dB between 0.25 s blocks) is never
#         background;
#       - slow or small rises are learned after 1.5 s, and steady noise that
#         goes on after 8 s is discarded and learned, unanswered, as before.
#   ANALYSIS REGION: the phrase audio keeps its pre-roll and tail (Praat and
#     the memory get it unchanged), but envelope, pitch, spectrum and rates
#     are measured from the first to the last active frame.  The room noise
#     no longer counts as "dynamics".  The Praat-emulating parts (MDS and
#     Groove segmentation) still see the whole file, as their scripts do.
#   ACTIVITY MASK: a steady sound is active (its own 5th percentile was taken
#     for the room noise: active_ratio 0).  Live phrases use the detector's
#     measured floor.  The envelope is no longer smoothed towards 0 dBFS at
#     its two ends.
#   PITCH: fundamentals up to 4200 Hz (above ~1200 Hz they were read one or
#     more octaves too low); below that, results are unchanged.  Digital
#     silence (a gated microphone) is unvoiced, not a 1200 Hz tone.
#   DIRECT ECHO: 2 ms / 3 ms anti-click ramps at the two ends of a copy.
#   LIMITS: steady noise with a clear entry that lasts more than 8 s is still
#     discarded, and a fan switched on in the room holds the detector for
#     those 8 s.  Tones under ~1 s still show their attack and decay as
#     dynamics.  The classifier's preference for Speed Deviation is not
#     addressed here (0.5.0).
#   Self-test: 6 new tests; 3 older ones adapted (anti-click ends; a session
#     folder recreated).
#
# Changelog v0.4.19 - Technical stability (from v0.4.18):
#   No musical change: classifier, features, parameters, memory, influence,
#   the six transformations and the polyphony are untouched.
#   FIX noise floor stuck during playback: a noisy gesture learned as
#     background raised the floor, and while anything was playing (the
#     background layer: nearly always) it could not come down again - the
#     engine stayed deaf to normal playing.  Now, during playback:
#       1. the RAW input well below the floor lowers it (raw, not the
#          residual: over-subtraction still cannot drag it down);
#       2. when leakage keeps the raw input high, a residual that stays below
#          a LEARNED floor for 1 s restores the floor measured before that
#          learning - never anything lower.
#       3. until such a learned "background" is settled (it has gone, or it was
#          heard for 15 s) the gate does not adapt either: the same gesture
#          also raised the gate's own residual floor for 30 s and more.
#   FIX input / output timing: the adaptive gate asked for the output of
#     "now"; when the output callback had not run yet the ring answered with
#     zeros, i.e. "silence", and the gate was blind to the speakers.
#       - StreamClock: each stream's samples are placed on one computer-time
#         axis (sample position + the earliest callbacks of the last 2 s), so
#         bursts and late callbacks do not move them and two independent
#         device clocks are both followed.
#       - a microphone frame waits until the output of its own moment is
#         KNOWN.  No fixed delay: it waits as long as this sound card needs
#         (0 when the output is already there), at most REF_WAIT_MAX_S.
#       - output that never arrives is "unknown", not silence: counted,
#         shown, and never used to fit the leakage model.
#   Edge cases (second pass):
#       - unknown reference: no update of the gate's noise bands, residual
#         floor or leakage model, also for as long as the delay and the
#         reverberant memory still reach back to it; a phrase with more than
#         25 % of it is kept, marked "unknown", never judged.
#       - learned room noise that stops after it was accepted (15 s): the
#         floor from before it stays available without a time limit.  The gate
#         knows the noise spectrum and notices its absence under leakage.
#       - underflow / overflow / lost samples: the output history is kept as
#         separate continuous runs, a break moves only what follows it and the
#         break itself is unknown.  Input after a break keeps its own time.
#   FIX calibration report: microphone / instrument and speaker leakage are
#     reported separately; a leakage model that could not be fitted although
#     the test sound was heard is PARTIAL, not SUCCESS.
#   Diagnostics: summary line "sync ...", status gate_sync_ms, gate_ref_missing.
#   Self-test: 9 new tests (asynchronous callbacks, drifting clocks, missing
#     reference, noise then playing, calibration, the edge cases above).
#
# Changelog v0.4.18 - Staggered polyphonic Direct Echo:
#   Each captured phrase schedules up to 3 original copies (configurable),
#   with distinct onset times. Spacing is shortened for short phrases so
#   the copies overlap. Extra copies use free slots only; the primary
#   answer retains FIFO allocation. No memory, processing or voice stealing.
#   The status distinguishes sounding from scheduled voices.
#
# Changelog v0.4.17 - Direct Echo playback dialog (from v0.4.16):
#   Praat opens the Direct Echo voice settings automatically in interactive
#   runs; headless runs retain the existing opt-in. Engine behaviour unchanged.
#
# Changelog v0.4.16 - Polyphonic Direct Echo (from v0.4.15):
#   Four overlapping original phrases by default, or user-selected polyphony
#   and voice limit. At capacity foreground answers wait, never steal another
#   foreground voice. Existing bounded queues, peak protection and feedback
#   gate remain active. No memory, layers, background or artistic processing.
#
# Changelog v0.4.14 - Automatic microphone and gate calibration (from v0.4.13):
#   NEW --auto-calib 1 (Praat: Advanced settings > Auto_calibrate_gate; off
#     by default; adaptive gate only - ignored with off / legacy).  Before
#     phrase detection starts, three stages (details and the mathematical
#     rules in the block comment above class AutoCalibrator):
#       1/3 room noise (1.5 s): noise level, the floor the detector learns,
#           the loudest 30 ms-held noise; digital silence / > -30 dBFS /
#           > 20 dB spread = invalid
#       2/3 speaker leakage: the v0.4.13 calibration_burst() and
#           EchoGate.calibrate() unchanged, plus the received level per
#           side on the frames where that side's pulses were on (delay
#           applied, transitions excluded, noise subtracted), coupling and
#           the leakage of an answer at the response level (reverberant
#           energy included)
#       3/3 live instrument (1 s get-ready + 5 s): typical and soft playing
#           level from 30 ms-held 0.5 s passage peaks (gaps, decays and
#           crescendo entries excluded), clipping, too little signal
#     Sensitivity: S = clamp(original, S_lo, S_hi), S_lo = 4 + (noise peak
#     - floor) + 1.5 (phrases can end), S_hi = soft - 6 - floor (soft
#     playing 6 dB above the start threshold); S_lo if they cross (reported).
#     The detector's floor is seeded from stage 1.  The gate's constants
#     are NOT changed; during playback it decides as before (multiband
#     model, double-talk, verdicts, live adaptation).  The report REPLAYS
#     the recorded passages over an answer's measured leakage through the
#     gate's own rules and says whether typical / soft playing stands out.
#     --calib-burst is implied (the test sound is played once).
#     FAILED / INTERRUPTED: nothing is applied (original sensitivity and
#     floor), the session continues as v0.4.13; a valid stage 2/3 keeps its
#     leakage model, as Calibration_sound did.
#     Detection is held during the stages and until 0.3 s of quiet after
#     stage 3/3 (at most 3 s); nothing recorded reaches a phrase, a corpus,
#     the history or the level follower.
#   Status: autocal, autocal_stage, autocal_left, autocal_age, autocal_ver,
#     autocal_line, autocal_msg, autocal_<measurement>; the full report is
#     calibration_report.txt (read by Praat, removed with the session); the
#     summary and the debug log keep the report and the measurements.
#   With --auto-calib 0 the engine is unchanged: identical phrases to the
#     v0.4.13 file on the same scenes (verified, see the delivery notes).
#   Self-test: 11 new tests (simulated rooms - preliminary) and a table
#     comparing v0.4.13, v0.4.13 + calibration sound and v0.4.14.
#
# Changelog v0.4.13 - Adaptive envelope gate (from v0.4.12):
#   PROBLEM: with loudspeakers and an open microphone the answers started
#   phrases of their own.  The leakage guard (v0.2) looks for a delayed,
#   scaled COPY of the output in the input waveform; loudspeaker
#   colouration, reverberation and clock drift destroy that correlation,
#   so in a real room its gain was rarely learned and its 75 % rule
#   rarely fired.
#   NEW: feedback protection has three modes (--gate-mode):
#     off       no protection (the path is still estimated for the warning)
#     legacy    the v0.4.12 leakage guard, unchanged
#     adaptive  (default) the EchoGate - see the block comment above the
#               class.  In short:
#       1. A multiband ENVELOPE model predicts the leakage: 21 bands
#          (~1/3 octave), 10 ms frames; per band non-negative gains for
#          the left, right and mid reference plus two decaying terms
#          (reverberation); the delay (0-0.8 s, device latency included)
#          from the onsets.  Input and output are aligned by wall-clock
#          time, so separate device clocks cannot drift apart; +-20 ms of
#          jitter is tolerated and a changed delay is followed.
#       2. The detector judges the RESIDUAL: the input minus 6 dB x the
#          predicted leakage per band, which must also stand above the
#          residual the model is known to leave with playback alone (a
#          learned floor).  Without playback the residual is the input:
#          detection is exactly v0.4.12.  The microphone is never closed
#          - energy the playback does not explain opens the gate at any
#          time (double-talk).
#       3. Every phrase that overlaps playback is JUDGED when it ends, in
#          hindsight, with a model fitted to that phrase and its
#          surroundings: playback only -> discarded before the brain.
#          A lead-in or tail that is only playback is left out of the
#          phrase (the audio itself is never modified).
#       4. The model learns only from playback heard OUTSIDE phrases and
#          from phrases judged playback-only, changes slowly once
#          established, and never from a phrase the performer may be in.
#     --calib-burst 1 (off by default): a 1.35 s calibration sound at
#       start (pulsed noise, left then right).  Never played otherwise.
#   SONIC MEMORY / ANALYSIS: playback-only phrases never reach the brain
#     (no Corpus A item, no influence history, no level follower).  Every
#     job carries contam (share of its energy that is predicted leakage)
#     and contam_state (clean / light / contaminated / heavy / unknown):
#     written to the decision, stored with the Corpus A item, >= 25 %
#     not counted by the follower, >= 50 % answered but not stored in
#     Corpus A and not part of the influence history.
#   DIAGNOSTICS: status fields gate_*; events for suppressed triggers,
#     discarded phrases and phrases accepted over playback; a "gate"
#     summary line; with a debug log one gate line per second.  The log
#     is kept after STOP when Praat places it outside the session.
#   With the adaptive gate the background layer no longer pauses on
#     leakage (it is predicted like every other voice) and the "use
#     headphones" warning is not raised.
#   LIMITS (see the delivery notes): this is not echo cancellation - the
#     recorded phrase still contains the playback under it; a gesture
#     weaker than the leakage at the microphone is detected only where
#     its bands are free; a performer who starts and stops exactly with
#     every answer cannot be told from a loudspeaker.
#   Self-test: 9 new tests drive the real engine chain offline through
#     simulated rooms (preliminary - not a validation of a live room).
#
# Changelog v0.4.12 - Performer display (from v0.4.11):
#   Engine unchanged except: det_event_age is reported with 0.1 s
#   resolution (the Praat display holds PHRASE CAPTURED for 2 s).
#
# Changelog v0.4.11 - Reliable phrase ends (from v0.4.10):
#   FIX (regression in v0.4.10): the stable noise floor learned a rise of
#     the room / microphone noise only after 4 s.  When the noise rose
#     6-8 dB just after calibration (Windows gain control, mic
#     "enhancements") and the performer began within those 4 s, the noise
#     stayed above the END threshold and no phrase ever ended (only the
#     12 s splits).  Now a FLAT input above the floor (< 2 dB variation
#     over 0.3 s) is learned within 0.3 s, as in v0.4.9; a crescendo is not
#     flat, so it stays protected.
#   FIX (also in v0.4.9 and earlier): calibration on digital silence set the
#     floor to -200 dBFS, so microphone noise counted as playing for the
#     rest of the session.  Calibration now ignores frames below -100 dBFS,
#     waits for 0.5 s of real input (3 s at most, else -80), and the floor
#     never goes below -90 dBFS.
#   NEW release of a stuck phrase: if the last 1.5 s of a phrase are flat
#     (< 3 dB), noise-like (spectral flatness > 0.25) and >= 10 dB below
#     the phrase peak, that is background, not playing: the phrase ends
#     where it began (ended_by "background") and the floor learns it.  A
#     phrase that is ONLY flat noise is discarded (no answer).
#   CHANGED steady background at Max_phrase_s: only flat AND noise-like
#     (a held tone is never turned into background; the "flat twice in a
#     row" rule of v0.4.10 is gone).
#   Display: the last detector event for 3 s - phrase end (silence) /
#     split at Max_phrase_s (continues) / background learned / noise or
#     too short, ignored.
#
# Changelog v0.4.10 - Phrase detection (from v0.4.9):
#   FIX crescendos were never detected: in LISTENING the noise floor rose
#     3 % per 10 ms with any input below the threshold, so a gradual entry
#     (2-3 s fade-in, even when it then held a loud tone) pulled the
#     threshold up with it.  The floor now learns only from input within
#     3 dB of it (slowly), falls quickly, and learns a change of room noise
#     only after 4 s of higher quiet input without a phrase.
#   NEW gradual entries: every phrase is captured from where its rise
#     began (walking back while above floor + 3 dB, up to 2 s) - the soft
#     opening of a gesture belongs to it.  (A "soft rise" trigger below the
#     threshold was tried and left out: a step in room noise looks the
#     same.  Very quiet playing = lower Sensitivity_dB.)
#   FIX long phrases: at Max_phrase_s the phrase was cut wherever it was
#     and the next one began after a fresh onset (part of the sound fell
#     between them).  Now it is cut at its quietest point in the last 30 %
#     and the rest continues directly as the next phrase.  A phrase that
#     reaches the limit completely flat (< 4 dB between quiet and loud) and
#     noise-like (a fan switched on) - or flat twice in a row - is steady
#     background: the floor learns it and the chain stops (otherwise steady
#     noise could chain phrases forever).  A held tone is not affected.
#   Display: the level meter is the detector's own frame level (max of the
#     last 100 ms), and the status carries det_state, floor / start / end
#     thresholds and the accumulated quiet (Praat: DETECTOR line, threshold
#     marks on the meter, READY no longer shown during a phrase).
#   The decision layer, memory and engines are unchanged.
#
# Changelog v0.4.9 - Influence memory fixes (from v0.4.8):
#   FIX coherence gate: it used the map's vectorised similarity, which (a)
#     did not switch PITCH mode to hybrid for an unpitched phrase and (b)
#     has no contour stage - a noise phrase vs a percussive one read 0.49
#     at the gate but 0.20 in retrieval, so an unrelated earlier phrase
#     kept influence.  The gate now calls SonicMemory.similarity itself
#     (same mode, same unpitched rule, contour stage, memory-wide scales).
#   FIX map similarity: PITCH mode falls back to hybrid weights for an
#     unpitched query, as retrieval does.
#   FIX influence arcs: their thickness was the earlier phrase's WEIGHT in
#     the model; it is now its actual SHARE of the chosen sound's score
#     (w_k * similarity(phrase_k, chosen) / total).  The debug log lists the
#     shares, trend included.
#   FIX timing: the history and the 45 s half-life use the time the phrase
#     ENDED (as played), not the time the engine analysed it - a backlog
#     no longer ages the history.
#
# Changelog v0.4.8 - Phrase-level influence memory (from v0.4.7):
#   The answer now responds to the recent HISTORY of gestures, not only to
#   the last phrase.  Retrieval scores every stored sound against the last
#   phrase AND the previous ones, each with a weight that fades with its
#   position (Influence_decay ^ k) and with time (half-life 45 s, so after
#   a long pause the history is forgotten):
#       influence(sound) = sum_k w_k * similarity(phrase_k, sound) / sum_k w_k
#   The last phrase always has weight 1.  Influence_depth 1 = exactly the
#   v0.4.7 behaviour.  Optional Trend_weight: a further query extrapolated
#   from the previous phrase to the last one (descriptor groups: last +
#   (last - previous); contours, voicing from the last) - it looks for
#   where the gesture is heading.  Minimum similarity, ranking, candidate
#   draw, contrast mode and Recall + Transform use the influence score;
#   the duplicate guard (re-captured playback) still uses the last phrase.
#   Coherence gating: an earlier phrase counts only as far as it resembles
#   the last one (similarity < 0.30: not at all - a new idea starts a new
#   history; > 0.60: fully).  Without it a sudden change of gesture was
#   answered with material pulled from the previous idea.
#   Map: the earlier phrases' share in a recall is drawn as pale lilac
#   arcs (thicker = larger share).  Display: MATCH shows "(n phrases)".
#   Defaults: depth 3, decay 0.5, trend 0 (off).  New arguments
#   --influence-depth, --influence-decay, --trend-weight.
#
# Changelog v0.4.7 - Loudness balance between the six answers (from v0.4.6):
#   Level matching (Level_matching on) is now a perceptual, burst-aware
#   STATIC gain per sound - no compression, the sound's own dynamics are
#   untouched.  Measured on emulations of the six outputs:
#   FIX stereo measurement: the RMS was taken of (L + R) / 2, so
#     decorrelated stereo (Paulstretch, Markov, 8-Channel Speed Deviations:
#     L/R correlation ~0) read up to 3 dB low and was raised +2.4..+5.8 dB
#     above its target.  Now: K-weighted (BS.1770 pre-filter) loudness of
#     the 400 ms blocks within 20 dB of the loudest, measured AS PLAYED:
#     real stereo = the two channel powers summed (BS.1770), mono and
#     dual-mono = the mono power that equal-power panning preserves.  So
#     mono, dual-mono and decorrelated stereo answers end up equally loud
#     after placement, and L and R can no longer cancel in the reading.
#   NEW burst constraint: the loudest 100 ms of a sound may be at most
#     6 dB above the role's target.  The emulated Groove Creator / MDS
#     outputs have 100 ms bursts +8..9 dB over their average (Speed
#     Deviations +6, sustained answers +1..3): they now play 2-3 dB lower
#     instead of hitting the listener with their transients.
#   FIX peak after spatialisation: the equal-power balance of a STEREO
#     source can raise one channel by up to +3 dB after level matching
#     (measured 0.90 -> 1.15).  Each voice is now scaled so its peak stays
#     <= 0.9 after placement; the mix limiter only handles overlaps.
#   Debug log: per voice the integrated and burst loudness and what limited
#     the gain (target / burst / peak / boost); summary: peak-trimmed voices.
#   Not changed: no fixed per-transformation trims (Speed Deviations already
#     lands on target on average - a trim would make it quieter than the
#     others); the standalone AudioTools scripts are untouched.
#
# Changelog v0.4.6 - Memory map (from v0.4.5):
#   NEW memory map (an arc diagram in the spirit of the OMax / DYCI2
#     memory views).  The engine writes graph.tsv to the session whenever
#     the memory or the sounding voices change (at most 4 per second); the
#     Praat Demo window draws it.  Musical behaviour is unchanged.
#     - one horizontal line = the memory: Corpus C (preloaded) on the left,
#       the performance (live phrases A, processed answers B) in time order
#       on the right.  Live phrases that are not stored (A off) still appear
#       as light points, so corpus-only answers are visible.
#     - upper arcs: similarity links (each sound's 3 nearest sounds above
#       Minimum_similarity; colour = gesture class, paler = weaker).  The
#       map uses the weighted group distance of the similarity mode; the
#       second-stage contour comparison that refines a RECALL is not drawn.
#     - lower arcs: what happened (the last 40 actions): recall (purple),
#       recall + transform (magenta), transformation phrase -> result
#       (teal); thicker = closer match, paler = older.
#     - points: sounds (A blue, B orange, C grey); a red ring marks a sound
#       that is sounding now; a red tick marks the latest phrase.
#     Links are computed vectorised: one row per new sound, one matrix for
#     Corpus C at start-up (300 sounds: well under a second).
#
# Changelog v0.4.5 - Whole answers (from v0.4.4):
#   Answers and memory sounds are no longer cut before their natural end.
#   FIX layers: a memory layer was a RANDOM excerpt (60-100 % of the sound,
#     random start) - so layers, often earlier processed answers, entered
#     mid-sound and stopped before their end.  New --layer-shape:
#     whole (default) = the complete stored sound; excerpt = from an onset
#     in the first 40 % of the sound to its natural END (never a random
#     start or an early stop).
#   FIX Corpus B: a processed answer was stored as its first Max_item_s
#     (15 s) by a raw slice - a recalled / layered answer stopped abruptly.
#     B now keeps the whole answer up to Max_response_s + 1.5 s.  Max_item_s
#     applies to live phrases (A) and Corpus C segmentation only.
#   FIX playback cap: Max_response_s + 1.5 s grace, so a natural tail
#     slightly longer than planned (e.g. Paulstretch) is kept.  A sound that
#     is still longer is cut at its QUIETEST point near the limit (never
#     inside the first 85 % of it) and faded (>= 0.5 s).  The same
#     quiet-point cut + fade is used for Corpus A storage.
#   Log: every voice records its shape - whole / excerpt a-b of c s /
#     trimmed from x to y s; summary counts trimmed voices and excerpts.
#   Unchanged and still intended: Paulstretch on a phrase longer than
#     ~10 s stretches its most stable 10 s window (planned, not a cut).
#
# Changelog v0.4.4 - Engine arguments via file (from v0.4.3):
#   FIX: "launch --args-file FILE" reads the engine arguments from a file
#     (one per line, closed by "#end"; Praat writes it as Latin-1, UTF-8 or
#     UTF-16 - all detected).  The Praat script no longer passes ~130
#     arguments on one command line, which runSubprocess cut off at about
#     1 KB on Windows (arguments lost / emptied from there on: the
#     "--w-preloaded" start-up error, or silently dropped last options).
#     "launch" with plain arguments still works as before.
#
# Changelog v0.4.3 - Windows path fix (from v0.4.2):
#   The engine is unchanged.  The Praat script now normalises user-typed
#   paths (Corpus_C_folder, praatExe$): a trailing backslash escaped the
#   closing quote of the argument on Windows and merged the next ones
#   ("argument --w-preloaded: invalid float value: ''").
#
# Changelog v0.4.2 - Performance presets (from v0.4.1):
#   The engine is unchanged.  The Praat form gained a first field (Preset),
#   so RENDER_FORM_ARGS gains a first value ("Custom (form and dialogs)");
#   presets are resolved in Praat and reach the engine as ordinary
#   arguments.
#
# Changelog v0.4.1 - Corpus-only recall + adaptive level (from v0.4.0):
#   Analysis, classifier, the six transformations, retrieval, mixer,
#   spatialisation and session safety are unchanged.  Corpus C files are
#   still only read.
#   NEW response mode corpus_only ("Corpus only - unprocessed recall"):
#     every answer is a stored sound played as it is (only envelope,
#     level and placement - no transformation).  Without a qualified match
#     the engine stays SILENT and keeps listening: no Transform fallback
#     and no passthrough of the phrase.  No memory layers and no
#     background texture in this mode (the texture is granulated).
#   NEW Follow live input (off by default): the K-weighted loudness of
#     every phrase (BS.1770 pre-filter, active 100 ms blocks) is tracked
#     RELATIVE to the session median (EMA, alpha 0.4 per phrase); the
#     difference, clamped to +-follow range (9 dB), shifts all role
#     targets alike, so response / layer / background keep their ratios.
#     Relative, so no microphone / speaker calibration is needed.  Phrases
#     recorded while the expected speaker leakage is within 15 dB of the
#     phrase are not counted (no feedback loop).  Applied from the 3rd
#     counted phrase, at voice creation only (never inside a sound).
#   NEW Corpus C balance (dB, -12..+12): extra gain for sounds taken from
#     the preloaded corpus (recalls, layers, background built from C).
#   NOTE: with level matching on, the +12 dB boost cap and the peak
#     ceiling still apply after both offsets.
#   Status: level_offset; summary: silent answers, follow offset.
#
# Changelog v0.4.0 - Polyphonic spatial playback (from v0.3.2):
#   The analysis, classifier, six transformations and their parameters,
#   Sonic Memory (corpora, retrieval, decisions) and the v0.3.1 / v0.3.2
#   session-safety rules are unchanged.  New is the PLAYBACK architecture:
#   POLYPHONY: answers no longer wait for each other.  Every answer is a
#     voice in a mixer (default max 4 voices): new gestures are answered
#     while earlier answers still sound.  Roles: response (foreground),
#     layer (a related or independent sound from memory entering 0.6-3.5 s
#     later, on the phrase's pulse if it is rhythmic, quieter, elsewhere in
#     space; probability = Polyphonic_density) and background.  Priority:
#     response > layer > background; a full mixer fades out (0.25 s) the
#     oldest background, then the oldest layer.  Polyphony off = the v0.3
#     one-answer-at-a-time order.
#   BACKGROUND: once there is material, a quiet (-33 dBFS) evolving texture
#     made from the performance's own sounds (memory + latest answers;
#     aligned overlapping grains, slow movement, gentle low-pass) keeps the
#     space from falling silent.  It recedes -9 dB while the performer
#     plays or two answers sound (-4.5 dB under one), returns over ~1.5 s,
#     crossfades into a new texture every 20-30 s.  Before the first sound
#     exists it stays silent (no synthetic noise); with a Corpus C folder it
#     starts at once.  It PAUSES while the microphone hears the speakers
#     strongly (leakage above -20 dB).
#   SPACE: equal-power panning of mono sources, preserved stereo sources
#     (mid/side width + equal-power balance), positions chosen away from
#     sounding voices, answers alternating sides, slow movement (two
#     incommensurate sines).  No decorrelation, no phase tricks (mono-safe),
#     |pan| <= 0.85.  Stereo_width, Spatial_movement, Pan_variation.
#   ENVELOPES: raised-cosine fade-in (30 ms, <= 15 % of the sound; 1 ms
#     anti-click ramp for transient starts - attacks are kept) and fade-out
#     (400 ms, <= 30 %; >= 0.5 s for an answer cut by Max_response_s);
#     smooth gain ramps for ducking and voice stealing; the whole mix fades
#     out (150 ms) before the engine stops.
#   LEVEL: optional level matching per role (-18 / -24 / -33 dBFS active
#     RMS), a peak limiter (ceiling -0.5 dBFS) on the sum.
#   LEAKAGE: the guard follows the LOUDER output channel; the phrase check
#     also fits the two channels separately (a voice panned to the speaker
#     the microphone hears best) and tolerates +-3 ms of clock drift; the
#     leak estimate decays only with evidence that the path is gone; extra
#     4 dB guard margin while only the background sounds.
#   UI: one new form field, Playback_settings (dialog: polyphony, max
#     voices, density, background + level, width, movement, pan variation,
#     fade-in/out, transients, level matching).  Display: VOICES line.
#
# Changelog v0.3.2 - Status-file robustness (from v0.3.1):
#   Musical behaviour, memory, retrieval, the six transformations and the
#   v0.3.1 session-safety rules are unchanged.
#   FIX (Windows error 13): Praat no longer stops when a read of status.txt
#     collides with the engine replacing it.  Status reads are guarded; a
#     failed or incomplete read (no end=1) is skipped and the last complete
#     status is kept.  Heartbeat and stop-request writes are guarded too.
#   FIX: "the engine process never ran" is reported only if NO complete
#     status was ever read.  An engine that did run but whose status stays
#     unreadable for 30 s is stopped with its own message.
#   FIX: the engine retries a status update that hits a locked file, logs
#     the first failure of a streak (with its cause) and the recovery,
#     counts failures (summary: status_write_failures) and retries the
#     FINAL status for up to 5 s.  No half-written .tmp file is left.
#   Cleanup after an unexpected Praat stop: unchanged v0.3.1 path - the
#     engine notices the missing heartbeat after 20 s and removes its own
#     session (only its own: PID + start time).
#
# Changelog v0.3.1 - Cleanup & Session Safety (from v0.3.0):
#   Only session lifecycle / deletion changed; musical behaviour, retrieval
#   and the six transformations are identical to v0.3.0.
#   FIX: cleanup no longer deletes a session whose engine is still running.
#     It waits for the engine (PID + process start time), and if the
#     engine is still alive it deletes NOTHING and reports CLEANUP
#     INCOMPLETE; the engine then removes its own session when it exits.
#   FIX: crash recovery never removes a session whose engine is alive,
#     however long it has been quiet; a reused PID (same number, different
#     start time) counts as dead.
#   FIX: the Praat script no longer force-deletes files of a session folder
#     that Python's cleanup left in place; it shows CLEANUP INCOMPLETE.
#   Python cleanup commands return a non-zero exit code when something was
#     not removed (except with --report, used by the Praat script).
#
# Changelog v0.3.0 (Sonic Memory Upgrade from v0.2.0):
#   NEW three in-RAM corpora: A live phrases, B Praat-rendered responses
#     (analysed from their OWN audio, provenance root/parent/method/
#     generation, generation limit, near-identical results not stored),
#     C a read-only preloaded folder (energy-aware segmentation, re-indexed
#     at every start, audio re-read on demand when the RAM budget is full).
#   NEW retrieval: z-normalised distance per feature group (timbre, pitch
#     gesture, rhythm, envelope, duration) + a second-stage pitch/envelope
#     contour comparison; modes hybrid | timbre | pitch | rhythm | envelope |
#     contrast; minimum similarity, ranked candidates, controlled randomness,
#     cooldown, self / recent / same-family exclusion, novelty preference.
#   NEW decision layer: Transform (v0.2 behaviour) | Recall | Recall +
#     Transform | Hybrid (weighted), always falling back to Transform when no
#     qualified match exists.  Optional quiet layered response (off).
#   NEW "brain" worker thread: analysis moved out of the detector thread,
#     the detector never searches memory.
#   NEW zero-temporary-file lifecycle: the engine deletes everything it
#     created (WAVs, job files, logs, stderr) before reporting its final
#     status; "cleanup" waits for the engine process, deletes the session
#     with bounded retries and reports what could not be removed;
#     "cleanup-stale" removes only ABANDONED sessions (dead owner, no
#     recent activity) and orphan probe files.  No index or cache on disk.
#   PRESERVED: continuous listening, phrase detection, leakage handling,
#     v0.2 features/scoring/parameter mapping, the six transformations
#     rendered by the unchanged AudioTools scripts, MDS visualisation flag,
#     MAX MC behaviour of 8-Channel Speed Deviations, all v0.1.3 commands.
#
# Changelog v0.2.0:
#   PRESERVED from v0.1.3 (byte-identical code): feature extraction, the six
#     score functions, eligibility gates, safeguards, tie-break, confidence
#     thresholds, parameter mapping (incl. 8-Channel Speed Deviations MAX MC
#     deviation cap), PhraseDetector thresholds/hysteresis, listen / analyze /
#     probe / cleanup commands, decision-file protocol, self-test cases.
#   NEW continuous capture: "serve" command - persistent engine with
#     callback capture, bounded queues (pending phrases / pending responses,
#     overflow policy drop_oldest | drop_newest, every drop logged), one
#     render at a time, one playback at a time, separate input/output devices,
#     status file for the Praat display, stop request + Praat heartbeat,
#     per-job timestamps (onset, end, analysed, render start/end, play
#     start/end) in the optional debug log.
#   NEW leakage handling: speaker->mic leakage ESTIMATE (least-squares fit of
#     the played signal to the captured input, best lag in 0-500 ms), warning
#     above -20 dB, optional guard that (a) lifts the onset/offset thresholds
#     by the expected leakage level only while an answer is playing and
#     (b) discards a finished phrase only when >= 75 % of its energy is
#     explained by the playback.  This is NOT echo cancellation: the recorded
#     audio is never modified, and a performer playing over the answer still
#     triggers phrases.
#   ARCHITECTURE: PhraseDetector gains rearm() (continue listening after a
#     phrase) and an optional leakage hook (default None = v0.1.3 behaviour).
#     MAX_RESPONSE_S is now configurable (--max-response, default 20 s).
#   COMPATIBILITY: "devices" now lists output devices too.  The v0.1.3
#     commands accept the new optional --max-response argument.
#
# Commands:
#   launch        <serve arguments>        start "serve" detached, return at once
#   launch        --args-file FILE         the same, arguments read from FILE (v0.4.4)
#   serve         --session DIR --script PRAAT_SCRIPT ...   continuous engine
#                 (v0.4.14: --auto-calib 1 = automatic calibration at start)
#   probe         --out FILE [--live]      dependency check, writes FILE
#   devices       --out FILE               list audio input + output devices
#   listen        --session DIR --cycle N  [capture options]   (v0.1.3)
#   analyze       --session DIR --cycle N --input WAV         (v0.1.3)
#   cleanup       --session DIR            wait for the engine, remove the session
#   cleanup-stale --base DIR               remove abandoned sessions / probe files
#   self-test     [--write-dir DIR]        six-category + v0.2.0 + v0.3.0 tests
#
# Requirements:
#   Python >= 3.9, numpy, scipy, soundfile        (all commands)
#   sounddevice (PortAudio)                       (serve, listen, devices)
#   a Praat executable for headless rendering     (serve; found from the
#     Praat script's praatExe$ setting, PRAAT_EXE, PATH or standard folders)
#   pip install numpy scipy soundfile sounddevice
#   librosa is deliberately NOT used: its import time (1-3 s) would be
#   paid inside the musician's waiting time.
#
# Protocol (decision / job / status files: UTF-8, "\n" line endings, one
# key=value per line, values never contain newlines, written to *.tmp and
# renamed; the last line is end=1):
#   status=ok|timeout|silent_input|error   message=...
#   wav=<phrase wav>  sr=  channels=  duration=
#   mode=auto|manual  selected=<id>|passthrough  selected_score=
#   ranking=<id,id,...>  (eligible candidates above threshold, best first)
#   score_<id>=  eligible_<id>=0|1  reason_<id>=
#   p_<id>_<name>=<value>  for every candidate (named, not positional;
#                          the Praat dispatcher owns argument order)
#   seed=  t_phrase_end_epoch=  t_written_epoch=  t_detect_delay=
#   t_features=  t_select=  t_py_runtime=
#   render jobs add: out= result= plugin_root= max_response= job_id=
#
# Notes:
#   - Thresholds and score centres are POC heuristics tuned on synthetic
#     signals, not universal acoustic constants.
# ============================================================

import argparse
import collections
import math
import os
import queue
import shutil
import subprocess
import sys
import threading
import time
import zlib

T_PROCESS_START = time.perf_counter()
VERSION = "0.5.1"

TRANSFORM_IDS = ["paulstretch", "markov", "mds", "spiral", "speeddev", "groove"]
TRANSFORM_NAMES = {
    "paulstretch": "Paulstretch (stable harmonic)",
    "markov": "Markov Soundscape Weaver (noisy / aperiodic)",
    "mds": "MDS Space Navigator (discrete attacks)",
    "spiral": "Spiral Pitch Dance (continuous glissando)",
    "speeddev": "8-Channel Speed Deviations (MAX MC; envelope-driven speed spread)",
    "groove": "Percussive Audio Groove Creator (variable density)",
}
# Deterministic tie-break: more specific categories first.
TIE_PRIORITY = ["spiral", "groove", "mds", "paulstretch", "markov", "speeddev"]
CONFIDENCE_THRESHOLD = {
    "paulstretch": 0.50, "markov": 0.50, "mds": 0.50,
    "spiral": 0.50, "speeddev": 0.45, "groove": 0.50,
}
AMBIGUITY_MARGIN = 0.08
MAX_RESPONSE_S = 20.0          # hard cap for stretched / generated answers
                               # (v0.2.0: overridden by --max-response)
SESSION_PREFIX = "AudioTools_CR_"


# ============================================================
# small helpers
# ============================================================
def sig(x, centre, width):
    """Logistic ramp 0..1 centred on `centre`."""
    z = (x - centre) / max(width, 1e-9)
    if z > 40:
        return 1.0
    if z < -40:
        return 0.0
    return 1.0 / (1.0 + math.exp(-z))


def clamp(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def fnum(x, nd=4):
    if x is None or (isinstance(x, float) and (math.isnan(x) or math.isinf(x))):
        return "nan"
    return ("%." + str(nd) + "f") % x


def clean_value(v):
    s = str(v)
    return s.replace("\r", " ").replace("\n", " ")


def write_kv_atomic(path, pairs):
    """Write key=value lines to path.tmp, then rename onto path."""
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        for k, v in pairs:
            fh.write("%s=%s\n" % (k, clean_value(v)))
        fh.write("end=1\n")
    os.replace(tmp, path)


def write_kv_retry(path, pairs, tries=50):
    """v0.3.2: write_kv_atomic that survives a reader holding the file
    (Windows sharing violation): bounded retries, never raises."""
    for _ in range(tries):
        try:
            write_kv_atomic(path, pairs)
            return True
        except OSError:
            time.sleep(0.02)
    try:
        os.remove(path + ".tmp")
    except OSError:
        pass
    return False


def write_text_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    os.replace(tmp, path)


def import_dsp():
    import numpy as np                      # noqa: F401
    import scipy.signal                     # noqa: F401
    import scipy.fft                        # noqa: F401
    import soundfile                        # noqa: F401
    return np


# ============================================================
# DSP building blocks (numpy / scipy only)
# ============================================================
def to_mono(x):
    import numpy as np
    if x.ndim == 1:
        return x.astype(np.float64)
    return x.mean(axis=1).astype(np.float64)


def frame_signal(x, frame, hop):
    import numpy as np
    if len(x) < frame:
        x = np.pad(x, (0, frame - len(x)))
    n = 1 + (len(x) - frame) // hop
    idx = np.arange(frame)[None, :] + hop * np.arange(n)[:, None]
    return x[idx]


def rms_envelope_db(x, sr, hop_s=0.01, win_s=0.02):
    import numpy as np
    hop = max(1, int(round(hop_s * sr)))
    win = max(hop, int(round(win_s * sr)))
    pad = np.pad(x, (win // 2, win // 2))
    fr = frame_signal(pad, win, hop)
    r = np.sqrt(np.mean(fr ** 2, axis=1) + 1e-20)
    return 20 * np.log10(r + 1e-12)


def stft_mag(x, sr, n_fft=1024, hop=None):
    import numpy as np
    if hop is None:
        hop = int(round(0.01 * sr))
    pad = np.pad(x, (n_fft // 2, n_fft // 2))
    fr = frame_signal(pad, n_fft, hop) * np.hanning(n_fft)[None, :]
    return np.abs(np.fft.rfft(fr, axis=1)), np.fft.rfftfreq(n_fft, 1.0 / sr)


def mel_filterbank(sr, n_fft, n_mels=26, fmin=60.0, fmax=None):
    import numpy as np
    fmax = fmax or sr / 2
    def hz2mel(f):
        return 2595 * np.log10(1 + f / 700.0)
    def mel2hz(m):
        return 700 * (10 ** (m / 2595.0) - 1)
    mels = np.linspace(hz2mel(fmin), hz2mel(fmax), n_mels + 2)
    hz = mel2hz(mels)
    bins = np.fft.rfftfreq(n_fft, 1.0 / sr)
    fb = np.zeros((n_mels, len(bins)))
    for m in range(1, n_mels + 1):
        lo, ce, hi = hz[m - 1], hz[m], hz[m + 1]
        up = (bins - lo) / max(ce - lo, 1e-9)
        dn = (hi - bins) / max(hi - ce, 1e-9)
        fb[m - 1] = np.clip(np.minimum(up, dn), 0, None)
    return fb


def mfcc_from_mag(mag, fb, n_coef=12):
    import numpy as np
    import scipy.fft
    mel = np.log(np.maximum(mag ** 2 @ fb.T, 1e-12))
    return scipy.fft.dct(mel, type=2, norm="ortho", axis=1)[:, 1:n_coef + 1]


def yin_pitch(x, sr, fmin=50.0, fmax=1200.0, hop_s=0.01, fmax_high=4200.0):
    """YIN (CMNDF) on a 16 kHz copy. Returns times, f0 (nan = unvoiced),
    aperiodicity (0 = perfectly periodic, 1 = noise).
    v0.4.20: periods shorter than 1 / fmax are searched as well (up to
    fmax_high) on a 4x interpolated lag axis - see _yin_high."""
    import numpy as np
    import scipy.signal
    target = 16000
    g = math.gcd(int(sr), target)
    y = scipy.signal.resample_poly(x, target // g, int(sr) // g) if sr != target else x
    W = 1024
    tau_max = int(target / fmin)              # 320
    tau_min = max(2, int(target / fmax))      # 13
    L = W - tau_max
    hop = int(round(hop_s * target))
    pad = np.pad(y, (W // 2, W // 2))
    fr = frame_signal(pad, W, hop)
    n = fr.shape[0]
    N = 2048
    A = np.fft.rfft(fr[:, :L], N, axis=1)
    B = np.fft.rfft(fr, N, axis=1)
    r = np.fft.irfft(np.conj(A) * B, N, axis=1)[:, :tau_max + 1]
    sq = fr ** 2
    cs = np.concatenate([np.zeros((n, 1)), np.cumsum(sq, axis=1)], axis=1)
    taus = np.arange(tau_max + 1)
    e0 = cs[:, L][:, None]
    et = cs[:, taus + L] - cs[:, taus]
    d = np.maximum(e0 + et - 2 * r, 0)
    d[:, 0] = 0
    cum = np.cumsum(d[:, 1:], axis=1)
    cmndf = np.ones_like(d)
    cmndf[:, 1:] = d[:, 1:] * taus[1:][None, :] / np.maximum(cum, 1e-12)
    f0 = np.full(n, np.nan)
    aper = np.ones(n)
    thr = 0.15
    for i in range(n):
        c = cmndf[i]
        seg = c[tau_min:tau_max]
        below = np.where(seg < thr)[0]
        if len(below):
            t = below[0] + tau_min
            while t + 1 < tau_max and c[t + 1] < c[t]:
                t += 1
        else:
            t = int(np.argmin(seg)) + tau_min
        aper[i] = float(clamp(c[t], 0.0, 1.0))
        # voicing gate = the standard YIN threshold; measured on the
        # self-test material: tones <= 0.05, inharmonic cluster ~0.20
        if c[t] < thr:
            if 1 <= t < tau_max:
                a, b, cc = c[t - 1], c[t], c[t + 1]
                den = a - 2 * b + cc
                tt = t + (0.5 * (a - cc) / den if abs(den) > 1e-12 else 0.0)
            else:
                tt = t
            f0[i] = target / tt
    if fmax_high > fmax:
        _yin_high(A, B, N, e0[:, 0], et, target, tau_min, fmax_high, thr, f0, aper)
    # v0.4.20: digital silence (a gated microphone) is not a perfect period
    dead = e0[:, 0] <= 1e-12 * max(float(e0.max()), 1e-12) + 1e-14
    f0[dead], aper[dead] = np.nan, 1.0
    times = np.arange(n) * hop / target
    return times, f0, aper


def _yin_high(A, B, N, e0, et, fs, tau_min, fmax_high, thr, f0, aper, up=4):
    """v0.4.20: fundamentals above fs / tau_min.  At 16 kHz such a period is
    4-13 samples: whole-sample lags miss it and YIN settles on a multiple
    (one or more octaves too low).  The difference function is evaluated at
    1/4-sample lags; a dip there wins only when it is about as deep as the
    one found at the longer lag (a strong partial of a lower tone leaves a
    clearly deeper dip at the true period).  The period is then refined at
    its multiples.  Changes f0 / aper in place."""
    import numpy as np
    k_lo = int(math.floor(up * fs / fmax_high))
    k_hi = up * tau_min + up // 2
    K = up * 64
    lag = np.arange(K + 1) / float(up)
    li = np.minimum(np.floor(lag).astype(int), et.shape[1] - 2)
    fr = lag - li
    for a in range(0, len(f0), 200):
        sl = slice(a, min(a + 200, len(f0)))
        r = np.fft.irfft(np.conj(A[sl]) * B[sl], up * N, axis=1)[:, :K + 1] * up
        e = et[sl][:, li] * (1 - fr) + et[sl][:, li + 1] * fr
        d = np.maximum(e0[sl][:, None] + e - 2 * r, 0)
        d[:, 0] = 0
        cum = np.cumsum(d[:, 1:], axis=1)
        c = np.ones_like(d)
        c[:, 1:] = d[:, 1:] * np.arange(1, K + 1)[None, :] / np.maximum(cum, 1e-12)
        for j in np.where(c[:, k_lo:k_hi + 1].min(axis=1) < thr)[0]:
            q = c[j]
            k = k_lo + int(np.argmax(q[k_lo:k_hi + 1] < thr))
            while k + 1 < K and q[k + 1] < q[k]:
                k += 1
            i = a + int(j)
            if k >= k_hi or q[k] > aper[i] + 0.05 or (k == k_lo and q[k - 1] < q[k]):
                continue

            def vertex(m):
                y0, y1, y2 = d[j, m - 1], d[j, m], d[j, m + 1]
                den = y0 - 2 * y1 + y2
                return m + (0.5 * (y0 - y2) / den if den > 1e-12 else 0.0)
            T, mult = vertex(k), 1
            while 2 * mult * T < K - up:
                mult *= 2
                m = int(round(mult * T))
                w = max(1, int(round(0.2 * T)))
                m = m - w + int(np.argmin(d[j, m - w:m + w + 1]))
                if not 1 <= m < K:
                    break
                T = vertex(m) / mult
            f0[i] = up * fs / T
            aper[i] = float(clamp(q[k], 0.0, 1.0))


def praat_intensity(x, sr, min_pitch):
    """Approximation of Praat Sound: To Intensity (subtract mean = yes):
    squared signal under a Kaiser-20 window of physical length
    6.4/min_pitch (effective 3.2/min_pitch), step 0.8/min_pitch.
    Checked against Praat 7.0 To TextGrid (silences) on 26 signals x 8
    settings: exact segment count in 84%, otherwise off by one (dense
    material near the threshold)."""
    import numpy as np
    win = max(4, int(round(6.4 / min_pitch * sr)))
    hop = max(1, int(round(0.8 / min_pitch * sr)))
    w = np.kaiser(win, 20)
    w = w / w.sum()
    x = x - x.mean()
    n = 1 + max(0, (len(x) - win)) // hop
    if len(x) < win:
        return np.array([len(x) / 2 / sr]), np.array([-300.0])
    fr = frame_signal(x, win, hop)
    p = (fr ** 2) @ w
    db = 10 * np.log10(p / 4e-10 + 1e-30)
    t = (np.arange(n) * hop + win / 2) / sr
    return t, db


def praat_silences(t, db, dur, thr_db, min_silent, min_sounding):
    """Emulation of Intensity: To TextGrid (silences). Returns list of
    sounding intervals (start, end)."""
    import numpy as np
    mx = float(np.max(db))
    sounding = db >= mx - thr_db
    # frame boundaries halfway between frame centres
    edges = np.concatenate([[0.0], (t[1:] + t[:-1]) / 2, [dur]])
    ivs = []
    cur = bool(sounding[0])
    start = 0.0
    for i in range(1, len(sounding)):
        if bool(sounding[i]) != cur:
            ivs.append([start, edges[i], cur])
            start = edges[i]
            cur = bool(sounding[i])
    ivs.append([start, dur, cur])

    def merge(ivs):
        out = []
        for iv in ivs:
            if out and out[-1][2] == iv[2]:
                out[-1][1] = iv[1]
            else:
                out.append(list(iv))
        return out
    # 1. short silences become sounding
    for iv in ivs:
        if not iv[2] and iv[1] - iv[0] < min_silent:
            iv[2] = True
    ivs = merge(ivs)
    # 2. short soundings become silent
    for iv in ivs:
        if iv[2] and iv[1] - iv[0] < min_sounding:
            iv[2] = False
    ivs = merge(ivs)
    return [(a, b) for a, b, s in ivs if s]


def groove_event_emulation(x, sr, onset_thr_db=-20.0, min_silence=0.05, max_segment=0.15):
    """Mirror of the onset detector + 3-band classifier inside
    'Percussive Audio Groove Creator.praat' (v0.5.1), so eligibility is
    judged with the script's own rules. Returns (events, counts)."""
    import numpy as np
    dur = len(x) / sr
    t, db = praat_intensity(x, sr, 70.0)
    thr = float(np.max(db)) + onset_thr_db
    nyq = sr / 2
    events = []
    last = -1.0
    for f in range(2, len(db) - 2):
        tm = t[f]
        if not (0.02 < tm < dur - 0.05):
            continue
        if tm - last <= min_silence:
            continue
        c = db[f]
        if c > db[f - 1] and c > db[f - 2] and c > db[f + 1] and c > thr:
            a = int(max(0, tm - 0.005) * sr)
            b = int(min(dur, tm + max_segment) * sr)
            seg = x[a:b]
            if len(seg) / sr <= 0.015:
                continue
            nfft = 1 << int(math.ceil(math.log2(len(seg))))
            P = np.abs(np.fft.rfft(seg, nfft)) ** 2
            fq = np.fft.rfftfreq(nfft, 1.0 / sr)
            def band(lo, hi):
                hi = min(hi, nyq)
                if hi <= lo:
                    return 0.0
                return float(P[(fq >= lo) & (fq < hi)].sum())
            lo_e, mi_e, hi_e = band(20, 250), band(250, 4000), band(4000, 18000)
            tot = lo_e + mi_e + hi_e
            typ = 0
            if tot > 0:
                if lo_e / tot > 0.55:
                    typ = 1
                elif hi_e / tot > 0.35:
                    typ = 2
                elif mi_e / tot > 0.4:
                    typ = 3
            if typ:
                events.append((tm, typ))
                last = tm
    counts = [sum(1 for e in events if e[1] == k) for k in (1, 2, 3)]
    return events, counts


def onset_detect(mag, hop_s):
    """Spectral-flux onsets with an adaptive median threshold."""
    import numpy as np
    import scipy.signal
    lm = np.log1p(100 * mag / (mag.max() + 1e-12))
    flux = np.maximum(np.diff(lm, axis=0), 0).sum(axis=1)
    flux = np.concatenate([[0.0], flux])
    if flux.max() <= 0:
        return np.array([], dtype=int), flux
    nov = flux / flux.max()
    k = max(3, int(round(0.25 / hop_s)) | 1)
    med = scipy.signal.medfilt(nov, k)
    thr = med + 0.12 + 0.5 * np.std(nov)
    peaks, _ = scipy.signal.find_peaks(nov, height=thr,
                                       distance=max(1, int(round(0.05 / hop_s))))
    return peaks, nov


# ============================================================
# feature extraction
# ============================================================
def activity_mask(env, noise_db=None):
    """v0.4.20: which 10 ms frames sound.  Threshold: 6 dB above the room
    noise, at most 40 dB below the peak.  The room noise is the detector's
    floor when it is known; the 5th percentile of the sound itself is only
    believed 26 dB or more below the peak - otherwise it is the sound (a
    steady tone is active, not silent)."""
    import numpy as np
    pk = float(env.max())
    thr = max(pk - 40.0, min(float(np.percentile(env, 5)) + 6.0, pk - 20.0))
    if noise_db is not None:
        thr = max(thr, min(float(noise_db) + 6.0, pk - 6.0))
    return env > thr


def active_region(active):
    """[first, last) frame of the sounding part, one frame of attack before
    it and two of release after it."""
    import numpy as np
    i = np.where(active)[0]
    if not len(i):
        return 0, len(active)
    return max(0, int(i[0]) - 1), min(len(active), int(i[-1]) + 3)


def note_features(st, voiced, dur):
    """v0.5.0.  note_rate = pitch steps of >= 0.6 st per second between held
    pitches (>= 50 ms within 0.7 st).  held_ratio = share of the time in
    which the pitch moves much slower than on average: a scale stands on its
    notes, a glissando does not."""
    import numpy as np
    import scipy.signal
    n, i, notes = len(st), 0, []
    while i < n:
        if not voiced[i]:
            i += 1
            continue
        j, lo, hi = i, st[i], st[i]
        while j + 1 < n and voiced[j + 1] and max(hi, st[j + 1]) - min(lo, st[j + 1]) <= 0.7:
            j += 1
            lo, hi = min(lo, st[j]), max(hi, st[j])
        if j - i + 1 >= 5:
            notes.append(float(np.median(st[i:j + 1])))
            i = j + 1
        else:
            i += 1
    steps = sum(1 for a, b in zip(notes, notes[1:]) if abs(b - a) >= 0.6)
    held = 0.0
    if voiced.sum() >= 20:
        v = scipy.signal.medfilt(st[voiced], 5)
        d = np.abs(v[4:] - v[:-4])
        d = d[d < 3.0]                           # without the leaps
        if len(d) and d.mean() > 0:
            held = float(np.mean(d < 0.35 * d.mean()))
    return steps / max(dur, 1e-6), held


def extract_features(audio, sr, noise_db=None):
    """noise_db (v0.4.20) = the room noise measured by the phrase detector."""
    import numpy as np
    import scipy.signal
    x = to_mono(audio)
    dur = len(x) / sr
    F = {"duration": dur, "sr": sr}
    hop_s = 0.01

    # ---- energy envelope ----
    env_all = rms_envelope_db(x, sr, hop_s)
    act_all = activity_mask(env_all, noise_db)
    # v0.4.20: measured from the first to the last active frame (r0:r1); the
    # audio itself is untouched.  rdur = its length, the base of all rates.
    r0, r1 = active_region(act_all)
    rdur = min(dur, (r1 - r0) * hop_s)
    F["region_start"], F["region_dur"] = r0 * hop_s, rdur
    env, active = env_all[r0:r1], act_all[r0:r1]
    peak_db = float(env.max())
    F["active_ratio"] = float(active.mean())
    smooth = np.convolve(np.pad(env_all, 2, mode="edge"), np.ones(5) / 5, mode="valid")[r0:r1]
    act_vals = smooth[active] if active.any() else smooth
    F["env_dyn_range_db"] = float(np.percentile(act_vals, 95) - np.percentile(smooth, 10))
    pk, _ = scipy.signal.find_peaks(smooth, prominence=6, distance=int(0.1 / hop_s))
    pk = [p for p in pk if smooth[p] > peak_db - 30]
    F["env_peaks"] = len(pk)
    F["env_peak_rate"] = len(pk) / max(rdur, 1e-6)
    d1 = np.diff(smooth[active]) if active.sum() > 3 else np.array([0.0])
    F["env_complexity"] = float(np.std(d1))
    if active.sum() > 3:
        ta = np.arange(len(env))[active] * hop_s
        F["energy_slope_db_s"] = float(np.polyfit(ta, smooth[active], 1)[0])
    else:
        F["energy_slope_db_s"] = 0.0

    # ---- silent gaps inside the phrase (between first and last activity) ----
    gaps = []
    if active.any():
        ia = np.where(active)[0]
        inner = active[ia[0]:ia[-1] + 1]
        run = 0
        for v in inner:
            if not v:
                run += 1
            else:
                if run * hop_s >= 0.08:
                    gaps.append(run * hop_s)
                run = 0
        F["silence_ratio"] = float(1 - inner.mean())
    else:
        F["silence_ratio"] = 1.0
    F["silent_gaps_n"] = len(gaps)
    F["gap_median"] = float(np.median(gaps)) if gaps else 0.0

    # ---- pitch / periodicity ----
    pt, f0, aper = yin_pitch(x, sr, hop_s=hop_s)
    f0, aper = f0[r0:r1], aper[r0:r1]
    n = min(len(f0), len(active))
    f0, aper, act_p = f0[:n], aper[:n], active[:n]
    voiced = (~np.isnan(f0)) & act_p
    F["voiced_ratio"] = float(voiced.sum() / max(act_p.sum(), 1))
    per = 1 - aper[act_p] if act_p.any() else np.array([0.0])
    pmed = float(clamp(np.median(per), 1e-4, 0.9999))
    F["periodicity"] = pmed
    F["hnr_db"] = float(10 * math.log10(pmed / (1 - pmed)))
    if voiced.sum() >= 5:
        st = 12 * np.log2(f0[voiced] / 100.0)
        tv = np.arange(n)[voiced] * hop_s
        st_s = scipy.signal.medfilt(st, 5) if len(st) >= 5 else st
        F["f0_median"] = float(100 * 2 ** (np.median(st_s) / 12))
        F["f0_p5"] = float(100 * 2 ** (np.percentile(st_s, 5) / 12))
        F["f0_p95"] = float(100 * 2 ** (np.percentile(st_s, 95) / 12))
        F["pitch_range_st"] = float(np.percentile(st_s, 95) - np.percentile(st_s, 5))
        slope = float(np.polyfit(tv, st_s, 1)[0]) if len(tv) > 2 else 0.0
        F["pitch_slope_st_s"] = slope
        F["f0_std_st"] = float(np.std(st_s - np.polyval(np.polyfit(tv, st_s, 1), tv))
                               if len(tv) > 2 else 0.0) if F["pitch_range_st"] < 2 else float(np.std(st_s))
        q = max(1, len(st_s) // 10)
        F["pitch_net_change_st"] = float(np.median(st_s[-q:]) - np.median(st_s[:q]))
        ds = np.diff(st_s)
        jumps = np.abs(ds) > 2.0
        moving = ds[~jumps]
        sgn = np.sign(F["pitch_net_change_st"]) or 1.0
        F["pitch_monotonicity"] = float(np.sum(np.maximum(moving * sgn, 0)) /
                                        max(np.sum(np.abs(moving)), 1e-9))
        # continuity: longest voiced run (allow 30 ms holes) / voiced frames
        runs, cur, hole = [], 0, 0
        for v in voiced:
            if v:
                cur += 1 + hole if cur else 1
                hole = 0
            else:
                hole += 1
                if hole > 3:
                    if cur:
                        runs.append(cur)
                    cur, hole = 0, 0
        if cur:
            runs.append(cur)
        F["pitch_continuity"] = float(max(runs) / max(voiced.sum(), 1)) if runs else 0.0
        F["voiced_runs"] = len(runs)
        F["pitch_breaks_per_s"] = float((int(jumps.sum()) + max(len(runs) - 1, 0)) / max(rdur, 1e-6))
        F["pitch_rate_st_s"] = float(np.mean(np.abs(moving)) / hop_s) if len(moving) else 0.0
        F["note_rate"], F["held_ratio"] = note_features(12 * np.log2(np.where(voiced, f0, 100.0) / 100.0),
                                                        voiced, rdur)
    else:
        for k in ("f0_median", "f0_p5", "f0_p95"):
            F[k] = float("nan")
        for k in ("pitch_range_st", "pitch_slope_st_s", "f0_std_st", "pitch_net_change_st",
                  "pitch_monotonicity", "pitch_continuity", "pitch_breaks_per_s",
                  "pitch_rate_st_s", "note_rate", "held_ratio"):
            F[k] = 0.0
        F["voiced_runs"] = 0
    F["voiced_frames"] = int(voiced.sum())

    # ---- spectrum ----
    hop = int(round(hop_s * sr))
    mag_all, fq = stft_mag(x, sr, 1024, hop)
    mag = mag_all[r0:r1]
    m = min(len(mag), len(active))
    mag, act_s = mag[:m], active[:m]
    P = mag ** 2
    band = (fq >= 50) & (fq <= min(16000, sr / 2))
    Pb = P[:, band] + 1e-20
    cen = (P[:, band] @ fq[band]) / np.maximum(P[:, band].sum(axis=1), 1e-20)
    flat = np.exp(np.mean(np.log(Pb), axis=1)) / np.mean(Pb, axis=1)
    sel = act_s if act_s.sum() > 3 else np.ones(m, bool)
    F["centroid_mean"] = float(np.mean(cen[sel]))
    F["centroid_cv"] = float(np.std(np.log(cen[sel] + 1)) )
    F["flatness"] = float(np.median(flat[sel]))
    lm = np.log1p(100 * mag / (mag.max() + 1e-12))
    fl = np.concatenate([[0.0], np.sqrt((np.maximum(np.diff(lm, axis=0), 0) ** 2).sum(axis=1))])
    flv = fl[sel]
    F["flux_mean"] = float(np.mean(flv))
    F["flux_cv"] = float(np.std(flv) / max(np.mean(flv), 1e-9))
    F["spectral_abruptness"] = float(np.percentile(flv, 95) / max(np.median(flv), 1e-9))
    fb = mel_filterbank(sr, 1024)
    mf = mfcc_from_mag(mag, fb)
    F["mfcc_frame_var"] = float(np.mean(np.std(mf[sel], axis=0)))
    seg_len = max(1, int(round(0.25 / hop_s)))
    blocks = [mf[i:i + seg_len][sel[i:i + seg_len]] for i in range(0, m, seg_len)]
    blocks = [b.mean(axis=0) for b in blocks if len(b) >= 3]
    F["spectral_variability"] = float(np.mean(np.std(np.array(blocks), axis=0))) if len(blocks) > 1 else 0.0

    # ---- onsets / temporal ----
    pk_on, nov = onset_detect(mag_all, hop_s)       # with the entry from silence
    pk_on = pk_on - r0
    pk_on = np.array([p for p in pk_on if 0 <= p < len(active) and
                      (active[max(0, p - 1):p + 4].any())], dtype=int)
    on_t = pk_on * hop_s
    F["onsets_n"] = int(len(on_t))
    act_dur = max(float(active.sum()) * hop_s, 0.1)
    F["onset_rate"] = float(len(on_t) / max(rdur, 1e-6))
    if len(on_t) >= 2:
        ioi = np.diff(on_t)
        F["ioi_median"] = float(np.median(ioi))
        F["ioi_cv"] = float(np.std(ioi) / max(np.mean(ioi), 1e-9))
        F["ioi_min"] = float(np.min(ioi))
    else:
        F["ioi_median"] = 0.0
        F["ioi_cv"] = 0.0
        F["ioi_min"] = 0.0
    if rdur >= 1.5 and len(on_t) >= 3:
        cs, wl = [], 1.0
        for s0 in np.arange(0, rdur - wl + 1e-9, 0.25):
            cs.append(np.sum((on_t >= s0) & (on_t < s0 + wl)))
        cs = np.array(cs, float)
        F["density_cv"] = float(np.std(cs) / max(np.mean(cs), 1e-9))
        half = rdur / 2
        r1 = np.sum(on_t < half) / half
        r2 = np.sum(on_t >= half) / half
        F["density_trend"] = float((r2 - r1) / max((r1 + r2) / 2, 1e-9))
    else:
        F["density_cv"] = 0.0
        F["density_trend"] = 0.0
    # attack sharpness and decay per onset -> transient / impulsive character
    rises, imp = [], []
    for p in pk_on:
        a = max(0, p - 3)
        top = min(len(smooth) - 1, p + 4)
        pkv = float(np.max(env[p:top + 1])) if top >= p else float(env[p])
        rise = pkv - float(env[a])
        later = min(len(env) - 1, p + 15)
        decay = pkv - float(np.mean(env[min(later, len(env) - 1):min(later + 3, len(env))]))
        rises.append(rise)
        imp.append(sig(rise, 10, 3) * sig(decay, 12, 4))
    F["transient_strength_db"] = float(np.median(rises)) if rises else 0.0
    impulsive = float(np.mean(imp)) if imp else 0.0
    F["impulsive"] = impulsive
    F["perc_char"] = float(impulsive * (1 - 0.65 * sig(F["hnr_db"], 6, 3)))

    # ---- Praat-emulated segmentation (MDS Space Navigator) ----
    t_i, db_i = praat_intensity(x, sr, 100.0)
    mds_cfg = None
    for thr in (25.0, 20.0, 30.0, 35.0):
        for msil in (0.1, 0.06):
            segs = praat_silences(t_i, db_i, dur, thr, msil, 0.1)
            if len(segs) >= 3:
                mds_cfg = (thr, msil, segs)
                break
        if mds_cfg:
            break
    if mds_cfg is None:
        segs = praat_silences(t_i, db_i, dur, 25.0, 0.1, 0.1)
        mds_cfg = (25.0, 0.1, segs)
    thr, msil, segs = mds_cfg
    # v0.5.0: legato notes have no silence between them; the script then finds
    # them at the small dips, with a smaller Silence_threshold_dB
    if len(segs) < 3:
        best = None
        for t2 in (20.0, 15.0, 12.0, 10.0, 8.0, 6.0):
            for ms2 in (0.1, 0.06):
                sg = praat_silences(t_i, db_i, dur, t2, ms2, 0.1)
                if len(sg) >= 2 and (best is None or len(sg) > len(best[2])):
                    best = (t2, ms2, sg)
            if best and len(best[2]) >= 3:
                break
        F["_mds_legato"] = best
    F["mds_legato_segments"] = len(F["_mds_legato"][2]) if F.get("_mds_legato") else 0
    F["mds_thr_db"] = thr
    F["mds_min_silent"] = msil
    F["mds_segments"] = len(segs)
    F["mds_seg_median_dur"] = float(np.median([b - a for a, b in segs])) if segs else 0.0
    if len(segs) >= 2:
        gaps_m = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
        F["mds_gap_median"] = float(np.median(gaps_m))
    else:
        F["mds_gap_median"] = 0.0
    if len(segs) >= 2:
        mf_all = mfcc_from_mag(mag_all, fb)         # segment times refer to the whole file
        means, within = [], []
        for a, b in segs:
            ia, ib = int(a / hop_s), int(b / hop_s)
            blk = mf_all[ia:max(ib, ia + 1)]
            if len(blk):
                means.append(blk.mean(axis=0))
                within.append(np.mean(np.std(blk, axis=0)) if len(blk) > 1 else 0.0)
        means = np.array(means)
        if len(means) >= 2:
            dd = [np.linalg.norm(means[i] - means[j]) for i in range(len(means))
                  for j in range(i + 1, len(means))]
            F["mds_timbre_spread"] = float(np.mean(dd) / max(np.mean(within) + 1.0, 1e-9))
        else:
            F["mds_timbre_spread"] = 0.0
    else:
        F["mds_timbre_spread"] = 0.0

    # ---- Praat-emulated percussive events (Groove Creator) ----
    gcfg = None
    for othr in (-20.0, -25.0, -30.0):
        ev, cnt = groove_event_emulation(x, sr, othr, 0.05, 0.15)
        if len(ev) >= 3:
            gcfg = (othr, ev, cnt)
            break
    if gcfg is None:
        ev, cnt = groove_event_emulation(x, sr, -20.0, 0.05, 0.15)
        gcfg = (-20.0, ev, cnt)
    F["groove_onset_thr_db"] = gcfg[0]
    F["groove_events"] = len(gcfg[1])
    F["groove_bass"], F["groove_hh"], F["groove_snare"] = gcfg[2]
    F["groove_types"] = sum(1 for c in gcfg[2] if c > 0)

    # ---- Markov grain bookkeeping (script rule: nGrains >= 2k, dur >= 4 grains) ----
    F["markov_grains_80ms"] = int(math.floor((dur - 0.08) / 0.04) + 1) if dur > 0.08 else 0

    # keep arrays for parameter mapping (not reported)
    F["_per"] = 1 - aper
    F["_active"] = active
    F["_hop"] = hop_s
    # v0.3.0 sonic memory: raw material for the retrieval descriptor (private
    # keys; the six-transformation classifier never reads them)
    F["_f0"] = f0
    F["_env"] = smooth
    F["_mfcc_mean"] = mf[sel].mean(axis=0) if sel.any() else mf.mean(axis=0)
    return F


# ============================================================
# transformation scoring: eligibility + score + params
# ============================================================
def nz(v, default=0.0):
    return default if v is None or (isinstance(v, float) and math.isnan(v)) else v


KIND_WEIGHT = 0.75                # share of the kind of gesture in a score (rest: the 0.4 scores)
# v0.5.0: limits between the kinds of gesture, set from 29 flute gestures
# labelled by the performer (each lies between the nearest gestures of two
# kinds; the nearest values are given)
KIND = {
    "still_st": (0.93, 0.06),     # pitch range: held tone 0.57 (sung 0.89) | bend, trill 0.97
    "wide_st": (4.0, 0.5),        #              trill 2.1 | scale, melody 12
    "run_rate": (2.1, 0.2),       # note steps/s: melody 1.2 | scale 3.6
    "melody_rate": (0.4, 0.05),   #              no steps 0 | melody 0.7
    "held": (0.32, 0.01),         # held ratio: glissando (with vibrato) < 0.30 | scale 0.35
    "repeat_rate": (1.95, 0.08),  # loudness peaks/s: 0.93 (synthetic 1.84) | repeated attacks 2.45
    "short_s": (0.85, 0.05),      # duration: single short attack 0.67 | 1.08
    "noise_var": (0.60, 0.03),    # spectral variability of noise: even air 0.52 | 0.68 changing
}


def kinds(F):
    """v0.5.0: what the performer hears first in a gesture -> the
    transformation he chose for it.  0..1 each; several may be > 0."""
    k = dict((n, lambda x, c=c, w=w: sig(x, c, w)) for n, (c, w) in KIND.items())
    voiced = sig(F["voiced_ratio"], 0.5, 0.05)
    rng = F["pitch_range_st"]
    wide = voiced * k["wide_st"](rng)
    repeated = k["repeat_rate"](F["env_peak_rate"]) * (1.0 if F["env_peaks"] >= 3 else 0.0)
    single = 1 - k["short_s"](F["region_dur"])
    attack = max(repeated, single, sig(F["perc_char"], 0.35, 0.04))
    rest = 1 - attack
    held = k["held"](F["held_ratio"])
    run = k["run_rate"](F["note_rate"])
    slide = wide * (1 - held) * sig(F["pitch_monotonicity"], 0.6, 0.05) * run
    melody = wide * (1 - run) * k["melody_rate"](F["note_rate"])
    ornament = voiced * k["still_st"](rng) * (1 - k["wide_st"](rng))
    still = voiced * (1 - k["still_st"](rng))
    noise = 1 - voiced
    moving = k["noise_var"](F["spectral_variability"])
    swells = 1.0 if F["env_peaks"] >= 3 else 0.0       # noise with swells: as before
    return {
        "paulstretch": rest * max(still, noise * (1 - moving) * (1 - swells)),
        "markov": rest * max(wide * run * held, noise * moving * (1 - swells)),
        "mds": rest * melody,
        "spiral": rest * max(ornament, slide),
        "speeddev": 0.0,                               # never his first choice
        "groove": attack,
    }


def raw_scores(F):
    """Component scores (0..1) per transformation, before safeguards."""
    S, C = {}, {}
    # 1 Paulstretch - stable harmonic, sustained
    c = {
        "harmonic": sig(F["hnr_db"], 6, 3),
        "voiced": sig(F["voiced_ratio"], 0.6, 0.1),
        "pitch_stable": 1 - sig(F["f0_std_st"], 1.0, 0.4),
        "low_density": 1 - sig(F["onset_rate"], 2.0, 0.7),
        "sustained": 1 - sig(F["silence_ratio"], 0.25, 0.08),
        "no_glissando": 1 - sig(F["pitch_range_st"], 4, 1.2),
        "stable_envelope": 1 - sig(F["env_peak_rate"], 1.0, 0.35),
        "flat_dynamics": 1 - sig(F["env_dyn_range_db"], 9, 2.5),
    }
    w = {"harmonic": 1.2, "voiced": 1.0, "pitch_stable": 1.2, "low_density": 1.0,
         "sustained": 1.0, "no_glissando": 1.0, "stable_envelope": 0.8,
         "flat_dynamics": 1.0}
    S["paulstretch"], C["paulstretch"] = wmean(c, w), c
    # 2 Markov - noisy, aperiodic, timbrally varying, continuous
    c = {
        "flat_spectrum": sig(F["flatness"], 0.2, 0.06),
        "aperiodic": 1 - sig(F["hnr_db"], 3, 2.5),
        "unvoiced": 1 - sig(F["voiced_ratio"], 0.4, 0.12),
        "timbral_variation": sig(F["spectral_variability"], 1.0, 0.5),
        "continuous": 1 - sig(F["silence_ratio"], 0.3, 0.08),
    }
    w = {"flat_spectrum": 1.3, "aperiodic": 1.0, "unvoiced": 0.8,
         "timbral_variation": 0.8, "continuous": 1.0}
    S["markov"], C["markov"] = wmean(c, w), c
    # 3 MDS - discrete separable segments with distinct timbres
    c = {
        "segments": sig(F["mds_segments"], 3.5, 0.8),
        "separated": sig(F["silence_ratio"], 0.15, 0.06),
        "onset_density": sig(F["onset_rate"], 1.2, 0.5),
        "timbre_diff": sig(F["mds_timbre_spread"], 0.6, 0.25),
    }
    w = {"segments": 1.2, "separated": 1.0, "onset_density": 0.8, "timbre_diff": 0.8}
    S["mds"], C["mds"] = wmean(c, w), c
    # 4 Spiral - continuous voiced glissando
    c = {
        "pitch_range": sig(F["pitch_range_st"], 4, 1.2),
        "monotonic": sig(F["pitch_monotonicity"], 0.6, 0.1),
        "continuous": sig(F["pitch_continuity"], 0.6, 0.1),
        "voiced": sig(F["voiced_ratio"], 0.6, 0.1),
        "trend": sig(abs(F["pitch_net_change_st"]), 3, 1),
        "unfragmented": 1 - sig(F["pitch_breaks_per_s"], 1.0, 0.4),
    }
    w = {"pitch_range": 1.2, "monotonic": 1.0, "continuous": 1.0, "voiced": 0.8,
         "trend": 1.0, "unfragmented": 0.8}
    S["spiral"], C["spiral"] = wmean(c, w), c
    # 5 MC varispeed - complex dynamic envelope determines spread across 8 constant speeds
    c = {
        "dynamic_range": sig(F["env_dyn_range_db"], 10, 3),
        "env_peaks": sig(F["env_peaks"], 3, 1),
        "fluctuation_rate": sig(F["env_peak_rate"], 0.8, 0.3),
        "env_complexity": sig(F["env_complexity"], 0.3, 0.12),
    }
    w = {"dynamic_range": 1.0, "env_peaks": 1.0, "fluctuation_rate": 0.8, "env_complexity": 1.0}
    S["speeddev"], C["speeddev"] = wmean(c, w), c
    # 6 Groove - percussive events with changing density
    c = {
        "percussive": sig(F["perc_char"], 0.45, 0.1),
        "events": sig(F["groove_events"], 4, 1.2),
        "onset_rate": sig(F["onset_rate"], 2.0, 0.8),
        "density_change": sig(max(F["density_cv"], abs(F["density_trend"])), 0.25, 0.08),
        "transients": sig(F["transient_strength_db"], 10, 3),
        "drum_classes": sig(F["groove_types"], 1.5, 0.3),
    }
    w = {"percussive": 1.3, "events": 1.0, "onset_rate": 0.8, "density_change": 0.8,
         "transients": 0.8, "drum_classes": 0.6}
    S["groove"], C["groove"] = wmean(c, w), c
    return S, C


def wmean(c, w):
    return sum(c[k] * w[k] for k in c) / sum(w[k] for k in c)


def eligibility(F):
    """Hard gates per transformation, mirroring each script's input needs.
    Returns {id: (ok, reason)}."""
    E = {}
    # v0.5.0: a clear kind of gesture replaces the gates that were musical
    # assumptions; what a script needs technically always stays
    K = dict((k, v >= 0.5) for k, v in kinds(F).items())
    def gate(conds):
        bad = [msg for ok, msg in conds if not ok]
        return (len(bad) == 0, "; ".join(bad) if bad else "ok")
    E["paulstretch"] = gate([
        (F["duration"] >= 0.4, "phrase shorter than 0.4 s"),
        (K["paulstretch"] or F["voiced_ratio"] >= 0.35, "voiced ratio %.2f < 0.35" % F["voiced_ratio"]),
        (K["paulstretch"] or F["hnr_db"] >= 2.0, "harmonicity %.1f dB < 2" % F["hnr_db"]),
    ])
    E["markov"] = gate([
        (F["markov_grains_80ms"] >= 8, "fewer than 8 grains of 80 ms (script needs 2 x states)"),
        (K["markov"] or F["flatness"] >= 0.05 or F["hnr_db"] < 6,
         "spectrum neither flat (%.2f) nor aperiodic (%.1f dB)" % (F["flatness"], F["hnr_db"])),
    ])
    E["mds"] = gate([
        (F["mds_segments"] >= 3 or (K["mds"] and F["mds_legato_segments"] >= 2),
         "Praat silence segmentation finds %d segment(s) < 3" % F["mds_segments"]),
        (F["mds_segments"] < 3 or F["mds_seg_median_dur"] >= 0.1, "segments too short for MFCC analysis"),
    ])
    E["spiral"] = gate([
        (F["voiced_frames"] >= 20, "no valid pitch trajectory (%d voiced frames)" % F["voiced_frames"]),
        (F["voiced_ratio"] >= 0.4, "voiced ratio %.2f < 0.4" % F["voiced_ratio"]),
        (K["spiral"] or F["pitch_range_st"] >= 2.0, "pitch range %.1f st < 2" % F["pitch_range_st"]),
        (F["pitch_continuity"] >= 0.4, "pitch contour fragmented (continuity %.2f)" % F["pitch_continuity"]),
    ])
    E["speeddev"] = gate([
        (F["env_peaks"] >= 2, "fewer than 2 dynamic peaks"),
        (F["env_dyn_range_db"] >= 6, "dynamic range %.1f dB < 6" % F["env_dyn_range_db"]),
    ])
    E["groove"] = gate([
        (F["groove_events"] >= (1 if K["groove"] else 3),
         "Groove Creator detector finds %d classified event(s) < 3" % F["groove_events"]),
        (K["groove"] or F["perc_char"] >= 0.25, "not percussive enough (%.2f < 0.25)" % F["perc_char"]),
    ])
    return E


def score_all(F):
    """Raw scores -> cross-category safeguards -> eligibility mask."""
    S, C = raw_scores(F)
    notes = []
    # glissando must not read as stable harmonic material
    g = sig(F["pitch_range_st"], 5, 1.5) * sig(F["pitch_monotonicity"], 0.6, 0.1)
    if g > 0.05:
        S["paulstretch"] *= (1 - 0.5 * g)
        notes.append("paulstretch x%.2f (glissando safeguard)" % (1 - 0.5 * g))
    # noisy percussion must not read as a continuous noise texture
    pc = F["perc_char"]
    S["markov"] *= (1 - 0.6 * pc)
    if pc > 0.05:
        notes.append("markov x%.2f (percussive safeguard)" % (1 - 0.6 * pc))
    # tonal attack sequences belong to MDS more than to the drum classifier
    S["mds"] *= (1 - 0.5 * pc)
    if pc > 0.05:
        notes.append("mds x%.2f (percussive events prefer Groove)" % (1 - 0.5 * pc))
    # The envelope-driven MC speed spread yields to strongly supported,
    # more input-specific and ELIGIBLE categories.
    E = eligibility(F)
    # a kind whose script cannot work with this phrase does not count
    K = dict((k, v if E[k][0] else 0.0) for k, v in kinds(F).items())
    m = KIND_WEIGHT * max(K.values())
    if m > 0.05:
        for k in S:
            S[k] = (1 - m) * S[k] + KIND_WEIGHT * K[k]
        notes.append("kind of gesture: " + ", ".join(
            "%s %.2f" % (k, v) for k, v in sorted(K.items(), key=lambda q: -q[1]) if v >= 0.05))
    others = [v for k, v in S.items() if k != "speeddev" and E[k][0]]
    other = max(others) if others else 0.0
    dom = 1 - 0.45 * sig(other, 0.6, 0.08)
    S["speeddev"] *= dom
    if dom < 0.98:
        notes.append("speeddev x%.2f (an eligible specific category scores %.2f)" % (dom, other))
    return S, C, E, notes


def decide(F, forced=None):
    S, C, E, notes = score_all(F)
    ranking = [k for k in TRANSFORM_IDS if E[k][0] and S[k] >= CONFIDENCE_THRESHOLD[k]]
    ranking.sort(key=lambda k: (-round(S[k], 6), TIE_PRIORITY.index(k)))
    info = {"scores": S, "components": C, "elig": E, "notes": notes, "ranking": ranking}
    if forced == "passthrough":
        info["mode"] = "manual"
        info["selected"] = "passthrough"
        ranking.clear()
    elif forced and forced in TRANSFORM_IDS:
        info["mode"] = "manual"
        info["selected"] = forced
        if not E[forced][0]:
            info["warning"] = "manual choice is INELIGIBLE: " + E[forced][1]
    else:
        info["mode"] = "auto"
        info["selected"] = ranking[0] if ranking else "passthrough"
    if len(ranking) >= 2 and S[ranking[0]] - S[ranking[1]] < AMBIGUITY_MARGIN:
        info["ambiguous"] = "%s %.3f vs %s %.3f" % (ranking[0], S[ranking[0]],
                                                    ranking[1], S[ranking[1]])
    return info


# ---------------- parameter mapping ----------------
SPIRAL_FLOOR_MAX, SPIRAL_CEIL_MAX = 2940.0, 6300.0     # v0.4.22: 0.7 x / 1.5 x 4200 Hz


def params_all(F, audio, sr, nch, seed):
    P = {}
    dur = F["duration"]
    # 1 Paulstretch: stability -> stretch, response length capped
    stab = 0.5 * (sig(F["hnr_db"], 6, 3) + (1 - sig(F["f0_std_st"], 1.0, 0.4)))
    stretch = 2.0 + 4.0 * stab
    crop = (0.0, dur)
    if dur * stretch > MAX_RESPONSE_S:
        stretch = max(2.0, MAX_RESPONSE_S / dur)
        if dur * stretch > MAX_RESPONSE_S + 1e-6:
            crop = most_stable_window(F, MAX_RESPONSE_S / stretch)
    f0m = nz(F["f0_median"], 200.0)
    P["paulstretch"] = {
        "stretch": round(stretch, 3),
        "window": 0.35 if f0m < 110 else 0.25,
        "overlap": 75,
        "stereo": 1,
        "phase_offset": 0.3,
        "crop_start": round(crop[0], 4),
        "crop_end": round(crop[1], 4),
        "expected_out_s": round((crop[1] - crop[0]) * stretch, 2),
    }
    # 2 Markov: spectral variability -> states, flux changes -> grain
    g_ms = clamp(110 - 30 * sig(F["flux_cv"], 1.0, 0.4), 50, 140)
    k = int(round(4 + 4 * sig(F["spectral_variability"], 1.0, 0.5)))
    n_gr = math.floor((dur - g_ms / 1000) / (g_ms / 1000 * 0.5)) + 1 if dur > g_ms / 1000 else 0
    while k > 2 and n_gr < 2 * k:
        k -= 1
    if dur < 4 * g_ms / 1000:
        g_ms = clamp(dur / 4 * 1000 * 0.95, 20, 140)
    P["markov"] = {
        "grain_ms": round(g_ms, 1),
        "analysis_overlap": 0.5,
        "states": k,
        "randomness": round(clamp(0.1 + 0.3 * sig(F["centroid_cv"], 0.2, 0.08), 0.1, 0.4), 3),
        "out_dur": round(clamp(1.25 * dur, 4.0, MAX_RESPONSE_S), 2),
        "synth_overlap": 0.5,
        "varispeed": 0.0,
        "jitter": 0.1,
        "density_var": round(clamp(0.25 * F["density_cv"], 0.0, 0.3), 3),
        "decorrelation": 0.3 if nch >= 1 else -1,
        "seed": seed,
        "grains_available": n_gr,
    }
    # 3 MDS: segmentation emulated in Python with the script's own rules
    segd = F["mds_seg_median_dur"] or 0.2
    gap = F["mds_gap_median"] or 0.1
    thr_m, sil_m, n_m = F["mds_thr_db"], F["mds_min_silent"], F["mds_segments"]
    if n_m < 3 and F.get("_mds_legato"):                 # v0.5.0: notes joined by small dips
        thr_m, sil_m, sg = F["_mds_legato"]
        n_m, segd = len(sg), sorted(b - a for a, b in sg)[len(sg) // 2]
        gap = 0.06
    P["mds"] = {
        "silence_threshold_db": thr_m,
        "min_silent": sil_m,
        "min_sounding": 0.1,
        "max_formant": 5500,
        "n_formants": 5,
        "n_mfcc": 12,
        "between": round(clamp(0.5 * gap, 0.03, 0.2), 3),
        "expected_segments": n_m,
        "segment_median_s": round(segd, 3),
    }
    # 4 Spiral: range -> semitones, movement rate -> acceleration, length -> spirals
    fl = nz(F["f0_p5"], 80.0)
    fh = nz(F["f0_p95"], 600.0)
    # v0.4.22: up to the highest recognised fundamental (it was 400 / 1200 Hz)
    floor_p = clamp(0.7 * fl, 50.0, min(SPIRAL_FLOOR_MAX, 0.2 * sr))
    ceil_p = clamp(1.5 * fh, floor_p * 2, min(SPIRAL_CEIL_MAX, 0.45 * sr - 1))
    P["spiral"] = {
        "spirals": int(clamp(round(1 + dur / 3.0), 1, 3)),
        "semitones": round(clamp(F["pitch_range_st"], 3.0, 12.0), 2),
        "acceleration": round(clamp(1 + F["pitch_rate_st_s"] / 30.0, 1.0, 2.0), 3),
        "time_step": 0.005,
        "floor": round(floor_p, 1),
        "ceiling": round(ceil_p, 1),
    }
    # 5 MAX MC Deviate (v0.7): envelope controls speed deviation *between* channels.
    # Each channel runs at one constant playback speed. Pitch and D/s duration
    # change together; there is NO intra-channel time-varying acceleration.
    # Envelope variation is used as a musical gesture -> spatial/rate spread:
    # subtle fluctuations = subtle varispeed dispersion; intricate swells
    # = larger differences across eight static playback rates.
    dyn = sig(F["env_dyn_range_db"], 12.0, 4.0)
    complexity = sig(F["env_complexity"], 0.45, 0.20)
    peaks = sig(F["env_peaks"], 4.0, 1.25)
    spread = clamp(0.06 + 0.12 * dyn + 0.12 * complexity + 0.10 * peaks,
                   0.06, 0.40)
    # For d in [0,0.95], speed factors are uniform in [1-d,1+d].
    # All output durations obey D/(1+d) <= duration <= D/(1-d).
    # Use the slowest possible channel for an actual hard output cap.
    deviation_cap = max(0.0, 1.0 - dur / MAX_RESPONSE_S)
    spread = min(spread, deviation_cap, 0.40)
    P["speeddev"] = {
        "preset": "MAX MC Deviate (fresh random every run)",
        "deviation": round(spread, 4),
        "min_speed": round(1.0 - spread, 4),
        "max_speed": round(1.0 + spread, 4),
        "min_channel_duration_s": round(dur / (1.0 + spread), 3),
        "max_channel_duration_s": round(dur / max(1.0 - spread, 1e-6), 3),
        "engine": "MC-style varispeed (pitch follows speed)",
        "output": "MC stereo mix (odd L / even R)",
        "random_seed": 0,  # Preset overrides seed and draws fresh factors every time
    }
    # 6 Groove: IOIs -> tempo (with documented fallback), density -> groove
    tempo, reliable = estimate_tempo(F)
    beat = 60.0 / tempo
    bars = min((1, 2, 4), key=lambda b: abs(b * 4 * beat - dur))
    dt, dcv = F["density_trend"], F["density_cv"]
    if F["onset_rate"] < 1.0:
        pattern = "Sparse Minimal"
    elif dt > 0.5:
        pattern = "Double-time Feel"
    elif dt < -0.5:
        pattern = "Half-time Feel"
    elif dcv > 0.6:
        pattern = "Breakbeat"
    elif F["ioi_cv"] > 0.5:
        pattern = "Syncopated Funk"
    else:
        pattern = "Standard 4/4"
    P["groove"] = {
        "bars": bars,
        "pattern": pattern,
        "tempo": round(tempo, 2),
        "tempo_reliable": int(reliable),
        "onset_thr_db": F["groove_onset_thr_db"],
        "min_silence": round(clamp(0.5 * F["ioi_min"], 0.03, 0.08) if F["ioi_min"] > 0 else 0.05, 3),
        "max_segment": 0.15,
        "density": round(clamp(0.35 + 0.08 * F["onset_rate"], 0.3, 0.9), 3),
        "clip_max": 0.12,
        "attack": 0.002,
        "release": 0.05,
        "shape": 1.2,
        "stereo": 1,
    }
    return P


def estimate_tempo(F):
    """Median IOI folded into 80-160 BPM. Unreliable -> 100 BPM fallback."""
    if F["onsets_n"] >= 4 and F["ioi_median"] > 0 and F["ioi_cv"] <= 0.6:
        bpm = 60.0 / F["ioi_median"]
        while bpm < 80:
            bpm *= 2
        while bpm >= 160:
            bpm /= 2
        return bpm, True
    return 100.0, False


def most_stable_window(F, length):
    import numpy as np
    per = F["_per"]
    act = F["_active"][:len(per)]
    hop = F["_hop"]
    w = max(1, int(round(length / hop)))
    score = per[:len(act)] * act
    if len(score) <= w:                     # the sounding part is shorter than the window
        a = min(F.get("region_start", 0.0), max(0.0, F["duration"] - length))
        return (a, min(F["duration"], a + length))
    cs = np.concatenate([[0], np.cumsum(score)])
    best = int(np.argmax(cs[w:] - cs[:-w])) * hop + F.get("region_start", 0.0)
    return (best, min(F["duration"], best + length))


def audio_seed(audio):
    import numpy as np
    b = np.ascontiguousarray(audio, dtype=np.float32).tobytes()
    return 1 + (zlib.crc32(b) % 2000000000)


# ============================================================
# phrase detection (pure state machine, testable without hardware)
# ============================================================
class PhraseDetector:
    """IDLE -> (calibrate) -> LISTENING -> PHRASE -> done.
    Feed blocks of exactly `hop` frames.  Hysteresis: onset needs
    `on_frames` consecutive frames above floor + sensitivity; the phrase
    stays alive while frames exceed (onset threshold - hysteresis);
    `end_silence` of continuous quiet ends it; phrases shorter than
    `min_phrase` are discarded as false triggers.
    v0.4.10:
    - STABLE noise floor: it learns only from input within 3 dB of it
      (slowly, time constant ~2.5 s) and falls quickly; input that stays
      higher for 4 s without a phrase is taken as a change of room noise
      and learned (~1 s).  Before, the floor rose 3 %% per 10 ms with ANY
      input below the threshold, so a crescendo pulled the threshold up
      with it and was never detected.
    - GRADUAL ENTRY: a phrase is captured from where its rise began
      (walking back while above floor + 3 dB, up to 2 s), not only 0.25 s
      before the threshold was crossed.
    - LONG PHRASE: at max_phrase the phrase is cut at its quietest point in
      the last 30 %% (the latest frame within 3 dB of the quietest) and the
      rest CONTINUES as the next phrase (rearm) - no sample is lost.  A
      phrase that reaches max_phrase completely FLAT (< 4 dB between its
      5th and 95th percentile level) AND noise-like (spectral flatness >
      0.25: a fan, air conditioning) is steady background: the floor
      learns its level and nothing is carried.  A held tone continues.
    v0.4.11: calibration ignores digital silence (floor >= -90 dBFS); flat
      input above the floor is learned within 0.3 s (a rise of the mic
      noise after calibration no longer blocks every phrase end); a phrase
      whose last 1.5 s are flat noise-like background ends where that
      background began (or is discarded when it is nothing else)."""
    FLOOR_NEAR_DB = 3.0
    FLOOR_RISE = 0.004
    FLOOR_FALL = 0.2
    FLOOR_DRIFT_S = 4.0
    FLOOR_DRIFT = 0.01
    PRE_MAX_S = 2.0
    STEADY_DB = 4.0
    CALIB_MIN_DB = -100.0        # v0.4.11: calibration ignores digital silence
    CALIB_TIMEOUT_S = 3.0
    FLOOR_MIN_DB = -90.0
    FLAT_LEARN_S = 0.3           # v0.4.11: flat input above the floor learned after 0.3 s
    FLAT_LEARN_DB = 2.0
    FLAT_LEARN_RATE = 0.03
    FLOOR_RESTORE_S = 1.0        # v0.4.19: see _floor_update
    FLOOR_SETTLE_S = 15.0        # v0.4.19: learned background heard this long is the room
    NOISE_MASKED_DB = 10.0       # v0.4.19: playback hides the learned noise by more than this
    RELEASE_S = 1.5              # v0.4.11: flat noise-like tail -> the phrase is over
    RELEASE_FLAT_DB = 3.0
    RELEASE_BELOW_PEAK_DB = 10.0
    EVENT_RISE_DB = 12.0         # v0.4.20: a noisy GESTURE enters clearly: this far above the
    EVENT_RISE_S = 0.25          #   floor, within this time ...
    EVENT_MIN_DB = -50.0         #   ... and is not just microphone noise
    EVENT_MAX_S = 8.0            #   steady for longer than this = background after all
    SPECTRAL_MOVE_DB = 2.0       # v0.4.20: band levels moving more than this = not background

    ROOM_PCT = 95                # v0.4.21: the room's own fluctuation = this percentile of its
    ROOM_FRAMES = 1000           #   10 ms levels (last 10 s) above the floor ...
    ROOM_MIN_FRAMES = 200
    ROOM_SPREAD_MAX_DB = 14.0    #   ... at most this much
    ROOM_MARGIN_DB = 1.0         # a phrase ends below floor + spread + margin ...
    BELOW_PLAYING_DB = 42.0      # v0.5.0: this far below the loud playing = a pause (breath)
    ROOM_HYST_DB = 3.0           # ... and starts at least this much above that

    def __init__(self, sr, channels, sensitivity_db=9.0, min_phrase=0.5,
                 end_silence=0.6, max_phrase=12.0, preroll=0.25, hop_s=0.01,
                 calib_s=0.5, hysteresis_db=4.0, abs_min_db=-65.0):
        import numpy as np
        self.np = np
        self.sr, self.ch = sr, channels
        self.hop = int(round(hop_s * sr))
        self.hop_s = self.hop / sr
        self.sens, self.hyst, self.abs_min = sensitivity_db, hysteresis_db, abs_min_db
        self.min_phrase, self.end_silence, self.max_phrase = min_phrase, end_silence, max_phrase
        self.pre_n = max(1, int(round(preroll / self.hop_s)))
        self.calib_n = max(1, int(round(calib_s / self.hop_s)))
        self.on_frames = 3
        self.state = "CALIBRATING"
        self.calib = []
        self.floor = None
        self.pre, self.pre_db = [], []
        self.buf, self.buf_db = [], []
        self.above = 0
        self.frames_in = 0
        self.silent_run = 0
        self.last_active = 0
        self.start_active = 0
        self.false_triggers = 0
        self.gradual_entries = 0     # phrases captured from further back than the pre-roll
        self.steady_learned = 0      # flat max_phrase phrases learned as background
        self.continued = False       # this phrase continues a flat max_phrase phrase
        self.next_continued = False
        self.pending_cont = False
        self.pending_frames = 0
        self.digital_silence = True
        self.ended_by = ""
        self.peak_db = -200.0
        self.last_db = -200.0
        self.last_eff_db = -200.0
        self.quiet_above = 0
        self.carry = None
        self.cut_end = None
        self.calib_frames = 0
        self.last_discard = ""
        self.background_releases = 0
        self.floor_before = None     # v0.4.19: the floor before noise was learned
        self.below_run = 0
        self.settle_run = 0
        self.settled = False         # the learned noise was accepted as the room
        self.noise_ver = 0           # counts learnings (the gate measures the noise then)
        self.noise_fast = False      # learned by the flat-input rule (0.3 s), not from a phrase
        self.rise_from = None
        self.floor_restores = 0
        self.pre_max = int(round(self.PRE_MAX_S / self.hop_s)) + self.pre_n + self.on_frames
        # v0.2.0: optional callable returning the expected speaker->mic
        # leakage level in dBFS (or None).  None = no leakage lifting.
        self.leak_level = None
        # v0.4.21: how far the room noise itself rises above the floor
        self.room = collections.deque(maxlen=self.ROOM_FRAMES)
        self.room_stage = collections.deque()    # the last 2 s: may still become a phrase
        self.room_seen = 0
        self.room_first = []         # until ROOM_MIN_FRAMES are known: calibration + first moments
        self.spread = 0.0
        self.rise_run = 0

    def _room_learn(self, db):
        """v0.4.21: one frame of the room (listening, no playback).  It counts
        only when no phrase began within the 2 s after it, so a crescendo
        does not raise the threshold it is about to cross."""
        self.room_stage.append(db - self.floor)
        if len(self.room_stage) <= int(self.PRE_MAX_S / self.hop_s):
            return
        self.room.append(self.room_stage.popleft())
        self.room_seen += 1
        if self.room_seen >= self.ROOM_MIN_FRAMES and self.room_seen % 10 == 0:
            self._set_spread(self.room)

    def _set_spread(self, dev):
        self.spread = clamp(float(self.np.percentile(list(dev), self.ROOM_PCT)), 0.0,
                            self.ROOM_SPREAD_MAX_DB)

    def _room_first(self, dev):
        """v0.4.21: provisional room levels, for a performer who begins at once."""
        if self.room_seen < self.ROOM_MIN_FRAMES and len(dev):
            self.room_first.extend(dev)
            self._set_spread(self.room_first + list(self.room))

    def noise_ref(self):
        """v0.4.21: the room noise for the activity mask of the analysis."""
        return max(self.floor, self.base_thresholds()[1] - 6.0)

    def base_thresholds(self):
        """start / end threshold without playback.  v0.4.21: a floor follows
        the quietest moments; in a room whose level fluctuates (rumble) the
        noise itself often stands 8-10 dB above it, and a phrase must be able
        to end THERE.  Even noise (spread < ~4 dB): exactly as before."""
        on = max(self.floor + self.sens, self.abs_min)
        off = on - self.hyst
        off = max(off, self.floor + self.spread + self.ROOM_MARGIN_DB)
        return max(on, off + self.ROOM_HYST_DB), off

    def thresholds(self):
        on, off = self.base_thresholds()
        if self.leak_level is not None:
            lv = self.leak_level()
            if lv is not None:
                on = max(on, lv + 6.0)
                off = max(off, lv + 3.0)
        return on, off

    # ---- helpers ----
    def _pre_push(self, block, db):
        self.pre.append(block)
        self.pre_db.append(db)
        if len(self.pre) > self.pre_max:
            del self.pre[:len(self.pre) - self.pre_max]
            del self.pre_db[:len(self.pre_db) - self.pre_max]

    def _learn_background(self, level):
        """v0.4.19: take `level` as the new floor, remembering the measured
        one in case the 'background' turns out to have been a gesture."""
        if level > self.floor + self.FLOOR_NEAR_DB:
            if self.floor_before is None:
                self.floor_before = self.floor
            self.settled = self.noise_fast = False
            self.noise_ver += 1
        self.below_run = self.settle_run = 0
        self.floor = max(level, self.FLOOR_MIN_DB)

    def _rise_noted(self):
        """Without playback the floor also follows steady input directly.
        Remember where it came from: that noise, too, may stop while leakage
        keeps the raw input high.  Nothing is suspended (settled)."""
        if self.floor_before is None and self.rise_from is not None and \
                self.floor > self.rise_from + self.FLOOR_NEAR_DB:
            self.floor_before = self.rise_from
            self.settled = True
        if self.floor_before is not None and self.settled:
            self.noise_fast = True
            self.noise_ver += 1

    def _floor_update(self, db, hold=False, frozen=False, expect=None):
        """expect (v0.4.19) = the residual level that the learned noise would
        still produce now, were it sounding (EchoGate.noise_expect); None =
        the floor itself."""
        if frozen:
            return                       # v0.4.19: calibration in progress
        near = self.FLOOR_NEAR_DB
        if self.floor_before is not None and self.floor <= self.floor_before + near:
            self.floor_before = None     # already back where it was
        lim = self.floor if expect is None else min(self.floor, expect)
        masked = lim < self.floor - self.NOISE_MASKED_DB     # playback hides the noise: no evidence
        if self.floor_before is not None and not self.settled and not masked and db >= lim - near:
            self.settle_run += 1
            if self.settle_run * self.hop_s >= self.FLOOR_SETTLE_S:
                self.settled = True      # it is the room - the way back stays open
        if hold:
            # v0.4.19: the floor must be able to come back down during playback.
            # 1. the raw input itself is below it: the floor is simply wrong
            if self.last_db < self.floor - self.FLOOR_NEAR_DB:
                self.floor += self.FLOOR_FALL * (self.last_db - self.floor)
                self.floor = max(self.floor, self.FLOOR_MIN_DB)
                self.quiet_above = self.below_run = 0
                return
            # 2. leakage keeps the raw input up, but the residual stays below a
            #    floor that was LEARNED from noise: restore the measured one
            #    (also long after it was accepted as the room: it may stop)
            if self.floor_before is not None and masked:
                return
            if self.floor_before is not None and db < lim - near:
                self.below_run += 1
                if self.below_run * self.hop_s >= self.FLOOR_RESTORE_S:
                    self.floor, self.floor_before = self.floor_before, None
                    self.floor_restores += 1
                    self.below_run = 0
                self.quiet_above = 0
                return
            self.below_run = 0
            # v0.4.13: while playback is present the level is a RESIDUAL
            # (input minus predicted leakage): the floor only follows it
            # slowly when it is close, never down into an over-subtraction
            # and never up with what the prediction left over
            if abs(db - self.floor) < self.FLOOR_NEAR_DB:
                self.floor += self.FLOOR_RISE * (db - self.floor)
            self.quiet_above = 0
            return
        if db < self.floor:
            self.floor += self.FLOOR_FALL * (db - self.floor)
            self.quiet_above = 0
        elif db < self.floor + self.FLOOR_NEAR_DB:
            self.floor += self.FLOOR_RISE * (db - self.floor)
            self.quiet_above = 0
        else:
            if self.quiet_above == 0:
                self.rise_from = self.floor
            self.quiet_above += 1
            k = int(round(self.FLAT_LEARN_S / self.hop_s))
            if self.quiet_above >= k and len(self.pre_db) >= k:
                recent = self.pre_db[-k:] + [db]
                if max(recent) - min(recent) < self.FLAT_LEARN_DB:
                    # v0.4.11: steady input above the floor = the room / mic changed
                    self.floor += self.FLAT_LEARN_RATE * (db - self.floor)
                    self._rise_noted()
                    return
            if self.quiet_above * self.hop_s >= self.FLOOR_DRIFT_S:
                self.floor += self.FLOOR_DRIFT * (db - self.floor)
                self._rise_noted()
        self.floor = max(self.floor, self.FLOOR_MIN_DB)

    def _entry_start(self):
        """(start, rise) indices in pre: rise = first frame of the rise
        (walking back while above floor + 3 dB, at most PRE_MAX_S), start =
        rise minus the pre-roll."""
        n = len(self.pre_db)
        rise = n - self.above
        thr = self.floor + max(self.FLOOR_NEAR_DB, self.spread)     # v0.4.21: not back into the room
        while rise > 0 and self.pre_db[rise - 1] > thr:
            rise -= 1
        return max(0, rise - self.pre_n), rise

    def _noise_like(self, i0=None, i1=None, n_frames=12, n_fft=2048):
        """spectral flatness (geometric / arithmetic mean power, 100 Hz-8 kHz)
        of frames spread over the phrase: > 0.25 = noise-like (a fan, air
        conditioning), a held tone or chord is far below."""
        np = self.np
        a = self.buf[self.start_active if i0 is None else i0:i1]
        if not a:
            return False
        x = np.concatenate(a, axis=0)
        x = x.mean(axis=1) if x.ndim == 2 else x
        if len(x) < n_fft:
            return False
        fq = np.fft.rfftfreq(n_fft, 1.0 / self.sr)
        band = (fq >= 100) & (fq <= min(8000, self.sr / 2))
        vals = []
        for st in np.linspace(0, len(x) - n_fft, n_frames).astype(int):
            pw = np.abs(np.fft.rfft(x[st:st + n_fft] * np.hanning(n_fft))) ** 2
            pb = pw[band] + 1e-20
            vals.append(np.exp(np.mean(np.log(pb))) / np.mean(pb))
        return float(np.median(vals)) > 0.25

    def _clear_entry(self):
        """v0.4.20: did this steady sound begin like an event?"""
        lv = self.np.array(self.buf_db[self.start_active:])
        plateau = float(self.np.median(lv))
        if plateau < max(self.floor + self.EVENT_RISE_DB, self.EVENT_MIN_DB):
            return False
        return int(self.np.argmax(lv >= plateau - 3.0)) * self.hop_s <= self.EVENT_RISE_S

    def _spectrum_moves(self, i0, i1, block_s=0.25, n_fft=1024):
        """v0.4.20: mean of the three largest standard deviations of seven
        octave-band levels between 0.25 s blocks.  Stationary noise stays
        below 1 dB."""
        np = self.np
        x = np.concatenate(self.buf[i0:i1], axis=0)
        x = x.mean(axis=1) if x.ndim == 2 else x
        k = int(block_s * self.sr)
        if len(x) < 3 * k:
            return False
        fq = np.fft.rfftfreq(n_fft, 1.0 / self.sr)
        ed = [e for e in (150, 300, 600, 1200, 2400, 4800, 9600, 16000) if e < self.sr / 2]
        lv = []
        for b in range(len(x) // k):
            pw = np.abs(np.fft.rfft(frame_signal(x[b * k:(b + 1) * k], n_fft, n_fft // 2) *
                                    np.hanning(n_fft), axis=1)) ** 2
            pw = pw.mean(axis=0)
            lv.append([10 * np.log10(pw[(fq >= lo) & (fq < hi)].sum() + 1e-20)
                       for lo, hi in zip(ed, ed[1:])])
        sd = np.sort(np.std(np.array(lv), axis=0))
        return float(sd[-3:].mean()) > self.SPECTRAL_MOVE_DB

    def _release_check(self):
        """v0.4.11: is the end of this 'phrase' only background?  The last
        RELEASE_S flat (< RELEASE_FLAT_DB between 10th and 90th percentile)
        and noise-like, and either >= RELEASE_BELOW_PEAK_DB under the phrase
        peak (a tail of background after the playing: end the phrase where
        it began) or the whole phrase flat noise (discard it)."""
        np = self.np
        w = int(round(self.RELEASE_S / self.hop_s))
        n = len(self.buf_db)
        if n - self.start_active < w:
            return None
        win = np.array(self.buf_db[n - w:])
        p10, p50, p90 = np.percentile(win, [10, 50, 90])
        if p90 - p10 >= self.RELEASE_FLAT_DB:
            return None
        whole = np.array(self.buf_db[self.start_active:])
        only_noise = np.percentile(whole, 95) - np.percentile(whole, 5) < self.STEADY_DB
        tail = p50 < self.peak_db - self.RELEASE_BELOW_PEAK_DB
        if not (only_noise or tail) or not self._noise_like(n - w, n):
            return None
        # v0.4.20: noise can be the gesture.  Moving spectrum = not a fan; a
        # clear entry gets the time to end by itself.
        if self._spectrum_moves(max(self.start_active, n - 2 * w) if only_noise else n - w, n):
            return None                          # (not across the end of the playing)
        if only_noise and (n - self.start_active) * self.hop_s < self.EVENT_MAX_S and \
                self._clear_entry():
            return None
        self._learn_background(float(p50) - 1.0)
        self.background_releases += 1
        if only_noise:
            self.false_triggers += 1
            self.last_discard = "noise"
            self.state = "LISTENING"
            self.pre, self.pre_db = self.buf[-self.pre_n:], self.buf_db[-self.pre_n:]
            self.buf, self.buf_db = [], []
            self.above = 0
            return "discarded"
        end = n - w                                  # the background began here
        self.last_active = min(self.last_active, end - 1)
        if (self.last_active - self.start_active + 1) * self.hop_s < self.min_phrase:
            self.false_triggers += 1
            self.last_discard = "short"
            self.state = "LISTENING"
            self.pre, self.pre_db = self.buf[-self.pre_n:], self.buf_db[-self.pre_n:]
            self.buf, self.buf_db = [], []
            self.above = 0
            return "discarded"
        self.ended_by = "background"
        self.state = "DONE"
        return "end"

    def _quiet_cut(self):
        """cut index for a phrase at max_phrase: after the latest frame within
        3 dB of the quietest one in the last 30 % of the phrase."""
        a = self.start_active
        n = len(self.buf_db)
        lo = a + int(0.7 * (n - a))
        seg = self.buf_db[lo:n]
        if len(seg) < 2:
            return n
        m = min(seg)
        k = max(i for i, v in enumerate(seg) if v <= m + 3.0)
        return min(n, lo + k + 1)

    def rearm(self):
        """v0.2.0: continue listening after an 'end' without recalibrating.
        The noise floor is kept and the quiet tail after the phrase becomes
        the pre-roll of the next one.  v0.4.10: after a max_phrase cut, the
        rest of the sound continues as the next phrase (state PHRASE)."""
        self.continued = False
        # a flat max_phrase phrase whose cut left nothing to carry: if the next
        # phrase starts within 0.5 s it still counts as its continuation
        self.pending_cont = self.next_continued and self.ended_by == "max_duration"
        self.pending_frames = 0
        if self.carry is not None and len(self.carry[0]):
            self.continued = self.next_continued       # a flat phrase continues
            self.buf, self.buf_db = list(self.carry[0]), list(self.carry[1])
            self.carry, self.cut_end = None, None
            self.start_active = 0
            self.last_active = len(self.buf) - 1
            self.silent_run = 0
            self.above = 0
            self.ended_by = ""
            self.peak_db = max(self.buf_db)
            self.state = "PHRASE"
            return
        k = self.last_active + 1
        keep = self.pre_n + self.on_frames
        self.pre = list(self.buf[k:][-keep:])
        self.pre_db = list(self.buf_db[k:][-keep:])
        self.buf, self.buf_db = [], []
        self.carry, self.cut_end = None, None
        self.above = 0
        self.silent_run = 0
        self.ended_by = ""
        self.peak_db = -200.0
        self.state = "LISTENING"

    def feed(self, block, gate=None):
        """gate (v0.4.13) = None, or (offset_db <= 0, playback_present,
        lift_dbfs) from the EchoGate: the frame is judged by the level of
        its RESIDUAL (input minus predicted speaker leakage), which must
        also stand above `lift` (the residual the model leaves over with
        playback alone).  The stored audio is the input, unchanged.
        None, or offset 0 and lift -200 = exactly v0.4.12."""
        np = self.np
        self.frames_in += 1
        mono = block.mean(axis=1) if block.ndim == 2 else block
        e = float(np.sqrt(np.mean(mono.astype(np.float64) ** 2) + 1e-20))
        db = 20 * math.log10(e + 1e-12)
        self.last_db = db
        hold, lift, frozen, expect = False, -200.0, False, None
        if gate is not None:
            db = max(db + gate[0], -200.0)
            hold = bool(gate[1])
            frozen = gate[0] <= GATE_CALIBRATING_DB
            expect = gate[3] if len(gate) > 3 else None
            lift = gate[2] if len(gate) > 2 else -200.0
        self.last_eff_db = db
        if e > 1e-7:
            self.digital_silence = False
        if self.state == "CALIBRATING":
            self.calib_frames += 1
            if db > self.CALIB_MIN_DB:              # v0.4.11: not digital silence
                self.calib.append(db)
            self._pre_push(block, db)
            if len(self.calib) >= self.calib_n or \
                    self.calib_frames * self.hop_s >= self.CALIB_TIMEOUT_S:
                fl = float(np.percentile(self.calib, 30)) if self.calib else -80.0
                self.floor = max(fl, self.FLOOR_MIN_DB)
                if self.calib:
                    lo = float(np.percentile(self.calib, 10))    # where the floor will settle
                    self._room_first([v - lo for v in self.calib])
                self.state = "LISTENING"
            return None
        if self.state == "LISTENING":
            self.pending_frames += 1
            on, _ = self.thresholds()
            on = max(on, lift)
            if db > on:
                self.above += 1
                self._pre_push(block, db)
                if self.above >= self.on_frames:
                    start, rise = self._entry_start()
                    self._room_first(list(self.room_stage)[:-int(0.5 / self.hop_s)])
                    self.room_stage.clear()
                    self.buf, self.buf_db = self.pre[start:], self.pre_db[start:]
                    self.pre, self.pre_db = [], []
                    self.start_active = rise - start
                    self.last_active = len(self.buf) - 1
                    self.silent_run = 0
                    self.peak_db = max(self.buf_db)
                    self.quiet_above = 0
                    if self.start_active > self.pre_n + self.on_frames:
                        self.gradual_entries += 1
                    self.continued = self.pending_cont and \
                        self.pending_frames * self.hop_s <= 0.5
                    self.pending_cont = False
                    self.state = "PHRASE"
                    return "onset"
            else:
                self.above = 0
                self._floor_update(db, hold, frozen, expect)
                if not hold and not frozen and db > self.CALIB_MIN_DB:
                    self._room_learn(db)
                self._pre_push(block, db)
            return None
        if self.state == "PHRASE":
            self.buf.append(block)
            self.buf_db.append(db)
            on, off = self.thresholds()
            on, off = max(on, lift), max(off, lift - 3.0)
            # v0.5.0: the player's breath and key noise between two gestures
            # may stand above the room; next to loud playing they are a pause
            rel = self.peak_db - self.BELOW_PLAYING_DB
            if rel > off:
                on, off = max(on, rel + self.ROOM_HYST_DB), rel
            # v0.4.21: after a pause the phrase goes on with a frame above the
            # START threshold or on_frames in a row above the end threshold -
            # a stray frame of noise no longer restarts the silence
            self.rise_run = self.rise_run + 1 if db > off else 0
            if db > off and (self.silent_run == 0 or db > on or self.rise_run >= self.on_frames):
                self.last_active = len(self.buf) - 1
                self.silent_run = 0
                self.peak_db = max(self.peak_db, db)
            else:
                self.silent_run += 1
            active_len = (self.last_active - self.start_active + 1) * self.hop_s
            total_len = (len(self.buf) - self.start_active) * self.hop_s
            if len(self.buf) % 10 == 0 and self.room_seen < self.ROOM_MIN_FRAMES:
                # v0.4.21: the room is hardly known yet, and 1.5 s stayed below
                # the START threshold: that is the room, not the phrase
                w = int(self.RELEASE_S / self.hop_s)
                if len(self.buf) - self.start_active > w and self.silent_run < w // 3:
                    win = np.array(self.buf_db[-w:])
                    if np.percentile(win, 95) < on and win.max() < on + 3.0 and \
                            self.peak_db > on + 10.0:
                        self._room_first(list(win - self.floor))
            if len(self.buf) % 10 == 0 and self.silent_run * self.hop_s < self.end_silence:
                rel = self._release_check()
                if rel:
                    return rel
            if self.silent_run * self.hop_s >= self.end_silence:
                if active_len < self.min_phrase:
                    self.last_discard = "short"
                    self.false_triggers += 1
                    self.state = "LISTENING"
                    self.pre, self.pre_db = self.buf[-self.pre_n:], self.buf_db[-self.pre_n:]
                    self.buf, self.buf_db = [], []
                    self.above = 0
                    return "discarded"
                self.ended_by = "silence"
                self.state = "DONE"
                return "end"
            if total_len >= self.max_phrase:
                cut = self._quiet_cut()
                lv = np.array(self.buf_db[self.start_active:])
                p5, p50, p95 = np.percentile(lv, [5, 50, 95])
                flat = p95 - p5 < self.STEADY_DB
                if flat and self._noise_like() and \
                        not self._spectrum_moves(self.start_active, len(self.buf)):
                    # steady NOISE background (a fan): learn it, carry nothing;
                    # v0.4.11: a held tone is never turned into background
                    self._learn_background(float(p50) - 1.0)
                    self.carry = None
                    self.ended_by = "max_duration_steady"
                    self.steady_learned += 1
                else:
                    self.carry = (self.buf[cut:], self.buf_db[cut:]) if cut < len(self.buf) else None
                    self.ended_by = "max_duration"
                self.next_continued = flat
                self.cut_end = cut
                self.last_active = cut - 1
                self.state = "DONE"
                return "end"
        return None

    def phrase_end_index(self, tail_s=0.15):
        """v0.4.10: where the phrase audio ends in buf (the quiet cut of a
        max_phrase phrase, else the last active frame + tail_s)."""
        if self.cut_end is not None:
            return self.cut_end
        tail = int(round(tail_s / self.hop_s))
        return min(len(self.buf), self.last_active + 1 + tail)

    def phrase_audio(self, tail_s=0.15):
        np = self.np
        return np.concatenate(self.buf[:self.phrase_end_index(tail_s)], axis=0)

    def silence_frames_after_last_active(self):
        return len(self.buf) - 1 - self.last_active


# ============================================================
# reports
# ============================================================
REPORT_KEYS = [
    ("duration", "s"), ("active_ratio", ""), ("hnr_db", "dB"), ("periodicity", ""),
    ("voiced_ratio", ""), ("f0_median", "Hz"), ("f0_std_st", "st"),
    ("pitch_range_st", "st"), ("pitch_slope_st_s", "st/s"), ("pitch_net_change_st", "st"),
    ("pitch_monotonicity", ""), ("pitch_continuity", ""), ("pitch_breaks_per_s", "/s"),
    ("centroid_mean", "Hz"), ("centroid_cv", ""), ("flatness", ""), ("flux_mean", ""),
    ("flux_cv", ""), ("spectral_variability", ""), ("spectral_abruptness", ""),
    ("env_dyn_range_db", "dB"), ("env_peaks", ""), ("env_peak_rate", "/s"),
    ("env_complexity", "dB/fr"), ("energy_slope_db_s", "dB/s"),
    ("onsets_n", ""), ("onset_rate", "/s"), ("ioi_median", "s"), ("ioi_cv", ""),
    ("density_cv", ""), ("density_trend", ""), ("transient_strength_db", "dB"),
    ("impulsive", ""), ("perc_char", ""), ("silence_ratio", ""), ("silent_gaps_n", ""),
    ("mds_segments", ""), ("mds_timbre_spread", ""), ("groove_events", ""),
    ("groove_types", ""), ("markov_grains_80ms", ""),
]


def morphology_line(F):
    e = "rising" if F["energy_slope_db_s"] > 2 else "falling" if F["energy_slope_db_s"] < -2 else "level"
    d = ("accelerating" if F["density_trend"] > 0.3 else
         "decelerating" if F["density_trend"] < -0.3 else "steady")
    p = ("rising" if F["pitch_net_change_st"] > 2 else
         "falling" if F["pitch_net_change_st"] < -2 else "stable") if F["voiced_frames"] >= 20 else "unpitched"
    s = "abrupt" if F["spectral_abruptness"] > 4 else "gradual"
    return "energy %s | density %s | pitch %s | spectral change %s" % (e, d, p, s)


def build_report(F, info, P, header=""):
    L = []
    if header:
        L.append(header)
    L.append("-- Features --")
    row = []
    for k, u in REPORT_KEYS:
        v = F.get(k)
        s = ("%d" % v) if isinstance(v, int) else fnum(v, 3)
        row.append("%s %s%s" % (k, s, (" " + u) if u else ""))
        if len(row) == 3:
            L.append("  " + "   ".join(row))
            row = []
    if row:
        L.append("  " + "   ".join(row))
    L.append("  morphology: " + morphology_line(F))
    L.append("-- Scores (threshold) / eligibility --")
    for k in TRANSFORM_IDS:
        ok, why = info["elig"][k]
        comp = " ".join("%s=%.2f" % (a, b) for a, b in info["components"][k].items())
        L.append("  %-11s %.3f (%.2f)  %s" % (k, info["scores"][k], CONFIDENCE_THRESHOLD[k],
                                              "eligible" if ok else "REJECTED: " + why))
        L.append("      " + comp)
    for n in info["notes"]:
        L.append("  safeguard: " + n)
    below = [k for k in TRANSFORM_IDS if info["elig"][k][0] and k not in info["ranking"]]
    if not (info["mode"] == "manual" and info["selected"] == "passthrough"):
        for k in below:
            L.append("  rejected %s: score below confidence threshold" % k)
    L.append("-- Decision --")
    L.append("  mode %s -> %s" % (info["mode"], info["selected"]))
    if info["selected"] == "passthrough":
        L.append("  Direct Echo: explicit untransformed playback" if info["mode"] == "manual"
                 else "  no candidate reached its threshold: the phrase is returned untransformed")
    if "ambiguous" in info:
        L.append("  AMBIGUOUS: " + info["ambiguous"])
    if "warning" in info:
        L.append("  WARNING: " + info["warning"])
    if info["selected"] in P:
        L.append("  params: " + " ".join("%s=%s" % kv for kv in P[info["selected"]].items()))
    return "\n".join(L) + "\n"


def decision_pairs(F, info, P, extra):
    pairs = list(extra)
    pairs += [("mode", info["mode"]), ("selected", info["selected"]),
              ("selected_score", fnum(info["scores"].get(info["selected"], 0.0), 4)),
              ("ranking", ",".join(info["ranking"]))]
    if "ambiguous" in info:
        pairs.append(("ambiguous", info["ambiguous"]))
    if "warning" in info:
        pairs.append(("warning", info["warning"]))
    for k in TRANSFORM_IDS:
        pairs.append(("score_" + k, fnum(info["scores"][k], 4)))
        pairs.append(("eligible_" + k, 1 if info["elig"][k][0] else 0))
        pairs.append(("reason_" + k, info["elig"][k][1]))
        for name, v in P[k].items():
            pairs.append(("p_%s_%s" % (k, name), v))
    pairs.append(("morphology", morphology_line(F)))
    return pairs


def analyse_and_write(audio, sr, args, extra, t_end_epoch=None, detect_delay=None, noise_db=None):
    t0 = time.perf_counter()
    F = extract_features(audio, sr, noise_db)
    t1 = time.perf_counter()
    forced = None if args.force in ("", "auto") else args.force
    info = decide(F, forced)
    nch = 1 if audio.ndim == 1 else audio.shape[1]
    seed = audio_seed(audio)
    P = params_all(F, audio, sr, nch, seed)
    t2 = time.perf_counter()
    rep = build_report(F, info, P, "Cycle %s - %s, %.2f s, %d Hz, %d ch" %
                       (args.cycle, extra[0][1] if extra else "", F["duration"], sr, nch))
    rep += "-- Timing --\n  features %.3f s   selection %.3f s\n" % (t1 - t0, t2 - t1)
    if detect_delay is not None:
        rep += "  phrase-end detection delay %.3f s\n" % detect_delay
    sess = args.session
    rep_path = os.path.join(sess, "report_%03d.txt" % int(args.cycle))
    write_text_atomic(rep_path, rep)
    pairs = [("status", "ok"), ("message", "ok")] + list(extra) + [
        ("duration", fnum(F["duration"], 4)), ("sr", sr), ("channels", nch),
        ("seed", seed), ("report", rep_path),
        ("t_features", fnum(t1 - t0, 4)), ("t_select", fnum(t2 - t1, 4)),
    ]
    if t_end_epoch is not None:
        pairs.append(("t_phrase_end_epoch", "%.4f" % t_end_epoch))
    if detect_delay is not None:
        pairs.append(("t_detect_delay", fnum(detect_delay, 4)))
    pairs = decision_pairs(F, info, P, pairs)
    pairs.append(("t_written_epoch", "%.4f" % time.time()))
    pairs.append(("t_py_runtime", fnum(time.perf_counter() - T_PROCESS_START, 4)))
    write_kv_atomic(decision_path(args), pairs)
    return F, info, P


def decision_path(args):
    return os.path.join(args.session, "decision_%03d.txt" % int(args.cycle))


def write_status(args, status, message, extra=()):
    pairs = [("status", status), ("message", message)] + list(extra)
    pairs.append(("t_py_runtime", fnum(time.perf_counter() - T_PROCESS_START, 4)))
    write_kv_atomic(decision_path(args), pairs)


# ============================================================
# commands
# ============================================================
def cmd_probe(args):
    found, missing = [], []
    mods = ["numpy", "scipy", "soundfile"] + (["sounddevice"] if args.live else [])
    for m in mods:
        try:
            __import__(m)
            found.append(m)
        except Exception as ex:                          # noqa: BLE001
            missing.append("%s (%s)" % (m, str(ex).split("\n")[0][:80]))
    pairs = [("status", "ok" if not missing else "missing"),
             ("python", sys.executable), ("version", sys.version.split()[0]),
             ("engine_version", VERSION),
             ("found", " ".join(found)), ("missing", "; ".join(missing))]
    write_kv_atomic(args.out, pairs)
    return 0


def cmd_devices(args):
    try:
        import sounddevice as sd
        lines, olines = [], []
        dflt = sd.default.device if sd.default.device else (None, None)
        default_in, default_out = dflt[0], dflt[1]
        for i, d in enumerate(sd.query_devices()):
            if d["max_input_channels"] > 0:
                lines.append("%s%3d  %-40s in:%d  %d Hz" % (
                    "*" if i == default_in else " ", i, d["name"][:40],
                    d["max_input_channels"], int(d["default_samplerate"])))
            if d.get("max_output_channels", 0) > 0:
                olines.append("%s%3d  %-40s out:%d  %d Hz" % (
                    "*" if i == default_out else " ", i, d["name"][:40],
                    d["max_output_channels"], int(d["default_samplerate"])))
        text = "Audio input devices (* = default):\n" + "\n".join(lines) + "\n"
        text += "\nAudio output devices (* = default):\n" + "\n".join(olines) + "\n"
        text += ("\nEnter the index or part of the name in the Input_device / "
                 "Output_device fields, or 'default'.\n"
                 "Use headphones or a separate output so the answers do not reach "
                 "the microphone.\n")
        status = "ok"
    except Exception as ex:                              # noqa: BLE001
        text = "Could not query audio devices: %s\n" % ex
        status = "error"
    write_text_atomic(args.out, text)
    return 0 if status == "ok" else 1


def resolve_device(sd, spec, kind="input"):
    spec = (spec or "").strip()
    if spec == "" or spec.lower() in ("default", "none"):
        return None
    if spec.lstrip("-").isdigit():
        return int(spec)
    key = "max_input_channels" if kind == "input" else "max_output_channels"
    hits = [i for i, d in enumerate(sd.query_devices())
            if d.get(key, 0) > 0 and spec.lower() in d["name"].lower()]
    if not hits:
        raise RuntimeError("no %s device matches '%s' (run 'List audio devices')" % (kind, spec))
    return hits[0]


def cmd_listen(args):
    global MAX_RESPONSE_S
    MAX_RESPONSE_S = float(getattr(args, "max_response", MAX_RESPONSE_S))
    try:
        np = import_dsp()
        import soundfile as sf
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "missing Python package: %s" % ex)
        return 1
    try:
        import sounddevice as sd
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "sounddevice/PortAudio unavailable: %s" % ex)
        return 1
    import queue
    q = queue.Queue()
    det = PhraseDetector(int(args.sr), int(args.channels), args.sensitivity,
                         args.min_phrase, args.end_silence, args.max_phrase,
                         args.preroll)
    overflow = [0]

    def cb(indata, frames, tinfo, status):
        if status:
            overflow[0] += 1
        q.put((indata.copy(), time.time()))

    try:
        dev = resolve_device(sd, args.device)
        stream = sd.InputStream(samplerate=int(args.sr), channels=int(args.channels),
                                dtype="float32", blocksize=det.hop, device=dev,
                                callback=cb)
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "cannot open audio input: %s" % ex)
        return 1
    t_open = time.time()
    t_onset = None
    pending = np.zeros((0, int(args.channels)), dtype=np.float32)
    result = None
    t_end_epoch = None
    t_last_block = t_open
    try:
        with stream:
            while True:
                try:
                    block, tb = q.get(timeout=0.5)
                except queue.Empty:
                    if time.time() - t_open > 5 and det.frames_in == 0:
                        write_status(args, "error", "audio input delivers no data")
                        return 1
                    continue
                t_last_block = tb
                pending = np.concatenate([pending, block], axis=0)
                while len(pending) >= det.hop:
                    ev = det.feed(pending[:det.hop])
                    pending = pending[det.hop:]
                    if ev == "onset":
                        t_onset = tb
                    elif ev == "end":
                        result = det.phrase_audio()
                        t_end_epoch = tb - det.silence_frames_after_last_active() * det.hop_s
                        break
                if result is not None:
                    break
                waited = tb - t_open
                if det.state in ("CALIBRATING", "LISTENING") and waited > args.timeout:
                    if det.digital_silence:
                        write_status(args, "silent_input",
                                     "input was digital silence for %.0f s - check the "
                                     "microphone permission / device" % waited)
                    else:
                        write_status(args, "timeout",
                                     "no phrase within %.0f s (noise floor %.1f dBFS, "
                                     "false triggers %d)" % (waited, det.floor or -200,
                                                             det.false_triggers))
                    return 0
    except KeyboardInterrupt:
        write_status(args, "error", "capture interrupted by the user")
        return 1
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "capture failed: %s" % ex)
        return 1
    t_final = time.time()
    detect_delay = t_final - t_end_epoch
    wav = os.path.join(args.session, "q_%03d.wav" % int(args.cycle))
    audio = result if int(args.channels) > 1 else result[:, 0]
    sf.write(wav, audio, int(args.sr), subtype="FLOAT")
    extra = [("source", "live microphone"), ("wav", wav),
             ("ended_by", det.ended_by), ("false_triggers", det.false_triggers),
             ("noise_floor_dbfs", fnum(det.floor, 1)),
             ("onset_threshold_dbfs", fnum(det.thresholds()[0], 1)),
             ("input_overflows", overflow[0])]
    try:
        analyse_and_write(audio.astype(np.float64), int(args.sr), args, extra,
                          t_end_epoch, detect_delay, det.noise_ref())
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "analysis failed: %s" % ex, [("wav", wav)])
        return 1
    return 0


def cmd_analyze(args):
    global MAX_RESPONSE_S
    MAX_RESPONSE_S = float(getattr(args, "max_response", MAX_RESPONSE_S))
    try:
        np = import_dsp()
        import soundfile as sf
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "missing Python package: %s" % ex)
        return 1
    try:
        audio, sr = sf.read(args.input, dtype="float64", always_2d=False)
    except Exception as ex:                              # noqa: BLE001
        write_status(args, "error", "cannot read %s: %s" % (args.input, ex))
        return 1
    if audio.ndim == 2 and audio.shape[1] == 1:
        audio = audio[:, 0]
    dur = len(audio) / sr
    if dur < 0.25:
        write_status(args, "error", "phrase too short (%.3f s < 0.25 s)" % dur)
        return 1
    if float(np.max(np.abs(audio))) < 1e-6:
        write_status(args, "silent_input", "the selected Sound is silent")
        return 0
    try:
        analyse_and_write(audio, int(sr), args, [("source", "selected Sound"),
                                                 ("wav", args.input)])
    except Exception as ex:                              # noqa: BLE001
        import traceback
        write_status(args, "error", "analysis failed: %s | %s" %
                     (ex, traceback.format_exc().replace("\n", " | ")[-400:]))
        return 1
    return 0


def safe_session_dir(path):
    base = os.path.basename(os.path.normpath(path))
    return base.startswith(SESSION_PREFIX) and os.path.isdir(path)


def cmd_cleanup(args):
    """The ONLY way a session folder is removed after a normal run.
    v0.3.1: the folder is deleted only after the engine of THIS session
    (pid + start time from launch.txt) has really exited.  If it is still
    running after --wait seconds, NOTHING is deleted: the result is
    INCOMPLETE and a cleanup.pending marker asks the engine to remove the
    folder itself when it exits.  Exit code: 0 = folder gone, 1 = not
    removed, 2 = refused (not a session folder).  With --report one result
    line is printed and the exit code is always 0 (Praat reads the line with
    runSubprocess$, which would stop the script on a non-zero code)."""
    sess = args.session
    say = print if args.report else (lambda *a, **k: None)

    def done(rc, line):
        say(line)
        sys.stdout.flush()
        return 0 if args.report else rc
    if not os.path.exists(sess):
        return done(0, "CLEANUP OK files=0")
    if not safe_session_dir(sess):
        return done(2, "CLEANUP INCOMPLETE: refused (not a session folder): %s" % sess)
    info = read_kv(os.path.join(sess, "launch.txt"))
    t0 = time.time()
    while owner_alive(info) and time.time() - t0 < args.wait:
        time.sleep(0.1)
    if owner_alive(info):
        try:
            write_text_atomic(os.path.join(sess, "cleanup.pending"), "remove on exit\n")
        except OSError:
            pass
        t1 = time.time()                 # the engine may be exiting right now
        while owner_alive(info) and time.time() - t1 < 3.0:
            time.sleep(0.1)
        if owner_alive(info):
            return done(1, "CLEANUP INCOMPLETE: engine still running (pid %s) - nothing deleted; "
                           "it removes %s when it exits" % (info.get("pid"), sess))
    n = sum(len(f) for _, _, f in os.walk(sess))
    left = remove_tree(sess)
    if left:
        return done(1, "CLEANUP INCOMPLETE: %s" % "; ".join(left[:8]))
    return done(0, "CLEANUP OK files=%d" % n)


def read_kv(path):
    out = {}
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if "=" in line:
                    k, v = line.rstrip("\r\n").split("=", 1)
                    out[k] = v
    except OSError:
        pass
    return out


def session_activity(path):
    newest = 0.0
    for dirpath, _, names in os.walk(path):
        for n in names:
            try:
                newest = max(newest, os.path.getmtime(os.path.join(dirpath, n)))
            except OSError:
                pass
    try:
        newest = max(newest, os.path.getmtime(path))
    except OSError:
        pass
    return newest


STALE_ENGINE_S = 600        # dead engine + no activity for 10 min -> abandoned
STALE_NO_ENGINE_S = 12 * 3600   # session without an engine record (turn-taking,
                                # selected Sounds, device list) -> 12 h


def cmd_cleanup_stale(args):
    """Crash recovery at launch: remove ABANDONED sessions only.
    v0.3.1: a session whose engine (pid + start time) is alive is NEVER
    removed, however long it has been quiet.  A session is abandoned when
    its engine is gone (or a reused PID) and nothing in it changed for
    10 min; a session without an engine record after 12 h.  Orphan probe
    files go after 2 min.  Exit code 1 if an abandoned session could not be
    removed completely (0 with --report, which prints a summary line)."""
    now = time.time()
    removed, kept, failed = 0, 0, 0
    try:
        names = os.listdir(args.base)
    except OSError:
        names = []
    for name in names:
        p = os.path.join(args.base, name)
        try:
            if name.startswith(SESSION_PREFIX + "probe_") and os.path.isfile(p):
                if now - os.path.getmtime(p) > 120:
                    os.remove(p)
                    removed += 1
                continue
            if not (name.startswith(SESSION_PREFIX) and os.path.isdir(p)):
                continue
            info = read_kv(os.path.join(p, "launch.txt"))
            if info.get("pid"):
                if owner_alive(info):
                    kept += 1                       # active: never touched
                    continue
                limit = STALE_ENGINE_S
            else:
                limit = STALE_NO_ENGINE_S
            if now - session_activity(p) < limit:
                kept += 1
                continue
            if remove_tree(p, 8, 0.25):
                failed += 1
            else:
                removed += 1
        except OSError:
            failed += 1
    if args.report:
        print("STALE removed=%d kept=%d failed=%d" % (removed, kept, failed))
        return 0
    return 1 if failed else 0


# ============================================================
# self-test: six synthetic gestures + phrase-detector stream test
# ============================================================
def synth_cases(sr=44100):
    import numpy as np
    rng = np.random.default_rng(7)
    def harm(f, n=8, roll=0.7):
        return sum((roll ** k) * np.sin(2 * np.pi * (k + 1) * f) for k in range(n))
    cases = {}
    # 1 stable harmonic tone with gentle vibrato
    d = 3.0
    t = np.arange(int(d * sr)) / sr
    ph = np.cumsum(220 * (1 + 0.004 * np.sin(2 * np.pi * 5 * t))) / sr
    env = np.minimum(1, t / 0.15) * np.minimum(1, (d - t) / 0.3)
    cases["paulstretch"] = 0.3 * env * harm(ph) / 2.5
    # 2 broadband noise with a slowly wandering band (timbral variation)
    import scipy.signal as ss
    n = rng.standard_normal(int(d * sr))
    out = np.zeros_like(n)
    blk = int(0.25 * sr)
    for i in range(0, len(n), blk):
        fc = 500 + 5000 * rng.random()
        b, a = ss.butter(2, [fc / (sr / 2) * 0.5, min(0.95, fc / (sr / 2) * 2.5)], "band")
        out[i:i + blk] = ss.lfilter(b, a, n[i:i + blk])
    out = 0.6 * out + 0.4 * n
    cases["markov"] = 0.25 * out / np.max(np.abs(out)) * np.minimum(1, t / 0.1) * np.minimum(1, (d - t) / 0.2)
    # 3 tonal plucks, different pitches and timbres, separated by silence
    x = np.zeros(int(3.6 * sr))
    pos = 0.05
    for i, (f, roll) in enumerate([(196, 0.5), (523, 0.8), (330, 0.3), (784, 0.7),
                                   (262, 0.9), (440, 0.4)]):
        L = int(0.32 * sr)
        tt = np.arange(L) / sr
        note = harm(f * tt, 10, roll) * np.exp(-tt * 9) * np.minimum(1, tt / 0.004)
        a = int(pos * sr)
        x[a:a + L] += 0.35 * note / np.max(np.abs(note))
        pos += 0.58
    cases["mds"] = x
    # 4 continuous glissando 200 -> 650 Hz
    d = 3.0
    t = np.arange(int(d * sr)) / sr
    f = 200 * (650 / 200) ** (t / d)
    ph = np.cumsum(f) / sr
    cases["spiral"] = 0.3 * np.minimum(1, t / 0.1) * np.minimum(1, (d - t) / 0.2) * harm(ph, 6, 0.6) / 2.2
    # 5 inharmonic sustained cluster with irregular swells: the envelope
    # controls the BETWEEN-channel speed spread, not time-varying speed.
    d = 4.0
    t = np.arange(int(d * sr)) / sr
    parts = [173 * r for r in (1.0, 1.618, 2.414, 3.303, 4.732, 6.171)]
    tone = sum(np.sin(2 * np.pi * p * t + k) / (k + 1) for k, p in enumerate(parts))
    sw = np.zeros_like(t)
    for c, w, a in [(0.3, 0.15, 1.0), (0.9, 0.1, 0.5), (1.4, 0.25, 0.9), (2.1, 0.08, 0.6),
                    (2.6, 0.2, 1.0), (3.2, 0.12, 0.4), (3.6, 0.15, 0.8)]:
        sw += a * np.exp(-0.5 * ((t - c) / w) ** 2)
    cases["speeddev"] = 0.3 * tone / np.max(np.abs(tone)) * (0.03 + sw / sw.max())
    # 6 drum-like sequence, accelerating
    d = 4.0
    x = np.zeros(int(d * sr))
    times = list(np.cumsum([0.05] + [0.5] * 3 + [0.3] * 4 + [0.18] * 7 + [0.12] * 6))
    kinds = ["k", "h", "s", "h", "k", "h", "s", "h", "k", "h", "s", "h", "k", "h", "s",
             "h", "k", "h", "s", "h", "k", "s"]
    for tm, kd in zip(times, kinds):
        if tm > d - 0.2:
            break
        L = int(0.2 * sr)
        tt = np.arange(L) / sr
        if kd == "k":
            s = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-tt * 25) + 45) / sr) * np.exp(-tt * 18)
        elif kd == "s":
            nn = rng.standard_normal(L)
            b, a = ss.butter(2, [800 / (sr / 2), 3500 / (sr / 2)], "band")
            s = 0.7 * ss.lfilter(b, a, nn) * np.exp(-tt * 22) + 0.4 * np.sin(2 * np.pi * 190 * tt) * np.exp(-tt * 30)
        else:
            nn = rng.standard_normal(L)
            b, a = ss.butter(4, 6000 / (sr / 2), "high")
            s = ss.lfilter(b, a, nn) * np.exp(-tt * 60)
        s = s / np.max(np.abs(s))
        a0 = int(tm * sr)
        x[a0:a0 + L] += 0.4 * s[:max(0, min(L, len(x) - a0))]
    cases["groove"] = x
    return cases


def detector_stream_test(sr=44100):
    """Feed the PhraseDetector a synthetic stream: room noise, a click
    (false trigger), a phrase with an internal 0.3 s pause, then silence."""
    import numpy as np
    rng = np.random.default_rng(3)
    hop = int(0.01 * sr)
    noise = lambda s: 0.002 * rng.standard_normal(int(s * sr))
    t = np.arange(int(1.2 * sr)) / sr
    tone = 0.2 * np.sin(2 * np.pi * 330 * t)
    burst = 0.15 * rng.standard_normal(int(0.15 * sr))   # 150 ms knock: onset, too short
    click = np.zeros(int(0.05 * sr))
    click[:int(0.01 * sr)] = 0.3                         # 10 ms click: never an onset
    stream = np.concatenate([noise(1.0), click + noise(0.05), noise(0.8),
                             burst + noise(0.15), noise(1.0),
                             tone[:int(0.8 * sr)] + noise(0.8), noise(0.3),
                             tone[:int(0.7 * sr)] + noise(0.7), noise(1.5)])
    det = PhraseDetector(sr, 1, 9.0, 0.5, 0.6, 12.0, 0.25)
    events = []
    for i in range(0, len(stream) - hop, hop):
        ev = det.feed(stream[i:i + hop])
        if ev:
            events.append((ev, round(i / sr, 2)))
        if ev == "end":
            break
    ph = det.phrase_audio()
    # expected: click ignored, knock = onset + discarded, phrase with its
    # internal 0.3 s pause kept whole (0.25 pre-roll + 1.8 s + 0.15 tail)
    ok = ([e[0] for e in events] == ["onset", "discarded", "onset", "end"]
          and det.false_triggers == 1 and 2.0 < len(ph) / sr < 2.4)
    return ok, events, len(ph) / sr, det


def cmd_self_test(args):
    np = import_dsp()
    import soundfile as sf
    sr = 44100
    cases = synth_cases(sr)
    failures = 0
    print("=" * 72)
    print("AudioTools Call & Response %s - self-test (synthetic, in memory)" % VERSION)
    print("=" * 72)

    class A:
        force = "auto"
    for expected, audio in cases.items():
        t0 = time.perf_counter()
        F = extract_features(audio, sr)
        t1 = time.perf_counter()
        info = decide(F)
        P = params_all(F, audio, sr, 1, audio_seed(audio))
        t2 = time.perf_counter()
        got = info["selected"]
        status = "OK " if got == expected else "FAIL"
        if got != expected:
            failures += 1
        print("\n[%s] case '%s' -> selected '%s'   (features %.2f s, select %.3f s)" %
              (status, expected, got, t1 - t0, t2 - t1))
        print(build_report(F, info, P).rstrip())
        if args.write_dir:
            os.makedirs(args.write_dir, exist_ok=True)
            sf.write(os.path.join(args.write_dir, "selftest_%s.wav" % expected),
                     audio.astype(np.float32), sr, subtype="FLOAT")
    ok, events, plen, det = detector_stream_test(sr)
    print("\n[%s] phrase detector stream test: events %s, phrase %.2f s, floor %.1f dBFS" %
          ("OK " if ok else "FAIL", events, plen, det.floor))
    if not ok:
        failures += 1
    print("\n" + "-" * 72 + "\nv0.2.0 continuous-engine unit tests (no audio hardware)")
    for name, fn in V020_TESTS:
        try:
            ok, detail = fn(sr)
        except Exception as ex:                              # noqa: BLE001
            ok, detail = False, "exception: %s" % ex
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.3.0 sonic-memory unit tests (in RAM; temporary test folders removed)")
    for name, fn in V030_TESTS:
        try:
            ok, detail = fn(sr)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-300:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.0 polyphonic spatial playback tests (offline mixer, no device)")
    for name, fn in V040_TESTS:
        try:
            ok, detail = fn(sr)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-400:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.1 corpus-only recall + adaptive level tests")
    for name, fn in V041_TESTS:
        try:
            ok, detail = fn(sr)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-400:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.13 adaptive envelope gate tests (real engine chain on a simulated "
          "clock;\n  SIMULATED rooms - preliminary, not a validation of a live performance)")
    for name, fn in V0413_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.14 automatic calibration tests (real engine chain, simulated clock;\n"
          "  SIMULATED rooms - preliminary, not a validation of a live performance)")
    del AC_TABLE[:]
    for name, fn in V0414_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.5.1 corpus-only partner tests")
    for name, fn in V0510_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.5.0 tests of the choice")
    for name, fn in V0500_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.22 Spiral test")
    for name, fn in V0422_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.21 room and memory tests")
    for name, fn in V0421_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.20 listening tests (through the phrase detector)")
    for name, fn in V0420_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\n" + "-" * 72 + "\nv0.4.19 stability tests (real engine chain, asynchronous callbacks; "
          "SIMULATED)")
    for name, fn in V0419_TESTS:
        try:
            t0 = time.perf_counter()
            ok, detail = fn(sr)
            detail += "  [%.1f s]" % (time.perf_counter() - t0)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            ok, detail = False, "exception: %s %s" % (ex, traceback.format_exc()[-600:])
        print("[%s] %s: %s" % ("OK " if ok else "FAIL", name, detail))
        if not ok:
            failures += 1
    print("\nComparison with v0.4.13 under identical simulated conditions (gestures detected\n"
          "anywhere in an accepted phrase; missed = between answers + over answers):")
    print(_ac_table())
    print("\n%d failure(s)" % failures)
    return 1 if failures else 0


# ---------------- v0.2.0 unit tests ----------------
def _t_queue(sr):
    dropped = []
    class J:
        def __init__(self, i):
            self.tag, self.selected = "%04d" % i, "x"
    q = BoundedJobQueue("t", 3, "drop_oldest", lambda j, why: dropped.append(j.tag))
    for i in range(1, 6):
        q.put(J(i))
    order = [q.get(0).tag for _ in range(3)]
    ok1 = order == ["0003", "0004", "0005"] and dropped == ["0001", "0002"]
    dropped2 = []
    q2 = BoundedJobQueue("t", 2, "drop_newest", lambda j, why: dropped2.append(j.tag))
    for i in range(1, 5):
        q2.put(J(i))
    order2 = [q2.get(0).tag for _ in range(2)]
    ok2 = order2 == ["0001", "0002"] and dropped2 == ["0003", "0004"] and q2.get(0) is None
    return ok1 and ok2, ("drop_oldest kept %s dropped %s | drop_newest kept %s dropped %s"
                         % (order, dropped, order2, dropped2))


def _t_leak(sr):
    import numpy as np
    rng = np.random.default_rng(5)
    n = int(1.5 * sr)
    t = np.arange(n) / sr
    out = 0.3 * np.sin(2 * np.pi * 220 * t * (1 + 0.3 * t)) * (1 + 0.5 * rng.standard_normal(n))
    lag = int(0.035 * sr)
    L = int(1.0 * sr)
    mx = int(LEAK_MAX_LAG_S * sr)
    x = out[-(L + mx):]
    y_leak = 0.2 * out[-L - lag:-lag] + 0.002 * rng.standard_normal(L)       # -14 dB, 35 ms
    a, rho, lg = leak_fit(x, y_leak, mx)
    ok1 = abs(20 * math.log10(abs(a)) + 13.98) < 0.5 and abs(lg - lag) <= 1 and rho > 0.95
    player = 0.2 * np.sin(2 * np.pi * 330 * t[:L]) * np.exp(-t[:L])
    a2, rho2, _ = leak_fit(x, player + 0.002 * rng.standard_normal(L), mx)
    ok2 = rho2 * rho2 < 0.1
    mix = 0.05 * out[-L - lag:-lag] + player                          # performer over leak
    a3, rho3, lg3 = leak_fit(x, mix, mx)
    ok3 = rho3 * rho3 < LEAK_DISCARD_RHO2                             # performer kept
    return ok1 and ok2 and ok3, (
        "pure leak %.2f dB @ %.1f ms rho %.3f | independent player rho^2 %.3f | "
        "player over leak rho^2 %.2f (kept, < %.2f)" % (
            20 * math.log10(abs(a)), 1000 * lg / sr, rho, rho2 * rho2, rho3 * rho3,
            LEAK_DISCARD_RHO2))


def _t_ring(sr):
    import numpy as np
    r = Ring(sr, 2.0)
    blk = int(0.01 * sr)
    t0 = 1000.0
    for i in range(300):                    # 3 s of a ramp, ring keeps 2 s
        v = (np.arange(blk) + i * blk).astype(np.float32)
        r.append(v, t0 + (i + 1) * 0.01)
    seg = r.segment(t0 + 2.0, 0.5)          # samples [1.5 s, 2.0 s)
    exp = np.arange(int(1.5 * sr), int(2.0 * sr)).astype(np.float32)
    old = r.segment(t0 + 0.5, 0.2)          # older than history -> zeros
    return bool(np.array_equal(seg, exp) and not old.any()), "aligned segment, expired history = zeros"


def _t_rearm(sr):
    """Three phrases back to back in ONE stream: v0.2.0 continuous detection
    must find all three without recalibrating."""
    import numpy as np
    rng = np.random.default_rng(9)
    hop = int(0.01 * sr)
    nz_ = lambda s: 0.002 * rng.standard_normal(int(s * sr))
    def tone(f, s):
        tt = np.arange(int(s * sr)) / sr
        return 0.2 * np.sin(2 * np.pi * f * tt)
    stream = np.concatenate([nz_(1.0), tone(220, 1.0) + nz_(1.0), nz_(0.8),
                             tone(330, 0.7) + nz_(0.7), nz_(0.9), tone(440, 1.2) + nz_(1.2), nz_(1.0)])
    det = PhraseDetector(sr, 1, 9.0, 0.5, 0.6, 12.0, 0.25)
    lens = []
    for i in range(0, len(stream) - hop, hop):
        if det.feed(stream[i:i + hop]) == "end":
            lens.append(round(len(det.phrase_audio()) / sr, 2))
            det.rearm()
    ok = len(lens) == 3 and abs(lens[0] - 1.4) < 0.1 and abs(lens[1] - 1.1) < 0.1 and abs(lens[2] - 1.6) < 0.1
    return ok, "phrase lengths %s s (tone + 0.25 pre-roll + 0.15 tail)" % lens


def _t_guard(sr):
    """Leakage hook: lifts thresholds only while the hook reports a level;
    None restores the exact v0.1.3 thresholds."""
    det = PhraseDetector(sr, 1)
    det.floor = -60.0
    base = det.thresholds()
    det.leak_level = lambda: -30.0
    lifted = det.thresholds()
    det.leak_level = lambda: None
    back = det.thresholds()
    ok = base == (-51.0, -55.0) and lifted == (-24.0, -27.0) and back == base
    return ok, "v0.1.3 %s | playing with leak at -30 dBFS %s | idle %s" % (base, lifted, back)


def _t_path(sr):
    """PHAT path validation: real leakage under a performer is found at the
    right delay; a same-pitch performer against a phase-randomised
    (Paulstretch-like) answer with NO leakage is not a path."""
    import numpy as np
    rng = np.random.default_rng(3)
    L, mx = int(1.0 * sr), int(LEAK_MAX_LAG_S * sr)
    n = L + mx
    t = np.arange(n) / sr
    def harm(f, ph):
        return sum((0.7 ** i) * np.sin(2 * np.pi * (i + 1) * f * t + ph[i]) for i in range(8)) / 2.5
    perf = 0.3 * harm(220, np.zeros(8))
    base = harm(220, np.zeros(8)) + 0.01 * rng.standard_normal(n)
    X = np.fft.rfft(base)
    ans = 0.3 * np.fft.irfft(np.abs(X) * np.exp(1j * rng.uniform(0, 2 * np.pi, len(X))), n)
    lag = int(0.04 * sr)
    nz_ = 0.002 * rng.standard_normal(n)
    r0 = leak_path(ans, (perf + nz_)[-L:], mx, sr)
    res1 = []
    for trial in range(6):              # same pitch, random answer phases, both noisy
        same = 0.3 * harm(220, rng.uniform(0, 2 * np.pi, 8)) + 0.002 * rng.standard_normal(n)
        res1.append(leak_path(same, (perf + nz_)[-L:], mx, sr))
    y = 0.1 * np.concatenate([np.zeros(lag), ans])[:n] + perf + nz_
    r2 = leak_path(ans, y[-L:], mx, sr)
    y3 = 0.1 * np.concatenate([np.zeros(lag), ans])[:n] + nz_
    r3 = leak_path(ans, y3[-L:], mx, sr)
    g3 = 20 * math.log10(abs(r3["a"]) + 1e-12)
    ok = (not r0["plausible"] and not any(r["plausible"] for r in res1) and r2["plausible"]
          and abs(r2["lag"] - lag) <= 1 and r3["plausible"] and abs(g3 + 20) < 0.5
          and abs(r3["rho"]) >= LEAK_GAIN_RHO and abs(r2["rho"]) < LEAK_GAIN_RHO)
    return ok, ("no leak: paul answer %s (z %.1f) | same pitch x6: %d path(s), max dominance %.2f"
                " | -20 dB leak under performer: path at %.1f ms, gain frozen (rho %.2f)"
                " | -20 dB leak alone: %.2f dB (rho %.2f)" % (
                    "path" if r0["plausible"] else "no path", r0["z"],
                    sum(r["plausible"] for r in res1), max(r["dom"] for r in res1),
                    1000 * r2["lag"] / sr, r2["rho"], g3, r3["rho"]))


V020_TESTS = [("bounded queues + overflow policies", _t_queue),
              ("leakage least-squares estimate", _t_leak),
              ("leakage path validation (PHAT)", _t_path),
              ("wall-clock ring alignment", _t_ring),
              ("continuous re-arming detector", _t_rearm),
              ("leakage guard thresholds", _t_guard)]


# ---------------- v0.3.0 sonic-memory unit tests ----------------
def _mem_cfg(**kw):
    c = {"enabled": True, "response_mode": "hybrid", "use_A": True, "use_B": True,
         "use_C": True, "sim_mode": "hybrid", "min_similarity": 0.3, "w_live": 40.0,
         "w_processed": 30.0, "w_preloaded": 30.0, "p_transform": 40.0, "p_recall": 30.0,
         "p_recall_transform": 30.0, "max_generation": 2, "max_live": 100,
         "max_processed": 100, "max_ram_min": 30.0, "max_item_s": 15.0, "candidates": 5,
         "evolving": False, "cooldown": 4, "same_family_exclusion": False,
         "c_max_items": 300, "c_max_files": 200, "c_max_per_file": 20, "c_min_item_s": 0.5}
    c.update(kw)
    return c


_MEM_CACHE = {}


def _mem_items(sr):
    """The six synthetic gestures analysed once (features + descriptor)."""
    if "items" not in _MEM_CACHE:
        out = {}
        for name, audio in synth_cases(sr).items():
            F, info, desc = analyse_item(audio, sr)
            out[name] = (audio, F, info, desc)
        _MEM_CACHE["items"] = out
    return _MEM_CACHE["items"]


def _mem_fill(sr, corpus="A", **kw):
    import numpy as np
    mem = SonicMemory(_mem_cfg(**kw), 1234)
    for name, (audio, F, info, desc) in _mem_items(sr).items():
        iid = mem.new_id(corpus)
        mem.add(CorpusItem(iid, corpus, audio.astype(np.float32)[:, None], sr, F, desc, info,
                           time.time(), {"root": iid, "parent": None, "method": None,
                                         "generation": 0, "source": name}))
    return mem


def _variant(audio, sr):
    """Same gesture, slightly different take: 30 ms later, -1.5 dB, a little noise."""
    import numpy as np
    rng = np.random.default_rng(3)
    a = np.concatenate([np.zeros(int(0.03 * sr)), audio])[:len(audio)] * 0.84
    return a + 0.002 * rng.standard_normal(len(a))


def _t_mem_insert(sr):
    mem = _mem_fill(sr)
    c = mem.counts()
    ok = c == {"A": 6, "B": 0, "C": 0} and all(it.desc is not None for it in mem.items["A"])
    return ok, "counts %s, RAM %.1f s" % (c, mem.ram_seconds())


def _t_mem_rank(sr):
    mem = _mem_fill(sr)
    hits = []
    for name, (audio, F, info, desc) in _mem_items(sr).items():
        Fq, iq, dq = analyse_item(_variant(audio, sr), sr)
        best = mem.similarity(dq, mem.items["A"], "hybrid")[0]
        hits.append((name, best[0].p["source"], round(best[1], 2)))
    ok = all(a == b for a, b, _ in hits)
    return ok, "variant -> nearest: " + ", ".join("%s->%s %.2f" % h for h in hits)


def _t_mem_nopitch(sr):
    import numpy as np
    mem = _mem_fill(sr)
    rng = np.random.default_rng(5)
    noise = 0.2 * rng.standard_normal(int(2.0 * sr))
    F, info, d = analyse_item(noise, sr)
    res = mem.similarity(d, mem.items["A"], "pitch")
    res2 = mem.similarity(d, mem.items["A"], "hybrid")
    finite = all(np.isfinite(r[1]) for r in res + res2)
    return finite and not d["voiced"], "unpitched query: %d finite similarities, best %s %.2f" % (
        len(res2), res2[0][0].p["source"], res2[0][1])


def _t_mem_self(sr):
    mem = _mem_fill(sr)
    q = mem.items["A"][0]
    excluded = {q.id, mem.items["A"][1].id}
    seen = set()
    for _ in range(30):
        ch, top, why = mem.retrieve(q.desc, exclude_ids=excluded)
        seen |= {r["item"].id for r in top}
    ok = not (seen & excluded) and len(seen) > 0
    # an identical copy (sim >= 0.97) is never "recalled"
    mem.add(CorpusItem("A9999", "A", q.audio, q.sr, q.F, q.desc, q.info, time.time(),
                       {"root": "A9999", "generation": 0}))
    ch, top, why = mem.retrieve(q.desc, exclude_ids={q.id})
    ok = ok and all(r["item"].id != "A9999" for r in top)
    return ok, "excluded ids never ranked; identical copy refused"


def _t_mem_generation(sr):
    mem = _mem_fill(sr)
    for it in mem.items["A"]:
        it.p["generation"] = 2
    q = mem.items["A"][0]
    ch, top, why = mem.retrieve(q.desc, exclude_ids={q.id})
    rt2 = pick_recall_transform(ch, top, None, 2)
    for it in mem.items["A"]:
        it.p["generation"] = 1
    rt1 = pick_recall_transform(ch, top, None, 2)
    ok = rt2 is None and (rt1 is not None or not top)
    return ok, "generation-2 sources refused for Recall+Transform (max 2); generation 1 allowed"


def _t_mem_cooldown(sr):
    mem = _mem_fill(sr, cooldown=3)
    q = mem.items["A"][0]
    picks = []
    for _ in range(9):
        ch, top, why = mem.retrieve(q.desc, exclude_ids={q.id})
        if ch is None:
            picks.append(None)
            continue
        mem.mark_recalled(ch["item"])
        picks.append(ch["item"].id)
    rep = any(picks[i] is not None and picks[i] in picks[max(0, i - 3):i]
              for i in range(len(picks)))
    return not rep, "picks %s (no repeat within 3)" % picks


def _t_mem_empty(sr):
    mem = SonicMemory(_mem_cfg(), 1)
    d = _mem_items(sr)["paulstretch"][3]
    ch, top, why = mem.retrieve(d)
    a1 = mem.choose_action(ch, None)
    mem2 = SonicMemory(_mem_cfg(response_mode="recall"), 1)
    a2 = mem2.choose_action(None, None)
    mem3 = SonicMemory(_mem_cfg(response_mode="recall_transform"), 1)
    a3 = mem3.choose_action(None, None)
    ok = ch is None and a1[0] == a2[0] == a3[0] == "transform"
    return ok, "empty memory -> %s; Recall without match -> %s; R+T -> %s" % (a1[0], a2[0], a3[0])


def _t_mem_contrast(sr):
    mem = _mem_fill(sr, sim_mode="contrast", min_similarity=0.2, candidates=1)
    q = mem.items["A"][0]
    ch, top, why = mem.retrieve(q.desc, exclude_ids={q.id})
    ranked = mem.similarity(q.desc, [it for it in mem.items["A"] if it.id != q.id], "hybrid")
    ok = ch is not None and ch["item"] is ranked[-1][0]
    return ok, "contrast picks the least similar (%s, sim %.2f)" % (
        ch["item"].p["source"] if ch else "-", ch["sim"] if ch else 0)


def _t_mem_weights(sr):
    mem = SonicMemory(_mem_cfg(evolving=True, w_processed=0.0, use_C=False), 1)
    ok = True
    for p in (0.0, 0.3, 0.6, 1.0):
        w = mem.corpus_weights(p)
        ok = ok and w["B"] == 0 and w["C"] == 0 and w["A"] > 0
    mem2 = _mem_fill(sr, corpus="C", use_C=False)
    q = mem2.items["C"][0]
    ch, top, why = mem2.retrieve(q.desc)
    ok = ok and ch is None
    return ok, "manual 0 / disabled corpora stay 0 at every stage of the evolving curve"


def _t_mem_evict(sr):
    mem = _mem_fill(sr, max_live=3)
    ids = [it.id for it in mem.items["A"]]
    mem2 = _mem_fill(sr, max_ram_min=0.1)            # 6 s budget, 6 x ~3 s audio
    ok = ids == ["A0004", "A0005", "A0006"] and mem.evicted == 3 and \
        mem2.ram_seconds() <= 6.0 + 1e-6
    return ok, "count limit keeps %s; RAM limit %.1f s <= 6 s (%d evicted)" % (
        ids, mem2.ram_seconds(), mem2.evicted)


def _t_mem_corpus_c(sr):
    """Corpus C indexing is READ-ONLY: files hashed before and after, no new
    files anywhere in the folder; segments avoid silence and tiny bits."""
    import hashlib
    import tempfile
    import numpy as np
    import soundfile as sf
    items = _mem_items(sr)
    with tempfile.TemporaryDirectory(prefix="AudioTools_CR_selftest_") as tmp:
        sil = np.zeros(int(1.0 * sr))
        long_ = np.concatenate([sil, items["paulstretch"][0], sil, items["markov"][0], sil,
                                0.0005 * np.ones(int(0.05 * sr)), sil])
        sf.write(os.path.join(tmp, "take1.wav"), long_, sr, subtype="PCM_16")
        sf.write(os.path.join(tmp, "take2.flac"), items["spiral"][0], sr)
        open(os.path.join(tmp, "notes.txt"), "w").write("not audio")

        def snap():
            out = {}
            for n in sorted(os.listdir(tmp)):
                with open(os.path.join(tmp, n), "rb") as fh:
                    out[n] = (hashlib.sha256(fh.read()).hexdigest(),
                              os.path.getmtime(os.path.join(tmp, n)))
            return out
        before = snap()
        mem = SonicMemory(_mem_cfg(), 1)
        n, notes = index_preloaded(tmp, mem, _mem_cfg())
        after = snap()
        durs = [round(it.duration, 2) for it in mem.items["C"]]
        a = mem.items["C"][0]
        a.audio = None                                 # on-demand path
        reread = a.get_audio()
    ok = before == after and n >= 3 and min(durs) >= 0.5 and len(reread) > 0
    return ok, "%d segments %s, folder unchanged (%d files hashed)" % (n, durs, len(before))


def _t_mem_cleanup(sr):
    """v0.3.1 session safety (all in a temporary base folder):
    cleanup refuses while the engine lives and deletes after it exits;
    cleanup-stale keeps a quiet-but-alive session, removes a dead one and
    one whose PID was reused; a foreign folder is refused."""
    import tempfile
    import io
    import contextlib

    class NS:
        pass
    notes, ok = [], True
    with tempfile.TemporaryDirectory(prefix="atcr_base_") as base:
        def mk(name, info, age):
            d = os.path.join(base, name)
            os.makedirs(os.path.join(d, "sub"))
            open(os.path.join(d, "sub", "x.wav"), "wb").write(b"0" * 100)
            if info:
                write_kv_atomic(os.path.join(d, "launch.txt"), info)
            old = time.time() - age
            for dp, dn, ns in os.walk(d):
                for n_ in ns:
                    os.utime(os.path.join(dp, n_), (old, old))
                os.utime(dp, (old, old))
            return d
        owner = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
        try:
            tok = proc_start_token(owner.pid)
            live = mk(SESSION_PREFIX + "live", [("pid", owner.pid), ("start", tok)], 0)
            quiet = mk(SESSION_PREFIX + "quiet", [("pid", owner.pid), ("start", tok)], 7200)
            reused = mk(SESSION_PREFIX + "reused", [("pid", owner.pid), ("start", "x0")], 7200)
            dead = mk(SESSION_PREFIX + "dead", [("pid", 999999), ("start", "x1")], 7200)
            other = mk("MyCorpus", None, 7200)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                c = NS()
                c.session, c.wait, c.report = live, 0.0, False
                rc_live = cmd_cleanup(c)
                c.session, c.report = other, True
                cmd_cleanup(c)
                a = NS()
                a.base, a.report = base, True
                cmd_cleanup_stale(a)
            ok &= rc_live == 1 and os.path.isdir(live) and os.path.exists(
                os.path.join(live, "sub", "x.wav"))
            notes.append("live engine: cleanup rc %d, nothing deleted" % rc_live)
            ok &= os.path.isdir(quiet) and not os.path.exists(reused) and not os.path.exists(dead)
            ok &= os.path.isdir(other)
            notes.append("stale: quiet-but-alive kept, reused-PID and dead removed, "
                         "foreign refused")
        finally:
            owner.kill()
            owner.wait()
        c = NS()
        c.session, c.wait, c.report = live, 5.0, False
        rc_after = cmd_cleanup(c)
        ok &= rc_after == 0 and not os.path.exists(live)
        notes.append("after the engine exited: rc %d, folder removed" % rc_after)
        notes.append(buf.getvalue().strip().replace("\n", " | "))
    return ok, "; ".join(notes)


V030_TESTS = [("memory insertion", _t_mem_insert), ("similarity ranking", _t_mem_rank),
              ("missing pitch", _t_mem_nopitch), ("self / identity exclusion", _t_mem_self),
              ("generation limit", _t_mem_generation), ("cooldown", _t_mem_cooldown),
              ("empty-memory fallback", _t_mem_empty), ("contrast mode", _t_mem_contrast),
              ("weights never override 0", _t_mem_weights), ("eviction", _t_mem_evict),
              ("Corpus C read-only indexing", _t_mem_corpus_c),
              ("session cleanup safety", _t_mem_cleanup)]


# ---------------- v0.4.0 playback unit tests (offline, no device) ----------------
def _tone(sr, f, dur, amp=0.5):
    import numpy as np
    t = np.arange(int(dur * sr)) / sr
    return (amp * np.sin(2 * np.pi * f * t)).astype(np.float32)


def _t_pb_stereo(sr):
    import numpy as np
    import random
    rng = random.Random(1)
    m = _tone(sr, 440, 1.0)
    out = spatialize(m[:, None], sr, -0.6, 0.0, 1.0, rng)
    eL, eR, eM = float(np.sum(out[:, 0] ** 2)), float(np.sum(out[:, 1] ** 2)), float(np.sum(m ** 2))
    th = (-0.6 + 1) * math.pi / 4
    want = 20 * math.log10(math.cos(th) / math.sin(th))
    got = 10 * math.log10(eL / eR)
    c = float(np.corrcoef(out[:, 0], out[:, 1])[0, 1])
    power = (eL + eR) / eM
    fold = [10 * math.log10(float(np.sum((spatialize(m[:, None], sr, p, 0, 1.0, rng).sum(axis=1)
                                            / math.sqrt(2)) ** 2)) / eM) for p in (-1, -0.5, 0, 0.5, 1)]
    alloc = SpaceAllocator(random.Random(2), 1.0, 0.5)
    vs = []
    for role in ("fg", "fg", "sec", "bg"):
        vs.append(Voice(np.zeros((10, 2), np.float32), role, role, alloc.place(role, vs)))
    gaps = min(abs(a.center - b.center) for i, a in enumerate(vs) for b in vs[i + 1:])
    ok = abs(got - want) < 0.1 and abs(power - 1) < 0.01 and c > 0.999 and \
        max(fold) - min(fold) <= 3.05 and gaps >= 0.2
    return ok, ("L/R %.2f dB (equal-power %.2f), power %.3f, L-R correlation %.3f (no "
                "decorrelation), mono fold-down spread %.2f dB, 4 voices min spacing %.2f" %
                (got, want, power, c, max(fold) - min(fold), gaps))


def _t_pb_stereo_keep(sr):
    import numpy as np
    import random
    a = np.stack([_tone(sr, 330, 1.0), _tone(sr, 550, 1.0, 0.3)], axis=1)
    out = spatialize(a, sr, 0.0, 0.0, 1.0, random.Random(1))
    err = float(np.max(np.abs(out - a)))
    out2 = spatialize(a, sr, 0.0, 0.0, 0.0, random.Random(1))
    narrow = float(np.max(np.abs(out2[:, 0] - out2[:, 1])))
    return err < 1e-5 and narrow < 1e-5, ("stereo source at width 1 unchanged (max error %.1e); "
                                         "width 0 folds it to the centre" % err)


def _t_pb_envelope(sr):
    import numpy as np
    tone = np.full((int(1.0 * sr), 1), 0.5, np.float32)            # abrupt DC block
    b, fi, fo = shape_envelope(tone, sr, 0.03, 0.4, False)         # musical fade-in
    jump = float(np.max(np.abs(np.diff(b[:, 0]))))
    ends = (abs(float(b[0, 0])), abs(float(b[-1, 0])))
    bt, fit, _ = shape_envelope(tone, sr, 0.03, 0.4, True)         # treated as a transient
    jt = float(np.max(np.abs(np.diff(bt[:, 0]))))
    ramp_max = 0.5 * math.pi / (2 * int(fit * sr)) * 1.05            # smooth 1 ms ramp, no step
    # percussive: decaying click must keep its attack
    t = np.arange(int(0.5 * sr)) / sr
    hit = (np.exp(-t * 40) * np.sin(2 * np.pi * 1200 * t)).astype(np.float32)[:, None]
    hb, hfi, _ = shape_envelope(hit, sr, 0.03, 0.4, True)
    keep = float(np.max(np.abs(hb[:int(0.01 * sr)]))) / float(np.max(np.abs(hit[:int(0.01 * sr)])))
    short = shape_envelope(np.ones((int(0.2 * sr), 1), np.float32) * 0.3, sr, 0.03, 0.4, True)
    tb, _, tfo = shape_envelope(np.ones((sr * 2, 1), np.float32) * 0.3, sr, 0.03, 0.4, True,
                                truncated=True)
    ok = ends[0] < 1e-3 and ends[1] < 1e-3 and jump < 0.01 and jt <= ramp_max and \
        keep > 0.9 and hfi <= 0.0011 and short[2] <= 0.061 and tfo >= 0.5
    return ok, ("ends %.1e/%.1e, largest step %.4f (30 ms fade) / %.4f (1 ms anti-click ramp); "
                "percussive attack kept %.0f %% (fade-in %.0f ms); 0.2 s sound fade-out %.0f ms;"
                " truncated fade-out %.2f s" % (ends[0], ends[1], jump, jt, 100 * keep,
                                                1000 * hfi, 1000 * short[2], tfo))


def _t_pb_overlap(sr):
    import numpy as np
    mx = Mixer(sr)
    bufs = [np.full((sr, 2), 0.1, np.float32) for _ in range(3)]
    for k, b in enumerate(bufs):
        mx.add(Voice(b, "fg", "v%d" % k, 0.0, wait=int(0.3 * k * sr)))
    blocks, act = [], []
    for _ in range(int(2.0 * sr / 441)):
        blocks.append(mx.render(441).copy())
        act.append(sum(1 for v in mx.voices if not v.done and v.wait == 0 and v.pos > 0))
    y = np.concatenate(blocks)
    at = {t: float(y[int(t * sr), 0]) for t in (0.1, 0.45, 0.75, 1.15, 1.45)}
    ok = abs(at[0.1] - 0.1) < 1e-6 and abs(at[0.45] - 0.2) < 1e-6 and \
        abs(at[0.75] - 0.3) < 1e-6 and abs(at[1.15] - 0.2) < 1e-6 and max(act) == 3
    return ok, "3 voices entering 0.3 s apart: mix level %s, max simultaneous %d" % (
        " ".join("%.1f" % v for v in at.values()), mx.max_active)



def _t_direct_echo_polyphony(sr):
    """Actual engine configuration, direct voice preparation and mixer, no devices."""
    import numpy as np
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        base = ["serve", "--session", folder, "--script", "unused", "--plugin-root", folder,
                "--force", "passthrough", "--sr", str(sr), "--use-c", "1",
                "--layered", "1", "--follow-input", "1"]
        a = build_parser().parse_args(base)
        _configure_direct_echo(a)
        e = Engine(a, None)
        assert e.pcfg["polyphony"] and e.pcfg["max_voices"] == 4
        assert not any(e.mcfg[k] for k in ("enabled", "use_A", "use_B", "use_C", "layered"))
        assert not e.pcfg["background"] and not e.pcfg["level_match"] and e.follower is None
        n = int(sr * 0.1)
        signals = [np.full((n * 5, 1), 0.04, np.float32),
                   np.tile(np.array([[0.05, -0.02]], np.float32), (n * 5, 1)),
                   np.full((n * 5, 1), 0.03, np.float32),
                   np.tile(np.array([[-0.01, 0.06]], np.float32), (n * 5, 1))]
        expected = np.zeros((n * 8, 2), np.float32)
        output = []
        voices = []
        for i, x in enumerate(signals):
            v, trunc = e._make_voice(x, sr, "fg", "echo")
            stereo = np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
            ni, no = int(0.002 * sr), int(0.003 * sr)        # v0.4.20: only the anti-click ends differ
            assert not trunc and np.array_equal(v.buf[ni:-no], stereo[ni:-no])
            stereo = v.buf
            assert e._allocate(v, may_wait=False)
            voices.append(v)
            expected[i*n:i*n+len(x)] += stereo
            output.append(e.mixer.render(n).copy())
        extra, _ = e._make_voice(signals[0], sr, "fg", "fifth")
        assert not e._allocate(extra, may_wait=False)
        assert not any(v.kill for v in voices)
        for _ in range(4):
            output.append(e.mixer.render(n).copy())
        assert all(v.done and v.pos == v.n for v in voices)
        assert np.array_equal(np.concatenate(output), expected)
        assert e.mixer.max_active == 4 and e.mixer.max_reduction_db == 0
        assert e._allocate(extra, may_wait=False)
        for poly, count in ((0, 4), (1, 2)):
            a = build_parser().parse_args(base + ["--polyphony", str(poly), "--max-voices", str(count)])
            _configure_direct_echo(a)
            e = Engine(a, None)
            assert e.pcfg["polyphony"] == bool(poly) and e.pcfg["max_voices"] == count
            for i in range(count if poly else 1):
                v, _ = e._make_voice(signals[0], sr, "fg", "echo")
                assert e._allocate(v, may_wait=False)
            v, _ = e._make_voice(signals[0], sr, "fg", "echo")
            assert not e._allocate(v, may_wait=False)
    return True, "four overlapping original voices, exact sample sum, no stealing; user limits and serial mode honoured"


def _t_direct_echo_staggered(sr):
    import numpy as np
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        for poly, limit, count in ((1, 4, 3), (0, 4, 1), (1, 2, 2)):
            a = build_parser().parse_args(["serve", "--session", folder,
                "--script", "unused", "--plugin-root", folder, "--force", "passthrough",
                "--sr", str(sr), "--polyphony", str(poly), "--max-voices", str(limit)])
            _configure_direct_echo(a)
            e = Engine(a, None)
            n = int(sr * 0.5)
            x = (0.07 * np.sin(2 * np.pi * 317 * np.arange(n) / sr)).astype(np.float32)[:, None]
            j = Job(1, x, sr, {"end": time.time()})
            j.selected = j.used = "passthrough"
            j.answer = x
            e.play_q.put(j)
            worker = threading.Thread(target=e._play_loop, daemon=True)
            worker.start()
            try:
                until = time.monotonic() + 3
                while not e.c["done"] and not e.stop_ev.is_set() and time.monotonic() < until:
                    time.sleep(0.005)
                assert e.c["done"] == 1 and not e.fatal, e.fatal
                voices = e.mixer.active()
                assert len(voices) == count
                waits = [v.wait for v in voices]
                assert waits[0] == 0 and waits[-1] < n
                assert len(set(waits)) == count
                assert all(v.buf is voices[0].buf for v in voices)
                st = dict(e.status_pairs())
                assert st["voices_fg"] == 1 and st["voices_scheduled"] == count - 1
                expected = np.zeros((n + waits[-1], 2), np.float32)
                y = np.repeat(x, 2, axis=1)              # v0.4.20: with the anti-click ends
                ni, no = int(0.002 * sr), int(0.003 * sr)
                y[:ni] *= raised_cosine(ni, True)[:, None]
                y[-no:] *= raised_cosine(no, False)[:, None]
                for w in waits:
                    expected[w:w+n] += y
                got = []
                for pos in range(0, len(expected), 256):
                    got.append(e.mixer.render(min(256, len(expected) - pos)).copy())
                assert np.array_equal(np.concatenate(got), expected)
                assert e.mixer.max_active == count
                assert not e.mixer.active()
            finally:
                e.stop_ev.set()
                e.play_q.close()
                worker.join(1)
    return True, "real play worker: staggered original copies, sample-exact sum, 3 simultaneous voices; serial and voice cap honoured"


def _t_pb_steal(sr):
    import numpy as np
    import types

    class FakeEngine:
        pass
    e = FakeEngine()
    e.pcfg = {"polyphony": True, "max_voices": 3}
    e.mixer = Mixer(sr)
    e.stop_ev = threading.Event()
    e.c = collections.Counter()
    e.log = lambda *a, **k: None
    alloc = types.MethodType(Engine._allocate, e)
    mk = (lambda role: Voice(np.zeros((sr, 2), np.float32), role, role, 0.0))
    bg, sec, fg1 = mk("bg"), mk("sec"), mk("fg")
    for v in (bg, sec, fg1):
        alloc(v, False)
    r1 = alloc(mk("fg"), False)                # steals the background
    r2 = alloc(mk("sec"), False)               # no background left: refused
    r3 = alloc(mk("fg"), False)                # steals the secondary voice
    ok = r1 and not r2 and r3 and bg.kill and sec.kill and not fg1.kill
    return ok, "fg steals bg first, then sec; sec may not steal fg (stolen %d)" % e.c["voices_stolen"]


def _t_pb_clip(sr):
    import numpy as np
    mx = Mixer(sr)
    for k in range(6):
        mx.add(Voice(np.stack([_tone(sr, 200 + 37 * k, 1.0, 0.99)] * 2, axis=1), "fg", "v", 0.0))
    ys = [mx.render(441).copy() for _ in range(80)]
    pk = max(float(np.max(np.abs(y))) for y in ys)
    ok = pk <= LIMIT_CEILING + 1e-6 and all(np.isfinite(y).all() for y in ys)
    return ok, "6 full-scale voices: output peak %.3f (ceiling %.2f), limiter %.1f dB" % (
        pk, LIMIT_CEILING, mx.max_reduction_db)


def _t_pb_shutdown(sr):
    import numpy as np
    mx = Mixer(sr)
    mx.add(Voice(np.stack([_tone(sr, 300, 3.0, 0.8)] * 2, axis=1), "fg", "v", 0.0))
    pre = [mx.render(441).copy() for _ in range(20)]
    mx.fade_all(STOP_FADE_S)
    post = [mx.render(441).copy() for _ in range(int(0.3 * sr / 441))]
    y = np.concatenate(pre + post)[:, 0]
    jump = float(np.max(np.abs(np.diff(y))))
    tail = float(np.max(np.abs(post[-1])))
    natural = 2 * math.pi * 300 / sr * 0.8
    ok = tail < 1e-6 and jump <= natural * 1.05
    return ok, "stop fade %.0f ms: last block %.1e, largest step %.4f (tone itself %.4f)" % (
        1000 * STOP_FADE_S, tail, jump, natural)


def _t_pb_background(sr):
    import numpy as np
    import random
    src = (_tone(sr, 220, 2.5, 0.4) * (1 + 0.3 * np.sin(np.arange(int(2.5 * sr)) / sr * 3))).astype(
        np.float32)
    tex = build_texture([(src, sr)], sr, 24.0, 1.0, 0.3, random.Random(3))
    k = int(0.1 * sr)
    mid = tex[int(3.2 * sr):int(20.8 * sr)].mean(axis=1)
    nf = len(mid) // k
    r = 20 * np.log10(np.sqrt(np.mean(mid[:nf * k].reshape(nf, k) ** 2, axis=1)) + 1e-12)
    dist = float(np.max(np.abs(tex[:, 0] - tex[:, 1])))
    ends = float(np.max(np.abs(tex[:50]))), float(np.max(np.abs(tex[-50:])))
    mx = Mixer(sr)
    v = Voice(tex, "bg", "bg", 0.0, gain=1.0, rate=0.5)
    mx.add(v)
    mx.render(441)
    v.target = 0.35                              # performer plays: recede
    gs = []
    for _ in range(int(1.5 * sr / 441)):
        mx.render(441)
        gs.append(v.gain)
    steps = float(np.max(np.abs(np.diff(gs))))
    ok = len(tex) == int(24.0 * sr) and float(r.max() - r.min()) < 12 and dist > 1e-3 and \
        max(ends) < 1e-3 and abs(gs[-1] - 0.35) < 1e-6 and steps <= 0.5 * 441 / sr + 1e-9
    return ok, ("24 s texture: no gaps (100 ms level range %.1f dB), stereo, faded ends; "
                "recedes to -9 dB in %.1f s in steps <= %.4f" %
                (float(r.max() - r.min()), (gs.index(0.35) + 1) * 441 / sr if 0.35 in gs else -1,
                 steps))


def _t_pb_leak_stereo(sr):
    import numpy as np
    rng = np.random.default_rng(4)
    L = rng.standard_normal(sr).astype(np.float32)
    R = rng.standard_normal(sr).astype(np.float32)
    mx, lag = 2000, 800
    xl, xr = L[:int(0.5 * sr) + mx], R[:int(0.5 * sr) + mx]
    y = 0.3 * xl[mx - lag:mx - lag + int(0.5 * sr)] + 0.02 * xr[mx - lag:mx - lag + int(0.5 * sr)]
    a, rho, lg = leak_fit((xl + xr) / 2, y, mx)
    r2 = leak_fit_stereo(xl, xr, y, mx, lg)
    ok = lg == lag and r2 > 0.99 and r2 > rho * rho + 0.2
    return ok, ("voice panned left leaking: mono fit explains %.0f %%, two-channel fit %.0f %% "
                "(lag %d)" % (100 * rho * rho, 100 * r2, lg))


V040_TESTS = [("stereo placement / mono compatibility", _t_pb_stereo),
              ("stereo source preserved", _t_pb_stereo_keep),
              ("envelope continuity", _t_pb_envelope),
              ("polyphonic overlap", _t_pb_overlap), ("voice stealing", _t_pb_steal),
              ("Direct Echo polyphony (v0.4.16)", _t_direct_echo_polyphony),
              ("Direct Echo staggered playback worker (v0.4.18)", _t_direct_echo_staggered),
              ("clipping prevention", _t_pb_clip), ("safe shutdown fade", _t_pb_shutdown),
              ("background texture + receding", _t_pb_background),
              ("stereo leakage fit", _t_pb_leak_stereo)]


# ---------------- v0.5.1 unit tests ----------------
def _t51_brain(sr, density=0.0, corpus="C", mode="corpus_only"):
    """an engine whose memory holds only a preloaded corpus, without audio devices"""
    import numpy as np
    e, _j = _sim_run(sr, "adaptive", np.zeros((3 * sr, 2)),
                     0.0003 * np.random.default_rng(1).standard_normal(3 * sr), memory=True)
    e.memory = _mem_fill(sr, corpus=corpus, response_mode=mode, use_A=False, use_B=False,
                         min_similarity=0.0, candidates=3)
    e.mcfg = dict(e.mcfg, enabled=True, response_mode=mode, use_A=False, use_B=False,
                  layered=False, recent_exclude=0)
    e.pcfg = dict(e.pcfg, polyphony=True, max_voices=4, density=density, layer_shape="whole")
    e.follower = LevelFollower()
    e.session = _mk_tmp()
    return e


def _t51_play(e, sr, k, amp, contam=0.0, noise=False):
    import numpy as np
    n = int(1.2 * sr)
    x = np.random.default_rng(k).standard_normal(n) if noise else \
        np.sin(2 * np.pi * 440 * np.arange(n) / sr)
    x = amp * x * np.minimum(1, np.minimum(np.arange(n), np.arange(n)[::-1]) / (0.03 * sr))
    j = Job(200 + k, x.astype(np.float32)[:, None], sr, {"onset": 0.0, "end": 1.0})
    j.contam, j.contam_state = contam, "heavy" if contam >= CONTAM_HEAVY else "clean"
    e._think(j)
    e.render_q.drain()
    return j


def _t51_not_playing(sr):
    """Corpus only: leakage and room noise get no answer and leave no trace;
    soft breath, soft notes and the first phrases are answered."""
    e = _t51_brain(sr)
    try:
        first = _t51_play(e, sr, 0, 0.0008, noise=True).kind     # nothing to compare with yet
        e.follower = LevelFollower()
        play = [_t51_play(e, sr, k, 0.2).kind for k in (1, 2, 3)]
        h, c, off = len(e.history), e.follower.counted, e.follower.offset
        r0 = sum(it.recalls for it in e.memory.items["C"])
        dead = [_t51_play(e, sr, 4, 0.0015, noise=True).kind,     # about 40 dB below the playing
                _t51_play(e, sr, 5, 0.2, contam=0.8).kind]
        same = (len(e.history), e.follower.counted, e.follower.offset) == (h, c, off) and \
            sum(it.recalls for it in e.memory.items["C"]) == r0
        soft = [_t51_play(e, sr, 6, 0.03, noise=True).kind, _t51_play(e, sr, 7, 0.002).kind,
                _t51_play(e, sr, 8, 0.2, contam=0.3).kind]
    finally:
        shutil.rmtree(e.session, ignore_errors=True)
    other = _t51_brain(sr, mode="recall")
    try:
        rec = _t51_play(other, sr, 9, 0.2, contam=0.8).kind
    finally:
        shutil.rmtree(other.session, ignore_errors=True)
    ok = first == "recall" and play == ["recall"] * 3 and dead == ["silence"] * 2 and same and \
        soft == ["recall"] * 3 and rec == "recall"
    return ok, ("playing %s; noise and leakage %s, no trace %s; soft breath, soft note, 30 %% leakage "
                "%s; first phrase %s; leakage in Recall mode as before: %s" % (
                    play, dead, same, soft, first, rec))


def _t51_second_voice(sr):
    """Corpus only: density adds a qualified corpus sound, density 0 never."""
    got = {}
    for dens in (0.0, 0.25, 1.0):
        e = _t51_brain(sr, density=dens)
        try:
            js = [_t51_play(e, sr, k, 0.2) for k in range(60)]
        finally:
            shutil.rmtree(e.session, ignore_errors=True)
        sec = [j for j in js if j.secondary is not None]
        good = all(j.secondary["corpus"] == "C" and j.secondary["item_id"] != j.source_id and
                   j.secondary["name"].startswith("echo of") for j in sec)
        got[dens] = (len(sec), good)
    ok = got[0.0][0] == 0 and 0 < got[0.25][0] < got[1.0][0] and all(g for _n, g in got.values())
    return ok, "second voices in 60 answers: %s" % ", ".join(
        "density %g: %d" % (d, v[0]) for d, v in got.items())


V0510_TESTS = [("corpus only: no answer to noise and leakage", _t51_not_playing),
               ("corpus only: second voice", _t51_second_voice)]


# ---------------- v0.4.1 unit tests ----------------
def _t_corpus_only(sr):
    mem0 = SonicMemory(_mem_cfg(response_mode="corpus_only"), 1)
    a0 = mem0.choose_action(None, None)
    mem = _mem_fill(sr, corpus="C", response_mode="corpus_only", use_A=False, use_B=False)
    q = mem.items["C"][0]
    ch, top, why = mem.retrieve(q.desc, exclude_ids={q.id})
    rt = pick_recall_transform(ch, top, None, 2)
    acts = set(mem.choose_action(ch, rt)[0] for _ in range(50))
    strict = _mem_fill(sr, corpus="C", response_mode="corpus_only", min_similarity=0.999)
    ch2, _, _ = strict.retrieve(q.desc, exclude_ids={q.id})
    a2 = strict.choose_action(ch2, None)
    ok = a0[0] == "silence" and ch is not None and acts == {"recall"} and \
        ch2 is None and a2[0] == "silence"
    return ok, ("empty memory -> %s; with a match (and a R+T candidate) 50 draws -> %s; "
                "no match above 0.999 -> %s" % (a0[0], sorted(acts), a2[0]))


def _t_kweight(sr):
    import numpy as np
    t = np.arange(int(3.0 * sr)) / sr
    l1k = active_loudness_db(0.1 * np.sin(2 * np.pi * 997 * t), sr)
    l1k48 = active_loudness_db(0.1 * np.sin(2 * np.pi * 997 * np.arange(3 * 48000) / 48000), 48000)
    l40 = active_loudness_db(0.1 * np.sin(2 * np.pi * 40 * t), sr)
    l4k = active_loudness_db(0.1 * np.sin(2 * np.pi * 4000 * t), sr)
    st = np.stack([0.1 * np.sin(2 * np.pi * 997 * t)] * 2, axis=1)
    lst = active_loudness_db(st, sr)
    gap = np.concatenate([0.1 * np.sin(2 * np.pi * 997 * t[:sr]), np.zeros(2 * sr)])
    lgap = active_loudness_db(gap, sr)
    ok = abs(l1k + 23.01) < 0.3 and abs(l1k48 + 23.01) < 0.3 and l40 < l1k - 2.0 and \
        l4k > l1k + 2.0 and abs(lst - l1k - 3.01) < 0.05 and abs(lgap - l1k) < 0.3
    return ok, ("997 Hz at -20 dBFS: %.2f (44.1k) / %.2f (48k) [BS.1770: -23.01]; 40 Hz %.2f, "
                "4 kHz %.2f; stereo +%.2f; silence gated %.2f" % (
                    l1k, l1k48, l40, l4k, lst - l1k, lgap))


def _t_follow(sr):
    f = LevelFollower(9.0)
    seq = []
    for db in (-30, -30, -30, -30, -30):
        seq.append(f.update(db))
    steady = seq[-1]
    for db in (-36, -36, -36):
        f.update(db)
    softer = f.offset
    f.update(-10.0, excluded=True)
    after_excl = f.offset
    for _ in range(3):
        f.update(-80.0)
    clamped = f.offset
    early = LevelFollower(9.0)
    e = [early.update(d) for d in (-20.0, -40.0)]
    ok = steady == 0.0 and -6.0 < softer < -2.0 and after_excl == softer and \
        clamped == -9.0 and e == [0.0, 0.0] and f.excluded == 1
    return ok, ("steady %.1f; 6 dB softer x3 -> %+.1f dB; leaked phrase ignored (%+.1f); "
                "40 dB softer -> clamped %+.1f; no offset before 3 phrases" % (
                    steady, softer, after_excl, clamped))


def _t_voice_level(sr):
    """Offsets reach the voice: same tone, follow -6 dB and Corpus C +3 dB."""
    import numpy as np
    import random
    import types

    class FakeArgs:
        max_response = 20.0

    class FakeEngine:
        pass

    def make(off, corpus_db, corpus):
        e = FakeEngine()
        e.np, e.sr, e.a = np, sr, FakeArgs()
        e.pcfg = {"fade_in": 0.03, "fade_out": 0.4, "transients": True, "level_match": True,
                  "movement": 0.0, "width": 1.0, "corpus_c_db": corpus_db}
        e.follower = LevelFollower(9.0)
        e.follower.offset = off
        e.prng = random.Random(1)
        e.mixer = Mixer(sr)
        e.space = SpaceAllocator(e.prng, 1.0, 0.0)
        e._level_offset = types.MethodType(Engine._level_offset, e)
        mk = types.MethodType(Engine._make_voice, e)
        v, _ = mk(_tone(sr, 330, 2.0, 0.2), sr, "fg", "t", corpus=corpus)
        return 20 * math.log10(active_rms(v.buf))
    base = make(0.0, 0.0, None)
    soft = make(-6.0, 0.0, None)
    c_up = make(0.0, 3.0, "C")
    c_ign = make(0.0, 3.0, "A")
    ok = abs(soft - base + 6.0) < 0.1 and abs(c_up - base - 3.0) < 0.1 and abs(c_ign - base) < 0.01
    return ok, ("follow -6 dB -> %+.2f dB; Corpus C +3 dB -> %+.2f dB; non-C sound %+.2f dB" % (
        soft - base, c_up - base, c_ign - base))


def _t_args_file(sr):
    """v0.4.4: the argument file as Praat writes it, in every encoding Praat
    may choose, with a non-Latin path and an incomplete file."""
    import tempfile
    args = ["--session", "C:/Temp/AudioTools_CR_1", "--corpus-c",
            "C:/Users/user/\u05e7\u05d5\u05e8\u05e4\u05d5\u05e1 C/sounds", "--w-preloaded", "100.000",
            "--sensitivity", "9.000"]
    body = "# AudioTools Call & Response engine arguments\n" + "\n".join(args) + "\n#end\n"
    out = []
    with tempfile.TemporaryDirectory(prefix="atcr_args_") as d:
        p = os.path.join(d, "a.txt")
        for enc, bom, nl in (("utf-16-le", b"\xff\xfe", "\n"), ("utf-8", b"", "\r\n"),
                             ("utf-8", b"\xef\xbb\xbf", "\n")):
            with open(p, "wb") as fh:
                fh.write(bom + body.replace("\n", nl).encode(enc))
            out.append(read_args_file(p) == args)
        latin = list(args)
        latin[3] = "C:/Users/Ren\u00e9/sounds"
        with open(p, "wb") as fh:
            fh.write(("\n".join(latin) + "\n#end\n").encode("latin-1"))
        out.append(read_args_file(p) == latin)
        with open(p, "w") as fh:
            fh.write("\n".join(args[:3]) + "\n")            # cut off: no #end
        try:
            read_args_file(p)
            out.append(False)
        except ValueError:
            out.append(True)
    # and the parsed values arrive intact
    ok = all(out)
    return ok, "UTF-16 / UTF-8 CRLF / UTF-8 BOM / Latin-1 read exactly; incomplete file refused (%s)" % out


def _t_trim_quiet(sr):
    """v0.4.5: fits -> untouched; too long -> cut at the quiet point near
    the limit, faded, never early; no quiet point -> cut near the limit."""
    import numpy as np
    t = np.arange(int(25 * sr)) / sr
    x = (0.3 * np.sin(2 * np.pi * 220 * t)).astype(np.float32)
    x[int(20.4 * sr):int(20.6 * sr)] *= 0.001             # a near-silence at 20.4-20.6 s
    a1, c1 = trim_quiet(x[:int(21 * sr)], sr, 21.5)
    a2, c2 = trim_quiet(x, sr, 21.5)
    y = (0.3 * np.sin(2 * np.pi * 220 * t)).astype(np.float32)
    a3, c3 = trim_quiet(np.stack([y, y], axis=1), sr, 21.5)
    end2 = len(a2) / sr
    ok = (not c1 and len(a1) == int(21 * sr) and c2 and 20.4 <= end2 <= 20.62
          and abs(float(a2[-1])) < 1e-3 and c3 and 0.85 * 21.5 <= len(a3) / sr <= 21.5
          and float(np.max(np.abs(a3[-5:]))) < 1e-3 and len(a3) / sr >= 21.0)
    return ok, ("21 s under a 21.5 s limit untouched; 25 s cut at the quiet point %.2f s; "
                "no quiet point: cut at %.2f s (close to the limit), faded" % (
                    end2, len(a3) / sr))


def _t_whole_answers(sr):
    """v0.4.5 end to end on Engine methods (no device): an answer slightly
    over Max_response_s plays whole, Corpus B keeps a 19 s answer whole,
    a layer is the whole sound or an onset -> natural-end excerpt."""
    import numpy as np
    import random
    import types

    class A_:
        max_response = 20.0

    class E:
        pass
    e = E()
    e.np, e.sr, e.a = np, sr, A_()
    e.c = collections.Counter()
    e.log = lambda *a, **k: None
    e.pcfg = {"fade_in": 0.03, "fade_out": 0.4, "transients": True, "level_match": False,
              "movement": 0.0, "width": 1.0, "corpus_c_db": 0.0, "polyphony": True,
              "max_voices": 4, "density": 1.0, "layer_shape": "whole"}
    e.follower = None
    e.graph = None
    e.prng = random.Random(3)
    e.mixer = Mixer(sr)
    e.space = SpaceAllocator(e.prng, 1.0, 0.0)
    for nm in ("_level_offset", "_make_voice", "_insert_processed", "_plan_secondary"):
        setattr(e, nm, types.MethodType(getattr(Engine, nm), e))
    v1, t1 = e._make_voice(_tone(sr, 330, 21.0, 0.3), sr, "fg", "x")
    v2, t2 = e._make_voice(_tone(sr, 330, 30.0, 0.3), sr, "fg", "x")
    e.mcfg = _mem_cfg(max_item_s=15.0, layered=True, max_generation=2)
    e.memory = SonicMemory(e.mcfg, 1)
    e.layer_history = collections.deque(maxlen=4)
    t = np.arange(int(19 * sr)) / sr
    ans = (0.3 * np.sin(2 * np.pi * 300 * t) * (1 + 0.5 * np.sin(2 * np.pi * 0.3 * t)))
    e._insert_processed({"tag": "0001", "answer": ans.astype(np.float32)[:, None], "sr": sr,
                         "used": "paulstretch", "source_id": "A0001", "gen_out": 1})
    b = e.memory.items["B"]
    b_len = b[0].duration if b else 0.0
    b_audio = len(b[0].audio) / sr if b else 0.0
    # layers from a memory of the six gestures (groove has clear onsets)
    mem = _mem_fill(sr, layered=True)
    e.memory = mem
    F = _mem_items(sr)["paulstretch"][1]
    lens = {}
    for shape in ("whole", "excerpt"):
        e.pcfg["layer_shape"] = shape
        out = []
        for k in range(12):
            e.layer_history.clear()
            for it in mem.all_items():
                it.recalls = 0
            j = Job(k + 1, np.zeros((sr, 1), np.float32), sr, {"end": 0})
            j.phrase_id = j.source_id = "none"
            e._plan_secondary(j, F, None, [])
            if j.secondary is not None:
                src = [it for it in mem.all_items() if it.id == j.secondary["name"].split()[-1]][0]
                full = len(src.get_audio())
                got = len(j.secondary["audio"])
                tail_same = bool(np.array_equal(j.secondary["audio"][-50:], src.get_audio()[-50:]))
                out.append((got == full, tail_same, got / full))
        lens[shape] = out
    whole_ok = lens["whole"] and all(w for w, _, _ in lens["whole"])
    exc_ok = lens["excerpt"] and all(tail for _, tail, _ in lens["excerpt"]) and \
        all(r >= 0.6 - 1e-9 for _, _, r in lens["excerpt"])
    n_exc = sum(1 for w, _, _ in lens["excerpt"] if not w)
    ok = (not t1 and abs(v1.n / sr - 21.0) < 0.01 and t2 and 21.0 <= v2.n / sr <= 21.5
          and abs(b_len - 19.0) < 0.05 and abs(b_audio - 19.0) < 0.05 and whole_ok and exc_ok)
    return ok, ("21 s answer plays %.1f s (%s); 30 s -> %.1f s (%s); Corpus B keeps %.1f s of a "
                "19 s answer (Max_item_s 15); layers whole: %d/%d complete; excerpt: %d/%d end "
                "at the natural end (%d started at an onset)" % (
                    v1.n / sr, v1.shape, v2.n / sr, v2.shape, b_audio,
                    sum(1 for w, _, _ in lens["whole"] if w), len(lens["whole"]),
                    sum(1 for _, tl, _ in lens["excerpt"] if tl), len(lens["excerpt"]), n_exc))


def _t_graph_sim(sr):
    """v0.4.6: the vectorised map similarity equals SonicMemory.similarity
    in modes without the contour stage (timbre, rhythm)."""
    import numpy as np
    mem = _mem_fill(sr)
    its = mem.items["A"]
    sc = mem._scales(its, its[0].desc)
    err = 0.0
    for mode in ("timbre", "rhythm"):
        S = graph_similarity([it.desc for it in its], [it.desc for it in its], sc, mode)
        for i, it in enumerate(its):
            for p, s, _ in mem.similarity(it.desc, its, mode, scales=sc):
                err = max(err, abs(S[i, its.index(p)] - s))
    return err < 1e-9, "max difference to the retrieval similarity %.1e (timbre, rhythm)" % err


def _t_graph_map(sr):
    """v0.4.6: a map with C, A, B, a ghost phrase and all action kinds;
    rows are well-formed, every arc's ends are on the line, Corpus C on the
    left, the sounding item flagged, links of 300 C sounds fast."""
    import numpy as np
    mem = _mem_fill(sr, corpus="C")
    a_mem = _mem_fill(sr)
    for it in a_mem.items["A"][:3]:
        it.t = time.time()
        mem.items["A"].append(it)
    g = MemoryGraph(mem, "hybrid", 0.3)
    g.link(mem.items["C"], pool=mem.items["C"])
    g.link(mem.items["A"])
    a0 = mem.items["A"][0].id
    g.phrase(a0, mem.items["A"][0].t, "paulstretch")
    g.phrase("A0099", time.time() + 1, "groove")          # not stored: ghost
    g.action(a0, mem.items["C"][2].id, "recall", 0.8)
    g.action("A0099", mem.items["C"][5].id, "recall_transform", 0.6)
    b = CorpusItem("B0001", "B", np.zeros((sr, 1), np.float32), sr, mem.items["C"][5].F,
                   mem.items["C"][5].desc, mem.items["C"][5].info, time.time() + 2,
                   {"root": "x", "parent": mem.items["C"][5].id, "generation": 1})
    mem.items["B"].append(b)
    g.link([b])
    g.action(mem.items["C"][5].id, "B0001", "transform")
    rows, nodes = g.build()
    text = graph_tsv(rows, nodes, sounding={"B0001"})
    lines = text.strip().split("\n")
    cols = [l.split("\t") for l in lines[1:]]
    ok = all(len(c) == 9 for c in cols) and lines[0].startswith("kind\t")
    xs = dict((c[8], float(c[1])) for c in cols if c[0] == "node")
    kinds = collections.Counter(c[0] for c in cols)
    acts = [c[8] for c in cols if c[0] == "edge" and c[3] == "-1"]
    ok &= set(acts) == {"recall", "recall_transform", "transform"}
    ok &= max(x for k, x in xs.items() if k.startswith("C")) < min(
        x for k, x in xs.items() if not k.startswith("C"))
    ok &= "A0099" in xs and [c for c in cols if c[0] == "node" and c[8] == "B0001"][0][3] == "1"
    ends = all(float(c[1]) in xs.values() and float(c[2]) in xs.values()
               for c in cols if c[0] == "edge")
    # speed: 300 corpus sounds
    big = SonicMemory(_mem_cfg(), 1)
    rng = np.random.default_rng(1)
    src = list(_mem_items(sr).values())
    for i in range(300):
        au, F, info, d = src[i % 6]
        d2 = dict(d, groups={k: v + rng.normal(0, 0.3, v.shape) for k, v in d["groups"].items()})
        big.items["C"].append(CorpusItem("C%04d" % i, "C", None, sr, F, d2, info, 0,
                                         {"root": "x", "generation": 0}))
    t0 = time.perf_counter()
    gb = MemoryGraph(big, "hybrid", 0.45)
    gb.link(big.items["C"], pool=big.items["C"])
    rb, nb_ = gb.build()
    dt = time.perf_counter() - t0
    ok &= ends and dt < 2.0
    return ok, ("rows %s, actions %s, ghost phrase shown, C left of the performance, sounding "
                "flag set; 300 corpus sounds linked + laid out in %.2f s (%d arcs)" % (
                    dict(kinds), sorted(set(acts)), dt, sum(1 for r in rb if r[0] == "edge")))


def _t_level_stereo(sr):
    """v0.4.7: mono, dual-mono and decorrelated stereo sources, level-matched
    and placed, play equally loud (acoustic total of both channels).  The
    v0.4.6 rule made the decorrelated one +6 dB louder."""
    import numpy as np
    import random
    rng = np.random.default_rng(2)
    n = 3 * sr
    mono = (0.1 * rng.standard_normal(n)).astype(np.float32)
    srcs = {"mono": mono[:, None], "dual-mono": np.stack([mono, mono], axis=1),
            "decorrelated": np.stack([mono, (0.1 * rng.standard_normal(n)).astype(np.float32)], 1)}
    out, old = {}, {}
    for k, a in srcs.items():
        for ver, dst in (("new", out), ("old", old)):
            b, _ = level_match(a, -18.0, sr=sr) if ver == "new" else level_match(a, -18.0)
            st = spatialize(b, sr, 0.3, 0.0, 1.0, random.Random(1))
            dst[k] = loudness_profile(st, sr, "sum")[0]
    spread = max(out.values()) - min(out.values())
    ok = spread < 0.3 and old["decorrelated"] - old["mono"] > 5.0
    return ok, ("played loudness: %s (spread %.2f dB); v0.4.6: decorrelated %+.1f dB vs mono" % (
        ", ".join("%s %.2f" % kv for kv in out.items()), spread, old["decorrelated"] - old["mono"]))


def _t_level_burst(sr):
    """v0.4.7: sustained sounds reach the target; a percussive sequence is
    held by its loudest 100 ms (<= target + 6 dB); decorrelated stereo no
    longer overshoots; a stereo voice panned hard stays <= 0.9 after
    placement."""
    import numpy as np
    import random
    import types
    cases = synth_cases(sr)
    tgt = -18.0
    res = {}
    rng = np.random.default_rng(5)
    stereo_noise = np.stack([0.05 * rng.standard_normal(3 * sr),
                             0.05 * rng.standard_normal(3 * sr)], axis=1).astype(np.float32)
    for name, a in (("tone", cases["paulstretch"]), ("drums", cases["groove"]),
                    ("stereo noise", stereo_noise)):
        info = {}
        b, g = level_match(np.asarray(a, np.float32), tgt, sr=sr, info=info)
        i2, b2 = voice_loudness(b, sr)
        res[name] = (i2, b2, info["limited_by"])
    old_b, _ = level_match(stereo_noise, tgt)
    old_i, _ = voice_loudness(old_b, sr)

    class A_:
        max_response = 20.0

    class E:
        pass
    e = E()
    e.np, e.sr, e.a, e.c = np, sr, A_(), collections.Counter()
    e.pcfg = {"fade_in": 0.03, "fade_out": 0.4, "transients": True, "level_match": True,
              "movement": 0.0, "width": 1.0, "corpus_c_db": 0.0}
    e.follower, e.graph = None, None
    e.prng = random.Random(1)
    e.mixer = Mixer(sr)

    class Left:
        def place(self, role, others):
            return -0.95
    e.space = Left()
    e._level_offset = types.MethodType(Engine._level_offset, e)
    v, _ = types.MethodType(Engine._make_voice, e)(
        np.stack([cases["groove"], 0.2 * cases["groove"]], axis=1).astype(np.float32), sr, "fg", "x")
    vpk = float(np.max(np.abs(v.buf)))
    ok = (abs(res["tone"][0] - tgt) < 0.3 and res["drums"][1] <= tgt + BURST_HEADROOM_DB + 0.05
          and res["drums"][2] in ("burst", "peak") and abs(res["stereo noise"][0] - tgt) < 0.3
          and old_i > tgt + 2.0 and vpk <= VOICE_PEAK_CEILING + 1e-6)
    return ok, ("tone -> %.1f dB (%s); drums -> %.1f dB, burst %.1f dB (%s); decorrelated stereo -> "
                "%.1f dB (old rule %.1f); hard-panned stereo voice peak %.2f" % (
                    res["tone"][0], res["tone"][2], res["drums"][0], res["drums"][1],
                    res["drums"][2], res["stereo noise"][0], old_i, vpk))


def _blend_desc(a, b, wa):
    import numpy as np
    g = {k: wa * np.asarray(a["groups"][k], float) + (1 - wa) * np.asarray(b["groups"][k], float)
         for k in a["groups"]}
    return {"groups": g, "pitch_contour": a["pitch_contour"], "env_contour": a["env_contour"],
            "voiced": a["voiced"]}


def _t_influence(sr):
    """v0.4.8: (1) no influences = v0.4.7 ranking; (2) an ambiguous last
    phrase is pulled towards the gesture of the earlier phrases; (3) old
    history fades (half-life) and depth 1 ignores it; (4) the trend query
    is last + (last - previous)."""
    import numpy as np
    mem = _mem_fill(sr, min_similarity=0.0, candidates=6)
    its = _mem_items(sr)
    P, Sp = its["paulstretch"][3], its["spiral"][3]
    q = _blend_desc(P, Sp, 0.62)
    _, top0, _ = mem.retrieve(q)
    base = [(r["item"].p["source"], round(r["sim"], 9)) for r in top0]
    ranked = mem.similarity(q, [r["item"] for r in top0], "hybrid")
    same = base == [(it.p["source"], round(s, 9)) for it, s, _ in ranked]
    now = 1000.0
    hist = [("A0901", Sp, now - 20), ("A0902", Sp, now - 10)]
    infl = influence_queries(hist, now, 3, 0.5, 0.0, q)
    _, top1, _ = mem.retrieve(q, influences=infl)
    first0, first1 = top0[0]["item"].p["source"], top1[0]["item"].p["source"]
    old = influence_queries([("A0901", Sp, now - 600)], now, 3, 0.5, 0.0, q)
    d1 = influence_queries(hist, now, 1, 0.5, 0.0, q)
    tr = influence_queries(hist, now, 3, 0.5, 0.5, q)
    tq = [d for d, w, lab, pid in tr if lab == "trend"][0]
    exp_t = 2 * np.asarray(q["groups"]["timbre"]) - np.asarray(Sp["groups"]["timbre"])
    gated = influence_queries(hist, now, 3, 0.5, 0.5, q, gate=lambda d: influence_gate(0.2))
    half = influence_queries(hist, now, 3, 0.5, 0.0, q, gate=lambda d: influence_gate(0.45))
    ok = (same and first0 == "paulstretch" and first1 == "spiral" and old == [] and d1 == []
          and gated == [] and abs(half[0][1] - 0.5 * infl[0][1]) < 1e-9
          and np.allclose(tq["groups"]["timbre"], exp_t)
          and [lab for _, _, lab, _ in tr] == ["-1", "-2", "trend"])
    return ok, ("no influence: same ranking as v0.4.7 (top %s); after two Spiral phrases the "
                "same ambiguous phrase recalls %s (weights %s); 10-min-old history and depth 1 "
                "ignored; trend = last + (last - previous); unrelated history (sim 0.20) gated out, "
                "sim 0.45 counts half" % (
                    first0, first1, ", ".join("%s %.2f" % (lab, w) for _, w, lab, _ in infl)))


def _t_influence_fixes(sr):
    """v0.4.9: the gate sees the retrieval similarity (pitch mode, unpitched
    query); the map's pitch mode falls back to hybrid for unpitched queries;
    the score parts of a candidate add up to its influence score."""
    import numpy as np
    its = _mem_items(sr)
    mem = _mem_fill(sr, sim_mode="pitch", min_similarity=0.0)
    q, h = its["markov"][3], its["groove"][3]
    sc = mem._scales(mem.all_items(), q)
    real = mem.similarity(q, [_DescOnly(h)], "pitch", scales=sc)[0][1]
    gmap = float(graph_similarity([q], [h], sc, "pitch")[0, 0])
    ghyb = float(graph_similarity([q], [h], sc, "hybrid")[0, 0])
    infl = [(its["spiral"][3], 0.5, "-1", "x"), (its["paulstretch"][3], 0.25, "-2", "y")]
    cand, top, _ = mem.retrieve(its["spiral"][3], influences=infl)
    r = top[0]
    tot = 1.0 + 0.5 + 0.25
    ok = (abs(gmap - ghyb) < 1e-12 and q["voiced"] is False and len(r["parts"]) == 3
          and abs(sum(r["parts"]) / tot - r["sim"]) < 1e-9)
    return ok, ("unpitched phrase, pitch mode: gate now uses %.2f (= retrieval; the map's old "
                "pitch-only value was higher), map falls back to hybrid %.2f; score parts %s add "
                "up to the influence score %.3f" % (real, gmap, [round(p, 3) for p in r["parts"]],
                                                    r["sim"]))


def _det_run(sr, sig, **kw):
    det = PhraseDetector(sr, 1, 9.0, 0.5, 0.6, kw.get("max_phrase", 12.0), 0.25)
    hop = det.hop
    ev, phrases = [], []
    for i in range(0, len(sig) - hop, hop):
        e = det.feed(sig[i:i + hop])
        if e:
            ev.append((e, round(i / sr, 2)))
        if e == "end":
            phrases.append((round((i + hop) / sr, 2), len(det.phrase_audio()) / sr, det.ended_by))
            det.rearm()
    return det, ev, phrases


def _t_det_crescendo(sr):
    """v0.4.10: 2 s and 3 s crescendos from near-silence are detected and
    captured from (close to) their start; an abrupt entry still works."""
    import numpy as np
    rng = np.random.default_rng(1)
    noise = lambda s: 0.002 * rng.standard_normal(int(s * sr))
    out = []
    ok = True
    for ramp in (2.0, 3.0):
        t = np.arange(int(ramp * sr)) / sr
        tone = 0.2 * np.sin(2 * np.pi * 330 * t) * (t / ramp) ** 2
        hold = 0.2 * np.sin(2 * np.pi * 330 * np.arange(sr) / sr)
        sig = np.concatenate([noise(1.0), tone + noise(ramp), hold + noise(1.0), noise(1.5)])
        det, ev, ph = _det_run(sr, sig)
        on_t = [t_ for e, t_ in ev if e == "onset"]
        dur = ph[0][1] if ph else 0.0
        # the sounding part is ramp + 1 s; quieter than floor + 3 dB at the very start
        ok &= len(on_t) == 1 and dur >= ramp * 0.75 + 1.0
        out.append("%.0f s fade-in: onset at %.2f s, phrase %.2f s" % (ramp, on_t[0] if on_t else -1, dur))
    t = np.arange(int(1.5 * sr)) / sr
    det, ev, ph = _det_run(sr, np.concatenate([noise(1.0), 0.2 * np.sin(2 * np.pi * 330 * t), noise(1.5)]))
    ok &= [e for e, _ in ev] == ["onset", "end"]
    return ok, "; ".join(out) + "; abrupt entry: %s" % [e for e, _ in ev]


def _t_det_long(sr):
    """v0.4.10: a 14 s phrase is cut at its quiet dip near 12 s and the rest
    continues as the next phrase - the two phrases together hold the whole
    sound; without a dip the cut falls near the limit, again without loss."""
    import numpy as np
    rng = np.random.default_rng(2)
    noise = lambda s: 0.002 * rng.standard_normal(int(s * sr))
    t = np.arange(int(14 * sr)) / sr
    tone = 0.2 * np.sin(2 * np.pi * 220 * t)
    dip = tone.copy()
    dip[int(10.5 * sr):int(10.58 * sr)] *= 0.08                # 80 ms quiet moment at 10.5 s
    res = []
    ok = True
    for name, x in (("with a dip", dip), ("steady", tone)):
        det, ev, ph = _det_run(sr, np.concatenate([noise(1.0), x, noise(1.5)]))
        total = sum(p[1] for p in ph)
        cut = ph[0][0] if ph else -1
        ok &= len(ph) == 2 and ph[0][2] == "max_duration" and 14.0 <= total <= 14.6
        res.append("%s: cut at %.2f s, phrases %s s, together %.2f s" % (
            name, ph[0][1] if ph else -1, [round(p[1], 2) for p in ph], total))
        if name == "with a dip":
            ok &= abs(ph[0][1] - (10.58 + 0.25 - 0.0)) < 0.25
    return ok, "; ".join(res)


def _t_det_room(sr):
    """v0.4.10: when the room noise rises 8 dB and stays, the floor learns it
    within seconds and false phrases stop (at most one)."""
    import numpy as np
    rng = np.random.default_rng(3)
    sig = np.concatenate([0.002 * rng.standard_normal(3 * sr), 0.005 * rng.standard_normal(14 * sr)])
    det, ev, ph = _det_run(sr, sig)
    onsets = sum(1 for e, _ in ev if e == "onset")
    floor_new = 20 * math.log10(0.005)
    ok = onsets == 0 and abs(det.floor - floor_new) < 3.0
    # a fan much louder than the threshold: one phrase, learned as background,
    # no endless chain of continuation phrases
    sig2 = np.concatenate([0.002 * rng.standard_normal(2 * sr), 0.02 * rng.standard_normal(40 * sr)])
    det2, ev2, ph2 = _det_run(sr, sig2)
    ok &= len(ph2) == 0 and det2.state == "LISTENING" and \
        sum(1 for e, _ in ev2 if e == "discarded") == 1
    t3 = np.arange(int(30 * sr)) / sr
    det3, ev3, ph3 = _det_run(sr, np.concatenate([0.002 * rng.standard_normal(sr),
                                                  0.2 * np.sin(2 * np.pi * 220 * t3)]))
    kinds3 = [p[2] for p in ph3]
    ok &= kinds3[:2] == ["max_duration", "max_duration"] and \
        "max_duration_steady" not in kinds3
    return ok, ("room noise +8 dB: %d onsets, floor learned %.1f dBFS (noise %.1f); a fan 20 dB "
                "above: %d answered phrase(s), discarded as noise after %.1f s; a 30 s held "
                "tone: %s" % (onsets, det.floor, floor_new, len(ph2),
                              [t_ for e, t_ in ev2 if e == "discarded"][0] - 2.0 if
                              any(e == "discarded" for e, _ in ev2) else -1, kinds3))


def _t_det_release(sr):
    """v0.4.11: phrases end reliably when (a) the first 0.5 s were digital
    silence (then mic noise), (b) calibration ran on a much quieter input,
    (c) the mic noise rose 4-8 dB just after calibration - each with 5
    played phrases.  (Playing from the very first moment, before any real
    input was heard, makes calibration measure the playing: that first
    phrase can be lost; the detector recovers by itself.)"""
    import numpy as np
    rng = np.random.default_rng(7)

    def perf(noise, n=5, lead=()):
        parts = list(lead)
        for k in range(n):
            parts += [0.1 * np.sin(2 * np.pi * (330 + 40 * k) * np.arange(int(1.5 * sr)) / sr)
                      + noise * rng.standard_normal(int(1.5 * sr)),
                      noise * rng.standard_normal(int(2.5 * sr))]
        return np.concatenate(parts)
    mic = 0.0014
    cases = {
        "digital silence first": perf(mic, lead=[np.zeros(int(0.5 * sr)),
                                                 mic * rng.standard_normal(int(1.0 * sr))]),
        "calibrated at -85": perf(mic, lead=[0.00008 * rng.standard_normal(int(0.6 * sr))]),
    }
    for rise in (4, 6, 8):
        lo = 0.0007
        hi = lo * 10 ** (rise / 20)
        cases["noise +%d dB after calibration" % rise] = perf(
            hi, lead=[lo * rng.standard_normal(int(0.8 * sr)), hi * rng.standard_normal(int(1.2 * sr))])
    res, ok = [], True
    for name, sig in cases.items():
        det, ev, ph = _det_run(sr, sig)
        n_sil = sum(1 for p in ph if p[2] in ("silence", "background"))
        ok &= n_sil == 5 and not any(p[2].startswith("max") for p in ph)
        res.append("%s: %d/5" % (name, n_sil))
    return ok, "phrases ended: " + ", ".join(res)


# ---------------- v0.4.13 offline engine simulation (self-test only) ----------------
class _SimClock:
    """A settable clock standing in for the time module while the engine's
    detection chain is driven offline (no audio device, no threads)."""

    def __init__(self, real):
        self._real = real
        self.now = 1000.0

    def time(self):
        return self.now

    def __getattr__(self, k):
        return getattr(self._real, k)


def _sim_room(sr, rng, drr_db=0.0, rt60=0.5, lag_s=0.12, gain_db=-15.0, colour=True):
    """A speaker -> microphone impulse response: delay, direct sound,
    exponentially decaying diffuse tail (direct-to-reverberant ratio
    drr_db; 99 = none), small-loudspeaker band-pass (150 Hz - 7 kHz)."""
    import numpy as np
    import scipy.signal as ss
    n = int((lag_s + rt60 * 1.3) * sr)
    h = np.zeros(n)
    d = int(lag_s * sr)
    h[d] = 1.0
    if drr_db < 90:
        t = np.arange(n - d - int(0.004 * sr)) / sr
        rev = rng.standard_normal(len(t)) * np.exp(-6.908 * t / rt60)
        rev *= math.sqrt(10 ** (-drr_db / 10.0) / np.sum(rev ** 2))
        h[d + int(0.004 * sr):] += rev
    if colour:
        b, a = ss.butter(2, [150 / (sr / 2), 7000 / (sr / 2)], "band")
        h = ss.lfilter(b, a, h)
    return h * 10 ** (gain_db / 20.0)


def _sim_program(sr, total_s, events):
    """events = [(start_s, mono audio, pan -1..1, peak)] -> (n, 2) float32."""
    import numpy as np
    out = np.zeros((int(total_s * sr), 2), np.float32)
    for t0, a, pan, peak in events:
        a = np.asarray(a, np.float64)
        a = a / (np.max(np.abs(a)) + 1e-12) * peak
        k = min(len(a), int(0.03 * sr))
        a[:k] *= raised_cosine(k, True)
        a[-k:] *= raised_cosine(k, False)
        i = int(t0 * sr)
        a = a[:max(0, len(out) - i)]
        th = (pan + 1.0) * math.pi / 4.0
        out[i:i + len(a), 0] += (a * math.cos(th)).astype(np.float32)
        out[i:i + len(a), 1] += (a * math.sin(th)).astype(np.float32)
    return out


def _sim_run(sr, mode, out, mic, calib=0, live_room=None, memory=False, think=False,
             autocal=0, hook=None, extra_args=(), stop_at=None):
    """Drive a real Engine (detector, gate / legacy guard, finalize and
    optionally the brain's _think) with a scripted output programme `out`
    (n, 2) and a microphone signal `mic` (n,), 10 ms at a time, on a
    simulated clock.  live_room = (hL, hR): what the engine's own mixer
    plays (the calibration sound) also reaches the microphone.
    v0.4.14: autocal = --auto-calib; hook(engine, frame) may return one
    frame of extra microphone signal (a performer reacting to the
    calibration prompts); stop_at = frame index at which the session is
    stopped (the calibration is aborted as Engine.finish does).
    Returns (engine, [accepted phrases: dict start, end, contam, state])."""
    import numpy as np
    import scipy.signal as ss
    import tempfile
    tmp = tempfile.mkdtemp(prefix=SESSION_PREFIX + "selftest_")
    argv = ["serve", "--session", tmp, "--script", "none", "--plugin-root", "none",
            "--sr", str(sr), "--gate-mode", mode, "--calib-burst", str(calib),
            "--memory", "1" if memory else "0",
            "--response-mode", "hybrid" if memory else "transform",
            "--background", "0", "--follow-input", "1", "--max-pending", "50",
            "--auto-calib", str(autocal)] + list(extra_args)
    g = globals()
    real = g["time"]
    clk = _SimClock(real)
    g["time"] = clk
    jobs = []
    try:
        e = Engine(build_parser().parse_args(argv), None)
        e.out_ch = 2
        hop = e.det.hop
        t0 = clk.now
        extra = np.zeros(len(mic) + (len(live_room[0]) if live_room else 0) + hop)
        for i in range(len(mic) // hop):
            if stop_at is not None and i >= stop_at:
                if e.autocal is not None:
                    e.autocal.abort("stopped by the user")
                break
            clk.now = t0 + (i + 1) * hop / float(sr)
            blk = out[i * hop:(i + 1) * hop]
            if live_room is not None:
                own = e.mixer.render(hop)
                if float(np.max(np.abs(own))) > 0:
                    blk = blk + own
                    y = ss.fftconvolve(own[:, 0], live_room[0]) + ss.fftconvolve(own[:, 1],
                                                                                 live_room[1])
                    extra[i * hop:i * hop + len(y)] += y
            e._ref_push(blk, clk.now)
            m = mic[i * hop:(i + 1) * hop] + extra[i * hop:(i + 1) * hop]
            if hook is not None:
                x = hook(e, i)
                if x is not None:
                    m = m + x
            e._process_block(m.astype(np.float32)[:, None], clk.now)
            for job in e.phrase_q.drain():
                jobs.append({"start": job.t["onset"] - t0, "end": job.t["end"] - t0,
                             "contam": job.contam, "state": job.contam_state, "tag": job.tag,
                             "no_store": job.no_store})
                if think:
                    e._think(job)
                    for j2 in e.render_q.drain():
                        e._cleanup_job(j2)
    finally:
        g["time"] = real
        shutil.rmtree(tmp, ignore_errors=True)
    return e, jobs


def _sim_score(jobs, performer):
    """performer = [(start, end)] of the genuine gestures.  Returns
    (false triggers, gestures detected, gestures detected cleanly):
    false = accepted phrases that overlap no gesture; detected = gestures
    overlapped by an accepted phrase; cleanly = by a phrase that also
    BEGINS with the gesture (within 0.5 s), i.e. was not started by
    playback and merely happened to contain it."""
    hit = [False] * len(performer)
    clean = [False] * len(performer)
    false = 0
    for j in jobs:
        ok = False
        for k, (a, b) in enumerate(performer):
            if j["start"] < b - 0.1 and j["end"] > a + 0.1:
                hit[k] = ok = True
                if abs(j["start"] - a) <= 0.5:
                    clean[k] = True
        if not ok:
            false += 1
    return false, sum(hit), sum(clean)


# ---------------- v0.4.13 adaptive envelope gate tests ----------------
def _g_tone(sr, f, dur, fade=0.02, cres=0.0):
    import numpy as np
    t = np.arange(int(dur * sr)) / sr
    x = sum((0.6 ** k) * np.sin(2 * np.pi * f * (k + 1) * t) for k in range(5))
    env = np.minimum(1, t / max(fade, 1e-3)) * np.minimum(1, (dur - t) / 0.05)
    if cres > 0:
        env = env * np.minimum(1, t / cres) ** 2
    return x * env


def _g_perc(sr, dur, rng):
    import numpy as np
    x = np.zeros(int(dur * sr))
    for k, tm in enumerate(np.arange(0.05, dur - 0.2, 0.28)):
        L = int(0.12 * sr)
        tt = np.arange(L) / sr
        h = (np.sin(2 * np.pi * (900 + 300 * (k % 3)) * tt) + 0.5 * rng.standard_normal(L)) * \
            np.exp(-tt * 35)
        x[int(tm * sr):int(tm * sr) + L] += h / np.max(np.abs(h))
    return x


def _gate_scene(sr, room, seed=1, gestures=(), ppm=0.0, lag_step=None, total=26.0):
    """A scripted session: five answers (noise texture, drum groove, held
    harmonic tone, inharmonic swelling cluster, plucked notes) at
    different stereo positions through a simulated room, plus performer
    gestures [(start_s, audio, level in dB re the leakage under it or None
    = absolute amplitude already)].  Returns (out, mic, [(start, end)])."""
    import numpy as np
    import scipy.signal as ss
    rng = np.random.default_rng(seed)
    c = synth_cases(sr)
    ev = [(1.5, c["markov"], -0.5, 0.3), (5.5, c["groove"][:int(3.2 * sr)], 0.6, 0.35),
          (9.5, np.tile(c["paulstretch"], 2)[:int(4.5 * sr)], 0.0, 0.3),
          (15.0, c["speeddev"], -0.7, 0.3), (20.0, c["mds"], 0.4, 0.35)]
    out = _sim_program(sr, total, ev)
    n = len(out)

    def leak(kw):
        r = np.random.default_rng(seed + 100)
        hl, hr = _sim_room(sr, r, **kw), _sim_room(sr, r, **kw) * 0.7
        return (ss.fftconvolve(out[:, 0], hl) + ss.fftconvolve(out[:, 1], hr))[:n]
    lk = leak(room)
    if lag_step is not None:                 # the path delay changes mid-session
        t_step, extra = lag_step
        lk2 = leak(dict(room, lag_s=room.get("lag_s", 0.12) + extra))
        i = int(t_step * sr)
        lk = np.concatenate([lk[:i], lk2[i:]])
    if ppm:                                  # the input device's clock runs fast
        lk = np.interp(np.arange(n) * (1 + ppm * 1e-6), np.arange(n), lk)
    mic = lk + 0.002 * rng.standard_normal(n)
    perf = []
    for t0, x, rel in gestures:
        i = int(t0 * sr)
        x = np.asarray(x, np.float64)[:max(0, n - i)]
        if rel is not None:
            act = np.abs(x) > 0.05 * np.max(np.abs(x))
            lr = math.sqrt(float(np.mean(lk[i:i + len(x)] ** 2)) + 1e-20)
            x = x * (lr * 10 ** (rel / 20.0) / math.sqrt(float(np.mean(x[act] ** 2))))
        mic[i:i + len(x)] += x
        perf.append((t0, t0 + len(x) / sr))
    return out, mic, perf


def _t_gate_transparent(sr):
    """No playback: the adaptive gate changes NOTHING - the same phrases,
    sample for sample, as with protection off (= v0.4.12 detection)."""
    import numpy as np
    rng = np.random.default_rng(2)
    n = int(17 * sr)
    mic = 0.002 * rng.standard_normal(n)
    for t0, x in ((1.0, 0.05 * _g_tone(sr, 330, 1.2)), (3.5, 0.03 * _g_tone(sr, 440, 3.0, cres=2.0)),
                  (8.0, 0.08 * _g_perc(sr, 2.0, rng)), (11.5, 0.012 * _g_tone(sr, 660, 1.0)),
                  (13.5, 0.05 * _g_tone(sr, 220, 2.5, fade=0.3))):
        mic[int(t0 * sr):int(t0 * sr) + len(x)] += x
    out = np.zeros((n, 2), np.float32)
    res = {}
    for mode in ("off", "adaptive"):
        e, jobs = _sim_run(sr, mode, out, mic)
        res[mode] = [(round(j["start"], 4), round(j["end"], 4)) for j in jobs]
    ok = res["off"] == res["adaptive"] and len(res["off"]) == 5
    return ok, "5 gestures (attack, 2 s crescendo, percussion, quiet attack, soft entry): %d phrases " \
               "off, %d adaptive, identical bounds: %s" % (len(res["off"]), len(res["adaptive"]),
                                                           res["off"] == res["adaptive"])


def _t_gate_playback_only(sr):
    """Playback only (no performer) through coloured / reverberant rooms:
    every accepted phrase is a false trigger."""
    rooms = [("colouration only", dict(drr_db=99)), ("DRR 0 dB, RT60 0.5 s", dict(drr_db=0)),
             ("DRR -6 dB, RT60 0.8 s, 300 ms latency", dict(drr_db=-6, rt60=0.8, lag_s=0.3))]
    out_txt, ok = [], True
    tot = {"legacy": 0, "adaptive": 0}
    for name, kw in rooms:
        out, mic, _ = _gate_scene(sr, kw)
        r = {}
        for mode in ("legacy", "adaptive"):
            e, jobs = _sim_run(sr, mode, out, mic)
            r[mode] = (len(jobs), e)
            tot[mode] += len(jobs)
        e = r["adaptive"][1]
        ok &= r["adaptive"][0] == 0 and e.gate.learned and \
            abs(e.gate.d * e.gate.hop_s - kw.get("lag_s", 0.12)) <= 0.021
        out_txt.append("%s: legacy %d, adaptive %d false trigger(s) (%d suppressed at the "
                       "threshold, %d phrase(s) discarded in hindsight; delay %.0f ms, coupling "
                       "%.1f dB)" % (name, r["legacy"][0], r["adaptive"][0], e.c["gate_suppressed"],
                                     e.c["gate_discarded"], 1000 * e.gate.d * e.gate.hop_s,
                                     e.gate.coupling_db))
    ok &= tot["legacy"] >= 3
    return ok, "5 answers per room - " + "; ".join(out_txt)


def _t_gate_drift(sr):
    """Independent input / output clocks (100 ppm) and a path delay that
    jumps by 40 ms mid-session (a device buffer change)."""
    kw = dict(drr_db=0)
    out, mic, _ = _gate_scene(sr, kw, ppm=100.0)
    eL, jL = _sim_run(sr, "legacy", out, mic)
    eA, jA = _sim_run(sr, "adaptive", out, mic)
    out2, mic2, _ = _gate_scene(sr, kw, lag_step=(13.0, 0.04))
    eB, jB = _sim_run(sr, "adaptive", out2, mic2)
    d_end = eB.gate.d * eB.gate.hop_s
    ok = len(jA) == 0 and len(jB) == 0 and abs(d_end - 0.16) <= 0.021
    return ok, ("100 ppm drift: legacy %d, adaptive %d false trigger(s); delay step 120 -> 160 ms: "
                "adaptive %d false trigger(s), delay followed to %.0f ms" % (
                    len(jL), len(jA), len(jB), 1000 * d_end))


def _gate_gestures(sr, rel):
    import numpy as np
    rng = np.random.default_rng(8)
    return [(6.6, _g_tone(sr, 440, 1.2), rel), (10.5, _g_tone(sr, 330, 3.0, cres=2.0), rel),
            (15.4, _g_tone(sr, 262, 3.0, fade=0.15), rel), (20.8, _g_perc(sr, 1.8, rng), rel)]


def _t_gate_doubletalk(sr):
    """Performer OVER playback (DRR 0 dB): attack, 2 s crescendo, 3 s held
    tone, percussion, each during a different answer, at +12 / +6 / +3 dB
    re the leakage under it.  All must be detected, the held tone whole."""
    kw = dict(drr_db=0)
    txt, ok = [], True
    for rel in (12.0, 6.0, 3.0):
        out, mic, perf = _gate_scene(sr, kw, gestures=_gate_gestures(sr, rel))
        e, jobs = _sim_run(sr, "adaptive", out, mic)
        false, hit, clean = _sim_score(jobs, perf)
        held = [j["end"] - j["start"] for j in jobs if j["start"] < perf[2][1] and j["end"] > perf[2][0]]
        ok &= false == 0 and hit == 4 and (rel < 6 or (held and max(held) >= 2.5))
        ok &= e.c["doubletalk"] >= 4
        txt.append("%+.0f dB: %d/4 detected (%d from their own onset), %d false, held tone "
                   "captured %.1f of 3.0 s, double-talk events %d" % (
                       rel, hit, clean, false, max(held) if held else 0.0, e.c["doubletalk"]))
    out, mic, perf = _gate_scene(sr, kw, gestures=_gate_gestures(sr, 6.0))
    eL, jL = _sim_run(sr, "legacy", out, mic)
    fL, hL, cL = _sim_score(jL, perf)
    txt.append("legacy at +6 dB: %d/4 inside a phrase but only %d from their own onset (the rest "
               "inside phrases started by playback), %d false" % (hL, cL, fL))
    return ok, "; ".join(txt)


def _t_gate_quiet(sr):
    """Quiet and gradual entries during playback at 0 and -6 dB re the
    leakage: reported, not required (below the leakage a gesture can only
    be told apart where its bands are free)."""
    kw = dict(drr_db=0)
    txt = []
    for rel in (0.0, -6.0):
        out, mic, perf = _gate_scene(sr, kw, gestures=_gate_gestures(sr, rel))
        e, jobs = _sim_run(sr, "adaptive", out, mic)
        false, hit, clean = _sim_score(jobs, perf)
        txt.append("%+.0f dB: %d/4 detected, %d false" % (rel, hit, false))
        ok = false == 0
    return ok, "; ".join(txt) + " (no false trigger required; detection reported only)"


def _t_gate_adapt_safe(sr):
    """The performer plays OVER every answer from the first one on (entering
    0.5-0.7 s after it, +6 dB, most of its length) - the model must not
    learn that playing as leakage: the predicted leakage rises by less than
    the gate margin over the playback-only model and a later gesture is
    still detected.
    (A performer who starts and stops exactly WITH every answer is, for
    any envelope model, a second loudspeaker - see the limitations.)"""
    import numpy as np
    kw = dict(drr_db=0)
    out, mic, _ = _gate_scene(sr, kw)
    e0, _j = _sim_run(sr, "adaptive", out, mic)
    along = [(2.1, _g_tone(sr, 392, 2.2), 6.0), (6.0, _g_tone(sr, 294, 2.5), 6.0),
             (10.2, _g_tone(sr, 494, 3.5), 6.0), (15.5, _g_tone(sr, 349, 3.2), 6.0),
             (21.0, _g_tone(sr, 523, 1.2), 6.0)]
    out, mic, perf = _gate_scene(sr, kw, gestures=along)
    e1, jobs = _sim_run(sr, "adaptive", out, mic)
    false, hit, clean = _sim_score(jobs, perf)
    # both models on the SAME reference (the programme is identical)
    g0 = e0.gate
    F = g0._feat(g0.p - 2000, g0.p - 10, "mean")
    p0 = float(np.einsum("tbk,bk->", F, g0.g))
    p1 = float(np.einsum("tbk,bk->", F, e1.gate.g))
    dc = 10 * math.log10(p1 / p0)
    last = any(j["start"] < perf[4][1] and j["end"] > perf[4][0] for j in jobs)
    ok = -6.0 <= dc <= GATE_MARGIN_DB and last and hit >= 4
    return ok, ("leakage predicted for the same 20 s of playback: %+.1f dB with the performer "
                "playing along vs playback only (bound: the 6 dB gate margin); %d/5 gestures detected, "
                "the last one (after 20 s of playing along): %s" % (dc, hit, "yes" if last else "NO"))


def _t_gate_memory(sr):
    """Sonic Memory / follower protection through the real brain (_think):
    playback-only triggers never reach it; a phrase over playback carries
    its contamination; a heavily contaminated phrase is answered but not
    stored in Corpus A, not in the influence history, not in the follower."""
    import numpy as np
    kw = dict(drr_db=0)
    g = [(6.6, _g_tone(sr, 440, 1.2), 12.0), (15.4, _g_tone(sr, 262, 2.0, fade=0.15), 3.0),
         (24.6, 0.05 * _g_tone(sr, 330, 1.0), None)]
    out, mic, perf = _gate_scene(sr, kw, gestures=g, total=26.5)
    e, jobs = _sim_run(sr, "adaptive", out, mic, memory=True, think=True)
    A = e.memory.items["A"]
    false, hit, clean = _sim_score(jobs, perf)
    states = [j["state"] for j in jobs]
    stored = [(it.id, it.p.get("contamination_state")) for it in A]
    n_before, h_before, f_before = len(A), len(e.history), e.follower.counted
    # a heavily contaminated phrase, straight into the brain
    os.makedirs(e.session, exist_ok=True)        # removed by _sim_run; an answer may write its input
    j = Job(99, (0.05 * _g_tone(sr, 300, 1.0)).astype(np.float32)[:, None], sr,
            {"onset": 0.0, "end": 1.0})
    j.contam, j.contam_state = 0.7, "heavy"
    e._think(j)
    for j2 in e.render_q.drain():
        e._cleanup_job(j2)
    shutil.rmtree(e.session, ignore_errors=True)
    ok = (false == 0 and hit == 3 and len(A) == n_before == 3 and len(e.history) == h_before
          and e.follower.counted == f_before and e.c["contam_not_stored"] == 1
          and states[-1] == "clean" and states[1] in ("contaminated", "light", "heavy")
          and e.follower.counted + e.follower.excluded == 4
          and all(it.p.get("contamination") is not None for it in A))
    return ok, ("5 answers + 3 gestures: %d phrases reached the brain (false %d); Corpus A %s; "
                "follower counted %d / excluded %d; heavy phrase (70 %% leakage): answered, "
                "Corpus A still %d, history still %d, follower not updated" % (
                    len(jobs), false, stored, e.follower.counted, e.follower.excluded,
                    len(A), len(e.history)))


def _t_gate_calibration(sr):
    """Optional calibration sound: off by default (nothing is played);
    when on, the delay and both speakers' paths are known before the first
    answer, which then never starts a phrase."""
    import numpy as np
    import scipy.signal as ss
    kw = dict(drr_db=0)
    rng = np.random.default_rng(101)
    hl, hr = _sim_room(sr, rng, **kw), _sim_room(sr, rng, **kw) * 0.7
    out, mic, _ = _gate_scene(sr, kw, total=14.0)
    out = np.roll(out, int(3.5 * sr), axis=0)
    out[:int(3.5 * sr)] = 0                       # answers start after the calibration
    lk = (ss.fftconvolve(out[:, 0], hl) + ss.fftconvolve(out[:, 1], hr))[:len(out)]
    mic = lk + 0.002 * np.random.default_rng(1).standard_normal(len(lk))
    e0, j0 = _sim_run(sr, "adaptive", out, mic, calib=0, live_room=(hl, hr))
    e1, j1 = _sim_run(sr, "adaptive", out, mic, calib=1, live_room=(hl, hr))
    b = calibration_burst(sr)
    ok = (e0.cal == "off" and e0.mixer.peak_out == 0.0 and e1.cal == "done" and e1.gate.calibrated
          and abs(e1.gate.d * e1.gate.hop_s - 0.12) <= 0.011 and len(j0) == 0 and len(j1) == 0
          and e1.c["phrases"] == 0 and e0.c["phrases"] >= 1 and e1.mixer.peak_out > 0.1
          and 1.2 < len(b) / sr < 1.5 and float(np.max(np.abs(b))) <= 0.31)
    return ok, ("default: nothing played by the engine (peak %.2f), first answer starts %d "
                "phrase(s), discarded in hindsight; with the calibration sound (%.2f s, peak "
                "%.2f): delay %.0f ms (true 120), coupling %.1f dB, phrases started by playback: "
                "%d" % (e0.mixer.peak_out, e0.c["phrases"], len(b) / sr, float(np.max(np.abs(b))),
                        1000 * e1.gate.d * e1.gate.hop_s, e1.gate.coupling_db, e1.c["phrases"]))


def _t_gate_modes(sr):
    """Mode resolution and the Praat <-> Python argument interface."""
    import tempfile
    tmp = tempfile.mkdtemp(prefix=SESSION_PREFIX + "selftest_")
    base = ["serve", "--session", tmp, "--script", "x", "--plugin-root", "x"]
    got = []
    try:
        for extra, want in ((["--gate-mode", "off"], ("off", False, False)),
                            (["--gate-mode", "legacy"], ("legacy", True, False)),
                            (["--gate-mode", "adaptive"], ("adaptive", False, True)),
                            ([], ("adaptive", False, True)),                 # old command line
                            (["--leak-guard", "0"], ("off", False, False))):
            e = Engine(build_parser().parse_args(base + extra), None)
            got.append((e.gate_mode, e.det.leak_level is not None, e.gate is not None) == want
                       and e.cal == "off")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    note = "Praat script not next to this file - form check skipped"
    ok = all(got)
    here = os.path.dirname(os.path.abspath(__file__))
    for cand in (os.path.join(here, "AudioTools_CallResponse.praat"),
                 os.path.join(here, "..", "Vector Chain", "AudioTools_CallResponse.praat")):
        if os.path.isfile(cand):
            with open(cand, encoding="utf-8", errors="replace") as fh:
                txt = fh.read()
            form = txt[txt.index("\nform:"):txt.index("\nendform")]
            fields = [l for l in form.split("\n")[2:] if l.startswith("    ") and
                      not l.startswith("     ") and not l.strip().startswith("comment")]
            sent = set(l.strip().strip('"') for l in txt.split("\n")
                       if l.strip().startswith('appendFileLine: argsFile$, "--'))
            sent = set(x.split('"')[-2] if '"' in x else x for x in
                       (l.strip() for l in txt.split("\n")
                        if 'appendFileLine: argsFile$, "--' in l))
            known = set(a.option_strings[0] for a in
                        build_parser()._subparsers._group_actions[0].choices["serve"]._actions
                        if a.option_strings)
            ok &= len(fields) == len(RENDER_FORM_ARGS) and sent <= known and \
                {"--gate-mode", "--calib-burst", "--auto-calib"} <= sent
            note = ("Praat form %d fields = RENDER_FORM_ARGS %d; %d engine arguments written by "
                    "Praat, all known to the engine (unknown: %s)" % (
                        len(fields), len(RENDER_FORM_ARGS), len(sent), sorted(sent - known) or "none"))
            break
    return ok, "off / legacy / adaptive / old command lines resolved: %s; %s" % (got, note)


# ---------------- v0.4.14 automatic calibration tests ----------------
# Every session below is the REAL engine chain (detector, EchoGate,
# AutoCalibrator, finalize) on the simulated clock.  The first AC_T0
# seconds are the calibration period: v0.4.14 runs its three stages there
# (the performer reacts to the prompts through a hook); the v0.4.13 runs
# get the same room and noise but no calibration (or only the v0.4.13
# calibration sound).  From AC_T0 on, all variants hear the SAME scene.
# Simulated rooms - preliminary, not a validation of a live performance.
AC_T0 = 12.0
AC_TABLE = []


def _ac_level(x, sr, L):
    """Scale x so that its loudest 30 ms-held frame level is L dBFS (the
    quantity the onset rule and the calibration both measure)."""
    import numpy as np
    x = np.asarray(x, np.float64)
    hop = int(0.01 * sr)
    n = len(x) // hop
    if n < 3:
        return x
    db = 10 * np.log10(np.mean(x[:n * hop].reshape(n, hop) ** 2, axis=1) + 1e-30)
    db = np.r_[-300.0, -300.0, db]                  # silence before it, as in a stream
    return x * 10 ** ((L - float(_held3(db).max())) / 20.0)


def _ac_tone(sr, f, dur, L, fade=0.02, cres=0.0):
    return _ac_level(_g_tone(sr, f, dur, fade=fade, cres=cres), sr, L)


def _ac_hit(sr, L, k=0, rng=None):
    import numpy as np
    rng = rng or np.random.default_rng(k)
    n = int(0.12 * sr)
    tt = np.arange(n) / sr
    h = (np.sin(2 * np.pi * (900 + 300 * (k % 3)) * tt) + 0.5 * rng.standard_normal(n)) * \
        np.exp(-tt * 35)
    return _ac_level(h, sr, L)


def _ac_perc(sr, dur, L, rng, step=0.28):
    import numpy as np
    x = np.zeros(int(dur * sr))
    for k, tm in enumerate(np.arange(0.05, dur - 0.2, step)):
        h = _ac_hit(sr, L, k, rng)
        i = int(tm * sr)
        x[i:i + len(h)] += h[:len(x) - i]
    return x


def _ac_calplay(sr, kind, T, S, seed=11):
    """5 s of playing for stage C with soft (S) and normal (T) passages
    (dBFS, 30 ms-held peak) and silent gaps."""
    import numpy as np
    rng = np.random.default_rng(seed)
    z = lambda s: np.zeros(int(s * sr))
    if kind == "tone":
        parts = [_ac_tone(sr, 330, 1.0, S), z(0.4), _ac_tone(sr, 440, 1.5, T), z(0.3),
                 _ac_tone(sr, 262, 1.2, S), z(0.6)]
    elif kind == "cresc":
        parts = [_ac_tone(sr, 294, 2.2, T, cres=2.0), z(0.3), _ac_tone(sr, 392, 2.2, T, cres=2.0),
                 z(0.3)]
    elif kind == "perc":
        parts = []
        for k in range(10):
            parts += [_ac_hit(sr, T if k % 2 == 0 else S, k, rng), z(0.33)]
    else:
        raise ValueError(kind)
    return np.concatenate(parts)


def _ac_noise(sr, n, rng, amp=0.0005, swells_db=0.0):
    """Room noise; swells_db > 0: surges (traffic / ventilation) of that
    many dB, 0.3-0.7 s long, every 0.5-1.3 s, raised-cosine edges."""
    import numpy as np
    x = amp * rng.standard_normal(n)
    if swells_db > 0:
        env = np.zeros(n)
        i = int(0.2 * sr)
        while i < n:
            L = int(rng.uniform(0.3, 0.7) * sr)
            env[i:i + L] = 1.0
            i += L + int(rng.uniform(0.5, 1.3) * sr)
        w = np.hanning(int(0.06 * sr))
        env = np.convolve(env, w / w.sum(), "same")
        x *= 1.0 + (10 ** (swells_db / 20.0) - 1.0) * env
    return x


def _ac_scene(sr, room=None, gestures=(), noise_amp=0.0005, swells_db=0.0, answers=True,
              total=26.0, seed=5, hr_gain=0.7, same_ir=False, zero_mic=False):
    """AC_T0 s of calibration period, then the scene (scene-relative
    times): answers 1.0-4.0, 6.5-9.7, 12.0-16.0, 18.5-22.5 s at different
    pan positions through the room; gestures = [(t, audio, 'over' |
    'between', level dB re the leakage under it or None = as given)].
    Returns (out, mic, perf [(start, end, where)], (hl, hr))."""
    import numpy as np
    import scipy.signal as ss
    room = dict(drr_db=0) if room is None else room
    rng = np.random.default_rng(seed)
    c = synth_cases(sr)
    ev = [(1.0, c["markov"], -0.5, 0.3), (6.5, c["groove"][:int(3.2 * sr)], 0.6, 0.35),
          (12.0, np.tile(c["paulstretch"], 2)[:int(4.0 * sr)], 0.0, 0.3),
          (18.5, c["speeddev"], -0.7, 0.3)] if answers else []
    sc = _sim_program(sr, total, ev)
    n0 = int(AC_T0 * sr)
    out = np.zeros((n0 + len(sc), 2), np.float32)
    out[n0:] = sc
    n = len(out)
    r = np.random.default_rng(seed + 100)
    hl = _sim_room(sr, r, **room)
    hr = hl * hr_gain if same_ir else _sim_room(sr, r, **room) * hr_gain
    lk = (ss.fftconvolve(out[:, 0], hl) + ss.fftconvolve(out[:, 1], hr))[:n]
    mic = lk + _ac_noise(sr, n, rng, noise_amp, swells_db)
    if zero_mic:
        mic = np.zeros(n)
    perf = []
    for t0, x, where, rel in gestures:
        i = int((AC_T0 + t0) * sr)
        x = np.asarray(x, np.float64)[:max(0, n - i)]
        if rel is not None:
            act = np.abs(x) > 0.05 * np.max(np.abs(x))
            lr = math.sqrt(float(np.mean(lk[i:i + len(x)] ** 2)) + 1e-20)
            x = x * (lr * 10 ** (rel / 20.0) / math.sqrt(float(np.mean(x[act] ** 2))))
        if not zero_mic:
            mic[i:i + len(x)] += x
        perf.append((AC_T0 + t0, AC_T0 + t0 + len(x) / sr, where))
    return out, mic, perf, (hl, hr)


def _ac_player(sr, calsig, also=None):
    """The performer: plays calsig when stage C starts recording (after the
    get-ready second).  also = (stage, signal): plays that during another
    stage too (e.g. someone plays during the room-noise measurement)."""
    import numpy as np
    st = {"p": 0, "q": 0}
    hop = int(0.01 * sr)

    def take(sig, key):
        p = st[key]
        st[key] += hop
        s = sig[p:p + hop]
        return np.r_[s, np.zeros(hop - len(s))] if len(s) < hop else s

    def hook(e, i):
        ac = e.autocal
        if ac is None:
            return None
        if ac.stage == "live" and ac.n >= ac.lead and calsig is not None:
            return take(calsig, "p")
        if also is not None and ac.stage == also[0]:
            return take(also[1], "q")
        return None
    return hook


def _ac_count(jobs, perf, t_from=AC_T0 - 0.3):
    """(false triggers, missed between answers, missed over answers,
    detected, false triggers BEFORE t_from - nobody plays then in the
    v0.4.13 runs; v0.4.14 holds detection while it calibrates)."""
    early = sum(1 for j in jobs if j["end"] <= t_from)
    js = [j for j in jobs if j["end"] > t_from]
    false, hit, clean = _sim_score(js, [(a, b) for a, b, w in perf])
    miss_b = miss_o = 0
    for a, b, w in perf:
        got = any(j["start"] < b - 0.1 and j["end"] > a + 0.1 for j in js)
        if not got:
            if w == "over":
                miss_o += 1
            else:
                miss_b += 1
    return false, miss_b, miss_o, hit, early


def _ac_compare(sr, name, scene, calsig, variants=("v13", "v13cal", "v14"), also=None,
                extra_args=()):
    """Run the variants on the identical scene; returns {variant: (engine,
    counts)} and records a row for the comparison table."""
    out, mic, perf, room = scene
    res = {}
    for v in variants:
        kw = dict(live_room=room, extra_args=extra_args)
        if v == "v13cal":
            kw["calib"] = 1
        if v == "v14":
            kw.update(autocal=1, hook=_ac_player(sr, calsig, also))
        e, jobs = _sim_run(sr, "adaptive", out, mic, **kw)
        res[v] = (e, _ac_count(jobs, perf))
    n_b = sum(1 for p in perf if p[2] != "over")
    n_o = len(perf) - n_b
    AC_TABLE.append((name, n_b, n_o, {v: res[v][1] for v in variants},
                     res["v14"][0].autocal.status if "v14" in res else ""))
    return res


def _ac_txt(res):
    nm = {"v13": "v0.4.13", "v13cal": "v0.4.13+cal.sound", "v14": "v0.4.14 auto"}
    return "; ".join("%s: %d false%s, missed %d between / %d over" % (
        nm[v], c[0], " (+%d before the scene)" % c[4] if c[4] else "", c[1], c[2])
        for v, (e, c) in res.items())


def _ac_gestures(sr, T, S, kind="tone", rng=None):
    """Seven gestures: four between answers (T, S, S, T), three over
    answers (T, T, S).  kind tone | cresc | perc."""
    import numpy as np
    rng = rng or np.random.default_rng(9)

    def g(f, d, L):
        if kind == "tone":
            return _ac_tone(sr, f, d, L)
        if kind == "cresc":
            return _ac_tone(sr, f, max(d, 2.0), L, cres=1.6)
        return _ac_perc(sr, max(d, 1.2), L, rng)
    return [(4.6, g(392, 1.2, T), "between", None), (10.2, g(330, 1.3, S), "between", None),
            (16.7, g(440, 1.2, S), "between", None), (23.2, g(294, 1.5, T), "between", None),
            (1.8, g(523, 1.4, T), "over", None), (13.2, g(349, 1.8, T), "over", None),
            (19.6, g(587, 1.5, S), "over", None)]


def _t_ac_quiet_clear(sr):
    """1. A quiet instrument clearly above the room noise (noise -66 dBFS,
    playing -40 / soft -48): the measurements are right, the sensitivity
    stays inside the safe range, nothing is lost against v0.4.13."""
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -40, -48))
    res = _ac_compare(sr, "1 quiet, clear of noise", sc, _ac_calplay(sr, "tone", -40, -48))
    e = res["v14"][0]
    ac = e.autocal
    nz, lv = ac.noise, ac.live
    ok = (ac.status in ("success", "limited") and abs(nz["level"] + 66.0) <= 1.0
          and abs(lv["typ"] + 40.0) <= 1.5 and abs(lv["soft"] + 48.0) <= 1.5
          and ac.s_lo <= e.det.sens <= ac.s_hi and res["v14"][1][0] == 0
          and res["v14"][1][1] == 0 and res["v14"][1][1] <= res["v13"][1][1]
          and res["v14"][1][2] <= res["v13"][1][2])
    return ok, ("noise %.1f (true -66.0), playing %.1f (true -40), soft %.1f (true -48), "
                "sensitivity %.1f in [%.1f, %.1f] (%s), status %s | %s" % (
                    nz["level"], lv["typ"], lv["soft"], e.det.sens, ac.s_lo, ac.s_hi, ac.how,
                    ac.status.upper(), _ac_txt(res)))


def _t_ac_leak_over_quiet(sr):
    """2. Loudspeaker leakage stronger than quiet playing (a loud room):
    the limitation is reported explicitly (no claim of discrimination);
    detection is no worse than v0.4.13."""
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-10), _ac_gestures(sr, -42, -50))
    res = _ac_compare(sr, "2 leakage > quiet playing", sc, _ac_calplay(sr, "tone", -42, -50))
    e = res["v14"][0]
    ac = e.autocal
    sep = ac.live["soft"] - ac.leak["answer_db"]
    lim = [n for n in ac.notes if "stand out of an answer" in n]
    c14, c13 = res["v14"][1], res["v13"][1]
    ok = (ac.status == "limited" and sep < 0 and lim and c14[0] == 0 and c14[1] == 0
          and c14[0] <= c13[0] and c14[1] + c14[2] <= c13[1] + c13[2])
    return ok, ("answer leakage %.1f dBFS, soft playing %.1f -> separation %.1f dB, status %s, "
                "reported: '%s' | %s" % (ac.leak["answer_db"], ac.live["soft"], sep,
                                         ac.status.upper(), lim[0][:70] + "..." if lim else "-",
                                         _ac_txt(res)))


def _t_ac_crescendo(sr):
    """3. Soft crescendos (calibration AND performance): the rising entry
    of a crescendo is not taken as the soft level (the sensitivity is not
    driven down to the noise), and every crescendo is detected."""
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -40, -46, "cresc"))
    res = _ac_compare(sr, "3 soft crescendos", sc, _ac_calplay(sr, "cresc", -40, -46))
    e = res["v14"][0]
    ac = e.autocal
    c14, c13 = res["v14"][1], res["v13"][1]
    ok = (ac.status in ("success", "limited") and ac.s_hi >= ac.s_lo
          and ac.live["soft"] - ac.noise["floor"] >= 12.0 and e.det.sens <= ac.sens_orig + 1e-9
          and c14[0] == 0 and c14[1] == 0 and c14[1] + c14[2] <= c13[1] + c13[2])
    return ok, ("crescendo calibration: playing %.1f, soft %.1f dBFS (%.0f dB above the floor), "
                "%d passages, sensitivity %.1f (%s) | %s" % (
                    ac.live["typ"], ac.live["soft"], ac.live["soft"] - ac.noise["floor"],
                    ac.live["chunks"], e.det.sens, ac.how, _ac_txt(res)))


def _t_ac_percussion(sr):
    """4. Percussive gestures with silent gaps (hits at -36 / -44 dBFS):
    gaps and decays are not read as the soft level."""
    rng = __import__("numpy").random.default_rng(4)
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -36, -44, "perc", rng))
    res = _ac_compare(sr, "4 percussion with gaps", sc, _ac_calplay(sr, "perc", -36, -44))
    e = res["v14"][0]
    ac = e.autocal
    lv = ac.live
    c14, c13 = res["v14"][1], res["v13"][1]
    ok = (ac.status in ("success", "limited") and abs(lv["typ"] + 36.0) <= 2.5
          and abs(lv["soft"] + 44.0) <= 2.5 and e.det.sens <= ac.sens_orig + 1e-9
          and c14[0] == 0 and c14[1] == 0 and c14[1] + c14[2] <= c13[1] + c13[2])
    return ok, ("hits: playing %.1f (true -36), soft %.1f (true -44), activity %.1f of 5 s, "
                "%d passages, sensitivity %.1f | %s" % (lv["typ"], lv["soft"], lv["active_s"],
                                                       lv["chunks"], e.det.sens, _ac_txt(res)))


def _t_ac_doubletalk(sr):
    """5. Live playing during computer playback (+6 / +3 dB re the
    leakage under it): double-talk is preserved exactly as in v0.4.13."""
    txt, ok = [], True
    for rel in (6.0, 3.0):
        g = [(t, x, "over", rel) for t, x, w, r in _gate_gestures_ac(sr)]
        sc = _ac_scene(sr, dict(drr_db=0), g)
        lvl = [10 * math.log10(float(__import__("numpy").mean(sc[1][int(a * sr):int(b * sr)] ** 2)))
               for a, b, w in sc[2]]
        T = max(lvl)
        res = _ac_compare(sr, "5 double-talk %+.0f dB" % rel, sc,
                          _ac_calplay(sr, "tone", T, T - 6))
        c14, c13 = res["v14"][1], res["v13"][1]
        ok &= c14[0] == 0 and c14[2] <= c13[2] and res["v14"][0].c["doubletalk"] >= 3
        txt.append("%+.0f dB: %s, double-talk events %d" % (rel, _ac_txt(res),
                                                           res["v14"][0].c["doubletalk"]))
    return ok, "; ".join(txt)


def _gate_gestures_ac(sr):
    """Four gestures over the four answers (attack, crescendo, held tone,
    percussion) - the v0.4.13 double-talk set, moved to this scene."""
    import numpy as np
    rng = np.random.default_rng(8)
    return [(1.6, _g_tone(sr, 440, 1.2), "over", 0), (6.9, _g_perc(sr, 1.8, rng), "over", 0),
            (12.4, _g_tone(sr, 262, 3.0, fade=0.15), "over", 0),
            (19.0, _g_tone(sr, 330, 2.5, cres=2.0), "over", 0)]


def _t_ac_reverb_lr(sr):
    """6. Strong reverberation (DRR -6 dB, RT60 1.2 s) and different L/R
    leakage (right speaker +4.1 dB): both sides measured, the delay found,
    no false trigger."""
    import numpy as np
    import scipy.signal as ss
    room = dict(drr_db=-6, rt60=1.2)
    sc = _ac_scene(sr, room, (), hr_gain=1.6, same_ir=True)
    res = _ac_compare(sr, "6 reverb RT60 1.2 s, L/R differ", sc, _ac_calplay(sr, "tone", -40, -48))
    e = res["v14"][0]
    ac = e.autocal
    lk = ac.leak
    hl = sc[3][0]
    b = calibration_burst(sr).astype(np.float64)
    bl = b[:, 0][:int(0.6 * sr)]
    true_l = 10 * math.log10(float(np.sum(ss.fftconvolve(bl, hl) ** 2)) / float(np.sum(bl ** 2)))
    dlr = lk["R"]["db"] - lk["L"]["db"]
    ok = (lk["L"]["heard"] and lk["R"]["heard"] and abs(dlr - 20 * math.log10(1.6)) <= 1.5
          and abs(lk["L"]["coupling"] + lk["reverb_db"] - true_l) <= 1.5
          and abs(e.gate.d * e.gate.hop_s - 0.12) <= 0.021
          and all(r[1][0] == 0 for r in res.values()))
    return ok, ("leakage L %.1f / R %.1f dBFS (R-L %.1f dB, true %.1f), coupling L %.1f dB on the "
                "pulses %+.1f dB reverberation = %.1f (true %.1f), delay %.0f ms (true 120) | %s" % (
                    lk["L"]["db"], lk["R"]["db"], dlr, 20 * math.log10(1.6), lk["L"]["coupling"],
                    lk["reverb_db"], lk["L"]["coupling"] + lk["reverb_db"], true_l,
                    1000 * e.gate.d * e.gate.hop_s, _ac_txt(res)))


def _t_ac_invalid(sr):
    """7. No microphone signal; a fluctuating (noisy) room; someone
    playing during the room-noise stage."""
    import numpy as np
    txt, ok = [], True
    # (a) digital silence: FAILED at once, nothing played, original kept
    sc = _ac_scene(sr, None, _ac_gestures(sr, -40, -48), zero_mic=True)
    e, jobs = _sim_run(sr, "adaptive", sc[0], sc[1], autocal=1, live_room=sc[3],
                       hook=_ac_player(sr, None))
    ac = e.autocal
    ok &= (ac.status == "failed" and "no microphone" in ac.why and e.det.sens == 9.0
           and ac.stage == "done" and e.c["phrases"] == 0)
    txt.append("no signal: %s (%s), sensitivity %.1f kept, calibration sound not played: %s" % (
        ac.status.upper(), ac.why[:40], e.det.sens, ac.leak is None))
    # (b) a fluctuating room (+11 dB surges): the sensitivity is raised so
    # that phrases can end and surges do not start phrases
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -36, -42), swells_db=11.0)
    res = _ac_compare(sr, "7b fluctuating room noise", sc, _ac_calplay(sr, "tone", -36, -42))
    e = res["v14"][0]
    ac = e.autocal
    c14, c13 = res["v14"][1], res["v13"][1]
    ok &= (ac.status in ("success", "limited") and e.det.sens > 9.0 and c14[0] <= c13[0]
           and c14[1] <= c13[1])
    txt.append("surges +11 dB: sensitivity %.1f -> %.1f (%s) | %s" % (
        ac.sens_orig, e.det.sens, ac.how, _ac_txt(res)))
    # (c) a loud tone during the room-noise stage: FAILED, original kept
    loud = np.r_[np.zeros(int(0.4 * sr)), _ac_tone(sr, 440, 0.7, -40)]
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -40, -48))
    res = _ac_compare(sr, "7c played during stage 1", sc, _ac_calplay(sr, "tone", -40, -48),
                      variants=("v13cal", "v14"), also=("noise", loud))
    e = res["v14"][0]
    ac = e.autocal
    ok &= (ac.status == "failed" and ac.why.startswith("room noise") and e.det.sens == 9.0
           and e.gate.calibrated and res["v14"][1][0] == 0
           and res["v14"][1][1] <= res["v13cal"][1][1])
    txt.append("played during stage 1: %s (%s), sensitivity %.1f kept, leakage model still "
               "calibrated | %s" % (ac.status.upper(), ac.why[:48], e.det.sens, _ac_txt(res)))
    return ok, "; ".join(txt)


def _t_ac_interrupted(sr):
    """8. Interrupted (STOP during stage 2/3 and 3/3) and incomplete (the
    performer does not play in stage 3/3): nothing applied, detection
    released, the session continues as v0.4.13."""
    import numpy as np
    txt, ok = [], True
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), _ac_gestures(sr, -40, -48))
    calsig = _ac_calplay(sr, "tone", -40, -48)
    for at, stg in ((300, "leak"), (800, "live")):
        e, jobs = _sim_run(sr, "adaptive", sc[0], sc[1], autocal=1, live_room=sc[3],
                           hook=_ac_player(sr, calsig), stop_at=at)
        ac = e.autocal
        ok &= (ac.status == "interrupted" and e.det.sens == 9.0 and not ac.holding()
               and len(jobs) == 0 and ac.report and ac.sens_cal is None)
        txt.append("STOP at %.1f s (%s): %s, sensitivity %.1f, phrases %d" % (
            at * 0.01, stg, ac.status.upper(), e.det.sens, len(jobs)))
    res = _ac_compare(sr, "8 no playing in stage 3", sc, None, variants=("v13cal", "v14"))
    e = res["v14"][0]
    ac = e.autocal
    ok &= (ac.status == "failed" and "too little playing" in ac.why and e.det.sens == 9.0
           and e.gate.calibrated and res["v14"][1][0] == 0
           and res["v14"][1][1] + res["v14"][1][2] <= res["v13cal"][1][1] + res["v13cal"][1][2])
    txt.append("not played: %s (%s) | %s" % (ac.status.upper(), ac.why[:30], _ac_txt(res)))
    return ok, "; ".join(txt)


def _t_ac_compat(sr):
    """9. Enabled vs disabled: --auto-calib 0 (and every v0.4.13 command
    line) = v0.4.13 exactly; auto-calibration with Off / Legacy is ignored;
    with Play_response off stage 2 is skipped."""
    import numpy as np
    import tempfile
    tmp = tempfile.mkdtemp(prefix=SESSION_PREFIX + "selftest_")
    base = ["serve", "--session", tmp, "--script", "x", "--plugin-root", "x"]
    got = []
    try:
        for extra, want in (([], (None, "off")), (["--auto-calib", "0"], (None, "off")),
                            (["--auto-calib", "1"], ("AutoCalibrator", "off")),
                            (["--auto-calib", "1", "--calib-burst", "1"], ("AutoCalibrator", "off")),
                            (["--auto-calib", "1", "--gate-mode", "legacy"], (None, "off")),
                            (["--auto-calib", "1", "--gate-mode", "off"], (None, "off"))):
            e = Engine(build_parser().parse_args(base + extra), None)
            got.append((type(e.autocal).__name__ if e.autocal else None, e.cal) == want and
                       dict(e._gate_pairs()).get("autocal") in ("off", "running"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    # identical phrases with the switch off (no playback, five gestures)
    rng = np.random.default_rng(2)
    n = int(17 * sr)
    mic = 0.002 * rng.standard_normal(n)
    for t0, x in ((1.0, 0.05 * _g_tone(sr, 330, 1.2)), (3.5, 0.03 * _g_tone(sr, 440, 3.0, cres=2.0)),
                  (8.0, 0.08 * _g_perc(sr, 2.0, rng)), (11.5, 0.012 * _g_tone(sr, 660, 1.0))):
        mic[int(t0 * sr):int(t0 * sr) + len(x)] += x
    out = np.zeros((n, 2), np.float32)
    b = {}
    for k, kw in (("off", dict()), ("auto0", dict(autocal=0))):
        e, jobs = _sim_run(sr, "adaptive", out, mic, **kw)
        b[k] = [(round(j["start"], 4), round(j["end"], 4)) for j in jobs]
    same = b["off"] == b["auto0"] and len(b["off"]) == 4
    # Play_response off: stage 2 skipped, calibration completes
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-22), (), answers=False)
    e, jobs = _sim_run(sr, "adaptive", sc[0], sc[1], autocal=1, live_room=sc[3],
                       hook=_ac_player(sr, _ac_calplay(sr, "tone", -40, -48)),
                       extra_args=["--play", "0"])
    ac = e.autocal
    noplay = ac.status in ("success", "limited") and not ac.leak["measured"] and \
        e.mixer.peak_out == 0.0
    ok = all(got) and same and noplay and len(RENDER_FORM_ARGS) == 17
    return ok, ("argument combinations resolved: %s; switch off: %d phrases, identical bounds: %s; "
                "Play_response off: %s, leakage '%s', nothing played; main form unchanged "
                "(RENDER_FORM_ARGS %d)" % (got, len(b["auto0"]), same, ac.status.upper(),
                                           ac.leak["why"], len(RENDER_FORM_ARGS)))


def _t_ac_very_quiet(sr):
    """10. A very quiet player near the noise floor (soft -60.5, playing
    -52, noise -66 dBFS): v0.4.13's 9 dB misses the soft gestures; the
    calibration lowers the sensitivity only as far as phrase ends allow."""
    sc = _ac_scene(sr, dict(drr_db=0, gain_db=-30), _ac_gestures(sr, -52, -60.5))
    res = _ac_compare(sr, "10 very quiet player", sc, _ac_calplay(sr, "tone", -52, -60.5))
    e = res["v14"][0]
    ac = e.autocal
    c14, c13 = res["v14"][1], res["v13"][1]
    ok = (ac.status == "limited" and e.det.sens < 9.0 and c14[0] == 0 and c14[1] < c13[1])
    return ok, ("sensitivity %.1f -> %.1f (%s), status %s | %s" % (
        ac.sens_orig, e.det.sens, ac.how, ac.status.upper(), _ac_txt(res)))


def _t_ac_margin(sr):
    """The report's 'over an answer' margin is the gate's own rule: a
    gesture over a steady answer is detected when the predicted margin is
    clearly positive and not when it is clearly negative (2 rooms)."""
    import numpy as np
    import scipy.signal as ss
    rows, ok = [], True
    cal = _ac_calplay(sr, "tone", -38, -46)
    for room in (dict(drr_db=0, gain_db=-15), dict(drr_db=-6, gain_db=-25)):
        for lv in (-46.0, -40.0, -34.0, -28.0):
            rng = np.random.default_rng(4)
            n = int((AC_T0 + 12) * sr)
            out = np.zeros((n, 2), np.float32)
            X = np.fft.rfft(rng.standard_normal(int(9 * sr)))
            f = np.fft.rfftfreq(int(9 * sr), 1.0 / sr)
            X[1:] /= np.sqrt(f[1:])
            X[f < 60] = 0
            a = np.fft.irfft(X, int(9 * sr))
            a *= 10 ** (-18 / 20.0) / math.sqrt(2 * float(np.mean(a ** 2)))
            i0 = int((AC_T0 + 1) * sr)
            out[i0:i0 + len(a), 0] = a
            out[i0:i0 + len(a), 1] = a
            r = np.random.default_rng(3)
            hl = _sim_room(sr, r, **room)
            hr = hl * 0.7
            lk = (ss.fftconvolve(out[:, 0], hl) + ss.fftconvolve(out[:, 1], hr))[:n]
            mic = lk + 0.0005 * rng.standard_normal(n)
            leak = 10 * math.log10(float(np.mean(lk[int((AC_T0 + 3) * sr):int((AC_T0 + 9) * sr)] ** 2)))
            g = _ac_tone(sr, 370, 1.2, lv)
            i = int((AC_T0 + 5) * sr)
            mic[i:i + len(g)] += g
            e, jobs = _sim_run(sr, "adaptive", out, mic, autocal=1, live_room=(hl, hr),
                               hook=_ac_player(sr, cal))
            ac = e.autocal
            mt = ac.margin("typ", leak)
            pred = mt + (lv - ac.live["typ"]) if abs(mt) < AUTOCAL_OVER_MAX_DB else mt
            det = any(j["start"] < AC_T0 + 6.2 and j["end"] > AC_T0 + 5.0 for j in jobs)
            if pred >= 3.0:
                ok &= det
            elif pred <= -3.0:
                ok &= not det
            rows.append("%.0f/%.0f dBFS: %s %s" % (lv, leak, "%+.0f" % pred, "det" if det else "-"))
    return ok, "gesture / leakage: predicted margin, detected - " + ", ".join(rows)


def _ac_table():
    """The comparison of v0.4.14 with v0.4.13 (identical simulated scenes)."""
    nm = {"v13": "v0.4.13", "v13cal": "v0.4.13+cal", "v14": "v0.4.14"}
    out = ["%-30s %-9s %-26s %-26s %-26s" % ("scenario (gestures between/over)", "v14 cal",
                                             nm["v13"], nm["v13cal"], nm["v14"])]
    for name, nb, no, cnt, st in AC_TABLE:
        cells = []
        for v in ("v13", "v13cal", "v14"):
            c = cnt.get(v)
            cells.append("-" if c is None else "false %d%s, missed %d+%d" % (
                c[0], " (+%d before)" % c[4] if c[4] else "", c[1], c[2]))
        out.append("%-30s %-9s %-26s %-26s %-26s" % ("%s (%d/%d)" % (name, nb, no), st.upper(),
                                                     cells[0], cells[1], cells[2]))
    return "\n".join(out)


V0414_TESTS = [("1 quiet instrument clearly above the room noise", _t_ac_quiet_clear),
               ("2 speaker leakage stronger than quiet playing", _t_ac_leak_over_quiet),
               ("3 soft instrumental crescendo", _t_ac_crescendo),
               ("4 percussive gestures with silent gaps", _t_ac_percussion),
               ("5 live playing during computer playback", _t_ac_doubletalk),
               ("6 strong reverberation, different left / right leakage", _t_ac_reverb_lr),
               ("7 no microphone signal / noisy calibration", _t_ac_invalid),
               ("8 incomplete or interrupted calibration", _t_ac_interrupted),
               ("9 calibration enabled vs disabled (compatibility)", _t_ac_compat),
               ("10 very quiet player near the noise floor", _t_ac_very_quiet),
               ("gate-margin prediction = the gate's behaviour", _t_ac_margin)]


V0413_TESTS = [("no playback: gate transparent (= v0.4.12 detection)", _t_gate_transparent),
               ("playback only: colouration + reverberation, legacy vs adaptive",
                _t_gate_playback_only),
               ("clock drift and a changing path delay", _t_gate_drift),
               ("performer over playback: attack, crescendo, held tone, percussion",
                _t_gate_doubletalk),
               ("quiet entries at / below the leakage level (reported)", _t_gate_quiet),
               ("adaptation does not learn the performer", _t_gate_adapt_safe),
               ("Corpus A, influence history and follower protection", _t_gate_memory),
               ("optional calibration sound", _t_gate_calibration),
               ("modes and argument interface", _t_gate_modes)]


V041_TESTS = [("engine arguments via file (v0.4.4)", _t_args_file),
              ("phrase ends: calibration / noise changes (v0.4.11)", _t_det_release),
              ("phrase detection: crescendo entries (v0.4.10)", _t_det_crescendo),
              ("phrase detection: long phrase cut without loss (v0.4.10)", _t_det_long),
              ("phrase detection: change of room noise (v0.4.10)", _t_det_room),
              ("influence fixes: gate similarity, shares (v0.4.9)", _t_influence_fixes),
              ("phrase-level influence memory (v0.4.8)", _t_influence),
              ("stereo loudness measurement (v0.4.7)", _t_level_stereo),
              ("burst-aware level + peak after placement (v0.4.7)", _t_level_burst),
              ("memory map similarity = retrieval similarity (v0.4.6)", _t_graph_sim),
              ("memory map rows and layout (v0.4.6)", _t_graph_map),
              ("quiet-point trim (v0.4.5)", _t_trim_quiet),
              ("whole answers, Corpus B, layer shapes (v0.4.5)", _t_whole_answers),
              ("corpus only: recall or silence, never transform", _t_corpus_only),
              ("K-weighted loudness (BS.1770 reference)", _t_kweight),
              ("relative level follower", _t_follow),
              ("level offsets applied to voices", _t_voice_level)]


# ---------------- v0.4.19 stability tests ----------------
def _async_run(sr, out, mic, n_out=1, n_in=1, phase=0.005, jit=0.0, seed=0, out_ppm=0.0,
               out_until=None, extra_args=(), live_room=None, player=None,
               out_gaps=(), in_gaps=(), flagged=True):
    """The real engine chain with ASYNCHRONOUS callbacks: output and input
    blocks arrive in bursts of n_out / n_in blocks (a host buffer), `phase`
    seconds apart, with late callbacks (jit), stamped by StreamClock as in
    _in_cb / _out_cb.  phase 0 = the input callback
    runs BEFORE the output callback of the same moment.  out_ppm = the
    output device's clock error; out_until = the output callback stops.
    out_gaps = [(time, seconds)] underflows: everything after comes that much
    later; in_gaps = [(time, seconds)] overflows: those input samples are
    lost; flagged = the driver reports them (StreamClock.reset)."""
    import numpy as np
    import scipy.signal as ss
    import tempfile
    rng = np.random.default_rng(seed)
    tmp = tempfile.mkdtemp(prefix=SESSION_PREFIX + "selftest_")
    g = globals()
    real = g["time"]
    clk = _SimClock(real)
    g["time"] = clk
    jobs = []
    try:
        e = Engine(build_parser().parse_args([
            "serve", "--session", tmp, "--script", "none", "--plugin-root", "none", "--sr", str(sr),
            "--gate-mode", "adaptive", "--memory", "0", "--response-mode", "transform",
            "--background", "0", "--max-pending", "50"] + list(extra_args)), None)
        e.out_ch = 2
        hop, t0 = e.det.hop, clk.now
        n = len(mic) // hop
        mic = np.concatenate([mic, np.zeros(sr * 2)])
        ev = []
        for k in range(n):
            t = (k // n_out + 1) * n_out * 0.01 * (1.0 - out_ppm * 1e-6) + phase
            t += sum(g for at, g in out_gaps if k * 0.01 >= at - 1e-9)
            if out_until is None or t < out_until:
                ev.append((t + abs(rng.normal(0, jit)) if jit else t, 1, k))
            if any(at <= k * 0.01 + 1e-9 < at + g for at, g in in_gaps):
                continue
            t = (k // n_in + 1) * n_in * 0.01
            ev.append((t + abs(rng.normal(0, jit)) if jit else t, 0, k))
        # blocks of one stream stay in order
        for w in (0, 1):
            ts = np.maximum.accumulate([x[0] for x in ev if x[1] == w])
            ks = [x[2] for x in ev if x[1] == w]
            ev = [x for x in ev if x[1] != w] + [(float(a), w, k) for a, k in zip(ts, ks)]
        ev.sort()
        for t, w, k in ev:
            clk.now = t0 + t
            if flagged and w == 1 and any(k == int(round(at * 100)) for at, g in out_gaps):
                e.out_clock.reset()
            if flagged and w == 0 and any(k == int(round((at + g) * 100)) for at, g in in_gaps):
                e.in_clock.reset()
            if w == 1:
                blk = out[k * hop:(k + 1) * hop]
                if live_room is not None:
                    own = e.mixer.render(hop).copy()
                    blk = blk + own
                    if float(np.max(np.abs(own))) > 0:
                        y = ss.fftconvolve(own[:, 0], live_room[0]) + \
                            ss.fftconvolve(own[:, 1], live_room[1])
                        y = y[:max(0, len(mic) - k * hop)]
                        mic[k * hop:k * hop + len(y)] += y
                t = e.out_clock.stamp(hop, clk.now)
                e._ref_push(blk, t, e.out_clock.gap)
            else:
                m = mic[k * hop:(k + 1) * hop]
                x = player(e, k) if player is not None else None
                t = e.in_clock.stamp(hop, clk.now)
                e._process_block((m if x is None else m + x).astype(np.float32)[:, None], t,
                                 e.in_clock.gap)
                for job in e.phrase_q.drain():
                    jobs.append({"start": job.t["onset"] - t0, "end": job.t["end"] - t0})
    finally:
        g["time"] = real
        shutil.rmtree(tmp, ignore_errors=True)
    return e, jobs


def _t_sync_clock(sr):
    """StreamClock: bursts and late callbacks do not move the samples, a
    drifting device clock is followed, lost samples are absorbed."""
    import numpy as np
    rng = np.random.default_rng(3)
    hop, res, ok = int(0.01 * sr), [], True
    for name, burst, ppm, lost in (("bursts of 4 + late callbacks", 4, 0, 0),
                                   ("clock 500 ppm fast", 1, 500, 0),
                                   ("40 ms of samples lost", 1, 0, 4)):
        c, err = StreamClock(sr), []
        for k in range(3000):
            true = (k + 1) * 0.01 * (1 - ppm * 1e-6) + (0.01 * lost if k >= 1000 else 0.0)
            host = ((k // burst + 1) * burst) * 0.01 * (1 - ppm * 1e-6) + (
                0.01 * lost if k >= 1000 else 0.0)
            e = c.stamp(hop, 50.0 + host + abs(rng.normal(0, 0.004))) - 50.0 - true
            if 300 < k < 1000 or k > 1300:
                err.append(e)
        m = 1000 * float(np.max(np.abs(err)))
        ok &= m < 3.0
        res.append("%s: max error %.1f ms" % (name, m))
    return ok, "; ".join(res)


def _t_sync_async(sr):
    """The gate must not depend on the ORDER or grouping of the callbacks
    (v0.4.18: 4-5 false triggers for 5 answers in most of these)."""
    cases = [("input first", 1, 1, 0.0, 0.0), ("5 ms", 1, 1, 0.005, 0.002),
             ("bursts 2", 2, 2, 0.005, 0.002), ("bursts 4", 4, 4, 0.015, 0.003),
             ("bursts 10", 10, 10, 0.03, 0.003), ("out 4 / in 1", 4, 1, 0.0, 0.002),
             ("out 1 / in 4", 1, 4, 0.0, 0.002)]
    kw, txt, ok, tot = dict(drr_db=0), [], True, 0
    for i, (name, no, ni, ph, jit) in enumerate(cases):
        out, mic, _ = _gate_scene(sr, kw, seed=1)
        e, jobs = _async_run(sr, out, mic, no, ni, ph, jit, i)
        out, mic, perf = _gate_scene(sr, kw, seed=1, gestures=_gate_gestures(sr, 6.0))
        e2, j2 = _async_run(sr, out, mic, no, ni, ph, jit, i)
        f2, hit, _c = _sim_score(j2, perf)
        tot += len(jobs)
        ok &= e.gate.learned and hit == 4 and f2 == 0 and e.c["ref_missing"] <= 40
        txt.append("%s: false %d, performer %d/4, waits %.0f ms" % (name, len(jobs), hit, e.sync_ms))
    return ok and tot <= 1, "; ".join(txt)


def _t_sync_drift(sr):
    """Separate device clocks, exaggerated (2000 ppm = 50 ms over the scene)."""
    txt, ok = [], True
    for ppm in (2000.0, -2000.0):
        out, mic, _ = _gate_scene(sr, dict(drr_db=0), ppm=ppm)   # what the room really hears
        e, jobs = _async_run(sr, out, mic, 2, 2, 0.005, 0.002, 1, out_ppm=ppm)
        ok &= len(jobs) == 0 and e.gate.learned
        txt.append("%+.0f ppm: %d false trigger(s)" % (ppm, len(jobs)))
    return ok, "; ".join(txt)


def _t_sync_missing(sr):
    """The output callback stops (or never runs): detection goes on, the
    missing reference is reported as unknown and nothing is learned from it."""
    import numpy as np
    n = int(16 * sr)
    out = np.zeros((n, 2), np.float32)
    mic = 0.0007 * np.random.default_rng(1).standard_normal(n)
    perf = []
    for t in (3.0, 7.0, 11.0):
        x = 0.05 * _g_tone(sr, 330, 1.2)
        mic[int(t * sr):int(t * sr) + len(x)] += x
        perf.append((t, t + 1.2))
    txt, ok = [], True
    for name, until in (("never runs", 0.0), ("stops after 5 s", 5.0)):
        e, jobs = _async_run(sr, out, mic, 1, 1, 0.005, 0.0, 0, out_until=until)
        f, hit, _c = _sim_score(jobs, perf)
        st = e.gate.state()
        ok &= hit == 3 and f == 0 and not e.gate.learned and e.c["ref_missing"] > 500 and \
            st.startswith("NO REFERENCE")
        txt.append("%s: %d/3 gestures, %d false, state '%s'" % (name, hit, f, st))
    return ok, "; ".join(txt)


def _t_floor_recovery(sr):
    """A noisy 3 s gesture, then normal playing, while a quiet layer keeps
    sounding: headphones, moderate and strong leakage (v0.4.18: 0 detected)."""
    import numpy as np
    c = synth_cases(sr)["paulstretch"][int(0.5 * sr):int(2.5 * sr)]
    n = int(50 * sr)
    txt, ok = [], True
    for name, leak in (("no leakage", None), ("-25 dB", -25.0), ("-10 dB", -10.0), ("0 dB", 0.0)):
        rng = np.random.default_rng(2)
        a = np.tile(c, 30)[:n]
        a = a / np.sqrt(np.mean(a ** 2)) * 10 ** (-33 / 20.0)
        out = np.zeros((n, 2), np.float32)
        out[int(1.5 * sr):, 0] = out[int(1.5 * sr):, 1] = a[int(1.5 * sr):]
        mic = 0.0007 * rng.standard_normal(n)
        if leak is not None:
            mic += 10 ** (leak / 20.0) * out.mean(axis=1)
        x = 0.04 * rng.standard_normal(3 * sr)
        mic[8 * sr:11 * sr] += x
        perf = []
        for t in np.arange(14.0, 47.0, 3.0):
            g = _g_tone(sr, 200 + 13 * t, 1.3)
            g = 0.05 * g / np.max(np.abs(g))
            mic[int(t * sr):int(t * sr) + len(g)] += g
            perf.append((t, t + 1.3))
        e, jobs = _sim_run(sr, "adaptive", out, mic)
        f, hit, _c = _sim_score([j for j in jobs if j["start"] > 12.0], perf)
        ok &= hit == len(perf) and f == 0
        txt.append("%s: %d/%d, %d false, floor %.0f, gate residual floor %.0f" % (
            name, hit, len(perf), f, e.det.floor, e.gate.rf))
    # rule 2 alone: raw input held up by leakage, residual low
    d = PhraseDetector(sr, 1)
    d.floor = -60.0
    d._learn_background(-27.0)
    d.last_db = -26.0
    for _ in range(150):
        d._floor_update(-45.0, True)
    r2 = d.floor
    d.floor, d.floor_before = -60.0, None        # over-subtraction must not lower it
    for _ in range(300):
        d._floor_update(-90.0, True)
    ok &= r2 == -60.0 and d.floor == -60.0
    return ok, "; ".join(txt) + "; raw input held up by leakage: floor -27 -> %.0f (the measured " \
        "one); over-subtracted residual at -90: floor stays %.0f" % (r2, d.floor)


def _t_cal_truth(sr):
    """Automatic calibration with burst callbacks; and what it says when the
    leakage model could not be fitted / nothing was heard."""
    import numpy as np
    rng = np.random.default_rng(7)
    room = (_sim_room(sr, rng), 0.7 * _sim_room(sr, rng))
    n = int(13 * sr)
    out = np.zeros((n, 2), np.float32)
    txt, ok = [], True

    def go(rm, nb, broken=False):
        mic = 0.0007 * np.random.default_rng(1).standard_normal(n)
        cs = _ac_calplay(sr, "tone", -30, -38)
        fit = EchoGate.fit
        if broken:
            EchoGate.fit = lambda self, *a, **k: False
        try:
            e, _j = _async_run(sr, out, mic, nb, nb, 0.005, 0.0, 0, live_room=rm,
                               player=_ac_player(sr, cs), extra_args=["--auto-calib", "1"])
        finally:
            EchoGate.fit = fit
        return e.autocal
    silent = (np.zeros(100), np.zeros(100))
    for name, rm, nb, br, st, lr in (("bursts of 2", room, 2, False, ("success", "limited"), "ok"),
                                     ("bursts of 4", room, 4, False, ("success", "limited"), "ok"),
                                     ("model fails", room, 1, True, ("partial",), "failed"),
                                     ("headphones", silent, 1, False, ("success", "limited"),
                                      "not_heard")):
        ac = go(rm, nb, br)
        good = ac.status in st and ac.leak_result() == lr and ac.sens_cal is not None and \
            (lr != "failed" or "NOT calibrated" in ac.line)
        ok &= good
        txt.append("%s: %s / leakage %s" % (name, ac.status.upper(), ac.leak_result()))
    return ok, "; ".join(txt)


def _t_edge_unknown_ref(sr):
    """Unknown output is neither learned from nor judged: noise bands,
    residual floor and leakage model stay as they were, also while the delay
    still reaches back to the hole; a phrase of playback under it is
    'unknown', not 'clean'; with the reference back everything resumes."""
    import numpy as np
    hop = int(0.01 * sr)
    r = np.random.default_rng(3)
    N = 1500
    x = 0.1 * r.standard_normal((N + 13) * hop) * np.repeat(r.random(N + 13) > 0.4, hop)
    g = EchoGate(sr, hop)
    z = np.zeros(hop)
    for _ in range(100):
        g.feed(0.0007 * r.standard_normal(hop), z, z, quiet=True)

    def f(i, ok=True, quiet=False):
        o = x[(i + 12) * hop:(i + 13) * hop] if ok else z
        m = 0.1 * x[i * hop:(i + 1) * hop] + 0.0007 * r.standard_normal(hop)
        return g.feed(m, o, o, quiet=quiet, ref_ok=ok)

    def snap():
        return g.nb.copy(), g.g.copy(), len(g.rel_hist), g.rf, g.fits, g.n_idle
    for i in range(500):
        f(i)
    a = snap()
    same = lambda p, q: all(np.array_equal(u, v) for u, v in zip(p, q))
    for i in range(500, 800):
        f(i, ok=False, quiet=True)                     # 3 s, playback goes on in the room
    b = same(a, snap())
    k = g._reach()
    for i in range(k):
        f(800 + i, quiet=True)
    c = same(a, snap()) and not g.usable()             # ... and until the hole is out of reach
    v = g.verdict(300, 0, -55.0)
    d = same(a, snap()) and not v["known"] and not v["playback_only"] and "trim" not in v
    for i in range(800 + k, 1400):
        f(i)
    v2 = g.verdict(200, 0, -55.0)
    back = g.fits > a[4] and v2["known"] and v2["playback_only"] and v2["leak_share"] > 0.8
    # an 80 ms hole during steady playback: bridged - it does not look like an
    # onset (3 frames above the start threshold) - and not learned
    def over(hole):
        q = np.random.default_rng(5)
        y, res = 0.1 * q.standard_normal(140 * hop), []
        for i in range(120):
            o = y[(i + 12) * hop:(i + 13) * hop] if i not in hole else z
            m = 0.1 * y[i * hop:(i + 1) * hop] + 0.0007 * q.standard_normal(hop)
            _o, _p, lift = g.feed(m, o, o, ref_ok=i not in hole)
            if i >= 40:
                res.append(g.resid_db - max(lift, -55.0))
        return float(_held3(np.array(res))[2:].max()), len(g.rel_hist)
    base, _n = over(())
    worst, _n = over(tuple(range(60, 68)))
    h = worst < 0.0
    ok = b and c and d and back and h
    return ok, ("3 s unknown: nothing learned %s, nor in the %d ms after it %s; verdict undecided %s; "
                "afterwards adapts and recognises playback %s; 80 ms hole: residual at most %+.1f dB "
                "re the start threshold (without it %+.1f)" % (b, 10 * k, c, d, back, worst, base))


def _t_edge_settled(sr):
    """Steady noise for 25 s (accepted as the room after 15 s) stops under
    leakage; also noise that was there before the playback; and noise that
    goes ON must stay accepted: no phrases from it."""
    import numpy as np
    c = synth_cases(sr)
    n = int(66 * sr)
    txt, ok = [], True
    for name, leak, src, n0, n1 in (("leak -10 dB", -10.0, "paulstretch", 8, 33),
                                    ("leak 0 dB", 0.0, "paulstretch", 8, 33),
                                    ("leak +6 dB", 6.0, "paulstretch", 8, 33),
                                    ("noisy playback, 0 dB", 0.0, "markov", 8, 33),
                                    ("noise before playback, 0 dB", 0.0, "mixed", 2, 33),
                                    ("noise stays, 0 dB", 0.0, "paulstretch", 8, 66)):
        r = np.random.default_rng(2)
        if src == "mixed":                    # sounds with onsets: the delay can be found
            a = np.concatenate([c[k] / np.sqrt(np.mean(c[k] ** 2)) for k in (
                "mds", "paulstretch", "speeddev", "groove", "spiral")])
            a = np.tile(a, 5)[:n]
        else:
            a = np.tile(c[src][int(0.5 * sr):int(2.5 * sr)], 40)[:n]
        a = a / np.sqrt(np.mean(a ** 2)) * 10 ** (-33 / 20.0)
        out = np.zeros((n, 2), np.float32)
        t_pb = 6 if n0 == 2 else 1.5
        out[int(t_pb * sr):] = a[int(t_pb * sr):, None]
        mic = 0.0007 * r.standard_normal(n) + 10 ** (leak / 20.0) * out.mean(axis=1)
        mic[n0 * sr:n1 * sr] += 0.04 * r.standard_normal((n1 - n0) * sr)
        perf = []
        for t in np.arange(37.0, 63.0, 3.0) if n1 < 66 else ():
            q = _g_tone(sr, 200 + 7 * t, 1.3)
            q = 0.1 * q / np.max(np.abs(q))
            mic[int(t * sr):int(t * sr) + len(q)] += q
            perf.append((t, t + 1.3))
        e, jobs = _sim_run(sr, "adaptive", out, mic)
        # from the end of the noise on; noise that stays: from its learning on
        f, hit, _c = _sim_score([j for j in jobs if j["start"] > (n1 + 1 if n1 < 66 else n0 + 4)], perf)
        ok &= hit == len(perf) and f == 0
        ok &= (e.det.floor > -40.0) if n1 == 66 else (e.det.floor < -55.0)
        txt.append("%s: %d/%d, %d false, floor %.0f" % (name, hit, len(perf), f, e.det.floor))
    return ok, "; ".join(txt)


def _gap_scene(sr, out_gaps, seed=1, gestures=()):
    """_gate_scene whose room hears what the device REALLY played: silence
    during an underflow and everything after it later.  Returns (rendered
    output, mic, [(start, end)])."""
    import numpy as np
    out, mic, perf = _gate_scene(sr, dict(drr_db=0), seed=seed, gestures=gestures)
    if not out_gaps:
        return out, mic, perf
    played, pos = [], 0
    for at, g in out_gaps:
        i = int(at * sr)
        played += [out[pos:i], np.zeros((int(g * sr), 2), np.float32)]
        pos = i
    played = np.concatenate(played + [out[pos:]])[:len(out)]
    keep = globals()["_sim_program"]
    try:
        globals()["_sim_program"] = lambda *a, **k: played
        _p, mic, perf = _gate_scene(sr, dict(drr_db=0), seed=seed, gestures=gestures)
    finally:
        globals()["_sim_program"] = keep
    return out, mic, perf


def _t_edge_gaps(sr):
    """Discontinuities.  Ring: a 60 ms underflow leaves the samples before it
    where they were and is itself unknown.  Clock: loss without a flag is
    found.  Engine: underflows / overflows during the answers, reported by
    the driver or not, give no false trigger, keep the delay and do not lose
    the performer; every input sample is processed exactly once."""
    import numpy as np
    hop = int(0.01 * sr)
    R, t = Ring(sr, 3.0), 100.0
    for k in range(100):
        t += 0.01
        R.append(np.full(hop, 1.0, np.float32), t)
    t += 0.06
    for k in range(20):
        t += 0.01
        R.append(np.full(hop, 2.0, np.float32), t, 0.0 if k == 0 else None)
    m = lambda at: float(R.segment(at, 0.01).mean())
    ring = (m(100.95) == 1.0 and m(101.0) == 1.0 and m(101.04) == 0.0 and abs(m(101.10) - 2.0) < 1e-6
            and R.unknown(101.02, 101.03) and not R.unknown(100.9, 100.99)
            and not R.unknown(101.07, 101.10) and R.ready(101.2) and not R.ready(101.3))
    R2, t = Ring(sr, 3.0), 100.0                        # a break without a time step (flag only)
    for k in range(50):
        t += 0.01
        R2.append(np.zeros(hop, np.float32), t, 0.0 if k == 25 else None)
    ring &= R2.gap_count == 1 and R2.unknown(100.245, 100.255) and not R2.unknown(100.3, 100.4)
    c, found = StreamClock(sr), []
    for k in range(600):
        c.stamp(hop, 50.0 + (k // 4 + 1) * 0.04 + (0.05 if k >= 300 else 0.0))
        if c.gap is not None:
            found.append(k)
    clock = len(found) == 1 and 300 <= found[0] <= 330
    og = [(2.5, 0.06), (7.0, 0.04), (11.0, 0.08), (17.0, 0.05), (21.5, 0.06)]
    ig = [(3.0, 0.05), (6.8, 0.06), (12.0, 0.04), (17.5, 0.07), (22.0, 0.05)]
    txt, ok = [], ring and clock
    for name, o, i, fl in (("underflows", og, (), True), ("overflows", (), ig, True),
                           ("underflows, not reported", og, (), False),
                           ("overflows, not reported", (), ig, False),
                           ("both", og, ig, True)):
        out, mic, _ = _gap_scene(sr, o)
        e, jobs = _async_run(sr, out, mic, 2, 2, 0.005, 0.002, 1, out_gaps=o, in_gaps=i, flagged=fl)
        out, mic, perf = _gap_scene(sr, o, gestures=_gate_gestures(sr, 6.0))
        e2, j2 = _async_run(sr, out, mic, 2, 2, 0.005, 0.002, 1, out_gaps=o, in_gaps=i, flagged=fl)
        f2, hit, _c = _sim_score(j2, perf)
        d = 1000 * (e.gate.d or 0) * e.gate.hop_s
        ok &= len(jobs) == 0 and hit == 4 and f2 == 0 and abs(d - 120) <= 31
        ok &= e.out_ring_r.gap_count == len(o) and e.c["input_gaps"] == len(i)
        txt.append("%s: false %d, performer %d/4 (+%d false), delay %.0f ms, breaks found %d/%d" % (
            name, len(jobs), hit, f2, d, e.out_ring_r.gap_count + e.c["input_gaps"], len(o) + len(i)))
    # no input sample is lost or used twice around a break
    e, _j = _async_run(sr, np.zeros((sr, 2), np.float32), np.zeros(sr, np.float32))
    seen, feed = [], e.det.feed
    e.det.feed = lambda b, g=None: (seen.append(b[:, 0].copy()), feed(b, g))[1]
    e._pending, base = None, 5000.0
    e._later.clear()
    x = np.arange(1, 40 * 300 + 1, dtype=np.float32) * 1e-6     # blocks of 300 samples, no multiple of a hop
    for k in range(40):
        t = base + (k + 1) * 300 / float(sr) + (0.05 if k >= 20 else 0.0)
        e._ref_push(np.zeros((300, 2), np.float32), t)
        e._process_block(x[k * 300:(k + 1) * 300][:, None], t, 0.0 if k == 20 else None)
    y = np.concatenate(seen)
    whole = np.array_equal(y, x[:len(y)]) and len(x) - len(y) < 2 * hop
    return ok and whole, "ring %s, unreported loss found after %d ms, input samples once each %s; %s" % (
        ring, 10 * (found[0] - 300) if found else -1, whole, "; ".join(txt))


V0419_TESTS = [("edge: unknown reference is not learned or judged", _t_edge_unknown_ref),
               ("edge: accepted room noise that stops under leakage", _t_edge_settled),
               ("edge: underflow, overflow, discontinuities", _t_edge_gaps),
               ("stream clock: bursts, drift, lost samples", _t_sync_clock),
               ("gate under asynchronous callbacks", _t_sync_async),
               ("independent device clocks", _t_sync_drift),
               ("missing output reference", _t_sync_missing),
               ("noise, then playing, during playback", _t_floor_recovery),
               ("calibration reports each part truthfully", _t_cal_truth)]


# ---------------- v0.4.20 listening tests (through the real detector) ----------------
def _live_phrases(sr, x, room=0.0007, seed=1, max_phrase=12.0):
    """x played in a quiet room -> [(phrase audio, detector floor, ended_by)], discards"""
    import numpy as np
    r = np.random.default_rng(seed)
    x = np.concatenate([np.zeros(sr), x, np.zeros(int(1.5 * sr))])
    x = x + room * r.standard_normal(len(x))
    d = PhraseDetector(sr, 1, max_phrase=max_phrase)
    ph, dis = [], []
    for i in range(0, len(x) - d.hop, d.hop):
        e = d.feed(x[i:i + d.hop])
        if e == "end":
            ph.append((d.phrase_audio(), d.floor, d.ended_by))
            d.rearm()
        elif e == "discarded":
            dis.append((d.last_discard, i / float(sr) - 1.0))
    return ph, dis


def _noise_gesture(sr, dur, amp=0.1, seed=2):
    import numpy as np
    t = np.arange(int(dur * sr)) / sr
    return amp * np.random.default_rng(seed).standard_normal(len(t)) * \
        np.minimum(1, t / 0.03) * np.minimum(1, (dur - t) / 0.05)


def _t20_noise(sr):
    """Steady noise with a clear entry that ends is a phrase; a fan (goes on)
    and a small rise of the room noise are not; moving noise always is."""
    import numpy as np
    res, ok = [], True
    for dur in (2.0, 4.0, 7.0):
        for amp in (0.1, 0.01):
            ph, _d = _live_phrases(sr, _noise_gesture(sr, dur, amp))
            good = len(ph) == 1 and abs(len(ph[0][0]) / float(sr) - dur - 0.4) < 0.1 and \
                decide(extract_features(ph[0][0], sr, ph[0][1]))["selected"] in ("markov", "paulstretch")
            ok &= good
            res.append("%g s at %.0f dBFS %s" % (dur, 20 * math.log10(amp), "ok" if good else "LOST"))
    ph, dis = _live_phrases(sr, _noise_gesture(sr, 40.0, 0.02))
    fan = not ph and len(dis) == 1 and dis[0][0] == "noise" and dis[0][1] < 8.5
    ph2, dis2 = _live_phrases(sr, _noise_gesture(sr, 20.0, 0.0068), room=0.002)   # +11 dB
    small = not ph2 and all(t < 2.5 for _k, t in dis2)
    hit = 0
    for k in range(10):
        r = np.random.default_rng(k)
        n = r.standard_normal(3 * sr)
        y, bl = np.zeros_like(n), int(0.25 * sr)
        import scipy.signal as ss
        for i in range(0, len(n), bl):
            fc = 500 + 5000 * r.random()
            b, a = ss.butter(2, [0.5 * fc / (sr / 2), min(0.95, 2.5 * fc / (sr / 2))], "band")
            y[i:i + bl] = ss.lfilter(b, a, n[i:i + bl])
        y = 0.6 * y + 0.4 * n
        hit += bool(_live_phrases(sr, 0.25 * y / np.abs(y).max(), seed=k + 50)[0])
    return ok and fan and small and hit == 10, (
        "%s; a 40 s fan: %d phrase(s), learned after %.1f s; small rise not answered %s; moving "
        "noise %d/10" % (", ".join(res), len(ph), dis[0][1] if dis else -1, small, hit))


def _t20_region(sr):
    """The features describe the gesture, not the pre-roll, the tail and the
    room; the audio itself keeps them."""
    import numpy as np
    t = np.arange(2 * sr) / sr
    tone = 0.12 * np.sin(2 * np.pi * 440 * t) * np.minimum(1, t / 0.03) * np.minimum(1, (2 - t) / 0.03)
    dyn, dev = [], []
    for room in (0.0002, 0.0007, 0.003, 0.006):
        p, fl, _e = _live_phrases(sr, tone, room)[0][0]
        F = extract_features(p, sr, fl)
        dyn.append(F["env_dyn_range_db"])
        dev.append(params_all(F, p, sr, 1, 1)["speeddev"]["deviation"])
        whole = abs(F["duration"] - len(p) / float(sr)) < 1e-6 and F["duration"] > 2.3
        if not whole or abs(F["region_dur"] - 2.0) > 0.08 or F["active_ratio"] < 0.95:
            return False, "region %.2f s, active %.2f" % (F["region_dur"], F["active_ratio"])
    p, fl, _e = _live_phrases(sr, tone * 0.25, 0.006)[0][0]               # 11 dB above the room
    quiet = extract_features(p, sr, fl)["region_dur"]
    if abs(quiet - 2.0) > 0.08 or extract_features(p, sr)["region_dur"] < 2.2:
        return False, "tone near the room noise: region %.2f s" % quiet
    same, n = 0, 0
    for name, x in synth_cases(sr).items():
        a = decide(extract_features(x, sr))
        p, fl, _e = _live_phrases(sr, x)[0][0]
        b = decide(extract_features(p, sr, fl))
        n += 1
        same += a["selected"] == b["selected"] == name and abs(a["scores"][name] - b["scores"][name]) < 0.1
    ok = max(dyn) < 1.0 and max(dev) - min(dev) < 0.03 and same == n
    return ok, ("steady tone in rooms from -74 to -44 dBFS: dynamics %s dB, speed deviation %s; six "
                "gestures: same choice and score played live as directly %d/%d" % (
                    "/".join("%.1f" % v for v in dyn), "/".join("%.3f" % v for v in dev), same, n))


def _t20_mask(sr):
    """A steady sound is active; pauses inside a phrase are not; the envelope
    does not rise at the two ends of a file."""
    import numpy as np
    t = np.arange(2 * sr) / sr
    x = 0.12 * np.sin(2 * np.pi * 440 * t)
    F = extract_features(x, sr)
    y = x.copy()
    y[int(0.8 * sr):int(1.2 * sr)] *= 0.002
    G = extract_features(y, sr)
    e = F["_env"]
    ok = F["active_ratio"] > 0.99 and abs(G["silence_ratio"] - 0.2) < 0.03 and e.max() - np.median(e) < 0.1
    return ok, "steady tone active %.2f; 0.4 s pause in 2 s: silence %.2f; ends %+.2f dB re the middle" % (
        F["active_ratio"], G["silence_ratio"], e.max() - np.median(e))


def _t20_pitch(sr):
    """60-4000 Hz within 10 cents (vs the exact frequency), glissandi across
    1200 Hz, low tones with a strong high partial stay low, noise unvoiced."""
    import numpy as np
    t = np.arange(int(1.2 * sr)) / sr
    worst, ok = 0.0, True
    for f in (60, 220, 880, 1150, 1210, 1500, 1800, 2500, 3520, 4000):
        for nh, ro in ((1, 1.0), (4, 0.5)):
            x = 0.1 * sum(ro ** k * np.sin(2 * np.pi * f * (k + 1) * t) for k in range(nh))
            F = extract_features(x, sr)
            if f > 1200:
                worst = max(worst, abs(1200 * math.log2(F["f0_median"] / f)))
            ok &= abs(1200 * math.log2(F["f0_median"] / f)) < 10 and F["voiced_ratio"] > 0.9
    g = []
    for lo, hi in ((900.0, 1800.0), (2000.0, 1000.0)):
        d = 2.5
        q = np.arange(int(d * sr)) / sr
        x = 0.1 * np.sin(2 * np.pi * np.cumsum(lo * (hi / lo) ** (q / d)) / sr)
        F = extract_features(x, sr)
        g.append(F["pitch_net_change_st"])
        ok &= abs(abs(g[-1]) - 11.0) < 1.0 and F["pitch_continuity"] > 0.95
    ok &= g[0] > 0 > g[1]
    x = 0.02 * sum(np.sin(2 * np.pi * 150 * k * t) for k in range(1, 6)) + 0.06 * np.sin(2 * np.pi * 1500 * t)
    low = extract_features(x, sr)["f0_median"]
    y = 0.02 * np.sin(2 * np.pi * 700 * t) + 0.1 * np.sin(2 * np.pi * 1400 * t)
    low2 = extract_features(y, sr)["f0_median"]
    vr = extract_features(0.1 * np.random.default_rng(1).standard_normal(sr), sr)["voiced_ratio"]
    ok &= abs(low - 150) < 2 and abs(low2 - 700) < 5 and vr < 0.05
    return ok, ("above 1200 Hz: max error %.1f cents; glissandi 900-1800 / 2000-1000 Hz: %+.1f / %+.1f st; "
                "150 Hz with a strong 10th partial: %.0f Hz; 700 Hz with a strong octave: %.0f Hz; noise "
                "voiced %.2f" % (worst, g[0], g[1], low, low2, vr))


def _t20_echo_click(sr):
    """Direct Echo of a held tone split at Max_phrase_s: no step at the ends,
    everything between the ramps identical to the recording."""
    import numpy as np
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        a = build_parser().parse_args(["serve", "--session", folder, "--script", "x", "--plugin-root",
                                       folder, "--force", "passthrough", "--sr", str(sr)])
        _configure_direct_echo(a)
        e = Engine(a, None)
        t = np.arange(14 * sr) / sr
        ph, _d = _live_phrases(sr, 0.2 * np.sin(2 * np.pi * 233.1 * t) *
                               np.minimum(1, t / 0.03) * np.minimum(1, (14 - t) / 0.03))
        raw = max(max(abs(p[0]), abs(p[-1])) for p, _f, _e in ph)
        worst, same = 0.0, True
        for p, _f, _e in ph:
            v, _t = e._make_voice(p[:, None].astype(np.float32), sr, "fg", "x")
            y = v.buf[:, 0]
            worst = max(worst, float(np.max(np.abs(np.diff(np.concatenate([[0], y, [0]]))))))
            k = int(0.003 * sr)
            same &= np.array_equal(y[k:-k], p[k:-k].astype(np.float32))
    natural = 0.2 * 2 * math.pi * 233.1 / sr
    return len(ph) == 2 and raw > 0.02 and worst < 2.5 * natural and same, (
        "%d parts; largest step %.4f (within the tone %.4f, unramped end %.3f); inside identical %s" %
        (len(ph), worst, natural, raw, same))


def _t20_crop(sr):
    """Paulstretch crop times refer to the file, although the analysis
    starts later in it."""
    import numpy as np
    t = np.arange(11 * sr) / sr
    x = np.concatenate([0.0003 * np.random.default_rng(1).standard_normal(2 * sr), np.where(
        t < 5, 0.1 * np.random.default_rng(2).standard_normal(len(t)), 0.1 * np.sin(2 * np.pi * 300 * t))])
    F = extract_features(x, sr, -70.0)
    a, b = most_stable_window(F, 6.0)
    return abs(F["region_start"] - 2.0) < 0.05 and abs(a - 7.0) < 0.15 and b <= F["duration"] + 1e-6, \
        "sound from 2 s, tone from 7 to 13 s: crop %.2f-%.2f s" % (a, b)


V0420_TESTS = [("noisy gestures", _t20_noise), ("analysis region", _t20_region),
               ("activity mask", _t20_mask), ("pitch above 1200 Hz", _t20_pitch),
               ("Direct Echo: click-free ends", _t20_echo_click),
               ("Paulstretch crop in file time", _t20_crop)]


# ---------------- v0.4.21 tests: a room that rumbles, and what is remembered ----------------
def _rumble(sr, n, seed, level_db=-67.3):
    """Room noise like the one of the first physical test of 0.4.20: mostly
    below 100 Hz; its 10 ms levels spread over ~10 dB (P10 -71, P95 -64)."""
    import numpy as np
    import scipy.signal as ss
    r = np.random.default_rng(seed)
    b, a = ss.butter(1, [30 / (sr / 2), 90 / (sr / 2)], "band")
    x = ss.lfilter(b, a, r.standard_normal(n + sr))[sr:]
    x = x / x.std() + 0.35 * r.standard_normal(n)
    t = np.arange(0, n / float(sr) + 2, 0.7)
    x = x * 10 ** (np.interp(np.arange(n) / float(sr), t, r.standard_normal(len(t))) / 20)
    return x / x.std() * 10 ** (level_db / 20)


def _t21_scene(sr, seed, lead):
    import numpy as np
    import scipy.signal as ss
    r = np.random.default_rng(seed)

    def ed(x, f):
        n = int(f * sr)
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
        return x

    def breath(d):
        b, a = ss.butter(1, [500 / (sr / 2), 6000 / (sr / 2)], "band")
        x = ss.lfilter(b, a, r.standard_normal(int(d * sr)))
        return ed(0.03 * x / x.std(), 0.15)

    def voice(f0, f1, d, amp):
        t = np.arange(int(d * sr)) / float(sr)
        ph = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / d)) / sr
        return ed(amp * sum(np.sin(k * ph) / k ** 2 for k in range(1, 7)), 0.1)
    items = [("markov", breath(2.2), 1.6), ("markov", breath(2.5), 1.8), ("markov", breath(2.5), 2.5),
             ("spiral", voice(500, 120, 5, 0.08), 4), ("spiral", voice(450, 110, 4, 0.05), 4),
             ("paulstretch", voice(116, 116.5, 11, 0.1), 40)]
    out, tab = [np.zeros(int(lead * sr))], []
    for name, x, gap in items:
        a = sum(map(len, out)) / float(sr)
        tab.append((a, a + len(x) / float(sr), name))
        out += [x, np.zeros(int(gap * sr))]
    y = np.concatenate(out)
    return y + _rumble(sr, len(y), seed + 5), tab


def _t21_room(sr):
    """Three breaths, two glissandi, a held tone, 40 s of silence in a
    rumbling room: every gesture its own phrase, nothing in the silence."""
    extra, n_hit = 0, {4: [0, 0], 1: [0, 0]}
    for seed, lead in ((0, 4), (10, 4), (20, 4), (30, 1), (40, 1)):
        y, tab = _t21_scene(sr, seed, lead)
        det, got = PhraseDetector(sr, 1), []
        for i in range(0, len(y) - det.hop, det.hop):
            if det.feed(y[i:i + det.hop]) == "end":
                a = det.phrase_audio()
                t1 = (i - det.hop * (len(det.buf) - det.phrase_end_index())) / float(sr)
                got.append((t1 - len(a) / float(sr), t1,
                            decide(extract_features(a, sr, det.noise_ref()))["selected"]))
                det.rearm()
        own = [[g for g in got if abs(g[0] - a) < 0.6 and -0.3 < g[1] - b < 1.3] for a, b, _n in tab]
        n_hit[lead][0] += sum(len(o) == 1 and (o[0][2] == n or (n, o[0][2]) == ("markov", "paulstretch")) for o, (_a, _b, n) in zip(own, tab))
        n_hit[lead][1] += len(tab)
        extra += sum(g[0] > tab[-1][1] + 0.5 for g in got)
    a, b = n_hit[4], n_hit[1]
    return a[0] == a[1] and b[0] >= b[1] - 2 and extra == 0, (
        "gestures that are a phrase of their own, with the expected transformation: %d/%d after 4 s of "
        "room, %d/%d when played after 1 s; %d phrase(s) in 5 silences of 40 s" % (*a, *b, extra))


def _t21_even(sr):
    """Even room noise: the thresholds are those of 0.4.20; a rumbling room
    raises them by a few dB only; a crescendo does not raise its own."""
    import numpy as np
    r = np.random.default_rng(3)
    d = PhraseDetector(sr, 1)
    _x = [d.feed(b) for b in np.split(0.0014 * r.standard_normal(1500 * d.hop), 1500)]
    same = d.base_thresholds() == (d.floor + 9.0, d.floor + 5.0)
    q = PhraseDetector(sr, 1)
    _x = [q.feed(b) for b in np.split(_rumble(sr, 1500 * q.hop, 4), 1500)]
    on, off = q.base_thresholds()
    up = on - max(q.floor + 9.0, -65.0)
    n = 300 * d.hop
    sp, cr = d.spread, None
    y = 0.0014 * r.standard_normal(n) + 0.1 * (np.arange(n) / float(n)) ** 3 * \
        np.sin(2 * np.pi * 300 * np.arange(n) / sr)
    for i in range(300):
        if d.feed(y[i * d.hop:(i + 1) * d.hop]) == "onset":
            cr = i * d.hop_s
    return same and 0.5 < up <= 5.0 and off < on and cr is not None and abs(d.spread - sp) < 0.5, (
        "even noise: thresholds unchanged %s (spread %.1f dB); rumble: floor %.1f, end %.1f, start "
        "%.1f dBFS (+%.1f dB); crescendo found at %.2f s, spread %+.1f dB" % (
            same, sp, q.floor, off, on, up, cr or -1, d.spread - sp))


def _t21_store(sr):
    """Real engine: leakage and near-noise phrases are answered, but neither
    they nor the answers made from them are remembered; quiet playing is."""
    import numpy as np
    n = int(1.2 * sr)
    mic, res = 0.0003 * np.random.default_rng(5).standard_normal(9 * sr), {}
    tone = np.sin(2 * np.pi * 330 * np.arange(n) / sr)
    ramp = np.minimum(1, np.minimum(np.arange(n), np.arange(n)[::-1]) / (0.03 * sr))
    mic[2 * sr:2 * sr + n] += 0.0018 * tone * ramp                        # 4 dB above the start threshold
    mic[5 * sr:5 * sr + n] += 0.012 * tone * ramp                         # quiet playing
    out = np.zeros((len(mic), 2))
    e, jobs = _sim_run(sr, "adaptive", out, mic, memory=True)
    seen = []
    for name, amp, contam in (("loud", 0.1, 0.0), ("leakage", 0.1, 0.8)):
        j = Job(50 + len(seen), (amp * tone * ramp).astype(np.float32)[:, None], sr, {"onset": 0.0, "end": 1.0})
        j.contam, j.contam_state = contam, "heavy" if contam else "clean"
        seen.append((name, j))
    e.session = _mk_tmp()
    try:
        for name, j in seen:
            before = len(e.memory.items["A"])
            e._think(j)
            j.kind, j.answer, j.answer_sr, j.used = "transform", j.audio, sr, "markov"
            q0 = e.b_q.qsize()
            e._remember_answer(j)
            j.kind = "recall_transform"          # made from a stored sound: may be remembered
            q1 = e.b_q.qsize()
            e._remember_answer(j)
            res[name] = (len(e.memory.items["A"]) - before, q1 - q0, e.b_q.qsize() - q1)
    finally:
        shutil.rmtree(e.session, ignore_errors=True)
    det = [j["no_store"] for j in jobs]
    ok = res == {"loud": (1, 1, 1), "leakage": (0, 0, 1)} and len(jobs) == 2 and \
        bool(det[0]) and not det[1]
    return ok, "stored in A, B, B from a corpus sound: %s; detector: faint phrase '%s', quiet playing '%s'" % (
        res, *(det + ["?", "?"])[:2])


def _mk_tmp():
    import tempfile
    return tempfile.mkdtemp(prefix=SESSION_PREFIX + "selftest_")


def _t22_spiral(sr):
    """The pitch range sent to Spiral contains the pitch of the phrase, is as
    before for low sounds, and the Praat script does not narrow it."""
    import re
    import numpy as np
    t = np.arange(2 * sr) / float(sr)
    ok, txt = True, []
    for f0, f1 in ((110, 220), (400, 200), (1100, 2200), (1700, 1400), (3900, 2800)):
        x = 0.1 * np.sin(2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / 2.0)) / sr)
        F = extract_features(x, sr)
        p = params_all(F, x, sr, 1, 1)["spiral"]
        ok &= p["floor"] < min(f0, f1) and p["ceiling"] > max(f0, f1) and \
            p["ceiling"] >= 2 * p["floor"] - 0.2
        if max(f0, f1) < 570:
            old = clamp(0.7 * F["f0_p5"], 50.0, 400.0)
            ok &= p["floor"] == round(old, 1) and \
                p["ceiling"] == round(clamp(1.5 * F["f0_p95"], 2 * old, 1200.0), 1)
        txt.append("%d-%d Hz: %.0f..%.0f" % (f0, f1, p["floor"], p["ceiling"]))
    here = os.path.dirname(os.path.abspath(__file__))
    name, praat = "AudioTools_CallResponse.praat", "Praat script not found next to this file"
    for d in (here, os.path.join(here, os.pardir, "Vector Chain")):
        if os.path.isfile(os.path.join(d, name)):
            with open(os.path.join(d, name), "rb") as fh:
                src = fh.read().decode("utf-8", "replace")
            hi = [float(m) for m in re.findall(r'"p_spiral_(?:floor|ceiling)", \d+, \d+, (\d+)', src)]
            ok &= hi == [SPIRAL_FLOOR_MAX, SPIRAL_CEIL_MAX]
            praat = "limits in the Praat script %s" % hi
            break
    return ok, "; ".join(txt) + "; " + praat


# The 29 gestures (flute, December 2026) labelled by the performer: his first
# choice and the measured features.
LABELLED_KEYS = (
    "voiced_ratio hnr_db f0_std_st onset_rate silence_ratio "
    "pitch_range_st env_peak_rate env_dyn_range_db flatness spectral_variability "
    "mds_segments mds_timbre_spread pitch_monotonicity pitch_continuity pitch_net_change_st "
    "pitch_breaks_per_s env_peaks env_complexity perc_char groove_events "
    "density_cv density_trend transient_strength_db groove_types duration "
    "markov_grains_80ms voiced_frames mds_seg_median_dur note_rate held_ratio "
    "region_dur mds_legato_segments ").split()
LABELLED = [
    ("paulstretch",
     "1 23.7 0.0655 3.29 0 0.223 0.173 4.31 5.41e-05 0.596 1 0 0.553 1 -0.0494 0 1 "
     "0.303 0.000973 40 0.38 0.105 0.577 1 5.86 145 576 5.86 0 0.269 5.78 0 "),
    ("paulstretch",
     "1 29 0.0682 2.97 0 0.229 0.541 6.64 2.91e-05 0.526 1 0 0.495 1 0.0675 0 4 "
     "0.458 0.00262 36 0.298 0 2.12 1 7.58 188 737 7.46 0 0.186 7.4 6 "),
    ("paulstretch",
     "1 21.5 0.0391 0.75 0 0.152 0.15 3.36 4.88e-05 0.539 1 0 0.517 1 -0.00955 0 1 "
     "0.324 0.00399 46 1.56 1.2 0.219 1 6.83 169 664 6.7 0 0.239 6.67 0 "),
    ("paulstretch",
     "1 25.7 0.0731 1.98 0.108 0.274 0.132 19.8 3.29e-05 0.65 1 0 0.487 0.987 "
     "-0.0888 0.265 1 0.218 0.0012 40 1 -1.47 0.672 1 7.83 194 672 7.71 0 0.235 7.56 "
     "2 "),
    ("paulstretch",
     "0.998 25 0.0623 0.246 0 0.264 0.246 16.2 1.74e-05 0.636 1 0 0.572 1 -0.178 0 1 "
     "0.378 0.00405 22 0 0 14.3 1 4.55 112 402 4.28 0 0.264 4.06 3 "),
    ("spiral",
     "1 31 0.297 0.223 0 0.969 0.223 8.44 1.46e-05 1.06 1 0 0.51 1 -0.0554 0 2 0.306 "
     "0.00979 53 0 0 9.26 1 9.12 226 895 9.01 0.223 0.264 8.98 5 "),
    ("markov",
     "0.996 20.8 6.04 4.12 0 19.2 0.412 13.2 3.69e-05 2.04 1 0 0.977 1 19.2 0.823 1 "
     "0.569 0.00352 19 0.853 1.6 1.75 1 2.64 64 239 2.51 6.58 0.476 2.43 2 "),
    ("markov",
     "1 18.8 6.23 5.36 0 18.7 0.446 13.3 3.09e-05 2.29 1 0 0.955 1 -8.14 0.446 1 "
     "0.704 0.00216 21 0.47 -1.67 2.16 1 2.39 58 221 2.29 8.48 0.352 2.24 0 "),
    ("markov",
     "0.998 24.6 6.34 2.39 0 20 0.342 13.2 3.27e-05 2.32 1 0 0.951 1 20 0.171 2 "
     "0.472 0.00246 49 0.834 1.43 0.964 1 6 149 581 5.89 3.59 0.618 5.85 3 "),
    ("markov",
     "1 18.6 8.03 5.22 0 24.1 0.522 12.6 8.6e-05 2.82 1 0 0.988 1 -24.1 0.261 2 "
     "0.524 0.00146 36 0.255 0.2 0.0547 1 4.01 99 380 3.9 6.27 0.472 3.83 3 "),
    ("mds",
     "0.991 24.7 6.99 0.703 0 19 0.351 11.3 5.36e-05 2.56 1 0 0.667 1.01 19 1.05 2 "
     "0.356 0.00418 38 0.516 0 5.77 1 5.9 146 561 5.78 0.703 0.265 5.69 2 "),
    ("mds",
     "0.986 21.6 8.01 0.839 0.00675 22.3 0.503 12.4 6.44e-05 2.63 1 0 0.874 0.936 "
     "-22.2 1.34 3 0.494 0.0134 32 0.715 -0.4 -0.711 1 6.28 156 581 6.18 1.17 0.536 "
     "5.96 3 "),
    ("spiral",
     "1 16 0.749 6.61 0 2.08 0.367 8.56 2.57e-05 0.608 1 0 0.505 1 1.35 0 2 0.494 "
     "0.00103 53 0.339 0.333 -0.575 1 5.59 138 542 5.47 8.99 0.359 5.45 0 "),
    ("spiral",
     "1 21 0.446 5.02 0.00241 1.21 0.239 9.46 2.69e-05 0.76 1 0 0.5 1 0.215 0 1 "
     "0.408 0.00103 37 0.354 0.667 0.0902 1 4.36 107 414 4.23 8.85 0.349 4.18 3 "),
    ("groove",
     "0.931 30.3 0.0301 3.39 0 0.215 1.69 24.8 1.03e-05 0.856 1 0 0.818 1 -0.208 0 1 "
     "1.81 0.00823 2 0 0 14 1 0.668 15 54 0.56 0 0.26 0.59 0 "),
    ("groove",
     "0.935 32.1 0.0344 3.17 0 0.165 1.59 24.8 5.13e-06 0.967 1 0 0.825 1 -0.18 0 1 "
     "1.74 0.00743 1 0 0 24 1 0.7 16 58 0.6 0 0.333 0.63 0 "),
    ("groove",
     "0.974 21.6 0.0631 10.3 0.0498 0.218 2.45 16.7 7.66e-05 0.575 1 0 0.494 0.989 "
     "-0.124 0.98 5 1.09 0.00644 23 0.0734 0.0952 4.36 1 2.16 52 186 2.06 0 0.198 "
     "2.04 3 "),
    ("groove",
     "0.99 21.4 0.0746 9.22 0 0.251 3.4 13.9 3.35e-05 0.687 1 0 0.511 1 0.097 0 7 "
     "1.75 0.0301 23 0.0734 -0.316 6.82 1 2.19 53 201 2.08 0 0.213 2.06 3 "),
    ("groove",
     "0.986 17 0.83 9.81 0 0.245 4.67 14.5 0.000232 0.537 1 0 0.499 1 -0.155 0.467 "
     "10 2.07 0.0538 25 0.0471 -0.286 7.87 1 2.24 54 208 2.13 0 0.167 2.14 3 "),
    ("groove",
     "0.977 15.4 2.68 7.08 0.0224 5.06 3.1 16.3 0.000459 0.637 1 0 0.506 1.03 11.9 "
     "0.442 7 1.6 0.0263 26 0.166 -0.25 5.17 1 2.4 58 213 2.29 0.442 0.185 2.26 3 "),
    ("groove",
     "0.781 14.1 6.21 6.12 0.0824 20.3 3.44 32.4 0.000266 1.68 8 3.33 0.873 0.337 "
     "-8.19 4.4 18 2.22 0.1 24 0.336 -0.875 9.57 1 5.27 130 374 0.191 2.87 0.457 "
     "5.23 0 "),
    ("paulstretch",
     "0.976 24.5 4.96 2.82 0.0566 0.569 0.565 18.1 1.69e-05 1.27 3 5.68 0.521 0.643 "
     "-0.247 0.565 3 0.407 0.00675 32 0.217 0.133 0.329 1 5.39 133 488 1.66 0.188 "
     "0.315 5.31 0 "),
    ("paulstretch",
     "0.984 20.1 7.66 0.798 0.00915 24.1 0.57 12 0.00145 2.94 1 0 0.453 0.685 24 "
     "1.03 5 0.433 0.0115 48 1.72 1.43 3.07 1 8.92 221 852 8.82 0.684 0.355 8.77 3 "),
    ("mds",
     "0.925 15.2 7.93 1.21 0.103 32.4 0.909 41.4 0.000277 1.64 2 3.52 0.572 0.586 "
     "6.73 3.33 3 1.06 0.0123 18 0.894 0 14.4 1 3.35 82 273 1.38 0.909 0.244 3.3 3 "),
    ("markov",
     "0.934 18 3.26 3.7 0 12.1 0.926 16.4 0.000676 0.712 1 0 0.297 1 11.8 0.926 1 "
     "0.959 0.00444 6 0 0 5.76 1 1.17 28 99 1.06 0.926 0.242 1.08 2 "),
    ("paulstretch",
     "0.229 5.59 0.0885 2.54 0 0.35 0.362 10.4 0.00679 0.516 1 0 0.527 0.651 -0.0672 "
     "2.17 1 0.506 0.00725 29 0.533 0.286 1.7 1 2.84 70 63 2.84 0 0.153 2.76 3 "),
    ("paulstretch",
     "0 -4.59 0 0.469 0 0 0.469 12.8 0.0431 0.4 1 0 0 0 0 0 1 0.433 0.0118 19 0 0 "
     "4.84 1 2.22 54 0 2.22 0 0 2.13 0 "),
    ("groove",
     "0.197 -1.47 0.00475 2.99 0 0.0451 1.49 25.4 0.0138 1.06 1 0 1 1 -0.0451 0 1 "
     "1.74 0.18 4 0 0 12.9 1 0.74 17 13 0.64 0 0 0.67 0 "),
    ("groove",
     "0.683 10.9 2.9 2.48 0.568 6.93 2.48 51.5 0.000543 1.34 3 2.71 0.549 0.338 "
     "-0.289 2.48 6 4.03 0.451 5 0.172 0 44.7 1 2.5 61 71 0.12 1.65 0.576 2.42 0 "),
]


def _t50_labels(sr):
    """The choice agrees with the performer's own first choice."""
    ok, bad, tab = 0, [], {}
    for lab, row in LABELLED:
        F = dict(zip(LABELLED_KEYS, [float(v) for v in row.split()]))
        got = decide(F)["selected"]
        tab.setdefault(lab, [0, 0])
        tab[lab][1] += 1
        tab[lab][0] += got == lab
        ok += got == lab
        if got != lab:
            bad.append("%s->%s" % (lab, got))
    return ok >= 27, "%d/%d (%s); different: %s" % (
        ok, len(LABELLED), ", ".join("%s %d/%d" % (k, a, b) for k, (a, b) in sorted(tab.items())),
        ", ".join(bad) or "none")


def _t50_kinds(sr):
    """Scale, glissando, slow leaps, trill, held tone, repeated tone, even and
    changing noise - synthetic, through the whole analysis."""
    import numpy as np
    r = np.random.default_rng(1)

    def tone(st, dur, amp=None):                 # st = semitones above 300 Hz, 10 ms grid
        n = int(dur * sr)
        t = np.arange(n) / float(sr)
        f = 300.0 * 2 ** (np.interp(t, np.arange(len(st)) * 0.01, st) / 12)
        a = np.minimum(1, np.minimum(t, dur - t) / 0.03)
        if amp is not None:
            a = a * np.interp(t, np.arange(len(amp)) * 0.01, amp)
        ph = 2 * np.pi * np.cumsum(f) / sr
        return 0.1 * a * (np.sin(ph) + 0.4 * np.sin(2 * ph)) + 0.0003 * r.standard_normal(n)
    g = np.arange(300)
    noise = 0.05 * r.standard_normal(3 * sr) * np.minimum(1, np.minimum(np.arange(3 * sr),
                                                          np.arange(3 * sr)[::-1]) / (0.05 * sr))
    dips = np.where(np.arange(400) % 100 < 8, 0.15, 1.0)
    cases = [("markov", "scale", tone(np.floor(g / 15.0), 3.0)),
             ("spiral", "glissando", tone(g / 15.0, 3.0)),
             ("mds", "slow leaps", tone(np.repeat([0.0, 7.0, 3.0, 12.0], 100), 4.0, dips)),
             ("", "the same without any dips (MDS cannot separate it)",
              tone(np.repeat([0.0, 7.0, 3.0, 12.0], 100), 4.0)),
             ("spiral", "trill", tone(np.where(g % 16 < 8, 0.0, 2.0), 3.0)),
             ("paulstretch", "held tone", tone(0.0 * g, 3.0)),
             ("groove", "repeated tone", tone(0.0 * g, 3.0, np.exp(-(g % 25) / 7.0))),
             ("paulstretch", "even noise", noise)]
    got = [(want, name, decide(extract_features(x, sr))["selected"]) for want, name, x in cases]
    return all(w == s or (not w and s not in ("mds", "passthrough")) for w, _n, s in got), ", ".join("%s: %s" % (n, s) for _w, n, s in got)


def _t50_pause(sr):
    """A breath between two loud tones (30 dB above the room, 45 dB below the
    playing) separates them; a diminuendo of 30 dB does not end a phrase."""
    import numpy as np
    r = np.random.default_rng(3)
    t = np.arange(2 * sr) / float(sr)
    e = np.minimum(1, np.minimum(t, 2 - t) / 0.03)
    loud = 0.3 * np.sin(2 * np.pi * 440 * t) * e
    breath = 0.0012 * r.standard_normal(int(1.2 * sr))
    ph, _d = _live_phrases(sr, np.concatenate([loud, breath, loud]), room=0.0003)
    dim = 0.3 * np.sin(2 * np.pi * 440 * np.arange(6 * sr) / sr) * \
        10 ** (-np.linspace(0, 30, 6 * sr) / 20)
    p2, _d = _live_phrases(sr, dim, room=0.0003)
    n2 = len(p2[0][0]) / float(sr) if p2 else 0.0
    return len(ph) == 2 and len(p2) == 1 and n2 > 6.0, (
        "tone - breath - tone: %d phrases; diminuendo of 30 dB: %d phrase of %.1f s" % (len(ph), len(p2), n2))


V0500_TESTS = [("agreement with the labelled gestures", _t50_labels),
               ("kinds of gesture", _t50_kinds),
               ("breath between gestures", _t50_pause)]
V0422_TESTS = [("Spiral: pitch range of high sounds", _t22_spiral)]
V0421_TESTS = [("rumbling room: phrases end, silence is silent", _t21_room),
               ("room thresholds", _t21_even),
               ("what is remembered", _t21_store)]


# ============================================================
# v0.3.0 SONIC MEMORY
#   Three in-RAM corpora (A live phrases, B processed responses, C preloaded
#   reference), a normalised nearest-neighbour retrieval layer with a
#   second-stage contour comparison, and the Transform / Recall /
#   Recall + Transform decision layer.  The v0.2 classifier is not changed:
#   it is consulted for the live phrase and, for Recall + Transform, for the
#   RETRIEVED audio.  Nothing here touches the disk except reading the
#   user's Corpus C files (read-only).
# ============================================================
CORPUS_NAMES = {"A": "Live", "B": "Processed", "C": "Preloaded"}
SIM_MODES = {
    # group weights; "_contour" = share of the second-stage contour distance
    "hybrid": {"timbre": 0.35, "pitch": 0.20, "rhythm": 0.20, "envelope": 0.20,
               "duration": 0.05, "_contour": 0.25, "_contours": ("pitch", "env")},
    "timbre": {"timbre": 1.0, "_contour": 0.0, "_contours": ()},
    "pitch": {"pitch": 1.0, "_contour": 0.40, "_contours": ("pitch",)},
    "rhythm": {"rhythm": 0.85, "duration": 0.15, "_contour": 0.0, "_contours": ()},
    "envelope": {"envelope": 1.0, "_contour": 0.40, "_contours": ("env",)},
}
SIM_MODES["contrast"] = SIM_MODES["hybrid"]
# Prior spreads per descriptor dimension: blended with the corpus spread so
# that z-scores are meaningful even with only a few items in memory.
GROUP_PRIOR = {
    "timbre": [8.0] + [3.0] * 11 + [0.35, 0.5, 0.5, 6.0],
    "pitch": [0.25, 0.8, 4.0, 3.0, 4.0, 0.2, 0.2],
    "rhythm": [1.0, 0.4, 0.3, 0.5, 4.0, 0.25, 0.15, 0.5],
    "envelope": [5.0, 0.6, 0.25, 5.0, 0.15],
    "duration": [0.5],
}
SIM_SCALE = 0.8                  # similarity = exp(-SIM_SCALE * distance)
IDENTITY_SIM = 0.97              # a Praat result this close to its source is not stored
DUPLICATE_SIM = 0.995            # a stored sound this close to the phrase is the same
                                 #   recording (e.g. re-captured playback): never recalled
CONTOUR_BINS = 32


def _contour(values, valid, bins=CONTOUR_BINS):
    import numpy as np
    out = np.full(bins, np.nan)
    n = len(values)
    if n == 0:
        return out
    edges = np.linspace(0, n, bins + 1).astype(int)
    for b in range(bins):
        seg = values[edges[b]:max(edges[b + 1], edges[b] + 1)]
        ok = valid[edges[b]:max(edges[b + 1], edges[b] + 1)]
        if ok.any():
            out[b] = float(np.mean(seg[ok]))
    return out


def memory_descriptor(F):
    """Retrieval descriptor from the v0.2 feature set (+ private arrays).
    Groups of raw values (NaN = not measurable, e.g. pitch of noise) and two
    32-point contours: pitch in semitones around the phrase median, and the
    envelope in dB below its peak."""
    import numpy as np
    voiced = F.get("voiced_frames", 0) >= 20
    nan = float("nan")
    cen = max(F["centroid_mean"], 20.0)
    timbre = list(np.asarray(F.get("_mfcc_mean", np.zeros(12)), float)[:12])
    timbre += [math.log(cen), math.log10(F["flatness"] + 1e-4),
               F["spectral_variability"], clamp(F["hnr_db"], -10.0, 35.0)]
    if voiced:
        pitch = [F["voiced_ratio"], math.log2(max(nz(F["f0_median"], 100.0), 20.0)),
                 F["pitch_range_st"], F["pitch_slope_st_s"], F["pitch_net_change_st"],
                 F["pitch_monotonicity"], F["pitch_continuity"]]
    else:
        pitch = [F["voiced_ratio"]] + [nan] * 6
    rhythm = [F["onset_rate"], F["ioi_cv"], F["density_cv"], F["density_trend"],
              F["transient_strength_db"], F["perc_char"], F["silence_ratio"],
              math.log(F["ioi_median"]) if F["ioi_median"] > 0 else nan]
    envelope = [F["env_dyn_range_db"], F["env_peak_rate"], F["env_complexity"],
                F["energy_slope_db_s"], F["active_ratio"]]
    duration = [math.log(max(F.get("region_dur", F["duration"]), 0.05))]
    f0 = np.asarray(F.get("_f0", np.array([])), float)
    pc = np.full(CONTOUR_BINS, np.nan)
    if voiced and len(f0):
        ok = ~np.isnan(f0)
        st = np.where(ok, 12 * np.log2(np.where(ok, f0, 100.0) / 100.0), 0.0)
        med = float(np.median(st[ok])) if ok.any() else 0.0
        pc = _contour(st - med, ok)
    env = np.asarray(F.get("_env", np.array([])), float)
    ec = np.full(CONTOUR_BINS, np.nan)
    if len(env):
        rel = np.maximum(env - env.max(), -40.0)
        ec = _contour(rel, np.ones(len(rel), bool))
    g = {k: np.asarray(v, float) for k, v in (("timbre", timbre), ("pitch", pitch),
                                             ("rhythm", rhythm), ("envelope", envelope),
                                             ("duration", duration))}
    return {"groups": g, "pitch_contour": pc, "env_contour": ec, "voiced": voiced}


INFLUENCE_HALF_LIFE_S = 45.0   # v0.4.8: an earlier phrase's influence halves every 45 s


class _DescOnly:
    """v0.4.9: a bare descriptor holder, so SonicMemory.similarity can
    compare two phrases that are not memory items."""
    __slots__ = ("desc",)

    def __init__(self, desc):
        self.desc = desc
INFLUENCE_GATE = (0.30, 0.60)  # v0.4.8: similarity to the last phrase -> 0 .. full influence


def influence_gate(sim):
    """v0.4.8 coherence gating: an earlier phrase influences only as far as
    it resembles the last one.  Below 0.30 nothing (a new idea starts a new
    history), above 0.60 fully, linear in between."""
    lo, hi = INFLUENCE_GATE
    return clamp((sim - lo) / (hi - lo), 0.0, 1.0)


def trend_descriptor(last, prev, amount=1.0):
    """v0.4.8: a descriptor extrapolated from `prev` to `last`:
    groups = last + amount * (last - prev) (a NaN in either stays NaN, i.e.
    'not measurable'); contours and voicing are those of `last`."""
    import numpy as np
    g = {}
    for k, v in last["groups"].items():
        d = np.asarray(v, float) - np.asarray(prev["groups"][k], float)
        g[k] = np.asarray(v, float) + amount * d
    return {"groups": g, "pitch_contour": last["pitch_contour"],
            "env_contour": last["env_contour"], "voiced": last["voiced"]}


def influence_queries(history, now, depth, decay, trend_weight, last_desc, gate=None):
    """v0.4.8: the weighted extra queries for retrieval.  history = list of
    (phrase id, desc, time) of the PREVIOUS phrases, newest last.  Returns
    [(desc, weight, label, phrase id)]: earlier phrases k = 1..depth-1 with
    weight decay^k * 0.5^(age / half-life), plus the trend query.
    gate(desc) -> 0..1 (coherence with the last phrase) multiplies each
    earlier phrase's weight; the trend uses the previous phrase's gate."""
    out = []
    prev = list(history)[::-1][:max(0, int(depth) - 1)]
    gates = [1.0 if gate is None else gate(d) for pid, d, t in prev]
    for k, (pid, d, t) in enumerate(prev, 1):
        w = (decay ** k) * 0.5 ** (max(0.0, now - t) / INFLUENCE_HALF_LIFE_S) * gates[k - 1]
        if w >= 0.02:
            out.append((d, w, "-%d" % k, pid))
    if trend_weight > 0 and prev:
        pid, d, t = prev[0]
        w = trend_weight * 0.5 ** (max(0.0, now - t) / INFLUENCE_HALF_LIFE_S) * gates[0]
        if w >= 0.02:
            out.append((trend_descriptor(last_desc, d), w, "trend", None))
    return out


class CorpusItem:
    """One sound in memory.  audio may be None for a Corpus C segment kept
    on demand: get_audio() re-reads it from the ORIGINAL file (read-only)."""

    def __init__(self, iid, corpus, audio, sr, F, desc, info, t, provenance):
        self.id = iid
        self.corpus = corpus
        self.audio = audio
        self.sr = sr
        self.duration = F["duration"]
        self.F = F
        self.desc = desc
        self.info = info                       # v0.2 decision for THIS audio
        self.t = t
        self.p = dict(provenance)              # root, parent, method, generation, source
        self.gesture = info["selected"]
        self.recalls = 0
        self.src = None                        # (path, start, stop) for C on demand

    @property
    def generation(self):
        return self.p.get("generation", 0)

    @property
    def root(self):
        return self.p.get("root", self.id)

    def get_audio(self):
        if self.audio is not None:
            return self.audio
        import soundfile as sf
        path, start, stop = self.src
        a, sr = sf.read(path, start=start, stop=stop, dtype="float32", always_2d=True)
        return a

    def ram_seconds(self):
        return 0.0 if self.audio is None else len(self.audio) / float(self.sr)


class SonicMemory:
    """Owns the three corpora.  Used from ONE thread only (the engine's brain
    worker), so it needs no locks; the status writer reads plain counters."""

    def __init__(self, cfg, seed, log=None):
        import random
        self.cfg = cfg
        self.rng = random.Random(seed)
        self.seed = seed
        self.items = {"A": [], "B": [], "C": []}
        self.next = {"A": 1, "B": 1, "C": 1}
        self.recall_history = collections.deque(maxlen=max(0, int(cfg.get("cooldown", 4))))
        self.log = log or (lambda *a, **k: None)
        self.t0 = time.time()
        self.evicted = 0

    # ---------------- bookkeeping ----------------
    def counts(self):
        return {k: len(v) for k, v in self.items.items()}

    def ram_seconds(self):
        return sum(it.ram_seconds() for v in self.items.values() for it in v)

    def all_items(self):
        return self.items["A"] + self.items["B"] + self.items["C"]

    def find(self, iid):
        for v in self.items.values():
            for it in v:
                if it.id == iid:
                    return it
        return None

    def new_id(self, corpus):
        i = self.next[corpus]
        self.next[corpus] += 1
        return "%s%04d" % (corpus, i)

    def add(self, item):
        self.items[item.corpus].append(item)
        self.enforce_limits()
        return item

    def enforce_limits(self):
        c = self.cfg
        while len(self.items["A"]) > c["max_live"]:
            self._evict(self.items["A"][0], "live corpus limit")
        while len(self.items["B"]) > c["max_processed"]:
            self._evict(self.items["B"][0], "processed corpus limit")
        budget = 60.0 * c["max_ram_min"]
        while self.ram_seconds() > budget:
            loaded_c = [it for it in self.items["C"] if it.audio is not None and it.src]
            if loaded_c:                                  # C audio is re-loadable
                loaded_c[0].audio = None
                continue
            ab = self.items["A"] + self.items["B"]
            if not ab:
                break
            self._evict(min(ab, key=lambda it: it.t), "audio memory limit")

    def _evict(self, item, why):
        self.items[item.corpus].remove(item)
        item.audio = None
        self.evicted += 1
        self.log("memory: evicted %s (%s)" % (item.id, why))

    def clear(self):
        for v in self.items.values():
            for it in v:
                it.audio = None
                it.F = None
            v.clear()

    # ---------------- weights ----------------
    def corpus_weights(self, progress):
        """Manual weights, optionally shaped by the evolving-memory curve.
        The curve only MULTIPLIES: a corpus switched off or weighted 0 by the
        performer can never be brought back by the adaptive strategy."""
        c = self.cfg
        w = {"A": c["w_live"] if c["use_A"] else 0.0,
             "B": c["w_processed"] if c["use_B"] else 0.0,
             "C": c["w_preloaded"] if c["use_C"] else 0.0}
        if c.get("evolving"):
            p = clamp(progress, 0.0, 1.0)
            shape = {"C": 0.15 + (1 - p) ** 2, "A": 0.15 + 4 * p * (1 - p), "B": 0.15 + p ** 2}
            w = {k: w[k] * shape[k] for k in w}
        return w

    # ---------------- similarity ----------------
    def _scales(self, pool, qdesc):
        import numpy as np
        sc = {}
        for gname, prior in GROUP_PRIOR.items():
            rows = [it.desc["groups"][gname] for it in pool] + [qdesc["groups"][gname]]
            M = np.vstack(rows)
            with np.errstate(all="ignore"):
                sd = np.nanstd(M, axis=0) if len(rows) > 2 else np.zeros(M.shape[1])
            sd = np.where(np.isnan(sd), 0.0, sd)
            sc[gname] = np.sqrt(sd ** 2 + np.asarray(prior, float) ** 2)
        return sc

    @staticmethod
    def group_distance(a, b, scale):
        import numpy as np
        d = (a - b) / scale
        ok = ~np.isnan(d)
        if not ok.any():
            return None
        return float(np.sqrt(np.mean(d[ok] ** 2)))

    @staticmethod
    def contour_distance(qd, it, which):
        import numpy as np
        out = []
        if "pitch" in which:
            a, b = qd["pitch_contour"], it.desc["pitch_contour"]
            ok = ~np.isnan(a) & ~np.isnan(b)
            if ok.sum() >= 8:
                out.append(float(np.mean(np.abs(a[ok] - b[ok]))) / 3.0)
        if "env" in which:
            a, b = qd["env_contour"], it.desc["env_contour"]
            ok = ~np.isnan(a) & ~np.isnan(b)
            if ok.sum() >= 8:
                out.append(float(np.mean(np.abs(a[ok] - b[ok]))) / 6.0)
        return (sum(out) / len(out)) if out else None

    def similarity(self, qdesc, items, mode, scales=None):
        """[(item, sim, distance)] for every item, best first."""
        import math as _m
        if mode == "pitch" and not qdesc["voiced"]:
            # an unpitched phrase has no pitch gesture to compare: in PITCH
            # mode two noises would look identical (only the voiced ratio
            # is measurable), so such a query is ranked with HYBRID weights
            mode = "hybrid"
        W = SIM_MODES.get(mode, SIM_MODES["hybrid"])
        scales = scales or self._scales(items, qdesc)
        res = []
        for it in items:
            num = den = 0.0
            for gname, w in W.items():
                if gname.startswith("_") or w <= 0:
                    continue
                d = self.group_distance(qdesc["groups"][gname], it.desc["groups"][gname],
                                        scales[gname])
                if d is None:
                    continue
                if gname == "pitch" and (qdesc["voiced"] != it.desc["voiced"]):
                    d += 0.5                          # pitched vs unpitched
                num += w * d
                den += w
            dist = num / den if den > 0 else 3.0
            res.append([it, dist])
        res.sort(key=lambda r: r[1])
        wc = W.get("_contour", 0.0)
        if wc > 0:                                    # second stage, bounded
            for r in res[:max(15, 3 * self.cfg.get("candidates", 5))]:
                dc = self.contour_distance(qdesc, r[0], W["_contours"])
                if dc is not None:
                    r[1] = (1 - wc) * r[1] + wc * dc
            res.sort(key=lambda r: r[1])
        return [(it, _m.exp(-SIM_SCALE * d), d) for it, d in res]

    # ---------------- retrieval ----------------
    def retrieve(self, qdesc, exclude_ids=(), exclude_roots=(), progress=0.0, k=None,
                 influences=()):
        """Ranked qualified candidates and a weighted-random choice.
        Returns (choice or None, ranked list of dicts, reason).
        v0.4.8 influences = [(desc, weight, ...)]: extra weighted queries
        (earlier phrases, trend).  A sound's similarity becomes the weighted
        mean over the last phrase (weight 1) and these; the duplicate guard
        keeps using the last phrase alone.  No influences = v0.4.7."""
        c = self.cfg
        k = k or c.get("candidates", 5)
        mode = c.get("sim_mode", "hybrid")
        weights = self.corpus_weights(progress)
        pool = [it for corp in ("A", "B", "C") if weights[corp] > 0 for it in self.items[corp]]
        if not pool:
            return None, [], "memory empty or all corpora disabled"
        recent = set(self.recall_history)
        last = self.recall_history[-1] if self.recall_history else None
        last_root = None
        if last and c.get("same_family_exclusion"):
            li = self.find(last)
            last_root = li.root if li else None
        pool = [it for it in pool if it.id not in exclude_ids and it.root not in exclude_roots
                and it.id not in recent and (last_root is None or it.root != last_root)
                and it.duration >= 0.3]
        if not pool:
            return None, [], "every stored sound is excluded (self / recent / cooldown)"
        ranked = self.similarity(qdesc, pool, mode)
        latest = dict((it.id, s) for it, s, _ in ranked)
        parts = dict((it.id, [s]) for it, s, _ in ranked)     # v0.4.9: score parts
        if influences:
            acc = dict((it.id, s) for it, s, _ in ranked)
            wsum = 1.0
            for inf in influences:
                d, w = inf[0], inf[1]
                for it, s, _ in self.similarity(d, pool, mode):
                    acc[it.id] += w * s
                    parts[it.id].append(w * s)
                wsum += w
            ranked = sorted([(it, acc[it.id] / wsum, dist) for it, _, dist in ranked],
                            key=lambda r: -r[1])
        minsim = c.get("min_similarity", 0.5)
        qual = []
        for it, sim, dist in ranked:
            if mode == "contrast":
                score = 1.0 - sim
                if score < minsim:
                    continue
            else:
                if sim < minsim or latest[it.id] >= DUPLICATE_SIM:
                    continue
                score = sim
            novelty = 1.0 / (1.0 + it.recalls)
            qual.append({"item": it, "sim": sim, "match": score, "sim_last": latest[it.id],
                         "parts": parts[it.id],
                         "score": score * (1.0 + 0.15 * novelty), "dist": dist})
        if not qual:
            best = ranked[0][1] if ranked else 0.0
            return None, [], ("no stored sound reaches the minimum similarity %.2f "
                              "(best %.2f)" % (minsim, best))
        qual.sort(key=lambda r: -r["score"])
        top = qual[:k]
        best = top[0]["score"]
        probs = [weights[r["item"].corpus] * math.exp((r["score"] - best) / 0.05) for r in top]
        tot = sum(probs)
        if tot <= 0:
            return None, top, "all qualified candidates come from corpora weighted 0"
        x = self.rng.random() * tot
        for r, pr in zip(top, probs):
            x -= pr
            if x <= 0:
                return r, top, "ok"
        return top[-1], top, "ok"

    def mark_recalled(self, item):
        item.recalls += 1
        self.recall_history.append(item.id)

    # ---------------- decision ----------------
    def choose_action(self, candidate, rt_candidate):
        """TRANSFORM / RECALL / RECALL_TRANSFORM, never forcing a poor match:
        recall actions are only possible with a qualified candidate."""
        c = self.cfg
        mode = c.get("response_mode", "hybrid")
        if mode == "transform" or not c.get("enabled", True):
            return "transform", "response mode Transform"
        if mode == "corpus_only":
            # v0.4.1: never a transformation, never the phrase itself
            return ("recall", "corpus only") if candidate else \
                   ("silence", "corpus only: no qualified match -> silence")
        if mode == "recall":
            return ("recall", "response mode Recall") if candidate else \
                   ("transform", "Recall: no qualified match -> transform fallback")
        if mode == "recall_transform":
            return ("recall_transform", "response mode Recall + Transform") if rt_candidate \
                else ("transform", "Recall + Transform not possible -> transform fallback")
        opts = [("transform", c.get("p_transform", 40.0))]
        if candidate:
            opts.append(("recall", c.get("p_recall", 30.0)))
        if rt_candidate:
            opts.append(("recall_transform", c.get("p_recall_transform", 30.0)))
        tot = sum(max(0.0, w) for _, w in opts)
        if tot <= 0:
            return "transform", "all action weights 0 -> transform"
        x = self.rng.random() * tot
        for a, w in opts:
            x -= max(0.0, w)
            if x <= 0:
                return a, "hybrid draw"
        return opts[-1][0], "hybrid draw"


def pick_recall_transform(cand, top, forced, max_generation):
    """Recall + Transform candidate: the RETRIEVED audio must itself qualify
    for a transformation (v0.2 classifier on that audio) and its result must
    stay within the generation limit.  The weighted choice is tried first."""
    for r in ([cand] if cand else []) + [r for r in top if r is not cand]:
        it = r["item"]
        if it.generation + 1 > max_generation or it.duration < 0.4:
            continue
        dec = decide(it.F, forced) if forced else it.info
        if dec["selected"] != "passthrough":
            return dict(r, decision=dec)
    return None


def analyse_item(audio, sr, forced=None, noise_db=None):
    """v0.2 features + v0.2 decision + v0.3 descriptor for any audio."""
    F = extract_features(audio, sr, noise_db)
    info = decide(F, forced)
    return F, info, memory_descriptor(F)


def energy_segments(env_db, hop_s, min_len, max_len):
    """Musically usable regions of a long recording: energy-aware activity
    (peak - 35 dB, and 10 dB above the file's floor unless that is within
    20 dB of the peak), gaps under 0.25 s
    bridged, overlong regions split at their quietest point, short ones
    dropped.  Returns [(start_s, end_s)]."""
    import numpy as np
    if len(env_db) == 0:
        return []
    floor = float(np.percentile(env_db, 10))
    peak = float(env_db.max())
    # 10 dB over the floor - but a file that sounds all the way through has
    # no silent floor, so the threshold never rises above peak - 20 dB
    thr = max(peak - 35.0, min(floor + 10.0, peak - 20.0))
    act = env_db > thr
    segs, start = [], None
    for i, v in enumerate(act):
        if v and start is None:
            start = i
        elif not v and start is not None:
            segs.append([start, i])
            start = None
    if start is not None:
        segs.append([start, len(act)])
    merged = []
    gap = int(0.25 / hop_s)
    for s0, s1 in segs:
        if merged and s0 - merged[-1][1] <= gap:
            merged[-1][1] = s1
        else:
            merged.append([s0, s1])
    out = []
    mx, mn = int(max_len / hop_s), int(min_len / hop_s)
    for s0, s1 in merged:
        while s1 - s0 > mx:
            lo, hi = s0 + mx // 2, s0 + mx
            cut = lo + int(np.argmin(env_db[lo:hi])) if hi > lo else s0 + mx
            out.append((s0, cut))
            s0 = cut
        out.append((s0, s1))
    pad = int(0.05 / hop_s)
    return [(max(0, a - pad) * hop_s, min(len(env_db), b + pad) * hop_s)
            for a, b in out if b - a >= mn]


AUDIO_EXTS = (".wav", ".wave", ".aif", ".aiff", ".aifc", ".flac", ".ogg", ".oga",
              ".mp3", ".w64", ".caf", ".rf64", ".au", ".snd")


def index_preloaded(folder, memory, cfg, progress=None, log=None):
    """Corpus C: read the performer's folder READ-ONLY, segment, analyse,
    index in RAM.  Nothing is written anywhere.  Returns (n_items, notes)."""
    import numpy as np
    import soundfile as sf
    log = log or (lambda *a, **k: None)
    notes = []
    if not folder or not os.path.isdir(folder):
        return 0, ["Corpus C folder not found: %s" % folder]
    files = []
    for dirpath, dirnames, names in os.walk(folder):
        dirnames[:] = sorted(d for d in dirnames if not d.startswith("."))
        for n in sorted(names):
            if not n.startswith(".") and n.lower().endswith(AUDIO_EXTS):
                files.append(os.path.join(dirpath, n))
        if len(files) >= cfg["c_max_files"]:
            files = files[:cfg["c_max_files"]]
            notes.append("Corpus C: only the first %d files are used" % cfg["c_max_files"])
            break
    n_items = 0
    budget = 60.0 * cfg["max_ram_min"]
    for fi, path in enumerate(files):
        if n_items >= cfg["c_max_items"]:
            notes.append("Corpus C: segment limit %d reached" % cfg["c_max_items"])
            break
        if progress:
            progress("indexing preloaded corpus: file %d/%d, %d sounds" %
                     (fi + 1, len(files), n_items))
        try:
            info = sf.info(path)
            sr = int(info.samplerate)
            hop = max(1, int(round(0.01 * sr)))
            env = []
            for blk in sf.blocks(path, blocksize=hop * 200, dtype="float32", always_2d=True):
                m = blk.mean(axis=1)
                n = len(m) // hop
                if n:
                    r = np.sqrt(np.mean(m[:n * hop].reshape(n, hop) ** 2, axis=1) + 1e-20)
                    env.append(20 * np.log10(r + 1e-12))
            env = np.concatenate(env) if env else np.zeros(0)
            segs = energy_segments(env, hop / sr, cfg["c_min_item_s"], cfg["max_item_s"])
            if len(segs) > cfg["c_max_per_file"]:            # spread over the file
                idx = np.linspace(0, len(segs) - 1, cfg["c_max_per_file"]).round().astype(int)
                segs = [segs[i] for i in sorted(set(idx))]
            for s0, s1 in segs:
                if n_items >= cfg["c_max_items"]:
                    break
                start, stop = int(s0 * sr), int(s1 * sr)
                a, _ = sf.read(path, start=start, stop=stop, dtype="float32", always_2d=True)
                if len(a) < int(0.3 * sr) or float(np.max(np.abs(a))) < 1e-4:
                    continue
                F, dec, desc = analyse_item(a.astype(np.float64)[:, 0] if a.shape[1] == 1
                                            else a.astype(np.float64), sr)
                iid = memory.new_id("C")
                it = CorpusItem(iid, "C", a, sr, F, desc, dec, time.time(),
                                {"root": iid, "parent": None, "method": None, "generation": 0,
                                 "source": "%s @ %.2f-%.2f s" % (os.path.basename(path), s0, s1)})
                it.src = (path, start, stop)
                if memory.ram_seconds() + it.ram_seconds() > budget:
                    it.audio = None                       # on demand from the original
                memory.items["C"].append(it)
                n_items += 1
        except Exception as ex:                           # noqa: BLE001
            notes.append("Corpus C: skipped %s (%s)" % (os.path.basename(path), ex))
    log("Corpus C: %d sounds from %d files" % (n_items, len(files)))
    return n_items, notes


# ============================================================
# v0.4.0 POLYPHONIC SPATIAL PLAYBACK
#   Every answer becomes a VOICE: a pre-rendered stereo buffer (envelope,
#   equal-power placement and slow movement already applied off the audio
#   thread) plus a gain that the mixer ramps smoothly.  The output callback
#   only sums the active voices' slices, applies the per-voice gain ramps
#   and a peak limiter - no allocation-heavy DSP, no locks, no I/O.
#   Roles:  "fg"  foreground response to a phrase (transform / recall / R+T)
#           "sec" secondary voice: a related sound from memory entering later,
#                 elsewhere in space, quieter (polyphonic density)
#           "bg"  ambient background texture built from memory material
#   No decorrelation filters and no phase tricks: placement is equal-power
#   amplitude panning (mono sources) or mid/side width + equal-power balance
#   (stereo sources), so the mono fold-down never cancels.
# ============================================================
ROLE_NAMES = {"fg": "response", "sec": "layer", "bg": "background"}
ROLE_TARGET_DB = {"fg": -18.0, "sec": -24.0, "bg": -33.0}   # RMS of the active part
LIMIT_CEILING = 0.94           # output peak ceiling (linear)
KILL_FADE_S = 0.25             # fade when a voice is stolen or stopped
STOP_FADE_S = 0.15             # whole-mix fade at engine stop
PAN_LIMIT = 0.85               # |pan| <= 0.85: at most ~19 dB between channels,
                               #   never a voice in one speaker only


def raised_cosine(n, rising=True):
    import numpy as np
    if n <= 0:
        return np.zeros(0, np.float32)
    w = 0.5 - 0.5 * np.cos(np.pi * (np.arange(n) + 0.5) / n)
    return (w if rising else w[::-1]).astype(np.float32)


def attack_is_sharp(m, sr):
    """True when the sound starts with a transient: the level reaches 70 %
    of its early maximum within 15 ms (1-ms RMS frames)."""
    import numpy as np
    k = max(1, int(0.001 * sr))
    seg = m[:int(0.2 * sr)]
    nf = len(seg) // k
    if nf < 3:
        return True
    r = np.sqrt(np.mean(seg[:nf * k].reshape(nf, k) ** 2, axis=1))
    mx = float(r.max())
    if mx <= 1e-6:
        return False
    first = int(np.argmax(r >= 0.7 * mx))
    return first * k <= int(0.015 * sr)


def shape_envelope(a, sr, fade_in_s, fade_out_s, preserve_transients=True,
                   truncated=False):
    """Raised-cosine fade-in / fade-out on (n, ch) audio.
    - Fades scale with the length: fade-in <= 15 % and fade-out <= 30 % of
      the sound (never below 3 ms: always click-free).
    - A transient start keeps its attack: the fade-in shrinks to 1 ms.
    - A sound cut by Max_response_s gets a longer fade-out (>= 0.5 s)."""
    import numpy as np
    n = len(a)
    if n == 0:
        return a, 0.0, 0.0
    dur = n / float(sr)
    m = a.mean(axis=1) if a.ndim == 2 else a
    fi = min(fade_in_s, 0.15 * dur)
    if preserve_transients and attack_is_sharp(m, sr):
        fi = 0.001                       # anti-click only: the attack is kept
    else:
        fi = max(fi, 0.003)
    fo = max(fade_out_s, 0.5) if truncated else fade_out_s
    fo = max(min(fo, 0.3 * dur), 0.003)
    ni, no = min(n, int(fi * sr)), min(n, int(fo * sr))
    b = a.astype(np.float32, copy=True)
    if b.ndim == 1:
        b = b[:, None]
    b[:ni] *= raised_cosine(ni, True)[:, None]
    b[n - no:] *= raised_cosine(no, False)[:, None]
    return b, ni / float(sr), no / float(sr)


def active_rms(a):
    """RMS over the frames that actually sound (within 40 dB of the peak
    frame) - a loudness estimate that is not diluted by silences."""
    import numpy as np
    m = a.mean(axis=1) if a.ndim == 2 else a
    k = 1024
    nf = len(m) // k
    if nf < 1:
        return float(np.sqrt(np.mean(m ** 2) + 1e-20))
    r = np.sqrt(np.mean(m[:nf * k].reshape(nf, k) ** 2, axis=1) + 1e-20)
    act = r[r >= r.max() * 0.01]
    return float(np.sqrt(np.mean(act ** 2)))


BURST_HEADROOM_DB = 6.0       # v0.4.7: loudest 100 ms <= role target + this
VOICE_PEAK_CEILING = 0.9      # v0.4.7: per-voice peak after spatialisation


def loudness_profile(a, sr, combine="mean"):
    """v0.4.7: (integrated, burst) loudness in dB of (n,) or (n, ch) audio.
    K-weighted (BS.1770 pre-filter); channel powers summed (combine="sum",
    BS.1770 - the acoustic total of what two speakers play) or averaged
    ("mean" - for identical channels = the mono reading).  integrated =
    mean power of the 400 ms blocks (100 ms hop) within 20 dB of the loudest
    and above -70; burst = the loudest 100 ms window (25 ms hop)."""
    import numpy as np
    import scipy.signal
    x = np.asarray(a, np.float64)
    if x.ndim == 1:
        x = x[:, None]
    if len(x) == 0:
        return -120.0, -120.0
    for kind, fc, q, g in (("shelf", 1500.0, 1 / math.sqrt(2), 4.0), ("hp", 38.0, 0.5, 0.0)):
        b, a_ = _rbj(kind, sr, fc, q, g)
        x = scipy.signal.lfilter(b, a_, x, axis=0)
    p = np.sum(x * x, axis=1) if combine == "sum" else np.mean(x * x, axis=1)
    c = np.concatenate([[0.0], np.cumsum(p)])

    def windows(w, hop):
        k = max(1, int(w * sr))
        if len(p) <= k:
            return np.array([c[-1] / max(len(p), 1)])
        idx = np.arange(0, len(p) - k + 1, max(1, int(hop * sr)))
        return (c[idx + k] - c[idx]) / k
    blk = windows(0.4, 0.1)
    db = 10 * np.log10(blk + 1e-20)
    keep = (db >= db.max() - 20.0) & (db > -70.0)
    integ = float(np.mean(blk[keep])) if keep.any() else float(blk.max())
    burst = float(windows(0.1, 0.025).max())
    return -0.691 + 10 * math.log10(integ + 1e-20), -0.691 + 10 * math.log10(burst + 1e-20)


def voice_loudness(a, sr):
    """v0.4.7: loudness of a sound AS IT WILL BE PLAYED.  spatialize() keeps a
    real stereo source as stereo (both channels at full power: the channel
    powers ADD) and pans anything else as mono (equal power: the total stays
    the mono power).  Measuring it that way gives mono, dual-mono and
    decorrelated stereo sources the same loudness after placement."""
    import numpy as np
    x = np.asarray(a)
    if x.ndim == 2 and x.shape[1] >= 2 and is_real_stereo(x):
        return loudness_profile(x[:, :2], sr, "sum")
    if x.ndim == 2:
        x = x[:, 0] if x.shape[1] == 1 else x.mean(axis=1)
    return loudness_profile(x, sr, "mean")


def level_match(a, target_db, max_boost_db=12.0, peak_ceiling=0.9, sr=None, info=None):
    """Static gain towards a role's target, at most +max_boost_db, never above
    the peak ceiling.  Returns (audio, gain_db).
    v0.4.7 with sr: perceptual - K-weighted integrated loudness of the sound
    as it will be played (voice_loudness: real stereo = channel powers
    summed, anything else = mono; L and R never cancel), and the
    loudest 100 ms kept <= target + BURST_HEADROOM_DB.  `info` (a dict)
    receives the measurements and what limited the gain.
    Without sr: the v0.4.0 RMS rule (kept for callers that have no rate)."""
    import numpy as np
    pk = float(np.max(np.abs(a))) if len(a) else 0.0
    if sr is None:
        rms = active_rms(a)
        if rms < 1e-6:
            return a, 0.0
        cands = {"target": target_db - 20 * math.log10(rms)}
    else:
        integ, burst = voice_loudness(a, sr)
        if integ < -90.0:
            return a, 0.0
        cands = {"target": target_db - integ, "burst": target_db + BURST_HEADROOM_DB - burst}
        if info is not None:
            info.update(integrated=integ, burst=burst)
    cands["boost"] = max_boost_db
    if pk > 0:
        cands["peak"] = 20 * math.log10(peak_ceiling / pk)
    why = min(cands, key=cands.get)
    gdb = cands[why]
    if info is not None:
        info.update(gain_db=gdb, limited_by=why)
    return (a * 10 ** (gdb / 20.0)).astype(np.float32), gdb


def _rbj(kind, sr, fc, q, gain_db=0.0):
    """RBJ biquad (b, a) for the BS.1770 K-weighting pre-filter."""
    w = 2 * math.pi * fc / sr
    c, al = math.cos(w), math.sin(w) / (2 * q)
    if kind == "shelf":
        A = 10 ** (gain_db / 40.0)
        s = 2 * math.sqrt(A) * al
        b = [A * ((A + 1) + (A - 1) * c + s), -2 * A * ((A - 1) + (A + 1) * c),
             A * ((A + 1) + (A - 1) * c - s)]
        a = [(A + 1) - (A - 1) * c + s, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - s]
    else:
        b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        a = [1 + al, -2 * c, 1 - al]
    return b, a


def active_loudness_db(a, sr, block_s=0.1, rel_gate_db=20.0):
    """v0.4.1: K-weighted loudness (BS.1770 pre-filter: +4 dB shelf at
    1.5 kHz, high-pass at 38 Hz) over the 100 ms blocks that sound (within
    20 dB of the loudest block, above -70).  Channel powers are summed as in
    BS.1770.  A 997 Hz sine at amplitude 1 reads -3.0."""
    import numpy as np
    import scipy.signal
    x = np.asarray(a, np.float64)
    if x.ndim == 1:
        x = x[:, None]
    if len(x) == 0:
        return -120.0
    for kind, fc, q, g in (("shelf", 1500.0, 1 / math.sqrt(2), 4.0), ("hp", 38.0, 0.5, 0.0)):
        b, a_ = _rbj(kind, sr, fc, q, g)
        x = scipy.signal.lfilter(b, a_, x, axis=0)
    k = max(1, int(block_s * sr))
    nb = len(x) // k
    if nb < 1:
        p = np.array([float(np.sum(np.mean(x ** 2, axis=0)))])
    else:
        p = np.sum(np.mean(x[:nb * k].reshape(nb, k, x.shape[1]) ** 2, axis=1), axis=1)
    db = -0.691 + 10 * np.log10(p + 1e-20)
    keep = (db >= db.max() - rel_gate_db) & (db > -70.0)
    if not keep.any():
        return float(db.max())
    return float(-0.691 + 10 * math.log10(float(np.mean(p[keep])) + 1e-20))


class LevelFollower:
    """v0.4.1: how loud the performer plays NOW relative to this session.
    offset = EMA(phrase loudness) - median(phrase loudness), clamped to
    +-range.  Relative on purpose: microphone dBFS and speaker dBFS are not
    comparable without calibration, but a change of playing level is."""

    def __init__(self, range_db=9.0, min_phrases=3, history=200, alpha=0.4):
        self.range = max(0.0, float(range_db))
        self.min_phrases = max(1, int(min_phrases))
        self.alpha = alpha
        self.hist = collections.deque(maxlen=history)
        self.ema = None
        self.offset = 0.0
        self.counted = 0
        self.excluded = 0

    def update(self, db, excluded=False):
        import numpy as np
        if excluded or db is None or not math.isfinite(db) or db < -90.0:
            self.excluded += 1
            return self.offset
        self.hist.append(float(db))
        self.counted += 1
        self.ema = db if self.ema is None else (1 - self.alpha) * self.ema + self.alpha * db
        if len(self.hist) >= self.min_phrases:
            self.offset = clamp(self.ema - float(np.median(self.hist)), -self.range, self.range)
        return self.offset


TAIL_GRACE_S = 1.5             # v0.4.5: a natural tail may exceed Max_response_s by this


def trim_quiet(a, sr, limit_s, fade_s=0.05, search_from=0.85):
    """v0.4.5: shorten (n, ch) or (n,) audio to at most limit_s seconds,
    cutting at its quietest 10 ms frame between search_from x limit and the
    limit (the latest frame within 3 dB of the quietest), with a raised-cosine fade over the last fade_s before the cut.
    Returns (audio, cut) - unchanged audio and False when it already fits."""
    import numpy as np
    n = len(a)
    lim = int(round(limit_s * sr))
    if n <= lim:
        return a, False
    hop = max(1, int(0.01 * sr))
    lo = int(search_from * lim)
    seg = np.asarray(a[lo:lim], np.float64)
    if seg.ndim == 2:
        seg = seg.mean(axis=1)
    nf = len(seg) // hop
    cut = lim
    if nf >= 2:
        e = np.mean(seg[:nf * hop].reshape(nf, hop) ** 2, axis=1)
        # the LATEST frame within 3 dB of the quietest one: a real dip is
        # still chosen, a sound without one is cut close to the limit
        quiet = np.where(e <= float(e.min()) * 10 ** 0.3 + 1e-20)[0]
        cut = lo + (int(quiet[-1]) + 1) * hop
    b = np.array(a[:cut], np.float32, copy=True)
    nfd = min(len(b), int(fade_s * sr))
    if nfd > 0:
        w = raised_cosine(nfd, False)
        if b.ndim == 2:
            b[len(b) - nfd:] *= w[:, None]
        else:
            b[len(b) - nfd:] *= w
    return b, True


def onset_starts(a, sr, within=0.4):
    """v0.4.5: sample positions where a sound may sensibly start an excerpt:
    0 plus the spectral-flux onsets in its first `within` fraction (each
    moved 10 ms earlier so the attack is kept)."""
    import numpy as np
    m = a.mean(axis=1) if a.ndim == 2 else a
    m = np.asarray(m, np.float64)
    hop_s = 0.01
    mag, _ = stft_mag(m, sr, 1024, int(round(hop_s * sr)))
    pk, _ = onset_detect(mag, hop_s)
    out = [0]
    for p in pk:
        s = max(0, int((p * hop_s - 0.01) * sr))
        if 0 < s < within * len(m):
            out.append(s)
    return sorted(set(out))


def is_real_stereo(a):
    """Two channels that are not the same signal (correlation < 0.995 or a
    level difference > 1 dB): their image is PRESERVED, not re-panned."""
    import numpy as np
    if a.ndim != 2 or a.shape[1] < 2:
        return False
    L, R = a[:, 0].astype(np.float64), a[:, 1].astype(np.float64)
    eL, eR = float(np.sum(L * L)), float(np.sum(R * R))
    if eL < 1e-12 or eR < 1e-12:
        return eL + eR > 1e-12
    c = float(np.sum(L * R) / math.sqrt(eL * eR))
    return c < 0.995 or abs(10 * math.log10(eL / eR)) > 1.0


def pan_curve(n, sr, center, movement, width, rng, slow=False):
    """Pan position per sample in [-1, 1]: a centre plus a slow, smooth
    drift (two incommensurate sines, 7-19 s and 23-41 s periods; 20-60 s for
    background), scaled by the stereo width.  Movement 0 = fixed."""
    import numpy as np
    t = np.arange(n) / float(sr)
    if movement <= 0:
        p = np.full(n, center)
    else:
        T1 = rng.uniform(20.0, 41.0) if slow else rng.uniform(7.0, 19.0)
        T2 = rng.uniform(43.0, 61.0) if slow else rng.uniform(23.0, 41.0)
        ph1, ph2 = rng.uniform(0, 2 * math.pi), rng.uniform(0, 2 * math.pi)
        depth = 0.45 * movement
        p = center + depth * (0.7 * np.sin(2 * np.pi * t / T1 + ph1) +
                              0.3 * np.sin(2 * np.pi * t / T2 + ph2))
    return np.clip(p * width, -PAN_LIMIT, PAN_LIMIT)


def spatialize(a, sr, center, movement, width, rng, slow=False):
    """(n, ch) -> (n, 2) stereo.
    Mono: equal-power amplitude pan along pan_curve (L = cos, R = sin of
      (p + 1) pi / 4): constant power at every position, no decorrelation.
    Stereo: the original image is kept; its side signal is scaled by the
      width and the whole image is moved with an equal-power balance (half
      the movement of a mono source).  Mono fold-down: the L/R sum of a
      panned mono source varies by at most 3 dB with position and never
      cancels (no polarity or delay differences are introduced)."""
    import numpy as np
    n = len(a)
    if is_real_stereo(a):
        L, R = a[:, 0], a[:, 1]
        M, S = 0.5 * (L + R), 0.5 * (L - R) * width
        p = pan_curve(n, sr, center * 0.5, movement * 0.5, width, rng, slow)
        th = (p + 1.0) * np.pi / 4.0
        gl, gr = np.cos(th) * math.sqrt(2.0), np.sin(th) * math.sqrt(2.0)
        out = np.stack([(M + S) * gl, (M - S) * gr], axis=1)
    else:
        m = a[:, 0] if a.ndim == 2 else a
        p = pan_curve(n, sr, center, movement, width, rng, slow)
        th = (p + 1.0) * np.pi / 4.0
        out = np.stack([m * np.cos(th), m * np.sin(th)], axis=1)
    return np.ascontiguousarray(out, np.float32)


class Voice:
    """One sounding layer.  buf is final stereo audio; the mixer only reads
    it.  gain/target are linear; the mixer moves gain towards target by at
    most `rate` per second (smooth ducking, stealing and stop fades)."""
    _next = [1]

    def __init__(self, buf, role, name, center, wait=0, gain=1.0, rate=2.0):
        self.id = Voice._next[0]
        Voice._next[0] += 1
        self.buf = buf
        self.n = len(buf)
        self.role = role
        self.name = name
        self.center = center
        self.pos = 0
        self.wait = int(wait)        # frames of silence before it enters
        self.gain = gain
        self.target = gain
        self.rate = rate             # gain units per second
        self.kill = False
        self.done = False
        self.t_created = time.time()
        self.item_id = None          # v0.4.6: memory item shown on the map

    def remaining_s(self, sr):
        return (self.n - self.pos + self.wait) / float(sr)

    def fade_out(self, seconds):
        self.rate = 1.0 / max(seconds, 0.01)
        self.target = 0.0
        self.kill = True


class Mixer:
    """Polyphonic stereo mixer.  render() runs inside the PortAudio output
    callback: it sums voice slices with per-block linear gain ramps and a
    peak limiter (instant attack, ~0.2 s release, soft safety clip above the
    ceiling).  Voices are added / removed by replacing the list object
    (atomic under the GIL) from ONE worker thread at a time (add_lock)."""

    def __init__(self, sr, channels=2, max_frames=8192):
        import numpy as np
        self.np = np
        self.sr = sr
        self.ch = channels
        self.voices = []
        self.add_lock = threading.Lock()
        self.mix = np.zeros((max_frames, 2), np.float32)
        self.lim_gain = 1.0
        self.max_reduction_db = 0.0
        self.peak_out = 0.0
        self.max_active = 0
        self.master_target = 1.0
        self.master = 1.0

    # ---- worker side ----
    def add(self, v):
        with self.add_lock:
            self.voices = [x for x in self.voices if not x.done] + [v]

    def add_many(self, voices):
        """Publish a group atomically to the output callback."""
        with self.add_lock:
            self.voices = [x for x in self.voices if not x.done] + list(voices)

    def sweep(self):
        with self.add_lock:
            self.voices = [x for x in self.voices if not x.done]

    def active(self, role=None):
        return [v for v in self.voices if not v.done and not v.kill and
                (role is None or v.role == role)]

    def fade_all(self, seconds):
        self.master_target = 0.0
        self.master_rate = 1.0 / max(seconds, 0.01)

    # ---- audio-thread side ----
    def render(self, frames):
        np = self.np
        mix = self.mix[:frames]
        mix.fill(0.0)
        blk = frames / float(self.sr)
        ramp = (np.arange(1, frames + 1, dtype=np.float32) / frames)
        nact = 0
        for v in self.voices:
            if v.done:
                continue
            off = 0
            if v.wait > 0:
                if v.wait >= frames:
                    v.wait -= frames
                    continue
                off, v.wait = v.wait, 0
            n = min(frames - off, v.n - v.pos)
            if n <= 0:
                v.done = True
                continue
            g0 = v.gain
            step = v.rate * blk
            g1 = g0 + max(-step, min(step, v.target - g0))
            seg = v.buf[v.pos:v.pos + n]
            if g0 == g1:
                if g0 != 1.0:
                    mix[off:off + n] += seg * g0
                else:
                    mix[off:off + n] += seg
            else:
                gr = g0 + (g1 - g0) * ramp[:n]
                mix[off:off + n] += seg * gr[:, None]
            v.gain = g1
            v.pos += n
            if not v.kill:
                nact += 1                     # voices fading out are not counted
            if v.pos >= v.n or (v.kill and g1 <= 1e-4):
                v.done = True
        if nact > self.max_active:
            self.max_active = nact
        # master fade (engine stop): smooth, never a cut
        if self.master != self.master_target or self.master != 1.0:
            m0 = self.master
            step = getattr(self, "master_rate", 4.0) * blk
            m1 = m0 + max(-step, min(step, self.master_target - m0))
            mix *= (m0 + (m1 - m0) * ramp)[:, None]
            self.master = m1
        # peak limiter
        pk = float(np.max(np.abs(mix))) if frames else 0.0
        want = 1.0 if pk <= LIMIT_CEILING else LIMIT_CEILING / pk
        g0 = self.lim_gain
        g1 = want if want < g0 else g0 + (want - g0) * 0.05
        if g0 != 1.0 or g1 != 1.0:
            if want < g0:                       # instant attack for this block
                mix *= want
            else:
                mix *= (g0 + (g1 - g0) * ramp)[:, None]
        self.lim_gain = g1
        if g1 < 1.0:
            self.max_reduction_db = max(self.max_reduction_db, -20 * math.log10(max(g1, 1e-6)))
        np.clip(mix, -0.999, 0.999, out=mix)    # safety only (never reached in tests)
        pk2 = float(np.max(np.abs(mix))) if frames else 0.0
        if pk2 > self.peak_out:
            self.peak_out = pk2
        return mix


class SpaceAllocator:
    """Chooses where a new voice sits: away from the voices already sounding
    (largest gap among candidate positions), foreground answers alternate
    sides around the performer's centre, background voices spread wide.
    pan_variation 0 = deterministic alternation, 1 = free random choice."""

    def __init__(self, rng, width, variation):
        self.rng = rng
        self.width = width
        self.var = variation
        self.side = 1.0

    def place(self, role, others):
        rng = self.rng
        if role == "fg":
            self.side = -self.side
            base = self.side * (0.35 + 0.3 * rng.random())
        elif role == "sec":
            base = rng.uniform(-0.9, 0.9)
        else:
            base = rng.uniform(-0.6, 0.6)
        cands = [base] + [rng.uniform(-0.95, 0.95) for _ in range(8)]
        occ = [v.center for v in others]

        def gap(c):
            return min([abs(c - o) for o in occ] or [2.0])
        best = max(cands, key=gap)
        mix = self.var if occ else self.var * 0.5
        c = (1 - mix) * base + mix * best
        if occ and gap(c) < 0.25:              # never on top of another voice
            c = best
        return max(-0.95, min(0.95, c))


def build_texture(sources, sr, seconds, width, movement, rng, fade_s=3.0):
    """Ambient background from memory material: overlapping raised-cosine
    grains (1-6 s, 50 % overlap) taken from different places of 1-3 source
    sounds, each grain with its own small gain change and its own place in
    space, gently low-passed (one-pole, 4 kHz) so it sits behind the
    performer.  sources: list of (mono float array, sr).  Returns (n, 2)."""
    import numpy as np
    import scipy.signal
    n = int(seconds * sr)
    out = np.zeros((n, 2), np.float32)
    mats = []
    for a, s in sources:
        if s != sr:
            g = math.gcd(int(s), int(sr))
            a = scipy.signal.resample_poly(a, int(sr) // g, int(s) // g)
        a = np.asarray(a, np.float32)
        if len(a) >= int(0.6 * sr):
            mats.append(a)
    if not mats:
        return None
    pos = 0
    k = 0
    srch = int(0.025 * sr)                 # alignment search +-25 ms
    probe = int(0.12 * sr)                 # compared over 120 ms of overlap
    while pos < n:
        src = mats[k % len(mats)]
        glen = int(min(max(0.6 * len(src), 1.0 * sr), 6.0 * sr, len(src)))
        st = rng.randint(0, max(0, len(src) - glen))
        if pos > 0:
            # WSOLA-style: shift the grain (+-25 ms) so that its start lines
            # up with what is already sounding -> overlapping grains of tonal
            # material reinforce instead of cancelling
            ref = out[pos:pos + probe].sum(axis=1)
            lo, hi = max(0, st - srch), min(len(src) - glen, st + srch)
            if hi > lo and len(ref) == probe and float(np.dot(ref, ref)) > 1e-12 \
                    and hi + probe <= len(src):
                c = np.correlate(src[lo:hi + probe], ref, mode="valid")
                st = lo + int(np.argmax(c[:hi - lo + 1]))
        g = src[st:st + glen].copy()
        w = np.hanning(glen + 2)[1:-1].astype(np.float32)
        g *= w * (10 ** (rng.uniform(-2.0, 2.0) / 20.0))
        c = rng.uniform(-0.8, 0.8)
        st_g = spatialize(g[:, None], sr, c, movement, width, rng, slow=True)
        end = min(n, pos + glen)
        out[pos:end] += st_g[:end - pos]
        pos += max(glen // 2, int(0.3 * sr))
        k += 1
    b, a_ = scipy.signal.butter(1, min(0.99, 4000.0 / (sr / 2.0)))
    out = scipy.signal.lfilter(b, a_, out, axis=0).astype(np.float32)
    fn = min(int(fade_s * sr), n // 3)
    out[:fn] *= raised_cosine(fn, True)[:, None]
    out[n - fn:] *= raised_cosine(fn, False)[:, None]
    return out


# ============================================================
# v0.4.6 MEMORY MAP  (graph.tsv for the Praat Demo window)
# ============================================================
GRAPH_FILE = "graph.tsv"
GRAPH_BG = (0.97, 0.97, 0.97)
CLASS_RGB = {"paulstretch": (0.20, 0.40, 0.80), "markov": (0.55, 0.60, 0.20),
             "mds": (0.90, 0.55, 0.15), "spiral": (0.75, 0.25, 0.65),
             "speeddev": (0.15, 0.60, 0.55), "groove": (0.80, 0.25, 0.25),
             "passthrough": (0.50, 0.50, 0.55)}
CORPUS_RGB = {"A": (0.20, 0.40, 0.80), "B": (0.85, 0.45, 0.15), "C": (0.45, 0.45, 0.50),
              "P": (0.62, 0.70, 0.88)}
ACTION_RGB = {"recall": (0.45, 0.20, 0.60), "recall_transform": (0.80, 0.30, 0.65),
              "transform": (0.15, 0.62, 0.55), "influence": (0.66, 0.58, 0.80)}
REGION_RGB = {"C": (0.92, 0.92, 0.94), "P": (0.95, 0.95, 0.97)}


def _blend(rgb, amount, to=GRAPH_BG):
    """rgb moved `amount` (0..1) towards the background."""
    return tuple(c + (t - c) * clamp(amount, 0.0, 1.0) for c, t in zip(rgb, to))


def graph_similarity(qdescs, pdescs, scales, mode="hybrid"):
    """Vectorised group-weighted similarity, Q x N: the same z-normalised
    group distance as SonicMemory.similarity (incl. the pitched/unpitched
    penalty), WITHOUT its second-stage contour refinement.  For the map."""
    import numpy as np
    if mode == "pitch":
        # v0.4.9: as SonicMemory.similarity - an unpitched query is ranked
        # with hybrid weights (pitch mode cannot compare it)
        S = graph_similarity(qdescs, pdescs, scales, "_pitch_only")
        unv = [i for i, d in enumerate(qdescs) if not d["voiced"]]
        if unv:
            S[unv] = graph_similarity([qdescs[i] for i in unv], pdescs, scales, "hybrid")
        return S
    if mode == "_pitch_only":
        mode = "pitch"
    elif mode not in SIM_MODES or mode == "contrast":
        mode = "hybrid"
    W = SIM_MODES[mode]
    Q, N = len(qdescs), len(pdescs)
    num = np.zeros((Q, N))
    den = np.zeros((Q, N))
    for g, w in W.items():
        if g.startswith("_") or w <= 0:
            continue
        A = np.vstack([d["groups"][g] for d in qdescs])
        B = np.vstack([d["groups"][g] for d in pdescs])
        Z = (A[:, None, :] - B[None, :, :]) / scales[g][None, None, :]
        ok = ~np.isnan(Z)
        cnt = ok.sum(axis=2)
        dist = np.sqrt(np.where(ok, Z * Z, 0.0).sum(axis=2) / np.maximum(cnt, 1))
        if g == "pitch":
            vq = np.array([bool(d["voiced"]) for d in qdescs])
            vp = np.array([bool(d["voiced"]) for d in pdescs])
            dist = dist + 0.5 * (vq[:, None] != vp[None, :])
        has = cnt > 0
        num += np.where(has, w * dist, 0.0)
        den += np.where(has, w, 0.0)
    d = np.where(den > 0, num / np.maximum(den, 1e-12), 3.0)
    return np.exp(-SIM_SCALE * d)


class MemoryGraph:
    """The data behind the memory map.  Owned by the engine's brain thread
    (like SonicMemory); build() returns plain rows that the main thread
    writes to graph.tsv."""
    MAX_GHOSTS = 40

    def __init__(self, memory, mode="hybrid", min_sim=0.45, k=3, max_sim_edges=220,
                 max_actions=40):
        self.mem = memory
        self.mode = "hybrid" if mode == "contrast" else mode
        self.thr = 0.45 if mode == "contrast" else float(min_sim)
        self.k = k
        self.max_sim_edges = max_sim_edges
        self.nb = {}                                     # id -> [(id, sim)]
        self.ghosts = collections.OrderedDict()          # phrase id -> (t, gesture)
        self.actions = collections.deque(maxlen=max_actions)
        self.live = None

    # ---- updates ----
    def link(self, items, pool=None, chunk=64):
        import numpy as np
        pool = [p for p in (self.mem.all_items() if pool is None else pool)
                if p is not None and p.desc is not None]
        items = [it for it in items if it is not None and it.desc is not None]
        if not items or len(pool) < 2:
            return
        sc = self.mem._scales(pool, items[0].desc)
        pd = [p.desc for p in pool]
        for c0 in range(0, len(items), chunk):
            part = items[c0:c0 + chunk]
            S = graph_similarity([it.desc for it in part], pd, sc, self.mode)
            for r, it in enumerate(part):
                out = []
                for j in np.argsort(-S[r]):
                    if pool[j].id == it.id:
                        continue
                    if S[r, j] < self.thr or len(out) >= self.k:
                        break
                    out.append((pool[j].id, float(S[r, j])))
                self.nb[it.id] = out

    def phrase(self, pid, t, gesture):
        self.ghosts[pid] = (t, gesture)
        while len(self.ghosts) > self.MAX_GHOSTS:
            self.ghosts.popitem(last=False)
        self.live = pid

    def action(self, src, dst, kind, match=None):
        if src and dst and kind in ACTION_RGB:
            self.actions.append((src, dst, kind, match))

    # ---- layout ----
    def build(self):
        """(rows, nodes): rows = region / edge / live lines for graph.tsv,
        nodes = [(id, x, size, rgb)] (the main thread adds the 'sounding' flag).
        x and size are in 0..1 units of the drawing width."""
        mem = self.mem
        cs = sorted(mem.items["C"], key=lambda it: it.id)
        perf = [(it.t, it.id, it.corpus, it) for it in mem.items["A"] + mem.items["B"]]
        stored = {it.id for it in mem.items["A"]}
        perf += [(t, pid, "P", None) for pid, (t, g) in self.ghosts.items() if pid not in stored]
        perf.sort(key=lambda r: (r[0], r[1]))
        if cs and perf:
            regions = [("C", 0.0, 0.28), ("P", 0.32, 1.0)]
        elif cs:
            regions = [("C", 0.0, 1.0)]
        else:
            regions = [("P", 0.0, 1.0)]
        reg = dict((k, (a, b)) for k, a, b in regions)
        pos, nodes, gest = {}, [], {}

        def place(seq, key):
            a, b = reg[key]
            n = len(seq)
            step = (b - a) / max(n, 1)
            for i, (nid, corpus, it, g) in enumerate(seq):
                x = a + step * (i + 0.5)
                dur = it.duration if it is not None else 1.0
                size = clamp(0.42 * step, 0.0012, 0.0085) * (0.75 + 0.05 * min(dur, 5.0))
                pos[nid] = x
                gest[nid] = g
                nodes.append((nid, x, size, CORPUS_RGB[corpus]))
        if "C" in reg:
            place([(it.id, "C", it, it.gesture) for it in cs], "C")
        if "P" in reg:
            place([(nid, corp, it, it.gesture if it is not None else self.ghosts[nid][1])
                   for _, nid, corp, it in perf], "P")
        rows = []
        names = {"C": "Preloaded C (%d)" % len(cs),
                 "P": "Performance - phrases A, answers B (%d)" % len(perf)}
        for k, a, b in regions:
            rows.append(("region", a, b, 0, 0.0, REGION_RGB[k], names[k]))
        # upper arcs: similarity, newest sounds first, capped, weakest drawn first
        order = [nid for _, nid, _, _ in reversed(perf)] + [it.id for it in cs]
        seen, sims = set(), []
        for nid in order:
            for oid, s in self.nb.get(nid, ()):
                key = tuple(sorted((nid, oid)))
                if oid in pos and nid in pos and key not in seen:
                    seen.add(key)
                    sims.append((s, nid, oid))
            if len(sims) >= self.max_sim_edges:
                break
        for s, nid, oid in sorted(sims[:self.max_sim_edges]):
            st = clamp((s - self.thr) / max(1.0 - self.thr, 1e-6), 0.0, 1.0)
            rgb = _blend(CLASS_RGB.get(gest.get(nid), CLASS_RGB["passthrough"]), 0.7 * (1 - st))
            rows.append(("edge", pos[nid], pos[oid], 1, 1.0 + (st > 0.6), rgb, nid + ">" + oid))
        # lower arcs: actions, oldest first and palest
        acts = [a for a in self.actions if a[0] in pos and a[1] in pos]
        n = len(acts)
        for i, (a, b, kind, match) in enumerate(acts):
            age = (n - 1 - i) / max(n - 1, 1)
            w = 3.0 if match is None else 1.5 + 4.5 * clamp(match, 0.0, 1.0)
            if kind == "influence":
                w = 1.0 + 4.0 * clamp(match, 0.0, 1.0)
            rows.append(("edge", pos[a], pos[b], -1, round(w, 1),
                         _blend(ACTION_RGB[kind], 0.72 * age), kind))
        if self.live in pos:
            rows.append(("live", pos[self.live], 0.0, 0, 0.0, (0.80, 0.20, 0.20), self.live))
        return rows, nodes


def graph_tsv(rows, nodes, sounding=()):
    """graph.tsv text: kind x1 x2 side width r g b label (one header line)."""
    out = ["kind\tx1\tx2\tside\twidth\tr\tg\tb\tlabel"]

    def fmt(k, a, b, side, w, rgb, label):
        return "%s\t%.5f\t%.5f\t%d\t%.2f\t%.3f\t%.3f\t%.3f\t%s" % (
            k, a, b, side, w, rgb[0], rgb[1], rgb[2], (label or "-").replace("\t", " "))
    for r in rows:
        if r[0] != "live":
            out.append(fmt(*r))
    for nid, x, size, rgb in nodes:
        out.append(fmt("node", x, size, 1 if nid in sounding else 0, 0.0, rgb, nid))
    for r in rows:
        if r[0] == "live":
            out.append(fmt(*r))
    return "\n".join(out) + "\n"


# ============================================================
# v0.2.0 CONTINUOUS ENGINE  (command: serve)
# ============================================================
# Ownership (one owner per resource; no shared lock is held during
# analysis or rendering):
#   PortAudio input callback  copies each block into in_q (bounded; never
#                             blocks; a full queue is counted as an overrun)
#   DETECT thread   owns the PhraseDetector, the input ring and the leakage
#                   estimator; finalises phrases, analyses them with the
#                   unchanged v0.1.3 scoring, writes job files -> render_q
#   RENDER thread   owns the ONE headless Praat child process -> play_q
#   PLAY thread     turns answers into mixer voices (polyphonic since v0.4.0)
#   PortAudio output callback  copies the current answer to the device and
#                   records what was played (for the leakage estimate)
#   MAIN thread     status file, stop request, Praat heartbeat, limits,
#                   ordered shutdown
STALE_RESPONSE_S = 90.0        # an answer older than this is dropped (logged)
RENDER_TIMEOUT_S = 180.0       # a Praat render taking longer is killed
HEARTBEAT_TIMEOUT_S = 20.0     # Praat GUI gone for this long -> engine stops
LEAK_MAX_LAG_S = 0.5           # speaker->mic search window
LEAK_DISCARD_RHO2 = 0.75       # >= 75 % of a phrase explained by playback
LEAK_Z_MIN = 12.0              # PHAT peak prominence for a plausible acoustic path
LEAK_LAG_MIN_S = 0.002         # path delays outside [2 ms, max - 5 ms] are not
LEAK_LAG_EDGE_S = 0.005        #   trusted (edge peaks = periodic ambiguity)
LEAK_DOMINANCE = 1.5           # main PHAT peak / next peak (periodic -> ~1)
LEAK_GAIN_RHO = 0.7            # gain updated only when the input is mostly leakage
LEAK_LAG_TOL_S = 0.003         # v0.4.0: phrase check accepts +-3 ms of clock drift
# AudioTools_CallResponse.praat form, one value per field in form order.
# Render mode (env AUDIOTOOLS_CR_JOB) ignores the values, but "praat --run"
# requires one argument per field.  KEEP IN SYNC WITH THE PRAAT FORM.
RENDER_FORM_ARGS = ["Custom (form and dialogs)",                    # v0.4.2 Preset
                    "Selected Sound(s)", "Automatic (gesture classifier)", "4",
                    "default", "default", "9", "0.5", "0.6", "12",
                    "0", "Transform only (v0.2)", "-",          # v0.3.0 memory fields
                    "0", "0",                                   # Memory / Playback settings
                    "0", "0"]
DISPLAY_NAMES = {
    "paulstretch": "Paulstretch", "markov": "Markov Soundscape Weaver",
    "mds": "MDS Space Navigator", "spiral": "Spiral Pitch Dance",
    "speeddev": "8-Channel Speed Deviations", "groove": "Percussive Groove Creator",
    "passthrough": "Original phrase",
}


def db_of(x):
    import numpy as np
    e = float(np.sqrt(np.mean(np.square(x, dtype=np.float64)) + 1e-20)) if len(x) else 0.0
    return 20 * math.log10(e + 1e-12)


class BoundedJobQueue:
    """FIFO with a hard limit and an explicit overflow policy.
    drop_oldest: the oldest UNSTARTED job is removed to make room.
    drop_newest: the incoming job is rejected.
    Dropped jobs are handed to on_drop (outside the lock) - never silent."""

    def __init__(self, name, maxlen, policy, on_drop):
        self.name, self.maxlen = name, max(1, int(maxlen))
        self.policy = policy if policy in ("drop_oldest", "drop_newest") else "drop_oldest"
        self.on_drop = on_drop
        self._d = collections.deque()
        self._cv = threading.Condition()
        self.closed = False

    def put(self, job):
        dropped = None
        with self._cv:
            if len(self._d) >= self.maxlen:
                if self.policy == "drop_newest":
                    dropped = job
                else:
                    dropped = self._d.popleft()
                    self._d.append(job)
            else:
                self._d.append(job)
            self._cv.notify()
        if dropped is not None:
            self.on_drop(dropped, "%s full (%d, %s)" % (self.name, self.maxlen, self.policy))
        return dropped is not job

    def get(self, timeout=0.2):
        with self._cv:
            if not self._d and not self.closed:
                self._cv.wait(timeout)
            if self._d:
                return self._d.popleft()
            return None

    def drain(self):
        with self._cv:
            out = list(self._d)
            self._d.clear()
            return out

    def close(self):
        with self._cv:
            self.closed = True
            self._cv.notify_all()

    def __len__(self):
        return len(self._d)


_AUDIO_EPOCH = time.time() - time.perf_counter()


def audio_now():
    """v0.4.19: wall time with the resolution of perf_counter (time.time()
    can step by ~16 ms on Windows).  One axis for both audio streams."""
    if isinstance(time, _SimClock):
        return time.time()
    return _AUDIO_EPOCH + time.perf_counter()


class StreamClock:
    """v0.4.19: when did the last sample of a block really pass?
    A callback can only be LATE (bursts of a host buffer, a busy
    interpreter), so the earliest arrivals relative to the sample position
    show the true time: end = samples / sr + min (arrival - samples / sr)
    over the last CLOCK_WINDOW_S.  The sample position removes the jitter;
    the moving window keeps following the computer clock, so input and
    output devices with separate, drifting clocks stay aligned, and lost
    samples are absorbed.  Used by ONE callback only."""

    def __init__(self, sr):
        self.sr = float(sr)
        self.n = 0
        self.win = collections.deque()       # (arrival, offset), offsets increasing
        self.rec = collections.deque()       # (arrival, offset) of the last CLOCK_RECENT_S
        self.pending_gap = False
        self.gap = None                      # set by stamp(): None = continuous, else a
                                             #   discontinuity began up to `gap` s before the block
        self.gaps = 0

    def reset(self):
        """The driver reported lost or invented samples just before the next
        block: anchor again and tell the reader about the break."""
        self.win.clear()
        self.rec.clear()
        self.pending_gap = self.n > 0

    def stamp(self, frames, arrival):
        self.n += frames
        off = arrival - self.n / self.sr
        self.gap = None
        if self.pending_gap:
            self.gap, self.pending_gap = 0.0, False
        rec = self.rec
        rec.append((arrival, off))
        while rec[0][0] < arrival - CLOCK_RECENT_S:
            rec.popleft()
        w = self.win
        if w and arrival - rec[0][0] >= 0.8 * CLOCK_RECENT_S:
            lo = min(o for _, o in rec)
            if lo > w[0][1] + CLOCK_JUMP_S:
                # every recent callback is late by the same amount: samples
                # were lost although no flag was raised
                w.clear()
                for x in rec:
                    while w and w[-1][1] >= x[1]:
                        w.pop()
                    w.append(x)
                self.gap = CLOCK_RECENT_S
        while w and w[-1][1] >= off:
            w.pop()
        w.append((arrival, off))
        while w[0][0] < arrival - CLOCK_WINDOW_S:
            w.popleft()
        if self.gap is not None:
            self.gaps += 1
        return self.n / self.sr + w[0][1]


class Ring:
    """Mono float32 history on the wall-clock axis.  segment(t_end, dur)
    returns the samples that ended at wall time t_end; samples outside the
    history come back as zeros.  v0.4.19: zeros are not always silence:
      ready(t)     has the output of time t been written yet?
      unknown(a,b) does [a, b] touch a discontinuity (an underflow, an
                   overflow, lost samples)?  Nobody knows what the device
                   played there.
    The history is a list of RUNS of continuous samples, each with its own
    place on the time axis: a break moves only what comes after it.  Inside a
    run the axis follows the StreamClock (jitter, drift)."""

    def __init__(self, sr, seconds):
        import numpy as np
        self.np = np
        self.sr = sr
        self.n = int(sr * seconds)
        self.buf = np.zeros(self.n, np.float32)
        self.w = 0
        self.t_last = None
        self.runs = []                 # [first sample, time of sample 0, uncertainty before it (s)]
        self.gap_count = 0
        self.lock = threading.Lock()

    def append(self, mono, t_end, gap=None):
        """gap = StreamClock.gap: None, or a discontinuity that began up to
        that many seconds before this block."""
        m = len(mono)
        with self.lock:
            off = t_end - (self.w + m) / float(self.sr)
            if not self.runs:
                self.runs.append([self.w, off, None])
            elif gap is not None or off - self.runs[-1][1] > RING_JUMP_S:
                self.runs.append([self.w, off, gap or 0.0])
                self.gap_count += 1
            else:
                self.runs[-1][1] = off
            if m >= self.n:
                mono, skip = mono[-self.n:], m - self.n
                self.w += skip
                m = self.n
            i = self.w % self.n
            k = min(m, self.n - i)
            self.buf[i:i + k] = mono[:k]
            if m > k:
                self.buf[:m - k] = mono[k:]
            self.w += m
            self.t_last = t_end
            while len(self.runs) > 1 and self.runs[1][0] < self.w - self.n:
                self.runs.pop(0)

    def ready(self, t_end):
        with self.lock:
            return self.t_last is not None and self.t_last >= t_end - 0.0005

    def _breaks(self):
        """[(from, to)] of the uncertain stretches (lock held)."""
        out = []
        for p, q in zip(self.runs, self.runs[1:]):
            e = p[1] + q[0] / float(self.sr)            # the run before ended here
            b = q[1] + q[0] / float(self.sr)            # this one began here
            out.append((min(e - q[2], b) - 0.001, max(e, b) + 0.001))
        return out

    def unknown(self, t0, t1):
        if len(self.runs) < 2:
            return False
        with self.lock:
            return any(a < t1 and b > t0 for a, b in self._breaks())

    def last_break(self):
        """start of the newest discontinuity (wall time), or None."""
        with self.lock:
            br = self._breaks()
        return br[-1][0] if br else None

    def segment(self, t_end, dur):
        np = self.np
        L = int(round(dur * self.sr))
        out = np.zeros(max(L, 0), np.float32)
        with self.lock:
            if self.t_last is None or L <= 0:
                return out
            for j, (w0, off, _g) in enumerate(self.runs):
                w1 = self.runs[j + 1][0] if j + 1 < len(self.runs) else self.w
                end = int(round((t_end - off) * self.sr))
                start = end - L
                lo, hi = max(start, self.w - self.n, w0, 0), min(end, w1)
                if hi > lo:
                    idx = np.arange(lo, hi) % self.n
                    out[lo - start:hi - start] = self.buf[idx]
        return out


def leak_fit(x, y, max_lag_n):
    """Least-squares fit y[n] ~ a * x[n + max_lag_n - lag], lag in 0..max_lag_n
    (x must hold len(y) + max_lag_n samples ending with y).  Returns
    (gain a, correlation rho at the best lag, lag in samples).  rho^2 is the
    fraction of y's energy explained by the delayed, scaled playback."""
    import numpy as np
    x = np.asarray(x, np.float64)
    y = np.asarray(y, np.float64)
    Ly = len(y)
    if Ly == 0 or len(x) < Ly + max_lag_n:
        return 0.0, 0.0, 0
    ey = float(np.dot(y, y))
    if ey <= 1e-12:
        return 0.0, 0.0, 0
    N = 1 << int(math.ceil(math.log2(len(x) + Ly)))
    r = np.fft.irfft(np.fft.rfft(x, N) * np.conj(np.fft.rfft(y, N)), N)[:max_lag_n + 1]
    cs = np.concatenate([[0.0], np.cumsum(x * x)])
    ks = np.arange(max_lag_n + 1)
    ex = cs[ks + Ly] - cs[ks]
    rho = r / np.sqrt(np.maximum(ex, 1e-20) * ey)
    rho[ex <= 1e-12] = 0.0
    b = int(np.argmax(np.abs(rho)))
    a = float(r[b] / ex[b]) if ex[b] > 1e-12 else 0.0
    return a, float(rho[b]), max_lag_n - b


def leak_fit_stereo(xl, xr, y, max_lag_n, lag):
    """v0.4.0: fraction of y's energy explained by a * L + b * R at a given
    delay (two-regressor least squares).  With independent voices panned
    to different places the microphone hears L and R with different gains,
    which the mono (L + R) / 2 fit underestimates."""
    import numpy as np
    y = np.asarray(y, np.float64)
    Ly = len(y)
    b0 = max_lag_n - lag
    if Ly == 0 or b0 < 0 or len(xl) < b0 + Ly or len(xr) < b0 + Ly:
        return 0.0
    X = np.stack([np.asarray(xl[b0:b0 + Ly], np.float64),
                  np.asarray(xr[b0:b0 + Ly], np.float64)], axis=1)
    ey = float(np.dot(y, y))
    if ey <= 1e-12 or float(np.sum(X * X)) <= 1e-12:
        return 0.0
    coef, _, _, _ = np.linalg.lstsq(X, y, rcond=None)
    res = y - X @ coef
    return max(0.0, 1.0 - float(np.dot(res, res)) / ey)


def leak_path(x, y, max_lag_n, sr):
    """Robust speaker->mic path test.  The DELAY is found with a PHAT-weighted
    (phase-only) cross-correlation: a real acoustic path gives one sharp peak,
    while a performer who merely plays the same pitch as the answer does not
    (plain correlation of two periodic signals peaks at many lags).  The gain
    and rho are then the least-squares values at that delay.
    Returns dict(lag samples, z = peak prominence, a = gain, rho, plausible)."""
    import numpy as np
    x = np.asarray(x, np.float64)
    y = np.asarray(y, np.float64)
    Ly = len(y)
    res = {"lag": 0, "z": 0.0, "dom": 0.0, "a": 0.0, "rho": 0.0, "plausible": False}
    if Ly == 0 or len(x) < Ly + max_lag_n or float(np.dot(y, y)) <= 1e-12:
        return res
    N = 1 << int(math.ceil(math.log2(len(x) + Ly)))
    X = np.fft.rfft(x, N)
    Y = np.fft.rfft(y, N)
    G = X * np.conj(Y)
    r = np.fft.irfft(G / (np.abs(G) + 1e-12), N)[:max_lag_n + 1]
    b = int(np.argmax(r))
    guard = max(1, int(0.001 * sr))
    mask = np.ones(len(r), bool)
    mask[max(0, b - guard):b + guard + 1] = False
    z = float((r[b] - r[mask].mean()) / (r[mask].std() + 1e-12))
    mask2 = np.ones(len(r), bool)
    mask2[max(0, b - 2 * guard):b + 2 * guard + 1] = False
    second = float(r[mask2].max()) if mask2.any() else 0.0
    dom = float(r[b] / second) if second > 1e-12 else 99.0
    lag = max_lag_n - b
    seg = x[b:b + Ly]
    ex = float(np.dot(seg, seg))
    ey = float(np.dot(y, y))
    rt = float(np.dot(seg, y))
    res.update(lag=lag, z=z, dom=dom, a=(rt / ex if ex > 1e-12 else 0.0),
               rho=(rt / math.sqrt(ex * ey) if ex > 1e-12 else 0.0))
    res["plausible"] = (z >= LEAK_Z_MIN and dom >= LEAK_DOMINANCE and
                        int(LEAK_LAG_MIN_S * sr) <= lag <= max_lag_n - int(LEAK_LAG_EDGE_S * sr))
    return res


# ============================================================
# v0.4.13 ADAPTIVE ENVELOPE GATE  (speaker-aware phrase detection)
#   The microphone hears the performer AND the answers the engine plays.
#   The legacy guard looked for a delayed, scaled COPY of the output in the
#   input waveform; loudspeaker colouration, reverberation and clock drift
#   destroy that correlation.  This gate works on BAND-POWER ENVELOPES:
#     mic[b, t]  ~  gL[b] * L[b, t-d] + gR[b] * R[b, t-d] + gM[b] * Mid[b, t-d]
#                   + r1[b] * decay_40ms(L+R)[b, t-d] + r2[b] * decay_120ms(...)
#   (21 bands, 10 ms frames, 40 ms Hann windows; all coefficients >= 0).
#   - frequency-dependent attenuation: one coefficient set per band
#   - acoustic + device delay d: envelope cross-correlation (0-0.8 s)
#   - reverberant energy: the two decaying terms
#   - timing jitter / moderate drift: the reference is dilated by +-20 ms
#     for the gate, and d is re-estimated; the engine aligns input and
#     output by wall-clock time, so different device clocks cannot drift apart
#   - stereo: L, R and Mid (coherent sum of a panned mono voice)
#   What the detector receives is the level of the RESIDUAL: the input
#   minus GATE_MARGIN_DB x the predicted leakage, per band.  A performer
#   who adds energy that the playback does not explain (in ANY band) opens
#   the gate; playback alone does not.  Without playback the residual IS
#   the input (offset 0 dB): detection is exactly v0.4.12.
#   Adaptation never learns the performer as leakage by construction:
#   leakage is the LOWER envelope of the relation (playing only ADDS
#   energy), fitted by asymmetric least squares (expectile, non-negative),
#   only from frames with playback, rate-limited once the model is mature.
#   This is NOT echo cancellation: the recorded audio is never modified.
# ============================================================
GATE_BANDS_HZ = (60.0, 110.0, 160.0, 220.0, 280.0, 355.0, 450.0, 560.0, 710.0, 900.0, 1120.0,
                 1400.0, 1800.0, 2240.0, 2800.0, 3550.0, 4500.0, 5600.0, 7100.0, 9000.0,
                 11200.0, 16000.0)   # ~1/3 octave above 220 Hz (25 Hz bins below)
GATE_SMOOTH = 3                # frames of input averaged for the residual (30 ms)
GATE_WIN_HOPS = 4              # analysis window = 4 detector frames (40 ms)
GATE_MAX_DELAY_S = 0.8         # speaker -> microphone delay search (device latency included)
GATE_FIT_S = 10.0              # the model is fitted on the last 10 s
GATE_FIT_EVERY_S = 0.5
GATE_MARGIN_DB = 6.0           # residual = input - margin x predicted leakage
GATE_JITTER = 2                # frames (+-20 ms) of timing tolerance
GATE_TAUS_S = (0.04, 0.12)     # energy decay constants of the reverberant terms
GATE_W_POS = 0.15              # weight of frames ABOVE the prediction recorded inside a
                               #   phrase (the performer may be playing: lower envelope)
GATE_YOUNG_FRAMES = 100        # ... until 1 s of playback WITHOUT a phrase was seen; then
                               #   phrase frames are not used for the model at all
GATE_W_POS_IDLE = 0.7          # ... outside a phrase (no residual activity was detected)
GATE_TIE = 0.1                 # prior gL = gR (relative to the data term)
GATE_MID_RIDGE = 0.02          # prior: little coherent (Mid) leakage
GATE_RF0_DB = -6.0             # residual floor before it has been measured: leakage - 6 dB
GATE_RF_PCT = 97.0             # residual floor = this percentile of (residual - leakage)
GATE_HEADROOM_DB = 3.0         # a gesture's residual must stand this far above it
GATE_TRIM_LEAD_S = 0.4         # a phrase over playback: leading / trailing stretches
FAINT_DB = 6.0                 # v0.4.21: a phrase whose loud frames stay within this of the
#                                start threshold is answered, but not remembered
GATE_TRIM_TAIL_S = 0.6         #   without residual activity longer than this are cut
GATE_MATURE_FITS = 10          # after this many fits the model changes slowly
GATE_RISE_DB = 1.0             # ... at most +1 dB per fit (2 dB / s)
GATE_FALL_DB = 3.0             # ... at most -3 dB per fit
GATE_MIN_FIT_FRAMES = 40
GATE_CALIBRATING_DB = -300.0   # v0.4.19: offset that marks a calibration frame
REF_WAIT_MAX_S = 0.3           # v0.4.19: time-out for output that never arrives (NOT a delay:
                               #   a frame waits only until its own output is known)
CLOCK_RECENT_S = 0.25          # v0.4.19: unreported sample loss: all callbacks of this span ...
CLOCK_JUMP_S = 0.015           #   ... later than the known time axis by this much
RING_JUMP_S = 0.008            # v0.4.19: a forward step of the time axis that is a gap, not drift
GATE_DELAY_FRAMES = 200        # v0.4.19: a delay estimate after a break needs 2 s
GATE_BRIDGE = 10               # v0.4.19: frames of unknown output bridged with the last known level
GATE_UNKNOWN_MAX = 0.25        # v0.4.19: more of a phrase without usable reference = undecided
CLOCK_WINDOW_S = 2.0           # v0.4.19: StreamClock follows the earliest callbacks of this span
GATE_TAIL_S = 1.0              # playback counts as present this long after it stops
GATE_NOVEL_RUN = 3             # residual frames in a row that count as activity
GATE_NOVEL_MIN_S = 0.12        # a phrase with less residual activity is playback only
GATE_PLAY_SHARE = 0.25         # ... if playback was present in this share of it
GATE_SPARSE = 0.2              # ... or the activity fills less than this of its own span,
GATE_SPARSE_MIN_S = 0.4        #   or lasts less than this in all,
GATE_SPARSE_LEAK = 0.6         #   while this share of that span is predicted leakage
GATE_SPAN_LEAK = 0.85          # ... or this share of the energy around that activity is
                               #   predicted leakage (the gesture > 7.5 dB below the leakage)
GATE_W_POS_LOCAL = 0.3         # the phrase verdict's local model: lower envelope
GATE_LOCAL_MAX = 10.0          # ... no band more than 10 dB above the known strong bands
CONTAM_LIGHT = 0.10            # share of the phrase energy that is predicted leakage
CONTAM_FOLLOW = 0.25           # above: not counted by the live-level follower
CONTAM_HEAVY = 0.50            # above: not stored in Corpus A / influence history
NOT_PLAYING_DB = 25.0          # v0.5.1 corpus only: unpitched and this far below the median phrase
NOT_PLAYING_VOICED = 0.2       #   = room noise / handling, no answer


def not_playing(contam, no_store, voiced, loudness, history):
    """v0.5.1, corpus only: why a phrase is not answered ("" = it is)."""
    import numpy as np
    if contam >= CONTAM_HEAVY:
        return "%.0f %% of its energy is speaker leakage" % (100 * contam)
    if no_store.startswith("hardly"):
        return no_store
    if loudness is not None and len(history) >= 3 and voiced < NOT_PLAYING_VOICED:
        below = float(np.median(history)) - loudness
        if below >= NOT_PLAYING_DB:
            return "no pitch and %.0f dB below the usual playing" % below
    return ""


class EchoGate:
    """Multiband envelope predictor of speaker leakage + residual gate.
    Fed once per detector frame with the microphone block and the two
    output-channel blocks of the SAME wall-clock interval.  Owned by the
    detect thread; the status writer reads plain attributes."""

    def __init__(self, sr, hop, max_phrase_s=12.0, margin_db=GATE_MARGIN_DB):
        import numpy as np
        self.np = np
        self.sr, self.hop = int(sr), int(hop)
        self.hop_s = self.hop / float(sr)
        self.N = GATE_WIN_HOPS * self.hop
        self.win = np.hanning(self.N)
        fq = np.fft.rfftfreq(self.N, 1.0 / sr)
        top = min(GATE_BANDS_HZ[-1], 0.5 * sr)
        self.edges = [f for f in GATE_BANDS_HZ[:-1] if f < 0.8 * top] + [top]
        self.idx = np.searchsorted(fq, self.edges[:-1])
        self.hi = int(np.searchsorted(fq, self.edges[-1]))
        self.B = len(self.edges) - 1
        self.norm = 2.0 / (self.N * float(np.sum(self.win ** 2)))
        self.beta = 10 ** (margin_db / 10.0)
        self.J = GATE_JITTER
        self.Dmax = int(round(GATE_MAX_DELAY_S / self.hop_s))
        self.fit_n = int(round(GATE_FIT_S / self.hop_s))
        self.fit_every = max(1, int(round(GATE_FIT_EVERY_S / self.hop_s)))
        self.H = int(round((max(GATE_FIT_S, max_phrase_s) + 10.0) / self.hop_s))
        self.M, self.RL, self.RR, self.RM, self.E1, self.E2 = (
            np.zeros((2 * self.H, self.B)) for _ in range(6))
        self.LV = np.full(2 * self.H, -200.0)
        self.PH = np.zeros(2 * self.H, bool)       # frame recorded inside a phrase
        self.REL = np.full(2 * self.H, np.nan)     # residual - predicted leakage (dB)
        self.rel_hist = collections.deque(maxlen=3000)   # ... of playback-only frames
        self.rf = GATE_RF0_DB                      # residual floor rel. to the leakage
        self.lift = -200.0
        self.p = self.H
        self.frames = 0
        self.last_missing = -10 ** 9   # v0.4.19: last frame without a known reference
        self.missing_run = 0
        self.UN = np.zeros(2 * self.H, bool)       # ... per frame (also: a break in the input)
        self.noise_b = None            # v0.4.19: band powers of the learned room noise
        self.saved = None              # ... and what the gate knew before it
        self.ref_ok = True
        self.wm, self.wl, self.wr = (np.zeros(self.N) for _ in range(3))
        self.ak = [1.0 - math.exp(-self.hop_s / t) for t in GATE_TAUS_S]
        self.e1, self.e2 = np.zeros(self.B), np.zeros(self.B)
        self.ref_idle = 10 ** 9
        self.d, self.d_cand, self.d_corr = None, None, 0.0
        self._corr_at_d = 0.0
        self.g = np.zeros((self.B, 5))
        self.learned = False
        self.calibrated = False
        self.band_seen = np.zeros(self.B, bool)
        self.g_cal = None
        self.n_idle = 0                # frames of playback seen outside phrases
        self.nb = np.zeros(self.B)
        self.nb_set = False
        self.fits = 0
        self.since_fit = 0
        self.coupling_db = None
        self.playing = False
        self.frozen = False            # the detector is inside a phrase: do not adapt
        self.raw_db, self.leak_db, self.resid_db, self.frac = -200.0, -200.0, -200.0, 1.0

    # ---------------- analysis ----------------
    def _bands(self, x):
        np = self.np
        X = np.fft.rfft(x * self.win)
        return np.add.reduceat((X.real ** 2 + X.imag ** 2)[:self.hi], self.idx) * self.norm, X

    def feed(self, mic, rl, rr, quiet=False, in_phrase=False, ref_ok=True, cut=False):
        """One frame.  Returns (offset_db <= 0, playback_present): the
        detector adds the offset to the frame level (= level of the
        residual) and holds its noise floor while playback is present."""
        np = self.np
        h = self.hop
        self.frozen = bool(in_phrase)
        self.ref_ok = bool(ref_ok)
        self.missing_run = 0 if ref_ok else self.missing_run + 1
        if not ref_ok or cut:
            self.last_missing = self.frames
        mic = np.asarray(mic, np.float64)
        rl = np.asarray(rl, np.float64)
        rr = np.asarray(rr, np.float64)
        raw = 20 * math.log10(math.sqrt(float(np.mean(mic * mic)) + 1e-20) + 1e-12)
        ref_on = len(rl) == h and len(rr) == h and \
            max(float(np.max(np.abs(rl))), float(np.max(np.abs(rr)))) > 1e-6
        # unknown is not "nothing played": the idle time stands still for 1 s
        if ref_on:
            self.ref_idle = 0
        elif ref_ok or self.missing_run * self.hop_s > 1.0:
            self.ref_idle += 1
        for w, x in ((self.wm, mic), (self.wl, rl), (self.wr, rr)):
            w[:-h] = w[h:].copy()
            w[-h:] = x if len(x) == h else 0.0
        M, _ = self._bands(self.wm)
        if self.ref_idle <= GATE_WIN_HOPS:
            RL, XL = self._bands(self.wl)
            RR, XR = self._bands(self.wr)
            Xm = 0.5 * (XL + XR)
            RM = np.add.reduceat((Xm.real ** 2 + Xm.imag ** 2)[:self.hi], self.idx) * self.norm
            s = RL + RR
        else:
            RL = RR = RM = s = np.zeros(self.B)
        if not ref_ok and self.missing_run <= GATE_BRIDGE:
            # a short hole: assume the last known level, so that leakage does
            # not look like a performer.  Never used for learning (see UN).
            q = self.p - self.missing_run
            RL, RR, RM = self.RL[q], self.RR[q], self.RM[q]
            s = RL + RR
        self.e1 += self.ak[0] * (s - self.e1)
        self.e2 += self.ak[1] * (s - self.e2)
        if self.ref_idle > 500:
            self.e1[:] = 0.0
            self.e2[:] = 0.0
        p = self.p
        self.M[p], self.RL[p], self.RR[p], self.RM[p] = M, RL, RR, RM
        self.E1[p], self.E2[p], self.LV[p] = self.e1, self.e2, raw
        self.PH[p] = self.frozen
        self.UN[p] = not ref_ok or bool(cut)
        self.p += 1
        if self.p == 2 * self.H:
            for a in (self.M, self.RL, self.RR, self.RM, self.E1, self.E2, self.LV, self.PH,
                      self.REL, self.UN):
                a[:self.H] = a[self.H:]
            self.p = self.H
        self.frames += 1
        tail = (self.d if self.d is not None else self.Dmax) + int(GATE_TAIL_S / self.hop_s)
        self.playing = self.ref_idle < tail
        usable = self.usable()
        if quiet and not self.playing and usable:
            if not self.nb_set:
                self.nb[:] = M
                self.nb_set = True
            else:
                self.nb += np.where(M < self.nb, 0.2, 0.02) * (M - self.nb)
        frac, leak = 1.0, 0.0
        if self.playing and self.learned:
            pred = self._pred_now()
            Ms = self.M[self.p - GATE_SMOOTH:self.p].mean(axis=0)
            # the leakage in a band cannot exceed what the microphone hears there
            leak = float(np.minimum(pred, Ms).sum())
            tot = float(Ms.sum())
            if tot > 1e-30:
                frac = min(1.0, float(np.maximum(Ms - self.beta * pred, 0.0).sum()) / tot)
        off = 10 * math.log10(max(frac, 1e-20))
        self.raw_db, self.frac = raw, frac
        self.leak_db = 10 * math.log10(leak + 1e-20)
        self.resid_db = max(raw + off, -200.0)
        # RESIDUAL FLOOR: what the model leaves over when only playback
        # sounds (measured outside phrases and on phrases judged playback
        # only).  A gesture must stand above it - the gate is exactly as
        # sensitive as the prediction is good in this room, for this material.
        self.REL[p] = np.nan
        self.lift = -200.0
        if leak > 4.0 * max(float(self.nb.sum()), 1e-12):
            rel = self.resid_db - self.leak_db
            self.REL[p] = rel
            if not self.frozen and usable:
                self.rel_hist.append(rel)
                self.n_idle += 1
            self.lift = self.leak_db + self.rf + GATE_HEADROOM_DB
        if self.playing:
            self.since_fit += 1
            if self.since_fit >= self.fit_every and not (self.frozen and self.learned):
                # the model is not adapted while a phrase is being recorded
                # (the performer is probably playing); it is refitted, with
                # that phrase in view, when the phrase is judged
                self.fit()
        return off, self.playing, self.lift

    # ---------------- v0.4.19: unknown reference, learned room noise ----------------
    def _reach(self):
        """frames after an unknown one whose explanation still depends on it:
        delay + jitter + analysis window + the reverberant memory."""
        return (self.d if self.d is not None else self.Dmax) + self.J + GATE_WIN_HOPS + \
            int(GATE_TAUS_S[1] / self.hop_s)

    def usable(self):
        return self.frames - 1 - self.last_missing > self._reach()

    def _usable_rows(self, lo, hi):
        """bool per frame of [lo, hi): is its reference completely known?"""
        np = self.np
        k = self._reach()
        a = max(lo - k, 0)
        c = np.concatenate([[0], np.cumsum(self.UN[a:hi])])
        i = np.arange(lo - a, hi - a)
        return c[i + 1] - c[np.maximum(i - k, 0)] == 0

    def mark_unknown(self, n):
        """the last n frames were judged with a reference that turned out to
        be wrong (sample loss that no flag announced)."""
        n = min(int(n), self.H, self.frames)
        if n > 0:
            self.UN[self.p - n:self.p] = True
            self.last_missing = max(self.last_missing, self.frames - 1)

    def learn_noise(self, n):
        """The detector has just taken steady input for room noise: measure
        its spectrum (last n frames, predicted leakage removed) and keep the
        statistics from before it."""
        np = self.np
        n = min(n, self.frames)
        if n < 5:
            return
        M = self.M[self.p - n:self.p]
        if self.playing and self.learned and self.d is not None:
            M = np.maximum(M - np.einsum("tbk,bk->tb", self._feat(self.p - n - self.J, self.p - self.J,
                                                                  "mean"), self.g), 0.0)
        if self.saved is None:
            self.saved = (self.nb.copy(), list(self.rel_hist), self.rf)
        self.noise_b = np.median(M, axis=0)

    def noise_settled(self):
        """accepted as the room: it belongs to the noise bands, so that the
        leakage model does not absorb it."""
        if self.noise_b is not None:
            self.nb = self.np.maximum(self.nb, self.noise_b)

    def noise_ended(self):
        """it was a gesture, or the noise has stopped: what it left in the
        gate's statistics goes with it."""
        if self.saved is not None:
            nb, rel, rf = self.saved
            self.nb = self.np.minimum(self.nb, nb)
            self.rel_hist.clear()
            self.rel_hist.extend(rel)
            self.rf = rf
        self.saved = self.noise_b = None

    def noise_expect(self):
        """level the residual would have now if the learned noise were still
        sounding (dBFS); None without one."""
        if self.noise_b is None:
            return None
        x = self.noise_b
        if self.playing and self.learned:
            x = self.np.maximum(x - (self.beta - 1.0) * self._pred_now(), 0.0)
        return 10 * math.log10(float(x.sum()) + 1e-20)

    def young(self):
        """True until the model has seen 1 s of playback outside any phrase
        (or in a phrase judged playback-only)."""
        return self.n_idle < GATE_YOUNG_FRAMES

    def _update_rf(self):
        if len(self.rel_hist) >= 50:
            self.rf = clamp(float(self.np.percentile(self.rel_hist, GATE_RF_PCT)), -20.0, 0.0)

    def _pred_now(self):
        c = self.p - 1 - self.d
        J = self.J
        g = self.g
        return (g[:, 0] * self.RL[c - J:c + J + 1].max(axis=0) +
                g[:, 1] * self.RR[c - J:c + J + 1].max(axis=0) +
                g[:, 2] * self.RM[c - J:c + J + 1].max(axis=0) +
                g[:, 3] * self.E1[c] + g[:, 4] * self.E2[c])

    def _feat(self, lo, hi, mode):
        """(n, B, 5) features of frames [lo, hi): the delayed reference,
        dilated (mode 'max', the gate) or smoothed (mode 'mean', the fit)
        over +-GATE_JITTER frames, and the two decaying terms."""
        np = self.np
        from scipy.ndimage import maximum_filter1d, uniform_filter1d
        f = maximum_filter1d if mode == "max" else uniform_filter1d
        d, J = self.d, self.J
        out = np.empty((hi - lo, self.B, 5))
        for k, R in enumerate((self.RL, self.RR, self.RM)):
            out[:, :, k] = f(R[lo - d - J:hi - d + J], size=2 * J + 1, axis=0,
                             mode="nearest")[J:-J]
        out[:, :, 3] = self.E1[lo - d:hi - d]
        out[:, :, 4] = self.E2[lo - d:hi - d]
        return out

    # ---------------- adaptation ----------------
    def _delay(self, lo, hi):
        """Speaker -> microphone delay in frames: cross-correlation of the
        ONSET functions (positive changes of the band amplitude envelopes;
        reverberation smears a level, not the moment it rises), weighted by
        the input's band energy.  Returns (lag, correlation at that lag)."""
        np = self.np
        D = self.Dmax
        A = np.sqrt(self.RL[lo - D - 1:hi] + self.RR[lo - D - 1:hi])
        A = np.maximum(np.diff(A, axis=0), 0.0)
        Mx = np.sqrt(np.maximum(self.M[lo - 1:hi] - self.nb, 0.0))
        Mx = np.maximum(np.diff(Mx, axis=0), 0.0)
        n = hi - lo
        Mc = Mx - Mx.mean(axis=0)
        em = (Mc * Mc).sum(axis=0)
        if float(em.sum()) <= 1e-30:
            return None, 0.0
        w = em / em.sum()
        corr = np.zeros(D + 1)
        for lag in range(D + 1):
            S = A[D - lag:D - lag + n]
            Sc = S - S.mean(axis=0)
            den = np.sqrt((Sc * Sc).sum(axis=0) * em) + 1e-30
            corr[lag] = float((w * (Sc * Mc).sum(axis=0) / den).sum())
        b = int(np.argmax(corr))
        self._corr_at_d = float(corr[self.d]) if self.d is not None and self.d <= D else 0.0
        return b, float(corr[b])

    def fit(self, calibration=False, frames=None):
        """Refit the leakage model on the recent frames with playback."""
        np = self.np
        from scipy.optimize import nnls
        from scipy.ndimage import uniform_filter1d
        self.since_fit = 0
        J = self.J
        k = min(self.frames - J, frames or self.fit_n, self.H - self.Dmax - 4 * J - 4)
        # v0.4.19: frames whose reference is unknown (not silent) explain nothing
        room = self.frames - 1 - self.last_missing - self.Dmax - self._reach()
        if calibration and k > room:
            return False                 # never a calibration from half of the test sound
        short = room < min(k, GATE_DELAY_FRAMES)       # too little after a break to judge the delay
        if short and self.d is None:
            return False
        k = min(k, room)
        lo, hi = self.p - k - J, self.p - J
        if k < GATE_MIN_FIT_FRAMES or float(self.E2[lo - self.Dmax:hi].sum()) <= 0.0:
            return False
        cand, c = self._delay(lo, hi)
        self.d_corr = c
        if cand is not None and not short and (c >= 0.35 or (self.d is None and c >= 0.2)
                                 or (calibration and c >= 0.2)):
            cand = max(J, cand)
            if self.d is None or calibration:
                self.d = cand
            elif abs(cand - self.d) >= 2 and self.d_cand is not None \
                    and abs(cand - self.d_cand) <= 1 and c >= 0.5 \
                    and c - self._corr_at_d >= 0.15:
                # a changed delay: seen twice, clearly, and clearly better
                # than the current one (a held tone has no onsets to go by)
                self.d = cand
            self.d_cand = cand
        if self.d is None:
            return False
        F = self._feat(lo, hi, "mean")
        Y = np.maximum(uniform_filter1d(self.M[lo - J:hi + J], size=2 * J + 1, axis=0,
                                        mode="nearest")[J:-J] - self.nb, 0.0)
        act = F.sum(axis=(1, 2))
        sel = act > max(1e-11, 1e-4 * float(act.max()))
        if int(sel.sum()) < GATE_MIN_FIT_FRAMES:
            return False
        # frames recorded inside a phrase: while the model is young they are
        # fitted as a lower envelope (the first answer IS a phrase); later
        # they are NOT used at all - the performer may be in them, and a
        # lower envelope of fluctuating leakage would drag the model down.
        # The model then learns from playback heard outside phrases and
        # from phrases judged playback-only (which count as idle).
        if not self.young() and not calibration:
            sel &= ~self.PH[lo:hi]
            if int(sel.sum()) < GATE_MIN_FIT_FRAMES:
                return False
        Fs, Ys = F[sel], Y[sel]
        wpos = np.where(self.PH[lo:hi][sel], GATE_W_POS, GATE_W_POS_IDLE)
        if calibration:
            wpos = np.full(len(Fs), GATE_W_POS_IDLE)
        g_new, fitted = self._solve(Fs, Ys, wpos, self.g if self.learned else None, True)
        # bands without playback in this window keep what they had; bands
        # never seen take the median of the known ones (a typical gain), so
        # the first sound with energy there is neither ignored nor inflated
        keep = ~fitted & self.band_seen
        g_new[keep] = self.g[keep]
        self.band_seen |= fitted
        if self.band_seen.any() and not self.band_seen.all():
            g_new[~self.band_seen] = np.median(g_new[self.band_seen], axis=0)
        pn = np.einsum("tbk,bk->b", Fs, g_new) / len(Fs)
        if self.learned and not calibration and self.fits >= GATE_MATURE_FITS:
            # a mature model moves slowly: the room does not change in half a
            # second, a performer playing along with the answer does
            po = np.einsum("tbk,bk->b", Fs, self.g) / len(Fs)
            for b in range(self.B):
                if fitted[b] and po[b] > 1e-30 and pn[b] > 1e-30:
                    r = pn[b] / po[b]
                    lim = clamp(r, 10 ** (-GATE_FALL_DB / 10.0), 10 ** (GATE_RISE_DB / 10.0))
                    g_new[b] *= lim / r
                    pn[b] *= lim / r
        if self.g_cal is not None and not calibration:
            # a calibrated model is trusted: later fits may not predict more
            # than +3 dB above what the calibration sound measured
            pc = np.einsum("tbk,bk->b", Fs, self.g_cal) / len(Fs)
            for b in range(self.B):
                if fitted[b] and pc[b] > 1e-30 and pn[b] > 2.0 * pc[b]:
                    g_new[b] *= 2.0 * pc[b] / pn[b]
        self.g = g_new
        self.learned = True
        self.fits += 1
        self._update_rf()
        # broadband coupling = leakage power / output power for a white,
        # uncorrelated stereo reference (independent of what was played)
        gm = float(np.median((0.5 * (g_new[:, 0] + g_new[:, 1]) + 0.25 * g_new[:, 2] +
                              g_new[:, 3] + g_new[:, 4])[self.band_seen]))
        if gm > 1e-30:
            self.coupling_db = 10 * math.log10(gm)
        return True

    def _solve(self, Fs, Ys, wpos, g0, strict):
        """Per band: non-negative, asymmetric least squares of the input
        band power Ys (n, B) on the reference features Fs (n, B, 5).
        wpos = weight of frames ABOVE the fit (scalar or (n,)); g0 = a model
        to start the weights from.  strict = the rules of the session model:
        a band counts as fitted only where the playback had real energy
        (within 20 dB of its strongest band - the skirts of a tone in the
        neighbouring bands say nothing) and its leakage rose 6 dB above the
        microphone noise (otherwise its gain is UNKNOWN, not zero).
        Returns (g (B, 5), fitted (B,) bool)."""
        np = self.np
        from scipy.optimize import nnls
        g_new = np.zeros((self.B, 5))
        fitted = np.zeros(self.B, bool)
        wpos = np.broadcast_to(np.asarray(wpos, float), (len(Fs),))
        bref = np.sqrt(np.mean(Fs[:, :, 3] ** 2, axis=0))
        bmin = (1e-2 if strict else 1e-3) * float(bref.max())
        for b in range(self.B):
            A, y = Fs[:, b, :], Ys[:, b]
            sc = np.sqrt(np.mean(A * A, axis=0))
            ok = sc > 1e-30
            if bref[b] <= bmin or not ok.any():
                continue
            if strict and float(np.percentile(y, 95)) <= 3.0 * float(self.nb[b]):
                continue
            fitted[b] = True
            if float(y.max()) <= 0.0:
                continue
            An = A[:, ok] / sc[ok]
            w = np.ones(len(y))
            if g0 is not None:
                w = np.where(y - A @ g0[b] > 0, wpos, 1.0)
            # PRIOR for what the data cannot tell: one voice at one pan
            # position makes L, R and Mid proportional - then both speakers
            # are assumed to leak alike (gL = gR) and incoherently (little
            # Mid), so the model also holds for the next voice elsewhere in
            # the stereo image.  Weak: independent L / R material overrides it.
            idx = np.cumsum(ok) - 1
            reg = []
            if ok[0] and ok[1]:
                s0 = 0.5 * (sc[0] + sc[1])
                r = np.zeros(int(ok.sum()))
                r[idx[0]], r[idx[1]] = s0 / sc[0], -s0 / sc[1]
                reg.append(r * math.sqrt(GATE_TIE * len(y)))
            if ok[2]:
                r = np.zeros(int(ok.sum()))
                r[idx[2]] = math.sqrt(GATE_MID_RIDGE * len(y))
                reg.append(r)
            R = np.array(reg) if reg else np.zeros((0, int(ok.sum())))
            x = np.zeros(int(ok.sum()))
            for _ in range(4):
                sw = np.sqrt(w)
                x, _r = nnls(np.vstack([An * sw[:, None], R]),
                             np.concatenate([y * sw, np.zeros(len(R))]))
                w = np.where(y - An @ x > 0, wpos, 1.0)
            g_new[b, ok] = x / sc[ok]
        return g_new, fitted

    def calibrate(self, frames):
        """Fit from the calibration sound (nothing else was playing)."""
        ok = self.fit(calibration=True, frames=frames)
        self.calibrated = bool(ok)
        if ok:
            self.n_idle = max(self.n_idle, GATE_YOUNG_FRAMES)
            self.g_cal = self.g.copy()
            self.fits = max(self.fits, GATE_MATURE_FITS)   # trusted from the start
        return ok

    # ---------------- phrase verdict ----------------
    def verdict(self, n_start, n_end, off_db, trim=True, pre_s=0.25):
        """Judge the phrase that covers frames [now - n_start, now - n_end)
        with the CURRENT model (so a phrase that began before the model
        existed is judged in hindsight).  off_db = the detector's end
        threshold without playback.  Returns a dict:
          playback_only  the residual never showed sustained activity
          play_share     share of the phrase with playback at the microphone
          leak_share     share of the phrase ENERGY that is predicted leakage
          novel_s        seconds of residual activity (runs >= 30 ms)
          trim           (first, last) frame of the phrase to keep, when a
                         lead-in / tail without residual activity is cut"""
        np = self.np
        res = {"playback_only": False, "play_share": 0.0, "leak_share": 0.0,
               "novel_s": None, "known": True}
        span = self.H - self.Dmax - 4 * self.J - 4
        lo, hi = self.p - min(n_start, span), self.p - max(n_end, 0)
        if hi - lo < 1:
            return res
        # v0.4.19: where the reference is unknown nothing can be said about the
        # origin of the sound.  Too much of it: undecided - the phrase is kept
        # whole, marked "unknown", and nothing is learned from it.
        good = self._usable_rows(lo, hi)
        if 1.0 - float(good.mean()) > GATE_UNKNOWN_MAX:
            res["known"] = False
            return res
        if float(self.E2[max(lo - self.Dmax, 0):hi].sum()) <= 0.0:
            return res                                  # no playback near this phrase
        self.fit()
        if self.d is None:
            res["known"] = False
            return res
        # LOCAL model.  The session model is an average over what has been
        # played; one sound - a few sinusoids, each on its own room
        # resonance, in bands the model has hardly heard - can leak 20 dB
        # more or less.  So the question is asked afresh for THIS phrase:
        # can playback alone explain what the microphone heard?  The same
        # non-negative fit, on the phrase and its surroundings (1.5 s
        # before, 0.6 s after), as a lower envelope.  The surroundings hold
        # playback without the performer, and a gesture has its own onsets
        # and endings: neither can be explained by scaling the playback.
        # The prediction used below is the larger of the two models.
        from scipy.ndimage import uniform_filter1d
        J = self.J
        c_lo = max(lo - int(1.5 / self.hop_s), self.p - span)
        c_hi = min(self.p - J, hi + int(0.6 / self.hop_s))
        Fmax = self._feat(lo, hi, "max")
        pred = np.einsum("tbk,bk->tb", Fmax, self.g) if self.learned else \
            np.zeros((hi - lo, self.B))
        if c_hi - c_lo >= GATE_MIN_FIT_FRAMES:
            Fc = self._feat(c_lo, c_hi, "mean")
            Yc = np.maximum(uniform_filter1d(self.M[c_lo - J:c_hi + J], size=2 * J + 1, axis=0,
                                             mode="nearest")[J:-J] - self.nb, 0.0)
            act = Fc.sum(axis=(1, 2))
            sel = act > max(1e-11, 1e-4 * float(act.max()))
            sel &= self._usable_rows(c_lo, c_hi)
            if int(sel.sum()) >= GATE_MIN_FIT_FRAMES:
                g_loc, _f = self._solve(Fc[sel], Yc[sel], GATE_W_POS_LOCAL, None, False)
                if self.learned and int(self.band_seen.sum()) >= 3:
                    # physical bound: no band leaks more than 10 dB above
                    # the strongest bands the session model knows
                    tot_g = self.g[self.band_seen].sum(axis=1)
                    cap = GATE_LOCAL_MAX * float(np.percentile(tot_g, 90))
                    tl = g_loc.sum(axis=1)
                    over = tl > cap
                    g_loc[over] *= (cap / tl[over])[:, None]
                pred = np.maximum(pred, np.einsum("tbk,bk->tb", Fmax, g_loc))
        M = self.M[lo:hi]
        Ms = uniform_filter1d(self.M[lo - GATE_SMOOTH:hi], size=GATE_SMOOTH, axis=0,
                              origin=(GATE_SMOOTH - 1) // 2, mode="nearest")[GATE_SMOOTH:]
        tot = np.maximum(Ms.sum(axis=1), 1e-30)
        frac = np.minimum(np.maximum(Ms - self.beta * pred, 0.0).sum(axis=1) / tot, 1.0)
        eff = self.LV[lo:hi] + 10 * np.log10(np.maximum(frac, 1e-20))
        ptot = 10 * np.log10(np.minimum(pred, Ms).sum(axis=1) + 1e-20)
        novel = eff > np.maximum(off_db, ptot + self.rf + GATE_HEADROOM_DB - 3.0)
        run, n_novel, first, last = 0, 0, None, None
        for i, v in enumerate(list(novel) + [False]):
            if v:
                run += 1
            else:
                if run >= GATE_NOVEL_RUN:
                    n_novel += run
                    first = i - run if first is None else first
                    last = i
                run = 0
        present = pred.sum(axis=1) > max(float(self.nb.sum()), 1e-12)
        res["play_share"] = float(present.mean())
        res["novel_s"] = n_novel * self.hop_s
        # the gesture, if there is one, is where the residual is active:
        # [first, last] plus a little before and after.  If even there
        # nearly all the energy is predicted leakage, whatever stood out is
        # too weak to be told from what the model cannot predict.
        res["span_leak"], res["density"] = 0.0, 1.0
        if first is not None:
            res["density"] = n_novel / float(max(last - first, 1))
            sa = max(0, first - int(pre_s / self.hop_s))
            sb = min(hi - lo, last + int(0.3 / self.hop_s))
            res["span_leak"] = float(np.minimum(M[sa:sb], pred[sa:sb]).sum() /
                                     max(float(M[sa:sb].sum()), 1e-30))
        # ... and scattered or brief bits of residual in a span that is
        # mostly leakage are the notes of an answer, each on its own room
        # resonance, not a gesture
        res["playback_only"] = res["play_share"] >= GATE_PLAY_SHARE and (
            res["novel_s"] < GATE_NOVEL_MIN_S or res["span_leak"] >= GATE_SPAN_LEAK or
            (res["span_leak"] >= GATE_SPARSE_LEAK and
             (res["density"] < GATE_SPARSE or res["novel_s"] < GATE_SPARSE_MIN_S)))
        if res["playback_only"]:
            # what this phrase left over IS the residual floor: learn it
            rel = eff - ptot
            self.rel_hist.extend(float(v) for v in rel[present & good & np.isfinite(rel)])
            self._update_rf()
            self.PH[lo:hi][good] = False      # these frames are playback: learn from them
            self.n_idle += int((present & good).sum())
            self.fit()
        a, b = 0, hi - lo
        if first is not None and not res["playback_only"] and trim and good.all():
            # the phrase is where the RESIDUAL is active: a lead-in or a tail
            # that is only playback (the phrase was started, or kept alive,
            # by leakage) is not part of the gesture
            if first * self.hop_s > GATE_TRIM_LEAD_S and present[:first].mean() > 0.5:
                a = max(0, first - int(pre_s / self.hop_s))
            if (b - last) * self.hop_s > GATE_TRIM_TAIL_S and present[last:].mean() > 0.5:
                b = min(b, last + int(0.3 / self.hop_s))
            if a > 0 or b < hi - lo:
                self.PH[lo:lo + a] = False
                self.PH[lo + b:hi] = False
                res["trim"] = (a, b)
                res["play_share"] = float(present[a:b].mean())
        gd = good[a:b]
        res["leak_share"] = float(np.minimum(M[a:b], pred[a:b])[gd].sum() /
                                  max(float(M[a:b][gd].sum()), 1e-30))
        return res

    def state(self, in_phrase=False):
        if not self.ref_ok:
            return "NO REFERENCE (output timing unknown)"
        if not self.playing:
            return "idle (no playback)"
        if not self.learned:
            return "learning"
        if in_phrase or self.frac >= 0.5:
            return "open (residual activity)"
        return "holding (playback explained)"


def calibration_burst(sr, level=0.3, seed=20413):
    """v0.4.13 optional start-up calibration sound, (n, 2) float32, 1.35 s:
    0.6 s of pulsed pink noise from the LEFT channel, 0.15 s pause, 0.6 s
    from the RIGHT.  Irregular pulses give the delay; the two halves give
    each speaker's own path."""
    import numpy as np
    rng = np.random.default_rng(seed)
    part, gap = int(0.6 * sr), int(0.15 * sr)

    def noise(n):
        X = np.fft.rfft(rng.standard_normal(n))
        f = np.fft.rfftfreq(n, 1.0 / sr)
        X[(f < 60) | (f > min(16000.0, 0.45 * sr))] = 0
        X[1:] /= np.sqrt(np.maximum(f[1:], 60.0))
        x = np.fft.irfft(X, n)
        return x / np.max(np.abs(x))

    def pulses(n, pattern):
        env = np.zeros(n)
        pos, k = 0, 0
        e = int(0.004 * sr)
        while pos < n:
            on, off = pattern[k % len(pattern)]
            a, b = pos, min(n, pos + int(on * sr))
            if b - a > 2 * e:
                env[a:b] = 1.0
                env[a:a + e] = raised_cosine(e, True)
                env[b - e:b] = raised_cosine(e, False)
            pos = b + int(off * sr)
            k += 1
        return env
    out = np.zeros((2 * part + gap, 2), np.float32)
    out[:part, 0] = level * noise(part) * pulses(part, [(0.07, 0.03), (0.05, 0.04), (0.09, 0.03),
                                                        (0.06, 0.05), (0.08, 0.04)])
    out[part + gap:, 1] = level * noise(part) * pulses(part, [(0.06, 0.04), (0.09, 0.03),
                                                              (0.05, 0.05), (0.08, 0.03),
                                                              (0.07, 0.04)])
    return out


# ============================================================
# v0.4.14 AUTOMATIC MICROPHONE AND GATE CALIBRATION  (--auto-calib 1,
#   adaptive gate only).  Three stages before phrase detection starts,
#   driven frame by frame from the detect thread (no extra thread, nothing
#   blocks an audio callback):
#     A  ROOM NOISE (1.5 s, nothing played): frame levels (10 ms) of the
#        microphone -> noise level (trimmed power mean, 5-95 %), the noise
#        FLOOR the detector itself would learn (30th percentile) and the
#        highest noise level held for 30 ms (99.5th percentile of the
#        3-frame running minimum = what the onset rule tests).  Digital
#        silence, a noise level above -30 dBFS or a 5-95 % spread above
#        20 dB (someone played or spoke) make the measurement invalid.
#     B  SPEAKER LEAKAGE: the v0.4.13 calibration_burst() (pulsed pink
#        noise, left then right) and EchoGate.calibrate() exactly as before
#        (delay, per-band path gains).  In addition the received level per
#        side: microphone power on the frames where THAT side's pulses were
#        on at the measured delay (and on for +-20 ms: no transitions), the
#        room noise power subtracted.  Coupling = leakage - test-sound
#        level; the leakage of an ANSWER = the louder side's coupling +
#        the response level (-18 dBFS, ROLE_TARGET_DB).
#     C  LIVE INSTRUMENT (1 s get-ready + 5 s): the same frame levels.
#        Activity = 30 ms-held level >= max(floor + 6, noise peak + 3) dB.
#        Gestures (activity runs, gaps < 0.1 s merged) are cut into 0.5 s
#        chunks; each chunk contributes its 30 ms-held PEAK - the quantity
#        the onset rule compares with the start threshold.  Gaps never
#        count; a chunk that only continues the decay of the previous one
#        and the rising first chunk of a crescendo are left out (they are
#        not levels the performer plays at).  Typical = upper quartile of
#        the chunk peaks (the prompt asks for soft AND normal passages, so
#        the median may be a soft one), soft = 15th percentile.
#   SENSITIVITY (dB above the floor; start threshold = floor + S, end
#   threshold 4 dB lower - PhraseDetector unchanged):
#     S_lo = 4 (hysteresis) + (noise peak - floor) + 1.5   the END threshold
#            clears the loudest held room noise: phrases can end
#     S_hi = soft - 6 - floor     soft playing stays 6 dB above the START
#            threshold
#     S = clamp(original, S_lo, S_hi): the user's value is kept unless the
#         measurements prove it unsafe on one side.  S_hi < S_lo (soft
#         playing inside the room noise): S = S_lo - phrases must be able
#         to end - and the limit is reported.
#   NOT CHANGED by the calibration: the gate's operating constants (6 dB
#   margin, 3 dB headroom, residual floor learning) - they were tuned for
#   false-trigger safety in v0.4.13.  It seeds the detector's noise floor,
#   the gate's room-noise bands (stage A) and its leakage path (stage B);
#   during playback the gate decides as before.  The report PREDICTS with
#   the gate's own rule whether typical / soft playing stands out of an
#   answer's leakage (per band, perfect-model assumption).
#   A failed or interrupted calibration changes nothing: the original
#   sensitivity and floor stay and the session continues as in v0.4.13
#   (a valid stage B keeps its leakage model, as Calibration_sound did).
#   Nothing recorded here reaches a phrase, a corpus, the influence history
#   or the level follower; the detector is held (no onset possible) until
#   the input has been quiet for 0.3 s after stage C (at most 3 s).
# ============================================================
AUTOCAL_NOISE_S = 1.5
AUTOCAL_LEAK_TAIL_S = 0.5          # stage B lasts burst + max delay + this
AUTOCAL_LEAD_S = 1.0               # stage C: get ready, then ...
AUTOCAL_LIVE_S = 5.0               # ... 5 s of playing
AUTOCAL_SETTLE_QUIET_S = 0.3       # detection resumes after this much quiet
AUTOCAL_SETTLE_MAX_S = 3.0         # ... or after this long in any case
AUTOCAL_FLOOR_PCT = 30.0           # = the detector's own floor estimator
AUTOCAL_NOISE_PEAK_PCT = 99.5
AUTOCAL_NOISE_MAX_DB = -30.0
AUTOCAL_NOISE_SPREAD_DB = 20.0
AUTOCAL_ACT_FLOOR_DB = 6.0         # activity: 6 dB over the floor ...
AUTOCAL_ACT_PEAK_DB = 3.0          # ... and 3 dB over the loudest held noise
AUTOCAL_GAP_S = 0.1
AUTOCAL_CHUNK_S = 0.5
AUTOCAL_TAIL_DROP_DB = 6.0
AUTOCAL_SOFT_PCT = 15.0           # soft passages = this percentile of the chunk peaks
AUTOCAL_TYP_PCT = 75.0            # normal playing = the upper quartile (the prompt asks
                                  #   for soft AND normal passages: the median can be soft)
AUTOCAL_OVER_MAX_DB = 30.0        # gate-margin search range (+-30 dB)
AUTOCAL_MIN_CHUNKS = 3
AUTOCAL_MIN_ACTIVE_S = 0.3
AUTOCAL_SOFT_MARGIN_DB = 6.0
AUTOCAL_END_MARGIN_DB = 1.5
AUTOCAL_LOW_SNR_DB = 12.0
AUTOCAL_CLIP = 0.999
AUTOCAL_CLIP_N = 3
AUTOCAL_LEAK_MIN_DB = 3.0          # leakage below noise + 3 dB = not heard
AUTOCAL_REF_ON = 0.1               # a test-sound frame is "on" above 10 % of its peak power
AUTOCAL_MAX_DROPS = 5
AUTOCAL_SENS_RANGE = (3.0, 40.0)


def _held3(db):
    """30 ms-held level: running minimum over 3 frames (the onset rule
    needs 3 consecutive frames above the start threshold)."""
    import numpy as np
    db = np.asarray(db, float)
    if len(db) < 3:
        return db.copy()
    return np.minimum.reduce([db, np.r_[db[:1], db[:-1]], np.r_[db[:2], db[:-2]]])


def autocal_noise_stats(db, peak):
    """Stage A.  db = frame levels (dBFS), peak = largest |sample|."""
    import numpy as np
    db = np.asarray(db, float)
    r = {"valid": False, "fatal": False, "why": ""}
    if len(db) < 10 or peak < 1e-7 or float(np.max(db)) < PhraseDetector.CALIB_MIN_DB:
        r.update(fatal=True, why="no microphone signal (digital silence - is the input "
                                 "connected, unmuted and selected?)")
        return r
    p5, floor, p95 = np.percentile(db, [5, AUTOCAL_FLOOR_PCT, 95])
    pw = 10 ** (db / 10.0)
    level = 10 * math.log10(float(np.mean(pw[(db >= p5) & (db <= p95)])) + 1e-30)
    hi = float(np.percentile(_held3(db), AUTOCAL_NOISE_PEAK_PCT))
    floor = max(float(floor), PhraseDetector.FLOOR_MIN_DB)
    r.update(level=level, floor=floor, hi=max(hi, floor), spread=float(p95 - p5),
             pow=10 ** (level / 10.0))
    if level > AUTOCAL_NOISE_MAX_DB:
        r["why"] = "the room noise (%.1f dBFS) is too loud - was something playing?" % level
    elif p95 - p5 > AUTOCAL_NOISE_SPREAD_DB:
        r["why"] = ("the room was not quiet (its level changed by %.0f dB - did someone play "
                    "or speak?)" % (p95 - p5))
    else:
        r["valid"] = True
    return r


def autocal_live_stats(db, noise, hop_s):
    """Stage C.  Returns typical / soft playing level (30 ms-held chunk
    peaks, see the block comment), active RMS and the activity in seconds."""
    import numpy as np
    db = np.asarray(db, float)
    held = _held3(db)
    thr = max(noise["floor"] + AUTOCAL_ACT_FLOOR_DB, noise["hi"] + AUTOCAL_ACT_PEAK_DB)
    act = held > thr
    r = {"valid": False, "why": "", "thr": thr, "active_s": float(act.sum()) * hop_s}
    gap = max(1, int(round(AUTOCAL_GAP_S / hop_s)))
    runs, i, n = [], 0, len(act)
    while i < n:
        if act[i]:
            j = i
            while j + 1 < n and (act[j + 1] or (j + gap < n and act[j + 1:j + 1 + gap].any())):
                j += 1
            while j > i and not act[j]:
                j -= 1
            runs.append((i, j + 1))
            i = j + 1
        else:
            i += 1
    ck = max(3, int(round(AUTOCAL_CHUNK_S / hop_s)))
    peaks, mask = [], np.zeros(n, bool)
    for a, b in runs:
        chunks = [(c0, min(c0 + ck, b)) for c0 in range(a, b, ck)]
        for k, (c0, c1) in enumerate(chunks):
            seg = held[c0:c1]
            if int(act[c0:c1].sum()) < 3:
                continue
            m = int(np.argmax(seg))
            if k > 0 and m == 0 and seg[-1] < seg[0] - AUTOCAL_TAIL_DROP_DB:
                continue                       # only the decay of the chunk before
            if k == 0 and len(chunks) > 1 and m >= len(seg) - 2 and \
                    float(held[chunks[1][0]:chunks[1][1]].max()) > float(seg.max()):
                continue                       # the rising entry of a crescendo
            peaks.append(float(seg.max()))
            r.setdefault("chunk_list", []).append((c0, c1, float(seg.max())))
            mask[c0:c1] |= act[c0:c1]
    r["chunks"] = len(peaks)
    if r["active_s"] < AUTOCAL_MIN_ACTIVE_S or len(peaks) < AUTOCAL_MIN_CHUNKS:
        r["why"] = ("too little playing was heard (%.1f s above the room noise, %d passage(s)) - "
                    "was the instrument playing during the 5 s?" % (r["active_s"], len(peaks)))
        return r
    r.update(valid=True, typ=float(np.percentile(peaks, AUTOCAL_TYP_PCT)),
             soft=float(np.percentile(peaks, AUTOCAL_SOFT_PCT)),
             rms=10 * math.log10(float(np.mean(10 ** (db[act] / 10.0))) + 1e-30), active=act)
    return r


def autocal_sensitivity(noise, live, original, hyst, abs_min):
    """The rule in the block comment.  Returns (S, S_lo, S_hi, how, notes)."""
    s_lo = hyst + (noise["hi"] - noise["floor"]) + AUTOCAL_END_MARGIN_DB
    s_hi = live["soft"] - AUTOCAL_SOFT_MARGIN_DB - noise["floor"]
    notes = []
    if s_hi >= s_lo:
        s = clamp(original, s_lo, s_hi)
        how = ("unchanged: inside the safe range" if abs(s - original) < 0.05 else
               "raised: the room noise fluctuates" if s > original else
               "lowered: soft passages would be missed")
    else:
        s = s_lo
        how = "set to the lowest value at which phrases can still end"
        notes.append("soft passages (%.1f dBFS) are only %.1f dB above the room-noise floor; the "
                     "start threshold cannot go below %.1f dBFS without phrases failing to end, "
                     "so they keep %.1f dB of margin (%.0f dB is safe: play above about %.0f "
                     "dBFS or raise the input gain)" % (
                         live["soft"], live["soft"] - noise["floor"], noise["floor"] + s_lo,
                         live["soft"] - noise["floor"] - s_lo, AUTOCAL_SOFT_MARGIN_DB,
                         noise["floor"] + s_lo + AUTOCAL_SOFT_MARGIN_DB))
    s = clamp(s, *AUTOCAL_SENS_RANGE)
    if live["soft"] - AUTOCAL_SOFT_MARGIN_DB < abs_min:
        notes.append("soft playing is close to the detector's absolute minimum (%.0f dBFS): "
                     "raise the input gain" % abs_min)
    return s, s_lo, s_hi, how, notes


class AutoCalibrator:
    """v0.4.14: the three-stage calibration of one session (see above).
    Owned by the detect thread; the main thread reads plain attributes."""

    def __init__(self, eng):
        import numpy as np
        self.np = np
        self.e = eng
        h = eng.hop_s
        self.hop_s = h
        self.stage = "wait"          # wait noise leak live settle done
        self.status = "running"      # running success limited partial failed interrupted
        self.why = ""
        self.n = 0
        self.sens_orig = float(eng.det.sens)
        self.sens_cal = None
        self.s_lo = self.s_hi = None
        self.how = ""
        self.notes = []
        self.nA = int(round(AUTOCAL_NOISE_S / h))
        self.lead = int(round(AUTOCAL_LEAD_S / h))
        self.nC = int(round(AUTOCAL_LIVE_S / h))
        self.nB = 0
        self.a_db, self.a_M, self.a_peak = [], [], 0.0
        self.b_P, self.b_M, self.b_t = [], [], []
        self.b_L = self.b_R = None
        self.c_db, self.c_M, self.c_clip, self.c_peak = [], [], 0, 0.0
        self.noise = self.leak = self.live = None
        self.over = {}
        self.drops0 = 0
        self.quiet_run = 0
        self.t_done = None
        self.report, self.line = [], ""
        self.ver, self.ver_written = 0, 0

    # ---------------- driving ----------------
    def holding(self):
        return self.stage in ("noise", "leak", "live", "settle")

    def left(self):
        if self.stage == "noise":
            return (self.nA - self.n) * self.hop_s
        if self.stage == "leak":
            return max(0, self.nB - self.n) * self.hop_s
        if self.stage == "live":
            return (self.lead + self.nC - self.n) * self.hop_s
        return 0.0

    def _drops(self):
        return self.e.c["overruns"] + self.e.c["input_status"]

    def begin(self):
        self.stage, self.n = "noise", 0
        self.drops0 = self._drops()
        self.e.log("automatic calibration 1/3: room noise (%.1f s, nothing is played)" %
                   AUTOCAL_NOISE_S, True)

    @staticmethod
    def _db(m):
        import numpy as np
        e = float(np.sqrt(np.mean(np.asarray(m, np.float64) ** 2) + 1e-20))
        return 20 * math.log10(e + 1e-12)

    def frame(self, blk, m, t):
        """One detector frame while holding (called after EchoGate.feed);
        t = wall-clock time of the frame's end."""
        np = self.np
        gt = self.e.gate
        db = self._db(m)
        if self.stage == "noise":
            self.a_db.append(db)
            self.a_M.append(gt.M[gt.p - 1].copy())
            self.a_peak = max(self.a_peak, float(np.max(np.abs(blk))))
            self.n += 1
            if self.n >= self.nA:
                self._end_noise()
        elif self.stage == "leak":
            if self.n == 0 and not self._start_leak():
                return
            self.b_P.append(float(np.mean(np.asarray(m, np.float64) ** 2)))
            self.b_M.append(gt.M[gt.p - 1].copy())
            self.b_t.append(t)
            self.n += 1
            if self.n >= self.nB:
                self._end_leak()
        elif self.stage == "live":
            self.n += 1
            if self.n > self.lead:
                self.c_db.append(db)
                self.c_M.append(gt.M[gt.p - 1].copy())
                a = np.abs(blk)
                self.c_peak = max(self.c_peak, float(np.max(a)))
                self.c_clip += int(np.count_nonzero(a >= AUTOCAL_CLIP))
            if self.n >= self.lead + self.nC:
                self._end_live()
        elif self.stage == "settle":
            d = self.e.det
            _, off = d.thresholds()
            self.quiet_run = self.quiet_run + 1 if db < off else 0
            self.n += 1
            if self.quiet_run * self.hop_s >= AUTOCAL_SETTLE_QUIET_S or \
                    self.n * self.hop_s >= AUTOCAL_SETTLE_MAX_S:
                self._release()

    # ---------------- stages ----------------
    def _end_noise(self):
        np = self.np
        self.noise = r = autocal_noise_stats(self.a_db, self.a_peak)
        r["bands"] = np.mean(self.a_M, axis=0) if self.a_M else None
        if r["fatal"]:
            self.e.log("automatic calibration: %s - stopped, original settings kept" % r["why"], True)
            self._conclude("failed", r["why"])
            self._release()
            return
        if not r["valid"]:
            # the gate's room-noise bands may hold what was played: relearn them
            gt = self.e.gate
            gt.nb[:] = 0.0
            gt.nb_set = False
            self.e.log("automatic calibration 1/3: INVALID - %s" % r["why"], True)
        else:
            self.e.log("automatic calibration 1/3: room noise %.1f dBFS (floor %.1f, held peak "
                       "%.1f, spread %.1f dB)" % (r["level"], r["floor"], r["hi"], r["spread"]))
        self.stage, self.n = "leak", 0

    def _start_leak(self):
        e = self.e
        if not e.a.play:
            self.leak = {"measured": False, "why": "not measured (Play_response is off)"}
            e.log("automatic calibration 2/3: skipped (Play_response is off)", True)
            self.stage, self.n = "live", 0
            self._live_msg()
            return False
        burst = calibration_burst(self.e.sr)
        self.nB = int((len(burst) / float(e.sr) + GATE_MAX_DELAY_S + AUTOCAL_LEAK_TAIL_S)
                      / self.hop_s)
        e.cal = "playing"
        e.mixer.add(Voice(burst, "fg", "Calibration sound", 0.0))
        e.log("automatic calibration 2/3: speaker leakage - calibration sound started "
              "(%.2f s, left then right)" % (len(burst) / float(e.sr)), True)
        return True

    def _ref_frames(self):
        """The test sound as PLAYED, per frame of stage 2: read from the
        output rings once the stage is over (in real time the output of
        "now" is often not in the ring yet when the input frame arrives)."""
        np = self.np
        e = self.e
        n, h = len(self.b_t), e.det.hop
        out = []
        for ring in (e.out_ring_l, e.out_ring_r):
            x = ring.segment(self.b_t[-1], n * self.hop_s).astype(np.float64)
            x = np.r_[np.zeros(max(0, n * h - len(x))), x][-n * h:]
            out.append(np.mean(x.reshape(n, h) ** 2, axis=1))
        return out

    def _end_leak(self):
        e, gt = self.e, self.e.gate
        self.b_L, self.b_R = self._ref_frames()
        ok = gt.calibrate(self.nB)
        e.cal = "done" if ok else "failed"
        e.log("calibration %s" % (
            "done: delay %.0f ms, coupling %.1f dB" % (
                1000 * gt.d * gt.hop_s, gt.coupling_db if gt.coupling_db is not None
                else float("nan")) if ok else
            "no leakage model from the calibration sound (not heard, or not usable) - the gate learns "
            "from the first answers instead"), True)
        self.leak = self._measure_leak()
        self.leak["model"] = bool(ok)
        self.stage, self.n = "live", 0
        self._live_msg()

    def _live_msg(self):
        self.e.log("automatic calibration 3/3: LIVE INPUT CALIBRATION - play your instrument, "
                   "including soft and normal passages, for %.0f seconds" % AUTOCAL_LIVE_S, True)

    def _xcorr_delay(self, P, R):
        np = self.np
        a, b = np.sqrt(np.asarray(P)), np.sqrt(np.asarray(R))
        n = len(a)
        best, lag = 0.0, None
        for k in range(0, min(self.e.gate.Dmax, n - 20) + 1):
            x, y = a[k:], b[:n - k]
            if float(np.std(x)) <= 0 or float(np.std(y)) <= 0:
                continue
            c = float(np.corrcoef(x, y)[0, 1])
            if c > best:
                best, lag = c, k
        return lag if best >= 0.3 else None

    def _measure_leak(self):
        """Received test-sound level per side (see the block comment)."""
        np = self.np
        gt = self.e.gate
        P = np.array(self.b_P)
        RL, RR, MB = np.asarray(self.b_L), np.asarray(self.b_R), np.array(self.b_M)
        nz = self.noise if self.noise and self.noise.get("valid") else None
        npow = nz["pow"] if nz else float(np.percentile(P, 10))
        nbands = nz["bands"] if nz else np.percentile(MB, 10, axis=0)
        d = gt.d if (gt.calibrated and gt.d is not None) else self._xcorr_delay(P, RL + RR)
        res = {"measured": True, "delay": d, "L": None, "R": None, "why": ""}
        if d is None:
            res["why"] = "the microphone did not hear the test sound"
            return res
        J = GATE_JITTER
        for side, R in (("L", RL), ("R", RR)):
            if len(R) == 0 or float(R.max()) <= 1e-12:
                continue
            on = R > AUTOCAL_REF_ON * float(R.max())
            st = on.copy()
            for k in range(1, J + 1):
                st[k:] &= on[:-k]
                st[:-k] &= on[k:]
            ri = np.nonzero(st)[0]
            ri = ri[ri + d < len(P)]
            if len(ri) < 10:
                continue
            mi = ri + d
            pm, pr = float(P[mi].mean()), float(R[ri].mean())
            ent = {"ref_db": 10 * math.log10(pr + 1e-30), "frames": int(len(ri)), "heard": False}
            if pm >= 10 ** (AUTOCAL_LEAK_MIN_DB / 10.0) * npow:
                lk = pm - npow
                mb = np.maximum(MB[mi].mean(axis=0) - nbands, 0.0)
                ent.update(heard=True, db=10 * math.log10(lk), coupling=10 * math.log10(lk / pr),
                           bands=mb / max(float(mb.sum()), 1e-30),
                           kband=float(MB[mi].sum(axis=1).mean()) / pm)
            res[side] = ent
        heard = [res[s] for s in ("L", "R") if res[s] and res[s]["heard"]]
        if heard:
            # the pulses are short: their reverberation has not built up on
            # the "on" frames.  A continuous answer gets the whole of it, so
            # the answer's coupling is scaled to the ENERGY of the stage
            # (received energy, tail included / played energy), 0..+6 dB
            emic = float(np.maximum(P - npow, 0.0).sum())
            eref = sum(10 ** (res[s]["coupling"] / 10.0) * float(R.sum())
                       for s, R in (("L", RL), ("R", RR)) if res[s] and res[s]["heard"])
            res["reverb_db"] = clamp(10 * math.log10(emic / eref), 0.0, 6.0) \
                if eref > 1e-30 and emic > 0 else 0.0
            top = max(heard, key=lambda x: x["coupling"])
            res["answer_db"] = top["coupling"] + res["reverb_db"] + ROLE_TARGET_DB["fg"]
            res["top"] = top
        elif res["L"] or res["R"]:
            res["why"] = "below the room noise (the microphone barely hears the speakers)"
        else:
            res["why"] = "the test sound did not reach the reference"
        return res

    def _replay(self, sel, shift_db, ans_db):
        """Share of the stage-3 passages `sel` [(first, end, peak)] that the
        gate would detect if they had been played `shift_db` louder over a
        steady answer whose leakage at the microphone is ans_db (dBFS): the
        RECORDED frames (gate bands and levels, room noise kept) plus the
        answer's leakage (spectrum measured in stage 2), through EchoGate's
        own rules with a perfect leakage prediction - residual vs start
        threshold / lift (onset: 3 frames, in the passage itself) and the
        hindsight verdict's playback-only rules, applied to the PHRASE the
        passage belongs to (passages closer than End_silence_s together, as
        the detector would join them)."""
        np = self.np
        gt, d = self.e.gate, self.e.det
        lk, nz = self.leak, self.noise
        top = lk["top"]
        Pl = 10 ** (ans_db / 10.0)
        leak_b = top["bands"] * top["kband"] * Pl
        nb = np.maximum(nz["bands"], 0.0)
        g = 10 ** (shift_db / 10.0)
        M = g * np.maximum(self._cM - nb, 0.0) + nb + leak_b
        P = g * np.maximum(self._cP - nz["pow"], 0.0) + nz["pow"] + Pl
        Mp = np.vstack([M[:1], M[:1], M])
        Ms = (Mp[2:] + Mp[1:-1] + Mp[:-2]) / float(GATE_SMOOTH)
        frac = np.minimum(np.maximum(Ms - gt.beta * leak_b, 0.0).sum(axis=1) /
                          np.maximum(Ms.sum(axis=1), 1e-30), 1.0)
        eff = 10 * np.log10(P) + 10 * np.log10(np.maximum(frac, 1e-20))
        lsum = np.minimum(leak_b, Ms).sum(axis=1)
        ptot = 10 * np.log10(lsum + 1e-20)
        lift = np.where(lsum > 4.0 * max(float(nb.sum()), 1e-12),
                        ptot + gt.rf + GATE_HEADROOM_DB, -200.0)
        sens = self.sens_cal if self.sens_cal is not None else d.sens
        on = max(nz["floor"] + sens, d.abs_min)
        start = eff > np.maximum(on, lift)
        novel = eff > np.maximum(on - d.hyst, ptot + gt.rf + GATE_HEADROOM_DB - 3.0)
        ML = np.minimum(M, leak_b).sum(axis=1)
        MT = M.sum(axis=1)

        def runs(v, k):
            out, r = [], 0
            for i, x in enumerate(list(v) + [False]):
                if x:
                    r += 1
                else:
                    if r >= k:
                        out.append((i - r, i))
                    r = 0
            return out
        def accepted(p0, p1):
            rr = runs(novel[p0:p1], GATE_NOVEL_RUN)
            if not rr:
                return False
            n_nov = sum(b - a for a, b in rr)
            first, last = rr[0][0], rr[-1][1]
            nov_s = n_nov * self.hop_s
            dens = n_nov / float(max(last - first, 1))
            sa = p0 + max(0, first - int(0.25 / self.hop_s))
            sb = min(p1, p0 + last + int(0.3 / self.hop_s))
            sl = float(ML[sa:sb].sum() / max(float(MT[sa:sb].sum()), 1e-30))
            return not (nov_s < GATE_NOVEL_MIN_S or sl >= GATE_SPAN_LEAK or
                        (sl >= GATE_SPARSE_LEAK and (dens < GATE_SPARSE or
                                                     nov_s < GATE_SPARSE_MIN_S)))
        gap = int(round(d.end_silence / self.hop_s))
        phr = []
        for c0, c1, _pk in self.live["chunk_list"]:
            if phr and c0 - phr[-1][1] < gap:
                phr[-1][1] = c1
            else:
                phr.append([c0, c1])
        verdict = {}
        ok = 0
        for c0, c1, _pk in sel:
            if not runs(start[c0:c1], d.on_frames):
                continue
            p = next((q for q in phr if q[0] <= c0 < q[1]), [c0, c1])
            key = tuple(p)
            if key not in verdict:
                verdict[key] = accepted(p[0], p[1])
            ok += verdict[key]
        return ok / float(len(sel)) if sel else 0.0

    def margin(self, which, ans_db=None):
        """How many dB the typical / soft passages stand out of an answer's
        leakage for the gate (negative: that much louder would be needed);
        +-AUTOCAL_OVER_MAX_DB at the ends of the search.  None when no
        leakage or no playing was measured."""
        lk, lv = self.leak or {}, self.live or {}
        if lk.get("answer_db") is None or not lv.get("valid"):
            return None
        ans = lk["answer_db"] if ans_db is None else ans_db
        ch = lv["chunk_list"]
        sel = [c for c in ch if c[2] >= lv["typ"] - 1.5] if which == "typ" else \
            [c for c in ch if c[2] <= lv["soft"] + 1.5]
        lim = int(AUTOCAL_OVER_MAX_DB)
        for s in range(-lim, lim + 1):
            if self._replay(sel, float(s), ans) >= 0.5:
                return float(-s)
        return -AUTOCAL_OVER_MAX_DB - 1.0

    def _end_live(self):
        np = self.np
        e, d = self.e, self.e.det
        nz = self.noise
        if not (nz and nz["valid"]):
            self.live = {"valid": False, "why": "no valid room-noise measurement"}
            self._conclude("failed", "room noise: " + (nz["why"] if nz else "not measured"))
            self._enter_settle()
            return
        lv = autocal_live_stats(self.c_db, nz, self.hop_s)
        self.live = lv
        self._cM = np.array(self.c_M)
        self._cP = 10 ** (np.array(self.c_db) / 10.0)
        if lv["valid"]:
            M = self._cM[lv["active"]]
            sh = np.maximum(M.mean(axis=0) - nz["bands"], 0.0)
            lv["shape"] = sh / max(float(sh.sum()), 1e-30)
            act_pow = float(np.mean(10 ** (np.array(self.c_db)[lv["active"]] / 10.0)))
            lv["kband"] = float(M.sum(axis=1).mean()) / max(act_pow, 1e-30)
        lv["clip"] = self.c_clip
        lv["peak"] = self.c_peak
        drops = self._drops() - self.drops0
        if drops > AUTOCAL_MAX_DROPS:
            self._conclude("failed", "the audio input dropped %d block(s) during the calibration"
                           % drops)
        elif not lv["valid"]:
            self._conclude("failed", "live input: " + lv["why"])
        else:
            s, s_lo, s_hi, how, notes = autocal_sensitivity(nz, lv, self.sens_orig, d.hyst,
                                                            d.abs_min)
            self.sens_cal, self.s_lo, self.s_hi, self.how = s, s_lo, s_hi, how
            self.notes = list(notes)
            if self.c_clip >= AUTOCAL_CLIP_N:
                self.notes.append("the microphone CLIPPED (%d samples at full scale): lower the "
                                  "input gain - the typical level reads too low" % self.c_clip)
            if lv["typ"] - nz["floor"] < AUTOCAL_LOW_SNR_DB:
                self.notes.append("typical playing is only %.1f dB above the room noise: raise "
                                  "the input gain or move the microphone closer" % (
                                      lv["typ"] - nz["floor"]))
            lk = self.leak or {}
            if lk.get("answer_db") is not None:
                self.over = {"typ": self.margin("typ"), "soft": self.margin("soft")}
                mt, ms = self.over["typ"], self.over["soft"]
                if mt is not None and mt < 0:
                    self.notes.append("even typical playing does not stand out of an answer's "
                                      "leakage (%s): gestures are reliably detected only between "
                                      "answers" % self._under(mt))
                elif ms is not None and ms < 0:
                    self.notes.append("soft playing does not stand out of an answer's leakage "
                                      "(%s): soft gestures are reliably detected only between "
                                      "answers" % self._under(ms))
            # APPLY: sensitivity and the measured floor (the gate keeps its
            # own constants; its noise bands and leakage path are already seeded)
            d.sens = s
            d.floor = max(nz["floor"], d.FLOOR_MIN_DB)
            d.floor_before = None
            if self.leak_result() == "failed":
                self.notes.insert(0, "the speaker leakage model was NOT calibrated: the gate learns "
                                     "from the first answers and may let some of them through")
                self._conclude("partial", "")
            else:
                self._conclude("limited" if self.notes else "success", "")
        self._enter_settle()

    @staticmethod
    def _under(v):
        return "not even %.0f dB louder" % AUTOCAL_OVER_MAX_DB if v < -AUTOCAL_OVER_MAX_DB else \
            "about %.0f dB louder would be needed" % -v

    def _enter_settle(self):
        self.stage, self.n, self.quiet_run = "settle", 0, 0

    def _release(self):
        """Detection resumes: nothing recorded during the calibration may
        become the pre-roll of the first phrase."""
        d = self.e.det
        d.pre, d.pre_db = [], []
        d.above = 0
        d.pending_cont = False
        self.stage = "done"
        self.t_done = time.time()
        self.e.log("automatic calibration finished (%s) - phrase detection on" %
                   self.status.upper(), True)

    def abort(self, reason):
        """Stopped while calibrating (stages wait..live): nothing is
        applied.  In the settle stage the result is already final."""
        st = self.stage
        if st == "done":
            return
        if st == "settle":
            self._release()
            return
        self.stage = "done"
        self.t_done = time.time()
        self._conclude("interrupted", "%s (during %s)" % (reason, {
            "wait": "start-up", "noise": "stage 1/3", "leak": "stage 2/3",
            "live": "stage 3/3"}.get(st, st)))

    # ---------------- result ----------------
    def _conclude(self, status, why):
        self.status, self.why = status, why
        if status in ("failed", "interrupted"):
            self.sens_cal = None
            self.e.det.sens = self.sens_orig
        self._build_report()
        for l in self.report:
            self.e.log("CALIBRATION " + l)
        self.e.log("automatic calibration %s: %s" % (status.upper(), self.line), True)

    def leak_result(self):
        """v0.4.19: ok | not_heard (headphones, speakers off) | failed (the
        test sound was heard, or never reached the reference, but no model
        could be fitted) | skipped"""
        lk = self.leak or {}
        if not lk.get("measured"):
            return "skipped"
        if lk.get("model"):
            return "ok"
        heard = any((lk.get(s) or {}).get("heard") for s in ("L", "R"))
        no_ref = not (lk.get("L") or lk.get("R")) and "reference" in (lk.get("why") or "")
        return "failed" if heard or no_ref else "not_heard"

    def fields(self):
        def f(v):
            return "" if v is None else fnum(v, 1)
        nz, lk, lv = self.noise or {}, self.leak or {}, self.live or {}
        side = lambda s: (lk.get(s) or {}).get("db") if (lk.get(s) or {}).get("heard") else None
        typ, soft, ans = lv.get("typ"), lv.get("soft"), lk.get("answer_db")
        return [("noise_db", f(nz.get("level"))), ("floor_db", f(nz.get("floor"))),
                ("leak_l_db", f(side("L"))), ("leak_r_db", f(side("R"))),
                ("leak_answer_db", f(ans)), ("inst_db", f(typ)), ("soft_db", f(soft)),
                ("sep_typ_db", f(typ - ans if typ is not None and ans is not None else None)),
                ("sep_soft_db", f(soft - ans if soft is not None and ans is not None else None)),
                ("over_typ_db", f(self.over.get("typ"))), ("over_soft_db", f(self.over.get("soft"))),
                ("sens_orig", f(self.sens_orig)), ("sens_db", f(self.e.det.sens)),
                ("leak_result", self.leak_result()), ("clip", lv.get("clip", 0))]

    def _status_txt(self):
        """limited = applied, with stated limits (shown as SUCCESS so a
        normal loudspeaker set-up does not read as an error)."""
        if self.status == "partial":
            return "PARTIAL - microphone calibrated, speaker leakage NOT calibrated"
        if self.status == "limited":
            n = len(self.notes)
            return "SUCCESS - with %d limit%s (below)" % (n, "" if n == 1 else "s")
        return self.status.upper()

    def _build_report(self):
        nz, lk, lv = self.noise or {}, self.leak or {}, self.live or {}
        W = 26

        def row(label, txt):
            return "%-*s%s" % (W, label, txt)

        def lev(v, unit="dBFS"):
            return "%7.1f %s" % (v, unit)
        L = ["AUDIO INPUT / GATE CALIBRATION", "-" * 45]
        if nz.get("level") is not None:
            L.append(row("Room noise:", lev(nz["level"]) + "   (floor %.1f, held peak %.1f)" % (
                nz["floor"], nz["hi"])))
        else:
            L.append(row("Room noise:", "    n/a   " + nz.get("why", "not measured")))
        for s in ("L", "R"):
            ent = lk.get(s)
            if ent and ent.get("heard"):
                L.append(row("Speaker leakage %s:" % s, lev(ent["db"]) +
                             "   (test sound %.1f dBFS, coupling %.1f dB)" % (ent["ref_db"],
                                                                           ent["coupling"])))
            elif ent:
                L.append(row("Speaker leakage %s:" % s, "    below the room noise"))
            else:
                L.append(row("Speaker leakage %s:" % s, "    n/a   " + (
                    lk.get("why") or "not measured")))
        ans = lk.get("answer_db")
        if ans is not None:
            L.append(row("Leakage of an answer:", lev(ans) + "   (answer at %.0f dBFS, louder "
                         "speaker, reverberation %+.1f dB)" % (ROLE_TARGET_DB["fg"],
                                                               lk.get("reverb_db", 0.0))))
        if self.e.out_ch == 1 and lk.get("measured"):
            L.append("  (mono output: left and right are the same loudspeaker)")
        if lv.get("valid"):
            L.append(row("Live instrument:", lev(lv["typ"])))
            L.append(row("Soft live passages:", lev(lv["soft"])))
        elif lv:
            L.append(row("Live instrument:", "    n/a   (see the status below)"))
        else:
            L.append(row("Live instrument:", "    n/a   not measured"))
        if lv.get("valid") and ans is not None:
            L += ["", "Instrument / leakage separation:",
                  row("Typical:", lev(lv["typ"] - ans, "dB")),
                  row("Soft:", lev(lv["soft"] - ans, "dB"))]
            if self.over.get("typ") is not None:
                def ov(v):
                    if v < -AUTOCAL_OVER_MAX_DB:
                        return "    hidden (not even %.0f dB louder)" % AUTOCAL_OVER_MAX_DB
                    if v >= AUTOCAL_OVER_MAX_DB:
                        return "  >%4.0f dB    stands out" % AUTOCAL_OVER_MAX_DB
                    return lev(v, "dB") + ("   stands out" if v >= 0 else "   hidden")
                L += ["Over an answer (gate replay of your passages):",
                      row("Typical:", ov(self.over["typ"])), row("Soft:", ov(self.over["soft"]))]
        elif lv.get("valid") and lk.get("measured"):
            L += ["", "Instrument / leakage separation: no measurable leakage (%s)" %
                  (lk.get("why") or "-")]
        L.append("")
        if self.s_lo is not None:
            L.append(row("Safe sensitivity range:", "%7.1f .. %.1f dB" % (self.s_lo, self.s_hi)
                         if self.s_hi >= self.s_lo else "%7.1f dB minimum (soft playing "
                         "overlaps the room noise)" % self.s_lo))
        L.append(row("Original sensitivity:", lev(self.sens_orig, "dB")))
        if self.sens_cal is not None:
            L.append(row("Calibrated sensitivity:", lev(self.sens_cal, "dB") + "   (" + self.how + ")"))
        else:
            L.append(row("Calibrated sensitivity:", "    -     original kept"))
        gt = self.e.gate
        L += ["", row("Microphone / instrument:", "    calibrated" if self.sens_cal is not None
                      else "    NOT calibrated"),
              row("Speaker leakage model:", {
                  "ok": "    calibrated", "failed": "    NOT calibrated",
                  "not_heard": "    nothing heard (headphones, or the speakers are off)",
                  "skipped": "    not measured"}[self.leak_result()])]
        L += ["", "Gate mode: Adaptive envelope (leakage model: %s%s)" % (
            "calibrated by the test sound" if gt.calibrated else "learns from the first answers",
            "" if gt.d is None else ", delay %.0f ms" % (1000 * gt.d * gt.hop_s)),
              "Calibration status: " + self._status_txt() + ("" if not self.why else
                                                             " - " + self.why)]
        if self.status == "failed":
            L.append("Original settings kept; the gate continues as in v0.4.13.")
        elif self.status == "interrupted":
            L.append("Nothing was applied.")
        for nt in self.notes:
            L.append("LIMIT: " + nt)
        L.append("-" * 45)
        self.report = L
        sens = "%.1f -> %.1f dB" % (self.sens_orig, self.sens_cal) if self.sens_cal is not None \
            else "%.1f dB (kept)" % self.sens_orig
        parts = ["CALIBRATION %s" % self._status_txt().replace(" (below)", ""),
                 "sensitivity " + sens]
        if nz.get("level") is not None:
            parts.append("noise %.0f" % nz["level"])
        if ans is not None:
            parts.append("answer leakage %.0f" % ans)
        if lv.get("valid"):
            parts.append("playing %.0f / soft %.0f dBFS" % (lv["typ"], lv["soft"]))
        if self.notes:
            parts.append("limits: see the Info window")
        if self.why:
            parts.append(self.why.split(" (")[0].split(" - ")[0][:70])
        self.line = "  |  ".join(parts)
        self.ver += 1


def prune_logs(path, keep=20):
    """v0.4.13: the retained diagnostic logs - keep the newest `keep`."""
    try:
        d = os.path.dirname(path)
        names = sorted(n for n in os.listdir(d)
                       if n.startswith("CallResponse_") and n.endswith(".log"))
        for n in names[:-keep] if len(names) > keep else []:
            try:
                os.remove(os.path.join(d, n))
            except OSError:
                pass
    except OSError:
        pass


def praat_candidates(hint):
    c = []
    if hint and hint.lower() not in ("", "none", "auto"):
        c.append(hint)
    if os.environ.get("PRAAT_EXE"):
        c.append(os.environ["PRAAT_EXE"])
    for n in ("praat", "Praat", "praat_nogui", "praat_barren"):
        w = shutil.which(n)
        if w:
            c.append(w)
    home = os.path.expanduser("~")
    if sys.platform.startswith("win"):
        for base in (os.environ.get("ProgramFiles", ""), os.environ.get("ProgramFiles(x86)", ""),
                     os.path.join(os.environ.get("LOCALAPPDATA", ""), "Programs")):
            if base:
                c.append(os.path.join(base, "Praat", "Praat.exe"))
                c.append(os.path.join(base, "Praat.exe"))
        for d in ("Desktop", "Downloads", "Documents"):
            root = os.path.join(home, d)
            c.append(os.path.join(root, "Praat.exe"))
            try:
                for sub in os.listdir(root):
                    p = os.path.join(root, sub)
                    if os.path.isdir(p):
                        c.append(os.path.join(p, "Praat.exe"))
                        c.append(os.path.join(p, "audio", "Praat.exe"))
            except OSError:
                pass
    elif sys.platform == "darwin":
        c += ["/Applications/Praat.app/Contents/MacOS/Praat",
              os.path.join(home, "Applications/Praat.app/Contents/MacOS/Praat")]
    else:
        c += ["/usr/bin/praat", "/usr/local/bin/praat", os.path.join(home, "bin/praat")]
    seen, out = set(), []
    for x in c:
        if x and x not in seen:
            seen.add(x)
            out.append(x)
    return out


class PraatRenderer:
    """Runs AudioTools_CallResponse.praat headless in render mode, one job at
    a time.  The child is a tracked Popen: killed on timeout and on stop."""

    def __init__(self, hint, script, session, log):
        self.script, self.session, self.log = script, session, log
        self.exe, self.flags, self.version, self.error = "", [], 0, ""
        self.proc = None
        self.lock = threading.Lock()
        self.hint = hint

    @staticmethod
    def _resolve(path):
        path = os.path.expanduser(path or "")
        if os.path.isdir(path):
            for exe in ("Praat.exe", "praat.exe", "Praat", "praat", "praat_nogui",
                        "praat_barren", "Praat.app/Contents/MacOS/Praat"):
                cand = os.path.join(path, exe)
                if os.path.isfile(cand):
                    return cand
            return ""
        return path if os.path.isfile(path) else (shutil.which(path) or "")

    def _popen_kwargs(self):
        kw = {}
        if sys.platform.startswith("win"):
            kw["creationflags"] = 0x08000000          # CREATE_NO_WINDOW
        return kw

    def probe(self, path):
        """Prove an executable by RUNNING a script that writes praatVersion
        to a marker file (Windows Praat's stdout is empty or UTF-16)."""
        path = self._resolve(path)
        if not path:
            return False
        marker = os.path.join(self.session, "praat_probe.txt")
        script = os.path.join(self.session, "praat_probe.praat")
        with open(script, "w", encoding="utf-8") as fh:
            fh.write('form: "probe"\n    sentence: "Out", ""\nendform\n'
                     'writeFileLine: out$, praatVersion\n')
        for flags in (["--FULL-TRUST", "--no-pref-files"], ["--no-pref-files"]):
            try:
                if os.path.exists(marker):
                    os.remove(marker)
                subprocess.run([path] + flags + ["--run", script, marker],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               timeout=60, **self._popen_kwargs())
            except Exception as ex:                          # noqa: BLE001
                self.error = "%s: %s" % (path, ex)
                continue
            if os.path.exists(marker):
                try:
                    with open(marker, encoding="utf-8", errors="replace") as fh:
                        v = int(float(fh.read().split()[0]))
                except Exception:                            # noqa: BLE001
                    v = 0
                self.exe, self.flags, self.version = path, flags, v
                for f in (marker, script):
                    try:
                        os.remove(f)
                    except OSError:
                        pass
                return True
        return False

    def find(self):
        for c in praat_candidates(self.hint):
            if self.probe(c):
                return True
        self.error = ("no runnable Praat executable found - set praatExe$ at the top "
                      "of AudioTools_CallResponse.praat (the executable or its folder)")
        return False

    def kill(self):
        with self.lock:
            p = self.proc
        if p is not None and p.poll() is None:
            try:
                p.terminate()
                p.wait(2)
            except Exception:                                # noqa: BLE001
                try:
                    p.kill()
                    p.wait(2)
                except Exception:                            # noqa: BLE001
                    pass

    def render(self, job, stop_ev, max_response, plugin_root):
        """Returns (ok, message).  On success job.answer/answer_sr/used are set."""
        import soundfile as sf
        jobf = os.path.join(self.session, "job_%s.txt" % job.tag)
        out = os.path.join(self.session, "out_%s.wav" % job.tag)
        res = os.path.join(self.session, "res_%s.txt" % job.tag)
        plog = os.path.join(self.session, "praat_%s.log" % job.tag)
        job.files += [jobf, out, res, plog]
        write_kv_atomic(jobf, list(job.pairs) + [
            ("wav", job.wav), ("out", out), ("result", res), ("plugin_root", plugin_root),
            ("max_response", fnum(max_response, 3)), ("job_id", job.tag)])
        env = dict(os.environ)
        env["AUDIOTOOLS_CR_JOB"] = jobf
        argv = [self.exe] + self.flags + ["--run", self.script] + RENDER_FORM_ARGS
        with open(plog, "wb") as lf:
            try:
                p = subprocess.Popen(argv, stdout=lf, stderr=subprocess.STDOUT, env=env,
                                     **self._popen_kwargs())
            except Exception as ex:                          # noqa: BLE001
                return False, "cannot start Praat: %s" % ex
            with self.lock:
                self.proc = p
            t0 = time.time()
            reason = ""
            while p.poll() is None:
                if stop_ev.is_set():
                    reason = "session stopped"
                elif time.time() - t0 > RENDER_TIMEOUT_S:
                    reason = "render timeout (%.0f s)" % RENDER_TIMEOUT_S
                if reason:
                    self.kill()
                    break
                time.sleep(0.02)
            with self.lock:
                self.proc = None
        if reason:
            return False, reason
        meta = {}
        try:
            with open(res, encoding="utf-8", errors="replace") as fh:
                for line in fh:
                    if "=" in line:
                        k, v = line.rstrip("\r\n").split("=", 1)
                        meta[k] = v
        except OSError:
            tail = ""
            try:
                with open(plog, "rb") as fh:
                    raw = fh.read()[-600:]
                tail = raw.replace(b"\x00", b"").decode("utf-8", "replace").strip()
            except OSError:
                pass
            return False, "Praat wrote no result (exit %s) %s" % (p.returncode, tail[-300:])
        job.praat_log = meta.get("log", "")
        if meta.get("end") != "1" or meta.get("status") != "ok":
            return False, meta.get("msg", "render failed")
        try:
            a, sr = sf.read(out, dtype="float32", always_2d=True)
        except Exception as ex:                              # noqa: BLE001
            return False, "cannot read rendered WAV: %s" % ex
        used = meta.get("used", "")
        if used not in TRANSFORM_IDS:
            return False, "render reported an unknown transformation '%s'" % used
        job.answer, job.answer_sr, job.used = a, int(sr), used
        job.praat_sec = meta.get("sec", "")
        return True, meta.get("msg", "ok")


class Job:
    def __init__(self, jid, audio, sr, t):
        self.id = jid
        self.tag = "%04d" % jid
        self.audio = audio            # frames x channels float32 (musician)
        self.sr = sr
        self.t = dict(t)              # wall-clock timestamps
        self.selected = ""
        self.used = ""
        self.pairs = []
        self.wav = ""
        self.files = []
        self.answer = None
        self.answer_sr = sr
        self.msg = ""
        self.praat_log = ""
        self.praat_sec = ""
        # v0.3.0 sonic memory
        self.kind = "transform"       # transform | recall | recall_transform
        self.phrase_id = ""           # Corpus A id of the live phrase
        self.source_id = ""           # corpus id of the audio sent to Praat
        self.source_corpus = "A"
        self.recall_item = None
        self.match = None
        self.gen_out = 1              # generation of a Praat result
        self.secondary = None         # v0.4.0 secondary voice spec (dict) or None
        self.floor_db = None          # v0.4.20 the detector's noise floor at the phrase end
        self.leak_expected = None     # v0.4.1 expected leakage dBFS at phrase end
        self.influences = []          # v0.4.8 (label, weight, phrase id) of earlier phrases
        self.contrib = []             # v0.4.9 (label, share of the chosen score, phrase id)
        self.contam = 0.0             # v0.4.13 share of the phrase energy that is speaker leakage
        self.contam_state = "clean"   #   clean | light | contaminated | heavy | unknown
        self.no_store = ""            # v0.4.21 why neither the phrase nor its answer is remembered
        self.action_name = ""


def pid_alive(pid):
    """True while process `pid` exists (no psutil; Windows via ctypes)."""
    try:
        pid = int(pid)
    except (TypeError, ValueError):
        return False
    if pid <= 0:
        return False
    if sys.platform.startswith("win"):
        import ctypes
        from ctypes import wintypes
        k32 = ctypes.windll.kernel32
        h = k32.OpenProcess(0x1000, False, pid)          # QUERY_LIMITED_INFORMATION
        if not h:
            return False
        code = wintypes.DWORD()
        ok = k32.GetExitCodeProcess(h, ctypes.byref(code))
        k32.CloseHandle(h)
        return bool(ok) and code.value == 259             # STILL_ACTIVE
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    except OSError:
        return False
    return True


def proc_start_token(pid):
    """v0.3.1: an identity token for process `pid` = its start time as the
    OS reports it ("" if unknown).  A PID number alone can be reused by an
    unrelated process; PID + start time cannot."""
    try:
        pid = int(pid)
    except (TypeError, ValueError):
        return ""
    if pid <= 0:
        return ""
    try:
        if sys.platform.startswith("win"):
            import ctypes
            from ctypes import wintypes
            k32 = ctypes.windll.kernel32
            h = k32.OpenProcess(0x1000, False, pid)
            if not h:
                return ""
            try:
                c, e, k, u = (wintypes.FILETIME() for _ in range(4))
                if not k32.GetProcessTimes(h, ctypes.byref(c), ctypes.byref(e),
                                           ctypes.byref(k), ctypes.byref(u)):
                    return ""
                return "w%d" % ((c.dwHighDateTime << 32) | c.dwLowDateTime)
            finally:
                k32.CloseHandle(h)
        if os.path.exists("/proc/%d/stat" % pid):
            with open("/proc/%d/stat" % pid) as fh:
                raw = fh.read()
            return "l" + raw[raw.rindex(")") + 2:].split()[19]      # field 22: starttime
        out = subprocess.run(["ps", "-o", "lstart=", "-p", str(pid)], capture_output=True,
                             text=True, timeout=5).stdout.strip()
        return ("m" + out.replace(" ", "_")) if out else ""
    except Exception:                                        # noqa: BLE001
        return ""


def owner_alive(info):
    """v0.3.1: is the engine recorded in launch.txt (pid + start token) still
    running?  A live PID whose start time differs is a REUSED PID = dead."""
    pid = info.get("pid")
    if not pid or not pid_alive(pid):
        return False
    tok = info.get("start", "")
    if not tok:
        return True                  # identity unknown: treat as alive (never delete)
    now = proc_start_token(pid)
    return (not now) or now == tok


def remove_tree(path, attempts=40, delay=0.25):
    """Delete a session folder with bounded retries (Windows file locks).
    Returns the list of paths that could NOT be removed (empty = success)."""
    for _ in range(attempts):
        if not os.path.exists(path):
            return []
        for dirpath, dirnames, names in os.walk(path, topdown=False):
            for n in names:
                try:
                    os.remove(os.path.join(dirpath, n))
                except OSError:
                    pass
            for d in dirnames:
                try:
                    os.rmdir(os.path.join(dirpath, d))
                except OSError:
                    pass
        try:
            os.rmdir(path)
        except OSError:
            pass
        if not os.path.exists(path):
            return []
        time.sleep(delay)
    left = []
    for dirpath, dirnames, names in os.walk(path):
        left += [os.path.join(dirpath, n) for n in names]
    return left or [path]


# files the Praat GUI still needs after the engine has finished; everything
# else in the session folder belongs to the engine and is deleted by it
AUTOCAL_REPORT_FILE = "calibration_report.txt"      # v0.4.14
PRAAT_OWNED = ("status.txt", "summary.txt", "praat_alive.txt", "stop.request", "launch.txt",
               "cleanup.pending", AUTOCAL_REPORT_FILE)


class Engine:
    def __init__(self, args, sd):
        import numpy as np
        self.np, self.sd, self.a = np, sd, args
        self.sr, self.ch = int(args.sr), int(args.channels)
        self.session = args.session
        self.stop_ev = threading.Event()
        self.in_q = queue.Queue(maxsize=3000)          # 30 s of 10 ms blocks
        self.phrase_q = BoundedJobQueue("pending phrases", args.max_pending,
                                        args.overflow, self._dropped)
        self.render_q = BoundedJobQueue("pending renders", args.max_pending,
                                        args.overflow, self._dropped)
        self.play_q = BoundedJobQueue("pending responses", args.max_responses,
                                      args.overflow, self._dropped)
        self.b_q = queue.Queue(maxsize=8)               # Praat results -> Corpus B
        self.det = PhraseDetector(self.sr, self.ch, args.sensitivity, args.min_phrase,
                                  args.end_silence, args.max_phrase, args.preroll)
        # v0.4.13 feedback protection: off | legacy (v0.2-v0.4.12 leakage
        # guard) | adaptive (envelope gate).  "auto" = old command lines:
        # --leak-guard 1 -> adaptive, 0 -> off.
        gm = getattr(args, "gate_mode", "auto")
        if gm not in ("off", "legacy", "adaptive"):
            gm = "adaptive" if args.leak_guard else "off"
        self.gate_mode = gm
        args.leak_guard = 1 if gm == "legacy" else 0
        if args.leak_guard:
            self.det.leak_level = self._expected_leak_db
        self.hop_s = self.det.hop_s
        self.gate = EchoGate(self.sr, self.det.hop, args.max_phrase) if gm == "adaptive" else None
        # v0.4.14 automatic calibration (adaptive gate only): it includes the
        # calibration sound, so --calib-burst then plays nothing of its own
        self.autocal = AutoCalibrator(self) if (self.gate is not None and
                                                getattr(args, "auto_calib", 0)) else None
        self.cal = "pending" if (self.gate is not None and getattr(args, "calib_burst", 0)
                                 and args.play and self.autocal is None) else "off"
        self._cal_wait, self._cal_n, self._cal_frames = 0, 0, 0
        self._pending = None
        self._later = collections.deque()  # v0.4.19: input after a break, not yet reached
        self._cut = False                  # the next frame is the first after a break
        self._gaps_seen = 0
        self._noise_ver, self._noise_settled = 0, False
        self._t_leak = 0.0
        self._sup_run, self._sup_gap, self._sup_open, self._sup_valid = 0, 0, False, False
        self.in_clock, self.out_clock = StreamClock(self.sr), StreamClock(self.sr)
        self.sync_ms = 0.0                 # v0.4.19: how long frames wait for their reference
        self.sync_max_ms = 0.0
        self.pa_latency = {}               # PortAudio's own figures, for the log only
        self.in_ring = Ring(self.sr, 3.0)
        self.out_ring = Ring(self.sr, args.max_phrase + LEAK_MAX_LAG_S + 2.0)
        # v0.4.0: the two output channels too (stereo leakage check)
        self.out_ring_l = Ring(self.sr, args.max_phrase + LEAK_MAX_LAG_S + 2.0)
        self.out_ring_r = Ring(self.sr, args.max_phrase + LEAK_MAX_LAG_S + 2.0)
        self.c = collections.Counter()
        self.state, self.message, self.processing, self.playing = "starting", "", "", ""
        self.stage = "start"
        self.input_db = -120.0
        self.lv_hist = collections.deque(maxlen=10)       # v0.4.10: last 100 ms
        self.det_event = ("", 0.0)                         # v0.4.11: last detector event
        self.leak_db, self.leak_rho = None, 0.0
        self.leak_lag, self.leak_cand, self.leak_conf = None, None, 0
        self.out_hold_db, self.out_hold_t = -120.0, 0.0
        self.out_ch = 1
        self.next_id = 1
        self.fatal = ""
        self.summary = []
        self.events = []
        self.delays = []
        self.t_start = time.time()
        self.t_activity = time.time()
        self.log_fh = None
        if args.debug_log and args.debug_log.lower() != "none":
            if os.path.basename(args.debug_log).startswith("CallResponse_"):
                prune_logs(args.debug_log, 19)          # v0.4.13 retained logs: newest 20
            try:
                self.log_fh = open(args.debug_log, "a", encoding="utf-8")
            except OSError:
                self.log_fh = None
        self.renderer = PraatRenderer(args.praat, args.script, self.session, self.log)
        # ---- v0.3.0 sonic memory ----
        self.mcfg = {
            "enabled": bool(args.memory) and args.response_mode != "transform",
            "response_mode": args.response_mode, "use_A": bool(args.use_a),
            "use_B": bool(args.use_b), "use_C": bool(args.use_c),
            "sim_mode": args.sim_mode, "min_similarity": args.min_sim,
            "w_live": args.w_live, "w_processed": args.w_processed,
            "w_preloaded": args.w_preloaded, "p_transform": args.p_transform,
            "p_recall": args.p_recall, "p_recall_transform": args.p_recall_transform,
            "max_generation": args.max_generation, "max_live": args.max_live,
            "max_processed": args.max_processed, "max_ram_min": args.max_ram_min,
            "max_item_s": args.max_item_s, "candidates": args.candidates,
            "evolving": bool(args.evolving), "layered": bool(args.layered),
            "recent_exclude": args.recent_exclude, "cooldown": args.cooldown,
            "same_family_exclusion": bool(args.same_family),
            "c_max_items": args.c_max_items, "c_max_files": args.c_max_files,
            "c_max_per_file": args.c_max_per_file, "c_min_item_s": args.c_min_item_s,
        }
        seed = args.seed if args.seed > 0 else 1 + (zlib.crc32(self.session.encode()) % 2000000000)
        self.memory = SonicMemory(self.mcfg, seed, self.log)
        self.last_recall, self.last_match, self.last_action = "", "", ""
        # v0.4.8 phrase-level influence memory: previous phrases (id, desc, t)
        self.inf_depth = max(1, min(8, int(args.influence_depth)))
        self.inf_decay = clamp(float(args.influence_decay), 0.0, 1.0)
        self.inf_trend = clamp(float(args.trend_weight), 0.0, 1.0)
        self.history = collections.deque(maxlen=max(1, self.inf_depth))
        self.fault = os.environ.get("AUDIOTOOLS_CR_FAULT", "")   # test hook, inert by default
        self.status_fail_streak = 0
        # ---- v0.4.0 polyphonic spatial playback ----
        import random
        self.pcfg = {
            "polyphony": bool(args.polyphony), "max_voices": max(1, int(args.max_voices)),
            "density": clamp(args.density, 0.0, 1.0), "width": clamp(args.stereo_width, 0.0, 1.0),
            "movement": clamp(args.movement, 0.0, 1.0),
            "pan_variation": clamp(args.pan_variation, 0.0, 1.0),
            "fade_in": max(0.003, args.fade_in_ms / 1000.0),
            "fade_out": max(0.003, args.fade_out_ms / 1000.0),
            "transients": bool(args.preserve_transients),
            "level_match": bool(args.level_match),
            "background": bool(args.background) and bool(args.polyphony)
                          and args.response_mode != "corpus_only",
            "bg_db": float(args.background_db),
            "corpus_c_db": clamp(float(args.corpus_c_db), -12.0, 12.0),
            "layer_shape": args.layer_shape,
        }
        # v0.4.1: relative follower of the performer's playing level
        self.follower = LevelFollower(args.follow_range) if args.follow_input else None
        self.prng = random.Random(seed + 7919)       # playback choices only
        self.mixer = Mixer(self.sr)
        self.space = SpaceAllocator(self.prng, self.pcfg["width"], self.pcfg["pan_variation"])
        self.bg_recent = collections.deque(maxlen=4)
        self.bg_state = "off" if not self.pcfg["background"] else "waiting for material"
        self.t_performer = 0.0
        self.t_texture = -1e9                 # last background texture started
        self.bg_paused = False
        self.recent_answers = collections.deque(maxlen=3)
        self.layer_history = collections.deque(maxlen=4)
        # ---- v0.4.6 memory map ----
        self.graph = MemoryGraph(self.memory, args.sim_mode, args.min_sim) \
            if self.mcfg["enabled"] else None
        self.graph_data = None           # (rows, nodes), replaced whole by the brain thread
        self.graph_ver = 0
        self.graph_written = (0, None)
        self.graph_file_ver = 0
        self.t_graph = 0.0

    # ---------------- logging ----------------
    def log(self, msg, event=False):
        line = "%8.3f  %s" % (time.time() - self.t_start, msg)
        if event:
            self.events.append(line)
        if self.log_fh:
            try:
                self.log_fh.write(line + "\n")
                self.log_fh.flush()
            except (OSError, ValueError):
                pass

    def _dropped(self, job, why):
        self.c["dropped"] += 1
        self.log("DROPPED job %s (%s): %s" % (job.tag, job.selected or "unanalysed", why), True)
        self._cleanup_job(job)

    def _cleanup_job(self, job):
        for f in job.files:
            for _ in range(20):                          # Windows: bounded retries
                try:
                    if os.path.exists(f):
                        os.remove(f)
                    break
                except OSError:
                    time.sleep(0.05)
        job.files = []

    def _check_fault(self, where):
        if self.fault == where:
            self.fault = ""
            raise RuntimeError("injected test fault in %s worker" % where)

    # ---------------- audio callbacks (no DSP, no I/O, no locks held long) --------
    def _in_cb(self, indata, frames, tinfo, status):
        if status:
            self.c["input_status"] += 1
            if getattr(status, "input_overflow", False) or getattr(status, "input_underflow", False):
                self.in_clock.reset()
        t = self.in_clock.stamp(frames, audio_now())
        self._note_latency("in", tinfo)
        try:
            self.in_q.put_nowait((indata.copy(), t, self.in_clock.gap))
        except queue.Full:
            self.c["overruns"] += 1

    def _out_cb(self, outdata, frames, tinfo, status):
        """v0.4.0: sums the active voices (Mixer.render: slices, gain ramps,
        limiter).  No file access, no locks held, no DSP beyond additions."""
        if status:
            self.c["output_status"] += 1
            if getattr(status, "output_underflow", False) or getattr(status, "output_overflow", False):
                self.out_clock.reset()
        t = self.out_clock.stamp(frames, audio_now())
        self._note_latency("out", tinfo)
        mix = self.mixer.render(frames)
        if self.out_ch == 1:
            outdata[:, 0] = mix.mean(axis=1)
        else:
            outdata[:, :2] = mix
            if outdata.shape[1] > 2:
                outdata[:, 2:] = 0
        self._ref_push(mix, t, self.out_clock.gap)

    def _note_latency(self, side, tinfo):
        """v0.4.19: PortAudio's ADC / DAC times, once, for the log.  They are
        not used for the alignment: several host APIs report 0 or a nominal
        value, while the gate measures the whole delay itself."""
        if side in self.pa_latency or tinfo is None:
            return
        try:
            now = float(tinfo.currentTime)
            v = now - float(tinfo.inputBufferAdcTime) if side == "in" else \
                float(tinfo.outputBufferDacTime) - now
            self.pa_latency[side] = 1000 * v if now > 0 and 0 <= v < 5 else None
        except (AttributeError, TypeError, ValueError):
            self.pa_latency[side] = None

    def _ref_push(self, mix, t, gap=None):
        """What was just played -> the reference rings (leakage estimate)."""
        mono = mix.mean(axis=1)
        self.out_ring.append(mono, t, gap)
        self.out_ring_l.append(mix[:, 0], t, gap)
        self.out_ring_r.append(mix[:, 1], t, gap)
        # v0.4.0: the LOUDER channel - a voice panned towards the speaker the
        # microphone hears best must not be underestimated by the L+R mean
        lv = max(db_of(mix[:, 0]), db_of(mix[:, 1])) if self.out_ch == 2 else db_of(mono)
        held = self.out_hold_db - 20.0 * (t - self.out_hold_t)
        if lv >= held:
            self.out_hold_db, self.out_hold_t = lv, t

    def _out_level_now(self):
        return self.out_hold_db - 20.0 * (time.time() - self.out_hold_t)

    def _expected_leak_db(self):
        if self.leak_db is None:
            return None
        lv = self._out_level_now()
        if lv < -70:
            return None
        # v0.4.0: while ONLY the background texture sounds, its grain peaks
        # stand above its block level: 4 dB more margin (still far below a
        # played gesture, since the background sits around -33 dBFS)
        act = self.mixer.active()
        if act and all(v.role == "bg" for v in act):
            return lv + self.leak_db + 4.0
        return lv + self.leak_db

    # ---------------- DETECT thread (detection only; never searches memory) ----
    def _detect_loop(self):
        try:
            while not self.stop_ev.is_set():
                try:
                    block, tb, gap = self.in_q.get(timeout=0.2)
                except queue.Empty:
                    continue
                self._process_block(block, tb, gap)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            self.fatal = "detector failed: %s" % ex
            self.log(self.fatal + " | " + traceback.format_exc().replace("\n", " | "), True)
            self.stop_ev.set()

    def _process_block(self, block, tb, gap=None):
        """One input block (v0.4.13: split from the loop so the whole
        detection chain can be driven offline by the self-test)."""
        np = self.np
        hop = self.det.hop
        mono = block[:, 0] if block.shape[1] == 1 else block.mean(axis=1)
        self.in_ring.append(mono, tb, gap)
        # v0.4.19: samples after a break in the input keep their own time
        now, late = tb, self._later
        prev = late[-1] if late else ([self._pending, self._t_pend] if self._pending is not None
                                      else None)
        if prev is not None and (gap is not None or
                                 tb - len(block) / float(self.sr) - prev[1] > RING_JUMP_S):
            self.c["input_gaps"] += 1
            late.append([block, tb])
        elif prev is None:
            self._pending, self._t_pend = block, tb
        elif late:
            late[-1] = [np.concatenate([prev[0], block], axis=0), tb]
        else:
            self._pending, self._t_pend = np.concatenate([prev[0], block], axis=0), tb
        while True:
            if not self._drain(now) or not late:
                break
            # everything before the break is done: go on after it (the < 10 ms
            # that did not fill a frame are kept, no sample is lost)
            nxt, t_nxt = late.popleft()
            self._pending = np.concatenate([self._pending, nxt], axis=0)
            self._t_pend = t_nxt
            self._cut = True
        self._housekeep(tb)

    def _drain(self, now):
        """The complete frames of the current continuous stretch.  False when
        a frame still waits for its reference."""
        np = self.np
        hop = self.det.hop
        pending, tb = self._pending, self._t_pend
        done = True
        while len(pending) >= hop:
            g = None
            tf = tb - (len(pending) - hop) / float(self.sr)      # end of this frame
            if self.gate is not None:
                # v0.4.19: wait until the output of this moment is KNOWN
                rg = self.out_ring_r
                ref_ok = rg.ready(tf)
                if not ref_ok:
                    if now - tf < REF_WAIT_MAX_S:
                        done = False
                        break
                    self.c["ref_missing"] += 1
                    if self.c["ref_missing"] == 1:
                        self.log("gate: the output of a microphone frame did not arrive within "
                                 "%.0f ms - treated as unknown" % (1000 * REF_WAIT_MAX_S), True)
                elif rg.unknown(tf - self.hop_s, tf):
                    ref_ok = False           # written, but across a discontinuity
                    self.c["ref_unknown"] += 1
                if rg.gap_count != self._gaps_seen:
                    self._gaps_seen = rg.gap_count
                    t_br = rg.last_break()
                    if t_br is not None and tf - self.hop_s > t_br:
                        # found out late: the frames since then used wrong samples
                        self.gate.mark_unknown(math.ceil((tf - self.hop_s - t_br) / self.hop_s))
                w_ms = 1000 * (now - tf)
                self.sync_ms += 0.02 * (w_ms - self.sync_ms)
                self.sync_max_ms = max(self.sync_max_ms, w_ms)
                g = self._gate_frame(pending[:hop], tf, ref_ok, self._cut)
                self._cut = False
            ev = self.det.feed(pending[:hop], g)
            # v0.4.10: the meter shows the detector's own frame level
            self.lv_hist.append(self.det.last_db)
            self.input_db = max(self.lv_hist)
            pending = pending[hop:]
            if self.det.state == "PHRASE":
                self.t_performer = now
            if ev == "onset":
                self.log("onset (floor %.1f dBFS, thr %.1f)" %
                         (self.det.floor, self.det.thresholds()[0]))
            elif ev == "discarded":
                if self.det.last_discard == "noise":
                    self.det_event = ("noise ignored, background learned", time.time())
                    self.log("background noise mistaken for a phrase - ignored, floor "
                             "%.1f dBFS" % self.det.floor, True)
                else:
                    self.det_event = ("too short, ignored", time.time())
                    self.log("short trigger discarded (< %.2f s)" % self.a.min_phrase)
            elif ev == "end":
                self.det_event = ({"silence": "phrase end (silence)",
                                   "background": "phrase end (background learned)",
                                   "max_duration": "split at Max_phrase_s (continues)",
                                   "max_duration_steady": "steady noise learned as "
                                                          "background"}.get(
                    self.det.ended_by, self.det.ended_by), time.time())
                self._finalize(tf)
                self.det.rearm()
        self._pending = pending
        return done

    def _housekeep(self, tb):
        if tb - self._t_leak >= 1.0:
            self._t_leak = tb
            if self.gate is None:
                self._update_leak(tb)
            else:
                gt = self.gate
                self.leak_db = gt.coupling_db
                if gt.playing and self.log_fh:
                    self.log("gate: %s | delay %s | coupling %s | leak est %.1f dBFS | input "
                             "%.1f | residual %.1f | fits %d (delay corr %.2f)" % (
                                 gt.state(self.det.state == "PHRASE"),
                                 "?" if gt.d is None else "%.0f ms" % (1000 * gt.d * gt.hop_s),
                                 "?" if gt.coupling_db is None else "%.1f dB" % gt.coupling_db,
                                 gt.leak_db, gt.raw_db, gt.resid_db, gt.fits, gt.d_corr))

    def _gate_frame(self, blk, t, ref_ok=True, cut=False):
        """v0.4.13 adaptive envelope gate, one detector frame: the reference
        of the same wall-clock interval, the optional calibration sound and
        the bookkeeping of suppressed triggers."""
        d = self.det
        gt = self.gate
        m = blk[:, 0] if blk.shape[1] == 1 else blk.mean(axis=1)
        rl = self.out_ring_l.segment(t, self.hop_s)
        rr = self.out_ring_r.segment(t, self.hop_s)
        # v0.4.14 automatic calibration: it starts once the detector has its
        # first floor and HOLDS detection (no onset is possible) until done
        ac = self.autocal
        if ac is not None and ac.stage == "wait" and d.state == "LISTENING":
            ac.begin()
        hold = ac is not None and ac.holding()
        quiet = (ac.stage == "noise") if hold else (d.state == "LISTENING" and d.above == 0)
        # v0.4.19: sound just learned as "background" may have been a gesture;
        # until that is settled the gate must not take it for leakage either
        if d.floor_before is None:
            if gt.noise_b is not None:
                gt.noise_ended()
        elif d.noise_ver != self._noise_ver:
            gt.learn_noise(30 if d.noise_fast else 100)
            self._noise_settled = False
        self._noise_ver = d.noise_ver
        if d.floor_before is not None and d.settled and not self._noise_settled:
            gt.noise_settled()
            self._noise_settled = True
        off, playing, lift = gt.feed(m, rl, rr, quiet=quiet,
                                     in_phrase=(d.state == "PHRASE" or
                                                (d.floor_before is not None and not d.settled)),
                                     ref_ok=ref_ok, cut=cut)
        if hold:
            ac.frame(blk, m, t)
            return GATE_CALIBRATING_DB, True, -200.0    # never a phrase
        if self.cal == "pending" and d.state == "LISTENING":
            self._cal_wait += 1
            if self._cal_wait >= int(0.3 / self.hop_s):
                burst = calibration_burst(self.sr)
                self._cal_frames = int((len(burst) / float(self.sr) + GATE_MAX_DELAY_S + 0.5)
                                       / self.hop_s)
                self._cal_n = 0
                self.cal = "playing"
                self.mixer.add(Voice(burst, "fg", "Calibration sound", 0.0))
                self.log("calibration sound started (%.2f s)" % (len(burst) / float(self.sr)), True)
        if self.cal == "playing":
            self._cal_n += 1
            if self._cal_n >= self._cal_frames:
                ok = gt.calibrate(self._cal_frames)
                self.cal = "done" if ok else "failed"
                self.log("calibration %s" % (
                    "done: delay %.0f ms, coupling %.1f dB" % (
                        1000 * gt.d * gt.hop_s, gt.coupling_db if gt.coupling_db is not None
                        else float("nan")) if ok else
                    "no leakage model from the calibration sound (not heard, or not usable) - the gate "
                    "learns from the first answers instead"), True)
            return GATE_CALIBRATING_DB, True, -200.0    # never a phrase
        # suppressed triggers: the input stood above the start threshold with
        # playback, the residual did not, and no phrase followed
        if d.floor is not None:
            on = d.base_thresholds()[0]
            if playing and off < -1.0 and d.state == "LISTENING" and gt.raw_db > on:
                self._sup_run += 1
                if self._sup_run == GATE_NOVEL_RUN and not self._sup_open:
                    self._sup_open, self._sup_valid, self._sup_gap = True, True, 0
            else:
                self._sup_run = 0
            if self._sup_open:
                if d.state == "PHRASE":
                    self._sup_valid = False
                self._sup_gap = self._sup_gap + 1 if gt.raw_db <= on else 0
                if self._sup_gap >= int(0.6 / self.hop_s) or not playing:
                    if self._sup_valid:
                        self.c["gate_suppressed"] += 1
                        self.log("gate: playback above the start threshold did not trigger "
                                 "(suppressed trigger %d)" % self.c["gate_suppressed"], True)
                    self._sup_open = False
        return off, playing, lift, gt.noise_expect()

    def _update_leak(self, t_end):
        """A leakage level is trusted only for a VALIDATED path: a sharp PHAT
        peak at a plausible delay, confirmed by two consecutive estimates
        within 1 ms.  Otherwise any previous estimate decays."""
        if self._out_level_now() < -50:
            return
        y = self.in_ring.segment(t_end, 1.0)
        x = self.out_ring.segment(t_end, 1.0 + LEAK_MAX_LAG_S)
        if db_of(x) < -55 or db_of(y) < -70:
            return
        r = leak_path(x, y, int(LEAK_MAX_LAG_S * self.sr), self.sr)
        self.leak_rho = r["rho"]
        if r["plausible"] and r["a"] != 0:
            if self.leak_cand is not None and abs(r["lag"] - self.leak_cand) <= int(0.001 * self.sr):
                self.leak_conf += 1
            else:
                self.leak_conf = 1
            self.leak_cand = r["lag"]
        else:
            self.leak_conf, self.leak_cand = 0, None
        if self.leak_conf >= 2:
            self.leak_lag = r["lag"]
            if abs(r["rho"]) >= LEAK_GAIN_RHO:
                g = 20 * math.log10(abs(r["a"]))
                self.leak_db = g if self.leak_db is None else max(g, self.leak_db - 0.5)
                self.log("leakage path %.1f dB at %.1f ms (z %.0f, dominance %.1f, rho %.2f)" %
                         (g, 1000.0 * r["lag"] / self.sr, r["z"], r["dom"], r["rho"]))
            else:
                self.log("leakage path confirmed at %.1f ms; gain kept (performer playing, "
                         "rho %.2f)" % (1000.0 * r["lag"] / self.sr, r["rho"]))
        elif (self.leak_db is not None and self.leak_conf == 0 and
              db_of(x) + self.leak_db > self.det.floor + 10.0):
            # v0.4.0: decay only with EVIDENCE that the path is gone: the
            # predicted leakage would stand 10 dB above the input floor, yet
            # no path is found.  A quiet (or smooth, tonal) background layer
            # is not measurable and must not erase what was learned.
            self.leak_db -= 3.0
            if self.leak_db < -80:
                self.leak_db, self.leak_lag = None, None
        if self.leak_db is not None and self.leak_db > -20 and not self.c["leak_warned"]:
            self.c["leak_warned"] = 1
            self.log("WARNING: speaker->microphone leakage %.1f dB - use headphones or "
                     "separate the output from the microphone" % self.leak_db, True)

    def _finalize(self, tb):
        """Cut the finished phrase, run the (cheap) leakage check, hand it to
        the brain worker.  Analysis and memory work happen THERE."""
        np = self.np
        d = self.det
        end_idx = d.phrase_end_index()
        audio = d.phrase_audio()
        t_audio_end = tb - (len(d.buf) - end_idx) * d.hop_s
        t_end = tb - d.silence_frames_after_last_active() * d.hop_s
        dur = len(audio) / self.sr
        t_audio_start = t_audio_end - dur
        t_onset = t_audio_start + d.start_active * d.hop_s
        jid = self.next_id
        self.next_id += 1
        job = Job(jid, audio.astype(np.float32), self.sr,
                  {"onset": t_onset, "end": t_end, "detected": time.time()})
        self.c["phrases"] += 1
        self.t_activity = time.time()
        job.leak_expected = self._expected_leak_db()
        job.floor_db = None if d.floor is None else d.noise_ref()
        lv = d.buf_db[d.start_active:end_idx]
        if lv and d.floor is not None and \
                float(np.percentile(lv, 95)) < d.base_thresholds()[0] + FAINT_DB:
            job.no_store = "hardly above the room noise"
        self.log("phrase %s: %.2f s, ended by %s, detection delay %.3f s" %
                 (job.tag, dur, d.ended_by, time.time() - t_end))
        mono = audio[:, 0] if audio.shape[1] == 1 else audio.mean(axis=1)
        if self.gate is not None and d.floor is not None:
            # v0.4.13: judge the phrase in hindsight with the current model
            off_base = d.base_thresholds()[1]
            v = self.gate.verdict(len(d.buf) - d.start_active, len(d.buf) - end_idx, off_base)
            job.contam = v["leak_share"]
            job.contam_state = ("unknown" if not v["known"] else
                                "clean" if v["leak_share"] < CONTAM_LIGHT else
                                "light" if v["leak_share"] < CONTAM_FOLLOW else
                                "contaminated" if v["leak_share"] < CONTAM_HEAVY else "heavy")
            if "trim" in v:
                # keep the part with residual activity (the audio itself is
                # never modified - only where the phrase begins and ends)
                f0, f1 = v["trim"]
                s0 = (d.start_active + f0) * d.hop if f0 > 0 else 0
                s1 = min(len(audio), (d.start_active + f1) * d.hop)
                self.c["gate_trimmed"] += 1
                self.log("phrase %s: bounds follow the residual activity - %.2f s of playback "
                         "before and %.2f s after the gesture left out" % (
                             job.tag, s0 / float(self.sr), (len(audio) - s1) / float(self.sr)))
                job.t["onset"] = t_audio_start + s0 / float(self.sr) + \
                    (d.start_active * d.hop_s if f0 == 0 else self.a.preroll)
                job.t["end"] = min(job.t["end"], t_audio_start + s1 / float(self.sr))
                audio = audio[s0:s1]
                job.audio = audio.astype(np.float32)
                dur = len(audio) / self.sr
                mono = audio[:, 0] if audio.shape[1] == 1 else audio.mean(axis=1)
            if v["playback_only"]:
                self.c["gate_discarded"] += 1
                self.log("phrase %s DISCARDED as playback only: residual activity %.2f s, "
                         "playback present %.0f %% of it, %.0f %% of its energy is predicted "
                         "leakage" % (job.tag, v["novel_s"], 100 * v["play_share"],
                                      100 * v["leak_share"]), True)
                return
            if v["play_share"] >= 0.2 and v["novel_s"] is not None and \
                    v["novel_s"] < self.a.min_phrase:
                job.no_store = "only %.2f s of it are not playback" % v["novel_s"]
            if job.contam >= CONTAM_HEAVY:
                job.no_store = "%.0f %% of its energy is speaker leakage" % (100 * job.contam)
            if v["play_share"] >= 0.2:
                self.c["doubletalk"] += 1
                self.c["contam_" + job.contam_state] += 1
                self.log("phrase %s accepted OVER PLAYBACK (double-talk %d): residual activity "
                         "%s, playback present %.0f %%, leakage %.0f %% of its energy (%s)" % (
                             job.tag, self.c["doubletalk"],
                             "?" if v["novel_s"] is None else "%.2f s" % v["novel_s"],
                             100 * v["play_share"], 100 * v["leak_share"], job.contam_state), True)
        if self.a.leak_guard and self.leak_lag is not None and self._out_level_now() > -70:
            x = self.out_ring.segment(t_audio_end, dur + LEAK_MAX_LAG_S)
            if db_of(x) > -55:
                mx = int(LEAK_MAX_LAG_S * self.sr)
                a, rho, lag = leak_fit(x, mono, mx)
                # +-3 ms: separate input / output clocks drift by a few ms
                tol = int(LEAK_LAG_TOL_S * self.sr)
                if abs(lag - self.leak_lag) > tol:
                    a, rho, lag = 0.0, 0.0, self.leak_lag
                # v0.4.0: several voices in different places - also test the
                # two output channels separately at the validated delay
                r2s = 0.0
                if self.out_ch == 2:
                    xl = self.out_ring_l.segment(t_audio_end, dur + LEAK_MAX_LAG_S)
                    xr = self.out_ring_r.segment(t_audio_end, dur + LEAK_MAX_LAG_S)
                    step = max(1, int(0.0005 * self.sr))
                    for lg in sorted(set([lag] + list(range(self.leak_lag - tol,
                                                            self.leak_lag + tol + 1, step)))):
                        r2s = max(r2s, leak_fit_stereo(xl, xr, mono, mx, lg))
                if r2s > rho * rho:
                    rho = math.sqrt(r2s)
                if rho * rho >= LEAK_DISCARD_RHO2:
                    self.c["leak_discarded"] += 1
                    self.log("phrase %s DISCARDED as playback leakage: %.0f %% of its energy "
                             "is the delayed answer (gain %.1f dB, lag %.0f ms)" %
                             (job.tag, 100 * rho * rho, 20 * math.log10(abs(a) + 1e-12),
                              1000.0 * lag / self.sr), True)
                    return
        if dur < 0.25:
            self.c["too_short"] += 1
            self.log("phrase %s too short for analysis (%.3f s)" % (job.tag, dur), True)
            return
        self.phrase_q.put(job)

    # ---------------- BRAIN thread: analysis, memory, decision ----------------
    def _brain_loop(self):
        try:
            while not self.stop_ev.is_set():
                job = self.phrase_q.get(0.05)
                if job is not None:
                    self._check_fault("brain")
                    self._think(job)
                    continue
                try:
                    done = self.b_q.get_nowait()
                except queue.Empty:
                    continue
                self._insert_processed(done)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            self.fatal = "analysis worker failed: %s" % ex
            self.log(self.fatal + " | " + traceback.format_exc().replace("\n", " | "), True)
            self.stop_ev.set()

    def _graph_publish(self):
        """v0.4.6 (brain thread, or main thread before the workers start)."""
        if self.graph is None:
            return
        try:
            self.graph_data = self.graph.build()
            self.graph_ver += 1
        except Exception as ex:                              # noqa: BLE001
            self.log("memory map not updated: %s" % ex)

    def _graph_write(self, now):
        """v0.4.6 (main thread): graph.tsv when the map or the sounding set
        changed, at most 4 times per second; a locked file is skipped."""
        if self.graph_data is None or now - self.t_graph < 0.25:
            return
        sounding = frozenset(v.item_id for v in self.mixer.active() if v.item_id)
        key = (self.graph_ver, sounding)
        if key == self.graph_written:
            return
        self.t_graph = now
        rows, nodes = self.graph_data
        path = os.path.join(self.session, GRAPH_FILE)
        try:
            write_text_atomic(path, graph_tsv(rows, nodes, sounding))
        except OSError:
            try:
                os.remove(path + ".tmp")
            except OSError:
                pass
            return
        self.graph_written = key
        self.graph_file_ver += 1

    @staticmethod
    def _inf_note(job):
        n = sum(1 for lab, w, pid in getattr(job, "influences", ()) if lab != "trend")
        t = any(lab == "trend" for lab, w, pid in getattr(job, "influences", ()))
        if not n and not t:
            return ""
        return " (%d phrases%s)" % (n + 1, " + trend" if t else "")

    def _forced(self):
        return None if self.a.force in ("", "auto") else self.a.force

    def _write_input(self, job, audio, sr, name):
        import soundfile as sf
        path = os.path.join(self.session, "%s_%s.wav" % (name, job.tag))
        job.files.append(path)                            # tracked BEFORE writing
        sf.write(path, audio, sr, subtype="FLOAT")
        job.wav = path

    def _think(self, job):
        np = self.np
        t0 = time.perf_counter()
        a64 = job.audio.astype(np.float64)
        a_in = a64[:, 0] if a64.shape[1] == 1 else a64
        try:
            F = extract_features(a_in, self.sr, job.floor_db)
            t1 = time.perf_counter()
            info = decide(F, self._forced())
            nch = 1 if a_in.ndim == 1 else a_in.shape[1]
            seed = audio_seed(a_in)
            P = params_all(F, a_in, self.sr, nch, seed)
            desc = memory_descriptor(F) if self.mcfg["enabled"] else None
            t2 = time.perf_counter()
        except Exception as ex:                              # noqa: BLE001
            self.c["failed"] += 1
            self.log("phrase %s analysis failed: %s" % (job.tag, ex), True)
            return
        job.t["analysed"] = time.time()
        corpus_only = self.mcfg["enabled"] and self.mcfg["response_mode"] == "corpus_only"
        ld, idle = None, ""
        if self.follower is not None:
            ld = active_loudness_db(job.audio, self.sr)
        if corpus_only:
            idle = not_playing(job.contam, job.no_store, F["voiced_ratio"], ld,
                               self.follower.hist if self.follower is not None else ())
            if idle:
                job.no_store = idle
        if self.follower is not None:
            le = job.leak_expected
            excl = le is not None and le > ld - 15.0
            if self.gate is not None:
                # v0.4.13: a phrase recorded over playback is not a measure
                # of how loud the performer plays
                excl = job.contam >= CONTAM_FOLLOW or job.contam_state == "unknown"
            off = self.follower.update(ld, excl or bool(idle))
            self.log("phrase %s loudness %.1f dB%s -> level offset %+.1f dB" %
                     (job.tag, ld, " (not counted: speaker leakage)" if excl else
                      " (not counted: not playing)" if idle else "", off))
        mem = self.memory
        job.phrase_id = mem.new_id("A")
        action, why, cand, rt = "transform", "sonic memory off", None, None
        top = []
        t_mem = time.perf_counter()
        if self.mcfg["enabled"]:
            recentA = [it.id for it in mem.items["A"][-self.mcfg["recent_exclude"]:]] \
                if self.mcfg["recent_exclude"] > 0 else []
            horizon = 60.0 * (self.a.session_minutes if self.a.session_minutes > 0 else 20.0)
            progress = (time.time() - self.t_start) / horizon
            gsc = mem._scales(mem.all_items(), desc)
            smode = mem.cfg.get("sim_mode", "hybrid")

            def coherence(d, _q=desc, _sc=gsc):
                # v0.4.9: the retrieval's own similarity (mode, unpitched
                # rule, contour stage), not the map's approximation
                return influence_gate(mem.similarity(_q, [_DescOnly(d)], smode, scales=_sc)[0][1])
            t_phrase = job.t.get("end", time.time())
            infl = influence_queries(self.history, t_phrase, self.inf_depth, self.inf_decay,
                                     self.inf_trend, desc, gate=coherence)
            job.influences = [(lab, w, pid) for d, w, lab, pid in infl]
            cand, top, why = mem.retrieve(desc, exclude_ids={job.phrase_id} | set(recentA),
                                          exclude_roots=set(recentA), progress=progress,
                                          influences=infl)
            if infl:
                self.log("phrase %s influence: last 1.00, %s" % (job.tag, ", ".join(
                    "%s %.2f" % (lab, w) for d, w, lab, pid in infl)))
            rt = pick_recall_transform(cand, top, self._forced(), self.mcfg["max_generation"])
            action, why2 = mem.choose_action(cand, rt)
            why = why2 if cand or rt else why + (" -> silence" if corpus_only else " -> transform")
            if idle:
                action, why, cand, rt = "silence", "corpus only: " + idle, None, None
        t_mem = time.perf_counter() - t_mem
        chosen = cand if action == "recall" else rt if action == "recall_transform" else None
        if chosen is not None and job.influences and len(chosen.get("parts", ())) == \
                1 + len(job.influences):
            tot = sum(chosen["parts"]) or 1.0
            job.contrib = [(lab, part / tot, pid) for (lab, w, pid), part in
                           zip(job.influences, chosen["parts"][1:])]
            self.log("phrase %s: share of the chosen sound's score - last %.2f, %s" % (
                job.tag, chosen["parts"][0] / tot,
                ", ".join("%s %.2f" % (lab, sh) for lab, sh, pid in job.contrib)))
        if job.contam >= CONTAM_HEAVY and not job.no_store:
            job.no_store = "%.0f %% of its energy is speaker leakage" % (100 * job.contam)
        heavy = bool(job.no_store)         # v0.4.21: also a phrase hardly above the room noise
        if desc is not None and not heavy:
            # v0.4.13: a phrase that is mostly the system's own playback does
            # not shape the influence history
            self.history.append((job.phrase_id, desc, job.t.get("end", time.time())))
        job.kind = action
        if action == "silence":
            job.selected = "silence"
            job.action_name = "Silent (not playing)" if idle else "Silent (no corpus match)"
            self.last_recall, self.last_match = "", ""
        elif action == "recall":
            it = cand["item"]
            mem.mark_recalled(it)
            job.recall_item, job.match, job.selected = it, cand["match"], "recall"
            job.source_id, job.source_corpus = it.id, it.corpus
            job.action_name = "Recall %s (%s)" % (it.id, CORPUS_NAMES[it.corpus])
            self.last_recall, self.last_match = "Corpus %s" % it.corpus, "%.2f%s" % (
                cand["match"], self._inf_note(job))
        elif action == "recall_transform":
            it = rt["item"]
            mem.mark_recalled(it)
            ia = it.get_audio()
            ia64 = ia.astype(np.float64)
            ia_in = ia64[:, 0] if ia64.shape[1] == 1 else ia64
            iseed = audio_seed(ia_in)
            dec = rt["decision"]
            iP = params_all(it.F, ia_in, it.sr, 1 if ia_in.ndim == 1 else ia_in.shape[1], iseed)
            job.pairs = decision_pairs(it.F, dec, iP, [
                ("status", "ok"), ("message", "ok"), ("source", "corpus %s" % it.id),
                ("duration", fnum(it.F["duration"], 4)), ("sr", it.sr), ("seed", iseed),
                ("contamination", fnum(job.contam, 3)), ("contamination_state", job.contam_state),
                ("t_phrase_end_epoch", "%.4f" % job.t["end"])])
            self._write_input(job, ia_in.astype(np.float32), it.sr, "c")
            job.selected, job.match = dec["selected"], rt["match"]
            job.source_id, job.source_corpus = it.id, it.corpus
            job.gen_out = it.generation + 1
            job.action_name = "%s on %s" % (DISPLAY_NAMES.get(job.selected, job.selected), it.id)
            self.last_recall, self.last_match = "Corpus %s" % it.corpus, "%.2f%s" % (
                rt["match"], self._inf_note(job))
        else:
            job.selected = info["selected"]
            job.source_id, job.source_corpus, job.gen_out = job.phrase_id, "A", 1
            job.action_name = DISPLAY_NAMES.get(job.selected, job.selected)
            if job.selected != "passthrough":
                self._write_input(job, a_in.astype(np.float32), self.sr, "p")
            job.pairs = decision_pairs(F, info, P, [
                ("status", "ok"), ("message", "ok"), ("source", "live continuous"),
                ("duration", fnum(F["duration"], 4)), ("sr", self.sr), ("channels", nch),
                ("seed", seed), ("t_features", fnum(t1 - t0, 4)), ("t_select", fnum(t2 - t1, 4)),
                ("contamination", fnum(job.contam, 3)), ("contamination_state", job.contam_state),
                ("t_phrase_end_epoch", "%.4f" % job.t["end"])])
            if not self.mcfg["enabled"]:
                self.last_recall, self.last_match = "", ""
        self.last_action = job.action_name
        if self.mcfg["enabled"] and action != "silence":
            self._plan_secondary(job, F, cand, top if self.mcfg["enabled"] else [])
        self.log("phrase %s (%s) -> %s (%s)%s%s  [analysis %.0f ms, memory search %.0f ms over %d "
                 "sounds]" % (job.tag, job.phrase_id, job.action_name, why,
                              "" if job.match is None else "  match %.2f" % job.match,
                              "" if job.contam_state == "clean" else
                              "  recorded over playback: %s (%.0f %% leakage)" % (
                                  job.contam_state, 100 * job.contam),
                              1000 * (t2 - t0), 1000 * t_mem, sum(mem.counts().values())), True)
        if self.log_fh:
            rep = build_report(F, info, P, "Phrase %s - live continuous, %.2f s" %
                               (job.tag, F["duration"]))
            self.log("analysis %s (features %.3f s, selection %.3f s)\n%s" %
                     (job.tag, t1 - t0, t2 - t1, rep.rstrip()))
        # the live phrase enters Corpus A only AFTER its own retrieval
        if self.mcfg["enabled"] and self.mcfg["use_A"] and heavy:
            self.c["contam_not_stored"] += 1
            self.log("phrase %s: %s - %s not stored in Corpus A and not part of the "
                     "influence history" % (job.tag, job.no_store,
                                            "not answered," if idle else "answered, but"), True)
        elif self.mcfg["enabled"] and self.mcfg["use_A"]:
            a_store, _ = trim_quiet(job.audio, self.sr, self.mcfg["max_item_s"])
            mem.add(CorpusItem(job.phrase_id, "A", a_store, self.sr, F, desc, info, time.time(),
                               {"root": job.phrase_id, "parent": None, "method": None,
                                "generation": 0, "source": "live phrase %s" % job.tag,
                                "contamination": job.contam,
                                "contamination_state": job.contam_state}))
        if self.graph is not None:
            g = self.graph
            g.phrase(job.phrase_id, time.time(), info["selected"])
            if self.mcfg["use_A"]:
                g.link([mem.find(job.phrase_id)])
            if action in ("recall", "recall_transform"):
                for lab, share, pid in job.contrib:             # v0.4.9: real shares
                    if pid:
                        g.action(pid, job.source_id, "influence", share)
                g.action(job.phrase_id, job.source_id, action, job.match)
            self._graph_publish()
        if action == "silence":
            # v0.4.1 corpus only: no answer, keep listening
            self.c["kind_silence"] += 1
            self._cleanup_job(job)
            return
        self.render_q.put(job)

    def _plan_secondary(self, job, F, cand, top):
        """v0.4.0 polyphonic density: with probability ~ density, a second,
        quieter voice from memory joins the answer - a related sound (from
        the ranked candidates) or, if none, an independent stored sound -
        entering 0.6-3.5 s after the answer (on the phrase's own pulse when
        it is rhythmic), as an excerpt of 60-100 % of its length, at its own
        place in space.  Runs in the brain thread (owner of the memory)."""
        pc = self.pcfg
        if not pc["polyphony"] or pc["max_voices"] < 2:
            return
        rng = self.prng
        only = self.mcfg["response_mode"] == "corpus_only"
        p = 1.0 if self.mcfg["layered"] and not only else 0.75 * pc["density"]
        busy = len(self.mixer.active())
        if busy >= pc["max_voices"] - 1:
            p *= 0.3                       # avoid constant maximum density
        if rng.random() >= p:
            return
        mem = self.memory
        skip = {job.phrase_id, job.source_id}
        if cand is not None:
            skip.add(cand["item"].id)
        pool = [r["item"] for r in top if r["item"].id not in skip]
        how = "related"
        # layers never repeat a recent answer or a recent layer, and they do NOT
        # enter the answers' cooldown history (v0.3 recall behaviour unchanged)
        recent = set(mem.recall_history) | set(self.layer_history)
        pool = [it for it in pool if it.id not in recent]
        if not pool and not only:              # v0.5.1: corpus only = related sounds only
            pool = [it for corp in ("A", "B", "C") if mem.corpus_weights(0.5)[corp] > 0
                    for it in mem.items[corp] if it.id not in skip and it.id not in recent
                    and it.duration >= 0.8]
            how = "independent"
        if not pool:
            return
        it = rng.choice(pool[:5])
        a = it.get_audio()
        if a is None or len(a) < int(0.5 * it.sr):
            return
        L = len(a)
        st = 0
        if self.pcfg.get("layer_shape", "whole") == "excerpt":
            # v0.4.5: start at an onset of the first 40 %, ALWAYS run to the
            # natural end of the sound (never a random start / early stop)
            starts = [s for s in onset_starts(a, it.sr) if L - s >= int(0.8 * it.sr)]
            st = rng.choice(starts) if starts else 0
        seg = L - st
        shape = "whole" if st == 0 else "excerpt %.1f-%.1f of %.1f s" % (
            st / float(it.sr), L / float(it.sr), L / float(it.sr))
        delay = rng.uniform(0.6, 3.5)
        ioi = F.get("ioi_median", 0.0) or 0.0
        if F.get("onset_rate", 0.0) > 1.5 and 0.08 < ioi < 1.5:
            delay = max(ioi, round(delay / ioi) * ioi)        # on the phrase's pulse
        it.recalls += 1                       # novelty bookkeeping only
        self.layer_history.append(it.id)
        if st > 0:
            self.c["layers_excerpt"] += 1
        job.secondary = {"audio": a[st:], "sr": it.sr, "delay": delay,
                         "corpus": it.corpus, "shape": shape, "item_id": it.id,
                         "gain_db": rng.uniform(-3.0, 1.0),
                         "name": "%s %s" % ("echo of" if how == "related" else "memory", it.id)}
        self.log("phrase %s: secondary voice planned: %s, %s (%.1f s), enters %.2f s after "
                 "the answer" % (job.tag, job.secondary["name"], shape, seg / float(it.sr), delay),
                 True)

    def _insert_processed(self, r):
        """A genuinely NEW Praat result becomes a Corpus B entry, analysed
        from its own audio (not from its source).  `r` is a snapshot made by
        the render worker (tag, answer, sr, used, source_id, gen_out)."""
        mem = self.memory
        if not (self.mcfg["enabled"] and self.mcfg["use_B"]) or r["answer"] is None:
            return
        if r["gen_out"] > self.mcfg["max_generation"]:
            self.log("job %s: generation %d > %d - not stored" %
                     (r["tag"], r["gen_out"], self.mcfg["max_generation"]))
            return
        np = self.np
        sr = r["sr"]
        # v0.4.5: the WHOLE answer (it was a raw first-Max_item_s slice)
        a, cut = trim_quiet(r["answer"], sr, self.a.max_response + TAIL_GRACE_S)
        if cut:
            self.log("job %s: stored answer trimmed at a quiet point to %.1f s" %
                     (r["tag"], len(a) / float(sr)))
        if len(a) < int(0.3 * sr):
            return
        a64 = a.astype(np.float64)
        F, dec, desc = analyse_item(a64[:, 0] if a64.shape[1] == 1 else a64, sr)
        parent = mem.find(r["source_id"])
        if parent is not None:
            sim = mem.similarity(desc, [parent], "hybrid")[0][1]
            if sim >= IDENTITY_SIM:
                self.log("job %s: result almost identical to %s (%.2f) - not stored" %
                         (r["tag"], parent.id, sim), True)
                return
        iid = mem.new_id("B")
        root = parent.root if parent is not None else r["source_id"]
        mem.add(CorpusItem(iid, "B", a.astype(np.float32), sr, F, desc, dec,
                           time.time(), {"root": root, "parent": r["source_id"],
                                         "method": r["used"], "generation": r["gen_out"],
                                         "source": "%s of %s" % (r["used"], r["source_id"])}))
        self.log("memory: %s = %s of %s (generation %d)" %
                 (iid, r["used"], r["source_id"], r["gen_out"]), True)
        if self.graph is not None:
            self.graph.link([mem.find(iid)])
            self.graph.action(r["source_id"], iid, "transform")
            self._graph_publish()

    def _remember_answer(self, job):
        """Render worker: hand a new Praat result to the brain for Corpus B.
        v0.4.21: not when it was made FROM a phrase that is not remembered."""
        if job.no_store and job.kind == "transform":
            self.c["not_stored_B"] += 1
            self.log("job %s: its phrase was not remembered (%s) - the answer is played, but not "
                     "stored in Corpus B" % (job.tag, job.no_store), True)
            return
        try:
            # a snapshot: the play worker releases job.answer later
            self.b_q.put_nowait({"tag": job.tag, "answer": job.answer,
                                 "sr": job.answer_sr, "used": job.used,
                                 "source_id": job.source_id,
                                 "gen_out": job.gen_out})
        except queue.Full:
            self.log("job %s: memory insert queue full - result not stored" % job.tag, True)

    # ---------------- RENDER thread ----------------
    def _render_loop(self):
        try:
            while not self.stop_ev.is_set():
                job = self.render_q.get(0.2)
                if job is None:
                    continue
                self._check_fault("render")
                if job.kind == "recall":
                    a = job.recall_item.get_audio()
                    job.answer, job.answer_sr, job.used = a, job.recall_item.sr, "recall"
                    job.msg = "recalled %s" % job.recall_item.id
                elif job.selected == "passthrough":
                    job.answer, job.answer_sr, job.used = job.audio, job.sr, "passthrough"
                    job.msg = ("Direct Echo: explicit original phrase playback" if self.a.force == "passthrough"
                               else "no transformation reached its confidence threshold")
                    self.c["passthrough"] += 1
                    self.log("job %s: %s - answering with the phrase itself" % (job.tag, job.msg), True)
                else:
                    self.processing = job.action_name
                    job.t["render_start"] = time.time()
                    ok, msg = self.renderer.render(job, self.stop_ev, self.a.max_response,
                                                   self.a.plugin_root)
                    job.t["render_end"] = time.time()
                    self.processing = ""
                    if self.stop_ev.is_set():
                        self.c["dropped"] += 1
                        self.log("job %s (%s): render interrupted by stop (%s) - not played" %
                                 (job.tag, job.selected, msg), True)
                        self._cleanup_job(job)
                        break
                    if self.log_fh and job.praat_log:
                        self.log("praat %s: %s" % (job.tag, job.praat_log))
                    if ok:
                        job.msg = msg
                        if job.used != job.selected:
                            self.log("job %s: %s failed in Praat, runner-up %s used" %
                                     (job.tag, job.selected, job.used), True)
                        self._remember_answer(job)
                    else:
                        self.c["failed"] += 1
                        job.answer, job.answer_sr, job.used = job.audio, job.sr, "passthrough"
                        job.msg = "render failed: %s" % msg
                        self.log("job %s (%s): %s - answering with the untransformed phrase" %
                                 (job.tag, job.selected, job.msg), True)
                    self.log("job %s rendered in %.2f s" %
                             (job.tag, job.t["render_end"] - job.t["render_start"]))
                    self._cleanup_job(job)                # Praat files: no longer needed
                self.play_q.put(job)
        except Exception as ex:                              # noqa: BLE001
            import traceback
            self.fatal = "render worker failed: %s" % ex
            self.log(self.fatal + " | " + traceback.format_exc().replace("\n", " | "), True)
            self.stop_ev.set()

    # ---------------- PLAY thread (v0.4.0: voices, not one buffer) -----------
    def _level_offset(self, corpus=None):
        """v0.4.1: follow-input offset + Corpus C balance, in dB."""
        off = self.follower.offset if self.follower is not None else 0.0
        if corpus == "C":
            off += self.pcfg["corpus_c_db"]
        return off

    def _make_voice(self, a, sr, role, name, wait_s=0.0, gain_db=0.0, corpus=None):
        """Format conversion, length cap, envelope, level, placement, slow
        movement -> a Voice (all off the audio thread).  Returns
        (voice or None, truncated)."""
        np = self.np
        import scipy.signal
        pc = self.pcfg
        a = np.asarray(a, np.float32)
        if a.ndim == 1:
            a = a[:, None]
        if sr != self.sr:
            g = math.gcd(int(sr), self.sr)
            a = scipy.signal.resample_poly(a, self.sr // g, int(sr) // g, axis=0).astype(np.float32)
        # v0.4.5: Max_response_s + grace; longer sounds are cut at their
        # quietest point near the limit (never inside the first 85 %)
        n_in = len(a)
        a, trunc = trim_quiet(a, self.sr, self.a.max_response + TAIL_GRACE_S)
        shape = "whole %.1f s" % (n_in / float(self.sr)) if not trunc else \
            "trimmed %.1f -> %.1f s" % (n_in / float(self.sr), len(a) / float(self.sr))
        if trunc:
            self.c["voices_trimmed"] += 1
        if len(a) < int(0.02 * self.sr):
            return None, trunc
        if getattr(self.a, "force", "auto") == "passthrough":
            # No artistic envelope, gain, or panning; preserve stereo / duplicate mono.
            st = np.repeat(a, 2, axis=1) if a.shape[1] == 1 else a[:, :2].copy()
            pk = float(np.max(np.abs(st)))
            if pk > VOICE_PEAK_CEILING:
                st *= VOICE_PEAK_CEILING / pk
                self.c["voices_peak_trimmed"] += 1
            # v0.4.20: a phrase split at Max_phrase_s starts / ends inside a
            # sound: anti-click ramps only, no artistic envelope
            ni, no = int(0.002 * self.sr), int(0.003 * self.sr)
            st[:ni] *= raised_cosine(ni, True)[:, None]
            st[-no:] *= raised_cosine(no, False)[:, None]
            v = Voice(st, role, name, 0.0, wait=int(wait_s * self.sr))
            v.shape = shape
            return v, trunc
        b, fi, fo = shape_envelope(a, self.sr, pc["fade_in"], pc["fade_out"],
                                   pc["transients"], truncated=trunc)
        gain_db = gain_db + self._level_offset(corpus)
        lvl = {}
        if pc["level_match"]:
            b, _ = level_match(b, ROLE_TARGET_DB[role] + gain_db, sr=self.sr, info=lvl)
        elif gain_db:
            b = (b * 10 ** (gain_db / 20.0)).astype(np.float32)
        center = self.space.place(role, self.mixer.active())
        st = spatialize(b, self.sr, center, pc["movement"], pc["width"], self.prng,
                        slow=(role == "bg"))
        # v0.4.7: the stereo balance can raise one channel (up to +3 dB):
        # keep the placed voice under the per-voice ceiling
        pk = float(np.max(np.abs(st))) if len(st) else 0.0
        if pk > VOICE_PEAK_CEILING:
            st *= VOICE_PEAK_CEILING / pk
            lvl["after_space_db"] = 20 * math.log10(VOICE_PEAK_CEILING / pk)
            self.c["voices_peak_trimmed"] += 1
        v = Voice(st, role, name, center, wait=int(wait_s * self.sr))
        v.shape = shape
        if lvl:
            v.shape += "; level %s%s" % (
                "" if "integrated" not in lvl else "%.1f / burst %.1f dB -> %+.1f dB (%s)" % (
                    lvl["integrated"], lvl["burst"], lvl["gain_db"], lvl["limited_by"]),
                "" if "after_space_db" not in lvl else ", %+.1f dB after placement" %
                lvl["after_space_db"])
        return v, trunc

    def _allocate(self, v, may_wait):
        """Voice allocation.  Priority fg > sec > bg: a new answer takes a
        free voice, else steals (fades out over 0.25 s) the oldest background
        texture, then the oldest secondary voice; a secondary voice may only
        steal a background texture.  Without polyphony, answers wait for the
        previous answer (the v0.2/v0.3 behaviour).  Returns True if added."""
        pc = self.pcfg
        while not self.stop_ev.is_set():
            act = self.mixer.active()
            if not pc["polyphony"]:
                if not [x for x in act if x.role == "fg"]:
                    break
            elif len(act) < pc["max_voices"]:
                break
            else:
                order = ("bg", "sec") if v.role == "fg" else (("bg",) if v.role == "sec" else ())
                victim = None
                for role in order:
                    cands = [x for x in act if x.role == role]
                    if cands:
                        victim = min(cands, key=lambda x: x.t_created)
                        break
                if victim is not None:
                    victim.fade_out(KILL_FADE_S)
                    self.c["voices_stolen"] += 1
                    self.log("voice %d (%s, %s) faded out to make room for %s" %
                             (victim.id, ROLE_NAMES[victim.role], victim.name, v.name))
                    break
            if not may_wait:
                return False
            time.sleep(0.05)
        if self.stop_ev.is_set():
            return False
        self.mixer.add(v)
        return True

    def _allocate_echo_group(self, v):
        """One primary plus staggered copies, sharing its immutable PCM.

        Wait for one free slot, not for a whole group. Existing voices are
        never cut, and additional copies are admitted only within the limit.
        Publish the group together so their onset offsets are sample exact.
        """
        pc = self.pcfg
        limit = pc["max_voices"] if pc["polyphony"] else 1
        while not self.stop_ev.is_set():
            free = limit - len(self.mixer.active())
            if free > 0:
                break
            time.sleep(0.05)
        if self.stop_ev.is_set():
            return False
        requested = min(limit, max(1, self.a.echoes_per_phrase)) if pc["polyphony"] else 1
        count = min(requested, free)
        group = [v]
        # All copies overlap the first copy, even for short phrases.
        step = 0
        if count > 1:
            step = max(1, min(round(self.a.echo_spacing * self.sr),
                              int(0.8 * v.n / (count - 1))))
            for i in range(1, count):
                copy = Voice(v.buf, v.role, v.name, v.center, wait=i * step)
                copy.shape = v.shape
                copy.item_id = v.item_id
                group.append(copy)
        self.mixer.add_many(group)
        self.c["echo_voices"] += count
        self.c["echo_extra_skipped"] += requested - count
        self.log("Direct Echo: %d/%d copies, spacing %.3f s" %
                 (count, requested, step / float(self.sr)), True)
        return True

    def _play_loop(self):
        try:
            while not self.stop_ev.is_set():
                job = self.play_q.get(0.2)
                if job is None:
                    continue
                self._check_fault("play")
                age = time.time() - job.t["end"]
                if age > STALE_RESPONSE_S:
                    self._dropped(job, "stale: %.0f s after the phrase ended" % age)
                    continue
                if job.kind == "recall":
                    name = job.action_name
                elif job.kind == "recall_transform" and job.used != "passthrough":
                    name = "%s on %s" % (DISPLAY_NAMES.get(job.used, job.used), job.source_id)
                else:
                    name = DISPLAY_NAMES.get(job.used, job.used)
                v, trunc = self._make_voice(job.answer, job.answer_sr, "fg", name,
                                            corpus=job.source_corpus if job.kind == "recall"
                                            else None)
                if trunc:
                    self.log("job %s answer %s (Max_response_s %.1f s + %.1f s grace, cut at "
                             "a quiet point, faded)" % (job.tag, v.shape if v is not None else
                                                        "trimmed", self.a.max_response,
                                                        TAIL_GRACE_S), True)
                out_s = v.n / float(self.sr) if v is not None else 0.0
                if v is not None:
                    v.item_id = job.source_id or job.phrase_id or None
                # keep the latest answers as material for the background layer
                if job.answer is not None and self.a.force != "passthrough" and \
                        not (job.no_store and job.kind == "transform"):
                    m = job.answer.mean(axis=1) if job.answer.ndim == 2 else job.answer
                    self.recent_answers.append((m[:int(15 * job.answer_sr)].astype(self.np.float32),
                                                job.answer_sr, "answer %s" % job.tag))
                played = False
                if self.a.play and v is not None:
                    played = (self._allocate_echo_group(v) if self.a.force == "passthrough"
                              else self._allocate(v, may_wait=True))
                job.t["play_start"] = time.time()
                if played:
                    self.log("job %s: voice %d '%s' at %+.2f, %s" %
                             (job.tag, v.id, name, v.center, v.shape), True)
                    sec = job.secondary
                    if sec is not None:
                        sv, _ = self._make_voice(sec["audio"], sec["sr"], "sec", sec["name"],
                                                 wait_s=sec["delay"], gain_db=sec["gain_db"],
                                                 corpus=sec.get("corpus"))
                        if sv is not None:
                            sv.item_id = sec.get("item_id")
                        if sv is not None and self._allocate(sv, may_wait=False):
                            self.c["voices_secondary"] += 1
                            self.log("job %s: secondary voice %d '%s' at %+.2f enters after "
                                     "%.2f s, %s / %s" % (job.tag, sv.id, sv.name, sv.center,
                                                          sec["delay"], sec.get("shape", "whole"),
                                                          sv.shape), True)
                        elif sv is not None:
                            self.log("job %s: no free voice for the secondary layer - skipped" %
                                     job.tag)
                elif self.stop_ev.is_set():
                    self.log("job %s interrupted by stop" % job.tag, True)
                self.t_activity = time.time()
                delay = job.t["play_start"] - job.t["end"]
                self.delays.append(delay)
                self.c["done"] += 1
                self.c["kind_" + job.kind] += 1
                self.summary.append("%s  %-34s in %5.2f s -> out %5.2f s   delay %5.2f s%s" % (
                    job.tag, name, len(job.audio) / job.sr, out_s, delay,
                    "" if v is None else "   pan %+.2f" % v.center))
                tt = job.t

                def rel(k):
                    return ("%.3f" % (tt[k] - tt["end"])) if k in tt else "-"
                self.log("job %s TIMING rel. to phrase end: onset %s | analysed %s | render %s..%s"
                         " | play start %s  (phrase end -> answer %.3f s)" %
                         (job.tag, rel("onset"), rel("analysed"), rel("render_start"),
                          rel("render_end"), rel("play_start"), delay))
                self._cleanup_job(job)
                job.answer = job.recall_item = job.secondary = None
        except Exception as ex:                              # noqa: BLE001
            import traceback
            self.fatal = "playback worker failed: %s" % ex
            self.log(self.fatal + " | " + traceback.format_exc().replace("\n", " | "), True)
            self.stop_ev.set()

    # ---------------- AMBIENT thread (v0.4.0) ----------------
    def _bg_material(self):
        """Candidate material for the background: stored sounds of the
        enabled corpora (sustained ones preferred) and the latest answers.
        Reads a SNAPSHOT of the corpus lists (the brain thread owns them);
        an item evicted meanwhile is simply skipped."""
        np = self.np
        out = []
        mem = self.memory
        if self.mcfg["enabled"]:
            w = mem.corpus_weights(0.5)
            for corp in ("B", "A", "C"):
                if w[corp] <= 0:
                    continue
                for it in list(mem.items[corp]):
                    if it.id in self.bg_recent or it.duration < 1.5 or it.F is None:
                        continue
                    sustained = it.F.get("perc_char", 0.5) < 0.45
                    out.append((it.id, it, w[corp] * (1.6 if sustained else 0.6)))
        for m, sr, label in list(self.recent_answers):
            if label not in self.bg_recent and len(m) >= int(1.5 * sr):
                out.append((label, (m, sr), 20.0))
        return out

    def _new_texture(self):
        np = self.np
        rng = self.prng
        cands = self._bg_material()
        if not cands:
            return None
        picks = []
        for _ in range(min(2, len(cands))):
            tot = sum(c[2] for c in cands)
            x = rng.random() * tot
            for c in cands:
                x -= c[2]
                if x <= 0:
                    picks.append(c)
                    cands = [d for d in cands if d is not c]
                    break
        sources = []
        for label, obj, _ in picks:
            if isinstance(obj, tuple):
                sources.append(obj)
            else:
                a = obj.audio
                if a is None:
                    try:
                        a = obj.get_audio() if obj.src else None
                    except Exception:                        # noqa: BLE001
                        a = None
                if a is None:
                    continue
                sources.append((a.mean(axis=1) if a.ndim == 2 else a, obj.sr))
            self.bg_recent.append(label)
        if not sources:
            return None
        secs = rng.uniform(20.0, 32.0)
        tex = build_texture(sources, self.sr, secs, self.pcfg["width"],
                            max(0.3, self.pcfg["movement"]), rng)
        if tex is None:
            return None
        from_c = any(not isinstance(p[1], tuple) and p[1].corpus == "C" for p in picks)
        off = self._level_offset("C" if from_c else None)
        if self.pcfg["level_match"]:
            tex, _ = level_match(tex, self.pcfg["bg_db"] + off, max_boost_db=18.0, peak_ceiling=0.5,
                                 sr=self.sr)
        elif off:
            tex = (tex * 10 ** (off / 20.0)).astype(self.np.float32)
        name = "texture from " + " + ".join(p[0] for p in picks)
        v = Voice(tex, "bg", name, 0.0, gain=0.0, rate=1.0 / 3.0)
        return v

    def _ambient_loop(self):
        """Keeps the space alive and balanced: a quiet background texture made
        from the performance's own material whenever there is material; it
        recedes (-9 dB) while the performer plays or when two answers sound,
        -4.5 dB under one answer, and comes back over ~1.5 s.  Secondary
        voices dip -4.5 dB while the performer plays.  A new texture starts
        3.5 s before the current one ends (they crossfade)."""
        pc = self.pcfg
        try:
            while not self.stop_ev.is_set():
                time.sleep(0.1)
                self._check_fault("ambient")
                self.mixer.sweep()
                if self.cal in ("pending", "playing") or (self.autocal is not None and
                                                          self.autocal.holding()):
                    continue                   # v0.4.13/14: nothing else during the calibration
                act = self.mixer.active()
                fg = [v for v in act if v.role == "fg"]
                bg = [v for v in act if v.role == "bg"]
                perf = time.time() - self.t_performer < 1.0
                duck = 1.0
                if perf or len(fg) >= 2:
                    duck = 0.35
                elif len(fg) == 1:
                    duck = 0.6
                # the microphone hears the speakers strongly (the leakage
                # warning level): a continuous background would be heard as a
                # performer - it pauses (2 s fade), resumes below -23 dB
                # v0.4.13: with the adaptive gate the background is predicted
                # and subtracted like every other voice - it does not pause
                lk = None if self.gate is not None else self.leak_db
                if lk is not None and lk > -20:
                    self.bg_paused = True
                elif lk is None or lk < -23:
                    self.bg_paused = False
                if self.bg_paused:
                    for v in bg:
                        v.fade_out(2.0)
                    if pc["background"]:
                        self.bg_state = "paused (microphone hears the speakers)"
                    continue
                for v in bg:
                    v.target = duck
                    v.rate = 0.5
                for v in act:
                    if v.role == "sec":
                        v.target = 0.6 if perf else 1.0
                        v.rate = 1.0
                if not (pc["background"] and self.a.play):
                    continue
                since = time.time() - self.t_texture
                # a new texture: crossfade near the end of the current one, or
                # after a taken-over one - but never more than one per 8 s (4 s
                # when there is none at all): no thrashing under dense answers
                need = (not bg and since > 4.0) or \
                    (bg and min(v.remaining_s(self.sr) for v in bg) < 3.5 and since > 8.0)
                if need and len(act) < pc["max_voices"]:
                    v = self._new_texture()
                    if v is None:
                        if not bg:
                            self.bg_state = "waiting for material"
                        continue
                    v.target = duck
                    self.mixer.add(v)
                    self.t_texture = time.time()
                    self.c["textures"] += 1
                    self.log("background: voice %d %s (%.0f s)" %
                             (v.id, v.name, v.n / float(self.sr)), True)
                    bg = bg + [v]
                if bg:
                    self.bg_state = "on" if duck >= 0.99 else "receding"
        except Exception as ex:                              # noqa: BLE001
            import traceback
            self.fatal = "ambient worker failed: %s" % ex
            self.log(self.fatal + " | " + traceback.format_exc().replace("\n", " | "), True)
            self.stop_ev.set()

    # ---------------- status ----------------
    def status_pairs(self, final=False):
        lk = "none" if self.leak_db is None else fnum(self.leak_db, 1)
        mc = self.memory.counts()
        act = self.mixer.active()
        scheduled = sum(v.wait > 0 for v in act) if self.a.force == "passthrough" else 0
        if self.a.force == "passthrough":
            act = [v for v in act if v.wait == 0]
        nfg = [v for v in act if v.role == "fg"]
        nsec = sum(1 for v in act if v.role == "sec")
        nbg = sum(1 for v in act if v.role == "bg")
        playing = " + ".join(v.name for v in nfg)
        return [
            ("state", self.state), ("stage", self.stage), ("mode", "continuous"),
            ("memory", "on" if self.mcfg["enabled"] else "off"),
            ("listening", "on" if (self.state == "running" and not final) else "off"),
            ("phrase", 1 if self.det.state == "PHRASE" else 0),
            ("processing", self.processing), ("playing", playing),
            ("voices", len(act)), ("voices_fg", len(nfg)), ("voices_sec", nsec),
            ("voices_scheduled", scheduled),
            ("voices_bg", nbg), ("max_voices", self.pcfg["max_voices"]),
            ("background", self.bg_state if self.pcfg["background"] else "off"),
            ("bg_gain", fnum(max([v.gain for v in act if v.role == "bg"] or [0.0]), 3)),
            ("polyphony", "on" if self.pcfg["polyphony"] else "off"),
            ("level_offset", "off" if self.follower is None else fnum(self.follower.offset, 1)),
        ] + self._det_pairs() + self._gate_pairs() + [
            ("graph", "off" if self.graph is None else self.graph_file_ver),
            ("pending", len(self.phrase_q) + len(self.render_q) + len(self.play_q)),
            ("pending_render", len(self.render_q)), ("pending_play", len(self.play_q)),
            ("phrases", self.c["phrases"]), ("done", self.c["done"]),
            ("dropped", self.c["dropped"]), ("failed", self.c["failed"]),
            ("leak_discarded", self.c["leak_discarded"]), ("overruns", self.c["overruns"]),
            ("input_status", self.c["input_status"]), ("output_status", self.c["output_status"]),
            ("input_db", fnum(self.input_db, 1)), ("leak_db", lk),
            ("leak_warning", 1 if (self.leak_db is not None and self.leak_db > -20
                                   and self.gate is None) else 0),
            ("mem_live", mc["A"]), ("mem_processed", mc["B"]), ("mem_preloaded", mc["C"]),
            ("mem_audio_min", fnum(self.memory.ram_seconds() / 60.0, 1)),
            ("recall", self.last_recall), ("match", self.last_match),
            ("action", self.last_action),
            ("message", self.message), ("uptime", fnum(time.time() - self.t_start, 1)),
            ("heartbeat", "%.3f" % time.time()),
        ]

    def _det_pairs(self):
        """v0.4.10: what the phrase detector is doing, in its own terms."""
        d = self.det
        if d.floor is None:
            return [("det_state", d.state.lower())]
        on, off = d.thresholds()
        quiet = d.silent_run * d.hop_s if d.state == "PHRASE" else 0.0
        lab, t = self.det_event
        return [("det_state", d.state.lower()), ("floor_db", fnum(d.floor, 1)),
                ("on_db", fnum(on, 1)), ("off_db", fnum(off, 1)),
                ("quiet_s", fnum(quiet, 1)), ("end_silence", fnum(d.end_silence, 1)),
                ("det_event", lab), ("det_event_age", fnum(time.time() - t, 1) if lab else "")]

    def _gate_pairs(self):
        """v0.4.13: feedback protection, for the display."""
        gt = self.gate
        if gt is None:
            return [("gate_mode", self.gate_mode),
                    ("leak_discarded_legacy", self.c["leak_discarded"]), ("autocal", "off")]
        st = "calibration sound" if self.cal == "playing" else gt.state(self.det.state == "PHRASE")
        if self.autocal is not None and self.autocal.holding():
            st = "calibrating (detection held)"
        return [("gate_mode", "adaptive"), ("gate_state", st),
                ("gate_cal", self.cal), ("gate_learned", 1 if gt.learned else 0),
                ("gate_delay_ms", "" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s)),
                ("gate_coupling_db", "" if gt.coupling_db is None else fnum(gt.coupling_db, 1)),
                ("gate_leak_db", fnum(gt.leak_db if gt.playing and gt.learned else -200.0, 1)),
                ("gate_resid_db", fnum(gt.resid_db, 1)),
                ("gate_suppressed", self.c["gate_suppressed"]),
                ("gate_discarded", self.c["gate_discarded"]),
                ("gate_doubletalk", self.c["doubletalk"]),
                ("gate_sync_ms", fnum(self.sync_ms, 0)),
                ("gate_ref_missing", self.c["ref_missing"])] + self._autocal_pairs()

    def _autocal_pairs(self):
        """v0.4.14: the automatic calibration, for the display (the report
        itself is calibration_report.txt, announced by autocal_ver)."""
        ac = self.autocal
        if ac is None:
            return [("autocal", "off")]
        return [("autocal", ac.status), ("autocal_stage", ac.stage),
                ("autocal_left", fnum(ac.left(), 1)),
                ("autocal_age", "" if ac.t_done is None else fnum(time.time() - ac.t_done, 1)),
                ("autocal_ver", ac.ver_written), ("autocal_line", ac.line),
                ("autocal_msg", ac.why)] + [("autocal_" + k, v) for k, v in ac.fields()]

    def _autocal_publish(self):
        """v0.4.14 (main thread): write the calibration report for Praat
        whenever it changed; a locked file is retried with the next update."""
        ac = self.autocal
        if ac is None or ac.ver == ac.ver_written:
            return
        ver = ac.ver
        try:
            write_text_atomic(os.path.join(self.session, AUTOCAL_REPORT_FILE),
                              "\n".join(ac.report) + "\n")
            ac.ver_written = ver
        except OSError:
            pass

    def write_status(self, final=False):
        """v0.3.2: status.txt is replaced atomically.  On Windows the rename
        fails while Praat has the file open (sharing violation); that is
        retried briefly, and if it still fails the update is skipped - the
        next one follows 0.1 s later.  A failure streak is logged once with
        its cause and once when it ends; the count goes to the summary.
        The FINAL status (Praat waits for it) is retried for up to 5 s."""
        path = os.path.join(self.session, "status.txt")
        tries = 250 if final else 5
        err = None
        for _ in range(tries):
            try:
                write_kv_atomic(path, self.status_pairs(final))
                if self.status_fail_streak:
                    self.log("status file writable again after %d failed update(s)" %
                             self.status_fail_streak, True)
                    self.status_fail_streak = 0
                return True
            except OSError as ex:                          # PermissionError = locked
                err = ex
                if not os.path.isdir(self.session):
                    break
                time.sleep(0.02)
        try:
            os.remove(path + ".tmp")                       # never leave a half file
        except OSError:
            pass
        self.c["status_write_failures"] += 1
        if self.status_fail_streak == 0:
            self.log("WARNING: status update failed (%s: %s) - retrying with the next update" %
                     (type(err).__name__, err), True)
        self.status_fail_streak += 1
        return False

    # ---------------- main ----------------
    def run(self):
        sd = self.sd
        a = self.a
        self.write_status()
        if a.force != "passthrough":
            if not self.renderer.find():
                return self.finish("error", self.renderer.error)
            self.log("Praat renderer: %s (version %d, flags %s)" %
                     (self.renderer.exe, self.renderer.version, " ".join(self.renderer.flags)), True)
        else:
            self.log("Direct Echo: headless Praat renderer bypassed", True)
        if self.mcfg["enabled"] and self.mcfg["use_C"] and a.corpus_c not in ("", "none"):
            def progress(msg):
                self.message = msg
                self.write_status()
                if os.path.exists(os.path.join(self.session, "stop.request")):
                    raise KeyboardInterrupt
            try:
                n, notes = index_preloaded(a.corpus_c, self.memory, self.mcfg, progress, self.log)
            except KeyboardInterrupt:
                return self.finish("stopped", "stopped while indexing the preloaded corpus")
            for nt in notes:
                self.log(nt, True)
            self.log("Corpus C indexed: %d sounds (%.1f min of audio in RAM)" %
                     (n, self.memory.ram_seconds() / 60.0), True)
            if self.graph is not None and n:
                self.message = "drawing the memory map of the preloaded corpus"
                self.write_status()
                t0 = time.perf_counter()
                self.graph.link(self.memory.items["C"], pool=self.memory.items["C"])
                self.log("memory map: %d corpus links in %.2f s" % (
                    sum(len(v) for v in self.graph.nb.values()), time.perf_counter() - t0), True)
            self.message = ""
        try:
            in_dev = resolve_device(sd, a.device, "input")
            out_dev = resolve_device(sd, a.output_device, "output")
            info = (sd.query_devices(out_dev) if out_dev is not None
                    else sd.query_devices(kind="output"))
            self.out_ch = 2 if int(info.get("max_output_channels", 2)) >= 2 else 1
            self.in_stream = sd.InputStream(samplerate=self.sr, channels=self.ch, dtype="float32",
                                            blocksize=self.det.hop, device=in_dev,
                                            callback=self._in_cb)
            self.out_stream = sd.OutputStream(samplerate=self.sr, channels=self.out_ch,
                                              dtype="float32", blocksize=self.det.hop,
                                              device=out_dev, callback=self._out_cb)
        except Exception as ex:                              # noqa: BLE001
            return self.finish("error", "cannot open audio devices: %s" % ex)
        threads = [threading.Thread(target=f, name=n, daemon=True) for f, n in (
            (self._detect_loop, "detect"), (self._brain_loop, "brain"),
            (self._render_loop, "render"), (self._play_loop, "play"),
            (self._ambient_loop, "ambient"))]
        reason, state = "", "stopped"
        try:
            self.in_stream.start()
            self.out_stream.start()
        except Exception as ex:                              # noqa: BLE001
            self._close_streams()
            return self.finish("error", "cannot start audio streams: %s" % ex)
        for t in threads:
            t.start()
        self.state, self.stage = "running", "running"
        self._graph_publish()
        self.log("engine running: in %s / out %s (%d ch), %d Hz, pending<=%d, responses<=%d, "
                 "overflow %s, max response %.1f s, leakage guard %s, sonic memory %s (%s, %s), "
                 "seed %d" % (a.device, a.output_device, self.out_ch, self.sr, a.max_pending,
                              a.max_responses, a.overflow, a.max_response,
                              "on" if a.leak_guard else "off",
                              "on" if self.mcfg["enabled"] else "off", a.response_mode,
                              a.sim_mode, self.memory.seed), True)
        self.log("feedback protection: %s%s" % (
            {"off": "off", "legacy": "legacy leakage guard (v0.4.12)",
             "adaptive": "adaptive envelope gate (%d bands, margin %.0f dB)" % (
                 self.gate.B if self.gate else 0, GATE_MARGIN_DB)}[self.gate_mode],
            "" if self.cal == "off" else ", calibration sound at start") + (
            "" if self.autocal is None else ", automatic calibration at start (room noise, "
            "speaker leakage, live instrument; sensitivity %.1f dB before)" % self.autocal.sens_orig),
            True)
        pc = self.pcfg
        self.log("playback: polyphony %s, max voices %d, density %.2f, width %.2f, movement %.2f, "
                 "pan variation %.2f, fades %.0f/%.0f ms, transients %s, level matching %s, "
                 "background %s (%.0f dB)" % (
                     "on" if pc["polyphony"] else "off", pc["max_voices"], pc["density"],
                     pc["width"], pc["movement"], pc["pan_variation"], 1000 * pc["fade_in"],
                     1000 * pc["fade_out"], "kept" if pc["transients"] else "faded",
                     "on" if pc["level_match"] else "off",
                     "on" if pc["background"] else "off", pc["bg_db"]), True)
        self.log("influence memory: depth %d, decay %.2f, trend %.2f, half-life %.0f s" % (
            self.inf_depth, self.inf_decay, self.inf_trend, INFLUENCE_HALF_LIFE_S), True)
        self.log("layers: %s sounds; playback cap %.1f s + %.1f s grace; Corpus B keeps "
                 "whole answers" % (pc["layer_shape"], a.max_response, TAIL_GRACE_S), True)
        self.log("level: follow live input %s, Corpus C balance %+.1f dB" % (
            "off" if self.follower is None else "on (+-%.0f dB)" % self.follower.range,
            pc["corpus_c_db"]), True)
        stop_file = os.path.join(self.session, "stop.request")
        alive_file = os.path.join(self.session, "praat_alive.txt")
        t_last_status = 0.0
        try:
            while True:
                time.sleep(0.05)
                now = time.time()
                if self.fatal:
                    reason, state = self.fatal, "error"
                elif os.path.exists(stop_file):
                    reason = "stopped by the user"
                elif a.heartbeat:
                    try:
                        beat = os.path.getmtime(alive_file)
                    except OSError:
                        beat = self.t_start
                    if now - beat > HEARTBEAT_TIMEOUT_S:
                        reason = "Praat stopped responding (no heartbeat for %.0f s)" % (now - beat)
                if not reason and a.session_minutes > 0 and now - self.t_start > 60 * a.session_minutes:
                    reason = "session length reached (%.0f min)" % a.session_minutes
                if (not reason and a.idle_stop > 0 and now - self.t_activity > a.idle_stop
                        and self.det.state != "PHRASE" and not self.processing
                        and not self.mixer.active("fg") and len(self.phrase_q) + len(self.render_q)
                        + len(self.play_q) == 0):
                    reason = "no phrase for %.0f s" % a.idle_stop
                if not reason:
                    try:
                        if not self.in_stream.active:
                            reason, state = "audio input stream stopped", "error"
                        elif not self.out_stream.active:
                            reason, state = "audio output stream stopped", "error"
                    except Exception:                        # noqa: BLE001
                        pass
                    if not reason and not all(t.is_alive() for t in threads):
                        reason, state = (self.fatal or "a worker thread ended unexpectedly"), "error"
                if reason:
                    break
                if now - t_last_status >= 0.1:
                    self._graph_write(now)
                    self._autocal_publish()
                    self.write_status()
                    t_last_status = now
        except KeyboardInterrupt:
            reason = "interrupted"
        # ---- STOP REQUESTED -> WORKERS STOPPED ----
        self.state, self.stage, self.message = "stopping", "stop_requested", reason
        self.write_status()
        # v0.4.0: fade the whole mix out before anything stops - no click
        self.mixer.fade_all(STOP_FADE_S)
        t_f = time.time()
        while self.mixer.master > 1e-4 and time.time() - t_f < STOP_FADE_S + 0.3:
            try:
                if self.out_stream is None or not self.out_stream.active:
                    break
            except Exception:                                # noqa: BLE001
                break
            time.sleep(0.02)
        time.sleep(0.03)
        self.stop_ev.set()
        for q_ in (self.phrase_q, self.render_q, self.play_q):
            q_.close()
        self.renderer.kill()                             # only our own Praat child
        for t in threads:
            t.join(5)
        alive = [t.name for t in threads if t.is_alive()]
        if alive:
            self.renderer.kill()
            for t in threads:
                t.join(5)
            alive = [t.name for t in threads if t.is_alive()]
        self.stage = "workers_stopped"
        self._close_streams()
        if self.det.state == "PHRASE":
            self.log("phrase in progress at stop was not processed", True)
        for q_, what in ((self.phrase_q, "unanalysed"), (self.render_q, "unrendered"),
                         (self.play_q, "unplayed")):
            for job in q_.drain():
                self.c["dropped"] += 1
                self.log("job %s %s at stop - not played" % (job.tag, what), True)
                self._cleanup_job(job)
        if alive:
            self.log("WARNING: worker(s) still alive after 10 s: %s" % ", ".join(alive), True)
        return self.finish(state, reason)

    def _close_streams(self):
        for name in ("in_stream", "out_stream"):
            s = getattr(self, name, None)
            if s is None:
                continue
            try:
                s.stop()
            except Exception:                                # noqa: BLE001
                pass
            try:
                s.close()
            except Exception:                                # noqa: BLE001
                pass
            setattr(self, name, None)

    def finish(self, state, reason):
        """FILE HANDLES CLOSED -> engine temp deleted.  Everything the engine
        created is removed here; only the small hand-over files the Praat GUI
        still reads remain, and Praat's cleanup removes those and the folder."""
        self.state, self.message = state, reason
        if self.autocal is not None:
            # v0.4.14: stopped during the calibration -> nothing applied
            self.autocal.abort(reason)
            self._autocal_publish()
        self.log("%s: %s" % (state.upper(), reason), True)
        np = self.np
        mc = self.memory.counts()
        lines = ["state=" + state, "reason=" + reason]
        lines.append("phrases=%d answers=%d dropped=%d failed=%d passthrough=%d "
                     "leak_discarded=%d overruns=%d input_status=%d output_status=%d" % (
                         self.c["phrases"], self.c["done"], self.c["dropped"], self.c["failed"],
                         self.c["passthrough"], self.c["leak_discarded"], self.c["overruns"],
                         self.c["input_status"], self.c["output_status"]))
        lines.append("status_write_failures=%d" % self.c["status_write_failures"])
        lines.append("detector gradual_entries=%d steady_background=%d background_releases=%d "
                     "false_triggers=%d final_floor=%s" % (
            self.det.gradual_entries, self.det.steady_learned, self.det.background_releases,
            self.det.false_triggers,
            "none" if self.det.floor is None else fnum(self.det.floor, 1)))
        lines.append("memory live=%d processed=%d preloaded=%d answers transform=%d recall=%d "
                     "recall_transform=%d silent=%d evicted=%d" % (
                         mc["A"], mc["B"], mc["C"], self.c["kind_transform"],
                         self.c["kind_recall"], self.c["kind_recall_transform"],
                         self.c["kind_silence"], self.memory.evicted))
        mx = self.mixer
        fo = self.follower
        lines.append("playback voices_max=%d secondary=%d textures=%d stolen=%d peak=%.3f "
                     "limiter_max_reduction=%.1f dB follow=%s corpus_c=%+.1f dB "
                     "trimmed=%d layer_excerpts=%d peak_after_placement=%d" % (
                         mx.max_active, self.c["voices_secondary"], self.c["textures"],
                         self.c["voices_stolen"], mx.peak_out, mx.max_reduction_db,
                         "off" if fo is None else "%+.1f dB (%d counted, %d excluded)" % (
                             fo.offset, fo.counted, fo.excluded),
                         self.pcfg["corpus_c_db"], self.c["voices_trimmed"],
                         self.c["layers_excerpt"], self.c["voices_peak_trimmed"]))
        if self.a.force == "passthrough":
            lines.append("direct_echo copies=%d extra_skipped=%d" %
                         (self.c["echo_voices"], self.c["echo_extra_skipped"]))
        gt = self.gate
        if gt is None:
            lines.append("gate mode=%s leak_discarded=%d" % (self.gate_mode,
                                                              self.c["leak_discarded"]))
        else:
            lines.append("gate mode=adaptive learned=%d calibration=%s delay_ms=%s coupling_db=%s "
                         "fits=%d suppressed_triggers=%d discarded_phrases=%d "
                         "doubletalk_accepted=%d contaminated=%d heavy=%d not_stored_in_A=%d "
                         "not_stored_in_B=%d" % (
                             1 if gt.learned else 0, self.cal,
                             "none" if gt.d is None else "%.0f" % (1000 * gt.d * gt.hop_s),
                             "none" if gt.coupling_db is None else "%.1f" % gt.coupling_db,
                             gt.fits, self.c["gate_suppressed"], self.c["gate_discarded"],
                             self.c["doubletalk"],
                             self.c["contam_light"] + self.c["contam_contaminated"],
                             self.c["contam_heavy"], self.c["contam_not_stored"],
                             self.c["not_stored_B"]))
            def pl(k):
                v = self.pa_latency.get(k)
                return "n/a" if v is None else "%.0f ms" % v
            lines.append("sync wait mean %.0f ms max %.0f ms, reference missing %d frame(s), "
                         "discontinuities in %d out %d (%d frame(s) unknown), floor "
                         "restored %d, PortAudio latency in %s out %s" % (
                             self.sync_ms, self.sync_max_ms, self.c["ref_missing"],
                             self.c["input_gaps"], self.out_ring_r.gap_count, self.c["ref_unknown"],
                             self.det.floor_restores, pl("in"), pl("out")))
        ac = self.autocal
        if ac is not None:
            lines.append("autocal status=%s %s" % (ac.status, " ".join(
                "%s=%s" % (k, v if v != "" else "none") for k, v in ac.fields())))
            lines.append("calibration " + ac.line)
        if self.log_fh and os.path.dirname(os.path.abspath(self.log_fh.name)) != \
                os.path.abspath(self.session):
            lines.append("log_kept=" + os.path.abspath(self.log_fh.name))
        if self.delays:
            d = np.array(self.delays)
            lines.append("delay phrase end -> answer: mean %.2f s, min %.2f s, max %.2f s" %
                         (d.mean(), d.min(), d.max()))
        if self.leak_db is not None:
            lines.append("leakage estimate %.1f dB" % self.leak_db)
        lines += ["answer " + s for s in self.summary]
        lines += ["event " + e.strip() for e in self.events]
        if state == "error":                 # engine_stderr.txt is deleted below
            try:
                with open(os.path.join(self.session, "engine_stderr.txt"), encoding="utf-8",
                          errors="replace") as fh:
                    lines += ["stderr " + l for l in fh.read().strip().splitlines()[-6:]]
            except OSError:
                pass
        # release memory and every handle we own
        self.memory.clear()
        if self.log_fh:
            for l in lines:
                if not l.startswith("event "):
                    self.log("SUMMARY " + l)
            try:
                self.log_fh.close()
            except OSError:
                pass
            self.log_fh = None
        try:
            if sys.stderr is not None and getattr(sys.stderr, "name", "").endswith("engine_stderr.txt"):
                f = sys.stderr
                sys.stderr = open(os.devnull, "w")
                f.close()
        except Exception:                                    # noqa: BLE001
            pass
        self.stage = "handles_closed"
        # delete every engine-owned file in the session (bounded retries)
        left = []
        try:
            for n in os.listdir(self.session):
                if n in PRAAT_OWNED:
                    continue
                p = os.path.join(self.session, n)
                ok = False
                for _ in range(20):
                    try:
                        if os.path.isdir(p):
                            ok = not remove_tree(p, 4, 0.05)
                        else:
                            os.remove(p)
                            ok = True
                        break
                    except OSError:
                        time.sleep(0.1)
                if not ok and os.path.exists(p):
                    left.append(n)
        except OSError:
            pass
        lines.insert(2, "engine_files_left=%d%s" % (len(left), (" " + ";".join(left)) if left else ""))
        self.stage = "engine_temp_deleted" if not left else "engine_temp_incomplete"
        try:
            write_text_atomic(os.path.join(self.session, "summary.txt"), "\n".join(lines) + "\n")
        except OSError:
            pass
        self.write_status(final=True)
        return 0 if state != "error" else 1


def _configure_direct_echo(args):
    """Keep user-selected voice count and polyphony; disable all memory and processing."""
    if args.force == "passthrough":
        args.memory = args.use_a = args.use_b = args.use_c = 0
        args.response_mode = "transform"
        args.corpus_c = "none"
        args.background = args.layered = args.follow_input = args.level_match = 0
        args.movement = args.pan_variation = args.density = 0
        args.echoes_per_phrase = max(1, args.echoes_per_phrase)
        if not math.isfinite(args.echo_spacing) or args.echo_spacing <= 0:
            args.echo_spacing = 0.35


def cmd_serve(args):
    global MAX_RESPONSE_S
    _configure_direct_echo(args)
    MAX_RESPONSE_S = float(args.max_response)
    if not os.path.isdir(args.session):
        return 1                      # session already removed by Praat
    try:
        _boot_status(args.session, "starting", "loading numpy / scipy")
        import_dsp()
        _boot_status(args.session, "starting", "loading soundfile / sounddevice")
        import soundfile                                     # noqa: F401
        import sounddevice as sd
        _boot_status(args.session, "starting", "finding a Praat executable for rendering")
        if (not os.path.isdir(args.session) or
                os.path.exists(os.path.join(args.session, "stop.request"))):
            return 1                  # Praat gave up (or stopped) while we were loading
    except Exception as ex:                                  # noqa: BLE001
        write_kv_retry(os.path.join(args.session, "status.txt"),
                        [("state", "error"), ("message", "missing Python package: %s" % ex)])
        return 1
    eng = None
    try:
        eng = Engine(args, sd)
        rc = eng.run()
    except Exception as ex:                                  # noqa: BLE001
        import traceback
        rc = 1
        msg = "engine crashed: %s | %s" % (ex, traceback.format_exc().replace("\n", " | ")[-500:])
        if eng is not None:
            try:
                eng.stop_ev.set()
                eng.renderer.kill()
                eng._close_streams()
                eng.finish("error", msg)
            except Exception:                                # noqa: BLE001
                pass
        try:
            write_kv_retry(os.path.join(args.session, "status.txt"),
                            [("state", "error"), ("message", msg)])
        except OSError:
            pass
    abandoned = eng is not None and eng.message.startswith("Praat stopped responding")
    pending = os.path.exists(os.path.join(args.session, "cleanup.pending"))
    if abandoned or pending:
        # nobody is left to clean up (Praat gone), or Praat's cleanup found
        # this engine still running and deleted NOTHING: the engine is the
        # owner, it is about to exit, so it removes its own session now
        try:
            if sys.stderr is not None and getattr(sys.stderr, "name", "").endswith(".txt"):
                f = sys.stderr
                sys.stderr = open(os.devnull, "w")
                f.close()
        except Exception:                                    # noqa: BLE001
            pass
        time.sleep(0.5)
        if safe_session_dir(args.session):
            remove_tree(args.session)
    return rc


# ============================================================
def build_parser():
    ap = argparse.ArgumentParser(description="AudioTools Call & Response engine")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("probe")
    p.add_argument("--out", required=True)
    p.add_argument("--live", action="store_true")
    p = sub.add_parser("devices")
    p.add_argument("--out", required=True)
    for name in ("listen", "analyze"):
        p = sub.add_parser(name)
        p.add_argument("--session", required=True)
        p.add_argument("--cycle", required=True)
        p.add_argument("--force", default="auto")
        p.add_argument("--max-response", dest="max_response", type=float, default=20.0)
        if name == "analyze":
            p.add_argument("--input", required=True)
        else:
            p.add_argument("--device", default="default")
            p.add_argument("--sr", type=float, default=44100)
            p.add_argument("--channels", type=int, default=1)
            p.add_argument("--sensitivity", type=float, default=9.0)
            p.add_argument("--min-phrase", dest="min_phrase", type=float, default=0.5)
            p.add_argument("--end-silence", dest="end_silence", type=float, default=0.6)
            p.add_argument("--max-phrase", dest="max_phrase", type=float, default=12.0)
            p.add_argument("--preroll", type=float, default=0.25)
            p.add_argument("--timeout", type=float, default=30.0)
    p = sub.add_parser("serve")
    p.add_argument("--session", required=True)
    p.add_argument("--script", required=True, help="AudioTools_CallResponse.praat (render mode)")
    p.add_argument("--praat", default="none", help="Praat executable or its folder")
    p.add_argument("--plugin-root", dest="plugin_root", required=True)
    p.add_argument("--force", default="auto")
    p.add_argument("--device", default="default")
    p.add_argument("--output-device", dest="output_device", default="default")
    p.add_argument("--sr", type=float, default=44100)
    p.add_argument("--channels", type=int, default=1)
    p.add_argument("--sensitivity", type=float, default=9.0)
    p.add_argument("--min-phrase", dest="min_phrase", type=float, default=0.5)
    p.add_argument("--end-silence", dest="end_silence", type=float, default=0.6)
    p.add_argument("--max-phrase", dest="max_phrase", type=float, default=12.0)
    p.add_argument("--preroll", type=float, default=0.25)
    p.add_argument("--max-pending", dest="max_pending", type=int, default=3)
    p.add_argument("--max-responses", dest="max_responses", type=int, default=3)
    p.add_argument("--overflow", default="drop_oldest", choices=["drop_oldest", "drop_newest"])
    p.add_argument("--max-response", dest="max_response", type=float, default=20.0)
    p.add_argument("--session-minutes", dest="session_minutes", type=float, default=60.0)
    p.add_argument("--idle-stop", dest="idle_stop", type=float, default=300.0)
    p.add_argument("--leak-guard", dest="leak_guard", type=int, default=1)
    p.add_argument("--play", type=int, default=1)
    p.add_argument("--heartbeat", type=int, default=1,
                   help="stop when the Praat GUI stops writing praat_alive.txt")
    p.add_argument("--debug-log", dest="debug_log", default="none")
    # ---- v0.3.0 sonic memory ----
    p.add_argument("--memory", type=int, default=1)
    p.add_argument("--response-mode", dest="response_mode", default="hybrid",
                   choices=["transform", "recall", "recall_transform", "hybrid", "corpus_only"])
    p.add_argument("--use-a", dest="use_a", type=int, default=1)
    p.add_argument("--use-b", dest="use_b", type=int, default=1)
    p.add_argument("--use-c", dest="use_c", type=int, default=0)
    p.add_argument("--corpus-c", dest="corpus_c", default="none")
    p.add_argument("--sim-mode", dest="sim_mode", default="hybrid",
                   choices=["hybrid", "timbre", "pitch", "rhythm", "envelope", "contrast"])
    p.add_argument("--min-sim", dest="min_sim", type=float, default=0.45)
    p.add_argument("--w-live", dest="w_live", type=float, default=40.0)
    p.add_argument("--w-processed", dest="w_processed", type=float, default=30.0)
    p.add_argument("--w-preloaded", dest="w_preloaded", type=float, default=30.0)
    p.add_argument("--p-transform", dest="p_transform", type=float, default=40.0)
    p.add_argument("--p-recall", dest="p_recall", type=float, default=30.0)
    p.add_argument("--p-recall-transform", dest="p_recall_transform", type=float, default=30.0)
    p.add_argument("--max-generation", dest="max_generation", type=int, default=2)
    p.add_argument("--max-live", dest="max_live", type=int, default=100)
    p.add_argument("--max-processed", dest="max_processed", type=int, default=100)
    p.add_argument("--max-ram-min", dest="max_ram_min", type=float, default=30.0)
    p.add_argument("--max-item-s", dest="max_item_s", type=float, default=15.0)
    p.add_argument("--candidates", type=int, default=5)
    p.add_argument("--evolving", type=int, default=0)
    p.add_argument("--layered", type=int, default=0)
    p.add_argument("--recent-exclude", dest="recent_exclude", type=int, default=2)
    p.add_argument("--cooldown", type=int, default=4)
    p.add_argument("--same-family", dest="same_family", type=int, default=0)
    p.add_argument("--c-max-items", dest="c_max_items", type=int, default=300)
    p.add_argument("--c-max-files", dest="c_max_files", type=int, default=200)
    p.add_argument("--c-max-per-file", dest="c_max_per_file", type=int, default=20)
    p.add_argument("--c-min-item-s", dest="c_min_item_s", type=float, default=0.5)
    p.add_argument("--seed", type=int, default=0)
    # ---- v0.4.0 polyphonic spatial playback ----
    p.add_argument("--polyphony", type=int, default=1)
    p.add_argument("--max-voices", dest="max_voices", type=int, default=4)
    p.add_argument("--echoes-per-phrase", type=int, default=3)
    p.add_argument("--echo-spacing", type=float, default=0.35)
    p.add_argument("--density", type=float, default=0.5)
    p.add_argument("--stereo-width", dest="stereo_width", type=float, default=1.0)
    p.add_argument("--movement", type=float, default=0.3)
    p.add_argument("--pan-variation", dest="pan_variation", type=float, default=0.5)
    p.add_argument("--fade-in-ms", dest="fade_in_ms", type=float, default=30.0)
    p.add_argument("--fade-out-ms", dest="fade_out_ms", type=float, default=400.0)
    p.add_argument("--preserve-transients", dest="preserve_transients", type=int, default=1)
    p.add_argument("--level-match", dest="level_match", type=int, default=1)
    p.add_argument("--background", type=int, default=1)
    p.add_argument("--background-db", dest="background_db", type=float, default=-33.0)
    # ---- v0.4.1 adaptive level ----
    p.add_argument("--follow-input", dest="follow_input", type=int, default=0)
    p.add_argument("--follow-range", dest="follow_range", type=float, default=9.0)
    p.add_argument("--corpus-c-db", dest="corpus_c_db", type=float, default=0.0)
    # ---- v0.4.5 ----
    p.add_argument("--layer-shape", dest="layer_shape", default="whole",
                   choices=["whole", "excerpt"])
    # ---- v0.4.8 ----
    p.add_argument("--influence-depth", dest="influence_depth", type=int, default=3)
    p.add_argument("--influence-decay", dest="influence_decay", type=float, default=0.5)
    p.add_argument("--trend-weight", dest="trend_weight", type=float, default=0.0)
    # ---- v0.4.13 feedback protection ----
    p.add_argument("--gate-mode", dest="gate_mode", default="auto",
                   choices=["auto", "off", "legacy", "adaptive"],
                   help="auto = adaptive when --leak-guard is 1, else off")
    p.add_argument("--calib-burst", dest="calib_burst", type=int, default=0,
                   help="1 = play the 1.35 s calibration sound at start (adaptive mode)")
    # ---- v0.4.14 automatic calibration ----
    p.add_argument("--auto-calib", dest="auto_calib", type=int, default=0,
                   help="1 = room noise, speaker leakage (includes the calibration sound) and "
                        "5 s of live playing measured before detection starts (adaptive mode)")
    p = sub.add_parser("cleanup")
    p.add_argument("--session", required=True)
    p.add_argument("--wait", type=float, default=15.0)
    p.add_argument("--report", action="store_true",
                   help="print one result line (Praat reads it with runSubprocess$)")
    p = sub.add_parser("cleanup-stale")
    p.add_argument("--base", required=True)
    p.add_argument("--report", action="store_true")
    p = sub.add_parser("self-test")
    p.add_argument("--write-dir", dest="write_dir", default="")
    return ap


def main(argv=None):
    args = build_parser().parse_args(argv)
    if getattr(args, "force", "auto") not in ["auto", "", "passthrough"] + TRANSFORM_IDS:
        args.force = "auto"
    fn = {"probe": cmd_probe, "devices": cmd_devices, "listen": cmd_listen, "serve": cmd_serve,
          "analyze": cmd_analyze, "cleanup": cmd_cleanup,
          "cleanup-stale": cmd_cleanup_stale, "self-test": cmd_self_test}[args.cmd]
    return fn(args)


def read_args_file(path):
    """v0.4.4: engine arguments written by Praat, one per line, closed by
    "#end" (a missing marker = incomplete file).  Lines starting with "#"
    are comments.  Praat writes ASCII / Latin-1, UTF-8 or UTF-16 (non-Latin
    characters, e.g. a Hebrew folder name): detected from the BOM, else
    UTF-8, else Latin-1.  Returns the list of arguments."""
    with open(path, "rb") as fh:
        raw = fh.read()
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        text = raw.decode("utf-16")
    elif raw.startswith(b"\xef\xbb\xbf"):
        text = raw[3:].decode("utf-8")
    else:
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            text = raw.decode("latin-1")
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    if "#end" not in lines:
        raise ValueError("argument file is incomplete (no #end line): %s" % path)
    lines = lines[:lines.index("#end")]
    return [l for l in lines if not l.startswith("#")]


def cmd_launch(rest):
    """v0.2.0: start the continuous engine as a DETACHED process and return
    at once.  Praat calls this with an ordinary (blocking) runSubprocess - the
    same mechanism as v0.1.3 - instead of "asynchronous runSubprocess", whose
    child never ran on a Windows test machine.  The engine gets this Python's
    absolute path, no inherited handles (stdin/stdout/stderr -> DEVNULL, so
    Praat's blocking call can finish) and its own process group."""
    if len(rest) >= 2 and rest[0] == "--args-file":
        try:
            rest = read_args_file(rest[1])
        except (OSError, ValueError) as ex:
            sys.stderr.write("launch: %s\n" % ex)
            sess = os.path.dirname(os.path.abspath(rest[1]))
            if os.path.isdir(sess):
                _boot_status(sess, "error", "cannot read the engine arguments: %s" % ex)
            return 2
    if "--session" not in rest:
        sys.stderr.write("launch: --session is required\n")
        return 2
    sess = rest[rest.index("--session") + 1]
    os.makedirs(sess, exist_ok=True)
    argv = [sys.executable, os.path.abspath(__file__), "serve"] + list(rest)
    kw = dict(stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
              stderr=subprocess.DEVNULL, close_fds=True, cwd=sess)
    if sys.platform.startswith("win"):
        # DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP | CREATE_NO_WINDOW
        kw["creationflags"] = 0x00000008 | 0x00000200 | 0x08000000
    else:
        kw["start_new_session"] = True
    try:
        p = subprocess.Popen(argv, **kw)
    except Exception as ex:                                  # noqa: BLE001
        _boot_status(sess, "error", "cannot start the engine process: %s" % ex)
        sys.stderr.write("launch failed: %s\n" % ex)
        return 1
    try:
        write_kv_atomic(os.path.join(sess, "launch.txt"),
                        [("pid", p.pid), ("start", proc_start_token(p.pid)),
                         ("python", sys.executable)])
    except OSError:
        pass
    return 0


def _serve_boot(argv):
    """v0.2.0: the engine runs detached with NO stdout/stderr, so a start-up
    failure would be invisible.  Before
    any import or argument parsing: write status 'starting' and send stderr to
    <session>/engine_stderr.txt.  Returns the session folder or None."""
    if len(argv) < 2 or argv[1] != "serve" or "--session" not in argv:
        return None
    try:
        sess = argv[argv.index("--session") + 1]
        if not os.path.isdir(sess):
            # v0.3.0: Praat has already given up and removed the session -
            # never re-create it (no temporary file may outlive a session)
            sys.exit(0)
        sys.stderr = open(os.path.join(sess, "engine_stderr.txt"), "a",
                          encoding="utf-8", buffering=1)
        if sys.stdout is None:
            sys.stdout = sys.stderr
        _boot_status(sess, "starting", "Python %s started (%s); loading packages" %
                     (sys.version.split()[0], sys.executable))
        return sess
    except Exception:                                        # noqa: BLE001
        return None


def _boot_status(sess, state, message):
    try:
        write_kv_retry(os.path.join(sess, "status.txt"),
                        [("state", state), ("message", message),
                         ("uptime", fnum(time.perf_counter() - T_PROCESS_START, 1))])
    except Exception:                                        # noqa: BLE001
        pass


if __name__ == "__main__":
    # --self-test is accepted as an alias of the self-test command
    if len(sys.argv) > 1 and sys.argv[1] == "--self-test":
        sys.argv[1] = "self-test"
    if len(sys.argv) > 1 and sys.argv[1] == "launch":
        sys.exit(cmd_launch(sys.argv[2:]))
    _sess = _serve_boot(sys.argv)
    if _sess is None:
        sys.exit(main())
    try:
        _rc = main()
    except SystemExit as _ex:                                # e.g. an argument error
        if _ex.code not in (0, None):
            _boot_status(_sess, "error", "engine exited during start-up (code %s) - see "
                         "engine_stderr.txt: %s" % (_ex.code, " | ".join(
                             open(os.path.join(_sess, "engine_stderr.txt"),
                                  encoding="utf-8", errors="replace").read()
                             .strip().splitlines()[-3:])))
        raise
    except BaseException as _ex:                             # noqa: BLE001
        import traceback
        _boot_status(_sess, "error", "engine crashed: %s | %s" % (
            _ex, traceback.format_exc().replace("\n", " | ")[-600:]))
        raise
    sys.exit(_rc)
