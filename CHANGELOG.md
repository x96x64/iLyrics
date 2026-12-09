# Changelog

All notable changes to this project are documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- A `NOTICE` file names the copyright holder ("Copyright 2026 iLyrics contributors"), and the wheel includes it next to the license text.

## [1.8.2] - 2026-12-09

### Changed

- Sustained words are now emphasized from 1.3 s instead of 1.2 s, a value the maintainer chose between the fitted 1.2 s and the earlier 1.5 s after reviewing renders of aligned words; it is synthetic. The connected tail that may extend a held word is limited to half of it, 0.65 s.
- The README lists a known alignment limitation: a filler such as "yeah" sung at the end of a line right after a held word can start early. It was observed in one recording, and its cause is not established.
- The artwork background is more abstract: its layers draw the artwork reduced to a 6 by 6 grid of averaged colors, three layers are mixed instead of two, and the blur is stronger, so no recognizable shape of the cover remains. Mean brightness and rendering cost are unchanged. The values are synthetic, chosen at the maintainer's direction, and not calibrated against iOS 27 captures.

### Fixed

- The elapsed-time label under the progress bar is no longer cut at its left edge; its antialiasing was clipped to the label's rectangle.
- A filler sung connected to a held word at the end of a line, such as "yeah" after "be", no longer takes the emphasis from the repeated word, however long the alignment makes it. A longer filler still wins when it starts after a pause of at least 0.15 s.
- At most one word per line is now emphasized, whatever the source of its emphasis. Lines with the same words emphasize the word at the same position, the one whose candidates have the largest summed duration over all such lines, so a repeated lyric no longer gains or loses emphasis between repetitions. An occurrence of a repeated phrase now becomes a candidate when it lasts at least 0.2 times as long as the longest occurrence, down from 0.5. A short connected word after a held word, such as a filler, still lets the held word qualify but is no longer emphasized itself; it replaces the held word only when it is held 1.3 s by itself and longer than the held word. These rules are synthetic project decisions.

## [1.8.1] - 2026-12-09

### Changed

- Sustained words now emphasize as a per-letter wave, as measured on native iOS 27 captures. Each letter rises, scales and glows in turn from the first to the last, with the timing, lift and scale fitted per word; Japanese and other scripts use the same wave per character by analogy (inferred), and the glow release is synthetic. Every emphasized word reaches the full glow by its end: for a word shorter than 1.45 s, the 0.45 s delay and the 1 s rise of the glow are compressed in proportion (synthetic). Every sung word now uses the measured plain lift of 6.03 px (2.01 pt) with a 0.25 s time constant, which persists after the word, and punctuation and symbols take only that lift. Emphasis added by repetition or by a connected tail is limited to one word per line (a synthetic project decision), while words that qualify directly are unrestricted.
- The README now lists the duet layout among the features and states the known alignment limits without evaluation details, which stay in the measurements. The performance figures in the documentation come from release 1.8.0, and the lyrics examples use public or authorized lyrics. The README animation now shows "Let It Be (2021 Mix)", and the English lyrics of the documentation examples, fixtures, tests and source samples use "Let It Be", as the maintainer authorized on December 9, 2026.

### Fixed

- A phrase sung repeatedly is now emphasized consistently. Occurrences of the same word with the same up to two preceding words in the line are emphasized together once one of them is held 1.2 s, as long as they are at least half as long as the longest one; aligned durations vary between repetitions, whereas native timing is annotated. A held word also carries a short connected tail: the spans after it to the end of the line, within 0.15 s of each other, of at most 7 letters and 0.6 s, count toward its duration and are emphasized with it. The 0.5 ratio and the 0.6 s tail bound are synthetic project decisions.
- The last word of a line now continues through sung vocalization that the lyrics do not write, so a held final word is no longer cut short and its fill and emphasis cover the whole vocalization. The extension follows the same vocal-activity threshold as interior words, lasts at most 1 s (a synthetic bound) and stops before the next line begins. On five native captures the mean front error rose from 1.001 to 1.028 characters and the 90th percentile of the end error from 460 to 477 ms.

## [1.8.0] - 2026-12-08

### Changed

- The security policy names 1.8.x as the supported version.
- Sustained-word emphasis now follows the native rule measured on six iOS 27 captures in Latin languages. Words of at most 7 letters held 1.2 s or longer are emphasized anywhere in a line, where only a final word held 1.5 s was before. Longer words are not emphasized. The 1.2 s threshold and the 7-letter cap (`WordMotion.emphasisMaxLetters`) are fitted on bins of 3 to 5 words at the edge and are a proxy for a long single syllable (inferred).

