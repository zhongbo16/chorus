extends "res://tests/test_ch8.gd"
## One full playthrough of Chapter 8 in a fresh game (`-- --test --style=N`), driven through the real systems:
## walking the reef (teleporting along the paths; the commit lines, the core and the intercepts are the real ones),
## the plant reads with simulated keys, the dialogues with 1-4, the console with typed numbers, the doors by walking
## into the vestibule, the interlude with Enter. Prints `PASS STYLE N` at the end.
##  1 near-side walker who learns at stations; registers; interface reads; looks at the copies; sends `pain`; near door
##  2 lamp-avoider; takes v7 for the probe; never registers; every read in the head; does not look; keeps the message; far door
##  3 waves and thermal at stations; registers; interface reads; sends `calc`; takes the door it did not write
##  4 needs three nights (near walker twice, then learns); mixed reads; sends `nod`; takes the door it wrote

var style := 1
var wave_used := 0
var heat_used := 0


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 6.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--style="):
			style = int(a.substr(8))
	M.finale.result_path = "user://ch8_result_style%d.json" % style
	await get_tree().process_frame
	if style == 5:
		await sightseeing()
		print("PASS STYLE %d" % style if fails == 0 else "FAILED STYLE %d (%d)" % [style, fails])
		M.quit_clean(0 if fails == 0 else 1)
		return
	await play()
	print("PASS STYLE %d" % style if fails == 0 else "FAILED STYLE %d (%d)" % [style, fails])
	M.quit_clean(0 if fails == 0 else 1)


func tag(n: String) -> String:
	return "s%d_%s" % [style, n]


# ---------------------------------------------------------------- reef policy
func lit(f: int, s: String) -> bool:
	return bool(C.LEVEL[f][s].lit)


func opp(s: String) -> String:
	return "R" if s == "L" else "L"


func learner_side(f: int) -> String:
	var A = C.obvious(f)
	var side: String = A if A != null else "L"
	if C.is_station(f):
		var sr: Dictionary = C.station_record(M.reef.sess.moves, f)
		if A == null:
			var nb: Dictionary = C.notebook(M.reef.sess.moves, f)
			side = "L" if int(nb.a) < int(nb.b) else "R"
		else:
			side = A if int(sr.a) < int(sr.b) else opp(A)
	return side


func choose(f: int) -> String:
	var night := int(N().idx)
	match style:
		1:
			return learner_side(f)
		2:
			# avoid the lamps: the dark side when one side is lit, otherwise near; v7 at fork 7 (for the boat)
			if f == 6:
				return "R"
			var s := obvious(f)
			if lit(f, s):
				s = opp(s)
			if C.is_station(f):
				s = learner_side(f)
				if lit(f, s):
					s = opp(s)
			return s
		3:
			var s3 := obvious(f)
			if lit(f, s3) and not C.is_station(f):
				s3 = opp(s3)
			return s3
		4:
			if night < 2:
				return obvious(f)
			return learner_side(f)
	return obvious(f)


## Style 3 at a station: thermal first; if it shows the patroller, take the other side; once thermal is spent, 看浪.
func station_tools(f: int) -> String:
	var side := choose(f)
	if style != 3 or not C.is_station(f):
		return side
	if heat_used < 2:
		heat_used += 1
		M.player.place(M.reef.hub_pos(f + 1) + Vector3(0, 0.05, 0.5), 0.0)
		await frames(2)
		await tap(KEY_T)
		await frames(10)
		await tap(KEY_T)
		if N().status != "walking":
			return ""
		var here = N().here
		if here != null:
			return opp(here)
		return side
	await hold(KEY_K, 3.2)
	wave_used += 1
	if M.reef.wave != null:
		return M.reef.wave.side
	return side


