#!/usr/bin/env python3
"""Generate chapters/ch8/layout.json for Chapter 8 「北岸」.

The level is data: this script is the only place where coordinates are decided.
Metres, Y up, -Z is north. Run from the project root:  python3 tools/gen_layout_ch8.py

Sections of the output:
  meta      : constants shared with the game (tread height, hub radius, ...)
  env       : zones with their light mood (fog, ambient, exposure) used by layout.gd
  anchors   : named points (story.json `at` ids, spawn, shots)
  reef      : hubs, the 30 fork paths (polylines), spur to the boat, station props, coral decor seeds
  entities  : generic static world (box, cyl, light, sign, dial, racks, lights_grid, stairs ...)
  robots    : spawns and waypoint paths for the plant robots
"""
import json, math, os, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "chapters", "ch8", "layout.json")

# The fork table mirrors the core's LEVEL (minutes already include the v7 +2). The game checks at start
# that this table equals C.LEVEL from scripts/reef_core.gd and refuses to run otherwise.
FORKS = [
    ({"min": 1}, {"min": 2}),
    ({"min": 2}, {"min": 2}),
    ({"min": 2}, {"min": 1, "lit": True}),
    ({"min": 1}, {"min": 2}),
    ({"min": 2}, {"min": 2}),
    ({"min": 2}, {"min": 1}),
    ({"min": 1}, {"min": 3, "v7": True}),
    ({"min": 1}, {"min": 3}),
    ({"min": 1, "lit": True}, {"min": 2}),
    ({"min": 3}, {"min": 1}),
    ({"min": 2}, {"min": 1}),
    ({"min": 1}, {"min": 1}),
    ({"min": 1}, {"min": 3}),
    ({"min": 1}, {"min": 2, "lit": True}),
    ({"min": 2}, {"min": 1}),
]
STATIONS = [4, 7, 14]

TREAD_Y = 0.35          # top of treads and hubs
HUB_R = 2.5
HUB0_Z = -6.0
HUB_STEP = 12.0
PATH_W = 1.6
M_PER_MIN = 12.0
GROUND_Y = 0.6          # north shore and plant floor
SEA_Y0 = -0.55          # sea surface at tide level 0; +TIDE_STEP per 6 minutes
TIDE_STEP = 0.16

rng = random.Random(8)
anchors = {}
entities = []


def r3(v):
    return [round(float(x), 3) for x in v]


def anchor(name, p):
    anchors[name] = r3(p)


def hub_z(i):            # i: 1..16
    return HUB0_Z - HUB_STEP * (i - 1)


# ------------------------------------------------------------------ reef paths
def curve(A, B, h, sx, wob):
    pts = []
    n = 96
    for k in range(n + 1):
        u = k / n
        x = A[0] + (B[0] - A[0]) * u + sx * h * math.sin(math.pi * u) + wob * math.sin(3 * math.pi * u) * math.sin(math.pi * u)
        z = A[1] + (B[1] - A[1]) * u
        pts.append((x, z))
    return pts


