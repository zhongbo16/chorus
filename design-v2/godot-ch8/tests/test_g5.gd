extends "res://tests/test_v2.gd"
## 北岸 2.0, lane G, style five "three ways" (`-- --test --v2=g5`; tests/test_g1.gd runs it as its own process).
## The reef is crossed as style 1 crosses it (tests/test_styles.gd). From landing to the end card every move is real
## input: W held and the body steered toward a point, C to crouch, E to mount, open, tear and read, T for thermal, Q for
## the interface, number keys in the dialogues, Enter at the interlude. Nothing is placed.
##  under into the plant (the intake channel), over into the turbine hall (the roof louvre), by the door into the
##  compute hall, under into the rehearsal hall (the podium hatch), out by the loft.
## It reads the four required readings on the way, tears every slip on the printers it passes, and prints the slips it
## collected and the plant log. A robot waiting on its way is got past by what the game offers (see pass_wait).
## The last line is `PASS V2 g5` or `FAILED V2 g5 (n)`.

var ST                      # tests/test_styles.gd, for its reef crossing
var PR
var GY := 0.6
var torn_ids: Array = []    # printers it tore a slip from
var dodges: Array = []      # how it got past a waiting robot
var broken := ""            # the first leg that failed (the play stops there)


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 6.0
	mode = "g5"
	PR = M.predict
	GY = float(M.L.meta.ground_y)
	M.finale.result_path = "user://ch8_result_g5.json"
	await get_tree().process_frame
	ST = load("res://tests/test_styles.gd").new()
	ST.M = M
	ST.C = C
	ST.RT = RT
	ST.style = 1
	add_child(ST)
	await ST.cross_reef()
	fails += ST.fails
	await three_ways()
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


func tag(n: String) -> String:
	return "g5_" + n


# ================================================================ moving
## Steps of the walker (go / ladder / open), stopping at the first error; a catch is an error too.
func leg(name: String, steps: Array) -> bool:
	if broken != "":
		return false
	for st in steps:
		var err := ""
		match str(st[0]):
			"go":
				err = await go(float(st[1]), float(st[2]), str(st[3]) if st.size() > 3 else "")
			"ladder":
				err = await ladder_op(str(st[1]), str(st[2]))
			"open":
				err = await open_op(str(st[1]))
		if err == "" and M.game.state != "play":
			err = "game state %s" % M.game.state
		if err != "":
			release_all()
			broken = "%s %s: %s (frozen %s dialogue %s input %s ladder %s crouch %s runner %s escort %s)" % [name, str(st), err, M.player.frozen, M.dialogue.busy(),
				str(M.interact.input_ctx), str(M.player.ladder != null), M.player.crouching, M.runner.busy(), str(M.robots.escort)]
			print("  leg broken: ", broken)
			var b: CharacterBody3D = M.player.body
			var kc := KinematicCollision3D.new()
			var hit := b.test_move(b.global_transform, -b.global_basis.z * 0.3, kc)
			print("  dbg floor %s vel %s yaw %.2f hit %s at %s collider %s %s" % [b.is_on_floor(), str(b.velocity), b.rotation.y, hit, str(kc.get_position()) if hit else "", str(kc.get_collider()) if hit else "", str(kc.get_collider().get_parent().name) if hit and kc.get_collider() else ""])
			return false
	release_all()
	return true


## The walker of test_v2.gd, with running pressed after W (as the styles run): Shift first leaves W unread.
func go(x: float, z: float, flag := "") -> String:
	if flag != "r":
		return await super.go(x, z, flag)
	var b := pos()
	var d0 := Vector2(x - b.x, z - b.z).length()
	var timeout := d0 / 2.4 + 10.0
	var t := 0.0
	var best := d0
	var best_t := 0.0
	var r0: int = M.plant.rescues
	steer(x, z)
	press(KEY_W, true)
	await get_tree().physics_frame
	press(KEY_SHIFT, true)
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
			print("  dbg run: W %s SHIFT %s mantle %.2f vel %s state %s gt %.2f sprint %s crouch %s" % [Input.is_key_pressed(KEY_W), Input.is_key_pressed(KEY_SHIFT), M.player.mantle_t, str(M.player.body.velocity), M.game.state, M.game.t, M.player.sprinting, M.player.crouching])
			break
		if t > timeout:
			err = "timeout at %s, %.1f m short" % [str(b), d]
			break
		steer(x, z)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	press(KEY_SHIFT, false)
	press(KEY_W, false)
	await frames(3)
	return err


