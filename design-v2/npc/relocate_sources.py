#!/usr/bin/env python3
"""After BIBLE_v2.md or KEY_SCENES.md is edited, line numbers stored in characters.json / robots.json go stale.
This re-finds each quoted line in its source file and updates the stored line number. It never changes any text.
usage: python3 relocate_sources.py [--bible DIR_WITH_BIBLE_v2.md]   (default: ../bible, else ..)"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
bdir = None
if '--bible' in sys.argv: bdir = sys.argv[sys.argv.index('--bible') + 1]
for cand in ([bdir] if bdir else []) + [os.path.join(HERE, '..', 'bible'), os.path.join(HERE, '..')]:
    if cand and os.path.exists(os.path.join(cand, 'BIBLE_v2.md')): bdir = cand; break
files = {}
def lines_of(rel):
    name = os.path.basename(rel)
    if name not in files:
        p = os.path.join(bdir, name)
        files[name] = open(p, encoding='utf-8').read().split('\n') if os.path.exists(p) else None
    return files[name]
moved, missing, mapping = 0, [], {}
def fix(text, src):
    global moved
    if not (isinstance(src, dict) and str(src.get('file', '')).startswith('bible/') and isinstance(src.get('line'), int)): return
    L = lines_of(src['file'])
    if L is None: return
    ln = src['line']
    if 1 <= ln <= len(L) and text in L[ln - 1]: return
    hits = [i + 1 for i, s in enumerate(L) if text in s]
    if not hits: missing.append((src['file'], ln, text[:30])); return
    new = min(hits, key=lambda h: abs(h - ln))
    mapping[(src['file'], ln)] = new; src['line'] = new; moved += 1
def walk(o):
    if isinstance(o, dict):
        if isinstance(o.get('text'), str) and 'source' in o: fix(o['text'], o['source'])
        for v in o.values(): walk(v)
    elif isinstance(o, list):
        for v in o: walk(v)
def walk_refs(o):
    global moved
    if isinstance(o, dict):
        r = o.get('bible_ref')
        if isinstance(r, dict) and (r.get('file'), r.get('line')) in mapping:
            r['line'] = mapping[(r['file'], r['line'])]; moved += 1
        for v in o.values(): walk_refs(v)
    elif isinstance(o, list):
        for v in o: walk_refs(v)
for name in ('characters.json', 'robots.json'):
    p = os.path.join(HERE, name); d = json.load(open(p, encoding='utf-8'))
    walk(d); walk_refs(d)
    json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(f'updated {moved} line numbers; {len(missing)} quoted lines no longer found')
for m in missing: print('  NOT FOUND', m)
