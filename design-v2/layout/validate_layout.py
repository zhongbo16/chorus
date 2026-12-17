#!/usr/bin/env python3
"""Validate nanbu_ch0.json (plain python 3, stdlib only).

Usage:  python3 validate_layout.py [CHORUS_ROOT]
        CHORUS_ROOT defaults to $CHORUS_ROOT or /mnt/user-data/uploads/chorus (must contain src/ and godot/story/ch0.json)

Checks
  1. JSON Schema (nanbu_ch0.schema.json) -- a small built-in validator for the subset of draft 2020-12 the schema uses
  2. ids unique
  3. all numbers finite
  4. meta.counts_by_type / totals agree with the entities
  5. every reading / talk / look point (and spawn, stack targets) in ch0.json has a matching entry within 0.01 m
  6. robot spawns / waypoints equal the robots.add(...) calls parsed from src/main.js (and match ch0.json up to cyclic order)
  7. world.js POS constants agree with the entries
  8. per-source-line, per-type entity counts equal what world.js really creates. The expected numbers are derived from the
     source TEXT (regex on builder calls + re-implemented loop arithmetic, see MODEL below), not from the JSON.
  9. collision total (mesh colliders + addBox) equals the count derived from the source text
Prints PASS/FAIL per check; exit code 1 if any check fails.
"""
import json, math, os, re, sys, collections

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('CHORUS_ROOT', '/mnt/user-data/uploads/chorus')
RESULTS = []


def check(name, ok, detail=''):
    RESULTS.append(ok)
    print(('PASS' if ok else 'FAIL') + '  ' + name + (('  -- ' + detail) if (detail and not ok) else ''))
    return ok


def warn(msg):
    print('WARN  ' + msg)


# ----------------------------------------------------------------------------------------------- mini JSON-Schema
class SchemaError(Exception):
    pass


def _type_ok(v, t):
    if t == 'object': return isinstance(v, dict)
    if t == 'array': return isinstance(v, list)
    if t == 'string': return isinstance(v, str)
    if t == 'boolean': return isinstance(v, bool)
    if t == 'null': return v is None
    if t == 'integer': return isinstance(v, int) and not isinstance(v, bool)
    if t == 'number': return isinstance(v, (int, float)) and not isinstance(v, bool)
    raise SchemaError('unknown type ' + t)


def validate(v, sch, root, path, errs):
    if '$ref' in sch:
        ref = sch['$ref']
        assert ref.startswith('#/'), ref
        node = root
        for part in ref[2:].split('/'):
            node = node[part]
        return validate(v, node, root, path, errs)
    if 'type' in sch:
        ts = sch['type'] if isinstance(sch['type'], list) else [sch['type']]
        if not any(_type_ok(v, t) for t in ts):
            errs.append(f'{path}: expected {ts}, got {type(v).__name__}')
            return
    if 'const' in sch and v != sch['const']:
        errs.append(f'{path}: expected const {sch["const"]!r}, got {v!r}')
    if 'enum' in sch and v not in sch['enum']:
        errs.append(f'{path}: {v!r} not in enum')
    if isinstance(v, str):
        if 'minLength' in sch and len(v) < sch['minLength']: errs.append(f'{path}: too short')
        if 'pattern' in sch and not re.search(sch['pattern'], v): errs.append(f'{path}: {v!r} !~ {sch["pattern"]}')
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        if 'minimum' in sch and v < sch['minimum']: errs.append(f'{path}: {v} < minimum')
        if 'maximum' in sch and v > sch['maximum']: errs.append(f'{path}: {v} > maximum')
    if isinstance(v, list):
        if 'minItems' in sch and len(v) < sch['minItems']: errs.append(f'{path}: fewer than {sch["minItems"]} items')
        if 'maxItems' in sch and len(v) > sch['maxItems']: errs.append(f'{path}: more than {sch["maxItems"]} items')
        if 'items' in sch:
            for i, it in enumerate(v):
                validate(it, sch['items'], root, f'{path}[{i}]', errs)
    if isinstance(v, dict):
        for r in sch.get('required', []):
            if r not in v: errs.append(f'{path}: missing required "{r}"')
        props = sch.get('properties', {})
        for k, val in v.items():
            if k in props:
                validate(val, props[k], root, f'{path}.{k}', errs)
            else:
                ap = sch.get('additionalProperties', True)
                if ap is False: errs.append(f'{path}: unexpected property "{k}"')
                elif isinstance(ap, dict): validate(val, ap, root, f'{path}.{k}', errs)
    for sub in sch.get('allOf', []):
        validate(v, sub, root, path, errs)
    if 'if' in sch:
        e2 = []
        validate(v, sch['if'], root, path, e2)
        if not e2:
            if 'then' in sch: validate(v, sch['then'], root, path, errs)
        elif 'else' in sch:
            validate(v, sch['else'], root, path, errs)


