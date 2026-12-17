extends Node3D
## 6B2 lane C: the new-version crabs in the intake channel, north of the gate. Each clings to one wet wall at the
## waterline and walks it back and forth (layout v2.crabs.walls). One that sees her within see_range_m (and in line of
## sight) reports: a care_visit ticket at intake_ladder_top (a care worker walks to the top of the pump-house ladder);
## the first sighting plays v2.crabs.new_first, each report v2.crabs.new_report. When the water north of the gate is
## below retreat_below_level_m (she closed the gate) they go down into the sump at the channel's north end and see
## nothing until the water is back. They never leave the channel. Numbers: systems.json `crabs`. The old v7 crab in the
## pump house is scripts/signs.gd.

var main
var Y: Dictionary
var C: Dictionary              # layout v2.crabs
var crabs: Array = []          # {node, wall, u, dir, state (patrol / down / sump / up), sees, up_to}
var report = null              # the open report ticket
var reports := 0               # tests
var sightings := 0
var outside := 0               # frames any crab stood outside the channel (tests)
var outside_note := ""
var sump := Vector3.ZERO


func setup(m):
	main = m
	Y = m.Y.crabs
	C = m.L.v2.crabs
	sump = Vector3(float(C.sump[0]), float(C.sump[1]), float(C.sump[2]))
	for k in mini(int(Y.new_count), C.walls.size()):
		var n := build(k)
		var c := {"node": n, "wall": C.walls[k], "u": 0.0, "dir": 1.0, "state": "patrol", "sees": false, "up_to": Vector3.ZERO}
		crabs.append(c)
		place(c, wall_point(c, 0.0), Vector3(0, 0, float(c.wall.z[1]) - float(c.wall.z[0])))


func build(k: int) -> Node3D:
	var R = main.robots
	var n := Node3D.new()
	n.name = "crab_new_%d" % (k + 1)
	add_child(n)
	var shell: StandardMaterial3D = R.mat(Color(0.62, 0.64, 0.62), 0.45, 0.35)
	var body: MeshInstance3D = R.part(n, R.sphere(0.17), shell, Vector3(0, 0.1, 0), 30.0)
	body.scale = Vector3(1.3, 0.5, 1.05)
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		var z := (float(i % 3) - 1.0) * 0.1
		R.part(n, R.box(0.17, 0.025, 0.025), shell, Vector3(side * 0.25, 0.05, z), 30.0, Vector3(0, 0, side * 0.5))
	var eye: StandardMaterial3D = R.eye_material(R.EYE_AMBER)
	R.part(n, R.sphere(0.02), eye, Vector3(-0.05, 0.18, 0.14), 33.0)
	R.part(n, R.sphere(0.02), eye, Vector3(0.05, 0.18, 0.14), 33.0)
	return n


func level() -> float:
	return float(main.systems.gates.intake.level)


func water_y() -> float:
	return float(C.channel.floor) + level()


func wall_point(c: Dictionary, u: float) -> Vector3:
	var W: Dictionary = c.wall
	var y := maxf(float(C.channel.floor) + 0.1, water_y() - 0.08)
	return Vector3(float(W.x), y, lerpf(float(W.z[0]), float(W.z[1]), u))


func wall_len(c: Dictionary) -> float:
	return absf(float(c.wall.z[1]) - float(c.wall.z[0]))


## Pose: on the wall the belly faces the wall; in the sump it lies flat.
func place(c: Dictionary, p: Vector3, fwd: Vector3):
	var n: Node3D = c.node
	n.position = p
	var up := Vector3.UP
	if c.state in ["patrol", "up"] or (c.state == "down" and p.y > sump.y + 0.6):
		up = Vector3(1, 0, 0) if float(c.wall.x) < sump.x else Vector3(-1, 0, 0)
	var f := fwd - up * fwd.dot(up)
	if f.length() < 1e-3:
		f = Vector3(0, 0, -1) - up * up.z
	f = f.normalized()
	n.basis = Basis(up.cross(f).normalized(), up, f)


func eye(c: Dictionary) -> Vector3:
	return c.node.position + c.node.basis.y * 0.25


func can_see(c: Dictionary) -> bool:
	if c.state != "patrol" or main.free_mode or main.player.flying:
		return false
	var chest: Vector3 = main.player.chest_pos()
	var e := eye(c)
	if e.distance_to(chest) > float(Y.see_range_m):
		return false
	return not main.segment_blocked(e, chest)


func inside(p: Vector3) -> bool:
	var ch: Dictionary = C.channel
	return p.x >= float(ch.x0) - 0.05 and p.x <= float(ch.x1) + 0.05 and p.z >= float(ch.z0) - 0.05 and p.z <= float(ch.z1) + 0.05 \
		and p.y >= sump.y - 0.3 and p.y <= float(ch.floor) + float(main.Y.water.intake.level_open_m) + 0.3


func tick(dt: float):
	var low: bool = level() < float(Y.retreat_below_level_m)
	for c in crabs:
		var n: Node3D = c.node
		match c.state:
			"patrol":
				if low:
					c.state = "down"
				else:
					c.u += c.dir * float(Y.patrol_speed_mps) * dt / maxf(wall_len(c), 0.1)
					if c.u >= 1.0 or c.u <= 0.0:
						c.u = clampf(c.u, 0.0, 1.0)
						c.dir = -c.dir
					var z_dir: float = (float(c.wall.z[1]) - float(c.wall.z[0])) * float(c.dir)
					place(c, wall_point(c, c.u), Vector3(0, 0, z_dir))
			"down":
				var d: Vector3 = sump - n.position
				var st := float(Y.retreat_speed_mps) * dt
				if d.length() <= st:
					c.state = "sump"
					place(c, sump, Vector3(0, 0, -1))
				else:
					place(c, n.position + d.normalized() * st, d)
			"sump":
				if not low:
					c.state = "up"
					# back up to the nearest end of its wall
					var zs: Array = c.wall.z
					c.u = 0.0 if absf(float(zs[0]) - sump.z) < absf(float(zs[1]) - sump.z) else 1.0
					c.dir = 1.0 if c.u == 0.0 else -1.0
			"up":
				if low:
					c.state = "down"
				else:
					var q := wall_point(c, c.u)
					var d: Vector3 = q - n.position
					var st := float(Y.retreat_speed_mps) * dt
					if d.length() <= st:
						c.state = "patrol"
						place(c, q, Vector3(0, 0, -1))
					else:
						place(c, n.position + d.normalized() * st, d)
		if not inside(n.position):
			outside += 1
			outside_note = "%s at %s (%s)" % [n.name, str(n.position), c.state]
		var sees := can_see(c)
		if sees and not c.sees:
			seen(c)
		c.sees = sees


func seen(_c: Dictionary):
	sightings += 1
	main.systems.first("crabs_new_first", main.S.v2.crabs.new_first)
	var bus = main.systems.bus
	if report != null and bus.is_open(report):
		return
	var R: Dictionary = Y.report
	report = main.systems.open_ticket("robot", "crabs_intake", R.action, "visitor", int(R.priority), main.systems.pos_of(R.at), {"about": "player"})
	reports += 1
	if not main.free_mode:
		main.runner.run(main.S.v2.crabs.new_report)
