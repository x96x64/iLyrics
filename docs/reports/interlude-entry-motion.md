# Interlude Entry Motion

## Summary

When the focus moves from a sung line into an interlude, the rendering before this report made the lines below the
dots dip downward and then rise, and it moved them by far more than the native app does. The cause was a gap slot that
opened without delay while the scroll that carries the lines lagged by a per-pixel stagger. This report records the
native measurement of 13 interlude entries, the model fitted to it, the change made in
`Sources/LyricsScreenCore/Composition.swift` and `GapIndicator.swift`, and the residual error. The exit motion of
commit b6d3d8f is unchanged.

## Method

The reference recordings are native iPhone Music captures at 60 frames per second on iOS 27.2.1 (1180 by 2556 pixels),
covering 13 interlude entries in 7 songs; opening gaps were excluded. For each entry the frames from 0.5 s before to
4.0 s after the moment the focus leaves the previous line were reduced to horizontal-edge row profiles, and every
text row was tracked by normalized cross-correlation of its profile. Each track was fitted with a critically damped
spring, onset plus time constant plus amplitude. The compositions were evaluated at the same 1/60 s grid from the
same timed lyrics, and fitted identically. Positions are native pixels; original recordings and frames remain in the
ignored private directory and are not published.

## Native Findings

Every row follows a critically damped spring. Rows below the gap have a time constant of 0.060 to 0.066 s, equal to
the exit constant 0.0625 s; the line that was left has 0.052 to 0.058 s and starts about 0.035 s before the reference
instant. The onset stagger is per paragraph, not per pixel: rows of one paragraph share an onset, and the paragraphs
below start about 0.10, 0.15, 0.20, 0.25 and 0.30 s after the line that was left, so the dots count as one rank. The
net displacement of the lines below is the slot height minus the distance S from the previous line to the dots. After
a one-row line it is about -2 px (observed 0 to -2 px in seven entries): only the previous line moves, and the lines
below do not dip. After a three-row line it is about -247 px. The geometry of the previous line at its end could not
be measured because it passes under the static header.

## Cause in the Previous Rendering

The gap slot opened with the default time constant 0.081 s and no delay, while the scroll was delayed by 0.000147 s per
pixel and used the same slow constant. The slot adds 198 px below the dots at once, and the lagging scroll had not yet
carried the lines up, so the lines below first moved down and then up. For the second interlude of the sample song the
lines below dipped by 22 px at the first paragraph and by up to 167 px at the far paragraphs, although their net
displacement was only -2.5 px.

## Change

Entering a gap now uses a scroll constant `GapIndicator.entryTau` of 0.0625 s (measured) and a per-paragraph delay
`FocusStagger.entryDelay(rank:)`: zero for the line that is left and 0.05 s times (rank + 1) for the paragraph of rank
1, 2, ... below the gap, capped at 0.5 s (measured, 13 entries). The slot opening is evaluated with the same delay and
constant as the scroll of each item, so the two terms cancel to one smooth motion of amplitude slot minus S. The
evaluation stays a pure function of the timestamp, with no previous-frame state. The closing path, `exitTau` and the
exit stagger are unchanged. The 0.5 s cap and the behavior of rigid compositions (no stagger) are provisional choices.

## Result

For the second interlude of the sample song (one-row previous line), the lines below now never move downward
(maximum downward excursion 0.0 px, before 22 to 167 px), settle by -2.5 px as measured natively, and the fitted time
constant is 0.062 to 0.064 s (before 0.056 to 0.140 s). Fitted onsets are 0.096, 0.148, 0.196, 0.244 and 0.292 s for
the first five paragraphs below, against native 0.10, 0.15, 0.20, 0.25 and 0.30 s; the residual is at most 0.008 s.
For the three-row first interlude the amplitude is -128 px, the previous line moves 326 px, and the fitted onsets are
0.100, 0.148, 0.200, 0.248 and 0.300 s. The previous line has an onset of 0 and a constant of 0.062 s against native
0.052 to 0.058 s, a residual of about 0.006 s.

## Limitations

Only one composition was re-evaluated after the change; the other entries share the same code path but their numbers
are not repeated here. A full render was not compared frame by frame with the recording, so pixel-level agreement is
unverified. The previous line's final amplitude and the dots geometry relative to it are not measured. Far paragraphs
(rank 6 and beyond) have a fitted time constant up to 0.094 s because their net amplitude is only 3 px, which makes the
fit poorly conditioned; this was not verified further. Alignment errors move the interlude start by up to
0.7 s relative to the native one, so comparisons are relative to each entry event.
