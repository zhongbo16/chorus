#!/usr/bin/env python3
"""Validator for Chapter 8 data. Run from anywhere:  python3 tools/validate_ch8.py
Exits 0 when every check passes. Prints one PASS/FAIL line per check."""
import json, math, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORY = os.path.join(ROOT, "chapters", "ch8", "story.json")
LAYOUT = os.path.join(ROOT, "chapters", "ch8", "layout.json")
SPEC = os.path.join(ROOT, "tools", "story_spec.json")   # the design lead's wording, shipped as a reference
fails = 0


def check(name, ok, why=""):
    global fails
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else ": " + str(why)))
    if not ok:
        fails += 1


try:
    S = json.load(open(STORY, encoding="utf-8"))
    L = json.load(open(LAYOUT, encoding="utf-8"))
    check("parse_story_layout", True)
except Exception as e:  # noqa
    check("parse_story_layout", False, e)
    sys.exit(1)

# wording unchanged: every key of the design lead's story.json is identical here (new keys allowed)
if os.path.exists(SPEC):
    spec = json.load(open(SPEC, encoding="utf-8"))
    diff = [k for k in spec if spec[k] != S.get(k)]
    check("story_wording_unchanged", not diff, diff)
added = [k for k in S if os.path.exists(SPEC) and k not in spec]
print("  keys added to story.json:", added)

# ---------------------------------------------------------------- anchors
anchors = L["anchors"]
missing = []


