# Gap Indicator Remeasurement on iOS 27.2.1

## Purpose and Scope

This report records a per-frame remeasurement of the interlude indicator (three dots) from private iPhone recordings
that report iOS 27.2.1. The earlier report, `gap-indicator.md`, used iOS 27.0.1 recordings and remains unchanged as a
historical record. The renderer constants in `Sources/LyricsScreenCore/GapIndicator.swift` now follow the values below,
and the sanitized numbers are in `docs/reference-data/gap/indicator-ios-27-2-1.json`.

## Method and Evidence

Dot positions, diameters, opacities and event times were extracted from decoded crops of six recordings: 13 non-opening
interludes and 4 opening interludes. The diameter estimate is sqrt(4 sum(c) / (pi peak)) over the dot window. Event
times were compared with the line times of the extraction tables, which carry a per-song offset of a few tenths of a
second, so times relative to them are biased by song. No frames or reference text are stored in the repository.

## Measured Parameters

Measured: the dots appear about 2.4 s after the interlude begins with a linear fade of 0.8 s, and they leave with a
linear fade of 0.15 s while shrinking to 0.75 of their size. The group pulses between 0.75 and 1.0 of its size about a
fixed middle dot with a period of 4.85 s (observed 4.3 to 5.7 s). The diameter is 43.4 px and the center spacing ranges
from 55.75 to 68.5 px on the 402-point canvas scale used by the project, with the middle dot at x = 174 and y = 761.
The sequential fill uses ramp 0.69, unlit ratio 0.14 and a lead of 1.6 s against the next line start (2.2 s against the
instant the dots vanish).

## Synthetic Choices

Synthetic: the delay is limited to a quarter of the gap for short gaps, the fill interval is at least half of the time
after the delay, the opening phase of pi/2, and the application of the exit shrink to the spacing. An opening gap shows
full-size unlit dots until the delay passes. These are not measured and must not be cited as iOS 27 behavior.

## Renderer Changes and Tests

`GapIndicator` gained a delay and an opening mode, and its state now carries the diameter and spacing, which
`Screen.swift` uses for drawing. `Tests/LyricsScreenTests/GapTests.swift` and
`Tests/LyricsInputTests/OpeningGapTests.swift` cover the delay boundary, the linear fades, the exit shrink, the
opening gap, and random-access determinism of the rendered pixels. Evaluation remains a pure function of the rational
timestamp.

## Unresolved Items

Unmeasured: whether the next line moves when the indicator exits, the cause of the pulse period variation (possibly
tempo), behavior while paused, behavior for interludes shorter than 9.5 s, and the inconsistent intro fill timing across
songs. The per-song offset of the extraction tables also limits the precision of the delay and exit times.