def walk_numbers(o, path=''):
    if isinstance(o, bool): return
    if isinstance(o, (int, float)):
        yield path, o
    elif isinstance(o, dict):
        for k, v in o.items(): yield from walk_numbers(v, f'{path}.{k}')
    elif isinstance(o, list):
        for i, v in enumerate(o): yield from walk_numbers(v, f'{path}[{i}]')


def near(a, b, tol=0.01):
    return len(a) == len(b) and all(abs(x - y) <= tol for x, y in zip(a, b))


# ----------------------------------------------------------------------------------------------- load
def _reject_const(c):
    raise ValueError('non-finite constant ' + c)


try:
    layout = json.load(open(os.path.join(HERE, 'nanbu_ch0.json'), encoding='utf-8'), parse_constant=_reject_const)
except ValueError as ex:
    print('FAIL  3 all numbers finite / valid JSON  -- ' + str(ex))
    sys.exit(1)
schema = json.load(open(os.path.join(HERE, 'nanbu_ch0.schema.json'), encoding='utf-8'))
ch0 = json.load(open(os.path.join(ROOT, 'godot/story/ch0.json'), encoding='utf-8'))
WORLD = open(os.path.join(ROOT, 'src/world.js'), encoding='utf-8').read()
MAIN = open(os.path.join(ROOT, 'src/main.js'), encoding='utf-8').read()
WL = [''] + WORLD.split('\n')  # 1-based lines
ents = layout['entities']
meta = layout['meta']
by_id = {}

# 1 schema
errs = []
validate(layout, schema, schema, '$', errs)
check('1 schema validation', not errs, '; '.join(errs[:6]) + (f' (+{len(errs) - 6} more)' if len(errs) > 6 else ''))

# 2 unique ids
ids = [e.get('id') for e in ents]
dups = [i for i, c in collections.Counter(ids).items() if c > 1]
check('2 ids unique', not dups, f'duplicates: {dups[:5]}')
by_id = {e['id']: e for e in ents if 'id' in e}
refs_bad = []
for e in ents:
    for k in ('anchor', 'path_ref', 'spawn_ref'):
        if k in e and e[k] not in by_id: refs_bad.append((e['id'], k, e[k]))
check('2b references (anchor / path_ref / spawn_ref) resolve to existing ids', not refs_bad, str(refs_bad[:4]))

# 3 finite
bad = [(p, v) for p, v in walk_numbers(layout) if not math.isfinite(v)]
check('3 all numbers finite', not bad, str(bad[:4]))

# 4 meta counts
cnt = collections.Counter(e['type'] for e in ents)
check('4a meta.counts_by_type equals entities', dict(cnt) == meta['counts_by_type'], f'{dict(cnt)} vs {meta["counts_by_type"]}')
check('4b meta.entity_total', meta['entity_total'] == len(ents))
check('4c meta.zones', sorted({e['zone'] for e in ents}) == meta['zones'])
check('4d meta.collision_total', meta['collision_total'] == sum(1 for e in ents if 'collide' in e))
check('4e meta.waypoint_total', meta['waypoint_total'] == sum(len(e['points']) for e in ents if e['type'] == 'waypoint_path'))
check('4f meta.instance_total', meta['instance_total'] == sum(e['count'] for e in ents if e['type'] in ('instanced_prop', 'scatter')))
check('4g instance arrays match their count', all(len(e['instances']) == e['count'] for e in ents if e['type'] == 'instanced_prop'))

# 5 ch0.json points
def pos_of(i):
    return by_id[i]['pos'] if i in by_id else None

def match_points(label, items, mk_id, extra=None):
    bad = []
    for it in items:
        eid = mk_id(it)
        e = by_id.get(eid)
        if e is None or not near(e['pos'], it['pos']):
            bad.append((eid, e and e['pos'], it['pos']))
        elif extra and not extra(e, it):
            bad.append((eid, 'field mismatch'))
    check(f'5 {label}: {len(items)} ch0.json entries match within 0.01 m', not bad, str(bad[:3]))

zone_read = {'terminal': 'hawker', 'cabinet': 'cable_enclosure', 'buoy': 'seawall'}
match_points('reading_point', [{'key': k, **v} for k, v in ch0['reads'].items()], lambda it: f'{zone_read[it["key"]]}.read_{it["key"]}',
             lambda e, it: e['type'] == 'reading_point' and near(e['check_pos'], it['check']) and abs(e['hold_s'] - it['hold']) < 1e-9 and abs(e['brain_heat'] - it['heat']) < 1e-9)
