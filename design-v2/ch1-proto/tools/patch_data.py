#!/usr/bin/env python3
"""Rebuild data/ch1.json and data/nanbu_ch1_draft.json from the read-only originals plus the patch list
below. Every patch asserts the old value first, so a changed original makes this script stop.
DATA_ISSUES.md lists the same patches in prose. Usage:
    python3 tools/patch_data.py [STORY_CH1_JSON] [LAYOUT_CH1_JSON]
Defaults are the paths on the build machine; on the Mac pass ../story/ch1.json ../layout/nanbu_ch1_draft.json.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC_STORY = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/out/story/ch1.json'
SRC_LAYOUT = sys.argv[2] if len(sys.argv) > 2 else '/home/claude/out/layout/nanbu_ch1_draft.json'
MISSING = object()

# (file, path, old, new). Path elements: dict key, list index, or ('id', value) for "the entity with this id".
PATCHES = [
    ('ch1.json', ['clock_rate'], MISSING, 15),
    ('ch1.json', ['reads', 'active', 'available_from'], MISSING, '02:10'),
    ('ch1.json', ['talk', ('id', 'lu_heng'), 'appear'], MISSING, 'ending'),
    ('layout', ['entities', ('id', 'corr_b.heat_b0388_0210'), 'active_from_clock'], MISSING, '02:10'),
    ('layout', ['entities', ('id', 'lobby.lift_gate'), 'label'], MISSING, '乘电梯 · 14 层'),
    ('layout', ['entities', ('id', 'lobby.lift_gate'), 'exit_yaw_rad'], MISSING, 3.1416),
    ('layout', ['entities', ('id', 'lift_hall.lift_gate'), 'label'], MISSING, '乘电梯 · 大堂'),
    ('layout', ['entities', ('id', 'lift_hall.lift_gate'), 'exit_yaw_rad'], MISSING, -1.5708),
]


def walk(doc, path):
    cur = doc
    for p in path[:-1]:
        if isinstance(p, tuple):
            cur = next(x for x in cur if x.get(p[0]) == p[1])
        else:
            cur = cur[p]
    return cur, path[-1]


def apply(doc, which):
    n = 0
    for f, path, old, new in PATCHES:
        if f != which:
            continue
        parent, key = walk(doc, path)
        have = parent.get(key, MISSING) if isinstance(parent, dict) else parent[key]
        assert have == old, f'{which} {path}: expected {old!r}, found {have!r}'
        parent[key] = new
        n += 1
    return n


def main():
    story = json.load(open(SRC_STORY, encoding='utf-8'))
    layout = json.load(open(SRC_LAYOUT, encoding='utf-8'))
    a = apply(story, 'ch1.json')
    b = apply(layout, 'layout')
    os.makedirs(os.path.join(ROOT, 'data'), exist_ok=True)
    with open(os.path.join(ROOT, 'data', 'ch1.json'), 'w', encoding='utf-8') as fh:
        fh.write(json.dumps(story, ensure_ascii=False, indent=1))
    with open(os.path.join(ROOT, 'data', 'nanbu_ch1_draft.json'), 'w', encoding='utf-8') as fh:
        fh.write(json.dumps(layout, ensure_ascii=False, separators=(',', ':')))
    print(f'patched ch1.json: {a}, nanbu_ch1_draft.json: {b}')


if __name__ == '__main__':
    main()
