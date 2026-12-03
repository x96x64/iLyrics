# Credits Visibility Measurement

## Summary

Songwriter credits ("Written By: A, B", or the label of the device language) used to be drawn only while the last
lyric paragraph held focus, because their weight was multiplied by that paragraph's focus weight. A native Music
recording on iOS 27 shows that the credit line behaves as the lowest line of the ordinary list. This report records the
observation and the rule now implemented in `ScreenRenderer`, and it states which parts are measured and which are not.

## Observation

The observation comes from one native recording (en-come-together, 1180x2556 at 60 fps), examined visually in frames
sampled every 3 to 6 s, so the moment of first appearance is known only to within about 2 s. No luminance or blur value
was measured numerically. The credit line scrolls in from the bottom edge with the same translation as the lyrics while
roughly seven to eight paragraphs are still below the focus. It is dim and strongly blurred when far from focus, less
blurred when two paragraphs away, and sharp and brighter when the last paragraph is focused. It is somewhat dimmer than
lyric text. The gap below the last paragraph matched the existing position. The Japanese recording (ja-brand-new) was
not analysed.

## Implemented Rule

With calibrated inactive lines, the credits are evaluated per timestamp as a virtual line one position below the last
paragraph, with no previous-frame state. Their opacity is `InactiveTreatment.opacity` at the last paragraph's signed
distance plus one, multiplied by 0.32 divided by 0.33, so that focus on the last paragraph gives exactly the former
focused opacity of 0.32 (synthetic scaling of an already synthetic opacity profile). Their blur sigma is the sigma of the
last paragraph itself (0 at focus, 7.5, 10.2 and 12.2 layout px at one, two and three or more paragraphs away),
rendered from the same integer-sigma Core Image kernels as inactive lines through a cached tile of the credit lines.
The position (`creditsGap`) is unchanged. Without calibrated inactive lines the credits keep the paragraph opacity and
no blur, independent of focus.

## Culling and Limits

The bounded cache skipped a paragraph whose band lay outside the viewport, which hid credits when the last paragraph was
above the viewport and the credits were still inside it. The band of the last paragraph is now widened by the credits
extent. Open limits: the choice of the blur by the last paragraph's distance rather than by the credit line's own
distance is a reading of three descriptive observations, the entry point (when the credits first appear) was not timed
finely, and the rule should be remeasured numerically on a native recording with the same method as inactive lines.
Tests in `Tests/LyricsScreenTests/CreditsTests.swift` use a synthetic four-paragraph fixture.
