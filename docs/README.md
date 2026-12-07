# Documentation

## Current Documents

Start with the [README](../README.md) for installation, a quick start, and the known limitations. The documents below describe the released command and the maintenance of the project; the engineering reports preserve the evidence and decisions behind it.

- [Commands](commands.md): commands, options, and environment variables
- [Lyrics Input Formats](input-formats.md): current format subsets, language scope, examples, and limits
- [Reviewing and Correcting an Alignment](reviewing-alignment.md): JSON fields, units, and manual TTML correction
- [How It Works](how-it-works.md): the alignment and rendering pipeline and its measured performance
- [Rendering a Supplied-Timing Example](rendering-example.md): a local check using generated audio
- [Music Reference Extraction and Evaluation](reference-extraction.md): extracting lyric timing from a screen recording and scoring an alignment against it
- [Releasing](releasing.md): the procedure for publishing a version to PyPI and GitHub
- [SF Symbols and System Font Rights Assessment](sf-symbols-rights-assessment.md): the runtime-only symbol policy
- [Roadmap to the Stable Release](roadmap-to-stable.md): the preserved release-stage record and its decisions

## Evidence Record

The [Measurement and Decision Record](measurements.md) is the single consolidated record of the evidence behind iLyrics: measured, inferred, synthetic and unknown statements, key constants and open uncertainties. It replaces the former planning study and the per-experiment reports, which were removed and remain available in Git history. Commands in those older documents refer to development probes that were removed when the command, then named `ilyric` and now `ilyrics`, replaced them. The `reference-data` and `alignment-data` directories hold only the files that scripts still read.
