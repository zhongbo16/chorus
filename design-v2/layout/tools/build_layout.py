#!/usr/bin/env python3
"""Generate nanbu_ch0.json from the web prototype.

Pipeline (tooling only; the validator does NOT depend on this):
  1. tools/run_extract.sh copies src/world.js into a scratch dir, rewrites its three imports to the mock
     modules in tools/*.mjs and runs it under node. The mock records every object world.js creates
     (position, rotation, geometry, material hint, temp, call-site line numbers).
  2. This script classifies the raw records (type / zone / role), names them, merges ch0.json and main.js
     data, and writes nanbu_ch0.json.
Usage: build_layout.py RAW_JSON SRC_DIR OUT_JSON
"""
import json, math, re, sys, collections

raw = json.load(open(sys.argv[1]))
SRC = sys.argv[2]
OUT = sys.argv[3]
ch0 = json.load(open(f'{SRC}/godot/story/ch0.json'))
main_js = open(f'{SRC}/src/main.js', encoding='utf-8').read()

def r4(x):
    return round(x + 0.0, 4) if isinstance(x, float) else x
def v3(a):
    return [r4(float(a[0])), r4(float(a[1])), r4(float(a[2]))]
def hexs(n):
    return '#%06x' % int(n)

ents = []
counters = collections.Counter()

def make_id(zone, role, unique=False):
    if unique:
        return f'{zone}.{role}'
    k = (zone, role)
    i = counters[k]
    counters[k] += 1
    return f'{zone}.{role}_{i:02d}'

ROLE_CN = {}  # role -> Chinese name (filled lazily below)
def add(e, zone, role, name, unique=False, idx_in_name=True):
    e['zone'] = zone
    e['role'] = role
    e['id'] = make_id(zone, role, unique)
    if unique or not idx_in_name:
        e['name'] = name
    else:
        e['name'] = f"{name} {e['id'].rsplit('_', 1)[1]}"
    ents.append(e)
    return e

MATS = {  # hex -> hint, for the named materials M.* in world.js
    0x16171d: 'asphalt', 0x2c2d33: 'paver', 0x5b5f68: 'tile_floor', 0x575c68: 'concrete', 0x34373f: 'concrete_dark',
    0x8e93a0: 'pillar', 0x8a929e: 'metal', 0x2b2f36: 'dark_metal', 0x7c8592: 'rail', 0xd8dde4: 'plastic_white',
    0xcfd2d6: 'table_top', 0x163322: 'leaf', 0x4a3a2c: 'trunk', 0xe8e8e8: 'white', 0x9aa3ad: 'fence_mesh',
    0x07080c: 'puddle', 0x04080f: 'sea_water',
}

def mat_hint(o):
    m = o.get('mat')
    if isinstance(m, list):
        return 'hdb_facade_windows'
    if not m:
        return None
    if m['kind'] == 'shader':
        return 'sky_gradient'
    if m['kind'] == 'basic':
        if m['map']:
            return 'sign_' + (m['map'].get('tex') or 'tex')
        return 'emissive'
    if m['emissiveMap']:
        return 'poster' if (m['map'] and m['map'].get('tex') == 'poster') else 'facade_windows'
    h = m['hex']
    if h in MATS:
        return MATS[h]
    return 'solid_%06x' % h if h is not None else None

def geo_size(o):
    g = o['geo']
    p = g['params']
    s = o['scale']
    t = g['type']
    if t == 'box':
        sz = [p['w'], p['h'], p['d']]
    elif t == 'plane':
        sz = [p['w'], p['h'], 0.0]
    elif t == 'cylinder':
        d = 2 * max(p['rt'], p['rb']); sz = [d, p['h'], d]
    elif t == 'sphere':
        d = 2 * p['r']; sz = [d, d, d]
    elif t == 'torus':
        d = 2 * (p['R'] + p['r']); sz = [d, d, 2 * p['r']]
    elif t == 'capsule':
        sz = [2 * p['r'], p['l'] + 2 * p['r'], 2 * p['r']]
    else:
        raise SystemExit('geo ' + t)
    return [sz[i] * s[i] for i in range(3)]

blink_by_mesh = {b['mesh']: b for b in raw['blinkers']}
flicker_ids = set(raw['flicker'])
coll_mesh = {c['mesh']: c for c in raw['colliders'] if c['src'] == 'meshCollider'}

def src_str(o):
    ln = o['line']
    inner = ln[0]
    s = f'src/world.js:{inner[1]} {inner[0]}()'
    if len(ln) > 1:
        s += f' <- :{ln[-1][1]}'
    return s

