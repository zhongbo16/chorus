#!/usr/bin/env python3
"""Top-down map of Chapter 8 drawn from chapters/ch8/layout.json (north up). usage: make_map.py layout.json out.png
Panels: the reef; then the plant one layer at a time (ground, basement, upper), with the portals between layers."""
import json, sys, math
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib import font_manager as fm
from matplotlib.patches import Rectangle, Circle, Polygon, FancyBboxPatch
from matplotlib.lines import Line2D

src, out = sys.argv[1], sys.argv[2]
L = json.load(open(src, encoding='utf-8'))
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
fp = lambda s, w='regular': fm.FontProperties(fname=FONT, size=s, weight=w)

BG, SEA, INK, DIM = '#070b10', '#0a1118', '#dfe7ee', '#7d8b99'
CYAN, GOLD, V7, DARKPATH = '#63e6ff', '#f2c14e', '#b9b3a2', '#4d6478'
ORANGE, BLUE, GREEN, RED, AMBER = '#ff9a3c', '#6fa8ff', '#49e08a', '#ff4d4d', '#ffcf6b'

R, A, E = L['reef'], L['anchors'], L['entities']
import os
ST = json.load(open(os.path.join(os.path.dirname(os.path.abspath(src)), 'story.json'), encoding='utf-8'))
ZN = ST['v2']['zones']
LAY = L['v2']['layer_of']
Y = lambda z: -z                      # north up
XA, ZA = (-34, 46), (-207, 64)        # panel A: reef (x range, z range)
XB, ZB = (-46, 82), (-455, -184)      # panel B: plant
S = 0.082                             # inches per metre
wa, wb, h = (XA[1]-XA[0])*S, (XB[1]-XB[0])*S, (ZB[1]-ZB[0])*S
TOP = 1.55
FW = wa + 3 * wb + 2.5
fig = plt.figure(figsize=(FW, h + 0.5 + TOP), facecolor=BG)
H = h + 0.5 + TOP
axA = fig.add_axes([0.35/FW, 0.5/H, wa/FW, h/H])
axB = fig.add_axes([(0.35+wa+0.6)/FW, 0.5/H, wb/FW, h/H])
axC = fig.add_axes([(0.35+wa+wb+1.2)/FW, 0.5/H, wb/FW, h/H])
axD = fig.add_axes([(0.35+wa+2*wb+1.8)/FW, 0.5/H, wb/FW, h/H])
for ax, (x0, x1), (z0, z1) in ((axA, XA, ZA), (axB, XB, ZB), (axC, XB, ZB), (axD, XB, ZB)):
    ax.set_xlim(x0, x1); ax.set_ylim(Y(z1), Y(z0)); ax.set_aspect('equal'); ax.set_facecolor(SEA)
    ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values(): s.set_color('#1d2a36')

def rect(ax, cx, cz, sx, sz, **kw):
    ax.add_patch(Rectangle((cx - sx/2, Y(cz) - sz/2), sx, sz, **kw))
def label(ax, x, z, text, dx=0, dz=0, size=10.5, color=INK, ha='left', va='center', lead=True, weight='regular'):
    tx, ty = x + dx, Y(z + dz)
    if lead and (dx or dz):
        ax.plot([x, tx - (0.6 if ha == 'left' else -0.6 if ha == 'right' else 0)], [Y(z), ty], color=color, lw=0.6, alpha=0.55, zorder=6)
    ax.text(tx, ty, text, fontproperties=fp(size, weight), color=color, ha=ha, va=va, zorder=8)
def floor_boxes(ax, mats, color, alpha=1.0, z=3, band=(-0.95, 1.5)):
    for e in E:
        if e['type'] == 'box' and e.get('mat') in mats and band[0] <= (e['pos'][1] - e['size'][1]/2) < band[1]:
            rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor=color, edgecolor='none', alpha=alpha, zorder=z)

