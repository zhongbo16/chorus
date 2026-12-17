# North shore 2.0, step C, lane E: the plant predictor's wiring data. exec'd by gen_layout_ch8.py after the other v2
# modules (shares their globals). Writes layout.json v2.predict:
#   entries  every graph edge that enters a target, tagged door / over / under (the DESIGN_V2 §4 table; the other
#            edges into a target are tagged by the way she must have come to reach their far side)
#   routes   per target and kind: the zones it passes, the points it passes (portals), the doors and openers on it,
#            the objects a terminal ticket or a device can prepare it with, and the wait_at anchor
#   printers which target each zone-entrance printer prints for (the first not yet entered in its list)
#   exit     the two ways out that are not doors (the zone step that means "she left that way") and where the second
#            care worker waits
# Anchors: wait_<target>_<kind>, exit_ladder, podium_hatch_top, exit_wait_over, exit_wait_under.
# One care-nav node (pl_w) is appended so a care worker can wait at the top of the pump-house ladder.

_T = GRAPH["targets"]                      # target -> zone
_TABLE = GRAPH["table"]
_EDGES = GRAPH["edges"]


def _edge(a, b):
    out = []
    for e in _EDGES:
        if {e["from"], e["to"]} == {a, b}:
            out.append(e)
    return out


# ------------------------------------------------------------------ entries
_EXTRA_KIND = {
    ("plant", "lng"): "over", ("plant", "tunnel"): "over", ("plant", "dock"): "door", ("plant", "tower_walk"): "over",
    ("turbine", "switchgear"): "door",
    ("compute", "dock"): "door", ("compute", "room"): "door",
}
P_ENTRIES = []
for tgt, tz in _T.items():
    last = {}
    for kind, zs in _TABLE[tgt].items():
        last[zs[-2]] = kind
    for e in _EDGES:
        for a, b in ((e["from"], e["to"]), (e["to"], e["from"])):
            if b != tz or a == tz:
                continue
            kind = last.get(a) or _EXTRA_KIND.get((tgt, a))
            if kind is None:          # only reachable from inside the target already: never a first entry
                kind = "door"
            P_ENTRIES.append({"target": tgt, "from": a, "to": b, "kind": kind, "pos": e["pos"]})

# ------------------------------------------------------------------ the exit's three kinds
_EX_ZONES = {"door": ["hall"], "over": ["hall", "hall_loft", "compute_roof"], "under": ["hall", "hall_pit", "tunnel"]}
P_EXIT = {"over": {"from": "hall_loft", "to": "compute_roof"}, "under": {"from": "hall_pit", "to": "tunnel"},
          "doors": {"L": exits["L"]["door"], "R": exits["R"]["door"]}}

# ------------------------------------------------------------------ wait anchors (ground floor, within reach of a care node or a dog line)
anchor("wait_plant_door", (9.2, GY, -238.8))
anchor("wait_plant_over", (21.0, GY, -238.8))
anchor("wait_plant_under", (-22.4, GY, -260.2))          # the top of the pump-house ladder: nothing can go down
anchor("wait_turbine_door", (10.0, GY, -293.4))
anchor("wait_turbine_over", (39.4, GY, -321.4))          # where the crane-walk stair meets the floor
anchor("wait_turbine_under", (-4.0, GY, -308.8))         # beside the pit hatch (no robot reaches it)
anchor("wait_compute_door", (10.0, GY, -338.6))
anchor("wait_compute_over", (-16.6, GY, -350.2))         # the foot of the shaft
anchor("wait_compute_under", (-8.0, GY, -341.8))         # by the first floor tile
anchor("wait_hall_door", (10.0, GY, -382.0))
anchor("wait_hall_over", (2.0, GY, -446.6))              # the foot of the ladder behind the screen (no robot reaches it)
anchor("wait_hall_under", (13.6, GY, -413.8))            # the podium hatch (no robot reaches it)
anchor("exit_ladder", (2.0, GY + 1.2, -448.4))
anchor("podium_hatch_top", (13.6, GY + 0.2, -416.4))
anchor("exit_wait_over", (27.5, CR_Y, -356.6))           # at the foot of the stair from the loft door, on the compute roof
anchor("exit_wait_under", (45.6, BY, -420.25))           # behind the pit's tunnel door

# a care worker reaches the pump-house ladder: one node west of the yard's south walk, between the tower rows
_pl = (-21.0, -260.0)
_NAV_C = NAV["care"]
if "pl_w" not in _NAV_C["ids"]:
    _NAV_C["ids"].append("pl_w")
    _NAV_C["nodes"].append(g2(*_pl))
    _NAV_C["edges"].append([_NAV_C["ids"].index("y_b"), len(_NAV_C["ids"]) - 1])
