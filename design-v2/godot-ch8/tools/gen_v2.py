# North shore 2.0, step A (the space). exec'd by tools/gen_layout_ch8.py just before the layout is written; it shares
# that script's globals (entities, anchors, zones, shots, slab(), wall(), r3(), the T_/C_/H_ constants ...).
# Coordinates: x east, y up, z south (north is -z). All new positions live here, none in the game code.

GY = GROUND_Y                 # 0.6  ground floor
BY = GY - 4.2                 # -3.6 basement floor
BC = GY - 0.4                 # 0.2  underside of the ground slabs
TUN_C = -1.0                  # tunnel ceiling (2.6 m clear)
WATER_Y = SEA_Y0              # the intake channel is held at the low-tide level behind the rack
CH_F = WATER_Y - 0.9          # channel bed: water 0.9 m deep
PLEN_F = GY - 1.25            # plenum floor: 1.15 m clear under the 0.1 m tiles (crouch capsule 1.08)
TW_Y = GY + 16.8              # tower walk deck (above the tower caps)
TR_Y = GY + T_H + 0.5         # turbine roof
CR_Y = GY + C_H + 0.5         # compute roof
HR_Y = GY + H_H + 0.5         # rehearsal hall roof
STK_Y = GY + 24.0             # ring platform on the stack

PROPS, PIPES, DEVICES, LADDERS, OPENERS, WATER, FLOORS, ROUTES, LIT = [], [], [], [], [], [], [], [], []
SEA_CUTS = []
V2ZONES = []                  # zone boxes appended to `zones`
_rails = {}                   # zone -> visual rail boxes
_steps = {}                   # (zone, mat) -> step boxes


def R(v, n=3):
    return round(v, n)


def ent(d, zone=None):
    if zone:
        d["zone"] = zone
    entities.append(d)
    return d


def ab(x0, x1, y0, y1, z0, z1, mat, temp=29.5, col=None, zone=None, vis=True, eid=None):
    """Axis-aligned box from extents. col: None | 'floor' (walkable, climbable) | 'wall' (no mantle, occludes) | 'solid'
    (mantle ok, occludes) | 'rail' (no mantle, does not occlude)."""
    xa, xb, ya, yb, za, zb = min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), min(z0, z1), max(z0, z1)
    d = {"type": "box", "pos": [R((xa + xb) / 2), R((ya + yb) / 2), R((za + zb) / 2)], "size": [R(xb - xa), R(yb - ya), R(zb - za)],
         "mat": mat, "temp_c": temp}
    if col:
        d["collide"] = {"climb": col in ("floor", "solid"), "occluder": col in ("wall", "solid")}
    if not vis:
        d["visible"] = False
    if eid:
        d["id"] = eid
    return ent(d, zone)


def P(k, zone, p, s=(1, 1, 1), r=(0, 0, 0), solid=None, c=None):
    """A prop drawn as one MultiMesh instance per (zone, kind). solid: add an invisible collider of the same box."""
    d = {"k": k, "z": zone, "p": [R(p[0]), R(p[1]), R(p[2])], "s": [R(s[0]), R(s[1]), R(s[2])]}
    if any(abs(a) > 1e-6 for a in r):
        d["r"] = [R(r[0], 4), R(r[1], 4), R(r[2], 4)]
    if c:
        d["c"] = c
    PROPS.append(d)
    if solid:
        sx, sz = (s[2], s[0]) if abs(abs(r[1]) - math.pi / 2) < 0.01 else (s[0], s[2])
        ab(p[0] - sx / 2, p[0] + sx / 2, p[1] - s[1] / 2, p[1] + s[1] / 2, p[2] - sz / 2, p[2] + sz / 2, "none", 29.5, solid, vis=False)
    return d


def light(zone, p, color, energy, rng_m, kind="omni", dirv=None, angle=30.0, lamp="lamp_sodium", head=True, lit=True):
    e = {"type": "light", "pos": r3(p), "color": color, "energy": energy, "range": rng_m, "shadow": False}
    if kind == "spot":
        e["kind"] = "spot"
        e["dir"] = dirv
        e["angle"] = angle
    ent(e, zone)
    if head:
        P(lamp, zone, (p[0], p[1] + 0.15, p[2]), (0.45, 0.12, 0.25))
    if lit:
        rr = min(rng_m * 0.45, 7.0)
        pass
        if False: LIT.append({"id": "lit_%d" % len(LIT), "zone": zone, "min": r3((p[0] - rr, p[1] - 12.0, p[2] - rr)), "max": r3((p[0] + rr, p[1] + 0.5, p[2] + rr))})


def pipe(zone, a, b, r, mat="pipe", temp=40.0, flanges=3.0, hang_to=None):
    PIPES.append({"a": r3(a), "b": r3(b), "r": r, "m": mat, "t": temp, "z": zone})
    L = math.dist(a, b)
    if L < 0.1:
        return
    d = [(b[i] - a[i]) / L for i in range(3)]
    rot = (0, 0, math.pi / 2) if abs(d[0]) > 0.7 else ((math.pi / 2, 0, 0) if abs(d[2]) > 0.7 else (0, 0, 0))
    n = int(L / flanges)
    for k in range(1, n + 1):
        q = [a[i] + d[i] * k * flanges for i in range(3)]
        if k * flanges > L - 0.3:
            break
        P("flange", zone, q, (r * 2.7, 0.07, r * 2.7), rot)
        if hang_to is not None and k % 2 == 0:
            P("hanger", zone, (q[0], (q[1] + hang_to) / 2, q[2]), (0.05, abs(hang_to - q[1]), 0.05))


def rail(zone, x0, z0, x1, z1, y, h=1.1, solid=True):
    """A guard rail from (x0,z0) to (x1,z1) standing on y: posts, two rails, kick plate; an invisible no-mantle collider."""
    L = math.hypot(x1 - x0, z1 - z0)
    along_x = abs(x1 - x0) >= abs(z1 - z0)
    items = _rails.setdefault(zone, [])
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    for hh in (h, h * 0.5):
        items.append([cx, y + hh, cz, L if along_x else 0.05, 0.05, 0.05 if along_x else L])
    n = max(1, int(L / 1.8))
    for k in range(n + 1):
        t = k / n
        items.append([x0 + (x1 - x0) * t, y + h / 2, z0 + (z1 - z0) * t, 0.05, h, 0.05])
    if solid:
        if along_x:
            ab(min(x0, x1), max(x0, x1), y, y + h, cz - 0.05, cz + 0.05, "none", 29.5, "rail", vis=False)
        else:
            ab(cx - 0.05, cx + 0.05, y, y + h, min(z0, z1), max(z0, z1), "none", 29.5, "rail", vis=False)


def steps_z(zone, x0, x1, za, ya, zb, yb, n, mat="grating", solid_to=None, thick=0.22, temp=30.0):
    """A straight stair along z from (za, floor ya) to (zb, floor yb), n treads, rise (yb-ya)/(n+1)."""
    items = _steps.setdefault((zone, mat), [])
    lo_z, hi_z = (za, zb) if ya < yb else (zb, za)
    ylo, yhi = min(ya, yb), max(ya, yb)
    for k in range(n):
        top = ylo + (yhi - ylo) * (k + 1) / (n + 1)
        z_a = lo_z + (hi_z - lo_z) * k / n
        z_b = lo_z + (hi_z - lo_z) * (k + 1) / n
        bot = solid_to if solid_to is not None else top - thick
        items.append([(x0 + x1) / 2, (top + bot) / 2, (z_a + z_b) / 2, abs(x1 - x0), top - bot, abs(z_b - z_a)])


def steps_x(zone, z0, z1, xa, ya, xb, yb, n, mat="grating", solid_to=None, thick=0.22, temp=30.0):
    items = _steps.setdefault((zone, mat), [])
    lo_x, hi_x = (xa, xb) if ya < yb else (xb, xa)
    ylo, yhi = min(ya, yb), max(ya, yb)
    for k in range(n):
        top = ylo + (yhi - ylo) * (k + 1) / (n + 1)
        x_a = lo_x + (hi_x - lo_x) * k / n
        x_b = lo_x + (hi_x - lo_x) * (k + 1) / n
        bot = solid_to if solid_to is not None else top - thick
        items.append([(x_a + x_b) / 2, (top + bot) / 2, (z0 + z1) / 2, abs(x_b - x_a), top - bot, abs(z1 - z0)])


def room(zs, zn, x0, x1, y0, h, mat, temp, t=0.4, ds=(), dn=(), dw=(), de=(), skip=()):
    """Four walls around the inside rectangle x0..x1 x zn..zs (zs south > zn north), from y0 up h. Doors (centre, w, h[, sill])."""
    if "s" not in skip:
        wall("x", zs + t / 2, x0 - t, x1 + t, y0, h, t, list(ds), mat, temp)
    if "n" not in skip:
        wall("x", zn - t / 2, x0 - t, x1 + t, y0, h, t, list(dn), mat, temp)
    if "w" not in skip:
        wall("z", x0 - t / 2, zn, zs, y0, h, t, list(dw), mat, temp)
    if "e" not in skip:
        wall("z", x1 + t / 2, zn, zs, y0, h, t, list(de), mat, temp)


def sign(key, zone, p, yaw, w=1.6, style="plate"):
    ent({"type": "sign", "key": key, "pos": r3(p), "yaw": R(yaw, 4), "w": w, "style": style}, zone)


def device(did, kind, zone, layer, p, yaw, at=None, extra=None):
    """An inert device for later steps: a real object with a look prompt (anchor dev_<id>)."""
    d = {"id": did, "kind": kind, "zone": zone, "layer": layer, "pos": r3(p), "yaw": R(yaw, 4)}
    if extra:
        d.update(extra)
    DEVICES.append(d)
    ent({"type": "device", "id": did, "kind": kind, "pos": r3(p), "yaw": R(yaw, 4)}, zone)
    a = at if at else (p[0], p[1] + 1.2, p[2])
    anchor("dev_" + did, a)


def ladder(lid, zone_bot, zone_top, x, z, yaw, y0, y1, top_out, bot_out, opener="", crouch_top=False, crouch_bot=False, cage=False):
    LADDERS.append({"id": lid, "x": R(x), "z": R(z), "yaw": R(yaw, 4), "y0": R(y0), "y1": R(y1), "top_out": r3(top_out), "bot_out": r3(bot_out),
                    "opener": opener, "crouch_top": crouch_top, "crouch_bot": crouch_bot, "zones": [zone_bot, zone_top], "cage": cage})


def opener(oid, kind, zone, p, size, hinge, locks_exit=False, extra=None):
    d = {"id": oid, "kind": kind, "zone": zone, "pos": r3(p), "size": size, "hinge": hinge, "locks_exit": locks_exit}
    if extra:
        d.update(extra)
    OPENERS.append(d)


def zbox(zid, x0, x1, y0, y1, z0, z1, mood):
    V2ZONES.append({"id": zid, "min": r3((min(x0, x1), y0, min(z0, z1))), "max": r3((max(x0, x1), y1, max(z0, z1))), "mood": mood})


def floor(zid, x0, x1, z0, z1, y, opens=()):
    FLOORS.append({"zone": zid, "rect": [R(min(x0, x1)), R(max(x0, x1)), R(min(z0, z1)), R(max(z0, z1))], "y": R(y),
                   "open": [[R(min(o[0], o[1])), R(max(o[0], o[1])), R(min(o[2], o[3])), R(max(o[2], o[3]))] for o in opens]})


def crates(zone, x, z, y, nx, nz, s=1.1, stack=2, seed=0, solid=True):
    rnd = random.Random(seed)
    for i in range(nx):
        for j in range(nz):
            hgt = 1 + rnd.randrange(stack)
            for k in range(hgt):
                P("crate", zone, (x + i * (s + 0.05), y + s * (k + 0.5), z + j * (s + 0.05)), (s, s, s), (0, rnd.uniform(-0.08, 0.08), 0))
            P("pallet", zone, (x + i * (s + 0.05), y + 0.07, z + j * (s + 0.05)), (s + 0.1, 0.14, s + 0.1))
    if solid:
        ab(x - s / 2, x + (nx - 1) * (s + 0.05) + s / 2, y, y + s * stack, z - s / 2, z + (nz - 1) * (s + 0.05) + s / 2, "none", 29.5, "solid", vis=False)


def lockers(zone, x0, z, y, n, yaw=0.0, along="x"):
    for k in range(n):
        p = (x0 + k * 0.52, y + 0.95, z) if along == "x" else (x0, y + 0.95, z + k * 0.52)
        P("locker", zone, p, (0.5, 1.9, 0.5), (0, yaw, 0))
    if along == "x":
        ab(x0 - 0.26, x0 + (n - 1) * 0.52 + 0.26, y, y + 1.9, z - 0.25, z + 0.25, "none", 29.5, "wall", vis=False)
    else:
        ab(x0 - 0.25, x0 + 0.25, y, y + 1.9, z - 0.26, z + (n - 1) * 0.52 + 0.26, "none", 29.5, "wall", vis=False)


def jboxes(zone, pts, wall_axis="x"):
    for (x, y, z) in pts:
        P("jbox", zone, (x, y, z), (0.42, 0.55, 0.2) if wall_axis == "x" else (0.2, 0.55, 0.42))
        P("gauge", zone, (x, y + 0.42, z), (0.14, 0.03, 0.14), (math.pi / 2, 0, 0) if wall_axis == "x" else (0, 0, math.pi / 2))


import random

# ============================================================== layer -1 : the intake, the pump house
# the landing ledge west of the slipway and steps down into the channel mouth
CHX0, CHX1 = -15.4, -10.8                  # channel inside (north of the breakwater)
ab(-12.0, -9.0, -1.6, GY, -194.0, -200.0, "concrete_wet", 29.5, "floor", eid="intake_ledge")
steps_x("intake", -196.6, -199.8, -12.0, GY, -15.6, CH_F, 6, mat="concrete_wet", solid_to=CH_F - 0.6)
rail("intake", -9.2, -196.45, -15.6, -196.45, GY - 0.4, h=1.0)
ab(-16.2, CHX1, CH_F - 0.6, CH_F, -196.4, -243.0, "concrete_old", 30, "floor", eid="intake_bed")
for x0, x1 in ((CHX0 - 0.4, CHX0), (CHX1, CHX1 + 0.4)):
    ab(x0, x1, BY, GY, -206.0, -254.0, "concrete_old", 30, "wall")
anchor("intake_mid", (-13.1, -0.2, -224.0))
anchor("intake_rack", (-15.3, -0.4, -201.2))
anchor("intake_gate", (-11.4, 0.2, -214.0))
# trash rack in the breakwater opening: bars, two rusted through (a gap 1.2 m high under the cross beam)
RACK_Z = -201.4
GAP = (-15.85, -14.75)
x = -16.0 + 0.06
while x < -12.0:
    if not (GAP[0] < x < GAP[1]):
        P("bar", "intake", (x, (CH_F + 3.6) / 2, RACK_Z), (0.05, 3.6 - CH_F, 0.1))
    x += 0.13
for xb in (GAP[0] + 0.25, GAP[1] - 0.3):            # the two rusted stubs, hanging from the beam
    P("bar", "intake", (xb, CH_F + 1.2 + 1.1, RACK_Z), (0.05, 2.2, 0.1), (0.05, 0, 0.08))