def base_from_mesh(o, parent_pos=None):
    """Common fields for a Mesh record (top-level only)."""
    g = o['geo']
    e = {}
    pos = list(o['pos'])
    if g.get('offset') and any(g['offset']):
        pos = [pos[i] + g['offset'][i] for i in range(3)]
    e['pos'] = v3(pos)
    sz = geo_size(o)
    flat = abs(o['rot'][0] + math.pi / 2) < 1e-6 and g['type'] == 'plane'
    if g.get('flat') and g['type'] == 'plane':
        flat = True
    rot = list(o['rot'])
    if flat:
        sz = [sz[0], 0.0, g['params']['h']]
        if abs(rot[0] + math.pi / 2) < 1e-6:
            rot[0] = 0.0
    e['size'] = v3(sz)
    e['shape'] = g['type']
    for k, a in zip(('rot_x', 'rot_y', 'rot_z'), rot):
        if abs(a) > 1e-9:
            e[k] = r4(a)
    if o['temp'] is not None:
        e['temp_c'] = r4(o['temp'])
    mh = mat_hint(o)
    if mh:
        e['material'] = mh
    m = o.get('mat')
    mm = m[0] if isinstance(m, list) else m
    if mm and mm.get('hex') is not None and mm['kind'] != 'shader':
        e['color'] = hexs(mm['hex'])
    if mm and mm['kind'] == 'basic' and not mm['map']:
        e['emissive'] = True
        e['emissive_gain'] = r4(mm['k'])
    if mm and mm.get('map') and mm['kind'] == 'basic':
        mp = mm['map']
        if mp.get('tex') == 'screen':
            e['text'] = [t for t in mp['lines'] if t != '---']
        elif mp.get('tex') == 'neon':
            e['text'] = [mp['text']] + ([mp['sub']] if mp.get('sub') else [])
        elif mp.get('tex') == 'painted':
            e['text'] = [mp['text']]
    if mm and mm.get('map') and mm['kind'] == 'standard' and mm['map'].get('tex') == 'poster':
        mp = mm['map']; e['text'] = [mp['text'], mp['sub'], mp['foot']]
    if mm and mm.get('transparent'):
        e['transparent'] = True
    if o['id'] in blink_by_mesh:
        b = blink_by_mesh[o['id']]
        e['blink'] = {'period_s': r4(b['period']), 'duty': b['duty'], 'phase': r4(b['phase'])}
    if o['id'] in flicker_ids:
        e['flicker'] = True
    if o['id'] in coll_mesh:
        c = coll_mesh[o['id']]['opts']
        e['collide'] = {'climb': c.get('climb', True) is not False, 'occluder': c.get('occluder', True) is not False}
    if o.get('noFog'):
        e['no_fog'] = True
    e['source'] = src_str(o)
    e['asset'] = {'mode': 'whitebox', 'ref': None}
    return e

def zone_of_block(outer):
    return {234: 'hdb47', 235: 'hdb48', 236: 'hdb50', 237: 'hdb52'}[outer]

tops = raw['top']
inst_id_seen = 0
stall_counter = collections.Counter()