## [1.7.0] - 2026-12-08

### Fixed

- The word fill now pauses between words as native Music does, instead of advancing through every gap. Gaps of at least 0.15 s (a synthetic threshold) hold the fill at the previous word end, and shorter gaps stay bridged. Measured on five native captures, 18% of within-line word gaps exceeded 0.15 s; on the same captures the fill advancing while native was paused fell from 99.4% to 83.4% of pause samples.
- Held vowels and soft final consonants fill over their full length, so the next word no longer starts early. Word ends extend while the separated vocal stays active, in every language including Japanese, whose units were previously always stretched to the next one. On the five captures, words ending more than 100 ms early fell from 35% to 12% and words more than 0.3 s short from 31 to 17, with word onsets and line acceptance unchanged.

## [1.6.0] - 2026-12-08

### Added

- `ilyrics render --canvas iphone` exports 1206 x 2622 pixels, the screen aspect ratio of the iPhone 18 Pro in Apple's published specification (the size is not measured on that device); the layout is the measured iPhone 16 layout extended at the bottom, a synthetic adaptation, and the option cannot be combined with `--safe-area reels`. The default `--canvas video` is unchanged.
- `ilyrics render --iphone MODEL` chooses the screen size of any iPhone from the X onward (35 model names, listed in `render --help`) and implies `--canvas iphone`, which alone still writes 1206 x 2622 pixels. The sizes are Apple's published specifications, not measurements. The measured layout keeps its width and is extended or cropped at the bottom to the model's aspect ratio, a synthetic adaptation; an odd width is encoded one pixel wider. The option cannot be combined with `--canvas video` or `--safe-area reels`.
- `ilyrics render --ui-language en|ja|es|fr|de|it|pt` selects the default credits label: "Written By:", "作成:", "De:", "Écriture :", "Text von:", "Scritto da:" or "Autoria:". The Spanish, French, German, Italian and Portuguese labels were read from native Music on iOS 27 on one iPhone 16 (Spanish and Portuguese were identical under both regional variants, so no variant codes exist). The French space before the colon is written as U+00A0, which is unverified. `--credits-label` still takes precedence.
- Experimental synchronization of Spanish, French, German, Italian, and Portuguese plain lyrics with `--language es`, `fr`, `de`, `it`, or `pt`. The English recognition model aligns them after accented letters are folded, alignment prints a warning about the experimental status, and digits are rejected because numbers must be written out as they are sung. The timing has been checked on one recording per language, with a second Spanish recording covering the last 62 s, and the check is partly limited by reference extraction for Spanish.

### Changed

- The security policy names 1.6.x as the supported version, and its scope mentions embedded audio metadata and artwork and the temporary files that `ilyrics` writes.

### Fixed

- The README shows the example commands of the Quick Start and of aligning before rendering again; two code blocks had lost their contents and left an unclosed fence.

## [1.5.0] - 2026-12-03

### Added

- `ilyrics render --credits-label TEXT` sets the label before the songwriters (default `Written By:`); native Music shows the label "作成:" on a device set to Japanese, as observed on two native recordings.
- `ilyrics align` and `ilyrics render` print `Warning:` lines for lyric lines that are probably missing, extra, or duplicated (a weakly supported copy of an adjacent, well supported line is reported as `duplicate_line`), with input-file line numbers and m:ss.s times, and `--report` records them in `lyric_warnings`; the heuristic rules gave no warning on seven clean recordings but detect only a minority of seeded errors, and misspellings are not detected.
- Documentation records known alignment limitations that general rules did not fix (spoken introductions, repeated choruses with unlisted ad-libs, short shouted calls, a rejected cost tuning), with errors measured on a private seven-song corpus ([report](docs/reports/alignment-limitations.md)).

### Changed

- The research-script format identifiers, the annotator storage keys, and the temporary directory prefix now use the `ilyrics` prefix; readers still accept the former `ilyric` identifiers, and the annotator migrates saved annotations from the former storage keys.
- Inactive lines are blurred by their distance from the focused line (sigma 7.5, 10.2 and 12.2 layout px at one, two and three or more lines below, 9.5 above, from same-line matching on native recordings), are dimmed by distance (opacity 0.33 one line below the focus to 0.225 four lines below, 0.34 above, matched to the peak contrast of native recordings after the blur was matched), and the interlude indicator follows the 2026-12 remeasurement: it appears 0.87 s after the previous line leaves focus only for silences of 8 s or more, and the list scrolls 198 px.
- The end of an interlude or introduction follows 18 native exits: the indicator grows from its smallest to its largest size, then shrinks and fades out 0.40 s before the next line's first word (the pulse is locked to the exit for any gap length), the list starts to move 0.37 s before that word instead of 0.68 s, and lines below the next one follow later in proportion to their distance instead of moving rigidly with it.
- Japanese plain-lyrics synchronization with `--language ja` and Japanese display are now supported rather than experimental: the maintainer compared the display, including the credits label "作成:", with native recordings and accepted the result. The experimental warning is no longer printed during alignment, and the remaining limitations (lines beginning with English words may start late, line changes may come slightly early or late) stay documented.

