# Interlude and Inactive Line Rendering

## Purpose and Evidence

This report records the aggregate rules by which the renderer now follows native Music on iPhone (reported iOS 27.2.1, exact build Unknown) for the interlude indicator, the blur of inactive lines and the fill of Japanese lines. The measurements come from private screen recordings kept under the ignored reference-private directory, and only aggregate numbers appear here; the same numbers are in docs/reference-data/gap/interlude-and-inactive-lines-ios-27-2-1.json. Earlier reports are unchanged.

## Interlude Indicator

The dots begin to appear 0.87 s after the previous line leaves focus (range 0.77-0.97 s, 11 interludes) and fade in linearly over about 0.8 s. They are gone 0.77 s before the next line's first word after a linear fade of about 0.15 s. A pause of about 0.09 s follows, then the list scrolls for about 0.35 s; the remaining distance is 0.53, 0.28, 0.18, 0.05 and 0.02 at 0.1, 0.167, 0.2, 0.3 and 0.35 s, which a critically damped response with a time constant of 0.0625 s matches within 0.03. The shift is 196-200 layout px, so the slot height is 198 (it was 226). The third dot is full about 2.6 s before the dots vanish (a single interlude, used as a constant). An opening interlude shows unlit dots at full size from the first frame, and the first dot starts to fill at about 1.5 s (measured range 1.27-2.30 s; the central value is a rounded choice).

## Threshold

Native showed no dots for silences of 4.5 s, 7.05 s and a 5.3 s introduction and showed them for a 9.5 s silence. The renderer uses 8.0 s from the previous line's end to the next line's start; this value lies between the measured bounds and is inferred, not measured. The earlier threshold of 4 s showed dots that native did not. The 0.75 exit shrink was labelled measured in the earlier remeasurement report but is inferred in the new summary; it is kept unchanged and the discrepancy is recorded here.

## Blur and Opacity of Inactive Lines

Native blur depends on the signed distance from the focused line: sigma is 1.7 pt one line below, 3.0 pt two lines below, 3.7 pt three or more lines below, and about 2.7 pt for lines above. A layout pixel is a third of a point, so the renderer uses 5.1, 9.0, 11.1 and 8.1 layout px; the former constant of 8 was 6 render px after the 0.75 render scale. Opacity is flat in distance; the first calibration (0.22, from an earlier relative-opacity estimate) is superseded as described under "Opacity Recalibration on Light Artwork". The renderer applies the profile to every script, interpolates it continuously over the 0.15 s ingress, and treats the indicator as the focus anchor during an interlude, so the next line is one line below it. The opacity constant is a synthetic calibration.

## Fill Wipe

Japanese and line-only (LRC) lines now use the same moving-edge wipe as Latin lines: a linear edge of 30 px with 0.12 s smoothing. Lift is shared with Latin; final-word emphasis applies to a Japanese line only when it has more than one timed span, because a single span is a line-level fallback.

## Verification

Renders of two songs were compared with the native recordings. For en-jam, the estimated sigma and relative opacity of lines +1 to +7 were 5, 8, 9, 9, 10 and 0.19-0.33 against native 5, 8-9, 11, 11 and 0.18-0.32; before the change ours measured 8 and 0.41-0.61. The sigma at +3 and beyond is about 2 units below native in the same estimator, which is left unadjusted. Frame-level dot timing was checked through unit tests of the evaluated timeline, not by a new frame measurement.

## Opacity Recalibration on Light Artwork

A direct pixel measurement on the native recording en-bad (iOS 27.2.1, light gray artwork) against an iLyrics render with the same artwork and a synthetic lyrics file showed that opacity 0.22 left inactive lines far dimmer than native. Text peak luma over local background (5th percentile of the band) gave an effective alpha, (peak - low) / (255 - low), of 0.40-0.47 at +1, 0.34-0.42 at +2, 0.19-0.30 at +3 and 0.22-0.25 above for native, against 0.10-0.15, 0.00-0.04, about 0 and 0.07 for the 0.22 render. WCAG contrast at +1 and +2 was 2.6-2.8:1 native against 1.1-1.3:1 ours.

