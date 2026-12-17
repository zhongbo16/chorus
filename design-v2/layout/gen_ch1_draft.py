#!/usr/bin/env python3
"""Generate nanbu_ch1_draft.json (white-box draft, chapter 1). Pure stdlib.
Usage: python3 -I gen_ch1_draft.py   (run from anywhere; writes next to this file)
Every number that is a guess is tagged in `source` with 'draft:guess' or '...guess'."""
import json, math, os, copy

HERE = os.path.dirname(os.path.abspath(__file__))
ch0 = json.load(open(os.path.join(HERE, 'nanbu_ch0.json'), encoding='utf-8'))
story = json.load(open(os.path.join(HERE, '..', 'story', 'ch1.json'), encoding='utf-8'))

F = 52.0            # floor 14 level (13 storeys x 4.0 m)  GUESS
WALL_H = 3.6        # slab-to-ceiling                        GUESS
RACK_H = 3.0        # rack height                            GUESS
NICHE_W, NICHE_H, NICHE_D = 0.20, 0.30, 0.04   # bible 20 x 30 cm; depth of the face plate = guess
CORR_LEN = 60.0     # bible
CORR_W = 2.0        # GUESS
RACK_D = 0.5        # GUESS
WT = 0.2            # wall thickness GUESS
COLS = round(CORR_LEN / NICHE_W)
ROWS = int(RACK_H / NICHE_H + 1e-9)

ents = []
counters = {}
ASSET = {"mode": "whitebox", "ref": None}
BIBLE_L = "draft:BIBLE_v2.md 公司骨灰楼·布局"
G = "draft:guess"


def r3(v):
    return round(v, 4)


def add(zone, role, typ, name, pos, source, size=None, multi=False, **kw):
    if multi:
        n = counters.get((zone, role), 0)
        counters[(zone, role)] = n + 1
        eid = f"{zone}.{role}_{n:02d}"
    else:
        eid = f"{zone}.{role}"
    e = {"id": eid, "type": typ, "name": name, "zone": zone, "role": role,
         "pos": [r3(v) for v in pos]}
    if size is not None:
        e["size"] = [r3(v) for v in size]
    e.update(kw)
    e["source"] = source
    e["asset"] = copy.deepcopy(ASSET)
    ents.append(e)
    return e


SOLID = {"climb": True, "occluder": True}
GLASS = {"climb": False, "occluder": False}


def box_xz(zone, role, x0, x1, z0, z1, y0, y1, name, source, collide=SOLID, multi=False, typ="prop", **kw):
    kw2 = dict(shape="box", **kw)
    if collide is not None:
        kw2["collide"] = dict(collide)
    return add(zone, role, typ, name, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), source,
               size=(x1 - x0, y1 - y0, z1 - z0), multi=multi, **kw2)


def wall(zone, role, x0, x1, z0, z1, level_y, name, source, collide=SOLID, color="#9aa3ad", material="concrete", h=WALL_H):
    return box_xz(zone, role, x0, x1, z0, z1, level_y, level_y + h, name, source, collide=collide, multi=True,
                  temp_c=29, material=material, color=color)


def floor(zone, role, x0, x1, z0, z1, y, name, source, color="#2b2e33"):
    return add(zone, role, "ground", name, ((x0 + x1) / 2, y, (z0 + z1) / 2), source,
               size=(x1 - x0, 0.0, z1 - z0), shape="plane", temp_c=29, material="tile_floor", color=color)


def light(zone, x, y, z, source, name="日光灯", intensity=12):
    return add(zone, "fluo_light", "light", name, (x, y, z), source, multi=True,
               light={"color": "#e6f0ff", "intensity": intensity, "distance_m": 8.0, "decay": 1.7})


