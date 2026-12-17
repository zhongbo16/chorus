# North shore 2.0, step B part 1: the systems' geometry and the robots' nav graphs. exec'd by gen_layout_ch8.py after
# gen_v2.py (shares its globals). Rule numbers live in chapters/ch8/systems.json; this file only places things.

SYS = json.load(open(os.path.join(ROOT, "chapters", "ch8", "systems.json"), encoding="utf-8"))
SECTIONS = SYS["power"]["lighting_sections"]
NEVER_LIT = set(SYS["power"]["never_lit"])
ZONE_SECTION = {z: b for b, zs in SECTIONS.items() for z in zs}

# the decor carts are real carts now (roster); the trolleys are devices
PROPS[:] = [p for p in PROPS if p["k"] != "cart"]
entities[:] = [e for e in entities if not (e.get("type") == "box" and e.get("visible") is False and e.get("collide", {}).get("occluder")
                                         and abs(e["size"][0] - 1.6) < 0.01 and abs(e["size"][2] - 2.8) < 0.01 and abs(e["pos"][1] - (GY + 0.7)) < 0.01)]


def zone_at(x, y, z):
    zid = ""
    for zz in zones:
        if zz["min"][0] <= x <= zz["max"][0] and zz["min"][1] <= y <= zz["max"][1] and zz["min"][2] <= z <= zz["max"][2]:
            zid = zz["id"]
    return zid


def floor_zone(x, y, z):
    """The zone of the floor under a ceiling lamp: probe a little above the floor below it."""
    for dy in (2.0, 4.0, 6.0, 9.0, 13.0):
        zz = zone_at(x, y - dy, z)
        if zz:
            return zz, y - dy
    return zone_at(x, y, z), y


# ------------------------------------------------------------------ light pools and emergency lamps
LIT[:] = []
for e in entities:
    if e.get("type") != "light":
        continue
    p = e["pos"]
    zid = e.get("zone") or floor_zone(p[0], p[1], p[2])[0]
    if zid in NEVER_LIT or zid not in ZONE_SECTION:
        continue
    e["section"] = ZONE_SECTION[zid]
    rr = min(float(e["range"]) * 0.45, 7.0)
    LIT.append({"id": "lit_%d" % len(LIT), "zone": zid, "section": ZONE_SECTION[zid],
                "min": r3((p[0] - rr, p[1] - 14.0, p[2] - rr)), "max": r3((p[0] + rr, p[1] + 0.5, p[2] + rr))})

EMERGENCY = []
SP = SYS["power"]["emergency_lamp_spacing_m"]
for zid, (x0, x1, z0, z1, y) in {"turbine": (T_X0, T_X1, T_Z1, T_Z0, GY), "compute": (C_X0, C_X1, C_Z1, C_Z0, GY), "hall": (H_X0, H_X1, H_Z1, H_Z0, GY),
                                  "switchgear": (40.25, 52.0, -322.0, -300.0, GY), "dock": (-34.0, -20.25, -374.0, -346.0, GY),
                                  "visitor": (14.0, 28.0, -235.5, -225.0, GY), "med": (Y_X0, Y_X1, Y_Z1, Y_Z0, GY),
                                  "room": (C_X1, C_X1 + 7.0, ROOM_Z - 4.0, ROOM_Z + 4.0, GY)}.items():
    per = 2 * ((x1 - x0) + (z1 - z0))
    n = max(2, int(per / SP))
    for k in range(n):
        d = per * (k + 0.5) / n
        if d < x1 - x0:
            q = (x0 + d, z1 + 0.35)
        elif d < (x1 - x0) + (z1 - z0):
            q = (x1 - 0.35, z1 + d - (x1 - x0))
        elif d < 2 * (x1 - x0) + (z1 - z0):
            q = (x1 - (d - (x1 - x0) - (z1 - z0)), z0 - 0.35)
        else:
            q = (x0 + 0.35, z0 - (d - 2 * (x1 - x0) - (z1 - z0)))
        EMERGENCY.append({"zone": zid, "section": ZONE_SECTION[zid], "pos": r3((q[0], y + 2.5, q[1]))})

