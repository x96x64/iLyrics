# Repeated-Section Diagnosis and Segmental Placement

## Outcome and Scope

December 3, 2026. **In repeated choruses, vamps and outros that the recognizer barely hears, the global CTC path is the likelihood-optimal alignment under the model and is still several seconds wrong; re-placing runs of low-confidence English lines between firm lines with a duration prior reduces the share of line starts more than 1000 ms off from 26.2% to 18.7% across three English recordings.** The evidence is a set of private screen recordings of native Music on iPhone, so the numbers are development estimates, not a validated gate. Japanese alignment is not changed.

All constants are tuned on four private English recordings and are heuristics, not measurements of native Music or properties of singing.

## Diagnosis

In the regions with the worst error (Remember the Time lines 51-71, Heal the World lines 88-101, Jam line 95 onward), the recognizer emits blank as the most likely label in 80% to 98% of the frames inside the native line spans, although the separated vocal is loud. The forced path scores better than the native timing on every examined line, so the path search and the open boundary blanks are not at fault, and their penalty is irrelevant where an ordinary blank costs the same. Characters attach to scattered stray peaks, one line stretches over several seconds, and the offset carries through the following identical lines until a firm line resets it. Running the recognizer on the original mix gives less letter evidence (0.8% to 7.5% non-blank frames in the same spans), and fusing it with the stem made the result worse. The proposals are not altered by later logic: final intervals equal the raw path spans within about 0.3 s.

## Method

Lines with an estimate and none of the flags repeated occurrence, weak support or agreement, uncertain boundary, neighbour support or implausible rate are firm anchors; of the lines without flags 98% lie within one second of the native reference. Each maximal run of other lines between two anchors is re-placed by a dynamic program over line boundaries on a 40 ms grid. A line scores its forced CTC log-likelihood inside the segment less 20 times the squared log ratio of its duration to its expected duration, which is its letter count times the median seconds per letter of the firm lines. A frame between two lines costs 0.05 nats where the separated vocal is active and nothing where it is silent. A run that reaches the end of a song may not end later than 3 s after the last vocal-active frame. A run at the start of a song is not re-placed: a first version that required the first line to begin inside the first active region pulled the first line of Jam and Heal the World into intros that hold non-lyric sound, and a variant with a free leading gap still placed the first line of Heal the World 28 s early on stray evidence. The ordinary forced alignment restricted to each new segment then supplies the word timing, and the line spans its first to its last word.

## Results

| Recording | Median / over 400 ms / over 1000 ms / 90th percentile, before | After |
| --- | --- | --- |
| Jam | 278 / 41.9% / 25.6% / 3583 ms | 235 / 26.5% / 13.7% / 1702 ms |
| Heal the World | 71 / 28.7% / 26.7% / 5553 ms | 71 / 22.8% / 18.8% / 2036 ms |
| Remember the Time | 144 / 42.1% / 26.3% / 5555 ms | 114 / 39.5% / 26.3% / 5586 ms |
| Come Together (debiased) | 33 / 8.7% / 6.5% / 125 ms | 33 / 8.7% / 6.5% / 126 ms |

Three Japanese recordings are unchanged. Remember the Time keeps most of its error because its lines after number 50 have no firm anchor, so the run is bounded only by the end of the song. Variants that did not help: a lower or higher open-blank penalty, open blanks between words, a per-frame cost on ordinary blanks, a per-line rate cap, gating label states by vocal silence, and an inactive-frame cost inside lines.

## Open Points

Lines 95 to 99 of Heal the World remain two to six seconds late. A period prior for identical lines was not implemented, and no unseen recording has been evaluated. A stronger recognizer for sustained choir material, or a firmer anchor rule inside a long repeated tail, is the more promising direction.