### Removed

- The README demonstration image `docs/media/demo.png` was removed at the maintainer's request; the `DocumentationMedia` target remains.

### Fixed

- Songwriter credits are drawn as the lowest list line instead of appearing only once the last paragraph is focused: they scroll in with the lyrics, are dimmed by the opacity rule of a line one position below the last paragraph (focused opacity 0.32 unchanged) and are blurred by the last paragraph's distance from focus, sharp at focus, as seen by visual inspection of one native recording ([report](docs/reports/credits-visibility.md)).
- `ilyrics render` now finds the title, artist, and artwork embedded in FLAC files (Vorbis comments), which AVFoundation does not report as common metadata, instead of drawing the placeholder artwork; formats with common metadata are read as before.
- Japanese and line-timed lyrics now fill with the same moving-edge wipe as Latin lyrics, and inactive Japanese lines are blurred and dimmed like Latin ones instead of being left sharp.
- `ilyrics align` no longer compresses lines before a stretch of singing that the lyrics omit, such as an unlisted rap or ad-lib, and then stretches one line over it; line boundaries may absorb such material at a fixed cost per frame.
- A line that alignment could not place between two aligned lines no longer spans a long instrumental or unlisted passage; it takes at most 2.5 s on the side with more vocal activity, so the interlude indicator appears in the rest of the gap.
- `ilyrics align` no longer lets a repeated chorus or vamp that the recognizer barely hears drift several seconds late or early: runs of low-confidence English lines between firm lines are re-placed with a duration prior, bounded by vocal activity at the song's end, and keep word timing.
- `ilyrics align` no longer leaves the last characters of a line on a later sound more than 1.83 s after the rest of the line: a second alignment pass that discourages resting inside a line repairs such a line when its start moves by at most 0.5 s.

## [1.4.0] - 2026-12-02

### Added

- Contribution, conduct, and security policies, issue and pull request templates, and automated commit-message and dependency checks.

### Changed

- PyPI is the only distribution channel, and the release workflow tests, builds, and publishes the wheel before it creates the GitHub Release.
- The repository is renamed to iLyrics (`x96x64/iLyrics`); the command and the PyPI package remain `ilyrics`.
- The documentation is restructured: the README is the package description, and the reference pages are renamed and reorganized under `docs/`.

### Removed

- Homebrew and npm distribution, including their packaging files and installation handling in `ilyrics doctor`.
- The star history in the README and its automation.

## [1.3.2] - 2026-10-16

### Added

- `align` warns when the output name has no `.ttml` extension; the file still contains TTML.

### Fixed

- `ilyrics help render`, `help align`, `help models`, and `help doctor` show the help of that command, and unknown help targets are usage errors.
- The `models` help lists `--verbose`, and the references describe the signed LRC offset rule.

## [1.3.1] - 2026-10-16

### Changed

- The README shows a star history and uses generic metadata in its render example.

### Fixed

- AirPlay controls render on older macOS versions that lack the current SF Symbol name.
- Model installation, removal, and alignment coordinate through a cache lock, and interrupted installations are recovered before the next one.
- Truncated PNG artwork is rejected, and unusable embedded artwork falls back to the placeholder with a warning.
- Background blur renders correctly on hosted virtual GPUs, and extreme focus lead values no longer overflow.
- Fills end at focus departure or the end of the audio, without reversed or lingering fill.
- Outputs created during processing are not overwritten without `--force`, and downloaded models are replaced only after verification.
- Malformed checkpoint archives are rejected instead of terminating the program.

## [1.3.0] - 2026-10-15

### Added

- Experimental synchronization of Japanese plain lyrics with `--language ja`, using a Japanese recognition model installed on first use.
- Guides to the input formats, alignment review, and a reproducible rendering example.

### Changed

- Japanese alignment accepts complete forced alignments and warns about its experimental status.
- The documentation separates current support from historical plans.

### Fixed

