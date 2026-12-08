# Lyrics Input Formats

This reference describes the input accepted by iLyrics 1.8.0. Earlier experimental parser contracts and probe commands were removed from the repository and remain in Git history; use this document with the current `ilyrics` command.

## Format Selection and Language Support

`render` selects TTML for `.ttml` and LRC for `.lrc`, case-insensitively. An LRC file containing angle-bracket timestamps is parsed as Enhanced LRC. Use `.txt` for plain lyrics, which are aligned automatically. `align` takes plain lyrics and writes TTML; it is not a timed-format converter.

The filename guidance adds one nonfatal warning when `align` is given an output name without a `.ttml` extension, including an extensionless name. `.TTML` is accepted without this warning. The content remains TTML and the filename is preserved; other names are not rejected. Use `.ttml` so that `render` selects TTML. See [Alignment Output Filenames](commands.md#alignment-output-filenames) for warning order and console modes.

Automatic synchronization supports the languages that `--language` accepts, `en` (the default) and `ja`. Plain lyrics aligned with `--language ja` are written as they are printed, with kanji and kana, and without readings in parentheses. Words containing characters that its recognition model does not know are aligned by readings from the system tokenizer, which the report records. Latin-script words within these lines are timed by interpolation. Display for `--language ja`, including the credits label "作成:" (selected with `render --ui-language ja`; the default label is "Written By:"), was compared with native recordings by the maintainer, who accepted the result. The known limitations remain: lines that begin with Latin-script words may start late, and line changes may come slightly early or late. Languages that `--language` does not accept are not supported, and experimental parsing or rendering capability for them does not establish support. See [Limitations](../README.md#limitations).

## Plain Text

Write UTF-8 text with one sung lead line per line, blank lines between sections, and the complete sung sequence in order. Repeat refrains in full. `[Verse]` and `[Chorus]` labels are ignored. Lines containing neither letters nor digits are ignored; supported numeric lyrics such as `1, 2, 3, 4` are retained. See the [Detailed Rules](#detailed-rules) for numbers, songwriter credits, and duet markers.

Backing choruses remain experimental, unverified, and unsupported. Exclude both parenthesized backing phrases and standalone backing-only lines. Ordinary lead-sung refrains and vocables remain permitted. The existing syntax remains accepted; the [support policy](commands.md#backing-choruses-and-vocables) describes its interpretation, warnings, and limitations.

Normalization splits sections into balanced groups of at most four lines and fewer than 500 UTF-16 code units. A single line that exceeds the text or display limits must be shortened by the user. The normalized text is limited to 64 KiB and 256 paragraphs. Alignment also limits the complete text to 12,000 CTC labels, including word separators and expanded numeric forms. Adding blank lines does not reduce this whole-song limit.

### Detailed Rules

Plain lyrics are UTF-8 text with one sung line per line and blank lines between sections, as they appear in most lyrics sources.

The following example uses the lyrics of "Come Together" by The Beatles, which the maintainer authorized for this purpose once, with the most common section labels and the songwriter line:

```text
[Verse 1]
Here come old flat-top
He come grooving up slowly
He got ju-ju eyeball
He one holy roller
He got hair down to his knee
Got to be a joker
He just do what he please

[Verse 2]
He wear no shoeshine
He got toe-jam football
He got monkey finger
He shoot Coca-Cola
He say, "I know you, you know me"
One thing I can tell you is
You got to be free

[Chorus]
Come together
Right now
Over me

[Verse 3]
He bag production
He got walrus gumboot
He got Ono sideboard
He one spinal cracker
He got feet down below his knee
Hold you in his armchair
You can feel his disease

[Chorus]
Come together
Right now
Over me
Right

[Verse 4]
He roller-coaster
He got early warning
He got muddy water
He one mojo filter
He say, "One and one and one is three"
Got to be good-looking
'Cause he's so hard to see

[Chorus]
Come together
Right now
Over me

[Outro]
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah
Come together, yeah

Written by: Lennon-McCartney
```

- Section labels in brackets, such as `[Chorus]`, are ignored.
- Do not include backing choruses in `lyrics.txt`, either as parenthesized phrases or as standalone chorus-only lines, even when written as ordinary lines. This functionality is experimental, unverified, and unsupported. Existing parenthesized input remains accepted: phrases are interpreted as backing vocals beneath their associated lead, and a parentheses-only line attaches to the preceding line. Interpretation and export are unchanged; this is a support restriction, not removal of input syntax.
- Lines containing neither letters nor digits, such as `...`, are ignored. Supported numeric lines such as `1, 2, 3, 4` are retained.
- Numbers are aligned as they are usually sung and displayed as written: 40 (forty), 1,000 (one thousand), 1999 (nineteen ninety-nine), 2005 (two thousand five), 3:00 (three o'clock), 3:15 (three fifteen), 21st (twenty-first), and '90s (nineties). Write a number in words if it is sung differently. Other forms, such as 3.5, are reported with their line and character.
- In a duet, a line beginning with `>` belongs to the second singer and is right-aligned, as the Music app shows it. TTML lyrics mark such paragraphs with `ttm:agent="v2"`.
- A line beginning with `Written by:` lists the songwriters. It is not sung; it is shown as "Written By: …" below the last line, as the Music app does.
- Sections longer than four lines are split into balanced groups; a six-line verse becomes two groups of three.
- Vocable-only lines, such as "ooh" or "na-na", remain usable. They may be omitted when reliable timing is unavailable. `--keep-ad-libs` retains them without guaranteeing accurate timing.

The lyrics must match the lead singer's sung sequence, in order. Ordinary lead-sung refrains remain permitted and should be repeated in full when sung again. A `[Chorus]` section label is also permitted and is ignored; neither a lead-sung refrain nor that label is a prohibited backing chorus.

See [Backing Choruses and Vocables](commands.md#backing-choruses-and-vocables) for the observed issues, warning behavior, and the limited vocable evaluation. These restrictions do not remove the existing input syntax or change its interpretation and export.

## LRC

```text
[00:12.000]Here come old flat-top
[00:14.500]He come grooving up slowly
[00:18.000]
```

The timestamps in this and the following examples are illustrative and were not measured on a recording.

Each timestamp starts a paragraph; an empty timestamped entry starts a gap. A paragraph lasts until the next event, or the audio endpoint for the last entry. Timestamps use two or more minute digits, two second digits below 60, and optionally one to three decimal places. Repeated timestamps on one entry repeat that text. Out-of-order events are sorted; conflicting text at the same effective time is rejected.

One `[offset:N]` tag shifts all events by the signed integer number of milliseconds, within ±600,000 ms: effective time = raw time + signed offset. For example, `[offset:500]` moves `[00:03.000]` to 3.500 seconds (later), while `[offset:-500]` moves it to 2.500 seconds (earlier). Effective times must remain within the audio. The metadata tags `ar`, `ti`, `al`, `by`, `re`, and `ve` are accepted and ignored; the header comes from audio metadata or CLI options. Other metadata tags are rejected. A line beginning with `|` continues the preceding paragraph on a new displayed line; this is an iLyrics extension.

## Enhanced LRC

```text
[00:12.000]<00:12.000>Here <00:12.600>come <00:13.100>old <00:13.600>flat-top<00:14.400>
[00:14.500]<00:14.500>He <00:14.900>come <00:15.300>grooving <00:16.000>up <00:16.400>slowly<00:17.600>
[00:18.000]
```

Every timed physical line must start with an angle-bracket boundary and end with an explicit terminal boundary. A boundary ends the preceding segment and starts the next. These times are absolute media times, not offsets from the paragraph start. Preserve spaces inside the segments, as after `Here` above. Boundaries must increase strictly; missing final boundaries, square-bracket word timing, and mixed timed/untimed continuations within one paragraph are rejected. No final word duration is inferred.

Word intervals must fit between the paragraph start and the next event or audio endpoint. `|` continuations are supported when every physical line in that timed paragraph has complete timing. Segment boundaries must not split a grapheme or shaped text cluster. Timed color-glyph and unsupported right-to-left runs are rejected. This is a bounded dialect, not support for every Enhanced-LRC extension.

## TTML

```xml
<tt xmlns="http://www.w3.org/ns/ttml" xml:space="preserve">
  <body><div>
    <p begin="12s" end="14.4s"><span begin="0s" end="0.6s">Here </span><span begin="0.6s" end="2.4s">come old flat-top</span></p>
    <p begin="14.5s" end="17.6s">He come grooving up slowly</p>
  </div></body>
</tt>
```

The importer accepts a bounded content-and-timing subset, not arbitrary TTML presentation documents or every provider's lyric dialect:

- Require UTF-8 XML, the TTML namespace above, `xml:space="preserve"` on the root, and one `tt/body/div` hierarchy containing `p` elements. An XML declaration, if present, must declare XML 1.0 and UTF-8 if it names an encoding.
- Paragraphs contain text and optional `br`, or timed direct `span` elements and optional `br`. In a timed paragraph, all displayed text, including spaces, must belong to spans. Do not indent or insert line breaks between spans inside a paragraph; use `br` for displayed line breaks. Nested spans are unsupported.
- Each paragraph and lead span requires `begin` and exactly one of `end` or `dur`. Both `begin` and `end` are relative to the parent's beginning. In the example, the first span runs from 12.0 to 12.6 seconds of the audio. `dur` is a duration from the element's own beginning.
- Supported times are `hh:mm:ss[.fraction]` and decimal offsets using `h`, `m`, `s`, or `ms`, with at most six decimal places. Only media time and parallel containers are supported. Frame, tick, wall-clock, and sequential-container timing are unsupported.
- Paragraphs and lead spans must be in order, have positive duration, and not overlap their peers. Children must fit inside their parents. No invalid timing is silently repaired. Empty paragraphs are explicit gaps; paragraph ends end focus.
- Bounded `xml:id` and `xml:lang` attributes are accepted as information. `ttm:agent="v2"` on a paragraph selects the second singer. One `span` with `ttm:role="x-bg"` per paragraph is accepted for the existing experimental backing-vocal feature; this does not change its unsupported status. The `ttm` namespace is `http://www.w3.org/ns/ttml#metadata`.
- Styling, regions, ruby, translation-specific extensions, external resources, DTDs, entity declarations, and unsupported elements or attributes are rejected. Supplied timing controls the iLyrics presentation; it does not reproduce arbitrary TTML styling.

## Limits and Timing Validation

| Input | Limit |
| --- | --- |
| LRC, Enhanced LRC, or TTML file | 64 KiB of UTF-8 |
| Expanded LRC events or TTML paragraphs/gaps | 256 |
| Text per paragraph | Fewer than 500 UTF-16 code units; at most four supplied lines |
| Display layout | At most eight rendered rows per paragraph |
| Enhanced-LRC segments | 128 per paragraph; 512 per file |
| TTML lead spans | 128 per paragraph; 1,536 per file |
| TTML XML structure | At most 4,096 elements and six levels |
| TTML backing text | One nonempty line, fewer than 300 UTF-16 code units |
| Audio | Mono or stereo; at most twenty minutes and 2 GiB; see [Audio](#audio) |

All event starts must precede the decoded audio endpoint; explicit interval ends may equal it but cannot exceed it. Automatic alignment needs at least one second of non-silent audio. Supplied timing skips model installation and automatic alignment. See [Reviewing and Correcting an Alignment](reviewing-alignment.md) for manual timing changes.

## Audio

Any unprotected audio file that AVFoundation can decode is accepted, including AAC, MP3, WAV, AIFF, and Apple Lossless, also at high resolution such as 176.4 or 192 kHz (8 to 384 kHz). Recordings must be mono or stereo, at most twenty minutes long, and at most 2 GiB. The video's sound is AAC at 48 kHz, 256 kbps for stereo and 128 kbps for mono, converted once from the source; stereo sources keep stereo audio.