func route_steps(id: String) -> Array:
	for r in M.L.routes:
		if r.id == id:
			return r.steps
	return []


func dog():
	return M.bots.bots.dog_turbine


## Wait (standing still) until cond holds; false on timeout or a catch.
func wait_for(cond: Callable, sec := 120.0) -> bool:
	if broken != "":
		return false
	var ok := await until(func(): return cond.call() or M.game.state != "play", sec)
	if M.game.state != "play":
		broken = "caught while waiting at %s (state %s)" % [str(pos()), M.game.state]
		print("  ", broken)
	return ok and M.game.state == "play"


func iface(on: bool):
	if M.game.iface != on:
		await tap(KEY_Q)
		await frames(2)


## Hold E on a read from where she stands, facing its anchor.
func read(id: String) -> bool:
	if broken != "":
		return false
	var a: Vector3 = M.anchor(M.S.reads[id].at)
	M.player.face(a)
	await frames(3)
	var t = M.interact.pick()
	if t == null or t.kind != "read" or t.id != id:
		print("  read %s: target %s at %s" % [id, str(t), str(pos())])
	await hold(KEY_E, float(M.S.reads[id].hold) + 0.4)
	await until(func(): return not M.runner.busy(), 30.0)
	return bool(M.interact.done[id])


## The point 1 m in front of a printer (its paper side).
func printer_front(id: String) -> Vector3:
	for d in M.L.devices:
		if d.id == id:
			var fwd := Basis(Vector3.UP, float(d.get("yaw", 0.0))) * Vector3(0, 0, 1)
			return Vector3(float(d.pos[0]), GY, float(d.pos[2])) + fwd * 1.0
	return Vector3.ZERO


## Tear the slip a printer holds, if it holds one: walk (via the given points) in front of it, face it, E.
func tear(id: String, via: Array = [], stand = null) -> void:
	if broken != "":
		return
	var s = PR.printer_slip(id)
	if s == null:
		print("  printer %s: no slip" % id)
		return
	var q: Vector3 = printer_front(id) if stand == null else stand
	var steps := via.duplicate()
	steps.append(["go", q.x, q.z])
	if not await leg("to " + id, steps):
		return
	M.player.face(M.anchor("dev_" + id))
	await frames(3)
	var n0 := int(M.flags.get("ch8_slips_taken", 0))
	await tap(KEY_E)
	await frames(4)
	var ok := int(M.flags.get("ch8_slips_taken", 0)) == n0 + 1
	if ok:
		torn_ids.append(id)
	print("  tore %s (%s): %s" % [id, str(s.target), " / ".join(PR.torn[PR.torn.size() - 1]) if ok else "FAILED, target " + str(M.interact.target)])
	await frames(30)


func show_plan(where: String):
	var pend := []
	for tg in PR.PS.pending:
		var f: Dictionary = PR.PS.pending[tg]
		pend.append("%s:%s %.2f%s" % [tg, str(f.pick), float(f.conf) if f.conf != null else 0.0, " robot" if bool(f.robot) else ""])
	var w := []
	for tg in PR.waits:
		var t: Dictionary = PR.waits[tg].t
		w.append("%s/%s %s %s" % [tg, PR.waits[tg].kind, str(t.assignee), str(t.state)])
	print("  [%s] written: %s | waiting: %s" % [where, ", ".join(pend), ", ".join(w) if w.size() > 0 else "none"])


## The robot waiting on the route she is about to take (target, kind), or null.
func waiting_on(tg: String, kind: String):
	var w = PR.waits.get(tg)
	if w == null or w.kind != kind or w.t.assignee.is_empty():
		return null
	return M.bots.bots.get(str(w.t.assignee[0]))


