# Commands

## Status

Current reference for iLyrics 1.5.0. The command is installed from PyPI, the only distribution channel (see the README), or built from source. `render`, `align`, `models`, and `doctor` are implemented, and the weightless model templates are distributed under `share/ilyrics/templates`. The command design was approved on October 11, 2026. The interface follows established tools such as ripgrep, fd, bat, GitHub CLI, Git, FFmpeg, and yt-dlp: one executable, verb subcommands, positional inputs, `-o` for the output, progress on standard error, and quiet machine-readable results on request.

The October 11 design initially recorded template distribution as pending; completion was documented on October 13. See [Inputs, Models and Distribution](measurements.md#inputs-models-and-distribution) and the [roadmap's Stage 1 completion record](roadmap-to-stable.md#stage-1-experimental-source-release) for that history.

## Synopsis

```
ilyrics render AUDIO LYRICS -o VIDEO.mp4 [options]
ilyrics align  AUDIO LYRICS -o LYRICS.ttml [options]
ilyrics models install | status | remove
ilyrics doctor
ilyrics help [COMMAND]
ilyrics --help | -V, --version
```

- `render` produces a Lyrics video. Untimed lyrics (`.txt`) are aligned automatically first; timed lyrics (`.ttml`, `.lrc`, Enhanced LRC) are used as supplied.
- `align` produces word-timed TTML from untimed lyrics without rendering.
- `models` installs, reports, or removes the alignment models in the user's model cache. `models install --force` reinstalls them even when they are present. `render` and `align` install missing models automatically on first use, after the inputs have been checked.
- `doctor` reports the installed version, the executable's location, how it was installed (`pipx`, `pip`, or a source build) with its update command, and each requirement.
- `doctor` reports the macOS version, available compute units, SF Symbols availability, the model cache, and the toolchain, and states the recovery step for each problem.

Control icons are always SF Symbols, resolved at runtime; there is no icon option. If a symbol cannot be resolved, rendering stops with an error and `doctor` reports the cause. The original icon set remains internal for tests and public media, except for the README animation of "Come Together (2019 Mix)" authorized as a one-time exception by the [amendment of December 7, 2026](sf-symbols-rights-assessment.md#amendment-of-december-7-2026-come-together-documentation-images).

### Help Routing

Bare `ilyrics`, `ilyrics help`, `ilyrics -h`, and `ilyrics --help` show the overall usage. `ilyrics help COMMAND` accepts exactly one of `render`, `align`, `models`, or `doctor`; it produces exactly the corresponding `ilyrics COMMAND --help` output on standard output and exits with status 0. These help requests do not access or download models, run inference, or create outputs. Unknown help targets and extra arguments, including `ilyrics help models install`, produce a usage error on standard error and exit with status 2. There is no nested help syntax. Existing command `-h` and `--help` behavior and `--version` remain unchanged.

### Alignment Output Filenames

`align` always writes TTML, regardless of the output filename. A filename without a `.ttml` extension produces one nonfatal warning on standard error after the existing argument, input-path, output-path, and report-path checks succeed, before alignment work, model acquisition, and output writing. The warning remains visible with `--quiet` and is not suppressed by `--force`. `.ttml` is accepted case-insensitively, including `.TTML`, without this warning. Other filenames remain accepted: no extension is added or replaced, no file is renamed, and exit behavior, generated TTML, reports, source timestamps, and overwrite rules are unchanged. Use `.ttml` when passing the file to `render`, which selects the input format by extension.

### Lyric Error Warnings

`align`, and `render` when it aligns plain lyrics, compare the lyrics with the recording and print `Warning:` lines on standard error for three suspected errors. A missing line is reported as singing at a time range, written as m:ss.s, that no line covers while the recognizer hears at least one word of the lyrics there. A duplicated line is a line whose text equals, or differs by at most 15 percent of its characters from, an adjacent line, where the weaker copy has acoustic support of at most -4.0 and transcript similarity of at most 0.3 while another line of the same run is supported (support of at least -2.5 and similarity of at least 0.6); the weak copies are reported, and a run in which every copy is sung, as in a repeated chorus, gives no warning. An extra line is reported with its line number in the lyrics file and its time range; it is a line whose interval is nearly silent, or an accepted English line whose acoustic support is at most -5.5 and whose transcript similarity is at most 0.15. Warnings never change the exit status, the TTML, or the rendered video, and `--quiet` does not hide them. Background phrases are never reported. Lines that alignment could only place, and lines flagged `repeated_occurrence_requires_review`, are never reported as extra, so a legitimate repeated chorus gives no warning; the duplicate rule alone considers such lines, and only beside an adjacent copy that the recording supports.

The `--report` file lists the same findings in a `lyric_warnings` array. Each entry has `kind` (`missing_line`, `extra_line` or `duplicate_line`), `interval_us` (start and end in microseconds), and, for `extra_line` and `duplicate_line`, `line` (the line number in the lyrics file). The array is empty when nothing is suspected.

All thresholds are heuristic and were tuned on seven private recordings (four English, three Japanese) for no warning on correct lyrics. On seeded corruptions of those lyrics (about 20 English and 15 Japanese variants per type) the detectors found 3 of 20 deleted English lines, 2 of 20 duplicated lines and 3 of 20 inserted foreign lines, and in Japanese 1 of 15 deleted lines. Misspelled words and swapped lines were not detected, and no warning means only that none of these rules fired. Japanese accepts every forced proposal and its recognizer scores do not discriminate, so Japanese lyrics are checked only for silent lines and for uncovered singing of at least 3 s; the extra-line score rule is English only.

## Lyrics Input

See [Lyrics Input Formats](input-formats.md) for current format selection, language support, valid examples, and limits. For JSON field definitions and manual TTML correction, see [Reviewing and Correcting an Alignment](reviewing-alignment.md).

Untimed lyrics are plain UTF-8 text. Blank lines separate paragraphs. Lines consisting only of a bracketed section label, such as `[Chorus]`, are ignored. Parenthesized phrases become background vocals of their line; a line containing only parenthesized phrases attaches them to the preceding line. Paragraphs longer than four lines are split. Lines consisting only of vocables that the alignment cannot time are omitted unless `--keep-ad-libs` is given. Numbers are aligned by their usual sung form and displayed as written: cardinals such as 40 and 1,000, four-digit years such as 1999 and 2005, clock times such as 3:00 and 3:15, ordinals such as 21st, and decades such as '90s; other forms, such as 3.5, are rejected with their line number and character. A line beginning with `Written by:` names the songwriters; it is not aligned and is shown after the last line. A line beginning with `>` belongs to a duet's second singer and is right-aligned; in TTML, `ttm:agent="v2"` on a paragraph has the same effect.

### Backing Choruses and Vocables

Backing-chorus functionality is experimental, unverified, and unsupported. Do not include backing choruses in `lyrics.txt` as parenthesized phrases or standalone chorus-only lines, even when written as ordinary lines. Ordinary lead-sung refrains remain permitted, including repeated refrains written out in order. A `[Chorus]` section label remains permitted and is ignored by parsing.

Two issues have been observed: backing cues sometimes disappear late or unevenly, and predominantly chorus-only lines may align into subsequent non-singing audio. Neither issue is claimed to be fixed or to match verified native iOS 27 behavior. The implementation remains available and reversible. Existing syntax, interpretation, TTML export, rendered output, and report formats are unchanged; this notice restricts support rather than removing syntax or rejecting inputs.

For plain-text alignment in `align` or `render`, existing recognition of parenthesized backing phrases, including parentheses-only lines, produces one nonfatal warning on standard error per invocation. It states that the feature is experimental, unverified, and unsupported and recommends excluding such chorus text. It does not quote lyrics or paths. It appears in every mode, including `--quiet`, which hides only progress and informational output. Section labels, ordinary lead lines, vocables, and timed formats do not trigger it. Chorus-only ordinary lines remain accepted without automatic vocal-role detection. The warning changes no option, exit status, alignment decision, or output.

Vocable-only lines such as "ooh" and "na-na" remain usable. All nine observed vocable-only lines were aligned correctly in the [alignment accuracy record](measurements.md#alignment-accuracy); the sample was small and excluded from the main scored-line denominator. This does not establish broader chorus accuracy. Vocables without supported timing may be omitted; `--keep-ad-libs` retains them without guaranteeing accurate timing.

## Options

| Option | Commands | Meaning | Default |
| --- | --- | --- | --- |
| `-o, --output FILE` | render, align | Output file; never overwritten unless `--force` | Required |
| `--force` | render, align | Replace an existing output | Off |
| `--title TEXT`, `--artist TEXT` | render | Header text, 1 to 80 characters | From the audio file's metadata |
| `--artwork FILE` | render | Artwork image | Embedded artwork, else an original placeholder |
| `--credits-label TEXT` | render | Label before the songwriters; overrides the label of `--ui-language` | `Written By:`, or the label of `--ui-language` |
| `--credits TEXT` | render | Songwriters shown as "Written By:" after the last line | A `Written by:` line in plain lyrics, else none |
| `--background artwork\|static` | render | Background style | `artwork` |
| `--controls auto-hide\|visible` | render | Lower controls | `auto-hide` |
| `--safe-area none\|reels` | render | `reels` insets the header, lyrics, and lower controls by 51 video pixels on each side, the width that Instagram Reels crops on an iPhone with a 1179 × 2556 display ([measurement](measurements.md#reference-device-and-capture-conditions)); the background still fills the frame | `none` |
| `--canvas video\|iphone` | render | `iphone` exports 1206 × 2622 pixels, the screen aspect ratio of the iPhone 18 Pro in Apple's published specification (not measured on that device), with the measured iPhone 16 layout extended at the bottom; it cannot be combined with `--safe-area reels` | `video` (1080 × 1920) |
| `--iphone MODEL` | render | Exports the screen size of an iPhone from the X onward and implies `--canvas iphone`; it cannot be combined with `--canvas video` or `--safe-area reels`. `MODEL` is one of `x`, `xs`, `xs-max`, `xr`, `11`, `11-pro`, `11-pro-max`, `12-mini`, `12`, `12-pro`, `12-pro-max`, `13-mini`, `13`, `13-pro`, `13-pro-max`, `14`, `14-plus`, `14-pro`, `14-pro-max`, `15`, `15-plus`, `15-pro`, `15-pro-max`, `16e`, `16`, `16-plus`, `16-pro`, `16-pro-max`, `17e`, `17`, `air`, `17-pro`, `17-pro-max`, `18-pro`, `18-pro-max`. The pixel sizes are Apple's published specifications, not measurements. The measured 1179-wide layout is scaled to the model's aspect ratio, extended at the bottom for a taller screen and cropped at the bottom (by at most 5 layout pixels) for a shorter one; this adaptation is synthetic. An odd width is encoded one pixel wider (1125 becomes 1126), as the native 1179-wide canvas is encoded 1180 wide | none |
| `--ui-language en\|ja\|es\|fr\|de\|it\|pt` | render | Language of the credits label: "Written By:", "作成:", "Escrito por:", "Écrit par :", "Geschrieben von:", "Scritto da:" or "Escrito por:". Only the English and Japanese labels were observed; the other five are synthetic placeholders pending measurement on iOS 27 | `en` |
| `--no-marquee`, `--no-gaps` | render | Disable the title marquee or the instrumental-gap indicator | Enabled |
| `--keep-ad-libs` | render, align | Keep untimed vocable-only lines | Off |
| `--language en\|es\|fr\|de\|it\|pt\|ja` | render, align | Language of plain lyrics; the first `ja` alignment installs a separate recognition model, and `es`, `fr`, `de`, `it`, and `pt` are experimental and use the English model | `en` |
| `-j, --jobs N` | render | Parallel rendering workers, 1 to 64 | Active processor count |
| `--fast` | render, align | GPU and Neural Engine inference; faster but not reproducible | Off: CPU, reproducible |
| `--report FILE` | render, align | JSON report of estimates, placements, and timings | None |
| `-q, --quiet` / `-v, --verbose` | render, align, models | Only warnings and errors, or additional details | Progress and notes |

Exit status is 0 on success, 1 on a runtime failure, 2 on a usage error, and 128 plus the signal number when the command is interrupted, after any partial output has been removed. Error messages begin with `Error:`, name files as they were given, and state the cause and the recovery step. Outputs and `--report` files are checked before any work: a folder, a path that names one of the inputs, or a missing or unwritable folder is an error, and an existing file is replaced only with `--force`.

## Progress Output

Progress, notes, warnings, and errors go to standard error; standard output carries only help and version text. `render` has four stages and `align` the first three: Reading audio, Separating vocals, Aligning lyrics, and Rendering video. Each stage is one line in the form `==> [2/4] Separating vocals`, followed by a status column of six characters at the right edge: a percentage, a spinner, `done`, or `skip`. Stage names are padded to a common width so that bars and status columns align.

On an interactive terminal, the active line is redrawn in place at most five times per second. A bar fills the columns between the name and the status only where the amount of work is known: completed separation segments, and video frames accepted by the encoder. Other work shows a spinner, including the resampling after separation and the finishing of the video file. The line follows the terminal's width while the command runs and is written with automatic wrapping turned off, so resizing the window lengthens or shortens the bar without adding rows; lines already finished keep the width they had. Narrow terminals omit the bar first and then shorten stage names. `==>` is blue and stage names are bold unless `NO_COLOR` is set. Standard error counts as interactive only when it is a terminal whose `TERM` is set and not `dumb`, and no CI environment variable is present.

In files, pipes, and CI logs, each finished or skipped stage is one plain line, such as `==> [2/4] Separating vocals  done`, without bars, spinners, colour, or carriage returns. Lyrics with supplied timing show stages 2 and 3 as `skip`. A successful command ends with `==> Generated FILE in DURATION`, with the duration in words, such as `5 minutes 9 seconds`.

Notes begin with `Note:`, such as the number of lines without word timing; `--verbose` lists those lines and adds step timings and other details on separate lines. Warnings begin with `Warning:` and errors with `Error:`. `--quiet` hides progress, notes, details, and the final line, but never warnings or errors. Percentages describe the active stage only; there is no overall percentage, because the stages take very different amounts of time.

## Environment

| Variable | Meaning | Default |
| --- | --- | --- |
| `ILYRICS_MODELS` | Model cache directory | `~/Library/Application Support/iLyrics/Models` |
| `ILYRICS_TEMPLATES` | Directory of the weightless model templates | `share/ilyrics/templates` beside the executable's installation prefix |

The cache holds the compiled models (about 590 MB). Installation downloads about 460 MB of publisher files, verifies their pinned SHA-256 digests, rebuilds and self-tests both models, and deletes the downloads. The first alignment of Japanese plain lyrics with `--language ja` adds the Japanese recognition model: about 1.3 GB downloaded and 1.2 GB installed.

### Model-Cache Safeguards

Installation prepares replacement models separately before updating the active cache. Installation and removal reject a competing operation on the same cache; retry after that operation finishes. The `.ilyrics-models.lock` file remains after the operation and does not, by itself, indicate an active lock. Do not delete it to release a lock.

If a process ends during replacement, the next installation or removal recovers the recorded transaction first. Recovery restores an unfinished replacement or retains a completed one. If recovery fails, retain the reported recovery directory for diagnosis. Process-termination recovery does not establish protection against power loss or storage failure. Build-only temporary directories may remain after an abrupt termination.

## Rights

SF Symbols are resolved at runtime from the user's Mac and never bundled, as recorded in [SF Symbols Rights Assessment](sf-symbols-rights-assessment.md). The README states that Apple's terms do not expressly license SF Symbols in exported videos; the command does not repeat this notice on every run. Model weights are downloaded from their publishers and rebuilt locally ([Inputs, Models and Distribution](measurements.md#inputs-models-and-distribution)).