# ------------------------------------------------------------------ doors that the door breaker cuts
DOORS = [
    {"id": "turbine_main", "class": "fail_open", "pos": r3((DOOR_X, GY, T_Z0)), "axis": "x", "w": 4.0, "h": 4.6},
    {"id": "switchgear_road", "class": "fail_open", "pos": r3((SW[1] + 0.15, GY, -311.0)), "axis": "z", "w": 1.4, "h": 2.4},
    {"id": "dock_robot_door", "class": "fail_open", "pos": r3((C_X0, GY, -360.0)), "axis": "z", "w": 1.1, "h": 1.2},
    {"id": "visitor_doors", "class": "fail_open", "pos": r3((VDOOR, GY, VC[2] + 0.15)), "axis": "x", "w": 1.6, "h": 2.5},
    {"id": "visitor_doors", "class": "fail_open", "pos": r3((VDOOR, GY, VC[3] - 0.15)), "axis": "x", "w": 1.6, "h": 2.5},
    {"id": "turbine_north", "class": "fail_lock", "pos": r3((DOOR_X, GY, T_Z1)), "axis": "x", "w": 3.0, "h": 3.2},
    {"id": "compute_room", "class": "fail_lock", "pos": r3((C_X1, GY, ROOM_Z)), "axis": "z", "w": 1.0, "h": 2.2},
    {"id": "hall_main", "class": "fail_lock", "pos": r3((DOOR_X, GY, H_Z0)), "axis": "x", "w": 3.4, "h": 3.4},
    {"id": "lng_gate", "class": "fail_lock", "pos": r3((46.3, GY, -275.0)), "axis": "z", "w": 4.0, "h": 2.6},
]
for d in DOORS:
    p = d["pos"]
    off = (d["w"] / 2 + 0.45, 0.0) if d["axis"] == "x" else (0.0, d["w"] / 2 + 0.45)
    yaw = 0.0 if d["axis"] == "x" else math.pi / 2
    key = "v2.devices.status.door_" + ("fail_open" if d["class"] == "fail_open" else "fail_lock")
    for s in (1, -1):
        sign(key, None, (p[0] + off[0], GY + 1.75, p[2] + off[1] + (0.32 * s if d["axis"] == "x" else 0.0)) if d["axis"] == "x"
             else (p[0] + 0.32 * s, GY + 1.75, p[2] + off[1]), yaw if s > 0 else yaw + math.pi, 0.7)

# ------------------------------------------------------------------ devices of step B (confirm points are anchors)
CONFIRM = {
    "switchgear": (41.5, GY, -302.2), "valve_turbine_1": (1.5, GY, -296.5), "valve_turbine_2": (31.0, GY, -321.5),
    "valve_tunnel": (38.0, GY, -268.0), "valve_yard": (38.0, GY, -262.0), "gate_intake": (30.0, GY, -262.5),
    "gate_outfall": (GAL_X0 + 1.0, GY, -237.6), "pump_panel": (7.5, GY, -375.6),
}
for k, p in CONFIRM.items():
    anchor("confirm_" + k, p)
anchor("med_feed_header", CONFIRM["gate_intake"])
anchor("pump_panel", CONFIRM["pump_panel"])
P("pipe_short", "med", (30.0, GY + 0.6, -263.6), (0.5, 1.2, 0.5))
pipe("med", (26.0, GY + 1.1, -263.6), (34.0, GY + 1.1, -263.6), 0.25, "pipe", 30, flanges=2.0)
P("gauge", "med", (30.0, GY + 1.5, -263.35), (0.25, 0.03, 0.25), (math.pi / 2, 0, 0))
for d in DEVICES:
    i = d["id"]
    if i.startswith("breaker_") or i == "tie_1_2":
        d["confirm_at"] = "confirm_switchgear"
    elif i.startswith("valve_tunnel"):
        d["confirm_at"] = "confirm_valve_tunnel"
    elif i in CONFIRM:
        d["confirm_at"] = "confirm_" + i
    elif i.startswith("pump_cool"):
        d["confirm_at"] = "confirm_pump_panel"