Opacity is still flat in distance, because the blur sigmas already produce the measured fall-off in peak luma. The constant is now 0.4, a synthetic calibration, and gives effective alpha 0.38, 0.29, 0.26 and 0.19 and contrast 1.9:1 at +1 and 1.5:1 at +2 on the light artwork. Native dark recordings (en-jam, ja-natsu-no-kage, left halves of the side-by-side videos) gave only 0.20, 0.16, 0.13-0.15 and 0.07-0.09 at +1, +2, +3 and above, which the former 0.22 reproduced (0.20, 0.16, 0.14, 0.06 on a dark synthetic artwork). The two native sets disagree by about a factor of two that neither local background luma nor mean frame luma explains, so 0.4 is a compromise: ours is about 0.07 below native on light artwork and about 0.17 above it on dark artwork at +1 (dark effective alpha 0.37, 0.29, 0.26, 0.10).

A brighter blend was considered. The renderer already composites with plus-lighter for timed lines, which over a uniform background is equivalent to alpha at these levels, so a separate lift would not change the fit. The remaining discrepancy is an open question that needs more native recordings with known artwork. The lyric font in ours is smaller than native; the blur sigma is expressed in layout pixels and was not rescaled, but a sigma proportional to font size would blur the smaller text relatively more and lower peak luma, so it should be revisited when the font size is corrected.

## Background Luminance Regression of Native Inactive Alpha

To test whether native raises inactive alpha over lighter backgrounds, the effective alpha (text p99.5 luma minus the band 5th percentile, divided by 255 minus that percentile) was measured on nine native moments: en-bad at 5 s and 12 s (light gray artwork), en-jam at 150 s, ja-natsu-no-kage at 90 s, and en-come-together, en-heal-the-world, en-remember-the-time, ja-brand-new and ja-kaze-to-machi at 60 s (left halves of the comparison videos). Band 5th-percentile luma, a proxy for the local background, ranged from 47 to 100 on a 0-255 scale. Each moment contributed lines +1 to +3 (26 points), with lines chosen by eye and the row refined to the local ink maximum, so the points are approximate.

Regression of effective alpha on local background luma was weak: the slope was 0.0018 per luma unit at +1 (r = 0.30, n = 9), 0.0005 at +2 (r = 0.10) and 0.0002 at +3 (r = 0.06), and 0.0011 over all 26 points (r = 0.20, residual sd 0.088 against a flat sd of 0.090). Mean effective alpha was 0.29 at +1, 0.25 at +2 and 0.21 at +3, with per-moment values from 0.16 to 0.47 at +1. A luma-adaptive opacity (linear in luma with clamps, or a fixed target contrast) would therefore change opacity by about 0.05 across the whole measured range and would not explain the scatter, so none was implemented; the flat constant is kept. These numbers are inferred from nine moments and are not a measured native alpha.

The en-bad moments are the high outliers (0.40-0.47 at +1), while the Japanese green-artwork and the dark moments cluster at 0.16-0.25. Untested explanations are the phase within the line (an upcoming line may brighten before it takes focus), chroma and video compression of the comparison clips. The constant 0.4 therefore favours the light-artwork reference at the cost of dark and mid artwork, where the all-moment mean implies about 0.3; a later measurement with controlled artwork and matched phase should decide between them.


## Interlude Exit Remeasurement

All 18 exits from an indicator in the seven native recordings of iOS 27.2.1 were measured frame by frame at 60 fps: 13 interludes and 5 introductions, across the English and Japanese songs. Times are relative to the next line's start `E` on the label-synced song clock (recording time minus the sync offset of each recording), which is 0.3 s later than the clock behind the earlier numbers in this report; the earlier statements that the dots are gone 0.77 s before the first word and that the list waits 0.09 s were relative to a recording clock that ran 0.3 s late and are superseded. The scripts and raw series are in the ignored directory `reference-private/measure-exit/`, and they fit each dot with a background-subtracted disk (diameter from integrated brightness over the core level, so that fading and shrinking are separated) and follow each line band by cross-correlating row profiles between consecutive frames.

The dots do not simply fade. Their diameter stays at the smallest pulse size, 32.9 px (0.76 of the 43.4 px maximum, standard deviation 0.08 px across exits), until 1.75 s before `E`, grows by 33 percent to 43.7 px (0.14 px) at about `E` - 0.78 s with a decelerating curve (34.5, 36.8, 39.0, 40.6, 41.9, 42.6, 43.1, 43.45 and 43.67 px at `E` - 1.6 to - 0.8 s in steps of 0.1 s, the first four with a spread of 0.6-0.9 px), and the center spacing grows from 55.5 to 69.4 px with it. Then they shrink while they fade: 43.2, 39.7 (spread 1.5) and 33.4 px (2.4) at `E` - 0.7, - 0.6 and - 0.5 s. Brightness stays at its plateau until `E` - 0.62 s, is 0.96 at - 0.60, 0.51 at - 0.50 and 0.04 at - 0.40 s, so the fade is linear over 0.22 s and the dots are gone 0.40 s before `E` (half brightness at 0.48 s; per exit 0.37-0.53 s, one introduction at 0.37). The earlier conclusion that there is no enlargement measured the group scale at the half-brightness instant, which is already in the shrink. Every one of the 18 exits ends the same way, and four windows of 9 s show that the preceding pulse cycles are the ordinary slow ones with periods of 4.4-5.4 s whose smallest size falls at `E` - 1.9 s, so the pulse is phase locked to the exit and the last half cycle (smallest to largest) is about twice as fast as the earlier ones (1.0 s against 2.4 s).

