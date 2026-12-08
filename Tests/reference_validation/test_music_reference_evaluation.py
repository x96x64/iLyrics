import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
import evaluate_music_reference as ev

# Original synthetic fixtures; the texts are placeholders, not real lyrics.


def ref_line(text, onset, step=0.2):
    chars = [
        {'char': c, 'onset': onset + i * step, 'full': onset + i * step + 0.1} for i, c in enumerate(text)
    ]
    return {'text': text, 'chars': chars, 'start': chars[0]['onset'], 'end': chars[-1]['full']}


def report_line(text, start, end, words=(), status='aligned'):
    line = {'text': text, 'status': status, 'interval_us': [round(start * 1e6), round(end * 1e6)]}
    line['words'] = [
        {'start_utf16': s, 'length_utf16': 1, 'interval_us': [round(t * 1e6), round((t + 0.1) * 1e6)]}
        for s, t in words
    ]
    return line


class MetricTests(unittest.TestCase):
    def test_summarize(self):
        m = ev.summarize([-100, 0, 100, 200, 300])
        self.assertEqual((m['n'], m['bias_ms'], m['median_abs_ms']), (5, 100, 100))
        self.assertEqual(m['p90_abs_ms'], 300)
        self.assertAlmostEqual(m['share_over_300_ms'], 0.0)
        self.assertEqual(ev.summarize([])['n'], 0)

    def test_bias_removal(self):
        debiased = ev.remove_bias([510, 500, 490, 700])
        self.assertEqual(statistics_median(debiased), 0)
        self.assertEqual(ev.remove_bias([]), [])

    def test_threshold_share(self):
        m = ev.summarize([400, 400, 400, 1000])
        self.assertAlmostEqual(m['share_over_300_ms'], 1.0)
        self.assertAlmostEqual(m['share_over_500_ms'], 0.25)


def statistics_median(values):
    import statistics

    return statistics.median(values)


class SyncTests(unittest.TestCase):
    def test_tap_offset_and_shift(self):
        self.assertEqual(ev.tap_offset({'tap_play_to_pause_recording_time': {'first_change': 2.0}}), 2.0)
        self.assertIsNone(ev.tap_offset({}))
        lines = [{'text': 'ab', 'chars': [{'char': 'a', 'onset': 1.0, 'full': 1.2}], 'start': 1.0, 'end': 1.2}]
        shifted = ev.shift_reference(lines, -0.25)
        self.assertAlmostEqual(shifted[0]['start'], 0.75)
        self.assertAlmostEqual(shifted[0]['chars'][0]['full'], 0.95)
        self.assertEqual(lines[0]['start'], 1.0)