# ---------------- panel A: seawall, reef, north shore ----------------
ax = axA
rect(ax, 0, 12.0, 80, 14, facecolor='#2a323b', edgecolor='none', zorder=2)
rect(ax, 0, 1.2, 3.0, 7.7, facecolor='#39434e', edgecolor='none', zorder=2)
ax.plot([XA[0], XA[1]], [Y(-203)]*2, color='#000', lw=0)
floor_boxes(ax, ('breakwater',), '#2a323b', z=2)
for e in E:
    if e.get('id') == 'apron': rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor='#1d252d', edgecolor='none', zorder=1)
# warm tongue from the outfall
m = A['outfall_mouth']
for i, (rad, al) in enumerate(((22, 0.07), (17, 0.09), (12, 0.12), (7, 0.18))):
    ax.add_patch(Polygon([(m[0]-1.6, Y(m[2])), (m[0]+1.6, Y(m[2])), (m[0]+rad*0.55+3, Y(m[2]+rad)), (m[0]-rad*0.25+2, Y(m[2]+rad))], closed=True, facecolor=ORANGE, edgecolor='none', alpha=al, zorder=2))
# paths
for p in R['paths']:
    pts = [(q[0], Y(q[2])) for q in p['pts']]
    xs, ys = zip(*pts)
    if p['v7']:   kw = dict(color=V7, lw=4.2, alpha=0.95)
    elif p['lit']: kw = dict(color=CYAN, lw=3.0, alpha=0.95)
    else:         kw = dict(color=DARKPATH, lw=2.4, alpha=0.95)
    ax.plot(xs, ys, solid_capstyle='round', zorder=4, **kw)
    if p['lit']:
        ax.plot(xs, ys, color=CYAN, lw=9, alpha=0.10, solid_capstyle='round', zorder=3)
        ax.scatter(xs[2::3], ys[2::3], s=10, color='#e9fbff', zorder=5, linewidths=0)
    k = max(range(len(pts)), key=lambda i: abs(pts[i][0]))
    side = -1 if p['side'] == 'L' else 1
    col = V7 if p['v7'] else (CYAN if p['lit'] else '#9fb3c6')
    ax.text(pts[k][0] + side*1.7, pts[k][1], f"{p['min']}", fontproperties=fp(10.5, 'bold'), color=col, ha='right' if side < 0 else 'left', va='center', zorder=8)
# spur + boat
sx, sy = zip(*[(q[0], Y(q[2])) for q in R['spur']])
ax.plot(sx, sy, color=V7, lw=2.6, ls=(0, (1.2, 1.0)), zorder=4)
b = R['boat']['center']; yaw = R['boat']['yaw']
hull = [(-5.2, -1.6), (3.6, -1.9), (5.6, 0), (3.6, 1.9), (-5.2, 1.6)]
c, s = math.cos(yaw), math.sin(yaw)
ax.add_patch(Polygon([(b[0] + u*c - v*s, Y(b[2]) + u*s + v*c) for u, v in hull], closed=True, facecolor='#59636d', edgecolor='#aeb8c2', lw=1.0, zorder=5))
# hubs
stations = set(L['stations'])
for hb in R['hubs']:
    i, (x, _, z) = hb['i'], hb['pos']
    is_st = (i - 1) in stations
    ax.add_patch(Circle((x, Y(z)), hb['r'], facecolor='#101a23', edgecolor=GOLD if is_st else '#8ea3b5', lw=2.0 if is_st else 1.1, zorder=6))
    ax.text(x, Y(z), str(i) if i <= 15 else '岸', fontproperties=fp(9.5, 'bold'), color=GOLD if is_st else INK, ha='center', va='center', zorder=9)
    if is_st:
        ax.add_patch(Rectangle((x - 4.1, Y(z) - 4.1), 8.2, 8.2, facecolor='none', edgecolor=GOLD, lw=1.4, zorder=6))
cost = {4: 9, 7: 6, 14: 8}
for f, cst in cost.items():
    hb = R['hubs'][f]
    label(ax, -4.3, hb['pos'][2], f"巡检站 · 拦下 +{cst} 分", dx=-13.5, dz=3.2, color=GOLD, ha='right', size=10.5, weight='bold')