P("bar", "intake", ((GAP[0] + GAP[1]) / 2, CH_F + 1.25, RACK_Z), (GAP[1] - GAP[0], 0.12, 0.14))
for yb in (CH_F + 2.4, 2.2):
    P("bar", "intake", (-14.0, yb, RACK_Z - 0.08), (4.0, 0.1, 0.08))
ab(-16.0, GAP[0], CH_F, 3.6, RACK_Z - 0.06, RACK_Z + 0.06, "none", 29.5, "wall", vis=False)
ab(GAP[1], -12.0, CH_F, 3.6, RACK_Z - 0.06, RACK_Z + 0.06, "none", 29.5, "wall", vis=False)
ab(GAP[0], GAP[1], CH_F + 1.2, 3.6, RACK_Z - 0.06, RACK_Z + 0.06, "none", 29.5, "wall", vis=False)
sign("v2.signs.intake", "intake", (-11.6, 2.4, -199.9), 0.0, 2.0, "warn")
# water: held at the low-tide level, flowing north
WATER.append({"id": "intake", "zone": "intake", "x0": -16.0, "x1": CHX1, "z0": -243.0, "z1": -194.0, "y": R(WATER_Y), "floor": R(CH_F), "temp": 30.0, "flow": [0, -0.4]})
SEA_CUTS.append([-16.3, -9.0, -243.5, -194.0])
# the intake gate near z -214: frame, raised leaf, handwheel on the east bank
GZ = -214.0
for xg in (CHX0 + 0.1, CHX1 - 0.1):
    ab(xg - 0.12, xg + 0.12, CH_F, 3.4, GZ - 0.2, GZ + 0.2, "metal_rust", 28, "wall", zone=None)
ab(CHX0, CHX1, 1.3, 3.2, GZ - 0.08, GZ + 0.08, "metal_rust", 28)
ab(CHX0 - 0.2, CHX1 + 0.6, 3.4, 3.65, GZ - 0.3, GZ + 0.3, "metal_dark", 28)
device("gate_intake", "gate", "intake", -1, (-10.2, GY, GZ), -math.pi / 2, at=(-10.95, 0.9, GZ - 0.8))
for z in (-226.0, -240.0):
    light("intake", (CHX1 - 0.35, 0.1, z), "#9fc4d6", 0.9, 8, lamp="lamp_cold")
for z in (-204.5, -214.5):
    light("intake", (CHX0 + 0.35, 0.1, z), "#ffb468", 0.8, 6.5, lamp="lamp_amber")
pipe("intake", (CHX1 - 0.3, -0.05, -207.0), (CHX1 - 0.3, -0.05, -242.0), 0.22, "pipe", 30, hang_to=GY)
for z in range(-208, -242, -6):
    P("bar", "intake", (CHX0 + 0.05, (CH_F + GY) / 2, z), (0.06, GY - CH_F, 0.06))     # rungs posts
    P("chain", "intake", (CHX1 - 0.08, -0.2, z + 2.5), (0.04, 1.5, 0.04))
# channel end: two steps up to a landing above the water, then the stair down to the pump house door
ab(CHX0, CHX1, CH_F, CH_F + 0.32, -243.0, -243.6, "concrete_old", 30, "floor")
ab(CHX0, CHX1, CH_F, CH_F + 0.66, -243.6, -244.2, "concrete_old", 30, "floor")
LAND_Y = CH_F + 1.0
ab(CHX0, CHX1, BY, LAND_Y, -244.2, -246.6, "concrete_old", 30, "floor")
steps_z("pump_house", CHX0, CHX1, -246.6, LAND_Y, -250.2, BY, 11, mat="concrete_old", solid_to=BY - 0.2)
ab(CHX0, CHX1, BY - 0.4, BY, -250.2, -254.0, "concrete_old", 30, "floor")
rail("intake", CHX0 + 0.1, -244.25, CHX0 + 0.1, -246.5, LAND_Y)
# the screen house over the channel's north end (the yard slab is open here)
for (x0, x1) in ((CHX0 - 0.4, CHX0 - 0.2), (CHX1 + 0.2, CHX1 + 0.4)):
    ab(x0, x1, GY, GY + 3.4, -236.2, -254.0, "plant_wall", 30, "wall")
ab(CHX0 - 0.4, CHX1 + 0.4, GY, GY + 3.4, -253.8, -254.2, "plant_wall", 30, "wall")
ab(CHX0 - 0.5, CHX1 + 0.5, GY + 3.4, GY + 3.6, -236.0, -254.4, "plant_wall", 30, "wall")
for z in range(-238, -253, -3):
    P("louvre", "med", (CHX1 + 0.42, GY + 2.3, z), (0.04, 1.2, 2.2))
sign("v2.signs.pump_house", "med", (CHX1 + 0.45, GY + 1.6, -248.0), math.pi / 2, 2.0)
zbox("intake", -16.5, -10.3, -4.0, 0.25, -194.0, -246.7, "intake")
floor("intake", -16.0, CHX1, -200.5, -242.5, CH_F)
SEA_CUTS.append([-27.5, -10.0, -270.5, -243.5])

# ---- pump house (v7, the safe room)
PH = (-27.0, -11.0, -254.0, -270.0)       # x0 x1 zs zn
ab(PH[0], PH[1], BY - 0.4, BY, PH[2], PH[3], "concrete_old", 29, "floor", eid="pump_floor")
room(PH[2], PH[3], PH[0], PH[1], BY, BC - BY, "concrete_old", 29, ds=[((CHX0 + CHX1) / 2, 1.8, 2.5)])
anchor("pump_cabinet", (-26.2, BY + 1.5, -262.5))
anchor("mark_pump", (-15.0, BY + 1.7, -269.7))
anchor("pump_safe", (-19.0, BY, -258.0))
ab(-26.9, -26.3, BY, BY + 2.0, -261.6, -263.4, "cabinet_v7", 29, "wall")             # the old control cabinet
P("screen_v7", "pump_house", (-26.27, BY + 1.45, -262.5), (0.02, 0.36, 0.6))
P("lamp_amber", "pump_house", (-26.27, BY + 1.85, -261.9), (0.02, 0.05, 0.05))
P("chair_fold", "pump_house", (-25.4, BY + 0.45, -260.6), (0.45, 0.9, 0.45), (0, 0.6, 0))
# the pump: volute on a plinth, motor above, suction pipe from the channel side
ab(-21.0, -17.0, BY, BY + 0.35, -261.0, -265.0, "concrete_old", 29, "solid")
P("pump", "pump_house", (-19.0, BY + 1.15, -263.0), (1.5, 1.6, 1.5))
P("motor", "pump_house", (-19.0, BY + 2.4, -263.0), (0.9, 1.0, 0.9))
ab(-19.9, -18.1, BY + 0.35, BY + 2.9, -262.1, -263.9, "none", 29, "solid", vis=False)
pipe("pump_house", (-19.0, BY + 1.0, -263.0), (-13.0, BY + 1.0, -263.0), 0.3, "pipe_dark", 30)
pipe("pump_house", (-13.0, BY + 1.0, -263.0), (-13.0, BC - 0.1, -263.0), 0.3, "pipe_dark", 30)
pipe("pump_house", (-26.6, BC - 0.35, -255.0), (-26.6, BC - 0.35, -269.5), 0.08, "cable", 29)
jboxes("pump_house", [(-22.0, BY + 1.6, -269.75), (-24.0, BY + 1.6, -269.75)])
lockers("pump_house", -14.0, -267.0, BY, 3, 0.0, along="z")
device("printer_pump", "printer_dead", "pump_house", -1, (-22.5, BY, -255.0), math.pi)
light("pump_house", (-20.0, BC - 0.3, -261.0), "#ffd9a0", 1.1, 10, lamp="lamp_warm")
ab(-26.9, -25.9, BY, BY + 0.9, -266.0, -268.6, "wood", 29, "solid")              # a workbench, a calendar, a reel of cable
P("toolbox", "pump_house", (-26.4, BY + 1.05, -267.2), (0.5, 0.25, 0.3))
P("poster", "pump_house", (-26.97, BY + 1.8, -264.8), (0.02, 0.6, 0.45))
P("reel", "pump_house", (-23.0, BY + 0.45, -268.6), (0.9, 0.9, 0.5), (math.pi / 2, 0, 0))
for z in (-256.0, -259.0, -266.0):
    pipe("pump_house", (-11.6, BY + 2.6, z), (-26.6, BY + 2.6, z), 0.1, "pipe_dark", 29, hang_to=BC)
device_wheels = [(-13.0, BY + 1.6, -262.0), (-13.0, BY + 1.6, -264.0)]
for q in device_wheels:
    P("wheel", "pump_house", (q[0] + 0.35, q[1], q[2]), (0.5, 0.06, 0.5), (0, 0, math.pi / 2))
P("puddle", "pump_house", (-16.0, BY + 0.005, -258.0), (3.0, 0.01, 2.0))
ladder("pump", "pump_house", "med", -24.0, -258.25, math.pi, BY, GY, (-24.0, GY + 0.05, -259.6), (-24.0, BY + 0.05, -259.2), cage=True)
for (xa, za, xb, zb) in ((-24.65, -257.5, -23.35, -257.5), (-24.7, -257.5, -24.7, -258.8), (-23.3, -257.5, -23.3, -258.8)):
    rail("med", xa, za, xb, zb, GY)
zbox("pump_house", PH[0], PH[1], -4.0, 0.25, PH[2], PH[3], "pump")
zbox("pump_house", CHX0, CHX1, -4.0, 0.25, -246.7, -254.0, "pump")
floor("pump_house", PH[0] + 0.3, PH[1] - 0.3, PH[2] - 0.3, PH[3] + 0.3, BY)

# ============================================================== tunnel (and the pod platform under the LNG station)
TA = (41.0, 56.0, -270.4, -294.0)        # platform room: x0 x1 zs zn
ab(TA[0], TA[1], BY - 0.4, BY, TA[2], TA[3], "concrete_old", 30, "floor", eid="pod_platform")
room(TA[2], TA[3], TA[0], TA[1], BY, BC - BY, "concrete_old", 30, dn=[(46.0, 4.0, 2.6)])
steps_z("tunnel", 41.2, 43.8, -270.4, GY, -284.0, BY, 13, mat="concrete_old", solid_to=BY - 0.2)
rail("tunnel", 43.95, -272.0, 43.95, -283.8, -1.4, h=1.0)
for (xa, za, xb, zb) in ((40.9, -270.5, 40.9, -284.0), (44.1, -270.5, 44.1, -284.0), (40.9, -284.1, 44.1, -284.1)):
    rail("med", xa, za, xb, zb, GY)
LNG_ST = (52.3, 53.7, -276.6, -290.3)
steps_z("lng", LNG_ST[0], LNG_ST[1], -276.6, GY, -290.3, BY, 13, mat="concrete_old", solid_to=BY - 0.2)
for (xa, za, xb, zb) in ((52.1, -276.6, 52.1, -290.3), (55.6, -276.6, 55.6, -290.3), (52.1, -290.4, 55.6, -290.4), (53.8, -276.5, 55.6, -276.5),
                         (53.8, -277.6, 53.8, -290.3)):
    rail("lng", xa, za, xb, zb, GY)
# the pod rail comes down a trench beside the stair, runs along the platform and turns north into the tunnel
POD_X = 47.3
for dx in (-0.4, 0.4):
    P("railbar", "lng", (54.6 + dx, (GY + BY) / 2 - 0.1, -283.4), (0.08, 0.1, 14.8), (math.atan2(4.2, 13.7), 0, 0))
    P("railbar", "tunnel", ((54.6 + POD_X) / 2 + 0.2, BY + 0.06, -291.2 + dx), (54.6 - POD_X, 0.1, 0.08))
    P("railbar", "tunnel", (POD_X + dx, BY + 0.06, -361.0), (0.08, 0.1, 140.0))
ab(53.9, 55.4, BY, BY + 0.15, -276.6, -290.3, "metal_dark", 30)
for z in range(-292, -430, -2):
    P("sleeper", "tunnel", (POD_X, BY + 0.03, z), (1.3, 0.06, 0.2))
ab(POD_X - 0.9, POD_X + 0.9, BY, BY + 0.9, -288.5, -293.5, "concrete_old", 30, "floor")       # pod platform edge
P("stripe", "tunnel", (POD_X - 0.95, BY + 0.905, -291.0), (0.1, 0.01, 5.0))
sign("v2.signs.tunnel", "tunnel", (46.0, BY + 2.4, -293.7), 0.0, 2.2)
light("tunnel", (48.0, BC - 0.3, -282.0), "#e8f0ff", 1.2, 12, lamp="lamp_cold")
light("tunnel", (44.0, BC - 0.3, -276.0), "#e8f0ff", 0.8, 9, lamp="lamp_cold")
crates("tunnel", 50.0, -272.2, BY, 3, 1, seed=3)
device("printer_tunnel", "printer", "tunnel", -1, (41.6, BY, -287.0), -math.pi / 2)
# the parked pod (static for now); a laser curtain frame at the platform mouth
ab(POD_X - 0.65, POD_X + 0.65, BY + 0.2, BY + 1.45, -298.0, -301.4, "pod", 31, "wall")
P("pod_band", "tunnel", (POD_X, BY + 1.0, -299.7), (1.32, 0.08, 3.42))
# tunnel proper
TU = (44.0, 48.0, -294.0, -430.0)
ab(TU[0], TU[1], BY - 0.4, BY, TU[2], TU[3], "concrete_old", 30, "floor", eid="tunnel_floor")
ab(TU[0] - 0.4, TU[1] + 0.4, TUN_C, TUN_C + 0.4, TU[2] - 0.2, TU[3], "concrete_old", 30, "wall")
X_PIT, X_PLEN, X_HALL = -312.25, -366.2, -420.25
room(TU[2], TU[3], TU[0], TU[1], BY, TUN_C - BY, "concrete_old", 30, skip=("s",), dw=[(X_PIT, 2.5, 2.6), (X_PLEN, 2.4, 2.6), (X_HALL, 2.5, 2.6)])
for z in range(-300, -430, -18):
    light("tunnel", (44.25, TUN_C - 0.2, z), "#ffb468", 1.1, 7.5, lamp="lamp_amber")
pipe("tunnel", (47.75, -1.5, -294.5), (47.75, -1.5, -429.5), 0.2, "pipe_hot", 48, hang_to=TUN_C)
pipe("tunnel", (47.75, -1.9, -294.5), (47.75, -1.9, -429.5), 0.17, "pipe_cold", 18)
for z in range(-296, -430, -4):
    P("drip", "tunnel", (47.75, -2.12, z + 1.0), (0.03, 0.05, 0.03))
for zc in (X_PIT, X_HALL):          # branches across the ceiling into the cross passages
    pipe("tunnel", (47.75, -1.25, zc), (36.0, -1.25, zc), 0.14, "pipe_hot", 46)
pipe("tunnel", (47.75, -1.3, X_PLEN + 0.4), (40.8, -1.3, X_PLEN + 0.4), 0.12, "pipe_cold", 18)
pipe("tunnel", (40.8, -1.3, X_PLEN + 0.4), (40.8, -0.75, X_PLEN + 0.4), 0.12, "pipe_cold", 18)
for z in range(-296, -430, -3):
    P("tray", "tunnel", (44.25, -1.25, z), (0.3, 0.06, 2.9))
