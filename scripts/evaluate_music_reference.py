#!/usr/bin/env python3
"""Compare an ilyrics alignment result with timing extracted from a native Music screen recording.

  evaluate_music_reference.py BASELINE EXTRACT_DIR [--json]

BASELINE is an `ilyrics align` report (.json) or a TTML file (.ttml). EXTRACT_DIR is an output directory of
`scripts/extract_music_reference.swift` and holds chars.json (per-character timing), lines.csv, words.csv and
sync.json. Lines are matched in order by their text with whitespace and punctuation removed, so Japanese text is
compared character by character and is never split on spaces. A number written in digits on one side matches the
same number spelled out in letters on the other, because lyrics for alignment spell numerals out while Music may show
digits; nothing else is relaxed. Words are mapped onto reference characters by their position among the letters and
digits of the line.

Signed errors are `alignment - reference` in milliseconds, for line start, line end and word start. Each series is
reported raw and with its constant bias (the median signed error) removed. Both inputs are copyrighted, so keep
them under the git-ignored reference-private/ directory. Lyric text is read for matching and never printed.
"""
import argparse
import csv
import json
import re
import statistics
import sys
import unicodedata
import xml.etree.ElementTree as ET
from pathlib import Path

US = 1_000_000

# Synthetic, heuristic thresholds (not measured iOS 27 properties): the share of errors above these values.
THRESHOLDS_MS = (300, 500)
# Heuristic: the highest-error lines listed in the report.
WORST_COUNT = 6


def key_units(chars):
    """Indices (into `chars`) of the characters that enter the matching key, and the key itself.

    A unit is a letter or digit in NFC; whitespace, punctuation and underscores are left out. Each unit adds exactly
    one character to the key, so key positions and unit indices coincide.
    """
    indices, key = [], []
    for i, ch in enumerate(chars):
        ch = unicodedata.normalize('NFC', ch)
        if re.fullmatch(r'[^\W_]+', ch):
            lower = ch.lower()
            indices.append(i)
            key.append(lower if len(lower) == 1 else ch[0])
    return indices, ''.join(key)


def match_key(text):
    """Normalized matching key: lowercase letters and digits only, in NFC."""
    return key_units(list(unicodedata.normalize('NFC', text)))[1]