zone_talk = {'tan': 'hawker', 'faiz': 'road', 'auntie': 'hdb47'}
match_points('talk_point', ch0['talk'], lambda it: f'{zone_talk[it["id"]]}.talk_{it["id"]}',
             lambda e, it: e['type'] == 'talk_point' and abs(e['radius_m'] - it['r']) < 1e-9 and e['lines'] == it['lines'])
zone_look = {'board': 'promenade', 'sign': 'hawker', 'hoarding': 'boundary', 'wake': 'hdb47'}
match_points('look_point', ch0['look'], lambda it: f'{zone_look[it["id"]]}.look_{it["id"]}',
             lambda e, it: e['type'] == 'look_point' and abs(e['radius_m'] - it['r']) < 1e-9)
st = ch0['stack']
e = by_id.get('north_shore.look_stack')
ok = bool(e) and near(e['pos'], st['pos']) and len(e['targets']) == len(st['targets']) and all(near(a, b) for a, b in zip(e['targets'], st['targets']))
check('5 stack look target (pos + targets) matches ch0.json', ok)
e = by_id.get('hdb47.player_spawn')
check('5 player_spawn matches ch0.json spawn', bool(e) and near(e['pos'], ch0['spawn']['pos']) and abs(e['yaw_rad'] - ch0['spawn']['yaw']) < 0.01)
# world.js POS constants
pos_src = {}
for m in re.finditer(r'^\s*(\w+):\s*new THREE\.Vector3\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)', WORLD, re.M):
    pos_src[m.group(1)] = [float(m.group(2)), float(m.group(3)), float(m.group(4))]
sp = re.search(r'spawn:\s*\{\s*x:\s*([-\d.]+),\s*y:\s*([-\d.]+),\s*z:\s*([-\d.]+),\s*yaw:\s*([-\d.]+)', WORLD)
key_to_id = {'terminal': 'hawker.read_terminal', 'cabinet': 'cable_enclosure.read_cabinet', 'buoyPort': 'seawall.read_buoy', 'tan': 'hawker.talk_tan',
             'faiz': 'road.talk_faiz', 'auntie': 'hdb47.talk_auntie', 'board': 'promenade.look_board', 'sign': 'hawker.look_sign',
             'hoarding': 'road.look_hoarding'.replace('road', 'boundary'), 'wake': 'hdb47.look_wake', 'plant': 'north_shore.marker_plant',
             'westDC': 'north_shore.marker_west_dc', 'eastDC': 'north_shore.marker_east_dc'}
bad = [(k, v, pos_of(key_to_id[k])) for k, v in pos_src.items() if k not in key_to_id or not near(v, pos_of(key_to_id[k]) or [9e9] * 3)]
check(f'5 world.js POS ({len(pos_src)} vectors + spawn) equals layout entries', not bad and sp is not None and near([float(sp.group(i)) for i in (1, 2, 3)], by_id['hdb47.player_spawn']['pos']), str(bad[:3]))
n_pos = len(pos_src) + 1
n_marker = n_pos - 1 - len(ch0['reads']) - len(ch0['talk']) - len(ch0['look'])
check('5 marker count = POS entries not covered by reading/talk/look/spawn', cnt['marker'] == n_marker, f'{cnt["marker"]} vs {n_marker}')

# 6 robots
calls = re.findall(r"robots\.add\('(\w+)',\s*(\[\[.*?\]\])\s*(?:,\s*(\{.*?\}))?\);", MAIN)
paths = [e for e in ents if e['type'] == 'waypoint_path']
spawns = [e for e in ents if e['type'] == 'robot_spawn']
ok = len(calls) == len(paths) == len(spawns)
check(f'6a robot_spawn / waypoint_path counts equal robots.add() calls in main.js ({len(calls)})', ok, f'{len(calls)} / {len(spawns)} / {len(paths)}')
bad = []
for (typ, ps, _), sp_e, pa in zip(calls, spawns, paths):
    pts = json.loads(ps)
    got = [[p['pos'][0], p['pos'][2]] + ([p['look_yaw_rad']] if 'look_yaw_rad' in p else []) for p in pa['points']]
    if pa['robot_type'] != typ or got != pts or not near(sp_e['pos'], [pts[0][0], 0, pts[0][1]]):
        bad.append((typ, pts, got))
check('6b waypoints equal main.js literals (order, x, z, look yaw)', not bad, str(bad[:2]))
check('6c waypoint count total', meta['waypoint_total'] == sum(len(json.loads(c[1])) for c in calls))
# ch0.json spawns: compare as cyclic sequences (prototype main.js is authoritative)
def canon(seq):
    seq = [tuple(p) for p in seq]
    n = len(seq)
    return min(tuple(seq[i:] + seq[:i]) for i in range(n)) if n else ()