for z in range(-300, -430, -12):
    P("cable", "tunnel", (44.2, -1.32, z), (0.05, 0.05, 11.5))
for z in (-330.0, -384.0, -400.0):
    jboxes("tunnel", [(44.15, -2.0, z)], "z")
for z in range(-340, -430, -30):
    P("stripe", "tunnel", (45.4, BY + 0.005, z), (0.1, 0.01, 8.0))
device("valve_tunnel_1", "valve", "tunnel", -1, (47.6, -2.3, -335.0), -math.pi / 2, at=(47.4, -2.3, -335.0))
device("valve_tunnel_2", "valve", "tunnel", -1, (47.6, -2.3, -402.0), -math.pi / 2, at=(47.4, -2.3, -402.0))
anchor("tunnel_south", (46.0, BY + 1.6, -300.0))
anchor("tunnel_rail", (46.4, BY + 1.0, -296.5))
zbox("tunnel", TA[0], TA[1], -4.0, 0.25, TA[2], TA[3], "tunnel")
zbox("tunnel", TU[0] - 0.5, TU[1], -4.0, -0.95, TU[2], TU[3], "tunnel")
zbox("tunnel", 40.6, 44.0, -4.0, 0.25, -365.0, -367.4, "tunnel")
floor("tunnel", TA[0] + 3.1, TA[1] - 0.3, -284.4, TA[3] + 0.2, BY, opens=[(52.0, 55.8, -284.0, -290.6), (POD_X - 0.9, POD_X + 0.9, -288.5, -293.5)])
floor("tunnel", TU[0] + 0.2, TU[1] - 0.2, TU[2], TU[3] + 0.2, BY)
SEA_CUTS.append([40.5, 56.5, -430.5, -270.0])
# cross passages
for zc, w in ((X_PIT, 2.5), (X_HALL, 2.5)):
    ab(36.0, 44.0, BY - 0.4, BY, zc + w / 2, zc - w / 2, "concrete_old", 30, "floor")
    ab(35.6, 43.6, TUN_C, TUN_C + 0.4, zc + w / 2 + 0.2, zc - w / 2 - 0.2, "concrete_old", 30, "wall")
    for zw in (zc + w / 2 + 0.1, zc - w / 2 - 0.1):
        ab(36.0, 43.6, BY, TUN_C, zw - 0.1, zw + 0.1, "concrete_old", 30, "wall")
    light("tunnel", (40.0, TUN_C - 0.2, zc), "#ffb070", 0.6, 6, lamp="lamp_sodium")
    zbox("tunnel", 36.0, 44.0, -4.0, -0.95, zc + w / 2, zc - w / 2, "tunnel")
    floor("tunnel", 36.3, 43.8, zc + w / 2 - 0.2, zc - w / 2 + 0.2, BY)
# the plenum alcove: a short ladder up to the crawl door
ab(40.6, 44.0, BY - 0.4, BY, -365.0, -367.4, "concrete_old", 30, "floor")
for zw in (-364.9, -367.5):
    ab(40.6, 44.0, BY, BC, zw - 0.1, zw + 0.1, "concrete_old", 30, "wall")
wall("z", 40.2, -367.6, -364.8, BY, GY - 0.1 - BY, 0.8, [(X_PLEN, 1.0, GY - 0.1 - PLEN_F, PLEN_F)], "concrete_old", 30)
ladder("plenum", "tunnel", "plenum", 40.95, X_PLEN, math.pi / 2, BY, PLEN_F, (39.2, PLEN_F + 0.05, X_PLEN), (41.6, BY + 0.05, X_PLEN), crouch_top=True)
SEA_CUTS.append([36.0, 44.5, -313.8, -310.8])
SEA_CUTS.append([36.0, 44.5, -421.8, -418.8])

# ============================================================== condenser pit (under the turbine hall)
CP = (-16.0, 36.0, -296.0, -330.0)
ab(CP[0], CP[1], BY - 0.4, BY, CP[2], CP[3], "concrete_old", 34, "floor", eid="pit_floor")
room(CP[2], CP[3], CP[0], CP[1], BY, BC - BY, "concrete_old", 34, de=[(X_PIT, 2.5, 2.6)])
for (xf0, xf1) in ((-1.5, 5.5), (20.5, 27.5)):
    ab(xf0, xf1, BY, BC - 0.5, -301.0, -319.0, "concrete_old", 36, "wall")         # turbine foundation blocks
    for zz in (-303.0, -309.0, -315.0):
        P("plinth", "condenser_pit", ((xf0 + xf1) / 2, BC - 0.35, zz), (xf1 - xf0 + 0.4, 0.3, 0.8))
P("condenser", "condenser_pit", (14.0, -1.9, -326.0), (24.0, 2.4, 2.4), (0, 0, math.pi / 2))
ab(2.0, 26.0, BY, -0.7, -324.8, -327.2, "none", 36, "wall", vis=False)
for x in range(4, 26, 5):
    P("saddle", "condenser_pit", (x, BY + 0.4, -326.0), (0.4, 0.8, 2.6))
for z in range(-298, -330, -4):
    pipe("condenser_pit", (-15.5, -0.2, z), (35.5, -0.2, z), 0.12, "pipe", 40, flanges=6.0) if z % 8 == 2 else None
pipe("condenser_pit", (34.0, -0.5, -297.0), (34.0, -0.5, -329.0), 0.25, "pipe_hot", 46, hang_to=BC)
pipe("condenser_pit", (32.8, -0.5, -297.0), (32.8, -0.5, -329.0), 0.25, "pipe_cold", 30, hang_to=BC)
for x in range(-14, 34, 3):
    P("drip", "condenser_pit", (x + 0.5, -0.4, -298.0 - (x * 7) % 30), (0.03, 0.06, 0.03))
for k, (x, z) in enumerate([(-10, -300), (12, -308), (16, -320), (30, -304), (-8, -326), (10, -298)]):
    P("puddle", "condenser_pit", (x, BY + 0.006, z), (3.0 + k % 2, 0.01, 2.2))
WATER.append({"id": "pit", "zone": "condenser_pit", "x0": CP[0], "x1": CP[1], "z0": CP[3], "z1": CP[2], "y": R(BY + 0.06), "floor": R(BY), "temp": 36.0, "flow": [0, 0]})
jboxes("condenser_pit", [(35.8, BY + 1.5, -300.0), (35.8, BY + 1.5, -322.0)], "z")
for (x, z) in ((-8.0, -300.0), (14.0, -312.0), (30.0, -326.0)):
    light("condenser_pit", (x, BC - 0.3, z), "#ffa055", 1.2, 9)
for (x, z) in ((-12.0, -320.0), (8.0, -298.5), (30.0, -312.0), (-4.0, -307.0)):
    light("condenser_pit", (x, BC - 0.3, z), "#ffb468", 0.9, 7, lamp="lamp_amber")
sign("v2.signs.condenser_pit", "condenser_pit", (35.75, BY + 2.4, -309.5), -math.pi / 2, 2.0, "warn")
anchor("pit_mid", (10.0, BY + 1.6, -322.0))
anchor("pit_hatch", (PIT_HATCH[0], GY - 0.4, PIT_HATCH[1]))
ladder("pit", "condenser_pit", "turbine", PIT_HATCH[0], PIT_HATCH[1] + 0.3, 0.0, BY, GY, (PIT_HATCH[0], GY + 0.05, PIT_HATCH[1] + 1.25),
       (PIT_HATCH[0], BY + 0.05, PIT_HATCH[1] + 0.9), opener="hatch_pit")
opener("hatch_pit", "hatch", "turbine", (PIT_HATCH[0], GY, PIT_HATCH[1]), [1.1, 1.1], "n")
zbox("condenser_pit", CP[0], CP[1], -4.0, 0.25, CP[2], CP[3], "pit")
floor("condenser_pit", CP[0] + 0.3, CP[1] - 0.3, CP[2] - 0.3, CP[3] + 0.3, BY, opens=[(-1.6, 5.6, -300.9, -319.1), (20.4, 27.6, -300.9, -319.1), (1.9, 26.1, -324.7, -327.3)])
SEA_CUTS.append([-16.5, 36.5, -330.5, -295.5])

# ============================================================== plenum (under the compute hall's raised floor)
PL = (-20.0, 39.8, -337.0, -377.6)
ab(PL[0], PL[1], PLEN_F - 0.3, PLEN_F, PL[2], PL[3], "concrete_old", 20, "floor", eid="plenum_floor")
room(PL[2], PL[3], PL[0], PL[1], PLEN_F, GY - 0.1 - PLEN_F, "concrete_old", 19, t=0.3, skip=("e",))
wall("z", 40.2, PL[3], -367.6, PLEN_F, GY - 0.1 - PLEN_F, 0.8, [], "concrete_old", 19)
wall("z", 40.2, -364.8, PL[2], PLEN_F, GY - 0.1 - PLEN_F, 0.8, [], "concrete_old", 19)
CRAWL_LINES = [(-366.2, None), (-345.5, None)]
for i in range(int((PL[1] - PL[0]) / 1.8)):
    for j in range(int((PL[2] - PL[3]) / 1.8)):
        x, z = PL[0] + 0.9 + i * 1.8, PL[3] + 0.9 + j * 1.8
        if abs(z - X_PLEN) < 1.0 or abs(z + 345.5) < 1.0 or abs(z + 365.5) < 1.0 or any(abs(x - t[0]) < 1.2 for t in TILES):
            continue
        P("pedestal", "plenum", (x, (PLEN_F + GY - 0.1) / 2, z), (0.07, GY - 0.1 - PLEN_F, 0.07))
for row in range(6):
    zr = C_Z0 - 7.0 - row * 5.0
    for (x0, x1) in ((C_X0 + 2.0, DOOR_X - 2.2), (DOOR_X + 2.2, C_X1 - 3.0)):
        P("glow_blue", "plenum", ((x0 + x1) / 2, GY - 0.11, zr + 0.6), (x1 - x0, 0.01, 0.02))
        P("glow_blue", "plenum", ((x0 + x1) / 2, GY - 0.11, zr - 0.6), (x1 - x0, 0.01, 0.02))
        P("tray", "plenum", ((x0 + x1) / 2, PLEN_F + 0.06, zr), (x1 - x0, 0.08, 0.35))
for (x, z) in TILES:
    for dz in (-0.48, 0.48):
        P("glow_blue", "plenum", (x, GY - 0.11, z + dz), (0.95, 0.01, 0.025))
pipe("plenum", (PL[0] + 1.0, PLEN_F + 0.3, -340.0), (38.0, PLEN_F + 0.3, -340.0), 0.15, "pipe_cold", 18)
pipe("plenum", (PL[0] + 1.0, PLEN_F + 0.3, -374.5), (38.0, PLEN_F + 0.3, -374.5), 0.15, "pipe_cold", 18)
for (x, z) in ((0.0, -350.0), (24.0, -358.0), (-12.0, -370.0), (34.0, -342.0)):
    light("plenum", (x, GY - 0.25, z), "#5f8fff", 0.55, 7, lamp="glow_blue", head=False)
sign("v2.signs.plenum", "plenum", (39.35, PLEN_F + 0.75, -362.6), -math.pi / 2, 1.6)
anchor("plenum_mid", (30.0, PLEN_F + 0.8, -366.2))
for k, (x, z) in enumerate(TILES):
    tid = "tile_%d" % (k + 1)
    opener(tid, "tile", "compute", (x, GY, z), [0.9, 0.9], "s")
    ladder(tid, "plenum", "compute", x, z, 0.0, PLEN_F, GY, (x, GY + 0.05, z + 1.0), (x, PLEN_F + 0.05, z), opener=tid, crouch_bot=True)
zbox("plenum", PL[0], PL[1] + 0.5, -0.8, 0.45, PL[2], PL[3], "plenum")
floor("plenum", PL[0] + 0.3, PL[1] - 0.3, PL[2] - 0.3, PL[3] + 0.3, PLEN_F)
SEA_CUTS.append([-20.5, 40.6, -378.0, -336.5])

# ============================================================== hall pit (under the choir risers)
HP = (-16.0, 36.0, -404.0, -446.0)
ab(HP[0], HP[1], BY - 0.4, BY, HP[2], HP[3], "concrete_old", 27, "floor", eid="hall_pit_floor")
room(HP[2], HP[3], HP[0], HP[1], BY, BC - BY, "concrete_old", 27, de=[(X_HALL, 2.5, 2.6)])
# the tiers' undersides stepping down overhead: one band per tier along its U
for tier in range(8):
    inset = 8.0 + tier * 2.3
    yb = BC - 0.15 - (7 - tier) * 0.09
    x0, x1 = max(HP[0], DOOR_X - inset - 2.3), min(HP[1], DOOR_X + inset + 2.3)
    zn = max(HP[3], POD[1] - inset - 2.3)
    for (bx0, bx1, bz0, bz1) in ((x0, x0 + 2.3, POD[1] + 12.0, zn), (x1 - 2.3, x1, POD[1] + 12.0, zn), (x0, x1, zn + 2.3, zn)):
        P("tier", "hall_pit", ((bx0 + bx1) / 2, yb, (bz0 + bz1) / 2), (abs(bx1 - bx0), 0.3, abs(bz1 - bz0)))
# cooling branches: rows of pipes, a small gauge on every branch
gauges = 0
for z in [HP[3] + 2.0 + 1.6 * k for k in range(25)]:
    if abs(z - POD_HATCH[1]) < 1.2 or abs(z - X_HALL) < 1.5:
        continue
    pipe("hall_pit", (HP[0] + 0.5, -0.45, z), (HP[1] - 0.5, -0.45, z), 0.06, "pipe_cold", 26, flanges=20.0)
    for x in [HP[0] + 1.0 + 0.9 * i for i in range(56)]:
        P("gauge_small", "hall_pit", (x, -0.62, z + 0.07), (0.07, 0.02, 0.07), (math.pi / 2, 0, 0))
        gauges += 1
pipe("hall_pit", (HP[0] + 0.5, -0.2, HP[2] - 1.0), (HP[0] + 0.5, -0.2, HP[3] + 1.0), 0.3, "pipe_cold", 22, hang_to=BC)
pipe("hall_pit", (HP[1] - 0.5, -0.2, HP[2] - 1.0), (HP[1] - 0.5, -0.2, HP[3] + 1.0), 0.3, "pipe_hot", 36, hang_to=BC)
for (x, z) in ((2.0, -410.0), (26.0, -436.0)):
    light("hall_pit", (x, -0.9, z), "#6d86c8", 0.6, 9, lamp="glow_blue")
for (x, z) in ((34.0, -420.0), (14.0, -416.0), (-10.0, -430.0), (20.0, -440.0), (0.0, -406.0)):
    light("hall_pit", (x, -0.7, z), "#ffb468", 0.8, 7, lamp="lamp_amber")