def numeral_map(digits_key, words_key):
    """Map positions of `words_key` onto `digits_key` when they differ only in numbers written as digits in the first
    and as letters in the second, or None. Each digit run must face at least one letter, and every letter of a
    spelled-out number maps to the first digit of its run."""
    if not re.search(r'\d', digits_key) or re.search(r'\d', words_key):
        return None
    parts = re.split(r'(\d+)', digits_key)
    pattern = ''.join('([^\\W\\d_]+)' if k % 2 else re.escape(part) for k, part in enumerate(parts))
    match = re.fullmatch(pattern, words_key)
    if not match:
        return None
    mapping, d, w = [], 0, 0
    for k, part in enumerate(parts):
        if k % 2:
            group = match.group(k // 2 + 1)
            mapping += [d] * len(group)
            w += len(group)
        else:
            mapping += list(range(d, d + len(part)))
            w += len(part)
        d += len(part)
    return mapping


def key_mapping(report_key, reference_key):
    """For each position of the report key, the matching position of the reference key, or None when the keys do
    not match. Equal keys map one to one; otherwise numerals written differently on the two sides are reconciled."""
    if report_key == reference_key:
        return list(range(len(report_key)))
    forward = numeral_map(reference_key, report_key)
    if forward is not None:
        return forward
    backward = numeral_map(report_key, reference_key)
    if backward is None:
        return None
    # Report digits face reference letters: a digit maps to the first letter of the spelled-out number.
    mapping = [None] * len(report_key)
    for ref_pos, rep_pos in enumerate(backward):
        if mapping[rep_pos] is None:
            mapping[rep_pos] = ref_pos
    return mapping


def summarize(values):
    """Metrics for signed errors in ms: n, bias (median), median |err|, p90 |err| and shares above thresholds."""
    if not values:
        return {'n': 0}
    a = sorted(abs(v) for v in values)
    p90 = a[min(len(a) - 1, int(round(0.9 * (len(a) - 1))))]
    result = {
        'n': len(a),
        'bias_ms': statistics.median(values),
        'median_abs_ms': statistics.median(a),
        'p90_abs_ms': p90,
    }
    for limit in THRESHOLDS_MS:
        result[f'share_over_{limit}_ms'] = sum(x > limit for x in a) / len(a)
    return result


def remove_bias(values):
    """Subtract the median so that only the spread around a constant offset remains."""
    if not values:
        return []
    m = statistics.median(values)
    return [x - m for x in values]


def utf16_prefix(text, units):
    """The part of text covering the first `units` UTF-16 code units."""
    return text.encode('utf-16-le')[: units * 2].decode('utf-16-le', errors='ignore')


def match_lines(report_lines, reference_lines):
    """Greedy in-order matching on normalized text. Returns (reference index, report line, reference line)."""
    pairs, j = [], 0
    reference_keys = [match_key(r['text']) for r in reference_lines]
    for line in report_lines:
        key = match_key(line['text'])
        k = j
        while k < len(reference_lines) and key_mapping(key, reference_keys[k]) is None:
            k += 1
        if k < len(reference_lines):
            pairs.append((k, line, reference_lines[k]))
            j = k + 1
    return pairs


def compute_errors(report_lines, reference_lines):
    """Signed errors in ms (alignment minus reference) and bookkeeping for the matched lines."""
    pairs = match_lines(report_lines, reference_lines)
    starts, ends, words, worst, status = [], [], [], [], {}
    for index, line, ref in pairs:
        status[line['status']] = status.get(line['status'], 0) + 1
        if line['status'] != 'aligned' or ref['start'] is None:
            continue
        a, b = (t / US for t in line['interval_us'])
        e_start = (a - ref['start']) * 1000
        starts.append(e_start)
        ends.append((b - ref['end']) * 1000)
        worst.append((abs(e_start), index + 1, round(e_start)))
        ref_units, ref_key = key_units([c['char'] for c in ref['chars']])
        mapping = key_mapping(match_key(line['text']), ref_key) or []
        for w in line.get('words') or line.get('proposal_words') or []:
            pos = len(match_key(utf16_prefix(line['text'], w['start_utf16'])))
            if pos < len(mapping) and mapping[pos] is not None and w.get('interval_us'):
                onset = ref['chars'][ref_units[mapping[pos]]]['onset']
                words.append((w['interval_us'][0] / US - onset) * 1000)
    return {
        'matched': len(pairs),
        'unmatched_report_lines': len(report_lines) - len(pairs),
        'status': status,
        'line_start': starts,
        'line_end': ends,
        'word_start': words,
        'worst': sorted(worst, reverse=True)[:WORST_COUNT],
    }


def build_result(report_lines, reference_lines):
    errors = compute_errors(report_lines, reference_lines)
    metrics = {}
    for name in ('line_start', 'line_end', 'word_start'):
        metrics[name] = summarize(errors[name])
    for name in ('line_start', 'word_start'):
        metrics[name + '_debiased'] = summarize(remove_bias(errors[name]))
    return {
        'report_lines': len(report_lines),
        'reference_lines': len(reference_lines),
        'matched': errors['matched'],
        'unmatched_report_lines': errors['unmatched_report_lines'],
        'status': errors['status'],
        'metrics': metrics,
        'worst_line_starts': [{'abs_ms': w[0], 'line': w[1], 'signed_ms': w[2]} for w in errors['worst']],
    }


def load_report(path):
    """Lines of an ilyrics report: text, status, interval_us and words with start_utf16."""
    report = json.loads(Path(path).read_text(encoding='utf-8'))
    # Reports written before the rename to iLyrics carry the former identifier.
    if report.get('format') not in ('ilyrics-alignment-report-1', 'ilyric-alignment-report-1'):
        raise SystemExit('Unsupported report format')
    return report['lines']


def parse_clock(value):
    """Seconds from a TTML time such as '12.5s' or '00:00:12.500'."""
    value = value.strip()
    if value.endswith('s'):
        return float(value[:-1])
    seconds = 0.0
    for part in value.split(':'):
        seconds = seconds * 60 + float(part)
    return seconds


def load_ttml(path):
    """Lines of a TTML file (paragraph times are absolute; span times are relative to the paragraph)."""
    lines = []
    for p in ET.parse(path).getroot().iter('{http://www.w3.org/ns/ttml}p'):
        begin, end = parse_clock(p.get('begin', '0s')), parse_clock(p.get('end', '0s'))
        text, words = '', []
        for span in p.iter('{http://www.w3.org/ns/ttml}span'):
            piece = span.text or ''
            if piece.strip() and span.get('begin') and span.get('end'):
                lead = len(piece) - len(piece.lstrip())
                start = begin + parse_clock(span.get('begin'))
                stop = begin + parse_clock(span.get('end'))
                words.append(
                    {
                        'start_utf16': len((text + piece[:lead]).encode('utf-16-le')) // 2,
                        'interval_us': [round(start * US), round(stop * US)],
                    }
                )
            text += piece
        lines.append(
            {
                'text': text.strip() or ''.join(p.itertext()).strip(),
                'status': 'aligned',
                'interval_us': [round(begin * US), round(end * US)],
                'words': words,
            }
        )
    return lines


def load_baseline(path):
    return load_ttml(path) if str(path).endswith('.ttml') else load_report(path)


def strip_background(text):
    """The lead text of an extracted line: parenthesized background vocals removed, as `ilyrics align` does."""
    return re.sub(r'\s*\([^()]*\)', '', text).strip()


def load_reference(directory):
    """Reference lines from chars.json, or from lines.csv (line timing only) when chars.json is absent."""
    directory = Path(directory)
    chars_path = directory / 'chars.json'
    if chars_path.exists():
        lines = []
        for entry in json.loads(chars_path.read_text(encoding='utf-8'))['lines']:
            chars = entry['chars']
            lines.append(
                {
                    'text': ''.join(c['char'] for c in chars),
                    'chars': chars,
                    'start': chars[0]['onset'] if chars else None,
                    'end': chars[-1]['full'] if chars else None,
                }
            )
        return lines
    with open(directory / 'lines.csv', encoding='utf-8', newline='') as handle:
        return [
            {
                # Background vocals are written in parentheses after the lead text; the report line holds the lead only.
                'text': strip_background(row['lyrics_line']),
                'chars': [],
                'start': float(row['start_time']),
                'end': float(row['end_time']),
            }
            for row in csv.DictReader(handle)
        ]


def load_offset(directory):
    """Recording-to-song offset in seconds from sync.json, or None."""
    path = Path(directory) / 'sync.json'
    if not path.exists():
        return None
    return json.loads(path.read_text(encoding='utf-8')).get('offset_seconds')


def tap_offset(sync):
    """Recording time of the play-to-pause button change, an alternative recording-to-song offset, or None.

    The extractor's label offset assumes the elapsed label shows floor(song time) without latency. In the recordings
    examined so far it places song time zero about 0.3 s before the play tap, which is impossible, so the tap is a
    tighter bound on playback start. It is still a lower bound: the delay from tap to audible output is unknown.
    """
    tap = sync.get('tap_play_to_pause_recording_time') or {}
    return tap.get('first_change')


def shift_reference(lines, delta):
    """Reference lines with every time moved by `delta` seconds."""
    def moved(value):
        return None if value is None else value + delta

    shifted = []
    for line in lines:
        chars = [dict(c, onset=moved(c.get('onset')), full=moved(c.get('full'))) for c in line['chars']]
        shifted.append(dict(line, chars=chars, start=moved(line['start']), end=moved(line['end'])))
    return shifted


def format_metrics(name, m):
    if not m.get('n'):
        return f'{name}: n=0'
    return (
        f"{name}: n={m['n']} bias(median signed)={m['bias_ms']:+.0f}ms "
        f"|err| median={m['median_abs_ms']:.0f}ms p90={m['p90_abs_ms']:.0f}ms "
        f">300ms={m['share_over_300_ms']:.1%} >500ms={m['share_over_500_ms']:.1%}"
    )


def format_text(result):
    out = [
        f"report lines {result['report_lines']}, reference lines {result['reference_lines']}, "
        f"matched {result['matched']}",
        f"status: {result['status']}",
    ]
    labels = {
        'line_start': 'line start',
        'line_end': 'line end',
        'word_start': 'word start',
        'line_start_debiased': 'line start (bias removed)',
        'word_start_debiased': 'word start (bias removed)',
    }
    for key, label in labels.items():
        out.append(format_metrics(label, result['metrics'][key]))
    worst = [(w['abs_ms'], w['line'], w['signed_ms']) for w in result['worst_line_starts']]
    out.append(f'worst line starts (|ms|, line, signed): {worst}')
    return '\n'.join(out)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('baseline', help='ilyrics alignment report (.json) or TTML (.ttml)')
    parser.add_argument('extract_dir', help='output directory of scripts/extract_music_reference.swift')
    parser.add_argument('--json', action='store_true', help='print the result as JSON')
    parser.add_argument(
        '--sync',
        choices=['label', 'tap'],
        default='label',
        help='recording-to-song offset: the elapsed label (default) or the play tap (see tap_offset)',
    )
    args = parser.parse_args(argv)
    reference = load_reference(args.extract_dir)
    offset = load_offset(args.extract_dir)
    if args.sync == 'tap':
        sync_path = Path(args.extract_dir) / 'sync.json'
        tap = tap_offset(json.loads(sync_path.read_text(encoding='utf-8'))) if sync_path.exists() else None
        if tap is None or offset is None:
            parser.error('--sync tap needs sync.json with the label offset and the play tap time')
        reference = shift_reference(reference, offset - tap)
        offset = tap
    result = build_result(load_baseline(args.baseline), reference)
    result['sync'] = args.sync
    if offset is not None:
        result['recording_offset_s'] = offset
    print(json.dumps(result, indent=2, sort_keys=True) if args.json else format_text(result))
    return 0


if __name__ == '__main__':
    sys.exit(main())
