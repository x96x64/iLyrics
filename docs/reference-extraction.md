# Music Reference Extraction and Evaluation

## Purpose and Privacy

Two maintenance tools compare an alignment with the lyric timing shown by native Music on an iPhone. The extractor reads a screen recording and writes timing, and the evaluator scores an alignment against that timing. The recording, the extracted lyrics and the timing derived from them are copyrighted, so every input and output must stay under the git-ignored `reference-private/` directory. The extractor refuses to write anywhere else.

## Extracting Timing

`swift -O scripts/extract_music_reference.swift VIDEO OUTDIR` analyzes a recording of the full-screen lyrics view. It estimates the offset between recording time and song time from the elapsed-time label, selects the active line by OCR, and measures the brightness of each character box on every frame to find per-character onsets. `OUTDIR` receives `chars.json`, `lines.csv`, `words.csv` and `sync.json`, with times in song time. `swift scripts/extract_music_reference.swift --self-test` checks the pure logic without a recording.

## Evaluating an Alignment

`python3 -I scripts/evaluate_music_reference.py BASELINE EXTRACT_DIR [--json]` takes an `ilyrics align` report or a TTML file and an extractor output directory. Lines are matched in order by text with whitespace and punctuation removed, so Japanese is compared by character. It reports signed errors (alignment minus reference) for line start, line end and word start, each raw and with the constant bias removed, as the median and 90th percentile of the absolute error and the shares above 300 ms and 500 ms. These shares are heuristic thresholds, and the reference timing is a measurement of one recording whose latency is not fully known.

## Choosing the Recording Offset

The extractor converts recording time to song time with the elapsed-time label, assuming that the label shows the song time rounded down without display latency. In the four recordings examined on December 2, 2026, that assumption placed song time zero 0.30 s to 0.33 s before the recording showed the play button change, which cannot be correct. `--sync tap` therefore moves every reference time so that song time zero coincides with the first change of the play button instead. This is still a lower bound on the true offset, because the delay from the tap to audible output is unknown, and the default remains the label so that earlier results stay comparable. Reports should state which offset they use.