sign("v2.signs.hall_pit", "hall_pit", (35.75, BY + 2.4, -417.0), -math.pi / 2, 1.8)
anchor("hall_pit_mid", (24.0, BY + 1.6, -424.0))
anchor("podium_hatch", (POD_HATCH[0], GY - 0.6, POD_HATCH[1]))
ladder("podium", "hall_pit", "hall", POD_HATCH[0], POD_HATCH[1] - 0.3, math.pi, BY, GY, (POD_HATCH[0], GY + 0.05, POD_HATCH[1] + 1.3),
       (POD_HATCH[0], BY + 0.05, POD_HATCH[1] + 0.9), opener="hatch_podium")
opener("hatch_podium", "hatch_round", "hall", (POD_HATCH[0], GY, POD_HATCH[1]), [1.1, 1.1], "s", locks_exit=True)
zbox("hall_pit", HP[0], HP[1], -4.0, 0.25, HP[2], HP[3], "hall_pit")
floor("hall_pit", HP[0] + 0.3, HP[1] - 0.3, HP[2] - 0.3, HP[3] + 0.3, BY)
SEA_CUTS.append([-16.5, 36.5, -446.5, -403.5])

# ============================================================== ground: banks, strips (the plant stands on land now)
SEA_CUTS.append([-41.5, 69.0, -452.5, -206.0])
slab(-41.0, 7.9, -206.0, -236.0, GY, 0.6, [(CHX0 - 0.4, CHX1 + 0.4, -206.0, -236.0)], "concrete_wet", 29.5, eid="bank_south")
slab(-41.0, -28.0, -236.0, -290.5, GY, 0.6, [], "concrete_wet", 29.5, eid="bank_west")
slab(-41.0, -20.25, -290.5, -375.8, GY, 0.6, [], "concrete_wet", 29.5, eid="west_strip")
slab(-41.0, -36.25, -375.8, -452.0, GY, 0.6, [], "concrete_wet", 29.5)
for (x0, x1) in ((-36.25, -25.9), (-22.1, -20.25)):
    slab(x0, x1, -375.8, -379.75, GY, 0.6, [], "concrete_wet", 29.5)
for (z0, z1) in ((-334.25, -335.75), (-378.25, -379.75)):
    for (x0, x1) in ((-20.25, 8.3), (11.7, 40.25)):
        slab(x0, x1, z0, z1, GY, 0.4, [], "concrete_wet", 29.5)
slab(46.0, 60.0, -236.0, -290.5, GY, 0.4, [(52.0, 55.8, -276.4, -290.5)], "concrete_wet", 29.5, eid="lng_floor")
slab(40.25, 60.0, -290.5, -334.0, GY, 0.4, [], "floor_epoxy", 29.5, eid="east_strip_2")
slab(40.25, 60.0, -334.0, -379.75, GY, 0.4, [(40.0, 47.2, -347.8, -356.2)], "concrete_wet", 29.5, eid="east_strip_3")
slab(56.25, 60.0, -379.75, -452.0, GY, 0.4, [(56.25, 60.25, -443.3, -446.7)], "concrete_wet", 29.5, eid="east_strip_4")
slab(60.0, 68.5, -236.0, -452.0, GY, 0.6, [], "asphalt", 29.0, eid="road_floor")

# ============================================================== apron (east part of the breakwater) and the way up from the landing
AP = (12.1, 69.0, -206.0, -236.0)
ab(AP[0], AP[1], -1.0, GY, AP[2], AP[3], "concrete_wet", 29.5, "floor", eid="apron_floor")
steps_z("apron", 4.2, 5.8, -190.6, GY, -200.0, WALL_H, 15, mat="concrete_old", solid_to=GY - 0.4)
rail("shore", 5.9, -190.6, 5.9, -199.9, GY + 0.2, h=1.0)
steps_z("apron", 14.2, 15.8, -206.0, WALL_H, -215.6, GY, 15, mat="concrete_old", solid_to=GY - 0.1)
rail("apron", 14.1, -206.2, 14.1, -215.4, GY + 0.2, h=1.0)
for x in range(-10, 70, 3):              # the crown: a worn walkway with bollards
    if 7 < x < 13:
        continue
    P("bollard", "shore", (x + 0.5, WALL_H + 0.25, -205.6), (0.35, 0.5, 0.35))
P("stripe", "shore", (8.0, WALL_H + 0.005, -202.9), (24.0, 0.01, 0.1))
# gantry crane over the container rows
for xg in (32.0, 58.0):
    for zg in (-207.5, -234.5):
        ab(xg - 0.35, xg + 0.35, GY, GY + 12.0, zg - 0.35, zg + 0.35, "gantry", 29, "wall")
    P("girder", "apron", (xg, GY + 12.3, -221.0), (0.8, 0.9, 28.0))
    P("girder", "apron", (xg, GY + 1.0, -221.0), (0.5, 0.4, 27.0))
for zg in (-210.0, -232.0):
    P("girder", "apron", (45.0, GY + 13.1, zg), (27.0, 1.1, 0.9))
P("trolley", "apron", (44.0, GY + 12.2, -221.0), (2.6, 1.6, 23.0))
P("hook", "apron", (44.0, GY + 7.5, -221.0), (0.6, 0.8, 0.4))
P("cable", "apron", (44.0, GY + 9.8, -221.0), (0.04, 4.0, 0.04))
CONT = [(-213.0, [(36.0, 1), (49.0, 2), (62.0, 1)]), (-220.5, [(38.0, 2), (52.5, 1)]), (-228.0, [(35.0, 1), (48.0, 1), (61.0, 2)])]
CONT_COLS = ["#3d5a6c", "#6b4a2e", "#4f5a3a", "#6c6c66", "#2f4a5e", "#5e3a32"]
ci = 0
for (zc, row) in CONT:
    for (xc, levels) in row:
        for lv in range(levels):
            P("container", "apron", (xc, GY + 1.3 + lv * 2.6, zc), (12.2, 2.6, 2.44), (0, 0, 0), c=CONT_COLS[ci % len(CONT_COLS)])
            ci += 1
        ab(xc - 6.1, xc + 6.1, GY, GY + 2.6 * levels, zc - 1.22, zc + 1.22, "none", 29, "solid", vis=False)
        ent({"type": "label", "key": "v2x.container_label", "pos": r3((xc + 6.12, GY + 1.6, zc)), "yaw": math.pi / 2, "size": 48}, "apron")
anchor("apron_mid", (44.0, GY + 1.6, -224.5))
for (x, z) in ((24.0, -210.0), (44.0, -217.0), (66.0, -231.0)):
    ent({"type": "cyl", "pos": [x, GY, z], "r": 0.1, "h": 9.0, "mat": "metal_dark", "temp_c": 29}, "apron")
    light("apron", (x, GY + 8.8, z), "#ff8a2a", 2.0, 22)
crates("apron", 25.0, -209.0, GY, 3, 2, seed=5)
crates("apron", 66.0, -209.5, GY, 2, 2, seed=6)
for x in range(16, 68, 6):
    P("bollard", "apron", (x, GY + 0.3, -206.6), (0.4, 0.6, 0.4))
P("stripe", "apron", (40.0, GY + 0.005, -236.0 + 1.2), (50.0, 0.01, 0.12))
zbox("apron", AP[0], AP[1], -1.0, 16.0, AP[2], AP[3], "apron")
zbox("apron", 4.0, 6.0, 0.0, 6.0, -190.4, -200.0, "shore")
floor("apron", AP[0] + 0.3, AP[1] - 0.3, AP[2] - 0.3, AP[3] + 0.3, GY, opens=[])

# ============================================================== visitor centre
VC = (14.0, 28.0, -225.0, -235.5)
VDOOR = 21.0
room(VC[2], VC[3], VC[0], VC[1], GY, 3.4, "white_wall", 25, t=0.3, ds=[(VDOOR, 1.6, 2.5)], dn=[(VDOOR, 1.6, 2.5)])
ab(VC[0] - 0.3, VC[1] + 0.3, GY + 3.4, GY + 3.65, VC[2] + 0.3, VC[3] - 0.3, "white_wall", 25, "wall")
ab(VC[0], VC[1], GY, GY + 0.02, VC[2], VC[3], "floor_white", 25)
for x in (16.0, 26.0):
    P("window", "visitor", (x, GY + 1.8, VC[2] + 0.17), (3.0, 1.3, 0.04))
for z in range(-227, -235, -1):
    P("chair", "visitor", (14.6, GY + 0.45, z), (0.48, 0.9, 0.48), (0, -math.pi / 2, 0))
ab(14.2, 15.0, GY, GY + 0.9, -226.6, -234.6, "none", 25, "solid", vis=False)
P("dispenser", "visitor", (27.4, GY + 0.65, -226.0), (0.35, 1.3, 0.35), solid="wall")
P("poster", "visitor", (27.83, GY + 1.7, -231.0), (0.02, 1.2, 1.8))
P("ceiling_panel", "visitor", (21.0, GY + 3.37, -228.5), (2.5, 0.04, 0.6))
P("ceiling_panel", "visitor", (21.0, GY + 3.37, -232.5), (2.5, 0.04, 0.6))
light("visitor", (21.0, GY + 3.1, -230.0), "#e6f0ff", 1.6, 12, head=False, lamp="lamp_cold")
sign("v2.signs.visitor", "apron", (VDOOR, GY + 2.85, VC[2] + 0.18), 0.0, 2.6)
device("terminal_visitor", "terminal", "visitor", 0, (27.5, GY, -233.6), -math.pi / 2)
device("printer_visitor", "printer", "visitor", 0, (VDOOR + 1.4, GY, VC[2] - 0.5), math.pi)
# the sand-table: a 1:200 model generated from this layout (south of and including the turbine hall)
MODEL_C = (17.6, GY + 0.95, -230.3)       # table top centre
MS = 1.0 / 200.0
MODEL_O = (10.0, -300.0)                   # world point at the table centre (x, z)
mparts = []
def mbox(pid, x0, x1, z0, z1, h, kind="box", btn=None):
    mparts.append({"id": pid, "c": [R((x0 + x1) / 2 * 1.0), R((z0 + z1) / 2)], "s": [R(abs(x1 - x0)), R(abs(z1 - z0))], "h": R(h), "kind": kind, "btn": btn})
mbox("breakwater", -60.0, 75.0, -200.0, -206.0, WALL_H + 1.0)
mbox("gallery", GAL_X0, GAL_X1, -206.0, -236.0, 4.0, btn="m_outfall")
mbox("intake", CHX0, CHX1, -200.0, -254.0, 1.0, btn="m_intake")
mbox("yard", Y_X0, Y_X1, -236.0, -290.0, 0.3)
for t in towers:
    mparts.append({"id": "tower", "c": [t[0], t[2]], "r": 2.4, "h": 15.0, "kind": "cyl", "btn": "m_med"})
mbox("apron", AP[0], AP[1], -206.0, -236.0, 0.3)
mbox("visitor", VC[0], VC[1], VC[2], VC[3], 3.4, btn="m_visitor")
mbox("lng_a", 48.3, 52.1, -262.0, -274.0, 4.0, btn="m_lng")
mbox("lng_b", 54.9, 58.7, -262.0, -274.0, 4.0, btn="m_lng")
mbox("turbine", T_X0, T_X1, T_Z0, T_Z1, T_H, btn="m_turbine")
mparts.append({"id": "stack", "c": [STACK[0], STACK[1]], "r": 3.6, "h": 72.0, "kind": "cyl", "btn": "m_stack"})
mbox("north_a", C_X0, C_X1, C_Z0, C_Z1, 0.6, kind="blank")
mbox("north_b", H_X0, H_X1, H_Z0, H_Z1, 0.6, kind="blank")
MODEL = {"pos": r3(MODEL_C), "scale": MS, "origin": [MODEL_O[0], MODEL_O[1]], "parts": mparts, "table": [1.3, 1.65]}
ent({"type": "model", "pos": r3(MODEL_C)}, "visitor")
ab(MODEL_C[0] - 0.7, MODEL_C[0] + 0.7, GY, MODEL_C[1], MODEL_C[2] - 0.9, MODEL_C[2] + 0.9, "none", 25, "solid", vis=False)
BTN_IDS = ["m_intake", "m_med", "m_lng", "m_turbine", "m_outfall", "m_stack", "m_visitor"]
for k, b in enumerate(BTN_IDS):
    anchor("model_" + b, (MODEL_C[0] - 0.54 + k * 0.18, MODEL_C[1] - 0.05, MODEL_C[2] + 0.98))
# a reception desk with the visitor register, brochure racks, posters, a bench, plants, a pad where the guide charges
ab(23.4, 27.4, GY, GY + 1.0, -233.6, -234.6, "cabinet", 25, "solid")
P("desk_top", "visitor", (25.4, GY + 1.03, -234.1), (4.1, 0.05, 1.1))
P("screen_small", "visitor", (24.6, GY + 1.3, -234.0), (0.5, 0.32, 0.03), (-0.3, 0, 0))
P("book", "visitor", (26.1, GY + 1.07, -233.9), (0.4, 0.04, 0.3), (0, 0.2, 0))
for x in (15.2, 27.2):
    P("rack_brochure", "visitor", (x, GY + 0.8, -225.6), (0.5, 1.6, 0.25), solid="solid")
for (x, z, yaw) in ((14.17, -229.0, math.pi / 2), (14.17, -233.0, math.pi / 2), (19.0, -235.32, 0.0), (23.0, -225.18, math.pi)):
    P("poster_frame", "visitor", (x, GY + 1.75, z), (1.3, 0.9, 0.03), (0, yaw, 0))
    P("poster", "visitor", (x + (0.02 if yaw == math.pi / 2 else 0.0), GY + 1.75, z + (0.02 if yaw == 0.0 else (-0.02 if yaw == math.pi else 0.0))), (1.2, 0.8, 0.02), (0, yaw, 0))
for (x, z) in ((14.8, -234.8), (27.3, -228.4), (19.8, -225.6)):
    P("pot", "visitor", (x, GY + 0.25, z), (0.45, 0.5, 0.45))
    P("leaf", "visitor", (x, GY + 0.85, z), (0.7, 0.8, 0.7))
for k in range(4):
    P("chair", "visitor", (22.8 + k * 0.55, GY + 0.45, -228.0), (0.48, 0.9, 0.48), (0, math.pi, 0))
ab(22.5, 24.8, GY, GY + 0.9, -227.7, -228.3, "none", 25, "solid", vis=False)
P("stripe", "visitor", (25.0, GY + 0.025, -230.5), (1.2, 0.01, 1.2))
P("stand_sign", "visitor", (VDOOR - 1.4, GY + 0.6, -226.0), (0.5, 1.2, 0.05))
anchor("visitor_mid", (24.0, GY + 1.6, -229.0))
anchor("visitor_model_north", (MODEL_C[0] + (10.0 - MODEL_O[0]) * MS, MODEL_C[1] + 0.05, MODEL_C[2] + (-400.0 - MODEL_O[1]) * MS))
zbox("visitor", VC[0], VC[1], -1.0, 4.0, VC[2], VC[3], "visitor")
floor("visitor", VC[0] + 0.3, VC[1] - 0.3, VC[2] - 0.3, VC[3] + 0.3, GY)