def length(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def resample(pts, step):
    """Even spacing by arc length; returns points and the cumulative arc length of each."""
    total = length(pts)
    n = max(2, int(round(total / step)))
    out = []
    seg = [0.0]
    for i in range(len(pts) - 1):
        seg.append(seg[-1] + math.dist(pts[i], pts[i + 1]))
    j = 0
    for k in range(n + 1):
        s = total * k / n
        while j < len(pts) - 2 and seg[j + 1] < s:
            j += 1
        t = (s - seg[j]) / max(1e-9, seg[j + 1] - seg[j])
        out.append((pts[j][0] + (pts[j + 1][0] - pts[j][0]) * t, pts[j][1] + (pts[j + 1][1] - pts[j][1]) * t))
    return out, total


def make_path(f, side, spec):
    sx = -1 if side == "L" else 1
    a = math.radians(42)
    z0, z1 = hub_z(f + 1), hub_z(f + 2)
    A = (sx * HUB_R * math.sin(a), z0 - HUB_R * math.cos(a))
    B = (sx * HUB_R * math.sin(a), z1 + HUB_R * math.cos(a))
    want = spec["min"] * M_PER_MIN
    wob = rng.uniform(-0.6, 0.6)
    lo, hi = 0.0, 40.0
    for _ in range(60):
        h = (lo + hi) / 2
        if length(curve(A, B, h, sx, wob)) < want:
            lo = h
        else:
            hi = h
    pts, total = resample(curve(A, B, lo, sx, wob), 1.0)
    return {
        "fork": f, "side": side, "min": spec["min"], "lit": bool(spec.get("lit")), "v7": bool(spec.get("v7")),
        "len": round(total, 2), "bulge": round(lo, 2),
        "pts": [r3((p[0], TREAD_Y, p[1])) for p in pts],
    }


def point_at(path, frac):
    pts = path["pts"]
    s = frac * (len(pts) - 1)
    i = min(int(s), len(pts) - 2)
    t = s - i
    a, b = pts[i], pts[i + 1]
    p = [a[k] + (b[k] - a[k]) * t for k in range(3)]
    d = (b[0] - a[0], b[2] - a[2])
    L = math.hypot(*d) or 1.0
    return p, (d[0] / L, d[1] / L)


paths = []
for f, (L, R) in enumerate(FORKS):
    paths.append(make_path(f, "L", L))
    paths.append(make_path(f, "R", R))


def path_of(f, side):
    return paths[f * 2 + (0 if side == "L" else 1)]


# carved ids: R-14 is the v7 side at fork 7 and R-21 its v9 neighbour (story.json looks.reef_version)
ids = {}
pool = [n for n in range(1, 40) if n not in (14, 21)]
rng.shuffle(pool)
for p in paths:
    key = (p["fork"], p["side"])
    if key == (6, "R"):
        ids[key] = 14
    elif key == (6, "L"):
        ids[key] = 21
    else:
        ids[key] = pool.pop()
for p in paths:
    p["rid"] = ids[(p["fork"], p["side"])]
    p["grown"] = rng.choice([2036, 2037, 2038]) if p["v7"] else rng.choice([2044, 2045, 2046, 2047])
    # sign at the mouth, carving a third of the way along, lamps on lit sides
    mp, d = point_at(p, 0.05)
    sx = -1 if p["side"] == "L" else 1
    n = (-d[1], d[0])          # left normal (x,z)
    if n[0] * sx < 0:
        n = (-n[0], -n[1])     # outward
    p["sign"] = r3((mp[0] + n[0] * 1.15, TREAD_Y, mp[2] + n[1] * 1.15))
    p["sign_yaw"] = round(math.atan2(-d[0], -d[1]), 3)    # the readable face points back toward the hub
    cp, d2 = point_at(p, 0.3)
    p["carve"] = r3(cp)
    p["carve_yaw"] = round(math.atan2(d2[0], d2[1]), 3)
    mid, dm = point_at(p, 0.5)
    p["mid"] = r3(mid)
    nm = (-dm[1], dm[0])
    if nm[0] * sx < 0:
        nm = (-nm[0], -nm[1])
    p["out"] = [round(nm[0], 3), round(nm[1], 3)]
    p["lamps"] = []
    if p["lit"]:
        for fr in (0.18, 0.5, 0.82):
            lp, dl = point_at(p, fr)
            nl = (-dl[1], dl[0])
            if nl[0] * sx < 0:
                nl = (-nl[0], -nl[1])
            p["lamps"].append(r3((lp[0] + nl[0] * 1.05, TREAD_Y, lp[2] + nl[1] * 1.05)))

# patroller hiding columns: both sides of every station, at the midpoint, outward of the path
columns = []
for f in STATIONS:
    for side in "LR":
        p = path_of(f, side)
        m = p["mid"]
        columns.append({"fork": f, "side": side, "pos": r3((m[0] + p["out"][0] * 1.9, TREAD_Y, m[2] + p["out"][1] * 1.9)),
                        "hide": r3((m[0] + p["out"][0] * 2.9, TREAD_Y, m[2] + p["out"][1] * 2.9)),
                        "step_out": r3((m[0] + p["out"][0] * 0.2, TREAD_Y, m[2] + p["out"][1] * 0.2))})

hubs = []
for i in range(1, 17):
    hubs.append({"i": i, "pos": r3((0, TREAD_Y, hub_z(i))), "r": HUB_R})
    anchor("hub_%d" % i, (0, 1.2, hub_z(i)))
anchor("landing", (0, 1.2, hub_z(16) - 1.0))

# stations: golden frame on the hub, sign, tide gauge
stations = []
for f in STATIONS:
    z = hub_z(f + 1)
    stations.append({"fork": f, "frame": r3((0, TREAD_Y, z - 0.6)), "sign": r3((-1.6, TREAD_Y, z + 1.3)),
                     "gauge": r3((1.9, TREAD_Y, z - 1.2))})
anchor("look_gauge", (1.9, 1.3, hub_z(5) - 1.2))
anchor("look_gauge@8", (1.9, 1.3, hub_z(8) - 1.2))
anchor("look_gauge@15", (1.9, 1.3, hub_z(15) - 1.2))

# reef console pillar on hub 9 (fork index 8)
anchor("reef_console", (1.2, 1.3, hub_z(9) + 0.6))

# v7 side at fork 7: crab at the mouth, look at the carving, spur to the boat from just past the midpoint
v7 = path_of(6, "R")
crab_p, _ = point_at(v7, 0.1)
anchor("crab_r14", (crab_p[0] + 0.3, TREAD_Y, crab_p[2]))
anchor("look_reef", (v7["carve"][0], 0.6, v7["carve"][2]))
sp0, _ = point_at(v7, 0.56)
boat_c = (sp0[0] + 14.0, sp0[2] - 1.0)
spur_pts = []
for k in range(12):
    u = k / 11
    spur_pts.append(r3((sp0[0] + (boat_c[0] - 4.2 - sp0[0]) * u, TREAD_Y, sp0[2] + (boat_c[1] - sp0[2]) * u + 1.2 * math.sin(math.pi * u))))
beacons = []
beacons.append(r3((boat_c[0] + 2.0, 1.0, boat_c[1] + 4.5)))
beacons.append(r3((boat_c[0] - 6.5, 0.9, boat_c[1] - 4.0)))
boat = {"center": r3((boat_c[0], 0.0, boat_c[1])), "yaw": 0.25, "deck_y": 1.55}
anchor("look_boat", (boat_c[0] - 4.0, 2.2, boat_c[1]))
anchor("look_boat_wall", (boat_c[0] + 1.6, 2.9, boat_c[1] - 1.05))
anchor("look_boat_relay", (boat_c[0] + 2.35, 2.55, boat_c[1] + 0.55))
anchor("boat_drawer", (boat_c[0] + 0.9, 2.3, boat_c[1] + 0.95))
anchor("crab_boat", (boat_c[0] - 4.6, TREAD_Y, boat_c[1] + 0.4))

# real coral bones: between forks 2 and 3, under the treads at the mouth of hub 3
anchor("look_bones", (0.0, 0.1, hub_z(3) + 1.6))

# --------------------------------------------------------------- south seawall
SPAWN_Z = 7.0
anchor("spawn_seawall", (0, 2.2, SPAWN_Z))
entities.append({"type": "box", "id": "seawall", "pos": [0, 0.6, 12.0], "size": [60, 3.2, 14], "mat": "seawall", "temp_c": 29.5,
                 "collide": {"climb": False, "occluder": True}})
entities.append({"type": "box", "id": "seawall_parapet_w", "pos": [-17, 2.75, 5.3], "size": [26, 1.1, 0.5], "mat": "seawall", "temp_c": 29.5,
                 "collide": {"climb": False, "occluder": True}})
entities.append({"type": "box", "id": "seawall_parapet_e", "pos": [17, 2.75, 5.3], "size": [26, 1.1, 0.5], "mat": "seawall", "temp_c": 29.5,
                 "collide": {"climb": False, "occluder": True}})
# steps down to hub 1 (from z=5 at y 2.2 to z=-3.2 at y 0.35)
n_steps = 9
for k in range(n_steps):
    top = 2.2 - (2.2 - TREAD_Y) * (k + 1) / (n_steps + 0.0)
    z = 4.6 - k * 0.85
    entities.append({"type": "box", "id": "step_%d" % k, "pos": [0, (top - 1.4) / 2, z], "size": [3.0, top + 1.4, 0.9],
                     "mat": "seawall", "temp_c": 29.5, "collide": {"climb": True, "occluder": False}})
# a lamp post on the seawall: the only warm-ish light on the south side, dim
entities.append({"type": "light", "pos": [3.5, 4.2, 6.0], "color": "#7fe6ff", "energy": 0.9, "range": 9, "shadow": False})
entities.append({"type": "cyl", "pos": [3.5, 2.2, 6.0], "r": 0.06, "h": 2.1, "mat": "metal_dark", "temp_c": 29})
entities.append({"type": "box", "pos": [3.5, 4.3, 6.0], "size": [0.35, 0.12, 0.2], "mat": "lamp_cyan", "temp_c": 33})

# far maintenance lamps: a string of cyan beacons on coral heads off the route, into the dark (decor only)
# a line of maintenance beacons west of the route, one per hub, leading the eye north into the dark
for i in range(1, 17):
    beacons.append(r3((-11.0 + rng.uniform(-1.2, 1.2), 0.8 + rng.uniform(0, 0.6), hub_z(i) - 3.0)))
for k in range(14):
    z = 2.0 - k * 13.5 + rng.uniform(-2, 2)
    sx = -1 if k % 2 else 1
    beacons.append(r3((sx * (36 + rng.uniform(-6, 12)), 0.9 + rng.uniform(0, 1.5), z)))

# --------------------------------------------------------------- north shore
LZ = hub_z(16)               # -186
WALL_Z = LZ - 14.0           # breakwater face, south side
anchor("look_shore", (0, 1.7, LZ - 4.0))
anchor("look_tongue", (14.0, 0.0, WALL_Z + 8.0))
APRON_X0, APRON_X1 = -9.0, 10.3      # leaves open water east of the gallery walkway for the warm tongue
entities.append({"type": "box", "id": "apron", "pos": [(APRON_X0 + APRON_X1) / 2, (GROUND_Y - 2.0) / 2, LZ - 8.25], "size": [APRON_X1 - APRON_X0, GROUND_Y + 2.0, 11.5],
                 "mat": "concrete_wet", "temp_c": 29.5, "collide": {"climb": True, "occluder": False}})
# ramp from hub 16 up to the apron
entities.append({"type": "box", "id": "landing_ramp", "pos": [0, 0.1, LZ - 2.4], "size": [3.0, 0.9, 1.2], "mat": "concrete_wet",
                 "temp_c": 29.5, "collide": {"climb": True, "occluder": False}})
# breakwater: one wall with two openings (west intake x=-14, east outfall gallery x=10)
GAL_X0, GAL_X1 = 8.2, 11.8
IN_X0, IN_X1 = -16.0, -12.0
WALL_H = 4.6
WALL_T = 6.0
wz = WALL_Z - WALL_T / 2
for (x0, x1) in ((-80, IN_X0), (IN_X1, GAL_X0), (GAL_X1, 80)):
    entities.append({"type": "box", "pos": [(x0 + x1) / 2, (WALL_H - 3) / 2, wz], "size": [x1 - x0, WALL_H + 3, WALL_T],
                     "mat": "breakwater", "temp_c": 29.5, "collide": {"climb": False, "occluder": True}})
for (x0, x1) in ((IN_X0, IN_X1), (GAL_X0, GAL_X1)):
    entities.append({"type": "box", "pos": [(x0 + x1) / 2, (3.6 + WALL_H) / 2, wz], "size": [x1 - x0, WALL_H - 3.6, WALL_T],
                     "mat": "breakwater", "temp_c": 29.5, "collide": {"climb": False, "occluder": True}})
# intake: the trash rack (with its gap) is built in tools/gen_v2.py
# outfall: warm water channel running out of the gallery; sodium light leaks out with the steam
anchor("outfall_mouth", (GAL_X1 - 0.8, 0.0, WALL_Z))
entities.append({"type": "light", "pos": [GAL_X1 - 1.0, 2.6, WALL_Z - 1.5], "color": "#ff9440", "energy": 2.2, "range": 12, "shadow": True})
entities.append({"type": "steam", "pos": [GAL_X1 - 0.8, 0.0, WALL_Z + 1.0], "amount": 24, "size": 2.2})
# breakwater crown: a few dim sodium lamps, most of them dead
for k, x in enumerate((-40, -22, 2, 20, 38)):
    if k in (1, 3):
        continue
    entities.append({"type": "box", "pos": [x, WALL_H + 0.1, wz + WALL_T / 2 - 0.3], "size": [0.5, 0.2, 0.3], "mat": "lamp_sodium", "temp_c": 40})
    entities.append({"type": "light", "pos": [x, WALL_H - 0.3, wz + WALL_T / 2 + 0.6], "color": "#ff9a48", "energy": 1.4, "range": 11, "shadow": False})

# --------------------------------------------------------------- outfall gallery
G_Z0, G_Z1 = WALL_Z, WALL_Z - 36.0
gal_mid = (G_Z0 + G_Z1) / 2
anchor("gallery_mid", (GAL_X0 + 1.0, 1.6, gal_mid))
entities.append({"type": "box", "pos": [GAL_X0 + 1.05, (GROUND_Y - 1) / 2, (G_Z0 + G_Z1) / 2], "size": [2.1, GROUND_Y + 1, G_Z0 - G_Z1],
                 "mat": "concrete_wet", "temp_c": 31, "collide": {"climb": True, "occluder": False}})
entities.append({"type": "box", "id": "gallery_water", "pos": [GAL_X0 + 2.75, -0.05, (G_Z0 + G_Z1) / 2], "size": [1.3, 0.1, G_Z0 - G_Z1],
                 "mat": "water_warm", "temp_c": 38.2, "collide": {"climb": False, "occluder": False}})
entities.append({"type": "box", "pos": [GAL_X0 + 2.75, -0.6, (G_Z0 + G_Z1) / 2], "size": [1.3, 0.8, G_Z0 - G_Z1],
                 "mat": "none", "temp_c": 30, "collide": {"climb": False, "occluder": False}, "visible": False})
for x, w in ((GAL_X0 - 0.3, 0.6), (GAL_X1 + 0.3, 0.6)):
    entities.append({"type": "box", "pos": [x, 1.6, (G_Z0 - WALL_T + G_Z1) / 2], "size": [w, 4.4, G_Z0 - WALL_T - G_Z1],
                     "mat": "concrete_old", "temp_c": 32, "collide": {"climb": False, "occluder": True}})
entities.append({"type": "box", "pos": [(GAL_X0 + GAL_X1) / 2, 3.95, (G_Z0 - WALL_T + G_Z1) / 2], "size": [GAL_X1 - GAL_X0 + 1.2, 0.3, G_Z0 - WALL_T - G_Z1],
                 "mat": "concrete_old", "temp_c": 32, "collide": {"climb": False, "occluder": True}})
for k in range(5):
    z = G_Z0 - 8 - k * 6.5
    entities.append({"type": "light", "pos": [GAL_X0 + 0.25, 3.3, z], "color": "#ff9a3c", "energy": 0.7, "range": 6.5, "shadow": False})
    entities.append({"type": "box", "pos": [GAL_X0 + 0.05, 3.3, z], "size": [0.12, 0.18, 0.4], "mat": "lamp_sodium", "temp_c": 45})
for k in range(14):   # pipes along the east gallery wall
    z = G_Z0 - WALL_T - 1.3 - k * 2.0
    entities.append({"type": "box", "pos": [GAL_X1 - 0.05, 3.0, z], "size": [0.12, 0.8, 0.12], "mat": "metal_dark", "temp_c": 40})
entities.append({"type": "cyl_h", "pos": [GAL_X1 - 0.2, 3.4, (G_Z0 - WALL_T + G_Z1) / 2], "r": 0.18, "len": G_Z0 - WALL_T - G_Z1, "axis": "z",
                 "mat": "pipe", "temp_c": 48})
entities.append({"type": "cyl_h", "pos": [GAL_X1 - 0.2, 2.9, (G_Z0 - WALL_T + G_Z1) / 2], "r": 0.12, "len": G_Z0 - WALL_T - G_Z1, "axis": "z",
                 "mat": "pipe", "temp_c": 45})

def slab(x0, x1, z0, z1, top, thick, holes=(), mat="floor_epoxy", temp=30.0, climb=True, eid=None):
    """A floor (or roof) slab with rectangular holes [(x0, x1, z0, z1)] (z0 > z1 or not, any order). Emits merged boxes."""
    xs = sorted({x0, x1} | {min(max(v, x0), x1) for h in holes for v in (h[0], h[1])})
    zlo, zhi = min(z0, z1), max(z0, z1)
    zs = sorted({zlo, zhi} | {min(max(v, zlo), zhi) for h in holes for v in (h[2], h[3])})
    def in_hole(cx, cz):
        for h in holes:
            if min(h[0], h[1]) < cx < max(h[0], h[1]) and min(h[2], h[3]) < cz < max(h[2], h[3]):
                return True
        return False
    for j in range(len(zs) - 1):
        za, zb = zs[j], zs[j + 1]
        if zb - za < 0.01:
            continue
        run = None
        for i in range(len(xs) - 1):
            xa, xb = xs[i], xs[i + 1]
            if xb - xa < 0.01:
                continue
            solid = not in_hole((xa + xb) / 2, (za + zb) / 2)
            if solid:
                run = [run[0], xb] if run else [xa, xb]
            if (not solid or i == len(xs) - 2) and run:
                e = {"type": "box", "pos": [(run[0] + run[1]) / 2, top - thick / 2, (za + zb) / 2], "size": [run[1] - run[0], thick, zb - za],
                     "mat": mat, "temp_c": temp, "collide": {"climb": climb, "occluder": False}}
                if eid and j == 0 and i <= 1:
                    e["id"] = eid
                entities.append(e)
                run = None


def wall(axis, fixed, a0, a1, y0, h, t, doors, mat, temp):
    """A wall along `axis` ('x': runs along x at z=fixed; 'z': along z at x=fixed) from a0 to a1, y0..y0+h.
    doors: [(centre, width, height[, sill])] cut through it."""
    def box(ca, sa, yc, sy):
        if sa < 0.01 or sy < 0.01:
            return
        if axis == "x":
            pos, size = [ca, yc, fixed], [sa, sy, t]
        else:
            pos, size = [fixed, yc, ca], [t, sy, sa]
        entities.append({"type": "box", "pos": pos, "size": size, "mat": mat, "temp_c": temp, "collide": {"climb": False, "occluder": True}})
    lo, hi = min(a0, a1), max(a0, a1)
    cuts = sorted(doors, key=lambda d: d[0])
    edges = [lo]
    for d in cuts:
        edges += [d[0] - d[1] / 2, d[0] + d[1] / 2]
    edges.append(hi)
    for k in range(0, len(edges), 2):
        box((edges[k] + edges[k + 1]) / 2, edges[k + 1] - edges[k], y0 + h / 2, h)
    for d in cuts:
        sill = d[3] if len(d) > 3 else y0
        box(d[0], d[1], (y0 + sill) / 2, sill - y0)
        top = sill + d[2]
        box(d[0], d[1], (top + y0 + h) / 2, y0 + h - top)


def hall(z0, z1, x0, x1, h, mat, temp, doors_s, doors_n, name, roof=True, doors_e=(), doors_w=(), floor_holes=(), roof_holes=(), floor_thick=0.4):
    """Four walls + roof; doors = list of (centre, width, height[, sill y]) in each wall. The floor is a thin slab (there are
    basements now) with optional holes; the roof is walkable with optional holes."""
    slab(x0, x1, z0, z1, GROUND_Y, floor_thick, floor_holes, "floor_epoxy", temp - 1, eid=name + "_floor")
    t = 0.5
    wall("x", z0, x0 - t, x1 + t, GROUND_Y, h, t, doors_s, mat, temp)
    wall("x", z1, x0 - t, x1 + t, GROUND_Y, h, t, doors_n, mat, temp)
    wall("z", x0, z1 + t / 2, z0 - t / 2, GROUND_Y, h, t, doors_w, mat, temp)
    wall("z", x1, z1 + t / 2, z0 - t / 2, GROUND_Y, h, t, doors_e, mat, temp)
    if roof:
        slab(x0 - 0.5, x1 + 0.5, z0 + 0.5, z1 - 0.5, GROUND_Y + h + 0.5, 0.5, roof_holes, mat, temp, climb=False)


# --------------------------------------------------------------- MED yard
Y_Z0, Y_Z1 = G_Z1, G_Z1 - 52.0      # -236 .. -288
Y_X0, Y_X1 = -28.0, 46.0
# the yard floor runs on under the turbine hall's south wall (no gap at the door)
YARD_HOLES = [(-24.6, -23.4, -257.6, -258.8), (41.0, 44.0, -270.4, -284.0), (-15.8, -10.4, -236.0, -254.2)]   # pump-house ladder, tunnel stair, intake screen house
slab(Y_X0, Y_X1, Y_Z0, Y_Z1 - 2.5, GROUND_Y, 0.4, YARD_HOLES, "concrete_wet", 30.0, eid="yard_floor")
for (x, z, sx, sz) in ((Y_X0 - 0.3, (Y_Z0 + Y_Z1 + 4) / 2, 0.6, Y_Z0 - Y_Z1 - 4), (Y_X1 + 0.3, (Y_Z0 - 273.0) / 2, 0.6, Y_Z0 + 273.0),
                       (Y_X1 + 0.3, (-277.0 + Y_Z1) / 2, 0.6, -277.0 - Y_Z1)):
    entities.append({"type": "box", "pos": [x, 2.6, z], "size": [sx, 4.0, sz], "mat": "fence", "temp_c": 29.5,
                     "collide": {"climb": False, "occluder": False}})
# south fence of the yard with the gallery exit
for (x0, x1) in ((Y_X0, GAL_X0 - 0.6), (GAL_X1 + 0.6, 19.5), (22.5, Y_X1)):
    entities.append({"type": "box", "pos": [(x0 + x1) / 2, 2.6, Y_Z0 + 0.3], "size": [x1 - x0, 4.0, 0.6], "mat": "fence", "temp_c": 29.5,
                     "collide": {"climb": False, "occluder": False}})
towers = []
for row, z in enumerate((Y_Z0 - 15.0, Y_Z0 - 33.0)):
    for k in range(5):
        x = -18.0 + k * 9.5
        towers.append(r3((x, GROUND_Y, z)))
        entities.append({"type": "tower", "id": "tower_%d" % (row * 5 + k), "pos": r3((x, GROUND_Y, z)), "r": 2.4, "h": 15.0,
                         "mat": "tower", "temp_c": 46, "collide": {"climb": False, "occluder": True}})
anchor("tower_count", (8.0, 1.6, Y_Z0 - 24.0))
anchor("water_meter", (36.0, 1.3, Y_Z0 - 12.0))
anchor("look_tap", (37.6, 1.0, Y_Z0 - 12.4))
anchor("look_lng", (40.0, 1.6, Y_Z0 - 38.0))
anchor("guide_robot", (25.0, GROUND_Y, Y_Z0 + 5.5))   # in the visitor centre (v2)
entities.append({"type": "dial_panel", "read": "water", "pos": [36.0, GROUND_Y, Y_Z0 - 12.0 - 0.25], "yaw": 0.0, "public_key": "reads.water.public"})
entities.append({"type": "tap", "pos": [37.6, GROUND_Y, Y_Z0 - 12.4], "yaw": 0.0})
entities.append({"type": "lng_panel", "pos": [40.0, GROUND_Y, Y_Z0 - 38.3], "yaw": -math.pi / 2, "public_key": "reads.stack.public"})
# LNG tank silhouette behind the panel
# product-water pipe rack across the yard
entities.append({"type": "cyl_h", "pos": [8.0, 6.5, Y_Z0 - 24.0], "r": 0.35, "len": 50, "axis": "x", "mat": "pipe", "temp_c": 38})
entities.append({"type": "cyl_h", "pos": [8.0, 7.3, Y_Z0 - 24.0], "r": 0.25, "len": 50, "axis": "x", "mat": "pipe", "temp_c": 44})
for k in range(6):
    entities.append({"type": "box", "pos": [-15.0 + k * 9.5 + 4.75, 3.5, Y_Z0 - 24.0], "size": [0.3, 6.8, 0.3], "mat": "metal_dark", "temp_c": 30,
                     "collide": {"climb": False, "occluder": True}})
# the green tour line: gallery exit -> guide -> towers -> turbine door
tour = [(GAL_X0 + 1.0, Y_Z0 - 1.0), (GAL_X0 + 1.0, Y_Z0 - 6.0), (16.0, Y_Z0 - 7.5), (30.0, Y_Z0 - 9.0), (30.0, Y_Z0 - 44.0), (10.0, Y_Z0 - 46.0), (10.0, Y_Z1 + 0.5)]
entities.append({"type": "floor_line", "pts": [r3((x, GROUND_Y + 0.012, z)) for x, z in tour], "w": 0.22, "mat": "green_line"})
# sodium floodlights on poles
for (x, z) in ((-24, Y_Z0 - 4), (42, Y_Z0 - 4), (-24, Y_Z0 - 46), (42, Y_Z0 - 46), (10, Y_Z0 - 24)):
    entities.append({"type": "cyl", "pos": [x, GROUND_Y, z], "r": 0.1, "h": 9.0, "mat": "metal_dark", "temp_c": 29})
    entities.append({"type": "box", "pos": [x, GROUND_Y + 9.1, z], "size": [0.7, 0.25, 0.4], "mat": "lamp_sodium", "temp_c": 55})
    entities.append({"type": "light", "pos": [x, GROUND_Y + 8.6, z], "color": "#ff8a2a", "energy": 2.2, "range": 26, "shadow": (x, z) == (10, Y_Z0 - 24)})

# --------------------------------------------------------------- turbine hall
T_Z0, T_Z1 = Y_Z1 - 2.0, Y_Z1 - 46.0       # -290 .. -334
T_X0, T_X1 = -20.0, 40.0
T_H = 16.0
DOOR_X = 10.0


PIT_HATCH = (-4.0, -312.0)
LOUVRE_HOLE = (25.0, -332.2)
hall(T_Z0, T_Z1, T_X0, T_X1, T_H, "plant_wall", 46, [(DOOR_X, 4.0, 4.6)], [(DOOR_X, 3.0, 3.2)], "turbine", doors_e=[(-301.5, 1.4, 2.4)],
     floor_holes=[(PIT_HATCH[0] - 0.55, PIT_HATCH[0] + 0.55, PIT_HATCH[1] - 0.55, PIT_HATCH[1] + 0.55)],
     roof_holes=[(LOUVRE_HOLE[0] - 0.6, LOUVRE_HOLE[0] + 0.6, LOUVRE_HOLE[1] - 0.6, LOUVRE_HOLE[1] + 0.6)])
anchor("turbine_door", (DOOR_X, 1.6, T_Z0 - 1.0))
# louvres on the south facade leak orange light (silhouette from the reef)
for k in range(10):
    x = T_X0 + 3 + k * 5.6
    if abs(x - DOOR_X) < 4:
        continue
    entities.append({"type": "box", "pos": [x, GROUND_Y + 11.5, T_Z0 + 0.28], "size": [3.2, 1.6, 0.05], "mat": "louvre_glow", "temp_c": 46})
# gas turbine packages: long enclosures, a tall intake filter house at the south end, the exhaust rising at the north end
GT_Z0, GT_Z1 = -302.5, -317.5
for (x, name) in ((2.0, "gt1"), (24.0, "gt2")):
    entities.append({"type": "box", "id": name, "pos": [x, GROUND_Y + 2.6, (GT_Z0 + GT_Z1) / 2], "size": [6.0, 5.2, GT_Z0 - GT_Z1], "mat": "package", "temp_c": 52,
                     "collide": {"climb": False, "occluder": True}})
    entities.append({"type": "box", "pos": [x, GROUND_Y + 5.5, (GT_Z0 + GT_Z1) / 2], "size": [5.2, 0.6, GT_Z0 - GT_Z1 - 2.0], "mat": "package_dark", "temp_c": 58})
    for k in range(5):   # stiffening ribs along the enclosure
        entities.append({"type": "box", "pos": [x, GROUND_Y + 2.6, GT_Z0 - 1.5 - k * 3.0], "size": [6.15, 5.25, 0.18], "mat": "package_dark", "temp_c": 52})
    # intake filter house (taller than the package; grilles face south)
    entities.append({"type": "box", "pos": [x, GROUND_Y + 3.8, GT_Z0 + 1.4], "size": [6.6, 7.6, 2.8], "mat": "intake", "temp_c": 31,
                     "collide": {"climb": False, "occluder": True}})
    entities.append({"type": "box", "pos": [x, GROUND_Y + 4.6, GT_Z0 + 2.82], "size": [6.0, 5.0, 0.04], "mat": "grille", "temp_c": 31})
    # exhaust: up from the north end, then over to the main duct
    entities.append({"type": "box", "pos": [x, GROUND_Y + 7.2, GT_Z1 + 0.6], "size": [3.0, 4.4, 3.0], "mat": "duct", "temp_c": 160,
                     "collide": {"climb": False, "occluder": True}})
    entities.append({"type": "box", "pos": [x, GROUND_Y + 9.6, (GT_Z1 + 0.6 - 312.0) / 2 - 0.0], "size": [3.0, 2.6, abs(GT_Z1 + 0.6 + 312.0) + 3.0], "mat": "duct", "temp_c": 150})
    entities.append({"type": "cyl_h", "pos": [x, GROUND_Y + 2.4, GT_Z0 - 0.2], "r": 1.3, "len": 0.6, "axis": "z", "mat": "package_dark", "temp_c": 41})
# the main exhaust duct overhead, west to the breeching
entities.append({"type": "box", "id": "duct", "pos": [(T_X0 + 24.0) / 2 + 0.5, GROUND_Y + 9.6, -312.0], "size": [24.0 - T_X0 + 3, 3.2, 3.2], "mat": "duct",
                 "temp_c": 120, "collide": False})
for x in (-12.0, -2.0, 13.0, 20.0):   # duct hangers
    entities.append({"type": "box", "pos": [x, GROUND_Y + 13.0, -312.0], "size": [0.15, 3.6, 0.15], "mat": "metal_dark", "temp_c": 40})
# the quadruped's patrol line: worn paint on the floor
entities.append({"type": "floor_line", "pts": [r3((9.0, GROUND_Y + 0.012, -296.0)), r3((9.0, GROUND_Y + 0.012, -326.0)), r3((13.0, GROUND_Y + 0.012, -326.0)),
                                               r3((13.0, GROUND_Y + 0.012, -296.0)), r3((9.0, GROUND_Y + 0.012, -296.0))], "w": 0.14, "mat": "patrol_paint"})
# breeching on the west wall (the thermal target for the stack temperature) and the stack outside
anchor("stack_flue", (T_X0 + 1.6, GROUND_Y + 4.0, -312.0))
entities.append({"type": "box", "id": "breeching", "pos": [T_X0 + 1.6, GROUND_Y + 5.5, -312.0], "size": [2.8, 8.0, 4.6], "mat": "duct_hot",
                 "temp_c": 312, "collide": {"climb": False, "occluder": True}, "thermal_target": "stack_flue"})
STACK = (T_X0 - 12.0, -312.0)
entities.append({"type": "stack", "pos": [STACK[0], GROUND_Y, STACK[1]], "r": 3.6, "h": 72.0, "mat": "stack", "temp_c": 312})
entities.append({"type": "box", "pos": [(T_X0 + STACK[0]) / 2, GROUND_Y + 6.0, STACK[1]], "size": [abs(T_X0 - STACK[0]), 3.6, 3.6], "mat": "duct",
                 "temp_c": 200, "collide": {"climb": False, "occluder": True}})
anchor("stack_top", (STACK[0], GROUND_Y + 72.4, STACK[1]))
anchor("look_chimney", (T_X0 + 2.5, 1.6, -306.5))
anchor("stack_meter", (T_X0 + 0.6, 1.5, -306.0))
anchor("stack_port", (T_X0 + 0.6, 1.2, -317.5))
entities.append({"type": "dial_panel", "read": "stack", "pos": [T_X0 + 0.3, GROUND_Y, -306.0], "yaw": math.pi / 2, "public_key": "reads.stack.public"})
entities.append({"type": "sample_port", "pos": [T_X0 + 0.3, GROUND_Y + 1.2, -317.5], "yaw": math.pi / 2})
anchor("gen_panel", (T_X1 - 0.6, 1.5, -312.0))
entities.append({"type": "dial_panel", "read": "gen", "pos": [T_X1 - 0.3, GROUND_Y, -312.0], "yaw": -math.pi / 2, "public_key": "reads.gen.public"})
entities.append({"type": "box", "pos": [T_X1 - 1.2, GROUND_Y + 1.6, -306.0], "size": [1.6, 3.2, 6.0], "mat": "cabinet", "temp_c": 52,
                 "collide": {"climb": False, "occluder": True}})
entities.append({"type": "box", "pos": [T_X1 - 1.2, GROUND_Y + 1.6, -318.0], "size": [1.6, 3.2, 6.0], "mat": "cabinet", "temp_c": 52,
                 "collide": {"climb": False, "occluder": True}})
anchor("turbine_console", (DOOR_X, 1.3, T_Z1 + 5.0))
entities.append({"type": "console", "read": "balance", "pos": [DOOR_X, GROUND_Y, T_Z1 + 4.4], "yaw": 0.0, "public_key": "reads.balance.public"})
# light: few strong sodium sources. A key raking across the machines from high on the east wall, a weaker one from the
# west, and two backlights near the north wall so the packages and ducts stand dark against a lit far wall.
entities.append({"type": "light", "kind": "spot", "pos": [T_X1 - 3.0, GROUND_Y + 14.0, T_Z0 - 1.5], "dir": [-0.75, -0.55, -1.0], "color": "#ff8a2a",
                 "energy": 16.0, "range": 70, "angle": 34.0, "shadow": True})
entities.append({"type": "box", "pos": [T_X1 - 3.0, GROUND_Y + 14.2, T_Z0 - 1.2], "size": [0.7, 0.4, 0.5], "mat": "lamp_sodium", "temp_c": 60})
# soft washes on the side walls: the machines stand dark in front of them
for x in (T_X0 + 2.5, T_X1 - 2.5):
    entities.append({"type": "light", "pos": [x, GROUND_Y + 5.0, -309.0], "color": "#ff9a48", "energy": 2.6, "range": 13, "shadow": False})
entities.append({"type": "light", "kind": "spot", "pos": [T_X0 + 1.5, GROUND_Y + 13.0, -322.0], "dir": [1.0, -0.5, 0.3], "color": "#ff9a40",
                 "energy": 6.0, "range": 50, "angle": 35.0, "shadow": False})
entities.append({"type": "box", "pos": [T_X0 + 1.0, GROUND_Y + 13.1, -322.0], "size": [0.6, 0.4, 0.6], "mat": "lamp_sodium", "temp_c": 60})
for (x, sh) in ((-2.0, True), (26.0, False)):
    entities.append({"type": "light", "pos": [x, GROUND_Y + 7.5, T_Z1 + 3.0], "color": "#ff9030", "energy": 8.0, "range": 22, "shadow": sh})
    entities.append({"type": "box", "pos": [x, GROUND_Y + 7.0, T_Z1 + 2.2], "size": [0.5, 0.3, 0.3], "mat": "lamp_sodium", "temp_c": 60})
# a pool of sodium on the floor between the machines, behind them as seen from the door
entities.append({"type": "light", "kind": "spot", "pos": [12.0, GROUND_Y + 14.5, -318.0], "dir": [0, -1, 0], "color": "#ff8a2a", "energy": 12.0, "range": 30, "angle": 22.0, "shadow": False})
# the north wall glows faintly under the louvres (light spilling in), a backdrop for the ducts
entities.append({"type": "box", "pos": [(T_X0 + T_X1) / 2, GROUND_Y + 6.5, T_Z1 + 0.28], "size": [T_X1 - T_X0 - 2, 5.0, 0.04], "mat": "wall_glow", "temp_c": 46})
# a small warm practical over the door inside, and one at the catwalk stair
entities.append({"type": "light", "pos": [DOOR_X, GROUND_Y + 5.2, T_Z0 - 1.0], "color": "#ffb060", "energy": 1.2, "range": 7, "shadow": False})
entities.append({"type": "light", "pos": [T_X1 - 2.0, GROUND_Y + 3.0, T_Z1 + 6.0], "color": "#ffb060", "energy": 0.9, "range": 6, "shadow": False})
for k in range(6):
    x = T_X0 + 5 + k * 10.0
    entities.append({"type": "box", "pos": [x, GROUND_Y + 11.0, T_Z1 + 0.3], "size": [6.0, 3.2, 0.05], "mat": "louvre_glow", "temp_c": 46})
for z in (-300, -322):
    entities.append({"type": "box", "pos": [T_X1 - 0.3, GROUND_Y + 11.0, z], "size": [0.05, 3.2, 8.0], "mat": "louvre_glow", "temp_c": 46})
# catwalk along the north wall at 6 m (grating, rails) with a stair down at the east end, and a gantry beam
CW_Y = GROUND_Y + 6.0
entities.append({"type": "box", "pos": [(T_X0 + T_X1) / 2, CW_Y - 0.05, T_Z1 + 1.4], "size": [T_X1 - T_X0 - 1.0, 0.1, 1.6], "mat": "grating", "temp_c": 32,
                 "collide": {"climb": False, "occluder": False}})
entities.append({"type": "box", "pos": [(T_X0 + T_X1) / 2, CW_Y + 1.0, T_Z1 + 2.2], "size": [T_X1 - T_X0 - 1.0, 0.05, 0.05], "mat": "rail", "temp_c": 30})
entities.append({"type": "box", "pos": [(T_X0 + T_X1) / 2, CW_Y + 0.5, T_Z1 + 2.2], "size": [T_X1 - T_X0 - 1.0, 0.04, 0.04], "mat": "rail", "temp_c": 30})
for k in range(16):
    entities.append({"type": "box", "pos": [T_X0 + 1.5 + k * 3.7, CW_Y + 0.5, T_Z1 + 2.2], "size": [0.05, 1.0, 0.05], "mat": "rail", "temp_c": 30})
    entities.append({"type": "box", "pos": [T_X0 + 1.5 + k * 3.7, CW_Y - 0.6, T_Z1 + 2.15], "size": [0.12, 1.1, 0.12], "mat": "metal_dark", "temp_c": 30})
STEPS = 24
for k in range(STEPS):
    top = GROUND_Y + (CW_Y - GROUND_Y) * (k + 1) / STEPS
    z = T_Z1 + 2.4 + (STEPS - k) * 0.28
    entities.append({"type": "box", "pos": [T_X1 - 2.0, top - 0.06, z], "size": [1.1, 0.12, 0.3], "mat": "grating", "temp_c": 32,
                     "collide": {"climb": True, "occluder": False}})
entities.append({"type": "box", "pos": [(T_X0 + T_X1) / 2, GROUND_Y + 12.5, -310.0], "size": [T_X1 - T_X0, 0.6, 0.8], "mat": "gantry", "temp_c": 32})
for x in (T_X0 + 0.5, T_X1 - 0.5):
    entities.append({"type": "box", "pos": [x, GROUND_Y + 12.5, -310.0], "size": [0.6, 1.4, 1.0], "mat": "gantry", "temp_c": 32})
entities.append({"type": "box", "pos": [24.0, GROUND_Y + 12.0, -310.0], "size": [1.6, 0.9, 1.4], "mat": "gantry", "temp_c": 32})
entities.append({"type": "box", "pos": [24.0, GROUND_Y + 9.6, -310.0], "size": [0.04, 4.0, 0.04], "mat": "metal_dark", "temp_c": 30})
entities.append({"type": "box", "pos": [24.0, GROUND_Y + 7.4, -310.0], "size": [0.35, 0.5, 0.25], "mat": "gantry", "temp_c": 30})
# public display: 正常
entities.append({"type": "public_screen", "pos": [DOOR_X - 6.0, GROUND_Y + 4.0, T_Z1 + 0.3], "yaw": 0.0, "key": "reads.balance.public", "w": 4.0, "h": 1.5})

# --------------------------------------------------------------- compute hall
C_Z0, C_Z1 = T_Z1 - 2.0, T_Z1 - 44.0       # -336 .. -378
C_X0, C_X1 = -20.0, 40.0
C_H = 9.0
entities.append({"type": "box", "pos": [DOOR_X, GROUND_Y - 0.4, (T_Z1 + C_Z0) / 2], "size": [3.0, 1.0, 2.6], "mat": "floor_epoxy", "temp_c": 30,
                 "collide": {"climb": True, "occluder": False}})
for x in (DOOR_X - 1.75, DOOR_X + 1.75):
    entities.append({"type": "box", "pos": [x, GROUND_Y + 1.8, (T_Z1 + C_Z0) / 2], "size": [0.5, 3.6, 2.6], "mat": "plant_wall", "temp_c": 30,
                     "collide": {"climb": False, "occluder": True}})
entities.append({"type": "box", "pos": [DOOR_X, GROUND_Y + 3.8, (T_Z1 + C_Z0) / 2], "size": [4.0, 0.4, 2.6], "mat": "plant_wall", "temp_c": 30,
                 "collide": {"climb": False, "occluder": True}})
ROOM_Z = -352.0
TILES = [(-8.0, -345.5), (28.0, -345.5), (-8.0, -365.5), (28.0, -365.5)]
SHAFT = (-14.0, -350.5)
hall(C_Z0, C_Z1, C_X0, C_X1, C_H, "white_wall", 24, [(DOOR_X, 3.0, 3.2)], [(DOOR_X, 3.4, 3.4)], "compute", doors_e=[(ROOM_Z, 1.0, 2.2)],
     doors_w=[(-360.0, 1.1, 1.2)], floor_thick=0.1,
     floor_holes=[(x - 0.45, x + 0.45, z - 0.45, z + 0.45) for (x, z) in TILES],
     roof_holes=[(SHAFT[0] - 0.7, SHAFT[0] + 0.7, SHAFT[1] - 0.7, SHAFT[1] + 0.7)])
anchor("compute_door", (DOOR_X, 1.6, C_Z0 - 1.2))
anchor("hall_cabinet", (DOOR_X + 3.6, 1.5, C_Z0 - 1.0))
entities.append({"type": "dial_panel", "read": "headcount", "pos": [DOOR_X + 3.6, GROUND_Y, C_Z0 - 0.6], "yaw": math.pi, "public_key": "reads.headcount.public",
                 "cabinet": True})
racks = []
for row in range(6):
    z = C_Z0 - 7.0 - row * 5.0
    for x0, x1 in ((C_X0 + 2.0, DOOR_X - 2.2), (DOOR_X + 2.2, C_X1 - 3.0)):
        racks.append({"from": r3((x0, GROUND_Y, z)), "to": r3((x1, GROUND_Y, z)), "h": 2.2, "d": 1.1})
        entities.append({"type": "box", "pos": [(x0 + x1) / 2, GROUND_Y + 1.1, z], "size": [x1 - x0, 2.2, 1.1], "mat": "none", "temp_c": 34.5,
                         "collide": {"climb": False, "occluder": True}, "visible": False})
entities.append({"type": "racks", "id": "compute_racks", "rows": racks, "unit_w": 0.62, "temp_c": 34.5})
anchor("look_nameplate", (DOOR_X - 2.4, 1.5, C_Z0 - 6.35))
entities.append({"type": "nameplate", "pos": [DOOR_X - 2.4, GROUND_Y + 1.5, C_Z0 - 6.43], "yaw": 0.0})
for k in range(4):
    for x in (-6, 10, 26):
        z = C_Z0 - 9.5 - k * 10.0
        entities.append({"type": "box", "pos": [x, GROUND_Y + C_H - 0.25, z], "size": [4.0, 0.08, 0.3], "mat": "lamp_cold", "temp_c": 30})
        entities.append({"type": "light", "pos": [x, GROUND_Y + C_H - 0.8, z], "color": "#8fc4ff", "energy": 1.1, "range": 11, "shadow": False})
# Cheng Yao's room behind an unmarked door on the east wall
anchor("look_room_door", (C_X1 - 0.7, 1.5, ROOM_Z))
entities.append({"type": "door_gap", "pos": [C_X1, GROUND_Y, ROOM_Z], "yaw": -math.pi / 2, "w": 1.0, "temp_c": 26.0})
R_X0, R_X1, R_Z0, R_Z1 = C_X1, C_X1 + 7.0, ROOM_Z + 4.0, ROOM_Z - 4.0
entities.append({"type": "box", "pos": [(R_X0 + R_X1) / 2, (GROUND_Y - 1) / 2, ROOM_Z], "size": [R_X1 - R_X0, GROUND_Y + 1, 8.0], "mat": "floor_wood",
                 "temp_c": 27, "collide": {"climb": True, "occluder": False}})
for (p, s) in (([R_X1, 1.5 + GROUND_Y, ROOM_Z], [0.3, 3.0, 8.0]), ([(R_X0 + R_X1) / 2, 1.5 + GROUND_Y, R_Z0], [7.0, 3.0, 0.3]),
               ([(R_X0 + R_X1) / 2, 1.5 + GROUND_Y, R_Z1], [7.0, 3.0, 0.3]), ([(R_X0 + R_X1) / 2, 3.1 + GROUND_Y, ROOM_Z], [7.4, 0.2, 8.4])):
    entities.append({"type": "box", "pos": p, "size": s, "mat": "room_wall", "temp_c": 27.5, "collide": {"climb": False, "occluder": True}})
anchor("look_bed", (R_X1 - 1.2, 1.0, ROOM_Z - 2.4))
anchor("look_schedule", (R_X0 + 3.2, 1.7, R_Z0 - 0.3))
anchor("room_inside", (R_X0 + 2.0, GROUND_Y, ROOM_Z))
entities.append({"type": "bed", "pos": [R_X1 - 1.2, GROUND_Y, ROOM_Z - 2.4], "yaw": 0.0})
entities.append({"type": "schedule_screen", "pos": [R_X0 + 3.2, GROUND_Y + 1.6, R_Z0 - 0.2], "yaw": math.pi})
entities.append({"type": "light", "pos": [R_X0 + 3.2, GROUND_Y + 1.6, R_Z0 - 1.0], "color": "#bcd8ff", "energy": 0.5, "range": 5, "shadow": False})

# --------------------------------------------------------------- rehearsal hall
H_Z0, H_Z1 = C_Z1 - 2.0, C_Z1 - 72.0       # -380 .. -450
H_X0, H_X1 = -36.0, 56.0
H_H = 30.0
POD = (DOOR_X, (H_Z0 + H_Z1) / 2 - 2.0)      # conductor's podium
entities.append({"type": "box", "pos": [DOOR_X, GROUND_Y - 0.4, (C_Z1 + H_Z0) / 2], "size": [3.4, 1.0, 2.6], "mat": "floor_epoxy", "temp_c": 30,
                 "collide": {"climb": True, "occluder": False}})
for x in (DOOR_X - 1.95, DOOR_X + 1.95):
    entities.append({"type": "box", "pos": [x, GROUND_Y + 1.9, (C_Z1 + H_Z0) / 2], "size": [0.5, 3.8, 2.6], "mat": "white_wall", "temp_c": 24,
                     "collide": {"climb": False, "occluder": True}})
LOFT_Y = GROUND_Y + 14.0
LOFT_DOOR_X = 27.5
POD_HATCH = (DOOR_X + 3.6, (H_Z0 + H_Z1) / 2 - 2.0)
HALL_ROOF_HOLE = (LOFT_DOOR_X, H_Z1 + 10.0)
hall(H_Z0, H_Z1, H_X0, H_X1, H_H, "hall_wall", 27, [(DOOR_X, 3.4, 3.4), (-24.0, 2.0, 2.4), (LOFT_DOOR_X, 1.3, 2.3, LOFT_Y)], [], "rehearsal",
     doors_e=[(H_Z1 + 5.0, 2.0, 2.4)],
     floor_holes=[(POD_HATCH[0] - 0.55, POD_HATCH[0] + 0.55, POD_HATCH[1] - 0.55, POD_HATCH[1] + 0.55)],
     roof_holes=[(HALL_ROOF_HOLE[0] - 0.6, HALL_ROOF_HOLE[0] + 0.6, HALL_ROOF_HOLE[1] - 0.6, HALL_ROOF_HOLE[1] + 0.6)])
anchor("hall_door", (DOOR_X, 1.6, H_Z0 - 2.0))
anchor("cheng_podium", (POD[0] + 1.4, GROUND_Y, POD[1] + 1.4))
anchor("look_podium", (POD[0], 1.0, POD[1]))
anchor("hall_console", (DOOR_X - 5.0, 1.2, H_Z0 - 9.0))
anchor("look_list", (DOOR_X - 5.0, 1.2, H_Z0 - 9.0))
anchor("look_screen", (DOOR_X, 14.0, H_Z1 + 2.0))
anchor("look_rows", (DOOR_X + 14.0, 2.5, POD[1]))
anchor("hall_exit_mid", (DOOR_X, 1.6, H_Z0 - 5.0))
# exits: left near & lit (south wall, x=-24), right far & dark (east wall, far north).
# Each opens into a small vestibule; crossing into it is walking through that door.
EXL = (-24.0, H_Z0)               # door centre on the south wall
EXR = (H_X1, H_Z1 + 5.0)          # door centre on the east wall
anchor("exit_left", (EXL[0], GROUND_Y + 1.2, EXL[1]))
anchor("exit_right", (EXR[0], GROUND_Y + 1.2, EXR[1]))
anchor("care_left", (EXL[0], GROUND_Y, EXL[1] + 2.2))
anchor("care_right", (EXR[0] + 2.2, GROUND_Y, EXR[1]))
anchor("exit_left_in", (EXL[0], GROUND_Y, EXL[1] - 2.0))
anchor("exit_right_in", (EXR[0] - 2.0, GROUND_Y, EXR[1]))
exits = {
    "L": {"door": r3((EXL[0], GROUND_Y, EXL[1])), "yaw": 0.0, "lit": True, "trigger": {"min": [EXL[0] - 1.2, -1, EXL[1] + 0.7], "max": [EXL[0] + 1.2, 5, EXL[1] + 4.0]}},
    "R": {"door": r3((EXR[0], GROUND_Y, EXR[1])), "yaw": math.pi / 2, "lit": False, "trigger": {"min": [EXR[0] + 0.7, -1, EXR[1] - 1.2], "max": [EXR[0] + 4.0, 5, EXR[1] + 1.2]}},
}
for (cx, cz, sx, sz) in ((EXL[0], EXL[1] + 2.2, 3.4, 4.0), (EXR[0] + 2.2, EXR[1], 4.0, 3.4)):
    entities.append({"type": "box", "pos": [cx, (GROUND_Y - 1) / 2, cz], "size": [sx, GROUND_Y + 1, sz], "mat": "floor_epoxy", "temp_c": 26,
                     "collide": {"climb": True, "occluder": False}})
    entities.append({"type": "box", "pos": [cx, GROUND_Y + 3.0, cz], "size": [sx, 0.3, sz], "mat": "hall_wall", "temp_c": 26,
                     "collide": {"climb": False, "occluder": True}})
# vestibule walls
for (p, sz) in (([EXL[0] - 1.6, GROUND_Y + 1.5, EXL[1] + 2.2], [0.2, 3.0, 4.0]), ([EXL[0] + 1.6, GROUND_Y + 1.5, EXL[1] + 2.2], [0.2, 3.0, 4.0]),
                ([EXL[0], GROUND_Y + 1.5, EXL[1] + 4.1], [3.4, 3.0, 0.2]),
                ([EXR[0] + 2.2, GROUND_Y + 1.5, EXR[1] - 1.6], [4.0, 3.0, 0.2]), ([EXR[0] + 2.2, GROUND_Y + 1.5, EXR[1] + 1.6], [4.0, 3.0, 0.2]),
                ([EXR[0] + 4.1, GROUND_Y + 1.5, EXR[1]], [0.2, 3.0, 3.4])):
    entities.append({"type": "box", "pos": p, "size": sz, "mat": "hall_wall", "temp_c": 26, "collide": {"climb": False, "occluder": True}})
entities.append({"type": "exit_door", "side": "L", "pos": exits["L"]["door"], "yaw": 0.0, "lit": True})
entities.append({"type": "exit_door", "side": "R", "pos": exits["R"]["door"], "yaw": math.pi / 2, "lit": False})
entities.append({"type": "light", "pos": [EXL[0], GROUND_Y + 2.9, EXL[1] - 0.9], "color": "#9fe9d0", "energy": 1.2, "range": 7, "shadow": False})
entities.append({"type": "console", "read": "", "pos": [DOOR_X - 5.0, GROUND_Y, H_Z0 - 9.4], "yaw": 0.0, "key": ""})
entities.append({"type": "podium", "pos": [POD[0], GROUND_Y, POD[1]], "r": 2.2})
entities.append({"type": "light", "kind": "spot", "pos": [POD[0], GROUND_Y + H_H - 1.0, POD[1]], "dir": [0, -1, 0], "color": "#dfe9ff", "energy": 40.0,
                 "range": 40, "angle": 6.0, "shadow": True})
entities.append({"type": "light_cone", "pos": [POD[0], GROUND_Y + H_H - 1.0, POD[1]], "h": H_H - 1.0, "r": 2.6, "energy": 0.05})
entities.append({"type": "big_screen", "pos": [DOOR_X, GROUND_Y + 14.0, H_Z1 + 1.8], "w": 22.0, "h": 9.0})
# choir risers: a U of tiers around the podium (west, north, east), stepping up toward the walls
risers = []
for tier in range(8):
    rise = 1.2 * (tier + 1)
    inset = 8.0 + tier * 2.3
    risers.append({"tier": tier, "y": round(GROUND_Y + rise, 3),
                   "x0": round(POD[0] - inset - 2.3, 3), "x1": round(POD[0] + inset + 2.3, 3),
                   "zn": round(POD[1] - inset - 2.3, 3), "zs": round(POD[1] + 12.0, 3), "inset": inset, "depth": 2.3})
entities.append({"type": "risers", "id": "choir", "pod": r3((POD[0], GROUND_Y, POD[1])), "tiers": risers, "lights": 5000, "temp_c": 34.5})
for (x, z) in ((POD[0] - 30, POD[1]), (POD[0] + 30, POD[1]), (POD[0], POD[1] - 30)):
    entities.append({"type": "light", "pos": [x, GROUND_Y + 14, z], "color": "#5a7cff", "energy": 0.25, "range": 24, "shadow": False})

# stand points in front of each read (checkpoint respawn)
anchor("stack_stand", (T_X0 + 1.9, GROUND_Y, -306.0))
anchor("gen_stand", (T_X1 - 1.9, GROUND_Y, -312.0))
anchor("balance_stand", (DOOR_X, GROUND_Y, T_Z1 + 6.4))
anchor("water_stand", (36.0, GROUND_Y, Y_Z0 - 10.9))
anchor("headcount_stand", (DOOR_X + 3.6, GROUND_Y, C_Z0 - 2.2))
anchor("plant_entry", (GAL_X0 + 1.0, GROUND_Y, gal_mid))

# --------------------------------------------------------------- plant silhouette helpers
glows = [r3((10, 12, T_Z0 + 4)), r3((STACK[0], 20, STACK[1])), r3((10, 8, Y_Z0 - 24))]

# --------------------------------------------------------------- robots
robots = {
    "dog": {"type": "dog", "cfg": {"speed": 1.7, "engage_speed": 5.2, "range": 20, "fov": 90, "detect": 0.7, "eye": 0.8, "r": 0.45,
                                   "escort": "taxi", "escort_time": 9, "pause": 2.2, "leash": 2.5,
                                   "_source": "design-v2/npc/robots.json dog.perception (weakness: it cannot leave its patrol line -> leash); escort card = fail.taxi"},
            "path": [[DOOR_X - 1.0, -296.0], [DOOR_X - 1.0, -326.0, 3.14], [DOOR_X + 3.0, -326.0], [DOOR_X + 3.0, -296.0, 0.0]],
            "eye": 0.8},
    "guide": {"anchor": "guide_robot", "yaw": math.pi},   # faces south, toward the apron door
    "crab": {"anchor": "crab_r14", "boat": "crab_boat"},
}

# --------------------------------------------------------------- zones / env
zones = [
    {"id": "seawall", "min": [-200, -10, -2], "max": [200, 80, 60], "mood": "reef"},
    {"id": "reef", "min": [-200, -10, LZ - 1], "max": [200, 80, -2], "mood": "reef"},
    {"id": "shore", "min": [-200, -10, WALL_Z - WALL_T], "max": [200, 80, LZ - 1], "mood": "shore"},
    {"id": "gallery", "min": [GAL_X0 - 1, -10, G_Z1], "max": [GAL_X1 + 1, 10, WALL_Z - WALL_T], "mood": "gallery"},
    {"id": "med", "min": [Y_X0 - 1, -10, Y_Z1], "max": [Y_X1 + 30, 80, Y_Z0], "mood": "plant"},
    {"id": "turbine", "min": [T_X0, -10, T_Z1], "max": [T_X1, 40, T_Z0 + 0.3], "mood": "turbine"},
    {"id": "compute", "min": [C_X0, -10, C_Z1 + 0.3], "max": [C_X1, 40, T_Z1], "mood": "compute"},
    {"id": "room", "min": [C_X1, -10, R_Z1], "max": [R_X1 + 1, 40, R_Z0], "mood": "room"},
    {"id": "hall", "min": [H_X0, -10, H_Z1 - 1], "max": [H_X1, 60, C_Z1 + 0.3], "mood": "hall"},
]
shots = {
    "spawn_north": [0, 2.2, SPAWN_Z, 0, 1.4, -40],
    "first_fork": [0, TREAD_Y, hub_z(1) + 2.3, 0, 0.9, hub_z(1) - 6],
    "station5": [0, TREAD_Y, hub_z(5) + 2.0, 0, 1.4, hub_z(5) - 1.5],
    "lit_side": [0, TREAD_Y, hub_z(3) - 1.0, 5.0, 0.8, hub_z(3) - 8],
    "v7_side": [0.5, TREAD_Y, hub_z(7) - 1.2, crab_p[0], 0.5, crab_p[2] - 1.0],
    "boat": [spur_pts[6][0], TREAD_Y, spur_pts[6][2], boat_c[0], 2.0, boat_c[1]],
    "console": [0.2, TREAD_Y, hub_z(9) + 1.6, 1.2, 1.4, hub_z(9) + 0.6],
    "station8_thermal": [0, TREAD_Y, hub_z(8) + 1.0, 0, 0.8, hub_z(8) - 14],
    "landing": [-3.0, GROUND_Y, LZ - 3.0, 6, 6.5, WALL_Z - 30],
    "tongue": [9.6, GROUND_Y + 0.4, WALL_Z + 2.0, 18.0, -1.0, WALL_Z + 22.0],
    "gallery": [GAL_X0 + 1.0, GROUND_Y, G_Z0 - WALL_T - 2.0, GAL_X0 + 1.4, 1.6, G_Z1],
    "med": [GAL_X0 + 1.0, GROUND_Y, Y_Z0 - 1.5, 16.0, 3.0, Y_Z0 - 22.0],
    "turbine": [DOOR_X + 1.5, GROUND_Y, T_Z0 - 1.5, 2.0, 5.0, T_Z1 + 2],
    "stack_thermal": [T_X0 + 7.0, GROUND_Y, -311.0, T_X0 + 1.6, 5.0, -312.0],
    "gen": [T_X1 - 2.6, GROUND_Y, -313.2, T_X1 - 0.3, 1.4, -312.0],
    "compute": [DOOR_X, GROUND_Y, C_Z0 - 1.5, DOOR_X - 8.0, 1.4, C_Z1 + 4.0],
    "room": [R_X0 + 0.8, GROUND_Y, ROOM_Z + 2.4, R_X1 - 1.0, 0.8, ROOM_Z - 2.6],
    "hall": [DOOR_X, GROUND_Y, H_Z0 - 1.2, POD[0], 4.0, POD[1] - 10.0],
    "th_gallery_mouth": [2.0, GROUND_Y, LZ - 8.0, GAL_X0 + 1.0, 1.6, WALL_Z - 3.0],
    "th_yard": [GAL_X0 + 1.0, GROUND_Y, G_Z1 + 8.0, GAL_X0 + 1.0, 1.8, Y_Z0 - 6.0],
    "th_turbine_door": [DOOR_X - 2.0, GROUND_Y, Y_Z1 + 10.0, DOOR_X, 2.0, T_Z0],
    "th_compute_door": [DOOR_X + 2.5, GROUND_Y, T_Z1 + 9.0, DOOR_X, 1.6, T_Z1],
    "th_hall_door": [DOOR_X + 3.0, GROUND_Y, C_Z1 + 9.0, DOOR_X, 1.6, C_Z1],
    "th_room_door": [C_X1 - 5.0, GROUND_Y, ROOM_Z + 3.0, C_X1, 1.2, ROOM_Z],
    "fig_cheng": [POD[0] + 1.6, GROUND_Y + 0.35, POD[1] + 3.5, POD[0] + 1.4, GROUND_Y + 1.5, POD[1] + 1.4],
    "fig_guide": [22.4, GROUND_Y, Y_Z0 + 7.6, 25.0, GROUND_Y + 1.3, Y_Z0 + 5.5],
    "room_bed": [R_X1 - 2.6, GROUND_Y, ROOM_Z - 1.0, R_X1 - 0.5, 0.6, ROOM_Z - 2.4],
    "cheng": [POD[0] + 0.3, GROUND_Y + 0.35, POD[1] + 3.6, POD[0] + 1.4, 1.5, POD[1] + 1.4],
    "console_view": [DOOR_X - 5.0, GROUND_Y, H_Z0 - 7.6, DOOR_X - 5.0, 1.0, H_Z0 - 9.4],
    "door_left": [-20.0, GROUND_Y, H_Z0 - 6.0, -24.0, 1.6, H_Z0],
    "door_right": [H_X1 - 6.0, GROUND_Y, H_Z1 + 9.0, H_X1, 1.6, H_Z1 + 5.0],
    "hall_podium": [POD[0] + 1.5, GROUND_Y + 0.35, POD[1] + 4.0, POD[0] - 8.0, 9.0, POD[1] - 22.0],
    "stack_out": [0, GROUND_Y, LZ - 6.0, STACK[0], 40.0, STACK[1]],
}

exec(open(os.path.join(ROOT, "tools", "gen_v2.py"), encoding="utf-8").read())
exec(open(os.path.join(ROOT, "tools", "gen_v2b.py"), encoding="utf-8").read())
exec(open(os.path.join(ROOT, "tools", "gen_v2a.py"), encoding="utf-8").read())
exec(open(os.path.join(ROOT, "tools", "gen_v2_listen.py"), encoding="utf-8").read())
exec(open(os.path.join(ROOT, "tools", "gen_v2_roof.py"), encoding="utf-8").read())    # lane F: Cheng on the roof
exec(open(os.path.join(ROOT, "tools", "gen_v2_predict.py"), encoding="utf-8").read())     # lane E: the plant predictor
exec(open(os.path.join(ROOT, "tools", "gen_v2_escort.py"), encoding="utf-8").read())      # 6B2 lane C: the guide's tour, the intake crabs
exec(open(os.path.join(ROOT, "tools", "gen_v2_waits.py"), encoding="utf-8").read())       # lane G: every wait point reachable

layout = {
    "meta": {"chapter": "ch8", "units": "m", "north": "-z", "generator": "tools/gen_layout_ch8.py",
             "tread_y": TREAD_Y, "hub_r": HUB_R, "path_w": PATH_W, "m_per_min": M_PER_MIN, "ground_y": GROUND_Y,
             "sea_y0": SEA_Y0, "tide_step": TIDE_STEP, "sea_temp": 30.2, "reef_temp": 30.0,
             "plume": {"from": anchors["outfall_mouth"], "dir": [0.3, 1.0], "len": 90.0, "w0": 4.5, "w1": 26.0, "dt": 8.0},
             "stack_red": anchors["stack_top"], "reef_z": [0.0, LZ - 1.0]},
    "forks": [{"L": {"min": a["min"], "lit": bool(a.get("lit")), "v7": bool(a.get("v7"))},
               "R": {"min": b["min"], "lit": bool(b.get("lit")), "v7": bool(b.get("v7"))}} for a, b in FORKS],
    "stations": STATIONS,
    "anchors": anchors,
    "reef": {"hubs": hubs, "paths": paths, "columns": columns, "station_props": stations, "spur": spur_pts, "spur_from": [6, "R", 0.56],
             "boat": boat, "beacons": beacons},
    "zones": zones,
    "glows": glows,
    "towers": towers,
    "robots": robots,
    "exits": exits,
    "v2": V2,
    "graph": GRAPH,
    "devices": DEVICES,
    "ladders": LADDERS,
    "openers": OPENERS,
    "water": WATER,
    "props": PROPS,
    "pipes": PIPES,
    "floors": FLOORS,
    "routes": ROUTES,
    "nav": NAV,
    "doors": DOORS,
    "emergency": EMERGENCY,
    "systems": SYSL,
    "shots": shots,
    "entities": entities,
}

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(layout, fh, ensure_ascii=False, indent=0)
print("wrote", OUT, "anchors", len(anchors), "entities", len(entities), "paths", len(paths))
for p in paths:
    if p["min"] == 3:
        print("  fork %d %s  len %.1f m  bulge %.1f m" % (p["fork"] + 1, p["side"], p["len"], p["bulge"]))
