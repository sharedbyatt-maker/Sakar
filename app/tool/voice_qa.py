"""Check every generated phrase and summarize real device reviews by route and mode."""
import csv
from collections import defaultdict
from math import ceil
from pathlib import Path
import re
import sys
import json
from benchmark import rows, normalize

CODES = ('my', 'en', 'th', 'ja', 'zh-Hans')
SCRIPTS = (r'[\u1000-\u102a]', '[a-zA-Z]', r'[\u0e01-\u0e4e]',
           r'[\u3041-\u30ff]', r'[\u3400-\u9fff]')


def corpus():
    path = Path(__file__).resolve().parents[1] / 'assets/data/patterns.json'
    for group in json.loads(path.read_text(encoding='utf8')):
        for key, slots in [('templates', 1), ('words', 0)]:
            for item in group[key]:
                if len(item) != len(CODES) or any(t.count('@') != slots for t in item):
                    raise ValueError(f"Invalid {key} entry in {group['title']}")
    examples = list(rows(range(5)))
    if len(examples) != 900:
        raise ValueError('Unexpected expansion count')
    for i, code in enumerate(CODES):
        seen = set()
        for n, row in enumerate(examples, 1):
            phrase = normalize(row[i])
            if (not re.search(SCRIPTS[i], phrase) or '@' in phrase or '\ufffd' in phrase
                    or phrase in seen or phrase != row[i].strip()):
                raise ValueError(f'Check {code} phrase {n}: {row[i]}')
            seen.add(phrase)
    return examples


def percentile(values, q):
    return sorted(values)[ceil(len(values) * q) - 1] if values else ''


def summarize(source, writer):
    actual = list(csv.DictReader(source))
    expected = set()
    examples = corpus()
    for i, code in enumerate(CODES[1:], 1):
        for n in range(50):
            row = examples[n * 17 % len(examples)]
            for mode in ('online', 'offline'):
                expected.add(('my', code, row[0], row[i], mode))
                expected.add((code, 'my', row[i], row[0], mode))
    groups = defaultdict(list)
    for row in actual:
        key = tuple(row[k] for k in ('from', 'to', 'source', 'reference', 'mode'))
        if key not in expected:
            raise ValueError('Duplicate or unexpected prompt')
        expected.remove(key)
        for field in ('cutoff', 'audio_ok', 'review'):
            if row[field] not in ('', 'yes', 'no'):
                raise ValueError('Use yes, no or blank for ' + field)
        if row['end_to_audio_ms'] and not row['end_to_audio_ms'].isdigit():
            raise ValueError('Latency must be a nonnegative integer in milliseconds')
        groups[key[0], key[1], key[4]].append(row)
    if expected:
        raise ValueError('Incomplete matrix')
    writer.writerow(['from','to','mode','prompts','translated','reviewed','meaning_ok',
                     'cutoff_checked','cutoffs','audio_checked','audio_ok','asr_checked',
                     'asr_exact','timed','p50_ms','p95_ms'])
    for key, sample in sorted(groups.items()):
        delays = [int(r['end_to_audio_ms']) for r in sample if r['end_to_audio_ms']]
        def count(field, value=None):
            return sum(bool(r[field].strip()) if value is None else r[field] == value for r in sample)
        writer.writerow([*key, len(sample), count('translation'), count('review'),
                         count('review','yes'), count('cutoff'), count('cutoff','yes'),
                         count('audio_ok'), count('audio_ok','yes'), count('asr'),
                         sum(normalize(r['asr']) == normalize(r['source']) for r in sample),
                         len(delays), percentile(delays,.5), percentile(delays,.95)])


if __name__ == '__main__':
    out = csv.writer(sys.stdout)
    if len(sys.argv) == 1:
        out.writerow(['id', *CODES, *['review_' + code for code in CODES]])
        for n, row in enumerate(corpus(), 1):
            out.writerow([n, *row, *[''] * 5])
    else:
        with open(sys.argv[1], encoding='utf-8-sig', newline='') as f:
            summarize(f, out)
