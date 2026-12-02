# Alignment Evaluation Against Music Screen Recordings

## Purpose and Scope

This report records how automatic line alignment compares with the lyric timing that native Music on iPhone displays,
measured from seven private screen recordings, and the changes made on December 2, 2026 in response. The recordings
were made on an iPhone 16 that reports iOS 27.2.1, which differs from the iOS 27.0.1 reference device named in
`AGENTS.md`; the build was not verified on the device. The recordings, the extracted lyrics and all intermediate
reports remain under the ignored `reference-private/` directory, and only aggregate errors appear here.

## Method

`scripts/extract_music_reference.swift` recovers line and character timing from each recording, and
`scripts/evaluate_music_reference.py` compares an alignment report with it. Song time zero is taken from the change of
the play button (`--sync tap`), because the elapsed-time label placed it about 0.3 s before the tap in every
recording, which is impossible; the tap is still a lower bound, since output latency after the tap is unknown. The
input to `ilyrics align` is the audio file and the lyric text extracted from the same recording. Line-start and
line-end errors count accepted lines only; lines placed by the fallback rules are examined separately.

## Findings

Three effects explained most of the large English errors. First, the full-song CTC path could pass sung material
that the lyrics omit, such as the rap in "Jam", only through a blank, which scores poorly on sung frames, so it
compressed the preceding lines and stretched one line over the passage. Second, the extractor merged a smaller
background-vocal block, and in one case the next dim lead line, into the active line; the duplicated text forced the
alignment of "Remember the Time" up to 10 s early before the duplicate and corrupted its evaluation. Third, an
unresolved line between two accepted lines was spread over the whole gap, so one line covered 34 s of rap.

## Changes

Commit `28d99f1` lets the blanks at line boundaries absorb a frame at its best label score less one nat; lower costs
of 0.5 and 0.25 changed the median errors by at most 17 ms and lengthened the Jam tail, so one nat was kept. Commit
`368f82f` makes the extractor write background vocals as a parenthesized phrase, the aligner's background syntax,
and stops merging rows that are more than half a font size apart. Commit `1b51086` gives an interior unresolved run
at most 2.5 s per line, against the neighbour with more vocal activity, and commit `10707e2` remeasures the interlude
indicator, which is recorded separately in [Gap Indicator Remeasurement](gap-indicator-remeasurement.md).

## Results

The table gives the median absolute line-start error in milliseconds with play-tap synchronization. The first column
is commit `071f844` with the original extraction; the second is the final state with the corrected extraction. The
improvements for "Remember the Time" and "Heal the World" come mostly from the corrected lyric input, and the
boundary change alone lowered "Remember the Time" from 144 to 114 ms on that input; for "Jam" the boundary change
accounts for nearly all of the improvement, from 760 to 258 ms on the corrected input.

| Recording | `071f844` | Final | Share over 500 ms, final |
| --- | ---: | ---: | ---: |
| Jam | 776 | 266 | 0.39 |
| Remember the Time | 752 | 114 | 0.41 |
| Heal the World | 102 | 68 | 0.27 |
| Come Together | 1039 | 1039 | 0.98 |
| Japanese recording A | 95 | 95 | 0.05 |
| Japanese recording B | 86 | 86 | 0.00 |
| Japanese recording C | 73 | 73 | 0.00 |

## Remaining Limitations

Repeated sections remain the largest source of error. In the final choruses of "Remember the Time", the
eleven-fold "You and for me" of "Heal the World" and the "Jam" outro, runs of nearly identical lines are placed one
to four repetitions away from the displayed timing, by 3 to 12 s, because the lyric text gives the path almost no
evidence to choose between repetitions; the 90th-percentile errors of these songs stay between 3.1 and 5.6 s. "Come
Together" shows a constant offset of about +1.04 s on every line with a spread of about 0.1 s, which suggests a
difference between the local audio file and the streamed master rather than an alignment error; this is not
verified. The Japanese recordings were unaffected by these changes, and their remaining issues, a trailing unit left
behind a short interlude and occasional kana placement errors of about 0.9 s, are unchanged.