# ------------------------------------------------------------------ 14F floors
S_PLAN = "draft:guess (平面布局：三条走廊+中枢+电梯厅；数字见 README_ch1 表)"
floor("lift_hall", "floor", -20, -14, -4, 4, F, "14层电梯厅地面", "draft:BIBLE_v2.md 公司骨灰楼·威胁（电梯厅）；尺寸 guess", "#34383e")
floor("hub", "floor", -14, 0, -9, 9, F, "14层中枢大厅地面", "draft:BIBLE_v2.md 公司骨灰楼·布局（中央玻璃房）；尺寸 guess")
floor("office", "floor", -10, -5, -3, 3, F, "清盘人事务所地面", "draft:BIBLE_v2.md 公司骨灰楼·布局（玻璃房）；尺寸 guess", "#3a3d44")
for cz, c in (("corr_a", -3.0), ("corr_b", 0.0), ("corr_c", 3.0)):
    floor(cz, "floor", 0, CORR_LEN, c - CORR_W / 2, c + CORR_W / 2, F, f"走廊{cz[-1].upper()}地面",
          "draft:BIBLE_v2.md 公司骨灰楼·布局（三条60 m走廊）；宽2.0 m guess")
floor("east_end", "floor", 60, 62, -4, 4, F, "东端横向通道地面", "draft:ch1.json reads.active.place（走廊尽头靠窗）；通道本身 guess")

# ------------------------------------------------------------------ 14F walls
LV = F
wall("lift_hall", "wall", -20.2, -20, -4.2, 4.2, LV, "电梯厅西墙（电梯门所在）", S_PLAN)
wall("lift_hall", "wall", -20.2, -14, -4.2, -4, LV, "电梯厅北墙", S_PLAN)
wall("lift_hall", "wall", -20.2, -14, 4, 4.2, LV, "电梯厅南墙", S_PLAN)
wall("hub", "wall", -14.2, -14, -9.2, -1.5, LV, "中枢西墙（北段，门洞宽3.0 m）", S_PLAN)
wall("hub", "wall", -14.2, -14, 1.5, 9.2, LV, "中枢西墙（南段）", S_PLAN)
wall("hub", "wall", -14.2, 0, -9.2, -9, LV, "中枢北墙（四百家同日注销墙的背板）", S_PLAN)
wall("hub", "wall", -14.2, 0, 9, 9.2, LV, "中枢南墙", S_PLAN)
wall("hub", "wall", -0.2, 0, -9, -4, LV, "中枢东墙（北段，走廊口2.0 m）", S_PLAN)
wall("hub", "wall", -0.2, 0, 4, 9, LV, "中枢东墙（南段）", S_PLAN)
wall("east_end", "wall", 60, 62.2, -4.2, -4, LV, "东端通道北墙", S_PLAN)
wall("east_end", "wall", 60, 62.2, 4, 4.2, LV, "东端通道南墙", S_PLAN)
wall("east_end", "wall", 62, 62.2, -4.2, 4.2, LV, "东端通道东墙（窗墙）", S_PLAN)

# glass liquidator's office (door 1.4 m on the east face)
OFF = "draft:BIBLE_v2.md 公司骨灰楼·布局（清盘人事务所的玻璃房）；尺寸与门位 guess"
wall("office", "glass", -10, -5, -3.05, -2.95, LV, "事务所玻璃墙（北）", OFF, GLASS, "#9fc4d6", "glass")
wall("office", "glass", -10, -5, 2.95, 3.05, LV, "事务所玻璃墙（南）", OFF, GLASS, "#9fc4d6", "glass")
wall("office", "glass", -10.05, -9.95, -3, 3, LV, "事务所玻璃墙（西）", OFF, GLASS, "#9fc4d6", "glass")
wall("office", "glass", -5.05, -4.95, -3, -0.7, LV, "事务所玻璃墙（东，北段）", OFF, GLASS, "#9fc4d6", "glass")
wall("office", "glass", -5.05, -4.95, 0.7, 3, LV, "事务所玻璃墙（东，南段）", OFF, GLASS, "#9fc4d6", "glass")
box_xz("office", "desk", -8.8, -7.2, -2.4, -1.6, F, F + 0.75, "清盘人办公桌", "draft:guess", material="table_top", color="#5b4a3a", temp_c=29)
add("office", "sign_office", "sign", "清盘人事务所门牌", (-5.0, F + 2.1, 0.0), OFF + "（门牌文字 guess）", size=(0.8, 0.25, 0.0),
    shape="plane", rot_y=-1.5708, material="sign_screen", text=["清盘人事务所"], temp_c=29)

