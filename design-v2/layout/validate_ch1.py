#!/usr/bin/env python3
"""Validate nanbu_ch1_draft.json.
Usage: python3 -I validate_ch1.py [layout.json] [ch1_story.json]
Needs the `jsonschema` package. Exit code 1 on any FAIL."""
import json, math, os, sys, copy, collections

HERE = os.path.dirname(os.path.abspath(__file__))
LAYOUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'nanbu_ch1_draft.json')
STORY = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, '..', 'story', 'ch1.json')
SCHEMA = os.path.join(HERE, 'nanbu_ch0.schema.json')

import jsonschema
from jsonschema import Draft202012Validator

RESULTS = []


def check(name, ok, detail=''):
    RESULTS.append(bool(ok))
    print(('PASS ' if ok else 'FAIL ') + name + (('  -- ' + detail) if detail else ''))


def info(msg):
    print('INFO ' + msg)


data = json.load(open(LAYOUT, encoding='utf-8'))
story = json.load(open(STORY, encoding='utf-8'))
schema = json.load(open(SCHEMA, encoding='utf-8'))
ents = data['entities']
meta = data['meta']
by_id = {}

# ------------------------------------------------------------ 1 schema
# The ch0 schema (unmodified) has a closed zone enum and a `source` pattern that only accepts
# world.js / main.js / ch0.json.  A ch1 draft cannot satisfy those by design.  So we validate twice:
# (a) against the unmodified schema: the ONLY errors allowed are those three known gaps;
# (b) against the schema with an in-memory overlay that adds exactly those three things.
CH1_ZONES = sorted({e['zone'] for e in ents})
errs0 = list(Draft202012Validator(schema).iter_errors(data))


def kind(err):
    p = list(err.absolute_path)
    if err.validator == 'enum' and p and p[-1] == 'zone':
        return 'zone enum (entity.zone)'
    if err.validator == 'enum' and 'zones' in p:
        return 'zone enum (meta.zones)'
    if err.validator == 'pattern' and p and p[-1] == 'source':
        return 'source pattern'
    return 'OTHER: ' + err.message[:100] + ' @ ' + '/'.join(map(str, p[:4]))


kinds = collections.Counter(kind(e) for e in errs0)
other = [k for k in kinds if k.startswith('OTHER')]
info('unmodified ch0 schema: %d errors: %s' % (len(errs0), dict(kinds)))
check('1a against the unmodified ch0 schema, only the 3 known schema gaps (zone enum x2, source pattern) fail',
      not other, str(other[:3]))
ov = copy.deepcopy(schema)
ent_props = ov['$defs']['entity']['properties']
ent_props['zone']['enum'] = sorted(set(ent_props['zone']['enum']) | set(CH1_ZONES))
ov['$defs']['meta']['properties']['zones']['items']['enum'] = ent_props['zone']['enum']
ent_props['source']['pattern'] = r'(world\.js|main\.js|ch0\.json|^draft:)'
info('overlay (in memory only): +zones %s; source pattern also accepts ^draft:' % CH1_ZONES)
errs1 = list(Draft202012Validator(ov).iter_errors(data))
check('1b against ch0 schema + overlay: 0 errors', not errs1, '; '.join(e.message[:90] for e in errs1[:3]))
check('1c meta.chapter is a string and meta.status == draft_whitebox (extra meta keys are allowed by the schema)',
      isinstance(meta.get('chapter'), str) and meta.get('status') == 'draft_whitebox')
bad_src = [e['id'] for e in ents if not e['source'].startswith('draft:')]
check('1d every source starts with "draft:"', not bad_src, str(bad_src[:5]))

# ------------------------------------------------------------ 2 ids
ids = [e['id'] for e in ents]
dups = [k for k, v in collections.Counter(ids).items() if v > 1]
check('2a ids unique (%d entities)' % len(ids), not dups, str(dups[:5]))
by_id = {e['id']: e for e in ents}
badfmt = [e['id'] for e in ents if e['id'].split('.')[0] != e['zone'] or not (e['id'].split('.', 1)[1] == e.get('role') or e['id'].split('.', 1)[1].startswith(e.get('role', '') + '_'))]
check('2b id = zone.role[_NN] style', not badfmt, str(badfmt[:5]))
dang = []
for e in ents:
    for k in ('anchor', 'path_ref', 'spawn_ref'):
        if k in e and e[k] not in by_id:
            dang.append((e['id'], k, e[k]))
