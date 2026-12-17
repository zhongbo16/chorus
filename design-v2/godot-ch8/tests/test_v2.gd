extends "res://tests/test_ch8.gd"
## 北岸 2.0 step A (`-- --test --v2=free|normal`), each in its own fresh game.
## The walker is real: it holds W (C to crouch, E to mount and to open, W/S on ladders) and steers the actual body
## through the real controller toward the waypoints in layout.json `routes`. No teleports inside a route. A leg fails on
## a stall (no progress for 2.5 s), a timeout, or a fall (the fall rescue fired); it prints where.
##  free:   all twelve routes (4 targets x door/over/under) in 创造模式, floor probes, devices, the model, visibility, map
##  normal: the three ways into the plant in a real game, the marks, the safe room, the compute commit, the exit locks

var mode := "free"
var route_log: Array = []


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 8.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--v2="):
			mode = a.substr(5)
	await get_tree().process_frame
	if mode == "free":
		await free_suite()
	elif mode == "b1":
		await b1_suite()
	elif mode == "b1free":
		await b1_free_suite()
	else:
		await normal_suite()
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


func tag(n: String) -> String:
	return "v2_%s_%s" % [mode, n]


# ================================================================ the walker
func pos() -> Vector3:
	return M.player.body.position


func steer(x: float, z: float):
	var b := pos()
	M.player.body.rotation.y = atan2(-(x - b.x), -(z - b.z))


func release_all():
	for k in [KEY_W, KEY_S, KEY_C, KEY_SHIFT, KEY_E]:
		press(k, false)


func go(x: float, z: float, flag := "") -> String:
	var b := pos()
	var d0 := Vector2(x - b.x, z - b.z).length()
	var timeout := d0 / (1.2 if flag == "c" else 2.4) + 10.0
	var t := 0.0
	var best := d0
	var best_t := 0.0
	var r0: int = M.plant.rescues
	if flag == "c":
		press(KEY_C, true)
	if flag == "r":
		press(KEY_SHIFT, true)
	press(KEY_W, true)
	var err := ""
	while true:
		b = pos()
		var d := Vector2(x - b.x, z - b.z).length()
		if d < 0.3:
			break
		if M.plant.rescues != r0:
			err = "fell at %s (rescued)" % str(b)
			break
		if d < best - 0.05:
			best = d
			best_t = t
		if t - best_t > 2.5:
			err = "stalled at %s, %.1f m short" % [str(b), d]
			break
		if t > timeout:
			err = "timeout at %s, %.1f m short" % [str(b), d]
			break
		steer(x, z)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	press(KEY_W, false)
	await frames(3)
	if flag != "c":
		press(KEY_C, false)
	press(KEY_SHIFT, false)
	return err


func face_at(p: Vector3):
	M.player.face(p)


func ladder_op(id: String, dir: String) -> String:
	var l: Dictionary = M.plant.ladders[id]
	var r0: int = M.plant.rescues
	for attempt in 3:
		press(KEY_C, false)
		face_at(Vector3(float(l.x), pos().y + 1.2, float(l.z)))
		await frames(2)
		var tg = M.interact.pick()
		if tg != null and tg.kind == "opener":
			var e2: String = await open_op(tg.id)
			if e2 != "":
				return e2
			continue
		await tap(KEY_E)
		await frames(2)
		if M.player.ladder != null:
			break
	if M.player.ladder == null or M.player.ladder.id != id:
		return "could not mount ladder %s at %s (target %s; input %s dialogue %s reef %s frozen %s state %s)" % [id, str(pos()), str(M.interact.target),
			M.interact.input_ctx != null, M.dialogue.busy(), M.reef.busy, M.player.frozen, M.game.state]
	var k := KEY_W if dir == "up" else KEY_S
	var h := absf(float(l.y1) - float(l.y0))
	var t := 0.0
	press(k, true)
	var opened := false
	while M.player.ladder != null and t < h / 2.4 + 10.0:
		var L2: Dictionary = M.player.ladder
		if dir == "up" and float(L2.get("ymax", L2.y1)) < float(L2.y1) and pos().y >= float(L2.ymax) - 0.02:
			# the lid is shut above her: hold E on the ladder until it opens
			press(k, false)
			press(KEY_E, true)
			var tt := 0.0
			while not M.plant.openers[L2.opener].open and tt < 3.0:
				await get_tree().physics_frame
				tt += 1.0 / 60.0
			press(KEY_E, false)
			opened = M.plant.openers[L2.opener].open
			if not opened:
				return "lid %s did not open from the ladder (target %s)" % [L2.opener, str(M.interact.target)]
			press(k, true)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	press(k, false)
	await frames(3)
	if M.player.ladder != null:
		return "still on ladder %s at %s" % [id, str(pos())]
	if M.plant.rescues != r0:
		return "fell off ladder %s" % id
	var want: Array = l.top_out if dir == "up" else l.bot_out
	if pos().distance_to(Vector3(float(want[0]), float(want[1]), float(want[2]))) > 0.8:
		return "stepped off %s at %s, expected %s" % [id, str(pos()), str(want)]
	return ""


func open_op(id: String) -> String:
	var O: Dictionary = M.plant.openers[id]
	if O.open:
		return ""
	var p: Vector3 = M.plant.W3(O.d.pos)
	face_at(p)
	await frames(2)
	press(KEY_E, true)
	var t := 0.0
	while not O.open and t < 3.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	press(KEY_E, false)
	await frames(2)
	return "" if O.open else "could not open %s from %s (target %s)" % [id, str(pos()), str(M.interact.target)]


func walk_route(r: Dictionary) -> String:
	release_all()
	var s: Array = r.start
	M.player.place(Vector3(float(s[0]), float(s[1]), float(s[2])), 0.0)
	var first: Array = r.steps[0]
	M.player.face(Vector3(float(first[1]), float(s[1]) + 1.6, float(first[2])))
	await frames(4)
	var t0 := Time.get_ticks_msec()
	for i in r.steps.size():
		var st: Array = r.steps[i]
		var err := ""
		match str(st[0]):
			"go":
				err = await go(float(st[1]), float(st[2]), str(st[3]) if st.size() > 3 else "")
			"ladder":
				err = await ladder_op(str(st[1]), str(st[2]))
			"open":
				err = await open_op(str(st[1]))
		if err != "":
			release_all()
			return "step %d %s: %s" % [i, str(st), err]
	release_all()
	await frames(4)
	var z: String = M.world.zone
	route_log.append("%s %.1fs" % [r.id, (Time.get_ticks_msec() - t0) / 1000.0])
	if z != r.target:
		return "ended in zone '%s' at %s, wanted %s" % [z, str(pos()), r.target]
	return ""