# ================================================================ the play
func three_ways():
	await until(func(): return PR.started, 10.0)
	M.robots.grace = 0.0
	await iface(true)
	check(tag("landed_and_written"), PR.started and PR.PS != null and PR.PS.pending.size() == 5, str(PR.PS.pending.keys() if PR.PS else null))
	show_plan("landing")
	# ---- 1. under into the plant: the intake channel, the pump house, the yard
	await leg("to the channel", [["go", 0.0, -189.0]])
	await pass_wait("plant", "under")
	await leg("plant under", route_steps("plant_under"))
	check(tag("plant_by_under"), M.flags.get("ch8_entry_plant") == "under", str(M.flags.get("ch8_entry_plant")))
	show_plan("plant")
	await tear("printer_yard", [["go", 8.2, -240.0], ["go", 8.2, -237.0]])
	# ---- 2. over into the turbine hall: the tower, the pipe bridge, the roof louvre, the crane walk
	await pass_wait("turbine", "over")
	await leg("turbine over (to the crane walk)", [["go", 10.0, -242.0]] + route_steps("turbine_over").slice(0, 17))
	check(tag("turbine_by_over"), M.flags.get("ch8_entry_turbine") == "over", str(M.flags.get("ch8_entry_turbine")))
	show_plan("turbine")
	await clear_of_waiters(Vector3(38.0, GY, -324.0))
	await leg("down the crane-walk stair", route_steps("turbine_over").slice(17))
	await turbine_reads()
	# ---- 3. by the door into the compute hall
	await pass_wait("compute", "door")
	await leg("compute door", [["go", 13.0, -328.6], ["go", 10.0, -333.0], ["go", 10.0, -337.0]])
	check(tag("compute_by_door"), M.flags.get("ch8_entry_compute") == "door", str(M.flags.get("ch8_entry_compute")))
	show_plan("compute")
	await tear("printer_compute", [["go", 9.0, -337.8]])
	await compute_reads()
	# ---- 4. under into the rehearsal hall: a floor tile, the crawl, the tunnel, the pit, the podium hatch
	var hu: Array = route_steps("hall_under")
	await leg("to the tile", [["go", 10.0, -340.0]] + hu.slice(0, 1))
	await pass_wait("hall", "under")
	await leg("hall under (to the pit)", hu.slice(1, 13))
	await leg("up the podium hatch", hu.slice(13))
	check(tag("hall_by_under"), M.flags.get("ch8_entry_hall") == "under", str(M.flags.get("ch8_entry_hall")))
	show_plan("hall")
	await tear("printer_hall_pit", [], Vector3(15.2, GY, -414.6))
	await hall_scenes()
	# ---- 5. out by the loft: the ladder behind the screen, the catwalk, the loft door
	await leg("to the screen ladder", [["go", 4.0, -386.6], ["go", -24.0, -391.0], ["go", -24.0, -446.4], ["go", 2.0, -446.6], ["go", 2.0, -448.0],
		["ladder", "screen", "up"], ["go", 27.5, -449.1], ["go", 27.5, -383.0]])
	await tear("printer_hall_loft", [], Vector3(27.3, M.L.v2.levels.loft, -382.0))
	await leg("out by the loft", [["go", 27.5, -381.6], ["open", "door_loft"], ["go", 27.5, -378.4], ["go", 27.5, -372.0], ["go", 27.5, -364.0]])
	if broken == "":
		# down the stair onto the compute roof: the step that means she left this way; the game holds her there
		var err: String = await go(27.5, -359.4)
		release_all()
		if err != "" and not PR.exit_done:
			broken = "off the loft stair: " + err
	check(tag("left_by_the_loft"), M.flags.get("ch8_exit_kind") == "over" and PR.leave_log.size() > 0 and PR.leave_log[PR.leave_log.size() - 1].kind == "over", str(M.flags.get("ch8_exit_kind")))
	await to_the_end()
	check(tag("played_through_without_placing"), broken == "", broken)
	report()


