# Measurement and Decision Record

## Purpose and Conventions

This file is the single consolidated record of the evidence behind iLyrics. It keeps only durable conclusions: measured
facts, key constants, decisions and open uncertainties. Earlier per-experiment reports, the planning study and the
superseded data sets were removed in favor of this record and remain available in Git history. Each statement carries
one evidence class: measured (taken from a private capture or a controlled run), inferred (derived from measured
values), synthetic (an original fixture or a project-chosen constant) or unknown (not established).

Recordings are named by generic identifiers such as `en-sample-1`; the files behind them stay in the ignored
`reference-private/` directory and are never published. Numbers that were fitted on development captures are
development estimates, not qualification results, unless a section says otherwise.

## Architecture Decisions

The deterministic architecture is retained: a platform-independent domain and timeline core, and a macOS backend built
on Core Text, Core Graphics, Core Image and AVFoundation. The renderer evaluates explicit rational timestamps into
immutable presentation snapshots, so any frame can be reproduced without prior frames. Physical references exposed
large differences from the first synthetic spike (type size and weight, wrapping, alignment, focus timing and
background variation), but none that conflicts with deterministic reconstruction. Metal was not needed by any
measurement and is justified only by a demonstrated bottleneck.

Fidelity is defined against a named device profile, never as pixel identity across devices, system versions and fonts.
Public Apple documentation establishes the behavior of synchronized lyrics but no numerical typography, motion or
material parameters (documented fact), so every numerical parameter below comes from captures. Text is shaped as whole
paragraphs before any timed fill is applied, because splitting words into separately laid-out items changes kerning,
ligatures and wrapping. Output is a single explicit transform from device points to video pixels.

## Reference Device and Capture Conditions

The empirical reference is an iPhone 16 reported to run iOS 27.0.1 (reported), with Default Display Zoom, text size 4
of 7, Bold Text, Reduce Motion, Reduce Transparency and Increase Contrast off, Light appearance, and English system
and Music languages. Its exact build is unknown. Later gap and interlude measurements come from recordings that report
iOS 27.2.1, also with an unknown build. Native screenshots are 1179 x 2556 pixels and recordings are 1180 x 2556
pixels. An iPhone 16 Pro canvas, any iPhone 18 Pro geometry and externally researched build metadata are not measured
geometry.

Videos are rendered on a 1440 x 2560 logical canvas scaled uniformly by 0.75 to 1080 x 1920 (a maintainer-approved
adaptation, synthetic). Typography wrapping measured on the native geometry does not transfer to this wider layout.
Instagram Reels crops 51 px from each side of a 1080 x 1920 video on a 1179 x 2556 display (measured on one
screenshot), which `--safe-area reels` accounts for. Recording clocks must be checked: one capture clock was 0.6 s
off, which changed the apparent focus lead from 0.30 s to 0.90 s (measured).

## Typography and Layout

A public system-font Core Text model reproduces ordinary Latin ink geometry. Size 104.25 native pixels was selected for
Latin in every case-exclusion and extraction-sensitivity variant, and size 103.25 for Japanese; both predicted held-out
states without screenshot-specific adjustment (measured, fitted). Japanese ink-width errors were 0 and +1 native pixel
on the held-out states. Common-origin vertical residuals remain larger for Latin than for Japanese.

Paragraph spacing between consecutive single-line paragraphs is about 200 px on the native screen; the renderer uses
75 px between paragraphs (measured on one development capture, replacing a provisional 110 px). Background vocals use
0.652 of the lead size, inferred from the ink-width ratio of one phrase seen both as a lead and as a background line,
with a baseline 138 internal px below the lead; they are not blurred and are lit by their own fill (observed on one
recording). iLyrics shows them as a secondary line that fills across its lead line's interval (inferred
approximation). Songwriter credits behave as the lowest line of the list; their first baseline sits 163 px below the
last background-vocal baseline (observed visually on one recording, not measured numerically), and their focused
opacity of 0.32 is synthetic, scaled from an already synthetic opacity profile. Native automatic wrapping is not
reproduced exactly: 70 of 83 focused paragraphs wrapped identically in the held-out comparison, and 116 of 129 lines
matched ink width within 6 px.