def walk(o, path=""):
    if isinstance(o, dict):
        for k, v in o.items():
            if k == "at" and isinstance(v, str):
                if v not in anchors:
                    missing.append((path, v))
            walk(v, path + "." + k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            walk(v, path + "[%d]" % i)


walk(S)
check("every_at_is_an_anchor", not missing, missing)

# ---------------------------------------------------------------- step types
src = open(os.path.join(ROOT, "scripts", "script_runner.gd"), encoding="utf-8").read()
m = re.search(r"const STEP_TYPES := \[(.*?)\]", src, re.S)
types = set(re.findall(r'"([a-z_0-9]+)"', m.group(1))) if m else set()
used = {}
STEP = re.compile(r"^[a-z_0-9]+$")


def steps(o, path=""):
    if isinstance(o, list) and o and all(isinstance(x, list) and x and isinstance(x[0], str) and STEP.match(x[0]) for x in o):
        for x in o:
            used.setdefault(x[0], path)
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ("hint_over", "hint_wheel") and isinstance(v, list):
                used.setdefault(v[0], path + "." + k)
            steps(v, path + "." + k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            steps(v, path + "[%d]" % i)


steps(S)
unknown = {k: v for k, v in used.items() if k not in types}
check("step_types_implemented", bool(types) and not unknown, unknown)
print("  step types used:", sorted(used))

# ---------------------------------------------------------------- menus
bad = []


def menus(o, path=""):
    if isinstance(o, dict):
        if isinstance(o.get("options"), list):
            for i, op in enumerate(o["options"]):
                if not (isinstance(op, dict) and op.get("id") and op.get("text")):
                    bad.append(path + ".options[%d]" % i)
        for k, v in o.items():
            menus(v, path + "." + k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            menus(v, path + "[%d]" % i)


menus(S)
check("menu_options_have_id_and_text", not bad, bad)

# ---------------------------------------------------------------- numbers
R = S["reads"]
close = lambda a, b, tol: abs(a - b) <= tol
check("num_stack_90x1.05x282", close(90 * 1.05 * (312 - 30) / 1000, 26.65, 0.01) and R["stack"]["mental"]["answer"] == 26.65)
check("num_gen_sqrt3x11x1.575", close(math.sqrt(3) * 11 * 1.575, 30.0, 0.05) and R["gen"]["mental"]["answer"] == 30.0)
check("num_balance_104-27-30", 104 - 27 - 30 == 47 and R["balance"]["mental"]["answer"] == 47)
check("num_water_204x230", 204 * 230 == 46920 and close(R["water"]["mental"]["answer"], 46.92, 0.001))
check("num_headcount_25000/5", 25000 / 5 == 5000 and R["headcount"]["mental"]["answer"] == 5000)
check("num_77", 30 + 47 == 77)
risers = [e for e in L["entities"] if e["type"] == "risers"]
check("hall_lights_5000", risers and risers[0]["lights"] == 5000)

# ---------------------------------------------------------------- voice rules
lines = []   # (speaker, text)


def collect(o):
    if isinstance(o, list):
        if o and isinstance(o[0], str) and STEP.match(o[0]):
            k = o[0]
            if k == "npc" and len(o) > 2:
                lines.append((o[1], o[2]))
            elif k in ("yao", "o3", "sys", "data", "copy", "ping_label", "predict") and len(o) > 1 and isinstance(o[1], str):
                lines.append((k, o[1]))
        for v in o:
            collect(v)
    elif isinstance(o, dict):
        for v in o.values():
            collect(v)


collect(S)
ping = [t for w, t in lines if w in ("平", "ping_label")]
public = [r.get("public", "") for r in R.values()]
check("no_bang_by_ping_or_public", not any("！" in t for t in ping + public), [t for t in ping + public if "！" in t])
robot_names = {S["reef"]["intercept"]["who"], S["dialogues"]["crab"]["who"], S["dialogues"]["guide"]["who"], "关怀员", "安保四足"}
robot_lines = [t for w, t in lines if w in robot_names] + list(S["robots"]["lines"]["dog"].values())
robot_lines += [o["text"] for o in []]
ni = [t for t in robot_lines if "你" in t]
check("robots_say_nin_not_ni", not ni and any("您" in t for t in robot_lines), ni)
o3 = [t for w, t in lines if w == "o3"]
for l in S["looks"]:
    o3 += l.get("o3", [])
long = [t for t in o3 if len(t) > 40]
check("o3_lines_max_40", not long, long)

# ---------------------------------------------------------------- eye lights and red
ALLOWED = {"52e3ff", "ffb347", "ff6fa8"}
eye_bad = []
for fn in os.listdir(os.path.join(ROOT, "scripts")):
    if not fn.endswith(".gd"):
        continue
    for i, line in enumerate(open(os.path.join(ROOT, "scripts", fn), encoding="utf-8")):
        if re.search(r"eye|EYE", line):
            for h in re.findall(r'Color\("#?([0-9a-fA-F]{6})"\)', line):
                if h.lower() not in ALLOWED:
                    eye_bad.append("%s:%d %s" % (fn, i + 1, h))
check("eye_lights_cyan_amber_pink_only", not eye_bad, eye_bad)
red = []
for e in L["entities"]:
    if e["type"] == "light":
        c = e["color"].lstrip("#")
        r, g, b = int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)
        if r > 200 and g < 80 and b < 80:
            red.append(e)
check("no_red_lights_in_layout", not red, red)

# ---------------------------------------------------------------- spawn not trapped, stand points free
def boxes():
    for e in L["entities"]:
        if e["type"] == "box" and isinstance(e.get("collide"), dict):
            p, s = e["pos"], e["size"]
            yield [p[i] - s[i] / 2 for i in range(3)], [p[i] + s[i] / 2 for i in range(3)]


def capsule_free(p, r=0.29, h=1.72):
    lo = [p[0] - r, p[1] + 0.06, p[2] - r]
    hi = [p[0] + r, p[1] + h, p[2] + r]
    for a, b in boxes():
        if all(lo[i] < b[i] - 0.001 and hi[i] > a[i] + 0.001 for i in range(3)):
            return False, (a, b)
    return True, None


ok, hit = capsule_free(anchors[S["spawn"]["at"]])
check("spawn_not_trapped", ok, hit)
stuck = []
for k, p in anchors.items():
    if k.endswith("_stand") or k in ("plant_entry", "room_inside", "landing"):
        ok, hit = capsule_free(p if not k == "landing" else [p[0], 0.4, p[2]])
        if not ok:
            stuck.append((k, hit))
check("stand_points_not_trapped", not stuck, stuck)

# ---------------------------------------------------------------- fork table
check("layout_has_15_forks_3_stations", len(L["forks"]) == 15 and L["stations"] == [4, 7, 14] and len(L["reef"]["paths"]) == 30)
lens = [abs(p["len"] - p["min"] * L["meta"]["m_per_min"]) < 0.5 for p in L["reef"]["paths"]]
check("path_length_12m_per_minute", all(lens))

# ---------------------------------------------------------------- 北岸 2.0: the zone graph
G = L.get("graph", {})
nodes = {n["id"]: n for n in G.get("nodes", [])}
edges = G.get("edges", [])
check("graph_edges_join_known_zones", nodes and all(e["from"] in nodes and e["to"] in nodes for e in edges),
      [e for e in edges if e["from"] not in nodes or e["to"] not in nodes])
zone_ids = {z["id"] for z in L["zones"]}
check("graph_nodes_are_zones_with_names", set(nodes) <= zone_ids and all(n["id"] in S["v2"]["zones"] for n in nodes.values()),
      sorted(set(nodes) - zone_ids))
adj = {n: [] for n in nodes}
for i, e in enumerate(edges):
    adj[e["from"]].append((e["to"], i))
    adj[e["to"]].append((e["from"], i))
src0 = G.get("source", "shore")
seen, todo = {src0}, [src0]
while todo:
    a = todo.pop()
    for b, _ in adj[a]:
        if b not in seen:
            seen.add(b)
            todo.append(b)
check("graph_every_zone_reachable", seen == set(nodes), sorted(set(nodes) - seen))


def edge_disjoint(s, t):
    """Max flow with unit capacity per undirected edge (one arc each way, cap 1): the number of edge-disjoint paths."""
    cap = {}
    for e in edges:
        for (u, v) in ((e["from"], e["to"]), (e["to"], e["from"])):
            cap[(u, v)] = cap.get((u, v), 0) + 1
    flow = 0
    while True:
        prev = {s: None}
        q = [s]
        while q and t not in prev:
            u = q.pop(0)
            for (a, b), c in cap.items():
                if a == u and c > 0 and b not in prev:
                    prev[b] = u
                    q.append(b)
        if t not in prev:
            return flow
        v = t
        while prev[v] is not None:
            u = prev[v]
            cap[(u, v)] -= 1
            cap[(v, u)] = cap.get((v, u), 0) + 1
            v = u
        flow += 1


flows = {k: edge_disjoint(src0, v) for k, v in G.get("targets", {}).items()}
check("graph_three_edge_disjoint_routes_to_each_target", len(flows) == 4 and all(f >= 3 for f in flows.values()), flows)
print("  edge-disjoint routes from %s: %s" % (src0, flows))
pairs = {frozenset((e["from"], e["to"])) for e in edges}
tbl_bad = []
for tgt, kinds in G.get("table", {}).items():
    for kind, chain in kinds.items():
        for a, b in zip(chain, chain[1:]):
            if frozenset((a, b)) not in pairs:
                tbl_bad.append((tgt, kind, a, b))
check("graph_has_the_door_over_under_table", not tbl_bad and sorted(G.get("table", {})) == ["compute", "hall", "plant", "turbine"], tbl_bad)
rk = sorted((r["target"], r["kind"]) for r in L.get("routes", []))
check("routes_cover_12_ways", len(rk) == 12 and len(set(rk)) == 12, rk)

# ---------------------------------------------------------------- 北岸 2.0: devices, ladders, openers, marks
devs = L.get("devices", [])
lab = S["v2x"]["device_labels"]
dt = S["v2x"]["device_text"]
DN = S["v2"]["devices"]["names"]
DL = S["v2"]["devices"]["looks"]
dbad = [d["id"] for d in devs if "dev_" + d["id"] not in anchors
        or not (d["id"] in DN or d["id"] in lab or d["kind"] in lab or d["id"].rsplit("_", 1)[0] in lab)
        or not (d["kind"] in dt or d["id"] in DL or d["kind"] in DL or d["kind"] in ("breaker", "valve", "gate", "pump", "trolley"))
        or d["zone"] not in nodes or d["layer"] not in (-1, 0, 1)]
want = ["valve_turbine_1", "valve_turbine_2", "valve_tunnel_1", "valve_tunnel_2", "valve_yard", "gate_intake", "gate_outfall", "pump_cool_1", "pump_cool_2",
        "pump_cool_3", "breaker_light_yard", "breaker_light_turbine", "breaker_light_compute", "breaker_light_hall", "breaker_door", "tie_1_2", "breaker_rack",
        "terminal_visitor", "terminal_dock", "terminal_switchgear", "terminal_turbine", "printer_pump"]
miss = [w for w in want if w not in {d["id"] for d in devs}]
slots = [d for d in devs if d["kind"] == "sign_slot"]
check("devices_listed_with_zone_layer_label", not dbad and not miss and 8 <= len(slots) <= 10, (dbad, miss, len(slots)))
check("lit_areas_listed", len(L["v2"].get("lit_areas", [])) >= 20)
op_ids = {o["id"] for o in L.get("openers", [])}
check("ladders_and_openers_consistent", all(l["opener"] in ("", *op_ids) for l in L.get("ladders", [])) and
      {o["id"] for o in L["openers"] if o["locks_exit"]} == {"hatch_podium", "door_loft"})
check("marks_six_with_anchors", len(S["v2"]["marks"]["items"]) == 6 and all(m["at"] in anchors and m["id"] in S["v2x"]["mark_written"] for m in S["v2"]["marks"]["items"]))
check("model_buttons_have_parts", all(any(p.get("btn") == b["id"] for p in L["v2"]["model"]["parts"]) and "model_" + b["id"] in anchors
                                      for b in S["v2"]["model"]["buttons"]))
v2o3 = [o for l in S["v2"]["looks"] for o in l.get("o3", [])]
check("v2_o3_lines_max_40", all(len(t) <= 40 for t in v2o3))

# ---------------------------------------------------------------- 北岸 2.0 step B: no chapter numbers in her mouth
CH = re.compile(r"第\d+章")
spoken = []


def spoken_walk(o, path=""):
    if isinstance(o, list):
        if o and isinstance(o[0], str) and o[0] in ("yao", "o3", "npc", "copy"):
            for x in o[1:]:
                if isinstance(x, str) and CH.search(x):
                    spoken.append((path, x))
        for i, v in enumerate(o):
            spoken_walk(v, path + "[%d]" % i)
    elif isinstance(o, dict):
        for k, v in o.items():
            if k in ("yao", "yao2") and isinstance(v, str) and CH.search(v):
                spoken.append((path + "." + k, v))
            if k == "o3" and isinstance(v, list):
                spoken.extend([(path + ".o3", x) for x in v if isinstance(x, str) and CH.search(x)])
            spoken_walk(v, path + "." + k)


spoken_walk(S)
for k, v in S["objectives"].items():
    if isinstance(v, str) and CH.search(v):
        spoken.append(("objectives." + k, v))
check("no_chapter_numbers_spoken_or_in_objectives", not spoken, spoken)

# ---------------------------------------------------------------- 北岸 2.0 step B: systems.json against the layout
SY = json.load(open(os.path.join(ROOT, "chapters", "ch8", "systems.json"), encoding="utf-8"))
zids = {z["id"] for z in L["zones"]}
dev = {d["id"]: d for d in L["devices"]}
P = SY["power"]
bad_sys = [b for b in P["lighting_sections"] if b not in dev]
bad_sys += [z for zs in P["lighting_sections"].values() for z in zs if z not in zids]
bad_sys += [z for z in P["never_lit"] if z not in zids]
door_ids = {d["id"] for d in L["doors"]}
bad_sys += [d for cls in ("fail_open", "fail_lock") for d in P["doors"][cls] if d not in door_ids]
for rid, e in SY["roster"].items():
    if rid.startswith("_"):
        continue
    bad_sys += [z for z in e.get("area", []) if z not in zids]
    bad_sys += [l for l in e.get("lines", []) if l not in L["nav"]["dog_lines"]]
bad_sys += [z for z in SY["perception"]["registered"]["visitor_zones"] if z not in zids]
bad_sys += [a for a in (SY["water"]["intake"]["fault"]["at"], SY["cooling"]["fault"]["confirm_at"]) if a not in anchors]
check("systems_ids_exist_in_layout", not bad_sys, bad_sys)


def zone_of_pt(p):
    zid = ""
    for z in L["zones"]:
        if all(z["min"][i] <= p[i] + (0.3 if i == 1 else 0) <= z["max"][i] for i in range(3)):
            zid = z["id"]
    return zid


def seg_dist(p, a, b):
    ax, az, bx, bz = a[0], a[-1], b[0], b[-1]
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[2] - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
    return math.hypot(p[0] - ax - dx * t, p[2] - az - dz * t)


def reaches(rid, e, p, r=2.6):
    t = e["type"]
    if t == "dog":
        for lid in e["lines"]:
            ln = L["nav"]["dog_lines"][lid]
            pts = ln["pts"] + ([ln["pts"][0]] if ln["loop"] else [])
            if any(seg_dist(p, a, b) <= r for a, b in zip(pts, pts[1:])):
                return True
        return False
    g = L["nav"].get({"care": "care", "cleaner": "cleaner"}.get(t, ""), None)
    if g is None or zone_of_pt(p) not in e.get("area", []):
        return False
    return any(seg_dist(p, g["nodes"][i], g["nodes"][j]) <= r for i, j in g["edges"])


FAULT_ACTION = {"breaker": "reset", "valve": "reset", "gate": "reset", "pump": "reset", "pump_panel": "reset", "trolley": "clear"}
unreach = []
for d in L["devices"]:
    if d["kind"] not in FAULT_ACTION:
        continue
    takers = SY["tickets"]["actions"][FAULT_ACTION[d["kind"]]]["takers"]
    if d["id"] == "gate_outfall":
        takers = [SY["water"]["outfall"]["fault"]["taker"]]
    ca = d.get("confirm_at")
    if not ca or ca not in anchors:
        unreach.append((d["id"], "no confirm_at"))
        continue
    p = anchors[ca]
    if not any(reaches(rid, e, p) for rid, e in SY["roster"].items() if not rid.startswith("_") and
               {"delivery": "delivery"}.get(e["type"], e["type"]) in takers):
        unreach.append((d["id"], ca))
check("every_system_device_has_a_reachable_confirm_point", not unreach, unreach)
def wall_between(e, p, r=0.3):
    """The robot steps off its graph from the nearest point of it to p: nothing solid may stand on that step."""
    if e["type"] == "dog":
        segs = []
        for lid in e["lines"]:
            ln = L["nav"]["dog_lines"][lid]
            pts = ln["pts"] + ([ln["pts"][0]] if ln["loop"] else [])
            segs += [((a[0], a[1]), (b[0], b[1])) for a, b in zip(pts, pts[1:])]
    else:
        g = L["nav"]["care"]
        segs = [((g["nodes"][i][0], g["nodes"][i][2]), (g["nodes"][j][0], g["nodes"][j][2])) for i, j in g["edges"]]
    best = None
    for a, b in segs:
        dx, dz = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[2] - a[1]) * dz) / max(dx * dx + dz * dz, 1e-9)))
        q = (a[0] + dx * t, a[1] + dz * t)
        d = math.hypot(p[0] - q[0], p[2] - q[1])
        if best is None or d < best[0]:
            best = (d, q)
    a, b = best[1], (p[0], p[2])
    for ent in L["entities"]:
        if not isinstance(ent.get("collide"), dict):
            continue
        items = [ent["pos"] + ent["size"]] if ent.get("type") == "box" else (ent.get("items", []) if ent.get("type") == "boxes" else [])
        for it in items:
            if it[1] + it[4] / 2 < GY0 + 0.15 or it[1] - it[4] / 2 > GY0 + 1.0:
                continue
            x0, x1, z0, z1 = it[0] - it[3] / 2 - r, it[0] + it[3] / 2 + r, it[2] - it[5] / 2 - r, it[2] + it[5] / 2 + r
            t0, t1 = 0.0, 1.0
            hit = True
            for (s0, d, lo, hi) in ((a[0], b[0] - a[0], x0, x1), (a[1], b[1] - a[1], z0, z1)):
                if abs(d) < 1e-9:
                    if s0 < lo or s0 > hi:
                        hit = False
                    continue
                u0, u1 = sorted(((lo - s0) / d, (hi - s0) / d))
                t0, t1 = max(t0, u0), min(t1, u1)
            if hit and t0 <= t1:
                return True
    return False