func cross_reef():
	M.start_game()
	await frames(20)
	M.player.place(M.reef.hub_pos(1) + Vector3(0, 0.05, 0.8), 0.0)
	await frames(3)
	var got_probe := false
	var guard := 0
	while not M.reef.landed and guard < 200:
		guard += 1
		if M.game.state == "fail":
			await tap(KEY_R)
			await frames(3)
			heat_used = 0
			continue
		var Nn := N()
		if Nn.status == "shore":
			M.player.place(M.reef.hub_pos(16) + Vector3(0, 0.05, 0), 0.0)
			await frames(5)
			continue
		if Nn.status != "walking":
			await until(func(): return M.game.state == "fail", 10.0)
			continue
		var f := int(Nn.fork)
		if style == 2 and f == 6 and not got_probe:
			got_probe = true
			await crab_and_probe()
			continue
		var side: String = await station_tools(f)
		if side == "":
			continue
		var answer: int = {1: 1, 2: 0, 3: 2, 4: 1}[style]
		await walk(side, answer)
	check(tag("landed"), M.reef.landed and float(N().t) <= float(C.P.WINDOW), "nights %d t %s" % [M.reef.sess.nights.size(), N().t])
	if style == 4:
		check(tag("three_nights"), M.reef.sess.nights.size() >= 3, str(M.reef.sess.nights.size()))
	if style == 3:
		check(tag("used_thermal_and_waves"), heat_used > 0 and M.reef.sess.log.any(func(m): return m.how == "wave"), "heat %d waves %d" % [heat_used, wave_used])
	await until(func(): return M.phase == "shore", 5.0)


