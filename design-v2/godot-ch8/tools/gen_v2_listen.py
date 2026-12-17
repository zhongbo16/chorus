# North shore 2.0, step B part 2, lane B (听 / 仿): clamp points and the hot-water dispenser's tap. exec'd by
# gen_layout_ch8.py after gen_v2b.py (shares its globals). Anchors: listen_dock_<bay> (the charger cables in the dock),
# listen_feeder_<terminal id> (each terminal's feeder), imitate_dispenser (the visitor centre's hot water). The rail
# feeder on the ramp waits for the pods.

for k in range(5):
    x = -32.0 + k * 2.6
    # the charger's cable climbs from its top to the tray under the roof; the clamp point is just above the charger
    pipe("dock", (x + 0.22, GY + 1.6, -373.62), (x + 0.22, GY + 4.15, -373.62), 0.025, "cable", 30, flanges=99.0)
    anchor("listen_dock_%d" % k, (x + 0.22, GY + 1.85, -373.62))

for d in list(DEVICES):
    if d["kind"] != "terminal":
        continue
    px, py, pz = d["pos"]
    yaw = d["yaw"]
    c, s = math.cos(yaw), math.sin(yaw)
    lx, lz = 0.31, 0.1                       # right side, toward the back of the cabinet
    fx, fz = px + lx * c + lz * s, pz - lx * s + lz * c
    pipe(d["zone"], (fx, py, fz), (fx, py + 1.0, fz), 0.03, "cable", 30, flanges=99.0)
    anchor("listen_feeder_" + d["id"], (fx, py + 0.8, fz))

anchor("imitate_dispenser", (27.2, GY + 1.0, -226.0))
