# North shore 2.0, step B part 2, lane A (写): what the ticket terminal and the marker signs need from the layout.
# exec'd by gen_layout_ch8.py after gen_v2b.py (shares its globals). Rule numbers live in systems.json `signs`.

# every blank plate: the texts it may carry (gate_open only on the pump-house plate) and the object a ticket must
# name to match it (its zone)
for d in DEVICES:
    if d["kind"] != "sign_slot":
        continue
    d["texts"] = ["gate_open", "closed", "detour"] if d["zone"] == "pump_house" else ["detour", "closed", "visitor"]
    d["object"] = d["zone"]

_slot_zones = []
for d in DEVICES:
    if d["kind"] == "sign_slot" and d["zone"] not in [z["id"] for z in _slot_zones]:
        _slot_zones.append({"id": d["zone"], "at": [d["pos"][0], d["pos"][1], d["pos"][2]]})

V2["writing"] = {
    # the composer's objects: devices of these kinds, the quadrupeds' lines, and these zones
    "object_kinds": ["valve", "breaker", "gate", "pump", "trolley"],
    "zones": [{"id": "visitor", "at": [21.0, GY, -229.5]}] + _slot_zones,
    # R-09 v7 lies on the pump casing by the pump-house plate; it climbs the channel's east wall and walks its top
    # to the intake gate's handwheel
    "crab_v7": {
        "home": [-16.2, BY + 0.05, -257.2], "yaw": 0.0,
        "path": [[-16.2, BY + 0.05, -257.2], [-11.3, BY + 0.05, -255.6], [-10.75, BY + 0.05, -254.6],
                 [-10.65, GY + 0.02, -253.6], [-10.65, GY + 0.02, -216.0], [-10.75, GY + 0.02, -214.9]],
    },
}