# the outfall gate's handwheel moves to the gallery's yard end, where a care worker can reach it from dry ground
for d in DEVICES:
    if d["id"] == "gate_outfall":
        d["pos"] = r3((GAL_X0 + 1.85, GY, G_Z1 + 0.6))
        d["yaw"] = R(math.pi / 2, 4)
for e in entities:
    if e.get("type") == "device" and e["id"] == "gate_outfall":
        e["pos"] = r3((GAL_X0 + 1.85, GY, G_Z1 + 0.6))
        e["yaw"] = R(math.pi / 2, 4)
anchors["dev_gate_outfall"] = r3((GAL_X0 + 1.85, GY + 1.0, G_Z1 + 0.6))
device("pump_panel", "pump_panel", "compute", 0, (6.5, GY, C_Z1 + 0.45), 0.0, at=(6.5, GY + 1.3, C_Z1 + 0.9), extra={"confirm_at": "confirm_pump_panel"})
TROLLEYS = [("trolley_1", (60.55, GY, -252.0), (61.8, GY, -252.0)), ("trolley_2", (67.95, GY, -290.0), (66.8, GY, -290.0)),
            ("trolley_3", (60.55, GY, -277.0), (61.8, GY, -277.0))]
for (tid, p, out) in TROLLEYS:
    anchor("confirm_" + tid, out)
    device(tid, "trolley", "road", 0, p, 0.0, at=(p[0], GY + 1.0, p[2]), extra={"out": r3(out), "confirm_at": "confirm_" + tid})
device("swift_hangar", "hangar", "compute_roof", 1, (-4.0, CR_Y, -339.6), math.pi, at=(-4.0, CR_Y + 1.0, -340.1))
device("emergency_lamp", "emergency_lamp", "turbine", 0, (T_X0 + 0.4, GY + 2.5, -300.0), math.pi / 2, at=(T_X0 + 0.5, GY + 2.5, -300.0))
anchor("tour_yard", (30.0, GY + 1.6, -246.0))
anchor("tour_window", (DOOR_X + 1.5, GY + 1.6, T_Z0 + 2.0))
anchor("tour_apron", (40.0, GY + 1.6, -224.0))
anchor("tour_end", (VDOOR, GY + 1.6, -229.5))

# public boards (outside the visitor centre, at the gate) and rack gauge read-outs
BOARDS = [{"id": "board_visitor", "pos": r3((16.5, GY, VC[2] + 0.6)), "yaw": 0.0}, {"id": "board_gate", "pos": r3((70.4, GY, -308.6)), "yaw": math.pi / 2}]
for b in BOARDS:
    anchor(b["id"], (b["pos"][0], GY + 1.6, b["pos"][2]))
GAUGES = [{"pos": r3((DOOR_X + 6.2, GY + 2.3, C_Z0 - 0.3)), "yaw": math.pi, "zone": "compute"},
          {"pos": r3((C_X1 - 0.3, GY + 2.3, -365.0)), "yaw": -math.pi / 2, "zone": "compute"},
          {"pos": r3((HP[1] - 0.3, BY + 2.0, -410.0)), "yaw": -math.pi / 2, "zone": "hall_pit"},
          {"pos": r3((HP[0] + 0.3, BY + 2.0, -432.0)), "yaw": math.pi / 2, "zone": "hall_pit"}]
anchor("rack_gauge", (DOOR_X + 6.2, GY + 2.0, C_Z0 - 0.6))

# the intake channel: the gate splits it (north of the gate drains); the gallery can flood
for w in WATER:
    if w["id"] == "intake":
        w["z1"] = R(GZ)
        w["id"] = "intake_north"
WATER.append({"id": "intake_south", "zone": "intake", "x0": -16.0, "x1": CHX1, "z0": R(GZ), "z1": -194.0, "y": R(WATER_Y), "floor": R(CH_F), "temp": 30.0, "flow": [0, -0.4]})
WATER.append({"id": "gallery", "zone": "gallery", "x0": GAL_X0, "x1": GAL_X1, "z0": G_Z1, "z1": G_Z0 - WALL_T, "y": R(GY - 0.65), "floor": R(GY), "temp": 38.0,
              "flow": [0, 0.4], "hidden": True})