# ------------------------------------------------------------------ racks, trays, ladders
RK = "draft:BIBLE_v2.md 公司骨灰楼·布局（两侧格架到顶）；架高3.0 m、进深0.5 m guess"
racks = [("corr_a", "rack_north", -4.5, -4.0, "A 北侧外排格架"),
         ("corr_a", "rack_block_ab", -2.0, -1.0, "A/B 之间背靠背格架"),
         ("corr_b", "rack_block_bc", 1.0, 2.0, "B/C 之间背靠背格架"),
         ("corr_c", "rack_south", 4.0, 4.5, "C 南侧外排格架")]
for z, role, z0, z1, nm in racks:
    box_xz(z, role, 0, CORR_LEN, z0, z1, F, F + RACK_H, nm, RK, temp_c=29, material="metal", color="#6d7480")
TR = "draft:BIBLE_v2.md 公司骨灰楼·布局（格架顶上的线槽可以爬）；尺寸 guess"
for i, zc in enumerate((-4.25, -1.5, 1.5, 4.25)):
    box_xz("hub" if False else ("corr_a" if i < 2 else "corr_c"), "cable_tray", 0, CORR_LEN, zc - 0.2, zc + 0.2,
           F + RACK_H, F + RACK_H + 0.1, "格架顶线槽（可爬）", TR, collide={"climb": True, "occluder": False}, multi=True,
           temp_c=29, material="dark_metal", color="#3b4048")
LD = "draft:BIBLE_v2.md 公司骨灰楼·布局（带轮的梯子）；位置与尺寸 guess"
box_xz("corr_a", "ladder", 30, 30.8, -2.55, -2.0, F, F + 3.2, "滚轮梯（靠A南排）", LD, multi=True, temp_c=29, material="metal", color="#c9a227")
box_xz("corr_c", "ladder", 20, 20.8, 3.45, 4.0, F, F + 3.2, "滚轮梯（靠C南排）", LD, multi=True, temp_c=29, material="metal", color="#c9a227")

# ------------------------------------------------------------------ niches (instanced) -- six faces
NB = "draft:BIBLE_v2.md 公司骨灰楼·布局（60 m走廊、每格20×30 cm、两侧到顶）；架高与面板厚 guess"
faces = [("corr_a", "niches_n", -4.0, 0.0, "走廊A北面"), ("corr_a", "niches_s", -2.0, math.pi, "走廊A南面"),
         ("corr_b", "niches_n", -1.0, 0.0, "走廊B北面"), ("corr_b", "niches_s", 1.0, math.pi, "走廊B南面"),
         ("corr_c", "niches_n", 2.0, 0.0, "走廊C北面"), ("corr_c", "niches_s", 4.0, math.pi, "走廊C南面")]