# ============================================================== LNG ("desalination chemical") station
for (xt, tid) in ((50.2, "a"), (56.8, "b")):
    ent({"type": "cyl_h", "pos": [xt, GY + 2.5, -268.0], "r": 1.9, "len": 12.0, "axis": "z", "mat": "tank_white", "temp_c": 14}, "lng")
    for zs in (-263.5, -268.0, -272.5):
        ab(xt - 1.5, xt + 1.5, GY, GY + 0.9, zs - 0.3, zs + 0.3, "concrete_old", 28, "solid")
    ab(xt - 1.9, xt + 1.9, GY, GY + 4.4, -262.0, -274.0, "none", 14, "wall", vis=False)
    for zz in (-261.7, -274.3):
        P("frost", "lng", (xt, GY + 2.5, zz), (1.2, 1.2, 0.25), (math.pi / 2, 0, 0))
        P("frost", "lng", (xt + 0.6, GY + 3.6, zz - (0.3 if zz < -270 else -0.3)), (0.25, 0.9, 0.25))
        P("wheel", "lng", (xt + 0.6, GY + 4.1, zz - (0.3 if zz < -270 else -0.3)), (0.4, 0.06, 0.4))
    pipe("lng", (xt, GY + 4.5, -274.3), (xt, GY + 4.5, -277.5), 0.12, "frost", -40)
pipe("lng", (50.2, GY + 4.5, -277.5), (56.8, GY + 4.5, -277.5), 0.12, "frost", -40)
pipe("lng", (53.5, GY + 4.5, -277.5), (53.5, GY + 0.3, -277.5), 0.12, "frost", -40)
P("gate_leaf", "lng", (46.9, GY + 1.0, -278.2), (0.06, 1.9, 2.0), (0, -0.4, 0))
P("gate_leaf", "lng", (46.9, GY + 1.0, -271.8), (0.06, 1.9, 2.0), (0, 0.4, 0))
ab(46.2, 46.4, GY, GY + 2.6, -277.0, -277.3, "metal_dark", 29, "wall")
ab(46.2, 46.4, GY, GY + 2.6, -272.7, -273.0, "metal_dark", 29, "wall")
sign("v2.signs.lng", "lng", (47.0, GY + 2.2, -279.3), -math.pi / 2, 2.6)
ab(47.02, 47.12, GY, GY + 2.05, -280.6, -278.0, "concrete_old", 28, "wall")       # the station's name board
anchor("mark_lng", (47.0, GY + 1.25, -279.3))
anchor("lng_mid", (53.5, GY + 1.6, -265.0))
for (x, z) in ((49.0, -258.0), (58.5, -282.0)):
    ent({"type": "cyl", "pos": [x, GY, z], "r": 0.1, "h": 8.0, "mat": "metal_dark", "temp_c": 29}, "lng")
    light("lng", (x, GY + 7.8, z), "#dfeaff", 1.8, 18, lamp="lamp_cold")
crates("lng", 58.0, -240.0, GY, 2, 3, seed=9)
device("printer_lng", "printer", "lng", 0, (47.6, GY, -280.5), -math.pi / 2)
device("valve_yard", "valve", "med", 0, (44.0, GY + 0.9, -266.0), math.pi / 2, at=(44.4, GY + 0.9, -266.0))
pipe("med", (44.0, GY + 0.9, -258.0), (44.0, GY + 0.9, -268.0), 0.15, "pipe_hot", 46, flanges=2.5)
zbox("lng", 46.4, 60.0, -1.0, 16.0, -236.0, -290.5, "lng")
floor("lng", 46.6, 59.7, -236.3, -290.2, GY, opens=[(52.0, 55.8, -276.4, -290.5)])

# ============================================================== road and the main gate
RD = (60.0, 68.5)
for (z0, z1) in ((-236.0, -296.0), (-304.0, -452.0)):
    ab(68.6, 68.8, GY, GY + 2.6, z0, z1, "fence", 29, "rail")
for z in range(-240, -452, -8):
    P("stripe", "road", (64.25, GY + 0.005, z), (0.15, 0.01, 4.0))
ab(68.5, 90.0, -1.0, GY, -296.0, -304.0, "asphalt", 29, "floor")
ab(69.2, 71.4, GY, GY + 2.6, -305.0, -307.6, "booth", 27, "wall")
P("window", "road", (70.3, GY + 1.6, -304.98), (1.6, 0.9, 0.04))
P("barrier_post", "road", (69.0, GY + 0.6, -296.4), (0.3, 1.2, 0.3))
P("barrier_arm", "road", (69.0, GY + 3.2, -296.4), (0.12, 4.2, 0.12))
ent({"type": "cyl", "pos": [68.9, GY, -308.5], "r": 0.08, "h": 5.0, "mat": "metal_dark", "temp_c": 29}, "road")
P("camera", "road", (68.6, GY + 5.0, -308.5), (0.5, 0.25, 0.25), (0, 0.6, 0))
P("lamp_amber", "road", (68.35, GY + 5.0, -308.3), (0.04, 0.04, 0.04))
sign("v2.signs.gate", "road", (69.6, GY + 3.4, -304.9), 0.0, 3.4)
sign("v2.signs.road", "road", (60.2, GY + 2.0, -240.0), math.pi / 2, 2.4)
anchor("gate_mid", (66.0, GY + 1.6, -300.0))
for z in range(-245, -452, -32):
    ent({"type": "cyl", "pos": [68.3, GY, z], "r": 0.09, "h": 8.5, "mat": "metal_dark", "temp_c": 29}, "road")
    light("road", (67.8, GY + 8.4, z), "#ff8a2a", 1.6, 18)
P("door_closed", "road", (60.12, GY + 1.2, EXR[1]), (0.06, 2.4, 1.8))     # the hall's far exit, closed from outside (step C)
P("cart", "road", (64.8, GY + 0.7, -362.0), (1.6, 1.4, 2.8), solid="solid")
P("cart", "road", (61.6, GY + 0.7, -258.0), (1.6, 1.4, 2.8), solid="solid")
for z in range(-250, -450, -25):
    P("bump", "road", (64.25, GY + 0.04, z), (8.0, 0.08, 0.5))
for (x, z) in ((60.6, -296.5), (60.6, -303.5), (67.8, -296.5), (67.8, -303.5)):
    P("cone", "road", (x, GY + 0.35, z), (0.35, 0.7, 0.35))
crates("road", 55.0, -300.0, GY, 2, 3, seed=41)
crates("road", 57.0, -400.0, GY, 2, 2, seed=42)
zbox("road", RD[0], RD[1] + 22.0, -1.0, 16.0, -236.0, -452.0, "road")
zbox("road", 46.4, 60.0, -1.0, 16.0, -334.0, -452.0, "road")
zbox("road", 52.25, 60.0, -1.0, 16.0, -290.5, -334.0, "road")
floor("road", RD[0] + 0.2, RD[1] - 0.2, -236.3, -451.7, GY)

# ============================================================== switchgear annex (east of the turbine hall)
SW = (40.25, 52.0, -300.0, -322.0)
room(SW[2], SW[3], SW[0], SW[1], GY, 5.0, "plant_wall", 30, t=0.3, skip=("w",), de=[(-311.0, 1.4, 2.4)])
ab(SW[0], SW[1] + 0.3, GY + 5.0, GY + 5.3, SW[2] + 0.3, SW[3] - 0.3, "plant_wall", 30, "wall")
SECTIONS = [(43.2, 1), (46.4, 2), (49.6, 3)]
for (xr, sec) in SECTIONS:
    ab(xr - 0.4, xr + 0.4, GY, GY + 2.3, -303.0, -319.0, "cabinet", 31, "wall")
    for z in [-303.5 - 1.0 * i for i in range(16)]:
        for side in (-1, 1):
            P("cab_door", "switchgear", (xr + side * 0.405, GY + 1.15, z), (0.01, 2.0, 0.9))
            P("lamp_green", "switchgear", (xr + side * 0.41, GY + 1.95, z + 0.25), (0.01, 0.04, 0.04))
    ent({"type": "label", "key": "v2x.switchgear_sections.%d" % (sec - 1), "pos": r3((xr, GY + 2.55, -302.95)), "yaw": 0.0, "size": 40}, "switchgear")
    pipe("switchgear", (xr, GY + 3.2, -303.0), (xr, GY + 3.2, -319.0), 0.05, "cable", 31, flanges=99)
    P("tray", "switchgear", (xr, GY + 3.1, -311.0), (0.5, 0.08, 16.0))
for k, sec in enumerate(["yard", "turbine", "compute", "hall"]):
    device("breaker_light_" + sec, "breaker", "switchgear", 0, (45.95, GY + 1.3, -305.0 - k * 2.5), -math.pi / 2, at=(45.6, GY + 1.3, -305.0 - k * 2.5))
device("breaker_door", "breaker", "switchgear", 0, (45.95, GY + 1.3, -315.0), -math.pi / 2, at=(45.6, GY + 1.3, -315.0))
device("tie_1_2", "tie", "switchgear", 0, (45.2, GY, -300.35), math.pi, at=(45.2, GY + 1.3, -300.8))
device("breaker_rack", "breaker_locked", "switchgear", 0, (49.15, GY + 1.3, -311.0), -math.pi / 2, at=(48.8, GY + 1.3, -311.0), extra={"locked": True})
sign("v2.signs.rack_breaker", "switchgear", (49.17, GY + 2.0, -311.0), -math.pi / 2, 1.5, "warn")
anchor("mark_cabinet", (49.6, GY + 1.2, -302.95))
anchor("switchgear_mid", (47.9, GY + 1.6, -308.0))
device("terminal_switchgear", "terminal", "switchgear", 0, (51.6, GY, -315.0), -math.pi / 2)
device("printer_switchgear", "printer", "switchgear", 0, (51.6, GY, -308.6), -math.pi / 2)
sign("v2.signs.switchgear", "road", (52.35, GY + 2.9, -311.0), math.pi / 2, 2.6, "warn")
sign("v2.signs.switchgear", "switchgear", (39.7, GY + 2.9, -301.5), -math.pi / 2, 2.6, "warn")
for z in (-305.0, -316.0):
    light("switchgear", (47.9, GY + 4.6, z), "#e6f2ff", 1.0, 10, lamp="lamp_cold")
anchor("mark_gen", (37.95, GY + 1.3, -308.6))
zbox("switchgear", SW[0], SW[1], -0.9, 5.5, SW[2], SW[3], "switchgear")
floor("switchgear", SW[0] + 0.3, SW[1] - 0.3, SW[2] - 0.3, SW[3] + 0.3, GY, opens=[(42.75, 50.05, -302.9, -319.1)])

# ============================================================== charging dock (west of the compute hall)
DK = (-34.0, -20.25, -346.0, -374.0)
room(DK[2], DK[3], DK[0], DK[1], GY, 4.2, "plant_wall", 28, t=0.3, skip=("e",), ds=[(-27.0, 2.6, 3.0)])
ab(DK[0] - 0.3, DK[1], GY + 4.2, GY + 4.5, DK[2] + 0.3, DK[3] - 0.3, "plant_wall", 28, "wall")
for k in range(5):
    x = -32.0 + k * 2.6
    P("charger", "dock", (x, GY + 0.8, -373.5), (0.6, 1.6, 0.3))
    P("lamp_amber", "dock", (x, GY + 1.4, -373.33), (0.12, 0.04, 0.02))
    P("stripe", "dock", (x - 1.1, GY + 0.005, -371.5), (0.08, 0.01, 4.0))
    ent({"type": "label", "key": "v2x.bay_numbers.%d" % k, "pos": r3((x, GY + 0.01, -370.0)), "yaw": 0.0, "size": 120, "flat": True}, "dock")
ab(DK[0], DK[1] - 0.2, GY, GY + 1.6, -373.2, -373.8, "none", 28, "wall", vis=False)
# (the two cleaners docked here are robots now: scripts/bots.gd, roster in systems.json)
device("terminal_dock", "terminal", "dock", 0, (-33.6, GY, -356.0), math.pi / 2)
device("printer_dock", "printer", "dock", 0, (-25.0, GY, -346.6), math.pi)
lockers("dock", -33.6, -350.0, GY, 6, math.pi / 2, along="z")
crates("dock", -23.0, -349.0, GY, 2, 2, seed=11)
jboxes("dock", [(-21.0, GY + 1.6, -373.7), (-24.0, GY + 1.6, -373.7)])
pipe("dock", (DK[0] + 0.3, GY + 3.8, -347.0), (DK[0] + 0.3, GY + 3.8, -373.5), 0.08, "cable", 28)
P("robot_door", "dock", (C_X0 - 0.28, GY + 0.6, -360.0), (0.04, 1.25, 1.25))
P("stripe", "dock", (C_X0 - 0.9, GY + 0.005, -360.0), (1.2, 0.01, 1.1))
sign("v2.signs.dock", "dock", (-27.0, GY + 3.5, DK[2] + 0.18), 0.0, 2.2)
for z in (-352.0, -366.0):
    light("dock", (-27.0, GY + 3.9, z), "#ffc070", 0.9, 10)
anchor("dock_mid", (-27.0, GY + 1.6, -362.0))
zbox("dock", DK[0], DK[1], -0.9, 4.5, DK[2], DK[3], "dock")
zbox("med", -41.0, -20.25, -0.9, 16.0, -284.0, -346.0, "plant")
zbox("med", -41.0, -28.3, -0.9, 16.0, -206.0, -284.0, "plant")
zbox("med", -28.3, 7.9, -0.9, 16.0, -206.0, -236.0, "plant")
floor("dock", DK[0] + 0.3, DK[1] - 0.3, DK[2] - 0.3, DK[3] + 0.3, GY, opens=[(-34.0, -20.4, -373.2, -374.0)])
floor("med", -40.7, -20.6, -291.0, -345.5, GY, opens=[(STACK[0] - 3.0, STACK[0] + 3.0, STACK[1] - 3.0, STACK[1] + 3.0), (-32.0, -20.0, -310.2, -313.8)])

# ============================================================== more devices on the ground floor
device("valve_turbine_1", "valve", "turbine", 0, (-6.0, GY + 1.2, -296.5), 0.0, at=(-6.0, GY + 1.2, -296.0))
device("valve_turbine_2", "valve", "turbine", 0, (31.0, GY + 1.2, -328.6), math.pi, at=(31.0, GY + 1.2, -328.1))
pipe("turbine", (-12.0, GY + 1.2, -296.6), (2.0, GY + 1.2, -296.6), 0.14, "pipe_hot", 60, flanges=2.0)
pipe("turbine", (26.0, GY + 1.2, -328.7), (36.0, GY + 1.2, -328.7), 0.14, "pipe_hot", 60, flanges=2.0)
device("terminal_turbine", "terminal", "turbine", 0, (DOOR_X + 3.0, GY, T_Z1 + 4.2), 0.0)
device("gate_outfall", "gate", "gallery", 0, (GAL_X1 - 0.6, GY + 0.1, G_Z1 + 3.0), -math.pi / 2, at=(GAL_X1 - 0.9, GY + 1.0, G_Z1 + 3.0))
for (did, zone, p, yaw) in (("printer_gallery", "gallery", (GAL_X0 + 0.4, GY, G_Z1 + 1.5), math.pi / 2),
                            ("printer_yard", "med", (GAL_X0 - 1.2, GY, Y_Z0 - 2.0), 0.0),
                            ("printer_turbine", "turbine", (DOOR_X - 3.2, GY, T_Z0 - 0.8), math.pi),
                            ("printer_compute", "compute", (DOOR_X - 2.4, GY, C_Z0 - 0.8), math.pi),
                            ("printer_dockside", "dock", (-21.2, GY, -362.0), -math.pi / 2),
                            ("printer_hall_door", "hall", (DOOR_X - 3.0, GY, H_Z0 - 0.8), math.pi),
                            ("printer_hall_pit", "hall", (POD_HATCH[0] + 1.6, GY, POD_HATCH[1] + 1.2), math.pi),
                            ("printer_hall_loft", "hall_loft", (LOFT_DOOR_X - 1.2, LOFT_Y, H_Z0 - 1.1), math.pi)):
    device(did, "printer", zone, 1 if zone == "hall_loft" else 0, p, yaw)