## Before a route: is a robot waiting on it? The play's way past one is its plan itself (it never takes the same kind
## twice running, and the hall's door, where the predictor does station the compute hall's quadruped at 0.66, is not
## its way in); one waiting at the foot of the crane-walk stair is outwaited from the crane walk (clear_of_waiters).
## Every robot met this way is printed with the report.
func pass_wait(tg: String, kind: String):
	var r = waiting_on(tg, kind)
	if r == null:
		return
	print("  a robot waits on %s/%s: %s at %s" % [tg, kind, r.rid, str(r.pos)])
	dodges.append("%s/%s: %s" % [tg, kind, r.rid])


## After she is in (the wait is over): stay where she is until no robot stands within 15 m of the next point.
func clear_of_waiters(p: Vector3):
	var near := func():
		for id in M.bots.bots:
			var r = M.bots.bots[id]
			if r.kind == "care" and Vector2(r.pos.x - p.x, r.pos.z - p.z).length() < 15.0:
				return true
		return false
	if near.call():
		print("  waits on the crane walk until the care worker has gone")
		dodges.append("turbine/over: waited above until it walked home")
		await wait_for(func(): return not near.call(), 180.0)


## Stack (thermal lock on the flue, then the meter), gen, balance; the quadruped on its loop decides when she crosses.
func turbine_reads():
	if broken != "":
		return
	var D = dog()
	await iface(true)
	# gen, on the east side where she came down
	await leg("to gen", [["go", 34.0, -312.0], ["go", 38.1, -312.0]])
	check(tag("read_gen"), await read("gen"))
	# west across the intake aisle while it walks away up the hall (north), tearing the turbine hall's slip on the way
	var away := func(): return D.pos.z < -318.0 and cos(D.yaw) < -0.5
	await wait_for(away, 180.0)
	await leg("to the aisle", [["go", 34.0, -312.0, "r"], ["go", 30.0, -297.5, "r"]])
	if PR.printer_slip("printer_turbine") != null:
		await tear("printer_turbine", [["go", 13.5, -297.5, "r"], ["go", 6.8, -297.5, "r"], ["go", 6.8, -292.6, "r"]], Vector3(6.8, GY, -291.8))
		await leg("back to the aisle", [["go", 6.8, -297.5, "r"]])
	await leg("across", [["go", -12.0, -297.5, "r"], ["go", -12.4, -312.0]])
	# the stack: the flue in the wide span, then the meter
	M.player.face(M.anchor("stack_flue"))
	await tap(KEY_T)
	M.thermal.set_span("wide")
	await frames(80)
	await tap(KEY_T)
	await leg("to the stack meter", [["go", -14.5, -306.0], ["go", -18.1, -306.0]])
	check(tag("read_stack"), await read("stack"))
	# back east while it walks away again, then the console while it is at the far (south) end
	await leg("back to the aisle", [["go", -14.5, -306.0], ["go", -12.0, -297.5]])
	await wait_for(away, 180.0)
	await leg("across again", [["go", 30.0, -297.5, "r"], ["go", 34.0, -312.0, "r"], ["go", 37.6, -312.0]])
	await wait_for(func(): return D.pos.z > -300.0 and cos(D.yaw) > 0.5, 180.0)
	await leg("to the console", [["go", 34.0, -312.0, "r"], ["go", 32.0, -327.8, "r"], ["go", 10.0, -328.2, "r"]])
	check(tag("read_balance"), await read("balance"))


func compute_reads():
	if broken != "":
		return
	await leg("to the nameplate", [["go", 7.6, -341.2]])
	M.player.face(M.anchor("look_nameplate"))
	await frames(3)
	await tap(KEY_E)
	await frames(10)
	await leg("to the cabinet", [["go", 13.6, -338.2]])
	check(tag("read_headcount"), await read("headcount"))
	await until(func(): return M.phase == "rehearsal", 30.0)
	check(tag("four_reads_rehearsal"), M.phase == "rehearsal" and M.interact.required_done(), M.phase)