for o in tops:
    k = o['kind']
    ln = o['line']
    L = ln[0][1]
    fn = ln[0][0]
    outer = ln[-1][1]

    if k == 'PointLight':
        e = {'pos': v3(o['pos']), 'light': {'color': hexs(o['color']), 'intensity': o['intensity'], 'distance_m': o['distance'], 'decay': o['decay']},
             'source': src_str(o), 'asset': {'mode': 'whitebox', 'ref': None}}
        e['type'] = 'light'
        x, y, z = o['pos']
        if fn == 'lamp':
            zone = 'promenade' if z < -35 else 'road'
            add(e, zone, 'lamp_light', '路灯光源')
        elif L in (238, 239):
            blk = 'hdb47' if x < 0 else 'hdb50'
            add(e, blk, 'void_deck_light', '组屋架空层灯')
        elif L == 188:
            add(e, 'causeway', 'checkpoint_light', '关卡泛光灯', unique=True)
        elif L == 203:
            add(e, 'cable_enclosure', 'floodlight', '围栏泛光灯', unique=True)
        elif L == 256:
            add(e, 'hdb47', 'wake_light', '灵堂暖光', unique=True)
        elif L in (264, 265):
            add(e, 'hawker', 'hall_light', '熟食中心灯')
        else:
            raise SystemExit(f'light line {L}')
        continue

    if k == 'InstancedMesh':
        e = base_from_mesh({**o, 'pos': [0, 0, 0]})
        insts = [i for i in o['inst'] if i]
        e['pos'] = v3(insts[0]['p']) if insts else [0, 0, 0]
        e['instances'] = [{'pos': v3(i['p']), **({'rot_y': r4(i['ry'])} if abs(i['ry']) > 1e-9 else {})} for i in insts]
        e['count'] = len(insts)
        e['type'] = 'instanced_prop'
        if L == 95:
            for i in e['instances']: pass
            add(e, 'road', 'lane_dash', '车道虚线', unique=True)
        elif L == 123:
            zone = 'seawall'
            add(e, zone, 'railing_posts', '海堤栏杆立柱')
        elif L == 253:
            add(e, 'hdb47', 'wake_chairs', '灵堂塑料椅', unique=True)
        else:
            raise SystemExit(f'inst {L}')
        continue

    if k == 'Group':
        # humans (hdb/hawker/road), the e-bike, and the 子午 skyline tower group
        gp = o['pos']; gy = o['rot'][1]
        kids = o['children']
        parts = []
        for c in kids:
            cg = c['geo']
            parts.append({'shape': cg['type'], 'pos': v3(c['pos']), 'size': v3(geo_size(c)), **({'temp_c': c['temp']} if c['temp'] is not None else {}),
                          **({'color': hexs(c['mat']['hex'])} if c['mat'] and c['mat'].get('hex') is not None else {})})
        if fn == 'human':
            seated = any(c['geo']['type'] == 'box' and abs(c['geo']['params']['d'] - 0.5) < 1e-9 for c in kids)
            apron = any(c['geo']['type'] == 'box' and abs(c['geo']['params']['w'] - 0.36) < 1e-9 for c in kids)
            torso = next(c for c in kids if c['geo']['type'] == 'capsule' and abs(c['geo']['params']['r'] - 0.2) < 1e-9)
            head = next(c for c in kids if c['geo']['type'] == 'sphere' and abs(c['geo']['params']['r'] - 0.13) < 1e-9)
            hair = next(c for c in kids if c['geo']['type'] == 'sphere' and abs(c['geo']['params']['r'] - 0.137) < 1e-9)
            leg = next(c for c in kids if c['geo']['type'] == 'box')
            collide = any(c['src'] == 'addBox' and c['line'][0][0] == 'human' and abs((c['min'][0] + c['max'][0]) / 2 - gp[0]) < 1e-6 and abs((c['min'][2] + c['max'][2]) / 2 - gp[2]) < 1e-6 for c in raw['colliders'])
            e = {'type': 'figure', 'pos': v3(gp), 'size': v3([0.6, 1.75 if not seated else 1.3, 0.6]), 'shape': 'figure', 'rot_y': r4(gy),
                 'temp_c': 31.5, 'temp_head_c': head['temp'], 'material': 'figure_clothes',
                 'figure': {'seated': seated, 'apron': apron, 'coat': hexs(torso['mat']['hex']), 'pants': hexs(leg['mat']['hex']), 'skin': hexs(head['mat']['hex']), 'hair': hexs(hair['mat']['hex'])},
                 'parts': parts, 'source': src_str(o), 'asset': {'mode': 'whitebox', 'ref': None}}
            e['has_collider_entry'] = bool(collide)  # the 0.6x0.6 box is emitted as a separate 'collider' entry (world.js:316)
            x, z = gp[0], gp[2]
            if outer == 319: add(e, 'hawker', 'npc_tan', '老谭（摊主）', unique=True)
            elif outer == 320: add(e, 'hdb47', 'npc_auntie', '阿姨', unique=True)
            elif outer == 321: add(e, 'road', 'npc_faiz', '法伊兹', unique=True)
            elif outer == 322: add(e, 'hawker', 'npc_diner', '夜班食客', unique=True)
            else: raise SystemExit('human')
        elif L == 324:
            xs = [p['pos'][0] + p['size'][0] / 2 for p in parts] + [p['pos'][0] - p['size'][0] / 2 for p in parts]
            e = {'type': 'prop', 'shape': 'group', 'pos': v3(gp), 'size': v3([0.5, 1.3, 1.9]), 'temp_c': 30.0, 'material': 'ebike', 'parts': parts,
                 'source': src_str(o), 'asset': {'mode': 'whitebox', 'ref': None}}
            e['collide'] = {'climb': True, 'occluder': True}  # the addBox at line 329 is emitted separately as a collider entry; this flag is informational
            del e['collide']
            add(e, 'road', 'faiz_ebike', '法伊兹的电动单车', unique=True)
        elif L == 361:
            # skyline tower group: flatten into world-space entries (group has no rotation)
            assert abs(gy) < 1e-9
            for c in kids:
                cl = c['line'][0][1]
                cc = {**c, 'pos': [gp[0] + c['pos'][0], gp[1] + c['pos'][1], gp[2] + c['pos'][2]], 'line': [['buildWorld', cl]]}
                e = base_from_mesh(cc)
                if cl == 362:
                    e['type'] = 'building'; add(e, 'skyline', 'ziwu_tower', '子午大厦（滨湾）', unique=True)
                elif cl == 363:
                    e['type'] = 'prop'; add(e, 'skyline', 'ziwu_strip', '子午大厦灯带', idx_in_name=True)
                elif cl == 364:
                    e['type'] = 'prop'; add(e, 'skyline', 'ziwu_ring', '子午大厦顶环', unique=True)
                else:
                    raise SystemExit('zw')
        else:
            raise SystemExit(f'group {L}')
        continue

    # ---- plain Mesh ----
    e = base_from_mesh(o)
    x, y, z = o['pos']
    g = o['geo']['type']

    def T(t): e['type'] = t

    if L == 75:
        T('sky'); e['size'] = v3([5200, 5200, 5200]); add(e, 'sky', 'dome', '夜空穹顶', unique=True)
    elif L == 90:
        T('ground'); add(e, 'road', 'asphalt', '柏油地面', unique=True)
    elif L == 91:
        T('ground'); add(e, 'promenade', 'promenade_paver', '海堤步道铺装', unique=True)
    elif L == 92:
        T('ground'); add(e, 'road', 'sidewalk_west', '西侧人行道', unique=True)
    elif L == 93:
        T('ground'); add(e, 'road', 'sidewalk_east', '东侧人行道', unique=True)
    elif L == 100:
        T('ground'); add(e, 'road', 'zebra_stripe', '斑马线条')
    elif L == 103:
        continue  # puddles handled as one scatter entry below
    elif L == 112:
        T('sea'); add(e, 'sea', 'strait', '海峡海面', unique=True)
    elif L == 119:
        T('prop'); add(e, 'seawall', 'wall', '海堤墙体')
    elif L == 120:
        T('prop'); add(e, 'seawall', 'rail_top', '海堤上栏杆')
    elif L == 121:
        T('prop'); add(e, 'seawall', 'rail_mid', '海堤中栏杆')
    elif L == 128:
        T('prop'); add(e, 'seawall', 'buoy_port_body', '浮标数据接口机体', unique=True)
    elif L == 129:
        T('sign'); add(e, 'seawall', 'buoy_port_screen', '浮标数据接口屏幕', unique=True)
    elif L == 130:
        T('prop'); add(e, 'seawall', 'buoy_local_float', '海堤外浮标（浮体）', unique=True)
    elif L == 131:
        T('prop'); add(e, 'seawall', 'buoy_local_light', '海堤外浮标（闪灯）', unique=True)
    elif L == 135:
        T('prop'); e['blink']['period_s'] = 2.5; e['blink']['period_jitter_s'] = 1.0  # 2.5 + Math.random() in source
        add(e, 'north_shore', 'far_buoy', '北岸附近浮标')
    elif fn == 'lamp':
        zone = 'promenade' if (z < -35) else 'road'
        T('prop')
        role = {141: 'lamp_pole', 142: 'lamp_arm', 143: 'lamp_head'}[L]
        add(e, zone, role, {141: '路灯杆', 142: '路灯臂', 143: '路灯灯头'}[L])
    elif L == 149:
        T('prop'); add(e, 'promenade', 'bench_seat', '长椅座面')
    elif L == 150:
        T('prop'); add(e, 'promenade', 'bench_back', '长椅靠背')
    elif fn == 'palm':
        T('prop'); add(e, 'promenade', 'palm_trunk' if L == 153 else 'palm_crown', '棕榈树干' if L == 153 else '棕榈树冠')
    elif fn == 'rainTree':
        T('prop'); add(e, 'road', 'raintree_trunk' if L == 158 else 'raintree_crown', '雨树树干' if L == 158 else '雨树树冠')
    elif L == 164:
        T('prop'); add(e, 'promenade', 'board_post', '水温牌立柱')
    elif L == 165:
        T('prop'); add(e, 'promenade', 'board_post', '水温牌立柱')
    elif L == 166:
        T('sign'); add(e, 'promenade', 'board_face', '水温公示牌（正面）', unique=True)
    elif L == 171:
        T('prop'); add(e, 'promenade', 'board_back', '水温公示牌（背面）', unique=True)
    elif L == 174:
        T('ground'); add(e, 'causeway', 'deck', '堤道路面', unique=True)
    elif L == 175:
        T('prop'); add(e, 'causeway', 'parapet', '堤道护墙')
    elif L == 176:
        T('prop'); add(e, 'causeway', 'water_main', '输水管')
    elif L == 178:
        T('prop'); add(e, 'causeway', 'lamp_post', '堤道灯杆')
    elif L == 179:
        T('prop'); add(e, 'causeway', 'lamp_head', '堤道灯头')
    elif L == 181:
        T('prop'); add(e, 'causeway', 'gate_pillar_west', '关卡西立柱', unique=True)
    elif L == 182:
        T('prop'); add(e, 'causeway', 'gate_pillar_east', '关卡东立柱', unique=True)
    elif L == 183:
        T('prop'); add(e, 'causeway', 'gate_lintel', '关卡横梁', unique=True)
    elif L == 184:
        T('sign'); add(e, 'causeway', 'gate_sign', '关卡霓虹牌', unique=True)
    elif L == 185:
        T('prop'); add(e, 'causeway', 'gate_barrier', '关卡栏杆', unique=True)
    elif L == 187:
        T('prop'); add(e, 'causeway', 'guard_hut', '岗亭', unique=True)
    elif fn == 'fence':
        T('prop'); add(e, 'cable_enclosure', 'fence', '围栏段')
    elif L == 196:
        T('prop'); add(e, 'cable_enclosure', 'fence_post', '围栏立柱')
    elif L == 197:
        T('sign'); add(e, 'cable_enclosure', 'warning_sign', '高压危险牌', unique=True)
    elif L == 198:
        T('prop'); add(e, 'cable_enclosure', 'cabinet_body', '电缆接线柜机体', unique=True)
    elif L == 199:
        T('prop'); add(e, 'cable_enclosure', 'cabinet_led_green', '接线柜绿色指示条', unique=True)
    elif L == 200:
        T('prop'); add(e, 'cable_enclosure', 'cabinet_led_red', '接线柜红色闪灯', unique=True)
    elif L == 202:
        T('prop'); add(e, 'cable_enclosure', 'cable_tray', '电缆桥架', unique=True)
    elif fn == 'hdb':
        zone = zone_of_block(outer)
        pre = {'hdb47': '47', 'hdb48': '48', 'hdb50': '50', 'hdb52': '52'}[zone]
        if L == 215:
            T('building'); add(e, zone, 'slab', f'{pre}座组屋楼体', unique=True)
        elif L == 218:
            T('prop'); add(e, zone, 'pillar', f'{pre}座架空层柱')
        elif L == 219:
            T('prop'); add(e, zone, 'core', f'{pre}座电梯核心筒', unique=True)
        elif L == 220:
            T('prop'); add(e, zone, 'core_door_south', f'{pre}座核心筒南门', unique=True)
        elif L == 221:
            T('prop'); add(e, zone, 'core_door_north', f'{pre}座核心筒北门', unique=True)
        elif L == 224:
            T('sign'); add(e, zone, 'number_plate', f'{pre}座楼号')
        elif L == 227:
            T('prop'); add(e, zone, 'rooftop_box', f'{pre}座屋顶机房', unique=True)
        elif L == 229:
            T('prop'); add(e, zone, 'void_light_strip', f'{pre}座架空层灯带')
        elif L == 230:
            T('ground'); add(e, zone, 'floor_tile', f'{pre}座架空层地砖', unique=True)
        else:
            raise SystemExit(f'hdb {L}')
    elif L == 241:
        T('prop'); add(e, 'hdb50', 'vending_body', '冰块自动售货机', unique=True)
    elif L == 242:
        T('sign'); add(e, 'hdb50', 'vending_sign', '售货机灯箱', unique=True)
    elif L == 245:
        T('prop'); add(e, 'hdb47', 'voiddeck_table', '架空层石桌', unique=True)
    elif L == 246:
        T('prop'); add(e, 'hdb47', 'voiddeck_stool', '架空层石凳')
    elif L == 247:
        T('prop'); add(e, 'hdb47', 'wake_canopy', '灵堂白色篷布', unique=True)
    elif L == 248:
        T('prop'); add(e, 'hdb47', 'wake_altar', '灵堂供桌', unique=True)
    elif L == 249:
        T('prop'); add(e, 'hdb47', 'wake_photo', '遗像相框', unique=True)
    elif L == 250:
        T('prop'); add(e, 'hdb47', 'wake_candle', '灵堂蜡烛')
    elif L == 251:
        if g == 'torus':
            T('prop'); add(e, 'hdb47', 'wake_wreath', '花圈')
        else:
            T('prop'); add(e, 'hdb47', 'wake_wreath_stand', '花圈支架')
    elif L == 252:
        T('sign'); add(e, 'hdb47', 'wake_sign', '陈府治丧牌', unique=True)
    elif L == 260:
        T('ground'); add(e, 'hawker', 'floor', '熟食中心地砖', unique=True)
    elif L == 261:
        T('prop'); add(e, 'hawker', 'roof_slab', '熟食中心屋顶板', unique=True)
    elif L == 262:
        T('prop'); add(e, 'hawker', 'pillar', '熟食中心柱')
    elif L == 263:
        T('prop'); add(e, 'hawker', 'ceiling_strip', '熟食中心顶灯带')
    elif L in (278, 279, 280, 281, 284, 285, 288, 289):
        zc = [-19.8, -16.2, -12.6, -9.0]
        if L == 279:
            n = stall_counter[279]; stall_counter[279] += 1
            i = n // 4; side = 'w' if (n % 4) < 2 else 'e'; part = 'south' if n % 2 == 0 else 'north'
            # partitions of stall i sit at zc[i] -+ 1.8; stall i's north partition coincides with stall i+1's south one
            assert abs(z - (zc[i] + (-1.8 if part == 'south' else 1.8))) < 1e-6, (n, z)
            role = f'stall_{side}{i}_partition_{part}'; cn = f'摊位{side.upper()}{i}隔板（{"南" if part == "south" else "北"}）'
        else:
            side = 'w' if x < 4 else 'e'
            i = min(range(4), key=lambda j: abs(zc[j] - z))
            if L in (288, 289):
                i = 0
            base = {278: 'back_wall', 280: 'counter', 281: 'sign', 284: 'stove', 285: 'stove_glow', 288: 'robot_arm', 289: 'robot_arm_head'}[L]
            cn0 = {278: '后墙', 280: '柜台', 281: '招牌', 284: '灶台', 285: '灶火', 288: '机器人手臂', 289: '机器人手臂端头'}[L]
            role = f'stall_{side}{i}_{base}'; cn = f'摊位{side.upper()}{i}{cn0}'
        T('sign' if L == 281 else 'prop')
        e['stall'] = f'{side}{i}'
        add(e, 'hawker', role, cn, unique=True)
    elif L == 294:
        T('prop'); add(e, 'hawker', 'table', '餐桌')
    elif L == 295:
        T('prop'); add(e, 'hawker', 'stool', '圆凳')
    elif L == 298:
        T('prop'); add(e, 'hawker', 'terminal_body', '界碑公示终端机体', unique=True)
    elif L == 299:
        T('sign'); add(e, 'hawker', 'terminal_screen', '界碑公示终端屏幕', unique=True)
    elif L == 335:
        T('sign'); add(e, 'boundary', 'hoarding_poster', '托管新城围挡海报', unique=True)
    elif L == 340:
        T('prop'); add(e, 'boundary', 'side_barrier_block', '侧边隔离墩')
    elif L == 341:
        T('prop'); add(e, 'boundary', 'side_beacon', '侧边琥珀信标')
    elif fn == 'tower':
        T('building'); add(e, 'skyline', 'newtown_tower', '托管新城高楼')
    elif fn == 'crane':
        role = {351: 'crane_mast', 352: 'crane_jib', 353: 'crane_light'}[L]
        cn = {351: '塔吊立柱', 352: '塔吊吊臂', 353: '塔吊红灯'}[L]
        T('prop'); add(e, 'skyline', role, cn)
    elif L == 358:
        T('building'); add(e, 'skyline', 'old_block', '远景旧组屋')
    elif L == 368:
        T('ground'); add(e, 'north_shore', 'land', '北岸陆地', unique=True)
    elif fn == 'hall':
        if L == 370:
            T('building'); add(e, 'north_shore', 'dc_hall', '北岸数据中心厅')
        elif L == 371:
            T('prop'); add(e, 'north_shore', 'dc_strip', '数据中心灯带')
        else:
            T('prop'); add(e, 'north_shore', 'dc_beacon', '数据中心航标红灯')
    elif L == 379:
        T('building'); add(e, 'north_shore', 'plant', '北岸淡化厂', unique=True)
    elif L == 380:
        T('prop'); add(e, 'north_shore', 'plant_light', '淡化厂灯条')
    elif L == 383:
        T('building'); e['is_stack'] = True; add(e, 'north_shore', 'stack', '淡化厂烟囱')
    elif L == 385:
        T('prop'); add(e, 'north_shore', 'stack_light', '烟囱航标灯')
    else:
        raise SystemExit(f'unhandled line {L} {fn}')