for i, name in ((1, '第一段起点'), (6, '第二段起点'), (11, '第三段起点')):
    hb = R['hubs'][i-1]
    label(ax, -2.6, hb['pos'][2], name, dx=-13.5, dz=-2.2, color=DIM, ha='right', size=9.5)
# reef points of interest
label(ax, 0, 7.0, '出发点 · 南岸海堤 02:40', dx=6, dz=4, color=INK, size=11, weight='bold'); ax.scatter([0], [Y(7.0)], s=46, color=INK, zorder=9)
label(ax, *[A['look_bones'][0]+0.3, A['look_bones'][2]], '真珊瑚骨架（礁路下面）', dx=13, dz=-3.5, color='#d9d4c5', size=9.5); ax.scatter([A['look_bones'][0]], [Y(A['look_bones'][2])], s=16, color='#d9d4c5', zorder=9)
label(ax, A['crab_r14'][0], A['crab_r14'][2], '珊瑚蟹 R-14', dx=4, dz=7.5, color=V7, size=10); ax.scatter([A['crab_r14'][0]], [Y(A['crab_r14'][2])], s=30, color=V7, marker='D', zorder=9)
ax.text(25.5, Y(-100.8), '渔船「宁海 07」（隐藏）', fontproperties=fp(10, 'bold'), color=INK, ha='left', va='center', zorder=8)
ax.text(25.5, Y(-97.4), '继电器 · 墙上的字', fontproperties=fp(9.5), color=INK, ha='left', va='center', zorder=8)
ax.text(25.5, Y(-94.2), '热电偶探头', fontproperties=fp(9.5), color=INK, ha='left', va='center', zorder=8)
label(ax, 14.6, -84.2, 'v7 旧礁 · 3 分\n巡检员站不上去', dx=10, dz=12.5, color=V7, size=9.5)
label(ax, A['reef_console'][0]+1.3, A['reef_console'][2], '礁中控制台\n第一次看见巡检记录', dx=-17, dz=-3.2, color=BLUE, size=9.5, ha='right'); ax.scatter([A['reef_console'][0]], [Y(A['reef_console'][2])], s=30, color=BLUE, marker='s', zorder=9)
label(ax, -14, -203, '取水口 · 低潮时从拦污栅缺口钻进去', dx=-3, dz=7.5, color='#8fb4c8', size=9.5, ha='right'); rect(ax, -14, -203, 4.0, 6.0, facecolor='#05080b', edgecolor='#52606d', lw=0.8, zorder=4)
rect(ax, 10, -203, 3.6, 6.0, facecolor='#2a1608', edgecolor=ORANGE, lw=0.9, zorder=4)
label(ax, 17, -194, '排放口 · 暖舌 +8 °C\n窄量程热读才看得见', dx=5, dz=6.5, color=ORANGE, size=9.5)
label(ax, 0, -187, '上岸 · 03:18 之前', dx=-6, dz=-4.5, color=INK, size=10, ha='right')
ax.text((XA[0]+XA[1])/2, Y(-203), '北岸防波堤', fontproperties=fp(9), color='#93a0ad', ha='center', va='center', zorder=7)
# title, legend, scale (south end of panel A)
fig.text(0.35/FW, 1 - 0.42/H, '第8章「北岸」地图', fontproperties=fp(24, 'bold'), color=INK, ha='left', va='center')
fig.text(0.35/FW, 1 - 0.95/H, '俯视，上方是北。按关卡数据 layout.json 画的，和游戏里的位置一致。左图是海峡，从下往上走；走到顶接右图的底。', fontproperties=fp(10.5), color=DIM, ha='left', va='center')
fig.text(0.35/FW, 1 - 1.33/H, '海峡 · 过礁', fontproperties=fp(13, 'bold'), color=CYAN, ha='left', va='center')
fig.text((0.35+wa+0.6)/FW, 1 - 1.33/H, '北岸厂区 · 地面 · ①②③⑤ 是必做读数', fontproperties=fp(13, 'bold'), color=ORANGE, ha='left', va='center')
lg = [
    (Line2D([0], [0], color=DARKPATH, lw=2.6), '暗的礁路'),
    (Line2D([0], [0], color=CYAN, lw=3.0), '亮青灯的礁路：走上去算被看见一次'),
    (Line2D([0], [0], color=V7, lw=4.2), 'v7 旧礁'),
    (Line2D([0], [0], marker='s', color='none', markerfacecolor='none', markeredgecolor=GOLD, markersize=11, markeredgewidth=1.6), '巡检站：巡检员只会在这三处出现'),
    (Line2D([0], [0], marker='o', color='none', markerfacecolor='#101a23', markeredgecolor='#8ea3b5', markersize=11), '礁台，数字是第几个岔口'),
]
ax.legend([a for a, _ in lg], [t for _, t in lg], loc='lower left', bbox_to_anchor=(0.02, 0.008), prop=fp(9.5), frameon=False, labelcolor=INK, handlelength=2.2, borderaxespad=0.2)
ax.text(XA[0]+3, Y(24.5), '路边的数字：这条礁路要走几分钟（1 分钟 = 12 m 礁路）。\n潮窗 02:46–03:18，全走最短要 17 分钟。', fontproperties=fp(9.5), color=INK, ha='left', va='top', linespacing=1.5)
ax.plot([XA[1]-26, XA[1]-6], [Y(58)]*2, color=INK, lw=2); ax.text(XA[1]-16, Y(56.6), '20 m', fontproperties=fp(9), color=INK, ha='center', va='bottom')
ax.annotate('', xy=(XA[1]-6, Y(38)), xytext=(XA[1]-6, Y(50)), arrowprops=dict(arrowstyle='-|>', color=INK, lw=1.4)); ax.text(XA[1]-6, Y(36.8), '北', fontproperties=fp(11, 'bold'), color=INK, ha='center', va='bottom')