_a, _b = _NAV_C["nodes"][_NAV_C["ids"].index("y_b")], _NAV_C["nodes"][-1]
_bad = nav_blocked((_a[0], _a[2]), (_b[0], _b[2]), NAV["radius"]["care"])
print("  predict: care edge y_b -> pl_w blocked by", _bad if _bad else "nothing")

# ------------------------------------------------------------------ objects that prepare a route (terminal tickets, devices)
_WRITE_ZONES = {z["id"] for z in V2["writing"]["zones"]}
_OBJ_KINDS = set(V2["writing"]["object_kinds"])
_EXTRA_OBJ = {
    ("turbine", "door"): ["med", "turbine_c"],
    ("compute", "door"): ["turbine_a"],
    ("hall", "door"): ["compute_b"],
    ("exit", "door"): ["breaker_door"],
}


def _objects(tgt, kind, zs):
    mid = zs[1:-1] if tgt != "exit" else zs[1:]
    out = []
    for d in DEVICES:
        if d["zone"] in mid and (d["kind"] in _OBJ_KINDS):
            out.append(d["id"])
    for z in mid:
        if z in _WRITE_ZONES:
            out.append(z)
    out += _EXTRA_OBJ.get((tgt, kind), [])
    return sorted(set(out))


def _portals(zs):
    pts = []
    for a, b in zip(zs, zs[1:]):
        es = _edge(a, b)
        pts += [e["pos"] for e in es]
    return pts


_OPEN_BY_PAIR = {}
for l in LADDERS:
    if l["opener"]:
        _OPEN_BY_PAIR.setdefault(frozenset(l["zones"]), []).append(l["opener"])
_OPEN_BY_PAIR.setdefault(frozenset(["compute_roof", "hall_loft"]), []).append("door_loft")


def _gates(zs):
    g = []
    for a, b in zip(zs, zs[1:]):
        ops = _OPEN_BY_PAIR.get(frozenset([a, b]))
        if ops:
            g.append(sorted(set(ops)))
    return g


def _doors(pts):
    out = []
    for d in DOORS:
        for p in pts:
            if abs(d["pos"][0] - p[0]) < 2.5 and abs(d["pos"][2] - p[2]) < 2.5 and abs(d["pos"][1] - p[1]) < 1.0:
                out.append(d["id"])
    return sorted(set(out))


P_ROUTES = {}
for tgt in list(_T) + ["exit"]:
    P_ROUTES[tgt] = {}
    for kind in ("door", "over", "under"):
        zs = _TABLE[tgt][kind] if tgt != "exit" else _EX_ZONES[kind]
        if tgt != "exit":
            ent = [e["pos"] for e in P_ENTRIES if e["target"] == tgt and e["kind"] == kind and e["from"] == zs[-2]]
        elif kind == "door":
            ent = [exits["L"]["door"], exits["R"]["door"]]
        else:
            ent = [e["pos"] for e in _edge(P_EXIT[kind]["from"], P_EXIT[kind]["to"])]
        pts = _portals(zs) + (ent if tgt == "exit" and kind == "door" else [])
        P_ROUTES[tgt][kind] = {"zones": zs, "entrance": ent, "portals": pts, "doors": _doors(pts), "gates": _gates(zs),
                               "objects": _objects(tgt, kind, zs), "wait_at": ("wait_%s_%s" % (tgt, kind)) if tgt != "exit" else ""}

P_PRINTERS = {
    "printer_gallery": ["plant"], "printer_visitor": ["plant"],
    "printer_yard": ["turbine"], "printer_lng": ["turbine"], "printer_switchgear": ["turbine"], "printer_tunnel": ["turbine", "compute", "hall"],
    "printer_turbine": ["compute"], "printer_dock": ["compute"], "printer_dockside": ["compute"],
    "printer_compute": ["hall"], "printer_hall_loft": ["hall", "exit"],
    "printer_hall_door": ["exit"], "printer_hall_pit": ["exit"],
}

V2["predict"] = {"entries": P_ENTRIES, "routes": P_ROUTES, "printers": P_PRINTERS, "v7_printer": "printer_pump",
                 "exit": {"over": P_EXIT["over"], "under": P_EXIT["under"], "wait_over": "exit_wait_over", "wait_under": "exit_wait_under"},
                 "exit_ways": ["hatch_podium", "door_loft"]}