# Chapter 0's robot types (ch0.json robots.types; design-v2/npc/robots.json perception), copied as data
robots["types"] = {
    "care": {"speed": 1.3, "engage_speed": 3.1, "range": 15, "fov": 100, "detect": 0.42, "eye": 1.44, "r": 0.38, "escort": "taxi", "escort_time": 14, "pause": 1.8},
    "dog": {"speed": 1.7, "engage_speed": 5.2, "range": 20, "fov": 90, "detect": 0.7, "eye": 0.8, "r": 0.45, "escort": "family", "escort_time": 9, "pause": 2.2},
    "delivery": {"speed": 2.6, "engage_speed": 0, "range": 10, "fov": 80, "detect": 0.3, "eye": 0.85, "r": 0.5, "escort": "", "escort_time": 0, "pause": 0.8},
    "cleaner": {"speed": 0.9, "engage_speed": 0, "range": 9, "fov": 120, "detect": 0.35, "eye": 0.55, "r": 0.55, "escort": "", "escort_time": 0, "pause": 1.2},
}
SYSL = {"boards": BOARDS, "gauges": GAUGES, "trolleys": [{"id": t[0], "pos": r3(t[1]), "out": r3(t[2])} for t in TROLLEYS],
        "outdoor": ["med", "apron", "lng", "road", "shore", "tower_walk", "pipe_bridge", "turbine_roof", "stack_platform", "compute_roof", "hall_roof"],
        "steam_floor": {}}

# ------------------------------------------------------------------ nav graphs
def g2(x, z, y=GY):
    return [R(x), R(y), R(z)]


DOG_LINES = {
    "turbine_a": {"loop": True, "pts": [[DOOR_X - 1.0, -296.0], [DOOR_X - 1.0, -326.0], [DOOR_X + 3.0, -326.0], [DOOR_X + 3.0, -296.0]]},
    "turbine_b": {"loop": False, "pts": [[DOOR_X + 3.0, -298.5], [36.5, -298.5], [36.5, -301.5], [41.5, -301.5], [41.5, -320.5]]},
    "turbine_c": {"loop": False, "pts": [[DOOR_X - 1.0, -296.0], [DOOR_X, -292.0], [DOOR_X, -288.0], [45.0, -288.0], [45.0, -275.2],
                                          [53.5, -275.2], [53.5, -259.0]]},
    "compute_a": {"loop": True, "pts": [[DOOR_X, -339.5], [DOOR_X, -372.0], [-18.9, -372.0], [-18.9, -339.5]]},
    "compute_b": {"loop": False, "pts": [[DOOR_X, -372.0], [DOOR_X, -375.6], [7.5, -375.6], [DOOR_X, -375.6], [DOOR_X, -383.0]]},
    "compute_c": {"loop": False, "pts": [[-18.9, -360.0], [-23.0, -360.0], [-30.0, -360.0], [-30.0, -366.0]]},
}
for lid, ln in DOG_LINES.items():
    pts = ln["pts"] + ([ln["pts"][0]] if ln["loop"] else [])
    entities.append({"type": "floor_line", "pts": [r3((p[0], GY + 0.013, p[1])) for p in pts], "w": 0.14, "mat": "patrol_paint"})