# ---------------- panel B: shore, plant, halls ----------------
ax = axB
ax.set_facecolor('#0b0f14')
rect(ax, 0, -193, 200, 20, facecolor=SEA, edgecolor='none', zorder=0)
floor_boxes(ax, ('breakwater',), '#2a323b', z=2)
for e in E:
    if e.get('id') == 'apron': rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor='#1d252d', edgecolor='none', zorder=1)
for i, (rad, al) in enumerate(((14, 0.10), (8, 0.16))):
    ax.add_patch(Polygon([(m[0]-1.6, Y(m[2])), (m[0]+1.6, Y(m[2])), (m[0]+rad*0.55+3, Y(m[2]+rad)), (m[0]-rad*0.25+2, Y(m[2]+rad))], closed=True, facecolor=ORANGE, edgecolor='none', alpha=al, zorder=2))
floors = {'yard_floor': '#161b1f', 'turbine_floor': '#231a10', 'compute_floor': '#0f1826', 'rehearsal_floor': '#090c12'}
for e in E:
    if e.get('id') in floors: rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor=floors[e['id']], edgecolor='none', zorder=1)
    if e.get('id') == 'gallery_water': rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor=ORANGE, edgecolor='none', alpha=0.35, zorder=2)
rect(ax, 10, -221, 4.8, 30, facecolor='#1a1612', edgecolor='none', zorder=1)
floor_boxes(ax, ('plant_wall', 'hall_wall', 'white_wall', 'room_wall', 'concrete_old'), '#93a0ad', z=4)
floor_boxes(ax, ('fence',), '#4b5560', z=3)
for e in E:
    t = e['type']
    if t == 'tower': ax.add_patch(Circle((e['pos'][0], Y(e['pos'][2])), e['r'], facecolor='#3b3f44', edgecolor='#aab3bb', lw=0.9, zorder=5))
    elif t == 'stack':
        ax.add_patch(Circle((e['pos'][0], Y(e['pos'][2])), e['r'], facecolor='#5a2a12', edgecolor=ORANGE, lw=1.4, zorder=5)); ax.scatter([e['pos'][0]], [Y(e['pos'][2])], s=26, color=RED, zorder=9)
    elif t == 'box' and e.get('id') in ('gt1', 'gt2'): rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor='#4a3a26', edgecolor='#c9a06a', lw=0.9, zorder=5)
    elif t == 'box' and e.get('id') in ('duct', 'breeching'): rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor='#7a4a1e', edgecolor='none', alpha=0.55, zorder=4)
    elif t == 'box' and e.get('mat') == 'cabinet': rect(ax, e['pos'][0], e['pos'][2], e['size'][0], e['size'][2], facecolor='#3a4753', edgecolor='#9fb0bf', lw=0.7, zorder=5)
    elif t == 'racks':
        for r_ in e['rows']: ax.plot([r_['from'][0], r_['to'][0]], [Y(r_['from'][2]), Y(r_['to'][2])], color=BLUE, lw=3.0, alpha=0.75, solid_capstyle='butt', zorder=5)
    elif t == 'risers':
        n = len(e['tiers'])
        for tr in e['tiers']:
            g = 0.35 + 0.5 * tr['tier'] / max(1, n-1)
            ax.plot([tr['x0'], tr['x0'], tr['x1'], tr['x1']], [Y(tr['zs']), Y(tr['zn']), Y(tr['zn']), Y(tr['zs'])], color=(0.55*g+0.2, 0.68*g+0.2, 1.0*g), lw=3.4, solid_joinstyle='miter', zorder=5)
    elif t == 'podium': ax.add_patch(Circle((e['pos'][0], Y(e['pos'][2])), e['r'], facecolor='#1b2330', edgecolor=INK, lw=1.1, zorder=6))
    elif t == 'big_screen': ax.plot([e['pos'][0]-e['w']/2, e['pos'][0]+e['w']/2], [Y(e['pos'][2])]*2, color='#9fd0ff', lw=4, zorder=6)
    elif t == 'floor_line': ax.plot([q[0] for q in e['pts']], [Y(q[2]) for q in e['pts']], color=GREEN, lw=1.6, alpha=0.9, zorder=5)
    elif t == 'bed': rect(ax, e['pos'][0], e['pos'][2], 1.1, 2.1, facecolor='#c9c3b4', edgecolor='none', zorder=6)