## Motion and Timing

Native focus moves about 0.90 s before the estimated onset of a line, and lower lines follow with a distance-dependent
delay (measured on one capture after clock correction). Word fill has a soft edge, a small lift for every sung word and
extra scale, lift and glow for sustained words (measured). On six native captures, one per Latin language and about
1,300 words, frame analysis of ink width and glow showed emphasis on short words of at most 7 letters held about 1.2 s
or longer, in final and mid-line positions alike (about 27 of 37 such words). No word under about 1.1 s was emphasized,
and strength did not grow with duration. Words of 8 or more letters held 1.5 to 2.3 s showed 0 clear cases among more
than 40 (measured). Native lyrics are timed per syllable, so the rule is presumably a long single syllable; iLyrics
times words, so it applies a 7-letter cap, counting letters only, as a proxy (inferred; bins of 3 to 5 words at the
edge), and a duration of 1.3 s, which the maintainer chose after reviewing renders of aligned words as a middle ground
between the fitted 1.2 s and the earlier 1.5 s (synthetic). Emphasis scales in place without reflow, and a line-level
span is never emphasized. Native timing is annotated, whereas aligned durations vary between repetitions of one sung
phrase, so iLyrics emphasizes repeated occurrences of a phrase consistently: occurrences of the same word with the same
up to two preceding words of the line form a group, and once one occurrence qualifies, every occurrence at least 0.2
times as long as the longest one becomes a candidate (project decision; the ratio of 0.2 is synthetic, and aligned
repeats of one lyric varied from 0.34 to 1.30 s in one real recording). A held word also carries a short connected tail:
spans that follow it to the end of the line without a gap of 0.15 s or more, with at most 7 letters and at most 0.65 s
(half the emphasis duration) in total, count toward its duration when the group qualifies, but a tail word is never
emphasized (project decision, synthetic). iLyrics fills lines with unreliable word timing steadily instead (project
decision, synthetic). Word motion was refitted on native captures, where capture pixels equal layout pixels and one is
1/3 pt. Every sung word rises by L(t) = A(1 - (1 + x)e^-x) with x = (t - t0)/tau, A = 6.03 px (2.01 pt), tau = 0.25 s
and t0 = onset + 0.007 s, and it stays raised after the word ends (measured). The earlier lift of 3.5 px with a time
constant of 0.17 s was fitted to 1,783 fill events of V17 (iPhone 16, reported iOS 27.0.1); a direct measurement of 20
words (held-out RMSE 0.22 px) replaces it. A sustained word does not move as one body. Each letter k of n rises as a
wave: its time is T_k = onset + 0.083 s + 0.208 d + k(0.451 d/n + 0.021 s) for a word of duration d, its lift is A CD((u
- u0)/0.206) + 3.96 g((u - u0)/0.482) with u = t - T_k and u0 = -0.057 s, and its scale is 1 + 0.081 g((u +
0.103)/0.611), where CD is the critically damped curve above and g(x) = x e^(1-x) is a unit bump (measured, fitted per
word). The fitted lift peaks at 8.83 px 0.71 s after T_k and settles at 6.03 px; single words peaked near 9.2 px, a
difference left unexplained. The scale is applied uniformly about the ink centre of the letter, although native may
stretch vertically only (unmeasured). The glow is a smooth ramp that starts 0.45 s after onset and rises over 1 s, gated
by the fill of the letter (qualitative). For a word shorter than 1.45 s, the delay and the rise shrink in proportion, so
the glow reaches its peak by the end of the word, as native glows on every emphasized word (observed; the proportional
compression is synthetic). Its 0.3 s release after the word ends is synthetic. Punctuation and symbols take the plain
lift only (measured on Latin text). Japanese and other scripts use the same wave per character, by analogy (inferred,
not measured). At most one word per line is emphasized. Lines with the same normalized words decide alike: the word
index whose candidates have the largest summed duration over all such lines (the later one on a tie) is emphasized where
it is a candidate, and otherwise the longest candidate is, unless a candidate held for 1.3 s or more is longer than the
preferred one and starts after a pause of 0.15 s or more, so that neither a short filler nor a line-final filler sung
connected to the held word, however far the alignment stretched it, displaces the repeated word (project decision,
synthetic). Word fill lagged native by 0.22 s before correction. The title marquee starts about 8.2 s after playback
begins and repeats with a period of 13.45 s for a 942 px scroll (measured on one overflowing title).

