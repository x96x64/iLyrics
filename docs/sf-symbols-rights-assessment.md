# SF Symbols and System Font Rights Assessment

## Current Implementation Context

Documentation clarification, October 15, 2026. The assessment and dated amendment below remain preserved. Subsequent approved implementation decisions are recorded in the [roadmap](roadmap-to-stable.md) and [CLI reference](commands.md#rights): the command always resolves SF Symbols at runtime, provides no icon-set option, and does not repeat the rights notice on every invocation. These decisions supersede the original Engineering Policy items 3 and 4 only as to the icon selector and per-invocation diagnostic; the user-facing rights notice remains.

The October 11 amendment permits the single README demonstration image to show the command's runtime-resolved symbols. The original icon set remains required for public fixtures, golden images, and test outputs. This clarification authorizes no additional public media and makes no new legal assessment or claim of permission. The unresolved rights status below is unchanged.

## Conclusion

October 9, 2026. No published Apple term explicitly grants the use of SF Symbols in standalone exported videos, and none was found that addresses that use specifically. The applicable developer agreement licenses system-provided symbols solely for developing Applications for Apple platforms and prohibits trademark use. iLyrics can lawfully reference symbols through public APIs without redistributing them, but the rights status of symbols rasterized into user-generated videos remains unresolved. This assessment records engineering obligations and uncertainty; it is not legal advice.

The maintainer has decided to resolve SF Symbols at runtime and enable them by default, subject to the constraints in this document. That decision does not establish permission; it allocates the residual risk to the person rendering and publishing a video, who must be informed accordingly.

## Primary Sources

All sources were accessed on October 9, 2026.

| Source | Relevant Term | Consequence for iLyrics |
| --- | --- | --- |
| [Xcode and Apple SDKs Agreement](https://www.apple.com/legal/sla/docs/xcode.pdf), EA2002, dated 06/08/2026, section 2.10 | System-provided assets, including symbols documented in the Human Interface Guidelines, "are licensed to You solely for the purpose of developing Applications for Apple-branded products that run on the system for which the image was provided." They may not be used in app icons, logos, or other trademark use; Apple may require discontinuance. | An exported video is not an Application. Use within iLyrics's own macOS interface is arguably covered; use in distributed video output is not expressly covered. |
| Same agreement, definition of "Application" | A software program developed by the licensee for use on Apple-branded products running Apple operating systems. | iLyrics, as a macOS program built with the SDK, plausibly qualifies; its rendered media output is a separate work. |
| [Human Interface Guidelines: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols) | Symbols may not be used, nor confusingly similar images, in app icons, logos, or other trademark use. Symbols depicting Apple products and features are copyrighted, may be displayed in an app, and may not be customized. | Never use a symbol as an iLyrics logo. Do not modify, recolor beyond supported rendering modes, or redraw restricted symbols. |
| [macOS Software License Agreement](https://www.apple.com/legal/sla/docs/macOS27.pdf), EA2005, section 2.E | Fonts included with macOS may be used "to display and print content while running the Apple Software"; embedding is limited by each font's embedding restrictions. | Rasterizing system-font text into video resembles displaying content and is not font-file embedding. The clause does not expressly address symbols or video distribution. |
| [Apple San Francisco Font License](https://developer.apple.com/fonts/), EA1370, dated 2/24/2016 | Downloadable San Francisco fonts may be used solely for mock-ups of user interfaces for software running on Apple operating systems, including depictions in screenshots and images, by registered Apple Developers; embedding in other products is prohibited. | Applies to the separately downloaded font files, which iLyrics does not use or distribute. It indicates Apple's general restriction to interface mock-ups. |

## Assessment by Activity

| Activity | Status | Basis |
| --- | --- | --- |
| Publishing iLyrics source that calls public symbol APIs | Permissible | No Apple asset is copied or redistributed. |
| Bundling, extracting, tracing, or vectorizing symbols or fonts | Prohibited | Redistribution of Apple-owned assets is not licensed. |
| Displaying symbols in iLyrics's own macOS interface | Plausibly permitted | Development of an Application for an Apple platform. |
| Rasterizing symbols into a locally kept, personal video | Unresolved, lower risk | Not expressly covered; no distribution. |
| Publishing or redistributing videos containing symbols | Unresolved, higher risk | Not an Application; Apple-feature symbols carry additional copyright restrictions. |
| Using a symbol or similar image as an iLyrics logo or trademark | Prohibited | Section 2.10 and the Human Interface Guidelines. |
| Rendering system-font text into video | Lower risk, not expressly confirmed | macOS section 2.E permits displaying content; no font file is embedded or distributed. |

## Engineering Policy

1. Resolve symbols only at runtime through public AppKit or Core Graphics APIs on the user's Mac. Never commit symbol rasters, vectors, glyph outlines, or font files.
2. Public fixtures, golden images, test outputs, documentation images, and demonstration videos must use the original icon set, never SF Symbols. Continuous integration must not compare against symbol-derived pixels.
3. Provide an explicit icon-set selection with SF Symbols as the maintainer-selected default and an original icon set of equal layout coverage. Record the selected set in output provenance.
4. State in user documentation and command help that Apple's terms do not expressly license SF Symbols in exported videos and that publication is the user's responsibility. Emit a concise diagnostic when SF Symbols are rendered into an output file.
5. Do not modify restricted Apple-feature symbols; use only supported weights, scales, and rendering modes.
6. Revisit this assessment when Apple publishes revised terms, or if the maintainer obtains written clarification. No inquiry has been sent.

The same runtime-only, no-redistribution policy applies to system fonts used for lyric and interface typography.

## Amendment of December 7, 2026: Come Together Documentation Images

The maintainer decided that the README shows three clips from a video that the `ilyrics` command rendered from "Come Together (2019 Mix)" by The Beatles with `--canvas iphone` and `--no-marquee`; the first clip comes from a render that also used `--controls visible`. The clips are four seconds long and appear side by side in one animated GIF, `docs/media/demo.gif`, which is 1264 × 868 pixels at 10 frames per second. The animation contains the SF Symbols that the command resolved at runtime, as well as the title, the artist, the album artwork, and excerpts of the lyrics of a commercial recording.

The maintainer explicitly authorized publishing the title, the artwork, and the lyric excerpts for this animation. This is a one-time exception. It does not extend to any other recording, lyrics, artwork, public fixture, golden image, test output, or continuous integration, which remain under the policies above and the rule against commercial media in `AGENTS.md`. The source audio, the plain lyrics, the alignment, and the full video stay in the ignored `reference-private/` directory and are not committed.

The amendment records a decision of the maintainer. It makes no new legal assessment and claims no permission from Apple or from the rights holders of the recording, and the unresolved rights status above is unchanged. If a rights holder requests discontinuance, the animation will be removed from the README and the repository.

## Amendment of December 8, 2026: Lyrics in Examples and Fixtures

The maintainer decided that the examples of timed and plain lyrics in `docs/input-formats.md` use the lyrics of "Come Together" by The Beatles, with section labels, a `Written by: Lennon-McCartney` line, and short excerpts whose timestamps are illustrative and not measured. The English lyrics of the public fixtures under `fixtures/` and of the tests use the same text instead of invented lyric-like text. The Japanese fixtures use the traditional song "Sakura Sakura" (さくらさくら), which is in the public domain.

The maintainer explicitly authorized the use of the "Come Together" lyrics for these examples and fixtures. This is a one-time authorization. It does not extend to the title or artwork outside the earlier amendment, to any recording, to any other lyrics, golden image, or test output, or to documentation other than the examples named above, and the rule against commercial media in `AGENTS.md` otherwise remains. The audio of the recording and the full plain lyrics stay in the ignored `reference-private/` directory.

The amendment records a decision of the maintainer. It makes no new legal assessment and claims no permission from the rights holders of the song, and the rights status above is unchanged. If a rights holder requests discontinuance, the lyrics will be replaced by public-domain text in the examples and fixtures.

## Amendment of October 11, 2026: Documentation Image

On December 3, 2026, the image was removed from the README at the maintainer's request and is no longer committed; the decision below is kept as a historical record.

The maintainer decided that the README demonstration image, `docs/media/demo.png`, shows the SF Symbols that the `ilyrics` command renders, so that the image depicts the command's actual output. This decision amends policies 1 and 2 for that single generated image only:

- The image is rendered by the `DocumentationMedia` target, which resolves the control symbols and the placeholder artwork's `music.note` symbol at runtime through public AppKit APIs. No symbol vector, glyph outline, or font file is committed; the committed PNG contains rasterized symbols.
- The image is documentation of iLyrics's interface. It is not used as a logo, icon, or other trademark, and no symbol is modified.
- Public fixtures, golden images, test outputs, and continuous integration remain on the original icon set and never compare against symbol-derived pixels.

The rights status assessed above is unchanged: Apple's terms do not expressly cover this use. If Apple requests discontinuance, the image will be regenerated with the original icon set by switching `DocumentationMedia` to `.original`.