check('2c anchor / path_ref / spawn_ref point to existing ids', not dang, str(dang[:4]))
cnt = collections.Counter(e['type'] for e in ents)
check('2d meta counts match entities', meta['counts_by_type'] == dict(cnt) and meta['entity_total'] == len(ents)
      and meta['collision_total'] == sum('collide' in e for e in ents))

# ------------------------------------------------------------ 3 story ids
miss = []
for key, it in story['reads'].items():
    e = by_id.get(next((e['id'] for e in ents if e['type'] == 'reading_point' and e.get('key') == key), ''), None)
    if not e or e['role'] != 'read_' + key:
        miss.append('read:' + key)
    else:
        if abs(e['hold_s'] - it['hold']) > 1e-9 or abs(e['brain_heat'] - it['heat']) > 1e-9 or e['objective'] != it['objective']:
            miss.append('read-fields:' + key)
for t in story['talk']:
    e = next((e for e in ents if e['type'] == 'talk_point' and e.get('key') == t['id']), None)
    if not e or e['role'] != 'talk_' + t['id'] or e['lines'] != t['lines'] or abs(e['radius_m'] - t['r']) > 1e-9:
        miss.append('talk:' + t['id'])
for l in story['look']:
    e = next((e for e in ents if e['type'] == 'look_point' and e.get('key') == l['id']), None)
    if not e or e['role'] != 'look_' + l['id'] or abs(e['radius_m'] - l['r']) > 1e-9 or e['look_text'] != l['text']:
        miss.append('look:' + l['id'])
n_story = len(story['reads']) + len(story['talk']) + len(story['look'])
check('3 all %d story points (reads %d, talk %d, look %d) have a matching entity with equal fields'
      % (n_story, len(story['reads']), len(story['talk']), len(story['look'])), not miss, str(miss))
check('3b ch1.json spawn has a player_spawn entity', any(e['type'] == 'player_spawn' for e in ents))

# ------------------------------------------------------------ geometry helpers
def level_of(y):
    return 14 if y >= 26 else 0


def floor_y(level):
    return 52.0 if level == 14 else 0.0


# floor rectangles per level: ground entities with role 'floor'
floors = collections.defaultdict(list)
for e in ents:
    if e['type'] == 'ground' and e['role'] == 'floor':
        L = level_of(e['pos'][1])
        floors[L].append((e['pos'][0] - e['size'][0] / 2, e['pos'][0] + e['size'][0] / 2,
                          e['pos'][2] - e['size'][2] / 2, e['pos'][2] + e['size'][2] / 2))
# collision rectangles per level (only boxes that overlap the 0.2..1.0 m band above the floor, same rule as ch0 validator)
rects = collections.defaultdict(list)
for e in ents:
    if 'collide' in e and 'instances' not in e and e['type'] in ('prop', 'collider', 'building') and 'rot_y' not in e and 'rot_x' not in e:
        L = level_of(e['pos'][1])
        y0 = e['pos'][1] - e['size'][1] / 2 - floor_y(L)
        y1 = e['pos'][1] + e['size'][1] / 2 - floor_y(L)
        if y0 < 1.0 and y1 > 0.2:
            rects[L].append((e['id'], e['pos'][0] - e['size'][0] / 2, e['pos'][0] + e['size'][0] / 2,
                             e['pos'][2] - e['size'][2] / 2, e['pos'][2] + e['size'][2] / 2))
# glass walls are collide.climb False; they still block the player (no walking through glass)


def in_floor(L, x, z):
    return any(a <= x <= b and c <= z <= d for a, b, c, d in floors[L])


def rect_dist(x, z, r):
    dx = max(r[1] - x, 0, x - r[2]) if False else max(r[1] - x, 0.0, x - r[2])
    dz = max(r[3] - z, 0.0, z - r[4])
    return math.hypot(dx, dz)


def clearance(L, x, z):
    """distance to the nearest collision rectangle (0 if inside)."""
    return min((rect_dist(x, z, r) for r in rects[L]), default=99.0)