bad = []
for c, s0 in zip(calls, ch0['robots']['spawns']):
    a, b = json.loads(c[1]), s0['path']
    if s0['type'] != c[0] or canon(a) != canon(b):
        bad.append((c[0], a, b))
check('6d ch0.json robots.spawns equal main.js paths up to cyclic start', not bad, str(bad[:1]))
for c, s0 in zip(calls, ch0['robots']['spawns']):
    if json.loads(c[1])[0] != s0['path'][0]:
        warn(f'ch0.json robots.spawns "{s0["type"]}" starts at {s0["path"][0]} but main.js starts at {json.loads(c[1])[0]} (same cycle, different start waypoint); layout follows main.js')

# 8 / 9 expected counts from world.js text ---------------------------------------------------------------
def line(n):
    return WL[n]

def _list_start(s):
    """index of the '[' that opens the iterated literal (after ' of ' if the line is a for-of, else the first '[')"""
    return s.index(' of [') + 4 if ' of [' in s else s.index('[')

def list_items(s):
    """top-level elements of the iterated [...] literal in s, as raw strings"""
    i = _list_start(s)
    depth = 0; cur = ''; out = []
    for ch in s[i:]:
        if ch == '[':
            depth += 1
            if depth == 1: continue
        elif ch == ']':
            depth -= 1
            if depth == 0:
                if cur.strip(): out.append(cur.strip())
                break
        elif ch == ',' and depth == 1:
            out.append(cur.strip()); cur = ''; continue
        cur += ch
    return out

def count_top_items(s):
    return len(list_items(s))

def frange(a, op, b, step):
    n = 0; x = a
    cmp = {'<': lambda p, q: p < q, '<=': lambda p, q: p <= q, '>': lambda p, q: p > q, '>=': lambda p, q: p >= q}[op]
    while cmp(x, b):
        n += 1; x += step
        if n > 100000: raise RuntimeError('runaway loop')
    return n

def loops(s):
    """product of the iteration counts of every simple for-loop header on the string s.
       supports  for (const|let PATTERN of [list])   and   for (let v = a; v OP b [&& cap]; v += k | v -= k | v++)
       (the `&& di < 60` cap of the dash loops is applied by the caller)"""
    prod = 1
    pos = 0
    while True:
        i = s.find('for (', pos)
        if i < 0: break
        j = i + 5; depth = 1
        while depth:
            depth += {'(': 1, ')': -1}.get(s[j], 0); j += 1
        hdr = s[i + 5:j - 1]
        pos = j
        if ' of ' in hdr:
            prod *= len(list_items(hdr))
        else:
            parts = [p.strip() for p in hdr.split(';')]
            m0 = re.match(r'(?:let|const) \w+ = ([-\d.]+)$', parts[0])
            m1 = re.match(r'\w+ ([<>]=?) ([-\d.]+)', parts[1])
            m2 = re.match(r'\w+ (\+=|-=) ([\d.]+)$|\w+(\+\+)$', parts[2])
            a = float(m0.group(1)); op = m1.group(1); b = float(m1.group(2))
            step = 1.0 if m2.group(3) else (float(m2.group(2)) if m2.group(1) == '+=' else -float(m2.group(2)))
            prod *= frange(a, op, b, step)
    return prod

def js_round(x):
    return math.floor(x + 0.5)  # JS Math.round rounds .5 up; python round() is banker's

EXP = collections.Counter()      # (line, type) -> n entities
COLL = [0]                       # expected number of colliders (mesh + addBox)
GUARD_FAIL = []


def S(n, guard, typ, count, collides=False):
    """Model row: world.js line n (must contain `guard`) creates `count` entities of `typ`; if collides, each also has a collider."""
    if guard not in line(n):
        GUARD_FAIL.append((n, guard, line(n).strip()[:60]))
        return
    if count:
        EXP[(n, typ)] += count
        if collides: COLL[0] += count

def box_collides(n, nth_box=0):
    """True if the nth `box(` call on line n does not carry `collide: false`."""
    calls_ = [m.start() for m in re.finditer(r'(?<![\w.])box\(', line(n))]
    seg = line(n)[calls_[nth_box]:]
    nxt = seg.find('box(', 5)
    seg = seg if nxt < 0 else seg[:nxt]
    return 'collide: false' not in seg

def B(n, guard, typ, count, nth_box=0):
    S(n, guard, typ, count, collides=box_collides(n, nth_box))