for k, (zone, p, yaw) in enumerate((("intake", (-11.2, GY, -201.2), 0.0), ("pump_house", (-15.0, BY, -255.0), math.pi),
                                    ("med", (DOOR_X + 3.0, GY, T_Z0 + 1.2), 0.0), ("tunnel", (44.2, BY, -308.0), math.pi / 2),
                                    ("condenser_pit", (35.6, BY, -316.0), -math.pi / 2), ("tower_walk", (-19.6, TW_Y, -249.0), 0.0),
                                    ("turbine_roof", (24.0, TR_Y, -329.0), 0.0), ("compute_roof", (-12.6, CR_Y, -348.4), 0.0),
                                    ("plenum", (38.8, PLEN_F, -363.6), -math.pi / 2), ("hall_loft", (26.2, LOFT_Y, -383.0), math.pi / 2))):
    device("sign_slot_%d" % (k + 1), "sign_slot", zone, {"intake": -1, "pump_house": -1, "tunnel": -1, "condenser_pit": -1, "plenum": -1,
                                                          "tower_walk": 1, "turbine_roof": 1, "compute_roof": 1, "hall_loft": 1}.get(zone, 0), p, yaw)
anchor("mark_stack", (T_X0 + 0.45, GY + 0.95, -305.2))
anchor("mark_water", (36.0, GY + 0.9, Y_Z0 - 12.0 - 0.55))

# ============================================================== layer +1: tower walk, pipe bridge
TWS, TWN = -251.0, -269.0
TWX0, TWX1 = -21.0, 22.2
for (x0, x1, z0, z1) in ((TWX0, TWX1, TWS + 0.7, TWS - 0.7), (TWX0, TWX1, TWN + 0.7, TWN - 0.7),
                         (TWX0, TWX0 + 1.4, TWS - 0.7, TWN + 0.7), (TWX1 - 1.4, TWX1, TWS - 0.7, TWN + 0.7),
                         (-18.8, -17.2, -248.6, TWS + 0.7)):
    ab(x0, x1, TW_Y - 0.1, TW_Y, z0, z1, "grating_see", 30, "floor")
rail("tower_walk", TWX0, TWS + 0.75, -18.85, TWS + 0.75, TW_Y)
rail("tower_walk", -17.15, TWS + 0.75, TWX1, TWS + 0.75, TW_Y)
rail("tower_walk", -18.85, -248.6, -18.85, TWS + 0.75, TW_Y)
rail("tower_walk", -17.15, -248.6, -17.15, TWS + 0.75, TW_Y)
rail("tower_walk", -18.85, -248.55, -17.15, -248.55, TW_Y, solid=False)
rail("tower_walk", TWX0, TWN - 0.75, 0.25, TWN - 0.75, TW_Y)
rail("tower_walk", 1.75, TWN - 0.75, TWX1, TWN - 0.75, TW_Y)
rail("tower_walk", TWX0 - 0.05, TWS + 0.7, TWX0 - 0.05, TWN - 0.7, TW_Y)
rail("tower_walk", TWX1 + 0.05, TWS + 0.7, TWX1 + 0.05, TWN - 0.7, TW_Y)
rail("tower_walk", TWX0 + 1.45, TWS - 0.75, TWX1 - 1.45, TWS - 0.75, TW_Y)
rail("tower_walk", TWX0 + 1.45, TWN + 0.75, TWX1 - 1.45, TWN + 0.75, TW_Y)
rail("tower_walk", TWX0 + 1.45, TWS - 0.75, TWX0 + 1.45, TWN + 0.75, TW_Y)
rail("tower_walk", TWX1 - 1.45, TWS - 0.75, TWX1 - 1.45, TWN + 0.75, TW_Y)
for k in range(5):                               # a fan cowl on every tower top, under the deck
    for zt in (TWS, TWN):
        P("fan_ring", "tower_walk", (-18.0 + k * 9.5, TW_Y - 0.15, zt), (3.6, 0.1, 3.6))
for x in range(-20, 22, 8):
    P("lamp_amber", "tower_walk", (x, TW_Y + 1.15, TWS + 0.75), (0.08, 0.08, 0.08))
ladder("tower", "med", "tower_walk", -18.0, -247.95, 0.0, GY, TW_Y, (-18.0, TW_Y + 0.05, -249.5), (-18.0, GY + 0.05, -247.3), cage=True)
anchor("tower_walk_mid", (6.0, TW_Y + 1.5, TWS - 0.2))
sign("v2.signs.tower_walk", "tower_walk", (-18.0, TW_Y + 1.4, -248.52), 0.0, 1.6)
zbox("tower_walk", TWX0 - 0.5, TWX1 + 0.5, TW_Y - 2.0, TW_Y + 6.0, -248.0, TWN - 1.0, "roof")
floor("tower_walk", TWX0 + 0.1, TWX1 - 0.1, TWS + 0.6, TWS - 0.6, TW_Y)
floor("tower_walk", TWX0 + 0.1, TWX1 - 0.1, TWN + 0.6, TWN - 0.6, TW_Y)
# pipe bridge to the turbine roof edge
PB = (0.3, 1.7)
ab(PB[0], PB[1], TW_Y - 0.12, TW_Y, TWN - 0.7, -288.6, "grating_see", 30, "floor")
ab(PB[0], PB[1], TW_Y - 0.27, TW_Y - 0.15, -288.6, T_Z0 + 0.6, "grating_see", 30, "floor")
rail("pipe_bridge", PB[0] - 0.05, TWN - 0.75, PB[0] - 0.05, T_Z0 + 0.5, TW_Y)
rail("pipe_bridge", PB[1] + 0.05, TWN - 0.75, PB[1] + 0.05, T_Z0 + 0.5, TW_Y)
pipe("pipe_bridge", (2.35, TW_Y + 0.5, TWN - 1.0), (2.35, TW_Y + 0.5, T_Z0 - 4.0), 0.35, "pipe_insul", 150, flanges=4.0)
pipe("pipe_bridge", (2.35, TW_Y + 0.5, T_Z0 - 4.0), (2.35, TR_Y + 0.5, -310.0), 0.35, "pipe_insul", 150, flanges=4.0)
for z in (-273.0, -280.0, -287.0):
    ab(0.85, 1.15, GY, TW_Y - 0.12, z - 0.15, z + 0.15, "metal_dark", 30, "wall")
    P("brace", "pipe_bridge", (1.0, TW_Y - 1.0, z), (2.4, 0.12, 0.12))
anchor("pipe_bridge_mid", (1.0, TW_Y + 1.5, -279.0))
zbox("pipe_bridge", -0.5, 3.0, TW_Y - 2.0, TW_Y + 6.0, TWN - 1.0, T_Z0 + 0.5, "roof")
floor("pipe_bridge", PB[0] + 0.1, PB[1] - 0.1, TWN - 0.8, -288.5, TW_Y)

# ============================================================== turbine roof, louvre, stack platform
anchor("roof_louvre", (LOUVRE_HOLE[0], TR_Y + 0.6, LOUVRE_HOLE[1] + 0.3))
opener("louvre", "louvre", "turbine_roof", (LOUVRE_HOLE[0], TR_Y, LOUVRE_HOLE[1]), [1.2, 1.2], "s")
ladder("louvre", "turbine", "turbine_roof", LOUVRE_HOLE[0], LOUVRE_HOLE[1], 0.0, CW_Y, TR_Y, (LOUVRE_HOLE[0], TR_Y + 0.05, LOUVRE_HOLE[1] + 1.35),
       (LOUVRE_HOLE[0], CW_Y + 0.05, LOUVRE_HOLE[1] + 0.1), opener="louvre")
ab(-12.0, 32.0, TR_Y, TR_Y + 1.7, -310.2, -313.8, "plant_wall", 46, "wall")
for x in range(-11, 32, 2):
    for zf in (-310.22, -313.78):
        P("louvre", "turbine_roof", (x + 0.5, TR_Y + 0.95, zf), (1.8, 1.1, 0.04))
for (x, z) in ((-14.0, -296.0), (-6.0, -326.0), (20.0, -298.0), (38.5, -320.0), (8.0, -330.0)):
    P("vent", "turbine_roof", (x, TR_Y + 0.6, z), (1.6, 1.2, 1.6), solid="solid")
pipe("turbine_roof", (-19.5, TR_Y + 0.4, -305.0), (38.0, TR_Y + 0.4, -305.0), 0.12, "cable", 30, flanges=99)
for x in range(-19, 40, 4):
    P("tray", "turbine_roof", (x + 2.0, TR_Y + 0.25, -305.0), (3.9, 0.06, 0.35))
for x in range(-20, 41, 3):
    P("stripe", "turbine_roof", (x + 1.5, TR_Y + 0.005, T_Z1 - 0.2), (2.0, 0.01, 0.12))
    P("stripe", "turbine_roof", (x + 1.5, TR_Y + 0.005, T_Z0 + 0.2), (2.0, 0.01, 0.12))
anchor("turbine_roof_mid", (10.0, TR_Y + 1.6, -300.0))
zbox("turbine_roof", T_X0 - 0.5, T_X1 + 0.5, TR_Y - 0.6, TR_Y + 12.0, T_Z0 + 0.5, T_Z1 - 0.5, "roof")
floor("turbine_roof", T_X0 - 0.3, T_X1 + 0.3, T_Z0 + 0.3, T_Z1 - 0.3, TR_Y,
      opens=[(-12.1, 32.1, -310.1, -313.9), (LOUVRE_HOLE[0] - 0.7, LOUVRE_HOLE[0] + 0.7, LOUVRE_HOLE[1] - 0.7, LOUVRE_HOLE[1] + 0.7)])
# bridge west to the stack, caged ladder up to the sampling ring
SB_Z = -309.0
ab(-27.3, T_X0 - 0.5, TR_Y - 0.15, TR_Y, SB_Z + 0.7, SB_Z - 0.7, "grating_see", 30, "floor")
rail("stack_platform", -27.3, SB_Z + 0.75, T_X0 - 0.5, SB_Z + 0.75, TR_Y)
rail("stack_platform", -27.3, SB_Z - 0.75, T_X0 - 0.5, SB_Z - 0.75, TR_Y)
ladder("stack", "turbine_roof", "stack_platform", -27.85, SB_Z, math.pi / 2, TR_Y, STK_Y, (-27.6, STK_Y + 0.05, -310.6), (-27.0, TR_Y + 0.05, SB_Z), cage=True)
SC = STACK
RO, RI = 5.2, 3.3
for (x0, x1, z0, z1) in ((SC[0] - RO, SC[0] + RO, SC[1] - RI, SC[1] - RO), (SC[0] - RO, SC[0] + RO, SC[1] + RO, SC[1] + RI),
                         (SC[0] - RO, SC[0] - RI, SC[1] + RI, SC[1] - RI), (SC[0] + RI, SC[0] + RO, SB_Z - 0.6, SC[1] - RI)):
    ab(x0, x1, STK_Y - 0.12, STK_Y, z0, z1, "grating_see", 60, "floor")
for (xa, za, xb, zb) in ((SC[0] - RO, SC[1] - RO, SC[0] + RO, SC[1] - RO), (SC[0] - RO, SC[1] + RO, SC[0] + RO - 2.0, SC[1] + RO),
                         (SC[0] - RO, SC[1] - RO, SC[0] - RO, SC[1] + RO), (SC[0] + RO, SC[1] - RO, SC[0] + RO, SB_Z - 0.6)):
    rail("stack_platform", xa, za, xb, zb, STK_Y)
anchor("stack_port@top", (SC[0] + 3.3, STK_Y + 1.2, SC[1] - 1.5))
ent({"type": "sample_port", "pos": r3((SC[0] + 3.2, STK_Y + 1.2, SC[1] - 1.5)), "yaw": 0.0}, "stack_platform")
anchor("stack_platform_mid", (SC[0] + 2.0, STK_Y + 1.6, SC[1] - 4.3))
anchor("stack_platform_view", (SC[0], STK_Y + 1.5, SC[1] + 4.6))
sign("v2.signs.stack_platform", "stack_platform", (SC[0] + 3.35, STK_Y + 1.9, SC[1] - 2.5), math.pi / 2, 1.6, "warn")
zbox("stack_platform", SC[0] - 6.0, T_X0 - 0.5, TR_Y - 1.0, STK_Y + 6.0, SC[1] + 6.0, SC[1] - 6.0, "roof")
floor("stack_platform", -27.2, T_X0 - 0.6, SB_Z + 0.6, SB_Z - 0.6, TR_Y)
floor("stack_platform", SC[0] - RO + 0.1, SC[0] + RO - 0.1, SC[1] - RI - 0.1, SC[1] - RO + 0.1, STK_Y)

# ============================================================== compute roof
steps_z("compute_roof", 29.6, 31.2, T_Z1 - 0.5, TR_Y, -343.0, CR_Y, 27, mat="grating", thick=0.2)
for xr in (29.5, 31.3):
    ab(xr - 0.05, xr + 0.05, CR_Y, TR_Y + 1.0, T_Z1 - 0.5, -343.0, "none", 30, "rail", vis=False)
    for dy in (-0.2, 0.9):
        P("stringer", "compute_roof", (xr, (TR_Y + CR_Y) / 2 + dy, (T_Z1 - 0.5 - 343.0) / 2), (0.08, 0.3 if dy < 0 else 0.06, 11.2), (math.atan2(TR_Y - CR_Y, 343.0 + T_Z1 - 0.5), 0, 0))
COOL_X = (-4.0, 3.0, 10.0, 17.0)
COOL_Z = (-346.0, -356.0, -366.0)
for xc in COOL_X:
    for zc in COOL_Z:
        P("cooler", "compute_roof", (xc, CR_Y + 1.4, zc), (2.4, 1.6, 5.0))
        for dz in (-1.6, 0.0, 1.6):
            P("fan", "compute_roof", (xc, CR_Y + 2.22, zc + dz), (1.3, 0.05, 1.3))
        for (dx, dz) in ((-1.0, -2.2), (1.0, -2.2), (-1.0, 2.2), (1.0, 2.2)):
            P("leg", "compute_roof", (xc + dx, CR_Y + 0.3, zc + dz), (0.1, 0.6, 0.1))
        ab(xc - 1.2, xc + 1.2, CR_Y, CR_Y + 2.2, zc - 2.5, zc + 2.5, "none", 30, "wall", vis=False)
    pipe("compute_roof", (xc, CR_Y + 0.4, -342.5), (xc, CR_Y + 0.4, -369.5), 0.14, "pipe_hot", 34, flanges=4.0)