The three-dot gap indicator fills left to right and completes 2.22 s before the gap ends, with a sinusoidal group
pulse of +/-11% whose period was 4.0 to 5.1 s and varied by song for an unidentified reason (measured on iOS 27.0.1,
three gaps, held-out RMSE 0.038 to 0.046 in normalized brightness). On iOS 27.2.1 the entry motion into an interlude
was measured over 13 entries; the lines below the dots move far less than the earlier model, with a time constant of
0.060 to 0.066 s, equal to the exit time constant of 0.0625 s that the renderer uses for both directions. The dots are
42 px wide at a 67 px pitch and appear 0.87 s after the previous line leaves focus (measured). Control auto-hide
happens 3.78 s after playback starts, and the lyrics then extend to the bottom edge (measured, within 0.08 s). Latin
transitions remain an approximation with residual peaks of nine to ten native pixels.

Native word fill pauses between words. On five Latin-language native captures (one recording each of German, Spanish,
French, Italian and Portuguese; 900 within-line word gaps), 18% of gaps exceeded 0.15 s and 3% exceeded 0.3 s, and
within a word the wipe was close to uniform, with a median per-character speed coefficient of variation of 0.10
(measured). iLyrics therefore holds the fill front at the previous word end for gaps of at least 0.15 s and keeps it
from entering the next word before that word begins; shorter gaps stay bridged to avoid stutter (the 0.15 s threshold
is synthetic). Japanese and English were not compared against native fill.

The renderer also depends on reconstruction parameters that are fitted or chosen rather than measured directly: line
advances of 125.5 px for Latin and 123 px for Japanese, a focus response time constant of 0.081 s, an inactive relative
opacity of 0.42 chosen within fitted contrast ratios of 0.391 to 0.432, and inactive blur sigmas of 7.5, 10.2 and
12.2 layout px at one, two and three or more paragraphs from focus (experimental, fitted). The artwork background
constants in `ArtworkBackground.swift` are likewise fitted parameters, calibrated with cross-validation folds over the
background captures.

## Background and Appearance

The native Lyrics background is a heavily blurred, moving color field derived from the artwork and darker toward the
bottom. iLyrics reconstructs it from two enlarged, rotating, orbiting artwork layers, a large Gaussian blur, a
saturation and gain transfer, a lift term and vertical darkening, all evaluated from explicit time. Drawing the artwork
itself reproduced the captures better than a color field (measured, fitted).

