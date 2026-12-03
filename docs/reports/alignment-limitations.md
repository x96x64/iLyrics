# Alignment Limitations Not Fixed by General Rules

## Outcome and Scope

December 3, 2026. **Record seven alignment limitations that an investigation could not remove with general rules.** The investigation compared line-start times of `ilyrics align` with the native Music reference on a private seven-song corpus. Spoken introductions, repeated choruses with unlisted ad-libs, and short shouted calls leave line starts several hundred milliseconds to several seconds away from the reference, and two attempts at tuning the placement costs made the corpus worse overall.

All numbers below are line-start errors against the native Music reference, measured on a private seven-song corpus whose recordings, reference text and frames are not in Git. The reference carries an offset that is estimated, not measured, at -0.35 s; it is not applied to the figures unless stated. The report states in each section what was measured and, at the end, what was not verified.

## Spoken Intros

In "Remember the Time" the three spoken (not sung) introductory lines start 1.7, 0.6 and 1.9 s early. The first line is only placed: it has no acoustic evidence. Segmental placement does not re-place the leading run (`Sources/AlignmentCore/SegmentalPlacement.swift`, near line 92), and the separated vocal stem keeps non-lyric introductory sound, so the placed lines inherit sound that is not speech of the lyrics. Sung lines 3 to 51 of the same song are mostly within +-200 ms of the reference.

The cause was inferred from the code path and the placement flags; the vocal-stem energy before the first sung line was not inspected. No general rule was adopted, because a rule that re-places leading runs would also move legitimate sung openings.

## Repeated Choruses with Unlisted Ad-Libs

In the closing section of "Remember the Time" (lines 52 to 79), assignments drift 4 to 13 s late. Two conditions occur together: ad-libs that are not in the supplied lyrics, and repeated lines, which carry the flag `repeated_occurrence_requires_review`. The aligner has no line to give the ad-libs, so it assigns repeated lines to later occurrences. For the whole song the median error is 575 ms and the 90th percentile is 6311 ms.

Listing the ad-libs in the lyrics is the practical remedy; `--keep-ad-libs` keeps vocables but does not make their timing reliable. Lines carrying the flag should be checked in the report as described in [Reviewing an Alignment](../reviewing-alignment.md).

## Shouted Calls and Fast Lyrics

In "Jam" the one-word call "Jam" forms several lines with weak support: support from -3.0 to -4.7, similarity from 0 to 0.4, and `weak_*` flags. The recognizer does not emit the shout as a word, so placement inside a gap of about 2 s relies on near-noise CTC likelihood and a duration prior. Line 16 is +1.9 s late. Lines 18, 22, 50, 54 and 58 are about +0.6 s late, and the line after each is 0.4 to 0.7 s early. The durations, about 280 ms, are correct, so the lines are shifted rather than mis-sized. The song median is 370 ms and the 90th percentile is 1964 ms.

Fast lyrics are accepted as a physical limit of the recognizer and the frame rate of the acoustic model; they were not investigated further.

## Rejected Tuning

Setting `activeGapCost` to 0.2 or 0.5, and `durationWeight` to 8, gave at most marginal gains on "Jam". The median of "Remember the Time" worsened from 575 ms to between 1113 and 1418 ms. The 90th percentile of "Heal the World" moved inconsistently, from 9238 ms to values between 7642 and 10965 ms. "Come Together" and the Japanese song were unchanged. None of the settings was adopted.

## Other Findings

- **Constant offset in "Come Together".** The song shows a consistent offset of about +1.04 s against the reference. The cause is not established; it may lie in the reference, in the recording version or in the aligner, and no correction was made.
- **Warnings for missing lines.** The `duplicate_line` warning detects lines duplicated in the supplied lyrics. The `missing_line` warning reports only singing that the recognizer hears as words of the lyrics, so ad-libs and shouts that the recognizer does not emit, as in the two sections above, give no warning that lines are absent from the supplied lyrics.
- **"Heal the World".** The figures for this song are indicative only, because the optical character recognition of its reference is poor.

## What Was Not Verified

The vocal-stem energy at the "Jam" line positions was not inspected, so it is unknown whether the stem contains the shouts at the placed times. A rule that snaps placement to active frames of the vocal activity was not tried. The -0.35 s reference offset is an estimate. The corpus has seven songs, so the figures describe those recordings and do not estimate rates for other music.
