# How It Works

1. Decoding: AVFoundation decodes the recording and resamples it at mastering quality.
2. Vocal separation: HTDemucs isolates the vocals. The network runs through Core ML; the spectrogram, its inverse, and resampling are implemented with Accelerate.
3. Recognition: wav2vec 2.0 produces character probabilities for every 20 ms of the vocal stem.
4. Forced alignment: a complete-sequence CTC alignment places every character of the lyrics, and words and lines are derived from it. Vocal-activity rules refine line boundaries and reject implausible results.
5. Rendering: the aligned lyrics are evaluated at exact rational timestamps into immutable screen snapshots, drawn with Core Text and Core Graphics, and encoded by parallel workers with AVFoundation.

The native pipeline reproduces the original Python research implementation exactly on a complete recording. The design and its measurements are recorded in [Native Alignment Pipeline](measurements.md#inputs-models-and-distribution).

## Performance

Measured with the iLyrics 1.8.0 release build on an Apple M4 (10 cores, 16 GB) under macOS 27.2.1 with Swift 6.4.2, using the default canvas. The recording lasts 4 min 3 s, was decoded from 48-kHz, 24-bit FLAC, and has 55 plain lyric lines. Each step was run twice, and a range shows the two runs; peak memory is the maximum resident set size reported by `/usr/bin/time -l`.

| Step | Time |
| --- | ---: |
| Decoding | 2.5 s |
| Vocal separation | 31 to 32 s |
| Recognition and alignment | 9 s (8.8 to 9.4 s) |
| Rendering and encoding (14,591 frames) | 4 min 51 s to 4 min 57 s |
| Complete `render` of plain lyrics | 5 min 41 s to 5 min 55 s |

Peak memory was 7.1 to 7.4 GB for the complete `render` and 1.85 GB for `align` alone. Rendering scales with processor cores; use `--jobs` to limit it. `--fast` shortens separation and recognition but may change results slightly between runs.
