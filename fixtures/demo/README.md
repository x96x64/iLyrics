# Demonstration Lyrics

`timed-example.ttml` contains two lines of "Let It Be" and synthetic timing for the [local rendering example](../../docs/rendering-example.md). It is separate from the text used for the README image below. The local example uses generated tones, not singing, and makes no alignment-accuracy claim.

`lyrics.txt` holds the first five stanzas of "Let It Be" by The Beatles (Lennon-McCartney). The maintainer authorized the lyrics for documentation, source code, tests and fixtures on December 9, 2026. It is the input of the `DocumentationMedia` target, which renders `docs/media/demo.png` with synthetic, evenly spaced word timing and silent audio:

```bash
swift run DocumentationMedia fixtures/demo/lyrics.txt docs/media/demo.png
```

On December 3, 2026, the image was removed from the README at the maintainer's request and is no longer committed; the `DocumentationMedia` target still renders it on demand.