dog = L['robots']['dog']['path']
ax.plot([q[0] for q in dog] + [dog[0][0]], [Y(q[1]) for q in dog] + [Y(dog[0][1])], color=AMBER, lw=1.3, ls=(0, (3, 2)), zorder=6)
for side, ex in L['exits'].items():
    d = ex['door']; lit = ex['lit']
    ax.scatter([d[0]], [Y(d[2])], s=150, marker='s', color='#7ff0d0' if lit else '#26313b', edgecolors='#7ff0d0' if lit else '#7d8b99', linewidths=1.2, zorder=9)

def dot(a, color, mk='o', s=44): ax.scatter([A[a][0]], [Y(A[a][2])], s=s, color=color, marker=mk, zorder=9, edgecolors=BG, linewidths=0.6)
def zone(x, z, text, color, size=14): ax.text(x, Y(z), text, fontproperties=fp(size, 'bold'), color=color, ha='center', va='center', alpha=0.9, zorder=7)
zone(-22, -193, '海', '#3f5568', 12)
label(ax, 0, -187, '上岸', dx=-8, dz=0, color=INK, size=10, ha='right'); ax.scatter([0], [Y(-187)], s=40, color=INK, zorder=9)
label(ax, 10, -203, '排放口 · 从这里进', dx=9, dz=3, color=ORANGE, size=10)
label(ax, 12.4, -221, '检修廊道\n脚下是 47 MW 的热水', dx=7, dz=0, color=ORANGE, size=9.5)
zone(-8, -241.5, '蒸馏塔场', '#c8d0d8'); ax.text(-8, Y(-262), '十座多效蒸馏塔 · 真的在产水', fontproperties=fp(9.5), color='#aab3bb', ha='center', va='center', zorder=7)
dot('guide_robot', GREEN, 'D'); label(ax, A['guide_robot'][0], A['guide_robot'][2], '导览员 · 登记访客', dx=5, dz=3.6, color=GREEN, size=10)
dot('water_meter', INK, 's'); label(ax, A['water_meter'][0], A['water_meter'][2], '读数④（可选）产水表 204 kg/s\n旁边是取样龙头', dx=13, dz=2.5, color=INK, size=9.5)
dot('look_lng', INK, 's', 30); label(ax, A['look_lng'][0], A['look_lng'][2], '「淡化药剂」接收站\n日耗 180 t → 104 MW', dx=9, dz=0, color=INK, size=9.5)
label(ax, 30, -262, '绿线 · 导览路线', dx=3.5, dz=0, color=GREEN, size=9, lead=False)
zone(-8, -296.5, '燃机大厅', ORANGE)
label(ax, 2, -310, '燃机 1', dx=0, dz=0, color='#e7c9a0', size=9, ha='center', lead=False); label(ax, 24, -310, '燃机 2', dx=0, dz=0, color='#e7c9a0', size=9, ha='center', lead=False)
label(ax, 13, -323, '安保四足的巡逻线', dx=4, dz=-3.2, color=AMBER, size=9.5)
label(ax, -32, -312, '烟囱 · 312 °C\n顶上一点红', dx=-2, dz=-9.5, color=ORANGE, size=10, ha='center', lead=False)
dot('stack_meter', INK, 's'); label(ax, A['stack_meter'][0], A['stack_meter'][2], '读数① 烟道流量计 90 kg/s', dx=-6, dz=8.5, color=INK, size=9.5, ha='right')
dot('stack_port', INK, 's', 30); label(ax, A['stack_port'][0], A['stack_port'][2], '取样口（有探头才能用）', dx=-6, dz=-8, color=INK, size=9.5, ha='right')
dot('gen_panel', INK, 's'); label(ax, A['gen_panel'][0], A['gen_panel'][2], '读数② 发电机出线柜\n11 kV · 1,575 A', dx=9, dz=0, color=INK, size=9.5)
dot('turbine_console', INK, 's'); label(ax, A['turbine_console'][0], A['turbine_console'][2], '读数③ 燃机控制台\n104 − 27 − 30 = 47', dx=-9, dz=1.6, color=INK, size=9.5, ha='right')
zone(-8, -372.5, '算力大厅', BLUE)
dot('hall_cabinet', INK, 's'); label(ax, A['hall_cabinet'][0], A['hall_cabinet'][2], '读数⑤ 配电柜\n进线 30 MW，制冷 5 MW', dx=9, dz=-3.2, color=INK, size=9.5)
dot('look_nameplate', INK, 's', 30); label(ax, A['look_nameplate'][0], A['look_nameplate'][2], '机架铭牌 5 kW', dx=-9, dz=-2.6, color=INK, size=9.5, ha='right')
label(ax, 47.2, -352, '程曜的房间（隐藏）\n床 · 明天的日程', dx=8, dz=0, color='#e6dfcf', size=9.5)
label(ax, 11.6, -335.0, '走进这扇门时\n最后一步被写定', dx=33, dz=0.2, color=DIM, size=9)
zone(10, -396.5, '排练厅', '#9fb8ff')
dot('hall_console', INK, 's'); label(ax, A['hall_console'][0], A['hall_console'][2], '控制台 · 难解释度名单\n输入 5,000 → 看副本 / 发一句话', dx=-9, dz=0, color=INK, size=9.5, ha='right')
dot('cheng_podium', '#ffffff', 'o', 40); label(ax, A['cheng_podium'][0], A['cheng_podium'][2], '程曜', dx=5.5, dz=2.6, color='#ffffff', size=10)
label(ax, 10, -417, '空的指挥台', dx=0, dz=-4.2, color=INK, size=9, ha='center', lead=False)
label(ax, 10, -449.6, '大屏 · 她的路线和它先画的那条', dx=0, dz=3.6, color='#9fd0ff', size=9.5, ha='center', lead=False)
ax.text(46, Y(-424), '阶梯机架 八层\n5,000 颗灯', fontproperties=fp(9.5), color='#9fb8ff', ha='center', va='center', zorder=7)
label(ax, -24, -378.6, '左门 · 近 · 亮', dx=-3, dz=7.2, color='#7ff0d0', size=10.5, ha='right', weight='bold')
label(ax, 56, -445, '右门 · 远 · 暗', dx=11, dz=5, color='#b4c0cc', size=10.5, weight='bold')
ax.text(XB[0]+3, Y(-188.5), '↓ 接左图顶端：海峡', fontproperties=fp(9.5), color=DIM, ha='left', va='center')
ax.plot([XB[1]-26, XB[1]-6], [Y(-452)]*2, color=INK, lw=2); ax.text(XB[1]-16, Y(-450), '20 m', fontproperties=fp(9), color=INK, ha='center', va='bottom')
# 北岸 2.0 ground additions: the new ground zones, the stairs up the breakwater, the doors
for zz in L['zones']:
    if zz['id'] in ('apron', 'visitor', 'lng', 'road', 'switchgear', 'dock') and zz['min'][1] < 1.0:
        x0, x1, za, zb = zz['min'][0], zz['max'][0], zz['min'][2], zz['max'][2]
        ax.add_patch(Rectangle((x0, Y(zb)), x1 - x0, zb - za, facecolor='#ffffff', alpha=0.025, edgecolor='#56616b', lw=0.6, zorder=1))