CARE_N = {
    "v_in": (VDOOR, -229.5), "v_s": (VDOOR, -223.0), "v_n": (VDOOR, -237.6), "ap_a": (VDOOR, -217.5), "ap_b": (68.6, -217.5), "ap_c": (68.6, -232.0),
    "rd_s": (64.2, -238.0), "rd_1": (64.2, -262.0), "rd_tr": (64.2, -277.0), "rd_g": (64.2, -300.0), "rd_sw": (64.2, -311.0), "rd_2": (64.2, -340.0),
    "rd_3": (64.2, -380.0), "rd_n": (64.2, -446.0), "sw_o": (53.2, -311.0), "sw_in": (51.0, -311.0), "sw_s": (51.0, -301.6), "sw_w": (41.5, -301.6),
    "sw_c": (41.5, -302.2), "lng_e": (59.0, -258.0), "lng_n": (53.5, -258.0), "lng_s": (53.5, -275.3), "lng_g": (45.0, -275.2), "y_x": (45.0, -268.0),
    "y_t": (38.0, -268.0), "y_g": (38.0, -262.0), "y_f": (30.0, -262.0), "y_e": (30.0, -244.0), "y_a": (15.25, -240.0), "y_b": (15.25, -262.0),
    "y_c": (15.25, -286.0), "y_d": (DOOR_X, -288.0), "g_n": (GAL_X0 + 1.0, -237.6), "rd_t1": (64.2, -252.0), "rd_t2": (64.2, -290.0),
}
CARE_E = [("v_in", "v_s"), ("v_in", "v_n"), ("v_s", "ap_a"), ("ap_a", "ap_b"), ("ap_b", "ap_c"), ("ap_c", "rd_s"), ("rd_s", "rd_t1"), ("rd_t1", "rd_1"),
          ("rd_1", "rd_tr"), ("rd_tr", "rd_t2"), ("rd_t2", "rd_g"), ("rd_g", "rd_sw"), ("rd_sw", "rd_2"), ("rd_2", "rd_3"), ("rd_3", "rd_n"),
          ("rd_sw", "sw_o"), ("sw_o", "sw_in"), ("sw_in", "sw_s"), ("sw_s", "sw_w"), ("sw_w", "sw_c"), ("rd_1", "lng_e"), ("lng_e", "lng_n"),
          ("lng_n", "lng_s"), ("lng_s", "lng_g"), ("lng_g", "y_x"), ("y_x", "y_t"), ("y_t", "y_g"), ("y_g", "y_f"), ("y_f", "y_e"), ("y_e", "y_a"),
          ("y_a", "v_n"), ("y_a", "y_b"), ("y_b", "y_f"), ("y_b", "y_c"), ("y_c", "y_d"), ("v_n", "g_n"), ("y_a", "g_n")]
CLEAN_N = {
    "t1": (7.0, -296.5), "t2": (16.0, -296.5), "t3": (1.5, -296.5), "t4": (-6.0, -296.5), "t5": (16.0, -322.0), "t6": (31.0, -322.0), "t7": (31.0, -326.5),
    "t8": (7.5, -322.0), "t9": (36.5, -298.5), "t10": (36.5, -301.5), "t11": (7.5, -331.5), "t12": (DOOR_X, -333.0), "sw_w": (41.5, -301.6),
    "sw_c": (41.5, -302.2), "sw_s": (51.0, -301.6), "sw_in": (51.0, -311.0), "sw_x": (51.0, -321.2), "sw_y": (41.5, -321.2),
    "c1": (DOOR_X, -339.5), "c2": (DOOR_X, -372.0), "c3": (-18.9, -372.0), "c4": (-18.9, -360.0), "c5": (-18.9, -339.5), "c6": (7.5, -375.6),
    "c9": (38.5, -339.5), "c10": (38.5, -352.0), "r1": (42.5, -352.0), "d1": (-21.5, -360.0), "d2": (-27.0, -360.0), "d3": (-32.0, -368.0),
    "dk1": (-32.0, -372.3), "dk2": (-29.4, -372.3), "h0": (DOOR_X, -376.5), "h1": (DOOR_X, -383.0), "h2": (-25.0, -392.0), "h3": (45.0, -392.0),
    "h4": (45.0, -440.0), "h5": (-25.0, -440.0), "h6": (DOOR_X, -408.0),
}
CLEAN_E = [("t1", "t2"), ("t1", "t3"), ("t3", "t4"), ("t2", "t9"), ("t9", "t10"), ("t10", "sw_w"), ("sw_w", "sw_c"), ("sw_w", "sw_s"), ("sw_s", "sw_in"),
           ("sw_in", "sw_x"), ("sw_x", "sw_y"), ("sw_y", "sw_c"), ("t2", "t5"), ("t5", "t6"), ("t6", "t7"), ("t5", "t8"), ("t1", "t8"), ("t8", "t11"),
           ("t11", "t12"), ("t12", "c1"), ("c1", "c2"), ("c2", "c3"), ("c3", "c4"), ("c4", "c5"), ("c5", "c1"), ("c2", "c6"), ("c1", "c9"), ("c9", "c10"),
           ("c10", "r1"), ("c4", "d1"), ("d1", "d2"), ("d2", "d3"), ("d3", "dk1"), ("d3", "dk2"), ("c2", "h0"), ("h0", "h1"), ("h1", "h2"), ("h1", "h3"),
           ("h3", "h4"), ("h2", "h5"), ("h1", "h6")]
