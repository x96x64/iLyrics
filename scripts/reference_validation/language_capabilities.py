"""Language capability table and script-level text helpers for multilingual word-fill planning.

The table in language_capabilities.json is planning data, not runtime configuration. The helpers
use only the Python standard library. Grapheme segmentation here approximates Unicode extended
grapheme clusters (UAX #29) and is meant for fixtures and diagnostics, not for production layout.
"""
import json
from pathlib import Path
import unicodedata

TABLE = Path(__file__).with_name('language_capabilities.json')
SCHEMA = 'ilyrics.language-capabilities.v1'
FAMILIES = {
    'Latin': {'Latin'}, 'Japanese': {'Hiragana', 'Katakana', 'Han'}, 'Han': {'Han'}, 'Hangul': {'Hangul'},
    'Cyrillic': {'Cyrillic'}, 'Arabic': {'Arabic'}, 'Hebrew': {'Hebrew'}, 'Devanagari': {'Devanagari'},
    'Gurmukhi': {'Gurmukhi'}, 'Thai': {'Thai'},
}
RTL = {'Arabic', 'Hebrew'}
_PREFIXES = (('CJK ', 'Han'), ('HIRAGANA', 'Hiragana'), ('KATAKANA', 'Katakana'), ('HANGUL', 'Hangul'))
_JOINERS = {'‌', '‍'}


def load(path=TABLE):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def script(ch):
    """Return the script of a letter from its Unicode name, or None for marks, digits, spaces and punctuation."""
    if not unicodedata.category(ch).startswith('L'):
        return None
    name = unicodedata.name(ch, '')
    for prefix, value in _PREFIXES:
        if name.startswith(prefix):
            return value
    if ch == 'ー':
        return 'Katakana'
    first = name.split(' ')[0].title()
    return first if first in {s for f in FAMILIES.values() for s in f} else 'Other'


def scripts(text):
    return {s for s in map(script, text) if s}


def graphemes(text):
    """Approximate grapheme clusters: a base followed by combining marks, joiners and virama-joined bases."""
    out = []
    for ch in text:
        cat = unicodedata.category(ch)
        after_joiner = bool(out) and out[-1][-1] in _JOINERS and not ch.isspace()
        after_virama = bool(out) and out[-1][-1] != ch and _virama(out[-1][-1]) and cat.startswith('L')
        if out and (cat in ('Mn', 'Mc', 'Me') or ch in _JOINERS or ch in _SPACING_AM or after_joiner or after_virama):
            out[-1] += ch
        else:
            out.append(ch)
    return out


# Thai SARA AM and Lao AM are letters by category but SpacingMark in UAX #29.
_SPACING_AM = {'\u0e33', '\u0eb3'}


def _virama(ch):
    return unicodedata.combining(ch) == 9


def units(text, fill_unit):
    """Split one line into fill units; whitespace is never part of a unit."""
    if fill_unit == 'word':
        return text.split()
    if fill_unit == 'grapheme':
        return [g for g in graphemes(text) if not g.isspace()]
    raise ValueError(f'unknown fill unit {fill_unit!r}')


def validate(table):
    """Return a list of problems; an empty list means the table is consistent."""
    problems = []
    if table.get('schema') != SCHEMA:
        problems.append(f'schema is {table.get("schema")!r}, expected {SCHEMA!r}')
    seen = set()
    for entry in table.get('languages', []):
        code = entry.get('code', '?')
        if code in seen:
            problems.append(f'{code}: duplicate code')
        seen.add(code)
        for field, allowed in (('fill_unit', 'fill_units'), ('segmentation', 'segmentations'),
                               ('ilyrics_status', 'statuses')):
            if entry.get(field) not in table[allowed]:
                problems.append(f'{code}: {field} {entry.get(field)!r} is not one of {table[allowed]}')
        evidence = entry.get('apple_word_sync', {})
        if evidence.get('evidence') not in table['evidence_classes'] or not evidence.get('source'):
            problems.append(f'{code}: Apple word-sync evidence needs a valid class and a source')
        family = entry.get('script')
        if family not in FAMILIES:
            problems.append(f'{code}: unknown script family {family!r}')
            continue
        expected = 'rtl' if family in RTL else 'ltr'
        if entry.get('direction') != expected:
            problems.append(f'{code}: direction {entry.get("direction")!r}, expected {expected!r}')
        for model in entry.get('models', []):
            if not all(model.get(k) for k in ('id', 'license', 'status')):
                problems.append(f'{code}: model entries need id, license and status')
        fixture = entry.get('fixture', {})
        if fixture.get('synthetic') is not True or not fixture.get('text'):
            problems.append(f'{code}: fixture must be non-empty and labeled synthetic')
            continue
        found = scripts(fixture['text'])
        if not found or not found <= FAMILIES[family]:
            problems.append(f'{code}: fixture scripts {sorted(found)} do not belong to {family}')
        if entry['ilyrics_status'] in ('supported', 'experimental') and not entry.get('models'):
            problems.append(f'{code}: a usable language needs a model entry')
    return problems


if __name__ == '__main__':
    import sys
    issues = validate(load())
    print('\n'.join(issues) or 'language capability table is consistent')
    sys.exit(1 if issues else 0)