class MatchingTests(unittest.TestCase):
    def test_constant_bias_and_debiasing(self):
        refs = [ref_line('alpha beta', 1.0), ref_line('gamma', 5.0)]
        lines = [report_line('alpha beta', 1.5, 3.0), report_line('Gamma!', 5.5, 6.0)]
        result = ev.build_result(lines, refs)
        self.assertEqual(result['matched'], 2)
        self.assertAlmostEqual(result['metrics']['line_start']['bias_ms'], 500)
        self.assertAlmostEqual(result['metrics']['line_start_debiased']['median_abs_ms'], 0)

    def test_unmatched_and_non_aligned_lines(self):
        refs = [ref_line('one', 1.0), ref_line('two', 3.0)]
        lines = [
            report_line('one', 1.0, 2.0),
            report_line('absent', 2.0, 2.5),
            report_line('two', 3.0, 3.5, status='omitted'),
        ]
        result = ev.build_result(lines, refs)
        self.assertEqual(result['matched'], 2)
        self.assertEqual(result['unmatched_report_lines'], 1)
        self.assertEqual(result['status'], {'aligned': 1, 'omitted': 1})
        self.assertEqual(result['metrics']['line_start']['n'], 1)

    def test_matching_is_in_order(self):
        refs = [ref_line('aa', 1.0), ref_line('bb', 2.0)]
        pairs = ev.match_lines([report_line('bb', 2, 3), report_line('aa', 1, 2)], refs)
        self.assertEqual([p[0] for p in pairs], [1])

    def test_japanese_matches_by_character(self):
        refs = [ref_line('あいうえお', 2.0), ref_line('かきく', 6.0)]
        lines = [
            report_line('あい うえお', 2.3, 3.3, words=[(0, 2.3), (3, 2.7), (5, 3.1)]),
            report_line('かきく', 6.3, 7.0, words=[(0, 6.3)]),
        ]
        result = ev.build_result(lines, refs)
        self.assertEqual(result['matched'], 2)
        # Words map by position in the non-space stream: UTF-16 offsets 0, 3 and 5 of the spaced text are
        # characters 0, 2 and 4, then the first character of the second line. Reference onsets are 2.0, 2.4, 2.8 and 6.0.
        words = ev.compute_errors(lines, refs)['word_start']
        self.assertEqual([round(w) for w in words], [300, 300, 300, 300])

    def test_spelled_out_numerals_match_reference_digits(self):
        refs = [ref_line('Von 99 Ballons', 1.0)]
        lines = [report_line('Von neunundneunzig Ballons', 1.1, 4.0, words=[(0, 1.1), (4, 1.9), (19, 2.5)])]
        self.assertEqual(ev.build_result(lines, refs)['matched'], 1)
        # Reference onsets of V, the first 9 and B are 1.0, 1.8 and 2.4: every word starts 100 ms late.
        self.assertEqual([round(w) for w in ev.compute_errors(lines, refs)['word_start']], [100, 100, 100])

    def test_reference_numerals_spelled_out_match_report_digits(self):
        refs = [ref_line('dos mil veinte', 1.0)]
        lines = [report_line('2020', 1.0, 2.0, words=[(0, 1.3)])]
        self.assertEqual(ev.build_result(lines, refs)['matched'], 1)
        self.assertEqual([round(w) for w in ev.compute_errors(lines, refs)['word_start']], [300])

    def test_numeral_matching_does_not_relax_other_text(self):
        for report_text in ('Von Ballons', 'Von zwei Ballone', 'Von 98 Ballons', 'Vom neunzig Ballons'):
            with self.subTest(report_text=report_text):
                self.assertIsNone(ev.key_mapping(ev.match_key(report_text), ev.match_key('Von 99 Ballons')))
        self.assertIsNone(ev.key_mapping(ev.match_key('neun Ballons'), ev.match_key('Ballons')))

    def test_keys_are_nfc_normalized(self):
        self.assertEqual(ev.match_key('Cafe\u0301, ole!'), ev.match_key('Café ole'))
        self.assertNotEqual(ev.match_key('Café'), ev.match_key('Cafe'))

    def test_utf16_offsets_with_astral_characters(self):
        self.assertEqual(ev.utf16_prefix('a\U0001f600b', 3), 'a\U0001f600')
        self.assertEqual(ev.utf16_prefix('ab', 1), 'a')

    def test_background_vocals_are_not_part_of_the_reference_text(self):
        self.assertEqual(ev.strip_background('To be, or not to be? (that is the question)'), 'To be, or not to be?')
        self.assertEqual(ev.strip_background('Plain line'), 'Plain line')
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / 'lines.csv').write_text(
                'start_time,end_time,lyrics_line\n1.0,2.0,"Lead line (background, words)"\n', encoding='utf-8'
            )
            lines = ev.load_reference(tmp)
        self.assertEqual(lines[0]['text'], 'Lead line')
        report = [{'text': 'Lead line', 'status': 'aligned', 'interval_us': [1_000_000, 2_000_000]}]
        self.assertEqual(len(ev.match_lines(report, lines)), 1)

    def test_ttml_loading(self):
        ttml = (
            '<tt xmlns="http://www.w3.org/ns/ttml"><body><div>'
            '<p begin="10s" end="12s"><span begin="0s" end="0.5s">ab </span>'
            '<span begin="1s" end="1.5s">cd</span></p></div></body></tt>'
        )
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'x.ttml'
            path.write_text(ttml, encoding='utf-8')
            lines = ev.load_baseline(str(path))
        self.assertEqual(lines[0]['text'], 'ab cd')
        self.assertEqual(lines[0]['interval_us'], [10_000_000, 12_000_000])
        self.assertEqual([w['start_utf16'] for w in lines[0]['words']], [0, 3])
        self.assertEqual(lines[0]['words'][1]['interval_us'], [11_000_000, 11_500_000])

    def test_cli_json(self):
        refs = [ref_line('xyz', 1.0)]
        report = {'format': 'ilyrics-alignment-report-1', 'lines': [report_line('xyz', 1.2, 1.7)]}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'extract').mkdir()
            (root / 'extract' / 'chars.json').write_text(json.dumps({'lines': [{'chars': refs[0]['chars']}]}))
            (root / 'report.json').write_text(json.dumps(report))
            done = subprocess.run(
                [sys.executable, '-I', str(ROOT / 'scripts/evaluate_music_reference.py'),
                 str(root / 'report.json'), str(root / 'extract'), '--json'],
                capture_output=True, text=True, check=True,
            )
        self.assertEqual(json.loads(done.stdout)['matched'], 1)


class ExtractorSelfTest(unittest.TestCase):
    @unittest.skipUnless(shutil.which('swift') and sys.platform == 'darwin', 'swift on macOS is required')
    def test_swift_self_test(self):
        done = subprocess.run(
            ['swift', str(ROOT / 'scripts/extract_music_reference.swift'), '--self-test'],
            capture_output=True, text=True, timeout=600,
        )
        self.assertEqual(done.returncode, 0, done.stderr[-500:])
        self.assertIn('self-test passed', done.stdout)


if __name__ == '__main__':
    unittest.main()
