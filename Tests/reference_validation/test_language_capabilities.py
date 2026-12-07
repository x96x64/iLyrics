"""Original synthetic controls for the multilingual capability table; no models, private corpus, or network."""
import copy
from pathlib import Path
import sys
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'scripts/reference_validation'))
from language_capabilities import FAMILIES, RTL, graphemes, load, script, scripts, units, validate


class LanguageCapabilityTests(unittest.TestCase):
    def setUp(self):
        self.table = load()
        self.entries = {e['code']: e for e in self.table['languages']}

    def test_table_is_consistent(self):
        self.assertEqual(validate(self.table), [])

    def test_current_support_matches_the_command_line(self):
        usable = {c for c, e in self.entries.items() if e['ilyrics_status'] in ('supported', 'experimental')}
        self.assertEqual(usable, {'en', 'ja', 'es', 'fr', 'de', 'it', 'pt'})
        self.assertEqual(self.entries['en']['ilyrics_status'], 'supported')
        self.assertEqual(self.entries['ja']['ilyrics_status'], 'experimental')
        for code in ('es', 'fr', 'de', 'it', 'pt'):
            self.assertEqual(self.entries[code]['ilyrics_status'], 'experimental')
            self.assertEqual(self.entries[code]['models'][0]['id'], 'facebook/wav2vec2-base-960h')

    def test_no_language_claims_confirmed_apple_sync_without_a_source(self):
        confirmed = {c for c, e in self.entries.items() if e['apple_word_sync']['evidence'] == 'confirmed'}
        self.assertEqual(confirmed, {'en'})

    def test_right_to_left_languages_are_flagged(self):
        rtl = {c for c, e in self.entries.items() if e['direction'] == 'rtl'}
        self.assertEqual(rtl, {c for c, e in self.entries.items() if e['script'] in RTL})
        self.assertEqual(rtl, {'ar', 'he'})

    def test_units_cover_the_fixture_without_whitespace(self):
        for code, entry in self.entries.items():
            with self.subTest(code=code):
                text = entry['fixture']['text']
                parts = units(text, entry['fill_unit'])
                self.assertTrue(parts)
                self.assertEqual(''.join(parts), ''.join(text.split()))
                self.assertFalse(any(p.isspace() or ' ' in p for p in parts))

    def test_script_detection(self):
        self.assertEqual(script('a'), 'Latin')
        self.assertEqual(script('é'), 'Latin')
        self.assertEqual(script('か'), 'Hiragana')
        self.assertEqual(script('ー'), 'Katakana')
        self.assertEqual(script('光'), 'Han')
        self.assertEqual(script('빛'), 'Hangul')
        self.assertEqual(script('ж'), 'Cyrillic')
        self.assertEqual(script('ض'), 'Arabic')
        self.assertEqual(script('ש'), 'Hebrew')
        self.assertIsNone(script(' '))
        self.assertIsNone(script('7'))
        self.assertEqual(scripts('Love 愛してる'), {'Latin', 'Han', 'Hiragana'})

    def test_graphemes_keep_marks_with_their_base(self):
        self.assertEqual(graphemes('éa'), ['é', 'a'])
        self.assertEqual(graphemes('क्षमा'), ['क्ष', 'मा'])
        self.assertEqual(graphemes('ਸ਼ਾਂਤ'), ['ਸ਼ਾਂ', 'ਤ'])
        self.assertEqual(graphemes('น้ำ'), ['น้ำ'])
        self.assertEqual(graphemes('👩‍🎤'), ['👩‍🎤'])
        self.assertEqual(graphemes('光の'), ['光', 'の'])

    def test_validation_reports_problems(self):
        broken = copy.deepcopy(self.table)
        ar = next(e for e in broken['languages'] if e['code'] == 'ar')
        ar['direction'] = 'ltr'
        ko = next(e for e in broken['languages'] if e['code'] == 'ko')
        ko['fixture']['text'] = 'plain latin text'
        ko['fixture']['synthetic'] = False
        es = next(e for e in broken['languages'] if e['code'] == 'es')
        es['apple_word_sync']['evidence'] = 'measured'
        broken['languages'].append(copy.deepcopy(broken['languages'][0]))
        problems = '\n'.join(validate(broken))
        for expected in ('ar: direction', 'ko: fixture must be', 'es: Apple word-sync', 'en: duplicate code'):
            self.assertIn(expected, problems)

    def test_unknown_fill_unit_is_rejected(self):
        with self.assertRaises(ValueError):
            units('text', 'syllable')

    def test_every_family_is_used(self):
        self.assertEqual({e['script'] for e in self.entries.values()}, set(FAMILIES))


if __name__ == '__main__':
    unittest.main()