face_info = {}
for zone, role, zf, rot, nm in faces:
    sgn = 1.0 if rot == 0.0 else -1.0
    zc = zf + sgn * NICHE_D / 2
    inst = []
    for i in range(COLS):
        x = NICHE_W / 2 + NICHE_W * i
        for j in range(ROWS):
            y = F + NICHE_H / 2 + NICHE_H * j
            d = {"pos": [r3(x), r3(y), r3(zc)]}
            if rot:
                d["rot_y"] = round(rot, 4)
            inst.append(d)
    add(zone, role, "instanced_prop", f"{nm}格位（实例化）", inst[0]["pos"], NB,
        size=(NICHE_W, NICHE_H, NICHE_D), shape="box", temp_c=29, material="metal", color="#aab1ba",
        instances=inst, count=len(inst))
    face_info[(zone, role)] = (zf, sgn)
    add(zone, "led_" + role[-1], "scatter", f"{nm}状态灯（按比例撒点，非逐格）", (CORR_LEN / 2, F + RACK_H / 2, zc),
        "draft:BIBLE_v2.md 公司骨灰楼·光（琥珀=清算中、绿=存续、不亮=已注销）；三种比例 guess",
        size=(CORR_LEN, RACK_H, 0.02), count=len(inst),
        scatter={"seed": 1, "per_instance_of": f"{zone}.{role}",
                 "states": {"amber_in_liquidation": 0.88, "green_active": 0.04, "dark_deregistered": 0.08},
                 "mix_is_guess": True},
        positions_exact=False, emissive=True, material="emissive")

# 400-company same-day wall on the hub north wall: 8 m x 3 m of niches = 400 (width derived from 400)
SD = "draft:BIBLE_v2.md 公司骨灰楼·环境叙事（一整面墙四百家同日注册同日注销）；8 m 宽由 400 反推，位置 guess"
inst = []
sdc = round(400 / ROWS)
for i in range(sdc):
    x = -13.0 + NICHE_W / 2 + NICHE_W * i
    for j in range(ROWS):
        inst.append({"pos": [r3(x), r3(F + NICHE_H / 2 + NICHE_H * j), r3(-9.0 + NICHE_D / 2)]})
add("hub", "same_day_wall", "instanced_prop", "同日注册同日注销墙（400格，全部不亮）", inst[0]["pos"], SD,
    size=(NICHE_W, NICHE_H, NICHE_D), shape="box", temp_c=29, material="metal", color="#7a8089", instances=inst, count=len(inst))
add("hub", "sign_same_day", "sign", "同日墙铭牌说明", (-9.0, F + 3.25, -8.98), SD + "；牌上文字 guess", size=(2.4, 0.2, 0.0),
    shape="plane", material="sign_screen", text=["四百家 · 同日注册 · 同日注销"], temp_c=29)

# ------------------------------------------------------------------ hero niches (B-0417 idle, B-0388 Ninghai) and story props
NX, NJ = 294, 4   # column / row index of B-0388 (x = 58.9, row 4 -> eye level)  GUESS (numbering scheme unknown)
ninghai_x = NICHE_W / 2 + NICHE_W * NX
idle_x = NICHE_W / 2 + NICHE_W * (NX - 1)
ny = F + NICHE_H / 2 + NICHE_H * NJ
zface = -1.0 + NICHE_D / 2
POSG = "draft:ch1.json reads.active.place（走廊尽头靠窗）；列/行位置 guess（编号规则未知）"
add("corr_b", "niche_b0388", "prop", "宁海数据格 B-0388", (ninghai_x, ny, zface), POSG, size=(NICHE_W, NICHE_H, NICHE_D + 0.01),
    shape="box", temp_c=29, material="metal", color="#c8ccd2")
add("corr_b", "heat_b0388_0210", "marker", "B-0388 热源：02:10 起 33 °C（时间触发，schema 无此字段，加载端须自行切换）",
    (ninghai_x, ny, zface), "draft:BIBLE_v2.md 公司骨灰楼·热读（02:10 之后只有宁海数据那一格是 33 °C）；ch1.json reads.active（+4 °C）",
    key="heat_0210", used_by_prototype=False, temp_c=33)
add("corr_b", "niche_b0417", "prop", "空闲邻格 B-0417", (idle_x, ny, zface),
    "draft:ch1.json reads.idle（邻格 B-0417）；位置 guess（与宁海格紧邻，见冲突清单）", size=(NICHE_W, NICHE_H, NICHE_D + 0.01),
    shape="box", temp_c=29, material="metal", color="#c8ccd2")