# ---- sea extras
for e in ents:
    if e.get('role') == 'strait':
        e['temp_field'] = {'base_c': 30.2, 'plume_peak_above_base_c': 8.0, 'plume_axis_start_xz': [-250, -1165], 'plume_axis_end_xz': [250, -980],
                           'width_m': '30 + 170*s', 'decay': 'exp(-1.6*s)', 'note': 'seaTemp(x,z) in world.js:27-37; per-vertex field, not a single temp'}
        e['grid'] = {'segments': [128, 46]}
        e['temp_c'] = 30.2
        e['material'] = 'sea_water'

# ---- puddles (scatter): positions come from TX.rng(7) in textures.js which is not in the upload
puddle_calls = [o for o in tops if o['kind'] == 'Mesh' and o['line'][0][1] == 103]
assert len(puddle_calls) == 26
e = {'type': 'scatter', 'pos': v3([2.5, 0.012, -39]), 'size': v3([135, 0, 18]), 'count': 26, 'temp_c': 29.0, 'material': 'puddle',
     'scatter': {'seed': 7, 'rng': 'TX.rng(7) (textures.js, not provided)', 'x_range': [-65, 70], 'z_range': [-48, -30], 'w_range': [1.5, 5.0], 'd_range': [1.0, 3.5], 'rot_z': 'random'},
     'positions_exact': False, 'source': 'src/world.js:103 buildWorld()', 'asset': {'mode': 'whitebox', 'ref': None}}