pipe("compute_roof", (-4.0, CR_Y + 0.4, -370.0), (24.0, CR_Y + 0.4, -370.0), 0.2, "pipe_hot", 34)
for k in range(3):
    device("pump_cool_%d" % (k + 1), "pump", "compute_roof", 1, (35.0, CR_Y, -347.0 - k * 5.0), 0.0, at=(34.0, CR_Y + 1.0, -347.0 - k * 5.0))
    ab(34.4, 35.6, CR_Y, CR_Y + 1.2, -347.6 - k * 5.0, -346.4 - k * 5.0, "none", 30, "solid", vis=False)
# the shaft: a hood over the roof hole, a short duct inside the hall, rungs all the way down
for (x0, x1, z0, z1) in ((SHAFT[0] - 0.8, SHAFT[0] + 0.8, SHAFT[1] - 0.72, SHAFT[1] - 0.9), (SHAFT[0] - 0.9, SHAFT[0] - 0.72, SHAFT[1] - 0.9, SHAFT[1] + 0.75),
                         (SHAFT[0] + 0.72, SHAFT[0] + 0.9, SHAFT[1] - 0.9, SHAFT[1] + 0.75)):
    ab(x0, x1, CR_Y, CR_Y + 1.6, z0, z1, "duct", 34, "wall")
    ab(x0, x1, GY + C_H - 1.8, GY + C_H, z0, z1, "duct", 34)
ab(SHAFT[0] - 0.9, SHAFT[0] + 0.9, CR_Y + 1.6, CR_Y + 1.75, SHAFT[1] - 0.9, SHAFT[1] + 0.75, "duct", 34, "wall")
ladder("shaft", "compute", "compute_roof", SHAFT[0], SHAFT[1] - 0.1, 0.0, GY, CR_Y, (SHAFT[0], CR_Y + 0.05, SHAFT[1] + 1.4), (SHAFT[0], GY + 0.05, SHAFT[1] + 0.3))
anchor("roof_shaft", (SHAFT[0], CR_Y + 1.0, SHAFT[1] + 0.2))
anchor("compute_roof_mid", (7.0, CR_Y + 1.6, -351.0))
sign("v2.signs.compute_roof", "compute_roof", (7.0, CR_Y + 1.6, -343.45), 0.0, 1.8)
zbox("compute_roof", C_X0 - 0.5, C_X1 + 0.5, CR_Y - 0.6, CR_Y + 8.0, C_Z0 - 0.5, C_Z1 + 0.5, "roof")
zbox("compute_roof", 29.4, 31.4, CR_Y + 0.5, TR_Y - 0.6, T_Z1 - 0.4, C_Z0 - 0.5, "roof")
floor("compute_roof", C_X0 - 0.3, C_X1 + 0.3, C_Z0 - 0.8, C_Z1 + 0.3, CR_Y,
      opens=[(xc - 1.3, xc + 1.3, zc - 2.6, zc + 2.6) for xc in COOL_X for zc in COOL_Z] +
            [(SHAFT[0] - 1.0, SHAFT[0] + 1.0, SHAFT[1] - 1.0, SHAFT[1] + 0.8), (29.4, 31.4, -336.5, -343.2), (33.8, 36.2, -345.8, -358.2), (26.6, 28.4, -360.5, -377.6)])

# ============================================================== hall loft (catwalk grid over the tiers) and the hall roof
steps_z("hall_loft", 26.8, 28.2, -361.0, CR_Y, -376.6, LOFT_Y, 17, mat="grating", thick=0.2)
ab(26.6, 28.4, LOFT_Y - 0.2, LOFT_Y, -376.6, H_Z0 + 0.25, "grating_see", 30, "floor")
for xr in (26.7, 28.3):
    ab(xr - 0.05, xr + 0.05, CR_Y, LOFT_Y + 1.0, -361.0, H_Z0 + 0.3, "none", 30, "rail", vis=False)
    for dy in (-0.2, 0.9):
        P("stringer", "hall_loft", (xr, (CR_Y + LOFT_Y) / 2 + dy, -368.8), (0.08, 0.3 if dy < 0 else 0.06, 16.3), (-math.atan2(LOFT_Y - CR_Y, 15.6), 0, 0))
LW = [(26.8, 28.2, H_Z0 - 0.25, -449.7), (-20.0, 26.8, -383.5, -384.9), (-8.7, -7.3, -384.9, -448.45),
      (2.6, 26.8, -448.45, -449.7), (-8.7, 1.4, -448.45, -449.7)]
for (x0, x1, z0, z1) in LW:
    ab(x0, x1, LOFT_Y - 0.1, LOFT_Y, z0, z1, "grating_see", 28, "floor")
LR = [(26.75, H_Z0 - 0.3, 26.75, -383.45), (26.75, -384.95, 26.75, -448.4), (28.25, H_Z0 - 0.3, 28.25, -449.75),
      (-20.0, -383.45, 26.75, -383.45), (-20.0, -384.95, -8.75, -384.95), (-7.25, -384.95, 26.75, -384.95), (-20.05, -383.45, -20.05, -384.95),
      (-8.75, -384.95, -8.75, -448.4), (-7.25, -384.95, -7.25, -448.4), (-7.25, -448.4, 26.75, -448.4), (-8.75, -449.75, 28.25, -449.75),
      (-8.75, -448.4, -8.75, -449.75)]
for (xa, za, xb, zb) in LR:
    rail("hall_loft", xa, za, xb, zb, LOFT_Y)
opener("door_loft", "door", "hall_loft", (LOFT_DOOR_X, LOFT_Y, H_Z0), [1.3, 2.3], "w", locks_exit=True)
ladder("screen", "hall", "hall_loft", 2.0, -449.1, 0.0, GY, LOFT_Y, (3.4, LOFT_Y + 0.05, -449.1), (2.0, GY + 0.05, -448.75))
ladder("hall_roof", "hall_loft", "hall_roof", HALL_ROOF_HOLE[0], HALL_ROOF_HOLE[1], 0.0, LOFT_Y, HR_Y, (HALL_ROOF_HOLE[0], HR_Y + 0.05, HALL_ROOF_HOLE[1] - 1.4),
       (HALL_ROOF_HOLE[0], LOFT_Y + 0.05, HALL_ROOF_HOLE[1] + 1.0), cage=True)
for (x, z) in ((27.5, -400.0), (-8.0, -420.0), (10.0, -449.0)):
    light("hall_loft", (x, LOFT_Y + 2.2, z), "#5a74c8", 0.35, 7, lamp="glow_blue", head=False)
for z in range(-390, -448, -9):
    P("tray", "hall_loft", (28.4, LOFT_Y - 0.25, z), (0.4, 0.06, 8.8))
    P("spot_fixture", "hall_loft", (26.6, LOFT_Y - 0.3, z + 3.0), (0.3, 0.4, 0.3))
anchor("loft_mid", (-2.0, LOFT_Y + 1.5, -384.2))
sign("v2.signs.hall_loft", "hall_loft", (LOFT_DOOR_X + 1.2, LOFT_Y + 1.6, H_Z0 - 0.3), math.pi, 1.6)
zbox("hall_loft", -21.0, 29.0, LOFT_Y - 1.0, LOFT_Y + 4.0, H_Z0 - 0.25, H_Z1 + 0.2, "hall")
zbox("hall_loft", 26.5, 28.5, CR_Y + 0.3, LOFT_Y + 4.0, -360.5, H_Z0 - 0.25, "roof")
for (x0, x1, z0, z1) in LW:
    floor("hall_loft", x0 + 0.1, x1 - 0.1, z0 - 0.1, z1 + 0.1, LOFT_Y)
for (x, z) in ((-30.0, -446.0), (50.0, -446.0), (10.0, -384.0), (-30.0, -384.0)):
    P("vent", "hall_roof", (x, HR_Y + 0.5, z), (1.4, 1.0, 1.4), solid="solid")
ent({"type": "cyl", "pos": [40.0, HR_Y, -400.0], "r": 0.06, "h": 6.0, "mat": "metal_dark", "temp_c": 29}, "hall_roof")
P("lamp_amber", "hall_roof", (40.0, HR_Y + 6.1, -400.0), (0.12, 0.12, 0.12))
for x in range(-36, 56, 4):
    P("stripe", "hall_roof", (x + 2.0, HR_Y + 0.005, H_Z1 + 0.3), (3.0, 0.01, 0.12))
anchor("hall_roof_mid", (10.0, HR_Y + 1.6, H_Z1 + 3.0))
zbox("hall_roof", H_X0 - 0.5, H_X1 + 0.5, HR_Y - 0.6, HR_Y + 12.0, H_Z0 + 0.5, H_Z1 - 0.5, "roof_dark")
floor("hall_roof", H_X0 - 0.3, H_X1 + 0.3, H_Z0 + 0.3, H_Z1 - 0.3, HR_Y, opens=[(HALL_ROOF_HOLE[0] - 0.7, HALL_ROOF_HOLE[0] + 0.7, HALL_ROOF_HOLE[1] - 0.7, HALL_ROOF_HOLE[1] + 0.7)])

# ============================================================== dressing for the existing ground rooms (pass 1)
for (x, z) in ((-24.0, -240.0), (40.0, -286.0), (-26.0, -286.0)):
    crates("med", x, z, GY, 2, 2, seed=int(abs(x + z)))
for x in range(-26, 44, 7):
    P("drain", "med", (x, GY + 0.003, -262.0), (5.0, 0.01, 0.3))
jboxes("med", [(-27.6, GY + 1.6, -246.0), (45.6, GY + 1.6, -250.0)], "z")
lockers("turbine", T_X0 + 1.0, -326.0, GY, 5, math.pi / 2, along="z")
crates("turbine", 33.0, -294.0, GY, 2, 2, seed=21)
for z in range(-296, -332, -6):
    P("drain", "turbine", (T_X0 + 3.5, GY + 0.003, z), (0.3, 0.01, 4.5))
jboxes("turbine", [(T_X1 - 0.3, GY + 1.6, -326.0), (T_X0 + 0.3, GY + 1.6, -296.0)], "z")
for z in range(-298, -332, -4):
    pipe("turbine", (T_X0 + 0.4, GY + 3.2, z), (T_X0 + 0.4, GY + 9.0, z), 0.08, "pipe", 40, flanges=99) if z % 8 == 2 else None
pipe("turbine", (T_X0 + 0.5, GY + 9.0, -296.0), (T_X0 + 0.5, GY + 9.0, -330.0), 0.2, "pipe_hot", 70, hang_to=GY + T_H)
pipe("turbine", (T_X1 - 0.5, GY + 8.0, -293.0), (T_X1 - 0.5, GY + 8.0, -331.0), 0.25, "pipe", 46, hang_to=GY + T_H)
crates("compute", C_X1 - 2.0, C_Z1 + 2.0, GY, 1, 2, seed=31)
pipe("compute", (C_X0 + 0.4, GY + 7.6, C_Z0 - 1.0), (C_X0 + 0.4, GY + 7.6, C_Z1 + 1.0), 0.2, "pipe_cold", 18, hang_to=GY + C_H)
pipe("compute", (C_X1 - 0.4, GY + 7.6, C_Z0 - 1.0), (C_X1 - 0.4, GY + 7.6, C_Z1 + 1.0), 0.2, "pipe_cold", 18, hang_to=GY + C_H)
for z in range(-340, -378, -5):
    P("tray", "compute", (DOOR_X, GY + 3.4, z), (36.0, 0.06, 0.4))

# ============================================================== zones (layers), moods, graph, routes
LAYER = {"seawall": 0, "reef": 0, "shore": 0, "apron": 0, "intake": -1, "pump_house": -1, "gallery": -1, "tunnel": -1, "visitor": 0,
         "med": 0, "lng": 0, "road": 0, "tower_walk": 1, "pipe_bridge": 1, "turbine": 0, "condenser_pit": -1, "switchgear": 0,
         "turbine_roof": 1, "stack_platform": 1, "dock": 0, "compute": 0, "plenum": -1, "compute_roof": 1, "room": 0, "hall": 0,
         "hall_pit": -1, "hall_loft": 1, "hall_roof": 1}
SPAWN = {"shore": ((0.0, GY, LZ - 3.0), 0.0), "apron": ((40.0, GY, -224.5), math.pi / 2), "intake": ((-13.1, CH_F, -212.0), 0.0),
         "pump_house": ((-19.0, BY, -258.0), 0.0), "gallery": ((GAL_X0 + 1.0, GY, -215.0), 0.0), "tunnel": ((46.0, BY, -306.0), 0.0),
         "visitor": ((21.0, GY, -227.0), 0.0), "med": ((GAL_X0 + 1.0, GY, Y_Z0 - 3.0), 0.0), "lng": ((53.5, GY, -258.0), 0.0),
         "road": ((64.0, GY, -298.0), 0.0), "tower_walk": ((-14.0, TW_Y, TWS), -math.pi / 2), "pipe_bridge": ((1.0, TW_Y, -272.0), 0.0),
         "turbine": ((DOOR_X, GY, T_Z0 - 1.5), 0.0), "condenser_pit": ((30.0, BY, -312.25), math.pi / 2), "switchgear": ((51.0, GY, -311.0), math.pi / 2),
         "turbine_roof": ((1.0, TR_Y, -292.0), 0.0), "stack_platform": ((-27.6, STK_Y, -311.5), math.pi / 2), "dock": ((-27.0, GY, -348.0), 0.0),
         "compute": ((DOOR_X, GY, C_Z0 - 1.5), 0.0), "plenum": ((38.6, PLEN_F, X_PLEN), math.pi / 2), "compute_roof": ((30.4, CR_Y, -344.0), 0.0),
         "room": ((C_X1 + 2.0, GY, ROOM_Z), -math.pi / 2), "hall": ((DOOR_X, GY, H_Z0 - 1.5), 0.0), "hall_pit": ((34.0, BY, X_HALL), math.pi / 2),
         "hall_loft": ((27.5, LOFT_Y, H_Z0 - 1.5), 0.0), "hall_roof": ((27.5, HR_Y, -442.0), 0.0), "reef": ((0.0, TREAD_Y, hub_z(8)), 0.0),
         "seawall": ((0.0, 2.2, SPAWN_Z), 0.0)}
E_ = []
def edge(a, b, kind, p, needs=None):
    d = {"from": a, "to": b, "kind": kind, "pos": r3(p)}
    if needs:
        d["needs"] = needs
    E_.append(d)
