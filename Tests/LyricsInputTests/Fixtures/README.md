# Test Fixtures

`tagged.flac` is an original synthetic fixture with no third-party content. It was generated with ffmpeg from a
0.5 s, 8 kHz, 440 Hz sine tone (`sine=frequency=440:duration=0.5:sample_rate=8000`), the Vorbis comments
`TITLE=Synthetic Title` and `ARTIST=Synthetic Artist`, and a `METADATA_BLOCK_PICTURE` comment holding a cover that
ffmpeg rendered from the solid color 0x3a7bd5 (`color=c=0x3a7bd5:s=16x16`, one JPEG frame) as a base64 FLAC
picture structure. It exists to test that title, artist, and artwork are
read from FLAC files, whose Vorbis comments AVFoundation does not report as common metadata.