# ================================================================ creative mode
func free_suite():
	await tap(KEY_F)
	await frames(5)
	check(tag("creative_mode"), M.free_mode and M.game.state == "play")
	if M.player.flying:
		M.player.set_flying(false)
	# the sea does not show inside the plant's basements
	var sea_m: ShaderMaterial = M.world.sea.get_surface_override_material(0)
	check(tag("sea_cut_over_basements"), int(sea_m.get_shader_parameter("n_cuts")) >= 8)
	# graph sanity (the validator proves the three edge-disjoint routes; here: every zone id has a node and a name)
	var names_ok := true
	for n in M.L.graph.nodes:
		names_ok = names_ok and M.S.v2.zones.has(n.id) and M.S.v2.layers.has(str(int(n.layer)))
	check(tag("graph_nodes_named"), names_ok and M.L.graph.nodes.size() >= 25)
	# twelve routes, really walked
	var by_target := {}
	for r in M.L.routes:
		var err: String = await walk_route(r)
		check(tag("route_" + r.id), err == "", err)
		if err == "":
			by_target[r.target] = int(by_target.get(r.target, 0)) + 1
	check(tag("three_ways_into_each_target"), by_target.size() == 4 and by_target.values().all(func(v): return v == 3), str(by_target))
	print("  walked: ", ", ".join(route_log))
	await probes()
	await devices_check()
	await model_check()
	await visibility_check()
	await map_check()
	await traversal_extras()


## Floor probe: a grid over every walkable floor; each point must find a floor collider unless it is a declared opening.
func probes():
	var space: PhysicsDirectSpaceState3D = M.player.body.get_world_3d().direct_space_state
	var bad := []
	var n := 0
	for F in M.L.floors:
		var r: Array = F.rect
		var y := float(F.y)
		var x := float(r[0]) + 0.25
		while x <= float(r[1]) - 0.25 + 0.001:
			var z := float(r[2]) + 0.25
			while z <= float(r[3]) - 0.25 + 0.001:
				var skip := false
				for o in F.open:
					if x >= float(o[0]) and x <= float(o[1]) and z >= float(o[2]) and z <= float(o[3]):
						skip = true
				if not skip:
					n += 1
					var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.6, z), Vector3(x, y - 0.35, z))
					q.exclude = [M.player.body.get_rid()]
					var hit: Dictionary = space.intersect_ray(q)
					if hit.is_empty() or float(hit.position.y) < y - 0.2:
						if bad.size() < 12:
							bad.append("%s (%.1f, %.1f, %.1f)" % [F.zone, x, y, z])
						else:
							bad.append("")
				z += 1.0
			x += 1.0
	check(tag("floor_probe"), bad.is_empty(), "%d holes of %d points: %s" % [bad.size(), n, ", ".join(bad.slice(0, 12))])
	print("  floor probe: %d points over %d floors" % [n, M.L.floors.size()])


func devices_check():
	var missing := []
	var mute := []
	for d in M.L.devices:
		var node: Node = M.world.find_child("dev_" + str(d.id), true, false)
		if node == null:
			missing.append(d.id)
			continue
		var pr: String = M.plant.prompt({"kind": "device", "id": d.id})
		var txt: String = M.S.v2x.device_text.get(str(d.kind), "")
		if txt == "" and (M.S.v2.devices.looks.has(str(d.id)) or M.S.v2.devices.looks.has(str(d.kind)) or str(d.kind) in ["breaker", "valve", "gate", "pump", "trolley"]):
			txt = "ok"
		if pr == "" or txt == "" or not M.L.anchors.has("dev_" + str(d.id)):
			mute.append(d.id)
	check(tag("devices_exist_with_look_prompts"), missing.is_empty() and mute.is_empty() and M.L.devices.size() >= 40, "missing %s mute %s" % [missing, mute])
	# and a real pick: stand by each and look at it
	var unpicked := []
	for d in M.L.devices:
		var a: Vector3 = M.anchor("dev_" + str(d.id))
		var ok := false
		for off in [Vector3(0, 0, 1.0), Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, -1.0)]:
			var feet := Vector3(a.x + off.x, a.y - 1.2, a.z + off.z)
			M.player.place(feet, 0.0)
			M.player.face(a)
			await frames(2)
			var t = M.interact.pick()
			if t != null and t.kind == "device" and t.id == d.id:
				ok = true
				break
		if not ok:
			unpicked.append("%s->%s" % [d.id, str(M.interact.pick().get("id", "")) if M.interact.pick() != null else "null"])
	check(tag("devices_pickable"), unpicked.is_empty(), str(unpicked))
	var kinds := {}
	for d in M.L.devices:
		kinds[str(d.kind)] = int(kinds.get(str(d.kind), 0)) + 1
	print("  devices: ", kinds, "  lit areas ", M.L.v2.lit_areas.size())