# ---- MODEL: what world.js creates, line by line --------------------------------------------------------
S(75, 'SphereGeometry(2600', 'sky', 1)
S(90, 'flat(420, 300', 'ground', 1); S(91, 'flat(420, 10', 'ground', 1)
B(92, 'box(82,', 'ground', 1); B(93, 'box(55,', 'ground', 1)
S(95, 'new THREE.InstancedMesh(dashGeo', 'instanced_prop', 1)
B(100, 'zebra', 'ground', loops(line(100)))
S(103, 'flat(1.5 + pr()', 'scatter', 1)                       # 26 puddles are one scatter entry (positions come from TX.rng(7), not available)
S(112, 'const sea = add(seaGeo', 'sea', 1)
seg_n = loops(line(117))                                      # seawall segments: for (const [xa, xb] of [[-110,30],[44,110]])
B(119, 'box(w, 2.9, 1', 'prop', seg_n); B(120, 'box(w, 0.06', 'prop', seg_n); B(121, 'box(w, 0.05', 'prop', seg_n)
S(122, 'addBox(xa, 0.9', 'collider', seg_n, collides=True)    # addBox is its own collider entry
S(123, 'const posts = new THREE.InstancedMesh', 'instanced_prop', seg_n)
B(128, 'box(0.6, 1.1, 0.45', 'prop', 1); S(129, 'plane(0.42', 'sign', 1)
S(130, 'CylinderGeometry(0.7', 'prop', 1); S(131, 'const buoyLight', 'prop', 1)
S(135, 'SphereGeometry(1.2', 'prop', loops(line(134)))
# lamp(x, z, face, color, light): pole(box, collides) + arm(box, no collide) + head(add) [+ point light if light != 0]
lamp_items = list_items(line(146)) + list_items(line(147))
lamp_calls = loops(line(146)) + loops(line(147))
lamp_lit = sum(1 for it in lamp_items if int(re.search(r',\s*(-?\d+)\s*\]', it).group(1)) != 0)
B(141, 'box(0.18, 6, 0.18', 'prop', lamp_calls); B(142, 'box(0.1, 0.1, 1.4', 'prop', lamp_calls); S(143, 'BoxGeometry(0.35, 0.08, 0.5)', 'prop', lamp_calls)
S(144, 'if (light) point(', 'light', lamp_lit)
bench_n = loops(line(148))
B(149, 'box(1.8, 0.45', 'prop', bench_n); B(150, 'box(1.8, 0.5', 'prop', bench_n)
palm_n = loops(line(156)); B(153, 'box(0.4, 6.5', 'prop', palm_n); S(154, 'SphereGeometry(1.8', 'prop', palm_n)
tree_n = loops(line(161)); B(158, 'box(0.6, 4.5', 'prop', tree_n); S(159, 'SphereGeometry(4', 'prop', tree_n)
B(164, 'box(0.12, 3', 'prop', 1); B(165, 'box(0.12, 3', 'prop', 1); S(166, 'plane(3, 1.4, signMat', 'sign', 1); S(171, 'plane(3, 1.4, M.darkMetal', 'prop', 1)
B(174, 'box(14, 0.6, 1100', 'ground', 1)
B(175, 'box(0.4, 1.1, 1100', 'prop', loops(line(175))); S(176, 'CylinderGeometry(0.8', 'prop', loops(line(176)))
mast_n = loops(line(177))
B(178, 'box(0.15, 5', 'prop', mast_n); S(179, 'BoxGeometry(0.6, 0.08', 'prop', mast_n)
B(181, 'box(2, 7, 2, M.concreteDark, 31', 'prop', 1); B(182, 'box(2, 7, 2, M.concreteDark, 43', 'prop', 1); B(183, 'box(14, 1.2', 'prop', 1)
S(184, 'plane(11', 'sign', 1); B(185, 'box(10, 0.16', 'prop', 1); S(186, 'addBox(30', 'collider', 1, collides=True); B(187, 'box(3, 2.6', 'prop', 1)
S(188, 'point(0xe8eef5', 'light', 1)
fence_calls = len(re.findall(r'(?<![\w.])fence\(', line(195)))
B(193, 'box(w, 2.3, d', 'prop', fence_calls)
B(196, 'box(0.08, 2.4', 'prop', len(list_items(line(196))))
S(197, 'plane(1.6, 0.8', 'sign', 1); B(198, 'const cab = box', 'prop', 1)
S(199, 'BoxGeometry(0.5, 0.06', 'prop', 1); S(200, 'const led = add', 'prop', 1); B(202, 'box(5.5, 0.3', 'prop', 1); S(203, 'point(0xffa860, 40', 'light', 1)
# hdb(): one call per block; per-call counts depend on the block's x0/x1/(z0,z1)
hdb_calls = [(int(a), int(b)) for a, b in re.findall(r'^\s*hdb\(\{ x0: (-?\d+), x1: (-?\d+)', WORLD, re.M)]
n_hdb = len(hdb_calls)
pil = lig = 0
for x0, x1 in hdb_calls:
    w = x1 - x0
    nx = max(1, js_round((w - 1.2) / 6))                      # const nx = Math.max(1, Math.round((w - 1.2) / 6))
    pil += (nx + 1) * 2                                       # for i<=nx, for pz of [z0+.6, z1-.6]  -> (nx+1)*2 pillars
    lig += frange(x0 + 3, '<', x1 - 2, 6) * 2                 # for (px = x0+3; px < x1-2; px += 6) for pz of [cz-3, cz+3]
