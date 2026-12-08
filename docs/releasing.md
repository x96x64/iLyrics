# Releasing

This document is for maintainers. A release publishes the package `ilyrics` to PyPI and creates a GitHub Release. PyPI is the only distribution channel. The package is a platform wheel for macOS 14 or later on Apple silicon (`macosx_14_0_arm64`), built by `packaging/package.sh` and `packaging/build_wheel.py`. It contains the ad hoc-signed native binary and the weightless model templates; the alignment models are installed by `ilyrics models install` or on first use, and no package contains model weights.

## One-Time Setup

1. PyPI Trusted Publishing: on pypi.org, open the project (or "Publishing" in the account settings for a new
   project) and add a GitHub publisher with owner `x96x64`, repository `iLyrics`, workflow `release.yml` and
   environment `pypi`.
2. GitHub environment: in the repository settings, create the environment `pypi`. Under "Deployment branches and
   tags", choose "Selected branches and tags" and add a tag rule `v*`; without it, the publishing job of a tag is
   rejected by the environment protection rules. Optionally require a reviewer.

## Procedure

1. Make sure `main` is green in CI and the section Unreleased of `CHANGELOG.md` lists every change.
2. Choose the version `X.Y.Z` following [Semantic Versioning](https://semver.org/).
3. Set the version in `Sources/ilyrics/main.swift` (`CLI.version`) and in the expectation of
   `Tests/LyricsInputTests/CLIHelpTests.swift`.
4. In `CHANGELOG.md`, rename `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`, add an empty `## [Unreleased]` above
   it, and update the comparison links at the bottom.
5. Run the checks:

   ```sh
   python3 scripts/release_notes.py X.Y.Z   # prints the release notes
   swift build -c release
   swift format lint --strict --recursive Sources Tests Package.swift
   swift test
   sh packaging/package.sh X.Y.Z .build/release/ilyrics dist
   python3 packaging/verify_installation.py dist
   ```

   CI does not install the wheel, and no hosted runner verifies the minimum supported macOS 14, so the last command
   is the only installation check before publication. To confirm the minimum version, run it in a macOS 14 virtual
   machine on Apple silicon (for example with tart or UTM) as well, especially when a release changes the binary's
   use of system frameworks.

6. Commit with `chore(release): X.Y.Z`, then tag and push (see Commit and Pull Request Guidelines in `AGENTS.md` for how
   commits reach `main`):

   ```sh
   git tag -a vX.Y.Z -m "vX.Y.Z"
   git push origin main vX.Y.Z
   ```

7. The workflow `release.yml` runs on the tag. It checks that the tag and the changelog name the version of the
   binary, runs the core tests on macOS, builds the wheel, publishes it to PyPI with Trusted Publishing, and creates
   the GitHub Release with the wheel attached and the notes written by `scripts/release_notes.py` (see Release Notes).
8. Check that `pipx install ilyrics==X.Y.Z` provides `ilyrics --version`.
9. Purge the cached PyPI badge of the README. GitHub serves README images through its camo proxy, and badge.fury.io
   redirects to a CloudFront image cached for three days (`max-age=259200`), so the repository page can show the
   previous version for up to three days after a release. Once PyPI lists `X.Y.Z`, run:

   ```sh
   curl -X PURGE https://camo.githubusercontent.com/0085e6611927b777b1d1f845f77ff8eb86c7a8e77eb6b9ec39fae3fc59d633af/68747470733a2f2f62616467652e667572792e696f2f70792f696c79726963732e737667
   ```

   Then reload the repository page and bypass the browser cache. If the badge URL in `README.md` changes, take the new
   camo URL from the `src` of the badge on the repository page.

Packaged binaries are ad hoc-signed. Apple Developer ID signing and notarization are not provided. A binary
installed by `pip` or `pipx` is not quarantined by Gatekeeper, because a browser did not download it.

## Release Notes

- The release title is exactly `vX.Y.Z`. The notes are the section of the version in `CHANGELOG.md`, verbatim and
  without its `## [X.Y.Z]` heading, then a blank line, then `**Full Changelog**: <compare URL>`. The URL is the link
  reference `[X.Y.Z]: ...` at the bottom of the changelog. The format is fixed; do not write the notes anywhere else.
- `python3 scripts/release_notes.py X.Y.Z` prints the notes, and the workflow `release.yml` uses the same script. It
  fails when the section or its link reference is missing or the section is empty. Run it before you tag.
- Once a version is released (tagged), its `CHANGELOG.md` section and its GitHub release notes are never edited
  again. Put a correction into the notes of a later version. The release is created with `gh release create`, which
  fails when the release already exists; do not use `gh release edit` or `--clobber`.

## If a Release Fails

A version that reached PyPI cannot be replaced. Fix the problem, use the next patch version and release again.
If only a later job failed, re-run that job from the Actions page.

To check a wheel on a Mac before a release, run `python3 packaging/verify_installation.py DIR` on the directory
that `packaging/package.sh` wrote. It installs the wheel into an isolated environment, renders a short video from
generated audio and timed lyrics, and decodes the result; it contacts no registry.