func model_check():
	var a: Vector3 = M.anchor("model_m_intake")
	M.player.place(Vector3(a.x, 0.65, a.z + 0.8), 0.0)
	M.player.face(a)
	await frames(3)
	var lit_ok := true
	var said_ok := true
	for b in M.S.v2.model.buttons:
		var ba: Vector3 = M.anchor("model_" + b.id)
		M.player.place(Vector3(ba.x, 0.65, ba.z + 0.75), 0.0)
		M.player.face(ba)
		await frames(3)
		var t = M.interact.pick()
		if t == null or t.kind != "model" or t.id != b.id:
			lit_ok = false
			print("  model button %s not picked: %s" % [b.id, str(t)])
			continue
		var n0: int = M.runner.said.size()
		await tap(KEY_E)
		await frames(4)
		await until(func(): return not M.runner.busy(), 20.0)
		for mi in M.plant.model_parts.get(b.id, []):
			lit_ok = lit_ok and (mi.get_surface_override_material(0) as StandardMaterial3D).emission_enabled
		lit_ok = lit_ok and M.plant.model_parts.has(b.id)
		var said: Array = M.runner.said_since(n0)
		var line: String = b.say[0][2]
		if not said.has(line):
			print("  model %s said %s" % [b.id, said])
		said_ok = said_ok and said.has(line)
	check(tag("model_buttons_light_and_speak"), lit_ok and said_ok, "lit %s said %s" % [lit_ok, said_ok])
	var nb: Vector3 = M.anchor("visitor_model_north")
	M.player.place(Vector3(nb.x, 0.65, nb.z - 0.9), 0.0)
	M.player.face(nb)
	await frames(3)
	var n1: int = M.runner.said.size()
	var t2 = M.interact.pick()
	await tap(KEY_E)
	await until(func(): return M.runner.said_since(n1).has(M.S.v2.model.north_blank[0][2]), 15.0)
	check(tag("model_north_blank"), t2 != null and t2.id == "v2_model_missing" and M.runner.said_since(n1).has(M.S.v2.model.north_blank[0][2]), str(t2))


func visibility_check():
	M.player.place(M.plant.W3(M.L.graph.nodes.filter(func(n): return n.id == "hall_pit")[0].spawn), 0.0)
	await frames(4)
	var near_on: bool = M.world.zone_nodes["tunnel"].visible and M.world.zone_nodes["hall_pit"].visible
	var far_off: bool = not M.world.zone_nodes["apron"].visible and not M.world.zone_nodes["tower_walk"].visible
	M.player.set_flying(true)
	await frames(3)
	var all_on: bool = M.world.zone_nodes.values().all(func(n): return n.visible)
	M.player.set_flying(false)
	check(tag("zone_detail_visibility"), near_on and far_off and all_on, "near %s far_off %s flying_all %s" % [near_on, far_off, all_on])
	var counts: Dictionary = M.world.prop_counts
	var line := []
	for n in M.L.graph.nodes:
		line.append("%s %d" % [n.id, int(counts.get(n.id, 0))])
	print("  instanced detail per zone: ", ", ".join(line))


func map_check():
	M.map.toggle()
	M.map.layer_view = 0
	for d in [1, 1, -1, -1, -1]:
		M.map.shift_layer(d)
		await frames(2)
	var lv: int = M.map.layer_view
	M.map.toggle()
	check(tag("map_layers"), lv == -1)


func traversal_extras():
	# a fall off the tower walk puts her back on the walkway
	var n: Dictionary = M.L.graph.nodes.filter(func(n): return n.id == "tower_walk")[0]
	var sp: Vector3 = M.plant.W3(n.spawn)
	M.player.place(sp, PI / 2)
	await frames(30)
	var r0: int = M.plant.rescues
	M.player.place(Vector3(sp.x, sp.y + 0.2, sp.z + 4.0), 0.0)     # off the edge, in the air
	await until(func(): return M.plant.rescues > r0, 5.0)
	await frames(10)
	check(tag("fall_rescue_back_to_footing"), M.plant.rescues == r0 + 1 and absf(pos().y - sp.y) < 0.5, str(pos()))
	# the plenum is crouch-only: she cannot stand up there
	var pl: Dictionary = M.L.graph.nodes.filter(func(n): return n.id == "plenum")[0]
	M.player.place(M.plant.W3(pl.spawn) + Vector3(-6, -0.05, 0), 0.0)
	M.player.set_crouch(true)
	await frames(10)
	check(tag("plenum_crouch_only"), M.player.crouching, "crouching %s" % M.player.crouching)
	# wading in the intake is slow
	var ip: Dictionary = M.L.graph.nodes.filter(func(n): return n.id == "intake")[0]
	M.player.place(M.plant.W3(ip.spawn), 0.0)
	await frames(10)
	check(tag("wading_slow"), absf(M.player.speed_mul - 0.55) < 0.01, "%s at %s" % [M.player.speed_mul, pos()])


# ================================================================ a real game
func normal_suite():
	M.start_game()
	await frames(3)
	M.jump.go("shore")
	await frames(5)
	check(tag("on_shore"), M.reef.landed and M.phase == "shore")
	var said0: int = M.runner.said.size()
	for r in M.L.routes:
		if not r.get("normal", false):
			continue
		M.robots.grace = 999.0
		var err: String = await walk_route(r)
		check(tag("route_" + r.id), err == "", err)
		await until(func(): return not M.runner.busy(), 15.0)
	var said: Array = M.runner.said_since(said0)
	check(tag("down_bark_once"), said.count(M.S.v2.barks[0].steps[0][1]) == 1, str(said.count(M.S.v2.barks[0].steps[0][1])))
	check(tag("codex_plant_and_pump_house"), M.codex.has("v2_plant") and M.codex.has("v2_pump_house"))
	await marks_check()
	await safe_room_check()
	await commit_check()
	await exit_locks_check()


func marks_check():
	var all_line: String = M.S.v2.marks.all[1][1]
	var n0: int = M.runner.said.size()
	var picked := 0
	for mk in M.S.v2.marks.items:
		var a: Vector3 = M.anchor(mk.at)
		var yaw := float(M.L.v2.mark_yaw[mk.id])
		var front := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.0)
		M.player.place(Vector3(a.x + front.x, a.y - 0.6, a.z + front.z), 0.0)
		await frames(8)
		M.player.face(a)
		await frames(2)
		var t = M.interact.pick()
		if t != null and t.kind == "mark" and t.id == mk.id:
			picked += 1
		else:
			print("  mark %s not picked: %s at %s" % [mk.id, str(t), str(pos())])
		await tap(KEY_E)
		await until(func(): return not M.runner.busy(), 20.0)
	var said: Array = M.runner.said_since(n0)
	# read one again: `all` does not play twice
	var a0: Vector3 = M.anchor(M.S.v2.marks.items[0].at)
	M.plant.read_mark(M.S.v2.marks.items[0].id)
	await until(func(): return not M.runner.busy(), 20.0)
	var said2: Array = M.runner.said_since(n0)
	check(tag("marks_all_six"), picked == 6 and M.plant.marks.size() == 6, "picked %d" % picked)
	check(tag("marks_all_plays_once"), said.count(all_line) == 1 and said2.count(all_line) == 1 and M.codex.has(M.S.v2.marks.codex.id), "%d %d" % [said.count(all_line), said2.count(all_line)])