On December 9, 2026 the maintainer directed a more abstract background, because shapes of the cover remained
recognizable. This replaces the fitted choice of drawing the artwork itself, and it is a synthetic, maintainer-directed
change that was not calibrated against captures. The layers now draw the artwork reduced to a 6 by 6 grid of
area-averaged colors and enlarged smoothly, three layers are mixed with equal weight instead of two, and the Gaussian
blur sigma is 140 px instead of the fitted 100 px. Scale, orbit, rotation, saturation, gain, lift, gradient and the
adaptation to chroma and spread are unchanged, and the fitted appearance statistics above no longer describe the
result. On the Let It Be (2021 Mix) cover, the mean absolute luminance gradient of a 147 by 319 frame fell from 0.37 to
between 0.10 and 0.11 levels per pixel (about 3.5 times lower; it includes a dither floor) at 0, 7 and 20 s, and the
luminance standard deviation fell from between 13.5 and 13.9 levels to between 9.3 and 11.2 levels; mean luminance
stayed within one level. Placeholder artwork still uses its color blobs. The
paused background keeps moving; orbit and rotation refitted with matched durations reproduce the paused statistics
with held-out RMS z of 0.76, 2.16 and 1.45 (measured, fitted). Appearance parameters were fitted on development
captures and adapted to the artwork's spread; they did not generalize cleanly to a second capture set.

Native Music on iOS 27.2.1 draws no measurable dark drop shadow behind lyrics (darkening beside active lines averaged
0.1 level against 2.3 levels for the former synthetic shadow), so none is drawn by default. A blur-and-contrast
transition for inactive Latin lines improved held-out native-to-native diagnostics; native alpha, the exact blur kernel
and cross-script behavior are unknown. A spatially softened progressive appearance for Japanese improved both
reverse-recording holdouts; native compositing behavior is unknown.

## Controls and Symbols

Ten control symbols were reproduced by resolving public SF Symbols at runtime with fitted point sizes, weights,
opacities and ink centers; every rendered ink bound lies within 2 native pixels of the median reference bound (measured
on eight screenshots). Held-out centers of seven plain control symbols differed by at most 0.5 px. Symbols are resolved
only on the rendering Mac and are never stored in the repository, as described in
[the rights assessment](sf-symbols-rights-assessment.md). The top-right More button uses a runtime `ellipsis`
resolved through public AppKit APIs; publishable fixtures use a project-owned icon.

## Alignment Accuracy

Automatic English alignment uses separated vocals, a wav2vec 2.0 CTC model, complete-sequence forced alignment and
vocal-activity rules. Development cross-validation over seventeen human-annotated recordings gave 703 correct
placements among 705 accepted of 777 lines, with a median onset error of 42 ms and a median offset error of 65 ms
(development estimate). Word onsets derived from the forced character spans had a median error of 42 ms, with 92.6%
within 200 ms over 4,365 words; dividing a line by character count gave 175 ms and 53.7% (development estimate). The
locked evaluation on fourteen unseen recordings failed its criteria with the earlier rules: 406 of 637 lines placed
correctly, 231 unresolved and none displaced.

The final public qualification used 80 unseen JamendoLyrics++ recordings. Every pooled criterion was met: 95.9% of
3,005 scored lines had an accepted interval overlapping the manual reference, 0.5% were accepted without overlap and
3.6% were unresolved. Three recordings fell below the 80% per-recording threshold, one because of an unsupported
apostrophe character, so the locked criteria are narrowly not met (measured). Earlier qualifications on 45 and 96
recordings failed because acceptance rules left too many lines unresolved; neighbour acceptance raised development
placement from 87.5% to 93.0% with 1.2% wrong placement.

Japanese alignment with `--language ja` uses a ReazonSpeech wav2vec 2.0 model and accepts every forced alignment. A
speech-trained XLSR fine-tune recognized too little singing. The result was judged usable by the maintainer after
reviewing rendered videos; no quantitative criterion was defined or met. Spanish, French, German, Italian
and Portuguese are aligned by the English model after folding accented letters; their timing has had only the check
below.