def seg_hits_rect(x0, z0, x1, z1, r, pad):
    a, b, c, d = r[1] - pad, r[2] + pad, r[3] - pad, r[4] + pad
    t0, t1 = 0.0, 1.0
    for p, q, lo, hi in ((x0, x1 - x0, a, b), (z0, z1 - z0, c, d)):
        if abs(q) < 1e-12:
            if p < lo or p > hi:
                return False
        else:
            ta, tb = (lo - p) / q, (hi - p) / q
            if ta > tb:
                ta, tb = tb, ta
            t0, t1 = max(t0, ta), min(t1, tb)
            if t0 > t1:
                return False
    return True


STEP = 0.25


def cells(L):
    xs = [f[0] for f in floors[L]] + [f[1] for f in floors[L]]
    zs = [f[2] for f in floors[L]] + [f[3] for f in floors[L]]
    i0, i1 = math.ceil(min(xs) / STEP), math.floor(max(xs) / STEP)
    j0, j1 = math.ceil(min(zs) / STEP), math.floor(max(zs) / STEP)
    return [(i, j) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1) if in_floor(L, i * STEP, j * STEP)]


CELLS = {L: cells(L) for L in floors}
CLR = {L: {c: clearance(L, c[0] * STEP, c[1] * STEP) for c in CELLS[L]} for L in floors}


def flood(L, seeds, rad, reached=None):
    """4-neighbour flood fill on the 0.25 m grid. A cell is usable when its clearance >= rad;
    a move is allowed only if the straight step does not cut through any rectangle grown by rad."""
    ok = lambda c: c in CLR[L] and CLR[L][c] >= rad - 1e-6
    seen = set(s for s in seeds if ok(s))
    st = list(seen)
    while st:
        i, j = st.pop()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (i + di, j + dj)
            if n in seen or not ok(n):
                continue
            x0, z0, x1, z1 = i * STEP, j * STEP, n[0] * STEP, n[1] * STEP
            if any(seg_hits_rect(x0, z0, x1, z1, r, max(rad - 1e-6, 0.0)) for r in rects[L]):
                continue
            seen.add(n)
            st.append(n)
    return seen


def cell_near(L, x, z):
    return (round(x / STEP), round(z / STEP))


def nearest_reached(L, reached, x, z, maxd):
    best = None
    for c in reached:
        d = math.hypot(c[0] * STEP - x, c[1] * STEP - z)
        if d <= maxd and (best is None or d < best):
            best = d
    return best


def pt_ok(L, x, z, r):
    return in_floor(L, x, z) and clearance(L, x, z) >= r - 1e-6


# ------------------------------------------------------------ 4 clearance of points
spawn = next(e for e in ents if e['type'] == 'player_spawn')
SL = level_of(spawn['pos'][1])
bad = []
if not pt_ok(SL, spawn['pos'][0], spawn['pos'][2], 0.3):
    bad.append(('spawn', spawn['pos']))
for e in ents:
    if e['type'] == 'waypoint_path':
        L = level_of(e['points'][0]['pos'][1])
        for k, p in enumerate(e['points']):
            if not pt_ok(L, p['pos'][0], p['pos'][2], 0.5):
                bad.append((e['id'], k, p['pos']))
    if e['type'] == 'reading_point':
        c = e['check_pos']
        if not pt_ok(level_of(c[1]), c[0], c[2], 0.3):
            bad.append((e['id'], 'check_pos', c))
        d3 = math.dist(e['pos'], c)
        if d3 > e['interact_radius_m']:
            bad.append((e['id'], 'pos farther than interact radius from check_pos', round(d3, 2)))
    if e['type'] == 'talk_point':
        L = level_of(e['pos'][1])
        if not pt_ok(L, e['pos'][0], e['pos'][2], 0.3):
            bad.append((e['id'], 'talk pos', e['pos']))
check('4 spawn (r 0.3), waypoints (r 0.5), reading check_pos (r 0.3), talk points (r 0.3) clear of collision boxes; reading pos within interact radius',
      not bad, str(bad[:4]))

# ------------------------------------------------------------ 5 reachability with 1.2 m width
lifts = {level_of(e['pos'][1]): e for e in ents if e['type'] == 'marker' and e['role'] == 'lift_gate'}
check('5a one lift_gate marker per level, two levels', set(lifts) == {0, 14}, str(sorted(lifts)))