func safe_room_check():
	var sp: Vector3 = M.anchor("pump_safe")
	M.player.place(sp + Vector3(2, 0.05, 2), 0.0)
	await frames(6)
	var saved_here: bool = M.saved.get("spot", "") == "pump_safe"
	M.player.place(M.anchor("turbine_door") + Vector3(0, -1.0, 3.0), 0.0)
	await frames(4)
	M.fail("taxi")
	await frames(3)
	M.retry()
	await frames(4)
	var back: bool = pos().distance_to(sp) < 1.0
	# a later save wins
	M.checkpoint()
	M.fail("taxi")
	await frames(3)
	M.retry()
	await frames(4)
	var not_back: bool = pos().distance_to(sp) > 5.0
	check(tag("safe_room_checkpoint"), saved_here and back and not_back, "saved %s back %s later %s" % [saved_here, back, not_back])
	M.game.state = "play"


func commit_check():
	M.jump.go("turbine")
	await frames(5)
	M.robots.grace = 999.0
	var c0: int = M.plant.commits
	var ex0 = M.reef.sess.get("exit")
	# in over the roof: down the shaft
	var shaft: Dictionary = M.plant.ladders["shaft"]
	M.player.place(M.plant.W3(shaft.top_out), 0.0)
	await frames(4)
	var err: String = await ladder_op("shaft", "down")
	await frames(10)
	var c1: int = M.plant.commits
	# out, and in again from below through a tile
	var tile: Dictionary = M.plant.ladders["tile_1"]
	M.player.place(M.plant.W3(tile.bot_out), 0.0)
	M.player.set_crouch(true)
	await frames(6)
	var err2: String = await ladder_op("tile_1", "up")
	await frames(10)
	check(tag("compute_commit_once_any_way"), ex0 == null and err == "" and err2 == "" and c1 == c0 + 1 and M.plant.commits == c0 + 1 and M.reef.sess.get("exit") != null,
		"commits %d->%d->%d err '%s' '%s'" % [c0, c1, M.plant.commits, err, err2])


func exit_locks_check():
	M.plant.open("hatch_podium", false)
	M.set_phase("exit")
	await frames(4)
	# step C (lane E): the podium hatch and the loft door stay open in the exit phase (two ways out that are not doors)
	var lk: bool = M.plant.openers.hatch_podium.locked or M.plant.openers.door_loft.locked
	M.plant.close("hatch_podium")
	var hp: Vector3 = M.plant.W3(M.plant.openers.hatch_podium.d.pos)
	M.player.place(hp + Vector3(0, 0.05, 1.3), 0.0)
	M.player.face(hp)
	await frames(3)
	await hold(KEY_E, 1.5)
	check(tag("exit_phase_keeps_hatch_and_loft_open"), not lk and M.plant.openers.hatch_podium.open, "locked %s open %s" % [lk, M.plant.openers.hatch_podium.open])


# ================================================================ step B part 1: the bus and the systems
const TicketsS := preload("res://scripts/tickets.gd")
var times := {}


func bus_units():
	var Y: Dictionary = M.Y.tickets
	var mk := func(): return TicketsS.new(Y)
	var travel := func(rid, t):
		var d: Dictionary = {"near": 10.0, "far": 30.0, "dog": 5.0}
		return d.get(rid, -1.0)
	# priority order: the more urgent ticket is assigned first
	var b = mk.call()
	var t4 = b.open("auto", "a", "inspect", "reading", 4, 0.0)
	var t1 = b.open("auto", "b", "inspect", "reading", 1, 0.0)
	var robots := [{"id": "near", "type": "care", "job": -1, "job_pri": 99}]
	b.tick(1.0, robots, travel)
	check("bus_priority_order", t1.assignee == ["near"] and t4.assignee.is_empty(), "%s %s" % [t1.assignee, t4.assignee])
	# nearest taker
	b = mk.call()
	var t = b.open("auto", "c", "inspect", "reading", 2, 0.0)
	robots = [{"id": "far", "type": "care", "job": -1, "job_pri": 99}, {"id": "near", "type": "care", "job": -1, "job_pri": 99},
		{"id": "x", "type": "cart", "job": -1, "job_pri": 99}]
	b.tick(1.0, robots, travel)
	check("bus_nearest_taker", t.assignee == ["near"])
	# pre-emption: a priority-2 ticket takes the robot off a priority-4 job; a priority-1/2 job is kept
	b = mk.call()
	var lo = b.open("auto", "d", "inspect", "reading", 4, 0.0, {"delay_s": 0.0})
	robots = [{"id": "near", "type": "care", "job": -1, "job_pri": 99}]
	b.tick(1.0, robots, travel)
	var hi = b.open("auto", "e", "inspect", "reading", 2, 2.0)
	var ev: Array = b.tick(3.0, robots, travel)
	var pre_ok: bool = hi.assignee == ["near"] and lo.state == "queued" and ev.any(func(e): return e.kind == "preempt")
	var top = b.open("auto", "f", "inspect", "reading", 1, 4.0)
	b.tick(5.0, robots, travel)
	check("bus_preemption", pre_ok and top.assignee.is_empty() and hi.assignee == ["near"], "%s %s %s" % [hi.assignee, lo.state, top.assignee])
	# windows: routine never before routine_min_delay_s; an unworked window expires
	b = mk.call()
	var r = b.open("auto", "g", "inspect", "routine", 4, 0.0)
	robots = [{"id": "near", "type": "care", "job": -1, "job_pri": 99}]
	b.tick(10.0, robots, travel)
	var early: bool = r.assignee.is_empty()
	b.tick(float(Y.routine_min_delay_s) + 1.0, robots, travel)
	var w = b.open("auto", "h", "clean", "wet", 3, 0.0)
	b.tick(float(Y.window_len_s) + 1.0, [], travel)
	check("bus_windows_and_expiry", early and r.assignee == ["near"] and w.state == "expired")
	# unconfirmed reset
	b = mk.call()
	var rs = b.open("auto", "breaker_x", "reset", "dark", 2, 0.0)
	var none_yet: bool = b.overdue(float(Y.unconfirmed_after_s) - 1.0).is_empty()
	var od: Array = b.overdue(float(Y.unconfirmed_after_s) + 0.1)
	check("bus_unconfirmed_reset", none_yet and od.size() == 1 and od[0] == rs)
	# repeat faults escalate on the third within the window
	b = mk.call()
	var e1: bool = b.fault("v", 0.0)
	var e2: bool = b.fault("v", 100.0)
	var e3: bool = b.fault("v", 200.0)
	var e4: bool = b.fault("w", 0.0) or b.fault("w", 700.0) or b.fault("w", 1400.0)
	var tt = b.open("auto", "v", "reset", "dark", 2, 200.0)
	b.escalate(tt)
	check("bus_repeat_fault_escalation", not e1 and not e2 and e3 and not e4 and int(tt.priority) == 1 and int(tt.robots) == 2 and float(tt.hold_s) > 0.0)
	# busy queue: a visit reserved for a busy robot waits until that robot is free, and goes to no one else
	b = mk.call()
	var job = b.open("auto", "k", "inspect", "dark", 2, 0.0)
	robots = [{"id": "dog", "type": "dog", "job": -1, "job_pri": 99}, {"id": "near", "type": "care", "job": -1, "job_pri": 99}]
	b.tick(1.0, robots, travel)
	var visit = b.open("robot", "seen", "care_visit", "visitor", 3, 2.0, {"reserve": "dog", "about": "player"})
	b.tick(3.0, robots, travel)
	var waits: bool = visit.assignee.is_empty()
	b.close(job, "done", 4.0)
	robots[0].job = -1
	robots[0].job_pri = 99
	b.tick(5.0, robots, travel)
	check("bus_busy_queue", job.assignee == ["dog"] and waits and visit.assignee == ["dog"])