for zid, (x, z) in {'apron': (44, -224), 'visitor': (21, -231), 'lng': (53.5, -282), 'road': (64.2, -330), 'switchgear': (46, -321), 'dock': (-27, -360)}.items():
    zone(x, z, ZN[zid], '#c8d0d8', 10.5)
floor_boxes(ax, ('gantry', 'booth', 'metal_rust'), '#b0a070', z=5)


def portals(ax, lay):
    for ed in L['graph']['edges']:
        la, lb = LAY[ed['from']], LAY[ed['to']]
        if 'gallery' in (ed['from'], ed['to']) or la == lb or lay not in (la, lb):
            continue
        other = lb if la == lay else la
        x, _, z = ed['pos']
        ax.scatter([x], [Y(z)], s=70, marker='^' if other > lay else 'v', color=AMBER if other > lay else '#7fd4ff', edgecolors=BG, linewidths=0.6, zorder=10)


portals(ax, 0)
ax.scatter([], [], s=70, marker='^', color=AMBER, label='上一层（爬梯、楼梯、百叶）')
ax.scatter([], [], s=70, marker='v', color='#7fd4ff', label='下一层（舱盖、地砖、楼梯）')
ax.legend(loc='lower left', bbox_to_anchor=(0.0, 0.05), prop=fp(9.5), frameon=False, labelcolor=INK, borderaxespad=0.3)