S(215, 'const slab = new THREE.Mesh', 'building', n_hdb); COLL[0] += n_hdb if 'addMeshCollider(slab)' in line(216) else 0
B(218, 'box(0.7, VH, 0.7', 'prop', pil); B(219, 'box(3.2, VH, 4', 'prop', n_hdb)
S(220, 'plane(1.1, 2.1', 'prop', n_hdb); S(221, 'plane(1.1, 2.1', 'prop', n_hdb)
S(224, 'const p = plane(7, 7', 'sign', n_hdb * loops(line(223)))
B(227, 'box(6, 3.2, 4.5', 'prop', n_hdb); S(229, 'BoxGeometry(1.2, 0.05', 'prop', lig)
S(230, 'flat(w, d, M.tileFloor', 'ground', n_hdb)
roof_push_in_hdb = len(re.findall(r'W\.roofs\.push', WORLD[WORLD.index('function hdb('):WORLD.index('hdb({ x0: -52')]))
roof_push_all = len(re.findall(r'W\.roofs\.push', WORLD))
roof_n = n_hdb * roof_push_in_hdb + (roof_push_all - roof_push_in_hdb)
S(231, 'W.roofs.push', 'roof', n_hdb); S(266, 'W.roofs.push', 'roof', roof_push_all - roof_push_in_hdb)
S(238, 'point(0xe8fff4', 'light', 1); S(239, 'point(0xdff6ff', 'light', 1)
B(241, 'box(1.1, 2, 0.8', 'prop', 1); S(242, 'plane(0.9, 1.4', 'sign', 1)
B(245, 'box(1.1, 0.75', 'prop', 1); B(246, 'box(0.42', 'prop', loops(line(246))); B(247, 'box(10, 0.06', 'prop', 1)
B(248, 'box(2.2, 0.85', 'prop', 1); S(249, 'plane(0.6, 0.8', 'prop', 1); S(250, 'BoxGeometry(0.06, 0.18', 'prop', loops(line(250)))
S(251, 'TorusGeometry(0.55', 'prop', loops(line(251))); B(251, 'box(0.05, 1, 0.05', 'prop', loops(line(251)))
S(252, 'neonSign(\'陈府治丧\'', 'sign', 1)
S(253, 'new THREE.InstancedMesh(new THREE.BoxGeometry(0.45', 'instanced_prop', 1)
S(256, 'point(0xffd9a0', 'light', 1)
B(260, 'box(12, 0.1, 16', 'ground', 1); B(261, 'box(13, 0.4, 17', 'prop', 1); B(262, 'box(0.4, 5, 0.4', 'prop', loops(line(262)))
S(263, 'BoxGeometry(0.12, 0.06, 1.6)', 'prop', loops(line(263)))
S(264, 'point(0xd8f5ff', 'light', len(re.findall(r'(?<![\w.])point\(', line(264)))); S(265, 'point(0xffa070', 'light', len(re.findall(r'(?<![\w.])point\(', line(265))))
# stalls: for i<4 { for side of [-1,1] { ... } }
stall_pairs = [(i, sd) for i in range(int(re.search(r'for \(let i = 0; i < (\d+)', line(274)).group(1))) for sd in (-1, 1)]
assert 'for (const side of [-1, 1])' in line(275)
n_st = len(stall_pairs)
B(278, 'box(0.2, 3, 3.6', 'prop', n_st)
B(279, 'box(1.9, 3, 0.12', 'prop', n_st * loops(line(279)))
B(280, 'box(0.55, 1.0, 3.4', 'prop', n_st)
S(281, 'const sign = plane(3.3', 'sign', n_st)
assert '!(i === 3 && side > 0)' in line(283)                  # the vacant 招租 stall (i=3, east) has no stove
n_stove = sum(1 for i, sd in stall_pairs if not (i == 3 and sd > 0))
B(284, 'box(0.6, 0.9, 0.8', 'prop', n_stove); S(285, 'BoxGeometry(0.4, 0.04, 0.4)', 'prop', n_stove)
n_robot = sum(1 for sd_i in re.findall(r'robot: true', ''.join(WL[267:273])))  # stall table lines 267-272: only stalls flagged robot:true get an arm
assert 'if (s.robot)' in line(287)
S(288, 'const arm = add', 'prop', n_robot); S(289, 'BoxGeometry(0.5, 0.12, 0.12)', 'prop', n_robot)
tbl_n = loops(line(293))
B(294, 'box(1.1, 0.74, 1.1', 'prop', tbl_n); S(295, 'CylinderGeometry(0.17', 'prop', tbl_n * loops(line(295)))
B(298, 'box(1.0, 1.9, 0.45', 'prop', 1); S(299, 'plane(0.82', 'sign', 1)
# people
human_calls = re.findall(r'^\s*human\(\{(.*)\}\);', WORLD, re.M)
S(307, 'const g = new THREE.Group(); g.position.set(x, 0, z)', 'figure', len(human_calls))
n_hcoll = sum(1 for h in human_calls if 'collide: false' not in h)
S(316, 'if (collide) addBox', 'collider', n_hcoll, collides=True)
S(324, 'const bike = new THREE.Group', 'prop', 1); S(329, 'addBox(23.5', 'collider', 1, collides=True)
S(335, 'plane(145, 3.2', 'sign', 1); S(336, 'addBox(-70, 0, 69.9', 'collider', 1, collides=True)
side_n = loops(line(337))
S(338, 'addBox(x0, 0, -50', 'collider', side_n, collides=True)
B(340, 'box(0.6, 0.9, 2', 'prop', side_n * loops(line(340))); S(341, 'SphereGeometry(0.12', 'prop', side_n * loops(line(341)))
# skyline
S(347, 'const tower', 'building', count_top_items(line(348)))
crane_calls = len(re.findall(r'(?<![\w.])crane\(\d', line(355)))
B(351, 'box(1.2, h, 1.2', 'prop', crane_calls); B(352, 'box(40, 1.2', 'prop', crane_calls); S(353, 'SphereGeometry(0.6', 'prop', crane_calls)
S(358, 'new THREE.Mesh(new THREE.BoxGeometry(w, h, d), oldMats', 'building', count_top_items(line(357)))
S(362, 'BoxGeometry(40, 300, 40)', 'building', 1); S(363, 'BoxGeometry(0.8, 290', 'prop', loops(line(363))); S(364, 'TorusGeometry(16', 'prop', 1)
S(368, 'const land', 'ground', 1)
hall_calls = sum(loops(line(n)) for n in (375, 376, 377) if 'hall(' in line(n))
S(370, 'const m = add(new THREE.BoxGeometry(w, h, d)', 'building', hall_calls)
S(371, 'for (let k = 0; k < 3', 'prop', hall_calls * loops(line(371)))
S(372, 'const top = add', 'prop', hall_calls)
S(379, 'const plant', 'building', 1); S(380, 'for (let k = 0; k < 4', 'prop', loops(line(380)))
S(383, 'const st = add', 'building', loops(line(382))); S(385, 'const l = add', 'prop', loops(line(382)))