func place_safe():
	M.player.place(M.anchor("pump_safe"), 0.0)
	await frames(3)


## Hold E on a device from where she can pick it.
func operate(id: String) -> bool:
	var a: Vector3 = M.anchor("dev_" + id)
	for off in [Vector3(0, 0, 1.0), Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, -1.0), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, -0.7)]:
		var feet := Vector3(a.x + off.x, a.y - 1.2, a.z + off.z)
		M.player.place(feet, 0.0)
		await frames(20)
		M.player.face(a)
		await frames(2)
		var t = M.interact.pick()
		if t != null and t.kind == "device" and t.id == id:
			var before: String = M.systems.status_word(id) + str(M.systems.trolleys.get(id, {}).get("out", ""))
			press(KEY_E, true)
			var tt := 0.0
			while tt < M.systems.device_hold(id) + 1.0 and M.systems.status_word(id) + str(M.systems.trolleys.get(id, {}).get("out", "")) == before:
				await get_tree().physics_frame
				tt += 1.0 / 60.0
			press(KEY_E, false)
			await frames(2)
			var changed: bool = M.systems.status_word(id) + str(M.systems.trolleys.get(id, {}).get("out", "")) != before
			if not changed:
				print("  operate %s: no change (target now %s, at %s)" % [id, str(M.interact.target), str(M.player.body.position)])
			return changed
	print("  could not reach device ", id)
	return false


func wait_s(sec: float, cond := Callable()) -> bool:
	var t := 0.0
	while t < sec:
		if cond.is_valid() and cond.call():
			return true
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return cond.is_valid() and cond.call()


func ticket_for(dev: String, action := ""):
	var best = null
	for t in M.systems.bus.tickets:
		if t.object == dev and (action == "" or t.action == action) and t.state != "merged":
			best = t
	return best


func b1_suite():
	bus_units()
	M.start_game()
	await frames(3)
	M.jump.go("turbine")
	await frames(5)
	M.robots.grace = 1e9
	check("b1_place_label_follows_body", M.hud.clock_l.text.find(M.S.v2.zones.turbine) >= 0, M.hud.clock_l.text)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for sc in ["power", "steam", "intake", "outfall", "pump", "busy", "ir", "doors", "repeat", "registered", "trolley"]:
		if only != "" and not (sc in only.split(",")):
			continue
		var tt0: float = M.systems.now
		await call("scenario_" + sc)
		print("  [%s] %.0f s, state %s, open tickets %d" % [sc, M.systems.now - tt0, M.game.state, M.systems.bus.live().size()])
		if M.game.state != "play":
			M.game.state = "play"
			M.hud.hide_card()
	check("b1_robots_on_their_graphs", M.bots.off_graph == 0, "%d frames, last %s" % [M.bots.off_graph, M.bots.off_note])
	print("  scenario times: ", times)
	var counts := {}
	for k in M.bots.graphs:
		counts[k] = M.bots.graphs[k].segs.size()
	print("  nav segments: ", counts)


func scenario_power():
	var sec: Dictionary = M.systems.sections.breaker_light_turbine
	var ok_hold: bool = await operate("breaker_light_turbine")
	var t0: float = M.systems.now
	await place_safe()
	await frames(30)
	var dark: bool = not sec.on and sec.lights.all(func(l): return not l.visible) and sec.emerg.all(func(n): return n.visible)
	var t = ticket_for("breaker_light_turbine", "reset")
	var printed: bool = M.systems.slips(t.zone).any(func(r): return r.find(M.systems.tid(t)) >= 0) if t != null else false
	await wait_s(200.0, func(): return sec.on)
	var el: float = M.systems.now - t0
	times["1_power"] = snappedf(el, 0.1)
	check("b1_power_breaker_cycle", ok_hold and dark and printed and t != null and t.arrived.size() > 0 and t.result == "done" and sec.on and el >= 45.0 and el <= 150.0,
		"hold %s dark %s printed %s arrived %s result %s on %s %.1fs" % [ok_hold, dark, printed, t.arrived if t else [], t.result if t else "", sec.on, el])