add("corr_b", "sign_b0388", "sign", "宁海数据铭牌", (ninghai_x, ny + 0.06, zface + 0.026),
    "draft:BIBLE_v2.md 公司骨灰楼·环境叙事（铭牌文字原文）", size=(0.18, 0.1, 0.0), shape="plane",
    material="sign_screen", text=["宁海数据（清算中）· 清盘人：陆衡"], temp_c=29)
add("corr_b", "sign_marker_0210", "sign", "铭牌角上的记号笔字 02:10", (ninghai_x + 0.06, ny - 0.02, zface + 0.026),
    "draft:ch1.json look.marker（铭牌右下角记号笔 02:10）", size=(0.05, 0.03, 0.0), shape="plane",
    material="sign_painted", text=["02:10"], temp_c=29)
add("corr_b", "sign_b0417", "sign", "邻格 B-0417 铭牌", (idle_x, ny + 0.06, zface + 0.026),
    "draft:ch1.json reads.idle（邻格 B-0417）", size=(0.18, 0.1, 0.0), shape="plane",
    material="sign_screen", text=["B-0417", "清算中"], temp_c=29)
add("corr_b", "sign_vent", "sign", "出风口牌子", (30.0, F + 3.55, 0.0), "draft:ch1.json look.vent（出风口的牌子：18 °C · 本楼无人值守）",
    size=(0.8, 0.3, 0.0), shape="plane", rot_x=1.5708, material="sign_screen", text=["18 °C · 本楼无人值守"], temp_c=18)
flower_x = NICHE_W / 2 + NICHE_W * 157
add("corr_c", "plastic_flower", "prop", "一朵塑料花（放在格里）", (flower_x, F + NICHE_H / 2 + NICHE_H * 6, 2.0 + 0.06),
    "draft:BIBLE_v2.md 公司骨灰楼·环境叙事（有一格里放着一朵塑料花）；哪一格 guess", size=(0.06, 0.12, 0.06), shape="box",
    temp_c=29, material="plastic", color="#d96a8a")
add("east_end", "window", "prop", "东端落地窗", (61.95, F + 1.8, 0.0), "draft:ch1.json reads.active.place（走廊尽头靠窗）；尺寸 guess",
    size=(7.0, 2.2, 0.0), shape="plane", rot_y=-1.5708, material="glass", color="#27323f", temp_c=29)

# ------------------------------------------------------------------ lights 14F
LT = "draft:BIBLE_v2.md 公司骨灰楼·光（冷白荧光灯）；间距、强度 guess"
for zone, zc in (("corr_a", -3.0), ("corr_b", 0.0), ("corr_c", 3.0)):
    for k in range(10):
        light(zone, 3 + 6 * k, F + 3.4, zc, LT)
for x, z in ((-11, -6.5), (-11, 6.5), (-3, -6.5), (-3, 6.5)):
    light("hub", x, F + 3.4, z, LT)
light("lift_hall", -17, F + 3.4, 0, LT)
light("east_end", 61, F + 3.4, 0, LT)
light("office", -7.5, F + 3.4, 0, LT)

# ------------------------------------------------------------------ ground-floor lobby
LB = "draft:ch1.json spawn / talk.louguan / talk.raman1 / look.nanyin_point（一楼大堂）；平面尺寸 guess"
floor("lobby", "floor", -56, -36, -8, 8, 0.0, "一楼大堂地面", LB, "#3b3f46")
wall("lobby", "wall", -56.2, -35.8, -8.2, -8, 0.0, "大堂北墙（电梯所在）", LB)
wall("lobby", "wall", -56.2, -35.8, 8, 8.2, 0.0, "大堂南墙", LB)
wall("lobby", "wall", -56.2, -56, -8, 8, 0.0, "大堂西墙（街门，未建模）", LB)
wall("lobby", "wall", -36, -35.8, -8, 8, 0.0, "大堂东墙", LB)
add("lobby", "lift_doors", "prop", "电梯门（视觉）", (-40.0, 1.1, -7.98), "draft:ch1.json spawn（大堂，电梯口）；尺寸 guess", size=(2.0, 2.2, 0.0),
    shape="plane", material="metal", color="#8b929c", temp_c=29)