def layer_panel(ax, lay, title, color, tint):
    ax.set_facecolor('#06090c')
    floor_boxes(ax, ('breakwater',), '#1a2026', z=1)
    for e in E:
        if e['type'] == 'tower' and lay == 0:
            continue
    band = (-5.0, -0.9) if lay < 0 else (9.4, 40.0)
    for zz in L['zones']:
        if LAY.get(zz['id'], 0) != lay or zz['id'] == 'gallery' or not (band[0] - 1 <= zz['min'][1] <= band[1] + 0.2):
            continue
        x0, x1, za, zb = zz['min'][0], zz['max'][0], zz['min'][2], zz['max'][2]
        ax.add_patch(Rectangle((x0, Y(zb)), x1 - x0, zb - za, facecolor=tint, edgecolor='none', alpha=0.55, zorder=1))
    for e in E:
        if e['type'] not in ('box', 'boxes'):
            continue
        items = [[*e['pos'], *e['size']]] if e['type'] == 'box' else e['items']
        for it in items:
            y0 = it[1] - it[4] / 2
            y1 = it[1] + it[4] / 2
            if not (band[0] <= it[1] <= band[1]):
                continue
            col = e.get('collide') if e['type'] == 'box' else e.get('collide')
            if e.get('mat') in ('grating_see', 'grating', 'concrete_old', 'floor_epoxy', 'concrete_wet') and it[4] < 0.7:
                rect(ax, it[0], it[2], it[3], it[5], facecolor='#3a4550' if lay > 0 else '#24303a', edgecolor='none', zorder=2)
            elif isinstance(col, dict) and col.get('occluder') and e.get('visible', True) is not False and it[4] >= 0.7:
                rect(ax, it[0], it[2], it[3], it[5], facecolor='#93a0ad', edgecolor='none', zorder=4)
    for t in L['towers']:
        if lay > 0:
            ax.add_patch(Circle((t[0], Y(t[2])), 2.4, facecolor='none', edgecolor='#56616b', lw=0.8, zorder=3))
    if lay > 0:
        ax.add_patch(Circle((-32, Y(-312)), 3.6, facecolor='#5a2a12', edgecolor=ORANGE, lw=1.2, zorder=5))
    for w in L['water']:
        if lay < 0:
            ax.add_patch(Rectangle((w['x0'], Y(w['z1'])), w['x1'] - w['x0'], w['z1'] - w['z0'], facecolor='#2b6a8a' if w['temp'] < 34 else ORANGE, alpha=0.35, zorder=3))
    for d in L['devices']:
        if d['layer'] == lay:
            ax.scatter([d['pos'][0]], [Y(d['pos'][2])], s=12, color='#c8d0d8', marker='s', zorder=8)
    for mk in ST['v2']['marks']['items']:
        a = A[mk['at']]
        if (lay < 0 and a[1] < -0.9) or (lay > 0 and a[1] > 9.4):
            ax.scatter([a[0]], [Y(a[2])], s=40, color='#d9a066', marker='*', zorder=9)
    portals(ax, lay)
    done = set()
    for zz in L['zones']:
        if LAY.get(zz['id'], 0) != lay or zz['id'] in done or zz['id'] == 'gallery' or not (band[0] - 1 <= zz['min'][1] <= band[1] + 0.2):
            continue
        done.add(zz['id'])
        cx = (zz['min'][0] + zz['max'][0]) / 2
        cz = (zz['min'][2] + zz['max'][2]) / 2
        ax.text(cx, Y(cz), ZN[zz['id']], fontproperties=fp(10, 'bold'), color=color, ha='center', va='center', zorder=11,
                rotation=90 if (zz['max'][0] - zz['min'][0]) < 6 and (zz['max'][2] - zz['min'][2]) > 30 else 0)
    ax.text(XB[0] + 3, Y(-188.5), title, fontproperties=fp(12, 'bold'), color=color, ha='left', va='center')


layer_panel(axC, -1, ST['v2']['layers']['-1'] + ' · 水和管子（−3.6 m）', '#8fd0ff', '#123040')
layer_panel(axD, 1, ST['v2']['layers']['1'] + ' · 走道和屋顶（17 m / 10 m / 14.6 m / 31 m / 24.6 m）', '#ffd27a', '#2a2a30')
fig.text((0.35+wa+wb+1.2)/FW, 1 - 1.33/H, '北岸厂区 · 地下一层', fontproperties=fp(13, 'bold'), color='#8fd0ff', ha='left', va='center')
fig.text((0.35+wa+2*wb+1.8)/FW, 1 - 1.33/H, '北岸厂区 · 高层', fontproperties=fp(13, 'bold'), color='#ffd27a', ha='left', va='center')
fig.savefig(out, dpi=115, facecolor=BG)
print('saved', out)