The scroll starts 0.03 s after the dots are gone. The next paragraph's displacement reaches 10 percent at `E` - 0.35 s (range - 0.25 to - 0.40 s, 18 exits) and 90 percent 0.22 s later; the motion starts at about `E` - 0.37 s with a critically damped response of time constant 0.06 s (0.0625 s was already used). Paragraphs below follow later in proportion to their distance `D` below the next paragraph: lines of the same paragraph move together (lag 0.000 s, n = 6), and farther paragraphs lag by 0.046 s (D 150-260 px, n = 13, spread 0.015), 0.072 (260-420, n = 18, 0.035), 0.098 (420-600, n = 17, 0.046), 0.142 (600-800, n = 14, 0.042) and 0.20 s (800-1100, n = 3), that is about 0.00022 s per layout pixel with no intercept, steeper than the ordinary focus stagger (0.000147 s per pixel less 0.033 s). The measured displacement of the next paragraph is 174-189 px for English songs, as in the 198 px slot measurement, and 145-177 px for Japanese ones, whose text centroid moves less.

The displacement of lower paragraphs at the end of the motion is smaller than the next paragraph's in the tracked series (ratio 0.74, 0.66, 0.55 and 0.50 for the bins above, standard deviation 0.09-0.19), but the same tracker applied to our rigid render gave 0.86, 0.75, 0.78 and 0.52, so this part of the claim is not separated from tracker bias and no non-rigid final layout was implemented; the visible effect of lower lines moving less during the motion is the stagger above. This is the main open point.

The renderer now evaluates the exit from the gap end: the pulse period is adjusted within 3.5-7 s so that a smallest size falls 1.35 s before the dots vanish (any gap length, introductions included), the group grows to the largest size with a cubic ease-out over 1.1 s, shrinks to 0.64 of the largest size over the last 0.35 s with an exponent 1.7 ease-in, and fades linearly over 0.22 s; the next paragraph starts to move 0.37 s before its first word, and paragraphs below follow with `FocusStagger.exit`. The shrink end 0.64 is extrapolated from the measured 0.76 at half brightness, the shrink exponent is a fit within 0.05 of the measured diameters, and the relation of the unmeasured gaps shorter than 9.5 s to these values remains an inference.

Verification rendered a synthetic timed file (an original eight-line fixture with a 12 s gap, silent audio) and measured it with the same scripts, converting the 1440 x 2560 layout back to native pixels. Native values are means over the 18 exits, and the ours-before column is the render before this change.

| Quantity (relative to the next line's start) | Native (18 exits) | Ours before | Ours after |
| --- | --- | --- | --- |
| Dots at half brightness | - 0.48 s (- 0.37 to - 0.53) | - 0.83 s | - 0.50 s |
| Smallest diameter before the release | 32.9 px | 32.7 px | 33.0 px |
| Largest diameter | 43.7 px | 37.0 px | 43.4 px |
| Diameter at - 1.4 s, - 1.0 s, - 0.6 s | 39.0, 43.1, 39.7 px | 34.5, 37.0, nan | 40.1, 43.1, 39.7 px |
| Next paragraph starts to move (10 percent) | - 0.35 s | - 0.63 s | - 0.33 s |
| Rise time 10-90 percent of the next paragraph | 0.22 s | 0.22 s | 0.23 s |
| Onsets of paragraphs 1 to 6 below | - 0.33 to - 0.12 s (natsu) | - 0.63 to - 0.53 s | - 0.33 to - 0.13 s |

The tracked final displacements of the lower paragraphs of the fixture (181, 185, 139, 140, 94 and 141 px) still fall below the first, as they do in the native series, which supports the reading above that this tracker does not separate a non-rigid layout from measurement bias. The fixture, the scripts and the contact data are not part of the repository.