func scenario_steam():
	var v: Dictionary = M.systems.valves.valve_turbine_1
	await wait_s(120.0, func(): return M.bots.bots.cleaner_turbine.job == null and M.bots.bots.dog_turbine.job == null)
	var ok_hold: bool = await operate("valve_turbine_1")
	var t0: float = M.systems.now
	# stand behind the cloud from the quadruped's loop
	M.player.place(Vector3(-9.5, 0.65, -297.0), PI / 2)
	await frames(3)
	var dog = M.bots.bots.dog_turbine
	await wait_s(10.0)
	var hidden_ok := false
	var tries := 0
	while tries < 60 and not hidden_ok:
		var eye := Vector3(dog.pos.x, dog.floor_y + float(dog.cfg.eye), dog.pos.z)
		var chest: Vector3 = M.player.chest_pos()
		var would: bool = not M.segment_blocked(eye, chest) and eye.distance_to(chest) < float(dog.cfg.range)
		var crosses := false
		for c in M.systems.clouds():
			crosses = crosses or M.systems.seg_sphere(eye, chest, c[0], float(c[1]))
		if would and crosses:
			M.robots.grace = 0.0
			await frames(3)
			hidden_ok = not M.systems.may_see(dog) and not dog.seeing
			print("  steam: may_see %s seeing %s" % [M.systems.may_see(dog), dog.seeing])
			M.robots.grace = 1e9
			break
		await wait_s(1.0)
		tries += 1
	await place_safe()
	var t = ticket_for("valve_turbine_1", "reset")
	await wait_s(150.0, func(): return v.blocked_t >= 0.0)
	var blocked_at: float = v.blocked_t
	var was_blocked: bool = v.blocked_t >= 0.0
	await wait_s(120.0, func(): return not v.open)
	var close_after: float = float(v.get("closed_at", -1.0)) - blocked_at
	times["2_steam_blocked_to_close"] = snappedf(close_after, 0.1)
	var w = ticket_for("valve_turbine_1_wet", "clean")
	await wait_s(200.0, func(): return w != null and not v.wet)
	times["2_steam_total"] = snappedf(M.systems.now - t0, 0.1)
	check("b1_steam_cloud_blocks_and_remote_close", ok_hold and hidden_ok and was_blocked and absf(close_after - float(M.Y.steam.blocked_remote_close_s)) < 1.5,
		"hold %s hidden %s blocked %s close after %.1f" % [ok_hold, hidden_ok, was_blocked, close_after])
	check("b1_steam_clean", w != null and w.result == "done" and not v.wet and w.assignee.size() > 0, str(w.result if w else "none"))


func scenario_intake():
	var G: Dictionary = M.systems.gates.intake
	var ok_hold: bool = await operate("gate_intake")
	var t0: float = M.systems.now
	await wait_s(45.0, func(): return G.level <= float(M.Y.water.intake.level_closed_m) + 0.001)
	var drained: bool = G.level <= float(M.Y.water.intake.level_closed_m) + 0.001
	# the walker crosses the drained channel at full speed
	M.player.place(Vector3(-13.1, -1.4, -216.0), 0.0)
	await frames(4)
	press(KEY_W, true)
	var full := true
	var tw := 0.0
	while tw < 3.0:
		full = full and absf(M.player.speed_mul - 1.0) < 0.001
		await get_tree().physics_frame
		tw += 1.0 / 60.0
	press(KEY_W, false)
	var moved: bool = M.player.body.position.z < -224.0
	await place_safe()
	var gt = G.get("ticket")
	var unassigned_gate: bool = gt != null and gt.state == "unassigned"
	await wait_s(100.0, func(): return G.low)
	var low_at: float = M.systems.now - t0
	var lt = ticket_for("med_feed_header")
	await wait_s(40.0, func(): return G.throttle)
	var thr_at: float = M.systems.now - t0
	var locked_out: bool = not M.interact.check_pre("water")
	await operate("gate_intake")
	var t1: float = M.systems.now
	await place_safe()
	await wait_s(200.0, func(): return not M.systems.disturbed())
	var lock_after: float = M.systems.now - t1
	times["3_intake_low_feed"] = snappedf(low_at, 0.1)
	times["3_intake_throttle"] = snappedf(thr_at, 0.1)
	times["3_intake_lockable_after_reopen"] = snappedf(lock_after, 0.1)
	check("b1_intake_gate", ok_hold and drained and full and moved and unassigned_gate and lt != null and int(lt.priority) == 1 and int(lt.robots) == 2
		and absf(low_at - 90.0) < 1.5 and absf(thr_at - 120.0) < 1.5 and locked_out and not M.systems.disturbed(),
		"hold %s drained %s full %s moved %s unassigned %s low %.1f thr %.1f locked %s" % [ok_hold, drained, full, moved, unassigned_gate, low_at, thr_at, locked_out])


func scenario_outfall():
	var G: Dictionary = M.systems.gates.outfall
	var ok_hold: bool = await operate("gate_outfall")
	var t0: float = M.systems.now
	M.player.place(Vector3(9.2, 0.65, -220.0), 0.0)
	await wait_s(70.0, func(): return G.level >= float(M.Y.water.outfall.level_closed_m) - 0.01)
	await frames(10)
	var wading: bool = absf(M.player.speed_mul - float(M.Y.water.wade_speed)) < 0.01
	await place_safe()
	var t = ticket_for("gate_outfall", "reset")
	await wait_s(200.0, func(): return not G.closed)
	times["4_outfall_reopened"] = snappedf(M.systems.now - t0, 0.1)
	check("b1_outfall_gate", ok_hold and wading and t != null and t.assignee.size() > 0 and str(t.assignee[0]).begins_with("care") and not G.closed,
		"hold %s wading %s ticket %s" % [ok_hold, wading, t.assignee if t else "none"])


