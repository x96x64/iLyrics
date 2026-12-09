# iLyrics

iLyrics is a command-line tool that turns a recording and its plain lyrics into a lyrics video reproducing the Lyrics screen of the Music app on iPhone, with the lyrics synchronized to the recording automatically. It is meant for people who have an unprotected recording and its lyrics in a supported language.

[![CI](https://github.com/x96x64/iLyrics/actions/workflows/ci.yml/badge.svg)](https://github.com/x96x64/iLyrics/actions/workflows/ci.yml)
[![PyPI](https://img.shields.io/pypi/v/ilyrics)](https://pypi.org/project/ilyrics/)
[![License](https://img.shields.io/github/license/x96x64/iLyrics)](https://github.com/x96x64/iLyrics/blob/main/LICENSE)

<p align="center">
  <img src="https://raw.githubusercontent.com/x96x64/iLyrics/main/docs/media/demo.gif" width="100%" alt="Three clips side by side: the instrumental-gap indicator and the playback controls during the introduction of Let It Be, the word fill moving through And when the broken-hearted people in the second verse, and the last line Let it be with its emphasized be above the songwriter credit">
</p>

## Overview

A run has two stages. Alignment separates the vocal stem from the recording and aligns the plain lyrics to it by forced alignment, using Core ML models for vocal separation and speech recognition. Rendering draws the frames with Core Text and Core Graphics and writes the video with AVFoundation. Both stages run on your Mac, and recordings, lyrics and videos never leave it; the only network access is the one-time model download. The first run that needs the alignment models installs them automatically. Lyrics that already carry timing skip alignment and are rendered as supplied, and plain lyrics can also be aligned on their own, so that the word-timed result can be inspected and corrected before rendering.

```bash
ilyrics render song.m4a lyrics.txt -o video.mp4
```

> [!IMPORTANT]
> Automatic synchronization supports a limited set of languages, listed under [Requirements](https://github.com/x96x64/iLyrics/blob/main/README.md#requirements), and its timing may need manual correction. Backing choruses (background vocals) remain experimental and unsupported.
>
> The synchronization of some recordings is still placed less reliably than the rest, and the appearance of the video differs from the Music app in known details. The measured results are in [Measurements](https://github.com/x96x64/iLyrics/blob/main/docs/measurements.md#alignment-accuracy). The remaining weaknesses and known differences are listed under [Limitations](https://github.com/x96x64/iLyrics/blob/main/README.md#limitations), and [Requirements](https://github.com/x96x64/iLyrics/blob/main/README.md#requirements) and [Versioning and Changelog](https://github.com/x96x64/iLyrics/blob/main/README.md#versioning-and-changelog) state what is covered. iLyrics is not affiliated with, endorsed by, or sponsored by Apple.

## Features

- Duets: in plain lyrics, a line that begins with `>` belongs to the second singer and is right-aligned, as the Music app shows a duet, while the first singer's lines stay on the left. In TTML, a paragraph with `ttm:agent="v2"` selects the second singer. The syntax is described in [Lyrics Input Formats](https://github.com/x96x64/iLyrics/blob/main/docs/input-formats.md#detailed-rules).
- Automatic synchronization: plain text lyrics are aligned line by line and word by word against a separated vocal stem. Lines without reliable timing are placed rather than aligned, and are reported ([Reviewing an Alignment](https://github.com/x96x64/iLyrics/blob/main/docs/reviewing-alignment.md)).
- Lyrics screen: focus motion, word fill with a lift, emphasis of short sustained words, instrumental-gap indicators, a scrolling title, an artwork-derived background, and controls that hide after playback starts. These visual features are based on reference recordings of the Music app on iPhone running iOS 27, with the limitations stated below. Backing-chorus functionality remains implemented but is experimental, unverified, and unsupported.
- Deterministic output: every frame is a pure function of its timestamp, so any frame can be rendered independently and in parallel. The default CPU inference reproduces the same alignment under the same input, model, and execution conditions. Encoded MP4 byte equality is not required, and raw raster comparisons must account for the operating system and rendering environment; `--fast` opts out of reproducible inference.
- Supplied timing: the supported TTML, LRC, and Enhanced-LRC subsets are rendered without automatic realignment; see [Lyrics Input Formats](https://github.com/x96x64/iLyrics/blob/main/docs/input-formats.md).
- Local and private: recordings, lyrics, and videos never leave your Mac; the only network access is the model download.

## Requirements

- macOS 14 or later on Apple silicon; the prebuilt binary is built for arm64 only.
- Python 3.8 or later with `pipx` or `pip` for the installation, or a Swift 6 toolchain (Xcode 16 or the Command Line Tools 16 or later) to build from source.
- About 600 MB of disk space for the alignment models, and 8 GB of memory or more for complete songs.
- An unprotected recording and lyrics in a supported language, selected with `--language en` (the default), `ja`, or, experimentally, `es`, `fr`, `de`, `it`, or `pt`.

## Installation

iLyrics installs from [PyPI](https://pypi.org/project/ilyrics/), the only distribution channel, as a wheel that contains a prebuilt native binary and the model templates.

Install with `pipx`, which keeps the tool and its environment separate from other Python projects (recommended):

```bash
pipx install ilyrics
```

Or with `pip`, into the Python environment of your choice:

```bash
pip install ilyrics
```

To work on the code, build from a clone of the repository, which needs Swift 6:

```bash
git clone https://github.com/x96x64/iLyrics.git
cd iLyrics
swift build -c release
.build/release/ilyrics --version
```

All three ways provide the same command, `ilyrics`. Update with `pipx upgrade ilyrics` or `pip install --upgrade ilyrics`; `ilyrics doctor` shows the installed version and the update command.

To uninstall, remove the models first, because they are stored outside the package, and then uninstall the package:

```bash
ilyrics models remove
pipx uninstall ilyrics
```

With `pip`, run `pip uninstall ilyrics` instead of the second command.

### Alignment Models

The alignment models install automatically on the first `render` or `align` of plain text. To install them in advance:

```bash
ilyrics models install
```

Installation downloads about 460 MB from the publishers: the [HTDemucs](https://github.com/facebookresearch/demucs) checkpoint from Meta and the [wav2vec 2.0](https://huggingface.co/facebook/wav2vec2-base-960h) weights from Hugging Face. iLyrics verifies each file against a pinned SHA-256 digest, rebuilds the Core ML models on your Mac from weightless templates in this repository, runs a self-test, and deletes the downloads. The installed models occupy about 590 MB in `~/Library/Application Support/iLyrics/Models`. iLyrics does not redistribute either set of weights.

The first alignment of plain lyrics with `--language ja` installs a separate recognition model for that language in the same way: about 1.3 GB of [ReazonSpeech wav2vec 2.0](https://huggingface.co/reazon-research/japanese-wav2vec2-large-rs35kh) weights from Hugging Face, which occupy about 1.2 GB once rebuilt.

```bash
ilyrics models status   # show the cache location and state
ilyrics models remove   # delete the installed models
```

## Quick Start

A first video needs an unprotected recording and a UTF-8 `lyrics.txt` containing the matching lead lyrics in sung order, one line per line, in a supported language selected with `--language`. Replace the example paths below with your files. For a reproducible rendering check without a recording of your own, use the [supplied-timing example](https://github.com/x96x64/iLyrics/blob/main/docs/rendering-example.md); its generated tones do not test automatic synchronization.

```bash
# 1. Check the environment
ilyrics doctor

# 2. Render a video from a recording and plain lyrics
ilyrics render song.m4a lyrics.txt -o video.mp4
```

## Usage Overview

```text
ilyrics render AUDIO LYRICS -o VIDEO.mp4 [options]
ilyrics align  AUDIO LYRICS -o LYRICS.ttml [options]
ilyrics models install | status | remove
ilyrics doctor
```

`render` produces a video. Plain text lyrics (`.txt`) are aligned first; timed lyrics (`.ttml`, `.lrc`) are used as supplied. `align` stops after synchronization and writes word-timed TTML, which you can inspect, correct, and render later. The title, artist, and artwork are read from the audio file's metadata; `--title`, `--artist`, and `--artwork` override them. `--iphone MODEL` matches the frame to the screen size of any iPhone X or later, and `--ui-language` chooses the language of the credit label: it is shown as "Written By:" or in one of the supported languages (`en`, `ja`, `es`, `fr`, `de`, `it`, `pt`). Exit status is 0 on success, 1 on a runtime failure, and 2 on a usage error.

```bash
# Align first, check or correct the timing, then render the corrected file
ilyrics align song.m4a lyrics.txt -o lyrics.ttml
ilyrics render song.m4a lyrics.ttml -o video.mp4
```

The complete option table and the environment variables are in the [command reference](https://github.com/x96x64/iLyrics/blob/main/docs/commands.md). The lyrics syntax, the timed formats and the audio limits are in [Lyrics Input Formats](https://github.com/x96x64/iLyrics/blob/main/docs/input-formats.md). To check an alignment and correct it by hand, read [Reviewing and Correcting an Alignment](https://github.com/x96x64/iLyrics/blob/main/docs/reviewing-alignment.md). The pipeline and its measured performance are described in [How It Works](https://github.com/x96x64/iLyrics/blob/main/docs/how-it-works.md).

## Troubleshooting

`ilyrics doctor` shows the installed version and checks each requirement, with the recovery step for any problem; run it first. If a message or behavior differs from this README, update to the latest release first. The table below lists the messages that come up most often, each with the step that resolves it. For a problem that is not listed, open a bug report with the output of `ilyrics doctor`, as described in Development and Contributing.

| Message | Remedy |
| --- | --- |
| `model templates were not found` | Run iLyrics from the cloned repository or an installed package, or set `ILYRICS_TEMPLATES`. |
| `model download failed` | Check the network connection and run `ilyrics models install` again; verified downloads are reused. |
| `line N of FILE contains "…"` | Write the number or symbol as it is sung, or remove it. For lyrics in another supported language, pass the matching `--language`. |
| `FILE is empty`, `contains no lines to sing` | Add the lyrics, one sung line per line; section labels and `Written by:` lines are not lyrics. |
| `the lyrics cannot be aligned` | Read the specific reason after the message and check the [input limits](https://github.com/x96x64/iLyrics/blob/main/docs/input-formats.md#limits-and-timing-validation). Shorten an overlong line or reduce an oversized input; adding section breaks does not reduce a whole-song limit. |
| `Audio has N channels` | Mix the recording down to stereo. |
| `Protected audio is unsupported` | Use a file you own without DRM; streamed Apple Music downloads cannot be read. |
| `... already exists` | Choose another output or pass `--force`. |
| `... is a folder`, `is also given as` | Name a new output file; iLyrics never writes over a folder or one of its inputs. |
| `the folder for ... does not exist` | Create the folder or correct the output path. |
| `wraps to more than eight rows on screen` | Split the long line into shorter lines, or the paragraph into separate paragraphs. |
| `is shorter than one second`, `is silent` | Use the complete recording with audible vocals. |

## Limitations

- Automatic synchronization supports only the languages listed under [Requirements](https://github.com/x96x64/iLyrics/blob/main/README.md#requirements), and its quality differs by language. With `--language ja`, lines that begin with Latin-script words may start late, line changes may come slightly early or late, and every forced alignment is accepted without the acoustic checks applied with `--language en`, so review the result before publishing. The maintainer judged it usable after reviewing rendered videos, and no quantitative criterion was defined ([report](https://github.com/x96x64/iLyrics/blob/main/docs/measurements.md#alignment-accuracy)). Typography and line wrapping of `--language ja` lyrics have not been compared with the native screen. Spanish, French, German, Italian, and Portuguese lyrics are aligned by the English recognition model after accented letters are folded to the English alphabet, so their timing has not been evaluated and may be less accurate than English; numbers must be written out as words, and an elided word such as "l'amour" fills as one word. Whether native Music fills these languages word by word has not been confirmed.
- Backing choruses, including parenthesized phrases and standalone chorus-only lines written as ordinary lines, are experimental, unverified, and unsupported. Exclude them from `lyrics.txt`; lead-sung refrains, `[Chorus]` labels, and vocable-only lines remain permitted. See [Plain Text](https://github.com/x96x64/iLyrics/blob/main/docs/input-formats.md#plain-text) for observed issues and unchanged compatibility.
- Lines are placed by their overlap with the singing, which is a line-placement measure and not word-timing accuracy; the latest measured results are in [Measurements](https://github.com/x96x64/iLyrics/blob/main/docs/measurements.md#alignment-accuracy). Some lines may stay unresolved and receive fallback timing in the exported video, and a few recordings are placed noticeably less reliably than the rest. Accuracy is lower when several singers sing different words at once and for shouted or heavily processed vocals. Lines without reliable timing are placed rather than aligned and fill steadily rather than word by word; see [Reviewing an Alignment](https://github.com/x96x64/iLyrics/blob/main/docs/reviewing-alignment.md).
- Some alignment errors are known and have no general remedy: spoken introductions can start early, repeated choruses with ad-libs that the lyrics omit can drift by several seconds, short shouted calls can be late, and a filler such as "yeah" sung at the end of a line right after a held word can start early. The amounts are given in the [measurements](https://github.com/x96x64/iLyrics/blob/main/docs/measurements.md#alignment-limitations-and-rejected-approaches); review such passages in the alignment report.
- Rendering targets the iPhone portrait screen at 60 frames per second, at 1080 × 1920 by default. `--iphone MODEL` chooses the screen size of any iPhone X or later (`--canvas iphone` alone writes 1206 × 2622 pixels). The layout was measured on one device and is extended or cropped at the bottom synthetically; the sizes come from Apple's published specifications, and no geometry was measured on the other models.
- The visual target is the Music app on one reference iPhone running iOS 27, in light appearance with the default text size. Most behavior is close to the native screen; the known differences are the background's color and contrast, inactive lines that are brighter than native, the timing of the instrumental-gap indicator, and some wrapped lines; details are in the [visual qualification](https://github.com/x96x64/iLyrics/blob/main/docs/measurements.md#visual-qualification).
- Translations, the Sing mode, and landscape layouts are not rendered.

Backing choruses and vocables: do not include backing choruses in `lyrics.txt`. Backing cues have been observed to disappear late or unevenly, and chorus-only lines may align into non-singing audio. A plain-text invocation prints one nonfatal warning when it recognizes parenthesized backing phrases; see [Backing Choruses and Vocables](https://github.com/x96x64/iLyrics/blob/main/docs/commands.md#backing-choruses-and-vocables). Questions about the Music app, Apple Music subscriptions, protected (DRM) audio, the rights to publish rendered videos and the reproduction of other apps' lyrics screens are outside the project's support.

## SF Symbols and Rights

Control icons are SF Symbols, resolved at render time from the Mac running iLyrics; iLyrics never bundles or redistributes them. Apple's [SF Symbols license](https://developer.apple.com/support/terms/) does not expressly permit their use in exported videos, so you are responsible for how you use and publish the videos you create. The original icon set in this repository is used for tests. See [SF Symbols Rights Assessment](https://github.com/x96x64/iLyrics/blob/main/docs/sf-symbols-rights-assessment.md).

The animation at the top of this README shows the SF Symbols that the command resolved at render time, together with the title, artist, artwork, and excerpts of the lyrics of "Let It Be (2021 Mix)" by The Beatles; the documentation examples, fixtures, and tests use the same lyrics. The maintainer authorized publishing that material as a one-time exception. It does not extend to any other recording, lyrics, or artwork, and it is not a claim of permission from the rights holders; see the [amendment of December 9, 2026](https://github.com/x96x64/iLyrics/blob/main/docs/sf-symbols-rights-assessment.md#amendment-of-december-9-2026-let-it-be-documentation-animation-and-lyrics).

You are likewise responsible for holding the rights to the recordings, lyrics, and artwork you render. iLyrics does not download lyrics or audio.

## Development and Contributing

Issues and pull requests are welcome, and [CONTRIBUTING.md](https://github.com/x96x64/iLyrics/blob/main/CONTRIBUTING.md) describes the setup, the tests, the commit conventions and the release procedure. [AGENTS.md](https://github.com/x96x64/iLyrics/blob/main/AGENTS.md) records the conventions that AI coding agents and people follow when changing the code, including determinism, evidence classification and the rules for private reference material. Please follow the [Code of Conduct](https://github.com/x96x64/iLyrics/blob/main/CODE_OF_CONDUCT.md).

```bash
swift build
swift test
swift format lint --strict --recursive Sources Tests Package.swift
```

The public test suite uses only original synthetic fixtures and needs neither the network nor private recordings. Open a bug report at <https://github.com/x96x64/iLyrics/issues> with the output of `ilyrics --version` and `ilyrics doctor`; reports can contain lyric text, so remove what you cannot share.

## Versioning and Changelog

Releases follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html). From 1.0.0, a change that breaks the command-line options, the lyrics input syntax, or the report formats `ilyrics-alignment-report-1` and `ilyrics-render-report-1` requires a new major version. The rendered appearance is not part of this guarantee; it may change in any release that brings it closer to the native screen. Only the latest release receives fixes, and every change is listed in the [changelog](https://github.com/x96x64/iLyrics/blob/main/CHANGELOG.md).

## Security

Report vulnerabilities privately through a GitHub security advisory, as described in [SECURITY.md](https://github.com/x96x64/iLyrics/blob/main/SECURITY.md), and not in a public issue. The alignment models are downloaded from their publishers and verified by SHA-256 on first use, and release wheels are built by the repository's release workflow from the tagged source on GitHub-hosted macOS runners.

## Acknowledgments

iLyrics was developed with [Claude](https://claude.ai) by Anthropic. It builds on [Demucs](https://github.com/facebookresearch/demucs) by Meta AI Research (MIT License) and [wav2vec 2.0](https://huggingface.co/facebook/wav2vec2-base-960h) by Meta AI (Apache License 2.0). SF Symbols and the system fonts are resolved at runtime through public Apple APIs and are never redistributed; the fixtures, golden images, and test outputs use an original icon set.

## License

iLyrics is licensed under the [Apache License, Version 2.0](https://github.com/x96x64/iLyrics/blob/main/LICENSE). The alignment models are downloaded from their publishers under their own licenses and are not covered by this license. Contributions are accepted under the same Apache License, Version 2.0, as described in [CONTRIBUTING.md](https://github.com/x96x64/iLyrics/blob/main/CONTRIBUTING.md). The [NOTICE](https://github.com/x96x64/iLyrics/blob/main/NOTICE) file names the copyright holder, and the wheel includes it next to the license text.