- Focus advances less early for closely spaced lines.
- Lines with only line-level timing fill progressively instead of turning white at once.
- Tall paragraphs scroll as they fill, and fill intervals no longer extend past the next focus transition.

## [1.2.0] - 2026-10-15

### Added

- `render --safe-area reels` keeps the header, lyrics, and controls inside the area that Instagram Reels shows.
- `ilyrics doctor` reports the installed version, its location, and the update command.
- Updating and Uninstalling instructions in the README.

### Changed

- Outputs and reports are validated before any work, errors name files as given, and interrupted commands remove partial output.
- Missing artists show "Unknown Artist", long titles are shortened, and artwork up to 8192 pixels per side is accepted.

### Fixed

- Recordings above 192 kHz, recordings without an artist tag, and some AAC files render without failing.
- `--force` and `--report` no longer overwrite folders, inputs, or the video just written, and `models remove` deletes nothing outside the model cache.
- Numeric lines such as "1, 2, 3, 4" are kept, and the instrumental-gap indicator no longer overlaps the next line.
- Overlong paragraphs and unusable recordings are reported before alignment.

## [1.1.0] - 2026-10-14

### Added

- Stage progress on standard error, with a bar and percentage where the amount of work is known.
- Numbers in plain lyrics are aligned as sung and displayed as written.
- High-resolution audio from 8 to 384 kHz, files up to 2 GiB, and the More button at the top right.
- A warning for parenthesized backing choruses, which are experimental and unsupported.

### Changed

- Videos fill the full 9:16 frame, and lines without reliable timing at the edges of a song move into the nearest vocal activity.
- Errors begin with `Error:` and name the problem; `--quiet` no longer hides warnings.

### Fixed

- The instrumental-gap indicator at the start of a song no longer overlaps the first line, and audio above 96 kHz no longer fails after alignment.

## [1.0.1] - 2026-10-12

### Fixed

- The model templates are found when `ilyrics` is run by name through `PATH`.

## [1.0.0] - 2026-10-12

### Added

- Songwriter credits after the last line, from a `Written by:` line or `--credits`.
- Duets: a line beginning with `>` or a TTML paragraph with `ttm:agent="v2"` is right-aligned as the second singer.
- Plain lyrics with accented Latin letters can be aligned.

### Changed

- Paragraph spacing, background lightness, header artwork corners, and the cover placeholder follow the native screen more closely.

### Fixed

- Plain lyrics may contain up to 256 paragraphs, and paragraphs that wrap to up to eight rendered lines are supported.

## [0.2.0] - 2026-10-12

### Added

- Homebrew, npm, and pip packages of the native binary for Apple silicon.

### Changed

- The project is renamed from iLyric to iLyrics, including the command, the environment variables, and the model cache.
- Alignment accepts lines framed by accepted neighbours, recordings of up to twenty minutes are supported, and reports include each line's forced proposal.

### Fixed

- Apostrophe variants in plain lyrics no longer stop alignment.

## [0.1.0] - 2026-10-11

### Added

- The `render`, `align`, `models`, and `doctor` commands: synchronization of plain lyrics with HTDemucs and wav2vec 2.0 through Core ML, and a 1080 × 1920, 60-frame-per-second Lyrics video.
- Plain, TTML, LRC, and Enhanced-LRC lyrics, stereo audio, high-resolution Apple Lossless input, and placeholder artwork.

[Unreleased]: https://github.com/x96x64/iLyrics/compare/v1.8.2...HEAD
[1.8.2]: https://github.com/x96x64/iLyrics/compare/v1.8.1...v1.8.2
[1.8.1]: https://github.com/x96x64/iLyrics/compare/v1.8.0...v1.8.1
[1.8.0]: https://github.com/x96x64/iLyrics/compare/v1.7.0...v1.8.0
[1.7.0]: https://github.com/x96x64/iLyrics/compare/v1.6.0...v1.7.0
[1.6.0]: https://github.com/x96x64/iLyrics/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/x96x64/iLyrics/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/x96x64/iLyrics/compare/v1.3.2...v1.4.0
[1.3.2]: https://github.com/x96x64/iLyrics/compare/v1.3.1...v1.3.2
[1.3.1]: https://github.com/x96x64/iLyrics/compare/v1.3.0...v1.3.1
[1.3.0]: https://github.com/x96x64/iLyrics/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/x96x64/iLyrics/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/x96x64/iLyrics/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/x96x64/iLyrics/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/x96x64/iLyrics/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/x96x64/iLyrics/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/x96x64/iLyrics/releases/tag/v0.1.0