def reach_all(rad):
    out = {}
    seeds = {SL: [cell_near(SL, spawn['pos'][0], spawn['pos'][2])]}
    out[SL] = flood(SL, seeds[SL], rad)
    for L, g in lifts.items():
        pass
    # lift: from the level reached, if its lift gate cell was reached, seed the other level at its gate
    changed = True
    while changed:
        changed = False
        for L in list(out):
            g = lifts.get(L)
            if not g:
                continue
            gc = cell_near(L, g['pos'][0], g['pos'][2])
            if gc in out[L]:
                for L2, g2 in lifts.items():
                    if L2 == L:
                        continue
                    s2 = cell_near(L2, g2['pos'][0], g2['pos'][2])
                    if L2 not in out or s2 not in out[L2]:
                        out[L2] = flood(L2, [s2], rad) | out.get(L2, set())
                        changed = True
    return out


R12 = reach_all(0.6)     # 1.2 m wide body
R06 = reach_all(0.3)     # 0.6 m wide body (to reach the last 0.3 m next to a rack)
info('reachable cells at 1.2 m width: ' + ', '.join('level %d: %d' % (L, len(s)) for L, s in sorted(R12.items())))
fails = []
for e in ents:
    if e['type'] == 'reading_point':
        c = e['check_pos']
        L = level_of(c[1])
        if L not in R12:
            fails.append((e['id'], 'level not reached'))
            continue
        d = nearest_reached(L, R12[L], c[0], c[2], 0.8)
        cc = cell_near(L, c[0], c[2])
        if d is None:
            fails.append((e['id'], 'no 1.2 m-wide route to within 0.8 m'))
        elif cc not in R06.get(L, set()) and not any(
                (cc[0] + a, cc[1] + b) in R06.get(L, set()) for a in (-1, 0, 1) for b in (-1, 0, 1)):
            fails.append((e['id'], 'check_pos not reachable at 0.6 m width'))
check('5b spawn -> lift -> every reading point reachable; all corridors/doorways on the route are >= 1.2 m wide', not fails, str(fails))


def bottleneck(L, x, z):
    best = 0.0
    for r in (0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0):
        R = reach_all(r)
        if L in R and nearest_reached(L, R[L], x, z, 0.8) is not None:
            best = r
    return 2 * best


for e in ents:
    if e['type'] == 'reading_point':
        c = e['check_pos']
        info('narrowest passage on the route to %s ~ %.1f m (grid-limited, 0.25 m cells)' % (e['id'], bottleneck(level_of(c[1]), c[0], c[2])))

# explicit doorway widths from the geometry (gaps between collision rectangles on the route)
doors = []
# (a) hub west wall opening, (b) hub east wall openings -> corridors, (c) office door
def gap(L, axis_x, x, zlo, zhi):
    """width of the free gap on the line x=const between zlo..zhi, measured on the 0.01 m scale"""
    free = [z / 100.0 for z in range(int(zlo * 100), int(zhi * 100) + 1) if clearance(L, x, z / 100.0) > 0.0]
    return (max(free) - min(free)) if free else 0.0


door_specs = [('hub west doorway (x=-14.1)', 14, -14.1, -4, 4), ('corridor A mouth (x=0.1)', 14, 0.1, -4.2, -1.8),
              ('corridor B mouth (x=0.1)', 14, 0.1, -1, 1), ('corridor C mouth (x=0.1)', 14, 0.1, 1.8, 4.2),
              ('office door (x=-5.0)', 14, -5.0, -3, 3), ('lobby lift front (z=-7.0)', 0, None, 0, 0)]
dw = []
for nm, L, x, a, b in door_specs[:5]:
    w = gap(L, True, x, a, b)
    dw.append((nm, w))
    info('doorway width %-28s %.2f m' % (nm, w))
check('5c named doorways all >= 1.2 m', all(w >= 1.2 - 1e-6 for _, w in dw), str([d for d in dw if d[1] < 1.2]))

# look points: some reachable cell within radius
lk_fail = []
for e in ents:
    if e['type'] in ('talk_point', 'look_point'):
        L = level_of(e['pos'][1])
        if nearest_reached(L, R06.get(L, set()), e['pos'][0], e['pos'][2], e['radius_m']) is None:
            lk_fail.append(e['id'])
check('5d every talk/look point has a reachable standing cell within its radius', not lk_fail, str(lk_fail))