add("lobby", "lift_gate", "marker", "电梯口（与 14 层 lift_hall.lift_gate 配对，竖向移动 52 m）", (-40.0, 0.0, -7.0),
    "draft:ch1.json spawn + BIBLE_v2.md 公司骨灰楼（办公楼第14层）；配对规则是 draft:guess", key="lift_gate", used_by_prototype=False)
add("lift_hall", "lift_gate", "marker", "14 层电梯口（与大堂 lobby.lift_gate 配对）", (-18.8, F, 0.0),
    "draft:BIBLE_v2.md 公司骨灰楼（办公楼第14层）；位置 guess", key="lift_gate", used_by_prototype=False)
add("lift_hall", "lift_doors", "prop", "14 层电梯门（视觉）", (-19.98, F + 1.1, 0.0), "draft:guess", size=(2.0, 2.2, 0.0), shape="plane",
    rot_y=1.5708, material="metal", color="#8b929c", temp_c=29)
box_xz("lobby", "service_desk", -49.5, -46.5, -3.4, -2.6, 0.0, 0.9, "楼管服务台", "draft:ch1.json talk.louguan.place（大堂服务台后）；尺寸位置 guess",
       temp_c=29, material="table_top", color="#6a5a48")
add("lobby", "visitor_book", "prop", "访客登记簿（翻开的纸质簿）", (-48.3, 0.92, -2.95), "draft:ch1.json look.visitor（服务台上一本翻开的纸质簿）；尺寸 guess",
    size=(0.4, 0.04, 0.3), shape="box", temp_c=29, material="poster", color="#e9e4d8")
box_xz("lobby", "nanyin_counter", -38.4, -37.6, 2.0, 6.0, 0.0, 1.0, "南音服务点柜台", "draft:ch1.json look.nanyin_point（大堂东侧，柜台）；尺寸 guess",
       temp_c=29, material="table_top", color="#5d5246")
add("lobby", "nanyin_terminal", "prop", "南音服务点旧终端（琥珀色字符屏）", (-38.0, 1.17, 3.0), "draft:ch1.json look.nanyin_point（琥珀色字符屏的旧终端）；尺寸 guess",
    size=(0.4, 0.35, 0.3), shape="box", temp_c=31, material="emissive", color="#ffb347", emissive=True)
add("lobby", "ink_pad", "prop", "印泥与印章", (-38.0, 1.02, 4.4), "draft:ch1.json look.nanyin_point（盖章的印泥）；尺寸 guess",
    size=(0.15, 0.04, 0.1), shape="box", temp_c=29, material="solid_8a1c1c", color="#8a1c1c")
box_xz("lobby", "lottery_machine", -37.1, -36.5, 5.1, 5.7, 0.0, 0.9, "玻璃球摇号机（没接线）", "draft:ch1.json look.nanyin_point（柜台后面一台玻璃球摇号机）；位置 guess",
       temp_c=29, material="plastic_white", color="#cfd8de")
for x, z in ((-52, -4), (-52, 4), (-44, -4), (-44, 4)):
    light("lobby", x, 3.2, z, "draft:guess（大堂灯光无出处）", name="大堂日光灯")

# ------------------------------------------------------------------ figures
def figure_parts(coat, apron):
    base = [p for p in next(e for e in ch0["entities"] if e["id"] == "hawker.npc_tan")["parts"]]
    out = []
    for p in base:
        if not apron and p["color"] == "#e9e4d8":
            continue
        q = dict(p)
        if q["color"] == "#4c5560":
            q["color"] = coat
        out.append(q)
    return out