add(e, 'road', 'puddles', '积水坑（随机散布）', unique=True)

# ---- addBox colliders
LROLE = {122: ('seawall', 'railing', '海堤栏杆碰撞'), 186: ('causeway', 'gate_block', '关卡封堵碰撞'), 316: ('road', 'npc_faiz_body', '法伊兹身体碰撞'),
         329: ('road', 'ebike_body', '电动单车碰撞'), 336: ('boundary', 'hoarding_south', '围挡南墙碰撞'), 338: ('boundary', 'hoarding_side', '围挡侧墙碰撞')}
for c in raw['colliders']:
    if c['src'] != 'addBox':
        continue
    L = c['line'][0][1]
    zone, role, nm = LROLE[L]
    mn, mx = c['min'], c['max']
    e = {'type': 'collider', 'pos': v3([(mn[i] + mx[i]) / 2 for i in range(3)]), 'size': v3([mx[i] - mn[i] for i in range(3)]), 'shape': 'box',
         'collide': {'climb': c['opts'].get('climb', True) is not False, 'occluder': c['opts'].get('occluder', True) is not False},
         'source': src_str({'line': c['line']}), 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, zone, role, nm)

# ---- roofs (rain occlusion), order = W.roofs push order
roof_ids = ['hdb47', 'hdb48', 'hdb50', 'hdb52', 'hawker']
for z_, r in zip(roof_ids, raw['roofs']):
    e = {'type': 'roof', 'pos': v3([(r['x0'] + r['x1']) / 2, r['y'], (r['z0'] + r['z1']) / 2]), 'size': v3([r['x1'] - r['x0'], 0.0, r['z1'] - r['z0']]),
         'rect': {'x0': r4(r['x0']), 'x1': r4(r['x1']), 'z0': r4(r['z0']), 'z1': r4(r['z1']), 'y': r4(r['y'])},
         'source': 'src/world.js:231 hdb()' if z_ != 'hawker' else 'src/world.js:266 buildWorld()', 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, z_, 'rain_roof', {'hawker': '熟食中心雨棚区域'}.get(z_, f'{z_[3:]}座架空层雨棚区域'), unique=True)