# mult for lines inside loops headed on another line was handled above; far buoys (135) use the header at 134
# ---- compare model with the JSON ------------------------------------------------------------------------
check('8-guard model guard strings all found at the expected world.js lines (source unchanged since extraction)', not GUARD_FAIL, str(GUARD_FAIL[:3]))
ACT = collections.Counter()
for e in ents:
    m = re.search(r'src/world\.js:(\d+)', e.get('source', ''))
    if m and e['type'] not in ('reading_point', 'talk_point', 'look_point', 'marker', 'player_spawn'):
        ACT[(int(m.group(1)), e['type'])] += 1
# zw group flattened entries carry their own child lines (362-364) -> already covered. Roof entries carry 231/266.
diff = []
for k in sorted(set(EXP) | set(ACT)):
    if EXP[k] != ACT[k]:
        diff.append((k, 'expected', EXP[k], 'got', ACT[k]))
check(f'8a per source line and type: {sum(EXP.values())} expected entities equal the JSON ({len(EXP)} line/type sites)', not diff, str(diff[:6]))
exp_t = collections.Counter()
for (n, t), c in EXP.items(): exp_t[t] += c
for t in ('reading_point',): exp_t[t] = len(ch0['reads'])
exp_t['talk_point'] = len(ch0['talk']); exp_t['look_point'] = len(ch0['look']) + 1  # +1: the chimney look target
exp_t['marker'] = n_marker; exp_t['player_spawn'] = 1
exp_t['robot_spawn'] = len(calls); exp_t['waypoint_path'] = len(calls)
diff = {t: (exp_t[t], cnt[t]) for t in set(exp_t) | set(cnt) if exp_t[t] != cnt[t]}
check('8b counts per type equal source-derived expectation: ' + ', '.join(f'{t} {cnt[t]}' for t in meta['counts_by_type']), not diff, str(diff))
# instance totals
dash_calls = [int(x) for x in (loops(line(97)), loops(line(98)))]
cap = int(re.search(r'di < (\d+)', line(97)).group(1))
dash_n = min(dash_calls[0], cap)
dash_n += min(dash_calls[1], cap - dash_n)
post_n = 0
for pair in list_items(line(117)):
    xa, xb = [float(v) for v in re.findall(r'-?\d+(?:\.\d+)?', pair)]
    post_n += math.ceil((xb - xa) / 2)