func scenario_pump():
	var ok_hold: bool = await operate("pump_cool_1")
	var t0: float = M.systems.now
	await place_safe()
	var C: Dictionary = M.Y.cooling
	await wait_s(float(C.step_every_s) + 1.0)
	var r1: float = M.systems.rise
	var g_txt: String = M.systems.gauges[0].text
	var t = ticket_for("pump_cool_1", "reset")
	await wait_s(200.0, func(): return M.systems.pumps.pump_cool_1)
	var restart: float = M.systems.now - t0
	var peak: float = M.systems.rise
	await wait_s(peak / float(C.recover_step_c) * float(C.recover_every_s) + 5.0, func(): return M.systems.rise <= 0.0)
	await wait_s(6.0)
	var res := {}
	if FileAccess.file_exists(M.finale.result_path):
		res = JSON.parse_string(FileAccess.get_file_as_string(M.finale.result_path))
	times["5_pump_restart"] = snappedf(restart, 0.1)
	check("b1_pump_gauges_and_restart", ok_hold and absf(r1 - float(C.step_c)) < 0.01 and g_txt.find("%.1f" % (float(C.base_c) + float(C.step_c))) >= 0
		and t != null and t.arrived.size() > 0 and M.systems.rise == 0.0, "hold %s r1 %.2f gauge %s arrived %s rise %.2f" % [ok_hold, r1, g_txt, t.arrived if t else [], M.systems.rise])
	check("b1_pump_result_fields", res.has("copies_heat_peak_c") and float(res.copies_heat_peak_c) >= float(C.step_c) and res.has("copies_heat_seconds")
		and int(res.get("pumps_stopped_count", 0)) == 1, str(res.keys()))


func scenario_busy():
	var dog = M.bots.bots.dog_turbine
	M.robots.grace = 0.0
	var far: Array = [41.5, 0.6, -320.0]
	await wait_s(120.0, func(): return dog.job == null)
	var job: Dictionary = M.systems.open_ticket("auto", "test_far", "inspect", "dark", 2, far)
	await wait_s(5.0, func(): return dog.job == job)
	print("  busy: dog job %s state %s travel %.1f state %s assignee %s" % [dog.job.id if dog.job else -1, dog.state, M.bots.travel("dog_turbine", job), job.state, job.assignee])
	var got: bool = dog.job == job
	# step into its view while it walks
	var fwd := Vector3(sin(dog.yaw), 0, cos(dog.yaw))
	M.player.place(dog.pos + fwd * 5.0 + Vector3(0, 0.05, 0), 0.0)
	await wait_s(3.0)
	var engaged: bool = dog.state == "engage" or dog.state == "escort" or M.game.state == "fail"
	var visit = null
	for t in M.systems.bus.tickets:
		if t.action == "care_visit" and t.reserve == "dog_turbine":
			visit = t
	await place_safe()
	await wait_s(200.0, func(): return visit != null and visit.arrived.size() > 0)
	var visited: bool = visit != null and visit.arrived.has("dog_turbine")
	await wait_s(30.0, func(): return visit != null and not M.systems.bus.is_open(visit))
	check("b1_busy_robot_queues_her", got and not engaged and visit != null and visited and visit.result == "not_found",
		"job %s engaged %s visit %s visited %s result %s" % [got, engaged, visit != null, visited, visit.result if visit else ""])
	M.robots.grace = 1e9


func observer(p: Vector3, eye := 0.8) -> Dictionary:
	return {"pos": p, "floor_y": 0.6, "cfg": {"eye": eye}}


func scenario_ir():
	var Sy = M.systems
	# dark and warm: the turbine hall with its lights off
	Sy.set_section("breaker_light_turbine", false)
	M.player.place(Vector3(DOOR() - 1.0, 0.65, -318.0), 0.0)
	await wait_s(65.0)
	var warm_hidden: bool = not Sy.may_see(observer(Vector3(DOOR() + 3.0, 0.6, -298.0)))
	Sy.set_section("breaker_light_turbine", true)
	# lit: compute hall
	M.player.place(Vector3(-5.0, 0.65, -370.5), 0.0)
	await frames(10)
	var lit_seen: bool = Sy.may_see(observer(Vector3(5.0, 0.6, -370.5)))
	# dark and cold, coat still wet: not yet; once it dries: seen
	Sy.set_section("breaker_light_compute", false)
	Sy.coat_wet = true
	Sy.dry_t = 0.0
	await frames(5)
	var wet_hidden: bool = not Sy.may_see(observer(Vector3(5.0, 0.6, -370.5)))
	await wait_s(float(M.Y.perception.coat_dry_s) + 2.0)
	var cold_seen: bool = Sy.may_see(observer(Vector3(5.0, 0.6, -370.5)))
	Sy.set_section("breaker_light_compute", true)
	# outdoors, rain, dark: the yard with its lights off
	Sy.set_section("breaker_light_yard", false)
	M.player.place(Vector3(30.0, 0.65, -244.0), 0.0)
	await frames(10)
	var rain_hidden: bool = not Sy.may_see(observer(Vector3(30.0, 0.6, -232.0)))
	Sy.set_section("breaker_light_yard", true)
	check("b1_infrared_rules", warm_hidden and lit_seen and wet_hidden and cold_seen and rain_hidden,
		"warm %s lit %s wet %s cold %s rain %s" % [warm_hidden, lit_seen, wet_hidden, cold_seen, rain_hidden])
	await place_safe()


func DOOR() -> float:
	return float(M.anchor("turbine_door").x)


func scenario_doors():
	var Sy = M.systems
	var dog = M.bots.bots.dog_turbine
	await wait_s(120.0, func(): return dog.job == null)
	var pl: Dictionary = Sy.open_ticket("auto", "turbine_c", "patrol_line", "reading", 2, [53.5, 0.6, -268.0])
	await wait_s(120.0, func(): return dog.get_meta("line") == "turbine_c" and dog.job == null)
	var on_c: bool = dog.get_meta("line") == "turbine_c"
	var ok_hold: bool = await operate("breaker_door")
	await place_safe()
	var open_door: Dictionary = Sy.doors.filter(func(D): return D.d.id == "turbine_main")[0]
	var lock_door: Dictionary = Sy.doors.filter(func(D): return D.d.id == "lng_gate")[0]
	var states: bool = open_door.shape.disabled and not lock_door.shape.disabled
	await wait_s(120.0, func(): return dog.halt)
	var line_t = ticket_for("line_dog_turbine")
	check("b1_door_breaker", ok_hold and on_c and states and dog.halt and line_t != null,
		"hold %s on_c %s states %s halt %s ticket %s" % [ok_hold, on_c, states, dog.halt, line_t != null])
	Sy.set_doors(true)
	var back: Dictionary = Sy.open_ticket("auto", "turbine_a", "patrol_line", "reading", 2, [9.0, 0.6, -310.0])
	await wait_s(150.0, func(): return dog.get_meta("line") == "turbine_a" and dog.job == null)


