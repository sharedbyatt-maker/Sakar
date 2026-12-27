"""Export multilingual review rows or score historical MY-TH CSVs offline."""
import csv
import json
from pathlib import Path
import sys
import unicodedata

def rows(columns=(0, 2)):
    root = Path(__file__).resolve().parents[1] / 'assets/data'
    for group in json.loads((root / 'patterns.json').read_text(encoding='utf8')):
        for template in group['templates']:
            for word in group['words']:
                yield [template[i].replace('@', word[i]) for i in columns]

def normalize(text):
    return ' '.join(unicodedata.normalize('NFC', text).split())

if __name__ == '__main__':
    corpus = list(rows())
    assert len(corpus) == len(set(x for x, _ in corpus)) == 900
    assert all(x and y and '@' not in x+y for x,y in corpus)
    if sys.argv[1:] == ['--live']:
        writer = csv.writer(sys.stdout)
        writer.writerow(['from','to','source','reference','mode','asr','translation','audio_ok',
                         'cutoff','end_to_audio_ms','review'])
        for column, code in enumerate(['en','th','ja','zh-Hans'], 1):
            examples = list(rows((0, column)))
            for n in range(50):
                my, foreign = examples[n * 17 % len(examples)]
                assert my and foreign and '@' not in my + foreign
                for mode in ('online','offline'):
                    writer.writerow(['my',code,my,foreign,mode] + ['']*6)
                    writer.writerow([code,'my',foreign,my,mode] + ['']*6)
    elif len(sys.argv) == 1:
        writer = csv.writer(sys.stdout)
        writer.writerow(['my','th_reference','online','offline','review'])
        for pair in corpus:
            writer.writerow(pair + ['', '', ''])
    else:
        with open(sys.argv[1], encoding='utf-8-sig') as src:
            results = list(csv.DictReader(src))
        if [(x['my'], x['th_reference']) for x in results] != list(map(tuple, corpus)):
            sys.exit('Corpus mismatch')
        for engine in ('online','offline'):
            done = [r for r in results if r[engine].strip()]
            exact = sum(normalize(r[engine]) == normalize(r['th_reference']) for r in done)
            print(engine, 'completed', len(done), 'exact matches', exact)
        print('Human reviews',sum(bool(r['review'].strip()) for r in results))
