# Contributing

Thank you for helping with iLyrics. This guide describes how to set up the project, what a change must contain and
how releases are made. Please read the [Code of Conduct](CODE_OF_CONDUCT.md) first. The conventions in this guide and
in [AGENTS.md](AGENTS.md) keep the repository consistent; they are deliberately flexible, and a pull request may
propose a better conventional form of any of them.

## Development Setup

iLyrics is built with Swift 6 on macOS 14 or later, using Xcode 16 or the Command Line Tools 16 or later. It has no
package dependencies. The Core ML, AVFoundation and Core Text frameworks exist only on macOS, so the project cannot be
built or tested on other operating systems.

```sh
git clone https://github.com/x96x64/iLyrics.git
cd iLyrics
swift build
.build/debug/ilyrics --help
```

## Tests and Style

```sh
swift test
swift format lint --strict --recursive Sources Tests Package.swift
swift format --in-place --recursive Sources Tests Package.swift
python3 -m unittest discover -s Tests/reference_validation
```

The `.swift-format` file sets the style, and CI fails when `swift format lint --strict` reports anything; the
third command corrects what can be corrected automatically. Lines are at most 120 characters. The public test suite
uses only original synthetic fixtures and needs neither the network nor private recordings. Add or update tests for
every change. Run the whole suite before you open a pull request.

## Commit Messages

Commits follow [Conventional Commits 1.0](https://www.conventionalcommits.org/en/v1.0.0/):
`type(scope): subject`. The types are `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`,
`chore` and `revert`. Write the subject in the imperative mood, in lowercase, without a final period, in at most 72
characters. Mark a breaking change with `!` after the type. Examples:

```text
feat(render): add a safe-area option
fix(align): keep the last line inside the recording
docs: describe the report format
ci: pin the checkout action
feat(cli)!: rename the report option
```

CI checks the messages of every pull request with commitlint. Commit under your own name. Only the maintainer's own
work done with Claude is committed with `Claude <noreply@anthropic.com>` as both the author and the committer, so
that the maintainer never appears in the contributor list; `AGENTS.md` describes that rule and the rules for merging.

## Branches and Pull Requests

1. Create a branch from `main`, for example `feat/safe-area`.
2. Keep each commit to one logical change.
3. Update `docs/commands.md` and the section Unreleased of `CHANGELOG.md` with every change of behavior.
4. Open a pull request against `main`. CI must pass (build, tests, formatting, commitlint and the Attribution check)
   before it is merged.

## Reporting Problems

Open an issue at <https://github.com/x96x64/iLyrics/issues> with the output of `ilyrics --version` and
`ilyrics doctor`, the command you ran and, for an alignment problem, the report written by `--report`. A report can
contain lyric text and the audio file name, so remove what you cannot share, and never attach recordings or lyrics you
are not allowed to share. Report vulnerabilities as described in [SECURITY.md](SECURITY.md), not in an issue.

## Changelog and Release Notes

- The release notes of a version are its `CHANGELOG.md` section, verbatim, followed by a blank line and the line
  `**Full Changelog**: <compare URL>`, taken from the link reference of that version. `python3
  scripts/release_notes.py X.Y.Z` prints them, and the release workflow uses the same script, so the format has one
  source.
- Record every user-visible change in its category (Added, Changed, Deprecated, Removed, Fixed, Security) in concise,
  general language, and for a breaking change say what to do to migrate.
- Once a version is released (tagged), its `CHANGELOG.md` section and its GitHub release notes are never edited again,
  except for whitespace and line-break changes that leave every word unchanged. Put a correction into the notes of a
  later version.

## Documentation

Write documentation in clear, formal English with ASCII quotes, and give titles and headings MLA headline-style title
case, keeping the literal capitalization of commands, options, file names and code identifiers. Every section of the
README, of this guide, of `SECURITY.md` and of the pages in `docs/` has at least three lines of text at desktop width,
which is about 300 characters of prose. Keep records minimal and consolidated: `docs/measurements.md`
states durable conclusions only and is revised in place, superseded records and data are deleted and remain in Git
history, and examples use short public-domain quotations that name their author and work, the lyrics of
"Let It Be" that the maintainer authorized once, or public-domain lyrics, never other song lyrics or titles.

## Releases

Maintainers release as described in [docs/releasing.md](docs/releasing.md). In short: set the version in
`Sources/ilyrics/main.swift`, move the Unreleased entries of the changelog under the new version, commit with
`chore(release): X.Y.Z`, tag `vX.Y.Z` and push the tag. The release workflow tests, builds the wheel, publishes it to
PyPI, which is the only distribution channel, and creates the GitHub Release.

## License

Contributions are accepted under the [Apache License, Version 2.0](https://github.com/x96x64/iLyrics/blob/main/LICENSE)
that covers the project. By opening a pull request, you agree that your contribution is licensed under it.