CART_LOOP = [(66.8, -240.0), (66.8, -446.0), (61.8, -446.0), (61.8, -240.0), (64.3, -232.5)]


def graph(nodes, edges):
    ids = list(nodes)
    return {"ids": ids, "nodes": [g2(*nodes[i]) for i in ids], "edges": [[ids.index(a), ids.index(b)] for a, b in edges]}


NAV = {"dog_lines": DOG_LINES, "care": graph(CARE_N, CARE_E), "cleaner": graph(CLEAN_N, CLEAN_E),
       "cart": {"loop": [g2(x, z) for x, z in CART_LOOP]},
       "guide": {"post": anchors["guide_robot"]},
       "homes": {"cleaner_turbine": "t2", "cleaner_compute": "dk1", "cleaner_north": "dk2", "care_yard": "v_n", "care_road": "rd_g"},
       "radius": {"dog": 0.45, "care": 0.35, "cleaner": 0.4, "cart": 0.8}}


# nav edges must clear every collider at robot height (a check printed at generation; the validator repeats it)
def nav_blocked(a, b, r, y=GY):
    bad = []
    for e in entities:
        col = e.get("collide")
        if e.get("type") == "box" and isinstance(col, dict):
            items = [e["pos"] + e["size"]]
        elif e.get("type") == "boxes" and isinstance(e.get("collide"), dict):
            items = e["items"]
        else:
            continue
        for it in items:
            lo = [it[0] - it[3] / 2, it[1] - it[4] / 2, it[2] - it[5] / 2]
            hi = [it[0] + it[3] / 2, it[1] + it[4] / 2, it[2] + it[5] / 2]
            if hi[1] < y + 0.15 or lo[1] > y + 1.0:
                continue
            if seg_box(a, b, lo[0] - r, hi[0] + r, lo[2] - r, hi[2] + r):
                bad.append([R(v, 2) for v in it[:3]])
    return bad


def seg_box(a, b, x0, x1, z0, z1):
    t0, t1 = 0.0, 1.0
    for (p, d, lo, hi) in ((a[0], b[0] - a[0], x0, x1), (a[1], b[1] - a[1], z0, z1)):
        if abs(d) < 1e-9:
            if p < lo or p > hi:
                return False
            continue
        u0, u1 = (lo - p) / d, (hi - p) / d
        if u0 > u1:
            u0, u1 = u1, u0
        t0, t1 = max(t0, u0), min(t1, u1)
        if t0 > t1:
            return False
    return True


NAV_BAD = []
for lid, ln in DOG_LINES.items():
    pts = ln["pts"] + ([ln["pts"][0]] if ln["loop"] else [])
    for a, b in zip(pts, pts[1:]):
        for hit in nav_blocked(a, b, 0.3):
            NAV_BAD.append(("dog", lid, a, b, hit))
for cls, gr in (("care", NAV["care"]), ("cleaner", NAV["cleaner"])):
    for i, j in gr["edges"]:
        a, b = gr["nodes"][i], gr["nodes"][j]
        for hit in nav_blocked((a[0], a[2]), (b[0], b[2]), 0.3):
            NAV_BAD.append((cls, gr["ids"][i], gr["ids"][j], hit))
for a, b in zip(CART_LOOP, CART_LOOP[1:] + CART_LOOP[:1]):
    for hit in nav_blocked(a, b, 0.6):
        NAV_BAD.append(("cart", a, b, hit))