func scenario_repeat():
	var Sy = M.systems
	for i in 3:
		Sy.device_act("breaker_light_hall")
		await wait_s(2.0)
		Sy.device_act("breaker_light_hall")
		await wait_s(2.0)
	var t = ticket_for("breaker_light_hall", "reset")
	var esc: bool = t != null and int(t.priority) == 1 and int(t.robots) == 2
	await wait_s(240.0, func(): return t != null and t.arrived.size() >= 2)
	var held := 0
	for id in M.bots.bots:
		var r = M.bots.bots[id]
		if r.job == t and r.phase == "hold":
			held += 1
	await wait_s(60.0, func(): return t != null and M.bots.bots.values().filter(func(r): return r.job == t and r.phase == "hold").size() >= 2)
	held = M.bots.bots.values().filter(func(r): return r.job == t and r.phase == "hold").size()
	check("b1_repeat_fault_escalates", esc and t.arrived.size() >= 2 and held >= 2, "esc %s arrived %s held %d" % [esc, t.arrived if t else [], held])
	await wait_s(float(M.Y.tickets.repeat_fault.hold_s) + 5.0)


func scenario_registered():
	M.set_flag("ch8_registered", true)
	M.robots.grace = 0.0
	# in the yard (a visitor zone) the care worker sees her and nothing happens
	var care = M.bots.bots.care_yard
	var r0: int = M.systems.returns
	var fwd := Vector3(sin(care.yaw), 0, cos(care.yaw))
	M.player.place(care.pos + fwd * 4.0 + Vector3(0, 0.05, 0), 0.0)
	await wait_s(4.0)
	var calm: bool = M.systems.returns == r0 and M.game.state == "play" and care.state != "engage"
	# in the turbine hall the quadruped sees her: back to the visitor centre, four minutes gone
	var dog = M.bots.bots.dog_turbine
	var c0: float = M.clock_minutes()
	var tries := 0
	while M.systems.returns == r0 and tries < 20:
		var f2 := Vector3(sin(dog.yaw), 0, cos(dog.yaw))
		M.player.place(dog.pos + f2 * 4.0 + Vector3(0, 0.05, 0), 0.0)
		await wait_s(1.5)
		tries += 1
	var moved: float = M.clock_minutes() - c0
	var at_visitor: bool = M.world_zone(M.player.body.position, true) == "visitor"
	check("b1_registered_visitor", calm and M.systems.returns == r0 + 1 and moved >= 4.0 and moved < 5.0 and at_visitor and M.game.state == "play",
		"calm %s returns %d clock +%.2f at %s" % [calm, M.systems.returns - r0, moved, M.world_zone(M.player.body.position, true)])
	M.set_flag("ch8_registered", false)
	M.robots.grace = 1e9


func b1_free_suite():
	await tap(KEY_F)
	await frames(5)
	# the place line follows the body while flying and after a jump-list jump
	M.player.set_flying(true)
	M.player.body.position = Vector3(10.0, 3.0, -262.0)
	await frames(4)
	var fly_ok: bool = M.hud.clock_l.text.find(M.S.v2.zones.med) >= 0
	M.player.set_flying(false)
	M.jump.go_zone("tunnel")
	await frames(4)
	var jump_ok: bool = M.hud.clock_l.text.find(M.S.v2.zones.tunnel) >= 0
	check("b1free_place_label_follows_body", fly_ok and jump_ok, M.hud.clock_l.text)
	# J lists the queue; robots serve tickets and never engage
	M.systems.device_act("breaker_light_turbine")
	await tap(KEY_J)
	await frames(20)
	var listed: bool = M.systems.queue_l.visible and M.systems.queue_l.text.find(M.S.v2.tickets.debug_queue) >= 0 and M.systems.queue_l.text.find("NB-") >= 0
	var dog = M.bots.bots.dog_turbine
	var never := true
	var t = ticket_for("breaker_light_turbine", "reset")
	var tt := 0.0
	while tt < 120.0 and not (t != null and t.arrived.size() > 0):
		var f2 := Vector3(sin(dog.yaw), 0, cos(dog.yaw))
		if int(tt * 60.0) % 120 == 0:
			M.player.place(dog.pos + f2 * 4.0 + Vector3(0, 0.05, 0), 0.0)
		never = never and dog.state != "engage" and dog.state != "escort" and M.game.state == "play"
		await get_tree().physics_frame
		tt += 1.0 / 60.0
	check("b1free_queue_and_serve_without_engaging", listed and t != null and t.arrived.size() > 0 and never, "listed %s arrived %s never %s" % [listed, t.arrived if t else [], never])


func scenario_trolley():
	var T: Dictionary = M.systems.trolleys.trolley_1
	var ok_hold: bool = await operate("trolley_1")
	await place_safe()
	var cart_stopped := false
	await wait_s(240.0, func(): return M.bots.bots.cart_a.halt or M.bots.bots.cart_b.halt)
	cart_stopped = M.bots.bots.cart_a.halt or M.bots.bots.cart_b.halt
	var t = ticket_for("trolley_1", "clear")
	await wait_s(200.0, func(): return not T.out)
	await wait_s(5.0)
	var moving: bool = not M.bots.bots.cart_a.halt and not M.bots.bots.cart_b.halt
	check("b1_trolley_stops_a_cart_and_is_cleared", ok_hold and cart_stopped and t != null and t.result == "done" and t.assignee.has("care_road") and not T.out and moving,
		"hold %s stopped %s ticket %s out %s moving %s" % [ok_hold, cart_stopped, t.assignee if t else "none", T.out, moving])