add("lobby", "npc_raman", "figure", "拉曼女士", (-36.9, 0.0, 4.0), "draft:ch1.json talk.raman1（纱丽、挂绳工牌）；位置 guess",
    size=(0.6, 1.65, 0.6), shape="figure", rot_y=-1.5708, temp_c=31.5, material="figure_clothes", temp_head_c=34.5,
    figure={"seated": False, "apron": False, "coat": "#a3315a", "pants": "#22252b", "skin": "#a9744f", "hair": "#1a1512"},
    parts=figure_parts("#a3315a", False), has_collider_entry=False)
add("corr_b", "npc_lu_heng", "figure", "陆衡（结尾出场，状态触发；schema 无出现时机字段）", (2.5, F, 0.0),
    "draft:ch1.json talk.lu_heng（走廊入口）+ ending（脚步声）；站位 guess", size=(0.6, 1.75, 0.6), shape="figure",
    rot_y=1.5708, temp_c=31.5, material="figure_clothes", temp_head_c=34.5,
    figure={"seated": False, "apron": False, "coat": "#3b4452", "pants": "#1d2026", "skin": "#c49272", "hair": "#4a4a4a"},
    parts=figure_parts("#3b4452", False), has_collider_entry=False)

# ------------------------------------------------------------------ spawn, robots
add("lobby", "player_spawn", "player_spawn", "陆遥出生点（大堂电梯口）", (-40.0, 0.0, -5.5),
    "draft:ch1.json spawn（公司骨灰楼大堂，电梯口）；朝向 guess", yaw_rad=0.0)


def robot(zone, role, rtype, rname, pts, loop, src, yaw=0.0, y=0.0):
    sp = f"{zone}.robot_{role}"
    pp = f"{zone}.robot_{role}_path"
    add(zone, f"robot_{role}", "robot_spawn", f"{rname}出生点", (pts[0][0], y, pts[0][1]), src, robot_type=rtype, robot_name=rname,
        sentry=False, scan_amp_rad=0.0, yaw_rad=yaw, path_ref=pp, waypoint_count=len(pts))
    add(zone, f"robot_{role}_path", "waypoint_path", f"{rname}巡逻路径", (pts[0][0], y, pts[0][1]), src, robot_type=rtype, loop=loop,
        points=[{"pos": [r3(x), y, r3(z)]} for x, z in pts], spawn_ref=sp)


robot("lift_hall", "guide", "care", "导览员", [(-18.0, -3.0), (-16.0, -3.0), (-16.0, 3.0), (-18.0, 3.0)], "cycle",
      "draft:BIBLE_v2.md 公司骨灰楼·威胁（电梯厅有一台导览员）；类型用 care，路线 guess", y=F)
robot("corr_a", "cleaner", "cleaner", "清洁机器人",
      [(1.5, -3.25), (59.0, -3.25), (61.0, -3.25), (61.0, 2.75), (59.0, 2.75), (1.5, 2.75), (-2.0, 2.75), (-2.0, -3.25)], "cycle",
      "draft:BIBLE_v2.md 公司骨灰楼·威胁（夜里有清洁机器人）；路线 guess", y=F)
robot("lobby", "louguan", "care", "楼管", [(-48.0, -4.1)], "static",
      "draft:ch1.json talk.louguan.place + robots.note（大堂服务台后、矮的社区型机器人）；静止 guess", y=0.0, yaw=0.0)

# ------------------------------------------------------------------ story points
SRC = "draft:ch1.json "
ids = {}
for key, it in story["reads"].items():
    px = {"idle": (idle_x, 0.0), "active": (ninghai_x, 0.0), "ticket": (ninghai_x + 0.3, 0.0)}[key]
    anchor = "corr_b.niche_b0417" if key == "idle" else "corr_b.niche_b0388"
    add("corr_b", f"read_{key}", "reading_point", it["name"], (px[0], ny, zface), SRC + f"reads.{key}（地点描述）；坐标 guess",
        temp_c=29, key=key, hold_s=it["hold"], brain_heat=it["heat"], interact_radius_m=2.0,
        check_pos=[r3(px[0]), F + 0.1, -0.7], objective=it["objective"], anchor=anchor)
