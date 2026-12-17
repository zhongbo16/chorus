# North shore 2.0, lane G: every wait point the predictor writes can be guarded. exec'd by gen_layout_ch8.py after
# gen_v2_predict.py (shares its globals). Robots still never use ladders, hatches, crawl spaces or water: a wait point
# is where a route arrives on a floor they can walk.
#  - the yard's care worker gets a spur of nodes: through the turbine hall's door aisle to the pit hatch and to the foot
#    of the crane-walk stair (the quadruped's line there runs behind the switchgear wall), on through
#    the compute hall to the rehearsal hall, round the west of the risers to the foot of the screen ladder, and into the
#    risers' inner floor beside the podium hatch;
#  - layout.json nav.wait_at: the wait points a care worker may take a `wait` ticket for outside its usual area (the
#    ones no quadruped can reach; it does not patrol there and takes no other ticket there);
# The spur hangs off one node (y_d) and has no loops back into the yard, so the care workers' patrols do not change.

_NC = NAV["care"]
_SPUR = [  # (id, x, z, joined to)
    ("w_t0", 10.0, -296.5, "y_d"),       # inside the turbine hall's door
    ("w_t1", -4.0, -296.5, "w_t0"),      # west along the intake aisle
    ("w_t2", -4.0, -306.6, "w_t1"),      # beside the pit hatch, on the floor
    ("w_t3", 16.0, -296.5, "w_t0"),      # east along the intake aisle
    ("w_t4", 16.0, -322.0, "w_t3"),      # south of the turbines
    ("w_t5", 37.0, -321.6, "w_t4"),      # the foot of the crane-walk stair
    ("w_tc", 7.5, -331.0, "w_t0"),       # up the door aisle, west of the balance console
    ("w_tn", 10.0, -333.0, "w_tc"),      # the north door
    ("w_hc", 10.0, -406.0, "w_tn"),      # through the compute hall into the risers' inner floor
    ("w_hp", 13.6, -411.8, "w_hc"),      # beside the podium hatch
    ("w_hw", -25.0, -392.0, "w_hc"),     # west of the risers
    ("w_hn", -25.0, -446.6, "w_hw"),     # the strip north of the risers
    ("w_hs", 0.4, -446.6, "w_hn"),       # the foot of the ladder behind the screen
]
for (nid, x, z, j) in _SPUR:
    if nid in _NC["ids"]:
        continue
    _NC["ids"].append(nid)
    _NC["nodes"].append(g2(x, z))
    _NC["edges"].append([_NC["ids"].index(j), len(_NC["ids"]) - 1])
NAV["wait_at"] = {"care_yard": ["wait_turbine_over", "wait_turbine_under", "wait_hall_over", "wait_hall_under"]}

# the risers and the consoles stand on the floor as bodies scripts/layout.gd builds; nav_blocked sees boxes only
_RIS = [t for e in entities if e.get("type") == "risers" for t in e["tiers"]]
_CONS = [e["pos"] for e in entities if e.get("type") == "console"]
_POD = [e for e in entities if e.get("type") == "podium"]


def _riser_hit(a, b, r):
    hits = []
    for p in _CONS:
        if seg_box(a, b, p[0] - 1.1 - r, p[0] + 1.1 + r, p[2] - 0.4 - r, p[2] + 0.4 + r):
            hits.append(("console", p))
    for e in _POD:
        p = e["pos"]
        if seg_box(a, b, p[0] - e["r"] - r, p[0] + e["r"] + r, p[2] - e["r"] - r, p[2] + e["r"] + r):
            hits.append(("podium", p))
    for t in _RIS:
        d = t["depth"]
        for (x0, x1, z0, z1) in ((t["x0"], t["x0"] + d, t["zn"], t["zs"]), (t["x1"] - d, t["x1"], t["zn"], t["zs"]), (t["x0"], t["x1"], t["zn"], t["zn"] + d)):
            if seg_box(a, b, x0 - r, x1 + r, z0 - r, z1 + r):
                hits.append(("tier", t["tier"]))
    return hits


WAIT_NAV_BAD = []
for i, j in _NC["edges"]:
    if not (_NC["ids"][i].startswith("w_") or _NC["ids"][j].startswith("w_")):
        continue
    a, b = _NC["nodes"][i], _NC["nodes"][j]
    for hit in nav_blocked((a[0], a[2]), (b[0], b[2]), NAV["radius"]["care"]) + _riser_hit((a[0], a[2]), (b[0], b[2]), NAV["radius"]["care"]):
        WAIT_NAV_BAD.append((_NC["ids"][i], _NC["ids"][j], hit))
for b in WAIT_NAV_BAD:
    print("  waits: care edge blocked:", b)