for b in NAV_BAD:
    print("  nav edge blocked:", b)


# ------------------------------------------------------------------ first dressing pass: road, gate, hall roof
for z in range(-244, -450, -6):
    P("kerb", "road", (59.9, GY + 0.06, z), (0.2, 0.12, 5.6))
    P("kerb", "road", (68.6, GY + 0.06, z), (0.2, 0.12, 5.6))
for z in (-320.0, -360.0, -420.0):
    P("pallet", "road", (58.6, GY + 0.07, z), (1.2, 0.14, 1.0))
    P("crate", "road", (58.6, GY + 0.6, z), (1.0, 0.9, 0.9))
    P("drum", "road", (58.4, GY + 0.45, z + 1.4), (0.6, 0.9, 0.6))
for (x, z) in ((68.7, -294.6), (68.7, -305.4)):
    ab(x - 0.35, x + 0.35, GY, GY + 3.2, z - 0.35, z + 0.35, "concrete_old", 28, "wall")       # the gate pillars
P("gate_leaf", "road", (71.2, GY + 1.0, -293.9), (0.06, 1.9, 4.6), (0, 1.35, 0))
P("stripe", "road", (73.0, GY + 0.005, -300.0), (0.3, 0.01, 7.6))
P("stand_sign", "road", (66.0, GY + 1.0, -292.0), (0.6, 0.6, 0.05))
for k in range(4):
    P("bollard", "road", (69.4 + k * 2.0, GY + 0.3, -303.9), (0.3, 0.6, 0.3))
# the hall roof: plant on the roof, and a guard rail on every edge but the dark north one
_n0 = len(_rails.get("hall_roof", []))
for (x, z) in ((-20.0, -400.0), (-10.0, -400.0), (40.0, -420.0), (40.0, -430.0)):
    P("cooler", "hall_roof", (x, HR_Y + 0.9, z), (3.0, 1.8, 2.2), solid="wall")
for x in range(-34, 54, 6):
    P("tray", "hall_roof", (x + 3.0, HR_Y + 0.2, -390.0), (5.8, 0.06, 0.4))
for (x, z) in ((0.0, -415.0), (20.0, -415.0), (10.0, -430.0)):
    P("skylight", "hall_roof", (x, HR_Y + 0.25, z), (4.0, 0.5, 2.0))
rail("hall_roof", H_X0 - 0.4, H_Z0 + 0.4, H_X1 + 0.4, H_Z0 + 0.4, HR_Y)
rail("hall_roof", H_X0 - 0.4, H_Z0 + 0.4, H_X0 - 0.4, H_Z1 - 0.4, HR_Y)
rail("hall_roof", H_X1 + 0.4, H_Z0 + 0.4, H_X1 + 0.4, H_Z1 - 0.4, HR_Y)
ent({"type": "boxes", "mat": "rail", "items": [[R(v) for v in it] for it in _rails["hall_roof"][_n0:]], "temp_c": 30}, "hall_roof")

shots.update({
    "b_switchgear": [51.0, GY, -319.0, 46.0, GY + 1.2, -305.0],
    "b_turbine_dark": [18.0, GY, -297.0, 38.0, GY + 0.8, -301.5],
    "b_steam": [12.0, GY, -301.0, -4.0, GY + 1.6, -296.5],
    "b_intake_drained": [-13.1, CH_F, -208.0, -13.1, CH_F + 0.6, -240.0],
    "b_gallery_flood": [GAL_X0 + 1.0, GY, -209.0, GAL_X0 + 1.4, GY + 0.9, -232.0],
    "b_gauge": [DOOR_X + 6.2, GY, C_Z0 - 3.4, DOOR_X + 6.2, GY + 2.2, C_Z0 - 0.3],
    "b_printer": [DOOR_X - 3.2, GY, T_Z0 - 2.4, DOOR_X - 3.2, GY + 0.9, T_Z0 - 0.8],
    "b_board": [16.5, GY, VC[2] + 2.9, 16.5, GY + 1.9, VC[2] + 0.6],
})