func hall_scenes():
	if broken != "":
		return
	var cp: Vector3 = M.anchor("cheng_podium")
	await leg("to Cheng", [["go", 13.6, -412.0], ["go", cp.x, cp.z + 2.2]])
	M.player.face(cp + Vector3(0, 1.5, 0))
	await frames(3)
	await tap(KEY_E)
	for i in 3:
		if not await until(func(): return M.dialogue.menu_open, 60.0):
			check(tag("cheng_menu_%d" % i), false, "no menu; active '%s' target %s" % [M.dialogue.active, str(M.interact.target)])
			broken = "cheng"
			return
		await until(func(): return M.dialogue.pre_spoken, 3.0)
		await frames(10)
		await tap(KEY_1)
	await until(func(): return not M.dialogue.busy(), 60.0)
	check(tag("cheng_talked"), M.phase == "console", M.phase)
	var cn: Vector3 = M.anchor("hall_console")
	await leg("to the console", [["go", 12.0, -404.0], ["go", cn.x + 2.6, cn.z - 2.0], ["go", cn.x + 2.6, cn.z + 1.6], ["go", cn.x, cn.z + 1.6]])
	M.player.face(cn)
	await frames(3)
	await tap(KEY_E)
	if not await until(func(): return M.interact.input_ctx != null and M.interact.input_ctx.kind == "gate", 30.0):
		check(tag("console_gate"), false, "target %s" % str(M.interact.target))
		broken = "console"
		return
	await type_number("5000")
	await until(func(): return M.dialogue.menu_open, 30.0)
	await tap(KEY_1)
	await until(func(): return M.dialogue.menu_open and M.dialogue.node_id == "msg", 30.0)
	await tap(KEY_2)
	await until(func(): return M.phase == "exit", 60.0)
	await frames(150)
	check(tag("phase_exit"), M.phase == "exit", M.phase)
	show_plan("exit phase")


func to_the_end():
	if broken != "":
		return
	await until(func(): return M.finale.score != null and M.finale.score.phase == "wait", 180.0)
	if M.finale.score == null:
		check(tag("interlude"), false, "no score")
		return
	await tap(KEY_ENTER)
	await until(func(): return M.game.state == "end", 60.0)
	check(tag("end_card"), M.game.state == "end" and M.hud.card_texts().has(M.S.endcard.title), M.game.state)


func report():
	print("  slips collected (%d, flag %d):" % [PR.torn.size(), int(M.flags.get("ch8_slips_taken", 0))])
	for i in PR.torn.size():
		print("    %d. [%s] %s" % [i + 1, torn_ids[i] if i < torn_ids.size() else "?", " / ".join(PR.torn[i])])
	print("  plant log (target, kind, predicted, confidence, robot):")
	for e in PR.PS.log:
		print("    %-8s %-5s %-5s %s %s" % [e.target, e.kind, str(e.pred), ("%.2f" % float(e.conf)) if e.conf != null else "-", "robot" if bool(e.robot) else "-"])
	var elsewhere := []
	for e in PR.PS.log:
		if bool(e.robot) and e.pred != e.kind:
			elsewhere.append("%s/%s (she went %s)" % [e.target, e.pred, e.kind])
	print("  waiting robots on her way: %s; written elsewhere: %s" % [", ".join(dodges) if dodges.size() > 0 else "none", ", ".join(elsewhere) if elsewhere.size() > 0 else "none"])
	var res = JSON.parse_string(FileAccess.get_file_as_string(M.finale.result_path)) if FileAccess.file_exists(M.finale.result_path) else null
	check(tag("result_plant_log_matches"), res is Dictionary and res.plant_log.size() == PR.PS.log.size() and res.plant_log.map(func(x): return x.kind) == ["under", "over", "door", "under", "over"],
		str(res.plant_log.map(func(x): return [x.target, x.kind]) if res is Dictionary else res))
	check(tag("tore_every_slip_it_passed"), torn_ids.size() >= 4 and int(M.flags.get("ch8_slips_taken", 0)) == torn_ids.size(), str(torn_ids))
