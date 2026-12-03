# Lyric Shadow Measurement on a Native Recording

## Summary

This report measures whether native Music on iPhone (iOS 27.2.1) draws a dark drop shadow beneath lyric text. The
measurement used a native screen recording of one song (the line "She's so dangerous" near 1:47) and an iLyrics
render at the same 1180 x 2556 scale. No shadow was found: the darkening beside active lines is 0.1 levels on
average, against 2.3 levels that the former synthetic shadow produces under the same estimator. The renderer
therefore draws no shadow by default, and the former constants remain only as an opt-in candidate.

## Method

Frames were extracted at one frame per second from 1:40 to 1:55. The active line is the set of pixels with luma of at
least 235. For lines that end at least 170 px from the right edge and are fully sung, the estimator takes the mean
luma of the central half of the line rows in the columns 2 to 10, 10 to 30 and 30 to 60 px beyond the last glyph, and
subtracts the mean of the same columns 110 px above and 110 px below. Beside a line end a shadow of opacity a would
darken those columns by roughly a * 0.5 * 65 levels. Earlier column-wise and distance-transform plane fits were
rejected here because blurred neighbouring lines contaminated the background model.

## Native Results

The background of the clip is dark brown with luma of 60 to 70 of 255, the whole recording ranging from 60 to 70 in
the text region, so no bright span exists in this song. Five clean line ends gave residuals of -0.07, +0.14, -0.43,
-0.09 and -0.16 levels at 2 to 10 px, and values within 0.7 levels from 10 to 60 px. A contrast-stretched crop at
1:47 shows no dark halo. Compression noise is about 0.3 levels. This agrees with the earlier measurement on a
mid-gray clip (luma about 90), which found no darkening above 1 to 2 levels.

## Comparison With Our Render

The test render used the same 1180-wide scale through a measurement-only canvas selection (see below), a synthetic
three-line lyric, the audio of the clip and artwork cropped from the clip, so the layout rows match the native
frames. With the former shadow (opacity 0.2, blur 18 px, offset 3 px) the estimator read -8.0 at 2 to 10 px, and
-5.7 with the shadow disabled. The shadow signature is therefore -2.3 levels, about -11.5 levels per unit opacity.
Native opacity is accordingly about 0.01 with an uncertainty of about 0.02, below 0.04 at two standard deviations.

## Decision and Limits

The default `ScreenRenderer.lyricShadow` is now nil, and `LyricShadow.candidate` keeps the synthetic value for
experiments and for tests of the drawing code. Not measured: shadows under inactive (blurred, translucent) lines,
which would be fainter in any case; backgrounds brighter than luma 70; and dependence on background luminance. The
maintainer reports a visible shadow on a light background; a recording with light artwork would be needed to
confirm or exclude that, and a shadow that only appears there cannot be ruled out from this clip.

## Test-Only Native Canvas

The product canvas stays at 1440 layout pixels (`LyricsCanvas.product`). Setting the environment variable
`ILYRICS_MEASUREMENT_CANVAS=native` makes `ilyrics render` use the 1179-wide native canvas and a 1180 x 2556
encoding; it is absent from the help text and from the options. A test asserts that the default stays 1440 and that
only that exact value selects the native canvas.
