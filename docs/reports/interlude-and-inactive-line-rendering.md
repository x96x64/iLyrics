# Interlude and Inactive Line Rendering

## Purpose and Evidence

This report records the aggregate rules by which the renderer now follows native Music on iPhone (reported iOS 27.2.1, exact build Unknown) for the interlude indicator, the blur of inactive lines and the fill of Japanese lines. The measurements come from private screen recordings kept under the ignored reference-private directory, and only aggregate numbers appear here; the same numbers are in docs/reference-data/gap/interlude-and-inactive-lines-ios-27-2-1.json. Earlier reports are unchanged.

## Interlude Indicator

The dots begin to appear 0.87 s after the previous line leaves focus (range 0.77-0.97 s, 11 interludes) and fade in linearly over about 0.8 s. They are gone 0.77 s before the next line's first word after a linear fade of about 0.15 s. A pause of about 0.09 s follows, then the list scrolls for about 0.35 s; the remaining distance is 0.53, 0.28, 0.18, 0.05 and 0.02 at 0.1, 0.167, 0.2, 0.3 and 0.35 s, which a critically damped response with a time constant of 0.0625 s matches within 0.03. The shift is 196-200 layout px, so the slot height is 198 (it was 226). The third dot is full about 2.6 s before the dots vanish (a single interlude, used as a constant). An opening interlude shows unlit dots at full size from the first frame, and the first dot starts to fill at about 1.5 s (measured range 1.27-2.30 s; the central value is a rounded choice).

## Threshold

Native showed no dots for silences of 4.5 s, 7.05 s and a 5.3 s introduction and showed them for a 9.5 s silence. The renderer uses 8.0 s from the previous line's end to the next line's start; this value lies between the measured bounds and is inferred, not measured. The earlier threshold of 4 s showed dots that native did not. The 0.75 exit shrink was labelled measured in the earlier remeasurement report but is inferred in the new summary; it is kept unchanged and the discrepancy is recorded here.

## Blur and Opacity of Inactive Lines

Native blur depends on the signed distance from the focused line: sigma is 1.7 pt one line below, 3.0 pt two lines below, 3.7 pt three or more lines below, and about 2.7 pt for lines above. A layout pixel is a third of a point, so the renderer uses 5.1, 9.0, 11.1 and 8.1 layout px; the former constant of 8 was 6 render px after the 0.75 render scale. Relative opacity is flat in distance, 0.19-0.23 in English and 0.26-0.29 in Japanese. The renderer applies the profile to every script, interpolates it continuously over the 0.15 s ingress, and treats the indicator as the focus anchor during an interlude, so the next line is one line below it. The opacity constant 0.22 is a synthetic calibration.

## Fill Wipe

Japanese and line-only (LRC) lines now use the same moving-edge wipe as Latin lines: a linear edge of 30 px with 0.12 s smoothing. Lift is shared with Latin; final-word emphasis applies to a Japanese line only when it has more than one timed span, because a single span is a line-level fallback.

## Verification

Renders of two songs were compared with the native recordings. For en-jam, the estimated sigma and relative opacity of lines +1 to +7 were 5, 8, 9, 9, 10 and 0.19-0.33 against native 5, 8-9, 11, 11 and 0.18-0.32; before the change ours measured 8 and 0.41-0.61. The sigma at +3 and beyond is about 2 units below native in the same estimator, which is left unadjusted. Frame-level dot timing was checked through unit tests of the evaluated timeline, not by a new frame measurement.