# ---- gameplay points from ch0.json (positions cross-checked with world.js POS)
byid = {e['id']: e for e in ents}
reads = ch0['reads']
anchor = {'terminal': 'hawker.terminal_body', 'cabinet': 'cable_enclosure.cabinet_body', 'buoy': 'seawall.buoy_port_body'}
zone_of_read = {'terminal': 'hawker', 'cabinet': 'cable_enclosure', 'buoy': 'seawall'}
for key, r in reads.items():
    a = byid[anchor[key]]
    e = {'type': 'reading_point', 'pos': v3(r['pos']), 'temp_c': a.get('temp_c'), 'key': key, 'hold_s': r['hold'], 'brain_heat': r['heat'],
         'interact_radius_m': 2.0, 'check_pos': v3(r['check']), 'objective': r['objective'], 'anchor': anchor[key],
         'source': 'src/world.js:9-23 POS + godot/story/ch0.json reads.' + key + ' + src/story.js:7-19', 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, zone_of_read[key], f'read_{key}', r['name'], unique=True)
talk_anchor = {'tan': ('hawker', 'hawker.npc_tan'), 'faiz': ('road', 'road.npc_faiz'), 'auntie': ('hdb47', 'hdb47.npc_auntie')}
for t in ch0['talk']:
    zone, an = talk_anchor[t['id']]
    e = {'type': 'talk_point', 'pos': v3(t['pos']), 'key': t['id'], 'who': t['who'], 'radius_m': t['r'], 'lines': t['lines'], 'anchor': an,
         'source': 'src/world.js:9-23 POS + godot/story/ch0.json talk + src/story.js:22-40', 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, zone, f'talk_{t["id"]}', t['who'], unique=True)