# ------------------------------------------------------------ 6 robot paths
rb_fail = []
for e in ents:
    if e['type'] != 'waypoint_path':
        continue
    pts = [(p['pos'][0], p['pos'][2]) for p in e['points']]
    L = level_of(e['points'][0]['pos'][1])
    if e['loop'] == 'cycle':
        if len(pts) < 3:
            rb_fail.append((e['id'], 'cycle needs >= 3 points'))
        if pts[0] == pts[-1]:
            rb_fail.append((e['id'], 'first == last (duplicate closing point)'))
        legs = list(zip(pts, pts[1:] + pts[:1]))            # includes the closing leg last -> first
    else:
        legs = []
    for (x0, z0), (x1, z1) in legs:
        n = max(2, int(math.hypot(x1 - x0, z1 - z0) / 0.1))
        for k in range(n + 1):
            x, z = x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n
            if not pt_ok(L, x, z, 0.5):
                rb_fail.append((e['id'], 'leg %s->%s blocked at (%.1f,%.1f)' % ((x0, z0), (x1, z1), x, z)))
                break
    sp = by_id[e['spawn_ref']]
    if abs(sp['pos'][0] - pts[0][0]) > 1e-6 or abs(sp['pos'][2] - pts[0][1]) > 1e-6 or sp['waypoint_count'] != len(pts):
        rb_fail.append((e['id'], 'spawn does not match first waypoint / count'))
    # all waypoints in the same connected area as the spawn point of the robot (0.5 m body)
    comp = flood(L, [cell_near(L, pts[0][0], pts[0][1])], 0.5)
    for x, z in pts:
        if cell_near(L, x, z) not in comp:
            rb_fail.append((e['id'], 'waypoint (%.1f,%.1f) not in one connected walkable area' % (x, z)))
n_cyc = sum(1 for e in ents if e['type'] == 'waypoint_path' and e['loop'] == 'cycle')
check('6 robot paths: %d closed cycles inside walkable space (r 0.5 m, closing leg included), plus %d static'
      % (n_cyc, sum(1 for e in ents if e['type'] == 'waypoint_path') - n_cyc), not rb_fail, str(rb_fail[:3]))

# ------------------------------------------------------------ 7 niche count
niche_ents = [e for e in ents if e['type'] == 'instanced_prop' and e['role'].startswith('niches_')]
corr_floors = [e for e in ents if e['type'] == 'ground' and e['zone'].startswith('corr_')]
racks = [e for e in ents if e['role'].startswith('rack_')]
corr_len = min(e['size'][0] for e in corr_floors)
rack_h = min(e['size'][1] for e in racks)
nw, nh = niche_ents[0]['size'][0], niche_ents[0]['size'][1]
cols = int(corr_len / nw + 1e-9)
rows = int(rack_h / nh + 1e-9)
expected = len(corr_floors) * 2 * cols * rows
actual = sum(len(e['instances']) for e in niche_ents)
count_ok = actual == expected and all(e['count'] == len(e['instances']) for e in niche_ents)
pos_ok = all(0 <= i['pos'][0] <= corr_len and floor_y(14) <= i['pos'][1] <= floor_y(14) + rack_h
             for e in niche_ents for i in e['instances'])
uniq = len({(e['id'], tuple(i['pos'])) for e in niche_ents for i in e['instances']}) == actual
check('7 niche count from instanced props (%d, %d faces) == %d corridors x 2 sides x (%.0f m / %.2f m = %d cols) x (%.1f m / %.2f m = %d rows) = %d'
      % (actual, len(niche_ents), len(corr_floors), corr_len, nw, cols, rack_h, nh, rows, expected),
      count_ok and pos_ok and uniq and len(niche_ents) == len(corr_floors) * 2)
print('NICHE COUNT = %d  (bible says "几千", art note says ~5,900; ratio to 5,900 = %.2f)' % (actual, actual / 5900))
sd = [e for e in ents if e['role'] == 'same_day_wall']
check('7b same-day wall has 400 niches (bible: 四百家), kept out of the corridor count',
      len(sd) == 1 and len(sd[0]['instances']) == 400 and sd[0]['count'] == 400)
led = [e for e in ents if e['type'] == 'scatter']
check('7c status-LED scatter counts equal the niche counts per face',
      sum(e['count'] for e in led) == actual and all(
          e['count'] == len(by_id[e['scatter']['per_instance_of']]['instances']) for e in led))

passed = sum(RESULTS)
print('\n%d/%d checks passed' % (passed, len(RESULTS)))
sys.exit(0 if passed == len(RESULTS) else 1)