A check of this experimental path used one recording per language (`es-sample-1`, `fr-sample-1`, `de-sample-1`,
`it-sample-1`, `pt-sample-1`), with reference lines extracted from native Music on iOS 27 by the extractor with
`--language`. Each figure is a bias-corrected absolute error, in milliseconds, with the median first and the 90th
percentile in parentheses, for line onset and then word onset. Spanish matched 50 of 50 lines, 113 / 111 (605 / 377);
French 42 of 42, 57 / 74 (1214 / 412); German 24 of 24, 72 / 66 (431 / 394); Italian 51 of 51, 54 / 57 (207 / 173);
Portuguese 43 of 43 from a live recording, 80 / 64 (1125 / 419). These are measured on one recording each. A first
pass had given Spanish 138 / 142 (2571 / 4568), French 82 / 120 (6881 / 5646) and German 110 / 51 (374 / 175) on
only 10 German lines. The difference came from the reference: the detection OCR misread Latin diacritics, so
the lyrics derived from it lost them; extraction emitted duplicates of the line before (Spanish 2, French 4, German 3),
which then entered the aligned lyrics; and German lyrics that spelled numerals out did not match reference digits. The
German extraction had not missed lines: the gaps were instrumental passages with no active line, and the song has 24
lines. The alignment lyrics are still derived from the extraction, with German numerals spelled out by hand. Spanish
remains partly extraction-limited: four lines keep onsets out of reading order after re-estimation, and the recording
crossfaded into the next track 27 s before the end. A second recording covering the last 62 s measured the final 19
lines, 11 of them shared with the first, at 165 / 102 (2042 / 2016). Its offset from the elapsed-time label put the
shared onsets a median 319 ms earlier than the first recording did, so only bias-corrected figures are comparable. The
90th percentiles come from three lines the alignment placed 1.7 to 3.4 s off, one of which the extraction also left out
of reading order. That recording has two such lines, neither among the first recording's four, which suggests that the
extraction causes them. The German track in Music lasts about 233 s and the purchased file 228.6 s, so the two may
be different masters (inferred from the remaining-time label). No conclusion about accuracy in these languages
follows from five recordings.

Word ends were the end of the last CTC character span, which cut held vowels and soft final consonants short. On the
five native captures above the signed median end error was -44 ms, 35% of words ended more than 100 ms early, and 31
words were more than 0.3 s short, mostly vowel-final words in Italian and Portuguese (measured). Interior word ends now
extend while the separated-vocal activity stays within 20 dB of the line reference, the threshold of the line offset;
stricter thresholds of 6, 10 and 14 dB reduced pauses further but raised the front error (fitted on these five
captures). With the simulated front, fill advancing while native was paused fell from 99.4% to 83.4% of pause samples,
early-ending words from 35% to 12% and words more than 0.3 s short from 31 to 17. The signed median end error became
+36 ms, mean front error was unchanged (1.000 against 1.001 characters), and word onsets and line acceptance did not
change (measured on the same captures that fitted the threshold). Japanese units were previously always stretched to
the next unit and now follow the same activity rule; this was not compared against native fill.
The last word of a line, and the line offset with it, now also extends while the separated vocals stay within 20 dB of
the line reference, by at most 1 s and until one frame before the next line begins, so that vocalization the lyrics
do not write counts as part of a held final word (project decision; the 1 s bound is synthetic). On the same five
captures the pooled mean front error rose from 1.001 to 1.028 characters with the 1 s bound (1.029 with a 2 s bound),
the 90th percentile of the end error from 460 to 477 ms and the signed median end error from +36 to +43 ms, and the
fill advancing while native was paused stayed at 83.4% (measured). The mean front error is 0.008 characters above the 1.02-character bound used for this study and the end error stays
within the 60 ms growth bound; the extension is kept with its 1 s bound, and its cost is recorded here.

The credit labels of the `--ui-language` option were read from frames of native Music on iOS 27 on one iPhone 16
with the interface language set in turn: French "Écriture :", German "Text von:", Italian "Scritto da:" and
Portuguese "Autoria:" (measured on one device). Spanish "De:" and Portuguese "Autoria:" were identical under both
the Latin American and Spain Spanish interfaces and under both the Brazilian and Portugal Portuguese interfaces,
so the option needs no regional variant codes. The French space before the colon was seen, but its code point was
not verified.