look_zone = {'board': ('promenade', 'promenade.board_face'), 'sign': ('hawker', 'hawker.stall_w0_sign'), 'hoarding': ('boundary', 'boundary.hoarding_poster'), 'wake': ('hdb47', 'hdb47.wake_altar')}
for l in ch0['look']:
    zone, an = look_zone[l['id']]
    e = {'type': 'look_point', 'pos': v3(l['pos']), 'key': l['id'], 'label': l['label'], 'radius_m': l['r'], 'look_text': l['text'], 'yao': l['yao'], 'anchor': an,
         'source': 'src/world.js:9-23 POS + godot/story/ch0.json look + src/story.js:42-52', 'asset': {'mode': 'whitebox', 'ref': None}}
    if 'seg_x' in l:
        e['seg_x'] = l['seg_x']
    add(e, zone, f'look_{l["id"]}', l['label'], unique=True)
st = ch0['stack']
e = {'type': 'look_point', 'pos': v3(st['pos']), 'key': 'stack', 'label': st['marker'], 'radius_m': None, 'look_text': st['early'], 'yao': None,
     'anchor': 'north_shore.stack_00', 'targets': [v3(t) for t in st['targets']], 'assist_deg': st['assist_deg'], 'dwell_s': st['dwell'], 'brain_heat': st['heat'],
     'objective_look': True, 'source': 'godot/story/ch0.json stack (+ src/world.js:383 stacks)', 'asset': {'mode': 'whitebox', 'ref': None}}
add(e, 'north_shore', 'look_stack', st['marker'], unique=True)

sp = ch0['spawn']
e = {'type': 'player_spawn', 'pos': v3(sp['pos']), 'yaw_rad': sp['yaw'], 'source': 'src/world.js:9 POS.spawn + ch0.json spawn', 'asset': {'mode': 'whitebox', 'ref': None}}
add(e, 'hdb47', 'player_spawn', '陆遥出生点', unique=True)

# POS constants not referenced by story/main (markers only)
for key, (p, nm, zone) in {'plant': ((-250, 60, -1200), '淡化厂位置标记（POS.plant）', 'north_shore'),
                           'westDC': ((-520, 40, -1190), '西侧数据中心标记（POS.westDC）', 'north_shore'),
                           'eastDC': ((430, 40, -1190), '东侧数据中心标记（POS.eastDC）', 'north_shore')}.items():
    e = {'type': 'marker', 'pos': v3(p), 'key': key, 'used_by_prototype': False, 'source': 'src/world.js:19-22 POS.' + key, 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, zone, 'marker_' + {'plant': 'plant', 'westDC': 'west_dc', 'eastDC': 'east_dc'}[key], nm, unique=True)

# ---- robots: parse main.js robots.add(...) calls (authoritative for the running prototype) and compare to ch0.json in the validator
calls = re.findall(r"robots\.add\('(\w+)',\s*(\[\[.*?\]\])\s*(?:,\s*(\{.*?\}))?\);", main_js)
def js_obj(s):
    d = {}
    for k, v in re.findall(r'(\w+):\s*([^,}]+)', s):
        d[k] = True if v.strip() == 'true' else float(v)
    return d
