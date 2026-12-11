# AGENTS.md

## Project Overview

`ilyrics` is a command-line tool for macOS that aligns lyrics to a recording and renders them as video in the style of native Music on iPhone. The product is named iLyrics, and the command, the repository and the PyPI package are named `ilyrics`. The project was renamed from iLyric on October 12, 2026; data-format identifiers now use the `ilyrics` prefix, and readers keep accepting the former `ilyric` identifiers as legacy aliases. Work in this repository and do not create a nested project directory. The documentation is in `README.md` and `docs/`.

## Setup

```sh
swift build
.build/debug/ilyrics --help
```

The project needs Swift 6 and macOS 14 or later, and it has no package dependencies. Core ML, AVFoundation and Core Text exist only on macOS, so nothing can be built or tested on Linux. Read `docs/measurements.md` before an architectural change; it is the consolidated record of decisions and evidence.

## Build and Test Commands

```sh
swift build -c release
swift test
swift format lint --strict --recursive Sources Tests Package.swift
swift format --in-place --recursive Sources Tests Package.swift
python3 -m unittest discover -s Tests/reference_validation
python3 scripts/release_notes.py X.Y.Z
```

## Code Style

- Follow `.swift-format` (4 spaces, lines of at most 120 characters); `swift format lint --strict` must pass.
- Keep domain and timeline logic independent from macOS backends, and keep changes inside the approved task scope without speculative abstractions.
- Use Core Text, ordinary Apple raster facilities or Core Image first. Add Metal only for a demonstrated requirement or a measured bottleneck.
- Resolve SF Symbols and system fonts only at runtime through public APIs, as recorded in `docs/sf-symbols-rights-assessment.md`. Do not add proprietary Apple Music assets, extracted icons, private frameworks, redistributed font files, commercial media or credentials. The README animation of "Let It Be (2021 Mix)" and the use of the lyrics of "Let It Be" in documentation, source code, tests and fixtures are the only exceptions, granted once by the maintainer and recorded in the amendment of December 9, 2026 in `docs/sf-symbols-rights-assessment.md`; public-domain lyrics may also be used.

## Change Discipline

- Prefer the most conventional, widely used solution for this stack; avoid novel patterns.
- Keep the diff minimal: change only what the task requires; no drive-by refactors, renames, reformatting or rewrapping.
- Match the surrounding code: naming, structure, error handling, comments and idioms of the nearest existing code win over personal preference.
- When choices conflict, pick the option a maintainer of this repo would most likely pick, and state the trade-off briefly.
- In Claude Code, review non-trivial changes with `/simplify` before committing.

## Rendering and Evidence

- The production renderer evaluates explicit rational timestamps into immutable presentation snapshots, so any timestamp can be rendered deterministically. Wall-clock time, previous-frame state, live SwiftUI state and Core Animation presentation state never own the canonical timeline. Define simultaneous event ordering and half-open intervals.
- The visual target is native Music on iPhone running iOS 27. Apple Music on the web, macOS Music, earlier iOS releases and third-party replicas are not references. Never present unmeasured iOS 27 behavior as measured; label synthetic constants and fixtures as synthetic.
- Preserve the evidence classifications and measurements of `docs/measurements.md` and validate architectural claims with working evidence.

## Testing Instructions

- Test rational scheduling, timeline boundaries, event ordering, interrupted motion, random-access determinism and layout. Add or update tests for every change and run the suite before committing.
- Validate decoded media dimensions, cadence, duration, audio timing and representative pixels, and measure memory and performance on an optimized build. Encoded-file byte equality is not required.
- The public suite uses original synthetic fixtures and needs neither the network, a private corpus nor an Apple Music subscription. Reference validation reports unavailable inputs explicitly.

## Private Data and Generated Output

Keep original captures, extracted frames, reference text and audio, crops, overlays and other copyright-bearing material under the ignored `reference-private/` directory, and confirm that Git ignores a path before processing files there. Public profiles may hold sanitized measurements, provenance, uncertainty and fitted parameters only. Keep generated outputs and machine-specific logs out of Git, and record benchmark hardware and toolchain without hostnames, serial numbers, device identifiers or personal paths.

## Commit and Pull Request Guidelines

Commits follow Conventional Commits, enforced by commitlint (`commitlint.config.mjs`), with a specific subject that reads independently of the conversation. Write the subject in the imperative mood, in lowercase, without a final period, in at most 72 characters, and when a change is not trivial, wrap the body at 72 characters and explain why. Keep each commit to one logical change. When one kind of edit is applied across many files at once, still put changes of a different nature in separate commits: removing bold, changing punctuation, rewording text and changing links each go into their own commit. Before committing, review `git diff --staged` and confirm that it holds only one logical change. The maintainer (x96x64) develops with Claude and must never appear in the contributor list in the sidebar of the repository page, which counts committers as well as authors. Every commit the maintainer makes is therefore authored and committed by `Claude <noreply@anthropic.com>`, never names the maintainer in a `Co-authored-by` or `Signed-off-by` trailer, and carries no trailers at all, even when the environment or a tool suggests attribution trailers; this file takes precedence. Commit with the environment variables and check the result:

```sh
GIT_AUTHOR_NAME=Claude GIT_AUTHOR_EMAIL=noreply@anthropic.com \
GIT_COMMITTER_NAME=Claude GIT_COMMITTER_EMAIL=noreply@anthropic.com \
git commit -m "type(scope): subject"
git log --format='%an <%ae> | %cn <%ce>'
```

Other contributors commit under their own names, and these attribution rules do not apply to them. The maintainer merges by rebasing the branch onto `main` and fast-forwarding `main` (`git push origin <branch>:main`), and never merges through GitHub, whether with a button or with the API (`PUT repos/{owner}/{repo}/pulls/{n}/merge`): "Squash and merge" and "Create a merge commit" make the account that merges the author, and "Rebase and merge" makes it the committer, so the maintainer would appear in the contributor list. A pull request is closed after its branch has been fast-forwarded into `main`. The same applies to a Dependabot pull request. Its commits have GitHub as the committer, and fast-forwarding `main` to them without a rebase puts GitHub on `main` as the committer, so first rebase the branch with `GIT_COMMITTER_NAME=Claude GIT_COMMITTER_EMAIL=noreply@anthropic.com git rebase --force-rebase main`, which makes `Claude <noreply@anthropic.com>` the committer and keeps `dependabot[bot]` as the author. No automation may commit as `github-actions[bot]`. Review every staged change, and all history, ignored files and untracked files before publishing.

The `Attribution` workflow runs `scripts/check_commit_identities.sh` on every pull request and on every push to `main`, and fails when a commit names the maintainer as author, committer or co-author, by address or by GitHub account; run the script locally before pushing. If such a commit reaches `main`, rewrite it with the identities above, force-push `main` and every affected tag with a lease, and then switch the default branch to another branch and back to `main` so that GitHub recomputes the cached list. Verify both the sidebar of the repository page and `git log --format='%an <%ae> | %cn <%ce>' origin/main | sort -u`; the contributors API and graph count authors only and can look clean while the sidebar still lists a committer.

## Releases

A release title is exactly `vX.Y.Z`. Its body is the `CHANGELOG.md` section verbatim, followed by `**Full Changelog**: <compare URL>`, and `scripts/release_notes.py` generates it. Tags are annotated, and their tagger is `Claude <noreply@anthropic.com>` (`GIT_COMMITTER_NAME=Claude GIT_COMMITTER_EMAIL=noreply@anthropic.com git tag -a vX.Y.Z -m "vX.Y.Z"`). Once a version is released (tagged), its `CHANGELOG.md` section and its GitHub release notes are never edited again, except for whitespace and line-break changes that leave every word unchanged; put corrections into the notes of a later version. PyPI is the only distribution channel; `docs/releasing.md` describes the procedure and the one-time setup.

## Documentation

Write all documentation, reports, commit messages and completion reports in precise, formal English suitable for an engineering record, with ASCII quotes. Give titles and headings MLA headline-style title case, keeping the literal capitalization of iLyrics, Apple product names, APIs, commands, filenames, options and code identifiers. Every section has at least three lines, about 300 characters of prose. Give every section of `README.md` at least three lines of body text in GitHub's desktop view. Keep records minimal and consolidated: `docs/measurements.md` states durable conclusions only, and later findings revise it in place. Delete superseded records and data; Git history keeps them. Illustrate examples with short public-domain quotations that name their author and work, with the authorized lyrics of "Let It Be", or with public-domain lyrics, and never with other song lyrics or titles. Do not select a software license without a separate explicit decision.

Before committing, pushing or otherwise publishing a change that adds or edits documentation, code comments or commit messages, review the changed text with the humanizer skill and apply its findings. Documentation includes Markdown files such as `README.md`, `CHANGELOG.md` and the files under `docs/`, and the bodies of pull requests and release notes. For a commit message, review the body; the subject keeps the Conventional Commits form that commitlint enforces (`type(scope): subject`, lowercase, imperative, at most 72 characters), and no finding may change that form. Review only the changed prose, comments and commit messages, and leave code, string literals, test data and lyrics data unchanged. Do not apply a finding that would change a fact, a number, a condition or the strength of a claim. When a finding conflicts with another rule in this file, such as ASCII quotes or title-case headings, this file takes precedence. State in the completion report which text the review covered and which findings were not applied, and why.

## Conventions

These conventions are deliberately flexible: change one in a `docs:` commit when a better form is found, and keep `AGENTS.md` and `CONTRIBUTING.md` consistent with each other. The empirical reference device for the next validation gate is an iPhone 16 reported to run iOS 27.0.1; its exact build is Unknown until verified on that device, and externally researched build metadata or the provisional iPhone 16 Pro canvas is not measured geometry.