chair_n = loops(line(254))
puddle_n = loops(line(102))
exp_inst = {'road.lane_dash': dash_n, 'seawall.railing_posts_*': post_n, 'hdb47.wake_chairs': chair_n, 'road.puddles': puddle_n}
act_inst = {'road.lane_dash': by_id['road.lane_dash']['count'], 'seawall.railing_posts_*': sum(e['count'] for e in ents if e['id'].startswith('seawall.railing_posts_')),
            'hdb47.wake_chairs': by_id['hdb47.wake_chairs']['count'], 'road.puddles': by_id['road.puddles']['count']}
check(f'8c instance totals (dashes {dash_n}, fence posts {post_n}, chairs {chair_n}, puddles {puddle_n})', exp_inst == act_inst, f'{exp_inst} vs {act_inst}')
check('8d constructor count of dashes InstancedMesh is an upper bound (di cap)', dash_n <= int(re.search(r'InstancedMesh\(dashGeo, dashMat, (\d+)\)', line(95)).group(1)))
# collisions
act_coll = sum(1 for e in ents if 'collide' in e)
check(f'9 collision total: source-derived {COLL[0]} (box() without collide:false + addMeshCollider + addBox) equals entries with a collider ({act_coll})', COLL[0] == act_coll, f'{COLL[0]} vs {act_coll}')
# stacks / blinkers sanity
n_stack = len([e for e in ents if e.get('is_stack')])
check('10 stacks: entries flagged is_stack equal the dx list in world.js and carry 312 C', n_stack == loops(line(382)) and all(e['temp_c'] == 312 for e in ents if e.get('is_stack')))
n_blink_src = len(re.findall(r'W\.blinkers\.push', WORLD))
n_blink_ent = sum(1 for e in ents if 'blink' in e)
# blinkers.push sites: buoyLight(1) + far buoys loop(4) + led(1) + side beacons loop(12) + crane lights(2) + hall beacons(14) + stack lights(3) = 37
exp_blink = (1 + loops(line(134)) + 1 + side_n * loops(line(341)) + crane_calls + hall_calls + loops(line(382)))
check(f'11 blinking entities ({n_blink_ent}) equal W.blinkers.push sites expanded by their loops ({exp_blink}; {n_blink_src} push statements)', n_blink_ent == exp_blink)
n_flicker = len(re.findall(r'W\.flicker\.push', WORLD))
exp_flicker = loops(line(250)) + 1
check('12 flickering entities equal candles + vacant stall sign', sum(1 for e in ents if e.get('flicker')) == exp_flicker)

# 13 sanity on the data itself: robot waypoints, spawn and retry points are not inside a (non-rotated) collision box
boxes = [(e['id'], [e['pos'][i] - e['size'][i] / 2 for i in range(3)], [e['pos'][i] + e['size'][i] / 2 for i in range(3)])
         for e in ents if 'collide' in e and 'instances' not in e and 'rot_x' not in e and 'rot_z' not in e]
def blocked(x, z, r):
    return [i for i, mn, mx in boxes if mn[0] - r < x < mx[0] + r and mn[2] - r < z < mx[2] + r and mn[1] < 1.0 and mx[1] > 0.2]
bad = [(e['id'], p['pos'], blocked(p['pos'][0], p['pos'][2], 0.5)) for e in ents if e['type'] == 'waypoint_path' for p in e['points'] if blocked(p['pos'][0], p['pos'][2], 0.5)]
bad += [(e['id'], 'check_pos', blocked(e['check_pos'][0], e['check_pos'][2], 0.3)) for e in ents if e['type'] == 'reading_point' and blocked(e['check_pos'][0], e['check_pos'][2], 0.3)]
bad += [(e['id'], 'spawn', blocked(e['pos'][0], e['pos'][2], 0.3)) for e in ents if e['type'] == 'player_spawn' and blocked(e['pos'][0], e['pos'][2], 0.3)]
check('13 waypoints (r 0.5 m), retry points and player spawn (r 0.3 m) are clear of collision boxes', not bad, str(bad[:3]))

passed = sum(RESULTS)
print(f'\n{passed}/{len(RESULTS)} checks passed')
sys.exit(0 if passed == len(RESULTS) else 1)
