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

## Historical Records

The [Technical Planning Study](planning-study.md) is the original architectural baseline, preserved verbatim; it is not the current user reference. The [engineering reports](reports/) record measurements, decisions, and their limitations in the order the work was done, one file per report. They are historical records: later reports supersede earlier conclusions where they say so, and they are not revised afterwards. Commands in older reports refer to development probes that were removed after commit `9670573`, when the command, then named `ilyrics` and now `ilyrics`, replaced them. The [report index](reports/README.md) lists every report with its date, where it states one, and a one-line summary.