ROBOT_ZONE = {'care': 'hawker', 'delivery': 'road', 'cleaner': 'promenade', 'dog': 'cable_enclosure'}
dog_i = 0
for n, (typ, path_s, opt_s) in enumerate(calls):
    path = json.loads(path_s)
    opts = js_obj(opt_s) if opt_s else {}
    zone = ROBOT_ZONE[typ]
    if typ == 'dog':
        zone = 'causeway' if opts.get('sentry') else 'cable_enclosure'
    cfg = ch0['robots']['types'][typ]
    rid = f'robot_{typ}' + ('_sentry' if opts.get('sentry') else '')
    pts = [{'pos': v3([p[0], 0.0, p[1]]), **({'look_yaw_rad': p[2]} if len(p) > 2 else {})} for p in path]
    e = {'type': 'robot_spawn', 'pos': pts[0]['pos'], 'robot_type': typ, 'robot_name': cfg['name'], 'sentry': bool(opts.get('sentry')),
         'scan_amp_rad': opts.get('scan', 0.0), 'yaw_rad': opts.get('yaw', 0.0), 'path_ref': f'{zone}.{rid}_path', 'waypoint_count': len(pts),
         'source': f'src/main.js:{44 + n} robots.add', 'asset': {'mode': 'whitebox', 'ref': None}}
    add(e, zone, rid, f'{cfg["name"]}出生点', unique=True)
    pe = {'type': 'waypoint_path', 'pos': pts[0]['pos'], 'robot_type': typ, 'loop': 'cycle' if len(pts) > 1 else 'static', 'points': pts, 'spawn_ref': e['id'],
          'source': f'src/main.js:{44 + n} robots.add', 'asset': {'mode': 'whitebox', 'ref': None}}
    pe['id'] = f'{zone}.{rid}_path'; pe['zone'] = zone; pe['role'] = rid + '_path'; pe['name'] = f'{cfg["name"]}巡逻路径'
    ents.append(pe)

# ---- meta
counts = collections.Counter(e['type'] for e in ents)
TYPES_ORDER = ['sky', 'sea', 'ground', 'building', 'roof', 'collider', 'prop', 'instanced_prop', 'scatter', 'sign', 'figure', 'light', 'marker',
               'player_spawn', 'reading_point', 'talk_point', 'look_point', 'robot_spawn', 'waypoint_path']
assert set(counts) <= set(TYPES_ORDER), set(counts) - set(TYPES_ORDER)
meta = {
    'schema_version': 1,
    'chapter': 'ch0',
    'title': '第0章「热账」街区布局（南埠·东堤）',
    'generated_from': ['src/world.js', 'src/main.js', 'godot/story/ch0.json', 'src/story.js (cross-check)'],
    'units': 'metres (prototype). Angles in radians. Temperatures in degrees Celsius.',
    'axis_convention': 'Prototype: Y up, -Z north, +X east (right-handed three.js). pos is the geometric centre of the shape; size is the local (pre-rotation) full extent [x,y,z]. rot_y rotates about +Y; with rot_y=0 a plane faces +Z.',
    'ue_conversion': 'UE(x, y, z) = (-proto.z * 100, proto.x * 100, proto.y * 100)   // cm; UE +X = north, +Y = east, +Z = up (AGENTS.md section 1)',
    'ue_size_and_yaw': 'UE_extent = (size.z*100, size.x*100, size.y*100) (X,Y,Z); UE_yaw_deg = 180 - degrees(rot_y). Check: a plane with rot_y=0 faces proto +Z (south) = UE -X; rot_y=pi/2 faces proto +X (east) = UE yaw 90.',
    'counts_by_type': {t: counts[t] for t in TYPES_ORDER if counts[t]},
    'entity_total': len(ents),
    'collision_total': sum(1 for e in ents if 'collide' in e) ,
    'waypoint_total': sum(len(e['points']) for e in ents if e['type'] == 'waypoint_path'),
    'instance_total': sum(e['count'] for e in ents if e['type'] in ('instanced_prop', 'scatter')),
    'zones': sorted({e['zone'] for e in ents}),
    'known_gaps': ['puddle positions (TX.rng(7), textures.js not provided)', 'far-buoy blink period uses Math.random() (stored as 2.5 + jitter 1.0)',
                   'physics.js not provided: collider boxes are the mesh AABB (addMeshCollider) or the explicit addBox min/max'],
}
KEY_ORDER = ['id', 'type', 'name', 'zone', 'role', 'pos', 'size', 'shape', 'rot_x', 'rot_y', 'rot_z', 'temp_c', 'material', 'source']
def ordered(e):
    out = {k: e[k] for k in KEY_ORDER if k in e}
    out.update({k: v for k, v in e.items() if k not in out})
    return out
ents = [ordered(e) for e in ents]
doc = {'meta': meta, 'entities': ents}
json.dump(doc, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('entities', len(ents), dict(counts), 'collide', meta['collision_total'])
