# North shore 2.0, step 6B2, lane C: the guide's tour and the new crabs in the intake channel. exec'd by
# gen_layout_ch8.py after the other v2 modules (shares their globals). Writes layout.json v2.escort and v2.crabs.
#   v2.escort.line   the green line the guide walks: her post -> the tower yard by the product-water meter and the tap
#                    -> the viewing window in the turbine hall's south wall -> back -> through the visitor centre -> the
#                    apron -> back to her post. Each stop of story v2.escort.stops is the index of its point on the line.
#   painted          the stretches of the line that the old green line (gen_layout_ch8.py) did not cover
#   v2.crabs         two wall patrols north of the intake gate (east and west wet wall), and the sump at the channel's
#                    north end where they hide when the water is gone
# The walls are the channel's inside faces (CHX0 / CHX1; the water box itself runs under the west wall).
# Anchors: tour_yard moves beside the meter (the guide talks where she can see it), intake_ladder_top (the report's
# waiting point: the top of the pump-house ladder, beside the care node pl_w).

_ESC_Y = GY
anchor("tour_yard", (34.4, GY + 1.6, -246.6))
anchor("intake_ladder_top", anchors["wait_plant_under"])

_POST = (anchors["guide_robot"][0], anchors["guide_robot"][2])
_LINE = [
    _POST, (21.0, -230.5), (21.0, -237.6), (21.0, -244.0), (30.0, -245.0),
    (34.4, -246.6),                                     # tour_yard
    (30.0, -245.0), (30.0, -280.0), (10.0, -282.0), (10.0, -287.0),
    (11.5, -288.0),                                     # tour_window
    (10.0, -287.0), (10.0, -282.0), (30.0, -280.0), (30.0, -245.0), (21.0, -244.0), (21.0, -237.6), (21.0, -229.5),
    (21.0, -223.0), (40.0, -223.0),
    (40.0, -224.0),                                     # tour_apron
    (40.0, -223.0), (21.0, -223.0),
    (21.0, -229.5),                                     # tour_end
    _POST,
]
_STOPS = {}
_from = 0
for _sid in ("tour_yard", "tour_window", "tour_apron", "tour_end"):     # in story order, each after the one before
    _a = anchors[_sid]
    for _i, _p in enumerate(_LINE):
        if _i > _from and abs(_p[0] - _a[0]) < 0.01 and abs(_p[1] - _a[2]) < 0.01:
            _from = _i
            _STOPS[_sid] = _i
            break
assert len(_STOPS) == 4, _STOPS

# paint the stretches the old line does not cover (the old one: gallery exit -> yard -> turbine door)
_PAINT = [[_POST, (21.0, -230.5), (21.0, -237.6), (21.0, -244.0)],
          [(30.0, -245.0), (34.4, -246.6)],
          [(10.0, -287.0), (11.5, -288.0)],
          [(21.0, -229.5), (21.0, -223.0), (40.0, -223.0), (40.0, -224.0)]]
for _seg in _PAINT:
    entities.append({"type": "floor_line", "pts": [r3((x, GY + 0.014, z)) for x, z in _seg], "w": 0.22, "mat": "green_line"})

_ESC_BAD = []
for _a, _b in zip(_LINE, _LINE[1:]):
    for _hit in nav_blocked(_a, _b, 0.25):
        if _hit not in _ESC_BAD:
            _ESC_BAD.append(_hit)
print("  escort: tour line %d points, %.0f m, blocked by %s" % (len(_LINE), sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(_LINE, _LINE[1:])),
                                                                 _ESC_BAD if _ESC_BAD else "nothing"))

V2["escort"] = {"line": [[R(x), R(_ESC_Y), R(z)] for x, z in _LINE], "stops": _STOPS}

# ------------------------------------------------------------------ the new crabs (intake channel, north of the gate)
_CW = None
for _w in WATER:
    if _w["id"] == "intake_north":
        _CW = _w
_CZ0, _CZ1 = _CW["z1"] - 2.0, _CW["z0"] + 1.5              # gate side .. north end
_SUMP = (R((CHX0 + CHX1) / 2), R(_CW["floor"] - 0.25), R(_CW["z0"] + 0.9))
entities.append({"type": "box", "pos": [_SUMP[0], R(_CW["floor"] + 0.015), _SUMP[2]], "size": [1.4, 0.03, 1.2], "mat": "grating", "temp_c": 29.0,
                 "zone": "intake"})       # the sump's grate (not ab(): a later module rebinds ent)
V2["crabs"] = {
    "channel": {"x0": CHX0, "x1": CHX1, "z0": _CW["z0"], "z1": _CW["z1"], "floor": _CW["floor"], "water": _CW["id"]},
    "sump": list(_SUMP),
    "walls": [{"x": R(CHX0 + 0.12), "yaw": R(math.pi / 2, 4), "z": [R(_CZ0), R(_CZ1)]},
              {"x": R(CHX1 - 0.12), "yaw": R(-math.pi / 2, 4), "z": [R(_CZ1 + 4.0), R(_CZ0 - 3.0)]}],
}