edge("seawall", "reef", "walk", (0.0, TREAD_Y, 0.0))
edge("reef", "shore", "walk", (0.0, GY, LZ))
edge("shore", "gallery", "door", (GAL_X0 + 1.0, GY, WALL_Z))
edge("gallery", "med", "door", (GAL_X0 + 1.0, GY, Y_Z0))
edge("shore", "apron", "stair", (5.0, WALL_H, -203.0))
edge("apron", "visitor", "door", (VDOOR, GY, VC[2]))
edge("visitor", "med", "door", (VDOOR, GY, VC[3]))
edge("shore", "intake", "gap", (-15.3, CH_F, RACK_Z), needs="crouch")
edge("intake", "pump_house", "stair", ((CHX0 + CHX1) / 2, LAND_Y, -246.6))
edge("pump_house", "med", "ladder", (-24.0, GY, -258.25))
edge("apron", "road", "walk", (64.0, GY, -236.0))
edge("apron", "lng", "walk", (53.0, GY, -236.0))
edge("lng", "road", "walk", (60.0, GY, -262.0))
edge("med", "lng", "door", (46.3, GY, -275.0))
edge("med", "tunnel", "stair", (42.5, GY, -270.4))
edge("lng", "tunnel", "stair", (53.0, GY, -276.6))
edge("med", "turbine", "door", (DOOR_X, GY, T_Z0))
edge("med", "dock", "walk", (-34.0, GY, -286.0))
edge("med", "tower_walk", "ladder", (-18.0, GY, -247.95))
edge("tower_walk", "pipe_bridge", "walk", (1.0, TW_Y, TWN - 0.7))
edge("pipe_bridge", "turbine_roof", "walk", (1.0, TR_Y, T_Z0 + 0.5))
edge("turbine_roof", "turbine", "louvre", (LOUVRE_HOLE[0], TR_Y, LOUVRE_HOLE[1]))
edge("turbine_roof", "stack_platform", "ladder", (-27.85, TR_Y, SB_Z))
edge("turbine_roof", "compute_roof", "stair", (30.4, TR_Y, T_Z1 - 0.5))
edge("tunnel", "condenser_pit", "door", (40.0, BY, X_PIT))
edge("condenser_pit", "turbine", "hatch", (PIT_HATCH[0], GY, PIT_HATCH[1]))
edge("road", "switchgear", "door", (SW[1], GY, -311.0))
edge("switchgear", "turbine", "door", (T_X1, GY, -301.5))
edge("turbine", "compute", "door", (DOOR_X, GY, T_Z1))
edge("compute_roof", "compute", "ladder", (SHAFT[0], CR_Y, SHAFT[1]))
edge("tunnel", "plenum", "crawl", (40.2, PLEN_F, X_PLEN), needs="crouch")
for k, (x, z) in enumerate(TILES):
    edge("plenum", "compute", "tile", (x, GY, z))
edge("dock", "compute", "crawl", (C_X0, GY, -360.0), needs="crouch")
edge("compute", "room", "door", (C_X1, GY, ROOM_Z))
edge("compute", "hall", "door", (DOOR_X, GY, C_Z1))
edge("compute_roof", "hall_loft", "stair", (27.5, LOFT_Y, H_Z0), needs="door_loft")
edge("hall_loft", "hall", "ladder", (2.0, GY, -449.1))
edge("tunnel", "hall_pit", "door", (40.0, BY, X_HALL))
edge("hall_pit", "hall", "hatch", (POD_HATCH[0], GY, POD_HATCH[1]))
edge("hall_loft", "hall_roof", "ladder", (HALL_ROOF_HOLE[0], LOFT_Y, HALL_ROOF_HOLE[1]))
GRAPH = {"source": "shore", "targets": {"plant": "med", "turbine": "turbine", "compute": "compute", "hall": "hall"},
         "nodes": [{"id": z, "layer": LAYER[z], "name": "v2.zones." + z, "spawn": r3(SPAWN[z][0]), "yaw": R(SPAWN[z][1], 4)} for z in LAYER],
         "edges": E_,
         "table": {"plant": {"door": ["shore", "gallery", "med"], "over": ["shore", "apron", "visitor", "med"], "under": ["shore", "intake", "pump_house", "med"]},
                   "turbine": {"door": ["med", "turbine"], "over": ["med", "tower_walk", "pipe_bridge", "turbine_roof", "turbine"],
                               "under": ["med", "tunnel", "condenser_pit", "turbine"]},
                   "compute": {"door": ["turbine", "compute"], "over": ["turbine", "turbine_roof", "compute_roof", "compute"],
                               "under": ["turbine", "condenser_pit", "tunnel", "plenum", "compute"]},
                   "hall": {"door": ["compute", "hall"], "over": ["compute", "compute_roof", "hall_loft", "hall"],
                            "under": ["compute", "plenum", "tunnel", "hall_pit", "hall"]}}}

# routes for the real walker: [op, ...]; go x z [c=crouch|r=run]; ladder id up|down; open id; the walker checks the zone at the end.
S_SHORE = (0.0, GY + 0.05, LZ - 3.0)
S_MED = (10.0, GY + 0.05, -242.0)
S_TURB = (16.0, GY + 0.05, -298.0)
S_COMP = (DOOR_X, GY + 0.05, -372.0)
ROUTES = [
    {"id": "plant_door", "target": "med", "kind": "door", "normal": True, "start": r3(S_SHORE), "steps": [
        ["go", 7.0, -189.3], ["go", 9.2, -195.0], ["go", 9.2, -237.0], ["go", 10.0, -242.0]]},
    {"id": "plant_over", "target": "med", "kind": "over", "normal": True, "start": r3(S_SHORE), "steps": [
        ["go", 5.0, -189.6], ["go", 5.0, -201.2], ["go", 15.0, -203.4], ["go", 15.0, -217.0], ["go", VDOOR, -222.0], ["go", VDOOR, -229.0],
        ["go", VDOOR, -238.5], ["go", 10.0, -242.0]]},
    {"id": "plant_under", "target": "med", "kind": "under", "normal": True, "start": r3(S_SHORE), "steps": [
        ["go", -8.0, -196.0], ["go", -10.5, -198.2], ["go", -15.4, -198.2], ["go", -15.3, -200.2], ["go", -15.3, -203.0, "c"], ["go", -13.1, -207.0],
        ["go", -13.1, -242.6], ["go", -13.1, -245.4], ["go", -13.1, -251.5], ["go", -13.1, -256.0], ["go", -18.0, -259.4], ["go", -24.0, -259.2],
        ["ladder", "pump", "up"], ["go", -22.0, -260.8], ["go", -3.75, -261.0], ["go", -3.75, -244.0], ["go", 10.0, -242.0]]},
    {"id": "turbine_door", "target": "turbine", "kind": "door", "start": r3(S_MED), "steps": [
        ["go", 15.25, -244.0], ["go", 15.25, -286.0], ["go", 10.0, -288.0], ["go", 10.0, -294.0], ["go", 16.0, -298.0]]},
    {"id": "turbine_over", "target": "turbine", "kind": "over", "start": r3(S_MED), "steps": [
        ["go", -3.75, -255.5], ["go", -21.0, -255.5], ["go", -21.0, -246.8], ["go", -18.0, -246.8], ["go", -18.0, -247.3], ["ladder", "tower", "up"], ["go", -18.0, TWS], ["go", TWX0 + 0.7, TWS],
        ["go", TWX0 + 0.7, TWN], ["go", 1.0, TWN], ["go", 1.0, -292.0], ["go", 36.0, -300.0], ["go", 36.0, -326.0], ["go", 25.0, -330.2],
        ["open", "louvre"], ["go", 25.0, -330.85], ["ladder", "louvre", "down"], ["go", 38.0, -332.6], ["go", 38.0, -331.0], ["go", 38.0, -324.0], ["go", 34.0, -322.0]]},
    {"id": "turbine_under", "target": "turbine", "kind": "under", "start": r3(S_MED), "steps": [
        ["go", 30.0, -244.0], ["go", 42.5, -265.0], ["go", 42.5, -269.6], ["go", 42.5, -285.5], ["go", 46.0, -288.0], ["go", 45.4, -296.0],
        ["go", 45.4, -312.25], ["go", 36.5, -312.25], ["go", 30.0, -312.25], ["go", 30.0, -322.0], ["go", -4.0, -322.0], ["go", -4.0, -311.15],
        ["ladder", "pit", "up"], ["go", -4.0, -306.0]]},
    {"id": "compute_door", "target": "compute", "kind": "door", "start": r3(S_TURB), "steps": [
        ["go", 16.0, -330.0], ["go", 10.0, -333.0], ["go", 10.0, -340.0]]},
    {"id": "compute_over", "target": "compute", "kind": "over", "start": r3(S_TURB), "steps": [
        ["go", 34.0, -320.0], ["go", 38.0, -323.5], ["go", 38.0, -331.6], ["go", 38.0, -332.6], ["go", 25.0, -332.6], ["go", 25.0, -332.1],
        ["ladder", "louvre", "up"], ["go", 30.4, -331.0], ["go", 30.4, -333.8], ["go", 30.4, -344.2], ["go", 20.0, -341.2],
        ["go", -14.0, -341.2], ["go", -14.0, -348.8], ["ladder", "shaft", "down"], ["go", -14.0, -350.2]]},
    {"id": "compute_under", "target": "compute", "kind": "under", "start": r3(S_TURB), "steps": [
        ["go", -4.0, -298.0], ["go", -4.0, -306.0], ["go", -4.0, -310.6], ["open", "hatch_pit"], ["go", -4.0, -310.75], ["ladder", "pit", "down"], ["go", -4.0, -322.0], ["go", 30.0, -322.0],
        ["go", 30.0, -312.25], ["go", 45.4, -312.25], ["go", 45.4, -366.2], ["go", 41.7, X_PLEN], ["ladder", "plenum", "up"], ["go", 29.0, X_PLEN, "c"],
        ["go", 28.0, -365.5, "c"], ["open", "tile_4"], ["ladder", "tile_4", "up"], ["go", 28.0, -364.6]]},
    {"id": "hall_door", "target": "hall", "kind": "door", "start": r3(S_COMP), "steps": [
        ["go", DOOR_X, -378.0], ["go", DOOR_X, -388.0]]},
    {"id": "hall_over", "target": "hall", "kind": "over", "start": r3(S_COMP), "steps": [
        ["go", DOOR_X, -360.5], ["go", -18.9, -360.5], ["go", -18.9, -350.5], ["go", -14.0, -350.3], ["ladder", "shaft", "up"], ["go", -14.0, -349.0], ["go", -8.0, -351.0],
        ["go", 21.0, -351.0], ["go", 27.5, -358.0], ["go", 27.5, -360.5], ["go", 27.5, -376.0], ["go", 27.5, -378.4], ["open", "door_loft"],
        ["go", 27.5, -381.0], ["go", 27.5, -449.1], ["go", 3.6, -449.1], ["ladder", "screen", "down"], ["go", 2.0, -444.0]]},
    {"id": "hall_under", "target": "hall", "kind": "under", "start": r3(S_COMP), "steps": [
        ["go", DOOR_X, -364.6], ["go", -8.0, -364.6], ["open", "tile_3"], ["go", -8.0, -364.55], ["ladder", "tile_3", "down"], ["go", -8.0, X_PLEN, "c"],
        ["go", 39.0, X_PLEN, "c"], ["ladder", "plenum", "down"], ["go", 45.4, X_PLEN], ["go", 45.4, X_HALL], ["go", 36.5, X_HALL], ["go", 20.0, X_HALL],
        ["go", 14.0, -416.2], ["go", POD_HATCH[0], POD_HATCH[1] + 0.85], ["ladder", "podium", "up"], ["go", POD_HATCH[0], -410.0]]},
]

V2 = {"layers": [-1, 0, 1], "layer_of": LAYER, "water_y": R(WATER_Y), "sea_cuts": [[R(v) for v in c] for c in SEA_CUTS], "model": MODEL,
      "safe_room": "pump_house", "safe_spot": "pump_safe", "commit_zone": "compute", "commit_bark": "b_compute",
      "levels": {"basement": BY, "ground": GY, "tower_walk": TW_Y, "turbine_roof": TR_Y, "compute_roof": CR_Y, "loft": LOFT_Y, "hall_roof": HR_Y, "stack_ring": STK_Y},
      "lit_areas": LIT, "gauges_hall_pit": gauges,
      "mark_yaw": {"mark_lng": R(-math.pi / 2, 4), "mark_stack": R(math.pi / 2, 4), "mark_gen": R(-math.pi / 2, 4), "mark_water": R(math.pi, 4),
                   "mark_cabinet": 0.0, "mark_pump": 0.0},
      "mark_zone": {"mark_lng": "lng", "mark_stack": "turbine", "mark_gen": "turbine", "mark_water": "med", "mark_cabinet": "switchgear", "mark_pump": "pump_house"}}
for zid in _rails:
    if _rails[zid]:
        ent({"type": "boxes", "mat": "rail", "items": [[R(v) for v in it] for it in _rails[zid]], "temp_c": 30}, zid)
for (zid, mat) in _steps:
    ent({"type": "boxes", "mat": mat, "items": [[R(v) for v in it] for it in _steps[(zid, mat)]], "temp_c": 30, "collide": {"climb": True, "occluder": False}})
# v2 zones go after the old ones so that they win where they overlap (basements under rooms, roofs over them)
zones.extend(V2ZONES)
shots.update({
    "ov_basement": [40.0, 60.0, -300.0, 10.0, -20.0, -340.0],
    "ov_ground": [-60.0, 90.0, -200.0, 15.0, 0.0, -320.0],
    "ov_upper": [80.0, 70.0, -250.0, 5.0, 10.0, -360.0],
    "z_intake": [-13.1, CH_F, -208.0, -13.1, -0.2, -240.0],
    "z_rack": [-14.2, CH_F, -197.6, -15.2, -0.6, -204.0],
    "z_pump_house": [-12.6, BY, -256.0, -24.0, BY + 1.2, -265.0],
    "z_tunnel": [45.2, BY, -296.0, 46.0, BY + 1.0, -340.0],
    "z_pod_platform": [43.0, BY, -275.0, 52.0, BY + 0.5, -290.0],
    "z_condenser_pit": [32.0, BY, -298.0, 0.0, BY + 1.2, -320.0],
    "z_plenum": [38.6, PLEN_F - 0.5, X_PLEN, 20.0, PLEN_F + 0.4, -360.0],
    "z_hall_pit": [34.0, BY, -406.0, 6.0, BY + 1.5, -430.0],
    "z_apron": [16.0, GY, -208.0, 50.0, 3.0, -228.0],
    "z_visitor": [26.6, GY, -226.0, 17.0, GY + 0.7, -231.0],
    "z_model": [17.6, GY + 0.3, -228.4, 17.6, GY + 0.9, -230.6],
    "z_lng": [47.6, GY, -258.0, 54.0, 2.0, -272.0],
    "z_road": [64.0, GY, -280.0, 66.0, 2.0, -320.0],
    "z_gate": [62.0, GY, -292.0, 70.0, 2.5, -304.0],
    "z_switchgear": [51.2, GY, -320.6, 44.0, GY + 1.0, -305.0],
    "z_dock": [-21.5, GY, -348.0, -30.0, GY + 0.7, -370.0],
    "z_tower_walk": [-18.0, TW_Y, -251.0, 20.0, TW_Y - 1.0, -251.0],
    "z_pipe_bridge": [1.0, TW_Y, -271.0, 1.0, TW_Y, -292.0],
    "z_turbine_roof": [0.0, TR_Y, -293.0, 25.0, TR_Y, -330.0],
    "z_stack_platform": [-27.6, STK_Y, -310.8, 0.0, 6.0, -150.0],
    "z_compute_roof": [30.4, CR_Y, -343.0, 0.0, CR_Y + 1.0, -360.0],
    "z_hall_loft": [27.5, LOFT_Y, -381.5, 10.0, 2.0, -417.0],
    "z_hall_roof": [27.5, HR_Y, -442.0, 10.0, HR_Y, -470.0],
    "z_screen_ladder": [10.0, GY, -444.0, 2.0, 7.0, -449.0],
})