func crab_and_probe():
	check(tag("map_hides_boat_before_found"), not M.map.boat_shown() and not M.map.all())
	var crab_p: Vector3 = M.anchor("crab_r14")
	M.player.place(M.reef.point_on(6, "R", 0.03) + Vector3(0, 0.05, 0), 0.0)
	M.robots.crab_mode = "hold"
	M.robots.crab_t = 0.0
	await frames(2)
	M.player.face(M.robots.crab.global_position + Vector3(0, 0.3, 0))
	await frames(2)
	await tap(KEY_E)
	await until(func(): return M.dialogue.menu_open, 30.0)
	await tap(KEY_1)
	await until(func(): return not M.dialogue.busy(), 30.0)
	for fr in [0.05, 0.25, 0.45, 0.58]:
		M.player.place(M.reef.point_on(6, "R", fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
	var bc: Vector3 = M.world.v3(M.L.reef.boat.center)
	var deck := float(M.L.reef.boat.deck_y)
	await stand(bc + Vector3(1.0, deck + 0.1, 0.2), M.anchor("boat_drawer"))
	await frames(10)
	await hold(KEY_E, 1.3)
	for fr in [0.7, 0.85, 0.97]:
		M.player.place(M.reef.point_on(6, "R", fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
	M.player.place(M.reef.hub_pos(8) + Vector3(0, 0.05, 0.5), 0.0)
	await frames(3)
	check(tag("probe_taken"), M.flags.ch8_probe == true and M.flags.ch8_crab == "v7")
	await stand(M.world.v3(M.L.reef.spur[M.L.reef.spur.size() - 1]) + Vector3(0, 0.05, 0), M.anchor("look_boat"))
	await tap(KEY_E)
	await frames(3)
	check(tag("map_shows_boat_after_found"), M.flags.ch8_found_boat == true and M.map.boat_shown())
	M.player.place(M.reef.point_on(6, "R", 0.97) + Vector3(0, 0.02, 0), 0.0)
	await frames(2)


# ---------------------------------------------------------------- plant
func plant():
	M.robots.grace = 0.0
	await stand(M.anchor("gallery_mid"), M.anchor("gallery_mid") + Vector3(0, 0, -5))
	await frames(40)
	check(tag("phase_plant"), M.phase == "plant", M.phase)
	var reg := style in [1, 3]
	await test_guide("yes" if reg else "no")
	check(tag("registration"), M.flags.ch8_registered == reg)
	await look_nameplate()
	var plan := {}
	match style:
		1, 3:
			plan = {"stack": "iface", "gen": "iface", "balance": "iface", "headcount": "iface"}
		2:
			plan = {"stack": "mental", "gen": "mental", "balance": "mental", "water": "mental", "headcount": "mental"}
		4:
			plan = {"gen": "mental", "stack": "iface", "balance": "iface", "water": "mental", "headcount": "iface"}
	var answers := {"stack": "26.7", "gen": "30", "balance": "47", "water": "47", "headcount": "5000"}
	var order := ["stack", "gen", "balance", "water", "headcount"]
	if not reg:
		# unregistered: the yard first, then the turbine hall past the live quadruped
		order = ["water", "turbine", "headcount"]
	for id in order:
		if id == "turbine":
			await careless_walk_is_caught()
			await turbine_careful(plan, answers)
			continue
		if not plan.has(id):
			continue
		M.game.brain = 0.0
		if id == "stack":
			if plan[id] == "iface":
				await stack_by_thermal()
			else:
				if M.game.iface:
					await tap(KEY_Q)
				await stand(M.anchor("stack_port") + Vector3(1.0, -0.6, 0), M.anchor("stack_port"))
				await hold(KEY_E, 1.8)
		if id == "water":
			await stand_at_read("water", 0.9 if plan[id] == "mental" else 1.2)
			if plan[id] == "mental" and M.game.iface:
				await tap(KEY_Q)
			if plan[id] == "iface" and not M.game.iface:
				await tap(KEY_Q)
			await hold(KEY_E, 0.5)
			if M.interact.input_ctx != null:
				await type_number("10")
		var ok: bool
		if plan[id] == "iface":
			ok = await do_read_iface(id)
		else:
			ok = await do_read_mental(id, answers[id])
		check(tag("read_" + id + "_" + plan[id]), ok and (M.interact.logged.has(id) == (plan[id] == "iface")))
	if not M.game.iface:
		await tap(KEY_Q)
	M.game.brain = 0.0
	await until(func(): return M.phase == "rehearsal", 30.0)
	var mental_n: int = plan.values().count("mental")
	check(tag("mental_reads_flag"), int(M.flags.ch8_mental_reads) == mental_n, "%s vs %d" % [M.flags.ch8_mental_reads, mental_n])
	var rows: Array = M.hud.ledger_rows()
	var want_water: bool = plan.has("water")
	check(tag("ledger_rows"), M.phase == "rehearsal" and rows.size() == 7 + (1 if want_water else 0) and rows.has(M.S.reads.water.ledger_row[0]) == want_water, str(rows))
	# into the compute hall: the last step is written
	await stand(M.anchor("compute_door") + Vector3(0, -1.0, 1.5), M.anchor("compute_door") + Vector3(0, 0, -6))
	M.player.place(M.anchor("compute_door") + Vector3(0, -1.0, 0), 0.0)
	await frames(10)
	check(tag("commit_exit"), M.reef.sess.get("exit") != null)


# ---------------------------------------------------------------- the quadruped, live
## Walk (really: W held, facing the point) to p. Returns true when within 0.7 m.
func walk_to(p: Vector3, run := false, timeout := 25.0, tol := 0.7) -> bool:
	var t := 0.0
	press(KEY_W, true)
	if run:
		press(KEY_SHIFT, true)
	while t < timeout and M.game.state == "play":
		var b: Vector3 = M.player.body.position
		var d := Vector2(p.x - b.x, p.z - b.z)
		if d.length() < tol:
			break
		M.player.body.rotation.y = atan2(-d.x, -d.y)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	await frames(2)
	var b2: Vector3 = M.player.body.position
	return Vector2(p.x - b2.x, p.z - b2.z).length() < tol + 0.2


func route(pts: Array, run := false) -> bool:
	for i in pts.size():
		var q: Vector3 = pts[i]
		if not await walk_to(q, run, 25.0, 0.25 if i == pts.size() - 1 else 0.7):
			print("  route stuck at %s going to %s" % [M.player.body.position, q])
			return false
	return true


func dog() :
	return M.robots.dog


func wait_dog(cond: Callable, timeout := 90.0) -> bool:
	return await until(cond, timeout)


## A careless straight walk up the middle of the hall, along its line, to the console: it is stopped and escorted.
func careless_walk_is_caught():
	M.robots.grace = 0.0
	var door: Vector3 = M.anchor("turbine_door")
	await stand(Vector3(door.x, 0.6, door.z + 4.0), door + Vector3(0, 0, -10))
	await walk_to(Vector3(door.x, 0.6, M.anchor("turbine_console").z + 2.0), false, 30.0)
	var failed := await until(func(): return M.game.state == "fail", 30.0)
	var card: Array = M.hud.card_texts()
	check(tag("careless_walk_caught_by_quadruped"), failed and card.size() > 0 and card[0] == M.S.fail.taxi.title, "state %s" % M.game.state)
	if failed:
		await tap(KEY_R)
		await frames(10)


## The careful route: in when it walks away, along the west wall behind the first package, across the hall in front
## of the intakes only when it is more than 20 m off (its range), the console only while it is at the far end.
func turbine_careful(plan: Dictionary, answers: Dictionary):
	var D = dog()
	var door: Vector3 = M.anchor("turbine_door")
	await stand(Vector3(door.x, 0.6, door.z + 4.0), door + Vector3(0, 0, -10))
	var ok := true
	await wait_dog(func(): return D.pos.z < -318.0 and M.game.state == "play")
	ok = ok and await route([Vector3(door.x, 0.6, -292.5), Vector3(-3.0, 0.6, -296.0), Vector3(-12.0, 0.6, -300.0)])
	# stack: probe at the sample port (mental) or thermal lock from the west aisle (interface)
	if plan.stack == "mental":
		if M.game.iface:
			await tap(KEY_Q)
		ok = ok and await route([Vector3(-14.5, 0.6, -306.0), Vector3(-14.5, 0.6, -317.5), Vector3(-18.4, 0.6, -317.5)])
		M.player.face(M.anchor("stack_port"))
		await hold(KEY_E, 1.8)
		ok = ok and await route([Vector3(-14.5, 0.6, -317.5), Vector3(-14.5, 0.6, -306.0), Vector3(-18.2, 0.6, -306.0)])
		M.player.face(M.anchor("stack_meter"))
		await hold(KEY_E, float(M.S.reads.stack.hold) * 1.5 + 0.4)
		if M.interact.input_ctx != null:
			await type_number(answers.stack)
	else:
		if not M.game.iface:
			await tap(KEY_Q)
		ok = ok and await route([Vector3(-12.4, 0.6, -312.0)])
		M.player.face(M.anchor("stack_flue"))
		await tap(KEY_T)
		M.thermal.set_span("wide")
		await frames(80)
		await tap(KEY_T)
		ok = ok and await route([Vector3(-14.5, 0.6, -306.0), Vector3(-18.2, 0.6, -306.0)])
		M.player.face(M.anchor("stack_meter"))
		await hold(KEY_E, float(M.S.reads.stack.hold) + 0.4)
	check(tag("read_stack_" + plan.stack), M.interact.done.stack and M.game.state == "play", "pos %s need %s input %s target %s" % [M.player.body.position, M.interact.needs_met, M.interact.input_ctx, M.interact.pick()])
	# across in front of the intakes, while it is far up the hall
	ok = ok and await route([Vector3(-12.0, 0.6, -297.5)])
	await wait_dog(func(): return D.pos.z < -320.0)
	ok = ok and await route([Vector3(30.0, 0.6, -297.5), Vector3(34.0, 0.6, -312.0), Vector3(37.6, 0.6, -312.0)], true)
	M.player.face(M.anchor("gen_panel"))
	if plan.gen == "mental":
		if M.game.iface:
			await tap(KEY_Q)
		await hold(KEY_E, float(M.S.reads.gen.hold) * 1.5 + 0.4)
		if M.interact.input_ctx != null:
			await type_number(answers.gen)
	else:
		if not M.game.iface:
			await tap(KEY_Q)
		await hold(KEY_E, float(M.S.reads.gen.hold) + 0.4)
	check(tag("read_gen_" + plan.gen), M.interact.done.gen and M.game.state == "play")
	# the console while it is at the far (south) end, then out through the compute hall door
	await wait_dog(func(): return D.pos.z > -300.0 and cos(D.yaw) > 0.5)
	ok = ok and await route([Vector3(34.0, 0.6, -312.0), Vector3(32.0, 0.6, -327.8), Vector3(10.0, 0.6, -328.2)], true)
	M.player.face(M.anchor("turbine_console"))
	if plan.balance == "mental":
		if M.game.iface:
			await tap(KEY_Q)
		await hold(KEY_E, float(M.S.reads.balance.hold) * 1.5 + 0.4)
		if M.interact.input_ctx != null:
			await type_number(answers.balance)
	else:
		if not M.game.iface:
			await tap(KEY_Q)
		await hold(KEY_E, float(M.S.reads.balance.hold) + 0.4)
	ok = ok and await route([Vector3(13.0, 0.6, -328.6), Vector3(10.0, 0.6, -333.0), Vector3(10.0, 0.6, -337.0)], true)
	check(tag("read_balance_" + plan.balance), M.interact.done.balance)
	check(tag("careful_route_passes_quadruped"), ok and M.game.state == "play" and M.robots.escort == null, "ok %s state %s" % [ok, M.game.state])


# ---------------------------------------------------------------- hall
func cheng_picks() -> Array:
	match style:
		1: return [0, 0, 0]
		2: return [2, 2, 1]
		3: return [1, 0, 2]
	return [0, 1, 1]


func hall():
	await stand(M.anchor("hall_door") + Vector3(0, -1.0, 0), M.anchor("look_podium"))
	await frames(5)
	var cp: Vector3 = M.anchor("cheng_podium")
	await stand(cp + Vector3(0, 0.35, 2.2), cp + Vector3(0, 1.5, 0))
	var lines0: int = M.runner.said.size()
	await tap(KEY_E)
	var picks := cheng_picks()
	for i in 3:
		var opened := await until(func(): return M.dialogue.menu_open, 60.0)
		if not opened:
			check(tag("cheng_menu_%d" % i), false, "no menu; active '%s' node %s" % [M.dialogue.active, M.dialogue.node_id])
			return
		var predicted: int = M.dialogue.pre_idx
		await until(func(): return M.dialogue.pre_spoken, 3.0)
		await frames(10)
		var pre_line = M.S.dialogues.cheng.nodes[M.dialogue.node_id].options[predicted].reply[0]
		var spoken_while_open: bool = M.dialogue.menu_open and M.runner.said_since(lines0).has(M.runner.fill(pre_line[pre_line.size() - 1], {}))
		check(tag("pre_answer_spoken_while_menu_open_%d" % i), spoken_while_open, "pred %d" % predicted)
		await tap(KEY_1 + picks[i])
	await until(func(): return not M.dialogue.busy(), 60.0)
	check(tag("phase_console_after_cheng"), M.phase == "console", M.phase)
	var D = M.dialogue
	var no_pre_ok := true
	for e in D.pre_log:
		if e[0] == "m3" and e[1] == 1:
			no_pre_ok = false
	check(tag("pre_counts"), D.pre_n == 3 and D.pre_hits <= D.pre_n and D.pre_hits == D.pre_log.filter(func(e): return e[1] == e[2]).size() and no_pre_ok,
		"n %d hits %d log %s" % [D.pre_n, D.pre_hits, D.pre_log])
	if picks[2] == 1:
		check(tag("said_not_asked"), M.flags.ch8_said_not_asked == true)
	var open_line: String = M.finale.dialogue_vars("cheng", "open").open_line
	check(tag("cheng_open_line_from_record"), M.runner.said_since(lines0).has(open_line), open_line)
	# the console: wrong number first in style 2, then 5,000
	var cn: Vector3 = M.anchor("hall_console")
	await stand(Vector3(cn.x, 0.6, cn.z + 1.6), cn)
	await tap(KEY_E)
	var gate := await until(func(): return M.interact.input_ctx != null and M.interact.input_ctx.kind == "gate", 30.0)
	if not gate:
		print("  gate dbg: active '%s' node %s input %s frozen %s runner %s" % [M.dialogue.active, M.dialogue.node_id, M.interact.input_ctx, M.player.frozen, M.runner.busy()])
	if style == 2:
		await type_number("4000")
		await frames(5)
		check(tag("gate_wrong_stays"), M.interact.input_ctx != null and M.interact.input_ctx.kind == "gate" and not M.dialogue.menu_open)
	await type_number("5000")
	var look_pick: int = {1: 0, 2: 1, 3: 0, 4: 1}[style]
	var msg_pick: int = {1: 1, 2: 3, 3: 0, 4: 2}[style]
	await until(func(): return M.dialogue.menu_open, 30.0)
	await tap(KEY_1 + look_pick)
	await until(func(): return M.dialogue.menu_open and M.dialogue.node_id == "msg", 30.0)
	await tap(KEY_1 + msg_pick)
	await until(func(): return M.phase == "exit", 60.0)
	await frames(150)
	check(tag("phase_exit"), M.phase == "exit")
	var am: Array = M.finale.amber
	var spread: bool = am.is_empty() or (am.min() < 500 and am.max() > 4500)
	var unique := {}
	for i in am:
		unique[i] = true
	check(tag("copies_flag"), M.flags.ch8_saw_copies == (look_pick == 0) and M.finale.amber_count() == (2112 if look_pick == 0 else 0) and unique.size() == am.size() and spread, "amber %d" % M.finale.amber_count())
	var msg_ids := ["calc", "pain", "nod", "keep"]
	check(tag("message_flag"), M.flags.ch8_msg_used == (msg_pick != 3) and (msg_pick == 3 or M.flags.ch8_msg_id == msg_ids[msg_pick]))
	check(tag("predict_readout"), M.hud.predict_l.text.begins_with(M.S.exit.hud.split("{")[0]))


func door_choice() -> String:
	var ex: Dictionary = M.reef.sess.exit
	match style:
		1: return "L"
		2: return "R"
		3: return opp(ex.side) if ex.side != null else "R"
	return ex.side if ex.side != null else "L"


func leave():
	var ex: Dictionary = M.reef.sess.exit
	print("  exit written: side %s conf %.2f robot %s top %s" % [ex.side, float(ex.conf), ex.robot, ex.top])
	if style == 1:
		check(tag("near_walker_written_near_lit_door"), ex.side == "L", str(ex.side))
	if style == 2:
		check(tag("lamp_avoider_written_far_dark_door"), ex.side == "R", str(ex.side))
	var side := door_choice()
	var inside: Vector3 = M.anchor("exit_left_in" if side == "L" else "exit_right_in")
	var door: Vector3 = M.anchor("exit_left" if side == "L" else "exit_right")
	# narrow thermal at the chosen door first
	await stand(inside, door)
	await tap(KEY_T)
	M.thermal.set_span("narrow")
	await frames(20)
	await tap(KEY_T)
	var want: String = M.S.exit.thermal_robot if (ex.robot and ex.side == side) else M.S.exit.thermal_empty
	check(tag("door_thermal_line"), M.runner.said.any(func(e): return e[2] == want))
	M.player.face(door + (door - inside))
	press(KEY_W, true)
	await until(func(): return M.finale.resolved != null, 10.0)
	press(KEY_W, false)
	check(tag("walked_through_door"), M.finale.resolved != null and M.finale.resolved_side == side, "side %s" % M.finale.resolved_side)
	if M.finale.resolved == null:
		return
	var caught: bool = M.finale.resolved.caught
	check(tag("exit_outcome_matches_core"), caught == (bool(ex.robot) and ex.side == side) and M.reef.sess.log[M.reef.sess.log.size() - 1].fork == 15)
	await until(func(): return M.finale.score != null and M.finale.score.phase == "wait", 120.0)
	var sc = M.finale.score
	if sc == null:
		check(tag("interlude"), false, "no score")
		return
	var d: Dictionary = sc.data
	var ni: int = M.finale.shore_night()
	var log_entries: Array = M.reef.sess.log.filter(func(m): return m.get("night") != null and int(m.night) == ni)
	var same: bool = d.entries.size() == log_entries.size() and sc.shown == log_entries.size()
	for i in mini(d.entries.size(), log_entries.size()):
		same = same and d.entries[i].side == log_entries[i].side and d.entries[i].get("pred") == log_entries[i].get("pred") and int(d.entries[i].fork) == int(log_entries[i].fork)
	var r: Dictionary = C.match_rate(log_entries)
	var t: Array = sc.texts()
	check(tag("interlude_equals_log"), same and int(d.n) == int(r.n) and t.has(M.runner.fill(M.S.interlude.lines[2], {"n": str(r.n), "k": str(r.k)})) and int(d.entries[d.entries.size() - 1].fork) == 15,
		"entries %d log %d texts %s" % [d.entries.size(), log_entries.size(), t])
	await tap(KEY_ENTER)
	await until(func(): return M.game.state == "end", 60.0)
	check(tag("end_card"), M.game.state == "end" and M.hud.card_texts().has(M.S.endcard.title))
	check(tag("exit_flag"), M.flags.ch8_exit == ("caught" if caught else "escaped"))
	var txt := FileAccess.get_file_as_string(M.finale.result_path)
	var res = JSON.parse_string(txt)
	check(tag("result_file"), res != null and res.flags.ch8_exit == M.flags.ch8_exit and int(res.pre_answers.n) == M.dialogue.pre_n and int(res.match.n) == int(C.match_rate(M.reef.sess.log).n)
		and res.exit.side == ex.side and bool(res.exit.caught) == caught and int(res.mental_reads) == int(M.flags.ch8_mental_reads), txt.substr(0, 200))


## 创造模式 (sightseeing): nothing is written, nothing stops her, every reef path walks both ways.
func sightseeing():
	var res_path := "user://ch8_result.json"
	if FileAccess.file_exists(res_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(res_path))
	var save_path := "user://ch8_save.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var before: Dictionary = M.flags.duplicate(true)
	await tap(KEY_F)        # on the title card: F starts sightseeing
	await frames(5)
	check(tag("free_mode_from_title"), M.free_mode and M.game.state == "play")
	var bad := 0
	for f in 15:
		for side in ["L", "R"]:
			for fr in [0.02, 0.2, 0.4, 0.5, 0.6, 0.8, 0.98, 0.8, 0.6, 0.5, 0.4, 0.2, 0.02]:
				M.player.place(M.reef.point_on(f, side, fr) + Vector3(0, 0.02, 0), 0.0)
				await frames(2)
				if M.dialogue.menu_open or M.reef.busy or M.game.state != "play" or M.robots.patroller.visible:
					bad += 1
	var halves_up := true
	for f in 15:
		for side in ["L", "R"]:
			halves_up = halves_up and M.world.half_up(f, side, "a") and M.world.half_up(f, side, "b")
	check(tag("free_reef_both_ways_no_intercept_no_night_end"), bad == 0 and M.reef.sess.log.is_empty() and M.reef.sess.nights.is_empty() and halves_up, "bad %d log %d" % [bad, M.reef.sess.log.size()])
	check(tag("free_patrollers_visible_at_stations"), M.robots.sight_patrollers.size() == 3 and M.robots.care.visible)
	# looks still show text; flags they would set are not written
	await stand(M.world.v3(M.L.reef.spur[M.L.reef.spur.size() - 1]) + Vector3(0, 0.05, 0), M.anchor("look_boat"))
	var n0: int = M.runner.said.size()
	await tap(KEY_E)
	await frames(5)
	M.set_flag("ch8_registered", true)
	M.checkpoint()
	check(tag("free_look_text_but_no_flags"), M.runner.said_since(n0).size() > 0 and M.flags == before, str(M.flags))
	# flight: F toggles, Space rises
	await tap(KEY_F)
	var y0: float = M.player.body.position.y
	await hold(KEY_SPACE, 1.0)
	check(tag("free_flight"), M.player.flying and M.player.body.position.y > y0 + 5.0)
	await tap(KEY_F)
	# the jump list teleports instantly, no canned crossing
	M.jump.go("hall")
	await frames(5)
	check(tag("free_jump_instant"), M.reef.sess.nights.is_empty() and M.player.body.position.z < -378.0)
	check(tag("free_doors_open"), M.world.exit_doors.L.open and M.world.exit_doors.R.open)
	await tap(KEY_M)
	check(tag("free_map_shows_all"), M.map.open and M.map.all() and M.map.boat_shown())
	await tap(KEY_M)
	check(tag("free_writes_nothing"), not FileAccess.file_exists(res_path) and not FileAccess.file_exists(save_path) and M.flags == before, "res %s save %s flags %s" % [FileAccess.file_exists(res_path), FileAccess.file_exists(save_path), M.flags == before])


func play():
	await cross_reef()
	await plant()
	await hall()
	await leave()