for t in story["talk"]:
    zone, pos, anchor = {"lu_heng": ("corr_b", (2.5, F + 1.5, 0.0), "corr_b.npc_lu_heng"),
                         "louguan": ("lobby", (-48.0, 0.9, -4.1), "lobby.robot_louguan"),
                         "raman1": ("lobby", (-36.9, 1.5, 4.0), "lobby.npc_raman")}[t["id"]]
    add(zone, f"talk_{t['id']}", "talk_point", t["who"], pos, SRC + f"talk[{t['id']}]；坐标 guess", key=t["id"], who=t["who"],
        radius_m=t["r"], lines=t["lines"], anchor=anchor)
for lk in story["look"]:
    zone, pos, anchor = {
        "plates": ("corr_b", (30.0, F + 1.5, -1.0), "corr_b.niches_n"),
        "marker": ("corr_b", (ninghai_x + 0.06, ny - 0.02, zface + 0.026), "corr_b.sign_marker_0210"),
        "visitor": ("lobby", (-48.3, 0.95, -2.95), "lobby.visitor_book"),
        "vent": ("corr_b", (30.0, F + 3.55, 0.0), "corr_b.sign_vent"),
        "nanyin_point": ("lobby", (-38.0, 1.1, 4.0), "lobby.nanyin_terminal")}[lk["id"]]
    add(zone, f"look_{lk['id']}", "look_point", lk["label"], pos, SRC + f"look[{lk['id']}]；坐标 guess", key=lk["id"], label=lk["label"],
        radius_m=lk["r"], look_text=lk["text"], yao=lk["yao"], anchor=anchor)

# ------------------------------------------------------------------ meta
counts = {}
for e in ents:
    counts[e["type"]] = counts.get(e["type"], 0) + 1
m0 = ch0["meta"]
ZONES = sorted({e["zone"] for e in ents})
meta = {
    "schema_version": 1, "chapter": "ch1", "status": "draft_whitebox",
    "title": "第1章「清算中」公司骨灰楼白盒布局草稿（一楼大堂 + 14 层）",
    "generated_from": ["story/ch1.json", "bible/BIBLE_v2.md (第1章·清算中; 公司骨灰楼)", "gen_ch1_draft.py"],
    "units": m0["units"], "axis_convention": m0["axis_convention"], "ue_conversion": m0["ue_conversion"],
    "ue_size_and_yaw": m0["ue_size_and_yaw"],
    "floor_levels_y_m": {"lobby": 0.0, "f14": F}, "ceiling_height_m": WALL_H,
    "counts_by_type": counts, "entity_total": len(ents),
    "collision_total": sum(1 for e in ents if "collide" in e),
    "waypoint_total": sum(len(e["points"]) for e in ents if e["type"] == "waypoint_path"),
    "instance_total": sum(e["count"] for e in ents if e["type"] in ("instanced_prop", "scatter")),
    "zones": ZONES,
    "known_gaps": [
        "zone names (lobby, lift_hall, hub, office, corr_a, corr_b, corr_c, east_end) are not in the ch0 schema zone enum",
        "source strings start with 'draft:' and do not match the ch0 schema source pattern",
        "lift between two floors: expressed as a pair of markers with the same role 'lift_gate'",
        "time-triggered 33 C at B-0388: marker corr_b.heat_b0388_0210; baseline niche prop is 29 C",
        "Lu Heng appears only at the ending: no visibility/trigger field",
        "climbable cable trays / rolling ladders: only collide.climb exists; no vertical traversal semantics",
    ],
}
data = {"meta": meta, "entities": ents}
out = os.path.join(HERE, "nanbu_ch1_draft.json")
with open(out, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
print("wrote", out, len(ents), "entities,", meta["instance_total"], "instances")