## Alignment Limitations and Rejected Approaches

On a private seven-song corpus, spoken introductions start 0.6 to 1.9 s early, repeated choruses with ad-libs absent
from the lyrics drift several seconds, and short shouted calls are 0.6 to 1.9 s late (measured against a reference with
an estimated, unapplied -0.35 s offset). In repeated sections the global CTC path is likelihood-optimal and still
several seconds wrong; re-placing low-confidence runs with a duration prior cut line starts more than 1000 ms off from
26.2% to 18.7% on three recordings (development heuristic). Attempts to tune placement costs worsened the corpus overall.
In "Let It Be (2021 Mix)", the maintainer observed a line-final "yeah" after a held "be" starting too early, while the
same word in the middle of a line was timed correctly. A band-ratio analysis of the mix placed the vowel onset of
"yeah" within 0.1 s of the aligned start in two of three such lines and about 0.5 s later in the third, with low
confidence because the accompaniment is dense. The cause is not established, and this is a known limitation.

Several approaches were measured and rejected. Text-conditioned passage search, multilingual Whisper anchors (correct
region availability below 90% on every recording), segment-level anchors, separated-vocal Whisper anchors, independent
acoustic coverage diagnostics and realignment between anchors (one section of 225 improved) did not provide reliable
verification. A singing detector was not provisioned because its checkpoint license was not established. Unattended
synchronization is therefore not offered, and timing review remains mandatory.

## Inputs, Models and Distribution

Lyrics acquisition from providers is not part of rendering. The supported inputs are supplied plain text, LRC,
enhanced LRC, TTML and the strict experimental project format. Music cache acquisition was assessed as a no-go: no
matching lyric entries were found in the limited view inspected, and conversion rights are unestablished (unknown).
Backing text without its own interval is shown only while its lead line has focus (a maintainer-directed policy).

Both neural models convert to Core ML with output matching PyTorch and run two to four times faster. The Swift pipeline
reproduced the Python reference exactly on the separated vocals of a five-minute recording (72 of 72 line estimates and
501 of 501 word boundaries), so the comparison covers only the stages after source separation. The locked alignment
model ends words early, with signed median offset errors of -45 to -390 ms by song (measured). The HTDemucs weights
carry no license statement, so only weightless templates are distributed under `share/ilyrics/templates`; the weights
are rebuilt on the user's Mac from the official checkpoint. Performance figures
are in [How It Works](how-it-works.md).

## Visual Qualification

On six held-out captures and screenshots, controls met every threshold (position, auto-hide delay) and the title marquee
met its timing thresholds but not its displacement threshold (6.6 px RMS against 2 px). Mean background color was 6.29
CIEDE2000 against a threshold of 6 and the lightness spread differed by 33% against 20%; a second capture set gave 6.48
and 35%. Focus delay, word fill median and 90% scroll time were within thresholds, while only 64% of word-fill
crossings fell within 0.25 s against a required 90%. Gap indicator timing and inactive-line sharpness (10.54 against
7.40) failed. The visual preset therefore does not meet the approved thresholds (measured).

## Open Uncertainties

The exact iOS build of the reference device is unknown. Native behavior is unmeasured for translations, Sing mode,
landscape layouts, other languages, inactive-line alpha and blur kernel, cross-script inactive appearance, the opening
motion of the gap slot, and the cause of the per-song pulse period. Latin and Japanese typography have not been
compared with the native screen for the wider video layout, and Japanese wrapping is unvalidated.

Alignment quality is unevaluated for anything but the English corpora and one Japanese album; Spanish, French, German,
Italian and Portuguese have been checked on one recording each, Spanish on two, with Spanish still partly
extraction-limited and a possible version mismatch for German. No automatic detector verifies lyric correspondence.
Locked criteria have never been fully met, so every alignment must be reviewed before publication.