GY0 = L["meta"]["ground_y"]
# lane G: every wait point the predictor writes is reachable by a robot that takes `wait` (care: its area + nav.wait_at)
WA = L["nav"].get("wait_at", {})
wait_takers = SY["tickets"]["actions"]["wait"]["takers"]
unwait = []
for tg, ks in L["v2"]["predict"]["routes"].items():
    for kind, rt in ks.items():
        if not rt.get("wait_at"):
            continue
        p = anchors[rt["wait_at"]]
        who = [rid for rid, e in SY["roster"].items() if not rid.startswith("_") and e["type"] in wait_takers
               and reaches(rid, dict(e, area=e.get("area", []) + ([zone_of_pt(p)] if rt["wait_at"] in WA.get(rid, []) else [])), p)
               and not wall_between(e, p)]
        print("  wait %-20s %s" % (rt["wait_at"], ", ".join(who) or "-"))
        if not who:
            unwait.append(rt["wait_at"])
check("every_wait_point_reachable_by_a_wait_taker", not unwait, unwait)
navc = {k: (len(v["ids"]) if isinstance(v, dict) and "ids" in v else None) for k, v in L["nav"].items() if k in ("care", "cleaner")}
navc["dog_lines"] = {k: len(v["pts"]) for k, v in L["nav"]["dog_lines"].items()}
navc["cart_loop"] = len(L["nav"]["cart"]["loop"])
print("  nav graphs (nodes):", navc)

print("VALIDATE CH8: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
sys.exit(0 if fails == 0 else 1)
