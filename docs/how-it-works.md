# How It Works

1. **Decoding.** AVFoundation decodes the recording and resamples it at mastering quality.
2. **Vocal separation.** HTDemucs isolates the vocals. The network runs through Core ML; the spectrogram, its inverse, and resampling are implemented with Accelerate.
3. **Recognition.** wav2vec 2.0 produces character probabilities for every 20 ms of the vocal stem.
4. **Forced alignment.** A complete-sequence CTC alignment places every character of the lyrics, and words and lines are derived from it. Vocal-activity rules refine line boundaries and reject implausible results.
5. **Rendering.** The aligned lyrics are evaluated at exact rational timestamps into immutable screen snapshots, drawn with Core Text and Core Graphics, and encoded by parallel workers with AVFoundation.

The native pipeline reproduces the original Python research implementation exactly on a complete recording. The design and its measurements are recorded in [Native Alignment Pipeline](reports/native-alignment-pipeline.md).

## Performance

Measured with iLyrics 1.1.0 on an Apple M4 (10 cores, 16 GB) with a 4 min 54 s recording decoded from 176.4-kHz Apple Lossless:

| Step | Time |
| --- | ---: |
| Decoding | 6 s |
| Vocal separation | 39 s |
| Recognition and alignment | 11 s |
| Rendering and encoding (17,629 frames) | 5 min 59 s |
| **Complete `render` of plain lyrics** | **6 min 58 s** |

Peak memory was 2.3 GB for the complete `render`. Rendering scales with processor cores; use `--jobs` to limit it. `--fast` shortens separation and recognition but may change results slightly between runs.
